-- Connect Liberia: reviewed security hardening proposal
-- IMPORTANT: This file is a proposed migration only. It has NOT been run.
-- Review the live policy names and expressions in Supabase before applying.
-- Run during a maintenance window, then test with two ordinary accounts.

begin;

-- 1) Restrict self-service group membership to public groups.
-- The website currently creates public groups only. Private-group invitations
-- must use a separate trusted workflow before private groups are enabled.
drop policy if exists "Users can join groups" on public.group_members;

create policy "Users can join public groups"
on public.group_members
for insert
to authenticated
with check (
  user_id = (select auth.uid())
  and exists (
    select 1
    from public.groups as g
    where g.id = group_id
      and g.is_private = false
  )
);

-- 2) Remove the broad media-upload policy.
-- Storage policies are permissive by default and combine with OR. The audited
-- narrower policy "Users upload their own Connect Liberia media" must remain
-- and must require the first folder segment to equal auth.uid().
do $$
begin
  if not exists (
    select 1
    from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname = 'Users upload their own Connect Liberia media'
  ) then
    raise exception
      'Expected owner-folder media upload policy was not found; refusing to remove broad policy.';
  end if;
end
$$;

drop policy if exists "Authenticated users can upload media" on storage.objects;

commit;

-- After applying, verify:
-- * A user can join a public group.
-- * A user cannot insert their own membership into a private group.
-- * A user can upload media only under a folder named with their own auth.uid().
-- * Another user's folder upload is rejected.
-- * Existing public media remains readable under the intended SELECT policies.
