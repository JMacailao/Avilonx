# AvilonX member app (Flutter)

The native Android app for members, club administrators and staff, for the PHP + MySQL
version. It uses the same accounts, data and rules as the AvilonX website: everything goes
through the AvilonX server (`api/index.php`) at `https://www.avilonx.site`. Another server
can be set with the small "Change server" link on the sign-in screen (kept on the phone).

- **My races**: welcome, Clock a pigeon, counters, Show up reminders, open races, and the
  "Update to 1.0.x" button when a newer APK is on Releases.
- **Clocking**:
  - Sticker: type the scratch code or scan it with the camera. The race comes from the sticker.
  - Eclock: Start scanning opens the "Ready to Scan" sheet. The phone's NFC reads each bird's
    tag and clocks it.
- **History**: every clocking receipt.
- **Results**: a club's public results on a day.
- **More**: big tiles for My birds, My coordinates and Join a club; then My clubs On / Off,
  fingerprint sign-in, the email for password reset, change password, sign out.

Club administrators and staff get five tabs: Race day, Clocking, Members, Races and **More**.
More has every other club screen of the website as tiles in groups: Race day (entries, scan
race sheet, Show up, results), Members & birds (member requests, bird bonding, loft readers),
Places (race points, my coordinates) and Club (change history, team accounts, billing, club
settings, entry remarks). Staff do not see the administrator tiles. A screen opened from More
has a back arrow in its header.

Only the Super Admin keeps using the website: the app sends that account there.

## Build

GitHub Actions (`.github/workflows/android.yml`) checks, tests and builds the APK on each
push that touches `flutter-app/`.

- On `main`, with the signing secrets set, it publishes `AvilonX.apk` on Releases.
- The application ID is `site.avilonx.server` (different from the Supabase version's app,
  so both can be on one phone). Add the signing secrets to this repository; keep the same
  keystore for every release so phones update in place.
- Plain `http://` server addresses are allowed (XAMPP on the club network); use `https://`
  when the server is on the internet.
- For a new APK, raise `versionCode` and `versionName` in `/android-app.json`.

Locally (Flutter 3.50):

```bash
cd flutter-app
flutter pub get
flutter analyze
flutter test
flutter build apk --release   # needs the Android SDK
```

Full guide: [docs/FLUTTER-APP.md](../docs/FLUTTER-APP.md).
