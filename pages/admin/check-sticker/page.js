// Check sticker (club): birds a member saved with a code that matched no sticker of
// theirs (api/lib/check_sticker.php). Each shows the code the member sent next to the
// bird's real sticker; the club accepts it (a normal clocking in the results) or rejects
// it with a reason (the bird leaves the results and cannot be clocked again in that race).
import { supabase, escapeHTML, formatDateSeconds, number } from '../../../assets/js/shared.js';

const TABS = [['waiting', 'Waiting'], ['accepted', 'Accepted'], ['rejected', 'Rejected']];
const PILL = { waiting: ['is-check', '⚠ Waiting'], accepted: ['is-ok', '✓ Accepted'], rejected: ['is-dq', '✗ Rejected'] };

// The code sent, each digit marked where it differs from the sticker's scratch code.
function codeDiff(sent, real) {
  if (!real) return `<code class="cs-code">${escapeHTML(sent || '—')}</code>`;
  const a = String(sent || ''), b = String(real);
  const digits = [...a].map((ch, i) => ch === b[i] ? escapeHTML(ch) : `<mark>${escapeHTML(ch)}</mark>`).join('');
  return `<code class="cs-code">${digits || '—'}</code>`;
}

export async function render(view) {
  view.innerHTML = `<div class="split-heading"><div><h2>Check sticker</h2><p class="small">Birds a member saved with a sticker code that did not match. They show in the results with a <b>Check sticker</b> tag. Check the code against the bird's sticker, then accept it (a normal clocking) or reject it (the bird leaves the results).</p></div></div>
    <section class="panel check-sticker">
      <label class="check-sticker-allow"><input type="checkbox" data-cs-allow> <span><b>Allow Check sticker clocking</b><small>Members can save a code that did not match for one of their birds.</small></span></label>
      <div class="cs-bar">
        <div class="cs-tabs" role="tablist" aria-label="Show">${TABS.map(([k, l]) => `<button type="button" role="tab" class="cs-tab" data-cs-tab="${k}" aria-selected="${k === 'waiting'}">${l} <span class="count-pill" data-cs-count="${k}">0</span></button>`).join('')}</div>
        <label class="field cs-date"><span>Race date</span><input type="date" data-cs-date></label>
        <button class="button primary" type="button" data-cs-accept-all hidden>Accept all</button>
      </div>
      <div data-cs-out><p class="small">Loading…</p></div>
    </section>`;
  const out = view.querySelector('[data-cs-out]'), allow = view.querySelector('[data-cs-allow]'), dateBox = view.querySelector('[data-cs-date]'), acceptAll = view.querySelector('[data-cs-accept-all]');
  let status = 'waiting', rows = [], loading = 0;

  async function load() {
    const ticket = ++loading;
    const { data, error } = await supabase.rpc('admin_check_sticker_list', { p_status: status, p_date: dateBox.value || null });
    if (ticket !== loading) return;
    if (error) { out.innerHTML = `<div class="notice error" role="alert">${escapeHTML(error.message)}</div>`; return; }
    rows = data.rows || [];
    allow.checked = Boolean(data.allow);
    TABS.forEach(([k]) => { view.querySelector(`[data-cs-count="${k}"]`).textContent = String(data.counts?.[k] ?? 0); });
    draw();
  }

  function card(r) {
    const [cls, text] = PILL[r.status] || ['', r.status];
    const member = [r.member_no, r.member_name].filter(Boolean).join(' · ');
    const rank = r.rank ? `#${r.rank}` : '—';
    return `<article class="cs-card is-${escapeHTML(r.status)}" data-cs-row="${r.id}">
      <div class="cs-top"><div><b>${escapeHTML(r.pigeon_ring || '—')}</b><span>${escapeHTML(member || '—')}${r.loft_name ? ` · ${escapeHTML(r.loft_name)}` : ''}</span></div><span class="pc-pill ${cls}">${escapeHTML(text)}</span></div>
      <p class="cs-race">${escapeHTML(r.race_name)} · sent ${escapeHTML(formatDateSeconds(r.sent_at))}</p>
      <dl class="cs-compare">
        <div><dt>Code sent</dt><dd data-cs-sent>${codeDiff(r.code, r.scratch_code)}</dd></div>
        <div><dt>Bird's sticker</dt><dd>${r.scratch_code ? `<code class="cs-code">${escapeHTML(r.scratch_code)}</code>` : '<span class="small">No scratch code</span>'}<small>Barcode ${escapeHTML(r.barcode || '—')}</small></dd></div>
        <div><dt>Speed · Rank</dt><dd>${r.speed_m_per_min == null ? '—' : `${escapeHTML(number(r.speed_m_per_min))} m/min`}<small>${escapeHTML(rank)}</small></dd></div>
      </dl>
      ${r.status === 'waiting' ? `<div class="cs-actions"><button class="button primary" type="button" data-cs-accept="${r.id}">Accept</button><button class="button secondary cs-danger" type="button" data-cs-reject="${r.id}">Reject</button></div>
        <div class="cs-reject" data-cs-reject-box="${r.id}" hidden><label class="field"><span>Reason (the member sees it)</span><input type="text" maxlength="300" data-cs-reason placeholder="For example: the sticker on the bird has another code"></label>
        <div class="cs-actions"><button class="button secondary cs-danger" type="button" data-cs-reject-confirm="${r.id}">Reject this bird</button><button class="button" type="button" data-cs-reject-cancel="${r.id}">Cancel</button></div></div>`
      : `<p class="small cs-decided">${r.status === 'accepted' ? 'Accepted' : 'Rejected'}${r.decided_by ? ` by ${escapeHTML(r.decided_by)}` : ''}${r.decided_at ? ` · ${escapeHTML(formatDateSeconds(r.decided_at))}` : ''}${r.reason ? ` · ${escapeHTML(r.reason)}` : ''}</p>`}
    </article>`;
  }

  function draw() {
    acceptAll.hidden = !(status === 'waiting' && rows.length > 1);
    out.innerHTML = rows.length ? `<div class="cs-list">${rows.map(card).join('')}</div>`
      : `<div class="result-cards-empty" data-cs-empty><p><strong>${status === 'waiting' ? 'Nothing to check.' : `No ${status} birds${dateBox.value ? ' on this date' : ''}.`}</strong></p>${status === 'waiting' ? '<p class="small">When a member saves a clocking with Check sticker, it shows here.</p>' : ''}</div>`;
  }

  async function decide(ids, accept, reason = '') {
    const { error } = await supabase.rpc('admin_check_sticker_decide', { p_ids: ids, p_accept: accept, p_reason: reason });
    if (error) { out.insertAdjacentHTML('afterbegin', `<div class="notice error" role="alert">${escapeHTML(error.message)}</div>`); return; }
    window.dispatchEvent(new CustomEvent('avilonx:check-sticker-changed'));
    await load();
  }

  out.addEventListener('click', event => {
    const t = event.target.closest('button');
    if (!t) return;
    const box = id => out.querySelector(`[data-cs-reject-box="${id}"]`);
    if (t.dataset.csAccept) decide([Number(t.dataset.csAccept)], true);
    else if (t.dataset.csReject) { const b = box(t.dataset.csReject); b.hidden = false; t.closest('.cs-actions').hidden = true; b.querySelector('[data-cs-reason]').focus(); }
    else if (t.dataset.csRejectCancel) { const b = box(t.dataset.csRejectCancel); b.hidden = true; b.previousElementSibling.hidden = false; }
    else if (t.dataset.csRejectConfirm) {
      const input = box(t.dataset.csRejectConfirm).querySelector('[data-cs-reason]');
      if (!input.value.trim()) { input.focus(); input.setAttribute('aria-invalid', 'true'); return; }
      decide([Number(t.dataset.csRejectConfirm)], false, input.value.trim());
    }
  });
  acceptAll.onclick = () => { if (confirm(`Accept all ${rows.length} birds shown? Each becomes a normal clocking in the results.`)) decide(rows.map(r => r.id), true); };
  view.querySelectorAll('[data-cs-tab]').forEach(tab => tab.onclick = () => {
    status = tab.dataset.csTab;
    view.querySelectorAll('[data-cs-tab]').forEach(x => x.setAttribute('aria-selected', String(x === tab)));
    load();
  });
  dateBox.onchange = load;
  allow.onchange = async () => {
    const { error } = await supabase.rpc('admin_set_check_sticker', { p_on: allow.checked });
    if (error) { allow.checked = !allow.checked; out.insertAdjacentHTML('afterbegin', `<div class="notice error" role="alert">${escapeHTML(error.message)}</div>`); }
  };
  await load();
}
