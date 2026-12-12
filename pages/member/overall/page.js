// Overall results for members: pick an overall category of your clubs (SUPERSET,
// KNOCKOUT1, …) and see your own birds' rank among all ranked birds, their points,
// total speed and each lap. The club admin sets the categories up (Overall results);
// the server sends only this member's birds (api/lib/overall.php member_overall_*).
// Phones: one card per bird; wider screens: a table.
import { supabase, escapeHTML } from '../../../assets/js/shared.js';

const fmt = v => v === null || v === undefined ? '' : Number(v).toLocaleString('en-US', { minimumFractionDigits: 3, maximumFractionDigits: 3 });
const pts = v => v === null || v === undefined ? '' : Number(v).toLocaleString('en-US', { minimumFractionDigits: 1, maximumFractionDigits: 3 });
const fold = t => String(t || '').normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
const NOTES = { 'not raced yet': 'Not raced yet', 'not entered': 'Not entered', 'no clocking': 'No clocking', 'below cutoff': 'Below cutoff', 'K.O.': 'K.O.' };
const KEY = 'avilonx.memberOverall';

export async function render(view) {
  view.innerHTML = `<div class="split-heading"><div><h2>Overall results</h2><p class="small">Your birds' rank in your clubs' overall categories (SUPERSET, knockouts and others), counted over several races.</p></div></div>
    <section class="panel my-overall">
      <div class="my-overall-bar">
        <label class="field"><span>Category</span><select data-mo-pick><option value="">Loading…</option></select></label>
        <label class="field"><span>Search my birds</span><input type="search" data-mo-search placeholder="Ring number or loft…" autocomplete="off" aria-label="Search my birds"></label>
      </div>
      <div data-mo-out><p class="small">Loading…</p></div>
    </section>`;
  const pick = view.querySelector('[data-mo-pick]'), search = view.querySelector('[data-mo-search]'), out = view.querySelector('[data-mo-out]');
  const failed = error => { out.innerHTML = `<div class="notice error" role="alert">${escapeHTML(error.message || 'Could not load the overall results.')}</div>`; };

  const { data: cats, error } = await supabase.rpc('member_overall_categories');
  if (error) { pick.innerHTML = '<option value="">Unavailable</option>'; pick.disabled = true; failed(error); return; }
  const categories = cats || [];
  if (!categories.length) {
    pick.innerHTML = '<option value="">No categories yet</option>'; pick.disabled = true; search.disabled = true;
    out.innerHTML = '<div class="result-cards-empty my-overall-empty"><p><strong>No overall categories yet.</strong></p><p class="small">When your club sets up an overall category (for example SUPERSET over three races), your birds\' rank shows here.</p></div>';
    return;
  }
  // The categories, grouped by club (the dropdown is searchable).
  const clubs = [...new Set(categories.map(c => c.club_name))];
  const label = c => `${c.name} (${c.entry_code})${c.kind === 'knockout' ? ' · knockout' : ''}`;
  pick.innerHTML = clubs.map(club => `<optgroup label="${escapeHTML(club)}">${categories.filter(c => c.club_name === club).map(c => `<option value="${c.id}">${escapeHTML(label(c))}</option>`).join('')}</optgroup>`).join('');
  let saved = null; try { saved = sessionStorage.getItem(KEY); } catch { /* storage unavailable */ }
  if (saved && categories.some(c => String(c.id) === saved)) pick.value = saved;

  let result = null, loading = 0;
  const load = async () => {
    const ticket = ++loading;
    try { sessionStorage.setItem(KEY, pick.value); } catch { /* storage unavailable */ }
    out.innerHTML = '<p class="small">Computing…</p>';
    const { data, error: err } = await supabase.rpc('member_overall_results', { p_id: Number(pick.value) });
    if (ticket !== loading) return;   // a newer choice is loading
    if (err) { failed(err); return; }
    result = data; draw();
  };

  function draw() {
    // A category without points (every lap blank) is ranked by speed alone: no points shown.
    const r = result, ko = r.category.kind === 'knockout', usePts = r.laps.some(l => l.points != null);
    const lapPts = p => p == null ? '' : ` · ${pts(p)} pt`;
    const term = fold(search.value.trim());
    const rows = term ? r.rows.filter(b => fold(`${b.ring} ${b.loft_name}`).includes(term)) : r.rows;
    const ranked = r.counts.ranked;
    const laps = `<ol class="my-overall-laps" aria-label="Laps">${r.laps.map(l => `<li><b>Lap ${l.lap}</b> ${escapeHTML(l.pending ? 'Next race' : l.race_name)}<span>${l.released ? `min ${Number(l.cutoff).toLocaleString('en-US')} m/min${lapPts(l.points)}` : `not released yet · min ${Number(l.cutoff).toLocaleString('en-US')} m/min`}</span></li>`).join('')}</ol>`;
    const head = `<div class="my-overall-head"><h3>${escapeHTML(r.category.name)} <span class="small">· ${escapeHTML(r.category.entry_code)}${ko ? ' · knockout' : ''}</span></h3>
      <p class="small">${escapeHTML(r.category.club_name)} · ${ranked} ranked of ${r.counts.birds} bird${r.counts.birds === 1 ? '' : 's'}${ko ? ` · ${r.counts.ko} K.O.` : ''}</p>${laps}</div>`;
    if (!r.rows.length) {
      out.innerHTML = `${head}<div class="result-cards-empty my-overall-empty" data-mo-empty><p><strong>None of your birds is in ${escapeHTML(r.category.name)}.</strong></p><p class="small">A bird counts when it is entered with the remark <strong>${escapeHTML(r.category.entry_code)}</strong>. Ask your club to tick ${escapeHTML(r.category.entry_code)} on your bird's race entry if you think one is missing.</p></div>`;
      return;
    }
    // One line for the rank: "#3 of 42", or why it has none.
    const standing = b => b.status === 'ko' ? `K.O. at lap ${b.ko_lap}` : b.rank ? `#${b.rank} of ${ranked}` : 'Not ranked yet';
    const medal = b => b.status === 'ko' ? 'is-ko' : ({ 1: 'is-gold', 2: 'is-silver', 3: 'is-bronze' }[b.rank] || (b.rank ? '' : 'is-none'));
    const lapText = (c, i) => c.speed !== null ? `${fmt(c.speed)} m/min${lapPts(c.points)}` : r.laps[i] && !r.laps[i].released ? 'Not raced yet'
      : c.note === 'below cutoff' && r.laps[i] ? `Below ${Number(r.laps[i].cutoff).toLocaleString('en-US')} m/min` : (NOTES[c.note] || '—');
    const cards = rows.map(b => `<article class="mo-card ${b.status === 'ko' ? 'is-ko' : ''}" data-mo-row>
      <div class="mo-top"><span class="mo-rank ${medal(b)}">${b.status === 'ko' ? 'K.O.' : b.rank ? `#${b.rank}` : '–'}</span>
        <div class="mo-who"><b>${escapeHTML(b.ring)}</b><span>${escapeHTML(b.loft_name)}</span></div>
        <div class="mo-total">${usePts ? `<b>${b.total_points ? pts(b.total_points) : '0'} pts</b><span>${b.total_speed ? `${fmt(b.total_speed)} m/min` : '—'}</span>` : `<b>${b.total_speed ? `${fmt(b.total_speed)} m/min` : '—'}</b>`}</div></div>
      <p class="mo-standing" data-mo-standing>${escapeHTML(standing(b))}${ko && b.status !== 'ko' ? ' · LIVE' : ''}</p>
      <ol class="mo-lap-list">${b.laps.map((c, i) => `<li class="${c.speed !== null ? 'is-ok' : ''}"><span>Lap ${r.laps[i]?.lap ?? i + 1}</span><span>${escapeHTML(lapText(c, i))}</span></li>`).join('')}</ol></article>`).join('');
    const table = `<div class="table-scroll scroll-x my-overall-table"><table><thead><tr><th>Rank</th><th>Ring number</th><th>Loft</th>${r.laps.map(l => `<th class="r">Lap ${l.lap}</th>`).join('')}${usePts ? '<th class="r">Total pts</th>' : ''}<th class="r">Total speed</th>${ko ? '<th>Status</th>' : ''}</tr></thead><tbody>
      ${rows.map(b => `<tr class="${b.status === 'ko' ? 'is-ko' : ''}" data-mo-row><td><strong>${escapeHTML(standing(b))}</strong></td><td>${escapeHTML(b.ring)}</td><td>${escapeHTML(b.loft_name)}</td>
        ${b.laps.map((c, i) => `<td class="r${c.speed !== null ? '' : ' muted'}">${escapeHTML(lapText(c, i))}</td>`).join('')}
        ${usePts ? `<td class="r"><strong>${b.total_points ? pts(b.total_points) : '0'}</strong></td>` : ''}<td class="r">${b.total_speed ? fmt(b.total_speed) : '—'}</td>${ko ? `<td>${b.status === 'ko' ? 'K.O.' : 'LIVE'}</td>` : ''}</tr>`).join('')}
    </tbody></table></div>`;
    out.innerHTML = `${head}${rows.length ? `${table}<div class="mo-cards">${cards}</div>` : '<p class="result-cards-empty" data-mo-nomatch>None of your birds matches that search.</p>'}
      <p class="small">Speeds in m/min. Birds are ranked by ${usePts ? 'total points, then total speed' : 'total speed'}${ko ? '; a lap without a valid clocking puts a knockout bird out (K.O.)' : ''}. Only your birds are listed.</p>`;
  }

  pick.onchange = load;
  search.oninput = () => { if (result) draw(); };
  await load();
}
