-- claim_reminders (spec 11).
begin;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000a1');
insert into public.reminders (id, user_id, source_type, fire_at, title, attempts, sent_at) values
  ('40000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', 'event', now() - interval '1 minute', 'due', 0, null),
  ('40000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1', 'event', now() + interval '1 hour', 'future', 0, null),
  ('40000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000a1', 'event', now() - interval '13 hours', 'too late', 0, null),
  ('40000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-0000000000a1', 'event', now() - interval '5 minutes', 'gave up', 3, null),
  ('40000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-0000000000a1', 'event', now() - interval '6 minutes', 'sent', 1, now()),
  ('40000000-0000-0000-0000-000000000006', '00000000-0000-0000-0000-0000000000a1', 'digest', now() - interval '1 minute', 'digest', 0, null);

set local role service_role;

do $$
declare got text;
begin
  select string_agg(title || ':' || attempts, ',') into got from public.claim_reminders(10);
  if got is distinct from 'due:1' then raise exception 'first claim: %', got; end if;
  -- Claimed rows are not taken again; the late one was closed unsent.
  select string_agg(title, ',') into got from public.claim_reminders(10);
  if got is not null then raise exception 'second claim: %', got; end if;
  if (select sent_at from public.reminders where title = 'too late') is null then
    raise exception 'late reminder should be closed';
  end if;
  if (select attempts from public.reminders where title = 'too late') <> 0 then
    raise exception 'late reminder is not an attempt';
  end if;
  if (select sent_at from public.reminders where title = 'digest') is not null then
    raise exception 'digest rows belong to daily_digest';
  end if;
end $$;

reset role;
set local role authenticated;
do $$
begin
  perform public.claim_reminders(1);
  raise exception 'a user could claim reminders';
exception when insufficient_privilege then null;
end $$;

rollback;
