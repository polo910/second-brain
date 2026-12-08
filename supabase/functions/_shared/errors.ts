// Error codes of the function API (spec 8.5) and JSON responses.

export type ErrorCode =
  | "rate_limited"
  | "consent_required"
  | "llm_unavailable"
  | "invalid_input"
  | "unauthorized";

const statusOf: Record<ErrorCode, number> = {
  rate_limited: 429,
  consent_required: 403,
  llm_unavailable: 503,
  invalid_input: 400,
  unauthorized: 401,
};

/** Codes the app may retry automatically. */
const retryable = new Set<ErrorCode>(["rate_limited", "llm_unavailable"]);

export class ApiError extends Error {
  constructor(readonly code: ErrorCode, message: string = code) {
    super(message);
  }
  get status(): number {
    return statusOf[this.code];
  }
  get retryable(): boolean {
    return retryable.has(this.code);
  }
}

export const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

/** `{error: {code, retryable}}`. Logs carry only the code (spec 12). */
export function errorResponse(e: unknown): Response {
  const err = e instanceof ApiError ? e : new ApiError("llm_unavailable");
  if (!(e instanceof ApiError)) {
    console.error("unexpected error", (e as Error)?.name ?? typeof e);
  }
  return json(
    { error: { code: err.code, retryable: err.retryable } },
    err.status,
  );
}

/** Reads a JSON object body or fails with `invalid_input`. */
/** Largest accepted request body; real requests are a few KB (text,
 *  calendar, photo path — photos go to Storage, not in the body). */
export const maxBodyBytes = 256 * 1024;

export async function readJson(req: Request): Promise<Record<string, unknown>> {
  const declared = Number(req.headers.get("Content-Length") ?? "0");
  if (declared > maxBodyBytes) throw new ApiError("invalid_input", "body too large");
  let raw: Uint8Array;
  try {
    raw = await readCapped(req, maxBodyBytes);
  } catch (e) {
    if (e instanceof ApiError) throw e;
    throw new ApiError("invalid_input", "body must be a JSON object");
  }
  try {
    const body = JSON.parse(new TextDecoder().decode(raw));
    if (body && typeof body === "object" && !Array.isArray(body)) return body;
  } catch {
    // fall through
  }
  throw new ApiError("invalid_input", "body must be a JSON object");
}

/** Reads the body, stopping as soon as it passes [max] bytes. */
async function readCapped(req: Request, max: number): Promise<Uint8Array> {
  if (!req.body) return new Uint8Array();
  const reader = req.body.getReader();
  const parts: Uint8Array[] = [];
  let size = 0;
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.length;
    if (size > max) {
      await reader.cancel();
      throw new ApiError("invalid_input", "body too large");
    }
    parts.push(value);
  }
  const out = new Uint8Array(size);
  let at = 0;
  for (const p of parts) {
    out.set(p, at);
    at += p.length;
  }
  return out;
}
