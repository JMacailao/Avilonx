# Graph Report - Avilonx  (2026-12-15)

## Corpus Check
- 260 files · ~277,242 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 35 file(s) not represented in the graph (top: (none) 12, .xml 8, .ttf 7)

## Summary
- 3434 nodes · 7715 edges · 143 communities (112 shown, 31 thin omitted)
- Extraction: 85% EXTRACTED · 15% INFERRED · 0% AMBIGUOUS · INFERRED: 1142 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `502c936a`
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
- my_coordinates.dart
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
- showup.dart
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
- import.js
- member_overall.dart
- dashboard.dart
- coordinates.dart
- digit-reader.js
- run.mjs
- menu_grid.dart
- val
- notifications.dart
- transaction
- system.js
- push.php
- combobox.js
- lib.js
- String?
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
- check-sticker/page.js
- i18n.js
- package:flutter_test/flutter_test.dart
- website_parity_test.dart
- admin/history/page.js
- device-session.js
- layout.js
- member_races_test.dart
- overall.dart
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
- AddEntrySheet
- EntriesScreen
- bird_age_test.dart
- get-data.sh
- uploads/README.md
- contact-config.js
- update-check.js
- ClockScreen
- ScanSheetState
- OverallCategoryScreen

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
10. `supabase` - 59 edges

## Surprising Connections (you probably didn't know these)
- `Review Focus` --references--> `push_queue()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-reply-results-per-club.md → api/lib/push.php
- `Every-minute job and nightly backups` --references--> `backup_dir()`  [INFERRED]
  docs/HOSTING.md → api/lib/ops.php
- `Task 1: The same sticker in another club only for the same person` --references--> `before_write()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-sticker-several-clubs.md → api/lib/hooks.php
- `Task 4: Website lines` --references--> `showScanResult()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-sticker-several-clubs.md → assets/js/sticker-scan-box.js
- `Task 5: App lines` --references--> `versionName()`  [INFERRED]
  docs/superpowers/plans/2026-12-04-one-sticker-several-clubs.md → assets/js/android-app.js

## Import Cycles
- None detected.

## Communities (143 total, 31 thin omitted)

### Community 0 - "api.dart"
Cohesion: 0.01
Nodes (151): addEntry, addRemark, adminRecordClock, allBirds, allClubs, Api, Backend, bondedBirds (+143 more)

### Community 1 - "row"
Cohesion: 0.10
Nodes (45): check_sticker_of_entry(), {closure#4}(), now_utc(), row(), uid(), {closure#25}(), member_sticker_clock(), after_write() (+37 more)

### Community 2 - "q"
Cohesion: 0.09
Nodes (50): app_secret_ok(), can_manage_club_data(), current_club_id(), current_member_id(), deny(), is_app_admin(), is_superadmin(), profile() (+42 more)

### Community 3 - "admin/results/page.js"
Cohesion: 0.08
Nodes (56): cardStatus(), CHECK_STICKER_TAG, CLOCK, entryExtras(), OFFLINE_TAG, PIN, resultCardHtml(), resultCardsHtml() (+48 more)

### Community 4 - "escapeHTML"
Cohesion: 0.13
Nodes (38): mountAccountEmail(), authError(), escapeHTML(), message(), sendEmailConfirm(), stateTag(), tableRows(), titleCase() (+30 more)

### Community 5 - "entries/page.js"
Cohesion: 0.09
Nodes (62): clockVideos(), formatNfcUid(), isIos(), listenForDeviceScans(), listenForReaderKeys(), NFC_HELP, nfcClockingLink(), nfcSetupGuideHtml() (+54 more)

### Community 6 - "credits.php"
Cohesion: 0.07
Nodes (58): bill_day(), bill_out(), billing_club(), billing_count_entry(), billing_date(), billing_log(), billing_mark_deleted(), billing_superadmin() (+50 more)

### Community 7 - "numpy"
Cohesion: 0.07
Nodes (29): pack(), make(), load_mnist(), photo_28(), photo_box(), to28(), _weights(), area_resize() (+21 more)

### Community 8 - "push.js"
Cohesion: 0.17
Nodes (19): APK_URL, mountAppDownload(), clubLogoUrl(), LOGO_BUCKET, removeOldLogos(), saveClubLogo(), showClubLogo(), shrinkLogo() (+11 more)

### Community 9 - "screens/clock.dart"
Cohesion: 0.04
Nodes (48): build, _checkEntry, _checkNote, _checkOffer, _checkOpen, club, _code, _codeRead (+40 more)

### Community 10 - "more.dart"
Cohesion: 0.08
Nodes (11): build, club, ClubMoreScreen, _ClubMoreScreenState, _countRequests, createState, initState, onSignedOut (+3 more)

### Community 11 - "entries.dart"
Cohesion: 0.04
Nodes (49): _add, _alsoJoin, _autoTick, _autoTicked, _bonding, build, _category, club (+41 more)

### Community 12 - "stickers/shared.js"
Cohesion: 0.10
Nodes (44): bindPageTabs(), pageTabsHtml(), render(), savedSize(), show(), splitWholeWidth(), UNIT_INPUTS, isSecretCode() (+36 more)

### Community 13 - "join_club.dart"
Cohesion: 0.09
Nodes (20): build, _cancel, _claim, ClaimChoices, club, createState, dispose, JoinClubScreen (+12 more)

### Community 14 - "rpc.php"
Cohesion: 0.06
Nodes (33): ApiError, check_new_password(), create_auth_user(), db_connection_busy(), hash_password(), normalize_username(), require_app_admin(), set_password() (+25 more)

### Community 15 - "overall.php"
Cohesion: 0.07
Nodes (37): {closure#1}(), {closure#10}(), {closure#11}(), {closure#14}(), {closure#16}(), {closure#18}(), {closure#2}(), {closure#21}() (+29 more)

### Community 16 - "main.dart"
Cohesion: 0.07
Nodes (21): _auth, _bio, biometric, build, _closedReason, createState, dispose, _Gate (+13 more)

### Community 17 - "member_clubs.php"
Cohesion: 0.08
Nodes (42): rows(), {closure#12}(), {closure#14}(), {closure#16}(), {closure#17}(), {closure#18}(), {closure#20}(), {closure#22}() (+34 more)

### Community 18 - "js/shared.js"
Cohesion: 0.09
Nodes (37): renderPage(), bestFix(), dmsParts(), dmsText(), LISTEN_MS, quality(), render(), TARGET_M (+29 more)

### Community 19 - "Query"
Cohesion: 0.06
Nodes (29): isOffline(), keepScan(), pendingScans(), read(), send(), sendKeptScans(), sentScans(), startOfflineSender() (+21 more)

### Community 20 - "formatDateSeconds"
Cohesion: 0.09
Nodes (50): CLOCK, flightClock(), FORECAST_SPEEDS, phClock(), speedForecast(), utcMs(), labelRacesWithClub(), myMemberIds() (+42 more)

### Community 21 - "package:material_ui/material_ui.dart"
Cohesion: 0.04
Nodes (40): Profile, build, club, ClubSettingsScreen, _ClubSettingsScreenState, createState, _error, initState (+32 more)

### Community 22 - "theme.dart"
Cohesion: 0.05
Nodes (40): AvColors, avilonxTheme, bad, badBg, blue, blueDeep, blueLight, blueLine (+32 more)

### Community 23 - "sticker_scan_box.dart"
Cohesion: 0.05
Nodes (34): _anyCode, build, _camera, capitals, code, controller, createState, detail (+26 more)

### Community 24 - "results.dart"
Cohesion: 0.05
Nodes (37): build, club, ClubResultsScreen, _ClubResultsScreenState, createState, _error, initState, _load (+29 more)

### Community 25 - "birds.dart"
Cohesion: 0.05
Nodes (37): _age, _agePicked, b, bird, BirdFormPage, _BirdFormPageState, _birds, BirdsScreen (+29 more)

### Community 26 - "dependencies"
Cohesion: 0.05
Nodes (39): dependencies, cupertino_icons, flutter, flutter_local_notifications, flutter_secure_storage, geolocator, http, image_picker (+31 more)

### Community 27 - "State"
Cohesion: 0.08
Nodes (25): AuthGate, _AuthGateState, BillingScreen, _BillingScreenState, build, _buy, BuyCreditsSheet, _BuyCreditsSheetState (+17 more)

### Community 28 - "String?"
Cohesion: 0.05
Nodes (30): build, _confirmed, createState, dispose, _email, EmailCard, _EmailCardState, initState (+22 more)

### Community 29 - "member/history/page.js"
Cohesion: 0.12
Nodes (28): addClockVideo(), checkVideo(), chooseVideo(), EXT, MAX_VIDEO_BYTES, MAX_VIDEO_SECONDS, playClockVideo(), uploadClockVideo() (+20 more)

### Community 30 - "my_coordinates.dart"
Cohesion: 0.04
Nodes (38): build, club, createState, _error, initState, _load, _open, _points (+30 more)

### Community 31 - "races.dart"
Cohesion: 0.06
Nodes (35): build, club, _confirm, createState, _delete, dispose, _endTime, _error (+27 more)

### Community 32 - "overall_editor.dart"
Cohesion: 0.05
Nodes (34): _autoNote, build, _busy, _cat, category, club, _count, createState (+26 more)

### Community 33 - "format_value"
Cohesion: 0.08
Nodes (25): {closure#22}(), {closure#4}(), {closure#8}(), warning_out(), {closure#2}(), {closure#28}(), {closure#11}(), {closure#2}() (+17 more)

### Community 34 - "app.js"
Cohesion: 0.12
Nodes (37): toolbarHtml(), adminNav(), appRoot, bindNavGroups(), BOTTOM_NAV, bottomIcon(), bottomNav(), forgetRoute() (+29 more)

### Community 35 - "push.php"
Cohesion: 0.10
Nodes (32): login(), config(), require_signed_in(), start_session(), alert_server_error(), backup_dir(), client_ip(), {closure#10}() (+24 more)

### Community 36 - "File Structure"
Cohesion: 0.08
Nodes (40): {closure#15}(), current_member_all_ids(), member_all_ids_sql(), member_club_functions(), member_races_all(), member_results_all(), {closure#33}(), public_race_results() (+32 more)

### Community 37 - "login.dart"
Cohesion: 0.06
Nodes (30): _bio, biometric, _bioSignIn, _bioUser, build, _busy, _checkBiometric, createState (+22 more)

### Community 38 - "club_admin_logic.dart"
Cohesion: 0.06
Nodes (34): before, d, duplicateLines, event, h, hasZone, _historyActions, historyChanges (+26 more)

### Community 39 - "race_day.dart"
Cohesion: 0.10
Nodes (18): _arrival, build, club, createState, dispose, _error, initState, _load (+10 more)

### Community 40 - "common.dart"
Cohesion: 0.03
Nodes (58): AvilonxApp, ClubClosedScreen, SuperAdminScreen, AlsoJoinPicker, OverallLapBanner, AgeTag, alignment, asset (+50 more)

### Community 41 - "join_requests.dart"
Cohesion: 0.06
Nodes (30): build, ChangeHistoryScreen, _ChangeHistoryScreenState, club, createState, _error, _filter, _filters (+22 more)

### Community 42 - "js/shared.js"
Cohesion: 0.08
Nodes (33): audio(), coordinatesText(), DATE_FORMAT, DATE_SECONDS_FORMAT, dbError(), dms(), MISSING_SQL, phDateTimeLocalToUtc() (+25 more)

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
Cohesion: 0.10
Nodes (44): fail(), to_utc(), race_entry_release_lock(), entry_share_accept_one(), before_delete(), before_write(), email_ok(), email_rules() (+36 more)

### Community 48 - "showup.dart"
Cohesion: 0.15
Nodes (12): build, club, createState, _error, initState, _load, _loading, _raceId (+4 more)

### Community 49 - "check_sticker.dart"
Cohesion: 0.07
Nodes (27): _acceptAll, admin, _allow, build, _card, CheckStickerDecide, CheckStickerLoad, CheckStickerScreen (+19 more)

### Community 50 - "shared_entries_test.dart"
Cohesion: 0.15
Nodes (5): main, rows, main, main, tall

### Community 51 - "race_live.dart"
Cohesion: 0.10
Nodes (21): build, createState, dispose, distance, hasDistance, _hms, initState, mpm (+13 more)

### Community 52 - "entry_shares.php"
Cohesion: 0.14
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

### Community 60 - "import.js"
Cohesion: 0.39
Nodes (6): mountBirdImport(), HEADERS, NO_PHOTO, normalizeImportHeader(), parseBirdRows(), TEMPLATE

### Community 61 - "member_overall.dart"
Cohesion: 0.10
Nodes (19): build, _busy, _categories, club, compute, createState, _error, _id (+11 more)

### Community 62 - "dashboard.dart"
Cohesion: 0.10
Nodes (18): all, _body, build, clocks, club, _count, createState, _DashboardData (+10 more)

### Community 63 - "coordinates.dart"
Cohesion: 0.10
Nodes (19): accuracy, best, bestFix, d, degrees, dmsParts, dmsText, dmsToDecimal (+11 more)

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
Cohesion: 0.08
Nodes (40): billing_functions(), check_sticker_birds(), check_sticker_club(), check_sticker_decide(), check_sticker_functions(), check_sticker_list(), check_sticker_offer(), {closure#10}() (+32 more)

### Community 68 - "notifications.dart"
Cohesion: 0.10
Nodes (12): backgroundCheck, checkNotifications, _init, initialize, _lastKey, nextAfter, _plugin, _ready (+4 more)

### Community 69 - "transaction"
Cohesion: 0.11
Nodes (31): {closure#5}(), require_superadmin(), transaction(), {closure#3}(), {closure#5}(), {closure#7}(), {closure#11}(), {closure#2}() (+23 more)

### Community 70 - "system.js"
Cohesion: 0.14
Nodes (26): actionbar(), DAY_NAMES, DAYS, daySet(), faq(), forms(), glowOnHover(), GROUNDS (+18 more)

### Community 71 - "push.php"
Cohesion: 0.24
Nodes (17): send_json(), b64url(), {closure#1}(), {closure#5}(), der_to_raw_signature(), function_push(), new_p256_key(), openssl_args() (+9 more)

### Community 72 - "combobox.js"
Cohesion: 0.26
Nodes (15): choose(), close(), enabledAt(), escapeText(), filter(), fold(), isSheet(), labelOf() (+7 more)

### Community 73 - "lib.js"
Cohesion: 0.12
Nodes (15): clamp(), ease, inCard(), phone(), reduced(), scrub(), still(), stillWhy() (+7 more)

### Community 74 - "String?"
Cohesion: 0.06
Nodes (33): build, club, createState, _readers, ReadersScreen, _ReadersScreenState, _reload, build (+25 more)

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
Cohesion: 0.14
Nodes (9): _base, clean, defaultBase, isSet, _key, load, save, Server (+1 more)

### Community 82 - "excel-import.js"
Cohesion: 0.30
Nodes (14): entrySheetRowsFromWorksheet(), EXCEL_RELATIONSHIP_NAMESPACE, excelCellAddress(), excelDirectChild(), excelImageMimeType(), excelNamespacedAttribute(), excelRelationshipMap(), excelRelsPath() (+6 more)

### Community 83 - "club-lock.js"
Cohesion: 0.39
Nodes (7): lockScreen(), shown, showWarnings(), status(), watchClubAccount(), icon(), PATHS

### Community 84 - "android-app.js"
Cohesion: 0.27
Nodes (12): bindAppUpdateButton(), checkAndroidUpdate(), isNewer(), latestRelease(), parseRelease(), rememberAndroidApp(), showUpdate(), store (+4 more)

### Community 85 - "AvilonX loft RFID reader (ESP8266 or ESP32)"
Cohesion: 0.05
Nodes (37): How AvilonX PHP is built, Tests, Backups (PHP version), AvilonX PHP on online hosting, Error emails, Every-minute job and nightly backups, Forgot password emails, Security notes (+29 more)

### Community 86 - "member_races_logic.dart"
Cohesion: 0.15
Nodes (12): also, alsoInText, claimLine, clubs, dayText, filterRaces, m, _months (+4 more)

### Community 87 - "../theme.dart"
Cohesion: 0.09
Nodes (20): at, build, createState, false, initState, minutes, phDateTime, readerAgo (+12 more)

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
Cohesion: 0.42
Nodes (12): readerHelperUrl(), pageUrl(), agoText(), formatSerial(), lastTagCell(), missingReaderSql(), onlineSummary(), readerSqlNotice (+4 more)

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

### Community 98 - "check-sticker/page.js"
Cohesion: 0.33
Nodes (8): codeDiff(), PILL, render(), card(), decide(), draw(), load(), TABS

### Community 99 - "i18n.js"
Cohesion: 0.39
Nodes (8): ATTRS, bindLanguageSwitch(), getLang(), languageSwitchHtml(), setLang(), startTranslation(), TL, translateNode()

### Community 101 - "website_parity_test.dart"
Cohesion: 0.13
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

### Community 106 - "overall.dart"
Cohesion: 0.07
Nodes (27): build, _busy, _categories, club, compute, createState, delete, duplicate (+19 more)

### Community 107 - "package.json"
Cohesion: 0.33
Nodes (6): mnist, dependencies, mnist@1.1.0, description, name, private

### Community 108 - "analysis_options.yaml"
Cohesion: 0.33
Nodes (5): analyzer, exclude, include, linter, rules

### Community 109 - "read_tag.dart"
Cohesion: 0.17
Nodes (10): build, createState, dispose, initState, readOneTag, _ReadTagDialog, _ReadTagDialogState, _session (+2 more)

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

### Community 127 - "bird_age_test.dart"
Cohesion: 0.33
Nodes (3): main, members, open

### Community 139 - "update-check.js"
Cohesion: 0.60
Nodes (5): check(), reloadFresh(), showBanner(), startUpdateCheck(), versionOf()

## Knowledge Gaps
- **1181 isolated node(s):** `_lastKey`, `_plugin`, `_ready`, `_timer`, `nextAfter` (+1176 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 1715 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **31 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `ApiError` connect `rpc.php` to `q`, `Exception`, `fail`?**
  _High betweenness centrality (0.413) - this node is a cross-community bridge._
- **Are the 119 inferred relationships involving `fail()` (e.g. with `login()` and `billing_date()`) actually correct?**
  _`fail()` has 119 INFERRED edges - model-reasoned connections that need verification._
- **What connects `_lastKey`, `_plugin`, `_ready` to the rest of the system?**
  _1181 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `api.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.012738853503184714 - nodes in this community are weakly interconnected._
- **Why does `ApiException` connect `Exception` to `api.dart`?**
  _High betweenness centrality (0.413) - this node is a cross-community bridge._
- **Are the 108 inferred relationships involving `q()` (e.g. with `login()` and `billing_count_entry()`) actually correct?**
  _`q()` has 108 INFERRED edges - model-reasoned connections that need verification._
- **Should `row` be split into smaller, more focused modules?**
  _Cohesion score 0.09863945578231292 - nodes in this community are weakly interconnected._