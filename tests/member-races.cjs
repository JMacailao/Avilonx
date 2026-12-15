// The races list of all my clubs (assets/js/member-races.js): the exact words.
// Run by tests/run.sh with node; no server needed.
const path = require('path');
const failures = [];
const same = (got, want, what) => { if (JSON.stringify(got) !== JSON.stringify(want)) failures.push(`${what}: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`); };

(async () => {
  const m = await import(path.join(__dirname, '../assets/js/member-races.js'));
  const races = [
    { race_id: 5, club_id: 2, club_name: 'Lipa Flyers', name: 'Sunday Race', status: 'open', race_date: '2026-12-07', entries: [] },
    { race_id: 6, club_id: 1, club_name: 'JMB Club', name: 'Cup', status: 'draft', race_date: null, entries: [] },
    { race_id: 7, club_id: 1, club_name: 'JMB Club', name: 'Derby', status: 'closed', race_date: '2026-11-30', entries: [] },
  ];
  same(m.raceLine(races[0]), 'Sunday Race · Lipa Flyers · Dec 7 · Open', 'race line');
  same(m.raceLine(races[1]), 'Cup · JMB Club · Release not set · Draft', 'race line without a release');
  same(m.raceLine(races[2]), 'Derby · JMB Club · Nov 30 · Closed', 'closed race line');
  same(m.sameDayText({ race_date: '2026-12-07', clubs: ['JMB Club', 'Lipa Flyers'], race_count: 2 }), 'Dec 7: 2 races (JMB Club, Lipa Flyers). One scan clocks both.', 'same-day notice');
  same(m.sameDayText({ race_date: '2026-12-07', clubs: ['A', 'B', 'C'], race_count: 3 }), 'Dec 7: 3 races (A, B, C). One scan clocks all.', 'same-day notice, three clubs');
  same(m.alsoInText({ also_in: [{ club_name: 'Lipa Flyers', race_name: 'Lipa Derby' }] }), 'Also in: Lipa Flyers · Lipa Derby', 'also in');
  same(m.alsoInText({ also_in: [{ club_name: 'A', race_name: 'X' }, { club_name: 'B', race_name: 'Y' }] }), 'Also in: A · X; B · Y', 'also in, two');
  same(m.alsoInText({ also_in: [] }), '', 'also in, none');
  same(m.filterRaces(races, 1).map(r => r.race_id), [6, 7], 'filter one club');
  same(m.filterRaces(races, null).length, 3, 'all clubs');
  same(m.filterRaces(races, '1').map(r => r.race_id), [6, 7], 'filter one club, id as text');
  same(m.clubToggleText(false, 'JMB Club'), 'Show all my clubs', 'toggle: main club shown');
  same(m.clubToggleText(true, 'JMB Club'), 'Show only JMB Club', 'toggle: all clubs shown');
  if (failures.length) { console.log('FAILURES:\n' + failures.map(f => ' - ' + f).join('\n')); process.exit(1); }
  console.log('Member races words: OK');
})().catch(e => { console.log('FAILURES:\n - ' + e.message); process.exit(1); });
