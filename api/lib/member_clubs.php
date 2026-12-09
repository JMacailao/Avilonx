<?php
// One member account in several clubs (same rules as member-clubs.sql in the
// Supabase version): join requests, club approval with a Member ID (one or many
// at once), and each club switched On or Off by the member. A member sees and
// clocks only in clubs that are On, and only birds entered in that club's races.
declare(strict_types=1);

const MEMBER_CLUB_TABLES = [
    "CREATE TABLE IF NOT EXISTS member_links (
      user_id CHAR(36) NOT NULL,
      club_id BIGINT NOT NULL,
      member_id BIGINT NOT NULL,
      is_on TINYINT(1) NOT NULL DEFAULT 1,
      created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
      PRIMARY KEY (user_id, club_id),
      UNIQUE KEY member_links_member (member_id),
      CONSTRAINT member_links_club FOREIGN KEY (club_id) REFERENCES clubs(id) ON DELETE CASCADE,
      CONSTRAINT member_links_member_fk FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci",
    "CREATE TABLE IF NOT EXISTS club_join_requests (
      id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
      user_id CHAR(36) NOT NULL,
      club_id BIGINT NOT NULL,
      loft_name VARCHAR(120) NOT NULL,
      message VARCHAR(500) NULL,
      status VARCHAR(10) NOT NULL DEFAULT 'pending',
      created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
      decided_at DATETIME(6) NULL,
      decided_by CHAR(36) NULL,
      member_id BIGINT NULL,
      claim_member_id BIGINT NULL,
      latitude DECIMAL(10,7) NULL,
      longitude DECIMAL(10,7) NULL,
      KEY club_join_requests_club (club_id, status),
      KEY club_join_requests_user (user_id),
      CONSTRAINT club_join_requests_status CHECK (status IN ('pending', 'approved', 'declined')),
      CONSTRAINT club_join_requests_club_fk FOREIGN KEY (club_id) REFERENCES clubs(id) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci",
];

// Older databases get the tables here.
function ensure_member_clubs_schema(): void
{
    static $done = false;
    if ($done) return;
    $done = true;
    if (schema_ready()) return;   // checked once per code version (schema.php)
    if (val("SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'club_join_requests'")) {
        // A different loft for the new club: its location (added later).
        if (!val("SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'club_join_requests' AND COLUMN_NAME = 'latitude'"))
            db()->exec('ALTER TABLE club_join_requests ADD COLUMN latitude DECIMAL(10,7) NULL, ADD COLUMN longitude DECIMAL(10,7) NULL');
        // "This is me": the record of the club the member says is theirs (added later).
        if (!val("SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'club_join_requests' AND COLUMN_NAME = 'claim_member_id'"))
            db()->exec('ALTER TABLE club_join_requests ADD COLUMN claim_member_id BIGINT NULL');
        return;
    }
    foreach (MEMBER_CLUB_TABLES as $sql) db()->exec($sql);
    db()->exec("INSERT IGNORE INTO member_links (user_id, club_id, member_id) SELECT p.id, m.club_id, m.id FROM app_profiles p JOIN members m ON m.id = p.member_id WHERE p.role = 'member' AND m.club_id IS NOT NULL");
}

// The member's records in every club that is On (the first club until links exist).
function current_member_ids(): array
{
    static $ids = null;
    if ($ids !== null) return $ids;
    $p = profile();
    if (!$p || $p['role'] !== 'member') return $ids = [];
    ensure_member_clubs_schema();
    if ($p['member_id'] !== null) {   // a login's first club always has its link
        q('INSERT IGNORE INTO member_links (user_id, club_id, member_id) SELECT ?, m.club_id, m.id FROM members m WHERE m.id = ? AND m.club_id IS NOT NULL', [$p['id'], $p['member_id']]);
    }
    return $ids = array_map('intval', array_column(rows('SELECT member_id FROM member_links WHERE user_id = ? AND is_on = 1', [$p['id']]), 'member_id'));
}
function current_member_club_ids(): array
{
    $ids = current_member_ids();
    if (!$ids) return [];
    return array_map('intval', array_column(rows('SELECT DISTINCT club_id FROM members WHERE id IN (' . implode(',', $ids) . ')'), 'club_id'));
}
function member_id_in_race(int $raceId): ?int
{
    $ids = current_member_ids();
    if (!$ids) return null;
    $m = val('SELECT m.id FROM members m JOIN races r ON r.club_id = m.club_id WHERE r.id = ? AND m.id IN (' . implode(',', $ids) . ') LIMIT 1', [$raceId]);
    return $m === null ? null : (int)$m;
}
// "col IN (1,2,3)" for the member's records (ids are integers from the database), or "0" for none.
// Every member record of the signed-in member, On or Off (Settings keeps working when a club is Off).
function current_member_all_ids(): array
{
    $ids = current_member_ids();
    $p = profile();
    if (!$p || $p['role'] !== 'member') return $ids;
    $all = array_map('intval', array_column(rows('SELECT member_id FROM member_links WHERE user_id = ?', [$p['id']]), 'member_id'));
    if ($p['member_id'] !== null) $all[] = (int)$p['member_id'];
    return array_values(array_unique(array_merge($ids, $all)));
}
function member_all_ids_sql(string $col): string { $ids = current_member_all_ids(); return $ids ? "$col IN (" . implode(',', $ids) . ')' : '0'; }
function member_ids_sql(string $col): string { $ids = current_member_ids(); return $ids ? "$col IN (" . implode(',', $ids) . ')' : '0'; }
function member_club_ids_sql(string $col): string { $ids = current_member_club_ids(); return $ids ? "$col IN (" . implode(',', $ids) . ')' : '0'; }
function member_video_folder_ok(string $club, string $member): bool
{
    return ctype_digit($club) && ctype_digit($member) && in_array((int)$member, current_member_ids(), true)
        && (bool)val('SELECT 1 FROM members WHERE id = ? AND club_id = ?', [(int)$member, (int)$club]);
}

// The member a request most likely is, to merge the account into: one without a
// login of its own, with the same name and loft name, or else the only one with the same name.
function join_suggested_member(array $names, array $lofts): ?int
{
    $free = fn(array $list) => array_values(array_filter($list, fn($m) => !$m['has_login']));
    $loftIds = array_column($lofts, 'id');
    $both = array_values(array_filter($free($names), fn($m) => in_array($m['id'], $loftIds, true)));
    if (count($both) === 1) return $both[0]['id'];
    return count($names) === 1 && !$names[0]['has_login'] ? $names[0]['id'] : null;
}

// Members of the club with the same full name AND the same loft name as a request
// (capital letters and extra spaces ignored): the same person, so no second member
// is ever made for them. has_login: the member already belongs to an account.
function join_same_members(int $club, ?string $fullName, ?string $loft): array
{
    $name = same_name_text($fullName); $loftText = same_name_text($loft);
    if ($name === '' || $loftText === '') return [];
    $all = rows('SELECT m.id, m.member_no, m.full_name, m.loft_name,
                        (EXISTS (SELECT 1 FROM member_links l WHERE l.member_id = m.id) OR EXISTS (SELECT 1 FROM app_profiles p WHERE p.member_id = m.id)) AS has_login
                   FROM members m WHERE m.club_id = ? ORDER BY m.id', [$club]);
    return array_values(array_filter($all, fn($m) => same_name_text($m['full_name']) === $name && same_name_text($m['loft_name']) === $loftText));
}

// Approves a request by linking the account to an existing member of the club:
// the member keeps its Member ID, birds, entries and results; no new member is made.
// A member that already has its own login is merged only with $moveLogin: its
// club links move to the joining account and that old login is turned off.
function join_link_member(array $req, int $memberId, int $club, bool $moveLogin = false): void
{
    $m = row('SELECT * FROM members WHERE id = ? AND club_id = ? FOR UPDATE', [$memberId, $club]);
    if (!$m) fail('That member is not in your club.');
    $who = "{$m['full_name']} (ID {$m['member_no']})";
    $newUser = (string)$req['user_id'];
    $old = array_values(array_unique(array_merge(
        array_column(rows('SELECT user_id FROM member_links WHERE member_id = ? AND user_id <> ?', [$memberId, $newUser]), 'user_id'),
        array_column(rows("SELECT id FROM app_profiles WHERE member_id = ? AND id <> ?", [$memberId, $newUser]), 'id'))));
    if ($old && !$moveLogin) {
        fail("$who already has their own login, so this account cannot be merged into it. Choose Merge again to move it to this account (the old login is turned off), or approve as a new member.", '23505', 409);
    }
    // Only the same person's login is moved: the record has the asking member's name,
    // or it is the record they said is theirs ("This is me").
    if ($old) {
        $askName = val('SELECT m.full_name FROM app_profiles p JOIN members m ON m.id = p.member_id WHERE p.id = ?', [$newUser]);
        if (join_key($askName) === '' || (join_key($askName) !== join_key($m['full_name']) && (int)($req['claim_member_id'] ?? 0) !== $memberId)) {
            fail("Only the same person's login can be moved: $who does not have the same name as the person asking.", '23505', 409);
        }
    }
    $moved = []; $movedClubs = [];
    foreach ($old as $oldUser) {
        $p = row('SELECT id, username, role FROM app_profiles WHERE id = ? FOR UPDATE', [$oldUser]);
        if ($p && $p['role'] !== 'member') fail("$who is linked to a team account, which cannot be merged.", '23505', 409);
        // Every club of the old login moves to the joining account, unless it is already in that club.
        foreach (rows('SELECT club_id, member_id FROM member_links WHERE user_id = ? FOR UPDATE', [$oldUser]) as $l) {
            if ((int)$l['club_id'] !== $club && val('SELECT 1 FROM member_links WHERE user_id = ? AND club_id = ?', [$newUser, $l['club_id']])) {
                $c = (string)val('SELECT name FROM clubs WHERE id = ?', [$l['club_id']]);
                fail("Both logins are already members of $c, so they cannot be merged. Ask the Super Admin.", '23505', 409);
            }
        }
        $movedClubs = array_merge($movedClubs, array_map('intval', array_column(rows('SELECT club_id FROM member_links WHERE user_id = ? AND club_id <> ?', [$oldUser, $club]), 'club_id')));
        q('UPDATE member_links SET user_id = ? WHERE user_id = ?', [$newUser, $oldUser]);
        if ($p) {
            try {
                push_queue($oldUser, 'Your login was moved', "Your records in " . val('SELECT name FROM clubs WHERE id = ?', [$club]) . " and your other clubs were moved to your other AvilonX account; this login is turned off. If this was not you, contact your club.", '', "login-moved-$oldUser");
            } catch (Throwable $e) { error_log('Login moved notice not sent: ' . $e->getMessage()); }
            q('UPDATE app_profiles SET is_active = 0 WHERE id = ?', [$oldUser]);
            q('UPDATE auth_users SET session_version = session_version + 1 WHERE id = ?', [$oldUser]);   // signed out everywhere
            $moved[] = $p['username'];
        }
    }
    q('INSERT IGNORE INTO member_links (user_id, club_id, member_id) VALUES (?, ?, ?)', [$newUser, $club, $memberId]);
    q("UPDATE club_join_requests SET status = 'approved', decided_at = UTC_TIMESTAMP(6), decided_by = ?, member_id = ? WHERE id = ?", [uid(), $memberId, $req['id']]);
    q('INSERT INTO audit_log (club_id, table_name, row_id, action, changed_by, changed_by_name, new_data) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [$club, 'member_link', $memberId, 'update', uid(), profile()['username'] ?? null,
         json_encode(['event' => 'Account merged into member', 'member' => $who, 'loft_name' => $m['loft_name']] + ($moved ? ['old_login_turned_off' => implode(', ', $moved)] : []), JSON_UNESCAPED_UNICODE)]);
    // Every other club whose member moved to this account gets the same line in its history.
    foreach (array_unique($movedClubs) as $otherClub) {
        q('INSERT INTO audit_log (club_id, table_name, row_id, action, changed_by, changed_by_name, new_data) VALUES (?, ?, ?, ?, ?, ?, ?)',
            [$otherClub, 'member_link', $memberId, 'update', uid(), profile()['username'] ?? null,
             json_encode(['event' => 'Login moved to another account by another club', 'club' => val('SELECT name FROM clubs WHERE id = ?', [$club]), 'old_login_turned_off' => implode(', ', $moved)], JSON_UNESCAPED_UNICODE)]);
    }
    push_queue($newUser, 'Welcome to ' . val('SELECT name FROM clubs WHERE id = ?', [$club]),
        "Your account is linked to member $who: your birds and races there are now in your account.", 'pages/member/settings/index.html', "joined-$memberId");
}

// The member records of the same person: this one, plus every record linked to a
// login that is linked to it (member_links, or a login's first club). A record
// without a login is only itself.
function same_person_member_ids(int $memberId): array
{
    ensure_member_clubs_schema();
    $users = array_column(rows("SELECT user_id AS u FROM member_links WHERE member_id = ? UNION SELECT id FROM app_profiles WHERE member_id = ? AND role = 'member'", [$memberId, $memberId]), 'u');
    if (!$users) return [$memberId];
    $in = implode(',', array_fill(0, count($users), '?'));
    $ids = array_column(rows("SELECT member_id AS m FROM member_links WHERE user_id IN ($in) UNION SELECT member_id FROM app_profiles WHERE id IN ($in) AND member_id IS NOT NULL", array_merge($users, $users)), 'm');
    return array_values(array_unique(array_merge([$memberId], array_map('intval', $ids))));
}

// A member entered in a race of a club they switched Off: switched On again, and told.
function member_club_auto_on(array $entry): void
{
    ensure_member_clubs_schema();
    $off = rows('SELECT user_id, club_id FROM member_links WHERE member_id = ? AND is_on = 0', [(int)$entry['member_id']]);
    if (!$off) return;
    q('UPDATE member_links SET is_on = 1 WHERE member_id = ? AND is_on = 0', [(int)$entry['member_id']]);
    $race = row('SELECT r.name, c.name AS club FROM races r JOIN clubs c ON c.id = r.club_id WHERE r.id = ?', [$entry['race_id']]);
    foreach ($off as $l) {
        try {
            push_queue($l['user_id'], 'Club switched On', "You are entered in {$race['name']} ({$race['club']}), so {$race['club']} is On again.", 'pages/member/settings/index.html', "club-on-{$l['club_id']}");
        } catch (Throwable $e) { error_log('Club On notification not sent: ' . $e->getMessage()); }
    }
}

// "This is me": records of a club with the same full name as the asking member's
// own record (capitals and extra spaces ignored). Only name, Member ID and loft name.
function join_key(?string $name): string { return same_name_text($name); }
function member_has_account(int $memberId): bool
{
    return (bool)val("SELECT 1 FROM member_links WHERE member_id = ? UNION SELECT 1 FROM app_profiles WHERE member_id = ? AND role = 'member' LIMIT 1", [$memberId, $memberId]);
}
function join_claim_candidates(int $club, string $userId): array
{
    $key = join_key(val('SELECT m.full_name FROM app_profiles p JOIN members m ON m.id = p.member_id WHERE p.id = ?', [$userId]));
    if ($key === '') return [];
    $out = [];
    foreach (rows('SELECT id, member_no, full_name, loft_name FROM members WHERE club_id = ? ORDER BY member_no, id', [$club]) as $m) {
        if (join_key($m['full_name']) !== $key) continue;
        $out[] = ['id' => (int)$m['id'], 'member_no' => $m['member_no'], 'full_name' => $m['full_name'], 'loft_name' => $m['loft_name'], 'has_account' => member_has_account((int)$m['id'])];
    }
    return $out;
}

// Races of all my clubs (open ones, and any race with my birds), each with my
// entries, the other clubs where the same sticker is entered ("also in"), and the
// race days on which two or more of my clubs race my birds.
function member_races_all(string $user): array
{
    $ids = current_member_all_ids();
    if (!$ids) return ['clubs' => [], 'races' => [], 'same_day' => []];
    $in = implode(',', array_map('intval', $ids));
    $clubs = array_map(fn($c) => ['club_id' => (int)$c['club_id'], 'club_name' => $c['club_name'], 'is_on' => (bool)(int)$c['is_on']],
        rows("SELECT m.club_id, c.name AS club_name, COALESCE(MAX(l.is_on), 1) AS is_on FROM members m JOIN clubs c ON c.id = m.club_id
               LEFT JOIN member_links l ON l.member_id = m.id AND l.user_id = ? WHERE m.id IN ($in) GROUP BY m.club_id, c.name ORDER BY c.name", [$user]));
    $clubIds = implode(',', array_map(fn($c) => $c['club_id'], $clubs)) ?: '0';
    $isOn = array_column($clubs, 'is_on', 'club_id');
    $entries = rows("SELECT e.id, e.race_id, e.pigeon_ring, e.barcode, r.club_id, r.status, r.name AS race_name, c.name AS club_name,
                            (SELECT MIN(k.received_at_utc) FROM clock_events k WHERE k.race_entry_id = e.id AND k.verification <> 'rejected') AS clocked_at
                       FROM race_entries e JOIN races r ON r.id = e.race_id JOIN clubs c ON c.id = r.club_id WHERE e.member_id IN ($in)");
    // "Also in": the same sticker in another club's race that is not closed yet.
    $bySticker = [];
    foreach ($entries as $o) if ($o['barcode'] !== null && $o['status'] !== 'closed') $bySticker[$o['barcode']][] = $o;
    $byRace = [];
    foreach ($entries as $e) {
        $also = [];
        if ($e['status'] !== 'closed') {
            foreach ($bySticker[$e['barcode']] ?? [] as $o) {
                if ((int)$o['club_id'] !== (int)$e['club_id']) $also[] = ['club_name' => $o['club_name'], 'race_name' => $o['race_name']];
            }
        }
        $byRace[(int)$e['race_id']][] = ['entry_id' => (int)$e['id'], 'pigeon_ring' => $e['pigeon_ring'], 'barcode' => $e['barcode'],
            'clocked' => $e['clocked_at'] !== null, 'clocked_at_utc' => $e['clocked_at'] === null ? null : format_value($e['clocked_at'], 'timestamp'), 'also_in' => $also];
    }
    $mine = implode(',', array_keys($byRace)) ?: '0';
    $races = rows("SELECT r.id, r.club_id, c.name AS club_name, r.name, r.status, r.release_at_utc, " . PH_DATE_SQL . " AS race_date
                     FROM races r JOIN clubs c ON c.id = r.club_id
                    WHERE r.club_id IN ($clubIds) AND (r.status = 'open' OR (r.id IN ($mine) AND (r.release_at_utc IS NULL OR r.release_at_utc >= UTC_TIMESTAMP(6) - INTERVAL 60 DAY)))
                    ORDER BY r.status = 'open' DESC, r.release_at_utc IS NULL DESC, r.release_at_utc DESC, r.id DESC");
    $out = []; $days = [];
    foreach ($races as $r) {
        $list = $byRace[(int)$r['id']] ?? [];
        $out[] = ['race_id' => (int)$r['id'], 'club_id' => (int)$r['club_id'], 'club_name' => $r['club_name'], 'name' => $r['name'], 'status' => $r['status'],
            'release_at_utc' => $r['release_at_utc'] === null ? null : format_value($r['release_at_utc'], 'timestamp'), 'race_date' => $r['race_date'],
            'is_on' => $isOn[(int)$r['club_id']] ?? true, 'entries' => $list];
        if ($list && $r['race_date'] !== null) { $days[$r['race_date']]['clubs'][$r['club_name']] = true; $days[$r['race_date']]['n'] = ($days[$r['race_date']]['n'] ?? 0) + 1; }
    }
    // Same-day notices: today (Philippine time) and later only.
    $today = gmdate('Y-m-d', time() + 8 * 3600);
    $sameDay = [];
    krsort($days);
    foreach ($days as $date => $d) {
        if (count($d['clubs']) < 2 || $date < $today) continue;
        $names = array_keys($d['clubs']); sort($names);
        $sameDay[] = ['race_date' => $date, 'clubs' => $names, 'race_count' => $d['n']];
    }
    return ['clubs' => $clubs, 'races' => $out, 'same_day' => $sameDay];
}

// My results on a race day, one section per club: only my own rows, with my rank in
// that race and how many birds were ranked there.
function member_results_all(?string $pick, array $filters = []): array
{
    member_user();
    $ids = current_member_all_ids();
    if (!$ids) return ['dates' => [], 'race_date' => null, 'clubs' => []];
    $in = implode(',', array_map('intval', $ids));
    $dates = array_column(rows("SELECT DISTINCT " . PH_DATE_SQL . " AS d FROM race_entries e JOIN races r ON r.id = e.race_id JOIN clock_events c ON c.race_entry_id = e.id
                                 WHERE e.member_id IN ($in) AND c.verification <> 'rejected' AND r.is_practice = 0 AND r.release_at_utc IS NOT NULL ORDER BY d DESC LIMIT 60"), 'd');
    $date = $pick !== null && in_array($pick, $dates, true) ? $pick : ($dates[0] ?? null);
    if ($date === null) return ['dates' => [], 'race_date' => null, 'clubs' => []];
    $mine = array_flip(array_map('intval', array_column(rows("SELECT id FROM race_entries WHERE member_id IN ($in)"), 'id')));
    // One section per club: that club's races and my birds' results there (never mixed).
    $clubs = [];
    foreach (rows("SELECT DISTINCT m.club_id, c.name FROM members m JOIN clubs c ON c.id = m.club_id WHERE m.id IN ($in) ORDER BY c.name") as $club) {
        $rows = race_result_rows((int)$club['club_id'], $date, $filters);
        $ranked = [];
        foreach ($rows as $r) if ($r['rank'] !== null) $ranked[$r['_race_id']] = ($ranked[$r['_race_id']] ?? 0) + 1;
        $out = [];
        foreach ($rows as $r) {
            if (!isset($mine[$r['_entry_id']])) continue;
            $out[] = ['race_name' => $r['race_name'], 'bird' => strtoupper(trim((string)$r['_ring'])) ?: (string)$r['barcode'], 'arrival_at_utc' => $r['arrival_at_utc'],
                'speed_m_per_min' => $r['speed_m_per_min'], 'rank' => $r['rank'], 'ranked_count' => $ranked[$r['_race_id']] ?? 0, 'disqualified' => $r['disqualified'],
                'distance_m' => $r['distance_m'], 'verification' => $r['verification'], 'category' => $r['category'], 'pooling' => $r['pooling'], 'check_sticker' => $r['check_sticker'], 'offline' => $r['offline'] ?? false];
        }
        if (!$out) continue;
        usort($out, fn($x, $y) => [$x['race_name'], $x['rank'] === null, $x['rank']] <=> [$y['race_name'], $y['rank'] === null, $y['rank']]);
        $clubs[] = ['club_id' => (int)$club['club_id'], 'club_name' => $club['name'], 'rows' => $out];
    }
    return ['dates' => $dates, 'race_date' => $date, 'clubs' => $clubs];
}

// A name as compared for duplicates: lower case, spaces trimmed and single.
function same_name_text(?string $text): string
{
    return mb_strtolower(trim((string)preg_replace('/\s+/u', ' ', (string)$text)));
}

function member_user(): string
{
    $p = profile();
    if (!$p || $p['role'] !== 'member' || !(int)$p['is_active']) deny('Member account required.');
    ensure_member_clubs_schema();
    current_member_ids();
    return $p['id'];
}

function member_club_functions(): array
{
    return [
        'current_member_ids' => fn($a) => current_member_ids(),
        'member_my_clubs' => function ($a) {
            $user = member_user(); $first = current_member_id();
            return [
                'clubs' => array_map(fn($r) => ['club_id' => (int)$r['club_id'], 'club_name' => $r['club_name'], 'member_id' => (int)$r['member_id'], 'member_no' => $r['member_no'],
                    'loft_name' => $r['loft_name'], 'is_on' => (bool)(int)$r['is_on'], 'is_first' => (int)$r['member_id'] === $first],
                    rows('SELECT l.club_id, c.name AS club_name, m.id AS member_id, m.member_no, m.loft_name, l.is_on FROM member_links l JOIN members m ON m.id = l.member_id JOIN clubs c ON c.id = l.club_id
                          WHERE l.user_id = ? ORDER BY m.id = ? DESC, c.name', [$user, $first])),
                'requests' => array_map(fn($r) => ['id' => (int)$r['id'], 'club_id' => (int)$r['club_id'], 'club_name' => $r['club_name'], 'status' => $r['status'], 'created_at' => format_value($r['created_at'], 'timestamptz'), 'claim_member_no' => $r['claim_member_no']],
                    rows("SELECT r.id, r.club_id, c.name AS club_name, r.status, r.created_at, cm.member_no AS claim_member_no FROM club_join_requests r JOIN clubs c ON c.id = r.club_id LEFT JOIN members cm ON cm.id = r.claim_member_id
                          WHERE r.user_id = ? AND (r.status = 'pending' OR r.decided_at > UTC_TIMESTAMP(6) - INTERVAL 30 DAY) ORDER BY r.created_at DESC", [$user])),
            ];
        },
        'member_join_club' => function ($a) {
            $user = member_user(); $club = (int)($a['p_club_id'] ?? 0); $loft = trim((string)($a['p_loft_name'] ?? '')); $msg = trim((string)($a['p_message'] ?? ''));
            if (!val('SELECT 1 FROM clubs WHERE id = ?', [$club])) fail('Choose a club.');
            if (val('SELECT 1 FROM member_links WHERE user_id = ? AND club_id = ?', [$user, $club])) fail('You are already a member of this club.');
            if (val("SELECT 1 FROM club_join_requests WHERE user_id = ? AND club_id = ? AND status = 'pending'", [$user, $club])) fail('Your request to this club is waiting for approval.');
            if (mb_strlen($loft) < 2) fail('Enter your loft name.');
            // "This is me": a record of that club with my name and no account of its own.
            $claim = isset($a['p_claim_member_id']) && $a['p_claim_member_id'] !== '' ? (int)$a['p_claim_member_id'] : null;
            if ($claim !== null && !array_filter(join_claim_candidates($club, $user), fn($m) => $m['id'] === $claim && !$m['has_account'])) {
                fail('That record cannot be chosen: it is not in this club with your name, or it already has an account.');
            }
            // A different loft: its location (empty = same loft as in the first club).
            $lat = $a['p_latitude'] ?? null; $lng = $a['p_longitude'] ?? null;
            if (($lat === null) !== ($lng === null) || ($lat !== null && (!is_numeric($lat) || !is_numeric($lng) || abs((float)$lat) > 90 || abs((float)$lng) > 180)))
                fail('Get the loft location again (latitude and longitude).');
            q('INSERT INTO club_join_requests (user_id, club_id, loft_name, message, latitude, longitude, claim_member_id) VALUES (?, ?, ?, ?, ?, ?, ?)',
                [$user, $club, mb_substr($loft, 0, 120), $msg === '' ? null : mb_substr($msg, 0, 500), $lat === null ? null : round((float)$lat, 7), $lng === null ? null : round((float)$lng, 7), $claim]);
            foreach (rows("SELECT id FROM app_profiles WHERE role = 'admin' AND club_id = ? AND is_active = 1", [$club]) as $admin) {
                push_queue($admin['id'], 'New member request', 'A member asks to join your club: ' . mb_substr($loft, 0, 60), 'pages/admin/members/index.html', "join-$user-$club");
            }
            return null;
        },
        'member_races_all' => fn($a) => member_races_all(member_user()),
        'member_results_all' => fn($a) => member_results_all(isset($a['p_race_date']) && $a['p_race_date'] !== '' ? (string)$a['p_race_date'] : null, result_filters($a)),
        'member_join_check' => function ($a) {
            $user = member_user(); ensure_member_clubs_schema();
            return ['matches' => join_claim_candidates((int)($a['p_club_id'] ?? 0), $user)];
        },
        'member_cancel_join' => function ($a) {
            q("DELETE FROM club_join_requests WHERE id = ? AND user_id = ? AND status = 'pending'", [(int)($a['p_request_id'] ?? 0), member_user()]);
            return null;
        },
        'member_set_club_on' => function ($a) {
            $user = member_user(); $club = (int)($a['p_club_id'] ?? 0);
            if (!val('SELECT 1 FROM member_links WHERE user_id = ? AND club_id = ?', [$user, $club])) fail('You are not a member of this club.');
            $on = array_key_exists('p_on', $a) && $a['p_on'] !== null && !$a['p_on'] ? 0 : 1;
            // At least one club stays On.
            if (!$on && !val('SELECT 1 FROM member_links WHERE user_id = ? AND club_id <> ? AND is_on = 1', [$user, $club])) fail('Keep at least one club On. Switch another club On first.');
            q('UPDATE member_links SET is_on = ? WHERE user_id = ? AND club_id = ?', [$on, $user, $club]);
            return null;
        },
        'admin_join_requests' => function ($a) {
            if (!is_app_admin()) deny('Club administrator account required.');
            ensure_member_clubs_schema();
            $club = current_club_id();
            $next = (int)val("SELECT COALESCE(MAX(CAST(member_no AS UNSIGNED)), 0) + 1 FROM members WHERE club_id = ? AND member_no REGEXP '^[0-9]{1,15}$'", [$club]);
            // Possible duplicates: members of this club with the same full name, or the same
            // loft name (capital letters and extra spaces ignored). Only a warning.
            // has_login: the member already belongs to an account (it cannot be merged into another one).
            $mine = rows('SELECT m.id, m.member_no, m.full_name, m.loft_name,
                                 (EXISTS (SELECT 1 FROM member_links l WHERE l.member_id = m.id) OR EXISTS (SELECT 1 FROM app_profiles p WHERE p.member_id = m.id)) AS has_login
                            FROM members m WHERE m.club_id = ? ORDER BY m.member_no, m.id', [$club]);
            $same = fn(string $col, ?string $text) => same_name_text($text) === '' ? [] : array_values(array_map(
                fn($m) => ['id' => (int)$m['id'], 'member_no' => $m['member_no'], 'full_name' => $m['full_name'], 'loft_name' => $m['loft_name'], 'has_login' => (bool)(int)$m['has_login']],
                array_filter($mine, fn($m) => same_name_text($m[$col]) === same_name_text($text))));
            return ['next_member_no' => $next, 'requests' => array_map(function ($r) use ($same, $club) {
                $names = $same('full_name', $r['full_name']); $lofts = $same('loft_name', $r['loft_name']);
                // "This is me": kept only while that record is still in the club without an account.
                $claim = $r['claim_member_id'] !== null && val('SELECT 1 FROM members WHERE id = ? AND club_id = ?', [(int)$r['claim_member_id'], $club])
                    && !member_has_account((int)$r['claim_member_id']) ? (int)$r['claim_member_id'] : null;
                return ['id' => (int)$r['id'], 'loft_name' => $r['loft_name'], 'message' => $r['message'], 'claim_member_id' => $claim,
                'name_matches' => $names, 'loft_matches' => $lofts, 'suggested_member_id' => $claim ?? join_suggested_member($names, $lofts),
                'created_at' => format_value($r['created_at'], 'timestamptz'), 'full_name' => $r['full_name'], 'phone' => $r['phone'], 'clubs' => $r['clubs'],
                'same_loft' => $r['latitude'] === null, 'latitude' => $r['lat'] === null ? null : (float)$r['lat'], 'longitude' => $r['lng'] === null ? null : (float)$r['lng']];
            },
                rows("SELECT r.id, r.loft_name, r.message, r.created_at, r.claim_member_id, pm.full_name, pm.phone, r.latitude, COALESCE(r.latitude, pm.latitude) AS lat, COALESCE(r.longitude, pm.longitude) AS lng,
                        (SELECT GROUP_CONCAT(c.name ORDER BY c.name SEPARATOR ', ') FROM member_links l JOIN clubs c ON c.id = l.club_id WHERE l.user_id = r.user_id) AS clubs
                      FROM club_join_requests r JOIN app_profiles p ON p.id = r.user_id LEFT JOIN members pm ON pm.id = p.member_id
                      WHERE r.club_id = ? AND r.status = 'pending' ORDER BY r.created_at", [$club]))];
        },
        'admin_decide_join_requests' => function ($a) {
            if (!is_app_admin()) deny('Club administrator account required.');
            ensure_member_clubs_schema();
            $club = current_club_id(); $ids = array_values(array_map('intval', (array)($a['p_ids'] ?? []))); $approve = !empty($a['p_approve']); $nos = array_values((array)($a['p_member_nos'] ?? []));
            // Per request: an existing member of this club to merge the account into (null: a new member).
            $links = array_values((array)($a['p_link_member_ids'] ?? []));
            // Merging into a member that has its own login moves it here and turns the old login off.
            $moveLogins = !empty($a['p_move_logins']);
            if (!$ids) fail('Select the requests first.');
            return transaction(function () use ($club, $ids, $approve, $nos, $links, $moveLogins) {
                $done = 0;
                foreach ($ids as $i => $id) {
                    $req = row("SELECT * FROM club_join_requests WHERE id = ? AND club_id = ? AND status = 'pending' FOR UPDATE", [$id, $club]);
                    if (!$req) continue;
                    if (!$approve) {
                        q("UPDATE club_join_requests SET status = 'declined', decided_at = UTC_TIMESTAMP(6), decided_by = ? WHERE id = ?", [uid(), $id]);
                        $done++; continue;
                    }
                    $link = isset($links[$i]) && $links[$i] !== null && $links[$i] !== '' ? (int)$links[$i] : null;
                    if ($link !== null) {
                        join_link_member($req, $link, (int)$club, $moveLogins);
                        $done++; continue;
                    }
                    $src = row('SELECT m.* FROM app_profiles p JOIN members m ON m.id = p.member_id WHERE p.id = ?', [$req['user_id']]) ?? [];
                    // No duplicates: the same full name and loft name is already a member of the
                    // club without a login, so the account is merged into that member instead.
                    $same = join_same_members((int)$club, $src['full_name'] ?? null, $req['loft_name']);
                    $free = array_values(array_filter($same, fn($m) => !(int)$m['has_login']));
                    if ($free) {
                        join_link_member($req, (int)$free[0]['id'], (int)$club);
                        $done++; continue;
                    }
                    // The same name and loft as a member with its own login: the admin chose a new
                    // member on purpose (the page warns), so a second member is made.
                    $no = trim((string)($nos[$i] ?? ''));
                    if ($no === '') fail('Give each member a Member ID.');
                    if (val('SELECT 1 FROM members WHERE club_id = ? AND member_no = ?', [$club, $no])) fail("Member ID $no is already used in your club.", '23505', 409);
                    q('INSERT INTO members (member_no, full_name, first_name, middle_name, last_name, loft_name, address, phone, latitude, longitude, club_id) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                        [$no, $src['full_name'] ?? $req['loft_name'], $src['first_name'] ?? null, $src['middle_name'] ?? null, $src['last_name'] ?? null, $req['loft_name'],
                         $src['address'] ?? null, $src['phone'] ?? null, $req['latitude'] ?? $src['latitude'] ?? 0, $req['longitude'] ?? $src['longitude'] ?? 0, $club]);
                    $member = (int)db()->lastInsertId();
                    q('INSERT IGNORE INTO member_links (user_id, club_id, member_id) VALUES (?, ?, ?)', [$req['user_id'], $club, $member]);
                    q("UPDATE club_join_requests SET status = 'approved', decided_at = UTC_TIMESTAMP(6), decided_by = ?, member_id = ? WHERE id = ?", [uid(), $member, $id]);
                    push_queue($req['user_id'], 'Welcome to ' . val('SELECT name FROM clubs WHERE id = ?', [$club]), 'You are now a member. Switch the club On or Off in Settings.', 'pages/member/settings/index.html', "joined-$member");
                    $done++;
                }
                return ['done' => $done];
            });
        },
    ];
}
