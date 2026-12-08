import { assert, assertEquals, assertRejects } from "@std/assert";
import {
  AnthropicProvider,
  type ChatEvent,
  LlmUnavailable,
  recordUsage,
  ScriptedProvider,
  tierFor,
  type ToolDef,
} from "../../functions/_shared/llm_provider.ts";

const tool: ToolDef = {
  name: "add_items",
  description: "Adds things",
  schema: {
    type: "object",
    additionalProperties: false,
    properties: { title: { type: "string" } },
    required: ["title"],
  },
};

function sse(events: Record<string, unknown>[]): string {
  return events.map((e) => `event: ${e.type}\ndata: ${JSON.stringify(e)}\n\n`).join("");
}

/** Fake fetch: records request bodies, answers with [body, status]. */
function fakeFetch(answers: Array<[string, number, string]>) {
  const bodies: Record<string, unknown>[] = [];
  const f = (_url: string | URL | Request, init?: RequestInit) => {
    bodies.push(JSON.parse(String(init?.body)));
    const [body, status, type] = answers.shift()!;
    return Promise.resolve(new Response(body, { status, headers: { "content-type": type } }));
  };
  return { fetch: f as typeof fetch, bodies };
}

const streamTurn = sse([
  {
    type: "message_start",
    message: {
      id: "msg_1", type: "message", role: "assistant", model: "claude-haiku-5-5",
      content: [], stop_reason: null, stop_sequence: null,
      usage: { input_tokens: 20, cache_creation_input_tokens: 5, cache_read_input_tokens: 300, output_tokens: 1 },
    },
  },
  { type: "content_block_start", index: 0, content_block: { type: "text", text: "" } },
  { type: "content_block_delta", index: 0, delta: { type: "text_delta", text: "Zapisuję " } },
  { type: "content_block_delta", index: 0, delta: { type: "text_delta", text: "mleko." } },
  { type: "content_block_stop", index: 0 },
  { type: "content_block_start", index: 1, content_block: { type: "tool_use", id: "tu_1", name: "add_items", input: {} } },
  { type: "content_block_delta", index: 1, delta: { type: "input_json_delta", partial_json: '{"title":' } },
  { type: "content_block_delta", index: 1, delta: { type: "input_json_delta", partial_json: '"mleko"}' } },
  { type: "content_block_stop", index: 1 },
  { type: "message_delta", delta: { stop_reason: "tool_use", stop_sequence: null }, usage: { output_tokens: 42 } },
  { type: "message_stop" },
]);

Deno.test("tier rule (10.1)", () => {
  assertEquals(tierFor({ fn: "quick_add" }), "fast");
  assertEquals(tierFor({ fn: "refresh_tiles" }), "fast");
  assertEquals(tierFor({ fn: "chat", mode: "chat" }), "fast");
  assertEquals(tierFor({ fn: "chat", mode: "onboarding" }), "strong");
  assertEquals(tierFor({ fn: "chat", hasImage: true }), "strong");
  assertEquals(tierFor({ fn: "chat", afterDayOverview: true }), "strong");
  assertEquals(tierFor({ fn: "daily_digest" }), "strong");
});

Deno.test("chatWithTools streams text and tool calls, maps usage", async () => {
  const f = fakeFetch([[streamTurn, 200, "text/event-stream"]]);
  const p = new AnthropicProvider({ apiKey: "test", fetch: f.fetch });
  const events: ChatEvent[] = [];
  const res = await p.chatWithTools({
    tier: "fast",
    system: "STABLE PROMPT",
    context: "Dziś: 2026-11-24",
    messages: [{ role: "user", parts: [{ type: "text", text: "kup mleko" }] }],
    tools: [tool],
  }, (e) => events.push(e));

  assertEquals(events, [
    { type: "text", delta: "Zapisuję " },
    { type: "text", delta: "mleko." },
    { type: "tool_call", id: "tu_1", name: "add_items", args: { title: "mleko" } },
  ]);
  assertEquals(res.stopReason, "tool_use");
  assertEquals(res.usage, { inputTokens: 25, cachedTokens: 300, outputTokens: 42 });
  assert(res.message.providerContent, "raw content kept for the next turn");

  // Request shape: model by tier, strict tools, cache breakpoint on the
  // stable system block only, streaming.
  const body = f.bodies[0];
  assertEquals(body.model, "claude-haiku-5-5");
  assertEquals(body.stream, true);
  const tools = body.tools as Record<string, unknown>[];
  assertEquals(tools[0].strict, true);
  assertEquals(tools[0].input_schema, tool.schema);
  const system = body.system as Record<string, unknown>[];
  assertEquals(system[0], { type: "text", text: "STABLE PROMPT", cache_control: { type: "ephemeral" } });
  assertEquals(system[1], { type: "text", text: "Dziś: 2026-11-24" });
});

Deno.test("assistant turns are sent back with their raw content", () => {
  const raw = [{ type: "thinking", thinking: "", signature: "sig" }, { type: "text", text: "Hej" }];
  const msgs = AnthropicProvider.messages([
    { role: "assistant", parts: [{ type: "text", text: "Hej" }], providerContent: raw },
    { role: "user", parts: [{ type: "tool_result", id: "tu_1", content: "{\"ok\":true}" }] },
  ]);
  assertEquals(msgs[0].content as unknown, raw);
  assertEquals(msgs[1].content as unknown, [{ type: "tool_result", tool_use_id: "tu_1", content: "{\"ok\":true}", is_error: undefined }]);
});

Deno.test("strong tier uses the strong model; API errors become LlmUnavailable", async () => {
  const f = fakeFetch([[JSON.stringify({ type: "error", error: { type: "invalid_request_error", message: "x" } }), 400, "application/json"]]);
  const p = new AnthropicProvider({ apiKey: "test", fetch: f.fetch });
  await assertRejects(
    () => p.chatWithTools({ tier: "strong", system: "s", messages: [], tools: [] }),
    LlmUnavailable,
  );
  assertEquals(f.bodies[0].model, "claude-sonnet-5-5");
  assertEquals(f.bodies[0].fallbacks, "default");
});

Deno.test("generateStructured sends a JSON schema and parses the answer", async () => {
  const schema = { type: "object", additionalProperties: false, properties: { status: { type: "string" } }, required: ["status"] };
  const reply = {
    id: "msg_2", type: "message", role: "assistant", model: "claude-haiku-5-5",
    content: [{ type: "text", text: '{"status":"Dziś odpoczynek"}' }],
    stop_reason: "end_turn", stop_sequence: null,
    usage: { input_tokens: 10, cache_read_input_tokens: 0, output_tokens: 8 },
  };
  const f = fakeFetch([[JSON.stringify(reply), 200, "application/json"]]);
  const p = new AnthropicProvider({ apiKey: "test", fetch: f.fetch });
  const res = await p.generateStructured<{ status: string }>({ tier: "fast", system: "s", input: "dane", schema });
  assertEquals(res.data.status, "Dziś odpoczynek");
  const cfg = f.bodies[0].output_config as Record<string, unknown>;
  assertEquals(cfg.format, { type: "json_schema", schema });
});

Deno.test("scripted provider replays turns for function tests", async () => {
  const p = new ScriptedProvider([
    { parts: [{ type: "tool_call", id: "1", name: "add_items", args: { title: "x" } }] },
    { parts: [{ type: "text", text: "Gotowe" }] },
  ]);
  const first = await p.chatWithTools({ tier: "fast", system: "", messages: [], tools: [] });
  assertEquals(first.stopReason, "tool_use");
  const second = await p.chatWithTools({ tier: "fast", system: "", messages: [], tools: [] });
  assertEquals(second.stopReason, "end");
  await assertRejects(() => p.chatWithTools({ tier: "fast", system: "", messages: [], tools: [] }), LlmUnavailable);
});

Deno.test("recordUsage calls record_ai_usage with the totals", async () => {
  const calls: unknown[] = [];
  await recordUsage(
    { rpc: (fn, args) => { calls.push([fn, args]); return Promise.resolve({ error: null }); } },
    "u1", "chat", "claude-haiku-5-5", { inputTokens: 5, cachedTokens: 3, outputTokens: 2 },
  );
  assertEquals(calls, [["record_ai_usage", {
    p_user_id: "u1", p_model: "claude-haiku-5-5", p_purpose: "chat",
    p_input: 5, p_cached: 3, p_output: 2,
  }]]);
});
