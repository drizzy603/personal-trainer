// fp-spec: self-shelled
// 162: the native workout, what it says and does (build 68): the page's half of the screen, as 159 is for the Log.
// - _wkModel(rev) in the states of tests/lib/workout-states.js, typed out here by hand from the plan and the logs and never
//   reckoned with the page's own helpers.
const { boot, assert, run } = require('../lib/harness');
const { states, drive } = require('../lib/workout-states');

let _chain = Promise.resolve();
const only = process.env.FP162_ONLY ? new RegExp(process.env.FP162_ONLY) : null;
// FP162_PAGE=<file>: the cases on another page text, to see one fail on the code before its repair (then always exit 1).
const PAGE = process.env.FP162_PAGE ? require('fs').readFileSync(process.env.FP162_PAGE, 'utf8') : null;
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
  const st = STATES[name];
  const app = await boot(Object.assign({ native: true, shell: 'tabs68', clock: { time: new Date(st.now) } }, PAGE ? { html: PAGE } : {}, o || {}, { seed: Object.assign({}, st.seed, (o || {}).seed) }));
  try {
    await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 });
    await drive(app.page, st.do);
    await fn(app, app.page);
    assert(!app.errors.length, name + ': no page error: ' + app.errors.join(' | '));
  } finally { await app.close(); }
}
const model = (page) => page.evaluate(() => JSON.parse(_nativeJSON(_wkModel(7))));

// ── The model in lines ── the parts of a thing stand apart by ' | ' ('-' for one that is not there, none at the end), where
// a tap goes after '>'; the clock's own moment is written ENDS.
const parts = (a) => a.map((x) => (x === undefined || x === null || x === '' || x === false ? '-' : x)).join(' | ').replace(/( \| -)+$/, '');
const goes = (t) => (t ? ' > ' + Object.keys(t).map((k) => k + ':' + String(t[k]).replace(/^\d{13}$/, 'ENDS')).join(' ') : '');
const button = (b) => b.title + goes(b.tap);
const load = (l) => (l.word || (l.plus && +l.text ? '+' : '') + l.text + ' ' + l.unit) + ' by ' + l.step + (l.plates ? ', bar ' + l.plates.bar : '') + (l.each ? ', ' + l.each : '');
const count = (c) => (c.text || 'none') + (c.word ? ' ' + c.word : '') + ' by ' + c.step + (c.goal ? ', goal ' + c.goal : '');
const lines = (m) => [parts([m.title, m.state, m.count.text, m.show && m.show.size, m.watch && m.watch.text])]
  .concat(m.at ? ['at: ' + parts([m.at.lift + ' ' + m.at.set, m.at.title, load(m.at.load), count(m.at.count), m.at.hint && m.at.hint.text + ' [' + button(m.at.hint.button) + ']'])] : [])
  .concat(...m.lifts.map((l) => [parts([l.key, l.state, l.tag, l.last, l.plan, l.did && 'did ' + l.did, l.pair && l.pair.text + ' (' + l.pair.half + ')'])]
    .concat(l.warm ? ['  warm: ' + l.warm.join(', ')] : [], '  ' + l.sets.map((s) => [s.n, s.state, s.text, s.mark && '*' + s.mark, s.extra && 'extra', s.wrist].filter(Boolean).join(' ')).join(' | '))))
  .concat(m.rest ? ['rest: ' + parts([m.rest.total, m.rest.head, m.rest.text, m.rest.record && m.rest.record.title + ': ' + m.rest.record.text])] : [],
    m.ask ? ['ask: ' + parts([m.ask.lift + ' ' + m.ask.set, m.ask.chosen, m.ask.said])] : [],
    m.offer ? ['offer: ' + parts([m.offer.text, button(m.offer.yes), button(m.offer.no)])] : [],
    m.button ? ['button: ' + button(m.button)] : [], m.say ? ['say: ' + m.say.text] : [], m.end ? ['end: ' + m.end.page.replace(/\d{13}/, 'ID')] : []);
function differ(what, got, want) {
  for (let i = 0; i < Math.max(got.length, want.length); i++) if (got[i] !== want[i]) return [what + ' ' + i + ':\n      ' + got[i] + '\n  not ' + want[i]];
  return [];
}

// ── The words, state by state ── S numbers the sets as they are written down.
const X = '\u00d7';
const S = (...a) => '  ' + a.map((t, i) => (i + 1) + ' ' + t).join(' | ');
const n = (k, t) => Array.from({ length: k }, () => t);
const BENCH = (state, did) => 'Bench Press | ' + state + ' | Main lift | Last time 185 lb \u00d7 5 | 4 sets of 4, 195 lb' + (did ? ' | did ' + did : '');
const B = '195 lb \u00d7 4', BEAT = 'done 195 lb \u00d7 4 *Record';
const BENCH_DONE = [BENCH('done', '4 sets of 4, 195 lb'), S(BEAT, ...n(3, 'done ' + B))];
const PRESS = ['Overhead Press | todo | - | Last time 115 lb \u00d7 5 | 3 sets of 6, 115 lb', S(...n(3, 'todo 115 lb \u00d7 6'))];
const PRESS_NOW = ['Overhead Press | now | - | Last time 115 lb \u00d7 5 | 3 sets of 6, 115 lb', S('now 115 lb \u00d7 6', ...n(2, 'todo 115 lb \u00d7 6'))];
const PRESS_DONE = ['Overhead Press | done | - | Last time 115 lb \u00d7 5 | 3 sets of 6, 115 lb | did 3 sets of 6, 115 lb', S(...n(3, 'done 115 lb \u00d7 6'))];
const INCLINE = ['Incline Dumbbell Press | todo | - | Last time 55 lb \u00d7 10 | 3 sets of 10, 60 lb', S(...n(3, 'todo 60 lb \u00d7 10'))];
const INCLINE_NOW = ['Incline Dumbbell Press | now | - | Last time 55 lb \u00d7 10 | 3 sets of 10, 60 lb', S('now 60 lb \u00d7 10', ...n(2, 'todo 60 lb \u00d7 10'))];
const INCLINE_DONE = ['Incline Dumbbell Press | done | - | Last time 55 lb \u00d7 10 | 3 sets of 10, 60 lb | did 3 sets of 10, 60 lb', S(...n(3, 'done 60 lb \u00d7 10'))];
const FLY = (state, did, ...sets) => ['Cable Fly | ' + state + ' | - | Last time 35 lb \u00d7 12 | 3 sets of 12, 35 lb | ' + (did ? 'did ' + did : '-') + ' | Back to back with Triceps Pushdown (a)', S(...sets.map((t) => t + ' 35 lb \u00d7 12'))];
const TRI = (state, did, ...sets) => ['Triceps Pushdown | ' + state + ' | - | Last time 50 lb \u00d7 12 | 3 sets of 12, 55 lb | ' + (did ? 'did ' + did : '-') + ' | Back to back with Cable Fly (b)', S(...sets.map((t) => t + ' 55 lb \u00d7 12'))];
const FLY0 = FLY('todo', '', 'todo', 'todo', 'todo'), TRI0 = TRI('todo', '', 'todo', 'todo', 'todo');
const AT = (set, w) => 'at: Bench Press ' + set + ' | Set ' + (set + 1) + ' of 4 | ' + (w || 195) + ' lb by 5, bar 45 | 4 reps by 1';
const SKIP = 'button: Skip rest > act:rest.skip value:ENDS';
const OFFER = 'offer: A buzz when your rest is over, even with the screen off? | Allow > act:alerts value:yes | Not now > act:alerts value:no';
const head = (t, state) => 'Push day | ' + (state || 'open') + ' | ' + t + ' sets | full';
const WANT = {
  first: [head('0 of 16'), AT(0), BENCH('now'), '  warm: 45 lb \u00d7 10, 80 lb \u00d7 5, 115 lb \u00d7 3, 155 lb \u00d7 1', S('now ' + B, ...n(3, 'todo ' + B))].concat(PRESS, INCLINE, FLY0, TRI0, 'button: Log set 1 > act:log'),
  record: [head('1 of 16'), AT(1), BENCH('now'), S(BEAT, 'now ' + B, ...n(2, 'todo ' + B))].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: set 2 of 4 | 195 lb \u00d7 4 | Record: 195 lb \u00d7 4. Your best was 190 lb.', 'ask: Bench Press 0 | 8', OFFER, SKIP, 'say: Set 1 logged. A record. Rest 2 minutes 30.'),
  resting: [head('2 of 16'), AT(2), BENCH('now'), S(BEAT, 'done ' + B, 'now ' + B, 'todo ' + B)].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: set 3 of 4 | 195 lb \u00d7 4', 'ask: Bench Press 1 | 8', SKIP, 'say: Set 2 logged. Rest 2 minutes 30.'),
  answered: [head('2 of 16'), AT(2), BENCH('now'), S(BEAT, 'done ' + B, 'now ' + B, 'todo ' + B)].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: set 3 of 4 | 195 lb \u00d7 4', 'ask: Bench Press 1 | 9 | You had 1 left', SKIP, 'say: Set 2 logged. Rest 2 minutes 30.'),
  changed: [head('1 of 16'), AT(1, 200), BENCH('now'), S(BEAT, 'now 200 lb \u00d7 4', ...n(2, 'todo 200 lb \u00d7 4'))].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: set 2 of 4 | 200 lb \u00d7 4 | Record: 195 lb \u00d7 4. Your best was 190 lb.', 'ask: Bench Press 0 | 8', OFFER, SKIP, 'say: Set 1 logged. A record. Rest 2 minutes 30.'),
  'next-lift': [head('4 of 16'), 'at: Overhead Press 0 | Set 1 of 3 | 115 lb by 5, bar 45 | 6 reps by 1'].concat(BENCH_DONE, PRESS_NOW, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: Overhead Press | 115 lb \u00d7 6', 'ask: Bench Press 3 | 8', SKIP, 'say: Set 4 logged. Rest 2 minutes 30.'),
  'pair-a': [head('13 of 16'), 'at: Triceps Pushdown 1 | Set 2 of 3 | 55 lb by 2.5 | 12 reps by 1'].concat(BENCH_DONE, PRESS_DONE, INCLINE_DONE, FLY('todo', '', 'done', 'done', 'todo'), TRI('now', '', 'done', 'now', 'todo'),
    'ask: Cable Fly 1 | 9', 'button: Log set 2 > act:log', 'say: Set 2 logged. Next: Triceps Pushdown.'),
  'pair-b': [head('14 of 16'), 'at: Cable Fly 2 | Set 3 of 3 | 35 lb by 2.5 | 12 reps by 1'].concat(BENCH_DONE, PRESS_DONE, INCLINE_DONE, FLY('now', '', 'done', 'done', 'now'), TRI('todo', '', 'done', 'done', 'todo'),
    'rest: 90 | Next: Cable Fly | 35 lb \u00d7 12', 'ask: Triceps Pushdown 1 | 9', SKIP, 'say: Set 2 logged. Rest 1 minute 30.'),
  done: [head('16 of 16')].concat(BENCH_DONE, PRESS_DONE, INCLINE_DONE, FLY('done', '3 sets of 12, 35 lb', ...n(3, 'done')), TRI('done', '3 sets of 12, 55 lb', ...n(3, 'done')),
    'ask: Triceps Pushdown 2 | 9', 'button: Finish workout > act:finish', 'say: Set 3 logged. That was the last one.'),
  // ── Out of the ordinary ──
  skipped: [head('5 of 13'), 'at: Overhead Press 1 | Set 2 of 3 | 115 lb by 5, bar 45 | 6 reps by 1'].concat(BENCH_DONE, PRESS_NOW[0], S('done 115 lb \u00d7 6', 'now 115 lb \u00d7 6', 'todo 115 lb \u00d7 6'),
    INCLINE[0].replace('todo', 'out'), INCLINE[1], FLY0, TRI0, 'button: Log set 2 > act:log'),
  taken: [head('5 of 16'), 'at: Overhead Press 1 | Set 2 of 3 | 115 lb by 5, bar 45 | 6 reps by 1'].concat(BENCH_DONE, PRESS_NOW[0], S('done 115 lb \u00d7 6', 'now 115 lb \u00d7 6', 'todo 115 lb \u00d7 6'),
    INCLINE, FLY0, TRI0, 'button: Log set 2 > act:log'),
  'passed-over': [head('13 of 16'), 'at: Incline Dumbbell Press 0 | Set 1 of 3 | 60 lb by 2.5, in each hand | 10 reps by 1'].concat(BENCH_DONE, PRESS_DONE, INCLINE_NOW, FLY('done', '3 sets of 12, 35 lb', ...n(3, 'done')), TRI('done', '3 sets of 12, 55 lb', ...n(3, 'done')),
    'button: Log set 1 > act:log'),
  gone: [head('1 of 16'), 'at: Incline Dumbbell Press 0 | Set 1 of 3 | 60 lb by 2.5, in each hand | 10 reps by 1', BENCH('todo'), S(BEAT, ...n(3, 'todo ' + B))].concat(PRESS, INCLINE_NOW, FLY0, TRI0,
    'rest: 150 | Next: Incline Dumbbell Press | 60 lb \u00d7 10 | Record: 195 lb \u00d7 4. Your best was 190 lb.', 'ask: Bench Press 0 | 8', OFFER, SKIP, 'say: Set 1 logged. A record. Rest 2 minutes 30.'),
  more: [head('4 of 16'), 'at: Bench Press 4 | Set 5 | 195 lb by 5, bar 45 | 4 reps by 1', BENCH('now'), S(BEAT, ...n(3, 'done ' + B), 'now ' + B + ' extra')].concat(PRESS, INCLINE, FLY0, TRI0, 'button: Log set 5 > act:log'),
  'more-logged': [head('5 of 17'), 'at: Overhead Press 0 | Set 1 of 3 | 115 lb by 5, bar 45 | 6 reps by 1', BENCH('done', '5 sets of 4, 195 lb'), S(BEAT, ...n(3, 'done ' + B), 'done ' + B + ' extra')].concat(PRESS_NOW, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: Overhead Press | 115 lb \u00d7 6', 'ask: Bench Press 4 | 8', SKIP, 'say: Set 5 logged. Rest 2 minutes 30.'),
  // 190 is no record any more, so the second set is the one that beats it
  fixed: [head('2 of 16'), AT(2), BENCH('now'), S('done 190 lb \u00d7 5', BEAT, 'now ' + B, 'todo ' + B)].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: set 3 of 4 | 195 lb \u00d7 4 | Record: 195 lb \u00d7 4. Your best was 190 lb.', 'ask: Bench Press 1 | 8', SKIP, 'say: Set 2 logged. Rest 2 minutes 30.'),
  // the first of two taken out: the one left is set 1, and the clock it started runs on
  removed: [head('1 of 16'), AT(1), BENCH('now'), S(BEAT, 'now ' + B, ...n(2, 'todo ' + B))].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: set 2 of 4 | 195 lb \u00d7 4 | Record: 195 lb \u00d7 4. Your best was 190 lb.', 'ask: Bench Press 0 | 8', OFFER, SKIP, 'say: Set 2 logged. Rest 2 minutes 30.'),
  easy: [head('0 of 16'), AT(0) + ' | Last time this felt easy. [Try 200 lb > act:try:Bench Press]', BENCH('now').replace('185 lb \u00d7 5', '195 lb \u00d7 4'), '  warm: 45 lb \u00d7 10, 80 lb \u00d7 5, 115 lb \u00d7 3, 155 lb \u00d7 1', S('now ' + B, ...n(3, 'todo ' + B))]
    .concat([PRESS, INCLINE, FLY0, TRI0].reduce((a, x) => a.concat(x), []).map((t) => t.replace(/Last time \d+ lb \u00d7 \d+/, 'First time')), 'button: Log set 1 > act:log'),
  // 195, 185, 115, 60, 55, 35 and 50 lb to the nearest half kilo
  kg: [head('1 of 16'), 'at: Bench Press 1 | Set 2 of 4 | 88.5 kg by 2.5, bar 20 | 4 reps by 1', 'Bench Press | now | Main lift | Last time 84 kg \u00d7 5 | 4 sets of 4, 88.5 kg', S('done 88.5 kg \u00d7 4 *Record', 'now 88.5 kg \u00d7 4', ...n(2, 'todo 88.5 kg \u00d7 4')),
    'Overhead Press | todo | - | Last time 52 kg \u00d7 5 | 3 sets of 6, 52 kg', S(...n(3, 'todo 52 kg \u00d7 6')), 'Incline Dumbbell Press | todo | - | Last time 25 kg \u00d7 10 | 3 sets of 10, 27 kg', S(...n(3, 'todo 27 kg \u00d7 10')),
    'Cable Fly | todo | - | Last time 16 kg \u00d7 12 | 3 sets of 12, 16 kg | - | Back to back with Triceps Pushdown (a)', S(...n(3, 'todo 16 kg \u00d7 12')),
    'Triceps Pushdown | todo | - | Last time 22.5 kg \u00d7 12 | 3 sets of 12, 25 kg | - | Back to back with Cable Fly (b)', S(...n(3, 'todo 25 kg \u00d7 12')),
    'rest: 150 | Next: set 2 of 4 | 88.5 kg \u00d7 4 | Record: 88.5 kg \u00d7 4. Your best was 86 kg.', 'ask: Bench Press 0 | 8', OFFER, SKIP, 'say: Set 1 logged. A record. Rest 2 minutes 30.'],
};
WANT.lime = WANT.first;
// The day of odd lifts, each as it stands before anything is done on it.
const CURL = ['Dumbbell Curl | todo | - | First time | 2 sets of 8 to 10, 30 lb', S(...n(2, 'todo 30 lb \u00d7 8 to 10'))];
const CALF = ['Calf Raise | todo | - | First time | 2 sets to the limit, 135 lb', S(...n(2, 'todo 135 lb to the limit'))];
const SQUAT = ['Back Squat | todo | - | First time | 3 sets: 3, 8, 8 at 225 to 185 lb', S('todo 225 lb \u00d7 3', 'todo 185 lb \u00d7 8', 'todo 185 lb \u00d7 8')];
const PLANK = ['Plank | todo | - | Last time 40 s | 2 sets of 45 s', S(...n(2, 'todo 45 s'))];
const PULLUP = ['Pull Up | todo | - | Last time 10 reps | 3 sets of 8, body weight', S(...n(3, 'todo 8 reps'))];
const CARRY = ['Farmer Carry | todo | - | Last time 70 lb \u00d7 40 | 2 sets of 40, 70 lb', S(...n(2, 'todo 70 lb \u00d7 40'))];
const FACE = ['Face Pull | todo | - | First time | 1 set of 15', S('todo 15 reps')];
const now = (l, ...sets) => [l[0].replace('| todo |', '| now |'), sets.length ? S(...sets) : l[1].replace('todo', 'now')];
Object.assign(WANT, {
  odd: [head('0 of 15'), 'at: Dumbbell Curl 0 | Set 1 of 2 | 30 lb by 2.5, in each hand | 8 reps by 1, goal 8 to 10'].concat(now(CURL, 'now 30 lb \u00d7 8', 'todo 30 lb \u00d7 8 to 10'), CALF, SQUAT, PLANK, PULLUP, CARRY, FACE, 'button: Log set 1 > act:log'),
  'odd-limit': [head('0 of 15'), 'at: Calf Raise 0 | Set 1 of 2 | 135 lb by 2.5 | none reps by 1, goal to the limit'].concat(CURL, now(CALF), SQUAT, PLANK, PULLUP, CARRY, FACE, 'button: Log set 1 > act:log'),
  'odd-sets': [head('1 of 15'), 'at: Back Squat 1 | Set 2 of 3 | 185 lb by 5, bar 45 | 8 reps by 1'].concat(CURL, CALF, now(SQUAT, 'done 225 lb \u00d7 3', 'now 185 lb \u00d7 8', 'todo 185 lb \u00d7 8'), PLANK, PULLUP, CARRY, FACE,
    'rest: 90 | Next: set 2 of 3 | 185 lb \u00d7 8', 'ask: Back Squat 0 | 7', OFFER, SKIP, 'say: Set 1 logged. Rest 1 minute 30.'),
  'odd-held': [head('1 of 15'), 'at: Plank 1 | Set 2 of 2 | Body weight by 2.5 | 45 seconds by 5'].concat(CURL, CALF, SQUAT, now(PLANK, 'done 45 s', 'now 45 s'), PULLUP, CARRY, FACE,
    'rest: 90 | Next: set 2 of 2 | 45 s', OFFER, SKIP, 'say: Set 1 logged. Rest 1 minute 30.'),
  'odd-body': [head('2 of 15'), 'at: Pull Up 2 | Set 3 of 3 | +10 lb by 2.5 | 8 reps by 1'].concat(CURL, CALF, SQUAT, PLANK, now(PULLUP, 'done 8 reps', 'done +10 lb \u00d7 6 *Record', 'now +10 lb \u00d7 8'), CARRY, FACE,
    'rest: 90 | Next: set 3 of 3 | +10 lb \u00d7 8 | Record: +10 lb \u00d7 6. Never with a load before.', 'ask: Pull Up 1 | 7', SKIP, 'say: Set 2 logged. A record. Rest 1 minute 30.'),
  'odd-carry': [head('0 of 15'), 'at: Farmer Carry 0 | Set 1 of 2 | 70 lb by 2.5 | 40 by 5'].concat(CURL, CALF, SQUAT, PLANK, PULLUP, now(CARRY), FACE, 'button: Log set 1 > act:log'),
  'odd-open': [head('0 of 15'), 'at: Face Pull 0 | Set 1 of 1 | Your load by 2.5 | 15 reps by 1'].concat(CURL, CALF, SQUAT, PLANK, PULLUP, CARRY, now(FACE), 'button: Log set 1 > act:log'),
});

for (const name of Object.keys(WANT)) {
  serial('162 the words: ' + name, () => using(name, async (app, page) => {
    const m = await model(page), bad = differ(name, lines(m), WANT[name]);
    assert(!bad.length, bad.join('\n'));
    if (m.rest) {
      const left = await page.evaluate((e) => e - Date.now(), m.rest.ends);
      assert(left > m.rest.total * 1000 - 20000 && left <= m.rest.total * 1000, name + ': the rest ends ' + left + ' ms from now, of ' + m.rest.total + ' s');
    }
  }));
}
