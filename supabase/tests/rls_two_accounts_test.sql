-- RLS on two accounts (spec 12): each user tries to read, insert, update
-- and delete the other's rows in every table. Nothing may leak or change.
begin;

-- Two accounts (the trigger also creates their profiles and two tiles).
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000000b2');

-- Sample rows for both users in every table (as the database owner).
do $$
declare
  u uuid;
  r uuid;
  m uuid;
begin
  foreach u in array array['00000000-0000-0000-0000-0000000000a1',
                           '00000000-0000-0000-0000-0000000000b2']::uuid[] loop
    insert into public.items (user_id, kind, title) values (u, 'task', 'zadanie');
    insert into public.routines (user_id, title, schedule_kind, starts_on, interval_days)
      values (u, 'włosy', 'interval', current_date, 2) returning id into r;
    insert into public.routine_logs (user_id, routine_id, done_on) values (u, r, current_date);
    insert into public.events (user_id, title, date) values (u, 'urodziny', current_date);
    insert into public.metrics (user_id, key, label) values (u, 'squat_kg', 'Przysiad')
      returning id into m;
    insert into public.metric_entries (user_id, metric_id, value) values (u, m, 80);
    insert into public.pantry_items (user_id, name) values (u, 'mleko');
    insert into public.messages (user_id, role, content) values (u, 'user', 'hej');
    insert into public.memory_facts (user_id, fact) values (u, 'lubi herbatę');
    insert into public.reminders (user_id, source_type, fire_at, title)
      values (u, 'digest', now(), 'Podsumowanie');
    insert into public.push_tokens (token, user_id, platform) values ('token-' || u, u, 'android');
    insert into public.ai_usage (user_id, day, model, purpose) values (u, current_date, 'm', 'chat');
    -- Remember ids for the attacker's inserts that reference parent rows.
    perform set_config('test.routine_' || replace(u::text, '-', '_'), r::text, true);
    perform set_config('test.metric_' || replace(u::text, '-', '_'), m::text, true);
  end loop;
end $$;

-- Insert statement for table t with owner u (references u's own parents).
create function pg_temp.insert_sql(t text, u uuid) returns text
language plpgsql as $$
begin
  return case t
    when 'profiles' then format('insert into public.profiles (id) values (%L)', u)
    when 'tiles' then format(
      'insert into public.tiles (user_id, key, title) values (%L, %L, %L)',
      u, 'k_' || md5(random()::text), 'X')
    when 'items' then format(
      'insert into public.items (user_id, kind, title) values (%L, %L, %L)', u, 'task', 'X')
    when 'routines' then format(
      'insert into public.routines (user_id, title, schedule_kind, starts_on, quota_count) '
      'values (%L, %L, %L, current_date, 3)', u, 'X', 'quota')
    when 'routine_logs' then format(
      'insert into public.routine_logs (user_id, routine_id, done_on) '
      'values (%L, %L, current_date + 1)', u, current_setting('test.routine_' || replace(u::text, '-', '_')))
    when 'events' then format(
      'insert into public.events (user_id, title, date) values (%L, %L, current_date)', u, 'X')
    when 'metrics' then format(
      'insert into public.metrics (user_id, key, label) values (%L, %L, %L)',
      u, 'k_' || md5(random()::text), 'X')
    when 'metric_entries' then format(
      'insert into public.metric_entries (user_id, metric_id, value) values (%L, %L, 1)',
      u, current_setting('test.metric_' || replace(u::text, '-', '_')))
    when 'pantry_items' then format(
      'insert into public.pantry_items (user_id, name) values (%L, %L)', u, 'X')
    when 'messages' then format(
      'insert into public.messages (user_id, role, content) values (%L, %L, %L)', u, 'user', 'X')
    when 'memory_facts' then format(
      'insert into public.memory_facts (user_id, fact) values (%L, %L)', u, 'X')
    when 'reminders' then format(
      'insert into public.reminders (user_id, source_type, fire_at, title) '
      'values (%L, %L, now() + interval ''1 day'', %L)', u, 'digest', 'X')
    when 'push_tokens' then format(
      'insert into public.push_tokens (token, user_id, platform) values (%L, %L, %L)',
      'tok-' || md5(random()::text), u, 'ios')
    when 'ai_usage' then format(
      'insert into public.ai_usage (user_id, day, model, purpose) values (%L, current_date, %L, %L)',
      u, 'm2', 'chat')
  end;
end $$;

-- Runs every attack as user `me` against user `other`.
create function pg_temp.attack(me uuid, other uuid) returns void
language plpgsql as $$
declare
  t text;
  owner_col text;
  n bigint;
  read_only boolean;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';

  for t in
    select c.relname from pg_class c join pg_namespace s on s.oid = c.relnamespace
    where s.nspname = 'public' and c.relkind = 'r' order by c.relname
  loop
    owner_col := case when t = 'profiles' then 'id' else 'user_id' end;
    read_only := t in ('ai_usage', 'reminders');

    -- Read: the other's rows are invisible, own rows are visible.
    execute format('select count(*) from public.%I where %I = %L', t, owner_col, other)
      into n;
    if n <> 0 then raise exception '%: % sees % rows of the other user', t, me, n; end if;
    execute format('select count(*) from public.%I where %I <> %L', t, owner_col, me)
      into n;
    if n <> 0 then raise exception '%: % sees foreign rows', t, me; end if;
    execute format('select count(*) from public.%I', t) into n;
    if n = 0 then raise exception '%: % cannot see own rows', t, me; end if;

    -- Update and delete of the other's rows touch nothing.
    execute format('update public.%I set %I = %I where %I = %L',
      t, owner_col, owner_col, owner_col, other);
    get diagnostics n = row_count;
    if n <> 0 then raise exception '%: % updated % rows of the other', t, me, n; end if;
    execute format('delete from public.%I where %I = %L', t, owner_col, other);
    get diagnostics n = row_count;
    if n <> 0 then raise exception '%: % deleted % rows of the other', t, me, n; end if;

    -- Insert as the other user is rejected.
    begin
      execute pg_temp.insert_sql(t, other);
      raise exception '%: % inserted a row for the other user', t, me;
    exception when insufficient_privilege then null;
    end;

    if read_only then
      -- Even own rows cannot be written; only the backend writes these.
      begin
        execute pg_temp.insert_sql(t, me);
        raise exception '%: user can write a read-only table', t;
      exception when insufficient_privilege then null;
      end;
      execute format('delete from public.%I', t);
      get diagnostics n = row_count;
      if n <> 0 then raise exception '%: user deleted own read-only rows', t; end if;
    elsif t <> 'profiles' then
      -- Own rows can be written, but not handed over to the other user.
      execute pg_temp.insert_sql(t, me);
      begin
        execute format('update public.%I set user_id = %L where user_id = %L',
          t, other, me);
        raise exception '%: % moved own rows to the other user', t, me;
      exception when insufficient_privilege then null;
      end;
    end if;
  end loop;

  execute 'reset role';
end $$;

select pg_temp.attack('00000000-0000-0000-0000-0000000000a1',
                      '00000000-0000-0000-0000-0000000000b2');
select pg_temp.attack('00000000-0000-0000-0000-0000000000b2',
                      '00000000-0000-0000-0000-0000000000a1');

-- Both users still have all their rows.
do $$
declare
  t text;
  u uuid;
  n bigint;
begin
  for t in
    select c.relname from pg_class c join pg_namespace s on s.oid = c.relnamespace
    where s.nspname = 'public' and c.relkind = 'r'
  loop
    foreach u in array array['00000000-0000-0000-0000-0000000000a1',
                             '00000000-0000-0000-0000-0000000000b2']::uuid[] loop
      execute format('select count(*) from public.%I where %I = %L', t,
        case when t = 'profiles' then 'id' else 'user_id' end, u) into n;
      if n = 0 then raise exception '%: rows of % disappeared', t, u; end if;
    end loop;
  end loop;
end $$;

rollback;
