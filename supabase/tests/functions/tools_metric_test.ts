// log_metric (spec 10.2, 10.5) on a real database as role `authenticated`.

import { assertEquals, assertMatch } from "@std/assert";
import { forecastByDefault, metricId, runTool } from "../../functions/_shared/tools.ts";
import { ctxFor, dbTest, err, newUser, ok } from "./pg_db.ts";

const metric = (extra: Record<string, unknown> = {}) => ({
  key: "squat_kg", label: "Przysiad", unit: "kg", value: 80, meta: { sets: 5, reps: 5 },
  recorded_at: null, tile_hint: null, ...extra,
});

Deno.test("forecast on for lifted weights, off for body weight and other units", () => {
  assertEquals(forecastByDefault("squat_kg", "Przysiad", "kg"), true);
  assertEquals(forecastByDefault("body_weight_kg", "Waga", "kg"), false);
  assertEquals(forecastByDefault("weight", "Masa ciała", "kg"), false);
  assertEquals(forecastByDefault("sleep_h", "Sen", "h"), false);
  assertEquals(forecastByDefault("pushups", "Pompki", null), false);
});

dbTest("log_metric creates the metric once, adds entries and a metric tile", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const first = ok(await runTool("log_metric", metric({ tile_hint: "Siłownia" }), ctx));
  assertEquals([first.result.metric_created, first.result.tile_created, first.result.unit], [true, true, "kg"]);
  assertEquals(first.tables.sort(), ["metric_entries", "metrics", "tiles"]);
  assertEquals(first.undoIds, [first.result.metric_entry_id, first.result.tile_id]);

  const [m] = await sql`select key, label, unit, show_forecast from metrics where id = ${first.result.metric_id as string}`;
  assertEquals([m.key, m.label, m.unit, m.show_forecast], ["squat_kg", "Przysiad", "kg", true]);
  const [e] = await sql`select value, meta, recorded_at from metric_entries where id = ${first.result.metric_entry_id as string}`;
  assertEquals([Number(e.value), e.meta], [80, { sets: 5, reps: 5 }]);
  assertEquals(e.recorded_at.toISOString(), "2026-11-30T10:00:00.000Z");

  const [t] = await sql`select title, icon, blocks from tiles where id = ${first.result.tile_id as string}`;
  assertEquals([t.title, t.icon], ["Siłownia", "barbell"]);
  assertEquals(t.blocks.map((b: { type: string }) => b.type), ["status", "chart", "stat"]);
  assertEquals(t.blocks[1].source, { kind: "metric", key: "squat_kg", range_days: 56, agg: "max", bucket: "week" });

  // Second entry: same metric, same tile, no new tile in undo.
  const second = ok(await runTool("log_metric", metric({ value: 82.5, meta: null, recorded_at: "2026-11-28", tile_hint: "siłownia" }), ctx));
  assertEquals([second.result.metric_created, second.result.metric_id, second.result.tile_id], [undefined, first.result.metric_id, first.result.tile_id]);
  assertEquals(second.undoIds, [second.result.metric_entry_id]);
  const [e2] = await sql`select value, meta, recorded_at from metric_entries where id = ${second.result.metric_entry_id as string}`;
  assertEquals([Number(e2.value), e2.meta], [82.5, null]);
  assertEquals(e2.recorded_at.toISOString(), "2026-11-28T11:00:00.000Z"); // noon in Warsaw
});

// Same id as a metric made by the app's slider (`metricIdFor`, UUID v5 of
// user and key): both sides creating "energy" offline are one row, not a
// unique (user_id, key) violation that blocks the outbox.
Deno.test("metricId matches the app's UUID v5", async () => {
  assertEquals(
    await metricId("11111111-1111-1111-1111-111111111111", "energy"),
    "a0b14248-d439-52db-9501-599889d15bf9",
  );
});

dbTest("log_metric creates the metric with the app's id", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const out = ok(await runTool("log_metric", metric({ key: "energy", label: "Energia", unit: null, meta: null }), ctx));
  assertEquals(out.result.metric_id, await metricId(ctx.userId, "energy"));
});

dbTest("log_metric: body weight without forecast; no tile without a hint", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const out = ok(await runTool("log_metric", metric({ key: "body_weight_kg", label: "Waga", value: 72.4, meta: null }), ctx));
  assertEquals([out.result.tile_id, out.tables.includes("tiles")], [null, false]);
  const [m] = await sql`select show_forecast from metrics where id = ${out.result.metric_id as string}`;
  assertEquals(m.show_forecast, false);
});

dbTest("log_metric rejects bad arguments", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  ok(await runTool("log_metric", metric(), ctx));
  const cases: [Record<string, unknown>, RegExp][] = [
    [{ key: "Przysiad KG" }, /key:/],
    [{ value: "80" }, /value:/],
    [{ value: 1e9 }, /value:/],
    [{ label: "" }, /label:/],
    [{ recorded_at: "2026-12-01" }, /przyszłości/],
    [{ recorded_at: "2024-01-01" }, /recorded_at:/],
    [{ meta: { sets: 0, reps: 5 } }, /meta.sets/],
    [{ unit: "lb" }, /jest w kg/],
  ];
  for (const [extra, re] of cases) assertMatch(err(await runTool("log_metric", metric(extra), ctx)), re);
});

dbTest("delete_records undoes a metric entry", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const out = ok(await runTool("log_metric", metric(), ctx));
  ok(await runTool("delete_records", { table: "metric_entries", ids: [out.result.metric_entry_id] }, ctx));
  const [e] = await sql`select deleted_at from metric_entries where id = ${out.result.metric_entry_id as string}`;
  assertEquals(e.deleted_at !== null, true);
});
