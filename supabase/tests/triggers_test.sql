-- Triggers (spec 9.2): new account gets a profile and two tiles;
-- updated_at changes on every update.
begin;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000c1');

do $$
declare
  u uuid := '00000000-0000-0000-0000-0000000000c1';
  today public.tiles;
  bare public.tiles;
begin
  if not exists (select 1 from public.profiles where id = u) then
    raise exception 'profile not created';
  end if;
  if (select timezone from public.profiles where id = u) <> 'Europe/Warsaw'
     or (select day_rollover from public.profiles where id = u) <> '04:00' then
    raise exception 'profile defaults wrong';
  end if;

  select * into today from public.tiles where user_id = u and key = 'today';
  select * into bare from public.tiles where user_id = u and key = 'bare_minimum';
  if today.id is null or bare.id is null then
    raise exception 'fixed tiles not created';
  end if;
  if today.title <> 'Na dziś' or today.pinned <> 'top' or today.icon <> 'sun' then
    raise exception 'today tile wrong: %', row_to_json(today);
  end if;
  if bare.title <> 'Bare minimum' or bare.pinned <> 'bottom' then
    raise exception 'bare minimum tile wrong: %', row_to_json(bare);
  end if;
  if jsonb_array_length(today.blocks) <> 3
     or today.blocks -> 1 -> 'source' ->> 'kind' <> 'today' then
    raise exception 'today blocks wrong: %', today.blocks;
  end if;
  if bare.blocks -> 0 -> 'source' ->> 'scope' <> 'bare_minimum' then
    raise exception 'bare minimum blocks wrong: %', bare.blocks;
  end if;
  if (select count(*) from public.tiles where user_id = u) <> 2 then
    raise exception 'expected exactly two tiles';
  end if;
end $$;

-- updated_at is set by the trigger on every table that has it.
do $$
declare
  u uuid := '00000000-0000-0000-0000-0000000000c1';
  t text;
  tables text[];
  old_ts timestamptz := '2000-01-01';
  stale int;
begin
  select array_agg(table_name::text order by table_name) into tables
  from information_schema.columns
  where table_schema = 'public' and column_name = 'updated_at';
  if array_length(tables, 1) <> 10 then
    raise exception 'expected 10 tables with updated_at, got %', tables;
  end if;

  insert into public.items (user_id, kind, title) values (u, 'task', 'x');
  insert into public.routines (user_id, title, schedule_kind, starts_on, quota_count)
    values (u, 'trening', 'quota', current_date, 3);
  insert into public.events (user_id, title, date) values (u, 'urodziny', current_date);
  insert into public.metrics (user_id, key, label) values (u, 'squat_kg', 'Przysiad');
  insert into public.metric_entries (user_id, metric_id, value)
    select u, id, 80 from public.metrics where user_id = u;
  insert into public.pantry_items (user_id, name) values (u, 'mleko');
  insert into public.memory_facts (user_id, fact) values (u, 'trenuje pon/śr/pt');
  insert into public.push_tokens (token, user_id, platform) values ('tok', u, 'ios');

  foreach t in array tables loop
    execute format('alter table public.%I disable trigger set_updated_at', t);
    execute format('update public.%I set updated_at = %L', t, old_ts);
    execute format('alter table public.%I enable trigger set_updated_at', t);
    execute format('update public.%I set updated_at = updated_at', t);
    -- EXECUTE does not set FOUND, so count explicitly.
    execute format('select count(*) from public.%I where updated_at = %L', t, old_ts)
      into stale;
    if stale > 0 then
      raise exception 'updated_at not refreshed on %', t;
    end if;
  end loop;
end $$;

-- Newer wins (8.6): a late offline edit made before the last server change
-- is skipped; one made after it is applied and stamped with now().
do $$
declare
  u uuid := '00000000-0000-0000-0000-0000000000c1';
  i uuid;
  server_at timestamptz;
begin
  insert into public.items (user_id, kind, title) values (u, 'task', 'pranie') returning id into i;
  alter table public.items disable trigger set_updated_at;
  update public.items set title = 'pranie (z drugiego telefonu)', updated_at = now() - interval '1 hour' where id = i;
  alter table public.items enable trigger set_updated_at;
  select updated_at into server_at from public.items where id = i;

  update public.items set title = 'stara zmiana', updated_at = server_at - interval '5 minutes' where id = i;
  if (select title from public.items where id = i) <> 'pranie (z drugiego telefonu)'
     or (select updated_at from public.items where id = i) <> server_at then
    raise exception 'stale offline edit overwrote a newer server change';
  end if;

  update public.items set title = 'nowa zmiana', updated_at = server_at + interval '5 minutes' where id = i;
  if (select title from public.items where id = i) <> 'nowa zmiana'
     or (select updated_at from public.items where id = i) <> now() then
    raise exception 'newer offline edit not applied or not stamped with now()';
  end if;

  update public.items set title = 'z funkcji' where id = i;
  if (select title from public.items where id = i) <> 'z funkcji' then
    raise exception 'update without updated_at not applied';
  end if;
end $$;

rollback;
