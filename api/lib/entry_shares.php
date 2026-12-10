<?php
// Shared entries ("Also join"): a club enters a bird once and sends the entry to the
// same person's record in another club, for one of that club's races. The other club
// accepts it (the entry is made there with the same ring and sticker, and that club
// pays for the bird) or declines it with a reason. One scan of the sticker then clocks
// the bird in both races. A pending send follows changes to the ring and sticker, is
// cancelled when the entry is deleted, and lapses when the other race is released or
// closed. A club can switch receiving off (Club settings).
declare(strict_types=1);

const ENTRY_SHARES_TABLE = "CREATE TABLE IF NOT EXISTS entry_shares (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  from_club_id BIGINT NOT NULL,
  from_entry_id BIGINT NULL,
  from_race_name VARCHAR(160) NULL,
  to_club_id BIGINT NOT NULL,
  to_race_id BIGINT NOT NULL,
  to_member_id BIGINT NOT NULL,
  to_entry_id BIGINT NULL,
  pigeon_ring VARCHAR(80) NULL,
  barcode VARCHAR(40) NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'pending',
  reason VARCHAR(300) NULL,
  created_by CHAR(36) NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  decided_by CHAR(36) NULL,
  decided_at DATETIME(6) NULL,
  KEY entry_shares_to (to_club_id, status, created_at),
  KEY entry_shares_from (from_club_id, from_entry_id),
  KEY entry_shares_race (to_race_id),
  CONSTRAINT entry_shares_status_ok CHECK (status IN ('pending', 'accepted', 'declined', 'cancelled', 'expired'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci";

function ensure_entry_shares_schema(): void
{
    static $done = false;
    if ($done) return;
    $done = true;
    if (schema_ready()) return;   // checked once per code version (schema.php)
    if (!val("SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'clubs' AND COLUMN_NAME = 'accept_shared_entries'")) {
        db()->exec('ALTER TABLE clubs ADD COLUMN accept_shared_entries TINYINT(1) NOT NULL DEFAULT 1');
    }
    db()->exec(ENTRY_SHARES_TABLE);
}

function entry_share_club(): int
{
    if (!can_manage_club_data() || current_club_id() === null) deny('Club administrator or staff account required.');
    ensure_entry_shares_schema();
    return (int)current_club_id();
}

// Pending sends whose race was released or closed: lapsed.
function entry_shares_expire(): void
{
    q("UPDATE entry_shares s JOIN races r ON r.id = s.to_race_id SET s.status = 'expired', s.decided_at = UTC_TIMESTAMP(6)
        WHERE s.status = 'pending' AND (r.status = 'closed' OR (r.release_at_utc IS NOT NULL AND r.release_at_utc <= UTC_TIMESTAMP(6)))");
}

function entry_share_notify(array $users, string $title, string $body, string $url, string $tag): void
{
    foreach ($users as $u) {
        try { push_queue((string)$u, $title, $body, $url, $tag); } catch (Throwable $e) { error_log('Shared entry notification not sent: ' . $e->getMessage()); }
    }
}
function entry_share_team(int $club): array
{
    return array_column(rows("SELECT id FROM app_profiles WHERE role IN ('admin', 'staff') AND is_active = 1 AND club_id = ?", [$club]), 'id');
}

// The clubs and races a member's bird can also join: the same person's records in
// other clubs that receive shared entries, and their races not released or closed.
function entry_share_targets(int $club, int $memberId): array
{
    if (!val('SELECT 1 FROM members WHERE id = ? AND club_id = ?', [$memberId, $club])) fail('Choose a member of this club.');
    $others = array_values(array_filter(same_person_member_ids($memberId), fn($m) => $m !== $memberId));
    if (!$others) return [];
    $in = implode(',', array_map('intval', $others));
    $recs = rows("SELECT m.id AS member_id, m.member_no, m.club_id, c.name AS club_name FROM members m JOIN clubs c ON c.id = m.club_id
                   WHERE m.id IN ($in) AND m.club_id <> ? AND c.accept_shared_entries = 1 ORDER BY c.name", [$club]);
    $out = [];
    foreach ($recs as $r) {
        $races = rows("SELECT id, name, release_location, status, release_at_utc FROM races
                        WHERE club_id = ? AND status IN ('draft', 'open') AND (release_at_utc IS NULL OR release_at_utc > UTC_TIMESTAMP(6))
                        ORDER BY COALESCE(release_at_utc, '9999-12-31') ASC, id DESC LIMIT 50", [$r['club_id']]);
        if (!$races) continue;
        $out[] = ['club_id' => (int)$r['club_id'], 'club_name' => $r['club_name'], 'member_id' => (int)$r['member_id'], 'member_no' => $r['member_no'],
            'races' => array_map(fn($x) => ['id' => (int)$x['id'], 'name' => $x['name'], 'release_location' => $x['release_location'], 'status' => $x['status'],
                'release_at_utc' => format_value($x['release_at_utc'], 'timestamp')], $races)];
    }
    return $out;
}

// Send an entry of this club to these races of other clubs: the races given are the
// whole list (a pending send to a race left out is cancelled). Accepted, declined and
// lapsed sends stay as they are.
function entry_share_send(int $club, int $entryId, array $raceIds): array
{
    entry_shares_expire();
    $e = row('SELECT e.*, r.club_id AS race_club, r.name AS race_name FROM race_entries e JOIN races r ON r.id = e.race_id WHERE e.id = ? FOR UPDATE', [$entryId]);
    if (!$e || (int)$e['race_club'] !== $club) fail('That entry is not in your club.');
    $raceIds = array_values(array_unique(array_filter(array_map('intval', $raceIds), fn($i) => $i > 0)));
    if ($raceIds && trim((string)$e['barcode']) === '') fail('Add the sticker first: a shared entry is clocked by its sticker in both clubs.');
    $targets = entry_share_targets($club, (int)$e['member_id']);
    $byRace = [];
    foreach ($targets as $t) foreach ($t['races'] as $r) $byRace[$r['id']] = $t + ['race' => $r];
    $sent = 0; $kept = 0;
    foreach ($raceIds as $raceId) {
        $t = $byRace[$raceId] ?? null;
        if (!$t) fail('That race cannot be joined: the member is not in that club, the club does not take shared entries, or the race is released or closed.');
        $have = row("SELECT id, status FROM entry_shares WHERE from_entry_id = ? AND to_race_id = ? AND status IN ('pending', 'accepted') LIMIT 1", [$entryId, $raceId]);
        if ($have) { $kept++; continue; }
        if (val('SELECT 1 FROM race_entries WHERE race_id = ? AND barcode = ?', [$raceId, $e['barcode']])) {
            fail("Sticker {$e['barcode']} is already entered in {$t['race']['name']} ({$t['club_name']}).");
        }
        q('INSERT INTO entry_shares (from_club_id, from_entry_id, from_race_name, to_club_id, to_race_id, to_member_id, pigeon_ring, barcode, created_by) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [$club, $entryId, $e['race_name'], $t['club_id'], $raceId, $t['member_id'], $e['pigeon_ring'], $e['barcode'], uid()]);
        $id = (int)db()->lastInsertId();
        $from = val('SELECT name FROM clubs WHERE id = ?', [$club]);
        entry_share_notify(entry_share_team($t['club_id']), 'Shared entry: ' . ($e['pigeon_ring'] ?: 'a pigeon'),
            "$from sent {$e['pigeon_ring']} (sticker {$e['barcode']}) for {$t['race']['name']}. Accept or decline it on Shared entries.",
            'pages/admin/shared-entries/index.html', "entry-share-$id");
        $sent++;
    }
    $left = $raceIds ? ' AND to_race_id NOT IN (' . implode(',', $raceIds) . ')' : '';
    $cancelled = q("UPDATE entry_shares SET status = 'cancelled', decided_at = UTC_TIMESTAMP(6), decided_by = ? WHERE from_entry_id = ? AND status = 'pending'$left", [uid(), $entryId])->rowCount();
    return ['sent' => $sent, 'kept' => $kept, 'cancelled' => $cancelled, 'shares' => entry_shares_of_entries($club, [$entryId])];
}

// The sends of these entries (for the Race entries list of the sending club).
function entry_shares_of_entries(int $club, array $entryIds): array
{
    $ids = array_values(array_filter(array_map('intval', $entryIds), fn($i) => $i > 0));
    if (!$ids) return [];
    $list = rows('SELECT s.id, s.from_entry_id, s.status, s.reason, s.to_race_id, s.created_at, s.decided_at, r.name AS race_name, c.name AS club_name
                    FROM entry_shares s JOIN races r ON r.id = s.to_race_id JOIN clubs c ON c.id = s.to_club_id
                   WHERE s.from_club_id = ? AND s.from_entry_id IN (' . implode(',', $ids) . ") AND s.status <> 'cancelled' ORDER BY s.id", [$club]);
    return array_map(fn($s) => ['id' => (int)$s['id'], 'entry_id' => (int)$s['from_entry_id'], 'status' => $s['status'], 'reason' => $s['reason'],
        'race_id' => (int)$s['to_race_id'], 'race_name' => $s['race_name'], 'club_name' => $s['club_name'],
        'created_at' => format_value($s['created_at'], 'timestamptz'), 'decided_at' => format_value($s['decided_at'], 'timestamptz')], $list);
}

// The receiving club's list: sends to this club, by status.
function entry_shares_inbox(int $club, string $status): array
{
    if (!in_array($status, ['pending', 'accepted', 'declined', 'expired', 'all'], true)) fail('Choose Pending, Accepted, Declined or Lapsed.');
    entry_shares_expire();
    $where = "s.to_club_id = ? AND s.status <> 'cancelled'"; $args = [$club];
    if ($status !== 'all') { $where .= ' AND s.status = ?'; $args[] = $status; }
    $list = rows("SELECT s.*, r.name AS race_name, r.release_location, r.release_at_utc, r.requires_bonding, fc.name AS from_club_name,
                         m.member_no, m.full_name, m.loft_name, p.username AS decided_by_name, cp.username AS created_by_name,
                         (SELECT g.id FROM pigeons g WHERE g.member_id = s.to_member_id AND g.club_id = s.to_club_id AND g.ring_number = s.pigeon_ring AND g.status = 'active' LIMIT 1) AS bird_id
                    FROM entry_shares s JOIN races r ON r.id = s.to_race_id JOIN clubs fc ON fc.id = s.from_club_id JOIN members m ON m.id = s.to_member_id
                    LEFT JOIN app_profiles p ON p.id = s.decided_by LEFT JOIN app_profiles cp ON cp.id = s.created_by
                   WHERE $where ORDER BY s.status = 'pending' DESC, s.created_at DESC LIMIT 500", $args);
    $rows = array_map(fn($s) => ['id' => (int)$s['id'], 'status' => $s['status'], 'reason' => $s['reason'],
        'from_club' => $s['from_club_name'], 'from_race' => $s['from_race_name'], 'sent_by' => $s['created_by_name'],
        'pigeon_ring' => $s['pigeon_ring'], 'barcode' => $s['barcode'],
        'member_id' => (int)$s['to_member_id'], 'member_no' => $s['member_no'], 'member_name' => $s['full_name'], 'loft_name' => $s['loft_name'],
        'race_id' => (int)$s['to_race_id'], 'race_name' => $s['race_name'], 'release_location' => $s['release_location'],
        'release_at_utc' => format_value($s['release_at_utc'], 'timestamp'),
        'needs_bird' => (bool)(int)$s['requires_bonding'], 'bird_found' => $s['bird_id'] !== null, 'entry_id' => $s['to_entry_id'] === null ? null : (int)$s['to_entry_id'],
        'created_at' => format_value($s['created_at'], 'timestamptz'), 'decided_at' => format_value($s['decided_at'], 'timestamptz'), 'decided_by' => $s['decided_by_name']], $list);
    $counts = ['pending' => 0, 'accepted' => 0, 'declined' => 0, 'expired' => 0];
    foreach (rows("SELECT status, COUNT(*) AS n FROM entry_shares WHERE to_club_id = ? AND status <> 'cancelled' GROUP BY status", [$club]) as $c) $counts[$c['status']] = (int)$c['n'];
    return ['accept' => (bool)(int)val('SELECT accept_shared_entries FROM clubs WHERE id = ?', [$club]), 'counts' => $counts, 'rows' => $rows];
}

// Accept: the entry is made in this club's race (the club's own rules and price per bird
// apply); a race of bonded birds takes the member's active bird with the same ring.
function entry_share_accept_one(array $s): int
{
    $race = row('SELECT * FROM races WHERE id = ?', [$s['to_race_id']]);
    if (!$race || $race['status'] === 'closed' || ($race['release_at_utc'] !== null && strtotime($race['release_at_utc'] . ' UTC') <= time())) {
        fail("{$s['pigeon_ring']}: {$race['name']} is released or closed, so it can no longer be joined.");
    }
    if (val('SELECT 1 FROM race_entries WHERE race_id = ? AND barcode = ?', [$s['to_race_id'], $s['barcode']])) {
        fail("{$s['pigeon_ring']}: sticker {$s['barcode']} is already entered in {$race['name']}.");
    }
    $values = ['race_id' => (int)$s['to_race_id'], 'member_id' => (int)$s['to_member_id'], 'barcode' => $s['barcode']];
    if ((int)$race['requires_bonding'] === 1) {
        $bird = val("SELECT id FROM pigeons WHERE member_id = ? AND club_id = ? AND ring_number = ? AND status = 'active' LIMIT 1", [$s['to_member_id'], $s['to_club_id'], $s['pigeon_ring']]);
        if (!$bird) fail("{$s['pigeon_ring']}: {$race['name']} takes bonded birds only. Bond {$s['pigeon_ring']} to this member on Bird bonding first, then accept.");
        $values['pigeon_id'] = (int)$bird;
    } else {
        $values['pigeon_id'] = null;
        $values['pigeon_ring'] = $s['pigeon_ring'];
    }
    // The same steps as saving an entry on Race entries.
    $new = insert_defaults('race_entries', $values);
    $new = before_write('race_entries', 'insert', $new, null, array_keys($new));
    $id = insert_row('race_entries', $new);
    after_write('race_entries', 'insert', row('SELECT * FROM race_entries WHERE id = ?', [$id]), null);
    return (int)$id;
}

function entry_shares_decide(int $club, array $ids, bool $accept, string $reason): array
{
    $ids = array_values(array_unique(array_filter(array_map('intval', $ids), fn($i) => $i > 0)));
    if (!$ids) fail('Choose a shared entry.');
    $reason = trim($reason);
    if (!$accept && $reason === '') fail('Write the reason (the sending club sees it).');
    entry_shares_expire();
    return transaction(function () use ($club, $ids, $accept, $reason) {
        $done = 0; $now = now_utc(); $skipped = [];
        foreach ($ids as $id) {
            $s = row("SELECT * FROM entry_shares WHERE id = ? AND to_club_id = ? AND status = 'pending' FOR UPDATE", [$id, $club]);
            if (!$s) continue;
            $entryId = null;
            if ($accept) {
                // Several at once: one that cannot be entered is left waiting, the rest go on.
                db()->exec('SAVEPOINT entry_share');
                try {
                    $entryId = entry_share_accept_one($s);
                    db()->exec('RELEASE SAVEPOINT entry_share');
                } catch (Throwable $e) {
                    db()->exec('ROLLBACK TO SAVEPOINT entry_share');
                    if (count($ids) === 1) throw $e;
                    $skipped[] = $e->getMessage();
                    continue;
                }
            }
            q('UPDATE entry_shares SET status = ?, to_entry_id = ?, decided_by = ?, decided_at = ?, reason = ? WHERE id = ?',
                [$accept ? 'accepted' : 'declined', $entryId, uid(), $now, $accept ? null : mb_substr($reason, 0, 300), $id]);
            $race = val('SELECT name FROM races WHERE id = ?', [$s['to_race_id']]);
            $here = val('SELECT name FROM clubs WHERE id = ?', [$club]);
            entry_share_notify(entry_share_team((int)$s['from_club_id']), ($accept ? 'Shared entry accepted: ' : 'Shared entry declined: ') . $s['pigeon_ring'],
                $accept ? "$here entered {$s['pigeon_ring']} in $race." : "$here: $reason", 'pages/admin/entries/index.html', "entry-share-$id");
            if ($accept) {
                entry_share_notify(clock_push_members((int)$s['to_member_id']), "{$s['pigeon_ring']} also entered in $here",
                    "$race ($here). One scan of the sticker clocks it in both races.", 'pages/member/dashboard/index.html', "entry-share-$id");
            }
            $done++;
        }
        if (!$done) fail($skipped ? implode(' ', $skipped) : 'Nothing to change: already decided, lapsed, or not sent to your club.');
        return ['changed' => $done, 'status' => $accept ? 'accepted' : 'declined', 'skipped' => $skipped];
    });
}

// The sending club changed or deleted an entry: pending sends follow it; the receiving
// club hears about changes to an entry it already accepted.
function entry_shares_after_entry_write(string $op, ?array $new, ?array $old): void
{
    try {
        $id = (int)($old['id'] ?? 0);
        if (!$id || !val('SELECT 1 FROM entry_shares WHERE from_entry_id = ? LIMIT 1', [$id])) return;
        if ($op === 'delete') {
            q("UPDATE entry_shares SET status = 'cancelled', decided_at = UTC_TIMESTAMP(6) WHERE from_entry_id = ? AND status = 'pending'", [$id]);
            return;
        }
        if ((string)$new['pigeon_ring'] === (string)$old['pigeon_ring'] && (string)$new['barcode'] === (string)$old['barcode']) return;
        if (trim((string)$new['barcode']) === '') {
            q("UPDATE entry_shares SET status = 'cancelled', decided_at = UTC_TIMESTAMP(6) WHERE from_entry_id = ? AND status = 'pending'", [$id]);
        } else {
            q("UPDATE entry_shares SET pigeon_ring = ?, barcode = ? WHERE from_entry_id = ? AND status = 'pending'", [$new['pigeon_ring'], $new['barcode'], $id]);
        }
        foreach (rows("SELECT s.id, s.to_club_id, r.name FROM entry_shares s JOIN races r ON r.id = s.to_race_id WHERE s.from_entry_id = ? AND s.status = 'accepted'", [$id]) as $s) {
            $from = val('SELECT name FROM clubs WHERE id = ?', [$old['race_club'] ?? val('SELECT club_id FROM races WHERE id = ?', [$old['race_id']])]);
            entry_share_notify(entry_share_team((int)$s['to_club_id']), 'Shared entry changed: ' . $old['pigeon_ring'],
                "$from changed it to ring {$new['pigeon_ring']}, sticker {$new['barcode']}. Your entry in {$s['name']} was not changed: update it on Race entries if needed.",
                'pages/admin/entries/index.html', "entry-share-change-{$s['id']}");
        }
    } catch (Throwable $e) {
        error_log('Shared entries not updated: ' . $e->getMessage());
    }
}

function entry_share_functions(): array
{
    return [
        'admin_entry_share_targets' => fn($a) => entry_share_targets(entry_share_club(), (int)($a['p_member_id'] ?? 0)),
        'admin_entry_share_send' => function ($a) {
            $club = entry_share_club();
            return transaction(fn() => entry_share_send($club, (int)($a['p_entry_id'] ?? 0), is_array($a['p_race_ids'] ?? null) ? $a['p_race_ids'] : []));
        },
        'admin_entry_shares_sent' => function ($a) {
            $club = entry_share_club();
            entry_shares_expire();
            $ids = is_array($a['p_entry_ids'] ?? null) ? $a['p_entry_ids'] : [];
            if (!$ids && !empty($a['p_race_id'])) {
                $ids = array_column(rows('SELECT id FROM race_entries WHERE race_id = ?', [(int)$a['p_race_id']]), 'id');
            }
            return entry_shares_of_entries($club, $ids);
        },
        'admin_entry_shares_list' => fn($a) => entry_shares_inbox(entry_share_club(), (string)($a['p_status'] ?? 'pending')),
        'admin_entry_shares_decide' => fn($a) => entry_shares_decide(entry_share_club(), is_array($a['p_ids'] ?? null) ? $a['p_ids'] : [$a['p_ids'] ?? 0],
            !empty($a['p_accept']) && $a['p_accept'] !== 'false', (string)($a['p_reason'] ?? '')),
        'admin_entry_shares_waiting' => function ($a) {
            $club = entry_share_club();
            entry_shares_expire();
            return (int)val("SELECT COUNT(*) FROM entry_shares WHERE to_club_id = ? AND status = 'pending'", [$club]);
        },
        'admin_set_shared_entries' => function ($a) {
            $club = entry_share_club();
            if (!is_app_admin()) deny('Only the club administrator can change the club settings.');
            $on = !empty($a['p_on']) && $a['p_on'] !== 'false';
            q('UPDATE clubs SET accept_shared_entries = ? WHERE id = ?', [$on ? 1 : 0, $club]);
            return ['accept' => $on];
        },
    ];
}
