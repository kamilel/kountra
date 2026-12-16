# Kountra

**Piece-rate work logging, pay and deadline forecasting for small teams.**

Kountra replaces paper production sheets in teams that are paid per completed
unit of work: a sewing workshop (napkins, pillowcases), a cleaning company
(rooms and apartments cleaned), packaging, assembly and similar piecework.

- **Workers** log the units they finish on their own phone and see their pay
  grow as they log, by day, job and product. Logging also works **offline**:
  entries are saved on the phone and uploaded automatically later.
- **Administrators** create jobs with targets and deadlines, set a pay rate per
  product, follow progress on live dashboards, get a **forecast** of whether
  each job will finish on time, see alerts when a worker's pace drops, close
  payroll months and **export the payroll** as a CSV file for Excel.

Built with **Flutter** and **Supabase** (PostgreSQL), with the business rules
and access rights enforced in the database. The app is in English and
Lithuanian. It has been built and tested on **iPhone**; Flutter can also build
it for Android, but that has not been tested.

> Course project for T120M159 Technologies for Mobile Devices.

---

## Contents

1. [Try it without any setup (demo mode)](#1-try-it-without-any-setup-demo-mode)
2. [Requirements](#2-requirements)
3. [Setting up Supabase](#3-setting-up-supabase)
4. [Running the app](#4-running-the-app)
5. [Building the iPhone app file (IPA)](#5-building-the-iphone-app-file-ipa)
6. [Tests](#6-tests)
7. [Project structure](#7-project-structure)
8. [License](#8-license)

---

## 1. Try it without any setup (demo mode)

Demo mode uses built-in data in memory: no database, no internet, nothing is
saved. It is the quickest way to look around.

```
flutter pub get
flutter run --dart-define=MOCK=true
```

Demo logins (demo mode only), PIN **123456** for all:

| Username | Role |
|---|---|
| `jonas`, `rasa`, `tomas`, `egle` | worker |
| `admin` | administrator |

A ready-built demo version is also attached to the
[GitHub Releases](../../releases) page.

## 2. Requirements

- [Flutter](https://docs.flutter.dev/get-started/install), a recent stable release (Dart 3)
- A Mac with **Xcode**; a free Apple ID is enough to run the app on your own
  iPhone (it then stops opening after 7 days until reinstalled)
- For the real backend: a free [Supabase](https://supabase.com) project

## 3. Setting up Supabase

All database code is in the [`supabase`](supabase) folder. Run each file in
the Supabase dashboard: **SQL Editor → New query → paste → Run**.

1. **Create a project** at supabase.com.
2. Run **`01_schema.sql`** (tables), **`02_rules.sql`** (business rules) and
   **`03_security.sql`** (row-level security), in that order.
3. **Create the first administrator** - follow the steps at the top of
   **`first_admin.sql`**: add the login under *Authentication → Users*, then run
   the file. All other people are created from inside the app afterwards.
4. **Deploy the Edge Function** `admin-users` (it creates logins and changes
   PINs, using the server key that must never be in the app). Either:
   - with the [Supabase CLI](https://supabase.com/docs/guides/cli):
     ```
     supabase login
     supabase link --project-ref <your-project-ref>
     supabase functions deploy admin-users
     ```
   - or in the dashboard: *Edge Functions → Deploy a new function → Via
     Editor*, name it `admin-users` and paste
     [`supabase/functions/admin-users/index.ts`](supabase/functions/admin-users/index.ts).
5. Run **`05_app_functions.sql`** (functions the app calls, live updates) and
   **`06_payroll_and_profile_guard.sql`** (payroll export, protection of an
   admin's own role).
6. *Optional - demo data:* create the worker logins listed at the top of
   **`04_demo_data.sql`** (same way as step 3), then run it. All dates are
   relative to the day you run it. To start the demo story again later, run
   **`reset_demo_data.sql`** and then `04_demo_data.sql`.
7. *Optional - checks:* **`tests/06_payroll_checks.sql`** checks the payroll
   export and the role protection on the demo data. It changes nothing (it
   rolls back) and ends with "All payroll and profile checks passed".

Usernames are turned into hidden login e-mails (`jonas` →
`jonas@production-tracker.app`); people only ever see a username and a 6-digit PIN.

## 4. Running the app

1. Put your project's details in
   [`lib/config/supabase_config.dart`](lib/config/supabase_config.dart):
   the **Project URL** and the **publishable** key (*Project Settings → API
   Keys*). The publishable key is meant to be inside the app - the data is
   protected by row-level security. Never put the secret (service role) key
   in the app.
2. Then:
   ```
   flutter pub get
   flutter run --release
   ```
   With a phone connected, `--release` installs a version that keeps working
   after you unplug it. Add `-d <device id>` to choose the device
   (`flutter devices` lists them).

## 5. Building the iPhone app file (IPA)

Ready-built files are attached to the [GitHub Releases](../../releases) page:
a normal version (connects to Supabase) and a **demo** version (built-in data,
works without internet). To build them yourself:

```
flutter build ios --release --no-codesign
cd build/ios/iphoneos
rm -rf Payload && mkdir Payload && cp -r Runner.app Payload/
zip -qr Kountra.ipa Payload
```

For the demo version add `--dart-define=MOCK=true` to the first command.

An unsigned IPA can't be installed by just opening it - iPhones only run
signed apps. To install it on your own iPhone, sign it with your own (free)
Apple ID using a tool such as [Sideloadly](https://sideloadly.io) or
[AltStore](https://altstore.io): connect the iPhone, open the IPA in the tool,
sign in with your Apple ID and install. Then on the iPhone trust your Apple ID
under *Settings → General → VPN & Device Management*, and on iOS 16 or newer
turn on *Settings → Privacy & Security → Developer Mode*. Apps signed with a
free Apple ID stop opening after 7 days until reinstalled.

## 6. Tests

```
flutter analyze
flutter test
```

The tests cover the pay, progress and forecast calculations, every logging
rule, working days and Lithuanian public holidays, the demo data end to end,
the offline upload queue, the payroll CSV, translations, and screen layouts at
large text sizes in both languages. The database rules are checked by the SQL
script in step 7 of [Setting up Supabase](#3-setting-up-supabase).

## 7. Project structure

| Folder | Contents |
|---|---|
| `lib/screens` | Worker, administrator, login and profile screens |
| `lib/widgets` | Reusable widgets: cards, charts, sheets, entry rows, sync status, payroll export |
| `lib/domain` | Pure calculations and rules: pay, progress, forecast, pace, working days, validation, payroll CSV |
| `lib/data` | The `Repository` interface, the calculation engine, demo data, the Supabase repository, the offline upload queue, payroll export |
| `lib/l10n` | All texts in English and Lithuanian |
| `test` | Automated tests |
| `supabase` | Database schema, rules, security, demo data, app functions, the Edge Function, SQL checks |

How the pieces fit together: screens only talk to the `Repository`
interface. `DemoRepository` (built-in data) and `SupabaseRepository` (the real
database) both hand their data to the same `CalculationEngine`, so every
screen gets the same answers from the same tested code. The database checks
every rule again in its triggers and has the final word.

## 8. License

All rights reserved, with free use for educational purposes. You may view, run, study and modify the code for learning, teaching and other non-commercial educational use (including by universities and their students). Commercial use needs the author's written permission. See [LICENSE](LICENSE) for the full text.