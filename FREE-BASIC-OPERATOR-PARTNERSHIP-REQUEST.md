# Connect Liberia — Free Basic and Zero-Rating Partnership Request

**Status:** Draft for operator discussion. Not submitted.  
**Project:** Connect Liberia  
**Website currently used for development:** https://myinternetproject2026-ux.github.io/Connect-Liberia/  
**Android application ID:** `com.connectliberia.app`

## Partnership objective

Connect Liberia requests a technical and commercial discussion with Lonestar Cell MTN and Orange Liberia about providing zero-rated or sponsored mobile-data access to a limited **Free Basic** experience for eligible subscribers.

Connect Liberia will not charge members for messaging, text posts, comments, groups or notifications. The project would like subscribers to reach those basic community features without consuming a standard data bundle, subject to each operator's approval and implementation requirements.

## Proposed Free Basic scope

The initial low-bandwidth scope is:
- Sign-in and account access, including required email verification flows.
- Text-only private messages and group chat.
- Text posts, comments and reactions.
- Group and member-directory pages in lightweight text mode.
- In-app notifications and basic account settings.

The initial scope deliberately excludes video and audio calls, live streaming, video playback, photo/video uploads, large downloads, app updates, and other high-bandwidth media. These features remain free of Connect Liberia user fees, but may use ordinary paid data unless separately approved by the operator.

## Technical information for operator review

The current development website is hosted at the GitHub Pages address above. The web application uses Supabase for authentication, database and real-time messaging, and currently loads the Supabase JavaScript client from jsDelivr.

The current Supabase project endpoint is:

- `hojvmimwroulakwyhfin.supabase.co`

The operator's technical team must review the actual network traffic and confirm the exact hostnames, protocols, ports, API routes, WebSocket/realtime traffic, DNS, TLS/SNI requirements, authentication redirects, notification delivery, and any third-party dependencies that must be covered. This document is not a final whitelist. The project will provide a verified traffic inventory and test account before any production configuration.

The Android app currently wraps the shared website using Capacitor. The operator should confirm whether its zero-rating arrangement can cover both browser access and the Android app, including the app's network requests to the same backend.

## Requested operator guidance

Please advise:

1. Whether your company offers zero-rating, sponsored-data, Free Basics-style, or community-service data arrangements.
2. The application process, eligibility rules, required documents, technical standards and review timeline.
3. Whether both website and Android app traffic can be covered.
4. Whether authentication, text messaging, database API and WebSocket/realtime traffic can be included.
5. How out-of-scope media traffic will be treated and how subscribers will be informed before leaving the zero-rated experience.
6. Whether there are minimum commitments, setup fees, recurring fees, traffic charges, or other costs to Connect Liberia.
7. How a controlled pilot can be run and measured before public launch.

## Privacy, security and consumer protection

Connect Liberia will not attempt to bypass operator billing or use unauthorized tunnelling/proxy techniques. Any zero-rating implementation will follow the operator's written technical and commercial requirements.

The project will minimize data use, use encrypted HTTPS connections, protect account access, and clearly identify features that may consume ordinary data. The operator should not receive message contents or private user data as a condition of basic traffic classification; any proposed data sharing must be separately reviewed for necessity, legality and user privacy.

## Pilot proposal

A limited pilot with a small group of consenting subscribers is recommended. The pilot should measure:
- Successful access with no active data bundle, as permitted by the operator.
- Authentication and email verification behavior.
- Message send/receive and notification delivery.
- Data-balance impact for included and excluded traffic.
- Failure handling, customer support and abuse prevention.

No public promise of free mobile-data access will be made until the operator has approved the arrangement in writing and the pilot has passed.

## Current limitations

This is a partnership request draft, not an agreement or a guarantee. Until an operator approves and configures zero-rating, ordinary mobile-data charges may apply. Connect Liberia's Data Saver feature reduces automatic media downloads but does not eliminate internet data use. Free access also remains subject to the operator's commercial terms and the capacity of the project's hosting and backend services.
