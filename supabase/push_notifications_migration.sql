-- ============================================================================
-- Firebase Push Notifications (FCM Tokens & Notifications Log + Auto Triggers)
-- Run this in Supabase -> SQL Editor
-- ============================================================================

alter table public.admin_users
  add column if not exists fcm_token text;

alter table public.employees
  add column if not exists fcm_token text;

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  event_type text not null default 'general',
  target_role text,
  target_user_id uuid references auth.users(id) on delete cascade,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.notifications
  add column if not exists event_type text not null default 'general';

alter table public.notifications enable row level security;

drop policy if exists "member_read_notifications" on public.notifications;
create policy "member_read_notifications" on public.notifications
  for select to authenticated
  using (
    public.is_active_admin()
    or target_user_id = auth.uid()
    or target_user_id is null
  );

drop policy if exists "member_insert_notifications" on public.notifications;
create policy "member_insert_notifications" on public.notifications
  for insert to authenticated
  with check (public.is_active_member());

drop policy if exists "member_update_notifications" on public.notifications;
create policy "member_update_notifications" on public.notifications
  for update to authenticated
  using (
    public.is_active_admin()
    or target_user_id = auth.uid()
    or target_user_id is null
  )
  with check (
    public.is_active_admin()
    or target_user_id = auth.uid()
    or target_user_id is null
  );

-- Helper: log every important event into public.notifications automatically
create or replace function public.log_app_notification()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_title text;
  v_body text;
  v_type text;
begin
  if tg_table_name = 'leads' then
    if tg_op = 'INSERT' then
      v_type := 'lead';
      v_title := 'New Lead: ' || coalesce(new.lead_number, '');
      v_body := trim(coalesce(new.customer_name, 'Customer') || ' • ' || coalesce(new.requirement, ''));
    else
      v_type := 'lead';
      v_title := 'Lead Updated: ' || coalesce(new.lead_number, '');
      v_body := 'Status: ' || coalesce(new.status, 'new') || ' • ' || coalesce(new.customer_name, '');
    end if;
  elsif tg_table_name = 'bills' then
    v_type := 'bill';
    v_title := 'New Bill: ' || coalesce(new.bill_number, '');
    v_body := coalesce(new.customer_name, 'Walk-in') || ' • ₹' || coalesce(new.final_amount::text, '0');
  elsif tg_table_name = 'payments' then
    v_type := 'payment';
    v_title := 'Payment Received';
    v_body := '₹' || coalesce(new.amount::text, '0') || ' via ' || upper(coalesce(new.method, 'cash'));
  elsif tg_table_name = 'employees' then
    if tg_op = 'INSERT' and coalesce(new.is_active, false) = false then
      v_type := 'staff';
      v_title := 'New Staff Account Pending Approval';
      v_body := coalesce(new.full_name, 'Staff') || coalesce(' • ' || new.phone, '');
    else
      return new;
    end if;
  else
    return new;
  end if;

  insert into public.notifications (title, body, event_type, target_role, target_user_id)
  values (v_title, v_body, v_type, null, null);

  return new;
exception when others then
  return new;
end;
$$;

drop trigger if exists trg_notify_leads on public.leads;
create trigger trg_notify_leads
  after insert or update of status on public.leads
  for each row execute function public.log_app_notification();

drop trigger if exists trg_notify_bills on public.bills;
create trigger trg_notify_bills
  after insert on public.bills
  for each row execute function public.log_app_notification();

drop trigger if exists trg_notify_payments on public.payments;
create trigger trg_notify_payments
  after insert on public.payments
  for each row execute function public.log_app_notification();

drop trigger if exists trg_notify_staff_signup on public.employees;
create trigger trg_notify_staff_signup
  after insert on public.employees
  for each row execute function public.log_app_notification();

-- Enable Supabase Realtime so open apps get live permission & notification updates
alter table public.roles replica identity full;
alter table public.employees replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'roles'
  ) then
    alter publication supabase_realtime add table public.roles;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'employees'
  ) then
    alter publication supabase_realtime add table public.employees;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;
end $$;
