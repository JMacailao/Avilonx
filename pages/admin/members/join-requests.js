// Members & lofts → Join requests: members of other clubs asking to join this
// club. Approve or decline one by one, or tick several (Select all) and do them
// together; Member IDs are filled in with the next free numbers (member-clubs.sql).
import { supabase, escapeHTML, message, authError, formatDate } from '../../../assets/js/shared.js';
import { dmsText } from '../../../assets/js/my-coordinates.js';

// Members of this club with the same name or loft name (capitals and extra spaces
// ignored): a warning in yellow, or a green line when both are new. When BOTH the
// name and the loft name are the same, approving joins the account to that member
// (no duplicate member is made; it keeps its Member ID).
const matchText = m => `${escapeHTML(m.full_name || '—')} (ID ${escapeHTML(m.member_no ?? '—')}, ${escapeHTML(m.loft_name || 'no loft name')})`;
function mergeNote(t) {
  if (!t) return '';
  if (t.status === 'ok') return `<strong data-join-merge="ok">Approve joins this account to ${matchText(t)}: no new member is made.</strong>`;
  if (t.status === 'taken') return `<strong data-join-merge="taken">${matchText(t)} already has another login: decline this request, or delete that member first.</strong>`;
  return '<strong data-join-merge="many">Several members have this name and loft name: remove the duplicates before approving.</strong>';
}
export function duplicateNote(r) {
  const names = r.name_matches || [], lofts = r.loft_matches || [];
  if (!names.length && !lofts.length) return '<span class="small join-dup is-new" data-join-dup="new">Name and loft name are new to your club.</span>';
  return `<span class="small join-dup is-match" role="note" data-join-dup="match">${names.length ? `<span>Name already in your club: ${names.map(matchText).join('; ')}</span>` : ''}${lofts.length ? `<span>Loft name already in your club: ${lofts.map(matchText).join('; ')}</span>` : ''}${mergeNote(r.merge_into)}</span>`;
}
// The Member ID box: a merged request keeps the existing member's ID (not editable).
const memberNoField = (r, next) => r.merge_into?.status === 'ok'
  ? `<label class="field join-no"><span>Member ID</span><input data-join-no="${r.id}" value="${escapeHTML(r.merge_into.member_no ?? '')}" readonly title="Joined to the existing member"></label>`
  : `<label class="field join-no"><span>Member ID</span><input data-join-no="${r.id}" maxlength="40" value="${next()}"></label>`;

export async function mountJoinRequests(panel, { onApproved = () => {}, onCount = () => {} } = {}) {
  if (!panel) return;
  const { data, error } = await supabase.rpc('admin_join_requests');
  const list = error ? [] : (data?.requests || []);
  onCount(list.length);
  if (!list.length) {
    panel.innerHTML = `<div class="panel-heading"><div class="join-head"><h3>Member requests</h3><p class="small">Members of other clubs who want to race with your club appear here.</p></div></div><p class="join-empty">${error ? 'Member requests are not set up yet. Run avilonx-update.sql.' : 'No requests right now.'}</p>`;
    return;
  }
  let next = Number(data.next_member_no) || 1;
  panel.innerHTML = `<div class="panel-heading"><div class="join-head"><h3>Member requests</h3><p class="small">Members of other clubs who want to race with your club.</p></div><span class="count-pill">${list.length} waiting</span></div>
    <div class="join-bar"><label class="join-all"><input type="checkbox" data-join-all> Select all</label>
      <button class="button primary" type="button" data-join-approve disabled>Approve selected</button>
      <button class="button secondary" type="button" data-join-decline disabled>Decline selected</button></div>
    <ul class="join-list">${list.map(r => `<li data-join-row="${r.id}">
      <label class="join-pick"><input type="checkbox" data-join-pick="${r.id}" aria-label="Select ${escapeHTML(r.full_name || r.loft_name)}"></label>
      <div class="join-who"><strong>${escapeHTML(r.full_name || '—')}</strong><span class="small">Loft: ${escapeHTML(r.loft_name)}${r.phone ? ` · ${escapeHTML(r.phone)}` : ''}</span>
        <span class="small">Member of: ${escapeHTML(r.clubs || '—')} · asked ${escapeHTML(formatDate(r.created_at))}</span>
        ${duplicateNote(r)}
        <span class="small join-loft">${r.same_loft === false ? '<strong>Different loft:</strong> ' : 'Same loft as in their first club: '}${r.latitude != null ? `<a href="https://www.google.com/maps?q=${Number(r.latitude)},${Number(r.longitude)}" target="_blank" rel="noopener">${escapeHTML(dmsText(r.latitude, 'latitude'))} ${escapeHTML(dmsText(r.longitude, 'longitude'))}</a>` : '—'}</span>${r.message ? `<span class="small join-msg">“${escapeHTML(r.message)}”</span>` : ''}</div>
      ${memberNoField(r, () => next++)}
      <div class="join-actions"><button class="text-button" type="button" data-join-one="${r.id}">Approve</button><button class="text-button danger-text" type="button" data-join-no-one="${r.id}">Decline</button></div></li>`).join('')}</ul>`;
  const picks = [...panel.querySelectorAll('[data-join-pick]')], all = panel.querySelector('[data-join-all]');
  const approveBtn = panel.querySelector('[data-join-approve]'), declineBtn = panel.querySelector('[data-join-decline]');
  const chosen = () => picks.filter(p => p.checked).map(p => Number(p.dataset.joinPick));
  const update = () => {
    const n = chosen().length;
    approveBtn.disabled = declineBtn.disabled = !n;
    approveBtn.textContent = n ? `Approve ${n}` : 'Approve selected'; declineBtn.textContent = n ? `Decline ${n}` : 'Decline selected';
    all.checked = n === picks.length; all.indeterminate = n > 0 && n < picks.length;
  };
  all.onchange = () => { picks.forEach(p => { p.checked = all.checked; }); update(); };
  picks.forEach(p => p.onchange = update);
  const decide = async (ids, approve) => {
    if (!ids.length) return;
    const nos = ids.map(id => panel.querySelector(`[data-join-no="${id}"]`).value.trim());
    if (approve && nos.some(no => !no)) { message('Give each member a Member ID.', 'error'); return; }
    if (approve && new Set(nos).size !== nos.length) { message('Each member needs a different Member ID (two requests for the same existing member: approve one, decline the other).', 'error'); return; }
    if (!confirm(`${approve ? 'Approve' : 'Decline'} ${ids.length} join request${ids.length === 1 ? '' : 's'}?`)) return;
    const { data: result, error: decideError } = await supabase.rpc('admin_decide_join_requests', { p_ids: ids, p_approve: approve, p_member_nos: approve ? nos : null });
    if (decideError) { message(authError(decideError), 'error'); return; }
    message(`${result?.done ?? ids.length} request${(result?.done ?? ids.length) === 1 ? '' : 's'} ${approve ? 'approved: they are now members of your club' : 'declined'}.`, 'success');
    if (approve) onApproved();
    mountJoinRequests(panel, { onApproved, onCount });
  };
  approveBtn.onclick = () => decide(chosen(), true);
  declineBtn.onclick = () => decide(chosen(), false);
  panel.querySelectorAll('[data-join-one]').forEach(b => b.onclick = () => decide([Number(b.dataset.joinOne)], true));
  panel.querySelectorAll('[data-join-no-one]').forEach(b => b.onclick = () => decide([Number(b.dataset.joinNoOne)], false));
}
