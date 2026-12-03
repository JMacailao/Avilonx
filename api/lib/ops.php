<?php
// Running AvilonX safely on a host (Hostinger): login lockout, emails to the
// Super Admin when the server has an error, the server checks on Setup, the
// nightly backup, the app's notification inbox and one-time sign-in links
// (the app opens a website page already signed in).
declare(strict_types=1);

const OPS_TABLES = [
    "CREATE TABLE IF NOT EXISTS login_attempts (
      attempt_key VARCHAR(190) NOT NULL PRIMARY KEY,
      failed INT NOT NULL DEFAULT 0,
      first_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
      locked_until DATETIME(6) NULL
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci",
    "CREATE TABLE IF NOT EXISTS app_notifications (
      id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
      user_id CHAR(36) NOT NULL,
      title VARCHAR(120) NOT NULL,
      body VARCHAR(400) NOT NULL,
      url VARCHAR(300) NULL,
      tag VARCHAR(60) NULL,
      created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
      KEY app_notifications_user (user_id, id)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci",
    "CREATE TABLE IF NOT EXISTS login_links (
      token_hash CHAR(64) NOT NULL PRIMARY KEY,
      user_id CHAR(36) NOT NULL,
      target VARCHAR(200) NOT NULL,
      expires_at DATETIME(6) NOT NULL,
      used_at DATETIME(6) NULL
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci",
];
const LOGIN_LIMIT_USER = 5, LOGIN_LIMIT_IP = 20, LOGIN_LOCK_MINUTES = 15;

function ensure_ops_schema(): void
{
    static $done = false;
    if ($done) return;
    $done = true;
    if (val("SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'login_links'")) return;
    foreach (OPS_TABLES as $sql) db()->exec($sql);
}

function client_ip(): string { return substr((string)($_SERVER['REMOTE_ADDR'] ?? 'cli'), 0, 64); }

// ---- Login lockout: 5 wrong passwords for a username (20 from one address) lock it for 15 minutes.
function login_locked(string $username): ?string
{
    ensure_ops_schema();
    foreach (["u:$username", 'ip:' . client_ip()] as $key) {
        $until = val('SELECT locked_until FROM login_attempts WHERE attempt_key = ? AND locked_until > UTC_TIMESTAMP(6)', [$key]);
        if ($until) {
            $minutes = max(1, (int)ceil((strtotime($until . ' UTC') - time()) / 60));
            return "Too many wrong passwords. Try again in $minutes minute" . ($minutes === 1 ? '' : 's') . ', or use Forgot password?';
        }
    }
    return null;
}
function login_failed(string $username): void
{
    ensure_ops_schema();
    foreach (["u:$username" => LOGIN_LIMIT_USER, 'ip:' . client_ip() => LOGIN_LIMIT_IP] as $key => $limit) {
        // A new count after 15 minutes without trouble.
        q('INSERT INTO login_attempts (attempt_key, failed, first_at) VALUES (?, 1, UTC_TIMESTAMP(6))
           ON DUPLICATE KEY UPDATE failed = IF(first_at < UTC_TIMESTAMP(6) - INTERVAL ' . LOGIN_LOCK_MINUTES . ' MINUTE, 1, failed + 1),
             first_at = IF(first_at < UTC_TIMESTAMP(6) - INTERVAL ' . LOGIN_LOCK_MINUTES . ' MINUTE, UTC_TIMESTAMP(6), first_at)', [$key]);
        q('UPDATE login_attempts SET locked_until = UTC_TIMESTAMP(6) + INTERVAL ' . LOGIN_LOCK_MINUTES . ' MINUTE, failed = 0, first_at = UTC_TIMESTAMP(6)
           WHERE attempt_key = ? AND failed >= ?', [$key, $limit]);
    }
}
function login_succeeded(string $username): void
{
    ensure_ops_schema();
    q('DELETE FROM login_attempts WHERE attempt_key = ?', ["u:$username"]);
}

// ---- Error alerts: the Super Admin gets an email (at most one every 30 minutes).
function alert_server_error(Throwable $e, string $route): void
{
    try {
        $flag = rtrim((string)config('storage_dir'), '/\\') . '/.error-alert-at';
        if (is_file($flag) && time() - (int)@filemtime($flag) < 1800) return;
        if (!function_exists('email_ready') || !email_ready()) return;
        $to = val("SELECT p.email FROM app_profiles p WHERE p.role = 'superadmin' AND p.email IS NOT NULL AND p.email_confirmed_at IS NOT NULL LIMIT 1");
        if (!$to) return;
        @touch($flag);
        $where = basename($e->getFile()) . ':' . $e->getLine();
        send_email((string)$to, 'AvilonX server error', email_html('Server error on AvilonX', [
            'The server could not answer a request. Members may have seen "Server error".',
            '<strong>What:</strong> ' . htmlspecialchars(mb_substr($e->getMessage(), 0, 300)),
            '<strong>Where:</strong> ' . htmlspecialchars($where) . ' · request ' . htmlspecialchars($route),
            'More errors in the next 30 minutes are not emailed; see the PHP error log on the host.',
        ], 'Open AvilonX', rtrim((string)config('site_url'), '/') . '/pages/superadmin/setup/index.html', 'Sent by your AvilonX server.'));
    } catch (Throwable $ignored) {
        error_log('AvilonX error alert not sent: ' . $ignored->getMessage());
    }
}

// ---- Server checks (Super Admin → Setup) --------------------------------------------------
function backup_dir(): string
{
    $dir = (string)(config('backup_dir') ?: dirname(rtrim((string)config('storage_dir'), '/\\')) . '/backups');
    return rtrim($dir, '/\\');
}
function last_backup(): ?array
{
    $files = glob(backup_dir() . '/avilonx-db-*.sql.gz') ?: [];
    if (!$files) return null;
    usort($files, fn($a, $b) => filemtime($b) <=> filemtime($a));
    return ['file' => basename($files[0]), 'at' => gmdate('Y-m-d\TH:i:s\Z', (int)filemtime($files[0])), 'size' => (int)filesize($files[0]), 'count' => count($files)];
}
function server_checks(): array
{
    $secret = (string)config('app_secret');
    $site = (string)config('site_url');
    $cron = rtrim((string)config('storage_dir'), '/\\') . '/.cron-at';
    $cronAt = is_file($cron) ? (int)filemtime($cron) : null;
    $backup = last_backup();
    $inWeb = str_starts_with(realpath(backup_dir()) ?: backup_dir(), realpath(dirname(__DIR__, 2)) ?: dirname(__DIR__, 2));
    return [
        ['key' => 'secret', 'ok' => strlen($secret) >= 32 && !preg_match('/change-me|test-secret/i', $secret),
            'title' => 'Secret key (app_secret)', 'fix' => 'In api/config.php set app_secret to a long random text (40+ letters and numbers).'],
        ['key' => 'https', 'ok' => str_starts_with($site, 'https://'), 'title' => 'HTTPS address (site_url)',
            'fix' => "In api/config.php set site_url to your https address, e.g. https://www.avilonx.site (now: $site)."],
        ['key' => 'email', 'ok' => function_exists('email_ready') && email_ready(), 'title' => 'Email (password reset, error alerts)',
            'fix' => 'In api/config.php add the smtp_ settings of your Hostinger mailbox (docs/HOSTING.md).'],
        ['key' => 'cron', 'ok' => $cronAt !== null && time() - $cronAt < 600, 'title' => 'Every-minute job (closes races on time, backups)',
            'detail' => $cronAt ? 'Last run ' . gmdate('Y-m-d H:i', $cronAt + 8 * 3600) . ' (PH)' : 'Never ran',
            'fix' => 'In hPanel → Advanced → Cron Jobs, add every minute: php ' . realpath(dirname(__DIR__, 2)) . '/tools/cron.php'],
        ['key' => 'backup', 'ok' => $backup !== null && time() - strtotime($backup['at']) < 36 * 3600, 'title' => 'Nightly backup',
            'detail' => $backup ? "Last: {$backup['file']} (" . round($backup['size'] / 1048576, 1) . " MB), {$backup['count']} kept" : 'No backup yet',
            'fix' => 'Made each night by the every-minute job. Folder: ' . backup_dir()],
        ['key' => 'backup_place', 'ok' => !$inWeb, 'title' => 'Backups outside the website folder',
            'fix' => 'In api/config.php set backup_dir to a folder outside public_html, e.g. /home/USER/avilonx-backups (the default folder is blocked, but outside is safer).'],
    ];
}

// ---- Nightly backup: the database (.sql.gz) and the uploaded files (.zip); the last 14 kept.
function run_backup(): array
{
    $dir = backup_dir();
    if (!is_dir($dir) && !@mkdir($dir, 0750, true)) throw new RuntimeException("Cannot create the backup folder $dir");
    if (!is_file("$dir/.htaccess")) @file_put_contents("$dir/.htaccess", "Require all denied\nDeny from all\n");
    $stamp = gmdate('Ymd-His', time() + 8 * 3600);
    $sqlFile = "$dir/avilonx-db-$stamp.sql.gz";
    $gz = gzopen("$sqlFile.part", 'wb6');
    gzwrite($gz, "-- AvilonX database backup " . gmdate('Y-m-d H:i:s') . " UTC\n-- Restore: phpMyAdmin → your database → Import this file.\nSET FOREIGN_KEY_CHECKS = 0;\nSET NAMES utf8mb4;\n\n");
    $pdo = db();
    foreach (array_column(rows("SELECT TABLE_NAME AS t FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_TYPE = 'BASE TABLE' ORDER BY TABLE_NAME"), 't') as $table) {
        $create = row("SHOW CREATE TABLE `$table`");
        gzwrite($gz, "DROP TABLE IF EXISTS `$table`;\n" . array_values($create)[1] . ";\n\n");
        // Generated columns are worked out by MySQL: not in the INSERTs.
        $cols = array_column(rows("SELECT COLUMN_NAME AS c FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND EXTRA NOT LIKE '%GENERATED%' ORDER BY ORDINAL_POSITION", [$table]), 'c');
        $list = implode(', ', array_map(fn($c) => "`$c`", $cols));
        $stmt = $pdo->query("SELECT $list FROM `$table`");
        $batch = [];
        while ($r = $stmt->fetch(PDO::FETCH_NUM)) {
            $batch[] = '(' . implode(', ', array_map(fn($v) => $v === null ? 'NULL' : $pdo->quote((string)$v), $r)) . ')';
            if (count($batch) >= 200) { gzwrite($gz, "INSERT INTO `$table` ($list) VALUES\n" . implode(",\n", $batch) . ";\n"); $batch = []; }
        }
        if ($batch) gzwrite($gz, "INSERT INTO `$table` ($list) VALUES\n" . implode(",\n", $batch) . ";\n");
        gzwrite($gz, "\n");
    }
    gzwrite($gz, "SET FOREIGN_KEY_CHECKS = 1;\n");
    gzclose($gz);
    rename("$sqlFile.part", $sqlFile);
    // Uploaded files (bird photos, videos, logos, receipts).
    $filesZip = null;
    $uploads = rtrim((string)config('storage_dir'), '/\\');
    if (class_exists('ZipArchive') && is_dir($uploads)) {
        $filesZip = "$dir/avilonx-files-$stamp.zip";
        $zip = new ZipArchive();
        if ($zip->open($filesZip, ZipArchive::CREATE) === true) {
            $it = new RecursiveIteratorIterator(new RecursiveDirectoryIterator($uploads, FilesystemIterator::SKIP_DOTS));
            foreach ($it as $file) if ($file->isFile() && $file->getFilename()[0] !== '.') $zip->addFile($file->getPathname(), substr($file->getPathname(), strlen($uploads) + 1));
            $zip->close();
        }
    }
    // Keep the newest 14 of each.
    foreach (['avilonx-db-*.sql.gz', 'avilonx-files-*.zip'] as $pattern) {
        $old = glob("$dir/$pattern") ?: [];
        rsort($old);
        foreach (array_slice($old, 14) as $f) @unlink($f);
    }
    return ['database' => basename($sqlFile), 'files' => $filesZip ? basename($filesZip) : null];
}

// ---- One-time sign-in links (the app opens a website page already signed in) ------------------
function make_login_link(string $target): string
{
    $p = require_signed_in();
    if (!preg_match('#^pages/[a-z0-9/_-]+/index\.html(\?[a-z0-9=&_-]*)?$#i', $target)) fail('That page cannot be opened this way.');
    ensure_ops_schema();
    $token = bin2hex(random_bytes(32));
    q('INSERT INTO login_links (token_hash, user_id, target, expires_at) VALUES (?, ?, ?, UTC_TIMESTAMP(6) + INTERVAL 2 MINUTE)', [hash('sha256', $token), $p['id'], $target]);
    q('DELETE FROM login_links WHERE expires_at < UTC_TIMESTAMP(6) - INTERVAL 1 DAY');
    return rtrim((string)config('site_url'), '/') . '/api/index.php?r=auth/link&t=' . $token;
}
// GET api/index.php?r=auth/link&t=…: signs this browser in, then opens the page. Works once, for 2 minutes.
function open_login_link(): never
{
    ensure_ops_schema();
    $site = rtrim((string)config('site_url'), '/');
    $hash = hash('sha256', (string)($_GET['t'] ?? ''));
    $link = transaction(function () use ($hash) {
        $l = row('SELECT * FROM login_links WHERE token_hash = ? AND used_at IS NULL AND expires_at > UTC_TIMESTAMP(6) FOR UPDATE', [$hash]);
        if ($l) q('UPDATE login_links SET used_at = UTC_TIMESTAMP(6) WHERE token_hash = ?', [$hash]);
        return $l;
    });
    $user = $link ? row('SELECT u.id, u.session_version FROM auth_users u JOIN app_profiles p ON p.id = u.id WHERE u.id = ? AND p.is_active = 1', [$link['user_id']]) : null;
    if (!$user) { header("Location: $site/pages/login/index.html", true, 302); exit; }
    start_session();
    session_regenerate_id(true);
    $_SESSION['uid'] = $user['id'];
    $_SESSION['ver'] = (int)$user['session_version'];
    header("Location: $site/{$link['target']}", true, 302);
    exit;
}

function ops_functions(): array
{
    return [
        'superadmin_server_checks' => function ($a) { require_superadmin(); return server_checks(); },
        'superadmin_run_backup' => function ($a) { require_superadmin(); return run_backup(); },
        // The app's notifications (the same ones the website sends to browsers).
        'my_notifications' => function ($a) {
            $p = require_signed_in(); ensure_ops_schema();
            return array_map(fn($n) => ['id' => (int)$n['id'], 'title' => $n['title'], 'body' => $n['body'], 'url' => $n['url'], 'tag' => $n['tag'], 'created_at' => format_value($n['created_at'], 'timestamptz')],
                rows('SELECT * FROM app_notifications WHERE user_id = ? AND id > ? AND created_at > UTC_TIMESTAMP(6) - INTERVAL 2 DAY ORDER BY id LIMIT 30', [$p['id'], (int)($a['p_after'] ?? 0)]));
        },
        'my_last_notification' => function ($a) {
            $p = require_signed_in(); ensure_ops_schema();
            return (int)(val('SELECT MAX(id) FROM app_notifications WHERE user_id = ?', [$p['id']]) ?? 0);
        },
        'app_login_link' => fn($a) => ['url' => make_login_link((string)($a['p_target'] ?? ''))],
    ];
}
