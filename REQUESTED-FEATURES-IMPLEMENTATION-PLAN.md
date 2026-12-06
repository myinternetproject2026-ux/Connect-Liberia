# Connect Liberia — Requested feature implementation plan

Working branch: `modernization-work-2026-12-05`

This document separates interface work that can be safely delivered in the existing static HTML/JavaScript app from features that require database, authentication-provider, native Android, or real-time media infrastructure. No live Supabase schema or policy was changed by this plan.

## Delivered in the website source

- Added a password recovery form that appears after Supabase emits the `PASSWORD_RECOVERY` event. It validates matching passwords and calls `auth.updateUser({ password })`.
- Kept the recovery screen visible while the recovery session is active.
- Added a profile Account action to request an email change using `auth.updateUser({ email })`. Supabase must send and verify the new email before the account email changes.
- Added a Help Assistant page with guided answers for account recovery, profile editing, uploads, marketplace, groups, safety, and app installation. This is a local FAQ assistant, **not a generative AI service**; it does not send profile or message data to an AI provider.

## Required Supabase Auth configuration and tests

Before relying on recovery/email change:
1. Add the exact production website URL and any approved app deep-link URL to Supabase Auth redirect URL allow-list.
2. Confirm email confirmations and password recovery email templates are enabled and point to the correct redirect.
3. Confirm the SMTP/email delivery configuration and rate limits.
4. Test password reset with a dedicated ordinary test account, including expired and reused links.
5. Test email change, confirmation of the new address, and rejection of an already-used address.
6. Test both website and Android app redirects. Do not claim completion based only on JavaScript syntax.

## Business pages and institution showcase

A business/community page must not be created merely because the browser says a document is approved. Authorization must be enforced in PostgreSQL.

Recommended design:
- Create a dedicated `business_pages` table linked to the owner's authenticated user and the verified marketplace business listing.
- Store page type: `business`, `media`, `institution`, or `individual_creator`.
- Store approval state: `pending`, `approved`, `rejected`, or `suspended`.
- Store a private document object path, not a public URL.
- Require an approved business-verification record before creating a business page.
- Allow an administrator to grant a documented local-business exemption. Exemption must be an explicit administrator action with reason, reviewer ID and timestamp; it must not be a user-selected checkbox or an automatic bypass.
- Media organizations and other institutions must submit proof of authority/registration and be approved by an administrator before receiving live-stream privileges.
- Add a page-members table with owner/editor/moderator roles and strict RLS.
- Add a database trigger or secure RPC that checks approved verification and prevents ordinary users from setting their own page to approved.
- Add admin review, audit history, suspension and appeal handling.

The existing `groups` table is for community groups and does not currently have the business-page approval fields or page membership model needed for this workflow. Do not overload it without a migration.

## Daily habits profile section

- Added an optional profile section with everyday habit choices: reading, exercise/walking, prayer/meditation, study, hydration, healthy eating, work/business, music, helping others, skill practice, family time, planning, gardening/farming, volunteering and self-care.
- Users can add one custom habit, select up to 20 habits, and choose whether their habits are public. The default is private.
- Added `profile-daily-habits-proposal.sql` with a dedicated `profile_habits` table and owner/public-read RLS. This SQL is a proposal only and has not been executed.
- The profile UI requires this table to exist before habits can be saved. Until the migration is reviewed and applied, the interface explains that setup is pending. Existing profile fields remain independent.

## Public member profiles

- Added a View profile action to member search results.
- Public member profiles show only the existing public profile fields (display name, username, avatar and bio), plus daily habits and personality/public roles only when the owner has explicitly enabled public display.
- Private habits and roles are not rendered. The profile view does not expose address, phone number, religion, identity documents or other private profile_details fields.
- Profile habits and personality tables must be installed with their reviewed SQL proposals before optional sections can be read and saved.

## Profile personalities and public roles

- Added an optional multi-select profile section with: Political figure, Church leader, Pastor, Imam, Youth advocate, Human rights advocate, Lawyer, Social entrepreneur / social business, and Individual / General public.
- Users may select up to five roles. The selection is self-declared and is not a credential or identity verification.
- Public display is a separate opt-in and defaults to private. Users can change or clear their selections.
- Added `profile-personalities-proposal.sql` with a dedicated table, allowed-role constraint, and owner/public-read RLS. The SQL is a proposal only and has not been executed.
- The profile UI requires this table to exist before roles can be saved. Existing profile fields remain independent.

## Liberia location data

The profile currently has a 15-county selector. The phrase “72 districts” needs clarification: published references distinguish 73 electoral districts from 136 administrative districts; a census-based dataset also reports an updated enumerated administrative count. Do not silently substitute one type for another. Add a district selector only after selecting the intended classification and validating a complete county-to-district dataset. Add a new `district` column to `profile_details` through a reviewed migration before saving it.

## Help assistant and AI

The current help page is a no-cost local FAQ guide. A true generative AI assistant requires:
- A server-side Edge Function or trusted backend endpoint.
- A provider key stored only as a server secret, never in browser or Android JavaScript.
- Rate limits, abuse controls, prompt-injection defenses and a clear privacy notice.
- Minimal context: do not send private messages, identity documents, passwords, or private profile fields.
- A budget/usage limit and explicit approval before enabling a paid provider.

The FAQ remains useful if AI is unavailable.

## Optional biometric account protection

Fingerprint should **not** be compulsory. Do not collect, upload, or store fingerprint images/templates in Connect Liberia.

Recommended implementation:
- Website: optional WebAuthn/passkey sign-in when supported by the browser/device.
- Android: optional device biometric prompt through Android's secure biometric APIs, with device PIN/password fallback.
- Keep password/email recovery available if biometrics are unavailable or the user changes devices.
- Store only a credential identifier/public key and user consent/status on the server; the device/OS retains biometric data.
- Explain that the feature may use fingerprint, face, or device screen lock depending on the device. Never promise fingerprint support on every phone.

## Audio/video uploads

Current post uploads support image/video only. The existing media bucket allow-list does not include audio types. Before enabling audio:
- Review bucket MIME allow-list, size limits and storage policies.
- Add a media type and metadata design for audio duration, file size, MIME type and processing status.
- Enforce owner-folder paths, quotas, content-type checks and moderation/scanning.
- Use signed URLs/private storage where content is not public.
- Add playback UI and accessibility captions/transcripts where practical.
- Do not make the bucket public or broaden upload policies to make uploads “work”.

## Messenger backgrounds and Liberia county flags

- Added Messenger background choices (classic, blue, rose, green and dark). The selected background is saved in the current browser/device storage for each conversation; it is not yet synchronized across devices.
- Added the Liberian national flag to the Connect Liberia header branding and Android/PWA app icon.
- Added a county-flag preview beside the county selector for all 15 counties: Bomi, Bong, Gbarpolu, Grand Bassa, Grand Cape Mount, Grand Gedeh, Grand Kru, Lofa, Margibi, Maryland, Montserrado, Nimba, Rivercess, River Gee and Sinoe.
- County flag image references use Wikimedia Commons' county-flag SVG collection. A text-only 🇱🇷 county fallback appears if an image cannot load. Confirm attribution/licensing and availability before production packaging.
- The national flag and county flag artwork are decorative location/identity elements; they do not indicate government endorsement.

## One-to-one audio/video calls

Calls require a real WebRTC implementation, not just buttons:
- WebRTC offer/answer and ICE candidate signaling via an authenticated Realtime channel or dedicated signaling table.
- Strict rules so only the two call participants can read/write signaling.
- Camera/microphone permission handling, call state, ringing, accept/decline, hang-up and reconnect behavior.
- STUN plus TURN relay configuration for networks where direct peer connections fail. TURN capacity/traffic may incur costs.
- Abuse reporting, blocking, call invitation limits and consent controls.
- Test across Android devices, mobile carriers and Wi-Fi networks.

## Live streaming

Individual, business, media and institution live streams need a managed broadcast architecture:
- Individual accounts can have basic live privileges subject to account standing and safety checks.
- Business/media/institution channels require administrator approval and proof review.
- Stream creation, audience permissions, chat moderation, reporting, block/mute, recording/retention settings and takedown controls.
- A media server/SFU or streaming provider for ingest and fan-out; a normal Supabase database is not a video broadcast server.
- Capacity, bandwidth, storage, moderation and provider costs must be evaluated before enabling public live streams.

No paid streaming provider or AI provider should be connected without the user's explicit approval.

## Release gates

- Do not merge to `main` until Supabase migrations are reviewed and tested with ordinary and administrator accounts.
- Keep identity/business proof documents private.
- Keep notification and admin permissions server-enforced.
- Build a new debug APK after each meaningful UI change and test on real Android hardware.
- A successful APK build does not prove calls, uploads, biometric prompts, live streams or account recovery work end to end.


## Backend staging readiness review

- Added [BACKEND-STAGING-READINESS.md](./BACKEND-STAGING-READINESS.md), which records the current frontend's actual Supabase table usage, the schema assumptions that still need confirmation, and a safe staging migration/test order.
- The review identified that the existing admin helper definition must be hardened and tested before the security proposal is run. It also confirms the current frontend reads/marks notifications but does not insert them directly.
- This review is documentation only. No SQL was executed and no live Supabase policies, tables, buckets or records were changed.

## Free communication — no user payment plans

This is a standing product requirement:
- Audio calls and video calls must be free to use.
- Private texting, Messenger conversations and group messaging must be free.
- Recording, uploading, sharing and watching videos must be free.
- Live streaming must not introduce user-facing subscription, per-minute, per-message, per-video, or pay-per-use charges.
- Do not add communication subscriptions, premium communication tiers, wallet deductions, or payment prompts.
- Any future monetization proposal must keep these communication features free unless the user explicitly changes this requirement.

“Free to users” does not mean the network or infrastructure has no cost. Mobile carriers may still charge users for their ordinary internet data, and hosting, TURN relay, media delivery and storage can create operating costs. Prefer free/open-source and low-cost architecture during development, set abuse controls and capacity limits, and obtain explicit approval before committing Connect Liberia to paid infrastructure. Never promise unlimited calling or video capacity until it has been funded and load-tested.



## Free Basic access and mobile-data saving

The product direction is a free-to-use basic social experience for every member, with no subscription or per-use fee for messaging, text posts, comments, groups or notifications. The website and Android app share this policy and the same account.

- Added a visible **Connect Liberia Free Basic** information panel to the home feed.
- Added a persistent, device-local **Data Saver** switch (enabled by default). When enabled, the feed requests up to 25 newest posts instead of 100 and does not automatically download post photos/videos. A member can explicitly load each media item; this may use mobile data.
- When Data Saver is off, feed media uses lazy image loading and video preload is disabled until playback.
- This is a client-side data-reduction feature, not a carrier zero-rating arrangement. It cannot make the website or app work without any internet connection, and it cannot prevent Lonestar Cell MTN or Orange Liberia from charging for data.
- To offer true no-bundle access, Connect Liberia must negotiate and obtain written zero-rating/sponsored-data approval from each mobile operator. The operator must confirm covered domains, APIs, authentication, messaging/realtime traffic, notifications, app traffic, video/call exclusions or inclusion, billing treatment, and technical test process.
- Until those agreements exist, all features remain free of Connect Liberia user fees, but ordinary mobile data charges may apply. Offline caching is not a substitute for live messaging or calls.
- Data Saver preference is stored only on the current device/browser; it is not synchronized to other devices.


### Mobile-operator partnership preparation

- Prepared [FREE-BASIC-OPERATOR-PARTNERSHIP-REQUEST.md](./FREE-BASIC-OPERATOR-PARTNERSHIP-REQUEST.md) as a draft request for Lonestar Cell MTN and Orange Liberia.
- The document is a discussion draft only; it has not been sent and does not imply operator approval. A verified network-traffic inventory and operator-specific requirements must be completed before any zero-rating pilot.
