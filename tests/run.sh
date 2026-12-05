#!/usr/bin/env bash
# AvilonX PHP tests: a fresh test database, the PHP built-in server, the API
# checks (tests/api.cjs) and every page in a browser (tests/smoke.cjs).
# Needs PHP 8.1+ with pdo_mysql, a MySQL/MariaDB server, Node 18+ and Playwright.
#   DB_USER=root DB_PASS= bash tests/run.sh
set -euo pipefail
cd "$(dirname "$0")/.."
DB_NAME=${DB_NAME:-avilonx_test}; DB_USER=${DB_USER:-root}; DB_PASS=${DB_PASS:-}; DB_HOST=${DB_HOST:-127.0.0.1}; PORT=${PORT:-8090}
MYSQL=(mysql -h "$DB_HOST" -u "$DB_USER")
[ -n "$DB_PASS" ] && MYSQL+=(-p"$DB_PASS")
"${MYSQL[@]}" -e "DROP DATABASE IF EXISTS \`$DB_NAME\`; CREATE DATABASE \`$DB_NAME\` CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;"
"${MYSQL[@]}" "$DB_NAME" < database/avilonx.sql
TMP=$(mktemp -d)
cat > "$TMP/config.php" <<EOF
<?php return ['db_host' => '$DB_HOST', 'db_name' => '$DB_NAME', 'db_user' => '$DB_USER', 'db_pass' => '$DB_PASS',
  'app_secret' => 'avilonx-tests-0123456789abcdefghijklmnopqrstuv', 'storage_dir' => '$TMP/uploads', 'site_url' => 'http://127.0.0.1:$PORT'];
EOF
AVILONX_CONFIG="$TMP/config.php" php -S 127.0.0.1:$PORT -t . > "$TMP/server.log" 2>&1 &
SERVER=$!
trap 'kill $SERVER 2>/dev/null; rm -rf "$TMP"' EXIT
sleep 1
node tests/member-races.cjs
BASE=http://127.0.0.1:$PORT node tests/api.cjs
# Notifications: queued for the race opening and the test, then tried (the test
# address cannot be reached, so each is marked sent with an error).
PUSH=$("${MYSQL[@]}" -N "$DB_NAME" -e "SELECT CONCAT(COUNT(*), '/', SUM(sent_at IS NOT NULL), '/', SUM(error LIKE 'Push service:%')) FROM push_outbox WHERE tag IN ('test') OR tag LIKE 'race-%'")
# Every one queued was tried (the race tests open more races, so at least 2).
IFS=/ read -r PQ PT PE <<<"$PUSH"
[ "$PQ" -ge 2 ] && [ "$PQ" = "$PT" ] && [ "$PT" = "$PE" ] || { echo "push outbox: expected n/n/n with n >= 2 (queued/tried/error), got $PUSH"; exit 1; }
echo "Notifications queued and sent after the answer: OK ($PUSH)"
# The every-minute job (tools/cron.php) runs without errors and leaves its mark.
CRON=$(AVILONX_CONFIG="$TMP/config.php" php tools/cron.php)
[ -f "$TMP/uploads/.cron-at" ] && ! grep -q '^Error' <<<"$CRON" || { echo "cron.php failed: $CRON"; exit 1; }
echo "Every-minute job: OK ${CRON:+($CRON)}"
# Speed: the sticker number has its own index (also added to older databases), and the
# database structure is checked once per code version, not on every request.
API="http://127.0.0.1:$PORT/api/index.php?r="
call() { curl -s -o /dev/null -X POST -H 'Content-Type: application/json' -d "$2" "$API$1"; }
IDX=$("${MYSQL[@]}" -N "$DB_NAME" -e "SELECT COUNT(*) FROM INFORMATION_SCHEMA.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'race_entries' AND INDEX_NAME = 'race_entries_barcode'")
[ "$IDX" = "1" ] || { echo "speed: race_entries_barcode index missing ($IDX)"; exit 1; }
ls "$TMP/uploads"/.schema-* >/dev/null 2>&1 || { echo "speed: no schema marker in the storage folder"; exit 1; }
"${MYSQL[@]}" -e "SET GLOBAL log_output = 'TABLE'; TRUNCATE mysql.general_log; SET GLOBAL general_log = 1;"
call rpc/public_result_clubs '{}'; call rpc/public_race_results '{"p_club_id":1,"p_race_date":"2026-01-01"}'; call auth/session '{}'
"${MYSQL[@]}" -e "SET GLOBAL general_log = 0;"
CAT=$("${MYSQL[@]}" -N -e "SELECT COUNT(*) FROM mysql.general_log WHERE command_type IN ('Query', 'Prepare', 'Execute') AND argument LIKE '%INFORMATION_SCHEMA%'")
ALLQ=$("${MYSQL[@]}" -N -e "SELECT COUNT(*) FROM mysql.general_log WHERE command_type IN ('Query', 'Prepare', 'Execute') AND argument LIKE '%clubs%'")
[ "$ALLQ" -gt 0 ] || { echo "speed: the query log recorded nothing (cannot check)"; exit 1; }
[ "$CAT" = "0" ] || { echo "speed: $CAT structure checks ran during normal requests (expected 0)"; exit 1; }
# An older database (index missing, no marker): the next request adds the index again.
"${MYSQL[@]}" "$DB_NAME" -e "ALTER TABLE race_entries DROP INDEX race_entries_barcode"
rm -f "$TMP/uploads"/.schema-*
call rpc/public_result_clubs '{}'
IDX=$("${MYSQL[@]}" -N "$DB_NAME" -e "SELECT COUNT(*) FROM INFORMATION_SCHEMA.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'race_entries' AND INDEX_NAME = 'race_entries_barcode'")
[ "$IDX" = "1" ] || { echo "speed: index not added to an older database ($IDX)"; exit 1; }
echo "Speed: sticker index, structure checked once: OK"
# Website files on Apache (.htaccess): compressed, and kept by browsers (asked again only when changed).
grep -q "AddOutputFilterByType DEFLATE.*text/css" .htaccess && grep -q 'Cache-Control "no-cache"' .htaccess && grep -q "max-age=2592000" .htaccess \
  || { echo "speed: .htaccess has no compression or browser caching"; exit 1; }
echo "Speed: compression and browser caching in .htaccess: OK"
BASE=http://127.0.0.1:$PORT node tests/smoke.cjs
