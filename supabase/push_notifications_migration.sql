-- ============================================================================
-- Firebase Push Notifications (FCM Tokens & Notifications Log)
-- Run this once in Supabase -> SQL Editor
-- ============================================================================

alter table public.admin_users
  add column if not exists fcm_token text;

alter table public.employees
  add column if not exists fcm_token text;

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  target_role text,
  target_user_id uuid references auth.users(id) on delete cascade,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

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
