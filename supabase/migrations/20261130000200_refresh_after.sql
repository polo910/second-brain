-- Tile text refresh scheduling (spec 10.4): every change of a tile's data
-- sets tiles.refresh_after to "in 30 s", or to generated_at + 10 min when
-- the tile was refreshed in the last 10 minutes. An earlier mark is kept.
-- The scheduler picks tiles whose refresh_after has passed.

create function public.mark_tiles_for_refresh(p_user uuid, p_tile_ids uuid[], p_keys text[])
returns void language sql security definer set search_path = '' as $$
  update public.tiles t
  set refresh_after = least(
        coalesce(t.refresh_after, 'infinity'),
        case when t.generated_at > now() - interval '10 minutes'
             then t.generated_at + interval '10 minutes'
             else now() + interval '30 seconds' end)
  where t.user_id = p_user
    and t.state <> 'archived'
    and (t.id = any(p_tile_ids) or t.key = any(p_keys))
$$;

revoke execute on function public.mark_tiles_for_refresh(uuid, uuid[], text[]) from public, anon, authenticated;

-- Which tiles show a row: its own tile, "Na dziś" for anything dated or
-- due, "Bare minimum" for bare-minimum routines.
create function public.on_tile_data_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  r record := coalesce(new, old);
  tiles uuid[] := array[]::uuid[];
  keys text[] := array['today'];
begin
  if tg_table_name = 'routine_logs' then
    select array[ro.tile_id], case when ro.is_bare_minimum then array['today', 'bare_minimum'] else array['today'] end
      into tiles, keys
      from public.routines ro where ro.id = r.routine_id;
  else
    tiles := array[r.tile_id];
    if tg_op = 'UPDATE' and old.tile_id is distinct from new.tile_id then
      tiles := tiles || old.tile_id::uuid;
    end if;
    if tg_table_name = 'routines' then
      if r.is_bare_minimum then
        keys := keys || 'bare_minimum'::text;
      end if;
    end if;
  end if;
  perform public.mark_tiles_for_refresh(r.user_id, coalesce(tiles, array[]::uuid[]), coalesce(keys, array['today']));
  return null;
end $$;

create trigger mark_refresh after insert or update or delete on public.items
  for each row execute function public.on_tile_data_change();
create trigger mark_refresh after insert or update or delete on public.routines
  for each row execute function public.on_tile_data_change();
create trigger mark_refresh after insert or delete on public.routine_logs
  for each row execute function public.on_tile_data_change();
create trigger mark_refresh after insert or update or delete on public.events
  for each row execute function public.on_tile_data_change();
