-- ============================================================================
-- Subhash Jewellers (SCF 32, Sector 8, Chandigarh) — Phase 1 Admin Panel
-- Complete PostgreSQL Schema for Supabase (Admin-Only Access)
-- ============================================================================
-- Tables (20):
--   1. admin_users
--   2. roles
--   3. permissions
--   4. role_permissions
--   5. employees
--   6. teams
--   7. team_members
--   8. customers
--   9. leads
--  10. lead_assignments
--  11. categories
--  12. items
--  13. item_variants
--  14. inventory
--  15. inventory_transactions
--  16. bills
--  17. bill_items
--  18. payments
--  19. incentive_settings
--  20. incentive_transactions
-- Plus: lead_history, app_settings, auto-sequence triggers, updated_at
-- triggers, Storage buckets & strict Admin-only RLS policies.
-- ============================================================================

create extension if not exists "pgcrypto";

-- Helper: updated_at trigger function
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- Helper: auto-numbering sequences for leads and bills
create sequence if not exists public.lead_number_seq start 1;
create sequence if not exists public.bill_number_seq start 1;

-- 1. admin_users (Phase 1 authorised admins only)
create table if not exists public.admin_users (
  id uuid primary key default gen_random_uuid(),
  auth_user_id uuid not null unique references auth.users(id) on delete cascade,
  full_name text not null,
  username text unique,
  email text not null unique,
  phone text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger trg_admin_users_updated_at
  before update on public.admin_users
  for each row execute function public.set_updated_at();

-- Helper: check if current authenticated user is an active admin
create or replace function public.is_active_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.admin_users
    where auth_user_id = auth.uid()
      and is_active = true
  );
$$;

-- 2. roles
create table if not exists public.roles (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  code text not null unique,
  access_type text not null default 'staff'
    check (access_type in ('admin', 'management', 'front_desk', 'sales', 'support', 'billing', 'staff')),
  description text default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger trg_roles_updated_at
  before update on public.roles
  for each row execute function public.set_updated_at();

-- 3. permissions
create table if not exists public.permissions (
  id uuid primary key default gen_random_uuid(),
  key text not null unique,
  label text not null,
  module text not null,
  description text default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 4. role_permissions
create table if not exists public.role_permissions (
  id uuid primary key default gen_random_uuid(),
  role_id uuid not null references public.roles(id) on delete cascade,
  permission_id uuid not null references public.permissions(id) on delete cascade,
  can_read boolean not null default false,
  can_create boolean not null default false,
  can_update boolean not null default false,
  can_delete boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (role_id, permission_id)
);

-- 5. employees (managed by Admin only in Phase 1; credentials stored for future Phase 2)
create table if not exists public.employees (
  id uuid primary key default gen_random_uuid(),
  employee_code text unique,
  full_name text not null,
  photo_url text,
  future_username text unique,
  future_password_note text, -- store hashed/reference only; never expose to clients
  role_id uuid references public.roles(id) on delete set null,
  phone text not null,
  present_address text default '',
  present_state text default 'Chandigarh',
  permanent_address text default '',
  aadhaar_number text default '',
  aadhaar_doc_url text,
  pan_number text default '',
  pan_doc_url text,
  emergency_contact_name text default '',
  emergency_contact_phone text default '',
  emergency_contact_relation text default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_employees_role on public.employees(role_id);
create index if not exists idx_employees_phone on public.employees(phone);
create index if not exists idx_employees_active on public.employees(is_active);

create trigger trg_employees_updated_at
  before update on public.employees
  for each row execute function public.set_updated_at();

-- 6. teams
create table if not exists public.teams (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  leader_id uuid references public.employees(id) on delete set null,
  description text default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger trg_teams_updated_at
  before update on public.teams
  for each row execute function public.set_updated_at();

-- 7. team_members
create table if not exists public.team_members (
  id uuid primary key default gen_random_uuid(),
  team_id uuid not null references public.teams(id) on delete cascade,
  employee_id uuid not null references public.employees(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (team_id, employee_id)
);

create index if not exists idx_team_members_team on public.team_members(team_id);
create index if not exists idx_team_members_emp on public.team_members(employee_id);

-- 8. customers
create table if not exists public.customers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text not null,
  address text default '',
  notes text default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_customers_phone on public.customers(phone);
create index if not exists idx_customers_name on public.customers(name);

create trigger trg_customers_updated_at
  before update on public.customers
  for each row execute function public.set_updated_at();

-- 9. leads
create table if not exists public.leads (
  id uuid primary key default gen_random_uuid(),
  lead_number text not null unique default ('LD-' || lpad(nextval('public.lead_number_seq')::text, 5, '0')),
  lead_date timestamptz not null default now(),
  customer_id uuid references public.customers(id) on delete set null,
  customer_name text not null,
  customer_phone text not null,
  requirement text not null,
  team_id uuid references public.teams(id) on delete set null,
  team_leader_id uuid references public.employees(id) on delete set null,
  notes text default '',
  status text not null default 'new'
    check (status in ('new', 'in_progress', 'won', 'lost')),
  history jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_leads_status on public.leads(status);
create index if not exists idx_leads_date on public.leads(lead_date desc);
create index if not exists idx_leads_phone on public.leads(customer_phone);
create index if not exists idx_leads_team on public.leads(team_id);

create trigger trg_leads_updated_at
  before update on public.leads
  for each row execute function public.set_updated_at();

-- 10. lead_assignments
create table if not exists public.lead_assignments (
  id uuid primary key default gen_random_uuid(),
  lead_id uuid not null unique references public.leads(id) on delete cascade,
  rm_id uuid references public.employees(id) on delete set null,
  receptionist_id uuid references public.employees(id) on delete set null,
  consultant_id uuid references public.employees(id) on delete set null,
  salesman_id uuid references public.employees(id) on delete set null,
  helper_id uuid references public.employees(id) on delete set null,
  assembler_id uuid references public.employees(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger trg_lead_assignments_updated_at
  before update on public.lead_assignments
  for each row execute function public.set_updated_at();

-- 11. categories
create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  description text default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger trg_categories_updated_at
  before update on public.categories
  for each row execute function public.set_updated_at();

-- 12. items
create table if not exists public.items (
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references public.categories(id) on delete restrict,
  name text not null,
  hsn_code text not null default '',
  gst_percent numeric(5,2) not null default 3.00 check (gst_percent >= 0 and gst_percent <= 100),
  description text default '',
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (category_id, name)
);

create index if not exists idx_items_category on public.items(category_id);
create index if not exists idx_items_hsn on public.items(hsn_code);

create trigger trg_items_updated_at
  before update on public.items
  for each row execute function public.set_updated_at();

-- 13. item_variants
create table if not exists public.item_variants (
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references public.categories(id) on delete restrict,
  item_id uuid not null references public.items(id) on delete cascade,
  variant_name text not null,
  pricing_mode text not null default 'fixed' check (pricing_mode in ('fixed', 'weight')),
  rate numeric(12,2) not null default 0 check (rate >= 0),
  discount_percent numeric(5,2) not null default 0 check (discount_percent >= 0 and discount_percent <= 100),
  value_addition_percent numeric(5,2) not null default 0 check (value_addition_percent >= 0 and value_addition_percent <= 200),
  unit text not null default 'PC',
  gst_percent numeric(5,2) not null default 3.00 check (gst_percent >= 0 and gst_percent <= 100),
  incentive_per_piece numeric(12,2) not null default 0 check (incentive_per_piece >= 0),
  weight_grams numeric(10,3) not null default 0 check (weight_grams >= 0),
  available_qty numeric(12,3) not null default 0 check (available_qty >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (item_id, variant_name)
);

create index if not exists idx_variants_item on public.item_variants(item_id);
create index if not exists idx_variants_category on public.item_variants(category_id);

create trigger trg_item_variants_updated_at
  before update on public.item_variants
  for each row execute function public.set_updated_at();

-- 14. inventory
create table if not exists public.inventory (
  id uuid primary key default gen_random_uuid(),
  variant_id uuid not null unique references public.item_variants(id) on delete cascade,
  quantity numeric(12,3) not null default 0 check (quantity >= 0),
  low_stock_threshold numeric(12,3) not null default 5 check (low_stock_threshold >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger trg_inventory_updated_at
  before update on public.inventory
  for each row execute function public.set_updated_at();

-- 15. inventory_transactions
create table if not exists public.inventory_transactions (
  id uuid primary key default gen_random_uuid(),
  variant_id uuid not null references public.item_variants(id) on delete cascade,
  tx_type text not null check (tx_type in ('stock_in', 'stock_out', 'adjustment', 'sale', 'sale_reversal')),
  quantity_change numeric(12,3) not null,
  balance_after numeric(12,3) not null,
  reference_type text default '',
  reference_id uuid,
  notes text default '',
  created_by uuid references public.admin_users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_inv_tx_variant on public.inventory_transactions(variant_id);
create index if not exists idx_inv_tx_created on public.inventory_transactions(created_at desc);

-- 16. bills
create table if not exists public.bills (
  id uuid primary key default gen_random_uuid(),
  bill_number text not null unique default ('SJ-' || lpad(nextval('public.bill_number_seq')::text, 5, '0')),
  bill_date timestamptz not null default now(),
  lead_id uuid references public.leads(id) on delete set null,
  customer_id uuid references public.customers(id) on delete set null,
  customer_name text not null,
  customer_phone text not null,
  rm_id uuid references public.employees(id) on delete set null,
  receptionist_id uuid references public.employees(id) on delete set null,
  consultant_id uuid references public.employees(id) on delete set null,
  cashier_id uuid references public.employees(id) on delete set null,
  subtotal numeric(14,2) not null default 0,
  total_discount numeric(14,2) not null default 0,
  total_value_addition numeric(14,2) not null default 0,
  taxable_amount numeric(14,2) not null default 0,
  gst_amount numeric(14,2) not null default 0,
  round_off numeric(10,2) not null default 0,
  final_amount numeric(14,2) not null default 0,
  paid_amount numeric(14,2) not null default 0,
  payment_status text not null default 'unpaid' check (payment_status in ('unpaid', 'partial', 'paid')),
  status text not null default 'confirmed' check (status in ('draft', 'confirmed', 'cancelled')),
  notes text default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_bills_date on public.bills(bill_date desc);
create index if not exists idx_bills_customer_phone on public.bills(customer_phone);
create index if not exists idx_bills_payment_status on public.bills(payment_status);

create trigger trg_bills_updated_at
  before update on public.bills
  for each row execute function public.set_updated_at();

-- 17. bill_items (employee assignment per bill item!)
create table if not exists public.bill_items (
  id uuid primary key default gen_random_uuid(),
  bill_id uuid not null references public.bills(id) on delete cascade,
  category_id uuid references public.categories(id) on delete set null,
  item_id uuid references public.items(id) on delete set null,
  variant_id uuid references public.item_variants(id) on delete set null,
  category_name text not null,
  item_name text not null,
  variant_name text not null,
  hsn_code text default '',
  unit text not null default 'PC',
  pricing_mode text not null default 'fixed',
  quantity numeric(12,3) not null check (quantity > 0),
  weight_grams numeric(10,3) not null default 0,
  unit_price numeric(12,2) not null,
  gross_amount numeric(14,2) not null,
  discount_percent numeric(5,2) not null default 0,
  discount_amount numeric(14,2) not null default 0,
  value_addition_percent numeric(5,2) not null default 0,
  value_addition_amount numeric(14,2) not null default 0,
  taxable_amount numeric(14,2) not null,
  gst_percent numeric(5,2) not null,
  gst_amount numeric(14,2) not null,
  final_amount numeric(14,2) not null,
  incentive_pool numeric(14,2) not null default 0,
  salesman_id uuid references public.employees(id) on delete set null,
  helper_id uuid references public.employees(id) on delete set null,
  assembler_id uuid references public.employees(id) on delete set null,
  team_id uuid references public.teams(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_bill_items_bill on public.bill_items(bill_id);
create index if not exists idx_bill_items_item on public.bill_items(item_id);
create index if not exists idx_bill_items_category on public.bill_items(category_id);
create index if not exists idx_bill_items_team on public.bill_items(team_id);

-- 18. payments
create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  bill_id uuid not null references public.bills(id) on delete cascade,
  method text not null check (method in ('cash', 'upi', 'bank_transfer', 'card')),
  amount numeric(14,2) not null check (amount > 0),
  reference_no text default '',
  notes text default '',
  paid_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_payments_bill on public.payments(bill_id);
create index if not exists idx_payments_paid_at on public.payments(paid_at desc);

-- 19. incentive_settings (configurable distribution — never hardcoded!)
create table if not exists public.incentive_settings (
  id uuid primary key default gen_random_uuid(),
  role_code text not null,
  role_name text not null,
  item_id uuid references public.items(id) on delete cascade,
  percentage numeric(6,3) not null default 0 check (percentage >= 0 and percentage <= 100),
  per_piece_amount numeric(12,2) not null default 0 check (per_piece_amount >= 0),
  incentive_base text not null default 'variant_pool'
    check (incentive_base in ('variant_pool', 'taxable_amount', 'final_amount', 'per_piece')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists idx_incentive_settings_global_role
  on public.incentive_settings(role_code)
  where item_id is null;

create trigger trg_incentive_settings_updated_at
  before update on public.incentive_settings
  for each row execute function public.set_updated_at();

-- 20. incentive_transactions
create table if not exists public.incentive_transactions (
  id uuid primary key default gen_random_uuid(),
  bill_id uuid references public.bills(id) on delete cascade,
  bill_item_id uuid references public.bill_items(id) on delete cascade,
  bill_number text not null,
  employee_id uuid references public.employees(id) on delete set null,
  employee_name text not null,
  role_code text not null,
  role_name text not null,
  team_id uuid references public.teams(id) on delete set null,
  team_name text default '',
  item_id uuid references public.items(id) on delete set null,
  item_name text default '',
  category_id uuid references public.categories(id) on delete set null,
  category_name text default '',
  base_amount numeric(14,2) not null default 0,
  percentage_applied numeric(6,3) not null default 0,
  amount numeric(14,2) not null,
  status text not null default 'pending' check (status in ('pending', 'paid', 'reversed')),
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_inc_tx_created on public.incentive_transactions(created_at desc);
create index if not exists idx_inc_tx_employee on public.incentive_transactions(employee_id);
create index if not exists idx_inc_tx_team on public.incentive_transactions(team_id);
create index if not exists idx_inc_tx_bill on public.incentive_transactions(bill_id);
create index if not exists idx_inc_tx_status on public.incentive_transactions(status);

create trigger trg_incentive_transactions_updated_at
  before update on public.incentive_transactions
  for each row execute function public.set_updated_at();

-- ============================================================================
-- Seed ONLY master reference definitions (NOT fake business transactions!)
-- ============================================================================
insert into public.roles (name, code, access_type, description) values
  ('RM – Admin', 'rm', 'admin', 'Relationship Manager / Admin oversight'),
  ('Receptionist', 'receptionist', 'front_desk', 'Customer walk-in & lead capture'),
  ('Consultant', 'consultant', 'sales', 'Jewellery requirement consultation'),
  ('Salesman', 'salesman', 'sales', 'Showroom counter sales'),
  ('Helper', 'helper', 'support', 'Counter & display assistance'),
  ('Assembler', 'assembler', 'support', 'Packing, polishing & assembly'),
  ('Cashier', 'cashier', 'billing', 'Payment collection & checkout')
on conflict (code) do nothing;

insert into public.permissions (key, label, module) values
  ('dashboard.view', 'View Dashboard', 'dashboard'),
  ('users.manage', 'Manage Employees', 'users'),
  ('roles.manage', 'Manage Roles', 'roles'),
  ('teams.manage', 'Manage Teams', 'teams'),
  ('leads.manage', 'Manage Leads', 'leads'),
  ('catalog.manage', 'Manage Categories/Items/Variants', 'catalog'),
  ('inventory.manage', 'Manage Inventory', 'inventory'),
  ('billing.manage', 'Create & Manage Bills', 'billing'),
  ('payments.manage', 'Collect Payments', 'payments'),
  ('incentives.manage', 'Configure & Settle Incentives', 'incentives'),
  ('reports.view', 'View & Export Reports', 'reports')
on conflict (key) do nothing;

-- Reference initial incentive distribution (Total = 100%)
insert into public.incentive_settings (role_code, role_name, percentage, incentive_base) values
  ('rm', 'RM – Admin', 0.000, 'variant_pool'),
  ('receptionist', 'Receptionist', 10.000, 'variant_pool'),
  ('consultant', 'Consultant', 20.000, 'variant_pool'),
  ('salesman', 'Salesman', 50.000, 'variant_pool'),
  ('helper', 'Helper', 9.500, 'variant_pool'),
  ('assembler', 'Assembler', 9.500, 'variant_pool'),
  ('cashier', 'Cashier', 1.000, 'variant_pool')
on conflict do nothing;

-- Master jewellery categories (editable/deactivatable by admin)
insert into public.categories (name, description) values
  ('Artificial Jewellery', 'Fashion and imitation jewellery'),
  ('Silver Jewellery', 'Sterling and traditional silver ornaments'),
  ('Gold Jewellery', 'Hallmarked gold jewellery'),
  ('Diamond Jewellery', 'Certified diamond ornaments'),
  ('MMTC Silver', 'MMTC-PAMP silver coins and bars'),
  ('MMTC Gold', 'MMTC-PAMP gold coins and bars')
on conflict (name) do nothing;

-- ============================================================================
-- Strict Admin-Only Row Level Security (Phase 1)
-- ============================================================================
do $$
declare
  tbl text;
begin
  foreach tbl in array array[
    'admin_users','roles','permissions','role_permissions','employees',
    'teams','team_members','customers','leads','lead_assignments',
    'categories','items','item_variants','inventory','inventory_transactions',
    'bills','bill_items','payments','incentive_settings','incentive_transactions'
  ]
  loop
    execute format('alter table public.%I enable row level security;', tbl);
    execute format('drop policy if exists "admin_all_%s" on public.%I;', tbl, tbl);
    execute format(
      'create policy "admin_all_%s" on public.%I for all to authenticated using (public.is_active_admin()) with check (public.is_active_admin());',
      tbl, tbl
    );
  end loop;
end $$;

-- Allow newly signed-in user to read their own admin_users record to verify access
drop policy if exists "admin_read_self" on public.admin_users;
create policy "admin_read_self" on public.admin_users
  for select to authenticated
  using (auth_user_id = auth.uid());

-- Storage buckets for employee photo & KYC docs (Aadhaar, PAN)
insert into storage.buckets (id, name, public)
values ('employee-media', 'employee-media', false)
on conflict (id) do nothing;

drop policy if exists "admin_storage_all" on storage.objects;
create policy "admin_storage_all" on storage.objects
  for all to authenticated
  using (bucket_id = 'employee-media' and public.is_active_admin())
  with check (bucket_id = 'employee-media' and public.is_active_admin());
