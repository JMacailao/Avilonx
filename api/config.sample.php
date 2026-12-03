<?php
// AvilonX (PHP + MySQL) settings.
//
// Copy this file to config.php (same folder) and change the values. config.php
// is not saved in Git, so passwords and keys stay on your computer / server.
// Without config.php these XAMPP defaults are used.
return [
    // MySQL / MariaDB (XAMPP: user "root", no password).
    'db_host' => '127.0.0.1',
    'db_port' => 3306,
    'db_name' => 'avilonx',
    'db_user' => 'root',
    'db_pass' => '',

    // A long random text used to sign links to photos and videos. Change it
    // once (any 40+ letters and numbers) and keep it secret.
    'app_secret' => 'change-me-to-a-long-random-text',

    // Where uploaded photos, videos and logos are kept. Default: the
    // "uploads" folder next to "api" (it has its own .htaccess blocking direct
    // access). On hosting, a folder outside public_html is even better.
    'storage_dir' => __DIR__ . '/../uploads',

    // Where the nightly backups go (tools/cron.php). Best outside public_html,
    // e.g. /home/USER/avilonx-backups. Default: a "backups" folder next to uploads.
    'backup_dir' => '',

    // Address of the site, used in emails (no slash at the end), e.g.
    // http://localhost/avilonx or https://www.avilonx.site
    'site_url' => 'http://localhost/avilonx',

    // Push notifications (optional): contact sent to push services.
    'push_contact' => 'mailto:admin@avilonx.site',

    // Forgot password emails: the hosting's mailbox by SMTP. Hostinger: make a
    // mailbox in hPanel → Emails (e.g. noreply@avilonx.site), then
    // smtp.hostinger.com, port 465 (ssl), the mailbox address and its password.
    'smtp_host' => '',
    'smtp_port' => 465,
    'smtp_secure' => 'ssl',          // ssl (port 465), tls (port 587) or none
    'smtp_user' => '',               // e.g. noreply@avilonx.site
    'smtp_pass' => '',
    'reset_from' => 'AvilonX <noreply@avilonx.site>',   // the same address as smtp_user

    // Or, instead of SMTP: a Resend API key (resend.com).
    'resend_api_key' => '',
];
