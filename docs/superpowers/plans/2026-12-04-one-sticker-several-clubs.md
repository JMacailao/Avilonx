# One sticker in several clubs: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A member can enter the same bird, with the same sticker, in races of several of their clubs. One scan then clocks it in every one of those races at the same time. A club switches On by itself when the member is entered in one of its races.

**Architecture:** PHP/MySQL version (`docs/ARCHITECTURE-PHP.md`). The entry rule lives in the save rules for `race_entries` (`api/lib/hooks.php`, `before_write`). The scan is `member_sticker_clock` (`api/lib/credits.php`), reached as the RPC `submit_member_sticker_clock`. A club's On/Off state is `member_links.is_on` (`api/lib/member_clubs.php`). The website (`pages/member/clocking/page.js`) and the app (`flutter-app/lib/screens/clock.dart`) only add lines to the scan result.

**Tech Stack:** PHP 8.1+ / MariaDB, vanilla JS, Flutter 3.50.1, Node + Playwright tests (`tests/run.sh`).

**Spec:** the user's request in this session, with their answers:
1. A sticker is blocked only within the same race once it is used, which the `unique_race_barcode` key already does. Nothing new blocks entering it in another club's race.
2. The same sticker may be used in another club only by **the same person**.
3. On means the member races in that club. Entering them in a race of that club switches it On.
4. Each club's result uses its own release time, so one arrival gives a different speed per race. This is correct, so there is no change.

This plan replaces Task 5 ("One sticker scan clocks every club's race") of `2026-12-04-member-claims-and-multi-club-races.md`.

## Global Constraints

- **Same person:** two member records are the same person when one login links them both: `member_links.user_id`, or `app_profiles.member_id` for a login's first club.
  - A member record with no login is the same person only as itself (same `member_id`).
- **Sticker comparison:** stickers are compared after `normalize_sticker_code()`.
  - Only entries saved since the sticker's current registration count (`race_entries.created_at >= barcode_stickers.created_at`), so numbers reused from an archived season don't clash.
- **Refusal message (exact copy):** `"Sticker <code> is already entered for another member's bird in another club. One sticker is for one person's bird."`
  - Code `23514`.
  - The message never names the other member or club; an admin of one club must not learn about another club's members.
- **Unchanged:** the scan's answer keeps its current keys (`status`, `race_id`, `race`, `pigeon_ring`, `message`, `receipt_id`, `received_at_utc`, `barcode`, `club_name`, receipt details).
  - It gains `also_clocked: [{race, club_name, receipt_id}]` and `not_clocked: [{race, club_name, reason}]`.
- **One time for every race:** all clocks made by one scan get the same `received_at_utc` (one `now_utc()` value).
- **Off clubs are not clocked:** a club that is Off is skipped by the scan and listed in `not_clocked`. Its reason (exact copy) is `"switched Off: turn it On in Settings → My clubs"`.
- **At least one club stays On:** `member_set_club_on` keeps refusing to turn the last club Off. Auto-On only ever turns clubs On.
- **Tests:** `bash tests/run.sh` passes. `flutter analyze` is clean and `flutter test` passes (locally or in the `android` workflow).

## Review Focus

1. **Two different people, same sticker number, different clubs.** For example, a typo, or a sticker from an old season.
   - Expected: the second entry is refused with the exact message.
   - Old-season entries from before the sticker's current registration don't count.
   - Test in Task 1.
2. **The same person, but their member record in the other club has no login.** The clubs were never linked by "This is me" or a merge.
   - Expected: refused, because the system cannot know it is the same person.
   - The admin's fix is to merge the request, or have the member join through My clubs.
   - Test in Task 1.
3. **One race is clocked, the other is not released yet.** Club 2's release time is still empty, or in the future.
   - Expected: the scan clocks club 1 and puts club 2 in `not_clocked` ("not released yet").
   - A second scan after club 2's release clocks club 2: answer `accepted`, with club 1 not clocked again.
   - Test in Task 2.
4. **The scan as it works today, with one club.** Expected: the same answer and message as today, `also_clocked` and `not_clocked` empty, and `tries_left` counting as today. Test in Task 2.
5. **An entry moved to another race, or an admin editing the member of an entry.** Expected: the same-person rule and auto-On also run on `update` when `barcode`, `race_id` or `member_id` changes. Test in Tasks 1 and 3.

---

## File Structure

| File | Change | Task |
|---|---|---|
| `api/lib/member_clubs.php` | `same_person_member_ids(int $memberId): array` | 1 |
| `api/lib/hooks.php` | same-person sticker rule in `before_write('race_entries')`; auto-On in `after_write` | 1, 3 |
| `api/lib/credits.php` | `member_sticker_clock` clocks every matching open entry | 2 |
| `pages/member/clocking/page.js` | "Also clocked in" / "Not clocked in" lines | 4 |
| `pages/member/settings/my-clubs.js` | one line explaining auto-On | 4 |
| `flutter-app/lib/screens/clock.dart`, `flutter-app/lib/club_logic.dart` | the same lines in the app | 5 |
| `tests/api.cjs`, `tests/smoke.cjs`, `flutter-app/test/member_clock_test.dart` (new) | tests | all |

---

### Task 0: Baseline

- [ ] **Step 1:** Merge the latest `main` into `claude/peaceful-sagan-03pn92`: `git fetch origin main && git merge --no-edit origin/main`.
- [ ] **Step 2:** Start MariaDB (`mysqld_safe --user=mysql &`), then run `DB_USER=root bash tests/run.sh`. Expected: `All API checks passed.` and `All pages open.`
- [ ] **Step 3:** Run `git diff origin/main -- api/lib/hooks.php api/lib/credits.php api/lib/member_clubs.php` and confirm it shows no edits of yours yet. This is the "compare with the live function" check.

### Task 1: The same sticker in another club only for the same person

**Files:**
- Modify: `api/lib/member_clubs.php` (new helper)
- Modify: `api/lib/hooks.php`, in the sticker block of `before_write` for `race_entries`, after the `$clash` check
- Test: `tests/api.cjs`, a new block "One sticker in several clubs", placed after the multi-club block where Ana (club 1) has joined club 2 and been approved

**Interfaces:**
- Produces `same_person_member_ids(int $memberId): array<int>`. It returns `$memberId` plus every member id linked, through `member_links` or `app_profiles.member_id`, to any login that is linked to `$memberId`.
- Rule (runs when `barcode`, `race_id` or `member_id` changes and `barcode` is not null): refuse when another entry exists that:
  - has the same `barcode`,
  - is in a race of a **different club**,
  - has `created_at >= <sticker's created_at>`,
  - has a `member_id` NOT IN `same_person_member_ids($new['member_id'])`.

- [ ] **Step 1: Write the failing checks.** Register sticker `00000901`.
  - Club 1 enters Ana's bird (member 1) with it in "Sunday Race". Club 2 enters Ana's club-2 record with it in "Lipa Derby" → no error.
  - Club 2 enters it for a different member of club 2 in another club-2 race → error with `code === '23514'` and the exact message (Review Focus 1). The message does not contain Ana's name or club 1's name.
  - Club 2 adds a member "Ana Cruz" with no login and enters `00000901` for her → refused (Review Focus 2).
  - Club 2 updates an existing entry of another member to `barcode: '00000901'` → refused (Review Focus 5).
- [ ] **Step 2:** Run `DB_USER=root bash tests/run.sh`. Expected: FAIL on the checks that should be refused.
- [ ] **Step 3:** Implement the helper and the rule.
- [ ] **Step 4:** Run the tests. Expected: `All API checks passed.`
- [ ] **Step 5:** Commit: `Race entries: one sticker in several clubs only for the same person`.

### Task 2: One scan clocks every club's race

**Files:**
- Modify: `api/lib/credits.php`, `member_sticker_clock` (lines 185–247 today)
- Test: `tests/api.cjs`, in the same block

**Interfaces:**
- Consumes: `new_clock($entry, $now, 'barcode')` (`api/lib/rpc_clocking.php:225`), `clock_receipt_details()`, `current_member_ids()`, `current_member_all_ids()`.
- Produces: the same RPC and answer, plus `also_clocked` and `not_clocked`. The algorithm the signature does not fix:

```
matches = every entry of current_member_all_ids() whose sticker matches the code (today's WHERE), FOR UPDATE,
          ordered as today (open first, On first, newest release first)
if no match: today's wrong-code / reference-barcode / attempt-counter path, unchanged
now = now_utc()
for each match not yet clocked:
    Off club                         -> not_clocked += {race, club_name, reason: "switched Off: turn it On in Settings → My clubs"}
    race not open                    -> not_clocked += {…, reason: "not open for clocking"}   (only for races of the same PH day as the first open match, so old closed races don't fill the list)
    release null or now <= release   -> not_clocked += {…, reason: "not released yet"}
    else                             -> new_clock(entry, now); clocked += entry
if clocked: answer 'accepted' for clocked[0] (today's message and receipt), also_clocked = the rest
else:       answer exactly as today for the first match (off / duplicate / not open / not released), with not_clocked minus that first entry
```

- [ ] **Step 1: Write the failing checks** (data from Task 1, both races open and released):
  - The first scan of `00000901`'s scratch code gives `status === 'accepted'`, `also_clocked.length === 1`, and `also_clocked[0].club_name` = club 2. Both entries have one `clock_events` row with equal `received_at_utc`.
  - The second scan gives `status === 'duplicate'`.
  - New pair: club 2's race has `release_at_utc` null. The scan gives `accepted` for club 1 and `not_clocked` = `[{race: <club 2 race>, club_name: <club 2>, reason: 'not released yet'}]`. After setting club 2's release in the past, a second scan gives `accepted` for club 2 with `also_clocked` empty (Review Focus 3).
  - Club 2 switched Off: the scan gives `not_clocked[0].reason === 'switched Off: turn it On in Settings → My clubs'`.
  - The existing single-club sticker checks in `tests/api.cjs` pass unchanged (Review Focus 4).
- [ ] **Step 2:** Run the tests and see them FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the tests and see them PASS.
- [ ] **Step 5:** Commit: `Sticker clocking: one scan clocks the bird in every club's race`.

### Task 3: Entering a member in a race switches that club On

**Files:**
- Modify: `api/lib/hooks.php`, `after_write`, for `race_entries` on `insert`, and on `update` when `member_id` or `race_id` changed
- Test: `tests/api.cjs`

**Interfaces:**
- Produces: the server runs `UPDATE member_links SET is_on = 1 WHERE member_id = ? AND is_on = 0` for the entry's `member_id`.
  - When a row changed, it also queues one push to that login with `push_queue($user, 'Club switched On', "You are entered in <race> (<club>), so <club> is On again.", 'pages/member/settings/index.html', "club-on-<club_id>")`.

- [ ] **Step 1: Write the failing checks.**
  - Ana switches club 2 Off (`member_set_club_on`). Club 2 enters her bird in a race. Then `member_my_clubs.clubs.find(c => c.club_id === 2).is_on === true`, and `my_notifications` contains the title `Club switched On`.
  - Moving an entry of club 2 to another race also leaves the club On (Review Focus 5).
- [ ] **Step 2:** Run the tests and see them FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the tests and see them PASS.
- [ ] **Step 5:** Commit: `My clubs: a club switches On when the member is entered in its race`.

### Task 4: Website lines

**Files:**
- Modify: `pages/member/clocking/page.js`, `showScanResult` for the sticker scan (around line 62)
- Modify: `pages/member/settings/my-clubs.js`, the intro `<p class="small">` of My clubs
- Test: `tests/smoke.cjs`

**Interfaces:**
- Consumes: `also_clocked` and `not_clocked` (Task 2).
- Produces:
  - One line per item: `Also clocked in <race> (<club_name>)` and `Not clocked in <race> (<club_name>): <reason>`, in a `<ul data-scan-more>`.
  - The text `A club switches On by itself when you are entered in one of its races.` is added to the My clubs intro.

- [ ] **Step 1: Write the failing smoke check.** On `member/settings`, the My clubs panel text contains `switches On by itself`. The scan-result lines need a live scan, so `tests/api.cjs` covers them. Here, assert that `showScanResult` renders `data-scan-more` when it gets a fixture answer through the page's exported renderer.
- [ ] **Step 2:** Run the tests and see them FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the tests and see them PASS.
- [ ] **Step 5:** Commit: `Website: also clocked / not clocked lines; auto-On note`.

### Task 5: App lines

**Files:**
- Modify: `flutter-app/lib/club_logic.dart`, adding `List<String> scanMoreLines(Map<String, dynamic> answer)`
- Modify: `flutter-app/lib/screens/clock.dart`, the result card (around line 166): one `Text` per line, under `Key('scan-more')`
- Create: `flutter-app/test/member_clock_test.dart`

- [ ] **Step 1: Write the failing test.**
  - `scanMoreLines({'also_clocked': [{'race': 'Lipa Derby', 'club_name': 'Lipa Flyers'}], 'not_clocked': [{'race': 'Cup', 'club_name': 'JMB Club', 'reason': 'not released yet'}]})` equals `['Also clocked in Lipa Derby (Lipa Flyers)', 'Not clocked in Cup (JMB Club): not released yet']`.
  - With neither key, it returns `[]`.
- [ ] **Step 2:** Run `flutter test test/member_clock_test.dart`, or push and read the `android` workflow. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter analyze` reports `No issues found!` and `flutter test` reports `All tests passed!`
- [ ] **Step 5:** Commit: `App: also clocked / not clocked lines`. Raise `versionCode` and `versionName` in `android-app.json`.

### Task 6: Delivery

- [ ] **Step 1:** Run `DB_USER=root bash tests/run.sh`. Expected: both pass lines.
- [ ] **Step 2:** In `2026-12-04-member-claims-and-multi-club-races.md`, mark Task 5 as done by this plan.
- [ ] **Step 3:** Push the branch, wait for the `android` workflow to pass, and ask the user before opening a pull request.
