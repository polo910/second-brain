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

  static fromEnv(env = Deno.env): AnthropicProvider {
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
