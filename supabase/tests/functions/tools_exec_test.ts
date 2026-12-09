// Tool execution on a real database (spec 10.2), as role `authenticated`
// with RLS. Runs under supabase/tests/run.sh, which sets PG_TEST_URL.

import { assert, assertEquals, assertMatch } from "@std/assert";
import { runTool, type ToolCtx, validateBlocks } from "../../functions/_shared/tools.ts";
import { ctxFor, dbTest, err, newUser, ok, profile, today } from "./pg_db.ts";

const block = (type: string, extra: Record<string, unknown> = {}) => ({
  type, variant: null, source: null, max_visible: null, label: null,
  metric_key: null, min: null, max: null, step: null, ...extra,
});
const src = (kind: string, extra: Record<string, unknown> = {}) => ({
  kind, scope: null, item_kind: null, key: null, range_days: null,
  agg: null, bucket: null, limit: null, filter: null, ...extra,
});
const tileArgs = (extra: Record<string, unknown> = {}) => ({
  key: "gym", title: "Siłownia", icon: "dumbbell", tint: "lavender", size: "medium", pinned: null,
  blocks: [block("status"), block("checklist", { source: src("routines", { scope: "tile" }) })],
  ...extra,
});
const item = (extra: Record<string, unknown> = {}) => ({
  kind: "task", title: "Pranie", details: null, due_date: null, due_time: null,
  due_window: null, estimated_min: null, priority: null, ...extra,
});

dbTest("create_tile stores normalized blocks and resolves icon aliases", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const out = ok(await runTool("create_tile", tileArgs(), ctx));
  assertEquals(out.result.existed, false);
  assertEquals(out.tables, ["tiles"]);
  const [t] = await sql`select * from tiles where id = ${out.result.tile_id as string}`;
  assertEquals(t.icon, "barbell");
  assertEquals(t.blocks, [{ type: "status" }, { type: "checklist", source: { kind: "routines", scope: "tile" } }]);
  // New tiles go after the two default tiles.
  assert(t.position > 0);

  const unknownIcon = ok(await runTool("create_tile", tileArgs({ key: "x", icon: "unicorn" }), ctx));
  assertEquals(unknownIcon.result.icon, "sparkle");
});

dbTest("create_tile: same tint as the last tile → the least used one (spec 6)", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  // Defaults: Na dziś (sky) and Bare minimum (mint).
  const first = ok(await runTool("create_tile", tileArgs({ tint: "lavender" }), ctx));
  const [a] = await sql`select tint from tiles where id = ${first.result.tile_id as string}`;
  assertEquals(a.tint, "lavender");
  // Same as the last tile: blush is the first of the unused ones.
  const second = ok(await runTool("create_tile", tileArgs({ key: "run", tint: "lavender" }), ctx));
  const [b] = await sql`select tint from tiles where id = ${second.result.tile_id as string}`;
  assertEquals(b.tint, "blush");
  // A different tint than the last tile stays as asked, even if used.
  const third = ok(await runTool("create_tile", tileArgs({ key: "read", tint: "lavender" }), ctx));
  const [c] = await sql`select tint from tiles where id = ${third.result.tile_id as string}`;
  assertEquals(c.tint, "lavender");
  // Archived tiles do not count as the last one.
  await sql`update tiles set state = 'archived' where id = ${third.result.tile_id as string}`;
  const fourth = ok(await runTool("create_tile", tileArgs({ key: "walk", tint: "blush" }), ctx));
  const [d] = await sql`select tint from tiles where id = ${fourth.result.tile_id as string}`;
  assertEquals(d.tint, "sand");
});

dbTest("create_tile: tint differs from both dashboard neighbours, not the highest position (spec 6, 4.5)", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const tintOf = async (out: { result: Record<string, unknown> }) =>
    (await sql`select tint from tiles where id = ${out.result.tile_id as string}`)[0].tint;
  // Next to Bare minimum (mint, always last): mint is taken by the neighbour.
  const mint = ok(await runTool("create_tile", tileArgs({ key: "a", tint: "mint" }), ctx));
  assertEquals(await tintOf(mint), "blush");
  await sql`update tiles set tint = 'lavender' where id = ${mint.result.tile_id as string}`;
  const sky = ok(await runTool("create_tile", tileArgs({ key: "b", tint: "sky" }), ctx));
  assertEquals(await tintOf(sky), "sky");
  await sql`update tiles set state = 'sleeping' where id = ${sky.result.tile_id as string}`;
  // The sleeping tile has the highest position but stands after the new one;
  // the tile right before it is lavender.
  const nextToLavender = ok(await runTool("create_tile", tileArgs({ key: "c", tint: "lavender" }), ctx));
  assert((await tintOf(nextToLavender)) !== "lavender");
  // A tile pinned at the bottom is not a neighbour while a sleeping one
  // stands between them.
  ok(await runTool("create_tile", tileArgs({ key: "d", tint: "cloud", pinned: "bottom" }), ctx));
  const cloud = ok(await runTool("create_tile", tileArgs({ key: "e", tint: "cloud" }), ctx));
  assertEquals(await tintOf(cloud), "cloud");
});

dbTest("create_tile with an existing key returns it and wakes it", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  const first = ok(await runTool("create_tile", tileArgs(), ctx));
  await sql`update tiles set state = 'archived' where id = ${first.result.tile_id as string}`;
  const again = ok(await runTool("create_tile", tileArgs({ title: "Inna nazwa" }), ctx));
  assertEquals(again.result.tile_id, first.result.tile_id);
  assertEquals(again.result.existed, true);
  const [t] = await sql`select state, title from tiles where id = ${first.result.tile_id as string}`;
  assertEquals([t.state, t.title], ["active", "Siłownia"]);
});

dbTest("create_tile rejects blocks outside 4.1 rules", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const cases: [Record<string, unknown>, RegExp][] = [
    [{ size: "small", blocks: [block("status"), block("next_up"), block("status")] }, /najwyżej 2/],
    [{ blocks: [block("status"), block("status")] }, /najwyżej jeden status/],
    [{ blocks: [block("countdown", { source: src("items", { scope: "tile" }) })] }, /kind: dozwolone events/],
    [{ blocks: [block("progress")] }, /wymaga source/],
    [{ blocks: [block("progress", { source: src("items") })] }, /scope/],
    [{ blocks: [block("chart", { source: src("metric", { key: "Przysiad kg" }) })] }, /klucz metryki/],
    [{ blocks: [block("slider", { metric_key: "energy", min: 5, max: 1, step: 1, label: "Energia" })] }, /min < max/],
    [{ title: "x".repeat(81) }, /title: najwyżej 80/],
    [{ key: "Siłownia" }, /snake_case/],
  ];
  for (const [extra, re] of cases) assertMatch(err(await runTool("create_tile", tileArgs(extra), ctx)), re);
  assertEquals((await sql`select count(*)::int as n from tiles where user_id = ${ctx.userId}`)[0].n, 2);
});

dbTest("update_tile changes fields, checks size and ownership", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  const tileId = ok(await runTool("create_tile", tileArgs(), ctx)).result.tile_id as string;
  const changes = (c: Record<string, unknown>) => ({
    title: null, icon: null, tint: null, size: null, blocks: null, pinned: null, ...c,
  });

  const out = ok(await runTool("update_tile", { tile_id: tileId, changes: changes({ title: "Trening", tint: "mint" }) }, ctx));
  assertEquals(out.result.changed, ["title", "tint"]);
  const [t] = await sql`select title, tint, size from tiles where id = ${tileId}`;
  assertEquals([t.title, t.tint, t.size], ["Trening", "mint", "medium"]);

  // Three blocks do not fit a small tile.
  await runTool("update_tile", {
    tile_id: tileId,
    changes: changes({ blocks: [block("status"), block("next_up"), block("checklist", { source: src("today") })] }),
  }, ctx);
  assertMatch(err(await runTool("update_tile", { tile_id: tileId, changes: changes({ size: "small" }) }, ctx)), /najwyżej 2/);
  assertMatch(err(await runTool("update_tile", { tile_id: tileId, changes: changes({}) }, ctx)), /nic do zmiany/);

  // Another user cannot see or change it (RLS).
  const other = ctxFor(sql, await newUser(sql));
  assertMatch(err(await runTool("update_tile", { tile_id: tileId, changes: changes({ title: "X" }) }, other)), /Nie znaleziono/);
  assertEquals((await sql`select title from tiles where id = ${tileId}`)[0].title, "Trening");
});

dbTest("add_items matches tile_hint to an existing tile or creates one from a template", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  const gym = ok(await runTool("create_tile", tileArgs(), ctx)).result.tile_id;

  const matched = ok(await runTool("add_items", {
    items: [item({ title: "Kupić rękawiczki" })], tile_id: null, tile_hint: "silownia",
  }, ctx));
  assertEquals(matched.result.tile_id, gym);
  assertEquals(matched.result.tile_created, undefined);

  const shopping = ok(await runTool("add_items", {
    items: [item({ kind: "shopping", title: "mleko" }), item({ kind: "shopping", title: "chleb" })],
    tile_id: null,
    tile_hint: "Zakupy",
  }, ctx));
  assertEquals(shopping.result.tile_created, true);
  assertEquals((shopping.result.item_ids as string[]).length, 2);
  assertEquals(shopping.undoIds.length, 3); // two items + the new tile
  const [t] = await sql`select key, title, icon, blocks from tiles where id = ${shopping.result.tile_id as string}`;
  assertEquals([t.key, t.title, t.icon], ["zakupy", "Zakupy", "shopping_cart"]);
  assertEquals(t.blocks, [{ type: "chips", source: { kind: "items", scope: "tile", item_kind: "shopping" } }]);

  // Without a tile the item still saves (the "today" tile reads it by date).
  const loose = ok(await runTool("add_items", {
    items: [item({ due_date: today, due_time: "18:00", priority: 1 })], tile_id: null, tile_hint: null,
  }, ctx));
  const [row] = await sql`select tile_id, due_date::text, due_time::text, priority from items where id = ${(loose.result.item_ids as string[])[0]}`;
  assertEquals([row.tile_id, row.due_date, row.due_time, row.priority], [null, today, "18:00:00", 1]);
});

dbTest("add_items validates every item and saves nothing on error", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  const add = (items: unknown[], extra: Record<string, unknown> = {}) =>
    runTool("add_items", { items, tile_id: null, tile_hint: null, ...extra }, ctx);
  assertMatch(err(await add([])), /od 1 do 20/);
  assertMatch(err(await add(Array.from({ length: 21 }, () => item()))), /od 1 do 20/);
  assertMatch(err(await add([item(), item({ due_date: "2032-01-01" })])), /items\[1\]\.due_date: data musi być między 2025-11-30 a 2031-11-30/);
  assertMatch(err(await add([item({ due_date: "2026-02-30" })])), /RRRR-MM-DD/);
  assertMatch(err(await add([item({ due_time: "18:00" })])), /due_time wymaga due_date/);
  assertMatch(err(await add([item({ due_date: today, due_time: "25:00" })])), /HH:MM/);
  assertMatch(err(await add([item({ estimated_min: 0 })])), /estimated_min/);
  assertMatch(err(await add([item({ kind: "inbox" })])), /kind/);
  assertMatch(err(await add([item({ title: "   " })])), /pusty/);

  const otherUser = await newUser(sql);
  const [otherTile] = await sql`select id from tiles where user_id = ${otherUser} limit 1`;
  assertMatch(err(await add([item()], { tile_id: otherTile.id })), /Nie znaleziono/);
  assertEquals((await sql`select count(*)::int as n from items where user_id = ${user}`)[0].n, 0);
});

dbTest("complete_items marks own open items done", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  const ids = ok(await runTool("add_items", {
    items: [item({ title: "a" }), item({ title: "b" })], tile_id: null, tile_hint: null,
  }, ctx)).result.item_ids as string[];

  const first = ok(await runTool("complete_items", { item_ids: [ids[0]] }, ctx));
  assertEquals([first.result.completed, first.undoIds], [1, [ids[0]]]);
  const again = ok(await runTool("complete_items", { item_ids: ids }, ctx));
  assertEquals([again.result.completed, again.result.already_done], [1, 1]);

  const other = ctxFor(sql, await newUser(sql));
  assertMatch(err(await runTool("complete_items", { item_ids: ids }, other)), /Nie znaleziono/);
  assertMatch(err(await runTool("complete_items", { item_ids: ["nope"] }, ctx)), /nieprawidłowe id/);
  assertMatch(err(await runTool("complete_items", { item_ids: [] }, ctx)), /co najmniej jedno/);

  // Deleted items are not found.
  await sql`update items set deleted_at = now() where id = ${ids[1]}`;
  assertMatch(err(await runTool("complete_items", { item_ids: [ids[1]] }, ctx)), /Nie znaleziono/);
});

dbTest("update_item moves, clears, undoes and re-files", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  const [itemId] = ok(await runTool("add_items", {
    items: [item({ due_date: today, due_time: "09:00" })], tile_id: null, tile_hint: null,
  }, ctx)).result.item_ids as string[];
  const changes = (c: Record<string, unknown>) => ({
    title: null, details: null, due_date: null, due_time: null, due_window: null,
    estimated_min: null, priority: null, tile_id: null, done: null, ...c,
  });
  const read = async () =>
    (await sql`select due_date::text, due_time::text, done_at, tile_id, title from items where id = ${itemId}`)[0];

  ok(await runTool("update_item", { item_id: itemId, changes: changes({ due_date: "2026-12-01" }), clear: [] }, ctx));
  assertEquals((await read()).due_date, "2026-12-01");

  // "Kiedyś": clearing the date alone would leave a time without a date.
  assertMatch(
    err(await runTool("update_item", { item_id: itemId, changes: changes({}), clear: ["due_date"] }, ctx)),
    /due_time wymaga due_date/,
  );
  ok(await runTool("update_item", { item_id: itemId, changes: changes({}), clear: ["due_date", "due_time"] }, ctx));
  assertEquals([(await read()).due_date, (await read()).due_time], [null, null]);

  ok(await runTool("update_item", { item_id: itemId, changes: changes({ done: true }), clear: [] }, ctx));
  assert((await read()).done_at !== null);
  ok(await runTool("update_item", { item_id: itemId, changes: changes({ done: false }), clear: [] }, ctx));
  assertEquals((await read()).done_at, null);

  const [tile] = await sql`select id from tiles where user_id = ${user} and key = 'today'`;
  ok(await runTool("update_item", { item_id: itemId, changes: changes({ tile_id: tile.id, title: "Pranie ręczne" }), clear: [] }, ctx));
  const r = await read();
  assertEquals([r.tile_id, r.title], [tile.id, "Pranie ręczne"]);

  assertMatch(
    err(await runTool("update_item", { item_id: itemId, changes: changes({ tile_id: tile.id }), clear: ["tile_id"] }, ctx)),
    /pole tile_id jest też w changes/,
  );
  ok(await runTool("update_item", { item_id: itemId, changes: changes({ priority: 3 }), clear: ["tile_id"] }, ctx));
  assertEquals((await read()).tile_id, null);
});

Deno.test("runTool rejects unknown tools and non-object arguments", async () => {
  const ctx = { db: {} as ToolCtx["db"], admin: {} as ToolCtx["db"], userId: "u", today, now: new Date(), profile };
  assertMatch(err(await runTool("drop_table", {}, ctx)), /Nieznane narzędzie/);
  assertMatch(err(await runTool("add_items", "mleko", ctx)), /obiektem/);
});

dbTest("new tiles from tile_hint get the 10.2 template for their data", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const tileOf = async (id: unknown) =>
    (await sql`select size, blocks from tiles where id = ${id as string}`)[0] as { size: string; blocks: { type: string; source?: Record<string, unknown> }[] };
  const shape = (blocks: { type: string; source?: Record<string, unknown> }[]) =>
    blocks.map((b) => [b.type, b.source?.kind ?? null, b.source?.scope ?? null]);

  const tasks = ok(await runTool("add_items", { items: [item()], tile_id: null, tile_hint: "Dom" }, ctx));
  const ideas = ok(await runTool("add_items", { items: [item({ kind: "idea", title: "Rower" })], tile_id: null, tile_hint: "Pomysły" }, ctx));
  const notes = ok(await runTool("add_items", { items: [item({ kind: "note", title: "Kod do bramy" })], tile_id: null, tile_hint: "Notatki" }, ctx));
  const events = ok(await runTool("create_event", {
    title: "Urodziny mamy", date: today, time: null, yearly: true, remind_days_before: null, tile_hint: "Urodziny",
  }, ctx));

  const expected: [Record<string, unknown>, unknown[]][] = [
    [tasks, [["progress", "items", "tile"], ["checklist", "items", "tile"]]],
    [ideas, [["checklist", "items", "tile"]]],
    [notes, [["checklist", "items", "tile"]]],
    [events, [["countdown", "events", "tile"], ["checklist", "events", "tile"]]],
  ];
  for (const [out, blocks] of expected) {
    const result = out.result as Record<string, unknown>;
    assertEquals(result.tile_created, true);
    const t = await tileOf(result.tile_id);
    assertEquals(shape(t.blocks), blocks);
    // The template is valid for the tile's size, like blocks from the model.
    assertEquals(validateBlocks(t.blocks, t.size), t.blocks);
  }
});
