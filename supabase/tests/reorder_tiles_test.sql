-- reorder_tiles (spec 4.5).
begin;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000000b2');

insert into public.tiles (id, user_id, key, title, position) values
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', 'a', 'A', 1),
  ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1', 'b', 'B', 2),
  ('10000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000a1', 'c', 'C', 3),
  ('20000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000b2', 'x', 'X', 7);

select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;

-- Move C to the front: C, A, B.
select public.reorder_tiles(array[
  '10000000-0000-0000-0000-000000000003',
  '10000000-0000-0000-0000-000000000001',
  '10000000-0000-0000-0000-000000000002']::uuid[]);

do $$
begin
  if (select array_agg(key order by position) from public.tiles
      where key in ('a','b','c')) <> array['c','a','b'] then
    raise exception 'wrong order';
  end if;
  if (select array_agg(position order by position) from public.tiles
      where key in ('a','b','c')) <> array[0,1,2] then
    raise exception 'positions not renumbered';
  end if;
  if (select array_agg(key order by key) from public.tiles
      where user_positioned) <> array['c'] then
    raise exception 'only the moved tile is user_positioned';
  end if;
end $$;

-- Same order again changes nothing (safe to retry from the outbox).
select public.reorder_tiles(array[
  '10000000-0000-0000-0000-000000000003',
  '10000000-0000-0000-0000-000000000001',
  '10000000-0000-0000-0000-000000000002']::uuid[]);
do $$
begin
  if (select count(*) from public.tiles where user_positioned) <> 1 then
    raise exception 'retry marked more tiles';
  end if;
end $$;

-- Another user's tile id in the list is ignored.
select public.reorder_tiles(array[
  '20000000-0000-0000-0000-000000000001',
  '10000000-0000-0000-0000-000000000001']::uuid[]);
reset role;
do $$
begin
  if (select position from public.tiles where key = 'x') <> 7
     or (select user_positioned from public.tiles where key = 'x') then
    raise exception 'other user''s tile changed';
  end if;
end $$;

-- Anonymous callers cannot run it.
set local role anon;
do $$
begin
  perform public.reorder_tiles(array[]::uuid[]);
  raise exception 'anon could call reorder_tiles';
exception when insufficient_privilege then null;
end $$;
reset role;

rollback;
