# AvilonX PHP on online hosting

Any PHP hosting with **PHP 8.1+**, **MySQL 8 or MariaDB 10.4+** and HTTPS works
(e.g. Hostinger, Namecheap, cPanel hosts).

1. **Database:** in the hosting panel create a MySQL database and a user with all
   rights on it. Open phpMyAdmin → that database → **Import** →
   `database/avilonx.sql`.
2. **Files:** upload everything (except `tests/`) to `public_html` (or a
   subfolder) with the File Manager or FTP.
3. **Settings:** copy `api/config.sample.php` to `api/config.php` and fill in the
   database name, user, password and host from the panel, a long random
   `app_secret`, and `site_url` (e.g. `https://www.avilonx.site`).
   Better: set `storage_dir` to a folder **outside** `public_html`, e.g.
   `/home/USER/avilonx-uploads`.
4. **HTTPS:** turn on the free SSL certificate in the panel and force HTTPS.
   HTTPS is needed for the phone camera, phone NFC and installing the app.
5. **PHP settings** (panel → PHP options): `upload_max_filesize` and
   `post_max_size` 64M for clocking videos; extensions `pdo_mysql`, `curl`,
   `fileinfo` on.
6. Open the site: the first page asks for the Super Admin account.

## Every-minute job and nightly backups

In hPanel → **Advanced → Cron Jobs**, add a job that runs **every minute**:

```
php /home/USER/public_html/tools/cron.php
```

(USER is your Hostinger user, e.g. u542346515; the Setup page shows the exact line.)
It closes races at their end date and time even when nobody opens the site,
and each night after 2 AM (Philippine time) backs up the database and the
uploaded files. The last 14 backups are kept, in `backup_dir` from
`api/config.php` (best outside public_html, e.g. `/home/USER/avilonx-backups`).

- **Check:** Super Admin → Setup → **Server checks** shows the last run and the
  last backup; **Back up now** makes one at once.
- **Restore:** phpMyAdmin → your database → Import → the `avilonx-db-….sql.gz`
  file; put the files from `avilonx-files-….zip` back in the uploads folder.
- Download a backup to your computer now and then (File Manager), in case the
  whole hosting account is lost.

## Sign-in protection

Five wrong passwords lock a username for 15 minutes (twenty from one address).
"Forgot password?" still works while it is locked.

## Error emails

When the server has an error, the Super Admin gets an email (at most one every
30 minutes), if email is set up and the Super Admin's email is confirmed.

## Forgot password emails

**Hostinger email:** in hPanel → **Emails**, create a mailbox (e.g.
`noreply@avilonx.site`). Then in `api/config.php`:

```php
'smtp_host' => 'smtp.hostinger.com',
'smtp_port' => 465,
'smtp_secure' => 'ssl',
'smtp_user' => 'noreply@avilonx.site',
'smtp_pass' => 'the mailbox password',
'reset_from' => 'AvilonX <noreply@avilonx.site>',
```

Other hosts: their SMTP server, port and mailbox the same way (port 587 →
`'smtp_secure' => 'tls'`). Or use Resend instead: `resend_api_key`.

Members, club administrators and the Super Admin then get reset links by email
(one email per account, confirmed first in Settings).

## Security notes

- `api/lib`, `api/config.php`, `database/` and `uploads/` have `.htaccess` files
  that block direct access on Apache. On **nginx** hosting add the same rules
  (deny `/api/lib/`, `/api/config.php`, `/database/`, `/uploads/`).
- Keep PHP and the hosting panel up to date; use a strong Super Admin password.

## Speed

- **PHP OPcache on.** Hostinger: hPanel → Advanced → PHP Configuration → PHP extensions → tick `opcache` (on by default on most plans). PHP then keeps the server code ready in memory instead of reading it on every request.
- **Compression and browser caching** are in the top-level `.htaccess` (Apache `mod_deflate` and `mod_headers`, on at Hostinger). Pages, scripts and styles are checked for changes on each visit (a quick "not changed" answer); pictures and fonts are kept for 30 days.
- **Database structure** is checked once after each update (the first request does it and leaves a `.schema-….php` marker in the storage folder). If the database is changed by hand, delete that marker so the next request checks again.
- **Finding slow pages:** turn on MySQL's slow query log for a week (hPanel → Databases → phpMyAdmin → Variables: `slow_query_log` = ON, `long_query_time` = 1), then look at which queries are listed. Turn it off again afterwards.
