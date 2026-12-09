// Spec 11: a clock time given outright inside quiet hours still fires, and
// the assistant warns ("to w Twojej ciszy nocnej, przypomnę mimo to"). The
// tool result carries the note, so the warning does not depend on the model
// noticing the quiet hours in the context.

import { assert, assertEquals } from "@std/assert";
import { quietHoursNote, runTool } from "../../functions/_shared/tools.ts";
import { ctxFor, dbTest, newUser, ok, today } from "./pg_db.ts";

Deno.test("quietHoursNote: inside 22:30–7:30 (across midnight), not outside or for parts of the day", () => {
  const p = { quiet_from: "22:30:00", quiet_to: "07:30:00" };
  for (const t of ["23:00", "22:30:00", "00:15", "07:29"]) {
    assert(quietHoursNote([t], p).quiet_hours_note, t);
  }
  for (const t of ["22:29", "07:30", "12:00", "evening", "morning", null, undefined]) {
    assertEquals(quietHoursNote([t], p), {}, String(t));
  }
  // Defaults when the profile has no quiet hours; the note names them.
  assertEquals(
    quietHoursNote([null, "23:00:00"], {}).quiet_hours_note,
    "23:00 wypada w ciszy nocnej (22:30–07:30); przypomnę mimo to. Powiedz to użytkownikowi krótko.",
  );
  // Quiet hours that do not cross midnight.
  const day = { quiet_from: "13:00", quiet_to: "15:00" };
  assert(quietHoursNote(["14:00"], day).quiet_hours_note);
  assertEquals(quietHoursNote(["23:00"], day), {});
});

const item = (extra: Record<string, unknown> = {}) => ({
  kind: "task", title: "Wyjąć pranie", details: null, due_date: today, due_time: null,
  due_window: null, estimated_min: null, priority: null, ...extra,
});

dbTest("add_items / update_item: a time in quiet hours comes back with a note", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const late = ok(await runTool("add_items", { items: [item({ due_time: "23:00" })], tile_id: null, tile_hint: null }, ctx));
  assert(String(late.result.quiet_hours_note).startsWith("23:00 wypada w ciszy nocnej"));
  const day = ok(await runTool("add_items", { items: [item({ due_time: "18:00" })], tile_id: null, tile_hint: null }, ctx));
  assertEquals(day.result.quiet_hours_note, undefined);

  const id = (day.result.item_ids as string[])[0];
  const moved = ok(await runTool("update_item", { item_id: id, changes: { due_time: "06:00" }, clear: null }, ctx));
  assert(moved.result.quiet_hours_note);
  const renamed = ok(await runTool("update_item", { item_id: id, changes: { title: "Pranie" }, clear: null }, ctx));
  assertEquals(renamed.result.quiet_hours_note, undefined);
});

dbTest("create_routine / update_routine: an outright late time gets the note, evening does not", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const routine = (time: string) => ({
    title: "Leki", schedule_kind: "fixed", rrule: "FREQ=DAILY", interval_days: null, quota_count: null,
    time_of_day: time, is_bare_minimum: null, tile_hint: null,
  });
  const late = ok(await runTool("create_routine", routine("23:15"), ctx));
  assert(late.result.quiet_hours_note);
  const evening = ok(await runTool("create_routine", routine("evening"), ctx));
  assertEquals(evening.result.quiet_hours_note, undefined);
  const changed = ok(await runTool(
    "update_routine",
    { routine_id: evening.result.routine_id, changes: { time_of_day: "05:30" } },
    ctx,
  ));
  assert(changed.result.quiet_hours_note);
});
