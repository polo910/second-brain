-- Atomic usage counter (spec 12): one row per user, day, model and purpose.
-- Called by Edge Functions with the secret key only.
create function public.record_ai_usage(
  p_user_id uuid, p_model text, p_purpose text,
  p_input bigint, p_cached bigint, p_output bigint
) returns void
language sql security definer set search_path = '' as $$
  insert into public.ai_usage as u
    (user_id, day, model, purpose, requests, input_tokens, cached_tokens, output_tokens)
  values (p_user_id, (now() at time zone 'utc')::date, p_model, p_purpose,
          1, p_input, p_cached, p_output)
  on conflict (user_id, day, model, purpose) do update set
    requests = u.requests + 1,
    input_tokens = u.input_tokens + excluded.input_tokens,
    cached_tokens = u.cached_tokens + excluded.cached_tokens,
    output_tokens = u.output_tokens + excluded.output_tokens;
$$;

revoke execute on function public.record_ai_usage(uuid, text, text, bigint, bigint, bigint)
  from public, anon, authenticated;
grant execute on function public.record_ai_usage(uuid, text, text, bigint, bigint, bigint)
  to service_role;
