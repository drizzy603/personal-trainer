// 144: the lifts' numbers and sentences on Progress, each a thing the page said that was not so (before web 20261223-20):
// - L1: the opened Strength curve is in the unit of its row (it was drawn in lb for a kg owner).
// - L2: `4w` compares the newest point with the newest one 28 to 56 days before it, and with none there no change is
//   shown (it took any older point, months old too).
// - L3: a block row's `now` is the heaviest load logged in this round; nothing logged in it: `not logged yet`, no gain, an
//   empty bar; a lift planned with no load has no start to have gained from, and sets saved with no load are no fall. The
//   gain is the difference of the two figures as shown.
// - L4: one count of records, the ledger's (_recordsIn): the month, the week on Today and its poster, the Sunday recap, the
//   review and what the coach is told, the bars' dots and the day sheet follow an edit, a delete and a move; the finished
//   workout's share card and Compare too (from web 20261224-12: they went on praising a typing error put right). The
//   stamps it was filed with are left alone.
// - L5: `● PR WEEK` only with a dot in sight.
// - L6: the bench and squat charts read every workout that holds the lift, one point a workout, and say `top set`.
// - L7: the volume charts wear the days' own names, days 6 and 7 too.
// - L8: a fall is not drawn as a rise, in both rooms.
// - L9: the goals' best is the record.
// - L10: one workout is one estimate, its best set, rounded once; the change over a chart is between the figures shown.
// - L11: the Monday review counts the days trained, or the planned days done where that is more, not the logs.
// - L12: a lift stands still since the day its best was set (web 20261225-4: it was counted from the last day that best was
//   done again, so a best of 67 days ago read "No new peak in 39 days").
// - same: on a year nobody edited every month, week and day counts the records its workouts were filed with.
// FP144_PAGE=<file> runs the cases on another page text, to show which fail on an older page; FP144_ONLY=<regex> runs
// some of them: neither is ever a pass of the spec. What else a change moves on the tab: tools/page-beside.js.
const { boot, assert, run, SEED } = require('../lib/harness');

const PAGE = process.env.FP144_PAGE ? require('fs').readFileSync(process.env.FP144_PAGE, 'utf8') : null;
const ONLY = process.env.FP144_ONLY ? new RegExp(process.env.FP144_ONLY) : null;
if (PAGE || ONLY) { process.exitCode = 1; process.on('exit', () => console.error('  FP144_PAGE or FP144_ONLY is set: not a pass of spec 144')); }

// One case at a time: each starts its own browser.
let _chain = Promise.resolve();
function serial(name, fn) {
  if (ONLY && !ONLY.test(name)) return;
  const prev = _chain;
  let done;
  _chain = new Promise((r) => { done = r; });
  run(name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const J = JSON.stringify;
const eq = (got, want, what) => assert(J(got) === J(want), what + ': ' + J(got) + ', not ' + J(want));

// ── Days: the page's clock is set, so a month or a week never turns under a case ─────────────────────────────────────
const WED = new Date(2026, 10, 18, 12), SUN = new Date(2026, 10, 22, 18), MON = new Date(2026, 10, 23, 12);
const isoOf = (d) => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
const day = (n, from) => { const d = new Date(from || WED); d.setHours(12, 0, 0, 0); d.setDate(d.getDate() + n); return isoOf(d); };
const monday = (from) => day(-((new Date(from || WED).getDay() + 6) % 7), from);
const at = (iso, h) => new Date(iso + 'T' + (h || '10') + ':00:00').getTime();

// A logged workout: {lift: [[load, reps], ...]}; a lift named twice is given as a list of [name, sets].
function work(date, type, lifts, o) {
  const rows = Array.isArray(lifts) ? lifts : Object.entries(lifts);
  return Object.assign({ id: at(date), date, type, week: 1, note: '', prs: [],
    exercises: rows.map(([name, s]) => ({ name, sets: s.length, reps: s.map((x) => x[1]), weight: Math.max(...s.map((x) => x[0])), weightLog: s.map((x) => x[0]), rpe: 8, rpeLog: s.map(() => 8) })) }, o || {});
}
const newest = (list) => J(list.slice().sort((a, b) => b.id - a.id));
// The demo programme (12 weeks; weeks 5 to 8 are BUILD, bench 157.5 to 165) in week `week`; o.edit changes it.
function base(o = {}) {
  const r = JSON.parse(SEED.kt_routine);
  if (o.edit) o.edit(r);
  return Object.assign({ kt_routine: J(r), kt_week: String(o.week || 6), kt_week_monday: monday(o.from), kt_sessions: '[]', kt_prs: '{}', kt_weights: '{}', kt_runs: '[]', kt_sports: '[]', kt_bw: '[]' }, o.seed || {});
}

// ── The page ─────────────────────────────────────────────────────────────────
async function open(seed, o = {}) {
  const app = await boot(Object.assign(PAGE ? { html: PAGE } : {}, { seed, clock: { time: o.now || WED }, init: 'Math.random = function () { return 0.3; };' }, o.boot || {}));
  const p = app.page;
  p.setDefaultTimeout(5000);
  app.txt = (sel) => p.$eval(sel, (e) => e.innerText.replace(/\s+/g, ' ').trim());
  app.raw = (sel) => p.$eval(sel, (e) => e.textContent.replace(/\s+/g, ' ').trim());
  app.has = async (sel) => !!(await p.$(sel));
  app.progress = () => p.click('.tab[data-tab="progress"]');
  app.toast = () => p.evaluate(() => { const t = document.getElementById('toast'); return t.classList.contains('show') ? t.textContent : ''; });
  // the card of Progress whose label starts with these words, as {lbl, val, delta, svg: its words}
  app.card = (lbl) => p.evaluate((lbl) => {
    const c = [...document.querySelectorAll('#screen .chart-card')].find((x) => { const l = x.querySelector('.chart-lbl,h2'); return l && l.textContent.trim().indexOf(lbl) === 0; });
    if (!c) return null;
    const t = (s) => { const e = c.querySelector(s); return e ? e.textContent.trim() : ''; };
    return { lbl: t('.chart-lbl'), val: t('.chart-val') + t('.chart-unit'), delta: t('.chart-delta'), points: c.querySelectorAll('svg circle[onclick]').length, taps: [...c.querySelectorAll('svg circle[onclick]')].map((e) => (/· ([^']+)'/.exec(e.getAttribute('onclick')) || [])[1]) };
  }, lbl);
  // a row of the Strength card: its figure, and what stands under it
  app.lift = (n) => p.evaluate((n) => { const r = [...document.querySelectorAll('#screen [data-n]')].find((x) => x.dataset.n === n); if (!r) return null; const c = r.lastElementChild; return [c.children[0].textContent.trim(), c.children[1] ? c.children[1].textContent.replace(/\s+/g, ' ').trim() : '']; }, n);
  // a row of the block: [name, gain, start, now]
  app.block = (n) => p.evaluate((n) => { const r = [...document.querySelectorAll('#screen .lift-row')].find((x) => x.querySelector('.lift-name').textContent === n); if (!r) return null; const d = r.querySelector('.lift-delta'), m = r.querySelectorAll('.lift-meta span'); return [n, d ? d.textContent : '', m[0].textContent, m[1].textContent]; }, n);
  app.goal = (n) => p.evaluate((n) => { const e = [...document.querySelectorAll('#screen .chart-card div')].find((x) => !x.children.length && x.textContent === n && x.nextElementSibling); return e ? e.nextElementSibling.textContent : ''; }, n);
  // the month's three figures under the Activity card
  app.month = () => p.$$eval('#screen .kt-cal-stat', (a) => a.map((e) => e.querySelector('b').textContent + ' ' + e.querySelector('span').textContent));
  // a day's sheet opened from its block: [the badge of each workout, the lifts that wear PR]
  app.day = async (iso) => {
    await p.click('#screen .cal-day[data-date="' + iso + '"]');
    const r = await p.$eval('#calDayOverlay', (o) => [[...o.querySelectorAll('.kt-cd-pr')].map((e) => e.textContent), [...o.querySelectorAll('.hist-ex-name')].filter((e) => e.querySelector('span:not(.kt-first)')).map((e) => e.firstChild.textContent.trim())]);
    return r;
  };
  app.shut = () => p.click('#calDayOverlay .kt-sheet-x');
  app.dots = () => p.evaluate(() => ({ dots: [...document.querySelectorAll('#screen .kt-bars .bar')].map((b, i) => (b.querySelector('.pr-dot') ? i : -1)).filter((i) => i >= 0), says: /PR WEEK/.test(document.getElementById('screen').textContent) }));
  await p.waitForFunction(() => !coachCardLoading);
  return app;
}
async function using(seed, o, fn) {
  const app = await open(seed, o);
  try { await fn(app, app.page); assert(!app.errors.length, 'no page error: ' + app.errors.join(' | ')); } finally { await app.close(); }
}
const BP = 'Bench Press';
const push = (n, w, r, o) => work(day(n), 'Push', { [BP]: [[w, r || 1]] }, o);

// ── L1 ───────────────────────────────────────────────────────────────────────
const KG3 = () => newest([push(-15, 198.4, 1), push(-8, 203.9, 1), push(-1, 209.4, 1)]);   // 90, 92.5 and 95 kg
serial('L1: the opened curve is in the unit of its row, kg as lb', async () => {
  for (const [unit, want] of [['kg', ['98 kg', ['93', '95.5', '98']]], ['lb', ['216 lb', ['205', '211', '216']]]]) {
    await using(base({ seed: { kt_sessions: KG3(), kt_unit_w: unit } }), {}, async (app, p) => {
      await app.progress();
      eq((await app.lift(BP))[0], want[0], unit + ': the row');
      await p.click('#screen [data-n="' + BP + '"]');
      const c = await p.$eval('#screen [data-n="' + BP + '"] + div', (e) => ({ last: [...e.querySelectorAll('text')].map((t) => t.textContent), taps: [...e.querySelectorAll('circle[onclick]')].length }));
      await p.$$eval('#screen [data-n="' + BP + '"] + div circle[onclick]', (a) => a[a.length - 1].dispatchEvent(new MouseEvent('click', { bubbles: true })));
      const last = want[0].split(' ')[0];
      assert(c.taps === 3 && c.last.indexOf(last) >= 0, unit + ': the curve ends at the row\'s ' + last + ': ' + J(c.last));
      assert(new RegExp('· ' + last + '$').test(await app.toast()), unit + ': its last point says ' + last + ': ' + await app.toast());
    });
  }
});

// ── L2 ───────────────────────────────────────────────────────────────────────
serial('L2: 4w compares with the newest point 28 to 56 days before the newest one, else no change is shown', async () => {
  const e1 = (w) => Math.round(w * 31 / 3) / 10, diff = (a, b) => Math.round(Math.abs(e1(a) - e1(b)) * 10) / 10;
  const rows = [
    ['months apart: nothing to compare with', [[-200, 150], [-190, 160], [-3, 200]], ''],
    ['three logs in twelve days: too early', [[-12, 180], [-6, 190], [0, 200]], ''],
    ['28 days before the newest log, not before today', [[-40, 180], [-29, 190], [-6, 200]], '↑' + diff(200, 180) + ' 4w'],
    ['28 days counts', [[-90, 150], [-29, 190], [-1, 200]], '↑' + diff(200, 190) + ' 4w'],
    ['27 days does not', [[-90, 150], [-28, 190], [-1, 200]], ''],
    ['56 days counts', [[-90, 150], [-57, 210], [-1, 200]], '↓' + diff(210, 200) + ' 4w'],
    ['57 days does not', [[-90, 150], [-58, 210], [-1, 200]], ''],
    ['the same load then and now', [[-35, 200], [-10, 190], [-1, 200]], '— 4w'],
  ];
  for (const [what, logs, want] of rows) {
    await using(base({ seed: { kt_sessions: newest(logs.map(([n, w]) => push(n, w, 1))) } }), {}, async (app) => {
      await app.progress();
      eq(await app.lift(BP), [Math.round(e1(200)) + ' lb', want], what);
    });
  }
});

// ── L3 ───────────────────────────────────────────────────────────────────────
const round2 = (o) => Object.assign({}, o, { edit: (r) => { r.cycle = 2; r.startedAt = at(day(-15), '00'); } });   // week 3, begun two Mondays ago
serial('L3: a block row\u2019s now is this round\u2019s heaviest', async () => {
  const old = [push(-60, 225, 3), push(-50, 220, 5)];
  const at3 = (logs) => base(round2({ week: 3, seed: { kt_sessions: newest(old.concat(logs)) } }));
  await using(at3([push(-9, 150, 5), push(-2, 155, 5)]), {}, async (app) => {
    await app.progress(); eq(await app.block(BP), [BP, '+7.5 lb', '147.5 lb start', '155 lb now'], 'a lighter round after 225');
  });
  await using(at3([push(-9, 140, 5)]), {}, async (app) => {
    await app.progress(); eq(await app.block(BP), [BP, '-7.5 lb', '147.5 lb start', '140 lb now'], 'under the start of the block');
  });
  await using(at3([]), {}, async (app) => {
    await app.progress(); eq(await app.block(BP), [BP, '', '147.5 lb start', 'not logged yet'], 'nothing logged in this round');
    eq(await app.page.$$eval('#screen .lift-fill', (a) => a.map((e) => e.style.width)), ['0%', '0%', '0%'], 'and an empty bar');
  });
  // a first round: what was logged before week 1 is not of it, whatever the spelling of the lift counts, the old shape too
  await using(base({ week: 2, seed: { kt_sessions: newest([push(-30, 200, 3), work(day(-3), 'Pull', { 'Bench Press (Top Set)': [[152.5, 3]] })]) } }), {}, async (app) => {
    await app.progress(); eq(await app.block(BP), [BP, '+5 lb', '147.5 lb start', '152.5 lb now'], 'a first round, logged on another day under another spelling');
  });
  const nested = work(day(-2), 'Push', {}); nested.exercises = [{ name: BP, sets: [{ reps: 3, weight: 160 }, { reps: 0, weight: 190 }] }];
  await using(base({ week: 2, seed: { kt_sessions: newest([nested]) } }), {}, async (app) => {
    await app.progress(); eq(await app.block(BP), [BP, '+12.5 lb', '147.5 lb start', '160 lb now'], 'the old shape; a set with no reps is no lift');
  });
  // a programme that starts next Monday, and a lift that carries only its owner
  await using(base({ week: 1, edit: (r) => { r.weeks.forEach((w) => { w.pull = [{ name: 'Pull-Up', sets: 3, reps: 8, weight: 0, isMain: true }]; }); }, seed: { kt_week_monday: day(5), kt_sessions: newest([push(-2, 200, 3)]) } }), {}, async (app) => {
    await app.progress();
    eq([await app.block(BP), await app.block('Pull-Up')], [[BP, '', '147.5 lb start', 'not logged yet'], ['Pull-Up', '', 'BW start', 'not logged yet']], 'before the programme starts');
  });
  // a lift the plan leaves to the owner has no start: what is logged is no gain on nothing; a lift that began at
  // bodyweight has one; sets saved with no load say so
  const own = (logs) => base({ week: 2, edit: (r) => { r.weeks.forEach((w) => { w.push.forEach((e) => { if (e.isMain) e.weight = 0; }); w.pull = [{ name: 'Pull-Up', sets: 3, reps: 8, weight: 0, isMain: true }]; }); }, seed: { kt_sessions: newest(logs.concat(work(day(-3), 'Legs', { 'Back Squat': [[200, 5]] }))) } });
  await using(own([]), {}, async (app) => {
    await app.progress(); eq([await app.block(BP), await app.block('Pull-Up')], [[BP, '', 'no load planned', 'not logged yet'], ['Pull-Up', '', 'BW start', 'not logged yet']], 'no load planned, nothing logged');
  });
  await using(own([push(-2, 135, 5), work(day(-1), 'Pull', { 'Pull-Up': [[25, 5]] })]), {}, async (app) => {
    await app.progress(); eq([await app.block(BP), await app.block('Pull-Up')], [[BP, '', 'no load planned', '135 lb now'], ['Pull-Up', '+25 lb', 'BW start', '25 lb now']], 'no load planned, then logged');
  });
  await using(at3([push(-2, 0, 5), work(day(-1), 'Pull', { 'Pull-Up': [[0, 9]] })]), {}, async (app) => {
    await app.progress(); eq(await app.block(BP), [BP, '', '147.5 lb start', 'no load logged'], 'sets saved with no load');
  });
});
// the coach's tool files a lift told without a load as 0; for a pull-up that is a real log
serial('L3: a lift saved with no load is no fall', async () => {
  const pulls = (r) => { r.weeks.forEach((w) => { w.pull = [{ name: 'Pull-Up', sets: 3, reps: 8, weight: 0, isMain: true }]; }); };
  await using(base({ edit: pulls }), {}, async (app, p) => {
    await p.evaluate(async (date) => { for (const [type, name] of [['Push', 'Bench Press'], ['Pull', 'Pull-Up']]) await executeCoachTool('log_session', { type, date, exercises: [{ name, sets: 3, reps: 5 }] }); }, day(-1));
    await app.progress(); eq([await app.block(BP), await app.block('Pull-Up')], [[BP, '', '157.5 lb start', 'no load logged'], ['Pull-Up', '', 'BW start', 'BW now']], 'told to the coach without a load');
  });
  // the block began with another main lift: the start is this week's plan, not "no load planned"
  await using(base({ edit: (r) => { r.weeks[4].push.find((e) => e.isMain).name = 'Overhead Press'; }, seed: { kt_sessions: newest([push(-1, 0, 5)]) } }), {}, async (app) => {
    await app.progress(); eq(await app.block(BP), [BP, '', '160 lb start', 'no load logged'], 'no load, and another lift at the start of the block');
  });
});

serial('L3: a block row\u2019s gain is the difference of the two figures it stands between', async () => {
  const bar = (p) => p.$eval('#screen .lift-row .lift-fill', (e) => e.style.width);
  const kg = (plan, logs) => base({ week: 5, edit: (r) => { r.weeks.forEach((w) => { w.push.find((e) => e.isMain).weight = plan; }); }, seed: { kt_unit_w: 'kg', kt_sessions: newest(logs) } });
  // a workout done in the app, + and - pressed once each: 160 lb goes to 162.6 and to 159.8, all 72.5 kg but the middle one
  await using(kg(160, []), {}, async (app, p) => {
    await p.evaluate(() => { openDeckRunner('Push', true); runnerEngaged = true; runnerStepWeight(2.5); runnerStepWeight(-2.5); runnerCompleteSet(); runnerFinishSession(); });
    eq(await p.evaluate(() => getSessions()[0].exercises[0].weight), 159.8, 'what the steps leave');
    await p.evaluate(() => { switchTab('progress'); });
    eq([await app.block(BP), await bar(p)], [[BP, '', '72.5 kg start', '72.5 kg now'], '4%'], 'the same load, as shown');
  });
  // 27.8 and 27.7 lb are 12.5 kg to the half kilo; the two figures shown are 12.75 apart
  const rows = [[157.1, 184.6, '+12.5 kg', '71.25', '83.75'], [157.1, 184.9, '+12.75 kg', '71.25', '84'], [184.6, 156.9, '-12.75 kg', '83.75', '71'], [160, 160.8, '+0.5 kg', '72.5', '73']];
  for (const [plan, w, gain, from, to] of rows) {
    await using(kg(plan, [push(-1, w, 5)]), {}, async (app) => { await app.progress(); eq(await app.block(BP), [BP, gain, from + ' kg start', to + ' kg now'], plan + ' to ' + w + ' lb'); });
  }
});

// A lighter week is a block of its own in most programmes: against its own light plan every lift read as a big gain.
serial('L3: a block that opens on a lighter week starts at its first working week', async () => {
  const light = (r, w) => { r.weeks[w].bName = 'DELOAD'; ['push', 'pull', 'legs'].forEach((k) => r.weeks[w][k].forEach((e) => { e.weight = Math.round(e.weight * 0.6 / 5) * 5; })); };
  await using(base({ week: 6, edit: (r) => light(r, 4), seed: { kt_sessions: newest([push(-1, 162.5, 5)]) } }), {}, async (app) => {
    await app.progress(); eq(await app.block(BP), [BP, '+2.5 lb', '160 lb start', '162.5 lb now'], 'week 6 of a block whose week 5 was light');
  });
  // a programme that opens on a light week: that week's own load is the start, not a later week's
  const first = JSON.parse(base({ week: 1, edit: (r) => light(r, 0) }).kt_routine).weeks[0].push[0].weight;
  await using(base({ week: 1, monday: MON, edit: (r) => light(r, 0), seed: { kt_sessions: newest([push(-1, first, 5, { week: 1 })]) } }), {}, async (app) => {
    await app.progress(); eq((await app.block(BP)).slice(0, 4), [BP, '', first + ' lb start', first + ' lb now'], 'week 1, itself light');
  });
});
serial('L3: a lighter week shows the working block it ends', async () => {
  const light = (r, w) => { Object.assign(r.weeks[w], { bName: 'DELOAD', block: 9 }); ['push', 'pull', 'legs'].forEach((k) => r.weeks[w][k].forEach((e) => { e.weight = Math.round(e.weight * 0.6 / 5) * 5; })); };
  const label = (app) => app.page.$$eval('#screen .chart-lbl', (a) => (a.map((e) => e.textContent).find((t) => / block · /.test(t)) || '').split(' · ')[0]);
  await using(base({ week: 12, edit: (r) => light(r, 11), seed: { kt_final_since: monday(), kt_sessions: newest([push(-9, 175, 5), push(-2, 105, 5)]) } }), {}, async (app) => {
    await app.progress(); eq([await label(app), await app.block(BP)], ['PEAK block', [BP, '+7.5 lb', '167.5 lb start', '175 lb now']], 'the last week');
  });
  await using(base({ week: 5, edit: (r) => { light(r, 3); light(r, 4); }, seed: { kt_sessions: newest([push(-16, 150, 5), push(-2, 90, 5)]) } }), {}, async (app) => {
    await app.progress(); eq([await label(app), await app.block(BP)], ['BASE block', [BP, '+2.5 lb', '147.5 lb start', '150 lb now']], 'the second lighter week in a row');
  });
  await using(base({ week: 1, edit: (r) => light(r, 0), seed: { kt_sessions: newest([push(-1, 90, 5)]) } }), {}, async (app) => {
    await app.progress(); eq([await label(app), await app.block(BP)], ['DELOAD block', [BP, '', '90 lb start', '90 lb now']], 'with no working week before it, its own');
  });
});

// ── L4 ───────────────────────────────────────────────────────────────────────
// Bench 195 and squat 245 three weeks ago; Tuesday was typed wrong (315 and 405) and took both records' stamps, so
// Thursday's real bench record of 205 was filed without one. Row is a record of Thursday's that was stamped.
const TUE = '2026-11-17', THU = '2026-11-19', FIRST = '2026-10-27', SQ = 'Back Squat';
const typo = () => [
  work(FIRST, 'Push', { [BP]: [[195, 5]], [SQ]: [[245, 5]], 'Barbell Row': [[140, 5]] }, { prs: [BP, SQ, 'Barbell Row'] }),   // the first of each: no record (spec 154)
  work(TUE, 'Push', { [BP]: [[315, 5]], [SQ]: [[405, 5]] }, { prs: [BP, SQ], week: 6 }),
  work(THU, 'Pull', { [BP]: [[205, 5]], 'Barbell Row': [[150, 5]] }, { prs: ['Barbell Row'], week: 6 }),
];
const typoSeed = (o) => base({ week: 6, from: SUN, seed: Object.assign({ kt_sessions: newest(typo()), kt_prs: J({ [BP]: 315, [SQ]: 405, 'Barbell Row': 150 }) }, o || {}) });
// Tuesday's loads put right in Edit sets, as a person does it
async function putRight(app, p) {
  await app.progress();
  await app.day(TUE);
  await p.click('#calDayOverlay button:text-is("Edit sets")');
  await p.fill('#se_0_0_w', '185'); await p.fill('#se_1_0_w', '225');
  await p.click('#sessEditOverlay button:text-is("Save changes")');
}
serial('L4: after a correction the month, the week, the recap and the day sheet count the records there are', () => using(typoSeed(), { now: SUN }, async (app, p) => {
  await app.progress();
  eq([(await app.month())[2], await app.day(TUE)], ['3 PRS', [['2 PRs'], [BP, SQ]]], 'as filed');
  await app.shut();
  await putRight(app, p);
  eq(await p.$eval('#calDayOverlay', (o) => [o.querySelectorAll('.kt-cd-pr').length, o.querySelectorAll('.hist-ex-name span').length]), [0, 0], 'Tuesday\u2019s sheet, still open, has no record');
  await app.shut();
  eq((await app.month())[2], '2 PRS', 'the month');
  eq(await app.day(THU), [['2 PRs'], [BP, 'Barbell Row']], 'Thursday\u2019s bench is the record now');
  await app.shut();
  const recap = await app.card('Sunday');
  assert(recap && /2PRs/i.test(await p.evaluate(() => [...document.querySelectorAll('#screen .chart-card')].find((c) => /this week, wrapped/.test(c.textContent)).textContent)), 'the Sunday recap says 2 PRs');
  await p.click('.tab[data-tab="log"]');
  const wk = () => p.$$eval('#screen .kt-statband > div', (a) => a.map((e) => e.textContent.trim()).filter((t) => /New PR/.test(t)));
  eq(await wk(), ['2New PRs'], 'the week on Today');
  eq(await p.evaluate(() => [_weekStats().prs, _monthStats('2026-11').prs, _monthStats('2026-10').prs]), [2, 2, 0], 'the posters\u2019 models');
  // Thursday deleted, then Undo; then moved into October
  await app.progress(); await app.day(THU);
  await p.click('#calDayOverlay button:text-is("Delete")');
  eq((await app.month())[2], '0 PRS', 'Thursday deleted');
  await p.click('#toast .kt-toast-undo');
  eq((await app.month())[2], '2 PRS', 'Undo');
  await app.day(THU);
  await p.fill('#calDayOverlay .kt-cd-date input', '2026-10-30'); await p.press('#calDayOverlay .kt-cd-date input', 'Enter');
  eq(await p.evaluate(() => [_weekStats().prs, _monthStats('2026-11').prs, _monthStats('2026-10').prs]), [0, 0, 2], 'moved to October');
}));
serial('L4: the review and what the coach is told name the records there are, each at its own load', () => using(typoSeed(), { now: MON }, async (app, p) => {
  await putRight(app, p); await app.shut();
  // a heavier bench this Monday is not last week's record
  await p.evaluate((x) => { lsSet('kt_sessions', [x].concat(getSessions())); recomputePRs(); render(); }, work('2026-11-23', 'Push', { [BP]: [[210, 5]] }, { prs: [BP] }));
  const msg = await p.evaluate(() => _buildWeekReviewMsg());
  assert(/PRs: Bench Press 205 lb; Barbell Row 150 lb\./.test(msg), 'the message: ' + msg);
  await p.evaluate(() => { startWeeklyReview(); });
  assert(/RECORDS ?Bench Press 205 lb, Barbell Row 150 lb/.test(await app.raw('#weekReviewOverlay')), 'the sheet: ' + await app.raw('#weekReviewOverlay'));
}));
serial('L4: the share card and Compare of a workout put right have its records no more', () => using(typoSeed(), { now: SUN }, async (app, p) => {
  await putRight(app, p); await app.shut();
  eq(await p.evaluate((d) => getSessions().filter((s) => s.date === d)[0].prs, TUE), [BP, SQ], 'the stamps are left alone');
  const said = (d) => p.evaluate((x) => { const s = getSessions().filter((y) => y.date === x)[0]; return [_cmpLiftStats(s).prN, _shareCardModel(s).records.map((r) => r.name)]; }, d);
  eq([await said(TUE), await said(THU)], [[0, []], [2, [BP, 'Barbell Row']]], 'Compare and the share card, Tuesday and Thursday');
}));
serial('L4: the dots stand over the weeks with a record', () => using(typoSeed({ kt_sessions: newest([
  work(day(-90), 'Push', { [BP]: [[185, 5]] }, { prs: [BP] }), work(day(-30), 'Push', { [BP]: [[195, 5]] }, { prs: [BP] }), work(day(-16), 'Push', { [BP]: [[190, 5]] }, { prs: [BP] }), work(day(-9), 'Push', { [BP]: [[200, 5]] })]) }), { now: WED }, async (app) => {
  await app.progress();
  // today is a Wednesday, the last bar this week's: 30 days ago is bar 3 (from 0), 16 days ago 5, 9 days ago 6
  eq(await app.dots(), { dots: [3, 6], says: true }, 'the weeks of the two records, not of the stamp that is none');
}));

// ── L5 ───────────────────────────────────────────────────────────────────────
serial('L5: PR WEEK is named only with a dot in sight', async () => {
  const none = (n, w) => push(n, w, 5);
  const rows = [
    ['a record three months ago, none since', [none(-90, 200), none(-16, 190), none(-9, 190)], { dots: [], says: false }],
    ['a record this week only: its bar wears its figure, no dot', [none(-90, 200), none(-9, 190), none(-1, 205)], { dots: [], says: false }],
    ['a record last week', [none(-90, 200), none(-16, 190), none(-9, 205)], { dots: [6], says: true }],
  ];
  for (const [what, logs, want] of rows) {
    logs.forEach((s, i) => { if (i === 0 || s.exercises[0].weight === 205) s.prs = [BP]; });
    await using(base({ seed: { kt_sessions: newest(logs) } }), {}, async (app) => { await app.progress(); eq(await app.dots(), want, what); });
  }
});

// ── L6 ───────────────────────────────────────────────────────────────────────
serial('L6: the bench and squat charts read every workout that holds the lift, its top set', async () => {
  const logs = [
    work(day(-22), 'Pull', { [BP]: [[180, 5]] }), work(day(-15), 'Day6', { 'Paused Bench Press': [[185, 5]], [SQ]: [[245, 5]] }),
    work(day(-8), 'Push', [['Bench Press (Top Set)', [[205, 3]]], ['Bench Press (Backoff)', [[175, 8], [175, 8]]]]),
    work(day(-1), 'Arms', { [SQ]: [[250, 5], [255, 2], [275, 0]] })];
  await using(base({ seed: { kt_sessions: newest(logs) } }), {}, async (app) => {
    await app.progress();
    eq(await app.card(BP), { lbl: BP + ' · top set', val: '205lb', delta: '↑ +25 lb total', points: 3, taps: ['180', '185', '205'] }, 'bench');
    eq(await app.card(SQ), { lbl: SQ + ' · top set', val: '255lb', delta: '↑ +10 lb total', points: 2, taps: ['245', '255'] }, 'squat');
  });
  await using(base({ seed: { kt_sessions: newest(Array.from({ length: 14 }, (_, i) => work(day(-1 - 3 * i), i % 2 ? 'Push' : 'Pull', { [BP]: [[200 - i, 5]] }))) } }), {}, async (app) => {
    await app.progress(); eq((await app.card(BP)).taps, ['191', '192', '193', '194', '195', '196', '197', '198', '199', '200'], 'the last ten, oldest first');
  });
});

// ── L7 ───────────────────────────────────────────────────────────────────────
serial('L7: the volume charts wear the days\u2019 own names, days 6 and 7 too', async () => {
  const names = (p) => p.evaluate(() => { const c = [...document.querySelectorAll('#screen .chart-card')].find((x) => /^Volume · total/.test((x.querySelector('.chart-lbl') || {}).textContent || '')); return c ? [...c.querySelectorAll('svg')].map((s) => s.previousElementSibling.textContent) : []; });
  const two = (types) => newest([].concat(...types.map((t, i) => [work(day(-20 + i), t, { [BP]: [[100, 5]] }), work(day(-10 + i), t, { [BP]: [[110, 5]] })])));
  await using(base({ edit: (r) => { r.dayNames = { Push: 'Chest <+> Back', Day6: 'Upper' }; }, seed: { kt_sessions: two(['Push', 'Legs', 'Legs2', 'Day6', 'Day7']) } }), {}, async (app, p) => {
    await app.progress(); eq(await names(p), ['Chest <+> Back', 'Legs', 'Legs B', 'Upper', 'Day 7'], 'named days');
  });
  await using(base({ seed: { kt_sessions: two(['Day7']) } }), {}, async (app, p) => { await app.progress(); eq(await names(p), ['Day 7'], 'day 7 alone'); });
  await using(base({ seed: { kt_sessions: newest([work(day(-3), 'Push', { [BP]: [[100, 5]] })]) } }), {}, async (app, p) => { await app.progress(); eq(await names(p), [], 'one workout draws no line'); });
});

// ── L8 ───────────────────────────────────────────────────────────────────────
serial('L8: a fall and a flat window are plain, a rise is in the action colour, in both rooms', async () => {
  for (const room of ['heavyweight', 'dark']) {
    const seen = [];
    for (const last of [205, 195, 200]) {
      await using(base({ seed: { kt_theme: room, kt_sessions: newest([push(-8, 200, 5), push(-1, last, 5)]) } }), {}, async (app, p) => {
        await app.progress();
        seen.push(await p.evaluate(() => { const v = (n) => { const d = document.createElement('div'); d.style.color = 'var(' + n + ')'; document.body.appendChild(d); const c = getComputedStyle(d).color; d.remove(); return c; }; const c = getComputedStyle(document.querySelector('#screen .chart-delta')).color; return c === v('--accent-ink') ? 'action' : c === v('--lite') ? 'plain' : c; }));
      });
    }
    eq(seen, ['action', 'plain', 'plain'], room + ': up, down, flat');
  }
});

// ── L9 ───────────────────────────────────────────────────────────────────────
serial('L9: the goals\u2019 best is the record the Records card names', async () => {
  const old = work(day(-40), 'Push', {}); old.exercises = [{ name: BP, sets: [{ reps: 3, weight: 215 }, { reps: 8, weight: 185 }] }, { name: SQ, sets: [{ reps: 5, weight: 300 }] }];
  const now = work(day(-1), 'Push', { [BP]: [[200, 5], [250, 0]] });   // a miss at 250 is no lift
  for (const [unit, want] of [['lb', ['215 lb / 225 lb', '300 lb / set a target', '215 lb']], ['kg', ['97.5 kg / 102 kg', '136 kg / set a target', '97.5 kg']]]) {
    await using(base({ seed: { kt_sessions: newest([old, now]), kt_unit_w: unit, kt_bench_goal: '225', kt_squat_goal: '0' } }), {}, async (app, p) => {
      await app.progress();
      await p.click('#screen :text("ALL →")');
      eq([await app.goal(BP), await app.goal(SQ), await p.$eval('#screen .kt-pr-pill[data-ex="' + BP + '"] .w', (e) => e.textContent)], want, unit);
    });
  }
});

// ── L10 ──────────────────────────────────────────────────────────────────────
// A top set and its back-offs are two entries when the Coach logs them.
serial('L10: a lift listed twice in one workout is one point of its strength, its best set', async () => {
  const two = (n, sets) => work(day(n), 'Push', sets.map((x) => [BP, x]));
  await using(base({ seed: { kt_sessions: newest([push(-41, 215, 5), push(-29, 220, 5), two(-1, [[[225, 5]], [[185, 8], [185, 8], [185, 8]]])]) } }), {}, async (app) => {
    await app.progress(); eq(await app.lift(BP), ['263 lb', '↑5.8 4w'], 'three workouts, each stronger than the last');
  });
  await using(base({ seed: { kt_sessions: newest([two(-1, [[[225, 5]], [[185, 5]], [[135, 5]]])]) } }), {}, async (app) => {
    await app.progress(); eq(await app.lift(BP), null, 'one workout draws no curve');
  });
});
// Typed in kg, a load is kept to a tenth of a lb (45 kg as 99.2): 45 for 5 is 52.5 and 75 for 5 is 87.5, halves that go up.
// In lb a body weight of 151.1 for 10 is 201.47.
serial('L10: an estimate is rounded once, from the load as it was typed, wherever it stands', async () => {
  for (const [unit, lb, reps, want, squat, sq] of [['kg', 99.2, 5, 53, 165.3, 88], ['kg', 165.3, 5, 88, 99.2, 53], ['kg', 159.8, 4, 82, 220.5, 113], ['lb', 151.1, 10, 201, 187.5, 250]]) await using(base({ seed: Object.assign({ kt_sessions: newest([-15, -8, -1].map((n) => work(day(n), 'Push', { [BP]: [[lb, reps]], [SQ]: [[squat, reps]] }))) }, unit === 'kg' ? { kt_unit_w: 'kg' } : {}) }), {}, async (app, p) => {
    await app.progress();
    eq([(await app.lift(BP))[0], (await app.lift(SQ))[0]], [want + ' ' + unit, sq + ' ' + unit], 'the Strength rows');
    eq(await p.$$eval('#screen .stat', (a) => a.map((e) => e.querySelector('.stat-lbl').textContent + ' ' + e.querySelector('.stat-val').textContent)), ['Bench ' + want, 'Squat ' + sq], 'the Est. 1RM card');
    await p.click('#screen [data-n="' + BP + '"]');
    await p.$$eval('#screen [data-n="' + BP + '"] + div circle[onclick]', (a) => a[a.length - 1].dispatchEvent(new MouseEvent('click', { bubbles: true })));
    assert(new RegExp('· ' + want + '$').test(await app.toast()), 'the curve: ' + await app.toast());
  });
});
serial('L10: a chart\u2019s change is the difference of the two figures it stands between', async () => {
  for (const [a, b, want] of [[135, 165.3, ['75kg', '↑ +14 kg total']], [159.8, 160, ['72.5kg', 'flat over the window']], [160, 135, ['61kg', '↓ −11.5 kg total']]]) {
    await using(base({ seed: { kt_unit_w: 'kg', kt_sessions: newest([push(-8, a, 5), push(-1, b, 5)]) } }), {}, async (app, p) => {
      await app.progress(); const c = await app.card(BP);
      eq([c.val, c.delta], want, a + ' and ' + b + ' lb, in kg');
      eq(await p.$eval('#screen .chart-delta', (e) => e.classList.contains('plain')), !/↑/.test(c.delta), 'drawn as it reads');
    });
  }
});

// ── L11 ──────────────────────────────────────────────────────────────────────
serial('L11: the Monday review counts days, not logs: the days trained, or the planned ones done', async () => {
  const edit = (r) => { r.weekPlan = ['Push', 'Rest', 'Pull', 'Rest', 'Rest', 'Rest', 'Rest']; r.weeks.forEach((w) => { delete w.weekPlan; }); };
  const last = (n) => day(n - 9), log = (n, type) => work(last(n), type, { [BP]: [[135, 5]] }), run = (n) => ({ id: at(last(n), '19'), date: last(n), distance: 5, time: '30:00', type: 'easy' });   // n: 0 is last week's Monday
  for (const [what, seed, title, done, msg] of [
    ['two workouts on one day', { kt_sessions: newest([log(0, 'Push'), Object.assign(log(0, 'Pull'), { id: at(last(0), '18') })]) }, /^WEEK 5 WRAPPEDEvery planned day done\./, 'DONE2 of 2 planned', /Done: 2 lifts \((Pull, Push|Push, Pull)\) on 1 day vs 2 planned activity days, 2 of them done\./],
    ['one of them twice on one day', { kt_sessions: newest([log(0, 'Push'), Object.assign(log(0, 'Push'), { id: at(last(0), '18') })]) }, /^WEEK 5 WRAPPEDOne short of the plan\./, 'DONE1 of 2 planned', /Done: 2 lifts \(Push, Push\) on 1 day vs 2 planned activity days\./],
    ['both days', { kt_sessions: newest([log(0, 'Push'), log(2, 'Pull')]) }, /^WEEK 5 WRAPPEDEvery planned day done\./, 'DONE2 of 2 planned', /Done: 2 lifts \(Pull, Push\) on 2 days vs 2 planned/],
    ['more than planned', { kt_sessions: newest([log(0, 'Push'), log(2, 'Pull')]), kt_runs: J([run(3), run(0)]) }, /^WEEK 5 WRAPPEDEvery planned day done\./, 'DONE3 days, 2 planned', /Done: 2 lifts \(Pull, Push\), 2 runs on 3 days vs 2 planned/],
  ]) await using(base({ week: 6, edit, seed }), {}, async (app, p) => {
    eq((await p.evaluate(() => _buildWeekReviewMsg())).match(msg) ? 'as it is' : await p.evaluate(() => _buildWeekReviewMsg()), 'as it is', what + ': what the coach is told');
    await p.evaluate(() => { startWeeklyReview(); });
    const t = await app.raw('#weekReviewOverlay');
    assert(title.test(t) && t.indexOf(done) > 0, what + ': ' + t);
  });
});

// ── L12 ──────────────────────────────────────────────────────────────────────
// A best done again is no new one: 165 for 6 is set 67 days ago, and done again until 39 days ago.
serial('L12: a lift stands still since the day its best was set, wherever the days are said', async () => {
  const said = (p) => p.evaluate(() => {
    const n = (re, t) => { const m = re.exec(t); return m ? +m[1] : null; }, words = (h) => { const d = document.createElement('div'); d.innerHTML = h; return d.textContent; };
    promoteTodayItem('plateau'); const today = document.getElementById('screen').textContent;
    openLocalWeekReview(); const sheet = document.getElementById('weekReviewOverlay').textContent; closeLocalWeekReview();
    let asked = ''; const ask = _coachAsk, key = getApiKey; _coachAsk = (m) => { asked = m; }; getApiKey = () => 'sk-ant-test';
    try { startPlateauFix(); } finally { _coachAsk = ask; getApiKey = key; }
    return {
      'the Strength row': n(/No new peak in (\d+) days/, words(renderStrengthTrends())), 'the same row on native Progress': n(/No new best in (\d+) days/, JSON.stringify(_prgStrength())),
      'the card on Today': n(/Bench Press has stalled for (\d+) days\./, today), 'the coach\u2019s card': n(/has not set a new peak in (\d+) days\./, fallbackCoachCard({ type: 'lift', dayName: 'Push', exercises: getWkData().push }).message),
      'the week\u2019s review': n(/Bench Press \((\d+) d\)/, sheet), 'the review the Coach is asked for': n(/Bench Press \(no new peak in (\d+) days\)/, _buildWeekReviewMsg()),
      'the question to the Coach': n(/Bench Press at ~198 lb for (\d+) days/, asked), 'what the Coach is told': n(/Bench Press stuck at ~198 lb for (\d+) days/, buildSystemPrompt()), 'the morning note': n(/stalled: Bench Press (\d+)d/, _cardSignals()),
    };
  });
  for (const [what, logs, days] of [
    ['its best done again twice', [[-88, 160], [-67, 165], [-53, 165], [-39, 165], [-25, 155], [-11, 155], [-4, 155]], 67],
    ['its best done once', [[-88, 160], [-67, 160], [-53, 155], [-39, 165], [-25, 155], [-11, 155], [-4, 155]], 39],
    ['its best done again 18 days ago: it does not stand still', [[-88, 160], [-67, 165], [-53, 165], [-18, 165], [-4, 155]], null],
  ]) await using(base({ seed: { kt_sessions: newest(logs.map(([n, w]) => push(n, w, 6))) } }), {}, async (app, p) => {
    const got = await said(p); eq(Object.keys(got).length, 9, 'the places');
    if (days) eq(got, Object.fromEntries(Object.keys(got).map((k) => [k, days])), what); else eq(Object.values(got).filter((x) => x != null && x !== 0), [], what);
  });
});

// ── The rest stays ───────────────────────────────────────────────────────────
// A year of training nobody edited: five lift days, runs and activities, stamped as the app stamps them.
const LBKG = 2.2046226218;
function year(now, unit) {
  const beats = (w, b) => w > b + 0.2 && (unit !== 'kg' || Math.round(w / LBKG * 2) > Math.round(b / LBKG * 2));
  const load = (lb) => { if (unit !== 'kg') return Math.round(lb / 2.5) * 2.5; const kg = Math.round(lb / LBKG / 2.5) * 2.5; return Math.round(kg * LBKG * 10) / 10; };
  const S = [], R = [], A = [], B = [], best = {};
  const days = [['Push', { [BP]: 150, 'Overhead Press': 90, 'Lateral Raise': 20 }], null, ['Pull', { 'Barbell Row': 130, 'Pull-Up': 10 }], null, ['Legs', { [SQ]: 200, 'Leg Press': 300 }], null, ['Arms', { 'Hammer Curl': 30 }]];
  for (let n = -371; n < 0; n++) {
    const iso = day(n, now), dow = (new Date(iso + 'T12:00:00').getDay() + 6) % 7, wk = Math.floor((n + 371) / 7), d = days[dow];
    if (wk % 13 === 9) continue;   // a week off now and then
    if (d) {
      const lifts = {};
      Object.entries(d[1]).forEach(([name, w], i) => { const top = load(w * (1 + wk * 0.006 - (wk % 5 === 4 ? 0.08 : 0))); lifts[name] = [[top, 5 + (wk + i) % 4], [top, 5], [load(top * 0.9), 8]]; });
      const prs = Object.keys(lifts).filter((name) => { const w = lifts[name][0][0]; if (best[name] && !beats(w, best[name])) return false; best[name] = w; return true; });
      S.push(work(iso, d[0], lifts, { prs, week: 1 + wk % 12, startedAt: at(iso, '09') }));
    } else if (dow === 1 || dow === 5) {
      const km = 5 + (wk + dow) % 6, sec = km * (330 - wk);
      R.push({ id: at(iso, '07'), date: iso, distance: km, time: Math.floor(sec / 60) + ':' + String(sec % 60).padStart(2, '0'), type: dow === 1 ? 'easy' : 'long', week: 1 });
    } else A.push({ id: at(iso, '18'), date: iso, type: wk % 2 ? 'Cycling' : 'CrossFit', duration: 45, distance: wk % 2 ? 20 : undefined });
    if (dow === 0) B.push({ date: iso, weight: 185 - wk * 0.1 });
  }
  const r = (a) => J(a.reverse());
  return { kt_sessions: r(S), kt_runs: r(R), kt_sports: r(A), kt_bw: r(B), kt_prs: J(best), kt_unit_w: unit || 'lb' };
}
serial('same: on a year nobody edited every month and week counts the records its workouts were filed with', async () => {
  for (const unit of ['lb', 'kg']) {
    await using(base({ from: SUN, seed: year(SUN, unit) }), { now: SUN }, async (app, p) => {
      const out = await p.evaluate(() => {
        // the stamps, less the first time of each lift: that is no record
        const seen = {}, filed = {}, S = getSessions();
        S.slice().sort((a, b) => (a.date < b.date ? -1 : a.date > b.date ? 1 : a.id - b.id)).forEach((s) => { filed[s.id] = s.prs.filter((x) => seen[x]); s.prs.forEach((x) => { seen[x] = 1; }); });
        const n = (f) => S.filter(f).reduce((a, s) => a + filed[s.id].length, 0), bad = [];
        const months = [...new Set(S.map((s) => s.date.slice(0, 7)))], weeks = [...new Set(S.map((s) => _mondayKeyOf(s.date)))];
        months.forEach((m) => { if (_monthStats(m).prs !== n((s) => s.date.slice(0, 7) === m)) bad.push([m, _monthStats(m).prs]); });
        weeks.forEach((w) => { if (_weekStats(w, 1).prs !== n((s) => _mondayKeyOf(s.date) === w)) bad.push([w, _weekStats(w, 1).prs]); });
        S.forEach((s) => { const d = document.createElement('div'); d.innerHTML = _calDayHTML(s.date); const got = [...d.querySelectorAll('.hist-ex-name')].filter((e) => e.querySelector('span:not(.kt-first)')).map((e) => e.firstChild.textContent.trim()); if (JSON.stringify(got) !== JSON.stringify(filed[s.id])) bad.push([s.date, got, filed[s.id]]); });
        return { bad: bad.slice(0, 5), all: n(() => true), months: months.length, weeks: weeks.length };
      });
      assert(!out.bad.length && out.all > 40 && out.months > 11 && out.weeks > 45, unit + ': ' + J(out));
    });
  }
});
