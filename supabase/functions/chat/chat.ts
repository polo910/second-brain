// The chat function's logic (spec 8.3, 8.5, 10.2, 12), without HTTP:
// runChat() takes a parsed request and emits the SSE events. index.ts only
// wires it to Deno.serve; tests drive it with a scripted provider.

import { hasAiConsent } from "../_shared/consent.ts";
import { buildContext, userToday } from "../_shared/context.ts";
import type { Db, Row } from "../_shared/db.ts";
import { ApiError, type ErrorCode } from "../_shared/errors.ts";
import {
  type LlmProvider,
  LlmUnavailable,
  type Msg,
  type Part,
  recordUsage,
  type Tier,
  tierFor,
} from "../_shared/llm_provider.ts";
import { chatSystemPrompt, onboardingSystemPrompt, photoInstruction } from "../_shared/prompts.ts";
import { base64, type Files, photoBucket, photoPathRe } from "../_shared/storage.ts";
import {
  type CalendarEntry,
  confirmMeta,
  type PendingConfirm,
  resolveConfirm,
  runTool,
  type ToolCtx,
  tools,
} from "../_shared/tools.ts";
import { clip } from "../_shared/text.ts";

export const limits = {
  /** Model → tools turns per message (10.2). */
  turns: 6,
  /** Tool calls per message (10.2). */
  toolCalls: 12,
  /** Messages per user (12). */
  perMinute: 10,
  perDay: 150,
  photosPerDay: 10,
  textMax: 2000,
  /** Phone calendar entries in one request (spec 13, `calendar`). */
  calendarMax: 60,
  calendarTitleMax: 120,
  /** A request still running (platform wall clock); a retry must wait. */
  inProgressMs: 150_000,
};

export type ChatEvent =
  | { event: "delta"; data: { text: string } }
  | { event: "tool"; data: { name: string; status: "started" | "done" | "failed" } }
  | { event: "confirm"; data: { token: string; question: string } }
  | { event: "changes"; data: { tables: string[]; undo_ids: string[] } }
  | { event: "done"; data: { message_id: string } }
  | { event: "error"; data: { code: ErrorCode; retryable: boolean } };

/** One SSE frame: `event: <name>` + JSON data. */
export function sseFrame(e: ChatEvent): string {
  return `event: ${e.event}\ndata: ${JSON.stringify(e.data)}\n\n`;
}

export interface ChatInput {
  client_msg_id: string;
  text: string | null;
  mode: "chat" | "onboarding";
  tile_id: string | null;
  confirm: { token: string; accept: boolean } | null;
  /** Fridge photo in Storage (`photos`), `{user_id}/{uuid}.jpg` (8.5). */
  image_path: string | null;
  /** Events from the phone's calendar for the next days (spec 13), read only:
   *  only `get_day_overview` shows them to the model, nothing is stored. */
  calendar: CalendarEntry[] | null;
}

export interface ChatDeps {
  /** Client with the user's JWT (RLS). */
  db: Db;
  /** Secret-key client (reminders, ai_usage). */
  admin: Db;
  userId: string;
  provider: LlmProvider;
  now: () => Date;
  /** Storage with the secret key (photos). */
  files?: Files;
}

const uuidRe = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Checks the request body (8.5); throws `invalid_input`. */
export function parseChatInput(body: Row): ChatInput {
  const bad = (msg: string): never => {
    throw new ApiError("invalid_input", msg);
  };
  const id = body.client_msg_id;
  if (typeof id !== "string" || !uuidRe.test(id)) bad("client_msg_id must be a UUID");
  const imagePath = body.image_path ?? null;
  if (imagePath !== null && (typeof imagePath !== "string" || !photoPathRe.test(imagePath))) {
    bad("image_path must be {user_id}/{uuid}.jpg");
  }
  const mode = body.mode ?? "chat";
  if (mode !== "chat" && mode !== "onboarding") bad("mode must be chat or onboarding");
  const tileId = body.tile_id ?? null;
  if (tileId !== null && (typeof tileId !== "string" || !uuidRe.test(tileId))) bad("tile_id must be a UUID");
  let confirm: ChatInput["confirm"] = null;
  if (body.confirm != null) {
    const c = body.confirm as Row;
    if (typeof c !== "object" || typeof c.token !== "string" || typeof c.accept !== "boolean") {
      bad("confirm must be {token, accept}");
    }
    confirm = { token: c.token as string, accept: c.accept as boolean };
  }
  let text: string | null = null;
  if (!confirm) {
    const empty = typeof body.text !== "string" || body.text.trim() === "";
    if (empty && imagePath === null) bad("text is required");
    if (body.text != null && typeof body.text !== "string") bad("text must be a string");
    text = empty ? null : (body.text as string).trim();
    if (text && text.length > limits.textMax) bad(`text longer than ${limits.textMax}`);
  }
  return {
    calendar: confirm ? null : parseCalendar(body.calendar, bad),
    client_msg_id: (id as string).toLowerCase(),
    text,
    mode: mode as ChatInput["mode"],
    tile_id: tileId as string | null,
    confirm,
    image_path: confirm ? null : imagePath as string | null,
  };
}

const dayRe = /^\d{4}-\d{2}-\d{2}$/;
const timeRe = /^([01]\d|2[0-3]):[0-5]\d$/;

/** `calendar` of a chat request: `[{title, date, start?, end?}]`, local dates and times. */
function parseCalendar(raw: unknown, bad: (msg: string) => never): CalendarEntry[] | null {
  if (raw == null) return null;
  if (!Array.isArray(raw) || raw.length > limits.calendarMax) bad(`calendar must be a list of up to ${limits.calendarMax}`);
  return (raw as unknown[]).map((e) => {
    const r = e as Row;
    const ok = r != null && typeof r === "object" &&
      typeof r.title === "string" && r.title.trim() !== "" && r.title.length <= limits.calendarTitleMax &&
      typeof r.date === "string" && dayRe.test(r.date) &&
      (r.start == null || (typeof r.start === "string" && timeRe.test(r.start))) &&
      (r.end == null || (typeof r.end === "string" && timeRe.test(r.end)));
    if (!ok) bad("calendar entry must be {title, date, start?, end?}");
    return {
      title: (r.title as string).trim(),
      date: r.date as string,
      start: (r.start as string | null) ?? null,
      end: (r.end as string | null) ?? null,
    };
  });
}

/** One-line trace of a tool's effect, kept in meta and shown to the model in later turns (10.3). */
function trace(name: string, result: Row): string {
  const s = JSON.stringify(result);
  return `[${name}: ${clip(s, 200)}]`;
}

const readOnly = new Set(["search", "get_day_overview"]);

export async function runChat(input: ChatInput, deps: ChatDeps, emit: (e: ChatEvent) => void): Promise<void> {
  const { db, userId } = deps;
  let userMsgId: string | null = null;
  let changed = false;
  // State that must not be lost if the model fails halfway (10.2).
  const out = { text: "", traces: [] as string[], tables: new Set<string>(), undo: [] as string[] };
  let pending: PendingConfirm | null = null;
  const channel = input.mode;

  const say = (t: string) => {
    out.text += t;
    emit({ event: "delta", data: { text: t } });
  };

  /** profiles.onboarded_at is set after the first saved thing (10.6). */
  let needsOnboardedAt = false;

  const finish = async (): Promise<string> => {
    const now = deps.now();
    if (needsOnboardedAt && out.tables.size) {
      await db.update("profiles", { onboarded_at: now.toISOString() }, { eq: { id: userId } });
      out.tables.add("profiles");
      needsOnboardedAt = false;
    }
    const meta: Row = { changes: { tables: [...out.tables], undo_ids: out.undo } };
    if (out.traces.length) meta.traces = out.traces;
    if (pending) meta.confirm = confirmMeta(pending, now);
    const [msg] = await db.insert("messages", [{
      user_id: userId,
      client_msg_id: input.client_msg_id,
      channel,
      role: "assistant",
      content: out.text.trim() || "Gotowe.",
      meta,
    }]);
    if (out.tables.size) emit({ event: "changes", data: { tables: [...out.tables], undo_ids: out.undo } });
    return msg.id as string;
  };

  try {
    const [profile] = await db.select("profiles", { eq: { id: userId } });
    if (!profile) throw new ApiError("unauthorized", "no profile");
    needsOnboardedAt = profile.onboarded_at == null;

    // Idempotency (8.5): a retried request gets the saved answer, tools do not run again.
    const prior = await db.select("messages", { eq: { client_msg_id: input.client_msg_id } });
    const answered = prior.find((m) => m.role === "assistant");
    if (answered) return replay(answered, emit);
    const asked = prior.find((m) => m.role === "user");
    if (asked) {
      const age = deps.now().getTime() - Date.parse(asked.created_at as string);
      if (age < limits.inProgressMs) throw new ApiError("rate_limited", "same message still in progress");
      userMsgId = asked.id as string; // an earlier attempt died; run it again
    }

    const toolCtx: ToolCtx = {
      db, admin: deps.admin, userId, now: deps.now(), profile,
      today: "", // set below from the context
    };

    if (input.confirm) {
      // A button tap: no model call, no consent or rate limit needed.
      const question = await questionOf(db, input.confirm.token);
      const label = input.confirm.accept ? "Tak" : "Nie";
      if (!userMsgId) userMsgId = await saveUser(db, userId, input, `[przycisk: ${label}${question ? ` — ${question}` : ""}]`);
      const today = userToday(profile, deps.now());
      const res = await resolveConfirm(input.confirm.token, input.confirm.accept, { ...toolCtx, today });
      if (res.ok) {
        res.tables.forEach((t) => out.tables.add(t));
        out.undo.push(...res.undoIds);
        say(res.result.kept ? "Dobrze, zostawiam." : "Gotowe.");
      } else {
        say(res.error);
      }
      emit({ event: "done", data: { message_id: await finish() } });
      return;
    }

    if (!hasAiConsent(profile)) throw new ApiError("consent_required");
    await checkRateLimits(db, deps.now(), input.image_path != null);
    // Context first, so the history does not contain the new message yet.
    const { context, history, today } = await buildContext(db, profile, deps.now());
    toolCtx.today = today;
    if (input.calendar) toolCtx.calendar = input.calendar;
    const photo = input.image_path;
    let photoPart: Part | null = null;
    if (photo) {
      // Only the user's own folder; the file is read with the secret key.
      if (!photo.startsWith(`${userId}/`) || !deps.files) throw new ApiError("invalid_input", "image_path");
      let bytes: Uint8Array;
      try {
        bytes = await deps.files.get(photoBucket, photo);
      } catch {
        throw new ApiError("invalid_input", "photo not found");
      }
      photoPart = { type: "image", mediaType: "image/jpeg", base64: base64(bytes) };
      toolCtx.photo = true;
    }
    if (!userMsgId) userMsgId = await saveUser(db, userId, input, input.text ?? "[zdjęcie]");
    const tileNote = input.tile_id ? `\n\nUżytkownik pisze z widoku kafelka ${input.tile_id}.` : "";
    const userParts: Part[] = photoPart
      ? [photoPart, { type: "text", text: `${input.text ? input.text + "\n\n" : ""}${photoInstruction}` }]
      : [{ type: "text", text: input.text! }];
    const messages: Msg[] = [...withoutTrailingUser(history), { role: "user", parts: userParts }];
    let tier: Tier = tierFor({ fn: "chat", mode: input.mode, hasImage: photoPart !== null });
    const system = input.mode === "onboarding" ? onboardingSystemPrompt : chatSystemPrompt;
    let calls = 0;
    const sink = {
      rpc: async (fn: string, args: Record<string, unknown>) => {
        try {
          await deps.admin.rpc(fn, args);
          return { error: null };
        } catch (e) {
          return { error: e };
        }
      },
    };

    for (let turn = 0;; turn++) {
      const lastTurn = turn >= limits.turns || calls >= limits.toolCalls;
      const res = await deps.provider.chatWithTools(
        { tier, system, context: context + tileNote, messages, tools, maxTokens: 4096 },
        (e) => {
          if (e.type === "text") say(e.delta);
        },
      );
      await recordUsage(sink, userId, photoPart ? "photo" : "chat", res.model, res.usage);
      messages.push(res.message);
      const toolCalls = res.message.parts.filter((p) => p.type === "tool_call") as Extract<Part, { type: "tool_call" }>[];
      if (res.stopReason === "refusal" && !out.text.trim()) say("Z tym nie mogę pomóc.");
      if (res.stopReason !== "tool_use" || toolCalls.length === 0) break;
      if (lastTurn) {
        // Limits used up and the model still wants tools: say it plainly (10.2).
        say(`${out.text ? "\n\n" : ""}Nie zdążyłem zrobić wszystkiego naraz (${toolCalls.map((c) => c.name).join(", ")}). Napisz proszę, czego jeszcze brakuje.`);
        break;
      }

      const results: Part[] = [];
      for (const call of toolCalls) {
        if (calls >= limits.toolCalls) {
          results.push({
            type: "tool_result",
            id: call.id,
            content: JSON.stringify({ error: `Nie wykonano: limit ${limits.toolCalls} wywołań na wiadomość. Powiedz użytkownikowi wprost, czego nie zapisano.` }),
            isError: true,
          });
          continue;
        }
        calls++;
        emit({ event: "tool", data: { name: call.name, status: "started" } });
        let res = await runTool(call.name, call.args, toolCtx);
        if (res.ok && res.confirm) {
          if (pending) {
            res = { ok: false, error: "Najpierw użytkownik musi odpowiedzieć na poprzednie pytanie z przyciskami." };
          } else {
            pending = res.confirm;
            emit({ event: "confirm", data: { token: pending.token, question: pending.question } });
          }
        }
        if (res.ok) {
          changed = changed || res.tables.length > 0;
          res.tables.forEach((t) => out.tables.add(t));
          out.undo.push(...res.undoIds);
          if (!readOnly.has(call.name) && !res.confirm) out.traces.push(trace(call.name, res.result));
          if (call.name === "get_day_overview") tier = tierFor({ fn: "chat", mode: input.mode, afterDayOverview: true });
        }
        emit({ event: "tool", data: { name: call.name, status: res.ok ? "done" : "failed" } });
        results.push({
          type: "tool_result",
          id: call.id,
          content: JSON.stringify(res.ok ? res.result : { error: res.error }),
          ...(res.ok ? {} : { isError: true }),
        });
      }
      if (turn + 1 >= limits.turns || calls >= limits.toolCalls) {
        results.push({
          type: "text",
          text: "Limit narzędzi na tę wiadomość jest wyczerpany. Nie wywołuj już narzędzi: odpowiedz użytkownikowi i powiedz wprost, czego nie zrobiono.",
        });
      }
      messages.push({ role: "user", parts: results });
    }

    emit({ event: "done", data: { message_id: await finish() } });
  } catch (e) {
    const err = e instanceof ApiError ? e : new ApiError("llm_unavailable");
    if (!(e instanceof ApiError) && !(e instanceof LlmUnavailable)) {
      console.error(`chat failed: ${(e as Error)?.name ?? typeof e}`);
    }
    try {
      if (changed) {
        // Some tools already ran: keep the answer so a retry replays it instead of repeating them.
        say(`${out.text ? "\n\n" : ""}Przerwałem w połowie — część rzeczy już zapisałem.`);
        await finish();
      } else if (userMsgId) {
        // Nothing happened: forget the message so the app can simply retry.
        await db.delete("messages", { eq: { id: userMsgId } });
      }
    } catch {
      console.error("chat cleanup failed");
    }
    emit({ event: "error", data: { code: err.code, retryable: err.retryable } });
  }
}

/**
 * The answer as an SSE byte stream. When the phone loses its connection the
 * stream is closed under us and writing to it throws; the run must still
 * finish and save its answer, otherwise a retry with the same id would run
 * the tools again (8.5).
 */
export function eventStream(run: (emit: (e: ChatEvent) => void) => Promise<void>): ReadableStream<Uint8Array> {
  const encoder = new TextEncoder();
  let open = true;
  return new ReadableStream<Uint8Array>({
    async start(controller) {
      await run((e) => {
        if (!open) return;
        try {
          controller.enqueue(encoder.encode(sseFrame(e)));
        } catch {
          open = false;
        }
      });
      if (!open) return;
      try {
        controller.close();
      } catch {
        // Closed by the other side meanwhile.
      }
    },
    cancel() {
      open = false;
    },
  });
}

function replay(msg: Row, emit: (e: ChatEvent) => void): void {
  const meta = (msg.meta ?? {}) as Row;
  emit({ event: "delta", data: { text: msg.content as string } });
  const c = meta.confirm as (PendingConfirm & { used_at?: string }) | undefined;
  if (c && !c.used_at) emit({ event: "confirm", data: { token: c.token, question: c.question } });
  const ch = meta.changes as { tables: string[]; undo_ids: string[] } | undefined;
  if (ch?.tables?.length) emit({ event: "changes", data: ch });
  emit({ event: "done", data: { message_id: msg.id as string } });
}

/** A user turn without an answer (e.g. a failed request) would make two user turns in a row. */
function withoutTrailingUser(history: Msg[]): Msg[] {
  return history.length && history[history.length - 1].role === "user" ? history.slice(0, -1) : history;
}

async function saveUser(db: Db, userId: string, input: ChatInput, content: string): Promise<string> {
  const [m] = await db.insert("messages", [{
    user_id: userId,
    client_msg_id: input.client_msg_id,
    channel: input.mode,
    role: "user",
    content,
    ...(input.image_path ? { meta: { image_path: input.image_path } } : {}),
  }]);
  return m.id as string;
}

async function questionOf(db: Db, token: string): Promise<string | null> {
  if (!uuidRe.test(token)) return null;
  const [m] = await db.select("messages", { eq: { "meta->confirm->>token": token.toLowerCase() } });
  return ((m?.meta as Row | undefined)?.confirm as Row | undefined)?.question as string ?? null;
}

/** 10 messages a minute and 150 a day per user (12). */
async function checkRateLimits(db: Db, now: Date, photo = false): Promise<void> {
  const since = (ms: number) => new Date(now.getTime() - ms).toISOString();
  const day = await db.select("messages", {
    eq: { role: "user" },
    in: { column: "channel", values: ["chat", "onboarding"] },
    gte: { created_at: since(24 * 3600_000) },
  });
  const minute = day.filter((m) => Date.parse(m.created_at as string) >= now.getTime() - 60_000);
  if (minute.length >= limits.perMinute || day.length >= limits.perDay) {
    throw new ApiError("rate_limited", "message limit");
  }
  const photos = day.filter((m) => (m.meta as Row | null)?.image_path != null).length;
  if (photo && photos >= limits.photosPerDay) throw new ApiError("rate_limited", "photo limit");
}
