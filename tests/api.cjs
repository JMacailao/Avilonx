// AvilonX PHP: checks of the API against an empty database (tests/run.sh
// creates it): first start, accounts, access rules between roles and clubs,
// entries, clocking, loft readers, results, race point moves, password reset.
// Leaves test data that tests/smoke.cjs then uses.
const BASE = process.env.BASE || 'http://127.0.0.1:8090';
const failures = [];
const check = (ok, message) => { if (!ok) failures.push(message); };

function client() {
  let cookie = '';
  const call = async (route, body = {}) => {
    const res = await fetch(`${BASE}/api/index.php?r=${encodeURIComponent(route)}`, {
      method: 'POST', headers: { 'Content-Type': 'application/json', Cookie: cookie }, body: JSON.stringify(body),
    });
    const set = res.headers.get('set-cookie');
    if (set) cookie = set.split(';')[0];
    return res.json();
  };
  const form = async (route, data) => {
    const res = await fetch(`${BASE}/api/index.php?r=${encodeURIComponent(route)}`, { method: 'POST', headers: { Cookie: cookie }, body: data });
    return res.json();
  };
  return {
    call, form,
    rpc: (name, args = {}) => call(`rpc/${name}`, args),
    login: (username, password) => call('auth/login', { username, password }),
    q: (table, op, extra = {}) => call('query', { table, op, columns: '*', filters: [], order: [], ...extra }),
  };
}

(async () => {
  const visitor = client(), sup = client(), admin = client(), staff = client(), member = client(), other = client(), reader = client();

  // First start: the Super Admin account, once.
  check((await visitor.rpc('has_admin_account')).data === false, 'new database: no Super Admin yet');
  check((await visitor.rpc('create_superadmin', { p_username: 'super', p_password: 'superpass1' })).data?.status === 'created', 'Super Admin created');
  check((await visitor.rpc('create_superadmin', { p_username: 'super2', p_password: 'superpass1' })).error?.code === '42501', 'only one Super Admin');
  check((await sup.login('super', 'wrongpass')).error, 'wrong password refused');
  check((await sup.login('super', 'superpass1')).data?.session, 'Super Admin signs in');
  check((await visitor.q('clubs', 'select')).error?.code === '42501', 'not signed in: no table access');

  // Clubs and their administrators.
  check((await sup.rpc('superadmin_create_club', { p_club_name: 'Mayma Club', p_username: 'admin', p_password: 'adminpass1' })).data?.club_id === 1, 'club 1 created');
  await sup.rpc('superadmin_create_club', { p_club_name: 'Other Club', p_username: 'otheradmin', p_password: 'otherpass1' });
  check((await sup.rpc('superadmin_create_club', { p_club_name: 'x', p_username: 'admin', p_password: 'adminpass1' })).error, 'short club name refused');
  await admin.login('admin', 'adminpass1'); await other.login('otheradmin', 'otherpass1');
  check((await admin.rpc('superadmin_create_club', { p_club_name: 'Hack', p_username: 'hack', p_password: 'hackpass1' })).error?.code === '42501', 'club admin cannot create clubs');

  // Super Admin: a tag and stickers.
  check((await sup.rpc('superadmin_register_nfc_tag', { p_tag: '04:a2:3b:1c' })).data === '04A23B1C', 'tag registered (normalized)');
  check((await sup.rpc('superadmin_register_nfc_tag', { p_tag: '04A23B1C' })).error?.code === '23505', 'tag registered once');
  check((await sup.rpc('superadmin_register_nfc_tag', { p_tag: 'e0:04:01:50:12:34:56:78' })).data === 'E004015012345678', '8-byte tag (ISO 15693 / NFC-V) registered');
  check(/4, 7, 8 or 10 bytes/.test((await sup.rpc('superadmin_register_nfc_tag', { p_tag: '04A23B1C5D' })).error?.message || ''), 'a 5-byte ID is refused');
  check((await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000126', p_scratch_code: '482715' })).data === '00000126', 'sticker registered');
  const batch = await sup.rpc('superadmin_generate_sticker_batch', { p_quantity: 3, p_register: true });
  check(batch.data?.length === 3 && /^\d{8}$/.test(batch.data[0].barcode_number) && /^\d{6}$/.test(batch.data[0].scratch_code), 'sticker batch generated');
  const stickers = await admin.q('barcode_stickers', 'select');
  check(stickers.data?.length === 4 && stickers.data.every(s => !('scratch_code' in s)), 'secret codes are never sent to the pages');
  check((await admin.q('barcode_stickers', 'select', { filters: [['scratch_code', 'eq', '482715']] })).error?.code === '42703', 'secret codes cannot be guessed with a filter');

  // Club data: members, race point, race.
  const m = await admin.q('members', 'insert', { values: { member_no: 'M-01', full_name: 'Ana Cruz', loft_name: 'Sky Loft', latitude: 14.1, longitude: 121.1, paid: 1 }, returning: 'id', single: 'single' });
  check(m.data?.id === 1, 'member added');
  await admin.q('race_points', 'insert', { values: { location: 'Batangas', sector: 'South', latitude: 13.75, longitude: 121.05 } });
  const race = await admin.q('races', 'insert', { values: { name: 'Derby', race_point_id: 1, release_location: 'Batangas', release_latitude: 13.75, release_longitude: 121.05 }, returning: 'id,status,club_id', single: 'single' });
  check(race.data?.status === 'draft' && race.data.club_id === 1, 'race added to the admin\'s club');
  check((await admin.q('races', 'update', { values: { status: 'open' }, filters: [['id', 'eq', 1]] })).error?.code === '23514', 'race cannot open without a release time');
  const release = new Date(Date.now() - 3 * 3600e3).toISOString();
  await admin.q('races', 'update', { values: { status: 'open', release_at_utc: release }, filters: [['id', 'eq', 1]] });

  // Other club sees none of it, and cannot change it.
  check((await other.q('members', 'select')).data?.length === 0, 'other club: no members of club 1');
  check((await other.q('races', 'select')).data?.length === 0, 'other club: no races of club 1');
  await other.q('races', 'update', { values: { name: 'Hacked' }, filters: [['id', 'eq', 1]] });
  check((await admin.q('races', 'select', { filters: [['id', 'eq', 1]], single: 'single' })).data?.name === 'Derby', 'other club cannot rename the race');
  check((await other.q('members', 'insert', { values: { member_no: 'X', full_name: 'X', loft_name: 'X', latitude: 1, longitude: 1, club_id: 1 } })).error?.code === '42501', 'other club cannot add members to club 1');

  // Bird bonding with a photo, and the race entry.
  const photo = new Blob([Buffer.from('/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////wgALCAABAAEBAREA/8QAFBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA=', 'base64')], { type: 'image/jpeg' });
  const upload = (c, path) => { const f = new FormData(); f.append('bucket', 'pigeon-photos'); f.append('path', path); f.append('content_type', 'image/jpeg'); f.append('file', photo, 'b.jpg'); return c.form('storage/upload', f); };
  check((await upload(admin, '1/bird1.jpg')).data?.path === '1/bird1.jpg', 'bird photo uploaded');
  check((await upload(other, '1/evil.jpg')).error?.code === '42501', 'other club cannot upload into club 1');
  const signed = await admin.call('storage/sign', { bucket: 'pigeon-photos', paths: ['1/bird1.jpg'] });
  const file = await fetch(`${BASE}/api/index.php?r=storage/file&bucket=pigeon-photos&path=1/bird1.jpg&token=${signed.data?.[0]?.token}`);
  check(file.status === 200 && file.headers.get('content-type') === 'image/jpeg', 'signed photo link opens');
  check((await fetch(`${BASE}/api/index.php?r=storage/file&bucket=pigeon-photos&path=1/bird1.jpg`)).status === 404, 'photo without a signed link: not found');
  const bird = await admin.q('pigeons', 'insert', { values: { member_id: 1, ring_number: ' ph-1 ', bird_name: 'Blue', color: 'Blue bar', loft_name: 'Sky Loft', sex: 'cock', nfc_tag: '04a23b1c', photo_path: '1/bird1.jpg' }, returning: 'id,ring_number,nfc_tag', single: 'single' });
  check(bird.data?.ring_number === 'PH-1' && bird.data.nfc_tag === '04A23B1C', 'bird bonded (ring upper case, tag normalized)');
  check((await admin.q('pigeons', 'insert', { values: { member_id: 1, ring_number: 'PH-9', bird_name: 'X', color: 'X', loft_name: 'X', sex: 'hen', nfc_tag: 'DEADBEEF', photo_path: '1/x.jpg' } })).error?.message.includes('not registered'), 'unregistered tag refused');
  // Band Assignments: the sex is mandatory on a new bird and cannot be cleared.
  check(/sex: Cock or Hen/.test((await admin.q('pigeons', 'insert', { values: { member_id: 1, ring_number: 'PH-NOSEX', bird_name: 'X', color: 'X', loft_name: 'X', nfc_tag: '04a23b1c', photo_path: '1/x.jpg' } })).error?.message || ''), 'a bird needs its sex');
  check(/sex: Cock or Hen/.test((await admin.q('pigeons', 'update', { values: { sex: null }, filters: [['id', 'eq', bird.data?.id]] })).error?.message || ''), "a bird's sex cannot be cleared");
  // YB (young bird) / OB (old bird): stored upper case; anything else is refused.
  const aged = await admin.q('pigeons', 'update', { values: { age_class: ' yb ' }, filters: [['id', 'eq', bird.data?.id]], returning: 'age_class' });
  check(aged.data?.[0]?.age_class === 'YB', `bird tagged YB (${JSON.stringify(aged)})`);
  check(/YB \(young bird\) or OB/.test((await admin.q('pigeons', 'update', { values: { age_class: 'XB' }, filters: [['id', 'eq', bird.data?.id]] })).error?.message || ''), 'a YB/OB tag other than YB or OB is refused');
  check(!(await admin.q('pigeons', 'update', { values: { age_class: 'OB' }, filters: [['id', 'eq', bird.data?.id]] })).error, 'bird re-tagged OB');
  check((await admin.q('race_entries', 'insert', { values: { race_id: 1, pigeon_id: 1, distance_m: 1000 } })).error?.message.includes('requires the sticker'), 'club rule: sticker required');
  const entry = await admin.q('race_entries', 'insert', { values: { race_id: 1, pigeon_id: 1, barcode: '00000126', distance_m: 12345.678, remarks: ['P1'] }, returning: 'id,member_id,pigeon_ring,nfc_tag,loft_latitude,remarks', single: 'single' });
  check(entry.data?.pigeon_ring === 'PH-1' && entry.data.nfc_tag === '04A23B1C' && entry.data.loft_latitude === 14.1 && entry.data.remarks[0] === 'P1', 'entry filled from the bonded bird');

  // Accounts: member login, staff cannot manage accounts.
  check((await admin.rpc('admin_create_member_account', { p_member_id: 1, p_username: 'ana', p_password: 'anapass12' })).data?.status === 'created', 'member login created');
  check((await admin.rpc('admin_create_team_account', { p_username: 'staff1', p_password: 'staffpass1', p_role: 'staff' })).data?.status === 'created', 'staff account created');
  await staff.login('staff1', 'staffpass1');
  check((await staff.rpc('admin_create_member_account', { p_member_id: 1, p_username: 'x1x', p_password: 'xxxxxxxx' })).error?.code === '42501', 'staff cannot create logins');
  check((await staff.q('members', 'select')).data?.length === 1, 'staff reads club members');
  check((await other.rpc('admin_set_member_password', { p_member_id: 1, p_password: 'hijacked1' })).error, 'other club cannot reset this member\'s password');

  // Member: sees only their own data, clocks with the sticker code.
  await member.login('ana', 'anapass12');
  check((await member.q('members', 'select')).data?.length === 1, 'member sees only themself');
  await member.q('members', 'update', { values: { full_name: 'Hacker' }, filters: [['id', 'eq', 1]] });
  check((await admin.q('members', 'select', { single: 'single' })).data?.full_name === 'Ana Cruz', 'member cannot edit member details');
  check((await member.rpc('submit_member_clock', { p_race_id: 1, p_barcode: '000000' })).data?.status === 'rejected', 'wrong code rejected');
  check((await member.rpc('submit_member_clock', { p_race_id: 1, p_barcode: '00000126' })).data?.status === 'rejected', 'reference barcode is not the clocking code');
  const clock = await member.rpc('submit_member_clock', { p_race_id: 1, p_barcode: '482715' });
  check(clock.data?.status === 'accepted' && clock.data.flight_seconds > 3 * 3600 - 60, `member clocked with the code (${JSON.stringify(clock.data || clock.error)})`);
  check((await member.rpc('submit_member_nfc_clock', { p_tag: '04A23B1C' })).data?.status === 'duplicate', 'second clocking: duplicate');

  // Show-up and results.
  check((await admin.rpc('admin_show_up_tap', { p_tag: '04A23B1C', p_reader: 'wired' })).data?.status === 'verified', 'show-up verifies the result');
  const day = new Date(new Date(release).getTime() + 8 * 3600e3).toISOString().slice(0, 10);
  const results = await visitor.rpc('public_race_results', { p_club_id: 1, p_race_date: day });
  check(results.data?.length === 1 && results.data[0].rank === 1 && results.data[0].pigeon_ring === 'PH-1 P1' && results.data[0].verification === 'verified', `public results (${JSON.stringify(results.data || results.error)})`);
  check((await visitor.rpc('public_race_summaries', { p_club_id: 1, p_race_date: day })).data?.[0]?.birds_clocked === 1, 'public race summary');
  await admin.q('races', 'update', { values: { lap: 4 }, filters: [['id', 'eq', 1]] });
  check((await visitor.rpc('public_race_summaries', { p_club_id: 1, p_race_date: day })).data?.[0]?.lap === 4, 'race lap shown in the summary');
  const badLap = await admin.q('races', 'update', { values: { lap: 0 }, filters: [['id', 'eq', 1]] });
  check(!!badLap.error, 'lap 0 refused');

  // Moving the race point recalculates the distance (and keeps the history).
  await admin.q('race_points', 'update', { values: { latitude: 13.9 }, filters: [['id', 'eq', 1]] });
  const moved = await admin.q('race_entries', 'select', { columns: 'distance_m', single: 'single' });
  check(Math.abs(moved.data?.distance_m - 22883.959) < 0.01, `race point moved: distance recalculated (${moved.data?.distance_m})`);
  const history = await admin.q('audit_log', 'select', { columns: 'table_name,action,changed_by_name' });
  check(history.data?.some(h => h.table_name === 'clock_events' && h.changed_by_name === 'ana') && history.data.some(h => h.table_name === 'race_entries' && h.action === 'update'), 'change history recorded');
  check((await other.q('audit_log', 'select')).data?.length === 0, 'other club: no change history of club 1');

  // Loft reader: registered by the Super Admin, taps with its key.
  const dev = await sup.rpc('superadmin_register_rfid_device', { p_serial: '5c:cf:7f:12:34:56', p_name: 'Ana loft', p_club_id: 1, p_member_id: 1 });
  const key = dev.data?.device_key;
  check(key && dev.data.serial === '5CCF7F123456', 'reader registered');
  check((await reader.rpc('device_rfid_scan', { p_serial: '5CCF7F123456', p_key: 'wrong', p_tag: '04A23B1C' })).error?.code === '42501', 'reader with a wrong key refused');
  check((await reader.rpc('device_rfid_heartbeat', { p_serial: '5CCF7F123456', p_key: key, p_pending: 1 })).data?.status === 'online', 'reader heartbeat');
  check((await reader.rpc('device_rfid_scan', { p_serial: '5CCF7F123456', p_key: key, p_tag: '04A23B1C' })).data?.status === 'duplicate', 'reader tap of a clocked bird: duplicate');
  check((await admin.rpc('admin_list_rfid_devices')).data?.[0]?.is_online === true, 'club sees its reader online');
  check((await other.rpc('admin_list_rfid_devices')).data?.length === 0, 'other club does not see the reader');

  // Emails: one per account; reset needs a confirmed email.
  check((await member.rpc('account_set_email', { p_email: 'Ana@Example.com' })).data?.email === 'ana@example.com', 'member email saved (lower case)');
  check((await admin.rpc('account_set_email', { p_email: 'ana@example.com' })).error?.message.includes('already used'), 'same email on another account refused');
  check((await visitor.call('functions/avilonx-password-reset', { action: 'reset', username: 'ana' })).error?.code === 'NOT_SET_UP', 'reset email: not set up without email settings');

  // Landing page (Supabase-style address, raw answers), club requests, errors.
  const raw = async (name, args = {}, c = visitor) => (await fetch(`${BASE}/api/index.php?r=/rest/v1/rpc/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(args) })).json();
  const today = await raw('public_races_today');
  // "Today" is the Philippine date: the Derby (released 3 hours ago) counts only if that is still today there.
  const phDate = t => new Date(new Date(t).getTime() + 8 * 3600e3).toISOString().slice(0, 10);
  const derbyToday = phDate(release) === phDate(Date.now());
  check(Array.isArray(today) && (derbyToday ? today[0]?.race_name === 'Derby' && today[0].clocked === 1 && today[0].best_speed > 0 : !today.some(r => r.race_name === 'Derby')), `races today on the landing page (${JSON.stringify(today)})`);
  check((await raw('submit_club_request', { p_contact_name: 'Jo', p_club_name: 'New Club', p_phone: '09171234567', p_email: '', p_message: 'Hi' })).ok === true, 'club request sent');
  check((await raw('submit_club_request', { p_contact_name: 'J', p_club_name: 'X', p_phone: '', p_email: '' })).code === '22023', 'club request needs a name and a contact');
  check((await sup.rpc('superadmin_club_requests')).data?.[0]?.club_name === 'New Club', 'Super Admin sees club requests');
  check((await admin.rpc('superadmin_club_requests')).error?.code === '42501', 'club admin cannot see club requests');
  await raw('log_client_error', { p_message: 'Boom', p_page: 'pages/x', p_source: 'x.js:1' });
  await raw('log_client_error', { p_message: 'Boom', p_page: 'pages/x' });
  check((await sup.rpc('superadmin_client_errors')).data?.[0]?.count === 2, 'app errors grouped');

  // Season standings and members' reader status.
  await admin.q('races', 'update', { values: { status: 'closed' }, filters: [['id', 'eq', 1]] });
  const season = await admin.rpc('season_standings', { p_year: null });
  check(season.data?.races === 1 && season.data.lofts[0]?.points === 10 && season.data.lofts[0].wins === 1, `season standings (${JSON.stringify(season.data || season.error)})`);
  check((await member.rpc('member_reader_status')).data?.[0]?.name === 'Ana loft', 'member sees their loft reader');

  // Billing: birds encoded, bills by start/end date, invoice, warnings, closing a club.
  const phDay = new Date(Date.now() + 8 * 3600e3).toISOString().slice(0, 10);
  check(Array.isArray((await sup.rpc('superadmin_billing_summary', { p_start: phDay, p_end: phDay })).data), 'billing: summary for the dates');
  check((await admin.rpc('superadmin_create_bill', { p_club_id: 1, p_start: phDay, p_end: phDay })).error?.code === '42501', 'billing: club admin cannot make bills');
  check((await member.rpc('club_billing_status')).error?.code === '42501', 'billing: members do not see billing');
  check((await other.rpc('billing_bills', { p_club_id: 1 })).error?.code === '42501', 'billing: another club is refused');
  const bill = (await sup.rpc('superadmin_create_bill', { p_club_id: 1, p_start: phDay, p_end: phDay })).data;
  check(bill?.id && bill.settled_at === null, `billing: bill for the dates (${JSON.stringify(bill)})`);
  check(/overlap/.test((await sup.rpc('superadmin_create_bill', { p_club_id: 1, p_start: phDay, p_end: phDay })).error?.message || ''), 'billing: overlapping dates refused');
  const settled = (await sup.rpc('superadmin_settle_bill', { p_bill_id: bill?.id, p_paid_on: phDay, p_method: 'GCash', p_reference: 'R1', p_note: '' })).data;
  check(settled?.invoice_no === `AVX-${phDay.slice(0, 4)}-0001` && settled.settled_at, `billing: settled with invoice ${settled?.invoice_no}`);
  check((await admin.rpc('billing_bills', { p_club_id: null })).data?.[0]?.invoice_no === settled?.invoice_no, 'billing: club admin sees the settled bill');
  await sup.rpc('superadmin_send_warning', { p_club_id: 1, p_message: 'Please pay', p_bill_id: null });
  const warned = (await admin.rpc('club_account_status')).data;
  check(warned?.warnings?.length === 1 && warned.is_closed === false, 'billing: warning pops up for the club admin');
  await admin.rpc('club_dismiss_warning', { p_id: warned?.warnings?.[0]?.id });
  check((await admin.rpc('club_account_status')).data?.warnings?.length === 0, 'billing: a closed warning stays closed');
  await sup.rpc('superadmin_set_club_closed', { p_club_id: 1, p_closed: true, p_reason: 'Unpaid bill' });
  check((await admin.rpc('club_account_status')).data?.is_closed === true, 'billing: closed club knows it is closed');
  const locked = await admin.q('members', 'select');
  check(locked.error || (locked.data || []).length === 0, 'billing: closed club admin sees no club data');
  check((await member.q('members', 'select')).data?.length === 1, 'billing: members keep their access');
  await sup.rpc('superadmin_set_club_closed', { p_club_id: 1, p_closed: false, p_reason: '' });
  check((await admin.q('members', 'select')).data?.length >= 1, 'billing: reopened club admin is back');

  // Credits: 500 free, each bird entered uses the price per bird, buy / approve / decline / adjust.
  const credit = (await admin.rpc('club_credit_status')).data;
  check(credit?.balance === 495 && credit.bird_price === 5 && credit.birds_left === 99, `credits: 500 free minus one bird (${JSON.stringify(credit)})`);
  const ledger = (await admin.q('credit_ledger', 'select', { order: [['id', 'asc']] })).data || [];
  check(ledger.length === 2 && ledger[0].kind === 'starter' && ledger[1].kind === 'entry' && ledger[1].change === -5 && ledger[1].pigeon_ring, `credits: ledger (${JSON.stringify(ledger)})`);
  check(!(await member.q('credit_ledger', 'select')).data?.length && !(await other.q('credit_ledger', 'select')).data?.some(l => l.club_id === 1), 'credits: members and other clubs do not see the ledger');
  check((await member.rpc('club_credit_status')).error?.code === '42501', 'credits: members have no credits');
  check(/reference/.test((await admin.rpc('club_request_credits', { p_credits: 200, p_method: 'GCash', p_reference: '', p_note: '' })).error?.message || ''), 'credits: reference or receipt needed');
  const asked = (await admin.rpc('club_request_credits', { p_credits: 200, p_method: 'GCash', p_reference: 'REF123', p_note: '' })).data;
  check(asked?.status === 'pending' && asked.credits === 200, `credits: request sent (${JSON.stringify(asked)})`);
  check((await admin.rpc('superadmin_approve_credits', { p_id: asked?.id })).error?.code === '42501', 'credits: club admin cannot approve');
  const approved = (await sup.rpc('superadmin_approve_credits', { p_id: asked?.id, p_note: '' })).data;
  check(approved?.status === 'approved' && /^AVX-\d{4}-\d{4}$/.test(approved.receipt_no || ''), `credits: approved with a receipt (${JSON.stringify(approved)})`);
  check((await admin.rpc('club_credit_status')).data?.balance === 695, 'credits: approved credits added');
  const asked2 = (await admin.rpc('club_request_credits', { p_credits: 100, p_method: 'Cash', p_reference: '', p_note: '' })).data;
  check(/reason/.test((await sup.rpc('superadmin_decline_credits', { p_id: asked2?.id, p_reason: '' })).error?.message || ''), 'credits: decline needs a reason');
  check((await sup.rpc('superadmin_decline_credits', { p_id: asked2?.id, p_reason: 'No payment' })).data?.status === 'declined', 'credits: declined');
  check(/Not enough credits/.test((await sup.rpc('superadmin_adjust_credits', { p_club_id: 1, p_change: -5000, p_reason: 'Test' })).error?.message || ''), 'credits: never below 0');
  check((await sup.rpc('superadmin_adjust_credits', { p_club_id: 1, p_change: 5, p_reason: 'Bonus' })).data === 700, 'credits: adjusted');
  const overview = (await sup.rpc('superadmin_credit_overview')).data?.find(c => c.club_id === 1);
  check(overview?.balance === 700 && overview.bought_this_month === 200 && overview.used_this_month === 5, `credits: Super Admin overview (${JSON.stringify(overview)})`);
  check((await sup.rpc('superadmin_set_bird_price_all', { p_price: 5 })).error === null || (await sup.rpc('superadmin_set_bird_price_all', { p_price: 5 })).data >= 0, 'credits: one price for all clubs');
  check(!(await sup.q('payment_methods', 'insert', { values: { label: 'GCash', account_name: 'AvilonX', account_number: '0917' } })).error, 'payment method added');
  check((await admin.q('payment_methods', 'select')).data?.length === 1 && !(await member.q('payment_methods', 'select')).data?.length, 'payment methods: clubs see them, members do not');
  check((await admin.q('payment_methods', 'insert', { values: { label: 'Hack' } })).error, 'payment methods: only the Super Admin changes them');

  // Clock log, refused clocks on public results, released entries locked, Member ID by itself.
  const stuck = (await member.rpc('submit_member_sticker_clock', { p_code: '999999' })).data;
  check(stuck?.status === 'rejected' && /tries left/.test(stuck.message), `sticker clock without a race: wrong code (${JSON.stringify(stuck)})`);
  check((await member.rpc('submit_member_sticker_clock', { p_code: '482715' })).data?.status === 'duplicate', 'sticker clock without a race: finds the race');
  const log = (await member.q('member_sticker_log', 'select')).data || [];
  check(log.length === 3 && log.some(l => l.status === 'rejected'), `clock log written (${JSON.stringify(log)})`);
  check((await admin.q('member_sticker_log', 'select')).data?.length === 3, 'club sees the clock log');
  check((await member.rpc('submit_member_nfc_clock', { p_tag: 'zz', p_race_id: null })).data?.status === 'rejected', 'bad NFC tag is refused (and logged)');
  check((await member.q('member_sticker_log', 'select')).data?.some(l => l.method === 'nfc'), 'NFC taps in the clock log');
  check((await visitor.rpc('public_refused_clocks', { p_club_id: 1, p_race_date: phDay })).data?.some(r => r.code === '999999' && !/tries left/.test(r.reason)), 'public results: refused clock-ins');
  check(/released/.test((await admin.q('race_entries', 'update', { values: { remarks: ['P2'] }, filters: [['race_id', 'eq', 1]] })).error?.message || ''), 'released race: entries locked');
  const auto = (await admin.q('members', 'insert', { values: { full_name: 'Auto Id', loft_name: 'Auto Loft', latitude: 14, longitude: 121 }, returning: 'member_no', single: 'single' })).data;
  check(/^\d{3,}$/.test(auto?.member_no || ''), `Member ID filled in by itself (${JSON.stringify(auto)})`);
  check((await admin.rpc('admin_set_chat_clocking', { p_on: false })).data?.chat_clocking === false, 'chat clocking switched off');
  check((await member.rpc('member_telegram_status')).data?.eligible === true && (await sup.rpc('superadmin_set_telegram', { p_bot_username: '@avx_bot', p_function_url: 'https://x', p_new_secret: false })).data?.bot_username === 'avx_bot', 'Telegram settings');
  check((await visitor.rpc('public_race_summaries', { p_club_id: 1, p_race_date: phDay })).data?.every(r => 'release_sector' in r), 'public results: sector');

  // Push notifications: keys, subscribe, queued on a clocking and a race opening.
  const pushKey = (await member.call('functions/avilonx-push', { action: 'keys' })).data?.public;
  check(pushKey && Buffer.from(pushKey, 'base64url').length === 65, 'push keys made');
  check((await member.rpc('push_public_key')).data === pushKey, 'push public key');
  const ecdh = require('node:crypto').createECDH('prime256v1'); ecdh.generateKeys();
  const sub = { p_endpoint: 'https://127.0.0.1:9/push/abc', p_p256dh: ecdh.getPublicKey().toString('base64url'), p_auth: require('node:crypto').randomBytes(16).toString('base64url'), p_device: 'Test' };
  await member.rpc('push_subscribe', sub);
  check((await member.rpc('push_status', { p_endpoint: sub.p_endpoint })).data?.this_device === true, 'this device subscribed');
  await admin.q('races', 'insert', { values: { name: 'Race 2', race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'open', release_at_utc: new Date().toISOString() } });
  check((await member.rpc('push_test')).data?.ok === true, 'test notification queued');
  // The app's notifications: the same ones, kept for the app to ask for.
  const inbox = (await member.rpc('my_notifications', { p_after: 0 })).data || [];
  check(inbox.length >= 1 && inbox.every(n => n.title) && (await member.rpc('my_last_notification')).data >= inbox.at(-1).id, `app notifications kept (${inbox.length})`);
  check(!(await member.rpc('my_notifications', { p_after: inbox.at(-1)?.id || 0 })).data?.length, 'app notifications: only new ones');

  await new Promise(r => setTimeout(r, 1500));
  console.log('    push outbox checked by tests/run.sh');

  // Members in several clubs: join, approve with a Member ID, On / Off.
  const otherRace = (await other.q('races', 'insert', { values: { name: 'Other race', release_location: 'Lipa', release_latitude: 13.9, release_longitude: 121.1, status: 'draft' }, returning: 'id', single: 'single' })).data;
  check(!(await member.q('races', 'select')).data?.some(r => r.id === otherRace?.id), 'multi-club: other club races hidden before joining');
  check(!(await member.rpc('member_join_club', { p_club_id: 2, p_loft_name: 'Ana Lipa Loft', p_message: 'Hi' })).error, 'multi-club: join request sent');
  check(/waiting/.test((await member.rpc('member_join_club', { p_club_id: 2, p_loft_name: 'Ana Lipa Loft' })).error?.message || ''), 'multi-club: one request per club');
  check((await member.rpc('admin_join_requests')).error?.code === '42501', 'multi-club: members cannot see join requests');
  const reqs = (await other.rpc('admin_join_requests')).data;
  check(reqs?.requests?.length === 1 && reqs.requests[0].full_name === 'Ana Cruz', `multi-club: the club sees the request (${JSON.stringify(reqs)})`);
  check((await other.rpc('admin_decide_join_requests', { p_ids: [reqs?.requests?.[0]?.id], p_approve: true, p_member_nos: [String(reqs?.next_member_no)] })).data?.done === 1, 'multi-club: approved');
  const mine = (await member.rpc('member_my_clubs')).data;
  check(mine?.clubs?.length === 2 && mine.clubs.every(c => c.is_on), `multi-club: two clubs, both On (${JSON.stringify(mine?.clubs)})`);
  check((await member.q('races', 'select')).data?.some(r => r.id === otherRace?.id), 'multi-club: the other club races are visible when On');
  check((await other.q('members', 'select')).data?.some(m => m.loft_name === 'Ana Lipa Loft'), 'multi-club: member record made in the other club');
  await member.rpc('member_set_club_on', { p_club_id: 2, p_on: false });
  check(!(await member.q('races', 'select')).data?.some(r => r.id === otherRace?.id), 'multi-club: Off hides the club races');
  check(/switched off/.test((await member.rpc('submit_member_clock', { p_race_id: otherRace?.id, p_barcode: '123456' })).error?.message || ''), 'multi-club: Off blocks clocking there');
  await member.rpc('member_set_club_on', { p_club_id: 2, p_on: true });

  // One sticker in several clubs: the same person's bird may be entered with the same
  // sticker in races of different clubs; another person may not use it.
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000901', p_scratch_code: '901901' });
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000902', p_scratch_code: '902902' });
  const raceAt = (club, name) => club.q('races', 'insert', { values: { name, release_location: 'Lipa', release_latitude: 13.9, release_longitude: 121.1, status: 'draft', requires_bonding: false }, returning: 'id', single: 'single' }).then(r => r.data);
  const sunday = await raceAt(admin, 'Sunday Race'), derby = await raceAt(other, 'Lipa Derby'), cup2 = await raceAt(other, 'Lipa Cup'), cup3 = await raceAt(other, 'Lipa Cup 3');
  const anaInClub2 = (await other.q('members', 'select', { filters: [['loft_name', 'eq', 'Ana Lipa Loft']] })).data?.[0];
  const enter = (club, race, memberId, ring, barcode) => club.q('race_entries', 'insert', { values: { race_id: race?.id, member_id: memberId, pigeon_ring: ring, barcode, distance_m: 50000 }, returning: 'id', single: 'single' });
  const anaSunday = await enter(admin, sunday, 1, 'PH-ANA-9', '00000901');
  const anaDerby = await enter(other, derby, anaInClub2?.id, 'PH-ANA-9', '00000901');
  check(anaSunday.data?.id && anaDerby.data?.id, `same person: one sticker in two clubs (${JSON.stringify([anaSunday.error, anaDerby.error])})`);
  const stranger = (await other.q('members', 'insert', { values: { member_no: 'S-1', full_name: 'Sam Lee', loft_name: 'Lee Loft', latitude: 13.9, longitude: 121.1 }, returning: 'id', single: 'single' })).data;
  const sameStickerMsg = 'Sticker 00000901 is already entered for another member\'s bird in another club. One sticker is for one person\'s bird.';
  const strangerTry = await enter(other, cup2, stranger?.id, 'PH-SAM-1', '00000901');
  check(strangerTry.error?.code === '23514' && strangerTry.error.message === sameStickerMsg, `another person cannot use the sticker (${JSON.stringify(strangerTry)})`);
  check(!/Ana|Mayma/.test(strangerTry.error?.message || ''), 'the refusal names no other member or club');
  const anaNoLogin = (await other.q('members', 'insert', { values: { member_no: 'S-2', full_name: 'Ana Cruz', loft_name: 'Sky Loft', latitude: 13.9, longitude: 121.1 }, returning: 'id', single: 'single' })).data;
  check((await enter(other, cup2, anaNoLogin?.id, 'PH-ANA-8', '00000901')).error?.code === '23514', 'a record without a login is not the same person');
  const samEntry = await enter(other, cup3, stranger?.id, 'PH-SAM-2', '00000902');
  const samMove = await other.q('race_entries', 'update', { values: { barcode: '00000901' }, filters: [['id', 'eq', samEntry.data?.id]] });
  check(samEntry.data?.id && samMove.error?.code === '23514', `changing an entry to another person's sticker is refused (${JSON.stringify([samEntry.error, samMove])})`);

  // One scan clocks the bird in every club's race, at the same time.
  // Released a minute ago: the same race day in the Philippines as now, even just after midnight.
  const pastAt = new Date(Date.now() - 60e3).toISOString(), futureAt = new Date(Date.now() + 2 * 3600e3).toISOString();
  const openRace = (club, race, at) => club.q('races', 'update', { values: { status: 'open', release_at_utc: at }, filters: [['id', 'eq', race?.id]] });
  await openRace(admin, sunday, pastAt); await openRace(other, derby, pastAt);
  const scan = code => member.rpc('submit_member_sticker_clock', { p_code: code }).then(r => r.data || r.error);
  const lastOf = async c => (await c.rpc('my_last_notification')).data || 0;
  const newOf = async (c, after) => ((await c.rpc('my_notifications', { p_after: after })).data || []);
  const [m0, a0, o0] = [await lastOf(member), await lastOf(admin), await lastOf(other)];
  const both = await scan('901901');
  // One notification to the member for the whole scan, naming both clubs; each club's admin gets its own race only.
  const memberNew = (await newOf(member, m0)).filter(n => /PH-ANA-9 was clocked/.test(n.title));
  check(memberNew.length === 1 && /Mayma Club: Sunday Race/.test(memberNew[0].body) && /Other Club: Lipa Derby/.test(memberNew[0].body), `one member notification for a two-club scan (${JSON.stringify(memberNew)})`);
  const adminNew = await newOf(admin, a0), otherNew = await newOf(other, o0);
  check(adminNew.length === 1 && /Sunday Race/.test(adminNew[0].body) && !/Lipa Derby/.test(adminNew[0].body)
    && otherNew.length === 1 && /Lipa Derby/.test(otherNew[0].body) && !/Sunday Race/.test(otherNew[0].body), `each club's admins: their own race (${JSON.stringify([adminNew, otherNew])})`);
  const bothRaces = [`${both?.race} (${both?.club_name})`, ...(both?.also_clocked || []).map(c => `${c.race} (${c.club_name})`)].sort();
  check(both?.status === 'accepted' && JSON.stringify(bothRaces) === JSON.stringify(['Lipa Derby (Other Club)', 'Sunday Race (Mayma Club)']) && Array.isArray(both.not_clocked) && !both.not_clocked.length,
    `one scan clocks both clubs (${JSON.stringify(both)})`);
  const clockOf = async (club, entryId) => (await club.q('clock_events', 'select', { filters: [['race_entry_id', 'eq', entryId]] })).data || [];
  const [c1, c2] = [await clockOf(admin, anaSunday.data?.id), await clockOf(other, anaDerby.data?.id)];
  check(c1.length === 1 && c2.length === 1 && c1[0].received_at_utc === c2[0].received_at_utc, `same arrival time in both races (${JSON.stringify([c1, c2])})`);
  check((await scan('901901'))?.status === 'duplicate', 'second scan: already clocked');
  // Not released yet in club 2: clocked in club 1 only, then in club 2 after its release.
  for (const [code, num] of [['903903', '00000903'], ['904904', '00000904']]) await sup.rpc('superadmin_register_sticker', { p_barcode_number: num, p_scratch_code: code });
  const sunday2 = await raceAt(admin, 'Sunday Race 2'), derby2 = await raceAt(other, 'Lipa Derby 2');
  await enter(admin, sunday2, 1, 'PH-ANA-7', '00000903'); await enter(other, derby2, anaInClub2?.id, 'PH-ANA-7', '00000903');
  await openRace(admin, sunday2, pastAt); await openRace(other, derby2, futureAt);
  const m1 = await lastOf(member);
  const early = await scan('903903');
  const earlyNew = (await newOf(member, m1)).filter(n => /PH-ANA-7 was clocked/.test(n.title));
  check(earlyNew.length === 1 && /^Sunday Race 2 · /.test(earlyNew[0].body), `one race clocked: today's notification (${JSON.stringify(earlyNew)})`);
  check(early?.status === 'accepted' && early.race === 'Sunday Race 2' && !early.also_clocked?.length
    && JSON.stringify(early.not_clocked) === JSON.stringify([{ race: 'Lipa Derby 2', club_name: 'Other Club', reason: 'not released yet' }]), `club 2 not released yet (${JSON.stringify(early)})`);
  await other.q('races', 'update', { values: { release_at_utc: pastAt }, filters: [['id', 'eq', derby2?.id]] });
  const later = await scan('903903');
  check(later?.status === 'accepted' && later.race === 'Lipa Derby 2' && !later.also_clocked?.length, `after its release club 2 is clocked (${JSON.stringify(later)})`);
  // A club switched Off is not clocked, and says why.
  const sunday3 = await raceAt(admin, 'Sunday Race 3'), derby3 = await raceAt(other, 'Lipa Derby 3');
  await enter(admin, sunday3, 1, 'PH-ANA-6', '00000904'); await enter(other, derby3, anaInClub2?.id, 'PH-ANA-6', '00000904');
  await openRace(admin, sunday3, pastAt); await openRace(other, derby3, pastAt);
  await member.rpc('member_set_club_on', { p_club_id: 2, p_on: false });
  const offScan = await scan('904904');
  check(offScan?.status === 'accepted' && offScan.race === 'Sunday Race 3' && offScan.not_clocked?.[0]?.reason === 'switched Off: turn it On in Settings → My clubs', `a club switched Off is not clocked (${JSON.stringify(offScan)})`);
  await member.rpc('member_set_club_on', { p_club_id: 2, p_on: true });
  // A race chosen on the Sticker tab: only that race is looked at.
  const scanIn = (code, race) => member.rpc('submit_member_sticker_clock', { p_code: code, p_race_id: race?.id }).then(r => r.data || r.error);
  const inSunday3 = await scanIn('904904', sunday3);
  check(inSunday3?.status === 'duplicate' && inSunday3.race === 'Sunday Race 3' && !inSunday3.not_clocked?.length && !(await clockOf(other, (await other.q('race_entries', 'select', { filters: [['race_id', 'eq', derby3?.id]] })).data?.[0]?.id)).length,
    `chosen race: the other club's race is left alone (${JSON.stringify(inSunday3)})`);
  const wrongRace = await scanIn('904904', sunday2);
  check(wrongRace?.status === 'rejected' && /in this race/.test(wrongRace.message), `chosen race without this sticker: refused (${JSON.stringify(wrongRace)})`);
  const inDerby3 = await scanIn('904904', derby3);
  check(inDerby3?.status === 'accepted' && inDerby3.race === 'Lipa Derby 3' && !inDerby3.also_clocked?.length, `chosen race: clocked there (${JSON.stringify(inDerby3)})`);

  // Shared entries ("Also join"): club 1 enters Ana's bird once and sends it to her record in club 2.
  for (const [code, num] of [['941941', '00000941'], ['942942', '00000942'], ['943943', '00000943']]) await sup.rpc('superadmin_register_sticker', { p_barcode_number: num, p_scratch_code: code });
  const shareA = await raceAt(admin, 'Share Race A'), shareB = await raceAt(other, 'Share Race B'), shareB2 = await raceAt(other, 'Share Race B2');
  const shareBonded = (await other.q('races', 'insert', { values: { name: 'Share Bonded', release_location: 'Lipa', release_latitude: 13.9, release_longitude: 121.1, status: 'draft', requires_bonding: true }, returning: 'id', single: 'single' })).data;
  const sh1 = (await enter(admin, shareA, 1, 'PH-SH-1', '00000941')).data, sh2 = (await enter(admin, shareA, 1, 'PH-SH-2', '00000942')).data, sh3 = (await enter(admin, shareA, 1, 'PH-SH-3', '00000943')).data;
  const targets = (await admin.rpc('admin_entry_share_targets', { p_member_id: 1 })).data || [];
  const t2 = targets.find(t => t.club_name === 'Other Club');
  check(t2 && t2.member_id === anaInClub2?.id && [shareB, shareB2, shareBonded].every(r => t2.races.some(x => x.id === r?.id)) && !targets.some(t => t.club_id === 1),
    `Also join: the clubs and races of the same person (${JSON.stringify(targets)})`);
  check(((await admin.rpc('admin_entry_share_targets', { p_member_id: stranger?.id })).error?.message || '').includes('member of this club'), 'Also join: only members of this club');
  check((await member.rpc('admin_entry_share_send', { p_entry_id: sh1?.id, p_race_ids: [shareB?.id] })).error?.code === '42501', 'Also join: club accounts only');
  check(/not in your club/.test((await other.rpc('admin_entry_share_send', { p_entry_id: sh1?.id, p_race_ids: [shareB?.id] })).error?.message || ''), "Also join: another club's entry cannot be sent");
  check(/cannot be joined/.test((await admin.rpc('admin_entry_share_send', { p_entry_id: sh1?.id, p_race_ids: [shareA?.id] })).error?.message || ''), 'Also join: only the other clubs\' races');
  const [o0share] = [await lastOf(other)];
  const sent1 = (await admin.rpc('admin_entry_share_send', { p_entry_id: sh1?.id, p_race_ids: [shareB?.id, shareB2?.id] })).data;
  check(sent1?.sent === 2 && sent1.shares.every(x => x.status === 'pending'), `Also join: sent to two races (${JSON.stringify(sent1)})`);
  check((await newOf(other, o0share)).some(n => /Shared entry: PH-SH-1/.test(n.title)), 'Also join: the other club is notified');
  check((await other.rpc('admin_entry_shares_waiting')).data === 2, 'Also join: two waiting in the other club');
  // Leaving a race out of the list cancels that send; the same list twice sends nothing new.
  const sent1b = (await admin.rpc('admin_entry_share_send', { p_entry_id: sh1?.id, p_race_ids: [shareB?.id] })).data;
  check(sent1b?.sent === 0 && sent1b.kept === 1 && sent1b.cancelled === 1, `Also join: a race left out is cancelled (${JSON.stringify(sent1b)})`);
  await admin.rpc('admin_entry_share_send', { p_entry_id: sh2?.id, p_race_ids: [shareB?.id] });
  await admin.rpc('admin_entry_share_send', { p_entry_id: sh3?.id, p_race_ids: [shareBonded?.id] });
  // A changed ring follows a pending send; a deleted entry cancels it.
  await admin.q('race_entries', 'update', { values: { pigeon_ring: 'PH-SH-2X' }, filters: [['id', 'eq', sh2?.id]] });
  const shInbox = (await other.rpc('admin_entry_shares_list', { p_status: 'pending' })).data;
  const row1 = shInbox?.rows.find(r => r.pigeon_ring === 'PH-SH-1'), row2 = shInbox?.rows.find(r => r.pigeon_ring === 'PH-SH-2X'), row3 = shInbox?.rows.find(r => r.pigeon_ring === 'PH-SH-3');
  check(shInbox?.accept === true && shInbox.counts.pending === 3 && row1?.from_club === 'Mayma Club' && row1.barcode === '00000941' && row1.member_id === anaInClub2?.id && row3?.needs_bird === true && row3.bird_found === false,
    `Shared entries: the other club's list (${JSON.stringify(shInbox)})`);
  check((await admin.rpc('admin_entry_shares_decide', { p_ids: [row1?.id], p_accept: true })).error, 'Shared entries: only the receiving club decides');
  const creditB0 = (await other.rpc('club_credit_status')).data?.balance;
  const acc = await other.rpc('admin_entry_shares_decide', { p_ids: [row1?.id], p_accept: true });
  check(acc.data?.changed === 1, `Shared entries: accepted (${JSON.stringify(acc)})`);
  const madeB = (await other.q('race_entries', 'select', { filters: [['race_id', 'eq', shareB?.id], ['barcode', 'eq', '00000941']] })).data?.[0];
  check(madeB && madeB.member_id === anaInClub2?.id && madeB.pigeon_ring === 'PH-SH-1', `Shared entries: the entry is made in the other club (${JSON.stringify(madeB)})`);
  check((await other.rpc('club_credit_status')).data?.balance === creditB0 - 5, 'Shared entries: the receiving club pays for the bird');
  check(/bonded birds only/.test((await other.rpc('admin_entry_shares_decide', { p_ids: [row3?.id], p_accept: true })).error?.message || ''), 'Shared entries: a bonded race needs the bird bonded first');
  check(/reason/.test((await other.rpc('admin_entry_shares_decide', { p_ids: [row2?.id], p_accept: false, p_reason: '' })).error?.message || ''), 'Shared entries: a decline needs a reason');
  check((await other.rpc('admin_entry_shares_decide', { p_ids: [row2?.id], p_accept: false, p_reason: 'Not a member here this season' })).data?.changed === 1, 'Shared entries: declined');
  const fromSide = (await admin.rpc('admin_entry_shares_sent', { p_race_id: shareA?.id })).data || [];
  check(fromSide.find(x => x.entry_id === sh1?.id)?.status === 'accepted' && fromSide.find(x => x.entry_id === sh2?.id)?.reason === 'Not a member here this season'
    && fromSide.find(x => x.entry_id === sh3?.id)?.status === 'pending', `Shared entries: the sending club sees each status (${JSON.stringify(fromSide)})`);
  await admin.q('race_entries', 'delete', { filters: [['id', 'eq', sh3?.id]] });
  check((await other.rpc('admin_entry_shares_waiting')).data === 0, 'Shared entries: a deleted entry cancels its send');
  // A released race: the pending send lapses.
  const shareLate = await raceAt(other, 'Share Late');
  await admin.rpc('admin_entry_share_send', { p_entry_id: sh2?.id, p_race_ids: [shareLate?.id] });
  await other.q('races', 'update', { values: { status: 'open', release_at_utc: pastAt }, filters: [['id', 'eq', shareLate?.id]] });
  check((await other.rpc('admin_entry_shares_list', { p_status: 'expired' })).data?.rows?.some(r => r.race_name === 'Share Late'), 'Shared entries: lapsed when the race is released');
  // One scan clocks the shared bird in both clubs.
  await openRace(admin, shareA, pastAt); await openRace(other, shareB, pastAt);
  const shScan = await scan('941941');
  const shRaces = [shScan?.race, ...(shScan?.also_clocked || []).map(c => c.race)].sort();
  check(shScan?.status === 'accepted' && JSON.stringify(shRaces) === JSON.stringify(['Share Race A', 'Share Race B']), `Shared entries: one scan clocks both races (${JSON.stringify(shScan)})`);
  check((await member.rpc('admin_set_shared_entries', { p_on: false })).error?.code === '42501', 'Shared entries setting: club administrator only');
  await other.rpc('admin_set_shared_entries', { p_on: false });
  check(!((await admin.rpc('admin_entry_share_targets', { p_member_id: 1 })).data || []).some(t => t.club_name === 'Other Club'), 'Shared entries: a club that takes none is not offered');
  await other.rpc('admin_set_shared_entries', { p_on: true });

  // Offline clocking: a scan kept on the phone with no signal is sent later with its scan time.
  for (const [code, num] of [['931931', '00000931'], ['932932', '00000932'], ['933933', '00000933'], ['934934', '00000934'], ['935935', '00000935'], ['936936', '00000936']]) await sup.rpc('superadmin_register_sticker', { p_barcode_number: num, p_scratch_code: code });
  const offRace = await raceAt(admin, 'Offline Race');
  for (const n of [1, 2, 3, 4, 5, 6]) await enter(admin, offRace, 1, `PH-OFF-${n}`, `0000093${n}`);
  await openRace(admin, offRace, new Date(Date.now() - 30 * 60e3).toISOString());
  const ago = m => new Date(Date.now() - m * 60e3).toISOString();
  const phoneScan = (code, scanned, synced) => member.rpc('submit_member_sticker_clock', { p_code: code, p_race_id: offRace?.id, p_scanned_at: scanned, p_synced_at: synced }).then(r => r.data || r.error);
  const secs = t => Math.round(Date.parse(t) / 1000);
  const kept = await phoneScan('931931', ago(10), ago(15));
  check(kept?.status === 'accepted' && Math.abs(secs(kept.received_at_utc) - secs(ago(10))) <= 2 && kept.time_source === 'phone' && /Scan time recorded \(saved with no signal\)/.test(kept.message) && /no signal/.test(kept.message),
    `offline scan: the scan time is used (${JSON.stringify(kept)})`);
  const early2 = await phoneScan('932932', ago(40), ago(45));
  check(early2?.status === 'rejected' && /release/i.test(early2.message || ''), `offline scan before the release: refused (${JSON.stringify(early2)})`);
  const ahead = await phoneScan('933933', new Date(Date.now() + 10 * 60e3).toISOString(), ago(1));
  check(ahead?.status === 'accepted' && ahead.time_source === 'server' && Math.abs(secs(ahead.received_at_utc) - Date.now() / 1000) <= 5, `phone clock ahead: server time (${JSON.stringify(ahead)})`);
  const changed = await phoneScan('934934', ago(10), ago(2));
  check(changed?.status === 'accepted' && changed.time_source === 'server' && /changed/.test(changed.message), `phone clock changed after the last contact: server time (${JSON.stringify(changed)})`);
  check((await member.rpc('admin_set_offline_clock', { p_on: false })).error?.code === '42501', 'offline clock setting: club administrator only');
  check((await admin.rpc('admin_set_offline_clock', { p_on: false })).data, 'club switches the scan time off');
  const offClub = await phoneScan('935935', ago(5), ago(8));
  check(offClub?.status === 'accepted' && offClub.time_source === 'server', `scan time off: the time received is used (${JSON.stringify(offClub)})`);
  await admin.rpc('admin_set_offline_clock', { p_on: true });
  const stale = await phoneScan('936936', ago(26 * 60), ago(27 * 60));
  check(stale?.status === 'rejected' && /24 hours/.test(stale.message || ''), `offline scan older than 24 hours: refused (${JSON.stringify(stale)})`);
  const offDay = new Date(Date.now() - 30 * 60e3 + 8 * 3600e3).toISOString().slice(0, 10);
  const offPub = ((await visitor.rpc('public_race_results', { p_club_id: 1, p_race_date: offDay })).data || []).filter(r => r.race_name === 'Offline Race');
  check(offPub.find(r => r.pigeon_ring === 'PH-OFF-1')?.offline === true && offPub.find(r => r.pigeon_ring === 'PH-OFF-3')?.offline === false, `results: the Offline tag (${JSON.stringify(offPub.map(r => [r.pigeon_ring, r.offline]))})`);

  // Check sticker: a code that matched nothing is saved for one bird, at the time it was sent;
  // tagged in the results until the club accepts it (a normal clocking) or rejects it (gone, done).
  for (const [code, num] of [['918918', '00000918'], ['919919', '00000919']]) await sup.rpc('superadmin_register_sticker', { p_barcode_number: num, p_scratch_code: code });
  const csRace = await raceAt(admin, 'CS Race');
  const csA = await enter(admin, csRace, 1, 'PH-ANA-CS1', '00000918'), csB = await enter(admin, csRace, 1, 'PH-ANA-CS2', '00000919');
  await openRace(admin, csRace, pastAt);
  const csDay = new Date(Date.parse(pastAt) + 8 * 3600e3).toISOString().slice(0, 10);
  const csPub = async () => ((await visitor.rpc('public_race_results', { p_club_id: 1, p_race_date: csDay })).data || []).filter(r => r.race_name === 'CS Race');
  const wrong1 = await scanIn('777777', csRace);
  const offerIds = (wrong1?.check_sticker?.birds || []).map(b => b.entry_id);
  check(wrong1?.status === 'rejected' && wrong1.check_sticker?.log_id && offerIds.includes(csA.data?.id) && offerIds.includes(csB.data?.id) && (wrong1.check_sticker.birds || []).every(b => b.race === 'CS Race'),
    `wrong code: Check sticker offered for the chosen race's birds (${JSON.stringify(wrong1)})`);
  const saveA = (await member.rpc('submit_member_check_sticker', { p_log_id: wrong1?.check_sticker?.log_id, p_entry_id: csA.data?.id })).data;
  check(saveA?.status === 'accepted' && saveA.check_sticker === true && saveA.code === '777777' && saveA.race === 'CS Race', `Check sticker saved (${JSON.stringify(saveA)})`);
  check(/already used|not a wrong code/.test((await member.rpc('submit_member_check_sticker', { p_log_id: wrong1?.check_sticker?.log_id, p_entry_id: csB.data?.id })).error?.message || ''), 'one save per wrong code');
  const wrong2 = await scanIn('777778', csRace);
  check(!(wrong2?.check_sticker?.birds || []).some(b => b.entry_id === csA.data?.id), `a saved bird is not offered again (${JSON.stringify(wrong2?.check_sticker)})`);
  check(/cannot be saved/.test((await member.rpc('submit_member_check_sticker', { p_log_id: wrong2?.check_sticker?.log_id, p_entry_id: csA.data?.id })).error?.message || ''), 'one Check sticker per bird per race');
  const pubA = (await csPub()).find(r => /PH-ANA-CS1/.test(r.pigeon_ring));
  check(pubA?.check_sticker === true && pubA.rank === 1, `in the results with the Check sticker tag, ranked (${JSON.stringify(pubA)})`);
  check(/Check sticker/.test((await scanIn('918918', csRace))?.message || ''), 'the real sticker later: already clocked (Check sticker)');
  check(((await member.q('member_sticker_log', 'select')).data || []).some(l => l.code === '777777' && l.check_status === 'waiting' && l.pigeon_ring === 'PH-ANA-CS1'), 'clock history: Check sticker, waiting');
  const csList = (await admin.rpc('admin_check_sticker_list', { p_status: 'waiting' })).data;
  const rowA = csList?.rows?.find(r => r.pigeon_ring === 'PH-ANA-CS1');
  check(csList?.allow === true && csList.counts?.waiting === 1 && rowA?.code === '777777' && rowA.scratch_code === '918918' && rowA.rank === 1, `club's Check sticker list (${JSON.stringify(csList)})`);
  check((await member.rpc('admin_check_sticker_list', { p_status: 'waiting' })).error, 'members cannot open the club list');
  check(/Nothing to change/.test((await other.rpc('admin_check_sticker_decide', { p_ids: [rowA?.id], p_accept: true })).error?.message || ''), "another club cannot accept it");
  check(/reason/.test((await admin.rpc('admin_check_sticker_decide', { p_ids: [rowA?.id], p_accept: false, p_reason: '' })).error?.message || ''), 'a reject needs a reason');
  check((await admin.rpc('admin_check_sticker_decide', { p_ids: [rowA?.id], p_accept: true })).data?.changed === 1, 'accepted');
  const pubA2 = (await csPub()).find(r => /PH-ANA-CS1/.test(r.pigeon_ring));
  check(pubA2 && pubA2.check_sticker === false && pubA2.rank === 1, `accepted: a normal result, no tag (${JSON.stringify(pubA2)})`);
  check(((await member.q('member_sticker_log', 'select')).data || []).some(l => l.code === '777777' && l.check_status === 'accepted'), 'clock history: accepted');
  // Rejected: out of the results, and the bird cannot be clocked again in that race.
  const saveB = (await member.rpc('submit_member_check_sticker', { p_log_id: wrong2?.check_sticker?.log_id, p_entry_id: csB.data?.id })).data;
  const rowB = (await admin.rpc('admin_check_sticker_list', { p_status: 'waiting' })).data?.rows?.find(r => r.pigeon_ring === 'PH-ANA-CS2');
  check(saveB?.status === 'accepted' && rowB, `second bird saved (${JSON.stringify(saveB)})`);
  check((await admin.rpc('admin_check_sticker_decide', { p_ids: [rowB?.id], p_accept: false, p_reason: 'Sticker code does not match' })).data?.status === 'rejected', 'rejected');
  check(!(await csPub()).some(r => /PH-ANA-CS2/.test(r.pigeon_ring)), 'rejected: out of the results');
  const csAgain = await scanIn('919919', csRace);
  check(csAgain?.status === 'rejected' && /cannot be clocked again/.test(csAgain.message), `rejected bird: the real sticker cannot clock it again (${JSON.stringify(csAgain)})`);
  check(((await member.q('member_sticker_log', 'select')).data || []).some(l => l.code === '777778' && l.check_status === 'rejected' && /Sticker code does not match/.test(l.message)), 'clock history: rejected by club, with the reason');
  check(((await admin.rpc('admin_check_sticker_list', { p_status: 'rejected' })).data?.rows || []).some(r => r.reason === 'Sticker code does not match'), 'club list: rejected with the reason');
  // The club turns it Off: no offer.
  check((await admin.rpc('admin_set_check_sticker', { p_on: false })).data?.allow === false, 'Check sticker switched Off');
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000931', p_scratch_code: '931931' });
  const csC = await enter(admin, csRace, 1, 'PH-ANA-CS3', '00000931');
  check(!(await scanIn('777779', csRace))?.check_sticker, 'switched Off: no Check sticker offer');
  await admin.rpc('admin_set_check_sticker', { p_on: true });
  const csOn = await scanIn('777780', csRace);
  check((csOn?.check_sticker?.birds || []).some(b => b.entry_id === csC.data?.id), `switched On again: offered (${JSON.stringify([csOn, csC])})`);

  // Entering the member in a club's race switches that club On (and tells them).
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000905', p_scratch_code: '905905' });
  const club2On = async () => ((await member.rpc('member_my_clubs')).data?.clubs || []).find(c => c.club_id === 2)?.is_on;
  await member.rpc('member_set_club_on', { p_club_id: 2, p_on: false });
  check(await club2On() === false, 'club 2 switched Off by the member');
  const autoEntry = await enter(other, cup2, anaInClub2?.id, 'PH-ANA-5', '00000905');
  check(autoEntry.data?.id && await club2On() === true, `entered in a club 2 race: club 2 is On again (${JSON.stringify(autoEntry.error)})`);
  check(((await member.rpc('my_notifications', { p_after: 0 })).data || []).some(n => n.title === 'Club switched On'), 'the member is told the club is On');
  await member.rpc('member_set_club_on', { p_club_id: 2, p_on: false });
  const moveOn = await other.q('race_entries', 'update', { values: { race_id: cup3?.id }, filters: [['id', 'eq', autoEntry.data?.id]] });
  check(!moveOn.error && await club2On() === true, `entry moved to another race: club 2 is On again (${JSON.stringify(moveOn)})`);

  // "This is me": a member asking to join can name their record in that club.
  const club1Rec = async (no, name, loft, username) => {
    const made = (await admin.q('members', 'insert', { values: { member_no: no, full_name: name, loft_name: loft, latitude: 14, longitude: 121, phone: '0917', address: 'Lipa' }, returning: 'id', single: 'single' })).data;
    if (username) await admin.rpc('admin_create_member_account', { p_member_id: made?.id, p_username: username, p_password: 'askpass12' });
    return made;
  };
  const ben7 = await club1Rec('B-7', 'Rey Bautista', 'Bautista Loft'), ben8 = await club1Rec('B-8', 'REY  bautista', 'Old Loft', 'ben8'), carl = await club1Rec('C-1', 'Carl Go', 'Go Loft');
  const benHome = (await other.q('members', 'insert', { values: { member_no: 'B-2', full_name: 'Rey Bautista', loft_name: 'Bautista Loft', latitude: 13.9, longitude: 121.1 }, returning: 'id', single: 'single' })).data;
  await other.rpc('admin_create_member_account', { p_member_id: benHome?.id, p_username: 'ben2', p_password: 'askpass12' });
  const ben = client(); await ben.login('ben2', 'askpass12');
  const benCheck = (await ben.rpc('member_join_check', { p_club_id: 1 })).data;
  check(JSON.stringify((benCheck?.matches || []).map(m => [m.member_no, m.has_account])) === JSON.stringify([['B-7', false], ['B-8', true]])
    && benCheck.matches.every(m => !('phone' in m) && !('address' in m) && !('latitude' in m)), `join check: the club's records with my name (${JSON.stringify(benCheck)})`);
  const claim = id => ben.rpc('member_join_club', { p_club_id: 1, p_loft_name: 'Bautista Loft', p_claim_member_id: id });
  check((await claim(ben8?.id)).error?.code === '22023', 'a record with an account cannot be claimed');
  check((await claim(stranger?.id)).error?.code === '22023', 'a record of another club cannot be claimed');
  check((await claim(carl?.id)).error?.code === '22023', 'a record with another name cannot be claimed');
  const claimed = await claim(ben7?.id);
  const benReq = ((await ben.rpc('member_my_clubs')).data?.requests || []).find(r => r.club_id === 1);
  check(!claimed.error && benReq?.claim_member_no === 'B-7', `"This is me" saved with the request (${JSON.stringify([claimed.error, benReq])})`);
  check((await admin.rpc('member_join_check', { p_club_id: 1 })).error?.code === '42501', 'join check is for members');

  // The admin sees the claim, preselected; a claim that went stale is dropped.
  const reyReq = ((await admin.rpc('admin_join_requests')).data?.requests || []).find(r => r.loft_name === 'Bautista Loft');
  check(reyReq?.claim_member_id === ben7?.id && reyReq.suggested_member_id === ben7?.id, `the admin sees "This is me", preselected (${JSON.stringify(reyReq)})`);
  const mia1 = await club1Rec('M-1', 'Mia Lim', 'Lim Loft');
  const miaHome = (await other.q('members', 'insert', { values: { member_no: 'M-2', full_name: 'Mia Lim', loft_name: 'Lim Loft', latitude: 13.9, longitude: 121.1 }, returning: 'id', single: 'single' })).data;
  await other.rpc('admin_create_member_account', { p_member_id: miaHome?.id, p_username: 'mia2', p_password: 'askpass12' });
  const mia = client(); await mia.login('mia2', 'askpass12');
  check(!(await mia.rpc('member_join_club', { p_club_id: 1, p_loft_name: 'Lim Loft', p_claim_member_id: mia1?.id })).error, 'Mia says M-1 is her');
  await admin.rpc('admin_create_member_account', { p_member_id: mia1?.id, p_username: 'mia1', p_password: 'askpass12' });
  const miaReq = ((await admin.rpc('admin_join_requests')).data?.requests || []).find(r => r.loft_name === 'Lim Loft');
  check(miaReq && miaReq.claim_member_id === null, `a claimed record that now has an account: no claim shown (${JSON.stringify(miaReq)})`);
  check(/already has their own login/.test((await admin.rpc('admin_decide_join_requests', { p_ids: [miaReq?.id], p_approve: true, p_member_nos: [''], p_link_member_ids: [mia1?.id] })).error?.message || ''), 'merging into it still needs the login move');

  // member_races_all: the races of all my clubs, with my birds, "also in" and same-day.
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000906', p_scratch_code: '906906' });
  const draftCup = await raceAt(admin, 'Draft Cup'); await raceAt(admin, 'Empty Draft');
  await enter(admin, draftCup, 1, 'PH-ANA-4', '00000906');
  const all = (await member.rpc('member_races_all')).data;
  const allRaces = all?.races || [], allEntries = allRaces.flatMap(r => r.entries || []);
  check(allRaces.length && allRaces.every(r => [1, 2].includes(r.club_id) && r.club_name), `only my clubs (${JSON.stringify(allRaces.map(r => [r.club_id, r.name]))})`);
  check(!allEntries.some(e => /SAM/.test(e.pigeon_ring)), 'only my own entries');
  const sundayRow = allRaces.find(r => r.name === 'Sunday Race'), sundayEntry = sundayRow?.entries?.find(e => e.barcode === '00000901');
  check(JSON.stringify(sundayEntry?.also_in) === JSON.stringify([{ club_name: 'Other Club', race_name: 'Lipa Derby' }]) && sundayEntry.clocked === true && sundayEntry.clocked_at_utc,
    `also in the other club, clocked (${JSON.stringify(sundayEntry)})`);
  check(sundayRow?.status === 'open' && sundayRow.club_name === 'Mayma Club' && /^\d{4}-\d{2}-\d{2}$/.test(sundayRow.race_date), `race row (${JSON.stringify(sundayRow && { ...sundayRow, entries: undefined })})`);
  check(allRaces.some(r => r.name === 'Draft Cup' && r.release_at_utc === null) && !allRaces.some(r => r.name === 'Empty Draft'), 'a draft with my bird is listed; one without is not');
  const firstNotOpen = allRaces.findIndex(r => r.status !== 'open');
  check(firstNotOpen === -1 || allRaces.slice(firstNotOpen).every(r => r.status !== 'open'), 'open races first');
  const withBirds = allRaces.filter(r => r.entries.length && r.race_date === sundayRow?.race_date);
  const dayRow = (all?.same_day || []).find(d => d.race_date === sundayRow?.race_date);
  check(dayRow && JSON.stringify(dayRow.clubs) === JSON.stringify(['Mayma Club', 'Other Club']) && dayRow.race_count === withBirds.length && (all.same_day || []).every(d => d.clubs.length >= 2),
    `same-day races in two clubs (${JSON.stringify(all?.same_day)})`);
  check(JSON.stringify((all?.clubs || []).map(c => [c.club_id, c.is_on])) === JSON.stringify([[1, true], [2, true]]), `my clubs (${JSON.stringify(all?.clubs)})`);
  check((await admin.rpc('member_races_all')).error?.code === '42501', 'member_races_all is for members');

  // member_results_all: my result in each club for the same bird and day, side by side.
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000907', p_scratch_code: '907907' });
  const fast = (await admin.q('members', 'insert', { values: { member_no: 'F-1', full_name: 'Fast Flyer', loft_name: 'Fast Loft', latitude: 14, longitude: 121 }, returning: 'id', single: 'single' })).data;
  const fastEntry = (await admin.q('race_entries', 'insert', { values: { race_id: sunday?.id, member_id: fast?.id, pigeon_ring: 'PH-FAST-1', barcode: '00000907', distance_m: 900000 }, returning: 'id', single: 'single' })).data;
  check((await admin.rpc('admin_record_clock', { p_entry_id: fastEntry?.id })).data, 'a faster bird of another member in Sunday Race');
  const myRes = (await member.rpc('member_results_all')).data;
  // One section per club: a bird in two clubs appears in each club's section, never side by side.
  const mayma = (myRes?.clubs || []).find(c => c.club_name === 'Mayma Club'), otherSec = (myRes?.clubs || []).find(c => c.club_name === 'Other Club');
  const sundayRes = mayma?.rows?.find(r => r.bird === 'PH-ANA-9'), derbyRes = otherSec?.rows?.find(r => r.bird === 'PH-ANA-9');
  check(myRes?.race_date === myRes?.dates?.[0] && myRes?.race_date === sundayRow?.race_date && myRes?.dates?.length, `my race days, newest first (${JSON.stringify(myRes?.dates)})`);
  check(JSON.stringify((myRes?.clubs || []).map(c => c.club_name)) === JSON.stringify(['Mayma Club', 'Other Club']) && !('birds' in (myRes || {})), `one section per club (${JSON.stringify(myRes?.clubs?.map(c => c.club_name))})`);
  check(sundayRes?.race_name === 'Sunday Race' && sundayRes.rank === 2 && sundayRes.ranked_count === 2 && derbyRes?.race_name === 'Lipa Derby' && derbyRes.rank === 1 && derbyRes.ranked_count === 1, `rank in each club (${JSON.stringify([sundayRes, derbyRes])})`);
  check(!mayma?.rows?.some(r => /Lipa/.test(r.race_name)) && !otherSec?.rows?.some(r => /Sunday/.test(r.race_name)), 'a club section shows only its own races');
  check(!/FAST|Fast Loft|Fast Flyer/.test(JSON.stringify(myRes)), 'other members are never shown');
  // Every results page stays per club: public results and season standings never mix clubs.
  const pub1 = (await visitor.rpc('public_race_results', { p_club_id: 1, p_race_date: sundayRow?.race_date })).data || [];
  const pub2 = (await visitor.rpc('public_race_results', { p_club_id: 2, p_race_date: sundayRow?.race_date })).data || [];
  check(pub1.some(r => r.race_name === 'Sunday Race') && !pub1.some(r => /Lipa/.test(r.race_name)) && pub2.some(r => r.race_name === 'Lipa Derby') && !pub2.some(r => /Sunday/.test(r.race_name)),
    `public results: one club at a time (${JSON.stringify([pub1.map(r => r.race_name), pub2.map(r => r.race_name)])})`);
  const season2 = (await member.rpc('season_standings', { p_year: null, p_club_id: 2 })).data;
  check(season2?.club_id === 2 && !(season2.lofts || []).some(l => /Sky Loft/.test(l.loft_name || '')), `season standings: the chosen club only (${JSON.stringify(season2 && { club_id: season2.club_id, lofts: season2.lofts })})`);
  const pub = (await visitor.rpc('public_race_results', { p_club_id: 1, p_race_date: sundayRow?.race_date })).data || [];
  check(pub.length && pub.every(r => !('_entry_id' in r) && !('_race_id' in r)) && pub.some(r => r.pigeon_ring === 'PH-FAST-1'), 'public results unchanged');

  // For tests/smoke.cjs (member/settings as Ana): a pending "This is me" in a third club,
  // and a fourth club with two records named Ana Cruz (one free, one with an account).
  const clubWith = async (club, username, records) => {
    await sup.rpc('superadmin_create_club', { p_club_name: club, p_username: username, p_password: 'clubpass12' });
    const a = client(); await a.login(username, 'clubpass12');
    const made = [];
    for (const [no, name, loft, login] of records) {
      const m = (await a.q('members', 'insert', { values: { member_no: no, full_name: name, loft_name: loft, latitude: 14, longitude: 121 }, returning: 'id', single: 'single' })).data;
      if (login) await a.rpc('admin_create_member_account', { p_member_id: m?.id, p_username: login, p_password: 'askpass12' });
      made.push(m);
    }
    return made;
  };
  const [t1] = await clubWith('Third Club', 'thirdadmin', [['T-1', 'Ana Cruz', 'Sky Loft']]);
  await clubWith('Fourth Club', 'fourthadmin', [['A-1', 'Ana Cruz', 'Sky Loft'], ['A-2', 'ana cruz', 'Hill Loft', 'anafour']]);
  const thirdId = (await member.rpc('public_result_clubs')).data?.find(c => c.club_name === 'Third Club')?.club_id;
  check(!(await member.rpc('member_join_club', { p_club_id: thirdId, p_loft_name: 'Sky Loft', p_claim_member_id: t1?.id })).error, 'Ana says T-1 in Third Club is her');

  // Review fixes. (1) The login move is only for the same person: another name is refused.
  const takeover = await admin.rpc('admin_decide_join_requests', { p_ids: [reyReq?.id], p_approve: true, p_member_nos: [''], p_link_member_ids: [1], p_move_logins: true });
  check(reyReq?.id && /same name/.test(takeover.error?.message || ''), `a login is never moved to someone with another name (${JSON.stringify(takeover)})`);
  // (2)(3) Past race days: no same-day notice, closed races have no "also in", very old races are not listed.
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000908', p_scratch_code: '908908' });
  const daysAgo = n => new Date(Date.now() - n * 86400e3).toISOString();
  const oldPair = [[admin, 'Old Sunday', 1], [other, 'Old Derby', anaInClub2?.id]];
  for (const [club, name, mid] of oldPair) {
    const r = await raceAt(club, name);
    await enter(club, r, mid, 'PH-ANA-3', '00000908');
    await club.q('races', 'update', { values: { status: 'open', release_at_utc: daysAgo(10) }, filters: [['id', 'eq', r?.id]] });
    await club.q('races', 'update', { values: { status: 'closed' }, filters: [['id', 'eq', r?.id]] });
  }
  const ancient = await raceAt(admin, 'Ancient Race');
  await enter(admin, ancient, 1, 'PH-ANA-2', '00000908');
  await admin.q('races', 'update', { values: { status: 'open', release_at_utc: daysAgo(120) }, filters: [['id', 'eq', ancient?.id]] });
  await admin.q('races', 'update', { values: { status: 'closed' }, filters: [['id', 'eq', ancient?.id]] });
  const later2 = (await member.rpc('member_races_all')).data;
  const oldRow = (later2?.races || []).find(r => r.name === 'Old Sunday');
  check(oldRow && !(later2.same_day || []).some(d => d.race_date === oldRow.race_date), `no same-day notice for a past day (${JSON.stringify(later2?.same_day)})`);
  check(oldRow && oldRow.entries.every(e => !e.also_in.length), 'closed races: no "also in"');
  check(!(later2?.races || []).some(r => r.name === 'Ancient Race'), 'races older than 60 days are not listed');
  // (4) A scan does not list old races of a club switched Off.
  const newRace = await raceAt(admin, 'New Sunday');
  await enter(admin, newRace, 1, 'PH-ANA-3', '00000908');
  await admin.q('races', 'update', { values: { status: 'open', release_at_utc: daysAgo(0.05) }, filters: [['id', 'eq', newRace?.id]] });
  await member.rpc('member_set_club_on', { p_club_id: 2, p_on: false });
  const offOld = await scan('908908');
  check(offOld?.status === 'accepted' && !(offOld.not_clocked || []).some(n => n.race === 'Old Derby'), `old races of an Off club are not listed (${JSON.stringify(offOld?.not_clocked)})`);
  await member.rpc('member_set_club_on', { p_club_id: 2, p_on: true });

  // Results filters (category, race type, pooling, remark): the rank starts again at 1 within the filter.
  for (const n of ['00000920', '00000921']) await sup.rpc('superadmin_register_sticker', { p_barcode_number: n, p_scratch_code: n.slice(2) });
  const catRace = await raceAt(admin, 'Cat Race');
  const young = (await admin.q('race_entries', 'insert', { values: { race_id: catRace?.id, member_id: 1, pigeon_ring: 'PH-YB-1', barcode: '00000920', distance_m: 50000, category: 'Young Bird', race_type: 'Special Race', pooling: 1, remarks: ['P1'] }, returning: 'id', single: 'single' })).data;
  const open1 = (await admin.q('race_entries', 'insert', { values: { race_id: catRace?.id, member_id: fast?.id, pigeon_ring: 'PH-OC-1', barcode: '00000921', distance_m: 50000 }, returning: 'id', single: 'single' })).data;
  await admin.q('races', 'update', { values: { status: 'open', release_at_utc: pastAt }, filters: [['id', 'eq', catRace?.id]] });
  await admin.rpc('admin_record_clock', { p_entry_id: open1?.id }); await admin.rpc('admin_record_clock', { p_entry_id: young?.id });
  const day1 = sundayRow?.race_date, pubCat = args => visitor.rpc('public_race_results', { p_club_id: 1, p_race_date: day1, ...args }).then(r => (r.data || []).filter(x => x.race_name === 'Cat Race'));
  const allCat = await pubCat({});
  check(JSON.stringify(allCat.map(r => [r.pigeon_ring, r.rank, r.category, r.race_type, r.pooling])) === JSON.stringify([['PH-OC-1', 1, 'Open Category', 'Regular Race/Set', false], ['PH-YB-1 P1', 2, 'Young Bird', 'Special Race', true]]),
    `results carry category, race type, pooling (${JSON.stringify(allCat)})`);
  for (const [args, what] of [[{ p_category: 'Young Bird' }, 'category'], [{ p_race_type: 'Special Race' }, 'race type'], [{ p_pooling: true }, 'pooling'], [{ p_remark: 'P1' }, 'remark']]) {
    const got = await pubCat(args);
    check(got.length === 1 && got[0].pigeon_ring === 'PH-YB-1 P1' && got[0].rank === 1, `filter by ${what}: re-ranked from 1 (${JSON.stringify(got.map(r => [r.pigeon_ring, r.rank]))})`);
  }
  const choices = (await visitor.rpc('public_result_filters', { p_club_id: 1, p_race_date: day1 })).data;
  check(choices?.categories?.includes('Young Bird') && choices.categories.includes('Open Category') && choices.race_types?.includes('Special Race') && JSON.stringify(choices.pooling) === JSON.stringify([false, true]) && choices.remarks?.includes('P1'),
    `filter choices for the day (${JSON.stringify(choices)})`);
  const myYoung = (await member.rpc('member_results_all', { p_category: 'Young Bird' })).data;
  const ybRow = myYoung?.clubs?.find(c => c.club_name === 'Mayma Club')?.rows?.find(r => r.race_name === 'Cat Race');
  check(ybRow?.rank === 1 && ybRow.ranked_count === 1 && !myYoung.clubs.some(c => c.rows.some(r => r.race_name === 'Sunday Race')), `my results filtered and re-ranked (${JSON.stringify(myYoung?.clubs)})`);

  // Races close by themselves after their end date.
  const ended = (await admin.q('races', 'insert', { values: { name: 'Ended race', race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'draft', open_date: '2025-01-10', end_date: '2025-01-11' }, returning: 'id', single: 'single' })).data;
  await admin.rpc('close_ended_races');
  check((await admin.q('races', 'select', { filters: [['id', 'eq', ended?.id]], single: 'single' })).data?.status === 'closed', 'a race past its end date is closed');
  const phNow = new Date(Date.now() + 8 * 3600e3), phToday = phNow.toISOString().slice(0, 10), past = new Date(phNow.getTime() - 60e3).toISOString().slice(11, 16);
  const timed = (await admin.q('races', 'insert', { values: { name: 'Timed race', race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'draft', open_date: phToday, end_date: phToday, end_time: past }, returning: 'id,end_time', single: 'single' })).data;
  await admin.rpc('close_ended_races');
  if (past < '23:58' && past > '00:01') check((await admin.q('races', 'select', { filters: [['id', 'eq', timed?.id]], single: 'single' })).data?.status === 'closed', `a race past its end time is closed (${JSON.stringify(timed)})`);

  // Deleting races: refused while it has entries; an empty race is deleted.
  check((await admin.q('races', 'delete', { filters: [['id', 'eq', 1]] })).error, 'a race with entries cannot be deleted');
  check(/6 months after its race day/.test((await admin.rpc('admin_delete_race', { p_race_id: 1 })).error?.message || ''), 'a recent race with pigeons cannot be deleted');
  check((await member.rpc('admin_delete_race', { p_race_id: 1 })).error?.code === '42501', 'members cannot delete races');
  await admin.q('races', 'insert', { values: { name: 'Delete me', race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'draft' } });
  check(!(await admin.q('races', 'delete', { filters: [['name', 'eq', 'Delete me']] })).error && !(await admin.q('races', 'select', { filters: [['name', 'eq', 'Delete me']] })).data?.length, 'an empty race is deleted');
  // An old race with a pigeon and a clocking: deleted with them (billing stays).
  const old = (await admin.q('races', 'insert', { values: { name: 'Old race', race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'draft', open_date: '2025-01-10', end_date: '2025-01-11' }, returning: 'id', single: 'single' })).data;
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000999', p_scratch_code: '777777' });
  const oldEntry = (await admin.q('race_entries', 'insert', { values: { race_id: old?.id, pigeon_id: 1, barcode: '00000999', distance_m: 1000 }, returning: 'id', single: 'single' }));
  const gone = await admin.rpc('admin_delete_race', { p_race_id: old?.id });
  check(gone.data?.entries === 1 && !(await admin.q('races', 'select', { filters: [['id', 'eq', old?.id]] })).data?.length, `an old race is deleted with its entries (${JSON.stringify(gone.data || gone.error || oldEntry.error)})`);

  // A disabled team account is signed out and cannot sign in again until enabled.
  const s2 = client();
  const s2id = (await admin.rpc('admin_create_team_account', { p_username: 'staff2', p_password: 'staffpass2', p_role: 'staff' })).data && (await s2.login('staff2', 'staffpass2')).data?.session?.user?.id;
  check(s2id && !(await s2.q('races', 'select')).error, 'second staff account signs in');
  check((await admin.rpc('admin_set_team_active', { p_user_id: s2id, p_active: false })).data?.status === 'disabled', 'staff account disabled');
  check((await s2.q('races', 'select')).error?.code === '42501', 'disabled account: its open session ends');
  check((await client().login('staff2', 'staffpass2')).error?.code === 'user_disabled', 'disabled account cannot sign in');
  await admin.rpc('admin_set_team_active', { p_user_id: s2id, p_active: true });
  check(!(await s2.login('staff2', 'staffpass2')).error, 'enabled again: signs in');
  // A password set by the club admin signs the account out everywhere; a password
  // the account changes itself keeps this session and ends the others.
  check((await admin.rpc('admin_set_team_password', { p_user_id: s2id, p_password: 'staffpass3' })).data?.status === 'updated', 'admin sets a team password');
  check((await s2.q('races', 'select')).error?.code === '42501', 'password set by the admin: old sessions end');
  const s2b = client();
  await s2.login('staff2', 'staffpass3'); await s2b.login('staff2', 'staffpass3');
  // Changing your own password needs the current one (a stolen session cannot take the account).
  check((await s2.call('auth/password', { password: 'staffpass9' })).error?.code === 'current_password', 'own password: the current one is required');
  check((await s2.call('auth/password', { password: 'staffpass9', current_password: 'wrongpass1' })).error?.code === 'current_password', 'own password: a wrong current one is refused');
  check(!(await client().login('staff2', 'staffpass3')).error, 'own password: unchanged after the refusals');
  check(!(await s2.call('auth/password', { password: 'staffpass4', current_password: 'staffpass3' })).error, 'own password changed');
  check(!(await s2.q('races', 'select')).error, 'own password change: this session stays');
  check((await s2b.q('races', 'select')).error?.code === '42501', 'own password change: other sessions end');
  // An entry moved from a practice race (free) into a real race is charged then.
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000888', p_scratch_code: '888888' });
  const practice = (await admin.q('races', 'insert', { values: { name: 'Practice', race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'draft', is_practice: true, requires_bonding: false }, returning: 'id', single: 'single' })).data;
  const paid = (await admin.q('races', 'insert', { values: { name: 'Paid', race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'draft', requires_bonding: false }, returning: 'id', single: 'single' })).data;
  const before = (await admin.rpc('club_credit_status')).data?.balance;
  const free = await admin.q('race_entries', 'insert', { values: { race_id: practice?.id, member_id: 1, pigeon_ring: 'PH-PRAC-1', barcode: '00000888', distance_m: 1000 }, returning: 'id', single: 'single' });
  check(free.data?.id && (await admin.rpc('club_credit_status')).data?.balance === before, `practice entry is free (${JSON.stringify(free.error)})`);
  const movedEntry = await admin.q('race_entries', 'update', { values: { race_id: paid?.id }, filters: [['id', 'eq', free.data?.id]] });
  const after = (await admin.rpc('club_credit_status')).data?.balance;
  check(!movedEntry.error && after === before - 5, `entry moved from practice to a real race is charged (${before} → ${after}, ${JSON.stringify(movedEntry.error)})`);
  // A bird is charged once: paid race → practice → another paid race costs nothing more.
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000889', p_scratch_code: '889889' });
  const paid2 = (await admin.q('races', 'insert', { values: { name: 'Paid 2', race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'draft', requires_bonding: false }, returning: 'id', single: 'single' })).data;
  const paid3 = (await admin.q('races', 'insert', { values: { name: 'Paid 3', race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'draft', requires_bonding: false }, returning: 'id', single: 'single' })).data;
  const once0 = (await admin.rpc('club_credit_status')).data?.balance;
  const onceEntry = (await admin.q('race_entries', 'insert', { values: { race_id: paid2?.id, member_id: 1, pigeon_ring: 'PH-ONCE-1', barcode: '00000889', distance_m: 1000 }, returning: 'id', single: 'single' })).data;
  const toPractice = await admin.q('race_entries', 'update', { values: { race_id: practice?.id }, filters: [['id', 'eq', onceEntry?.id]] });
  const toPaid = await admin.q('race_entries', 'update', { values: { race_id: paid3?.id }, filters: [['id', 'eq', onceEntry?.id]] });
  const once1 = (await admin.rpc('club_credit_status')).data?.balance;
  check(onceEntry?.id && !toPractice.error && !toPaid.error && once1 === once0 - 5, `paid → practice → paid is charged once (${once0} → ${once1}, ${JSON.stringify([toPractice.error, toPaid.error])})`);
  // A practice race made a real race: its entries are charged then.
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000890', p_scratch_code: '890890' });
  await sup.rpc('superadmin_register_sticker', { p_barcode_number: '00000891', p_scratch_code: '891891' });
  const practice2 = (await admin.q('races', 'insert', { values: { name: 'Practice 2', race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'draft', is_practice: true, requires_bonding: false }, returning: 'id', single: 'single' })).data;
  for (const [ring, code] of [['PH-PR2-1', '00000890'], ['PH-PR2-2', '00000891']]) await admin.q('race_entries', 'insert', { values: { race_id: practice2?.id, member_id: 1, pigeon_ring: ring, barcode: code, distance_m: 1000 } });
  const pr0 = (await admin.rpc('club_credit_status')).data?.balance;
  const madeReal = await admin.q('races', 'update', { values: { is_practice: false }, filters: [['id', 'eq', practice2?.id]] });
  const pr1 = (await admin.rpc('club_credit_status')).data?.balance;
  check(!madeReal.error && pr1 === pr0 - 10, `practice race made real: its 2 birds are charged (${pr0} → ${pr1}, ${JSON.stringify(madeReal.error)})`);
  // Bad request shapes are refused (400), not a server error.
  check((await admin.q('races', 'select', { single: true })).error?.code === '22023', 'bad single value refused');
  check((await admin.q('races', 'select', { order: [[1, true]] })).error?.code === '22023', 'bad order refused');
  // A club that still has members cannot be deleted; an unknown club is not found.
  check((await sup.rpc('superadmin_delete_club', { p_club_id: 1 })).error?.code === '23503', 'club with members cannot be deleted');
  check((await sup.rpc('superadmin_delete_club', { p_club_id: 9999 })).error?.message === 'Club not found.', 'unknown club not found');

  // Member requests: members with the same name or loft name already in the club are
  // named (capitals and extra spaces ignored), otherwise the request is new. These two
  // requests stay waiting for the browser test (tests/smoke.cjs, admin/members).
  const asker = async (no, name, loft, username) => {
    const made = (await other.q('members', 'insert', { values: { member_no: no, full_name: name, loft_name: loft, latitude: 13.9, longitude: 121.1 }, returning: 'id', single: 'single' })).data;
    await other.rpc('admin_create_member_account', { p_member_id: made?.id, p_username: username, p_password: 'askpass12' });
    const c = client(); await c.login(username, 'askpass12');
    return c.rpc('member_join_club', { p_club_id: 1, p_loft_name: loft });
  };
  check(!(await asker('D-1', '  ana   CRUZ ', 'SKY   loft', 'dupe1')).error && !(await asker('D-2', 'Ben Reyes', 'Hill Loft', 'fresh1')).error, 'member requests sent to club 1');
  const club1 = (await admin.rpc('admin_join_requests')).data?.requests || [];
  const dupe = club1.find(r => r.loft_name === 'SKY   loft'), fresh = club1.find(r => r.full_name === 'Ben Reyes');
  check(dupe?.name_matches?.length === 1 && dupe.name_matches[0].full_name === 'Ana Cruz' && dupe.name_matches[0].member_no && dupe.name_matches[0].loft_name === 'Sky Loft',
    `same name found despite capitals and spaces (${JSON.stringify(dupe?.name_matches)})`);
  check(dupe?.loft_matches?.length === 1 && dupe.loft_matches[0].full_name === 'Ana Cruz', `same loft name found despite capitals and spaces (${JSON.stringify(dupe?.loft_matches)})`);
  check(fresh && !fresh.name_matches.length && !fresh.loft_matches.length, `a new name and loft: no matches (${JSON.stringify(fresh)})`);

  // Approve by merging the account into an existing member of the club (no login of
  // its own): same Member ID, no new member. A member with a login cannot be merged into.
  check(dupe?.suggested_member_id === null && dupe?.name_matches?.[0]?.has_login === true, `member with a login is not suggested (${JSON.stringify(dupe)})`);
  const refused = await admin.rpc('admin_decide_join_requests', { p_ids: [dupe?.id], p_approve: true, p_member_nos: [''], p_link_member_ids: [dupe?.name_matches?.[0]?.id] });
  check(/already has their own login/.test(refused.error?.message || ''), `merge into a member with a login refused (${JSON.stringify(refused)})`);
  const carlo = (await admin.q('members', 'insert', { values: { member_no: 'CS-1', full_name: 'Carlo Santos', loft_name: 'Santos Loft', latitude: 14, longitude: 121 }, returning: 'id', single: 'single' })).data;
  const carloAsk = client();
  check(!(await asker('D-3', 'carlo  SANTOS', 'santos loft', 'carlo1')).error && !(await carloAsk.login('carlo1', 'askpass12')).error, 'Carlo asks to join club 1');
  const carloReq = ((await admin.rpc('admin_join_requests')).data?.requests || []).find(r => r.full_name === 'carlo  SANTOS');
  check(carloReq?.suggested_member_id === carlo?.id && carloReq.name_matches[0].has_login === false, `same name and loft without a login is suggested (${JSON.stringify(carloReq)})`);
  const membersBefore = (await admin.q('members', 'select', { count: 'exact', head: true })).count;
  const merged = await admin.rpc('admin_decide_join_requests', { p_ids: [carloReq?.id], p_approve: true, p_member_nos: [''], p_link_member_ids: [carlo?.id] });
  check(merged.data?.done === 1 && (await admin.q('members', 'select', { count: 'exact', head: true })).count === membersBefore, `merged: no new member (${JSON.stringify(merged)})`);
  const carloClubs = (await carloAsk.rpc('member_my_clubs')).data?.clubs || [];
  check(carloClubs.some(c => c.club_id === 1 && c.member_id === carlo?.id && c.member_no === 'CS-1'), `the account now has member CS-1 in club 1 (${JSON.stringify(carloClubs)})`);
  check((await carloAsk.q('members', 'select', { filters: [['id', 'eq', carlo?.id]] })).data?.length === 1, 'the account sees the merged member record');
  check(/already has their own login/.test((await admin.rpc('admin_decide_join_requests', { p_ids: [fresh?.id], p_approve: true, p_member_nos: [''], p_link_member_ids: [carlo?.id] })).error?.message || ''), 'a merged member cannot be merged into again');
  // The same name and loft as a member WITH a login: the admin may make a new member
  // (Ana's request stays waiting for tests/smoke.cjs, so another one is used).
  const clubMember = async (no, name, loft, username) => {
    const made = (await admin.q('members', 'insert', { values: { member_no: no, full_name: name, loft_name: loft, latitude: 14, longitude: 121 }, returning: 'id', single: 'single' })).data;
    await admin.rpc('admin_create_member_account', { p_member_id: made?.id, p_username: username, p_password: 'askpass12' });
    return made;
  };
  await clubMember('GT-1', 'Gil Tan', 'Tan Loft', 'gil1');
  check(!(await asker('D-5', 'gil TAN', 'tan loft', 'gil2')).error, 'Gil asks to join club 1');
  const gilReq = ((await admin.rpc('admin_join_requests')).data?.requests || []).find(r => r.full_name === 'gil TAN');
  const gilBefore = (await admin.q('members', 'select', { count: 'exact', head: true })).count;
  const gilNew = await admin.rpc('admin_decide_join_requests', { p_ids: [gilReq?.id], p_approve: true, p_member_nos: ['903'], p_link_member_ids: [null] });
  check(gilNew.data?.done === 1 && (await admin.q('members', 'select', { count: 'exact', head: true })).count === gilBefore + 1, `same name and loft as a member with a login: a new member when the admin chooses it (${JSON.stringify(gilNew)})`);
  // Merge into a member WITH a login: it moves to the joining account, the old login is turned off.
  const hana = await clubMember('HU-1', 'Hana Uy', 'Uy Loft', 'hana1');
  const hanaOld = client(); await hanaOld.login('hana1', 'askpass12');
  check(!(await hanaOld.q('races', 'select')).error, 'Hana\'s old login works before the merge');
  check(!(await asker('D-6', 'Hana Uy', 'Uy Loft', 'hana2')).error, 'Hana asks to join club 1 with her other account');
  const hanaReq = ((await admin.rpc('admin_join_requests')).data?.requests || []).find(r => r.full_name === 'Hana Uy');
  check(/already has their own login/.test((await admin.rpc('admin_decide_join_requests', { p_ids: [hanaReq?.id], p_approve: true, p_member_nos: [''], p_link_member_ids: [hana?.id] })).error?.message || ''), 'merge into a member with a login needs the move');
  const hanaBefore = (await admin.q('members', 'select', { count: 'exact', head: true })).count;
  const hanaMoved = await admin.rpc('admin_decide_join_requests', { p_ids: [hanaReq?.id], p_approve: true, p_member_nos: [''], p_link_member_ids: [hana?.id], p_move_logins: true });
  check(hanaMoved.data?.done === 1 && (await admin.q('members', 'select', { count: 'exact', head: true })).count === hanaBefore, `merged with the login moved, no new member (${JSON.stringify(hanaMoved)})`);
  check((await hanaOld.q('races', 'select')).error?.code === '42501', 'the old login is signed out');
  check((await client().login('hana1', 'askpass12')).error?.code === 'user_disabled', 'the old login is turned off');
  const hanaNew = client(); await hanaNew.login('hana2', 'askpass12');
  const hanaClubs = (await hanaNew.rpc('member_my_clubs')).data?.clubs || [];
  check(hanaClubs.some(c => c.club_id === 1 && c.member_id === hana?.id && c.member_no === 'HU-1') && hanaClubs.length === 2, `the joining account has member HU-1 and its first club (${JSON.stringify(hanaClubs)})`);
  // A member without a login: approving "as a new member" merges into it instead.
  const dana = (await admin.q('members', 'insert', { values: { member_no: 'DL-1', full_name: 'Dana Lim', loft_name: 'Lim Loft', latitude: 14, longitude: 121 }, returning: 'id', single: 'single' })).data;
  check(!(await asker('D-4', ' DANA lim', 'lim   LOFT', 'dana1')).error, 'Dana asks to join club 1');
  const danaReq = ((await admin.rpc('admin_join_requests')).data?.requests || []).find(r => r.full_name === ' DANA lim');
  const danaBefore = (await admin.q('members', 'select', { count: 'exact', head: true })).count;
  const danaDone = await admin.rpc('admin_decide_join_requests', { p_ids: [danaReq?.id], p_approve: true, p_member_nos: ['902'], p_link_member_ids: [null] });
  check(danaDone.data?.done === 1 && (await admin.q('members', 'select', { count: 'exact', head: true })).count === danaBefore, `same name and loft approved as new: merged, no duplicate (${JSON.stringify(danaDone)})`);
  check(!(await admin.q('members', 'select', { filters: [['member_no', 'eq', '902']] })).data?.length, 'no member made with the typed Member ID');
  const danaUser = client(); await danaUser.login('dana1', 'askpass12');
  check(((await danaUser.rpc('member_my_clubs')).data?.clubs || []).some(c => c.club_id === 1 && c.member_id === dana?.id && c.member_no === 'DL-1'), 'the account is joined to the existing member DL-1');

  // Overall results: laps with a cutoff and points, birds = loft name + ring, the
  // exact entry code (CR/SS counts for SS, OC does not), rank by points then speed.
  const ov = {};
  for (const [k, loft] of [['A', 'Alpha Loft'], ['B', 'Beta Loft'], ['D', 'Delta Loft']]) ov[k] = (await admin.q('members', 'insert', { values: { member_no: `OV-${k}`, full_name: `Overall ${k}`, loft_name: loft, latitude: 14, longitude: 121 }, returning: 'id', single: 'single' })).data?.id;
  for (const n of [701, 702, 703, 704]) await sup.rpc('superadmin_register_sticker', { p_barcode_number: `00000${n}`, p_scratch_code: `${n}${n}` });
  const lapRace = async name => (await admin.q('races', 'insert', { values: { name, race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'draft', is_practice: true, requires_bonding: false }, returning: 'id', single: 'single' })).data?.id;
  const L1 = await lapRace('Overall lap 1'), L2 = await lapRace('Overall lap 2'), L3 = await lapRace('Overall lap 3');
  const ovEntry = async (race, member, ring, sticker, remarks, minutes) => {
    const e = (await admin.q('race_entries', 'insert', { values: { race_id: race, member_id: member, pigeon_ring: ring, barcode: `00000${sticker}`, distance_m: 60000, remarks }, returning: 'id', single: 'single' }));
    if (e.error) failures.push(`overall entry ${ring}: ${e.error.message}`);
    return { id: e.data?.id, ring, minutes };
  };
  const lap1 = [await ovEntry(L1, ov.A, 'OV-1', 701, ['SS'], 60), await ovEntry(L1, ov.B, 'OV-2', 702, ['CR/SS'], 80), await ovEntry(L1, ov.D, 'OV-9', 703, ['OC'], 50), await ovEntry(L1, 1, 'OV-5', 704, ['SS'], 75)];   // member 1 = Ana (has a login)
  const lap2 = [await ovEntry(L2, ov.A, 'OV-1', 701, ['SS'], 66.6666667), await ovEntry(L2, ov.B, 'OV-2', 702, ['SS'], 70.5882353)];
  await ovEntry(L3, ov.D, 'ov-1 ', 703, ['ss'], 1);   // the same ring under another loft
  const ovRelease = Date.UTC(2026, 0, 4, 0, 0, 0);
  for (const [race, list] of [[L1, lap1], [L2, lap2]]) {
    for (const e of list) {
      const c = await admin.q('clock_events', 'insert', { values: { race_entry_id: e.id, pigeon_ring: e.ring.trim().toUpperCase(), received_at_utc: new Date(ovRelease + e.minutes * 60000).toISOString(), verification: 'verified' } });
      if (c.error) failures.push(`overall clock ${e.ring}: ${c.error.message}`);
    }
    const r = await admin.q('races', 'update', { values: { release_at_utc: new Date(ovRelease).toISOString() }, filters: [['id', 'eq', race]] });
    if (r.error) failures.push(`overall release: ${r.error.message}`);
  }
  const ovLaps = [{ race_id: L1, cutoff: 800, points: 1 }, { race_id: L2, cutoff: 800, points: 1.3 }, { race_id: L3, cutoff: 800, points: 1 }];
  // A 4th race for ties: Alpha fastest (1000 m/min), Beta and Delta exactly the same (800 m/min).
  const L4 = await lapRace('Overall lap 4');
  const lap4 = [await ovEntry(L4, ov.A, 'OV-1', 701, ['SS'], 60), await ovEntry(L4, ov.B, 'OV-2', 702, ['SS'], 75), await ovEntry(L4, ov.D, 'OV-7', 703, ['SS'], 75)];
  for (const e of lap4) {
    const c = await admin.q('clock_events', 'insert', { values: { race_entry_id: e.id, pigeon_ring: e.ring, received_at_utc: new Date(ovRelease + e.minutes * 60000).toISOString(), verification: 'verified' } });
    if (c.error) failures.push(`overall clock ${e.ring}: ${c.error.message}`);
  }
  await admin.q('races', 'update', { values: { release_at_utc: new Date(ovRelease).toISOString() }, filters: [['id', 'eq', L4]] });
  check((await member.rpc('admin_overall_categories')).error?.code === '42501', 'overall results: club admins and staff only');
  check(/one code/.test((await admin.rpc('admin_save_overall_category', { p_name: 'Bad', p_entry_code: 'CR/SS', p_laps: ovLaps })).error?.message || ''), 'overall: entry code is one code');
  check(/choose a race/.test((await admin.rpc('admin_save_overall_category', { p_name: 'Bad', p_entry_code: 'SS', p_laps: [{ race_id: otherRace?.id, cutoff: 800, points: 1 }] })).error?.message || ''), "overall: another club's race refused");
  const ss = (await admin.rpc('admin_save_overall_category', { p_name: 'SUPERSET', p_entry_code: ' ss ', p_kind: 'standard', p_laps: ovLaps })).data;
  check(ss?.entry_code === 'SS' && ss.laps.length === 3, `overall category saved (${JSON.stringify(ss)})`);
  check((await admin.rpc('admin_save_overall_category', { p_name: 'SUPERSET', p_entry_code: 'SS', p_laps: ovLaps })).error?.code === '23505', 'overall: category names are unique');
  // Duplicate: "copy 1", then "copy 2"; a copy of a copy counts on from the same base; the
  // laps, type and linked remark are copied; members and other clubs cannot.
  const dup1 = (await admin.rpc('admin_duplicate_overall_category', { p_id: ss?.id })).data;
  const dup2 = (await admin.rpc('admin_duplicate_overall_category', { p_id: ss?.id })).data;
  const dup3 = (await admin.rpc('admin_duplicate_overall_category', { p_id: dup1?.id })).data;
  check(dup1?.name === 'SUPERSET copy 1' && dup2?.name === 'SUPERSET copy 2' && dup3?.name === 'SUPERSET copy 3', `overall: duplicate names copy 1, 2, 3 (${[dup1?.name, dup2?.name, dup3?.name]})`);
  check(dup1?.entry_code === ss?.entry_code && dup1?.kind === ss?.kind && JSON.stringify(dup1?.laps) === JSON.stringify(ss?.laps), `overall: duplicate keeps the laps, type and remark (${JSON.stringify(dup1)})`);
  check((await member.rpc('admin_duplicate_overall_category', { p_id: ss?.id })).error?.code === '42501', 'overall: members cannot duplicate');
  check((await other.rpc('admin_duplicate_overall_category', { p_id: ss?.id })).error?.code === '22023', "overall: another club's category cannot be duplicated");
  for (const d of [dup1, dup2, dup3]) await admin.rpc('admin_delete_overall_category', { p_id: d?.id });
  // No points (blank, or 0): saved, and the birds are ranked by total speed alone.
  const speedSet = await admin.rpc('admin_save_overall_category', { p_name: 'SPEEDSET', p_entry_code: 'SS', p_kind: 'standard', p_laps: ovLaps.map((l, i) => ({ ...l, points: i === 1 ? 0 : null })) });
  check(!speedSet.error && speedSet.data?.laps?.every(l => l.points === null), `overall: a category saves without points (${JSON.stringify(speedSet)})`);
  check(/points per valid clock/.test((await admin.rpc('admin_save_overall_category', { p_name: 'BADPTS', p_kind: 'standard', p_laps: [{ race_id: null, cutoff: 700, points: -1 }] })).error?.message || ''), 'overall: negative points refused');
  const bySpeed = (await staff.rpc('admin_overall_results', { p_id: speedSet.data?.id })).data;
  const order = (bySpeed?.rows || []).map(r => `${r.ring}/${r.rank ?? '-'}`).join(' ');
  check(order === 'OV-1/1 OV-2/2 OV-5/3 OV-1/-' && bySpeed.rows.every(r => r.total_points === 0) && bySpeed.laps.every(l => l.points === null) && bySpeed.rows[0].laps[0].points === null, `overall without points: ranked by total speed (${order})`);
  await admin.rpc('admin_delete_overall_category', { p_id: speedSet.data?.id });
  const res = (await staff.rpc('admin_overall_results', { p_id: ss?.id })).data;
  const byRing = (rows, ring, loft) => rows?.find(r => r.ring === ring && r.loft_name === loft);
  const a = byRing(res?.rows, 'OV-1', 'Alpha Loft'), b = byRing(res?.rows, 'OV-2', 'Beta Loft'), d = byRing(res?.rows, 'OV-1', 'Delta Loft');
  check(res?.rows?.length === 4 && !res.rows.some(r => r.ring === 'OV-9'), `overall: only entries with the code SS (CR/SS yes, OC no) (${res?.rows?.map(r => r.ring + '/' + r.loft_name)})`);
  check(a?.rank === 1 && a.total_points === 2.3 && Math.abs(a.total_speed - 1900) < 0.01 && a.laps[0].speed === 1000 && a.laps[1].points === 1.3, `overall: valid laps add points and speed (${JSON.stringify(a)})`);
  check(b?.rank === 2 && b.total_points === 1.3 && b.laps[0].speed === null && b.laps[0].note === 'below cutoff' && Math.abs(b.total_speed - 850) < 0.01, `overall: below the cutoff stays blank (${JSON.stringify(b)})`);
  check(d && d.rank === null && d.total_points === 0 && d.laps[2].note === 'not raced yet' && d.laps[0].note === 'not entered', `overall: no points, no rank (${JSON.stringify(d)})`);
  check(a?.laps[2].note === null && res?.laps[2].found === 1 && res?.laps[2].released === false && res.laps[0].found === 3 && res.laps[0].valid === 2 && res.laps[0].below === 1, `overall: lap summary, an unreleased lap does not count (${JSON.stringify(res?.laps)})`);
  check(res?.flags?.length === 1 && /OV-1 \(Alpha Loft\) and OV-1 \(Delta Loft\)/.test(res.flags[0]), `overall: one ring under two lofts is flagged (${JSON.stringify(res?.flags)})`);
  // Members: their clubs' categories, and only their own birds with the rank among all.
  check((await admin.rpc('member_overall_categories')).error?.code === '42501', 'member overall results: member accounts only');
  const myCats = (await member.rpc('member_overall_categories')).data || [];
  check(myCats.some(c => c.id === ss?.id && c.name === 'SUPERSET' && c.entry_code === 'SS' && c.laps === 3 && c.club_name), `member sees the club's overall categories (${JSON.stringify(myCats)})`);
  const myOv = (await member.rpc('member_overall_results', { p_id: ss?.id })).data;
  const anaRow = myOv?.rows?.[0];
  check(myOv?.rows?.length === 1 && anaRow.ring === 'OV-5' && anaRow.rank === 3 && anaRow.total_points === 1 && Math.abs(anaRow.total_speed - 800) < 0.01 && anaRow.laps[1].note === 'not entered', `member overall: only their own bird, ranked among all (${JSON.stringify(myOv?.rows)})`);
  check(myOv?.counts?.ranked === 3 && myOv.counts.birds === 4 && !('flags' in mine) && !('member_id' in (anaRow || {})) && !('codes' in (myOv.laps?.[0] || {})) && myOv.category?.club_name, `member overall: counts for "#3 of 3", no admin checks or other members (${JSON.stringify(myOv)})`);
  // Ana is in the other club too: its categories show while that club is On, not when Off.
  const theirCat = (await other.rpc('admin_save_overall_category', { p_name: 'OTHER SET', p_entry_code: 'SS', p_laps: [{ race_id: otherRace?.id, cutoff: 800, points: 1 }] })).data;
  const theirs = (await member.rpc('member_overall_results', { p_id: theirCat?.id })).data;
  check(theirCat?.id && (await member.rpc('member_overall_categories')).data?.some(c => c.id === theirCat.id) && theirs?.rows?.length === 0, `member overall: a club the member is in (On) shows, none of their birds (${JSON.stringify(theirs)})`);
  await member.rpc('member_set_club_on', { p_club_id: 2, p_on: false });
  check((await member.rpc('member_overall_results', { p_id: theirCat?.id })).error?.code === '22023' && !(await member.rpc('member_overall_categories')).data?.some(c => c.id === theirCat?.id), 'member overall: a club switched Off is refused');
  await member.rpc('member_set_club_on', { p_club_id: 2, p_on: true });
  check((await member.rpc('member_overall_results', { p_id: 99999999 })).error?.code === '22023', 'member overall: an unknown category is refused');
  await other.rpc('admin_delete_overall_category', { p_id: theirCat?.id });
  check((await visitor.rpc('member_overall_categories')).error, 'member overall: signed-in members only');
  const ko = (await admin.rpc('admin_overall_results', { p_entry_code: 'SS', p_kind: 'knockout', p_laps: ovLaps })).data;
  const koB = byRing(ko?.rows, 'OV-2', 'Beta Loft'), koA = byRing(ko?.rows, 'OV-1', 'Alpha Loft');
  check(koA?.status === 'live' && koA.rank === 1 && koB?.status === 'ko' && koB.ko_lap === 1 && koB.rank === null && koB.laps[1].note === 'K.O.' && koB.total_points === 0 && ko.rows[ko.rows.length - 1].status === 'ko', `overall knockout: below cutoff = K.O. from that lap, at the bottom (${JSON.stringify(ko?.rows)})`);
  const none = (await admin.rpc('admin_overall_results', { p_entry_code: 'ZZ', p_kind: 'standard', p_laps: ovLaps })).data;
  check(none?.rows?.length === 0 && none.laps[0].entries > 0 && none.laps[0].codes?.SS >= 1 && !('ZZ' in (none.laps[0].codes || {})), `overall: no bird with the code, the laps tell which codes they have (${JSON.stringify(none?.laps?.map(l => [l.entries, l.codes]))})`);
  // Points that increase each lap (1.1, 1.2, 1.3): exact totals (1.1 + 1.2 + 1.3 = 3.6, not 3.5999…).
  const inc = (await admin.rpc('admin_overall_results', { p_entry_code: 'SS', p_kind: 'standard', p_laps: [{ race_id: L1, cutoff: 800, points: 1.1 }, { race_id: L2, cutoff: 800, points: 1.2 }, { race_id: L4, cutoff: 800, points: 1.3 }] })).data;
  const incA = byRing(inc?.rows, 'OV-1', 'Alpha Loft'), incB = byRing(inc?.rows, 'OV-2', 'Beta Loft');
  check(incA?.total_points === 3.6 && incA.rank === 1 && incA.laps.map(c => c.points).join() === '1.1,1.2,1.3' && incB?.total_points === 2.5, `overall: increasing lap points add exactly (${JSON.stringify([incA, incB])})`);
  // Ties: the same points, the faster bird first; the same points and speed share the rank (1, 2, 2).
  const tie = (await admin.rpc('admin_overall_results', { p_entry_code: 'SS', p_kind: 'standard', p_laps: [{ race_id: L4, cutoff: 800, points: 1.1 }] })).data;
  check(JSON.stringify(tie?.rows?.map(r => [r.rank, r.ring, r.total_points, r.total_speed])) === JSON.stringify([[1, 'OV-1', 1.1, 1000], [2, 'OV-2', 1.1, 800], [2, 'OV-7', 1.1, 800]]), `overall: a tie in points goes to the faster bird; the same points and speed share the rank (${JSON.stringify(tie?.rows?.map(r => [r.rank, r.ring, r.total_points, r.total_speed]))})`);
  const tie2 = (await admin.rpc('admin_overall_results', { p_entry_code: 'SS', p_kind: 'standard', p_laps: [{ race_id: L1, cutoff: 0, points: 1.1 }, { race_id: L4, cutoff: 800, points: 1.2 }] })).data;
  // Beta 1.1 + 1.2 = 2.3 (750 + 800 m/min); Alpha 2.3 too but faster (1000 + 1000): Alpha first.
  check(byRing(tie2?.rows, 'OV-1', 'Alpha Loft')?.rank === 1 && byRing(tie2?.rows, 'OV-2', 'Beta Loft')?.rank === 2 && byRing(tie2?.rows, 'OV-2', 'Beta Loft')?.total_points === 2.3, `overall: equal totals from increasing points still tie, then speed decides (${JSON.stringify(tie2?.rows?.map(r => [r.rank, r.ring, r.total_points, r.total_speed]))})`);
  // Entry remarks ↔ overall: a category counts the birds of the remark linked to it.
  const remarkRow = async label => ((await admin.q('entry_remark_options', 'select', { filters: [['label', 'eq', label]] })).data || [])[0];
  const ssRemark = await remarkRow('SS');
  check(ss?.remark_label === 'SS' && ssRemark?.id === ss.remark_id, `a typed code links the remark of that name, made if missing (${JSON.stringify([ss, ssRemark])})`);
  const nolink = (await admin.rpc('admin_save_overall_category', { p_name: 'NOLINK', p_kind: 'standard', p_laps: [{ race_id: L4, cutoff: 700, points: 1 }] })).data;
  const nolinkRes = (await admin.rpc('admin_overall_results', { p_id: nolink?.id })).data;
  check(nolink?.id && nolink.remark_id === null && nolink.entry_code === '' && nolinkRes?.rows?.length === 0 && /No entry remark is linked/.test(nolinkRes?.flags?.[0] || ''), `a category without a remark counts no bird (${JSON.stringify([nolink, nolinkRes?.flags])})`);
  check((await member.rpc('admin_link_remark_overall', { p_remark_id: ssRemark?.id, p_category_id: nolink?.id })).error, 'members cannot link remarks');
  // One remark feeds several categories: SS linked to NOLINK too, SUPERSET keeps it.
  const shareSS = await admin.rpc('admin_link_remark_overall', { p_remark_id: ssRemark?.id, p_category_id: nolink?.id });
  const shared = (await admin.rpc('admin_overall_categories')).data || [];
  check(!shareSS.error && shareSS.data?.category_ids?.length === 2 && shared.find(c => c.id === ss?.id)?.remark_id === ssRemark?.id && shared.find(c => c.id === nolink?.id)?.entry_code === 'SS'
    && (await admin.rpc('admin_overall_results', { p_id: nolink?.id })).data?.rows?.length > 0, `one remark links to several categories (${JSON.stringify(shareSS)})`);
  await admin.rpc('admin_save_overall_category', { p_id: nolink?.id, p_name: 'NOLINK', p_kind: 'standard', p_laps: [{ race_id: L2, cutoff: 700, points: 1 }] });
  const lapsShared = ((await admin.rpc('admin_race_overall_laps', { p_race_id: L2 })).data || []).filter(l => l.remark === 'SS').map(l => l.name).sort().join();
  await admin.rpc('admin_save_overall_category', { p_id: nolink?.id, p_name: 'NOLINK', p_kind: 'standard', p_laps: [{ race_id: L4, cutoff: 700, points: 1 }] });
  check(lapsShared === 'NOLINK,SUPERSET', `race entries: a lap line per category of the remark (${lapsShared})`);
  const delShared = await admin.q('entry_remark_options', 'delete', { filters: [['id', 'eq', ssRemark?.id]] });
  check(/overall categories NOLINK, SUPERSET/.test(delShared.error?.message || ''), `a remark linked twice cannot be deleted (${JSON.stringify(delShared.error)})`);
  const unlinkOne = await admin.rpc('admin_link_remark_overall', { p_remark_id: ssRemark?.id, p_category_id: nolink?.id, p_unlink: true });
  const afterUnlink = (await admin.rpc('admin_overall_categories')).data || [];
  check(!unlinkOne.error && afterUnlink.find(c => c.id === nolink?.id)?.remark_id === null && afterUnlink.find(c => c.id === ss?.id)?.remark_id === ssRemark?.id, `unlinking one category keeps the others (${JSON.stringify(unlinkOne)})`);
  const nl = (await admin.q('entry_remark_options', 'insert', { values: { label: 'NL', sort_order: 99 }, returning: 'id', single: 'single' })).data;
  check(!(await admin.rpc('admin_link_remark_overall', { p_remark_id: nl?.id, p_category_id: nolink?.id })).error, 'remark NL linked to NOLINK');
  const afterLink = (await admin.rpc('admin_overall_categories')).data || [];
  check(afterLink.find(c => c.id === nolink?.id)?.remark_label === 'NL' && afterLink.find(c => c.id === nolink?.id)?.entry_code === 'NL', 'the category now counts NL birds');
  const replaceSS = await admin.rpc('admin_link_remark_overall', { p_remark_id: nl?.id, p_category_id: ss?.id });
  check(replaceSS.error?.code === 'P0010' && /SUPERSET is linked to the remark SS/.test(replaceSS.error.message), `replacing a category's remark asks first (${JSON.stringify(replaceSS)})`);
  const delSS = await admin.q('entry_remark_options', 'delete', { filters: [['id', 'eq', ssRemark?.id]] });
  check(/linked to the overall category SUPERSET/.test(delSS.error?.message || '') && await remarkRow('SS'), `a linked remark cannot be deleted (${JSON.stringify(delSS)})`);
  // Renamed: the category and the entries follow (also inside CR/SS), no bird drops out.
  check(!(await admin.q('entry_remark_options', 'update', { values: { label: 'SUPER' }, filters: [['id', 'eq', ssRemark?.id]] })).error, 'remark SS renamed SUPER');
  const renamed = (await staff.rpc('admin_overall_results', { p_id: ss?.id })).data;
  const ov2 = ((await admin.q('race_entries', 'select', { filters: [['id', 'eq', lap1[1].id]] })).data || [])[0];
  check(renamed?.entry_code === 'SUPER' && renamed.rows?.length === 4 && JSON.stringify(ov2?.remarks) === '["CR/SUPER"]', `renamed: same birds, entries follow (${JSON.stringify([renamed?.entry_code, renamed?.rows?.length, ov2?.remarks])})`);
  await admin.q('entry_remark_options', 'update', { values: { label: 'SS' }, filters: [['id', 'eq', ssRemark?.id]] });
  check((await staff.rpc('admin_overall_results', { p_id: ss?.id })).data?.rows?.length === 4, 'renamed back to SS: same birds');
  // Race entries: this race as Lap 2 of SUPERSET, with its birds.
  const lapInfo = ((await admin.rpc('admin_race_overall_laps', { p_race_id: L2 })).data || []).find(l => l.name === 'SUPERSET');
  check(lapInfo?.lap === 2 && lapInfo.laps === 3 && lapInfo.remark === 'SS' && lapInfo.min_speed === 800 && lapInfo.entered === 2 && lapInfo.entered_before === 3
    && lapInfo.earlier_birds.length === 3 && lapInfo.earlier_birds.some(b => b.member_id === 1 && b.pigeon_ring === 'OV-5') && lapInfo.missing.length === 0 && lapInfo.not_entered === 1,
    `race entries: lap info (${JSON.stringify(lapInfo)})`);
  const extra = await ovEntry(L2, 1, 'OV-5', 704, ['OC'], 1);
  const lapInfo2 = ((await admin.rpc('admin_race_overall_laps', { p_race_id: L2 })).data || []).find(l => l.name === 'SUPERSET');
  check(lapInfo2?.missing?.length === 1 && lapInfo2.missing[0].pigeon_ring === 'OV-5' && lapInfo2.not_entered === 0, `race entries: entered without SS is flagged (${JSON.stringify(lapInfo2?.missing)})`);
  await admin.q('race_entries', 'delete', { filters: [['id', 'eq', extra.id]] });
  check(!(await admin.rpc('admin_link_remark_overall', { p_remark_id: nl?.id, p_category_id: null })).error
    && ((await admin.rpc('admin_overall_categories')).data || []).find(c => c.id === nolink?.id)?.remark_id === null, 'unlinked');
  check(!(await admin.q('entry_remark_options', 'delete', { filters: [['id', 'eq', nl?.id]] })).error, 'an unlinked remark can be deleted');
  // Auto laps: a category with laps on Auto takes the races where birds are entered with its
  // remark, in race date order; more races than laps are flagged; Race entries tells each state.
  const autoRace = async (name, day, practice = false) => (await admin.q('races', 'insert', { values: { name, race_point_id: 1, release_location: 'Batangas', release_latitude: 13.9, release_longitude: 121.05, status: 'draft', is_practice: practice, requires_bonding: false, release_at_utc: new Date(Date.UTC(2026, 1, day, 0, 0, 0)).toISOString() }, returning: 'id', single: 'single' })).data?.id;
  const A1 = await autoRace('Auto race Feb 10', 10), A2 = await autoRace('Auto race Feb 5', 5), A3 = await autoRace('Auto race Feb 20', 20), AP = await autoRace('Auto practice', 7, true);
  const autoCat = (await admin.rpc('admin_save_overall_category', { p_name: 'AUTOSET', p_entry_code: 'AU', p_kind: 'standard', p_laps: [{ race_id: null, cutoff: 700, points: 1 }, { race_id: null, cutoff: 700, points: 1 }] })).data;
  const autoRes = async () => (await admin.rpc('admin_overall_results', { p_id: autoCat?.id })).data;
  const lapsFor = async race => ((await admin.rpc('admin_race_overall_laps', { p_race_id: race })).data || []).find(l => l.name === 'AUTOSET');
  let ar = await autoRes();
  check(autoCat?.laps?.length === 2 && autoCat.laps.every(l => l.race_id === null) && ar?.laps?.every(l => l.pending && l.race_name === 'Next race'), `auto laps: saved without races, not raced yet (${JSON.stringify([autoCat?.laps, ar?.laps])})`);
  const nextA1 = await lapsFor(A1);
  check(nextA1?.state === 'next' && nextA1.lap === 1 && nextA1.laps === 2 && nextA1.remark === 'AU' && !(await lapsFor(AP)), `auto laps: a race with no AU yet becomes Lap 1; a practice race never (${JSON.stringify(nextA1)})`);
  await ovEntry(A1, ov.A, 'AU-1', 701, ['AU'], 60);
  ar = await autoRes();
  check(ar?.laps?.[0]?.race_id === A1 && ar.laps[0].auto && ar.laps[1].pending && (await lapsFor(A1))?.state === 'lap' && (await lapsFor(A2))?.lap === 1 && (await lapsFor(A3))?.lap === 2,
    `auto laps: AU ticked in a race makes it Lap 1; an earlier race would come before it (${JSON.stringify(ar?.laps?.map(l => [l.race_id, l.pending]))})`);
  await ovEntry(A3, ov.A, 'AU-1', 701, ['CR/AU'], 60);
  ar = await autoRes();
  check(ar?.laps?.map(l => l.race_id).join() === `${A1},${A3}` && ar.rows?.length === 1 && (await lapsFor(A2))?.state === 'next' && (await lapsFor(A2))?.lap === 1, `auto laps: the next race is Lap 2; an earlier race would still come first, by date (${JSON.stringify(ar?.laps?.map(l => l.race_id))})`);
  await ovEntry(A2, ov.A, 'AU-1', 701, ['AU'], 60);
  ar = await autoRes();
  const autoOut = ((await admin.rpc('admin_overall_categories')).data || []).find(c => c.id === autoCat?.id);
  check(ar?.laps?.map(l => l.race_id).join() === `${A2},${A1}` && ar.flags.some(f => /AU is ticked in more races than AUTOSET has laps: Auto race Feb 20 does not count/.test(f)) && (await lapsFor(A3))?.state === 'full'
    && autoOut?.auto_races?.[0]?.race_name === 'Auto race Feb 5' && autoOut.auto_races?.[1]?.race_id === A1,
    `auto laps: in race date order (Feb 5, Feb 10), the race after the last lap is flagged (${JSON.stringify([ar?.laps?.map(l => l.race_id), ar?.flags, autoOut?.auto_races])})`);
  // A lap with a race chosen by hand stays; Auto laps take the other races.
  await admin.rpc('admin_save_overall_category', { p_id: autoCat?.id, p_name: 'AUTOSET', p_kind: 'standard', p_laps: [{ race_id: A3, cutoff: 700, points: 1 }, { race_id: null, cutoff: 700, points: 1 }] });
  ar = await autoRes();
  check(ar?.laps?.map(l => [l.race_id, l.auto]).join('|') === `${A3},false|${A2},true` && ar.flags.some(f => /Auto race Feb 10 does not count/.test(f)), `auto laps: a race picked by hand stays (${JSON.stringify(ar?.laps?.map(l => [l.race_id, l.auto]))})`);
  check((await admin.rpc('admin_save_overall_category', { p_name: 'BADAUTO', p_kind: 'standard', p_laps: [{ race_id: 99999999, cutoff: 700, points: 1 }] })).error, 'auto laps: an unknown race is still refused');
  await admin.rpc('admin_delete_overall_category', { p_id: autoCat?.id });
  for (const r of [A1, A2, A3, AP]) await admin.q('races', 'delete', { filters: [['id', 'eq', r]] });
  await admin.rpc('admin_delete_overall_category', { p_id: nolink?.id });
  check(!(await admin.rpc('admin_delete_overall_category', { p_id: ss?.id })).error && !(await admin.rpc('admin_overall_categories')).data?.length, 'overall category deleted');
  await admin.rpc('admin_save_overall_category', { p_name: 'SUPERSET', p_entry_code: 'SS', p_laps: ovLaps });   // for the browser test

  // Login lockout: 5 wrong passwords lock the username for 15 minutes.
  const guesser = client();
  for (let i = 0; i < 5; i++) await guesser.login('lockme', 'wrong-password');
  const lockedOut = await guesser.login('lockme', 'wrong-password');
  check(lockedOut.error?.code === 'too_many_attempts' && /Try again in 15 minutes/.test(lockedOut.error.message), `login locked after 5 wrong passwords (${JSON.stringify(lockedOut.error)})`);
  check(!(await client().login('admin', 'adminpass1')).error, 'other usernames still sign in');
  // Server checks and backup (Super Admin).
  const checks = (await sup.rpc('superadmin_server_checks')).data || [];
  check(checks.length >= 5 && checks.find(c => c.key === 'secret') && checks.find(c => c.key === 'https')?.ok === false, `server checks (${checks.map(c => c.key + ':' + c.ok).join(' ')})`);
  check((await admin.rpc('superadmin_server_checks')).error?.code === '42501', 'server checks: Super Admin only');
  const backup = (await sup.rpc('superadmin_run_backup')).data;
  check(/^avilonx-db-\d{8}-\d{6}\.sql\.gz$/.test(backup?.database || ''), `backup made (${JSON.stringify(backup)})`);
  // One-time sign-in link: the app opens a website page already signed in.
  const link = (await member.rpc('app_login_link', { p_target: 'pages/member/clocking/index.html' })).data?.url || '';
  check((await member.rpc('app_login_link', { p_target: 'https://evil.example/' })).error, 'sign-in link: only AvilonX pages');
  const token = new URL(link.replace(/^http:\/\/[^/]+/, BASE)).searchParams.get('t');
  const first = await fetch(`${BASE}/api/index.php?r=auth/link&t=${token}`, { redirect: 'manual' });
  const cookie = (first.headers.get('set-cookie') || '').split(';')[0];
  check(/pages\/member\/clocking\/index\.html$/.test(first.headers.get('location') || '') && cookie, 'sign-in link opens the page signed in');
  const who = await (await fetch(`${BASE}/api/index.php?r=auth/session`, { method: 'POST', headers: { 'Content-Type': 'application/json', Cookie: cookie }, body: '{}' })).json();
  check(who.data?.session?.user?.id, 'sign-in link: the browser is signed in');
  const again = await fetch(`${BASE}/api/index.php?r=auth/link&t=${token}`, { redirect: 'manual' });
  check(/pages\/login\//.test(again.headers.get('location') || ''), 'sign-in link works once');

  // Handwriting samples (Scan race sheet): saved by the club, downloaded by the Super Admin.
  const pic = Buffer.alloc(784, 0); pic[400] = 255; const pixels = pic.toString('base64');
  const hw = await admin.rpc('save_handwriting_samples', { p_samples: [{ field: 'member', digit: '7', read: '1', confidence: 0.55, pixels }, { field: 'ring', digit: '3', read: '3', confidence: 0.99, pixels }, { field: 'ring', digit: 'x', pixels }, { field: 'ring', digit: '4', pixels: 'AAAA' }] });
  check(hw.data?.saved === 2, `handwriting samples: good ones saved, bad ones skipped (${JSON.stringify(hw)})`);
  check((await member.rpc('save_handwriting_samples', { p_samples: [{ field: 'member', digit: '1', pixels }] })).error?.code === '42501', 'handwriting samples: members cannot save');
  check((await admin.rpc('handwriting_samples_export', {})).error?.code === '42501', 'handwriting samples: download is Super Admin only');
  const hwOut = (await sup.rpc('handwriting_samples_export', { p_after_id: 0 })).data;
  check(hwOut?.total === 2 && hwOut.misread === 1 && hwOut.samples?.[0]?.digit === '7' && Buffer.from(hwOut.samples[0].pixels, 'base64')[400] === 255, `handwriting samples: downloaded (${JSON.stringify({ total: hwOut?.total, misread: hwOut?.misread })})`);

  console.log(failures.length ? `FAILURES:\n${failures.map(f => ' - ' + f).join('\n')}` : 'All API checks passed.');
  process.exit(failures.length ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
