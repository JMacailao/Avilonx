// Shared entries ("Also join", api/lib/entry_shares.php): an entry of this club is
// sent to the same person's record in another club, for one of that club's races;
// the other club accepts or declines it on its Shared entries page. Here: the box in
// the entry form, the column of the Registered pigeons list, and its dialog.
import { supabase, escapeHTML, message, formatDate } from '../../../assets/js/shared.js';

const STATUS = { pending: ['Waiting', 'pending'], accepted: ['Joined', 'ok'], declined: ['Declined', 'bad'], expired: ['Lapsed', 'closed'] };
const raceLabel = r => `${r.name}${r.release_location ? ` · ${r.release_location}` : ''}${r.release_at_utc ? ` · ${formatDate(r.release_at_utc)}` : ''}`;

/** The clubs and races this member's bird can also join (none: []). */
export async function shareTargets(memberId) {
  if (!memberId) return [];
  const { data, error } = await supabase.rpc('admin_entry_share_targets', { p_member_id: Number(memberId) });
  return error ? [] : (data || []);
}

/** Send an entry to these races (the whole list: a pending send left out is cancelled). */
export async function sendShares(entryId, raceIds) {
  return supabase.rpc('admin_entry_share_send', { p_entry_id: Number(entryId), p_race_ids: raceIds.map(Number) });
}

const checkboxes = (targets, ticked = new Set(), locked = new Set()) => targets.map(t => `<fieldset class="also-join-club"><legend>${escapeHTML(t.club_name)} <span class="small">· member ${escapeHTML(t.member_no || '')}</span></legend><div class="entry-remarks-options">${t.races.map(r => `<label><input type="checkbox" name="also_join" value="${r.id}" ${ticked.has(r.id) ? 'checked' : ''} ${locked.has(r.id) ? 'disabled' : ''}><span>${escapeHTML(raceLabel(r))}${locked.has(r.id) ? ' <span class="small">(joined)</span>' : ''}</span></label>`).join('')}</div></fieldset>`).join('');

/** The "Also join" box of the entry form: filled when the member is chosen. */
export function mountAlsoJoinBox(form) {
  const box = document.createElement('div');
  box.className = 'also-join'; box.dataset.alsoJoin = ''; box.hidden = true;
  form.querySelector('.entries-options-row')?.after(box);
  let asked = 0;
  const fill = async () => {
    const memberId = form.elements.member_id?.value, ask = ++asked;
    if (!memberId) { box.hidden = true; box.innerHTML = ''; return; }
    const targets = await shareTargets(memberId);
    if (ask !== asked) return;
    box.hidden = !targets.length;
    box.innerHTML = targets.length ? `<p class="also-join-head"><b>Also join</b> <span class="small">This member is also in another club. Tick its races to send this entry there: that club accepts it, with no second encoding of the sticker.</span></p>${checkboxes(targets)}` : '';
  };
  form.elements.member_id?.addEventListener('change', fill);
  return {
    /** After the entry is saved: send it to the races ticked, then clear them. */
    async afterSave(entryId) {
      const ids = [...box.querySelectorAll('[name=also_join]:checked')].map(x => Number(x.value));
      box.querySelectorAll('[name=also_join]').forEach(x => { x.checked = false; });
      if (!ids.length || !entryId || String(entryId).startsWith('new-')) return '';
      const { data, error } = await sendShares(entryId, ids);
      if (error) { message(`Saved here, but not sent to the other club: ${error.message}`, 'error'); return ''; }
      return data?.sent ? ` Sent to ${data.sent} other club race${data.sent === 1 ? '' : 's'}: waiting for that club to accept.` : '';
    },
    refresh: fill,
  };
}

/** The sends of a race's entries, by entry id. */
export async function sharesOfRace(raceId) {
  const map = new Map();
  if (!raceId) return map;
  const { data, error } = await supabase.rpc('admin_entry_shares_sent', { p_race_id: Number(raceId) });
  if (error) return map;
  for (const s of data || []) { if (!map.has(s.entry_id)) map.set(s.entry_id, []); map.get(s.entry_id).push(s); }
  return map;
}

/** The cell of the Registered pigeons list (filled by fillShareCells). */
export const shareCell = entry => `<span class="also-join-cell" data-share-cell="${escapeHTML(entry.id)}"></span>`;

/** Fill the "Also join" cells of the list: each send's status, and the button. */
export async function fillShareCells(box, raceId, entries, members, locked) {
  const shares = await sharesOfRace(raceId);
  box.querySelectorAll('[data-share-cell]').forEach(cell => {
    const entry = entries.find(e => String(e.id) === cell.dataset.shareCell);
    if (!entry) return;
    const list = shares.get(Number(entry.id)) || [];
    cell.innerHTML = list.map(s => { const [text, kind] = STATUS[s.status] || [s.status, 'closed']; return `<span class="tag ${kind}" title="${escapeHTML(s.reason || '')}">${escapeHTML(text)}: ${escapeHTML(s.club_name)} · ${escapeHTML(s.race_name)}</span>${s.reason ? `<br><span class="small">${escapeHTML(s.reason)}</span>` : ''}`; }).join('<br>')
      + (!locked && entry.barcode && !String(entry.id).startsWith('new-') && !String(entry.id).startsWith('sheet-entry-') ? `${list.length ? '<br>' : ''}<button class="text-button" type="button" data-also-join="${escapeHTML(entry.id)}">Also join…</button>` : '');
    cell.querySelector('[data-also-join]')?.addEventListener('click', () => openAlsoJoin(entry, members.find(m => m.id === entry.member_id), list, () => fillShareCells(box, raceId, entries, members, locked)));
  });
}

/** The dialog: tick the other clubs' races this entry also joins. */
export async function openAlsoJoin(entry, member, list, done) {
  const targets = await shareTargets(entry.member_id);
  if (!targets.length) { message(`${member?.full_name || 'This member'} is not in another club that takes shared entries, or that club has no race open for entries.`, 'info'); return; }
  const ticked = new Set(list.filter(s => s.status === 'pending' || s.status === 'accepted').map(s => s.race_id));
  const locked = new Set(list.filter(s => s.status === 'accepted').map(s => s.race_id));
  const dialog = document.createElement('dialog'); dialog.className = 'entry-edit-dialog'; dialog.setAttribute('aria-labelledby', 'also-join-title');
  dialog.innerHTML = `<form method="dialog" class="form-grid"><h3 id="also-join-title">Also join · ${escapeHTML(entry.pigeon_ring || '')}</h3>
    <p class="small">Sticker ${escapeHTML(entry.barcode || '')}. The club of each race ticked gets this entry to accept: no second encoding there, and one scan clocks the bird in every race. Untick a waiting one to take it back.</p>
    ${checkboxes(targets, ticked, locked)}
    <div class="form-actions"><button class="button secondary" type="button" data-cancel>Cancel</button><button class="button primary" type="submit">Send</button></div></form>`;
  document.body.append(dialog);
  const close = () => { dialog.close(); dialog.remove(); };
  dialog.querySelector('[data-cancel]').onclick = close; dialog.addEventListener('cancel', () => dialog.remove());
  dialog.querySelector('form').onsubmit = async event => {
    event.preventDefault();
    const ids = [...new Set([...dialog.querySelectorAll('[name=also_join]:checked')].map(x => Number(x.value)).concat([...locked]))];
    const { data, error } = await sendShares(entry.id, ids);
    if (error) { message(error.message, 'error'); return; }
    close(); done?.();
    message(data.sent || data.cancelled ? `${data.sent ? `Sent to ${data.sent} race${data.sent === 1 ? '' : 's'}: waiting for that club to accept.` : ''}${data.cancelled ? ` ${data.cancelled} taken back.` : ''}`.trim() : 'Nothing changed.', 'success');
  };
  dialog.showModal();
}
