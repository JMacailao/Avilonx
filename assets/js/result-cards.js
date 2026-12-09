// Results on phones: one compact card per bird, in place of the table.
// CSS (app.css "Result cards") shows the cards only on small screens (up to 720px)
// and hides the table there; laptops and computers keep the table.
import { escapeHTML, number, distanceKm } from './shared.js';

const ic = d => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${d}</svg>`;
const SPEED = ic('<path d="M4 16a8 8 0 1 1 16 0"/><path d="m12 16 4-5"/>');
const PIN = ic('<path d="M12 21s7-6.2 7-12a7 7 0 0 0-14 0c0 5.8 7 12 7 12Z"/><circle cx="12" cy="9" r="2.5"/>');
const CLOCK = ic('<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>');

// "6:12:48 PM" in Philippine time (the day is shown above the cards).
export function timePH(value) {
  if (!value) return '—';
  const text = String(value);
  const d = new Date(text.replace(' ', 'T') + (/[zZ]|[+-]\d\d:?\d\d$/.test(text) ? '' : 'Z'));
  return Number.isNaN(d.getTime()) ? '—' : d.toLocaleTimeString('en-US', { timeZone: 'Asia/Manila', hour: 'numeric', minute: '2-digit', second: '2-digit' });
}

// The status label of a bird, from what the pages know about it.
// tone: ok (verified, green), pr (clocked, blue), bad (DQ or rejected, red), mu (not clocked, grey),
// warn (saved with Check sticker, waiting for the club, orange).
export function cardStatus({ clocked, verification, disqualified, dqText = 'DQ · no show-up', checkSticker = false }) {
  if (disqualified) return { label: dqText, tone: 'bad' };
  if (verification === 'rejected') return { label: 'Rejected', tone: 'bad' };
  if (checkSticker && clocked) return { label: 'Check sticker', tone: 'warn' };
  if (!clocked) return { label: 'Not clocked', tone: 'mu' };
  if (verification === 'verified') return { label: 'Verified', tone: 'ok' };
  return { label: 'Clocked', tone: 'pr' };
}

// card: { rank, title, ring, status: {label, tone}, speed, distance_m, arrival, extras: [], race }
//   rank: a number (gold, silver, bronze for 1 to 3), 'DQ', or null (shown as –).
export function resultCardHtml(c) {
  const bad = c.status?.tone === 'bad', none = c.status?.tone === 'mu';
  const rankText = c.rank == null || c.rank === '' ? '–' : String(c.rank);
  const medal = c.rank === 'DQ' ? 'is-dq' : ({ 1: 'is-gold', 2: 'is-silver', 3: 'is-bronze' }[Number(c.rank)] || (c.rank == null ? 'is-none' : ''));
  const extras = (c.extras || []).filter(x => x !== null && x !== undefined && String(x).trim() !== '');
  return `<article class="result-card${bad ? ' is-bad' : ''}${none ? ' is-none' : ''}"${c.race ? ` data-race-row="${escapeHTML(c.race)}"` : ''}>
    <div class="result-card-top"><span class="result-card-rank ${medal}">${escapeHTML(rankText)}</span>
      <div class="result-card-who"><b>${escapeHTML(c.title || '—')}</b><span>${escapeHTML(c.ring || '—')}</span></div>
      <span class="result-card-tag is-${escapeHTML(c.status?.tone || 'pr')}">${escapeHTML(c.status?.label || '')}</span></div>
    <div class="result-card-chips"><span class="result-card-chip is-speed" title="Speed (m/min)">${SPEED}${c.speed == null ? '—' : escapeHTML(number(c.speed))}</span>
      <span class="result-card-chip" title="Distance">${PIN}${escapeHTML(distanceKm(c.distance_m))}</span>
      <span class="result-card-chip" title="Arrival (Philippine time)">${CLOCK}${escapeHTML(c.arrival ? timePH(c.arrival) : '—')}</span></div>
    ${extras.length ? `<div class="result-card-extra">${extras.map(x => `<em>${escapeHTML(String(x))}</em>`).join('')}</div>` : ''}
  </article>`;
}

export function resultCardsHtml(cards, empty = 'No results.') {
  return `<div class="result-cards" data-result-cards>${cards.length ? cards.map(resultCardHtml).join('') : `<p class="result-cards-empty">${escapeHTML(empty)}</p>`}</div>`;
}

// Category, pooling and remarks of an entry, for the small line under the chips.
export function entryExtras(r) {
  const remarks = Array.isArray(r.remarks) ? r.remarks : [];
  return [r.category, r.pooling === true || r.pooling === 1 || r.pooling === '1' ? 'Pooling' : null, ...remarks.map(String)];
}

// The tag next to a ring in results tables: saved with Check sticker, waiting for the club.
export const OFFLINE_TAG = '<span class="offline-tag" title="Scanned in the AvilonX app with no signal and sent later: the scan time is the arrival time">Offline</span>';
export const CHECK_STICKER_TAG = '<span class="check-sticker-tag" title="Saved with Check sticker: the club has not checked the sticker yet">Check sticker</span>';
