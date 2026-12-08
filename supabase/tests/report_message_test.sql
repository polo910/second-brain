-- report_message (spec 12).
begin;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000000b2');
insert into public.messages (id, user_id, role, content, meta) values
  ('30000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a1', 'assistant', 'Gotowe.',
   '{"changes":{"tables":["items"],"undo_ids":[]}}'),
  ('30000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-0000000000a1', 'user', 'hej', null),
  ('30000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-0000000000b2', 'assistant', 'Cudze.', null);

select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;

select public.report_message('30000000-0000-0000-0000-000000000001', 'off_target');

do $$
declare m jsonb;
begin
  select meta into m from public.messages where id = '30000000-0000-0000-0000-000000000001';
  if m -> 'report' ->> 'reason' <> 'off_target' then raise exception 'report not saved: %', m; end if;
  if m -> 'changes' is null then raise exception 'existing meta lost'; end if;

  begin
    perform public.report_message('30000000-0000-0000-0000-000000000003', 'inappropriate');
    raise exception 'reported a foreign message';
  exception when no_data_found then null;
  end;
  begin
    perform public.report_message('30000000-0000-0000-0000-000000000002', 'inappropriate');
    raise exception 'reported a user message';
  exception when no_data_found then null;
  end;
  begin
    perform public.report_message('30000000-0000-0000-0000-000000000001', 'boring');
    raise exception 'accepted an unknown reason';
  exception when invalid_parameter_value then null;
  end;
end $$;

rollback;
