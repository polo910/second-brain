-- Schema (spec 9.2): every table exists with its key columns and checks.
-- Each test file runs in one transaction and is rolled back.
begin;

do $$
declare
  expected text[] := array['profiles','tiles','items','routines','routine_logs',
    'events','metrics','metric_entries','pantry_items','messages',
    'memory_facts','reminders','push_tokens','ai_usage'];
  t text;
begin
  foreach t in array expected loop
    if to_regclass('public.' || t) is null then
      raise exception 'missing table %', t;
    end if;
  end loop;
end $$;

do $$
begin
  if (select count(*) from pg_extension
      where extname in ('moddatetime','pg_trgm','unaccent')) <> 3 then
    raise exception 'missing extensions';
  end if;
end $$;

-- Every data table (except push_tokens keyed by token) has user_id → auth.users
-- with on delete cascade.
do $$
declare r record;
begin
  for r in
    select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r' and c.relname <> 'profiles'
  loop
    if not exists (
      select 1 from pg_constraint k
      where k.conrelid = ('public.' || r.relname)::regclass and k.contype = 'f'
        and k.confrelid = 'auth.users'::regclass and k.confdeltype = 'c'
    ) then
      raise exception '% has no cascading FK to auth.users', r.relname;
    end if;
  end loop;
end $$;

-- Check constraints reject invalid values.
insert into auth.users (id) values ('00000000-0000-0000-0000-00000000000a');

do $$
begin
  begin
    insert into public.tiles (user_id, key, title, tint)
    values ('00000000-0000-0000-0000-00000000000a', 'x_bad_tint', 'X', 'red');
    raise exception 'tint check did not fire';
  exception when check_violation then null;
  end;

  begin
    insert into public.routines (user_id, title, schedule_kind, starts_on)
    values ('00000000-0000-0000-0000-00000000000a', 'r', 'fixed', current_date);
    raise exception 'routine without rrule accepted';
  exception when check_violation then null;
  end;

  begin
    insert into public.items (user_id, kind, title, priority)
    values ('00000000-0000-0000-0000-00000000000a', 'task', 't', 5);
    raise exception 'priority check did not fire';
  exception when check_violation then null;
  end;
end $$;

-- One routine log per routine and day.
do $$
declare r uuid;
begin
  insert into public.routines (user_id, title, schedule_kind, starts_on, interval_days)
  values ('00000000-0000-0000-0000-00000000000a', 'włosy', 'interval', current_date, 2)
  returning id into r;
  insert into public.routine_logs (user_id, routine_id, done_on)
  values ('00000000-0000-0000-0000-00000000000a', r, current_date);
  begin
    insert into public.routine_logs (user_id, routine_id, done_on)
    values ('00000000-0000-0000-0000-00000000000a', r, current_date);
    raise exception 'duplicate routine log accepted';
  exception when unique_violation then null;
  end;
end $$;

-- Deleting the account removes all its rows.
do $$
begin
  insert into public.items (user_id, kind, title)
  values ('00000000-0000-0000-0000-00000000000a', 'idea', 'pomysł');
  delete from auth.users where id = '00000000-0000-0000-0000-00000000000a';
  if exists (select 1 from public.items
             where user_id = '00000000-0000-0000-0000-00000000000a') then
    raise exception 'cascade delete failed';
  end if;
end $$;

rollback;
