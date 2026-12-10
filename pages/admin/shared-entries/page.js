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

  function card(r) {
    const [cls, text] = PILL[r.status] || ['', r.status];
    const member = [r.member_no, r.member_name].filter(Boolean).join(' · ');
    const birdNote = r.needs_bird && r.status === 'pending'
      ? `<p class="small ${r.bird_found ? '' : 'error-text'}">${r.bird_found ? 'Bonded birds only: the member\'s bird with this ring is used.' : `Bonded birds only: bond ${escapeHTML(r.pigeon_ring || 'this bird')} to this member on Band Assignments first, then accept.`}</p>` : '';
    return `<article class="cs-card is-${escapeHTML(r.status)}" data-se-row="${r.id}">
      <div class="cs-top"><div><b>${escapeHTML(r.pigeon_ring || '—')}</b><span>${escapeHTML(member || '—')}${r.loft_name ? ` · ${escapeHTML(r.loft_name)}` : ''}</span></div><span class="pc-pill ${cls}">${escapeHTML(text)}</span></div>
      <p class="cs-race">For <b>${escapeHTML(r.race_name)}</b>${r.release_location ? ` · ${escapeHTML(r.release_location)}` : ''}${r.release_at_utc ? ` · release ${escapeHTML(formatDate(r.release_at_utc))}` : ''}</p>
      <dl class="cs-compare">
        <div><dt>Sent by</dt><dd>${escapeHTML(r.from_club)}<small>${escapeHTML(r.from_race || '')}${r.sent_by ? ` · ${escapeHTML(r.sent_by)}` : ''}</small></dd></div>
        <div><dt>Sticker</dt><dd><code class="cs-code">${escapeHTML(r.barcode || '—')}</code></dd></div>
        <div><dt>Sent</dt><dd>${escapeHTML(formatDateSeconds(r.created_at))}</dd></div>
      </dl>${birdNote}
      ${r.status === 'pending' ? `<div class="cs-actions"><button class="button primary" type="button" data-se-accept="${r.id}">Accept</button><button class="button secondary cs-danger" type="button" data-se-decline="${r.id}">Decline</button></div>
        <div class="cs-reject" data-se-decline-box="${r.id}" hidden><label class="field"><span>Reason (the sending club sees it)</span><input type="text" maxlength="300" data-se-reason placeholder="For example: not a member here this season"></label>
        <div class="cs-actions"><button class="button secondary cs-danger" type="button" data-se-decline-confirm="${r.id}">Decline</button><button class="button" type="button" data-se-decline-cancel="${r.id}">Cancel</button></div></div>`
      : `<p class="small cs-decided">${escapeHTML(text.replace(/^[✓✗] /, ''))}${r.decided_by ? ` by ${escapeHTML(r.decided_by)}` : ''}${r.decided_at ? ` · ${escapeHTML(formatDateSeconds(r.decided_at))}` : ''}${r.reason ? ` · ${escapeHTML(r.reason)}` : ''}${r.status === 'expired' ? ' · the race was released or closed before it was accepted' : ''}</p>`}
    </article>`;
  }

  function draw() {
    acceptAll.hidden = !(status === 'pending' && rows.length > 1);
    out.innerHTML = rows.length ? `<div class="cs-list">${rows.map(card).join('')}</div>`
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
    const box = id => out.querySelector(`[data-se-decline-box="${id}"]`);
    if (t.dataset.seAccept) decide([Number(t.dataset.seAccept)], true);
    else if (t.dataset.seDecline) { const b = box(t.dataset.seDecline); b.hidden = false; t.closest('.cs-actions').hidden = true; b.querySelector('[data-se-reason]').focus(); }
    else if (t.dataset.seDeclineCancel) { const b = box(t.dataset.seDeclineCancel); b.hidden = true; b.previousElementSibling.hidden = false; }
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
