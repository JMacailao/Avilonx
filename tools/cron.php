<?php
// The every-minute job (Hostinger: hPanel → Advanced → Cron Jobs, every minute):
//   php /home/USER/public_html/tools/cron.php
// - closes races past their end date and time (even when nobody opens the site);
// - each night after 2 AM (Philippine time) backs up the database and the
//   uploaded files to the backup folder (the last 14 kept);
// - clears old sign-in attempts and app notifications.
declare(strict_types=1);
if (PHP_SAPI !== 'cli') { http_response_code(404); exit; }
require __DIR__ . '/../api/bootstrap.php';

$storage = rtrim((string)config('storage_dir'), '/\\');
if (!is_dir($storage)) @mkdir($storage, 0775, true);
try {
    schema_upgrade();
    ensure_credits_schema();
    ensure_ops_schema();
    $closed = close_ended_races(true);
    if ($closed) echo "Closed $closed race(s)\n";
    q('DELETE FROM login_attempts WHERE first_at < UTC_TIMESTAMP(6) - INTERVAL 1 DAY AND (locked_until IS NULL OR locked_until < UTC_TIMESTAMP(6))');
    q('DELETE FROM app_notifications WHERE created_at < UTC_TIMESTAMP(6) - INTERVAL 30 DAY');
    // Nightly backup: once a day, after 2 AM Philippine time.
    $phNow = time() + 8 * 3600; $today = gmdate('Y-m-d', $phNow);
    $done = "$storage/.backup-day";
    if ((int)gmdate('G', $phNow) >= 2 && @file_get_contents($done) !== $today) {
        file_put_contents($done, $today);
        $b = run_backup();
        echo "Backup: {$b['database']}" . ($b['files'] ? ", {$b['files']}" : '') . "\n";
    }
} catch (Throwable $e) {
    error_log('AvilonX cron: ' . $e);
    alert_server_error($e, 'cron');
    echo 'Error: ' . $e->getMessage() . "\n";
}
@touch("$storage/.cron-at");
