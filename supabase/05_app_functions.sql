-- =====================================================================
-- Kountra - 5: functions the app calls, and live updates
-- Run once after 01-04 (safe to run again: it replaces the functions).
--
--   team_production()      job progress for workers (totals only, no names)
--   entry_author_names()   who typed in a worker's entries (e.g. an admin)
--   save_job(...)          create / edit a job in ONE transaction
--   live updates           the app reloads when these tables change
-- =====================================================================

-- ---------------------------------------------------------------------
-- A worker may read only their OWN entries (03_security.sql). But a job's
-- progress bar needs everyone's units. This returns just the TOTALS that
-- other workers made, per job and product, for the jobs the caller is
-- assigned to - no names, no days, no money.
-- ---------------------------------------------------------------------
create or replace function public.team_production()
returns table (job_id uuid, product_id uuid, units bigint)
language sql stable security definer set search_path = public as $$
  select e.job_id, e.product_id, sum(e.quantity)
  from entries e
  join job_workers mine on mine.job_id = e.job_id and mine.worker_id = auth.uid()
  where e.worker_id <> auth.uid()
  group by e.job_id, e.product_id
  having sum(e.quantity) <> 0
$$;

-- ---------------------------------------------------------------------
-- Names of the people who typed in the caller's entries (the worker
-- sees "entered by Ona" when an admin logged for them). Only those people.
-- ---------------------------------------------------------------------
create or replace function public.entry_author_names()
returns table (id uuid, full_name text)
language sql stable security definer set search_path = public as $$
  select distinct p.id, p.full_name
  from entries e join profiles p on p.id = e.created_by
  where e.worker_id = auth.uid() and e.created_by <> auth.uid()
$$;

-- ---------------------------------------------------------------------
-- Create (p_id null) or edit a job with its products and workers.
-- One function = one transaction: either everything is saved or nothing.
--   p_items   = [{"product_id": "...", "target": 500}, ...]
--   p_workers = array of worker ids
-- Returns the job's id. Errors use the app's rule names.
-- ---------------------------------------------------------------------
create or replace function public.save_job(
  p_id uuid, p_name text, p_start date, p_deadline date, p_items jsonb, p_workers uuid[]
) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_job uuid := p_id;
  item record;
  produced bigint;
begin
  if not is_admin() then raise exception 'notYourEntry'; end if;
  if p_name is null or btrim(p_name) = '' then raise exception 'nameRequired'; end if;
  if char_length(btrim(p_name)) > 60 then raise exception 'nameTooLong'; end if;
  if p_start is null or p_deadline is null then raise exception 'datesRequired'; end if;
  if p_deadline < p_start then raise exception 'deadlineBeforeStart'; end if;
  if p_items is null or jsonb_array_length(p_items) = 0 then raise exception 'noProducts'; end if;
  if p_workers is null or cardinality(p_workers) = 0 then raise exception 'noWorkers'; end if;
  if exists (select 1 from jobs where lower(btrim(name)) = lower(btrim(p_name)) and id is distinct from p_id) then
    raise exception 'nameTaken';
  end if;

  if v_job is null then
    insert into jobs (name, start_date, deadline) values (btrim(p_name), p_start, p_deadline)
    returning id into v_job;
  else
    update jobs set name = btrim(p_name), start_date = p_start, deadline = p_deadline where id = v_job;
    if not found then raise exception 'notFound'; end if;
  end if;

  -- Products: targets may not go below what was already made, and a
  -- product that has entries in this job can't be removed.
  for item in
    select (x->>'product_id')::uuid as product_id, (x->>'target')::int as target
    from jsonb_array_elements(p_items) x
  loop
    if item.target is null or item.target <= 0 or item.target > 1000000 then raise exception 'targetInvalid'; end if;
    select coalesce(sum(quantity), 0) into produced from entries e
      where e.job_id = v_job and e.product_id = item.product_id;
    if item.target < produced then raise exception 'targetBelowProduced'; end if;
    insert into job_items (job_id, product_id, target) values (v_job, item.product_id, item.target)
    on conflict on constraint job_items_pkey do update set target = excluded.target;
  end loop;
  if exists (
    select 1 from entries e
    where e.job_id = v_job
      and e.product_id not in (select (x->>'product_id')::uuid from jsonb_array_elements(p_items) x)
  ) then
    raise exception 'productInUse';
  end if;
  delete from job_items ji
  where ji.job_id = v_job
    and ji.product_id not in (select (x->>'product_id')::uuid from jsonb_array_elements(p_items) x);

  -- Workers: exactly the given list.
  delete from job_workers jw where jw.job_id = v_job and jw.worker_id <> all (p_workers);
  insert into job_workers (job_id, worker_id) select v_job, unnest(p_workers)
  on conflict do nothing;

  return v_job;
exception
  when unique_violation then raise exception 'nameTaken';
  when foreign_key_violation then raise exception 'notFound';
  when check_violation then raise exception 'targetInvalid';
end $$;

-- Only signed-in users may call these (admins are checked inside save_job).
revoke all on function public.team_production() from public, anon;
revoke all on function public.entry_author_names() from public, anon;
revoke all on function public.save_job(uuid, text, date, date, jsonb, uuid[]) from public, anon;
revoke all on function public.close_next_payroll_month() from public, anon;
grant execute on function public.team_production() to authenticated;
grant execute on function public.entry_author_names() to authenticated;
grant execute on function public.save_job(uuid, text, date, date, jsonb, uuid[]) to authenticated;
grant execute on function public.close_next_payroll_month() to authenticated;

-- ---------------------------------------------------------------------
-- Live updates (Supabase Realtime): the app is told when these tables
-- change and reloads. Row security still applies - a worker is only
-- told about rows they are allowed to read.
-- ---------------------------------------------------------------------
do $$
declare t text;
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;  -- exists already on Supabase; this is for local testing
  end if;
  foreach t in array array['entries', 'jobs', 'job_items', 'job_workers', 'products', 'profiles', 'settings'] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;
