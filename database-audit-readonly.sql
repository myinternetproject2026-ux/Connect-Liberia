-- Connect Liberia: READ-ONLY database and security inventory
-- Run in Supabase SQL Editor. This query does not insert, update, or delete data.

select jsonb_pretty(
  jsonb_build_object(
    'public_tables',
    coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'table', t.table_name,
          'columns', (
            select coalesce(jsonb_agg(
              jsonb_build_object(
                'name', c.column_name,
                'type', c.data_type,
                'nullable', c.is_nullable,
                'default', c.column_default
              ) order by c.ordinal_position
            ), '[]'::jsonb)
            from information_schema.columns c
            where c.table_schema = t.table_schema
              and c.table_name = t.table_name
          )
        ) order by t.table_name
      )
      from information_schema.tables t
      where t.table_schema = 'public'
        and t.table_type = 'BASE TABLE'
    ), '[]'::jsonb),
    'row_level_security',
    coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'table', n.nspname || '.' || c.relname,
          'rls_enabled', c.relrowsecurity,
          'force_rls', c.relforcerowsecurity
        ) order by c.relname
      )
      from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public'
        and c.relkind = 'r'
    ), '[]'::jsonb),
    'policies',
    coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'schema', schemaname,
          'table', tablename,
          'policy', policyname,
          'command', cmd,
          'roles', roles,
          'using', qual,
          'with_check', with_check
        ) order by schemaname, tablename, policyname
      )
      from pg_policies
      where schemaname in ('public', 'storage')
    ), '[]'::jsonb)
  )
) as connect_liberia_readonly_audit;
