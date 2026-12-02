// "AvilonX app for Android" box (member and club Settings): download the APK
// (latest GitHub release of this repository) and how to install it.
import { escapeHTML } from './shared.js';

export const APK_URL = 'https://github.com/JMacailao/Avilonx/releases/latest/download/AvilonX.apk';

// The address to type in the app: this website's own address (without /pages/…).
export function siteAddress(loc = location) {
  const base = loc.pathname.replace(/\/pages\/.*$/, '').replace(/\/(index\.html)?$/, '');
  return loc.host + base;
}

export function mountAppDownload(panel) {
  if (!panel) return;
  const android = /android/i.test(navigator.userAgent);
  panel.innerHTML = `<div class="panel-heading"><h3>AvilonX app for Android</h3></div>
    <p class="small">Clock with your phone's NFC or the sticker, see your history and results.${android ? '' : ' Open this page on your Android phone to install it.'}</p>
    <div class="form-actions"><a class="button primary" href="${APK_URL}" rel="noopener" data-app-download>Download AvilonX.apk</a></div>
    <ol class="app-install-steps small">
      <li>Tap <strong>Download AvilonX.apk</strong> on your Android phone.</li>
      <li>Open the downloaded file. If asked, allow installing apps from your browser.</li>
      <li>Open AvilonX and type the server address <strong>${escapeHTML(siteAddress())}</strong>, then your username and password.</li>
    </ol>`;
}
