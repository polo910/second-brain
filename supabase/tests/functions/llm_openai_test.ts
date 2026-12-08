// OpenAI-compatible adapter (spec 10.1, 13) on a fake fetch: request shape,
// streamed text and tool calls, usage, structured output, retries, errors.

import { assert, assertEquals, assertRejects, assertThrows } from "@std/assert";
import {
  type ChatEvent,
  LlmUnavailable,
  type Msg,
  OpenAiCompatibleProvider,
  providerFromEnv,
  AnthropicProvider,
  type ToolDef,
} from "../../functions/_shared/llm_provider.ts";

const tool: ToolDef = {
  name: "add_items",
  description: "Adds things",
  schema: { type: "object", additionalProperties: false, properties: { title: { type: "string" } }, required: ["title"] },
};

/** Fake fetch: records URL, headers and bodies; answers in order. */
function fakeFetch(answers: Array<() => Response>) {
  const calls: { url: string; headers: Headers; body: Record<string, unknown> }[] = [];
  const f = (url: string | URL | Request, init?: RequestInit) => {
    calls.push({ url: String(url), headers: new Headers(init?.headers), body: JSON.parse(String(init?.body)) });
    const next = answers.shift();
    if (!next) return Promise.reject(new TypeError("no answer"));
    return Promise.resolve(next());
  };
  return { fetch: f as typeof fetch, calls };
}

const sse = (chunks: unknown[]) => () =>
  new Response(chunks.map((c) => `data: ${JSON.stringify(c)}\n\n`).join("") + "data: [DONE]\n\n", {
    headers: { "content-type": "text/event-stream" },
  });

const provider = (f: typeof fetch, retries = 2) =>
  new OpenAiCompatibleProvider({
    baseUrl: "http://vllm.local/v1/",
    apiKey: "k",
    models: { fast: "open-small", strong: "open-large" },
    fetch: f,
    retries,
  });

Deno.test("openai-compatible: streams text and tool calls, maps the request", async () => {
  const f = fakeFetch([sse([
    { model: "open-small", choices: [{ index: 0, delta: { role: "assistant", content: "Zapisuję" } }] },
    { choices: [{ index: 0, delta: { content: "." } }] },
    { choices: [{ index: 0, delta: { tool_calls: [{ index: 0, id: "call_1", type: "function", function: { name: "add_items", arguments: '{"ti' } }] } }] },
    { choices: [{ index: 0, delta: { tool_calls: [{ index: 0, function: { arguments: 'tle":"mleko"}' } }] } }] },
    { choices: [{ index: 0, delta: {}, finish_reason: "tool_calls" }] },
    { choices: [], usage: { prompt_tokens: 120, completion_tokens: 15, prompt_tokens_details: { cached_tokens: 100 } } },
  ])]);
  const events: ChatEvent[] = [];
  const history: Msg[] = [
    { role: "user", parts: [{ type: "text", text: "kup mleko" }] },
    { role: "assistant", parts: [{ type: "text", text: "Hm" }, { type: "tool_call", id: "c0", name: "search", args: { query: "mleko" } }] },
    { role: "user", parts: [{ type: "tool_result", id: "c0", content: '{"hits":[]}' }] },
    { role: "user", parts: [{ type: "image", mediaType: "image/jpeg", base64: "AAAA" }, { type: "text", text: "lodówka" }] },
  ];
  const res = await provider(f.fetch).chatWithTools(
    { tier: "fast", system: "STABLE", context: "DZIŚ", messages: history, tools: [tool] },
    (e) => events.push(e),
  );

  assertEquals(f.calls[0].url, "http://vllm.local/v1/chat/completions");
  assertEquals(f.calls[0].headers.get("authorization"), "Bearer k");
  const body = f.calls[0].body;
  assertEquals(body.model, "open-small");
  assertEquals(body.stream, true);
  assertEquals(body.tools, [{
    type: "function",
    function: { name: "add_items", description: "Adds things", parameters: tool.schema, strict: true },
  }]);
  assertEquals(body.messages, [
    { role: "system", content: "STABLE\n\nDZIŚ" },
    { role: "user", content: "kup mleko" },
    {
      role: "assistant",
      content: "Hm",
      tool_calls: [{ id: "c0", type: "function", function: { name: "search", arguments: '{"query":"mleko"}' } }],
    },
    { role: "tool", tool_call_id: "c0", content: '{"hits":[]}' },
    {
      role: "user",
      content: [
        { type: "image_url", image_url: { url: "data:image/jpeg;base64,AAAA" } },
        { type: "text", text: "lodówka" },
      ],
    },
  ]);

  assertEquals(res.stopReason, "tool_use");
  assertEquals(res.model, "open-small");
  assertEquals(res.usage, { inputTokens: 20, cachedTokens: 100, outputTokens: 15 });
  assertEquals(res.message.parts, [
    { type: "text", text: "Zapisuję." },
    { type: "tool_call", id: "call_1", name: "add_items", args: { title: "mleko" } },
  ]);
  assertEquals(events.map((e) => e.type), ["text", "text", "tool_call"]);
});

Deno.test("openai-compatible: broken tool arguments go back as text; finish reasons", async () => {
  const f = fakeFetch([
    sse([
      { choices: [{ index: 0, delta: { tool_calls: [{ index: 0, function: { name: "add_items", arguments: "{oops" } }] } }] },
      { choices: [{ index: 0, delta: {}, finish_reason: "tool_calls" }] },
    ]),
    sse([{ choices: [{ index: 0, delta: { content: "…" }, finish_reason: "length" }] }]),
    sse([{ choices: [{ index: 0, delta: {}, finish_reason: "content_filter" }] }]),
  ]);
  const p = provider(f.fetch);
  const req = { tier: "strong" as const, system: "S", messages: [], tools: [] };
  const broken = await p.chatWithTools(req);
  assertEquals(broken.message.parts, [{ type: "tool_call", id: "call_0", name: "add_items", args: "{oops" }]);
  assertEquals(f.calls[0].body.model, "open-large");
  assert(!("tools" in f.calls[0].body));
  assertEquals((await p.chatWithTools(req)).stopReason, "max_tokens");
  assertEquals((await p.chatWithTools(req)).stopReason, "refusal");
});

Deno.test("openai-compatible: retries 429/5xx/network, then LlmUnavailable; 400 is not retried", async () => {
  const ok = sse([{ choices: [{ index: 0, delta: { content: "ok" }, finish_reason: "stop" }] }]);
  const req = { tier: "fast" as const, system: "S", messages: [], tools: [] };
  const flaky = fakeFetch([() => new Response("busy", { status: 429 }), () => new Response("x", { status: 503 }), ok]);
  assertEquals((await provider(flaky.fetch).chatWithTools(req)).stopReason, "end");
  assertEquals(flaky.calls.length, 3);

  const down = fakeFetch([]);
  await assertRejects(() => provider(down.fetch, 1).chatWithTools(req), LlmUnavailable);
  assertEquals(down.calls.length, 2);

  const bad = fakeFetch([() => new Response("bad", { status: 400 }), ok]);
  await assertRejects(() => provider(bad.fetch).chatWithTools(req), LlmUnavailable);
  assertEquals(bad.calls.length, 1);
});

Deno.test("openai-compatible: structured output through json_schema", async () => {
  const json = (body: unknown) => () => new Response(JSON.stringify(body), { headers: { "content-type": "application/json" } });
  const f = fakeFetch([
    json({
      model: "open-small",
      choices: [{ message: { role: "assistant", content: '{"tiles":[]}' }, finish_reason: "stop" }],
      usage: { prompt_tokens: 50, completion_tokens: 5 },
    }),
    json({ choices: [{ message: { content: '{"tiles":' }, finish_reason: "length" }] }),
    json({ choices: [{ message: { content: "nie json" }, finish_reason: "stop" }] }),
  ]);
  const p = provider(f.fetch);
  const schema = { type: "object", properties: { tiles: { type: "array" } }, required: ["tiles"] };
  const req = { tier: "fast" as const, system: "S", input: "dane", schema };
  const out = await p.generateStructured<{ tiles: unknown[] }>(req);
  assertEquals(out.data, { tiles: [] });
  assertEquals(out.usage, { inputTokens: 50, cachedTokens: 0, outputTokens: 5 });
  assertEquals(f.calls[0].body.response_format, {
    type: "json_schema",
    json_schema: { name: "output", schema, strict: true },
  });
  assertEquals(f.calls[0].body.messages, [{ role: "system", content: "S" }, { role: "user", content: "dane" }]);
  await assertRejects(() => p.generateStructured(req), LlmUnavailable);
  await assertRejects(() => p.generateStructured(req), LlmUnavailable);
});

Deno.test("providerFromEnv picks the adapter", () => {
  const env = (vars: Record<string, string>) => ({ get: (k: string) => vars[k] });
  assert(providerFromEnv(env({})) instanceof AnthropicProvider);
  const open = providerFromEnv(env({
    LLM_PROVIDER: "openai_compatible",
    LLM_BASE_URL: "http://vllm.local/v1",
    LLM_MODEL_FAST: "open-small",
  }));
  assert(open instanceof OpenAiCompatibleProvider);
  assertEquals((open as OpenAiCompatibleProvider).models, { fast: "open-small", strong: "open-small" });
  assertThrows(() => providerFromEnv(env({ LLM_PROVIDER: "openai_compatible" })));
  assertThrows(() => providerFromEnv(env({ LLM_PROVIDER: "gemini" })));
});
