-- =====================================================================
-- Kountra - 3: row-level security (who may see / change what)
-- With RLS on, a table returns ONLY the rows a policy allows, for every
-- query, whatever the app does. No policy = no access.
-- Admins see and manage everything; workers see their own data and the
-- jobs they're assigned to, and may only add entries for themselves.
-- =====================================================================

alter table public.profiles     enable row level security;
alter table public.products     enable row level security;
alter table public.rate_changes enable row level security;
alter table public.jobs         enable row level security;
alter table public.job_items    enable row level security;
alter table public.job_workers  enable row level security;
alter table public.entries      enable row level security;
alter table public.calendar     enable row level security;
alter table public.settings     enable row level security;

-- Is the signed-in worker assigned to this job? (helper for the policies)
create function public.is_assigned(p_job uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from job_workers where job_id = p_job and worker_id = auth.uid())
$$;

-- ---------- people ----------
-- Own profile, or everyone for admins. New people are created only by the
-- admin-users Edge Function (which uses the server's secret key).
create policy "profiles: read own or admin" on public.profiles
  for select to authenticated using (id = auth.uid() or public.is_admin());
create policy "profiles: admin edits" on public.profiles
  for update to authenticated using (public.is_admin()) with check (public.is_admin());

-- ---------- products and rates ----------
create policy "products: everyone signed in reads" on public.products
  for select to authenticated using (true);
create policy "products: admin adds" on public.products
  for insert to authenticated with check (public.is_admin());
create policy "products: admin edits" on public.products
  for update to authenticated using (public.is_admin()) with check (public.is_admin());

create policy "rate history: everyone signed in reads" on public.rate_changes
  for select to authenticated using (true);
-- (written only by the trigger on products)

-- ---------- jobs ----------
create policy "jobs: assigned workers and admins read" on public.jobs
  for select to authenticated using (public.is_admin() or public.is_assigned(id));
create policy "jobs: admin adds" on public.jobs
  for insert to authenticated with check (public.is_admin());
create policy "jobs: admin edits" on public.jobs
  for update to authenticated using (public.is_admin()) with check (public.is_admin());

create policy "job items: assigned workers and admins read" on public.job_items
  for select to authenticated using (public.is_admin() or public.is_assigned(job_id));
create policy "job items: admin manages" on public.job_items
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

create policy "assignments: own or admin" on public.job_workers
  for select to authenticated using (worker_id = auth.uid() or public.is_admin());
create policy "assignments: admin manages" on public.job_workers
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- ---------- the production log ----------
-- Read: your own entries; admins all. Add: for yourself (admins: for
-- anyone) - the trigger in 02_rules.sql checks everything else.
-- No UPDATE / DELETE policies: the log can't be changed, only added to.
create policy "entries: own or admin reads" on public.entries
  for select to authenticated using (worker_id = auth.uid() or public.is_admin());
create policy "entries: add for yourself (admins: anyone)" on public.entries
  for insert to authenticated with check (worker_id = auth.uid() or public.is_admin());

-- ---------- calendar and settings ----------
create policy "calendar: everyone signed in reads" on public.calendar
  for select to authenticated using (true);
create policy "settings: everyone signed in reads" on public.settings
  for select to authenticated using (true);
-- (payroll is closed through the close_next_payroll_month() function)

-- Not signed in = no access to anything.
revoke all on all tables in schema public from anon;
