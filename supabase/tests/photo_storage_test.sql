-- Fridge photos bucket (spec 8.2 pkt 10, 12): private bucket `photos`,
-- path `{user_id}/{uuid}.jpg`, access decided by the first path segment.
-- Each account may add, see and remove only files in its own folder.
begin;

do $$
begin
  if (select count(*) from pg_policies
      where schemaname = 'storage' and tablename = 'objects'
        and policyname like 'photos:%') <> 3 then
    raise exception 'photo policies missing (insert, select, delete)';
  end if;
  if exists (select 1 from pg_policies
             where schemaname = 'storage' and tablename = 'objects'
               and cmd = 'UPDATE') then
    raise exception 'photos must not be updatable in place';
  end if;
end $$;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000000b2');
insert into storage.buckets (id, name, public) values ('photos', 'photos', false);
insert into storage.buckets (id, name, public) values ('other', 'other', false);
-- A file of account B, uploaded earlier (by the backend, bypassing RLS).
insert into storage.objects (bucket_id, name)
  values ('photos', '00000000-0000-0000-0000-0000000000b2/b.jpg');

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);

-- Own folder: allowed.
insert into storage.objects (bucket_id, name)
  values ('photos', '00000000-0000-0000-0000-0000000000a1/a.jpg');

do $$
begin
  begin
    insert into storage.objects (bucket_id, name)
      values ('photos', '00000000-0000-0000-0000-0000000000b2/evil.jpg');
    raise exception 'uploaded into another account''s folder';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into storage.objects (bucket_id, name)
      values ('photos', 'a.jpg');
    raise exception 'uploaded outside any folder';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into storage.objects (bucket_id, name)
      values ('other', '00000000-0000-0000-0000-0000000000a1/a.jpg');
    raise exception 'uploaded into another bucket';
  exception when insufficient_privilege then null;
  end;

  if (select array_agg(name) from storage.objects)
     is distinct from array['00000000-0000-0000-0000-0000000000a1/a.jpg'] then
    raise exception 'A sees: %', (select array_agg(name) from storage.objects);
  end if;

  delete from storage.objects where name like '00000000-0000-0000-0000-0000000000b2/%';
end $$;

-- B: still has its file, cannot see A's, can remove only its own.
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}', true);
do $$
begin
  if (select array_agg(name) from storage.objects)
     is distinct from array['00000000-0000-0000-0000-0000000000b2/b.jpg'] then
    raise exception 'B sees: % (A deleted B''s file?)', (select array_agg(name) from storage.objects);
  end if;
  delete from storage.objects;
  if exists (select 1 from storage.objects) then
    raise exception 'B cannot delete own file';
  end if;
end $$;

-- Signed out: nothing.
reset role;
set local role anon;
select set_config('request.jwt.claims', '', true);
do $$
begin
  if exists (select 1 from storage.objects) then
    raise exception 'anon sees photos';
  end if;
end $$;

reset role;
do $$
begin
  if (select count(*) from storage.objects) <> 1 then
    raise exception 'expected only A''s file left, got %', (select count(*) from storage.objects);
  end if;
end $$;

rollback;
