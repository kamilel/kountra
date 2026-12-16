-- =====================================================================
-- Kountra - 2: business rules inside the database
-- Safe to run again (e.g. after an update): it replaces the rules.
-- The same rules as the app (lib/domain/entry_rules.dart and
-- CalculationEngine._checkCanLog), enforced here so they hold even if someone
-- bypasses the app. Errors are raised with the app's RuleViolation names
-- as the message (e.g. 'payrollClosed'), so the app can show its own text.
-- =====================================================================

-- Today's date IN LITHUANIA. The database clock runs on UTC, so between
-- midnight and 02:00/03:00 Lithuanian time the plain current date would still
-- say "yesterday" (and reject today's work as a future day).
create or replace function public.today_lt() returns date
language sql stable as $$
  select (now() at time zone 'Europe/Vilnius')::date
$$;

-- Is the signed-in user an active admin?
-- (SECURITY DEFINER: reads profiles without being limited by row security.)
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'admin' and active)
$$;

-- The pay rate valid on a given day (same rule as rateOn() in the app):
-- the latest change on or before that day; before any change, the first one.
create or replace function public.rate_on(p_product uuid, p_day date) returns integer
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select rate_cents from rate_changes where product_id = p_product and valid_from <= p_day
      order by valid_from desc limit 1),
    (select rate_cents from rate_changes where product_id = p_product order by valid_from limit 1),
    (select rate_cents from products where id = p_product))
$$;

-- ---------------------------------------------------------------------
-- Rate history: every new product / rate change is recorded for today.
-- ---------------------------------------------------------------------
create or replace function public.record_rate_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.rate_cents is distinct from old.rate_cents then
    insert into rate_changes (product_id, valid_from, rate_cents)
    values (new.id, today_lt(), new.rate_cents)
    on conflict (product_id, valid_from) do update set rate_cents = excluded.rate_cents;
  end if;
  return new;
end $$;

drop trigger if exists products_rate_history on public.products;
create trigger products_rate_history
after insert or update of rate_cents on public.products
for each row execute function public.record_rate_change();

-- ---------------------------------------------------------------------
-- Closing / reopening a job keeps closed_at in step.
-- ---------------------------------------------------------------------
create or replace function public.job_status_dates() returns trigger
language plpgsql as $$
begin
  if new.status = 'closed' and old.status is distinct from 'closed' then new.closed_at := today_lt(); end if;
  if new.status = 'open' then new.closed_at := null; end if;
  return new;
end $$;

drop trigger if exists jobs_status_dates on public.jobs;
create trigger jobs_status_dates
before update of status on public.jobs
for each row execute function public.job_status_dates();

-- ---------------------------------------------------------------------
-- Every new entry passes through here.
-- ---------------------------------------------------------------------
create or replace function public.check_new_entry() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  me        uuid := auth.uid();
  -- no signed-in user = the SQL editor / server code (seeding): treated as admin
  by_admin  boolean := auth.uid() is null or is_admin();
  job       jobs%rowtype;
  original  entries%rowtype;
  closed    date;
begin
  -- The server's clock, not the phone's. (Only server-side code - e.g. loading
  -- demo history - may give its own time.)
  if me is not null then new.logged_at := now(); end if;
  new.created_by := coalesce(me, new.created_by, new.worker_id);

  -- ---------- a reversal: undo, remove, or the first half of a correction ----------
  if new.reverses_id is not null then
    select * into original from entries where id = new.reverses_id;
    if not found then raise exception 'notFound'; end if;
    if original.reverses_id is not null
       or exists (select 1 from entries where reverses_id = original.id) then
      raise exception 'alreadyCorrected';   -- a reversal can't be reversed; an entry is reversed once
    end if;
    -- A reversal mirrors the original exactly, so it cancels it on the same day at the same rate.
    new.job_id := original.job_id;  new.product_id := original.product_id;
    new.worker_id := original.worker_id;  new.quantity := -original.quantity;
    new.rate_cents := original.rate_cents;  new.work_date := original.work_date;
    new.edited_from_id := null;
    if not by_admin then
      -- Workers: only their own entry, right after logging it (Undo).
      if original.created_by is distinct from me then raise exception 'notYourEntry'; end if;
      if now() - original.logged_at > interval '2 minutes' then raise exception 'tooOldToChange'; end if;
    end if;
    return new;
  end if;

  -- ---------- a corrected entry (second half of an admin correction) ----------
  if new.edited_from_id is not null then
    if not by_admin then raise exception 'notYourEntry'; end if;
    select * into original from entries where id = new.edited_from_id;
    if not found then raise exception 'notFound'; end if;
    if not exists (select 1 from entries where reverses_id = original.id) then
      raise exception 'notFound';   -- the original must be reversed first
    end if;
    new.job_id := original.job_id;  new.product_id := original.product_id;
    new.worker_id := original.worker_id;  new.work_date := original.work_date;
    new.rate_cents := original.rate_cents;   -- the original rate still applies
    return new;
  end if;

  -- ---------- normal logging (by hand, fill from a week, or admin on a worker's behalf) ----------
  select * into job from jobs where id = new.job_id;
  if not found then raise exception 'notFound'; end if;
  if not by_admin and new.worker_id <> me then raise exception 'notYourEntry'; end if;
  if not exists (select 1 from job_workers where job_id = new.job_id and worker_id = new.worker_id) then
    raise exception 'notAssigned';
  end if;
  if job.status <> 'open' and not by_admin then raise exception 'jobClosed'; end if;
  if new.work_date > today_lt() then raise exception 'workDateInFuture'; end if;
  if new.work_date < job.start_date then raise exception 'workDateBeforeJobStart'; end if;
  select payroll_closed_through into closed from settings;
  if not by_admin and closed is not null and new.work_date <= closed then
    raise exception 'payrollClosed';
  end if;
  new.rate_cents := rate_on(new.product_id, new.work_date);  -- the server decides the rate
  return new;
end $$;

drop trigger if exists entries_check_new on public.entries;
create trigger entries_check_new
before insert on public.entries
for each row execute function public.check_new_entry();

-- The log is append-only: no changes, no deletions, for anyone.
create or replace function public.entries_append_only() returns trigger
language plpgsql as $$
begin
  raise exception 'appendOnly';
end $$;

drop trigger if exists entries_no_update_delete on public.entries;
create trigger entries_no_update_delete
before update or delete on public.entries
for each row execute function public.entries_append_only();

-- ---------------------------------------------------------------------
-- Payroll: close the next month (only an admin, only a month that ended).
-- Called from the app as an RPC: supabase.rpc('close_next_payroll_month').
-- ---------------------------------------------------------------------
create or replace function public.close_next_payroll_month() returns date
language plpgsql security definer set search_path = public as $$
declare
  closed date;
  first_day date;
  last_day date;
begin
  if not is_admin() then raise exception 'notYourEntry'; end if;
  select payroll_closed_through into closed from settings;
  first_day := coalesce(closed + 1, (date_trunc('month', today_lt()) - interval '1 month')::date);
  last_day  := (date_trunc('month', first_day) + interval '1 month' - interval '1 day')::date;
  if last_day >= today_lt() then raise exception 'payrollMonthNotOver'; end if;
  update settings set payroll_closed_through = last_day;
  return last_day;
end $$;

-- "Today" for new entries = today in Lithuania (the column default).
alter table public.entries alter column work_date set default public.today_lt();
