<?php
// AvilonX PHP API: every request from the website comes here
// (api/index.php?r=<route>). See docs/ARCHITECTURE-PHP.md.
declare(strict_types=1);

require __DIR__ . '/bootstrap.php';

header('X-Content-Type-Options: nosniff');
header('Referrer-Policy: same-origin');

$route = (string)($_GET['r'] ?? '');
// Supabase-style address (/rest/v1/rpc/<name>), used by assets/js/config.js
// callers (landing page, error reports): answered in Supabase's format, the
// result itself or { message, code }.
$rawRpc = null;
if (preg_match('#^/?rest/v1/rpc/([a-z0-9_]+)$#', $route, $m)) { $rawRpc = $m[1]; $route = 'rpc/' . $m[1]; }
try {
    schema_upgrade();   // only the first request after an update checks the database structure
    // Files are opened by links (GET), everything else is POST.
    if ($route === 'storage/file') storage_file();
    if ($route === 'auth/link') open_login_link();   // one-time sign-in link from the app
    if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'POST') send_json(['ok' => true, 'service' => 'AvilonX API'], 200);
    // Requests must come from this site (blocks other sites posting with the cookie).
    $origin = $_SERVER['HTTP_ORIGIN'] ?? '';
    if ($origin !== '' && parse_url($origin, PHP_URL_HOST) !== parse_url('http://' . ($_SERVER['HTTP_HOST'] ?? ''), PHP_URL_HOST)) deny('Request from another site.');

    $body = input();
    ensure_credits_schema();   // older databases get the new tables and columns
    close_ended_races();   // races past their end date close by themselves
    switch (true) {
        case $route === 'query':
            send_json(run_query($body));
        case $route === 'auth/session':
            $p = profile();
            send_json(['data' => ['session' => $p ? ['user' => ['id' => $p['id']]] : null]]);
        case $route === 'auth/login':
            send_json(['data' => login($body)]);
        case $route === 'auth/logout':
            start_session();
            $_SESSION = [];
            session_destroy();
            send_json(['data' => null]);
        case $route === 'auth/password':
            $p = require_signed_in();
            // The current password first: a stolen session cannot take the account over.
            $hash = (string)val('SELECT password_hash FROM auth_users WHERE id = ?', [$p['id']]);
            if (!is_string($body['current_password'] ?? null) || !password_verify($body['current_password'], $hash)) {
                if (isset($body['current_password'])) login_failed((string)$p['username']);
                fail('Enter your current password correctly.', 'current_password', 400);
            }
            // Ends the account's other sessions; this one stays signed in.
            set_password($p['id'], check_new_password($body['password'] ?? null, 'Choose a password with at least 8 characters.'), true);
            start_session();
            $_SESSION['ver'] = (int)val('SELECT session_version FROM auth_users WHERE id = ?', [$p['id']]);
            send_json(['data' => ['user' => ['id' => $p['id']]]]);
        case str_starts_with($route, 'rpc/'):
            $name = substr($route, 4);
            $functions = rpc_functions();
            if (!isset($functions[$name])) fail("Could not find the function public.$name in the schema cache", 'PGRST202', 404);
            $result = $functions[$name]($body);
            if ($rawRpc !== null) send_json($result);
            send_json(['data' => $result]);
        case $route === 'storage/upload':
            send_json(['data' => storage_upload()]);
        case $route === 'storage/remove':
            send_json(['data' => storage_remove($body)]);
        case $route === 'storage/sign':
            send_json(['data' => storage_sign($body)]);
        case $route === 'functions/avilonx-password-reset':
            send_json(['data' => function_password_reset($body)]);
        case $route === 'functions/avilonx-push':
            send_json(['data' => function_push($body)]);
    }
    fail('Not found', 'PGRST000', 404);
} catch (ApiError $e) {
    if ($rawRpc !== null) send_json(['message' => $e->getMessage(), 'code' => $e->sqlstate], $e->status);
    send_json(['error' => ['message' => $e->getMessage(), 'code' => $e->sqlstate]], $e->status);
} catch (Throwable $e) {
    error_log('AvilonX API error: ' . $e);
    alert_server_error($e, $route);   // email to the Super Admin (at most one every 30 minutes)
    send_json(['error' => ['message' => 'Server error. See the PHP error log.', 'code' => 'XX000']], 500);
}

function login(array $body): array
{
    $username = strtolower(trim((string)($body['username'] ?? '')));
    $password = (string)($body['password'] ?? '');
    // 5 wrong passwords lock the username for 15 minutes (20 from one address).
    $locked = login_locked($username);
    if ($locked !== null) fail($locked, 'too_many_attempts', 429);
    $user = preg_match(USERNAME_RE, $username)
        ? row('SELECT u.id, u.password_hash, u.session_version, p.is_active FROM app_profiles p JOIN auth_users u ON u.id = p.id WHERE p.username = ?', [$username])
        : null;
    // The same answer (and about the same time) whether the username exists or not.
    $hash = $user['password_hash'] ?? '$2y$10$usesomesillystringforsaltasdfghjklqwertyuiopzxcvbnmasdfg';
    if (!password_verify($password, $hash) || !$user) {
        usleep(300000);
        login_failed($username);
        fail('Invalid login credentials', 'invalid_credentials', 400);
    }
    // A disabled account (Team accounts) cannot sign in, even with the right password.
    if (!(int)$user['is_active']) {
        login_failed($username);
        fail('This account is disabled. Ask your club administrator.', 'user_disabled', 403);
    }
    if (password_needs_rehash($user['password_hash'], PASSWORD_BCRYPT)) {
        q('UPDATE auth_users SET password_hash = ? WHERE id = ?', [hash_password($password), $user['id']]);
    }
    login_succeeded($username);
    start_session();
    session_regenerate_id(true);
    $_SESSION['uid'] = $user['id'];
    $_SESSION['ver'] = (int)$user['session_version'];
    return ['session' => ['user' => ['id' => $user['id']]]];
}
