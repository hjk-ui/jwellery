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
