// Overall results (club admins and staff): a category such as SUPERSET or KNOCKOUT1
// over several laps, each lap a race with its own minimum speed (m/min) and points.
// The birds of a category are those entered with the entry remark linked to it on
// Entry remarks (SS → SUPERSET; CR/SS counts for both). A lap's race can be left on Auto:
// the races where birds are entered with the remark on Race entries become the laps, in
// race date order (the first race with SS is Lap 1, the next Lap 2…). The server computes it like the club's Excel
// workflow: valid clocks earn the lap's points and speed, birds are ranked by
// total points then total speed (by speed alone when no lap has points);
// knockout birds below a cutoff are K.O.
import { supabase, escapeHTML, number, loadSpreadsheetParser } from '../../../assets/js/shared.js';

const fmt = (v, digits = 3) => v === null || v === undefined ? '' : Number(v).toLocaleString('en-US', { minimumFractionDigits: digits, maximumFractionDigits: digits });
const pts = v => v === null || v === undefined ? '' : Number(v).toLocaleString('en-US', { minimumFractionDigits: 1, maximumFractionDigits: 3 });
const blankLap = () => ({ race_id: '', cutoff: 800, points: 1.1 });
const NEW_LAPS = 5;
const REMARKS_PAGE = '../remarks/index.html';
// One minimum speed for all laps, when every lap has the same ('' when they differ).
const sameMin = laps => laps.length && laps.every(l => String(l.cutoff) === String(laps[0].cutoff)) ? String(laps[0].cutoff) : '';
const round3 = v => Math.round(Number(v) * 1000) / 1000;
// Points per lap: the same for every lap, increasing each lap (start + step: 1.1, 1.2, 1.3 …),
// set by hand, or none (blank: birds are ranked by speed). A saved category reopens in the
// mode its points fit.
function pointsModeOf(laps) {
  if (laps.length && laps.every(l => l.points === null || l.points === undefined || l.points === '')) return { mode: 'none', start: 1.1, step: 0.1 };
  const p = laps.map(l => round3(l.points));
  if (!p.length || p.some(Number.isNaN)) return { mode: 'increase', start: 1.1, step: 0.1 };
  if (p.every(v => v === p[0])) return { mode: 'same', start: p[0], step: 0.1 };
  const step = round3(p[1] - p[0]);
  if (step > 0 && p.every((v, i) => v === round3(p[0] + step * i))) return { mode: 'increase', start: p[0], step };
  return { mode: 'custom', start: p[0], step: 0.1 };
}

export async function render(view) {
  view.innerHTML = `<div class="split-heading"><div><h2>Overall results</h2><p class="small">Combine laps into one standing: each bird (loft name + ring) earns the lap's points and speed when it clocks at or above the lap's minimum speed (no points: ranked by speed). Make the category here, then link its remark on <a href="${REMARKS_PAGE}">Entry remarks</a> (for example SS → SUPERSET).</p></div>
    <div class="results-actions"><label class="field"><span>Category</span><select data-ov-pick></select></label><button class="button secondary" type="button" data-ov-new>New category</button></div></div>
    <section class="panel overall-editor" data-ov-editor hidden></section>
    <section class="panel" data-ov-results><p class="small">Loading…</p></section>`;
  const pick = view.querySelector('[data-ov-pick]'), editor = view.querySelector('[data-ov-editor]'), out = view.querySelector('[data-ov-results]');
  const { data: raceList, error: raceError } = await supabase.from('races').select('id,name,lap,release_at_utc,is_practice').order('id', { ascending: false });
  if (raceError) { out.innerHTML = `<div class="notice error">${escapeHTML(raceError.message)}</div>`; return; }
  const races = raceList || [];
  let categories = [], current = null, result = null;

  const loadCategories = async (selectId) => {
    const { data, error } = await supabase.rpc('admin_overall_categories');
    if (error) { out.innerHTML = `<div class="notice error">${escapeHTML(error.message)}</div>`; return; }
    categories = data || [];
    pick.innerHTML = categories.length ? categories.map(c => `<option value="${c.id}">${escapeHTML(c.name)} · ${c.remark_label ? escapeHTML(c.remark_label) : 'no remark yet'}</option>`).join('') : '<option value="">No categories yet</option>';
    pick.disabled = !categories.length;
    current = categories.find(c => c.id === selectId) || categories[0] || null;
    if (current) pick.value = String(current.id);
    if (current) { showEditor(current); await compute(); }
    else { showEditor(null); out.innerHTML = `<p class="small">No categories yet. Create one, for example <strong>SUPERSET</strong> with 5 laps and a minimum speed of 700 m/min, then link the remark <strong>SS</strong> to it on <a href="${REMARKS_PAGE}">Entry remarks</a>. Leave the races on Auto: the races where you tick SS on Race entries become Lap 1, Lap 2… in date order.</p>`; }
  };

  const raceOptions = selected => `<option value="" ${selected ? '' : 'selected'}>Auto (from Race entries)</option>${races.map(r => `<option value="${r.id}" ${String(r.id) === String(selected) ? 'selected' : ''}>${escapeHTML(r.name)}${r.lap ? ` · lap ${r.lap}` : ''}${r.is_practice ? ' (practice)' : ''}</option>`).join('')}`;
  function showEditor(cat) {
    const laps = cat ? cat.laps.map(l => ({ ...l, race_id: l.race_id ?? '', points: l.points ?? '' })) : Array.from({ length: NEW_LAPS }, blankLap);
    const autoRace = i => cat?.auto_races?.[i] || null;
    const fields = { name: cat?.name || '', kind: cat?.kind || 'standard', min: sameMin(laps), ...(cat ? pointsModeOf(laps) : { mode: 'increase', start: 1.1, step: 0.1 }) };
    const keep = form => { fields.name = form.name.value; fields.kind = form.kind.value; fields.min = form.pmin.value; fields.mode = form.pmode.value; fields.start = form.pstart.value; fields.step = form.pstep.value; };
    // Fills each lap's points from the mode (Custom leaves them as typed).
    const fillPoints = () => {
      if (fields.mode === 'custom') return;
      if (fields.mode === 'none') { laps.forEach(l => { l.points = ''; }); return; }
      const start = Number(fields.start), step = fields.mode === 'increase' ? Number(fields.step) : 0;
      if (!Number.isFinite(start) || !Number.isFinite(step)) return;
      laps.forEach((l, i) => { l.points = round3(start + step * i); });
    };
    if (!cat) fillPoints();
    editor.hidden = false;
    const draw = () => {
      editor.innerHTML = `<div class="panel-heading"><h3>${cat ? `Category: ${escapeHTML(cat.name)}` : 'New category'}</h3></div>
      <form data-ov-form class="overall-form">
        <div class="overall-fields">
          <label class="field"><span>Category name</span><input name="name" required maxlength="80" placeholder="SUPERSET" value="${escapeHTML(fields.name)}"></label>
          <div class="field overall-remark" data-ov-remark><span>Entry remark</span>${cat?.remark_label
            ? `<p><strong class="overall-remark-code">${escapeHTML(cat.remark_label)}</strong> 🏆 birds entered with ${escapeHTML(cat.remark_label)} count.${cat.remark_hidden ? ' <span class="tag closed">Hidden on Race entries</span>' : ''}</p><small>Change it on <a href="${REMARKS_PAGE}">Entry remarks</a>.</small>`
            : `<p class="overall-remark-none">${cat ? 'Not linked yet: no bird counts.' : 'Linked after saving.'}</p><small>${cat ? `Link one on <a href="${REMARKS_PAGE}">Entry remarks</a> (for example SS → ${escapeHTML(cat.name)}).` : 'Save the category, then link its remark on Entry remarks.'}</small>`}</div>
          <label class="field"><span>Type</span><select name="kind"><option value="standard" ${fields.kind !== 'knockout' ? 'selected' : ''}>Standard</option><option value="knockout" ${fields.kind === 'knockout' ? 'selected' : ''}>Knockout (below the minimum = K.O.)</option></select></label>
          <label class="field"><span>Number of laps</span><input name="nlaps" type="number" min="1" max="20" step="1" value="${laps.length}"><small>Laps on Auto take the races where birds are entered with the remark, in date order.</small></label>
          <label class="field"><span>Minimum speed (all laps) · m/min</span><input name="pmin" type="number" min="0" max="5000" step="any" placeholder="different per lap" value="${escapeHTML(fields.min)}"><small>Fills every lap; change one lap below if needed.</small></label>
        </div>
        <fieldset class="overall-points" data-points-mode>
          <legend>Points per lap</legend>
          <label class="field"><span>How</span><select name="pmode">
            <option value="increase" ${fields.mode === 'increase' ? 'selected' : ''}>Increase each lap (1.1, 1.2, 1.3 …)</option>
            <option value="same" ${fields.mode === 'same' ? 'selected' : ''}>Same for every lap</option>
            <option value="custom" ${fields.mode === 'custom' ? 'selected' : ''}>Custom (set each lap)</option>
            <option value="none" ${fields.mode === 'none' ? 'selected' : ''}>No points (rank by speed)</option></select></label>
          <label class="field" data-pstart ${fields.mode === 'custom' || fields.mode === 'none' ? 'hidden' : ''}><span>${fields.mode === 'same' ? 'Points' : 'Lap 1 points'}</span><input name="pstart" type="number" min="0" max="100" step="any" value="${escapeHTML(String(fields.start))}"></label>
          <label class="field" data-pstep ${fields.mode === 'increase' ? '' : 'hidden'}><span>Add each lap</span><input name="pstep" type="number" min="0" max="10" step="any" value="${escapeHTML(String(fields.step))}"></label>
        </fieldset>
        <div class="table-scroll"><table class="overall-laps"><thead><tr><th>Lap</th><th>Race</th><th>Minimum speed · m/min</th><th>Points</th><th></th></tr></thead><tbody>
          ${laps.map((l, i) => `<tr data-lap="${i}"><td>${i + 1}</td><td><select data-lap-race>${raceOptions(l.race_id)}</select>${!l.race_id ? `<small class="overall-auto-race" data-lap-auto>${autoRace(i) ? `→ ${escapeHTML(autoRace(i).race_name)} (from Race entries)` : `The ${i ? 'next' : 'first'} race where you tick ${escapeHTML(cat?.remark_label || 'the remark')} on Race entries`}</small>` : ''}</td><td><input data-lap-cutoff type="number" min="0" step="any" value="${escapeHTML(String(l.cutoff))}"></td><td><input data-lap-points type="number" min="0" step="any" placeholder="speed only" value="${escapeHTML(String(l.points ?? ''))}"></td><td><button class="button secondary small" type="button" data-lap-remove ${laps.length < 2 ? 'disabled' : ''}>Remove</button></td></tr>`).join('')}
        </tbody></table></div>
        <div class="overall-buttons"><button class="button secondary" type="button" data-lap-add>Add lap</button><span class="spacer"></span>
          ${cat ? '<button class="button secondary" type="button" data-ov-duplicate title="Make a copy of the saved category (copy 1, copy 2 …)">Duplicate</button><button class="button secondary danger-text" type="button" data-ov-delete>Delete category</button>' : ''}
          <button class="button primary" type="submit">${cat ? 'Save and compute' : 'Create and compute'}</button></div>
        <div data-ov-msg></div>
      </form>`;
      const form = editor.querySelector('[data-ov-form]');
      const readLaps = () => [...form.querySelectorAll('[data-lap]')].forEach((row, i) => { laps[i] = { race_id: row.querySelector('[data-lap-race]').value, cutoff: row.querySelector('[data-lap-cutoff]').value, points: row.querySelector('[data-lap-points]').value }; });
      form.querySelector('[data-lap-add]').onclick = () => { readLaps(); keep(form); const last = laps[laps.length - 1]; laps.push({ race_id: '', cutoff: fields.min !== '' ? fields.min : last?.cutoff ?? 800, points: fields.mode === 'none' ? '' : last?.points ?? 1 }); fillPoints(); draw(); };
      // Number of laps: adds Auto laps at the end, or removes the last ones.
      form.nlaps.onchange = () => {
        const n = Math.round(Number(form.nlaps.value));
        if (!Number.isFinite(n) || n < 1 || n > 20) { form.nlaps.value = String(laps.length); return; }
        readLaps(); keep(form);
        while (laps.length < n) { const last = laps[laps.length - 1]; laps.push({ race_id: '', cutoff: fields.min !== '' ? fields.min : last?.cutoff ?? 800, points: fields.mode === 'none' ? '' : last?.points ?? 1 }); }
        laps.length = n; fillPoints(); draw();
      };
      form.querySelectorAll('[data-lap-remove]').forEach(b => b.onclick = () => { readLaps(); keep(form); laps.splice(Number(b.closest('[data-lap]').dataset.lap), 1); fillPoints(); draw(); });
      // Changing the mode, start or step refills the laps' points in place (the typing keeps its focus).
      const refill = () => {
        readLaps(); keep(form);
        form.querySelector('[data-pstart]').hidden = fields.mode === 'custom' || fields.mode === 'none';
        form.querySelector('[data-pstep]').hidden = fields.mode !== 'increase';
        form.querySelector('[data-pstart] span').textContent = fields.mode === 'same' ? 'Points' : 'Lap 1 points';
        fillPoints();
        form.querySelectorAll('[data-lap]').forEach((row, i) => { row.querySelector('[data-lap-points]').value = String(laps[i].points); });
      };
      // One minimum speed fills every lap; a lap's minimum typed by hand clears it when they differ.
      form.pmin.oninput = () => {
        if (form.pmin.value === '') return;
        laps.forEach(l => { l.cutoff = form.pmin.value; });
        form.querySelectorAll('[data-lap-cutoff]').forEach(input => { input.value = form.pmin.value; });
      };
      form.querySelectorAll('[data-lap-cutoff]').forEach(input => input.addEventListener('input', () => { readLaps(); form.pmin.value = sameMin(laps); }));
      form.pmode.onchange = refill;
      form.pstart.oninput = refill;
      form.pstep.oninput = refill;
      // A lap's points typed by hand: the mode becomes Custom, so they are not refilled.
      form.querySelectorAll('[data-lap-points]').forEach(input => input.addEventListener('input', () => {
        if (form.pmode.value === 'custom') return;
        form.pmode.value = 'custom'; refill();
      }));
      form.onsubmit = async event => {
        event.preventDefault(); readLaps();
        const msg = form.querySelector('[data-ov-msg]');
        const { data, error } = await supabase.rpc('admin_save_overall_category', {
          p_id: cat?.id ?? null, p_name: form.name.value, p_kind: form.kind.value,
          p_laps: laps.map(l => ({ race_id: l.race_id ? Number(l.race_id) : null, cutoff: l.cutoff === '' ? null : Number(l.cutoff), points: l.points === '' ? null : Number(l.points) })),
        });
        if (error) { msg.innerHTML = `<div class="notice error">${escapeHTML(error.message)}</div>`; return; }
        await loadCategories(data.id);
      };
      // Duplicate: a copy of the saved category (its laps, type and remark), named "copy 1",
      // "copy 2" …; the copy opens so it can be renamed and changed.
      form.querySelector('[data-ov-duplicate]')?.addEventListener('click', async event => {
        const button = event.currentTarget; button.disabled = true;
        const { data, error } = await supabase.rpc('admin_duplicate_overall_category', { p_id: cat.id });
        button.disabled = false;
        if (error) { form.querySelector('[data-ov-msg]').innerHTML = `<div class="notice error">${escapeHTML(error.message)}</div>`; return; }
        await loadCategories(data.id);
        editor.querySelector('[data-ov-msg]')?.insertAdjacentHTML('afterbegin', `<div class="notice success" role="status" data-ov-copied>${escapeHTML(data.name)} made from ${escapeHTML(cat.name)}. Rename it and change its laps, then Save and compute.</div>`);
      });
      form.querySelector('[data-ov-delete]')?.addEventListener('click', async () => {
        if (!confirm(`Delete the category ${cat.name}? The race results themselves are not changed.`)) return;
        const { error } = await supabase.rpc('admin_delete_overall_category', { p_id: cat.id });
        if (error) { form.querySelector('[data-ov-msg]').innerHTML = `<div class="notice error">${escapeHTML(error.message)}</div>`; return; }
        await loadCategories(null);
      });
    };
    draw();
  }

  async function compute() {
    out.innerHTML = '<p class="small">Computing…</p>';
    const { data, error } = await supabase.rpc('admin_overall_results', { p_id: current.id });
    if (error) { out.innerHTML = `<div class="notice error">${escapeHTML(error.message)}</div>`; return; }
    result = data; drawResults();
  }

  function drawResults() {
    const r = result, ko = r.kind === 'knockout', usePts = r.laps.some(l => l.points != null);
    const summary = `<div class="table-scroll scroll-x"><table class="overall-summary"><thead><tr><th>Lap</th><th>Race</th><th>Minimum speed</th><th>Points</th><th>Found</th><th>Valid</th><th>Below minimum</th><th>No clocking</th></tr></thead><tbody>
      ${r.laps.map(l => `<tr><td>${l.lap}</td><td>${l.pending ? `<span class="small" data-ov-pending>Next race where ${escapeHTML(r.category?.remark_label || r.entry_code || 'the remark')} is ticked on Race entries</span>` : `${escapeHTML(l.race_name)}${l.auto ? ' <span class="small">(auto)</span>' : ''}${l.released ? '' : ' <span class="small">(not released yet)</span>'}`}</td><td>${number(l.cutoff)}</td><td>${l.points == null ? '—' : pts(l.points)}</td><td>${l.found}</td><td>${l.released ? l.valid : '—'}</td><td>${l.released ? l.below : '—'}</td><td>${l.released ? l.not_clocked : '—'}</td></tr>`).join('')}
    </tbody></table></div>`;
    const flags = r.flags.length ? `<div class="notice warning" data-ov-flags><strong>Check before publishing:</strong><ul>${r.flags.map(f => `<li>${escapeHTML(f)}</li>`).join('')}</ul></div>` : '';
    const head = `<tr><th>Rank</th><th>Loft name</th><th>Ring number</th>${r.laps.map(l => `<th class="r">Lap ${l.lap} speed</th>${usePts ? '<th class="r">P</th>' : ''}`).join('')}${usePts ? '<th class="r">Total pts</th>' : ''}<th class="r">Total speed</th>${ko ? '<th>Status</th>' : ''}</tr>`;
    const body = r.rows.map(row => `<tr class="${row.status === 'ko' ? 'is-ko' : ''}" data-ov-row>
      <td>${row.rank ?? ''}</td><td>${escapeHTML(row.loft_name)}</td><td>${escapeHTML(row.ring)}</td>
      ${row.laps.map(c => `<td class="r" title="${escapeHTML(c.note === 'below cutoff' ? `below ${number(r.laps[row.laps.indexOf(c)]?.cutoff)} m/min` : c.note || '')}">${c.speed !== null ? fmt(c.speed) : c.note === 'K.O.' ? 'K.O.' : ''}</td>${usePts ? `<td class="r">${pts(c.points)}</td>` : ''}`).join('')}
      ${usePts ? `<td class="r"><strong>${row.total_points ? pts(row.total_points) : ''}</strong></td>` : ''}<td class="r">${row.total_speed ? fmt(row.total_speed) : ''}</td>${ko ? `<td>${row.status === 'ko' ? `K.O. (lap ${row.ko_lap})` : 'LIVE'}</td>` : ''}</tr>`).join('');
    out.innerHTML = `<div class="panel-heading"><h3>${escapeHTML(r.category.name)} · ${r.entry_code ? escapeHTML(r.category.remark_label || r.entry_code) : 'no remark linked'}${ko ? ' · knockout' : ''}</h3>
      <div class="results-actions"><button class="button secondary" type="button" data-ov-refresh>Recompute</button><button class="button secondary" type="button" data-ov-export>Export Excel</button><button class="button secondary" type="button" data-ov-print>Print / PDF</button></div></div>
      ${summary}${flags}
      <p class="small">${r.counts.birds} birds · ${r.counts.ranked} ranked${ko ? ` · ${r.counts.ko} K.O.` : '.'} Speeds in m/min; a blank lap means not entered, no clocking or below the lap's minimum speed.</p>
      ${r.rows.length ? `<div class="table-scroll scroll-x"><table class="overall-table"><thead>${head}</thead><tbody>${body}</tbody></table></div>` : emptyHint(r)}`;
    out.querySelector('[data-ov-refresh]').onclick = compute;
    out.querySelector('[data-ov-print]').onclick = () => window.print();
    out.querySelector('[data-ov-export]').onclick = exportExcel;
  }

  // Why no bird is listed: no entries yet, or the entries carry other codes.
  function emptyHint(r) {
    if (!r.entry_code) return `<div class="notice" role="status" data-ov-empty><p><strong>No entry remark is linked to ${escapeHTML(r.category.name)} yet.</strong></p><p class="small">On <a href="${REMARKS_PAGE}">Entry remarks</a>, choose ${escapeHTML(r.category.name)} next to the remark that marks its birds (for example SS). Birds entered with it then count here.</p></div>`;
    const code = escapeHTML(r.category.remark_label || r.entry_code);
    const entries = r.laps.reduce((n, l) => n + (l.entries || 0), 0);
    if (!entries) return `<p class="small">No entries in these laps yet.</p>`;
    const codes = {};
    r.laps.forEach(l => Object.entries(l.codes || {}).forEach(([c, n]) => { codes[c] = (codes[c] || 0) + n; }));
    const list = Object.entries(codes).sort((a, b) => b[1] - a[1]).slice(0, 12).map(([c, n]) => `<strong>${escapeHTML(c)}</strong> (${n})`).join(', ');
    return `<div class="notice" role="status" data-ov-empty><p><strong>No entry has the code ${code}.</strong> These laps have ${entries} ${entries === 1 ? 'entry' : 'entries'}${list ? `, with the codes ${list}` : ', and none has an entry code'}.</p>
      <p class="small">A bird counts when its entry remarks include ${code} (for example ${code} or CR/${code}). Tick ${code} on Race entries before the race is released, or link one of the remarks listed above to this category on <a href="${REMARKS_PAGE}">Entry remarks</a>.</p></div>`;
  }

  async function exportExcel() {
    const r = result, ko = r.kind === 'knockout', usePts = r.laps.some(l => l.points != null);
    const XLSX = await loadSpreadsheetParser();
    const head = ['RANK', 'LOFT NAME', 'RING NUMBER', ...r.laps.flatMap(l => usePts ? [`LAP${l.lap} SPEED`, 'P'] : [`LAP${l.lap} SPEED`]), ...(usePts ? ['TOTAL PTS'] : []), 'TOTAL SPEED', ...(ko ? ['STATUS'] : [])];
    const rows = r.rows.map(row => [row.rank ?? '', row.loft_name, row.ring, ...row.laps.flatMap(c => { const speed = c.speed ?? (c.note === 'K.O.' ? 'K.O.' : ''); return usePts ? [speed, c.points ?? ''] : [speed]; }), ...(usePts ? [row.total_points || ''] : []), row.total_speed || '', ...(ko ? [row.status === 'ko' ? 'K.O.' : 'LIVE'] : [])]);
    const sheet = XLSX.utils.aoa_to_sheet([[`${r.category.name} (${r.category.remark_label || r.entry_code || 'no remark'})`], [], head, ...rows]);
    const info = XLSX.utils.aoa_to_sheet([['Lap', 'Race', 'Minimum speed m/min', 'Points', 'Found', 'Valid', 'Below minimum', 'No clocking'], ...r.laps.map(l => [l.lap, l.race_name, l.cutoff, l.points ?? '', l.found, l.valid, l.below, l.not_clocked]), [], ...r.flags.map(f => [f])]);
    const book = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(book, sheet, r.category.name.slice(0, 31).replace(/[\\/?*[\]:]/g, ' ') || 'Overall');
    XLSX.utils.book_append_sheet(book, info, 'Laps');
    XLSX.writeFile(book, `AvilonX-Overall-${r.category.name.replace(/[^A-Za-z0-9]+/g, '-')}.xlsx`);
  }

  pick.onchange = async () => { current = categories.find(c => String(c.id) === pick.value) || null; if (current) { showEditor(current); await compute(); } };
  view.querySelector('[data-ov-new]').onclick = () => { showEditor(null); editor.scrollIntoView({ behavior: 'smooth', block: 'start' }); };
  await loadCategories(null);
}
