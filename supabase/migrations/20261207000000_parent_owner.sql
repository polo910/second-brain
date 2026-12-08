-- A row may point only at parent rows of the same user (blocker
-- 2026-11-24). Foreign keys alone let user A write e.g. a routine_log for
-- B's routine; B could not see it (RLS), but deleting the routine would
-- cascade into A's data. A trigger keeps the columns of spec 9 unchanged.
create or replace function public.check_parent_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  parent_table text := tg_argv[0];
  fk_column text := tg_argv[1];
  parent_id uuid;
  parent_owner uuid;
begin
  parent_id := (to_jsonb(new) ->> fk_column)::uuid;
  if parent_id is null then return new; end if;
  execute format('select user_id from public.%I where id = $1', parent_table)
    into parent_owner using parent_id;
  -- A missing parent is left to the foreign key.
  if parent_owner is not null and parent_owner <> new.user_id then
    raise exception '% points at another user''s %', tg_table_name, parent_table
      using errcode = '42501';
  end if;
  return new;
end $$;

revoke all on function public.check_parent_owner() from public, anon, authenticated;

create trigger routine_logs_routine_owner before insert or update of routine_id, user_id
  on public.routine_logs for each row execute function public.check_parent_owner('routines', 'routine_id');
create trigger metric_entries_metric_owner before insert or update of metric_id, user_id
  on public.metric_entries for each row execute function public.check_parent_owner('metrics', 'metric_id');
create trigger items_tile_owner before insert or update of tile_id, user_id
  on public.items for each row execute function public.check_parent_owner('tiles', 'tile_id');
create trigger routines_tile_owner before insert or update of tile_id, user_id
  on public.routines for each row execute function public.check_parent_owner('tiles', 'tile_id');
create trigger events_tile_owner before insert or update of tile_id, user_id
  on public.events for each row execute function public.check_parent_owner('tiles', 'tile_id');
