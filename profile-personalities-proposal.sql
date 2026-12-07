-- Connect Liberia optional profile personality / public-role feature.
-- PROPOSAL ONLY: review and test on staging before running in Supabase.
-- Roles are self-declared and private by default; this table does not verify credentials.
begin;

create table if not exists public.profile_personalities (
  user_id uuid primary key references auth.users(id) on delete cascade,
  roles text[] not null default '{}',
  is_public boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profile_personalities_max_roles check (cardinality(roles) <= 5),
  constraint profile_personalities_allowed_roles check (
    roles <@ array[
      'Political figure',
      'Church leader',
      'Pastor',
      'Imam',
      'Youth advocate',
      'Human rights advocate',
      'Lawyer',
      'Social entrepreneur / social business',
      'Individual / General public'
    ]::text[]
  )
);

alter table public.profile_personalities enable row level security;

drop policy if exists "Users read own or public profile roles" on public.profile_personalities;
create policy "Users read own or public profile roles"
on public.profile_personalities for select to authenticated
using (user_id = auth.uid() or is_public = true);

drop policy if exists "Users insert own profile roles" on public.profile_personalities;
create policy "Users insert own profile roles"
on public.profile_personalities for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "Users update own profile roles" on public.profile_personalities;
create policy "Users update own profile roles"
on public.profile_personalities for update to authenticated
using (user_id = auth.uid())
with check (user_id = auth.uid());

drop policy if exists "Users delete own profile roles" on public.profile_personalities;
create policy "Users delete own profile roles"
on public.profile_personalities for delete to authenticated
using (user_id = auth.uid());

grant select, insert, update, delete on public.profile_personalities to authenticated;

comment on table public.profile_personalities is
  'Optional self-declared profile roles. Private by default; public display requires explicit owner consent. Roles are not verified by this table.';

commit;
