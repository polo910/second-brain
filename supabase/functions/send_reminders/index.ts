// Edge Function `send_reminders` (spec 11, 8.2): called every minute by
// pg_cron + pg_net with the secret key (verify_jwt = false).

import { adminClient, requireSecret } from "../_shared/auth.ts";
import { supabaseDb } from "../_shared/db.ts";
import { corsHeaders, errorResponse, json } from "../_shared/errors.ts";
import { Fcm } from "../_shared/fcm.ts";
import { runSendReminders } from "./send.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    requireSecret(req);
    return json(await runSendReminders({ admin: supabaseDb(adminClient()), fcm: Fcm.fromEnv() }));
  } catch (e) {
    return errorResponse(e);
  }
});
