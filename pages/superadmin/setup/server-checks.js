// Super Admin → Setup → Server checks: secret key, HTTPS, email, the every-minute
// job, the nightly backup (with "Back up now"). From api/lib/ops.php.
import { supabase, escapeHTML, message } from '../../../assets/js/shared.js';

export async function mountServerChecks(panel) {
  if (!panel) return;
  const draw = async () => {
    const { data, error } = await supabase.rpc('superadmin_server_checks');
    if (error) { panel.innerHTML = `<h3>Server checks</h3><p class="notice error">${escapeHTML(error.message)}</p>`; return; }
    const bad = data.filter(c => !c.ok).length;
    panel.innerHTML = `<div class="panel-heading"><h3>Server checks</h3><button class="button secondary" type="button" data-backup-now>Back up now</button></div>
      <p class="setup-summary ${bad ? 'is-bad' : 'is-ok'}">${bad ? `${bad} thing${bad === 1 ? '' : 's'} to fix on the server.` : 'The server is set up safely.'}</p>
      <ul class="setup-list">${data.map(c => `<li class="${c.ok ? 'is-ok' : 'is-bad'}"><span class="setup-mark" aria-hidden="true">${c.ok ? '✓' : '✕'}</span><div><strong>${escapeHTML(c.title)}</strong>${c.detail ? `<span class="small"> · ${escapeHTML(c.detail)}</span>` : ''}${c.ok ? '' : `<p class="small">${escapeHTML(c.fix)}</p>`}</div></li>`).join('')}</ul>`;
    panel.querySelector('[data-backup-now]').onclick = async event => {
      const button = event.currentTarget; button.disabled = true; button.textContent = 'Backing up…';
      const { data: done, error: backupError } = await supabase.rpc('superadmin_run_backup');
      button.disabled = false; button.textContent = 'Back up now';
      if (backupError) { message(backupError.message, 'error'); return; }
      message(`Backup made: ${done.database}${done.files ? ` and ${done.files}` : ''}.`, 'success'); draw();
    };
  };
  await draw();
}
