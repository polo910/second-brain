-- "Newer wins" (spec 8.6) compared an edit's time with updated_at, which
-- is the time the server stored the last change. Two edits of one row made
-- offline are sent one after the other: the first is stored with now(),
-- so the second, made a minute later but hours before now(), looked stale
-- and was dropped without an error. The same happened to a tile renamed
-- offline after an item was added to it (the item touches its tile).
--
-- The time of the last edit now has its own column. updated_at stays the
-- time the server stored the row, which is what devices pull by.

do $$
declare t text;
begin
  for t in
    select c.table_name from information_schema.columns c
    where c.table_schema = 'public' and c.column_name = 'updated_at'
    order by c.table_name
  loop
    execute format('alter table public.%I add column edited_at timestamptz', t);
  end loop;
end $$;

create or replace function public.set_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.updated_at is distinct from old.updated_at then
    -- From the app, with the time the edit was made on the phone.
    if new.updated_at < old.edited_at then
      return null; -- someone edited the row later
    end if;
    -- A phone clock that runs ahead must not block later edits.
    new.edited_at := least(new.updated_at, now());
  elsif current_user = 'authenticated' and pg_trigger_depth() = 1 then
    -- The user's own change through a tool of the assistant. Changes made
    -- by other triggers and by scheduled jobs are not edits.
    new.edited_at := now();
  end if;
  new.updated_at := now();
  return new;
end $$;
