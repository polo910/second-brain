-- Ideas come back (spec 10.5): every new idea gets resurface_at = +3 days.
-- After it shows up in the evening digest the backend moves it to +14 days,
-- after the second time it stays in its tile and does not come back alone
-- (daily_digest, resurface_count). One trigger covers every way an idea is
-- created (chat, quick_add, the app's offline inbox).

create function public.set_idea_resurface() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.kind = 'idea' and new.resurface_at is null and new.resurface_count = 0 and new.done_at is null then
    new.resurface_at := now() + interval '3 days';
  end if;
  return new;
end
$$;

create trigger items_idea_resurface
  before insert on public.items
  for each row execute function public.set_idea_resurface();
