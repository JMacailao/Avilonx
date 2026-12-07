<?php
// Check sticker: a member's sticker code that matches no sticker registered to them
// can still be saved for one of their birds, at the time of that first send. The bird
// shows in the results with a "Check sticker" tag until the club checks it on the
// admin Check sticker page: Accept (a normal clocking, the tag goes away) or Reject
// (the bird leaves the results). One save per bird per race, and a bird the club
// rejected cannot be clocked again in that race.
declare(strict_types=1);

const CHECK_STICKER_TABLE = "CREATE TABLE IF NOT EXISTS sticker_checks (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  club_id BIGINT NOT NULL,
  race_id BIGINT NOT NULL,
  race_entry_id BIGINT NOT NULL,
  clock_event_id BIGINT NULL,
  member_id BIGINT NOT NULL,
  user_id CHAR(36) NULL,
  log_id BIGINT NULL,
  code VARCHAR(120) NOT NULL,
  sent_at DATETIME(6) NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'waiting',
  decided_by CHAR(36) NULL,
  decided_at DATETIME(6) NULL,
  reason VARCHAR(300) NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  UNIQUE KEY sticker_checks_one_per_entry (race_entry_id),
  UNIQUE KEY sticker_checks_one_per_send (log_id),
  KEY sticker_checks_club_status (club_id, status, sent_at),
  CONSTRAINT sticker_checks_status_ok CHECK (status IN ('waiting', 'accepted', 'rejected'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci";
const CHECK_STICKER_COLUMNS = [
    ['clubs', 'allow_check_sticker', 'TINYINT(1) NOT NULL DEFAULT 1'],
    // The clock log: 'offered' (a wrong code that can be saved), then waiting / accepted / rejected.
    ['member_sticker_log', 'check_status', 'VARCHAR(10) NULL'],
    ['member_sticker_log', 'check_id', 'BIGINT NULL'],
];
const CHECK_STICKER_MINUTES = 15;   // how long a wrong code can still be saved

function ensure_check_sticker_schema(): void
{
    static $done = false;
    if ($done) return;
    $done = true;
    if (schema_ready()) return;   // checked once per code version (schema.php)
    ensure_credits_schema();      // member_sticker_log
    $have = array_column(rows("SELECT CONCAT(TABLE_NAME, '.', COLUMN_NAME) AS c FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE()
                                AND ((TABLE_NAME = 'clubs' AND COLUMN_NAME = 'allow_check_sticker') OR (TABLE_NAME = 'member_sticker_log' AND COLUMN_NAME IN ('check_status', 'check_id')))"), 'c');
    foreach (CHECK_STICKER_COLUMNS as [$table, $col, $type]) if (!in_array("$table.$col", $have, true)) db()->exec("ALTER TABLE `$table` ADD COLUMN `$col` $type");
    db()->exec(CHECK_STICKER_TABLE);
}

// The Check sticker save of a race entry, if any (before the table exists: none).
function check_sticker_of_entry(int $entryId): ?array
{
    try { return row('SELECT * FROM sticker_checks WHERE race_entry_id = ?', [$entryId]); } catch (Throwable $e) { return null; }
}

// The member's birds that can be saved with Check sticker for a send at $sentAt:
// entered in an open race released before that time, in a club switched On that
// allows it, not clocked and never saved with Check sticker. $raceId 0 = any race.
function check_sticker_birds(string $sentAt, int $raceId = 0, int $entryId = 0): array
{
    $on = current_member_ids();
    if (!$on) return [];
    $in = implode(',', array_map('intval', $on));
    return rows("SELECT e.id AS entry_id, e.pigeon_ring, e.race_id, r.name AS race_name, c.name AS club_name, r.club_id
                   FROM race_entries e JOIN races r ON r.id = e.race_id JOIN clubs c ON c.id = r.club_id
                  WHERE e.member_id IN ($in) AND r.status = 'open' AND r.release_at_utc IS NOT NULL AND r.release_at_utc < ? AND c.allow_check_sticker = 1
                    AND NOT EXISTS (SELECT 1 FROM clock_events k WHERE k.race_entry_id = e.id)
                    AND NOT EXISTS (SELECT 1 FROM sticker_checks s WHERE s.race_entry_id = e.id)"
                 . ($raceId > 0 ? ' AND e.race_id = ' . $raceId : '') . ($entryId > 0 ? ' AND e.id = ' . $entryId : '') . '
                  ORDER BY r.release_at_utc DESC, r.id DESC, e.pigeon_ring, e.id LIMIT 300', [$sentAt]);
}

// After a sticker code matched nothing: the birds it can be saved for (none: no offer).
function check_sticker_offer(int $logId, int $raceId): ?array
{
    try {
        ensure_check_sticker_schema();
        $log = row('SELECT id, created_at FROM member_sticker_log WHERE id = ? AND user_id = ?', [$logId, uid()]);
        if (!$log) return null;
        $birds = check_sticker_birds($log['created_at'], $raceId);
        if (!$birds) return null;
        q("UPDATE member_sticker_log SET check_status = 'offered' WHERE id = ?", [$logId]);
        return ['log_id' => $logId, 'minutes' => CHECK_STICKER_MINUTES, 'birds' => array_map(fn($b) => [
            'entry_id' => (int)$b['entry_id'], 'pigeon_ring' => $b['pigeon_ring'], 'race_id' => (int)$b['race_id'], 'race' => $b['race_name'], 'club_name' => $b['club_name']], $birds)];
    } catch (Throwable $e) {
        error_log('Check sticker offer not made: ' . $e->getMessage());   // never stops the answer
        return null;
    }
}

// The member saves a wrong code for one bird: clocked at the time of the send, tagged Check sticker.
function member_check_sticker_save(int $logId, int $entryId): array
{
    member_user();
    ensure_check_sticker_schema();
    $log = row("SELECT * FROM member_sticker_log WHERE id = ? AND user_id = ? AND method = 'sticker' FOR UPDATE", [$logId, uid()]);
    if (!$log || $log['check_status'] !== 'offered') fail('This code cannot be saved with Check sticker (it was already used, or it was not a wrong code). Send the code again.');
    if ((int)val('SELECT TIMESTAMPDIFF(SECOND, ?, UTC_TIMESTAMP(6))', [$log['created_at']]) > CHECK_STICKER_MINUTES * 60) {
        fail('More than ' . CHECK_STICKER_MINUTES . ' minutes since this code was sent. Send the code again.');
    }
    $bird = check_sticker_birds($log['created_at'], 0, $entryId)[0] ?? null;
    if (!$bird) fail('This bird cannot be saved with Check sticker: it is already clocked or saved once, or its race is not open.');
    $entry = row('SELECT * FROM race_entries WHERE id = ? FOR UPDATE', [$entryId]);
    $clock = new_clock($entry, $log['created_at'], 'barcode', 'server', false);
    q('INSERT INTO sticker_checks (club_id, race_id, race_entry_id, clock_event_id, member_id, user_id, log_id, code, sent_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [$bird['club_id'], $bird['race_id'], $entryId, $clock['id'], $entry['member_id'], uid(), $logId, $log['code'], $log['created_at']]);
    $checkId = (int)db()->lastInsertId();
    q("UPDATE member_sticker_log SET check_status = 'waiting', check_id = ?, club_id = ?, race_id = ?, race_name = ?, pigeon_ring = ? WHERE id = ?",
        [$checkId, $bird['club_id'], $bird['race_id'], $bird['race_name'], $entry['pigeon_ring'], $logId]);
    // The club's admins and staff: a bird to check.
    try {
        $ring = $entry['pigeon_ring'] ?: 'A pigeon';
        foreach (array_column(rows("SELECT id FROM app_profiles WHERE role IN ('admin', 'staff') AND is_active = 1 AND club_id = ?", [$bird['club_id']]), 'id') as $u) {
            push_queue((string)$u, "Check sticker: $ring", "{$bird['race_name']} · code sent {$log['code']} · " . ph_time($log['created_at'], 'h:i:s A') . '. Check it on the Check sticker page.',
                'pages/admin/check-sticker/index.html', "check-sticker-$checkId");
        }
    } catch (Throwable $e) { error_log('Check sticker push not queued: ' . $e->getMessage()); }
    return ['status' => 'accepted', 'check_sticker' => true, 'race_id' => (int)$bird['race_id'], 'race' => $bird['race_name'], 'club_name' => $bird['club_name'],
        'pigeon_ring' => $entry['pigeon_ring'], 'code' => $log['code'], 'receipt_id' => (int)$clock['id'], 'barcode' => $entry['barcode'],
        'received_at_utc' => format_value($clock['received_at_utc'], 'timestamp'),
        'message' => "Saved with Check sticker in {$bird['race_name']} ({$bird['club_name']}). It shows in the results with a Check sticker tag until the club checks the sticker."]
        + clock_receipt_details($entry, $clock);
}

// ---- Club side ------------------------------------------------------------------------------------
function check_sticker_club(): int
{
    if (!can_manage_club_data() || current_club_id() === null) deny('Club administrator or staff account required.');
    ensure_check_sticker_schema();
    return (int)current_club_id();
}

function check_sticker_list(string $status, ?string $date): array
{
    $club = check_sticker_club();
    if (!in_array($status, ['waiting', 'accepted', 'rejected', 'all'], true)) fail('Choose Waiting, Accepted or Rejected.');
    if ($date !== null && !preg_match('/^\d{4}-\d{2}-\d{2}$/', $date)) fail('Choose a race date.');
    $where = ['s.club_id = ?']; $args = [$club];
    if ($status !== 'all') { $where[] = 's.status = ?'; $args[] = $status; }
    if ($date !== null) { $where[] = bill_day('s.sent_at') . ' = ?'; $args[] = $date; }
    $list = rows('SELECT s.*, e.pigeon_ring, e.barcode, e.distance_m, e.remarks, m.member_no, m.full_name, m.loft_name, r.name AS race_name, r.release_at_utc, r.status AS race_status,
                         k.received_at_utc, k.verification, b.scratch_code, ' . PH_DATE_SQL . ' AS race_day, p.username AS decided_by_name
                    FROM sticker_checks s JOIN race_entries e ON e.id = s.race_entry_id JOIN members m ON m.id = s.member_id JOIN races r ON r.id = s.race_id
                    LEFT JOIN clock_events k ON k.id = s.clock_event_id LEFT JOIN barcode_stickers b ON b.barcode_number = e.barcode
                    LEFT JOIN app_profiles p ON p.id = s.decided_by
                   WHERE ' . implode(' AND ', $where) . ' ORDER BY s.status = \'waiting\' DESC, s.sent_at DESC LIMIT 500', $args);
    // The bird's place in its race now (the same ranking as the results).
    $ranks = [];
    foreach (array_unique(array_filter(array_column($list, 'race_day'))) as $day) {
        foreach (race_result_rows($club, (string)$day) as $r) $ranks[$r['_entry_id']] = $r['rank'];
    }
    $rows = array_map(function ($s) use ($ranks) {
        $speed = null;
        if ($s['release_at_utc'] !== null && $s['received_at_utc'] !== null) {
            $sec = seconds_between($s['release_at_utc'], $s['received_at_utc']);
            if ($sec > 0) $speed = round((float)$s['distance_m'] * 60 / $sec, 3);
        }
        return ['id' => (int)$s['id'], 'status' => $s['status'], 'sent_at' => format_value($s['sent_at'], 'timestamptz'), 'code' => $s['code'],
            'pigeon_ring' => $s['pigeon_ring'], 'barcode' => $s['barcode'], 'scratch_code' => $s['scratch_code'],
            'member_no' => $s['member_no'], 'member_name' => $s['full_name'], 'loft_name' => $s['loft_name'],
            'race_id' => (int)$s['race_id'], 'race_name' => $s['race_name'], 'race_status' => $s['race_status'],
            'arrival_at_utc' => format_value($s['received_at_utc'], 'timestamp'), 'speed_m_per_min' => $speed, 'rank' => $ranks[(int)$s['race_entry_id']] ?? null,
            'decided_at' => format_value($s['decided_at'], 'timestamptz'), 'decided_by' => $s['decided_by_name'], 'reason' => $s['reason']];
    }, $list);
    $counts = ['waiting' => 0, 'accepted' => 0, 'rejected' => 0];
    foreach (rows('SELECT status, COUNT(*) AS n FROM sticker_checks WHERE club_id = ? GROUP BY status', [$club]) as $c) $counts[$c['status']] = (int)$c['n'];
    return ['allow' => (bool)(int)val('SELECT allow_check_sticker FROM clubs WHERE id = ?', [$club]), 'counts' => $counts, 'rows' => $rows];
}

// Accept or reject waiting checks of the club (each decision is final).
function check_sticker_decide(array $ids, bool $accept, string $reason): array
{
    $club = check_sticker_club();
    $ids = array_values(array_unique(array_filter(array_map('intval', $ids), fn($i) => $i > 0)));
    if (!$ids) fail('Choose a bird to check.');
    $reason = trim($reason);
    if (!$accept && $reason === '') fail('Write the reason for the reject (the member sees it).');
    return transaction(function () use ($club, $ids, $accept, $reason) {
        $done = 0; $now = now_utc();
        foreach ($ids as $id) {
            $s = row("SELECT * FROM sticker_checks WHERE id = ? AND club_id = ? AND status = 'waiting' FOR UPDATE", [$id, $club]);
            if (!$s) continue;
            $status = $accept ? 'accepted' : 'rejected';
            q('UPDATE sticker_checks SET status = ?, decided_by = ?, decided_at = ?, reason = ? WHERE id = ?', [$status, uid(), $now, $accept ? null : mb_substr($reason, 0, 300), $id]);
            if (!$accept && $s['clock_event_id']) {
                $old = row('SELECT * FROM clock_events WHERE id = ?', [$s['clock_event_id']]);
                if ($old) {
                    q("UPDATE clock_events SET verification = 'rejected' WHERE id = ?", [$old['id']]);
                    after_write('clock_events', 'update', row('SELECT * FROM clock_events WHERE id = ?', [$old['id']]), $old);   // change history
                }
            }
            if ($s['log_id']) {
                q('UPDATE member_sticker_log SET check_status = ?, message = ? WHERE id = ?', [$status,
                    $accept ? 'Check sticker: accepted by the club.' : mb_substr('Rejected by the club: ' . $reason, 0, 500), $s['log_id']]);
            }
            // The member hears the decision.
            try {
                $e = row('SELECT e.pigeon_ring, r.name FROM race_entries e JOIN races r ON r.id = e.race_id WHERE e.id = ?', [$s['race_entry_id']]);
                $ring = $e['pigeon_ring'] ?: 'Your pigeon';
                foreach (clock_push_members((int)$s['member_id']) as $u) {
                    push_queue((string)$u, $accept ? "$ring: sticker checked" : "$ring: Check sticker rejected",
                        $accept ? "{$e['name']}: the club accepted the clocking." : "{$e['name']}: $reason", 'pages/member/history/index.html', "check-sticker-$id");
                }
            } catch (Throwable $ex) { error_log('Check sticker push not queued: ' . $ex->getMessage()); }
            $done++;
        }
        if (!$done) fail('Nothing to change: already checked, or not in your club.');
        return ['changed' => $done, 'status' => $accept ? 'accepted' : 'rejected'];
    });
}

function check_sticker_functions(): array
{
    return [
        'submit_member_check_sticker' => fn($a) => transaction(fn() => member_check_sticker_save((int)($a['p_log_id'] ?? 0), (int)($a['p_entry_id'] ?? 0))),
        'admin_check_sticker_list' => fn($a) => check_sticker_list((string)($a['p_status'] ?? 'waiting'),
            isset($a['p_date']) && is_string($a['p_date']) && $a['p_date'] !== '' ? $a['p_date'] : null),
        'admin_check_sticker_decide' => fn($a) => check_sticker_decide(is_array($a['p_ids'] ?? null) ? $a['p_ids'] : [$a['p_ids'] ?? 0],
            !empty($a['p_accept']) && $a['p_accept'] !== 'false', (string)($a['p_reason'] ?? '')),
        'admin_check_sticker_waiting' => function ($a) {
            $club = check_sticker_club();
            return (int)val("SELECT COUNT(*) FROM sticker_checks WHERE club_id = ? AND status = 'waiting'", [$club]);
        },
        'admin_set_check_sticker' => function ($a) {
            $club = check_sticker_club();
            if (!is_app_admin()) deny('Only the club administrator can change the club settings.');
            $on = !empty($a['p_on']) && $a['p_on'] !== 'false';
            q('UPDATE clubs SET allow_check_sticker = ? WHERE id = ?', [$on ? 1 : 0, $club]);
            return ['allow' => $on];
        },
    ];
}
