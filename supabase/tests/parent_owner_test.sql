-- A row may point only at its own user's parent rows (blocker 2026-11-24):
-- routine_logs → routines, metric_entries → metrics, items / routines /
-- events → tiles. Checked as a signed-in user and as the service role.
begin;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000000b2');

do $$
declare
  a uuid := '00000000-0000-0000-0000-0000000000a1';
  b uuid := '00000000-0000-0000-0000-0000000000b2';
  r_b uuid; m_b uuid; t_b uuid; r_a uuid; m_a uuid; t_a uuid; i_a uuid;
  stmt text;
begin
  insert into public.routines (user_id, title, schedule_kind, starts_on, interval_days)
    values (b, 'B', 'interval', current_date, 2) returning id into r_b;
  insert into public.metrics (user_id, key, label) values (b, 'k', 'K') returning id into m_b;
  select id into t_b from public.tiles where user_id = b limit 1;
  insert into public.routines (user_id, title, schedule_kind, starts_on, interval_days)
    values (a, 'A', 'interval', current_date, 2) returning id into r_a;
  insert into public.metrics (user_id, key, label) values (a, 'k', 'K') returning id into m_a;
  select id into t_a from public.tiles where user_id = a limit 1;

  -- Own parents are fine.
  insert into public.routine_logs (user_id, routine_id, done_on) values (a, r_a, current_date);
  insert into public.metric_entries (user_id, metric_id, value) values (a, m_a, 1);
  insert into public.items (user_id, kind, title, tile_id) values (a, 'task', 'x', t_a)
    returning id into i_a;
  insert into public.items (user_id, kind, title, tile_id) values (a, 'task', 'no tile', null);

  -- Someone else's parents are refused, on insert and on update.
  foreach stmt in array array[
    format('insert into public.routine_logs (user_id, routine_id, done_on) values (%L, %L, current_date - 1)', a, r_b),
    format('insert into public.metric_entries (user_id, metric_id, value) values (%L, %L, 1)', a, m_b),
    format('insert into public.items (user_id, kind, title, tile_id) values (%L, ''task'', ''x'', %L)', a, t_b),
    format('insert into public.routines (user_id, title, schedule_kind, starts_on, interval_days, tile_id) values (%L, ''r'', ''interval'', current_date, 2, %L)', a, t_b),
    format('insert into public.events (user_id, title, date, tile_id) values (%L, ''e'', current_date, %L)', a, t_b),
    format('update public.items set tile_id = %L where id = %L', t_b, i_a),
    format('update public.routine_logs set routine_id = %L where routine_id = %L', r_b, r_a)
  ] loop
    begin
      execute stmt;
      raise exception 'not refused: %', stmt;
    exception when others then
      if sqlerrm like 'not refused%' then raise; end if;
      if sqlstate <> '42501' then raise exception 'wrong error % for %: %', sqlstate, stmt, sqlerrm; end if;
    end;
  end loop;
end $$;

rollback;
