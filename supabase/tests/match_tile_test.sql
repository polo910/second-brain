-- match_tile: tile_hint matching (spec 10.2).
begin;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000000b2');

insert into public.tiles (id, user_id, key, title) values
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', 'gym', 'Siłownia'),
  ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1', 'shopping', 'Zakupy spożywcze'),
  ('10000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000a1', 'zdrowie', 'Zdrowie'),
  ('20000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000b2', 'ksiazki', 'Książki');

do $$
begin
  if public.normalize_name('  Żółta  GĘŚ ') <> 'zolta ges' then
    raise exception 'normalize_name: %', public.normalize_name('  Żółta  GĘŚ ');
  end if;
end $$;

select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;

do $$
declare
  cases text[][] := array[
    -- hint, expected tile id ('' = no match)
    array['gym', '10000000-0000-0000-0000-000000000001'],          -- key
    array['siłownia', '10000000-0000-0000-0000-000000000001'],     -- title, case
    array['SILOWNIA', '10000000-0000-0000-0000-000000000001'],     -- no Polish characters
    array['Zakupy spożywcze', '10000000-0000-0000-0000-000000000002'],
    array['zakupy spozywcze!', '10000000-0000-0000-0000-000000000002'], -- similarity
    array['Shopping', '10000000-0000-0000-0000-000000000002'],     -- hint written as key
    array['zdrowia', '10000000-0000-0000-0000-000000000003'],      -- declension
    array['Książki', ''],                                          -- other user's tile
    array['Podróże', ''],
    array['', '']
  ];
  c text[];
  got uuid;
begin
  foreach c slice 1 in array cases loop
    got := public.match_tile(c[1]);
    if coalesce(got::text, '') <> c[2] then
      raise exception 'match_tile(%) = %, expected %', c[1], got, c[2];
    end if;
  end loop;
end $$;

-- An active tile wins over a sleeping one with the same similarity.
reset role;
insert into public.tiles (id, user_id, key, title, state) values
  ('10000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000a1', 'plants_old', 'Rośliny', 'sleeping'),
  ('10000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-0000000000a1', 'plants', 'Rośliny', 'active');
set local role authenticated;
do $$
begin
  if public.match_tile('rosliny') <> '10000000-0000-0000-0000-000000000005' then
    raise exception 'active tile should win';
  end if;
end $$;

-- anon cannot call it.
reset role;
set local role anon;
do $$
begin
  perform public.match_tile('gym');
  raise exception 'anon could call match_tile';
exception when insufficient_privilege then null;
end $$;

rollback;
