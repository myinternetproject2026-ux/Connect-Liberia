-- Connect Liberia social profile and friend-request tables
-- Reviewed against the current website code on modernization-work-2026-12-05.
-- Creates only these three new tables and their RLS policies.
-- Does not alter existing profiles, followers, notifications, groups, or other tables.
-- Back up the Supabase project before applying. Test on a separate staging project first if available.

begin;

-- 1) Friend requests. Followers remain a separate relationship.
create table if not exists public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references auth.users(id) on delete cascade,
  receiver_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint friend_requests_no_self check (sender_id <> receiver_id),
  constraint friend_requests_unique_pair unique (sender_id, receiver_id)
);

create index if not exists friend_requests_receiver_status_idx
  on public.friend_requests (receiver_id, status, created_at desc);
create index if not exists friend_requests_sender_status_idx
  on public.friend_requests (sender_id, status, created_at desc);

alter table public.friend_requests enable row level security;

drop policy if exists "Participants can read friend requests" on public.friend_requests;
create policy "Participants can read friend requests"
  on public.friend_requests for select to authenticated
  using (auth.uid() = sender_id or auth.uid() = receiver_id);

drop policy if exists "Members can send friend requests" on public.friend_requests;
create policy "Members can send friend requests"
  on public.friend_requests for insert to authenticated
  with check (
    auth.uid() = sender_id
    and sender_id <> receiver_id
    and status = 'pending'
  );

drop policy if exists "Recipients can respond to pending requests" on public.friend_requests;
create policy "Recipients can respond to pending requests"
  on public.friend_requests for update to authenticated
  using (auth.uid() = receiver_id and status = 'pending')
  with check (
    auth.uid() = receiver_id
    and status in ('accepted', 'declined')
  );

drop policy if exists "Senders can cancel pending requests" on public.friend_requests;
create policy "Senders can cancel pending requests"
  on public.friend_requests for delete to authenticated
  using (auth.uid() = sender_id and status = 'pending');

-- Prevent a recipient from changing the sender, receiver, or creation time
-- while responding. Only pending -> accepted/declined is permitted.
create or replace function public.connect_liberia_guard_friend_request_update()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
  if new.id is distinct from old.id
     or new.sender_id is distinct from old.sender_id
     or new.receiver_id is distinct from old.receiver_id
     or new.created_at is distinct from old.created_at then
    raise exception 'Friend request participants and creation time cannot be changed';
  end if;

  if old.status <> 'pending' or new.status not in ('accepted', 'declined') then
    raise exception 'Only a pending friend request can be accepted or declined';
  end if;

  new.updated_at := pg_catalog.now();
  return new;
end;
$$;

drop trigger if exists connect_liberia_guard_friend_request_update
  on public.friend_requests;
create trigger connect_liberia_guard_friend_request_update
  before update on public.friend_requests
  for each row execute function public.connect_liberia_guard_friend_request_update();

revoke all on table public.friend_requests from anon;
grant select, insert, update, delete on table public.friend_requests to authenticated;

comment on table public.friend_requests is
  'Connect Liberia friend requests. Accepted rows represent friendships; followers remains a separate follow relationship.';

-- 2) Optional daily habits. Private unless the owner explicitly opts in.
create table if not exists public.profile_habits (
  user_id uuid primary key references auth.users(id) on delete cascade,
  habits text[] not null default '{}',
  is_public boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profile_habits_max_items check (cardinality(habits) <= 20),
  constraint profile_habits_no_null_items check (array_position(habits, null) is null)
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

revoke all on table public.profile_habits from anon;
grant select, insert, update, delete on table public.profile_habits to authenticated;

comment on table public.profile_habits is
  'Optional everyday habits selected by the profile owner. Private by default; owner controls public visibility.';

-- 3) Optional self-declared profile roles. These are not identity or credential verification.
create table if not exists public.profile_personalities (
  user_id uuid primary key references auth.users(id) on delete cascade,
  roles text[] not null default '{}',
  is_public boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profile_personalities_max_roles check (cardinality(roles) <= 5),
  constraint profile_personalities_no_null_items check (array_position(roles, null) is null),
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

revoke all on table public.profile_personalities from anon;
grant select, insert, update, delete on table public.profile_personalities to authenticated;

comment on table public.profile_personalities is
  'Optional self-declared profile roles. Private by default; public display requires explicit owner consent. Roles are not verified by this table.';

commit;
