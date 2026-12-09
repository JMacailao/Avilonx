// Offline clocking (the same as the Android app's offline_queue.dart): a sticker
// code or tag sent with no signal is kept on this device with its scan time (by the
// server's clock, from the last answer) and sent by itself once the server answers.
// The server uses that scan time within its limits (api/lib/offline_clock.php) and
// marks the clocking "Offline". A kept scan is not a clocking until the server
// accepts it: the page says so.
import { supabase, serverNow, lastServerContact } from './supabase.js';

const KEY = 'avilonx.offlineQueue', DONE_KEY = 'avilonx.offlineSent';
const read = key => { try { const list = JSON.parse(localStorage.getItem(key) || '[]'); return Array.isArray(list) ? list : []; } catch { return []; } };
const write = (key, list) => { try { localStorage.setItem(key, JSON.stringify(list)); } catch { /* storage unavailable */ } };

/** No answer from the server (no signal, or the server is down). */
export const isOffline = error => error?.code === 'NETWORK';

/** Scans waiting to be sent (oldest first); for one account when user is given. */
export const pendingScans = user => read(KEY).filter(x => !user || x.user === user);
/** The last scans sent from the list, newest first. */
export const sentScans = user => read(DONE_KEY).filter(x => !user || x.user === user);

/** Keep a scan to send later. kind: 'sticker' or 'nfc'. */
export function keepScan({ kind, value, raceId = null, user }) {
  const item = { id: String(Date.now()) + Math.floor(Math.random() * 1000), kind, value, race_id: raceId || null, user,
    scanned_at: serverNow().toISOString(), synced_at: lastServerContact() };
  const list = read(KEY);
  // The same code or tag for the same race twice: the first scan is kept.
  if (!list.some(x => x.kind === kind && x.value === value && x.race_id === item.race_id && x.user === user)) list.push(item);
  write(KEY, list);
  window.dispatchEvent(new CustomEvent('avilonx:offline-queue'));
  return item;
}

const send = item => supabase.rpc(item.kind === 'nfc' ? 'submit_member_nfc_clock' : 'submit_member_sticker_clock', {
  ...(item.kind === 'nfc' ? { p_tag: item.value } : { p_code: item.value }),
  p_race_id: item.race_id, p_scanned_at: item.scanned_at, p_synced_at: item.synced_at,
});

let flushing = null;
/** Send what waits for this account. Stops at the first "no signal"; any answer from
 *  the server (clocked or refused) takes the scan off the list. Returns the answers. */
export function sendKeptScans(user) {
  if (flushing) return flushing;
  flushing = (async () => {
    const answers = [];
    for (const item of pendingScans(user)) {
      const { data, error } = await send(item);
      if (isOffline(error)) break;
      write(KEY, read(KEY).filter(x => x.id !== item.id));
      const done = { ...item, status: error ? 'rejected' : data?.status, message: error ? error.message : data?.message, pigeon_ring: data?.pigeon_ring ?? null, race: data?.race ?? null, sent_at: new Date().toISOString() };
      answers.push(done);
      write(DONE_KEY, [done, ...read(DONE_KEY)].slice(0, 20));
    }
    if (answers.length) window.dispatchEvent(new CustomEvent('avilonx:offline-queue', { detail: { answers } }));
    return answers;
  })().finally(() => { flushing = null; });
  return flushing;
}

/** One line for a sent scan: "Sticker 123456 (PH-1): clocked". */
export function describeScan(x) {
  const what = x.kind === 'nfc' ? `Tag ${x.value}` : `Sticker ${x.value}`;
  const status = x.status === 'accepted' ? 'clocked' : x.status === 'duplicate' ? 'already clocked' : 'not clocked';
  const msg = String(x.message || '').trim();
  return `${what}${x.pigeon_ring ? ` (${x.pigeon_ring})` : ''}: ${status}${msg ? `. ${msg}` : ''}`;
}

/** Signed in as a member: send kept scans now, when the signal comes back, and every 30 seconds. */
let started = false;
export function startOfflineSender(user) {
  if (started || !user) return;
  started = true;
  const go = () => { if (pendingScans(user).length) sendKeptScans(user); };
  window.addEventListener('online', go);
  setInterval(go, 30000);
  go();
}
