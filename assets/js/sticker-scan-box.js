// Sticker scanning on the page itself (member Clocking → Sticker, club Clocking):
// a camera box on top (tap to start; it reads the code, fills it in and stops by
// itself), the code line with SEND beside it, and the answer under it.
import { escapeHTML } from './shared.js';

const ZXING = 'https://cdn.jsdelivr.net/npm/@zxing/browser@0.1.5/+esm';

// The box, the code line with SEND, and the answer. name: the input's name.
export function scanBoxHtml({ name = 'barcode', id = 'scan-code', label = 'Scratch code', placeholder = 'Scan or type the code', attrs = '' } = {}) {
  return `<div class="scan-box" data-scan-box>
      <button type="button" class="scan-box-start" data-scan-start aria-label="Start the camera to scan the sticker">
        <span class="scan-box-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M4 8V5h3M17 5h3v3M20 16v3h-3M7 19H4v-3M8 12h8M10 9v6M14 9v6"/></svg></span>
      </button>
      <video playsinline autoplay muted hidden data-scan-video aria-label="Camera preview"></video>
      <span class="scan-box-frame" aria-hidden="true"><i></i><i></i><i></i><i></i></span>
      <button type="button" class="scan-box-chip scan-box-stop" data-scan-stop hidden aria-label="Stop the camera">×</button>
      <button type="button" class="scan-box-chip scan-box-light" data-scan-light hidden aria-pressed="false">🔦 Light</button>
      <p class="scan-box-hint" data-scan-hint aria-live="polite">Tap to scan the sticker</p>
    </div>
    <div class="scan-send">
      <label class="scan-send-field"><span>${escapeHTML(label)}</span><input id="${escapeHTML(id)}" name="${escapeHTML(name)}" required maxlength="120" autocomplete="off" autocorrect="off" spellcheck="false" placeholder="${escapeHTML(placeholder)}" ${attrs}></label>
      <button class="scan-send-button" type="submit" data-scan-send>SEND</button>
    </div>
    <div class="scan-result" data-scan-result hidden></div>`;
}

const cameraMessage = error => {
  if (!window.isSecureContext) return 'The camera needs the HTTPS address of this site. Type the code instead.';
  if (!navigator.mediaDevices?.getUserMedia) return 'This browser cannot use the camera. Type the code instead.';
  if (error?.name === 'NotAllowedError' || error?.name === 'PermissionDeniedError') return 'Camera blocked. Allow the camera in the browser settings, then tap again.';
  if (error?.name === 'NotFoundError' || error?.name === 'DevicesNotFoundError') return 'No camera found on this device.';
  if (error?.name === 'NotReadableError' || error?.name === 'TrackStartError') return 'The camera is busy in another app. Close it and tap again.';
  if (error instanceof TypeError) return 'The scanner could not load. Check the internet connection.';
  return 'Could not start the camera. Tap to try again, or type the code.';
};

// Starts the camera on tap; onCode(code) gets the code read. Returns stop().
export function bindScanBox(root, { onCode }) {
  const box = root.querySelector('[data-scan-box]');
  if (!box) return () => {};
  const video = box.querySelector('[data-scan-video]'), start = box.querySelector('[data-scan-start]'), hint = box.querySelector('[data-scan-hint]');
  const stopButton = box.querySelector('[data-scan-stop]'), light = box.querySelector('[data-scan-light]');
  let stream = null, controls = null, session = 0, torch = false;
  const say = text => { hint.textContent = text; };
  const off = (text, state = '') => {
    session++; controls?.stop(); controls = null;
    stream?.getTracks().forEach(track => track.stop()); stream = null;
    video.pause(); video.srcObject = null; video.hidden = true;
    start.hidden = false; stopButton.hidden = true; light.hidden = true; torch = false; light.setAttribute('aria-pressed', 'false');
    box.dataset.state = state; say(text);
  };
  start.onclick = async () => {
    if (!window.isSecureContext || !navigator.mediaDevices?.getUserMedia) { say(cameraMessage()); return; }
    const current = ++session;
    box.dataset.state = 'starting'; say('Starting the camera…');
    try {
      stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: { ideal: 'environment' }, width: { ideal: 1280 }, height: { ideal: 720 } }, audio: false });
      if (current !== session) { stream.getTracks().forEach(track => track.stop()); return; }
      video.srcObject = stream; video.hidden = false; start.hidden = true; stopButton.hidden = false; video.play().catch(() => {});
      let canLight = false;
      try { canLight = Boolean(stream.getVideoTracks()[0]?.getCapabilities?.().torch); } catch { /* no torch info */ }
      light.hidden = !canLight;
      box.dataset.state = 'scanning'; say("Point the camera at the sticker's code");
      const { BrowserMultiFormatReader } = await import(ZXING);
      if (current !== session) return;
      controls = await new BrowserMultiFormatReader().decodeFromStream(stream, video, result => {
        const code = String(result?.getText?.() || '').trim();
        if (!code || current !== session) return;
        off('Code read ✓ · Tap to scan again', 'read');
        onCode(code);
      });
      if (current !== session) controls?.stop();
    } catch (error) {
      if (current !== session) return;
      off(cameraMessage(error), 'error');
      console.warn('Sticker camera could not start:', error);
    }
  };
  stopButton.onclick = () => off('Tap to scan the sticker');
  light.onclick = async () => {
    const track = stream?.getVideoTracks()[0];
    if (!track) return;
    try { await track.applyConstraints({ advanced: [{ torch: !torch }] }); torch = !torch; light.setAttribute('aria-pressed', String(torch)); light.classList.toggle('is-on', torch); }
    catch { say('The light cannot be turned on with this camera.'); }
  };
  const hidden = () => { if (document.hidden && stream) off('Tap to scan the sticker'); };
  document.addEventListener('visibilitychange', hidden);
  window.addEventListener('pagehide', hidden);
  return () => { document.removeEventListener('visibilitychange', hidden); window.removeEventListener('pagehide', hidden); off('Tap to scan the sticker'); };
}

// The answer under SEND. status: accepted (green), duplicate (blue), anything else (red).
export function showScanResult(root, { status, title, detail = '', receipt = null } = {}) {
  const box = root.querySelector('[data-scan-result]');
  if (!box) return;
  if (!status) { box.hidden = true; box.innerHTML = ''; return; }
  const kind = status === 'accepted' ? 'is-ok' : status === 'duplicate' ? 'is-info' : 'is-bad';
  const icon = status === 'accepted' ? '✓' : status === 'duplicate' ? 'ℹ' : '✕';
  box.className = `scan-result ${kind}`;
  box.innerHTML = `<span class="scan-result-icon" aria-hidden="true">${icon}</span><div><strong>${escapeHTML(title)}</strong>${detail ? `<p>${escapeHTML(detail)}</p>` : ''}${receipt ? '<button type="button" class="text-button" data-scan-receipt>See receipt</button>' : ''}</div>`;
  box.setAttribute('role', status === 'accepted' || status === 'duplicate' ? 'status' : 'alert');
  box.hidden = false;
  if (receipt) box.querySelector('[data-scan-receipt]').onclick = receipt;
}
