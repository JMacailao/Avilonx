<?php
// Offline clocking from the AvilonX app. With no signal at the loft, the app keeps
// the scratch code (or NFC tag) with the time it was scanned and sends it when the
// phone is online again. The scan time is used as the arrival time only when it is
// believable, like a loft reader's tap time:
//   - the club allows offline clocking (Club settings, on by default);
//   - not ahead of the server (2 minutes allowed): else the time received is used;
//   - not before the app's last contact with AvilonX (the phone clock was set back):
//     else the time received is used;
//   - after the race release, and at most 24 hours old.
// The app corrects the phone's clock with the server's clock at its last contact, so
// a phone that is a few minutes off still sends the right time. Clockings made this
// way are tagged "Offline" (time_source 'phone') in the results, the receipt and the
// Change history, and stay provisional until the club verifies them (Show up).
declare(strict_types=1);

const OFFLINE_CLOCK_MAX_HOURS = 24;
const OFFLINE_CLOCK_AHEAD_SECONDS = 120;

function ensure_offline_clock_schema(): void
{
    static $done = false;
    if ($done) return;
    $done = true;
    if (schema_ready()) return;   // checked once per code version (schema.php)
    if (!val("SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'clubs' AND COLUMN_NAME = 'allow_offline_clock'")) {
        db()->exec('ALTER TABLE clubs ADD COLUMN allow_offline_clock TINYINT(1) NOT NULL DEFAULT 1');
    }
    // time_source: 'phone' next to 'server' and 'reader'.
    $check = (string)val("SELECT CHECK_CLAUSE FROM INFORMATION_SCHEMA.CHECK_CONSTRAINTS WHERE CONSTRAINT_SCHEMA = DATABASE() AND CONSTRAINT_NAME = 'clock_events_time_source'");
    if ($check !== '' && !str_contains($check, 'phone')) {
        db()->exec('ALTER TABLE clock_events DROP CONSTRAINT clock_events_time_source');
        db()->exec("ALTER TABLE clock_events ADD CONSTRAINT clock_events_time_source CHECK (time_source IN ('server', 'reader', 'phone'))");
    }
}

// The offline scan sent by the app: ['at' => UTC, 'synced' => UTC or null], or null
// for a normal (online) clocking. A time that cannot be read counts as online.
function offline_clock_input(array $a): ?array
{
    if (empty($a['p_scanned_at'])) return null;
    try {
        $at = to_utc((string)$a['p_scanned_at']);
        $synced = !empty($a['p_synced_at']) ? to_utc((string)$a['p_synced_at']) : null;
    } catch (Throwable $e) {
        return null;
    }
    if (strtotime($at . ' UTC') === false) return null;
    ensure_offline_clock_schema();
    return ['at' => $at, 'synced' => $synced];
}

// The arrival time for a race: [time, time_source, note, refusal]. refusal: why the
// saved scan is not used at all (null: clock it at time).
function offline_arrival(?array $offline, array $race, string $now): array
{
    if ($offline === null) return [$now, 'server', '', null];
    $allowed = (int)(val('SELECT allow_offline_clock FROM clubs WHERE id = ?', [$race['club_id']]) ?? 1) === 1;
    if (!$allowed) return [$now, 'server', ' The club does not use phone times: the time AvilonX received it was used.', null];
    $nowTs = strtotime($now . ' UTC'); $atTs = strtotime($offline['at'] . ' UTC');
    if ($atTs > $nowTs + OFFLINE_CLOCK_AHEAD_SECONDS) return [$now, 'server', ' The phone clock is ahead, so the time AvilonX received it was used.', null];
    if ($offline['synced'] !== null && $atTs < strtotime($offline['synced'] . ' UTC') - 60) {
        return [$now, 'server', ' The phone clock was changed, so the time AvilonX received it was used.', null];
    }
    if ($atTs < $nowTs - OFFLINE_CLOCK_MAX_HOURS * 3600) {
        return [$now, 'server', '', 'It was saved on the phone more than ' . OFFLINE_CLOCK_MAX_HOURS . ' hours ago, so it was not used. Ask your club to record this clocking.'];
    }
    if ($race['release_at_utc'] !== null && $atTs <= strtotime($race['release_at_utc'] . ' UTC')) {
        return [$now, 'server', '', "It was scanned before {$race['name']} was released, so it was not used."];
    }
    $at = $atTs >= $nowTs ? $now : $offline['at'];
    return [$at, 'phone', $nowTs - $atTs >= 60 ? ' Scanned with no signal at ' . ph_time($at, 'h:i:s A') . ': that time was used.' : '', null];
}

function offline_clock_functions(): array
{
    return [
        'admin_set_offline_clock' => function ($a) {
            if (!is_app_admin() || !current_club_id()) deny('Only the club administrator can change the club settings.');
            ensure_offline_clock_schema();
            $on = !empty($a['p_on']) && $a['p_on'] !== 'false';
            q('UPDATE clubs SET allow_offline_clock = ? WHERE id = ?', [$on ? 1 : 0, current_club_id()]);
            return ['allow_offline_clock' => $on];
        },
    ];
}
