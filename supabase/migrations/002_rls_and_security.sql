-- ============================================================================
-- EXPENSEY - Phase 2: Row Level Security (RLS), Role Guards & Integrity Triggers
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. SECURITY DEFINER ROLE & STATUS HELPERS
-- ----------------------------------------------------------------------------
create or replace function public.is_active_user()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and is_active = true
      and is_deleted = false
  );
$$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and role = 'admin'
      and is_active = true
      and is_deleted = false
  );
$$;

create or replace function public.current_user_name()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select full_name
  from public.profiles
  where id = auth.uid();
$$;

-- ----------------------------------------------------------------------------
-- 2. AUTH -> PROFILE BOOTSTRAP TRIGGER (ALWAYS ROLE = 'user'!)
-- ----------------------------------------------------------------------------
-- Never allow role escalation from client user_metadata.
-- First admin MUST be promoted manually via controlled SQL script.
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_name text;
begin
  v_name := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
    split_part(new.email, '@', 1)
  );

  insert into public.profiles (id, full_name, email, role, is_active, is_deleted)
  values (new.id, v_name, lower(new.email), 'user', true, false)
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

-- ----------------------------------------------------------------------------
-- 3. INTEGRITY & PRIVILEGE ESCALATION PREVENTION TRIGGERS
-- ----------------------------------------------------------------------------

-- Prevent non-admin users from altering role, is_active, is_deleted, email
create or replace function public.guard_profile_update()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  -- Allow service_role or direct postgres SQL editor sessions
  if current_user in ('postgres', 'service_role') or auth.role() = 'service_role' then
    return new;
  end if;

  if not public.is_admin() then
    if new.role is distinct from old.role then
      raise exception 'Forbidden: cannot modify role.';
    end if;
    if new.is_active is distinct from old.is_active then
      raise exception 'Forbidden: cannot modify account status.';
    end if;
    if new.is_deleted is distinct from old.is_deleted then
      raise exception 'Forbidden: cannot modify deletion flag.';
    end if;
    if lower(new.email) is distinct from lower(old.email) then
      raise exception 'Forbidden: email must be updated by an administrator.';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_guard_profile_update on public.profiles;
create trigger trg_guard_profile_update
  before update on public.profiles
  for each row execute function public.guard_profile_update();

-- Enforce expense authorship snapshot and prevent spoofing
create or replace function public.guard_expense_write()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_owner_name text;
begin
  -- Skip ownership forcing only for trusted server/service_role execution
  if tg_op = 'INSERT' then
    if current_user not in ('postgres', 'service_role')
       and coalesce(auth.role(), '') <> 'service_role' then
      if not public.is_admin() then
        new.created_by := auth.uid();
        new.recurring_expense_id := null;
        new.recurring_due_date := null;
        new.is_auto_generated := false;
      else
        new.created_by := coalesce(new.created_by, auth.uid());
      end if;
    end if;

    select full_name into v_owner_name
    from public.profiles
    where id = new.created_by;

    new.created_by_name_snapshot := coalesce(nullif(trim(v_owner_name), ''), new.created_by_name_snapshot, 'Unknown');
  elsif tg_op = 'UPDATE' then
    if current_user not in ('postgres', 'service_role')
       and coalesce(auth.role(), '') <> 'service_role'
       and not public.is_admin() then
      new.created_by := old.created_by;
      new.created_by_name_snapshot := old.created_by_name_snapshot;
      new.recurring_expense_id := old.recurring_expense_id;
      new.recurring_due_date := old.recurring_due_date;
      new.is_auto_generated := old.is_auto_generated;
    elsif new.created_by is distinct from old.created_by then
      select full_name into v_owner_name
      from public.profiles
      where id = new.created_by;
      new.created_by_name_snapshot := coalesce(nullif(trim(v_owner_name), ''), old.created_by_name_snapshot);
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_guard_expense_write on public.expenses;
create trigger trg_guard_expense_write
  before insert or update on public.expenses
  for each row execute function public.guard_expense_write();

-- Cash book entry authorship snapshot
create or replace function public.guard_cash_book_entry_write()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_owner_name text;
begin
  if tg_op = 'INSERT' then
    if current_user not in ('postgres', 'service_role')
       and coalesce(auth.role(), '') <> 'service_role' then
      new.created_by := auth.uid();
    end if;
  end if;

  select full_name into v_owner_name
  from public.profiles
  where id = new.created_by;

  new.created_by_name_snapshot := coalesce(nullif(trim(v_owner_name), ''), new.created_by_name_snapshot, 'Admin');
  return new;
end;
$$;

drop trigger if exists trg_guard_cash_book_entry_write on public.cash_book_entries;
create trigger trg_guard_cash_book_entry_write
  before insert or update on public.cash_book_entries
  for each row execute function public.guard_cash_book_entry_write();

-- Opening balance audit trail trigger
create or replace function public.audit_opening_balance_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_actor_id uuid;
  v_actor_name text;
begin
  v_actor_id := coalesce(new.created_by, auth.uid());
  select full_name into v_actor_name from public.profiles where id = v_actor_id;
  new.created_by_name_snapshot := coalesce(nullif(trim(v_actor_name), ''), 'Admin');

  insert into public.cash_book_opening_balance_audit (
    balance_date, old_balance, new_balance, reason, changed_by, changed_by_name_snapshot
  ) values (
    new.balance_date,
    case when tg_op = 'UPDATE' then old.opening_balance else new.previous_calculated_balance end,
    new.opening_balance,
    coalesce(nullif(trim(new.reason), ''), 'Manual update'),
    v_actor_id,
    new.created_by_name_snapshot
  );

  return new;
end;
$$;

drop trigger if exists trg_audit_opening_balance on public.cash_book_opening_balances;
create trigger trg_audit_opening_balance
  before insert or update on public.cash_book_opening_balances
  for each row execute function public.audit_opening_balance_change();

-- Keep recurring_expenses.is_active synced with status
create or replace function public.sync_recurring_active()
returns trigger
language plpgsql
as $$
begin
  new.is_active := (new.status = 'active');
  return new;
end;
$$;

drop trigger if exists trg_sync_recurring_active on public.recurring_expenses;
create trigger trg_sync_recurring_active
  before insert or update on public.recurring_expenses
  for each row execute function public.sync_recurring_active();

-- ----------------------------------------------------------------------------
-- 4. ENABLE ROW LEVEL SECURITY ON ALL APPLICATION TABLES
-- ----------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.company_settings enable row level security;
alter table public.categories enable row level security;
alter table public.recurring_expenses enable row level security;
alter table public.expenses enable row level security;
alter table public.cash_book_entries enable row level security;
alter table public.cash_book_opening_balances enable row level security;
alter table public.cash_book_opening_balance_audit enable row level security;

-- ---- PROFILES POLICIES ----
drop policy if exists "profiles_select_own_or_admin" on public.profiles;
create policy "profiles_select_own_or_admin"
  on public.profiles for select
  using (
    (id = auth.uid() and is_deleted = false)
    or public.is_admin()
  );

drop policy if exists "profiles_update_own_or_admin" on public.profiles;
create policy "profiles_update_own_or_admin"
  on public.profiles for update
  using (
    (id = auth.uid() and is_active = true and is_deleted = false)
    or public.is_admin()
  )
  with check (
    (id = auth.uid() and is_active = true and is_deleted = false)
    or public.is_admin()
  );

-- No client insert/delete on profiles; use admin-manage-user Edge Function!

-- ---- COMPANY SETTINGS POLICIES ----
drop policy if exists "company_settings_select_active" on public.company_settings;
create policy "company_settings_select_active"
  on public.company_settings for select
  using (public.is_active_user());

drop policy if exists "company_settings_update_admin" on public.company_settings;
create policy "company_settings_update_admin"
  on public.company_settings for update
  using (public.is_admin())
  with check (public.is_admin());

-- ---- CATEGORIES POLICIES ----
drop policy if exists "categories_select_active_users" on public.categories;
create policy "categories_select_active_users"
  on public.categories for select
  using (public.is_active_user());

drop policy if exists "categories_insert_admin" on public.categories;
create policy "categories_insert_admin"
  on public.categories for insert
  with check (public.is_admin());

drop policy if exists "categories_update_admin" on public.categories;
create policy "categories_update_admin"
  on public.categories for update
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "categories_delete_admin" on public.categories;
create policy "categories_delete_admin"
  on public.categories for delete
  using (public.is_admin());

-- ---- EXPENSES POLICIES ----
drop policy if exists "expenses_select_own_or_admin" on public.expenses;
create policy "expenses_select_own_or_admin"
  on public.expenses for select
  using (
    (public.is_active_user() and created_by = auth.uid())
    or public.is_admin()
  );

drop policy if exists "expenses_insert_own_or_admin" on public.expenses;
create policy "expenses_insert_own_or_admin"
  on public.expenses for insert
  with check (
    (public.is_active_user() and created_by = auth.uid())
    or public.is_admin()
  );

drop policy if exists "expenses_update_own_or_admin" on public.expenses;
create policy "expenses_update_own_or_admin"
  on public.expenses for update
  using (
    (public.is_active_user() and created_by = auth.uid())
    or public.is_admin()
  )
  with check (
    (public.is_active_user() and created_by = auth.uid())
    or public.is_admin()
  );

drop policy if exists "expenses_delete_own_or_admin" on public.expenses;
create policy "expenses_delete_own_or_admin"
  on public.expenses for delete
  using (
    (public.is_active_user() and created_by = auth.uid())
    or public.is_admin()
  );

-- ---- CASH BOOK ENTRIES (ADMIN ONLY) ----
drop policy if exists "cash_book_entries_admin_all" on public.cash_book_entries;
create policy "cash_book_entries_admin_all"
  on public.cash_book_entries for all
  using (public.is_admin())
  with check (public.is_admin());

-- ---- OPENING BALANCES (ADMIN ONLY) ----
drop policy if exists "opening_balances_admin_all" on public.cash_book_opening_balances;
create policy "opening_balances_admin_all"
  on public.cash_book_opening_balances for all
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "opening_balance_audit_admin_select" on public.cash_book_opening_balance_audit;
create policy "opening_balance_audit_admin_select"
  on public.cash_book_opening_balance_audit for select
  using (public.is_admin());

-- ---- RECURRING EXPENSES (ADMIN ONLY) ----
drop policy if exists "recurring_expenses_admin_all" on public.recurring_expenses;
create policy "recurring_expenses_admin_all"
  on public.recurring_expenses for all
  using (public.is_admin())
  with check (public.is_admin());
