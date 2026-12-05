// Speed: club pages load the entries and clockings of recent races only (open, draft,
// not released yet, or released in the last 60 days), not every season. "Show older
// races" loads them all, for this browser tab.
export const RECENT_DAYS = 60;
const KEY = 'avilonx.olderRaces';
export const showingOlder = () => { try { return sessionStorage.getItem(KEY) === '1'; } catch { return false; } };
const utc = v => new Date(String(v).replace(' ', 'T') + (/[zZ]|[+-]\d\d:?\d\d$/.test(String(v)) ? '' : 'Z'));

// The races to load (all of them after "Show older races").
export function recentRaces(races) {
  if (showingOlder()) return races;
  const cut = Date.now() - RECENT_DAYS * 864e5;
  return races.filter(r => r.status !== 'closed' || !r.release_at_utc || utc(r.release_at_utc).getTime() >= cut);
}
// A query limited to some ids (an empty list matches nothing).
export const onlyIds = (query, column, ids) => query.in(column, ids.length ? ids : [0]);

// "Showing the last 60 days · Show older races" (nothing when every race is shown).
export function olderRacesNote(allCount, shownCount) {
  if (showingOlder()) return `<p class="small older-races-note">Showing every season. <button class="text-button" type="button" data-older-races="0">Only recent races</button></p>`;
  if (shownCount >= allCount) return '';
  return `<p class="small older-races-note">Showing recent races (the last ${RECENT_DAYS} days). <button class="text-button" type="button" data-older-races="1">Show older races</button></p>`;
}
// The button: remembers the choice and opens the page again.
export function bindOlderRaces(root) {
  root.querySelectorAll('[data-older-races]').forEach(b => b.onclick = () => {
    try { sessionStorage.setItem(KEY, b.dataset.olderRaces); } catch { /* storage unavailable */ }
    window.dispatchEvent(new Event('app:refresh'));
  });
}

// Races, members, and the entries and clockings of the recent races only.
export async function loadRaceData(memberColumns = 'id,member_no,full_name,loft_name') {
  const { supabase } = await import('./shared.js');
  const [{ data: allRaces, error: a }, { data: members, error: d }] = await Promise.all([
    supabase.from('races').select('*').order('id', { ascending: false }),
    supabase.from('members').select(memberColumns),
  ]);
  if (a || d) throw a || d;
  const races = recentRaces(allRaces || []);
  const { data: entries, error: b } = await onlyIds(supabase.from('race_entries').select('*'), 'race_id', races.map(r => r.id));
  if (b) throw b;
  const { data: clocks, error: c } = await onlyIds(supabase.from('clock_events').select('*'), 'race_entry_id', (entries || []).map(e => e.id));
  if (c) throw c;
  return { races, allRaces: allRaces || [], entries: entries || [], clocks: clocks || [], members: members || [] };
}
