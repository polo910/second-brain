-- Tile matching for `tile_hint` (spec 10.2): normalize the name (lower case,
-- no Polish characters), then look for a tile with that key or title, then
-- for a title with trigram similarity >= 0.5. Runs as the calling user, so
-- RLS limits it to the user's own tiles. Returns null when nothing matches;
-- the backend then creates a tile from a template.

create function public.normalize_name(t text) returns text
language sql immutable parallel safe set search_path = '' as $$
  select btrim(regexp_replace(lower(extensions.unaccent('extensions.unaccent', coalesce(t, ''))),
                              '\s+', ' ', 'g'))
$$;

create function public.match_tile(hint text) returns uuid
language sql stable security invoker set search_path = '' as $$
  with h as (
    select public.normalize_name(hint) as name,
           -- the same name written as a key: "Siłownia domowa" -> silownia_domowa
           btrim(regexp_replace(public.normalize_name(hint), '[^a-z0-9]+', '_', 'g'), '_') as key
  ),
  candidates as (
    select t.id,
           t.state,
           case
             when t.key = h.key then 3
             when public.normalize_name(t.title) = h.name then 2
             else 1
           end as rank,
           extensions.similarity(public.normalize_name(t.title), h.name) as sim
    from public.tiles t, h
    where t.user_id = (select auth.uid())
      and h.name <> ''
  )
  select id from candidates
  where rank > 1 or sim >= 0.5
  -- prefer exact matches, then active tiles, then the most similar title
  order by rank desc, (state = 'active') desc, sim desc
  limit 1
$$;

revoke execute on function public.match_tile(text) from public, anon;
grant execute on function public.match_tile(text) to authenticated, service_role;
