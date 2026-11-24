-- Realtime (spec 8.1): Postgres Changes on the data tables the app keeps
-- locally. The app subscribes with a filter user_id=eq.<uid> (profiles:
-- id=eq.<uid>); RLS still decides which rows a subscriber may receive.
alter publication supabase_realtime add table
  public.profiles,
  public.tiles,
  public.items,
  public.routines,
  public.routine_logs,
  public.events,
  public.metrics,
  public.metric_entries,
  public.pantry_items;
