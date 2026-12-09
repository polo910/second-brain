// Routines, events, facts, profile, search and day overview (spec 10.2),
// on a real database as role `authenticated`.

import { assert, assertEquals, assertMatch } from "@std/assert";
import { eventReminders, mentionsHealth, nextEventDate, routineLogId, routineTime, runTool } from "../../functions/_shared/tools.ts";
import { ctxFor, dbTest, err, newUser, ok, profile, today } from "./pg_db.ts";

// 2026-11-30 is a Monday.
const routine = (extra: Record<string, unknown> = {}) => ({
  title: "Mycie włosów", schedule_kind: "interval", rrule: null, interval_days: 2, quota_count: null,
  time_of_day: "evening", is_bare_minimum: false, tile_hint: null, ...extra,
});
const routineChanges = (c: Record<string, unknown>) => ({
  title: null, schedule_kind: null, rrule: null, interval_days: null, quota_count: null,
  time_of_day: null, is_bare_minimum: null, active: null, tile_id: null, ...c,
});
const event = (extra: Record<string, unknown> = {}) => ({
  title: "Urodziny mamy", date: "2026-12-10", time: null, yearly: true, remind_days_before: null, tile_hint: null, ...extra,
});
const profileChanges = (c: Record<string, unknown>) => ({
  evening_digest_at: null, day_start: null, evening_start: null, quiet_from: null, quiet_to: null,
  theme: null, main_block: null, display_name: null, ...c,
});

dbTest("create_routine computes next_due_on and files it into a routines tile", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const out = ok(await runTool("create_routine", routine({ tile_hint: "Rutyny" }), ctx));
  assertEquals(out.result.next_due_on, today);
  assertEquals(out.result.time, "19:30");
  assertEquals(out.result.tile_created, true);
  const [r] = await sql`select starts_on::text, next_due_on::text, tile_id from routines where id = ${out.result.routine_id as string}`;
  assertEquals([r.starts_on, r.next_due_on, r.tile_id], [today, today, out.result.tile_id]);
  const [t] = await sql`select blocks from tiles where id = ${out.result.tile_id as string}`;
  assertEquals(t.blocks[1], { type: "checklist", source: { kind: "routines", scope: "tile" } });

  const sat = ok(await runTool("create_routine", routine({
    title: "Paznokcie", schedule_kind: "fixed", rrule: "FREQ=WEEKLY;BYDAY=SA", interval_days: 5, time_of_day: null,
  }), ctx));
  assertEquals([sat.result.next_due_on, sat.result.time], ["2026-12-05", null]);
  // Fields of other kinds are not stored.
  const [p] = await sql`select interval_days from routines where id = ${sat.result.routine_id as string}`;
  assertEquals(p.interval_days, null);

  const quota = ok(await runTool("create_routine", routine({ schedule_kind: "quota", quota_count: 3, time_of_day: "morning" }), ctx));
  assertEquals([quota.result.next_due_on, quota.result.time], [null, "08:30"]);
});

dbTest("create_routine rejects bad schedules", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const cases: [Record<string, unknown>, RegExp][] = [
    [{ schedule_kind: "fixed", rrule: null }, /fixed wymaga rrule/],
    [{ schedule_kind: "fixed", rrule: "FREQ=WEEKLY;COUNT=3" }, /rrule:/],
    [{ schedule_kind: "fixed", rrule: "FREQ=MONTHLY;BYDAY=1MO" }, /rrule:/],
    [{ interval_days: null }, /interval_days/],
    [{ interval_days: 0 }, /interval_days/],
    [{ schedule_kind: "quota", quota_count: null }, /quota_count/],
    [{ time_of_day: "noc" }, /time_of_day/],
  ];
  for (const [extra, re] of cases) assertMatch(err(await runTool("create_routine", routine(extra), ctx)), re);
});

dbTest("log_routine logs once per day and moves next_due_on", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const id = ok(await runTool("create_routine", routine(), ctx)).result.routine_id as string;

  const first = ok(await runTool("log_routine", { routine_id: id, done_on: null }, ctx));
  assertEquals([first.result.done_on, first.result.next_due_on], [today, "2026-12-02"]);
  assertEquals(first.undoIds.length, 1);
  const again = ok(await runTool("log_routine", { routine_id: id, done_on: today }, ctx));
  assertEquals([again.result.already_done, again.undoIds], [true, []]);
  assertEquals((await sql`select count(*)::int as n from routine_logs where routine_id = ${id}`)[0].n, 1);
  assertEquals((await sql`select next_due_on::text from routines where id = ${id}`)[0].next_due_on, "2026-12-02");

  assertMatch(err(await runTool("log_routine", { routine_id: id, done_on: "2026-12-01" }, ctx)), /przyszłego/);
  assertMatch(err(await runTool("log_routine", { routine_id: id, done_on: "2026-11-01" }, ctx)), /7 dni/);
  const other = ctxFor(sql, await newUser(sql));
  assertMatch(err(await runTool("log_routine", { routine_id: id, done_on: null }, other)), /Nie znaleziono/);
});

// Same id as the app (UUID v5 of routine and day, `routineLogId` in
// block_values.dart): a check-off offline on the phone and a log by the AI
// on the same day are one row, not a unique violation that blocks the outbox.
Deno.test("routineLogId matches the app's UUID v5", async () => {
  assertEquals(
    await routineLogId("11111111-1111-1111-1111-111111111111", "2026-12-09"),
    "0e133647-dfb2-58e6-ae37-f06bc001c47c",
  );
});

dbTest("log_routine uses the app's id, so an offline check-off of the same day merges", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const id = ok(await runTool("create_routine", routine(), ctx)).result.routine_id as string;
  const out = ok(await runTool("log_routine", { routine_id: id, done_on: null }, ctx));
  const expected = await routineLogId(id, today);
  assertEquals(out.undoIds, [expected]);
  // The app's later upsert of its own offline log (same id) is accepted.
  await sql`insert into routine_logs (id, user_id, routine_id, done_on)
    values (${expected}, ${ctx.userId}, ${id}, ${today})
    on conflict (id) do update set done_at = excluded.done_at`;
  assertEquals((await sql`select count(*)::int as n from routine_logs where routine_id = ${id}`)[0].n, 1);
});

dbTest("update_routine recomputes the schedule and pauses", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const id = ok(await runTool("create_routine", routine(), ctx)).result.routine_id as string;
  ok(await runTool("log_routine", { routine_id: id, done_on: null }, ctx));

  const longer = ok(await runTool("update_routine", { routine_id: id, changes: routineChanges({ interval_days: 3 }) }, ctx));
  assertEquals(longer.result.next_due_on, "2026-12-03");

  assertMatch(
    err(await runTool("update_routine", { routine_id: id, changes: routineChanges({ schedule_kind: "fixed" }) }, ctx)),
    /fixed wymaga rrule/,
  );
  const fixed = ok(await runTool("update_routine", {
    routine_id: id, changes: routineChanges({ schedule_kind: "fixed", rrule: "FREQ=DAILY" }),
  }, ctx));
  assertEquals(fixed.result.next_due_on, "2026-12-01"); // done today, next is tomorrow
  const [r] = await sql`select schedule_kind, rrule, interval_days from routines where id = ${id}`;
  assertEquals([r.schedule_kind, r.rrule, r.interval_days], ["fixed", "FREQ=DAILY", null]);

  ok(await runTool("update_routine", { routine_id: id, changes: routineChanges({ active: false, time_of_day: "07:15" }) }, ctx));
  const [p] = await sql`select active, time_of_day from routines where id = ${id}`;
  assertEquals([p.active, p.time_of_day], [false, "07:15"]);
  assertMatch(err(await runTool("update_routine", { routine_id: id, changes: routineChanges({}) }, ctx)), /nic do zmiany/);
});

dbTest("create_event stores the event and future server reminders", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const out = ok(await runTool("create_event", event({ tile_hint: "Urodziny" }), ctx));
  assertEquals(out.result.next_date, "2026-12-10");
  // day_start 08:00 + 60 min in Warsaw (UTC+1 in December).
  assertEquals(out.result.reminders, ["2026-12-03T08:00:00.000Z", "2026-12-09T08:00:00.000Z", "2026-12-10T08:00:00.000Z"]);
  const rem = await sql`select fire_at, title, body, source_type from reminders where source_id = ${out.result.event_id as string} order by fire_at`;
  assertEquals(rem.map((r) => r.body), ["Urodziny mamy za 7 dni", "Jutro: Urodziny mamy", "Dziś: Urodziny mamy"]);
  assertEquals(rem[0].source_type, "event");
  const [e] = await sql`select remind_days_before, yearly, tile_id from events where id = ${out.result.event_id as string}`;
  assertEquals([e.remind_days_before, e.yearly, e.tile_id], [[7, 1, 0], true, out.result.tile_id]);

  // Reminders already in the past are skipped; a past yearly date rolls to next year.
  const soon = ok(await runTool("create_event", event({ title: "Wizyta", date: "2026-12-03", yearly: false, remind_days_before: [7, 1] }), ctx));
  assertEquals(soon.result.reminders, ["2026-12-02T08:00:00.000Z"]);
  const yearly = ok(await runTool("create_event", event({ date: "2025-12-29" }), ctx));
  assertEquals(yearly.result.next_date, "2026-12-29");

  assertMatch(err(await runTool("create_event", event({ remind_days_before: [1, 2, 3, 4, 5, 6] }), ctx)), /do 5/);
  assertMatch(err(await runTool("create_event", event({ date: "2020-01-01" }), ctx)), /data musi być/);
  assertMatch(err(await runTool("create_event", event({ time: "9:00" }), ctx)), /HH:MM/);
});

Deno.test("event dates and reminder times", () => {
  assertEquals(nextEventDate("2024-02-29", true, "2026-11-30"), "2027-02-28");
  assertEquals(nextEventDate("2024-02-29", true, "2028-01-10"), "2028-02-29");
  assertEquals(nextEventDate("2026-11-29", false, "2026-11-30"), null);
  // Day of the switch to summer time: 09:00 local is 07:00 UTC.
  assertEquals(
    eventReminders("2027-03-28", [0], profile, new Date("2027-01-01T00:00:00Z")),
    [{ fire_at: "2027-03-28T07:00:00.000Z", days: 0 }],
  );
  assertEquals(routineTime("afternoon", profile), "14:00");
  assertEquals(routineTime("21:15", profile), "21:15");
  assertEquals(routineTime(null, profile), null);
});

Deno.test("health filter for remembered facts", () => {
  for (const f of [
    "Bierze leki na ADHD", "Ma depresję", "Chodzi do psychiatry w czwartki", "Ma cukrzycę typu 1",
    "Bierze 20mg rano", "Jest w ciąży", "Ma terapię we wtorki", "Ma zdiagnozowany autyzm",
  ]) assert(mentionsHealth(f), f);
  for (const f of [
    "Ma lekcje gitary we wtorki", "Lubi mgłę nad jeziorem", "Ma psa o imieniu Burek",
    "Pracuje na tablecie", "Gra w tenisa w soboty", "Chorwacja to ulubione wakacje",
  ]) assert(!mentionsHealth(f), f);
});

dbTest("remember_fact and forget_fact", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  const f = ok(await runTool("remember_fact", { fact: "Ma psa Burka", fact_id: null }, ctx));
  ok(await runTool("remember_fact", { fact: "Ma psa Burka i kota Mruczka", fact_id: f.result.fact_id }, ctx));
  assertEquals((await sql`select fact from memory_facts where user_id = ${user}`).map((r) => r.fact), ["Ma psa Burka i kota Mruczka"]);

  assertMatch(err(await runTool("remember_fact", { fact: "Bierze leki na ADHD", fact_id: null }, ctx)), /zdrowiu/);
  const other = ctxFor(sql, await newUser(sql));
  assertMatch(err(await runTool("forget_fact", { fact_id: f.result.fact_id }, other)), /Nie znaleziono/);
  assertMatch(err(await runTool("remember_fact", { fact: "x", fact_id: f.result.fact_id }, other)), /Nie znaleziono/);

  ok(await runTool("forget_fact", { fact_id: f.result.fact_id }, ctx));
  assertEquals((await sql`select count(*)::int as n from memory_facts where user_id = ${user}`)[0].n, 0);
});

dbTest("update_profile validates times and the main block", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  ok(await runTool("update_profile", {
    changes: profileChanges({
      evening_digest_at: "20:00", theme: "warm",
      main_block: { label: "zajęcia", days: [5, 1, 2, 2], from: "09:00", to: "16:00" },
    }),
  }, ctx));
  const [p] = await sql`select evening_digest_at::text, theme, main_block from profiles where id = ${user}`;
  assertEquals([p.evening_digest_at, p.theme], ["20:00:00", "warm"]);
  assertEquals(p.main_block, { label: "zajęcia", days: [1, 2, 5], from: "09:00", to: "16:00" });

  assertMatch(err(await runTool("update_profile", { changes: profileChanges({ quiet_from: "24:00" }) }, ctx)), /HH:MM/);
  assertMatch(err(await runTool("update_profile", {
    changes: profileChanges({ main_block: { label: "praca", days: [1], from: "17:00", to: "09:00" } }),
  }, ctx)), /from musi być przed to/);
  assertMatch(err(await runTool("update_profile", { changes: profileChanges({ theme: "neon" }) }, ctx)), /theme/);
  assertMatch(err(await runTool("update_profile", { changes: profileChanges({}) }, ctx)), /nic do zmiany/);
});

dbTest("search finds own records across tables", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  ok(await runTool("add_items", {
    items: [{ kind: "shopping", title: "mleko", details: null, due_date: null, due_time: null, due_window: null, estimated_min: null, priority: null }],
    tile_id: null, tile_hint: null,
  }, ctx));
  ok(await runTool("create_event", event(), ctx));
  const hits = ok(await runTool("search", { query: "mleka", tables: null }, ctx)).result.hits as Record<string, unknown>[];
  assertEquals(hits.map((h) => [h.source, h.title]), [["items", "mleko"]]);
  assert(!("score" in hits[0]));
  const other = ctxFor(sql, await newUser(sql));
  assertEquals(ok(await runTool("search", { query: "mleko", tables: ["items"] }, other)).result.hits, []);
  assertMatch(err(await runTool("search", { query: "mleko", tables: ["messages"] }, ctx)), /tables/);
});

dbTest("get_day_overview gathers the day", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  const item = (title: string, due_date: string | null, due_time: string | null = null) => ({
    kind: "task", title, details: null, due_date, due_time, due_window: null, estimated_min: null, priority: null,
  });
  ok(await runTool("add_items", {
    items: [item("Pranie", today, "18:00"), item("Rachunki", "2026-11-28"), item("Dentysta", "2026-12-01"), item("Kiedyś", null)],
    tile_id: null, tile_hint: null,
  }, ctx));
  const hair = ok(await runTool("create_routine", routine(), ctx)).result.routine_id as string;
  ok(await runTool("create_routine", routine({ title: "Paznokcie", schedule_kind: "fixed", rrule: "FREQ=WEEKLY;BYDAY=SA" }), ctx));
  ok(await runTool("create_routine", routine({ title: "Trening", schedule_kind: "quota", quota_count: 3, time_of_day: null }), ctx));
  ok(await runTool("log_routine", { routine_id: hair, done_on: null }, ctx));
  ok(await runTool("create_event", event({ title: "Imieniny", date: "2026-12-01", yearly: false }), ctx));
  ok(await runTool("remember_fact", { fact: "Pracuje zdalnie", fact_id: null }, ctx));
  const withBlock = { ...ctx, profile: { ...profile, main_block: { label: "praca", days: [1, 2], from: "09:00", to: "17:00" } } };

  const todayView = ok(await runTool("get_day_overview", { date: today }, withBlock)).result;
  assertEquals(todayView.weekday, 1);
  assertEquals((todayView.main_block as { label: string }).label, "praca");
  // Windows for planning, from the profile (day 08:00, evening 19:30, quiet 22:30) and the main block.
  assertEquals(todayView.windows, {
    morning: "08:00–12:00", afternoon: "12:00–19:30", evening: "19:30–22:30",
    before_main: "08:00–09:00", after_main: "17:00–19:30",
  });
  // Earlier unfinished tasks stay on today's list; tasks with a time come first.
  assertEquals((todayView.tasks as { title: string }[]).map((t) => t.title), ["Pranie", "Rachunki"]);
  assertEquals((todayView.routines as Record<string, unknown>[]).map((r) => [r.title, r.done, r.note ?? null]), [
    ["Mycie włosów", true, null],
    ["Trening", false, "0 z 3 w tym tygodniu"],
  ]);
  assertEquals(todayView.events, []);
  assertEquals((todayView.facts as { fact: string }[]).map((f) => f.fact), ["Pracuje zdalnie"]);

  const tomorrow = ok(await runTool("get_day_overview", { date: "2026-12-01" }, ctx)).result;
  assertEquals(Object.keys(tomorrow.windows as object), ["morning", "afternoon", "evening"]);
  assertEquals((tomorrow.tasks as { title: string }[]).map((t) => t.title), ["Dentysta"]);
  assertEquals((tomorrow.events as { title: string }[]).map((e) => e.title), ["Imieniny"]);
  assertEquals((tomorrow.routines as { title: string }[]).map((r) => r.title), ["Trening"]);

  const saturday = ok(await runTool("get_day_overview", { date: "2026-12-05" }, ctx)).result;
  assertEquals((saturday.routines as { title: string }[]).map((r) => r.title).sort(), ["Mycie włosów", "Paznokcie", "Trening"]);
});

dbTest("get_day_overview shows the phone calendar only when the app sent it", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const without = ok(await runTool("get_day_overview", { date: today }, ctx)).result;
  assert(!("calendar" in without));
  const withCalendar = {
    ...ctx,
    calendar: [
      { title: "Dentysta", date: today, start: "16:00", end: "16:30" },
      { title: "Wyjazd", date: today, start: null, end: null },
      { title: "Wykład", date: today, start: "10:15", end: "11:45" },
      { title: "Jutro", date: "2026-12-01", start: "09:00", end: null },
    ],
  };
  const view = ok(await runTool("get_day_overview", { date: today }, withCalendar)).result;
  assertEquals(view.calendar, [
    { title: "Wyjazd", start: null, end: null },
    { title: "Wykład", start: "10:15", end: "11:45" },
    { title: "Dentysta", start: "16:00", end: "16:30" },
  ]);
  // Read only: nothing lands in the user's events.
  assertEquals(ok(await runTool("get_day_overview", { date: "2026-12-01" }, withCalendar)).result.events, []);
});
