-- Indexes (spec 9.2 „Indeksy”): every data table can be filtered by
-- user_id through an index (RLS would scan whole tables otherwise), plus
-- the partial, series and trigram indexes the queries rely on.
begin;

do $$
declare r record;
begin
  for r in
    select c.oid, c.relname, a.attnum
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    join pg_attribute a on a.attrelid = c.oid and a.attname = 'user_id' and not a.attisdropped
    where n.nspname = 'public' and c.relkind = 'r'
  loop
    if not exists (select 1 from pg_index i where i.indrelid = r.oid and i.indkey[0] = r.attnum) then
      raise exception 'table % has no index starting with user_id', r.relname;
    end if;
  end loop;
end $$;

do $$
declare
  want text[][] := array[
    ['items',          '(user_id, due_date) WHERE ((done_at IS NULL) AND (deleted_at IS NULL))'],
    ['routines',       '(user_id, next_due_on) WHERE active'],
    ['events',         '(user_id, date)'],
    ['metric_entries', '(metric_id, recorded_at)'],
    ['messages',       '(user_id, created_at DESC)'],
    ['reminders',      '(fire_at) WHERE (sent_at IS NULL)'],
    ['tiles',          '(refresh_after) WHERE (refresh_after IS NOT NULL)'],
    ['items',          'USING gin ']
  ];
  i int;
begin
  for i in 1 .. array_length(want, 1) loop
    if not exists (
      select 1 from pg_indexes
      where schemaname = 'public' and tablename = want[i][1] and position(want[i][2] in indexdef) > 0
    ) then
      raise exception 'missing index on % %', want[i][1], want[i][2];
    end if;
  end loop;
  -- The trigram index is on the title.
  if not exists (select 1 from pg_indexes where schemaname = 'public' and tablename = 'items'
                 and indexdef ilike '%gin%title%trgm%') then
    raise exception 'missing trigram index on items.title';
  end if;
end $$;

rollback;
