-- Run in the SQL Editor of the Supabase project configured by the app.
-- Safe to run again if the table or policies already exist.
create table if not exists public.lead_audit_media (
  id uuid primary key default gen_random_uuid(),
  lead_id uuid not null references public.leads(id) on delete cascade,
  role_key text not null,
  employee_id uuid not null references public.employees(id),
  kind text not null check (kind in ('video', 'photo')),
  storage_path text not null unique,
  created_at timestamptz not null default now()
);

create index if not exists lead_audit_media_lead_idx
  on public.lead_audit_media (lead_id, created_at);

alter table public.lead_audit_media enable row level security;
grant select, insert on public.lead_audit_media to authenticated;

drop policy if exists lead_audit_read on public.lead_audit_media;
create policy lead_audit_read on public.lead_audit_media
  for select to authenticated
  using (public.is_active_member());

drop policy if exists lead_audit_insert on public.lead_audit_media;
create policy lead_audit_insert on public.lead_audit_media
  for insert to authenticated
  with check (
    public.is_active_member() and
    (
      exists (
        select 1 from public.admin_users a
        where a.auth_user_id = auth.uid() and a.is_active
      )
      or exists (
        select 1 from public.employees e
        where e.id = employee_id
          and e.auth_user_id = auth.uid()
          and e.is_active
      )
    )
  );

-- Ask PostgREST to discover the new table immediately.
notify pgrst, 'reload schema';

-- Check after running: this must return public.lead_audit_media.
select to_regclass('public.lead_audit_media') as audit_table;
