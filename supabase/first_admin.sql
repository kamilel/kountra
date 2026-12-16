-- =====================================================================
-- Kountra - the first administrator
-- Run once, after 01-03, when setting up a new Supabase project.
--
-- Everyone else is created from inside the app (admin > Workers > New),
-- but the very first admin has to be made by hand:
--   1. Supabase: Authentication -> Users -> Add user -> Create new user
--        email:    admin@production-tracker.app
--        password: a 6-digit PIN of your choice (this is the admin's PIN)
--        tick "Auto Confirm User"
--   2. Run this file in the SQL Editor.
-- Then sign in to the app with username "admin" and that PIN.
-- (To use another username, change 'admin' in both places below.)
-- =====================================================================

insert into public.profiles (id, username, full_name, role)
select id, 'admin', 'Administrator', 'admin'
from auth.users
where email = 'admin@production-tracker.app'
on conflict (id) do update set role = 'admin', active = true;

-- Should show one row with role = admin. No row: the login from step 1
-- doesn't exist yet (check the email address).
select username, full_name, role, active
from public.profiles
where username = 'admin';
