# Mobile Phase 3 — Android

The Flutter app source is under lib/. Android scaffolding and pubspec.lock are checked in. The approved application ID is com.nepalfantasy.nepal_fantasy.

Use Flutter 3.29.3, its bundled Dart SDK, Java 17, Android SDK and an emulator/physical device. The dependency versions are pinned in pubspec.yaml. Use Android NDK 27.0.12077973 to match the Android plugins.

From mobile/ (Git Bash or WSL with Flutter and Android SDK accessible works on Windows):

    bash bootstrap-android.sh
    flutter analyze --no-fatal-infos
    flutter test
    flutter build apk --debug

Bootstrap resolves locked packages and leaves existing native files alone. The Android manifest disables backup and grants internet access. Only debug builds allow local HTTP, and the Dart client restricts it to localhost and the emulator host. Run flutter doctor -v if the Android toolchain is unavailable.

## Configure Google sign-in

1. Use the approved application ID. Create a Google Web OAuth client for the mobile server audience, and Android OAuth client(s) using the application ID and SHA-1 fingerprint for each debug/release/Play signing environment.
2. On the server set GOOGLE_MOBILE_SERVER_CLIENT_ID to the Web OAuth client ID. Configure GOOGLE_MOBILE_AUTHORIZED_PARTIES as the comma-separated additional trusted Android OAuth client IDs if returned in azp. Restart or refresh config cache.
3. Do not ship Google client secrets or signing keys to Flutter, and do not commit them. Register/approve any test accounts in Google's consent screen as required.
4. Set the same Web client ID in the build. For emulator development:

    flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1 --dart-define=GOOGLE_SERVER_CLIENT_ID=YOUR_WEB_CLIENT_ID.apps.googleusercontent.com

For a physical Android device, use an authorized HTTPS staging URL with the /api/v1 suffix. Do not expose the debug Laravel service publicly. Ensure the backend has a selected competition/season, players and a gameweek for meaningful browsing. There is no fabricated mobile fallback data.

## Behavior and limitations

- Sign in, pick a season, see upcoming gameweek and first three fixtures with an option to show the full schedule, search/filter/paginate players.
- Only the device UUID and Sanctum token are persisted using flutter_secure_storage. Logout first revokes the current server token; if the server is unreachable, it shows retry instead of claiming success. Expired sessions clear local credentials.
- The backend uses Google's signed ID token, strict audience and issuer validation, Google public keys over HTTPS, expiry and verified email. Current JWT keys are cached for five minutes; an unrecognized key fails closed until the cache refreshes.
- No squad building, scoring, transfers, points or offline mode yet. No price unit or form score is invented. Form is null on the API until scoring exists.
- Native platform generation, Flutter analysis, widget tests, Android build, Google sign-in and the physical device flow MUST be run and recorded before gate approval.

## Local Android signing check

Follow [the shared OAuth setup](../docs/PHASE3-GOOGLE-OAUTH-SETUP.md). On the actual development workstation, build the debug APK first, then run `cd android && ./gradlew :app:signingReport` from mobile/ (use gradlew.bat on Windows). Match the app debug variant SHA-1 and approved package with the Android OAuth registration. A hosted CI signing key may differ from the one used on the phone. Share the required fingerprint privately with the project owner. Never upload the keystore. Check sign-in on the emulator first.

## Physical Android verification record

Use the same commit tested in CI. Confirm the package ID and signing fingerprint with the owner first. Run the configured build against approved HTTPS staging with a test account. Record the commit, Android version, build type and outcomes in the PR. Keep credentials, device identifiers and personal information out of the record.

On the workstation connected to the phone, enable USB debugging for the test and approve that workstation. From mobile/ run the following with the selected phone ID, approved HTTPS staging API URL ending in /api/v1 and Web client ID supplied locally. Do not use the emulator HTTP URL on a physical device.

    flutter devices
    bash bootstrap-android.sh
    flutter run -d "$PHONE_ID" --dart-define="API_BASE_URL=$STAGING_API_URL" --dart-define="GOOGLE_SERVER_CLIENT_ID=$WEB_CLIENT_ID"

1. Cancel the Google chooser and verify that sign-in remains usable. Sign in, restart the app and verify that the session restores.
2. Pick a competition and season. Check the deadline and fixture kickoff against staging in Nepal time, including a phone set to another time zone.
3. With more than three fixtures, expand and collapse the schedule. Test Clear search while typing and Reset filters after a search with no matches. Search for a known player, change position, clear search and load the next page. Under a simulated network interruption, retry the next page and confirm existing players remain visible.
4. Change seasons while a search is pending. Verify old results never appear. Test an empty result and a season without an upcoming deadline.
5. Sign in on a second installation. Sign out on the first, restart and verify the second can still refresh. With a test session revoked by an authorized operator, refresh and verify a return to sign-in.
