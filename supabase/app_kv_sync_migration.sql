-- Shared key-value sync table for app-wide metadata previously stored only
-- in local SharedPreferences (bill versions, approvals, drafts, category order,
-- variant calculation metadata, etc.).

create table if not exists public.app_settings_store (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.app_settings_store enable row level security;

drop policy if exists "app_settings_store_select" on public.app_settings_store;
create policy "app_settings_store_select"
  on public.app_settings_store for select
  using (true);

drop policy if exists "app_settings_store_upsert" on public.app_settings_store;
create policy "app_settings_store_upsert"
  on public.app_settings_store for insert
  with check (true);

drop policy if exists "app_settings_store_update" on public.app_settings_store;
create policy "app_settings_store_update"
  on public.app_settings_store for update
  using (true)
  with check (true);
