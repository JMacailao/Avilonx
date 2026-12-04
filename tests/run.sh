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
BASE=http://127.0.0.1:$PORT node tests/smoke.cjs
