-- Triggers (spec 9.2).

-- updated_at on every table that has the column (needed for sync, 8.6).
do $$
declare t text;
begin
  for t in
    select table_name from information_schema.columns
    where table_schema = 'public' and column_name = 'updated_at'
    order by table_name
  loop
    execute format(
      'create trigger set_updated_at before update on public.%I '
      'for each row execute function extensions.moddatetime(updated_at)', t);
  end loop;
end $$;

-- Profile and the two fixed tiles are created with the account.
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id) values (new.id);
  insert into public.tiles (user_id, key, title, icon, tint, pinned, blocks) values
    (new.id, 'today', 'Na dziś', 'sun', 'sky', 'top',
     '[{"type":"status"},{"type":"progress","variant":"bar","source":{"kind":"today"}},{"type":"checklist","source":{"kind":"today"}}]'),
    (new.id, 'bare_minimum', 'Bare minimum', 'drop', 'mint', 'bottom',
     '[{"type":"progress","variant":"bar","source":{"kind":"routines","scope":"bare_minimum"}},{"type":"checklist","source":{"kind":"routines","scope":"bare_minimum"}}]');
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();
