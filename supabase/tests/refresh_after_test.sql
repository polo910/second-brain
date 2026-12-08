-- refresh_after marks (spec 10.4).
begin;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000a1');
insert into public.tiles (id, user_id, key, title) values
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', 'shopping', 'Zakupy'),
  ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1', 'gym', 'Siłownia');

create function pg_temp.mark(k text) returns timestamptz language sql as $$
  select refresh_after from public.tiles
  where user_id = '00000000-0000-0000-0000-0000000000a1' and key = k
$$;

select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;

do $$
begin
  if pg_temp.mark('shopping') is not null or pg_temp.mark('today') is not null then
    raise exception 'no marks before changes';
  end if;
  -- An item in Zakupy: Zakupy and Na dziś get marked in ~30 s; Siłownia not.
  insert into public.items (user_id, tile_id, kind, title)
    values ('00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000001', 'shopping', 'mleko');
  if pg_temp.mark('shopping') not between now() + interval '29 seconds' and now() + interval '31 seconds' then
    raise exception 'shopping mark %', pg_temp.mark('shopping');
  end if;
  if pg_temp.mark('today') is null then raise exception 'today not marked'; end if;
  if pg_temp.mark('gym') is not null then raise exception 'gym marked'; end if;
  if pg_temp.mark('bare_minimum') is not null then raise exception 'bare minimum marked'; end if;
end $$;

-- A tile refreshed 2 minutes ago waits until generated_at + 10 min.
reset role;
update public.tiles set generated_at = now() - interval '2 minutes', refresh_after = null where key = 'gym';
set local role authenticated;
do $$
declare r uuid;
begin
  insert into public.routines (user_id, tile_id, title, schedule_kind, starts_on, interval_days, is_bare_minimum)
    values ('00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000002', 'Trening', 'interval', current_date, 2, true)
    returning id into r;
  if pg_temp.mark('gym') <> now() + interval '8 minutes' then
    raise exception 'gym debounce %', pg_temp.mark('gym');
  end if;
  if pg_temp.mark('bare_minimum') is null then raise exception 'bare minimum routine'; end if;

  -- Logging the routine marks its tile too; an earlier mark is kept.
  insert into public.routine_logs (user_id, routine_id, done_on)
    values ('00000000-0000-0000-0000-0000000000a1', r, current_date);
  if pg_temp.mark('gym') <> now() + interval '8 minutes' then raise exception 'kept'; end if;
end $$;

-- The user cannot call the marking function directly.
do $$
begin
  perform public.mark_tiles_for_refresh('00000000-0000-0000-0000-0000000000a1', array[]::uuid[], array['today']);
  raise exception 'authenticated could call mark_tiles_for_refresh';
exception when insufficient_privilege then null;
end $$;

rollback;
