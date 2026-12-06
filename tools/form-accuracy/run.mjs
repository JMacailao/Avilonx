// How well the Scan race sheet reads handwriting, measured on loading forms.
//
//   node tools/form-accuracy/run.mjs                 test forms filled with MNIST digits (scan and phone photo)
//   node tools/form-accuracy/run.mjs --forms 8       more test forms (15 rows each)
//   node tools/form-accuracy/run.mjs photos <folder> your own photos, with <folder>/answers.json
//
// answers.json for real photos (box counts only if the form has no form code):
//   {"settings":{"memberBoxes":5,"prefixBoxes":6,"numberBoxes":8},
//    "members":["00012","00013", ...],             optional: the club's member IDs (for matching)
//    "photos":{"IMG_1.jpg":[{"row":1,"member":"00012","ring":"12345678"}, ...]}}
// Only the digit boxes are scored (ring letters are read by Tesseract and left out).
// Scores: each box, each row as read, and each row after matching to the members.
// Run it before and after a change (a new digit-model.js) to see the difference.
// Needs Node 18+, Playwright with Chromium, and for test forms the MNIST files
// (cd tools/digit-model && bash get-data.sh).
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const args = process.argv.slice(2);
const opt = (name, fallback) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : fallback; };

// The website's files, served to the browser (modules need http).
const TYPES = { '.js': 'text/javascript', '.html': 'text/html', '.json': 'application/json', '.css': 'text/css', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg' };
const server = http.createServer((req, res) => {
  const file = path.join(ROOT, decodeURIComponent(new URL(req.url, 'http://x').pathname));
  if (!file.startsWith(ROOT) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { 'Content-Type': TYPES[path.extname(file).toLowerCase()] || 'application/octet-stream' }); fs.createReadStream(file).pipe(res);
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const BASE = `http://127.0.0.1:${server.address().port}`;

const browser = await chromium.launch();
const context = await browser.newContext({ deviceScaleFactor: 2 });
await context.route(/^https?:\/\/(?!127\.0\.0\.1)/, route => route.abort());   // no internet needed
const harness = await context.newPage();
harness.on('pageerror', error => console.error('page error:', error.message));
await harness.goto(`${BASE}/tools/form-accuracy/harness.html`);
await harness.waitForFunction(() => window.harnessReady === true, null, { timeout: 20000 });

const pct = (a, b) => b ? `${(100 * a / b).toFixed(1)}%` : '—';
function score(label, results) {
  let boxes = 0, right = 0, sure = 0, sureRight = 0, rows = 0, memberRaw = 0, ringRaw = 0, memberMatch = 0, ringMatch = 0, missed = 0;
  const wrong = new Map();
  for (const { truth, read } of results) {
    for (const t of truth) {
      rows++;
      const r = read.find(item => item.row === t.row);
      if (!r) { missed++; continue; }
      for (const [want, got] of [[t.member, r.memberDigits], [t.ring, r.ringDigits]]) {
        [...want].forEach((digit, i) => {
          boxes++; const g = got[i];
          if (g && String(g.digit) === digit) right++; else { const key = `${digit}→${g ? g.digit : 'none'}`; wrong.set(key, (wrong.get(key) || 0) + 1); }
          if (g && g.confidence >= .8) { sure++; if (String(g.digit) === digit) sureRight++; }
        });
      }
      memberRaw += r.member === t.member; ringRaw += r.ring === t.ring;
      memberMatch += r.memberMatched === t.member; ringMatch += r.ringMatched === t.ring;
    }
  }
  console.log(`\n${label}`);
  console.log(`  boxes:  ${pct(right, boxes)} right (${right}/${boxes}); when sure (>=80%): ${pct(sureRight, sure)} right on ${pct(sure, boxes)} of boxes`);
  console.log(`  rows as read:      member ID ${pct(memberRaw, rows)}, ring ${pct(ringRaw, rows)}${missed ? ` · ${missed} rows not found` : ''}`);
  console.log(`  rows after match:  member ID ${pct(memberMatch, rows)}, ring ${pct(ringMatch, rows)} (rings from earlier races)`);
  const top = [...wrong].sort((a, b) => b[1] - a[1]).slice(0, 6);
  if (top.length) console.log(`  most common mistakes: ${top.map(([k, n]) => `${k} ×${n}`).join(', ')}`);
}

if (args[0] === 'photos') {
  // ---- Real photos with typed answers ------------------------------------------------
  const folder = path.resolve(args[1] || '.'), answers = JSON.parse(fs.readFileSync(path.join(folder, 'answers.json'), 'utf8'));
  const members = (answers.members || []).map((no, i) => ({ id: i + 1, member_no: String(no) }));
  const results = [];
  for (const [name, truth] of Object.entries(answers.photos || {})) {
    const file = path.join(folder, name), type = TYPES[path.extname(name).toLowerCase()] || 'image/jpeg';
    const url = `data:${type};base64,${fs.readFileSync(file).toString('base64')}`;
    const read = await harness.evaluate(([u, o]) => window.readForm(u, o), [url, { settings: answers.settings || {}, members }]);
    if (read.error) { console.log(`${name}: ${read.error}`); continue; }
    console.log(`${name}: ${read.rows.length} rows found, sharpness ${read.sharpness.toFixed(3)}${read.sharpness < .1 ? ' (blurry)' : ''}`);
    results.push({ truth: truth.map(t => ({ row: Number(t.row), member: String(t.member || ''), ring: String(t.ring || '').replace(/\D/g, '') })), read: read.rows });
  }
  score(`Your photos (${results.length})`, results);
} else {
  // ---- Test forms filled with MNIST digits ---------------------------------------------
  const data = path.join(ROOT, 'tools/digit-model/data');
  const gz = f => zlib.gunzipSync(fs.readFileSync(path.join(data, f)));
  let images, labels;
  try { images = gz('t10k-images-idx3-ubyte.gz').subarray(16); labels = gz('t10k-labels-idx1-ubyte.gz').subarray(8); }
  catch { console.error('MNIST test digits are missing: cd tools/digit-model && bash get-data.sh'); process.exit(1); }
  const byDigit = Array.from({ length: 10 }, () => []);
  for (let i = 0; i < labels.length; i++) byDigit[labels[i]].push(i);
  let seed = Number(opt('--seed', 11));
  const random = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
  const pick = digit => { const list = byDigit[Number(digit)], i = list[Math.floor(random() * list.length)]; return Array.from(images.subarray(i * 784, i * 784 + 784)); };
  const digits = n => Array.from({ length: n }, () => String(Math.floor(random() * 10))).join('');
  const settings = { memberBoxes: 5, prefixBoxes: 0, numberBoxes: 8 }, forms = Number(opt('--forms', 4));
  const scans = [], photos = [];
  const memberList = [], pastRings = [];
  for (let f = 0; f < forms; f++) {
    const truth = Array.from({ length: 15 }, (_, i) => ({ row: i + 1, member: digits(5), ring: digits(8) }));
    truth.forEach(t => { const id = memberList.length + 1; memberList.push({ id, member_no: t.member }); pastRings.push({ member_id: id, ring: t.ring }, { member_id: id, ring: digits(8) }, { member_id: id, ring: digits(8) }); });
    const html = await harness.evaluate(spec => window.makeForm(spec), { settings, paper: 'a4', seed: 100 + f, rows: truth.map(t => ({ member: [...t.member].map(pick), ring: [...t.ring].map(pick) })) });
    const printed = await context.newPage();
    await printed.setContent(html); await printed.waitForTimeout(200);
    const png = await printed.locator('section.page').first().screenshot({ type: 'png' }); await printed.close();
    const scan = `data:image/png;base64,${png.toString('base64')}`;
    if (f === 0) fs.writeFileSync(path.join(path.dirname(fileURLToPath(import.meta.url)), 'last-test-form.png'), png);
    scans.push({ truth, url: scan });
    photos.push({ truth, url: await harness.evaluate(([u, s]) => window.photoLike(u, s), [scan, 500 + f]) });
  }
  // The club's members: the ones on the forms and 60 others.
  for (let i = 0; i < 60; i++) memberList.push({ id: memberList.length + 1, member_no: digits(5) });
  for (const [label, list] of [['Test forms, scanned', scans], ['Test forms, phone-photo-like', photos]]) {
    const results = [];
    for (const { truth, url } of list) {
      const read = await harness.evaluate(([u, o]) => window.readForm(u, o), [url, { settings, members: memberList, pastRings }]);
      if (read.error) { console.log(`${label}: ${read.error}`); continue; }
      results.push({ truth, read: read.rows });
    }
    score(`${label} (${results.length} forms × 15 rows)`, results);
  }
}
await browser.close(); server.close();
