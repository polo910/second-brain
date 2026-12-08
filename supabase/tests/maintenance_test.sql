-- run_maintenance and tile activity (spec 4.4, 8.2).
begin;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000a1');
insert into public.tiles (id, user_id, key, title, last_activity_at) values
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', 'old', 'Stary', now() - interval '15 days'),
  ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1', 'fresh', 'Świeży', now() - interval '3 days');
-- The pinned default tiles are old too, but must not sleep.
update public.tiles set last_activity_at = now() - interval '60 days' where key in ('today', 'bare_minimum');

insert into public.items (id, user_id, kind, title, deleted_at) values
  ('20000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', 'task', 'dawno usunięte', now() - interval '31 days'),
  ('20000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1', 'task', 'świeżo usunięte', now() - interval '2 days'),
  ('20000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000a1', 'task', 'żywe', null);
insert into public.events (id, user_id, title, date, deleted_at) values
  ('30000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', 'stare', current_date, now() - interval '40 days');
insert into public.reminders (user_id, source_type, source_id, fire_at, title) values
  ('00000000-0000-0000-0000-0000000000a1', 'event', '30000000-0000-0000-0000-000000000001', now() + interval '1 day', 'stare');

set local role service_role;
do $$
declare r jsonb;
begin
  r := public.run_maintenance();
  if r ->> 'slept' <> '1' or r ->> 'removed' <> '2' then raise exception 'counts %', r; end if;
  if (select state from public.tiles where key = 'old') <> 'sleeping' then raise exception 'old tile awake'; end if;
  if (select count(*) from public.tiles where state = 'sleeping') <> 1 then raise exception 'too many asleep'; end if;
  if exists (select 1 from public.items where title = 'dawno usunięte') then raise exception 'not removed'; end if;
  if not exists (select 1 from public.items where title = 'świeżo usunięte') then raise exception 'removed too early'; end if;
  if exists (select 1 from public.reminders where title = 'stare') then raise exception 'reminder of removed event kept'; end if;
end $$;

-- New activity in a sleeping tile wakes it (trigger).
reset role;
insert into public.items (user_id, tile_id, kind, title)
  values ('00000000-0000-0000-0000-0000000000a1', '10000000-0000-0000-0000-000000000001', 'task', 'nowe');
do $$
begin
  if (select state from public.tiles where key = 'old') <> 'active' then raise exception 'not woken'; end if;
  if (select last_activity_at from public.tiles where key = 'old') < now() - interval '1 minute' then
    raise exception 'activity not recorded';
  end if;
end $$;

set local role authenticated;
do $$
begin
  perform public.run_maintenance();
  raise exception 'a user could run maintenance';
exception when insufficient_privilege then null;
end $$;

rollback;
