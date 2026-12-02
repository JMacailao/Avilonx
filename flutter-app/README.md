# AvilonX member app (Flutter)

The native Android app for members, club administrators and staff, for the PHP + MySQL
version. It uses the same accounts, data and rules as the AvilonX website: everything goes
through the club's own AvilonX server (`api/index.php`). On first sign-in, type the server
address (the website address, e.g. `https://avilonx.yourclub.com` or `192.168.1.10/avilonx`);
it is kept on the phone.

- **My races**: welcome, Clock a pigeon, counters, Show up reminders, open races, and the
  "Update to 1.0.x" button when a newer APK is on Releases.
- **Clocking**:
  - Sticker: type the scratch code or scan it with the camera. The race comes from the sticker.
  - Eclock: Start scanning opens the "Ready to Scan" sheet. The phone's NFC reads each bird's
    tag and clocks it.
- **History**: every clocking receipt.
- **Results**: a club's public results on a day.
- **Settings**: My clubs On / Off, change password, sign out.

Club admins, staff and the Super Admin keep using the website. The app sends them there.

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
