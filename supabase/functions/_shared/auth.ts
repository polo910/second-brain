// Supabase clients for Edge Functions (spec 8.2, 12).
//
// Functions called by the app (chat, quick_add, account) use a client made
// from the user's JWT, so RLS applies to every tool. Scheduled functions
// accept only the secret key and must filter by user_id explicitly.

import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import { ApiError } from "./errors.ts";

export type Env = { get(name: string): string | undefined };

/** Publishable key: new name first, legacy anon key as fallback. */
export function publishableKey(env: Env = Deno.env): string {
  const key = env.get("SB_PUBLISHABLE_KEY") ?? env.get("SUPABASE_ANON_KEY");
  if (!key) throw new Error("missing publishable key");
  return key;
}

/** Secret key: new name first, legacy service role key as fallback. */
export function secretKey(env: Env = Deno.env): string {
  const key = env.get("SB_SECRET_KEY") ?? env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!key) throw new Error("missing secret key");
  return key;
}

function url(env: Env): string {
  const u = env.get("SUPABASE_URL");
  if (!u) throw new Error("missing SUPABASE_URL");
  return u;
}

/** Bearer token from the request or `unauthorized`. */
export function bearer(req: Request): string {
  const header = req.headers.get("Authorization") ?? "";
  const match = /^Bearer\s+(.+)$/i.exec(header);
  if (!match) throw new ApiError("unauthorized", "missing bearer token");
  return match[1];
}

/** Client acting as the calling user (RLS applies). */
export function userClient(req: Request, env: Env = Deno.env): SupabaseClient {
  const token = bearer(req);
  return createClient(url(env), publishableKey(env), {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

/** For scheduled functions: the request must carry the secret key. */
export function requireSecret(req: Request, env: Env = Deno.env): void {
  const given = req.headers.get("apikey") ?? "";
  if (!timingSafeEqual(given, secretKey(env))) {
    throw new ApiError("unauthorized", "secret key required");
  }
}

/** Client that bypasses RLS; every query must filter by user_id. */
export function adminClient(env: Env = Deno.env): SupabaseClient {
  return createClient(url(env), secretKey(env), {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}
