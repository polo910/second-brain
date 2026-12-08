// account (spec 8.5, 12): export all of the user's data as JSON (a signed
// link valid 15 minutes) and delete the account (Auth user → every table
// by cascade, files through the Storage API).

import type { Db, Row } from "../_shared/db.ts";
import { ApiError } from "../_shared/errors.ts";

/** Tables with the user's rows; all are covered by RLS (user client). */
export const exportTables = [
  "profiles", "tiles", "items", "routines", "routine_logs", "events", "metrics", "metric_entries",
  "pantry_items", "messages", "memory_facts", "reminders", "push_tokens", "ai_usage",
] as const;

export interface FileStore {
  put(bucket: string, path: string, body: string, contentType: string): Promise<void>;
  signedUrl(bucket: string, path: string, seconds: number): Promise<string>;
  /** Removes every file under `prefix/` in the bucket. */
  removePrefix(bucket: string, prefix: string): Promise<void>;
}

export interface AuthAdmin {
  deleteUser(userId: string): Promise<void>;
}

export interface AccountDeps {
  /** User client (RLS): reads only this user's rows. */
  db: Db;
  userId: string;
  files: FileStore;
  auth: AuthAdmin;
  now: () => Date;
}

export const exportBucket = "exports";
export const photoBucket = "photos";
export const linkSeconds = 15 * 60;

export async function exportData(deps: AccountDeps): Promise<{ url: string; expires_at: string }> {
  const data: Record<string, Row[]> = {};
  for (const t of exportTables) {
    const rows = await deps.db.select(t, {});
    // Push tokens identify a device, not the person: platform only.
    data[t] = t === "push_tokens" ? rows.map((r) => ({ platform: r.platform, updated_at: r.updated_at })) : rows;
  }
  const now = deps.now();
  const body = JSON.stringify({ exported_at: now.toISOString(), user_id: deps.userId, data }, null, 2);
  const path = `${deps.userId}/${crypto.randomUUID()}.json`;
  await deps.files.put(exportBucket, path, body, "application/json");
  return {
    url: await deps.files.signedUrl(exportBucket, path, linkSeconds),
    expires_at: new Date(now.getTime() + linkSeconds * 1000).toISOString(),
  };
}

export async function deleteAccount(deps: AccountDeps): Promise<void> {
  // Files first: Storage does not cascade from the database.
  await deps.files.removePrefix(photoBucket, deps.userId);
  await deps.files.removePrefix(exportBucket, deps.userId);
  await deps.auth.deleteUser(deps.userId);
}

export function parseAction(body: Row): "export" | "delete" {
  if (body.action === "export" || body.action === "delete") return body.action;
  throw new ApiError("invalid_input", "action must be export or delete");
}
