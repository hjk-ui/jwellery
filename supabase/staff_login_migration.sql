-- ============================================================================
-- Staff Login Migration (Phone Number + Password + Role Permissions)
-- Run this once in Supabase -> SQL Editor
-- ============================================================================

-- 1. Link employees to Supabase auth.users
alter table public.employees
  add column if not exists auth_user_id uuid unique references auth.users(id) on delete set null;

-- 2. Helper: true for any active Admin OR active Employee
create or replace function public.is_active_member()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.admin_users
    where auth_user_id = auth.uid() and is_active = true
  ) or exists (
    select 1 from public.employees
    where auth_user_id = auth.uid() and is_active = true
  );
$$;

-- 3. Allow active staff to read their own employee + role row on login
drop policy if exists "staff_read_self" on public.employees;
create policy "staff_read_self" on public.employees
  for select to authenticated
  using (auth_user_id = auth.uid());

drop policy if exists "authenticated_read_roles" on public.roles;
create policy "authenticated_read_roles" on public.roles
  for select to authenticated
  using (public.is_active_member());

-- 4. Update table RLS policies so active staff can also access permitted modules
do $$
declare
  tbl text;
begin
  foreach tbl in array array[
    'roles','permissions','role_permissions','employees',
    'teams','team_members','customers','leads','lead_assignments',
    'categories','items','item_variants','inventory','inventory_transactions',
    'bills','bill_items','payments','incentive_settings','incentive_transactions'
  ]
  loop
    execute format('drop policy if exists "admin_all_%s" on public.%I;', tbl, tbl);
    execute format(
      'create policy "admin_all_%s" on public.%I for all to authenticated using (public.is_active_member()) with check (public.is_active_member());',
      tbl, tbl
    );
  end loop;
end $$;

-- 5. Storage policy for active members
drop policy if exists "admin_storage_all" on storage.objects;
create policy "admin_storage_all" on storage.objects
  for all to authenticated
  using (bucket_id = 'employee-media' and public.is_active_member())
  with check (bucket_id = 'employee-media' and public.is_active_member());

-- 6. RPC called by Admin when creating/updating a Staff account with Phone + Password
create or replace function public.sync_staff_auth_login(
  p_employee_id uuid,
  p_phone text,
  p_password text
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, extensions
as $$
declare
  v_clean_phone text;
  v_email text;
  v_uid uuid;
begin
  if not public.is_active_admin() then
    raise exception 'Only active admins can provision staff logins.';
  end if;

  v_clean_phone := regexp_replace(coalesce(p_phone, ''), '\D', '', 'g');
  if length(v_clean_phone) <> 10 then
    raise exception 'Staff phone number must be 10 digits.';
  end if;
  if coalesce(length(trim(p_password)), 0) < 6 then
    raise exception 'Staff password must be at least 6 characters.';
  end if;

  v_email := 'staff_' || v_clean_phone || '@subhashjewellers.local';

  select auth_user_id into v_uid
  from public.employees
  where id = p_employee_id;

  if v_uid is null then
    select id into v_uid from auth.users where email = v_email limit 1;
  end if;

  if v_uid is null then
    v_uid := gen_random_uuid();
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
      created_at, updated_at, confirmation_token, email_change, email_change_token_new, recovery_token
    ) values (
      '00000000-0000-0000-0000-000000000000',
      v_uid,
      'authenticated',
      'authenticated',
      v_email,
      crypt(p_password, gen_salt('bf')),
      now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_build_object('phone', v_clean_phone, 'role', 'staff'),
      now(),
      now(),
      '', '', '', ''
    );

    insert into auth.identities (
      id, user_id, identity_data, provider, provider_id, last_sign_in_at, created_at, updated_at
    ) values (
      gen_random_uuid(),
      v_uid,
      jsonb_build_object('sub', v_uid::text, 'email', v_email),
      'email',
      v_uid::text,
      now(),
      now(),
      now()
    ) on conflict do nothing;
  else
    update auth.users
    set email = v_email,
        encrypted_password = crypt(p_password, gen_salt('bf')),
        email_confirmed_at = coalesce(email_confirmed_at, now()),
        updated_at = now()
    where id = v_uid;
  end if;

  update public.employees
  set auth_user_id = v_uid
  where id = p_employee_id;

  return v_uid;
end;
$$;

-- 7. Public RPC for mobile self-registration (saves as INACTIVE / Pending Admin Approval)
create or replace function public.submit_staff_signup(
  p_full_name text,
  p_phone text,
  p_password text,
  p_username text default null,
  p_present_address text default '',
  p_present_state text default 'Chandigarh',
  p_permanent_address text default '',
  p_aadhaar_number text default '',
  p_pan_number text default '',
  p_extra_json text default '{}'
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, extensions
as $$
declare
  v_clean_phone text;
  v_email text;
  v_uid uuid;
  v_emp_id uuid;
begin
  v_clean_phone := regexp_replace(coalesce(p_phone, ''), '\D', '', 'g');
  if length(v_clean_phone) <> 10 then
    raise exception 'Please enter a valid 10-digit phone number.';
  end if;
  if coalesce(length(trim(p_password)), 0) < 6 then
    raise exception 'Password must be at least 6 characters.';
  end if;

  if exists (select 1 from public.employees where phone = v_clean_phone) then
    raise exception 'An account with this phone number already exists.';
  end if;

  v_email := 'staff_' || v_clean_phone || '@subhashjewellers.local';
  select id into v_uid from auth.users where email = v_email limit 1;

  if v_uid is null then
    v_uid := gen_random_uuid();
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
      created_at, updated_at, confirmation_token, email_change, email_change_token_new, recovery_token
    ) values (
      '00000000-0000-0000-0000-000000000000',
      v_uid,
      'authenticated',
      'authenticated',
      v_email,
      crypt(p_password, gen_salt('bf')),
      now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_build_object('phone', v_clean_phone, 'role', 'staff'),
      now(),
      now(),
      '', '', '', ''
    );

    insert into auth.identities (
      id, user_id, identity_data, provider, provider_id, last_sign_in_at, created_at, updated_at
    ) values (
      gen_random_uuid(),
      v_uid,
      jsonb_build_object('sub', v_uid::text, 'email', v_email),
      'email',
      v_uid::text,
      now(),
      now(),
      now()
    ) on conflict do nothing;
  else
    update auth.users
    set encrypted_password = crypt(p_password, gen_salt('bf')),
        updated_at = now()
    where id = v_uid;
  end if;

  insert into public.employees (
    auth_user_id, full_name, phone, future_username, future_password_note,
    present_address, present_state, permanent_address,
    aadhaar_number, pan_number, emergency_contact_relation, is_active
  ) values (
    v_uid,
    coalesce(nullif(trim(p_full_name), ''), 'New Applicant'),
    v_clean_phone,
    nullif(trim(coalesce(p_username, '')), ''),
    p_password,
    coalesce(p_present_address, ''),
    coalesce(nullif(trim(p_present_state), ''), 'Chandigarh'),
    coalesce(p_permanent_address, ''),
    coalesce(p_aadhaar_number, ''),
    upper(coalesce(p_pan_number, '')),
    coalesce(p_extra_json, '{}'),
    false -- Pending Admin approval!
  )
  returning id into v_emp_id;

  return v_emp_id;
end;
$$;

grant execute on function public.submit_staff_signup(
  text, text, text, text, text, text, text, text, text, text
) to anon, authenticated;

