<?php
// Column types of each table (read from MySQL), and how values are sent to the
// pages and read from them.
declare(strict_types=1);

// Times stored without a zone in the Supabase version: sent as "2026-11-26T10:00:00".
const NO_ZONE_COLUMNS = ['release_at_utc', 'received_at_utc', 'server_received_at_utc'];
// Kept as JSON text.
const JSON_COLUMNS = ['race_entries.remarks', 'audit_log.old_data', 'audit_log.new_data'];
// Never sent to the pages.
const HIDDEN_COLUMNS = ['barcode_stickers.scratch_code', 'pigeons.active_nfc_tag', 'rfid_devices.key_hash'];

// ---- Database structure: checked once per code version ------------------------------------
// The first request after an update (or on a new server) checks and upgrades the
// database (missing tables, columns, indexes), notes every table's columns, and leaves
// a marker in the storage folder. Later requests use those notes and run no checks.
const SCHEMA_VERSION = '2026-12-12.1';
function schema_marker(): string
{
    static $file;
    if ($file === null) {
        // The code version: changes when any server file changes (an update).
        $stamp = 0;
        foreach (glob(__DIR__ . '/*.php') ?: [] as $f) $stamp = max($stamp, (int)@filemtime($f));
        $key = md5(SCHEMA_VERSION . '|' . $stamp . '|' . config('db_host') . '|' . config('db_name'));
        $file = rtrim((string)config('storage_dir'), '/\\') . "/.schema-$key.php";
    }
    return $file;
}
// True once the structure is checked for this code version (the marker exists).
function schema_ready(): bool
{
    static $ready = null;
    if ($ready === null) $ready = is_file(schema_marker());
    return $ready;
}
// The notes kept in the marker: every table's columns.
function schema_notes(): array
{
    static $notes = null;
    if ($notes === null) $notes = schema_ready() ? ((@include schema_marker()) ?: []) : [];
    return $notes;
}
// Run on each request: does the checks only when the marker is missing.
function schema_upgrade(): void
{
    if (schema_ready()) return;
    $lock = (bool)val('SELECT GET_LOCK(?, 30)', ['avilonx.schema.' . config('db_name')]);
    try {
        ensure_billing_schema(); ensure_credits_schema(); ensure_member_clubs_schema(); ensure_ops_schema(); ensure_overall_schema(); ensure_handwriting_schema(); ensure_check_sticker_schema(); ensure_offline_clock_schema(); ensure_entry_shares_schema();
        ensure_indexes();
        ensure_pigeon_age_class();
        table_columns('races');   // older databases: lap, end_time
        $cols = [];
        foreach (rows('SELECT TABLE_NAME AS t, COLUMN_NAME AS name, DATA_TYPE AS type, COLUMN_TYPE AS ctype, EXTRA AS extra, IS_NULLABLE AS nullable
                         FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() ORDER BY TABLE_NAME, ORDINAL_POSITION') as $c) {
            $t = $c['t']; unset($c['t']); $cols[$t][] = $c;
        }
        $file = schema_marker();
        $dir = dirname($file);
        if (!is_dir($dir)) @mkdir($dir, 0775, true);
        foreach (glob("$dir/.schema-*.php") ?: [] as $old) @unlink($old);   // markers of older versions
        if (@file_put_contents("$file.tmp", '<?php return ' . var_export($cols, true) . ";\n") !== false) @rename("$file.tmp", $file);
    } finally {
        if ($lock) val('SELECT RELEASE_LOCK(?)', ['avilonx.schema.' . config('db_name')]);
    }
}
// Indexes that make common searches fast (added to older databases too).
function ensure_indexes(): void
{
    // Entries by sticker number (one sticker in several clubs; the sticker scan).
    if (!val("SELECT 1 FROM INFORMATION_SCHEMA.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'race_entries' AND INDEX_NAME = 'race_entries_barcode'")) {
        q('ALTER TABLE race_entries ADD INDEX race_entries_barcode (barcode)');
    }
}

// Band Assignments: each bird can be tagged YB (young bird) or OB (old bird).
function ensure_pigeon_age_class(): void
{
    if (!val("SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'pigeons' AND COLUMN_NAME = 'age_class'")) {
        q("ALTER TABLE pigeons ADD COLUMN age_class VARCHAR(2) NULL AFTER hatch_year, ADD CONSTRAINT pigeons_age_class CHECK (age_class IS NULL OR age_class IN ('YB', 'OB'))");
    }
}

function table_columns(string $table): array
{
    static $cache = [];
    if (!isset($cache[$table])) {
        $noted = schema_notes()[$table] ?? null;
        $list = $noted ?? rows('SELECT COLUMN_NAME AS name, DATA_TYPE AS type, COLUMN_TYPE AS ctype, EXTRA AS extra, IS_NULLABLE AS nullable
                        FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? ORDER BY ORDINAL_POSITION', [$table]);
        if (!$list) fail("Unknown table $table", 'PGRST205', 404);
        // Databases imported before laps were added get the column here.
        if ($table === 'races') {
            $names = array_column($list, 'name');
            if (!in_array('lap', $names, true)) q('ALTER TABLE races ADD COLUMN lap SMALLINT NULL, ADD CONSTRAINT races_lap_range CHECK (lap IS NULL OR lap BETWEEN 1 AND 99)');
            if (!in_array('end_time', $names, true)) q('ALTER TABLE races ADD COLUMN end_time TIME NULL');
            if (!in_array('lap', $names, true) || !in_array('end_time', $names, true)) { $cache = []; return table_columns($table); }
        }
        $cols = [];
        foreach ($list as $c) {
            $kind = 'text';
            $t = strtolower($c['type']);
            if ($t === 'tinyint' && str_contains(strtolower($c['ctype']), 'tinyint(1)')) $kind = 'bool';
            elseif (in_array($t, ['int', 'bigint', 'smallint', 'tinyint', 'mediumint'], true)) $kind = 'int';
            elseif (in_array($t, ['decimal', 'double', 'float'], true)) $kind = 'number';
            elseif ($t === 'datetime' || $t === 'timestamp') $kind = in_array($c['name'], NO_ZONE_COLUMNS, true) ? 'timestamp' : 'timestamptz';
            elseif ($t === 'date') $kind = 'date';
            if (in_array("$table.{$c['name']}", JSON_COLUMNS, true)) $kind = 'json';
            $cols[$c['name']] = [
                'kind' => $kind,
                'generated' => stripos($c['extra'], 'GENERATED') !== false || stripos($c['extra'], 'auto_increment') !== false,
                'hidden' => in_array("$table.{$c['name']}", HIDDEN_COLUMNS, true),
            ];
        }
        $cache[$table] = $cols;
    }
    return $cache[$table];
}

function format_value($value, string $kind)
{
    if ($value === null) return null;
    switch ($kind) {
        case 'bool': return (bool)(int)$value;
        case 'int': return (int)$value;
        case 'number': return (float)$value;
        case 'json': $d = json_decode((string)$value, true); return $d === null && $value !== 'null' ? $value : $d;
        case 'date': return substr((string)$value, 0, 10);
        case 'timestamp':
        case 'timestamptz':
            $d = DateTimeImmutable::createFromFormat('Y-m-d H:i:s.u', strlen((string)$value) > 19 ? (string)$value : $value . '.000000', new DateTimeZone('UTC'));
            if (!$d) return $value;
            $micro = (int)$d->format('u');
            $base = $d->format('Y-m-d\TH:i:s') . ($micro ? '.' . rtrim($d->format('u'), '0') : '');
            return $kind === 'timestamptz' ? $base . '+00:00' : $base;
    }
    return $value;
}
function format_row(string $table, ?array $row, ?array $only = null): ?array
{
    if ($row === null) return null;
    $cols = table_columns($table);
    $out = [];
    foreach ($row as $name => $value) {
        if (!isset($cols[$name]) || $cols[$name]['hidden']) continue;
        if ($only !== null && !in_array($name, $only, true)) continue;
        $out[$name] = format_value($value, $cols[$name]['kind']);
    }
    return $out;
}
// A value from the pages → what MySQL stores.
function db_value($value, string $kind)
{
    if ($value === null) return null;
    switch ($kind) {
        case 'bool': return is_string($value) ? (in_array(strtolower($value), ['true', 't', '1', 'yes'], true) ? 1 : 0) : ($value ? 1 : 0);
        case 'int': if ($value === '') return null; if (!is_numeric($value)) fail("Invalid number: $value"); return (int)$value;
        case 'number': if ($value === '') return null; if (!is_numeric($value)) fail("Invalid number: $value"); return (string)$value;
        case 'json': return is_string($value) ? $value : json_encode($value, JSON_UNESCAPED_UNICODE);
        case 'timestamp':
        case 'timestamptz': return is_string($value) ? to_utc($value) : fail('Invalid date/time.');
        case 'date': if ($value === '') return null; if (!preg_match('/^\d{4}-\d{2}-\d{2}/', (string)$value)) fail("Invalid date: $value"); return substr((string)$value, 0, 10);
    }
    if (is_array($value)) return json_encode($value, JSON_UNESCAPED_UNICODE);
    if (is_bool($value)) return $value ? 'true' : 'false';
    return (string)$value;
}
function column_kind(string $table, string $column): string
{
    $cols = table_columns($table);
    // Hidden columns (secret codes, keys) cannot be read, filtered or sorted on.
    if (!isset($cols[$column]) || $cols[$column]['hidden']) fail("Column $column does not exist on $table", '42703');
    return $cols[$column]['kind'];
}
function quote_ident(string $name): string
{
    if (!preg_match('/^[a-z_][a-z0-9_]*$/', $name)) fail("Bad name: $name", '42703');
    return "`$name`";
}
