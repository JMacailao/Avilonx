// Sticker scanning on the page itself (member Clocking → Sticker, club Clocking, Race entries):
// a camera box on top (tap to start; it reads the code, fills it in and stops by
// itself), the code line with SEND beside it, and the answer under it.
// Members: only what is inside the orange frame is read, and only a 6-digit
// scratch code is taken (other barcodes, such as the reference number, are skipped).
import { escapeHTML } from './shared.js';

const ZXING = 'https://cdn.jsdelivr.net/npm/@zxing/browser@0.1.5/+esm';

// The box, the code line with SEND, and the answer. name: the input's name.
// overlay: HTML laid over the camera box (member Clocking: the live race display).
export function scanBoxHtml({ name = 'barcode', id = 'scan-code', label = 'Scratch code', placeholder = 'Scan or type the code', attrs = '', maxlength = 120, overlay = '' } = {}) {
  return `${scanCameraHtml(overlay)}
    <div class="scan-send">
      <label class="scan-send-field"><span>${escapeHTML(label)}</span><input id="${escapeHTML(id)}" name="${escapeHTML(name)}" required maxlength="${Number(maxlength)}" autocomplete="off" autocorrect="off" spellcheck="false" placeholder="${escapeHTML(placeholder)}" ${attrs}></label>
      <button class="scan-send-button" type="submit" data-scan-send>SEND</button>
    </div>
    <div class="scan-result" data-scan-result hidden></div>`;
}

// The camera box alone (Race entries: the code goes into the form's own sticker field).
export function scanCameraHtml(overlay = '') {
  return `<div class="scan-box${overlay ? ' has-overlay' : ''}" data-scan-box>
      <button type="button" class="scan-box-start" data-scan-start aria-label="Start the camera to scan the sticker">
        <span class="scan-box-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M4 8V5h3M17 5h3v3M20 16v3h-3M7 19H4v-3M8 12h8M10 9v6M14 9v6"/></svg></span>
      </button>
      <video playsinline autoplay muted hidden data-scan-video aria-label="Camera preview"></video>
      <span class="scan-box-frame" aria-hidden="true"><i></i><i></i><i></i><i></i></span>
      <button type="button" class="scan-box-chip scan-box-stop" data-scan-stop hidden aria-label="Stop the camera">×</button>
      <button type="button" class="scan-box-chip scan-box-light" data-scan-light hidden aria-pressed="false">🔦 Light</button>
      <p class="scan-box-hint" data-scan-hint aria-live="polite">Tap to scan the sticker</p>${overlay}
    </div>`;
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

// The member's scratch code: exactly 6 digits, else null.
export const sixDigitCode = text => { const code = String(text ?? '').trim(); return /^[0-9]{6}$/.test(code) ? code : null; };

// The part of the video inside the orange frame, in video pixels (the video fills
// the box with object-fit: cover).
export function frameCrop({ boxWidth, boxHeight, videoWidth, videoHeight, frame }) {
  const scale = Math.max(boxWidth / videoWidth, boxHeight / videoHeight);
  const ox = (boxWidth - videoWidth * scale) / 2, oy = (boxHeight - videoHeight * scale) / 2;
  const x = Math.max(0, (frame.left - ox) / scale), y = Math.max(0, (frame.top - oy) / scale);
  return { x, y, width: Math.min(videoWidth - x, frame.width / scale), height: Math.min(videoHeight - y, frame.height / scale) };
}

// Starts the camera on tap; onCode(code) gets the code read. Returns stop().
// accept(text): the code to take, or null to skip it and keep scanning.
// frameOnly: read only what is inside the orange frame.
export function bindScanBox(root, { onCode, accept = text => String(text || '').trim() || null, frameOnly = false, skipped = 'Only the code is read. Aim the frame at it.' }) {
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
      // The flashlight button always shows while scanning; phones without a torch see it greyed out.
      light.hidden = false; light.disabled = !canLight;
      light.textContent = canLight ? '🔦 Light' : '🔦 No flashlight';
      light.title = canLight ? 'Turn the flashlight on or off' : 'This phone does not let the page use its flashlight';
      box.dataset.state = 'scanning'; say("Point the camera at the sticker's code");
      const { BrowserMultiFormatReader } = await import(ZXING);
      if (current !== session) return;
      const reader = new BrowserMultiFormatReader();
      const take = text => {
        if (current !== session) return;
        const code = accept(text);
        if (!code) { if (String(text || '').trim()) say(skipped); return; }
        off('Code read ✓ · Tap to scan again', 'read');
        onCode(code);
      };
      if (frameOnly && typeof reader.decodeFromCanvas === 'function') {
        // Only the part inside the frame is decoded, a few times a second.
        const frameBox = box.querySelector('.scan-box-frame'), canvas = document.createElement('canvas'), context = canvas.getContext('2d', { willReadFrequently: true });
        const timer = setInterval(() => {
          if (current !== session || !video.videoWidth) return;
          const outer = box.getBoundingClientRect(), inner = frameBox.getBoundingClientRect();
          const crop = frameCrop({ boxWidth: outer.width, boxHeight: outer.height, videoWidth: video.videoWidth, videoHeight: video.videoHeight,
            frame: { left: inner.left - outer.left, top: inner.top - outer.top, width: inner.width, height: inner.height } });
          if (crop.width < 8 || crop.height < 8) return;
          canvas.width = Math.round(crop.width); canvas.height = Math.round(crop.height);
          context.drawImage(video, crop.x, crop.y, crop.width, crop.height, 0, 0, canvas.width, canvas.height);
          let result = null;
          try { result = reader.decodeFromCanvas(canvas); } catch { /* nothing in the frame yet */ }
          if (result) take(result.getText());
        }, 200);
        controls = { stop: () => clearInterval(timer) };
      } else {
        controls = await reader.decodeFromStream(stream, video, result => { if (result) take(result.getText?.()); });
      }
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

// One scan in several clubs: the other races clocked, and those that were not (and why).
export function scanMoreLines(data) {
  return [...(data?.also_clocked || []).map(c => `Also clocked in ${c.race} (${c.club_name})`),
    ...(data?.not_clocked || []).map(c => `Not clocked in ${c.race} (${c.club_name}): ${c.reason}`)];
}

// The answer under SEND. status: accepted (green), duplicate (blue), anything else (red).
export function showScanResult(root, { status, title, detail = '', receipt = null, more = [] } = {}) {
  const box = root.querySelector('[data-scan-result]');
  if (!box) return;
  if (!status) { box.hidden = true; box.innerHTML = ''; return; }
  // saved: kept on this device with no signal (offline-queue.js), not clocked yet.
  const kind = status === 'accepted' ? 'is-ok' : status === 'duplicate' ? 'is-info' : status === 'saved' ? 'is-saved' : 'is-bad';
  const icon = status === 'accepted' ? '✓' : status === 'duplicate' ? 'ℹ' : status === 'saved' ? '↑' : '✕';
  box.className = `scan-result ${kind}`;
  box.innerHTML = `<span class="scan-result-icon" aria-hidden="true">${icon}</span><div><strong>${escapeHTML(title)}</strong>${detail ? `<p>${escapeHTML(detail)}</p>` : ''}${more.length ? `<ul class="scan-more" data-scan-more>${more.map(line => `<li>${escapeHTML(line)}</li>`).join('')}</ul>` : ''}${receipt ? '<button type="button" class="text-button" data-scan-receipt>See receipt</button>' : ''}</div>`;
  box.setAttribute('role', status === 'accepted' || status === 'duplicate' || status === 'saved' ? 'status' : 'alert');
  box.hidden = false;
  if (receipt) box.querySelector('[data-scan-receipt]').onclick = receipt;
}

// USB (wired) barcode scanners type like a keyboard: the code very fast, then
// Enter (or Tab, or nothing). This tells that burst apart from someone typing
// (a person is far slower), wherever the focus is, and hands the code over.
// claim(code, element): true to take it (the characters are then taken out of
// the field they landed in, and the Enter does not submit the form).
// onCode(code, element) gets it. Returns stop().
export const SCANNER_GAP_MS = 45;
export function isScannerBurst(times, maxGapMs = SCANNER_GAP_MS) {
  if (times.length < 4) return false;
  const gaps = times.slice(1).map((t, i) => t - times[i]);
  return gaps.every(gap => gap <= maxGapMs * 2) && gaps.reduce((a, b) => a + b, 0) / gaps.length <= maxGapMs;
}
export function listenForBarcodeScanner({ claim, onCode, maxGapMs = SCANNER_GAP_MS }) {
  let buffer = '', times = [], start = null, idle = null;
  const reset = () => { buffer = ''; times = []; start = null; clearTimeout(idle); };
  const take = event => {
    const code = buffer.trim(), from = start, fast = isScannerBurst(times, maxGapMs);
    reset();
    if (!code || !fast || !claim(code, from?.el)) return false;
    // The scanner's characters landed in a field: put the field back as it was.
    if (from?.el && 'value' in from.el && from.el.value !== from.value) from.el.value = from.value;
    if (event) { event.preventDefault(); event.stopImmediatePropagation(); }
    onCode(code, from?.el || null);
    return true;
  };
  const onKey = event => {
    if (event.ctrlKey || event.metaKey || event.altKey) return;
    const now = performance.now();
    if (times.length && now - times[times.length - 1] > maxGapMs * 3) reset();
    if (event.key === 'Enter' || event.key === 'Tab') { if (buffer) take(event); return; }
    if (event.key.length !== 1 || !/[0-9A-Za-z-]/.test(event.key)) { reset(); return; }
    if (!buffer) { const el = document.activeElement; start = { el, value: el && 'value' in el ? el.value : null }; }
    buffer += event.key; times.push(now);
    // A scanner set to send no Enter: the burst simply stops.
    clearTimeout(idle);
    idle = setTimeout(() => { if (buffer.length >= 6) take(null); else reset(); }, Math.max(150, maxGapMs * 4));
  };
  // Window, capture: ahead of the RFID reader listener (document) and the form.
  window.addEventListener('keydown', onKey, true);
  return () => { reset(); window.removeEventListener('keydown', onKey, true); };
}
