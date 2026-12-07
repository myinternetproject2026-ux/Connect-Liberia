# Connect Liberia — Security and Runtime Test Review

Last reviewed: 2026-12-05  
Working branch: `modernization-work-2026-12-05`

## Current verification status

- [x] Latest `index.html` fetched from the development branch.
- [x] Inline JavaScript parses successfully with the JavaScript `Function` parser.
- [x] Mobile layout rules are present, including a fixed bottom navigation bar at narrow widths.
- [x] Email/password registration flow is present; no phone OTP flow is present in the page code.
- [x] Profile-photo upload flow is present and checks JPEG/PNG/WebP plus a 5 MB limit.
- [x] Friends, Groups, Messenger, Watch, and Marketplace page handlers are present.
- [ ] Browser interaction tests against a real authenticated Supabase session.
- [ ] End-to-end tests for uploads, messaging, group membership, and business review.
- [ ] Production security sign-off.

A JavaScript syntax pass is not proof that a feature works against the live database. No live database policies or user records were changed during this review.

## Database policy issues from the read-only Supabase audit

These items are based on the audit output supplied during development. They require a carefully reviewed database migration before public launch.

| Priority | Area | Finding | Required remediation |
|---|---|---|---|
| Critical | Group membership | The current membership INSERT policy checks only that `user_id = auth.uid()`. That does not itself prevent joining a private group. | Restrict self-join to public groups; implement a separate, verified invitation/owner path for private groups. |
| Critical | Media storage | A broad authenticated INSERT policy for `liberia-connect-media` checks only the bucket. Permissive storage policies combine with OR, so this can defeat the narrower owner-folder policy. | Remove or replace the broad policy; require the first storage folder segment to equal the authenticated user's UUID. |
| High | Notifications | Authenticated users can INSERT notifications under a policy with `WITH CHECK true`. | Move notification creation to trusted server-side logic or a narrowly scoped database function/policy. |
| High | Admin table | The admin SELECT policy queries `admin_users` from a policy on that same table, risking recursive RLS evaluation. | Replace with a carefully secured helper function or another non-recursive authorization design. |
| High | Identity review | The audit did not show an admin review policy for `identity_verifications`. | Implement a trusted admin review path. Users must never be able to approve their own identity record. |
| Medium | Privacy | Several profile/social tables are broadly readable by authenticated users. | Confirm the intended privacy model and narrow access where required before launch. |

**Do not treat hiding a control in the website as database security.** RLS must enforce every authorization rule independently of the user interface.

## Feature test checklist

Run these tests only with dedicated test accounts and test content:

1. Register with email/password; verify the confirmation email; sign in and sign out.
2. Complete a profile and upload a JPEG, PNG, and WebP profile image. Confirm the image persists after refresh and on a second device.
3. Try an oversized and unsupported profile image; confirm it is rejected before upload.
4. Publish a text post and an image/video post; refresh and confirm they remain visible.
5. Follow another test account; confirm the relationship appears in the following list.
6. Send a private message in both directions; confirm each account sees only its own conversation and received messages can be marked read.
7. Create a public group, join from a second account, and exchange group messages.
8. Confirm a non-member cannot read or send group messages by calling the database API directly, not merely by hiding the page.
9. Submit a business listing and supporting document; confirm the document is private to its owner and authorized reviewers.
10. Approve/reject a business only with a designated administrator account; confirm a normal account cannot perform either action.
11. Attempt unauthorized database/storage operations with a normal account and confirm RLS rejects them.

## Identity-verification setup proposal

A separate file, `identity-verification-setup-proposal.sql`, has been added. It is **not executed**. It proposes:

1. A dedicated private storage bucket for identity documents, limited to PDF/JPEG/PNG and 10 MB.
2. A `document_path` column on `identity_verifications`, storing a private object path rather than a public URL.
3. Owner-folder checks for uploads and private reads; administrators can read documents for review.
4. A database trigger that forces ordinary users' submissions to `pending`, checks that the document path begins with their own user UUID, and prevents them from updating the verification record.
5. Separate administrator read/update policies for review.

Before applying, inspect the existing `public.is_connect_liberia_admin()` function definition. The proposal deliberately reuses this shared helper rather than replacing it; it must be a secure, non-recursive SECURITY DEFINER function with a fixed safe search path. Also confirm the existing owner-only INSERT/SELECT policies and test the migration on staging first.

The website's identity-document upload form is intentionally not enabled yet because the live schema has not been migrated and the database rules have not been tested. Supported document choices should include passport, national/government ID card, driver's licence, and other recognized government-issued ID from the user's own country. International users must not be forced to provide a Liberian ID.

## Safe rollout rule

Keep all changes on `modernization-work-2026-12-05`. Do not merge to `main`, expose private proof documents, or invite public registrations until the database policy findings are remediated and the end-to-end tests pass.

## Prepared database hardening proposal

A separate file, `supabase-security-hardening-proposal.sql`, has been added to this development branch. It proposes two narrowly scoped changes based on the supplied read-only audit:

1. Restrict self-service group membership inserts to public groups.
2. Remove the broad authenticated media-upload policy only after verifying the narrower owner-folder policy exists.

The SQL is a proposal and has **not** been executed against Supabase. Notifications, admin-table recursion, identity-verification review, and privacy-policy findings remain open for separate design and testing. Do not launch based on this proposal alone.


## Installable app foundation (2026-12-05)

The development branch now includes a Progressive Web App (PWA) foundation:

- `manifest.webmanifest` defines Connect Liberia's install name, standalone display, theme colors, start URL and app icon.
- `connect-liberia-icon.svg` supplies the app identity icon.
- `service-worker.js` caches only the static app shell for navigation fallback. It does not cache Supabase API calls, authentication responses, private profile data, messages, or uploads.
- `index.html` links the manifest, registers the service worker on HTTPS, and exposes an Install app button when the browser supports the installation prompt.

This is the first installable-phone-app milestone, not a signed Android APK or Play Store release. The next Android milestone is to package the existing HTML/JavaScript app with a maintained Android WebView wrapper (Capacitor or equivalent), set the app ID/name/icons, configure Android permissions and deep links, build and test a signed APK/AAB, and verify authentication, file uploads, camera/gallery selection, messaging and navigation on real Android devices. Keep the same Supabase project and user accounts. Do not add service-role keys to the client app.

Validation status: repository files were fetched again after commit and the PWA links, install-prompt hooks, red/white/blue theme tokens, navigation-only offline handler, and exclusion of Supabase domains from the service worker were confirmed by source inspection. Browser installation and offline behavior have not yet been tested on a physical Android device.


## Android wrapper and community safety update (2026-12-05)

- Added Capacitor configuration with Android application ID `com.connectliberia.app` and display name `Connect Liberia`.
- Added a build preparation script that copies the shared website entry point, PWA manifest, static app-shell service worker and icon into the Capacitor web directory.
- Added a GitHub Actions workflow that generates the Android project, syncs the shared website code, builds a debug APK and uploads it as a short-lived workflow artifact.
- Latest verified workflow run `47563617279` completed successfully, including Android project generation, website sync, debug APK build and artifact upload. The `connect-liberia-debug-apk` artifact was created on 2026-12-05 and is available until 2026-12-19. The APK source snapshot includes the Report Post feature and the existing Saved Posts/feed Save controls. Each subsequent website change triggers another build.
- Added a Saved Posts page using the existing `saved_posts` table.
- Added a Report action on feed posts using the existing `reports` table. This is only a submission interface: the supplied database audit did not show an administrator SELECT policy for reports, so a secure review queue is still required before moderation can be considered complete.

The debug APK is a test artifact, not a signed Play Store release. Do not publish until Android authentication redirects, photo/video selection, uploads, notifications, privacy behavior, navigation and device compatibility have been tested on real devices. The live Supabase schema and RLS policies remain unchanged by this repository work.


## Latest automated Android build and validation (2026-12-05)

- Workflow run `47563983296` completed with conclusion `success`.
- The workflow's inline JavaScript and app-asset validation step passed.
- Web bundle preparation, Android project generation, website synchronization, debug APK assembly, and artifact upload all passed.
- Artifact: `connect-liberia-debug-apk`, artifact ID `15951600040`, ZIP size 3,725,363 bytes; it contains `app-debug.apk` (4,083,479 bytes). The GitHub artifact expires 2026-12-19.
- This confirms source syntax and packaging only. It does not establish successful sign-in, email confirmation, real-device camera/gallery access, uploads, push notifications, database authorization, or production readiness.
- The APK remains a debug build. A release signing key, signed release APK/AAB, Play Console configuration, and real-device acceptance testing are still outstanding.


## Marketplace and onboarding source review (2026-12-05)

- Marketplace listing form source review confirms contact phone and contact email are both required HTML fields and are stored with each listing. The listing form includes product/business type, category, title, description, location, optional website, and photo uploads; business submissions also request a supporting document and are marked pending review.
- Registration source review confirms email/password sign-up with email confirmation redirect and no phone OTP flow in the client page.
- Identity verification remains an outstanding integration: the current page does not contain an identity-verification submission form. The proposed database setup is not applied, and the identity document upload flow must not be exposed until the schema, private storage bucket, owner/admin RLS policies, and admin review function are validated.
- Marketplace and registration source inspection does not replace authenticated end-to-end tests. The required contact fields must also be confirmed against the live database constraints and actual listing submission using a dedicated test account.


## Next security implementation preparation (2026-12-05)

- Added `database-audit-security-details.sql`, a second read-only Supabase inspection script. It reports the live admin helper definition and security settings, relevant triggers, focused RLS policies, identity-verification columns/constraints/grants, and storage bucket settings.
- This audit is intended to resolve schema and policy uncertainties before writing a production migration. It performs SELECT-only inspection and does not change the database.
- The existing identity-verification SQL remains a proposal only. Its assumed column names and the existing admin helper must be confirmed against the live database output before it can safely be applied. No identity upload form has been enabled in the website.
- The next database work is to design and test a migration for identity review, notification creation, report moderation, admin authorization, group membership and media storage. Do not apply a migration to production until it has been reviewed against the actual audit output and tested with ordinary-user and administrator accounts.


## Consolidated live-audit findings and migration proposal (2026-12-05)

The user supplied the successful output from `database-audit-one-result.sql`. Confirmed details:

- `public.is_connect_liberia_admin()` is owned by `postgres`, is `SECURITY DEFINER`, and sets `search_path=public`. Its body checks `public.admin_users` for `auth.uid()`.
- The existing `admin_users` SELECT policy directly queries `admin_users` from its own policy, so it should be replaced with the helper-based admin check plus an own-record check.
- The notification INSERT policy for authenticated users has `WITH CHECK (true)`; the consolidated proposal removes it so notification creation can be performed only by trusted server-side code.
- The broad authenticated media INSERT policy exists alongside the narrower UUID-folder policy. The proposal verifies the narrower policy exists before removing the broad one.
- The group membership INSERT policy checks only `auth.uid() = user_id`; the proposal restricts self-join to public groups.
- Reports currently show reporter-only INSERT and SELECT policies; the proposal adds admin SELECT through the helper.
- `identity_verifications` contains `id`, `user_id`, `document_type`, `document_country`, `verification_status`, `provider_reference`, `submitted_at`, and `reviewed_at`; it does not yet contain `document_path`.
- Accepted document type constraints already include passport, national ID, driver's licence, and other government ID.
- No identity-document bucket currently exists. The business proof bucket is private; avatars and social media buckets are public.
- No non-internal triggers appeared for the inspected tables in the audit output.

A consolidated migration proposal, `security-hardening-migration-proposal.sql`, has been added. It is **not executed**. It covers notification INSERT restriction, public-only group self-join, removal of broad media upload policy (guarded by a check), non-recursive admin_users SELECT policy, admin report visibility, and private identity-document storage/review controls.

Important rollout boundary: this is a production migration proposal, not a claim that the live database is fixed. Test it on a staging copy with ordinary and administrator accounts, verify the notification sender is server-side, and take a backup before any production application. Keep identity upload UI disabled until the private bucket and review flow are tested. No live Supabase changes were made during this work.


## Account recovery and help assistant update (2026-12-06)

- Added a password-recovery form that responds to Supabase's `PASSWORD_RECOVERY` auth event and updates the password through Supabase Auth.
- Added a profile email-change request using Supabase Auth. The new address is not active until the user confirms the email sent by Supabase.
- Added a local guided Help Assistant page for account, profile, upload, marketplace, group, safety and app questions. It is a built-in FAQ guide, not a generative AI service.
- These source changes require Supabase Auth redirect allow-list/email-template checks and real account tests. They have not yet been tested against a recovery email or email-change confirmation.
- Detailed backend and rollout requirements for business pages, local-business exemptions, district data, optional biometrics, audio/video uploads, WebRTC calling, and live streaming are documented in `REQUESTED-FEATURES-IMPLEMENTATION-PLAN.md`.
- No production database policies, schema, storage buckets, AI provider, or paid media service were changed or connected.


## Business page approval and local exemption proposal (2026-12-06)

- Added `business-pages-approval-proposal.sql` as an **unexecuted proposal**.
- The proposed model separates showcase pages from ordinary community groups and supports business, media, institution and individual-creator page types.
- Business page creation is gated by an approved business-verification record or a documented local-business exemption granted by an administrator. A user cannot grant their own exemption or self-approve a page.
- Proof documents are represented by private storage object paths, not public URLs. Media and institutional pages require proof documents and administrator review.
- The migration includes RLS, a SECURITY DEFINER admin helper, eligibility checks and approval-field protection. It must be reviewed against the exact live schema and tested on staging as the database owner before execution.
- This SQL has **not** been applied to Supabase. No business page controls have been enabled in the website until the schema exists and the authorization rules are tested.


## Optional daily habits profile feature (2026-12-06)

- Added a Daily habits section to the profile editor with suggested everyday habits, a custom option, a 20-item limit and a public visibility checkbox.
- Habit visibility defaults to private. Only the profile owner can insert, update or delete their choices; authenticated users can read choices only when the owner explicitly marks them public.
- Added `profile-daily-habits-proposal.sql` for the dedicated table and RLS. It is **not executed**. Until it is reviewed and applied, the website will report that the database setup is pending and will not pretend the choices were saved.
