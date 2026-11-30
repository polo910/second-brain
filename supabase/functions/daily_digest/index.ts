// Edge Function `daily_digest` (spec 11, 8.2): called every minute by
// pg_cron + pg_net with the secret key (verify_jwt = false).

import { adminClient, requireSecret } from "../_shared/auth.ts";
import { supabaseDb } from "../_shared/db.ts";
import { corsHeaders, errorResponse, json } from "../_shared/errors.ts";
import { Fcm } from "../_shared/fcm.ts";
import { AnthropicProvider } from "../_shared/llm_provider.ts";
import { runDigest } from "./digest.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    requireSecret(req);
    return json(await runDigest({
      admin: supabaseDb(adminClient()),
      provider: AnthropicProvider.fromEnv(),
      fcm: Fcm.fromEnv(),
      now: () => new Date(),
    }));
  } catch (e) {
    return errorResponse(e);
  }
});
