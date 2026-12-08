-- RLS setup (spec 9.2): enabled everywhere, policies only for
-- `authenticated`, using (select auth.uid()), read-only exceptions.
begin;

do $$
declare r record;
begin
  -- RLS on every public table.
  for r in
    select c.relname, c.relrowsecurity
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r'
  loop
    if not r.relrowsecurity then
      raise exception 'RLS disabled on %', r.relname;
    end if;
    if not exists (select 1 from pg_policies where schemaname = 'public'
                   and tablename = r.relname) then
      raise exception 'no policy on %', r.relname;
    end if;
  end loop;

  -- Every policy: only authenticated, and auth.uid() wrapped in a select.
  for r in select * from pg_policies where schemaname = 'public' loop
    if r.roles <> '{authenticated}' then
      raise exception 'policy % on % is for %', r.policyname, r.tablename, r.roles;
    end if;
    if r.qual not ilike '%SELECT auth.uid()%' then
      raise exception 'policy % on % does not use (select auth.uid())',
        r.policyname, r.tablename;
    end if;
  end loop;

  -- ai_usage and reminders: SELECT only.
  if exists (select 1 from pg_policies where schemaname = 'public'
             and tablename in ('ai_usage','reminders') and cmd <> 'SELECT') then
    raise exception 'ai_usage/reminders must be read-only for users';
  end if;
end $$;

-- Required indexes exist.
do $$
declare
  idx text;
begin
  foreach idx in array array['items_open_due_idx','routines_due_idx',
    'events_date_idx','metric_entries_series_idx','messages_recent_idx',
    'reminders_pending_idx','tiles_refresh_idx','items_title_trgm_idx'] loop
    if to_regclass('public.' || idx) is null then
      raise exception 'missing index %', idx;
    end if;
  end loop;
end $$;

-- Every table has an index whose first column is user_id (or id for
-- profiles).
do $$
declare r record;
begin
  for r in
    select c.oid, c.relname from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r'
  loop
    if not exists (
      select 1 from pg_index i
      join pg_attribute a on a.attrelid = i.indrelid and a.attnum = i.indkey[0]
      where i.indrelid = r.oid
        and a.attname = case when r.relname = 'profiles' then 'id' else 'user_id' end
    ) then
      raise exception 'no user_id index on %', r.relname;
    end if;
  end loop;
end $$;

-- Anonymous callers see nothing.
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000b1');
insert into public.items (user_id, kind, title)
values ('00000000-0000-0000-0000-0000000000b1', 'task', 'tajne');
set local role anon;
do $$
begin
  if exists (select 1 from public.items) then
    raise exception 'anon can read items';
  end if;
end $$;
reset role;

rollback;
