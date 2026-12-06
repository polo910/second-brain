// Edge Function `chat` (spec 8.2, 8.5): POST JSON with the user's JWT,
// answers with a Server-Sent Events stream. Logic is in chat.ts.

import { adminClient, userClient } from "../_shared/auth.ts";
import { supabaseDb } from "../_shared/db.ts";
import { ApiError, corsHeaders, errorResponse, readJson } from "../_shared/errors.ts";
import { AnthropicProvider } from "../_shared/llm_provider.ts";
import { supabaseFiles } from "../_shared/storage.ts";
import { parseChatInput, runChat, sseFrame } from "./chat.ts";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    if (req.method !== "POST") throw new ApiError("invalid_input", "POST only");
    const client = userClient(req);
    const { data, error } = await client.auth.getUser();
    if (error || !data.user) throw new ApiError("unauthorized", "invalid token");
    const input = parseChatInput(await readJson(req));

    const encoder = new TextEncoder();
    const stream = new ReadableStream<Uint8Array>({
      async start(controller) {
        await runChat(input, {
          db: supabaseDb(client),
          admin: supabaseDb(adminClient()),
          files: supabaseFiles(adminClient()),
          userId: data.user.id,
          provider: AnthropicProvider.fromEnv(),
          now: () => new Date(),
        }, (e) => controller.enqueue(encoder.encode(sseFrame(e))));
        controller.close();
      },
    });
    return new Response(stream, {
      headers: { ...corsHeaders, "Content-Type": "text/event-stream", "Cache-Control": "no-cache" },
    });
  } catch (e) {
    return errorResponse(e);
  }
});
