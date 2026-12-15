// Member → My races: one list of the races of all my clubs (member_races_all).
// Each race shows its club; my birds in it with ring, sticker and clocked or not;
// "Also in" when the same sticker is entered in another club's race; and a notice
// when two or more clubs race my birds on the same day (one scan clocks them all).
// The words are kept here, apart from the page, so tests/member-races.cjs checks them.
const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

// "2026-12-07" → "Dec 7".
export const dayText = date => { const [, m, d] = String(date || '').split('-').map(Number); return m && d ? `${MONTHS[m - 1]} ${d}` : ''; };
const statusWord = status => ({ open: 'Open', closed: 'Closed', draft: 'Draft' })[status] || String(status || '');

// "Sunday Race · Lipa Flyers · Dec 7 · Open"
export const raceLine = race => [race.name, race.club_name, race.race_date ? dayText(race.race_date) : 'Release not set', statusWord(race.status)].join(' · ');

// "Dec 7: 2 races (JMB Club, Lipa Flyers). One scan clocks both."
export const sameDayText = day => `${dayText(day.race_date)}: ${day.race_count} races (${day.clubs.join(', ')}). One scan clocks ${day.clubs.length > 2 ? 'all' : 'both'}.`;

// "Also in: Lipa Flyers · Lipa Derby" (several joined with "; "), or "".
export const alsoInText = entry => entry?.also_in?.length ? `Also in: ${entry.also_in.map(a => `${a.club_name} · ${a.race_name}`).join('; ')}` : '';

export const filterRaces = (races, clubId) => clubId == null ? races : races.filter(r => Number(r.club_id) === Number(clubId));

const clockTime = value => { const d = new Date(String(value).replace(' ', 'T') + (/[zZ]|[+-]\d\d:?\d\d$/.test(value) ? '' : 'Z')); return Number.isNaN(d.getTime()) ? '' : d.toLocaleTimeString('en-PH', { timeZone: 'Asia/Manila', hour: '2-digit', minute: '2-digit', second: '2-digit', hour12: false }); };

function birdsHtml(race) {
  if (!race.entries.length) return '<p class="small member-race-empty">None of your birds are entered in this race.</p>';
  return `<ul class="member-race-birds">${race.entries.map(e => `<li><strong>${esc(e.pigeon_ring || '—')}</strong>
    <span class="small">Sticker ${esc(e.barcode || '—')}</span>
    <span class="tag ${e.clocked ? 'verified' : 'pending'}">${e.clocked ? `Clocked ${esc(clockTime(e.clocked_at_utc))}` : 'Not clocked'}</span>
    ${alsoInText(e) ? `<span class="small member-race-also">${esc(alsoInText(e))}</span>` : ''}</li>`).join('')}</ul>`;
}

// Main club first: the list opens on the member's own club (the club of the
// login); "Show all my clubs" adds the races of their other clubs.
export const clubToggleText = (showAll, mainClubName) => showAll ? `Show only ${mainClubName}` : 'Show all my clubs';

export function mountMemberRaces(panel, data, { mainClubId = null, mainClubName = '', showAll = true, onToggle = null } = {}) {
  const races = data?.races || [], days = data?.same_day || [];
  const several = mainClubId != null && races.some(r => Number(r.club_id) !== Number(mainClubId));
  const mainOnly = several && !showAll;
  const shown = mainOnly ? filterRaces(races, Number(mainClubId)) : races;
  panel.innerHTML = `<div class="panel-heading"><h2>${mainOnly ? `My races · ${esc(mainClubName)}` : 'My races in all clubs'}</h2>${several && onToggle ? `<button class="text-button member-club-toggle" type="button" data-club-toggle aria-pressed="${showAll}">${esc(clubToggleText(showAll, mainClubName))}</button>` : ''}</div>
    ${days.map(d => `<p class="member-same-day" data-same-day role="note">${esc(sameDayText(d))}</p>`).join('')}
    <div data-race-list></div>`;
  panel.querySelector('[data-club-toggle]')?.addEventListener('click', () => onToggle(!showAll));
  panel.querySelector('[data-race-list]').innerHTML = shown.length ? shown.map(r => `<details class="member-race${r.is_on ? '' : ' is-off'}" data-race="${Number(r.race_id)}"><summary>${esc(raceLine(r))}</summary>${r.is_on ? '' : '<p class="small">This club is switched Off: you cannot clock here.</p>'}${birdsHtml(r)}</details>`).join('')
    : `<p class="small">No races in ${mainOnly ? esc(mainClubName) : 'your clubs'} right now.</p>`;
}
