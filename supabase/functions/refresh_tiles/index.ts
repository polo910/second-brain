// Edge Function `refresh_tiles` (spec 10.4, 8.2): called every minute by
// pg_cron + pg_net with the secret key (verify_jwt = false). Processes up to
// 20 users per call. Logic in refresh.ts.

import { adminClient, requireSecret } from "../_shared/auth.ts";
import { supabaseDb } from "../_shared/db.ts";
import { corsHeaders, errorResponse, json } from "../_shared/errors.ts";
import { AnthropicProvider } from "../_shared/llm_provider.ts";
import { runRefresh } from "./refresh.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    requireSecret(req);
    return json(await runRefresh({
      admin: supabaseDb(adminClient()),
      provider: AnthropicProvider.fromEnv(),
      now: () => new Date(),
    }));
  } catch (e) {
    return errorResponse(e);
  }
});
