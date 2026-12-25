// fp-spec: self-shelled
// 142: native Progress, what it says (build 66): the page's half of the screen, as 137 is for Settings.
// - _progressModel(rev) in the states of tests/lib/progress-states.js: every block, row, figure and word, typed out here by
//   hand from the logs of each state and never reckoned with the page's own helpers: a wrong rule in the page fails.
// - What its taps do (progress.act): each beside the web's own way on a second copy of the same log, and its Undo.
const { boot, assert, run } = require('../lib/harness');
const { states, rare, year, at } = require('../lib/progress-states');
const { parity } = require('../lib/progress-parity');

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
const STATES = Object.assign(states(), rare(), { year: year() });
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
  // logs, but none with a day: the screen says that, and not that a first one would start it
  unreadable: { pill: 'Week 9 of 12', order: ['empty', 'more'], empty: ['Nothing to show yet | None of the logs here has a day and a lift this page can read. | Go to Log > tab:log'], more: ['More | -', goalsRow('None yet')] },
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
  // its change is of eight weeks, not four, and the foot says of which
  sparse: {
    pill: null, order: ['month', 'tiles', 'strength', 'weeks', 'more'],
    strength: ['Strength | What you could lift once', 'lift:Bench Press | Bench Press | 160 lb × 6 last time | 192 lb | Up 12 lb | 180 192 > page:lift:Bench Press', 'lifts | All lifts | - | 1 > page:lifts',
      'foot: Each change is against a workout 4 to 8 weeks before the last one.'],
  },
  edges: { pill: null, order: ['month', 'tiles', 'strength', 'weeks', 'running', 'more', 'backup'], last: ['975 | 975 | This week so far *', '0 | 0 | This week so far'] },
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

// ── The pages ── by state and key: the title, then the blocks as above; `ends` a card's days before and after.
const id = at, NOON = new Date('2026-12-14T12:00:00').getTime();
const taps = (kind, name, day, i) => [kind === 'session' ? 'share:workout/' + i : '', kind === 'session' || kind === 'run' || kind === 'sport' ? 'open:edit:' + kind + ':' + i + ':' + day : '',
  'move | move:' + kind + ':' + i + ':' + day + ' | ' + day + ' | 2026-12-18',
  'remove | delete:' + kind + ':' + i + ':' + day + ' | Delete ' + name + ' | Delete this ' + name + '? | It leaves your log. You can undo it right after. | Delete'].filter(Boolean);
const LIME = 'A lime dot marks a record, the heaviest weight really lifted.', RECORDS = 'foot: Each one was the heaviest weight lifted up to that day.', EMPTY_GOAL = 'foot: Empty a goal to take it away.', AT_LOG = 'foot: Weigh-ins are logged on the Log tab, under Body.';
const MOVES = 'Moves your programme to another week. Use it after a pause.';
const PAGES = {
  everyday: {
    'day:2026-12-14': { title: 'Monday, December 14', ends: ['day:2026-12-13', 'day:2026-12-15'], ['session:' + id('2026-12-14', 18, 2) + ':2026-12-14']: ['1 | Push | 3 lifts, 3,120 lb, 62 min | -',
      'Bench Press (Top Set) | Record | 1 set, effort 9 | 170 lb × 6 | - | -', 'Bench Press (Back-off) | - | 1 set, superset, effort 7 | 150 lb × 6 | - | -',
      'Overhead Press | - | Best of 2 sets, superset, first time, effort 8 | 100 lb × 6 | 100 lb × 6 / 100 lb × 6 | Slow on the way down.'].concat(taps('session', 'workout', '2026-12-14', id('2026-12-14', 18, 2))) },
    'day:2026-12-16': { title: 'Wednesday, December 16', ends: ['day:2026-12-15', undefined], ['session:' + id('2026-12-16', 18) + ':2026-12-16']: ['1 | Pull | 2 lifts, 2,430 lb, Apple Watch | -',
      'Barbell Row | Record | Best of 2 sets, effort 8 | 155 lb × 6 | 155 lb × 6 / 155 lb × 6 | -', 'Pull Up | Record | 1 set, effort 8 | +10 lb × 3 | - | -'].concat(taps('session', 'workout', '2026-12-16', id('2026-12-16', 18))) },
    'day:2026-12-11': { title: 'Friday, December 11', ends: ['day:2026-12-09', 'day:2026-12-12'], ['session:' + id('2026-12-11', 18) + ':2026-12-11']: ['1 | Legs | 2 lifts, 2,400 lb | Knees fine.',
      'Back Squat | - | Best of 2 sets, first time, effort 8 | 200 lb × 6 | 200 lb × 6 / 200 lb × 6 | -', 'Plank | - | 1 set, first time, effort 8 | 60 s | - | -'].concat(taps('session', 'workout', '2026-12-11', id('2026-12-11', 18))) },
    'day:2026-12-12': { title: 'Saturday, December 12', ends: ['day:2026-12-11', 'day:2026-12-13'], ['run:' + id('2026-12-12', 7) + ':2026-12-12']: ['2 | Long run | Apple Health | -',
      '10 km = distance', '55:00 = time', '5:30 per km = pace', '148 = heart rate'].concat(taps('run', 'run', '2026-12-12', id('2026-12-12', 7))) },
    'day:2026-12-15': { title: 'Tuesday, December 15', ends: ['day:2026-12-14', 'day:2026-12-16'], ['run:' + id('2026-12-15', 7) + ':2026-12-15']: ['2 | Easy run | - | Wind from the sea.', '5 km = distance', '26:00 = time', '5:12 per km = pace'].concat(taps('run', 'run', '2026-12-15', id('2026-12-15', 7))) },
    'day:2026-12-13': { title: 'Sunday, December 13', ends: ['day:2026-12-12', 'day:2026-12-14'], ['sport:' + id('2026-12-13', 12) + ':2026-12-13']: ['4 | Pickleball | 90 min, won 3 sets to 1, vs Sam | -'].concat(taps('sport', 'activity', '2026-12-13', id('2026-12-13', 12))) },
    'lift:Bench Press': { title: 'Bench Press', curve: ['204 | lb estimated | What you could lift once today | least 13 | - | Record | 225 Goal 225 lb',
        '2026-10-26 | 180 | 180 | Monday, October 26', '2026-11-02 | 186 | 186 | Monday, November 2 *', '2026-11-09 | 192 | 192 | Monday, November 9 *', '2026-11-16 | 180 | 180 | Monday, November 16', '2026-11-23 | 192 | 192 | Monday, November 23',
        '2026-11-30 | 198 | 198 | Monday, November 30 *', '2026-12-07 | 198 | 198 | Monday, December 7', '2026-12-14 | 204 | 204 | Monday, December 14 *',
        '4w | 4 weeks | 2026-11-16 | Up 24 lb in 4 weeks', '3m | 3 months | 2026-09-18 | Up 24 lb in 4 weeks, up 24 lb since October 26', '6m | 6 months | 2026-06-18 | Up 24 lb in 4 weeks, up 24 lb since October 26', 'all | All | 2026-10-26 | Up 24 lb in 4 weeks, up 24 lb since October 26', 'opens on 6m'],
      'lift.now': ['lift.last | Last time | Monday, December 14 | 170 lb × 6 > page:day:2026-12-14', 'lift.record | Record | December 14 | 170 lb × 6 > page:records:Bench Press', 'lift.goal | Goal | Heaviest so far 170 lb | 225 lb > page:goals', 'foot: ' + LIME],
      'lift.block': ['PEAK block | -', 'lift.start | Planned at the start | - | 167.5 lb', 'lift.best | Best this programme | 2.5 lb more | 170 lb', 'lift.pace | At this pace | Estimated, around December 26 | 210 lb'] },
    'lift:Pull Up': { title: 'Pull Up', curve: ['208 | lb estimated, with your body weight | What you could lift once today | least 13 | - | Record | -', '2026-12-09 | 209 | 209 | Wednesday, December 9', '2026-12-16 | 208 | 208 | Wednesday, December 16 *',
        '4w | 4 weeks | 2026-11-20 | Down 1 lb since December 9', '3m | 3 months | 2026-09-18 | Down 1 lb since December 9', '6m | 6 months | 2026-06-18 | Down 1 lb since December 9', 'all | All | 2026-12-09 | Down 1 lb since December 9', 'opens on 6m'],
      'lift.now': ['lift.last | Last time | Wednesday, December 16 | +10 lb × 3 > page:day:2026-12-16', 'lift.record | Record | December 16, added load | +10 lb × 3 > page:records:Pull Up', 'foot: ' + LIME] },
    'lift:Back Squat': { title: 'Back Squat', num: ['240 | lb estimated | What you could lift once today | -'], soon: ['The line starts on the second day you do it.'],
      'lift.now': ['lift.last | Last time | Friday, December 11 | 200 lb × 6 > page:day:2026-12-11', 'lift.record | Heaviest so far | December 11 | 200 lb × 6 > page:records:Back Squat', 'lift.goal | Goal | Heaviest so far 200 lb | Not set > page:goals'],
      'lift.block': ['PEAK block | -', 'lift.start | Planned at the start | - | 250 lb', 'lift.best | Best this programme | 50 lb less | 200 lb'] },
    'records:Bench Press': { title: 'Bench Press records', records: ['record.5 | 170 lb × 6 | December 14 | 5 lb more > page:day:2026-12-14', 'record.4 | 165 lb × 6 | November 30 | 5 lb more > page:day:2026-11-30', 'record.3 | 160 lb × 6 | November 9 | 5 lb more > page:day:2026-11-09',
      'record.2 | 155 lb × 6 | November 2 | 5 lb more > page:day:2026-11-02', 'record.1 | 150 lb × 6 | October 26 | The first > page:day:2026-10-26', RECORDS] },
    'records:Pull Up': { title: 'Pull Up records', records: ['record.2 | +10 lb × 3 | December 16 | 10 lb more > page:day:2026-12-16', 'record.1 | 5 reps | December 9 | The first > page:day:2026-12-09', 'foot: Each one was the most weight added up to that day.'] },
    lifts: { title: 'All lifts', lifts: ['5 lifts | What you could lift once', 'lift:Back Squat | Back Squat | Heaviest so far 200 lb × 6, December 11 | 240 lb | - | - > page:lift:Back Squat', 'lift:Pull Up | Pull Up | Record +10 lb × 3, December 16 | 208 lb | - | - > page:lift:Pull Up',
      'lift:Bench Press | Bench Press | Record 170 lb × 6, December 14 | 204 lb | - | - > page:lift:Bench Press', 'lift:Barbell Row | Barbell Row | Record 155 lb × 6, December 16 | 186 lb | - | - > page:lift:Barbell Row',
      'lift:Overhead Press | Overhead Press | Heaviest so far 100 lb × 6, December 14 | 120 lb | - | - > page:lift:Overhead Press'] },
    week: { title: 'Programme week', week: ['Week 9 | of 12 | ' + MOVES, 'down > act:week value:8 spoken:One week back', 'up > act:week value:10 spoken:One week on'] },
    pace: { title: 'Pace', curve: ['5:26 | per km | The average of your last 4 weeks | least 15, flipped | Faster is higher | - | -',
        '2026-11-09 | 330 | 5:30 | 4 weeks to November 15', '2026-11-16 | 330 | 5:30 | 4 weeks to November 22', '2026-11-23 | 330 | 5:30 | 4 weeks to November 29', '2026-11-30 | 330 | 5:30 | 4 weeks to December 6', '2026-12-07 | 330 | 5:30 | 4 weeks to December 13', '2026-12-14 | 326 | 5:26 | 4 weeks to December 18',
        '4w | 4 weeks | 2026-11-16 | 4 s faster than 4 weeks ago', '3m | 3 months | 2026-09-18 | 4 s faster since November 9', '6m | 6 months | 2026-06-18 | 4 s faster since November 9', 'all | All | 2026-11-09 | 4 s faster since November 9', 'opens on 6m'],
      'pace.rows': ['run.5k | Best 5 km | December 15 | 26:00 > page:day:2026-12-15', 'run.10k | Best 10 km | December 12 | 55:00 > page:day:2026-12-12', 'run.goal | 5 km goal | 1:00 to go | 25:00 > page:goals', 'foot: Minutes per km. Each point is the average of 4 weeks.'] },
    weight: { title: 'Body weight', curve: ['179.4 | lb | Weighed on December 17 | least 3 | - | - | 175 Goal 175 lb', '2026-11-10 | 182 | 182 | Tuesday, November 10', '2026-12-08 | 180 | 180 | Tuesday, December 8', '2026-12-17 | 179.4 | 179.4 | Thursday, December 17',
        '4w | 4 weeks | 2026-11-20 | Down 0.6 lb since December 8', '3m | 3 months | 2026-09-18 | Down 2.6 lb since November 10', '6m | 6 months | 2026-06-18 | Down 2.6 lb since November 10', 'all | All | 2026-11-10 | Down 2.6 lb since November 10', 'opens on 6m'],
      'weight.goal': ['goal | Goal | 4.4 lb to go | 175 lb > page:goals', AT_LOG] },
    goals: { title: 'Goals', 'goals.set': ['goal.bench | Bench press | Heaviest so far 170 lb, 55 lb to go | 225 | lb | decimal | Bench press goal in lb | 0.76 | goal.bench', 'goal.5k | 5 km run | Best so far 26:00, 1:00 to go | 25:00 | min | clock | 5 km goal in minutes and seconds | 0.96 | goal.5k',
        'goal.weight | Body weight | Now 179.4 lb, 4.4 lb to go | 175 | lb | decimal | Body weight goal in lb | 0.37 | goal.weight'],
      'goals.none': ['No goal yet | -', 'goal.squat | Back squat | Heaviest so far 200 lb | - | lb | decimal | Back squat goal in lb | - | goal.squat', EMPTY_GOAL] },
    milestones: { title: 'Milestones', next: ['6 | day streak | 1 to go until 7 | 0.86'], earned: ['Earned | -', 'm.sess-10 | 10 workouts | December 14 | - | won', 'm.km-25 | 25 km run | - | - | won'] },
    activities: { title: 'Activities', hours: ['2.5 | hours | In the last 4 weeks | -'], types: ['type.Pickleball | Pickleball | 2 times | 2.5 hours'], when: ['act.last | Last time | Sunday, December 13 | Pickleball > page:day:2026-12-13', 'act.long | Longest | Cycling, July 4 | 120 min > page:day:2026-07-04'] },
    totals: { title: 'Totals and averages', all: ['Since your first log | July 4', 'all.workouts | Workouts | - | 11', 'all.lifted | Lifted | - | 24,810 lb', 'all.runs | Runs | - | 4', 'all.distance | Distance run | - | 28.2 km', 'all.activities | Activities | - | 3', 'all.records | Records | - | 6'],
      avg: ['Averages | -', 'avg.effort | Effort | Over the last 4 weeks | 8 of 10', 'avg.pace | Pace of every run | - | 5:27 per km', 'avg.fastest | Fastest run | 5 km, December 15 | 5:12 per km > page:day:2026-12-15', 'avg.week | Biggest running week | Week of December 7 | 10 km'],
      lifted: ['Lifted per workout | -', 'vol.Push | Push | The last 8 workouts | 3,120 lb | Up 1,320 lb | 1800 1860 1920 1800 1920 1980 1980 3120', 'vol.Pull | Pull | The last 2 workouts | 2,430 lb | Down 1,170 lb | 3600 2430', 'foot: Each change is from the first to the last of them.'],
      each: ['Each activity | -', 'each.Pickleball | Pickleball | Won 1, lost 1, 50% won, 75 min on average | 2 times', 'each.Cycling | Cycling | 40 km, 120 min | 1 time'] },
  },
  'kg-miles-lime': {
    'lift:Bench Press': { title: 'Bench Press', curve: ['93 | kg estimated | What you could lift once today | least 6 | - | Record | 102 Goal 102 kg', '2026-10-26 | 82 | 82 | Monday, October 26', '2026-11-02 | 84 | 84 | Monday, November 2 *', '2026-11-09 | 87 | 87 | Monday, November 9 *', '2026-11-16 | 82 | 82 | Monday, November 16', '2026-11-23 | 87 | 87 | Monday, November 23',
        '2026-11-30 | 90 | 90 | Monday, November 30 *', '2026-12-07 | 90 | 90 | Monday, December 7', '2026-12-14 | 93 | 93 | Monday, December 14 *',
        '4w | 4 weeks | 2026-11-16 | Up 11 kg in 4 weeks', '3m | 3 months | 2026-09-18 | Up 11 kg in 4 weeks, up 11 kg since October 26', '6m | 6 months | 2026-06-18 | Up 11 kg in 4 weeks, up 11 kg since October 26', 'all | All | 2026-10-26 | Up 11 kg in 4 weeks, up 11 kg since October 26', 'opens on 6m'],
      'lift.now': ['lift.last | Last time | Monday, December 14 | 77 kg × 6 > page:day:2026-12-14', 'lift.record | Record | December 14 | 77 kg × 6 > page:records:Bench Press', 'lift.goal | Goal | Heaviest so far 77 kg | 102 kg > page:goals', 'foot: ' + LIME.replace('A lime dot', 'A ring')],
      'lift.block': ['PEAK block | -', 'lift.start | Planned at the start | - | 76 kg', 'lift.best | Best this programme | 1 kg more | 77 kg', 'lift.pace | At this pace | Estimated, around December 26 | 95.5 kg'] },
    pace: { title: 'Pace', curve: ['8:45 | per mi | The average of your last 4 weeks | least 15, flipped | Faster is higher | - | -',
        '2026-11-09 | 531 | 8:51 | 4 weeks to November 15', '2026-11-16 | 531 | 8:51 | 4 weeks to November 22', '2026-11-23 | 531 | 8:51 | 4 weeks to November 29', '2026-11-30 | 531 | 8:51 | 4 weeks to December 6', '2026-12-07 | 531 | 8:51 | 4 weeks to December 13', '2026-12-14 | 525 | 8:45 | 4 weeks to December 18',
        '4w | 4 weeks | 2026-11-16 | 6 s faster than 4 weeks ago', '3m | 3 months | 2026-09-18 | 6 s faster since November 9', '6m | 6 months | 2026-06-18 | 6 s faster since November 9', 'all | All | 2026-11-09 | 6 s faster since November 9', 'opens on 6m'],
      'pace.rows': ['run.5k | Best 5 km | December 15 | 26:00 > page:day:2026-12-15', 'run.10k | Best 10 km | December 12 | 55:00 > page:day:2026-12-12', 'run.goal | 5 km goal | 1:00 to go | 25:00 > page:goals', 'foot: Minutes per mi. Each point is the average of 4 weeks.'] },
    weight: { title: 'Body weight', curve: ['81.4 | kg | Weighed on December 17 | least 1.5 | - | - | 79.4 Goal 79.4 kg', '2026-11-10 | 82.6 | 82.6 | Tuesday, November 10', '2026-12-08 | 81.6 | 81.6 | Tuesday, December 8', '2026-12-17 | 81.4 | 81.4 | Thursday, December 17',
        '4w | 4 weeks | 2026-11-20 | Down 0.2 kg since December 8', '3m | 3 months | 2026-09-18 | Down 1.2 kg since November 10', '6m | 6 months | 2026-06-18 | Down 1.2 kg since November 10', 'all | All | 2026-11-10 | Down 1.2 kg since November 10', 'opens on 6m'],
      'weight.goal': ['goal | Goal | 2 kg to go | 79.4 kg > page:goals', AT_LOG] },
    goals: { title: 'Goals', 'goals.set': ['goal.bench | Bench press | Heaviest so far 77 kg, 25 kg to go | 102 | kg | decimal | Bench press goal in kg | 0.76 | goal.bench', 'goal.5k | 5 km run | Best so far 26:00, 1:00 to go | 25:00 | min | clock | 5 km goal in minutes and seconds | 0.96 | goal.5k',
        'goal.weight | Body weight | Now 81.4 kg, 2 kg to go | 79.4 | kg | decimal | Body weight goal in kg | 0.37 | goal.weight'],
      'goals.none': ['No goal yet | -', 'goal.squat | Back squat | Heaviest so far 90.5 kg | - | kg | decimal | Back squat goal in kg | - | goal.squat', EMPTY_GOAL] },
  },
  empty: { goals: { title: 'Goals', 'goals.none': ['No goal yet | -', 'goal.bench | Bench press | Nothing lifted yet | - | lb | decimal | Bench press goal in lb | - | goal.bench', 'goal.squat | Back squat | Nothing lifted yet | - | lb | decimal | Back squat goal in lb | - | goal.squat',
    'goal.5k | 5 km run | No 5 km run yet | - | min | clock | 5 km goal in minutes and seconds | - | goal.5k', 'goal.weight | Body weight | No weigh-in yet | - | lb | decimal | Body weight goal in lb | - | goal.weight'] } },
  'one-workout': { 'records:Bench Press': { title: 'Bench Press records', records: ['record.1 | 150 lb × 6 | December 18 | The first > page:day:2026-12-18', RECORDS] } },
  // the last run weeks ago: no "last 4 weeks", and a change with both its ends
  'only-runs': { pace: { title: 'Pace', curve: ['6:00 | per km | The average of the 4 weeks to November 29 | least 15, flipped | Faster is higher | - | -',
        '2026-11-02 | 360 | 6:00 | 4 weeks to November 8', '2026-11-09 | 360 | 6:00 | 4 weeks to November 15', '2026-11-16 | 360 | 6:00 | 4 weeks to November 22', '2026-11-23 | 360 | 6:00 | 4 weeks to November 29',
        '3m | 3 months | 2026-09-18 | No change from November 2 to November 23', '6m | 6 months | 2026-06-18 | No change from November 2 to November 23', 'all | All | 2026-11-02 | No change from November 2 to November 23', 'opens on 6m'],
      'pace.rows': ['run.5k | Best 5 km | November 3 | 30:00 > page:day:2026-11-03', 'run.goal | 5 km goal | - | Not set > page:goals', 'foot: Minutes per km. Each point is the average of 4 weeks.'] } },
  'only-activities': {
    activities: { title: 'Activities', none: ['None in the last 4 weeks.'], when: ['act.last | Last time | Friday, October 2 | Yoga > page:day:2026-10-02', 'act.long | Longest | Yoga, October 2 | 45 min > page:day:2026-10-02'] },
    totals: { title: 'Totals and averages', all: ['Since your first log | October 2', 'all.activities | Activities | - | 1'], each: ['Each activity | -', 'each.Yoga | Yoga | 45 min | 1 time'] } },
  'before-start': { week: { title: 'Programme week', week: ['Week 1 | of 12 | It starts Monday, December 21.', 'down', 'up'] } },
  'last-week': { week: { title: 'Programme week', week: ['Week 12 | of 12 | ' + MOVES, 'down > act:week value:11 spoken:One week back', 'up'] } },
  sunday: { recap: { title: 'Your week', hero: ['8 | training days without a miss | - | -'],
      'recap.week': ['week.workouts | Workouts | - | 4', 'week.lifted | Lifted | - | 10,110 lb', 'week.runs | Runs | 11 km | 2', 'week.weight | Body weight | - | Down 0.4 lb > page:weight'],
      'recap.records': ['4 records | -', 'week.record.0 | Back Squat | Friday, December 18 | 210 lb × 6 > page:day:2026-12-18', 'week.record.1 | Barbell Row | Wednesday, December 16 | 155 lb × 6 > page:day:2026-12-16', 'week.record.2 | Pull Up | Wednesday, December 16 | +10 lb × 3 > page:day:2026-12-16',
        'week.record.3 | Bench Press (Top Set) | Monday, December 14 | 170 lb × 6 > page:day:2026-12-14'] },
    totals: { title: 'Totals and averages', only: 'retro', retro: ['Four weeks ago, November 23, Push: Bench Press at 160 lb. Four weeks of showing up since.'] } },
  'old-shapes': {
    'day:2026-12-15': { title: 'Tuesday, December 15', ends: ['day:2026-12-14', undefined], 'session:5:2026-12-15': ['1 | Push | 2 lifts, 1,800 lb | -', 'Bench Press | - | Best of 2 sets, first time | 150 lb × 6 | 150 lb × 6, effort 8 / 150 lb × 6, effort 9 | -', 'RKC Plank | - | 1 set, first time | 45 s | - | -'].concat(taps('session', 'workout', '2026-12-15', 5)) },
    // logged with no id: the page gave it one at boot, its day's noon
    'day:2026-12-14': { title: 'Monday, December 14', ends: ['day:2026-12-13', 'day:2026-12-15'], ['session:' + NOON + ':2026-12-14']: ['1 | Pull | 2 lifts, 1,200 lb | -', '__proto__ | - | 1 set, first time | 100 lb × 6 | - | -', 'constructor | - | Best of 2 sets, first time | 50 lb × 6 | 50 lb × 6 / 50 lb × 6 | -'].concat(taps('session', 'workout', '2026-12-14', NOON)) },
    'day:2026-12-10': { title: 'Thursday, December 10', ends: [undefined, 'day:2026-12-11'], 'run:12:2026-12-10': ['2 | Run | - | -', '3 km = distance', 'quick = time'].concat(taps('run', 'run', '2026-12-10', 12)) },
    'day:2026-12-11': { title: 'Friday, December 11', ends: ['day:2026-12-10', 'day:2026-12-12'], 'sport:22:2026-12-11': ['4 | CrossFit | Fran, 4:50 | -'].concat(taps('sport', 'activity', '2026-12-11', 22)), 'sport:23:2026-12-11': ['4 | CrossFit | Fran, 4:30 | -'].concat(taps('sport', 'activity', '2026-12-11', 23)) },
    'lift:__proto__': { title: '__proto__', only: 'num', num: ['120 | lb estimated | What you could lift once today | -'] },
    totals: { title: 'Totals and averages', only: 'again', again: ['Done more than once | -', 'again.0 | Fran | 2 times, best 4:30, better than the time before | 4:30'] },
  },
};
Object.assign(PAGES, {
  sparse: {
    'lift:Bench Press': { title: 'Bench Press', only: 'curve', curve: ['192 | lb estimated | What you could lift once today | least 13 | - | Record | -', '2026-09-25 | 180 | 180 | Friday, September 25', '2026-11-20 | 192 | 192 | Friday, November 20 *',
      '3m | 3 months | 2026-09-18 | Up 12 lb since September 25', '6m | 6 months | 2026-06-18 | Up 12 lb since September 25', 'all | All | 2026-09-25 | Up 12 lb since September 25', 'opens on 6m'] },
    totals: { title: 'Totals and averages', only: 'retro', retro: ['Four weeks ago, November 20, Push: Bench Press at 160 lb.'] },
  },
  edges: {
    'day:2026-12-10': { title: 'Thursday, December 10', ends: ['day:2026-12-09', 'day:2026-12-15'], ['session:' + id('2026-12-10', 18) + ':2026-12-10']: ['1 | Legs | 1 lift | -', 'Plank | - | Best of 2 sets, first time, effort 8 | 60 s | 45 s / 60 s | -'].concat(taps('session', 'workout', '2026-12-10', id('2026-12-10', 18))) },
    'lift:Bench Press': { title: 'Bench Press', only: 'soon', soon: ['The line starts on the second day you do it.'] },
    milestones: { title: 'Milestones', only: 'next', next: ['99.9 | km run | 0.1 to go until 100 | 0.99'] },
    totals: { title: 'Totals and averages', only: 'each', each: ['Each activity | -', 'each.Basketball | Basketball | Won 1, drew 1, 45 min on average | 2 times', 'each.Pickleball | Pickleball | Won 1, 60 min | 1 time'] },
  },
  lighter: { totals: { title: 'Totals and averages', only: 'lifted', lifted: ['Lifted per workout | -', 'vol.Push | Push | The last 6 workouts | 950 lb | Up 75 lb | 875 890 905 920 935 950', 'vol.Pull | Pull | The last 2 workouts | 4,320 lb | No change | 4800 4320',
    'foot: Each change is from the first to the last of them, with your body weight the same in both.'] } },
});
// what has no page in a state (the web has nothing there either), and no key that is only a property's name
const NOWHERE = {
  everyday: ['day:2026-12-10', 'day:', 'day', 'day:yesterday', 'lift:Nothing', 'lift:Plank', 'lift', 'records:Plank', 'records:', 'goals:x', 'recap', 'constructor', '__proto__', 'toString', ''],
  'no-programme': ['week'], 'one-workout': ['week', 'milestones', 'activities', 'pace', 'weight'], empty: ['lifts', 'totals', 'pace', 'weight', 'activities', 'milestones'], 'old-shapes': ['day:2026-12-09', 'lift:Back Squat (Top Set) x'],
};
[...new Set(Object.keys(PAGES).concat(Object.keys(NOWHERE)))].forEach((name) => {
  serial('the pages, ' + name + ': every block and word as typed, and none where there is nothing', async () => {
    await using(name, async (app, page) => {
      const want = PAGES[name] || {}, bad = [], got = await page.evaluate((keys) => keys.map((k) => { const p = _prgPage(k); return p && JSON.parse(_nativeJSON(p)); }), Object.keys(want));
      Object.keys(want).forEach((key, i) => {
        const p = got[i], { title, ends, only, ...blocks } = want[key]; if (!p) { bad.push(key + ' is not there'); return; }
        if (p.key !== key || p.title !== title || !!p.card !== /^day:/.test(key) || J([p.prev, p.next]) !== J(ends || [undefined, undefined])) bad.push(key + ': ' + J([p.key, p.title, p.card, p.prev, p.next]));
        const ids = p.blocks.map((b) => b.id); if (!only && J(ids) !== J(Object.keys(blocks))) bad.push(key + ' blocks: ' + J(ids));
        bad.push(...differ(lines(p.blocks), blocks).map((x) => key + ' ' + x));
      });
      const none = await page.evaluate((keys) => keys.filter((k) => _prgPage(k)), NOWHERE[name] || []); if (none.length) bad.push('there is a page behind ' + J(none));
      assert(!bad.length, bad.join('\n    '));
    });
  });
});

// Sunday's opening sentence, by what it can be about: the line under it says something the number above does not, or is not there.
serial('the recap says no thing twice: a line under the number only where it adds to it', async () => {
  await using('sunday', async (app, page) => {
    const r = await page.evaluate(() => {
      const o = {}, say = (k) => { const p = _prgPage('recap').blocks; o[k] = [p[0].num + ' ' + p[0].unit + (p[0].words ? ' / ' + p[0].words : ''), p[1].kind === 'note' ? p[1].text : '']; };
      _progressHeroVariants().forEach((v) => { localStorage.setItem('kt_progress_hero', JSON.stringify({ date: todayISO(), pick: v.key })); say(v.key); });
      localStorage.setItem('kt_progress_hero', JSON.stringify({ date: todayISO(), pick: 'streak' })); lsSet('kt_sessions', getSessions().filter((s) => s.date !== todayISO())); say('due tomorrow');
      return o;
    });
    assert(J(r) === J({ streak: ['8 training days without a miss', ''], weekTally: ['6 workouts and runs / This week so far', ''], block: ['Week 9 of 12', '75% through the programme. Back half. Push.'],
      bw: ['179 lb / Down 3 lb since your first weigh-in', ''], total: ['13 workouts logged', ''], prs: ['4 lifts with a record', ''], 'due tomorrow': ['8 training days without a miss', 'Nothing is due today. Stack tomorrow and you\'re at 9.'] }), J(r));
  });
});

// Two workouts of a lift, the last 0 to 28 days ago and the other 26 to 58 days before it: "4 weeks" is said of the two only
// where the older one is 28 to 35 days back, and no range called 4 weeks starts earlier than that.
serial('four weeks are said of four weeks, whenever the two workouts were', async () => {
  await using('empty-no-programme', async (app, page) => {
    const r = await page.evaluate(() => {
      const T = todayISO(), bad = [], n = { four: 0, since: 0, none: 0 }, back = (d) => Math.round((new Date(T + 'T12:00:00') - new Date(d + 'T12:00:00')) / 864e5), W = (d, w) => ({ id: new Date(d + 'T18:00:00').getTime(), date: d, type: 'Push', week: 1, exercises: [{ name: 'Bench Press', sets: 1, reps: [6], weight: w, weightLog: [w] }] });
      for (let last = 0; last <= 28; last += 2) for (let gap = 26; gap <= 58; gap++) {
        const was = addDays(T, -last - gap), day = _prgDate(was); lsSet('kt_sessions', [W(addDays(T, -last), 160), W(was, 150)]);
        const S = _progressModel(1).blocks.filter((b) => b.id === 'strength')[0], curve = _prgPage('lift:Bench Press').blocks[0], all = curve.ranges[curve.ranges.length - 1], age = last + gap, in4 = age >= 28 && age <= 35;
        const want = in4 && gap >= 28 ? 'Up 12 lb in 4 weeks' : 'Up 12 lb since ' + day, change = gap >= 28 && gap <= 56, foot = !change ? undefined : in4 ? 'Each change is over the last 4 weeks.' : 'Each change is against a workout 4 to 8 weeks before the last one.';
        n[!change ? 'none' : in4 ? 'four' : 'since']++;
        if (all.words !== want || S.foot !== foot || S.rows[0].change !== (change ? 'Up 12 lb' : undefined) || curve.ranges.some((x) => x.id === '4w' && back(x.from) > 35)) bad.push([last, gap, all.words, S.foot, S.rows[0].change, curve.ranges.map((x) => x.id + ' ' + x.from)]);
      }
      return { bad: bad.slice(0, 4), many: bad.length, n };
    });
    assert(!r.many && r.n.four >= 20 && r.n.since > 300 && r.n.none > 50, J(r));
  });
});

serial('a hair under 100 km is not there yet, in kilometres and in miles', async () => {
  await using('edges', async (app, page) => {
    const r = await page.evaluate(() => [99.96, 99.94, 99.4].map((km) => { lsSet('kt_runs', [{ id: 1, date: todayISO(), distance: km, time: '', type: 'easy' }]); return ['km', 'mi'].map((u) => { setUnitD(u); const b = _prgPage('milestones').blocks[0]; return [b.num, b.unit, b.words].join(' '); }); }));
    assert(J(r) === J([['99.9 km run 0.1 to go until 100', '62.1 mi run 0.1 to go until 62.2'], ['99.9 km run 0.1 to go until 100', '62.1 mi run 0.1 to go until 62.2'], ['99.4 km run 0.6 to go until 100', '61.8 mi run 0.3 to go until 62.1']]), J(r));
  });
});

serial('the words of four weeks ago praise only four weeks without a gap of more than one', async () => {
  await using('empty-no-programme', async (app, page) => {
    const r = await page.evaluate(() => [[21, 14, 7], [21, 14, 7, 0], [21], [21, 14], [20, 12, 5], [28, 20, 13, 6], []].map((on) => {
      const T = todayISO(); lsSet('kt_sessions', [{ id: 1, date: addDays(T, -28), type: 'Push', week: 1, exercises: [{ name: 'Dips', sets: 1, reps: [6], weight: 10, weightLog: [10] }] }]);
      lsSet('kt_runs', on.map((n) => ({ id: 100 + n, date: addDays(T, -n), distance: 5, time: '30:00', type: 'easy' })));
      const box = document.createElement('div'); box.innerHTML = renderRetroCard(getSessions()); const web = box.textContent, note = _prgPage('totals').blocks.filter((b) => b.id === 'retro')[0].text;
      return [/Four weeks of showing up since\.$/.test(web), /: Dips at 10 lb\.( Four weeks of showing up since\.)?$/.exec(note)[1] !== undefined];
    }));
    assert(J(r) === J([[true, true], [true, true], [false, false], [false, false], [false, false], [false, false], [false, false]]), J(r));
  });
});

// Every page a tap leads to is there, whatever the logs: from the screen on, page by page. No word of the app's is one this
// tab does not use, nothing reads undefined, and no two things on a page share a name (Swift tells them apart by it).
const crawl = (page) => page.evaluate(() => {
  const seen = {}, bad = [], look = (what, blocks) => {
    const ids = {}, one = (id) => { if (ids[id]) bad.push(what + ': twice ' + id); ids[id] = 1; }, go = [];
    blocks.forEach((b) => { one(b.id); (b.rows || []).forEach((r) => one(b.id + '/' + r.id)); });
    JSON.stringify(blocks, (k, v) => { if (k === 'page' && typeof v === 'string') go.push(v);
      if (typeof v === 'string' && !/^(id|act|open|key|page|note)$/.test(k) && /\bsessions?\b|\bPRs?\b|undefined|NaN|null|\[object|^\u2014|\u2014$|^$/i.test(v) && !(k === 'value' && v === '')) bad.push(what + ' ' + k + ': ' + v); return v; });
    return go;
  };
  let todo = look('screen', _progressModel(1).blocks).concat(hasCustomRoutine() ? 'week' : []);
  while (todo.length) { const k = todo.pop(); if (seen[k]) continue; seen[k] = 1; const p = _prgPage(k); if (!p) { bad.push('no page: ' + k); continue; }
    todo = todo.concat(look(k, JSON.parse(_nativeJSON(p)).blocks), p.prev || [], p.next || []); }
  return { bad, n: Object.keys(seen).length };
});
serial('every page a tap leads to is there, in every state and in the demo log, each thing on it with a name of its own', async () => {
  const n = {};
  for (const name of Object.keys(STATES)) await using(name, async (app, page) => { const r = await crawl(page); n[name] = r.n; assert(!r.bad.length, name + ': ' + r.bad.slice(0, 8).join('\n    ')); });
  const app = await boot({ native: true, shell: 'tabs66' });
  try { await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 }); const r = await crawl(app.page); n.demo = r.n; assert(!r.bad.length, 'demo: ' + r.bad.slice(0, 8).join('\n    ')); } finally { await app.close(); }
  assert(n.everyday > 25 && n.demo > 25 && n.empty === 2, 'pages walked: ' + J(n));
});

// ── What its taps do ── Each beside the web's own way on a second copy of the same log: afterwards both have stored the
// same, and Undo gives a log back as it was to the byte (but for the order a list of loads stands in).
const ROW = { id: at('2026-12-16', 18), kind: 'session', day: '2026-12-16' }, JOG = { id: at('2026-12-15', 7), kind: 'run', day: '2026-12-15' }, HEALTH = { id: at('2026-12-12', 7), kind: 'run', day: '2026-12-12' }, GAME = { id: at('2026-12-13', 12), kind: 'sport', day: '2026-12-13' };
const of = (x) => x.kind + ':' + x.id + ':' + x.day;
// The everyday log, its last Pull workout the one that set the row's working weight (150 before it).
const ACTS = (() => {
  const s = JSON.parse(STATES.everyday.seed.kt_sessions);
  s.filter((x) => x.id === ROW.id)[0].wSet = { 'Barbell Row': [150, 155] };
  return { kt_sessions: J(s), kt_weights: J({ 'Back Squat': 200, 'Barbell Row': 155, 'Bench Press': 170 }), kt_run_goal: '5:20', kt_last_export: '0', kt_backup_snooze: '0' };
})();
const LOG_INIT = `(() => {
  // what is stored, less the app's own bookkeeping; the moment something was pressed is masked
  // by index: under STORE=shadow the facade's own keys are its methods
  window.__keys = () => Array.from({ length: localStorage.length }, (_, i) => localStorage.key(i));
  window.__kept = () => { const o = {}; __keys().sort().forEach((k) => {
    if (!/^kt_/.test(k) || /^kt_(wch_log|err_log|last_open|coach_card_|cached|ota_|last_seen|debrief|native_|progress_hero|last_autobackup)/.test(k)) return;
    let v = localStorage.getItem(k);
    if (/^kt_(weights|prs)$/.test(k)) { const w = JSON.parse(v) || {}; v = JSON.stringify(Object.keys(w).sort().map((n) => [n, w[n]])); }
    if (k === 'kt_hk_gone' && v === '[]') return;   // the list of deleted Health logs, empty again after an Undo: as none
    if (k === 'kt_bw_goal_set') v = v.replace(/"at":\\d+/, '"at":0');
    if (/^kt_(last_export|backup_snooze)$/.test(k) && +v > 0) v = 'now';
    o[k] = v; }); return o; };
  if (window.Capacitor && Capacitor.Plugins) Capacitor.Plugins.Filesystem = { mkdir: async () => ({}), writeFile: async () => ({ uri: 'x' }) };
  window.__wait = (ms) => new Promise((r) => setTimeout(r, ms || 60));
})();`;
const changed = (a, b) => Object.keys(Object.assign({}, a, b)).filter((k) => a[k] !== b[k]);
// steps: [what, the native act [id, value], the web's way (a function in the page and its argument), the toast, the keys
// it must change, and undo: true where the toast has an Undo]
async function besideWeb(steps, seed) {
  const o = { init: LOG_INIT, seed: Object.assign({}, ACTS, seed) };
  await using('everyday', async (app, page) => {
    await using('everyday', async (web, wpage) => {
      await page.evaluate(async () => { switchTab('progress'); await __wait(); }); await wpage.evaluate(async () => { switchTab('progress'); await __wait(); });
      for (const [what, act, [fn, arg], toast, keys, undo] of steps) {
        const before = await page.evaluate(() => __kept()), was = await wpage.evaluate(() => __kept());
        assert(!changed(before, was).length, what + ': the two copies start alike: ' + J(changed(before, was).map((k) => [k, before[k], was[k]])));
        const n = await page.evaluate(() => __fpShell.calls.length);
        const r = await page.evaluate(async (a) => { const x = await FPScreens.call('progress.act', { id: a[0], value: a[1] }); await __wait(120); return x; }, act);
        const said = await page.evaluate((n) => { const c = __fpShell.calls.slice(n); return { toasts: c.filter((x) => x[0] === 'toast').map((x) => x[1]), models: c.filter((x) => x[0] === 'model' && x[1].screen === 'progress').length }; }, n);
        assert(r.ok === true && said.models === 1, what + ': taken, one model: ' + J([r, said]));
        assert(J(said.toasts.map((t) => t.text)) === J(toast ? [toast] : []) && !!(said.toasts[0] || {}).undo === !!undo, what + ': its words: ' + J(said.toasts));
        await wpage.evaluate(async (a) => { await (0, eval)('(' + a.fn + ')')(a.arg); await __wait(120); }, { fn: String(fn), arg });
        const now = await page.evaluate(() => __kept()), theirs = await wpage.evaluate(() => __kept());
        assert(J(changed(before, now).sort()) === J(keys.slice().sort()), what + ' changes: ' + J(changed(before, now).map((k) => [k, before[k], now[k]])).slice(0, 1500));
        assert(!changed(now, theirs).length, what + ', beside the web\'s: ' + J(changed(now, theirs).map((k) => [k, now[k], theirs[k]])).slice(0, 1500));
        if (undo) {
          const u = await page.evaluate(async (id) => { const x = await FPScreens.call('toast.undo', { id }); await __wait(120); return [x.ok, __kept()]; }, said.toasts[0].undo);
          assert(u[0] === true && !changed(before, u[1]).length, what + ', undone: ' + J(changed(before, u[1]).map((k) => [k, before[k], u[1][k]])).slice(0, 1500));
          await wpage.evaluate((a) => { __keys().forEach((k) => { if (/^kt_/.test(k) && !(k in a)) lsDel(k); }); }, was);
          // the web's copy starts again from its own log
          await wpage.evaluate(async (was) => { for (const k of Object.keys(was)) { if (/^kt_(weights|prs)$/.test(k)) lsSet(k, Object.fromEntries(JSON.parse(was[k]))); else if (localStorage.getItem(k) !== was[k] && was[k] !== 'now') { localStorage.setItem(k, was[k]); delete _lsCache[k]; _logsVersion++; } } currentWeek = lsGet('kt_week'); render(); await __wait(); }, was);
        }
      }
    }, Object.assign({}, o, { shell: 'tabs66web' }));
  }, o);
}
const DELETE = async (x) => { openCalDay(x.day); await __wait(); const b = [...document.querySelectorAll('.kt-cd-btn.danger')].filter((e) => e.getAttribute('onclick').indexOf('(' + x.id + ')') > 0)[0]; b.click(); await __wait(); if (document.getElementById('calDayOverlay')) closeCalDay(); };
const MOVE = async (x) => { openCalDay(x.day); await __wait(); ({ run: moveRun, session: moveSession, sport: moveSport })[x.kind](x.id, x.to, x.day); await __wait(); closeCalDay(); };
serial('delete, move and the week do what the web does to the same log, say so, and Undo gives it back: a workout with the working weight it set, a run from Health with what Health recorded, an activity', async () => {
  const del = (x, words, keys) => ['delete ' + of(x), ['delete:' + of(x)], [DELETE, x], words, keys, true];
  const move = (x, to, words, keys) => ['move ' + of(x) + ' to ' + to, ['move:' + of(x), to], [MOVE, Object.assign({ to }, x)], words, keys, true];
  const week = (by, words, keys) => ['week by ' + by, ['week', String(9 + by)], [(d) => adjustWeek(d), by], words, keys, true];
  await besideWeb([
    del(ROW, 'Workout deleted', ['kt_sessions', 'kt_weights', 'kt_prs']), del(JOG, 'Run deleted', ['kt_runs']), del(GAME, 'Pickleball deleted', ['kt_sports']), del(HEALTH, 'Run deleted', ['kt_runs', 'kt_hk_gone']),
    move(ROW, '2026-12-08', 'Workout moved to December 8', ['kt_sessions', 'kt_weights']), move(ROW, '2026-12-17', 'Workout moved to December 17', ['kt_sessions']),
    move(HEALTH, '2026-11-02', 'Run moved to November 2', ['kt_runs']), move(GAME, '2025-12-31', 'Activity moved to December 31, 2025', ['kt_sports']),
    week(-1, 'Programme moved to week 8', ['kt_week', 'kt_streak_days']), week(3, 'Programme moved to week 12', ['kt_week', 'kt_streak_days', 'kt_final_since']),
  ]);
});

const FIELD = async (a) => { const e = document.querySelector('#screen input[aria-label*="' + a[0] + '"]'); if (!e) throw new Error('no field ' + a[0]); e.value = a[1]; e.dispatchEvent(new Event('change', { bubbles: true })); await __wait(); };
const SET = (a) => { ({ bench: setBenchGoal, squat: setSquatGoal, weight: setBWGoal, '5k': set5kGoal })[a[0]](a[0] === '5k' ? a[1] : wStore(a[1])); render(); };
serial('a goal typed is stored as the web stores it, in both units; an empty one takes it away; the backup and its Not now answer the reminder', async () => {
  const goal = (id, typed, web, keys) => ['goal.' + id + ' ' + J(typed), ['goal.' + id, typed], web, '', keys, false];
  await besideWeb([
    goal('bench', '230', [SET, ['bench', 230]], ['kt_bench_goal']), goal('squat', ' 315,5 ', [SET, ['squat', 315.5]], ['kt_squat_goal']), goal('squat', '320.', [SET, ['squat', 320]], ['kt_squat_goal']), goal('bench', '', [SET, ['bench', 0]], ['kt_bench_goal']),
    goal('5k', '24:30', [SET, ['5k', 1470]], ['kt_5k_goal']), goal('5k', '26', [SET, ['5k', 1560]], ['kt_5k_goal']), goal('5k', '1:02:03', [SET, ['5k', 3723]], ['kt_5k_goal']), goal('5k', '', [SET, ['5k', 0]], ['kt_5k_goal']),
    goal('weight', '172.4', [SET, ['weight', 172.4]], ['kt_bw_goal', 'kt_bw_goal_set']), goal('weight', '0', [SET, ['weight', 0]], ['kt_bw_goal', 'kt_bw_goal_set']),
    goal('pace', '5:05', [(v) => { setRunGoalTyped(v); render(); }, '5:05'], ['kt_run_goal']), goal('pace', '0:00', [(v) => { setRunGoalTyped(v); render(); }, ''], ['kt_run_goal']),
    ['Not now', ['backup.later'], [() => { document.querySelector('#kt-backup-strip button').click(); }], 'No reminder for 30 days.', ['kt_backup_snooze'], false],
  ]);
  await besideWeb([goal('bench', '102.5', [SET, ['bench', 102.5]], ['kt_bench_goal']), goal('weight', '80.3', [SET, ['weight', 80.3]], ['kt_bw_goal', 'kt_bw_goal_set']), goal('pace', '8:45', [(v) => { setRunGoalTyped(v); render(); }, '8:45'], ['kt_run_goal'])],
    { kt_unit_w: 'kg', kt_unit_d: 'mi' });
  await besideWeb([['a copy', ['backup'], [() => { exportData(); }], 'Saved to Files \u203a On My iPhone \u203a Fitness Programmer \u203a Supero', ['kt_last_export'], false]]);
});

serial('what is so already is answered ok and does nothing; what cannot be is refused, with words where the owner typed them, and the control goes back', async () => {
  await using('everyday', async (app, page) => {
    const say = (list) => page.evaluate(async (list) => { const out = []; for (const a of list) {
      const n = __fpShell.calls.length, was = JSON.stringify(__kept()), r = await FPScreens.call('progress.act', { id: a[0], value: a[1] }); await __wait(90);
      const c = __fpShell.calls.slice(n); out.push([a.join(' '), r.ok ? 'ok' : r.error, c.filter((x) => x[0] === 'toast').map((x) => x[1].text).join(), c.filter((x) => x[0] === 'model' && x[1].screen === 'progress').length, JSON.stringify(__kept()) === was]); } return out; }, list);
    await page.evaluate(async () => { switchTab('progress'); await __wait(); });
    const table = async (rows) => { const got = await say(rows.map((r) => r[0])); rows.forEach((r, i) => assert(J(got[i].slice(1)) === J([r[1], r[2] || '', r[1] === 'invalid' ? 1 : 0, true]), J(r) + ' not ' + J(got[i]))); };
    const M = 'move:' + of(JOG), AHEAD = 'Pick today or an earlier date', LOAD = 'A weight reads like 225 lb', TIME = 'A time reads like 25:00';
    await table([
      [['week', '9'], 'ok'], [['week', '009'], 'ok'], [[M, JOG.day], 'ok'], [['goal.bench', '225'], 'ok'], [['goal.bench', '225.0'], 'ok'], [['goal.5k', '25'], 'ok'], [['goal.squat', ''], 'ok'], [['goal.weight', '175'], 'ok'], [['goal.pace', '5:20'], 'ok'],
      [['week', '0'], 'stale'], [['week', '13'], 'stale'], [['week', 'next'], 'bad-args'], [['week'], 'bad-args'], [[M], 'bad-args'], [[M, 'soon'], 'bad-args'], [[M, '2026-02-30'], 'bad-args'], [['goal.bench'], 'bad-args'],
      [[M, '2026-12-19'], 'invalid', AHEAD], [['goal.bench', 'heavy'], 'invalid', LOAD], [['goal.weight', '-5'], 'invalid', LOAD], [['goal.squat', '123456'], 'invalid', LOAD], [['goal.5k', '25:75'], 'invalid', TIME], [['goal.5k', 'fast'], 'invalid', TIME],
      [['goal.pace', '5.3'], 'invalid', 'Pace reads like 5:30 (per km)'],
      [['move:run:' + JOG.id + ':2026-12-14', '2026-12-01'], 'stale'], [['delete:run:7:2026-12-15'], 'stale'], [['delete:song:7:2026-12-15'], 'stale'], [['delete:session:' + JOG.id + ':' + JOG.day], 'stale'], [['goal.row', '5'], 'stale'], [['nothing'], 'stale'],
    ]);
    // the reminder answered: neither of its two is there any more
    await page.evaluate(async () => { lsSet('kt_backup_snooze', Date.now()); render(); await __wait(); });
    await table([[['backup'], 'stale'], [['backup.later'], 'stale']]);
    const two = await page.evaluate(async (id) => { const a = FPScreens.call('progress.act', { id }), b = FPScreens.call('progress.act', { id }), r = [await a, await b].map((x) => x.ok ? 'ok' : x.error); await __wait(90); return [r, (await FPScreens.call('progress.act', { id })).error, getRuns().length]; }, 'delete:' + of(JOG));
    assert(J(two) === J([['ok', 'busy'], 'stale', 3]), 'pressed twice, done once: ' + J(two));
    // off its tab a typed goal still lands, nothing else does
    const away = await page.evaluate(async (id) => { switchTab('log'); await __wait(); const r = []; for (const a of [['goal.bench', '240'], ['week', '8'], [id]]) { const x = await FPScreens.call('progress.act', { id: a[0], value: a[1] }); r.push(x.ok ? 'ok' : x.error); } await __wait(90); return [r, getBenchGoal(), currentWeek]; }, 'delete:' + of(GAME));
    assert(J(away) === J([['ok', 'stale', 'stale'], 240, 9]), 'off its tab: ' + J(away));
  }, { init: LOG_INIT, seed: Object.assign({}, ACTS) });
  for (const name of ['no-programme', 'before-start']) await using(name, async (app, page) => {
    const r = await page.evaluate(async () => { switchTab('progress'); await __wait(); return (await FPScreens.call('progress.act', { id: 'week', value: '2' })).error; });
    assert(r === 'stale', name + ' has no week to move: ' + r);
  }, { init: LOG_INIT });
});

serial('an Undo leaves alone a working weight that something newer has set since: after a move, and after a delete', async () => {
  for (const act of ['move', 'delete']) await using('everyday', async (app, page) => {
    const r = await page.evaluate(async (a) => {
      const w = () => getWeights()['Barbell Row'], o = [w()]; switchTab('progress'); await __wait();
      await FPScreens.call('progress.act', a.act === 'move' ? { id: 'move:' + a.row, value: '2026-12-08' } : { id: 'delete:' + a.row }); await __wait(90); o.push(w()); const t = __fpShell.of('toast').pop().undo;
      executeCoachTool('log_session', { type: 'Pull', separate: true, exercises: [{ name: 'Barbell Row', sets: 1, reps: [6], weight: 180 }] }); render(); await __wait(); o.push(w());
      const u = await FPScreens.call('toast.undo', { id: t }); await __wait(90); return o.concat(w(), u.ok, getSessions().filter((s) => s.date === '2026-12-16').length);
    }, { act, row: of(ROW) });
    assert(J(r) === '[155,150,180,180,true,1]', act + ': ' + J(r));
  }, { init: LOG_INIT, seed: ACTS });
});

serial('after a move the screen is asked to show the log\'s new day; an Undo that comes after something else moved the same thing leaves it; a storage that is full changes nothing', async () => {
  await using('everyday', async (app, page) => {
    const r = await page.evaluate(async (a) => {
      const last = () => __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'progress').map((c) => JSON.parse(c[1].json)).pop(), act = async (id, value) => { const x = await FPScreens.call('progress.act', { id, value }); await __wait(90); return x.ok; };
      const undo = async () => { await FPScreens.call('toast.undo', { id: __fpShell.of('toast').pop().undo }); await __wait(90); }, o = {};
      switchTab('progress'); await __wait();
      await act('move:' + a.jog, '2026-12-10'); o.route = last().route; o.sel = calSelectedDate; const page = await FPScreens.call('progress.read', { what: 'page', key: 'day:2026-12-10' }); o.there = page.page.blocks.length; await undo(); o.after = last().route || null;
      await act('week', '8'); const t = __fpShell.of('toast').pop().undo; await act('week', '7'); o.old = (await FPScreens.call('toast.undo', { id: t })).error; adjustWeek(3); await undo(); o.week = [currentWeek, lsGet('kt_week')];
      const put = Storage.prototype.setItem; Storage.prototype.setItem = function (k, v) { if (/^kt_(runs|bench_goal|week)$/.test(k)) { const e = new Error('full'); e.name = 'QuotaExceededError'; throw e; } return put.call(this, k, v); };
      const was = JSON.stringify(__kept()), n = __fpShell.calls.length; o.full = [await act('delete:' + a.jog), await act('move:' + a.jog, '2026-12-09'), await act('goal.bench', '300'), await act('week', '4')];
      Storage.prototype.setItem = put; o.same = JSON.stringify(__kept()) === was && currentWeek === 10 && getRuns().length === 4; o.said = __fpShell.calls.slice(n).filter((c) => c[0] === 'toast').map((c) => c[1].text);
      return o;
    }, { jog: of(JOG) });
    assert(J(r.route) === '{"path":["day:2026-12-10"],"n":1}' && r.sel === null && r.there === 1 && r.after === null, 'the card follows: ' + J(r));
    assert(r.old === 'stale' && J(r.week) === '[10,10]', 'moved on since: ' + J(r));
    assert(J(r.full) === '[true,true,true,true]' && r.same && r.said.length === 4 && r.said.every((t) => /storage full/.test(t)), 'a full phone: ' + J(r));
  }, { init: LOG_INIT, seed: ACTS });
});

// Both Progress tabs beside each other: lib/progress-parity.js reads each figure from both and names what may differ.
serial('native Progress says what the web says, figure by figure, in every state, the demo log and forty weeks, in both units; what differs is on the list, and all of the list happens', async () => {
  const may = {}, n = {}, add = (to, from) => Object.keys(from).forEach((k) => { to[k] = (to[k] || 0) + from[k]; });
  const beside = async (what, page) => {
    for (const kg of [false, true]) {
      const r = await page.evaluate((a) => { if (a.kg) { setUnitW('kg'); setUnitD('mi'); } return (0, eval)('(' + a.fn + ')')(); }, { kg, fn: String(parity) });
      assert(!r.bad.length, what + (kg ? ' in kg' : '') + ': ' + r.bad.join('\n    ')); add(may, r.may); add(n, r.n);
    }
  };
  for (const name of Object.keys(STATES)) await using(name, async (app, page) => {
    await beside(name, page);
    if (name === 'year') { const still = await page.evaluate(() => _progressModel(1).blocks.filter((b) => b.id === 'strength')[0].rows.map((r) => r.sub).filter((s) => /^No new best/.test(s))); assert(still.length, 'the bench stands still in the forty weeks: ' + J(still)); }
  });
  const app = await boot({ native: true, shell: 'tabs66' });
  try { await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 }); await beside('the demo log', app.page); } finally { await app.close(); }
  assert(Object.keys(may).every((k) => may[k] > 0), 'on the list and never met: ' + J(may));
  assert(n.day > 1500 && n.sums > 40 && n.records > 40 && n.still > 20 && n.pace > 3, 'compared: ' + J(n));
});
