// maintenance (spec 8.2, 4.4): once a day with the secret key.
// SQL does the bulk work (sleeping tiles, removing old soft-deleted rows);
// here yearly events get reminders for their next occurrence once the
// previous year's ones have passed (create_event only plans the nearest).

import { userToday } from "../_shared/context.ts";
import type { Db, Row } from "../_shared/db.ts";
import { exportBucket, type Files, photoBucket } from "../_shared/storage.ts";
import { eventReminders, nextEventDate } from "../_shared/tools.ts";

export interface MaintenanceDeps {
  admin: Db;
  now: () => Date;
  /** Storage with the secret key; old photos and exports are removed. */
  files?: Files;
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

function reminderBody(title: string, days: number): string {
  if (days === 0) return `Dziś: ${title}`;
  if (days === 1) return `Jutro: ${title}`;
  return `${title} za ${days} dni`;
}

export async function runMaintenance(deps: MaintenanceDeps): Promise<Row> {
  const { admin } = deps;
  const now = deps.now();
  const summary = ((await admin.rpc("run_maintenance", {})) ?? {}) as Row;

  // Yearly events without any future reminder get the next year's ones.
  const yearly = await admin.select("events", { eq: { yearly: true }, isNull: ["deleted_at"] }, { limit: 2000 });
  const pending = new Set(
    (await admin.select("reminders", { eq: { source_type: "event" }, gte: { fire_at: now.toISOString() } }))
      .map((r) => r.source_id as string),
  );
  const profiles = new Map<string, Row>();
  let planned = 0;
  for (const e of yearly) {
    if (pending.has(e.id as string)) continue;
    const userId = e.user_id as string;
    if (!profiles.has(userId)) {
      const [p] = await admin.select("profiles", { eq: { id: userId } });
      profiles.set(userId, p ?? {});
    }
    const profile = profiles.get(userId)!;
    const today = userToday(profile, now);
    // Today's occurrence may already be over; look from tomorrow.
    const next = nextEventDate(e.date as string, true, today);
    if (!next) continue;
    const days = ((e.remind_days_before as number[]) ?? [7, 1, 0]);
    const rows = eventReminders(next, days, profile, now).map((r) => ({
      user_id: userId,
      source_type: "event",
      source_id: e.id,
      fire_at: r.fire_at,
      title: e.title,
      body: reminderBody(e.title as string, r.days),
    }));
    if (rows.length === 0) {
      // This year's are all past (e.g. the event is today): plan next year.
      const after = nextEventDate(e.date as string, true, `${Number(next.slice(0, 4)) + 1}${next.slice(4)}`)!;
      rows.push(...eventReminders(after, days, profile, now).map((r) => ({
        user_id: userId,
        source_type: "event",
        source_id: e.id,
        fire_at: r.fire_at,
        title: e.title,
        body: reminderBody(e.title as string, r.days),
      })));
    }
    if (rows.length) {
      await admin.insert("reminders", rows);
      planned += rows.length;
    }
  }
  const removed = deps.files
    ? {
      photos_removed: await removeOld(deps.files, photoBucket, keepDays.photos, now),
      exports_removed: await removeOld(deps.files, exportBucket, keepDays.exports, now),
    }
    : {};
  return { ...summary, reminders_planned: planned, ...removed };
}
