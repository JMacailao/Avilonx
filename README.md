# AvilonX Clocking — PHP + MySQL version

Pigeon race clocking for clubs: members, bird bonding with RFID tags and
stickers, race schedules and entries, clocking (sticker codes, phone NFC, loft
RFID readers, club clocking), show-up verification, results and public results.

This is the **PHP + MySQL/MariaDB** version of AvilonX (the original runs on
Supabase). It runs on **XAMPP** on a club computer or on any **PHP hosting**.

- Install on XAMPP: [docs/INSTALL-XAMPP.md](docs/INSTALL-XAMPP.md)
- Put it online: [docs/HOSTING.md](docs/HOSTING.md)
- The whole system (all features, roles, app, server): [docs/SYSTEM.md](docs/SYSTEM.md)
- How it is built: [docs/ARCHITECTURE-PHP.md](docs/ARCHITECTURE-PHP.md)

## What's in it

| Folder | What |
|---|---|
| `index.html`, `pages/`, `assets/` | The website (the same pages as the Supabase version) |
| `assets/js/supabase.js` | The website's connection to the PHP API (same calls as before) |
| `api/` | The PHP API: sign-in, access rules, all server functions, file uploads |
| `database/avilonx.sql` | The MySQL database (import once in phpMyAdmin) |
| `uploads/` | Bird photos, clocking videos, club logos (not in Git) |
| `tools/rfid-reader/` | Loft reader sketches (ESP8266 / ESP32 / ESP32-S3) for this PHP server: see [docs/RFID-READER.md](docs/RFID-READER.md) |
| `tests/` | API checks and a browser test of every page (`bash tests/run.sh`) |

## Status

Working: first start, Super Admin (clubs, RFID tags, stickers, loft readers),
club administrator and staff (members, team accounts, race points, races, bird
bonding with photos, race entries, remarks, clocking, show-up, results, race day,
change history, club settings and logo), loft RFID readers (sketches send to
this server: set its address on the reader's page), members (races, clocking by sticker
code and NFC, receipts and videos, pigeons, results, settings), public results,
forgot password by email, one device per account, push notifications (HTTPS
sites; docs/PUSH.md), landing page with races today and club requests, season
standings, app error reports for the Super Admin, billing (per bird encoded: bills by start/end date, invoices, warnings, closing a club), members in several clubs (join requests with "This is me", approval or merge, On / Off and switched On by itself when entered in a race; one list of the races of all my clubs; one sticker scan clocks the bird in every club's race, with one notification naming every club; my results shown per club).

Backups: [docs/BACKUP.md](docs/BACKUP.md).

Not yet:
- **Telegram** results for loft reader owners.
- **Moving data** from the Supabase version.
- Live updates are replaced by the pages refreshing every few seconds.
