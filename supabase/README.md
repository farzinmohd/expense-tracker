# Expensey Supabase Backend Setup

Project URL: `https://utiffhxirwueqjhnauax.supabase.co`

## 1. Run Database Migrations
Execute these SQL files in order inside **Supabase Dashboard → SQL Editor** (or using the Supabase CLI `supabase db push`):

1. `migrations/001_schema.sql` — Tables, constraints, indexes, and initial example categories.
2. `migrations/002_rls_and_security.sql` — Row Level Security policies, role helpers, privilege-escalation guards, and audit triggers.
3. `migrations/003_accounting_rpcs.sql` — Server-side Daily Cash Book calculation RPCs, opening balance overrides, recurring expense generator, and safe category deletion/reassignment RPCs.
4. `migrations/004_grants.sql` — Least-privilege table grants for the `authenticated` role (with `anon` revoked).

## 2. Create First Admin Account
1. Open **Supabase Dashboard → Authentication → Users → Add user**.
2. Create the Admin account with email + strong password and enable **Auto Confirm User**.
3. Open `seed_first_admin.sql`, replace `admin@yourcompany.com` and `Company Admin`, and run it in **SQL Editor**.

## 3. Deploy Edge Functions
Install Supabase CLI and deploy both functions (never put service role keys in Flutter!):

```powershell
supabase login
supabase link --project-ref utiffhxirwueqjhnauax
supabase functions deploy admin-manage-user
supabase functions deploy generate-recurring-expenses
```

`SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are automatically injected into Supabase Edge Functions.

## 4. Optional: Automatic Daily Recurring Expenses via `pg_cron`
In Supabase SQL Editor (after enabling `pg_cron` extension in Database → Extensions):

```sql
select cron.schedule(
  'expensey-daily-recurring-expenses',
  '5 0 * * *', -- every day at 00:05 UTC
  $$select public.generate_due_recurring_expenses(current_date);$$
);
```

## 5. Run Flutter App with Publishable Key (No Secrets in Source Code)
```powershell
flutter run --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

Build release APK:
```powershell
flutter build apk --release --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```
