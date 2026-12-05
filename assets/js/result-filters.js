// Results filters: category, race type, pooling and remark (public results, My results
// and the club's Results). The server ranks again within the filter (public_race_results,
// member_results_all); the club's Results page filters its own rows with entryMatches.
import { escapeHTML } from './shared.js';

const FIELDS = [
  ['category', 'Category', 'All categories', 'categories'],
  ['race_type', 'Race type', 'All race types', 'race_types'],
  ['pooling', 'Pooling', 'Pooling: all', 'pooling'],
  ['remark', 'Remark', 'All remarks', 'remarks'],
];

// The four lists (only those with something to choose), keeping what was chosen.
export function resultFiltersHtml(choices, current = {}) {
  const selects = FIELDS.map(([name, label, all, key]) => {
    const values = (choices?.[key] || []).map(v => name === 'pooling' ? (v ? '1' : '0') : String(v));
    if (!values.length) return '';
    const text = v => name === 'pooling' ? (v === '1' ? 'Pooling: Yes' : 'Pooling: No') : v;
    return `<label class="field result-filter"><span>${label}</span><select name="${name}" data-result-filter="${name}"><option value="">${all}</option>${values.map(v => `<option value="${escapeHTML(v)}"${String(current[name] ?? '') === v ? ' selected' : ''}>${escapeHTML(text(v))}</option>`).join('')}</select></label>`;
  }).join('');
  // One "Filters" button (with how many are on); the lists open under it.
  const on = Object.values(current).filter(v => v != null && v !== '').length;
  return selects ? `<details class="result-filters" data-result-filters><summary class="button secondary result-filters-summary">Filters${on ? ` · ${on}` : ''}</summary><div class="result-filters-body">${selects}</div></details>` : '';
}

// The chosen filters: { category, race_type, pooling ('0'/'1'), remark }, empty ones left out.
export function readResultFilters(root) {
  const out = {};
  root?.querySelectorAll('[data-result-filter]').forEach(s => { if (s.value !== '') out[s.dataset.resultFilter] = s.value; });
  return out;
}

// For the server: p_category, p_race_type, p_pooling (true/false), p_remark.
export const filterArgs = f => Object.fromEntries(Object.entries(f).map(([k, v]) => [`p_${k}`, k === 'pooling' ? v === '1' : v]));

// The club's Results page: does a race entry pass the filters?
export function entryMatches(entry, f) {
  const remarks = Array.isArray(entry.remarks) ? entry.remarks : (() => { try { return JSON.parse(entry.remarks || '[]'); } catch { return []; } })();
  return (!f.category || entry.category === f.category) && (!f.race_type || entry.race_type === f.race_type)
    && (f.pooling == null || Number(entry.pooling) === Number(f.pooling)) && (!f.remark || remarks.map(String).includes(f.remark));
}

// The choices from the club's own rows (the club's Results page).
export function choicesFromEntries(entries) {
  const set = key => [...new Set(entries.map(e => e[key]).filter(v => v != null && v !== ''))].sort();
  const remarks = new Set();
  entries.forEach(e => { const r = Array.isArray(e.remarks) ? e.remarks : (() => { try { return JSON.parse(e.remarks || '[]'); } catch { return []; } })(); r.forEach(x => remarks.add(String(x))); });
  return { categories: set('category'), race_types: set('race_type'), pooling: [...new Set(entries.map(e => Number(e.pooling) === 1))].sort(), remarks: [...remarks].sort() };
}

// Several races on one day: a check box per race, to show only the races chosen.
// All are ticked at first; a race unticked before stays unticked (offRaces).
export function raceChecksHtml(names, offRaces = new Set()) {
  if (names.length < 2) return '';
  return `<fieldset class="race-checks" data-race-checks><legend class="small">Races to show</legend>${names.map(n => `<label class="race-check"><input type="checkbox" value="${escapeHTML(n)}"${offRaces.has(n) ? '' : ' checked'}> ${escapeHTML(n)}</label>`).join('')}</fieldset>`;
}
// The races unticked in a box (a Set of race names); empty when there are no check boxes.
export const uncheckedRaces = root => new Set([...(root?.querySelectorAll('[data-race-checks] input[type=checkbox]') || [])].filter(b => !b.checked).map(b => b.value));

