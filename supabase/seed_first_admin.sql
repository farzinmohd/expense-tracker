-- ============================================================================
-- EXPENSEY - Bootstrap First Admin Account (Run MANUALLY in Supabase SQL Editor)
-- ============================================================================
-- Step 1: Go to Supabase Dashboard -> Authentication -> Users -> Add user
--         Create the first admin user with email & strong password.
--         (Check "Auto Confirm User".)
-- Step 2: Replace 'admin@yourcompany.com' and 'Admin Name' below and execute.
-- ============================================================================

do $$
declare
  v_email text := 'rootadm@gmail.com';
  v_name text := 'Admin';
  v_user_id uuid;
begin
  select id into v_user_id
  from auth.users
  where lower(email) = lower(v_email)
  limit 1;

  if v_user_id is null then
    raise exception 'Auth user with email % not found. Create it in Supabase Auth first.', v_email;
  end if;

  insert into public.profiles (id, full_name, email, role, is_active, is_deleted)
  values (v_user_id, v_name, lower(v_email), 'admin', true, false)
  on conflict (id) do update set
    role = 'admin',
    is_active = true,
    is_deleted = false,
    full_name = coalesce(nullif(trim(excluded.full_name), ''), public.profiles.full_name),
    updated_at = now();

  raise notice 'Admin profile ready for % (%)', v_email, v_user_id;
end;
$$;
