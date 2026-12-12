<?php
// Overall results (club administrators and staff): a category such as SUPERSET
// (entry code SS) or KNOCKOUT1 (K1) over one or more laps (races), each lap with
// its own speed cutoff and points, computed like the club's Excel workflow
// (MCHPFC race results guide):
//   1. Entries of each lap whose entry remarks include the exact code (CR/SS:
//      tokens split on "/", so OC is not OCP and K1 is not K12).
//   2. One bird = the member's loft name + the ring number (capitals and extra
//      spaces ignored), across laps.
//   3. A clocking at or above the lap's cutoff (m/min) earns the lap's points and
//      its speed; below the cutoff (or not clocked) the bird stays listed with a
//      blank speed and points. Knockout: from that lap the bird is K.O. (red, at
//      the bottom) and later laps do not count.
//   4. Rank by total points, then total speed (highest first): on a tie in points
//      the faster bird is first; the same points and speed share the rank (1, 2, 2, 4).
//      Birds without a valid clocking are listed without a rank. Lap points may differ per
//      lap (e.g. 1.1, 1.2, 1.3 …); totals are added in exact thousandths. A lap may have
//      no points (blank): its valid clock adds only its speed, so a category with no
//      points at all is ranked by total speed.
//   5. Checks: the same bird twice in a lap, and one ring under two lofts, are
//      flagged for review (the first entry is used, nothing is guessed).
// Members (member_overall_*): every category of the clubs they have switched On, with
// only their own birds' rows (rank of all ranked birds, points, laps); other members'
// birds and the admin's checks are never sent.
declare(strict_types=1);

const OVERALL_TABLE = "CREATE TABLE IF NOT EXISTS overall_categories (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  club_id BIGINT NOT NULL,
  name VARCHAR(80) NOT NULL,
  entry_code VARCHAR(60) NOT NULL DEFAULT '',
  remark_id BIGINT NULL,
  kind VARCHAR(10) NOT NULL DEFAULT 'standard',
  laps LONGTEXT NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  UNIQUE KEY overall_categories_name (club_id, name),
  KEY overall_categories_remark (remark_id),
  CONSTRAINT overall_categories_kind CHECK (kind IN ('standard', 'knockout')),
  CONSTRAINT overall_categories_club FOREIGN KEY (club_id) REFERENCES clubs(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci";

function ensure_overall_schema(): void
{
    static $done = false;
    if ($done) return;
    $done = true;
    if (schema_ready()) return;   // checked once per code version (schema.php)
    db()->exec(OVERALL_TABLE);
    // Older tables: the linked entry remark (one per category), longer codes (a remark's label).
    if (!val("SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'overall_categories' AND COLUMN_NAME = 'remark_id'")) {
        db()->exec("ALTER TABLE overall_categories ADD COLUMN remark_id BIGINT NULL AFTER entry_code, ADD KEY overall_categories_remark (remark_id),
                    MODIFY entry_code VARCHAR(60) NOT NULL DEFAULT ''");
    }
    // One remark can feed several categories (SS → SUPER SET and ZTEST SUPERSET): the key
    // made unique in 2026-12 is no longer unique.
    if (val("SELECT 1 FROM INFORMATION_SCHEMA.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'overall_categories' AND INDEX_NAME = 'overall_categories_remark' AND NON_UNIQUE = 0")) {
        db()->exec('ALTER TABLE overall_categories DROP INDEX overall_categories_remark, ADD KEY overall_categories_remark (remark_id)');
    }
    overall_autolink();
}

// ---- The link with Entry remarks ---------------------------------------------------------------
// A category counts the birds whose entry remarks include its linked remark (SS → SUPERSET).
// The category's entry_code is that remark's label (upper case), '' while none is linked.
function overall_remark_code(string $label): string { return strtoupper(trim($label)); }

// Categories made with a typed code: linked to the club's remark of that name (made if missing).
function overall_autolink(?int $club = null): void
{
    $list = rows("SELECT id, club_id, entry_code FROM overall_categories WHERE remark_id IS NULL AND entry_code <> ''" . ($club !== null ? ' AND club_id = ' . $club : ''));
    foreach ($list as $c) overall_link_code((int)$c['id'], (int)$c['club_id'], (string)$c['entry_code']);
}
// Links a category to the club's remark with this code (made if missing). Other categories
// linked to the same remark stay linked: one remark can feed several categories.
function overall_link_code(int $categoryId, int $club, string $code): bool
{
    $code = overall_remark_code($code);
    if ($code === '') return false;
    $remark = row('SELECT id, label FROM entry_remark_options WHERE club_id = ? AND UPPER(TRIM(label)) = ? ORDER BY id LIMIT 1', [$club, $code]);
    if (!$remark) {
        q('INSERT INTO entry_remark_options (club_id, label, sort_order) VALUES (?, ?, ?)', [$club, mb_substr($code, 0, 60), (int)val('SELECT COALESCE(MAX(sort_order), 0) + 1 FROM entry_remark_options WHERE club_id = ?', [$club])]);
        $remark = ['id' => (int)db()->lastInsertId(), 'label' => $code];
    }
    q('UPDATE overall_categories SET remark_id = ?, entry_code = ? WHERE id = ?', [$remark['id'], overall_remark_code($remark['label']), $categoryId]);
    return true;
}
// Entry remarks: link a remark to one more category (a remark can feed several; a category
// has one remark), or unlink it from one category ($unlink) or from all (category null).
// Replacing a category's other remark needs p_replace.
function overall_link_remark(int $remarkId, ?int $categoryId, bool $replace, bool $unlink = false): array
{
    if (!is_app_admin() || current_club_id() === null) deny('Only the club administrator can change the entry remarks.');
    ensure_overall_schema();
    $club = (int)current_club_id();
    $remark = row('SELECT * FROM entry_remark_options WHERE id = ? AND club_id = ?', [$remarkId, $club]);
    if (!$remark) fail('Remark not found.', '22023', 404);
    return transaction(function () use ($club, $remark, $categoryId, $replace, $unlink) {
        $linked = fn() => array_map('intval', array_column(rows('SELECT id FROM overall_categories WHERE remark_id = ? ORDER BY name', [$remark['id']]), 'id'));
        if ($categoryId === null) {
            q("UPDATE overall_categories SET remark_id = NULL, entry_code = '', updated_at = UTC_TIMESTAMP(6) WHERE remark_id = ? AND club_id = ?", [$remark['id'], $club]);
            return ['remark_id' => (int)$remark['id'], 'category_ids' => []];
        }
        $cat = row('SELECT oc.id, oc.name, oc.remark_id, r.label AS remark_label FROM overall_categories oc LEFT JOIN entry_remark_options r ON r.id = oc.remark_id
                     WHERE oc.id = ? AND oc.club_id = ? FOR UPDATE', [$categoryId, $club]);
        if (!$cat) fail('Category not found.', '22023', 404);
        $same = (int)$cat['remark_id'] === (int)$remark['id'];
        if ($unlink) {
            if ($same) q("UPDATE overall_categories SET remark_id = NULL, entry_code = '', updated_at = UTC_TIMESTAMP(6) WHERE id = ?", [$cat['id']]);
            return ['remark_id' => (int)$remark['id'], 'category_ids' => $linked()];
        }
        if ($same) return ['remark_id' => (int)$remark['id'], 'category_ids' => $linked()];
        if (!$replace && $cat['remark_id'] !== null) fail("{$cat['name']} is linked to the remark {$cat['remark_label']}. Replace it with {$remark['label']}?", 'P0010', 409);
        q('UPDATE overall_categories SET remark_id = ?, entry_code = ?, updated_at = UTC_TIMESTAMP(6) WHERE id = ?', [$remark['id'], overall_remark_code($remark['label']), $cat['id']]);
        return ['remark_id' => (int)$remark['id'], 'category_ids' => $linked()];
    });
}
// A linked remark cannot be deleted (unlink it first).
function overall_remark_delete_lock(array $old): void
{
    try { $cats = array_column(rows('SELECT name FROM overall_categories WHERE remark_id = ? ORDER BY name', [$old['id']]), 'name'); } catch (Throwable $e) { return; }
    if ($cats) fail("The remark {$old['label']} is linked to the overall categor" . (count($cats) === 1 ? 'y ' : 'ies ') . implode(', ', $cats) . '. Unlink it on Entry remarks first.', 'P0001');
}
// A remark renamed: its category's code follows, and so do the race entries of the club that
// carry it (also inside "CR/SS"), so no bird drops out of the overall results.
function overall_remark_renamed(array $new, array $old): void
{
    $from = trim((string)$old['label']); $to = trim((string)$new['label']);
    if ($from === $to || $from === '') return;
    $key = overall_remark_code($from);
    try { q('UPDATE overall_categories SET entry_code = ? WHERE remark_id = ?', [overall_remark_code($to), $new['id']]); } catch (Throwable $e) { /* overall not set up */ }
    foreach (rows("SELECT e.id, e.remarks FROM race_entries e JOIN races r ON r.id = e.race_id WHERE r.club_id = ? AND e.remarks IS NOT NULL AND e.remarks NOT IN ('', '[]')", [$new['club_id']]) as $e) {
        $list = json_decode((string)$e['remarks'], true);
        if (!is_array($list)) continue;
        $changed = false;
        $out = array_map(function ($item) use ($key, $to, &$changed) {
            $parts = array_map(function ($t) use ($key, $to, &$changed) {
                if (overall_remark_code($t) === $key) { $changed = true; return $to; }
                return trim($t);
            }, explode('/', (string)$item));
            return implode('/', $parts);
        }, $list);
        if ($changed) q('UPDATE race_entries SET remarks = ? WHERE id = ?', [json_encode(array_values($out), JSON_UNESCAPED_UNICODE), $e['id']]);
    }
}

// The member rows of the signed-in member, in the clubs they have switched On.
function member_overall_ids(): array
{
    member_user();
    ensure_overall_schema();
    return array_values(array_filter(array_map('intval', current_member_ids())));
}

function overall_club(): int
{
    if (!can_manage_club_data() || current_club_id() === null) deny('Club administrator or staff account required.');
    ensure_overall_schema();
    return (int)current_club_id();
}

// "SS", " ss " → "SS"; a code is one token (no slash or spaces).
function overall_code(?string $code): string
{
    $c = strtoupper(trim((string)$code));
    if ($c === '' || strlen($c) > 20 || !preg_match('/^[A-Z0-9_.+-]+$/', $c)) fail('Entry code: one code such as SS, CR, K1 or 3L (letters and numbers, no spaces or slashes).');
    return $c;
}
// The entry codes of an entry: its remarks, each split on "/" (exact tokens).
function overall_tokens($remarks): array
{
    $list = is_array($remarks) ? $remarks : (json_decode((string)$remarks, true) ?: []);
    $out = [];
    foreach ($list as $r) foreach (explode('/', (string)$r) as $t) { $t = strtoupper(trim($t)); if ($t !== '') $out[$t] = true; }
    return array_keys($out);
}
function overall_key_text(?string $text): string { return strtoupper(trim((string)preg_replace('/\s+/u', ' ', (string)$text))); }

// Checks and cleans a category's laps: [{race_id, cutoff, points}], races of this club, each once.
// Points may be blank (null): that lap counts speed only.
// A lap without a race (race_id null) is Auto: it takes the next race where a bird is entered
// with the category's remark on Race entries (overall_resolve_laps).
function overall_laps($laps, int $club): array
{
    if (!is_array($laps) || !$laps) fail('Add at least one lap (a race).');
    if (count($laps) > 20) fail('At most 20 laps.');
    $out = []; $seen = [];
    foreach (array_values($laps) as $i => $l) {
        $race = (int)($l['race_id'] ?? 0); $n = $i + 1;
        if ($race > 0) {
            if (!val('SELECT 1 FROM races WHERE id = ? AND club_id = ?', [$race, $club])) fail("Lap $n: choose a race of your club, or Auto.");
            if (isset($seen[$race])) fail("Lap $n: that race is already lap {$seen[$race]}.");
            $seen[$race] = $n;
        }
        $cutoff = $l['cutoff'] ?? null; $points = $l['points'] ?? null;
        if (!is_numeric($cutoff) || (float)$cutoff < 0 || (float)$cutoff > 5000) fail("Lap $n: the cutoff is a speed in m/min, for example 700 or 800.");
        if ($points === '' || (is_numeric($points) && (float)$points == 0)) $points = null;
        if ($points !== null && (!is_numeric($points) || (float)$points < 0 || (float)$points > 100)) fail("Lap $n: points per valid clock, for example 1.0 or 1.3, or leave it blank to rank by speed.");
        $out[] = ['race_id' => $race > 0 ? $race : null, 'cutoff' => round((float)$cutoff, 3), 'points' => $points === null ? null : round((float)$points, 3)];
    }
    return $out;
}

// The club's races (not practice) where a bird is entered with this code, in race date order:
// [race_id => order key]. $extra: a race to place in that order as well (Race entries asks
// which lap it would become).
function overall_code_races(int $club, string $code, ?int $extra = null): array
{
    if ($code === '') return [];
    $like = '%' . addcslashes($code, '%_\\') . '%';
    $out = [];
    foreach (rows("SELECT r.id, e.remarks, COALESCE(r.release_at_utc, r.open_date, r.created_at) AS k FROM races r JOIN race_entries e ON e.race_id = r.id
                    WHERE r.club_id = ? AND r.is_practice = 0 AND e.remarks LIKE ?", [$club, $like]) as $e) {
        if (!isset($out[(int)$e['id']]) && in_array($code, overall_tokens($e['remarks']), true)) $out[(int)$e['id']] = (string)$e['k'];
    }
    if ($extra && !isset($out[$extra])) {
        $k = val('SELECT COALESCE(release_at_utc, open_date, created_at) FROM races WHERE id = ? AND club_id = ? AND is_practice = 0', [$extra, $club]);
        if ($k !== null && $k !== false) $out[$extra] = (string)$k;
    }
    uksort($out, fn($a, $b) => [$out[$a], $a] <=> [$out[$b], $b]);
    return $out;
}
// A category's laps with the race of each Auto lap filled in: the races where a bird is
// entered with its remark, in date order, that are not already a lap. 'auto' marks those laps;
// one not raced yet has race_id null. A lap's race that was deleted is left out. $over gets
// the races with the remark that came after the last lap (they do not count).
function overall_resolve_laps(array $c, ?int $extra = null, ?array &$over = null): array
{
    $club = (int)$c['club_id'];
    $laps = [];
    foreach (json_decode((string)$c['laps'], true) ?: [] as $i => $l) {
        $race = (int)($l['race_id'] ?? 0);
        if ($race > 0 && !val('SELECT 1 FROM races WHERE id = ? AND club_id = ?', [$race, $club])) continue;
        $laps[] = ['race_id' => $race > 0 ? $race : null, 'cutoff' => $l['cutoff'], 'points' => $l['points'], 'auto' => $race <= 0, 'index' => $i];
    }
    $over = [];
    if (!array_filter($laps, fn($l) => $l['auto'])) return $laps;
    $fixed = array_flip(array_filter(array_column($laps, 'race_id')));
    $free = array_values(array_filter(array_keys(overall_code_races($club, (string)$c['entry_code'], $extra)), fn($id) => !isset($fixed[$id])));
    foreach ($laps as &$l) if ($l['auto'] && $free) $l['race_id'] = array_shift($free);
    unset($l);
    $over = $free;
    return $laps;
}

function overall_category_out(array $r): array
{
    $remark = !empty($r['remark_id']) ? row('SELECT id, label, is_active FROM entry_remark_options WHERE id = ?', [$r['remark_id']]) : null;
    return ['id' => (int)$r['id'], 'name' => $r['name'], 'entry_code' => $r['entry_code'], 'kind' => $r['kind'],
        'remark_id' => $remark ? (int)$remark['id'] : null, 'remark_label' => $remark['label'] ?? null, 'remark_hidden' => $remark ? !(int)$remark['is_active'] : false,
        'laps' => json_decode((string)$r['laps'], true) ?: [], 'updated_at' => format_value($r['updated_at'], 'timestamptz'),
        // The race each Auto lap took from Race entries (lap index => race), for the form.
        'auto_races' => (object)array_column(array_map(fn($l) => ['index' => $l['index'], 'race' => ['race_id' => $l['race_id'], 'race_name' => val('SELECT name FROM races WHERE id = ?', [$l['race_id']])]],
            array_filter(overall_resolve_laps($r), fn($l) => $l['auto'] && $l['race_id'])), 'race', 'index')];
}

// Race entries: the categories this race is a lap of (with a linked remark): the lap, the
// minimum speed, how many birds are entered with the remark here and in the lap before, and
// the birds that had it in an earlier lap (ticked by themselves when entered again; a warning
// when entered here without it).
function overall_race_laps(int $raceId): array
{
    $club = overall_club();
    if (!val('SELECT 1 FROM races WHERE id = ? AND club_id = ?', [$raceId, $club])) return [];
    $entriesOf = function (int $race) {
        static $cache = [];
        return $cache[$race] ??= rows('SELECT e.id, e.member_id, e.pigeon_ring, e.remarks, m.full_name, m.member_no FROM race_entries e JOIN members m ON m.id = e.member_id WHERE e.race_id = ?', [$race]);
    };
    $key = fn($e) => $e['member_id'] . '|' . overall_key_text($e['pigeon_ring']);
    $out = [];
    $lapOf = function (array $laps) use ($raceId) { foreach ($laps as $i => $l) if ((int)($l['race_id'] ?? 0) === $raceId) return $i; return null; };
    foreach (rows("SELECT * FROM overall_categories WHERE club_id = ? AND entry_code <> '' ORDER BY name", [$club]) as $c) {
        $code = $c['entry_code'];
        $laps = overall_resolve_laps($c);
        $at = $lapOf($laps); $state = 'lap';
        // Not a lap yet: with an Auto lap free, this race becomes the next lap when a bird is
        // entered here with the remark; with every lap taken, the remark here does not count.
        if ($at === null) {
            if (!array_filter($laps, fn($l) => $l['auto'])) continue;
            $try = overall_resolve_laps($c, $raceId);
            $at = $lapOf($try);
            if ($at !== null) { $laps = $try; $state = 'next'; }
            elseif (val('SELECT is_practice FROM races WHERE id = ?', [$raceId])) continue;
            else {
                $remark = $c['remark_id'] ? val('SELECT label FROM entry_remark_options WHERE id = ?', [$c['remark_id']]) : null;
                $here = array_filter($entriesOf($raceId), fn($e) => in_array($code, overall_tokens($e['remarks']), true));
                $out[] = ['category_id' => (int)$c['id'], 'name' => $c['name'], 'kind' => $c['kind'], 'remark' => $remark ?? $code, 'code' => $code, 'state' => 'full',
                    'lap' => null, 'laps' => count($laps), 'min_speed' => null, 'points' => null, 'entered' => count($here), 'entered_before' => null,
                    'earlier_birds' => [], 'missing' => [], 'not_entered' => 0];
                continue;
            }
        }
        $with = fn(array $list) => array_values(array_filter($list, fn($e) => in_array($code, overall_tokens($e['remarks']), true)));
        $here = $entriesOf($raceId);
        $earlier = [];
        for ($i = 0; $i < $at; $i++) if ($laps[$i]['race_id']) foreach ($with($entriesOf((int)$laps[$i]['race_id'])) as $e) $earlier[$key($e)] ??= ['member_id' => (int)$e['member_id'], 'pigeon_ring' => $e['pigeon_ring'], 'member' => trim($e['member_no'] . ' · ' . $e['full_name'])];
        $hereKeys = []; $missing = [];
        foreach ($here as $e) {
            $hereKeys[$key($e)] = true;
            if (isset($earlier[$key($e)]) && !in_array($code, overall_tokens($e['remarks']), true)) $missing[] = ['pigeon_ring' => $e['pigeon_ring'], 'member' => trim($e['member_no'] . ' · ' . $e['full_name']), 'entry_id' => (int)$e['id']];
        }
        $remark = $c['remark_id'] ? val('SELECT label FROM entry_remark_options WHERE id = ?', [$c['remark_id']]) : null;
        $out[] = ['category_id' => (int)$c['id'], 'name' => $c['name'], 'kind' => $c['kind'], 'remark' => $remark ?? $code, 'code' => $code,
            'state' => $state, 'auto' => (bool)$laps[$at]['auto'], 'lap' => $at + 1, 'laps' => count($laps), 'min_speed' => (float)($laps[$at]['cutoff'] ?? 0), 'points' => isset($laps[$at]['points']) ? (float)$laps[$at]['points'] : null,
            'entered' => count($with($here)), 'entered_before' => $at > 0 && $laps[$at - 1]['race_id'] ? count($with($entriesOf((int)$laps[$at - 1]['race_id']))) : null,
            'earlier_birds' => array_values($earlier), 'missing' => $missing,
            'not_entered' => count(array_filter(array_keys($earlier), fn($k) => !isset($hereKeys[$k])))];
    }
    return $out;
}

// ---- The computation ---------------------------------------------------------------------
function overall_compute(int $club, string $code, string $kind, array $laps): array
{
    $knockout = $kind === 'knockout';
    $lapInfo = []; $birds = []; $flags = []; $ringLofts = [];
    foreach ($laps as $i => $l) {
        // An Auto lap not raced yet: no race until a bird is entered with the remark.
        $pending = empty($l['race_id']);
        $race = $pending ? null : row('SELECT id, name, lap, release_at_utc, status, requires_show_up FROM races WHERE id = ? AND club_id = ?', [$l['race_id'], $club]);
        $info = ['lap' => $i + 1, 'race_id' => $pending ? null : (int)$l['race_id'], 'race_name' => $pending ? 'Next race' : ($race['name'] ?? '(deleted race)'),
            'auto' => !empty($l['auto']), 'pending' => $pending, 'race_lap' => $race && $race['lap'] !== null ? (int)$race['lap'] : null,
            'cutoff' => (float)$l['cutoff'], 'points' => isset($l['points']) ? (float)$l['points'] : null, 'released' => $race !== null && $race['release_at_utc'] !== null,
            'release_at_utc' => $race ? format_value($race['release_at_utc'], 'timestamp') : null, 'found' => 0, 'valid' => 0, 'below' => 0, 'not_clocked' => 0, 'entries' => 0, 'codes' => []];
        if ($race) {
            $entries = rows("SELECT e.id, e.pigeon_ring, e.remarks, e.distance_m, m.id AS member_id, m.loft_name, c.received_at_utc, c.verification
                               FROM race_entries e JOIN members m ON m.id = e.member_id
                               LEFT JOIN clock_events c ON c.race_entry_id = e.id
                              WHERE e.race_id = ? ORDER BY e.id", [$race['id']]);
            $inLap = [];
            foreach ($entries as $e) {
                $tokens = overall_tokens($e['remarks']);
                foreach ($tokens as $t) $info['codes'][$t] = ($info['codes'][$t] ?? 0) + 1;
                $info['entries']++;
                if (!in_array($code, $tokens, true)) continue;
                $loft = trim((string)$e['loft_name']); $ring = trim((string)$e['pigeon_ring']);
                $key = overall_key_text($loft) . '|' . overall_key_text($ring);
                if (isset($inLap[$key])) { $flags[] = "Lap {$info['lap']}: ring $ring ($loft) is entered twice with $code. The first entry is used; check the entries."; continue; }
                $inLap[$key] = true;
                $ringLofts[overall_key_text($ring)][overall_key_text($loft)] = "$ring ($loft)";
                $info['found']++;
                // Speed from the release to the clocking (a rejected clocking, or a provisional one in a
                // closed race that needed Show up, is no clocking), as on the public results.
                $speed = null;
                $dq = $e['verification'] === 'provisional' && $race['status'] === 'closed' && (int)$race['requires_show_up'] === 1;
                if ($race['release_at_utc'] !== null && $e['received_at_utc'] !== null && $e['verification'] !== 'rejected' && !$dq) {
                    $seconds = seconds_between($race['release_at_utc'], $e['received_at_utc']);
                    if ($seconds > 0) $speed = round((float)$e['distance_m'] * 60 / $seconds, 3);
                }
                $ok = $speed !== null && $speed >= $info['cutoff'];
                if ($info['released']) {
                    if ($ok) $info['valid']++; elseif ($speed !== null) $info['below']++; else $info['not_clocked']++;
                }
                // member_id: whose bird it is (the member's Overall results show their own birds only).
                $birds[$key] ??= ['member_id' => (int)$e['member_id'], 'loft_name' => $loft, 'ring' => $ring, 'laps' => []];
                $birds[$key]['laps'][$i] = ['entered' => true, 'clocked_speed' => $speed, 'ok' => $ok];
            }
        }
        // The codes these entries do have (most used first), to explain an empty standing.
        arsort($info['codes']);
        $info['codes'] = (object)$info['codes'];
        $lapInfo[] = $info;
    }
    foreach ($ringLofts as $lofts) if (count($lofts) > 1) $flags[] = 'Ring ' . implode(' and ', array_values($lofts)) . ': the same ring under different lofts. Check the loft names.';

    $rows = [];
    foreach ($birds as $b) {
        // Totals in whole thousandths: 1.1 + 1.2 is exactly 2.3, so equal points tie and the speed decides.
        $cells = []; $pointsMilli = 0; $speedMilli = 0; $valid = 0; $ko = null; $started = false;
        foreach ($lapInfo as $i => $info) {
            $lap = $b['laps'][$i] ?? null;
            $cell = ['speed' => null, 'points' => null, 'entered' => $lap !== null, 'note' => null];
            if ($lap !== null) $started = true;
            if (!$info['released']) { $cell['note'] = $lap ? 'not raced yet' : null; $cells[] = $cell; continue; }
            if ($knockout && $ko !== null) { $cell['note'] = 'K.O.'; $cells[] = $cell; continue; }
            if ($lap && $lap['ok']) {
                $cell['speed'] = $lap['clocked_speed']; $cell['points'] = $info['points'];
                $pointsMilli += (int)round(($info['points'] ?? 0) * 1000); $speedMilli += (int)round($lap['clocked_speed'] * 1000); $valid++;
            } else {
                $cell['note'] = !$lap ? 'not entered' : ($lap['clocked_speed'] === null ? 'no clocking' : 'below cutoff');
                // Knockout: from the bird's first lap, a lap without a valid clocking puts it out.
                if ($knockout && $started) { $ko = $info['lap']; $cell['note'] = 'K.O.'; }
            }
            $cells[] = $cell;
        }
        $rows[] = ['member_id' => $b['member_id'], 'rank' => null, 'status' => $knockout ? ($ko === null ? 'live' : 'ko') : null, 'ko_lap' => $ko,
            'loft_name' => $b['loft_name'], 'ring' => $b['ring'], 'laps' => $cells,
            'total_points' => $pointsMilli / 1000, 'total_speed' => $speedMilli / 1000, 'valid' => $valid];
    }
    // Total points, then total speed (highest first); knockout: LIVE before K.O.
    usort($rows, fn($a, $b) => [$a['status'] === 'ko', -$a['total_points'], -$a['total_speed'], overall_key_text($a['loft_name']), overall_key_text($a['ring'])]
                            <=> [$b['status'] === 'ko', -$b['total_points'], -$b['total_speed'], overall_key_text($b['loft_name']), overall_key_text($b['ring'])]);
    $rank = 0; $prev = null;
    foreach ($rows as $pos => &$r) {
        if ($r['status'] === 'ko' || $r['valid'] === 0) continue;
        $tie = [$r['total_points'], $r['total_speed']];
        if ($tie !== $prev) $rank = $pos + 1;
        $r['rank'] = $rank; $prev = $tie;
    }
    unset($r);
    return ['entry_code' => $code, 'kind' => $kind, 'laps' => $lapInfo, 'rows' => $rows, 'flags' => array_values(array_unique($flags)),
        'counts' => ['birds' => count($rows), 'ranked' => count(array_filter($rows, fn($r) => $r['rank'] !== null)),
                     'ko' => count(array_filter($rows, fn($r) => $r['status'] === 'ko'))]];
}

function overall_functions(): array
{
    return [
        'admin_overall_categories' => function ($a) {
            $club = overall_club();
            overall_autolink($club);
            return array_map('overall_category_out', rows('SELECT * FROM overall_categories WHERE club_id = ? ORDER BY name', [$club]));
        },
        'admin_save_overall_category' => function ($a) {
            $club = overall_club();
            $name = trim((string)($a['p_name'] ?? ''));
            if (mb_strlen($name) < 1 || mb_strlen($name) > 80) fail('Give the category a name, for example SUPERSET or KNOCKOUT1.');
            // The birds of a category: the entry remark linked to it on Entry remarks. (An entry
            // code sent here, as before, links the remark of that name, made if missing.)
            $typed = trim((string)($a['p_entry_code'] ?? '')) !== '' ? overall_code($a['p_entry_code']) : null;
            $kind = ($a['p_kind'] ?? 'standard') === 'knockout' ? 'knockout' : 'standard';
            $laps = json_encode(overall_laps($a['p_laps'] ?? null, $club));
            $id = isset($a['p_id']) && $a['p_id'] !== null ? (int)$a['p_id'] : null;
            if (val('SELECT 1 FROM overall_categories WHERE club_id = ? AND name = ? AND NOT (id <=> ?)', [$club, $name, $id])) fail("There is already a category named $name.", '23505', 409);
            if ($id !== null) {
                if (!val('SELECT 1 FROM overall_categories WHERE id = ? AND club_id = ?', [$id, $club])) fail('Category not found.', '22023', 404);
                q('UPDATE overall_categories SET name = ?, kind = ?, laps = ?, updated_at = UTC_TIMESTAMP(6) WHERE id = ?', [$name, $kind, $laps, $id]);
            } else {
                q("INSERT INTO overall_categories (club_id, name, entry_code, kind, laps) VALUES (?, ?, '', ?, ?)", [$club, $name, $kind, $laps]);
                $id = (int)db()->lastInsertId();
            }
            if ($typed !== null && $typed !== (string)val('SELECT entry_code FROM overall_categories WHERE id = ?', [$id])) {
                q("UPDATE overall_categories SET remark_id = NULL, entry_code = '' WHERE id = ?", [$id]);
                overall_link_code($id, $club, $typed);
            }
            return overall_category_out(row('SELECT * FROM overall_categories WHERE id = ?', [$id]));
        },
        // Entry remarks: link a remark to one more category; p_unlink: unlink it from that
        // category; p_category_id null: unlink it from all.
        'admin_link_remark_overall' => fn($a) => overall_link_remark((int)($a['p_remark_id'] ?? 0),
            isset($a['p_category_id']) && $a['p_category_id'] !== null && $a['p_category_id'] !== '' ? (int)$a['p_category_id'] : null, !empty($a['p_replace']), !empty($a['p_unlink'])),
        // Race entries: the overall categories this race is a lap of, with their birds.
        'admin_race_overall_laps' => fn($a) => overall_race_laps((int)($a['p_race_id'] ?? 0)),
        // Duplicate a saved category: the same kind, laps and linked remark, named
        // "<name> copy 1" (or the next free number: copy 2, copy 3, ...).
        'admin_duplicate_overall_category' => function ($a) {
            $club = overall_club();
            return transaction(function () use ($a, $club) {
                $c = row('SELECT * FROM overall_categories WHERE id = ? AND club_id = ?', [(int)($a['p_id'] ?? 0), $club]);
                if (!$c) fail('Category not found.', '22023', 404);
                $base = preg_replace('/ copy \d+$/u', '', (string)$c['name']);
                $taken = array_flip(array_map('mb_strtolower', array_column(rows('SELECT name FROM overall_categories WHERE club_id = ?', [$club]), 'name')));
                for ($n = 1; ; $n++) {
                    $suffix = " copy $n";
                    $name = mb_substr($base, 0, 80 - mb_strlen($suffix)) . $suffix;
                    if (!isset($taken[mb_strtolower($name)])) break;
                }
                q('INSERT INTO overall_categories (club_id, name, entry_code, remark_id, kind, laps) VALUES (?, ?, ?, ?, ?, ?)',
                    [$club, $name, $c['entry_code'], $c['remark_id'], $c['kind'], $c['laps']]);
                return overall_category_out(row('SELECT * FROM overall_categories WHERE id = ?', [(int)db()->lastInsertId()]));
            });
        },
        'admin_delete_overall_category' => function ($a) {
            $club = overall_club();
            q('DELETE FROM overall_categories WHERE id = ? AND club_id = ?', [(int)($a['p_id'] ?? 0), $club]);
            return null;
        },
        // ---- Members ----
        'member_overall_categories' => function ($a) {
            $ids = member_overall_ids();
            if (!$ids) return [];
            $in = implode(',', $ids);
            return array_map(fn($r) => ['id' => (int)$r['id'], 'name' => $r['name'], 'entry_code' => $r['entry_code'], 'kind' => $r['kind'],
                    'club_id' => (int)$r['club_id'], 'club_name' => $r['club_name'], 'laps' => count(json_decode((string)$r['laps'], true) ?: [])],
                rows("SELECT oc.*, c.name AS club_name FROM overall_categories oc JOIN clubs c ON c.id = oc.club_id
                       WHERE oc.club_id IN (SELECT club_id FROM members WHERE id IN ($in)) ORDER BY c.name, oc.name"));
        },
        'member_overall_results' => function ($a) {
            $ids = member_overall_ids();
            $c = row('SELECT oc.*, c.name AS club_name FROM overall_categories oc JOIN clubs c ON c.id = oc.club_id WHERE oc.id = ?', [(int)($a['p_id'] ?? 0)]);
            // The member's own member rows in that club (a club switched Off, or not theirs: refused).
            $mine = $c && $ids ? array_map('intval', array_column(rows('SELECT id FROM members WHERE club_id = ? AND id IN (' . implode(',', $ids) . ')', [(int)$c['club_id']]), 'id')) : [];
            if (!$c || !$mine) fail('Category not found.', '22023', 404);
            $r = overall_compute((int)$c['club_id'], $c['entry_code'], $c['kind'], overall_resolve_laps($c));
            $rows = array_values(array_map(function ($x) { unset($x['member_id']); return $x; },
                array_filter($r['rows'], fn($x) => in_array($x['member_id'], $mine, true))));
            return ['category' => ['id' => (int)$c['id'], 'name' => $c['name'], 'entry_code' => $c['entry_code'], 'kind' => $c['kind'], 'club_name' => $c['club_name']],
                'laps' => array_map(fn($l) => array_intersect_key($l, array_flip(['lap', 'race_name', 'race_lap', 'cutoff', 'points', 'released', 'release_at_utc', 'pending'])), $r['laps']),
                'rows' => $rows, 'counts' => $r['counts']];
        },
        // A saved category (p_id), or one not saved yet (p_entry_code, p_kind, p_laps).
        'admin_overall_results' => function ($a) {
            $club = overall_club();
            if (isset($a['p_id']) && $a['p_id'] !== null) {
                $c = row('SELECT * FROM overall_categories WHERE id = ? AND club_id = ?', [(int)$a['p_id'], $club]);
                if (!$c) fail('Category not found.', '22023', 404);
                $r = overall_compute($club, $c['entry_code'], $c['kind'], overall_resolve_laps($c, null, $over));
                if ($over) $r['flags'][] = ($c['remark_id'] ? val('SELECT label FROM entry_remark_options WHERE id = ?', [$c['remark_id']]) : $c['entry_code']) . ' is ticked in more races than ' . $c['name'] . ' has laps: '
                    . implode(', ', array_map(fn($id) => val('SELECT name FROM races WHERE id = ?', [$id]), $over)) . ' do' . (count($over) === 1 ? 'es' : '') . " not count. Add a lap, or untick it there.";
                if ($c['entry_code'] === '') array_unshift($r['flags'], "No entry remark is linked to {$c['name']} yet: no bird counts. Link one on Entry remarks (for example SS → {$c['name']}).");
                return ['category' => overall_category_out($c)] + $r;
            }
            $code = trim((string)($a['p_entry_code'] ?? '')) !== '' ? overall_code($a['p_entry_code']) : '';
            $laps = overall_resolve_laps(['club_id' => $club, 'entry_code' => $code, 'laps' => json_encode(overall_laps($a['p_laps'] ?? null, $club))]);
            return ['category' => null] + overall_compute($club, $code, ($a['p_kind'] ?? '') === 'knockout' ? 'knockout' : 'standard', $laps);
        },
    ];
}
