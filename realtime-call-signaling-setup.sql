-- Connect Liberia: private WebRTC call signaling permissions
-- REVIEWED PROPOSAL ONLY — do not run until tested in a staging Supabase project.
-- This permits authenticated users to read/send only broadcast messages on a call
-- topic that contains their own auth.uid() as one of the two participants.
-- It does NOT provide TURN/media relay infrastructure.

begin;

drop policy if exists "Connect Liberia call participants can read signaling" on realtime.messages;
create policy "Connect Liberia call participants can read signaling"
on realtime.messages
for select
to authenticated
using (
  realtime.messages.extension = 'broadcast'
  and realtime.topic() ~ '^call:[0-9a-fA-F-]{36}:[0-9a-fA-F-]{36}$'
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
  and realtime.topic() ~ '^call:[0-9a-fA-F-]{36}:[0-9a-fA-F-]{36}$'
  and auth.uid()::text in (
    split_part(realtime.topic(), ':', 2),
    split_part(realtime.topic(), ':', 3)
  )
);

commit;

-- Rollback (run separately if needed):
-- drop policy if exists "Connect Liberia call participants can read signaling" on realtime.messages;
-- drop policy if exists "Connect Liberia call participants can send signaling" on realtime.messages;
