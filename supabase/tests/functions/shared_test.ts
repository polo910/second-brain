import { assert, assertEquals, assertRejects, assertThrows } from "@std/assert";
import {
  ApiError,
  errorResponse,
  json,
  readJson,
} from "../../functions/_shared/errors.ts";
import {
  bearer,
  publishableKey,
  requireSecret,
  secretKey,
  userClient,
} from "../../functions/_shared/auth.ts";

const env = (vars: Record<string, string>) => ({ get: (k: string) => vars[k] });

Deno.test("error codes map to HTTP status and retry flag", async () => {
  const cases: [ApiError["code"], number, boolean][] = [
    ["rate_limited", 429, true],
    ["consent_required", 403, false],
    ["llm_unavailable", 503, true],
    ["invalid_input", 400, false],
    ["unauthorized", 401, false],
  ];
  for (const [code, status, retry] of cases) {
    const res = errorResponse(new ApiError(code));
    assertEquals(res.status, status);
    assertEquals(await res.json(), { error: { code, retryable: retry } });
  }
});

Deno.test("unexpected errors become llm_unavailable without details", async () => {
  const res = errorResponse(new Error("secret user text"));
  assertEquals(res.status, 503);
  const body = await res.json();
  assertEquals(body.error.code, "llm_unavailable");
  assert(!JSON.stringify(body).includes("secret user text"));
});

Deno.test("json sets content type and CORS", async () => {
  const res = json({ ok: true }, 201);
  assertEquals(res.status, 201);
  assertEquals(res.headers.get("Content-Type"), "application/json");
  assertEquals(res.headers.get("Access-Control-Allow-Origin"), "*");
  assertEquals(await res.json(), { ok: true });
});

Deno.test("readJson accepts objects only", async () => {
  const ok = new Request("http://x", { method: "POST", body: '{"a":1}' });
  assertEquals(await readJson(ok), { a: 1 });
  for (const body of ["[1]", "nope", "null"]) {
    await assertRejects(
      () => readJson(new Request("http://x", { method: "POST", body })),
      ApiError,
    );
  }
});

Deno.test("readJson refuses oversized bodies", async () => {
  const big = JSON.stringify({ text: "x".repeat(300_000) });
  await assertRejects(
    () => readJson(new Request("http://x", { method: "POST", body: big })),
    ApiError,
    "too large",
  );
  // A lying Content-Length is refused before reading.
  await assertRejects(
    () =>
      readJson(new Request("http://x", {
        method: "POST",
        body: "{}",
        headers: { "Content-Length": "10000000" },
      })),
    ApiError,
    "too large",
  );
  // Multi-byte text counts in bytes, not characters.
  const ok = JSON.stringify({ text: "ż".repeat(1000) });
  assertEquals(
    (await readJson(new Request("http://x", { method: "POST", body: ok })))
      .text,
    "ż".repeat(1000),
  );
});

Deno.test("bearer token is required", () => {
  const req = (h?: string) =>
    new Request("http://x", { headers: h ? { Authorization: h } : {} });
  assertEquals(bearer(req("Bearer abc.def")), "abc.def");
  assertThrows(() => bearer(req()), ApiError);
  assertThrows(() => bearer(req("Basic xyz")), ApiError);
});

Deno.test("userClient needs a token", () => {
  const e = env({ SUPABASE_URL: "http://localhost", SB_PUBLISHABLE_KEY: "sb_publishable_x" });
  assertThrows(() => userClient(new Request("http://x"), e), ApiError);
  const client = userClient(
    new Request("http://x", { headers: { Authorization: "Bearer t" } }),
    e,
  );
  assert(client);
});

Deno.test("keys: new names first, legacy as fallback", () => {
  assertEquals(publishableKey(env({ SB_PUBLISHABLE_KEY: "p", SUPABASE_ANON_KEY: "a" })), "p");
  assertEquals(publishableKey(env({ SUPABASE_ANON_KEY: "a" })), "a");
  assertEquals(secretKey(env({ SUPABASE_SERVICE_ROLE_KEY: "s" })), "s");
  assertThrows(() => secretKey(env({})));
});

Deno.test("scheduled functions accept only the secret key", () => {
  const e = env({ SB_SECRET_KEY: "sb_secret_abc" });
  const req = (key?: string) =>
    new Request("http://x", { headers: key ? { apikey: key } : {} });
  requireSecret(req("sb_secret_abc"), e);
  assertThrows(() => requireSecret(req("sb_secret_abd"), e), ApiError);
  assertThrows(() => requireSecret(req(), e), ApiError);
  assertThrows(() => requireSecret(req("sb_publishable_x"), e), ApiError);
});
