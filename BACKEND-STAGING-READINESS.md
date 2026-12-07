# Connect Liberia — backend staging readiness

**Status:** preparation only. No SQL in this document has been executed. The live Supabase project and `main` branch remain unchanged.

This review was made against the development-branch frontend and the read-only Supabase audit information supplied by the project owner. It is not a substitute for a fresh schema export or a staging test.

## What the current frontend actually uses

- `profile_habits`: reads and upserts the signed-in member's habits and public/private setting.
- `profile_personalities`: reads and upserts the member's optional self-declared roles and public/private setting.
- `notifications`: reads the signed-in member's notifications and updates `is_read`. A search of the current `index.html` found no client-side notification INSERT. Confirm database triggers, Edge Functions, and other server-side senders before changing the INSERT policy.
- `group_members` and `groups`: the client creates public groups, adds the creator as admin, joins public groups, and reads group membership. It explicitly refuses to self-join a private group.
- `liberia-connect-media`: the client uploads posts under `<user-uuid>/posts/...` and marketplace photos under `<user-uuid>/marketplace/...`; it then uses public object URLs. The bucket is currently public according to the supplied audit. Never put private identity documents in this bucket.
- `business_verifications`: the admin UI reads applications and updates application/listing review fields. The UI expects fields including `listing_id`, `owner_id`, `business_name`, `category`, `location`, `proof_type`, `document_path`, `status`, `submitted_at`, `reviewed_at`, `reviewed_by`, and `rejection_reason`. These expectations still need comparison with the live column definitions.
- The current frontend has no identity-verification upload/review flow and no direct `identity_verifications` query. The proposed identity SQL alone does not complete identity verification or automatic account activation.

## Important review findings

### 1. Do not run the security proposal as-is

The existing `security-hardening-migration-proposal.sql` describes `public.is_connect_liberia_admin()` as a SECURITY DEFINER helper but its known audited definition has `search_path=public`. That is not the fixed, restricted search path the migration's own comments require. The proposal also calls this helper from a trigger. Before using it, inspect and safely replace the helper with a reviewed SECURITY DEFINER definition using a fixed search path such as `pg_catalog, public, auth`, fully-qualified object references, and `row_security=off`; then test as both admin and ordinary user. Do not assume a helper's name proves its implementation is safe.

The current proposal removes the permissive notifications INSERT policy. This is directionally correct for preventing users from fabricating notifications. The current browser client only reads notifications and marks them read, but database triggers, Edge Functions, or other backend code may still depend on the old policy. Confirm the trusted notification sender first; never restore a broad client INSERT policy as a workaround.

The media-policy section checks for one exact owner-folder policy name before dropping the broad authenticated upload policy. Confirm that exact policy exists, is correctly scoped to the intended bucket, and that both post and marketplace upload paths pass. Also inspect other INSERT/UPDATE policies because permissive policies are OR-combined in PostgreSQL RLS.

The group-membership change only permits self-joining groups with `is_private=false`. That matches the current UI's public-group join behavior, but private-group invitations are not implemented. Keep private groups unavailable for self-join until invitation and membership authorization are built and tested.

### 2. Profile roles and habits

The two profile SQL proposals match the current frontend table names and fields. They create tables with RLS, owner-only writes, and private-by-default visibility. They remain prerequisites for saving the new profile sections. Apply them only on staging first, then test:
- Member A can create/update/delete their own row.
- Member A cannot write Member B's row.
- A private row is visible only to its owner.
- A public row is visible to another authenticated member.
- A member can select zero roles/habits; roles are limited to five and habits to twenty.

These fields are self-declared profile information, not verified professional credentials or identity checks.

### 3. Identity verification is not ready to enable

The identity proposal assumes the existing `identity_verifications` table has `user_id`, `verification_status`, and `reviewed_at` columns, and assumes the existing admin helper is safe. Confirm those exact columns, constraints, existing policies, triggers, and helper definition first. Ensure only a private bucket is used, with owner-folder paths and administrator review access. The UI must not claim verification or activate accounts based only on a client-side submission.

Accepted documents must include passport, national/government ID card, driver's licence, or another recognized government ID issued by the user's own country. Do not require a Liberian ID from non-Liberians. Work/employer ID is supplementary unless a verification provider can reliably validate it.

### 4. Business-page approval proposal needs schema confirmation

The proposal references `business_verifications.listing_id`, `owner_id`, and `status='approved'`, and references the current marketplace listing table. The frontend indicates several of these fields are in use, but the supplied audit did not include complete column definitions, foreign keys, uniqueness rules, or all current RLS policies. Confirm those before creating business pages. The proposal's admin helper is named `connect_liberia_is_admin()`, different from the existing `is_connect_liberia_admin()`; avoid maintaining two subtly different admin authorization functions.

## Recommended staging order

1. Create/use a separate Supabase staging project with a schema snapshot matching production. Do not test migrations on the live project.
2. Capture exact definitions for the admin helper, RLS policies, triggers, relevant table columns/constraints, and Storage policies.
3. Apply the profile-habits and profile-personalities table setup on staging; run the owner/public visibility tests above.
4. Review and repair the single admin helper; test non-admin/admin behavior and the `admin_users` SELECT policy for recursion.
5. Verify the media owner-folder policy and test both existing upload paths before removing the broad policy.
6. Confirm notification generation is server-side; then remove arbitrary client notification INSERT and test existing notification delivery.
7. Apply the public-group self-join restriction and test public join/private self-join denial.
8. Add report and identity admin review policies only after testing with ordinary and administrator accounts. Add the private identity bucket and path checks before building/enabling the identity UI.
9. Validate business-verification schema and policies before applying the business-page approval proposal.
10. Run end-to-end tests in browser and Android with at least two ordinary accounts and one administrator. Only then prepare a production migration and request explicit approval.

## Required acceptance tests

- Sign-up requires email confirmation; no phone OTP is requested.
- Profile avatar upload works and cannot overwrite another member's avatar path.
- Public member profiles show only approved public fields; no phone, address, identity documents, or private profile details leak.
- Roles and habits save, reload, and honor private/public settings.
- Posts and marketplace photo uploads work; user A cannot upload into user B's storage folder.
- Messenger conversations and message access remain limited to participants.
- Public group join works; private group self-join fails.
- Notifications can be delivered by trusted server-side code; users cannot fabricate notifications for other users.
- Reports are visible to their reporter and authorized administrators only.
- Identity documents are private, owner/admin-only, and never served from a public bucket.
- Business approvals cannot be self-approved or altered by an ordinary user.
- All core flows are checked on an actual Android device, not just by a successful APK build.

## Current limitation

A successful JavaScript check or Android APK build proves packaging and syntax only. It does not prove Supabase permissions, account flows, media access, calls, live streaming, or production readiness. Audio/video calls and live streaming still require secure signaling, TURN/media relay and moderation infrastructure; no paid provider has been connected or approved.

## Latest Android packaging check — 6 December 2026

- Development branch commit tested: `bcab082085f91d1087d01cbae7fecf85adebb4f1`.
- GitHub Actions run: [47686971849](https://github.com/myinternetproject2026-ux/Connect-Liberia/actions/runs/47686971849).
- Result: passed. Inline JavaScript syntax, app asset/manifest checks, Capacitor project generation, web asset sync, debug APK build, and artifact upload all completed successfully.
- Debug APK artifact ID: `16003865203` (`connect-liberia-debug-apk`); artifact expires 20 December 2026.
- This is a packaging check only. It is not evidence that live Supabase authorization, identity verification, media access, calls, or streaming have passed end-to-end tests.
- Dependency installation reported one high-severity npm audit finding. It has not been blindly auto-fixed; inspect the exact advisory and dependency path, then choose a compatible targeted update before release.
