// Edge Function `account` (spec 8.5, 12): POST {action: export | delete}
// with the user's JWT. export → {url, expires_at}; delete → 204.

import type { SupabaseClient } from "@supabase/supabase-js";
import { adminClient, userClient } from "../_shared/auth.ts";
import { supabaseDb } from "../_shared/db.ts";
import { ApiError, corsHeaders, errorResponse, json, readJson } from "../_shared/errors.ts";
import { type AuthAdmin, deleteAccount, exportData, type FileStore, parseAction } from "./account.ts";

function storage(admin: SupabaseClient): FileStore {
  return {
    async put(bucket, path, body, contentType) {
      const { error } = await admin.storage.from(bucket).upload(path, new Blob([body], { type: contentType }), {
        contentType,
        upsert: false,
      });
      if (error) throw error;
    },
    async signedUrl(bucket, path, seconds) {
      const { data, error } = await admin.storage.from(bucket).createSignedUrl(path, seconds);
      if (error || !data) throw error ?? new Error("no signed url");
      return data.signedUrl;
    },
    async removePrefix(bucket, prefix) {
      // list() returns up to 100 entries per call.
      for (;;) {
        const { data, error } = await admin.storage.from(bucket).list(prefix, { limit: 100 });
        if (error || !data?.length) return;
        const { error: rmError } = await admin.storage.from(bucket).remove(data.map((f) => `${prefix}/${f.name}`));
        if (rmError) throw rmError;
        if (data.length < 100) return;
      }
    },
  };
}

function authAdmin(admin: SupabaseClient): AuthAdmin {
  return {
    async deleteUser(userId) {
      const { error } = await admin.auth.admin.deleteUser(userId);
      if (error) throw error;
    },
  };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    if (req.method !== "POST") throw new ApiError("invalid_input", "POST only");
    const client = userClient(req);
    const { data, error } = await client.auth.getUser();
    if (error || !data.user) throw new ApiError("unauthorized", "invalid token");
    const action = parseAction(await readJson(req));
    const admin = adminClient();
    const deps = {
      db: supabaseDb(client),
      userId: data.user.id,
      files: storage(admin),
      auth: authAdmin(admin),
      now: () => new Date(),
    };
    if (action === "export") return json(await exportData(deps));
    await deleteAccount(deps);
    return new Response(null, { status: 204, headers: corsHeaders });
  } catch (e) {
    return errorResponse(e);
  }
});
