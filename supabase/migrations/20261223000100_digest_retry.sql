-- After three failed attempts a digest stays unsent for good
-- (claim_digests takes attempts < 3), but plan_digest still counted it as
-- pending, so no digest was ever planned again. Such a row no longer
-- counts. (daily_digest also closes it and plans the next one itself.)
create or replace function public.plan_digest() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  pending boolean;
begin
  select exists (
    select 1 from public.reminders
    where user_id = new.id and source_type = 'digest' and sent_at is null
      and attempts < 3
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
