-- =====================================================================
-- Kountra - 4: demo data (the same story as the app's demo mode)
--
-- BEFORE running: create these logins in Authentication -> Users -> Add
-- user (password = a 6-digit PIN of your choice; tick "Auto Confirm User"):
--   jonas@production-tracker.app      rasa@production-tracker.app
--   tomas@production-tracker.app      egle@production-tracker.app
--   vytautas@production-tracker.app
-- (The admin login is created first: see README, "Setting up Supabase".)
--
-- Dates are relative to TODAY, so the demo always looks current.
-- The story:
--   Hotel Order A       on track
--   Restaurant Order B  at risk: tight deadline, and Tomas slowed down this week
--   Café Uniforms       early, on track
--   Banquet job         very long names, to test layouts
--   2 closed jobs       history
--   Pillowcase          rate 0.80 -> 0.85 EUR 15 days ago; older work keeps 0.80
--   Jonas               hasn't logged the 2 working days before today (try "fill from a week")
--   Vytautas            inactive
--
-- Runs once: it stops if jobs already exist.
-- =====================================================================

do $$
begin
  if exists (select 1 from public.jobs) then
    raise exception 'Demo data is already loaded (jobs exist). Nothing was changed.';
  end if;
end $$;

-- ---------- people: profiles for the logins created above ----------
insert into public.profiles (id, username, full_name, role, phone, active)
select u.id, p.username, p.full_name, 'worker', p.phone, p.active
from (values
  ('jonas',    'Jonas Petraitis',   '+370 600 00002', true),
  ('rasa',     'Rasa Kazlauskienė', '+370 600 00003', true),
  ('tomas',    'Tomas Jonaitis',    '+370 600 00004', true),
  ('egle',     'Eglė Eglaitė',      '+370 600 00005', true),
  ('vytautas', 'Vytautas Žemaitis', '+370 600 00006', false)
) as p (username, full_name, phone, active)
join auth.users u on u.email = p.username || '@production-tracker.app'
on conflict (id) do nothing;

-- ---------- products and their rate history ----------
insert into public.products (name, rate_cents, archived) values
  ('Napkin', 12, false),
  ('Pillowcase', 85, false),
  ('Tablecloth', 140, false),
  ('Apron', 95, false),
  ('Duvet cover', 210, false),
  ('Bathrobe', 180, false),
  ('Embroidered banquet napkin with hemstitch border (large)', 35, false),
  ('Curtain panel', 160, true);

-- Rates valid since 120 days ago; Pillowcase was 0.80 until 15 days ago.
insert into public.rate_changes (product_id, valid_from, rate_cents)
select id, public.today_lt() - 120, case when name = 'Pillowcase' then 80 else rate_cents end
from public.products
on conflict (product_id, valid_from) do update set rate_cents = excluded.rate_cents;
insert into public.rate_changes (product_id, valid_from, rate_cents)
select id, public.today_lt() - 15, 85 from public.products where name = 'Pillowcase'
on conflict (product_id, valid_from) do update set rate_cents = excluded.rate_cents;

-- ---------- a helper that writes the daily log for one job ----------
-- One entry per worker per product per working day (today too, at half -
-- the day isn't over). Quantities vary a little around the plan.
create or replace function public.demo_generate_log(p_job uuid, p_from date, p_until date, p_plan jsonb, p_caps jsonb)
returns void language plpgsql as $$
declare
  today      date := public.today_lt();
  jonas_gap  date[];
  d          date;
  w          record;
  p          record;
  wid        uuid;
  pid        uuid;
  base       int;
  qty        int;
  made       int;
  at         timestamptz;
begin
  -- the 2 working days before today that Jonas "forgot"
  select array_agg(day) into jonas_gap
  from (select day from public.calendar where day < today and is_working_day order by day desc limit 2) x;

  for d in select generate_series(p_from, p_until, interval '1 day')::date loop
    if d <> today and extract(isodow from d) >= 6 then continue; end if;   -- weekends off
    for w in select key as username, value as products from jsonb_each(p_plan) loop
      if w.username = 'jonas' and d = any (jonas_gap) then continue; end if;
      select id into wid from public.profiles where username = w.username;
      if wid is null then continue; end if;                                -- login not created
      for p in select key as product, value::int as base from jsonb_each_text(w.products) loop
        select id into pid from public.products where name = p.product;
        base := p.base;
        qty := greatest(1, base + floor(random() * (base / 2 + 1))::int - base / 4);
        if w.username = 'tomas' and today - d < 8 then qty := round(qty * 0.45); end if;  -- slowdown
        if d = today then qty := round(qty / 2.0); end if;
        if p_caps ? p.product then                                         -- never past the target
          select coalesce(sum(quantity), 0) into made from public.entries where job_id = p_job and product_id = pid;
          qty := least(qty, (p_caps ->> p.product)::int - made);
        end if;
        if qty <= 0 then continue; end if;
        at := case when d = today
                then greatest(now() - (15 + floor(random() * 180)) * interval '1 minute',
                              (today::timestamp at time zone 'Europe/Vilnius') + interval '1 minute')
                else ((d + time '08:00') at time zone 'Europe/Vilnius') + floor(random() * 480) * interval '1 minute'
              end;
        -- rate_cents is set by the database rules (rate valid on that day)
        insert into public.entries (job_id, product_id, worker_id, quantity, rate_cents, work_date, logged_at, created_by)
        values (p_job, pid, wid, qty, 0, d, at, wid);
      end loop;
    end loop;
  end loop;
end $$;

-- ---------- a helper that creates a job with its products and workers ----------
create or replace function public.demo_make_job(p_name text, p_start int, p_deadline int, p_closed int,
                                 p_targets jsonb, p_plan jsonb) returns void
language plpgsql as $$
declare
  today  date := public.today_lt();
  jid    uuid;
  closed boolean := p_closed is not null;
begin
  insert into public.jobs (name, start_date, deadline, status, closed_at)
  values (p_name, today + p_start, today + p_deadline,
          case when closed then 'closed' else 'open' end,
          case when closed then today + p_closed end)
  returning id into jid;

  -- products: open jobs have targets; closed jobs get "what was made" afterwards
  insert into public.job_items (job_id, product_id, target)
  select jid, pr.id, coalesce((p_targets ->> pr.name)::int, 1)
  from public.products pr
  where pr.name in (select jsonb_object_keys(p_targets)
                    union select jsonb_object_keys(v) from jsonb_each(p_plan) as e(k, v));

  insert into public.job_workers (job_id, worker_id)
  select jid, pf.id from public.profiles pf where pf.username in (select jsonb_object_keys(p_plan));

  perform public.demo_generate_log(jid, today + p_start, case when closed then today + p_closed else today end,
                               p_plan, case when closed then '{}'::jsonb else p_targets end);

  if closed then
    update public.job_items ji set target = greatest(1, coalesce(
      (select sum(quantity) from public.entries e where e.job_id = ji.job_id and e.product_id = ji.product_id), 1))
    where ji.job_id = jid;
  end if;
end $$;

-- Same numbers on every run (like the app's fixed random seed).
select setseed(0.7);

select public.demo_make_job('Hotel Order A', -20, 21, null,
  '{"Napkin": 2000, "Pillowcase": 500}',
  '{"jonas": {"Napkin": 55}, "rasa": {"Pillowcase": 20, "Napkin": 25}}');

select public.demo_make_job('Restaurant Order B', -20, 6, null,
  '{"Tablecloth": 300, "Napkin": 800}',
  '{"jonas": {"Tablecloth": 8}, "tomas": {"Napkin": 50, "Tablecloth": 6}}');

select public.demo_make_job('Café Uniforms', -8, 25, null,
  '{"Apron": 220}',
  '{"rasa": {"Apron": 5}, "egle": {"Apron": 7}, "jonas": {"Apron": 3}}');

select public.demo_make_job('Grand Riverside Conference Hotel – Banquet Linen Set', -3, 40, null,
  '{"Embroidered banquet napkin with hemstitch border (large)": 400, "Tablecloth": 60}',
  '{"jonas": {"Embroidered banquet napkin with hemstitch border (large)": 16}, "egle": {"Tablecloth": 6}}');

select public.demo_make_job('Guesthouse Linen', -45, -4, -6,
  '{}',
  '{"jonas": {"Duvet cover": 3, "Pillowcase": 5}, "egle": {"Duvet cover": 5}}');

select public.demo_make_job('Spa Bathrobes', -60, -28, -30,
  '{}',
  '{"rasa": {"Bathrobe": 4}, "tomas": {"Bathrobe": 3}}');

-- ---------- payroll: months up to two months ago are closed ----------
update public.settings
set payroll_closed_through = (date_trunc('month', public.today_lt()) - interval '1 month' - interval '1 day')::date;

-- The helpers were only needed for loading.
drop function public.demo_make_job(text, int, int, int, jsonb, jsonb);
drop function public.demo_generate_log(uuid, date, date, jsonb, jsonb);

-- ---------- what was loaded ----------
select
  (select count(*) from public.profiles) as people,
  (select count(*) from public.products) as products,
  (select count(*) from public.jobs)     as jobs,
  (select count(*) from public.entries)  as entries;
