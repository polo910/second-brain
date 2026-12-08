-- match_tile for one given user (8.2 pkt 7): maintenance sorts `inbox`
-- entries with the secret key, where auth.uid() is null. Same rules as
-- match_tile, which now delegates here. Security invoker, so an
-- authenticated caller still sees only their own tiles through RLS whatever
-- p_user they pass.

create function public.match_tile_for(p_user uuid, hint text) returns uuid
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
    where t.user_id = p_user
      and h.name <> ''
  )
  select id from candidates
  where rank > 1 or sim >= 0.5
  -- prefer exact matches, then active tiles, then the most similar title
  order by rank desc, (state = 'active') desc, sim desc
  limit 1
$$;

revoke execute on function public.match_tile_for(uuid, text) from public, anon;
grant execute on function public.match_tile_for(uuid, text) to authenticated, service_role;

create or replace function public.match_tile(hint text) returns uuid
language sql stable security invoker set search_path = '' as $$
  select public.match_tile_for((select auth.uid()), hint)
$$;
