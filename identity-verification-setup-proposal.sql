-- Connect Liberia identity verification setup — PROPOSAL ONLY.
-- Not executed. Review on a staging project and take a fresh audit before use.
-- Creates a separate PRIVATE bucket; users cannot publish or approve their own ID.

begin;

alter table public.identity_verifications
  add column if not exists document_path text;

insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('identity-verification-documents','identity-verification-documents',false,10485760,
        array['image/jpeg','image/png','application/pdf']::text[])
on conflict (id) do nothing;

do $$
declare is_public boolean; max_bytes bigint;
begin
  select public,file_size_limit into is_public,max_bytes
  from storage.buckets where id='identity-verification-documents';
  if not found or is_public is distinct from false or max_bytes is distinct from 10485760 then
    raise exception 'Identity bucket missing or does not match the expected private 10 MB configuration; review manually.';
  end if;
end $$;

-- Non-recursive admin lookup. The function owner must be a trusted database
-- owner; FORCE ROW LEVEL SECURITY is not enabled on admin_users per the audit.
create or replace function public.is_connect_liberia_admin()
returns boolean
language sql stable security definer
set search_path=pg_catalog,public
set row_security=off
as $$
  select exists(select 1 from public.admin_users where user_id=(select auth.uid()));
$$;
revoke all on function public.is_connect_liberia_admin() from public;
grant execute on function public.is_connect_liberia_admin() to authenticated;

-- Users may insert their own pending record, but cannot update it.
create or replace function public.guard_identity_verification_status()
returns trigger
language plpgsql security definer
set search_path=pg_catalog,public
set row_security=off
as $$
begin
  if not public.is_connect_liberia_admin() then
    if tg_op='INSERT' then
      new.verification_status := 'pending';
      new.reviewed_at := null;
    else
      raise exception 'Only an administrator can update identity verification records.';
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists guard_identity_verification_status on public.identity_verifications;
create trigger guard_identity_verification_status
before insert or update on public.identity_verifications
for each row execute function public.guard_identity_verification_status();

-- Existing owner-only SELECT/INSERT policies are expected to remain in place.
drop policy if exists "Admins can read identity verifications" on public.identity_verifications;
create policy "Admins can read identity verifications"
on public.identity_verifications for select to authenticated
using ((select public.is_connect_liberia_admin()));

drop policy if exists "Admins can update identity verification status" on public.identity_verifications;
create policy "Admins can update identity verification status"
on public.identity_verifications for update to authenticated
using ((select public.is_connect_liberia_admin()))
with check ((select public.is_connect_liberia_admin()));

-- Private object storage. Owners may upload/read only inside their own UUID folder;
-- admins may read for review. No public read or user delete policy is created.
drop policy if exists "Identity owners upload their own documents" on storage.objects;
create policy "Identity owners upload their own documents"
on storage.objects for insert to authenticated
with check (
  bucket_id='identity-verification-documents'
  and (storage.foldername(name))[1]=(select auth.uid())::text
);

drop policy if exists "Identity owners and admins read documents" on storage.objects;
create policy "Identity owners and admins read documents"
on storage.objects for select to authenticated
using (
  bucket_id='identity-verification-documents'
  and (
    (storage.foldername(name))[1]=(select auth.uid())::text
    or (select public.is_connect_liberia_admin())
  )
);

commit;

-- Mandatory staging tests with two ordinary accounts and one admin:
-- 1. Owner can upload/read own file; cannot upload to another UUID folder.
-- 2. Another user and anonymous visitors cannot read the file, even by exact path.
-- 3. User can insert only their own record; submitted status is forced to pending.
-- 4. User cannot update their record or approve/reject it.
-- 5. Admin can read records/files and update status; ordinary users cannot.
--
-- Website integration must accept passport, national/government ID card,
-- driver's licence, or another recognized government ID from the user's own
-- country. Do not require non-Liberians to provide a Liberian ID.
-- Upload PDF/JPEG/PNG only, <=10 MB, to <auth.uid()>/<unique-filename>.
-- Store the private path in document_path; never create a public document URL.
-- Do not activate an account based only on a browser-side form submission.
