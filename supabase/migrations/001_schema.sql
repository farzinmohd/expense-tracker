-- ============================================================================
-- EXPENSEY - Phase 1: Core Database Schema, Constraints, Indexes & Seed Data
-- ============================================================================
-- Safe, idempotent migration for PostgreSQL (Supabase).
-- Run this in Supabase SQL Editor or via `supabase db push`.
-- ============================================================================

create extension if not exists "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. PROFILES
-- ----------------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete restrict,
  full_name text not null check (char_length(trim(full_name)) >= 2),
  email text not null check (lower(email) like '%@gmail.com'),
  phone text,
  job_title text,
  role text not null default 'user' check (role in ('admin', 'user')),
  is_active boolean not null default true,
  is_deleted boolean not null default false,
  preferred_currency text not null default 'INR'
    check (preferred_currency in ('INR', 'USD', 'SAR', 'AED', 'QAR', 'KWD', 'BHD', 'OMR')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists idx_profiles_email_lower
  on public.profiles (lower(email));
create index if not exists idx_profiles_role_active
  on public.profiles (role, is_active);

comment on table public.profiles is
  'User profiles linked to auth.users. Role can only be changed via controlled DB operation or trusted admin edge function.';

-- ----------------------------------------------------------------------------
-- 2. COMPANY SETTINGS (singleton row id = 1)
-- ----------------------------------------------------------------------------
create table if not exists public.company_settings (
  id integer primary key default 1 check (id = 1),
  company_name text not null default 'Expensey Company',
  company_address text not null default '',
  company_phone text not null default '',
  company_email text not null default '',
  tax_number text not null default '',
  default_currency text not null default 'INR'
    check (default_currency in ('INR', 'USD', 'SAR', 'AED', 'QAR', 'KWD', 'BHD', 'OMR')),
  updated_by uuid references public.profiles(id) on delete set null,
  updated_at timestamptz not null default now()
);

insert into public.company_settings (id, company_name, default_currency)
values (1, 'Expensey Company', 'INR')
on conflict (id) do nothing;

-- ----------------------------------------------------------------------------
-- 3. CATEGORIES (Separate from Payment Methods!)
-- ----------------------------------------------------------------------------
create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) >= 1),
  icon_name text not null default 'receipt_long',
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists idx_categories_name_lower
  on public.categories (lower(trim(name)));
create index if not exists idx_categories_active_sort
  on public.categories (is_active, sort_order, name);

-- Seed initial example categories (editable/archivable by Admin)
insert into public.categories (name, icon_name, sort_order, is_active) values
  ('Cash Purchase', 'payments', 1, true),
  ('Credit Purchase', 'credit_score', 2, true),
  ('Sanath', 'person_outline', 3, true),
  ('Petrol', 'local_gas_station', 4, true),
  ('Transfer', 'swap_horiz', 5, true),
  ('Miscellaneous', 'category', 6, true),
  ('Food', 'restaurant', 7, true),
  ('Mess', 'lunch_dining', 8, true)
on conflict do nothing;

-- ----------------------------------------------------------------------------
-- 4. RECURRING EXPENSES
-- ----------------------------------------------------------------------------
create table if not exists public.recurring_expenses (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(trim(title)) >= 1),
  amount numeric(14, 2) not null check (amount > 0),
  category_id uuid not null references public.categories(id) on delete restrict,
  payment_method text not null
    check (payment_method in ('Cash', 'UPI', 'Debit Card', 'Credit Card', 'Bank Transfer')),
  description text,
  frequency text not null check (frequency in ('daily', 'weekly', 'monthly', 'yearly')),
  start_date date not null,
  end_date date,
  next_due_date date not null,
  status text not null default 'active' check (status in ('active', 'paused', 'stopped')),
  is_active boolean not null default true,
  created_by uuid references public.profiles(id) on delete restrict,
  created_by_name_snapshot text not null default 'Admin',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint chk_recurring_dates check (end_date is null or end_date >= start_date)
);

create index if not exists idx_recurring_status_due
  on public.recurring_expenses (status, next_due_date);

-- ----------------------------------------------------------------------------
-- 5. EXPENSES
-- ----------------------------------------------------------------------------
create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(trim(title)) >= 1),
  amount numeric(14, 2) not null check (amount > 0),
  category_id uuid not null references public.categories(id) on delete restrict,
  expense_date date not null,
  payment_method text not null
    check (payment_method in ('Cash', 'UPI', 'Debit Card', 'Credit Card', 'Bank Transfer')),
  description text,
  created_by uuid not null references public.profiles(id) on delete restrict,
  created_by_name_snapshot text not null,
  recurring_expense_id uuid references public.recurring_expenses(id) on delete set null,
  recurring_due_date date,
  is_auto_generated boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_expenses_date
  on public.expenses (expense_date desc);
create index if not exists idx_expenses_created_by_date
  on public.expenses (created_by, expense_date desc);
create index if not exists idx_expenses_category_date
  on public.expenses (category_id, expense_date desc);
create index if not exists idx_expenses_payment_method_date
  on public.expenses (payment_method, expense_date desc);
create unique index if not exists idx_expenses_unique_recurring_due
  on public.expenses (recurring_expense_id, recurring_due_date)
  where recurring_expense_id is not null and recurring_due_date is not null;

-- ----------------------------------------------------------------------------
-- 6. DAILY CASH BOOK ENTRIES (Income, Receipts, Outflows & Adjustments)
-- ----------------------------------------------------------------------------
create table if not exists public.cash_book_entries (
  id uuid primary key default gen_random_uuid(),
  entry_date date not null,
  entry_type text not null check (entry_type in (
    'Income',
    'Return Cash',
    'Cash Customer',
    'Other Receipts',
    'Other Cash Outflow',
    'Cash Adjustment'
  )),
  -- Positive for all types except 'Cash Adjustment', which may be positive (+) or negative (-)
  amount numeric(14, 2) not null,
  description text,
  created_by uuid not null references public.profiles(id) on delete restrict,
  created_by_name_snapshot text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint chk_cash_book_amount check (
    (entry_type = 'Cash Adjustment' and amount <> 0)
    or (entry_type <> 'Cash Adjustment' and amount > 0)
  )
);

create index if not exists idx_cash_book_entries_date
  on public.cash_book_entries (entry_date desc, entry_type);

-- ----------------------------------------------------------------------------
-- 7. DAILY OPENING BALANCE OVERRIDES + AUDIT LOG
-- ----------------------------------------------------------------------------
create table if not exists public.cash_book_opening_balances (
  id uuid primary key default gen_random_uuid(),
  balance_date date not null unique,
  opening_balance numeric(14, 2) not null,
  previous_calculated_balance numeric(14, 2),
  reason text not null default 'Initial opening balance',
  created_by uuid references public.profiles(id) on delete set null,
  created_by_name_snapshot text not null default 'Admin',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_cash_book_opening_date
  on public.cash_book_opening_balances (balance_date desc);

create table if not exists public.cash_book_opening_balance_audit (
  id uuid primary key default gen_random_uuid(),
  balance_date date not null,
  old_balance numeric(14, 2),
  new_balance numeric(14, 2) not null,
  reason text not null,
  changed_by uuid references public.profiles(id) on delete set null,
  changed_by_name_snapshot text not null,
  changed_at timestamptz not null default now()
);

create index if not exists idx_opening_audit_date
  on public.cash_book_opening_balance_audit (balance_date desc, changed_at desc);

-- ----------------------------------------------------------------------------
-- 8. UPDATED_AT TRIGGER HELPER
-- ----------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists trg_company_settings_updated_at on public.company_settings;
create trigger trg_company_settings_updated_at
  before update on public.company_settings
  for each row execute function public.set_updated_at();

drop trigger if exists trg_categories_updated_at on public.categories;
create trigger trg_categories_updated_at
  before update on public.categories
  for each row execute function public.set_updated_at();

drop trigger if exists trg_recurring_expenses_updated_at on public.recurring_expenses;
create trigger trg_recurring_expenses_updated_at
  before update on public.recurring_expenses
  for each row execute function public.set_updated_at();

drop trigger if exists trg_expenses_updated_at on public.expenses;
create trigger trg_expenses_updated_at
  before update on public.expenses
  for each row execute function public.set_updated_at();

drop trigger if exists trg_cash_book_entries_updated_at on public.cash_book_entries;
create trigger trg_cash_book_entries_updated_at
  before update on public.cash_book_entries
  for each row execute function public.set_updated_at();

drop trigger if exists trg_opening_balances_updated_at on public.cash_book_opening_balances;
create trigger trg_opening_balances_updated_at
  before update on public.cash_book_opening_balances
  for each row execute function public.set_updated_at();
