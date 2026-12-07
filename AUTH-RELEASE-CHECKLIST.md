# Connect Liberia — release hardening checklist

This checklist accompanies release-hardening-and-identity-verification-proposal.sql.
The SQL file is a proposal and has not been executed against production.

## Staging and change control

- Create a Supabase development branch named connect-liberia-release-hardening.
- The Supabase quote for this branch is US$0.01344 per hour while it exists. Keep it only for the test period and delete it when finished.
- Confirm that the private schema is not included in Supabase Dashboard → Project Settings → API → Exposed schemas.
- Take a fresh production backup before any eventual production migration.
- Apply the proposal to staging only, then run Security Advisor and Performance Advisor.
- Do not merge/deploy until the acceptance tests below pass.

## Authentication protection

In Supabase Dashboard → Authentication → Security and Protection, enable leaked password protection. This cannot be enabled by the SQL proposal. Supabase documents this feature as available on Pro and above; if the toggle is unavailable, check the project's current plan and pricing before making any upgrade decision.

Keep email verification enabled. Do not enable phone OTP; the current Connect Liberia requirement is email verification, with phone numbers optional and not OTP-verified.

## Identity-document handling

- Accept passport, national/government ID card, driver's licence, and other recognized government-issued IDs.
- Ask for the issuing country. Do not require a Liberian ID from international members.
- Accept PDF, JPEG, PNG, maximum 10 MB.
- Store objects only in the private identity-verification-documents bucket under the user's UUID folder and a unique filename.
- Never store public document URLs, send ID documents by email, or display them on public profiles.
- Admin links must be signed and expire after five minutes.
- Users may see their own status and resubmit only after rejection or when an old pending record has no document path.
- Admin review must record reviewer, review time, and rejection reason.
- Define a written retention/deletion period for identity documents before public launch and remove documents when the period expires, subject to legal requirements.

## Required tests

Use two ordinary test accounts (A and B) and one administrator.

1. A can submit their own ID and see their status. B cannot see A's record or file.
2. Anonymous visitors cannot see any identity record or file.
3. A cannot upload into B's folder or change their own status to verified.
4. A pending record cannot be overwritten by A; a rejected record can be resubmitted.
5. Admin can open a five-minute signed URL, approve or reject, and record review metadata.
6. A public marketplace visitor sees only active products and approved business pages, branches, and photos.
7. Seller can see their own unpublished listing and supporting business proof; other sellers cannot.
8. Public group creator can create their own admin membership; other users can join only public groups as members.
9. A user cannot self-join a private group or promote themselves to admin.
10. Authenticated users cannot insert notifications for arbitrary recipients.
11. No admin_users recursive RLS error occurs. Non-admin cannot access administrator-only rows or review controls.
12. Profile photo upload, Messenger, groups, marketplace, feed, account recovery, and identity review still work.
13. Run Supabase Security Advisor and Performance Advisor; investigate all remaining findings.

## Remaining non-database release checks

- Investigate the high-severity npm advisory before changing package versions.
- Test the website in current Android Chrome and a physical Android device.
- The current APK workflow produces a debug APK. Create a signed release build only after acceptance tests pass.
- Keep the review PR in draft until staging tests and privacy/retention decisions are complete.
