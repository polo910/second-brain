// Edge Function `quick_add` (spec 8.2, 8.5) with a scripted provider on a
// real database. The entry must never be lost.

import { assertEquals, assertMatch, assertThrows } from "@std/assert";
import { parseQuickInput, type QuickInput, quickLimits, runQuickAdd } from "../../functions/quick_add/quick_add.ts";
import { aiConsentVersion } from "../../functions/_shared/consent.ts";
import { ApiError } from "../../functions/_shared/errors.ts";
import { type ChatRequest, LlmUnavailable, type LlmProvider, type Part, ScriptedProvider } from "../../functions/_shared/llm_provider.ts";
import { dbTest, newUser, pgDb, type Sql } from "./pg_db.ts";

async function consentingUser(sql: Sql): Promise<string> {
  const user = await newUser(sql);
  await sql`update profiles set ai_consent_at = now(), ai_consent_version = ${aiConsentVersion} where id = ${user}`;
  return user;
}

function quick(sql: Sql, user: string, provider: LlmProvider, input: Partial<QuickInput> = {}, timeoutMs?: number) {
  const full = { client_msg_id: crypto.randomUUID(), text: "mleko", ...input };
  return runQuickAdd(full, {
    db: pgDb(sql, user), admin: pgDb(sql, null), userId: user, provider, now: () => new Date(), timeoutMs,
  });
}

let n = 0;
const call = (name: string, args: unknown): Part => ({ type: "tool_call", id: `q${++n}`, name, args });
const item = (kind: string, title: string) => ({
  kind, title, details: null, due_date: null, due_time: null, due_window: null, estimated_min: null, priority: null,
});
const inbox = async (sql: Sql, user: string) =>
  (await sql`select title, details from items where user_id = ${user} and kind = 'inbox'`).map((r) => [r.title, r.details]);

dbTest("two categories in one entry → two tools, one bar", async (sql) => {
  const user = await consentingUser(sql);
  const provider = new ScriptedProvider([{
    parts: [
      call("add_items", { items: [item("shopping", "mleko"), item("shopping", "chleb")], tile_id: null, tile_hint: "Zakupy" }),
      call("add_items", { items: [item("task", "zadzwonić do mamy")], tile_id: null, tile_hint: null }),
    ],
  }]);
  const res = await quick(sql, user, provider, { text: "mleko, chleb i zadzwonić do mamy" });
  assertEquals(res.fallback, false);
  assertEquals(res.saved.map((s) => [s.table, s.title, s.tile_title]), [
    ["items", "mleko", "Zakupy"], ["items", "chleb", "Zakupy"], ["items", "zadzwonić do mamy", null],
  ]);
  assertEquals(res.undo_ids.length, 4); // 3 items + the new Zakupy tile
  assertEquals(await inbox(sql, user), []);
  const req = provider.requests[0] as ChatRequest;
  assertEquals([req.tier, req.tools.map((t) => t.name)], ["fast", ["add_items", "create_routine", "create_event", "complete_items", "log_routine", "log_metric"]]);
  assertMatch(req.context!, /kafelki:\n(- .*\n)*- .* key=today/);
  const [u] = await sql`select requests from ai_usage where user_id = ${user} and purpose = 'quick_add'`;
  assertEquals(u.requests, 1);
});

dbTest("model error, no tool or timeout → whole text to inbox", async (sql) => {
  const user = await consentingUser(sql);
  const err = await quick(sql, user, new ScriptedProvider([new LlmUnavailable("down")]), { text: "pomysł: apka do roślin" });
  assertEquals([err.fallback, err.saved[0].title, err.saved[0].table], [true, "pomysł: apka do roślin", "items"]);

  const words = await quick(sql, user, new ScriptedProvider([{ parts: [{ type: "text", text: "Hm?" }] }]), { text: "xyz" });
  assertEquals(words.fallback, true);

  const slow: LlmProvider = {
    chatWithTools: () => new Promise((resolve) => setTimeout(() => resolve(null as never), 500)),
    generateStructured: () => Promise.reject(new Error("unused")),
  };
  const long = "a".repeat(100);
  const late = await quick(sql, user, slow, { text: long }, 20);
  assertEquals(late.fallback, true);
  assertEquals(await inbox(sql, user), [
    ["pomysł: apka do roślin", null], ["xyz", null], ["a".repeat(79) + "…", long],
  ]);
});

dbTest("a failed or extra tool call keeps the text in inbox as well", async (sql) => {
  const user = await consentingUser(sql);
  const res = await quick(sql, user, new ScriptedProvider([{
    parts: [
      call("add_items", { items: [item("shopping", "woda")], tile_id: null, tile_hint: null }),
      call("complete_items", { item_ids: [crypto.randomUUID()] }),
    ],
  }]), { text: "woda i odhacz pranie" });
  assertEquals(res.fallback, false);
  assertEquals(res.saved.map((s) => s.title), ["woda", "woda i odhacz pranie"]);

  const four = Array.from({ length: 4 }, (_, i) => call("add_items", { items: [item("task", `t${i}`)], tile_id: null, tile_hint: null }));
  const many = await quick(sql, user, new ScriptedProvider([{ parts: four }]), { text: "cztery rzeczy" });
  assertEquals(many.saved.map((s) => s.title), ["t0", "t1", "t2", "cztery rzeczy"]);

  // A tool outside the quick set (e.g. deleting) is never run.
  const sneaky = await quick(sql, user, new ScriptedProvider([{
    parts: [call("delete_records", { table: "items", ids: [res.saved[0].id] })],
  }]), { text: "usuń wodę" });
  assertEquals(sneaky.fallback, true);
  assertEquals((await sql`select deleted_at from items where id = ${res.saved[0].id}`)[0].deleted_at, null);
});

dbTest("no consent or over the hourly limit → inbox without a model call", async (sql) => {
  const user = await newUser(sql);
  const provider = new ScriptedProvider([]);
  const res = await quick(sql, user, provider);
  assertEquals([res.fallback, provider.requests.length], [true, 0]);

  const busy = await consentingUser(sql);
  await sql`insert into messages (user_id, role, content, channel)
            select ${busy}, 'user', 'x', 'quick_add' from generate_series(1, ${quickLimits.perHour})`;
  const limited = await quick(sql, busy, provider);
  assertEquals([limited.fallback, provider.requests.length], [true, 0]);
});

dbTest("a retry returns the same answer and saves nothing twice", async (sql) => {
  const user = await consentingUser(sql);
  const first = await quick(sql, user, new ScriptedProvider([{
    parts: [call("add_items", { items: [item("shopping", "mleko")], tile_id: null, tile_hint: null })],
  }]));
  const id = crypto.randomUUID();
  const a = await quick(sql, user, new ScriptedProvider([new LlmUnavailable("x")]), { client_msg_id: id, text: "jajka" });
  const b = await quick(sql, user, new ScriptedProvider([]), { client_msg_id: id, text: "jajka" });
  assertEquals(b, a);
  assertEquals((await sql`select count(*)::int as n from items where user_id = ${user} and title = 'jajka'`)[0].n, 1);
  assertEquals(first.saved[0].title, "mleko");
});

Deno.test("quick_add request validation", () => {
  const id = crypto.randomUUID();
  assertEquals(parseQuickInput({ client_msg_id: id, text: " woda " }).text, "woda");
  for (const body of [{ text: "x" }, { client_msg_id: id, text: "  " }, { client_msg_id: id, text: "x".repeat(2001) }]) {
    assertThrows(() => parseQuickInput(body), ApiError);
  }
});
