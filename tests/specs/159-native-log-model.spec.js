// fp-spec: self-shelled
// 159: native Log, what it says (build 67): the page's half of the screen, as 142 is for Progress.
// - _lgModel(rev) in the states of tests/lib/log-states.js: its places, the week's strip and every page with its blocks,
//   typed out here by hand from the plan and the logs of each state and never reckoned with the page's own helpers.
const { boot, assert, run } = require('../lib/harness');
const { states } = require('../lib/log-states');
const { at } = require('../lib/progress-states');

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
  const st = STATES[name.split(' ')[0]];
  const app = await boot(Object.assign({ native: true, shell: 'tabs66', clock: { time: new Date(st.now) } }, o || {}, { seed: Object.assign({}, st.seed, (o || {}).seed) }));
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
  exercises: (b) => [].concat(...b.rows.map((r) => [parts([r.title, r.tag, r.word || r.num + ' ' + r.unit, r.sets, (r.state ? r.state + ': ' : '') + (r.sub || ''), r.up && (r.gain ? '+' : '') + r.up, r.mark, r.joined && 'joined', r.note]) + goes(r.tap)]
    .concat(r.lines ? ['  ' + r.lines.join(' / ')] : [], r.more ? ['  ' + button(r.more)] : []))),
  rows: (b) => (b.head ? [b.head + (b.large ? ' (large)' : '')] : []).concat(b.rows.map((r) => parts([r.id, r.title, r.tag, r.value, r.sub, r.under, r.tick && 'tick']) + goes(r.tap) + (r.button ? ' [' + button(r.button) + ']' : '') + (r.remove ? ' remove' + goes(r.remove) : '') + (r.icon ? ' ' + r.icon : '')), b.foot ? ['foot: ' + b.foot] : [], b.bare ? [] : ['a card']),
  big: (b) => [parts([b.num, b.unit, b.tick && 'tick'].concat(b.words || []))],
  facts: (b) => [b.facts.map((f) => f.join(' ')).join(' | ')],
  line: (b) => [(b.tick ? 'tick: ' : '') + b.text + (b.action ? ' [' + button(b.action) + ']' : '')],
  ask: (b) => [parts([b.text, b.note])].concat(b.quiet ? ['quiet: ' + button(b.quiet)] : [], b.first ? ['first: ' + button(b.first)] : []),
  note: (b) => [b.text],
  buttons: (b) => b.buttons.map(button),
  coach: (b) => [parts([b.text, b.busy && 'busy'])].concat(b.hide ? ['hide' + goes(b.hide)] : [], button(b.ask)),
  notice: (b) => [].concat(...b.notices.map((n) => [parts([n.id, n.title, n.text]), n.facts && '  ' + n.facts.map((f) => f.join(' ')).join(' | '), '  ' + ['first', 'quiet'].filter((k) => n[k]).map((k) => { assert(goes(n[k].tap) === ' > act:notice:' + n.id + '.' + k, J(n)); return n[k].title; }).join(' / ')].filter(Boolean)), b.more ? [button(b.more)] : []),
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
const REST = 'Eat well and get some sleep \u2014 recovery is part of the work.';
const WRAP = notice('weekwrap | Week 8 in numbers', 1, '  3 of 3 workouts | 22,625 lb lifted', '  Share / Done');   // 7,410, 5,120, 3,780 and 6,315
const REVIEW = notice('review | Look back at week 8 | What you did, what you earned, what stands still.', 0, '  See it / Not now');
const PAGES = {
  monday: {
    strip: strips([['Push', 'today', 'Push, today'], ['Run', '', 'Run'], ['Pull', '', 'Pull'], ['Rest', 'rest', 'rest day'], ['Legs', '', 'Legs'], ['Bike', '', 'Cycling'], ['Rest', 'rest', 'rest day']]),
    '2026-12-14': [head('Push day', 'Monday, December 14')].concat(PUSH, '[sets]', '16 sets, about 45 minutes', ELSE, coach('Bench Press is up to 195 lb today. If warm-ups feel heavy, drop the working set to 185 \u00d7 5. Don\'t grind it.'), WRAP, figures('0 of 5 days'), more('Push', '2026-12-14', CHANGE), 'float: Start Push > act:start value:Push'),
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
      coach('No lifts, no runs. Walk, stretch, eat well \u2014 recovery is part of the work.'), REVIEW, figures('2 of 5 days'), '[more]', CHANGE, QUIET),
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
      .concat(ELSE, coach('Bench Press is the main lift. Target 100 kg at RPE 7 \u2014 stop one rep shy if speed drops.'), figures('0 of 5 days'), more('Chest + Back', '2026-12-14', CHANGE), 'float: Start Chest + Back > act:start value:Push'),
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
// ── What there is to say today ── every notice in its order, each with its words, its figures and its buttons
const says = (page) => page.evaluate(() => JSON.parse(_nativeJSON({ kind: 'notice', notices: _lgNotices() }))).then(line.notice);
const SAYS = {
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
      'week:2026-12-16 | Wednesday | - | 6.2 km | Tempo run | 31:00 | tick' + runPage('2026-12-16'), 'week:2026-12-17 | Thursday | - | - | Long run | left out',
      '[last]', 'Last run', 'last | Wednesday, December 16 | - | 6.2 km | 5:00 per km | 31:00' + runPage('2026-12-16')].concat(GOAL, LOGRUN),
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
    run: ['Run | ' + day('Friday, December 18'), '[none]', 'This week\u2019s run is done.', '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | 5 km | Easy run | 27:20 | tick' + runPage('2026-12-15'),
      '[last]', 'Last run', 'last | Tuesday, December 15 | - | 5 km | 5:28 per km | 27:20' + runPage('2026-12-15')].concat(GOAL, CONNECT, LOGRUN),
    body: ['Body | ' + day('Friday, December 18'), '[num]', '180 | lb | - | Sunday, December 13', '[goal]', 'goal | Goal weight | - | 180 lb | Reached > page:goals', 'all | All weigh-ins | - | 1 > page:weighins'].concat(MEASURE, WEIGH) },
  'run-day': { run: ['Run | ' + day('Tuesday, December 15'), '[run]', '5 | km easy run | - | Today | Heart rate under 150', '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | 5 km | Easy run', '[goal]', 'goal | Goal pace | - | Not set > page:goals', CONNECT, 'float: Log this run > form:run'] },
  'run-eve': { run: ['Run | ' + day('Monday, December 14'), '[run]', '4 x 800 m, as far as you like. | Tomorrow, goal pace 5:30 per km, heart rate under 160', '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | - | 4 x 800 m | goal 5:30 per km'].concat(GOAL, CONNECT, LOGRUN) },
  friday: { run: ['Run | ' + day('Friday, December 18'), '[run]', '3 | km easy run | tick | Today', '[facts]', '18:00 time | 6:00 per km', '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | 5 km | Easy run | 27:20 | tick' + runPage('2026-12-15'),
      'week:2026-12-18 | Friday | - | 3 km | Easy run | 18:00 | tick' + runPage('2026-12-18'), '[last]', 'Last run', 'last | Tuesday, December 15 | - | 5 km | 5:28 per km | 27:20' + runPage('2026-12-15')].concat(GOAL, CONNECT, 'float: Log another run > form:run'),
    plus: ['Activities | ' + day('Friday, December 18'), '[ideas]', 'Suggestions (large)', idea('Yoga', 'After lifting'), idea('Hiking', 'Something new'), KINDS, '[recent]', 'Recent', act('2026-12-17', 'Pickleball | - | 60 min | December 17, won 3 sets to 1') + dayPage('2026-12-17'), LOGIT] },
  back: { run: ['Run | ' + day('Monday, December 14')].concat(HEALTH, TOMORROW, GOAL, LOGRUN), plus: ['Activities | ' + day('Monday, December 14')].concat(HEALTH, IDEAS, LOGIT) },
  none: { run: ['Run | Monday, December 14 | Mon, Dec 14', '[none]', 'No run is planned.', '[goal]', 'goal | Goal pace | - | Not set > page:goals', CONNECT, LOGRUN],
    body: ['Body | Monday, December 14 | Mon, Dec 14', '[none]', 'Your first weigh-in starts the line.'].concat(MEASURE, WEIGH), plus: ['Activities | Monday, December 14 | Mon, Dec 14'].concat(IDEAS, LOGIT) },
  before: { run: ['Run | Saturday, December 12 | Sat, Dec 12', '[none]', 'No run is due before Monday.', '[week]', 'Week 1', TOMORROW[4]].concat(GOAL, CONNECT, LOGRUN) },
  'before-sunday': { run: ['Run | Sunday, December 13 | Sun, Dec 13', '[none]', 'No run is due before tomorrow.', '[week]', 'Week 1', TOMORROW[4]].concat(GOAL, CONNECT, LOGRUN) },
  odd: { run: ['Run | ' + day('Monday, December 14'), '[run]', 'Tempo run, as far as you like. | Tomorrow', '[week]', 'This week', 'week:2026-12-15 | Tuesday | - | - | Tempo run', 'week:2026-12-20 | Sunday | - | 4.97 mi | 4 x 800 m', '[goal]', 'goal | Goal pace | - | Not set > page:goals', CONNECT, LOGRUN],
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
