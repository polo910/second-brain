-- Realtime through Broadcast (spec 8.1, 13): every change of a synced table
-- goes to the owner's private channel `user:<uid>`; only the owner can read
-- that channel; Postgres Changes are off.
begin;

do $$
declare
  n int;
begin
  select count(*) into n from pg_publication_tables
  where pubname = 'supabase_realtime' and schemaname = 'public';
  if n <> 0 then
    raise exception 'Postgres Changes still publish % tables', n;
  end if;
end $$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000000b2');

do $$
declare
  a uuid := '00000000-0000-0000-0000-0000000000a1';
  r uuid;
  m uuid;
  item uuid;
  tables text[];
  expected text[] := array['events','items','metric_entries','metrics',
    'pantry_items','profiles','routine_logs','routines','tiles'];
begin
  delete from realtime.messages; -- the sign-up trigger already broadcast
  insert into public.items (user_id, kind, title) values (a, 'task', 'zadanie')
    returning id into item;
  update public.items set title = 'pranie' where id = item;
  insert into public.routines (user_id, title, schedule_kind, starts_on, interval_days)
    values (a, 'włosy', 'interval', current_date, 2) returning id into r;
  insert into public.routine_logs (user_id, routine_id, done_on) values (a, r, current_date);
  delete from public.routine_logs where routine_id = r;
  insert into public.events (user_id, title, date) values (a, 'urodziny', current_date);
  insert into public.metrics (user_id, key, label) values (a, 'squat_kg', 'Przysiad')
    returning id into m;
  insert into public.metric_entries (user_id, metric_id, value) values (a, m, 80);
  insert into public.pantry_items (user_id, name) values (a, 'mleko');
  update public.tiles set title = 'Dziś' where user_id = a and key = 'today';
  update public.profiles set display_name = 'Ala' where id = a;
  -- Tables the app does not sync send nothing.
  insert into public.messages (user_id, role, content) values (a, 'user', 'hej');
  insert into public.memory_facts (user_id, fact) values (a, 'lubi herbatę');

  select array_agg(distinct payload ->> 'table' order by payload ->> 'table') into tables
  from realtime.messages;
  if tables is distinct from expected then
    raise exception 'broadcast tables: %', tables;
  end if;
  if exists (select 1 from realtime.messages
             where topic <> 'user:' || a or extension <> 'broadcast' or not private) then
    raise exception 'wrong topic or channel type';
  end if;
  if (select array_agg(event order by id) from realtime.messages
      where payload ->> 'table' = 'routine_logs') is distinct from array['INSERT','DELETE'] then
    raise exception 'routine_logs events';
  end if;
  if (select payload -> 'record' ->> 'title' from realtime.messages
      where payload ->> 'table' = 'items' and event = 'UPDATE') is distinct from 'pranie' then
    raise exception 'items update payload';
  end if;
end $$;

-- The owner may join their channel; the other account sees nothing there.
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
select set_config('realtime.topic', 'user:00000000-0000-0000-0000-0000000000a1', true);
do $$
begin
  if (select count(*) from realtime.messages) = 0 then
    raise exception 'owner cannot read own channel';
  end if;
end $$;

select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}', true);
do $$
begin
  if (select count(*) from realtime.messages) <> 0 then
    raise exception 'another account reads the channel';
  end if;
end $$;
-- (Delivery to the right topic is Realtime's job: RLS here only decides who
-- may join a channel, as on Supabase.)

rollback;
