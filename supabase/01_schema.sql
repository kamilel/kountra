-- =====================================================================
-- Kountra - 1: tables
-- Run in Supabase: SQL Editor -> New query -> paste -> Run.
-- Safe to read top to bottom: every table explains what it holds.
-- =====================================================================

-- ---------------------------------------------------------------------
-- People. Each row belongs to a Supabase Auth login (auth.users).
-- Logins are created by the "admin-users" Edge Function; the username
-- becomes a hidden email: jonas -> jonas@production-tracker.app
-- ---------------------------------------------------------------------
create type public.user_role as enum ('worker', 'admin');

create table public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  username    text not null unique check (username ~ '^[a-z0-9][a-z0-9._-]{2,29}$'),
  full_name   text not null check (char_length(btrim(full_name)) between 1 and 60),
  role        public.user_role not null default 'worker',
  phone       text not null default '' check (char_length(phone) <= 30),
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- Products and their pay rates. Money is always whole CENTS.
-- rate_changes keeps the history; a trigger (02_rules.sql) adds a row
-- whenever a product's rate changes.
-- ---------------------------------------------------------------------
create table public.products (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (char_length(btrim(name)) between 1 and 60),
  rate_cents  integer not null check (rate_cents between 1 and 100000),   -- 0.01 ... 1000.00 EUR
  archived    boolean not null default false,
  created_at  timestamptz not null default now()
);
create unique index products_name_unique on public.products (lower(btrim(name)));

create table public.rate_changes (
  product_id  uuid not null references public.products (id) on delete cascade,
  valid_from  date not null,
  rate_cents  integer not null check (rate_cents between 1 and 100000),
  primary key (product_id, valid_from)
);

-- ---------------------------------------------------------------------
-- Jobs (orders): which products, how many, who works on them.
-- ---------------------------------------------------------------------
create table public.jobs (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (char_length(btrim(name)) between 1 and 60),
  start_date  date not null,
  deadline    date not null,
  status      text not null default 'open' check (status in ('open', 'closed')),
  closed_at   date,
  created_at  timestamptz not null default now(),
  check (deadline >= start_date)
);
create unique index jobs_name_unique on public.jobs (lower(btrim(name)));

create table public.job_items (
  job_id      uuid not null references public.jobs (id) on delete cascade,
  product_id  uuid not null references public.products (id),
  target      integer not null check (target > 0),
  primary key (job_id, product_id)
);

create table public.job_workers (
  job_id      uuid not null references public.jobs (id) on delete cascade,
  worker_id   uuid not null references public.profiles (id),
  primary key (job_id, worker_id)
);

-- ---------------------------------------------------------------------
-- The production log. APPEND-ONLY: rows are never updated or deleted.
--   undo / remove = a reversal row (negative quantity, reverses_id set)
--   correction    = a reversal + a new row (edited_from_id set)
-- Totals are plain SUMs over all rows, so they always add up.
--
--   work_date  = the day the work was DONE (all daily totals use this)
--   logged_at  = when it was typed in (set by the server)
--   created_by = who typed it (the worker, or an admin on their behalf)
--   rate_cents = set by the server from the rate valid on work_date
--   id         = made on the phone, so a re-sent entry is not duplicated
-- ---------------------------------------------------------------------
create table public.entries (
  id              uuid primary key default gen_random_uuid(),
  job_id          uuid not null,
  product_id      uuid not null,
  worker_id       uuid not null references public.profiles (id),
  quantity        integer not null check (quantity <> 0 and abs(quantity) <= 5000),
  rate_cents      integer not null,
  work_date       date not null default ((now() at time zone 'Europe/Vilnius')::date),  -- today in Lithuania
  logged_at       timestamptz not null default now(),
  created_by      uuid references public.profiles (id),
  reverses_id     uuid unique references public.entries (id),  -- unique: reversed at most once
  edited_from_id  uuid references public.entries (id),
  batch_id        uuid,                                        -- "fill from a week" batch
  foreign key (job_id, product_id) references public.job_items (job_id, product_id),
  -- a reversal is the only kind of row with a negative quantity
  check ((reverses_id is null) = (quantity > 0))
);
create index entries_worker_day on public.entries (worker_id, work_date);
create index entries_job_day    on public.entries (job_id, work_date);
create index entries_batch      on public.entries (batch_id) where batch_id is not null;

-- ---------------------------------------------------------------------
-- Calendar: one row per day. Working day = Monday-Friday and not a
-- Lithuanian public holiday (incl. Easter Monday). Used by forecasts.
-- ---------------------------------------------------------------------
create table public.calendar (
  day             date primary key,
  is_working_day  boolean not null,
  holiday         text
);

-- Easter Sunday (Gregorian), Meeus/Jones/Butcher - same as the app.
create function public.easter_sunday(y integer) returns date
language plpgsql immutable as $$
declare a int; b int; c int; d int; e int; f int; g int; h int; i int; k int; l int; m int; mon int; dy int;
begin
  a := y % 19; b := y / 100; c := y % 100; d := b / 4; e := b % 4;
  f := (b + 8) / 25; g := (b - f + 1) / 3; h := (19 * a + b - d - g + 15) % 30;
  i := c / 4; k := c % 4; l := (32 + 2 * e + 2 * i - h - k) % 7; m := (a + 11 * h + 22 * l) / 451;
  mon := (h + l - 7 * m + 114) / 31; dy := ((h + l - 7 * m + 114) % 31) + 1;
  return make_date(y, mon, dy);
end $$;

create function public.fill_calendar(from_year integer, to_year integer) returns void
language plpgsql as $$
declare d date; easter date; name text;
begin
  for d in select generate_series(make_date(from_year, 1, 1), make_date(to_year, 12, 31), interval '1 day')::date loop
    easter := public.easter_sunday(extract(year from d)::int);
    name := case to_char(d, 'MM-DD')
      when '01-01' then 'New Year''s Day'
      when '02-16' then 'Restoration of the State'
      when '03-11' then 'Restoration of Independence'
      when '05-01' then 'Labour Day'
      when '06-24' then 'St. John''s Day'
      when '07-06' then 'Statehood Day'
      when '08-15' then 'Assumption Day'
      when '11-01' then 'All Saints'' Day'
      when '11-02' then 'All Souls'' Day'
      when '12-24' then 'Christmas Eve'
      when '12-25' then 'Christmas Day'
      when '12-26' then 'Second day of Christmas'
      else null end;
    if d = easter then name := 'Easter Sunday'; end if;
    if d = easter + 1 then name := 'Easter Monday'; end if;
    insert into public.calendar (day, is_working_day, holiday)
    values (d, extract(isodow from d) <= 5 and name is null, name)
    on conflict (day) do update set is_working_day = excluded.is_working_day, holiday = excluded.holiday;
  end loop;
end $$;

select public.fill_calendar(2024, 2035);

-- ---------------------------------------------------------------------
-- App-wide settings (exactly one row).
-- payroll_closed_through: last day of the last paid (closed) month.
-- Workers can't log work for days up to and including it.
-- ---------------------------------------------------------------------
create table public.settings (
  id                      boolean primary key default true check (id),
  payroll_closed_through  date
);
insert into public.settings (id) values (true);
