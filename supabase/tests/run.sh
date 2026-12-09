#!/usr/bin/env bash
# Runs database tests on a throwaway local Postgres (no Docker needed):
# fresh cluster → Supabase shim → all migrations → every tests/*_test.sql,
# then the Edge Function tests (tests/functions/*_test.ts) with Deno.
# Usage: supabase/tests/run.sh
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
pgbin="${PGBIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)}"
[ -x "$pgbin/initdb" ] || pgbin="$(dirname "$(command -v initdb)")"

work="$(mktemp -d)"
port="${PGPORT_TEST:-54329}"

# Postgres refuses to run as root; use the postgres system user then.
as_pg() {
  if [ "$(id -u)" = 0 ]; then runuser -u postgres -- "$@"; else "$@"; fi
}
if [ "$(id -u)" = 0 ]; then chown postgres "$work"; fi

cleanup() {
  as_pg "$pgbin/pg_ctl" -D "$work/data" -m immediate stop >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

as_pg "$pgbin/initdb" -D "$work/data" -U postgres -A trust >/dev/null
as_pg "$pgbin/pg_ctl" -D "$work/data" -o "-p $port -k $work -c listen_addresses=localhost -c wal_level=logical" \
  -l "$work/log" -w start >/dev/null

psql_run() {
  as_pg psql -X -q -v ON_ERROR_STOP=1 -h "$work" -p "$port" -U postgres -d postgres "$@"
}

psql_run -f "$here/setup/supabase_shim.sql"
for m in "$root"/migrations/*.sql; do
  psql_run -f "$m"
done

failed=0
for t in "$here"/*_test.sql; do
  name="$(basename "$t")"
  if psql_run -f "$t" >"$work/out" 2>&1; then
    echo "ok   $name"
  else
    echo "FAIL $name"
    cat "$work/out"
    failed=1
  fi
done
# Edge Function tests (Deno via npx, nothing installed globally).
deno_cmd=(npx -y deno@2.9.6)
if command -v deno >/dev/null 2>&1; then deno_cmd=(deno); fi
# Lint and type-check the functions and their tests (nothing else does).
if (cd "$root/functions" && "${deno_cmd[@]}" lint --quiet --config deno.json . "$here/functions/" \
      && "${deno_cmd[@]}" check --quiet --config deno.json ./*/index.ts) >"$work/lint" 2>&1; then
  echo "ok   lint and type check"
else
  echo "FAIL lint and type check"
  grep -v 'npm notice' "$work/lint"
  failed=1
fi
if (cd "$root/functions" && PG_TEST_URL="postgres://postgres@localhost:$port/postgres" "${deno_cmd[@]}" test --shuffle --quiet --config deno.json \
      --allow-env --allow-net=localhost --allow-read="$root/.." "$here/functions/") >"$work/deno" 2>&1; then
  echo "ok   functions ($(grep -Eo '[0-9]+ passed' "$work/deno" | tail -1))"
else
  echo "FAIL functions"
  grep -v 'npm notice' "$work/deno"
  failed=1
fi

exit $failed
