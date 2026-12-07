-- Connect Liberia: SECURITY HARDENING MIGRATION PROPOSAL
-- Prepared from the read-only Supabase audit supplied on 2026-12-05.
-- IMPORTANT: PROPOSAL ONLY. NOT EXECUTED.
-- Test on a separate staging project with ordinary and administrator accounts
-- before applying to production. Take a database backup first.
--
-- This migration changes policies and adds identity-document storage metadata.
-- It does not delete user records, posts, messages, listings, or uploaded files.

begin;

-- 1) Stop authenticated clients from fabricating notifications for any user.
-- The audited client INSERT policy had WITH CHECK (true). Notification creation
-- must instead happen in trusted server-side code using a secret kept server-side.
drop policy if exists "Users can receive notifications" on public.notifications;

-- 2) Restrict self-service group membership to public groups only.
drop policy if exists "Users can join groups" on public.group_members;
create policy "Users can join public groups"
on public.group_members
for insert to authenticated
with check (
  user_id = (select auth.uid())
  and exists (
    select 1 from public.groups g
    where g.id = group_id and g.is_private = false
  )
);

-- 3) Remove broad media upload policy after confirming the owner-folder policy exists.
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname='storage' and tablename='objects'
      and policyname='Users upload their own Connect Liberia media'
  ) then
    raise exception 'Owner-folder media upload policy missing; refusing to remove broad policy.';
  end if;
end
$$;
drop policy if exists "Authenticated users can upload media" on storage.objects;

-- 4) Fix admin_users self-reference recursion using the audited SECURITY DEFINER helper.
-- The helper is owned by postgres, SECURITY DEFINER, and has search_path=public.
drop policy if exists "Admins can view admin records" on public.admin_users;
create policy "Users can view own admin record"
on public.admin_users
for select to authenticated
using (user_id = (select auth.uid()));
create policy "Admins can view admin records through helper"
on public.admin_users
for select to authenticated
using ((select public.is_connect_liberia_admin()));

-- 5) Allow administrators to review submitted reports without exposing reports to users.
drop policy if exists "Admins can view submitted reports" on public.reports;
create policy "Admins can view submitted reports"
on public.reports
for select to authenticated
using ((select public.is_connect_liberia_admin()));

-- 6) Prepare identity-document storage and record path.
alter table public.identity_verifications
  add column if not exists document_path text;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'identity-verification-documents',
  'identity-verification-documents',
  false,
  10485760,
  array['image/jpeg','image/png','application/pdf']::text[]
)
on conflict (id) do nothing;

do $$
declare bucket_public boolean; bucket_limit bigint; bucket_types text[];
begin
  select public, file_size_limit, allowed_mime_types
    into bucket_public, bucket_limit, bucket_types
  from storage.buckets
  where id='identity-verification-documents';

  if not found
     or bucket_public is distinct from false
     or bucket_limit is distinct from 10485760
     or not (bucket_types @> array['image/jpeg','image/png','application/pdf']::text[]) then
    raise exception 'Identity bucket does not match required private 10 MB PDF/JPEG/PNG settings.';
  end if;
end
$$;

-- Ordinary users may submit their own pending record only, and may not later
-- edit/approve/reject it. Administrators use the audited helper for review.
create or replace function public.guard_identity_verification_status()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, auth
set row_security = off
as $$
declare requester uuid;
begin
  requester := auth.uid();

  if public.is_connect_liberia_admin() then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if requester is null or new.user_id <> requester then
      raise exception 'You may submit identity verification only for your own account.';
    end if;
    if new.document_path is null
       or split_part(new.document_path, '/', 1) <> requester::text then
      raise exception 'Identity document must be stored in your own private folder.';
    end if;
    new.verification_status := 'pending';
    new.reviewed_at := null;
    return new;
  end if;

  raise exception 'Only an administrator can change an identity verification record.';
end;
$$;

drop trigger if exists guard_identity_verification_status on public.identity_verifications;
create trigger guard_identity_verification_status
before insert or update on public.identity_verifications
for each row execute function public.guard_identity_verification_status();

drop policy if exists "Admins can read identity verifications" on public.identity_verifications;
create policy "Admins can read identity verifications"
on public.identity_verifications
for select to authenticated
using ((select public.is_connect_liberia_admin()));

drop policy if exists "Admins can update identity verification status" on public.identity_verifications;
create policy "Admins can update identity verification status"
on public.identity_verifications
for update to authenticated
using ((select public.is_connect_liberia_admin()))
with check ((select public.is_connect_liberia_admin()));

-- Private identity-document objects: users upload/read only within their UUID folder;
-- administrators may read for review. No public-read or end-user delete policy.
drop policy if exists "Identity owners upload their own documents" on storage.objects;
create policy "Identity owners upload their own documents"
on storage.objects
for insert to authenticated
with check (
  bucket_id='identity-verification-documents'
  and (storage.foldername(name))[1]=(select auth.uid())::text
);

drop policy if exists "Identity owners and admins read documents" on storage.objects;
create policy "Identity owners and admins read documents"
on storage.objects
for select to authenticated
using (
  bucket_id='identity-verification-documents'
  and (
    (storage.foldername(name))[1]=(select auth.uid())::text
    or (select public.is_connect_liberia_admin())
  )
);

commit;

-- REQUIRED BEFORE PRODUCTION:
-- * Test public group join succeeds; private group self-join fails.
-- * Test user A cannot upload media into user B's folder.
-- * Test ordinary users cannot insert notifications directly.
-- * Test the backend notification sender uses a server-only credential.
-- * Test admin_users SELECT works for a normal user (own record) and admin
--   without recursion errors.
-- * Test an admin can read reports; ordinary users can read only their own.
-- * Test identity owner can upload/read own PDF/JPEG/PNG (max 10 MB), cannot
--   read another user's document, and cannot edit verification status.
-- * Test admin can read documents and set verified/rejected status.
-- * Verify admin helper behavior with a non-admin and an admin account.
-- * The website must store document_path as <auth.uid()>/<unique-filename>,
--   never a public URL. Keep identity upload UI disabled until these tests pass.
-- * International users may submit a passport, national/government ID card,
--   driver's licence, or other recognized government ID issued by their own country.
