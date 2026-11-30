// Edge Function `quick_add` (spec 8.2, 8.5): POST {client_msg_id, text}
// with the user's JWT → {saved[], undo_ids[], fallback}. Logic in quick_add.ts.

import { adminClient, userClient } from "../_shared/auth.ts";
import { supabaseDb } from "../_shared/db.ts";
import { ApiError, corsHeaders, errorResponse, json, readJson } from "../_shared/errors.ts";
import { AnthropicProvider } from "../_shared/llm_provider.ts";
import { parseQuickInput, runQuickAdd } from "./quick_add.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    if (req.method !== "POST") throw new ApiError("invalid_input", "POST only");
    const client = userClient(req);
    const { data, error } = await client.auth.getUser();
    if (error || !data.user) throw new ApiError("unauthorized", "invalid token");
    const input = parseQuickInput(await readJson(req));
    return json(await runQuickAdd(input, {
      db: supabaseDb(client),
      admin: supabaseDb(adminClient()),
      userId: data.user.id,
      provider: AnthropicProvider.fromEnv(),
      now: () => new Date(),
    }));
  } catch (e) {
    return errorResponse(e);
  }
});
