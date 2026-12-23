// daily_digest (spec 11): the evening summary. Called every minute by the
// scheduler with the secret key; takes digest reminders that are due,
// writes the text (strong model, or a fixed text without AI), pushes it,
// saves it in the chat (channel `digest`, ids in meta, so a "tak" reply
// knows what it refers to) and plans the next one.

import { hasAiConsent } from "../_shared/consent.ts";
import { userToday } from "../_shared/context.ts";
import type { Db, Row } from "../_shared/db.ts";
import { type LlmProvider, recordUsage, tierFor } from "../_shared/llm_provider.ts";
import { digestPrompt } from "../_shared/prompts.ts";
import { addDays, occursOn, parseRRule, weekday, zonedInstant } from "../_shared/schedule.ts";
import { nextEventDate } from "../_shared/tools.ts";
import type { Sender } from "../send_reminders/send.ts";
import { clip } from "../_shared/text.ts";

export const digestTexts = {
  allDone: "Wszystko z dziś odhaczone",
  away: "Jestem tu, gdy zechcesz zajrzeć. Wszystko czeka na swoim miejscu.",
  farewell: "Jestem tu, gdy zechcesz wrócić",
  hidden: "Masz przypomnienie",
};

export const digestSchema = {
  type: "object",
  additionalProperties: false,
  properties: { push: { type: "string" }, message: { type: "string" } },
  required: ["push", "message"],
};

export interface DigestDeps {
  admin: Db;
  provider: LlmProvider;
  fcm: Sender;
  now: () => Date;
}

const DAY = 86_400_000;
const hhmm = (t: unknown, f: string) => String(t ?? f).slice(0, 5);

/** Next digest: [day] at evening_digest_at in the user's zone, as UTC (11). */
export function digestAt(profile: Row, day: string): Date {
  return zonedInstant(day, hhmm(profile.evening_digest_at, "21:00"), (profile.timezone as string) ?? "Europe/Warsaw");
}

/** The first digest time at least [days] days from the user's today and
 *  after now. With a digest time between midnight and `day_rollover` the
 *  user's "tomorrow" is the calendar day that has already begun, so its
 *  digest time is the one being sent right now. */
export function nextDigest(profile: Row, now: Date, days = 1): Date {
  for (let day = addDays(userToday(profile, now), days);; day = addDays(day, 1)) {
    const at = digestAt(profile, day);
    if (at > now) return at;
  }
}

/** What the digest is about, computed by code. */
export async function digestData(admin: Db, userId: string, profile: Row, now: Date): Promise<Row> {
  const today = userToday(profile, now);
  const tomorrow = addDays(today, 1);
  const [items, routines, logs, events] = await Promise.all([
    admin.select("items", { eq: { user_id: userId }, isNull: ["deleted_at", "done_at"] }),
    admin.select("routines", { eq: { user_id: userId, active: true }, isNull: ["deleted_at"] }),
    admin.select("routine_logs", { eq: { user_id: userId }, gte: { done_on: addDays(today, 1 - weekday(today)) } }),
    admin.select("events", { eq: { user_id: userId }, isNull: ["deleted_at"] }),
  ]);
  const openToday = items.filter((i) => i.kind !== "idea" && i.due_date != null && (i.due_date as string) <= today);
  const ideas = items.filter((i) =>
    i.kind === "idea" && i.resurface_at != null && Date.parse(i.resurface_at as string) <= now.getTime()
  );
  // 4.2: three days after the due date the AI asks once, gently, whether to
  // move it to "kiedyś" or delete it. A task is exactly 3 days past its date
  // on one evening only, so it is asked about once, with no extra column.
  const askOnce = openToday.filter((i) => i.due_date === addDays(today, -3));
  const quota = routines.filter((r) => r.schedule_kind === "quota").map((r) => ({
    title: r.title,
    done: logs.filter((l) => l.routine_id === r.id).length,
    of: r.quota_count,
  }));
  const tomorrowRoutines = routines.filter((r) => {
    if (r.schedule_kind === "fixed") {
      try {
        return occursOn(parseRRule(r.rrule as string), r.starts_on as string, tomorrow);
      } catch {
        return false;
      }
    }
    return r.schedule_kind === "interval" && r.next_due_on != null && (r.next_due_on as string) <= tomorrow;
  });
  return {
    today,
    open_today: openToday.slice(0, 10).map((i) => ({ id: i.id, title: i.title })),
    open_count: openToday.length,
    ask_once: askOnce.slice(0, 3).map((i) => ({ id: i.id, title: i.title })),
    ideas: ideas.slice(0, 3).map((i) => ({ id: i.id, title: i.title })),
    quota,
    tomorrow_routines: tomorrowRoutines.slice(0, 5).map((r) => ({ id: r.id, title: r.title })),
    tomorrow_events: events
      .filter((e) => nextEventDate(e.date as string, e.yearly === true, tomorrow) === tomorrow)
      .map((e) => ({ id: e.id, title: e.title })),
  };
}

/** Ideas the digest brought back (10.5): the first time they return in
 *  14 days, after the second they stay in their tile and stop coming back. */
export async function resurfaced(admin: Db, userId: string, ideas: Row[], now: Date): Promise<void> {
  if (!ideas.length) return;
  const rows = await admin.select("items", { eq: { user_id: userId }, in: { column: "id", values: ideas.map((i) => i.id as string) } });
  for (const r of rows) {
    const count = ((r.resurface_count as number) ?? 0) + 1;
    await admin.update("items", {
      resurface_count: count,
      resurface_at: count >= 2 ? null : new Date(now.getTime() + 14 * DAY).toISOString(),
    }, { eq: { id: r.id, user_id: userId } });
  }
}

export async function runDigest(deps: DigestDeps): Promise<{ sent: number }> {
  const { admin } = deps;
  const now = deps.now();
  const due = ((await admin.rpc("claim_digests", { p_limit: 20 })) ?? []) as Row[];
  let sent = 0;
  for (const d of due) {
    try {
      if (await digestFor(deps, d.user_id as string, now)) sent++;
    } catch (e) {
      console.error(`digest failed: ${(e as Error)?.name ?? typeof e}`);
      await retryLater(admin, d, now);
    }
  }
  return { sent };
}

/** Tried again a minute later, three times in all; then this evening is
 *  given up and the next one planned, so one outage never ends digests. */
async function retryLater(admin: Db, d: Row, now: Date): Promise<void> {
  const mine = { eq: { id: d.id, user_id: d.user_id } };
  const [row] = await admin.select("reminders", mine);
  if (!row) return;
  if ((row.attempts as number) < 3) {
    await admin.update("reminders", { sent_at: null }, mine);
    return;
  }
  const [profile] = await admin.select("profiles", { eq: { id: d.user_id } });
  await planNext(admin, d.user_id as string, nextDigest(profile ?? {}, now));
}

/** Exactly one digest pending afterwards (none for null). */
async function planNext(admin: Db, userId: string, next: Date | null): Promise<void> {
  await admin.delete("reminders", { eq: { user_id: userId, source_type: "digest" }, isNull: ["sent_at"] });
  if (!next) return;
  await admin.insert("reminders", [{
    user_id: userId, source_type: "digest", fire_at: next.toISOString(), title: "Podsumowanie",
  }]);
}

/** One user's digest; true when something was pushed. */
async function digestFor(deps: DigestDeps, userId: string, now: Date): Promise<boolean> {
  const { admin } = deps;
  const [profile] = await admin.select("profiles", { eq: { id: userId } });
  if (!profile) return false;
  const settings = (profile.settings ?? {}) as Row;
  const lastSeen = profile.last_seen_at ? Date.parse(profile.last_seen_at as string) : null;
  const away = lastSeen === null ? 0 : (now.getTime() - lastSeen) / DAY;

  let push: string;
  let message: string | null = null;
  let meta: Row = {};
  let next: Date | null = nextDigest(profile, now);

  if (away >= 30) {
    // One last gentle message, then silence until they come back (11).
    if (settings.farewell_sent_at) return false;
    push = digestTexts.farewell;
    next = null;
    await admin.update("profiles", { settings: { ...settings, farewell_sent_at: now.toISOString() } }, { eq: { id: userId } });
  } else if (settings.farewell_sent_at) {
    // Back after the farewell: normal digests again from tomorrow.
    await admin.update("profiles", { settings: { ...settings, farewell_sent_at: null } }, { eq: { id: userId } });
    return digestFor(deps, userId, now);
  } else if (away >= 7) {
    push = digestTexts.away; // no AI, every 3 days
    next = nextDigest(profile, now, 3);
  } else {
    const data = await digestData(admin, userId, profile, now);
    meta = {
      item_ids: (data.open_today as Row[]).map((i) => i.id),
      idea_ids: (data.ideas as Row[]).map((i) => i.id),
      ask_ids: (data.ask_once as Row[]).map((i) => i.id),
    };
    if (data.open_count === 0 && (data.ideas as Row[]).length === 0) {
      push = digestTexts.allDone; // no strong model needed
    } else if (!hasAiConsent(profile)) {
      push = clip(`Na dziś zostało: ${(data.open_today as Row[]).map((i) => i.title).slice(0, 3).join(", ")}`, 110);
    } else {
      const res = await deps.provider.generateStructured<{ push: string; message: string }>({
        tier: tierFor({ fn: "daily_digest" }),
        system: digestPrompt,
        input: JSON.stringify(data),
        schema: digestSchema,
        maxTokens: 1024,
      });
      await recordUsage({
        rpc: async (fn, args) => {
          try {
            await admin.rpc(fn, args);
            return { error: null };
          } catch (e) {
            return { error: e };
          }
        },
      }, userId, "digest", res.model, res.usage);
      push = res.data.push.trim().replace(/\s+/g, " ");
      push = clip(push, 110);
      message = res.data.message.trim() || null;
      await resurfaced(admin, userId, data.ideas as Row[], now);
    }
  }

  await admin.insert("messages", [{
    user_id: userId,
    channel: "digest",
    role: "assistant",
    content: message ?? push,
    meta: { ...meta, push },
  }]);
  const title = settings.hide_notification_content === true ? digestTexts.hidden : push;
  for (const t of await admin.select("push_tokens", { eq: { user_id: userId } })) {
    const r = await deps.fcm.send(t.token as string, title, null, { type: "digest" });
    if (r === "unregistered") await admin.delete("push_tokens", { eq: { token: t.token, user_id: userId } });
  }
  await planNext(admin, userId, next); // none after the farewell
  return true;
}
