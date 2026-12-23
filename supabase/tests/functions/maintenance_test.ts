// maintenance (spec 8.2): yearly event reminders roll forward.

import { assert, assertEquals } from "@std/assert";
import { runMaintenance } from "../../functions/maintenance/maintenance.ts";
import { dbTest, newUser, pgDb } from "./pg_db.ts";

dbTest("yearly event after this year's reminders: next year's are planned once", async (sql) => {
  const user = await newUser(sql);
  // Birthday was yesterday; last year's reminders are all sent.
  const [e] = await sql`insert into events (user_id, title, date, yearly, remind_days_before)
    values (${user}, 'Urodziny mamy', current_date - 1, true, '{7,0}') returning id, date::text`;
  await sql`insert into reminders (user_id, source_type, source_id, fire_at, title, sent_at)
    values (${user}, 'event', ${e.id}, now() - interval '1 day', 'Urodziny mamy', now() - interval '1 day')`;
  const [once] = await sql`insert into events (user_id, title, date, yearly)
    values (${user}, 'Jednorazowe', current_date - 1, false) returning id`;

  const out = await runMaintenance({ admin: pgDb(sql, null), now: () => new Date() });
  assert((out.reminders_planned as number) >= 2);
  const rows = await sql`select fire_at, body from reminders where source_id = ${e.id} and sent_at is null order by fire_at`;
  assertEquals(rows.map((r) => r.body), ["Urodziny mamy za 7 dni", "Dziś: Urodziny mamy"]);
  assert(rows[0].fire_at > new Date(Date.now() + 300 * 86_400_000), "next year");
  assertEquals((await sql`select count(*)::int as n from reminders where source_id = ${once.id}`)[0].n, 0);

  // Running again plans nothing new for it.
  await runMaintenance({ admin: pgDb(sql, null), now: () => new Date() });
  assertEquals((await sql`select count(*)::int as n from reminders where source_id = ${e.id} and sent_at is null`)[0].n, 2);
});

dbTest("one-time events without reminders (moved from local mode) get them once; a bad time zone "
  + "stops neither the others nor the photo cleanup", async (sql) => {
  const { MemoryFiles } = await import("../../functions/_shared/storage.ts");
  const broken = await newUser(sql);
  await sql`update profiles set timezone = 'Foo+3' where id = ${broken}`;
  await sql`insert into events (user_id, title, date, yearly) values (${broken}, 'Imieniny', current_date + 20, true)`;
  const user = await newUser(sql);
  const [e] = await sql`insert into events (user_id, title, date, remind_days_before)
    values (${user}, 'Dentysta', current_date + 10, '{7,1}') returning id`;
  const files = new MemoryFiles();
  files.put("photos", "u1/old.jpg", new Uint8Array([1]), new Date(Date.now() - 31 * 86_400_000));

  for (let i = 0; i < 2; i++) {
    await runMaintenance({ admin: pgDb(sql, null), now: () => new Date(), files });
    const rows = await sql`select body from reminders where source_id = ${e.id} order by fire_at`;
    assertEquals(rows.map((r) => r.body), ["Dentysta za 7 dni", "Jutro: Dentysta"]);
  }
  assertEquals(await files.list("photos"), []);
});

Deno.test("photos older than 30 days and exports older than a day are removed", async () => {
  const { MemoryFiles } = await import("../../functions/_shared/storage.ts");
  const { removeOld, keepDays } = await import("../../functions/maintenance/maintenance.ts");
  const files = new MemoryFiles();
  const now = new Date("2026-12-06T03:00:00Z");
  const ago = (days: number) => new Date(now.getTime() - days * 86_400_000);
  files.put("photos", "u1/old.jpg", new Uint8Array([1]), ago(31));
  files.put("photos", "u1/new.jpg", new Uint8Array([1]), ago(29));
  files.put("photos", "u2/old.jpg", new Uint8Array([1]), ago(40));
  files.put("exports", "u1/a.json", new Uint8Array([1]), ago(2));
  files.put("exports", "u1/b.json", new Uint8Array([1]), ago(0.5));
  assertEquals(await removeOld(files, "photos", keepDays.photos, now), 2);
  assertEquals(await removeOld(files, "exports", keepDays.exports, now), 1);
  assertEquals((await files.list("photos")).map((f) => f.path), ["u1/new.jpg"]);
  assertEquals((await files.list("exports")).map((f) => f.path), ["u1/b.json"]);
});

// --- inbox sorted again (8.2 pkt 7) ---

import { aiConsentVersion } from "../../functions/_shared/consent.ts";
import { userScopedDb } from "../../functions/_shared/db.ts";
import { ScriptedProvider } from "../../functions/_shared/llm_provider.ts";
import { inboxLimits, sortInbox } from "../../functions/maintenance/maintenance.ts";
import type { Sql } from "./pg_db.ts";

async function inboxItem(sql: Sql, user: string, title: string, hoursAgo: number, details: string | null = null) {
  const [r] = await sql`insert into items (user_id, kind, title, details, created_at)
    values (${user}, 'inbox', ${title}, ${details}, now() - ${hoursAgo * 60} * interval '1 minute') returning id`;
  return r.id as string;
}

dbTest("inbox: recent entries of consenting users are sorted, failures stay", async (sql) => {
  // The tests share one database: entries left by other tests (e.g. the
  // perRun one below) would also go to the model, so park them first.
  await sql`update items set done_at = now() where kind = 'inbox' and deleted_at is null and done_at is null`;
  const user = await newUser(sql);
  await sql`update profiles set ai_consent_at = now(), ai_consent_version = ${aiConsentVersion} where id = ${user}`;
  const other = await newUser(sql); // no consent
  // The other user's "Zakupy" tile must not be matched for `user`.
  await sql`insert into tiles (user_id, key, title, icon, tint, size)
    values (${other}, 'zakupy', 'Zakupy', 'shopping-cart', 'mint', 'medium')`;

  const long = "kup mleko i chleb, " + "a".repeat(90);
  const sortedId = await inboxItem(sql, user, long.slice(0, 79) + "…", 3, long);
  const failedId = await inboxItem(sql, user, "xyz", 2);
  const youngId = await inboxItem(sql, user, "przed chwilą", 0.2);
  const oldId = await inboxItem(sql, user, "stare", 72);
  const noConsentId = await inboxItem(sql, other, "bez zgody", 3);

  const item = (title: string) => ({
    kind: "shopping", title, details: null, due_date: null, due_time: null, due_window: null,
    estimated_min: null, priority: null,
  });
  const provider = new ScriptedProvider([
    { parts: [{ type: "tool_call", id: "m1", name: "add_items", args: { items: [item("mleko"), item("chleb")], tile_id: null, tile_hint: "Zakupy" } }] },
    { parts: [{ type: "text", text: "Hm?" }] },
  ]);
  const out = await runMaintenance({ admin: pgDb(sql, null), provider, now: () => new Date() });
  assertEquals(out.inbox_sorted, 1);
  assertEquals(provider.requests.length, 2, "only the two recent entries of the consenting user");
  assertEquals((provider.requests[0] as { messages: { parts: { text: string }[] }[] }).messages[0].parts[0].text, long);

  const state = async (id: string) => (await sql`select deleted_at is not null as gone from items where id = ${id}`)[0].gone;
  assertEquals(await Promise.all([sortedId, failedId, youngId, oldId, noConsentId].map(state)), [true, false, false, false, false]);
  const added = await sql`select i.title, t.user_id = ${user} as own, t.title as tile from items i join tiles t on t.id = i.tile_id
    where i.user_id = ${user} and i.kind = 'shopping' order by i.title`;
  assertEquals(added.map((r) => [r.title, r.own, r.tile]), [["chleb", true, "Zakupy"], ["mleko", true, "Zakupy"]]);
  assertEquals((await sql`select count(*)::int as n from tiles where user_id = ${other}`)[0].n, 3, "other user untouched");
  const [u] = await sql`select requests from ai_usage where user_id = ${user} and purpose = 'quick_add'`;
  assertEquals(u.requests, 2);
});

dbTest("inbox: at most perRun entries go to the model per run", async (sql) => {
  const user = await newUser(sql);
  await sql`update profiles set ai_consent_at = now(), ai_consent_version = ${aiConsentVersion} where id = ${user}`;
  for (let i = 0; i < inboxLimits.perRun + 3; i++) await inboxItem(sql, user, `wpis ${i}`, 2);
  const provider = new ScriptedProvider(
    Array.from({ length: inboxLimits.perRun + 3 }, () => ({ parts: [{ type: "text" as const, text: "?" }] })),
  );
  assertEquals(await sortInbox(pgDb(sql, null), provider, new Date()), 0);
  assertEquals(provider.requests.length, inboxLimits.perRun);
});

dbTest("userScopedDb sees and writes only the given user's rows", async (sql) => {
  const a = await newUser(sql);
  const b = await newUser(sql);
  const db = userScopedDb(pgDb(sql, null), a);
  const tiles = await db.select("tiles", {});
  assertEquals(new Set(tiles.map((t) => t.user_id)), new Set([a]));
  assertEquals((await db.select("profiles", {})).map((p) => p.id), [a]);
  const [row] = await db.insert("items", [{ user_id: b, kind: "task", title: "x" }]);
  assertEquals(row.user_id, a, "insert is stamped with the scoped user");
  const [bTile] = await sql`select id from tiles where user_id = ${b} limit 1`;
  assertEquals(await db.update("tiles", { title: "przejęty" }, { eq: { id: bTile.id } }), []);
  assertEquals(await db.rpc("match_tile", { hint: "na dziś" }), tiles.find((t) => t.key === "today")!.id);
  let refused = false;
  try {
    await db.rpc("search_records", { query: "x", tables: null });
  } catch {
    refused = true;
  }
  assert(refused, "other RPCs are refused");
});
