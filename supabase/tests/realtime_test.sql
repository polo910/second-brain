-- Realtime publication covers exactly the tables the app syncs (8.6).
begin;

do $$
declare
  expected text[] := array['events','items','metric_entries','metrics',
    'pantry_items','profiles','routine_logs','routines','tiles'];
  actual text[];
begin
  select array_agg(tablename::text order by tablename) into actual
  from pg_publication_tables
  where pubname = 'supabase_realtime' and schemaname = 'public';
  if actual is distinct from expected then
    raise exception 'realtime tables: %', actual;
  end if;
end $$;

rollback;
