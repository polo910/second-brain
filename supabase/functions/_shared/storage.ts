// Storage access for the backend (secret key): photos for the chat
// (spec 8.5, 10.5) and cleanup of old files in maintenance (12).
// Paths are `{user_id}/{file}`; tests use an in-memory fake.

import type { SupabaseClient } from "@supabase/supabase-js";

export const photoBucket = "photos";
export const exportBucket = "exports";

export interface StoredFile {
  path: string;
  createdAt: Date;
}

export interface Files {
  get(bucket: string, path: string): Promise<Uint8Array>;
  /** Every file in the bucket (one folder level: `{user_id}/{file}`). */
  list(bucket: string): Promise<StoredFile[]>;
  remove(bucket: string, paths: string[]): Promise<void>;
}

/** `{user_id}/{uuid}.jpg` (what the app uploads). */
export const photoPathRe = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\/[0-9a-f-]{36}\.jpg$/;

export function base64(bytes: Uint8Array): string {
  let s = "";
  for (let i = 0; i < bytes.length; i += 0x8000) {
    s += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  }
  return btoa(s);
}

export function supabaseFiles(admin: SupabaseClient): Files {
  const page = 100;
  return {
    async get(bucket, path) {
      const { data, error } = await admin.storage.from(bucket).download(path);
      if (error || !data) throw error ?? new Error("no file");
      return new Uint8Array(await data.arrayBuffer());
    },
    async list(bucket) {
      const out: StoredFile[] = [];
      for (let offset = 0;; offset += page) {
        const { data: folders, error } = await admin.storage.from(bucket).list("", { limit: page, offset });
        if (error) throw error;
        for (const folder of folders ?? []) {
          for (let o = 0;; o += page) {
            const { data: files, error: e2 } = await admin.storage.from(bucket).list(folder.name, { limit: page, offset: o });
            if (e2) throw e2;
            for (const f of files ?? []) {
              out.push({ path: `${folder.name}/${f.name}`, createdAt: new Date(f.created_at ?? 0) });
            }
            if ((files ?? []).length < page) break;
          }
        }
        if ((folders ?? []).length < page) return out;
      }
    },
    async remove(bucket, paths) {
      for (let i = 0; i < paths.length; i += page) {
        const { error } = await admin.storage.from(bucket).remove(paths.slice(i, i + page));
        if (error) throw error;
      }
    },
  };
}

/** In-memory store for tests. */
export class MemoryFiles implements Files {
  files = new Map<string, { bytes: Uint8Array; createdAt: Date }>();

  put(bucket: string, path: string, bytes: Uint8Array, createdAt = new Date()) {
    this.files.set(`${bucket}:${path}`, { bytes, createdAt });
  }

  get(bucket: string, path: string): Promise<Uint8Array> {
    const f = this.files.get(`${bucket}:${path}`);
    return f ? Promise.resolve(f.bytes) : Promise.reject(new Error("not found"));
  }

  list(bucket: string): Promise<StoredFile[]> {
    return Promise.resolve(
      [...this.files.entries()].filter(([k]) => k.startsWith(`${bucket}:`))
        .map(([k, f]) => ({ path: k.slice(bucket.length + 1), createdAt: f.createdAt })),
    );
  }

  remove(bucket: string, paths: string[]): Promise<void> {
    for (const p of paths) this.files.delete(`${bucket}:${p}`);
    return Promise.resolve();
  }
}
