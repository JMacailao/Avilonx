import './error-report.js';
// Home page (index.html): the English / Tagalog switch, today's races in the hero and the demo video.
// The club request form is sent by assets/system.js (form.form with data-endpoint: Formspree).
// Loaded before system.js and motion.js, so the page is translated before the hero's entrance runs.
import { SUPABASE_URL, SUPABASE_KEY } from './config.js';

const rpc = async (name, args = {}) => {
  const response = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${name}`, {
    method: 'POST',
    headers: { apikey: SUPABASE_KEY, Authorization: `Bearer ${SUPABASE_KEY}`, 'Content-Type': 'application/json' },
    body: JSON.stringify(args),
  });
  const data = await response.json().catch(() => null);
  if (!response.ok) throw new Error(data?.message || `Request failed (${response.status})`);
  return data;
};

// ---- English / Tagalog (same choice as inside the app) --------------------------------
const KEY = 'avilonx.lang';
const getLang = () => { try { return localStorage.getItem(KEY) === 'tl' ? 'tl' : 'en'; } catch { return 'en'; } };
export const TL = {
  // nav and footer
  'Product': 'Produkto', 'Clocking': 'Clocking', 'App': 'App', 'Questions': 'Mga tanong', 'Sign in': 'Mag-sign in',
  'Request a club account': 'Humingi ng account ng club', 'Skip to content': 'Lumaktaw sa nilalaman',
  'Race day': 'Araw ng karera', 'Live board': 'Live na board', 'Arrivals ranked as they land': 'Nakaranggo ang dating habang lumalapag',
  'Race entries': 'Race entries', 'Birds entered by ring or sticker': 'Ibong ipinasok ayon sa singsing o sticker',
  'Results': 'Resulta', 'Excel, PDF and a public page': 'Excel, PDF at pampublikong pahina',
  'Loft readers': 'Reader sa loft', 'Wi-Fi and USB RFID readers': 'Wi-Fi at USB na RFID reader',
  'Phone NFC': 'NFC ng telepono', "The Android app reads the ring": 'Binabasa ng Android app ang singsing',
  'Sticker codes': 'Sticker code', 'Scratch codes on any phone': 'Scratch code sa kahit anong telepono',
  'USB sticker scanner': 'USB na sticker scanner', 'Scan stickers into Race entries': 'I-scan ang sticker papunta sa Race entries',
  'Android app': 'Android app', 'Contact': 'Kontak', 'Club races, timed by the server.': 'Karera ng club, oras mula sa server.',
  // hero
  'Race clocking for pigeon racing clubs': 'Race clocking para sa mga pigeon racing club',
  "Every arrival takes the server's time, from a loft reader, a phone's NFC or a sticker code. Results rank by m/min in the Android app or any browser.":
    'Oras ng server ang kinukuha ng bawat dating, mula sa loft reader, NFC ng telepono o sticker code. Nakaranggo ang resulta ayon sa m/min sa Android app o kahit anong browser.',
  'See race results': 'Tingnan ang resulta',
  'Clocks at the loft with no signal and sends once back online.': 'Nakakapag-clock sa loft kahit walang signal at ipinapadala pagbalik ng internet.',
  // race day
  "Race day, live on the club's big screen": 'Araw ng karera, live sa malaking screen ng club',
  'Arrivals rank by speed the moment a bird is clocked. Open one to see its distance from the release point, its flight time and whether it was shown at the club.':
    'Nakaranggo ayon sa bilis ang dating sa sandaling ma-clock ang ibon. Buksan ang isa para makita ang layo mula sa release point, tagal ng lipad at kung naipakita na sa club.',
  "See today's results": 'Tingnan ang resulta ngayon',
  // clocking
  'Clock arrivals four ways.': 'Apat na paraan ng pag-clock.', "Each one takes the server's time.": 'Oras ng server ang kinukuha ng bawat isa.',
  'RFID clocking at the loft': 'RFID na clocking sa loft',
  'A Wi-Fi or USB reader at the loft clocks the bird as it lands. Nobody types a thing.': 'Kinaka-clock ng Wi-Fi o USB reader sa loft ang ibon pagkalapag. Walang kailangang i-type.',
  'NFC clocking on Android phones': 'NFC na clocking sa Android phone',
  "The Android app reads the ring's tag by NFC and shows the flight time and speed on the spot.": 'Binabasa ng Android app ang tag ng singsing gamit ang NFC at agad ipinapakita ang tagal ng lipad at bilis.',
  'Race sticker codes': 'Code ng race sticker',
  "Clubs without readers clock with the race sticker's scratch code on any phone. A code that does not match is kept for the club to review.":
    'Ang club na walang reader ay nagki-clock gamit ang scratch code ng sticker sa kahit anong telepono. Ang code na hindi tugma ay itinatabi para suriin ng club.',
  'Offline clocking at the loft': 'Offline na clocking sa loft',
  'No signal at the loft? The app keeps the scan with its time and sends it once the phone is back online.': 'Walang signal sa loft? Itinatabi ng app ang scan kasama ang oras nito at ipinapadala pagbalik ng internet.',
  // questions
  'What club officers ask before their first race on AvilonX.': 'Ang itinatanong ng mga opisyal ng club bago ang unang karera sa AvilonX.',
  'Ask us about your club': 'Magtanong tungkol sa club mo',
  "Can a member set their phone's clock ahead of a race?": 'Puwede bang iabante ng miyembro ang oras ng telepono bago ang karera?',
  "It changes nothing. An online clocking takes the server's time when it arrives.": 'Walang epekto. Oras ng server ang kinukuha ng online na clocking pagdating nito.',
  'What if the loft has no signal on race day?': 'Paano kung walang signal sa loft sa araw ng karera?',
  "The app keeps the scan with the time it was made, within the club's limits, and marks it Offline when it is sent.": 'Itinatabi ng app ang scan kasama ang oras nito, ayon sa limitasyon ng club, at minamarkahang Offline pagkapadala.',
  'Does our club need RFID readers?': 'Kailangan ba ng club namin ng RFID reader?',
  'No. Clubs without readers clock with race sticker codes on any phone.': 'Hindi. Ang club na walang reader ay nagki-clock gamit ang sticker code sa kahit anong telepono.',
  'Can anyone see the race results?': 'Makikita ba ng lahat ang resulta ng karera?',
  'Yes. Released results are public by race, with no sign-in.': 'Oo. Pampubliko ang inilabas na resulta ayon sa karera, kahit hindi naka-sign in.',
  'Can a bird race for two clubs?': 'Puwede bang lumaban ang ibon sa dalawang club?',
  'Yes. Tick Also join when entering it, and the other club accepts the entry.': 'Oo. I-tick ang Also join sa pag-enter, at tatanggapin ito ng kabilang club.',
  'Which phones can clock a pigeon?': 'Aling telepono ang puwedeng mag-clock ng kalapati?',
  'The Android app clocks by NFC. Any other phone uses the site in its browser.': 'Nagki-clock ang Android app gamit ang NFC. Ang ibang telepono ay gumagamit ng site sa browser.',
  // steps
  "The club's race work in 3 steps": 'Ang trabaho ng club sa karera sa 3 hakbang',
  'Schedule the race': 'I-iskedyul ang karera', 'Set the release point and time. Distances to every loft come from GPS.': 'Itakda ang release point at oras. Mula sa GPS ang layo sa bawat loft.',
  'Enter the race birds': 'Ipasok ang mga ibong kasali', 'Enter each bonded bird by its RFID tag or sticker, or scan stickers with a USB scanner.': 'Ipasok ang bawat na-bond na ibon gamit ang RFID tag o sticker, o i-scan ang sticker gamit ang USB scanner.',
  'Publish the race results': 'Ilabas ang resulta ng karera', 'Rank by speed, export to Excel or PDF, and release them to the public page.': 'I-ranggo ayon sa bilis, i-export sa Excel o PDF, at ilabas sa pampublikong pahina.',
  // app
  'Clock from the loft with the Android app': 'Mag-clock mula sa loft gamit ang Android app',
  'Members clock by NFC or sticker code, even with no signal, and see their history and results. Other phones open the site in the browser.':
    'Nagki-clock ang miyembro gamit ang NFC o sticker code, kahit walang signal, at nakikita ang kasaysayan at resulta. Sa ibang telepono, buksan ang site sa browser.',
  'Tap Download the Android app on your phone.': 'I-tap ang I-download ang Android app sa telepono mo.',
  'Open AvilonX.apk and allow installs from your browser if asked.': 'Buksan ang AvilonX.apk at payagan ang pag-install mula sa browser kung tanungin.',
  'Sign in with the username and password from your club.': 'Mag-sign in gamit ang username at password mula sa club mo.',
  'Download the Android app': 'I-download ang Android app',
  // request
  'Tell us about your club. We contact you to set up the club account, your members and the race points.': 'Sabihin sa amin ang tungkol sa club mo. Kokontakin ka namin para i-set up ang account ng club, mga miyembro at race point.',
  'Your own club account and logo': 'Sariling account at logo ng club', 'Help setting up members and lofts': 'Tulong sa pag-set up ng miyembro at loft',
  'Club logo on results and stickers': 'Logo ng club sa resulta at sticker', ', each loft on GPS': ', bawat loft ay nasa GPS', 'with distances': 'may layo', 'Sticker codes, no readers needed': 'Sticker code, walang reader na kailangan',
  'Your name': 'Pangalan mo', 'Club name': 'Pangalan ng club', 'Mobile number': 'Numero ng mobile', 'Email (optional)': 'Email (opsyonal)',
  'Members and race points (optional)': 'Mga miyembro at race point (opsyonal)',
  'Write your name.': 'Isulat ang pangalan mo.', "Write your club's name.": 'Isulat ang pangalan ng club.',
  'Write a mobile number we can call or text.': 'Isulat ang numerong puwede naming tawagan o i-text.', 'Write an email address with an @.': 'Isulat ang email na may @.',
  'Sending': 'Ipinapadala', 'Your club account request is in. We will contact you soon.': 'Natanggap na ang hiling mo. Kokontakin ka namin sa lalong madaling panahon.',
  'Not sent: the connection failed. Your words are still here; try again.': 'Hindi naipadala: pumalya ang koneksyon. Nandito pa ang isinulat mo; subukan ulit.',
  // close
  "Put your club's next race on AvilonX": 'Ilagay sa AvilonX ang susunod na karera ng club mo',
  'We contact you to set up the club, its members and its lofts.': 'Kokontakin ka namin para i-set up ang club, mga miyembro at loft.',
  // today
  'Racing today': 'May karera ngayon', 'birds clocked': 'ibong na-clock',
};
const tl = text => (getLang() === 'tl' && Object.hasOwn(TL, text) ? TL[text] : text);
function translate(root) {
  if (getLang() !== 'tl') return;
  const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
  for (let node = walker.nextNode(); node; node = walker.nextNode()) {
    const text = node.nodeValue.trim();
    if (text && Object.hasOwn(TL, text) && !node.parentElement.closest('[data-no-translate],script,style')) node.nodeValue = node.nodeValue.replace(text, TL[text]);
  }
  root.querySelectorAll('[data-sending],[data-sent],[data-failed]').forEach(el => {
    for (const key of ['sending', 'sent', 'failed']) if (el.dataset[key] && Object.hasOwn(TL, el.dataset[key])) el.dataset[key] = TL[el.dataset[key]];
  });
}
document.documentElement.lang = getLang() === 'tl' ? 'tl' : 'en';
translate(document.body);
document.querySelectorAll('[data-lang-toggle]').forEach(button => {
  const other = getLang() === 'tl' ? 'en' : 'tl';
  button.textContent = other === 'tl' ? 'Tagalog' : 'English';
  button.setAttribute('aria-label', other === 'tl' ? 'Basahin sa Tagalog' : 'Read in English');
  button.lang = other === 'tl' ? 'tl' : 'en';
  button.addEventListener('click', () => {
    try { localStorage.setItem(KEY, other); } catch { /* storage unavailable */ }
    location.reload();
  });
});

// ---- Racing today: one line under the hero's buttons -----------------------------------
const todayLine = document.querySelector('[data-today-line]');
if (todayLine) {
  rpc('public_races_today').then(races => {
    if (!Array.isArray(races) || !races.length) return;
    const clocked = races.reduce((sum, r) => sum + Number(r.clocked || 0), 0);
    const entries = races.reduce((sum, r) => sum + Number(r.entries || 0), 0);
    const names = races.slice(0, 2).map(r => r.race_name).join(', ') + (races.length > 2 ? ` +${races.length - 2}` : '');
    todayLine.textContent = `${tl('Racing today')}: ${names} · ${clocked.toLocaleString('en-PH')}/${entries.toLocaleString('en-PH')} ${tl('birds clocked')}`;
  }).catch(error => console.warn('Racing today unavailable:', error));
}

// ---- Demo video: plays while on screen (not with reduced motion); can be paused -------
const video = document.querySelector('[data-demo]'), toggle = document.querySelector('[data-demo-toggle]');
if (video && toggle) {
  const PLAY = '<svg viewBox="0 0 14 14" aria-hidden="true"><path d="M4 2.5v9l7.5-4.5z"/></svg>';
  const PAUSE = '<svg viewBox="0 0 14 14" aria-hidden="true"><rect x="3" y="2" width="3" height="10" rx="1"/><rect x="8" y="2" width="3" height="10" rx="1"/></svg>';
  let userPaused = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const sync = () => { toggle.innerHTML = video.paused ? PLAY : PAUSE; toggle.setAttribute('aria-label', video.paused ? 'Play the demo' : 'Pause the demo'); };
  video.addEventListener('play', sync); video.addEventListener('pause', sync); sync();
  toggle.addEventListener('click', () => { userPaused = !video.paused; if (video.paused) video.play().catch(() => {}); else video.pause(); });
  new IntersectionObserver(([entry]) => {
    if (entry.isIntersecting && !userPaused) video.play().catch(() => {});
    else if (!entry.isIntersecting) video.pause();
  }, { threshold: 0.4 }).observe(video);
}
