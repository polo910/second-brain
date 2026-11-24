-- Schema from spec 9.2: extensions and all data tables.
-- RLS, policies and indexes: 20261124000100_rls.sql
-- Triggers (updated_at, new user): 20261124000200_triggers.sql

create extension if not exists moddatetime schema extensions;
create extension if not exists pg_trgm schema extensions;
create extension if not exists unaccent schema extensions;

create table profiles (
  id uuid primary key references auth.users on delete cascade,
  display_name text,
  locale text not null default 'pl',
  timezone text not null default 'Europe/Warsaw',     -- IANA; app aktualizuje przy zmianie strefy
  theme text not null default 'powder'
    check (theme in ('powder','cool','warm','cute','dark','system')),
  day_rollover time not null default '04:00',          -- początek doby użytkownika
  day_start time not null default '08:00',             -- pobudka
  evening_start time not null default '19:30',
  evening_digest_at time not null default '21:00',
  quiet_from time not null default '22:30',
  quiet_to time not null default '07:30',
  main_block jsonb,                                    -- np. {"label":"zajęcia","days":[1,2,3,4,5],"from":"09:00","to":"16:00"}
  reduce_motion boolean not null default false,
  settings jsonb not null default '{}',                -- haptyka, ukrywanie treści powiadomień itp.
  ai_consent_at timestamptz,                           -- zgoda na przetwarzanie przez dostawcę AI (sekcja 12)
  ai_consent_version text,
  onboarded_at timestamptz,
  last_seen_at timestamptz,                            -- ostatnie otwarcie apki
  next_refresh_at timestamptz,                         -- najbliższe planowe odświeżenie kafelków (UTC)
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table tiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  key text not null,                                   -- today | bare_minimum | shopping | gym | ...
  title text not null,
  icon text not null default 'sparkle',
  tint text not null default 'lavender'
    check (tint in ('blush','lavender','sky','sand','mint','cloud')),
  size text not null default 'medium' check (size in ('small','medium','large')),
  position int not null default 0,
  user_positioned boolean not null default false,      -- true = użytkownik przesunął ręcznie, AI nie zmienia
  pinned text not null default 'none' check (pinned in ('none','top','bottom')),
  attention text not null default 'calm' check (attention in ('calm','nudge','urgent')),
  state text not null default 'active' check (state in ('active','sleeping','archived')),
  blocks jsonb not null default '[]',                  -- tylko układ i źródła danych (4.2)
  status_text text,                                    -- pisze AI (10.4)
  status_valid_until timestamptz,
  next_up jsonb,                                       -- pisze AI (10.4)
  generated_at timestamptz,
  refresh_after timestamptz,                           -- kiedy odświeżyć teksty; null = nie trzeba
  last_activity_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, key)
);

create table items (
  id uuid primary key default gen_random_uuid(),       -- app może nadać własny UUID (zapis offline)
  user_id uuid not null references auth.users on delete cascade,
  tile_id uuid references tiles on delete set null,
  kind text not null check (kind in ('task','idea','shopping','note','inbox')),
  title text not null,
  details text,
  due_date date,                                       -- dzień w strefie użytkownika; null = bez terminu
  due_time time,                                       -- tylko gdy użytkownik podał godzinę
  due_window text check (due_window in ('morning','afternoon','evening','before_main','after_main')),
  estimated_min int,
  priority int not null default 2 check (priority between 1 and 3),  -- 1 wysoki, 2 normalny, 3 kiedyś
  done_at timestamptz,
  resurface_at timestamptz,                            -- kiedy AI ma o tym przypomnieć (pomysły)
  resurface_count int not null default 0,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table routines (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  tile_id uuid references tiles on delete set null,
  title text not null,
  schedule_kind text not null check (schedule_kind in ('fixed','interval','quota')),
  rrule text,                                          -- fixed: podzbiór RFC 5545, np. FREQ=WEEKLY;BYDAY=SA
  starts_on date not null,                             -- backend ustawia „dziś” w strefie użytkownika
  interval_days int,                                   -- interval
  quota_count int,                                     -- quota
  quota_period text not null default 'week',
  time_of_day text,                                    -- morning | afternoon | evening | HH:MM
  is_bare_minimum boolean not null default false,
  active boolean not null default true,
  next_due_on date,                                    -- liczy backend po zapisie i po każdym odhaczeniu
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((schedule_kind = 'fixed' and rrule is not null)
      or (schedule_kind = 'interval' and interval_days >= 1)
      or (schedule_kind = 'quota' and quota_count >= 1))
);

create table routine_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  routine_id uuid not null references routines on delete cascade,
  done_on date not null,                               -- doba użytkownika (wg day_rollover)
  done_at timestamptz not null default now(),
  unique (routine_id, done_on)                         -- podwójne dotknięcie nie tworzy duplikatu
);

create table events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  tile_id uuid references tiles on delete set null,
  title text not null,
  date date not null,
  time time,                                           -- opcjonalna godzina
  yearly boolean not null default false,               -- 29 lutego w roku nieprzestępnym = 28 lutego
  remind_days_before int[] not null default '{7,1,0}', -- 0 = w dniu wydarzenia
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table metrics (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  key text not null,                                   -- np. squat_kg
  label text not null,                                 -- "Przysiad"
  unit text,                                           -- kg, powt., h
  show_forecast boolean not null default false,        -- prognoza na wykresie (10.5)
  updated_at timestamptz not null default now(),
  unique (user_id, key)
);

create table metric_entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  metric_id uuid not null references metrics on delete cascade,
  value numeric not null,
  meta jsonb,                                          -- np. {"sets":5,"reps":5}
  recorded_at timestamptz not null default now(),
  deleted_at timestamptz,
  updated_at timestamptz not null default now()
);

create table pantry_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  name text not null,
  category text check (category in ('dairy','bread','produce','meat','dry','other')),
  quantity text,
  times_added int not null default 1,                  -- 3+ = produkt stały użytkownika
  added_at timestamptz not null default now(),
  estimated_gone_at timestamptz,                       -- szacunek; „pewnie się skończyło” = ta data minęła
  status text not null default 'in_stock' check (status in ('in_stock','gone')),
  updated_at timestamptz not null default now()
);

create table messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  client_msg_id uuid,                                  -- idempotencja żądań (8.5)
  channel text not null default 'chat'
    check (channel in ('chat','onboarding','quick_add','digest')),
  role text not null check (role in ('user','assistant')),
  content text not null,                               -- tekst; ślady narzędzi jako jednolinijkowe dopiski (10.3)
  meta jsonb,                                          -- np. id rzeczy, których dotyczy podsumowanie
  created_at timestamptz not null default now(),
  unique (user_id, client_msg_id, role)
);

create table memory_facts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  fact text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table reminders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  source_type text not null check (source_type in ('event','digest')),
  source_id uuid,
  fire_at timestamptz not null,
  title text not null,
  body text,
  attempts int not null default 0,
  sent_at timestamptz,
  unique nulls not distinct (user_id, source_type, source_id, fire_at)
);

create table push_tokens (
  token text primary key,
  user_id uuid not null references auth.users on delete cascade,
  platform text not null check (platform in ('android','ios')),
  updated_at timestamptz not null default now()
);

create table ai_usage (
  user_id uuid not null references auth.users on delete cascade,
  day date not null,
  model text not null,
  purpose text not null,                               -- chat | quick_add | refresh | digest | photo
  requests int not null default 0,
  input_tokens bigint not null default 0,
  cached_tokens bigint not null default 0,
  output_tokens bigint not null default 0,
  primary key (user_id, day, model, purpose)
);
