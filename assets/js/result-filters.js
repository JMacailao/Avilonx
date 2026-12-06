// Results filters: category, race type, pooling and remark (public results, My results
// and the club's Results). The server ranks again within the filter (public_race_results,
// member_results_all); the club's Results page filters its own rows with entryMatches.
import { escapeHTML } from './shared.js';

const svg = d => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${d}</svg>`;
const FIELDS = [
  ['category', 'Category', 'All categories', 'categories', 'entries-ic-trophy', svg('<rect x="4" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1.5"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1.5"/>')],
  ['race_type', 'Race type', 'All race types', 'race_types', 'entries-ic-flag', svg('<path d="M5 21V4h13l-2.5 4.5L18 13H5"/>')],
  ['pooling', 'Pooling', 'All', 'pooling', 'entries-ic-layers', svg('<path d="m12 3 9 5-9 5-9-5z"/><path d="m3 13 9 5 9-5"/>')],
];
const REMARK_ICON = svg('<path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z"/>');
const CHEVRON = svg('<path d="m6 15 6-6 6 6"/>');
let collapsed = false;
// Phones get the new card (short "All", other subtitle); wider screens keep the old words.
const phoneQuery = typeof matchMedia === 'function' ? matchMedia('(max-width:720px)') : null;
const isPhone = () => Boolean(phoneQuery?.matches);   // the card stays folded or open when the page draws it again
// The same lists as the Category card of Race entries, so every choice shows
// even when no bird of the day has it (values from older entries are added).
const STANDARD = {
  categories: ['Open Category', 'Young Bird', 'Old Bird', 'Special Category'],
  race_types: ['Regular Race/Set', 'Training Toss', 'Special Race'],
  pooling: [false, true],
};
const FUNNEL_ICON = svg('<path d="M4 5h16l-6 7.5V19l-4 1.5v-8z"/>').replace('<svg ', '<svg class="ic-phone" ');
const TAG_ICON = svg('<path d="M3 12V4h8l10 10-8 8z"/><circle cx="7.5" cy="8" r="1.5"/>').replace('<svg ', '<svg class="ic-desk" ');
const remarkList = value => Array.isArray(value) ? value.map(String) : value != null && value !== '' ? [String(value)] : [];

// A card like the Category card of Race entries: Category, Race type and
// Pooling (the full lists), and the remarks as tick boxes
// (several may be ticked: a bird with any of them shows). Keeps what was chosen.
export function resultFiltersHtml(choices, current = {}) {
  const selects = FIELDS.map(([name, label, all, key, cls, icon]) => {
    const values = [...new Set([...STANDARD[key], ...(choices?.[key] || [])].map(v => name === 'pooling' ? (v ? '1' : '0') : String(v)).filter(v => v !== ''))];
    const text = v => name === 'pooling' ? (v === '1' ? 'Yes' : 'No') : v;
    return `<label class="field result-filter ${cls}"><span>${icon}${label}</span><select name="${name}" data-result-filter="${name}"><option value="" data-all="${all}">${isPhone() ? 'All' : all}</option>${values.map(v => `<option value="${escapeHTML(v)}"${String(current[name] ?? '') === v ? ' selected' : ''}>${escapeHTML(text(v))}</option>`).join('')}</select></label>`;
  }).join('');
  const ticked = new Set(remarkList(current.remark));
  const remarks = (choices?.remarks || []).map(String);
  const remarkBox = remarks.length ? `<div class="field entry-remarks result-filter-remarks" role="group" aria-label="Remarks"><span>${REMARK_ICON}Remarks</span><div class="entry-remarks-options">${remarks.map(r => `<label><input type="checkbox" data-result-filter="remark" value="${escapeHTML(r)}"${ticked.has(r) ? ' checked' : ''}><span>${escapeHTML(r)}</span></label>`).join('')}</div></div>` : '';
  const on = FIELDS.filter(([name]) => current[name] != null && current[name] !== '').length + (ticked.size ? 1 : 0);
  return `<section class="entries-card entries-options result-filters-card${collapsed ? ' is-collapsed' : ''}" data-result-filters><div class="entries-card-head"><span class="entries-card-icon" aria-hidden="true">${TAG_ICON}${FUNNEL_ICON}</span><div><h3>Filter results</h3><p data-result-filters-note>${filtersNote(on)}</p></div><button type="button" class="button secondary result-filters-clear" data-result-clear${on ? '' : ' hidden'}>Clear</button><button type="button" class="result-filters-toggle" data-result-filters-toggle aria-expanded="${!collapsed}" aria-label="Show or hide the filters">${CHEVRON}</button></div><div class="entries-options-row">${selects}${remarkBox}</div></section>`;
}
const filtersNote = on => on ? `${on} filter${on === 1 ? '' : 's'} on · places counted again within them` : isPhone() ? 'Refine by category, race type, pooling, and more.' : 'Select the category and race type';
// Turning the phone or resizing past the phone width: the words follow.
phoneQuery?.addEventListener?.('change', () => document.querySelectorAll('[data-result-filters]').forEach(card => {
  card.querySelectorAll('option[data-all]').forEach(o => { o.textContent = isPhone() ? 'All' : o.dataset.all; });
  card.querySelector('[data-result-filters-note]').textContent = filtersNote(Object.keys(readResultFilters(card)).length);
}));
// Fold or open the card (the chevron in its heading).
document.addEventListener('click', event => {
  const button = event.target.closest?.('[data-result-filters-toggle]');
  if (!button) return;
  collapsed = button.closest('[data-result-filters]').classList.toggle('is-collapsed');
  button.setAttribute('aria-expanded', String(!collapsed));
});
// The card's heading follows the choices (pages that only redraw the table).
document.addEventListener('change', event => {
  const card = event.target.closest?.('[data-result-filters]');
  if (!card) return;
  const f = readResultFilters(card), on = Object.keys(f).length;
  card.querySelector('[data-result-filters-note]').textContent = filtersNote(on);
  card.querySelector('[data-result-clear]').hidden = !on;
}, true);

// The chosen filters: { category, race_type, pooling ('0'/'1'), remark: [..] }, empty ones left out.
export function readResultFilters(root) {
  const out = {}, remarks = [];
  root?.querySelectorAll('[data-result-filter]').forEach(s => {
    if (s.type === 'checkbox') { if (s.checked) remarks.push(s.value); return; }
    if (s.value !== '') out[s.dataset.resultFilter] = s.value;
  });
  if (remarks.length) out.remark = remarks;
  return out;
}

// Clear: every filter back to all; the page hears it as a change.
document.addEventListener('click', event => {
  const button = event.target.closest?.('[data-result-clear]');
  if (!button) return;
  const card = button.closest('[data-result-filters]'), fields = [...card.querySelectorAll('[data-result-filter]')];
  fields.forEach(f => { if (f.type === 'checkbox') f.checked = false; else f.value = ''; });
  fields[0]?.dispatchEvent(new Event('change', { bubbles: true }));
});

// For the server: p_category, p_race_type, p_pooling (true/false), p_remark (a list).
export const filterArgs = f => Object.fromEntries(Object.entries(f).map(([k, v]) => [`p_${k}`, k === 'pooling' ? v === '1' : v]));

// The club's Results page: does a race entry pass the filters?
export function entryMatches(entry, f) {
  const remarks = Array.isArray(entry.remarks) ? entry.remarks : (() => { try { return JSON.parse(entry.remarks || '[]'); } catch { return []; } })();
  return (!f.category || entry.category === f.category) && (!f.race_type || entry.race_type === f.race_type)
    && (f.pooling == null || Number(entry.pooling) === Number(f.pooling)) && (!remarkList(f.remark).length || remarkList(f.remark).some(r => remarks.map(String).includes(r)));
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
  return `<fieldset class="race-checks" data-race-checks><legend class="small">${svg('<path d="M5 21V4h13l-2.5 4.5L18 13H5"/><path d="M9 4v9M13 4v9M5 8.5h13"/>')}Races to show</legend>${names.map(n => `<label class="race-check"><input type="checkbox" value="${escapeHTML(n)}"${offRaces.has(n) ? '' : ' checked'}> <span>${escapeHTML(n)}</span></label>`).join('')}</fieldset>`;
}
// The races unticked in a box (a Set of race names); empty when there are no check boxes.
export const uncheckedRaces = root => new Set([...(root?.querySelectorAll('[data-race-checks] input[type=checkbox]') || [])].filter(b => !b.checked).map(b => b.value));

