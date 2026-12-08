-- search_records: the `search` tool (spec 10.2).
begin;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000000b2');

insert into public.items (user_id, kind, title, deleted_at) values
  ('00000000-0000-0000-0000-0000000000a1', 'shopping', 'mleko', null),
  ('00000000-0000-0000-0000-0000000000a1', 'task', 'Zadzwonić do mamy', null),
  ('00000000-0000-0000-0000-0000000000a1', 'task', 'Mleko owsiane (usunięte)', now()),
  ('00000000-0000-0000-0000-0000000000b2', 'shopping', 'mleko', null);
insert into public.routines (user_id, title, schedule_kind, starts_on, interval_days) values
  ('00000000-0000-0000-0000-0000000000a1', 'Mycie włosów', 'interval', current_date, 2);
insert into public.events (user_id, title, date, yearly) values
  ('00000000-0000-0000-0000-0000000000a1', 'Urodziny mamy', '2027-05-12', true);

select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;

do $$
declare
  got text;
begin
  -- declension and missing Polish characters
  select string_agg(source || ':' || title, ',' order by title) into got from public.search_records('mleka');
  if got is distinct from 'items:mleko' then raise exception 'mleka -> %', got; end if;

  select string_agg(source || ':' || title, ',' order by title) into got from public.search_records('wlosy');
  if got is distinct from 'routines:Mycie włosów' then raise exception 'wlosy -> %', got; end if;

  -- a word inside a longer title, across tables
  select string_agg(source, ',' order by source) into got from public.search_records('mama');
  if got is distinct from 'events,items' then raise exception 'mama -> %', got; end if;

  -- table filter
  select string_agg(source, ',') into got from public.search_records('mamy', array['events']);
  if got is distinct from 'events' then raise exception 'filter -> %', got; end if;

  -- nothing for empty or unrelated queries
  if exists (select 1 from public.search_records('   ')) then raise exception 'empty query'; end if;
  if exists (select 1 from public.search_records('samochód')) then raise exception 'unrelated'; end if;
end $$;

rollback;
