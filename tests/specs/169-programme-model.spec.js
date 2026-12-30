// The programme for a native screen (build 69, web 20261229-9): every week of it in words and figures, what one exercise can be
// changed to, what can take its place. The answers are typed by hand, never computed; reading them writes nothing.
const { serial, J, eq, lift, plan, using, session } = require('../lib/workout')('169');
const { assert } = require('../lib/harness');

const light = (w) => w % 4 === 0;   // weeks 4, 8 and 12
const PUSH = (w) => [lift('Bench Press', light(w) ? 2 : 4, w < 9 ? 6 : 4, light(w) ? 130 : 170 + w * 5, { isMain: true }), lift('Overhead Press', 3, 10, light(w) ? 70 : 95), lift('Cable Fly', 3, 10, 30, { ss: true }), lift('Triceps Pushdown', 3, 10, 50)];
const PULL = () => [lift('Barbell Row', 4, 6, 135, { isMain: true }), lift('Barbell Curl', 3, 10, 50), lift('Plank', 3, 45, 0), lift('Pull Up', 3, 8, 0)];
const LOG = { kt_sessions: J([session(-1, { 'Bench Press': [[185, 6], [185, 5]], 'Arnold Press': [[35, 10]], 'Barbell Row': [[135, 6]] })]) };
const seed = (o) => plan(PUSH, Object.assign({ week: 3, seed: LOG, edit: (r) => { r.weekPlan = ['Push', 'Pull', 'Run', 'Push', 'Rest', 'Arms', 'Rest']; r.weeks.forEach((w, i) => { delete w.weekPlan; w.pull = PULL(); w.arms = []; w.legs = []; w.bName = light(i + 1) ? 'Deload' : i < 8 ? 'BASE' : 'Strength block'; w.wkNote = ''; }); } }, o || {}));
// What the owner has done to it from week 3 on: a weight, an order, one off, one more.
const CHANGED = () => { const go = (f) => _commitRoutine(f, { scope: 'test' }); go((cr) => _rtApply(cr, Object.assign(_rtDraft(cr, 'Push', 'Overhead Press', 2), { w: 100, climb: 'hold' }))); go((cr) => _progMove(cr, 'push', 'Overhead Press', 2, 2));
  go((cr) => _progRemove(cr, 'pull', 'Barbell Curl', 2)); go((cr) => _progAdd(cr, 'pull', { name: 'Face Pull', sets: 3, reps: 12, rpe: 8, weight: 40 }, 2, 'Pull Up')); };
const all = (p) => p.evaluate(() => { const was = localStorage.getItem('kt_routine'), t = _pgPlan(); if (localStorage.getItem('kt_routine') !== was) throw new Error('it wrote'); return t; });
const row = (r) => [r.title, r.num ? r.num + ' ' + r.unit : r.word, r.sets, r.sub || '', r.yours || '', (r.tag || '') + (r.joined ? ' joined' : '')].join(' | ');

serial('A: the weeks: which one it is, what each is for, how much it asks', () => using({ seed: seed() }, async (app, p) => {
  const t = await all(p); eq([t.title, t.lead, t.by, t.now, t.unit, t.note], ['Your programme', 'Week 3 of 12', 'Built by your coach', 3, 'lb', undefined], 'its head');
  eq(t.weeks.map((w) => [w.name, w.say, (w.gone ? 'gone' : '') + (w.light ? 'light' : '')].join(', ')), ['Week 1, Base block, gone', 'Week 2, Base block, gone', 'Week 3, Base block, ', 'Week 4, A lighter week, light', 'Week 5, Base block, ', 'Week 6, Base block, ', 'Week 7, Base block, ', 'Week 8, A lighter week, light', 'Week 9, Strength block, ', 'Week 10, Strength block, ', 'Week 11, Strength block, ', 'Week 12, A lighter week, light'], 'the weeks');
  // how heavy each week of a day is beside its first: Bench Press goes from 175 up by 5 lb a week, the three beside it stand still; Arms, with nothing on it, goes by all days
  eq(t.heavy, { Push: [1, 1.007, 1.014, null, 1.028, 1.034, 1.041, null, 1.054, 1.06, 1.066, null], Pull: [1, 1, 1, null, 1, 1, 1, null, 1, 1, 1, null], Arms: [1, 1.005, 1.009, null, 1.019, 1.023, 1.027, null, 1.035, 1.039, 1.043, null] }, 'how heavy each week is');
  eq(await p.evaluate(() => { const was = JSON.stringify(getCustomRoutine()), of = (f) => { const cr = JSON.parse(was); f(cr); return _pgHeavy(cr, ['Pull']).Pull.slice(4, 7); }, J2 = (w, n) => w.pull.find((r) => r.name === n); return [ of((cr) => cr.weeks.forEach((w, i) => { if (i > 3) Object.assign(J2(w, 'Barbell Row'), { name: 'Dumbbell Row', weight: 40 }); })), of((cr) => cr.weeks.forEach((w, i) => { if (i > 3) w.pull.push({ name: 'Leg Press', sets: 3, reps: 10, weight: 400 }); })), of((cr) => cr.weeks.forEach((w, i) => { if (i > 4) J2(w, 'Barbell Row').weight = 270; })), of((cr) => cr.weeks.forEach((w) => w.pull.forEach((r) => { r.weight = 0; })))]; }), [[1, 1, 1], [1, 1, 1], [1, 1.5, 1.5], [1, 1, 1]], 'one in another\u2019s place and one that comes make no jump; one of two that doubles does; and with no weights they are all alike');
  // Arms filled with exercises nobody knows a weight of: it says nothing of the weeks itself, so it stands as it did while it was empty. With a weight from week 3 on it goes by its own from there
  eq(await p.evaluate(() => { const was = JSON.stringify(getCustomRoutine()), of = (w) => { const cr = JSON.parse(was); cr.weeks.forEach((x, i) => { if (i > 1) x.arms = [{ name: 'Skull Crushers', sets: 3, reps: 8, weight: w(i) }]; }); return _pgHeavy(cr, _pgSlots(cr)).Arms; }; return [of(() => 0), of((i) => 100 + 10 * (i - 2))]; }),
    [[1, 1.005, 1.009, null, 1.019, 1.023, 1.027, null, 1.035, 1.039, 1.043, null], [1, 1.005, 1.009, null, 1.211, 1.312, 1.413, null, 1.615, 1.716, 1.817, null]], 'a day filled without weights goes by all days, as an empty one does');
  eq(await p.evaluate(() => { const cr = JSON.parse(JSON.stringify(getCustomRoutine())); cr.weeks[1].wkNote = ' Leave two in the tank. '; cr.weeks[2].bName = ''; cr.weeks[2].wkNote = 'Same as last week.'; setCustomRoutine(cr); return [1, 2, 3].map((i) => [_pgPlan().weeks[i].say, _pgPlan().weeks[i].note]).concat([_lgBlock(cr.weeks[1]), _lgBlock(cr.weeks[2])]); }), [['Base block', 'Leave two in the tank.'], [undefined, 'Same as last week.'], ['A lighter week', undefined], 'Base block. Leave two in the tank.', 'Same as last week.'].map((x) => (Array.isArray(x) ? x.map((y) => (y === undefined ? null : y)) : x)), 'what the block is called, and what the coach says of the week, apart');
  eq(await p.evaluate(() => ['Base Block', 'STRENGTH', 'Strength & Power Block', 'Build', 'VO2 Max', 'Phase II', 'Week A', 'On-Ramp', '5K Prep', 'Deload Week', ' ', undefined, 'PHASE II', 'BLOCK A', 'GVT', 'HYPERTROPHY 2', 'PREP FOR 5K', 'A BLOCK'].map((n) => _lgBlockName({ bName: n }))),
    ['Base block', 'Strength block', 'Strength & power block', 'Build block', 'VO2 max block', 'Phase II block', 'Week A block', 'On-ramp block', '5K prep block', 'A lighter week', '', '', 'Phase II block', 'Block A', 'GVT block', 'Hypertrophy 2 block', 'Prep for 5K block', 'A block'], 'its name as a sentence has it: a capital at the front, and what is written with more of them stays, a number, a letter and an abbreviation in a name all in capitals too');
  eq(await p.evaluate(() => { const was = localStorage.getItem('kt_routine'), cr = JSON.parse(was); cr.weeks[4] = null; lsSet('kt_routine', cr); const o = _pgPlan(); lsSet('kt_routine', JSON.parse(was)); return [o.weeks.length, o.weeks[4].days.map((d) => d.rows.length), o.weeks[5].days.map((d) => d.rows.length), o.heavy.Pull.slice(3, 6)]; }), [12, [], [4, 4, 0], [null, null, 1]], 'a week that is missing from the store has no days, and closes no page');
  eq(t.weeks[2].days.map((d) => [d.name, d.when, d.rows.length].join(', ')), ['Push, Monday and Thursday, 4', 'Pull, Tuesday, 4', 'Arms, Saturday, 0'], 'the days');
  eq(await p.evaluate(() => { getCustomRoutine().weeks[4].weekPlan = ['Rest', 'Pull', 'Run', 'Pull', 'Push', 'Rest', 'Rest']; return _pgPlan().weeks.slice(3, 6).map((w) => w.days.map((d) => d.when)); }),
    [['Monday and Thursday', 'Tuesday', 'Saturday'], ['Friday', 'Tuesday and Thursday', 'Whenever you like'], ['Monday and Thursday', 'Tuesday', 'Saturday']], 'a week with weekdays of its own');
  // the day in front: today's, else the next to come, round the week's end; with no day on the week the first there is
  const FRONT = ['Push', 'Pull', 'Push', 'Push', 'Arms', 'Arms', 'Push'];
  eq([t.day, await p.evaluate(() => [0, 1, 2, 3, 4, 5, 6].map((i) => _pgFront(_pgSlots(getCustomRoutine()), i)))], [FRONT[(new Date().getDay() + 6) % 7], FRONT], 'the day in front');
  const last = await p.evaluate(() => { const s = getSessions()[0]; return [s.type, _prgDate(s.date, true), 'pg:log:' + s.id + ':' + s.date]; }); eq(last[0], 'Push', 'what the log holds');
  eq(t.weeks.map((w) => w.days.map((d) => d.last)), t.weeks.map((w) => [w.n === 3 ? { title: 'Last workout', sub: last[1] + ', 4 sets', tap: { page: last[2] } } : undefined, undefined, undefined]), 'the last workout of each day, in this week alone');
  eq(await p.evaluate(() => { const l = getSessions(), s = l[0]; s.startedAt = s.id - 52 * 6e4; l.unshift(Object.assign({}, s, { id: 5, date: addDays(s.date, -7), startedAt: undefined })); lsSet('kt_sessions', l); return _pgPlan().weeks[2].days[0].last.sub.split(', ').pop(); }), '52 minutes', 'the newest by its day, and how long it took');
  eq(await p.evaluate(() => { const l = getSessions(); l.forEach((s) => { s.exercises = []; }); lsSet('kt_sessions', l); return _pgPlan().weeks[2].days[0].last; }), undefined, 'one with nothing to put right leads nowhere');
  eq(t.today, ['Push', 'Pull', undefined, 'Push', undefined, 'Arms', undefined][(new Date().getDay() + 6) % 7], 'today\u2019s own, where it has one');
  eq(await p.evaluate(() => { getCustomRoutine().weekPlan = ['Run', 'Rest', 'Run', 'Rest', 'Rest', 'Rest', 'Rest']; return [_pgPlan().day, _pgFront([], 2), _pgPlan().today]; }), ['Push', undefined, undefined], 'no day of the week is one');
}));

serial('A: a day: what stands on it, where it is heading, whose it is', () => using({ seed: seed() }, async (app, p) => {
  let t = await all(p);
  eq(t.weeks[2].days[0].rows.map(row), ['Bench Press | 185 lb | 4 sets of 6 | 225 lb by week 11 |  | Main lift', 'Overhead Press | 95 lb | 3 sets of 10 |  |  | ', 'Cable Fly | 30 lb | 3 sets of 10 |  |  | ', 'Triceps Pushdown | 50 lb | 3 sets of 10 |  |  |  joined'], 'Push in week 3');
  eq(t.weeks[2].days[1].rows.map(row), ['Barbell Row | 135 lb | 4 sets of 6 |  |  | Main lift', 'Barbell Curl | 50 lb | 3 sets of 10 |  |  | ', 'Plank | Body weight | 3 sets of 45 s |  |  | ', 'Pull Up | Body weight | 3 sets of 8 |  |  | '], 'Pull');
  eq([row(t.weeks[3].days[0].rows[0]), row(t.weeks[10].days[0].rows[0])], ['Bench Press | 130 lb | 2 sets of 6 | 185 lb now |  | Main lift', 'Bench Press | 225 lb | 4 sets of 4 | 185 lb now |  | Main lift'], 'in a lighter week, and at the top, beside today\u2019s');
  eq([t.weeks[4].days[0].rows.map(row)[1], t.weeks[4].days[1].rows.map(row)[2]], ['Overhead Press | 95 lb | 3 sets of 10 |  |  | ', 'Plank | Body weight | 3 sets of 45 s |  |  | '], 'the same as today, or nothing to load: no word');
  eq(await p.evaluate(() => { const was = currentWeek, o = []; currentWeek = 4; o.push(_pgPlan().weeks[6].days[0].rows[0].sub); currentWeek = 3; const w = getCustomRoutine().weeks, cut = w[2].push.shift(); o.push(_pgPlan().weeks[6].days[0].rows[0].sub); w[2].push.unshift(cut); currentWeek = was; return o; }), ['225 lb by week 11', '225 lb by week 11'], 'beside a lighter week, or one without it: where it goes'); eq([t.weeks[2].days[0].foot, t.weeks[2].days[1].foot], [undefined, undefined], 'nothing of it changed');
  await p.evaluate(CHANGED); t = await all(p);
  eq(t.weeks[2].days[0].rows.map(row).slice(1), ['Cable Fly | 30 lb | 3 sets of 10 |  |  | ', 'Triceps Pushdown | 50 lb | 3 sets of 10 |  |  |  joined', 'Overhead Press | 100 lb | 3 sets of 10 |  | Changed by you | '], 'changed and moved'); eq(row(t.weeks[1].days[0].rows[1]), 'Overhead Press | 95 lb | 3 sets of 10 | 100 lb by week 3 |  | ', 'the week before knows where it goes');
  eq(t.weeks[2].days[0].foot, [{ say: 'You changed the order.', word: 'Put it back', tap: { act: 'order:3/Push' } }, { word: 'Back to the coach\u2019s Push', tap: { act: 'reset:3/Push' } }], 'under Push');
  eq([row(t.weeks[4].days[1].rows[3]), t.weeks[4].days[1].foot], ['Face Pull | 40 lb | 3 sets of 12 |  | Added by you | ', [{ say: 'Barbell Curl was taken off by you.', word: 'Put it back', tap: { act: 'back:5/Pull/Barbell Curl' } }, { word: 'Back to the coach\u2019s Pull', tap: { act: 'reset:5/Pull' } }]], 'Pull in week 5');
  eq([t.weeks[1].days[0].foot, t.weeks[1].days[1].rows.length], [undefined, 4], 'a week gone by can only be read');
}));

serial('A: a day: its order alone, another main lift, a change from weeks ago, a last one tied to nothing', () => using({ seed: seed() }, async (app, p) => {
  const push = async (w) => { const d = (await all(p)).weeks[w - 1].days[0]; return [d.rows.map(row).map((x) => x.replace(/ \| [^|]* \| [^|]* \| /, ' | ')), (d.foot || []).map((f) => (f.say ? f.say + ' ' : '') + f.word)]; };
  const go = (f) => p.evaluate(`_commitRoutine(${f}, { scope: 'test' })`);
  await go("(cr) => _progMove(cr, 'push', 'Triceps Pushdown', 0, 2)"); eq((await push(3))[1], ['You changed the order. Put it back'], 'the order alone'); await go("(cr) => _progOrdBack(cr, 'push', 2)");
  await go("(cr) => _progMakeMain(cr, 'push', 'Overhead Press', 2)"); eq(await push(3), [['Bench Press | 225 lb by week 11 |  | ', 'Overhead Press |  | Changed by you | Main lift', 'Cable Fly |  |  | ', 'Triceps Pushdown |  |  |  joined'], ['Back to the coach\u2019s Push']], 'another main lift');
  const o = await p.evaluate(() => _pgLift('3/Push/Overhead Press').coach); eq([o, await p.evaluate(() => _pgLift('3/Push/Bench Press').coach)], [{ text: 'The coach had Bench Press as the main lift.', button: { title: 'Take the coach\u2019s', tap: { act: 'coach:3/Push/Overhead Press' } } }, undefined], 'and the way back');
  await go("(cr) => _progUseCoach(cr, 'push', 'Overhead Press', 2)"); eq(await push(3), [['Bench Press | 225 lb by week 11 |  | Main lift', 'Overhead Press |  |  | ', 'Cable Fly |  |  | ', 'Triceps Pushdown |  |  |  joined'], []], 'as it was');
  await go("(cr) => _progRemove(cr, 'push', 'Triceps Pushdown', 0)"); eq([(await push(2))[1], (await push(3))[1]], [[], ['Triceps Pushdown was taken off by you. Put it back', 'Back to the coach\u2019s Push']], 'from week 1 on: the way back is offered from now on');
  await p.evaluate(() => { getCustomRoutine().weeks[2].push.slice(-1)[0].ss = true; }); eq((await push(3))[0][2], 'Cable Fly |  |  | ', 'tied to nothing');
}));

serial('A: a day: one the Coach took over with the owner\u2019s own numbers is nobody\u2019s change, and there is no way back to offer', () => using({ seed: seed() }, async (app, p) => {
  const pull = async () => { const d = (await all(p)).weeks[2].days[1]; return [row(d.rows[4]), d.foot]; };
  await p.evaluate(() => _commitRoutine((cr) => _progAdd(cr, 'pull', { name: 'Dips', sets: 3, reps: 12, rpe: 8, weight: 0 }, 2, 'Pull Up'), { scope: 'test' }));
  eq(await pull(), ['Dips | Body weight | 3 sets of 12 |  | Added by you | ', [{ word: 'Back to the coach\u2019s Pull', tap: { act: 'reset:3/Pull' } }]], 'the owner adds one');
  eq(await p.evaluate(() => executeCoachTool('update_routine_weeks', { weeks: [{ wk: 3, bName: 'BASE', bColor: '#fff', pull: [{ name: 'Barbell Row', sets: 4, reps: 6, weight: 135, rpe: 8, isMain: true }, { name: 'Barbell Curl', sets: 3, reps: 10, weight: 50, rpe: 8 }, { name: 'Plank', sets: 3, reps: 45, rpe: 8 }, { name: 'Pull Up', sets: 3, reps: 8, rpe: 8 }, { name: 'Dips', sets: 3, reps: 12, rpe: 8 }] }] }).ok), true, 'he writes the week anew');
  eq(await pull(), ['Dips | Body weight | 3 sets of 12 |  |  | ', undefined], 'and has it too now, as it is (with no weight, where the app keeps a 0)');
}));

const noonOn = (dow) => { const d = new Date(); d.setHours(12, 0, 0, 0); d.setDate(d.getDate() + ((dow - d.getDay() + 7) % 7)); return d; };
serial('A: before it has begun, in it, and once it is over', async () => {
  // the day it is, what the days before a Monday say, whose day it is, the one in front
  for (const [dow, starts, today, front] of [[0, 'Starts tomorrow', undefined, 'Push'], [3, 'Starts Monday', undefined, 'Push'], [6, 'Starts Monday', 'Arms', 'Arms']]) await using({ seed: seed(), clock: { time: noonOn(dow) } }, async (app, p) => {
    const at = (week, monday, last) => p.evaluate(([w, m, l]) => { localStorage.setItem('kt_week_monday', m ? _nextMonday(addDays(todayISO(), 1)) : _mostRecentMonday()); currentWeek = w; if (l) localStorage.setItem('kt_final_since', addDays(_mostRecentMonday(), l === 'over' ? -7 : 0)); else localStorage.removeItem('kt_final_since');
      const t = _pgPlan(); return [t.lead, t.here, t.today, t.day, t.weeks[6].days[0].rows[0].sub]; }, [week, monday, last]);
    // a programme made on a Thursday starts on Monday: until then no day of it is today's, its first one stands in front, and nothing of it is \u201cnow\u201d
    eq(await at(1, true), ['Week 1 of 12', starts, undefined, 'Push', '225 lb by week 11'], 'before its Monday, on day ' + dow);
    eq(await at(1, false), ['Week 1 of 12', undefined, today, front, '175 lb now'], 'in its first week, on day ' + dow); eq((await at(12, false, 'last')).slice(0, 4), ['Week 12 of 12', undefined, today, front], 'in its last'); eq((await at(12, false, 'over')).slice(0, 4), ['Week 12 of 12', 'Finished', today, front], 'once that is over');
  });
});

serial('A: an empty day, a workout under way, a starter plan, a second round, no programme', () => using({ native: true, seed: seed() }, async (app, p) => {
  let t = await all(p); eq([Object.keys(t.empty), t.empty.Arms.say], [['Arms'], 'Nothing on Arms yet.'], 'empty'); assert(t.empty.Arms.rows.length === 5 && t.empty.Arms.rows.every((r) => r.title && r.sets), J(t.empty.Arms.rows)); assert(t.empty.Arms.rows.some((r) => r.title === 'Barbell Curl' && r.num === '50'), 'at the weight it has elsewhere: ' + J(t.empty.Arms.rows.map(row)));
  eq(await p.evaluate(() => { const cr = getCustomRoutine(), o = []; cr.cycle = 2; o.push(_pgPlan().by); cr.cycle = 1; cr.starter = true; o.push(_pgPlan().by); runnerSession = { startedAt: 1, exercises: [], type: 'Push' }; runnerOpen = true; o.push(_pgPlan().note); runnerOpen = false; runnerSession = null; const get = getCustomRoutine; { const w = cr.weeks, wp = cr.weekPlan; cr.weeks = w.map((x) => Object.assign({}, x, { push: [], pull: [], arms: [], recOut: undefined })); cr.weekPlan = ['Run', 'Rest', 'Run', 'Rest', 'Run', 'Rest', 'Rest']; const t = _pgPlan(); o.push([t.none, t.weeks[2].days.length, !!t.round]); cr.weeks = w; cr.weekPlan = wp; o.push(_pgPlan().none); } window.getCustomRoutine = () => null; o.push(_pgPlan()); window.getCustomRoutine = get; return o; }), ['Round 2 of your programme', 'Your starter plan', 'Today\u2019s workout keeps the plan it started with.', ['This programme has no lifting days. Give it one in Settings, under Weekly schedule.', 0, true], null, null], 'whose it is, what waits, and one of runs alone');
  const ROUND = { title: 'Your next 12 weeks', sub: 'The same days and exercises, from where you stand now', tap: { open: 'nextround' } }, on = new Date(Date.now() + 10 * 864e5).toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric' });
  eq(await p.evaluate(() => { localStorage.removeItem('kt_apikey'); const a = _pgPlan(); lsSet('kt_routine_next', { startsOn: addDays(todayISO(), 10), at: Date.now() }); localStorage.setItem('kt_apikey', 'sk-ant-api03-test'); const b = _pgPlan(); return [a.round, a.empty.Arms.coach, b.round, b.empty.Arms.coach]; }),
    [ROUND, undefined, Object.assign({}, ROUND, { sub: 'Round 2 starts ' + on }), { title: 'Ask the Coach to build it', tap: { open: 'coach:Arms' } }], 'the next round, and the Coach only with a key');
}));

// What no case said until every rule of these readers was broken in turn (30 Dec 2026).
const fresh = (p) => p.evaluate(() => { window.__was = window.__was || localStorage.getItem('kt_routine'); lsSet('kt_routine', JSON.parse(window.__was)); _lsCache = {}; });
serial('A: two empty days, a week that does not name its own, an emptied day on no weekday, the next one to come', () => using({ seed: seed() }, async (app, p) => {
  await fresh(p); const front = (week) => p.evaluate((w) => { getCustomRoutine().weekPlan = w; return [0, 1, 2, 3, 4, 5, 6].map((i) => _pgFront(_pgSlots(getCustomRoutine()), i)); }, week);
  eq(await p.evaluate(() => { getCustomRoutine().weekPlan = ['Push', 'Pull', 'Run', 'Push', 'Rest', 'Arms', 'Legs']; const e = _pgPlan().empty; return Object.keys(e).map((k) => e[k].say + ' ' + e[k].rows.length); }), ['Nothing on Arms yet. 5', 'Nothing on Legs yet. 5'], 'each has what it could start with'); await fresh(p);
  eq(await p.evaluate(() => { getCustomRoutine().weeks.forEach((w) => ['legs', 'legs2', 'arms'].forEach((k) => delete w[k])); return _pgPlan().weeks[2].days.map((d) => d.name + ' ' + d.rows.length); }), ['Push 4', 'Pull 4', 'Arms 0'], 'a week without the keys of its empty days'); await fresh(p);
  eq(await p.evaluate(() => _pgPlan({ Arms: '  Wrist Curl \n \n' + 'x'.repeat(90) }).empty.Arms.rows.slice(5).map((r) => r.title)), ['Wrist Curl', 'x'.repeat(80)], 'a name found for it, as a row holds it');
  eq(await p.evaluate(() => { const cr = getCustomRoutine(); cr.weeks.forEach((w) => { w.legs = [{ name: 'Squat', sets: 3, reps: 5, weight: 200, rpe: 8 }]; }); setCustomRoutine(cr); _commitRoutine((c) => _progRemove(c, 'legs', 'Squat', 0), { scope: 'test' }); const d = _pgPlan().weeks[2].days[3]; return d && [d.name, d.when, d.rows.length, d.foot[0].say]; }), ['Legs', 'Whenever you like', 0, 'Squat was taken off by you.'], 'there is something to put back, so the day stays'); await fresh(p);
  eq([await front(['Push', 'Rest', 'Rest', 'Rest', 'Rest', 'Pull', 'Rest']), await front(['Push', 'Rest', 'Rest', 'Rest', 'Rest', 'Rest', 'Pull'])], [['Push', 'Pull', 'Pull', 'Pull', 'Pull', 'Pull', 'Push'], ['Push', 'Pull', 'Pull', 'Pull', 'Pull', 'Pull', 'Pull']], 'however many days off it is');
}));
serial('A: a row\u2019s weight as a number, one with none yet, the coach\u2019s day with nothing of the coach\u2019s on it, no programme at all', () => using({ seed: seed() }, async (app, p) => {
  await fresh(p); eq((await all(p)).weeks[2].days.map((d) => d.rows.map((r) => r.n)), [[185, 95, 30, 50], [135, 50, undefined, undefined], []], 'the numbers');
  eq(await p.evaluate(() => { getCustomRoutine().weeks.forEach((w, i) => { if (i > 7) w.pull[3].weight = 10; }); const t = _pgPlan(); return [t.weeks[2].days[1].rows[3], t.weeks[8].days[1].rows[3]].map((r) => [r.num || r.word, r.sub]); }), [['Body weight', undefined], ['+10', undefined]], 'the body alone now and 10 lb more from week 9 on: it is not said to be on its way there'); await fresh(p);
  eq(await p.evaluate(() => { getCustomRoutine().weeks[5].pull[0].weight = 0; return _pgPlan().heavy.Pull; }), [1, 1, 1, null, 1, 1, 1, null, 1, 1, 1, null], 'one week without a weight on one of them makes no jump'); await fresh(p);
  eq(await p.evaluate(() => { const go = (f) => _commitRoutine(f, { scope: 'test' }); ['Barbell Row', 'Barbell Curl', 'Plank', 'Pull Up'].forEach((n) => go((cr) => _progRemove(cr, 'pull', n, 2))); go((cr) => _progAdd(cr, 'pull', { name: 'Face Pull', sets: 3, reps: 12, rpe: 8, weight: 40 }, 2)); const d = _pgPlan().weeks[2].days[1]; return [d.rows.map((r) => r.title), d.foot.map((f) => f.word)]; }), [['Face Pull'], ['Put it back', 'Put it back', 'Put it back', 'Put it back', 'Back to the coach\u2019s Pull']], 'all of the coach\u2019s off, one of one\u2019s own on it: there is a coach\u2019s day to go back to');
  eq(await p.evaluate(() => { localStorage.removeItem('kt_routine'); _lsCache = {}; return [_pgPlan(), _pgLift('3/Push/Bench Press'), _pgChoose('add:3/Push')]; }), [null, null, null], 'no programme');
}));

const read = (p, key, f) => p.evaluate(([k, f]) => _pgLift(k, f), [key, f || null]);
serial('B: one exercise: what can be typed, and what is asked only when it matters', () => using({ seed: seed() }, async (app, p) => {
  let o = await read(p, '3/Push/Bench Press');
  eq([o.title, o.sub, o.load.text + ' ' + o.load.unit, o.load.step, o.many.text, o.count.text, o.count.word, o.effort.value, o.can, o.say], ['Bench Press', 'Push, week 3', '185 lb', 5, '4', '6', 'reps', '8', undefined, undefined], 'as it stands');
  eq(o.asks, [{ id: 'for', text: 'For how long', value: 'on', options: [{ value: 'on', title: 'From week 3 on' }, { value: 'only', title: 'Only week 3' }] }], 'one question'); eq(o.was, [175, 180, 185, 130, 195, 200, 205, 130, 215, 220, 225, 130], 'its weeks');
  eq(o.menu.map((m) => m.title + ' ' + J(m.tap)), ['Swap for another exercise {"page":"swap:3/Push/Bench Press"}', 'Move down {"act":"place:3/Push/Bench Press","value":"1"}', 'Take it off Push {"act":"off:3/Push/Bench Press"}'], 'the main lift, first of the day');
  o = await read(p, '3/Push/Bench Press', { load: '195', sets: '5', count: '5' });
  eq([o.say, o.can, o.next, o.asks.map((a) => a.id + '=' + a.value + ': ' + a.options.map((x) => x.title).join(' / '))], ['5 sets of 5 at 195 lb from week 3 on, up to 230 lb by week 11. Weeks 9 to 11 have 5 sets of 4. Lighter weeks keep their own sets and reps.', true, [175, 180, 195, 132.5, 205, 210, 215, 132.5, 220, 225, 230, 132.5], ['for=on: From week 3 on / Only week 3', 'same=same: Those with 4 sets of 6 / All but lighter weeks']], 'three numbers changed');
  eq([o.asks[1].text, (await read(p, '3/Push/Bench Press', { count: '5' })).asks[1].text], ['Which weeks get 5 sets of 5', 'Which weeks get 4 sets of 5'], 'the question says what they would get');
  eq((await read(p, '3/Push/Bench Press', { sets: '5' })).asks.length, 1, 'every week to come has 4 sets: nothing to ask'); eq((await read(p, '3/Push/Bench Press', { count: '5' })).asks[1].options[0].title, 'Those with 6 reps', 'weeks 9 to 11 have 4');
  o = await read(p, '3/Push/Overhead Press', { load: '100' }); eq([o.asks[1], o.menu.map((m) => m.title)], [{ id: 'climb', text: 'The coach kept it at one weight', value: 'climb', options: [{ value: 'climb', title: 'Let it climb like the others', short: 'Let it climb' }, { value: 'hold', title: 'Keep it there' }] }, ['Swap for another exercise', 'Make it the main lift', 'Move up', 'Move down', 'Take it off Push']], 'one kept flat');
  eq([(await read(p, '3/Push/Overhead Press', { load: '100', climb: 'hold' })).say, (await read(p, '3/Push/Overhead Press', { load: '100', 'for': 'only' })).say], ['100 lb from week 3 on.', '100 lb in week 3 alone.'], 'the answers count');
  eq((await read(p, '3/Push/Triceps Pushdown')).menu.map((m) => m.title), ['Swap for another exercise', 'Make it the main lift', 'Move up', 'Take it off Push'], 'the last of the day');
  eq([(await read(p, '12/Push/Bench Press', { load: '140' })).asks, await read(p, '2/Push/Bench Press', { load: '190' })], [undefined, { key: '2/Push/Bench Press', title: 'Bench Press', sub: 'Push, week 2', was: [175, 180, 185, 130, 195, 200, 205, 130, 215, 220, 225, 130], sets: '4 sets of 6', reads: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12].map((w) => 'Week ' + w + ', ' + (light(w) ? '130 lb, 2 sets of ' : 170 + w * 5 + ' lb, 4 sets of ') + (w < 9 ? 6 : 4)), ends: ['180 lb in week 2', '225 lb by week 11'], foot: 'Weeks 4, 8 and 12 are lighter.', over: { text: 'Week 2 is over. A change starts in week 3.', button: { title: 'Change it from week 3 on', tap: { page: 'lift:3/Push/Bench Press' } } } }], 'the last week, and one gone by');
  const bad = []; for (const f of [{ load: 'x' }, { load: '6000' }, { sets: '0' }, { sets: '2.5' }, { count: '' }, { count: '400' }, { count: '5.5' }, { load: '195', sets: '0' }]) { const r = await read(p, '3/Push/Bench Press', f); bad.push([r.bad && r.bad.field, r.bad && r.bad.text, r.can, r.say]); }
  eq(bad, [['load', 'Type the weight, or 0 for none.'], ['load', 'Up to 5,000 lb.'], ['sets', 'From 1 to 20 sets.'], ['sets', 'From 1 to 20 sets.'], ['count', 'Say how many reps, 200 at most.'], ['count', 'Say how many reps, 200 at most.'], ['count', 'Say how many reps, 200 at most.'], ['sets', 'From 1 to 20 sets.']].map((x) => x.concat([null, null])).map((x) => x.map((y) => (y === null ? undefined : y))), 'what cannot be');
  eq([await read(p, '3/Push/Nothing'), await read(p, '13/Push/Bench Press'), await read(p, '3/Nothing/Bench Press'), await read(p, '')], [null, null, null, null], 'what is not there');
}));

const asked = (o) => (o.asks || []).map((a) => a.id + ': ' + a.text + ' (' + a.options.map((x) => x.title).join(', ') + ')');
serial('B: a lighter week is asked nothing its answer cannot change; an effort is asked about like the sets', () => using({ seed: seed() }, async (app, p) => {
  let o = await read(p, '4/Push/Bench Press', { load: '140' }); eq([asked(o), o.say, o.can], [[], '140 lb in week 4 alone.', true], 'its weight is its own');
  o = await read(p, '4/Push/Bench Press', { sets: '3', effort: '7' }); eq([asked(o), o.say], [[], '3 sets of 6 and 3 more possible in each set in week 4 alone.'], 'and so are its sets and its effort');
  o = await read(p, '4/Push/Overhead Press', { swap: 'Arnold Press' }); eq([asked(o), /^Arnold Press instead of Overhead Press from week 4 on/.test(o.say)], [['for: For how long (From week 4 on, Only week 4)'], true], 'another exercise can stay');
  eq(asked(await read(p, '3/Push/Bench Press', { effort: '9' })), ['for: For how long (From week 3 on, Only week 3)'], 'all of them have this effort now: nothing to ask');
  await p.evaluate(() => getCustomRoutine().weeks.forEach((w, i) => { w.push[0].rpe = i < 5 ? 7 : 8; }));
  o = await read(p, '3/Push/Bench Press', { effort: '9' }); eq([asked(o)[1], o.say], ['same: Which weeks get this effort (Those with 3 more possible, All but lighter weeks)', '1 more possible in each set from week 3 on. Weeks 6, 7 and 9 to 11 keep 2 more possible. Lighter weeks keep their own effort.'], 'some have another'); eq(o.asks[1].options.map((x) => x.short), ['Those like this one', 'All but lighter'], 'and in fewer words, for a narrow place');
  o = await read(p, '3/Push/Bench Press', { effort: '9', same: 'every' }); eq(o.say, '1 more possible in each set from week 3 on. Lighter weeks keep their own effort.', 'for all of them');
  eq(asked(await read(p, '3/Push/Bench Press', { effort: '9', sets: '5' }))[1], 'same: Which weeks get this (Those like this one, All but lighter weeks)', 'two things at once'); eq((await read(p, '3/Push/Bench Press', { effort: '9', sets: '5' })).asks[1].options.map((x) => x.short), [undefined, 'All but lighter'], 'none where it is as short as that');
  await p.evaluate(() => getCustomRoutine().weeks.forEach((w) => { w.bName = 'BASE'; })); eq(asked(await read(p, '3/Push/Bench Press', { effort: '9' }))[1], 'same: Which weeks get this effort (Those with 3 more possible, Every week)', 'a programme with no lighter week');
}));

serial('B: a figure the plates make another, a weight taken away, reps nobody can type', () => using({ seed: seed() }, async (app, p) => {
  let o = await read(p, '3/Push/Bench Press', { load: '186' }); eq([o.say, o.can, o.next, o.load.text], ['186 lb rounds to 185 lb, as it is now.', undefined, undefined, '186'], 'the weight it has: nothing to save, and why');
  o = await read(p, '3/Push/Overhead Press', { load: '96' }); eq([o.say, o.can, asked(o)], ['96 lb rounds to 95 lb, as it is now.', undefined, ['for: For how long (From week 3 on, Only week 3)']], 'nor is it asked whether it climbs'); o = await read(p, '3/Push/Bench Press', { load: '187' }); eq([o.say, o.can], ['187.5 lb (rounded) from week 3 on, up to 227.5 lb by week 11.', true], 'another weight than the one typed');
  o = await read(p, '3/Push/Overhead Press', { load: '0' }); eq([o.ends, o.none, o.foot, o.say], [undefined, 'You choose the weight as you train.', undefined, 'No weight from week 3 on: you choose it as you train.'], 'none from here on: the picture\u2019s words say no other');
  o = await read(p, '3/Push/Overhead Press', { load: '0', 'for': 'only' }); eq([o.ends, o.none], [['The highest is 95 lb in week 5'], undefined], 'none in one week: what comes after it');
  await p.evaluate(() => { localStorage.setItem('kt_apikey', 'sk-ant-api03-test'); const W = getCustomRoutine().weeks[2]; W.push[2].reps = '12-15'; W.pull[2].reps = '30-45'; }); const HINT = 'Your coach set these reps. Ask the Coach to change them.';
  eq([(await read(p, '3/Push/Cable Fly')).hint, (await read(p, '3/Push/Cable Fly', { load: '35' })).hint, (await read(p, '3/Push/Bench Press')).hint, (await read(p, '3/Pull/Plank')).hint], [HINT, undefined, undefined, 'Your coach set this time. Ask the Coach to change it.'], 'why they have no \u2212 and +');
  await p.evaluate(() => { localStorage.removeItem('kt_apikey'); }); eq((await read(p, '3/Push/Cable Fly')).hint, 'Your coach set these reps.', 'with no Coach to ask'); await p.evaluate(() => { getCustomRoutine().starter = true; }); eq((await read(p, '3/Push/Cable Fly')).hint, 'Your plan set these reps.', 'a starter plan\u2019s');
}));

// The Coach can write a heavy set and its lighter ones as two rows of one name. The open workout has one card for them, and so does this.
const TWO = () => { getCustomRoutine().weeks.forEach((w) => { w.pull = [{ name: 'Barbell Row', sets: 1, reps: 5, weight: 200, rpe: 8, isMain: true }, { name: 'Barbell Row', sets: 3, reps: 8, weight: 160, rpe: 8 }, { name: 'Barbell Curl', sets: 3, reps: 10, weight: 50, rpe: 8 }]; }); };
serial('B: an exercise that stands twice on a day is one, as in the open workout', () => using({ seed: seed() }, async (app, p) => {
  await p.evaluate(TWO); const was = await p.evaluate(() => JSON.stringify(getCustomRoutine())), d = (await all(p)).weeks[2].days[1];
  eq(d.rows.map((r) => r.id + ': ' + row(r)), ['Pull/Barbell Row: Barbell Row | 200 lb | 4 sets: 5, 8, 8, 8 at 200 to 160 lb |  |  | Main lift', 'Pull/Barbell Curl: Barbell Curl | 50 lb | 3 sets of 10 |  |  | '], 'one row, with all of its sets');
  const o = await read(p, '3/Pull/Barbell Row'); eq([o.many.text, o.load.text, o.sets, o.menu.map((m) => m.title)], ['4', '200', '4 sets: 5, 8, 8, 8 at 200 to 160 lb', ['Swap for another exercise', 'Move down', 'Take it off Pull']], 'and one sheet'); eq(o.hint, 'Your coach set these reps.', 'its reps are the coach\u2019s');
  eq((await read(p, '3/Pull/Barbell Row', { load: '205', climb: 'hold' })).say, '4 sets: 5, 8, 8, 8 at 205 to 165 lb from week 3 on.', 'what a change does to it'); eq(await p.evaluate(() => JSON.stringify(getCustomRoutine())), was, 'and reading it wrote nothing');
  // one that is loaded and one that is not cannot be one row in the store: it is still one line, and says so
  await p.evaluate(() => { getCustomRoutine().weeks.forEach((w) => { w.pull[1].weight = 0; }); }); eq((await all(p)).weeks[2].days[1].rows.map((r) => r.id), ['Pull/Barbell Row', 'Pull/Barbell Curl'], 'one line');
}));

serial('A: three marked as tied in a row are two places here and in the engine', () => using({ seed: seed() }, async (app, p) => {
  const r = await p.evaluate(() => { const w = getCustomRoutine().weeks[2]; w.push[1].ss = true; w.push[2].ss = true; return [_pgPlan().weeks[2].days[0].rows.map((x) => x.title + (x.joined ? ' joined' : '')), _progPlaces(w.push).map((l) => l.map((x) => x.name).join(' + '))]; });
  eq(r, [['Bench Press', 'Overhead Press', 'Cable Fly joined', 'Triceps Pushdown'], ['Bench Press', 'Overhead Press + Cable Fly', 'Triceps Pushdown']], 'the same places');
}));

serial('A: an empty day keeps what was found for it, and one the coach left empty is said so', () => using({ seed: seed() }, async (app, p) => {
  const names = await p.evaluate(() => _pgPlan().empty.Arms.rows.map((r) => r.title)); eq(names.length, 5, 'what it could start with');
  const more = await p.evaluate((n) => _pgPlan({ Arms: 'Preacher Curl\n' + n + '\nWrist Curl', Push: 'Dips' }).empty, names[0]); eq([Object.keys(more), more.Arms.rows.map((r) => r.title)], [['Arms'], names.concat('Preacher Curl', 'Wrist Curl')], 'behind them, each once');
  eq(more.Arms.rows.slice(5).map((r) => [r.word || r.num, r.sets]), [['Your load', '3 sets of 10'], ['Your load', '3 sets of 10']], 'with the sets of that week');
  await p.evaluate(() => { _pgDo('build:3/Arms', JSON.stringify(['Barbell Curl'])); }); eq((await all(p)).weeks[2].days[2].foot, [{ word: 'Take everything off Arms', tap: { act: 'reset:3/Arms' } }], 'nothing of the coach\u2019s to go back to');
}));

serial('B: how hard it is to be, in words; and one of a week gone by that is not there any more', () => using({ seed: seed() }, async (app, p) => {
  const o = await read(p, '3/Push/Bench Press'), said = []; for (const v of ['10', '9', '8', '7', '6', '5']) said.push((await read(p, '3/Push/Bench Press', { effort: v })).effort.line);
  eq([o.effort.text, o.effort.options.map((x) => x.title), said], ['How many more reps should you have left?', ['0', '1', '2', '3', '4+'], ['Go to the limit', 'Stop with 1 more possible', 'Stop with 2 more possible', 'Stop with 3 more possible', 'Stop with 4 or more possible', 'Stop with 4 or more possible']], 'the question and its answer in a line');
  await p.evaluate(CHANGED); eq([(await read(p, '2/Pull/Barbell Curl')).over, (await read(p, '3/Push/Bench Press')).over], [{ text: 'Week 2 is over. Barbell Curl is not on Pull this week.' }, undefined], 'taken off since');
}));

serial('B: a held lift, one with the body alone, a swap, and what the coach had', () => using({ seed: seed() }, async (app, p) => {
  let o = await read(p, '3/Pull/Plank', { count: '60' }); eq([o.count.word, o.count.step, o.effort, o.say], ['seconds', 5, undefined, '3 sets of 60 s from week 3 on. Lighter weeks keep their own time.'], 'held'); eq((await read(p, '3/Pull/Pull Up')).load.word, 'Body weight', 'the body alone');
  o = await read(p, '3/Push/Overhead Press', { swap: 'Arnold Press' }); eq([o.title, o.load.text, o.say, o.menu, o.can], ['Arnold Press', '35', 'Arnold Press instead of Overhead Press from week 3 on, with 3 sets of 10 at 35 lb.', undefined, true], 'at the weight it was done with');
  o = await read(p, '3/Push/Overhead Press', { swap: 'Arnold Press', load: '95' }); eq([o.load.text, /at 95 lb/.test(o.say)], ['95', true], 'a weight typed counts, the old lift\u2019s own too'); o = await read(p, '3/Push/Overhead Press', { swap: 'Arnold Press', load: '0' }); eq([o.load.text, o.say], ['0', 'Arnold Press instead of Overhead Press from week 3 on, with 3 sets of 10 at a weight you choose as you train.'], 'and a 0 typed is none, though it was done with 35');
  o = await read(p, '3/Push/Overhead Press', { swap: 'Plank' }); eq([o.count.text, o.count.word], ['30', 'seconds'], 'seconds are no reps'); o = await read(p, '3/Push/Overhead Press', { swap: 'Bench Press' }); eq([o.bad, o.can], [{ field: 'swap', text: 'Bench Press is on Push already.' }, undefined], 'one that is there');
  await p.evaluate(CHANGED); eq([(await read(p, '3/Push/Overhead Press')).coach, (await read(p, '3/Pull/Face Pull')).coach], [{ text: 'The coach had 3 sets of 10, 95 lb.', button: { title: 'Take the coach\u2019s', tap: { act: 'coach:3/Push/Overhead Press' } } }, undefined], 'the coach\u2019s');
}));

serial('B: the picture of its weeks: under a finger, over it, below it', () => using({ seed: seed() }, async (app, p) => {
  const c = (o) => [o.ends, o.foot, o.none], SOME = [1, 3, 4, 9, 11], at = (o, w) => (w || SOME).map((n) => o.reads[n - 1]), LIGHT = 'Weeks 4, 8 and 12 are lighter.';
  let o = await read(p, '3/Push/Bench Press'); eq([at(o), o.reads.length, c(o)], [['Week 1, 175 lb, 4 sets of 6', 'Week 3, 185 lb, 4 sets of 6', 'Week 4, 130 lb, 2 sets of 6', 'Week 9, 215 lb, 4 sets of 4', 'Week 11, 225 lb, 4 sets of 4'], 12, [['185 lb in week 3', '225 lb by week 11'], LIGHT, undefined]], 'as it stands');
  o = await read(p, '3/Push/Bench Press', { load: '195', sets: '5', count: '5' }); eq([at(o), c(o)], [['Week 1, 175 lb, 4 sets of 6', 'Week 3, 195 lb, 5 sets of 5', 'Week 4, 132.5 lb, 2 sets of 6', 'Week 9, 220 lb, 5 sets of 4', 'Week 11, 230 lb, 5 sets of 4'], [['195 lb in week 3', '230 lb by week 11'], LIGHT, undefined]], 'with what is typed');
  eq([(await read(p, '4/Push/Bench Press')).ends, (await read(p, '11/Push/Bench Press')).ends, (await read(p, '12/Push/Bench Press')).ends, (await read(p, '2/Push/Bench Press')).ends, (await read(p, '3/Push/Overhead Press')).ends],
    [['130 lb in week 4', '225 lb by week 11'], ['The highest is 225 lb in week 11'], ['The highest is 225 lb in week 11'], ['180 lb in week 2', '225 lb by week 11'], ['It stays at 95 lb']], 'from a lighter week, at the top, after it, from one gone by, and one that is kept');
  o = await read(p, '3/Pull/Pull Up'); eq([at(o, [3]), c(o)], [['Week 3, 3 sets of 8'], [undefined, undefined, undefined]], 'the body alone climbs nowhere');
  o = await read(p, '3/Push/Bench Press', { load: '195', sets: '0' }); eq([at(o, [3]), o.next, o.ends], [['Week 3, 185 lb, 4 sets of 6'], undefined, ['185 lb in week 3', '225 lb by week 11']], 'what cannot be is not drawn');
  o = await read(p, '3/Push/Overhead Press', { swap: 'Arnold Press' }); eq([at(o, [1, 3]), o.ends], [['Week 1, not on Push', 'Week 3, 35 lb, 3 sets of 10'], ['It stays at 35 lb']], 'one that takes its place');
  await p.evaluate(CHANGED); o = await read(p, '3/Pull/Face Pull'); eq([at(o, [2, 3]), o.ends], [['Week 2, not on Pull', 'Week 3, 40 lb, 3 sets of 12'], ['It stays at 40 lb']], 'added from week 3 on');
  await p.evaluate(() => getCustomRoutine().weeks.forEach((w) => w.push.forEach((r) => { r.weight = 0; }))); o = await read(p, '3/Push/Bench Press'); eq([at(o, [3]), c(o)], [['Week 3, 4 sets of 6'], [undefined, undefined, 'You choose the weight as you train.']], 'with no weight in any week');
}));

serial('B: the picture of its weeks in a plan of another shape', () => using({ seed: seed() }, async (app, p) => {
  const c = async (key) => { const o = await read(p, key); return [o.ends, o.foot]; };
  await p.evaluate(() => getCustomRoutine().weeks.forEach((w, i) => { const r = (n) => w.push.find((x) => x.name === n); r('Triceps Pushdown').weight = i ? 45 : 50; if (i === 7) w.push = w.push.filter((x) => x.name !== 'Cable Fly'); }));
  eq(await c('3/Push/Triceps Pushdown'), [['The highest is 50 lb in week 1'], 'Weeks 4, 8 and 12 are lighter.'], 'the first week alone was heavier: it does not stay there');
  eq(await c('3/Push/Cable Fly'), [['It stays at 30 lb'], 'Weeks 4 and 12 are lighter.'], 'not on the day in one of the lighter weeks');
  await p.evaluate(() => getCustomRoutine().weeks.forEach((w, i) => { if (i !== 3) w.bName = 'BASE'; })); eq((await c('3/Push/Overhead Press'))[1], 'Week 4 is lighter.', 'one lighter week');
  await p.evaluate(() => getCustomRoutine().weeks.forEach((w) => { w.bName = 'BASE'; })); eq((await c('3/Push/Cable Fly'))[1], undefined, 'and none');
}));

serial('B: nothing is asked that has one answer: a last week that is no lighter one, reps all weeks share, sets that differ in a week gone by', () => using({ seed: seed() }, async (app, p) => {
  await fresh(p); await p.evaluate(() => { getCustomRoutine().weeks[11].bName = 'Strength block'; });
  eq([await read(p, '12/Push/Bench Press', { load: '140' }), await read(p, '12/Push/Bench Press', { swap: 'Arnold Press' })].map((o) => [o.asks, o.say]), [[undefined, '140 lb in week 12, the last one.'], [undefined, 'Arnold Press instead of Bench Press in week 12, the last one, with 2 sets of 4 at 35 lb.']], 'no week comes after it'); await fresh(p);
  const LONG = 'for: For how long (From week 3 on, Only week 3)'; eq(asked(await read(p, '3/Push/Overhead Press', { count: '8' })), [LONG], 'every week to come has 10 reps');
  await p.evaluate(() => { const l = getCustomRoutine().weeks[0].push; l[0].sets = 3; l[1].reps = 12; }); eq([asked(await read(p, '3/Push/Bench Press', { sets: '5' })), asked(await read(p, '3/Push/Overhead Press', { count: '8' }))], [[LONG], [LONG]], 'week 1 had others, and is over'); await fresh(p);
  await p.evaluate(() => { getCustomRoutine().weeks[5].pull[2].reps = 60; }); eq(asked(await read(p, '3/Pull/Plank', { count: '50' })), [LONG, 'same: Which weeks get 3 sets of 50 s (Those with 45 seconds, All but lighter weeks)'], 'week 6 is held longer: that is a question, in seconds');
}));
serial('B: the most one can type, to the last figure; reps nobody can type stay; a swap at a weight the plates make another; whose the lift was', () => using({ seed: seed() }, async (app, p) => {
  await fresh(p); const may = async (key, f) => { const o = await read(p, key, f); return o.bad ? o.bad.text : !!o.can; }, B = '3/Push/Bench Press', P = '3/Pull/Plank', HOLD = 'Say how many seconds to hold it.';
  eq([await may(B, { sets: '20' }), await may(B, { sets: '21' }), await may(B, { load: '5000' }), await may(B, { load: '5001' }), await may(B, { count: '200' }), await may(B, { count: '201' })], [true, 'From 1 to 20 sets.', true, 'Up to 5,000 lb.', true, 'Say how many reps, 200 at most.'], 'a lift'); eq([await may(P, { count: '3600' }), await may(P, { count: '3601' }), await may(P, { count: '0' })], [true, HOLD, HOLD], 'a hold, an hour at most');
  await p.evaluate(() => { setUnitW('kg'); }); eq([await may(B, { load: '2250' }), await may(B, { load: '2251' })], [true, 'Up to 2,250 kg.'], 'in kilos'); await p.evaluate(() => { setUnitW('lb'); });
  await p.evaluate(() => { getCustomRoutine().weeks[2].push[2].reps = '12-15'; }); let o = await read(p, '3/Push/Cable Fly', { count: '9' }); eq([o.count.text, o.count.fixed, o.say, o.can], ['12 to 15', true, undefined, undefined], 'reps that are the coach\u2019s'); await fresh(p);
  eq((await read(p, '3/Push/Overhead Press', { swap: 'Arnold Press', load: '96' })).say, 'Arnold Press instead of Overhead Press from week 3 on, with 3 sets of 10 at 95 lb (rounded).', 'typed as 96');
  await p.evaluate(() => _pgDo('save:3/Push/Overhead Press', '', { swap: 'Arnold Press' })); eq((await read(p, '3/Push/Arnold Press')).coach.text, 'The coach had Overhead Press, 3 sets of 10, 95 lb.', 'in another one\u2019s place: the coach\u2019s has its name');
}));

const choose = (p, key, text) => p.evaluate(([k, t]) => _pgChoose(k, t), [key, text || '']);
serial('C: another exercise: what fits and what was done, else what is found', () => using({ seed: seed() }, async (app, p) => {
  let o = await choose(p, 'swap:3/Push/Overhead Press'); eq([o.title, o.by.join(' '), o.lists.map((l) => l.title)], ['Instead of Overhead Press', 'Chest Back Shoulders Legs Arms Core', ['Works the same muscles', 'You have done']], 'instead of one');
  eq(await p.evaluate(() => ['Lying Leg Raise', 'Russian Twist', 'Plank', 'Smith Machine Row', 'T-Bar Row'].map((n) => _pgAbout(_exLibEntry(n)).replace(/^[^(]*/, ''))), ['(body weight or bench)', '(body weight, plate or dumbbell)', '', '(Smith machine)', '(T-bar or landmine)'], 'what it is done with, in words');
  eq(o.lists[0].rows.slice(0, 2), [{ id: 'Arnold Press', title: 'Arnold Press', sub: 'Shoulders (dumbbells)', last: '35 lb last time', fig: { n: '35', unit: 'lb', under: 'last time' } }, { id: 'Seated DB Shoulder Press', title: 'Seated DB Shoulder Press', sub: 'Shoulders, triceps (dumbbells, bench)', last: 'New for you' }], 'the first two'); eq(o.lists[1].rows.map((r) => r.title), ['Barbell Row'], 'done: the bench stands on the day');
  o = await choose(p, 'add:3/Push'); eq([o.title, o.lists[0].title, o.lists[0].rows[0].title, o.lists[0].rows.length], ['Add to Push', 'Fits this day', 'Arnold Press', 6], 'beside the others');
  o = await choose(p, 'swap:3/Push/Overhead Press', 'dumbbell'); eq(o.lists[0].rows.slice(0, 2).map((r) => r.title), ['Seated DB Shoulder Press', 'Single-Arm DB Shoulder Press'], 'what is found instead of one begins with what works the same');
  o = await choose(p, 'add:3/Push', 'bench'); const b = o.lists[0].rows.find((r) => r.title === 'Bench Press'); eq([b && b.off, b && b.fig, b && b.last, o.lists[0].rows.some((r) => r.title === 'Barbell Bench Press'), o.none, !!o.make], ['On this day', { n: '185', unit: 'lb', under: 'last time' }, '185 lb last time', false, undefined, false], 'found, and on the day already');
  o = await choose(p, 'swap:3/Pull/Plank', 'qqq'); eq([o.lists, o.none, o.make], [[], 'Nothing called \u201cqqq\u201d.', { id: 'qqq', title: 'Make \u201cqqq\u201d your own exercise' }], 'nothing found');
  eq([(await choose(p, 'add:3/Pull', 'Arms')).lists[0].rows.length > 20, (await choose(p, 'add:3/Pull', 'Arms')).make, (await choose(p, 'add:3/Pull', 'arnold press')).make], [true, undefined, undefined], 'a muscle, and a name that is there, make nothing');
  const own = []; for (const q of ['cable', 'dumbbell', 'machine', 'barbell', 'body weight', 'squats', 'rdl', 'pullups', 'x'.repeat(81), 'sandbag heave', 'cable thing']) own.push(!!(await choose(p, 'add:3/Pull', q)).make); eq(own, [false, false, false, false, false, false, false, false, false, true, true], 'what it is done with, a known one in other words and what no row can hold are nobody\u2019s own');
  o = await choose(p, 'add:3/Push', 'overhead press barbell'); eq([o.make, o.lists[0].rows[0].title, o.lists[0].rows[0].off], [undefined, 'Overhead Press', 'On this day'], 'nor what is on the day already');
  eq((await choose(p, 'swap:3/Push/Cable Fly')).lists[0].rows.filter((r) => !/ \([a-z0-9]/.test(r.sub || '')).map((r) => r.title), [], 'every row says what it takes');
  eq([await choose(p, 'swap:3/Push'), await choose(p, 'add:3/Push/Bench Press'), await choose(p, 'add:2/Push'), await choose(p, 'swap:3/Push/Nothing'), await choose(p, 'x')], [null, null, null, null, null], 'what cannot be asked');
}));
serial('C: what was done, that of the same muscles first; forty at most; what each one is for', () => using({ seed: seed() }, async (app, p) => {
  // yesterday two for the legs, the day before four for the chest; two of those stand in the list over it already
  await p.evaluate(() => { const s = getSessions()[0], of = (d, n) => Object.assign({}, s, { id: s.id - d * 864e5, date: addDays(s.date, -d), exercises: n.map((x) => ({ name: x, sets: 1, reps: [8], weightLog: [50] })) }); lsSet('kt_sessions', [of(0, ['Leg Press', 'Seated Leg Curl']), of(1, ['Cable Crossover', 'Pec Deck', 'Dips', 'Push Up'])]); });
  const o = await choose(p, 'swap:3/Push/Bench Press'); eq([o.lists[1].title, o.lists[1].rows.map((r) => r.title)], ['You have done', ['Cable Crossover', 'Pec Deck', 'Leg Press', 'Seated Leg Curl']], 'the chest before the legs, though the legs are nearer in time');
  eq((await choose(p, 'add:3/Pull', 'Legs')).lists[0].rows.length, 40, 'a hundred are for the legs');
  eq(await p.evaluate(() => ['Lateral Raise', 'Overhead Press', 'Arnold Press', 'Face Pull', 'Bench Press'].map((n) => _pgAbout(_exLibEntry(n)))), ['Side shoulders (dumbbells)', 'Shoulders, triceps (barbell or dumbbells)', 'Shoulders (dumbbells)', 'Rear shoulders, upper back (cable machine, rope)', 'Chest, front shoulders (barbell, bench)'], 'the part of the shoulders it is for, where it is for one');
}));
