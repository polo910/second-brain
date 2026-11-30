-- Evening digests due now (spec 11, daily_digest): same claim as
-- claim_reminders, for `digest` rows. The digest text is written when it
-- is sent, so these rows carry only the time.

create function public.claim_digests(p_limit int default 20)
returns table (id uuid, user_id uuid, fire_at timestamptz)
language sql security definer set search_path = '' as $$
  with due as (
    select r.id, r.fire_at < now() - interval '12 hours' as too_late
    from public.reminders r
    where r.sent_at is null and r.fire_at <= now() and r.attempts < 3
      and r.source_type = 'digest'
    order by r.fire_at
    limit p_limit
    for update skip locked
  ),
  taken as (
    update public.reminders r
    set sent_at = now(), attempts = r.attempts + case when due.too_late then 0 else 1 end
    from due
    where r.id = due.id
    returning r.id, r.user_id, r.fire_at, due.too_late
  )
  select id, user_id, fire_at from taken where not too_late
$$;

revoke execute on function public.claim_digests(int) from public, anon, authenticated;
grant execute on function public.claim_digests(int) to service_role;
