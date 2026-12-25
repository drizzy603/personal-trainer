// The states native Progress is held in (build 66): the logs behind spec 142 and tests/golden/dump-progress.js.
// Every day in them is written out and every load is a round one, so that what a screen must say can be reckoned by hand
// (six reps are a fifth on top of the load: 150 lb x 6 is 180 lb once). states() gives, by name:
//   now    the minute the phone's clock stands at (local time)
//   seed   localStorage at boot, over tests/seed-dump.json
// Only data: what each state's screens must read is typed out in the spec.
const fs = require('fs');
const path = require('path');

const SEED = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'seed-dump.json'), 'utf8'));
const J = JSON.stringify;
// A moment of a day, the same in every time zone; ids are such moments.
const at = (iso, h, m) => Date.parse(iso + 'T' + String(h).padStart(2, '0') + ':' + String(m || 0).padStart(2, '0') + ':00Z');
const newest = (a) => a.slice().sort((x, y) => (x.date === y.date ? y.id - x.id : x.date < y.date ? 1 : -1));

// lifts: { name: [[load, reps], …] } or a list of whole exercises
const lift = (date, type, lifts, o) => Object.assign({ id: at(date, 18), date, type, week: 1, note: '', prs: [],
  exercises: Array.isArray(lifts) ? lifts : Object.keys(lifts).map((name) => { const s = lifts[name];
    return { name, sets: s.length, reps: s.map((x) => x[1]), weight: Math.max(...s.map((x) => x[0])), weightLog: s.map((x) => x[0]), rpe: 8 }; }) }, o || {});
const run = (date, km, time, o) => Object.assign({ id: at(date, 7), date, distance: km, time, type: 'easy', note: '' }, o || {});
const play = (date, type, duration, data, o) => Object.assign({ id: at(date, 12), date, type, duration, data: data || {}, notes: '' }, o || {});
const weigh = (date, weight) => ({ id: at(date, 8), date, weight });
const two = (w) => [[w, 6], [w, 6]];

// The demo programme, 12 weeks: Bench Press, Barbell Row and Back Squat lead its Push, Pull and Legs days. Its week 5 is a
// lighter one here, its last a deload as in the demo.
function programme(o) {
  const r = JSON.parse(SEED.kt_routine);
  r.weekPlan = ['Push', 'Run', 'Pull', 'Rest', 'Legs', 'Run', 'Rest'];
  r.weeks.forEach((w) => { delete w.weekPlan; });
  r.weeks[4].bName = 'DELOAD';
  if (o && o.change) o.change(r);
  return r;
}
const base = (o) => Object.assign({ kt_streak_seeded: '1', kt_sessions: '[]', kt_runs: '[]', kt_sports: '[]', kt_bw: '[]', kt_prs: '{}', kt_weights: '{}',
  kt_bench_goal: '0', kt_squat_goal: '0', kt_5k_goal: '0', kt_bw_goal: '0' }, o);
const planned = (week, monday, o) => ({ kt_routine: J(programme(o)), kt_week: String(week), kt_week_monday: monday });
const NONE = { kt_routine: 'null' };

// Eight weeks of a programme that began on October 19, up to the Friday of its week 9.
const SESSIONS = newest([
  lift('2026-10-26', 'Push', { 'Bench Press': two(150) }), lift('2026-11-02', 'Push', { 'Bench Press': two(155) }),
  lift('2026-11-09', 'Push', { 'Bench Press': two(160) }), lift('2026-11-16', 'Push', { 'Bench Press': two(150) }),
  lift('2026-11-23', 'Push', { 'Bench Press': two(160) }), lift('2026-11-30', 'Push', { 'Bench Press': two(165) }),
  lift('2026-12-07', 'Push', { 'Bench Press': two(165) }),
  lift('2026-12-09', 'Pull', { 'Barbell Row': two(150), 'Pull Up': [[0, 5], [0, 5]] }),
  lift('2026-12-11', 'Legs', { 'Back Squat': two(200), Plank: [[0, 60]] }, { note: 'Knees fine.' }),
  // an hour and two minutes, a top set and its back-off, two lifts in a superset, an effort for each set
  lift('2026-12-14', 'Push', [
    { name: 'Bench Press (Top Set)', sets: 1, reps: [6], weight: 170, weightLog: [170], rpe: 9, rpeLog: [9], isMain: true },
    { name: 'Bench Press (Back-off)', sets: 1, reps: [6], weight: 150, weightLog: [150], rpe: 7, rpeLog: [7] },
    { name: 'Overhead Press', sets: 2, reps: [6, 6], weight: 100, weightLog: [100, 100], rpe: 8, note: 'Slow on the way down.' }],
  { id: at('2026-12-14', 18, 2), startedAt: at('2026-12-14', 17), supersets: [1] }),
  lift('2026-12-16', 'Pull', { 'Barbell Row': two(155), 'Pull Up': [[10, 3]] }, { wristStartedAt: '2026-12-16T17:00:00Z', note: 'From Apple Watch' }),
]);
const RUNS = newest([
  run('2026-11-14', 5.2, '28:36'), run('2026-12-01', 8, '44:00', { type: 'tempo' }),
  run('2026-12-12', 10, '55:00', { type: 'long', hr: 148, note: 'From Apple Health' }), run('2026-12-15', 5, '26:00', { note: 'Wind from the sea.' }),
]);
const SPORTS = newest([
  play('2026-07-04', 'Cycling', 120, { distance: 40 }), play('2026-12-02', 'Pickleball', 60, { setsWon: 1, setsLost: 3 }),
  play('2026-12-13', 'Pickleball', 90, { setsWon: 3, setsLost: 1, opponent: 'Sam' }),
]);
const BODY = newest([weigh('2026-11-10', 182), weigh('2026-12-08', 180), weigh('2026-12-17', 179.4)]);
const LOGS = { kt_sessions: J(SESSIONS), kt_runs: J(RUNS), kt_sports: J(SPORTS), kt_bw: J(BODY) };
const EVERYDAY = base(Object.assign(planned(9, '2026-12-14'), LOGS, { kt_bench_goal: '225', kt_5k_goal: '1500', kt_bw_goal: '175',
  kt_milestones: J({ 'sess-10': '2026-12-14', 'km-25': 1 }) }));

function states() {
  const FRI = '2026-12-18T10:00:00', SUN = '2026-12-20T10:00:00';
  return {
    everyday: { now: FRI, seed: EVERYDAY },
    'kg-miles-lime': { now: FRI, seed: Object.assign({}, EVERYDAY, { kt_unit_w: 'kg', kt_unit_d: 'mi', kt_theme: 'dark' }) },
    empty: { now: FRI, seed: base(planned(9, '2026-12-14')) },
    'empty-no-programme': { now: FRI, seed: base(Object.assign({}, NONE, { kt_bw: J([weigh('2026-12-17', 179.4)]), kt_bw_goal: '175' })) },
    // logs of which none can be placed on a day
    unreadable: { now: FRI, seed: base(Object.assign(planned(9, '2026-12-14'), { kt_sessions: J([{ id: 2, date: 'yesterday', type: 'Legs', exercises: [] }]), kt_sports: J([{ id: 21, type: 'Tennis' }]) })) },
    'one-workout': { now: FRI, seed: base(Object.assign({}, NONE, { kt_sessions: J([lift('2026-12-18', 'Push', { 'Bench Press': two(150) })]) })) },
    'only-runs': { now: FRI, seed: base(Object.assign({}, NONE, { kt_runs: J(newest([run('2026-11-03', 5, '30:00'), run('2026-11-05', 3, '')])) })) },
    'only-activities': { now: FRI, seed: base(Object.assign({}, NONE, { kt_sports: J([play('2026-10-02', 'Yoga', 45)]) })) },
    'no-programme': { now: FRI, seed: Object.assign({}, EVERYDAY, NONE) },
    // set for the Monday ahead; what was done this week is there all the same
    'before-start': { now: FRI, seed: Object.assign({}, EVERYDAY, planned(1, '2026-12-21')) },
    'last-week': { now: FRI, seed: Object.assign({}, EVERYDAY, planned(12, '2026-12-14'), { kt_final_since: '2026-12-14' }) },
    over: { now: FRI, seed: Object.assign({}, EVERYDAY, planned(12, '2026-12-14'), { kt_final_since: '2026-12-07' }) },
    // Sunday of week 9: all five days done and one more, the most lifted in any week
    sunday: { now: SUN, seed: Object.assign({}, EVERYDAY, {
      kt_sessions: J(newest(SESSIONS.concat([lift('2026-12-18', 'Legs', { 'Back Squat': two(210) }), lift('2026-12-20', 'Push', { 'Bench Press': two(170) })]))),
      kt_runs: J(newest(RUNS.concat([run('2026-12-19', 6, '33:00')]))), kt_bw: J(newest(BODY.concat([weigh('2026-12-20', 179)]))) }) },
    // logs as old pages kept them: sets in a list of their own, a time with a point, no id, no day, names no list expects
    'old-shapes': { now: FRI, seed: base(Object.assign(planned(9, '2026-12-14'), {
      kt_sessions: J([
        { id: 5, date: '2026-12-15', type: 'Push', exercises: [{ name: 'Bench Press', sets: [{ reps: 6, weight: 150, rpe: 8 }, { reps: '6', weight: '150', rpe: 9 }] }, { name: 'RKC Plank', sets: 1, reps: [45], weight: 0 }] },
        { date: '2026-12-14', type: 'Pull', exercises: [{ name: '__proto__', sets: 1, reps: [6], weight: 100 }, { name: 'constructor', sets: 2, reps: 6, weight: 50 }] },
        { id: 3, type: 'Legs', exercises: [{ name: 'Back Squat', sets: 1, reps: [6], weight: 200 }] },
        { id: 2, date: 'yesterday', type: 'Legs', exercises: [] }]),
      kt_runs: J([{ id: 11, date: '2026-12-13', dist: '5', time: '28.30' }, { id: 12, date: '2026-12-10', distance: 3, time: 'quick' }, { id: 13, distance: 4, time: '20:00' }]),
      kt_sports: J([{ id: 21, date: '2026-12-12', type: 'Boxing', duration: '45' }, { id: 23, date: '2026-12-11', type: 'CrossFit', data: { wodName: 'Fran', score: '4:30' } }, { id: 22, date: '2026-12-11', type: 'CrossFit', data: { wodName: 'Fran', score: '4:50' } }]) })) },
    // a slip of the keys: one log years back, one years ahead
    'far-days': { now: FRI, seed: base(Object.assign({}, NONE, { kt_runs: J([run('2062-12-18', 5, '30:00'), run('2026-12-17', 5, '30:00'), run('1926-12-17', 5, '30:00')]) })) },
  };
}
// Logs that are rare and still somebody's, of the Friday too: spec 142 holds a line or two of each.
function rare() {
  const now = '2026-12-18T10:00:00', none = (o) => ({ now, seed: base(Object.assign({}, NONE, o)) }), up = ['2026-11-13', '2026-11-20', '2026-11-27', '2026-12-04', '2026-12-11', '2026-12-18'];
  return {
    // two workouts eight weeks apart, the last of them four weeks ago, and nothing since
    sparse: none({ kt_sessions: J(newest([lift('2026-09-25', 'Push', { 'Bench Press': two(150) }), lift('2026-11-20', 'Push', { 'Bench Press': two(160) })])) }),
    // a week of nothing but a plank before the first loads, both of them on one day; a hair under 100 km; a draw
    edges: none({
      kt_sessions: J(newest([lift('2026-12-10', 'Legs', { Plank: [[0, 45], [0, 60]] }), lift('2026-12-18', 'Push', { 'Bench Press': [[95, 5]] }), lift('2026-12-18', 'Push', { 'Bench Press': [[100, 5]] }, { id: at('2026-12-18', 19) })])),
      kt_runs: J(newest([run('2026-12-01', 9.96, ''), run('2026-12-09', 10, '', { id: at('2026-12-09', 20) })].concat([2, 3, 4, 5, 6, 7, 8, 9].map((d) => run('2026-12-0' + d, 10, ''))))),
      kt_sports: J(newest([play('2026-12-17', 'Basketball', 45, { result: 'Win' }), play('2026-12-16', 'Basketball', 45, { result: 'Draw' }), play('2026-12-15', 'Pickleball', 60, { setsWon: 3, setsLost: 1 })])), kt_milestones: J({ 'km-25': 1, 'km-50': 1 }) }),
    // the same pull-ups by a body twenty pounds lighter, beside a bench that climbs
    lighter: none({ kt_bw: J([weigh('2026-12-17', 180), weigh('2026-12-01', 200)]),
      kt_sessions: J(newest([lift('2026-12-01', 'Pull', { 'Pull Up': [[0, 8], [0, 8], [0, 8]] }), lift('2026-12-17', 'Pull', { 'Pull Up': [[0, 8], [0, 8], [0, 8]] })].concat(up.map((d, i) => lift(d, 'Push', { 'Bench Press': [[175 + 3 * i, 5]] }))))) }),
  };
}
// Forty weeks of training to the Friday of week 9, for native Progress beside the web's (lib/progress-parity.js): the bench
// stands under its best of November, the last workout has a load that climbs through its sets and a lift with no set done.
function year() {
  const S = [], R = [], P = [], B = [], day = (i) => new Date(at('2026-03-16', 12) + i * 86400000).toISOString().slice(0, 10), climb = (w, a, step, top) => Math.min(top, a + step * Math.floor(w / 3));
  for (let w = 0; w < 40; w++) {
    const d = (i) => day(w * 7 + i);
    S.push(lift(d(0), 'Push', { 'Bench Press': two(w > 34 ? 155 : climb(w, 115, 5, 165)), 'Overhead Press': two(climb(w, 65, 5, 120)) }), lift(d(2), 'Pull', { 'Barbell Row': two(climb(w, 95, 5, 300)), 'Pull Up': [[climb(w, 0, 2.5, 25), 6]] }));
    if (w < 39) S.push(lift(d(4), 'Legs', { 'Back Squat': two(climb(w, 135, 10, 300)) }, { note: w % 5 ? '' : 'Slept badly.' }));
    R.push(run(d(1), 5 + (w % 4), 28 + w % 7 + ':0' + (w % 10), { type: w % 2 ? 'easy' : 'tempo' }));
    if (w % 3 === 0) R.push(run(d(5), 10, '1:0' + (w % 9) + ':30', { type: 'long', hr: 150 }));
    if (w % 2) P.push(play(d(6), w % 4 === 1 ? 'Tennis' : 'Cycling', 60 + w, w % 4 === 1 ? { setsWon: w % 3, setsLost: 1 } : { distance: 20 + w }));
    B.push(weigh(d(3), 190 - w / 4));
  }
  S.push(lift(day(39 * 7 + 4), 'Legs', [{ name: 'Back Squat', sets: 2, reps: [6, 6], weight: 200, weightLog: [200, 270], rpe: 8 }, { name: 'Leg Curl', sets: 2, reps: [0, 0], weight: 60 }], { supersets: [0] }));
  return { now: '2026-12-18T20:00:00', seed: base(Object.assign(planned(9, '2026-12-14'), { kt_sessions: J(newest(S)), kt_runs: J(newest(R)), kt_sports: J(newest(P)), kt_bw: J(newest(B)), kt_bench_goal: '225', kt_5k_goal: '1500' })) };
}
module.exports = { states, rare, year, lift, run, play, weigh, two, programme, base, planned, newest, at, NONE };
