-- Connect Liberia: READ-ONLY security implementation details
-- Run in Supabase SQL Editor after database-audit-readonly.sql.
-- This file performs SELECTs only. It does not change schema, policies, users,
-- storage objects, or account status.

-- 1) Inspect the admin helper used by existing RLS policies and proposals.
-- Review whether it is SECURITY DEFINER, has a fixed safe search_path, and
-- avoids recursive RLS access to public.admin_users.
select
  p.oid::regprocedure as function_signature,
  pg_get_userbyid(p.proowner) as owner,
  p.prosecdef as security_definer,
  p.proconfig as function_settings,
  pg_get_functiondef(p.oid) as definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'is_connect_liberia_admin',
    'guard_identity_verification_status'
  )
order by p.proname;

-- 2) Inspect triggers on identity verification, notifications, reports,
-- group membership, and admin authorization tables.
select
  n.nspname as schema_name,
  c.relname as table_name,
  t.tgname as trigger_name,
  pg_get_triggerdef(t.oid, true) as trigger_definition,
  p.oid::regprocedure as trigger_function,
  p.prosecdef as trigger_function_security_definer,
  p.proconfig as trigger_function_settings
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
join pg_proc p on p.oid = t.tgfoid
where not t.tgisinternal
  and n.nspname = 'public'
  and c.relname in (
    'identity_verifications',
    'notifications',
    'reports',
    'group_members',
    'admin_users'
  )
order by c.relname, t.tgname;

-- 3) Focused policy inventory for security-sensitive tables.
select
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  qual,
  with_check
from pg_policies
where (schemaname = 'public'
       and tablename in (
         'identity_verifications',
         'notifications',
         'reports',
         'admin_users',
         'group_members'
       ))
   or (schemaname = 'storage' and tablename = 'objects')
order by schemaname, tablename, policyname;

-- 4) Confirm identity-verification columns and constraints from the live schema.
select
  c.column_name,
  c.data_type,
  c.is_nullable,
  c.column_default
from information_schema.columns c
where c.table_schema = 'public'
  and c.table_name = 'identity_verifications'
order by c.ordinal_position;

select
  tc.constraint_name,
  tc.constraint_type,
  kcu.column_name,
  ccu.table_name as referenced_table,
  ccu.column_name as referenced_column,
  cc.check_clause
from information_schema.table_constraints tc
left join information_schema.key_column_usage kcu
  on kcu.constraint_schema = tc.constraint_schema
 and kcu.constraint_name = tc.constraint_name
left join information_schema.constraint_column_usage ccu
  on ccu.constraint_schema = tc.constraint_schema
 and ccu.constraint_name = tc.constraint_name
left join information_schema.check_constraints cc
  on cc.constraint_schema = tc.constraint_schema
 and cc.constraint_name = tc.constraint_name
where tc.table_schema = 'public'
  and tc.table_name = 'identity_verifications'
order by tc.constraint_type, tc.constraint_name;

-- 5) Inspect storage buckets relevant to private identity/business documents
-- and user-uploaded media.
select
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
from storage.buckets
where id in (
  'identity-verification-documents',
  'business-registration-documents',
  'avatars',
  'liberia-connect-media'
)
order by id;

-- 6) Check whether an identity-document bucket already exists under another ID.
-- This avoids accidentally creating duplicate buckets during migration planning.
select id, name, public, file_size_limit, allowed_mime_types
from storage.buckets
where lower(id) like '%ident%'
   or lower(name) like '%ident%'
   or lower(id) like '%verification%'
   or lower(name) like '%verification%'
order by id;

-- 7) Review all grants on the identity verification table. RLS remains the
-- row-level gate; table grants are a separate required layer.
select
  grantee,
  privilege_type,
  is_grantable
from information_schema.role_table_grants
where table_schema = 'public'
  and table_name = 'identity_verifications'
order by grantee, privilege_type;

-- Return this read-only output for review before any migration is prepared.
