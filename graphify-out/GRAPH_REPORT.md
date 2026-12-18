# Graph Report - Avilonx  (2026-12-18)

## Corpus Check
- 247 files · ~256,921 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 33 file(s) not represented in the graph (top: (none) 12, .xml 8, .ttf 7)

## Summary
- 3565 nodes · 8034 edges · 142 communities (120 shown, 22 thin omitted)
- Extraction: 86% EXTRACTED · 14% INFERRED · 0% AMBIGUOUS · INFERRED: 1127 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `4ae78119`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- api.dart
- avilonx-usb-reader.ino
- q
- admin/results/page.js
- escapeHTML
- entries/page.js
- credits.php
- numpy
- points.dart
- screens/clock.dart
- more.dart
- entries.dart
- stickers/shared.js
- join_club.dart
- rpc.php
- overall.php
- main.dart
- member_clubs.php
- js/shared.js
- Query
- formatDateSeconds
- package:material_ui/material_ui.dart
- theme.dart
- sticker_scan_box.dart
- results.dart
- birds.dart
- dependencies
- State
- String?
- member/history/page.js
- dms_input.dart
- races.dart
- overall_editor.dart
- format_value
- app.js
- push.php
- File Structure
- login.dart
- club_admin_logic.dart
- race_day.dart
- common.dart
- join_requests.dart
- js/shared.js
- remarks.dart
- loading-form.js
- avilonx-rfid-reader.ino
- steps
- row
- my_coordinates.dart
- check_sticker.dart
- website_parity_test.dart
- race_live.dart
- entry_shares.php
- members.dart
- sheet-import.js
- format.dart
- shared_entries.dart
- club/clock.dart
- club_logic.dart
- landing.js
- String
- member_overall.dart
- dashboard.dart
- coordinates.dart
- digit-reader.js
- run.mjs
- menu_grid.dart
- member_sticker_clock
- notifications.dart
- neo_nav.dart
- fail
- push.php
- combobox.js
- beginRtc
- ../theme.dart
- update.dart
- login/page.js
- share_results.dart
- widget_test.dart
- offline_queue.dart
- biometric.dart
- config.dart
- excel-import.js
- club-lock.js
- android-app.js
- AvilonX loft RFID reader (ESP8266 or ESP32)
- member_races_logic.dart
- ../theme.dart
- club_and_login_test.dart
- form-match.js
- menus_and_screens_test.dart
- loadSpreadsheetParser
- admin/readers/page.js
- admin-toolbar.js
- loop
- sheet-parse.js
- formatDate
- rpc_functions
- formatDateSeconds
- i18n.js
- package:flutter_test/flutter_test.dart
- showup.dart
- also-join.js
- device-session.js
- Settings
- member_races_test.dart
- member/overall/page.js
- package.json
- analysis_options.yaml
- readRFID
- basketing-sheet.js
- handwriting-samples.js
- api.cjs
- member-races.cjs
- sheet-check.js
- Push notifications (PHP version)
- MainActivity.kt
- sw.js
- run.sh
- CLAUDE.md
- .claude/CLAUDE.md
- SYNC-FROM-MAYMA.md
- Exception
- StatelessWidget
- club/shell.dart
- RtcKind
- get-data.sh
- uploads/README.md
- ScreenEvent
- TapItem
- AddEntrySheet
- update-check.js
- race_checks.dart
- EntriesScreen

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
10. `supabase` - 58 edges

## Surprising Connections (you probably didn't know these)
- `Review Focus` --references--> `push_queue()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-reply-results-per-club.md → api/lib/push.php
- `Task 3: Every results page stays per club (regression checks)` --references--> `season_standings()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-reply-results-per-club.md → api/lib/rpc_extra.php
- `Every-minute job and nightly backups` --references--> `backup_dir()`  [INFERRED]
  docs/HOSTING.md → api/lib/ops.php
- `Task 4: Website lines` --references--> `showScanResult()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-sticker-several-clubs.md → assets/js/sticker-scan-box.js
- `Task 5: App lines` --references--> `versionName()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-sticker-several-clubs.md → assets/js/android-app.js

## Import Cycles
- None detected.

## Communities (142 total, 22 thin omitted)

### Community 0 - "api.dart"
Cohesion: 0.01
Nodes (151): addEntry, addRemark, adminRecordClock, allBirds, allClubs, Api, Backend, bondedBirds (+143 more)

### Community 1 - "avilonx-usb-reader.ino"
Cohesion: 0.07
Nodes (37): avilonxServer(), checkButton(), countSaved(), dropOldestTap(), forgetWifi(), handleForget(), handleStatus(), handleTap() (+29 more)

### Community 2 - "q"
Cohesion: 0.08
Nodes (54): ApiError, app_secret_ok(), can_manage_club_data(), current_club_id(), current_member_id(), db_connection_busy(), deny(), is_app_admin() (+46 more)

### Community 3 - "admin/results/page.js"
Cohesion: 0.08
Nodes (56): cardStatus(), CHECK_STICKER_TAG, CLOCK, entryExtras(), OFFLINE_TAG, PIN, resultCardHtml(), resultCardsHtml() (+48 more)

### Community 4 - "escapeHTML"
Cohesion: 0.13
Nodes (40): mountAccountEmail(), bestFix(), dmsParts(), dmsText(), LISTEN_MS, quality(), render(), TARGET_M (+32 more)

### Community 5 - "entries/page.js"
Cohesion: 0.11
Nodes (55): formatNfcUid(), isIos(), listenForDeviceScans(), listenForReaderKeys(), NFC_HELP, nfcClockingLink(), nfcSetupGuideHtml(), normalizeNfcUid() (+47 more)

### Community 6 - "credits.php"
Cohesion: 0.07
Nodes (62): bill_day(), bill_out(), billing_club(), billing_count_entry(), billing_date(), billing_log(), billing_mark_deleted(), billing_superadmin() (+54 more)

### Community 7 - "numpy"
Cohesion: 0.07
Nodes (29): pack(), make(), load_mnist(), photo_28(), photo_box(), to28(), _weights(), area_resize() (+21 more)

### Community 8 - "points.dart"
Cohesion: 0.17
Nodes (10): build, club, createState, _error, initState, _load, _open, _points (+2 more)

### Community 9 - "screens/clock.dart"
Cohesion: 0.03
Nodes (57): build, _checkEntry, _checkNote, _checkOffer, _checkOpen, club, _code, _codeRead (+49 more)

### Community 10 - "more.dart"
Cohesion: 0.04
Nodes (25): build, club, _countRequests, createState, initState, onSignedOut, _open, profile (+17 more)

### Community 11 - "entries.dart"
Cohesion: 0.04
Nodes (49): _add, _alsoJoin, _autoTick, _autoTicked, _bonding, build, _category, club (+41 more)

### Community 12 - "stickers/shared.js"
Cohesion: 0.10
Nodes (44): bindPageTabs(), pageTabsHtml(), render(), savedSize(), show(), splitWholeWidth(), UNIT_INPUTS, isSecretCode() (+36 more)

### Community 13 - "join_club.dart"
Cohesion: 0.08
Nodes (22): build, _cancel, _claim, ClaimChoices, club, createState, dispose, JoinClubScreen (+14 more)

### Community 14 - "rpc.php"
Cohesion: 0.06
Nodes (40): {closure#5}(), check_new_password(), create_auth_user(), normalize_username(), require_app_admin(), require_superadmin(), set_password(), transaction() (+32 more)

### Community 15 - "overall.php"
Cohesion: 0.06
Nodes (56): db(), val(), ensure_entry_shares_schema(), ensure_handwriting_schema(), {closure#12}(), {closure#25}(), ensure_member_clubs_schema(), join_link_member() (+48 more)

### Community 16 - "main.dart"
Cohesion: 0.07
Nodes (21): _auth, _bio, biometric, build, _closedReason, createState, dispose, _Gate (+13 more)

### Community 17 - "member_clubs.php"
Cohesion: 0.07
Nodes (36): {closure#14}(), {closure#16}(), {closure#17}(), {closure#18}(), {closure#20}(), {closure#22}(), {closure#23}(), {closure#4}() (+28 more)

### Community 18 - "js/shared.js"
Cohesion: 0.10
Nodes (34): renderPage(), coord2(), dbError(), fail(), missingSchemaMessage(), normalizeImportHeader(), USERNAME_RE, bindCoordinateEditor() (+26 more)

### Community 19 - "Query"
Cohesion: 0.06
Nodes (29): isOffline(), keepScan(), pendingScans(), read(), send(), sendKeptScans(), sentScans(), startOfflineSender() (+21 more)

### Community 20 - "formatDateSeconds"
Cohesion: 0.16
Nodes (26): CLOCK, flightClock(), FORECAST_SPEEDS, phClock(), speedForecast(), utcMs(), labelRacesWithClub(), myMemberIds() (+18 more)

### Community 21 - "package:material_ui/material_ui.dart"
Cohesion: 0.08
Nodes (24): Profile, build, club, ClubSettingsScreen, _ClubSettingsScreenState, createState, _error, initState (+16 more)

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
Cohesion: 0.06
Nodes (37): AuthGate, _AuthGateState, ClockScreen, _ClockScreenState, BillingScreen, _BillingScreenState, build, _buy (+29 more)

### Community 28 - "String?"
Cohesion: 0.09
Nodes (18): build, choices, _fields, filterParams, onChanged, ResultFilters, value, build (+10 more)

### Community 29 - "member/history/page.js"
Cohesion: 0.11
Nodes (31): addClockVideo(), checkVideo(), chooseVideo(), clockVideos(), EXT, MAX_VIDEO_BYTES, MAX_VIDEO_SECONDS, playClockVideo() (+23 more)

### Community 30 - "dms_input.dart"
Cohesion: 0.12
Nodes (12): build, _changed, createState, dispose, initial, initState, latitude, onChanged (+4 more)

### Community 31 - "races.dart"
Cohesion: 0.06
Nodes (35): build, club, _confirm, createState, _delete, dispose, _endTime, _error (+27 more)

### Community 32 - "overall_editor.dart"
Cohesion: 0.03
Nodes (63): build, _busy, _categories, club, compute, createState, delete, duplicate (+55 more)

### Community 33 - "format_value"
Cohesion: 0.09
Nodes (34): {closure#22}(), {closure#4}(), {closure#8}(), warning_out(), to_utc(), {closure#28}(), {closure#11}(), {closure#5}() (+26 more)

### Community 34 - "app.js"
Cohesion: 0.13
Nodes (34): toolbarHtml(), adminNav(), appRoot, bindNavGroups(), BOTTOM_NAV, bottomIcon(), bottomNav(), forgetRoute() (+26 more)

### Community 35 - "push.php"
Cohesion: 0.12
Nodes (24): login(), config(), hash_password(), start_session(), alert_server_error(), backup_dir(), client_ip(), {closure#10}() (+16 more)

### Community 36 - "File Structure"
Cohesion: 0.10
Nodes (34): {closure#15}(), member_results_all(), {closure#33}(), public_race_results(), race_result_rows(), result_filters(), alsoInText(), birdsHtml() (+26 more)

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

### Community 42 - "js/shared.js"
Cohesion: 0.09
Nodes (30): t(), createRadarScan(), blip(), close(), destroy(), readerState(), report(), audio() (+22 more)

### Community 43 - "remarks.dart"
Cohesion: 0.06
Nodes (31): _add, build, _categories, club, _confirm, createState, _delete, dispose (+23 more)

### Community 44 - "loading-form.js"
Cohesion: 0.12
Nodes (28): boxX(), check6(), clamp(), FORM_CODE, FORM_DEFAULTS, FORM_LAYOUT, FORM_MARGIN, FORM_QR (+20 more)

### Community 45 - "avilonx-rfid-reader.ino"
Cohesion: 0.06
Nodes (35): beginDisplay(), beginRouterConnection(), cleanHex(), forgetRouterWifi(), handleApSave(), handleDeviceSave(), handleNetworks(), handleServerSave() (+27 more)

### Community 46 - "steps"
Cohesion: 0.07
Nodes (29): runs-on, steps, AVILONX_KEYSTORE_PASSWORD, GH_TOKEN, KEYSTORE_BASE64, jobs, apk, name (+21 more)

### Community 47 - "row"
Cohesion: 0.08
Nodes (47): now_utc(), row(), after_write(), audit(), before_write(), email_ok(), email_rules(), loft_distance_m() (+39 more)

### Community 48 - "my_coordinates.dart"
Cohesion: 0.11
Nodes (15): Fix, build, club, createState, dispose, _fix, MyCoordinatesScreen, _MyCoordinatesScreenState (+7 more)

### Community 49 - "check_sticker.dart"
Cohesion: 0.07
Nodes (27): _acceptAll, admin, _allow, build, _card, CheckStickerDecide, CheckStickerLoad, CheckStickerScreen (+19 more)

### Community 50 - "website_parity_test.dart"
Cohesion: 0.11
Nodes (7): main, rows, main, tall, main, member, tall

### Community 51 - "race_live.dart"
Cohesion: 0.09
Nodes (22): build, camera, createState, dispose, distance, hasDistance, _hms, initState (+14 more)

### Community 52 - "entry_shares.php"
Cohesion: 0.07
Nodes (36): is_superadmin(), rows(), {closure#10}(), {closure#11}(), {closure#12}(), {closure#13}(), {closure#14}(), {closure#15}() (+28 more)

### Community 53 - "members.dart"
Cohesion: 0.08
Nodes (25): build, club, createState, dispose, _error, _f, _field, initState (+17 more)

### Community 54 - "sheet-import.js"
Cohesion: 0.14
Nodes (40): clockWays(), tagExpired(), decodeExcelBarcodeImages(), entrySheetRowsFromWorksheet(), parseFormQr(), mountEntrySheetImport(), clubForm(), fillStickersFromSequence() (+32 more)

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

### Community 60 - "String"
Cohesion: 0.12
Nodes (31): addHistory(), avilonxServer(), drawLine(), drawTitle(), drawWrapped(), eachQueueFile(), handleStatus(), handleTap() (+23 more)

### Community 61 - "member_overall.dart"
Cohesion: 0.10
Nodes (19): build, _busy, _categories, club, compute, createState, _error, _id (+11 more)

### Community 62 - "dashboard.dart"
Cohesion: 0.08
Nodes (21): all, _body, build, clocks, club, _count, createState, _DashboardData (+13 more)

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

### Community 67 - "member_sticker_clock"
Cohesion: 0.13
Nodes (24): check_sticker_birds(), check_sticker_club(), check_sticker_decide(), check_sticker_list(), check_sticker_of_entry(), check_sticker_offer(), {closure#10}(), {closure#2}() (+16 more)

### Community 68 - "notifications.dart"
Cohesion: 0.10
Nodes (12): backgroundCheck, checkNotifications, _init, initialize, _lastKey, nextAfter, _plugin, _ready (+4 more)

### Community 69 - "neo_nav.dart"
Cohesion: 0.12
Nodes (14): build, center, icon, item, items, label, NeoNavBar, NeoNavItem (+6 more)

### Community 70 - "fail"
Cohesion: 0.17
Nodes (29): fail(), race_entry_release_lock(), entry_share_accept_one(), before_delete(), overall_remark_delete_lock(), {closure#1}(), {closure#2}(), {closure#3}() (+21 more)

### Community 71 - "push.php"
Cohesion: 0.15
Nodes (26): {closure#4}(), require_signed_in(), send_json(), {closure#7}(), b64url(), clock_push_detail(), clock_push_members(), {closure#1}() (+18 more)

### Community 72 - "combobox.js"
Cohesion: 0.26
Nodes (15): choose(), close(), enabledAt(), escapeText(), filter(), fold(), isSheet(), labelOf() (+7 more)

### Community 73 - "beginRtc"
Cohesion: 0.17
Nodes (23): bcdToDec(), beginRtc(), civilFromDays(), daysFromCivil(), decToBcd(), ds1302Begin(), ds1302Detect(), ds1302End() (+15 more)

### Community 74 - "../theme.dart"
Cohesion: 0.05
Nodes (44): build, club, createState, _readers, ReadersScreen, _ReadersScreenState, _reload, build (+36 more)

### Community 75 - "update.dart"
Cohesion: 0.12
Nodes (14): apk, AppRelease, asset, assets, m, match, newerRelease, parse (+6 more)

### Community 76 - "login/page.js"
Cohesion: 0.29
Nodes (14): forgetActivity(), IDLE_MINUTES, idleFor(), markActive(), read(), watchIdle(), homeFor(), loginMessage() (+6 more)

### Community 77 - "share_results.dart"
Cohesion: 0.13
Nodes (11): build, _busy, _card, createState, rows, _share, ShareResultsPage, _ShareResultsPageState (+3 more)

### Community 78 - "widget_test.dart"
Cohesion: 0.12
Nodes (5): ScanSheet, ScanSheetState, main, member, main

### Community 79 - "offline_queue.dart"
Cohesion: 0.13
Nodes (12): add, describe, flush, _flushing, _key, OfflineQueue, pending, _read (+4 more)

### Community 80 - "biometric.dart"
Cohesion: 0.14
Nodes (9): _auth, available, BiometricLogin, confirm, disable, enable, savedUsername, _storage (+1 more)

### Community 81 - "config.dart"
Cohesion: 0.14
Nodes (9): _base, clean, defaultBase, isSet, _key, load, save, Server (+1 more)

### Community 82 - "excel-import.js"
Cohesion: 0.34
Nodes (13): EXCEL_RELATIONSHIP_NAMESPACE, excelCellAddress(), excelDirectChild(), excelImageMimeType(), excelNamespacedAttribute(), excelRelationshipMap(), excelRelsPath(), excelXMLNodes() (+5 more)

### Community 83 - "club-lock.js"
Cohesion: 0.39
Nodes (7): lockScreen(), shown, showWarnings(), status(), watchClubAccount(), icon(), PATHS

### Community 84 - "android-app.js"
Cohesion: 0.28
Nodes (11): bindAppUpdateButton(), checkAndroidUpdate(), isNewer(), latestRelease(), parseRelease(), rememberAndroidApp(), showUpdate(), store (+3 more)

### Community 85 - "AvilonX loft RFID reader (ESP8266 or ESP32)"
Cohesion: 0.05
Nodes (37): How AvilonX PHP is built, Tests, Backups (PHP version), AvilonX PHP on online hosting, Error emails, Every-minute job and nightly backups, Forgot password emails, Security notes (+29 more)

### Community 86 - "member_races_logic.dart"
Cohesion: 0.13
Nodes (14): also, alsoInText, claimLine, clubs, clubToggleText, dayText, filterRaces, hasOtherClubs (+6 more)

### Community 87 - "../theme.dart"
Cohesion: 0.09
Nodes (20): at, build, createState, false, initState, minutes, phDateTime, readerAgo (+12 more)

### Community 88 - "club_and_login_test.dart"
Cohesion: 0.13
Nodes (8): answer, asked, authenticate, FakeAuth, getAvailableBiometrics, has, isDeviceSupported, main

### Community 89 - "form-match.js"
Cohesion: 0.32
Nodes (12): digitsOf(), digitsScore(), knownPrefixes(), lettersDistance(), lettersOf(), matchFormRows(), memberLeading(), MISSED (+4 more)

### Community 90 - "menus_and_screens_test.dart"
Cohesion: 0.11
Nodes (5): Note, main, members, open, keys

### Community 91 - "loadSpreadsheetParser"
Cohesion: 0.16
Nodes (19): loadSpreadsheetParser(), mountBirdImport(), HEADERS, NO_PHOTO, normalizeImportHeader(), parseBirdRows(), TEMPLATE, blankLap() (+11 more)

### Community 92 - "admin/readers/page.js"
Cohesion: 0.47
Nodes (11): pageUrl(), agoText(), formatSerial(), lastTagCell(), missingReaderSql(), onlineSummary(), readerSqlNotice, readerStatusCell() (+3 more)

### Community 93 - "admin-toolbar.js"
Cohesion: 0.33
Nodes (9): applyPageSearch(), go(), ICONS, menu(), mountBell(), mountFind(), mountToolbar(), PRIMARY (+1 more)

### Community 94 - "loop"
Cohesion: 0.13
Nodes (19): beep(), blink(), buttonDown(), buzzerWrite(), checkResetButton(), clockSource(), jsonField(), keepOnline() (+11 more)

### Community 95 - "sheet-parse.js"
Cohesion: 0.33
Nodes (10): validateRows(), compactCode(), ENTRY_CATEGORIES, ENTRY_RACE_TYPES, pick(), sheetBird(), sheetCategory(), sheetMember() (+2 more)

### Community 96 - "formatDate"
Cohesion: 0.09
Nodes (50): APK_URL, mountAppDownload(), bindCopyButtons(), bindDateFilter(), birdsTable(), credits(), dateFilterHtml(), dayAfter() (+42 more)

### Community 97 - "rpc_functions"
Cohesion: 0.13
Nodes (13): billing_functions(), check_sticker_functions(), credit_functions(), entry_share_functions(), handwriting_functions(), ops_functions(), overall_functions(), password_reset_functions() (+5 more)

### Community 98 - "formatDateSeconds"
Cohesion: 0.09
Nodes (40): asUtc(), clockedWith(), exportRaceToExcel(), flightText(), raceRows(), sexLabel(), SHOW_LABEL, showUpKey() (+32 more)

### Community 99 - "i18n.js"
Cohesion: 0.39
Nodes (8): ATTRS, bindLanguageSwitch(), getLang(), languageSwitchHtml(), setLang(), startTranslation(), TL, translateNode()

### Community 100 - "package:flutter_test/flutter_test.dart"
Cohesion: 0.14
Nodes (4): main, race, main, main

### Community 101 - "showup.dart"
Cohesion: 0.17
Nodes (12): build, club, createState, _error, initState, _load, _loading, _raceId (+4 more)

### Community 102 - "also-join.js"
Cohesion: 0.33
Nodes (10): checkboxes(), fillShareCells(), mountAlsoJoinBox(), openAlsoJoin(), raceLabel(), sendShares(), shareCell(), sharesOfRace() (+2 more)

### Community 103 - "device-session.js"
Cohesion: 0.57
Nodes (6): ago(), claimDevice(), deviceId(), deviceLabel(), releaseDevice(), watchDevice()

### Community 104 - "Settings"
Cohesion: 0.25
Nodes (8): Settings, apPassword, apSsid, deviceKey, magic, password, serverUrl, ssid

### Community 106 - "member/overall/page.js"
Cohesion: 0.43
Nodes (6): fmt(), fold(), NOTES, pts(), render(), draw()

### Community 107 - "package.json"
Cohesion: 0.33
Nodes (6): mnist, dependencies, mnist@1.1.0, description, name, private

### Community 108 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 109 - "readRFID"
Cohesion: 0.47
Nodes (6): pollRfid(), readRFID(), rfidAnswers(), rfidTask(), startRfidReader(), watchRfidReader()

### Community 110 - "basketing-sheet.js"
Cohesion: 0.70
Nodes (4): basketingSheetHtml(), loadQr(), printBasketingSheet(), resultsLink()

### Community 111 - "handwriting-samples.js"
Cohesion: 0.70
Nodes (4): digitsOf(), handwritingSamples(), pictureBase64(), sendHandwritingSamples()

### Community 114 - "sheet-check.js"
Cohesion: 0.48
Nodes (6): nextRowToCheck(), ocrUnsure(), rowNeedsCheck(), SHEET_FIELDS, someDigitUnsure(), unsureFields()

### Community 115 - "Push notifications (PHP version)"
Cohesion: 0.50
Nodes (3): How it works, Push notifications (PHP version), Setup

### Community 125 - "StatelessWidget"
Cohesion: 0.13
Nodes (14): AvilonxApp, ClubClosedScreen, SuperAdminScreen, AlsoJoinPicker, OverallLapBanner, AgeTag, AvHeader, CheckerStrip (+6 more)

### Community 126 - "club/shell.dart"
Cohesion: 0.08
Nodes (16): build, clubName, ClubShell, _ClubShellState, createState, onSignedOut, profile, _tab (+8 more)

### Community 127 - "RtcKind"
Cohesion: 0.50
Nodes (4): RtcKind, RTC_DS1302, RTC_DS3231, RTC_NONE

### Community 136 - "ScreenEvent"
Cohesion: 0.50
Nodes (4): ScreenEvent, EVENT_NONE, EVENT_REPLY, EVENT_TAP

### Community 137 - "TapItem"
Cohesion: 0.67
Nodes (3): TapItem, atMs, uid

### Community 139 - "update-check.js"
Cohesion: 0.60
Nodes (5): check(), reloadFresh(), showBanner(), startUpdateCheck(), versionOf()

### Community 140 - "race_checks.dart"
Cohesion: 0.20
Nodes (7): build, names, off, onChanged, RaceChecks, raceNames, shownRows

## Knowledge Gaps
- **1216 isolated node(s):** `magic`, `ssid`, `password`, `deviceKey`, `apSsid` (+1211 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1746 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **22 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `ApiError` connect `q` to `fail`, `Exception`?**
  _High betweenness centrality (0.378) - this node is a cross-community bridge._
- **Are the 119 inferred relationships involving `fail()` (e.g. with `login()` and `billing_date()`) actually correct?**
  _`fail()` has 119 INFERRED edges - model-reasoned connections that need verification._
- **What connects `magic`, `ssid`, `password` to the rest of the system?**
  _1216 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `api.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.012738853503184714 - nodes in this community are weakly interconnected._
- **Why does `ApiException` connect `Exception` to `api.dart`?**
  _High betweenness centrality (0.378) - this node is a cross-community bridge._
- **Are the 108 inferred relationships involving `q()` (e.g. with `login()` and `billing_count_entry()`) actually correct?**
  _`q()` has 108 INFERRED edges - model-reasoned connections that need verification._
- **Should `avilonx-usb-reader.ino` be split into smaller, more focused modules?**
  _Cohesion score 0.06868686868686869 - nodes in this community are weakly interconnected._