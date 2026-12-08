-- Scheduler for the hosted project (spec 8.2 pt 9). Not a migration: it
-- needs the project URL and the secret key in Supabase Vault, and the
-- pg_cron / pg_net extensions, which the local test Postgres does not have.
--
-- Run once in the SQL editor (or `psql`) after `supabase db push`:
--   1. Vault secrets (Dashboard → Project Settings → Vault, or SQL):
--        select vault.create_secret('https://<ref>.supabase.co', 'project_url');
--        select vault.create_secret('<sb_secret_… key>', 'secret_key');
--   2. This file.
-- Re-running is safe: cron.schedule with the same name replaces the job.

create extension if not exists pg_cron;
create extension if not exists pg_net;

-- POST to an Edge Function with the secret key in `apikey` (the scheduled
-- functions accept only that, spec 8.2).
create or replace function public.call_function(p_name text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  url text := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url');
  key text := (select decrypted_secret from vault.decrypted_secrets where name = 'secret_key');
begin
  perform net.http_post(
    url := url || '/functions/v1/' || p_name,
    headers := jsonb_build_object('Content-Type', 'application/json', 'apikey', key),
    body := '{}'::jsonb,
    timeout_milliseconds := 150000
  );
end $$;

revoke execute on function public.call_function(text) from public, anon, authenticated;

-- Every minute, only when public.due_work() finds something.
select cron.schedule('send_reminders', '* * * * *',
  $$select public.call_function('send_reminders') where public.due_work('send_reminders')$$);
select cron.schedule('daily_digest', '* * * * *',
  $$select public.call_function('daily_digest') where public.due_work('daily_digest')$$);
select cron.schedule('refresh_tiles', '* * * * *',
  $$select public.call_function('refresh_tiles') where public.due_work('refresh_tiles')$$);

-- Once a day at 03:30 UTC (night in Europe).
select cron.schedule('maintenance', '30 3 * * *', $$select public.call_function('maintenance')$$);
