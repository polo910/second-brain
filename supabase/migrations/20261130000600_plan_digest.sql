-- Evening digest times (spec 11, 8.2): each user has the next digest as a
-- `reminders` row (UTC), computed from evening_digest_at in their zone.
-- Planned for new accounts, re-planned when the time or zone changes, and
-- again when someone comes back (last_seen_at) and has no digest pending
-- (e.g. after the 30-day farewell). daily_digest plans the following ones.

create function public.next_digest_at(p_user uuid) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select case when today_at > now() then today_at else tomorrow_at end
  from (
    select ((now() at time zone p.timezone)::date + p.evening_digest_at) at time zone p.timezone as today_at,
           ((now() at time zone p.timezone)::date + 1 + p.evening_digest_at) at time zone p.timezone as tomorrow_at
    from public.profiles p where p.id = p_user
  ) t
$$;

create function public.plan_digest() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  pending boolean;
begin
  select exists (
    select 1 from public.reminders
    where user_id = new.id and source_type = 'digest' and sent_at is null
  ) into pending;
  if tg_op = 'UPDATE'
     and new.evening_digest_at is not distinct from old.evening_digest_at
     and new.timezone is not distinct from old.timezone
     and pending then
    return null; -- only last_seen_at changed and a digest is already planned
  end if;
  delete from public.reminders
  where user_id = new.id and source_type = 'digest' and sent_at is null;
  insert into public.reminders (user_id, source_type, fire_at, title)
  values (new.id, 'digest', public.next_digest_at(new.id), 'Podsumowanie')
  on conflict do nothing;
  return null;
end $$;

revoke execute on function public.next_digest_at(uuid) from public, anon, authenticated;

create trigger plan_digest after insert on public.profiles
  for each row execute function public.plan_digest();
create trigger plan_digest_on_change
  after update of evening_digest_at, timezone, last_seen_at on public.profiles
  for each row execute function public.plan_digest();
