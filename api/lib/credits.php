<?php
// Prepaid credits and the other server parts added in Mayma after fc19fe4 (same
// rules as credits.sql, payment-methods.sql, sticker-log.sql, nfc-log.sql,
// sticker-auto-race.sql, chat-clock.sql, entry-lock.sql, bonding-per-race.sql,
// member-auto-id.sql, public-refused-clocks.sql and telegram.sql):
// - each club has credits; every bird entered in a race (not practice) uses the
//   club's price per bird, non-refundable; new clubs start with 500 free credits;
// - club admins ask for credits (payment method, reference, receipt photo), the
//   Super Admin approves (numbered receipt) or declines, and can adjust;
// - the payment methods clubs see (GCash, bank… with a QR code);
// - the clock log: every sticker code sent and NFC tag tapped, clocked or not;
// - sticker clocking without choosing the race; clubs can turn off chat clocking.
declare(strict_types=1);

const CREDIT_TABLES = [
    "CREATE TABLE IF NOT EXISTS credit_purchases (
      id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
      club_id BIGINT NOT NULL,
      credits INT NOT NULL,
      amount DECIMAL(12,2) NOT NULL,
      pay_method VARCHAR(40) NOT NULL,
      pay_reference VARCHAR(80) NULL,
      pay_note VARCHAR(300) NULL,
      receipt_path VARCHAR(300) NULL,
      status VARCHAR(10) NOT NULL DEFAULT 'pending',
      requested_by CHAR(36) NULL,
      requested_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
      decided_by CHAR(36) NULL,
      decided_at DATETIME(6) NULL,
      decision_note VARCHAR(300) NULL,
      receipt_no VARCHAR(20) NULL,
      UNIQUE KEY credit_purchases_receipt (receipt_no),
      KEY credit_purchases_club (club_id, requested_at),
      KEY credit_purchases_status (status),
      CONSTRAINT credit_purchases_credits CHECK (credits BETWEEN 100 AND 1000000),
      CONSTRAINT credit_purchases_status_ok CHECK (status IN ('pending', 'approved', 'declined', 'cancelled')),
      CONSTRAINT credit_purchases_club_fk FOREIGN KEY (club_id) REFERENCES clubs(id) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci",
    "CREATE TABLE IF NOT EXISTS credit_ledger (
      id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
      club_id BIGINT NOT NULL,
      `change` DECIMAL(12,2) NOT NULL,
      balance_after DECIMAL(12,2) NOT NULL,
      kind VARCHAR(10) NOT NULL,
      purchase_id BIGINT NULL,
      race_entry_id BIGINT NULL,
      race_name VARCHAR(180) NULL,
      member_no VARCHAR(40) NULL,
      member_name VARCHAR(180) NULL,
      pigeon_ring VARCHAR(80) NULL,
      note VARCHAR(300) NULL,
      created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
      created_by CHAR(36) NULL,
      entry_charge BIGINT AS (CASE WHEN kind = 'entry' THEN race_entry_id END) STORED,
      UNIQUE KEY credit_ledger_one_charge_per_entry (entry_charge),
      KEY credit_ledger_club_time (club_id, created_at),
      CONSTRAINT credit_ledger_kind CHECK (kind IN ('starter', 'purchase', 'entry', 'adjust')),
      CONSTRAINT credit_ledger_club_fk FOREIGN KEY (club_id) REFERENCES clubs(id) ON DELETE CASCADE
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci",
    "CREATE TABLE IF NOT EXISTS payment_methods (
      id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
      label VARCHAR(60) NOT NULL,
      account_name VARCHAR(120) NULL,
      account_number VARCHAR(60) NULL,
      qr_path VARCHAR(300) NULL,
      note VARCHAR(300) NULL,
      sort_order INT NOT NULL DEFAULT 0,
      is_active TINYINT(1) NOT NULL DEFAULT 1,
      created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
      updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci",
    "CREATE TABLE IF NOT EXISTS member_sticker_log (
      id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
      user_id CHAR(36) NOT NULL,
      member_id BIGINT NULL,
      club_id BIGINT NULL,
      method VARCHAR(10) NOT NULL DEFAULT 'sticker',
      code VARCHAR(120) NOT NULL,
      status VARCHAR(10) NOT NULL,
      message VARCHAR(500) NULL,
      race_id BIGINT NULL,
      race_name VARCHAR(180) NULL,
      pigeon_ring VARCHAR(80) NULL,
      sent_at DATETIME(6) NULL,
      created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
      KEY member_sticker_log_user_time (user_id, created_at),
      KEY member_sticker_log_club_time (club_id, created_at),
      CONSTRAINT member_sticker_log_status CHECK (status IN ('accepted', 'duplicate', 'rejected', 'locked')),
      CONSTRAINT member_sticker_log_method_valid CHECK (method IN ('sticker', 'nfc', 'telegram', 'messenger'))
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci",
    "CREATE TABLE IF NOT EXISTS member_sticker_attempts (
      user_id CHAR(36) NOT NULL PRIMARY KEY,
      failed INT NOT NULL DEFAULT 0,
      window_start DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
      locked_until DATETIME(6) NULL
    ) ENGINE=InnoDB",
];
const CREDIT_COLUMNS = [
    ['clubs', 'credit_balance', 'DECIMAL(12,2) NOT NULL DEFAULT 0'],
    ['clubs', 'chat_clocking', 'TINYINT(1) NOT NULL DEFAULT 1'],
    ['races', 'requires_bonding', 'TINYINT(1) NOT NULL DEFAULT 1'],
];

// Databases imported before these parts get their tables and columns here.
function ensure_credits_schema(): void
{
    static $done = false;
    if ($done) return;
    $done = true;
    if (schema_ready()) return;   // checked once per code version (schema.php)
    ensure_billing_schema();
    $have = rows("SELECT CONCAT(TABLE_NAME, '.', COLUMN_NAME) AS c FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE()
                  AND ((TABLE_NAME = 'clubs' AND COLUMN_NAME IN ('credit_balance', 'chat_clocking')) OR (TABLE_NAME = 'races' AND COLUMN_NAME = 'requires_bonding')
                    OR (TABLE_NAME = 'member_sticker_attempts' AND COLUMN_NAME = 'locked_until'))");
    if (count($have) === 4) return;
    $have = array_column($have, 'c');
    foreach (CREDIT_COLUMNS as [$table, $col, $type]) if (!in_array("$table.$col", $have, true)) db()->exec("ALTER TABLE `$table` ADD COLUMN `$col` $type");
    foreach (CREDIT_TABLES as $sql) db()->exec($sql);
    // Every club starts with 500 free credits.
    foreach (rows('SELECT c.id FROM clubs c WHERE NOT EXISTS (SELECT 1 FROM credit_ledger l WHERE l.club_id = c.id)') as $c) {
        transaction(fn() => credit_change((int)$c['id'], 500, 'starter', 'Free starting credits'));
    }
}

// ---- Credits ------------------------------------------------------------------------------------
// Changes a club's credits and writes the ledger (inside a transaction). Never below 0.
function credit_change(int $club, float $change, string $kind, ?string $note = null, ?int $purchase = null, ?int $entry = null,
    ?string $race = null, ?string $memberNo = null, ?string $memberName = null, ?string $ring = null): float
{
    $balance = val('SELECT credit_balance FROM clubs WHERE id = ? FOR UPDATE', [$club]);
    if ($balance === null) fail('Club not found.');
    $after = round((float)$balance + $change, 2);
    if ($after < 0) fail('Not enough credits: ' . money_text(abs($change)) . ' needed, the club has ' . money_text($balance) . '. Buy credits on Billing.', 'P0001');
    q('UPDATE clubs SET credit_balance = ? WHERE id = ?', [$after, $club]);
    q('INSERT INTO credit_ledger (club_id, `change`, balance_after, kind, purchase_id, race_entry_id, race_name, member_no, member_name, pigeon_ring, note, created_by)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', [$club, round($change, 2), $after, $kind, $purchase, $entry, $race, $memberNo, $memberName, $ring, $note === null ? null : mb_substr($note, 0, 300), uid()]);
    return $after;
}
// A new club: its free starting credits.
function credits_starter(int $club): void
{
    ensure_credits_schema();
    if (!val('SELECT 1 FROM credit_ledger WHERE club_id = ? LIMIT 1', [$club])) credit_change($club, 500, 'starter', 'Free starting credits');
}
// A bird entered in a race uses the club's price per bird (not for practice races).
function credits_charge_entry(array $entry): void
{
    ensure_credits_schema();
    $race = row('SELECT id, name, club_id, is_practice FROM races WHERE id = ?', [$entry['race_id']]);
    if (!$race || (int)$race['is_practice'] === 1 || !$race['club_id']) return;
    // A bird is charged once: an entry already paid for (e.g. moved through a practice race) is not charged again.
    if (val("SELECT 1 FROM credit_ledger WHERE race_entry_id = ? AND kind = 'entry' LIMIT 1", [(int)$entry['id']])) return;
    $c = row('SELECT bird_price, credit_balance FROM clubs WHERE id = ? FOR UPDATE', [$race['club_id']]);
    $price = (float)($c['bird_price'] ?? 0);
    if ($price <= 0) return;
    if ((float)$c['credit_balance'] < $price) {
        fail('Not enough credits: each bird uses ' . money_text($price) . ' credits and the club has ' . money_text($c['credit_balance']) . '. Buy credits on Billing.', 'P0001');
    }
    $m = row('SELECT member_no, full_name FROM members WHERE id = ?', [$entry['member_id']]) ?? [];
    credit_change((int)$race['club_id'], -$price, 'entry', null, null, (int)$entry['id'], $race['name'], $m['member_no'] ?? null, $m['full_name'] ?? null, $entry['pigeon_ring'] ?? null);
}
function credits_notify(array $users, string $title, string $body, string $url, string $tag): void
{
    foreach ($users as $u) {
        try { push_queue((string)$u, $title, $body, $url, $tag); } catch (Throwable $e) { error_log('Credit notification not sent: ' . $e->getMessage()); }
    }
}
function credit_admins(int $club): array { return array_column(rows("SELECT id FROM app_profiles WHERE role = 'admin' AND is_active = 1 AND club_id = ?", [$club]), 'id'); }
function credit_purchase_out(array $r): array { return format_row('credit_purchases', $r); }
function credits_text($n): string { return number_format((float)$n, 0, '.', ','); }

// ---- Clock log -----------------------------------------------------------------------------------
function clock_log(string $method, string $code, array $result): ?int
{
    try {
        $race = isset($result['race_id']) ? row('SELECT id, name, club_id FROM races WHERE id = ?', [(int)$result['race_id']]) : null;
        q('INSERT INTO member_sticker_log (user_id, member_id, club_id, method, code, status, message, race_id, race_name, pigeon_ring) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [uid(), current_member_id(), $race['club_id'] ?? current_club_id(), $method, mb_substr(trim($code), 0, 120), $result['status'] ?? 'rejected',
             isset($result['message']) ? mb_substr((string)$result['message'], 0, 500) : null, $race['id'] ?? null, $result['race'] ?? $race['name'] ?? null, $result['pigeon_ring'] ?? null]);
        $id = (int)db()->lastInsertId();
        q('DELETE FROM member_sticker_log WHERE user_id = ? AND created_at < UTC_TIMESTAMP(6) - INTERVAL 90 DAY', [uid()]);
    } catch (Throwable $e) {
        error_log('Clock log not written: ' . $e->getMessage());
        return null;
    }
    return $id;
}

// Sticker clocking without choosing the race: the sticker is found in any of the
// member's clubs (open races first); 10 wrong codes in 30 minutes pause it.
function member_sticker_clock(string $raw, int $raceId = 0, ?array $offline = null): array
{
    if (current_member_id() === null) deny('Member account required.');
    ensure_credits_schema();
    $code = normalize_sticker_code($raw);
    if ($code === null || strlen($code) > 120) fail('Scan or type the scratch code.');
    $user = uid(); $all = current_member_all_ids(); $on = current_member_ids();
    $in = fn(array $ids) => $ids ? implode(',', array_map('intval', $ids)) : '0';
    // A race the member chose on the Sticker tab: only that race (0 = any race of theirs).
    $onlyRace = $raceId > 0 ? ' AND e.race_id = ' . $raceId : '';
    $limit = 10; $window = 30;
    $try = row('SELECT * FROM member_sticker_attempts WHERE user_id = ? FOR UPDATE', [$user]);
    if ($try && $try['locked_until'] !== null && $try['locked_until'] > now_utc()) {
        return ['status' => 'locked', 'message' => 'Too many wrong codes. Sticker clocking is paused until ' . ph_time($try['locked_until'], 'h:i A') . '. Ask your club to record this clocking.'];
    }
    // Every entry of the member with this sticker (one bird can race in several clubs).
    $matches = rows('SELECT e.* FROM race_entries e JOIN races r ON r.id = e.race_id LEFT JOIN barcode_stickers s ON s.barcode_number = e.barcode
                   WHERE e.member_id IN (' . $in($all) . ')' . $onlyRace . ' AND (s.scratch_code = ? OR (s.barcode_number IS NOT NULL AND s.scratch_code IS NULL AND e.barcode = ?))
                   ORDER BY r.status = \'open\' DESC, e.member_id IN (' . $in($on) . ') DESC, r.release_at_utc IS NULL, r.release_at_utc DESC, e.id DESC FOR UPDATE', [$code, $code]);
    if (!$matches) {
        if (val("SELECT 1 FROM race_entries e JOIN races r ON r.id = e.race_id JOIN barcode_stickers s ON s.barcode_number = e.barcode
                 WHERE e.member_id IN (" . $in($all) . ")" . $onlyRace . " AND e.barcode = ? AND s.scratch_code IS NOT NULL AND r.status = 'open'", [$code])) {
            return ['status' => 'rejected', 'message' => 'That is the reference barcode. Scan the clocking barcode on the right-hand piece of the sticker.'];
        }
        $now = now_utc();
        q('INSERT INTO member_sticker_attempts (user_id, failed, window_start) VALUES (?, 1, ?)
           ON DUPLICATE KEY UPDATE failed = IF(window_start < ? - INTERVAL ? MINUTE, 1, failed + 1), window_start = IF(window_start < ? - INTERVAL ? MINUTE, ?, window_start)',
            [$user, $now, $now, $window, $now, $window, $now]);
        $failed = (int)val('SELECT failed FROM member_sticker_attempts WHERE user_id = ?', [$user]);
        if ($failed >= $limit) {
            q('UPDATE member_sticker_attempts SET locked_until = ? + INTERVAL ? MINUTE, failed = 0, window_start = ? WHERE user_id = ?', [$now, $window, $now, $user]);
            $message = 'This code does not match a sticker registered to you in any race. Too many wrong codes: sticker clocking is paused for 30 minutes. Ask your club to record this clocking.';
        } else {
            $message = 'This code does not match a sticker registered to you in ' . ($onlyRace ? 'this race' : 'any race') . '. ' . ($limit - $failed) . ' tries left.';
        }
        return ['status' => 'rejected', 'message' => $message, 'tries_left' => max($limit - $failed, 0), 'no_match' => true];
    }
    // One arrival time for every race the bird is clocked in.
    $now = now_utc();
    $races = []; $clubs = [];
    $raceOf = function (array $e) use (&$races) { return $races[$e['race_id']] ??= row('SELECT * FROM races WHERE id = ?', [$e['race_id']]); };
    $clubOf = function (array $race) use (&$clubs) { return $clubs[$race['club_id']] ??= (string)val('SELECT name FROM clubs WHERE id = ?', [$race['club_id']]); };
    $phDay = fn($at) => $at === null ? null : gmdate('Y-m-d', strtotime($at . ' UTC') + 8 * 3600);
    $firstOpen = null;
    foreach ($matches as $e) { $r = $raceOf($e); if ($r['status'] === 'open') { $firstOpen = $r; break; } }
    $day = $phDay($firstOpen['release_at_utc'] ?? null) ?? $phDay($now);
    $clocked = []; $skipped = [];   // skipped: [entry, reason]
    $note = '';                     // offline scan: which time was used
    foreach ($matches as $e) {
        if (row('SELECT 1 FROM clock_events WHERE race_entry_id = ?', [$e['id']])) continue;
        $r = $raceOf($e);
        // Only races of this race day are listed (old races of the season are left out).
        $today = $r['status'] === 'open' || $phDay($r['release_at_utc']) === $day;
        if (!in_array((int)$e['member_id'], $on, true)) { if ($today) $skipped[] = [$e, 'switched Off: turn it On in Settings → My clubs']; continue; }
        if ($r['status'] !== 'open') { if ($today) $skipped[] = [$e, 'not open for clocking']; continue; }
        if ($r['release_at_utc'] === null || $now <= $r['release_at_utc']) { $skipped[] = [$e, 'not released yet']; continue; }
        [$at, $timeSource, $why, $refused] = offline_arrival($offline, $r, $now);
        if ($refused !== null) { $skipped[] = [$e, $refused]; continue; }
        if (!$clocked) $note = $why;
        $clocked[] = [$e, new_clock($e, $at, 'barcode', $timeSource, false)];
    }
    // One notification to the member for every club clocked by this scan.
    if ($clocked) push_clock_summary(array_map(fn($c) => $c[1], $clocked));
    $line = function (array $e, string $reason = null) use ($raceOf, $clubOf) {
        $r = $raceOf($e);
        return ['race' => $r['name'], 'club_name' => $clubOf($r)] + ($reason === null ? [] : ['reason' => $reason]);
    };
    if ($clocked) {
        [$entry, $clock] = $clocked[0];
        $race = $raceOf($entry); $club = $clubOf($race);
        return ['status' => 'accepted', 'race_id' => (int)$race['id'], 'race' => $race['name'], 'pigeon_ring' => $entry['pigeon_ring'],
            'message' => "Clocked in {$race['name']} ($club). " . ($clock['time_source'] === 'phone' ? 'Scan time recorded (saved with no signal)' : 'Server time recorded') . ", provisional until the club verifies it.$note", 'receipt_id' => (int)$clock['id'],
            'received_at_utc' => format_value($clock['received_at_utc'], 'timestamp'), 'barcode' => $entry['barcode'], 'club_name' => $club]
            + clock_receipt_details($entry, $clock)
            + ['also_clocked' => array_map(fn($c) => $line($c[0]) + ['receipt_id' => (int)$c[1]['id']], array_slice($clocked, 1)),
               'not_clocked' => array_map(fn($x) => $line($x[0], $x[1]), $skipped)];
    }
    // Nothing clocked: the answer for the first match, as before.
    $entry = $matches[0];
    $more = ['also_clocked' => [], 'not_clocked' => array_values(array_map(fn($x) => $line($x[0], $x[1]), array_filter($skipped, fn($x) => $x[0]['id'] !== $entry['id'])))];
    $race = $raceOf($entry); $club = $clubOf($race);
    $base = ['race_id' => (int)$race['id'], 'race' => $race['name'], 'pigeon_ring' => $entry['pigeon_ring']];
    if (!in_array((int)$entry['member_id'], $on, true)) {
        return ['status' => 'rejected'] + $base + ['message' => "This sticker is entered in {$race['name']} ($club), which is switched Off. Turn it On in Settings → My clubs, then try again."] + $more;
    }
    $clock = row('SELECT * FROM clock_events WHERE race_entry_id = ?', [$entry['id']]);
    // Saved once with Check sticker: rejected by the club (done for this race), or waiting for the club.
    $check = $clock ? check_sticker_of_entry((int)$entry['id']) : null;
    if ($check && $check['status'] === 'rejected') {
        return ['status' => 'rejected'] + $base + ['message' => "The club rejected this pigeon's Check sticker clocking in {$race['name']} ($club). It cannot be clocked again in this race."] + $more;
    }
    if ($clock) {
        return ['status' => 'duplicate'] + $base + ['message' => $check ? 'This pigeon is already clocked (Check sticker' . ($check['status'] === 'waiting' ? ', waiting for the club to check the sticker' : '') . ').' : 'This pigeon already has a receipt.', 'receipt_id' => (int)$clock['id'],
            'received_at_utc' => format_value($clock['received_at_utc'], 'timestamp'), 'barcode' => $entry['barcode'], 'club_name' => $club] + clock_receipt_details($entry, $clock) + $more;
    }
    if ($race['status'] !== 'open') return ['status' => 'rejected'] + $base + ['message' => "This sticker is entered in {$race['name']} ($club), which is not open for clocking."] + $more;
    // An offline scan the server could not use (too old, or before the release).
    foreach ($skipped as [$e, $reason]) if ($e['id'] === $entry['id'] && $reason !== 'not released yet') return ['status' => 'rejected'] + $base + ['message' => $reason] + $more;
    return ['status' => 'rejected'] + $base + ['message' => "{$race['name']} ($club) has not been released yet."] + $more;
}

// ---- Rules on saved rows (called from hooks.php) ---------------------------------------------------
// A released race (with a release date and time): its entries cannot be edited or deleted.
function race_entry_release_lock(?array $old, ?array $new): void
{
    $released = fn($race) => (bool)val('SELECT 1 FROM races WHERE id = ? AND release_at_utc IS NOT NULL', [$race ?? 0]);
    if (($old && $released($old['race_id'])) || ($new && $old && (string)$new['race_id'] !== (string)$old['race_id'] && $released($new['race_id']))) {
        fail('This race is released (it has a release date and time): its entries can no longer be edited or deleted.', 'P0001');
    }
}
// A new member without a Member ID gets the next number of the club (001, 002…).
function member_auto_id(string $op, array $new, ?array $old): array
{
    $no = trim((string)($new['member_no'] ?? ''));
    if ($no !== '') { $new['member_no'] = $no; return $new; }
    if ($op === 'update') { $new['member_no'] = $old['member_no']; return $new; }
    $club = $new['club_id'] ?? null;
    val('SELECT GET_LOCK(?, 10)', ['avilonx.member_no.' . ($club ?? 0)]);
    $r = row("SELECT MAX(CAST(member_no AS DECIMAL(20,0))) AS mx, MAX(CHAR_LENGTH(member_no)) AS w FROM members WHERE club_id <=> ? AND member_no REGEXP '^[0-9]{1,18}$'", [$club]);
    $new['member_no'] = str_pad((string)((int)($r['mx'] ?? 0) + 1), max((int)($r['w'] ?? 3), 3), '0', STR_PAD_LEFT);
    return $new;
}

// ---- Functions (supabase.rpc) ----------------------------------------------------------------------
function credit_functions(): array
{
    return [
        'club_credit_status' => function ($a) {
            ensure_credits_schema();
            $p = profile();
            if (!$p || !in_array($p['role'], ['admin', 'staff'], true) || !$p['club_id']) deny('Credits are for the club administrator and staff.');
            $club = (int)$p['club_id'];
            $c = row('SELECT * FROM clubs WHERE id = ?', [$club]);
            $price = (float)$c['bird_price']; $balance = (float)$c['credit_balance'];
            $pending = row("SELECT COUNT(*) AS n, COALESCE(SUM(credits), 0) AS credits FROM credit_purchases WHERE club_id = ? AND status = 'pending'", [$club]);
            return ['club_id' => $club, 'club_name' => $c['name'], 'balance' => $balance, 'bird_price' => $price,
                'birds_left' => $price > 0 ? (int)floor($balance / $price) : null, 'low' => $price > 0 && $balance < $price * 40,
                'pending' => (int)$pending['n'], 'pending_credits' => (int)$pending['credits']];
        },
        'club_request_credits' => function ($a) {
            ensure_credits_schema();
            $club = billing_club(null);
            $n = $a['p_credits'] ?? null; $method = trim((string)($a['p_method'] ?? '')); $ref = trim((string)($a['p_reference'] ?? ''));
            $note = trim((string)($a['p_note'] ?? '')); $receipt = $a['p_receipt_path'] ?? null;
            if (!is_numeric($n) || (int)$n < 100 || (int)$n > 1000000) fail('Buy from 100 to 1,000,000 credits.');
            $n = (int)$n;
            if ($method === '') fail('Choose how you paid.');
            if ($method !== 'Cash' && mb_strlen($ref) < 3 && $receipt === null) fail('Enter the payment reference number or add a photo of the receipt.');
            if ($receipt !== null && explode('/', (string)$receipt)[0] !== (string)$club) deny('That receipt is not in your club\'s folder.');
            if ((int)val("SELECT COUNT(*) FROM credit_purchases WHERE club_id = ? AND status = 'pending'", [$club]) >= 5) {
                fail('You have 5 requests waiting. Wait for the Super Admin to approve them, or cancel one.');
            }
            $method = mb_substr($method, 0, 40); $ref = $ref === '' ? null : mb_substr($ref, 0, 80);
            q('INSERT INTO credit_purchases (club_id, credits, amount, pay_method, pay_reference, pay_note, receipt_path, requested_by) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
                [$club, $n, $n, $method, $ref, $note === '' ? null : mb_substr($note, 0, 300), $receipt, uid()]);
            $row = row('SELECT * FROM credit_purchases WHERE id = ?', [(int)db()->lastInsertId()]);
            billing_log($club, 'credits requested', "$n credits · $method " . ($ref ?? ''));
            $name = (string)val('SELECT name FROM clubs WHERE id = ?', [$club]);
            credits_notify(array_column(rows("SELECT id FROM app_profiles WHERE role = 'superadmin' AND is_active = 1"), 'id'),
                "$name bought " . credits_text($n) . ' credits', '₱' . credits_text($n) . " by $method" . ($ref !== null ? " · Ref. $ref" : '') . '. Check the payment and approve it on Billing.',
                'pages/superadmin/billing/index.html', "credit-request-{$row['id']}");
            return credit_purchase_out($row);
        },
        'club_cancel_credit_request' => function ($a) {
            ensure_credits_schema();
            $club = billing_club(null);
            $n = q("UPDATE credit_purchases SET status = 'cancelled', decided_at = UTC_TIMESTAMP(6), decided_by = ? WHERE id = ? AND club_id = ? AND status = 'pending'",
                [uid(), (int)($a['p_id'] ?? 0), $club])->rowCount();
            if (!$n) fail('Only a request still waiting can be cancelled.');
            return null;
        },
        'superadmin_credit_overview' => function ($a) {
            billing_superadmin(); ensure_credits_schema();
            $month = substr(ph_today(), 0, 8) . '01'; $day = bill_day('l.created_at');
            return array_map(fn($r) => ['club_id' => (int)$r['id'], 'club_name' => $r['name'], 'balance' => (float)$r['credit_balance'], 'bird_price' => (float)$r['bird_price'],
                'pending' => (int)$r['pending'], 'pending_credits' => (int)$r['pending_credits'], 'used_this_month' => (float)$r['used'], 'bought_this_month' => (float)$r['bought'],
                'is_closed' => (bool)(int)$r['is_closed'], 'closed_reason' => $r['closed_reason'], 'open_warnings' => (int)$r['open_warnings']],
                rows("SELECT c.id, c.name, c.credit_balance, c.bird_price, c.is_closed, c.closed_reason,
                        (SELECT COUNT(*) FROM credit_purchases p WHERE p.club_id = c.id AND p.status = 'pending') AS pending,
                        (SELECT COALESCE(SUM(p.credits), 0) FROM credit_purchases p WHERE p.club_id = c.id AND p.status = 'pending') AS pending_credits,
                        (SELECT COALESCE(-SUM(l.`change`), 0) FROM credit_ledger l WHERE l.club_id = c.id AND l.kind = 'entry' AND $day >= ?) AS used,
                        (SELECT COALESCE(SUM(l.`change`), 0) FROM credit_ledger l WHERE l.club_id = c.id AND l.kind = 'purchase' AND $day >= ?) AS bought,
                        (SELECT COUNT(*) FROM club_warnings w WHERE w.club_id = c.id AND w.seen_at IS NULL) AS open_warnings
                      FROM clubs c ORDER BY c.name", [$month, $month]));
        },
        'superadmin_approve_credits' => function ($a) {
            billing_superadmin(); ensure_credits_schema();
            $note = trim((string)($a['p_note'] ?? ''));
            $row = transaction(function () use ($a, $note) {
                $p = row('SELECT * FROM credit_purchases WHERE id = ? FOR UPDATE', [(int)($a['p_id'] ?? 0)]);
                if (!$p) fail('Request not found.');
                if ($p['status'] !== 'pending') fail("This request is already {$p['status']}.");
                q('UPDATE billing_invoice_counter SET n = LAST_INSERT_ID(n + 1) WHERE id = 1');
                $receipt = 'AVX-' . substr(ph_today(), 0, 4) . '-' . str_pad((string)(int)val('SELECT LAST_INSERT_ID()'), 4, '0', STR_PAD_LEFT);
                q("UPDATE credit_purchases SET status = 'approved', decided_at = UTC_TIMESTAMP(6), decided_by = ?, decision_note = ?, receipt_no = ? WHERE id = ?",
                    [uid(), $note === '' ? null : mb_substr($note, 0, 300), $receipt, $p['id']]);
                credit_change((int)$p['club_id'], (float)$p['credits'], 'purchase', $receipt, (int)$p['id']);
                billing_log((int)$p['club_id'], 'credits approved', "$receipt: {$p['credits']} credits");
                return row('SELECT * FROM credit_purchases WHERE id = ?', [$p['id']]);
            });
            credits_notify(credit_admins((int)$row['club_id']), credits_text($row['credits']) . ' credits added',
                "Your credit request was approved (receipt {$row['receipt_no']}). You can enter birds now.", 'pages/admin/billing/index.html', "credit-ok-{$row['id']}");
            return credit_purchase_out($row);
        },
        'superadmin_decline_credits' => function ($a) {
            billing_superadmin(); ensure_credits_schema();
            $reason = trim((string)($a['p_reason'] ?? ''));
            if (mb_strlen($reason) < 3) fail('Write the reason (the club admin sees it).');
            $id = (int)($a['p_id'] ?? 0);
            $n = q("UPDATE credit_purchases SET status = 'declined', decided_at = UTC_TIMESTAMP(6), decided_by = ?, decision_note = ? WHERE id = ? AND status = 'pending'",
                [uid(), mb_substr($reason, 0, 300), $id])->rowCount();
            if (!$n) fail('Only a request still waiting can be declined.');
            $row = row('SELECT * FROM credit_purchases WHERE id = ?', [$id]);
            billing_log((int)$row['club_id'], 'credits declined', "{$row['credits']} credits: {$row['decision_note']}");
            credits_notify(credit_admins((int)$row['club_id']), 'Credit request declined', credits_text($row['credits']) . " credits: {$row['decision_note']}",
                'pages/admin/billing/index.html', "credit-no-{$row['id']}");
            return credit_purchase_out($row);
        },
        'superadmin_adjust_credits' => function ($a) {
            billing_superadmin(); ensure_credits_schema();
            $change = $a['p_change'] ?? null; $reason = trim((string)($a['p_reason'] ?? ''));
            if (!is_numeric($change) || (float)$change == 0 || abs((float)$change) > 1000000) fail('Enter the credits to add (or a minus number to remove).');
            if (mb_strlen($reason) < 3) fail('Write the reason (the club admin sees it).');
            $club = (int)($a['p_club_id'] ?? 0); $change = round((float)$change, 2);
            return transaction(function () use ($club, $change, $reason) {
                $balance = credit_change($club, $change, 'adjust', $reason);
                billing_log($club, 'credits adjusted', money_text($change) . ' credits: ' . mb_substr($reason, 0, 300));
                return $balance;
            });
        },
        'superadmin_set_bird_price_all' => function ($a) {
            billing_superadmin();
            $price = $a['p_price'] ?? null;
            if (!is_numeric($price) || (float)$price < 0 || (float)$price > 10000) fail('Enter a price from 0 to 10,000.');
            $price = round((float)$price, 2);
            $n = q('UPDATE clubs SET bird_price = ? WHERE bird_price <> ?', [$price, $price])->rowCount();
            q('INSERT INTO billing_log (club_id, action, detail, created_by) SELECT id, ?, ?, ? FROM clubs', ['price', 'Price per bird (all clubs): ' . money_text($price), uid()]);
            return $n;
        },

        // ---- Clocking: sticker without choosing the race, NFC; both written to the clock log ----
        'submit_member_sticker_clock' => function ($a) {
            $code = (string)($a['p_code'] ?? '');
            $raceId = (int)($a['p_race_id'] ?? 0);
            $offline = offline_clock_input($a);   // scanned with no signal, sent later by the app
            $result = transaction(fn() => member_sticker_clock($code, $raceId, $offline));
            $logId = clock_log('sticker', $code, $result);
            // A code that matched nothing: it can still be saved for a bird (Check sticker).
            if (!empty($result['no_match']) && $logId) {
                $offer = check_sticker_offer($logId, $raceId);
                if ($offer) $result['check_sticker'] = $offer;
            }
            unset($result['no_match']);
            return $result;
        },
        'admin_set_chat_clocking' => function ($a) {
            ensure_credits_schema();
            if (!is_app_admin() || !current_club_id()) deny('Only the club administrator can change the club settings.');
            $on = !array_key_exists('p_on', $a) || $a['p_on'] === null || (bool)$a['p_on'];
            q('UPDATE clubs SET chat_clocking = ? WHERE id = ?', [$on ? 1 : 0, current_club_id()]);
            return ['chat_clocking' => $on];
        },
        // Public results → Clock history: clock-ins not accepted, for a club and Philippine date.
        'public_refused_clocks' => function ($a) {
            ensure_credits_schema();
            $date = (string)($a['p_race_date'] ?? '');
            if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $date)) fail('Choose a race date.');
            ensure_check_sticker_schema();
            // A wrong code saved with Check sticker is a clock-in of the results (tagged there while
            // the club checks it); one the club rejected is listed here with the club's reason.
            return array_map(fn($r) => ['attempt_at' => format_value($r['created_at'], 'timestamptz'), 'loft_name' => $r['loft'], 'method' => $r['method'], 'code' => $r['code'],
                'reason' => preg_replace('/\s*\d+ tries left\.?$/', '', (string)$r['message']), 'race_name' => $r['race_name']],
                rows("SELECT l.created_at, COALESCE(m.loft_name, m.full_name, 'Member') AS loft, l.method, l.code, l.message, l.race_name, l.check_status
                        FROM member_sticker_log l LEFT JOIN members m ON m.id = l.member_id
                       WHERE l.club_id = ? AND l.status IN ('rejected', 'locked') AND (l.check_status IS NULL OR l.check_status IN ('offered', 'rejected')) AND " . bill_day('l.created_at') . ' = ? ORDER BY l.created_at LIMIT 500',
                    [(int)($a['p_club_id'] ?? 0), $date]));
        },

        // ---- Telegram (settings and linking; the bot itself runs outside this server) ----------
        'superadmin_get_telegram' => fn($a) => telegram_state(),
        'superadmin_set_telegram' => function ($a) {
            require_superadmin();
            $bot = preg_replace('/^@/', '', trim((string)($a['p_bot_username'] ?? ''))); $url = trim((string)($a['p_function_url'] ?? ''));
            $secret = bin2hex(random_bytes(24));
            q('INSERT INTO telegram_settings (id, bot_username, function_url, secret) VALUES (1, ?, ?, ?)
               ON DUPLICATE KEY UPDATE bot_username = VALUES(bot_username), function_url = VALUES(function_url),
                 secret = IF(? OR secret = \'\', VALUES(secret), secret), updated_at = UTC_TIMESTAMP(6)',
                [mb_substr($bot, 0, 40), mb_substr($url, 0, 300), $secret, !empty($a['p_new_secret']) ? 1 : 0]);
            return telegram_state();
        },
        'member_telegram_status' => function ($a) {
            $member = current_member_id();
            if ($member === null) return ['eligible' => false];
            $m = row('SELECT telegram_chat_id, telegram_linked_at FROM members WHERE id = ?', [$member]);
            $s = row('SELECT bot_username, function_url FROM telegram_settings WHERE id = 1');
            return ['eligible' => true, 'reader_owner' => (bool)val('SELECT 1 FROM rfid_devices WHERE member_id = ? LIMIT 1', [$member]),
                'linked' => $m['telegram_chat_id'] !== null, 'linked_at' => format_value($m['telegram_linked_at'], 'timestamptz'),
                'bot_username' => $s['bot_username'] ?? null, 'ready' => $s && $s['bot_username'] !== '' && $s['function_url'] !== ''];
        },
        'member_telegram_link' => function ($a) {
            $member = current_member_id();
            if ($member === null) deny('Member account required.');
            $bot = val("SELECT bot_username FROM telegram_settings WHERE id = 1 AND bot_username <> '' AND function_url <> ''");
            if ($bot === null) fail('Telegram is not set up yet. Ask the AvilonX Super Admin.');
            $code = bin2hex(random_bytes(12));
            q('UPDATE members SET telegram_link_code = ?, telegram_link_expires_at = UTC_TIMESTAMP(6) + INTERVAL 30 MINUTE WHERE id = ?', [$code, $member]);
            return ['url' => "https://t.me/$bot?start=$code", 'bot_username' => $bot];
        },
        'member_telegram_unlink' => function ($a) {
            $member = current_member_id();
            if ($member === null) deny('Member account required.');
            q('UPDATE members SET telegram_chat_id = NULL, telegram_linked_at = NULL, telegram_link_code = NULL WHERE id = ?', [$member]);
            return null;
        },
    ];
}
function telegram_state(): array
{
    require_superadmin();
    $s = row('SELECT * FROM telegram_settings WHERE id = 1') ?? [];
    return ['bot_username' => $s['bot_username'] ?? '', 'function_url' => $s['function_url'] ?? '', 'secret' => $s['secret'] ?? '',
        'linked_members' => (int)val('SELECT COUNT(*) FROM members WHERE telegram_chat_id IS NOT NULL'),
        'sent' => (int)val('SELECT COUNT(*) FROM telegram_outbox WHERE sent_at IS NOT NULL'),
        'failed' => (int)val('SELECT COUNT(*) FROM telegram_outbox WHERE error IS NOT NULL'),
        'last_error' => val('SELECT error FROM telegram_outbox WHERE error IS NOT NULL ORDER BY id DESC LIMIT 1')];
}
