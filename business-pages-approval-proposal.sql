-- Connect Liberia business/community pages — PROPOSAL ONLY
-- Review against the live schema and test on a staging project before execution.
-- This file has NOT been run against Supabase.
begin;

-- SECURITY DEFINER helper avoids recursive SELECT policies on admin_users.
-- Run this migration as the trusted database owner (normally postgres).
create or replace function public.connect_liberia_is_admin()
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, public, auth
set row_security = off
as $$
  select exists (
    select 1
    from public.admin_users au
    where au.user_id = auth.uid()
  );
$$;

revoke all on function public.connect_liberia_is_admin() from public;
grant execute on function public.connect_liberia_is_admin() to authenticated;

-- Local-business exemptions are recorded by an administrator, never self-selected.
create table if not exists public.business_page_exemptions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  listing_id uuid not null references public.marketplace_listings(id) on delete cascade,
  reason text not null check (length(trim(reason)) >= 10),
  granted_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  unique (owner_id, listing_id)
);

create table if not exists public.business_pages (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  listing_id uuid references public.marketplace_listings(id) on delete set null,
  page_type text not null check (page_type in ('business','media','institution','individual_creator')),
  page_name text not null check (length(trim(page_name)) between 2 and 120),
  page_slug text not null unique check (page_slug ~ '^[a-z0-9][a-z0-9-]{1,58}[a-z0-9]$'),
  description text not null default '' check (length(description) <= 5000),
  document_path text,
  approval_status text not null default 'pending'
    check (approval_status in ('pending','approved','rejected','suspended')),
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  review_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint business_pages_listing_type_check
    check ((page_type = 'business' and listing_id is not null) or page_type <> 'business')
);

create index if not exists business_pages_owner_idx on public.business_pages(owner_id);
create index if not exists business_pages_listing_idx on public.business_pages(listing_id);
create index if not exists business_pages_approved_idx on public.business_pages(approval_status, created_at desc);

-- A page can be followed by members; owner/editor roles can be assigned by page owner/admin.
create table if not exists public.business_page_members (
  page_id uuid not null references public.business_pages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  member_role text not null default 'follower'
    check (member_role in ('follower','editor','moderator')),
  created_at timestamptz not null default now(),
  primary key (page_id, user_id)
);

alter table public.business_page_exemptions enable row level security;
alter table public.business_pages enable row level security;
alter table public.business_page_members enable row level security;

drop policy if exists "Business page exemptions owner or admin read" on public.business_page_exemptions;
create policy "Business page exemptions owner or admin read"
on public.business_page_exemptions for select to authenticated
using (owner_id = auth.uid() or public.connect_liberia_is_admin());

drop policy if exists "Business page exemptions admin manage" on public.business_page_exemptions;
create policy "Business page exemptions admin manage"
on public.business_page_exemptions for all to authenticated
using (public.connect_liberia_is_admin())
with check (public.connect_liberia_is_admin());

drop policy if exists "Approved business pages or owner or admin read" on public.business_pages;
create policy "Approved business pages or owner or admin read"
on public.business_pages for select to authenticated
using (approval_status = 'approved' or owner_id = auth.uid() or public.connect_liberia_is_admin());

drop policy if exists "Owners submit eligible pages" on public.business_pages;
create policy "Owners submit eligible pages"
on public.business_pages for insert to authenticated
with check (owner_id = auth.uid() and approval_status = 'pending');

drop policy if exists "Owners edit page content or admins review" on public.business_pages;
create policy "Owners edit page content or admins review"
on public.business_pages for update to authenticated
using (owner_id = auth.uid() or public.connect_liberia_is_admin())
with check (owner_id = auth.uid() or public.connect_liberia_is_admin());

drop policy if exists "Page admins delete" on public.business_pages;
create policy "Page admins delete"
on public.business_pages for delete to authenticated
using (public.connect_liberia_is_admin());

-- Validate eligibility and prevent an ordinary user from self-approving or
-- changing ownership, page type, verification evidence, or reviewer fields.
create or replace function public.enforce_business_page_eligibility()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, auth
set row_security = off
as $$
declare
  is_admin boolean := public.connect_liberia_is_admin();
  verified boolean := false;
  exempt boolean := false;
begin
  if not is_admin then
    if auth.uid() is null or new.owner_id <> auth.uid() then
      raise exception 'You may only manage your own page';
    end if;
  end if;

  if tg_op = 'INSERT' then
    if not is_admin then
      new.approval_status := 'pending';
      new.reviewed_by := null;
      new.reviewed_at := null;
      new.review_note := null;
      if new.page_type = 'business' then
        select exists (
          select 1 from public.business_verifications bv
          where bv.listing_id = new.listing_id
            and bv.owner_id = new.owner_id
            and bv.status = 'approved'
        ) into verified;
        select exists (
          select 1 from public.business_page_exemptions ex
          where ex.listing_id = new.listing_id
            and ex.owner_id = new.owner_id
        ) into exempt;
        if not (verified or exempt) then
          raise exception 'Business registration must be approved, or an administrator must grant a local-business exemption, before creating this page';
        end if;
      elsif new.page_type in ('media','institution','individual_creator') then
        if coalesce(new.document_path,'') = '' or split_part(new.document_path,'/',1) <> new.owner_id::text then
          raise exception 'A private proof document in your own storage folder is required';
        end if;
      end if;
    end if;
  else
    if not is_admin then
      if new.owner_id is distinct from old.owner_id
        or new.listing_id is distinct from old.listing_id
        or new.page_type is distinct from old.page_type
        or new.document_path is distinct from old.document_path
        or new.approval_status is distinct from old.approval_status
        or new.reviewed_by is distinct from old.reviewed_by
        or new.reviewed_at is distinct from old.reviewed_at
        or new.review_note is distinct from old.review_note then
        raise exception 'Only an administrator may change page verification or approval fields';
      end if;
    end if;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists business_page_eligibility_guard on public.business_pages;
create trigger business_page_eligibility_guard
before insert or update on public.business_pages
for each row execute function public.enforce_business_page_eligibility();

drop policy if exists "Page followers visible to members or owner or admin" on public.business_page_members;
create policy "Page followers visible to members or owner or admin"
on public.business_page_members for select to authenticated
using (
  user_id = auth.uid()
  or exists (select 1 from public.business_pages p where p.id = page_id and p.owner_id = auth.uid())
  or public.connect_liberia_is_admin()
);

drop policy if exists "Members follow approved pages" on public.business_page_members;
create policy "Members follow approved pages"
on public.business_page_members for insert to authenticated
with check (
  user_id = auth.uid()
  and member_role = 'follower'
  and exists (select 1 from public.business_pages p where p.id = page_id and p.approval_status = 'approved')
);

drop policy if exists "Page owner or admin manage page members" on public.business_page_members;
create policy "Page owner or admin manage page members"
on public.business_page_members for all to authenticated
using (
  exists (select 1 from public.business_pages p where p.id = page_id and p.owner_id = auth.uid())
  or public.connect_liberia_is_admin()
)
with check (
  exists (select 1 from public.business_pages p where p.id = page_id and p.owner_id = auth.uid())
  or public.connect_liberia_is_admin()
);

grant select, insert, update, delete on public.business_pages to authenticated;
grant select, insert, delete on public.business_page_members to authenticated;
grant select, insert, update, delete on public.business_page_exemptions to authenticated;

comment on table public.business_page_exemptions is
  'Administrator-granted local business exemptions. Never allow owners to grant themselves an exemption.';
comment on table public.business_pages is
  'Approved business, media, institution and creator showcase pages. Approval is enforced by RLS and trigger.';
comment on column public.business_pages.document_path is
  'Private object path only; do not store a public URL or expose proof documents publicly.';

commit;
