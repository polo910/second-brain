-- claim_digests (spec 8.2 pkt 9, spec 11): due digest rows only, oldest
-- first, at most p_limit, never twice; rows late by over 12 h are closed.
begin;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000d1');
insert into public.reminders (user_id, source_type, fire_at, title, attempts, sent_at) values
  ('00000000-0000-0000-0000-0000000000d1', 'digest', now() - interval '3 minutes', 'oldest', 0, null),
  ('00000000-0000-0000-0000-0000000000d1', 'digest', now() - interval '2 minutes', 'middle', 1, null),
  ('00000000-0000-0000-0000-0000000000d1', 'digest', now() - interval '1 minute', 'newest', 0, null),
  ('00000000-0000-0000-0000-0000000000d1', 'digest', now() + interval '1 hour', 'future', 0, null),
  ('00000000-0000-0000-0000-0000000000d1', 'digest', now() - interval '13 hours', 'too late', 0, null),
  ('00000000-0000-0000-0000-0000000000d1', 'digest', now() - interval '5 minutes', 'gave up', 3, null),
  ('00000000-0000-0000-0000-0000000000d1', 'digest', now() - interval '6 minutes', 'sent', 1, now()),
  ('00000000-0000-0000-0000-0000000000d1', 'event', now() - interval '4 minutes', 'event', 0, null);

set local role service_role;

do $$
declare got text;
begin
  -- The late row is the oldest, so it is taken (and closed) in the first batch.
  select string_agg(r.title, ',' order by r.fire_at) into got
    from public.claim_digests(2) c join public.reminders r on r.id = c.id;
  if got is distinct from 'oldest' then raise exception 'first claim (limit 2): %', got; end if;
  if (select sent_at from public.reminders where title = 'too late') is null then
    raise exception 'late digest should be closed';
  end if;
  if (select attempts from public.reminders where title = 'too late') <> 0 then
    raise exception 'late digest is not an attempt';
  end if;

  select string_agg(r.title, ',' order by r.fire_at) into got
    from public.claim_digests(10) c join public.reminders r on r.id = c.id;
  if got is distinct from 'middle,newest' then raise exception 'second claim: %', got; end if;
  -- Each claim counts as an attempt (read after the claiming statement).
  select string_agg(title || ':' || attempts, ',' order by fire_at) into got
    from public.reminders where title in ('oldest', 'middle', 'newest');
  if got is distinct from 'oldest:1,middle:2,newest:1' then raise exception 'attempts: %', got; end if;

  select string_agg(id::text, ',') into got from public.claim_digests(10);
  if got is not null then raise exception 'third claim: %', got; end if;

  if (select sent_at from public.reminders where title = 'event') is not null then
    raise exception 'event rows belong to send_reminders';
  end if;
  if (select sent_at from public.reminders where title = 'future') is not null then
    raise exception 'future digest was claimed';
  end if;
  if (select sent_at from public.reminders where title = 'gave up') is not null then
    raise exception 'digest after 3 attempts was claimed';
  end if;
end $$;

reset role;
set local role authenticated;
do $$
begin
  perform public.claim_digests(1);
  raise exception 'a user could claim digests';
exception when insufficient_privilege then null;
end $$;

rollback;
