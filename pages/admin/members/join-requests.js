// Members & lofts → Join requests: members of other clubs asking to join this
// club. Approve or decline one by one, or tick several (Select all) and do them
// together; Member IDs are filled in with the next free numbers (member-clubs.sql).
import { supabase, escapeHTML, message, authError, formatDate } from '../../../assets/js/shared.js';
import { dmsText } from '../../../assets/js/my-coordinates.js';

// Members of this club with the same name or loft name (capitals and extra spaces
// ignored): a warning in yellow, or a green line when both are new. Approving stays possible.
const matchText = m => `${escapeHTML(m.full_name || '—')} (ID ${escapeHTML(m.member_no ?? '—')}, ${escapeHTML(m.loft_name || 'no loft name')})`;
// Approve as: merge into an existing member of the club (keeps its Member ID, birds
// and races) or a new member. Merging into a member with their own login moves it to
// the joining account and turns that old login off. The same name and loft as a member
// WITHOUT a login: no "A new member" choice (the server merges it, no duplicates).
export function sameMembers(r) {
  const lofts = new Set((r.loft_matches || []).map(m => m.id));
  return (r.name_matches || []).filter(m => lofts.has(m.id));
}
export function mergeChoice(r) {
  const seen = new Set(), list = [...(r.name_matches || []), ...(r.loft_matches || [])].filter(m => !seen.has(m.id) && seen.add(m.id));
  if (!list.length) return '';
  const same = sameMembers(r), noNew = same.some(m => !m.has_login);
  const pick = r.suggested_member_id ?? (noNew ? same.find(m => !m.has_login).id : null);
  const sameWithLogin = same.length && !noNew
    ? `<p class="small join-merge-warn" data-join-login-warn="${r.id}"><strong>Already in your club with their own login.</strong> Merge: their records move to this account and the old login is turned off. A new member: a second member with the same name and loft is made.</p>` : '';
  return `<fieldset class="join-merge" data-join-merge="${r.id}"><legend class="small">Approve as</legend>
    ${list.map(m => `<label class="join-merge-option${m.has_login ? ' is-taken' : ''}"><input type="radio" name="join-merge-${r.id}" value="${m.id}" data-member-no="${escapeHTML(m.member_no ?? '')}"${m.has_login ? ' data-has-login' : ''}${m.id === pick ? ' checked' : ''}>
      <span>Merge into <strong>${matchText(m)}</strong>${m.has_login ? ' <em>· has their own login (it will be turned off)</em>' : ''}</span></label>`).join('')}
    ${noNew ? '' : `<label class="join-merge-option"><input type="radio" name="join-merge-${r.id}" value=""${pick === null ? ' checked' : ''}><span>A new member</span></label>`}${sameWithLogin}${r.claim_member_id ? '<p class="small join-claimed" data-join-claimed>Member says this is them</p>' : ''}</fieldset>`;
}

export function duplicateNote(r) {
  const names = r.name_matches || [], lofts = r.loft_matches || [];
  if (!names.length && !lofts.length) return '<span class="small join-dup is-new" data-join-dup="new">Name and loft name are new to your club.</span>';
  return `<span class="small join-dup is-match" role="note" data-join-dup="match">${names.length ? `<span>Name already in your club: ${names.map(matchText).join('; ')}</span>` : ''}${lofts.length ? `<span>Loft name already in your club: ${lofts.map(matchText).join('; ')}</span>` : ''}</span>`;
}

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
        ${mergeChoice(r)}
        <span class="small join-loft">${r.same_loft === false ? '<strong>Different loft:</strong> ' : 'Same loft as in their first club: '}${r.latitude != null ? `<a href="https://www.google.com/maps?q=${Number(r.latitude)},${Number(r.longitude)}" target="_blank" rel="noopener">${escapeHTML(dmsText(r.latitude, 'latitude'))} ${escapeHTML(dmsText(r.longitude, 'longitude'))}</a>` : '—'}</span>${r.message ? `<span class="small join-msg">“${escapeHTML(r.message)}”</span>` : ''}</div>
      <label class="field join-no"><span>Member ID</span><input data-join-no="${r.id}" maxlength="40" value="${next++}"></label>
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
  // The member a request merges into (null: a new member), from its "Approve as" choice.
  const linkOf = id => { const v = panel.querySelector(`input[name="join-merge-${id}"]:checked`)?.value; return v ? Number(v) : null; };
  // Merging keeps the member's own Member ID: shown in the box (read-only); a new member gets the next free one back.
  const syncNo = id => {
    const box = panel.querySelector(`[data-join-no="${id}"]`); if (!box) return;
    if (!box.disabled) box.dataset.newNo = box.value;   // keeps what the admin typed
    const picked = panel.querySelector(`input[name="join-merge-${id}"]:checked`);
    box.disabled = linkOf(id) !== null;
    box.value = box.disabled ? (picked?.dataset.memberNo || '') : box.dataset.newNo;
  };
  panel.querySelectorAll('[data-join-merge]').forEach(f => { const id = Number(f.dataset.joinMerge); f.onchange = () => syncNo(id); syncNo(id); });
  const decide = async (ids, approve) => {
    if (!ids.length) return;
    const links = ids.map(linkOf);
    const nos = ids.map((id, i) => links[i] === null ? panel.querySelector(`[data-join-no="${id}"]`).value.trim() : '');
    const newNos = nos.filter((no, i) => links[i] === null);
    if (approve && newNos.some(no => !no)) { message('Give each member a Member ID.', 'error'); return; }
    if (approve && new Set(newNos).size !== newNos.length) { message('Each member needs a different Member ID.', 'error'); return; }
    const merging = approve ? links.filter(l => l !== null).length : 0;
    // Merges into members that have their own login: those logins are turned off.
    const takeOver = approve ? ids.filter((id, i) => links[i] !== null && panel.querySelector(`input[name="join-merge-${id}"]:checked`)?.hasAttribute('data-has-login')).length : 0;
    const dupNew = approve ? ids.filter((id, i) => links[i] === null && panel.querySelector(`[data-join-login-warn="${id}"]`)).length : 0;
    if (!confirm(`${approve ? 'Approve' : 'Decline'} ${ids.length} join request${ids.length === 1 ? '' : 's'}?${merging ? `\n${merging} will be merged into an existing member (same Member ID, birds and races).` : ''}${takeOver ? `\n${takeOver === 1 ? 'That member\'s own login' : `${takeOver} members' own logins`} will be turned off: they sign in with the joining account.` : ''}${dupNew ? `\n${dupNew} will be a second member with the same name and loft as a member already in your club.` : ''}`)) return;
    const { data: result, error: decideError } = await supabase.rpc('admin_decide_join_requests', { p_ids: ids, p_approve: approve, p_member_nos: approve ? nos : null, p_link_member_ids: approve ? links : null, p_move_logins: takeOver > 0 });
    if (decideError) { message(authError(decideError), 'error'); return; }
    message(`${result?.done ?? ids.length} request${(result?.done ?? ids.length) === 1 ? '' : 's'} ${approve ? 'approved: they are now members of your club' : 'declined'}.${merging ? ` ${merging} merged into an existing member.` : ''}`, 'success');
    if (approve) onApproved();
    mountJoinRequests(panel, { onApproved, onCount });
  };
  approveBtn.onclick = () => decide(chosen(), true);
  declineBtn.onclick = () => decide(chosen(), false);
  panel.querySelectorAll('[data-join-one]').forEach(b => b.onclick = () => decide([Number(b.dataset.joinOne)], true));
  panel.querySelectorAll('[data-join-no-one]').forEach(b => b.onclick = () => decide([Number(b.dataset.joinNoOne)], false));
}
