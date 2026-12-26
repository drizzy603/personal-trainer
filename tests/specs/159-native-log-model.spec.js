// fp-spec: self-shelled
// 159: native Log, what it says (build 67): the page's half of the screen, as 142 is for Progress.
// - _lgModel(rev) in the states of tests/lib/log-states.js: its places, the week's strip and every page with its blocks,
//   typed out here by hand from the plan and the logs of each state and never reckoned with the page's own helpers.
const { boot, assert, run } = require('../lib/harness');
const { states } = require('../lib/log-states');

let _chain = Promise.resolve();
const only = process.env.FP159_ONLY ? new RegExp(process.env.FP159_ONLY) : null;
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
    if (st.watch) await app.page.evaluate((w) => _onWatchLive(JSON.stringify(w)), st.watch);
    await fn(app, app.page);
    assert(!app.errors.length, name + ': no page error: ' + app.errors.join(' | '));
  } finally { await app.close(); }
}
const model = (page) => page.evaluate(() => JSON.parse(_nativeJSON(_lgModel(7))));

// ── A page in lines ── its head, then each block's id in brackets and a line for each thing in it, then its button. The
// parts of a thing stand apart by ' | ' ('-' for one that is not there, none at the end), where a tap goes after '>'.
const goes = (t) => (t ? ' > ' + Object.keys(t).map((k) => k + ':' + (typeof t[k] === 'object' ? Object.values(t[k]).join('/') : t[k])).join(' ') : '');
const parts = (a) => a.map((x) => (x === undefined || x === null || x === '' || x === false ? '-' : x)).join(' | ').replace(/( \| -)+$/, '');
const button = (b) => b.title + (b.note || '') + (b.quiet ? ' (quiet)' : '') + goes(b.tap);
const line = {
  exercises: (b) => [].concat(...b.rows.map((r) => [parts([r.title, r.tag, r.word || r.num + ' ' + r.unit, r.sets, (r.state ? r.state + ': ' : '') + (r.sub || ''), r.up && (r.gain ? '+' : '') + r.up, r.mark, r.joined && 'joined', r.note]) + goes(r.tap)]
    .concat(r.lines ? ['  ' + r.lines.join(' / ')] : [], r.more ? ['  ' + button(r.more)] : []))),
  rows: (b) => (b.head ? [b.head + (b.large ? ' (large)' : '')] : []).concat(b.rows.map((r) => parts([r.id, r.title, r.tag, r.value, r.sub, r.under, r.tick && 'tick']) + goes(r.tap) + (r.button ? ' [' + button(r.button) + ']' : '')), b.foot ? ['foot: ' + b.foot] : [], b.bare ? [] : ['a card']),
  big: (b) => [parts([b.num, b.unit, b.tick && 'tick'].concat(b.words || []))],
  facts: (b) => [b.facts.map((f) => f.join(' ')).join(' | ')],
  line: (b) => [(b.tick ? 'tick: ' : '') + b.text + (b.action ? ' [' + button(b.action) + ']' : '')],
  ask: (b) => [parts([b.text, b.note])].concat(b.quiet ? ['quiet: ' + button(b.quiet)] : [], b.first ? ['first: ' + button(b.first)] : []),
  note: (b) => [b.text],
  buttons: (b) => b.buttons.map(button),
};
const lines = (p) => [parts([p.title, p.line && p.line.text, p.line && p.line.short, p.line && p.line.more && p.line.more.text + goes(p.line.more.tap), p.back])]
  .concat(...p.blocks.map((b) => ['[' + b.id + ']'].concat(line[b.kind](b))), p.float ? ['float: ' + button(p.float)] : []);
const strip = (d) => parts([d.id, d.dow + ' ' + d.num, d.word, ['done', 'out', 'rest', 'today'].filter((k) => d[k]).join(' '), d.spoken]);
// the first line that differs
function differ(what, got, want) {
  for (let i = 0; i < Math.max(got.length, want.length); i++) if (got[i] !== want[i]) return [what + ' ' + i + ':\n      ' + got[i] + '\n  not ' + want[i]];
  return [];
}

// ── Workout, state by state ── strip: the seven days; then a page by its day.
const head = (title, text, back, more) => title + ' | ' + text + ' | ' + text.replace(/^(\w{3})\w*, (\w{3})\w*/, '$1, $2') + ' | ' + (more || 'Week 9 of 12') + ' > page:thisweek' + (back ? ' | Back to today' : '');
const lift = (n) => ' > page:lift:' + n;
const PUSH = ['[list]', 'Bench Press | Main lift | 195 lb | 4 sets of 4 | 185 lb \u00d7 5 last time | +up 10 lb' + lift('Bench Press'), 'Overhead Press | - | 115 lb | 3 sets of 6 | 115 lb \u00d7 5 last time | +one more rep' + lift('Overhead Press'),
  'Incline Dumbbell Press | - | 60 lb | 3 sets of 10 | 55 lb \u00d7 10 last time | +up 5 lb' + lift('Incline Dumbbell Press'), 'Cable Fly | - | 35 lb | 3 sets of 12 | 35 lb \u00d7 12 last time | same again' + lift('Cable Fly'), 'Triceps Pushdown | - | 55 lb | 3 sets of 12 | First time'];
const PULL = ['[list]', 'Barbell Row | Main lift | 165 lb | 4 sets of 8 to 10 | 160 lb \u00d7 8 last time | +up 5 lb' + lift('Barbell Row'), 'Pull Up | - | Body weight | 3 sets of 8 | 7 reps last time | +one more rep' + lift('Pull Up'),
  'Plank | - | Body weight | 2 sets of 45 s | 40 s last time | +5 s longer | - | joined', 'Face Pull | - | Your load | 2 sets of 15 | First time', '[sets]', '11 sets, about 35 minutes'];
const LEGS = ['[list]', 'Back Squat | Main lift | 265 lb | 3 sets: 8, 6, 4 at 225 to 265 lb | 270 lb \u00d7 4 last time | 5 lb lighter' + lift('Back Squat'), 'Romanian Deadlift | - | 205 lb | 3 sets of 5 at 205 to 185 lb | 205 lb \u00d7 5 last time | same again' + lift('Romanian Deadlift'),
  'Calf Raise | - | 135 lb | 3 sets to the limit | First time', '[sets]', '9 sets, about 25 minutes'];
const more = (name, iso, ...rest) => ['[more]', 'Move ' + (name === 'Run' ? 'the run' : name) + ' to another day > page:move:' + iso].concat(rest);
const CHANGE = 'Change the week > open:schedule';
const ELSE = ['[else]', 'else | Another workout > page:else'];
const RUN = ['[run]', '5 | km easy run | - | Goal pace 5:30 per km | Heart rate under 150', '[plan]', 'Easy enough to talk.'];
const RIDE = ['[sport]', 'Cycling, as you like it.', '[plan]', 'Zone 2, flat.'];
const here = (iso, list) => ['[movehere]', 'Move something here'].concat(list.map((x) => 'move:' + x[0] + ' | ' + x[1] + ' | - | - | From ' + x[2] + ' > act:move:' + x[0] + ' value:' + iso));
const anyRow = (slot, sub, tick) => 'any:' + slot + ' | ' + slot + ' | - | - | ' + sub + (tick ? ' | - | tick' : '') + ' > page:workout:' + slot;
const ANY = { Push: 'Bench Press 195 lb and 4 more', Pull: 'Barbell Row 165 lb and 3 more', Legs: 'Back Squat 265 lb and 2 more' };
const OPEN = [['2026-12-14', 'Push', 'Monday'], ['2026-12-15', 'Run', 'Tuesday'], ['2026-12-16', 'Pull', 'Wednesday'], ['2026-12-18', 'Legs', 'Friday'], ['2026-12-19', 'Cycling', 'Saturday']];
const strips = (days) => days.map((d, i) => parts(['2026-12-' + (14 + i), 'Mon Tue Wed Thu Fri Sat Sun'.split(' ')[i] + ' ' + (14 + i), d[0], d[1], 'Monday Tuesday Wednesday Thursday Friday Saturday Sunday'.split(' ')[i] + ', December ' + (14 + i) + ', ' + d[2]]));
const QUIET = 'float: Log an activity (quiet) > form:activity';
const FIRST = 'After your first workout this page shows what you did.';
const PAGES = {
  monday: {
    strip: strips([['Push', 'today', 'Push, today'], ['Run', '', 'Run'], ['Pull', '', 'Pull'], ['Rest', 'rest', 'rest day'], ['Legs', '', 'Legs'], ['Bike', '', 'Cycling'], ['Rest', 'rest', 'rest day']]),
    '2026-12-14': [head('Push day', 'Monday, December 14')].concat(PUSH, '[sets]', '16 sets, about 45 minutes', ELSE, more('Push', '2026-12-14', CHANGE), 'float: Start Push > act:start value:Push'),
    '2026-12-15': [head('Run day', 'Tuesday, December 15', true)].concat(RUN, more('Run', '2026-12-15'), 'float: Log this run today > form:run'),
    '2026-12-16': [head('Pull day', 'Wednesday, December 16', true)].concat(PULL, more('Pull', '2026-12-16'), 'float: Start Pull today > act:start value:Pull'),
    '2026-12-17': [head('Rest day', 'Thursday, December 17', true), '[open]', 'Nothing planned.'].concat(here('2026-12-17', OPEN)),
    '2026-12-18': [head('Legs day', 'Friday, December 18', true)].concat(LEGS, more('Legs', '2026-12-18'), 'float: Start Legs today > act:start value:Legs'),
    '2026-12-19': [head('Cycling', 'Saturday, December 19', true)].concat(RIDE, more('Cycling', '2026-12-19'), 'float: Log Cycling today > form:activity:Cycling'),
    '2026-12-20': [head('Rest day', 'Sunday, December 20', true), '[open]', 'Nothing planned.'].concat(here('2026-12-20', OPEN)),
  },
  friday: {
    strip: strips([['Push', 'done', 'Push, done'], ['Run', 'done', 'Run, done'], ['Pull', '', 'Pull'], ['PB', 'done', 'Pickleball, done'], ['Legs', 'done today', 'Legs, done, today'], ['Bike', '', 'Cycling'], ['Rest', 'rest', 'rest day']]),
    // 195 x 16, 115 x 18, 60 x 29, 35 x 36 and 55 x 12; two lifts heavier than ever
    '2026-12-14': [head('Push day', 'Monday, December 14', true), '[facts]', '14 sets | 8,850 lb lifted | 48 minutes | 2 records', '[list]',
      'Bench Press | Main lift | 195 lb | 4 sets of 4 | done: Up 10 lb on last time | - | Record', '  195 lb \u00d7 4, effort 8 / 195 lb \u00d7 4, effort 8 / 195 lb \u00d7 4, effort 9 / 195 lb \u00d7 4, effort 9', '  All of Bench Press' + lift('Bench Press'),
      'Overhead Press | - | 115 lb | 3 sets of 6 | done: 1 more rep than last time', '  115 lb \u00d7 6 / 115 lb \u00d7 6 / 115 lb \u00d7 6', '  All of Overhead Press' + lift('Overhead Press'),
      'Incline Dumbbell Press | - | 60 lb | 3 sets: 10, 10, 9 | done: Up 5 lb on last time | - | Record', '  60 lb \u00d7 10 / 60 lb \u00d7 10 / 60 lb \u00d7 9', '  All of Incline Dumbbell Press' + lift('Incline Dumbbell Press'),
      'Cable Fly | - | 35 lb | 3 sets of 12 | done: Same as last time | - | - | - | Left shoulder clicks.', '  35 lb \u00d7 12 / 35 lb \u00d7 12 / 35 lb \u00d7 12', '  All of Cable Fly' + lift('Cable Fly'),
      'Triceps Pushdown | - | 55 lb | 1 set of 12 | done: First time', '  55 lb \u00d7 12', '  All of Triceps Pushdown' + lift('Triceps Pushdown'),
      '[log]', 'log | Share or edit > page:day:2026-12-14', '[more]', 'Do it again today > act:start value:Push'],
    '2026-12-15': [head('Run day', 'Tuesday, December 15', true), '[run]', '5 | km easy run | tick', '[facts]', '27:20 time | 5:28 per km | Okay how it felt | 148 heart rate',
      '[log]', 'like | Against runs like it > page:run:1797318000000:2026-12-15', 'log | Share or edit > page:day:2026-12-15', '[more]', 'Log another run > form:run'],
    '2026-12-16': [head('Pull day', 'Wednesday, December 16', true)].concat(PULL, more('Pull', '2026-12-16'), 'float: Start Pull today > act:start value:Pull'),
    '2026-12-17': [head('Pickleball', 'Thursday, December 17', true), '[sport]', '60 | minutes | tick | Won 3 sets to 1', '[log]', 'log | Share or edit > page:day:2026-12-17', '[more]', 'Log Pickleball again > form:activity:Pickleball'],
    '2026-12-18': [head('Legs day', 'Friday, December 18'), '[done]', 'tick: Nothing left to do today.', '[facts]', '3 sets | 5,500 lb lifted', '[list]',
      'Back Squat | - | 250 lb | 3 sets: 8, 8, 6 | done: Down 20 lb on last time', '  250 lb \u00d7 8 / 250 lb \u00d7 8 / 250 lb \u00d7 6', '  All of Back Squat' + lift('Back Squat'),
      '[also]', 'Also today: 3 km run [See it > page:day:2026-12-18]', '[log]', 'log | Share or edit > page:day:2026-12-18', 'else | Another workout > page:else', '[more]', CHANGE],
    '2026-12-20': [head('Rest day', 'Sunday, December 20', true), '[open]', 'Nothing planned.'].concat(here('2026-12-20', [OPEN[2], OPEN[4]])),
  },
  rest: {
    strip: strips([['Push', 'done', 'Push, done'], ['Run', 'done', 'Run, done'], ['Pull', '', 'Pull'], ['Run', 'done today', 'Run, done, today'], ['Legs', '', 'Legs'], ['Bike', '', 'Cycling'], ['Rest', 'rest', 'rest day']]),
    '2026-12-17': [head('Rest day', 'Thursday, December 17'), '[open]', 'Pull from Wednesday is still open.', 'quiet: Leave it out > act:skip:2026-12-16:Pull', 'first: Do it today > act:start value:Pull', '[also]', 'Also today: 3 km run [See it > page:day:2026-12-17]',
      '[next]', 'Tomorrow (large)', 'tomorrow | Legs day | - | - | Friday > day:2026-12-18', '[any]', 'Any other workout (large)', anyRow('Push', ANY.Push, true), anyRow('Legs', ANY.Legs), '[more]', CHANGE, QUIET],
  },
  'rest-clear': {
    strip: strips([['Push', 'done', 'Push, done'], ['Run', 'done', 'Run, done'], ['Pull', 'out', 'Pull, left out'], ['Rest', 'rest today', 'rest day, today'], ['Legs', '', 'Legs'], ['Bike', '', 'Cycling'], ['Rest', 'rest', 'rest day']]),
    '2026-12-16': [head('Pull day', 'Wednesday, December 16', true), '[out]', 'Left out this week.'].concat(PULL, 'float: Start Pull today > act:start value:Pull'),
    '2026-12-17': [head('Rest day', 'Thursday, December 17'), '[open]', 'Nothing planned.', '[next]', 'Tomorrow (large)', 'tomorrow | Legs day | - | - | Friday > day:2026-12-18',
      '[any]', 'Any other workout (large)', anyRow('Push', ANY.Push, true), anyRow('Pull', ANY.Pull), anyRow('Legs', ANY.Legs), '[more]', CHANGE, QUIET],
  },
  'under-way': {
    '2026-12-14': [head('Push day', 'Monday, December 14'), '[since]', 'Started 18 minutes ago [Discard > act:discard]', '[list]', 'Bench Press | Main lift | 195 lb | 4 sets of 4 | done: All 4 sets done' + lift('Bench Press'),
      'Overhead Press | - | 115 lb | 3 sets of 6 | next: 2 of 3 sets done' + lift('Overhead Press')].concat(PUSH.slice(3), 'float: Resume, 6 of 16 sets > act:resume'),
    '2026-12-15': [head('Run day', 'Tuesday, December 15', true)].concat(RUN, more('Run', '2026-12-15'), 'float: Log this run today > form:run'),
    '2026-12-16': [head('Pull day', 'Wednesday, December 16', true)].concat(PULL, ['[more]', 'Start Pull instead > act:start value:Pull', 'Move Pull to another day > page:move:2026-12-16'], 'float: Resume Push, 6 of 16 sets > act:resume'),
    '2026-12-17': [head('Rest day', 'Thursday, December 17', true), '[open]', 'Nothing planned.'].concat(here('2026-12-17', OPEN.slice(1))),
  },
  'under-way-rest': {
    '2026-12-16': [head('Pull day', 'Wednesday, December 16', true)].concat(PULL, more('Pull', '2026-12-16'), 'float: Resume Pull, 4 of 11 sets > act:resume'),
    '2026-12-17': [head('Pull day', 'Thursday, December 17'), '[since]', 'Started 1 hour and 5 minutes ago [Discard > act:discard]', '[list]', 'Barbell Row | Main lift | 165 lb | 4 sets of 8 to 10 | done: All 4 sets done' + lift('Barbell Row'),
      'Pull Up | - | Body weight | 3 sets of 8 | next: 7 reps last time | +one more rep' + lift('Pull Up')].concat(PULL.slice(3, 5), 'float: Resume, 4 of 11 sets > act:resume'),
  },
  watch: {
    '2026-12-14': [head('Push day', 'Monday, December 14'), '[since]', 'On your watch: 6 sets so far', '[list]', 'Bench Press | Main lift | 195 lb | 4 sets of 4 | done: All 4 sets done' + lift('Bench Press'),
      'Overhead Press | - | 115 lb | 3 sets of 6 | next: 2 of 3 sets done' + lift('Overhead Press')].concat(PUSH.slice(3), 'float: Open it here > act:start value:Push'),
  },
  none: {
    strip: null,
    '2026-12-14': ['Let\u2019s build your programme | Monday, December 14 | Mon, Dec 14', '[say]', 'Your workouts, week by week, from your days and your equipment. Five questions, no account.',
      '[ways]', 'key | Build it with the Coach | - | - | With your own API key > tab:coach', 'how | How the app works > open:how', 'restore | Restore a backup > open:backup', 'float: Build my starter plan > open:starter'],
  },
  'none-key': {
    strip: null,
    '2026-12-14': ['Let\u2019s build your programme | Monday, December 14 | Mon, Dec 14', '[say]', 'Your Coach writes a 12-week plan around your equipment, your week and your sports. Ten questions, two minutes.',
      '[ways]', 'starter | Build a starter plan | - | - | Five questions, made on this iPhone > open:starter', 'how | How the app works > open:how', 'restore | Restore a backup > open:backup', 'float: Meet your Coach > act:intake'],
  },
  before: {
    strip: strips([['Push', '', 'Push'], ['Run', '', 'Run'], ['Pull', '', 'Pull'], ['Rest', 'rest', 'rest day'], ['Legs', '', 'Legs'], ['Bike', '', 'Cycling'], ['Rest', 'rest', 'rest day']]),
    '2026-12-12': ['Week 1 starts Monday | Saturday, December 12 | Sat, Dec 12', '[start]', 'Your 12-week plan is saved, 3 lift days a week. | Nothing is due before Monday.', 'first: Start week 1 today > act:startnow',
      '[plan]', 'programme | The whole programme > open:programme', '[any]', 'Train today anyway (large)', anyRow('Push', ANY.Push), anyRow('Pull', ANY.Pull), anyRow('Legs', ANY.Legs), QUIET],
    '2026-12-15': [head('Run day', 'Tuesday, December 15', true, 'Week 1 starts Monday')].concat(RUN, more('Run', '2026-12-15'), 'float: Log this run today > form:run'),
    '2026-12-20': [head('Rest day', 'Sunday, December 20', true, 'Week 1 starts Monday'), '[open]', 'Nothing planned.'].concat(here('2026-12-20', OPEN)),
  },
  'before-sunday': {
    '2026-12-13': ['Week 1 starts tomorrow | Sunday, December 13 | Sun, Dec 13', '[start]', 'Your 12-week plan is saved, 3 lift days a week. | Nothing is due before tomorrow.',
      '[plan]', 'programme | The whole programme > open:programme', '[any]', 'Train today anyway (large)', anyRow('Push', ANY.Push), anyRow('Pull', ANY.Pull), anyRow('Legs', ANY.Legs), QUIET],
  },
  odd: {
    strip: strips([['C+B', 'today', 'Chest + Back, today'], ['Run', '', 'Run'], ['Arms', '', 'Arms'], ['zerche', '', 'zercher yoga'], ['Legs B', '', 'Legs B'], ['Heavy', '', 'Heavy <Singles>'], ['Run', '', 'Run']]),
    // 220.5, 187.4, 25, 60 and 70 lb
    '2026-12-14': [head('Chest + Back', 'Monday, December 14'), '[list]', 'Bench Press | - | 100 kg | 3 sets: 1, 5, 5 at 100 to 85 kg | First time', 'Pull Up | - | +11.5 kg | 3 sets to the limit | First time', '[sets]', '6 sets, about 15 minutes', '[first]', FIRST]
      .concat(ELSE, more('Chest + Back', '2026-12-14', CHANGE), 'float: Start Chest + Back > act:start value:Push'),
    '2026-12-15': [head('Run day', 'Tuesday, December 15', true), '[run]', 'Tempo run, as far as you like.'].concat(more('Run', '2026-12-15'), 'float: Log this run today > form:run'),
    '2026-12-16': [head('Arms day', 'Wednesday, December 16', true), '[empty]', 'No exercises in Arms yet. | Build it from the library, at loads you have used.', 'float: Build Arms day > open:build:Arms'],
    '2026-12-17': [head('\u201czercher yoga\u201d', 'Thursday, December 17', true), '[unread]', 'This version cannot read what this day is set to. | It is kept exactly as it is written.', 'first: Choose the day > open:schedule:thu'],
    '2026-12-18': [head('Legs B day', 'Friday, December 18', true), '[list]', 'Leg Curl | - | 27 kg | 3 sets of 12 each | First time', '[sets]', '3 sets, about 10 minutes'].concat(more('Legs B', '2026-12-18'), 'float: Start Legs B today > act:start value:Legs2'),
    '2026-12-19': [head('Heavy <Singles>', 'Saturday, December 19', true), '[list]', 'Farmer Carry | - | 32 kg | 4 sets of 40 m | First time', '[sets]', '4 sets, about 10 minutes'].concat(more('Heavy <Singles>', '2026-12-19'), 'float: Start Heavy <Singles> today > act:start value:Day6'),
    '2026-12-20': [head('Run day', 'Sunday, December 20', true), '[run]', '4.97 | mi run | - | 4 x 800 m | Heart rate 140 to 150'].concat(more('Run', '2026-12-20'), 'float: Log this run today > form:run'),
  },
  'round-held': { strip: strips([['Push', 'today', 'Push, today'], ['Rest', 'rest', 'rest day'], ['Push', '', 'Push'], ['Rest', 'rest', 'rest day'], ['Pull', '', 'Pull'], ['Rest', 'rest', 'rest day'], ['Rest', 'rest', 'rest day']]),
    '2026-12-15': [head('Rest day', 'Tuesday, December 15', true, 'Programme done'), '[open]', 'Nothing planned.'] },
};
Object.keys(PAGES).forEach((name) => {
  serial('Workout, ' + name + ': the strip and every page as typed', async () => {
    await using(name, async (app, page) => {
      const m = await model(page), w = m.places[0], today = STATES[name].now.slice(0, 10), bad = [], { strip: days, ...pages } = PAGES[name];
      if (days === null && w.strip) bad.push('a strip with no programme');
      if (days) bad.push(...differ('strip', (w.strip || []).map(strip), days));
      Object.keys(pages).forEach((id) => { const p = w.pages.filter((x) => x.id === id)[0]; bad.push(...(p ? differ(id, lines(p), pages[id]) : [id + ' is not there'])); });
      assert(!bad.length, bad.join('\n    '));
      const ids = w.strip ? w.strip.map((d) => d.id) : [today]; if (ids.indexOf(today) < 0) ids.unshift(today);
      assert(w.id === 'workout' && w.name === 'Workout' && w.first === today && J(w.pages.map((p) => p.id)) === J(ids), 'the place and its pages: ' + J([w.id, w.name, w.first, w.pages.map((p) => p.id)]));
      assert(m.v === 1 && m.rev === 7 && m.today === today && m.room === 'heavyweight' && m.paper === true && m.dynTypeOn === true && m.logs >= 0 && m.tokens.color.card, 'the head: ' + J([m.v, m.rev, m.today, m.room, m.logs]));
    });
  });
});
const pageOf = (m, id) => { const p = m.places[0].pages.filter((x) => x.id === id)[0], out = {}; p.blocks.forEach((b) => { out[b.id] = line[b.kind](b); }); return out; };
serial('a lighter week names a share only where every lift is lightened by it', async () => {
  await using('light', async (app, page) => {
    const p = pageOf(await model(page), '2026-12-14');
    assert(p.light && p.light[0] === 'A lighter week: about 60 % of your loads.' && p.list[0].startsWith('Bench Press | Main lift | 117.5 lb | 4 sets of 4 | 185 lb \u00d7 5 last time | 67.5 lb lighter'), J([p.light, p.list[0]]));
  });
  await using('light-uneven', async (app, page) => { const p = pageOf(await model(page), '2026-12-14'); assert(p.light && p.light[0] === 'A lighter week, on purpose.', J(p.light)); });
});
