-- reorder_tiles(ids[]) (spec 4.5): after a drop the app sends the new order
-- of the draggable tiles in one call. Positions are renumbered 0..n-1 in
-- that order and the moved tile gets user_positioned = true.
-- Runs as the caller (security invoker), so RLS limits it to own tiles.
create function public.reorder_tiles(ids uuid[]) returns void
language plpgsql security invoker set search_path = '' as $$
declare
  old_order uuid[];
  moved uuid;
  candidate uuid;
begin
  -- Current order of the same tiles.
  select array_agg(t.id order by t.position, t.id) into old_order
  from public.tiles t
  where t.id = any(ids) and t.user_id = (select auth.uid());

  -- The moved tile: removing it from both orders leaves them equal.
  -- (A single drag moves exactly one tile; if none fits, nobody is marked.)
  foreach candidate in array ids loop
    if array_remove(old_order, candidate) = array_remove(ids, candidate)
       and old_order is distinct from ids then
      moved := candidate;
      exit;
    end if;
  end loop;

  update public.tiles t
  set position = o.idx - 1,
      user_positioned = t.user_positioned or coalesce(t.id = moved, false)
  from unnest(ids) with ordinality as o(id, idx)
  where t.id = o.id and t.user_id = (select auth.uid());
end $$;

revoke execute on function public.reorder_tiles(uuid[]) from public, anon;
grant execute on function public.reorder_tiles(uuid[]) to authenticated;
