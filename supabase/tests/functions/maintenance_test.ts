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
