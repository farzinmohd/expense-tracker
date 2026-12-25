-- ============================================================================
-- EXPENSEY - Phase 4: Table-Level Privileges for Supabase `authenticated` Role
-- ============================================================================
-- Newer Supabase projects do not always auto-grant table privileges on new
-- tables in `public`. RLS policies in 002_rls_and_security.sql strictly
-- enforce row-level and role-level authorization on top of these grants.
-- ============================================================================

grant usage on schema public to authenticated;

-- Never allow anonymous access to application tables
revoke all on all tables in schema public from anon;

-- Profiles: read & update own row (or admin); inserts/deletes are server-only
grant select, update on public.profiles to authenticated;

-- Company settings: active users can read; only admin can update (enforced by RLS)
grant select, update on public.company_settings to authenticated;

-- Categories: active users can read; only admin can write (enforced by RLS)
grant select, insert, update, delete on public.categories to authenticated;

-- Expenses: own rows for employees; all rows for admin (enforced by RLS)
grant select, insert, update, delete on public.expenses to authenticated;

-- Cash Book & Recurring Expenses: admin-only (enforced by RLS)
grant select, insert, update, delete on public.cash_book_entries to authenticated;
grant select, insert, update, delete on public.cash_book_opening_balances to authenticated;
grant select on public.cash_book_opening_balance_audit to authenticated;
grant select, insert, update, delete on public.recurring_expenses to authenticated;

-- Sequences (if any serial/identity columns are used)
grant usage, select on all sequences in schema public to authenticated;

-- Server-side Edge Functions use service_role (never exposed to Flutter)
grant usage on schema public to service_role;
grant all privileges on all tables in schema public to service_role;
grant usage, select on all sequences in schema public to service_role;
