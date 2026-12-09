-- Conflicts (spec 8.6): the newer updated_at wins also on the server.
-- An offline edit sent late carries the time it was made (`updated_at` set
-- by the app); when the row changed on the server after that, the stale
-- update is skipped. Every applied update still gets updated_at = now(),
-- so pulls by updated_at see it. Updates that do not touch updated_at
-- (Edge Functions, SQL) behave as before.
create function public.set_updated_at() returns trigger
language plpgsql as $$
begin
  if new.updated_at is distinct from old.updated_at and new.updated_at < old.updated_at then
    return null;
  end if;
  new.updated_at := now();
  return new;
end $$;

do $$
declare t text;
begin
  for t in
    select table_name from information_schema.columns
    where table_schema = 'public' and column_name = 'updated_at'
    order by table_name
  loop
    execute format('drop trigger set_updated_at on public.%I', t);
    execute format(
      'create trigger set_updated_at before update on public.%I '
      'for each row execute function public.set_updated_at()', t);
  end loop;
end $$;
