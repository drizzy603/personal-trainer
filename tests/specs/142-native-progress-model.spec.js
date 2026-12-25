// fp-spec: self-shelled
// 142: native Progress, what it says (build 66): the page's half of the screen, as 137 is for Settings.
// - _progressModel(rev) in the states of tests/lib/progress-states.js: every block, row, figure and word, typed out here by
//   hand from the logs of each state and never reckoned with the page's own helpers: a wrong rule in the page fails.
const { boot, assert, run } = require('../lib/harness');
const { states } = require('../lib/progress-states');

let _chain = Promise.resolve();
const only = process.env.FP142_ONLY ? new RegExp(process.env.FP142_ONLY) : null;
function serial(name, fn) {
  if (only && !only.test(name)) { process.exitCode = 1; return; }
  const prev = _chain;
  let done;
  _chain = new Promise((r) => { done = r; });
  run(name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const J = (x) => JSON.stringify(x);
const STATES = states();
async function using(name, fn, o) {
  const st = STATES[name];
  const app = await boot(Object.assign({ native: true, shell: 'tabs66', clock: { time: new Date(st.now) } }, o || {}, { seed: Object.assign({}, st.seed, (o || {}).seed) }));
  try {
    await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 });
    await fn(app, app.page);
    assert(!app.errors.length, name + ': no page error: ' + app.errors.join(' | '));
  } finally { await app.close(); }
}
const model = (page) => page.evaluate(() => JSON.parse(_nativeJSON(_progressModel(7))));

// ── A screen in lines ── what stands on it from top to bottom, a line for each thing, its parts apart by ' | ' ('-' for a
// part that is not there), with where a tap goes after '>'.
const goes = (t) => (t ? ' > ' + Object.keys(t).map((k) => k + ':' + (typeof t[k] === 'object' ? Object.values(t[k]).join('/') : t[k])).join(' ') : '');
const parts = (a) => a.map((x) => (x === undefined || x === null || x === '' ? '-' : x)).join(' | ');
const line = {
  month: (b) => b.months.map((m) => parts([m.id, m.name, m.year, m.days, m.big + ' ' + m.words].concat(m.facts.map((f) => f && f.join(' ')))) + goes(m.share)).concat(b.compare ? [Object.values(b.compare).join(' | ')] : []),
  tiles: (b) => b.tiles.map((t) => parts([t.big, t.words, t.dots, t.note])),
  bars: (b) => [].concat(...b.tabs.map((t) => [parts([t.id, t.title, t.unit, t.foot, t.ends.join(' to ')])].concat(t.bars.map((x) => parts([x.v, x.text, x.words]) + (x.mark ? ' *' : ''))))),
  rows: (b) => (b.head || b.sub ? [parts([b.head, b.sub])] : []).concat(b.rows.map((r) => {
    const l = r.kind === 'lift' ? [r.id, r.title, r.sub, r.num + ' ' + r.unit, r.change, r.spark && r.spark.join(' ')]
      : r.kind === 'goal' ? [r.id, r.title, r.sub, r.value, r.unit, r.keys, r.spoken, r.part, r.act] : [r.id, r.title, r.sub, r.value].concat(r.icon ? [r.icon] : [], r.won ? ['won'] : []);
    return parts(l) + goes(r.tap);
  }), b.foot ? ['foot: ' + b.foot] : []),
  empty: (b) => [parts([b.title, b.text, b.button.title]) + goes(b.button.tap)],
  big: (b) => [parts([b.num, b.unit, b.words, b.part])],
  note: (b) => [b.text],
  stepper: (b) => [parts([b.big, b.words, b.foot]), 'down' + goes(b.down), 'up' + goes(b.up)],
  curve: (b) => [parts([b.num, b.unit, b.words, 'least ' + b.least + (b.flip ? ', flipped' : ''), b.tip, b.mark, b.goal && b.goal.v + ' ' + b.goal.text])]
    .concat(b.pts.map((p) => parts(p.slice(0, 4)) + (p[4] ? ' *' : '')), b.ranges.map((r) => parts([r.id, r.title, r.from, r.words])), 'opens on ' + b.range),
  log: (b) => [parts([b.mark, b.title, b.sub, b.note])].concat((b.facts || []).map((f) => f.join(' = ')), (b.lines || []).map((l) => parts([l.title, l.tag, l.sub, l.value, l.sets && l.sets.join(' / '), l.note])),
    [b.share, b.edit].filter(Boolean).map((t) => goes(t).slice(3)), b.move ? parts(['move', b.move.act, b.move.day, b.move.max]) : [], b.remove ? parts(['remove', b.remove.act, b.remove.title, b.remove.ask, b.remove.text, b.remove.yes]) : []),
};
const lines = (blocks) => { const out = {}; blocks.forEach((b) => { out[b.id] = line[b.kind](b); }); return out; };
// what is wrong between a screen and its table: the first line that differs in each block
function differ(got, want) {
  const bad = [];
  Object.keys(want).forEach((id) => {
    if (want[id] === null) { if (got[id]) bad.push(id + ' is there: ' + J(got[id])); return; }
    if (!got[id]) { bad.push(id + ' is not there'); return; }
    for (let i = 0; i < Math.max(want[id].length, got[id].length); i++) if (got[id][i] !== want[id][i]) { bad.push(id + ' ' + i + ':\n      ' + got[id][i] + '\n  not ' + want[id][i]); break; }
  });
  return bad;
}
// the digits of a month of n days: 1 a workout, 2 a run, 4 an activity
const days = (n, on) => Array.from({ length: n }, (_, i) => String((on || {})[i + 1] || 0)).join('');
const month = (id, name, n, on, big, facts) => id + ' | ' + name + ' | ' + id.slice(0, 4) + ' | ' + days(n, on) + ' | ' + big + ' | ' + facts + (big[0] === '0' ? '' : ' > share:month/' + id);
const NONE = '- | - | -';
const COMPARE = 'Compare days | Pick two days | Pick one more | Cancel';
const NOV = { 2: 1, 9: 1, 14: 2, 16: 1, 23: 1, 30: 1 }, DEC = { 1: 2, 2: 4, 7: 1, 9: 1, 11: 1, 12: 2, 13: 4, 14: 1, 15: 2, 16: 1 };
const EMPTY_TEXT = 'Nothing here yet | Your first workout, run or activity starts this page. | ';
const TOTALS = 'totals | Totals and averages | - | - | sum > page:totals';
const goalsRow = (v) => 'goals | Goals | - | ' + v + ' | target > page:goals';

// ── The main screen, state by state ── order: the blocks from top to bottom; pill: its words; then the blocks' lines (a
// block of the order without lines here is told by another state). null: not there.
const SCREENS = {
  everyday: {
    pill: 'Week 9 of 12', order: ['month', 'tiles', 'strength', 'weeks', 'running', 'more', 'backup'],
    month: [
      month('2026-07', 'July', 31, { 4: 4 }, '1 active day', NONE), month('2026-08', 'August', 31, {}, '0 active days', NONE), month('2026-09', 'September', 30, {}, '0 active days', NONE),
      month('2026-10', 'October', 31, { 26: 1 }, '1 active day', '1,800 lb lifted | - | -'),
      month('2026-11', 'November', 30, NOV, '6 active days', '9,480 lb lifted | 5.2 km run | 3 records'),
      month('2026-12', 'December', 31, DEC, '10 active days', '13,530 lb lifted | 23 km run | 3 records'), COMPARE],
    tiles: ['3 of 5 | days this week | 1210880 | Today’s Legs to come', '6 | training days without a miss | - | -'],
    strength: ['Strength | What you could lift once',
      'lift:Bench Press | Bench Press | 170 lb × 6 last time | 204 lb | Up 24 lb | 180 186 192 180 192 198 198 204 > page:lift:Bench Press',
      'lift:Barbell Row | Barbell Row | 155 lb × 6 last time | 186 lb | - | 180 186 > page:lift:Barbell Row',
      'lift:Back Squat | Back Squat | 200 lb × 6 last time | 240 lb | - | - > page:lift:Back Squat',
      'lift:Pull Up | Pull Up | +10 lb × 3 last time | 208 lb | - | 209 208 > page:lift:Pull Up',
      'lifts | All lifts | - | 5 > page:lifts', 'foot: Each change is over the last 4 weeks.'],
    weeks: ['lifted | Lifting | lb lifted | A lime dot marks a week with a record. | Oct 26 to Dec 14',
      '1800 | 1,800 | Week of October 26', '1860 | 1,860 | Week of November 2 *', '1920 | 1,920 | Week of November 9 *', '1800 | 1,800 | Week of November 16, a lighter week',
      '1920 | 1,920 | Week of November 23', '1980 | 1,980 | Week of November 30 *', '7980 | 7,980 | Week of December 7', '5550 | 5,550 | This week so far *',
      'run | Running | km run | Every run from Monday to Sunday, added up. | Oct 26 to Dec 14',
      '0 | 0 | Week of October 26', '0 | 0 | Week of November 2', '5.2 | 5.2 | Week of November 9', '0 | 0 | Week of November 16, a lighter week',
      '0 | 0 | Week of November 23', '8 | 8 | Week of November 30', '10 | 10 | Week of December 7', '5 | 5 | This week so far'],
    running: ['Running | -', 'pace | Average pace | 4 s faster than 4 weeks ago | 5:26 per km > page:pace', 'run.longest | Longest run | December 12 | 10 km > page:day:2026-12-12',
      'run.5k | Best 5 km | December 15, goal 25:00 | 26:00 > page:day:2026-12-15', 'run.10k | Best 10 km | December 12 | 55:00 > page:day:2026-12-12'],
    more: ['More | -', 'weight | Body weight | - | 179.4 lb | scalemass > page:weight', 'activities | Activities | - | 2 in 4 weeks | figure.pickleball > page:activities', goalsRow('3 set'),
      'milestones | Milestones | - | 2 earned | medal > page:milestones', TOTALS],
    backup: ['Backup | -', 'backup.now | Save a copy now | - | - > act:backup', 'backup.later | Not now | - | - > act:backup.later', 'foot: 18 logs, no copy in iCloud Drive from this phone.'],
  },
  'kg-miles-lime': {
    pill: 'Week 9 of 12', order: ['month', 'tiles', 'strength', 'weeks', 'running', 'more', 'backup'],
    month: [
      month('2026-07', 'July', 31, { 4: 4 }, '1 active day', NONE), month('2026-08', 'August', 31, {}, '0 active days', NONE), month('2026-09', 'September', 30, {}, '0 active days', NONE),
      month('2026-10', 'October', 31, { 26: 1 }, '1 active day', '817 kg lifted | - | -'),
      month('2026-11', 'November', 30, NOV, '6 active days', '4,300 kg lifted | 3.2 mi run | 3 records'),
      month('2026-12', 'December', 31, DEC, '10 active days', '6,137 kg lifted | 14.3 mi run | 3 records'), COMPARE],
    strength: ['Strength | What you could lift once',
      'lift:Bench Press | Bench Press | 77 kg × 6 last time | 93 kg | Up 11 kg | 82 84 87 82 87 90 90 93 > page:lift:Bench Press',
      'lift:Barbell Row | Barbell Row | 70.5 kg × 6 last time | 84 kg | - | 82 84 > page:lift:Barbell Row',
      'lift:Back Squat | Back Squat | 90.5 kg × 6 last time | 109 kg | - | - > page:lift:Back Squat',
      'lift:Pull Up | Pull Up | +4.5 kg × 3 last time | 95 kg | - | 95 95 > page:lift:Pull Up',
      'lifts | All lifts | - | 5 > page:lifts', 'foot: Each change is over the last 4 weeks.'],
    weeks: ['lifted | Lifting | kg lifted | A ring marks a week with a record. | Oct 26 to Dec 14',
      '817 | 817 | Week of October 26', '844 | 844 | Week of November 2 *', '871 | 871 | Week of November 9 *', '817 | 817 | Week of November 16, a lighter week',
      '871 | 871 | Week of November 23', '898 | 898 | Week of November 30 *', '3620 | 3,620 | Week of December 7', '2518 | 2,518 | This week so far *',
      'run | Running | mi run | Every run from Monday to Sunday, added up. | Oct 26 to Dec 14',
      '0 | 0 | Week of October 26', '0 | 0 | Week of November 2', '3.2 | 3.2 | Week of November 9', '0 | 0 | Week of November 16, a lighter week',
      '0 | 0 | Week of November 23', '5 | 5 | Week of November 30', '6.2 | 6.2 | Week of December 7', '3.1 | 3.1 | This week so far'],
    running: ['Running | -', 'pace | Average pace | 6 s faster than 4 weeks ago | 8:45 per mi > page:pace', 'run.longest | Longest run | December 12 | 6.21 mi > page:day:2026-12-12',
      'run.5k | Best 5 km | December 15, goal 25:00 | 26:00 > page:day:2026-12-15', 'run.10k | Best 10 km | December 12 | 55:00 > page:day:2026-12-12'],
    more: ['More | -', 'weight | Body weight | - | 81.4 kg | scalemass > page:weight', 'activities | Activities | - | 2 in 4 weeks | figure.pickleball > page:activities', goalsRow('3 set'),
      'milestones | Milestones | - | 2 earned | medal > page:milestones', TOTALS],
  },
  empty: { pill: 'Week 9 of 12', order: ['empty', 'more'], empty: [EMPTY_TEXT + 'Go to Log > tab:log'], more: ['More | -', goalsRow('None yet')] },
  'empty-no-programme': { pill: null, order: ['empty', 'more'], empty: [EMPTY_TEXT + 'Build a plan > open:start'], more: ['More | -', 'weight | Body weight | - | 179.4 lb | scalemass > page:weight', goalsRow('1 set')] },
  'one-workout': {
    pill: null, order: ['month', 'tiles', 'strength', 'weeks', 'more'],
    month: [month('2026-12', 'December', 31, { 18: 1 }, '1 active day', '1,800 lb lifted | - | -')],
    tiles: ['1 | day this week | 0000100 | -', '1 | day in a row | - | -'],
    strength: ['Strength | What you could lift once', 'lift:Bench Press | Bench Press | 150 lb × 6 last time | 180 lb | - | - > page:lift:Bench Press', 'lifts | All lifts | - | 1 > page:lifts'],
    weeks: ['lifted | Lifting | lb lifted | - | Oct 26 to Dec 14', '0 | 0 | Week of October 26', '0 | 0 | Week of November 2', '0 | 0 | Week of November 9', '0 | 0 | Week of November 16', '0 | 0 | Week of November 23',
      '0 | 0 | Week of November 30', '0 | 0 | Week of December 7', '1800 | 1,800 | This week so far'],
    more: ['More | -', goalsRow('None yet'), TOTALS],
  },
  'only-runs': {
    pill: null, order: ['month', 'tiles', 'weeks', 'running', 'more'],
    month: [month('2026-11', 'November', 30, { 3: 2, 5: 2 }, '2 active days', '- | 8 km run | -'), month('2026-12', 'December', 31, {}, '0 active days', NONE), COMPARE],
    tiles: ['0 | days this week | 0000000 | -'],
    weeks: ['run | Running | km run | Every run from Monday to Sunday, added up. | Oct 26 to Dec 14', '0 | 0 | Week of October 26', '8 | 8 | Week of November 2', '0 | 0 | Week of November 9', '0 | 0 | Week of November 16',
      '0 | 0 | Week of November 23', '0 | 0 | Week of November 30', '0 | 0 | Week of December 7', '0 | 0 | This week so far'],
    running: ['Running | -', 'pace | Average pace | In the 4 weeks to November 29 | 6:00 per km > page:pace', 'run.longest | Longest run | November 3 | 5 km > page:day:2026-11-03', 'run.5k | Best 5 km | November 3 | 30:00 > page:day:2026-11-03'],
    more: ['More | -', goalsRow('None yet'), TOTALS],
  },
  'only-activities': {
    pill: null, order: ['month', 'tiles', 'more'],
    month: [month('2026-10', 'October', 31, { 2: 4 }, '1 active day', NONE), month('2026-11', 'November', 30, {}, '0 active days', NONE), month('2026-12', 'December', 31, {}, '0 active days', NONE)],
    more: ['More | -', 'activities | Activities | - | None in 4 weeks | figure.pickleball > page:activities', goalsRow('None yet'), TOTALS],
  },
  // no plan: no pill, days counted plainly, the most logged lifts in front, no lighter week
  'no-programme': {
    pill: null, order: ['month', 'tiles', 'strength', 'weeks', 'running', 'more', 'backup'],
    tiles: ['3 | days this week | 1210000 | -'],
    strength: ['Strength | What you could lift once',
      'lift:Bench Press | Bench Press | 170 lb × 6 last time | 204 lb | Up 24 lb | 180 186 192 180 192 198 198 204 > page:lift:Bench Press',
      'lift:Barbell Row | Barbell Row | 155 lb × 6 last time | 186 lb | - | 180 186 > page:lift:Barbell Row',
      'lift:Pull Up | Pull Up | +10 lb × 3 last time | 208 lb | - | 209 208 > page:lift:Pull Up',
      'lift:Back Squat | Back Squat | 200 lb × 6 last time | 240 lb | - | - > page:lift:Back Squat',
      'lifts | All lifts | - | 5 > page:lifts', 'foot: Each change is over the last 4 weeks.'],
    weeks: ['lifted | Lifting | lb lifted | A lime dot marks a week with a record. | Oct 26 to Dec 14',
      '1800 | 1,800 | Week of October 26', '1860 | 1,860 | Week of November 2 *', '1920 | 1,920 | Week of November 9 *', '1800 | 1,800 | Week of November 16',
      '1920 | 1,920 | Week of November 23', '1980 | 1,980 | Week of November 30 *', '7980 | 7,980 | Week of December 7', '5550 | 5,550 | This week so far *',
      'run | Running | km run | Every run from Monday to Sunday, added up. | Oct 26 to Dec 14',
      '0 | 0 | Week of October 26', '0 | 0 | Week of November 2', '5.2 | 5.2 | Week of November 9', '0 | 0 | Week of November 16',
      '0 | 0 | Week of November 23', '8 | 8 | Week of November 30', '10 | 10 | Week of December 7', '5 | 5 | This week so far'],
  },
  'before-start': { pill: 'Week 1 starts Monday', order: ['month', 'tiles', 'strength', 'weeks', 'running', 'more', 'backup'], week: ['3 | days this week | 1210000 | -'], light: [] },
  'last-week': { pill: 'Week 12 of 12', order: ['month', 'tiles', 'strength', 'weeks', 'running', 'more', 'backup'], week: ['3 of 5 | days this week | 1210880 | Today’s Legs to come'], light: ['Week of October 26, a lighter week', 'This week so far, a lighter week'] },
  over: { pill: 'Programme done', order: ['month', 'tiles', 'strength', 'weeks', 'running', 'more', 'backup'], light: ['Week of December 7, a lighter week', 'This week so far, a lighter week'] },
  sunday: {
    pill: 'Week 9 of 12', order: ['month', 'recap', 'tiles', 'strength', 'weeks', 'running', 'more', 'backup'],
    recap: ['recap.open | Your week, wrapped | 4 workouts, 2 runs and 4 records | - > page:recap'],
    week: ['6 | days this week | 1210121 | -'],   // one more than planned: no "6 of 5"
    light: ['Week of November 16, a lighter week'], last: ['10110 | 10,110 | This week so far, the biggest yet *', '11 | 11 | This week so far'],
  },
  'old-shapes': {
    pill: 'Week 9 of 12', order: ['month', 'tiles', 'strength', 'weeks', 'running', 'more', 'backup'],
    month: [month('2026-12', 'December', 31, { 10: 2, 11: 4, 12: 4, 13: 2, 14: 1, 15: 1 }, '6 active days', '3,000 lb lifted | 8 km run | -'), COMPARE],
    strength: ['Strength | What you could lift once', 'lift:Bench Press | Bench Press | 150 lb × 6 last time | 180 lb | - | - > page:lift:Bench Press',
      'lift:__proto__ | __proto__ | 100 lb × 6 last time | 120 lb | - | - > page:lift:__proto__', 'lift:constructor | constructor | 50 lb × 6 last time | 60 lb | - | - > page:lift:constructor', 'lifts | All lifts | - | 3 > page:lifts'],
    running: ['Running | -', 'pace | Average pace | In the 4 weeks to December 18 | 5:42 per km > page:pace', 'run.longest | Longest run | December 13 | 5 km > page:day:2026-12-13', 'run.5k | Best 5 km | December 13 | 28:30 > page:day:2026-12-13'],
  },
};
Object.keys(SCREENS).forEach((name) => {
  serial('the main screen, ' + name + ': every block and word as typed', async () => {
    await using(name, async (app, page) => {
      const m = await model(page), want = SCREENS[name], got = lines(m.blocks), bad = [];
      if ((m.pill ? m.pill.text : null) !== want.pill || (m.pill && m.pill.tap.page !== 'week')) bad.push('pill: ' + J(m.pill));
      if (J(m.blocks.map((b) => b.id)) !== J(want.order)) bad.push('order: ' + J(m.blocks.map((b) => b.id)));
      if (want.week && J(got.tiles.slice(0, 1)) !== J(want.week)) bad.push('the week: ' + J(got.tiles));
      const bars = m.blocks.filter((b) => b.id === 'weeks').map((b) => b.tabs)[0] || [];
      if (want.light) bars.forEach((t) => { const l = t.bars.map((x) => x.words).filter((w) => /lighter/.test(w)); if (J(l) !== J(want.light)) bad.push('lighter weeks, ' + t.id + ': ' + J(l)); });
      if (want.last) { const l = bars.map((t) => line.bars({ tabs: [t] })[8]); if (J(l) !== J(want.last)) bad.push('this week: ' + J(l)); }
      const { pill, order, week, light, last, ...typed } = want;
      bad.push(...differ(got, typed));
      assert(!bad.length, bad.join('\n    '));
      assert(m.v === 1 && m.rev === 7 && m.title === 'Progress' && m.today === STATES[name].now.slice(0, 10) && m.room === (name === 'kg-miles-lime' ? 'dark' : 'heavyweight') && m.tokens.color.card, 'the head: ' + J([m.v, m.rev, m.title, m.today, m.room]));
    });
  });
});

serial('a day typed years off brings neither thousands of months nor a break: twenty years of them, up to one ahead', async () => {
  await using('far-days', async (app, page) => {
    const m = await model(page), c = m.blocks[0].months, run = lines(m.blocks).running;
    assert(c.length === 240 && c[0].id === '2008-01' && c[239].id === '2027-12' && c.every((x, i) => !i || x.id > c[i - 1].id), 'months: ' + J([c.length, c[0].id, c[c.length - 1].id]));
    assert(run[1] === 'pace | Average pace | In the 4 weeks to December 18 | 6:00 per km > page:pace', 'running: ' + J(run));
  });
});

serial('the model only reads: nothing is written, no element is asked for, and a second one says the same', async () => {
  for (const name of ['everyday', 'old-shapes', 'sunday']) {
    await using(name, async (app, page) => {
      const r = await page.evaluate(() => {
        const seen = [], was = {}, watch = (o, k, tag) => { was[tag + k] = [o, k, o[k]]; o[k] = function () { seen.push(tag + k + ' ' + arguments[0]); return was[tag + k][2].apply(this, arguments); }; };
        ['setItem', 'removeItem', 'clear'].forEach((k) => watch(Storage.prototype, k, 'storage ')); ['getElementById', 'querySelector', 'querySelectorAll', 'createElement'].forEach((k) => watch(Document.prototype, k, 'document '));
        const a = _nativeJSON(_progressModel(1)), b = _nativeJSON(_progressModel(1));
        Object.values(was).forEach((w) => { w[0][w[1]] = w[2]; });
        return { seen, same: a === b };
      });
      assert(J(r) === '{"seen":[],"same":true}', name + ': ' + J(r));
    });
  }
});

serial('a block that cannot be made is left out, said once in the log without a word of the owner\'s; the rest stands', async () => {
  await using('everyday', async (app, page) => {
    const r = await page.evaluate(() => {
      const ids = () => _progressModel(1).blocks.map((b) => b.id); window._volWeeks = () => { throw new Error('Bench Press'); };
      const a = ids(), b = ids(), log = (lsGet('kt_err_log') || []).map((e) => J(e)).filter((e) => /block weeks/.test(e));
      function J(x) { return JSON.stringify(x); }
      return { a, same: J(a) === J(b), n: log.length, words: /Bench/.test(log.join()) };
    });
    assert(J(r) === J({ a: ['month', 'tiles', 'strength', 'running', 'more', 'backup'], same: true, n: 1, words: false }), J(r));
  });
});
