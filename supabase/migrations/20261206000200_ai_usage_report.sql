-- Cost review (spec 12): what AI use looks like per day, model and
-- purpose, and who uses the most. Only for the operator (secret key /
-- SQL editor), never for app users. `input_tokens` excludes cache reads,
-- so the prompt size is input + cached and the cache share is
-- cached / (input + cached).

create function public.ai_usage_report(p_from date, p_to date)
returns table (
  day date,
  model text,
  purpose text,
  users bigint,
  requests bigint,
  input_tokens bigint,
  cached_tokens bigint,
  output_tokens bigint,
  cache_share numeric,
  requests_per_user numeric,
  tokens_per_request numeric
)
language sql stable security definer set search_path = '' as $$
  select
    u.day, u.model, u.purpose,
    count(distinct u.user_id),
    sum(u.requests)::bigint,
    sum(u.input_tokens)::bigint,
    sum(u.cached_tokens)::bigint,
    sum(u.output_tokens)::bigint,
    round(sum(u.cached_tokens)::numeric / nullif(sum(u.input_tokens + u.cached_tokens), 0), 3),
    round(sum(u.requests)::numeric / count(distinct u.user_id), 2),
    round(sum(u.input_tokens + u.cached_tokens + u.output_tokens)::numeric / nullif(sum(u.requests), 0), 0)
  from public.ai_usage u
  where u.day between p_from and p_to
  group by u.day, u.model, u.purpose
  order by u.day, u.model, u.purpose;
$$;

create function public.ai_usage_top_users(p_from date, p_to date, p_limit int default 10)
returns table (
  user_id uuid,
  active_days bigint,
  requests bigint,
  input_tokens bigint,
  cached_tokens bigint,
  output_tokens bigint
)
language sql stable security definer set search_path = '' as $$
  select u.user_id, count(distinct u.day), sum(u.requests)::bigint,
         sum(u.input_tokens)::bigint, sum(u.cached_tokens)::bigint, sum(u.output_tokens)::bigint
  from public.ai_usage u
  where u.day between p_from and p_to
  group by u.user_id
  order by sum(u.input_tokens + u.cached_tokens + u.output_tokens) desc
  limit greatest(1, least(p_limit, 100));
$$;

revoke execute on function public.ai_usage_report(date, date) from public, anon, authenticated;
revoke execute on function public.ai_usage_top_users(date, date, int) from public, anon, authenticated;
grant execute on function public.ai_usage_report(date, date) to service_role;
grant execute on function public.ai_usage_top_users(date, date, int) to service_role;
