-- Realtime through Broadcast (spec 8.1 and 13, etap 6): instead of
-- Postgres Changes, a trigger on every synced table sends each change to
-- the owner's private channel `user:<uid>` with realtime.broadcast_changes.
-- The app only needs to know which table changed; it then pulls (8.6).

create or replace function public.broadcast_user_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  row_json jsonb := to_jsonb(coalesce(new, old));
  owner text := case when tg_table_name = 'profiles'
    then row_json ->> 'id' else row_json ->> 'user_id' end;
begin
  if owner is not null then
    perform realtime.broadcast_changes(
      'user:' || owner,  -- topic: the owner's private channel
      tg_op,             -- event
      tg_op,             -- operation
      tg_table_name,
      tg_table_schema,
      new,
      old
    );
  end if;
  return null;
end;
$$;

revoke execute on function public.broadcast_user_change() from public, anon, authenticated;

do $$
declare
  t text;
begin
  foreach t in array array['profiles', 'tiles', 'items', 'routines',
    'routine_logs', 'events', 'metrics', 'metric_entries', 'pantry_items']
  loop
    execute format(
      'create trigger %I after insert or update or delete on public.%I
         for each row execute function public.broadcast_user_change()',
      t || '_broadcast', t);
  end loop;
end $$;

-- Only the owner may join (and so receive) their private channel.
create policy "own channel receives broadcasts"
  on realtime.messages
  for select
  to authenticated
  using (
    (select realtime.topic()) = 'user:' || (select auth.uid())::text
    and realtime.messages.extension = 'broadcast'
  );

-- Postgres Changes are no longer used.
alter publication supabase_realtime drop table
  public.profiles,
  public.tiles,
  public.items,
  public.routines,
  public.routine_logs,
  public.events,
  public.metrics,
  public.metric_entries,
  public.pantry_items;
