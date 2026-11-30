-- Digest planning (spec 11).
begin;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000a1');

create function pg_temp.pending() returns setof timestamptz language sql as $$
  select fire_at from public.reminders
  where user_id = '00000000-0000-0000-0000-0000000000a1' and source_type = 'digest' and sent_at is null
$$;

do $$
declare
  f timestamptz;
  local_time time;
begin
  -- New account: one digest at 21:00 Warsaw, in the next 24 h.
  if (select count(*) from pg_temp.pending()) <> 1 then raise exception 'new account: no digest'; end if;
  select * into f from pg_temp.pending();
  local_time := (f at time zone 'Europe/Warsaw')::time;
  if local_time <> '21:00' then raise exception 'digest at % local', local_time; end if;
  if f <= now() or f > now() + interval '24 hours' then raise exception 'digest at % not within a day', f; end if;
end $$;

-- The user changes the time (as themselves, RLS on profiles).
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;
update public.profiles set evening_digest_at = '20:00' where id = '00000000-0000-0000-0000-0000000000a1';
reset role;

do $$
declare f timestamptz;
begin
  if (select count(*) from pg_temp.pending()) <> 1 then raise exception 'replanned: not exactly one'; end if;
  select * into f from pg_temp.pending();
  if (f at time zone 'Europe/Warsaw')::time <> '20:00' then raise exception 'not moved to 20:00'; end if;
end $$;

-- Coming back with nothing pending (after the farewell) plans one again;
-- with one pending, last_seen_at changes nothing.
update public.reminders set sent_at = now(), fire_at = fire_at - interval '1 day' where user_id = '00000000-0000-0000-0000-0000000000a1';
update public.profiles set last_seen_at = now() where id = '00000000-0000-0000-0000-0000000000a1';
do $$
declare first_at timestamptz;
begin
  if (select count(*) from pg_temp.pending()) <> 1 then raise exception 'not replanned on return'; end if;
  select * into first_at from pg_temp.pending();
  update public.profiles set last_seen_at = now() + interval '1 minute' where id = '00000000-0000-0000-0000-0000000000a1';
  if (select count(*) from pg_temp.pending()) <> 1 or (select * from pg_temp.pending()) <> first_at then
    raise exception 'last_seen_at should not move a pending digest';
  end if;
end $$;

-- Another zone: 21:00 in Kathmandu (+5:45).
update public.profiles set timezone = 'Asia/Kathmandu', evening_digest_at = '21:00'
  where id = '00000000-0000-0000-0000-0000000000a1';
do $$
begin
  if ((select * from pg_temp.pending()) at time zone 'Asia/Kathmandu')::time <> '21:00' then
    raise exception 'zone change not applied';
  end if;
end $$;

rollback;
