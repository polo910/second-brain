-- New ideas get resurface_at = +3 days; other kinds and explicit values stay.
do $$
declare
  u uuid := gen_random_uuid();
  r record;
begin
  insert into auth.users (id) values (u);
  insert into public.items (user_id, kind, title) values (u, 'idea', 'Apka do roślin');
  insert into public.items (user_id, kind, title) values (u, 'task', 'Pranie');
  insert into public.items (user_id, kind, title, resurface_at) values (u, 'idea', 'Własny termin', now() + interval '1 day');
  insert into public.items (user_id, kind, title, resurface_count) values (u, 'idea', 'Już wracał', 2);

  select resurface_at into r from public.items where user_id = u and title = 'Apka do roślin';
  assert r.resurface_at between now() + interval '3 days' - interval '1 minute' and now() + interval '3 days' + interval '1 minute',
    'idea +3 days';
  select resurface_at into r from public.items where user_id = u and title = 'Pranie';
  assert r.resurface_at is null, 'tasks do not resurface';
  select resurface_at into r from public.items where user_id = u and title = 'Własny termin';
  assert r.resurface_at < now() + interval '2 days', 'explicit value kept';
  select resurface_at into r from public.items where user_id = u and title = 'Już wracał';
  assert r.resurface_at is null, 'after two returns it does not come back';
end
$$;
