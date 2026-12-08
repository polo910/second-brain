// account (spec 8.5, 12): export everything, delete everything.

import { assert, assertEquals, assertThrows } from "@std/assert";
import {
  type AccountDeps,
  deleteAccount,
  exportData,
  exportTables,
  type FileStore,
  linkSeconds,
  parseAction,
} from "../../functions/account/account.ts";
import { ApiError } from "../../functions/_shared/errors.ts";
import { runTool } from "../../functions/_shared/tools.ts";
import { ctxFor, dbTest, newUser, pgDb, type Sql } from "./pg_db.ts";

class MemoryFiles implements FileStore {
  files = new Map<string, string>();
  removed: string[] = [];
  put(bucket: string, path: string, body: string, _type: string) {
    this.files.set(`${bucket}/${path}`, body);
    return Promise.resolve();
  }
  signedUrl(bucket: string, path: string, seconds: number) {
    return Promise.resolve(`https://example.test/${bucket}/${path}?exp=${seconds}`);
  }
  removePrefix(bucket: string, prefix: string) {
    this.removed.push(`${bucket}/${prefix}`);
    for (const k of [...this.files.keys()]) if (k.startsWith(`${bucket}/${prefix}/`)) this.files.delete(k);
    return Promise.resolve();
  }
}

/** Auth admin that deletes the auth user like Supabase does. */
const sqlAuth = (sql: Sql) => ({ deleteUser: async (id: string) => void await sql`delete from auth.users where id = ${id}` });

async function userWithData(sql: Sql) {
  const user = await newUser(sql);
  const ctx = ctxFor(sql, user);
  await runTool("add_items", {
    items: [{ kind: "task", title: "Pranie", details: null, due_date: null, due_time: null, due_window: null, estimated_min: null, priority: null }],
    tile_id: null, tile_hint: "Dom",
  }, ctx);
  const r = await runTool("create_routine", {
    title: "Zęby", schedule_kind: "fixed", rrule: "FREQ=DAILY", interval_days: null, quota_count: null,
    time_of_day: null, is_bare_minimum: true, tile_hint: null,
  }, ctx);
  if (r.ok) await runTool("log_routine", { routine_id: r.result.routine_id, done_on: null }, ctx);
  await runTool("create_event", { title: "Urodziny", date: "2027-05-12", time: null, yearly: true, remind_days_before: null, tile_hint: null }, ctx);
  await runTool("remember_fact", { fact: "Ma psa", fact_id: null }, ctx);
  await sql`insert into messages (user_id, role, content) values (${user}, 'user', 'hej')`;
  await sql`insert into push_tokens (token, user_id, platform) values (${"secret-token-" + user}, ${user}, 'ios')`;
  return user;
}

function deps(sql: Sql, user: string, files: FileStore): AccountDeps {
  return { db: pgDb(sql, user), userId: user, files, auth: sqlAuth(sql), now: () => new Date("2026-11-30T10:00:00Z") };
}

dbTest("export: every table, only own rows, signed link for 15 minutes", async (sql) => {
  const user = await userWithData(sql);
  const other = await userWithData(sql);
  const files = new MemoryFiles();
  const out = await exportData(deps(sql, user, files));
  assertEquals(out.expires_at, "2026-11-30T10:15:00.000Z");
  assert(out.url.endsWith(`?exp=${linkSeconds}`));
  const [[key, body]] = [...files.files.entries()];
  assert(key.startsWith(`exports/${user}/`));
  const dump = JSON.parse(body);
  assertEquals(Object.keys(dump.data).sort(), [...exportTables].sort());
  assertEquals(dump.data.items.map((i: { title: string }) => i.title), ["Pranie"]);
  assertEquals(dump.data.routine_logs.length, 1);
  assert(dump.data.reminders.length >= 1);
  assertEquals(dump.data.memory_facts.map((f: { fact: string }) => f.fact), ["Ma psa"]);
  assertEquals(dump.data.push_tokens, [{ platform: "ios", updated_at: dump.data.push_tokens[0].updated_at }]);
  assert(!body.includes("secret-token"), "device token not exported");
  assert(!body.includes(other), "nothing of the other account");
});

dbTest("delete: files removed, every row gone by cascade, others untouched", async (sql) => {
  const user = await userWithData(sql);
  const other = await userWithData(sql);
  const files = new MemoryFiles();
  await files.put("photos", `${user}/a.jpg`, "x", "image/jpeg");
  await files.put("photos", `${other}/b.jpg`, "y", "image/jpeg");
  await deleteAccount(deps(sql, user, files));
  assertEquals(files.removed, [`photos/${user}`, `exports/${user}`]);
  assertEquals([...files.files.keys()], [`photos/${other}/b.jpg`]);
  for (const t of exportTables) {
    const col = t === "profiles" ? "id" : "user_id";
    const [{ n }] = await sql.unsafe(`select count(*)::int as n from public.${t} where ${col} = $1`, [user]);
    assertEquals(n, 0, `${t} still has rows`);
  }
  const [{ n }] = await sql`select count(*)::int as n from items where user_id = ${other}`;
  assertEquals(n, 1);
});

Deno.test("action must be export or delete", () => {
  assertEquals(parseAction({ action: "export" }), "export");
  assertThrows(() => parseAction({ action: "wipe" }), ApiError);
});
