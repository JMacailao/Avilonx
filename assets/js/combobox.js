// Searchable dropdowns for every <select> in the system.
//
// The page's own <select> stays where it is (same look, same value, same change events);
// when it is clicked, tapped or opened from the keyboard, this list opens in place of the
// browser's menu: a search box, then the choices, narrowed as you type. Choosing one sets
// the <select> and fires its input and change events, so page code needs no changes.
//
// Left native: <select multiple>, <select size="2+">, disabled ones, and any with
// data-native (or inside [data-native-select]).
// Phones and narrow screens: the list opens as a sheet at the top of the screen, so the
// on-screen keyboard does not cover it.

const SEARCH_ICON = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/></svg>';
const CHECK_ICON = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m5 12 5 5 9-10"/></svg>';
const OPEN_KEYS = new Set(['ArrowDown', 'ArrowUp', 'Enter', ' ', 'F4']);

let state = null; // { select, pop, backdrop, input, list, items, visible, active, sheet }
let uid = 0;

const eligible = el => el instanceof HTMLSelectElement && !el.multiple && !(el.size > 1) && !el.disabled
  && !el.hasAttribute('data-native') && !el.closest('[data-native-select]');
const fold = text => String(text || '').normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().trim();
const labelOf = option => (option.label || option.textContent || '').replace(/\s+/g, ' ').trim();
const isSheet = () => window.matchMedia('(max-width:720px)').matches;
const escapeText = text => String(text).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

// A name for the list, from the select's label (for screen readers and the sheet's title).
function nameOf(select) {
  const aria = select.getAttribute('aria-label');
  if (aria) return aria;
  const label = select.labels?.[0];
  if (!label) return 'Choose';
  const copy = label.cloneNode(true);
  copy.querySelectorAll('select,option,svg,input,button').forEach(n => n.remove());
  return copy.textContent.replace(/\s+/g, ' ').trim() || 'Choose';
}

function open(select, seed = '') {
  if (state?.select === select) return;
  close(false);
  const sheet = isSheet();
  const listId = `cbx-list-${++uid}`;
  const host = select.closest('dialog[open]') || document.body;
  const backdrop = sheet ? Object.assign(document.createElement('div'), { className: 'cbx-backdrop' }) : null;
  const pop = document.createElement('div');
  pop.className = `cbx-pop${sheet ? ' is-sheet' : ''}`;
  pop.setAttribute('role', 'dialog');
  pop.setAttribute('aria-label', nameOf(select));
  pop.tabIndex = -1;
  pop.innerHTML = `${sheet ? `<div class="cbx-title"><b>${escapeText(nameOf(select))}</b><button type="button" class="cbx-close" aria-label="Close">×</button></div>` : ''}<label class="cbx-search">${SEARCH_ICON}<input type="search" role="combobox" aria-expanded="true" aria-autocomplete="list" aria-controls="${listId}" placeholder="Search…" autocomplete="off" autocapitalize="none" spellcheck="false" enterkeyhint="done"></label><ul class="cbx-list" id="${listId}" role="listbox" aria-label="${escapeText(nameOf(select))}"></ul><p class="cbx-empty" hidden>No matches</p>`;
  if (backdrop) host.append(backdrop);
  host.append(pop);

  // One item per option (option groups as headings); hidden options are left out.
  const list = pop.querySelector('.cbx-list'), items = [];
  const addOption = (option, group) => {
    if (option.hidden) return;
    const li = document.createElement('li');
    li.id = `${listId}-${option.index}`;
    li.className = 'cbx-option';
    li.setAttribute('role', 'option');
    li.dataset.index = String(option.index);
    const selected = option.index === select.selectedIndex;
    li.setAttribute('aria-selected', String(selected));
    if (option.disabled || group?.disabled) li.setAttribute('aria-disabled', 'true');
    li.innerHTML = `<span>${escapeText(labelOf(option) || '—')}</span>${selected ? CHECK_ICON : ''}`;
    list.append(li);
    items.push({ li, option, text: fold(`${labelOf(option)} ${group ? group.label : ''}`) });
  };
  [...select.children].forEach(child => {
    if (child instanceof HTMLOptGroupElement) {
      const head = document.createElement('li');
      head.className = 'cbx-group';
      head.setAttribute('role', 'presentation');
      head.textContent = child.label;
      list.append(head);
      [...child.children].forEach(o => o instanceof HTMLOptionElement && addOption(o, child));
    } else if (child instanceof HTMLOptionElement) addOption(child, null);
  });

  const input = pop.querySelector('input');
  state = { select, pop, backdrop, input, list, items, visible: items, active: -1, sheet };
  position();
  filter(seed);
  input.value = seed;
  setActive(state.visible.findIndex(i => i.option.index === select.selectedIndex), true);
  if (state.active < 0) setActive(nextEnabled(-1, 1), true);
  // Touch screens: the keyboard only for longer lists (tap the search box to type in a short one).
  const touch = window.matchMedia('(pointer:coarse)').matches;
  if (!touch || items.length > 8 || seed) input.focus({ preventScroll: true }); else pop.focus({ preventScroll: true });

  input.addEventListener('input', () => { filter(input.value); setActive(nextEnabled(-1, 1), true); });
  pop.addEventListener('keydown', onKey);
  list.addEventListener('click', event => {
    const li = event.target.closest('.cbx-option');
    if (li && li.getAttribute('aria-disabled') !== 'true') choose(Number(li.dataset.index));
  });
  list.addEventListener('pointermove', event => {
    const li = event.target.closest('.cbx-option');
    if (!li || li.getAttribute('aria-disabled') === 'true') return;
    const at = state.visible.findIndex(i => i.li === li);
    if (at !== state.active) setActive(at, false);
  });
  pop.querySelector('.cbx-close')?.addEventListener('click', () => close(true));
  backdrop?.addEventListener('pointerdown', event => { event.preventDefault(); close(true); });
}

function filter(query) {
  const words = fold(query).split(/\s+/).filter(Boolean);
  state.visible = [];
  state.items.forEach(item => {
    const show = words.every(w => item.text.includes(w));
    item.li.hidden = !show;
    if (show) state.visible.push(item);
  });
  state.list.querySelectorAll('.cbx-group').forEach(g => {
    let n = g.nextElementSibling, any = false;
    while (n && !n.classList.contains('cbx-group')) { if (!n.hidden) any = true; n = n.nextElementSibling; }
    g.hidden = !any;
  });
  state.pop.querySelector('.cbx-empty').hidden = state.visible.length > 0;
}

const enabledAt = i => state.visible[i] && state.visible[i].li.getAttribute('aria-disabled') !== 'true';
function nextEnabled(from, step) {
  for (let i = from + step; i >= 0 && i < state.visible.length; i += step) if (enabledAt(i)) return i;
  return from >= 0 && from < state.visible.length && enabledAt(from) ? from : -1;
}

function setActive(index, scroll) {
  state.items.forEach(i => i.li.classList.remove('is-active'));
  state.active = index;
  const item = state.visible[index];
  if (!item) { state.input.removeAttribute('aria-activedescendant'); return; }
  item.li.classList.add('is-active');
  state.input.setAttribute('aria-activedescendant', item.li.id);
  // Scroll the list only (scrollIntoView could scroll the page, which closes the list).
  if (scroll) {
    const list = state.list, top = item.li.offsetTop, bottom = top + item.li.offsetHeight;
    if (top < list.scrollTop) list.scrollTop = top - 4;
    else if (bottom > list.scrollTop + list.clientHeight) list.scrollTop = bottom - list.clientHeight + 4;
  }
}

function onKey(event) {
  if (!state) return;
  const page = Math.max(1, Math.floor(state.list.clientHeight / 40));
  const move = to => { event.preventDefault(); if (to >= 0) setActive(to, true); };
  switch (event.key) {
    case 'ArrowDown': return move(nextEnabled(state.active, 1));
    case 'ArrowUp': return move(nextEnabled(state.active, -1));
    case 'PageDown': return move(nextEnabled(Math.min(state.visible.length, state.active + page) - 1, 1));
    case 'PageUp': return move(nextEnabled(Math.max(-1, state.active - page) + 1, -1));
    case 'Home': if (event.target !== state.input || !state.input.value) return move(nextEnabled(-1, 1)); return;
    case 'End': if (event.target !== state.input || !state.input.value) return move(nextEnabled(state.visible.length, -1)); return;
    case 'Enter':
      event.preventDefault();
      if (state.visible[state.active] && enabledAt(state.active)) choose(state.visible[state.active].option.index);
      return;
    case 'Escape': event.preventDefault(); event.stopPropagation(); return close(true);
    case 'Tab': return close(true); // focus goes back to the select, then on to the next field
    default:
      // Typing while the list (not the box) has focus goes to the search box.
      if (event.target !== state.input && event.key.length === 1 && !event.ctrlKey && !event.metaKey && !event.altKey) state.input.focus();
  }
}

function choose(index) {
  const { select } = state;
  close(true);
  if (!select.isConnected || index === select.selectedIndex) return;
  select.selectedIndex = index;
  select.dispatchEvent(new Event('input', { bubbles: true }));
  select.dispatchEvent(new Event('change', { bubbles: true }));
}

function close(refocus) {
  if (!state) return;
  const { select, pop, backdrop } = state;
  state = null;
  pop.remove();
  backdrop?.remove();
  if (refocus && select.isConnected) select.focus({ preventScroll: true });
}

// Under the select (or above it when there is more room there); a sheet on narrow screens.
function position() {
  const { select, pop, sheet } = state;
  if (sheet) return;
  const r = select.getBoundingClientRect(), vw = document.documentElement.clientWidth, vh = window.innerHeight;
  const width = Math.min(Math.max(r.width, 240), vw - 16);
  pop.style.width = `${width}px`;
  pop.style.left = `${Math.max(8, Math.min(r.left, vw - width - 8))}px`;
  const below = vh - r.bottom - 12, above = r.top - 12;
  if (below < 260 && above > below) {
    pop.style.top = ''; pop.style.bottom = `${vh - r.top + 4}px`; pop.style.maxHeight = `${Math.min(above, 420)}px`;
  } else {
    pop.style.bottom = ''; pop.style.top = `${r.bottom + 4}px`; pop.style.maxHeight = `${Math.max(160, Math.min(below, 420))}px`;
  }
}

// ---- Listeners (once, on the whole document: selects added later are covered too) ----
if (!window.__avilonxCombobox) {
  window.__avilonxCombobox = true;
  let touch = null;
  document.addEventListener('touchstart', event => {
    const t = event.touches[0];
    touch = eligible(event.target) ? { x: t.clientX, y: t.clientY, select: event.target } : null;
  }, { capture: true, passive: true });
  // A tap (not a scroll) on a select opens the list; the phone's own picker stays shut.
  document.addEventListener('touchend', event => {
    if (!touch || event.target !== touch.select) { touch = null; return; }
    const t = event.changedTouches[0];
    const moved = Math.hypot(t.clientX - touch.x, t.clientY - touch.y) > 10;
    const select = touch.select;
    touch = null;
    if (moved) return;
    event.preventDefault();
    if (state?.select === select) close(true); else open(select);
  }, { capture: true });
  document.addEventListener('mousedown', event => {
    if (event.button !== 0 || !eligible(event.target)) return;
    event.preventDefault();
    const select = event.target;
    if (state?.select === select) { close(true); return; }
    select.focus({ preventScroll: true });
    open(select);
  }, true);
  document.addEventListener('keydown', event => {
    const select = event.target;
    if (state || !eligible(select) || event.ctrlKey || event.metaKey) return;
    const printable = event.key.length === 1 && event.key !== ' ' && !event.altKey;
    if (OPEN_KEYS.has(event.key) || (event.altKey && event.key === 'ArrowDown') || printable) {
      event.preventDefault();
      open(select, printable ? event.key : '');
    }
  }, true);
  // A click or tap anywhere else closes the list.
  document.addEventListener('pointerdown', event => {
    if (state && !state.pop.contains(event.target) && event.target !== state.select && event.target !== state.backdrop) close(false);
  }, true);
  // The page scrolls or the window changes size: the list would float away, so it closes
  // (not the sheet: on phones the keyboard opening resizes the window).
  document.addEventListener('scroll', event => {
    if (state && !state.sheet && !state.pop.contains(event.target)) close(false);
  }, true);
  window.addEventListener('resize', () => { if (state && !state.sheet) close(false); });
}

export { open as openSearchableSelect };
