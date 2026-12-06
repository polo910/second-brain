// One entry point for every AI call in the backend (spec 10.1).
// chatWithTools streams a turn with tools; generateStructured returns JSON
// matching a schema. Both report token usage for ai_usage. Tools and
// schemas use a neutral {name, description, schema} format; the adapter
// maps them to the provider. Changing provider = a new adapter.

import Anthropic from "@anthropic-ai/sdk";

export type Tier = "fast" | "strong";

export interface ToolDef {
  name: string;
  description: string;
  /** JSON Schema in the strict-mode subset (10.2). */
  schema: Record<string, unknown>;
}

export type Part =
  | { type: "text"; text: string }
  | { type: "image"; mediaType: string; base64: string }
  | { type: "tool_call"; id: string; name: string; args: unknown }
  | { type: "tool_result"; id: string; content: string; isError?: boolean };

export interface Msg {
  role: "user" | "assistant";
  parts: Part[];
  /** Provider's own content of an assistant turn (e.g. thinking blocks),
   *  passed back unchanged in the tool loop. */
  providerContent?: unknown;
}

export interface Usage {
  inputTokens: number;
  cachedTokens: number;
  outputTokens: number;
}

export type ChatEvent =
  | { type: "text"; delta: string }
  | { type: "tool_call"; id: string; name: string; args: unknown };

export type StopReason = "end" | "tool_use" | "max_tokens" | "refusal";

export interface ChatResult {
  message: Msg;
  stopReason: StopReason;
  usage: Usage;
  model: string;
}

export interface ChatRequest {
  tier: Tier;
  /** Stable part first: cached across requests (10.3). */
  system: string;
  /** Changing context (date, user data), after the cache breakpoint. */
  context?: string;
  messages: Msg[];
  tools: ToolDef[];
  maxTokens?: number;
}

export interface StructuredRequest {
  tier: Tier;
  system: string;
  input: string;
  schema: Record<string, unknown>;
  maxTokens?: number;
}

export interface LlmProvider {
  chatWithTools(req: ChatRequest, onEvent?: (e: ChatEvent) => void): Promise<ChatResult>;
  generateStructured<T>(req: StructuredRequest): Promise<{ data: T; usage: Usage; model: string }>;
}

/** Model tier is chosen by the backend by an explicit rule (10.1). */
export function tierFor(r: {
  fn: "chat" | "quick_add" | "refresh_tiles" | "daily_digest";
  mode?: "chat" | "onboarding";
  hasImage?: boolean;
  afterDayOverview?: boolean;
}): Tier {
  if (r.fn === "daily_digest") return "strong";
  if (r.fn !== "chat") return "fast";
  if (r.mode === "onboarding" || r.hasImage || r.afterDayOverview) return "strong";
  return "fast";
}

export class LlmUnavailable extends Error {}

// ---------------------------------------------------------------------------
// Anthropic adapter

export interface AnthropicOptions {
  client?: Anthropic;
  apiKey?: string;
  models?: Partial<Record<Tier, string>>;
  /** For tests: a fetch that never leaves the process. */
  fetch?: typeof fetch;
}

export const defaultModels: Record<Tier, string> = {
  fast: "claude-haiku-5-5",
  strong: "claude-sonnet-5-5",
};

export class AnthropicProvider implements LlmProvider {
  private client: Anthropic;
  readonly models: Record<Tier, string>;

  constructor(opts: AnthropicOptions = {}) {
    this.client = opts.client ??
      new Anthropic({ apiKey: opts.apiKey, fetch: opts.fetch, maxRetries: 2 });
    this.models = { ...defaultModels, ...opts.models };
  }

  static fromEnv(env: { get(key: string): string | undefined } = Deno.env): AnthropicProvider {
    return new AnthropicProvider({
      apiKey: env.get("ANTHROPIC_API_KEY"),
      models: {
        fast: env.get("LLM_MODEL_FAST") ?? defaultModels.fast,
        strong: env.get("LLM_MODEL_STRONG") ?? defaultModels.strong,
      },
    });
  }

  /** Neutral tool → Anthropic tool with strict schema validation. */
  static tool(t: ToolDef): Anthropic.Tool {
    return {
      name: t.name,
      description: t.description,
      input_schema: t.schema as Anthropic.Tool.InputSchema,
      strict: true,
    } as Anthropic.Tool;
  }

  /** System prompt as blocks: the stable part carries the cache breakpoint,
   *  so tools + system are reused across requests (tools render first). */
  static system(stable: string, context?: string): Anthropic.TextBlockParam[] {
    const blocks: Anthropic.TextBlockParam[] = [
      { type: "text", text: stable, cache_control: { type: "ephemeral" } },
    ];
    if (context) blocks.push({ type: "text", text: context });
    return blocks;
  }

  static messages(msgs: Msg[]): Anthropic.MessageParam[] {
    return msgs.map((m) => {
      if (m.role === "assistant" && m.providerContent) {
        return { role: "assistant", content: m.providerContent as Anthropic.ContentBlockParam[] };
      }
      const content: Anthropic.ContentBlockParam[] = m.parts.map((p) => {
        switch (p.type) {
          case "text":
            return { type: "text", text: p.text };
          case "image":
            return {
              type: "image",
              source: { type: "base64", media_type: p.mediaType as "image/jpeg", data: p.base64 },
            };
          case "tool_call":
            return { type: "tool_use", id: p.id, name: p.name, input: p.args as Record<string, unknown> };
          case "tool_result":
            return { type: "tool_result", tool_use_id: p.id, content: p.content, is_error: p.isError };
        }
      });
      return { role: m.role, content };
    });
  }

  static usage(u: Anthropic.Usage): Usage {
    return {
      inputTokens: (u.input_tokens ?? 0) + (u.cache_creation_input_tokens ?? 0),
      cachedTokens: u.cache_read_input_tokens ?? 0,
      outputTokens: u.output_tokens ?? 0,
    };
  }

  static stopReason(r: string | null): StopReason {
    switch (r) {
      case "tool_use":
        return "tool_use";
      case "max_tokens":
        return "max_tokens";
      case "refusal":
        return "refusal";
      default:
        return "end";
    }
  }

  async chatWithTools(req: ChatRequest, onEvent?: (e: ChatEvent) => void): Promise<ChatResult> {
    const model = this.models[req.tier];
    let final: Anthropic.Message;
    try {
      const params = {
        model,
        max_tokens: req.maxTokens ?? 16000,
        // Short chat turns: keep thinking light (10.1 fast tier).
        output_config: { effort: req.tier === "fast" ? "low" : "medium" },
        system: AnthropicProvider.system(req.system, req.context),
        tools: req.tools.map(AnthropicProvider.tool),
        messages: AnthropicProvider.messages(req.messages),
      } as Anthropic.MessageStreamParams;
      // Strong tier: if the model declines on a safety classifier, the API
      // reruns the turn on a fallback model chosen by refusal category.
      const stream = req.tier === "strong"
        ? this.client.beta.messages.stream({
          ...params,
          betas: ["server-side-fallback-2026-07-01"],
          fallbacks: "default",
        } as unknown as Parameters<Anthropic["beta"]["messages"]["stream"]>[0]) as unknown as ReturnType<Anthropic["messages"]["stream"]>
        : this.client.messages.stream(params);
      stream.on("text", (delta: string) => onEvent?.({ type: "text", delta }));
      final = await stream.finalMessage();
    } catch (e) {
      if (e instanceof Anthropic.APIError || e instanceof Error) {
        throw new LlmUnavailable((e as Error).name);
      }
      throw e;
    }

    const parts: Part[] = [];
    for (const b of final.content) {
      if (b.type === "text") parts.push({ type: "text", text: b.text });
      if (b.type === "tool_use") {
        const call = { type: "tool_call" as const, id: b.id, name: b.name, args: b.input };
        parts.push(call);
        onEvent?.(call);
      }
    }
    return {
      message: { role: "assistant", parts, providerContent: final.content },
      stopReason: AnthropicProvider.stopReason(final.stop_reason),
      usage: AnthropicProvider.usage(final.usage),
      model: final.model ?? model,
    };
  }

  async generateStructured<T>(req: StructuredRequest): Promise<{ data: T; usage: Usage; model: string }> {
    const model = this.models[req.tier];
    let res: Anthropic.Message;
    try {
      res = await this.client.messages.create({
        model,
        max_tokens: req.maxTokens ?? 16000,
        output_config: {
          effort: "low",
          format: { type: "json_schema", schema: req.schema },
        },
        system: AnthropicProvider.system(req.system),
        messages: [{ role: "user", content: req.input }],
      } as Anthropic.MessageCreateParamsNonStreaming);
    } catch (e) {
      throw new LlmUnavailable((e as Error).name);
    }
    if (res.stop_reason === "refusal" || res.stop_reason === "max_tokens") {
      throw new LlmUnavailable(res.stop_reason);
    }
    const text = res.content.find((b) => b.type === "text");
    if (!text || text.type !== "text") throw new LlmUnavailable("no text");
    return { data: JSON.parse(text.text) as T, usage: AnthropicProvider.usage(res.usage), model: res.model ?? model };
  }
}

// ---------------------------------------------------------------------------
// OpenAI-compatible adapter (spec 10.1, 13): any server with the Chat
// Completions API, e.g. an open-source model on vLLM. Plain fetch, no SDK.

export interface OpenAiCompatibleOptions {
  /** API root, e.g. `http://vllm:8000/v1`. */
  baseUrl: string;
  apiKey?: string;
  models: Record<Tier, string>;
  /** For tests: a fetch that never leaves the process. */
  fetch?: typeof fetch;
  /** Extra attempts after a 429 / 5xx / network error. */
  retries?: number;
}

type OaMessage = Record<string, unknown>;

export class OpenAiCompatibleProvider implements LlmProvider {
  readonly models: Record<Tier, string>;
  private readonly fetch: typeof fetch;
  private readonly retries: number;

  constructor(private readonly opts: OpenAiCompatibleOptions) {
    this.models = opts.models;
    this.fetch = opts.fetch ?? fetch;
    this.retries = opts.retries ?? 2;
  }

  /** Neutral tool → `function` tool; the schema goes to `parameters`. */
  static tool(t: ToolDef): Record<string, unknown> {
    return {
      type: "function",
      function: { name: t.name, description: t.description, parameters: t.schema, strict: true },
    };
  }

  /** One system message (many chat templates allow only one): the stable
   *  part first, so a prefix cache (vLLM) can reuse it. */
  static messages(system: string, context: string | undefined, msgs: Msg[]): OaMessage[] {
    const out: OaMessage[] = [{ role: "system", content: context ? `${system}\n\n${context}` : system }];
    for (const m of msgs) {
      if (m.role === "assistant") {
        const text = m.parts.filter((p) => p.type === "text").map((p) => (p as { text: string }).text).join("");
        const calls = m.parts.filter((p) => p.type === "tool_call") as Extract<Part, { type: "tool_call" }>[];
        out.push({
          role: "assistant",
          content: text || null,
          ...(calls.length
            ? {
              tool_calls: calls.map((c) => ({
                id: c.id,
                type: "function",
                function: { name: c.name, arguments: JSON.stringify(c.args) },
              })),
            }
            : {}),
        });
        continue;
      }
      // Tool results must follow the assistant turn directly, as `tool` messages.
      const content: Record<string, unknown>[] = [];
      for (const p of m.parts) {
        if (p.type === "tool_result") {
          out.push({ role: "tool", tool_call_id: p.id, content: p.isError ? `Błąd: ${p.content}` : p.content });
        } else if (p.type === "text") {
          content.push({ type: "text", text: p.text });
        } else if (p.type === "image") {
          content.push({ type: "image_url", image_url: { url: `data:${p.mediaType};base64,${p.base64}` } });
        }
      }
      if (content.length) {
        const onlyText = content.every((c) => c.type === "text");
        out.push({ role: "user", content: onlyText ? content.map((c) => c.text).join("\n\n") : content });
      }
    }
    return out;
  }

  static usage(u: Record<string, unknown> | undefined): Usage {
    const prompt = Number(u?.prompt_tokens ?? 0);
    const cached = Number((u?.prompt_tokens_details as Record<string, unknown> | undefined)?.cached_tokens ?? 0);
    return { inputTokens: prompt - cached, cachedTokens: cached, outputTokens: Number(u?.completion_tokens ?? 0) };
  }

  static stopReason(r: unknown): StopReason {
    switch (r) {
      case "tool_calls":
        return "tool_use";
      case "length":
        return "max_tokens";
      case "content_filter":
        return "refusal";
      default:
        return "end";
    }
  }

  /** POST with retries on rate limits, server errors and lost connections. */
  private async post(body: Record<string, unknown>): Promise<Response> {
    const url = `${this.opts.baseUrl.replace(/\/+$/, "")}/chat/completions`;
    const headers: Record<string, string> = { "content-type": "application/json" };
    if (this.opts.apiKey) headers.authorization = `Bearer ${this.opts.apiKey}`;
    for (let attempt = 0;; attempt++) {
      let res: Response | null = null;
      try {
        res = await this.fetch(url, { method: "POST", headers, body: JSON.stringify(body) });
      } catch {
        res = null;
      }
      if (res?.ok) return res;
      const retryable = res == null || res.status === 429 || res.status >= 500;
      await res?.body?.cancel();
      if (!retryable || attempt >= this.retries) throw new LlmUnavailable(res ? `http ${res.status}` : "network");
    }
  }

  async chatWithTools(req: ChatRequest, onEvent?: (e: ChatEvent) => void): Promise<ChatResult> {
    const model = this.models[req.tier];
    const res = await this.post({
      model,
      max_tokens: req.maxTokens ?? 16000,
      stream: true,
      stream_options: { include_usage: true },
      messages: OpenAiCompatibleProvider.messages(req.system, req.context, req.messages),
      ...(req.tools.length ? { tools: req.tools.map(OpenAiCompatibleProvider.tool) } : {}),
    });

    let text = "";
    let finish: unknown = null;
    let usage: Record<string, unknown> | undefined;
    let served = model;
    const calls: { id: string; name: string; args: string }[] = [];
    try {
      for await (const chunk of sseData(res.body!)) {
        if (typeof chunk.model === "string") served = chunk.model;
        if (chunk.usage) usage = chunk.usage as Record<string, unknown>;
        const choice = (chunk.choices as Record<string, unknown>[] | undefined)?.[0];
        if (!choice) continue;
        if (choice.finish_reason) finish = choice.finish_reason;
        const delta = (choice.delta ?? {}) as Record<string, unknown>;
        if (typeof delta.content === "string" && delta.content) {
          text += delta.content;
          onEvent?.({ type: "text", delta: delta.content });
        }
        for (const tc of (delta.tool_calls as Record<string, unknown>[] | undefined) ?? []) {
          const i = Number(tc.index ?? calls.length);
          const fn = (tc.function ?? {}) as Record<string, unknown>;
          calls[i] ??= { id: "", name: "", args: "" };
          if (typeof tc.id === "string") calls[i].id = tc.id;
          if (typeof fn.name === "string") calls[i].name += fn.name;
          if (typeof fn.arguments === "string") calls[i].args += fn.arguments;
        }
      }
    } catch {
      throw new LlmUnavailable("stream");
    }

    const parts: Part[] = [];
    if (text) parts.push({ type: "text", text });
    for (const [i, c] of calls.entries()) {
      if (!c) continue;
      let args: unknown;
      try {
        args = c.args ? JSON.parse(c.args) : {};
      } catch {
        args = c.args; // fails argument checks and goes back to the model (10.2)
      }
      const call = { type: "tool_call" as const, id: c.id || `call_${i}`, name: c.name, args };
      parts.push(call);
      onEvent?.(call);
    }
    const stopReason = calls.length && finish !== "length" ? "tool_use" : OpenAiCompatibleProvider.stopReason(finish);
    return {
      message: { role: "assistant", parts },
      stopReason,
      usage: OpenAiCompatibleProvider.usage(usage),
      model: served,
    };
  }

  async generateStructured<T>(req: StructuredRequest): Promise<{ data: T; usage: Usage; model: string }> {
    const model = this.models[req.tier];
    const res = await this.post({
      model,
      max_tokens: req.maxTokens ?? 16000,
      messages: [{ role: "system", content: req.system }, { role: "user", content: req.input }],
      response_format: { type: "json_schema", json_schema: { name: "output", schema: req.schema, strict: true } },
    });
    let body: Record<string, unknown>;
    try {
      body = await res.json();
    } catch {
      throw new LlmUnavailable("bad json");
    }
    const choice = (body.choices as Record<string, unknown>[] | undefined)?.[0];
    const reason = OpenAiCompatibleProvider.stopReason(choice?.finish_reason);
    if (reason === "max_tokens" || reason === "refusal") throw new LlmUnavailable(reason);
    const content = (choice?.message as Record<string, unknown> | undefined)?.content;
    if (typeof content !== "string") throw new LlmUnavailable("no text");
    let data: T;
    try {
      data = JSON.parse(content) as T;
    } catch {
      throw new LlmUnavailable("not json");
    }
    return {
      data,
      usage: OpenAiCompatibleProvider.usage(body.usage as Record<string, unknown> | undefined),
      model: typeof body.model === "string" ? body.model : model,
    };
  }
}

/** JSON objects from `data:` lines of an SSE body, until `[DONE]`. */
async function* sseData(body: ReadableStream<Uint8Array>): AsyncGenerator<Record<string, unknown>> {
  const reader = body.pipeThrough(new TextDecoderStream()).getReader();
  let buf = "";
  while (true) {
    const { value, done } = await reader.read();
    if (value) buf += value;
    let nl: number;
    while ((nl = buf.indexOf("\n")) >= 0) {
      const line = buf.slice(0, nl).replace(/\r$/, "");
      buf = buf.slice(nl + 1);
      if (!line.startsWith("data:")) continue;
      const data = line.slice(5).trim();
      if (data === "[DONE]") return;
      if (data) yield JSON.parse(data);
    }
    if (done) return;
  }
}

/** The provider chosen by the environment: `LLM_PROVIDER` = `anthropic`
 *  (default) or `openai_compatible` (with `LLM_BASE_URL`, `LLM_API_KEY`,
 *  `LLM_MODEL_FAST`, `LLM_MODEL_STRONG`). */
export function providerFromEnv(env: { get(key: string): string | undefined } = Deno.env): LlmProvider {
  const kind = env.get("LLM_PROVIDER") ?? "anthropic";
  if (kind === "anthropic") return AnthropicProvider.fromEnv(env);
  if (kind !== "openai_compatible") throw new Error(`unknown LLM_PROVIDER: ${kind}`);
  const baseUrl = env.get("LLM_BASE_URL");
  const fast = env.get("LLM_MODEL_FAST");
  if (!baseUrl || !fast) throw new Error("openai_compatible needs LLM_BASE_URL and LLM_MODEL_FAST");
  return new OpenAiCompatibleProvider({
    baseUrl,
    apiKey: env.get("LLM_API_KEY"),
    models: { fast, strong: env.get("LLM_MODEL_STRONG") ?? fast },
  });
}

// ---------------------------------------------------------------------------
// Test provider: replays scripted turns, records requests.

export class ScriptedProvider implements LlmProvider {
  readonly requests: (ChatRequest | StructuredRequest)[] = [];
  constructor(
    private turns: Array<{ parts: Part[]; stopReason?: StopReason } | Error>,
    private structured: unknown[] = [],
  ) {}

  chatWithTools(req: ChatRequest, onEvent?: (e: ChatEvent) => void): Promise<ChatResult> {
    this.requests.push(structuredClone(req));
    const turn = this.turns.shift();
    if (!turn) return Promise.reject(new LlmUnavailable("script exhausted"));
    if (turn instanceof Error) return Promise.reject(turn);
    for (const p of turn.parts) {
      if (p.type === "text") onEvent?.({ type: "text", delta: p.text });
      if (p.type === "tool_call") onEvent?.(p);
    }
    const hasCall = turn.parts.some((p) => p.type === "tool_call");
    return Promise.resolve({
      message: { role: "assistant", parts: turn.parts },
      stopReason: turn.stopReason ?? (hasCall ? "tool_use" : "end"),
      usage: { inputTokens: 100, cachedTokens: 50, outputTokens: 10 },
      model: `scripted-${req.tier}`,
    });
  }

  generateStructured<T>(req: StructuredRequest): Promise<{ data: T; usage: Usage; model: string }> {
    this.requests.push(structuredClone(req));
    if (this.structured.length === 0) return Promise.reject(new LlmUnavailable("script exhausted"));
    return Promise.resolve({
      data: this.structured.shift() as T,
      usage: { inputTokens: 100, cachedTokens: 0, outputTokens: 20 },
      model: `scripted-${req.tier}`,
    });
  }
}

// ---------------------------------------------------------------------------
// Usage accounting (ai_usage, spec 12).

export interface UsageSink {
  rpc(fn: string, args: Record<string, unknown>): PromiseLike<{ error: unknown }>;
}

/** Adds one request and its tokens to today's ai_usage row. */
export async function recordUsage(
  db: UsageSink,
  userId: string,
  purpose: "chat" | "quick_add" | "refresh" | "digest" | "photo",
  model: string,
  usage: Usage,
): Promise<void> {
  const { error } = await db.rpc("record_ai_usage", {
    p_user_id: userId,
    p_model: model,
    p_purpose: purpose,
    p_input: usage.inputTokens,
    p_cached: usage.cachedTokens,
    p_output: usage.outputTokens,
  });
  if (error) console.error("record_ai_usage failed");
}
