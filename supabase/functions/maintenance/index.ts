// Edge Function `maintenance` (spec 8.2): once a day by pg_cron + pg_net
// with the secret key (verify_jwt = false).

import { adminClient, requireSecret } from "../_shared/auth.ts";
import { supabaseDb } from "../_shared/db.ts";
import { corsHeaders, errorResponse, json } from "../_shared/errors.ts";
import { type LlmProvider, providerFromEnv } from "../_shared/llm_provider.ts";
import { supabaseFiles } from "../_shared/storage.ts";
import { runMaintenance } from "./maintenance.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    requireSecret(req);
    const admin = adminClient();
    let provider: LlmProvider | undefined;
    try {
      provider = providerFromEnv();
    } catch {
      provider = undefined; // no model configured: inbox stays as it is
    }
    return json(
      await runMaintenance({ admin: supabaseDb(admin), files: supabaseFiles(admin), provider, now: () => new Date() }),
    );
  } catch (e) {
    return errorResponse(e);
  }
});
