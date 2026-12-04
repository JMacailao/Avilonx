# "This is me" join claims and races in several clubs: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let a member say "This is me" for an existing record when asking to join a club, and give members one view of their races and results across all their clubs, with one sticker scan clocking every club's race.

**Architecture:** This is the PHP/MySQL version (`docs/ARCHITECTURE-PHP.md`). The spec's "database functions" become PHP RPCs in `api/lib/member_clubs.php` (`supabase.rpc(name)` → `index.php?r=rpc/<name>`). The spec's "SQL checks in tests/sql/checks.sql" become checks in `tests/api.cjs`, and the "browser tests" become checks in `tests/smoke.cjs`. This repo has no `tests/sql`, and `docs/SYNC-FROM-MAYMA.md` says the Supabase tests are not copied. "SECURITY DEFINER limited to the caller's own member records" means the RPC builds every query from `current_member_all_ids()` / `current_member_ids()`, never from an id the page sends. The spec's "compare with the live function before replacing it" means: before changing a PHP RPC, diff it against `origin/main` (Task 0). Schema changes go in `database/avilonx.sql`, plus an `ALTER` in `ensure_member_clubs_schema()` for existing databases.

**Tech Stack:** PHP 8.1+ with PDO MySQL/MariaDB, vanilla ES modules (website), Flutter 3.50.1 / Dart (app), Node + Playwright (tests).

**Spec:** the user's request in this session (sections A, B, C), with three decisions made since:
1. Target the Avilonx PHP repo only.
2. "One scan clocks both" must become true: a sticker scan clocks every open entry with that sticker in the member's clubs that are On (Task 5).
3. Auto-compact is a session setting, not part of this plan.

## Global Constraints

- Copy, verbatim from the spec:
  - Member join: `"This is me"`, `"I am a new member"` (the default), a match shown as `"Ben Reyes (ID 7) · Loft: Reyes Loft"`, and `"already has an account"`.
  - The pending request shows `"Asked to link to ID 7"`.
  - The admin card adds the line `"Member says this is them"`.
  - Race line: `"Sunday Race · Lipa Flyers · Dec 7 · Open"`.
  - Also-in line: `"Also in: Lipa Flyers · Lipa Derby"`.
  - Same-day notice: `"Dec 7: 2 races (JMB Club, Lipa Flyers). One scan clocks both."`
- Name match (`_join_key`) = `same_name_text(full_name)` (`api/lib/member_clubs.php`): lower case, trimmed, single spaces. The claim matches on **full name only**, as the spec says. Merging on approve still follows PR #7: the same name AND loft is never added as a second member.
- "Has an account" (`_member_has_account`) = a `member_links` row OR an `app_profiles.member_id` for that member. This is the same test as `has_login` in `admin_join_requests`.
- A member may only see their own rows. No RPC in this plan returns another member's name, ring, sticker, arrival or speed. Ranks are numbers computed over the whole race, and only the member's own rows carry one.
- The member side shows only full name, Member ID and loft name for a matching record. Never phone, address or coordinates.
- Dates are race days in Philippine time: `PH_DATE_SQL` (`api/lib/rpc.php:269`), shown as `"Dec 7"`.
- Error codes follow `api/lib/core.php`: `22023` bad value, `23505` in use, `42501` not allowed.
- `flutter analyze` is clean and `flutter test` passes (CI: `.github/workflows/android.yml`, Flutter 3.50.1, runs on every push touching `flutter-app/**`).
- `bash tests/run.sh` passes (MariaDB is installed in this container: `mysqld_safe --user=mysql &`, then `DB_USER=root bash tests/run.sh`).

## Review Focus

1. **A claim that goes stale before the admin decides.** The claimed record gets an account, or is deleted. Expected: the request still loads, the admin sees no preselected merge, and approving with that merge is refused with the existing "already has their own login" message. Test in Task 2.
2. **A member with only one club, or with clubs switched Off.** Expected: the races list has no club filter (only one club) and no same-day notice. Races of an Off club are listed and labelled "Off", but the scan does not clock them. Tests in Tasks 3 and 5.
3. **The same sticker entered twice for the same member in two races of the SAME club on the same day.** Expected: the scan clocks both races. The same-day notice counts clubs, not races, so "2 races (JMB Club)" never appears; one club means no notice. Test in Task 3.
4. **A race with no release time yet (`release_at_utc` null).** Expected: it sorts with the open races, first among them, shows "Release not set" instead of a date, and is left out of same-day notices. Test in Task 3.
5. **Two members with the same sticker number in different clubs.** Stickers are registered per season, so this is possible. Expected: "Also in" and the multi-club scan only ever look at the caller's own entries (`current_member_all_ids()`). Test in Task 3.

---

## File Structure

| File | Responsibility | Tasks |
|---|---|---|
| `database/avilonx.sql` | `club_join_requests.claim_member_id` column | 1 |
| `api/lib/member_clubs.php` | claim RPCs; `member_races_all`; `member_results_all` | 1, 2, 3, 4 |
| `api/lib/rpc.php` | `race_result_rows()` split out of `public_race_results` | 4 |
| `api/lib/credits.php` | `member_sticker_clock` clocks every matching open entry | 5 |
| `pages/member/settings/my-clubs.js` | "This is me" choice; "Asked to link to ID n" | 6 |
| `pages/admin/members/join-requests.js` | preselect the claimed member; "Member says this is them" | 6 |
| `assets/js/member-races.js` (new) | shared race-list text and logic for the website (line, sort, filter, same-day) | 7 |
| `pages/member/dashboard/page.js` | the all-clubs races list replaces "Open races" | 7 |
| `pages/member/results/page.js` | "My results in all clubs" panel | 8 |
| `pages/member/clocking/page.js` | "Also clocked in" lines | 5 |
| `flutter-app/lib/member_races_logic.dart` (new) | the same race-list logic in Dart | 9 |
| `flutter-app/lib/screens/member_races.dart` (new) | `MemberRacesList` widget (data passed in) | 9 |
| `flutter-app/lib/screens/dashboard.dart` | uses `MemberRacesList` | 9 |
| `flutter-app/lib/screens/join_club.dart`, `lib/api.dart` | "This is me" in the app; new API calls | 9 |
| `flutter-app/lib/screens/club/join_requests.dart` | "Member says this is them" in the app's admin screen | 9 |
| `flutter-app/lib/screens/clock.dart` | "Also clocked in" lines | 9 |
| `tests/api.cjs`, `tests/smoke.cjs`, `flutter-app/test/member_races_test.dart` (new) | tests | every task |

The two `member-races` files (`assets/js/member-races.js` and `flutter-app/lib/member_races_logic.dart`) hold the same rules in JS and Dart. They are kept apart from the screens so they can be tested without a server, as `club_logic.dart` is today.

---

### Task 0: Baseline

- [ ] **Step 1:** `git fetch origin main && git merge --no-edit origin/main`, then record the base: `git rev-parse origin/main`.
- [ ] **Step 2:** Start MariaDB and run `DB_USER=root bash tests/run.sh`. Expected output: `All API checks passed.` and `All pages open.` If it fails before any change, stop and report.
- [ ] **Step 3:** "Compare with the live function": before Tasks 1–5 edit `admin_join_requests`, `admin_decide_join_requests`, `member_join_club`, `member_my_clubs`, `public_race_results` or `member_sticker_clock`, run `git diff <base> -- <file>`. It must show none of your edits yet, so no one else's change to these functions gets overwritten.

### Task 1: Claims are stored and checked (`member_join_check`, `member_join_club`)

**Files:**
- Modify: `database/avilonx.sql` (the `club_join_requests` table: add `claim_member_id BIGINT NULL`)
- Modify: `api/lib/member_clubs.php`: `MEMBER_CLUB_TABLES`, `ensure_member_clubs_schema()` (ALTER when the column is missing, like `latitude`), `member_join_club`, new `member_join_check`, `member_my_clubs`
- Test: `tests/api.cjs` (a new block after the "Members in several clubs" block, before Ana's request to club 2 is approved)

**Interfaces:**
- Produces:
  - `join_key(?string $name): string`, an alias of `same_name_text`.
  - `member_has_account(int $memberId): bool`
  - `join_claim_candidates(int $club, string $userId): array`. It returns `[['id'=>int,'member_no'=>string,'full_name'=>string,'loft_name'=>string,'has_account'=>bool]]` for the members of `$club` whose `join_key(full_name)` equals the caller's own first-club full name, ordered by `member_no`.
  - RPC `member_join_check({p_club_id}) → {matches: [...as above]}`. Members only; returns `[]` when the caller's name is empty.
  - RPC `member_join_club` takes the optional `p_claim_member_id`. It is rejected with `22023` unless that id is in `join_claim_candidates()` with `has_account = false`. It is stored in `claim_member_id`.
  - `member_my_clubs.requests[]` gains `claim_member_no` (string|null), taken from the claimed member.

- [ ] **Step 1: Write the failing checks in `tests/api.cjs`:**
  - `member_join_check` for club 1, called as a club-2 member whose name is "Ben Reyes". Club 1 has "Ben Reyes" (ID 7, Reyes Loft, no login) and "BEN  reyes" (ID 8, with a login). Expect `matches.map(m => [m.member_no, m.has_account])` to equal `[['7', false], ['8', true]]`, and no `phone`, `address` or `latitude` keys.
  - `member_join_club` with `p_claim_member_id` set to ID 8 → `error.code === '22023'`.
  - Claiming a member of another club, or one with a different name → `22023`.
  - Claiming ID 7 → no error, and `member_my_clubs.requests[0].claim_member_no === '7'`.
  - Called by an admin → `42501`.
- [ ] **Step 2:** Run `DB_USER=root bash tests/run.sh`. Expected: FAIL naming these checks.
- [ ] **Step 3:** Implement the interfaces above. Put the claim check inside `member_join_club` before its INSERT.
- [ ] **Step 4:** Run the tests. Expected: `All API checks passed.`
- [ ] **Step 5:** Commit: `Member requests: a member can say "This is me" for a record of the club (claim_member_id)`.

### Task 2: The admin sees and preselects the claim

**Files:**
- Modify: `api/lib/member_clubs.php`: `admin_join_requests` adds `claim_member_id`, and `join_suggested_member` prefers the claim.
- Test: `tests/api.cjs`

**Interfaces:**
- Consumes: `claim_member_id` (Task 1), `member_has_account()`.
- Produces: `admin_join_requests.requests[]` gains `claim_member_id` (int|null). It is null when the claimed member now has an account or is gone. `suggested_member_id` equals `claim_member_id` when that is set.

- [ ] **Step 1: Failing checks:** after Task 1's claim for ID 7, `admin_join_requests` gives `claim_member_id === <id of 7>` and `suggested_member_id === claim_member_id`. Then give member 7 a login (`admin_create_member_account`): now `claim_member_id === null`, and approving with `p_link_member_ids:[<7>]` fails with `/already has their own login/` (Review Focus 1).
- [ ] **Step 2:** Run the tests and see them FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the tests and see them PASS.
- [ ] **Step 5:** Commit: `Member requests: the admin sees the member's "This is me" and it is preselected`.

### Task 3: `member_races_all()`

**Files:**
- Modify: `api/lib/member_clubs.php` (a new RPC in `member_club_functions()`)
- Test: `tests/api.cjs`

**Interfaces:**
- Produces RPC `member_races_all()`, for members only (`member_user()`). It returns:

```json
{ "clubs": [{"club_id":1,"club_name":"JMB Club","is_on":true}],
  "races": [{"race_id":5,"club_id":1,"club_name":"JMB Club","name":"Sunday Race","status":"open",
             "release_at_utc":"…|null","race_date":"2026-12-07|null","is_on":true,
             "entries":[{"entry_id":9,"pigeon_ring":"PH-1","barcode":"00000888|null","clocked":true,
                         "clocked_at_utc":"…|null","also_in":[{"club_name":"Lipa Flyers","race_name":"Lipa Derby"}]}]}],
  "same_day": [{"race_date":"2026-12-07","clubs":["JMB Club","Lipa Flyers"],"race_count":2}] }
```

- Rules:
  - Clubs come from `current_member_all_ids()`, including Off clubs (`is_on` false).
  - Races are those of those clubs with `status IN ('open','closed')`, plus draft races in which the caller has an entry.
  - `entries` holds only the caller's own entries (`e.member_id IN current_member_all_ids()`).
  - `also_in` lists the caller's own entries in a different club's race whose `barcode` is equal and not null.
  - `same_day` groups the races with ≥1 entry by `race_date` (not null) when they span ≥2 distinct clubs. `race_count` counts those races.
  - Sort `races` by: open first; then `release_at_utc` null first; then `release_at_utc` descending; then `race_id` descending.

- [ ] **Step 1: Failing checks.** Setup: register sticker `00000777`. Club 1 has "Sunday Race" and club 2 has "Lipa Derby", both open with the same release day. Ana enters the bird with sticker `00000777` in both. Another member of club 1 enters a different bird, also with sticker `00000777`, in "Sunday Race" (Review Focus 5). Ana also has two entries with sticker `00000555` in two club-1 races on another day (Review Focus 3). Assert:
  - `races.every(r => [1, 2].includes(r.club_id))`, and no entry of the other member appears anywhere.
  - The `also_in` of the "Sunday Race" entry deep-equals `[{club_name: <club 2 name>, race_name: 'Lipa Derby'}]`.
  - `same_day` deep-equals `[{race_date: <day>, clubs: [<club 1>, <club 2>] (sorted), race_count: 2}]`, and has no row for the `00000555` day.
  - A draft race of club 1 with an entry of Ana is listed; one without her entries is not.
  - An open race with no release time comes first (Review Focus 4).
  - The club-1 admin calling it → `42501`.
- [ ] **Step 2:** Run the tests and see them FAIL.
- [ ] **Step 3:** Implement with two queries: races, then the caller's entries joined to `clock_events`. Build `also_in` and `same_day` in PHP.
- [ ] **Step 4:** Run the tests and see them PASS.
- [ ] **Step 5:** Commit: `Members: member_races_all, races of all my clubs with my entries, also-in and same-day`.

### Task 4: `member_results_all()`

**Files:**
- Modify: `api/lib/rpc.php`. Split `public_race_results` into `race_result_rows(int $club, string $date): array`, which keeps `_entry_id` and `_race_id` on each row. `public_race_results` maps over it and drops the `_` keys, so its output is unchanged.
- Modify: `api/lib/member_clubs.php` (a new RPC)
- Test: `tests/api.cjs`

**Interfaces:**
- Produces RPC `member_results_all({p_race_date?: 'YYYY-MM-DD'})`. It returns `{dates: [...newest first, at most 60], race_date, birds: [{bird: <ring, or the sticker when there is no ring>, clubs: [{club_name, race_name, arrival_at_utc, speed_m_per_min, rank, ranked_count, disqualified}]}]}`.
  - `dates` = the PH race days of the caller's clocked entries. `race_date` defaults to `dates[0]`.
  - Birds are the caller's own rows of `race_result_rows(club, race_date)` for each club in `current_member_all_ids()`, grouped by normalized ring (`strtoupper(trim)`).
  - `ranked_count` = the number of ranked rows in that race.
  - Never include `loft_name`, or any row that is not the caller's.

- [ ] **Step 1: Failing checks.** Using Task 3's data, clock the `00000777` bird in both races (after Task 5, one scan does this; until then, call `submit_member_clock` once per race), and clock the other member's bird faster in "Sunday Race". Assert:
  - `birds.length === 1`, and `birds[0].clubs.length === 2`.
  - The "Sunday Race" row has `rank === 2` and `ranked_count === 2`.
  - `JSON.stringify(result)` contains neither the other member's ring nor their loft name.
  - `public_race_results` for club 1 on that day returns the same rows as before (same keys, no `_entry_id`).
- [ ] **Step 2:** Run the tests and see them FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the tests and see them PASS.
- [ ] **Step 5:** Commit: `Members: member_results_all, my result for each club side by side`.

### Task 5: One sticker scan clocks every club's race

> **Moved:** this task is now planned in more detail, with the same-person sticker rule and auto-On, in `2026-12-04-one-sticker-several-clubs.md`. Do that plan's Tasks 1–5 instead of the steps below.

**Files:**
- Modify: `api/lib/credits.php`: `member_sticker_clock`
- Modify: `pages/member/clocking/page.js`: `showScanResult` call (around line 62)
- Test: `tests/api.cjs`

**Interfaces:**
- Produces: the `submit_member_sticker_clock` answer keeps its current shape. It adds `also_clocked: [{race, club_name, receipt_id}]` (empty when nothing else was clocked).
- Rule: with the same `$now`, clock (`new_clock($entry, $now, 'barcode')`) every entry that:
  - matches the scanned code the way the current query does,
  - belongs to `current_member_ids()` (clubs that are On),
  - is in a race with `status = 'open'` and `release_at_utc < $now`,
  - has no `clock_events` row yet.

  If at least one entry is clocked, answer `accepted`, describing the first of them (the current `ORDER BY`), and list the rest in `also_clocked`. If none is clocked, the current logic and messages stay as they are (off / duplicate / not open / not released / wrong code). The attempt counter changes only when no entry matches at all, as today.

- [ ] **Step 1: Failing checks:**
  - One `submit_member_sticker_clock` with the `00000777` scratch code: `status === 'accepted'`, `also_clocked.length === 1`, `also_clocked[0].club_name` = club 2's name, and both entries have a `clock_events` row with the same `received_at_utc`.
  - A second scan answers `duplicate`.
  - With club 2 switched Off, a fresh pair of entries clocks only club 1, and `also_clocked` is empty (Review Focus 2).
- [ ] **Step 2:** Run the tests and see them FAIL.
- [ ] **Step 3:** Implement. On the website, add one line per `also_clocked` item to the scan result: `Also clocked in ${race} (${club_name})`.
- [ ] **Step 4:** Run the tests and see them PASS.
- [ ] **Step 5:** Commit: `Sticker clocking: one scan clocks the bird in every club's open race`.

### Task 6: Website join and admin requests ("This is me")

**Files:**
- Modify: `pages/member/settings/my-clubs.js`, `pages/admin/members/join-requests.js`, `assets/css/app.css`
- Test: `tests/smoke.cjs` (the `member/settings` and `admin/members` blocks)

**Interfaces:**
- Consumes: `member_join_check`, `member_join_club({…, p_claim_member_id})`, `member_my_clubs.requests[].claim_member_no` (Task 1), and `admin_join_requests.requests[].claim_member_id` (Task 2).
- Produces:
  - `export function claimChoices(matches): string` in `my-clubs.js`. It renders the yellow warning, then one radio per match: `"<full_name> (ID <member_no>) · Loft: <loft_name>"` with label `This is me`, disabled with `already has an account` when `has_account`. Then the radio `I am a new member`, checked by default.
  - Container `data-join-claim`; radio name `claim`. The new-member radio has value `""`.
  - `join-requests.js`: when `r.claim_member_id` is set, add `<p class="small" data-join-claimed>Member says this is them</p>` inside the "Approve as" fieldset. Preselection already follows `suggested_member_id`.

- [ ] **Step 1: Failing smoke checks.**
  - As a member who has a pending claim left by `tests/api.cjs`: the "Join requests" list shows the text `Asked to link to ID 7`.
  - After choosing club 1 in the join form, `[data-join-claim]` contains `This is me` and `I am a new member`, `input[name=claim][value=""]` is checked, and the account-holder's radio is disabled with `already has an account`.
  - As the admin on `admin/members`: `[data-join-claimed]` reads `Member says this is them`, and the claimed member's radio is checked.
- [ ] **Step 2:** Run `DB_USER=root bash tests/run.sh` and see it FAIL.
- [ ] **Step 3:** Implement. The join form calls `member_join_check` on club change and on load. Submit sends `p_claim_member_id` only when a member radio is checked.
- [ ] **Step 4:** Run the tests and see them PASS.
- [ ] **Step 5:** Commit: `Website: "This is me" when joining a club; the admin sees it`.

### Task 7: Website races of all clubs

**Files:**
- Create: `assets/js/member-races.js`
- Modify: `pages/member/dashboard/page.js` (the "Open races" `<section>` becomes "My races in all clubs"; reminders and forecast stay), `assets/css/app.css`
- Test: `tests/smoke.cjs` (`member/dashboard`), plus pure checks in a new `tests/member-races.cjs` run from `tests/run.sh` with `node`

**Interfaces:**
- Consumes: `member_races_all` (Task 3).
- Produces (`assets/js/member-races.js`):
  - `raceLine(race): string` → `"Sunday Race · Lipa Flyers · Dec 7 · Open"`. Use "Release not set" when there is no date, and the status word in capitals: Open / Closed / Draft.
  - `sameDayText(day): string` → `"Dec 7: 2 races (JMB Club, Lipa Flyers). One scan clocks both."` Use "all" instead of "both" when there are more than 2 clubs.
  - `alsoInText(entry): string` → `"Also in: Lipa Flyers · Lipa Derby"`, joining several with `"; "`. Empty string when there are none.
  - `filterRaces(races, clubId|null): races`
  - `mountMemberRaces(panel, data): void` draws:
    - same-day notices at the top (`data-same-day`);
    - a filter `<select data-race-club>` with "All clubs" plus one option per club, hidden when there is only 1 club (Review Focus 2);
    - one `<details data-race>` per race, with `raceLine` as its summary. Its body lists each entry: ring, sticker, "Clocked HH:MM:SS" or "Not clocked", and `alsoInText`.

- [ ] **Step 1: Failing tests.** In `tests/member-races.cjs`, assert the three text functions give exactly the spec's strings, using the fixture races, and that `filterRaces` keeps only one club. In the smoke test for `member/dashboard`, as Ana: the `[data-same-day]` text matches `/One scan clocks both\./`, a `[data-race]` summary matches `/ · Open$/`, and the entry body contains `Also in:`.
- [ ] **Step 2:** Run the tests and see them FAIL.
- [ ] **Step 3:** Implement. The dashboard calls `supabase.rpc('member_races_all')` and, if that answers with an error, falls back to today's table, as other pages do for older servers.
- [ ] **Step 4:** Run the tests and see them PASS.
- [ ] **Step 5:** Commit: `Website: one races list for all my clubs (filter, birds, also in, same day)`.

### Task 8: Website results side by side

**Files:**
- Modify: `pages/member/results/page.js`, `assets/css/app.css`
- Test: `tests/smoke.cjs` (`member/results`)

**Interfaces:**
- Consumes: `member_results_all` (Task 4).
- Produces: a panel `data-my-results` above the public results, with:
  - a date `<select data-my-results-date>`;
  - one table per bird: a column per club, rows Arrival / Speed (m/min) / Rank (`"2 of 2"`), and "DQ" when disqualified.
  The panel is hidden when `dates` is empty.

- [ ] **Step 1: Failing smoke check.** As Ana: `[data-my-results]` shows both club names in one table, and its text contains `2 of 2`.
- [ ] **Step 2:** Run the tests and see them FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the tests and see them PASS.
- [ ] **Step 5:** Commit: `Website: my result in each club, side by side`.

### Task 9: Flutter app

**Files:**
- Create: `flutter-app/lib/member_races_logic.dart`, `flutter-app/lib/screens/member_races.dart`, `flutter-app/test/member_races_test.dart`
- Modify: `flutter-app/lib/api.dart`:
  - `racesAll()`, `joinCheck(int clubId)`, and `joinClub(..., {int? claimMemberId})`;
  - `clockSticker` keeps its map, now carrying `also_clocked`.
- Modify: `flutter-app/lib/screens/dashboard.dart` (open races → `MemberRacesList`), `join_club.dart`, `club/join_requests.dart`, `clock.dart`

**Interfaces:**
- Consumes: `member_races_all`, `member_join_check`, `p_claim_member_id`, `claim_member_id`, `also_clocked`.
- Produces (`member_races_logic.dart`, the same rules and strings as Task 7):
  - `String raceLine(Map<String, dynamic> race)`
  - `String sameDayText(Map<String, dynamic> day)`
  - `String alsoInText(Map<String, dynamic> entry)`
  - `List<Map<String, dynamic>> filterRaces(List<Map<String, dynamic>> races, int? clubId)`
  - `String claimLine(Map<String, dynamic> m)` → `"Ben Reyes (ID 7) · Loft: Reyes Loft"`
- Produces (`screens/member_races.dart`): `class MemberRacesList extends StatefulWidget { const MemberRacesList({super.key, required this.data}); final Map<String, dynamic> data; }`. Keys:
  - `Key('same-day-0')` for the first same-day notice;
  - `Key('race-club-filter')`, a `DropdownButton<int?>`;
  - `Key('race-<race_id>')`, an `ExpansionTile`.
- In `join_club.dart`: a `RadioGroup` keyed `Key('claim-<member_id>')` per match, plus `Key('claim-new')` (default). A pending request shows `Asked to link to ID <claim_member_no>`. In `club/join_requests.dart`: a `Note` keyed `Key('join-claimed-<id>')` with the text `Member says this is them`.

- [ ] **Step 1: Write the failing tests** in `test/member_races_test.dart`:
  - `raceLine`, `sameDayText`, `alsoInText` and `claimLine` return the spec strings exactly.
  - `filterRaces(races, 2)` keeps only club 2.
  - A widget test gives `MemberRacesList` the Task 3 fixture JSON. It expects `find.text('Dec 7: 2 races (JMB Club, Lipa Flyers). One scan clocks both.')`. Choosing club 2 in `race-club-filter` leaves one `ExpansionTile`. Opening `race-5` shows `Not clocked` and `Also in: Lipa Flyers · Lipa Derby`.
  - With one club, `race-club-filter` is absent.
  - The `JoinRequestsScreen` test (the existing `load:` injection) shows `Member says this is them` for a request with `claim_member_id`.
- [ ] **Step 2: Run the tests.** Flutter is not installed in this container. Try `git clone --depth 1 -b 3.50.1 https://github.com/flutter/flutter.git /tmp/flutter` and add `/tmp/flutter/bin` to `PATH`. If the download is blocked, push the branch and read the result of the `android` workflow's "Check and test" step: `gh api "repos/JMacailao/Avilonx/actions/runs?branch=claude/peaceful-sagan-03pn92&per_page=1"`. Expected: FAIL.
- [ ] **Step 3:** Implement. The dashboard loads `Api.racesAll()` and keeps today's open-races list if it fails. The clock result adds one row per `also_clocked` item.
- [ ] **Step 4:** Run `flutter analyze`. Expected: `No issues found!`. Run `flutter test`. Expected: `All tests passed!` Locally or in CI.
- [ ] **Step 5:** Commit: `App: races of all my clubs, "This is me", also clocked`. Raise `versionCode` and `versionName` in `android-app.json` (1.5.3 → 1.6.0) so a release is built.

### Task 10: Delivery

- [ ] **Step 1:** Run `DB_USER=root bash tests/run.sh` (full). Expected: both pass lines.
- [ ] **Step 2:** Update `docs/ARCHITECTURE-PHP.md` (Tests: claims, all-clubs races, multi-club scan) and the member section of `README.md` if it lists member features.
- [ ] **Step 3:** Push `claude/peaceful-sagan-03pn92`, and wait for the `android` workflow to pass.
- [ ] **Step 4:** Ask the user before opening a pull request to `main`.
