-- =====================================================================
-- Kountra - reset the demo data to TODAY
-- Run in Supabase: SQL Editor -> New query -> paste -> Run.
-- Then run 04_demo_data.sql again: it builds the demo story with dates
-- relative to today and closes payroll up to the end of the month
-- before last (e.g. on 16 December: closed through 31 October).
--
-- Removes ALL jobs, products, rate history and log entries - including
-- anything logged while testing. People and their logins are kept.
-- Before running: make sure no phone still has entries waiting to upload
-- (Profile > Sync says "All entries synced"); otherwise those entries
-- would be refused later, because their jobs no longer exist.
--
-- TRUNCATE is used because the log is append-only: its trigger blocks
-- DELETE, but TRUNCATE (run by the database owner here) empties the
-- tables at once without firing row triggers.
-- =====================================================================

truncate table public.entries, public.job_workers, public.job_items, public.jobs, public.rate_changes, public.products;

update public.settings set payroll_closed_through = null;

select 'Demo data removed. Now run 04_demo_data.sql.' as result;
