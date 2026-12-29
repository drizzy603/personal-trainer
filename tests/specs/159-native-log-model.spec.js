// fp-spec: self-shelled
// 159: native Log, what it says (build 67): the page's half of the screen, as 142 is for Progress.
// - _lgModel(rev) in the states of tests/lib/log-states.js: its places, the week's strip and every page with its blocks,
//   typed out here by hand from the plan and the logs of each state and never reckoned with the page's own helpers.
// - What its taps do, beside the web's own way: each form saved, each act, each screen opened, each picture, with what is
//   refused, their Undos, a finger that taps twice, and a hundred random runs of them.
const { boot, assert, run } = require('../lib/harness');
const { states, plan, BEFORE } = require('../lib/log-states');
const PS = require('../lib/progress-states'), { at, play } = PS;
const { parity } = require('../lib/log-parity');

let _chain = Promise.resolve();
const only = process.env.FP159_ONLY ? new RegExp(process.env.FP159_ONLY) : null;
// FP159_PAGE=<file>: the cases on another page text, to see one fail on the code before its repair (then always exit 1).
const PAGE = process.env.FP159_PAGE ? require('fs').readFileSync(process.env.FP159_PAGE, 'utf8') : null;
if (PAGE) process.exitCode = 1;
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
  const st = STATES[name.split(' ')[0]];
  const app = await boot(Object.assign({ native: true, shell: 'tabs66', clock: { time: new Date(st.now) } }, PAGE ? { html: PAGE } : {}, o || {}, { seed: Object.assign({}, st.seed, (o || {}).seed) }));
  try {
    await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 });
    if (st.watch) await app.page.evaluate((w) => _onWatchLive(JSON.stringify(w)), st.watch);
    await app.page.evaluate((s) => { if (s.away) lapsePending = s.away; if (s.health) _hkPendingRun = s.health; }, st);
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
  exercises: (b) => [].concat(...b.rows.map((r) => [parts([r.title, r.tag, r.word || r.num + ' ' + r.unit, r.sets, [r.state, r.sub].filter(Boolean).join(': '), r.up && (r.gain ? '+' : '') + r.up, r.mark, r.joined && 'joined', r.note]) + goes(r.tap)]
    .concat(r.lines ? ['  ' + r.lines.join(' / ')] : [], r.more ? ['  ' + button(r.more)] : []))),
  rows: (b) => (b.head ? [b.head + (b.large ? ' (large)' : '')] : []).concat(b.rows.map((r) => parts([r.id, r.title, r.tag, r.value, r.sub, r.under, r.tick && 'tick']) + goes(r.tap) + (r.button ? ' [' + button(r.button) + ']' : '') + (r.remove ? ' remove' + goes(r.remove) : '') + (r.icon ? ' ' + r.icon : '')), b.foot ? ['foot: ' + b.foot] : [], b.bare ? [] : ['a card']),
  big: (b) => [parts([b.num, b.unit, b.tick && 'tick'].concat(b.words || []))],
  facts: (b) => [b.facts.map((f) => f.join(' ')).join(' | ')],
  line: (b) => [(b.tick ? 'tick: ' : '') + b.text + (b.action ? ' [' + button(b.action) + ']' : '')],
  ask: (b) => [parts([b.text, b.note])].concat(b.quiet ? ['quiet: ' + button(b.quiet)] : [], b.first ? ['first: ' + button(b.first)] : []),
  note: (b) => [b.text],
  buttons: (b) => b.buttons.map(button),
  coach: (b) => [parts([b.text, b.busy && 'busy'])].concat(b.hide ? ['hide' + goes(b.hide)] : [], button(b.ask)),
  notice: (b) => [].concat(...b.notices.map((n) => [parts([n.id, n.title, n.text]), n.facts && '  ' + n.facts.map((f) => f.join(' ')).join(' | '), '  ' + ['first', 'quiet'].filter((k) => n[k]).map((k) => { assert(k === 'first' && /^(weekwrap|month)$/.test(n.id) ? /^ > share:(week\/2026-1[12]-\d\d|month\/2026-11)$/.test(goes(n[k].tap)) : goes(n[k].tap) === ' > act:notice:' + n.id + '.' + k, J(n)); return n[k].title; }).join(' / ')].filter(Boolean)), b.more ? [button(b.more)] : []),
  curve: (b) => [parts([b.num, b.unit, b.words, b.goal && b.goal.text, b.least])].concat(b.pts.map((p) => parts([p[0], p[2], p[3]])), b.ranges.map((r) => parts([r.title, r.words])), ['shows ' + b.range]),
  tiles: (b) => [b.tiles.map((t) => t.big + ' ' + t.words + (t.note ? ' (' + t.note + ')' : '') + goes(t.tap)).join(' | ') + (b.bare ? '' : ' a card')],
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
const coach = (text) => ['[coach]', text, 'hide > act:coach.hide', 'Ask the Coach > tab:coach chat:true'];
const notice = (n, more, ...rest) => ['[notice]', n].concat(rest, more ? [more + ' more for you > page:notices'] : []);
const figures = (days, ...rest) => ['[figures]', [days + ' this week > tab:progress'].concat(rest).join(' | ')];
const REST = 'Eat well and get some sleep.';
const WRAP = notice('weekwrap | Week 8 in numbers', 2, '  3 of 3 workouts | 22,625 lb lifted', '  Share / Done');   // 7,410, 5,120, 3,780 and 6,315
const REVIEW = notice('review | Look back at week 8 | What you did, what you earned, what stands still.', 0, '  See it / Not now');
const PAGES = {
  monday: {
    strip: strips([['Push', 'today', 'Push, today'], ['Run', '', 'Run'], ['Pull', '', 'Pull'], ['Rest', 'rest', 'rest day'], ['Legs', '', 'Legs'], ['Bike', '', 'Cycling'], ['Rest', 'rest', 'rest day']]),
    '2026-12-14': [head('Push day', 'Monday, December 14')].concat(PUSH, '[sets]', '16 sets, about 45 minutes', ELSE, coach('Bench Press is up to 195 lb today. If the warm-up feels heavy, go back to 185 lb \u00d7 5.'), WRAP, figures('0 of 5 days'), more('Push', '2026-12-14', CHANGE), 'float: Start Push > act:start value:Push'),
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
      'Bench Press | Main lift | 195 lb | 4 sets of 4 | done | +Up 10 lb on last time | Record', '  195 lb \u00d7 4, effort 8 / 195 lb \u00d7 4, effort 8 / 195 lb \u00d7 4, effort 9 / 195 lb \u00d7 4, effort 9', '  All of Bench Press' + lift('Bench Press'),
      'Overhead Press | - | 115 lb | 3 sets of 6 | done | +1 more rep than last time', '  115 lb \u00d7 6 / 115 lb \u00d7 6 / 115 lb \u00d7 6', '  All of Overhead Press' + lift('Overhead Press'),
      'Incline Dumbbell Press | - | 60 lb | 3 sets: 10, 10, 9 | done | +Up 5 lb on last time | Record', '  60 lb \u00d7 10 / 60 lb \u00d7 10 / 60 lb \u00d7 9', '  All of Incline Dumbbell Press' + lift('Incline Dumbbell Press'),
      'Cable Fly | - | 35 lb | 3 sets of 12 | done: Same as last time | - | - | - | Left shoulder clicks.', '  35 lb \u00d7 12 / 35 lb \u00d7 12 / 35 lb \u00d7 12', '  All of Cable Fly' + lift('Cable Fly'),
      'Triceps Pushdown | - | 55 lb | 1 set of 12 | done: First time', '  55 lb \u00d7 12', '  All of Triceps Pushdown' + lift('Triceps Pushdown'),
      '[log]', 'log | Share or edit > page:day:2026-12-14', '[more]', 'Do it again today > act:start value:Push'],
    '2026-12-15': [head('Run day', 'Tuesday, December 15', true), '[run]', '5 | km easy run | tick', '[facts]', '27:20 time | 5:28 per km | Okay how it felt | 148 heart rate',
      '[log]', 'log | Share or edit > page:day:2026-12-15', '[more]', 'Log another run > form:run'],
    '2026-12-16': [head('Pull day', 'Wednesday, December 16', true)].concat(PULL, more('Pull', '2026-12-16'), 'float: Start Pull today > act:start value:Pull'),
    '2026-12-17': [head('Pickleball', 'Thursday, December 17', true), '[sport]', '60 | minutes | tick | Won 3 sets to 1', '[log]', 'log | Share or edit > page:day:2026-12-17', '[more]', 'Log Pickleball again > form:activity:Pickleball'],
    '2026-12-18': [head('Legs day', 'Friday, December 18'), '[done]', 'tick: Nothing left to do today.', '[facts]', '3 sets | 5,500 lb lifted', '[list]',
      'Back Squat | - | 250 lb | 3 sets: 8, 8, 6 | done: Down 20 lb on last time', '  250 lb \u00d7 8 / 250 lb \u00d7 8 / 250 lb \u00d7 6', '  All of Back Squat' + lift('Back Squat'),
      '[also]', 'Also today: 3 km run [See it > page:day:2026-12-18]', '[log]', 'log | Share or edit > page:day:2026-12-18', 'else | Another workout > page:else'].concat(coach('Legs is done for today. ' + REST), notice('missed | Pull from Wednesday is still open', 1, '  Do it today / Leave it out'),
      figures('4 of 5 days', '1 training day without a miss'), '[more]', CHANGE),
    '2026-12-20': [head('Rest day', 'Sunday, December 20', true), '[open]', 'Nothing planned.'].concat(here('2026-12-20', [OPEN[2], OPEN[4]])),
  },
  rest: {
    strip: strips([['Push', 'done', 'Push, done'], ['Run', 'done', 'Run, done'], ['Pull', '', 'Pull'], ['Run', 'done today', 'Run, done, today'], ['Legs', '', 'Legs'], ['Bike', '', 'Cycling'], ['Rest', 'rest', 'rest day']]),
    '2026-12-17': [head('Rest day', 'Thursday, December 17'), '[open]', 'Pull from Wednesday is still open.', 'quiet: Leave it out > act:skip:2026-12-16:Pull', 'first: Do it today > act:start value:Pull', '[also]', 'Also today: 3 km run [See it > page:day:2026-12-17]',
      '[next]', 'Tomorrow (large)', 'tomorrow | Legs day | - | - | Friday > day:2026-12-18', '[any]', 'Any other workout (large)', anyRow('Push', ANY.Push, true), anyRow('Legs', ANY.Legs)].concat(
      coach('Your run is done for today. ' + REST), REVIEW, figures('3 of 5 days'), '[more]', CHANGE, QUIET),
  },
  'rest-clear': {
    strip: strips([['Push', 'done', 'Push, done'], ['Run', 'done', 'Run, done'], ['Pull', 'out', 'Pull, left out'], ['Rest', 'rest today', 'rest day, today'], ['Legs', '', 'Legs'], ['Bike', '', 'Cycling'], ['Rest', 'rest', 'rest day']]),
    '2026-12-16': [head('Pull day', 'Wednesday, December 16', true), '[out]', 'Left out this week.'].concat(PULL, 'float: Start Pull today > act:start value:Pull'),
    '2026-12-17': [head('Rest day', 'Thursday, December 17'), '[open]', 'Nothing planned.', '[next]', 'Tomorrow (large)', 'tomorrow | Legs day | - | - | Friday > day:2026-12-18',
      '[any]', 'Any other workout (large)', anyRow('Push', ANY.Push, true), anyRow('Pull', ANY.Pull), anyRow('Legs', ANY.Legs)].concat(
      coach('No lifts and no runs today. Walk, stretch and eat well.'), REVIEW, figures('2 of 5 days'), '[more]', CHANGE, QUIET),
  },
  'under-way': {
    '2026-12-14': [head('Push day', 'Monday, December 14'), '[since]', 'Started 18 minutes ago [Discard > act:discard]', '[list]', 'Bench Press | Main lift | 195 lb | 4 sets of 4 | done: All 4 sets done' + lift('Bench Press'),
      'Overhead Press | - | 115 lb | 3 sets of 6 | next: 2 of 3 sets done' + lift('Overhead Press')].concat(PUSH.slice(3), figures('0 of 5 days'), 'float: Resume, 6 of 16 sets > act:resume'),
    '2026-12-15': [head('Run day', 'Tuesday, December 15', true)].concat(RUN, more('Run', '2026-12-15'), 'float: Log this run today > form:run'),
    '2026-12-16': [head('Pull day', 'Wednesday, December 16', true)].concat(PULL, ['[more]', 'Start Pull instead > act:start value:Pull', 'Move Pull to another day > page:move:2026-12-16'], 'float: Resume Push, 6 of 16 sets > act:resume'),
    '2026-12-17': [head('Rest day', 'Thursday, December 17', true), '[open]', 'Nothing planned.'].concat(here('2026-12-17', OPEN.slice(1))),
  },
  'under-way-rest': {
    '2026-12-16': [head('Pull day', 'Wednesday, December 16', true)].concat(PULL, more('Pull', '2026-12-16'), 'float: Resume Pull, 4 of 11 sets > act:resume'),
    '2026-12-17': [head('Pull day', 'Thursday, December 17'), '[since]', 'Started 1 hour and 5 minutes ago [Discard > act:discard]', '[list]', 'Barbell Row | Main lift | 165 lb | 4 sets of 8 to 10 | done: All 4 sets done' + lift('Barbell Row'),
      'Pull Up | - | Body weight | 3 sets of 8 | next: 7 reps last time | +one more rep' + lift('Pull Up')].concat(PULL.slice(3, 5), figures('0 of 5 days'), 'float: Resume, 4 of 11 sets > act:resume'),
  },
  watch: {
    '2026-12-14': [head('Push day', 'Monday, December 14'), '[since]', 'On your watch: 6 sets so far', '[list]', 'Bench Press | Main lift | 195 lb | 4 sets of 4 | done: All 4 sets done' + lift('Bench Press'),
      'Overhead Press | - | 115 lb | 3 sets of 6 | next: 2 of 3 sets done' + lift('Overhead Press')].concat(PUSH.slice(3), figures('0 of 5 days'), 'float: Open it here > act:start value:Push'),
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
      '[plan]', 'programme | The whole programme > open:programme', '[any]', 'Train today anyway (large)', anyRow('Push', ANY.Push), anyRow('Pull', ANY.Pull), anyRow('Legs', ANY.Legs), ...figures('0 days'), QUIET],
    '2026-12-15': [head('Run day', 'Tuesday, December 15', true, 'Week 1 starts Monday')].concat(RUN, more('Run', '2026-12-15'), 'float: Log this run today > form:run'),
    '2026-12-20': [head('Rest day', 'Sunday, December 20', true, 'Week 1 starts Monday'), '[open]', 'Nothing planned.'].concat(here('2026-12-20', OPEN)),
  },
  'before-sunday': {
    '2026-12-13': ['Week 1 starts tomorrow | Sunday, December 13 | Sun, Dec 13', '[start]', 'Your 12-week plan is saved, 3 lift days a week. | Nothing is due before tomorrow.',
      '[plan]', 'programme | The whole programme > open:programme', '[any]', 'Train today anyway (large)', anyRow('Push', ANY.Push), anyRow('Pull', ANY.Pull), anyRow('Legs', ANY.Legs), ...figures('0 days'), QUIET],
  },
  odd: {
    strip: strips([['C+B', 'today', 'Chest + Back, today'], ['Run', '', 'Run'], ['Arms', '', 'Arms'], ['zerche', '', 'zercher yoga'], ['Legs B', '', 'Legs B'], ['Heavy', '', 'Heavy <Singles>'], ['Run', '', 'Run']]),
    // 220.5, 187.4, 25, 60 and 70 lb
    '2026-12-14': [head('Chest + Back', 'Monday, December 14'), '[list]', 'Bench Press | - | 100 kg | 3 sets: 1, 5, 5 at 100 to 85 kg | First time', 'Pull Up | - | +11.5 kg | 3 sets to the limit | First time', '[sets]', '6 sets, about 15 minutes', '[first]', FIRST]
      .concat(ELSE, coach('Bench Press is the main lift, at 100 kg, effort 7. Stop one rep early if you slow down.'), figures('0 of 5 days'), more('Chest + Back', '2026-12-14', CHANGE), 'float: Start Chest + Back > act:start value:Push'),
    '2026-12-15': [head('Run day', 'Tuesday, December 15', true), '[run]', 'Tempo run.'].concat(more('Run', '2026-12-15'), 'float: Log this run today > form:run'),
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
// ── What there is to say today ── every notice in its order, each with its words, its figures and its buttons
const says = (page) => page.evaluate(() => JSON.parse(_nativeJSON({ kind: 'notice', notices: _lgNotices() }))).then(line.notice);
const SAYS = {
  // the plan of Friday's Back Squat: 8 at 225, 6 at 245, 4 at 265; what was done: 4 at 270, three times
  monday: ['weekwrap | Week 8 in numbers', '  3 of 3 workouts | 22,625 lb lifted', '  Share / Done', 'review | Look back at week 8 | What you did, what you earned, what stands still.', '  See it / Not now',
    'carry | You lifted more than the plan | Back Squat went 270 lb, the plan said 265 lb.', '  Carry it on / Not now'],
  notices: ['weekwrap | Week 8 in numbers | Your heaviest week yet.', '  3 of 3 workouts | 17,445 lb lifted', '  Share / Done',   // 2,700, 6,600, 4,770 and 3,375
    'review | Look back at week 8 | Your Coach goes through it and tunes what comes next.', '  See it / Not now',
    'plateau | Bench Press has stood still for 35 days | Your Coach changes one thing and writes it into your plan.', '  Fix it / Not now',
    'recovery | A rough night, readiness 42 | Your Coach can make today lighter or move the workout.', '  Adjust today / Train as planned',
    'progression | Back Squat and 1 more are ready for 5 lb more | You did every set last week.', '  Add 5 lb / Not now',
    'carry | You lifted more than the plan | Romanian Deadlift went 225 lb, the plan said 205 lb.', '  Carry it on / Not now',
    'month | November in one picture | 10 workouts and runs', '  Share it / Not now'],
  'notices-done': ['carry | You lifted more than the plan | Romanian Deadlift went 225 lb, the plan said 205 lb.', '  Carry it on / Not now', 'debrief | Your last workout | Bench held at 180 for three fives.', '  Done',
    'milestone | 10 workouts logged | Since November 2026.', '  Done'],
  back: ['lapse | Welcome back after 21 days | The calendar moved to week 9 while you were away.', '  Back to week 6 / Stay on week 9',
    'health | Apple Health has a run from Saturday | 8 km, 44:10, 5:31 per km, heart rate 151', '  Log it / Not now'],
  'round-last': ['lastweek | The last week of your programme | It ends on Sunday, December 20. Your next 12 weeks can start from where you are now.', '  Set it up / Not now'],
  'round-over': ['ended | Your programme is done | It ended on Sunday, December 13. Week 12 repeats until your next 12 weeks start.', '  Start the next round / Not now'],
  'round-set': ['roundset | Your next 12 weeks are set | Round 2 starts on Monday, December 21, built from your best lifts of this round.', '  See it'],
  'round-new': ['intro | Round 2, week 1 | Every lift starts from what you lifted last round: Bench Press 175 lb, Back Squat 245 lb.', '  See your days / Got it'],
  none: [], 'under-way': [], watch: [],
};
Object.keys(SAYS).forEach((name) => serial('what there is to say, ' + name, async () => {
  await using(name, async (app, page) => {
    const bad = differ('notice', await says(page), SAYS[name]); assert(!bad.length, bad.join('\n    '));
    // the page shows the first and says how many more
    const m = await model(page), p = m.places[0].pages.filter((x) => x.id === m.today)[0], b = p.blocks.filter((x) => x.kind === 'notice')[0], n = SAYS[name].filter((x) => !x.startsWith('  ')).length;
    assert(!n === !b && (!b || (b.notices.length === 1 && (b.more ? b.more.title : '') === (n > 1 ? (n - 1) + ' more for you' : ''))), 'the page: ' + J(b));
  });
}));
serial('a notice\u2019s words for one of a thing, for none, in kilograms and miles', async () => {
  const week = (count, planned, volume, prs) => ({ id: 'weekwrap', week: { weekNo: 3, count, planned, volume, prs } }), month = (sessions, runs, sports, prs) => ({ id: 'month', mk: '2026-11', stats: { total: sessions + runs + sports, sessions, runs, sports, prs } });
  const health = (o) => ({ id: 'health', log: Object.assign({ uuid: 'h', type: 'run', startDate: '2026-12-14T06:00:00', distanceKm: 5, durationSec: 1500 }, o) });
  const TYPED = [   // the fact, its words in pounds, in kilograms and miles where they differ
    [{ id: 'lapse', days: 1, from: 1, to: 2 }, 'Welcome back after 1 day | The calendar moved to week 2 while you were away. / Back to week 1 / Stay on week 2'],
    [{ id: 'intro', n: 2, top: [] }, 'Round 2, week 1 | The same days and lifts, carried on from last round. / See your days / Got it'],
    [{ id: 'ended', total: 1, endISO: '2026-12-13' }, 'Your programme is done | It ended on Sunday, December 13. Week 1 repeats until your next week starts. / Start the next round / Not now'],
    [{ id: 'roundset', total: 1, next: 3, p: { startsOn: '2026-12-21' } }, 'Your next week is set | Round 3 starts on Monday, December 21, built from your best lifts of this round. / See it'],
    [week(1, 3, 0, 0), 'Week 3 in numbers | 1 workout done. / Share / Done'], [week(1, 1, 1000, 0), 'Week 3 in numbers: 1 of 1 workout, 1,000 lb lifted / Share / Done', 'Week 3 in numbers: 1 of 1 workout, 454 kg lifted / Share / Done'],
    [week(1, 0, 1000, 1), 'Week 3 in numbers: 1 workout, 1,000 lb lifted, 1 record / Share / Done', 'Week 3 in numbers: 1 workout, 454 kg lifted, 1 record / Share / Done'], [week(4, 3, 0, 2), 'Week 3 in numbers: 4 workouts, 2 records / Share / Done'],
    [{ id: 'plateau', name: 'Bench Press', days: 21 }, 'Bench Press has stood still for 21 days | Take 10 % off from this week on, and build up again from there. / Fix it / Not now'],
    [{ id: 'progression', lifts: [{ name: 'Bench Press' }] }, 'Bench Press is ready for 5 lb more | You did every set last week. / Add 5 lb / Not now', 'Bench Press is ready for 2.5 kg more | You did every set last week. / Add 2.5 kg / Not now'],
    [{ id: 'carry', name: 'Bench Press', to: 100, from: 90, asks: 'the plan said' }, 'You lifted more than the plan | Bench Press went 100 lb, the plan said 90 lb. / Carry it on / Not now', 'You lifted more than the plan | Bench Press went 45.5 kg, the plan said 41 kg. / Carry it on / Not now'],
    [month(4, 0, 0, 1), 'November in one picture | 4 workouts, 1 record / Share it / Not now'], [month(2, 1, 1, 0), 'November in one picture | 4 workouts, runs and activities / Share it / Not now'],
    [{ id: 'milestone', k: 'vol', step: 100000 }, '100,000 lb lifted / Done', '45,400 kg lifted / Done'], [{ id: 'milestone', k: 'km', step: 50 }, '50 km run / Done', '31.1 mi run / Done'],
    [{ id: 'milestone', k: 'streak', step: 7 }, '7-day streak / Done'], [{ id: 'milestone', k: 'beat', step: 5 }, '5 lifts with a record / Done'],
    [health(), 'Apple Health has a run from today | 5 km, 25:00, 5:00 per km / Log it / Not now', 'Apple Health has a run from today | 3.11 mi, 25:00, 8:03 per mi / Log it / Not now'],
    [health({ type: 'ride', startDate: '2026-12-13T09:00:00', distanceKm: 30, durationSec: 3600 }), 'Apple Health has a ride from yesterday | 30 km, 1:00:00, 30 km/h / Log it / Not now', 'Apple Health has a ride from yesterday | 18.64 mi, 1:00:00, 18.6 mph / Log it / Not now'],
    [health({ type: 'Tennis', startDate: '2026-12-05T09:00:00', distanceKm: 0, avgHr: 131.4 }), 'Apple Health has Tennis from December 5 | 25:00, heart rate 131 / Log it / Not now'],
    [health({ type: 'Tennis', startDate: '2026-12-05T09:00:00', distanceKm: 0, durationSec: 0, avgHr: 131.4 }), 'Apple Health has Tennis from December 5 | Heart rate 131 / Log it / Not now'],
  ];
  for (const kg of [false, true]) await using('monday', async (app, page) => {
    const got = await page.evaluate((all) => all.map((n) => { const o = _lgNotice(n); return o.title + (o.text ? ' | ' + o.text : '') + (o.facts ? ': ' + o.facts.map((f) => f.join(' ')).join(', ') : '') + [o.first, o.quiet].filter(Boolean).map((b) => ' / ' + b.title).join(''); }), TYPED.map((t) => t[0]));
    const bad = differ(kg ? 'kg and mi' : 'lb and km', got, TYPED.map((t) => (kg && t[2]) || t[1])); assert(!bad.length, bad.join(''));
  }, { seed: kg ? { kt_unit_w: 'kg', kt_unit_d: 'mi' } : {} });
});
serial('the coach\u2019s note as it is asked for and once it is put away; a streak that today keeps going', async () => {
  await using('monday', async (app, page) => {
    const block = (id) => model(page).then((m) => m.places[0].pages[0].blocks.filter((b) => b.id === id)[0]);
    await page.evaluate(() => { coachCard = null; coachCardLoading = true; });
    let b = await block('coach'); assert(b.busy === true && !b.text && !b.hide && b.ask.title === 'Ask the Coach', 'while it is asked for: ' + J(b));
    await page.evaluate(() => { coachCardLoading = false; _setTry(() => localStorage.setItem('kt_coach_card_off', todayISO())); });
    b = await block('coach'); assert(!b.busy && !b.text && !b.hide && b.ask.tap.tab === 'coach', 'put away: ' + J(b));
  });
  await using('streak', async (app, page) => {
    const m = await model(page), b = m.places[0].pages.filter((p) => p.id === m.today)[0].blocks.filter((x) => x.id === 'figures')[0];
    assert(J(line.tiles(b)) === J(['2 of 5 days this week > tab:progress | 2 training days without a miss (Today keeps it going)']), J(line.tiles(b)));
  });
});

// ── Run, Body, an activity's own tab and all the others ──
const day = (text) => text + ' | ' + text.replace(/^(\w{3})\w*, (\w{3})\w*/, '$1, $2') + ' | Week 9 of 12 > page:thisweek';
const runPage = (d) => ' > page:run:' + at(d, 7) + ':' + d, act = (d, name) => 'act:' + at(d, 12) + ' | ' + name, dayPage = (d) => ' > page:day:' + d;
const GOAL = ['[goal]', 'goal | Goal pace | - | 5:30 per km > page:goals'], CONNECT = 'health | Connect Apple Health | - | - | The runs of your watch are then offered here. > act:health.connect';
const KINDS = 'kinds | All activities > page:kinds', MEASURE = ['[parts]', 'measure | Log measurements > form:measures'], LOGRUN = 'float: Log a run > form:run', WEIGH = 'float: Log my weight > form:weight', LOGIT = 'float: Log an activity > form:activity';
const idea = (name, why) => 'do:' + name + ' | ' + name + ' | - | - | ' + why + ' > form:activity:' + name;
const IDEAS = ['[ideas]', 'Suggestions (large)', idea('Yoga', 'For the morning'), idea('Hiking', 'Something new'), KINDS];
const HEALTH = notice('health | Apple Health has a run from Saturday | 8 km, 44:10, 5:31 per km, heart rate 151', 0, '  Log it / Not now');
const TOMORROW = ['[run]', '5 | km easy run | - | Tomorrow | Goal pace 5:30 per km, heart rate under 150', '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | 5 km | Easy run | goal 5:30 per km'];
const PLACES = {
  places: { tabs: ['Workout', 'Bike > Cycling', 'Box > Boxing', 'Body', 'Run', '+ > Activities'],
    run: ['Run | ' + day('Friday, December 18'), '[none]', 'No more runs are planned this week.', '[week]', 'This week', 'week:2026-12-14 | Monday | - | 5 km | Easy run | 28:20 | tick' + runPage('2026-12-14'),
      'week:2026-12-16 | Wednesday | - | 6.2 km | Tempo run | 31:00 | tick' + runPage('2026-12-16'), 'week:2026-12-17 | Thursday | - | - | Long run | left out'].concat(GOAL, LOGRUN),
    body: ['Body | ' + day('Friday, December 18'), '[curve]', '180.4 | lb | Today | Goal 175 lb | 3', '2026-12-04 | 182 | Friday, December 4', '2026-12-11 | 181 | Friday, December 11', '2026-12-18 | 180.4 | Friday, December 18',
      '4 weeks | Down 1.6 lb since December 4', '3 months | Down 1.6 lb since December 4', '6 months | Down 1.6 lb since December 4', 'All | Down 1.6 lb since December 4', 'shows 6m',
      '[goal]', 'goal | Goal weight | - | 175 lb | 5.4 lb to go > page:goals', 'all | All weigh-ins | - | 4 > page:weighins', '[parts]', 'Measurements', 'part:waist | Waist | - | 33.5 in | - | Down 0.5 in', 'part:chest | Chest | - | 41 in | - | Up 0.25 in',
      'part:hips | Hips | - | 40 in | November 3', 'part:thighs | Thighs | - | 23 in | - | No change', MEASURE[1], 'measured | All measurements > page:measured', 'foot: Last on December 13.', WEIGH],
    'sport:Cycling': ['Cycling | ' + day('Friday, December 18'), '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | 45 min | Hills. | - | tick' + dayPage('2026-12-15'), 'week:2026-12-19 | Saturday | - | - | Zone 2, flat.',
      '[recent]', 'Recent', act('2026-12-15', 'Cycling | - | 45 min | December 15, 22 km') + dayPage('2026-12-15'), act('2026-11-01', 'Cycling | - | 90 min | November 1') + dayPage('2026-11-01'), 'float: Log Cycling > form:activity:Cycling'],
    'sport:Boxing': ['Boxing | ' + day('Friday, December 18'), '[none]', 'Nothing logged yet.', 'float: Log Boxing > form:activity:Boxing'],
    plus: ['Activities | ' + day('Friday, December 18'), '[ideas]', 'Suggestions (large)', idea('Tennis', 'Last on December 2'), idea('Yoga', 'On a rest day'), idea('Hiking', 'An easy one for the evening'), KINDS, '[recent]', 'Recent',
      act('2026-12-17', 'Yoga | - | 30 min | December 17') + dayPage('2026-12-17'), act('2026-12-15', 'Cycling | - | 45 min | December 15, 22 km') + dayPage('2026-12-15'), act('2026-12-09', 'Yoga | - | - | December 9, intensity 3 of 10') + dayPage('2026-12-09'),
      act('2026-12-02', 'Tennis | - | 60 min | December 2, won 2 sets to 1') + dayPage('2026-12-02'), act('2026-11-20', 'Tennis | - | 60 min | November 20') + dayPage('2026-11-20'), LOGIT] },
  'runs-done': { tabs: ['Workout', 'Run', 'Body', '+ > Activities'],
    run: ['Run | ' + day('Friday, December 18'), '[none]', 'This week\u2019s run is done.', '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | 5 km | Easy run | 27:20 | tick' + runPage('2026-12-15'),].concat(GOAL, CONNECT, LOGRUN),
    body: ['Body | ' + day('Friday, December 18'), '[num]', '180 | lb | - | Sunday, December 13', '[goal]', 'goal | Goal weight | - | 180 lb | Reached > page:goals', 'all | All weigh-ins | - | 1 > page:weighins'].concat(MEASURE, WEIGH) },
  'run-day': { run: ['Run | ' + day('Tuesday, December 15'), '[run]', '5 | km easy run | - | Today | Heart rate under 150', '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | 5 km | Easy run', '[goal]', 'goal | Goal pace | - | Not set > page:goals', CONNECT, 'float: Log this run > form:run'] },
  'run-eve': { run: ['Run | ' + day('Monday, December 14'), '[run]', '4 x 800 m. | Tomorrow, goal pace 5:30 per km, heart rate under 160', '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | - | 4 x 800 m | goal 5:30 per km'].concat(GOAL, CONNECT, LOGRUN) },
  friday: { run: ['Run | ' + day('Friday, December 18'), '[run]', '3 | km easy run | tick | Today', '[facts]', '18:00 time | 6:00 per km', '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | 5 km | Easy run | 27:20 | tick' + runPage('2026-12-15'),
      'week:2026-12-18 | Friday | - | 3 km | Easy run | 18:00 | tick' + runPage('2026-12-18')].concat(GOAL, CONNECT, 'float: Log another run > form:run'),
    plus: ['Activities | ' + day('Friday, December 18'), '[ideas]', 'Suggestions (large)', idea('Yoga', 'After lifting'), idea('Hiking', 'Something new'), KINDS, '[recent]', 'Recent', act('2026-12-17', 'Pickleball | - | 60 min | December 17, won 3 sets to 1') + dayPage('2026-12-17'), LOGIT] },
  back: { run: ['Run | ' + day('Monday, December 14')].concat(HEALTH, TOMORROW, GOAL, LOGRUN), plus: ['Activities | ' + day('Monday, December 14')].concat(HEALTH, IDEAS, LOGIT) },
  none: { run: ['Run | Monday, December 14 | Mon, Dec 14', '[none]', 'No run is planned.', '[goal]', 'goal | Goal pace | - | Not set > page:goals', CONNECT, LOGRUN],
    body: ['Body | Monday, December 14 | Mon, Dec 14', '[none]', 'Your first weigh-in starts the line.', '[goal]', 'goal | Goal weight | - | Not set > page:goals'].concat(MEASURE, WEIGH), plus: ['Activities | Monday, December 14 | Mon, Dec 14'].concat(IDEAS, LOGIT) },
  before: { run: ['Run | Saturday, December 12 | Sat, Dec 12', '[none]', 'No run is due before Monday.', '[week]', 'Week 1', TOMORROW[4]].concat(GOAL, CONNECT, LOGRUN) },
  'before-sunday': { run: ['Run | Sunday, December 13 | Sun, Dec 13', '[none]', 'No run is due before tomorrow.', '[week]', 'Week 1', TOMORROW[4]].concat(GOAL, CONNECT, LOGRUN) },
  odd: { run: ['Run | ' + day('Monday, December 14'), '[run]', 'Tempo run. | Tomorrow', '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | - | Tempo run', 'week:2026-12-20 | Sunday | - | 4.97 mi | 4 x 800 m', '[goal]', 'goal | Goal pace | - | Not set > page:goals', CONNECT, LOGRUN],
    body: ['Body | ' + day('Monday, December 14'), '[num]', '81.6 | kg | - | Sunday, December 13', '[goal]', 'goal | Goal weight | - | Not set > page:goals', 'all | All weigh-ins | - | 1 > page:weighins'].concat(MEASURE, WEIGH) },
};
Object.keys(PLACES).forEach((name) => serial('the other places, ' + name, async () => {
  await using(name, async (app, page) => {
    const { tabs, ...pages } = PLACES[name]; if (name === 'places') await page.evaluate(() => { logSubTab = 'run'; });   // a tab nobody pinned, shown for the visit
    const m = await model(page), bad = tabs ? differ('tabs', m.places.map((p) => p.name + (p.spoken ? ' > ' + p.spoken : '')), tabs) : [];
    Object.keys(pages).forEach((id) => { const p = m.places.filter((x) => x.id === id)[0]; bad.push(...(p ? differ(id, lines(p.pages[0]), pages[id]) : [id + ' is not there'])); });
    m.places.slice(1).forEach((p) => { if (p.strip || p.first !== p.id || p.pages.length !== 1 || p.pages[0].id !== p.id) bad.push('a place is one page by its own id: ' + J([p.id, p.first])); });
    assert(!bad.length, bad.join('\n    '));
  });
}));
// ── Where the page would not have been true ── a state of its own each, over one of the named ones.
const pageBy = (m, id) => lines([].concat(...m.places.map((p) => p.pages)).filter((p) => p.id === id)[0]);
const part = (ls, id) => { const i = ls.indexOf('[' + id + ']'), n = ls.slice(i + 1).findIndex((x) => /^\[\w+\]$|^float: /.test(x)); return i < 0 ? [] : ls.slice(i + 1, n < 0 ? undefined : i + 1 + n); };
const says1 = (what, got, want) => assert(J(got) === J(want), what + ': ' + J(got) + '\n  not ' + J(want));
const bench = (d, type) => PS.lift(d, type || 'Push', { 'Bench Press': [[195, 4], [195, 4], [195, 4], [195, 4]] });
serial('a workout done today leaves the way to begin on the page: with no programme, and before its first week', async () => {
  await using('none', async (app, page) => {
    const p = pageBy(await model(page), '2026-12-14');
    says1('no programme', [p[0].split(' | ')[0], part(p, 'also'), part(p, 'ways').length, p[p.length - 1]], ['Let\u2019s build your programme', ['Also today: Push [See it > page:day:2026-12-14]'], 3, 'float: Build my starter plan > open:starter']);
  }, { seed: { kt_sessions: J([bench('2026-12-14')]) } });
  await using('before', async (app, page) => {
    const p = pageBy(await model(page), '2026-12-12');
    says1('before week 1', [p[0].split(' | ')[0], part(p, 'start')[1], part(p, 'also'), part(p, 'plan').length, part(p, 'done')], ['Week 1 starts Monday', 'first: Start week 1 today > act:startnow', ['Also today: Push [See it > page:day:2026-12-12]'], 1, []]);
  }, { seed: { kt_sessions: J([bench('2026-12-12')]) } });
});
serial('an activity the app has no form for is logged again by the form that asks which; its word on the strip is no longer than seven letters', async () => {
  await using('friday', async (app, page) => {
    const m = await model(page), p = pageBy(m, '2026-12-17');
    says1('again', [p[0].split(' | ')[0], part(p, 'more')], ['Beach Volleyball', ['Log another activity > form:activity']]);
    assert(m.places[0].strip.every((d) => d.word.length <= 7) && m.places[0].strip[3].word === 'Beach', J(m.places[0].strip[3]));
    assert(await page.evaluate(() => { _fp.shown.log = true; return _lgRead('form', 'activity').ok; }), 'the form it opens');
  }, { seed: { kt_sports: J([play('2026-12-17', 'Beach Volleyball', 60)]) } });
});
serial('a workout that is on today\u2019s log is offered nowhere a second time, whichever day it was planned for', async () => {
  await using('rest', async (app, page) => {
    const p = pageBy(await model(page), '2026-12-14'); says1('Monday', [p[0].split(' | ')[0], part(p, 'more'), p.filter((x) => /^float/.test(x)), await pageAt(page, 'move:2026-12-14')], ['Push day', [], [], 'stale']);
    const w = pageBy(await model(page), '2026-12-16'); says1('Wednesday', w[w.length - 1], 'float: Start Pull today > act:start value:Pull');
  }, { seed: { kt_sessions: J([bench('2026-12-17')].concat(BEFORE)), kt_runs: '[]' } });
  // Friday's, done a day early: it can still move, but not begin again today
  await using('rest', async (app, page) => {
    const p = pageBy(await model(page), '2026-12-18'); says1('Friday', [part(p, 'more'), p.filter((x) => /^float/.test(x))], [['Move Legs to another day > page:move:2026-12-18'], []]);
  }, { seed: { kt_sessions: J([bench('2026-12-17', 'Legs')].concat(BEFORE)), kt_runs: '[]' } });
});
serial('two days that read the same do not change places', async () => {
  const wk = (sat) => plan({ days: ['Run', 'Run', 'Push', 'Push', 'Run', 'Cycling', 'Cycling'], edit: (r) => { const w = r.weeks[8]; w.runs = { Mon: { km: 5, type: 'easy' }, Tue: { km: 5, type: 'easy run' }, Fri: { km: 8, type: 'long' } }; w.sports = { Sat: { type: 'Cycling', note: sat } }; } });
  const to = async (page, d) => { const p = await pageAt(page, 'move:' + d); return p === 'stale' ? p : p.blocks[0].rows.map((x) => x.title); };
  await using('monday', async (app, page) => {
    says1('a run', await to(page, '2026-12-14'), ['Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']); says1('a workout', await to(page, '2026-12-16'), ['Monday', 'Tuesday', 'Friday', 'Saturday', 'Sunday']);
    says1('an activity', await to(page, '2026-12-19'), ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday']);
  }, { seed: wk('') });
  await using('monday', async (app, page) => says1('an activity with a note', await to(page, '2026-12-19'), ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Sunday']), { seed: wk('Hills.') });
});
serial('the next run: past Sunday by its date, never one left out, and a due round\u2019s while it waits', async () => {
  const run1 = async (name, want, o) => using(name, async (app, page) => says1(name, part(pageBy(await model(page), 'run'), 'run'), [want]), o);
  await run1('pages', '5 | km easy run | - | Tuesday, December 22 | Goal pace 5:30 per km, heart rate under 150');
  await run1('streak', '5 | km easy run | - | Tuesday, December 22 | Goal pace 5:30 per km, heart rate under 150');
  const out = { seed: { kt_skips: J([{ date: '2026-12-15', type: 'Run' }]) } };
  await using('run-day', async (app, page) => {
    const p = pageBy(await model(page), 'run'); says1('left out today', [part(p, 'none'), part(p, 'week')[1], p[p.length - 1], (await formAt(page, 'run')).fields[0].value || ''], [['No more runs are planned this week.'], 'week:2026-12-15 | Tuesday | - | 5 km | Easy run | left out', 'float: Log a run > form:run', '']);
  }, out);
  // the round due today has its runs on Wednesday and Saturday; the workout under way keeps it waiting
  await using('round-held', async (app, page) => {
    const p = pageBy(await model(page), 'run'), web = await page.evaluate(() => { currentTab = 'log'; logSubTab = 'run'; render(); return [...document.querySelectorAll('.kt-run-row')].map((r) => r.innerText.replace(/\s+/g, ' ')); });
    says1('the round', [part(p, 'run'), part(p, 'week')], [['7 | km easy run | - | Wednesday | Goal pace 5:30 per km'], ['This week', 'week:2026-12-16 | Wednesday | - | 7 km | Easy run | goal 5:30 per km', 'week:2026-12-19 | Saturday | - | 9 km | Long run | goal 5:30 per km']]);
    assert(web.length === 2 && /WED.*7 km/.test(web[0]) && /SAT.*9 km/.test(web[1]), 'the web\u2019s: ' + J(web));
  }, { seed: plan({ week: 12, monday: '2026-12-07', edit: (r) => { r.weeks[0].weekPlan = ['Legs', 'Rest', 'Run', 'Rest', 'Pull', 'Run', 'Rest']; r.weeks[0].runs = { Wed: { km: 7 }, Sat: { km: 9, type: 'long' } }; r.weeks[11].weekPlan = ['Push', 'Run', 'Pull', 'Rest', 'Legs', 'Cycling', 'Rest']; } }) });
});
serial('a run without a distance is as far as you like only where that is so', async () => {
  await using('monday', async (app, page) => {
    const got = await page.evaluate(() => ['', 'easy run', 'Long', 'zone 2', 'tempo', 'Intervals', 'race effort', '6 x hill'].map((t) => _lgRunPlan({ km: 0, runType: t }, 'Today').text));
    says1('kinds', got, ['Easy run, as far as you like.', 'Easy run, as far as you like.', 'Long run, as far as you like.', 'Zone 2 run, as far as you like.', 'Tempo run.', 'Intervals.', 'Race.', '6 x hill.']);
  });
});
serial('the page\u2019s own words for the coach\u2019s note and the last workout, the web\u2019s and the native Log\u2019s; the Coach\u2019s stand as written', async () => {
  await using('monday', async (app, page) => {
    const got = await page.evaluate(() => {
      const lift = (e, day) => ({ type: 'lift', dayName: day || 'Push', exercises: e ? [Object.assign({ isMain: true }, e)] : [] }), out = [], add = (a) => out.push([fallbackCoachCard(a).message, fallbackCoachCard(a, true).message]);
      add(lift({ name: 'Bench Press', weight: 185 })); add(lift({ name: 'Pull Up', weight: 0, rpe: 9 })); add(lift({ name: 'Leg Curl', weight: 0 }));
      _progressionLifts = () => [{ name: 'Bench Press', weight: 185 }]; add(lift({ name: 'Bench Press', weight: 185 })); _progressionLifts = () => [];
      _plateauLifts = () => [{ name: 'Bench Press', days: 35 }]; add(lift({ name: 'Bench Press', weight: 185 })); _plateauLifts = () => [];
      const s = getSessions(); s.find((x) => x.type === 'Push').exercises[0].rpeLog = [8, 9.5, 9]; lsSet('kt_sessions', s); add(lift({ name: 'Bench Press', weight: 185 }));
      add({ type: 'run', km: 5 }); add({ type: 'run', hr: '140 to 150' }); add({ type: 'run', runType: 'tempo', km: 6 }); add({ type: 'sport', sportType: 'Yoga' }); add({ type: 'rest' }); _missedThisWeek = () => ({ type: 'Legs', dow: 3 }); add({ type: 'rest' });
      return out;
    });
    const TYPED = [   // the web's, the native Log's
      ['Bench Press is the main lift. Target 185 lb at RPE 8 \u2014 stop one rep shy if speed drops.', 'Bench Press is the main lift, at 185 lb, effort 8. Stop one rep early if you slow down.'],
      ['Pull Up is the main lift. Bodyweight at RPE 9 \u2014 stop one rep shy if speed drops.', 'Pull Up is the main lift, with your body weight, effort 9. Stop one rep early if you slow down.'],
      ['Leg Curl is the main lift. Pick your load at RPE 8 \u2014 stop one rep shy if speed drops.', 'Leg Curl is the main lift, at a load you choose, effort 8. Stop one rep early if you slow down.'],
      ['Bench Press was clean last week at 185 lb. Today earns +5 lb \u2014 same reps, same tempo.', 'You did every set of Bench Press last week at 185 lb. It is ready for 5 lb more, at the same reps.'],
      ['Bench Press has not set a new peak in 35 days. Take 10% off today, move it fast, and rebuild from there.', 'Bench Press has stood still for 35 days. Take 10 % off today, and build up again from there.'],
      ['Bench Press ran to RPE 9.5 last time. Hold 185 lb and stop a rep early \u2014 the weight comes next week.', 'Bench Press was close to your limit last time, effort 9.5. Stay at 185 lb and stop one rep early.'],
      ['Easy aerobic only today. Cap HR at 150 bpm \u2014 if your nose can\'t breathe through it, slow down.', 'An easy run today. Keep your heart rate under 150, and slow down if you cannot breathe through your nose.'],
      ['Easy aerobic only today. Cap HR at 140 to 150 bpm \u2014 if your nose can\'t breathe through it, slow down.', 'An easy run today. Keep your heart rate 140 to 150, and slow down if you cannot breathe through your nose.'],
      ['Tempo run today, 6 km. Warm up first, then settle into a pace you can hold.', 'Tempo run today, 6 km. Warm up first, then settle into a pace you can hold.'],
      ['Have fun out there. Quality movement, not max effort \u2014 the lifting work earns its return on a fresh nervous system.', 'Have fun out there. Stay short of your limit, so that you are fresh for your next workout.'],
      ['No lifts, no runs. Walk, stretch, eat well \u2014 recovery is part of the work.', 'No lifts and no runs today. Walk, stretch and eat well.'],
      ['Nothing new is planned today. Legs from Thursday is still open: do it now, or skip it and rest.', 'Nothing new is planned today. Legs from Thursday is still open: do it today, or leave it out and rest.']];
    assert(!differ('', got.map(J), TYPED.map(J)).length, differ('note', got.map(J), TYPED.map(J)).join(''));
  });
  const DEBRIEF = [   // today's bench, the loads of the workout before it being 185 x 5, x 3
    [[[190, 5], [190, 5], [190, 5]], 'A record on Bench Press. Keep the next session honest \u2014 recovery is where it lands.', 'A record on Bench Press. Rest well before you lift that heavy again.'],
    [[[185, 8], [185, 8], [185, 4]], 'Volume up 33% on your last Push. Hold this pace and add weight when the last set stays clean.', 'You lifted 33 % more than on your last Push. Stay at these loads, and add weight once the last set feels good.'],
    [[[185, 5], [185, 5]], 'Lighter than last time by 33% \u2014 fine if it was planned. If not, sleep and food come first.', 'You lifted 33 % less than on your last Push. If you did not plan that, look at your sleep and your food first.'],
    [[[185, 5], [185, 5], [185, 5]], 'Steady session. Same loads next time, one more rep on the last set.', 'A steady workout. Take the same loads next time, and one more rep on the last set.']];
  for (const [sets, web, own] of DEBRIEF) await using('monday', async (app, page) => {
    const got = await page.evaluate(() => { const d = _todayNotices().filter((n) => n.id === 'debrief')[0]; return [d.text, _lgNotice(d).text]; }); 
    // more repetitions at one load are a record too: the words after it are asked for by themselves
    if (/^Volume/.test(web)) says1('up', await page.evaluate(() => [_completeInsight({ exercises: [] }, 33, 'Push', true), _completeInsight({ exercises: [] }, 33, 'Push', true, true)]), [web, own]); else says1('debrief', got, [web, own]);
  }, { seed: { kt_sessions: J([PS.lift('2026-12-14', 'Push', { 'Bench Press': sets }), PS.lift('2026-12-07', 'Push', { 'Bench Press': [[185, 5], [185, 5], [185, 5]] })]), kt_debrief: J({ id: at('2026-12-14', 18), date: '2026-12-14', text: 'x', own: 1 }) } });
  await using('monday', async (app, page) => {
    const got = await page.evaluate(() => { coachCard = { message: 'Push hard \u2014 today counts.', actions: [], fromApi: true, forDay: _coachCardFor(getTodayActivity()) }; return _lgCoach().text; }); says1('the Coach\u2019s', got, 'Push hard \u2014 today counts.');
  });
});
serial('a workout under way here and another on the watch are both said', async () => {
  const wrist = (slot) => ({ slot, dayName: slot, startedAt: at('2026-12-14', 9), reps: { 'Back Squat': [8, 6] }, weights: {} });
  await using('under-way', async (app, page) => {
    const wristSays = async () => part(pageBy(await model(page), '2026-12-14'), 'wrist'); says1('none', await wristSays(), []);
    await page.evaluate((w) => _onWatchLive(JSON.stringify(w)), wrist('Legs')); says1('another', await wristSays(), ['On your watch: Legs, 2 sets so far']);
    await page.evaluate((w) => _onWatchLive(JSON.stringify(w)), wrist('Push')); says1('the same', await wristSays(), []);
  });
});
serial('a lift whose plan names no reps has its sets, and "of" nothing is not said', async () => {
  await using('monday', async (app, page) => says1('sets', await page.evaluate(() => [['', ''], [null, null]].map((r) => _lgSets('Bench Press', r, [90, 100]))), ['2 sets at 90 to 100 lb', '2 sets at 90 to 100 lb']));
});
serial('a lift done: held ones need no load, one filed without a load asks for none, one with no set has no word', async () => {
  const s = PS.lift('2026-12-14', 'Push', [{ name: 'Wall Sit', sets: 2, reps: [45, 45], weight: 0, weightLog: [0, 0] }, { name: 'Barbell Curl', sets: 1, reps: [10], weight: 0, weightLog: [0] }, { name: 'Leg Curl', sets: 1, reps: [0], weight: 60, weightLog: [60] }]);
  await using('monday', async (app, page) => {
    const l = (await model(page)).places[0].pages[0].blocks.filter((b) => b.id === 'list')[0].rows.map((r) => [r.title, 'word' in r ? r.word : 'none', r.sets]);
    says1('rows', l, [['Wall Sit', 'Body weight', '2 sets of 45 s'], ['Barbell Curl', 'none', '1 set of 10'], ['Leg Curl', 'none', 'No set done']]);
  }, { seed: { kt_sessions: J([s]) } });
});
serial('a hang or a carry adds no pounds to what a workout lifted; its sets are sets', async () => {
  const s = PS.lift('2026-12-14', 'Push', { 'Bench Press': [[100, 8], [100, 8], [100, 8]], 'Dead Hang': [[0, 60], [0, 60], [0, 60]], "Farmer's Carry": [[140, 40]] });
  await using('monday', async (app, page) => {
    says1('the day', part(pageBy(await model(page), '2026-12-14'), 'facts'), ['7 sets | 2,400 lb lifted']);
  }, { seed: { kt_sessions: J([s]), kt_bw: J([{ id: 1, date: '2026-12-01', weight: 180 }]) } });
});
serial('weigh-ins and measurements out of the order of their days: the newest day is the last one everywhere on Body', async () => {
  await using('monday', async (app, page) => {
    const p = pageBy(await model(page), 'body');
    says1('Body', [part(p, 'curve')[0], part(p, 'parts')[1], (await formAt(page, 'weight')).fields[0].value, (await formAt(page, 'measures')).fields[0].hint], ['182 | lb | Tuesday, December 1 | - | 3', 'part:waist | Waist | - | 32 in | - | Down 2 in', '182', '32']);
  }, { seed: { kt_bw: J([{ id: 1, date: '2026-11-01', weight: 190 }, { id: 2, date: '2026-12-01', weight: 182 }]), kt_measurements: J([{ date: '2026-11-01', waist: 34 }, { date: '2026-12-01', waist: 32 }]) } });
});
serial('five years of a weigh-in every morning: the model stays small, and every stretch of the curve begins and ends where it says', async () => {
  const T = Date.UTC(2026, 11, 14), day = (n) => new Date(T - n * 864e5).toISOString().slice(0, 10), bw = Array.from({ length: 1826 }, (x, i) => ({ id: i + 1, date: day(i), weight: Math.round((180 + i / 50) * 10) / 10 }));
  await using('monday', async (app, page) => {
    const m = await model(page), c = m.places.filter((p) => p.id === 'body')[0].pages[0].blocks[0], days = c.pts.map((p) => p[0]), all = await page.evaluate(() => _prgPage('weight').blocks[0].pts.length);
    assert(J(m).length < 24 * 1024 && days.length <= 121 && all === 1826, 'the size: ' + J([J(m).length, days.length, all]));
    says1('its ranges', c.ranges.map((r) => [r.id, r.words]), [['4w', 'Down 0.6 lb in 4 weeks'], ['3m', 'Down 1.8 lb in 3 months'], ['6m', 'Down 3.7 lb in 6 months'], ['all', 'Down 36.5 lb since December 15, 2021']]);
    assert(['2021-12-15', '2026-06-14', '2026-09-14', '2026-11-16', '2026-12-13', '2026-12-14'].every((d) => days.includes(d)) && days.filter((d) => d >= '2026-11-16').length === 29 && J(days) === J(days.slice().sort()), J(days));
  }, { seed: { kt_bw: J(bw) } });
});
// ── The pages behind it ── by the key a tap names; null: there is no such page.
const W = (slot, name, sub, o) => 'w:' + slot + ' | ' + name + ' | ' + ((o || {}).tag || '-') + ' | - | ' + sub + ((o || {}).tick ? ' | - | tick' : '') + ' > page:workout:' + slot + ((o || {}).none ? '' : ' [' + ((o || {}).go || 'Start > act:start value:' + slot) + ']');
const NOT = ['a card', '[not]', 'Not lifting?', 'run | A run > form:run', 'act | An activity > form:activity', 'a card'], TODAYS = 'Today\u2019s';
const elsePage = (...rows) => ['Another workout', '[say]', 'Every workout of your programme, any day you like.', '[lifts]'].concat(rows, NOT);
const movePage = (name, iso, back, to) => ['Move ' + name + ' to', '[days]'].concat(to.map((t) => 'to:' + t[0] + ' | ' + t[1] + ' | - | - | ' + (t[2] ? t[2] + ' goes to ' + back : 'Nothing planned') + ' > act:move:' + iso + ' value:' + t[0]), 'foot: Only this week changes.', 'a card');
const GO = ['[go]', 'programme | The whole programme > open:programme', 'schedule | Change the week > open:schedule', 'week | Move to another week > page:week', 'a card'];
const HOW = 'foot: Worked out on this iPhone from Apple Health, new each morning.';
const like = (d, name, pace, sub, best, own) => 'like:' + at(d, 7) + ' | ' + name + ' | ' + (best ? 'Best' : '-') + ' | ' + pace + ' per km | ' + (own ? 'This run, ' : '') + sub + (own ? '' : ' > page:run:' + at(d, 7) + ':' + d);
const share = (d) => ['[log]', 'log | Share or edit > page:day:' + d, 'a card'], runKey = (d) => 'run:' + at(d, 7) + ':' + d;
const bw = (id, name, v) => 'bw:' + id + ' | ' + name + ' | - | ' + v + ' remove > act:delete:weight:' + id, ms = (n, d, name, sub) => 'ms:' + n + ' | ' + name + ' | - | - | ' + sub + ' remove > act:delete:measure:' + n + ':' + d;
const kinds = (head, ...list) => ['[g:' + head + ']', head].concat(list.map((x) => 'k:' + x[0] + ' | ' + x[0] + ' > form:activity:' + x[0] + ' figure.' + x[1]), 'a card');
const BEHIND = {
  pages: {
    else: elsePage(W('Push', 'Push', ANY.Push, { tick: true }), W('Pull', 'Pull', ANY.Pull), W('Legs', 'Legs', ANY.Legs, { tag: TODAYS }), W('Arms', 'Arms', 'Barbell Curl 75 lb and 1 more, not in this week')),
    'workout:Arms': ['Arms day', '[list]', 'Barbell Curl | Main lift | 75 lb | 3 sets of 10 | First time', 'Dips | - | Body weight | 3 sets to the limit | First time', '[sets]', '6 sets, about 15 minutes', 'float: Start Arms > act:start value:Arms'],
    'workout:Pull': ['Pull day'].concat(PULL, 'float: Start Pull > act:start value:Pull'),
    thisweek: ['Week 9 of 12', '[block]', 'Peak block. Take the last set of each main lift close to the limit.'].concat(GO),
    readiness: ['Readiness', '[score]', '82 | of 100 | - | Primed', '[parts]', 'sleep | Sleep | - | 7 h 20 min', 'hrv | Heart rate variability | - | 7 % higher | than over your last 30 days', 'rhr | Resting heart rate | - | 2 % lower | than over your last 30 days', HOW, 'a card', '[do]', 'Train as planned.'],
    [runKey('2026-12-15')]: ['Easy run', '[run]', '5 | km | tick | Tuesday, December 15', '[facts]', '27:20 time | 5:28 per km | Okay how it felt | 148 heart rate', '[goal]', '2 s per km faster than your goal', '[like]', 'Runs like it',
      like('2026-12-15', 'Tuesday, December 15', '5:28', '5 km', false, true), like('2026-12-08', 'Tuesday, December 8', '5:30', '5.2 km'), like('2026-12-01', 'Tuesday, December 1', '5:30', '4.5 km'), like('2026-11-10', 'Tuesday, November 10', '5:00', '5 km', true), 'a card'].concat(share('2026-12-15')),
    // the oldest of them, itself the best
    [runKey('2026-11-10')]: ['Race', '[run]', '5 | km | tick | Tuesday, November 10', '[facts]', '25:00 time | 5:00 per km', '[goal]', '30 s per km faster than your goal', '[like]', 'Runs like it',
      like('2026-12-15', 'Tuesday, December 15', '5:28', '5 km'), like('2026-12-08', 'Tuesday, December 8', '5:30', '5.2 km'), like('2026-12-01', 'Tuesday, December 1', '5:30', '4.5 km'), like('2026-11-10', 'Tuesday, November 10', '5:00', '5 km', true, true), 'a card'].concat(share('2026-11-10')),
    // one that none is like, at the goal's own pace; one with no distance
    [runKey('2026-12-01')]: ['Easy run', '[run]', '4.5 | km | tick | Tuesday, December 1', '[facts]', '24:45 time | 5:30 per km', '[goal]', 'Exactly at your goal pace'].concat(share('2026-12-01')),
    [runKey('2026-11-02')]: ['Long run', '[run]', '30:00 | - | tick | Monday, November 2'].concat(share('2026-11-02')),
    'weight:': null, 'else:': null, 'workout:': null, workout: null, 'workout:Rest': null, 'workout:Day7': null, 'workout:constructor': null, constructor: null, 'run:': null, 'run:1': null, 'run:1:2026-12-15': null, ['run:' + at('2026-12-15', 7) + ':2026-12-16']: null,
    'move:': null, 'move:2026-12-14': null, 'move:2026-12-17': null, 'move:2027-01-01': null, move: null, measured: null,
  },
  monday: {
    else: elsePage(W('Push', 'Push', ANY.Push, { tag: TODAYS }), W('Pull', 'Pull', ANY.Pull), W('Legs', 'Legs', ANY.Legs)),
    'workout:Push': ['Push day'].concat(PUSH, '[sets]', '16 sets, about 45 minutes', 'float: Start Push > act:start value:Push'),
    'move:2026-12-14': movePage('Push', '2026-12-14', 'Monday', [['2026-12-15', 'Tuesday', 'The run'], ['2026-12-16', 'Wednesday', 'Pull'], ['2026-12-17', 'Thursday'], ['2026-12-18', 'Friday', 'Legs'], ['2026-12-19', 'Saturday', 'Cycling'], ['2026-12-20', 'Sunday']]),
    'move:2026-12-15': movePage('the run', '2026-12-15', 'Tuesday', [['2026-12-14', 'Monday', 'Push'], ['2026-12-16', 'Wednesday', 'Pull'], ['2026-12-17', 'Thursday'], ['2026-12-18', 'Friday', 'Legs'], ['2026-12-19', 'Saturday', 'Cycling'], ['2026-12-20', 'Sunday']]),
    thisweek: ['Week 9 of 12', '[block]', 'Peak block'].concat(GO), readiness: null, 'move:2026-12-17': null,
    weighins: ['All weigh-ins', '[all]', bw(at('2026-12-13', 8), 'Sunday, December 13', '180 lb'), 'a card'], measured: null,
    kinds: ['All activities'].concat(kinds('Cardio', ['Cycling', 'outdoor.cycle'], ['Swimming', 'pool.swim'], ['Rowing', 'rower'], ['Hiking', 'hiking']), kinds('Sports', ['Pickleball', 'pickleball'], ['Tennis', 'tennis'], ['Basketball', 'basketball'], ['Soccer', 'soccer'], ['Golf', 'golf']),
      kinds('Training', ['CrossFit', 'cross.training'], ['Boxing', 'boxing'], ['Climbing', 'climbing'], ['Yoga', 'yoga'], ['Other', 'mixed.cardio']), '[tabs]', 'tabs | Choose the tabs of Log > open:tabs', 'a card'),
  },
  // Wednesday's, gone by, can only go to a day with nothing on it; today and Monday are done
  friday: { 'move:2026-12-16': movePage('Pull', '2026-12-16', 'Wednesday', [['2026-12-20', 'Sunday']]), 'move:2026-12-19': movePage('Cycling', '2026-12-19', 'Saturday', [['2026-12-20', 'Sunday']]), 'move:2026-12-18': null,
    else: elsePage(W('Push', 'Push', ANY.Push, { tick: true }), W('Pull', 'Pull', ANY.Pull), W('Legs', 'Legs', ANY.Legs, { tag: TODAYS, tick: true, none: true })), 'workout:Legs': ['Legs day'].concat(LEGS.slice(0, 1), 'Back Squat | Main lift | 265 lb | 3 sets: 8, 6, 4 at 225 to 265 lb | 250 lb \u00d7 8 last time | +up 15 lb' + lift('Back Squat'), LEGS.slice(2)) },
  // Pull left out: it goes nowhere and nothing comes to it
  'rest-clear': { 'move:2026-12-16': null, 'move:2026-12-18': movePage('Legs', '2026-12-18', 'Friday', [['2026-12-17', 'Thursday'], ['2026-12-19', 'Saturday', 'Cycling'], ['2026-12-20', 'Sunday']]) },
  'under-way': { 'move:2026-12-14': null, 'move:2026-12-19': movePage('Cycling', '2026-12-19', 'Saturday', [['2026-12-15', 'Tuesday', 'The run'], ['2026-12-16', 'Wednesday', 'Pull'], ['2026-12-17', 'Thursday'], ['2026-12-18', 'Friday', 'Legs'], ['2026-12-20', 'Sunday']]), notices: null,
    else: elsePage(W('Push', 'Push', ANY.Push, { tag: TODAYS, go: 'Resume > act:resume' }), W('Pull', 'Pull', ANY.Pull), W('Legs', 'Legs', ANY.Legs)), 'workout:Pull': ['Pull day'].concat(PULL, 'float: Start Pull > act:start value:Pull'),
    'workout:Push': ['Push day', '[since]', 'Started 18 minutes ago [Discard > act:discard]', '[list]', 'Bench Press | Main lift | 195 lb | 4 sets of 4 | done: All 4 sets done' + lift('Bench Press'), 'Overhead Press | - | 115 lb | 3 sets of 6 | next: 2 of 3 sets done' + lift('Overhead Press')].concat(PUSH.slice(3), 'float: Resume, 6 of 16 sets > act:resume') },
  watch: { else: elsePage(W('Push', 'Push', ANY.Push, { tag: TODAYS, go: 'Open it here > act:start value:Push' }), W('Pull', 'Pull', ANY.Pull), W('Legs', 'Legs', ANY.Legs)) },
  light: { thisweek: ['Week 9 of 12', '[block]', 'A lighter week'].concat(GO) },
  odd: { else: elsePage(W('Push', 'Chest + Back', 'Bench Press 100 kg and 1 more', { tag: TODAYS }), W('Legs2', 'Legs B', 'Leg Curl 27 kg'), W('Day6', 'Heavy <Singles>', 'Farmer Carry 32 kg'),
      W('Pull', 'Pull', 'Barbell Row 75 kg and 3 more, not in this week'), W('Legs', 'Legs', 'Back Squat 120 kg and 2 more, not in this week')), 'workout:Arms': null,
    'workout:Day6': ['Heavy <Singles>', '[list]', 'Farmer Carry | - | 32 kg | 4 sets of 40 m | First time', '[sets]', '4 sets, about 10 minutes', 'float: Start Heavy <Singles> > act:start value:Day6'],
    // a day without exercises can take one; one that nobody can read cannot
    'move:2026-12-19': movePage('Heavy <Singles>', '2026-12-19', 'Saturday', [['2026-12-14', 'Monday', 'Chest + Back'], ['2026-12-15', 'Tuesday', 'The run'], ['2026-12-16', 'Wednesday', 'Arms'], ['2026-12-18', 'Friday', 'Legs B'], ['2026-12-20', 'Sunday', 'The run']]),
    weighins: ['All weigh-ins', '[all]', bw(at('2026-12-13', 8), 'Sunday, December 13', '81.6 kg'), 'a card'] },
  before: { thisweek: ['Week 1 starts Monday', '[block]', 'Base block'].concat(GO) },
  'round-over': { thisweek: ['Programme done', '[block]', 'A lighter week'].concat(GO) },
  none: { else: null, thisweek: null, notices: null, 'workout:Push': null, 'move:2026-12-15': null },
  // two weigh-ins of one day, and the measurements as they were typed
  places: { weighins: ['All weigh-ins', '[all]', bw(at('2026-12-18', 8), 'Friday, December 18', '180.4 lb'), bw(at('2026-12-11', 8), 'Friday, December 11', '181 lb'), bw(at('2026-12-04', 8), 'Friday, December 4', '182 lb'), bw(at('2026-12-04', 6), 'Friday, December 4', '183 lb'), 'a card'],
    measured: ['All measurements', '[all]', ms(0, '2026-12-13', 'Sunday, December 13', 'Waist 33.5 in, chest 41 in, thighs 23 in'), ms(1, '2026-11-29', 'Sunday, November 29', 'Waist 34 in, chest 40.75 in, thighs 23 in'), ms(2, '2026-11-03', 'Tuesday, November 3', 'Hips 40 in'), 'a card'] },
};
const pageAt = (page, key) => page.evaluate((k) => { _fp.shown.log = true; const a = _lgRead('page', k); return a.ok ? a.page : a.error; }, key);
Object.keys(BEHIND).forEach((name) => serial('the pages behind it, ' + name, async () => {
  await using(name, async (app, page) => {
    const bad = [];
    for (const key of Object.keys(BEHIND[name])) {
      const want = BEHIND[name][key], p = await pageAt(page, key);
      if (want === null) { if (p !== 'stale') bad.push(key + ' is no page: ' + J(p).slice(0, 200)); continue; }
      if (!p.title) { bad.push(key + ' answers ' + p); continue; }
      if (p.key !== key || !!p.card !== /^move:/.test(key)) bad.push(key + ': its key and its card: ' + J([p.key, p.card]));
      bad.push(...differ(key, lines(p), want));
    }
    assert(!bad.length, bad.join('\n    '));
  });
}));
serial('every notice stands on its page; Progress\u2019 pages answer here too; what is asked for wrongly', async () => {
  await using('notices', async (app, page) => {
    const p = await pageAt(page, 'notices'), bad = p.title === 'For you' ? differ('notices', lines(p).slice(2), SAYS.notices) : [J(p)]; assert(!bad.length, bad.join('\n    '));
    const got = await page.evaluate(() => { _fp.shown.log = false; const off = _lgRead('page', 'kinds').error; _fp.shown.log = true;
      return [off, _lgRead('page').error, _lgRead('page', 7).error, _lgRead('pages', 'kinds').error, _lgRead('page', 'nothing').error,
        ['goals', 'week', 'weight', 'lift:Back Squat', 'day:2026-12-04'].filter((k) => _nativeJSON(_lgRead('page', k).page) !== _nativeJSON(_prgPage(k)))]; });
    assert(J(got) === J(['off', 'bad-args', 'bad-args', 'bad-args', 'stale', []]), J(got));
    // a page that throws says so and takes nothing with it
    assert(await page.evaluate(() => { const f = _sportGroups; _sportGroups = () => { throw new Error('x'); }; const a = _lgRead('page', 'kinds').error; _sportGroups = f; return a; }) === 'failed', 'a page that throws');
  });
});
serial('how ready somebody is, for a middling and a bad night, with one figure of it or none', async () => {
  const at82 = (o) => ({ seed: { kt_readiness: J(Object.assign({ date: '2026-12-18' }, o)) } });
  const READY = [
    [{ score: 60, zone: 'steady', parts: { sleep: 6.999, hrvDelta: 0, rhrDelta: 1 } }, ['Readiness', '[score]', '60 | of 100 | - | Steady', '[parts]', 'sleep | Sleep | - | 7 h', 'hrv | Heart rate variability | - | The same | as over your last 30 days', 'rhr | Resting heart rate | - | 1 % higher | than over your last 30 days', HOW, 'a card', '[do]', 'Train as planned, and leave more load for another day.']],
    [{ score: 59, zone: 'run it easy', parts: { hrvDelta: -31 } }, ['Readiness', '[score]', '59 | of 100 | - | Run it easy', '[parts]', 'hrv | Heart rate variability | - | 31 % lower | than over your last 30 days', HOW, 'a card', '[do]', 'Take about 10 % off your loads, or do an easier day.']],
    [{ score: 80, zone: 'primed' }, ['Readiness', '[score]', '80 | of 100 | - | Primed', '[do]', 'Train as planned.']], [{ score: 80, zone: 'primed', date: '2026-12-17' }, null]];
  for (const [r, want] of READY) await using('pages', async (app, page) => { const p = await pageAt(page, 'readiness'), bad = want ? (p.title ? differ('readiness', lines(p), want) : [J(p)]) : p === 'stale' ? [] : [J(p)]; assert(!bad.length, bad.join('\n    ')); }, at82(r));
});
serial('sixty weigh-ins and measurements at most, the newest day first whatever was typed when', async () => {
  const day = (n) => new Date(Date.UTC(2026, 11, 13 - n)).toISOString().slice(0, 10), many = (n) => Array.from({ length: n }, (x, i) => i);
  for (const n of [60, 61]) await using('monday', async (app, page) => {
    const w = (await pageAt(page, 'weighins')).blocks[0], m = (await pageAt(page, 'measured')).blocks[0], foot = n > 60 ? 'Older ones stay in your log.' : undefined;
    assert(w.rows.length === 60 && w.foot === foot && w.rows[0].title === 'Sunday, December 13' && w.rows[59].value === '159 lb', J([w.rows.length, w.foot, w.rows[0], w.rows[59]]));
    // typed in another order: the row names its place in the log
    assert(m.rows.length === 60 && m.foot === foot && m.rows[0].id === 'ms:' + (n - 1) && m.rows[0].title === 'Sunday, December 13' && m.rows[0].remove.act === 'delete:measure:' + (n - 1) + ':2026-12-13' && m.rows[1].id === 'ms:' + (n - 2), J([m.rows.length, m.foot, m.rows[0]]));
  }, { seed: { kt_bw: J(many(n).map((i) => ({ id: 1000 + i, date: day(i), weight: 100 + i }))), kt_measurements: J(many(n).reverse().map((i) => ({ date: day(i), waist: 30 }))) } });
});
// ── Its forms ── a line a field: id, kind, name, what stands in it, then what its kind knows. Nothing in them is a proposal
// nobody made: a planned distance, the last weigh-in, the minutes of last time.
const field = (f) => parts([f.id, f.kind, f.label, f.kind === 'moves' ? f.value.map((m) => [m.name, m.reps, m.load].join(' ')).join(', ') : f.value, [f.unit, f.keys, f.step && 'step ' + f.step + ' from ' + f.least + ' to ' + f.most, f.big && 'big', f.long && 'long', f.max && 'up to ' + f.max, f.words, f.names && f.names.length + ': ' + f.names.slice(0, 5).join(', '),
  f.options && f.options.map((o) => (o[0] === o[1] ? o[0] : o.join('=')) ).join(', '), f.none && 'or none', f.chips && 'chips', f.hint && 'hint: ' + f.hint, f.button, f.more && 'more'].filter(Boolean).join('; ')]) + goes(f.tap);
const form = (f) => [parts([f.title, f.save, f.live])].concat(f.fields.map(field));
const formAt = (page, key) => page.evaluate((k) => { _fp.shown.log = true; const a = _lgRead('form', k); return a.ok ? a.form : a.error; }, key);
const DATE = (d) => 'date | date | Date | ' + d + ' | up to ' + d + '; Today';
const runForm = (d, km, type, unit) => ['Log a run | Save run', 'km | number | Distance | ' + (km || '-') + ' | ' + (unit || 'km') + '; decimal; big; hint: 0', 'time | time | Time | - | big; hint: Minutes and seconds', 'feel | faces | How it felt | - | 5: Rough, Hard, Okay, Good, Great', DATE(d),
  'type | choice | Kind of run | ' + type + ' | easy=Easy, tempo=Tempo, long=Long, intervals=Intervals, race=Race', 'notes | text | Notes | - | long; hint: Route, weather, how it went', 'hr | number | Heart rate | - | per minute; number; more'];
const weightForm = (d, v, unit, live) => [parts(['Log my weight', 'Save weight', live]), 'weight | stepper | Weight | ' + (v || '-') + ' | ' + (unit === 'kg' ? 'kg; decimal; step 0.1 from 22.7 to 317.5' : 'lb; decimal; step 0.2 from 50 to 700'), DATE(d)];
const measureForm = (d, hints) => ['Log measurements | Save measurements'].concat(['Waist', 'Chest', 'Arms', 'Hips', 'Thighs'].map((n, i) => n.toLowerCase() + ' | number | ' + n + ' | - | in; decimal' + (hints[i] ? '; hint: ' + hints[i] : '')), DATE(d));
const sportForm = (d, type, minutes, options, fields, more) => ['Log an activity | Save activity', 'type | choice | What it was | ' + type + ' | ' + options + '; chips', 'minutes | stepper | Minutes | ' + (minutes || '-') + ' | minutes; number; step 5 from 1 to 600'].concat(fields, more || [], DATE(d), 'notes | text | Notes | - | long', 'fields | link | Change these fields | - | more > open:fields:' + type);
const EASY = ['f:intensity | number | Intensity | - | 1 to 10; number', 'f:calories | number | Calories | - | number'];
const RIDES = (u, v) => ['f:distance | number | Distance | - | ' + u + '; decimal', 'f:avgSpeed | number | Average speed | - | ' + v + '; decimal', 'f:avgHR | number | Average heart rate | - | bpm; number', 'f:elevation | number | Elevation | - | m; number', 'f:bikeType | choice | Type | - | Road, Indoor, Mountain, Gravel; or none'];
const SETS = ['f:setsWon | number | Sets won | - | number', 'f:setsLost | number | Sets lost | - | number'], VS = 'f:opponent | text | Opponent';
// the suggestions of the hour, then what was done, the newest first, then all the others
const IN_PLACES = 'Tennis, Yoga, Hiking, Cycling, CrossFit, Pickleball, Swimming, Basketball, Climbing, Soccer, Rowing, Boxing, Golf, Other';
const IN_MONDAY = 'Yoga, Hiking, Cycling, CrossFit, Pickleball, Swimming, Tennis, Basketball, Climbing, Soccer, Rowing, Boxing, Golf, Other';
const FORMS = {
  'run-day': { run: runForm('2026-12-15', '5', 'easy') },
  // today's is on the log: another one starts from nothing; tomorrow's is not today's
  friday: { run: runForm('2026-12-18', '', 'easy'), weight: weightForm('2026-12-18', '180', 'lb', 'The same as on Sunday') },
  'run-eve': { run: runForm('2026-12-14', '', 'easy'), weight: weightForm('2026-12-14', '180', 'lb', 'The same as yesterday') },
  places: { run: runForm('2026-12-18', '', 'easy'), weight: weightForm('2026-12-18', '180.4', 'lb', 'The same as earlier today'), measures: measureForm('2026-12-18', ['33.5', '41', '', '40', '23']),
    activity: sportForm('2026-12-18', 'Tennis', '60', IN_PLACES, SETS.concat(VS)), 'activity:Cycling': sportForm('2026-12-18', 'Cycling', '45', IN_PLACES, RIDES('km', 'km/h')), 'activity:Yoga': sportForm('2026-12-18', 'Yoga', '30', IN_PLACES, EASY), 'activity:Golf': sportForm('2026-12-18', 'Golf', '', IN_PLACES, EASY),
    'activity:Running': null, 'activity:': null, 'activity:constructor': null, 'run:1': null, weights: null, measures_: null },
  odd: { run: runForm('2026-12-14', '', 'easy', 'mi'), weight: weightForm('2026-12-14', '81.6', 'kg', 'The same as yesterday'), measures: measureForm('2026-12-14', []), activity: sportForm('2026-12-14', 'Yoga', '', IN_MONDAY, EASY), 'activity:Cycling': sportForm('2026-12-14', 'Cycling', '', IN_MONDAY, RIDES('mi', 'mph')) },
  'none-key': { run: runForm('2026-12-14', '', 'easy'), weight: weightForm('2026-12-14', '', 'lb'), 'activity:Cycling': sportForm('2026-12-14', 'Cycling', '', IN_MONDAY, RIDES('km', 'km/h'), ['describe | describe | Describe it | - | hint: An hour and a half, 40 km; Fill it in']),
    'activity:Pickleball': sportForm('2026-12-14', 'Pickleball', '', IN_MONDAY, SETS.concat('f:partner | text | Partner', VS), ['describe | describe | Describe it | - | hint: An hour, won 2 sets to 1; Fill it in']) },
};
Object.keys(FORMS).forEach((name) => serial('the forms, ' + name, async () => {
  await using(name, async (app, page) => {
    const bad = [];
    for (const key of Object.keys(FORMS[name])) {
      const want = FORMS[name][key], f = await formAt(page, key);
      if (want === null) { if (f !== 'stale') bad.push(key + ' is no form: ' + J(f).slice(0, 200)); } else if (!f.fields) bad.push(key + ' answers ' + f);
      else bad.push(...(f.key === key ? [] : ['its key: ' + f.key]), ...differ(key, form(f), want));
    }
    assert(!bad.length, bad.join('\n    '));
  });
}));
serial('the form of a planned run by its kind, of a workout by movements, and of fields somebody chose', async () => {
  const plan1 = (run) => ({ seed: { kt_routine: J(Object.assign(JSON.parse(STATES['run-day'].seed.kt_routine), (() => { const r = JSON.parse(STATES['run-day'].seed.kt_routine); r.weeks[8].runs = { Tue: run }; return { weeks: r.weeks }; })())) } });
  for (const [run1, km, type] of [[{ km: 12.5, type: 'Long run' }, '12.5', 'long'], [{ km: 0, type: 'tempo' }, '', 'tempo'], [{ km: 6, type: '4 x 800 m' }, '6', 'easy'], [{ distance: 10, type: 'race' }, '10', 'race']])
    await using('run-day', async (app, page) => { const bad = differ(run1.type, form(await formAt(page, 'run')), runForm('2026-12-15', km, type)); assert(!bad.length, bad.join('')); }, plan1(run1));
  for (const kg of [false, true]) await using('none-key', async (app, page) => {
    const f = await formAt(page, 'activity:CrossFit'), got = form(f), m = f.fields.filter((x) => x.id === 'moves')[0];
    assert(m.names[0] === 'Air Squat' && m.names.slice(-1)[0] === 'My Thruster' && m.names.length === 57 && !m.value.length && m.unit === (kg ? 'kg' : 'lb'), J(m).slice(0, 200));
    const bad = differ('CrossFit', got.filter((x) => !x.startsWith('moves')), sportForm('2026-12-14', 'CrossFit', '', IN_MONDAY, ['f:wodName | text | Workout name | - | hint: Fran', 'f:format | choice | Format | - | For Time, AMRAP, EMOM, Tabata, Strength, Chipper; or none', 'f:score | text | Score or time | - | hint: 5:23',
      'f:level | choice | Level | - | Rx, Scaled, Masters; or none', 'f:rounds | number | Rounds done | - | number'], ['describe | describe | Describe it | - | hint: Fran in 6:40, ' + (kg ? '35 kg' : '75 lb') + '; Fill it in'])); assert(!bad.length, bad.join(''));
    assert(got.findIndex((x) => x.startsWith('moves')) === got.findIndex((x) => x.startsWith('describe')) - 1, 'the movements follow its own fields');
  }, { seed: Object.assign({ kt_cf_moves: J(['My Thruster']) }, kg ? { kt_unit_w: 'kg' } : {}) });
  await using('monday', async (app, page) => {
    const got = form(await formAt(page, 'activity:Yoga')).slice(3, 6);
    assert(J(got) === J(['f:x1 | number | Room <heat> | - | \u00b0C; decimal', 'f:x2 | choice | Class | - | Flow, Yin; or none', DATE('2026-12-14')]), J(got));
  }, { seed: { kt_sport_fields: J({ Yoga: [{ id: 'x1', label: 'Room <heat>', type: 'number', unit: '\u00b0C' }, { id: 'x2', label: 'Class', type: 'select', opts: ['Flow', 'Yin', '', 'Flow'] }, { id: 'x3', label: 'Empty', type: 'select', opts: [] }] }) } });
});
serial('a log of an older day that stands first in the store is shown at its day, and is not what was done last', async () => {
  const st = STATES.places, had = JSON.parse(st.seed.kt_sports), of = (type) => had.filter((x) => x.type === type)[0];
  const late = (type, date, duration, id) => Object.assign({}, of(type), { id, date, duration, data: {} });
  await using('places', async (app, page) => {
    const m = await model(page), at1 = (id) => m.places.filter((p) => p.id === id)[0].pages[0].blocks, r = (id, b) => at1(id).filter((x) => x.id === b)[0].rows.map((x) => x.title + ' ' + (x.value || '-') + ' ' + x.sub);
    assert(J(r('plus', 'recent')) === J(['Yoga 30 min December 17', 'Cycling 45 min December 15, 22 km', 'Yoga - December 9, intensity 3 of 10', 'Tennis 60 min December 2, won 2 sets to 1', 'Cycling 80 min November 25']), J(r('plus', 'recent')));
    assert(J(r('sport:Cycling', 'recent')) === J(['Cycling 45 min December 15, 22 km', 'Cycling 80 min November 25', 'Cycling 90 min November 1']), J(r('sport:Cycling', 'recent')));
    assert(r('plus', 'ideas')[0] === 'Tennis - Last on December 2', J(r('plus', 'ideas')));
    const f = await formAt(page, 'activity:Cycling'); assert(f.fields[1].value === '45', J(f.fields[1]));
    assert(!m.places.filter((p) => p.id === 'run')[0].pages[0].blocks.some((x) => x.id === 'last'), 'the newest run before today is of this week: it stands there, not under Last run');
  }, { seed: { kt_sports: J([late('Tennis', '2026-11-22', 25, 6), late('Cycling', '2026-11-25', 80, 5)].concat(had)), kt_log_tabs: J(['Cycling', 'run']), kt_runs: J([Object.assign({}, JSON.parse(st.seed.kt_runs)[0], { id: 9, date: '2026-11-20' })].concat(JSON.parse(st.seed.kt_runs))) } });
  // with no run this week: the newest by its day, not the first in the store
  const old = (id, date) => Object.assign({}, JSON.parse(st.seed.kt_runs)[0], { id, date });
  await using('places', async (app, page) => {
    const last = (await model(page)).places.filter((p) => p.id === 'run')[0].pages[0].blocks.filter((x) => x.id === 'last')[0].rows[0].title; assert(last === 'Thursday, December 10', last);
  }, { seed: { kt_log_tabs: J(['Cycling', 'run']), kt_runs: J([old(9, '2026-11-20'), old(8, '2026-12-10')]) } });
});
serial('the line under the figures while they are typed', async () => {
  const LIVE = {
    'run-eve': { run: [[{ km: '5', time: '27:30' }, '5:30 per km, your goal pace'], [{ km: '5', time: '25:00' }, '5:00 per km, 30 s faster than your goal'], [{ km: '5,2', time: '28:30' }, '5:29 per km, 1 s faster than your goal'], [{ km: '5', time: '28' }, '5:36 per km, 6 s slower than your goal'],
      [{ km: '10', time: '1:05:00' }, '6:30 per km, 1:00 slower than your goal'], [{ km: '1', time: '29:00' }, '29:00 per km, 23:30 slower than your goal'], [{ km: '0.01', time: '28:30' }, ''], [{ km: '5', time: '' }, ''], [{ km: '', time: '25:00' }, ''], [{ km: '5', time: '2:75' }, ''], [{ km: '5', time: '0:45' }, ''], [{}, '']],
    weight: [[{ weight: '180' }, 'The same as yesterday'], [{ weight: '179.6' }, '0.4 lb less than yesterday'], [{ weight: '181' }, '1 lb more than yesterday'], [{ weight: '181', date: '2026-12-12' }, ''], [{ weight: '' }, ''], [{ weight: '49' }, ''], [{ weight: '1800' }, '']], measures: [[{ waist: '30' }, '']], 'activity:Yoga': [[{ minutes: '30' }, '']] },
    places: { weight: [[{ weight: '180', date: '2026-12-18' }, '0.4 lb less than earlier today'], [{ weight: '180', date: '2026-12-17' }, '1 lb less than on December 11'], [{ weight: '180', date: '2026-12-10' }, '2 lb less than on December 4']] },
    friday: { weight: [[{ weight: '179.8', date: '2026-12-18' }, '0.2 lb less than on Sunday']] },
    odd: { run: [[{ km: '3', time: '24:00' }, '8:00 per mi']], weight: [[{ weight: '81.2', date: '2026-12-14' }, '0.4 kg less than yesterday']] },
  };
  for (const name of Object.keys(LIVE)) await using(name, async (app, page) => {
    const bad = [];
    for (const key of Object.keys(LIVE[name])) for (const [fields, want] of LIVE[name][key]) { const got = await page.evaluate((a) => _lgLive(a.key, a.fields), { key, fields }); if (got !== want) bad.push(name + ' ' + key + ' ' + J(fields) + ': "' + got + '" not "' + want + '"'); }
    assert(!bad.length, bad.join('\n    '));
  });
});
serial('what a form refuses, the first thing wrong in its own order, and what it takes', async () => {
  const R = { km: '5', time: '27:30' }, S = { type: 'Tennis', minutes: '60' };
  const BAD = {
    run: [[R, null], [{}, 'km: How far was it?'], [{ km: '0', time: '27:30' }, 'km: How far was it?'], [{ km: 'far', time: '27:30' }, 'km: How far was it?'], [{ km: '400', time: '40:00:00' }, 'time: Type the time as minutes and seconds, like 28:30.'], [{ km: '400.1', time: '20:00:00' }, 'km: That is over 400 km. Check the distance.'],
      [{ km: '5' }, 'time: How long did it take?'], [{ km: '5', time: '0:00' }, 'time: Type the time as minutes and seconds, like 28:30.'], [{ km: '5', time: '27:75' }, 'time: Type the time as minutes and seconds, like 28:30.'], [{ km: '10', time: '15:00' }, null], [{ km: '10', time: '14:59' }, 'time: Nobody runs that fast. Check the distance and the time.'],
      [Object.assign({ hr: '29' }, R), 'hr: A heart rate is between 30 and 240. Leave it empty if you have none.'], [Object.assign({ hr: '30' }, R), null], [Object.assign({ hr: '240' }, R), null], [Object.assign({ hr: '241' }, R), 'hr: A heart rate is between 30 and 240. Leave it empty if you have none.'], [Object.assign({ hr: 'x' }, R), 'hr: A heart rate is between 30 and 240. Leave it empty if you have none.'],
      [Object.assign({ date: '2026-12-15', hr: '9' }, R), 'date: Pick today or an earlier day.'], [Object.assign({ date: '2026-12-14' }, R), null], [Object.assign({ date: 'soon' }, R), 'date: Which day was it?'], [Object.assign({ date: '' }, R), null]],
    weight: [[{ weight: '180' }, null], [{}, 'weight: What did you weigh?'], [{ weight: 'x' }, 'weight: What did you weigh?'], [{ weight: '49.9' }, 'weight: A body weight is between 50 and 700 lb.'], [{ weight: '50' }, null], [{ weight: '700' }, null], [{ weight: '700.1' }, 'weight: A body weight is between 50 and 700 lb.'], [{ weight: '180', date: '2027-01-01' }, 'date: Pick today or an earlier day.']],
    measures: [[{ hips: '40' }, null], [{}, 'waist: Measure one part at least.'], [{ waist: '0', arms: '' }, 'waist: Measure one part at least.'], [{ waist: '33', arms: 'big' }, 'arms: Type it in inches, like 33.5.'], [{ arms: '14,75', date: '2026-12-15' }, 'date: Pick today or an earlier day.']],
    activity: [[S, null], [{ minutes: '60' }, 'type: What was it?'], [{ type: 'Running', minutes: '60' }, 'type: What was it?'], [{ type: 'Yoga' }, 'minutes: How many minutes was it?'], [{ type: 'Yoga', minutes: '0' }, 'minutes: How many minutes was it?'], [{ type: 'Yoga', minutes: '1' }, null], [{ type: 'Yoga', minutes: '600' }, null], [{ type: 'Yoga', minutes: '601' }, 'minutes: That is over 600 minutes. Check it.'],
      [Object.assign({ 'f:setsWon': 'three' }, S), 'f:setsWon: Type a number.'], [Object.assign({ 'f:setsWon': '3', 'f:opponent': 'Sam' }, S), null], [Object.assign({ date: '2026-12-15' }, S), 'date: Pick today or an earlier day.']],
    'activity:Golf': [[{ minutes: '90' }, null]], 'run:1': [[R, undefined]],
  };
  const ask = (page, key, fields) => page.evaluate((a) => { const b = _lgBad(a.key, a.fields); return b ? b.field + ': ' + b.text : b; }, { key, fields });
  await using('monday', async (app, page) => {
    const bad = [];
    for (const key of Object.keys(BAD)) for (const [fields, want] of BAD[key]) { const got = await ask(page, key, fields); if (got !== want) bad.push(key + ' ' + J(fields) + ': ' + got + '\n  not ' + want); }
    // the words as the log keeps them: numbers in km, lb and inches, nothing that was not typed
    const vals = await page.evaluate((a) => [_lgVals('run', { km: '5,2', time: '2830', feel: '4', type: 'race', notes: ' Wind. ', hr: '151' }), _lgVals('run', { km: '3', time: '30' }), _lgVals('weight', { weight: '180.4', date: '2026-12-10' }), _lgVals('measures', { waist: '33,5', hips: '' }),
      _lgVals('activity:Tennis', { minutes: '60', 'f:setsWon': '2', 'f:opponent': ' Sam ', 'f:setsLost': '', notes: '' }), _lgVals('activity', { type: 'CrossFit', minutes: '12', 'f:wodName': 'Fran', moves: [{ name: 'Thruster', reps: '21', load: '75' }, { name: '', reps: '9', load: '' }] })]);
    const T = '2026-12-14', want = [{ km: 5.2, sec: 1710, time: '28:30', date: T, hr: 151, feel: 4, type: 'race', note: 'Wind.' }, { km: 3, sec: 1800, time: '30:00', date: T, feel: 0, type: 'easy', note: '' }, { lb: 180.4, date: '2026-12-10' }, { parts: { waist: 33.5 }, date: T },
      { type: 'Tennis', minutes: 60, data: { setsWon: 2, opponent: 'Sam' }, date: T, notes: '' }, { type: 'CrossFit', minutes: 12, data: { wodName: 'Fran', movements: [{ name: 'Thruster', reps: 21, weight: 75 }] }, date: T, notes: '' }];
    want.forEach((w, i) => { const sorted = (o) => J(Object.keys(o).sort().map((k) => [k, o[k]])); if (sorted(vals[i]) !== sorted(w)) bad.push('as the log keeps it: ' + J(vals[i]) + '\n  not ' + J(w)); });
    assert(!bad.length, bad.join('\n    '));
  });
  await using('odd', async (app, page) => {
    const bad = [];
    for (const [key, fields, want] of [['run', { km: '248', time: '20:00:00' }, null], ['run', { km: '249', time: '20:00:00' }, 'km: That is over 248.55 mi. Check the distance.'], ['weight', { weight: '22.7' }, null], ['weight', { weight: '22.6' }, 'weight: A body weight is between 22.7 and 317.5 kg.'], ['weight', { weight: '317.5' }, null], ['weight', { weight: '317.6' }, 'weight: A body weight is between 22.7 and 317.5 kg.']]) { const got = await ask(page, key, fields); if (got !== want) bad.push(key + ' ' + J(fields) + ': ' + got); }
    const v = await page.evaluate(() => [_lgVals('run', { km: '3', time: '24:00' }).km, _lgVals('weight', { weight: '81.6' }).lb, _lgVals('activity:Cycling', { minutes: '60', 'f:distance': '20', 'f:avgHR': '140' }).data]);
    if (J(v) !== J([4.83, 179.9, { distance: 32.19, avgHR: 140 }])) bad.push(J(v));
    const cut = await page.evaluate(() => [_lgVals('run', { km: '3', time: '24:00', hr: '151.6' }).hr, _lgVals('activity:Cycling', { minutes: '12.5' }).minutes, _lgVals('activity:Cycling', { minutes: '0.6' }).minutes]);
    if (J(cut) !== J([151, 12, 0])) bad.push('a figure with a point is cut as the web\u2019s form cuts it: ' + J(cut));
    assert(!bad.length, bad.join('\n    '));
  });
});
// The native Log beside the web's, Progress and the widget: lib/log-parity.js reads each figure from all of them and names what may differ.
serial('the native Log says what the web\u2019s, Progress and the widget say, figure by figure, in every state and the demo log, in both units; what differs is on the list, and all of the list happens', async () => {
  const may = {}, n = {}, add = (to, from) => Object.keys(from).forEach((k) => { to[k] = (to[k] || 0) + from[k]; });
  const beside = async (what, page) => {
    for (const kg of [false, true]) {
      const r = await page.evaluate((a) => { if (a.kg) { setUnitW('kg'); setUnitD('mi'); } return (0, eval)('(' + a.fn + ')')(); }, { kg, fn: String(parity) });
      assert(!r.bad.length, what + (kg ? ' in kg' : '') + ': ' + r.bad.join('\n    ')); add(may, r.may); add(n, r.n);
    }
  };
  for (const name of Object.keys(STATES)) await using(name, async (app, page) => beside(name, page));
  const logs = JSON.parse(STATES.places.seed.kt_sports);
  await using('places', async (app, page) => beside('out of order', page), { seed: { kt_sports: J([Object.assign({}, logs[0], { id: 5, date: '2026-11-25' })].concat(logs)) } });
  const app = await boot({ native: true, shell: 'tabs66' });
  try { await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 }); await beside('the demo log', app.page); } finally { await app.close(); }
  assert(Object.keys(may).every((k) => may[k] > 0), 'on the list and never met: ' + J(may));
  assert(n.strip > 300 && n.load > 80 && n.result > 40 && n.review > 25 && n.like > 10 && n.widget > 200 && n.week > 30 && n.form > 2000 && n.recent > 10 && n.streak > 10 && n.part > 5, 'compared: ' + J(n));
});
serial('the sum by which the page knows that the Log reads another thing', async () => {
  await using('places', async (app, page) => {
    const still = await page.evaluate(() => { const a = _lgSum(); _lgModel(1); getTodayActivity(); return a === _lgSum(); }); assert(still, 'nothing done, the same sum');
    const same = await page.evaluate(() => { const out = [], step = (name, fn) => { const a = _lgSum(); fn(); if (_lgSum() === a) out.push(name); };
      step('a part measured', () => lsSet('kt_measurements', [{ date: todayISO(), waist: 33 }].concat(getMeasurements())));
      step('the tabs chosen', () => lsSet('kt_log_tabs', ['run'])); step('another tab', () => { logSubTab = 'body'; });
      step('the coach put away', () => localStorage.setItem('kt_coach_card_off', todayISO())); step('a goal pace', () => setRunGoal('5:00'));
      step('a workout in Apple Health', () => { _hkPendingRun = { uuid: 'h', type: 'run', startDate: todayISO() + 'T07:00:00', distanceKm: 5, durationSec: 1500 }; });
      step('the milestone put away', () => { _lgMileOff = todayISO(); }); return out; });
    assert(!same.length, 'the sum stood still at: ' + same.join(', '));
    const at18 = await page.evaluate(() => _lgSum()); await app.page.clock.setFixedTime(new Date('2026-12-18T09:00:00'));
    assert(await page.evaluate(() => _lgSum()) !== at18, 'the suggestions of the morning are not the evening\u2019s');
  });
});

// ── What is saved ── log.save, the form's check and the Coach's filling in, over the native Log.
const FULL = 'There is no room left to save this. Export your data in Settings, then try again.';
const native = (name, fn, o) => using(name, async (app, page) => {
  await page.waitForFunction(() => _fp.shown.log && _fp.over.log.up, null, { timeout: 10000 });
  await page.evaluate(() => {
    window.__ask = (name, a) => FPScreens.call('log.' + name, a); window.__wait = (ms) => new Promise((r) => setTimeout(r, ms));
    window.__all = () => { const o = {}; Array.from({ length: localStorage.length }, (_, i) => localStorage.key(i)).filter((k) => /^kt_/.test(k) && !/^kt_(wch_log|err_log|last_open|coach_card_\d)/.test(k)).sort().forEach((k) => { o[k] = localStorage.getItem(k); }); return o; };
    window.__moved = (a, b) => Object.keys(Object.assign({}, a, b)).filter((k) => a[k] !== b[k]);
    window.__said = () => __fpShell.of('toast').map((t) => t.text + (t.style === 'ok' ? '' : ' (' + t.style + ')') + (t.undo ? ' [Undo]' : ''));
    window.__undo = async () => { const t = __fpShell.of('toast').filter((x) => x.undo).pop(), r = await FPScreens.call('toast.undo', { id: t.undo }); await __wait(30); return r; };
  });
  await fn(app, page);
}, Object.assign({ shell: 'tabs67' }, o || {}));
const save = (page, key, fields, nonce) => page.evaluate((a) => __ask('save', a), { key, fields, nonce: nonce || 'n1' });

// each log typed in a form, beside the web's own way to file it: [state, form, what is typed, the web's way, its store, the
// record by hand without its id, the toast]
const SAVES = [
  ['streak', 'run', { km: '20', time: '1:50:00', feel: '4', date: '2026-12-15', type: 'long', notes: ' Wind. ', hr: '151' },
    "switchLogSub('run'); openRunLog(); put('kt-rlog-dist', '20'); put('kt-rlog-time', '1:50:00'); put('kt-rlog-hr', '151'); put('kt-rlog-date', '2026-12-15'); put('kt-rlog-note', ' Wind. '); runLogPendingType = 'long'; runLogDraft.feel = 4; press('Save run')",
    'kt_runs', { distance: 20, time: '1:50:00', date: '2026-12-15', week: 9, note: 'Wind.', hr: 151, type: 'long', feel: 4 }, 'Run saved, 20 km in 1:50:00'],
  ['odd', 'run', { km: '3', time: '24:00', type: 'easy', feel: '' }, "switchLogSub('run'); openRunLog(); put('kt-rlog-dist', '3'); put('kt-rlog-time', '24:00'); press('Save run')",
    'kt_runs', { distance: 4.83, time: '24:00', date: '2026-12-14', week: 9, note: '', hr: 0, type: 'easy', feel: 0 }, 'Run saved, 3 mi in 24:00'],
  ['streak', 'weight', { weight: '181.2' }, "switchLogSub('body'); put('bwVal', '181.2'); press('Log')", 'kt_bw', { date: '2026-12-16', weight: 181.2 }, 'Weight saved, 181.2 lb'],
  ['odd', 'weight', { weight: '81.6', date: '2026-12-10' }, "switchLogSub('body'); put('bwVal', '81.6'); put('bwDate', '2026-12-10'); press('Log')", 'kt_bw', { date: '2026-12-10', weight: 179.9 }, 'Weight saved, 81.6 kg'],
  ['places', 'measures', { waist: '33.25', chest: '', hips: '39.5' }, "switchLogSub('body'); put('msWaist', '33.25'); put('msHips', '39.5'); press('Save Measurements')", 'kt_measurements', { date: '2026-12-18', waist: 33.25, hips: 39.5 }, 'Measurements saved'],
  ['places', 'activity:Cycling', { type: 'Cycling', minutes: '50', 'f:distance': '21.5', 'f:bikeType': 'Road', 'f:avgHR': '', notes: 'Flat.' },
    "switchLogSub('Cycling'); put('spDuration', '50'); put('sp_distance', '21.5'); put('sp_bikeType', 'Road'); put('spNotes', 'Flat.'); press('Log Cycling')",
    'kt_sports', { date: '2026-12-18', type: 'Cycling', duration: 50, data: { distance: 21.5, bikeType: 'Road' }, notes: 'Flat.' }, 'Cycling saved, 50 minutes'],
  ['streak', 'activity', { type: 'CrossFit', minutes: '12', 'f:wodName': 'Fran', moves: [{ name: 'Thruster', reps: '21', load: '75' }, { name: 'Pull-up', reps: '21', load: '' }], date: '2026-12-14' },
    "switchLogSub('sport'); pickSport('CrossFit'); sportLogDraft.duration = '12'; sportLogDraft.date = '2026-12-14'; sportLogDraft.f.wodName = 'Fran'; cfDraftMoves = [{ name: 'Thruster', reps: '21', weight: '75' }, { name: 'Pull-up', reps: '21', weight: '' }]; press('Save CrossFit')",
    'kt_sports', { date: '2026-12-14', type: 'CrossFit', duration: 12, data: { wodName: 'Fran', movements: [{ name: 'Thruster', reps: 21, weight: 75 }, { name: 'Pull-up', reps: 21 }] }, notes: '' }, 'CrossFit saved, 12 minutes'],
  ['odd', 'activity', { type: 'Other', minutes: '1' }, "switchLogSub('sport'); pickSport('Other'); sportLogDraft.duration = '1'; press('Save Other')", 'kt_sports', { date: '2026-12-14', type: 'Other', duration: 1, data: {}, notes: '' }, 'Activity saved, 1 minute'],
];
serial('a form of the native Log files what the web\u2019s own form files, to the byte, with a toast; Undo puts every byte back', async () => {
  for (const [name, key, fields, web, store, rec, said] of SAVES) {
    const what = name + ' ' + key, T = Date.parse(STATES[name].now) + 5000, freeze = (page) => page.evaluate((t) => { Date.now = () => t; }, T); let theirs;
    await using(name, async (app, page) => {
      await freeze(page);
      theirs = await page.evaluate(async (web) => {
        const all = () => { const o = {}; Array.from({ length: localStorage.length }, (_, i) => localStorage.key(i)).filter((k) => /^kt_/.test(k) && !/^kt_(wch_log|err_log|last_open|coach_card_\d)/.test(k)).sort().forEach((k) => { o[k] = localStorage.getItem(k); }); return o; };
        const put = (id, v) => { const e = document.getElementById(id); e.value = v; if (e.value !== v) throw new Error(id + ' does not take ' + v); }, press = (t) => { const b = [...document.querySelectorAll('#screen button')].filter((x) => x.textContent.trim().startsWith(t)); if (!b.length) throw new Error('no ' + t); b[0].click(); };
        const was = all(); (0, eval)('(function(put, press){' + web + '})')(put, press); await new Promise((r) => setTimeout(r, 60)); const now = all(), o = {}; Object.keys(now).forEach((k) => { if (was[k] !== now[k]) o[k] = now[k]; }); return o;
      }, web);
    });
    await native(name, async (app, page) => {
      await freeze(page);
      const r = await page.evaluate(async (a) => {
        const was = __all(), o = {}, n = __fpShell.of('toast').length; localStorage.setItem('kt_coach_card_2026-12-01', '{}');
        o.ans = await __ask('save', { key: a.key, fields: a.fields, nonce: 'n1' }); const at = __all(); await __wait(60); const now = __all();
        o.mine = {}; __moved(was, now).forEach((k) => { o.mine[k] = now[k]; }); o.once = __moved(at, now).filter((k) => k !== 'kt_milestones'); o.said = __said().slice(n); o.card = localStorage.getItem('kt_coach_card_2026-12-01') === null;
        o.rec = JSON.parse(now[a.store]).filter((x) => (JSON.parse(was[a.store] || '[]')).every((y) => JSON.stringify(x) !== JSON.stringify(y)));
        o.logs = [_histVersion, JSON.parse(__fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'log').pop()[1].json).logs];
        o.undo = await __undo(); o.back = __moved(was, __all()); return o;
      }, { key, fields, store });
      assert(J(r.ans) === '{"ok":true}' && J(r.said) === J([said + ' [Undo]']), what + ' says ' + J([r.ans, r.said]) + ', not ' + said);
      assert(r.rec.length === 1 && J(Object.assign({}, r.rec[0], { id: undefined })) === J(rec) && !!r.rec[0].id === (store !== 'kt_measurements'), what + ' files ' + J(r.rec) + '\n  not ' + J(rec));
      assert(J(r.mine) === J(theirs) && !r.once.length, what + ', beside the web: ' + J(Object.keys(r.mine)) + ' ' + J(r.mine).slice(0, 400) + '\n  not ' + J(Object.keys(theirs)) + ' ' + J(theirs).slice(0, 400));
      assert(r.card === /runs|sports/.test(store) && r.logs[0] === r.logs[1], what + ': the coach\u2019s card, the model after it: ' + J([r.card, r.logs]));
      assert(J(r.undo) === '{"ok":true}' && !r.back.length, what + ' taken back leaves other bytes in ' + J(r.back));
    });
  }
});
serial('a log is filed by one function a kind, which reads no element and answers null when it does not fit', async () => {
  await using('streak', async (app, page) => {
    const r = await page.evaluate(() => {
      Date.now = () => 1766000000000; const D = Document.prototype, was = [D.getElementById, D.querySelector, D.querySelectorAll], no = () => { throw new Error('an element was read'); };
      const add = () => [_runAdd({ km: 5.2, time: '28:30', date: '2026-12-15', note: 'x', type: 'easy' }), _bwAdd({ lb: 181, date: '2026-12-15' }), _measureAdd({ parts: { waist: 33 }, date: '2026-12-15' }), _sportAdd({ type: 'Yoga', minutes: 40, date: '2026-12-15', notes: '' })], o = {};
      D.getElementById = D.querySelector = D.querySelectorAll = no;
      try { o.recs = add(); o.twin = add().map((x) => x.id); } finally { D.getElementById = was[0]; D.querySelector = was[1]; D.querySelectorAll = was[2]; }
      const set = Storage.prototype.setItem, n = [getRuns(), getBodyWeights(), getMeasurements(), getSportLogs()].map((l) => l.length); Storage.prototype.setItem = () => { const e = new Error('full'); e.name = 'QuotaExceededError'; throw e; };
      try { o.full = add(); } finally { Storage.prototype.setItem = set; } o.same = J2([getRuns(), getBodyWeights(), getMeasurements(), getSportLogs()].map((l) => l.length)) === J2(n); return o;
      function J2(x) { return JSON.stringify(x); }
    });
    const id = 1766000000000, last = (n) => n;
    assert(J(r.recs) === J([{ id: r.recs[0].id, distance: 5.2, time: '28:30', date: '2026-12-15', week: 9, note: 'x', hr: 0, type: 'easy' }, { id: r.recs[1].id, date: '2026-12-15', weight: 181 }, { date: '2026-12-15', waist: 33 }, { id, date: '2026-12-15', type: 'Yoga', duration: 40, data: {}, notes: '' }]), 'the records: ' + J(r.recs));
    assert([0, 1, 3].every((i) => r.twin[i] > r.recs[i].id) && last(r.twin[2]) === undefined, 'in the same moment another id: ' + J(r.twin));
    assert(J(r.full) === '[null,null,null,null]' && r.same, 'storage full: ' + J([r.full, r.same]));
  });
});
serial('what log.save refuses: the first wrong field with its words, and nothing is written or said; the same press goes once it is right; one nonce files once, of the last twenty', async () => {
  await native('streak', async (app, page) => {
    const T = [['run', {}, 'km: How far was it?'], ['run', { km: '5', time: '2:75', hr: '9' }, 'time: Type the time as minutes and seconds, like 28:30.'], ['run', { km: '50', time: '20:00' }, 'time: Nobody runs that fast. Check the distance and the time.'], ['run', { km: '5', time: '27:30', date: '2026-12-17', hr: '9' }, 'date: Pick today or an earlier day.'],
      ['run', { km: '5', time: '27:30', hr: '9' }, 'hr: A heart rate is between 30 and 240. Leave it empty if you have none.'], ['weight', { weight: '18' }, 'weight: A body weight is between 50 and 700 lb.'], ['measures', { waist: '', arms: '0' }, 'waist: Measure one part at least.'], ['activity', { type: 'Yoga', minutes: '601' }, 'minutes: That is over 600 minutes. Check it.'],
      ['activity:Tennis', { minutes: '60', 'f:setsWon': 'two' }, 'f:setsWon: Type a number.']];
    const r = await page.evaluate(async (T) => {
      const was = __all(), n = __fpShell.of('toast').length, out = [];
      for (const t of T) { const a = await __ask('save', { key: t[0], fields: t[1], nonce: 'x' }); out.push(a.ok + ' ' + a.error + ' ' + a.field + ': ' + a.text); }
      await __wait(40); return { out, moved: __moved(was, __all()), said: __said().slice(n) };
    }, T);
    T.forEach((t, i) => assert(r.out[i] === 'false invalid ' + t[2], J(t) + ': ' + r.out[i])); assert(!r.moved.length && !r.said.length, 'written or said: ' + J([r.moved, r.said]));
    const q = await page.evaluate(async () => {
      const F = { km: '5', time: '27:30' }, n = () => getRuns().length, o = { n0: n() }, go = async (nonce, key) => (await __ask('save', { key: key || 'run', fields: key ? { weight: '180' } : F, nonce })).ok;
      o.a = [await go('x'), n(), await go('x'), n(), await go('x', 'weight'), getBodyWeights().length]; const two = await Promise.all([go('y'), go('y')]); o.b = [two, n()];
      for (let i = 0; i < 19; i++) await go('z' + i, 'weight'); o.c = [await go('y'), n(), await go('x'), n()]; await __wait(30); return o;
    });
    assert(J(q) === J({ n0: 1, a: [true, 2, true, 2, true, 1], b: [[true, true], 3], c: [true, 3, true, 4] }), 'by its nonce: ' + J(q));
    const bad = await page.evaluate(async () => { const o = []; for (const a of [{ key: 'run', fields: {}, nonce: '' }, { key: 'run', fields: [], nonce: 'q' }, { key: 'run', nonce: 'q' }, { fields: {}, nonce: 'q' }, { key: 'swim', fields: {}, nonce: 'q' }, { key: 'run:1', fields: {}, nonce: 'q' }]) o.push((await __ask('save', a)).error); await FPScreens.call('screens.off', { screen: 'log', why: 'policy' }); o.push((await __ask('save', { key: 'run', fields: { km: '5', time: '27:30' }, nonce: 'w' })).error); return o; });
    assert(J(bad) === J(['bad-args', 'bad-args', 'bad-args', 'bad-args', 'bad-args', 'bad-args', 'off']), 'asked wrongly: ' + J(bad));
  });
});
serial('saved after midnight: a day nobody chose is today\u2019s, one that was chosen stays; a phone with no room says so in the answer alone, and the same press goes once there is room', async () => {
  await native('streak', async (app, page) => {
    await page.evaluate(() => __ask('read', { what: 'form', key: 'run' })); await page.clock.setFixedTime(new Date('2026-12-17T00:20:00'));
    const r = await page.evaluate(async () => { const o = []; for (const [n, f] of [['a', { km: '5', time: '27:30' }], ['b', { km: '6', time: '33:00', date: '' }], ['c', { km: '7', time: '40:00', date: '2026-12-16' }]]) { await __ask('save', { key: 'run', fields: f, nonce: n }); } return getRuns().map((x) => x.distance + ' ' + x.date).slice(0, 3); });
    assert(J(r) === J(['6 2026-12-17', '5 2026-12-17', '7 2026-12-16']), 'the days: ' + J(r));
  });
  await native('streak', async (app, page) => {
    const r = await page.evaluate(async () => {
      const set = Storage.prototype.setItem, was = __all(), n = __fpShell.of('toast').length, a = { key: 'run', fields: { km: '5', time: '27:30' }, nonce: 'n' }, o = {};
      Storage.prototype.setItem = function (k, v) { if (k === 'kt_runs') { const e = new Error('full'); e.name = 'QuotaExceededError'; throw e; } return set.call(this, k, v); };
      o.full = await __ask('save', a); await __wait(40); o.moved = __moved(was, __all()); o.said = __said().slice(n); o.runs = getRuns().length; lsSet('kt_runs', [{ id: 1 }]); o.other = __said().slice(n); Storage.prototype.setItem = set;
      o.then = await __ask('save', a); o.now = getRuns().length; return o;
    });
    assert(J(r) === J({ full: { ok: false, error: 'failed', text: FULL }, moved: [], said: [], runs: 1, other: ['Couldn\'t save \u2014 storage full. Export your data. (err)'], then: { ok: true }, now: 2 }), 'no room: ' + J(r));
  });
});
serial('Undo of a save takes that log alone where another came since, and does nothing twice; a milestone waits until the Undo has gone, and goes with it', async () => {
  const LONG = { key: 'run', fields: { km: '20', time: '1:50:00' }, nonce: 'm' };
  await native('streak', async (app, page) => {
    const r = await page.evaluate(async (a) => {
      const o = {}, was = __all(); await __ask('save', a); await __wait(30); o.earned = JSON.parse(localStorage.getItem('kt_milestones'))['km-25']; _runAdd({ km: 3, time: '18:00', date: '2026-12-16', note: '', type: 'easy' });
      const t = __fpShell.of('toast').pop(); o.a = await __undo(); o.runs = getRuns().map((x) => x.distance); o.b = await FPScreens.call('toast.undo', { id: t.undo }); o.miles = localStorage.getItem('kt_milestones') === was.kt_milestones;
      const P = { waist: '33' }; await __ask('save', { key: 'measures', fields: P, nonce: 'p' }); await __wait(30); _measureAdd({ parts: { waist: 33 }, date: '2026-12-16' }); await __undo(); o.parts = getMeasurements(); return o;
    }, LONG);
    assert(J(r) === J({ earned: '2026-12-16', a: { ok: true }, runs: [3, 5], b: { ok: false, error: 'stale' }, miles: true, parts: [{ date: '2026-12-16', waist: 33 }] }), 'another since: ' + J(r));
  });
  for (const back of [false, true]) await native('streak', async (app, page) => {
    const r = await page.evaluate(async (a) => { const n = __fpShell.of('toast').length; await __ask('save', a.LONG); await __wait(1500); const at = __said().slice(n); if (a.back) await __undo(); await __wait(6500); return [at, __said().slice(n + 1), JSON.parse(localStorage.getItem('kt_milestones'))['km-25'] || '']; }, { LONG, back });
    assert(J(r) === J([['Run saved, 20 km in 1:50:00 [Undo]'], back ? [] : ['Milestone \u00b7 25 km run all-time (pr)'], back ? '' : '2026-12-16']), 'the milestone' + (back ? ' of a run taken back' : '') + ': ' + J(r));
  });
  // no room for the milestone alone: the run is in, and its toast and its Undo are not pushed away by the words of that
  await native('streak', async (app, page) => {
    const r = await page.evaluate(async (a) => {
      const set = Storage.prototype.setItem, was = __all(), n = __said().length; Storage.prototype.setItem = function (k, v) { if (k === 'kt_milestones') { const e = new Error('full'); e.name = 'QuotaExceededError'; throw e; } return set.call(this, k, v); };
      const ans = await __ask('save', a); await __wait(100); const said = __said().slice(n), back = await __undo(); Storage.prototype.setItem = set; return [ans.ok, said, back.ok, __moved(was, __all())];
    }, LONG);
    assert(J(r) === J([true, ['Run saved, 20 km in 1:50:00 [Undo]'], true, []]), 'no room for the milestone: ' + J(r));
  });
  // the first weigh-in ever, with no milestone looked at yet: nothing was stored, and nothing is again
  await native('streak', async (app, page) => {
    const r = await page.evaluate(async () => { ['kt_bw', 'kt_milestones'].forEach(lsDel); const was = __all(); await __ask('save', { key: 'weight', fields: { weight: '181' }, nonce: 'f' }); await __wait(30); const at = __moved(was, __all()); await __undo(); return [at, __moved(was, __all())]; });
    assert(J(r) === J([['kt_bw', 'kt_milestones'], []]), 'the first one ever: ' + J(r));
  });
  // the wait ends in the very moment Undo is pressed: its work is still on its way
  await native('streak', async (app, page) => {
    const r = await page.evaluate(async (a) => { let ended; _afterToast = (f) => { ended = f; }; await __ask('save', a); await __wait(30); const n = __fpShell.of('toast').length, u = __undo(); await 0; const open = Object.keys(_fp.undos).length; ended(); await u; await __wait(60); return [open, __said().slice(n)]; }, LONG);
    assert(J(r) === J([0, []]), 'the milestone as Undo is pressed: ' + J(r));
  });
});
serial('log.read check: the line under the figures as they are typed, and nothing is kept', async () => {
  await native('streak', async (app, page) => {
    const r = await page.evaluate(async () => { const was = __all(), o = [], ask = (key, fields) => __ask('read', { what: 'check', key, fields }); for (const [k, f] of [['run', { km: '5', time: '25:00' }], ['run', { km: '5' }], ['weight', { weight: '179.6' }], ['measures', { waist: '33' }], ['run'], ['swim', {}], ['run', ['5']]]) o.push(await ask(k, f)); o.push(__moved(was, __all())); return o; });
    assert(J(r) === J([{ ok: true, live: '5:00 per km, 30 s faster than your goal' }, { ok: true, live: '' }, { ok: true, live: '0.4 lb less than on Sunday' }, { ok: true, live: '' }, { ok: false, error: 'bad-args' }, { ok: false, error: 'stale' }, { ok: false, error: 'bad-args' }, []]), 'checked: ' + J(r));
  });
});
// The Coach's filling in: window.fetch stands for the API; __ai is what it answers.
const AI = `window.__calls = []; window.__ai = [200, '{}']; window.fetch = (url, o) => { if (!String(url).includes('anthropic')) return Promise.resolve(new Response('', { status: 404 })); const b = JSON.parse(o.body); if (!/Parse this/.test(b.messages[0].content)) return new Promise(() => {});
  window.__calls.push({ url: String(url), method: o.method, headers: o.headers, body: o.body }); const a = window.__ai; if (a === 'net') return Promise.reject(new TypeError('no connection')); if (a === 'never') return new Promise(() => {});
  return Promise.resolve(new Response(a[0] === 200 ? JSON.stringify({ content: [{ type: 'text', text: a[1] }] }) : a[1], { status: a[0], headers: { 'content-type': 'application/json' } })); };`;
const KEY = { seed: { kt_apikey: 'sk-ant-api03-test' }, init: AI };
serial('log.read fill: the request the web\u2019s own button sends, its answer field by field as the form takes it, nothing saved; one that is not to be had says why', async () => {
  const text = 'an hour of "tennis", won 2 to 1 against Sam'; let web;
  await using('streak', async (app, page) => {
    await page.evaluate(async (text) => { switchLogSub('sport'); lsSet('kt_log_tabs', ['Tennis']); switchLogSub('Tennis'); document.getElementById('spAIDesc').value = text; fillSportWithAI(); await new Promise((r) => setTimeout(r, 50)); }, text);
    web = await page.evaluate(() => __calls);
  }, KEY);
  await native('streak', async (app, page) => {
    const ask = (key, ai, o) => page.evaluate(async (a) => { __ai = a.ai; const was = __all(), n = __fpShell.of('toast').length, r = await __ask('read', Object.assign({ what: 'fill', key: a.key, text: a.text }, a.o)); await __wait(20); return [r, __moved(was, __all()).length + __fpShell.of('toast').length - n]; }, { key, ai, text, o: o || {} });
    let r = await ask('activity:Tennis', [200, '```json\n{"duration":60.4,"setsWon":2,"setsLost":"1","opponent":" Sam ","notes":"Close.","date":"2026-12-15","chess":4}\n```']);
    assert(J(r) === J([{ ok: true, fields: { minutes: '60', date: '2026-12-15', notes: 'Close.', 'f:setsWon': '2', 'f:setsLost': '1', 'f:opponent': 'Sam' } }, 0]), 'read: ' + J(r));
    const mine = await page.evaluate(() => __calls); assert(web.length === 1 && J(mine) === J(web), 'the request: ' + J(mine) + '\n  not ' + J(web));
    // what a field would not take is left out: a day ahead, a word for a number, a choice that is none
    r = await ask('activity', [200, '{"duration":"long","distance":"22 km","avgHR":-4,"bikeType":"Track","elevation":310,"date":"2026-12-24","notes":{"a":1}}'], { fields: { type: 'Cycling' } });
    assert(J(r) === J([{ ok: true, fields: { 'f:elevation': '310' } }, 0]), 'what does not fit: ' + J(r));
    r = await ask('activity:Cycling', [200, '{"bikeType":"Road","duration":700}']); assert(J(r) === J([{ ok: true, fields: { 'f:bikeType': 'Road' } }, 0]), 'a choice: ' + J(r));
    const no = (t) => J([{ ok: false, error: 'failed', text: t }, 0]), out = 'The AI is not answering. Try again, or fill it in yourself.';
    for (const [ai, want] of [[[401, '{}'], 'Your API key was refused. Check it in Settings.'], [[403, '{}'], 'Your API key was refused. Check it in Settings.'], [[529, '{}'], out], ['net', out], [[200, 'I cannot'], out], [[200, '{}'], 'Nothing found to fill in. Add a duration or a detail.'], [[200, 'null'], 'Nothing found to fill in. Add a duration or a detail.']]) { r = await ask('activity:Yoga', ai); assert(J(r) === no(want), J(ai) + ': ' + J(r)); }
    r = await ask('activity:Yoga', [200, '{}'], { text: '  ' }); assert(J(r) === no('Say in a few words what you did.'), 'no words: ' + J(r));
    r = await page.evaluate(async () => { const n = __calls.length, o = []; __ai = [200, '{"duration":30}']; const a = { what: 'fill', key: 'activity:Yoga', text: 'half an hour' }, two = await Promise.all([__ask('read', a), __ask('read', a)]); o.push(two.map((x) => x.fields.minutes), __calls.length - n); for (const b of [{ what: 'fill', key: 'run', text: 'x' }, { what: 'fill', key: 'activity:Chess', text: 'x' }, { what: 'fill', key: 'activity' }]) o.push((await __ask('read', b)).error); localStorage.removeItem('kt_apikey'); o.push((await __ask('read', a)).error, __calls.length - n); return o; });
    assert(J(r) === J([['30', '30'], 1, 'stale', 'stale', 'bad-args', 'stale', 1]), 'two presses are one request; no form, no words, no key: ' + J(r));
  }, KEY);
  await native('streak', async (app, page) => {
    const p = page.evaluate(() => { __ai = 'never'; const t = performance.now(); return __ask('read', { what: 'fill', key: 'activity:Yoga', text: 'an hour' }).then((r) => [r.error, r.text, Math.round((performance.now() - t) / 1000)]); });
    await page.waitForTimeout(100); await page.clock.runFor(36000); const r = await p;
    assert(r[0] === 'failed' && r[1] === 'The AI is not answering. Try again, or fill it in yourself.' && r[2] >= 35 && r[2] < 37, 'an answer that never comes: ' + J(r));
  }, KEY);
});

// ── What a tap does ── log.act beside the web's own button on another copy of the same log, the two clocks standing at
// one minute: the same bytes stored, the same sheet, question, tab and workout after it.
const QUIET_API = `window.fetch = (url) => (String(url).includes('anthropic') ? new Promise(() => {}) : Promise.resolve(new Response('', { status: 404 })));`;
const WEB = `(() => {
  window.__stored = () => { const o = {}; Array.from({ length: localStorage.length }, (_, i) => localStorage.key(i)).filter((k) => /^kt_/.test(k) && !/^kt_(wch_log|err_log|last_open|coach_card_\\d)/.test(k)).sort().forEach((k) => { o[k] = localStorage.getItem(k).replace(/"restoredAt":\\d+/, '"restoredAt":0'); }); return o; };   // when the boot found the open workout
  // what stands over the screen, what is asked, the tab, the chat, the workout
  window.__stands = () => ({ sheets: [...document.querySelectorAll('.kt-sheet-overlay,.kt-close-sheet,.ex-modal-bg,#nextRoundOverlay,#prog-modal,#starterOverlay')].filter((e) => e.id !== 'toast').map((e) => (/^_ktcs_/.test(e.id) ? '' : e.id)).filter(Boolean),
    how: document.getElementById('wf-view').style.display === 'block', tab: currentTab, setup: !!intakeMode, chat: currentTab === 'coach' && coachView, open: runnerOpen, lift: runnerSession ? runnerSession.dayName + ' ' + _runnerLoggedSets() : '' });
  const press = (root, t) => { const b = [...root.querySelectorAll('button')].filter((x) => x.textContent.trim().startsWith(t) || (x.getAttribute('aria-label') || '').startsWith(t)); if (!b.length) throw new Error('no ' + t + ' in ' + root.textContent.slice(0, 300)); b[0].click(); };
  window.__press = (t) => press(document.getElementById('screen'), t);
  window.__card = (id, t) => { const d = document.createElement('div'); d.innerHTML = _todayCard(_todayNotices().filter((n) => n.id === id)[0]).html; document.body.appendChild(d); try { press(d, t); } finally { d.remove(); } };
  window.__asked = () => __fpShell.of('confirm').map((c) => c.title).concat([...document.querySelectorAll('.kt-close-sheet-ttl')].map((e) => e.textContent));
})();`;
// [state, id, value, the web's way, what is said, the keys it changes (null: whatever the web's does), more]
const NOKEY = { seed: { kt_apikey: '' } }, UNDER = 'Pull is under way';
const dayPress = (day, id, t) => `switchTab('progress'); openCalDay('${day}'); [...document.querySelectorAll('.kt-cd-btn')].filter((b) => (b.getAttribute('onclick') || '').indexOf('(${id})') > 0 && b.textContent.trim() === '${t}')[0].click(); if (document.getElementById('calDayOverlay')) closeCalDay(); switchTab('log')`;
const ACTS = [
  // a workout's start asks what today's button asks
  ['monday', 'start', 'Push', "__press('START')", [], []],
  ['rest', 'start', 'Pull', "__press('MAKE-UP')", [], null],
  ['under-way', 'resume', undefined, 'openDeckRunner()', [], null],
  ['under-way', 'start', 'Push', 'startTodaySession()', [], null],
  ['under-way', 'start', 'Pull', "openDeckRunner('Pull')", [], [], { ask: 'Push is under way' }],
  ['under-way-rest', 'start', 'Pull', "openDeckRunner('Pull')", [], null],
  // today's own while another workout is open: that one is not opened in its place
  ['under-way-rest', 'start', 'Legs', "openDeckRunner('Legs')", [], [], { ask: UNDER, now: '2026-12-17T10:00:00', seed: { kt_routine: (r) => { r.weeks[8].weekPlan = ['Push', 'Run', 'Pull', 'Legs', 'Rest', 'Cycling', 'Rest']; } } }],
  ['under-way', 'discard', undefined, "_ktConfirm({title:'Discard workout?', onConfirm:_runnerDraftGone})", [], [], { ask: 'Discard workout?' }],
  // the days of the week
  ['rest', 'skip:2026-12-16:Pull', undefined, "__press('Skip it')", ['Pull from Wednesday is left out [Undo]'], ['kt_skips'], { undo: 1 }],
  ['before', 'startnow', undefined, "__press('Start week 1 today')", ['Week 1 started \u2014 today is on the card'], null],
  ['monday', 'move:2026-12-14', '2026-12-17', "openSwapModal(0); document.querySelectorAll('#swap-modal .ex-modal-sheet>button')[3].click()", ['Push moved to Thursday [Undo]'], ['kt_routine', 'kt_streak_days'], { undo: 1 }],
  ['monday', 'move:2026-12-15', '2026-12-19', "openSwapModal(1); document.querySelectorAll('#swap-modal .ex-modal-sheet>button')[5].click()", ['The run moved to Saturday [Undo]'], null, { undo: 1 }],
  ['friday', 'move:2026-12-16', '2026-12-20', "openSwapModal(2); document.querySelectorAll('#swap-modal .ex-modal-sheet>button')[6].click()", ['Pull moved to Sunday [Undo]'], null, { undo: 1 }],
  // the coach's note, Health, setup
  ['monday', 'coach.hide', undefined, 'dismissCoachCard()', [], ['kt_coach_card_off']],
  ['friday', 'coach.hide', undefined, 'dismissCoachCard()', [], ['kt_coach_card_off']],   // the page's own note of a day that is done
  ['places', 'health.connect', undefined, 'importFromHealth()', null, null, { seed: { kt_hk_last_sync: '' }, wait: 300 }],
  ['none-key', 'intake', undefined, "[...document.querySelectorAll('#screen .kt-cta')][0].click()", [], null],
  ['none-key', 'intake', undefined, "[...document.querySelectorAll('#screen .kt-cta')][0].click()", [], [], { ask: 'Start programme setup?', seed: { kt_coach_msgs: [{ role: 'user', content: 'Hello' }, { role: 'assistant', content: 'Hello.' }] } }],
  // what there is to say, by the button of its card
  ['friday', 'notice:missed.first', undefined, "openDeckRunner('Pull')", [], null],
  ['friday', 'notice:missed.quiet', undefined, "skipMissed('2026-12-16', 'Pull')", ['Pull from Wednesday is left out [Undo]'], ['kt_skips'], { undo: 1 }],
  ['back', 'notice:lapse.first', undefined, "__card('lapse', 'Back to')", ['Back on week 6'], null],
  ['back', 'notice:lapse.quiet', undefined, "__card('lapse', 'Stay on')", [], []],
  ['back', 'notice:health.first', undefined, 'logPendingHealthRun()', ['8 km run logged from Apple Health [Undo]'], null, { webUndo: 1 }],
  ['back', 'notice:health.quiet', undefined, 'dismissPendingHealthRun()', [], []],
  ['round-new', 'notice:intro.first', undefined, "__card('intro', 'See your days')", [], ['kt_round_intro']],
  ['round-new', 'notice:intro.quiet', undefined, "__card('intro', 'Got it')", [], ['kt_round_intro']],
  ['round-over', 'notice:ended.first', undefined, 'openNextRound()', [], []],
  ['round-over', 'notice:ended.quiet', undefined, 'snoozeNextRound()', [], ['kt_round_snooze']],
  ['round-last', 'notice:lastweek.first', undefined, 'openNextRound()', [], []],
  ['round-last', 'notice:lastweek.quiet', undefined, 'snoozeNextRound()', [], ['kt_round_snooze']],
  ['round-set', 'notice:roundset.first', undefined, 'openNextRound()', [], []],
  ['notices', 'notice:weekwrap.quiet', undefined, "__card('weekwrap', 'Dismiss')", [], ['kt_last_weekwrap']],
  ['notices', 'notice:review.first', undefined, "__card('review', 'Get review')", [], null],
  ['notices', 'notice:review.first', undefined, "__card('review', 'Get review')", [], ['kt_last_review_week'], NOKEY],
  ['notices', 'notice:review.quiet', undefined, "__card('review', 'Skip')", [], ['kt_last_review_week']],
  ['notices', 'notice:plateau.first', undefined, "__card('plateau', 'Fix it')", [], null],
  ['notices', 'notice:plateau.first', undefined, "__card('plateau', 'Fix it')", null, null, Object.assign({ webUndo: 1 }, NOKEY)],
  ['notices', 'notice:plateau.quiet', undefined, "__card('plateau', 'Skip')", [], ['kt_last_plateau_week']],
  ['notices', 'notice:recovery.first', undefined, "__card('recovery', 'Adjust')", [], null],
  ['notices', 'notice:recovery.quiet', undefined, "__card('recovery', 'Train anyway')", [], ['kt_readiness_adj_seen']],
  ['notices', 'notice:progression.first', undefined, "__card('progression', 'Apply')", [], null],
  ['notices', 'notice:progression.first', undefined, "__card('progression', 'Apply')", null, null, Object.assign({ webUndo: 1 }, NOKEY)],
  ['notices', 'notice:progression.quiet', undefined, "__card('progression', 'Skip')", [], ['kt_last_prog_week']],
  ['notices', 'notice:carry.first', undefined, "__card('carry', 'Carry it')", null, null, { webUndo: 1 }],
  ['notices', 'notice:carry.quiet', undefined, "__card('carry', 'Not now')", [], ['kt_carry_seen']],
  ['notices', 'notice:month.quiet', undefined, "__card('month', 'Skip')", [], ['kt_last_wrap']],
  ['notices-done', 'notice:debrief.quiet', undefined, "__card('debrief', 'Dismiss')", [], ['kt_debrief_seen']],
  ['notices-done', 'notice:milestone.quiet', undefined, '', [], []],
  // what is on Body's pages, and Progress' own acts
  ['places', 'delete:weight:' + at('2026-12-11', 8), undefined, "switchLogSub('body'); deleteBodyWeight(1)", ['Weight entry deleted [Undo]'], ['kt_bw'], { undo: 1 }],
  ['places', 'delete:measure:1:2026-11-29', undefined, "switchLogSub('body'); deleteMeasurement(1)", ['Measurement deleted [Undo]'], ['kt_measurements'], { undo: 1 }],
  ['friday', 'goal.bench', '230', 'setBenchGoal(230); render()', [], ['kt_bench_goal']],
  ['friday', 'goal.pace', '5:05', "setRunGoalTyped('5:05'); render()", [], ['kt_run_goal']],
  ['friday', 'week', '8', '_setWeek(8); render()', ['Programme moved to week 8 [Undo]'], null, { undo: 1 }],
  ['friday', 'delete:run:' + at('2026-12-15', 7) + ':2026-12-15', undefined, dayPress('2026-12-15', at('2026-12-15', 7), 'Delete'), ['Run deleted [Undo]'], ['kt_runs'], { undo: 1 }],
  ['friday', 'move:run:' + at('2026-12-15', 7) + ':2026-12-15', '2026-12-14', "switchTab('progress'); moveRun(" + at('2026-12-15', 7) + ", '2026-12-14', '2026-12-15'); switchTab('log')", ['Run moved to December 14 [Undo]'], ['kt_runs'], { undo: 1 }],
];
const seedOf = (name, o) => { const s = Object.assign({}, (o || {}).seed); Object.keys(s).forEach((k) => { if (typeof s[k] === 'function') { const v = JSON.parse(STATES[name].seed[k]); s[k](v); s[k] = v; } if (typeof s[k] !== 'string') s[k] = J(s[k]); }); return s; };
ACTS.forEach(([name, id, value, web, said, keys, more]) => serial('a tap, beside the web\u2019s own way: ' + name + ' ' + id + (value ? ' ' + value : '') + ((more || {}).ask ? ', asked' : '') + (more && more.seed === NOKEY.seed ? ', no key' : ''), async () => {
  const o = more || {}, T = Date.parse(STATES[name].now) + 5000, freeze = (page) => page.evaluate((t) => { Date.now = () => t; }, T), opts = { seed: seedOf(name, o), init: QUIET_API + WEB };
  const drop = (page) => page.evaluate(() => ['kt_apikey', 'kt_hk_last_sync'].forEach((k) => { if (localStorage.getItem(k) === '' || localStorage.getItem(k) === '""') lsDel(k); }));
  let theirs;
  const look = (page) => page.evaluate(async (a) => {
    const was = window.__was = __stored(), n = __fpShell.of('toast').length, at = __fpShell.calls.length;
    if (a.web != null) (0, eval)('(() => {' + a.web + '})')(); else { const press = async () => { const r = await FPScreens.call('log.act', { id: a.id, value: a.value }); return r.ok ? 'ok' : r.error; }; window.__ans = [await press()]; await new Promise((r) => setTimeout(r, 60)); window.__ans.push(await press()); }   // a finger that taps twice
    await new Promise((r) => setTimeout(r, a.wait || 120)); if (runnerOpen) await new Promise((r) => setTimeout(r, 900));   // its draft is written .8 s after
    const now = __stored(), o = { keys: {}, stands: __stands(), asked: __asked(), ans: window.__ans, sent: __fpShell.calls.slice(at).filter((c) => c[0] === 'model' && c[1].screen === 'log').filter((c, i, all) => i === all.length - 1 || !/"busy":true/.test(c[1].json)).length };   // the day's note is written anew after some, and is busy until then, as on the web
    Object.keys(Object.assign({}, was, now)).forEach((k) => { if (was[k] !== now[k]) o.keys[k] = now[k] === undefined ? null : now[k]; });
    o.said = __fpShell.of('toast').slice(n).map((t) => t.text + (t.style === 'ok' ? '' : ' (' + t.style + ')') + (t.undo ? ' [Undo]' : '')); return o;
  }, { web: page.__web, id, value, wait: o.wait });
  const back = (page, shell) => page.evaluate(async (shell) => {
    if (shell) await FPScreens.call('toast.undo', { id: __fpShell.of('toast').filter((x) => x.undo).pop().undo }); else _toastUndo();
    await new Promise((r) => setTimeout(r, 80)); const was = window.__was, now = __stored(), o = {}; Object.keys(Object.assign({}, was, now)).forEach((k) => { if (was[k] !== now[k]) o[k] = now[k] === undefined ? null : now[k]; }); return o;
  }, shell);
  let theirBack;
  await using(name, async (app, page) => { await drop(page); await page.evaluate(() => render()); await freeze(page); page.__web = web; theirs = await look(page); if (o.webUndo) theirBack = await back(page, false); }, opts);
  await native(name, async (app, page) => {
    await drop(page); await page.evaluate(async (all) => { render(); await __wait(60); if (all) await __ask('read', { what: 'page', key: 'notices' }); }, /^notice/.test(id)); await freeze(page); page.__web = null;
    const mine = await look(page);
    assert(mine.ans[0] === 'ok' && (mine.ans[1] === (/^(goal|week)/.test(id) ? 'ok' : 'busy') || /^(stale|off)$/.test(mine.ans[1])), 'answers ' + J(mine.ans));   // what is stored so already is ok and nothing
    assert(J(mine.keys) === J(theirs.keys), 'stores ' + J(mine.keys).slice(0, 700) + '\n  not ' + J(theirs.keys).slice(0, 700));
    if (keys) assert(J(Object.keys(mine.keys)) === J(keys), 'changes ' + J(Object.keys(mine.keys)));
    assert(J(mine.stands) === J(theirs.stands), 'then ' + J(mine.stands) + '\n  not ' + J(theirs.stands));
    assert(J(mine.asked) === J(o.ask ? [o.ask] : []) && J(theirs.asked) === J(mine.asked), 'asks ' + J([mine.asked, theirs.asked]));
    if (said) assert(J(mine.said) === J(said), 'says ' + J(mine.said)); else assert(mine.said.length, 'says nothing');
    if (mine.stands.tab === 'log' && !mine.stands.open) assert(mine.sent === 1, 'the model goes once after it: ' + mine.sent);
    if (o.undo) assert(J(await back(page, true)) === '{}', 'taken back: not the bytes from before');
    if (o.webUndo) { const b = await back(page, true); assert(J(b) === J(theirBack), 'taken back: ' + J(b).slice(0, 500) + '\n  not ' + J(theirBack).slice(0, 500)); }
  }, opts);
}));

const acts = (page, list, wait) => page.evaluate(async (a) => { const out = []; for (const x of a.list) { const n = __said().length, was = __all(), r = await __ask('act', { id: x[0], value: x[1] }); await __wait(a.wait || 40); out.push([x.join(' '), r.ok ? 'ok' : r.error, __said().slice(n).join(), __moved(was, __all()).join()]); } return out; }, { list, wait });
serial('what an act refuses, and what is so already: nothing is written; what the owner typed gets its words', async () => {
  const TYPED = 'A weight reads like 225 lb (err)', table = async (page, rows) => { const got = await acts(page, rows.map((r) => r[0])); rows.forEach((r, i) => assert(J(got[i].slice(1)) === J([r[1], r[2] || '', '']), J(r) + ' not ' + J(got[i]))); };
  await native('friday', (app, page) => table(page, [
    [['week', '9'], 'ok'], [['goal.pace', '5:30'], 'ok'], [['goal.bench', ''], 'ok'], [['move:run:' + at('2026-12-15', 7) + ':2026-12-15', '2026-12-15'], 'ok'],
    [['goal.bench', 'heavy'], 'invalid', TYPED], [['move:run:' + at('2026-12-15', 7) + ':2026-12-15', '2026-12-20'], 'invalid', 'Pick today or an earlier date (err)'],
    [['move:2026-12-16'], 'bad-args'], [['move:2026-12-16', 'Sunday'], 'bad-args'], [['week', 'next'], 'bad-args'], [['goal.bench'], 'bad-args'], [[''], 'stale'],
    // a day done or gone by takes nothing, a day with nothing gives nothing, a week that is not this one has none
    ...['2026-12-14', '2026-12-17', '2026-12-18', '2026-12-16', '2026-12-23'].map((d) => [['move:2026-12-16', d], 'stale']), [['move:2026-12-20', '2026-12-16'], 'stale'], [['move:2026-12-23', '2026-12-20'], 'stale'],
    [['skip:2026-12-14:Push'], 'stale'], [['skip:2026-12-16:Legs'], 'stale'], [['skip:2026-12-16'], 'stale'], [['start'], 'stale'], [['start', 'Rest'], 'stale'], [['start', 'Legs'], 'stale'], [['resume'], 'stale'], [['discard'], 'stale'], [['startnow'], 'stale'],
    [['intake'], 'stale'], [['delete:weight:7'], 'stale'], [['delete:measure:0:2026-12-13'], 'stale'], [['delete:run:7:2026-12-15'], 'stale'], [['notice:month.quiet'], 'stale'], [['notice:debrief.first'], 'stale'], [['notice:toString.first'], 'stale'], [['notice:missed.later'], 'stale'], [['nothing'], 'stale'],
  ]));
  await native('places', (app, page) => table(page, [[['health.connect'], 'stale'], [['delete:measure:1:2026-12-13'], 'stale'], [['delete:measure:9:2026-12-13'], 'stale'], [['delete:measure:-1:2026-12-13'], 'stale']]));
  await native('before-sunday', (app, page) => table(page, [[['startnow'], 'stale'], [['week', '2'], 'stale']]));
  await native('round-set', (app, page) => table(page, [[['notice:roundset.quiet'], 'stale']]));
  await native('none', (app, page) => table(page, [[['intake'], 'stale'], [['coach.hide'], 'stale'], [['start', 'Push'], 'stale']]));
  await native('friday', async (app, page) => {
    const r = await page.evaluate(async (run) => {
      const o = [], go = async (id, value) => { const x = await __ask('act', { id, value }); await __wait(40); o.push(x.ok ? 'ok' : x.error); };
      for (const a of [{}, { id: 7 }, { id: 'week', value: 8 }, { id: 'week', value: ['8'] }]) { const x = await __ask('act', a); o.push(x.error); }
      // on another tab only a goal typed still lands; under an open workout nothing of the list is there
      switchTab('progress'); await __wait(40); await go('delete:' + run); await go('goal.bench', '240'); o.push(getBenchGoal());
      switchTab('log'); await __wait(40); openDeckRunner('Pull'); await __wait(120); await go('week', '8'); await go('goal.squat', '330'); o.push(getSquatGoal(), currentWeek);
      await FPScreens.call('screens.off', { screen: 'log', why: 'policy' }); await go('week', '8'); return o;
    }, 'run:' + at('2026-12-15', 7) + ':2026-12-15');
    assert(J(r.slice(0, 10)) === J(['bad-args', 'bad-args', 'bad-args', 'bad-args', 'stale', 'ok', 240, 'off', 'off', 0]), J(r)); assert(r[10] === 9 && r.pop() === 'off', J(r));
  });
});
serial('the same press twice, one thing: at once and while the first one\u2019s work still lies under the finger; later it is another press', async () => {
  const TWO = J([{ date: '2026-12-13', waist: 33 }, { date: '2026-12-13', waist: 34 }, { date: '2026-11-29', waist: 35 }]);
  await native('monday', async (app, page) => {
    const r = await page.evaluate(async () => {
      const o = {}, press = async (id, value) => { const x = await __ask('act', { id, value }); return x.ok ? 'ok' : x.error; }, plan = () => getWeekPlanForWeek(9).map((p) => p.type).join(' ');
      o.parts = [await press('delete:measure:0:2026-12-13'), await press('delete:measure:0:2026-12-13')]; await __wait(60); o.parts.push(await press('delete:measure:0:2026-12-13'), getMeasurements().length);
      // 0.46 s on, the one that moved up reads the same and lies under the finger: it waits until it has stood (0.9 s)
      await __wait(400); o.parts.push(await press('delete:measure:0:2026-12-13')); await __wait(30); o.parts.push(getMeasurements().length);
      await __wait(600); o.parts.push(await press('delete:measure:0:2026-12-13')); await __wait(30); o.parts.push(getMeasurements().length);
      // the two days change places, and would again
      o.swap = [await press('move:2026-12-14', '2026-12-15')]; await __wait(100); o.swap.push(await press('move:2026-12-14', '2026-12-15'), plan()); await __wait(400); o.swap.push(await press('move:2026-12-14', '2026-12-15')); await __wait(30); o.swap.push(plan());
      // another value is another press, so is another id
      o.week = [await press('week', '8')]; await __wait(20); o.week.push(await press('week', '7')); await __wait(20); o.week.push(currentWeek, await press('goal.bench', '230'), await press('goal.squat', '330')); await __wait(20); o.week.push(getBenchGoal(), getSquatGoal());
      return o;
    });
    assert(J(r) === J({ parts: ['ok', 'busy', 'busy', 2, 'busy', 2, 'ok', 1], swap: ['ok', 'busy', 'Run Push Pull Rest Legs Cycling Rest', 'ok', 'Push Run Pull Rest Legs Cycling Rest'], week: ['ok', 'ok', 7, 'ok', 'ok', 230, 330] }), J(r));
  }, { seed: { kt_measurements: TWO } });
  // Health is asked for once, however long it takes
  await native('places', async (app, page) => {
    const r = await page.evaluate(async () => { let done, n = 0; importFromHealth = () => { n++; return new Promise((r) => { done = r; }); }; lsDel('kt_hk_last_sync'); render(); const press = async () => { const x = await __ask('act', { id: 'health.connect' }); return x.ok ? 'ok' : x.error; };
      const o = [await press()]; await __wait(500); o.push(await press()); done(); await __wait(500); o.push(await press()); await __wait(20); return o.concat(n); });
    assert(J(r) === J(['ok', 'busy', 'ok', 2]), 'Health: ' + J(r));
  });
});
serial('a row taken away puts the next one under the finger: one more of its kind waits until that has stood, and is a press of its own after', async () => {
  // In the app, 27 Dec 2026: the second of two taps 0.45 to 0.8 s apart on one spot deleted the weigh-in that had moved up (the
  // shell holds another press off only until the change is 0.35 s old), and in Lime put the next notice away unseen.
  // The waits are counted from a moment after the first press' work: 'a press of its own' never comes early on a slow machine.
  await native('places', async (app, page) => {
    const r = await page.evaluate(async () => {
      const t = todayISO(), o = {}, press = async (id) => { const x = await __ask('act', { id }); return x.ok ? 'ok' : x.error; }, ids = () => getBodyWeights().map((e) => e.id);
      // which presses rest a kind, and which: what the day asks is one, a log's delete none (its question stands in front of it)
      o.kin = typeof _lgKin !== 'function' ? 'no kinds' : ['notice:review.quiet', 'notice:missed.first', 'skip:2026-12-16:Pull', 'delete:weight:9000', 'delete:measure:0:2026-12-13', 'delete:run:5:2026-12-14', 'delete:session:5:2026-12-14', 'delete:sport:5:2026-12-14',
        'move:2026-12-14', 'move:run:5:2026-12-14', 'coach.hide', 'start', 'resume', 'week', 'goal.bench', 'notice:review', 'notices', 'share:week', 'share:month', 'share:workout'].map(_lgKin);
      lsSet('kt_bw', [0, 1, 2, 3].map((i) => ({ id: 9000 + i, date: addDays(t, -i), weight: 180 + i })));
      lsSet('kt_measurements', [0, 1].map((i) => ({ date: addDays(t, -i * 7), waist: 34 - i }))); render(); await __wait(60);
      o.bw = [await press('delete:weight:9000')]; await __wait(60);
      // a measurement is another list on another page: it goes at once
      o.other = [await press('delete:measure:0:' + getMeasurements()[0].date)]; await __wait(40); o.other.push(getMeasurements().length);
      // 0.6 s on, the weigh-in that moved up waits
      await __wait(540); o.bw.push(await press('delete:weight:9001'), ids());
      // 0.9 s after the first one went it has stood: a tap on it counts, though one on it was refused 0.32 s ago
      await __wait(320); o.bw.push(await press('delete:weight:9001')); await __wait(60); o.bw.push(ids());
      return o;
    });
    assert(J(r) === J({ kin: ['ask', 'ask', 'ask', 'delete:weight', 'delete:measure', '', '', '', '', '', '', '', '', '', '', '', '', 'ask', 'ask', ''],
      bw: ['ok', 'busy', [9001, 9002, 9003], 'ok', [9002, 9003]], other: ['ok', 1] }), 'weigh-ins: ' + J(r));
  });
  // the row went and its work then broke (its toast): the list has moved all the same, so the kind rests
  await native('places', async (app, page) => {
    const r = await page.evaluate(async () => {
      const press = async (id) => { const x = await __ask('act', { id }); return x.ok ? 'ok' : x.error; }, ids = getBodyWeights().map((e) => e.id), toast = showUndoToast;
      showUndoToast = () => { showUndoToast = toast; throw new Error('x'); };
      const o = [await press('delete:weight:' + ids[0])]; await __wait(60); o.push(showUndoToast === toast, getBodyWeights().length, await press('delete:weight:' + ids[1])); await __wait(60); o.push(getBodyWeights().length);
      return o;
    });
    assert(J(r) === J(['ok', true, 3, 'busy', 3]), 'a work that broke: ' + J(r));
  });
  // how long, on a clock that stands still (no machine is too slow or too fast for it): 899 ms after the first one's work
  // the next row waits, at 900 ms it counts, and the press refused a millisecond before is no first press of two
  await native('places', async (app, page) => {
    const r = await page.evaluate(async () => {
      const press = async (id) => { const x = await __ask('act', { id }); return x.ok ? 'ok' : x.error; }, ids = getBodyWeights().map((e) => e.id);
      const own = Object.prototype.hasOwnProperty.call(performance, 'now'), was = performance.now;
      const o = [await press('delete:weight:' + ids[0])]; await __wait(60);
      const at = typeof _lgWent === 'object' ? _lgWent['delete:weight'] : NaN;
      try {
        performance.now = () => at + 899; o.push(await press('delete:weight:' + ids[1]));
        performance.now = () => at + 900; o.push(await press('delete:weight:' + ids[1]));
      } finally { if (own) performance.now = was; else delete performance.now; }
      await __wait(60); o.push(getBodyWeights().length, at > 0);
      return o;
    });
    assert(J(r) === J(['ok', 'busy', 'ok', 2, true]), 'the rest to the millisecond: ' + J(r));
  });
});
serial('a notice put away puts the next one under the finger: its buttons wait until it has stood, then they count', async () => {
  // the week's wrap put away, and the look back at the week that takes its place
  await native('monday', async (app, page) => {
    const r = await page.evaluate(async () => {
      const press = async (id) => { const x = await __ask('act', { id }); return x.ok ? 'ok' : x.error; }, up = () => _lgSaying().map((n) => n.id).join(' '), seen = () => localStorage.getItem('kt_last_review_week');
      await __ask('read', { what: 'page', key: 'notices' });
      const was = seen(), o = [up(), await press('notice:weekwrap.quiet')]; await __wait(60);
      // half a second on, neither of its buttons counts
      await __wait(440); o.push(await press('notice:review.quiet'), await press('notice:review.first')); await __wait(40); o.push(up(), seen() === was);
      await __wait(420); await __ask('read', { what: 'page', key: 'notices' }); o.push(await press('notice:review.quiet')); await __wait(60); o.push(up(), seen() === was);
      return o;
    });
    assert(J(r) === J(['weekwrap review carry', 'ok', 'busy', 'busy', 'review carry', true, 'ok', 'carry', false]), 'notices: ' + J(r));
  });
});
serial('a workout left out on a rest day puts the next open one under the finger: that one waits until it has stood', async () => {
  // Thursday, a rest day, with Monday's and Wednesday's workouts open: the line that asks stands in one place and names one of them
  await native('rest', async (app, page) => {
    const r = await page.evaluate(async () => {
      const press = async (id) => { const x = await __ask('act', { id }); return x.ok ? 'ok' : x.error; }, open = () => { const m = _missedThisWeek(); return m ? m.date + ' ' + m.type : ''; }, out = () => getSkips().map((s) => s.type).join(' ');
      lsSet('kt_sessions', getSessions().filter((s) => s.date !== '2026-12-14')); render(); await __wait(60);
      const o = [open(), await press('skip:2026-12-16:Pull')]; await __wait(60);
      await __wait(440); o.push(open(), await press('skip:2026-12-14:Push'), out());
      await __wait(460); o.push(await press('skip:2026-12-14:Push')); await __wait(60); o.push(out(), open());
      return o;
    });
    assert(J(r) === J(['2026-12-16 Pull', 'ok', '2026-12-14 Push', 'busy', 'Pull', 'ok', 'Push Pull', '']), 'left out: ' + J(r));   // the newest skip is kept first
  });
});
serial('a notice\u2019s Share is its button too: it waits while another notice\u2019s answer has just moved the list, and what it brings waits after it', async () => {
  // Share stands where a notice's first button stands, and it answers its notice for good (the week's wrap, the month): the
  // second of two slow taps on a notice's button must not draw the picture of the next one unseen, nor the tap after a
  // Share answer the notice that took its place before the share sheet is up
  const opts = { init: QUIET_API + WEB + `window.__until = async (f) => { for (let i = 0; i < 300 && !f(); i++) await new Promise((r) => setTimeout(r, 20)); return f(); };` }, id = String(JSON.parse(STATES.notices.seed.kt_sessions)[0].id);
  await native('notices', async (app, page) => {
    const r = await page.evaluate(async (id) => {
      const press = async (pid) => { const x = await __ask('act', { id: pid }); return x.ok ? 'ok' : x.error; }, share = async (what, key) => { const x = await __ask('share', { what, key }); return x.ok ? 'ok' : x.error; };
      const up = () => _lgSaying().map((n) => n.id).join(' '), wraps = () => [localStorage.getItem('kt_last_weekwrap'), localStorage.getItem('kt_last_wrap')].join(' ');
      const pic = () => JSON.parse(__fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'log').pop()[1].json).picture, drawn = () => (pic() || {}).state === 'ready';
      await __ask('read', { what: 'page', key: 'notices' });
      const was = wraps(), o = { up: up() };
      // a notice answered: half a second on, neither picture is drawn and neither notice is answered
      o.after = [await press('notice:recovery.quiet')]; await __wait(60);
      await __wait(440); o.after.push(await share('week', '2026-11-30'), await share('month', '2026-11')); await __wait(40); o.after.push(wraps() === was, pic() || null);
      // once the list has stood, Share is a tap of its own
      await __wait(420); o.then = [await share('week', '2026-11-30'), await __until(drawn), wraps() === was];
      // its picture is there and its notice gone: the buttons of the one that took its place wait in their turn
      o.then.push(await press('notice:review.quiet'), await press('notice:review.first'), up());
      await __wait(950); o.then.push(await press('notice:review.quiet')); await __wait(60); o.then.push(up());
      // a workout's picture is no notice's: it never waits
      o.workout = [await share('workout', id), await __until(() => drawn() && pic().what === 'workout')];
      // and nothing waits after one: with the notices' own rest over, a notice's button pressed right after a workout's picture is a tap of its own
      await __wait(950); const n0 = __fpShell.calls.length;
      o.workout.push(await share('workout', id), await __until(() => __fpShell.calls.slice(n0).some((c) => c[0] === 'model' && c[1].screen === 'log' && (JSON.parse(c[1].json).picture || {}).state === 'ready')), await press('notice:plateau.quiet')); await __wait(60); o.workout.push(up());
      return o;
    }, id);
    assert(J(r) === J({ up: 'weekwrap review plateau recovery progression carry month', after: ['ok', 'busy', 'busy', true, null],
      then: ['ok', true, false, 'busy', 'busy', 'review plateau progression carry month', 'ok', 'plateau progression carry month'], workout: ['ok', true, 'ok', true, 'ok', 'progression carry month'] }), 'a notice\u2019s Share: ' + J(r));
  }, opts);
});
serial('a button of a notice that says something else by now does nothing; the Log is told, and the same press then goes', async () => {
  await native('back', async (app, page) => {
    const r = await page.evaluate(async () => {
      const o = {}, press = async (id) => { const x = await __ask('act', { id }); await __wait(30); return x.ok ? 'ok' : x.error; }, models = () => __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'log').length;
      // Health's has not been on the glass yet, the page of all of them not opened; another workout comes in its place
      o.unseen = await press('notice:health.first'); await __ask('read', { what: 'page', key: 'notices' });
      _hkPendingRun = Object.assign({}, _hkPendingRun, { uuid: 'h2', distanceKm: 9 }); o.other = await press('notice:health.first'); o.runs = getRuns().length;
      lapsePending.to = 8; const n = models(); o.lapse = await press('notice:lapse.first'); await __wait(200); o.told = models() - n; await __wait(200); o.then = await press('notice:lapse.first'); o.week = currentWeek; return o;
    });
    assert(J(r) === J({ unseen: 'stale', other: 'stale', runs: 0, lapse: 'stale', told: 1, then: 'ok', week: 6 }), J(r));
  });
  // Run says what Health has too, with no workout planned at all
  await native('none', async (app, page) => {
    const r = await page.evaluate(async () => { switchLogSub('run'); _hkPendingRun = { uuid: 'h1', type: 'run', startDate: '2026-12-12T09:00:00', distanceKm: 8, durationSec: 2650, avgHr: 151 }; render(); await __wait(60); const x = await __ask('act', { id: 'notice:health.first' }); await __wait(40); return [x.ok, getRuns().map((r) => r.distance)]; });
    assert(J(r) === J([true, [8]]), J(r));
  });
  // Sunday's week in numbers, answered on Monday: next Sunday's still comes
  await native('notices', async (app, page) => {
    const r = await page.evaluate(async () => { const x = await __ask('act', { id: 'notice:weekwrap.quiet' }); await __wait(30); return [x.ok, lsGet('kt_last_weekwrap')]; });
    assert(J(r) === J([true, '2026-11-30']), 'the week answered: ' + J(r));
  });
});
serial('after midnight a press of yesterday\u2019s screen does what is so today or nothing', async () => {
  const night = (app, day) => app.page.clock.setFixedTime(new Date(day + 'T00:10:00'));
  await native('monday', async (app, page) => {
    await night(app, '2026-12-15'); const got = await acts(page, [['move:2026-12-15', '2026-12-14'], ['move:2026-12-14', '2026-12-15'], ['notice:weekwrap.quiet'], ['start', 'Push']], 150);
    assert(J(got.map((x) => x[1])) === J(['stale', 'stale', 'stale', 'ok']), J(got));
    const r = await page.evaluate(() => [runnerOpen, runnerSession.dayName, !!document.getElementById('sessionOverviewOverlay')]); assert(J(r) === J([true, 'Push', false]), 'a workout of yesterday\u2019s begins today: ' + J(r));
  });
  await native('monday', async (app, page) => {   // today's own START answered before midnight, its work after it: the workout begins, as from yesterday's screen
    const a = await page.evaluate(async () => { const real = window.setTimeout; window.__held = []; window.setTimeout = function (f, ms) { if (!ms) { __held.push(f); return 0; } return real.apply(window, arguments); }; const r = await __ask('act', { id: 'start', value: 'Push' }); window.setTimeout = real; return r.ok; });
    await night(app, '2026-12-15'); const r = await page.evaluate(async () => { const n = __said().length; __held.forEach((f) => f()); await __wait(300); return [runnerOpen, runnerSession && runnerSession.dayName, __said().slice(n)]; });
    assert(a && J(r) === J([true, 'Push', []]), 'a press answered before midnight: ' + J([a, r]));
  });
  await native('rest', async (app, page) => {   // Friday: Wednesday's is open still, Thursday's rest takes nothing any more
    await night(app, '2026-12-18'); const got = await acts(page, [['move:2026-12-18', '2026-12-17'], ['skip:2026-12-16:Pull']]);
    assert(J(got.map((x) => x.slice(1))) === J([['stale', '', ''], ['ok', 'Pull from Wednesday is left out [Undo]', 'kt_skips']]), J(got));
  });
  await native('friday', async (app, page) => {   // the Monday after: last week's day is no day of this week
    await night(app, '2026-12-21'); const got = await acts(page, [['skip:2026-12-16:Pull'], ['move:2026-12-16', '2026-12-20'], ['notice:missed.quiet']]); assert(got.every((x) => x[1] === 'stale'), J(got));
  });
});
serial('a move takes the iPhone to the day it went to, a log\u2019s move to that day\u2019s page wherever it stands; Undo after something else leaves that alone; no room changes no plan', async () => {
  await native('friday', async (app, page) => {
    const r = await page.evaluate(async (run) => {
      const o = {}, press = async (id, value) => { const x = await __ask('act', { id, value }); await __wait(30); return x.ok; }, last = () => { const m = JSON.parse(__fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'log').pop()[1].json); return m.route ? Object.assign({}, m.route, { n: undefined }) : null; };
      const back = async () => { const r = await FPScreens.call('toast.undo', { id: __fpShell.of('toast').pop().undo }); await __wait(30); return r.ok; };
      await press('move:2026-12-16', '2026-12-20'); o.swap = last(); await __ask('at', { place: 'workout', day: '2026-12-20' });
      // the programme changes, then the Undo
      const cr = getCustomRoutine(); cr.name = 'Mine'; setCustomRoutine(cr); const was = __all(); o.left = [await back(), !__moved(was, __all()).length, __said().pop()];
      await press('move:' + run, '2026-12-17'); o.log = last(); o.prg = _prgRoute; await __ask('at', { place: 'run' });
      // a skip beside another one
      swapWeekPlanDays(9, 2, 6); render(); await __wait(30); await press('skip:2026-12-16:Pull'); saveSkip('2026-12-20', 'Run'); await back(); o.skips = getSkips(); return o;
    }, 'run:' + at('2026-12-15', 7) + ':2026-12-15');
    assert(J(r) === J({ swap: { path: [], place: 'workout', day: '2026-12-20' }, left: [true, true, 'Your programme has changed since. The day stays where it is. (err)'], log: { path: ['day:2026-12-17'] }, prg: null, skips: [{ date: '2026-12-20', type: 'Run' }] }), J(r));
  });
  await native('places', async (app, page) => {
    const r = await page.evaluate(async () => {
      const set = Storage.prototype.setItem, was = __all(), n = __said().length, o = {}; Storage.prototype.setItem = function (k, v) { if (/^kt_(routine|skips|bw|measurements)$/.test(k)) { const e = new Error('full'); e.name = 'QuotaExceededError'; throw e; } return set.call(this, k, v); };
      for (const [id, value] of [['move:2026-12-19', '2026-12-20'], ['notice:missed.quiet'], ['delete:weight:' + getBodyWeights()[1].id]]) { await __ask('act', { id, value }); await __wait(30); }
      Storage.prototype.setItem = set; o.moved = __moved(was, __all()); o.said = __said().slice(n); o.plan = getWeekPlanForWeek(9).map((p) => p.type).join(' ');
      // a weigh-in and a measurement taken back after another came
      const back = async () => { await FPScreens.call('toast.undo', { id: __fpShell.of('toast').pop().undo }); await __wait(30); };
      // (the delete that found no room has rested its kind, and this is the same press again: both are over by now)
      await __wait(950); o.took = [(await __ask('act', { id: 'delete:weight:' + getBodyWeights()[1].id })).ok]; await __wait(30); o.took.push(getBodyWeights().length); _bwAdd({ lb: 170, date: '2026-12-10' }); await back(); o.bw = getBodyWeights().map((e) => e.weight);
      o.took.push((await __ask('act', { id: 'delete:measure:1:2026-11-29' })).ok); await __wait(30); o.took.push(getMeasurements().length); _measureAdd({ parts: { waist: 30 }, date: '2026-12-18' }); await back(); o.parts = getMeasurements().map((e) => e.date + ' ' + e.waist); return o;
    });
    // the days lived are written down before any change of plan
    assert(J(r) === J({ moved: ['kt_streak_days'], said: Array(2).fill('Couldn\'t save \u2014 storage full. Export your data. (err)'), plan: 'Run Cycling Run Run Rest Cycling Rest', took: [true, 3, true, 2], bw: [180.4, 181, 170, 182, 183], parts: ['2026-12-18 30', '2026-12-13 33.5', '2026-11-29 34', '2026-11-03 undefined'] }), J(r));
  });
});

// Two fingers, a place left meanwhile, a day taken back.
serial('two rows taken away in one task: those two go and no neighbour, beside a save of the same task too', async () => {
  await native('places', async (app, page) => {
    const r = await page.evaluate(async () => {
      const t = todayISO(), o = {}, ok = (x) => (x.ok ? 'ok' : x.error), two = async (a, b) => { const r = (await Promise.all([__ask('act', { id: a }), __ask('act', { id: b })])).map(ok); await __wait(60); return r; };
      lsSet('kt_bw', [0, 1, 2, 3, 4].map((i) => ({ id: 9000 + i, date: addDays(t, -i), weight: 180 + i })));
      lsSet('kt_measurements', [0, 1, 2, 3].map((i) => ({ date: addDays(t, -i * 7), waist: 34 - i }))); render(); await __wait(60);
      const ms = getMeasurements().map((e) => e.date);
      o.bw = [await two('delete:weight:9001', 'delete:weight:9002'), getBodyWeights().map((e) => e.id)];
      o.ms = [await two('delete:measure:1:' + ms[1], 'delete:measure:2:' + ms[2]), getMeasurements().map((e) => e.waist)];
      // (the rows that went a moment ago have stood by now: one more of their kind counts again)
      await __wait(950);
      // a weigh-in taken away while today's is saved
      o.beside = (await Promise.all([__ask('act', { id: 'delete:weight:9003' }), __ask('save', { key: 'weight', fields: { weight: '179' }, nonce: 'two' })])).map(ok); await __wait(60); o.left = getBodyWeights().map((e) => (e.id > 9999 ? 'new' : e.id));
      // the row is gone by the time its work comes: nothing goes in its place, nothing is said
      const n = __said().length, taken = ok(await __ask('act', { id: 'delete:measure:0:' + ms[0] })); lsSet('kt_measurements', getMeasurements().slice(1)); await __wait(60); o.gone = [taken, getMeasurements().map((e) => e.waist), __said().slice(n)];
      return o;
    });
    assert(J(r) === J({ bw: [['ok', 'ok'], [9000, 9003, 9004]], ms: [['ok', 'ok'], [34, 31]], beside: ['ok', 'ok'], left: ['new', 9000, 9004], gone: ['ok', [31], []] }), J(r));
  });
});
serial('the two buttons of one notice pressed in one task: the first one is taken and the other waits, whichever came first', async () => {
  // Pull from Wednesday is still open: begun AND left out, both answered ok, before one notice was one question.
  for (const [a, b, want] of [['first', 'quiet', { ans: ['ok', 'busy'], runner: 'Pull', skips: false }], ['quiet', 'first', { ans: ['ok', 'busy'], runner: '', skips: true }]]) await native('friday', async (app, page) => {
    const r = await page.evaluate(async (x) => {
      await __ask('read', { what: 'page', key: 'notices' });
      const ok = (q) => (q.ok ? 'ok' : q.error), was = localStorage.getItem('kt_skips') || '';
      const ans = (await Promise.all([__ask('act', { id: 'notice:missed.' + x.a }), __ask('act', { id: 'notice:missed.' + x.b })])).map(ok); await __wait(600);
      return { ans, runner: (runnerOpen && runnerSession.dayName) || '', skips: (localStorage.getItem('kt_skips') || '') !== was };
    }, { a, b });
    assert(J(r) === J(want), a + ' then ' + b + ': ' + J(r));
  });
  // the week's question: Back to week 6 and Stay on week 9
  await native('back', async (app, page) => {
    const r = await page.evaluate(async () => {
      await __ask('read', { what: 'page', key: 'notices' });
      const ans = (await Promise.all([__ask('act', { id: 'notice:lapse.first' }), __ask('act', { id: 'notice:lapse.quiet' })])).map((q) => (q.ok ? 'ok' : q.error)); await __wait(300);
      return ans;
    });
    assert(J(r) === J(['ok', 'busy']), 'lapse: ' + J(r));
  });
});
serial('a workout from Apple Health logged by its notice is taken back by its toast wherever the glass went meanwhile: a run, a ride', async () => {
  const RIDE = { uuid: 'h2', type: 'ride', startDate: '2026-12-12T09:00:00', distanceKm: 30, durationSec: 3600, avgHr: 130 };
  for (const [h, key, said, to] of [[null, 'kt_runs', '8 km run logged from Apple Health [Undo]', 'body'], [null, 'kt_runs', '8 km run logged from Apple Health [Undo]', ''], [RIDE, 'kt_sports', 'Cycling logged from Apple Health [Undo]', 'body'], [RIDE, 'kt_sports', 'Cycling logged from Apple Health [Undo]', '']]) await native('back', async (app, page) => {
    const r = await page.evaluate(async (a) => {
      if (a.h) _hkPendingRun = a.h; render(); await __wait(60); await __ask('read', { what: 'page', key: 'notices' });
      const was = __all(), n = __said().length, o = {};
      o.ans = (await __ask('act', { id: 'notice:health.first' })).ok; await __wait(60); o.said = __said().slice(n); o.wrote = __moved(was, __all()).indexOf(a.key) >= 0;
      if (a.to) { await __ask('at', { place: a.to }); await __wait(30); switchTab('progress'); await __wait(30); switchTab('log'); await __wait(60); }
      const t = __fpShell.of('toast').filter((x) => x.undo).pop(); o.undo = t ? (await FPScreens.call('toast.undo', { id: t.undo })).ok : 'none'; await __wait(60);
      o.left = __moved(was, __all()).filter((k) => !/^kt_hk_(imported|last_sync)$/.test(k)); o.marked = /h[12]/.test(localStorage.getItem('kt_hk_imported') || ''); return o;
    }, { h, key, to });
    assert(J(r) === J({ ans: true, said: [said], wrote: true, undo: true, left: [], marked: false }), (h ? 'a ride' : 'a run') + (to ? ', the glass on Body and the tab left since' : ', at once') + ': ' + J(r));
  });
});
serial('a day moved and taken back: the iPhone goes back to the day it came from', async () => {
  await native('monday', async (app, page) => {
    const r = await page.evaluate(async () => {
      const last = () => JSON.parse(__fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'log').pop()[1].json).route || {}, was = __all();
      await __ask('act', { id: 'move:2026-12-14', value: '2026-12-17' }); await __wait(40); const there = last(); await __ask('at', { place: 'workout', day: '2026-12-17' });
      await __undo(); await __wait(40); const back = last();
      return [there.place + ' ' + there.day, back.place + ' ' + back.day, back.n > there.n, __moved(was, __all())];
    });
    assert(J(r) === J(['workout 2026-12-17', 'workout 2026-12-14', true, []]), J(r));
  });
});
serial('the last run stands under the week only when it is of an earlier week', async () => {
  const last = async (name) => { let r; await using(name, async (app, page) => { r = part(lines((await model(page)).places.filter((x) => x.id === 'run')[0].pages[0]), 'last'); }); return r; };
  says1('a run of this week', await last('friday'), []);
  says1('a run of two weeks ago', (await last('notices')).slice(0, 2), ['Last run', 'last | Saturday, November 21 | - | 8 km | 5:31 per km | 44:10' + runPage('2026-11-21')]);
});

// ── By the weekday ── what is said or offered on one day of the week alone, held on that day and on another by the clock
// (a week not yet begun is started on any day but its Sunday: 'before' and 'before-sunday' above).
serial('by the weekday: the week in numbers on its Sunday and on the Monday after, on a Sunday with work still open from five o\u2019clock; the recap\u2019s page on a Sunday alone; the look back on every day of its week', async () => {
  const RUNS = { seed: { kt_routine: (r) => { r.weeks[8].weekPlan = ['Push', 'Run', 'Pull', 'Rest', 'Legs', 'Cycling', 'Run']; } } };
  const on = async (now, o, press) => {
    let r; await native('friday', async (app, page) => {
      r = await page.evaluate(async (press) => {
        const ns = _lgNotices(), w = ns.filter((n) => n.id === 'weekwrap')[0], v = ns.filter((n) => n.id === 'review')[0], recap = await __ask('read', { what: 'page', key: 'recap' });
        const o = [w ? w.title + ' ' + w.first.tap.share.key : '-', v ? v.title : '-', recap.ok ? recap.page.title : recap.error];
        if (press) { await __ask('read', { what: 'page', key: 'notices' }); const x = await __ask('act', { id: 'notice:weekwrap.quiet' }); await __wait(40); o.push(x.ok ? 'ok' : x.error, lsGet('kt_last_weekwrap') || '-'); }
        return o.join(' | ');
      }, press);
    }, Object.assign({ clock: { time: new Date(now) } }, o ? { seed: seedOf('friday', o) } : {}));
    return r;
  };
  const got = [await on('2026-12-19T18:00:00', null, true), await on('2026-12-20T10:00:00', null, true), await on('2026-12-20T16:59:00', RUNS), await on('2026-12-20T17:00:00', RUNS), await on('2026-12-21T10:00:00', null, true), await on('2026-12-22T10:00:00', null, true)];
  const want = ['- | Look back at week 8 | stale | stale | -', 'Week 9 in numbers 2026-12-14 | Look back at week 8 | Your week | ok | 2026-12-14', '- | Look back at week 8 | Your week', 'Week 9 in numbers 2026-12-14 | Look back at week 8 | Your week',
    'Week 9 in numbers 2026-12-14 | Look back at week 9 | stale | ok | 2026-12-14', '- | Look back at week 9 | stale | stale | -'];
  const bad = differ('Saturday, Sunday, Sunday with a run open before and from five, Monday, Tuesday', got, want); assert(!bad.length, bad.join('\n    '));
});

// ── What a tap opens ── log.open: today's web screen as a visit over the native Log, which is there again when it closes;
// and the ways out, to a place in Settings.
const RUNID = at('2026-12-15', 7), PUSHID = JSON.parse(STATES.friday.seed.kt_sessions).filter((s) => s.date === '2026-12-14')[0].id, GAMEID = JSON.parse(STATES.friday.seed.kt_sports)[0].id;
// [state, id, the web's way, the sheet it brings, the keys it writes]
const OPENS = [
  ['friday', 'programme', 'openProgrammeModal()', 'prog-modal'], ['friday', 'routines', 'openRoutines()', 'routinesOverlay'], ['round-last', 'nextround', 'openNextRound()', 'nextRoundOverlay'],
  ['odd', 'build:Arms', "openBuildDay('Arms')", 'buildDayOverlay'], ['friday', 'review', 'openLocalWeekReview()', 'weekReviewOverlay', ['kt_last_review_week']],
  ['none', 'starter', 'openStarterIntake()', 'starterOverlay'], ['none', 'how', 'openWorkflow()', 'wf-view'], ['places', 'fields:Cycling', "openSportFieldsEditor('Cycling')", 'sportFieldsOverlay'],
  ['friday', 'edit:run:' + RUNID + ':2026-12-15', 'openRunEditor(' + RUNID + ')', 'runEditOverlay'], ['friday', 'edit:session:' + PUSHID + ':2026-12-14', 'openSessionEditor(' + PUSHID + ')', 'sessEditOverlay'],
  ['friday', 'edit:sport:' + GAMEID + ':2026-12-17', 'openSportLogEditor(' + GAMEID + ')', 'sportLogEditOverlay'], ['friday', 'day:2026-12-14', "openCalDay('2026-12-14')", 'calDayOverlay'], ['friday', 'records:Bench Press', "openPRHistory('Bench Press')", 'prHistOverlay'],
];
const OVER = `window.__over = () => [...document.querySelectorAll(_FP_COVER_SEL + ',#wf-view')].filter((e) => getComputedStyle(e).display !== 'none').map((e) => e.id || e.className);`;
OPENS.forEach(([name, id, web, sheet, keys]) => serial('a screen of today\u2019s over the native Log: ' + name + ' ' + id, async () => {
  const opts = { init: QUIET_API + WEB + OVER }, T = Date.parse(STATES[name].now) + 5000; let theirs;
  const words = (page) => page.evaluate(() => { const e = document.getElementById(__over()[0]); return e ? e.textContent.replace(/\s+/g, ' ').slice(0, 4000) : ''; });
  await using(name, async (app, page) => { await page.evaluate((a) => { Date.now = () => a.T; (0, eval)(a.web); }, { web, T }); await page.waitForTimeout(80); theirs = [await page.evaluate(() => __over()), await words(page)]; }, opts);
  await native(name, async (app, page) => {
    const r = await page.evaluate(async (a) => {
      Date.now = () => a.T; const was = __stored(), o = {}, ask = async () => { const x = await __ask('open', { id: a.id }); return x.ok ? 'ok' : x.error; };
      o.ans = [await ask(), await ask()]; await __wait(80); o.ans.push(await ask()); o.over = __over(); o.tab = currentTab; o.moved = __moved(was, __stored()); o.bar = __fpShell.of('sheets').pop().open; return o;
    }, { id, T });
    assert(J(r.ans) === '["ok","busy","busy"]' && r.tab === 'log' && r.bar === true, 'opened once: ' + J(r));
    assert(J(r.over) === J([sheet]) && J(theirs[0]) === J(r.over), 'the sheet: ' + J([r.over, theirs[0]])); assert(theirs[1].length > 20 && (await words(page)) === theirs[1], 'it reads otherwise than the web\u2019s: ' + (await words(page)).slice(0, 300) + '\n  not ' + theirs[1].slice(0, 300));
    assert(J(r.moved) === J(keys || []), 'opening writes ' + J(r.moved));
    const z = await page.evaluate(async () => { const e = document.getElementById(__over()[0]), n = __fpShell.calls.length; if (e.id === 'wf-view') closeWorkflow(); else (e.querySelector('[aria-label="Close"],.kt-sheet-x,.ex-modal-close') || { click() { document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); } }).click(); await __wait(350);
      return { over: __over(), up: _fp.shown.log && _fp.over.log.up, under: document.documentElement.classList.contains('fp-under'), tab: currentTab, bar: __fpShell.of('sheets').pop().open, gone: __fpShell.calls.slice(n).filter((c) => (c[0] === 'dismiss' || c[0] === 'present') && c[1].screen === 'log').length }; });
    assert(J(z) === J({ over: [], up: true, under: true, tab: 'log', bar: false, gone: 0 }), 'closed: ' + J(z));
  }, opts);
}));
serial('the ways out: the place in the native Settings, and in the web\u2019s where those are off; what log.open refuses', async () => {
  const go = (page, id) => page.evaluate(async (id) => { const n = __fpShell.calls.length, r = await __ask('open', { id }); await __wait(80); const m = __fpShell.calls.slice(n).filter((c) => c[0] === 'model' && c[1].screen === 'settings').map((c) => JSON.parse(c[1].json)).filter((x) => x.route).pop(); return [r.ok ? 'ok' : r.error, currentTab, m ? m.route.path.join('/') + (m.route.at ? ' at ' + m.route.at : '') : null]; }, id);
  for (const [name, id, place] of [['friday', 'schedule', 'schedule'], ['odd', 'schedule:thu', 'schedule/day.thu'], ['places', 'tabs', 'tabs'], ['none', 'backup', ' at data.import']])
    await native(name, async (app, page) => { const r = await go(page, id); assert(J(r) === J(['ok', 'settings', place]), id + ': ' + J(r)); });
  for (const [name, id, head] of [['friday', 'schedule', 'Programme'], ['odd', 'schedule:thu', 'Programme'], ['places', 'tabs', ''], ['none', 'backup', 'Data']])
    await native(name, async (app, page) => {
      const r = await go(page, id); await page.waitForTimeout(900);
      const w = await page.evaluate((head) => { const s = document.getElementById('screen'), h = [...s.querySelectorAll('.settings-group-hd')].filter((e) => e.textContent.startsWith(head))[0].parentNode.getBoundingClientRect(), t = s.getBoundingClientRect(); return { near: h.top < t.top + 140 && h.top > t.top - 20, end: s.scrollTop + s.clientHeight >= s.scrollHeight - 2, over: __over(), dow: _schedEditDow }; }, head);
      assert(J(r) === J(['ok', 'settings', null]) && (id === 'tabs' ? w.over.length === 1 : (w.near || w.end) && !w.over.length) && w.dow === (id === 'schedule:thu' ? 3 : null), id + ' on the web Settings: ' + J([r, w]));
    }, { seed: { kt_native_settings_off: '1' }, init: OVER });
  const no = (page, list) => page.evaluate(async (list) => { const o = []; for (const a of list) { const r = await __ask('open', a); o.push(r.ok ? 'ok' : r.error); await __wait(20); } return o; }, list);
  await native('none', async (app, page) => { const r = await no(page, ['programme', 'routines', 'nextround', 'review', 'schedule', 'schedule:mon', 'build:Push', 'start'].map((id) => ({ id }))); assert(r.every((x) => x === 'stale'), 'with no programme: ' + J(r)); });
  await native('friday', async (app, page) => {
    const r = await no(page, [{}, { id: 7 }, { id: 'how', args: [] }, { id: 'how', args: 'x' }, { id: 'starter' }, { id: 'build:Run' }, { id: 'schedule:foo' }, { id: 'fields:Chess' }, { id: 'edit:run:7:2026-12-15' }, { id: 'day:2026-12-16' }, { id: 'nothing' }]);
    assert(J(r) === J(['bad-args', 'bad-args', 'bad-args', 'bad-args'].concat(Array(7).fill('stale'))) , J(r));
    const z = await page.evaluate(async () => { const o = [], ask = async () => { const r = await __ask('open', { id: 'how' }); return r.ok ? 'ok' : r.error; }; switchTab('progress'); o.push(await ask()); switchTab('log'); openDeckRunner('Pull'); await __wait(120); o.push(await ask()); await FPScreens.call('screens.off', { screen: 'log', why: 'policy' }); o.push(await ask()); return o; });
    assert(J(z.slice(0, 1).concat(z[2])) === J(['stale', 'off']) && /stale|off/.test(z[1]), 'where the Log is not: ' + J(z));
  });
});
serial('a picture from the Log: a month\u2019s, a workout\u2019s, the week\u2019s of the notice; the web\u2019s own to the byte, its notice gone, asked for again as it was; none of what is not there', async () => {
  const opts = { init: QUIET_API + WEB + `window.__until = async (f) => { for (let i = 0; i < 300 && !f(); i++) await new Promise((r) => setTimeout(r, 20)); return f(); };
    window.__b64 = async (f) => { const b = new Uint8Array(await f.arrayBuffer()); let s = ''; b.forEach((x) => { s += String.fromCharCode(x); }); return btoa(s); };` }, id = String(JSON.parse(STATES.notices.seed.kt_sessions)[0].id);
  const webs = {};
  for (const [what, js] of [['month', "__card('month', 'Share it')"], ['week', "__card('weekwrap', 'Share')"], ['workout', 'shareSessionCard(' + id + ')']]) await using('notices', async (app, page) => {
    webs[what] = await page.evaluate(async (js) => { const got = [], was = __stored(); _shareFile = (f) => { got.push(f); }; (0, eval)(js); await __until(() => got.length); const now = __stored(); return [got[0].name, await __b64(got[0]), Object.keys(now).filter((k) => now[k] !== was[k]).map((k) => k + ' ' + now[k]), got.length]; }, js);
  }, opts);
  await native('notices', async (app, page) => {
    const taps = await page.evaluate(() => _lgNotices().filter((n) => n.first.tap.share).map((n) => n.first.tap.share)); assert(J(taps) === J([{ what: 'week', key: '2026-11-30' }, { what: 'month', key: '2026-11' }]), 'what the notices share: ' + J(taps));
    for (const t of taps.concat({ what: 'workout', key: id }, taps)) {
      const r = await page.evaluate(async (t) => {
        await __wait(950);   // a notice's Share answers its notice: the next notice's waits until the list has stood
        const last = () => JSON.parse(__fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'log').pop()[1].json), was = __stored(), o = {}, key = t.what + ':' + t.key;
        o.ans = [await __ask('share', t), await __ask('share', t)].map((x) => (x.ok ? 'ok' : x.error)); await __until(() => last().picture); o.said = last().picture; const p = await __ask('read', { what: 'picture', key }); await __wait(40);
        const now = __stored(); return Object.assign(o, { name: p.name, png: p.png, moved: Object.keys(now).filter((k) => now[k] !== was[k]).map((k) => k + ' ' + now[k]), after: last().picture || null, again: (await __ask('read', { what: 'picture', key })).error, there: _lgNotices().some((n) => n.first.tap.share && n.first.tap.share.what === t.what) });
      }, t), w = webs[t.what];
      const second = !!t.done; t.done = 1;
      assert(J(r.ans) === '["ok","busy"]' && J(r.said) === J({ what: t.what, key: t.key, state: 'ready' }) && r.after === null && r.again === 'stale' && !r.there, t.what + ': ' + J(Object.assign({}, r, { png: 0 })));
      assert(r.name === w[0] && r.png === w[1] && w[3] === 1, t.what + ' is not the web\u2019s picture: ' + J([r.name, w[0], (r.png || '').length, w[1].length])); assert(J(r.moved) === J(second ? [] : w[2]), t.what + ' writes ' + J(r.moved) + ', not ' + J(w[2]));
    }
    const no = await page.evaluate(async () => { const o = [], ask = async (n, a) => { const r = await FPScreens.call(n + '.share', a); o.push(r.ok ? 'ok' : r.error); };
      for (const a of [{ what: 'week', key: '2026-11-23' }, { what: 'week', key: '2026-12-07' }, { what: 'week', key: 'x' }, { what: 'month', key: '2001-01' }, { what: 'workout', key: '7' }, { what: 'year', key: '2026' }, { what: 'week' }]) await ask('log', a);
      // the week's workouts go while its picture is asked for
      lsSet('kt_sessions', getSessions().filter((s) => s.date < '2026-11-30')); await ask('log', { what: 'week', key: '2026-11-30' }); switchTab('progress'); await __wait(60); await ask('progress', { what: 'week', key: '2026-11-30' }); await ask('log', { what: 'month', key: '2026-11' }); return o; });
    assert(J(no) === J(['stale', 'stale', 'stale', 'stale', 'stale', 'bad-args', 'bad-args', 'stale', 'bad-args', 'stale']), 'refused: ' + J(no));
  }, opts);
  // one that cannot be drawn says so
  await native('notices', async (app, page) => {
    const r = await page.evaluate(async () => { _drawWeekCard = () => { throw new Error('no canvas'); }; const n = __said().length; await __ask('share', { what: 'week', key: '2026-11-30' }); await __wait(200); const o = [__said().slice(n), JSON.parse(__fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'log').pop()[1].json).picture.state];
      // its notice is answered all the same (the key is written as the drawing starts): the button of the one that takes its place waits after it too
      const press = async (pid) => { const x = await __ask('act', { id: pid }); return x.ok ? 'ok' : x.error; }; o.push(await press('notice:review.quiet')); await __wait(950); o.push(await press('notice:review.quiet')); return o; });
    assert(J(r) === J([['Could not make the picture (err)'], 'failed', 'busy', 'ok']), 'not drawn: ' + J(r));
  }, opts);
});
serial('two quick taps, one thing: the second lies still on whatever the first one brought under the finger, and is a tap again once that has stood', async () => {
  // [state, what is pressed, a button of what comes up, that it has been pressed]
  const FROM = [
    ['monday', ['act', { id: 'start', value: 'Push' }], '#sessionOverviewOverlay .btn-full', () => runnerOpen],
    ['under-way', ['act', { id: 'resume' }], '#runner-root .kt-r-mini-btn', () => __over().length > 0],
    ['friday', ['open', { id: 'programme' }], '#prog-modal button', () => !document.getElementById('prog-modal')],
    ['friday', ['open', { id: 'routines' }], '#routinesOverlay [aria-label="Close"]', () => !document.getElementById('routinesOverlay')],
    ['odd', ['open', { id: 'build:Arms' }], '#buildDayOverlay [aria-label="Close"]', () => !document.getElementById('buildDayOverlay')],
    ['none', ['open', { id: 'starter' }], '#starterOverlay button', () => !document.getElementById('starterOverlay') || !document.contains(window.__e)],
    ['none', ['open', { id: 'how' }], '#wf-view button', () => document.getElementById('wf-view').style.display === 'none'],
    ['friday', ['open', { id: 'schedule' }], '#screen .settings-row[onclick]', () => __over().length > 0 || currentTab !== 'settings', { kt_native_settings_off: '1' }],
    ['none-key', ['act', { id: 'intake' }], '#screen .coach-chat-stick button', () => __over().length > 0 || !intakeMode, { kt_native_off: '1' }],
    ['round-last', ['act', { id: 'notice:lastweek.first' }], '#nextRoundOverlay [aria-label="Close"]', () => !document.getElementById('nextRoundOverlay')],
  ];
  for (const [name, what, sel, done, seed] of FROM) await native(name, async (app, page) => {
    await page.evaluate(async (w) => { await __ask(...w); await __wait(30); }, what);
    const at = await page.evaluate((sel) => { const e = window.__e = [...document.querySelectorAll(sel)].filter((b) => b.getBoundingClientRect().height > 0 && getComputedStyle(b).visibility !== 'hidden')[0]; if (!e) return null; e.scrollIntoView({ block: 'nearest' }); const r = e.getBoundingClientRect(), p = [r.left + r.width / 2, r.top + r.height / 2]; return p; }, sel);
    assert(at, name + ' ' + J(what) + ' brings no ' + sel); await page.touchscreen.tap(...at); await page.waitForTimeout(40);
    assert(!(await page.evaluate(done)), name + ' ' + J(what) + ': the second tap pressed ' + sel);
    await page.waitForTimeout(500); const again = await page.evaluate(() => { __e.scrollIntoView({ block: 'nearest' }); const r = __e.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; }); await page.touchscreen.tap(...again); await page.waitForTimeout(400);
    assert(await page.evaluate(done), name + ' ' + J(what) + ': a later tap does not press ' + sel + ' ' + J(await page.evaluate((p) => { const e = document.elementFromPoint(...p); return [p, e && e.outerHTML.slice(0, 200), __over(), _tapWas && _tapWas.till - performance.now()]; }, again)));
  }, { seed, init: QUIET_API + OVER, page: { viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true } });
});

// ── A hundred random runs ── forms saved, taps and Undos on made-up logs, the native Log beside the web's own ways: after
// every step the same bytes are stored. FP159_RUNS=<n> asks for more.
const WALK = async (a) => {
  const stored = () => { const o = __stored(); if (o.kt_prs) o.kt_prs = J(Object.entries(JSON.parse(o.kt_prs)).sort()); return o; }, J = JSON.stringify;   // the records' cache is worked out anew, in the order of the logs
  let x = a.seed; const rnd = (n) => (x = (x * 48271) % 2147483647) % n, pick = (l) => l[rnd(l.length)], wait = (ms) => new Promise((r) => setTimeout(r, ms)), out = [], N = a.native;
  const ask = async (name, q) => { let r = await FPScreens.call('log.' + name, q); if (r.error === 'busy') { await wait(typeof _lgKin === 'function' && _lgKin(q.id || '') ? 950 : 400); r = await FPScreens.call('log.' + name, q); } await wait(25); return r.ok ? 'ok' : r.error; }, act = (id, value) => ask('act', { id, value });
  const put = (id, v) => { const e = document.getElementById(id); e.value = v; if (e.value !== v) throw new Error(id + ' does not take ' + v); }, press = (t) => { const b = [...document.querySelectorAll('#screen button')].filter((e) => e.textContent.trim().startsWith(t)); if (!b.length) throw new Error('no ' + t); b[0].click(); };
  const back = () => { const d = rnd(40); return d ? addDays(todayISO(), -d) : ''; }, num = (lo, hi) => String(lo + rnd((hi - lo) * 2) / 2), files = (key, fields, web) => (N ? ask('save', { key, fields, nonce: 'r' + out.length }) : web());
  const KIND = { run: [getRuns, deleteRun, moveRun], session: [getSessions, deleteSession, moveSession], sport: [getSportLogs, deleteSportLog, moveSport] };
  const steps = {
    run: () => { const f = { km: num(2, 8), time: (20 + rnd(35)) + ':30', type: pick(['easy', 'long', 'tempo']), feel: rnd(2) ? '3' : '' }, d = back(), note = rnd(2) ? 'Wind.' : ''; if (d) f.date = d; if (note) f.notes = note;
      return files('run', f, () => { switchLogSub('run'); openRunLog(); put('kt-rlog-dist', f.km); put('kt-rlog-time', f.time); if (d) put('kt-rlog-date', d); if (note) put('kt-rlog-note', note); runLogPendingType = f.type; runLogDraft.feel = f.feel ? 3 : 0; press('Save run'); }); },
    weight: () => { const f = { weight: num(170, 190) }, d = back(); if (d) f.date = d; return files('weight', f, () => { switchLogSub('body'); put('bwVal', f.weight); if (d) put('bwDate', d); press('Log'); }); },
    measures: () => { const f = { waist: num(30, 36), chest: rnd(2) ? num(38, 42) : '' }, d = back(); if (d) f.date = d; return files('measures', f, () => { switchLogSub('body'); put('msWaist', f.waist); if (f.chest) put('msChest', f.chest); if (d) put('msDate', d); press('Save Measurements'); }); },
    activity: () => { const type = pick(['Yoga', 'Cycling', 'Other', 'Tennis']), f = { type, minutes: String(10 + rnd(80)) }, d = back(); if (d) f.date = d; return files('activity', f, () => { if (getLogTabs().some((t) => (t.id || t) === type)) { switchLogSub(type); put('spDuration', f.minutes); if (d) put('spDate', d); press('Log '); return; } switchLogSub('sport'); pickSport(type); sportLogDraft.duration = f.minutes; sportLogDraft.date = d; press('Save ' + type); }); },
    dropWeight: () => { const n = rnd(getBodyWeights().length || 1), e = getBodyWeights()[n]; return !e ? 'none' : N ? act('delete:weight:' + e.id) : deleteBodyWeight(n); },
    dropMeasure: () => { const n = rnd(getMeasurements().length || 1), e = getMeasurements()[n]; return !e ? 'none' : N ? act('delete:measure:' + n + ':' + e.date) : deleteMeasurement(n); },
    drop: () => { const k = pick(Object.keys(KIND)), l = KIND[k][0](), e = l[rnd(l.length || 1)]; return !e ? 'none' : N ? act('delete:' + k + ':' + e.id + ':' + e.date) : (KIND[k][1](e.id), render()); },
    move: () => { const k = pick(Object.keys(KIND)), l = KIND[k][0](), e = l[rnd(l.length || 1)], d = addDays(todayISO(), -rnd(30)); return !e || e.date === d ? 'none' : N ? act('move:' + k + ':' + e.id + ':' + e.date, d) : (KIND[k][2](e.id, d, e.date), render()); },
    // a day of the week that may move, to one that may take it: which they are is asked of the native Log's own page (spec 159's tables hold it)
    day: () => { const w = _lgWeek(), all = [].concat(...w.map((d) => _lgMoves(d, w, false).map((t) => [d.iso, t.iso]))); if (!all.length) return 'none'; const m = pick(all), at = (iso) => w.findIndex((d) => d.iso === iso);
      return N ? act('move:' + m[0], m[1]) : (openSwapModal(at(m[0])), document.querySelectorAll('#swap-modal .ex-modal-sheet>button')[at(m[1])].click()); },
    skip: () => { const m = _missedThisWeek(); return !m ? 'none' : N ? act('skip:' + m.date + ':' + m.type) : skipMissed(m.date, m.type); },
    week: () => { const n = 1 + rnd(12); return n === currentWeek ? 'none' : N ? act('week', String(n)) : adjustWeek(n - currentWeek); },
    bench: () => { const n = 200 + 5 * rnd(20); return N ? act('goal.bench', String(n)) : (setBenchGoal(wStore(n)), render()); },
    pace: () => { const t = '5:' + (10 + rnd(49)); return N ? act('goal.pace', t) : (setRunGoalTyped(t), render()); },
    weightGoal: () => { const n = 165 + rnd(20); return N ? act('goal.weight', String(n)) : (setBWGoal(wStore(n)), render()); },
  };
  checkMilestones = () => {};   // a milestone waits on the native Log until the Undo has gone, and then takes its place
  // the web's Undos are of many kinds or none: here the bytes from before the step, where nothing has been written since
  let last = null, undone = 0; const FREE = /^(bench|pace|weightGoal)$/, names = Object.keys(steps).concat('run', 'weight', 'activity', 'undo', 'undo', 'undo', 'undo');
  const undo = async () => {
    if (!last) return 'none'; const l = last; last = null; undone++;
    if (N) { const t = __fpShell.of('toast').pop(); if (!t.undo) return 'no Undo in ' + t.text; const r = await FPScreens.call('toast.undo', { id: t.undo }); await wait(25); return r.ok ? 'ok' : r.error; }
    const now = stored(); l.keys.forEach((k) => { if (k !== 'kt_prs' && now[k] === l.now[k]) _lsPut(k, l.was[k] === undefined ? null : l.was[k]); }); recomputePRs(); currentWeek = JSON.parse(localStorage.getItem('kt_week')); render();
  };
  for (let run = 0; run < a.runs; run++) { last = null; for (let i = 0, n = 4 + rnd(5); i < n; i++) {
    const name = pick(names), was = stored(), T = a.T + out.length * 60000; Date.now = () => T; let r;
    try { r = name === 'undo' ? await undo() : await steps[name](); } catch (e) { r = 'threw ' + e.message; }
    if (!N) { const b = document.querySelector('.kt-close-sheet'); if (b) r = 'asked ' + b.textContent; await wait(0); }
    const now = stored(), keys = Object.keys(Object.assign({}, was, now)).filter((k) => was[k] !== now[k]);
    if (name !== 'undo' && !FREE.test(name) && r !== 'none') last = { was, now, keys };
    out.push([run, name, /^(ok|undefined)$/.test(String(r)) ? 'ok' : r, keys.map((k) => k + ' ' + now[k]).sort()]);
  } }
  return { out, undone, all: stored() };
};
serial('a hundred random runs of saves, taps and Undos: after every step the native Log has stored what the web\u2019s own ways store', async () => {
  const runs = +process.env.FP159_RUNS || 100, STATE = ['friday', 'places', 'odd', 'streak'], n = {};
  for (let i = 0; i < STATE.length; i++) {
    const name = STATE[i], a = { seed: 1201 + 37 * i + (+process.env.FP159_SEED || 0), runs: Math.ceil(runs / STATE.length), T: Date.parse(STATES[name].now) + 5000 }, opts = { init: QUIET_API + WEB }; let web, mine;
    await using(name, async (app, page) => { web = await page.evaluate(`(${WALK})(${J(a)})`); }, opts);
    await native(name, async (app, page) => { mine = await page.evaluate(`(${WALK})(${J(Object.assign({ native: true }, a))})`); }, opts);
    for (let s = 0; s < web.out.length; s++) { const w = web.out[s], m = mine.out[s]; n[w[1]] = (n[w[1]] || 0) + (w[3].length ? 1 : 0);
      if (J(w) !== J(m)) { const d = m[3].filter((k) => w[3].indexOf(k) < 0).concat(w[3].filter((k) => m[3].indexOf(k) < 0).map((k) => 'not ' + k)); throw new Error(name + ', seed ' + a.seed + ', step ' + s + ' of run ' + w[0] + ' after ' + web.out.slice(Math.max(0, s - 4), s).map((y) => y[1]).join(', ') + ': ' + J([m[1], m[2], w[1], w[2]]) + '\n  ' + d.map((k) => k.slice(0, 700)).join('\n  ')); } }
    assert(J(web.all) === J(mine.all) && web.undone > 5, name + ': at the end ' + Object.keys(web.all).filter((k) => web.all[k] !== mine.all[k]));
  }
  if (process.env.FP159_RUNS) console.log(J(n)); assert(Object.values(n).filter((k) => k > 1).length >= 12, 'every kind of step has written something: ' + J(n));
});
