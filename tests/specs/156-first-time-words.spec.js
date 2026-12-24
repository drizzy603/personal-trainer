// What a second check of the records found on 24 Dec 2026, after every count was right (6,000 random logs, 5,000 random
// steps): places whose words did not follow the counts. The card before the first set said FIRST TIME LOGGING over a
// pull-up done with the body alone every week; it never marked the first load added to one, which the finish then called a
// record; a plank's or a leg raise's first load was none at all; PR and FIRST stood on every row of a lift filed as two
// entries; and the debrief on Today kept the record of a load that had been corrected.
// FP156_PAGE=<file> runs the cases on another page text; FP156_ONLY=<regex> runs some of them.
const { serial, eq, assert, at, add, TUE, WED, wk, sess, newest, plan, store, using } = require('../lib/planned');

const BP = 'Bench Press', ROW = 'Barbell Row', PU = 'Pull Up', HLR = 'Hanging Leg Raise', FLY = 'Cable Fly', FP = 'Face Pull';
const LAST = wk(-1), BEFORE = add(LAST, -7);
const seeded = (logs, o) => plan({ seed: store(Object.assign({ kt_sessions: newest(logs) }, o || {})) });
// The runner opened on these lifts ([name, load, reps]), nothing logged yet.
const start = (p, lifts) => p.evaluate((lifts) => {
  openDeckRunner('Pull');
  runnerSession.exercises = lifts.map((l) => ({ name: l[0], sets: 3, reps: l[2] || 8, weight: l[1], rpe: 8 }));
  runnerExIdx = 0; runnerEngaged = false; paintRunner();
}, lifts);
// The workout on the page finished: {lift: [[lb, reps], ...]}.
async function finish(p, lifts) {
  await p.evaluate((lifts) => {
    openDeckRunner('Pull');
    runnerSession.exercises = Object.keys(lifts).map((n) => ({ name: n, sets: lifts[n].length, reps: lifts[n][0][1], weight: lifts[n][0][0], rpe: 8 }));
    Object.keys(lifts).forEach((n) => { runnerCompleted[n] = lifts[n].length; runnerRepsLog[n] = lifts[n].map((s) => s[1]); runnerWeightsLog[n] = lifts[n].map((s) => s[0]); runnerWeights[n] = lifts[n][0][0]; });
    window.__toasts = []; const st = window.__st = window.__st || showToast; showToast = function (m) { window.__toasts.push(m); return st.apply(this, arguments); };
    runnerFinishSession();
  }, lifts);
  await p.waitForSelector('#completeSheetOverlay');
  const said = await p.evaluate(() => { const o = document.getElementById('completeSheetOverlay'); return { toast: window.__toasts[0], rows: [...o.querySelectorAll('.kt-cmp-pr')].map((r) => [r.firstChild.textContent, r.querySelector('.kt-cmp-badge').textContent]), says: document.getElementById('kt-complete-insight').textContent }; });
  await p.evaluate(() => closeCompleteSheet());
  return said;
}

// ── The card before the first set ────────────────────────────────────────────
for (const [what, logs, lift, want] of [
  ['a pull-up done with the body alone', [[BEFORE, { [PU]: [[0, 8]] }], [LAST, { [PU]: [[0, 10], [0, 8]] }]], [PU, 0], 'LAST \u00b7 BW \u00d7 10'],
  ['one that gets its first load today', [[LAST, { [PU]: [[0, 10]] }]], [PU, 10], 'LAST \u00b7 BW \u00d7 10'],
  ['a leg raise, which takes no load', [[LAST, { [HLR]: [[0, 12]] }]], [HLR, 0], 'LAST \u00b7 12 REPS'],
  ['a loaded lift saved without its load', [[LAST, { [FLY]: [[0, 15]] }]], [FLY, 30], 'LAST \u00b7 15 REPS'],
  ['the top set of a lift logged by its bare name', [[LAST, { [ROW]: [[140, 5]] }]], [ROW + ' (Top Set)', 145], 'LAST \u00b7 140 \u00d7 5 \u21915'],
  ['its own name first, though the bare name is newer', [[BEFORE, { [ROW + ' (Top Set)']: [[150, 3]] }], [LAST, { [ROW]: [[135, 8]] }]], [ROW + ' (Top Set)', 150], 'LAST \u00b7 150 \u00d7 3'],
  ['a lift done before in another form', [[LAST, { [BP]: [[185, 5]] }]], [BP + ' (Paused)', 155], null],
  ['a log whose sets have no reps', [[LAST, { [PU]: [[0, 0]] }]], [PU, 0], 'FIRST TIME LOGGING'],
  ['a load saved with no rep done', [[LAST, { [ROW]: [[140, 0]] }]], [ROW, 140], 'FIRST TIME LOGGING'],
  ['a lift no workout holds', [[LAST, { [BP]: [[185, 5]] }]], [ROW, 135], 'FIRST TIME LOGGING'],
  ['a set that was missed', [[LAST, { [ROW]: [[185, 0], [155, 8]] }]], [ROW, 155], 'LAST \u00b7 155 \u00d7 8'],
  ['a plan that names no load', [[LAST, { [ROW]: [[145, 5]] }]], [ROW, 0], 'LAST \u00b7 145 \u00d7 5'],
  ['a pull-up without its load again', [[LAST, { [PU]: [[25, 5]] }]], [PU, 0], 'LAST \u00b7 25 \u00d7 5 \u219325'],
]) serial('A: the card over ' + what, () => using({ now: at(WED), seed: seeded(logs.map((l) => sess(l[0], 'Pull', l[1]))) }, async (app, p) => {
  await start(p, [lift, [FP, 30, 15]]);
  eq(await p.evaluate(() => { const e = document.querySelector('#runner-root .kt-r-card-last'); return e ? e.textContent.replace(/\s+/g, ' ').trim() : null; }), want, 'its first line');
  assert((await app.words('#runner-root')).includes(lift[0].toUpperCase()) || (await app.words('#runner-root')).includes(lift[0]), 'the card is this lift\u2019s');
}));

// The last time is one reading for the card before the first set, the one while logging, and the watch's mirror.
const entry = (name, sets) => ({ name, sets: sets.length, reps: sets.map((x) => x[1]), weight: Math.max(...sets.map((x) => x[0])), weightLog: sets.map((x) => x[0]), rpe: 8 });
const lines = (p, lift) => p.evaluate((lift) => {
  openDeckRunner('Pull'); runnerSession.exercises = [{ name: lift[0], sets: 3, reps: 8, weight: lift[1], rpe: 8 }]; runnerExIdx = 0; runnerEngaged = false; paintRunner();
  const a = document.querySelector('#runner-root .kt-r-card-last').textContent.replace(/\s+/g, ' ').trim();
  runnerEngaged = true; paintRunner(); const b = document.querySelector('#runner-root .kt-eng-target').textContent;
  const d = document.createElement('div'); d.innerHTML = _renderRunnerMirrorBody(runnerSession.exercises[0], 0);
  return [a, b.replace(/^.* \u00b7 LAST/, 'LAST'), d.querySelector('.kt-eng-target').textContent.replace(/^.* \u00b7 LAST/, 'LAST')];
}, lift);
for (const [what, exs, lift, want] of [
  ['a lift filed as two entries, the back-offs first', [entry(BP, [[160, 8], [160, 8]]), entry(BP, [[200, 5]])], [BP, 205], ['LAST \u00b7 200 \u00d7 5 \u21915', 'LAST 200 \u00d7 5']],
  ['a pull-up filed as body alone and loaded', [entry(PU, [[0, 12]]), entry(PU, [[25, 5]])], [PU, 25], ['LAST \u00b7 25 \u00d7 5', 'LAST 25 \u00d7 5']],
  ['its two sets by name, read by the bare one', [entry(PU + ' (Backoff)', [[10, 9]]), entry(PU + ' (Top Set)', [[25, 5]])], [PU, 25], ['LAST \u00b7 25 \u00d7 5', 'LAST 25 \u00d7 5']],
  ['an old log that keeps its sets nested', [{ name: ROW, sets: [{ reps: 8, weight: 135, rpe: 7 }, { reps: 5, weight: 185, rpe: 9 }] }], [ROW, 185], ['LAST \u00b7 185 \u00d7 5', 'LAST 185 \u00d7 5']],
]) serial('A: the last time of ' + what, () => using({ now: at(WED), seed: seeded([Object.assign(sess(LAST, 'Pull', {}), { exercises: exs })]) }, async (app, p) => {
  eq(await lines(p, lift), [want[0], want[1], want[1]], 'before the first set, while logging, on the mirror');
}));
serial('A: the evening\u2019s workout is the last one, though the watch brought the morning\u2019s after it', () => using({ now: at(WED), seed: seeded([Object.assign(sess(TUE, 'Pull', { [ROW]: [[150, 5]] }), { id: at(TUE, 19).getTime(), startedAt: at(TUE, 18).getTime() }), Object.assign(sess(TUE, 'Pull', { [ROW]: [[130, 8]] }), { id: at(TUE, 21).getTime(), wristStartedAt: at(TUE, 7).toISOString() })]) }, async (app, p) => {
  eq(await lines(p, [ROW, 150]), ['LAST \u00b7 150 \u00d7 5', 'LAST 150 \u00d7 5', 'LAST 150 \u00d7 5'], 'the evening\u2019s');
}));

// Today reads the same last time: its card and the line under its headline.
for (const [what, exs, plan, deload, want] of [
  ['a build-up', [entry(BP, [[135, 8], [155, 6], [175, 3]])], 180, false, ['drop the working set to 175 \u00d7 3.', 'Bench Press is up at 180 lb \u2014 last time hit RPE 8, so no grinding.']],
  ['back-offs filed before the top set', [entry(BP, [[160, 8], [160, 8]]), entry(BP, [[200, 5]])], 195, false, ['Target 195 lb at RPE 8', 'Bench Press at 195 lb \u2014 last time hit RPE 8, so no grinding.']],
  ['the same, in a deload week', [entry(BP, [[160, 8], [160, 8]]), entry(BP, [[200, 5]])], 120, true, ['', '(60% of your last 200)']],
]) serial('B: Today over ' + what, () => using({ now: at(WED), seed: seeded([Object.assign(sess(TUE, 'Push', {}), { exercises: exs })]) }, async (app, p) => {
  const r = await p.evaluate(([plan, deload]) => {
    if (deload) window._isDeloadWk = window.isDeloadWeek = () => true;
    const act = { type: 'lift', dayName: 'Push', exercises: [{ name: 'Bench Press', isMain: true, sets: 3, reps: 5, rpe: 8, weight: plan }] };
    window.getTodayActivity = () => act; currentTab = 'log'; logSubTab = 'workout'; render();
    return [fallbackCoachCard(act).message, document.getElementById('screen').textContent.replace(/\s+/g, ' ')];
  }, [plan, deload]);
  want.forEach((w, i) => assert(r[i].includes(w), (i ? 'the headline\u2019s line' : 'the card') + ' lacks ' + JSON.stringify(w) + ': ' + (i ? (r[i].match(/.{0,60}Bench Press.{0,160}/) || [r[i].slice(0, 300)])[0] : r[i])));
}));

// ── The card's record mark ───────────────────────────────────────────────────
// Sets logged on the card, one after the other: what the card says of the last one, and which rows are gold.
const log = (p, name, loads) => p.evaluate(async ([name, loads]) => {
  const out = [];
  for (const w of loads) { runnerWeights[name] = w; runnerReps[name] = 5; runnerCompleteSet();
    const e = document.querySelector('#runner-root .kt-pr-eyebrow'); out.push(e ? e.textContent.replace(/^\u25c6 /, '') : '');
    if (runnerResting) runnerSkipRest(); }
  return [out, (runnerWeightsLog[name] || []).map((w, i) => _setRecord(name, i) != null)];
}, [name, loads]);
serial('B: the first load added to a pull-up is marked as the record the finish calls it', () => using({ now: at(WED), seed: seeded([sess(LAST, 'Pull', { [PU]: [[0, 10]] })]) }, async (app, p) => {
  await start(p, [[PU, 10], [FP, 30, 15]]);
  eq(await log(p, PU, [0, 10, 10]), [['', 'NEW RECORD \u00b7 BEST WAS BW', ''], [false, true, false]], 'body alone, +10, +10 again');
  eq(await p.$$eval('#runner-root .kt-lr', (a) => a.map((e) => e.classList.contains('gold'))), [false, true, false], 'the gold row');
  // corrected to the body alone, the mark goes; put back, it is there again
  const fix = (w) => p.evaluate((w) => { runnerStartEditSet(1); document.getElementById('kt-edit-w').value = w; runnerSaveEditSet(); return runnerWeightsLog['Pull Up'].map((x, i) => _setRecord('Pull Up', i) != null); }, w);
  eq(await fix(0), [false, false, true], 'the third set is the first with a load now');
  eq(await fix(10), [false, true, false], 'and back');
  await p.evaluate(() => { runnerSession.exercises.length = 1; window.__toasts = []; const st = showToast; showToast = function (m) { window.__toasts.push(m); return st.apply(this, arguments); }; runnerFinishSession(); });
  eq(await p.evaluate(() => window.__toasts[0]), 'PR \u00b7 Pull Up +10 lb', 'the finish says the same');
}));
serial('C: a second load is judged against the first, in lb and in kg', () => using({ now: at(WED), seed: seeded([sess(BEFORE, 'Pull', { [PU]: [[0, 10]] }), sess(LAST, 'Pull', { [PU]: [[10, 6]] }, { prs: [PU] })]) }, async (app, p) => {
  await start(p, [[PU, 10], [FP, 30, 15]]);
  eq(await log(p, PU, [10, 15]), [['', 'NEW RECORD \u00b7 BEST WAS +10 LB'], [false, true]], 'the same load, then more');
}));
// One lift on two cards: what each set logged is called, and which rows are gold in the end.
for (const [what, cards, sets, said, gold, prs] of [
  ['the back-off after a heavier top set', [' (Top Set)', ' (Backoff)'], [[0, 200], [1, 190], [1, 190]], ['NEW RECORD \u00b7 BEST WAS 185 LB', '', ''], [[true], [false, false]], 1],
  ['the top set after its back-off', [' (Backoff)', ' (Top Set)'], [[0, 190], [1, 200]], ['NEW RECORD \u00b7 BEST WAS 185 LB', 'NEW RECORD \u00b7 BEST WAS 190 LB'], [[false], [true]], 1],
  ['the same load on both', [' (Top Set)', ' (Backoff)'], [[0, 200], [1, 200]], ['NEW RECORD \u00b7 BEST WAS 185 LB', ''], [[true], [false]], 1],
]) serial('C: ' + what + ' is judged as one lift', () => using({ now: at(WED), seed: seeded([sess(LAST, 'Push', { [BP]: [[185, 5]] }, { prs: [BP] })]) }, async (app, p) => {
  const r = await p.evaluate(async ([cards, sets]) => {
    openDeckRunner('Pull'); const names = cards.map((c) => 'Bench Press' + c), said = [];
    runnerSession.exercises = names.map((n) => ({ name: n, sets: 3, reps: 5, weight: 200, rpe: 8 }));
    for (const [c, w] of sets) { runnerGoTo(c); runnerEngaged = true; runnerWeights[names[c]] = w; runnerReps[names[c]] = 5; runnerCompleteSet(); const e = document.querySelector('#runner-root .kt-pr-eyebrow'); said.push(e ? e.textContent.replace(/^\u25c6 /, '') : ''); if (runnerResting) runnerSkipRest(); }
    const gold = names.map((n) => runnerWeightsLog[n].map((w, i) => _setRecord(n, i) != null));
    runnerFinishSession(); return [said, gold, _recNames(getSessions()[0]).length];
  }, [cards, sets]);
  eq(r, [said, gold, prs], 'said, the gold rows, the records filed');
}));
for (const [what, name, logs] of [['a lift never done', PU, []], ['a loaded lift saved without its load', FLY, [sess(LAST, 'Pull', { [FLY]: [[0, 15]] })]], ['a loaded lift\u2019s first log', ROW, []]])
  serial('D: no mark for ' + what, () => using({ now: at(WED), seed: seeded(logs) }, async (app, p) => {
    await start(p, [[name, 10], [FP, 30, 15]]);
    eq(await log(p, name, [10, 20]), [['', ''], [false, false]], 'two loads, no best to beat');
  }));

// ── A lift that takes no load gets one ───────────────────────────────────────
for (const [name, set] of [[HLR, '10 lb \u00d7 10'], ['Plank', '10 lb \u00d7 10'], ['Walking Lunge (Top Set)', '+10 lb \u00d7 10'], ['Sit Up', '+10 lb \u00d7 10'], ['Decline Sit Up', '10 lb \u00d7 10'], ['Back Extension', '10 lb \u00d7 10'], ['Ring Row', '10 lb \u00d7 10']])
  serial('E: the first load on ' + name + ' is a record, and its list opens with the body', () => using({ now: at(WED), seed: seeded([sess(BEFORE, 'Pull', { [name]: [[0, 12]] }), sess(LAST, 'Pull', { [name]: [[0, 12]] })]) }, async (app, p) => {
    const f = await finish(p, { [name]: [[10, 10]] });
    eq([f.toast, f.rows], ['PR \u00b7 ' + name + ' ' + set.replace(/ \u00d7.*/, ''), [[name + set, 'PR']]], 'the finish');
    eq(await p.evaluate((n) => [_prCount(), _prChain(n).map((e) => [e.w, e.first])], name), [1, [[0, true], [10, false]]], 'one PR on file');
    await p.evaluate((n) => openPRHistory(n), name);
    const t = await app.words('#prHistOverlay');
    assert(/1 record since/.test(t) && t.includes('CURRENT RECORD') && t.includes(set) && /BW \u00d7 12/.test(t) && !/First load saved/.test(t), 'its list: ' + t);
  }));
serial('F: a set name changes nothing about what a lift moves', () => using({ now: at(WED), seed: seeded([sess(TUE, 'Pull', { 'Walking Lunge (Heavy)': [[0, 10]], 'Walking Lunge': [[0, 10]] })], { kt_bw: [{ id: 1, date: LAST, weight: 200 }] }) }, async (app, p) => {
  eq(await p.evaluate(() => getSessions()[0].exercises.map((e) => calcVolume([e], getSessions()[0].date))), [2000, 2000], 'the body counts in both');
  eq(await p.evaluate((n) => ['Bench Press (Heavy)', n, n + ' (Heavy)', 'Cable Fly (Light)'].map((x) => [_isBodyweightLift(x), _noLoadLift(x)]), HLR), [[false, false], [false, true], [false, true], [false, false]], 'no other lift changes');
  eq(await p.evaluate(() => ['Russian Twist', 'Standing Calf Raise', 'Step Up', 'Decline DB Press', 'Box Squat', 'Trap Bar Deadlift'].filter((n) => _noLoadLift(n))), [], 'a lift with something to load keeps its silence');
  // a lift of the owner's own by that very name does not hide the library's
  await p.evaluate(() => saveCustomExercise({ name: 'Walking Lunge (Heavy)', cat: 'Legs', muscles: '', equip: 'Not specified', custom: true }));
  eq(await p.evaluate(() => getSessions()[0].exercises.map((e) => calcVolume([e], getSessions()[0].date))), [2000, 2000], 'typed into the picker as new');
}));
serial('F: a lift of the owner\u2019s own counts by what its list says of it, at once', () => using({ now: at(WED), seed: seeded([sess(LAST, 'Pull', { 'Wall Sit': [[0, 45]] }), sess(TUE, 'Pull', { 'Wall Sit': [[25, 40]] })], { kt_custom_ex: [{ name: 'Wall Sit', cat: 'Legs', muscles: '', equip: 'None', custom: true }] }) }, async (app, p) => {
  eq(await p.evaluate(() => { const a = _prCount(); deleteCustomExercise('Wall Sit'); const b = _prCount(); saveCustomExercise({ name: 'Wall Sit', cat: 'Legs', muscles: '', equip: 'None', custom: true }); return [a, b, _prCount()]; }), [1, 0, 1], 'with it, without it, with it again');
}));

// ── One lift filed as two entries ────────────────────────────────────────────
const doubled = () => Object.assign(sess(TUE, 'Push', {}), { exercises: [entry(BP, [[160, 8], [160, 8]]), entry(BP, [[200, 5]]), entry('Dips', [[0, 12]]), entry('Dips', [[20, 8]])], prs: [BP, 'Dips'] });
serial('G: PR stands on the entry with the record, FIRST once', () => using({ now: at(WED), seed: seeded([sess(LAST, 'Push', { [BP]: [[185, 5]] }, { prs: [BP] }), doubled()]) }, async (app, p) => {
  await app.tab('progress'); await p.evaluate((d) => openCalDay(d), TUE);
  eq(await p.$$eval('#calDayOverlay .hist-ex-name', (a) => a.map((e) => e.textContent.replace(/\s+/g, ' ').trim())), [BP, BP + ' PR', 'Dips', 'Dips FIRST'], 'the day\u2019s sheet');
  const m = await p.evaluate(() => { const m = _shareCardModel(getSessions()[0]); return [m.rows.map((r) => [r.name, r.pr, r.delta]), m.records.length, m.firsts]; });
  eq(m, [[[BP, false, ''], [BP, true, '+15 lb'], ['Dips', false, ''], ['Dips', false, 'first time']], 1, 1], 'the share image');
}));
serial('G: with no load it is the entry with the most reps, never one that was not done', () => using({ now: at(WED), seed: seeded([Object.assign(sess(TUE, 'Pull', {}), { exercises: [entry('Plank', [[0, 0]]), entry('Plank', [[0, 40]]), entry(PU, [[0, 5]]), entry(PU, [[0, 12]])] })]) }, async (app, p) => {
  await app.tab('progress'); await p.evaluate((d) => openCalDay(d), TUE);
  eq(await p.$$eval('#calDayOverlay .hist-ex-name', (a) => a.map((e) => e.textContent.replace(/\s+/g, ' ').trim())), ['Plank', 'Plank FIRST', PU, PU + ' FIRST'], 'the day\u2019s sheet');
  eq(await p.evaluate(() => _shareCardModel(getSessions()[0]).rows.map((r) => r.delta)), ['', 'first time', '', 'first time'], 'the share image');
}));
serial('H: a first time is named for its heaviest entry, the one to beat', () => using({ now: at(WED), seed: seeded([]) }, async (app, p) => {
  const f = await finish(p, { [BP + ' (Backoff)']: [[155, 8]], [BP + ' (Top Set)']: [[200, 5]] });
  eq([f.toast, f.rows, f.says], ['First time \u00b7 Bench Press (Top Set) 200 lb', [['Bench Press (Top Set)200 lb \u00d7 5', 'FIRST']], 'First time on Bench Press (Top Set): that is the one to beat.'], 'the finish');
}));

// ── The share image looks back as the ledger does ────────────────────────────
serial('I: a log without reps is no last time', () => using({ now: at(WED), seed: seeded([sess(LAST, 'Pull', { Plank: [[0, 0]], [ROW]: [[100, 8]] }), sess(TUE, 'Pull', { Plank: [[0, 40]], [ROW]: [[100, 8]] })]) }, async (app, p) => {
  eq(await p.evaluate(() => { const m = _shareCardModel(getSessions()[0]); return [m.firsts, m.rows.map((r) => r.delta)]; }), [1, ['first time', 'same as last']], 'the plank');
}));
for (const [what, was, is, want] of [
  ['against the best of last time\u2019s two entries', [entry(BP, [[160, 8], [160, 8]]), entry(BP, [[200, 5]])], [entry(BP, [[205, 5]])], [['+5 lb'], ['+5 lb']]],
  ['against a log that never kept its set count', [{ name: ROW, reps: [8, 8], weight: 140 }], [entry(ROW, [[145, 8]])], [['+5 lb'], ['+5 lb']]],
  ['is said once, on the row of the best set', [entry(BP, [[200, 5]]), entry(BP, [[160, 8], [160, 8]])], [entry(BP, [[205, 5]]), entry(BP, [[160, 8], [160, 8]])], [['+5 lb'], ['+5 lb', '']]],
  ['of a plank\u2019s first load', [entry('Plank', [[0, 40]])], [entry('Plank', [[25, 40]])], [['+25 lb'], ['+25 lb']]],
]) serial('I: the change ' + what, () => using({ now: at(WED), seed: seeded([Object.assign(sess(LAST, 'Pull', {}), { exercises: was }), Object.assign(sess(TUE, 'Pull', {}), { exercises: is })]) }, async (app, p) => {
  eq(await p.evaluate(() => { const m = _shareCardModel(getSessions()[0]); return [m.records.map((r) => r.gain), m.rows.map((r) => r.delta)]; }), want, 'the record\u2019s gain and the row beside it');
}));
serial('J: two workouts of one day stand in the order they were done, not filed', () => using({ now: at(WED, 20), seed: seeded([sess(LAST, 'Pull', { [ROW]: [[140, 8]] }, { prs: [ROW] })]) }, async (app, p) => {
  await p.evaluate(([morning, evening]) => {   // the evening's filed first, the morning's came from the watch at night
    const e = (n, w, r) => ({ name: n, sets: 1, reps: [r], weight: w, weightLog: [w], rpe: 8 }), d = todayISO();
    lsSet('kt_sessions', [{ id: evening + 7200000, date: d, type: 'Pull', week: 5, wristStartedAt: new Date(morning).toISOString(), exercises: [e('Barbell Row', 145, 8), e('Face Pull', 30, 15)], prs: ['Barbell Row'] },
      { id: evening + 3000000, date: d, type: 'Pull', week: 5, startedAt: evening, exercises: [e('Barbell Row', 150, 8), e('Face Pull', 35, 15)], prs: ['Barbell Row'] }].concat(getSessions()));
    recomputePRs();
  }, [at(WED, 7).getTime(), at(WED, 18).getTime()]);
  const r = await p.evaluate(() => getSessions().slice(0, 2).map((s) => { const m = _shareCardModel(s); return [!!s.wristStartedAt, m.records.map((x) => x.gain), m.rows.map((x) => x.delta), m.vsLast]; }).sort((a, b) => b[0] - a[0]));
  eq(r, [[true, ['+5 lb'], ['+5 lb', 'first time'], 44], [false, ['+5 lb', '+5 lb'], ['+5 lb', '+5 lb'], 7]], 'the morning against last week, the evening against the morning');
}));

// ── The debrief on Today follows the workout ─────────────────────────────────
const hist = () => [sess(BEFORE, 'Pull', { [ROW]: [[140, 8]] }, { prs: [ROW] }), sess(LAST, 'Pull', { [ROW]: [[145, 8]] }, { prs: [ROW] })];
const card = (p) => p.evaluate(() => { const d = document.createElement('div'); d.innerHTML = _renderDebriefCard(); const t = d.querySelector('.kt-resume-ttl'); return t ? t.textContent : ''; });
const correct = (p, w, name) => p.evaluate(([w, name]) => { openSessionEditor(getSessions()[0].id); if (w != null) document.getElementById('se_0_0_w').value = w; if (name) document.getElementById('se_0_name').value = name; saveSessionEdit(); }, [w, name]);
serial('K: a load corrected takes its record out of the debrief', () => using({ now: at(WED), seed: seeded(hist()) }, async (app, p) => {
  await finish(p, { [ROW]: [[1550, 8]] });
  eq(await card(p), 'A record on Barbell Row. Keep the next session honest \u2014 recovery is where it lands.', 'as finished');
  await correct(p, 145);
  eq(await card(p), 'Steady session. Same loads next time, one more rep on the last set.', 'corrected to 145, last week\u2019s load');
  await correct(p, 150);
  assert(/^A record on Barbell Row\./.test(await card(p)), 'corrected to 150: a record again');
}));
serial('K: moved to another day, it is no debrief of today', () => using({ now: at(WED), seed: seeded(hist()) }, async (app, p) => {
  await finish(p, { [ROW]: [[155, 8]] });
  const id = await p.evaluate(() => getSessions()[0].id), move = (to, from) => p.evaluate(([id, to, from]) => moveSession(id, to, from), [id, to, from]);
  await move(add(LAST, 3), WED); eq(await card(p), '', 'moved to last week');
  await move(WED, add(LAST, 3)); assert(/^A record on Barbell Row\./.test(await card(p)), 'and back: ' + await card(p));
}));
serial('L: a first time renamed to a lift on file is no first time', () => using({ now: at(WED), seed: seeded(hist()) }, async (app, p) => {
  await finish(p, { 'Bent Over Row': [[150, 8]] });
  eq(await card(p), 'First time on Bent Over Row: that is the one to beat.', 'as finished');
  await correct(p, null, ROW);
  assert(/^A record on Barbell Row\./.test(await card(p)), 'renamed: ' + await card(p));
}));
serial('M: the watch\u2019s heavier set, come later, is in it', () => using({ native: true, now: at(WED), seed: seeded(hist()) }, async (app, p) => {
  await finish(p, { [ROW]: [[145, 8]] });
  assert(!/record/i.test(await card(p)), 'no record on the phone: ' + await card(p));
  await p.evaluate(() => { const all = getSessions(), s = all[0]; _mergeWristExercises(s, [{ name: 'Barbell Row', sets: 2, reps: [8, 6], weight: 155, weightLog: [145, 155], rpe: 8 }]); lsSet('kt_sessions', all); recomputePRs(); });
  assert(/^A record on Barbell Row\./.test(await card(p)), 'merged: ' + await card(p));
}));
serial('N: the Coach\u2019s own words go when what they speak of is no longer so, and stay when it is', () => using({ now: at(WED), seed: seeded(hist(), { kt_apikey: 'sk-ant-test' }), init: 'window.__reply="That row was a big one.";(function(){var f=window.fetch;window.fetch=function(u,o){return /api\\.anthropic\\.com/.test(String(u))?Promise.resolve(new Response(JSON.stringify({content:[{type:"text",text:window.__reply}],stop_reason:"end_turn",usage:{}}),{status:200,headers:{"content-type":"application/json"}})):f.apply(this,arguments);};})();' }, async (app, p) => {
  await finish(p, { [ROW]: [[155, 8]] });
  await p.waitForFunction(() => { const d = lsGet('kt_debrief'); return d && d.text === window.__reply; });
  eq(await card(p), 'That row was a big one.', 'as it came');
  await correct(p, 152.5);
  eq(await card(p), 'That row was a big one.', 'still a record: its words stand');
  await p.evaluate(() => { const all = getSessions(), s = all[0]; _mergeWristExercises(s, [{ name: 'Face Pull', sets: 1, reps: [15], weight: 30, weightLog: [30], rpe: 8 }]); lsSet('kt_sessions', all); recomputePRs(); });
  eq(await p.evaluate(() => _firstsOf(getSessions()[0]).length), 1, 'the watch brought a first time');
  eq(await card(p), 'That row was a big one.', 'nothing it spoke of is lost');
  await correct(p, 145);
  eq(await card(p), '', 'no record any more: the card goes');
}));
