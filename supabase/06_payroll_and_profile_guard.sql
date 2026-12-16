-- =====================================================================
-- Kountra - 6: payroll export, and a guard on your own profile
-- Run once after 01-05 (safe to run again: it replaces what it creates).
--
--   payroll_report(month)   the official pay of a CLOSED month, per
--                           worker, product and rate (the export button)
--   protect_own_profile     an admin can't change their own role or
--                           deactivate themselves, even bypassing the app
-- =====================================================================

-- ---------------------------------------------------------------------
-- Payroll of one closed month: one row per worker, product and rate
-- (a product can have two rates in one month if the rate changed).
--
-- The amounts are plain SUMs over the log, using the rate stored on each
-- entry. Reversals (undo, remove, corrections) are negative entries with
-- the same rate, so they cancel out by themselves; rows that net to zero
-- are left out. Nothing is stored: the number is always recalculated
-- from the history.
--
-- Only admins, and only a month that is already closed (paid), so the
-- exported numbers can't change afterwards for workers' logging.
-- p_month = any day in the month.
-- ---------------------------------------------------------------------
create or replace function public.payroll_report(p_month date)
returns table (
  worker_id     uuid,
  worker_name   text,
  product_name  text,
  rate_cents    integer,
  units         bigint,
  amount_cents  bigint
)
language plpgsql stable security definer set search_path = public as $$
#variable_conflict use_column
declare
  first_day date := date_trunc('month', p_month)::date;
  last_day  date := (date_trunc('month', p_month) + interval '1 month' - interval '1 day')::date;
  closed    date;
begin
  if not is_admin() then raise exception 'notYourEntry'; end if;
  select payroll_closed_through into closed from settings;
  if closed is null or last_day > closed then raise exception 'payrollMonthNotOver'; end if;

  return query
    select e.worker_id,
           p.full_name,
           pr.name,
           e.rate_cents,
           sum(e.quantity)::bigint,
           sum(e.quantity::bigint * e.rate_cents)::bigint
    from entries e
    join profiles p  on p.id  = e.worker_id
    join products pr on pr.id = e.product_id
    where e.work_date between first_day and last_day
    group by e.worker_id, p.full_name, pr.name, e.rate_cents
    having sum(e.quantity) <> 0
    order by p.full_name, e.worker_id, pr.name, e.rate_cents;
end $$;

revoke all on function public.payroll_report(date) from public, anon;
grant execute on function public.payroll_report(date) to authenticated;

-- ---------------------------------------------------------------------
-- Your own profile: no changing your own role, no deactivating yourself.
-- Row security lets admins update every profile, including their own, so
-- until now only the app stopped this. Same rule (and error name) as the
-- app and the admin-users Edge Function: 'cannotChangeSelf'.
-- (The Edge Function works with the server key, where auth.uid() is
-- empty, so it isn't affected; it checks this rule itself.)
-- ---------------------------------------------------------------------
create or replace function public.protect_own_profile() returns trigger
language plpgsql as $$
begin
  if auth.uid() is not null
     and old.id = auth.uid()
     and (new.role is distinct from old.role or new.active is distinct from old.active) then
    raise exception 'cannotChangeSelf';
  end if;
  return new;
end $$;

drop trigger if exists profiles_protect_own on public.profiles;
create trigger profiles_protect_own
before update of role, active on public.profiles
for each row execute function public.protect_own_profile();
