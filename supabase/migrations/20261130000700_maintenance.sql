-- Daily maintenance (spec 4.4, 8.2) and tile activity.

-- Every write in a tile's data also counts as activity (4.4): sets
-- last_activity_at and wakes a sleeping tile where it was.
create or replace function public.mark_tiles_for_refresh(p_user uuid, p_tile_ids uuid[], p_keys text[])
returns void language sql security definer set search_path = '' as $$
  update public.tiles t
  set refresh_after = least(
        coalesce(t.refresh_after, 'infinity'),
        case when t.generated_at > now() - interval '10 minutes'
             then t.generated_at + interval '10 minutes'
             else now() + interval '30 seconds' end),
      last_activity_at = now(),
      state = case when t.state = 'sleeping' then 'active' else t.state end
  where t.user_id = p_user
    and t.state <> 'archived'
    and (t.id = any(p_tile_ids) or t.key = any(p_keys))
$$;

-- Once a day, for all users (called with the secret key):
-- * tiles without activity for 14 days fall asleep (pinned ones never);
-- * rows soft-deleted more than 30 days ago are removed for good, with the
--   reminders of removed events.
create function public.run_maintenance() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  slept int;
  removed int := 0;
  n int;
begin
  update public.tiles set state = 'sleeping'
  where state = 'active' and pinned = 'none' and last_activity_at < now() - interval '14 days';
  get diagnostics slept = row_count;

  delete from public.reminders r
  using public.events e
  where r.source_type = 'event' and r.source_id = e.id
    and e.deleted_at < now() - interval '30 days';
  delete from public.events where deleted_at < now() - interval '30 days';
  get diagnostics n = row_count; removed := removed + n;
  delete from public.items where deleted_at < now() - interval '30 days';
  get diagnostics n = row_count; removed := removed + n;
  delete from public.routines where deleted_at < now() - interval '30 days';
  get diagnostics n = row_count; removed := removed + n;
  delete from public.metric_entries where deleted_at < now() - interval '30 days';
  get diagnostics n = row_count; removed := removed + n;

  return jsonb_build_object('slept', slept, 'removed', removed);
end $$;

revoke execute on function public.run_maintenance() from public, anon, authenticated;
grant execute on function public.run_maintenance() to service_role;
