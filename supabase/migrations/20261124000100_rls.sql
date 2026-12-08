-- Row Level Security (spec 9.2): every table is visible and writable only
-- by its owner. Policies use `to authenticated` and `(select auth.uid())`
-- so the function is evaluated once per query, not once per row.

-- Tables the user reads and writes.
do $$
declare t text;
begin
  foreach t in array array['tiles','items','routines','routine_logs','events',
    'metrics','metric_entries','pantry_items','messages','memory_facts',
    'push_tokens'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format(
      'create policy own_rows on public.%I for all to authenticated '
      'using ((select auth.uid()) = user_id) '
      'with check ((select auth.uid()) = user_id)', t);
  end loop;
end $$;

-- profiles: the key is id, not user_id.
alter table public.profiles enable row level security;
create policy own_rows on public.profiles for all to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- Exceptions: ai_usage and reminders are read-only for the user; the
-- backend writes them with the secret key (service_role bypasses RLS).
do $$
declare t text;
begin
  foreach t in array array['ai_usage','reminders'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format(
      'create policy own_rows_read on public.%I for select to authenticated '
      'using ((select auth.uid()) = user_id)', t);
  end loop;
end $$;

-- Indexes. (user_id) on every table so policies do not scan whole tables;
-- tables whose primary key or unique constraint already starts with
-- user_id (tiles, metrics, messages, reminders, ai_usage, profiles) are
-- covered by it.
create index items_user_id_idx on public.items (user_id);
create index routines_user_id_idx on public.routines (user_id);
create index routine_logs_user_id_idx on public.routine_logs (user_id);
create index events_user_id_idx on public.events (user_id);
create index metric_entries_user_id_idx on public.metric_entries (user_id);
create index pantry_items_user_id_idx on public.pantry_items (user_id);
create index memory_facts_user_id_idx on public.memory_facts (user_id);
create index push_tokens_user_id_idx on public.push_tokens (user_id);

create index items_open_due_idx on public.items (user_id, due_date)
  where done_at is null and deleted_at is null;
create index routines_due_idx on public.routines (user_id, next_due_on)
  where active;
create index events_date_idx on public.events (user_id, date);
create index metric_entries_series_idx on public.metric_entries (metric_id, recorded_at);
create index messages_recent_idx on public.messages (user_id, created_at desc);
create index reminders_pending_idx on public.reminders (fire_at) where sent_at is null;
create index tiles_refresh_idx on public.tiles (refresh_after) where refresh_after is not null;
create index items_title_trgm_idx on public.items
  using gin (title extensions.gin_trgm_ops);
