// quick_add (spec 8.2, 8.5): one turn of the fast model sorts an entry from
// "Wrzuć coś…" with up to 3 tools. If the model does not answer in 8 s, fails,
// or nothing gets saved, the text is saved unchanged as an `inbox` item.
// The user's text is never lost.

import { hasAiConsent } from "../_shared/consent.ts";
import { calendar, tileLine, userToday } from "../_shared/context.ts";
import type { Db, Row } from "../_shared/db.ts";
import { ApiError } from "../_shared/errors.ts";
import { type LlmProvider, type Part, recordUsage, tierFor } from "../_shared/llm_provider.ts";
import { quickAddSystemPrompt } from "../_shared/prompts.ts";
import { runTool, type ToolCtx, toolByName } from "../_shared/tools.ts";

export const quickLimits = { tools: 3, timeoutMs: 8_000, perHour: 60, textMax: 2000 };

/** Tools the sorter may use: only ones that save something new or tick it off. */
export const quickTools = ["add_items", "create_routine", "create_event", "complete_items", "log_routine", "log_metric"]
  .map((n) => toolByName.get(n)!);

export interface QuickInput {
  client_msg_id: string;
  text: string;
}

export interface Saved {
  table: string;
  id: string;
  title: string;
  tile_id: string | null;
  tile_title: string | null;
}

export interface QuickResponse {
  saved: Saved[];
  undo_ids: string[];
  fallback: boolean;
}

export interface QuickDeps {
  db: Db;
  admin: Db;
  userId: string;
  provider: LlmProvider;
  now: () => Date;
  timeoutMs?: number;
}

const uuidRe = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function parseQuickInput(body: Row): QuickInput {
  const id = body.client_msg_id;
  if (typeof id !== "string" || !uuidRe.test(id)) throw new ApiError("invalid_input", "client_msg_id must be a UUID");
  if (typeof body.text !== "string" || body.text.trim() === "") throw new ApiError("invalid_input", "text is required");
  const text = body.text.trim();
  if (text.length > quickLimits.textMax) throw new ApiError("invalid_input", `text longer than ${quickLimits.textMax}`);
  return { client_msg_id: id.toLowerCase(), text };
}

class TimedOut extends Error {}

function withTimeout<T>(p: Promise<T>, ms: number): Promise<T> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  return Promise.race([
    p,
    new Promise<never>((_, reject) => {
      timer = setTimeout(() => reject(new TimedOut()), ms);
    }),
  ]).finally(() => clearTimeout(timer));
}

/** What a successful tool saved, for the "Dodano do: …" bar. */
function savedRows(name: string, args: Row, result: Row): Saved[] {
  const tile = { tile_id: (result.tile_id as string) ?? null, tile_title: (result.tile_title as string) ?? null };
  switch (name) {
    case "add_items":
      return (result.item_ids as string[]).map((id, i) => ({
        table: "items", id, title: String((args.items as Row[])[i]?.title ?? "").trim(), ...tile,
      }));
    case "create_routine":
      return [{ table: "routines", id: result.routine_id as string, title: String(args.title).trim(), ...tile }];
    case "create_event":
      return [{ table: "events", id: result.event_id as string, title: String(args.title).trim(), ...tile }];
    case "log_metric":
      return [{
        table: "metric_entries", id: result.metric_entry_id as string,
        title: `${String(args.label).trim()}: ${result.value}${result.unit ? ` ${result.unit}` : ""}`, ...tile,
      }];
    default:
      return []; // ticking off saves nothing new
  }
}

export async function runQuickAdd(input: QuickInput, deps: QuickDeps): Promise<QuickResponse> {
  const { db, userId } = deps;
  const prior = await db.select("messages", { eq: { client_msg_id: input.client_msg_id } });
  const answered = prior.find((m) => m.role === "assistant");
  if (answered) return (answered.meta as { response: QuickResponse }).response; // retry: same answer

  const [profile] = await db.select("profiles", { eq: { id: userId } });
  if (!profile) throw new ApiError("unauthorized", "no profile");
  if (!prior.length) {
    await db.insert("messages", [{
      user_id: userId, client_msg_id: input.client_msg_id, channel: "quick_add", role: "user", content: input.text,
    }]);
  }

  const today = userToday(profile, deps.now());
  const ctx: ToolCtx = { db, admin: deps.admin, userId, today, now: deps.now(), profile };
  const response: QuickResponse = { saved: [], undo_ids: [], fallback: false };
  let failed = false;

  // Without consent or over the hourly limit, no model call: straight to inbox.
  const canAsk = hasAiConsent(profile) && (await underHourlyLimit(db, deps.now()));
  if (canAsk) {
    try {
      const tiles = (await db.select("tiles", {}, { order: { column: "position", ascending: true } }))
        .filter((t) => t.state !== "archived");
      const context = [
        `dziś: ${today} · język: ${profile.locale ?? "pl"}`,
        `kalendarz: ${calendar(today)}`,
        "kafelki:",
        ...tiles.map((t) => tileLine(t, deps.now())),
      ].join("\n");
      const res = await withTimeout(
        deps.provider.chatWithTools({
          tier: tierFor({ fn: "quick_add" }),
          system: quickAddSystemPrompt,
          context,
          messages: [{ role: "user", parts: [{ type: "text", text: input.text }] }],
          tools: quickTools,
          maxTokens: 1024,
        }),
        deps.timeoutMs ?? quickLimits.timeoutMs,
      );
      await recordUsage({
        rpc: async (fn, args) => {
          try {
            await deps.admin.rpc(fn, args);
            return { error: null };
          } catch (e) {
            return { error: e };
          }
        },
      }, userId, "quick_add", res.model, res.usage);
      const calls = res.message.parts.filter((p) => p.type === "tool_call") as Extract<Part, { type: "tool_call" }>[];
      if (calls.length > quickLimits.tools) failed = true; // the rest would be lost: keep the text too
      for (const call of calls.slice(0, quickLimits.tools)) {
        if (!quickTools.some((t) => t.name === call.name)) {
          failed = true;
          continue;
        }
        const out = await runTool(call.name, call.args, ctx);
        if (!out.ok) {
          failed = true;
          continue;
        }
        response.saved.push(...savedRows(call.name, call.args as Row, out.result));
        response.undo_ids.push(...out.undoIds);
      }
      if (calls.length === 0) failed = true;
    } catch (e) {
      if (!(e instanceof TimedOut)) console.error(`quick_add model failed: ${(e as Error)?.name ?? typeof e}`);
      failed = true;
    }
  }

  if (!canAsk || failed) {
    // Text is never lost: the whole entry goes to inbox, sorted later (maintenance).
    const title = input.text.length > 80 ? input.text.slice(0, 79).trimEnd() + "…" : input.text;
    const [item] = await db.insert("items", [{
      user_id: userId, kind: "inbox", title, details: input.text.length > 80 ? input.text : null,
    }]);
    response.saved.push({ table: "items", id: item.id as string, title, tile_id: null, tile_title: null });
    response.undo_ids.push(item.id as string);
    response.fallback = response.saved.length === 1;
  }

  await db.insert("messages", [{
    user_id: userId,
    client_msg_id: input.client_msg_id,
    channel: "quick_add",
    role: "assistant",
    content: response.saved.map((s) => s.tile_title ? `${s.title} → ${s.tile_title}` : s.title).join(", "),
    meta: { response },
  }]);
  return response;
}

/** 60 quick entries an hour (12). */
async function underHourlyLimit(db: Db, now: Date): Promise<boolean> {
  const rows = await db.select("messages", {
    eq: { role: "user", channel: "quick_add" },
    gte: { created_at: new Date(now.getTime() - 3600_000).toISOString() },
  });
  // The entry just saved counts too.
  return rows.length <= quickLimits.perHour;
}
