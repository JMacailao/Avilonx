// AvilonX PHP: opens every page in a real browser against the PHP API and a
// MySQL/MariaDB database, signed in as each role through the sign-in page.
//   BASE=http://127.0.0.1:8090 node tests/smoke.cjs
// Needs a database with the test data from tests/seed.cjs (run that first).
const { chromium } = require('playwright');
const BASE = process.env.BASE || 'http://127.0.0.1:8090';
const PAGES = {
  admin: ['admin/dashboard', 'admin/raceday', 'admin/members', 'admin/birds', 'admin/race-points', 'admin/coordinates', 'admin/races', 'admin/entries', 'admin/shared-entries', 'admin/remarks', 'admin/clocking', 'admin/check-sticker', 'admin/showup', 'admin/readers', 'admin/results', 'admin/overall', 'admin/history', 'admin/users', 'admin/settings', 'admin/billing'],
  member: ['member/dashboard', 'member/history', 'member/clocking', 'member/pigeons', 'member/coordinates', 'member/results', 'member/overall', 'member/settings'],
  superadmin: ['superadmin/clubs', 'superadmin/stickers/register', 'superadmin/nfc', 'superadmin/readers', 'superadmin/stickers/generate', 'superadmin/billing', 'superadmin/setup'],
};
const ACCOUNTS = { superadmin: ['super', 'superpass1', 'team'], admin: ['admin', 'adminpass1', 'team'], member: ['ana', 'anapass12', 'member'] };
(async () => {
  const browser = await chromium.launch();
  const failures = [];
  // The sign-in page on a phone: showing the public results must not make the page
  // wider than the screen (the table scrolls inside its own box).
  {
    const phone = await browser.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true });
    const page = await phone.newPage();
    await page.goto(`${BASE}/pages/login/index.html`);
    // Public race results: their own tab, no sign-in needed (the sign-in card hides).
    await page.locator('#show-results').click({ timeout: 10000 }).catch(() => failures.push('login: no Race results tab'));
    if (await page.locator('#login-content').isVisible().catch(() => true)) failures.push('login: the sign-in card still shows on the Race results tab');
    // One Race picker (no club, no date): the latest races of every club, newest first; it opens on the latest.
    const form = page.locator('[data-public-results-form]');
    const raceBox = form.locator('select[name=race_id]');
    await form.locator('select[name=race_id] option', { hasText: 'Cat Race' }).waitFor({ state: 'attached', timeout: 10000 }).catch(() => {});
    if (await form.locator('select[name=club_id], input[name=race_date][type=date]').count()) failures.push('login: the public results still ask for a club or a date');
    const opened = await raceBox.evaluate(s => s.selectedIndex === 0 && s.value !== '').catch(() => false);
    if (!opened) failures.push('login: the public results do not open on the latest race');
    // Dropdowns are searchable (assets/js/combobox.js): a tap opens a sheet with a search box.
    await raceBox.tap();
    const sheet = page.locator('.cbx-pop.is-sheet');
    if (!(await sheet.isVisible().catch(() => false))) failures.push('login on a phone: tapping a dropdown does not open the searchable list');
    else {
      await page.locator('.cbx-search input').fill('cat race');
      const left = await page.locator('.cbx-option:visible').allTextContents();
      if (!left.length || !left.every(t => /Cat Race/.test(t))) failures.push(`login on a phone: searching the race list (${JSON.stringify(left)})`);
      await page.locator('.cbx-option:visible').first().tap();
      const picked = await raceBox.evaluate(s => s.options[s.selectedIndex].text);
      if (!/^Cat Race/.test(picked) || await page.locator('.cbx-pop').count()) failures.push(`login on a phone: choosing in the searchable list (${picked})`);
    }
    await page.waitForTimeout(1500);
    // Only the chosen race shows (no Races to show list).
    const only = await page.evaluate(() => ({ cards: [...document.querySelectorAll('[data-login-results] [data-race-summary]')].filter(c => !c.hidden).map(c => c.dataset.raceSummary), pick: document.querySelectorAll('[data-login-results] [data-race-pick]').length }));
    if (only.cards.length !== 1 || only.cards[0] !== 'Cat Race' || only.pick) failures.push(`login: choosing a race should show that race only (${JSON.stringify(only)})`);
    const wide = await page.evaluate(() => [...document.querySelectorAll('body *')].filter(el => !el.closest('.table-scroll') && el.getBoundingClientRect().right > innerWidth + 1 && getComputedStyle(el).position !== 'fixed').map(el => `${el.tagName}.${el.className}`).slice(0, 5));
    const rows = await page.locator('[data-login-results] .table-scroll tbody tr').count();
    // Clock history: a link on each race card, opening that race only (no separate button).
    if (await page.locator('[data-open-clock-history]').count()) failures.push('login: the old Clock history button is still there');
    const historyLink = page.locator('[data-login-results] .race-history-link:visible').first();
    if (await historyLink.count()) {
      const raceName = await historyLink.getAttribute('data-race-history');
      await historyLink.click();
      const shown = await page.locator('[data-public-clock-history] .clock-history-race > summary > span:first-child').allTextContents();
      const open = await page.locator('[data-clock-history-dialog]').evaluate(d => d.open);
      if (!open || shown.length !== 1 || shown[0] !== raceName) failures.push(`login: a race card's Clock history link should open that race only (${JSON.stringify({ open, raceName, shown })})`);
      await page.locator('[data-close-clock-history]').click();
    } else failures.push('login: no Clock history link on the race cards');
    // Form text under 16px makes iPhone zoom in on tap (the page then slides sideways).
    const tiny = await page.evaluate(() => [...document.querySelectorAll('input:not([type=checkbox]):not([type=radio]):not([type=hidden]),select,textarea')]
      .filter(el => el.getBoundingClientRect().width && parseFloat(getComputedStyle(el).fontSize) < 16).map(el => `${el.name || el.type} ${getComputedStyle(el).fontSize}`));
    if (tiny.length) failures.push(`login on a phone: form text under 16px (iPhone zooms in): ${tiny.join(', ')}`);
    if (!rows || wide.length) failures.push(`login: results on a phone make the page wider than the screen (${rows} rows; ${wide.join(', ')})`);
    // Phones: compact cards in place of the results table (laptops keep the table).
    const look = await page.evaluate(() => ({ cards: [...document.querySelectorAll('[data-login-results] .result-card')].filter(e => e.offsetParent).length,
      table: [...document.querySelectorAll('[data-login-results] .has-result-cards > .table-scroll')].some(e => e.offsetParent) }));
    if (!look.cards || look.table) failures.push(`login on a phone: results should be cards, not the table (${JSON.stringify(look)})`);
    // A long loft or race name is cut with "…": no card is wider than the screen.
    await page.setViewportSize({ width: 320, height: 700 });
    await page.evaluate(() => { const b = document.querySelector('.result-card-who b'); if (b) b.textContent = 'BATANGAS KASTILA LOFT – LASPIÑAS CITY PIGEON RACING TEAM'; });
    const wideCards = await page.evaluate(() => [...document.querySelectorAll('.result-card')].filter(c => c.offsetParent && c.getBoundingClientRect().right > innerWidth).length);
    if (wideCards) failures.push(`login on a 320px phone: ${wideCards} result cards are wider than the screen`);
    // The Race picker fits the phone.
    const raceWider = await raceBox.evaluate(s => s.getBoundingClientRect().right > innerWidth);
    if (raceWider) failures.push('login on a phone: the Race picker is wider than the screen');
    console.log(`${!rows || wide.length ? '✗' : '✓'} visitor login (phone, results shown)`);
    await phone.close();
  }
  for (const [role, list] of Object.entries(PAGES)) {
    const context = await browser.newContext({ viewport: { width: 1300, height: 900 } });
    await context.route(/^https:\/\/(?!cdn\.jsdelivr\.net)/, route => route.abort());
    const page = await context.newPage();
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    page.on('dialog', d => d.dismiss().catch(() => {}));
    page.on('response', r => { if (r.url().includes('/api/') && r.status() >= 500) errors.push(`API ${r.status()} ${r.url()}`); });
    // Speed: entries and clockings are never loaded whole (all seasons, all races).
    const wholeLoads = [];
    page.on('request', r => {
      if (!r.url().includes('r=query') || r.method() !== 'POST') return;
      try {
        const b = JSON.parse(r.postData() || '{}');
        // Whole rows of every entry, or any clocking without a filter (small columns of entries are fine: Birds, Races).
        const whole = b.table === 'clock_events' || (b.table === 'race_entries' && (b.columns || '*') === '*');
        if (b.op === 'select' && whole && !(b.filters || []).length && !b.limit && !b.head) wholeLoads.push(b.table);
      } catch { /* not JSON */ }
    });
    const [user, pass, tab] = ACCOUNTS[role];
    await page.goto(`${BASE}/pages/login/index.html`);
    await page.waitForSelector('#login-form', { state: 'attached' });
    if (role === 'admin') {
      // Searchable dropdown on a wide screen: click opens it under the select; typing narrows it,
      // Enter chooses and fires change; Escape closes.
      const raceBox = page.locator('[data-public-results-form] select[name=race_id]');
      await page.locator('[data-public-results-form] select[name=race_id] option').nth(2).waitFor({ state: 'attached', timeout: 10000 }).catch(() => {});
      // Another race than the one it opened on: the third in the list.
      const wanted = await raceBox.evaluate(s => s.options[2]?.text || '');
      const wantedName = wanted.split(' · ')[0];
      await raceBox.evaluate(s => { window.__changes = 0; s.addEventListener('change', () => window.__changes++); });
      await raceBox.click();
      const pop = page.locator('.cbx-pop:not(.is-sheet)');
      if (!(await pop.isVisible().catch(() => false))) failures.push('login: clicking a dropdown does not open the searchable list');
      else {
        await page.keyboard.type(wanted.toLowerCase());
        await page.keyboard.press('Enter');
        const picked = await raceBox.evaluate(s => s.options[s.selectedIndex].text);
        if (picked !== wanted || await page.evaluate(() => window.__changes) !== 1) failures.push(`login: keyboard search and Enter in a dropdown (${picked})`);
        await raceBox.focus();
        await page.keyboard.press('ArrowDown');
        if (!(await pop.isVisible())) failures.push('login: Arrow Down on a dropdown does not open the list');
        await page.keyboard.press('Escape');
        if (await page.locator('.cbx-pop').count()) failures.push('login: Escape does not close the dropdown list');
        // Choosing the race (above) showed it by itself; its card takes the full width.
        await page.waitForTimeout(1500);
        const fit = await page.evaluate(() => { const box = document.querySelector('[data-public-race-summaries]'), cards = [...box.querySelectorAll('[data-race-summary]')].filter(c => !c.hidden); return cards.length === 1 ? [cards[0].dataset.raceSummary, Math.round(cards[0].getBoundingClientRect().width), Math.round(box.getBoundingClientRect().width)] : [cards.length]; });
        if (fit[0] !== wantedName || fit[1] < fit[2] - 2) failures.push(`login: the chosen race card is not shown alone at full width (${fit})`);
        // A wide card shows location, coordinates, release time and clocked on its top line.
        const facts = await page.evaluate(() => { const c = [...document.querySelectorAll('[data-public-race-summaries] [data-race-summary]')].find(x => !x.hidden); const f = c?.querySelector('summary .race-summary-facts'); return f && getComputedStyle(f).display !== 'none' ? f.innerText.replace(/\s+/g, ' ') : ''; });
        if (!/LOCATION .*COORDINATES .*RELEASE TIME .*CLOCKED/i.test(facts)) failures.push(`login: the wide race card does not show its details on the right (${facts})`);
      }
    }
    // Big screens: the sign-in card starts hidden; the header's Sign in button shows it.
    if (await page.locator('#open-signin').isVisible()) {
      if (await page.locator('#login-form').isVisible()) failures.push('login on a big screen: the sign-in card shows before Sign in is clicked');
      await page.click('#open-signin');
    }
    await page.waitForSelector('#login-form');
    if (tab === 'member') await page.click('#audience-member');
    await page.fill('#login-form [name=username]', user);
    await page.fill('#login-form [name=password]', pass);
    await page.click('#login-form [type=submit]');
    await page.waitForURL(u => !String(u).includes('/login/'), { timeout: 10000 }).catch(() => failures.push(`${role}: sign-in did not leave the login page`));
    for (const name of list) {
      errors.length = 0; wholeLoads.length = 0;
      await page.goto(`${BASE}/pages/${name}/index.html`);
      await page.waitForFunction(() => (document.querySelector('.page-view')?.innerText.trim().length || 0) > 20, null, { timeout: 10000 }).catch(() => {});
      await page.waitForTimeout(500);
      const text = (await page.locator('.page-view').innerText().catch(() => '')).trim();
      const apiErrors = await page.evaluate(() => [...document.querySelectorAll('.notice.error, .toast.error')].filter(e => e.offsetParent).map(e => e.textContent.trim()).filter(Boolean));
      if (text.length <= 20) failures.push(`${name}: no content`);
      const real = errors.filter(e => !/AudioContext|vibrate/.test(e));
      if (real.length) failures.push(`${name}: ${real.join(' | ')}`);
      // A library from the internet (cdn.jsdelivr.net) that a test machine cannot reach is a warning, not a failure.
      const offline = apiErrors.filter(e => /internet connection/i.test(e));
      if (offline.length) console.log(`  ! ${name}: needs the internet for a library (${offline[0].slice(0, 80)})`);
      const shown = apiErrors.filter(e => !/internet connection/i.test(e));
      if (shown.length) failures.push(`${name}: shows error: ${shown.join(' | ').slice(0, 200)}`);
      // Member requests (left by tests/api.cjs): the yellow duplicate note and the green line.
      if (name === 'admin/members') {
        await page.click('[data-member-tab="requests"]').catch(() => {});
        // Ana's request (left by tests/api.cjs): the card whose note names Ana Cruz.
        const ana = page.locator('[data-join-row]').filter({ hasText: 'Ana Cruz' }).first();
        const match = await ana.locator('[data-join-dup="match"]').innerText({ timeout: 5000 }).catch(() => '');
        const fresh = await page.locator('[data-join-dup="new"]').first().innerText({ timeout: 5000 }).catch(() => '');
        const color = await ana.locator('[data-join-dup="match"]').evaluate(e => getComputedStyle(e).backgroundColor).catch(() => '');
        if (!/Name already in your club: Ana Cruz \(ID .+, Sky Loft\)/.test(match) || !/Loft name already in your club: Ana Cruz/.test(match)) failures.push(`${name}: duplicate note missing (${match})`);
        if (color !== 'rgb(254, 249, 195)') failures.push(`${name}: duplicate note is not yellow (${color})`);
        if (fresh.trim() !== 'Name and loft name are new to your club.') failures.push(`${name}: "new to your club" line missing (${fresh})`);
        const merge = await ana.locator('[data-join-merge]').innerText({ timeout: 5000 }).catch(() => '');
        const takenEnabled = await ana.locator('.join-merge-option.is-taken input').first().isEnabled().catch(() => false);
        // Same name and loft as Ana Cruz (who has a login): Merge (moves her login) or A new member, with a warning.
        // Rey says B-7 is him: the admin sees it, and B-7 is picked.
        const rey = page.locator('[data-join-row]').filter({ hasText: 'Rey Bautista' }).first();
        const reyNote = await rey.locator('[data-join-claimed]').innerText({ timeout: 5000 }).catch(() => '');
        const reyPicked = await rey.locator('input[type=radio]:checked').evaluate(i => i.closest('label').textContent).catch(() => '');
        if (reyNote.trim() !== 'Member says this is them' || !/ID B-7/.test(reyPicked)) failures.push(`${name}: claim not shown or not picked (${reyNote} | ${reyPicked})`);
        if (!/Merge into Ana Cruz .*has their own login \(it will be turned off\)/.test(merge.replace(/\s+/g, ' ')) || !/A new member/.test(merge) || !/Already in your club with their own login/.test(merge) || !takenEnabled) failures.push(`${name}: "Approve as" choice wrong (${merge})`);
      }
      // My races in all clubs: same-day notice, race line with the club, my birds and "also in".
      if (name === 'member/dashboard') {
        // UI: show-up reminders are one card listing the birds; the three counters sit in one row on a phone.
        const showUps = await page.locator('.member-reminders li').filter({ hasText: 'Show up' }).count();
        if (showUps !== 1) failures.push(`${name}: show-up reminders are not grouped (${showUps} cards)`);
        await page.setViewportSize({ width: 390, height: 800 });
        await page.waitForTimeout(200);
        const statTops = await page.locator('.stats-grid .stat-card').evaluateAll(cs => cs.map(c => Math.round(c.getBoundingClientRect().top)));
        await page.setViewportSize({ width: 1300, height: 900 });
        if (statTops.length !== 3 || new Set(statTops).size !== 1) failures.push(`${name}: counters are not in one row on a phone (${statTops})`);
        const notice = await page.locator('[data-same-day]').innerText({ timeout: 5000 }).catch(() => '');
        if (!/One scan clocks both\./.test(notice)) failures.push(`${name}: same-day notice missing (${notice})`);
        const sundayCard = page.locator('[data-race]').filter({ hasText: 'Sunday Race · Mayma Club' }).first();
        const summary = await sundayCard.locator('summary').innerText({ timeout: 5000 }).catch(() => '');
        if (!/ · Open$/.test(summary.trim())) failures.push(`${name}: race line wrong (${summary})`);
        const body = await sundayCard.evaluate(d => d.textContent.replace(/\s+/g, ' ')).catch(() => '');
        if (!/Also in: Other Club · Lipa Derby/.test(body) || !/Clocked/.test(body) || !/00000901/.test(body)) failures.push(`${name}: my birds in the race (${body})`);
        // No club picker: the races of all my clubs show, each with its club.
        if (await page.locator('[data-race-club]').count()) failures.push(`${name}: the My races club picker still shows`);
        // Main club first: only Mayma Club (the club of the login) until "Show all my clubs".
        const mainLines = await page.locator('[data-race] summary').allInnerTexts().catch(() => []);
        if (!mainLines.length || mainLines.some(t => /Other Club/.test(t))) failures.push(`${name}: My races should open on the main club only (${mainLines.length})`);
        // (dispatchEvent: a clocked-result popup may be open over the page)
        await page.locator('[data-club-toggle]').dispatchEvent('click', null, { timeout: 5000 }).catch(() => failures.push(`${name}: no "Show all my clubs" button`));
        await page.waitForFunction(() => /Show only/.test(document.querySelector('[data-club-toggle]')?.textContent || ''), null, { timeout: 8000 }).catch(() => {});
        const lines = await page.locator('[data-race] summary').allInnerTexts().catch(() => []);
        if (!lines.some(t => /Mayma Club/.test(t)) || !lines.some(t => /Other Club/.test(t))) failures.push(`${name}: "Show all my clubs" should list the races of all my clubs (${lines.length})`);
        await page.locator('[data-club-toggle]').dispatchEvent('click', null, { timeout: 5000 }).catch(() => {});
        await page.waitForTimeout(1500);
      }
      // Results: my results, one section per club (never two clubs in one table).
      // Clocking history: Check sticker sends with the club's decision (tests/api.cjs).
      if (name === 'member/history') {
        await page.click('[data-history-tab="stickers"]').catch(() => {});
        await page.click('[data-history-all]').catch(() => {});
        const text = await page.locator('.sticker-log').first().innerText({ timeout: 5000 }).catch(() => '');
        if (!/Clocked \(sticker checked\)/.test(text) || !/Rejected by club/.test(text) || !/Sticker code does not match/.test(text)) failures.push(`${name}: Check sticker results in the history (${text.slice(0, 300).replace(/\s+/g, ' ')})`);
      }
      // The bird saved with Check sticker on member/clocking: tagged in my results.
      if (name === 'member/results') {
        const tagged = await page.locator('.check-sticker-tag, .result-card-tag.is-warn').count();
        if (!tagged) failures.push(`${name}: no Check sticker tag on the bird saved on Clocking`);
        const sections = page.locator('[data-my-results-club]');
        await sections.first().waitFor({ timeout: 5000 }).catch(() => {});
        // UI: the public results open on the latest race of my club, already shown (one Race picker, no club).
        const pubAuto = page.locator('[data-member-public-results]');
        await pubAuto.locator('[data-race-summary]').first().waitFor({ timeout: 5000 }).catch(() => {});
        const autoRace = await pubAuto.locator('select[name=race_id]').evaluate(s => s.value).catch(() => '');
        if (!autoRace || !(await pubAuto.locator('[data-race-summary]').count()) || await pubAuto.locator('select[name=club_id]').count()) failures.push(`${name}: public results not opened on my club's latest race (${autoRace})`);
        // UI: My results show the arrival time only (the day is chosen above).
        const arrivals = await page.locator('[data-my-results-club] tbody tr td:nth-child(3)').allInnerTexts();
        if (!arrivals.length || arrivals.some(t => /20\d\d/.test(t))) failures.push(`${name}: My results arrival repeats the date (${arrivals.slice(0, 2).join(' | ')})`);
        // UI: the filters are one "Filter results" card, like the entries Category card.
        const myFilters = page.locator('[data-my-result-filters] [data-result-filters]');
        await myFilters.waitFor({ timeout: 5000 }).catch(() => {});
        if (!(await myFilters.count()) || !/Filter results/.test(await myFilters.innerText().catch(() => ''))) failures.push(`${name}: My results have no Filter results card`);
        const count = await sections.count();
        const first = await sections.first().innerText().catch(() => '');
        // Filters: My results, and the public results (Mayma Club, today: Young Bird only, ranked 1).
        const myCat = page.locator('[data-my-result-filters] select[name=category]');
        await myCat.waitFor({ timeout: 5000 }).catch(() => {});
        if (!(await myCat.count())) failures.push(`${name}: My results have no filters`);
        // My results: a club with more than one race that day gets race check boxes too.
        const myMayma = page.locator('[data-my-results-club]').filter({ hasText: 'Mayma Club' }).first();
        const myBoxes = myMayma.locator('[data-race-checks] input[type=checkbox]');
        if ((await myBoxes.count()) < 2) failures.push(`${name}: My results have no race check boxes`);
        else {
          const firstLabel = await myBoxes.first().evaluate(x => x.closest('label').textContent.trim());
          await myBoxes.first().click();
          const after = await myMayma.locator('tbody').innerText().catch(() => '');
          if (after.split('\n').some(line => line.startsWith(firstLabel + '\t'))) failures.push(`${name}: unticked race still shows (${firstLabel})`);
          await myBoxes.first().click();
        }
        const pub = page.locator('[data-member-public-results]');
        const catId = await pub.locator('select[name=race_id] option', { hasText: 'Cat Race' }).first().getAttribute('value').catch(() => null);
        if (catId) {
          await pub.locator('select[name=race_id]').selectOption(catId);
          await page.waitForTimeout(800);
          const pubCat = pub.locator('[data-public-result-filters] select[name=category]');
          await pubCat.waitFor({ timeout: 5000 }).catch(() => {});
          await pubCat.selectOption('Young Bird').catch(() => {});
          await page.waitForTimeout(800);
          const filtersOn = (await pub.locator('[data-public-result-filters] [data-result-filters-note]').first().innerText().catch(() => '')).trim();
          if (!/^1 filter on/.test(filtersOn)) failures.push(`${name}: the filter card does not count the filters on (${filtersOn})`);
          const pubText = await pub.innerText().catch(() => '');
          if (!/PH-YB-1/.test(pubText) || /PH-OC-1/.test(pubText)) failures.push(`${name}: public results filter by category (${pubText.slice(0, 300)})`);
          // The chosen race only: its birds, not those of the other races that day.
          await pub.locator('[data-public-result-filters] select[name=category]').selectOption('').catch(() => {});
          await page.waitForTimeout(800);
          if (await pub.locator('[data-race-checks], [data-race-pick]').count()) failures.push(`${name}: a race list shows besides the Race picker`);
          const onlyCat = await pub.locator('.table-scroll').innerText().catch(() => '');
          if (!/PH-YB-1/.test(onlyCat) || !/PH-OC-1/.test(onlyCat) || /PH-ANA-9/.test(onlyCat)) failures.push(`${name}: the chosen race only (${onlyCat.slice(0, 300)})`);
          // The race headers above the table: the chosen race only.
          const heads = await pub.locator('[data-public-race-summaries] [data-race-summary]').evaluateAll(els => els.filter(e => !e.hidden && e.offsetParent !== null).map(e => e.dataset.raceSummary));
          if (JSON.stringify(heads) !== JSON.stringify(['Cat Race'])) failures.push(`${name}: race headers show unticked races (${JSON.stringify(heads)})`);
          // UI: a race card (name, release, clocked) stays closed and opens for the details.
          const head = pub.locator('[data-race-summary="Cat Race"] details.race-summary');
          const headLine = (await head.locator('summary').innerText().catch(() => '')).replace(/\s+/g, ' ');
          if ((await head.getAttribute('open').catch(() => 'x')) !== null || !/Cat Race .*Released [A-Z][a-z]{2} \d{1,2} · \d{1,2}:\d{2} [AP]M (· )?2\/2 clocked/.test(headLine)) failures.push(`${name}: race header is not one closed card (${headLine})`);
        } else failures.push(`${name}: public results race list missing Cat Race`);
        // On a phone, results are compact cards (assets/js/result-cards.js); the tables hide.
        await page.setViewportSize({ width: 390, height: 800 });
        await page.waitForTimeout(300);
        // The Race picker on a phone: shown and within the screen.
        const memberPick = await page.evaluate(() => { const sel = document.querySelector('[data-member-public-results] select[name=race_id]'); return { shown: Boolean(sel && sel.offsetParent), wider: sel ? sel.getBoundingClientRect().right > innerWidth : true }; });
        if (!memberPick.shown || memberPick.wider) failures.push(`${name}: the Race picker on a phone (${JSON.stringify(memberPick)})`);
        const phone = await page.evaluate(() => ['[data-member-public-results]', '[data-my-results]'].map(box => ({
          cards: [...document.querySelectorAll(`${box} .result-card`)].filter(c => c.offsetParent).length,
          tables: [...document.querySelectorAll(`${box} .has-result-cards > .table-scroll`)].filter(t => t.offsetParent).length })));
        await page.setViewportSize({ width: 1300, height: 900 });
        if (phone.some(x => !x.cards || x.tables)) failures.push(`${name}: results on a phone should be cards, not tables (${JSON.stringify(phone)})`);
        // The public results: one club at a time, chosen in a club list.
        if (!(await page.locator('[data-member-public-results] select').count())) failures.push(`${name}: public results have no club list`);
        if (count !== 2 || !/Mayma Club/i.test(first) || !/2 of 2/.test(first) || /Lipa Derby/.test(first) || /Fast/.test(first)) failures.push(`${name}: my results per club (${count} sections; ${first})`);
      }
      // Shared entries (tests/api.cjs: club 1 sent Ana's birds to club 2; nothing sent to club 1).
      if (name === 'admin/shared-entries') {
        const empty = await page.locator('[data-se-empty]').innerText({ timeout: 5000 }).catch(() => '');
        if (!/Nothing waiting/.test(empty)) failures.push(`${name}: Waiting should be empty (${empty})`);
        if (!(await page.locator('[data-se-allow]').isChecked())) failures.push(`${name}: Take entries from other clubs should be On`);
        if (!(await page.locator('a.nav-link[href*="shared-entries"]').count())) failures.push(`${name}: not in the menu`);
      }
      if (name === 'admin/entries') {
        // USB barcode scanner (a fast burst + Enter, like a keyboard): the sticker field gets it
        // from anywhere on the form, the ring field keeps its text, and the Enter saves nothing yet.
        {
          const tab = page.locator('[data-entry-tab="sticker"]');
          if (await tab.count()) await tab.click().catch(() => {});
          await page.fill('[name=pigeon_ring]', 'PH-SCAN-1').catch(() => {});
          await page.focus('[name=pigeon_ring]').catch(() => {});
          let saved = 0; const count = r => { if (r.method() === 'POST' && /race_entries/.test(r.postData() || '') && /"insert"/.test(r.postData() || '')) saved++; };
          page.on('request', count);
          await page.keyboard.type('00000977', { delay: 4 }); await page.keyboard.press('Enter'); await page.waitForTimeout(500);
          page.off('request', count);
          const got = await page.evaluate(() => { const f = document.querySelector('[name=barcode]')?.form; return f ? { sticker: f.barcode.value, ring: f.pigeon_ring.value } : null; });
          if (!got || got.sticker !== '00000977' || got.ring !== 'PH-SCAN-1' || saved) failures.push(`${name}: USB barcode scanner (${JSON.stringify(got)}, ${saved} saved)`);
          await page.fill('[name=pigeon_ring]', '').catch(() => {}); await page.fill('[name=barcode]', '').catch(() => {});
        }
        // The sends of Share Race A, in the Also join column; the Also join box for Ana.
        const shareRace = await page.$eval('#entry-race', sel => [...sel.options].find(o => /Share Race A/.test(o.textContent))?.value).catch(() => null);
        if (shareRace) {
          await page.selectOption('#entry-race', shareRace);
          await page.waitForFunction(() => /Joined: Other Club/.test(document.querySelector('[data-registered-entries]')?.textContent || ''), null, { timeout: 8000 }).catch(() => {});
          const cells = await page.locator('[data-registered-entries]').innerText().catch(() => '');
          if (!/Joined: Other Club · Share Race B/.test(cells) || !/Declined: Other Club/.test(cells) || !/Not a member here this season/.test(cells)) failures.push(`${name}: Also join column (${cells.replace(/\s+/g, ' ').slice(0, 400)})`);
        } else failures.push(`${name}: Share Race A not in the race list`);
        await page.selectOption('#entry-form [name=member_id]', '1');
        await page.waitForSelector('[data-also-join]:not([hidden])', { timeout: 8000 }).catch(() => {});
        const box = await page.locator('[data-also-join]').innerText().catch(() => '');
        if (!/Also join/.test(box) || !/Other Club/.test(box) || !/Share Race B2/.test(box)) failures.push(`${name}: Also join box for Ana (${box.replace(/\s+/g, ' ')})`);
      }
      // Check sticker (left by tests/api.cjs: one accepted, one rejected, none waiting).
      if (name === 'admin/check-sticker') {
        const empty = await page.locator('[data-cs-empty]').innerText({ timeout: 5000 }).catch(() => '');
        if (!/Nothing to check/.test(empty)) failures.push(`${name}: Waiting should be empty (${empty})`);
        const counts = await page.$$eval('[data-cs-count]', xs => xs.map(x => x.textContent).join(','));
        if (counts !== '0,1,1') failures.push(`${name}: counts Waiting, Accepted, Rejected (${counts})`);
        await page.click('[data-cs-tab="rejected"]');
        const card = await page.locator('[data-cs-row]').first().innerText({ timeout: 5000 }).catch(() => '');
        const marked = await page.locator('[data-cs-row] [data-cs-sent] mark').count();
        if (!/PH-ANA-CS2/.test(card) || !/Sticker code does not match/.test(card) || !/919919/.test(card) || marked !== 6) failures.push(`${name}: rejected card (${marked} marked digits; ${card.replace(/\s+/g, ' ')})`);
        if (!(await page.locator('[data-cs-allow]').isChecked())) failures.push(`${name}: Allow Check sticker should be On`);
        if (!(await page.locator('a.nav-link[href*="check-sticker"]').count())) failures.push(`${name}: not in the menu`);
      }
      // Results filters on the club's Results: Young Bird only, ranked #1 within the filter.
      if (name === 'admin/results') {
        // UI: opens on a race that has results (not an empty one).
        const firstTable = await page.locator('#results-table').innerText().catch(() => '');
        if (/No race entries/.test(firstTable) || !(await page.locator('#results-table tbody tr td:not(.empty-cell)').count())) failures.push(`${name}: opens on a race with no results (${firstTable.slice(0, 120)})`);
        // UI: season standings on a phone are a table that scrolls (labels kept), not a card of numbers.
        await page.setViewportSize({ width: 390, height: 800 });
        await page.locator('[data-season] table').first().waitFor({ timeout: 5000 }).catch(() => {});
        const seasonCell = await page.locator('[data-season] table tbody td').first().evaluate(td => getComputedStyle(td).display).catch(() => null);
        await page.setViewportSize({ width: 1300, height: 900 });
        if (seasonCell !== 'table-cell') failures.push(`${name}: season standings on a phone are not a table (${seasonCell})`);
        // Recent races only (the last 60 days); "Show older races" brings back the old one.
        const hasAncient = async () => (await page.locator('#race-filter option', { hasText: 'Ancient Race' }).count()) > 0;
        const before = await hasAncient();
        await page.locator('[data-older-races="1"]').click().catch(() => {});
        await page.waitForSelector('[data-older-races="0"]', { timeout: 8000 }).catch(() => {});
        const after = await hasAncient();
        if (before || !after) failures.push(`${name}: recent races / show older races (before ${before}, after ${after})`);
        await page.locator('[data-older-races="0"]').click().catch(() => {});
        await page.waitForSelector('[data-older-races="1"]', { timeout: 8000 }).catch(() => {});
        const cat = page.locator('[data-admin-result-filters] select[name=category]');
        await page.locator('#race-filter').selectOption({ label: 'All races' }).catch(() => {});
        const hasYoung = await cat.locator('option', { hasText: 'Young Bird' }).count().catch(() => 0);
        if (hasYoung) await cat.selectOption('Young Bird');
        const text = await page.locator('#results-table').innerText().catch(() => '');
        if (!hasYoung || !/PH-YB-1/.test(text) || /PH-OC-1/.test(text) || !/#1/.test(text)) failures.push(`${name}: results filter by category (${hasYoung} | ${text.slice(0, 300)})`);
        // "All races": check boxes choose which races show.
        await cat.selectOption('').catch(() => {});
        const aBoxes = page.locator('[data-admin-race-checks] input[type=checkbox]');
        const aCount = await aBoxes.count();
        for (let i = 0; i < aCount; i++) { const b = aBoxes.nth(i); const label = await b.evaluate(x => x.closest('label').textContent.trim()); if ((label === 'Cat Race') !== (await b.isChecked())) await b.click(); }
        const aText = await page.locator('#results-table').innerText().catch(() => '');
        if (aCount < 2 || !/PH-OC-1/.test(aText) || /PH-ANA-9/.test(aText)) failures.push(`${name}: race check boxes (${aCount}; ${aText.slice(0, 200)})`);
      }
      // Race schedule: a race with pigeons and a release time can still change its release point, with a warning.
      if (name === 'admin/races') {
        await page.locator('[data-race-row]').filter({ hasText: 'Derby' }).first().click().catch(() => {});
        const pointBox = page.locator('#race-form [name=race_point_id]');
        await pointBox.waitFor({ timeout: 5000 }).catch(() => {});
        const enabled = await pointBox.isEnabled().catch(() => false);
        const note = await page.locator('[data-point-note]').innerText().catch(() => '');
        if (!enabled || !/distance of every bird is recalculated/.test(note)) failures.push(`${name}: release point not changeable with a warning (enabled ${enabled}, ${note})`);
      }
      // My clubs: a club switches On by itself when the member is entered in its race.
      if (name === 'member/settings') {
        // Change password: the current password is asked for.
        if (!(await page.locator('form [name=current_password]').count())) failures.push(`${name}: current password box missing`);
        // "This is me": the pending claim, and the choice when joining a club with my name.
        const asked = await page.locator('.my-clubs-requests').innerText({ timeout: 5000 }).catch(() => '');
        if (!/Asked to link to ID T-1/.test(asked)) failures.push(`${name}: "Asked to link to ID T-1" missing (${asked})`);
        await page.click('.my-clubs-join summary').catch(() => {});
        const fourth = await page.locator('[data-join-form] select[name=club_id] option', { hasText: 'Fourth Club' }).getAttribute('value').catch(() => null);
        if (fourth) await page.selectOption('[data-join-form] select[name=club_id]', fourth);
        const claimBox = page.locator('[data-join-claim]');
        await claimBox.locator('fieldset').waitFor({ timeout: 5000 }).catch(() => {});
        const claimText = await claimBox.innerText({ timeout: 5000 }).catch(() => '');
        const newChecked = await claimBox.locator('input[name=claim][value=""]').isChecked().catch(() => false);
        const takenOff = await claimBox.locator('input[name=claim]:disabled').count().catch(() => 0);
        if (!/Ana Cruz \(ID A-1\) · Loft: Sky Loft/.test(claimText) || !/This is me/.test(claimText) || !/I am a new member/.test(claimText) || !/already has an account/.test(claimText) || !newChecked || takenOff !== 1)
          failures.push(`${name}: "This is me" choice wrong (${claimText} | new checked ${newChecked}, disabled ${takenOff})`);
        const clubsText = await page.locator('.my-clubs').first().locator('xpath=..').innerText({ timeout: 5000 }).catch(() => '');
        if (!/switches On by itself when you are entered in one of its races/.test(clubsText)) failures.push(`${name}: auto-On note missing`);
      }
      // Member sticker clocking: only a 6-digit scratch code, typed or read inside the frame.
      if (name === 'member/clocking') {
        const input = page.locator('#member-barcode');
        await input.fill('');
        await input.pressSequentially('48a27-15999');
        const typed = await input.inputValue();
        if (typed !== '482715' || (await input.getAttribute('maxlength')) !== '6') failures.push(`${name}: sticker code is not limited to 6 digits (${typed})`);
        await input.fill('12345');
        await page.click('[data-scan-send]');
        const answer = await page.locator('[data-scan-result]').innerText({ timeout: 5000 }).catch(() => '');
        if (!/6 digits/.test(answer)) failures.push(`${name}: a 5-digit code is not refused (${answer})`);
        // The Race dropdown on the Sticker tab (when the member has an open race): "Any open race" first.
        const stickerRace = await page.locator('[data-sticker-race]').count() ? await page.$eval('[data-sticker-race]', s => [...s.options].map(o => o.textContent)) : null;
        const openRaces = await page.$eval('[data-nfc-race]', s => s.options.length - 1).catch(() => 0);
        if (openRaces ? !(stickerRace?.[0] === "Any open race I'm entered in" && stickerRace.length === openRaces + 1) : stickerRace) failures.push(`${name}: Sticker tab race dropdown (${JSON.stringify(stickerRace)}, ${openRaces} open)`);
        // Live race display over the camera box: flight time ticking, speed if a bird lands now.
        const liveOf = () => page.evaluate(() => { const b = document.querySelector('[data-scan-box] [data-race-live]'); return b && !b.hidden ? { flight: b.querySelector('[data-rl-flight]').textContent, speed: b.querySelector('[data-rl-speed]').textContent, km: b.querySelector('[data-rl-distance]').textContent } : null; });
        const live1 = await liveOf(); await page.waitForTimeout(1300); const live2 = await liveOf();
        if (!live1 || !/^\d{2}:\d{2}:\d{2}$/.test(live1.flight) || live1.flight === live2?.flight || !/^\d+\.\d{3}$/.test(live1.speed) || !/km$/.test(live1.km)) failures.push(`${name}: the live race display (${JSON.stringify([live1, live2])})`);
        if (!(await page.locator('.nfc-clock-panel [data-race-live]').count())) failures.push(`${name}: no live race display on the Eclock tab`);
        // No Club picker: the races of all my clubs are in the Race list.
        if (await page.locator('[data-sticker-club], [data-nfc-club]').count()) failures.push(`${name}: a Club picker still shows`);
        // With no race to show, the live display is hidden (the [hidden] rule beats its layout).
        const hides = await page.evaluate(() => { const b = document.querySelector('[data-scan-box] [data-race-live]'); const was = b.hidden; b.hidden = true; const gone = getComputedStyle(b).display === 'none'; b.hidden = was; return gone; });
        if (!hides) failures.push(`${name}: the live race display shows when hidden`);
        // Both dropdowns start on the latest race (not on "Any open race").
        const picked = await page.evaluate(() => [...document.querySelectorAll('[data-sticker-race],[data-nfc-race]')].map(s => s.value));
        if (openRaces && !(picked.length === 2 && picked[0] && picked[0] === picked[1])) failures.push(`${name}: race dropdowns do not start on the latest race (${JSON.stringify(picked)})`);
        // Check sticker: a wrong code, saved for a bird (PH-ANA-CS3 in CS Race, left by tests/api.cjs).
        await page.selectOption('[data-sticker-race]', { label: await page.$eval('[data-sticker-race]', s => [...s.options].find(o => /^CS Race/.test(o.textContent))?.textContent || '') }).catch(() => {});
        await input.fill('555111');
        await page.click('[data-scan-send]');
        await page.locator('[data-check-open]').click({ timeout: 8000 }).catch(() => failures.push(`${name}: no "Clock anyway – Check sticker" button after a wrong code`));
        await page.selectOption('[data-check-bird]', { label: await page.$eval('[data-check-bird]', s => [...s.options].find(o => /PH-ANA-CS3/.test(o.textContent))?.textContent || '').catch(() => '') }).catch(() => {});
        await page.click('[data-check-save]').catch(() => {});
        await page.waitForFunction(() => /Clocked – Check sticker/.test(document.querySelector('#member-clock-form [data-scan-result]')?.textContent || ''), null, { timeout: 8000 }).catch(() => {});
        const saved = await page.locator('#member-clock-form [data-scan-result]').innerText({ timeout: 8000 }).catch(() => '');
        if (!/Clocked – Check sticker in CS Race/.test(saved) || !/code sent 555111/.test(saved)) failures.push(`${name}: Check sticker save (${saved.replace(/\s+/g, ' ')})`);
        const unit = await page.evaluate(async base => {
          const m = await import(base + 'assets/js/sticker-scan-box.js');
          const crop = m.frameCrop({ boxWidth: 400, boxHeight: 220, videoWidth: 1280, videoHeight: 720, frame: { left: 72, top: 30, width: 256, height: 160 } });
          return [m.sixDigitCode(' 482715 '), m.sixDigitCode('00000126'), m.sixDigitCode('48271'), m.sixDigitCode('ABC123'), Math.round(crop.x), Math.round(crop.y), Math.round(crop.width), Math.round(crop.height)];
        }, new URL('../../../', page.url()).href);
        // 1280x720 shown in 400x220 (cover): scale 0.3125, 2.5 px cut off top and bottom.
        if (JSON.stringify(unit) !== JSON.stringify(['482715', null, null, null, 230, 104, 819, 512])) failures.push(`${name}: code filter / frame crop (${JSON.stringify(unit)})`);
        // One scan in several clubs: also clocked / not clocked lines under the answer.
        const more = await page.evaluate(async base => {
          const m = await import(base + 'assets/js/sticker-scan-box.js');
          const box = document.createElement('div'); box.innerHTML = '<div data-scan-result hidden></div>';
          const data = { also_clocked: [{ race: 'Lipa Derby', club_name: 'Lipa Flyers' }], not_clocked: [{ race: 'Cup', club_name: 'JMB Club', reason: 'not released yet' }] };
          m.showScanResult(box, { status: 'accepted', title: 'Clocked', more: m.scanMoreLines(data) });
          return [...box.querySelectorAll('[data-scan-more] li')].map(li => li.textContent);
        }, new URL('../../../', page.url()).href);
        if (JSON.stringify(more) !== JSON.stringify(['Also clocked in Lipa Derby (Lipa Flyers)', 'Not clocked in Cup (JMB Club): not released yet'])) failures.push(`${name}: also / not clocked lines (${JSON.stringify(more)})`);
      }
      // Overall results (category SUPERSET left by tests/api.cjs): ranked by points then speed.
      if (name === 'member/overall') {
        // The member's own birds only, with the rank among all ranked birds ("#3 of 3").
        await page.locator('[data-mo-row]').first().waitFor({ timeout: 10000 }).catch(() => {});
        const pickText = await page.locator('[data-mo-pick]').evaluate(s => s.options[s.selectedIndex]?.text || '').catch(() => '');
        const rows = await page.locator('.my-overall-table [data-mo-row]').allInnerTexts().catch(() => []);
        if (!/SUPERSET \(SS\)/.test(pickText) || rows.length !== 1 || !/#3 of 3\s+OV-5\s+Sky Loft/.test(rows[0]) || /Alpha Loft|Beta Loft/.test(await page.locator('[data-mo-out]').innerText())) failures.push(`${name}: own bird and rank (${pickText}; ${JSON.stringify(rows)})`);
        await page.fill('[data-mo-search]', 'zzz');
        if (!(await page.locator('[data-mo-nomatch]').isVisible().catch(() => false))) failures.push(`${name}: search with no match`);
        await page.fill('[data-mo-search]', 'ov-5');
        if ((await page.locator('.my-overall-table [data-mo-row]').count()) !== 1) failures.push(`${name}: search by ring`);
        // On a phone: cards in place of the table.
        await page.setViewportSize({ width: 390, height: 800 });
        await page.waitForTimeout(200);
        const look = await page.evaluate(() => ({ cards: [...document.querySelectorAll('.mo-card')].filter(e => e.offsetParent).length, table: [...document.querySelectorAll('.my-overall-table')].some(e => e.offsetParent), standing: document.querySelector('.mo-card [data-mo-standing]')?.textContent, wide: document.documentElement.scrollWidth > innerWidth }));
        await page.setViewportSize({ width: 1300, height: 900 });
        if (look.cards !== 1 || look.table || look.standing !== '#3 of 3' || look.wide) failures.push(`${name}: on a phone, one card (${JSON.stringify(look)})`);
      }
      // Generate sticker: cm or mm, and the border line thickness.
      if (name === 'superadmin/nfc') {
        // A reader typing into the tag box: hex, a 125 kHz reader's 10-digit number or 10 hex
        // characters (EM4100), and a 134.2 kHz reader's 15 digits (FDX-B).
        const typed = [['04:A2:3B:1C:5D:80:11', '04:A2:3B:1C:5D:80:11'], ['0012345678', '00:BC:61:4E'], ['1A00BC6150', '00:BC:61:50'], ['999000123456789', '00:03:8C:95:D7:7D:3D:15']];
        const seen = [];
        for (const [text] of typed) {
          await page.locator('[data-nfc-input]').fill(text);
          await page.locator('[data-nfc-input]').press('Enter');
          await page.waitForTimeout(900);
          seen.push(await page.locator('[data-nfc-status]').innerText().catch(() => ''));
        }
        typed.forEach(([text, id], i) => { if (!seen[i].startsWith(`${id} registered`)) failures.push(`${name}: reader typed ${text}, expected ${id} registered (${seen[i]})`); });
      }
      if (name === 'superadmin/stickers/generate') {
        // A sample sticker shows before generating, and follows the border as it is edited.
        const sampleBorder = async () => page.locator('.sticker-gallery-item.is-sample .sticker-box').first().evaluate(e => getComputedStyle(e).borderTopStyle).catch(() => 'none-found');
        await page.waitForSelector('.sticker-gallery-item.is-sample', { timeout: 5000 }).catch(() => {});
        const sampleBefore = await sampleBorder();
        await page.selectOption('[name=size_unit]', 'mm').catch(() => {});
        await page.fill('[name=border_width]', '0').catch(() => {});
        await page.waitForTimeout(300);
        const sampleNone = await sampleBorder();
        await page.fill('[name=border_width]', '0.18').catch(() => {});
        await page.selectOption('[name=size_unit]', 'cm').catch(() => {});
        if (sampleBefore !== 'solid' || sampleNone !== 'none') failures.push(`${name}: live sample (${JSON.stringify([sampleBefore, sampleNone])})`);
        const read = () => page.evaluate(() => ['size_height', 'size_width', 'border_width'].map(n => document.querySelector(`[name=${n}]`)?.value).join('|') + '|' + document.querySelector('[data-size-summary]')?.textContent.split(':')[0]);
        await page.selectOption('[name=size_unit]', 'cm').catch(() => {});
        const inCm = await read();
        await page.selectOption('[name=size_unit]', 'mm').catch(() => {});
        await page.fill('[name=border_width]', '2').catch(() => {});
        const tooThick = await page.locator('[data-size-summary]').innerText().catch(() => '');
        await page.fill('[name=border_width]', '0.4').catch(() => {});
        const inMm = await read();
        const before = await page.locator('[data-size-summary]').innerText().catch(() => '');
        await page.fill('[name=barcode_space]', '1.5').catch(() => {});
        const wider = await page.locator('[data-size-summary]').innerText().catch(() => '');
        // The space is kept on the logo side of the clocking label too, so it needs room there.
        await page.fill('[name=barcode_space]', '2.5').catch(() => {});
        const noRoom = await page.locator('[data-size-summary]').innerText().catch(() => '');
        await page.fill('[name=barcode_space]', '9').catch(() => {});
        const tooWide = await page.locator('[data-size-summary]').innerText().catch(() => '');
        await page.fill('[name=barcode_space]', '1').catch(() => {});
        const closer = await page.locator('[data-size-summary]').innerText().catch(() => '');
        await page.fill('[name=barcode_space]', '').catch(() => {});
        if (!/Barcodes 23\.96/.test(before) || !/Barcodes 24\.6 and 20\.1\b/.test(wider) || !/whole stub must be at least/.test(noRoom) || !/Barcodes 25\.6\b/.test(closer) || !/Space between barcode and border must be 0\.5 mm to 5 mm/.test(tooWide)) failures.push(`${name}: barcode space (${JSON.stringify([before, wider, noRoom, closer, tooWide])})`);
        // Space top and bottom: the barcode gets shorter; too much is refused; Auto as before.
        await page.selectOption('[name=size_unit]', 'mm').catch(() => {});
        await page.fill('[name=pad_top]', '0.3').catch(() => {});
        const padSame = await page.locator('[data-size-summary]').innerText().catch(() => '');
        const bottomCopied = await page.inputValue('[name=pad_bottom]').catch(() => '');
        await page.fill('[name=pad_top]', '1').catch(() => {});
        const padBig = await page.locator('[data-size-summary]').innerText().catch(() => '');
        await page.uncheck('[name=pad_same]').catch(() => {});
        await page.fill('[name=pad_top]', '0.4').catch(() => {});
        await page.fill('[name=pad_bottom]', '0').catch(() => {});
        const padApart = await page.locator('[data-size-summary]').innerText().catch(() => '');
        const tdPad = await page.locator('.sticker-gallery-item .sticker-box td').first().evaluate(e => [getComputedStyle(e).paddingTop, getComputedStyle(e).paddingBottom].join(' ')).catch(() => '');
        await page.check('[name=pad_same]').catch(() => {});
        await page.fill('[name=pad_top]', '').catch(() => {});
        const padAuto = await page.locator('[data-size-summary]').innerText().catch(() => '');
        if (!/× 1\.56 mm/.test(padSame) || bottomCopied !== '0.3' || !/Space top and bottom 1 mm is too big for a 5 mm high sticker/.test(padBig) || !/× 1\.76 mm/.test(padApart) || !/^[1-9][\d.]*px 0px$/.test(tdPad) || !/× 2\.16 mm/.test(padAuto))
          failures.push(`${name}: space top and bottom (${JSON.stringify([padSame, bottomCopied, padBig, padApart, tdPad, padAuto])})`);
        await page.selectOption('[name=font_size]', '6').catch(() => {});
        const font6 = await page.locator('[data-size-summary]').innerText().catch(() => '');
        await page.selectOption('[name=font_size]', '14').catch(() => {});
        const font14 = await page.locator('[data-size-summary]').innerText().catch(() => '');
        await page.selectOption('[name=font_size]', '').catch(() => {});
        const fontAuto = await page.locator('[data-size-summary]').innerText().catch(() => '');
        if (!/text 6 pt\./.test(font6) || !/Font size 14 pt is too big for a 5 mm high sticker/.test(font14) || !/text 4\.5 pt \(Auto\)/.test(fontAuto)) failures.push(`${name}: font size (${JSON.stringify([font6, font14, fontAuto])})`);
        await page.selectOption('[name=size_unit]', 'cm').catch(() => {});
        await page.fill('[name=border_width]', '0.018').catch(() => {});
        // Generate works with the default border (0.018 cm is not a multiple of the arrow step).
        await page.fill('[name=quantity]', '2').catch(() => {});
        await page.uncheck('[name=register_stickers]').catch(() => {});
        await page.click('.sticker-generate-button').catch(() => {});
        const made = await page.locator('.sticker-gallery-item').count().then(async n => n || (await page.waitForSelector('.sticker-gallery-item', { timeout: 5000 }).then(() => 1).catch(() => 0)));
        if (!made) failures.push(`${name}: Generate did nothing with the default border`);
        if (inCm !== '0.5|6.3|0.018|6.3 × 0.5 cm' || inMm !== '5|63|0.4|63 × 5 mm' || !/Border line must be 0 mm to 1 mm/.test(tooThick)) failures.push(`${name}: units and border (${JSON.stringify([inCm, inMm, tooThick])})`);
      }
      // Entry remarks: SS is linked to SUPERSET (tests/api.cjs), shown with its laps; it cannot be deleted.
      if (name === 'admin/remarks') {
        const row = page.locator('[data-remark]').filter({ hasText: /^SS/ }).first();
        const text = await row.innerText({ timeout: 5000 }).catch(() => '');
        const chips = await row.locator('[data-overall-chip]').allInnerTexts().catch(() => []);
        const unlink = await row.locator('[data-overall-unlink]').count();
        const locked = await row.locator('[data-delete]').isDisabled().catch(() => false);
        if (!/🏆 SUPERSET · 3 laps · min 800 m\/min/.test(text) || chips.length !== 1 || unlink !== 1 || !locked) failures.push(`${name}: SS → SUPERSET link (${JSON.stringify([text, chips, unlink, locked])})`);
      }
      // Race entries: the remark linked to an overall category is marked with its name.
      if (name === 'admin/entries') {
        const mark = await page.locator('.entry-remarks-options label.is-overall').allInnerTexts().catch(() => []);
        if (!mark.some(t => /SS\s*🏆 SUPERSET/.test(t))) failures.push(`${name}: SS not marked 🏆 SUPERSET (${JSON.stringify(mark)})`);
      }
      if (name === 'admin/overall') {
        const rows = await page.locator('[data-ov-row]').allInnerTexts().catch(() => []);
        const flags = await page.locator('[data-ov-flags]').innerText({ timeout: 5000 }).catch(() => '');
        if (rows.length !== 4 || !/^1\s+Alpha Loft\s+OV-1\s+1,000\.000\s+1\.0\s+900\.000\s+1\.3\s+2\.3\s+1,900\.000/.test(rows[0]) || !/^2\s+Beta Loft/.test(rows[1])) failures.push(`${name}: results table (${JSON.stringify(rows)})`);
        if (!/Alpha Loft\) and OV-1 \(Delta Loft/.test(flags)) failures.push(`${name}: ring under two lofts not flagged (${flags})`);
        // On a phone: the same table as on a computer (scrolls left to right), not cards.
        const phone = await browser.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, storageState: await context.storageState() });
        const pp = await phone.newPage();
        await pp.goto(`${BASE}/pages/admin/overall/index.html`);
        await pp.locator('.overall-table').first().waitFor({ timeout: 10000 }).catch(() => {});
        const look = await pp.evaluate(() => [...document.querySelectorAll('.overall-summary, .overall-table')].map(t => {
          const tr = t.querySelector('tbody tr');
          return `${t.className}:${getComputedStyle(t.tHead).display}/${tr && getComputedStyle(tr).display}/${tr && getComputedStyle(tr).boxShadow}`;
        }));
        if (look.length !== 2 || look.some(x => !/:table-header-group\/table-row\/none$/.test(x))) failures.push(`${name}: on a phone the results are not a plain table (${look.join(' | ')})`);
        await phone.close();
        // The category's birds: the remark linked on Entry remarks (SS), shown read-only here.
        const remarkBox = await page.locator('[data-ov-remark]').innerText({ timeout: 5000 }).catch(() => '');
        if (!/SS/.test(remarkBox) || !/Entry remarks/.test(remarkBox) || await page.locator('[data-ov-form] [name=code]').count()) failures.push(`${name}: linked remark shown (${remarkBox})`);
        // Minimum speed for all laps fills every lap; one lap changed by hand clears it.
        const cutoffs = () => page.locator('[data-ov-form] [data-lap-cutoff]').evaluateAll(xs => xs.map(x => x.value).join(' '));
        const min0 = await page.locator('[data-ov-form] [name=pmin]').inputValue();
        await page.fill('[data-ov-form] [name=pmin]', '700');
        const c1 = await cutoffs();
        await page.locator('[data-ov-form] [data-lap-cutoff]').first().fill('650');
        const min1 = await page.locator('[data-ov-form] [name=pmin]').inputValue();
        const head = await page.locator('.overall-laps thead').innerText();
        if (min0 !== '800' || c1 !== '700 700 700' || min1 !== '' || !/Minimum speed/i.test(head)) failures.push(`${name}: minimum speed for all laps (${JSON.stringify([min0, c1, min1, head])})`);
        // Points per lap: Increase each lap fills 1.1, 1.2, 1.3; Add lap goes on (1.4); removing a
        // lap renumbers; a lap's points typed by hand switch to Custom. (Not saved.)
        const lapPoints = () => page.locator('[data-ov-form] [data-lap-points]').evaluateAll(xs => xs.map(x => x.value).join(' '));
        await page.locator('[data-ov-form] [name=pmode]').selectOption('increase');
        await page.fill('[data-ov-form] [name=pstart]', '1.1');
        await page.fill('[data-ov-form] [name=pstep]', '0.1');
        const p1 = await lapPoints();
        await page.locator('[data-ov-form] [data-lap-add]').click();
        const p2 = await lapPoints();
        await page.locator('[data-ov-form] [data-lap-remove]').first().click();
        const p3 = await lapPoints();
        await page.locator('[data-ov-form] [data-lap-points]').nth(1).fill('2');
        const mode = await page.locator('[data-ov-form] [name=pmode]').inputValue(), p4 = await lapPoints();
        if (p1 !== '1.1 1.2 1.3' || p2 !== '1.1 1.2 1.3 1.4' || p3 !== '1.1 1.2 1.3' || mode !== 'custom' || p4 !== '1.1 2 1.3') failures.push(`${name}: points per lap (${JSON.stringify([p1, p2, p3, mode, p4])})`);
      }
      if (/results$/.test(name)) {
        const look = await page.evaluate(() => ({ cards: [...document.querySelectorAll('.result-card')].filter(e => e.offsetParent).length,
          tables: [...document.querySelectorAll('.has-result-cards > .table-scroll')].filter(e => e.offsetParent).length }));
        if (look.cards || !look.tables) failures.push(`${name}: on a laptop the results should be the table, not cards (${JSON.stringify(look)})`);
      }
      if (wholeLoads.length) failures.push(`${name}: loads every ${[...new Set(wholeLoads)].join(' and ')} row (no race filter)`);
      console.log(`${failures.some(f => f.startsWith(name)) ? '✗' : '✓'} ${role} ${name}`);
    }
    await context.close();
  }
  await browser.close();
  if (failures.length) { console.log('\nFAILURES:\n' + failures.map(f => ' - ' + f).join('\n')); process.exit(1); }
  console.log('\nAll pages open.');
})();
