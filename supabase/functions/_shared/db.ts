// The few database operations tools need, behind a small interface.
// Production uses the Supabase client made from the user's JWT (RLS applies
// to the model too, spec 8.2); tests use plain Postgres with the same role.
// Rows come back as JSON (dates and times as strings), like PostgREST.

import type { SupabaseClient } from "@supabase/supabase-js";

export type Row = Record<string, unknown>;

export interface Filter {
  eq?: Row;
  in?: { column: string; values: unknown[] };
  isNull?: string[];
  /** column >= value */
  gte?: Row;
  /** column <= value */
  lte?: Row;
}

export interface SelectOptions {
  order?: { column: string; ascending: boolean };
  limit?: number;
}

export interface Db {
  select(table: string, filter: Filter, options?: SelectOptions): Promise<Row[]>;
  insert(table: string, rows: Row[]): Promise<Row[]>;
  update(table: string, patch: Row, filter: Filter): Promise<Row[]>;
  /** Hard delete; only for rows without `deleted_at` (memory_facts). */
  delete(table: string, filter: Filter): Promise<Row[]>;
  rpc(fn: string, args: Row): Promise<unknown>;
}

export class DbError extends Error {}

// deno-lint-ignore no-explicit-any
function applyFilter(q: any, f: Filter): any {
  for (const [k, v] of Object.entries(f.eq ?? {})) q = q.eq(k, v);
  if (f.in) q = q.in(f.in.column, f.in.values);
  for (const c of f.isNull ?? []) q = q.is(c, null);
  for (const [k, v] of Object.entries(f.gte ?? {})) q = q.gte(k, v);
  for (const [k, v] of Object.entries(f.lte ?? {})) q = q.lte(k, v);
  return q;
}

function check<T>(res: { data: T | null; error: { message: string } | null }): T {
  if (res.error) throw new DbError(res.error.message);
  return res.data as T;
}

export function supabaseDb(client: SupabaseClient): Db {
  return {
    async select(table, filter, options = {}) {
      let q = applyFilter(client.from(table).select("*"), filter);
      if (options.order) q = q.order(options.order.column, { ascending: options.order.ascending });
      if (options.limit) q = q.limit(options.limit);
      return check(await q) ?? [];
    },
    async insert(table, rows) {
      return check(await client.from(table).insert(rows).select("*")) ?? [];
    },
    async update(table, patch, filter) {
      return check(await applyFilter(client.from(table).update(patch), filter).select("*")) ?? [];
    },
    async delete(table, filter) {
      return check(await applyFilter(client.from(table).delete(), filter).select("*")) ?? [];
    },
    async rpc(fn, args) {
      return check(await client.rpc(fn, args));
    },
  };
}

/** The secret-key Db narrowed to one user, for scheduled functions that run
 *  user tools without a JWT (maintenance sorting `inbox`, 8.2 pkt 7): every
 *  query gets `user_id` (`id` for profiles), inserts are stamped with it, and
 *  `match_tile` becomes `match_tile_for(p_user, …)`. Other RPCs are refused. */
export function userScopedDb(admin: Db, userId: string): Db {
  const scope = (table: string, f: Filter): Filter => ({
    ...f,
    eq: { ...f.eq, [table === "profiles" ? "id" : "user_id"]: userId },
  });
  return {
    select: (table, filter, options) => admin.select(table, scope(table, filter), options),
    insert: (table, rows) => admin.insert(table, rows.map((r) => ({ ...r, user_id: userId }))),
    update: (table, patch, filter) => {
      const { user_id: _ignored, ...rest } = patch;
      return admin.update(table, rest, scope(table, filter));
    },
    delete: (table, filter) => admin.delete(table, scope(table, filter)),
    rpc(fn, args) {
      if (fn === "match_tile") return admin.rpc("match_tile_for", { p_user: userId, ...args });
      if (fn === "record_ai_usage") return admin.rpc(fn, { ...args, p_user_id: userId });
      throw new DbError(`rpc ${fn} not allowed for a user-scoped admin client`);
    },
  };
}
