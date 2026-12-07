-- CONNECT LIBERIA — RELEASE SECURITY + IDENTITY VERIFICATION
-- REVIEWED PROPOSAL ONLY. NOT EXECUTED ON THE LIVE PROJECT.
-- Based on read-only inspection of the existing Supabase schema on 2026-12-07.
--
-- Apply ONLY to a disposable/staging branch after reviewing this complete file.
-- Before production: create a fresh backup, test with 2 normal users + 1 admin,
-- verify private schema is NOT in Data API exposed schemas, and run Supabase advisors.
--
-- This script does not delete existing users, posts, messages, listings, or files.
-- It tightens selected RLS policies, adds identity metadata, and creates a private
-- identity-document bucket. Auth leaked-password protection is a Dashboard setting,
-- not changed by this SQL. See AUTH-RELEASE-CHECKLIST.md.

begin;

-- A) Private, narrowly scoped administrator predicate.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create or replace function private.is_connect_liberia_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select (select auth.uid()) is not null
     and exists (
       select 1
       from public.admin_users a
       where a.user_id = (select auth.uid())
     );
$function$;
revoke all on function private.is_connect_liberia_admin() from public, anon;
grant execute on function private.is_connect_liberia_admin() to authenticated;

-- B) Fix the recursive admin_users SELECT policy.
drop policy if exists "Admins can view admin records" on public.admin_users;
create policy "Users can view own admin record or admins can view admin records"
on public.admin_users
for select
to authenticated
using (
  user_id = (select auth.uid())
  or (select private.is_connect_liberia_admin())
);

-- C) Replace every audited policy reference to the old exposed helper.
alter policy "Admins can review business applications"
on public.business_verifications
using ((select private.is_connect_liberia_admin()))
with check ((select private.is_connect_liberia_admin()));

alter policy "Owners and admins can view business applications"
on public.business_verifications
using (
  owner_id = (select auth.uid())
  or (select private.is_connect_liberia_admin())
);

alter policy "Admins can update business listings"
on public.marketplace_listings
using ((select private.is_connect_liberia_admin()))
with check ((select private.is_connect_liberia_admin()));

-- Keep public listing visibility separate from authenticated seller/admin access.
drop policy if exists "Public can view products and approved businesses"
on public.marketplace_listings;
create policy "Public can view products and approved businesses"
on public.marketplace_listings
for select
to public
using (
  (
    status = 'active'
    and (
      listing_type is distinct from 'business'
      or business_verification_status = any (array['not_required','approved']::text[])
    )
  )
  or seller_id = (select auth.uid())
);

drop policy if exists "Sellers and admins can view their marketplace listings"
on public.marketplace_listings;
create policy "Sellers and admins can view their marketplace listings"
on public.marketplace_listings
for select
to authenticated
using (
  seller_id = (select auth.uid())
  or (select private.is_connect_liberia_admin())
);

-- Public sees only active/approved business branches; authenticated sellers/admins
-- can also inspect unpublished branch records for their own listings.
drop policy if exists "Public can view business branches" on public.marketplace_branches;
create policy "Public can view business branches"
on public.marketplace_branches
for select
to public
using (
  exists (
    select 1 from public.marketplace_listings l
    where l.id = marketplace_branches.listing_id
      and l.status = 'active'
      and (
        l.listing_type is distinct from 'business'
        or l.business_verification_status = 'approved'
      )
  )
);

drop policy if exists "Sellers and admins can view business branches"
on public.marketplace_branches;
create policy "Sellers and admins can view business branches"
on public.marketplace_branches
for select
to authenticated
using (
  exists (
    select 1 from public.marketplace_listings l
    where l.id = marketplace_branches.listing_id
      and (
        l.seller_id = (select auth.uid())
        or (select private.is_connect_liberia_admin())
      )
  )
);

drop policy if exists "Public can view listing photos" on public.marketplace_listing_photos;
create policy "Public can view listing photos"
on public.marketplace_listing_photos
for select
to public
using (
  exists (
    select 1 from public.marketplace_listings l
    where l.id = marketplace_listing_photos.listing_id
      and l.status = 'active'
      and (
        l.listing_type is distinct from 'business'
        or l.business_verification_status = 'approved'
      )
  )
);

drop policy if exists "Sellers and admins can view listing photos"
on public.marketplace_listing_photos;
create policy "Sellers and admins can view listing photos"
on public.marketplace_listing_photos
for select
to authenticated
using (
  exists (
    select 1 from public.marketplace_listings l
    where l.id = marketplace_listing_photos.listing_id
      and (
        l.seller_id = (select auth.uid())
        or (select private.is_connect_liberia_admin())
      )
  )
);

-- Business proof documents are already private. Replace their public-helper calls.
alter policy "Business owners and admins can read proof documents"
on storage.objects
using (
  bucket_id = 'business-registration-documents'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or (select private.is_connect_liberia_admin())
  )
);

alter policy "Business owners can delete their proof documents"
on storage.objects
using (
  bucket_id = 'business-registration-documents'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or (select private.is_connect_liberia_admin())
  )
);

-- Update the existing business-approval trigger to use the private helper.
create or replace function public.protect_business_approval()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if (select private.is_connect_liberia_admin()) then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.listing_type = 'business' then
      new.business_verification_status := 'not_required';
    end if;
  else
    if old.listing_type = 'business'
       and old.business_verification_status = 'pending'
       and new.category is distinct from old.category then
      raise exception 'A pending business document review cannot change category';
    end if;

    if new.business_verification_status is distinct from old.business_verification_status then
      raise exception 'Only administrators can change business verification status';
    end if;

    if new.listing_type = 'business'
       and old.listing_type is distinct from 'business' then
      new.business_verification_status := 'not_required';
    end if;
  end if;

  return new;
end;
$function$;
revoke all on function public.protect_business_approval() from public, anon, authenticated;

-- Also pin the auth.users admin-assignment trigger to an empty search_path.
create or replace function public.assign_connect_liberia_admin()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if lower(coalesce(new.email, '')) = 'myinternetproject2026@gmail.com' then
    insert into public.admin_users(user_id, email, role)
    values (new.id, lower(new.email), 'super_admin')
    on conflict (user_id)
    do update set email = excluded.email, role = 'super_admin';
  end if;
  return new;
end;
$function$;
revoke all on function public.assign_connect_liberia_admin() from public, anon, authenticated;

-- Stop using the old public SECURITY DEFINER helper after all policies/triggers
-- have been moved to private.is_connect_liberia_admin().
revoke all on function public.is_connect_liberia_admin() from public, anon, authenticated;

-- D) Remove audited overly broad client policies.
-- No client-side notification INSERT exists in the reviewed website code.
-- Trusted backend code using the service role can still create notifications.
drop policy if exists "Users can receive notifications" on public.notifications;

-- Group creators may create their own admin membership; users may join public
-- groups only as members. A user cannot self-join a private group or assign
-- themselves an admin role in someone else's group.
drop policy if exists "Users can join groups" on public.group_members;
create policy "Creators create admin membership and users join public groups"
on public.group_members
for insert
to authenticated
with check (
  user_id = (select auth.uid())
  and (
    (
      role = 'admin'
      and exists (
        select 1 from public.groups g
        where g.id = group_id
          and g.creator_id = (select auth.uid())
      )
    )
    or
    (
      role = 'member'
      and exists (
        select 1 from public.groups g
        where g.id = group_id
          and g.is_private = false
      )
    )
  )
);

-- Remove the broad media-upload policy only if the owner-folder policy is present.
do $check_media_policy$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'Users upload their own Connect Liberia media'
  ) then
    raise exception 'Owner-folder media upload policy missing; refusing to remove broad upload policy.';
  end if;
end
$check_media_policy$;
drop policy if exists "Authenticated users can upload media" on storage.objects;

-- E) Identity verification schema and private document storage.
alter table public.identity_verifications enable row level security;
alter table public.identity_verifications
  add column if not exists document_path text,
  add column if not exists reviewed_by uuid references public.profiles(id) on delete set null,
  add column if not exists rejection_reason text;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'identity-verification-documents',
  'identity-verification-documents',
  false,
  10485760,
  array['application/pdf','image/jpeg','image/png']::text[]
)
on conflict (id) do nothing;

do $check_identity_bucket$
declare bucket_public boolean; bucket_limit bigint; bucket_types text[];
begin
  select public, file_size_limit, allowed_mime_types
    into bucket_public, bucket_limit, bucket_types
  from storage.buckets
  where id = 'identity-verification-documents';

  if not found
     or bucket_public is distinct from false
     or bucket_limit is distinct from 10485760
     or not (bucket_types @> array['application/pdf','image/jpeg','image/png']::text[]) then
    raise exception 'Identity bucket must be private, 10 MB maximum, and accept PDF/JPEG/PNG. Review its settings manually.';
  end if;
end
$check_identity_bucket$;

-- A trigger makes status transitions server-enforced. Ordinary users can only
-- create a pending record or attach a document to a legacy empty/rejected row.
-- Only admins can set verified/rejected and review metadata.
create or replace function private.guard_identity_verification_status()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $function$
declare requester uuid;
begin
  requester := (select auth.uid());

  if (select private.is_connect_liberia_admin()) then
    return new;
  end if;

  if requester is null or new.user_id <> requester then
    raise exception 'You may submit identity verification only for your own account.';
  end if;

  if tg_op = 'INSERT' then
    if new.document_path is null
       or split_part(new.document_path, '/', 1) <> requester::text
       or nullif(btrim(new.document_country), '') is null then
      raise exception 'A valid country and a document in your own private folder are required.';
    end if;
    new.verification_status := 'pending';
    new.reviewed_at := null;
    new.reviewed_by := null;
    new.rejection_reason := null;
    new.submitted_at := now();
    return new;
  end if;

  if old.user_id <> requester
     or not ((old.verification_status = 'pending' and old.document_path is null) or old.verification_status = 'rejected')
     or new.verification_status <> 'pending'
     or new.document_path is null
     or split_part(new.document_path, '/', 1) <> requester::text
     or nullif(btrim(new.document_country), '') is null then
    raise exception 'You may only attach a new document to an incomplete or rejected verification record.';
  end if;

  new.reviewed_at := null;
  new.reviewed_by := null;
  new.rejection_reason := null;
  new.submitted_at := now();
  return new;
end;
$function$;
revoke all on function private.guard_identity_verification_status() from public, anon, authenticated;
grant execute on function private.guard_identity_verification_status() to authenticated;

drop trigger if exists guard_identity_verification_status on public.identity_verifications;
create trigger guard_identity_verification_status
before insert or update on public.identity_verifications
for each row execute function private.guard_identity_verification_status();

-- Existing user-owned SELECT and INSERT policies remain in place.
drop policy if exists "Admins can read identity verifications" on public.identity_verifications;
create policy "Admins can read identity verifications"
on public.identity_verifications
for select
to authenticated
using ((select private.is_connect_liberia_admin()));

drop policy if exists "Users can update incomplete or rejected identity verification"
on public.identity_verifications;
create policy "Users can update incomplete or rejected identity verification"
on public.identity_verifications
for update
to authenticated
using (
  user_id = (select auth.uid())
  and ((verification_status = 'pending' and document_path is null) or verification_status = 'rejected')
)
with check (
  user_id = (select auth.uid())
  and verification_status = 'pending'
);

drop policy if exists "Admins can update identity verification status"
on public.identity_verifications;
create policy "Admins can update identity verification status"
on public.identity_verifications
for update
to authenticated
using ((select private.is_connect_liberia_admin()))
with check ((select private.is_connect_liberia_admin()));

-- Owners may remove only unlinked uploads (e.g. after a failed submission or replacement).
-- A document currently referenced by their verification row cannot be deleted.
drop policy if exists "Identity owners can delete unlinked documents" on storage.objects;
create policy "Identity owners can delete unlinked documents"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'identity-verification-documents'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and not exists (
    select 1 from public.identity_verifications v
    where v.user_id = (select auth.uid())
      and v.document_path = name
  )
);

-- Private object policies: owner can upload/read only their UUID folder;
-- administrators can read documents for review. No public read/delete policy.
drop policy if exists "Identity owners upload their own documents" on storage.objects;
create policy "Identity owners upload their own documents"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'identity-verification-documents'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Identity owners and admins read documents" on storage.objects;
create policy "Identity owners and admins read documents"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'identity-verification-documents'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or (select private.is_connect_liberia_admin())
  )
);

-- Verify no RLS policy still calls the old exposed helper before revoking it.
do $verify_old_helper$
begin
  if exists (
    select 1
    from pg_policies
    where coalesce(qual, '') like '%public.is_connect_liberia_admin()%'
       or coalesce(with_check, '') like '%public.is_connect_liberia_admin()%'
       or coalesce(qual, '') like '% is_connect_liberia_admin()%'
       or coalesce(with_check, '') like '% is_connect_liberia_admin()%'
  ) then
    raise exception 'A policy still references the old admin helper. Inspect pg_policies before proceeding.';
  end if;
end
$verify_old_helper$;

commit;

-- REQUIRED MANUAL AUTH SETTING:
-- Supabase Dashboard > Authentication > Security and Protection:
-- enable leaked password protection. This is an Auth setting, not SQL.
--
-- REQUIRED STAGING TESTS:
-- 1. Ordinary user can view only their own admin_users row; admin can view admin list.
--    No infinite recursion error. Anon cannot execute either admin helper.
-- 2. Non-admin cannot approve business verification or modify listing approval status.
--    Admin can review businesses and open private business proof files.
-- 3. Public can view active products/approved businesses, but not unpublished business
--    records, branch data, or listing photos. Owner/admin can view their own unpublished.
-- 4. Creator can create admin membership in own group; user can join public group as
--    member; user cannot self-join private group or promote themselves.
-- 5. Authenticated user cannot insert arbitrary notifications.
-- 6. User A can upload/read only A's identity document; user B and anon cannot read it.
--    Admin can create a 5-minute signed URL and open it. Bucket remains private.
-- 7. User can submit only their own pending identity record. User cannot update pending
--    or verified status, or approve themselves. Rejected/incomplete records can resubmit.
-- 8. Admin can mark verified/rejected and add rejection reason; status persists.
-- 9. Test passport, national/government ID, driver's licence, and other accepted
--    government ID from the user's own country. Do not require Liberian ID internationally.
-- 10. Test file limits/type validation: PDF/JPEG/PNG, max 10 MB.
-- 11. Run Supabase Security Advisor and Performance Advisor. Review every remaining warning.
