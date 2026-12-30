# AvilonX Clocking: the whole system

_Updated 30 December 2026, from the `main` branch (app 1.9.11, versionCode 41)._

AvilonX is race clocking for pigeon racing clubs. Clubs register members and
birds, set up races, take race entries, and clock arrivals by scratch sticker,
phone NFC, loft RFID readers or at the club. Results, overall standings and
public results are worked out by the server.

It is the **PHP + MySQL/MariaDB** version (the original runs on Supabase). It runs
on **XAMPP** on a club computer or on PHP hosting such as Hostinger, at
`https://www.avilonx.site`.

## The parts

```
Website (index.html, pages/, assets/)  ─┐
Android app (flutter-app/)             ─┼─►  PHP API (api/index.php)  ─►  MySQL (database/avilonx.sql)
Loft RFID readers (tools/rfid-reader/) ─┘          │                       uploads/ (photos, videos, logos)
                                                   └─ tools/cron.php every minute (close races, nightly backup)
```

| Folder | What |
|---|---|
| `index.html`, `offline.html`, `sw.js`, `manifest.webmanifest` | Landing page and the installable web app (PWA) |
| `pages/` | Website pages for each role: `superadmin/`, `admin/`, `member/`, `login/`, `results/`, `reset-password/` |
| `assets/js/`, `assets/css/` | Shared page code (`app.js` menus, `supabase.js` API client) and styles (`app.css`, `neo.css`, `landing.css`) |
| `api/` | The PHP API: sign-in, access rules, server functions, uploads |
| `database/avilonx.sql` | The database (import once in phpMyAdmin) |
| `flutter-app/` | The native Android app for members, club admins and staff |
| `tools/rfid-reader/` | Loft reader sketches: `avilonx-rfid-reader` (ESP8266/ESP32 with RC522, OLED, clock) and `avilonx-usb-reader` (ESP32-S3 with a USB 125 kHz reader) |
| `tools/digit-model/` | Training for the handwriting reader used by Scan race sheet |
| `tools/form-accuracy/` | Accuracy checks for the loading form reader |
| `tools/cron.php` | The every-minute job |
| `tests/` | API checks and a browser test of every page (`bash tests/run.sh`) |
| `graphify-out/` | Code knowledge graph for coding assistants |

## Who uses it

### Super Admin (website only)
- **Club accounts**: create and manage clubs.
- **Registration**: Register Sticker, Register NFC tags, Register RFID reader, Generate Sticker
  (cm or mm, border thickness, font size, spacing, a live sample; prints at the exact size).
- **Billing**: credits and payments from clubs (approve with a numbered receipt, decline, adjust),
  payment methods clubs see (GCash, bank, QR code).
- **Setup checklist**: server checks, email, push, Telegram bot settings, error reports from the app.

### Club administrator and staff
Website menu, grouped by when it is used (groups fold; staff do not see the Administration pages
except Change history):
- **Overview**
- **On race day**: Race day, Clocking (Sticker and Eclock tabs, live race display), Check sticker,
  Show up, Results, Overall results
- **Before the race**: Races, Race entries (sticker by camera, typed, or USB barcode scanner;
  Scan race sheet reads handwritten loading forms), Shared entries, Entry remarks, Race points,
  My coordinates
- **Club**: Members (and member requests), Band Assignments (Sex required, YB or OB tag),
  RFID readers
- **Administration**: Club settings (logo, offline clocking, chat clocking), Team accounts,
  Billing, Change history

App tabs: Race day, Clocking, Members, Races and More (every other club screen as tiles).

### Members
Website: My races, Clocking, My clocking history, Results, Overall results, My pigeons,
My coordinates, Settings.
App tabs: My races, History, Clocking (in the middle), Results, More (My birds, My coordinates,
Join a club, My clubs On / Off, fingerprint sign-in, email, password, Telegram, sign out).

### The public
Landing page (races today, club requests, app download) and public results by club and race.

## Main features

- **Clocking**
  - Sticker: scratch code typed or scanned; the race comes from the sticker. One scan clocks the
    bird in every club's race it is entered in, with one notification naming every club.
  - Eclock: the phone's NFC reads each bird's tag (4, 7 and 8-byte IDs, ISO 15693 / NFC-V, and
    low-frequency reader numbers).
  - Loft RFID readers send each tap with its time (`device_rfid_scan`) and a heartbeat every minute.
  - Club clocking and Show up verification.
  - **Offline clocking** (app and website): scans with no signal are kept and sent later; the scan
    time is used only when believable and when the club allows it.
  - **Check sticker**: a code that matches no registered sticker can still be saved; the bird shows
    with a "Check sticker" tag until the club accepts or rejects it.
  - Live race display: flight time, and the speed if a bird landed now.
- **Members in several clubs**: join requests with "This is me", approval or merge (never a
  duplicate for the same full name and loft name), each club On / Off, switched On by itself when
  the member is entered in its race; one list of races and results for all clubs.
- **Shared entries ("Also join")**: enter a bird once and send it to the member's record in another
  club; that club accepts (and pays) or declines.
- **Results**: filter by category, race type, pooling and remark (re-ranked within the filter),
  choose which races show, Clock history link per race, compact cards on phones.
- **Overall results**: categories (such as SUPERSET or KNOCKOUT) over several laps, matched by
  entry remark codes, each lap with its speed cutoff and points (points can rise each lap, or no
  points and rank by speed); laps on Auto take their races from Race entries; duplicate a category.
  Members see their own birds' rank per category.
- **Credits and billing**: each bird entered in a real race (not practice) uses the club's price
  per bird, non-refundable; new clubs start with 500 free credits; bills by date range, invoices,
  warnings, and closing a club locks out its admin and staff.
- **Notifications**: Web Push (HTTPS sites) and the app's inbox; members hear about their own
  pigeons and new races, admins and staff about every arrival. Telegram linking for members
  (the bot runs outside this server).
- **Accounts**: usernames (capital letters and spaces no longer block sign-in), one device per
  account, forgot password by email, sign-in lockout, sign-out everywhere on a password change,
  disabled accounts.
- **Races close by themselves** after their end date and time (Philippine time), even with pigeons
  not clocked.

## How the server is built

```
Browser / app                               PHP (api/)                        MySQL
 supabase.from('races').select()...  ──►  index.php?r=query      ──► query.php: access rules
 supabase.rpc('submit_member_clock') ──►  index.php?r=rpc/<name> ──► rpc*.php, hooks.php: save rules
 supabase.auth.signInWithPassword    ──►  index.php?r=auth/login ──► core.php: PHP session
 supabase.storage.from(bucket)       ──►  index.php?r=storage/*  ──► storage.php → uploads/
Loft readers                         ──►  index.php?r=rpc/device_rfid_scan (serial + key)
```

| File in `api/lib/` | What it does |
|---|---|
| `core.php` | Settings, database (retries busy or dropped connections), errors, JSON, sign-in |
| `query.php` | Table reads and writes with per-role, per-club access rules; secret columns never sent |
| `hooks.php` | Save rules: bonded birds, stickers, tags and expiry, distances, emails, Change history |
| `rpc.php`, `rpc_clocking.php`, `rpc_readers.php`, `rpc_extra.php` | Server functions (same names, answers and error codes as the Supabase version) |
| `member_clubs.php` | Members in several clubs |
| `entry_shares.php` | Shared entries |
| `check_sticker.php` | Check sticker |
| `offline_clock.php` | Offline clocking |
| `overall.php` | Overall results |
| `credits.php`, `billing.php` | Credits, payment methods, clock log, Telegram settings, billing |
| `handwriting.php` | Handwriting samples from Scan race sheet (newest 20,000 per club) |
| `push.php` | Web Push (VAPID, OpenSSL only) |
| `password_reset.php` | Account emails and password reset (SMTP or Resend) |
| `ops.php` | Login lockout, error emails, server checks, nightly backup, app inbox, one-time sign-in links |
| `schema.php` | Column types; database structure checked once per code version |
| `storage.php` | Uploaded files with signed links that expire |

- Times are stored in UTC; the club day is Philippine time (UTC+8).
- Error codes: `22023` bad value, `23505` in use, `23514` rule, `42501` not allowed.

## The app

- Flutter, application ID `site.avilonx.server`. Built and tested by GitHub Actions
  (`.github/workflows/android.yml`) on each push that touches `flutter-app/`; on `main` with the
  signing secrets it publishes `AvilonX.apk` on Releases.
- For a new APK, raise `versionCode` and `versionName` in `/android-app.json`; the app shows
  "Update" when a newer APK is out.
- The server address can be changed on the sign-in screen ("Change server").
- The Super Admin is sent to the website.
- Design: the same racing (Neo-Brutalism) look as the website. An Apple-style restyle is in
  PR 72 and is **not merged**.

## Running it

- Install on XAMPP: [INSTALL-XAMPP.md](INSTALL-XAMPP.md)
- Put it online (Hostinger, every-minute job, backups, sign-in protection, error emails):
  [HOSTING.md](HOSTING.md)
- Backups and restore: [BACKUP.md](BACKUP.md)
- Push notifications: [PUSH.md](PUSH.md)
- Loft readers: [RFID-READER.md](RFID-READER.md)
- Data from the Supabase version (Mayma): [SYNC-FROM-MAYMA.md](SYNC-FROM-MAYMA.md)
- Server layout in short: [ARCHITECTURE-PHP.md](ARCHITECTURE-PHP.md)
- Tests: `bash tests/run.sh` with `DB_USER` and `DB_PASS` (fresh test database, API checks, the
  races list wording, and every page opened in Chromium for each role).

## Not done yet

- Moving data in bulk from the Supabase version.
- Live updates: pages refresh every few seconds instead.
- The Telegram bot itself runs outside this server (only settings and linking are here).
