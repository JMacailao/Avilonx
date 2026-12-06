<?php
// Handwriting samples from the Scan race sheet: each digit box of a saved row
// (member ID, ring number) as a 28×28 picture with the digit that was saved.
// They teach the digit reader the members' own handwriting
// (tools/digit-model/README.md). Kept per club, newest 20,000.
declare(strict_types=1);

const HANDWRITING_TABLES = [
    "CREATE TABLE IF NOT EXISTS handwriting_samples (
      id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
      club_id BIGINT NOT NULL,
      field VARCHAR(10) NOT NULL,
      digit CHAR(1) NOT NULL,
      read_digit CHAR(1) NULL,
      confidence DECIMAL(5,4) NULL,
      pixels VARCHAR(1100) NOT NULL,
      created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
      KEY handwriting_samples_club (club_id, id),
      CONSTRAINT handwriting_samples_field CHECK (field IN ('member', 'ring')),
      CONSTRAINT handwriting_samples_digit CHECK (digit REGEXP '^[0-9]$')
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci",
];
const HANDWRITING_KEEP = 20000, HANDWRITING_BATCH = 600;

function ensure_handwriting_schema(): void
{
    static $done = false;
    if ($done) return;
    $done = true;
    if (schema_ready()) return;   // checked once per code version (schema.php)
    if (val("SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'handwriting_samples'")) return;
    foreach (HANDWRITING_TABLES as $sql) db()->exec($sql);
}

function handwriting_functions(): array
{
    return [
        // p_samples: [{field: 'member'|'ring', digit: '0'..'9', read: digit read, confidence: 0..1, pixels: base64 of 784 bytes}]
        'save_handwriting_samples' => function ($a) {
            ensure_handwriting_schema();
            if (!can_manage_club_data() || !current_club_id()) deny('Handwriting samples are saved by the club administrator and staff.');
            $club = (int)current_club_id();
            $list = $a['p_samples'] ?? [];
            if (!is_array($list)) fail('p_samples must be a list.');
            $saved = 0;
            foreach (array_slice($list, 0, HANDWRITING_BATCH) as $s) {
                if (!is_array($s)) continue;
                $field = (string)($s['field'] ?? ''); $digit = (string)($s['digit'] ?? ''); $read = isset($s['read']) ? (string)$s['read'] : null;
                $pixels = (string)($s['pixels'] ?? '');
                if (!in_array($field, ['member', 'ring'], true) || !preg_match('/^[0-9]$/', $digit)) continue;
                if ($read !== null && !preg_match('/^[0-9]$/', $read)) $read = null;
                $bytes = base64_decode($pixels, true);
                if ($bytes === false || strlen($bytes) !== 784) continue;
                $conf = is_numeric($s['confidence'] ?? null) ? max(0, min(1, (float)$s['confidence'])) : null;
                q('INSERT INTO handwriting_samples (club_id, field, digit, read_digit, confidence, pixels) VALUES (?, ?, ?, ?, ?, ?)',
                    [$club, $field, $digit, $read, $conf, base64_encode($bytes)]);
                $saved++;
            }
            // Keep the newest HANDWRITING_KEEP of the club.
            $cut = val('SELECT id FROM handwriting_samples WHERE club_id = ? ORDER BY id DESC LIMIT 1 OFFSET ' . HANDWRITING_KEEP, [$club]);
            if ($cut !== null) q('DELETE FROM handwriting_samples WHERE club_id = ? AND id <= ?', [$club, $cut]);
            return ['saved' => $saved];
        },
        // Super Admin: the samples of every club, 5,000 at a time after p_after_id (for training).
        'handwriting_samples_export' => function ($a) {
            ensure_handwriting_schema();
            if (!is_superadmin()) deny('Only the Super Admin can download handwriting samples.');
            $after = max(0, (int)($a['p_after_id'] ?? 0));
            $rows = rows('SELECT id, club_id, field, digit, read_digit, confidence, pixels, created_at FROM handwriting_samples WHERE id > ? ORDER BY id LIMIT 5000', [$after]);
            $total = (int)val('SELECT COUNT(*) FROM handwriting_samples');
            $wrong = (int)val('SELECT COUNT(*) FROM handwriting_samples WHERE read_digit IS NOT NULL AND read_digit <> digit');
            return ['total' => $total, 'misread' => $wrong, 'samples' => array_map(fn($r) => [
                'id' => (int)$r['id'], 'club_id' => (int)$r['club_id'], 'field' => $r['field'], 'digit' => $r['digit'], 'read' => $r['read_digit'],
                'confidence' => $r['confidence'] === null ? null : (float)$r['confidence'], 'pixels' => $r['pixels'], 'created_at' => $r['created_at']], $rows)];
        },
    ];
}
