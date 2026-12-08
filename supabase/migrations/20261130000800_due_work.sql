-- Is there work for a scheduled function right now? (spec 8.2 pt 9: the
-- per-minute schedule calls a function only when a query finds something,
-- so idle minutes cost nothing). Used by supabase/cron.sql.

create function public.due_work(p_function text) returns boolean
language sql stable security definer set search_path = '' as $$
  select case p_function
    when 'send_reminders' then exists (
      select 1 from public.reminders
      where source_type = 'event' and sent_at is null and fire_at <= now() and attempts < 3)
    when 'daily_digest' then exists (
      select 1 from public.reminders
      where source_type = 'digest' and sent_at is null and fire_at <= now() and attempts < 3)
    when 'refresh_tiles' then exists (
      select 1 from public.tiles where refresh_after <= now())
      or exists (select 1 from public.profiles where next_refresh_at <= now())
    else false
  end
$$;

revoke execute on function public.due_work(text) from public, anon, authenticated;
