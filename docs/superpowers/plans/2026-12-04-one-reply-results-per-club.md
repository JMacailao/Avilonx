# One notification per scan, results per club: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** When one sticker scan clocks a bird in several clubs, the member gets ONE phone notification that names every club. Results are always shown separately per club, never mixed in one table.

**Architecture:** PHP/MySQL version (`docs/ARCHITECTURE-PHP.md`).
- Notifications are queued by `push_on_clock()` (`api/lib/push.php:116`), which `after_write('clock_events','insert')` calls once per clocking. The multi-club scan is `member_sticker_clock()` (`api/lib/credits.php`).
- The app's notifications come from the same queue (`my_notifications`), so the app needs no change for them.
- Results per club: the public results page, the season standings and the app's Results screen already pick one club at a time. The only mixed view is the website panel "My results in all clubs" (`member_results_all` in `api/lib/member_clubs.php`, drawn in `pages/member/results/page.js`). It puts every club's result for a bird side by side in one table.

**Tech Stack:** PHP 8.1+ / MariaDB, vanilla JS, Node + Playwright tests (`tests/run.sh`).

**Spec:** the user's request in this session, with their answers:
1. "One reply" means the **phone notification**. The on-screen answer and the receipt stay as they are, and so does the speed forecast.
2. "Results always separate per club" applies to **all results pages**.

## Global Constraints

- **Member notification:** a scan that clocks the bird in 2 or more races queues **one** notification to the member's login (not one per race).
  - Title: `<ring> was clocked`.
  - Body: one line per race, `<club>: <race> · <h:i:s A> · <speed> m/min`. The speed is left out when the race has no release time.
  - Then, once, `Bring it to the club for Show up before the race is closed.` if any of those races needs a show-up.
  - Link `pages/member/history/index.html`, tag `clock-<first clock id>`.
- **Club notifications:** the admins and staff of each club still get their own notification for their own club's race only (unchanged).
- **Everything else unchanged:** a scan that clocks one race, NFC clocking, the loft reader and admin-recorded clockings send notifications exactly as today.
- **My results:** one section per club, with the club name as its heading. A section shows only that club's races and my birds' results in them (race, ring, arrival, speed, rank "2 of 5", or "DQ").
  - No table mixes clubs.
  - Privacy is unchanged: only my own rows.
- **Tests:** `bash tests/run.sh` passes. The app is not changed by this plan.

## Review Focus

1. **A scan that clocks only one race** (the other club's race is not released yet, or is Off).
   - Expected: exactly one notification, worded as today (`<race> · <time> · <speed>`).
   - Test in Task 1.
2. **The notification queue fails** (`push_queue` throws).
   - Expected: the clocking still succeeds and nothing is half-sent. A notification failure never stops a clocking, as today.
   - Test in Task 1: the existing `push outbox` check in `tests/run.sh` still passes.
3. **A member in one club only.**
   - Expected: "My results" shows one club section with no extra heading noise, and the page looks as it does today for a single club.
   - Test in Task 2.
4. **The same bird in two clubs on one day.**
   - Expected: it appears once in each club's section, with that club's own rank and speed, never in a shared row.
   - Test in Task 2.

---

## File Structure

| File | Change | Task |
|---|---|---|
| `api/lib/push.php` | `push_on_clock(array $clock, bool $memberToo = true)`; new `push_clock_summary(array $clocks)` | 1 |
| `api/lib/credits.php` | `member_sticker_clock`: member notification held during the scan, then one summary | 1 |
| `api/lib/rpc_clocking.php` | `new_clock(..., bool $memberPush = true)`, passed on to `after_write` | 1 |
| `api/lib/hooks.php` | `after_write` passes the flag to `push_on_clock` | 1 |
| `api/lib/member_clubs.php` | `member_results_all` returns `clubs[]` (one per club) instead of `birds[]` | 2 |
| `pages/member/results/page.js` | one section per club | 2 |
| `tests/api.cjs`, `tests/smoke.cjs` | checks | 1, 2, 3 |

---

### Task 0: Baseline

- [ ] **Step 1:** Run `git fetch origin main && git checkout -B claude/peaceful-sagan-03pn92 origin/main`.
- [ ] **Step 2:** Start MariaDB (`mysqld_safe --user=mysql &`), then run `DB_USER=root bash tests/run.sh`. Expected: `All API checks passed.` and `All pages open.`

### Task 1: One notification to the member per scan

**Files:** `api/lib/push.php`, `api/lib/credits.php`, `api/lib/rpc_clocking.php`, `api/lib/hooks.php`, `tests/api.cjs`

**Interfaces:**
- `push_on_clock(array $clock, bool $memberToo = true): void`. With `$memberToo` false, only the club's admins and staff are told.
- `push_clock_summary(array $clocks): void`. `$clocks` is a list of `clock_events` rows from one scan. It queues the one member notification, worded as in Global Constraints. With one clock it sends today's text.
- `new_clock(array $entry, string $receivedAt, string $source, string $timeSource = 'server', bool $memberPush = true): array`.
- In `member_sticker_clock`:
  - each `new_clock(..., memberPush: false)`;
  - after the loop, if anything was clocked, `push_clock_summary($allClocks)`.
- How the flag reaches the hook: `after_write` gets it as an optional 5th argument, `array $opts = []`, with `['member_push' => false]`.

- [ ] **Step 1: Write the failing checks** in `tests/api.cjs`, in the "one scan clocks every club's race" block:
  - Record `n0 = (await member.rpc('my_last_notification')).data` before the first two-club scan.
  - After the scan, the member's new notifications (`my_notifications({p_after: n0})`) with a title matching `PH-ANA-9 was clocked` are exactly **1**. Its body contains `Mayma Club: Sunday Race` and `Other Club: Lipa Derby`.
  - Each club's admin (`admin`, `other`) gets exactly 1 new notification for its own race, and neither names the other club.
  - The "not released yet" scan (one race clocked) gives exactly 1 member notification, whose body starts with `Sunday Race 2 ·` (Review Focus 1).
- [ ] **Step 2:** Run `DB_USER=root bash tests/run.sh`. Expected: FAIL; the member has 2 notifications for the two-club scan.
- [ ] **Step 3:** Implement the interfaces above.
- [ ] **Step 4:** Run the tests. Expected: `All API checks passed.`, and `Notifications queued and sent after the answer: OK` (Review Focus 2).
- [ ] **Step 5:** Commit: `Notifications: one per sticker scan, naming every club's race`.

### Task 2: My results, one section per club

**Files:** `api/lib/member_clubs.php` (`member_results_all`), `pages/member/results/page.js`, `assets/css/app.css`, `tests/api.cjs`, `tests/smoke.cjs`

**Interfaces:**
- `member_results_all({p_race_date?})` returns `{dates, race_date, clubs: [{club_id, club_name, rows: [{race_name, bird, arrival_at_utc, speed_m_per_min, rank, ranked_count, disqualified}]}]}`.
  - Clubs are ordered by name. Only clubs with at least one of my rows that day are listed.
  - Rows are ordered by race name, then rank (nulls last).
  - `birds` is removed: no client other than this page uses it, which you check with `grep -rn member_results_all pages assets flutter-app`.
- The page draws `<section data-my-results-club="<club_id>"><h4>club_name</h4><table>…</table></section>`, one per club. The columns are Race · Bird · Arrival · Speed · Rank.

- [ ] **Step 1: Write the failing checks.**
  - In `tests/api.cjs` (replacing the side-by-side checks):
    - `clubs.map(c => c.club_name)` equals `['Mayma Club', 'Other Club']`.
    - The Mayma section's `PH-ANA-9` row has `race_name: 'Sunday Race'`, `rank: 2`, `ranked_count: 2`.
    - The Other Club section's `PH-ANA-9` row has `race_name: 'Lipa Derby'`, `rank: 1`.
    - No section has a row from the other club's races (Review Focus 4).
    - The other-member check stays.
  - In `tests/smoke.cjs` (`member/results`):
    - `[data-my-results-club]` count is 2.
    - The first section's text contains `Mayma Club` and `2 of 2`, and does not contain `Lipa Derby`.
- [ ] **Step 2:** Run the tests. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the tests. Expected: `All API checks passed.` and `All pages open.`
- [ ] **Step 5:** Commit: `My results: one section per club`.

### Task 3: Every results page stays per club (regression checks)

**Files:** `tests/api.cjs`, `tests/smoke.cjs`

The other results pages are already per club: public results (club picker), season standings (club picker) and the app's Results (club picker). This task adds checks so they stay that way.

- [ ] **Step 1: Write the checks.**
  - `public_race_results({p_club_id: 1, p_race_date: <Sunday Race day>})` has no row whose race belongs to club 2 (no `Lipa Derby`), and the same for club 2.
  - `season_standings` as Ana with `p_club_id: 2` lists only Other Club lofts.
  - In `tests/smoke.cjs` `member/results`, the public results block shows one club at a time: a club `<select>` exists and the table has no `Lipa Derby` while `Mayma Club` is chosen.
- [ ] **Step 2:** Run the tests. Expected: PASS, since this behaviour already exists. These are guard tests, not new features: write each one so that changing its club filter to the other club makes it fail, and check that once by hand.
- [ ] **Step 3:** Commit: `Tests: results pages stay per club`.

### Task 4: Delivery

- [ ] **Step 1:** Run `DB_USER=root bash tests/run.sh`. Expected: both pass lines.
- [ ] **Step 2:** Update the README's member features line ("one notification per scan; my results per club").
- [ ] **Step 3:** Push the branch, then ask the user before opening a pull request.
