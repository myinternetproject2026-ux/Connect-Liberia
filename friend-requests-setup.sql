-- Connect Liberia friend requests
-- Review and apply in Supabase SQL Editor only after backing up the project.
-- This creates a dedicated friend-request workflow; it does not modify followers.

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
  with check (auth.uid() = sender_id and sender_id <> receiver_id and status = 'pending');

drop policy if exists "Recipients can respond to pending requests" on public.friend_requests;
create policy "Recipients can respond to pending requests"
  on public.friend_requests for update to authenticated
  using (auth.uid() = receiver_id and status = 'pending')
  with check (auth.uid() = receiver_id and status in ('accepted', 'declined'));

drop policy if exists "Senders can cancel pending requests" on public.friend_requests;
create policy "Senders can cancel pending requests"
  on public.friend_requests for delete to authenticated
  using (auth.uid() = sender_id and status = 'pending');

comment on table public.friend_requests is
  'Connect Liberia friend requests. Accepted rows represent friendships; followers remains a separate follow relationship.';
