// Shared entries (club): birds other clubs entered and sent here with "Also join" for
// one of this club's races, for the same person's record in this club
// (api/lib/entry_shares.php). Accept: the entry is made in the race with the same ring
// and sticker (no second encoding; this club's price per bird applies), and one scan
// clocks the bird in both races. Decline: with a reason the sending club sees.
import { supabase, escapeHTML, formatDate, formatDateSeconds } from '../../../assets/js/shared.js';

const TABS = [['pending', 'Waiting'], ['accepted', 'Accepted'], ['declined', 'Declined'], ['expired', 'Lapsed']];
const PILL = { pending: ['is-check', 'Waiting'], accepted: ['is-ok', '✓ Accepted'], declined: ['is-dq', '✗ Declined'], expired: ['', 'Lapsed'] };

export async function render(view) {
  view.innerHTML = `<div class="split-heading"><div><h2>Shared entries</h2><p class="small">Birds another club entered and sent here with <b>Also join</b>, for a member who is also in your club. Accept to enter the bird in your race with the same ring and sticker (no second encoding; your price per bird applies). One scan of the sticker then clocks it in both races.</p></div></div>
    <section class="panel check-sticker shared-entries">
      <label class="check-sticker-allow"><input type="checkbox" data-se-allow> <span><b>Take entries from other clubs</b><small>Other clubs can send their entries of your members to your races.</small></span></label>
      <div class="cs-bar">
        <div class="cs-tabs" role="tablist" aria-label="Show">${TABS.map(([k, l]) => `<button type="button" role="tab" class="cs-tab" data-se-tab="${k}" aria-selected="${k === 'pending'}">${l} <span class="count-pill" data-se-count="${k}">0</span></button>`).join('')}</div>
        <button class="button primary" type="button" data-se-accept-all hidden>Accept all</button>
      </div>
      <div data-se-out><p class="small">Loading…</p></div>
    </section>`;
  const out = view.querySelector('[data-se-out]'), allow = view.querySelector('[data-se-allow]'), acceptAll = view.querySelector('[data-se-accept-all]');
  let status = 'pending', rows = [], loading = 0;

  async function load() {
    const ticket = ++loading;
    const { data, error } = await supabase.rpc('admin_entry_shares_list', { p_status: status });
    if (ticket !== loading) return;
    if (error) { out.innerHTML = `<div class="notice error" role="alert">${escapeHTML(error.message)}</div>`; return; }
    rows = data.rows || [];
    allow.checked = Boolean(data.accept);
    TABS.forEach(([k]) => { view.querySelector(`[data-se-count="${k}"]`).textContent = String(data.counts?.[k] ?? 0); });
    draw();
  }

  function row(r) {
    const [cls, text] = PILL[r.status] || ['', r.status];
    const member = [r.member_no, r.member_name].filter(Boolean).join(' · ');
    const birdNote = r.needs_bird && r.status === 'pending'
      ? `<small class="${r.bird_found ? '' : 'error-text'}">${r.bird_found ? 'Bonded: the member\'s bird with this ring is used.' : `Bond ${escapeHTML(r.pigeon_ring || 'this bird')} to this member on Band Assignments first.`}</small>` : '';
    const decided = `${r.decided_by ? `by ${escapeHTML(r.decided_by)}` : ''}${r.decided_at ? `${r.decided_by ? ' · ' : ''}${escapeHTML(formatDateSeconds(r.decided_at))}` : ''}${r.reason ? `<small>${escapeHTML(r.reason)}</small>` : ''}${r.status === 'expired' ? '<small>Race released or closed first</small>' : ''}`;
    const actions = r.status === 'pending'
      ? `<span class="se-act" data-se-acts="${r.id}"><button class="text-button" type="button" data-se-accept="${r.id}">Accept</button><button class="text-button danger-text" type="button" data-se-decline="${r.id}">Decline</button></span>
        <span class="se-decline" data-se-decline-box="${r.id}" hidden><input type="text" maxlength="300" data-se-reason aria-label="Reason (the sending club sees it)" placeholder="Reason (the sending club sees it)"><button class="text-button danger-text" type="button" data-se-decline-confirm="${r.id}">Decline</button><button class="text-button" type="button" data-se-decline-cancel="${r.id}">Cancel</button></span>`
      : decided || '—';
    return `<tr class="se-row is-${escapeHTML(r.status)}" data-se-row="${r.id}">
      <td class="se-bird"><b>${escapeHTML(r.pigeon_ring || '—')}</b> <code class="cs-code">${escapeHTML(r.barcode || '—')}</code><small>${escapeHTML(member || '—')}${r.loft_name ? ` · ${escapeHTML(r.loft_name)}` : ''}</small>${birdNote}</td>
      <td class="se-race">${escapeHTML(r.race_name)}<small>${r.release_at_utc ? `release ${escapeHTML(formatDate(r.release_at_utc))}` : escapeHTML(r.release_location || '')}</small></td>
      <td class="se-from">${escapeHTML(r.from_club)}<small>${escapeHTML(r.from_race || '')}${r.sent_by ? ` · ${escapeHTML(r.sent_by)}` : ''} · ${escapeHTML(formatDateSeconds(r.created_at))}</small></td>
      <td class="se-status"><span class="pc-pill ${cls}">${escapeHTML(text)}</span></td>
      <td class="${r.status === 'pending' ? 'se-actions' : 'se-decided'}">${actions}</td>
    </tr>`;
  }

  function draw() {
    acceptAll.hidden = !(status === 'pending' && rows.length > 1);
    out.innerHTML = rows.length ? `<div class="se-list"><table class="se-table"><thead><tr><th>Bird and member</th><th>For race</th><th>Sent by</th><th>Status</th><th>${status === 'pending' ? 'Actions' : 'Decided'}</th></tr></thead><tbody>${rows.map(row).join('')}</tbody></table></div>`
      : `<div class="result-cards-empty" data-se-empty><p><strong>${status === 'pending' ? 'Nothing waiting.' : `No ${TABS.find(t => t[0] === status)[1].toLowerCase()} entries.`}</strong></p>${status === 'pending' ? '<p class="small">When another club sends an entry of one of your members with Also join, it shows here.</p>' : ''}</div>`;
  }

  async function decide(ids, accept, reason = '') {
    const { data, error } = await supabase.rpc('admin_entry_shares_decide', { p_ids: ids, p_accept: accept, p_reason: reason });
    if (error) { out.insertAdjacentHTML('afterbegin', `<div class="notice error" role="alert">${escapeHTML(error.message)}</div>`); return; }
    window.dispatchEvent(new CustomEvent('avilonx:shared-entries-changed'));
    await load();
    if (data?.skipped?.length) out.insertAdjacentHTML('afterbegin', `<div class="notice error" role="alert">${data.changed} accepted. Still waiting: ${escapeHTML(data.skipped.join(' '))}</div>`);
  }

  out.addEventListener('click', event => {
    const t = event.target.closest('button');
    if (!t) return;
    const box = id => out.querySelector(`[data-se-decline-box="${id}"]`), acts = id => out.querySelector(`[data-se-acts="${id}"]`);
    if (t.dataset.seAccept) decide([Number(t.dataset.seAccept)], true);
    else if (t.dataset.seDecline) { const b = box(t.dataset.seDecline); b.hidden = false; acts(t.dataset.seDecline).hidden = true; b.querySelector('[data-se-reason]').focus(); }
    else if (t.dataset.seDeclineCancel) { const b = box(t.dataset.seDeclineCancel); b.hidden = true; acts(t.dataset.seDeclineCancel).hidden = false; }
    else if (t.dataset.seDeclineConfirm) {
      const input = box(t.dataset.seDeclineConfirm).querySelector('[data-se-reason]');
      if (!input.value.trim()) { input.focus(); input.setAttribute('aria-invalid', 'true'); return; }
      decide([Number(t.dataset.seDeclineConfirm)], false, input.value.trim());
    }
  });
  acceptAll.onclick = () => { if (confirm(`Accept all ${rows.length} entries shown? Each is entered in its race, and your price per bird applies.`)) decide(rows.map(r => r.id), true); };
  view.querySelectorAll('[data-se-tab]').forEach(tab => tab.onclick = () => {
    status = tab.dataset.seTab;
    view.querySelectorAll('[data-se-tab]').forEach(x => x.setAttribute('aria-selected', String(x === tab)));
    load();
  });
  allow.onchange = async () => {
    const { error } = await supabase.rpc('admin_set_shared_entries', { p_on: allow.checked });
    if (error) { allow.checked = !allow.checked; out.insertAdjacentHTML('afterbegin', `<div class="notice error" role="alert">${escapeHTML(error.message)}</div>`); }
  };
  await load();
}
