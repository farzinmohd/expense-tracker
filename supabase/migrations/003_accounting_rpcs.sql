-- ============================================================================
-- EXPENSEY - Phase 3: Server-side Accounting RPCs & Recurring Expense Generator
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Helper: Calculate Opening Cash Balance for any given date
--    Rule:
--    - If there is an explicit manual opening balance record for p_date, use it.
--    - Otherwise, find the most recent manual opening balance strictly before p_date
--      and roll forward every cash transaction from that date through (p_date - 1):
--        closing = opening
--                  + sum(Income, Return Cash, Cash Customer, Other Receipts)
--                  + sum(Cash Adjustment [signed])
--                  - sum(Other Cash Outflow)
--                  - sum(Cash Expenses ONLY where payment_method = 'Cash')
--    - If no prior manual opening balance exists, start from 0.00 and roll forward
--      from the earliest cash book entry or cash expense strictly before p_date.
-- ----------------------------------------------------------------------------
create or replace function public.calculate_opening_balance_internal(p_date date)
returns numeric
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_exact_override numeric(14, 2);
  v_anchor_date date;
  v_anchor_balance numeric(14, 2);
  v_cash_in numeric(14, 2) := 0;
  v_cash_adj numeric(14, 2) := 0;
  v_other_outflow numeric(14, 2) := 0;
  v_cash_expenses numeric(14, 2) := 0;
begin
  -- Exact override for target date
  select opening_balance into v_exact_override
  from public.cash_book_opening_balances
  where balance_date = p_date;

  if found then
    return round(v_exact_override, 2);
  end if;

  -- Most recent override strictly before p_date
  select balance_date, opening_balance
    into v_anchor_date, v_anchor_balance
  from public.cash_book_opening_balances
  where balance_date < p_date
  order by balance_date desc
  limit 1;

  if not found then
    v_anchor_date := date '1900-01-01';
    v_anchor_balance := 0.00;
  end if;

  select
    coalesce(sum(case when entry_type in ('Income', 'Return Cash', 'Cash Customer', 'Other Receipts') then amount else 0 end), 0),
    coalesce(sum(case when entry_type = 'Cash Adjustment' then amount else 0 end), 0),
    coalesce(sum(case when entry_type = 'Other Cash Outflow' then amount else 0 end), 0)
  into v_cash_in, v_cash_adj, v_other_outflow
  from public.cash_book_entries
  where entry_date >= v_anchor_date
    and entry_date < p_date;

  select coalesce(sum(amount), 0)
    into v_cash_expenses
  from public.expenses
  where expense_date >= v_anchor_date
    and expense_date < p_date
    and payment_method = 'Cash';

  return round(v_anchor_balance + v_cash_in + v_cash_adj - v_other_outflow - v_cash_expenses, 2);
end;
$$;

-- ----------------------------------------------------------------------------
-- 2. RPC: get_daily_cash_book(p_date date) -> JSONB (ADMIN ONLY)
-- ----------------------------------------------------------------------------
create or replace function public.get_daily_cash_book(p_date date)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_opening_balance numeric(14, 2);
  v_is_manual_override boolean := false;
  v_override_reason text;
  v_income numeric(14, 2) := 0;
  v_return_cash numeric(14, 2) := 0;
  v_cash_customer numeric(14, 2) := 0;
  v_other_receipts numeric(14, 2) := 0;
  v_other_outflows numeric(14, 2) := 0;
  v_cash_adjustments numeric(14, 2) := 0;
  v_total_receipts numeric(14, 2) := 0;
  v_total_available_cash numeric(14, 2) := 0;
  v_total_expenses numeric(14, 2) := 0;
  v_cash_expenses numeric(14, 2) := 0;
  v_non_cash_expenses numeric(14, 2) := 0;
  v_category_sum numeric(14, 2) := 0;
  v_closing_cash_balance numeric(14, 2) := 0;
  v_categories jsonb := '[]'::jsonb;
  v_payment_methods jsonb := '[]'::jsonb;
  v_entries jsonb := '[]'::jsonb;
  v_expenses jsonb := '[]'::jsonb;
  v_discrepancy numeric(14, 2) := 0;
begin
  if current_user not in ('postgres', 'service_role')
     and coalesce(auth.role(), '') <> 'service_role'
     and not public.is_admin() then
    raise exception 'Forbidden: Admin access required.';
  end if;

  v_opening_balance := public.calculate_opening_balance_internal(p_date);

  select true, reason
    into v_is_manual_override, v_override_reason
  from public.cash_book_opening_balances
  where balance_date = p_date;

  v_is_manual_override := coalesce(v_is_manual_override, false);

  select
    coalesce(sum(case when entry_type = 'Income' then amount else 0 end), 0),
    coalesce(sum(case when entry_type = 'Return Cash' then amount else 0 end), 0),
    coalesce(sum(case when entry_type = 'Cash Customer' then amount else 0 end), 0),
    coalesce(sum(case when entry_type = 'Other Receipts' then amount else 0 end), 0),
    coalesce(sum(case when entry_type = 'Other Cash Outflow' then amount else 0 end), 0),
    coalesce(sum(case when entry_type = 'Cash Adjustment' then amount else 0 end), 0)
  into
    v_income, v_return_cash, v_cash_customer,
    v_other_receipts, v_other_outflows, v_cash_adjustments
  from public.cash_book_entries
  where entry_date = p_date;

  v_total_receipts := v_income + v_return_cash + v_cash_customer + v_other_receipts;
  v_total_available_cash := v_opening_balance + v_total_receipts + v_cash_adjustments;

  -- Expense totals (ALL payment methods vs CASH ONLY)
  select
    coalesce(sum(amount), 0),
    coalesce(sum(case when payment_method = 'Cash' then amount else 0 end), 0),
    coalesce(sum(case when payment_method <> 'Cash' then amount else 0 end), 0)
  into v_total_expenses, v_cash_expenses, v_non_cash_expenses
  from public.expenses
  where expense_date = p_date;

  -- ONLY cash expenses and cash outflows reduce physical cash balance!
  v_closing_cash_balance := round(
    v_total_available_cash - v_cash_expenses - v_other_outflows,
    2
  );

  -- Category breakdown (includes all active categories + any inactive categories with expenses on this date)
  select coalesce(jsonb_agg(row_to_json(t) order by t.sort_order, t.category_name), '[]'::jsonb),
         coalesce(sum(t.total_amount), 0)
    into v_categories, v_category_sum
  from (
    select
      c.id as category_id,
      c.name as category_name,
      c.icon_name,
      c.sort_order,
      coalesce(sum(e.amount), 0)::numeric(14, 2) as total_amount,
      coalesce(sum(case when e.payment_method = 'Cash' then e.amount else 0 end), 0)::numeric(14, 2) as cash_amount,
      coalesce(sum(case when e.payment_method <> 'Cash' then e.amount else 0 end), 0)::numeric(14, 2) as non_cash_amount,
      count(e.id)::int as transaction_count
    from public.categories c
    left join public.expenses e
      on e.category_id = c.id and e.expense_date = p_date
    where c.is_active = true or e.id is not null
    group by c.id, c.name, c.icon_name, c.sort_order
  ) t;

  v_discrepancy := round(v_total_expenses - v_category_sum, 2);

  -- Payment method summary (always all 5 methods)
  select coalesce(jsonb_agg(row_to_json(pm) order by pm.ord), '[]'::jsonb)
    into v_payment_methods
  from (
    select
      m.method,
      m.ord,
      coalesce(sum(e.amount), 0)::numeric(14, 2) as total_amount,
      count(e.id)::int as transaction_count
    from (values
      ('Cash', 1),
      ('UPI', 2),
      ('Debit Card', 3),
      ('Credit Card', 4),
      ('Bank Transfer', 5)
    ) as m(method, ord)
    left join public.expenses e
      on e.payment_method = m.method and e.expense_date = p_date
    group by m.method, m.ord
  ) pm;

  -- Detailed cash book entries for this date
  select coalesce(jsonb_agg(row_to_json(en) order by en.created_at asc), '[]'::jsonb)
    into v_entries
  from (
    select
      id, entry_date, entry_type, amount, description,
      created_by, created_by_name_snapshot, created_at, updated_at
    from public.cash_book_entries
    where entry_date = p_date
  ) en;

  -- Detailed expenses for this date (with category name)
  select coalesce(jsonb_agg(row_to_json(ex) order by ex.created_at asc), '[]'::jsonb)
    into v_expenses
  from (
    select
      e.id, e.title, e.amount, e.category_id, c.name as category_name,
      e.expense_date, e.payment_method, e.description,
      e.created_by, e.created_by_name_snapshot,
      e.recurring_expense_id, e.is_auto_generated,
      e.created_at, e.updated_at
    from public.expenses e
    join public.categories c on c.id = e.category_id
    where e.expense_date = p_date
  ) ex;

  return jsonb_build_object(
    'date', p_date,
    'opening_balance', v_opening_balance,
    'is_manual_override', v_is_manual_override,
    'override_reason', v_override_reason,
    'income', v_income,
    'return_cash', v_return_cash,
    'cash_customer', v_cash_customer,
    'other_receipts', v_other_receipts,
    'total_receipts', v_total_receipts,
    'cash_adjustments', v_cash_adjustments,
    'other_cash_outflows', v_other_outflows,
    'total_available_cash', v_total_available_cash,
    'total_expenses', v_total_expenses,
    'cash_expenses', v_cash_expenses,
    'non_cash_expenses', v_non_cash_expenses,
    'category_sum', v_category_sum,
    'discrepancy', v_discrepancy,
    'closing_cash_balance', v_closing_cash_balance,
    'categories', v_categories,
    'payment_methods', v_payment_methods,
    'entries', v_entries,
    'expenses', v_expenses
  );
end;
$$;

-- ----------------------------------------------------------------------------
-- 3. RPC: get_cash_book_history(p_start date, p_end date) -> JSONB (ADMIN ONLY)
-- ----------------------------------------------------------------------------
create or replace function public.get_cash_book_history(p_start date, p_end date)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_result jsonb := '[]'::jsonb;
  v_day date;
  v_opening numeric(14, 2);
  v_receipts numeric(14, 2);
  v_adj numeric(14, 2);
  v_outflow numeric(14, 2);
  v_total_exp numeric(14, 2);
  v_cash_exp numeric(14, 2);
  v_non_cash_exp numeric(14, 2);
  v_closing numeric(14, 2);
  v_tx_count int;
begin
  if current_user not in ('postgres', 'service_role')
     and coalesce(auth.role(), '') <> 'service_role'
     and not public.is_admin() then
    raise exception 'Forbidden: Admin access required.';
  end if;

  -- Gather active dates within range (or today)
  for v_day in
    select distinct d
    from (
      select expense_date as d from public.expenses where expense_date between p_start and p_end
      union
      select entry_date as d from public.cash_book_entries where entry_date between p_start and p_end
      union
      select balance_date as d from public.cash_book_opening_balances where balance_date between p_start and p_end
    ) dates
    order by d desc
  loop
    v_opening := public.calculate_opening_balance_internal(v_day);

    select
      coalesce(sum(case when entry_type in ('Income', 'Return Cash', 'Cash Customer', 'Other Receipts') then amount else 0 end), 0),
      coalesce(sum(case when entry_type = 'Cash Adjustment' then amount else 0 end), 0),
      coalesce(sum(case when entry_type = 'Other Cash Outflow' then amount else 0 end), 0)
    into v_receipts, v_adj, v_outflow
    from public.cash_book_entries
    where entry_date = v_day;

    select
      coalesce(sum(amount), 0),
      coalesce(sum(case when payment_method = 'Cash' then amount else 0 end), 0),
      coalesce(sum(case when payment_method <> 'Cash' then amount else 0 end), 0),
      count(*)::int
    into v_total_exp, v_cash_exp, v_non_cash_exp, v_tx_count
    from public.expenses
    where expense_date = v_day;

    v_closing := round(v_opening + v_receipts + v_adj - v_outflow - v_cash_exp, 2);

    v_result := v_result || jsonb_build_object(
      'date', v_day,
      'opening_balance', v_opening,
      'total_receipts', v_receipts,
      'cash_adjustments', v_adj,
      'other_cash_outflows', v_outflow,
      'total_expenses', v_total_exp,
      'cash_expenses', v_cash_exp,
      'non_cash_expenses', v_non_cash_exp,
      'closing_cash_balance', v_closing,
      'transaction_count', v_tx_count
    );
  end loop;

  return v_result;
end;
$$;

-- ----------------------------------------------------------------------------
-- 4. RPC: set_daily_opening_balance (ADMIN ONLY, records audit log)
-- ----------------------------------------------------------------------------
create or replace function public.set_daily_opening_balance(
  p_date date,
  p_opening_balance numeric,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_prev_calc numeric(14, 2);
  v_actor_name text;
begin
  if not public.is_admin() then
    raise exception 'Forbidden: Admin access required.';
  end if;

  select full_name into v_actor_name from public.profiles where id = auth.uid();
  v_prev_calc := public.calculate_opening_balance_internal(p_date);

  insert into public.cash_book_opening_balances (
    balance_date, opening_balance, previous_calculated_balance,
    reason, created_by, created_by_name_snapshot
  ) values (
    p_date, round(p_opening_balance, 2), v_prev_calc,
    coalesce(nullif(trim(p_reason), ''), 'Opening balance set by admin'),
    auth.uid(), coalesce(v_actor_name, 'Admin')
  )
  on conflict (balance_date) do update set
    previous_calculated_balance = excluded.previous_calculated_balance,
    opening_balance = excluded.opening_balance,
    reason = excluded.reason,
    created_by = excluded.created_by,
    created_by_name_snapshot = excluded.created_by_name_snapshot;

  return public.get_daily_cash_book(p_date);
end;
$$;

-- ----------------------------------------------------------------------------
-- 5. RPC: generate_due_recurring_expenses(p_as_of date)
--    Atomically generates all due recurring expense records up to p_as_of.
--    Uses partial unique index to guarantee NO duplicate generation.
-- ----------------------------------------------------------------------------
create or replace function public.generate_due_recurring_expenses(
  p_as_of date default current_date
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_rec record;
  v_due date;
  v_inserted_count integer := 0;
  v_row_count integer := 0;
  v_owner_id uuid;
  v_owner_name text;
begin
  if current_user not in ('postgres', 'service_role')
     and coalesce(auth.role(), '') <> 'service_role'
     and not public.is_admin() then
    raise exception 'Forbidden: Admin access required.';
  end if;

  for v_rec in
    select *
    from public.recurring_expenses
    where status = 'active'
      and next_due_date <= p_as_of
    for update skip locked
  loop
    v_due := v_rec.next_due_date;
    v_owner_id := coalesce(v_rec.created_by, auth.uid());

    if v_owner_id is null then
      select id, full_name into v_owner_id, v_owner_name
      from public.profiles
      where role = 'admin' and is_active = true
      order by created_at asc
      limit 1;
    else
      select full_name into v_owner_name
      from public.profiles
      where id = v_owner_id;
    end if;

    v_owner_name := coalesce(nullif(trim(v_owner_name), ''), v_rec.created_by_name_snapshot, 'Admin');

    while v_due <= p_as_of and (v_rec.end_date is null or v_due <= v_rec.end_date) loop
      insert into public.expenses (
        title, amount, category_id, expense_date, payment_method, description,
        created_by, created_by_name_snapshot,
        recurring_expense_id, recurring_due_date, is_auto_generated
      ) values (
        v_rec.title,
        v_rec.amount,
        v_rec.category_id,
        v_due,
        v_rec.payment_method,
        coalesce(nullif(trim(v_rec.description), ''), 'Auto-generated from recurring schedule'),
        v_owner_id,
        v_owner_name,
        v_rec.id,
        v_due,
        true
      )
      on conflict (recurring_expense_id, recurring_due_date)
        where recurring_expense_id is not null and recurring_due_date is not null
      do nothing;

      get diagnostics v_row_count = row_count;
      v_inserted_count := v_inserted_count + v_row_count;

      v_due := case v_rec.frequency
        when 'daily' then v_due + interval '1 day'
        when 'weekly' then v_due + interval '7 days'
        when 'monthly' then (v_due + interval '1 month')::date
        when 'yearly' then (v_due + interval '1 year')::date
      end;
    end loop;

    update public.recurring_expenses
    set
      next_due_date = v_due,
      status = case when end_date is not null and v_due > end_date then 'stopped' else status end
    where id = v_rec.id;
  end loop;

  return v_inserted_count;
end;
$$;

-- ----------------------------------------------------------------------------
-- 6. RPC: Check category usage count before deletion
-- ----------------------------------------------------------------------------
create or replace function public.get_category_usage_count(p_category_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_exp_count int;
  v_rec_count int;
begin
  if not public.is_admin() then
    raise exception 'Forbidden: Admin access required.';
  end if;

  select count(*)::int into v_exp_count from public.expenses where category_id = p_category_id;
  select count(*)::int into v_rec_count from public.recurring_expenses where category_id = p_category_id;

  return jsonb_build_object(
    'expense_count', v_exp_count,
    'recurring_count', v_rec_count,
    'can_delete', (v_exp_count = 0 and v_rec_count = 0)
  );
end;
$$;

-- ----------------------------------------------------------------------------
-- 7. RPC: Reassign category expenses and safely delete category (ADMIN ONLY)
-- ----------------------------------------------------------------------------
create or replace function public.reassign_and_delete_category(
  p_old_category_id uuid,
  p_new_category_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Forbidden: Admin access required.';
  end if;

  if p_old_category_id = p_new_category_id then
    raise exception 'Target category must be different from the category being deleted.';
  end if;

  update public.expenses set category_id = p_new_category_id where category_id = p_old_category_id;
  update public.recurring_expenses set category_id = p_new_category_id where category_id = p_old_category_id;
  delete from public.categories where id = p_old_category_id;
end;
$$;

-- Explicit execute permissions
grant execute on function public.is_active_user() to authenticated;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.current_user_name() to authenticated;
grant execute on function public.get_daily_cash_book(date) to authenticated;
grant execute on function public.get_cash_book_history(date, date) to authenticated;
grant execute on function public.set_daily_opening_balance(date, numeric, text) to authenticated;
grant execute on function public.generate_due_recurring_expenses(date) to authenticated;
grant execute on function public.get_category_usage_count(uuid) to authenticated;
grant execute on function public.reassign_and_delete_category(uuid, uuid) to authenticated;
