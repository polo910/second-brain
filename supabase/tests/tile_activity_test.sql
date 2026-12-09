-- Spec 4.4 / 10.4: every write in a tile's data counts as activity — also
-- for data that tiles show through `source` in blocks, not `tile_id`:
-- metric entries (tiles with a `metric` source of that key) and pantry
-- items (tiles with a `pantry` source). Sets refresh_after and
-- last_activity_at and wakes a sleeping tile; other tiles stay untouched.
begin;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000000b2');

insert into public.tiles (id, user_id, key, title, state, last_activity_at, blocks) values
  ('00000000-0000-0000-0000-00000000f001', '00000000-0000-0000-0000-0000000000a1', 'gym', 'Siłownia',
   'sleeping', now() - interval '20 days',
   '[{"type":"chart","variant":"line","source":{"kind":"metric","key":"squat_kg"}}]'),
  ('00000000-0000-0000-0000-00000000f002', '00000000-0000-0000-0000-0000000000a1', 'fridge', 'Lodówka',
   'sleeping', now() - interval '20 days',
   '[{"type":"status"},{"type":"chips","source":{"kind":"pantry","filter":"running_out"}}]'),
  ('00000000-0000-0000-0000-00000000f003', '00000000-0000-0000-0000-0000000000a1', 'sleep', 'Sen',
   'sleeping', now() - interval '20 days',
   '[{"type":"stat","variant":"number","source":{"kind":"metric","key":"sleep_h"}}]'),
  ('00000000-0000-0000-0000-00000000f004', '00000000-0000-0000-0000-0000000000b2', 'gym', 'Siłownia',
   'sleeping', now() - interval '20 days',
   '[{"type":"chart","variant":"line","source":{"kind":"metric","key":"squat_kg"}}]');
update public.tiles set refresh_after = null;

insert into public.metrics (id, user_id, key, label) values
  ('00000000-0000-0000-0000-00000000e001', '00000000-0000-0000-0000-0000000000a1', 'squat_kg', 'Przysiad');

do $$
begin
  insert into public.metric_entries (user_id, metric_id, value)
    values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000e001', 80);
  if (select state from public.tiles where key = 'gym' and user_id = '00000000-0000-0000-0000-0000000000a1') <> 'active' then
    raise exception 'a workout does not wake the gym tile';
  end if;
  if (select refresh_after from public.tiles where key = 'gym' and user_id = '00000000-0000-0000-0000-0000000000a1') is null then
    raise exception 'a workout does not schedule a text refresh';
  end if;
  if (select last_activity_at from public.tiles where key = 'gym' and user_id = '00000000-0000-0000-0000-0000000000a1')
     < now() - interval '1 minute' then
    raise exception 'last_activity_at not set';
  end if;
  if (select state from public.tiles where key = 'sleep') <> 'sleeping'
     or (select refresh_after from public.tiles where key = 'sleep') is not null then
    raise exception 'a tile of another metric was touched';
  end if;
  if (select state from public.tiles where key = 'gym' and user_id = '00000000-0000-0000-0000-0000000000b2') <> 'sleeping' then
    raise exception 'another account''s tile was touched';
  end if;
  if (select state from public.tiles where key = 'fridge') <> 'sleeping' then
    raise exception 'the fridge woke up from a workout';
  end if;

  insert into public.pantry_items (user_id, name) values ('00000000-0000-0000-0000-0000000000a1', 'mleko');
  if (select state from public.tiles where key = 'fridge') <> 'active'
     or (select refresh_after from public.tiles where key = 'fridge') is null then
    raise exception 'a pantry change does not wake or refresh the fridge tile';
  end if;
end $$;

rollback;
