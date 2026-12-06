# Connect Liberia Live Broadcast — technical implementation plan

## Target member experience
- A member starts a public or friends-only broadcast from the feed.
- Multiple viewers join and watch the same live stream.
- Viewers send live comments and reactions; the host/moderators can remove comments or end the broadcast.
- The host ends the stream and may publish a replay after confirming recording consent.
- Starting, watching, commenting and reacting remain free to members.

## Media architecture
A public broadcast needs a Selective Forwarding Unit (SFU). A browser-to-browser mesh is not appropriate: the broadcaster would need to upload a separate video stream to every viewer, quickly exhausting mobile uplink and CPU.
Recommended open-source candidate for a self-hosted pilot: LiveKit. It still requires a reachable media server, TLS, UDP/TCP media ports, TURN where needed, monitoring and bandwidth. An alternative is another maintained WebRTC SFU, but do not build around a browser-only mesh.

## Backend design
1. A Supabase Edge Function authenticates the member and issues short-lived LiveKit access tokens. The LiveKit API secret must remain server-side; never put it in index.html or an Android bundle.
2. Supabase stores broadcast metadata and lifecycle state (scheduled, live, ended) and enforces host/viewer access with RLS.
3. LiveKit carries audio/video. Supabase Realtime carries chat/reaction events, or a server-authorized data channel can be used after moderation controls are designed.
4. A recording worker/object-storage target is needed for replays. Recording must be opt-in, disclosed to everyone, and deletable under the retention policy.
5. A moderator path must be able to end a broadcast, mute/remove participants, and respond to reports.

## Proposed database entities (not applied)
- live_streams: host, title, visibility, status, room name, start/end timestamps, replay URL, recording consent.
- live_stream_members: stream, user, role, joined/left timestamps.
- live_stream_comments: stream, author, body, created timestamp, moderation state.
- live_stream_reactions: stream, author, reaction, created timestamp.

Do not store LiveKit API secrets, TURN long-term secrets, or private identity documents in these tables.

## Cost and rollout gates
- No user-facing fees. Normal carrier data may still be charged.
- A self-hosted SFU needs a server and bandwidth; this user's current no-VPS/very-low-budget constraint means a dependable public multi-viewer launch is not yet funded.
- Do not enable public Go Live until the SFU is deployed, TURN and token issuance are configured, moderation and RLS are tested, and a budget/usage limit is approved.
- Start with a private invited pilot, then test 2, 5, 10+ viewers and mobile networks before public release.

## Current code status
- The website now has an initial one-to-one WebRTC voice/video call flow using Supabase private Realtime broadcast for offer/answer/ICE signaling.
- realtime-call-signaling-setup.sql must be applied before the private signaling channel can authorize members.
- The client currently uses public STUN servers only. It is a prototype, not production-reliable: TURN is required for many carrier/NAT cases and must be configured with short-lived credentials from a protected backend.
- Calls require both members to open the same conversation; incoming-call notifications while the chat is closed are not implemented.
- No LiveKit/SFU server, token endpoint, live comments/reactions UI, or replay pipeline has been deployed. Public live broadcasting is not enabled.
