// daily_digest (spec 11) with a scripted strong model, fake FCM and a real
// database (service_role, like the function with the secret key).

import { assert, assertEquals } from "@std/assert";
import { digestAt, digestTexts, nextDigest, runDigest } from "../../functions/daily_digest/digest.ts";
import { aiConsentVersion } from "../../functions/_shared/consent.ts";
import type { SendResult } from "../../functions/_shared/fcm.ts";
import { ScriptedProvider } from "../../functions/_shared/llm_provider.ts";
import { userToday } from "../../functions/_shared/context.ts";
import { digestPrompt } from "../../functions/_shared/prompts.ts";
import { addDays } from "../../functions/_shared/schedule.ts";
import { dbTest, newUser, pgDb, type Sql } from "./pg_db.ts";

class FakeSender {
  sent: { token: string; title: string; data?: Record<string, string> }[] = [];
  send(token: string, title: string, _body: string | null, data?: Record<string, string>): Promise<SendResult> {
    this.sent.push({ token, title, data });
    return Promise.resolve("ok");
  }
}

async function userWithDigestDue(sql: Sql, opts: { consent?: boolean; lastSeenDaysAgo?: number } = {}) {
  const user = await newUser(sql);
  await sql`update profiles set
      ai_consent_at = ${opts.consent === false ? null : new Date()}, ai_consent_version = ${aiConsentVersion},
      last_seen_at = ${opts.lastSeenDaysAgo == null ? null : new Date(Date.now() - opts.lastSeenDaysAgo * 86_400_000)}
    where id = ${user}`;
  await sql`insert into reminders (user_id, source_type, fire_at, title)
    values (${user}, 'digest', now() - interval '1 minute', 'Podsumowanie')`;
  await sql`insert into push_tokens (token, user_id, platform) values (${"tok-" + user}, ${user}, 'android')`;
  return user;
}

const run = (sql: Sql, provider = new ScriptedProvider([], []), fcm = new FakeSender()) =>
  runDigest({ admin: pgDb(sql, null), provider, fcm, now: () => new Date() }).then((r) => ({ r, provider, fcm }));

const pushFor = (fcm: FakeSender, user: string) => fcm.sent.filter((s) => s.token === "tok-" + user).map((s) => s.title);

Deno.test("next digest time: tomorrow at evening_digest_at in the user's zone", () => {
  const p = { timezone: "Europe/Warsaw", evening_digest_at: "20:00:00" };
  assertEquals(digestAt(p, "2026-12-01").toISOString(), "2026-12-01T19:00:00.000Z");
  assertEquals(digestAt(p, "2027-03-28").toISOString(), "2027-03-28T18:00:00.000Z"); // summer time
});

dbTest("open tasks: strong model writes push and chat message with ids; next digest planned", async (sql) => {
  const user = await userWithDigestDue(sql);
  const [item] = await sql`insert into items (user_id, kind, title, due_date)
    values (${user}, 'task', 'Pranie', current_date - 1) returning id`;
  const provider = new ScriptedProvider([], [{
    push: "Zostało pranie — może jutro rano?",
    message: "Dziś zostało pranie. Przenieść je na jutro?",
  }]);
  const { fcm } = await run(sql, provider);

  const req = provider.requests[0] as { tier: string; input: string };
  assertEquals(req.tier, "strong");
  assertEquals(JSON.parse(req.input).open_today, [{ id: item.id, title: "Pranie" }]);
  assertEquals(pushFor(fcm, user), ["Zostało pranie — może jutro rano?"]);
  // A tap opens the chat with this summary (spec 2 C).
  assertEquals(fcm.sent.find((s) => s.token === "tok-" + user)!.data, { type: "digest" });
  const [m] = await sql`select content, channel, meta from messages where user_id = ${user}`;
  assertEquals([m.channel, m.content], ["digest", "Dziś zostało pranie. Przenieść je na jutro?"]);
  assertEquals(m.meta.item_ids, [item.id]);
  const next = await sql`select fire_at from reminders where user_id = ${user} and source_type = 'digest' and sent_at is null`;
  assertEquals(next.length, 1);
  assert(next[0].fire_at > new Date(Date.now() + 3600_000));
  const [u] = await sql`select requests from ai_usage where user_id = ${user} and purpose = 'digest'`;
  assertEquals(u.requests, 1);
});

dbTest("3 days after the due date the digest asks once: move to 'kiedyś' or delete (spec 4.2)", async (sql) => {
  const user = await userWithDigestDue(sql);
  const today = userToday({ timezone: "Europe/Warsaw", day_rollover: "04:00" }, new Date());
  const [old] = await sql`insert into items (user_id, kind, title, due_date)
    values (${user}, 'task', 'Rachunki', ${addDays(today, -3)}::date) returning id`;
  await sql`insert into items (user_id, kind, title, due_date) values
    (${user}, 'task', 'Pranie', ${addDays(today, -2)}::date),
    (${user}, 'task', 'Paczka', ${addDays(today, -4)}::date)`;
  const provider = new ScriptedProvider([], [{ push: "Zostały 3 rzeczy", message: "Rachunki: przełożyć na kiedyś czy usunąć?" }]);
  await run(sql, provider);
  const input = JSON.parse((provider.requests[0] as { input: string }).input);
  // Only the task exactly 3 days past its date: the day before and after it is not asked about.
  assertEquals(input.ask_once, [{ id: old.id, title: "Rachunki" }]);
  assertEquals(input.open_count, 3);
  const [m] = await sql`select meta from messages where user_id = ${user}`;
  assertEquals(m.meta.ask_ids, [old.id]);
  assert(digestPrompt.includes("ask_once"));
});

dbTest("everything done: short confirmation without the model", async (sql) => {
  const user = await userWithDigestDue(sql);
  await sql`insert into items (user_id, kind, title, due_date, done_at) values (${user}, 'task', 'Pranie', current_date, now())`;
  const { provider, fcm } = await run(sql);
  assertEquals(provider.requests.length, 0);
  assertEquals(pushFor(fcm, user), [digestTexts.allDone]);
});

dbTest("away 7+ days: fixed text every 3 days; 30+ days: one farewell, then silence", async (sql) => {
  const away = await userWithDigestDue(sql, { lastSeenDaysAgo: 8 });
  await sql`insert into items (user_id, kind, title, due_date) values (${away}, 'task', 'Pranie', current_date - 1)`;
  const gone = await userWithDigestDue(sql, { lastSeenDaysAgo: 31 });
  const { provider, fcm } = await run(sql);
  assertEquals(provider.requests.length, 0);
  assertEquals(pushFor(fcm, away), [digestTexts.away]);
  assertEquals(pushFor(fcm, gone), [digestTexts.farewell]);
  const [n] = await sql`select fire_at from reminders where user_id = ${away} and sent_at is null`;
  assert(n.fire_at > new Date(Date.now() + 2 * 86_400_000), "in 3 days");
  assertEquals((await sql`select count(*)::int as n from reminders where user_id = ${gone} and sent_at is null`)[0].n, 0);
  // Even if a digest row shows up again, no second farewell.
  await sql`insert into reminders (user_id, source_type, fire_at, title) values (${gone}, 'digest', now() - interval '2 minutes', 'x')`;
  const second = await run(sql);
  assertEquals(pushFor(second.fcm, gone), []);
});

dbTest("no AI consent: fixed text, no model call; hidden content respected", async (sql) => {
  const user = await userWithDigestDue(sql, { consent: false });
  await sql`insert into items (user_id, kind, title, due_date) values (${user}, 'task', 'Pranie', current_date - 1)`;
  const hidden = await userWithDigestDue(sql);
  await sql`update profiles set settings = '{"hide_notification_content": true}' where id = ${hidden}`;
  const { provider, fcm } = await run(sql);
  assertEquals(provider.requests.length, 0);
  assertEquals(pushFor(fcm, user), ["Na dziś zostało: Pranie"]);
  assertEquals(pushFor(fcm, hidden), [digestTexts.hidden]);
});

dbTest("ideas come back: in the digest, then +14 days, after two returns never alone", async (sql) => {
  const user = await userWithDigestDue(sql);
  const [idea] = await sql`insert into items (user_id, kind, title, resurface_at)
    values (${user}, 'idea', 'Apka do roślin', now() - interval '1 hour') returning id`;
  const run1 = await run(sql, new ScriptedProvider([], [{ push: "Pomysł z wtorku: apka do roślin", message: "Wracamy do pomysłu?" }]));
  const sent = JSON.parse((run1.provider.requests[0] as { input: string }).input);
  assertEquals(sent.ideas, [{ id: idea.id, title: "Apka do roślin" }]);
  let [row] = await sql`select resurface_count, resurface_at from items where id = ${idea.id}`;
  assertEquals(row.resurface_count, 1);
  assert(row.resurface_at > new Date(Date.now() + 13 * 86_400_000), "+14 days");

  // Second return: due again, digest runs → stays in its tile for good.
  await sql`update items set resurface_at = now() - interval '1 minute' where id = ${idea.id}`;
  await sql`insert into reminders (user_id, source_type, fire_at, title) values (${user}, 'digest', now() - interval '1 minute', 'P')`;
  await run(sql, new ScriptedProvider([], [{ push: "Jeszcze ten pomysł", message: "Zostawiam go w kafelku." }]));
  [row] = await sql`select resurface_count, resurface_at from items where id = ${idea.id}`;
  assertEquals([row.resurface_count, row.resurface_at], [2, null]);
});

dbTest("batches of 20 users per run (spec 8.2 limits); the rest next run, nobody twice", async (sql) => {
  const users: string[] = [];
  for (let i = 0; i < 25; i++) users.push(await userWithDigestDue(sql));
  const pushed = (fcm: FakeSender) => users.filter((u) => pushFor(fcm, u).length > 0);
  const first = await run(sql);
  assertEquals(pushed(first.fcm).length, 20);
  const second = await run(sql);
  assertEquals(pushed(second.fcm).length, 5);
  const all = [...pushed(first.fcm), ...pushed(second.fcm)];
  assertEquals(new Set(all).size, 25, "everyone exactly once");
  for (const u of users) assertEquals(pushFor(first.fcm, u).length + pushFor(second.fcm, u).length, 1);
  assertEquals(pushed((await run(sql)).fcm).length, 0);
});

Deno.test("digest time in any zone: DST change days, 30- and 45-minute offsets (spec 8.2 pkt 9)", () => {
  const at = (timezone: string, time: string, day: string) =>
    digestAt({ timezone, evening_digest_at: time }, day).toISOString();
  // Warsaw: the days the clocks change, and a time inside the spring gap / autumn repeat.
  assertEquals(at("Europe/Warsaw", "20:00:00", "2027-10-31"), "2027-10-31T19:00:00.000Z");
  assertEquals(at("Europe/Warsaw", "02:30:00", "2027-03-28"), "2027-03-28T01:30:00.000Z"); // 03:30 local, after the gap
  assertEquals(at("Europe/Warsaw", "02:30:00", "2027-10-31"), "2027-10-31T00:30:00.000Z"); // first of the two 02:30
  // Adelaide (+10:30 summer, +9:30 winter), also on its DST start day.
  assertEquals(at("Australia/Adelaide", "21:00:00", "2026-12-10"), "2026-12-10T10:30:00.000Z");
  assertEquals(at("Australia/Adelaide", "21:00:00", "2027-07-01"), "2027-07-01T11:30:00.000Z");
  assertEquals(at("Australia/Adelaide", "21:00:00", "2027-10-03"), "2027-10-03T10:30:00.000Z");
  // Kathmandu (+5:45), Chatham (+13:45 summer, +12:45 winter).
  assertEquals(at("Asia/Kathmandu", "20:00:00", "2026-12-10"), "2026-12-10T14:15:00.000Z");
  assertEquals(at("Pacific/Chatham", "21:00:00", "2026-12-10"), "2026-12-10T07:15:00.000Z");
  assertEquals(at("Pacific/Chatham", "21:00:00", "2027-07-01"), "2027-07-01T08:15:00.000Z");
});

dbTest("push is at most 110 characters (spec 11), emoji kept whole", async (sql) => {
  const user = await userWithDigestDue(sql);
  await sql`insert into items (user_id, kind, title, due_date) values (${user}, 'task', 'Pranie', current_date - 1)`;
  const provider = new ScriptedProvider([], [{ push: "Dziś " + "😊".repeat(80), message: "Krótko." }]);
  const { fcm } = await run(sql, provider);
  const [push] = pushFor(fcm, user);
  assert(push.length <= 110, String(push.length));
  assert(push.endsWith("…"));
  assert(!/[\uD800-\uDBFF](?![\uDC00-\uDFFF])/.test(push), "half an emoji");
});

dbTest("three failures (an outage) skip one evening, not all of them", async (sql) => {
  const user = await userWithDigestDue(sql);
  // `on conflict do nothing` planned one for the new account; keep only the due one.
  await sql`delete from reminders where user_id = ${user} and fire_at > now()`;
  await sql`insert into items (user_id, kind, title, due_date) values (${user}, 'task', 'Pranie', current_date - 1)`;
  const pending = () => sql`select fire_at, attempts from reminders
    where user_id = ${user} and source_type = 'digest' and sent_at is null`;
  for (let i = 1; i <= 3; i++) {
    const { fcm } = await run(sql); // the scripted model has no answer: it throws
    assertEquals(pushFor(fcm, user), []);
    const [row] = await pending();
    if (i < 3) assertEquals([row.attempts, row.fire_at < new Date()], [i, true]);
  }
  const rows = await pending();
  assertEquals(rows.length, 1);
  assertEquals(rows[0].attempts, 0);
  assert(rows[0].fire_at > new Date(), "the next evening is planned");
});

dbTest("a row that failed three times before this fix is planned again when the user comes back", async (sql) => {
  const user = await userWithDigestDue(sql);
  await sql`delete from reminders where user_id = ${user} and fire_at > now()`;
  await sql`update reminders set attempts = 3 where user_id = ${user} and source_type = 'digest'`;
  await sql`update profiles set last_seen_at = now() where id = ${user}`;
  const rows = await sql`select fire_at from reminders where user_id = ${user} and source_type = 'digest' and sent_at is null`;
  assertEquals(rows.length, 1);
  assert(rows[0].fire_at > new Date());
});

Deno.test("digest after midnight: the next one is a day later, not the one being sent", () => {
  const p = { timezone: "Europe/Warsaw", day_rollover: "04:00", evening_digest_at: "00:30" };
  const now = new Date("2026-12-22T23:30:10Z"); // 00:30:10 on the 23rd, still the user's 22nd
  assertEquals(nextDigest(p, now).toISOString(), "2026-12-23T23:30:00.000Z");
  assertEquals(nextDigest(p, now, 3).toISOString(), "2026-12-24T23:30:00.000Z");
  const evening = { ...p, evening_digest_at: "21:00" };
  assertEquals(nextDigest(evening, new Date("2026-12-22T20:00:30Z")).toISOString(), "2026-12-23T20:00:00.000Z");
});
