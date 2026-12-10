<?php
// Loads the AvilonX server code (api/index.php for the website and the app,
// tools/cron.php for the every-minute job).
declare(strict_types=1);

require __DIR__ . '/lib/core.php';
require __DIR__ . '/lib/schema.php';
require __DIR__ . '/lib/query.php';
require __DIR__ . '/lib/hooks.php';
require __DIR__ . '/lib/password_reset.php';
require __DIR__ . '/lib/rpc.php';
require __DIR__ . '/lib/rpc_clocking.php';
require __DIR__ . '/lib/rpc_readers.php';
require __DIR__ . '/lib/storage.php';
require __DIR__ . '/lib/push.php';
require __DIR__ . '/lib/rpc_extra.php';
require __DIR__ . '/lib/billing.php';
require __DIR__ . '/lib/member_clubs.php';
require __DIR__ . '/lib/credits.php';
require __DIR__ . '/lib/ops.php';
require __DIR__ . '/lib/overall.php';
require __DIR__ . '/lib/handwriting.php';
require __DIR__ . '/lib/check_sticker.php';
require __DIR__ . '/lib/offline_clock.php';
require __DIR__ . '/lib/entry_shares.php';
