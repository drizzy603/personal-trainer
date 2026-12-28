// The states the native workout is held in (build 68): one Monday's Push day, driven as the glass drives it. Every load is a
// round one, so that what the screen must say can be reckoned by hand. states() gives, by name:
//   now    the minute the phone's clock stands at when the page boots (local time)
//   seed   localStorage at boot, over tests/seed-dump.json
//   do     what is pressed from there, in order (drive below)
// Only data: what each state's model must read is typed out in spec 162.
const { lift, programme, base, newest } = require('./progress-states');
const J = JSON.stringify;

// Week 10 of 12, from Monday, December 21, 2026. The five lifts of the drawing the owner chose from.
const DAYS = ['Push', 'Pull', 'Legs', 'Push', 'Pull', 'Rest', 'Rest'];
const PUSH = [
  { name: 'Bench Press', sets: 4, reps: 4, weight: 195, rpe: 8, rest: 150, isMain: true },
  { name: 'Overhead Press', sets: 3, reps: 6, weight: 115, rpe: 8, rest: 120 },
  { name: 'Incline Dumbbell Press', sets: 3, reps: 10, weight: 60, rpe: 9, rest: 90 },
  { name: 'Cable Fly', sets: 3, reps: 12, weight: 35, rpe: 9, ss: true },
  { name: 'Triceps Pushdown', sets: 3, reps: 12, weight: 55, rpe: 9, rest: 90 },
];
// o.push another list for the day; o.edit(routine) the rest.
function plan(o) {
  o = o || {};
  return { kt_routine: J(programme({ change: (r) => {
    r.weekPlan = DAYS;
    r.weeks.forEach((w) => { delete w.wkNote; w.push = JSON.parse(J(o.push || PUSH)); });
    r.weeks[9].bName = 'BUILD';
    if (o.edit) o.edit(r);
  } })), kt_week: '10', kt_week_monday: '2026-12-21' };
}
// Both ended at six in the evening, on whatever clock the test runs by.
const six = (day) => new Date(day + 'T18:00:00').getTime();
const flat = (w, r, n) => Array.from({ length: n }, () => [w, r]);
// The Monday before, 10,135 lb; the one before that, one heavy single of each: the bests so far.
const BEFORE = [
  lift('2026-12-14', 'Push', { 'Bench Press': flat(185, 5, 4), 'Overhead Press': flat(115, 5, 3), 'Incline Dumbbell Press': flat(55, 10, 3), 'Cable Fly': flat(35, 12, 3), 'Triceps Pushdown': flat(50, 12, 3) }, { week: 9, id: six('2026-12-14') }),
  lift('2026-12-07', 'Push', { 'Bench Press': flat(190, 1, 1), 'Overhead Press': flat(120, 1, 1), 'Incline Dumbbell Press': flat(65, 1, 1), 'Cable Fly': flat(40, 1, 1), 'Triceps Pushdown': flat(60, 1, 1) }, { week: 8, id: six('2026-12-07') }),
];
const seed = (o, logs, more) => Object.assign(base(plan(o)), { kt_sessions: J(newest(logs || BEFORE)) }, more || {});

// n sets logged as they stand, each rest skipped.
const sets = (n) => [].concat(...Array.from({ length: n }, () => [['log'], ['skip']]));
const MON = '2026-12-21T17:42:00';
// Reps as a range and to the limit, loads set by set, a hold, the body alone, a carry, a lift with no load given yet.
const ODD = [
  { name: 'Dumbbell Curl', sets: 2, reps: '8-10', weight: 30 }, { name: 'Calf Raise', sets: 2, reps: 'Max', weight: 135 },
  { name: 'Back Squat', sets: 3, reps: [3, 8, 8], weight: 225, weights: [225, 185, 185] }, { name: 'Plank', sets: 2, reps: 45, weight: 0 },
  { name: 'Pull Up', sets: 3, reps: 8, weight: 0 }, { name: 'Farmer Carry', sets: 2, reps: '40', weight: 70 }, { name: 'Face Pull', sets: 1, reps: 15, weight: 0 }];
const ODD_BEFORE = [lift('2026-12-14', 'Push', { Plank: flat(0, 40, 2), 'Pull Up': flat(0, 10, 3), 'Farmer Carry': flat(70, 40, 2) }, { week: 9 })];
// The whole of it: bench, press and incline one after the other, the pair's three rounds with a rest after each but the last.
const ALL = sets(10).concat([['log'], ['log'], ['skip'], ['log'], ['log'], ['skip'], ['log'], ['log']]);
// The draft the page keeps on the way: four sets of bench, three of the press.
const T0 = new Date('2026-12-21T17:24:00').getTime();
const DRAFT = J({ date: '2026-12-21', savedAt: T0 + 15 * 60000,
  session: { type: 'Push', dayName: 'Push', startedAt: T0, week: 10, exercises: JSON.parse(J(PUSH)) }, exIdx: 1,
  completed: { 'Bench Press': 4, 'Overhead Press': 3 }, weights: { 'Bench Press': 195, 'Overhead Press': 115, 'Incline Dumbbell Press': 60, 'Cable Fly': 35, 'Triceps Pushdown': 55 },
  reps: { 'Bench Press': 4, 'Overhead Press': 6, 'Incline Dumbbell Press': 10, 'Cable Fly': 12, 'Triceps Pushdown': 12 },
  repsLog: { 'Bench Press': [4, 4, 4, 4], 'Overhead Press': [6, 6, 6] }, weightsLog: { 'Bench Press': [195, 195, 195, 195], 'Overhead Press': [115, 115, 115] },
  rpe: { 'Bench Press': 8, 'Overhead Press': 8, 'Incline Dumbbell Press': 9, 'Cable Fly': 9, 'Triceps Pushdown': 9 }, rpeLog: { 'Bench Press': [8, 8, 8, 8], 'Overhead Press': [8, 8, 8] }, sessionDate: null });
// Seven light workouts of the autumn, one a week.
const OLD = [5, 12, 19, 26].map((d) => '2026-10-' + String(d).padStart(2, '0')).concat(['2026-11-02', '2026-11-09', '2026-11-16'])
  .map((d) => lift(d, 'Pull', { 'Barbell Row': flat(100, 10, 1) }, { week: 1, id: six(d) }));
const named = (r) => { r.dayNames = { Push: 'Chest + Shoulders' }; };
function states() {
  const on = (steps, more) => ({ now: MON, seed: seed(null, null, more), do: [['start']].concat(steps) });
  const odd = (steps) => ({ now: MON, seed: seed({ push: ODD }, ODD_BEFORE), do: [['start']].concat(steps) });
  return {
    // ── The way through ──
    first: on([]),
    record: on([['log']]),
    resting: on([['log'], ['skip'], ['log']]),
    answered: on([['log'], ['skip'], ['log'], ['effort', '9']]),
    changed: on([['log'], ['numbers', '200', '4']]),
    'next-lift': on(sets(3).concat([['log']])),
    'pair-a': on(sets(10).concat([['log'], ['log'], ['skip'], ['log']])),   // the pair's first round, and the fly's second set
    'pair-b': on(sets(10).concat([['log'], ['log'], ['skip'], ['log'], ['log']])),
    done: on(sets(10).concat([['log'], ['log'], ['skip'], ['log'], ['log'], ['skip'], ['log'], ['log']])),
    // ── Out of the ordinary ──
    skipped: on(sets(5).concat([['act', 'skip:Incline Dumbbell Press']])),
    taken: on(sets(5).concat([['act', 'skip:Incline Dumbbell Press'], ['act', 'take:Incline Dumbbell Press']])),
    'passed-over': on(sets(7).concat([['act', 'go:Cable Fly'], ['log'], ['log'], ['skip'], ['log'], ['log'], ['skip'], ['log'], ['log'], ['skip']])),
    gone: on([['log'], ['act', 'go:Incline Dumbbell Press']]),   // the rest runs on and leads there
    more: on(sets(4).concat([['act', 'more:Bench Press']])),
    'more-logged': on(sets(4).concat([['act', 'more:Bench Press'], ['log']])),
    fixed: on([['log'], ['skip'], ['log'], ['set', { id: 'fix', lift: 'Bench Press', set: 0, seen: 2, load: '190', count: '5' }]]),
    removed: on([['log'], ['skip'], ['log'], ['set', { id: 'remove', lift: 'Bench Press', set: 0, seen: 2 }]]),
    kg: on([['log']], { kt_unit_w: 'kg' }),
    lime: on([], { kt_theme: 'dark', kt_dyn_type: '0' }),
    renamed: { now: MON, seed: seed({ edit: named }), do: [['start']] },
    'pair-half': on(sets(10).concat([['act', 'skip:Triceps Pushdown'], ['log']])),   // its other half is left out: a rest after each set
    watch: on([['watch', { reps: { 'Bench Press': [4, 4] }, weights: { 'Bench Press': 195 } }]]),
    odd: odd([]),
    'odd-limit': odd([['act', 'go:Calf Raise']]),
    'odd-sets': odd([['act', 'go:Back Squat'], ['log']]),
    'odd-held': odd([['act', 'go:Plank'], ['log']]),
    'odd-body': odd([['act', 'go:Pull Up'], ['log'], ['skip'], ['log', '10', '6']]),
    'odd-carry': odd([['act', 'go:Farmer Carry']]),
    'odd-open': odd([['act', 'go:Face Pull']]),
    // ── The end ── 48 minutes after the start. ['clock', minutes] moves the phone's clock on; ['yes'] answers the question asked.
    'all-done': on(ALL),
    end: on(ALL.concat([['clock', 48], ['act', 'finish']])),
    'end-kg': on(ALL.concat([['clock', 48], ['act', 'finish']]), { kt_unit_w: 'kg' }),
    'end-early': on(sets(7).concat([['act', 'finish'], ['yes']])),
    'end-renamed': { now: MON, seed: seed({ edit: named }, null, { kt_notif_offered: '1' }), do: [['start']].concat(ALL, [['clock', 48], ['act', 'finish']]) },
    // begun at 23:41, done at half past midnight: it is Monday's
    'end-late': { now: '2026-12-21T23:41:00', seed: seed(null, null, { kt_notif_offered: '1' }), do: [['start']].concat(ALL, [['clock', 48], ['act', 'finish']]) },
    // nine workouts on file, this is the tenth
    'end-tenth': on(ALL.concat([['clock', 48], ['act', 'finish']]), { kt_notif_offered: '1', kt_milestones: '{}', kt_sessions: J(newest(BEFORE.concat(OLD))) }),
    'end-first': { now: MON, seed: seed({ push: ODD }, []), do: [['start'], ['log'], ['act', 'finish'], ['yes']] },   // nothing was ever logged
    'end-carry': on([['log', '205', '4'], ['skip']].concat(sets(3), [['act', 'finish'], ['yes']])),
    'end-key': on(ALL.concat([['clock', 48], ['act', 'finish']]), { kt_apikey: 'sk-ant-test-0000000000', kt_notif_offered: '1' }),
    // the app was closed with seven sets done, 18 minutes ago, and is opened again
    waiting: { now: MON, seed: seed(null, null, { kt_runner_draft: DRAFT }), do: [] },
    // last time was easy: a little more is offered
    easy: { now: MON, do: [['start']], seed: seed(null, [lift('2026-12-14', 'Push', [{ name: 'Bench Press', isMain: true, sets: 4, reps: [4, 4, 4, 4], weight: 195, weightLog: [195, 195, 195, 195], rpe: 7, rpeLog: [7, 7, 7, 7] }], { week: 9 })]) },
  };
}

// Presses the steps of a state on a booted page, as the glass sends them; each must be taken. Steps: ['start'];
// ['log', load, count] the set to be done now, with the numbers as they stand or these; ['skip'] the rest, where one runs;
// ['effort', value], the value of an answer the question offers; ['numbers', load, count]; ['act', id, value]; ['set', {…}];
// ['watch', {reps, weights}] what the watch says of the workout under way.
async function drive(page, steps) {
  for (const s of steps) {
    if (s[0] === 'clock') { await page.clock.fastForward(s[1] * 60000); continue; }
    const a = await page.evaluate(async (s) => {
      const m = /^(start|yes|watch)$/.test(s[0]) ? null : _wkModel(0), at = m && m.at, here = at && { lift: at.lift, set: at.set };
      const opt = (o) => { ['load', 'count'].forEach((k) => { if (o[k] === undefined) delete o[k]; }); return o; };
      let r = { ok: true };
      if (s[0] === 'start') startTodaySession();
      else if (s[0] === 'watch') _onWatchLive(Object.assign({ dayName: 'Push', slot: 'Push', startedAt: runnerSession.startedAt }, s[1]));
      else if (s[0] === 'log') r = _wkSet(opt(Object.assign({ id: 'log', nonce: 'n' + Math.random(), load: s[1], count: s[2] === undefined ? at.count.text : s[2] }, here)));
      else if (s[0] === 'skip') r = m.rest ? _wkAct(m.button.tap.act, m.button.tap.value) : r;
      else if (s[0] === 'effort') r = _wkSet({ id: 'effort', lift: m.ask.lift, set: m.ask.set, value: s[1] });
      else if (s[0] === 'numbers') r = _wkSet(Object.assign({ id: 'numbers', load: s[1], count: s[2] }, here));
      else if (s[0] === 'act') r = _wkAct(s[1], s[2]);
      else if (s[0] === 'yes') r = await FPScreens.call('confirm', { id: __fpShell.of('confirm').pop().id, yes: true });
      else r = _wkSet(s[1]);
      await new Promise((ok) => setTimeout(ok, 0));   // its work comes on the next task
      await new Promise((ok) => setTimeout(ok, 0));
      return r;
    }, s);
    if (!a || a.ok !== true) throw new Error('refused: ' + J(s) + ' ' + J(a));
  }
}
module.exports = { states, drive, seed, plan, PUSH, BEFORE, MON, sets, flat };
