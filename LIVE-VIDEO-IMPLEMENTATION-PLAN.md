# Connect Liberia Live Video — implementation and release plan

## Product behavior
- A signed-in member can start a live broadcast from the home feed.
- Viewers can watch, react and comment while the broadcast is active.
- Followers and friends can receive an in-app notification when a broadcast starts.
- The broadcaster can end the broadcast and choose whether to publish a replay.
- Moderators need controls to end a broadcast and review reports.
- The feature must not charge members for starting, watching or interacting with a live.

## Important infrastructure requirements
A real live broadcast is not just a camera button. It requires:
1. Browser camera/microphone permission handling and secure HTTPS.
2. Authenticated signaling so viewers can join the correct broadcast.
3. A media relay / SFU for multiple viewers; peer-to-peer WebRTC alone does not scale reliably for public broadcasts.
4. TURN relay for viewers whose networks block direct peer connections.
5. Broadcast state, chat/reaction delivery, moderation and disconnect recovery.
6. Optional recording/storage for replays, with retention and deletion rules.

## Cost and free-member policy
The app will not charge users. However, media relay, TURN bandwidth, recording, storage and data transfer can create operating costs. Do not enable public live broadcasting until the project has an approved infrastructure budget or a tested free pilot with strict participant/time limits. Mobile operators may still charge normal data unless a zero-rating agreement is approved.

## Safe rollout
- Stage 1: private developer-only test with two or three devices; no public broadcast button.
- Stage 2: limited invited pilot with explicit time/viewer limits, moderation and cost monitoring.
- Stage 3: wider release only after reliability, privacy, abuse reporting and operating costs are reviewed.

## Current implementation status
- Post link sharing already exists.
- In-feed reposting has been added in the development code. It preserves the original post through a shared_post_id reference and displays the original author attribution.
- The SQL change required for shared_post_id is in post-sharing-setup.sql and has not been applied to Supabase.
- Live video broadcasting is not yet implemented. No fake Go Live button is exposed until signaling, media relay, TURN and moderation have been built and tested.
