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
export async function readJson(req: Request): Promise<Record<string, unknown>> {
  try {
    const body = await req.json();
    if (body && typeof body === "object" && !Array.isArray(body)) return body;
  } catch {
    // fall through
  }
  throw new ApiError("invalid_input", "body must be a JSON object");
}
