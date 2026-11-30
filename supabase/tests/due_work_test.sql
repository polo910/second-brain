-- due_work (spec 8.2).
begin;

-- Clean slate inside this transaction.
delete from public.reminders;
update public.tiles set refresh_after = null;
update public.profiles set next_refresh_at = null;

do $$
begin
  if public.due_work('send_reminders') or public.due_work('daily_digest') or public.due_work('refresh_tiles') then
    raise exception 'work found in an empty database';
  end if;
  if public.due_work('anything_else') then raise exception 'unknown function has work'; end if;
end $$;

insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000a1');
-- The new account got a digest planned for later: still no work now.
do $$
begin
  if public.due_work('daily_digest') then raise exception 'future digest counted'; end if;
end $$;

insert into public.reminders (user_id, source_type, source_id, fire_at, title) values
  ('00000000-0000-0000-0000-0000000000a1', 'event', gen_random_uuid(), now() - interval '1 minute', 'x');
update public.reminders set fire_at = now() - interval '1 minute'
  where source_type = 'digest' and user_id = '00000000-0000-0000-0000-0000000000a1';
update public.tiles set refresh_after = now() - interval '1 second' where key = 'today';

do $$
begin
  if not public.due_work('send_reminders') then raise exception 'event reminder missed'; end if;
  if not public.due_work('daily_digest') then raise exception 'digest missed'; end if;
  if not public.due_work('refresh_tiles') then raise exception 'tile refresh missed'; end if;
end $$;

-- Given up after 3 attempts: no work.
update public.reminders set attempts = 3 where source_type = 'event';
do $$
begin
  if public.due_work('send_reminders') then raise exception 'exhausted reminder counted'; end if;
end $$;

rollback;
