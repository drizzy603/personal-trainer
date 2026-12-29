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
const goes = (t) => (t ? ' > ' + Object.keys(t).map((k) => k + ':' + (t[k] && t[k].what ? t[k].what + ' ID' : String(t[k]).replace(/^\d{13}$/, 'ENDS'))).join(' ') : '');
const button = (b) => b.title + goes(b.tap);
const load = (l) => (+l.text ? (l.plus ? '+' : '') + l.text + ' ' + l.unit : l.word) + ' by ' + l.step + (l.plates ? ', bar ' + l.plates.bar : '') + (l.each ? ', ' + l.each : '');
const count = (c) => (c.text || 'none') + (c.word ? ' ' + c.word : '') + ' by ' + c.step + (c.goal ? ', goal ' + c.goal : '');
const lines = (m) => [parts([m.title, m.state, m.count.text, m.show && m.show.size, m.watch && m.watch.text])]
  .concat(m.at ? ['at: ' + parts([m.at.lift + ' ' + m.at.set, m.at.title, load(m.at.load), count(m.at.count), m.at.hint && m.at.hint.text + ' [' + button(m.at.hint.button) + ']', m.then])] : [])
  .concat(...m.lifts.map((l) => [parts([l.key, l.state, l.tag, l.last, l.plan, l.did && 'did ' + l.did, l.pair && l.pair.text + ' (' + l.pair.half + ')'])]
    .concat(l.warm ? ['  warm: ' + l.warm.join(', ')] : [], '  ' + l.sets.map((s) => [s.n, s.state, s.text, s.mark && '*' + s.mark, s.extra && 'extra', s.wrist].filter(Boolean).join(' ')).join(' | '))))
  .concat(m.rest ? ['rest: ' + parts([m.rest.total, m.rest.head, m.rest.text, m.rest.after !== m.at.lift && 'after ' + m.rest.after])] : [],
    m.record ? ['record: ' + parts([m.record.title, m.record.text])] : [],
    m.ask ? ['ask: ' + parts([m.ask.lift + ' ' + m.ask.set, m.ask.chosen, m.ask.said, m.ask.text !== 'How many more could you have done?' && m.ask.text])] : [],
    m.offer ? ['offer: ' + parts([m.offer.text, button(m.offer.yes), button(m.offer.no)])] : [],
    m.button ? ['button: ' + button(m.button)] : [], m.say ? ['say: ' + m.say.text] : [], m.end ? page(m.end.page) : []);
// The summary, a block a line, an exercise a line.
const page = (p) => ['page: ' + p.title].concat(p.line ? 'under: ' + p.line.text : [], ...p.blocks.map((b) => ({
  line: () => ['line: ' + b.text + (b.tick ? ' [tick]' : '')],
  facts: () => [(b.big ? 'big ' : '') + 'facts: ' + b.facts.map((f) => f.join(' ')).concat(b.note ? (b.up ? '+ ' : '') + b.note : []).join(' | ')],
  records: () => b.records.map((r) => 'record: ' + parts([r.title, r.text, r.note])),
  rows: () => b.rows.map((r) => 'row ' + (b.head || '-') + ': ' + parts([r.title, r.value, r.sub])),
  ask: () => ['ask: ' + parts([b.text, b.note, b.first && button(b.first), b.quiet && button(b.quiet)])],
  coach: () => ['coach: ' + parts([b.head, b.text, b.busy && 'busy'])],
  exercises: () => b.rows.map((r) => (r.joined ? '+ ' : '') + parts([r.title, r.num ? r.num + ' ' + r.unit : r.word, r.sets, r.tag, r.mark, r.up || r.sub])),
}[b.kind] || (() => ['? ' + b.kind]))()), 'float: ' + button(p.float) + ', ' + button(p.share));
const menu = (rows) => rows.map((r) => r.title + goes(r.tap) + (r.tone ? ' ' + r.tone : '')).join(' | ');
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
const FLY = (state, did, ...sets) => ['Cable Fly | ' + state + ' | - | Last time 35 lb \u00d7 12 | 3 sets of 12, 35 lb | ' + (did ? 'did ' + did : '-') + ' | Superset with Triceps Pushdown (a)', S(...sets.map((t) => t + ' 35 lb \u00d7 12'))];
const TRI = (state, did, ...sets) => ['Triceps Pushdown | ' + state + ' | - | Last time 50 lb \u00d7 12 | 3 sets of 12, 55 lb | ' + (did ? 'did ' + did : '-') + ' | Superset with Cable Fly (b)', S(...sets.map((t) => t + ' 55 lb \u00d7 12'))];
const FLY0 = FLY('todo', '', 'todo', 'todo', 'todo'), TRI0 = TRI('todo', '', 'todo', 'todo', 'todo');
const AT = (set, w, hint) => 'at: Bench Press ' + set + ' | Set ' + (set + 1) + ' of 4 | ' + (w || 195) + ' lb by 5, bar 45 | 4 reps by 1 | ' + (hint || '-') + ' | Next: Overhead Press';
const WHOSE = (l) => ' | - | ' + l + '. How many more could you have done?';   // one of a pair is named
const SKIP = 'button: Skip rest > act:rest.skip value:ENDS';
const OFFER = 'offer: A buzz when your rest is over, even with the screen off? | Allow > act:alerts value:yes | Not now > act:alerts value:no';
const head = (t, state) => 'Push day | ' + (state || 'open') + ' | ' + t + ' sets | full';
const WANT = {
  first: [head('0 of 16'), AT(0), BENCH('now'), '  warm: 45 lb \u00d7 10, 80 lb \u00d7 5, 115 lb \u00d7 3, 155 lb \u00d7 1', S('now ' + B, ...n(3, 'todo ' + B))].concat(PRESS, INCLINE, FLY0, TRI0, 'button: Log set 1 > act:log'),
  record: [head('1 of 16'), AT(1), BENCH('now'), S(BEAT, 'now ' + B, ...n(2, 'todo ' + B))].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: Bench Press, set 2 of 4 | 195 lb \u00d7 4', 'record: Record | 195 lb \u00d7 4. Your best was 190 lb.', 'ask: Bench Press 0 | 8', OFFER, SKIP, 'say: Set 1 logged. A record. Rest 2 minutes 30.'),
  resting: [head('2 of 16'), AT(2), BENCH('now'), S(BEAT, 'done ' + B, 'now ' + B, 'todo ' + B)].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: Bench Press, set 3 of 4 | 195 lb \u00d7 4', 'ask: Bench Press 1 | 8', SKIP, 'say: Set 2 logged. Rest 2 minutes 30.'),
  answered: [head('2 of 16'), AT(2), BENCH('now'), S(BEAT, 'done ' + B, 'now ' + B, 'todo ' + B)].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: Bench Press, set 3 of 4 | 195 lb \u00d7 4', 'ask: Bench Press 1 | 9 | You had 1 left', SKIP, 'say: Set 2 logged. Rest 2 minutes 30.'),
  changed: [head('1 of 16'), AT(1, 200), BENCH('now'), S(BEAT, 'now 200 lb \u00d7 4', ...n(2, 'todo 200 lb \u00d7 4'))].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: Bench Press, set 2 of 4 | 200 lb \u00d7 4', 'record: Record | 195 lb \u00d7 4. Your best was 190 lb.', 'ask: Bench Press 0 | 8', OFFER, SKIP, 'say: Set 1 logged. A record. Rest 2 minutes 30.'),
  'next-lift': [head('4 of 16'), 'at: Overhead Press 0 | Set 1 of 3 | 115 lb by 5, bar 45 | 6 reps by 1 | - | Next: Incline Dumbbell Press'].concat(BENCH_DONE, PRESS_NOW, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: Overhead Press, set 1 of 3 | 115 lb \u00d7 6 | after Bench Press', 'ask: Bench Press 3 | 8', SKIP, 'say: Set 4 logged. Rest 2 minutes 30.'),
  'pair-a': [head('13 of 16'), 'at: Triceps Pushdown 1 | Set 2 of 3 | 55 lb by 2.5 | 12 reps by 1'].concat(BENCH_DONE, PRESS_DONE, INCLINE_DONE, FLY('todo', '', 'done', 'done', 'todo'), TRI('now', '', 'done', 'now', 'todo'),
    'button: Log Triceps Pushdown, set 2 > act:log', 'say: Cable Fly, set 2 logged. Next: Triceps Pushdown.'),
  'pair-b': [head('14 of 16'), 'at: Cable Fly 2 | Set 3 of 3 | 35 lb by 2.5 | 12 reps by 1'].concat(BENCH_DONE, PRESS_DONE, INCLINE_DONE, FLY('now', '', 'done', 'done', 'now'), TRI('todo', '', 'done', 'done', 'todo'),
    'rest: 90 | Next: Cable Fly, set 3 of 3 | 35 lb \u00d7 12 | after Triceps Pushdown', 'ask: Cable Fly 1 | 9' + WHOSE('Cable Fly'), SKIP, 'say: Triceps Pushdown, set 2 logged. Rest 1 minute 30.'),
  done: [head('16 of 16')].concat(BENCH_DONE, PRESS_DONE, INCLINE_DONE, FLY('done', '3 sets of 12, 35 lb', ...n(3, 'done')), TRI('done', '3 sets of 12, 55 lb', ...n(3, 'done')),
    'ask: Cable Fly 2 | 9' + WHOSE('Cable Fly'), 'button: Finish workout > act:finish', 'say: Triceps Pushdown, set 3 logged. That was the last one.'),
  // ── Out of the ordinary ──
  skipped: [head('5 of 13'), 'at: Overhead Press 1 | Set 2 of 3 | 115 lb by 5, bar 45 | 6 reps by 1 | - | Next: Cable Fly'].concat(BENCH_DONE, PRESS_NOW[0], S('done 115 lb \u00d7 6', 'now 115 lb \u00d7 6', 'todo 115 lb \u00d7 6'),
    INCLINE[0].replace('todo', 'out'), INCLINE[1], FLY0, TRI0, 'button: Log set 2 > act:log'),
  // taken up again, it is the next one
  taken: [head('5 of 16'), 'at: Incline Dumbbell Press 0 | Set 1 of 3 | 60 lb by 2.5, in each hand | 10 reps by 1 | - | Next: Cable Fly'].concat(BENCH_DONE, PRESS[0], S('done 115 lb \u00d7 6', 'todo 115 lb \u00d7 6', 'todo 115 lb \u00d7 6'),
    INCLINE_NOW, FLY0, TRI0, 'button: Log set 1 > act:log'),
  'passed-over': [head('13 of 16'), 'at: Incline Dumbbell Press 0 | Set 1 of 3 | 60 lb by 2.5, in each hand | 10 reps by 1'].concat(BENCH_DONE, PRESS_DONE, INCLINE_NOW, FLY('done', '3 sets of 12, 35 lb', ...n(3, 'done')), TRI('done', '3 sets of 12, 55 lb', ...n(3, 'done')),
    'button: Log set 1 > act:log'),
  gone: [head('1 of 16'), 'at: Incline Dumbbell Press 0 | Set 1 of 3 | 60 lb by 2.5, in each hand | 10 reps by 1 | - | Next: Cable Fly', BENCH('todo'), S(BEAT, ...n(3, 'todo ' + B))].concat(PRESS, INCLINE_NOW, FLY0, TRI0,
    'rest: 150 | Next: Incline Dumbbell Press, set 1 of 3 | 60 lb \u00d7 10 | after Bench Press', 'record: Record, Bench Press | 195 lb \u00d7 4. Your best was 190 lb.', 'ask: Bench Press 0 | 8', OFFER, SKIP, 'say: Set 1 logged. A record. Rest 2 minutes 30.'),
  more: [head('4 of 16'), 'at: Bench Press 4 | Set 5 | 195 lb by 5, bar 45 | 4 reps by 1 | - | Next: Overhead Press', BENCH('now'), S(BEAT, ...n(3, 'done ' + B), 'now ' + B + ' extra')].concat(PRESS, INCLINE, FLY0, TRI0, 'button: Log set 5 > act:log'),
  'more-logged': [head('5 of 17'), 'at: Overhead Press 0 | Set 1 of 3 | 115 lb by 5, bar 45 | 6 reps by 1 | - | Next: Incline Dumbbell Press', BENCH('done', '5 sets of 4, 195 lb'), S(BEAT, ...n(3, 'done ' + B), 'done ' + B + ' extra')].concat(PRESS_NOW, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: Overhead Press, set 1 of 3 | 115 lb \u00d7 6 | after Bench Press', 'ask: Bench Press 4 | 8', SKIP, 'say: Set 5 logged. Rest 2 minutes 30.'),
  // 190 is no record any more, so the second set is the one that beats it
  fixed: [head('2 of 16'), AT(2), BENCH('now'), S('done 190 lb \u00d7 5', BEAT, 'now ' + B, 'todo ' + B)].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: Bench Press, set 3 of 4 | 195 lb \u00d7 4', 'record: Record | 195 lb \u00d7 4. Your best was 190 lb.', 'ask: Bench Press 1 | 8', SKIP, 'say: Set 2 logged. Rest 2 minutes 30.'),
  // the first of two taken out: the one left is set 1, and the clock it started runs on
  removed: [head('1 of 16'), AT(1), BENCH('now'), S(BEAT, 'now ' + B, ...n(2, 'todo ' + B))].concat(PRESS, INCLINE, FLY0, TRI0,
    'rest: 150 | Next: Bench Press, set 2 of 4 | 195 lb \u00d7 4', 'record: Record | 195 lb \u00d7 4. Your best was 190 lb.', 'ask: Bench Press 0 | 8', OFFER, SKIP, 'say: Set 2 logged. Rest 2 minutes 30.'),
  easy: [head('0 of 16'), AT(0, 195, 'Last time this felt easy. [Try 200 lb > act:try:Bench Press]'), BENCH('now').replace('185 lb \u00d7 5', '195 lb \u00d7 4'), '  warm: 45 lb \u00d7 10, 80 lb \u00d7 5, 115 lb \u00d7 3, 155 lb \u00d7 1', S('now ' + B, ...n(3, 'todo ' + B))]
    .concat([PRESS, INCLINE, FLY0, TRI0].reduce((a, x) => a.concat(x), []).map((t) => t.replace(/Last time \d+ lb \u00d7 \d+/, 'First time')), 'button: Log set 1 > act:log'),
  // 195, 185, 115, 60, 55, 35 and 50 lb to the nearest half kilo
  kg: [head('1 of 16'), 'at: Bench Press 1 | Set 2 of 4 | 88.5 kg by 2.5, bar 20 | 4 reps by 1 | - | Next: Overhead Press', 'Bench Press | now | Main lift | Last time 84 kg \u00d7 5 | 4 sets of 4, 88.5 kg', S('done 88.5 kg \u00d7 4 *Record', 'now 88.5 kg \u00d7 4', ...n(2, 'todo 88.5 kg \u00d7 4')),
    'Overhead Press | todo | - | Last time 52 kg \u00d7 5 | 3 sets of 6, 52 kg', S(...n(3, 'todo 52 kg \u00d7 6')), 'Incline Dumbbell Press | todo | - | Last time 25 kg \u00d7 10 | 3 sets of 10, 27 kg', S(...n(3, 'todo 27 kg \u00d7 10')),
    'Cable Fly | todo | - | Last time 16 kg \u00d7 12 | 3 sets of 12, 16 kg | - | Superset with Triceps Pushdown (a)', S(...n(3, 'todo 16 kg \u00d7 12')),
    'Triceps Pushdown | todo | - | Last time 22.5 kg \u00d7 12 | 3 sets of 12, 25 kg | - | Superset with Cable Fly (b)', S(...n(3, 'todo 25 kg \u00d7 12')),
    'rest: 150 | Next: Bench Press, set 2 of 4 | 88.5 kg \u00d7 4', 'record: Record | 88.5 kg \u00d7 4. Your best was 86 kg.', 'ask: Bench Press 0 | 8', OFFER, SKIP, 'say: Set 1 logged. A record. Rest 2 minutes 30.'],
};
WANT.lime = WANT.first;
WANT.renamed = ['Chest + Shoulders | open | 0 of 16 sets | full'].concat(WANT.first.slice(1));
WANT['pair-half'] = [head('11 of 13'), 'at: Cable Fly 1 | Set 2 of 3 | 35 lb by 2.5 | 12 reps by 1'].concat(BENCH_DONE, PRESS_DONE, INCLINE_DONE,
  ['Cable Fly | now | - | Last time 35 lb \u00d7 12 | 3 sets of 12, 35 lb', S('done 35 lb \u00d7 12', 'now 35 lb \u00d7 12', 'todo 35 lb \u00d7 12'), 'Triceps Pushdown | out | - | Last time 50 lb \u00d7 12 | 3 sets of 12, 55 lb', S(...n(3, 'todo 55 lb \u00d7 12'))],
  'rest: 90 | Next: Cable Fly, set 2 of 3 | 35 lb \u00d7 12', 'ask: Cable Fly 0 | 9', SKIP, 'say: Set 1 logged. Rest 1 minute 30.');
WANT.watch = [head('2 of 16') + ' | Your watch is logging this workout.', AT(2), BENCH('now'), S(BEAT + ' From your watch', 'done ' + B + ' From your watch', 'now ' + B, 'todo ' + B)].concat(PRESS, INCLINE, FLY0, TRI0, 'button: Take over from your watch > act:takeover');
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
  odd: [head('0 of 15'), 'at: Dumbbell Curl 0 | Set 1 of 2 | 30 lb by 2.5, in each hand | 8 reps by 1, goal 8 to 10 | - | Next: Calf Raise'].concat(now(CURL, 'now 30 lb \u00d7 8', 'todo 30 lb \u00d7 8 to 10'), CALF, SQUAT, PLANK, PULLUP, CARRY, FACE, 'button: Log set 1 > act:log'),
  'odd-limit': [head('0 of 15'), 'at: Calf Raise 0 | Set 1 of 2 | 135 lb by 2.5 | none reps by 1, goal to the limit | - | Next: Back Squat'].concat(CURL, now(CALF), SQUAT, PLANK, PULLUP, CARRY, FACE, 'button: Log set 1 > act:log'),
  'odd-sets': [head('1 of 15'), 'at: Back Squat 1 | Set 2 of 3 | 185 lb by 5, bar 45 | 8 reps by 1 | - | Next: Plank'].concat(CURL, CALF, now(SQUAT, 'done 225 lb \u00d7 3', 'now 185 lb \u00d7 8', 'todo 185 lb \u00d7 8'), PLANK, PULLUP, CARRY, FACE,
    'rest: 90 | Next: Back Squat, set 2 of 3 | 185 lb \u00d7 8', 'ask: Back Squat 0 | 7', OFFER, SKIP, 'say: Set 1 logged. Rest 1 minute 30.'),
  'odd-held': [head('1 of 15'), 'at: Plank 1 | Set 2 of 2 | Body weight by 2.5 | 45 seconds by 5 | - | Next: Pull Up'].concat(CURL, CALF, SQUAT, now(PLANK, 'done 45 s', 'now 45 s'), PULLUP, CARRY, FACE,
    'rest: 90 | Next: Plank, set 2 of 2 | 45 s', OFFER, SKIP, 'say: Set 1 logged. Rest 1 minute 30.'),
  'odd-body': [head('2 of 15'), 'at: Pull Up 2 | Set 3 of 3 | +10 lb by 2.5 | 8 reps by 1 | - | Next: Farmer Carry'].concat(CURL, CALF, SQUAT, PLANK, now(PULLUP, 'done 8 reps', 'done +10 lb \u00d7 6 *Record', 'now +10 lb \u00d7 8'), CARRY, FACE,
    'rest: 90 | Next: Pull Up, set 3 of 3 | +10 lb \u00d7 8', 'record: Record | +10 lb \u00d7 6. Never with a load before.', 'ask: Pull Up 1 | 7', SKIP, 'say: Set 2 logged. A record. Rest 1 minute 30.'),
  'odd-carry': [head('0 of 15'), 'at: Farmer Carry 0 | Set 1 of 2 | 70 lb by 2.5 | 40 by 5 | - | Next: Face Pull'].concat(CURL, CALF, SQUAT, PLANK, PULLUP, now(CARRY), FACE, 'button: Log set 1 > act:log'),
  'odd-open': [head('0 of 15'), 'at: Face Pull 0 | Set 1 of 1 | Your load by 2.5 | 15 reps by 1 | - | Next: Dumbbell Curl'].concat(CURL, CALF, SQUAT, PLANK, PULLUP, CARRY, now(FACE), 'button: Log set 1 > act:log'),
});

// ── The end ── 3,120 + 2,070 + 1,800 + 1,260 + 1,980 lb = 10,230 lb, 95 more than the Monday before; one bench press at 190 lb
// was the best. The training days' hour: the two workouts on file ended at 18:00, so they began at 17:15 or so, and so did this
// one at 17:42; an hour before that.
const NUDGE = 'ask: A nudge on training days, at 4 PM? | One notification, only on days with a workout planned. | Turn it on > act:nudge value:yes | Not now > act:nudge value:no';
const FLOAT = 'float: Done > act:done, Share > share:workout ID';
const RECORD = 'coach: Coach | A record on Bench Press. Rest well before you lift that heavy again.';
const LIST = ['Bench Press | 195 lb | 4 sets of 4 | Main lift | Record | Up 10 lb on last time', 'Overhead Press | 115 lb | 3 sets of 6 | - | - | 1 more rep than last time'];
const REST = ['Incline Dumbbell Press | 60 lb | 3 sets of 10 | - | - | Up 5 lb on last time', 'Cable Fly | 35 lb | 3 sets of 12 | - | - | Same as last time', '+ Triceps Pushdown | 55 lb | 3 sets of 12 | - | - | Up 5 lb on last time'];
const ended = (t) => 'Push day | end | ' + t + ' sets | full';
Object.assign(WANT, {
  'all-done': WANT.done,
  end: [ended('16 of 16'), 'page: Push day done', 'under: 1 of 5 workouts this week', 'big facts: 48 minutes | 16 sets | 10,230 lb lifted | + 1% more than last time', 'record: Record, Bench Press | 195 lb \u00d7 4 | Your best was 190 lb.', RECORD, NUDGE].concat(LIST, REST, FLOAT),
  'end-kg': [ended('16 of 16'), 'page: Push day done', 'under: 1 of 5 workouts this week', 'big facts: 48 minutes | 16 sets | 4,640 kg lifted | + 1% more than last time', 'record: Record, Bench Press | 88.5 kg \u00d7 4 | Your best was 86 kg.', RECORD, NUDGE,
    'Bench Press | 88.5 kg | 4 sets of 4 | Main lift | Record | Up 4.5 kg on last time', 'Overhead Press | 52 kg | 3 sets of 6 | - | - | 1 more rep than last time', 'Incline Dumbbell Press | 27 kg | 3 sets of 10 | - | - | Up 2 kg on last time',
    'Cable Fly | 16 kg | 3 sets of 12 | - | - | Same as last time', '+ Triceps Pushdown | 25 kg | 3 sets of 12 | - | - | Up 2.5 kg on last time', FLOAT],
  // seven of sixteen: 5,190 lb, and too short for a length
  'end-early': [ended('7 of 7'), 'page: Push day done', 'under: 1 of 5 workouts this week', 'big facts: 7 sets | 5,190 lb lifted | 49% less than last time', 'record: Record, Bench Press | 195 lb \u00d7 4 | Your best was 190 lb.', RECORD, NUDGE].concat(LIST, FLOAT),
  'end-first': [ended('1 of 1').replace('sets', 'set'), 'page: Push day done', 'under: 1 of 5 workouts this week', 'big facts: 1 set | 240 lb lifted', 'coach: Coach | First time on Dumbbell Curl: that is the one to beat.', NUDGE, 'Dumbbell Curl | 30 lb | 1 set of 8 | - | - | First time', FLOAT],
  'end-carry': [ended('4 of 4'), 'page: Push day done', 'under: 1 of 5 workouts this week', 'big facts: 4 sets | 3,280 lb lifted | 68% less than last time', 'record: Record, Bench Press | 205 lb \u00d7 4 | Your best was 190 lb.',
    'ask: Bench Press went 205 lb, the plan said 195 lb. | Carried on, the weeks to come start from there. | Carry it on > act:carry:Bench Press', RECORD, NUDGE, 'Bench Press | 205 lb | 4 sets of 4 | Main lift | Record | Up 20 lb on last time', FLOAT],
  // the page's own words stand until the Coach's have come
  'end-key': [ended('16 of 16'), 'page: Push day done', 'under: 1 of 5 workouts this week', 'big facts: 48 minutes | 16 sets | 10,230 lb lifted | + 1% more than last time', 'record: Record, Bench Press | 195 lb \u00d7 4 | Your best was 190 lb.', RECORD].concat(LIST, REST, FLOAT),
  waiting: ['Push day | waiting | 7 of 16 sets', 'at: Incline Dumbbell Press 0 | Set 1 of 3 | 60 lb by 2.5, in each hand | 10 reps by 1 | - | Next: Cable Fly'].concat(BENCH_DONE, PRESS_DONE, INCLINE_NOW, FLY0, TRI0, 'button: Resume > act:resume'),
});

const quiet = (l) => l.filter((x) => x !== NUDGE);   // asked on an earlier day
WANT['end-renamed'] = quiet(WANT.end).map((l) => l.replace(/^Push day/, 'Chest + Shoulders').replace('page: Push day', 'page: Chest + Shoulders'));
WANT['end-late'] = quiet(WANT.end);
WANT['end-tenth'] = quiet(WANT.end); WANT['end-tenth'].splice(WANT['end-tenth'].indexOf(RECORD), 0, 'line: 10 workouts logged [tick]');
// ── The list of all exercises ── each as one of the Log's own rows: the load large with its sets under it, and beside its name
// how far it is, or what was done last time and what is asked now ('+' before a gain).
const ROW = {
  bench: 'Bench Press | 195 lb | 4 sets of 4 | 185 lb \u00d7 5 last time | + up 10 lb', press: 'Overhead Press | 115 lb | 3 sets of 6 | 115 lb \u00d7 5 last time | + one more rep',
  incline: 'Incline Dumbbell Press | 60 lb | 3 sets of 10 | 55 lb \u00d7 10 last time | + up 5 lb', fly: 'Cable Fly | 35 lb | 3 sets of 12 | 35 lb \u00d7 12 last time | same again',
  tri: 'Triceps Pushdown | 55 lb | 3 sets of 12 | 50 lb \u00d7 12 last time | + up 5 lb',
  curl: 'Dumbbell Curl | 30 lb | 2 sets of 8 to 10 | First time', calf: 'Calf Raise | 135 lb | 2 sets to the limit | First time', squat: 'Back Squat | 225 lb | 3 sets: 3, 8, 8 at 225 to 185 lb | First time',
  plank: 'Plank | Body weight | 2 sets of 45 s | 40 s last time | + 5 s longer', pullup: 'Pull Up | Body weight | 3 sets of 8 | 10 reps last time', carry: 'Farmer Carry | 70 lb | 2 sets of 40 | 70 lb \u00d7 40 last time | same again',
  face: 'Face Pull | Your load | 1 set of 15 | First time',
};
const TOPPED = ' | *Record', OTHERS = [ROW.press, ROW.incline, ROW.fly, ROW.tri], ODDS = [ROW.curl, ROW.calf, ROW.squat, ROW.plank, ROW.pullup, ROW.carry, ROW.face];
const LISTED = {
  first: [ROW.bench].concat(OTHERS),
  record: ['Bench Press | 195 lb | 4 sets of 4 | 1 of 4 sets done | -' + TOPPED].concat(OTHERS),
  changed: ['Bench Press | 200 lb | 4 sets of 4 at 195 to 200 lb | 1 of 4 sets done | -' + TOPPED].concat(OTHERS),
  fixed: ['Bench Press | 195 lb | 4 sets: 5, 4, 4, 4 at 190 to 195 lb | 2 of 4 sets done | -' + TOPPED].concat(OTHERS),
  more: ['Bench Press | 195 lb | 5 sets of 4 | 4 of 5 sets done | -' + TOPPED].concat(OTHERS),
  done: [ROW.bench + TOPPED].concat(OTHERS),
  skipped: [ROW.bench + TOPPED, 'Overhead Press | 115 lb | 3 sets of 6 | 1 of 3 sets done', 'Incline Dumbbell Press | 60 lb | 3 sets of 10 | Skipped', ROW.fly, ROW.tri],
  easy: ['Bench Press | 195 lb | 4 sets of 4 | 195 lb \u00d7 4 last time | same again'].concat(OTHERS.map((t) => t.replace(/(sets of \d+) .*/, '$1 | First time'))),
  kg: ['Bench Press | 88.5 kg | 4 sets of 4 | 1 of 4 sets done | -' + TOPPED, 'Overhead Press | 52 kg | 3 sets of 6 | 52 kg \u00d7 5 last time | + one more rep', 'Incline Dumbbell Press | 27 kg | 3 sets of 10 | 25 kg \u00d7 10 last time | + up 2 kg',
    'Cable Fly | 16 kg | 3 sets of 12 | 16 kg \u00d7 12 last time | same again', 'Triceps Pushdown | 25 kg | 3 sets of 12 | 22.5 kg \u00d7 12 last time | + up 2.5 kg'],
  odd: ODDS,
  'odd-held': ODDS.map((t) => t.replace('40 s last time | + 5 s longer', '1 of 2 sets done')),
  'odd-body': ODDS.map((t) => (t === ROW.pullup ? 'Pull Up | +10 lb | 3 sets: 8, 6, 8 | 2 of 3 sets done | -' + TOPPED : t)),
};
const listed = (l) => parts([l.key, l.row.num ? l.row.num + ' ' + l.row.unit : l.row.word, l.row.sets, l.row.sub, l.row.up && (l.row.gain ? '+ ' : '') + l.row.up, l.row.mark && '*' + l.row.mark]);
for (const name of Object.keys(LISTED)) {
  serial('162 the list, ' + name, () => using(name, async (app, page) => {
    const got = (await model(page)).lifts.map((l) => (l.row ? listed(l) : l.key + ' has no row')), bad = differ(name, got, LISTED[name]);
    assert(!bad.length, bad.join('\n'));
  }));
}

for (const name of Object.keys(WANT)) {
  serial('162 the words: ' + name, () => using(name, async (app, page) => {
    const m = await model(page), bad = differ(name, lines(m), WANT[name]);
    assert(!bad.length, bad.join('\n'));
    if (m.rest) {
      same(name + ': its steps', [m.rest.less, m.rest.more].map((x) => [x.title, x.spoken]), [['\u221215 s', '15 seconds less'], ['+30 s', '30 seconds more']]);
      const left = await page.evaluate((e) => e - Date.now(), m.rest.ends);
      assert(left > m.rest.total * 1000 - 20000 && left <= m.rest.total * 1000, name + ': the rest ends ' + left + ' ms from now, of ' + m.rest.total + ' s');
    }
  }));
}

// ── What the page does with a press ── in the page: __do presses and lets its work come, __yes answers the question asked
// last, __undo the toast's, __kept is what the workout holds, __said the last toast.
const HELP = `
  window.__wait = (ms) => new Promise((ok) => setTimeout(ok, ms || 0));
  window.__do = async (id, value) => { const r = _wkAct(id, value); await __wait(); await __wait(); return r.ok ? 'ok' : r.error + (r.text ? ': ' + r.text : ''); };
  window.__set = async (o) => { const r = _wkSet(o); await __wait(); return r.ok ? 'ok' : [r.error, r.field, r.text].filter(Boolean).join(': '); };
  window.__log = async (o) => { const at = _wkModel(0).at; return __set(Object.assign({ id: 'log', nonce: 'n' + Math.random(), lift: at.lift, set: at.set, count: at.count.text }, o)); };
  window.__asked = () => { const c = __fpShell.of('confirm').pop(); return c ? [c.title, c.body, c.confirm, c.cancel, c.tone].join(' | ') : ''; };
  window.__yes = async (no) => { const r = await FPScreens.call('confirm', { id: __fpShell.of('confirm').pop().id, yes: !no }); await __wait(); await __wait(); return r.ok ? 'ok' : r.error; };
  window.__said = () => { const t = __fpShell.of('toast').pop(); return t ? t.text + (t.undo ? ' [Undo]' : '') + (t.style === 'err' ? ' [err]' : '') : ''; };
  window.__undo = async () => { const r = await FPScreens.call('toast.undo', { id: __fpShell.of('toast').pop().undo }); await __wait(); await __wait(); return r.ok ? 'ok' : r.error; };
  window.__kept = () => JSON.stringify([runnerSession, runnerCompleted, runnerWeights, runnerReps, runnerRepsLog, runnerWeightsLog, runnerRpe, runnerRpeLog, runnerExIdx, runnerSessionDate]);
  window.__open = async (id, args) => { const r = _wkOpen(id, args); await __wait(); await __wait(); return r.ok ? 'ok' : r.error; };
  // the page's sheets that are up, by what they are of; what a lift's row says; what the Lock Screen was told last
  window.__sheets = () => [['#runnerCueOverlay .kt-sheet-title', 'cues'], ['#runner-ex-picker-q', 'picker'], ['#runner-ex-edit-sheet', 'edit']].filter(([s]) => document.querySelector(s)).map(([s, n]) => n === 'cues' ? n + ' ' + document.querySelector(s).textContent : n === 'edit' ? n + ' ' + _rExEditName : n + ' ' + _rExPickMode).join(' | ');
  window.__pick = async (name) => { document.querySelector('#runner-ex-picker-list button[data-n="' + name + '"]').click(); await __wait(); };
  window.__save = async () => { [...document.querySelectorAll('#runner-ex-edit-sheet button')].find((b) => b.textContent === 'Save Changes').click(); await __wait(); };
  window.__lift = (key) => { const l = _wkModel(0).lifts.find((x) => x.key === key); return l ? [l.state, l.sets.map((s) => (s.state === 'done' ? '*' : s.state === 'now' ? '>' : '') + s.text).join(', ')].join(': ') : 'none'; };
  window.__names = () => _wkModel(0).lifts.map((l) => l.key).join(', ');
  // the Lock Screen hears of a change once it has stood for half a second; a question over an open sheet is the page's own
  window.__locked = async () => { await __wait(650); const l = (window.__lock || []).slice(-1)[0]; return l ? [l.exerciseName, l.nextSet + ' of ' + l.totalSets, l.detail].join(' | ') : 'none'; };
  window.__pageAsked = () => { const q = document.querySelector('.kt-close-sheet-inner'); return q ? [...q.children].map((e) => e.textContent.trim()).join(' | ') : ''; };
  window.__pageYes = async () => { document.querySelector('.kt-close-sheet-inner button:last-child').click(); await __wait(); };
  window.__rest = () => { const r = _wkModel(0).rest; return r ? Math.round((r.ends - Date.now()) / 1000) + ' of ' + r.total : 'none'; };
`;
// What the Lock Screen's clock is told.
const LOCK = `Capacitor.Plugins.TrovoTimer = { startTimer: (o) => { (window.__lock = window.__lock || []).push(o); return Promise.resolve(); }, endTimer: () => { (window.__lock = window.__lock || []).push({ exerciseName: 'ended', nextSet: 0, totalSets: 0, detail: '', seconds: 0 }); return Promise.resolve(); } };`;
const pressing = (name, state, fn, o) => serial('162 ' + name, () => using(state, async (app, page) => { await page.evaluate(HELP); await fn(page, app); }, o));
const same = (what, got, want) => { const g = J(got), w = J(want); assert(g === w, what + ':\n      ' + g + '\n  not ' + w); };

// What VoiceOver says of a set and of the rest: no signs, and a count with its word.
const ALOUD = {
  record: ['Bench Press', ['Set 1, 195 lb, 4 reps, done, a record', 'Set 2, 195 lb, 4 reps, next', 'Set 3, 195 lb, 4 reps', 'Set 4, 195 lb, 4 reps'], 'Next: Bench Press, set 2 of 4, 195 lb, 4 reps'],
  odd: ['Dumbbell Curl', ['Set 1, 30 lb, 8 reps, next', 'Set 2, 30 lb, 8 to 10 reps'], ''],
  'odd-limit': ['Calf Raise', ['Set 1, 135 lb to the limit, next', 'Set 2, 135 lb to the limit'], ''],
  'odd-held': ['Plank', ['Set 1, 45 seconds, done', 'Set 2, 45 seconds, next'], 'Next: Plank, set 2 of 2, 45 seconds'],
  'odd-body': ['Pull Up', ['Set 1, 8 reps, done', 'Set 2, +10 lb, 6 reps, done, a record', 'Set 3, +10 lb, 8 reps, next'], 'Next: Pull Up, set 3 of 3, +10 lb, 8 reps'],
  'odd-carry': ['Farmer Carry', ['Set 1, 70 lb, 40, next', 'Set 2, 70 lb, 40'], ''],   // metres or steps: nobody says
};
Object.keys(ALOUD).forEach((state) => pressing('said aloud: ' + state, state, async (page) => {
  const got = await page.evaluate((l) => { const m = _wkModel(1); return [l, m.lifts.find((x) => x.key === l).sets.map((s) => s.spoken), m.rest ? m.rest.spoken : '']; }, ALOUD[state][0]);
  same('said', got, ALOUD[state]);
}));
// A set in the two lines of its field: the load, and under it how many; one line where there is nothing to load.
const TWO = {
  record: [['Bench Press', '195 lb/4 reps, 195 lb/4 reps, 195 lb/4 reps, 195 lb/4 reps'], ['Incline Dumbbell Press', '60 lb/10 reps, 60 lb/10 reps, 60 lb/10 reps']],
  kg: [['Bench Press', '88.5 kg/4 reps, 88.5 kg/4 reps, 88.5 kg/4 reps, 88.5 kg/4 reps']],
  odd: [['Dumbbell Curl', '30 lb/8 reps, 30 lb/8 to 10 reps'], ['Calf Raise', '135 lb/to the limit, 135 lb/to the limit'], ['Back Squat', '225 lb/3 reps, 185 lb/8 reps, 185 lb/8 reps'], ['Plank', '45 s, 45 s'],
    ['Pull Up', '8 reps, 8 reps, 8 reps'], ['Farmer Carry', '70 lb/40, 70 lb/40'], ['Face Pull', '15 reps']],
  'odd-body': [['Pull Up', '8 reps, +10 lb/6 reps, +10 lb/8 reps']],
};
Object.keys(TWO).forEach((state) => pressing('in two lines: ' + state, state, async (page) => {
  const got = await page.evaluate((l) => { const m = _wkModel(1); return l.map((x) => [x, m.lifts.find((y) => y.key === x).sets.map((s) => (s.lines || []).join('/')).join(', ')]); }, TWO[state].map((x) => x[0]));
  same('lines', got, TWO[state]);
}));
pressing('in two lines: one rep, a loaded hold, words of the plan\u2019s own', 'odd', async (page) => {
  const got = await page.evaluate(() => [['Bench Press', '195 lb \u00d7 1'], ['Bench Press', '1 rep'], ['Plank', '25 lb \u00d7 45 s'], ['Bench Press', '95 lb \u00d7 8 or more'], ['Bench Press', '95 lb \u00d7 8 each side'], ['Bench Press', 'To the limit'], ['Farmer Carry', '40']]
    .map((x) => _wkLines(x[0], x[1]).join('/')));
  same('lines', got, ['195 lb/1 rep', '1 rep', '25 lb/45 s', '95 lb/8 or more reps', '95 lb/8 each side', 'To the limit', '40']);
});

// What a correction of a set steps by, for an exercise that has one done: the same as the set to come, with what stands for a
// 0 and what stands before the rest always there, since the number changes under the finger.
const BY = {
  record: ['Bench Press', 'lb by 5, 0 to 5000, 0 Your load, bar 45: 45 35 25 10 5 2.5', 'by 1 from 1, reps/rep', '8'],
  kg: ['Bench Press', 'kg by 2.5, 0 to 2250, 0 Your load, bar 20: 25 20 15 10 5 2.5 1.25', 'by 1 from 1, reps/rep', '8'],
  'odd-held': ['Plank', 'lb by 2.5, 0 to 5000, 0 Body weight', 'by 5 from 1, seconds/second', undefined],
  'odd-body': ['Pull Up', 'lb by 2.5, 0 to 5000, 0 Body weight, +', 'by 1 from 1, reps/rep', '7'],
};
Object.keys(BY).forEach((state) => pressing('what a correction steps by: ' + state, state, async (page) => {
  const got = await page.evaluate((key) => {
    const m = JSON.parse(_nativeJSON(_wkModel(1))), l = m.lifts.find((x) => x.key === key), b = l.by, w = b.load, c = b.count, done = l.sets.filter((s) => s.state === 'done');
    return [key, w.unit + ' by ' + w.step + ', ' + w.least + ' to ' + w.most + ', 0 ' + w.word + (w.plus ? ', +' : '') + (w.each ? ', ' + w.each : '') + (w.plates ? ', bar ' + w.plates.bar + ': ' + w.plates.sizes.join(' ') : ''),
      'by ' + c.step + ' from ' + c.least + ', ' + c.word + '/' + c.one, done[done.length - 1].effort].concat('text' in w || 'text' in c || 'goal' in c ? ['a number of its own'] : [], m.lifts.filter((x) => x.by && !x.sets.some((s) => s.state === 'done')).map((x) => x.key + ' has none done'));
  }, BY[state][0]);
  same('by', got.filter((x) => x !== undefined && x !== null), BY[state].filter((x) => x !== undefined));
}));
pressing('two dumbbells say so while they are put right, and at 0 the word is there beside the sign', 'more', async (page) => {
  const got = await page.evaluate(async () => {
    await __do('go:Incline Dumbbell Press'); await __do('rest.skip', _wkModel(1).rest ? _wkModel(1).rest.less.tap.value : ''); await __log(); const l = _wkModel(1).lifts.find((x) => x.key === 'Incline Dumbbell Press');
    return [l.by.load.each, l.by.load.word, _wkModel(1).at.load.word];
  });
  same('dumbbells', got, ['in each hand', 'Your load', 'Your load']);
});
// The band of a record: where the question stands, in the rest and at the end, and of the newest one among the sets since the last
// rest. It names its exercise wherever another one stands beside it.
pressing('a record is said once there is room for it: of a pair in the rest after both halves, and after the last set of all', 'pair-b', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, r = () => { const m = _wkModel(1); return [m.at ? m.at.lift + ' ' + m.at.set : 'nothing left', m.rest ? 'rest' : 'no rest', m.record ? m.record.title + ': ' + m.record.text : 'none']; };
    await __set({ id: 'fix', lift: 'Cable Fly', set: 1, seen: 2, load: '45' }); o.rest = r(); await __set({ id: 'fix', lift: 'Cable Fly', set: 1, seen: 2, load: '35' });
    await __do('rest.skip', _wkModel(1).rest.less.tap.value); o.before = r();
    await __log({ load: '45' }); o.pair = r();
    await __log({ load: '65' }); o.last = r();
    const m = _wkModel(1); o.asked = [m.button.title, m.ask.lift];
    o.fixed = [await __set({ id: 'fix', lift: 'Triceps Pushdown', set: 2, seen: 3, load: '55' })].concat(r());
    return o;
  });
  const FLY = 'Record, Cable Fly: 45 lb \u00d7 12. Your best was 40 lb.';
  same('records', got, { rest: ['Cable Fly 2', 'rest', FLY], before: ['Cable Fly 2', 'no rest', 'none'], pair: ['Triceps Pushdown 2', 'no rest', 'none'],
    last: ['nothing left', 'no rest', 'Record, Triceps Pushdown: 65 lb \u00d7 12. Your best was 60 lb.'], asked: ['Finish workout', 'Cable Fly'], fixed: ['ok', 'nothing left', 'no rest', FLY] });
});
// What is said since the last rest is one list, whatever happens to a set of it in between.
pressing('a record of a pair\u2019s first half outlives what is done to its sets in the rest: taken out and back again, and the second half taken back and logged anew', 'pair-b', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, r = () => { const m = _wkModel(1); return [m.rest ? 'rest' : 'no rest', m.record ? m.record.title : 'none', m.ask ? m.ask.text.split('.')[0] : 'nothing asked']; }, undo = async () => { await FPScreens.call('toast.undo', { id: __fpShell.of('toast').pop().undo }); await __wait(60); };
    await __set({ id: 'fix', lift: 'Cable Fly', set: 1, seen: 2, load: '45' }); o.said = r();
    await __set({ id: 'remove', lift: 'Cable Fly', set: 1, seen: 2 }); await __wait(60); o.out = r()[1]; await undo(); o.back = r();
    await __set({ id: 'remove', lift: 'Triceps Pushdown', set: 1, seen: 2 }); await __wait(60); o.half = r(); await __log(); o.anew = r(); return o;
  });
  const both = ['rest', 'Record, Cable Fly', 'Cable Fly'];
  same('said', got, { said: both, out: 'none', back: both, half: ['no rest', 'none', 'nothing asked'], anew: both });
});
pressing('a carry\u2019s record is said like any other, and nothing is asked about it', 'odd', async (page) => {
  const got = await page.evaluate(async () => {
    const r = () => { const m = _wkModel(1); return [m.rest ? 'rest' : 'no rest', m.record && m.record.title, m.ask ? m.ask.lift : 'nothing asked']; };
    await __do('go:Farmer Carry'); await __log({ load: '95' }); const o = { alone: r(), told: await __set({ id: 'effort', lift: 'Farmer Carry', set: 0, value: '10' }), kept: runnerRpeLog['Farmer Carry'].join() };
    // and as the first half of a pair, whose second half is taken back and logged anew
    await __do('rest.skip', _wkModel(1).rest.less.tap.value); runnerSession.exercises[_runnerIdxOf('Farmer Carry')].ss = true; await __wait(400); await __do('go:Farmer Carry'); await __log({ load: '100' }); await __log(); o.pair = r();
    await __set({ id: 'remove', lift: 'Face Pull', set: 0, seen: 1 }); await __wait(60); await __log(); o.anew = r(); return o;
  });
  same('said', got, { alone: ['rest', 'Record', 'nothing asked'], told: 'stale', kept: '7', pair: ['rest', 'Record, Farmer Carry', 'Face Pull'], anew: ['rest', 'Record, Farmer Carry', 'Face Pull'] });
});
// The question stands in the model by itself: a set that is put right hours later is asked the same way.
['first', 'record', 'waiting', 'end'].forEach((state) => pressing('the question about effort and its answers: ' + state, state, async (page) => {
  const got = await page.evaluate(() => { const m = JSON.parse(_nativeJSON(_wkModel(1))), e = m.effort; return [e ? e.text + ' ' + e.options.map((o) => [o.value, o.title, o.spoken].join('/')).join(', ') : 'none', m.ask && 'options' in m.ask ? 'answers twice' : '']; });
  same('question', got, [state === 'first' || state === 'record' ? 'How many more could you have done? 10/0/None, 9/1/1, 8/2/2, 7/3/3, 6/4+/4 or more' : 'none', '']);
}));
pressing('a set\u2019s effort is put right with its numbers, and that answers the question about it', 'record', async (page) => {
  const L = 'Bench Press', got = await page.evaluate(async (L) => {
    const o = {}, now = () => [runnerRpeLog[L].join(), runnerRepsLog[L].join(), _wkModel(1).ask.said || 'asked', _wkModel(1).ask.chosen];
    o.first = now();
    o.bad = [await __set({ id: 'fix', lift: L, set: 0, seen: 1, value: '5' }), await __set({ id: 'fix', lift: L, set: 0, seen: 1, value: 8 })];
    o.alone = [await __set({ id: 'fix', lift: L, set: 0, seen: 1, value: '10' })].concat(now());
    o.both = [await __set({ id: 'fix', lift: L, set: 0, seen: 1, count: '5', value: '6' })].concat(now());
    o.none = [await __set({ id: 'fix', lift: L, set: 0, seen: 1, count: '6' })].concat(now());
    return o;
  }, L);
  same('fixed', got, { first: ['8', '4', 'asked', '8'], bad: ['bad-args', 'bad-args'], alone: ['ok', '10', '4', 'You had none left', '10'], both: ['ok', '6', '5', 'You had 4 or more left', '6'], none: ['ok', '6', '6', 'You had 4 or more left', '6'] });
});
pressing('one left out with a set done: its row says so, and the rest runs on', 'record', async (page) => {
  const got = await page.evaluate(async () => { await __do('skip:Bench Press'); const m = _wkModel(1), l = m.lifts[0]; return [l.state, l.did, l.row.num, l.row.sets, l.row.sub, l.row.mark, m.rest && m.rest.after]; });
  same('left out', got, ['out', '1 set of 4, 195 lb', '195', '1 set of 4', '1 of 4 sets done, the others skipped', 'Record', 'Bench Press']);
});
pressing('the menus', 'first', async (page) => {
  const read = () => page.evaluate(() => { const m = JSON.parse(_nativeJSON(_wkModel(1))); return [m.menu].concat(m.lifts.map((l) => l.menu)); });
  let m = await read();
  same('nothing logged', menu(m[0]), 'Add an exercise > open:add | Discard workout > act:discard red');
  same('a lift not begun', menu(m[1]), 'Cues and your note > open:cues:Bench Press | Sets, reps and weight > open:edit:Bench Press | Swap for another exercise > open:swap:Bench Press | Log all 4 sets as planned > act:all:Bench Press | Skip this exercise > act:skip:Bench Press');
  await page.evaluate(() => __log());
  m = await read();
  same('one set logged', menu(m[0]), 'Add an exercise > open:add | Finish now > act:finish | Discard workout > act:discard red');
  same('a lift begun', menu(m[1]), 'Cues and your note > open:cues:Bench Press | Sets, reps and weight > open:edit:Bench Press | Swap for another exercise > open:swap:Bench Press | Skip this exercise > act:skip:Bench Press');
  await page.evaluate(() => __do('skip:Cable Fly'));
  m = await read();
  same('one left out', menu(m[4]), 'Take it up again > act:take:Cable Fly | Cues and your note > open:cues:Cable Fly');
});
pressing('the menus of a finished lift, of a workout done and of one that waits', 'all-done', async (page) => {
  const m = await page.evaluate(() => JSON.parse(_nativeJSON(_wkModel(1))));
  same('all done', menu(m.menu), 'Add an exercise > open:add | Discard workout > act:discard red');   // Finish is the big button
  same('a finished lift', menu(m.lifts[1].menu), 'Cues and your note > open:cues:Overhead Press | Sets, reps and weight > open:edit:Overhead Press | Swap for another exercise > open:swap:Overhead Press | One more set > act:more:Overhead Press');
});
pressing('a waiting workout can be taken up or thrown away', 'waiting', async (page) => {
  same('its menu', menu(await page.evaluate(() => _wkModel(1).menu)), 'Discard workout > act:discard red');
  same('nothing else is taken', await page.evaluate(async () => [await __do('go:Cable Fly'), await __do('finish'), await __do('skip:Cable Fly')]), ['stale', 'stale', 'stale']);
  const got = await page.evaluate(async () => { const r = await __do('resume'), m = _wkModel(1); return [r, m.state, m.show.size, m.count.text, m.at.lift, m.button.title]; });
  same('taken up', got, ['ok', 'open', 'full', '7 of 16 sets', 'Incline Dumbbell Press', 'Log set 1']);
});
pressing('odd lifts: what cannot be logged as planned', 'odd', async (page) => {
  const m = await page.evaluate(() => _wkModel(1).lifts.map((l) => l.menu.map((r) => r.title).filter((t) => /^Log all/.test(t)).join()));
  same('Log all', m, ['Log all 2 sets as planned', '', 'Log all 3 sets as planned', 'Log all 2 sets as planned', 'Log all 3 sets as planned', 'Log all 2 sets as planned', '']);   // to the limit: none; one set: the big button
});
pressing('every set as planned', 'first', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, was = __kept();
    o.said = await __do('all:Bench Press'); o.asked = __asked(); o.before = __kept() === was;
    o.yes = await __yes(); o.toast = __said(); let m = _wkModel(1);
    o.after = [m.lifts[0].did, m.at.lift, m.rest ? 'rest' : '', m.ask ? 'ask' : '', m.say.text, runnerRpeLog['Bench Press'].join()];
    o.undo = await __undo(); m = _wkModel(1); o.back = [m.lifts[0].state, m.at.lift, m.count.text];
    o.twice = await __do('all:Overhead Press'); o.two = __asked(); await __yes(); o.stale = await __do('all:Overhead Press');
    return o;
  });
  same('the question', [got.said, got.asked, got.before], ['ok', 'Log all 4 sets? | Bench Press, 195 lb \u00d7 4 each. | Log all 4 | Cancel | accent', true]);
  same('logged', [got.yes, got.toast, got.after], ['ok', 'All 4 sets logged [Undo]', ['4 sets of 4, 195 lb', 'Overhead Press', '', '', 'All 4 sets logged.', '8,8,8,8']]);
  same('undone', [got.undo, got.back], ['ok', ['now', 'Bench Press', '0 of 16 sets']]);
  same('another, then once more', [got.twice, got.two, got.stale], ['ok', 'Log all 3 sets? | Overhead Press, 115 lb \u00d7 6 each. | Log all 3 | Cancel | accent', 'stale']);
});
pressing('finish asks while sets are left', 'waiting', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, n = getSessions().length; await __do('resume');
    o.said = await __do('finish'); o.asked = __asked(); o.none = getSessions().length - n; o.no = await __yes(true); o.still = _wkModel(1).state;
    await __wait(400); await __log(); await __do('skip:Cable Fly'); await __do('skip:Triceps Pushdown'); await __do('finish'); o.one = __asked();
    await __wait(400); await __do('skip:Incline Dumbbell Press'); await __do('take:Cable Fly'); await __do('finish'); o.last = __asked();
    return o;
  });
  same('nine left', [got.said, got.asked, got.none], ['ok', 'Finish with 9 sets left? | Incline Dumbbell Press, Cable Fly and Triceps Pushdown are not done yet. | Finish workout | Cancel | accent', 0]);
  same('kept going', [got.no, got.still], ['ok', 'open']);
  same('two of one lift', got.one, 'Finish with 2 sets left? | Incline Dumbbell Press is not done yet. | Finish workout | Cancel | accent');
  same('three of another', got.last, 'Finish with 3 sets left? | Cable Fly is not done yet. | Finish workout | Cancel | accent');
});
pressing('finish files once, and its summary goes with Done', 'all-done', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, n = getSessions().length, toasts = __fpShell.of('toast').length;
    o.said = [_wkAct('finish').ok, _wkAct('finish').error]; await __wait(); await __wait();
    const s = getSessions()[0]; o.filed = [getSessions().length - n, s.type, s.exercises.map((e) => e.name + ' ' + e.reps.join('/') + ' ' + e.weight + ' ' + e.rpeLog.join('/')).join(', '), s.supersets.join()];
    o.quiet = __fpShell.of('toast').length - toasts; o.draft = localStorage.getItem('kt_runner_draft'); o.end = _wkModel(1).state; o.shown = !!_fp.shown.workout;
    o.stale = [await __do('go:Bench Press'), await __do('discard'), await __set({ id: 'log', nonce: 'x', lift: 'Bench Press', set: 4, count: '4' })];
    o.done = await __do('done'); o.gone = [_wkThere(), !!_fp.shown.workout, currentTab, _lgScreen(1).route && _lgScreen(1).route.place + ' ' + _lgScreen(1).route.day];
    return o;
  });
  same('taken once', got.said, [true, 'stale']);
  same('filed', got.filed, [1, 'Push', 'Bench Press 4/4/4/4 195 8/8/8/8, Overhead Press 6/6/6 115 8/8/8, Incline Dumbbell Press 10/10/10 60 9/9/9, Cable Fly 12/12/12 35 9/9/9, Triceps Pushdown 12/12/12 55 9/9/9', '3']);
  same('and said on its page alone', [got.quiet, got.draft, got.end, got.shown], [0, null, 'end', true]);
  same('nothing more is taken', got.stale, ['stale', 'stale', 'stale']);
  same('put away', [got.done, got.gone], ['ok', [false, false, 'log', 'workout 2026-12-21']]);
});
pressing('no room for it: nothing is lost', 'all-done', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, n = getSessions().length, was = Storage.prototype.setItem;
    Storage.prototype.setItem = function (k, v) { if (k === 'kt_sessions') { const e = new Error('full'); e.name = 'QuotaExceededError'; throw e; } return was.call(this, k, v); };
    o.said = await __do('finish'); o.toast = __said(); o.n = getSessions().length - n; o.state = _wkModel(1).state; o.sets = _wkModel(1).count.text;
    Storage.prototype.setItem = was; await __wait(400); o.again = await __do('finish'); o.filed = getSessions().length - n;
    return o;
  });
  same('refused', [got.said, got.toast, got.n, got.state, got.sets], ['failed', 'There is no room left on this iPhone to save the workout. It stays open: make room, then finish again. [err]', 0, 'open', '16 of 16 sets']);
  same('then filed', [got.again, got.filed], ['ok', 1]);
});
pressing('finish with nothing logged closes', 'first', async (page) => {
  const got = await page.evaluate(async () => { const n = getSessions().length, r = await __do('finish'); return [r, __asked(), __said(), getSessions().length - n, _wkThere(), !!_fp.shown.workout, localStorage.getItem('kt_runner_draft')]; });
  same('closed', got, ['ok', '', 'Nothing was logged, so nothing is on your log', 0, false, false, null]);
});
pressing('discard asks, and its Undo brings back every byte', 'resting', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, was = __kept(); o.said = await __do('discard'); o.asked = __asked(); o.no = [await __yes(true), __kept() === was, _wkModel(1).state];
    await __wait(400); await __do('discard'); o.yes = await __yes(); o.toast = __said(); o.gone = [_wkThere(), !!_fp.shown.workout, localStorage.getItem('kt_runner_draft'), !!runnerRestTick, _roundWaitsForWorkout(), localStorage.getItem('kt_wrist_closed')];
    o.undo = await __undo(); o.same = __kept() === was; const m = _wkModel(1); o.back = [m.state, m.show.size, m.count.text, m.at.title, !!_fp.shown.workout];
    _flushRunnerDraft(); o.draft = JSON.parse(localStorage.getItem('kt_runner_draft')).completed['Bench Press'];
    return o;
  });
  same('the question', [got.said, got.asked, got.no], ['ok', 'Discard this workout? | Your 2 sets are thrown away. | Discard | Cancel | danger', ['ok', true, 'open']]);
  same('gone, and nobody told yet', [got.yes, got.toast, got.gone], ['ok', 'Workout discarded [Undo]', [false, false, null, false, true, null]]);
  same('back', [got.undo, got.same, got.back, got.draft], ['ok', true, ['open', 'full', '2 of 16 sets', 'Set 3 of 4', true], 2]);
});
pressing('a discard is final when its Undo has gone', 'waiting', async (page) => {
  const got = await page.evaluate(async () => { const r = await __do('discard'), a = __asked(); await __yes(); return [r, a, __said(), _wkThere()]; });
  same('a waiting one', got, ['ok', 'Discard this workout? | Your 7 sets are thrown away. | Discard | Cancel | danger', 'Workout discarded [Undo]', false]);
  await page.clock.fastForward(7000);
  same('told', await page.evaluate(() => [_roundWaitsForWorkout(), !!JSON.parse(localStorage.getItem('kt_wrist_closed') || '{}').Push, _watchEndedPayload && _watchEndedPayload.discarded === true && _watchEndedPayload.startedAt, _watchEndedPayload && _watchEndedPayload.slot]), [false, true, new Date('2026-12-21T17:24:00').getTime(), 'Push']);
});
pressing('another workout begun while the Undo stands ends it', 'resting', async (page) => {
  const got = await page.evaluate(async () => {
    await __do('discard'); await __yes(); const id = __fpShell.of('toast').pop().undo, was = runnerSession; startTodaySession(); await __wait();
    const now = runnerSession, told = !!JSON.parse(localStorage.getItem('kt_wrist_closed') || '{}').Push; await FPScreens.call('toast.undo', { id }); await __wait(); await __wait();
    return [told, runnerSession === now, _wkModel(1).count.text, __said()];
  });
  same('the new one stands', got, [true, true, '0 of 16 sets', 'You have begun another workout since [err]']);
});
pressing('what is refused', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, L = 'Bench Press', done = () => runnerCompleted[L];
    o.nonce = [await __log({ nonce: 'one' }), await __set({ id: 'log', nonce: 'one', lift: L, set: 1, count: '4' }), done()];
    o.set = [await __set({ id: 'log', nonce: 'a', lift: L, set: 1, count: '4' }), await __set({ id: 'log', nonce: 'b', lift: 'Cable Fly', set: 0, count: '12' }), done()];
    o.none = [await __log({ count: '' }), await __log({ count: '0' }), await __log({ count: 'four' }), await __log({ load: 'heavy' }), await __log({ load: '6000' }), done()];
    o.bad = [await __set({ id: 'log', lift: L, set: 2, count: '4' }), await __set({ id: 'log', nonce: 'c', lift: L, set: 2, count: 4 }), await __set({ id: 'logs', lift: L, set: 2 }), await __set({}), await __set({ id: 'fix', lift: L, set: 0, count: '4' }), await __do(5)];
    o.effort = [await __set({ id: 'effort', lift: L, set: 0, value: '9' }), await __set({ id: 'effort', lift: L, set: 1, value: '3' }), await __set({ id: 'effort', lift: L, set: 1, value: '10' }), runnerRpeLog[L].join()];
    o.fix = [await __set({ id: 'fix', lift: L, set: 0, seen: 1, count: '5' }), await __set({ id: 'fix', lift: L, set: 0, seen: 2, count: 'x' }), await __set({ id: 'fix', lift: L, set: 2, seen: 2, count: '5' }), runnerRepsLog[L].join()];
    o.go = [await __do('go:Bench Press'), await __do('go:Nothing'), await __do('more:Bench Press'), await __do('take:Cable Fly'), await __do('try:Bench Press'), await __do('nudge', 'yes'), await __do('done'), await __do('carry:Bench Press'), await __do('dance')];
    return o;
  });
  same('one press, one set', got.nonce, ['ok', 'ok', 2]);
  same('another set, another lift', got.set, ['stale', 'stale', 2]);
  const NO = 'invalid: count: Say how many reps you did.', LOAD = 'invalid: load: Type the load, or 0 for none.';
  same('no number', got.none, [NO, NO, NO, LOAD, 'invalid: load: Up to 5,000 lb.', 2]);
  same('not said right', got.bad, ['bad-args', 'bad-args', 'bad-args', 'bad-args', 'bad-args', 'bad-args']);
  same('effort', got.effort, ['stale', 'bad-args', 'ok', '8,10']);
  same('a correction', got.fix, ['stale', NO, 'stale', '4,4']);
  same('the rest of them', got.go, ['ok', 'stale', 'stale', 'ok', 'stale', 'stale', 'stale', 'stale', 'stale']);
});
pressing('a pair: its exercise stands on the button and in the message, and in the rest both its sets are asked about, one after the other', 'pair-a', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, m = () => _wkModel(1), ask = () => { const a = m().ask; return a ? [a.lift + ' ' + a.set, a.text, a.chosen, a.said || ''] : null; };
    const log = async (k) => { const r = _wkSet({ id: 'log', lift: 'Triceps Pushdown', set: 1, nonce: k }); await __wait(); return r.ok; }, say = async (lift, v) => { const r = _wkSet({ id: 'effort', lift, set: 1, value: v }); await __wait(); return r.ok || r.error; };
    o.mid = [ask(), m().button.title, m().button.short]; o.log = [await log('p1'), __said()]; o.first = ask();
    o.undo = [await __undo(), ask(), m().at.lift]; o.again = await log('p2'); o.still = ask();
    o.a = await say('Cable Fly', '8'); o.second = ask(); o.b = await say('Triceps Pushdown', '10'); o.folded = ask(); o.kept = [runnerRpeLog['Cable Fly'].join(), runnerRpeLog['Triceps Pushdown'].join()];
    o.back = await say('Cable Fly', '7'); await __do('rest.skip', m().button.tap.value); o.gone = [ask(), await say('Cable Fly', '6'), runnerRpeLog['Cable Fly'].join()];
    return o;
  });
  const Q = 'How many more could you have done?', FLYQ = ['Cable Fly 1', 'Cable Fly. ' + Q, '9', ''];
  same('the first half logged', got.mid, [null, 'Log Triceps Pushdown, set 2', 'Log set']); same('the second', got.log, [true, 'Triceps Pushdown, set 2 logged [Undo]']);
  same('asked', got.first, FLYQ); same('undone, and logged again', [got.undo, got.again, got.still], [['ok', null, 'Triceps Pushdown'], true, FLYQ]);
  same('then the other', [got.a, got.second], [true, ['Triceps Pushdown 1', 'Triceps Pushdown. ' + Q, '9', '']]);
  same('both said', [got.b, got.folded, got.kept], [true, ['Triceps Pushdown 1', 'Triceps Pushdown. ' + Q, '10', 'You had none left'], ['9,8', '9,10']]);
  same('until the rest is over', [got.back, got.gone], [true, [null, 'stale', '9,7']]);
});
pressing('a pair: the question of a set taken out goes with it and comes back with its Undo', 'pair-b', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, ask = () => { const a = _wkModel(1).ask; return a ? a.lift + ' ' + a.set + ' ' + a.text.split('.')[0] : 'none'; };
    o.was = ask(); o.out = _wkSet({ id: 'remove', lift: 'Cable Fly', set: 1, seen: 2 }).ok; await __wait(); o.now = ask(); o.said = __said();
    o.undo = await __undo(); o.back = ask(); o.asks = _wk.asks.map((a) => a.lift + ' ' + a.set).join();
    o.first = _wkSet({ id: 'remove', lift: 'Cable Fly', set: 0, seen: 2 }).ok; await __wait(); o.moved = ask(); await __undo(); o.again = ask();
    return o;
  });
  same('both are asked about', got.was, 'Cable Fly 1 Cable Fly'); same('its set taken out', [got.out, got.said, got.now], [true, 'Set removed [Undo]', 'Triceps Pushdown 1 Triceps Pushdown']);
  same('and brought back', [got.undo, got.back, got.asks], ['ok', 'Cable Fly 1 Cable Fly', 'Cable Fly 1,Triceps Pushdown 1']); same('an earlier one', [got.first, got.moved, got.again], [true, 'Cable Fly 0 Cable Fly', 'Cable Fly 1 Cable Fly']);
});
pressing('a pair: its second half skipped, the first goes on; its first half skipped, the second does', 'first', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, at = () => { const m = _wkModel(1); return m.at.lift + ' ' + m.at.set; };
    await __do('go:Cable Fly'); await __log(); o.half = at(); o.skip = await __do('skip:Triceps Pushdown'); o.first = at();
    await __log(); o.rest = [at(), _wkModel(1).rest ? 'rest' : 'no rest']; await __do('take:Triceps Pushdown'); await __do('go:Cable Fly'); await __do('skip:Cable Fly'); o.second = at();
    await __do('skip:Triceps Pushdown'); o.both = at(); return o;
  });
  same('whose turn it is', got, { half: 'Triceps Pushdown 0', skip: 'ok', first: 'Cable Fly 1', rest: ['Cable Fly 2', 'rest'], second: 'Triceps Pushdown 0', both: 'Bench Press 0' });
});
pressing('two sets of one half in a row are told apart by their number', 'pair-b', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, m = () => _wkModel(1), text = () => (m().ask ? m().ask.text.split('.')[0] : 'none'), log = async () => { const a = m().at, r = _wkSet({ id: 'log', lift: a.lift, set: a.set, nonce: 'y' + Math.random() }); await __wait(); return r.ok; };
    await __do('rest.skip', m().button.tap.value); await log(); await __do('more:Cable Fly'); await log(); await log(); o.first = text();
    for (const k of ['second', 'third']) { const a = m().ask; await __set({ id: 'effort', lift: a.lift, set: a.set, value: '9' }); o[k] = text(); }
    return o;
  });
  same('the questions', got, { first: 'Cable Fly, set 3', second: 'Cable Fly, set 4', third: 'Triceps Pushdown' });
});
pressing('one of a pair done alone is named too; what was asked at the end is not asked again', 'pair-b', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, m = () => _wkModel(1), ask = () => { const a = m().ask; return a ? a.lift + ' ' + a.set + ': ' + a.text : 'none'; };
    const log = async () => { const a = m().at, r = _wkSet({ id: 'log', lift: a.lift, set: a.set, nonce: 'z' + Math.random() }); await __wait(); return r.ok; };
    await __do('rest.skip', m().button.tap.value); await __do('go:Triceps Pushdown'); await log(); o.alone = [ask(), m().at.lift];
    await __do('rest.skip', m().button.tap.value); await log(); o.done = [ask(), m().button.title];
    await __do('more:Overhead Press'); o.more = ask(); await log(); o.end = [ask(), _wk.asks.length, m().button.title];
    return o;
  });
  const Q = 'How many more could you have done?';
  same('alone', got.alone, ['Triceps Pushdown 2: Triceps Pushdown. ' + Q, 'Cable Fly']); same('the last', got.done, ['Cable Fly 2: Cable Fly. ' + Q, 'Finish workout']);
  same('one set more', [got.more, got.end], ['none', ['Overhead Press 3: ' + Q, 1, 'Finish workout']]);
});
pressing('the last exercise skipped in its own rest: the rest goes, its question and its record stay, as after the last set', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, m = () => { const x = _wkModel(1); return [x.at ? x.at.lift : 'nothing left', x.rest ? 'rest' : 'no rest', x.ask ? x.ask.lift + ' ' + x.ask.set : 'none', x.record ? x.record.title : 'none', x.button.title]; };
    for (const n of ['Overhead Press', 'Incline Dumbbell Press', 'Cable Fly', 'Triceps Pushdown']) await __do('skip:' + n); o.was = m(); await __do('skip:Bench Press'); o.now = m();
    o.effort = [await __set({ id: 'effort', lift: 'Bench Press', set: 0, value: '10' }), runnerRpeLog['Bench Press'].join(), _wkModel(1).ask.said]; o.tick = [runnerResting, !!runnerRestTick]; return o;
  });
  same('the last', got, { was: ['Bench Press', 'rest', 'Bench Press 0', 'Record', 'Skip rest'], now: ['nothing left', 'no rest', 'Bench Press 0', 'Record, Bench Press', 'Finish workout'], effort: ['ok', '10', 'You had none left'], tick: [false, false] });
});
pressing('a set taken out: the numbers nobody changed are the plan\u2019s for the set that is next now, changed ones stay', 'odd', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, L = 'Back Squat', at = () => { const a = _wkModel(1).at; return [a.lift, a.set, a.load.text, a.count.text].join(' '); }, out = async (set, seen) => { const r = _wkSet({ id: 'remove', lift: L, set, seen }); await __wait(); return r.ok; };
    const steps = (name) => [runnerWeights[name], runnerReps[name]].join(' x ');
    await __do('go:' + L); o.at = [at()]; await __log(); await __do('rest.skip', _wkModel(1).button.tap.value); await __do('go:Plank'); await __log(); o.at.push(steps(L));   // one of 225 x 3 done, 185 x 8 next; the plank was logged last
    await out(0, 1); o.at.push(steps(L)); await __undo(); o.at.push(steps(L));
    await __do('rest.skip', _wkModel(1).button.tap.value); await __do('go:' + L); await __set({ id: 'numbers', lift: L, set: 1, load: '190', count: '8' }); await __do('go:Plank'); await out(0, 1); o.at.push(steps(L)); await __undo(); o.at.push(steps(L));
    return o;
  });
  same('the numbers', got.at, ['Back Squat 0 225 3', '185 x 8', '225 x 3', '185 x 8', '190 x 3', '190 x 8']);
});
pressing('another unit is another number: what the glass kept for the one before it is not sent for it', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, at = () => { const a = _wkModel(1).at; return a.load.text + ' ' + a.load.unit; }, n = () => _wkModel(1).at.n; let was;
    await __do('rest.skip', _wkModel(1).button.tap.value); await __set({ id: 'numbers', lift: 'Bench Press', set: 1, load: '200' }); o.lb = at(); was = n();
    setUnitW('kg'); await __wait(); o.kg = [at(), n() > was]; was = n(); render(); paintRunner(); await __wait(); o.still = n() === was;
    await __set({ id: 'numbers', lift: 'Bench Press', set: 1, load: '100' }); was = n(); setUnitW('lb'); await __wait(); o.back = [at(), n() > was]; return o;
  });
  same('the numbers', got, { lb: '200 lb', kg: ['90.5 kg', true], still: true, back: ['220.5 lb', true] });
});
pressing('a rest the page\u2019s own deck began is stepped and skipped as any other, once the native workout stands over it', 'first', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, deck = async () => { _fpTabSwitch('workout', false); await __wait(150); runnerEngaged = true; paintRunner(); runnerCompleteSet(); await __wait(); _fpTabSwitch('workout', true); await __wait(200); };
    await deck(); const m = _wkModel(1); o.on = [runnerResting, m.button.title]; o.more = [await __do('rest.more', m.rest.more.tap.value), __rest()]; o.less = [await __do('rest.less', m.rest.less.tap.value), __rest()];
    o.early = [await __do('rest.over', m.button.tap.value), __rest()]; o.skip = [await __do('rest.skip', m.button.tap.value), __rest(), _wkModel(1).button.title]; o.late = await __do('rest.more', m.rest.more.tap.value); return o;
  });
  same('the rest', got, { on: [true, 'Skip rest'], more: ['ok', '180 of 180'], less: ['ok', '165 of 180'], early: ['ok', '165 of 180'], skip: ['ok', 'none', 'Log set 2'], late: 'stale' });
});
pressing('the rest: its steps count every tap, and an old one is not taken', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, m = _wkModel(1), v = m.rest.more.tap.value; o.at = __rest();
    o.more = [_wkAct('rest.more', v).ok, _wkAct('rest.more', v).ok]; await __wait(); await __wait(); o.two = __rest();
    o.less = [_wkAct('rest.less', v).ok, _wkAct('rest.less', v).ok, _wkAct('rest.less', v).ok]; await __wait(); await __wait(); o.three = __rest();
    o.over = await __do('rest.over', v); o.on = __rest(); o.wrong = await __do('rest.skip', '1'); o.skip = await __do('rest.skip', v); o.off = [__rest(), _wkModel(1).button.title, _wkModel(1).ask ? 'ask' : '', _wkModel(1).say ? 'say' : '']; o.late = await __do('rest.more', v);
    return o;
  });
  same('two more', [got.at, got.more, got.two], ['150 of 150', [true, true], '210 of 210']);
  same('three less', [got.less, got.three], [[true, true, true], '165 of 210']);
  same('its clock is not at 0 yet', [got.over, got.on], ['ok', '165 of 210']);
  same('skipped', [got.wrong, got.skip, got.off, got.late], ['stale', 'ok', ['none', 'Log set 2', '', ''], 'stale']);
});
pressing('a rest whose end was moved is not over before it: the page\u2019s clock ticks by the second and rounded the last half of one away, and the glass took the rest for skipped', 'record', async (page) => {
  const at = () => page.evaluate(() => [runnerResting, !!_wkModel(1).rest]);
  await page.evaluate(() => { clearInterval(runnerRestTick); _restRun(); runnerRestEndsAt = Date.now() + 5300; });
  await page.clock.runFor(5100); const near = await at();       // the fifth tick, 0.3 s before the end
  await page.clock.runFor(1000);                                 // and the one after it, should the glass have said nothing
  same('it stands until its end, and goes by the page\u2019s own clock at the latest a second after it', [near, await at()], [[true, true], [false, false]]);
});
pressing('carrying on what was lifted, as the web does it', 'end-carry', async (page, app) => {
  const got = await page.evaluate(async () => {
    const o = {}; o.said = await __do('carry:Bench Press'); o.toast = __said(); o.asks = _wkModel(1).end.page.blocks.filter((b) => b.kind === 'ask').map((b) => b.id).join(); o.late = await __do('carry:Bench Press');
    o.weeks = getCustomRoutine().weeks.slice(9).map((w) => w.push[0].weight).join(); o.routine = localStorage.getItem('kt_routine'); o.seen = localStorage.getItem('kt_carry_seen'); return o;
  });
  same('carried', [got.said, got.toast, got.asks, got.late], ['ok', 'Bench Press carries 205 lb forward [Undo]', 'nudge', 'stale']);
  const web = await page.evaluate(async () => { await __undo(); const s = getSessions()[0], k = _carryCandidates(s)[0], b = document.createElement('button'); lsDel('kt_carry_seen'); Object.assign(b.dataset, { s: k.slot, n: k.name, w: k.to, c: k.c }); _carryTap(b, s.id); return [localStorage.getItem('kt_routine'), localStorage.getItem('kt_carry_seen')]; });
  same('the same bytes', [got.routine, got.seen], web);
  assert(/^205/.test(got.weeks), 'this week holds it: ' + got.weeks);
});
pressing('the training days: asked once ever', 'end', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}; o.marked = localStorage.getItem('kt_notif_offered'); o.no = await __do('nudge', 'no'); o.left = _wkModel(1).end.page.blocks.some((b) => b.id === 'nudge'); o.again = await __do('nudge', 'yes'); o.daily = localStorage.getItem('kt_notif_daily'); return o;
  });
  same('not now', [got.marked, got.no, got.left, got.again, got.daily], [null, 'ok', false, 'stale', null]);
  same('and never again', await page.evaluate(() => [localStorage.getItem('kt_notif_offered'), _reminderDue()]), ['1', false]);
});
pressing('the training days: the offer has been made once the summary was put away, answered or not', 'end', async (page) => {
  same('put away', await page.evaluate(async () => { const o = [localStorage.getItem('kt_notif_offered')]; o.push(await __do('done'), localStorage.getItem('kt_notif_offered')); return o; }), [null, 'ok', '1']);
});
pressing('the training days: yes', 'end', async (page) => {
  same('turned on', await page.evaluate(async () => { const LN = Capacitor.Plugins.LocalNotifications; LN.checkPermissions = LN.requestPermissions = () => Promise.resolve({ display: 'granted' }); LN.schedule = () => Promise.resolve({}); const r = await __do('nudge', 'yes'); await __wait(60); return [r, localStorage.getItem('kt_notif_daily'), _wkModel(1).end.page.blocks.some((b) => b.id === 'nudge')]; }), ['ok', '1', false]);
});
pressing('begun before midnight: it is filed on the day it began, and Done leads there', 'end-late', async (page) => {
  same('Tuesday by now', await page.evaluate(async () => { const s = getSessions()[0], o = [todayISO(), s.date, s.week]; o.push(await __do('done'), _lgScreen(1).route && _lgScreen(1).route.day); return o; }), ['2026-12-22', '2026-12-21', 10, 'ok', '2026-12-21']);
});
pressing('begun on a Sunday, done on Monday: last week\u2019s, and Done leads to today', 'first', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}; o.a = await FPScreens.call('log.act', { id: 'start', value: 'Push' }).then((r) => r.ok || r.error); await __wait(); await __wait(); o.open = [todayISO(), _wkModel(1).state, currentWeek]; await __log(); return o;
  });
  same('Sunday', [got.a, got.open], [true, ['2026-12-27', 'open', 10]]);
  await page.clock.fastForward(48 * 60000); await page.evaluate(() => { _dayTick(); });
  same('Monday', await page.evaluate(async () => { await __do('finish'); await __yes(); const s = getSessions()[0], m = _wkModel(1), o = [todayISO(), currentWeek, s.date, s.week, m.state, !!m.end.page.line, m.end.page.blocks.map((b) => b.id).slice(0, 2)]; o.push(await __do('done'), _lgScreen(1).route && _lgScreen(1).route.day); return o; }),
    ['2026-12-28', 11, '2026-12-27', 10, 'end', false, ['facts', 'records'], 'ok', '2026-12-28']);
}, { clock: { time: new Date('2026-12-27T23:41:00') }, seed: { kt_notif_offered: '1' } });
pressing('the Coach\u2019s words take the place of the page\u2019s when they land', 'end-key', async (page) => {
  const got = await page.evaluate(async () => {
    const said = () => _wkModel(1).end.page.blocks.find((b) => b.id === 'coach').text, sent = () => __fpShell.models().filter((m) => m.screen === 'workout' || m.id === _wk.id).pop(), o = {};
    o.first = said(); o.asked = window.__asks.length; window.__asks[0]('Bar speed held on all four. Next time add five pounds.'); await __wait(120); o.then = said(); const m = sent(); o.sent = m && m.end && m.end.page.blocks.find((b) => b.id === 'coach').text; return o;
  });
  same('first', [got.first, got.asked], ['A record on Bench Press. Rest well before you lift that heavy again.', 1]);
  same('then', [got.then, got.sent], n(2, 'Bar speed held on all four. Next time add five pounds.'));
}, { init: `window.__asks = []; { const f = window.fetch; window.fetch = (u, i) => !String(u).includes('anthropic') ? f(u, i) : new Promise((ok) => { if (/just-finished/.test(String(i && i.body))) window.__asks.push((t) => ok(new Response(JSON.stringify({ content: [{ type: 'text', text: t }] }), { status: 200, headers: { 'content-type': 'application/json' } }))); }); }` });
for (const how of ['at once', 'when its Undo has gone']) pressing('a workout discarded while a new round was waiting for it, another begun ' + how + ': it is the new round\u2019s', 'first', async (page) => {
  const got = await page.evaluate(async (soon) => {
    const o = {}, c = () => [getCustomRoutine().cycle || 1, currentWeek]; await __log(); lsSet('kt_routine_next', { startsOn: _mondayKeyOf(todayISO()), at: Date.now() - 86400000 * 3 }); autoAdvanceWeek(); await __wait(50); o.held = [_nrHeld, c()];
    await __do('discard'); await __yes(); await __wait(soon ? 200 : 7000); await FPScreens.call('log.act', { id: 'start', value: 'Push' }); await __wait(500); o.now = c(); o.mine = runnerSession && [runnerSession.type, runnerSession.week, runnerOpen, _wkModel(1).show.size]; return o;
  }, how === 'at once');
  same('the round', got, { held: [true, [1, 10]], now: [2, 1], mine: ['Push', 1, true, 'full'] });
});
pressing('Start pressed twice while the new round still waits for the watch\u2019s queue: it is one press, and the new round\u2019s', 'first', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, c = () => [getCustomRoutine().cycle || 1, currentWeek], start = async () => { const r = await FPScreens.call('log.act', { id: 'start', value: 'Push' }); await __wait(1000); return [r.ok, runnerOpen, c()]; };
    Capacitor.Plugins.TrovoWatch.getPendingSessions = () => new Promise((r) => setTimeout(() => r({ sessions: '[]' }), 3000));
    await __log(); lsSet('kt_routine_next', { startsOn: _mondayKeyOf(todayISO()), at: Date.now() - 86400000 * 3 }); autoAdvanceWeek(); await __wait(50); await __do('discard'); await __yes(); await __wait(200);
    o.first = await start(); o.second = await start(); await __wait(2000); o.mine = runnerSession && [runnerSession.week, runnerOpen]; o.now = c(); return o;
  });
  same('the round', got, { first: [true, false, [1, 10]], second: [true, false, [1, 10]], mine: [1, true], now: [2, 1] });
});
for (const how of ['at once', 'when its Undo has gone']) pressing('Start pressed ' + how + ' while the new round waits for the watch\u2019s queue, and another day\u2019s after it: the last one counts, and it is the new round\u2019s', 'first', async (page) => {
  const got = await page.evaluate(async (soon) => {
    const o = {}, c = () => [getCustomRoutine().cycle || 1, currentWeek], start = async (day) => { const r = await FPScreens.call('log.act', { id: 'start', value: day }); await __wait(500); return [r.ok, runnerOpen, c()]; };
    Capacitor.Plugins.TrovoWatch.getPendingSessions = () => new Promise((r) => setTimeout(() => r({ sessions: '[]' }), 3000));
    await __log(); lsSet('kt_routine_next', { startsOn: _mondayKeyOf(todayISO()), at: Date.now() - 86400000 * 3 }); autoAdvanceWeek(); await __wait(50); await __do('discard'); await __yes(); await __wait(soon ? 200 : 7000);
    o.push = await start('Push'); o.legs = await start('Legs'); for (let n = 0; n < 60 && !runnerOpen; n++) await __wait(100); o.mine = runnerSession && [runnerSession.type, runnerSession.week, runnerOpen]; o.now = c(); return o;
  }, how === 'at once');
  same('the round', got, { push: [true, false, [1, 10]], legs: [true, false, [1, 10]], mine: ['Legs', 1, true], now: [2, 1] });
});
pressing('the page\u2019s own deck knows no skipping: there an exercise left out counts as it always did', 'first', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}; await __log(); await __do('skip:Bench Press'); o.mine = _wkModel(1).count.text; _fpTabSwitch('workout', false); await __wait(150);
    o.pct = _runnerPct(); runnerSkipRest(); runnerGoTo(0); runnerEngaged = true; paintRunner(); runnerCompleteSet(); await __wait(); o.next = [runnerResting, _restNextEx(_runnerEx()).name]; o.after = _runnerPct();
    _fpTabSwitch('workout', true); await __wait(200); o.back = _wkModel(1).lifts[0].state; return o;
  });
  same('the deck', got, { mine: '1 of 13 sets', pct: 6, next: [true, 'Bench Press'], after: 13, back: 'now' });
});
pressing('the watch ends the workout just after something changed in the rest: the Lock Screen\u2019s clock is not started again', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}; o.was = await __locked(); await __do('go:Cable Fly'); _onWatchLive({ dayName: 'Push', slot: 'Push', startedAt: runnerSession.startedAt, ended: true, reps: { 'Bench Press': [4] }, weights: {} }); await __wait(); o.open = runnerOpen; o.lock = await __locked(); return o;
  });
  same('ended', got, { was: 'Bench Press | 2 of 4 | 195 lb \u00d7 4', open: false, lock: 'ended | 0 of 0 | ' });
}, { init: LOCK });
Object.entries({ 'a set put right': (m) => __set({ id: 'fix', lift: 'Bench Press', set: 0, seen: 2, count: '3' }), 'a set taken out': () => __set({ id: 'remove', lift: 'Bench Press', set: 0, seen: 2 }), 'an exercise skipped': () => __do('skip:Cable Fly') }).forEach(([what, act]) =>
  pressing('the watch is logging: ' + what + ' on the iPhone takes the workout over too', 'watch', async (page) => {
    same('over', await page.evaluate(async (f) => { const o = [_wkModel(1).button.title]; o.push(await eval('(' + f + ')()')); const m = _wkModel(1); return o.concat(m.watch ? 'watch' : 'mine', m.button.title); }, String(act)), ['Take over from your watch', 'ok', 'mine', what === 'a set taken out' ? 'Log set 2' : 'Log set 3']);
  }));
pressing('every other press on the iPhone takes the workout back from the watch', 'easy', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, on = async (k, f) => { _wristMirror = { at: Date.now() }; const r = await f(); o[k] = [r, _wristMirror ? 'watch' : 'mine']; }, L = 'Bench Press';
    await on('try', () => __do('try:' + L)); await __do('skip:Cable Fly'); await on('take', () => __do('take:Cable Fly')); await on('go', () => __do('go:' + L)); await __log(); await on('effort', () => __set({ id: 'effort', lift: L, set: 0, value: '9' }));
    await __do('go:Cable Fly'); await __log(); await __wait(400); await __do('skip:Cable Fly'); runnerSession.exercises[_runnerIdxOf('Cable Fly')].sets = 1; await on('whole', () => __do('take:Cable Fly')); return o;
  });
  same('whose it is', got, { try: ['ok', 'mine'], take: ['ok', 'mine'], go: ['ok', 'mine'], effort: ['ok', 'mine'], whole: ['ok', 'mine'] });
});
pressing('numbers told one after the other are the glass\u2019s own: the page has put no others there', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const n = () => _wkModel(1).at.n, o = []; await __do('rest.skip', _wkModel(1).button.tap.value); o.push(n());
    for (const load of ['200', '205', '202.5']) { await __set({ id: 'numbers', lift: 'Bench Press', set: 1, load }); o.push(n()); } runnerWeights['Bench Press'] = 100; paintRunner(); await __wait(); o.push(n()); return o.map((x) => x - o[0]);
  });
  same('its counter', got, [0, 0, 0, 0, 1]);
});
pressing('an exercise that is in the workout already is refused in its words, and so is an Undo that comes too late', 'first', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, at = (n) => runnerSession.exercises.findIndex((e) => e.name === n); openRunnerExEdit(at('Overhead Press')); _rExEditName = 'Cable Fly'; o.no = [_rExEditCommit(), __said()]; closeRunnerExEdit();
    openRunnerExEdit(at('Cable Fly')); runnerExRemove(); await __wait(); o.gone = [at('Cable Fly'), __said()]; const id = __fpShell.of('toast').pop().undo; openRunnerExEdit(at('Overhead Press')); _rExEditName = 'Cable Fly'; _rExEditCommit(); closeRunnerExEdit(); await FPScreens.call('toast.undo', { id }); await __wait(); await __wait(); o.late = __said(); return o;
  });
  same('said', got, { no: [null, 'Cable Fly is in this workout already. [err]'], gone: [-1, 'Cable Fly removed from today [Undo]'], late: 'Cable Fly is back in this workout already. [err]' });
});
pressing('sets from the watch: they are marked, and a press takes the workout over', 'watch', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}; o.short = _wkModel(1).button.short; o.over = await __do('takeover'); const m = _wkModel(1); o.now = [m.watch || '', m.button.title, m.rest || '', m.ask || '', m.lifts[0].sets[1].spoken];
    await __log(); o.rest = _wkModel(1).rest.head; _onWatchLive({ dayName: 'Push', slot: 'Push', startedAt: runnerSession.startedAt, reps: { 'Bench Press': [4, 4, 4, 4] }, weights: { 'Bench Press': 195 } }); await __wait(); const k = _wkModel(1);
    o.back = [k.watch ? 'watch' : '', k.rest || '', k.ask || '', k.at.lift, k.count.text]; return o;
  });
  same('taken over', [got.short, got.over, got.now], ['Take over', 'ok', ['', 'Log set 3', '', '', 'Set 2, 195 lb, 4 reps, done, from your watch']]);
  same('and on from the watch again: its rest is its own', [got.rest, got.back], ['Next: Bench Press, set 4 of 4', ['watch', '', '', 'Overhead Press', '4 of 16 sets']]);
});
pressing('a set that is answered for is in the draft by then: the page may be gone the moment after', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const d = () => { const x = JSON.parse(localStorage.getItem('kt_runner_draft')), L = 'Bench Press'; return [x.completed[L], x.weightsLog[L].join(), x.repsLog[L].join(), x.rpeLog[L].join()].join(' | '); }, o = {}; await __do('rest.skip', _wkModel(1).button.tap.value); await __wait(300);
    const now = (k, a) => { const r = _wkSet(a); o[k] = [r.ok, d()]; };
    now('log', { id: 'log', lift: 'Bench Press', set: 1, load: '200', count: '3', nonce: 'd1' }); now('effort', { id: 'effort', lift: 'Bench Press', set: 1, value: '10' });
    now('fix', { id: 'fix', lift: 'Bench Press', set: 0, seen: 2, count: '5' }); now('remove', { id: 'remove', lift: 'Bench Press', set: 0, seen: 2 }); return o;
  });
  same('kept', got, { log: [true, '2 | 195,200 | 4,3 | 8,8'], effort: [true, '2 | 195,200 | 4,3 | 8,10'], fix: [true, '2 | 195,200 | 5,3 | 8,10'], remove: [true, '1 | 200 | 3 | 10'] });
});
pressing('its picture', 'end', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, id = String(getSessions()[0].id), read = (what, key) => _wkRead(what, key);
    o.bad = [_wkShare('month', '2026-12').error, _wkShare('workout', '5').error]; o.said = _wkShare('workout', id).ok;
    for (let i = 0; i < 200 && !(_wkModel(1).picture && _wkModel(1).picture.state === 'ready'); i++) await __wait(30);
    o.pic = _wkModel(1).picture; o.pic = o.pic && [o.pic.what, o.pic.key === id, o.pic.state]; const r = read('picture', 'workout:' + id); o.png = [r.ok, /^iVBOR/.test(r.png || ''), r.name]; o.twice = read('picture', 'workout:' + id).error;
    return o;
  });
  same('refused', got.bad, ['bad-args', 'stale']);
  same('made', [got.said, got.pic, got.png, got.twice], [true, ['workout', true, 'ready'], [true, true, 'fitness-programmer-2026-12-21.png'], 'stale']);
});

// ── The page's sheets over it ── each a visit, for the lift that was pressed, whichever is up next.
pressing('which sheet each press opens', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}; o.cues = [await __open('cues:Cable Fly'), __sheets(), document.querySelector('#runnerCueNote').dataset.ex]; closeRunnerCueSheet();
    o.edit = [await __open('edit:Cable Fly'), __sheets()]; closeRunnerExEdit(); await __wait(400);
    o.swap = [await __open('swap:Cable Fly'), __sheets()]; closeRunnerExEdit(); await __wait(400);
    o.add = [await __open('add'), __sheets()]; closeRunnerExEdit(); await __wait(400);
    o.no = [await __open('edit:Nothing'), await __open('cues'), await __open('dance:Cable Fly'), await __open(5), await __open('edit:Cable Fly', 'x')];
    await __do('skip:Cable Fly'); o.out = [await __open('edit:Cable Fly'), await __open('swap:Cable Fly'), await __open('cues:Cable Fly')]; closeRunnerCueSheet(); await __wait(400);
    o.twice = [_wkOpen('edit:Bench Press').ok, _wkOpen('edit:Bench Press').error, _wkOpen('cues:Bench Press').error]; await __wait(20); o.one = __sheets(); return o;
  });
  same('cues', got.cues, ['ok', 'cues Cable Fly \u00b7 cues & notes', 'Cable Fly']);
  same('edit', got.edit, ['ok', 'edit Cable Fly']);
  same('swap', got.swap, ['ok', 'picker swap | edit Cable Fly']);
  same('add', got.add, ['ok', 'picker add | edit Triceps Pushdown']);
  same('refused', got.no, ['stale', 'stale', 'stale', 'bad-args', 'bad-args']);
  same('one left out has cues alone', got.out, ['stale', 'stale', 'ok']);
  same('one press, one sheet', [got.twice, got.one], [[true, 'busy', 'busy'], 'edit Bench Press']);
});
pressing('a load changed during the rest: the numbers follow, the Lock Screen is told, the rest runs on', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, n = _wkModel(1).at.n, ends = _wkModel(1).rest.ends; o.was = await __locked(); await __open('edit:Bench Press'); runnerExEditStepWeight(5); await __save();
    const m = _wkModel(1); o.at = [m.at.load.text, m.at.n > n]; o.rest = [m.rest.ends === ends, m.rest.total, m.rest.text]; o.now = await __locked(); o.told = __lock.length; o.left = __lock[1].seconds - Math.round((ends - Date.now()) / 1000); o.lift = __lift('Bench Press'); render(); paintRunner(); await __locked(); o.once = __lock.length; return o;
  });
  same('before', got.was, 'Bench Press | 2 of 4 | 195 lb \u00d7 4');
  same('the next set', [got.at, got.rest], [['200', true], [true, 150, '200 lb \u00d7 4']]);
  same('the Lock Screen, once', [got.now, got.told, got.once], ['Bench Press | 2 of 4 | 200 lb \u00d7 4', 2, 2]);
  assert(got.left >= 0 && got.left <= 2, 'on the clock it has: ' + got.left);
  same('the set done stays as it was', got.lift, 'now: *195 lb \u00d7 4, >200 lb \u00d7 4, 200 lb \u00d7 4, 200 lb \u00d7 4');
}, { init: LOCK });
pressing('a load changed elsewhere, a rest with nothing changed: the Lock Screen hears nothing', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    await __open('edit:Cable Fly'); runnerExEditStepWeight(5); await __save(); await __open('edit:Bench Press'); await __save(); await __set({ id: 'effort', lift: 'Bench Press', set: 0, value: '9' }); await __locked(); return [__lock.length, __lift('Cable Fly')];
  });
  same('one word', got, [1, 'todo: 40 lb \u00d7 12, 40 lb \u00d7 12, 40 lb \u00d7 12']);
}, { init: LOCK });
pressing('a swap during the rest: its sets, the question and the Lock Screen go along', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}; await __open('swap:Bench Press'); await __pick('Incline Barbell Press'); o.back = __sheets(); await __save(); const m = _wkModel(1);
    o.names = __names(); o.lift = __lift('Incline Barbell Press'); o.rest = [m.rest.total, m.rest.head]; o.ask = m.ask && m.ask.lift; o.lock = (await __locked()).split(' | ').slice(0, 2);
    o.effort = await __set({ id: 'effort', lift: 'Incline Barbell Press', set: 0, value: '10' }); o.kept = runnerRpeLog['Incline Barbell Press'].join(); o.undo = await __undo(); o.gone = __lift('Incline Barbell Press').split(',')[0]; return o;
  });
  same('the sheet stands on the pick', got.back, 'edit Incline Barbell Press');
  same('the list', got.names, 'Incline Barbell Press, Overhead Press, Incline Dumbbell Press, Cable Fly, Triceps Pushdown');
  assert(/^now: \*195 lb/.test(got.lift), 'its set went along: ' + got.lift);
  same('the rest', [got.rest, got.ask, got.lock], [[150, 'Next: Incline Barbell Press, set 2 of 4'], 'Incline Barbell Press', ['Incline Barbell Press', '2 of 4']]);
  same('the question', [got.effort, got.kept], ['ok', '10']);
  assert(got.undo === 'ok' && /^now: >/.test(got.gone), 'the Undo of its set: ' + J([got.undo, got.gone]));
}, { init: LOCK });
pressing('an exercise is added at the end, and Back from the list leaves', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, back = () => document.querySelector('#runner-ex-edit-sheet [aria-label="Back"]').click();
    await __open('add'); back(); o.back = __sheets(); await __wait(400); await __open('swap:Overhead Press'); back(); o.swap = __sheets(); await __wait(400);
    await __open('add'); await __pick('Face Pull'); o.edit = __sheets(); await __save(); o.names = __names(); o.lift = __lift('Face Pull'); o.count = _wkModel(1).count.text; o.rest = __rest().replace(/^\d+/, 'N'); o.now = _wkModel(1).at.lift; return o;
  });
  same('Back leaves', [got.back, got.swap], ['', '']);
  same('its numbers next', got.edit, 'edit Face Pull');
  same('added', [got.names, got.lift, got.count], ['Bench Press, Overhead Press, Incline Dumbbell Press, Cable Fly, Triceps Pushdown, Face Pull', 'todo: 10 reps, 10 reps, 10 reps', '1 of 19 sets']);
  same('the rest runs on', [got.rest, got.now], ['N of 150', 'Bench Press']);
}, { init: LOCK });
const drop = `window.__drop = async (name) => { await __open('edit:' + name); [...document.querySelectorAll('#runner-ex-edit-sheet button')].find((b) => b.textContent === 'Remove from today').click(); await __wait(); };`;
pressing('one taken out during the rest: another lift, then the one that was next, each with its Undo', 'next-lift', async (page) => {
  await page.evaluate(drop);   // four sets of bench done, the press is next
  const got = await page.evaluate(async () => {
    const o = {}, look = async () => { const m = _wkModel(1), l = await __locked(); return [m.at.lift, m.at.set, __rest().replace(/^\d+/, 'N'), m.rest && m.rest.head, __names().split(', ').length, l.split(' | ').slice(0, 2).join(' | ')]; };
    o.was = await look(); await __drop('Cable Fly'); o.said = __said(); o.other = await look(); o.undo = await __undo(); o.back = await look();
    await __drop('Overhead Press'); o.next = await look(); o.undo2 = await __undo(); o.back2 = await look(); return o;
  });
  same('before', got.was, ['Overhead Press', 0, 'N of 150', 'Next: Overhead Press, set 1 of 3', 5, 'Overhead Press | 1 of 3']);
  same('another lift goes, the rest runs on', [got.said, got.other], ['Cable Fly removed from today [Undo]', ['Overhead Press', 0, 'N of 150', 'Next: Overhead Press, set 1 of 3', 4, 'Overhead Press | 1 of 3']]);
  same('and comes back', [got.undo, got.back], ['ok', ['Overhead Press', 0, 'N of 150', 'Next: Overhead Press, set 1 of 3', 5, 'Overhead Press | 1 of 3']]);
  same('the next one goes: the one after it is next', got.next, ['Incline Dumbbell Press', 0, 'N of 150', 'Next: Incline Dumbbell Press, set 1 of 3', 4, 'Incline Dumbbell Press | 1 of 3']);
  same('and comes back as the next', [got.undo2, got.back2], ['ok', ['Overhead Press', 0, 'N of 150', 'Next: Overhead Press, set 1 of 3', 5, 'Overhead Press | 1 of 3']]);
}, { init: LOCK });
pressing('the lift just done is taken out: its sets go, the rest runs on without its question', 'record', async (page) => {
  await page.evaluate(drop);
  const got = await page.evaluate(async () => {
    const o = {}; await __drop('Bench Press'); o.asked = __pageAsked(); await __pageYes(); const m = _wkModel(1); o.now = [m.at.lift, __rest().replace(/^\d+/, 'N'), !!m.ask, !!m.record, m.count.text]; o.undo = await __undo(); const k = _wkModel(1); o.back = [k.at.lift, k.at.set, k.count.text, __lift('Bench Press').split(',')[0], k.ask && k.ask.lift]; return o;
  });
  same('asked', got.asked, 'Remove Bench Press? | 1 logged set on it will be dropped from this workout. | Cancel | Remove');
  same('gone', got.now, ['Overhead Press', 'N of 150', false, false, '0 of 12 sets']);
  same('back', [got.undo, got.back], ['ok', ['Bench Press', 1, '1 of 16 sets', 'now: *195 lb \u00d7 4', 'Bench Press']]);
}, { init: LOCK });
pressing('what its sheets refuse is said of a workout, and names no button that is not there', 'record', async (page) => {
  await page.evaluate(drop);
  const got = await page.evaluate(async () => {
    const o = {}; await __open('swap:Overhead Press'); await __pick('Cable Fly'); o.swap = __said(); await __wait(400); document.getElementById('toast').textContent = '';
    closeRunnerExEdit(); await __wait(400); await __open('add'); await __pick('Cable Fly'); o.add = __said(); closeRunnerExEdit(); await __wait(400);
    await __drop('Cable Fly'); await __open('add'); await __pick('Cable Fly'); await __save(); return o;
  });
  same('swapped onto another', got.swap, 'Cable Fly is in this workout already. [err]'); same('added twice', got.add, 'Cable Fly is in this workout already. [err]');
  same('the only one', await page.evaluate(async () => { runnerSession.exercises.splice(1); await __drop('Bench Press'); return __said(); }), 'This is the only exercise. Discard the workout instead. [err]');
}, { init: LOCK });
pressing('a note is kept with the lift its sheet was opened for', 'first', async (page) => {
  same('the note', await page.evaluate(async () => { await __open('cues:Cable Fly'); document.getElementById('runnerCueNote').value = 'Seat 4'; closeRunnerCueSheet(); return Object.entries(JSON.parse(localStorage.getItem('kt_ex_notes'))).map(([k, v]) => k + ': ' + v.text); }), ['Cable Fly: Seat 4']);
});

// ── The effort, in the words it was asked in ── it is stored as 10 less what was left.
pressing('what a set had to spare is said as the question asks it, on every screen of the iPhone\u2019s own', 'end', async (page) => {
  const got = await page.evaluate(() => {
    const lines = (x) => Array.isArray(x) ? x.flatMap(lines) : x && typeof x === 'object' ? [].concat(x.lines || [], x.sets || []).filter((l) => / \u00d7 /.test(l) && typeof l === 'string').concat(Object.values(x).flatMap(lines)) : [];
    const o = { end: [...new Set(lines(JSON.parse(_nativeJSON(_wkModel(1)))))], day: [...new Set(lines(_prgRead('page', 'day:' + todayISO())))] };
    o.said = [10, 9.5, 9, 8.5, 8, 7, 6.5, 6, 5].map(_effortSaid); o.hold = _prgDoneSets({ name: 'Plank', reps: [45, 40], rpeLog: [7, 7] }, 'Plank');
    _doneToday = () => null; _progressionLifts = _plateauLifts = () => [];
    const note = (e) => fallbackCoachCard({ type: 'lift', dayName: 'Push', exercises: [Object.assign({ isMain: true }, e)] }, true).message;
    o.notes = [{ name: 'Leg Curl', weight: 185 }, { name: 'Pull Up', weight: 0, rpe: 9 }, { name: 'Leg Curl', weight: 0, rpe: 6.5 }, { name: 'Leg Curl', weight: 185, rpe: 10 }].map(note);
    const all = getSessions(); all.forEach((s) => s.exercises.forEach((x) => { if (x.name === 'Bench Press') x.rpeLog = [8, 9, 9, 10]; })); lsSet('kt_sessions', all); o.limit = note({ name: 'Bench Press', weight: 195 });
    const avg = () => [10, 9.7, 8.3, 8, 5.2].map((e) => { _avgRpe = () => e; return _prgPageTotals().blocks.find((b) => b.id === 'avg').rows.find((r) => r.id === 'avg.effort').value; }); o.avg = avg();
    FP_WORKOUT = false; o.deck = [_effortSaid(8), note({ name: 'Leg Curl', weight: 185 })]; o.avgDeck = avg(); return o;
  });
  const LINES = ['195 lb \u00d7 4, 2 more possible', '115 lb \u00d7 6, 2 more possible', '60 lb \u00d7 10, 1 more possible', '35 lb \u00d7 12, 1 more possible', '55 lb \u00d7 12, 1 more possible'];
  same('the summary', got.end, LINES); same('the day it was filed on', got.day, LINES);
  same('each number', got.said, ['to the limit', 'at most 1 more possible', '1 more possible', '1 to 2 more possible', '2 more possible', '3 more possible', '3 to 4 more possible', '4 or more possible', '4 or more possible']);
  same('a hold is asked nothing', got.hold, { sets: ['45 s', '40 s'], most: 45, effort: '' });
  same('the note before the workout', got.notes, ['Leg Curl is the main lift, at 185 lb. End each set with 2 more possible, and earlier if you slow down.',
    'Pull Up is the main lift, with your body weight. End each set with 1 more possible, and earlier if you slow down.',
    'Leg Curl is the main lift, at a load you choose. End each set with 3 to 4 more possible, and earlier if you slow down.',
    'Leg Curl is the main lift, at 185 lb. It may go to your limit today.']);
  same('and after a hard one', got.limit, 'Bench Press was close to your limit last time. Stay at 195 lb and stop one rep early.');
  same('and an average', got.avg, ['to the limit', 'at most 1 more possible', '1 to 2 more possible', '2 more possible', '4 or more possible']);
  same('beside the deck it stays a figure', got.avgDeck, ['10 of 10', '9.7 of 10', '8.3 of 10', '8 of 10', '5.2 of 10']);
  same('the deck asks in RPE, and its words stay', got.deck, ['effort 8', 'Leg Curl is the main lift, at 185 lb, effort 8. Stop one rep early if you slow down.']);
});

pressing('an effort the Coach wrote in words of its own, and a main lift nobody asks about', 'end', async (page) => {
  const got = await page.evaluate(() => {
    const o = { said: ['8-9', '7\u20138', '9-10', '6-7', '10', '8', 'hard', ''].map(_effortSaid) }; _doneToday = () => null; _progressionLifts = _plateauLifts = () => [];
    const note = (e) => fallbackCoachCard({ type: 'lift', dayName: 'Push', exercises: [Object.assign({ isMain: true }, e)] }, true).message;
    o.notes = [{ name: 'Leg Curl', weight: 185, rpe: '8-9' }, { name: 'Leg Curl', weight: 185, rpe: 'hard' }, { name: 'Plank', weight: 0, rpe: 8 }, { name: 'Farmer Carry', weight: 70, rpe: 8 }].map(note);
    o.day = _prgLines({ id: 1, type: 'Push', date: todayISO(), exercises: [['Leg Curl', 'hard'], ['Leg Curl', '8-9'], ['Farmer Carry', 7], ['Plank', 7]].map((e) => ({ name: e[0], sets: 3, reps: 10, weight: 90, rpe: e[1] })) }).map((l) => l.sub);
    const all = getSessions(); all[0].exercises.push({ name: 'Farmer Carry', sets: 2, reps: [40, 40], weight: 70, rpe: 9, rpeLog: [9, 9] }); lsSet('kt_sessions', all); o.hard = note({ name: 'Farmer Carry', weight: 70, rpe: 9 });
    FP_WORKOUT = false; o.deck = note({ name: 'Farmer Carry', weight: 70, rpe: 9 }); return o;
  });
  same('each', got.said, ['1 to 2 more possible', '2 to 3 more possible', 'at most 1 more possible', '3 to 4 more possible', 'to the limit', '2 more possible', '', '']);
  same('the note before the workout', got.notes, ['Leg Curl is the main lift, at 185 lb. End each set with 1 to 2 more possible, and earlier if you slow down.', 'Leg Curl is the main lift, at 185 lb.',
    'Plank is the main lift, with your body weight.', 'Farmer Carry is the main lift, at 70 lb.']);
  same('a log\u2019s line', got.day.map((l) => l.replace(/, first time/, '')), ['Best of 3 sets', 'Best of 3 sets, 1 to 2 more possible', 'Best of 3 sets', 'Best of 3 sets']);
  same('a carry planned hard was not said to be hard; the deck asks', [got.hard, got.deck], ['Farmer Carry is the main lift, at 70 lb.', 'Farmer Carry was close to your limit last time, effort 9. Stay at 70 lb and stop one rep early.']);
});
pressing('the next weight is offered where every set was easy, and never for a carry, which nobody is asked about', 'easy', async (page) => {
  const got = await page.evaluate(() => {
    const ex = _runnerEx(), last = (log) => { const all = getSessions(); all.forEach((s) => s.exercises.forEach((x) => { if (x.name === ex.name) { x.rpeLog = log; x.rpe = Math.round(log.reduce((a, b) => a + b, 0) / log.length); } })); lsSet('kt_sessions', all); return !!_overloadSuggestion(ex); };
    const o = { sets: [[7, 7, 7, 7], [6, 6, 7, 10], [6, 7, 8, 7], [6, 6, 6, 6]].map(last) }, all = getSessions();
    all[0].exercises.push({ name: 'Farmer Carry', sets: 2, reps: [40, 40], weight: 70, rpe: 7, rpeLog: [7, 7] }); lsSet('kt_sessions', all);
    const carry = { name: 'Farmer Carry', sets: 2, reps: 40, weight: 70, rpe: 7 }; o.carry = !!_overloadSuggestion(carry); FP_WORKOUT = false; o.deck = !!_overloadSuggestion(carry); return o;
  });
  same('by its sets', got.sets, [true, false, false, true]); same('a carry: here, and on the deck, which asks about it', [got.carry, got.deck], [false, true]);
});
pressing('an effort nobody gave counts nowhere: no +5 for a carry or a hold, and none in the averages; an old log goes by its hardest set', 'first', async (page) => {
  const got = await page.evaluate(() => {
    const o = {}, cr = getCustomRoutine(), rest = getSessions().slice(1), first = getSessions()[0], put = (...xs) => { lsSet('kt_sessions', [Object.assign({}, first, { type: 'Push', date: addDays(_mostRecentMonday(), -7), exercises: xs })].concat(rest)); };
    const X = (name, effort, more) => Object.assign({ name, isMain: true, sets: 3, reps: [40, 40, 40], weight: 70, weightLog: [70, 70, 70], rpe: effort, rpeLog: [effort, effort, effort] }, more);
    const offered = (name, more) => { cr.weeks.forEach((w) => { w.push = [{ name, sets: 3, reps: 40, weight: 70, rpe: 7, isMain: true }]; }); lsSet('kt_routine', cr); put(X(name, 7, more)); return _progressionLifts().map((x) => x.name).join(); };
    const all = () => { const r = { offers: ['Farmer Carry', 'Weighted Plank', 'Hack Squat'].map((x) => offered(x)), blank: offered('Hack Squat', { rpeLog: ['', '', ''] }) }; put(X('Farmer Carry', 7), X('Hack Squat', 9)); r.mixed = _cmpAvgRpe(getSessions()[0]); lsSet('kt_sessions', getSessions().slice(0, 1)); r.month = _avgRpe(28); put(X('Farmer Carry', 7), X('Plank', 8)); r.none = _cmpAvgRpe(getSessions()[0]); put(X('Hack Squat', 8, { rpeLog: undefined }), X('Farmer Carry', 6, { rpeLog: undefined })); lsSet('kt_sessions', getSessions().slice(0, 1)); r.one = [_cmpAvgRpe(getSessions()[0]), _avgRpe(28)]; return r; };
    const old = (l) => { put({ name: 'Bench Press', isMain: true, sets: l.map((rpe) => ({ reps: 5, weight: 195, rpe })) }); return !!_overloadSuggestion({ name: 'Bench Press', sets: 4, reps: 5, weight: 195 }); };
    o.old = [[6, 7, 8, 10], [10, 6, 6, 6], [6, 7, 7, 6]].map(old); o.own = all(); FP_WORKOUT = false; o.deck = all(); return o;
  });
  same('an old log', got.old, [false, false, true]);
  same('here', got.own, { offers: ['', '', 'Hack Squat'], blank: '', mixed: 9, month: 9, none: null, one: [8, 8] });
  same('on the deck, which asks about each', got.deck, { offers: ['Farmer Carry', 'Weighted Plank', 'Hack Squat'], blank: '', mixed: 8, month: 8, none: 7.5, one: [7, 7] });
});
pressing('an exercise skipped here and done elsewhere is done: with Log all on the page\u2019s own deck, or on the watch', 'first', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, l = (k) => { const x = _wkModel(1).lifts[k]; return [x.state, x.row.sub || x.row.sets, x.menu.map((r) => r.title).slice(1).join()]; };
    await __do('skip:Overhead Press'); o.out = l(1)[0]; _fpTabSwitch('workout', false); await __wait(150); runnerGoTo(1); runnerLogAllAtTarget(); _fpTabSwitch('workout', true); await __wait(200); o.deck = l(1);
    await __do('skip:Cable Fly'); const live = (n) => _onWatchLive({ dayName: 'Push', slot: 'Push', startedAt: runnerSession.startedAt, reps: { 'Overhead Press': [6, 6, 6], 'Cable Fly': Array(n).fill(12) }, weights: { 'Cable Fly': 35 } });
    live(0); await __wait(); o.quiet = l(3)[0]; live(1); await __wait(); o.watch = l(3)[0]; await __wait(400); await __do('skip:Cable Fly'); live(1); await __wait(); o.again = l(3)[0];
    // and once a set of it was put right on the iPhone, which owns it then
    await __set({ id: 'fix', lift: 'Cable Fly', set: 0, seen: 1, count: '11' }); live(1); await __wait(); o.fixed = l(3)[0]; live(2); await __wait(); o.more = [l(3)[0], runnerRepsLog['Cable Fly'].join()]; return o;
  });
  same('on the deck', [got.out, got.deck[0], got.deck[2]], ['out', 'done', 'Sets, reps and weight,Swap for another exercise,One more set']);
  same('on the watch: a set of it takes it up, its older ones do not', [got.quiet, got.watch, got.again], ['out', 'now', 'out']);
  same('one put right here: the next set there takes it up too', [got.fixed, got.more], ['out', ['now', '11,12']]);
});
pressing('a set logged on the page\u2019s own deck in between: the record and the question of the one before it are over', 'record', async (page) => {
  const got = await page.evaluate(async () => {
    const o = {}, m = () => { const x = _wkModel(1); return [x.at.title, x.record ? 'record' : '-', x.ask ? x.ask.lift + ' ' + x.ask.set : '-', x.say ? 'say' : '-']; }; o.was = m();
    _fpTabSwitch('workout', false); await __wait(150); runnerSkipRest(); runnerWeights['Bench Press'] = 185; runnerEngaged = true; runnerCompleteSet(); await __wait(); _fpTabSwitch('workout', true); await __wait(200); o.now = m(); return o;
  });
  same('the model', got, { was: ['Set 2 of 4', 'record', 'Bench Press 0', 'say'], now: ['Set 3 of 4', '-', '-', '-'] });
});
pressing('its switch changes what the Log beside it says at once, with no workout under way', 'end', async (page) => {
  const got = await page.evaluate(async () => {
    await __do('done'); await __wait(200); const n = () => __fpShell.of('model').filter((m) => m.screen === 'log').length, o = {}; let was = n();
    _fpTabSwitch('workout', false); await __wait(300); o.off = n() > was; was = n(); _fpTabSwitch('workout', true); await __wait(300); o.on = n() > was; was = n(); render(); await __wait(300); o.still = n() === was; return o;
  });
  same('a new model each time', got, { off: true, on: true, still: true });
});
pressing('the picture of a workout says its effort as Progress does', 'end', async (page) => {
  const got = await page.evaluate(() => {
    const s = getSessions().find((x) => x.id === _wk.end.id), said = [], was = CanvasRenderingContext2D.prototype.fillText; CanvasRenderingContext2D.prototype.fillText = function (t) { said.push(String(t)); return was.apply(this, arguments); };
    const draw = () => { said.length = 0; _paintShareCard(_shareCardModel(s), _shareCardPalette()); return said.filter((t) => /RPE|effort/.test(t)); };
    const o = { own: draw() }; FP_WORKOUT = false; o.deck = draw(); return o;
  });
  assert(got.own.length === 1 && /sets \u00b7 effort \d(\.\d)? of 10$/.test(got.own[0]), 'the iPhone\u2019s own: ' + J(got.own)); assert(got.deck.length === 1 && /avg RPE \d/.test(got.deck[0]), 'the deck\u2019s: ' + J(got.deck));
});

// ── How the app works ── the help page speaks of the screens this iPhone draws, and of the web's where those stand.
pressing('How the app works tells of the iPhone\u2019s own workout and Log, each sentence true of them', 'easy', async (page) => {
  const read = () => page.evaluate(() => {
    openWorkflow(); const o = {}; document.querySelectorAll('#wf-view .ed-row').forEach((e) => { const t = e.querySelector('.ed-row-title'); if (t) o[t.textContent] = [...e.querySelectorAll('.ed-row-sub')].map((x) => x.textContent); }); closeWorkflow(); return o;
  });
  const own = await read(), said = (t) => (own[t] || ['']).join(' | ');
  same('the workout and the Log', ['Log', 'Progression hints', 'Rest timer', 'Effort per set', 'Nothing is stuck', 'Change the workout as you go', 'Fix a wrong entry', 'Peek any lift\'s trend'].map((t) => said(t)), [
    'Today\'s plan and the workout itself: sets, reps and rest. Runs, body weight and other sports are logged here too.',
    'If you did today\'s reps in every set last time, and had 3 or more left, the next weight is offered. Tap it to use it. | Last time this felt easy. Try 200 lb',
    'Starts by itself after every set but the last one of the workout; in a superset, after the second exercise. Make it shorter or longer, or skip it.',
    'After a set you are asked how many more you could have done: 0, 1, 2, 3 or 4+. The offer of the next weight and the weekly review read it. It starts at what the plan asks for, then stays where you last put it for that exercise. A hold or a carry is not asked about.',
    'Tap a set you logged to put it right or take it out. A finished exercise takes one more set, and a skipped one can be taken up again.',
    'The menu of an exercise swaps it for another or skips it. Sets, reps and weight in that menu changes them, or takes the exercise out. The menu of the workout adds one. Search 260+ exercises by name, muscle or equipment \u2014 or type your own and it joins your library. | ALSO UPDATE MY PROGRAMME \u00b7 THIS WEEK ONWARD',
    'The Coach can correct the lift, sets, reps or load of a recent workout, and delete a recent log. For a wrong date, a run, another activity or an older workout, tap the day in the calendar on Progress. A weigh-in is taken out on Log \u2192 Body \u2192 All weigh-ins. | "last session\'s bench was 175, not 185"',
    'Tap an exercise in today\'s workout to see how far it has come \u2014 before you decide how heavy to go. | Log \u2192 Bench Press']);
  const facts = await page.evaluate(() => {
    const h = _wkModel(1).at.hint, o = { hint: h.text + ' ' + h.button.title, answers: _WK_LEFT.map((x) => x[1].toLowerCase()), menu: _wkModel(1).lifts[0].menu.map((r) => r.title), all: _wkModel(1).menu.map((r) => r.title) };
    o.left = [7, 8].map((e) => { const all = getSessions(); all.forEach((s) => s.exercises.forEach((x) => { if (x.name === 'Bench Press') { x.rpe = e; x.rpeLog = undefined; } })); lsSet('kt_sessions', all); return !!_overloadSuggestion(_runnerEx()); });
    lsSet('kt_bw', [{ id: 1, date: todayISO(), weight: 180 }]); const w = _LG_PAGES.weighins(); o.weigh = w.title; o.out = JSON.stringify(w).includes('delete:weight:1');
    openRunnerExEdit(0); o.sheet = [...document.querySelectorAll('#runner-ex-edit-sheet button')].some((b) => /Remove from today/.test(b.textContent)); closeRunnerExEdit(); return o;
  });
  same('the offer of the next weight', [own['Progression hints'][1], facts.left], [facts.hint, [true, false]]);
  assert(said('Effort per set').includes(': ' + facts.answers.slice(0, 4).join(', ') + ' or ' + facts.answers[4] + '.'), 'the answers: ' + J(facts.answers));
  same('the menus', [facts.menu.slice(1, 3), facts.menu.includes('Skip this exercise'), facts.sheet, facts.all[0], facts.weigh, facts.out], [['Sets, reps and weight', 'Swap for another exercise'], true, true, 'Add an exercise', 'All weigh-ins', true]);
  const gone = await page.evaluate(() => { const S = _fp.over.log; window.__was = [S.up, S.cold, S.wait]; S.up = S.cold = S.wait = false; }).then(read);
  assert(/has its \u00d7 on Log \u2192 Body\.$/.test(gone['Fix a wrong entry'][0]), 'a Log that is wanted and not up: ' + J(gone['Fix a wrong entry']));
  const web = await page.evaluate(() => { const S = _fp.over.log; [S.up, S.cold, S.wait] = window.__was; FP_WORKOUT = false; }).then(read);
  assert(/^Tap the RPE your set actually cost/.test(web['Effort per set'][0]) && web['Change the session as you go'] && /All weigh-ins/.test(web['Fix a wrong entry'][0]), 'the deck\u2019s sentences under a native Log: ' + J(web['Effort per set']));
  await page.evaluate(() => { FP_LOG = false; });
  assert(/has its \u00d7 on Log \u2192 Body\.$/.test((await read())['Fix a wrong entry'][0]), 'the web Log\u2019s own');
});

// ── The Log beside it ── the small bar offers Resume, so the Log's own button for it goes; its line and Discard stay.
const LOGDAY = `window.__day = (iso) => { const p = _lgModel(1).places[0].pages.find((x) => x.id === iso), b = (id) => (p.blocks.find((x) => x.id === id) || {}); const l = b('since'), m = b('more');
  return [p.title, l.text ? l.text + (l.action ? ' [' + l.action.title + ']' : '') : '-', (m.buttons || []).map((x) => x.title).join(', ') || '-', p.float ? p.float.title + (p.float.note || '') : '-']; };
  window.__logact = async (id, v) => { const r = await FPScreens.call('log.act', v === undefined ? { id } : { id, value: v }); await __wait(); await __wait(); return r.ok ? 'ok' : r.error; };`;
pressing('the Log while one waits, and while the small bar stands', 'waiting', async (page) => {
  await page.evaluate(LOGDAY);
  const got = await page.evaluate(async () => {
    const o = {}, page = async (key) => { const r = await FPScreens.call('log.read', { what: 'page', key }); return r.page && r.page.float ? r.page.float.title : r.ok ? 'no float' : r.error; };
    o.today = __day('2026-12-21'); o.tuesday = __day('2026-12-22'); o.read = [await page('workout:Push'), await page('workout:Pull')];
    o.resumed = [await __logact('resume'), runnerOpen, _wkModel(1).show.size]; await __fpShell.size('small'); await __wait(); o.small = __day('2026-12-21'); return o;
  });
  same('today, one waiting', got.today, ['Push day', 'Started 18 minutes ago [Discard]', '-', '-']);
  same('Tuesday', got.tuesday, ['Pull day', '-', 'Start Pull instead, Move Pull to another day', '-']);
  same('its pages', got.read, ['no float', 'Start Pull']);
  same('resumed', got.resumed, ['ok', true, 'full']);
  same('today, the small bar', got.small, ['Push day', 'Started 18 minutes ago [Discard]', '-', '-']);
});
pressing('the Log\u2019s Discard is the workout\u2019s: asked once, with its Undo', 'waiting', async (page) => {
  await page.evaluate(LOGDAY);
  const got = await page.evaluate(async () => { const o = {}; o.a = await __logact('discard'); o.q = __asked(); o.y = await __yes(); o.said = __said(); o.there = _wkThere(); o.today = __day('2026-12-21'); o.undo = await __undo(); o.back = [_wkThere(), _wkModel(1).state, _wkModel(1).count.text]; return o; });
  same('asked', [got.a, got.q], ['ok', 'Discard this workout? | Your 7 sets are thrown away. | Discard | Cancel | danger']);
  same('gone', [got.y, got.said, got.there, got.today], ['ok', 'Workout discarded [Undo]', false, ['Push day', '-', 'Move Push to another day, Change the week', 'Start Push']]);
  same('and back', [got.undo, got.back], ['ok', [true, 'waiting', '7 of 16 sets']]);
});
pressing('another day started from the Log beside it asks, then takes its place', 'resting', async (page) => {
  await page.evaluate(LOGDAY);
  const got = await page.evaluate(async () => { const o = {}; await __fpShell.size('small'); await __wait(); o.a = await __logact('start', 'Pull'); o.q = __asked(); o.no = await __yes(true); o.still = _wkModel(1).title; await __wait(400); await __logact('start', 'Pull'); await __yes(); const m = _wkModel(1); o.now = [m.title, m.state, m.show.size, m.count.done, runnerResting]; return o; });
  same('asked', [got.a, got.q], ['ok', 'Push is under way | 2 sets logged. Starting Pull discards them. | Discard and start Pull | Cancel | danger']);
  same('kept', [got.no, got.still], ['ok', 'Push day']); same('Pull', got.now, ['Pull day', 'open', 'full', 0, false]);
});

pressing('another day started in a rest: the Lock Screen\u2019s clock and its alert go with the workout they were of', 'record', async (page) => {
  await page.evaluate(LOGDAY);
  const got = await page.evaluate(async () => {
    const o = {}, LN = Capacitor.Plugins.LocalNotifications, gone = []; LN.checkPermissions = () => Promise.resolve({ display: 'granted' }); LN.cancel = (x) => { gone.push(...x.notifications.map((n) => n.id)); return Promise.resolve(); };
    o.was = await __locked(); await __fpShell.size('small'); await __wait(); await __logact('start', 'Pull'); await __yes(); o.now = [_wkModel(1).title, runnerResting, !!runnerRestTick, runnerRestEndsAt]; o.lock = await __locked(); o.alert = gone.includes(REST_NOTIF_ID) ? 'taken back' : 'still set'; return o;
  });
  same('Pull', got, { was: 'Bench Press | 2 of 4 | 195 lb \u00d7 4', now: ['Pull day', false, false, 0], lock: 'ended | 0 of 0 | ', alert: 'taken back' });
}, { init: LOCK });

// ── Random workouts on both screens ── sets with numbers and an effort, corrections, removals, Undos, all sets at once, one set
// more: after every step the native workout holds what the page's own deck holds, and the end files the same bytes. One walk for
// both pages: what is picked comes from the workout alone. FP162_RUNS=<n> asks for more of them, FP162_SEED for others.
const WALK = async (a) => {
  let x = a.seed, did = '', loose = {}; const rnd = (n) => (x = (x * 48271) % 2147483647) % n, pick = (l) => l[rnd(l.length)], J = JSON.stringify, N = a.native, out = [], first = [0], T = () => a.T + (out.length - first[0]) * 60000;   // a minute a step, each workout from the same moment
 
  const wait = async () => { for (let i = 0; i < 3; i++) await new Promise((r) => setTimeout(r, 0)); }, must = (r, what) => { if (!r || r.ok !== true) throw new Error(what + ': ' + J(r)); };
  const act = async (id, v) => { _lgTap = {}; must(_wkAct(id, v), id); await wait(); }, set = async (o) => { must(_wkSet(o), J(o)); await wait(); };
  const stored = () => { const o = {}; Object.keys(localStorage).filter((k) => /^kt_/.test(k) && !/^kt_(last_open|wch_log|err_log|notif_offered|routine_backup_scope)$/.test(k)).sort().forEach((k) => { o[k] = localStorage.getItem(k); }); if (o.kt_prs) o.kt_prs = J(Object.entries(JSON.parse(o.kt_prs)).sort()); return o; };
  const lifts = () => runnerSession.exercises.map((e, i) => ({ i, e, name: e.name, done: runnerCompleted[e.name] || 0, sets: parseInt(e.sets) })), begun = () => lifts().filter((l) => l.done);
  const at = (l) => { if (runnerExIdx !== l.i || runnerResting) runnerGoTo(l.i); };   // the web: the lift's card
  // the numbers as they stand, or others (typed where a set was taken out: the web's are the plan's again then, here a changed
  // one stays); the effort is the chip before the set on the web, the answer in the rest after it here. None in a pair: there
  // the first one's answer comes after the second's set, and with it the next proposal.
  const log = async (l) => {
    const typed = rnd(2) || loose[l.name] || !(parseInt(runnerReps[l.name]) > 0), w = typed ? 2.5 * rnd(100) : null, r = typed ? 1 + rnd(20) : null, v = rnd(5) < 3 && !_timedLift(l.name) && !l.e.ss && !(runnerSession.exercises[l.i - 1] || {}).ss ? 6 + rnd(5) : 0; delete loose[l.name];
    did = [l.name, l.done, typed ? w + ' x ' + r : 'as it stands', v].join(' ');
    if (!N) { at(l); if (l.done >= l.sets) runnerExtraSet(); if (typed) { runnerSetWeight(w); runnerSetReps(r); } if (v) runnerSetRpe(v); runnerCompleteSet(); return; }
    if (l.e.out) await act('take:' + l.name); if (l.done >= l.sets) await act('more:' + l.name); else if (_wkModel(0).at.lift !== l.name) await act('go:' + l.name);
    await set(Object.assign({ id: 'log', lift: l.name, set: l.done, nonce: 'r' + a.seed + ' ' + out.length }, typed ? { load: String(w), count: String(r) } : {}));
    for (let q = _wkModel(0).ask; q && !q.said; q = _wkModel(0).ask) await set({ id: 'effort', lift: q.lift, set: q.set, value: v && q.lift === l.name && q.set === l.done ? String(v) : q.chosen });
  };
  const steps = {
    log: () => { const L = lifts(), left = L.filter((l) => l.done < l.sets), was = left.find((l) => l.done && l.done < l.sets); return log(!left.length ? pick(L) : was && rnd(3) ? was : pick(left)).then(() => 1); },
    more: async () => { const L = lifts().filter((l) => l.done >= l.sets); if (L.length) { await log(pick(L)); return 1; } },
    fix: async () => { const L = begun(); if (!L.length) return; const l = pick(L), k = rnd(l.done), w = String(2.5 * rnd(100)), r = String(1 + rnd(20)); did = [l.name, k, w + ' x ' + r].join(' ');
      if (N) return set({ id: 'fix', lift: l.name, set: k, seen: l.done, load: w, count: r }); at(l); runnerStartEditSet(k); document.getElementById('kt-edit-w').value = w; document.getElementById('kt-edit-r').value = r; runnerSaveEditSet(); },
    remove: async () => { const L = begun(); if (!L.length) return; const l = pick(L), k = rnd(l.done); did = l.name + ' ' + k; loose[l.name] = 1; if (N) await set({ id: 'remove', lift: l.name, set: k, seen: l.done }); else { at(l); runnerUndoSetAt(k); } return 1; },
    all: async () => { const L = lifts().filter((l) => !l.done && l.sets > 1 && _logAllOk(l.e)); if (!L.length) return; const l = pick(L); did = l.name;
      if (N) { if (l.e.out) await act('take:' + l.name); await act('all:' + l.name); must(await FPScreens.call('confirm', { id: __fpShell.of('confirm').pop().id, yes: true }), 'yes'); await wait(); } else { at(l); runnerLogAllAtTarget(); } return 1; },
    skip: async () => { const L = lifts().filter((l) => l.done < l.sets && !l.e.out); if (N && L.length > 1) await act('skip:' + L[0].name); },   // left out for now: the web has no such thing
    undo: async () => { if (N) { const t = __fpShell.of('toast').pop(); must(await FPScreens.call('toast.undo', { id: t.undo }), 'Undo of ' + t.text); } else document.querySelector('#toast .kt-toast-undo').click(); },
  };
  const names = ['log', 'log', 'log', 'log', 'log', 'log', 'more', 'fix', 'fix', 'remove', 'all', 'skip'];
  checkMilestones = () => {};   // on the native summary they are lines, on the web toasts
  for (let run = 0; run < a.runs; run++) {
    const was = stored(); let undo = 0; first[0] = out.length; loose = {}; const step = async (name, f) => { const t = T(); Date.now = () => t; did = ''; undo = await f(); await wait(); if (runnerSession) out.push([run, name + (did ? ' ' + did : ''), J([runnerCompleted, runnerRepsLog, runnerWeightsLog].map((m) => Object.entries(m).filter((e) => runnerCompleted[e[0]]).sort()))]); };
    await step('start', async () => { startTodaySession(); if (!N) openDeckRunner(); });
    for (let i = 0, k = 6 + rnd(24); i < k; i++) { const name = undo && !rnd(4) ? 'undo' : pick(names); await step(name, steps[name]); }
    await step('last', () => log(lifts()[0]).then(() => 0));
    const end = T(); Date.now = () => end;
    if (N) { await act('finish'); if (_wkModel(0).state !== 'end') { must(await FPScreens.call('confirm', { id: __fpShell.of('confirm').pop().id, yes: true }), 'yes'); await wait(); } await act('done'); } else { runnerFinishSession(); for (let i = 0; i < 100 && !document.getElementById('completeSheetOverlay'); i++) await new Promise((r) => setTimeout(r, 10)); closeCompleteSheet(); }
    await wait(); const now = stored(); out.push([run, 'filed', J(Object.keys(Object.assign({}, was, now)).filter((k) => was[k] !== now[k]).sort().map((k) => [k, now[k]]))]);
    Object.keys(now).concat(Object.keys(was)).forEach((k) => { if (was[k] !== now[k] && k !== 'kt_prs') _lsPut(k, was[k] === undefined ? null : was[k]); }); recomputePRs();
  }
  return out;
};
serial('162 random workouts: the native one holds after every step what the page\u2019s own deck holds, and files the same bytes', async () => {
  const runs = +process.env.FP162_RUNS || 30, n = {};
  for (const [i, name] of ['first', 'odd'].entries()) {
    const st = STATES[name], a = { seed: 6800 + 31 * i + (+process.env.FP162_SEED || 0), runs: Math.ceil(runs / 2), T: Date.parse(st.now) + 5000 }, opts = { seed: st.seed, clock: { time: new Date(st.now) } }; let web, mine;
    const walk = async (o, b) => { const app = await boot(Object.assign({}, opts, PAGE ? { html: PAGE } : {}, o)); try { if (b.native) await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 }); const r = await app.page.evaluate(`(${WALK})(${J(b)})`); assert(!app.errors.length, 'no page error: ' + app.errors.join(' | ')); return r; } finally { await app.close(); } };
    web = await walk({}, a); mine = await walk({ native: true, shell: 'tabs68' }, Object.assign({ native: true }, a));
    for (let s = 0; s < Math.max(web.length, mine.length); s++) { const w = web[s] || [], m = mine[s] || []; const kind = String(w[1]).split(' ')[0]; n[kind] = (n[kind] || 0) + 1;
      if (J(w) !== J(m)) throw new Error('ASSERT: ' + name + ', seed ' + a.seed + ', step ' + s + ' of run ' + w[0] + ' after ' + web.slice(Math.max(web.findIndex((y) => y[0] === w[0]), s - 12), s).map((y) => y[1]).join(', ') + ':\n      native ' + m.join(' ').slice(0, 1500) + '\n      web    ' + w.join(' ').slice(0, 1500)); }
  }
  if (process.env.FP162_RUNS) console.log(J(n)); assert(['log', 'more', 'fix', 'remove', 'all', 'undo', 'filed'].every((k) => n[k] > 4), 'every kind of step: ' + J(n));
});
