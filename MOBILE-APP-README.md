# ConnectLR mobile apps

This repository contains the Capacitor wrapper for the Connect Liberia website. Android and iOS use the same Supabase project and existing web experience; this does not create a second user database.

- Store/app display name: ConnectLR
- App ID / iOS bundle ID: com.connectliberia.app
- App icon: Liberian flag with ConnectLR name for easy store recognition
- Website: https://connectlr.online
- The app icon is separate from the in-app opening/splash screen.

## Android test build
1. Open this repository on GitHub and select **Actions**.
2. Select **Build Connect Liberia Android APK** and press **Run workflow**.
3. When it completes, open the workflow run and download **connect-liberia-android-debug-apk**.
4. Extract the ZIP and install app-debug.apk on an Android test phone.

This is a debug/testing APK, not a Play Store release. A signed release build and Play Console setup are still required for publishing.

## iOS project
Run **Prepare Connect Liberia iOS project** from GitHub Actions on macOS. Download **connect-liberia-ios-xcode-project** and open App.xcodeproj in Xcode. TestFlight/App Store distribution requires the owner's Apple Developer account, signing certificates/profiles, and App Store Connect configuration.

## Important
The website remains the source of truth; mobile builds bundle a copy of the web app. Authentication, database, chat, and Marketplace continue using the configured Supabase services. Native push notifications, background calling, and deeper OS integrations need separate configuration and testing. Never commit API keys, Supabase service-role keys, Apple signing credentials, or Play signing credentials.
