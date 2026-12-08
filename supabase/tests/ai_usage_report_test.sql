-- ai_usage_report / ai_usage_top_users: totals, cache share, operator only.
begin;
insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000b1'), ('00000000-0000-0000-0000-0000000000b2');
insert into public.ai_usage (user_id, day, model, purpose, requests, input_tokens, cached_tokens, output_tokens) values
  ('00000000-0000-0000-0000-0000000000b1', '2026-12-01', 'fast', 'chat', 10, 2000, 8000, 500),
  ('00000000-0000-0000-0000-0000000000b2', '2026-12-01', 'fast', 'chat', 30, 6000, 24000, 1500),
  ('00000000-0000-0000-0000-0000000000b2', '2026-12-01', 'strong', 'photo', 2, 4000, 0, 300),
  ('00000000-0000-0000-0000-0000000000b1', '2026-12-03', 'fast', 'refresh', 4, 1000, 0, 200),
  ('00000000-0000-0000-0000-0000000000b1', '2026-11-20', 'fast', 'chat', 99, 1, 1, 1);

set local role service_role;
do $$
declare r record; n int;
begin
  select count(*) into n from public.ai_usage_report('2026-12-01', '2026-12-07');
  assert n = 3, 'three day/model/purpose rows, old day excluded: ' || n;
  select * into r from public.ai_usage_report('2026-12-01', '2026-12-07') where model = 'fast' and purpose = 'chat';
  assert r.users = 2 and r.requests = 40, 'users and requests';
  assert r.input_tokens = 8000 and r.cached_tokens = 32000 and r.output_tokens = 2000, 'tokens';
  assert r.cache_share = 0.800, 'cache share ' || r.cache_share;
  assert r.requests_per_user = 20.00, 'per user';
  assert r.tokens_per_request = 1050, 'per request ' || r.tokens_per_request;
  select * into r from public.ai_usage_report('2026-12-01', '2026-12-07') where purpose = 'photo';
  assert r.cache_share = 0, 'no cache on photos';

  select * into r from public.ai_usage_top_users('2026-12-01', '2026-12-07', 1);
  assert r.user_id = '00000000-0000-0000-0000-0000000000b2' and r.requests = 32 and r.active_days = 1, 'top user';
end $$;
reset role;

-- App users cannot read the operator report.
set local role authenticated;
do $$
begin
  perform public.ai_usage_report('2026-12-01', '2026-12-07');
  raise exception 'authenticated must not run the report';
exception when insufficient_privilege then null;
end $$;
reset role;
rollback;
