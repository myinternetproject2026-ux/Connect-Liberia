-- Connect Liberia: private WebRTC call signaling permissions
-- Apply only after reviewing and backing up the Supabase project.
-- This migration does NOT create media relay infrastructure. A TURN service is still required
-- for reliable calling across many mobile/carrier NAT configurations.

drop policy if exists "Connect Liberia call participants can read signaling" on realtime.messages;
create policy "Connect Liberia call participants can read signaling"
on realtime.messages
for select
to authenticated
using (
  realtime.messages.extension = 'broadcast'
  and realtime.topic() ~ '^call:[0-9a-fA-F-]{36}:[0-9a-fA-F-]{36}
    split_part(realtime.topic(), ':', 2),
    split_part(realtime.topic(), ':', 3)
  )
);

drop policy if exists "Connect Liberia call participants can send signaling" on realtime.messages;
create policy "Connect Liberia call participants can send signaling"
on realtime.messages
for insert
to authenticated
with check (
  realtime.topic() ~ '^call:[0-9a-fA-F-]{36}:[0-9a-fA-F-]{36}$'
  and auth.uid()::text in (
    split_part(realtime.topic(), ':', 2),
    split_part(realtime.topic(), ':', 3)
  )
);

-- Rollback:
-- drop policy if exists "Connect Liberia call participants can read signaling" on realtime.messages;
-- drop policy if exists "Connect Liberia call participants can send signaling" on realtime.messages;

  and auth.uid()::text in (
    split_part(realtime.topic(), ':', 2),
    split_part(realtime.topic(), ':', 3)
  )
);

drop policy if exists "Connect Liberia call participants can send signaling" on realtime.messages;
create policy "Connect Liberia call participants can send signaling"
on realtime.messages
for insert
to authenticated
with check (
  realtime.messages.extension = 'broadcast'
  and realtime.topic() ~ '^call:[0-9a-fA-F-]{36}:[0-9a-fA-F-]{36}
    split_part(realtime.topic(), ':', 2),
    split_part(realtime.topic(), ':', 3)
  )
);

-- Rollback:
-- drop policy if exists "Connect Liberia call participants can read signaling" on realtime.messages;
-- drop policy if exists "Connect Liberia call participants can send signaling" on realtime.messages;

  and auth.uid()::text in (
    split_part(realtime.topic(), ':', 2),
    split_part(realtime.topic(), ':', 3)
  )
);

-- Rollback:
-- drop policy if exists "Connect Liberia call participants can read signaling" on realtime.messages;
-- drop policy if exists "Connect Liberia call participants can send signaling" on realtime.messages;
