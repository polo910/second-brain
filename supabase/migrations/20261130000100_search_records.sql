-- `search` tool (spec 10.2): finds the user's items, routines and events by
-- trigram similarity on normalized titles, so Polish declension matches
-- ("mleko" / "mleka"). Runs as the calling user (RLS). Up to 10 hits.

create function public.search_records(query text, tables text[] default null)
returns table (source text, id uuid, title text, info jsonb, score real)
language sql stable security invoker set search_path = '' as $$
  with q as (select public.normalize_name(query) as q),
  hits as (
    select 'items' as source, i.id, i.title,
           jsonb_build_object('kind', i.kind, 'due_date', i.due_date, 'done', i.done_at is not null,
                              'tile_id', i.tile_id) as info,
           extensions.word_similarity(q.q, public.normalize_name(i.title)) as score
    from public.items i, q
    where i.deleted_at is null and (tables is null or 'items' = any(tables))
    union all
    select 'routines', r.id, r.title,
           jsonb_build_object('schedule_kind', r.schedule_kind, 'active', r.active,
                              'next_due_on', r.next_due_on, 'tile_id', r.tile_id),
           extensions.word_similarity(q.q, public.normalize_name(r.title))
    from public.routines r, q
    where r.deleted_at is null and (tables is null or 'routines' = any(tables))
    union all
    select 'events', e.id, e.title,
           jsonb_build_object('date', e.date, 'yearly', e.yearly, 'tile_id', e.tile_id),
           extensions.word_similarity(q.q, public.normalize_name(e.title))
    from public.events e, q
    where e.deleted_at is null and (tables is null or 'events' = any(tables))
  )
  select source, id, title, info, score from hits, q
  where q.q <> '' and score >= 0.4
  order by score desc, title
  limit 10
$$;

revoke execute on function public.search_records(text, text[]) from public, anon;
grant execute on function public.search_records(text, text[]) to authenticated, service_role;
