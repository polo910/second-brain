// Edge Function `chat` (spec 8.3, 8.5, 10.2, 12) with the scripted provider
// on a real database (role authenticated, RLS).

import { assert, assertEquals, assertMatch, assertStringIncludes, assertThrows } from "@std/assert";
import { type ChatEvent, type ChatInput, eventStream, limits, parseChatInput, runChat, sseFrame } from "../../functions/chat/chat.ts";
import { photoInstruction } from "../../functions/_shared/prompts.ts";
import { MemoryFiles } from "../../functions/_shared/storage.ts";
import { aiConsentVersion } from "../../functions/_shared/consent.ts";
import { ApiError } from "../../functions/_shared/errors.ts";
import { LlmUnavailable, type Part, ScriptedProvider } from "../../functions/_shared/llm_provider.ts";
import { chatSystemPrompt } from "../../functions/_shared/prompts.ts";
import { dbTest, newUser, pgDb, type Sql } from "./pg_db.ts";

type Turn = { parts: Part[] } | Error;

async function consentingUser(sql: Sql, onboarded = true): Promise<string> {
  const user = await newUser(sql);
  await sql`update profiles set ai_consent_at = now(), ai_consent_version = ${aiConsentVersion},
            onboarded_at = ${onboarded ? new Date() : null} where id = ${user}`;
  return user;
}

async function chat(sql: Sql, user: string, turns: Turn[], input: Partial<ChatInput> = {}, files?: MemoryFiles) {
  const provider = new ScriptedProvider(turns);
  const events: ChatEvent[] = [];
  const full: ChatInput = {
    client_msg_id: crypto.randomUUID(), text: "hej", mode: "chat", tile_id: null, confirm: null, image_path: null, calendar: null, ...input,
  };
  await runChat(full, {
    db: pgDb(sql, user), admin: pgDb(sql, null), userId: user, provider, now: () => new Date(), files,
  }, (e) => events.push(e));
  return { events, provider, input: full, names: events.map((e) => e.event) };
}

const text = (t: string): Turn => ({ parts: [{ type: "text", text: t }] });
let callNo = 0;
const call = (name: string, args: unknown): Part => ({ type: "tool_call", id: `c${++callNo}`, name, args });
const calls = (...parts: Part[]): Turn => ({ parts });
const shopping = (title: string) => ({
  kind: "shopping", title, details: null, due_date: null, due_time: null, due_window: null, estimated_min: null, priority: null,
});
const event = <K extends ChatEvent["event"]>(events: ChatEvent[], name: K) =>
  events.filter((e) => e.event === name).map((e) => e.data) as Extract<ChatEvent, { event: K }>["data"][];

dbTest("plain answer streams deltas, saves both messages and counts usage", async (sql) => {
  const user = await consentingUser(sql);
  const { events, provider, input, names } = await chat(sql, user, [{ parts: [{ type: "text", text: "Cześć! " }, { type: "text", text: "Co dziś?" }] }]);
  assertEquals(names, ["delta", "delta", "done"]);
  const req = provider.requests[0] as { system: string; context: string; tier: string; messages: unknown[] };
  assertEquals(req.system, chatSystemPrompt);
  assertMatch(req.context, /## Kafelki/);
  assertEquals(req.tier, "fast");
  assertEquals(req.messages, [{ role: "user", parts: [{ type: "text", text: "hej" }] }]);
  const msgs = await sql`select role, content, channel from messages where client_msg_id = ${input.client_msg_id} order by role desc`;
  assertEquals(msgs.map((m) => [m.role, m.content, m.channel]), [["user", "hej", "chat"], ["assistant", "Cześć! Co dziś?", "chat"]]);
  assertEquals(event(events, "done")[0].message_id.length, 36);
  const [u] = await sql`select requests, input_tokens from ai_usage where user_id = ${user}`;
  assertEquals([u.requests, Number(u.input_tokens)], [1, 100]);
});

dbTest("tool loop: tool events, changes with undo ids, traces kept for the model", async (sql) => {
  const user = await consentingUser(sql);
  const { events, provider, input, names } = await chat(sql, user, [
    calls(call("add_items", { items: [shopping("mleko"), shopping("chleb")], tile_id: null, tile_hint: "Zakupy" })),
    text("Dodane do Zakupów."),
  ], { text: "kup mleko i chleb" });
  assertEquals(names, ["tool", "tool", "delta", "changes", "done"]);
  assertEquals(event(events, "tool"), [{ name: "add_items", status: "started" }, { name: "add_items", status: "done" }]);
  const changes = event(events, "changes")[0];
  assertEquals(changes.tables, ["items", "tiles"]);
  assertEquals(changes.undo_ids.length, 3);
  // The tool result goes back to the model in the second request.
  const second = provider.requests[1] as { messages: { role: string; parts: Part[] }[] };
  const result = second.messages.at(-1)!.parts[0] as Extract<Part, { type: "tool_result" }>;
  assertEquals(result.type, "tool_result");
  assertMatch(result.content, /tile_created/);
  const [a] = await sql`select meta from messages where client_msg_id = ${input.client_msg_id} and role = 'assistant'`;
  assertMatch(a.meta.traces[0], /^\[add_items: \{"item_ids"/);
  assertEquals(a.meta.changes, changes);

  // Next message: the trace is part of the history the model sees.
  const next = await chat(sql, user, [text("ok")]);
  assertMatch(JSON.stringify((next.provider.requests[0] as { messages: unknown }).messages), /\[add_items:/);
});

dbTest("flow 8.3: a routine via chat gets a tile, no server reminder, and the model sees next_due_on and time", async (sql) => {
  const user = await consentingUser(sql);
  const { events, provider, input, names } = await chat(sql, user, [
    calls(call("create_routine", {
      title: "Mycie włosów", schedule_kind: "interval", rrule: null, interval_days: 2, quota_count: null,
      time_of_day: "evening", is_bare_minimum: false, tile_hint: "Rutyny",
    })),
    text("Gotowe, co drugi wieczór przypomnę o myciu włosów."),
  ], { text: "przypominaj mi o myciu włosów co 2 dni" });
  assertEquals(names, ["tool", "tool", "delta", "changes", "done"]);
  // Step 6: the stream ends with the changed tables, so the app pulls them.
  assertEquals(event(events, "changes")[0].tables, ["routines", "tiles"]);
  // Step 4: routine saved, pinned to a new Rutyny tile, next_due_on set.
  const [r] = await sql`select r.id, r.next_due_on::text as due, t.title from routines r join tiles t on t.id = r.tile_id
                        where r.user_id = ${user}`;
  assertEquals(r.title, "Rutyny");
  assert(r.due != null);
  // No server push for routines: they use local notifications (section 11).
  const reminders = await sql`select 1 from reminders where user_id = ${user} and source_type <> 'digest'`;
  assertEquals(reminders.length, 0);
  // Step 5: the model answers from the tool result (date and time), not its own math.
  const second = provider.requests[1] as { messages: { role: string; parts: Part[] }[] };
  const result = JSON.parse((second.messages.at(-1)!.parts[0] as Extract<Part, { type: "tool_result" }>).content);
  assertEquals([result.routine_id, result.next_due_on, result.time], [r.id, r.due, "19:30"]);
  const [a] = await sql`select content from messages where client_msg_id = ${input.client_msg_id} and role = 'assistant'`;
  assertStringIncludes(a.content, "co drugi wieczór");
});

dbTest("a retried request replays the saved answer without running tools", async (sql) => {
  const user = await consentingUser(sql);
  const first = await chat(sql, user, [
    calls(call("add_items", { items: [shopping("mleko")], tile_id: null, tile_hint: null })),
    text("Zapisane."),
  ]);
  const again = await chat(sql, user, [], { client_msg_id: first.input.client_msg_id });
  assertEquals(again.provider.requests.length, 0);
  assertEquals(again.names, ["delta", "changes", "done"]);
  assertEquals(event(again.events, "delta")[0].text, "Zapisane.");
  assertEquals(event(again.events, "done"), event(first.events, "done"));
  assertEquals((await sql`select count(*)::int as n from items where user_id = ${user}`)[0].n, 1);
});

dbTest("no consent, no model call", async (sql) => {
  const user = await newUser(sql);
  const { events, provider } = await chat(sql, user, [text("x")]);
  assertEquals(events, [{ event: "error", data: { code: "consent_required", retryable: false } }]);
  assertEquals(provider.requests.length, 0);
  await sql`update profiles set ai_consent_at = now(), ai_consent_version = '2020-old' where id = ${user}`;
  assertEquals((await chat(sql, user, [text("x")])).events[0].data, { code: "consent_required", retryable: false });
  assertEquals((await sql`select count(*)::int as n from messages where user_id = ${user}`)[0].n, 0);
});

dbTest("10 messages a minute, then rate_limited", async (sql) => {
  const user = await consentingUser(sql);
  await sql`insert into messages (user_id, role, content) select ${user}, 'user', 'x' from generate_series(1, ${limits.perMinute})`;
  const { events, provider } = await chat(sql, user, [text("x")]);
  assertEquals(events, [{ event: "error", data: { code: "rate_limited", retryable: true } }]);
  assertEquals(provider.requests.length, 0);
  // Older messages do not count towards the minute.
  await sql`update messages set created_at = now() - interval '2 minutes' where user_id = ${user}`;
  assertEquals((await chat(sql, user, [text("ok")])).names, ["delta", "done"]);
});

dbTest("a failed tool goes back to the model as an error result", async (sql) => {
  const user = await consentingUser(sql);
  const { events, provider } = await chat(sql, user, [
    calls(call("complete_items", { item_ids: [crypto.randomUUID()] })),
    text("Nie znalazłem tej rzeczy."),
  ]);
  assertEquals(event(events, "tool")[1], { name: "complete_items", status: "failed" });
  const res = (provider.requests[1] as { messages: { parts: Part[] }[] }).messages.at(-1)!.parts[0] as Extract<Part, { type: "tool_result" }>;
  assertEquals(res.isError, true);
  assertMatch(res.content, /Nie znaleziono/);
  assert(!event(events, "changes").length);
});

dbTest("at most 12 tool calls per message; the rest is reported, not dropped", async (sql) => {
  const user = await consentingUser(sql);
  const many = Array.from({ length: 13 }, (_, i) => call("search", { query: `x${i}`, tables: null }));
  const { events, provider } = await chat(sql, user, [calls(...many), text("Część sprawdziłem.")]);
  assertEquals(event(events, "tool").filter((t) => t.status === "started").length, 12);
  const last = (provider.requests[1] as { messages: { parts: Part[] }[] }).messages.at(-1)!.parts;
  assertMatch((last[12] as { content: string }).content, /limit 12/);
  assertMatch((last[13] as { text: string }).text, /Limit narzędzi/);
  assertEquals(provider.requests.length, 2);
});

dbTest("at most 6 tool turns; then the model must answer in words", async (sql) => {
  const user = await consentingUser(sql);
  const turns = Array.from({ length: 8 }, (_, i) => calls(call("search", { query: `x${i}`, tables: null })));
  const { events, provider } = await chat(sql, user, turns);
  assertEquals(event(events, "tool").filter((t) => t.status === "started").length, limits.turns);
  assertEquals(provider.requests.length, limits.turns + 1);
  assertMatch(event(events, "delta").map((d) => d.text).join(""), /Nie zdążyłem zrobić wszystkiego naraz \(search\)/);
});

dbTest("archive_tile: confirm event, then the button tap archives without the model", async (sql) => {
  const user = await consentingUser(sql);
  const [tile] = await sql`insert into tiles (user_id, key, title) values (${user}, 'gym', 'Siłownia') returning id`;
  const ask = await chat(sql, user, [
    calls(call("archive_tile", { tile_id: tile.id, reason: "nieużywany" })),
    text("Pokazuję przyciski."),
  ]);
  const [confirm] = event(ask.events, "confirm");
  assertEquals(confirm.question, "Schować kafelek „Siłownia”?");
  assertEquals((await sql`select state from tiles where id = ${tile.id}`)[0].state, "active");

  const tap = await chat(sql, user, [], { text: null, confirm: { token: confirm.token, accept: true } });
  assertEquals(tap.provider.requests.length, 0);
  assertEquals(tap.names, ["delta", "changes", "done"]);
  assertEquals((await sql`select state from tiles where id = ${tile.id}`)[0].state, "archived");
  const [u] = await sql`select content from messages where client_msg_id = ${tap.input.client_msg_id} and role = 'user'`;
  assertEquals(u.content, "[przycisk: Tak — Schować kafelek „Siłownia”?]");
  // A second tap on the same button does nothing.
  const twice = await chat(sql, user, [], { text: null, confirm: { token: confirm.token, accept: true } });
  assertMatch(event(twice.events, "delta")[0].text, /już nie działa/);
});

dbTest("model failure: nothing done → message forgotten; something done → answer kept", async (sql) => {
  const user = await consentingUser(sql);
  const fail = await chat(sql, user, [new LlmUnavailable("down")]);
  assertEquals(fail.events, [{ event: "error", data: { code: "llm_unavailable", retryable: true } }]);
  assertEquals((await sql`select count(*)::int as n from messages where user_id = ${user}`)[0].n, 0);

  const half = await chat(sql, user, [
    calls(call("add_items", { items: [shopping("mleko")], tile_id: null, tile_hint: null })),
    new LlmUnavailable("down"),
  ]);
  assertEquals(half.names, ["tool", "tool", "delta", "changes", "error"]);
  const [a] = await sql`select content from messages where client_msg_id = ${half.input.client_msg_id} and role = 'assistant'`;
  assertMatch(a.content, /Przerwałem w połowie/);
  // The retry replays instead of adding the milk twice.
  const retry = await chat(sql, user, [], { client_msg_id: half.input.client_msg_id });
  assertEquals(retry.names, ["delta", "changes", "done"]);
  assertEquals((await sql`select count(*)::int as n from items where user_id = ${user}`)[0].n, 1);
});

dbTest("get_day_overview switches to the strong model", async (sql) => {
  const user = await consentingUser(sql);
  const { provider } = await chat(sql, user, [
    calls(call("get_day_overview", { date: new Date().toISOString().slice(0, 10) })),
    text("Plan dnia."),
  ]);
  assertEquals(provider.requests.map((r) => r.tier), ["fast", "strong"]);
});

dbTest("phone calendar reaches the model through get_day_overview and is not stored", async (sql) => {
  const user = await consentingUser(sql);
  const date = new Date().toISOString().slice(0, 10);
  const { provider, input } = await chat(sql, user, [
    calls(call("get_day_overview", { date })),
    text("Plan dnia."),
  ], { text: "co mam dziś?", calendar: [{ title: "Dentysta", date, start: "16:00", end: null }] });
  const sent = JSON.stringify(provider.requests[1]);
  assertStringIncludes(sent, "Dentysta");
  const rows = await sql`select content, meta::text as meta from messages where client_msg_id = ${input.client_msg_id}`;
  assertEquals(rows.length, 2);
  for (const r of rows) assert(!`${r.content}${r.meta}`.includes("Dentysta"));
});

dbTest("onboarding: own prompt, strong model; onboarded_at after the first saved thing", async (sql) => {
  const user = await consentingUser(sql, false);
  const onboardedAt = async () => (await sql`select onboarded_at from profiles where id = ${user}`)[0].onboarded_at;

  const talk = await chat(sql, user, [text("A o której wstajesz?")], { mode: "onboarding", text: "o kluczach" });
  const req = talk.provider.requests[0] as { system: string; tier: string };
  assertMatch(req.system, /Tryb: pierwsza rozmowa \(onboarding\)/);
  assert(req.system.startsWith(chatSystemPrompt));
  assertEquals(req.tier, "strong");
  assertEquals(await onboardedAt(), null);
  const [m] = await sql`select channel from messages where client_msg_id = ${talk.input.client_msg_id} limit 1`;
  assertEquals(m.channel, "onboarding");

  const save = await chat(sql, user, [
    calls(call("update_profile", {
      changes: {
        evening_digest_at: null, day_start: "07:00", evening_start: null, quiet_from: null, quiet_to: null,
        theme: null, main_block: null, display_name: null,
      },
    })),
    text("Zapisane."),
  ], { mode: "onboarding", text: "o 7" });
  assert(await onboardedAt() !== null);
  assertEquals(event(save.events, "changes")[0].tables, ["profiles"]);
});

Deno.test("request validation and SSE frames", () => {
  const id = crypto.randomUUID();
  assertEquals(parseChatInput({ client_msg_id: id, text: " hej " }).text, "hej");
  assertEquals(parseChatInput({ client_msg_id: id, confirm: { token: "t", accept: false } }).confirm, { token: "t", accept: false });
  for (const body of [
    { text: "x" },
    { client_msg_id: "1", text: "x" },
    { client_msg_id: id },
    { client_msg_id: id, text: "x".repeat(2001) },
    { client_msg_id: id, text: "x", mode: "admin" },
    { client_msg_id: id, text: "x", image_path: "a.jpg" },
    { client_msg_id: id, image_path: `${id}/../x.jpg` },
    { client_msg_id: id, text: null },
    { client_msg_id: id, confirm: { token: "t" } },
    { client_msg_id: id, text: "x", calendar: "jutro" },
    { client_msg_id: id, text: "x", calendar: [{ title: "", date: "2026-12-07" }] },
    { client_msg_id: id, text: "x", calendar: [{ title: "a", date: "7.12" }] },
    { client_msg_id: id, text: "x", calendar: [{ title: "a", date: "2026-12-07", start: "25:00" }] },
    { client_msg_id: id, text: "x", calendar: [{ title: "a".repeat(121), date: "2026-12-07" }] },
    { client_msg_id: id, text: "x", calendar: Array(61).fill({ title: "a", date: "2026-12-07" }) },
  ]) assertThrows(() => parseChatInput(body), ApiError);
  assertEquals(parseChatInput({ client_msg_id: id, text: "x" }).calendar, null);
  assertEquals(
    parseChatInput({ client_msg_id: id, text: "x", calendar: [{ title: " Wykład ", date: "2026-12-07", start: "10:15" }] }).calendar,
    [{ title: "Wykład", date: "2026-12-07", start: "10:15", end: null }],
  );
  assertEquals(sseFrame({ event: "delta", data: { text: "a\nb" } }), 'event: delta\ndata: {"text":"a\\nb"}\n\n');
});

dbTest("fridge photo: strong model gets the image, pantry only grows, path stays in meta", async (sql) => {
  const user = await consentingUser(sql);
  const files = new MemoryFiles();
  const path = `${user}/${crypto.randomUUID()}.jpg`;
  files.put("photos", path, new Uint8Array([0xff, 0xd8, 0xff, 0xd9]));
  await sql`insert into pantry_items (user_id, name, category, times_added, status)
    values (${user}, 'jajka', 'dairy', 4, 'gone')`;
  const { provider, input, events } = await chat(sql, user, [
    calls(call("update_pantry", { added: [{ name: "mleko", category: "dairy", quantity: "1 l" }], removed: [{ name: "ser", category: null, quantity: null }] })),
    calls(call("update_pantry", { added: [{ name: "mleko", category: "dairy", quantity: "1 l" }], removed: [] })),
    text("Dodałem mleko. Kupić jajka?"),
  ], { text: null, image_path: path }, files);

  const req = provider.requests[0] as { tier: string; context: string; messages: { parts: { type: string; mediaType?: string; base64?: string; text?: string }[] }[] };
  assertEquals(req.tier, "strong");
  const parts = req.messages[req.messages.length - 1].parts;
  assertEquals(parts[0], { type: "image", mediaType: "image/jpeg", base64: "/9j/2Q==" });
  assertEquals(parts[1].text, photoInstruction);
  assertMatch(req.context, /stałe do kupienia: jajka/);
  // First call tried to remove a product: refused by code, the model fixed it.
  assertEquals(event(events, "tool").map((t) => t.status), ["started", "failed", "started", "done"]);
  const rows = await sql`select name, status from pantry_items where user_id = ${user} order by name`;
  assertEquals(rows.map((r) => [r.name, r.status]), [["jajka", "gone"], ["mleko", "in_stock"]]);
  const [m] = await sql`select content, meta from messages where client_msg_id = ${input.client_msg_id} and role = 'user'`;
  assertEquals([m.content, m.meta], ["[zdjęcie]", { image_path: path }]);
  const usage = await sql`select purpose, requests from ai_usage where user_id = ${user}`;
  assertEquals(usage.map((u) => [u.purpose, u.requests]), [["photo", 3]]);
});

dbTest("photo of another user or a missing file is invalid input", async (sql) => {
  const user = await consentingUser(sql);
  const other = crypto.randomUUID();
  const files = new MemoryFiles();
  files.put("photos", `${other}/${crypto.randomUUID()}.jpg`, new Uint8Array([1]));
  for (const path of [`${other}/${crypto.randomUUID()}.jpg`, `${user}/${crypto.randomUUID()}.jpg`]) {
    const { events, provider } = await chat(sql, user, [text("x")], { image_path: path }, files);
    assertEquals(event(events, "error")[0].code, "invalid_input");
    assertEquals(provider.requests.length, 0);
  }
});

dbTest("at most 10 photos a day; text messages still go through", async (sql) => {
  const user = await consentingUser(sql);
  for (let i = 0; i < 10; i++) {
    await sql`insert into messages (user_id, role, content, channel, meta, created_at)
      values (${user}, 'user', '[zdjęcie]', 'chat', ${sql.json({ image_path: `${user}/x${i}.jpg` })}, now() - interval '2 hours')`;
  }
  const files = new MemoryFiles();
  const path = `${user}/${crypto.randomUUID()}.jpg`;
  files.put("photos", path, new Uint8Array([1]));
  const photo = await chat(sql, user, [text("x")], { text: null, image_path: path }, files);
  assertEquals(event(photo.events, "error")[0], { code: "rate_limited", retryable: true });
  assertEquals(photo.provider.requests.length, 0);
  const plain = await chat(sql, user, [text("Jasne.")]);
  assertEquals(plain.names.at(-1), "done");
});

dbTest("150 messages a day and 10 photos a day, then rate_limited without a model call (12)", async (sql) => {
  const user = await consentingUser(sql);
  // Spread over the last day, none in the last minute.
  await sql`insert into messages (user_id, role, content, created_at)
    select ${user}, 'user', 'x', now() - (g * interval '5 minutes') from generate_series(1, ${limits.perDay}) g`;
  const busy = await chat(sql, user, [text("x")]);
  assertEquals(busy.events, [{ event: "error", data: { code: "rate_limited", retryable: true } }]);
  assertEquals(busy.provider.requests.length, 0);
  // Older than a day: does not count.
  await sql`update messages set created_at = now() - interval '25 hours' where user_id = ${user}`;
  assertEquals((await chat(sql, user, [text("ok")])).names, ["delta", "done"]);

  const photos = await consentingUser(sql);
  await sql`insert into messages (user_id, role, content, meta, created_at)
    select ${photos}, 'user', '[zdjęcie]', jsonb_build_object('image_path', ${photos} || '/' || g || '.jpg'),
           now() - (g * interval '10 minutes') from generate_series(1, ${limits.photosPerDay}) g`;
  const files = new MemoryFiles();
  const path = `${photos}/${crypto.randomUUID()}.jpg`;
  files.put("photos", path, new Uint8Array([0xff, 0xd8, 0xff, 0xd9]));
  const tooMany = await chat(sql, photos, [text("x")], { text: null, image_path: path }, files);
  assertEquals(tooMany.events, [{ event: "error", data: { code: "rate_limited", retryable: true } }]);
  assertEquals(tooMany.provider.requests.length, 0);
  // Text messages still go through.
  assertEquals((await chat(sql, photos, [text("ok")])).names, ["delta", "done"]);
});

dbTest("connection lost halfway: the answer is saved and a retry does not run the tools again (8.5)", async (sql) => {
  const user = await consentingUser(sql);
  const input: ChatInput = {
    client_msg_id: crypto.randomUUID(), text: "kup mleko", mode: "chat", tile_id: null, confirm: null, image_path: null, calendar: null,
  };
  const turns = () => [
    calls(call("add_items", { items: [shopping("mleko")], tile_id: null, tile_hint: "Zakupy" })),
    text("Dodane."),
  ];
  const deps = () => ({
    db: pgDb(sql, user), admin: pgDb(sql, null), userId: user, provider: new ScriptedProvider(turns()), now: () => new Date(),
  });
  let ended: () => void;
  const done = new Promise<void>((r) => ended = r);
  const reader = eventStream(async (emit) => {
    await runChat(input, deps(), emit);
    ended();
  }).getReader();
  await reader.read(); // the first event arrives, then the phone is gone
  await reader.cancel();
  await done;
  const saved = await sql`select role from messages where client_msg_id = ${input.client_msg_id} order by role`;
  assertEquals(saved.map((m) => m.role), ["assistant", "user"]);

  const events: ChatEvent[] = [];
  await runChat(input, deps(), (e) => events.push(e));
  assertEquals(events.map((e) => e.event), ["delta", "changes", "done"]);
  const [n] = await sql`select count(*)::int as n from items where user_id = ${user} and title = 'mleko'`;
  assertEquals(n.n, 1);
});

Deno.test("a stream closed under the run does not throw into it", async () => {
  let finished = false;
  const stream = eventStream(async (emit) => {
    emit({ event: "delta", data: { text: "a" } });
    await new Promise((r) => setTimeout(r, 5));
    emit({ event: "delta", data: { text: "b" } });
    finished = true;
  });
  await stream.cancel();
  await new Promise((r) => setTimeout(r, 20));
  assert(finished);
});
