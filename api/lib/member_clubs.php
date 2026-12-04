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
    if (val("SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'club_join_requests'")) {
        // A different loft for the new club: its location (added later).
        if (!val("SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'club_join_requests' AND COLUMN_NAME = 'latitude'"))
            db()->exec('ALTER TABLE club_join_requests ADD COLUMN latitude DECIMAL(10,7) NULL, ADD COLUMN longitude DECIMAL(10,7) NULL');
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

// A name as compared for duplicates: lower case, spaces trimmed and single.
function same_name_text(?string $text): string
{
    return mb_strtolower(trim((string)preg_replace('/\s+/u', ' ', (string)$text)));
}

// The member of this club that a join request is the same person as: same full name
// AND same loft name (capital letters and extra spaces ignored). Approving such a
// request joins the account to that member; no second member is made. Returns
// ['member' => row, 'taken' => bool (it already has a login)], 'many' when several
// members match, or null when none does.
function join_merge_target(int $club, ?string $fullName, ?string $loft)
{
    $name = same_name_text($fullName); $loftText = same_name_text($loft);
    if ($name === '' || $loftText === '') return null;
    $found = array_values(array_filter(rows('SELECT id, member_no, full_name, loft_name FROM members WHERE club_id = ?', [$club]),
        fn($m) => same_name_text($m['full_name']) === $name && same_name_text($m['loft_name']) === $loftText));
    if (!$found) return null;
    if (count($found) > 1) return 'many';
    $m = $found[0];
    $taken = (bool)val("SELECT 1 FROM member_links WHERE member_id = ? UNION SELECT 1 FROM app_profiles WHERE member_id = ? AND role = 'member' LIMIT 1", [(int)$m['id'], (int)$m['id']]);
    return ['member' => $m, 'taken' => $taken];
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
                'requests' => array_map(fn($r) => ['id' => (int)$r['id'], 'club_id' => (int)$r['club_id'], 'club_name' => $r['club_name'], 'status' => $r['status'], 'created_at' => format_value($r['created_at'], 'timestamptz')],
                    rows("SELECT r.id, r.club_id, c.name AS club_name, r.status, r.created_at FROM club_join_requests r JOIN clubs c ON c.id = r.club_id
                          WHERE r.user_id = ? AND (r.status = 'pending' OR r.decided_at > UTC_TIMESTAMP(6) - INTERVAL 30 DAY) ORDER BY r.created_at DESC", [$user])),
            ];
        },
        'member_join_club' => function ($a) {
            $user = member_user(); $club = (int)($a['p_club_id'] ?? 0); $loft = trim((string)($a['p_loft_name'] ?? '')); $msg = trim((string)($a['p_message'] ?? ''));
            if (!val('SELECT 1 FROM clubs WHERE id = ?', [$club])) fail('Choose a club.');
            if (val('SELECT 1 FROM member_links WHERE user_id = ? AND club_id = ?', [$user, $club])) fail('You are already a member of this club.');
            if (val("SELECT 1 FROM club_join_requests WHERE user_id = ? AND club_id = ? AND status = 'pending'", [$user, $club])) fail('Your request to this club is waiting for approval.');
            if (mb_strlen($loft) < 2) fail('Enter your loft name.');
            // A different loft: its location (empty = same loft as in the first club).
            $lat = $a['p_latitude'] ?? null; $lng = $a['p_longitude'] ?? null;
            if (($lat === null) !== ($lng === null) || ($lat !== null && (!is_numeric($lat) || !is_numeric($lng) || abs((float)$lat) > 90 || abs((float)$lng) > 180)))
                fail('Get the loft location again (latitude and longitude).');
            q('INSERT INTO club_join_requests (user_id, club_id, loft_name, message, latitude, longitude) VALUES (?, ?, ?, ?, ?, ?)',
                [$user, $club, mb_substr($loft, 0, 120), $msg === '' ? null : mb_substr($msg, 0, 500), $lat === null ? null : round((float)$lat, 7), $lng === null ? null : round((float)$lng, 7)]);
            foreach (rows("SELECT id FROM app_profiles WHERE role = 'admin' AND club_id = ? AND is_active = 1", [$club]) as $admin) {
                push_queue($admin['id'], 'New member request', 'A member asks to join your club: ' . mb_substr($loft, 0, 60), 'pages/admin/members/index.html', "join-$user-$club");
            }
            return null;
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
            // loft name (capital letters and extra spaces ignored). Both the same: the request
            // is joined to that member when approved (merge_into), not made a second member.
            $mine = rows('SELECT id, member_no, full_name, loft_name FROM members WHERE club_id = ? ORDER BY member_no, id', [$club]);
            $same = fn(string $col, ?string $text) => same_name_text($text) === '' ? [] : array_values(array_map(
                fn($m) => ['id' => (int)$m['id'], 'member_no' => $m['member_no'], 'full_name' => $m['full_name'], 'loft_name' => $m['loft_name']],
                array_filter($mine, fn($m) => same_name_text($m[$col]) === same_name_text($text))));
            $merge = function ($r) use ($club) {
                $t = join_merge_target($club, $r['full_name'], $r['loft_name']);
                if ($t === null) return null;
                if ($t === 'many') return ['status' => 'many'];
                return ['status' => $t['taken'] ? 'taken' : 'ok', 'id' => (int)$t['member']['id'], 'member_no' => $t['member']['member_no'],
                    'full_name' => $t['member']['full_name'], 'loft_name' => $t['member']['loft_name']];
            };
            return ['next_member_no' => $next, 'requests' => array_map(fn($r) => ['id' => (int)$r['id'], 'loft_name' => $r['loft_name'], 'message' => $r['message'],
                'name_matches' => $same('full_name', $r['full_name']), 'loft_matches' => $same('loft_name', $r['loft_name']), 'merge_into' => $merge($r),
                'created_at' => format_value($r['created_at'], 'timestamptz'), 'full_name' => $r['full_name'], 'phone' => $r['phone'], 'clubs' => $r['clubs'],
                'same_loft' => $r['latitude'] === null, 'latitude' => $r['lat'] === null ? null : (float)$r['lat'], 'longitude' => $r['lng'] === null ? null : (float)$r['lng']],
                rows("SELECT r.id, r.loft_name, r.message, r.created_at, pm.full_name, pm.phone, r.latitude, COALESCE(r.latitude, pm.latitude) AS lat, COALESCE(r.longitude, pm.longitude) AS lng,
                        (SELECT GROUP_CONCAT(c.name ORDER BY c.name SEPARATOR ', ') FROM member_links l JOIN clubs c ON c.id = l.club_id WHERE l.user_id = r.user_id) AS clubs
                      FROM club_join_requests r JOIN app_profiles p ON p.id = r.user_id LEFT JOIN members pm ON pm.id = p.member_id
                      WHERE r.club_id = ? AND r.status = 'pending' ORDER BY r.created_at", [$club]))];
        },
        'admin_decide_join_requests' => function ($a) {
            if (!is_app_admin()) deny('Club administrator account required.');
            ensure_member_clubs_schema();
            $club = current_club_id(); $ids = array_values(array_map('intval', (array)($a['p_ids'] ?? []))); $approve = !empty($a['p_approve']); $nos = array_values((array)($a['p_member_nos'] ?? []));
            if (!$ids) fail('Select the requests first.');
            return transaction(function () use ($club, $ids, $approve, $nos) {
                $done = 0;
                foreach ($ids as $i => $id) {
                    $req = row("SELECT * FROM club_join_requests WHERE id = ? AND club_id = ? AND status = 'pending' FOR UPDATE", [$id, $club]);
                    if (!$req) continue;
                    if (!$approve) {
                        q("UPDATE club_join_requests SET status = 'declined', decided_at = UTC_TIMESTAMP(6), decided_by = ? WHERE id = ?", [uid(), $id]);
                        $done++; continue;
                    }
                    $src = row('SELECT m.* FROM app_profiles p JOIN members m ON m.id = p.member_id WHERE p.id = ?', [$req['user_id']]) ?? [];
                    // Already in the club under the same full name and loft name: join the
                    // account to that member (keeps its Member ID, birds and results).
                    $target = join_merge_target($club, $src['full_name'] ?? null, $req['loft_name']);
                    if ($target === 'many') fail('Several members of your club have the name ' . ($src['full_name'] ?? '') . ' and loft ' . $req['loft_name'] . '. Remove the duplicates first, then approve.', '23505', 409);
                    if ($target !== null) {
                        $m = $target['member'];
                        if ($target['taken']) fail("{$m['full_name']} (Member ID {$m['member_no']}, {$m['loft_name']}) is already in your club with another login. Decline this request, or delete that member first.", '23505', 409);
                        $member = (int)$m['id'];
                        q('INSERT INTO member_links (user_id, club_id, member_id) VALUES (?, ?, ?)', [$req['user_id'], $club, $member]);
                        q("UPDATE club_join_requests SET status = 'approved', decided_at = UTC_TIMESTAMP(6), decided_by = ?, member_id = ? WHERE id = ?", [uid(), $member, $id]);
                        push_queue($req['user_id'], 'Welcome to ' . val('SELECT name FROM clubs WHERE id = ?', [$club]), "You are now a member (Member ID {$m['member_no']}). Switch the club On or Off in Settings.", 'pages/member/settings/index.html', "joined-$member");
                        $done++; continue;
                    }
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
