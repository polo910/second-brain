// maintenance (spec 8.2, 4.4): once a day with the secret key.
// SQL does the bulk work (sleeping tiles, removing old soft-deleted rows);
// here yearly events get reminders for their next occurrence once the
// previous year's ones have passed (create_event only plans the nearest),
// and a few recent `inbox` entries are sorted again by the fast model
// (8.2 pkt 7), only for users with AI consent.

import { userToday } from "../_shared/context.ts";
import { hasAiConsent } from "../_shared/consent.ts";
import { type Db, type Row, userScopedDb } from "../_shared/db.ts";
import type { LlmProvider } from "../_shared/llm_provider.ts";
import { sortEntry } from "../quick_add/quick_add.ts";
import { exportBucket, type Files, photoBucket } from "../_shared/storage.ts";
import { eventReminders, nextEventDate, reminderBody } from "../_shared/tools.ts";

export interface MaintenanceDeps {
  admin: Db;
  now: () => Date;
  /** Storage with the secret key; old photos and exports are removed. */
  files?: Files;
  /** Fast model for sorting `inbox` again; without it that step is skipped. */
  provider?: LlmProvider;
}

/** Inbox entries sorted per run, and which ones: older than an hour (the
 *  user may still undo or move them) and younger than two days, so with a
 *  daily run each is tried at most twice and a failing one stays in inbox. */
export const inboxLimits = { perRun: 10, minAgeMs: 3600_000, maxAgeMs: 2 * 86_400_000 };

/** Sorts recent `inbox` items again; a sorted one is soft-deleted, a failed
 *  one stays as it is. Returns how many were sorted. */
export async function sortInbox(admin: Db, provider: LlmProvider, now: Date): Promise<number> {
  const candidates = await admin.select("items", {
    eq: { kind: "inbox" },
    isNull: ["deleted_at", "done_at"],
    gte: { created_at: new Date(now.getTime() - inboxLimits.maxAgeMs).toISOString() },
    lte: { created_at: new Date(now.getTime() - inboxLimits.minAgeMs).toISOString() },
  }, { order: { column: "created_at", ascending: true }, limit: 500 });
  const profiles = new Map<string, Row | null>();
  let sorted = 0;
  let tried = 0;
  for (const item of candidates) {
    if (tried >= inboxLimits.perRun) break;
    const userId = item.user_id as string;
    if (!profiles.has(userId)) {
      const [p] = await admin.select("profiles", { eq: { id: userId } });
      profiles.set(userId, p && hasAiConsent(p) ? p : null);
    }
    const profile = profiles.get(userId);
    if (!profile) continue; // no consent: nothing goes to the model
    tried++;
    const db = userScopedDb(admin, userId);
    const text = (item.details as string | null) ?? (item.title as string);
    const res = await sortEntry(text, { db, admin: db, userId, provider, now: () => now, profile });
    if (res.failed) continue;
    await db.update("items", { deleted_at: now.toISOString() }, { eq: { id: item.id } });
    sorted++;
  }
  return sorted;
}

/** Fridge photos stay 30 days (10.5, 12); an export link lives 15 minutes,
 *  its file a day. */
export const keepDays = { photos: 30, exports: 1 };

/** Removes files older than [days] from [bucket]; returns how many. */
export async function removeOld(files: Files, bucket: string, days: number, now: Date): Promise<number> {
  const cutoff = now.getTime() - days * 86_400_000;
  const old = (await files.list(bucket)).filter((f) => f.createdAt.getTime() < cutoff).map((f) => f.path);
  if (old.length) await files.remove(bucket, old);
  return old.length;
}

/** Live events that have no future reminder get them: yearly ones for the
 *  next time, and one-time ones that came without (moved from the phone's
 *  local mode; `create_event` plans its own). Returns how many. */
async function planEventReminders(admin: Db, now: Date): Promise<number> {
  const live = { isNull: ["deleted_at"] };
  const events = [
    ...await admin.select("events", { ...live, eq: { yearly: true } }, { limit: 1000 }),
    ...await admin.select("events", {
      ...live,
      eq: { yearly: false },
      gte: { date: new Date(now.getTime() - 86_400_000).toISOString().slice(0, 10) },
    }, { limit: 1000 }),
  ];
  // In parts: an answer has at most 1000 rows, an event has up to 5 reminders.
  const pending = new Set<string>();
  for (let i = 0; i < events.length; i += 100) {
    const ids = events.slice(i, i + 100).map((e) => e.id as string);
    const rows = await admin.select("reminders", {
      eq: { source_type: "event" },
      in: { column: "source_id", values: ids },
      gte: { fire_at: now.toISOString() },
    });
    rows.forEach((r) => pending.add(r.source_id as string));
  }
  const profiles = new Map<string, Row>();
  let planned = 0;
  for (const e of events) {
    if (pending.has(e.id as string)) continue;
    try {
      const userId = e.user_id as string;
      if (!profiles.has(userId)) {
        const [p] = await admin.select("profiles", { eq: { id: userId } });
        profiles.set(userId, p ?? {});
      }
      const rows = remindersOf(e, profiles.get(userId)!, now);
      if (rows.length) await admin.insert("reminders", rows);
      planned += rows.length;
    } catch (err) {
      // E.g. a time zone this runtime does not know: only that event waits.
      console.error(`event reminders failed: ${(err as Error)?.name ?? typeof err}`);
    }
  }
  return planned;
}

function remindersOf(e: Row, profile: Row, now: Date): Row[] {
  const date = e.date as string;
  const yearly = e.yearly === true;
  const next = nextEventDate(date, yearly, userToday(profile, now));
  if (!next) return [];
  const days = (e.remind_days_before as number[]) ?? [7, 1, 0];
  let due = eventReminders(next, days, profile, now);
  if (!due.length && yearly) {
    // This year's are all past (e.g. the event is today): plan next year.
    const after = nextEventDate(date, true, `${Number(next.slice(0, 4)) + 1}${next.slice(4)}`)!;
    due = eventReminders(after, days, profile, now);
  }
  return due.map((r) => ({
    user_id: e.user_id,
    source_type: "event",
    source_id: e.id,
    fire_at: r.fire_at,
    title: e.title,
    body: reminderBody(e.title as string, r.days),
  }));
}

export async function runMaintenance(deps: MaintenanceDeps): Promise<Row> {
  const { admin } = deps;
  const now = deps.now();
  const summary = ((await admin.rpc("run_maintenance", {})) ?? {}) as Row;

  // Files first: keeping photos at most 30 days must not depend on the rest.
  const removed = deps.files
    ? {
      photos_removed: await removeOld(deps.files, photoBucket, keepDays.photos, now),
      exports_removed: await removeOld(deps.files, exportBucket, keepDays.exports, now),
    }
    : {};
  const planned = await planEventReminders(admin, now);
  const inbox = deps.provider ? { inbox_sorted: await sortInbox(admin, deps.provider, now) } : {};
  return { ...summary, reminders_planned: planned, ...removed, ...inbox };
}
