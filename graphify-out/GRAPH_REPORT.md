# Graph Report - Avilonx  (2026-12-13)

## Corpus Check
- 245 files · ~238,233 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 35 file(s) not represented in the graph (top: (none) 12, .xml 8, .ttf 7)

## Summary
- 3343 nodes · 7555 edges · 132 communities (107 shown, 25 thin omitted)
- Extraction: 85% EXTRACTED · 15% INFERRED · 0% AMBIGUOUS · INFERRED: 1127 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `ab8da24b`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- api.dart
- row
- q
- admin/results/page.js
- escapeHTML
- entries/page.js
- credits.php
- numpy
- push.js
- screens/clock.dart
- more.dart
- entries.dart
- stickers/shared.js
- ../theme.dart
- rpc.php
- overall.php
- main.dart
- member_clubs.php
- js/shared.js
- Query
- formatDate
- package:material_ui/material_ui.dart
- theme.dart
- sticker_scan_box.dart
- results.dart
- birds.dart
- dependencies
- State
- val
- member/history/page.js
- dms_input.dart
- races.dart
- overall_editor.dart
- format_value
- app.js
- push.php
- member-races.js
- login.dart
- club_admin_logic.dart
- race_day.dart
- common.dart
- join_requests.dart
- ../theme.dart
- remarks.dart
- loading-form.js
- check-sticker/page.js
- steps
- fail
- String?
- check_sticker.dart
- package:material_ui/material_ui.dart
- race_live.dart
- rows
- members.dart
- sheet-import.js
- format.dart
- shared_entries.dart
- club/clock.dart
- club_logic.dart
- landing.js
- loadSpreadsheetParser
- member_overall.dart
- dashboard.dart
- coordinates.dart
- digit-reader.js
- run.mjs
- menu_grid.dart
- check_sticker.php
- notifications.dart
- my_coordinates.dart
- createRadarScan
- race_checks.dart
- combobox.js
- neo_nav.dart
- widget_test.dart
- update.dart
- login/page.js
- share_results.dart
- StatelessWidget
- offline_queue.dart
- biometric.dart
- config.dart
- excel-import.js
- team.dart
- android-app.js
- AvilonX loft RFID reader (ESP8266 or ESP32)
- member_races_logic.dart
- ../api.dart
- club_and_login_test.dart
- form-match.js
- menus_and_screens_test.dart
- package:flutter_test/flutter_test.dart
- admin/readers/page.js
- admin-toolbar.js
- member_clock_test.dart
- sheet-parse.js
- also-join.js
- club-lock.js
- i18n.js
- package:flutter_test/flutter_test.dart
- website_parity_test.dart
- admin/history/page.js
- device-session.js
- member_races_test.dart
- sheet-check.js
- package.json
- analysis_options.yaml
- bird_age_test.dart
- basketing-sheet.js
- handwriting-samples.js
- api.cjs
- member-races.cjs
- Push notifications (PHP version)
- MainActivity.kt
- sw.js
- run.sh
- CLAUDE.md
- .claude/CLAUDE.md
- SYNC-FROM-MAYMA.md
- Exception
- AddEntrySheet
- EntriesScreen
- get-data.sh
- uploads/README.md

## God Nodes (most connected - your core abstractions)
1. `escapeHTML()` - 183 edges
2. `fail()` - 126 edges
3. `q()` - 117 edges
4. `val()` - 104 edges
5. `message()` - 90 edges
6. `rows()` - 82 edges
7. `row()` - 76 edges
8. `formatDate()` - 65 edges
9. `mountEntrySheetImport()` - 64 edges
10. `supabase` - 62 edges

## Surprising Connections (you probably didn't know these)
- `Task 2: My results, one section per club` --references--> `member_results_all()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-reply-results-per-club.md → api/lib/member_clubs.php
- `Task 3: Every results page stays per club (regression checks)` --references--> `season_standings()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-reply-results-per-club.md → api/lib/rpc_extra.php
- `Every-minute job and nightly backups` --references--> `backup_dir()`  [INFERRED]
  docs/HOSTING.md → api/lib/ops.php
- `Task 1: The same sticker in another club only for the same person` --references--> `before_write()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-sticker-several-clubs.md → api/lib/hooks.php
- `Task 4: Website lines` --references--> `showScanResult()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-sticker-several-clubs.md → assets/js/sticker-scan-box.js

## Import Cycles
- None detected.

## Communities (132 total, 25 thin omitted)

### Community 0 - "api.dart"
Cohesion: 0.01
Nodes (151): addEntry, addRemark, adminRecordClock, allBirds, allClubs, Api, Backend, bondedBirds (+143 more)

### Community 1 - "row"
Cohesion: 0.07
Nodes (65): check_sticker_of_entry(), {closure#4}(), now_utc(), row(), {closure#3}(), member_sticker_clock(), after_write(), audit() (+57 more)

### Community 2 - "q"
Cohesion: 0.06
Nodes (73): check_sticker_club(), {closure#10}(), ApiError, can_manage_club_data(), create_auth_user(), current_club_id(), current_member_id(), db() (+65 more)

### Community 3 - "admin/results/page.js"
Cohesion: 0.08
Nodes (56): cardStatus(), CHECK_STICKER_TAG, CLOCK, entryExtras(), OFFLINE_TAG, PIN, resultCardHtml(), resultCardsHtml() (+48 more)

### Community 4 - "escapeHTML"
Cohesion: 0.10
Nodes (45): mountAccountEmail(), bestFix(), dmsParts(), dmsText(), LISTEN_MS, quality(), render(), TARGET_M (+37 more)

### Community 5 - "entries/page.js"
Cohesion: 0.09
Nodes (65): formatNfcUid(), isIos(), listenForDeviceScans(), listenForReaderKeys(), NFC_HELP, nfcClockingLink(), nfcSetupGuideHtml(), normalizeNfcUid() (+57 more)

### Community 6 - "credits.php"
Cohesion: 0.07
Nodes (55): bill_day(), bill_out(), billing_club(), billing_count_entry(), billing_date(), billing_log(), billing_mark_deleted(), billing_superadmin() (+47 more)

### Community 7 - "numpy"
Cohesion: 0.07
Nodes (29): pack(), make(), load_mnist(), photo_28(), photo_box(), to28(), _weights(), area_resize() (+21 more)

### Community 8 - "push.js"
Cohesion: 0.17
Nodes (19): APK_URL, mountAppDownload(), clubLogoUrl(), LOGO_BUCKET, removeOldLogos(), saveClubLogo(), showClubLogo(), shrinkLogo() (+11 more)

### Community 9 - "screens/clock.dart"
Cohesion: 0.04
Nodes (50): build, _checkEntry, _checkNote, _checkOffer, _checkOpen, ClockScreen, _ClockScreenState, club (+42 more)

### Community 10 - "more.dart"
Cohesion: 0.04
Nodes (25): build, club, _countRequests, createState, initState, onSignedOut, _open, profile (+17 more)

### Community 11 - "entries.dart"
Cohesion: 0.04
Nodes (49): _add, _alsoJoin, _autoTick, _autoTicked, _bonding, build, _category, club (+41 more)

### Community 12 - "stickers/shared.js"
Cohesion: 0.07
Nodes (75): bindCopyButtons(), bindDateFilter(), birdsTable(), credits(), dateFilterHtml(), dayAfter(), dayText(), lastMonth() (+67 more)

### Community 13 - "../theme.dart"
Cohesion: 0.09
Nodes (21): build, _cancel, _claim, ClaimChoices, club, createState, dispose, JoinClubScreen (+13 more)

### Community 14 - "rpc.php"
Cohesion: 0.06
Nodes (34): check_new_password(), hash_password(), require_app_admin(), require_superadmin(), set_password(), transaction(), {closure#25}(), {closure#6}() (+26 more)

### Community 15 - "overall.php"
Cohesion: 0.07
Nodes (33): {closure#1}(), {closure#10}(), {closure#11}(), {closure#14}(), {closure#16}(), {closure#18}(), {closure#2}(), {closure#21}() (+25 more)

### Community 16 - "main.dart"
Cohesion: 0.07
Nodes (21): _auth, _bio, biometric, build, _closedReason, createState, dispose, _Gate (+13 more)

### Community 17 - "member_clubs.php"
Cohesion: 0.07
Nodes (54): rows(), {closure#12}(), {closure#14}(), {closure#15}(), {closure#16}(), {closure#17}(), {closure#18}(), {closure#20}() (+46 more)

### Community 18 - "js/shared.js"
Cohesion: 0.06
Nodes (61): renderPage(), coord2(), coordinatesText(), DATE_FORMAT, DATE_SECONDS_FORMAT, dbError(), dms(), fail() (+53 more)

### Community 19 - "Query"
Cohesion: 0.07
Nodes (17): clock(), dateText(), hms(), pad(), parseUtc(), phParts(), raceLiveState(), releaseText() (+9 more)

### Community 20 - "formatDate"
Cohesion: 0.11
Nodes (44): CLOCK, flightClock(), FORECAST_SPEEDS, phClock(), speedForecast(), utcMs(), labelRacesWithClub(), myMemberIds() (+36 more)

### Community 21 - "package:material_ui/material_ui.dart"
Cohesion: 0.08
Nodes (16): build, clubName, ClubShell, _ClubShellState, createState, onSignedOut, profile, _tab (+8 more)

### Community 22 - "theme.dart"
Cohesion: 0.05
Nodes (40): AvColors, avilonxTheme, bad, badBg, blue, blueDeep, blueLight, blueLine (+32 more)

### Community 23 - "sticker_scan_box.dart"
Cohesion: 0.05
Nodes (34): _anyCode, build, _camera, capitals, code, controller, createState, detail (+26 more)

### Community 24 - "results.dart"
Cohesion: 0.09
Nodes (20): build, _choices, club, clubId, createState, _date, _error, _filters (+12 more)

### Community 25 - "birds.dart"
Cohesion: 0.05
Nodes (37): _age, _agePicked, b, bird, BirdFormPage, _BirdFormPageState, _birds, BirdsScreen (+29 more)

### Community 26 - "dependencies"
Cohesion: 0.05
Nodes (39): dependencies, cupertino_icons, flutter, flutter_local_notifications, flutter_secure_storage, geolocator, http, image_picker (+31 more)

### Community 27 - "State"
Cohesion: 0.05
Nodes (39): AuthGate, _AuthGateState, BillingScreen, _BillingScreenState, build, _buy, BuyCreditsSheet, _BuyCreditsSheetState (+31 more)

### Community 28 - "val"
Cohesion: 0.16
Nodes (20): val(), {closure#12}(), {closure#4}(), member_auto_id(), ensure_entry_shares_schema(), {closure#2}(), ensure_handwriting_schema(), handwriting_functions() (+12 more)

### Community 29 - "member/history/page.js"
Cohesion: 0.11
Nodes (30): addClockVideo(), checkVideo(), chooseVideo(), clockVideos(), EXT, MAX_VIDEO_BYTES, MAX_VIDEO_SECONDS, playClockVideo() (+22 more)

### Community 30 - "dms_input.dart"
Cohesion: 0.11
Nodes (14): build, _changed, createState, dispose, DmsInput, _DmsInputState, initial, initState (+6 more)

### Community 31 - "races.dart"
Cohesion: 0.06
Nodes (35): build, club, _confirm, createState, _delete, dispose, _endTime, _error (+27 more)

### Community 32 - "overall_editor.dart"
Cohesion: 0.03
Nodes (63): build, _busy, _categories, club, compute, createState, delete, duplicate (+55 more)

### Community 33 - "format_value"
Cohesion: 0.09
Nodes (32): {closure#22}(), {closure#4}(), {closure#8}(), warning_out(), {closure#28}(), {closure#11}(), {closure#8}(), {closure#5}() (+24 more)

### Community 34 - "app.js"
Cohesion: 0.14
Nodes (33): toolbarHtml(), adminNav(), appRoot, bindNavGroups(), BOTTOM_NAV, bottomIcon(), bottomNav(), forgetRoute() (+25 more)

### Community 35 - "push.php"
Cohesion: 0.06
Nodes (57): login(), app_secret_ok(), config(), require_signed_in(), send_json(), start_session(), alert_server_error(), backup_dir() (+49 more)

### Community 36 - "member-races.js"
Cohesion: 0.31
Nodes (13): alsoInText(), birdsHtml(), clockTime(), dayText(), esc(), filterRaces(), MONTHS, mountMemberRaces() (+5 more)

### Community 37 - "login.dart"
Cohesion: 0.06
Nodes (30): _bio, biometric, _bioSignIn, _bioUser, build, _busy, _checkBiometric, createState (+22 more)

### Community 38 - "club_admin_logic.dart"
Cohesion: 0.06
Nodes (34): before, d, duplicateLines, event, h, hasZone, _historyActions, historyChanges (+26 more)

### Community 39 - "race_day.dart"
Cohesion: 0.06
Nodes (28): _arrival, build, club, createState, dispose, _error, initState, _load (+20 more)

### Community 40 - "common.dart"
Cohesion: 0.06
Nodes (30): alignment, asset, build, busy, cell, _Checker, child, club (+22 more)

### Community 41 - "join_requests.dart"
Cohesion: 0.06
Nodes (30): build, ChangeHistoryScreen, _ChangeHistoryScreenState, club, createState, _error, _filter, _filters (+22 more)

### Community 42 - "../theme.dart"
Cohesion: 0.05
Nodes (41): build, club, createState, _readers, ReadersScreen, _ReadersScreenState, _reload, build (+33 more)

### Community 43 - "remarks.dart"
Cohesion: 0.06
Nodes (31): _add, build, _categories, club, _confirm, createState, _delete, dispose (+23 more)

### Community 44 - "loading-form.js"
Cohesion: 0.13
Nodes (25): boxX(), check6(), clamp(), FORM_CODE, FORM_DEFAULTS, FORM_LAYOUT, FORM_MARGIN, FORM_QR (+17 more)

### Community 45 - "check-sticker/page.js"
Cohesion: 0.33
Nodes (8): codeDiff(), PILL, render(), card(), decide(), draw(), load(), TABS

### Community 46 - "steps"
Cohesion: 0.07
Nodes (29): runs-on, steps, AVILONX_KEYSTORE_PASSWORD, GH_TOKEN, KEYSTORE_BASE64, jobs, apk, name (+21 more)

### Community 47 - "fail"
Cohesion: 0.16
Nodes (32): fail(), to_utc(), race_entry_release_lock(), entry_share_accept_one(), before_delete(), before_write(), normalize_nfc_uid(), overall_remark_delete_lock() (+24 more)

### Community 48 - "String?"
Cohesion: 0.08
Nodes (23): build, club, createState, _error, initState, _load, _loading, _raceId (+15 more)

### Community 49 - "check_sticker.dart"
Cohesion: 0.07
Nodes (27): _acceptAll, admin, _allow, build, _card, CheckStickerDecide, CheckStickerLoad, CheckStickerScreen (+19 more)

### Community 50 - "package:material_ui/material_ui.dart"
Cohesion: 0.08
Nodes (19): build, choices, _fields, filterParams, onChanged, ResultFilters, value, build (+11 more)

### Community 51 - "race_live.dart"
Cohesion: 0.10
Nodes (21): build, createState, dispose, distance, hasDistance, _hms, initState, mpm (+13 more)

### Community 52 - "rows"
Cohesion: 0.13
Nodes (21): {closure#10}(), {closure#11}(), {closure#12}(), {closure#13}(), {closure#14}(), {closure#15}(), {closure#2}(), {closure#5}() (+13 more)

### Community 53 - "members.dart"
Cohesion: 0.08
Nodes (25): build, club, createState, dispose, _error, _f, _field, initState (+17 more)

### Community 54 - "sheet-import.js"
Cohesion: 0.13
Nodes (43): clockWays(), tagExpired(), decodeExcelBarcodeImages(), entrySheetRowsFromWorksheet(), formCodeCells(), formQrBox(), parseFormQr(), remarksCheck() (+35 more)

### Community 55 - "format.dart"
Cohesion: 0.08
Nodes (23): at, d, dayLabel, flightTime, formatNfcUid, hasZone, km, normalizeNfcUid (+15 more)

### Community 56 - "shared_entries.dart"
Cohesion: 0.08
Nodes (24): _accept, _acceptAll, admin, build, club, _counts, createState, decide (+16 more)

### Community 57 - "club/clock.dart"
Cohesion: 0.09
Nodes (22): build, _clock, _clockCode, _clockTag, club, ClubClockScreen, _ClubClockScreenState, _code (+14 more)

### Community 58 - "club_logic.dart"
Cohesion: 0.09
Nodes (20): Arrival, at, clock, findByCode, findByTag, inRace, key, latestRace (+12 more)

### Community 59 - "landing.js"
Cohesion: 0.13
Nodes (15): SUPABASE_KEY, SUPABASE_URL, FORMSPREE_FORM, accessToken(), reportError(), seen, form, getLang() (+7 more)

### Community 60 - "loadSpreadsheetParser"
Cohesion: 0.16
Nodes (19): loadSpreadsheetParser(), mountBirdImport(), HEADERS, NO_PHOTO, normalizeImportHeader(), parseBirdRows(), TEMPLATE, blankLap() (+11 more)

### Community 61 - "member_overall.dart"
Cohesion: 0.10
Nodes (19): build, _busy, _categories, club, compute, createState, _error, _id (+11 more)

### Community 62 - "dashboard.dart"
Cohesion: 0.10
Nodes (18): all, _body, build, clocks, club, _count, createState, _DashboardData (+10 more)

### Community 63 - "coordinates.dart"
Cohesion: 0.10
Nodes (18): accuracy, best, bestFix, d, degrees, dmsParts, dmsText, dmsToDecimal (+10 more)

### Community 64 - "digit-reader.js"
Cohesion: 0.16
Nodes (18): DIGIT_MODELS, areaResize(), boxInk(), boxTo28(), classifyDigit(), convPool(), digitChances(), inkWeights() (+10 more)

### Community 65 - "run.mjs"
Cohesion: 0.10
Nodes (11): ACCOUNTS, { chromium }, PAGES, args, { chromium }, pct(), require, ROOT (+3 more)

### Community 66 - "menu_grid.dart"
Cohesion: 0.10
Nodes (19): adminOnly, badge, badges, build, clubMenu, groups, icon, key (+11 more)

### Community 67 - "check_sticker.php"
Cohesion: 0.09
Nodes (25): billing_functions(), check_sticker_birds(), check_sticker_decide(), check_sticker_functions(), check_sticker_list(), check_sticker_offer(), {closure#2}(), {closure#5}() (+17 more)

### Community 68 - "notifications.dart"
Cohesion: 0.10
Nodes (12): backgroundCheck, checkNotifications, _init, initialize, _lastKey, nextAfter, _plugin, _ready (+4 more)

### Community 69 - "my_coordinates.dart"
Cohesion: 0.11
Nodes (15): Fix, build, club, createState, dispose, _fix, MyCoordinatesScreen, _MyCoordinatesScreenState (+7 more)

### Community 70 - "createRadarScan"
Cohesion: 0.19
Nodes (15): t(), createRadarScan(), blip(), close(), destroy(), readerState(), report(), audio() (+7 more)

### Community 71 - "race_checks.dart"
Cohesion: 0.20
Nodes (7): build, names, off, onChanged, RaceChecks, raceNames, shownRows

### Community 72 - "combobox.js"
Cohesion: 0.26
Nodes (15): choose(), close(), enabledAt(), escapeText(), filter(), fold(), isSheet(), labelOf() (+7 more)

### Community 73 - "neo_nav.dart"
Cohesion: 0.12
Nodes (14): build, center, icon, item, items, label, NeoNavBar, NeoNavItem (+6 more)

### Community 74 - "widget_test.dart"
Cohesion: 0.13
Nodes (5): ScanSheet, ScanSheetState, main, member, main

### Community 75 - "update.dart"
Cohesion: 0.12
Nodes (14): apk, AppRelease, asset, assets, m, match, newerRelease, parse (+6 more)

### Community 76 - "login/page.js"
Cohesion: 0.29
Nodes (14): forgetActivity(), IDLE_MINUTES, idleFor(), markActive(), read(), watchIdle(), homeFor(), loginMessage() (+6 more)

### Community 77 - "share_results.dart"
Cohesion: 0.13
Nodes (11): build, _busy, _card, createState, rows, _share, ShareResultsPage, _ShareResultsPageState (+3 more)

### Community 78 - "StatelessWidget"
Cohesion: 0.13
Nodes (14): AvilonxApp, ClubClosedScreen, SuperAdminScreen, AlsoJoinPicker, OverallLapBanner, AgeTag, AvHeader, CheckerStrip (+6 more)

### Community 79 - "offline_queue.dart"
Cohesion: 0.13
Nodes (12): add, describe, flush, _flushing, _key, OfflineQueue, pending, _read (+4 more)

### Community 80 - "biometric.dart"
Cohesion: 0.13
Nodes (10): _auth, available, BiometricLogin, confirm, disable, enable, savedUsername, _storage (+2 more)

### Community 81 - "config.dart"
Cohesion: 0.13
Nodes (9): _base, clean, defaultBase, isSet, _key, load, save, Server (+1 more)

### Community 82 - "excel-import.js"
Cohesion: 0.34
Nodes (13): EXCEL_RELATIONSHIP_NAMESPACE, excelCellAddress(), excelDirectChild(), excelImageMimeType(), excelNamespacedAttribute(), excelRelationshipMap(), excelRelsPath(), excelXMLNodes() (+5 more)

### Community 83 - "team.dart"
Cohesion: 0.08
Nodes (24): Profile, build, club, ClubSettingsScreen, _ClubSettingsScreenState, createState, _error, initState (+16 more)

### Community 84 - "android-app.js"
Cohesion: 0.28
Nodes (11): bindAppUpdateButton(), checkAndroidUpdate(), isNewer(), latestRelease(), parseRelease(), rememberAndroidApp(), showUpdate(), store (+3 more)

### Community 85 - "AvilonX loft RFID reader (ESP8266 or ESP32)"
Cohesion: 0.05
Nodes (37): How AvilonX PHP is built, Tests, Backups (PHP version), AvilonX PHP on online hosting, Error emails, Every-minute job and nightly backups, Forgot password emails, Security notes (+29 more)

### Community 86 - "member_races_logic.dart"
Cohesion: 0.15
Nodes (12): also, alsoInText, claimLine, clubs, dayText, filterRaces, m, _months (+4 more)

### Community 87 - "../api.dart"
Cohesion: 0.08
Nodes (22): build, club, createState, _error, initState, _load, _open, _points (+14 more)

### Community 88 - "club_and_login_test.dart"
Cohesion: 0.15
Nodes (7): answer, asked, authenticate, getAvailableBiometrics, has, isDeviceSupported, main

### Community 89 - "form-match.js"
Cohesion: 0.32
Nodes (12): digitsOf(), digitsScore(), knownPrefixes(), lettersDistance(), lettersOf(), matchFormRows(), memberLeading(), MISSED (+4 more)

### Community 91 - "package:flutter_test/flutter_test.dart"
Cohesion: 0.22
Nodes (3): main, race, main

### Community 92 - "admin/readers/page.js"
Cohesion: 0.47
Nodes (11): pageUrl(), agoText(), formatSerial(), lastTagCell(), missingReaderSql(), onlineSummary(), readerSqlNotice, readerStatusCell() (+3 more)

### Community 93 - "admin-toolbar.js"
Cohesion: 0.33
Nodes (9): applyPageSearch(), go(), ICONS, menu(), mountBell(), mountFind(), mountToolbar(), PRIMARY (+1 more)

### Community 95 - "sheet-parse.js"
Cohesion: 0.33
Nodes (10): validateRows(), compactCode(), ENTRY_CATEGORIES, ENTRY_RACE_TYPES, pick(), sheetBird(), sheetCategory(), sheetMember() (+2 more)

### Community 97 - "also-join.js"
Cohesion: 0.33
Nodes (10): checkboxes(), fillShareCells(), mountAlsoJoinBox(), openAlsoJoin(), raceLabel(), sendShares(), shareCell(), sharesOfRace() (+2 more)

### Community 98 - "club-lock.js"
Cohesion: 0.39
Nodes (7): lockScreen(), shown, showWarnings(), status(), watchClubAccount(), icon(), PATHS

### Community 99 - "i18n.js"
Cohesion: 0.39
Nodes (8): ATTRS, bindLanguageSwitch(), getLang(), languageSwitchHtml(), setLang(), startTranslation(), TL, translateNode()

### Community 101 - "website_parity_test.dart"
Cohesion: 0.14
Nodes (5): main, tall, main, member, tall

### Community 102 - "admin/history/page.js"
Cohesion: 0.36
Nodes (7): ACTIONS, changes(), FIELDS, label(), render(), show(), TABLES

### Community 103 - "device-session.js"
Cohesion: 0.57
Nodes (6): ago(), claimDevice(), deviceId(), deviceLabel(), releaseDevice(), watchDevice()

### Community 106 - "sheet-check.js"
Cohesion: 0.48
Nodes (6): nextRowToCheck(), ocrUnsure(), rowNeedsCheck(), SHEET_FIELDS, someDigitUnsure(), unsureFields()

### Community 107 - "package.json"
Cohesion: 0.33
Nodes (6): mnist, dependencies, mnist@1.1.0, description, name, private

### Community 108 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 109 - "bird_age_test.dart"
Cohesion: 0.33
Nodes (3): main, members, open

### Community 110 - "basketing-sheet.js"
Cohesion: 0.70
Nodes (4): basketingSheetHtml(), loadQr(), printBasketingSheet(), resultsLink()

### Community 111 - "handwriting-samples.js"
Cohesion: 0.70
Nodes (4): digitsOf(), handwritingSamples(), pictureBase64(), sendHandwritingSamples()

### Community 115 - "Push notifications (PHP version)"
Cohesion: 0.50
Nodes (3): How it works, Push notifications (PHP version), Setup

## Knowledge Gaps
- **1182 isolated node(s):** `addEntry`, `addRemark`, `adminRecordClock`, `allBirds`, `allClubs` (+1177 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1694 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **25 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `ApiError` connect `q` to `Exception`, `fail`?**
  _High betweenness centrality (0.440) - this node is a cross-community bridge._
- **Are the 119 inferred relationships involving `fail()` (e.g. with `login()` and `billing_date()`) actually correct?**
  _`fail()` has 119 INFERRED edges - model-reasoned connections that need verification._
- **What connects `addEntry`, `addRemark`, `adminRecordClock` to the rest of the system?**
  _1182 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `api.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.012738853503184714 - nodes in this community are weakly interconnected._
- **Why does `ApiException` connect `Exception` to `api.dart`?**
  _High betweenness centrality (0.440) - this node is a cross-community bridge._
- **Are the 108 inferred relationships involving `q()` (e.g. with `login()` and `billing_count_entry()`) actually correct?**
  _`q()` has 108 INFERRED edges - model-reasoned connections that need verification._
- **Should `row` be split into smaller, more focused modules?**
  _Cohesion score 0.06583850931677018 - nodes in this community are weakly interconnected._