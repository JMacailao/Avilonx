// Live race display on the Clocking scanners (Sticker camera box, NFC scanning screen):
// flight time since the release, the time now, the release point and time, the
// member's distance, and the speed if a bird landed at the loft right now.
// Ticks every second on the server's clock (serverNow), Philippine time.
import { serverNow } from './supabase.js';

const PH = 8 * 3600e3;
const pad = n => String(n).padStart(2, '0');
const hms = seconds => { const s = Math.max(0, Math.floor(seconds)); return `${pad(Math.floor(s / 3600))}:${pad(Math.floor(s / 60) % 60)}:${pad(s % 60)}`; };
const phParts = ms => { const d = new Date(ms + PH); return { h: d.getUTCHours(), m: d.getUTCMinutes(), s: d.getUTCSeconds(), day: d.getUTCDate(), month: d.getUTCMonth() + 1, year: d.getUTCFullYear() }; };
const clock = ms => { const p = phParts(ms); return `${pad(p.h)}:${pad(p.m)}:${pad(p.s)}`; };
const dateText = ms => { const p = phParts(ms); return `${pad(p.month)}-${pad(p.day)}-${p.year}`; };
const releaseText = ms => { const p = phParts(ms), h = p.h % 12 || 12; return `${h}:${pad(p.m)} ${p.h < 12 ? 'AM' : 'PM'}`; };
const parseUtc = value => { if (!value) return NaN; const s = String(value).replace(' ', 'T'); return Date.parse(/[zZ]|[+-]\d\d:?\d\d$/.test(s) ? s : `${s}Z`); };

// What the display shows at a moment (kept apart so it can be tested).
// race: { name, release_location, release_at_utc, status, distance_m }.
export function raceLiveState(race, nowMs) {
  if (!race) return null;
  const release = parseUtc(race.release_at_utc), distance = Number(race.distance_m);
  const hasDistance = Number.isFinite(distance) && distance > 0;
  const released = Number.isFinite(release) && release <= nowMs;
  const seconds = released ? (nowMs - release) / 1000 : Number.isFinite(release) ? (release - nowMs) / 1000 : null;
  const live = released && race.status === 'open';
  const metresPerMinute = released && hasDistance && seconds >= 1 ? distance / (seconds / 60) : null;
  return {
    flight: seconds == null ? '--:--:--' : hms(seconds),
    flightLabel: released ? 'Flight time' : Number.isFinite(release) ? 'Until release' : 'Release time not set',
    live, closed: race.status === 'closed',
    now: clock(nowMs), date: dateText(nowMs),
    place: race.release_location || 'Release point',
    released: Number.isFinite(release) ? `${released ? 'Released' : 'Release'} ${releaseText(release)}` : '',
    race: race.name || '',
    distance: hasDistance ? `${(distance / 1000).toFixed(3)} km` : 'Distance not set',
    speed: metresPerMinute == null ? '—' : metresPerMinute.toFixed(3),
    kmh: metresPerMinute == null ? '—' : (metresPerMinute * 60 / 1000).toFixed(1),
  };
}

export function raceLiveHtml(kind = 'camera') {
  return `<div class="race-live is-${kind}" data-race-live hidden aria-live="off">
    <div class="race-live-top">
      <div class="race-live-flight"><b data-rl-flight>--:--:--</b><small><span data-rl-flight-label>Flight time</span><span class="race-live-dot" data-rl-live hidden>LIVE</span></small></div>
      <div class="race-live-now"><b data-rl-now>--:--:--</b><small data-rl-date></small></div>
    </div>
    <div class="race-live-race">
      <div><strong><span data-rl-place></span><span data-rl-released></span></strong><small data-rl-race></small></div>
      <em data-rl-distance></em>
    </div>
    <div class="race-live-bottom">
      <div class="race-live-speed"><b data-rl-speed>—</b><span>m/min</span><small>if a bird lands at my loft now</small></div>
      <div class="race-live-kmh"><b data-rl-kmh>—</b><span>km/h</span><small>avilonx.site</small></div>
    </div>
  </div>`;
}

// Starts the display in root's [data-race-live]; getRace() gives the race to show
// (or null to hide it). Returns { refresh, stop }.
export function bindRaceLive(root, getRace) {
  const box = root?.querySelector('[data-race-live]');
  if (!box) return { refresh() {}, stop() {} };
  const q = name => box.querySelector(`[data-rl-${name}]`);
  const set = (name, text) => { const el = q(name); if (el && el.textContent !== text) el.textContent = text; };
  const tick = () => {
    const state = raceLiveState(getRace(), serverNow().getTime());
    box.hidden = !state;
    if (!state) return;
    set('flight', state.flight); set('flight-label', state.flightLabel); set('now', state.now); set('date', state.date);
    set('place', state.place); set('released', state.released ? ` · ${state.released}` : ''); set('race', state.race);
    set('distance', state.distance); set('speed', state.speed); set('kmh', state.kmh);
    q('live').hidden = !state.live && !state.closed; q('live').textContent = state.closed ? 'CLOSED' : 'LIVE'; q('live').classList.toggle('is-closed', state.closed);
  };
  tick();
  const timer = setInterval(tick, 1000);
  return { refresh: tick, stop: () => clearInterval(timer) };
}
