// The states native Log is held in (build 67): the plan and the logs behind spec 159. As progress-states.js: every day is
// written out and every load is a round one, so that what a page must say can be reckoned by hand. states() gives, by name:
//   now    the minute the phone's clock stands at (local time)
//   seed   localStorage at boot, over tests/seed-dump.json
//   watch  what the wrist has sent by then
//   away   the weeks an absence skipped, still to be answered; health what Apple Health has and the log has not
// Only data: what each state's pages must read is typed out in the spec.
const { lift, run, play, weigh, programme, base, newest, at, NONE } = require('./progress-states');
const J = JSON.stringify;

// Week 9 of 12, from Monday, December 14, 2026. A lift at one load, at a load and reps for each set, for a time, with the
// body alone, to the limit, with no load given; two of them a superset.
const DAYS = ['Push', 'Run', 'Pull', 'Rest', 'Legs', 'Cycling', 'Rest'];
const WEEK = {
  push: [{ name: 'Bench Press', sets: 4, reps: 4, weight: 195, isMain: true }, { name: 'Overhead Press', sets: 3, reps: 6, weight: 115 },
    { name: 'Incline Dumbbell Press', sets: 3, reps: '10', weight: 60 }, { name: 'Cable Fly', sets: 3, reps: 12, weight: 35 }, { name: 'Triceps Pushdown', sets: 3, reps: 12, weight: 55 }],
  pull: [{ name: 'Barbell Row', sets: 4, reps: '8-10', weight: 165, isMain: true }, { name: 'Pull Up', sets: 3, reps: 8, weight: 0, ss: true },
    { name: 'Plank', sets: 2, reps: 45, weight: 0 }, { name: 'Face Pull', sets: 2, reps: 15, weight: 0 }],
  legs: [{ name: 'Back Squat', sets: 3, reps: [8, 6, 4], weight: 265, weights: [225, 245, 265], isMain: true }, { name: 'Romanian Deadlift', sets: 3, reps: 5, weight: 205, weights: [205, 195, 185] },
    { name: 'Calf Raise', sets: 3, reps: 'AMRAP', weight: 135 }],
  runs: { Tue: { km: 5, type: 'easy', hr: 150, note: 'Easy enough to talk.' } }, sports: { Sat: { type: 'Cycling', note: 'Zone 2, flat.' } },
};
function plan(o) {
  o = o || {};
  return { kt_routine: J(programme({ change: (r) => {
    r.weekPlan = o.days || DAYS;
    r.weeks.forEach((w) => { delete w.wkNote; Object.assign(w, JSON.parse(J(WEEK))); });
    if (o.edit) o.edit(r);
  } })), kt_week: String(o.week || 9), kt_week_monday: o.monday || '2026-12-14' };
}
const flat = (w, r, n) => Array.from({ length: n }, () => [w, r]);

// The week before.
const BEFORE = [
  lift('2026-12-07', 'Push', { 'Bench Press': flat(185, 5, 3), 'Overhead Press': flat(115, 5, 3), 'Incline Dumbbell Press': flat(55, 10, 3), 'Cable Fly': flat(35, 12, 3) }),
  lift('2026-12-09', 'Pull', { 'Barbell Row': flat(160, 8, 4), 'Pull Up': flat(0, 7, 3), Plank: flat(0, 40, 2) }),
  lift('2026-12-11', 'Legs', { 'Back Squat': flat(270, 4, 3), 'Romanian Deadlift': flat(205, 5, 3) }),
];
// This week's Monday: forty-eight minutes, an effort for each set of the bench, one set of the last lift.
const MONDAY = lift('2026-12-14', 'Push', [
  { name: 'Bench Press', isMain: true, sets: 4, reps: [4, 4, 4, 4], weight: 195, weightLog: [195, 195, 195, 195], rpe: 8.5, rpeLog: [8, 8, 9, 9] },
  { name: 'Overhead Press', sets: 3, reps: [6, 6, 6], weight: 115, weightLog: [115, 115, 115] }, { name: 'Incline Dumbbell Press', sets: 3, reps: [10, 10, 9], weight: 60, weightLog: [60, 60, 60] },
  { name: 'Cable Fly', sets: 3, reps: [12, 12, 12], weight: 35, weightLog: [35, 35, 35], note: 'Left shoulder clicks.' }, { name: 'Triceps Pushdown', sets: 1, reps: [12], weight: 55, weightLog: [55] }],
{ week: 9, startedAt: at('2026-12-14', 17, 12) });
const TUESDAY = run('2026-12-15', 5, '27:20', { hr: 148, feel: 3 });
const BODY = [weigh('2026-12-13', 180)];
const seed = (o, logs, more) => Object.assign(base(plan(o)), { kt_bw: J(BODY), kt_sessions: J(newest(logs || BEFORE)), kt_run_goal: '5:30' }, more || {});

// Five weeks in which the bench never got past its first Monday, and a last one with a row and a squat done clean and easy.
const main = (name, w, reps, rpe) => ({ name, isMain: true, sets: reps.length, reps, weight: w, weightLog: reps.map(() => w), rpe });
const MONTH = [lift('2026-11-02', 'Push', { 'Bench Press': flat(185, 5, 3) })].concat(['2026-11-09', '2026-11-16', '2026-11-23', '2026-11-30'].map((d) => lift(d, 'Push', { 'Bench Press': flat(180, 5, 3) })),
  ['2026-11-04', '2026-11-11', '2026-11-18'].map((d) => lift(d, 'Pull', { 'Pull Up': flat(0, 7, 3) })),
  [lift('2026-12-02', 'Pull', [main('Barbell Row', 165, [10, 10, 10, 10], 7)]), lift('2026-12-04', 'Legs', [main('Back Squat', 265, [8, 6, 4], 7), { name: 'Romanian Deadlift', sets: 3, reps: [5, 5, 5], weight: 225, weightLog: [225, 225, 225], rpe: 8 }])]);

// A workout the phone holds open: begun eighteen minutes ago, the first two lifts done and one set more.
function draft(now, type, done, o) {
  const t = Date.parse(now), exs = WEEK[type.toLowerCase()].map((e) => Object.assign({ rpe: 7 }, e)), reps = {};
  Object.keys(done).forEach((n) => { reps[n] = Array.from({ length: done[n] }, () => 5); });
  return { kt_runner_draft: J({ date: now.slice(0, 10), savedAt: t - 60000, session: Object.assign({ type, dayName: type, exercises: exs, startedAt: t - 18 * 60000, week: 9 }, o || {}), exIdx: Object.keys(done).length - 1,
    completed: done, weights: {}, reps: {}, repsLog: reps, weightsLog: {}, rpe: {}, rpeLog: {} }) };
}

function states() {
  const MON = '2026-12-14T10:00:00', THU = '2026-12-17T10:00:00', FRI = '2026-12-18T10:00:00';
  return {
    monday: { now: MON, seed: seed() },
    // Monday's and Tuesday's are done and Wednesday's is to come
    streak: { now: '2026-12-16T10:00:00', seed: seed(null, BEFORE.concat([MONDAY]), { kt_runs: J([TUESDAY]) }) },
    // Monday's workout and Tuesday's run are done, Wednesday's is open; Thursday brought an activity nobody planned and
    // Friday its workout, a run beside it
    friday: { now: FRI, seed: seed(null, BEFORE.concat([MONDAY, lift('2026-12-18', 'Legs', { 'Back Squat': [[250, 8], [250, 8], [250, 6]] })]),
      { kt_runs: J([run('2026-12-18', 3, '18:00'), TUESDAY]), kt_sports: J([play('2026-12-17', 'Pickleball', 60, { setsWon: 3, setsLost: 1 })]) }) },
    // a rest day with Wednesday's still open, and a run done on it all the same
    rest: { now: THU, seed: seed(null, BEFORE.concat([MONDAY]), { kt_runs: J([run('2026-12-17', 3, '18:00'), TUESDAY]) }) },
    // the same with Wednesday's left out and nothing more
    'rest-clear': { now: THU, seed: seed(null, BEFORE.concat([MONDAY]), { kt_runs: J([TUESDAY]), kt_skips: J([{ date: '2026-12-16', type: 'Pull' }]) }) },
    'under-way': { now: MON, seed: seed(null, null, draft(MON, 'Push', { 'Bench Press': 4, 'Overhead Press': 2 })) },
    // on a rest day, last week's Pull day begun an hour and five minutes ago
    'under-way-rest': { now: THU, seed: seed(null, null, draft(THU, 'Pull', { 'Barbell Row': 4 }, { startedAt: Date.parse(THU) - 65 * 60000 })) },
    watch: { now: MON, seed: seed(), watch: { slot: 'Push', dayName: 'Push', startedAt: Date.parse(MON) - 600000, reps: { 'Bench Press': [4, 4, 4, 4], 'Overhead Press': [6, 6] }, weights: {} } },
    // every load of today at three fifths of the week before's
    light: { now: MON, seed: seed({ edit: (r) => { const w = r.weeks[8]; w.bName = 'DELOAD'; w.push = w.push.map((e) => Object.assign({}, e, { weight: e.weight * 0.6 })); } }) },
    'light-uneven': { now: MON, seed: seed({ edit: (r) => { const w = r.weeks[8]; w.bName = 'DELOAD'; w.push = w.push.map((e, i) => Object.assign({}, e, { weight: i ? e.weight : 100 })); } }) },
    none: { now: MON, seed: Object.assign(base(NONE), { kt_sessions: J(BEFORE) }) },
    'none-key': { now: MON, seed: Object.assign(base(NONE), { kt_apikey: J('sk-ant-api03-test') }) },
    // saved on the Saturday for the Monday after, and the Sunday between
    before: { now: '2026-12-12T10:00:00', seed: seed({ week: 1 }, []) },
    'before-sunday': { now: '2026-12-13T10:00:00', seed: seed({ week: 1 }, []) },
    // the first workout ever, in kilos and miles; days as the owner named them, one empty, one no page can read, and the
    // same lift twice on one day
    odd: { now: MON, seed: seed({ days: ['Push', 'Run', 'Arms', 'zercher yoga', 'Legs2', 'Day6', 'Run'], edit: (r) => { r.dayNames = { Push: 'Chest + Back', Day6: 'Heavy <Singles>' };
      const w = r.weeks[8]; w.arms = []; w.push = [{ name: 'Bench Press', sets: 1, reps: 1, weight: 220.5 }, { name: 'Bench Press', sets: 2, reps: 5, weight: 187.4 }, { name: 'Pull Up', sets: 3, reps: 'Max', weight: 25 }];
      w.legs2 = [{ name: 'Leg Curl', sets: 3, reps: '12 each', weight: 60 }]; w.day6 = [{ name: 'Farmer Carry', sets: 4, reps: '40 m', weight: 70 }];
      w.runs = { Tue: { km: 0, type: 'tempo' }, Sun: { distance: 8, type: '4 x 800 m', hr: '140 to 150' } }; } }, [], { kt_unit_w: 'kg', kt_unit_d: 'mi', kt_run_goal: '' }) },
    // the last week is over, the next round due this Monday waits for the workout under way: the days are the round's
    'round-held': { now: MON, seed: seed({ week: 12, monday: '2026-12-07', edit: (r) => { r.weeks[0].weekPlan = ['Legs', 'Rest', 'Push', 'Rest', 'Pull', 'Rest', 'Rest']; r.weeks[11].weekPlan = DAYS; } }, null,
      Object.assign({ kt_final_since: '2026-12-07', kt_last_open: String(at('2026-12-13', 9)), kt_routine_next: J({ startsOn: '2026-12-14', at: at('2026-12-10', 9) }) }, draft(MON, 'Push', { 'Bench Press': 1 }))) },
    // Monday morning with everything to say at once: last week in numbers and to look back at, a lift that stands still, a
    // bad night, two lifts earned, one gone over its plan, a month to show. Then the same day once its workout is done.
    notices: { now: '2026-12-07T10:00:00', seed: seed({ week: 9, monday: '2026-12-07' }, MONTH, { kt_runs: J([run('2026-11-21', 8, '44:10'), run('2026-11-14', 8, '45:00')]), kt_readiness: J({ date: '2026-12-07', score: 42, zone: 'run it easy', parts: [] }), kt_apikey: J('sk-ant-api03-test') }) },
    'notices-done': { now: '2026-12-07T19:00:00', seed: seed({ week: 9, monday: '2026-12-07' }, MONTH.concat([lift('2026-12-07', 'Push', { 'Bench Press': flat(180, 5, 3) })]),
      { kt_milestones: J({ 'sess-10': '2026-12-07' }), kt_last_weekwrap: J('2026-11-30'), kt_last_review_week: J(9), kt_last_plateau_week: J(9), kt_last_prog_week: J(9), kt_last_wrap: J('2026-11'), kt_readiness: J({ date: '2026-12-07', score: 82, zone: 'primed', parts: [] }),
        kt_debrief: J({ id: newest(MONTH.concat([lift('2026-12-07', 'Push', { 'Bench Press': flat(180, 5, 3) })]))[0].id, date: '2026-12-07', text: 'Bench held at 180 for three fives.' }) }) },
    // back after three weeks, with a run and nothing else on the watch
    back: { now: MON, seed: seed(null, []), away: { from: 6, to: 9, days: 21 }, health: { uuid: 'h1', type: 'run', startDate: '2026-12-12T09:00:00', distanceKm: 8, durationSec: 2650, avgHr: 151 } },
    // the round: its last week, over, its next one set, that one begun
    'round-last': { now: THU, seed: seed({ week: 12 }, [], { kt_final_since: '2026-12-14' }) },
    'round-over': { now: THU, seed: seed({ week: 12 }, [], { kt_final_since: '2026-12-07' }) },
    'round-set': { now: THU, seed: seed({ week: 12 }, [], { kt_final_since: '2026-12-14', kt_routine_next: J({ startsOn: '2026-12-21', at: at('2026-12-16', 9) }) }) },
    'round-new': { now: MON, seed: seed({ week: 1, edit: (r) => { r.cycle = 2; } }, [], { kt_round_intro: J({ cycle: 2, top: [{ name: 'Bench Press', to: 175 }, { name: 'Back Squat', to: 245 }], until: '2026-12-20' }) }) },
    // the other places. Friday evening: tabs of their own for an activity of the plan, done on another day too, and for one
    // never logged; the runs of the week behind it, one of them left out; parts of the body, each of its own day
    places: { now: '2026-12-18T18:00:00', seed: seed({ edit: (r) => { const w = r.weeks[8]; w.weekPlan = ['Run', 'Cycling', 'Run', 'Run', 'Rest', 'Cycling', 'Rest']; w.runs = { Mon: { km: 5 }, Wed: { km: 6, type: 'tempo' }, Thu: { km: 0, type: 'long' } };
      w.sports = { Tue: { type: 'Cycling', note: 'Hills.' }, Sat: { type: 'Cycling', note: 'Zone 2, flat.' } }; r.weeks[9].weekPlan = ['Rest', 'Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest']; } }, BEFORE, {
      kt_log_tabs: J(['Cycling', 'Boxing', 'body']), kt_hk_last_sync: '2026-12-01T08:00:00Z', kt_skips: J([{ date: '2026-12-17', type: 'Run' }]),
      kt_runs: J([run('2026-12-16', 6.2, '31:00', { type: 'tempo' }), run('2026-12-14', 5, '28:20', { note: 'From Apple Health' })]),
      kt_sports: J([play('2026-12-17', 'Yoga', 30), play('2026-12-15', 'Cycling', 45, { distance: 22 }), play('2026-12-09', 'Yoga', 0, { intensity: 3 }), play('2026-12-02', 'Tennis', 60, { setsWon: 2, setsLost: 1 }), play('2026-11-20', 'Tennis', 60), play('2026-11-01', 'Cycling', 90)]),
      kt_bw: J([weigh('2026-12-18', 180.4), weigh('2026-12-11', 181), weigh('2026-12-04', 182), Object.assign(weigh('2026-12-04', 183), { id: at('2026-12-04', 6) })]), kt_bw_goal: '175',
      kt_measurements: J([{ date: '2026-12-13', waist: 33.5, chest: 41, thighs: 23 }, { date: '2026-11-29', waist: 34, chest: 40.75, thighs: 23 }, { date: '2026-11-03', hips: 40 }]) }) },
    // the runs of the week done and none to come, a tab for Run, a goal weight reached
    'runs-done': { now: '2026-12-18T10:00:00', seed: seed({ edit: (r) => { r.weeks[9].weekPlan = ['Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest', 'Rest']; } }, BEFORE, { kt_runs: J([TUESDAY]), kt_bw_goal: '180', kt_log_tabs: J(['run', 'body']) }) },
    // Friday of a week with a name and a word of the coach's, a workout that no day of it holds, how the night was, and
    // Tuesday's run beside five of about its length and one that is none, the fastest of them the oldest
    pages: { now: FRI, seed: seed({ edit: (r) => { const w = r.weeks[8]; w.bName = 'PEAK'; w.wkNote = 'Take the last set of each main lift close to the limit.'; w.arms = [{ name: 'Barbell Curl', sets: 3, reps: 10, weight: 75, isMain: true }, { name: 'Dips', sets: 3, reps: 'Max', weight: 0 }]; } },
      BEFORE.concat([MONDAY]), { kt_readiness: J({ date: '2026-12-18', score: 82, zone: 'primed', parts: { sleep: 7.34, hrvDelta: 7, rhrDelta: -2 } }),
        kt_runs: J([TUESDAY, run('2026-12-08', 5.2, '28:36', { note: 'From Apple Health' }), run('2026-12-03', 7, '35:00'), run('2026-12-01', 4.5, '24:45'), run('2026-11-24', 5, '28:25'), run('2026-11-10', 5, '25:00', { type: 'race' }), run('2026-11-02', 0, '30:00', { type: 'long' })]) }) },
    // a run planned for the day, its goal pace not set; and the day before it
    'run-day': { now: '2026-12-15T07:00:00', seed: seed(null, BEFORE, { kt_run_goal: '' }) },
    'run-eve': { now: '2026-12-14T10:00:00', seed: seed({ edit: (r) => { r.weeks[8].runs = { Tue: { km: 0, type: '4 x 800 m', hr: 160 } }; } }, BEFORE) },
  };
}
module.exports = { states, plan, MONTH, draft, seed, WEEK, DAYS, BEFORE, MONDAY, TUESDAY };
