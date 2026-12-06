-- Connect Liberia optional daily habits profile feature.
-- PROPOSAL ONLY: review and test on staging before running in Supabase.
begin;

create table if not exists public.profile_habits (
  user_id uuid primary key references auth.users(id) on delete cascade,
  habits text[] not null default '{}',
  is_public boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profile_habits_max_items check (cardinality(habits) <= 20),
  constraint profile_habits_item_length check (
    not exists (select 1 from unnest(habits) h where length(trim(h)) = 0 or length(h) > 60)
  )
);

alter table public.profile_habits enable row level security;

drop policy if exists "Users read own or public daily habits" on public.profile_habits;
create policy "Users read own or public daily habits"
on public.profile_habits for select to authenticated
using (user_id = auth.uid() or is_public = true);

drop policy if exists "Users insert own daily habits" on public.profile_habits;
create policy "Users insert own daily habits"
on public.profile_habits for insert to authenticated
with check (user_id = auth.uid());

drop policy if exists "Users update own daily habits" on public.profile_habits;
create policy "Users update own daily habits"
on public.profile_habits for update to authenticated
using (user_id = auth.uid())
with check (user_id = auth.uid());

drop policy if exists "Users delete own daily habits" on public.profile_habits;
create policy "Users delete own daily habits"
on public.profile_habits for delete to authenticated
using (user_id = auth.uid());

grant select, insert, update, delete on public.profile_habits to authenticated;

comment on table public.profile_habits is
  'Optional everyday habits selected by the profile owner. Private by default; owner controls public visibility.';

commit;
