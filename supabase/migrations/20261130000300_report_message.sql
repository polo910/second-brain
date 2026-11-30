-- "Zgłoś" under an AI answer (spec 12, Google Play rule for generative AI):
-- the user marks one of their assistant messages as off-target or
-- inappropriate. Stored in messages.meta.report, merged into the existing
-- meta (changes, traces, confirm stay). Runs as the user (RLS).

create function public.report_message(p_message_id uuid, p_reason text)
returns void language plpgsql security invoker set search_path = '' as $$
begin
  if p_reason not in ('off_target', 'inappropriate') then
    raise exception 'invalid reason' using errcode = '22023';
  end if;
  update public.messages
  set meta = coalesce(meta, '{}'::jsonb)
             || jsonb_build_object('report', jsonb_build_object('reason', p_reason, 'at', now()))
  where id = p_message_id and role = 'assistant' and user_id = (select auth.uid());
  if not found then
    raise exception 'message not found' using errcode = 'P0002';
  end if;
end $$;

revoke execute on function public.report_message(uuid, text) from public, anon;
grant execute on function public.report_message(uuid, text) to authenticated;
