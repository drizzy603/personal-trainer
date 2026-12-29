// 161: the open workout files what its card shows, and says what it files. Each case is a flow the owner can make, by taps
// and typing, that went wrong on the page before it (web 20261227-6), with the neighbouring states that must stay as they
// were. The letters are the job's items.
// FP161_PAGE=<file> runs the cases on another page text, to show which fail on an older page; FP161_ONLY=<regex> runs
// some of them: neither is ever a pass of the spec.
const { assert } = require('../lib/harness');
const { serial, J, eq, day, lift, BENCH, INCLINE, RAISE, plan, session, using } = require('../lib/workout')('161');

const R = '#runner-root ';
const relaunch = async (app) => { await app.wait(700); await app.page.reload({ waitUntil: 'load' }); await app.page.waitForFunction(() => typeof coachCardLoading !== 'undefined' && !coachCardLoading); };
const chip = (app, n) => app.page.click(R + '.kt-rpe-chip:text-is("' + n + '")');
// The newest workout filed: a lift's loads, reps and efforts.
const filed = async (app, name) => { const e = (await app.get('kt_sessions'))[0].exercises.find((x) => x.name === name); return [e.weightLog, e.reps, e.rpeLog]; };
const logAll = async (app) => { await app.page.click(R + '.kt-eng-logall'); const q = await app.ask(); await app.answer(/^Log the set/.test(q.t) ? 'Log set' : 'Log all'); return q; };
const finish = async (app) => { await app.btn('Finish session'); await app.page.waitForSelector('#completeSheetOverlay'); };
const complete = (app) => app.raw('#completeSheetOverlay');

// ── A. Log all ───────────────────────────────────────────────────────────────
// The effort chosen on the card was dropped for the plan's, and the question said "at the programmed weight" while the
// load on the stepper is what was filed.
serial('A: Log all files the effort chosen on the card, and its question says what it will file', () => using({ seed: plan([lift('Bench Press', 3, 8, 185, { isMain: true })]) }, async (app) => {
  await app.start(); await app.card(); await app.type(app.W, '190'); await chip(app, 9);
  const q = await logAll(app);
  await finish(app); eq(await filed(app, 'Bench Press'), [[190, 190, 190], [8, 8, 8], [9, 9, 9]], 'loads, reps and efforts filed');
  eq([q.t, q.b], ['Log all 3 sets at target?', 'Marks all 3 sets done: 190 lb \u00d7 8 each, at RPE 9.'], 'the question');
}));
serial('A: with nothing changed it files the plan, a load and reps of its own for each set too', () => using({ seed: plan([lift('Bench Press', 3, [3, 8, 8], 225, { isMain: true, weights: [225, 185, 185] })]) }, async (app) => {
  await app.start(); await app.card();
  eq((await logAll(app)).b, 'Marks all 3 sets done: 225 lb \u00d7 3, 185 lb \u00d7 8 and 185 lb \u00d7 8, at RPE 8.', 'the question');
  await finish(app); eq(await filed(app, 'Bench Press'), [[225, 185, 185], [3, 8, 8], [8, 8, 8]], 'loads, reps and efforts filed');
}));
serial('A: one set, a lift with the body alone, and kg', () => using({ seed: plan([lift('Pull Up', 1, 8, 0), lift('Bench Press', 2, 5, 220.5)], { seed: { kt_unit_w: 'kg' } }) }, async (app) => {
  await app.start(); await app.card();
  const one = await logAll(app); eq([one.t, one.b], ['Log the set at target?', 'Marks the set done: BW \u00d7 8, at RPE 8.'], 'one set');
  await app.wait(1500); await app.card(); eq((await logAll(app)).b, 'Marks all 2 sets done: 100 kg \u00d7 5 each, at RPE 8.', 'in kg');
}));

// ── B. A lift held for time counts seconds ───────────────────────────────────
serial('B: a plank is held for seconds on every face of the card, a press keeps its reps', () => using({ native: true, init: LOCK(), seed: plan([lift('Plank', 3, 45, 0), BENCH()]) }, async (app, p) => {
  await app.start();
  assert(/3 sets \u00d7 45 s(?!e)/.test(await app.raw(R + '.kt-r-target-sets')), 'READY: ' + await app.raw(R + '.kt-r-target-sets'));
  await app.card();
  eq(await p.evaluate(() => { const s = document.querySelector('#runner-root .kt-step.reps'); return [s.querySelector('.kt-step-lbl').textContent].concat([...s.querySelectorAll('[aria-label]')].map((e) => e.getAttribute('aria-label'))); }),
    ['SECONDS', 'Fewer seconds', 'Seconds', 'More seconds'], 'the second stepper');
  eq(await app.raw(R + '.kt-eng-target'), 'TARGET BW \u00d7 45 s', 'the target');
  assert(!/reps? left/.test(await app.raw(R + '.kt-eng')), 'no reps left in the tank of a plank: ' + await app.raw(R + '.kt-eng'));
  await app.log(1);
  assert(/^Set 1 logged \u00b7 BW \u00d7 45 s/.test(await app.toast()), 'the message: ' + await app.toast());
  eq(await app.rows(), ['BW \u00d7 45 s'], 'the row');
  assert(/BW \u00d7 45 s$/.test(await app.raw(R + '.kt-rest-next')), 'the rest: ' + await app.raw(R + '.kt-rest-next'));
  eq((await p.evaluate(() => window.__lock)).pop().detail, 'Bodyweight \u00d7 45 s', 'the Lock Screen');
  await app.skipRest(); await app.pill(2); await app.card();
  eq([await app.raw(R + '.kt-step.reps .kt-step-lbl'), await app.raw(R + '.kt-eng-target')], ['REPS', 'TARGET 185 \u00d7 8'], 'a press');
}));
serial('B: a target that carries its own unit is given no second one', () => using({ seed: plan([lift('Plank', 3, '45s', 0), lift('Side Plank', 2, '30-45', 0), lift('RKC Plank', 2, '20 sec each side', 0)]) }, async (app) => {
  const said = []; await app.start();
  for (const n of [1, 2, 3]) { await app.pill(n); said.push(await app.raw(R + '.kt-r-target-sets')); await app.card(); said.push(await app.raw(R + '.kt-eng-target')); await app.card(); }
  eq(said, ['3 sets \u00d7 45s', 'TARGET BW \u00d7 45s', '2 sets \u00d7 30-45 s', 'TARGET BW \u00d7 30-45 s', '2 sets \u00d7 20 sec each side', 'TARGET BW \u00d7 20 sec each side'], 'READY and the target');
  eq(await app.page.evaluate(() => ['0:45', '1:00', '45\u201d', '45\u2033', '45"', '1 min', '45', 45].map((r) => _repsTxt('Plank', r))), ['0:45', '1:00', '45\u201d', '45\u2033', '45"', '1 min', '45 s', '45 s'], 'and the other ways it is written');
}));
serial('B: a lift with a hold in it counts its repetitions, and lifts pounds', () => using({ native: true, init: LOCK(), seed: plan([lift('Calf Raise with 2-Second Hold', 3, 12, 90, { isMain: true }), INCLINE()]) }, async (app, p) => {
  await app.start(); eq(await app.raw(R + '.kt-r-target-sets'), '3 sets \u00d7 12 reps', 'READY');
  await app.card(); eq([await app.raw(R + '.kt-step.reps .kt-step-lbl'), await app.raw(R + '.kt-eng-target')], ['REPS', 'TARGET 90 \u00d7 12'], 'the card');
  await app.log(1); eq((await p.evaluate(() => window.__lock)).pop().detail, '90 lb \u00d7 12', 'the Lock Screen');
  const held = (names) => p.evaluate((n) => n.filter((x) => _heldLift(x)), names);
  const HOLDS = ['Plank', 'Side Plank', 'Wall Sit', 'L-Sit', 'Dead Hang', 'Flexed Arm Hang', 'Plate Pinch', 'Barbell Static Hold', '30-Second Hold', 'Plank 30s Hold', 'Toes to Bar Hold', 'Chest to Wall Handstand Hold', 'Plank and Hold', 'Plank to Side Plank', 'Goblet Squat Hold', 'Calf Raise Hold', '3 Count Hold', 'Plank 30-Second Hold', 'Chest-to-Wall Handstand Hold', 'High Plank', 'Isometric Lunge Hold'];
  const MOVES = ['Calf Raise with 2-Second Hold', 'Goblet Squat with Bottom Hold', 'Glute Bridge w/ Hold', 'Squat + Hold', 'Curl & Hold', 'Glute Bridge and Hold', 'Chin Up 5-Second Hold', 'Push Up 3 sec hold', 'Pull Up from Dead Hang', 'Knee Raise from Dead Hang', 'Push Up to Plank', 'Inchworm to Plank', 'Curl with Wall Sit', 'Calf Raise (2-Second Hold)', 'Power Clean from Hang',
    'Hip Thrust 3-Count Hold', 'Hip Thrust 3-Second Top Hold', 'Leg Extension 2-Second Pause Hold', 'Bicep Curl Two Second Hold', 'Squat to Hold', 'Glute Bridge into Hold', 'Shoulder Taps in High Plank', 'Commando Plank', 'Up-Down Plank'];
  eq(await held(HOLDS), HOLDS, 'held for time'); eq(await held(MOVES), [], 'counted in repetitions');
  eq(await p.evaluate(() => calcVolume([{ name: 'Calf Raise with 2-Second Hold', sets: 3, reps: [12, 12, 12], weight: 90, weightLog: [90, 90, 90] }])), 3240, 'its volume');
}));
// Read as a number, "1 min" was 1: the stepper stood at one second, Log all filed it, and the watch was sent it.
serial('B: a hold whose target is written in minutes is set and filed in seconds, on the card, by Log all and on the watch', () => using({ native: true, seed: plan([lift('Plank', 2, '1 min', 0), lift('Side Plank', 2, '1:30', 0), lift('Wall Sit', 2, ['1 min', '45 s'], 0)]) }, async (app, p) => {
  const num = () => app.val(R + '.kt-step.reps input'), wrist = await p.evaluate(() => _watchPlanForDate(todayISO()).exercises.map((e) => [e.name, e.reps, e.repsList || 0]));
  const WRIST = [['Plank', 60, 0], ['Side Plank', 90, 0], ['Wall Sit', 60, [60, 45]]]; eq(wrist, WRIST, 'a day of the watch\u2019s week');
  eq(await p.evaluate(() => { const C = window.Capacitor.Plugins.TrovoWatch, was = C.updateContext; let sent; C.updateContext = (a) => { sent = a; return Promise.resolve({ sent: true }); }; _lastWatchPlan = ''; _pushWatchPlan(); C.updateContext = was; return JSON.parse(sent.json).exercises.map((e) => [e.name, e.reps, e.repsList || 0]); }), WRIST, 'the watch\u2019s today');
  await app.start(); await app.card(); eq([await num(), await app.raw(R + '.kt-eng-target')], ['60', 'TARGET BW \u00d7 1 min'], 'one minute');
  await p.click(R + '.kt-eng-logall'); eq((await app.ask()).b, 'Marks all 2 sets done: BW \u00d7 60 s each, at RPE 8.', 'Log all'); await app.answer('Cancel');
  await app.log(1); assert(/^Set 1 logged \u00b7 BW \u00d7 60 s/.test(await app.toast()), 'the message: ' + await app.toast());
  await app.skipRest(); await app.pill(2); await app.card(); eq(await num(), '90', 'a minute and a half');
  await app.card(); await app.pill(3); await app.card(); eq(await num(), '60', 'the first of two'); await app.log(1); await app.skipRest(); eq(await num(), '45', 'the second');
  const T = { '1 min': 60, '1min': 60, "1'": 60, "1'30\"": 90, '1 min 30': 90, '1 min 30 s': 90, '1 minute and 15 sec': 75, '1-2 min': 60, '1 to 2 min': 60, '1.5 min': 90, '2 minutes': 120, '1:30': 90, '0:45': 45, '1 min 2 sets': 60, '1 min x 2': 60, '45s': 45, '45': 45, '30-45': 30, '30-45 s': 30, '20 sec each side': 20, '45\u201d': 45, "45''": 45, '45\u2019\u2019': 45, '45\u2032\u2032': 45, "1'30''": 90, Max: 0, '': 0 };
  eq(await p.evaluate((k) => k.map((t) => _tgtNum('Plank', t)), Object.keys(T)), Object.values(T), 'the ways it is written: ' + Object.keys(T).join(', '));
  eq(await p.evaluate(() => [_tgtNum('Plank', 45), _tgtNum('Bench Press', '8-10'), _tgtNum('Bench Press', '1:30'), _tgtNum('Bench Press', 8), _tgtNum('Bench Press', 'AMRAP'), _tgtNum("Farmer's Carry", '1 min')]), [45, 8, 1, 8, 0, 1], 'a number, and what is no hold, as before');
}));
serial('B: a minute is sixty seconds in the native workout too', () => using({ shell: 'tabs68', seed: plan([lift('Plank', 2, '1 min', 0), lift('Side Plank', 2, '1:30', 0)]) }, async (app, p) => {
  await p.waitForFunction(() => _fp.shown && _fp.shown.log); await p.evaluate(() => FPScreens.call('log.act', { id: 'start', value: 'Push' })); await p.waitForFunction(() => runnerOpen);
  const at = () => p.evaluate(() => { const m = _wkModel(1); return [m.at.lift, m.at.count.text, m.lifts[0].sets.map((x) => x.text)]; });
  eq(await at(), ['Plank', '60', ['60 s', '1 min']], 'set 1');
  eq(await p.evaluate(() => { const a = _wkModel(1).at; return FPScreens.call('workout.set', { id: 'log', lift: a.lift, set: a.set, count: a.count.text, nonce: 'a' }); }), { ok: true }, 'logged'); eq(await p.evaluate(() => runnerRepsLog.Plank), [60], 'filed');
}));
// A minute read as 1 was met by any hold, so 45 s under a heavier plate was offered as the plan's own to go on from.
serial('B: a heavier plate is carried on only when the plan\u2019s minute was held', () => using({ seed: plan([lift('Weighted Plank', 2, '1 min', 25), INCLINE()], { onlyToday: true }) }, async (app, p) => {
  const X = (s) => ({ id: 1, date: day(0), type: 'Push', week: 6, prs: [], exercises: [{ name: 'Weighted Plank', sets: 2, reps: [s, s], weight: 35, weightLog: [35, 35] }] });
  eq(await p.evaluate((S) => S.map((s) => _carryCandidates(s).map((x) => [x.name, x.from, x.to])), [X(45), X(60)]), [[], [['Weighted Plank', 25, 35]]], '45 s, then 60 s');
  eq(await p.evaluate(() => [_repsNum('1 min', 'Weighted Plank'), _repsNum(['1:30', 60], 'Plank'), _repsNum('8-10', 'Bench Press'), _repsNum('8-10'), _repsNum('Max', 'Plank'), _repsNum([8, 6]), _repsNum(undefined)]), [60, 90, 8, 8, 0, 8, 0], 'the number a rule reads');
}));
serial('B: a hold that needs a load asks for it while it is open, one without says bodyweight', () => using({ seed: plan([lift('Weighted Plank', 3, 45, 0, { isMain: true }), lift('Plank', 2, 45, 0)]) }, async (app, p) => {
  await app.start(); const ready = await app.raw(R + '.kt-r-target'); await app.card();
  eq([ready, await app.raw(R + '.kt-eng-target')], ['your load', 'TARGET your load \u00d7 45 s'], 'a plank with a plate');
  await app.card(); await app.pill(2); await app.card(); eq(await app.raw(R + '.kt-eng-target'), 'TARGET BW \u00d7 45 s', 'a plank');
  const alone = (names) => p.evaluate((n) => n.filter((x) => _bodyAlone(x)), names);
  const BODY = ['Plank', 'Plank (Side)', 'Wall Sit', 'Hollow Hold', 'L-Sit', 'Handstand Hold', 'Dead Hang', 'Flexed Arm Hang', 'Pull Up', 'My Wall Sit', 'Calf Raise Hold', 'Leg Raise Hold', 'Squat Hold', 'Push Up Hold', 'Press Up Hold', 'Body Weight Squat Hold', 'Ring Support Hold'], LOAD = ['Weighted Plank', 'Plank (Weighted)', 'Barbell Static Hold', 'Plate Pinch', 'Block Pinch', 'Dumbbell Hold', "Farmer's Hold", 'Trap Bar Hold', 'Weighted Dead Hang', 'Goblet Squat Hold', 'Bench Press', 'Lateral Raise Hold', 'Overhead Hold', 'Leg Press Hold', 'Front Squat Hold', 'Medicine Ball Hold', 'Weight Vest Plank'];
  await p.evaluate(() => saveCustomExercise({ name: 'My Wall Sit', cat: 'Legs', muscles: 'Not specified', equip: 'Not specified', desc: '', tips: [], _custom: true }));
  eq(await alone(BODY), BODY, 'with the body alone'); eq(await alone(LOAD), [], 'with a load');
}));
// Any word in the equipment field of a hold of the owner's own was taken for a load: "Wall" asked for "your load" and filed 0 lb.
serial('B: a hold of the owner\u2019s own asks for a load only where its equipment or its name is one', () => using({ seed: plan([lift('My Hold', 2, 30, 0, { isMain: true }), INCLINE()]) }, async (app, p) => {
  const put = (list) => p.evaluate((L) => { L.forEach(([name, equip]) => saveCustomExercise({ name, cat: 'Legs', muscles: 'Not specified', equip, desc: '', tips: [], _custom: true })); return L.map(([name]) => _bodyAlone(name)); }, list);
  const named = (list) => list.map((e, i) => ['Own ' + 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'[i] + (list.length > 15 ? ' Wall' : '') + ' Hold', e]);
  const MUTE = ['Wall', 'Mat', 'Exercise mat', 'Floor', 'Bench', 'Box', 'Pull-up bar', 'Pull Up Bar', 'Rings', 'Squat rack', 'No equipment', 'None', 'Body weight', 'BW', 'Bodyweight', 'Not specified', ''];
  const WEIGH = ['Dumbbells', 'A pair of dumbbells', 'Kettlebell', '25 lb plate', 'Weight Plate', 'Barbell', 'Weight vest', 'Dip belt', 'Sandbag', 'Cable machine', 'Medicine ball', 'Weights', 'Smith machine'];
  const say = (list, got) => list.filter((e, i) => got[i]);
  eq(say(MUTE, await put(named(MUTE))), MUTE, 'with the body alone'); eq(say(WEIGH, await put(named(WEIGH))), [], 'with a load');
  eq(await put([['Weighted Wall Sit', 'Mat'], ['My Hold', 'Wall']]), [false, true], 'the name speaks where the equipment does not');
  await app.start(); const ready = await app.raw(R + '.kt-r-target'); await app.card(); eq([ready, await app.raw(R + '.kt-eng-target')], ['BW', 'TARGET BW \u00d7 30 s'], 'on the card');
  await p.click(R + '.kt-eng-logall'); eq((await app.ask()).b, 'Marks all 2 sets done: BW \u00d7 30 s each, at RPE 8.', 'Log all'); await app.answer('Cancel');
  await app.log(1); assert(/^Set 1 logged \u00b7 BW \u00d7 30 s/.test(await app.toast()), 'the message: ' + await app.toast());
}));
// Seconds, and a carry's bare number, wherever a set is said: "LAST \u00b7 45 REPS" stood beside "1 set \u00d7 45 s", and the share image
// had two units in one row.
const HELD = (n, d) => session(n, { 'Weighted Plank': [[0, 40 + d]], Plank: [[0, 40 + d], [0, 45 + d]], "Farmer's Carry": [[0, 40 + d]], 'Bench Press': [[185, 8 + d / 5]] });
serial('B: seconds, and a carry\u2019s bare number, wherever a set is said: the last time, COMPLETE, the share image, Compare, Edit sets', () => using({ seed: plan([lift('Weighted Plank', 1, 45, 0, { isMain: true }), lift("Farmer's Carry", 1, 40, 0), BENCH()], { seed: { kt_sessions: J([HELD(-7, 5), HELD(-14, 0)]) } }) }, async (app, p) => {
  await app.start(); const last = [await app.raw(R + '.kt-r-card-last')]; await app.pill(2); last.push(await app.raw(R + '.kt-r-card-last')); eq(last, ['LAST \u00b7 45 s', 'LAST \u00b7 45'], 'the last time');
  const say = await p.evaluate(() => {
    const [N, T] = getSessions(), box = document.createElement('div'); box.innerHTML = _cmpLiftBody(T, N); const text = (e) => e.textContent.replace(/\s+/g, ' ').trim();
    const o = { top: N.exercises.map((e) => _topSetTxt(N, e.name)), share: _shareCardModel(N).rows.map((r) => [r.scheme, r.top, r.delta].join(' | ')) };
    o.compare = [...box.querySelectorAll('.kt-vs-ex')].map((e) => [text(e.querySelector('.kt-vs-v')), text(e.querySelector('.kt-vs-sub')), text(e.querySelector('.kt-vs-d'))].join(' | ').replace(/PR/g, ''));
    openSessionEditor(N.id); const S = document.getElementById('sessEditOverlay');
    o.edit = [...S.querySelectorAll('[id$="_name"]')].map((i) => [i.nextElementSibling.children[1].textContent, S.querySelector('#' + i.id.replace('_name', '_0_r')).getAttribute('aria-label')].join(' | ')); return o;
  });
  eq(say.top, ['45 s', 'BW \u00d7 50 s', '45', '185 lb \u00d7 9'], 'COMPLETE');
  eq(say.share, ['1 \u00d7 45 s | 45 s | +5 s', '45, 50 s | 50 s | +5 s', '1 \u00d7 45 | 45 | +5', '1 \u00d7 9 \u00b7 185 lb | 185 lb \u00d7 9 | +1 rep'], 'the share image');
  eq(say.compare, ['BW \u00d7 40 s \u2192 to BW \u00d7 45 s | 1 set \u00b7 40 s \u2192 to 1 set \u00b7 45 s | +5 s', 'BW \u00d7 45 s \u2192 to BW \u00d7 50 s | 2 sets \u00b7 85 s \u2192 to 2 sets \u00b7 95 s | +5 s',
    'BW \u00d7 40 \u2192 to BW \u00d7 45 | 1 set \u00b7 40 \u2192 to 1 set \u00b7 45 | +5', '185 lb \u00d7 8 \u2192 to 185 lb \u00d7 9 | 1 set \u00b7 8 reps \u2192 to 1 set \u00b7 9 reps | +1 rep'], 'Compare');
  eq(say.edit, ['SECONDS | Weighted Plank, set 1 seconds', 'SECONDS | Plank, set 1 seconds', "REPS | Farmer's Carry, set 1 reps", 'REPS | Bench Press, set 1 reps'], 'Edit sets');
}));
const EASY = () => { const s = session(-7, { 'Weighted Plank': [[25, 45], [25, 45]] }); Object.assign(s.exercises[0], { rpe: 6, rpeLog: [6, 6] }); return s; };
serial('B: what a hold counts is called seconds where it is typed, too', () => using({ seed: plan([lift('Plank', 2, 'Max', 0), lift('Weighted Plank', 2, 45, 25)], { seed: { kt_sessions: J([EASY()]) } }) }, async (app, p) => {
  await app.start(); await app.card(); await p.click(R + '.kt-eng-done');
  eq(await app.toast(), 'Set the seconds first \u2014 a set of 0 can\u2019t be logged', 'nothing typed yet');
  await app.type(app.N, '40'); await p.click(R + '.kt-eng-done'); await app.skipRest(); await p.click(R + '.kt-lr-act');
  eq(await p.evaluate(() => { const i = document.getElementById('kt-edit-r'); return [i.placeholder, i.nextElementSibling.textContent]; }), ['sec', 'sec'], 'a correction');
  await p.click(R + 'button[aria-label="Cancel"]'); await app.edit();
  assert(/SetsSecondsWeight/.test((await app.sheetText()).replace(/[^A-Za-z]/g, '')) && await app.has('#runner-ex-edit-sheet [aria-label="Fewer seconds"]'), 'the Edit sheet: ' + (await app.sheetText()).slice(0, 160));
  await p.click('#runner-ex-edit-sheet [aria-label="Close"]');
  await app.pill(2); await app.card();
  assert(/last 25 \u00d7 45 s @ RPE 6/.test(await app.raw(R + '.kt-overload')), 'the offer of more: ' + await app.raw(R + '.kt-overload'));
}));
serial('B: a carry keeps its bare number, a hold is added at 30 seconds', () => using({ native: true, init: LOCK(), seed: plan([lift("Farmer's Carry", 3, 40, 0), INCLINE()]) }, async (app, p) => {
  await app.start(); eq(await app.raw(R + '.kt-r-target-sets'), '3 sets \u00d7 40', 'READY');
  await app.log(1); eq((await p.evaluate(() => window.__lock)).pop().detail, '40', 'the Lock Screen');
  await app.skipRest(); await app.edit(); await app.add('Plank'); eq(await app.val(app.er), '30', 'a plank added');
}));
function LOCK() { return `Capacitor.Plugins.TrovoTimer = { startTimer: (o) => { (window.__lock = window.__lock || []).push(o); return Promise.resolve(); }, endTimer: () => Promise.resolve() };`; }
serial('B: a hold put into the programme starts at half a minute in every week, a press at the week\u2019s own reps', () => using({ seed: plan([BENCH(), INCLINE()], { edit: (r) => r.weeks.forEach((w) => { w.arms = []; }) }) }, async (app, p) => {
  await p.evaluate(() => { openBuildDay('Arms'); _bdRows.length = 0; _bdAdd('Dead Hang'); _bdAdd('Hammer Curl'); });
  eq(await p.$$eval('#bdSheet .kt-bd-row.on .kt-bd-s', (a) => a.map((e) => e.textContent.replace(/ \u00b7.*/, ''))), ['2\u00d730 s', '2\u00d710'], 'Build day says it');
  await p.evaluate(() => _bdCommit());
  const reps = (slot, name) => p.evaluate(([s, n]) => [...new Set(getCustomRoutine().weeks.slice(5).map((w) => (w[s].find((e) => e.name === n) || {}).reps))], [slot, name]);
  eq([await reps('arms', 'Dead Hang'), await reps('arms', 'Hammer Curl')], [[30], [10]], 'and writes it');
  await p.evaluate(() => _rtAddPick('Push', 'Plank')); eq(await reps('push', 'Plank'), [30], 'and Routines too');
}));

// Half a minute whichever way a hold comes in, the lighter weeks too: added in the workout it was 2 \u00d7 8 s in week 12, and one that took
// the place of twelve crunches was a plank of twelve seconds. Its seconds are nobody else's repetitions.
const REPS = (p, name, slot) => p.evaluate(([n, s]) => [...new Set(getCustomRoutine().weeks.slice(5).map((w) => ((w[s] || []).find((e) => e.name === n) || {}).reps))], [name, slot || 'push']);
serial('B: a hold is half a minute in every week, whoever adds it or swaps it in; what takes a hold\u2019s place counts repetitions again', () => using({ seed: plan([BENCH(), INCLINE(), RAISE()]) }, async (app, p) => {
  await app.start(); await app.edit(); await app.programme(); await app.add('Plank'); await app.save(); eq(await REPS(p, 'Plank'), [30], 'added in the workout');
  const tool = (o) => p.evaluate((o) => executeCoachTool('edit_programme_exercise', Object.assign({ day: 'Push' }, o)).ok, o);
  eq([await tool({ action: 'add', exercise: 'Side Plank' }), await REPS(p, 'Side Plank'), await tool({ action: 'add', exercise: 'Dead Hang', reps: 45 }), await REPS(p, 'Dead Hang')], [true, [30], true, [45]], 'added by the Coach');
  eq([await tool({ action: 'swap', exercise: 'Lateral Raise', rename_to: 'Hollow Body Hold' }), await REPS(p, 'Hollow Body Hold')], [true, [30]], 'swapped in by the Coach');
  eq([await tool({ action: 'swap', exercise: 'Hollow Body Hold', rename_to: 'Cable Fly' }), await REPS(p, 'Cable Fly')], [true, [10]], 'and out again');
  await app.pill(3); await app.edit(); await app.pick('L-Sit'); eq([await app.val(app.er), /Seconds/.test(await app.sheetText())], ['30', true], 'swapped in on the card');
  await app.programme(); await app.save(); eq([await REPS(p, 'L-Sit'), await p.evaluate(() => runnerSession.exercises[2].reps)], [[30], 30], 'in the programme and in the workout');
}));
serial('B: Routines asks a hold for seconds, in fives, and starts one that is swapped in at half a minute', () => using({ seed: plan([BENCH(), INCLINE(), lift('Plank', 2, 60, 0)]) }, async (app, p) => {
  const steps = () => p.$$eval('#routinesOverlay .kt-rt-step', (a) => a.slice(0, 2).map((e) => e.querySelector('.kt-rt-step-l').textContent + ' ' + e.querySelector('.kt-rt-step-v').textContent));
  const open = (name) => p.evaluate((n) => { openRoutines(); _rtOpenEdit('Push', n); }, name), swap = (name) => p.evaluate((n) => { _rtEdit.picking = true; _rtEdit.q = n; _paintRoutines(); document.querySelector('#routinesOverlay .kt-bd-hit[data-n="' + n + '"]').click(); }, name);
  await open('Plank'); await p.click('#routinesOverlay [aria-label="More Seconds"]'); eq(await steps(), ['Sets 2', 'Seconds 65'], 'a plank');
  await swap('Crunch'); eq(await steps(), ['Sets 2', 'Reps 10'], 'a crunch in its place'); await p.evaluate(() => closeRoutines());
  await open('Incline Press'); await swap('L-Sit'); eq(await steps(), ['Sets 2', 'Seconds 30'], 'a hold in the place of a press');
  await p.click('#routinesOverlay [aria-label="More Seconds"]'); await p.evaluate(() => _rtSave()); eq([await steps().catch(() => []), await REPS(p, 'L-Sit')], [[], [35, 30]], 'saved, the lighter week at its own');
}));
serial('B: a hold\u2019s seconds are nobody else\u2019s repetitions, and a starter plan holds for half a minute', () => using({ seed: plan([BENCH(), INCLINE(), lift('Plank', 3, 30, 0), lift('Side Plank', 3, 30, 0)], { edit: (r) => r.weeks.forEach((w) => { w.arms = []; }) }) }, async (app, p) => {
  await p.evaluate(() => _rtAddPick('Push', 'Cable Fly')); eq(await REPS(p, 'Cable Fly'), [10], 'a fly beside two planks');
  const got = await p.evaluate(() => { const o = {}; ['muscle', 'strength', 'lean', 'moving'].forEach((goal) => ['bw', 'db', 'full'].forEach((equip) => { const r = buildStarterRoutine({ goal, days: 5, runs: 0, equip, exp: 1 });
    r.weeks.forEach((w) => ['push', 'pull', 'legs', 'legs2', 'arms'].forEach((k) => (w[k] || []).forEach((e) => { if (_heldLift(e.name)) (o[e.name] = o[e.name] || {})[e.reps] = 1; }))); })); return Object.keys(o).sort().map((n) => n + ' ' + Object.keys(o[n]).join('/')); });
  eq(got, ['Hollow Body Hold 30', 'Plank 30', 'Side Plank 30'], 'the holds of the starter plans');
}));

// ── C. A correction that cannot be read ──────────────────────────────────────
serial('C: a set corrected to nothing readable stays open and says why; a real one is saved', () => using({ seed: plan([lift('Bench Press', 3, 8, 185, { isMain: true }), INCLINE()]) }, async (app, p) => {
  const load = R + '#kt-edit-w', reps = R + '#kt-edit-r', save = () => p.click(R + 'button[aria-label="Save set 1"]');
  await app.start(); await app.log(1); await p.click(R + '.kt-lr-act');
  await app.type(load, ''); await save();
  eq([await app.has(load), await app.toast()], [true, 'Type the load of set 1, or 0 for none'], 'an emptied load');
  await app.type(load, '190'); await app.type(reps, '0'); await save();
  eq([await app.has(load), await app.toast(), await app.val(load)], [true, 'Type the reps of set 1, 1 or more', '190'], 'no reps: what was typed stays');
  await app.type(reps, '7'); await save();
  eq([await app.has(load), await app.rows()], [false, ['190 \u00d7 7']], 'saved');
}));
serial('C: a set done with the body alone is corrected as before', () => using({ seed: plan([lift('Pull Up', 2, 8, 0), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await p.click(R + '.kt-lr-act'); await app.type(R + '#kt-edit-r', '6'); await p.click(R + 'button[aria-label="Save set 1"]');
  eq(await app.rows(), ['BW \u00d7 6'], 'saved');
}));
serial('C: a set that came without reps can have its load alone put right', () => using({ seed: plan([lift('Bench Press', 2, 8, 45, { isMain: true }), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await p.evaluate(() => { runnerRepsLog['Bench Press'][0] = 0; paintRunner(); });   // as a watch logs a set to the limit
  await p.click(R + '.kt-lr-act'); await app.type(R + '#kt-edit-w', '25'); await p.click(R + 'button[aria-label="Save set 1"]');
  eq([await app.has(R + '#kt-edit-w'), await app.rows()], [false, ['25 \u00d7 0']], 'saved');
}));

// ── D. Undo after a swap ─────────────────────────────────────────────────────
serial('D: the Undo of a set follows its lift through a swap', () => using({ seed: plan([lift('Bench Press', 3, 8, 185, { isMain: true }), INCLINE()]) }, async (app) => {
  await app.start(); await app.log(1); await app.skipRest(); await app.card(); await app.edit(); await app.pick('Face Pull'); await app.save();
  assert(/^Set 1 logged/.test(await app.toast()), 'the message still stands: ' + await app.toast());
  await app.undo(); eq([await app.toast(), await app.has(R + '.kt-lr')], ['Set removed', false], 'the set is gone');
}));
serial('D: and the Undo of Log all', () => using({ seed: plan([lift('Bench Press', 2, 8, 185, { isMain: true }), INCLINE()]) }, async (app) => {
  await app.start(); await app.card(); await logAll(app); await app.edit(); await app.pick('Face Pull'); await app.save();
  assert(/logged at target/.test(await app.toast()), 'the message still stands: ' + await app.toast());
  await app.undo(); eq([await app.toast(), await app.has(R + '.kt-lr'), await app.pct()], ['Log all undone', false, '0%'], 'its sets are gone');
}));
serial('D: and the Undo of a removed set', () => using({ seed: plan([lift('Bench Press', 3, 8, 185, { isMain: true }), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await app.skipRest(); await app.type(app.W, '190'); await p.click(R + '.kt-eng-done');
  await app.skipRest(); await p.click(R + '.kt-lr-act'); await p.click(R + 'button[aria-label="Remove set 1"]'); eq(await app.rows(), ['190 \u00d7 8'], 'removed');
  await app.edit(); await app.pick('Face Pull'); await app.save(); assert(/^Set removed/.test(await app.toast()), 'the message still stands: ' + await app.toast());
  await app.undo(); eq(await app.rows(), ['185 \u00d7 8', '190 \u00d7 8'], 'back, under the lift it is now');
}));
serial('D: a workout that was left behind answers no Undo', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await p.evaluate(() => { document.querySelector('#toast .kt-toast-undo').id = 'u'; confirmCloseRunner(); discardDeckRunner(); });
  await p.evaluate(() => document.getElementById('u').click()); await app.wait(60);
  assert(!/Set removed/.test(await app.toast()), 'said: ' + await app.toast());
}));

// ── E. The Coach's review and COMPLETE compare with the same workout ─────────
serial('E: with two workouts of the day a week ago, the review is given the one COMPLETE names', () => {
  // The one done at 18:00, and one done at 06:00 that was filed after it.
  const at = (h) => new Date(day(-7) + 'T' + h + ':00:00').getTime();
  const late = session(-7, { 'Bench Press': [[180, 8], [180, 8]] }, { id: at('18'), startedAt: at('18') });
  const early = session(-7, { 'Bench Press': [[95, 5], [95, 5]] }, { id: at('21'), startedAt: at('06') });
  return using({ seed: plan([BENCH()], { seed: { kt_sessions: J([early, late]) } }) }, async (app, p) => {
    await app.start(); await app.log(1); await app.skipRest(); await app.log(1); await finish(app);
    assert(/Vs last Push\+3%/.test(await complete(app)), 'COMPLETE stands against the later one: ' + (await complete(app)).slice(0, 260));
    const said = await p.evaluate(() => _debriefPrompt(getSessions()[0]).split('\n').find((l) => /^Previous Push/.test(l)));
    assert(/180/.test(said) && !/95/.test(said), 'the review too: ' + said);
  });
});
serial('E: in a lighter week the review is told so', () => using({ seed: plan((w) => [lift('Bench Press', 1, 8, w === 12 ? 135 : 185, { isMain: true })], { week: 12 }) }, async (app, p) => {
  await app.start(); await app.log(1); await finish(app); const said = () => p.evaluate(() => _debriefPrompt(getSessions()[0]));
  assert(/lighter week/i.test(await said()), 'in the lighter week: ' + (await said()).slice(0, 700));
  await p.evaluate(() => { const s = getSessions(); s[0].week = 11; s[0].bName = getCustomRoutine().weeks[10].bName; s[0].bWk = 11; localStorage.setItem('kt_sessions', JSON.stringify(s)); render(); });
  assert(!/lighter week/i.test(await said()), 'in a working one');
}));

// ── F. ABOVE THE PLAN ────────────────────────────────────────────────────────
serial('F: the heading ABOVE THE PLAN goes with its last button', () => using({ seed: plan([lift('Bench Press', 1, 8, 185, { isMain: true }), lift('Incline Press', 1, 10, 60)]) }, async (app, p) => {
  await app.start(); await app.card(); await app.type(app.W, '195'); await p.click(R + '.kt-eng-done'); await app.wait(3300);
  await app.card(); await app.type(app.W, '70'); await p.click(R + '.kt-eng-done'); await finish(app);
  const carry = (n) => p.click('#completeSheetOverlay .kt-carry-row button[data-n="' + n + '"]');
  assert(/ABOVE THE PLAN/.test(await complete(app)), 'offered');
  await carry('Bench Press'); assert(/ABOVE THE PLAN/.test(await complete(app)), 'one left: the heading stays');
  await carry('Incline Press'); assert(!/ABOVE THE PLAN/.test(await complete(app)), 'none left: it goes');
}));

// ── G. START under another day's workout ─────────────────────────────────────
const TWO = () => plan([BENCH(), INCLINE()], { edit: (r) => r.weeks.forEach((w) => { w.legs = [lift('Back Squat', 2, 5, 225, { isMain: true })]; }) });
const waiting = async (app, sets) => { await app.page.evaluate(() => openDeckRunner('Legs')); if (sets) await app.log(sets); await relaunch(app); };
const START = (app) => app.page.click('#screen [onclick*="startTodaySession()"]');
serial('G: START on a push day asks before it takes the place of a legs workout with a set logged', () => using({ seed: TWO() }, async (app) => {
  await waiting(app, 1); await START(app);
  eq(await app.ask(), { t: 'Legs is under way', b: '1 set logged. Starting Push discards it.', btns: ['Cancel', 'Discard and start Push'] }, 'the question');
  await app.answer('Cancel'); assert(!(await app.has(R + '.kt-r-card')) && await app.has('.kt-resume-discard'), 'kept, and still offered');
  await START(app); await app.answer('Discard and start Push');
  eq(await app.face(), ['READY', 'Bench Press'], 'Push opens');
}));
serial('G: START goes on with today\u2019s own workout as before', () => using({ seed: TWO() }, async (app) => {
  await app.start(); await app.log(1); await relaunch(app); await START(app);
  eq([await app.ask(), await app.face(), await app.rows()], [null, ['READY', 'Bench Press'], ['185 \u00d7 8']], 'resumed');
}));
// The Home Screen widget's Start goes back to whatever is under way: the page before threw an opened Legs with its changes
// away for today's Push, unasked, and with a set logged offered to discard it, even with Push done already.
const WIDGET = async (app) => { await app.page.evaluate(() => window._trovoOpen('trovo://start')); await app.wait(500); };
const PUSH_DONE = () => ({ kt_sessions: J([session(0, { 'Bench Press': [[185, 8], [185, 8]] }, { week: 6 })]) });
for (const [what, sets, done, shut] of [['open, nothing logged', 0], ['open, a set logged, Push done already', 1, 1], ['waiting after a restart, nothing logged', 0, 0, 1], ['waiting after a restart, a set logged, Push done already', 1, 1, 1]])
  serial('G: the widget goes back to the workout under way: ' + what, () => using({ seed: plan([BENCH(), INCLINE()], { edit: (r) => r.weeks.forEach((w) => { w.legs = [lift('Back Squat', 2, 5, 225, { isMain: true })]; }), seed: done ? PUSH_DONE() : {} }) }, async (app, p) => {
    await p.evaluate(() => { openDeckRunner('Legs'); runnerWeights['Back Squat'] = 250; paintRunner(); }); if (sets) { await app.log(sets); await app.skipRest(); }
    if (shut) await relaunch(app); await WIDGET(app);
    eq([await app.ask(), (await app.face())[1], await p.evaluate(() => [runnerSession.type, runnerWeights['Back Squat'], _runnerLoggedSets()])], [null, 'Back Squat', ['Legs', 250, sets]], 'back in Legs');
  }));
serial('G: with nothing under way the widget starts today\u2019s, and a day that is done opens as itself', () => using({ seed: TWO() }, async (app, p) => {
  await WIDGET(app); assert(await app.has('#sessionOverviewOverlay'), 'Push is offered');
  await p.click('#sessionOverviewOverlay [onclick*="openDeckRunner()"]'); await app.log(1); await app.skipRest(); await app.log(1); await p.evaluate(() => { runnerFinishSession(); closeCompleteSheet(); });
  await WIDGET(app); eq([await app.has('#sessionOverviewOverlay'), await app.has(R + '.kt-r-card')], [false, false], 'done: no second one');
}));

// ── H. An extra set ──────────────────────────────────────────────────────────
serial('H: an extra set says which set it is, with Cues and Edit at hand', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  const top = () => app.raw(R + '.kt-r-card-top');
  await app.start(); await app.log(1); await app.skipRest(); await app.log(1); eq(await top(), '01 / 022/2 SETS LOGGEDEdit', 'done');
  await app.btn('+1 set'); eq(await top(), '01 / 02 \u00b7 SET 3CuesEdit', 'the third of two');
  await p.click(R + '.kt-eng-done'); eq(await top(), '01 / 023 SETS LOGGEDEdit', 'its rest, as before');
}));

// ── I. A note is the lift's whose sheet it was typed in ──────────────────────
serial('I: a note typed while the watch moves the card on stays with its lift', () => using({ native: true, seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.card(); await app.btn('Cues'); await p.fill('#runnerCueNote', 'Feet flat');
  await p.evaluate(() => { runnerGoTo(1); });   // what a set logged on the wrist does to the card (_onWatchLive)
  await p.click('#runnerCueOverlay .kt-sheet-x');
  eq(Object.keys(await app.get('kt_ex_notes') || {}), ['Bench Press'], 'the note');
}));

// ── J. A round waits for every workout that can be resumed ───────────────────
serial('J: a workout begun today is waited for as long as it is offered, however long it lay', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await app.wait(400);
  const say = () => p.evaluate(() => {
    const d = JSON.parse(localStorage.getItem('kt_runner_draft')), out = {}, was = [runnerSession, runnerOpen, runnerResumePending];
    const put = (date, hours) => { d.date = date; d.savedAt = Date.now() - hours * 3600e3; localStorage.setItem('kt_runner_draft', JSON.stringify(d)); };
    runnerOpen = false;
    [['today, 1 h', todayISO(), 1], ['today, 9 h', todayISO(), 9], ['yesterday, 7 h', addDays(todayISO(), -1), 7], ['yesterday, 9 h', addDays(todayISO(), -1), 9]].forEach(([k, date, h]) => {
      put(date, h); const held = _roundWaitsForWorkout(); out[k] = [held, _restoreRunnerDraft()];
    });
    [runnerSession, runnerOpen, runnerResumePending] = was; return out;
  });
  eq(await say(), { 'today, 1 h': [true, true], 'today, 9 h': [true, true], 'yesterday, 7 h': [true, true], 'yesterday, 9 h': [false, false] }, 'the round waits, the workout can be resumed');
}));

// ── K. What a screen reader is told ──────────────────────────────────────────
serial('K: a logged set\u2019s Edit, its two fields and the log date have names', () => using({ seed: plan([BENCH()]) }, async (app, p) => {
  const names = (sel) => p.$$eval(R + sel, (a) => a.map((e) => e.getAttribute('aria-label') || (e.labels && e.labels[0] && e.labels[0].textContent) || e.textContent));
  await app.start(); await app.log(1); await app.skipRest(); await app.log(1);
  eq(await names('.kt-lr-act'), ['Edit set 1, 185 \u00d7 8', 'Edit set 2, 185 \u00d7 8'], 'the rows');
  eq(await names('#runner-date'), ['Log date'], 'the date');
  await p.click(R + '.kt-lr-act'); eq(await names('.kt-lr input'), ['Load of set 1 in lb', 'Reps of set 1'], 'the fields');
}));

// ── L. The page's own words after a lighter week's workout ───────────────────
serial('L: in a lighter week less is what the week asks, not a worry', () => using({ seed: plan((w) => [lift('Bench Press', 1, 8, w === 12 ? 135 : 185, { isMain: true })], { week: 12, seed: { kt_sessions: J([session(-7, { 'Bench Press': [[185, 8]] }, { week: 11 })]) } }) }, async (app, p) => {
  await app.start(); await app.log(1); await finish(app);
  eq(await app.raw('#kt-complete-insight'), 'Lighter than last time by 27%, as this week asks. The rest is part of the plan.', 'COMPLETE');
}));
serial('L: one cut short in a lighter week is not called the plan', () => using({ seed: plan((w) => [lift('Bench Press', 1, 8, w === 12 ? 135 : 185, { isMain: true }), lift('Incline Press', 1, 10, w === 12 ? 45 : 60)], { week: 12, seed: { kt_sessions: J([session(-7, { 'Bench Press': [[185, 8]], 'Incline Press': [[60, 10]] }, { week: 11 })]) } }) }, async (app, p) => {
  await app.start(); await app.log(1); await p.evaluate(() => runnerFinishSession()); await p.waitForSelector('#completeSheetOverlay');
  eq(await app.raw('#kt-complete-insight'), 'Lighter than last time by 48% \u2014 fine if it was planned. If not, sleep and food come first.', 'COMPLETE');
  assert(/look at your sleep/.test(await p.evaluate(() => _completeInsight(getSessions()[0], -48, 'Push', false, true))), 'in the native Log\u2019s words too');
}));
// The Coach was told of a workout cut short that its lighter week had planned it so, and every set done far under the plan passed for it.
const LIGHT = (o) => using({ seed: plan((w) => [lift('Bench Press', 2, 8, w === 12 ? 135 : 185, { isMain: true }), lift('Incline Press', 1, 10, w === 12 ? 45 : 60)], { week: 12, seed: { kt_sessions: J([session(-7, { 'Bench Press': [[185, 8], [185, 8]], 'Incline Press': [[60, 10]] }, { week: 11 })]) } }) }, o);
serial('L: the Coach hears that the lighter week was planned, and of a workout cut short that it was not', () => LIGHT(async (app, p) => {
  const told = () => p.evaluate(() => (/It was done in[^\n]*/.exec(_debriefPrompt(getSessions()[0])) || [''])[0]);
  await app.start(); await app.log(1); await p.evaluate(() => { runnerFinishSession(); }); await p.waitForSelector('#completeSheetOverlay');
  eq(await told(), 'It was done in the programme\'s lighter week, which plans less load; not every planned set was done.', 'one set of three');
  await p.evaluate(() => { const s = getSessions(); s[0].exercises = [{ name: 'Bench Press', sets: 2, reps: [8, 8], weight: 135, weightLog: [135, 135], rpe: 6 }, { name: 'Incline Press', sets: 1, reps: [10], weight: 45, weightLog: [45], rpe: 6 }]; lsSet('kt_sessions', s); });
  eq(await told(), 'It was done in the programme\'s lighter week: less load and less volume than last time are planned, no setback.', 'all of it');
}));
serial('L: every set, but far under the lighter week\u2019s own loads, is not the plan either', () => LIGHT(async (app, p) => {
  await app.start(); await app.card(); await app.type(app.W, '95'); await app.log(1); await app.skipRest(); await app.log(1); await app.wait(50);
  await p.evaluate(() => { runnerGoTo(1); }); await app.card(); await app.type(app.W, '20'); await app.log(1); await finish(app);
  assert(/fine if it was planned/.test(await app.raw('#kt-complete-insight')), 'COMPLETE: ' + await app.raw('#kt-complete-insight'));
}));
serial('L: in a working week it asks, as before', () => using({ seed: plan([lift('Bench Press', 1, 8, 135, { isMain: true })], { seed: { kt_sessions: J([session(-7, { 'Bench Press': [[185, 8]] })]) } }) }, async (app) => {
  await app.start(); await app.log(1); await finish(app);
  eq(await app.raw('#kt-complete-insight'), 'Lighter than last time by 27% \u2014 fine if it was planned. If not, sleep and food come first.', 'COMPLETE');
}));

// ── M. A record's rest ───────────────────────────────────────────────────────
for (const [theme, width] of [['heavyweight', 402], ['heavyweight', 320], ['dark', 402]]) serial('M: beside a record the clock is the smaller of the two: ' + theme + ' ' + width, () => using({ page: { viewport: { width, height: 874 }, hasTouch: true, isMobile: true }, seed: plan([lift('Bench Press', 3, 5, 195, { isMain: true })], { seed: { kt_theme: theme, kt_sessions: J([session(-7, { 'Bench Press': [[190, 5]] })]) } }) }, async (app, p) => {
  await app.start(); await app.log(1);
  const px = await p.evaluate(() => ['.kt-pr-hero', '.kt-rest-mini .kt-rest-time'].map((s) => parseFloat(getComputedStyle(document.querySelector('#runner-root ' + s)).fontSize)));
  assert(px[1] < px[0], 'the record ' + px[0] + ' px, the clock ' + px[1] + ' px');
}));
for (const theme of ['heavyweight', 'dark']) for (const width of [320, 375, 402, 440]) serial('M: the record of a loaded hold stands on one line: ' + theme + ' ' + width, () => using({ page: { viewport: { width, height: 874 }, hasTouch: true, isMobile: true }, seed: plan([lift('Weighted Plank', 3, 45, 47.5, { isMain: true })], { seed: { kt_theme: theme, kt_sessions: J([session(-7, { 'Weighted Plank': [[45, 45]] })]) } }) }, async (app, p) => {
  await app.start(); await app.log(1);
  const got = await p.evaluate(() => { const h = document.querySelector('#runner-root .kt-pr-hero'), px = parseFloat(getComputedStyle(h).fontSize); return [h.textContent, h.offsetHeight < 1.5 * px, h.scrollWidth <= h.clientWidth, px]; });
  eq(got.slice(0, 3), ['47.5 \u00d7 45 s', true, true], 'one line, whole'); assert(got[3] >= 36, 'and large: ' + got[3] + ' px');
}));
// Linux lays letters out in whole pixels (GitHub's machines): the text does not shrink by quite the measure of its size.
const WHOLE = '.kt-pr-hero{letter-spacing:calc(round(nearest,.6em,1px) - .6em - 2px) !important} .kt-pr-hero .u{letter-spacing:calc(round(nearest,.6em,1px) - .6em) !important}';
for (const width of [320, 375, 402, 440]) serial('M: and with letters of whole pixels: ' + width, () => using({ page: { viewport: { width, height: 874 }, hasTouch: true, isMobile: true }, seed: plan([lift('Weighted Plank', 3, 45, 47.5, { isMain: true })], { seed: { kt_theme: 'dark', kt_sessions: J([session(-7, { 'Weighted Plank': [[45, 45]] })]) } }) }, async (app, p) => {
  await p.addStyleTag({ content: WHOLE }); await app.start(); await app.log(1);
  const got = await p.evaluate(() => { const h = document.querySelector('#runner-root .kt-pr-hero'), px = parseFloat(getComputedStyle(h).fontSize); return [h.scrollWidth <= h.clientWidth, px, h.scrollWidth, h.clientWidth]; });
  assert(got[0] && got[1] >= 36, 'whole, and large: ' + J(got));
}));
serial('M: COMPLETE and the records say its seconds', () => using({ seed: plan([lift('Weighted Plank', 1, 45, 50, { isMain: true })], { seed: { kt_sessions: J([session(-7, { 'Weighted Plank': [[45, 45]] })]) } }) }, async (app) => {
  await app.start(); await app.log(1); await finish(app); assert(/50 lb \u00d7 45 s/.test(await complete(app)), (await complete(app)).slice(0, 400));
}));
