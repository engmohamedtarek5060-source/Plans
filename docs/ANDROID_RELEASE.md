# Android release (Google Play)

Package: `cloud.plansksa.app` · Output: Android App Bundle (`.aab`) · Target API ≥ 36.

## One-time setup

1. **Upload key.** Google Play only accepts bundles signed with the app's
   registered *upload key*.
   - Existing Play app: use the keystore that signed the previous uploads.
     If it is lost, ask Google for an upload-key reset in Play Console →
     *Test and release → App integrity → App signing → Request upload key
     reset* (needs Play App Signing; Google answers in a few days).
   - New Play app: create one (`keytool -genkey -v -keystore plans-release.jks
     -keyalg RSA -keysize 2048 -validity 10000 -alias plans`) and enrol in
     Play App Signing on the first upload.
   - Back up the keystore **and** its password somewhere safe. Never commit
     them.
2. **`android/key.properties`** (git-ignored), plain ASCII/UTF-8 without BOM:

   ```properties
   storePassword=...
   keyPassword=...
   keyAlias=plans
   storeFile=C:/Users/<you>/plans-release.jks
   ```

   The build fails with a clear message if this file or any key is missing —
   a release is never signed with the debug key.

## Every release

1. Pick the next version. `versionCode` must be **higher than every code
   already uploaded** to Play (see Play Console → App bundle explorer).
2. `flutter test` — must pass.
3. Build the bundle:

   ```powershell
   flutter build appbundle --release --build-name=1.1.0 --build-number=<NEXT_CODE>
   ```

   Output: `build/app/outputs/bundle/release/app-release.aab`.
4. Upload to **Internal testing** first, install from Play on a real phone,
   sign in, and click through every tab. Then promote to Production.

## Play Console items the build can't do for you

- **App access:** reviewers need a working sign-in. Provide a test account on
  a test company (no 2FA) under *Policy → App content → App access*.
- **Privacy policy URL** (the app handles names, emails and company data).
- **Data safety form:** account info (name, email), financial info
  (invoices, expenses) — collected, encrypted in transit, not shared.
- **Account deletion:** accounts are created by company administrators, not
  inside the app. State this, and give the web/contact route for deletion
  requests.
- Store listing: icon 512×512, feature graphic 1024×500, at least 2 phone
  screenshots, short and full description (Arabic and English).
