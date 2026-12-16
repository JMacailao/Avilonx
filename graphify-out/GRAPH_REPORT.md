# Graph Report - Avilonx  (2026-12-15)

## Corpus Check
- 260 files · ~278,127 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 35 file(s) not represented in the graph (top: (none) 12, .xml 8, .ttf 7)

## Summary
- 3448 nodes · 7739 edges · 142 communities (115 shown, 27 thin omitted)
- Extraction: 85% EXTRACTED · 15% INFERRED · 0% AMBIGUOUS · INFERRED: 1142 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `786d0dd3`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- api.dart
- q
- q
- admin/results/page.js
- escapeHTML
- entries/page.js
- credits.php
- numpy
- String?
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
- settings.dart
- steps
- fail
- my_coordinates.dart
- check_sticker.dart
- shared_entries_test.dart
- race_live.dart
- entry_shares.php
- members.dart
- sheet-import.js
- format.dart
- shared_entries.dart
- club/clock.dart
- club_logic.dart
- landing.js
- history.dart
- member_overall.dart
- dashboard.dart
- coordinates.dart
- digit-reader.js
- run.mjs
- menu_grid.dart
- val
- notifications.dart
- neo_nav.dart
- system.js
- push.php
- combobox.js
- lib.js
- ../widgets/common.dart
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
- MaterialPageRoute
- admin/readers/page.js
- admin-toolbar.js
- motion.js
- sheet-parse.js
- formatDate
- sheet-reader.js
- escapeHTML
- i18n.js
- package:flutter_test/flutter_test.dart
- website_parity_test.dart
- admin/history/page.js
- device-session.js
- layout.js
- member_races_test.dart
- biometric_switch.dart
- package.json
- analysis_options.yaml
- read_tag.dart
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
- bird_age_test.dart
- get-data.sh
- uploads/README.md
- contact-config.js
- update-check.js
- race_checks.dart
- race_live_test.dart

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
- `Task 8: Website results side by side` --references--> `member_results_all()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-member-claims-and-multi-club-races.md → api/lib/member_clubs.php
- `Task 4: Website lines` --references--> `showScanResult()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-sticker-several-clubs.md → assets/js/sticker-scan-box.js

## Import Cycles
- None detected.

## Communities (142 total, 27 thin omitted)

### Community 0 - "api.dart"
Cohesion: 0.01
Nodes (151): addEntry, addRemark, adminRecordClock, allBirds, allClubs, Api, Backend, bondedBirds (+143 more)

### Community 1 - "q"
Cohesion: 0.10
Nodes (67): billing_count_entry(), {closure#6}(), {closure#9}(), check_sticker_of_entry(), {closure#4}(), member_check_sticker_save(), current_member_id(), db() (+59 more)

### Community 2 - "q"
Cohesion: 0.08
Nodes (50): ApiError, app_secret_ok(), can_manage_club_data(), current_club_id(), db_connection_busy(), deny(), is_app_admin(), is_superadmin() (+42 more)

### Community 3 - "admin/results/page.js"
Cohesion: 0.08
Nodes (55): cardStatus(), CHECK_STICKER_TAG, CLOCK, entryExtras(), OFFLINE_TAG, PIN, resultCardHtml(), resultCardsHtml() (+47 more)

### Community 4 - "escapeHTML"
Cohesion: 0.11
Nodes (38): mountAccountEmail(), APK_URL, mountAppDownload(), clubLogoUrl(), LOGO_BUCKET, removeOldLogos(), saveClubLogo(), showClubLogo() (+30 more)

### Community 5 - "entries/page.js"
Cohesion: 0.10
Nodes (58): formatNfcUid(), isIos(), listenForDeviceScans(), listenForReaderKeys(), NFC_HELP, nfcClockingLink(), nfcSetupGuideHtml(), normalizeNfcUid() (+50 more)

### Community 6 - "credits.php"
Cohesion: 0.07
Nodes (47): bill_day(), bill_out(), billing_club(), billing_date(), billing_log(), billing_mark_deleted(), billing_superadmin(), {closure#1}() (+39 more)

### Community 7 - "numpy"
Cohesion: 0.07
Nodes (29): pack(), make(), load_mnist(), photo_28(), photo_box(), to28(), _weights(), area_resize() (+21 more)

### Community 8 - "String?"
Cohesion: 0.08
Nodes (21): build, club, createState, _error, initState, _load, _open, _points (+13 more)

### Community 9 - "screens/clock.dart"
Cohesion: 0.04
Nodes (51): build, _checkEntry, _checkNote, _checkOffer, _checkOpen, club, _code, _codeRead (+43 more)

### Community 10 - "more.dart"
Cohesion: 0.08
Nodes (11): build, club, ClubMoreScreen, _ClubMoreScreenState, _countRequests, createState, initState, onSignedOut (+3 more)

### Community 11 - "entries.dart"
Cohesion: 0.04
Nodes (53): _add, AddEntrySheet, _AddEntrySheetState, _alsoJoin, _autoTick, _autoTicked, _bonding, build (+45 more)

### Community 12 - "stickers/shared.js"
Cohesion: 0.10
Nodes (44): bindPageTabs(), pageTabsHtml(), render(), savedSize(), show(), splitWholeWidth(), UNIT_INPUTS, isSecretCode() (+36 more)

### Community 13 - "join_club.dart"
Cohesion: 0.06
Nodes (34): build, club, createState, _error, initState, _load, _loading, _raceId (+26 more)

### Community 14 - "rpc.php"
Cohesion: 0.06
Nodes (42): check_new_password(), create_auth_user(), normalize_username(), require_app_admin(), require_superadmin(), set_password(), transaction(), uuid4() (+34 more)

### Community 15 - "overall.php"
Cohesion: 0.07
Nodes (29): rows(), {closure#1}(), {closure#10}(), {closure#11}(), {closure#14}(), {closure#16}(), {closure#18}(), {closure#2}() (+21 more)

### Community 16 - "main.dart"
Cohesion: 0.07
Nodes (21): _auth, _bio, biometric, build, _closedReason, createState, dispose, _Gate (+13 more)

### Community 17 - "member_clubs.php"
Cohesion: 0.06
Nodes (46): {closure#14}(), {closure#16}(), {closure#17}(), {closure#18}(), {closure#20}(), {closure#22}(), {closure#23}(), {closure#4}() (+38 more)

### Community 18 - "js/shared.js"
Cohesion: 0.08
Nodes (47): renderPage(), bestFix(), dmsParts(), dmsText(), LISTEN_MS, quality(), render(), TARGET_M (+39 more)

### Community 19 - "Query"
Cohesion: 0.06
Nodes (29): isOffline(), keepScan(), pendingScans(), read(), send(), sendKeptScans(), sentScans(), startOfflineSender() (+21 more)

### Community 20 - "formatDateSeconds"
Cohesion: 0.11
Nodes (45): CLOCK, flightClock(), FORECAST_SPEEDS, phClock(), speedForecast(), utcMs(), labelRacesWithClub(), myMemberIds() (+37 more)

### Community 21 - "package:material_ui/material_ui.dart"
Cohesion: 0.05
Nodes (32): Profile, build, club, ClubSettingsScreen, _ClubSettingsScreenState, createState, _error, initState (+24 more)

### Community 22 - "theme.dart"
Cohesion: 0.05
Nodes (40): AvColors, avilonxTheme, bad, badBg, blue, blueDeep, blueLight, blueLine (+32 more)

### Community 23 - "sticker_scan_box.dart"
Cohesion: 0.05
Nodes (36): _anyCode, build, _camera, capitals, code, controller, createState, detail (+28 more)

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
Cohesion: 0.09
Nodes (21): BillingScreen, _BillingScreenState, build, _buy, BuyCreditsSheet, _BuyCreditsSheetState, _cancel, club (+13 more)

### Community 28 - "String?"
Cohesion: 0.09
Nodes (18): build, choices, _fields, filterParams, onChanged, ResultFilters, value, build (+10 more)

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
Nodes (59): build, _busy, _categories, club, compute, createState, delete, duplicate (+51 more)

### Community 33 - "format_value"
Cohesion: 0.05
Nodes (47): billing_functions(), {closure#22}(), {closure#4}(), {closure#8}(), warning_out(), check_sticker_functions(), {closure#28}(), credit_functions() (+39 more)

### Community 34 - "app.js"
Cohesion: 0.13
Nodes (34): toolbarHtml(), adminNav(), appRoot, bindNavGroups(), BOTTOM_NAV, bottomIcon(), bottomNav(), forgetRoute() (+26 more)

### Community 35 - "push.php"
Cohesion: 0.08
Nodes (42): login(), config(), hash_password(), require_signed_in(), alert_server_error(), backup_dir(), client_ip(), {closure#10}() (+34 more)

### Community 36 - "File Structure"
Cohesion: 0.17
Nodes (22): member_races_all(), public_race_results(), alsoInText(), birdsHtml(), clockTime(), clubToggleText(), dayText(), esc() (+14 more)

### Community 37 - "login.dart"
Cohesion: 0.11
Nodes (17): _bio, biometric, _bioSignIn, _bioUser, build, _busy, _checkBiometric, createState (+9 more)

### Community 38 - "club_admin_logic.dart"
Cohesion: 0.06
Nodes (34): before, d, duplicateLines, event, h, hasZone, _historyActions, historyChanges (+26 more)

### Community 39 - "race_day.dart"
Cohesion: 0.10
Nodes (18): _arrival, build, club, createState, dispose, _error, initState, _load (+10 more)

### Community 40 - "common.dart"
Cohesion: 0.06
Nodes (32): alignment, asset, build, busy, cell, _Checker, child, club (+24 more)

### Community 41 - "join_requests.dart"
Cohesion: 0.06
Nodes (30): build, ChangeHistoryScreen, _ChangeHistoryScreenState, club, createState, _error, _filter, _filters (+22 more)

### Community 42 - "js/shared.js"
Cohesion: 0.07
Nodes (35): blip(), report(), audio(), coordinatesText(), DATE_FORMAT, DATE_SECONDS_FORMAT, dbError(), dms() (+27 more)

### Community 43 - "remarks.dart"
Cohesion: 0.06
Nodes (31): _add, build, _categories, club, _confirm, createState, _delete, dispose (+23 more)

### Community 44 - "loading-form.js"
Cohesion: 0.12
Nodes (28): boxX(), check6(), clamp(), FORM_CODE, FORM_DEFAULTS, FORM_LAYOUT, FORM_MARGIN, FORM_QR (+20 more)

### Community 45 - "settings.dart"
Cohesion: 0.09
Nodes (15): build, _changePassword, club, _clubs, createState, _current, dispose, _myClubs (+7 more)

### Community 46 - "steps"
Cohesion: 0.07
Nodes (29): runs-on, steps, AVILONX_KEYSTORE_PASSWORD, GH_TOKEN, KEYSTORE_BASE64, jobs, apk, name (+21 more)

### Community 47 - "fail"
Cohesion: 0.08
Nodes (56): fail(), to_utc(), race_entry_release_lock(), entry_share_accept_one(), after_write(), audit(), before_delete(), before_write() (+48 more)

### Community 48 - "my_coordinates.dart"
Cohesion: 0.11
Nodes (15): Fix, build, club, createState, dispose, _fix, MyCoordinatesScreen, _MyCoordinatesScreenState (+7 more)

### Community 49 - "check_sticker.dart"
Cohesion: 0.07
Nodes (27): _acceptAll, admin, _allow, build, _card, CheckStickerDecide, CheckStickerLoad, CheckStickerScreen (+19 more)

### Community 50 - "shared_entries_test.dart"
Cohesion: 0.15
Nodes (5): main, rows, main, main, tall

### Community 51 - "race_live.dart"
Cohesion: 0.09
Nodes (22): build, camera, createState, dispose, distance, hasDistance, _hms, initState (+14 more)

### Community 52 - "entry_shares.php"
Cohesion: 0.13
Nodes (20): {closure#10}(), {closure#11}(), {closure#12}(), {closure#13}(), {closure#14}(), {closure#15}(), {closure#2}(), {closure#5}() (+12 more)

### Community 53 - "members.dart"
Cohesion: 0.08
Nodes (25): build, club, createState, dispose, _error, _f, _field, initState (+17 more)

### Community 54 - "sheet-import.js"
Cohesion: 0.18
Nodes (23): shareCell(), clockWays(), distanceMeters(), tagExpired(), decodeExcelBarcodeImages(), parseFormQr(), remarksCheck(), mountEntrySheetImport() (+15 more)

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
Cohesion: 0.19
Nodes (12): SUPABASE_KEY, SUPABASE_URL, accessToken(), reportError(), seen, getLang(), TL, tl() (+4 more)

### Community 60 - "history.dart"
Cohesion: 0.12
Nodes (17): build, _card, clock, club, createState, HistoryScreen, _HistoryScreenState, _load (+9 more)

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

### Community 67 - "val"
Cohesion: 0.10
Nodes (29): check_sticker_birds(), check_sticker_club(), check_sticker_decide(), check_sticker_list(), check_sticker_offer(), {closure#10}(), {closure#2}(), {closure#5}() (+21 more)

### Community 68 - "notifications.dart"
Cohesion: 0.10
Nodes (12): backgroundCheck, checkNotifications, _init, initialize, _lastKey, nextAfter, _plugin, _ready (+4 more)

### Community 69 - "neo_nav.dart"
Cohesion: 0.12
Nodes (14): build, center, icon, item, items, label, NeoNavBar, NeoNavItem (+6 more)

### Community 70 - "system.js"
Cohesion: 0.14
Nodes (26): actionbar(), DAY_NAMES, DAYS, daySet(), faq(), forms(), glowOnHover(), GROUNDS (+18 more)

### Community 71 - "push.php"
Cohesion: 0.22
Nodes (18): send_json(), b64url(), {closure#1}(), {closure#3}(), {closure#5}(), der_to_raw_signature(), function_push(), new_p256_key() (+10 more)

### Community 72 - "combobox.js"
Cohesion: 0.26
Nodes (15): choose(), close(), enabledAt(), escapeText(), filter(), fold(), isSheet(), labelOf() (+7 more)

### Community 73 - "lib.js"
Cohesion: 0.12
Nodes (15): clamp(), ease, inCard(), phone(), reduced(), scrub(), still(), stillWhy() (+7 more)

### Community 74 - "../widgets/common.dart"
Cohesion: 0.12
Nodes (16): build, club, createState, _readers, ReadersScreen, _ReadersScreenState, _reload, _birds (+8 more)

### Community 75 - "update.dart"
Cohesion: 0.12
Nodes (14): apk, AppRelease, asset, assets, m, match, newerRelease, parse (+6 more)

### Community 76 - "login/page.js"
Cohesion: 0.29
Nodes (14): forgetActivity(), IDLE_MINUTES, idleFor(), markActive(), read(), watchIdle(), homeFor(), loginMessage() (+6 more)

### Community 77 - "share_results.dart"
Cohesion: 0.13
Nodes (11): build, _busy, _card, createState, rows, _share, ShareResultsPage, _ShareResultsPageState (+3 more)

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
Cohesion: 0.30
Nodes (14): entrySheetRowsFromWorksheet(), EXCEL_RELATIONSHIP_NAMESPACE, excelCellAddress(), excelDirectChild(), excelImageMimeType(), excelNamespacedAttribute(), excelRelationshipMap(), excelRelsPath() (+6 more)

### Community 83 - "club-lock.js"
Cohesion: 0.39
Nodes (7): lockScreen(), shown, showWarnings(), status(), watchClubAccount(), icon(), PATHS

### Community 84 - "android-app.js"
Cohesion: 0.25
Nodes (13): bindAppUpdateButton(), checkAndroidUpdate(), isNewer(), latestRelease(), parseRelease(), rememberAndroidApp(), showUpdate(), store (+5 more)

### Community 85 - "AvilonX loft RFID reader (ESP8266 or ESP32)"
Cohesion: 0.05
Nodes (37): How AvilonX PHP is built, Tests, Backups (PHP version), AvilonX PHP on online hosting, Error emails, Every-minute job and nightly backups, Forgot password emails, Security notes (+29 more)

### Community 86 - "member_races_logic.dart"
Cohesion: 0.13
Nodes (14): also, alsoInText, claimLine, clubs, clubToggleText, dayText, filterRaces, hasOtherClubs (+6 more)

### Community 87 - "../theme.dart"
Cohesion: 0.06
Nodes (30): build, club, ClubResultsScreen, _ClubResultsScreenState, createState, _error, initState, _load (+22 more)

### Community 88 - "club_and_login_test.dart"
Cohesion: 0.15
Nodes (7): answer, asked, authenticate, getAvailableBiometrics, has, isDeviceSupported, main

### Community 89 - "form-match.js"
Cohesion: 0.32
Nodes (12): digitsOf(), digitsScore(), knownPrefixes(), lettersDistance(), lettersOf(), matchFormRows(), memberLeading(), MISSED (+4 more)

### Community 91 - "MaterialPageRoute"
Cohesion: 0.50
Nodes (3): _open, _open, main

### Community 92 - "admin/readers/page.js"
Cohesion: 0.32
Nodes (14): readerHelperUrl(), pageUrl(), agoText(), formatSerial(), lastTagCell(), missingReaderSql(), onlineSummary(), readerSqlNotice (+6 more)

### Community 93 - "admin-toolbar.js"
Cohesion: 0.33
Nodes (9): applyPageSearch(), go(), ICONS, menu(), mountBell(), mountFind(), mountToolbar(), PRIMARY (+1 more)

### Community 94 - "motion.js"
Cohesion: 0.19
Nodes (19): boxOf(), counts(), enter(), enterSteps(), fontsIn(), hostOf(), init(), jump() (+11 more)

### Community 95 - "sheet-parse.js"
Cohesion: 0.33
Nodes (10): validateRows(), compactCode(), ENTRY_CATEGORIES, ENTRY_RACE_TYPES, pick(), sheetBird(), sheetCategory(), sheetMember() (+2 more)

### Community 96 - "formatDate"
Cohesion: 0.12
Nodes (44): bindCopyButtons(), bindDateFilter(), birdsTable(), credits(), dateFilterHtml(), dayAfter(), dayText(), lastMonth() (+36 more)

### Community 97 - "sheet-reader.js"
Cohesion: 0.21
Nodes (18): sheetRemarks(), stickerFromText(), barcodeGraphicPresent(), boxOutlineScore(), documentGridRules(), entrySheetRowsFromGrid(), entrySheetRowsFromOCR(), handwritingOCRBatch() (+10 more)

### Community 98 - "escapeHTML"
Cohesion: 0.11
Nodes (31): escapeHTML(), codeDiff(), PILL, render(), card(), decide(), draw(), load() (+23 more)

### Community 99 - "i18n.js"
Cohesion: 0.39
Nodes (8): ATTRS, bindLanguageSwitch(), getLang(), languageSwitchHtml(), setLang(), startTranslation(), TL, translateNode()

### Community 101 - "website_parity_test.dart"
Cohesion: 0.12
Nodes (5): main, member, main, member, tall

### Community 102 - "admin/history/page.js"
Cohesion: 0.36
Nodes (7): ACTIONS, changes(), FIELDS, label(), render(), show(), TABLES

### Community 103 - "device-session.js"
Cohesion: 0.57
Nodes (6): ago(), claimDevice(), deviceId(), deviceLabel(), releaseDevice(), watchDevice()

### Community 104 - "layout.js"
Cohesion: 0.30
Nodes (13): collage(), film(), init(), letters(), liveWord(), lockLines(), other(), phone() (+5 more)

### Community 106 - "biometric_switch.dart"
Cohesion: 0.13
Nodes (13): _askPassword, _available, _bio, biometric, BiometricSwitch, _BiometricSwitchState, build, _check (+5 more)

### Community 107 - "package.json"
Cohesion: 0.33
Nodes (6): mnist, dependencies, mnist@1.1.0, description, name, private

### Community 108 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 109 - "read_tag.dart"
Cohesion: 0.11
Nodes (18): AuthGate, _AuthGateState, ClockScreen, _ClockScreenState, OverallCategoryScreen, _OverallCategoryScreenState, OverallResultsScreen, _OverallResultsScreenState (+10 more)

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
Cohesion: 0.15
Nodes (8): build, clubName, ClubShell, _ClubShellState, createState, onSignedOut, profile, _tab

### Community 127 - "bird_age_test.dart"
Cohesion: 0.33
Nodes (3): main, members, open

### Community 139 - "update-check.js"
Cohesion: 0.60
Nodes (5): check(), reloadFresh(), showBanner(), startUpdateCheck(), versionOf()

### Community 140 - "race_checks.dart"
Cohesion: 0.20
Nodes (7): build, names, off, onChanged, RaceChecks, raceNames, shownRows

## Knowledge Gaps
- **1192 isolated node(s):** `_months`, `p`, `m`, `clubs`, `also` (+1187 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1724 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **27 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `ApiError` connect `q` to `Exception`, `fail`?**
  _High betweenness centrality (0.415) - this node is a cross-community bridge._
- **Are the 119 inferred relationships involving `fail()` (e.g. with `login()` and `billing_date()`) actually correct?**
  _`fail()` has 119 INFERRED edges - model-reasoned connections that need verification._
- **What connects `_months`, `p`, `m` to the rest of the system?**
  _1192 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `api.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.012738853503184714 - nodes in this community are weakly interconnected._
- **Why does `ApiException` connect `Exception` to `api.dart`?**
  _High betweenness centrality (0.414) - this node is a cross-community bridge._
- **Are the 108 inferred relationships involving `q()` (e.g. with `login()` and `billing_count_entry()`) actually correct?**
  _`q()` has 108 INFERRED edges - model-reasoned connections that need verification._
- **Should `q` be split into smaller, more focused modules?**
  _Cohesion score 0.09565217391304348 - nodes in this community are weakly interconnected._