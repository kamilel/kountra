-- =====================================================================
-- Checks for 06_payroll_and_profile_guard.sql, on the demo data (04).
-- Run in Supabase: SQL Editor -> New query -> paste -> Run.
-- Everything runs inside a transaction that is ROLLED BACK at the end,
-- so nothing is changed. A failed check stops with "FAILED: ...";
-- if all pass, the last line says so.
--
-- How it pretends to be a user: Supabase reads the signed-in user from
-- request.jwt.claims, and 'authenticated' is the role every signed-in
-- user has, so row security and auth.uid() work exactly as in the app.
-- =====================================================================
begin;

-- What the payroll of the last closed month SHOULD be, worked out
-- directly from the log (as the database owner, no security in the way).
create temp table expected on commit drop as
select e.worker_id, sum(e.quantity::bigint * e.rate_cents) as amount_cents, sum(e.quantity) as units
from public.entries e, public.settings s
where e.work_date between date_trunc('month', s.payroll_closed_through)::date and s.payroll_closed_through
group by e.worker_id
having sum(e.quantity) <> 0;
grant select on expected to authenticated;

-- ---------------------------------------------------------------------
-- As the ADMIN
-- ---------------------------------------------------------------------
select set_config('request.jwt.claims',
  (select json_build_object('sub', id, 'role', 'authenticated')::text from public.profiles where username = 'admin'), true);
set local role authenticated;

do $$
declare
  closed date := (select payroll_closed_through from public.settings);
  got_total bigint;
  want_total bigint;
  mismatches int;
begin
  if closed is null then raise exception 'FAILED: no closed month in the demo data (run 04_demo_data.sql)'; end if;

  -- 1. The export adds up to the log, worker by worker.
  select count(*) into mismatches
  from (select worker_id, sum(amount_cents) as amount_cents, sum(units) as units
        from public.payroll_report(closed) group by worker_id) r
  full join expected x using (worker_id)
  where r.amount_cents is distinct from x.amount_cents or r.units is distinct from x.units;
  if mismatches <> 0 then raise exception 'FAILED: export differs from the log for % worker(s)', mismatches; end if;

  select sum(amount_cents) into got_total from public.payroll_report(closed);
  select sum(amount_cents) into want_total from expected;
  if got_total is distinct from want_total then
    raise exception 'FAILED: total % <> expected %', got_total, want_total;
  end if;
  raise notice 'ok: export of % matches the log (% cents)', to_char(closed, 'YYYY-MM'), got_total;

  -- 2. Any day of the month gives the same month.
  if (select sum(amount_cents) from public.payroll_report(date_trunc('month', closed)::date)) is distinct from got_total then
    raise exception 'FAILED: first day of the month gives a different result';
  end if;
  raise notice 'ok: any day in the month selects the whole month';

  -- 3. A month that is not closed yet can't be exported.
  begin
    perform public.payroll_report(public.today_lt());
    raise exception 'FAILED: an open month was exported';
  exception when others then
    if sqlerrm <> 'payrollMonthNotOver' then raise exception 'FAILED: open month gave "%"', sqlerrm; end if;
  end;
  raise notice 'ok: an open month is refused';

  -- 4. An admin can't change their own role or deactivate themselves...
  begin
    update public.profiles set role = 'worker' where id = auth.uid();
    raise exception 'FAILED: admin changed their own role';
  exception when others then
    if sqlerrm <> 'cannotChangeSelf' then raise exception 'FAILED: own role change gave "%"', sqlerrm; end if;
  end;
  begin
    update public.profiles set active = false where id = auth.uid();
    raise exception 'FAILED: admin deactivated themselves';
  exception when others then
    if sqlerrm <> 'cannotChangeSelf' then raise exception 'FAILED: self-deactivation gave "%"', sqlerrm; end if;
  end;
  raise notice 'ok: own role and active status are protected';

  -- 5. ...but can still edit their own name and phone, and other people's role.
  update public.profiles set phone = '+37060000000' where id = auth.uid();
  update public.profiles set role = 'admin' where username = 'jonas';
  if (select role from public.profiles where username = 'jonas') <> 'admin' then
    raise exception 'FAILED: admin could not change another person''s role';
  end if;
  update public.profiles set role = 'worker' where username = 'jonas';
  raise notice 'ok: other edits still work';
end $$;

-- ---------------------------------------------------------------------
-- As a WORKER (jonas)
-- ---------------------------------------------------------------------
reset role;
select set_config('request.jwt.claims',
  (select json_build_object('sub', id, 'role', 'authenticated')::text from public.profiles where username = 'jonas'), true);
set local role authenticated;

do $$
begin
  -- 6. Workers can't export payroll (not even their own row).
  begin
    perform public.payroll_report((select payroll_closed_through from public.settings));
    raise exception 'FAILED: a worker exported payroll';
  exception when others then
    if sqlerrm <> 'notYourEntry' then raise exception 'FAILED: worker export gave "%"', sqlerrm; end if;
  end;
  raise notice 'ok: workers are refused';
end $$;

select 'All payroll and profile checks passed' as result;
rollback;
