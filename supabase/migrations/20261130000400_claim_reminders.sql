-- Server reminders (spec 11, send_reminders): takes due event reminders
-- with `for update skip locked`, so two parallel runs never send the same
-- one. A taken row gets sent_at = now() at once (the claim) and one more
-- attempt; a transient failure puts sent_at back to null, at most 3
-- attempts. Reminders more than 12 h late are closed without sending.
-- Digest rows are handled by daily_digest, not here.

create function public.claim_reminders(p_limit int default 100)
returns table (id uuid, user_id uuid, title text, body text, attempts int)
language sql security definer set search_path = '' as $$
  with due as (
    select r.id, r.fire_at < now() - interval '12 hours' as too_late
    from public.reminders r
    where r.sent_at is null and r.fire_at <= now() and r.attempts < 3
      and r.source_type = 'event'
    order by r.fire_at
    limit p_limit
    for update skip locked
  ),
  taken as (
    update public.reminders r
    set sent_at = now(), attempts = r.attempts + case when due.too_late then 0 else 1 end
    from due
    where r.id = due.id
    returning r.id, r.user_id, r.title, r.body, r.attempts, due.too_late
  )
  select id, user_id, title, body, attempts from taken where not too_late
$$;

revoke execute on function public.claim_reminders(int) from public, anon, authenticated;
grant execute on function public.claim_reminders(int) to service_role;
