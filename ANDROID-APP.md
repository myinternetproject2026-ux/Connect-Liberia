# Connect Liberia Android app

The Android app is built with Capacitor and shares the same application code and Supabase backend as the website. Members use the same account on both platforms.

## App identity

- Display name: Connect Liberia
- Android application ID: `com.connectliberia.app`
- Web source: the existing root `index.html`
- Android web bundle: generated into `www/` by `npm run build:web`

## Build a test APK

The repository's GitHub Actions workflow builds a debug APK when manually started or when relevant app files are changed on the development branch.

1. Open the repository's **Actions** tab.
2. Select **Build Connect Liberia Android APK**.
3. Choose **Run workflow** on `modernization-work-2026-12-05`.
4. When the run succeeds, open it and download the `connect-liberia-debug-apk` artifact.

The debug APK is for testing. A signed release build and Play Store preparation are separate steps and require a securely managed signing key.

## Local build

Install Node.js 22 and Android Studio with an Android SDK, then run:

```sh
npm install
npm run build:web
npx cap add android
npx cap sync android
npx cap open android
```

## Important notes

- Website and Android app use the same Supabase project and account system.
- Private Supabase data and API requests must not be cached by the service worker.
- Do not put Supabase service-role keys or other secrets in the website or Android bundle.
- Test sign-in, email confirmation redirects, profile photo upload, messaging, media upload, and navigation on a real Android device before release.
- The current output is a debug build, not a Play Store-ready signed release.
