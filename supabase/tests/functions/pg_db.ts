// Db on plain Postgres for tests: every call runs in its own transaction as
// role `authenticated` with the user's JWT claims, so RLS applies exactly as
// with the Supabase client. Needs PG_TEST_URL (set by supabase/tests/run.sh).

import postgres from "postgres";
import type { Db, Filter, Row } from "../../functions/_shared/db.ts";

export const pgUrl = Deno.env.get("PG_TEST_URL");

export type Sql = ReturnType<typeof postgres>;

export function connect(): Sql {
  return postgres(pgUrl!, { max: 1, onnotice: () => {} });
}

const ident = (s: string) => {
  if (!/^[a-z_][a-z0-9_]*$/.test(s)) throw new Error(`bad identifier ${s}`);
  return `"${s}"`;
};

// postgres.js serializes objects for json columns itself.
const param = (v: unknown) => v;

function where(f: Filter, params: unknown[]): string {
  const parts: string[] = [];
  for (const [k, v] of Object.entries(f.eq ?? {})) {
    params.push(param(v));
    parts.push(`${ident(k)} = $${params.length}`);
  }
  if (f.in) {
    if (f.in.values.length === 0) parts.push("false");
    else {
      const ph = f.in.values.map((v) => (params.push(param(v)), `$${params.length}`));
      parts.push(`${ident(f.in.column)}::text in (${ph.join(", ")})`);
    }
  }
  for (const c of f.isNull ?? []) parts.push(`${ident(c)} is null`);
  return parts.length ? ` where ${parts.join(" and ")}` : "";
}

export function pgDb(sql: Sql, userId: string): Db {
  async function run(text: string, params: unknown[]): Promise<Row[]> {
    return await sql.begin(async (tx) => {
      const claims = JSON.stringify({ sub: userId, role: "authenticated" });
      await tx`select set_config('request.jwt.claims', ${claims}, true)`;
      await tx`set local role authenticated`;
      // deno-lint-ignore no-explicit-any
      const rows = await tx.unsafe(text, params as any[]);
      return rows.map((r) => r.j as Row);
    });
  }
  return {
    select(table, filter, options = {}) {
      const params: unknown[] = [];
      let q = `select * from public.${ident(table)}${where(filter, params)}`;
      if (options.order) {
        q += ` order by ${ident(options.order.column)} ${options.order.ascending ? "asc" : "desc"}`;
      }
      if (options.limit) q += ` limit ${Math.trunc(options.limit)}`;
      return run(`with r as (${q}) select to_jsonb(r) as j from r`, params);
    },
    insert(table, rows) {
      if (rows.length === 0) return Promise.resolve([]);
      const cols = [...new Set(rows.flatMap((r) => Object.keys(r)))];
      const params: unknown[] = [];
      const values = rows.map((r) =>
        `(${cols.map((c) => (c in r ? (params.push(param(r[c])), `$${params.length}`) : "default")).join(", ")})`
      );
      const q = `insert into public.${ident(table)} (${cols.map(ident).join(", ")}) values ${values.join(", ")} returning *`;
      return run(`with r as (${q}) select to_jsonb(r) as j from r`, params);
    },
    update(table, patch, filter) {
      const params: unknown[] = [];
      const set = Object.entries(patch).map(([k, v]) => (params.push(param(v)), `${ident(k)} = $${params.length}`));
      const q = `update public.${ident(table)} set ${set.join(", ")}${where(filter, params)} returning *`;
      return run(`with r as (${q}) select to_jsonb(r) as j from r`, params);
    },
    async rpc(fn, args) {
      const params: unknown[] = [];
      const named = Object.entries(args).map(([k, v]) => (params.push(param(v)), `${ident(k)} => $${params.length}`));
      const rows = await run(`select to_jsonb(public.${ident(fn)}(${named.join(", ")})) as j`, params);
      return rows[0];
    },
  };
}

/** Creates a user (the trigger adds profile and two tiles) and returns its id. */
export async function newUser(sql: Sql): Promise<string> {
  const id = crypto.randomUUID();
  await sql`insert into auth.users (id) values (${id})`;
  return id;
}
