// Confirmations (spec 10.2, 8.5): archive_tile and delete_records > 5 do
// nothing until the user taps the button; a token works once.

import { assert, assertEquals, assertMatch } from "@std/assert";
import {
  confirmMeta,
  plural,
  resolveConfirm,
  runTool,
  type ToolCtx,
  type ToolOutcome,
} from "../../functions/_shared/tools.ts";
import { ctxFor, dbTest, err, newUser, ok, type Sql } from "./pg_db.ts";

/** What the chat function does with a pending action: store it in the assistant message. */
async function storeAsChat(ctx: ToolCtx, out: ToolOutcome): Promise<string> {
  const o = ok(out);
  assert(o.confirm, "expected a confirmation");
  await ctx.db.insert("messages", [{
    user_id: ctx.userId, role: "assistant", content: o.confirm.question, meta: { confirm: confirmMeta(o.confirm, ctx.now) },
  }]);
  return o.confirm.token;
}

const later = (ctx: ToolCtx, hours: number): ToolCtx => ({ ...ctx, now: new Date(ctx.now.getTime() + hours * 3600_000) });

async function tileState(sql: Sql, id: string) {
  return (await sql`select state from tiles where id = ${id}`)[0].state;
}

async function newTile(ctx: ToolCtx, key = "gym"): Promise<string> {
  return ok(await runTool("create_tile", {
    key, title: "Siłownia", icon: "barbell", tint: "lavender", size: "small", pinned: null, blocks: [],
  }, ctx)).result.tile_id as string;
}

dbTest("archive_tile waits for the button and runs once", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const tileId = await newTile(ctx);
  const out = await runTool("archive_tile", { tile_id: tileId, reason: "nieużywany od miesiąca" }, ctx);
  const o = ok(out);
  assertEquals(o.result.status, "confirmation_required");
  assertEquals(o.confirm!.question, "Schować kafelek „Siłownia”?");
  assertEquals(o.tables, []);
  assertEquals(await tileState(sql, tileId), "active");

  const token = await storeAsChat(ctx, out);
  const done = ok(await resolveConfirm(token, true, later(ctx, 1)));
  assertEquals([done.result.archived, done.tables, done.undoIds], [true, ["tiles"], [tileId]]);
  assertEquals(await tileState(sql, tileId), "archived");

  // Second tap: nothing happens.
  assertMatch(err(await resolveConfirm(token, true, later(ctx, 1))), /już nie działa/);
  const [m] = await sql`select meta from messages where user_id = ${ctx.userId}`;
  assertEquals([m.meta.confirm.accepted, typeof m.meta.confirm.used_at], [true, "string"]);
});

dbTest("Zostaw, expired and foreign tokens do nothing", async (sql) => {
  const ctx = ctxFor(sql, await newUser(sql));
  const tileId = await newTile(ctx);

  const kept = await storeAsChat(ctx, await runTool("archive_tile", { tile_id: tileId, reason: "x" }, ctx));
  assertEquals(ok(await resolveConfirm(kept, false, ctx)).result, { kept: true });
  assertMatch(err(await resolveConfirm(kept, true, ctx)), /już nie działa/);
  assertEquals(await tileState(sql, tileId), "active");

  const old = await storeAsChat(ctx, await runTool("archive_tile", { tile_id: tileId, reason: "x" }, ctx));
  assertMatch(err(await resolveConfirm(old, true, later(ctx, 25))), /już nie działa/);

  const foreign = await storeAsChat(ctx, await runTool("archive_tile", { tile_id: tileId, reason: "x" }, ctx));
  const other = ctxFor(sql, await newUser(sql));
  assertMatch(err(await resolveConfirm(foreign, true, other)), /już nie działa/);
  assertMatch(err(await resolveConfirm("not-a-token", true, ctx)), /już nie działa/);
  assertMatch(err(await resolveConfirm(crypto.randomUUID(), true, ctx)), /już nie działa/);
  assertEquals(await tileState(sql, tileId), "active");
});

dbTest("default tiles cannot be archived", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  const [today] = await sql`select id from tiles where user_id = ${user} and key = 'today'`;
  assertMatch(err(await runTool("archive_tile", { tile_id: today.id, reason: "x" }, ctx)), /nie można schować/);
  const other = ctxFor(sql, await newUser(sql));
  assertMatch(err(await runTool("archive_tile", { tile_id: today.id, reason: "x" }, other)), /Nie znaleziono/);
});

dbTest("delete_records: up to 5 at once, more after confirmation", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  const item = (title: string) => ({
    kind: "task", title, details: null, due_date: null, due_time: null, due_window: null, estimated_min: null, priority: null,
  });
  const ids = ok(await runTool("add_items", {
    items: ["a", "b", "c", "d", "e", "f", "g", "h"].map(item), tile_id: null, tile_hint: null,
  }, ctx)).result.item_ids as string[];
  const deleted = async () =>
    (await sql`select count(*)::int as n from items where user_id = ${user} and deleted_at is not null`)[0].n;

  const small = ok(await runTool("delete_records", { table: "items", ids: ids.slice(0, 2) }, ctx));
  assertEquals([small.result.deleted, small.undoIds], [2, ids.slice(0, 2)]);
  assertEquals(await deleted(), 2);
  // Already deleted rows are not found again.
  assertMatch(err(await runTool("delete_records", { table: "items", ids: ids.slice(0, 1) }, ctx)), /Nie znaleziono/);

  // Six rows (duplicates count once) need the button.
  const many = await runTool("delete_records", { table: "items", ids: [...ids.slice(2), ids[2]] }, ctx);
  assertEquals(ok(many).confirm!.question, "Usunąć 6 rzeczy?");
  assertEquals(await deleted(), 2);
  // One of them is deleted in the meantime: the rest still goes.
  ok(await runTool("delete_records", { table: "items", ids: [ids[7]] }, ctx));
  const token = await storeAsChat(ctx, many);
  const done = ok(await resolveConfirm(token, true, ctx));
  assertEquals([done.result.deleted, done.undoIds.length], [5, 5]);
  assertEquals(await deleted(), 8);
});

dbTest("deleting events removes their unsent reminders", async (sql) => {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  const ev = ok(await runTool("create_event", {
    title: "Urodziny", date: "2026-12-10", time: null, yearly: true, remind_days_before: null, tile_hint: null,
  }, ctx)).result.event_id as string;
  await sql`update reminders set sent_at = now() where source_id = ${ev} and fire_at = (select min(fire_at) from reminders where source_id = ${ev})`;
  const out = ok(await runTool("delete_records", { table: "events", ids: [ev] }, ctx));
  assertEquals(out.tables, ["events", "reminders"]);
  const left = await sql`select sent_at from reminders where source_id = ${ev}`;
  assertEquals(left.length, 1); // only the one already sent stays (history)
  assert(left[0].sent_at !== null);
});

Deno.test("Polish plural forms", () => {
  const f = (n: number) => `${n} ${plural(n, "rutynę", "rutyny", "rutyn")}`;
  assertEquals([1, 2, 4, 5, 12, 14, 22, 25, 101].map(f), [
    "1 rutynę", "2 rutyny", "4 rutyny", "5 rutyn", "12 rutyn", "14 rutyn", "22 rutyny", "25 rutyn", "101 rutyn",
  ]);
});
