-- Spec 4.4 / 10.4: every write in a tile's data counts as activity and
-- schedules a text refresh. Metric entries and pantry items have no
-- tile_id: tiles show them through `source` in their blocks (`metric` with
-- the metric key, `pantry`), so the tiles are found by their blocks.

create function public.on_source_data_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  r record := coalesce(new, old);
  kind text;
  metric_key text;
  tile_ids uuid[];
begin
  if tg_table_name = 'metric_entries' then
    kind := 'metric';
    select m.key into metric_key from public.metrics m where m.id = r.metric_id;
  else
    kind := 'pantry';
  end if;
  select coalesce(array_agg(t.id), array[]::uuid[]) into tile_ids
  from public.tiles t
  where t.user_id = r.user_id
    and exists (
      select 1 from jsonb_array_elements(t.blocks) b
      where b -> 'source' ->> 'kind' = kind
        and (kind <> 'metric' or b -> 'source' ->> 'key' = metric_key));
  if cardinality(tile_ids) > 0 then
    perform public.mark_tiles_for_refresh(r.user_id, tile_ids, array[]::text[]);
  end if;
  return null;
end $$;

revoke all on function public.on_source_data_change() from public, anon, authenticated;

create trigger mark_refresh after insert or update or delete on public.metric_entries
  for each row execute function public.on_source_data_change();
create trigger mark_refresh after insert or update or delete on public.pantry_items
  for each row execute function public.on_source_data_change();
