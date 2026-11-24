-- record_ai_usage: counts add up; users cannot call it.
begin;
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000a1');

set local role service_role;
select public.record_ai_usage('00000000-0000-0000-0000-0000000000a1', 'm', 'chat', 100, 40, 10);
select public.record_ai_usage('00000000-0000-0000-0000-0000000000a1', 'm', 'chat', 50, 0, 5);
reset role;

do $$
declare r public.ai_usage;
begin
  select * into r from public.ai_usage;
  if r.requests <> 2 or r.input_tokens <> 150 or r.cached_tokens <> 40
     or r.output_tokens <> 15 then
    raise exception 'wrong totals: %', row_to_json(r);
  end if;
end $$;

set local role authenticated;
do $$
begin
  perform public.record_ai_usage('00000000-0000-0000-0000-0000000000a1', 'm', 'chat', 1, 0, 1);
  raise exception 'user could inflate or fake usage';
exception when insufficient_privilege then null;
end $$;
reset role;
rollback;
