// What a press on the programme's native screen does (build 69, web 20261229-10): saved, swapped, added, moved, taken off and put back, from
// the week it was pressed in on; each with its words, its Undo to the byte and what it refuses. The rules are the engine's own (specs 88,
// 103, 164, 167): here is that a press reaches them as the web's sheet does, and no week before it and no other day with it.
const { serial, J, eq, day, lift, plan, session, using } = require('../lib/workout')('171');
const { assert } = require('../lib/harness');

const light = (w) => w % 4 === 0;
const PUSH = (w) => [lift('Bench Press', light(w) ? 2 : 4, w < 9 ? 6 : 4, light(w) ? 130 : 170 + w * 5, { isMain: true }), lift('Overhead Press', 3, 10, light(w) ? 70 : 95), lift('Cable Fly', 3, 10, 30, { ss: true }), lift('Triceps Pushdown', 3, 10, 50)];
const LOG = () => session(-1, { 'Bench Press': [[185, 6], [185, 5]], 'Arnold Press': [[35, 10]] });
const seed = (o) => plan(PUSH, Object.assign({ week: 3, seed: { kt_sessions: J([LOG()]), kt_weights: J({ 'Bench Press': 185, 'Arnold Press': 35 }) }, edit: (r) => { r.startedAt = 0; r.weekPlan = ['Push', 'Pull', 'Rest', 'Push', 'Rest', 'Arms', 'Rest']; r.weeks.forEach((w, i) => { delete w.weekPlan; w.pull = [lift('Barbell Row', 4, 6, 135, { isMain: true }), lift('Barbell Curl', 3, 10, 50)]; w.arms = []; w.legs = []; w.bName = light(i + 1) ? 'Deload' : 'BASE'; }); } }, o || {}));
const KEYS = ['kt_routine', 'kt_sessions', 'kt_weights', 'kt_prs', 'kt_custom_ex'];
const raw = (p) => p.evaluate((K) => K.map((k) => localStorage.getItem(k)), KEYS);
const press = (p, id, v, f) => p.evaluate(([id, v, f]) => _pgDo(id, v, f), [id, v, f || null]);
const toast = (p) => p.evaluate(() => { const t = document.getElementById('toast'); return t.classList.contains('show') ? t.textContent.replace(/Undo$/, '') : ''; });
const quiet = (p) => p.evaluate(() => { const t = document.getElementById('toast'); t.classList.remove('show'); t.textContent = ''; });
const undo = (p) => p.click('#toast .kt-toast-undo');
// The lifts of a day in some weeks, with a star on the main one: "3: Bench Press* 185x4x6, …"
const has = (p, slot, ...weeks) => p.evaluate(([k, W]) => W.map((w) => w + ': ' + (getCustomRoutine().weeks[w - 1][k] || []).map((r) => r.name + (r.isMain ? '*' : '') + ' ' + r.weight + 'x' + r.sets + 'x' + r.reps).join(', ')), [slot.toLowerCase(), weeks]);
const names = async (p, slot, w) => (await has(p, slot, w))[0].replace(/^\d+: /, '').split(', ').map((x) => x.replace(/\*? [\d.]+x\S+$/, '')).join(', ');
// One press: what it answers, what it says, what stands then; after its Undo all is as it was, to the byte.
async function one(p, id, v, f, says, then) {
  const was = await raw(p); await quiet(p); eq(await press(p, id, v, f), { ok: true }, id); eq(await toast(p), says, id + ' says'); if (then) await then(); await undo(p); eq(await raw(p), was, id + ' undone, to the byte');
}

serial('A: Save does what the web sheet does, from this week or from a later one', () => using({ seed: seed() }, async (app, p) => {
  const web = (f) => p.evaluate((f) => { openRoutines(); _rtOpenEdit('Push', 'Bench Press'); Object.assign(_rtEdit, f); _rtSave(); closeRoutines(); const r = localStorage.getItem('kt_routine'); _toastUndo(); return r; }, f);
  for (const [f, e] of [[{ load: '195' }, { w: 195 }], [{ sets: '5', count: '5' }, { sets: 5, reps: 5 }], [{ load: '195', 'for': 'only' }, { w: 195, scope: 'only' }], [{ count: '5', same: 'every' }, { reps: 5, every: true }], [{ effort: '7' }, { rpe: 7 }], [{ swap: 'Arnold Press' }, { swapTo: 'Arnold Press' }]]) {
    const want = await web(e), was = await raw(p); eq(await press(p, 'save:3/Push/Bench Press', null, f), { ok: true }, J(f)); assert((await raw(p))[0] === want, J(f) + ' is not what the sheet writes'); assert(want !== was[0], 'something was written'); await undo(p); eq(await raw(p), was, 'and back');
  }
  await one(p, 'save:3/Push/Bench Press', null, { load: '195' }, 'Bench Press: 195 lb from week 3 on, up to 235 lb by week 11', async () => eq(await has(p, 'Push', 2, 3, 5), ['2: Bench Press* 180x4x6, Overhead Press 95x3x10, Cable Fly 30x3x10, Triceps Pushdown 50x3x10', '3: Bench Press* 195x4x6, Overhead Press 95x3x10, Cable Fly 30x3x10, Triceps Pushdown 50x3x10', '5: Bench Press* 205x4x6, Overhead Press 95x3x10, Cable Fly 30x3x10, Triceps Pushdown 50x3x10'], 'filed'));
  await one(p, 'save:6/Push/Bench Press', null, { load: '210' }, 'Bench Press: 210 lb from week 6 on, up to 235 lb by week 11', async () => eq((await has(p, 'Push', 5, 6)).map((x) => x.split(',')[0]), ['5: Bench Press* 195x4x6', '6: Bench Press* 210x4x6'], 'from a later week'));
  await one(p, 'save:3/Push/Bench Press', null, { sets: '5', count: '5' }, 'Bench Press: 5 sets of 5 from week 3 on'); await one(p, 'save:3/Push/Overhead Press', null, { swap: 'Arnold Press' }, 'Arnold Press instead of Overhead Press from week 3 on, with 3 sets of 10 at 35 lb', async () => eq(await names(p, 'Push', 7), 'Bench Press, Arnold Press, Cable Fly, Triceps Pushdown', 'in its place')); await one(p, 'save:3/Push/Overhead Press', null, { swap: 'Arnold Press', load: '0' }, 'Arnold Press instead of Overhead Press from week 3 on, with 3 sets of 10 at a weight you choose as you train', async () => eq(await p.evaluate(() => [3, 4, 12].map((w) => getCustomRoutine().weeks[w - 1].push[1].weight)), [0, 0, 0], 'no weight in any week, though it was done with 35'));
  await quiet(p); eq([await press(p, 'save:3/Push/Bench Press', null, {}), await press(p, 'save:3/Push/Bench Press', null, { load: '185', sets: '4' }), await toast(p)], [{ ok: true }, { ok: true }, ''], 'nothing changed: nothing said');
}));

serial('B: added, taken off, put back; the main lift, the order, the coach\u2019s', () => using({ seed: seed() }, async (app, p) => {
  await one(p, 'add:3/Push', 'Arnold Press', null, 'Arnold Press added to Push from week 3 on', async () => eq(await has(p, 'Push', 2, 3, 4), ['2: Bench Press* 180x4x6, Overhead Press 95x3x10, Cable Fly 30x3x10, Triceps Pushdown 50x3x10', '3: Bench Press* 185x4x6, Overhead Press 95x3x10, Cable Fly 30x3x10, Triceps Pushdown 50x3x10, Arnold Press 35x3x10', '4: Bench Press* 130x2x6, Overhead Press 70x3x10, Cable Fly 30x3x10, Triceps Pushdown 50x3x10, Arnold Press 35x3x10'], 'at the weight it was done with, and in a lighter week as the day\u2019s cable work goes: the same'));
  const start = (await raw(p))[0]; await press(p, 'add:7/Push', 'Face Pull'); await one(p, 'add:3/Push', 'Arnold Press', null, 'Arnold Press added to Push from week 3 on', async () => eq(await names(p, 'Push', 7), 'Bench Press, Overhead Press, Cable Fly, Triceps Pushdown, Arnold Press, Face Pull', 'behind the lift it was put behind, in a longer week too')); await press(p, 'off:7/Push/Face Pull'); eq((await raw(p))[0], start, 'and as it was');
  await one(p, 'off:5/Push/Overhead Press', null, null, 'Overhead Press taken off Push from week 5 on', async () => { eq([await names(p, 'Push', 4), await names(p, 'Push', 5)], ['Bench Press, Overhead Press, Cable Fly, Triceps Pushdown', 'Bench Press, Cable Fly, Triceps Pushdown'], 'gone from there on'); });
  await one(p, 'main:3/Push/Overhead Press', null, null, 'Overhead Press is the main lift from week 3 on', async () => eq((await has(p, 'Push', 3))[0].match(/[A-Z][a-z A-Z]+\*/g), ['Overhead Press*'], 'one main lift')); await quiet(p); eq([await press(p, 'main:3/Push/Bench Press'), await toast(p)], [{ ok: true }, ''], 'it is that already');
  await one(p, 'place:3/Push/Overhead Press', '0', null, 'Overhead Press moved up from week 3 on', async () => eq(await names(p, 'Push', 3), 'Overhead Press, Bench Press, Cable Fly, Triceps Pushdown', 'first')); await one(p, 'place:3/Push/Bench Press', '9', null, 'Bench Press moved down from week 3 on', async () => eq(await names(p, 'Push', 3), 'Overhead Press, Cable Fly, Triceps Pushdown, Bench Press', 'last, behind the two')); eq(await press(p, 'place:3/Push/Overhead Press', '1'), { ok: true }, 'where it is');
  // what was changed, and the ways back
  await press(p, 'off:3/Pull/Barbell Row'); await press(p, 'off:3/Pull/Barbell Curl'); await one(p, 'back:3/Pull/Barbell Curl', null, null, 'Barbell Curl is back on Pull from week 3 on', async () => eq(await names(p, 'Pull', 3), 'Barbell Curl', 'the one that was asked for')); await press(p, 'back:3/Pull/Barbell Row'); await press(p, 'place:3/Push/Bench Press', '1'); await press(p, 'save:3/Push/Overhead Press', null, { load: '100', climb: 'hold' }); await press(p, 'save:3/Push/Cable Fly', null, { swap: 'Pec Deck' });
  await one(p, 'back:3/Pull/Barbell Curl', null, null, 'Barbell Curl is back on Pull from week 3 on', async () => eq(await names(p, 'Pull', 3), 'Barbell Row, Barbell Curl', 'there')); await one(p, 'order:3/Push', null, null, 'Push is in the coach\u2019s order again from week 3 on', async () => eq(await names(p, 'Push', 3), 'Bench Press, Overhead Press, Pec Deck, Triceps Pushdown', 'and changed as it is'));
  await one(p, 'coach:3/Push/Overhead Press', null, null, 'Overhead Press is as the coach had it from week 3 on', async () => eq((await has(p, 'Push', 3))[0].includes('Overhead Press 95x3x10'), true, '95 lb')); await one(p, 'coach:3/Push/Pec Deck', null, null, 'Cable Fly is back on Push from week 3 on', async () => eq(await names(p, 'Push', 3), 'Overhead Press, Bench Press, Cable Fly, Triceps Pushdown', 'in its place'));
  await quiet(p); eq(await press(p, 'reset:3/Push'), { ok: true }, 'asked first'); const was = await raw(p); eq([await p.evaluate(() => [...document.querySelectorAll('.kt-close-sheet-ttl,.kt-close-sheet-sub')].map((e) => e.textContent)), await toast(p)], [['Back to the coach\u2019s Push?', 'Your changes to Push from week 3 on go. You can undo it right after.'], ''], 'the question');
  eq(await p.evaluate(() => { const b = lsGet('kt_routine_backup'); delete b._w; delete b._clock; return [JSON.stringify(b), localStorage.getItem('kt_routine_backup_scope')]; }), [start, 'routines'], 'one visit is one step for Restore previous programme');
  await p.click('.kt-close-sheet-btn[id]'); eq([await toast(p), await names(p, 'Push', 3)], ['Push is the coach\u2019s again from week 3 on', 'Bench Press, Overhead Press, Cable Fly, Triceps Pushdown'], 'all of it back'); await undo(p); eq(await raw(p), was, 'and undone');
}));

// "From week 3 on" is said where a later week changes with it.
serial('B: a press that reaches this week alone says so', () => using({ seed: seed() }, async (app, p) => {
  await p.evaluate(() => { const cr = getCustomRoutine(); cr.weeks[2].push.push({ name: 'Dips', sets: 3, reps: 10, weight: 0, rpe: 8 }); cr.weeks[2].pull.shift(); setCustomRoutine(cr); });
  await one(p, 'off:3/Push/Dips', null, null, 'Dips taken off Push in week 3 alone'); await one(p, 'main:3/Push/Dips', null, null, 'Dips is the main lift in week 3 alone'); await one(p, 'place:3/Push/Dips', '0', null, 'Dips moved up in week 3 alone');
  await one(p, 'add:3/Pull', 'Barbell Row', null, 'Barbell Row added to Pull in week 3 alone', async () => eq([await names(p, 'Pull', 3), await names(p, 'Pull', 5)], ['Barbell Curl, Barbell Row', 'Barbell Row, Barbell Curl'], 'the later weeks have it, and keep it where it stood'));
  await press(p, 'off:3/Push/Dips'); await one(p, 'back:3/Push/Dips', null, null, 'Dips is back on Push in week 3 alone'); await one(p, 'off:3/Push/Cable Fly', null, null, 'Cable Fly taken off Push from week 3 on');
}));

// The weight in the sheet is the heaviest set's, of an exercise put in for one whose sets climb as well (web 20261229-17).
serial('B: the weight of sets that climb is the heaviest one\u2019s, typed, kept and offered', () => using({ seed: seed() }, async (app, p) => {
  await p.evaluate(() => { const cr = getCustomRoutine(); cr.weeks.forEach((w) => { if (!_isDeloadWk(w)) Object.assign(w.push[0], { sets: 3, reps: [8, 6, 4], weight: 135, weights: [135, 185, 225] }); }); setCustomRoutine(cr); });
  const L = (f) => p.evaluate((f) => { const l = _pgLift('3/Push/Bench Press', f); return [l.load.text, l.say || '']; }, f);
  eq(await L(), ['225', ''], 'as it is'); eq(await L({ load: '225' }), ['225', ''], 'the same again is no change');
  eq(await L({ load: '235', climb: 'hold' }), ['235', '3 sets: 8, 6, 4 at 140 to 235 lb from week 3 on.'], 'typed, and not called rounded');
  eq(await L({ load: '236', climb: 'hold' }), ['236', '3 sets: 8, 6, 4 at 140 to 235 lb (rounded) from week 3 on.'], 'typed between two plates');
  eq((await L({ load: '226' }))[1], '226 lb rounds to 225 lb, as it is now.', 'typed a pound over what it is');
  eq((await L({ swap: 'Arnold Press' }))[0], '35', 'another one in its place, at the weight it was done with');
}));

// What the sheet promises is what is stored, also where another exercise of the day stands in two rows.
serial('B: a weight beside an exercise that stands twice climbs as the sheet says', () => using({ seed: seed() }, async (app, p) => {
  await p.evaluate(() => { const cr = getCustomRoutine(), l = (name, sets, reps, weight) => ({ name, sets, reps, weight, rpe: 8 }); cr.weeks.forEach((w, i) => { w.pull = [l('Barbell Row', 1, 5, 200), l('Barbell Row', 3, 8, 150 + 2.5 * (i + 1)), l('Face Pull', 3, 12, 30), l('Lateral Raise', 3, 12, i > 9 ? 25 : i > 4 ? 22.5 : 20)]; }); setCustomRoutine(cr); });
  eq(await p.evaluate(() => _pgLift('3/Pull/Face Pull', { load: '35' }).say), '35 lb from week 3 on, up to 40 lb by week 11.', 'said'); await one(p, 'save:3/Pull/Face Pull', null, { load: '35' }, 'Face Pull: 35 lb from week 3 on, up to 40 lb by week 11', async () => eq(await p.evaluate(() => [2, 4, 6, 8, 9, 10].map((i) => getCustomRoutine().weeks[i].pull.map((r) => r.name === 'Face Pull' ? r.weight : '').join(''))), ['35', '35', '37.5', '37.5', '37.5', '40'], 'and stored: the raise climbs twice in six weeks'));
  eq(await p.evaluate(() => getCustomRoutine().weeks[2].pull.map((r) => r.name)), ['Barbell Row', 'Barbell Row', 'Face Pull', 'Lateral Raise'], 'the two rows are two still'); await press(p, 'save:3/Pull/Face Pull', null, { load: '35' }); eq(await p.evaluate(() => getCustomRoutine().weeks[2].pull.map((r) => r.name)), ['Barbell Row', 'Barbell Row', 'Face Pull', 'Lateral Raise'], 'after a press beside them too');
}));

serial('B: an empty day filled, and a name the library does not have', () => using({ seed: seed() }, async (app, p) => {
  await one(p, 'build:3/Arms', J(['Close Grip Bench Press', 'Barbell Curl', 'Hammer Curl']), null, '3 exercises on Arms from week 3 on', async () => eq(await has(p, 'Arms', 2, 3), ['2: ', '3: Close Grip Bench Press* 0x4x6, Barbell Curl 50x3x10, Hammer Curl 0x3x10'], 'with the sets and reps of that week, at weights known')); const own = () => p.evaluate(() => getCustomExercises().map((e) => e.name + ', ' + e.cat));
  eq(await own(), [], 'all of them known'); await one(p, 'add:3/Pull', 'Sandbag Heave', null, 'Sandbag Heave added to Pull from week 3 on', async () => eq(await own(), ['Sandbag Heave, Pull'], 'an exercise of their own')); await press(p, 'add:3/Pull', 'Sandbag Heave'); await press(p, 'add:3/Pull', 'dumbbell lateral raise'); eq(await own(), ['Sandbag Heave, Pull'], 'a name the library knows in other words makes none');
  await press(p, 'save:3/Push/Overhead Press', null, { swap: 'Stone Press' }); eq([await own(), await names(p, 'Push', 3)], [['Sandbag Heave, Pull', 'Stone Press, Push'], 'Bench Press, Stone Press, Cable Fly, Triceps Pushdown'], 'nor does a swap need the library');
  const LONG = 'x'.repeat(80); await one(p, 'add:3/Pull', LONG, null, LONG + ' added to Pull from week 3 on'); await one(p, 'build:3/Arms', J([LONG]), null, '1 exercise on Arms from week 3 on'); eq((await press(p, 'build:3/Arms', J(['Barbell Curl', LONG + 'x']))).error, 'bad-args', 'eighty letters are the most, among others too');
}));

// What the readers of 29 Dec 2026 found pressed and not done, or done and not said.
serial('B: the coach\u2019s main lift comes back over one the owner added', () => using({ seed: seed() }, async (app, p) => {
  await press(p, 'add:3/Push', 'Dips'); await press(p, 'main:3/Push/Dips'); eq((await has(p, 'Push', 3))[0].match(/[A-Z][a-z A-Z]+\*/g), ['Dips*'], 'Dips is the main lift'); eq((await press(p, 'coach:3/Push/Cable Fly')).error, 'stale', 'on another row there is nothing of the coach\u2019s to take');
  await one(p, 'coach:3/Push/Dips', null, null, 'Bench Press is the main lift again from week 3 on', async () => eq([(await has(p, 'Push', 3))[0].match(/[A-Z][a-z A-Z]+\*/g), await names(p, 'Push', 3)], [['Bench Press*'], 'Bench Press, Overhead Press, Cable Fly, Triceps Pushdown, Dips'], 'and Dips stays'));
}));

// Its weight is left to the owner. Added again, the first week alone had the one the app knows, unmarked: 35 lb in week 3, none in week 4, and Back to the coach's day kept it (30 Dec 2026, found at random).
serial('B: one the coach wrote without a weight comes back without one, in every week', () => using({ seed: seed() }, async (app, p) => {
  await p.evaluate(() => { const cr = getCustomRoutine(); cr.weeks.forEach((w) => { w.push[1] = { name: 'Arnold Press', sets: 3, reps: 10, weight: 0, rpe: 8 }; }); setCustomRoutine(cr); }); const arnold = () => p.evaluate(() => [3, 4, 5, 9, 12].map((w) => { const r = getCustomRoutine().weeks[w - 1].push.find((x) => x.name === 'Arnold Press'); return r && [r.weight, r.rec]; })), was = await raw(p);
  await press(p, 'off:3/Push/Arnold Press'); eq(await arnold(), Array(5).fill(null), 'off'); await press(p, 'add:3/Push', 'Arnold Press'); eq(await arnold(), Array(5).fill([0, null]), 'and back as he wrote it'); const days = (t) => JSON.parse(t).weeks.map((w) => w.push); eq(days((await raw(p))[0]), days(was[0]), 'the day as it was, in all twelve');
  await press(p, 'off:3/Pull/Face Pull'); await press(p, 'add:3/Pull', 'Arnold Press'); eq((await p.evaluate(() => [3, 5].map((w) => getCustomRoutine().weeks[w - 1].pull.find((x) => x.name === 'Arnold Press').weight))).every((x) => x >= 35), true, 'one that is new on a day has the weight known of it');
}));
serial('B: a starter plan\u2019s own numbers are the plan\u2019s, not a coach\u2019s', () => using({ seed: seed() }, async (app, p) => {
  await p.evaluate(() => { const cr = getCustomRoutine(); cr.starter = true; setCustomRoutine(cr); }); await press(p, 'save:3/Push/Overhead Press', null, { load: '100' });
  await one(p, 'coach:3/Push/Overhead Press', null, null, 'Overhead Press is as the plan had it from week 3 on', async () => eq((await has(p, 'Push', 3))[0].split(', ')[1], 'Overhead Press 95x3x10', 'its 95 lb'));
}));

const TWO = (o) => seed({ edit: (r) => { r.startedAt = 0; r.weekPlan = ['Push', 'Pull', 'Rest', 'Push', 'Rest', 'Arms', 'Rest']; r.weeks.forEach((w, i) => { delete w.weekPlan; w.pull = [lift('Barbell Curl', 3, 10, 50), lift('Barbell Row', 1, 5, 200, { isMain: true }), lift('Barbell Row', 3, 8, o ? 0 : 160), lift('Face Pull', 3, 12, 40)]; w.arms = []; w.legs = []; w.bName = light(i + 1) ? 'Deload' : 'BASE'; }); } });
serial('B: a press on an exercise that stands twice reaches both of its rows, and no week before', () => using({ seed: TWO() }, async (app, p) => {
  const pull = async (w) => (await p.evaluate((w) => getCustomRoutine().weeks[w - 1].pull.map((r) => r.name + (r.isMain ? '*' : '') + ' ' + J1(r.weights || r.weight) + ' x ' + r.sets + ' x ' + J1(r.reps)).join(', '), w)); await p.evaluate(() => { window.J1 = (x) => (Array.isArray(x) ? x.join('/') : String(x)); });
  const was = 'Barbell Curl 50 x 3 x 10, Barbell Row* 200 x 1 x 5, Barbell Row 160 x 3 x 8, Face Pull 40 x 3 x 12'; eq(await pull(3), was, 'as the coach wrote it');
  await one(p, 'off:3/Pull/Barbell Row', null, null, 'Barbell Row taken off Pull from week 3 on', async () => eq([await pull(2), await names(p, 'Pull', 3), await names(p, 'Pull', 9)], [was, 'Barbell Curl, Face Pull', 'Barbell Curl, Face Pull'], 'both'));
  await one(p, 'save:3/Pull/Barbell Row', null, { load: '205', climb: 'hold' }, 'Barbell Row: 4 sets: 5, 8, 8, 8 at 205 to 165 lb from week 3 on', async () => eq([await pull(2), await pull(3)], [was, 'Barbell Curl 50 x 3 x 10, Barbell Row* 205/165/165/165 x 4 x 5/8/8/8, Face Pull 40 x 3 x 12'], 'one row of four sets'));
  await one(p, 'place:3/Pull/Face Pull', '1', null, 'Face Pull moved up from week 3 on', async () => eq(await names(p, 'Pull', 3), 'Barbell Curl, Face Pull, Barbell Row', 'the place the iPhone shows')); await one(p, 'save:3/Pull/Barbell Row', null, { swap: 'Chest Supported Row' }, 'Chest Supported Row instead of Barbell Row from week 3 on, with 4 sets: 5, 8, 8, 8 at a weight you choose as you train', async () => eq(await names(p, 'Pull', 3), 'Barbell Curl, Chest Supported Row, Face Pull', 'in its place'));
}));
// What takes it off, makes it the main lift or gives it back writes no one row of the coach's two: they are what Restore and Reset give back.
serial('B: one that stands twice comes back in the two rows the coach wrote', () => using({ seed: TWO() }, async (app, p) => {
  const pull = async (w) => (await p.evaluate((w) => getCustomRoutine().weeks[w - 1].pull.map((r) => r.name + (r.isMain ? '*' : '') + (r.ss ? '+' : '') + ' ' + [].concat(r.weights || r.weight).join('/') + ' x ' + r.sets + ' x ' + [].concat(r.reps).join('/')).join(', '), w)), WAS = 'Barbell Curl 50 x 3 x 10, Barbell Row* 200 x 1 x 5, Barbell Row 160 x 3 x 8, Face Pull 40 x 3 x 12';
  eq([await pull(3), await pull(9)], [WAS, WAS], 'as the coach wrote it');
  await press(p, 'off:3/Pull/Barbell Row'); eq(await pull(3), 'Barbell Curl* 50 x 3 x 10, Face Pull 40 x 3 x 12', 'off'); await press(p, 'back:3/Pull/Barbell Row'); eq([await pull(3), await pull(9)], [WAS, WAS], 'put back, both of them');
  await press(p, 'main:3/Pull/Face Pull'); await press(p, 'main:3/Pull/Barbell Row'); eq([(await pull(3)).replace(/\*/g, ''), (await pull(9)).replace(/\*/g, '')], [WAS.replace('*', ''), WAS.replace('*', '')], 'the main lift again, in its two rows');
  await press(p, 'off:3/Pull/Barbell Row'); await press(p, 'reset:3/Pull'); await p.click('.kt-close-sheet-btn[id]'); eq([await pull(3), await pull(9)], [WAS, WAS], 'and the coach\u2019s day');
}));
serial('B: a weight given in a lighter week alone makes one row of two in that week alone', () => using({ seed: TWO(), }, async (app, p) => {
  const rows = (w) => p.evaluate((w) => getCustomRoutine().weeks[w - 1].pull.filter((r) => r.name === 'Barbell Row').length, w), n = await p.evaluate(() => getCustomRoutine().weeks.findIndex((w, i) => i > 2 && _isDeloadWk(w)) + 1);
  eq([await rows(n), await rows(n + 1)], [2, 2], 'two in both'); eq((await press(p, 'save:' + n + '/Pull/Barbell Row', null, { sets: '3' })).ok, true, 'one set less, in the lighter week'); eq([await rows(n), await rows(n + 1)], [1, 2], 'the week after it keeps the coach\u2019s two');
}));
// Other sets or another effort for one week alone made one row of the two in every week after it as well (30 Dec 2026).
serial('B: what is changed in one week alone leaves the two rows of the weeks after it', () => using({ seed: TWO() }, async (app, p) => {
  const rows = () => p.evaluate(() => [3, 4, 5, 9].map((w) => getCustomRoutine().weeks[w - 1].pull.filter((r) => r.name === 'Barbell Row').length));
  for (const f of [{ load: '210' }, { sets: '5' }, { effort: '9' }]) { await quiet(p); eq(await press(p, 'save:3/Pull/Barbell Row', null, Object.assign({ 'for': 'only' }, f)), { ok: true }, J(f)); eq([/ in week 3 alone$/.test(await toast(p)), await rows()], [true, [1, 2, 2, 2]], 'week 3 alone: ' + J(f)); await undo(p); }
  // where a superset keeps them two, with a weight or with none: the weeks after it to the byte, without so much as a mark
  for (const bare of [false, true]) {
    await p.evaluate((bare) => { const cr = getCustomRoutine(); cr.weeks.forEach((w) => { w.pull[2].ss = true; if (bare) w.pull[1].weight = w.pull[2].weight = 0; }); setCustomRoutine(cr); }, bare); const after = () => p.evaluate(() => JSON.stringify(getCustomRoutine().weeks.slice(3))), was = await after();
    await quiet(p); await press(p, 'save:3/Pull/Barbell Row', null, { 'for': 'only', load: '210' }); eq([await toast(p), await rows()], ['Barbell Row: ' + (bare ? '210 lb' : '4 sets: 5, 8, 8, 8 at 210 to 167.5 lb') + ' in week 3 alone', [2, 2, 2, 2]], 'two still'); assert(await after() === was, (bare ? 'bare' : 'loaded') + ': a week after it was touched'); await undo(p);
  }
}));
// Right all along, and held by nothing: a page broken on purpose in each of these passed every case (30 Dec 2026). The day by letters: H the heavy sets, L the lighter ones, C the curls, F the face pulls.
serial('B: made one of two, it keeps the superset its first row opens, and none that was with its own second row or hung on that', () => using({ seed: TWO() }, async (app, p) => {
  const first = await p.evaluate(() => localStorage.getItem('kt_routine')), set = (order, opens) => p.evaluate(([first, order, opens]) => { localStorage.setItem('kt_routine', first); _lsCache = {}; const cr = getCustomRoutine(); cr.weeks.forEach((w) => { const [C, H, L, F] = w.pull, x = { C, H, L, F }; x[opens].ss = true; w.pull = order.split('').map((k) => x[k]); }); setCustomRoutine(cr); }, [first, order, opens]);
  const pull = () => p.evaluate(() => [3, 9].map((n) => getCustomRoutine().weeks[n - 1].pull.map((r) => r.name + (r.ss ? '+' : '') + ' ' + [].concat(r.weights || r.weight).join('/')).join(', '))), is = async (t, m) => eq(await pull(), [t, t], m), reset = async () => { await press(p, 'reset:3/Pull'); await p.click('.kt-close-sheet-btn[id]'); };
  await set('HFLC', 'H'); await press(p, 'save:3/Pull/Barbell Row', null, { sets: '5' }); await is('Barbell Row+ 200/160/160/160/160, Face Pull 40, Barbell Curl 50', 'its own is kept'); await reset(); await is('Barbell Row+ 200/160/160/160, Face Pull 40, Barbell Curl 50', 'and is in the coach\u2019s one row of it');
  await set('CHLF', 'H'); await press(p, 'save:3/Pull/Barbell Row', null, { load: '205', climb: 'hold' }); await is('Barbell Curl 50, Barbell Row+ 205, Barbell Row 165, Face Pull 40', 'one the coach wrote with itself'); await press(p, 'place:3/Pull/Barbell Curl', '9'); await is('Barbell Row 205/165/165/165, Face Pull 40, Barbell Curl 50', 'is none with the face pulls'); await reset(); await is('Barbell Curl 50, Barbell Row 200/160/160/160, Face Pull 40', 'nor is it once the day is the coach\u2019s');
  await set('HFLC', 'F'); await press(p, 'save:3/Pull/Barbell Row', null, { load: '205', climb: 'hold' }); await is('Barbell Row 205, Face Pull+ 40, Barbell Row 165, Barbell Curl 50', 'a weight leaves the face pulls with the lighter sets'); await press(p, 'place:3/Pull/Barbell Curl', '0'); await is('Barbell Curl 50, Barbell Row 205/165/165/165, Face Pull 40', 'which are the heavy one\u2019s now'); await reset(); await is('Barbell Row 200/160/160/160, Face Pull 40, Barbell Curl 50', 'and no superset comes of it');
}));
serial('B: a week that does not have the day is let be', () => using({ seed: TWO() }, async (app, p) => {
  await p.evaluate(() => { const cr = getCustomRoutine(); delete cr.weeks[6].pull; cr.weeks[4].pull = null; setCustomRoutine(cr); }); const at = (n) => p.evaluate((n) => JSON.stringify(getCustomRoutine().weeks[n - 1].pull), n);
  for (const [id, v, f, then] of [['save:3/Pull/Barbell Row', null, { sets: '5' }, 'Barbell Curl, Barbell Row, Face Pull'], ['save:3/Pull/Barbell Row', null, { load: '205' }, 'Barbell Curl, Barbell Row, Face Pull'], ['save:3/Pull/Barbell Curl', null, { swap: 'Hammer Curl' }, 'Hammer Curl, Barbell Row, Barbell Row, Face Pull'], ['place:3/Pull/Face Pull', '0', null, 'Face Pull, Barbell Curl, Barbell Row'], ['off:3/Pull/Barbell Row', null, null, 'Barbell Curl, Face Pull']]) {
    const was = await raw(p); await quiet(p); eq(await press(p, id, v, f), { ok: true }, id); eq([await names(p, 'Pull', 9), await at(5), await at(7)], [then, 'null', undefined], id + ', in the weeks that have it'); await undo(p); eq(await raw(p), was, id + ' undone');
  }
}));
serial('B: a weight and a swap leave the superset its second row is in; other sets make one row', () => using({ seed: TWO() }, async (app, p) => {
  await p.evaluate(() => { getCustomRoutine().weeks.forEach((w) => { w.pull[2].ss = true; }); setCustomRoutine(getCustomRoutine()); });
  const pull = (w) => p.evaluate((w) => getCustomRoutine().weeks[w - 1].pull.map((r) => r.name + (r.ss ? '+' : '') + ' ' + [].concat(r.weights || r.weight).join('/') + ' x ' + r.sets).join(', '), w), WAS = 'Barbell Curl 50 x 3, Barbell Row 200 x 1, Barbell Row+ 160 x 3, Face Pull 40 x 3'; eq(await pull(3), WAS, 'the lighter sets go with the face pulls');
  await one(p, 'save:3/Pull/Barbell Row', null, { load: '210', climb: 'hold' }, 'Barbell Row: 4 sets: 5, 8, 8, 8 at 210 to 167.5 lb from week 3 on', async () => eq([await pull(3), await pull(9)], ['Barbell Curl 50 x 3, Barbell Row 210 x 1, Barbell Row+ 167.5 x 3, Face Pull 40 x 3', 'Barbell Curl 50 x 3, Barbell Row 210 x 1, Barbell Row+ 167.5 x 3, Face Pull 40 x 3'], 'both by the same share'));
  await one(p, 'save:3/Pull/Barbell Row', null, { swap: 'Chest Supported Row' }, 'Chest Supported Row instead of Barbell Row from week 3 on, with 4 sets: 5, 8, 8, 8 at a weight you choose as you train', async () => eq(await pull(3), 'Barbell Curl 50 x 3, Chest Supported Row 0 x 1, Chest Supported Row+ 0 x 3, Face Pull 40 x 3', 'each in its place'));
  await press(p, 'save:3/Pull/Barbell Row', null, { sets: '5' }); eq(await pull(3), 'Barbell Curl 50 x 3, Barbell Row 200/160/160/160/160 x 5, Face Pull 40 x 3', 'the five sets the sheet spoke of'); eq(await pull(9), await pull(3), 'and in the weeks after it');
}));
// Taken off, another one moved, and back: the row that opens the superset stands before its partner, the other one behind the lift it follows. The coach's
// order is kept by names, and both rows have one name: Back to the coach's day gave the lighter sets the heavy one's place (30 Dec 2026).
serial('B: the coach\u2019s day and his order have the two rows as he wrote them, whichever stands first now', () => using({ seed: TWO() }, async (app, p) => {
  await p.evaluate(() => { getCustomRoutine().weeks.forEach((w) => { w.pull[2].ss = true; }); setCustomRoutine(getCustomRoutine()); });
  const pull = (w) => p.evaluate((w) => getCustomRoutine().weeks[w - 1].pull.map((r) => r.name + (r.isMain ? '*' : '') + (r.ss ? '+' : '') + ' ' + r.weight + ' x ' + r.sets).join(', '), w), WAS = 'Barbell Curl 50 x 3, Barbell Row* 200 x 1, Barbell Row+ 160 x 3, Face Pull 40 x 3'; eq(await pull(3), WAS, 'as the coach wrote it');
  await press(p, 'off:3/Pull/Barbell Row'); await press(p, 'place:3/Pull/Barbell Curl', '1'); await press(p, 'back:3/Pull/Barbell Row'); eq([await pull(3), await pull(9)], Array(2).fill('Barbell Row+ 160 x 3, Face Pull 40 x 3, Barbell Curl 50 x 3, Barbell Row* 200 x 1'), 'each beside its own');
  const now = await raw(p); await press(p, 'order:3/Pull'); eq([await pull(3), await pull(9)], [WAS, WAS], 'his order'); await undo(p); eq(await raw(p), now, 'and the way back');
  await press(p, 'place:3/Pull/Barbell Curl', '0'); const one4 = await p.evaluate(() => getCustomRoutine().weeks[2].pull.filter((r) => r.name === 'Barbell Row').map((r) => [r.sets, r.reps, r.weights, !!r.isMain, !!r.ss])); eq(one4, [[4, [5, 8, 8, 8], [200, 160, 160, 160], true, true]], 'made one for another\u2019s new place, its sets stand as he has them, before the face pulls'); await undo(p); eq(await raw(p), now, 'and the way back');
  await press(p, 'reset:3/Pull'); await p.click('.kt-close-sheet-btn[id]'); eq([await pull(3), await pull(9), await pull(2)], [WAS, WAS, WAS], 'and his day');
}));
serial('B: two rows that stand apart become one with no superset of its own; one the owner added stays behind the exercise it stands behind', () => using({ seed: TWO() }, async (app, p) => {
  await p.evaluate(() => { getCustomRoutine().weeks.forEach((w) => { const [c, h, l, f] = w.pull; w.pull = [h, c, l, f]; }); setCustomRoutine(getCustomRoutine()); });
  const pull = (w) => p.evaluate((w) => getCustomRoutine().weeks[w - 1].pull.map((r) => r.name + (r.ss ? '+' : '') + ' ' + [].concat(r.weights || r.weight).join('/') + ' x ' + r.sets).join(', '), w); eq(await pull(3), 'Barbell Row 200 x 1, Barbell Curl 50 x 3, Barbell Row 160 x 3, Face Pull 40 x 3', 'the heavy one first, the others after the curls');
  await press(p, 'save:3/Pull/Barbell Row', null, { sets: '5' }); eq([await pull(3), await pull(9)], Array(2).fill('Barbell Row 200/160/160/160/160 x 5, Barbell Curl 50 x 3, Face Pull 40 x 3'), 'one row, where the first one stood'); await undo(p);
  await press(p, 'place:3/Pull/Face Pull', '0'); await press(p, 'add:3/Pull', 'Hammer Curl'); await press(p, 'place:3/Pull/Hammer Curl', '1'); eq(await names(p, 'Pull', 3), 'Face Pull, Hammer Curl, Barbell Row, Barbell Curl', 'moved, and one added behind the first');
  await press(p, 'order:3/Pull'); eq([await names(p, 'Pull', 3), await names(p, 'Pull', 9)], Array(2).fill('Barbell Row, Barbell Curl, Face Pull, Hammer Curl'), 'the coach\u2019s order, and the added one goes with the face pulls');
  await press(p, 'place:3/Pull/Face Pull', '0'); await press(p, 'place:3/Pull/Hammer Curl', '0'); await press(p, 'order:3/Pull'); eq([await names(p, 'Pull', 3), await names(p, 'Pull', 9)], Array(2).fill('Hammer Curl, Barbell Row, Barbell Curl, Face Pull'), 'with nothing before it, it stays the first');
}));
// The sheet's weight is that of the heaviest set. With the lighter row first and a superset on the heavy one, 110 typed became 110 and 137.5 (30 Dec 2026, found at random).
serial('B: the weight typed is the heaviest set\u2019s, also where the lighter row stands first', () => using({ seed: TWO() }, async (app, p) => {
  await p.evaluate(() => { getCustomRoutine().weeks.forEach((w) => { const [c, h, l, f] = w.pull; h.ss = true; w.pull = [c, l, h, f]; }); setCustomRoutine(getCustomRoutine()); });
  const pull = (w) => p.evaluate((w) => getCustomRoutine().weeks[w - 1].pull.map((r) => r.name + (r.ss ? '+' : '') + ' ' + r.weight + ' x ' + r.sets).join(', '), w), WAS = 'Barbell Curl 50 x 3, Barbell Row 160 x 3, Barbell Row+ 200 x 1, Face Pull 40 x 3', of = (l, h) => WAS.replace('160', l).replace('200', h); eq(await pull(3), WAS, 'the lighter sets first');
  const sheet = await p.evaluate(() => { const o = _pgLift('3/Pull/Barbell Row'), t = _pgLift('3/Pull/Barbell Row', { load: '110', 'for': 'only' }); return [o.sets, o.load.text, t.say]; }); eq(sheet, ['4 sets: 8, 8, 8, 5 at 160 to 200 lb', '200', '4 sets: 8, 8, 8, 5 at 87.5 to 110 lb in week 3 alone.'], 'what the sheet says');
  await one(p, 'save:3/Pull/Barbell Row', null, { load: '110', 'for': 'only' }, 'Barbell Row: 4 sets: 8, 8, 8, 5 at 87.5 to 110 lb in week 3 alone', async () => eq([await pull(3), await pull(5)], [of('87.5', '110'), WAS], 'week 3 alone'));
  await one(p, 'save:3/Pull/Barbell Row', null, { load: '210', climb: 'hold' }, 'Barbell Row: 4 sets: 8, 8, 8, 5 at 167.5 to 210 lb from week 3 on', async () => eq([await pull(3), await pull(5), await pull(9)], Array(3).fill(of('167.5', '210')), 'and from there on'));
  await quiet(p); eq(await press(p, 'save:3/Pull/Barbell Row', null, { load: '200' }), { ok: true }, 'the same weight'); eq([await toast(p), await pull(3)], ['', WAS], 'is no change'); await press(p, 'save:3/Pull/Barbell Row', null, { load: '160', 'for': 'only' }); eq(await pull(3), of('127.5', '160'), 'the lighter row\u2019s own is one');
}));
// Swapped in, or its weight taken away, neither row has one. The first weight typed went to the first row alone, and the exercise could not be changed, moved
// or taken off any more: "stands twice, once with a weight and once without" (30 Dec 2026, found at random).
serial('B: two rows without a weight take the one typed together, and can be changed again', () => using({ seed: TWO() }, async (app, p) => {
  await p.evaluate(() => { getCustomRoutine().weeks.forEach((w) => { w.pull[2].ss = true; }); setCustomRoutine(getCustomRoutine()); });
  const two = (n) => p.evaluate((n) => [3, 4, 5, 9].map((w) => getCustomRoutine().weeks[w - 1].pull.filter((r) => r.name === n).map((r) => r.weight + ' x ' + r.sets).join(' + ')), n), first = await p.evaluate(() => localStorage.getItem('kt_routine'));
  await press(p, 'save:3/Pull/Barbell Row', null, { swap: 'Chest Supported Row' }); eq(await two('Chest Supported Row'), Array(4).fill('0 x 1 + 0 x 3'), 'swapped in, with no weight known');
  const sheet = await p.evaluate(() => _pgLift('3/Pull/Chest Supported Row', { load: '105', climb: 'hold' }).next.slice(2, 5)); eq(sheet, [105, 62.5, 105], 'the picture over Save');
  eq(await press(p, 'save:3/Pull/Chest Supported Row', null, { load: '105', climb: 'hold' }), { ok: true }, 'typed'); eq(await two('Chest Supported Row'), ['105 x 1 + 105 x 3', '62.5 x 1 + 62.5 x 3', '105 x 1 + 105 x 3', '105 x 1 + 105 x 3'], 'both, and six tenths of it in a lighter week');
  eq(await press(p, 'save:3/Pull/Chest Supported Row', null, { load: '110', climb: 'hold' }), { ok: true }, 'and again'); eq((await two('Chest Supported Row'))[0], '110 x 1 + 110 x 3', 'both'); eq(await press(p, 'off:3/Pull/Chest Supported Row'), { ok: true }, 'and off');
  await p.evaluate((was) => { localStorage.setItem('kt_routine', was); _lsCache = {}; }, first); await press(p, 'save:3/Pull/Barbell Row', null, { load: '0', 'for': 'only' }); eq(await two('Barbell Row'), ['0 x 1 + 0 x 3', '200 x 1 + 160 x 3', '200 x 1 + 160 x 3', '200 x 1 + 160 x 3'], 'none in week 3 alone');
  eq(await press(p, 'save:3/Pull/Barbell Row', null, { load: '105', climb: 'hold', 'for': 'on' }), { ok: true }, 'typed from there on'); eq(await two('Barbell Row'), Array(4).fill('105 x 1 + 85 x 3'), 'the lighter row keeps its share, 160 of 200, in this week as in those after it; and week 4 is no lighter one here: the coach has 200 there as in week 3');
}));
serial('B: one with a weight and one without cannot be one: it is said, and nothing is done to half of it', () => using({ seed: TWO(true) }, async (app, p) => {
  const was = await raw(p), WHY = 'Barbell Row stands twice on Pull, once with a weight and once without. Ask the Coach to make it one.', got = []; for (const a of [['off:3/Pull/Barbell Row'], ['save:3/Pull/Barbell Row', null, { load: '205' }], ['main:3/Pull/Barbell Row'], ['place:3/Pull/Face Pull', '0'], ['place:3/Pull/Barbell Row', '0']]) got.push((await press(p, ...a)).text);
  eq(got, [WHY, WHY, WHY, WHY, WHY], 'why not'); eq(await raw(p), was, 'nothing written'); const o = await p.evaluate(() => _pgLift('3/Pull/Barbell Row')); eq([o.over, o.load, o.menu], [{ text: WHY }, undefined, undefined], 'its sheet says so before a press');
  await one(p, 'save:3/Pull/Face Pull', null, { load: '45', climb: 'hold' }, 'Face Pull: 45 lb from week 3 on', async () => eq((await has(p, 'Pull', 3))[0], '3: Barbell Curl 50x3x10, Barbell Row* 200x1x5, Barbell Row 0x3x8, Face Pull 45x3x12', 'the others are free'));
}));

serial('B: an empty day: only the weeks where it is empty, what was found among it, and the way back to nothing', () => using({ seed: seed() }, async (app, p) => {
  const LATER = () => getCustomRoutine().weeks.forEach((w, i) => { w.arms = i > 2 ? [{ name: 'Barbell Curl', sets: 4, reps: 8, weight: 60, rpe: 8, isMain: true }] : []; }); await p.evaluate(LATER); await p.evaluate(() => setCustomRoutine(getCustomRoutine()));
  await one(p, 'build:3/Arms', J(['Close Grip Bench Press', 'Preacher Curl', 'Preacher Curl', 'Arm Thing']), null, '3 exercises on Arms in week 3 alone', async () => { eq([await names(p, 'Arms', 2), await names(p, 'Arms', 3), await names(p, 'Arms', 4), await names(p, 'Arms', 9)], ['', 'Close Grip Bench Press, Preacher Curl, Arm Thing', 'Barbell Curl', 'Barbell Curl'], 'the later weeks have theirs'); eq(await p.evaluate(() => getCustomExercises().map((e) => e.name)), ['Arm Thing'], 'one of their own'); });
  await p.evaluate(() => { getCustomRoutine().weeks.forEach((w, i) => { if (i !== 5) w.arms = []; }); setCustomRoutine(getCustomRoutine()); }); await one(p, 'build:3/Arms', J(['Hammer Curl']), null, '1 exercise on Arms from week 3 on, where it was empty', async () => eq([await names(p, 'Arms', 5), await names(p, 'Arms', 6), await names(p, 'Arms', 7)], ['Hammer Curl', 'Barbell Curl', 'Hammer Curl'], 'week 6 has its own'));
  await p.evaluate(() => { getCustomRoutine().weeks.forEach((w) => { w.arms = []; }); setCustomRoutine(getCustomRoutine()); }); await press(p, 'build:3/Arms', J(['Barbell Curl'])); await quiet(p); eq(await press(p, 'reset:3/Arms'), { ok: true }, 'asked first');
  eq(await p.evaluate(() => [...document.querySelectorAll('.kt-close-sheet-ttl,.kt-close-sheet-sub,.kt-close-sheet-btn[id]')].map((e) => e.textContent.trim())), ['Take everything off Arms?', 'Arms is empty again from week 3 on. You can undo it right after.', 'Take it off'], 'the question says what comes of it'); await p.click('.kt-close-sheet-btn[id]'); eq([await toast(p), (await has(p, 'Arms', 3))[0]], ['Arms is empty again from week 3 on', '3: '], 'done');
}));

serial('B: an exercise of one\u2019s own comes with the row and goes with it; one that is there in other words is there', () => using({ seed: seed() }, async (app, p) => {
  const own = () => p.evaluate(() => getCustomExercises().map((e) => e.name)); await one(p, 'add:3/Pull', 'Sandbag Heave', null, 'Sandbag Heave added to Pull from week 3 on', async () => eq(await own(), ['Sandbag Heave'], 'made')); eq(await own(), [], 'its Undo takes it out again'); await one(p, 'save:3/Push/Cable Fly', null, { swap: 'Stone Hug' }, 'Stone Hug instead of Cable Fly from week 3 on, with 3 sets of 10 at a weight you choose as you train', async () => eq(await own(), ['Stone Hug'], 'a swap\u2019s too'));
  await press(p, 'add:3/Pull', 'Sandbag Heave'); await p.evaluate(() => saveCustomExercise({ name: 'Made since', cat: 'Push', muscles: '', equip: '', tips: [], _custom: true })); await undo(p); eq(await own(), ['Made since'], 'and no other'); await p.evaluate(() => deleteCustomExercise('Made since'));
  const was = await raw(p), got = []; for (const a of [['add:3/Push', 'bench press'], ['add:3/Push', 'Flat Barbell Bench Press'], ['add:3/Push', 'x'.repeat(81)], ['save:3/Push/Cable Fly', null, { swap: 'OHP' }]]) { const o = await press(p, ...a); got.push([o.error, o.text].filter(Boolean).join(': ')); } eq(got, ['invalid: Bench Press is on Push already.', 'invalid: Bench Press is on Push already.', 'bad-args', 'invalid: Overhead Press is on Push already.'], 'on the day by another name'); eq(await raw(p), was, 'nothing written');
  eq(await p.evaluate(() => { const o = _pgLift('3/Push/Cable Fly', { swap: 'OHP' }); return [o.bad, o.can]; }), [{ field: 'swap', text: 'Overhead Press is on Push already.' }, undefined], 'said on the sheet, before a press');
  await one(p, 'add:3/Push', 'Paused Bench Press', null, 'Paused Bench Press added to Push from week 3 on', async () => eq(await p.evaluate(() => getCustomExercises().map((e) => [e.name, e.muscles === _exLibEntry('Bench Press').muscles, e.tips.length > 2])), [['Paused Bench Press', true, true]], 'done another way it stands beside the bench press, with its muscles and its cues'));
  await one(p, 'save:3/Push/Cable Fly', null, { swap: 'Incline D.B. Press', load: '50' }, 'Incline D.B. Press instead of Cable Fly from week 3 on, with 3 sets of 10 at 50 lb'); await p.evaluate(() => { const set = Storage.prototype.setItem; Storage.prototype.setItem = function (k) { if (k === 'kt_routine') { const e = new Error('full'); e.name = 'QuotaExceededError'; throw e; } return set.apply(this, arguments); }; }); eq([(await press(p, 'add:3/Pull', 'Log Toss')).error, await own()], ['failed', []], 'no room: nothing is left behind');
}));

serial('B: in the last week nothing is said to go on, and a day of the coach\u2019s in other weeks stays theirs', () => using({ seed: seed({ week: 12 }) }, async (app, p) => {
  await one(p, 'add:12/Push', 'Dips', null, 'Dips added to Push in week 12'); await one(p, 'off:12/Push/Cable Fly', null, null, 'Cable Fly taken off Push in week 12'); await one(p, 'build:12/Arms', J(['Barbell Curl']), null, '1 exercise on Arms in week 12');
}));
serial('B: a day filled in one week alone is emptied in that week, and the others stay the coach\u2019s', () => using({ seed: seed() }, async (app, p) => {
  await p.evaluate(() => { const r = getCustomRoutine(); r.weeks.forEach((w, i) => { w.arms = i > 2 ? [{ name: 'Barbell Curl', sets: 4, reps: 8, weight: 60, rpe: 8, isMain: true }] : []; }); setCustomRoutine(r); }); await press(p, 'build:3/Arms', J(['Hammer Curl'])); await quiet(p); await press(p, 'reset:3/Arms');
  eq(await p.evaluate(() => [...document.querySelectorAll('.kt-close-sheet-ttl,.kt-close-sheet-sub')].map((e) => e.textContent)), ['Take everything off Arms?', 'Arms is empty again in week 3, and the coach\u2019s in the weeks after it. You can undo it right after.'], 'the question'); await p.click('.kt-close-sheet-btn[id]'); eq([await toast(p), await names(p, 'Arms', 3), await names(p, 'Arms', 4)], ['Arms is empty again in week 3', '', 'Barbell Curl'], 'done');
}));
// Put in before the weeks it stood in already, a lift took its new weight into those as well: 50 lb from week 5 on became 35 (29 Dec 2026).
serial('B: an exercise put in before the weeks that have it leaves those as they are', () => using({ seed: seed() }, async (app, p) => {
  const all = (slot, n) => p.evaluate(([k, n]) => getCustomRoutine().weeks.map((w) => ((w[k] || []).find((r) => r.name === n) || { weight: '-' }).weight).join(' '), [slot, n]);
  await press(p, 'add:5/Push', 'Arnold Press'); await press(p, 'save:5/Push/Arnold Press', null, { load: '50', climb: 'hold' }); const later = '50 50 50 50 50 50 50 50'; eq(await all('push', 'Arnold Press'), '- - - - ' + later, 'from week 5 on, at a weight of its own');
  await one(p, 'add:3/Push', 'Arnold Press', null, 'Arnold Press added to Push from week 3 on', async () => eq(await all('push', 'Arnold Press'), '- - 35 35 ' + later, 'on the day'));
  await press(p, 'build:5/Arms', J(['Barbell Curl'])); await press(p, 'save:5/Arms/Barbell Curl', null, { load: '80', climb: 'hold' }); const had = (await all('arms', 'Barbell Curl')).slice(8); assert(/^80 80 80 /.test(had), had); await one(p, 'build:3/Arms', J(['Barbell Curl', 'Hammer Curl']), null, '2 exercises on Arms from week 3 on, where it was empty', async () => eq(await all('arms', 'Barbell Curl'), '- - 50 30 ' + had, 'an empty day, with a lighter week'));
  await p.evaluate(() => { const cr = getCustomRoutine(); cr.weeks.forEach((w, i) => { if (i > 6) w.pull.push({ name: 'Hammer Curl', sets: 3, reps: 10, weight: 45, rpe: 8 }); }); setCustomRoutine(cr); lsSet('kt_weights', { 'Hammer Curl': 25 }); });
  await one(p, 'add:3/Pull', 'Hammer Curl', null, 'Hammer Curl added to Pull from week 3 on', async () => eq((await all('pull', 'Hammer Curl')).split(' ').filter((x, i) => i !== 3), '- - 25 25 25 25 45 45 45 45 45'.split(' '), 'and so are the coach\u2019s'));
}));

serial('C: what is refused, with its reason, and nothing written', () => using({ seed: seed() }, async (app, p) => {
  await press(p, 'save:3/Push/Overhead Press', null, { swap: 'Arnold Press' }); await press(p, 'add:3/Push', 'Overhead Press'); await press(p, 'save:3/Push/Overhead Press', null, { load: '90' }); const was = await raw(p), no = async (...a) => { const o = await press(p, ...a); return [o.error, o.field, o.text].filter(Boolean).join(': '); }, got = [];
  for (const a of [['save:3/Push/Bench Press', null, { load: 'x' }], ['save:3/Push/Bench Press', null, { load: '195', sets: '0' }], ['save:3/Push/Bench Press', null, { swap: 'Arnold Press' }], ['add:3/Push', 'Bench Press'], ['add:3/Push', ' '], ['save:2/Push/Bench Press', null, { load: '200' }], ['save:3/Push/Nothing', null, { load: '200' }], ['off:13/Push/Bench Press'], ['place:3/Push/Bench Press', 'x'],
    ['back:3/Pull/Barbell Curl'], ['order:3/Push'], ['coach:3/Push/Bench Press'], ['build:3/Push', '["Dips"]'], ['build:3/Arms', '[]'], ['build:3/Arms', 'x'], ['nonsense:3/Push'], ['', ''], ['log.set:x']]) got.push(await no(...a));
  eq(got, ['invalid: load: Type the weight, or 0 for none.', 'invalid: sets: From 1 to 20 sets.', 'invalid: swap: Arnold Press is on Push already.', 'invalid: Bench Press is on Push already.', 'bad-args', 'stale', 'stale', 'stale', 'bad-args', 'stale', 'stale', 'stale', 'stale', 'bad-args', 'bad-args', 'bad-args', 'bad-args', 'bad-args'], 'why not');
  eq(await raw(p), was, 'none of them wrote'); await press(p, 'off:3/Push/Overhead Press'); await press(p, 'save:3/Push/Cable Fly', null, { swap: 'Overhead Press' }); eq(await no('coach:3/Push/Arnold Press'), 'invalid: Overhead Press is on Push already. Change that one first.', 'the coach\u2019s lift stands in for another'); await press(p, 'coach:3/Push/Overhead Press'); await press(p, 'add:3/Push', 'Overhead Press'); await press(p, 'save:3/Push/Overhead Press', null, { load: '90' });
  await quiet(p); eq(await no('coach:3/Push/Arnold Press'), '', 'the coach\u2019s back: the one added since gives way'); eq(await names(p, 'Push', 3), 'Bench Press, Overhead Press, Cable Fly, Triceps Pushdown', 'once'); await undo(p); eq((await raw(p))[0], was[0], 'and back');
  await p.evaluate(() => { const set = Storage.prototype.setItem; Storage.prototype.setItem = function (k) { if (k === 'kt_routine') { const e = new Error('full'); e.name = 'QuotaExceededError'; throw e; } return set.apply(this, arguments); }; }); eq(await no('off:3/Push/Bench Press'), 'failed', 'no room'); eq((await raw(p))[0], was[0], 'as it was');
}));

serial('D: a past workout put right, a press at a time', () => using({ native: true, seed: seed() }, async (app, p) => {
  const K = LOG().id + ':' + day(-1), sets = () => p.evaluate(() => getSessions()[0].exercises.map((e) => e.name + ' ' + e.weightLog.map((w, i) => w + 'x' + e.reps[i]).join(' ')));
  await one(p, `log.set:${K}/0/1`, null, { count: '6' }, 'Bench Press, set 2: 185 lb \u00d7 6', async () => eq(await sets(), ['Bench Press 185x6 185x6', 'Arnold Press 35x10'], 'one set')); await one(p, `log.set:${K}/0/2`, null, {}, 'Bench Press, set 3 added'); await one(p, `log.less:${K}/0/0`, null, null, 'Bench Press, set 1 taken out'); await one(p, `log.name:${K}/1`, 'Seated DB Shoulder Press', null, 'Now logged as Seated DB Shoulder Press', async () => eq((await sets())[1], 'Seated DB Shoulder Press 35x10', 'its sets with it'));
  await one(p, `log.lift:${K}`, 'Dips', { load: '0', count: '12' }, 'Dips added', async () => eq((await sets())[2], 'Dips 0x12', 'behind the others')); await one(p, `log.out:${K}/1`, null, null, 'Arnold Press taken out', async () => eq((await sets()).map((x) => x.split(' ')[0]), ['Bench'], 'with all of its sets')); await quiet(p); eq([await press(p, `log.set:${K}/0/0`, null, { load: '185' }), await toast(p)], [{ ok: true }, ''], 'as it stands');
  // no room for the workout: the exercise of one's own that came with it goes too
  { const had = await raw(p), room = (on) => p.evaluate((on) => { const P = Storage.prototype; window.__set = window.__set || P.setItem; P.setItem = on ? window.__set : function (k) { if (k === 'kt_sessions') { const e = new Error('full'); e.name = 'QuotaExceededError'; throw e; } return window.__set.apply(this, arguments); }; }, on);
    await room(false); eq((await press(p, `log.lift:${K}`, 'Sandbag Heave', { load: '100', count: '5' })).error, 'failed', 'no room'); await room(true); eq(await raw(p), had, 'nothing is kept of it'); }
  // what a press was shown on goes along with it
  eq([(await press(p, `log.set:${K}/0/1`, null, { count: '6', was: 'Set 2, 180 lb, 6 reps' })).error, (await press(p, `log.less:${K}/0/0`, null, { was: 'Set 1' })).error, (await press(p, `log.name:${K}/1`, 'Dips', { was: 'Bench Press' })).error, (await press(p, `log.out:${K}/1`, 'Bench Press')).error], ['stale', 'stale', 'stale', 'stale'], 'something else stands there');
  await p.evaluate(() => { const l = getSessions(); l[0].exercises[1].name = 'Landmine Thing'; lsSet('kt_sessions', l); }); const own = await p.evaluate(() => localStorage.getItem('kt_custom_ex')); eq([await press(p, `log.out:${K}/1`, 'Landmine Thing'), await toast(p), await p.evaluate(() => localStorage.getItem('kt_custom_ex'))], [{ ok: true }, 'Landmine Thing taken out', own], 'taken out by its name: that makes it nobody\u2019s own exercise'); await undo(p);
  const no = []; for (const a of [[`log.set:${K}/0/1`, null, { count: '0' }], [`log.set:${K}/5/0`, null, {}], [`log.name:${K}/1`, 'Bench Press'], ['log.set:1:2026-01-01/0/0', null, {}], [`log.drop:${K}`], [`log.out:${K}/7`]]) { const o = await press(p, ...a); no.push([o.error, o.field, o.text].filter(Boolean).join(': ')); } eq(no, ['invalid: count: Say how many reps you did.', 'stale', 'invalid: Bench Press is in this workout already.', 'stale', 'bad-args', 'stale'], 'why not');
}));

// The sentence over Save, read as an owner reads it, beside the heaviest set of each week afterwards (light: the lighter weeks, w: the week
// it was pressed in): what of it is not so. "From week 3 on" is so of every later week but the lighter ones and those it names.
const SO = (say, tops, light, w) => {
  const m = /(?:^| on, with | alone, with | last one, with )(?:(\d+) sets? of [\d]+ at )?(?:([\d.]+) to )?([\d.]+) lb(?: \(rounded\))?( from week \d+ on| in week \d+(?: alone|, the last one)|)(?:, less in weeks? ([\d ,andto]+?))?(?:, up to ([\d.]+) lb by week (\d+))?(?:\.|$)/.exec(say || ''); if (!m) return null;
  const now = Math.max(+m[2] || 0, +m[3]), on = / from week/.test(say), later = tops.map((y, i) => i >= w && y > 0 && !light[i] ? y : 0), peak = Math.max(0, ...later), names = [], under = later.map((y, i) => y && y < now ? i + 1 : 0).filter(Boolean);
  (m[5] || '').split(/, | and /).filter(Boolean).forEach((t) => { const [a, z] = t.split(' to ').map(Number); for (let i = a; i <= (z || a); i++) names.push(i); });
  return { less: names.length, up: !!m[6], on, wrong: now !== tops[w - 1] ? 'its weight' : m[6] && (+m[6] !== peak || later.indexOf(peak) !== m[7] - 1) ? 'its peak' : on ? (String(names) !== String(under) ? 'the weeks under it' : (peak > now) !== !!m[6] ? 'the weeks over it' : '') : m[5] || m[6] ? 'weeks it does not reach' : '' };
};

serial('E: a hundred and fifty presses at random: no week before, no other day, no lift twice, one main lift', () => using({ seed: seed() }, async (app, p) => {
  const seedNo = Number(process.env.FP171_SEED) || (Date.now() % 1e6);
  const out = await p.evaluate(([seedNo, src]) => {
    let x = seedNo, did = 0; const R = (n) => { x = (x + 0x6D2B79F5) >>> 0; let t = Math.imul(x ^ (x >>> 15), x | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) % n; }, S = JSON.stringify, seen = (d) => S(d, (k, v) => k === 'alone' || k === 'said' ? undefined : v), bad = [], N = ['Arnold Press', 'Dips', 'Hammer Curl', 'Pec Deck', 'Face Pull', 'Leg Press', 'Bench Press', 'Barbell Curl', 'Skull Crushers'];
    window._ktConfirm = (o) => o.onConfirm(); window.render = () => {}; let said = 0, whole = 0; const so = eval('(' + src + ')');
    // a day as the coach wrote it, whatever empty marks are left behind
    const coachs = (w, k) => S((w[k] || []).map((r) => { const o = {}; Object.keys(r).sort().forEach((q) => { if (r[q] !== false && r[q] !== undefined) o[q] = r[q]; }); return o; })), first = JSON.parse(localStorage.getItem('kt_routine')).weeks;
    const top = (r) => r ? Math.max(...(r.weights || [r.weight]).slice(0, r.sets).map((y) => y || r.weight)) : null, row = (w, k, name) => (w[k] || []).find((q) => q.name === name);
    for (let n = 0; (n < 150 || (n < 600 && (did < 61 || said < 6 || whole < 4))) && !bad.length; n++) {
      let slot = ['Push', 'Pull', 'Arms'][R(3)], w = 3 + R(10); const W = getCustomRoutine().weeks, off = []; W.forEach((z, i) => ['Push', 'Pull'].forEach((d) => { if (i > 1 && _progOut(z, d.toLowerCase()).length) off.push([d, i + 1]); }));
      const what = ['save', 'save', 'save', 'add', 'off', 'main', 'place', 'back', 'order', 'coach', 'reset', 'build'][R(12)]; if (/^(reset|back)$/.test(what) && off.length) [slot, w] = off[R(off.length)];   // on a day that has something to give back
      const k = slot.toLowerCase(), rows = W[w - 1][k] || [], r = rows.length ? rows[R(rows.length)].name : 'x', at = w + '/' + slot;
      const out0 = _progOut(W[w - 1], k), f = what !== 'save' ? null : R(4) === 0 ? { swap: N[R(N.length)] } : { load: String([R(60) * 5, R(120) * 2.5, R(300)][R(3)]), sets: R(2) ? String(1 + R(6)) : undefined, count: R(2) ? String(1 + R(12)) : undefined, 'for': R(3) ? 'on' : 'only', same: R(2) ? 'same' : 'every' };
      const id = what + ':' + at + (/^(add|order|reset|build)$/.test(what) ? '' : '/' + (what === 'back' && out0.length ? out0[R(out0.length)].row.name : r)), v = what === 'add' ? N[R(N.length)] : what === 'place' ? String(R(6)) : what === 'build' ? S([N[0], N[1]]) : null;
      const told = what === 'save' && _pgLift(at + '/' + r, f), was = localStorage.getItem('kt_routine'), o = _pgDo(id, v, f), now = localStorage.getItem('kt_routine'); if (o.ok) did++; if (!o.ok && now !== was) bad.push([n, id, v, f, 'refused and written']);
      const A = JSON.parse(was).weeks, B = JSON.parse(now).weeks;
      B.forEach((b, i) => { ['push', 'pull', 'arms', 'legs'].forEach((d) => { const l = (b[d] || []).map((q) => q.name); if ((i < w - 1 || d !== k || (f && f['for'] === 'only' && i > w - 1)) && S(b[d]) !== S(A[i][d])) bad.push([n, id, v, f, 'week ' + (i + 1) + ' ' + d + ' moved']); if (new Set(l).size !== l.length) bad.push([n, id, v, f, 'twice', i + 1, l]); if ((b[d] || []).filter((q) => q.isMain).length > 1) bad.push([n, id, v, f, 'two main lifts', i + 1]); }); });
      // the sentence over Save, read as an owner reads it, beside what stands in the weeks afterwards
      if (told && o.ok && now !== was) {
        const nm = f.swap || r, at0 = row(B[w - 1], k, nm), tops = B.map((b) => top(row(b, k, nm))), m = /(?:^| on, with | alone, with | last one, with )(?:(\d+) sets? of ([\d]+) at )?([\d.]+) lb(?: \(rounded\))?( from week \d+ on| in week \d+(?: alone|, the last one)|)(?:, less in weeks? ([\d ,andto]+?))?(?:, up to ([\d.]+) lb by week (\d+))?(?:\.|$)/.exec(told.say || '');
        if (!at0) bad.push([n, id, f, 'not there', told.say]); else {
          if (told.next && S(told.next.map((y, i) => (y == null ? 0 : y) - (i >= w - 1 ? tops[i] || 0 : y || 0))) !== S(told.next.map(() => 0))) bad.push([n, id, f, 'the picture', told.next, tops]);
          if (m) { said++; const peak = Math.max(...tops.map((y, i) => i === w - 1 || (i >= w && !_isDeloadWk(B[i])) ? y || 0 : 0));   // a lighter week is never where it is heading
            if (+m[3] !== top(at0) || (m[1] && (+m[1] !== +at0.sets || String(m[2]) !== String(at0.reps))) || (m[6] && (+m[6] !== peak || tops[m[7] - 1] !== peak))) bad.push([n, id, f, told.say, at0, tops]);
            const c = so(told.say, tops, B.map((b) => _isDeloadWk(b)), w); if (c && c.wrong) bad.push([n, id, f, told.say, c.wrong, tops]); }
          if ((/ in week \d+ alone/.test(told.say || '') && !/from week/.test(told.say)) === B.some((b, i) => i > w - 1 && seen(b[k]) !== seen(A[i][k])) && w < B.length) bad.push([n, id, f, told.say, 'and the weeks after it say otherwise']);   // as they are seen: a deload with a number of its own keeps it, and only its line goes along
          const kept = B.some((b, i) => { const y = i > w - 1 && _isDeloadWk(b) && row(b, k, nm), z = y && row(A[i], k, nm); return z && f.sets && +y.sets !== +f.sets && S(y.sets) === S(z.sets); }); if (/lighter weeks? keeps? (?:their|its) own sets/i.test(told.say || '') && !kept) bad.push([n, id, f, told.say, 'no lighter week keeps its sets']);
        }
      }
      if (what === 'reset' && o.ok) { whole++; B.forEach((b, i) => { if (i >= w - 1 && coachs(b, k) !== coachs(first[i], k)) bad.push([n, id, 'week ' + (i + 1) + ' is not the coach\u2019s again', coachs(b, k), coachs(first[i], k)]); }); }
      if (o.ok && now !== was) { const t = document.getElementById('toast'), keep = R(3); if (!t.classList.contains('show')) bad.push([n, id, 'said nothing']); if (!keep) { _toastUndo(); if (localStorage.getItem('kt_routine') !== was) bad.push([n, id, v, f, 'its Undo is not the byte']); } }
    }
    return { bad: bad.slice(0, 3), did, said, whole };
  }, [seedNo, String(SO)]);
  assert(!out.bad.length && out.did > 60 && out.said > 5 && out.whole > 3, 'seed ' + seedNo + ': ' + J(out).slice(0, 1500));
}));

serial('G: what the sheet says of the weeks is so, whatever their weights do', () => using({ seed: seed() }, async (app, p) => {
  const seedNo = Number(process.env.FP171_SEED) || (Date.now() % 1e6);
  const out = await p.evaluate(([seedNo, src]) => {
    const so = eval('(' + src + ')'), raw = localStorage.getItem('kt_routine'), bad = [], n = { said: 0, less: 0, up: 0, alone: 0, not: 0 }; let x = seedNo; const R = (k) => { x = (x + 0x6D2B79F5) >>> 0; let t = Math.imul(x ^ (x >>> 15), x | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) % k; }; window.render = () => {};
    const top = (r) => r ? Math.max(...(r.weights || [r.weight]).slice(0, r.sets).map((y) => y || r.weight)) : 0;
    for (let k = 0; k < 260 && bad.length < 3; k++) {
      const cr = JSON.parse(raw), climbs = R(3) === 0; let y = 60 + R(40) * 5;
      // it goes on, stands, steps back, jumps
      cr.weeks.forEach((w) => { const light = _isDeloadWk(w); if (!light) y = Math.max(45, y + [0, 0, 2.5, 5, 5, 10, -20, -45, 30][R(9)]); const t = light ? Math.round(y * 0.24) * 2.5 : y;
        w.push = [Object.assign({ name: 'Bench Press', sets: 3, reps: 8, weight: climbs && R(2) ? t - 20 : t, rpe: 8, isMain: true }, climbs ? { weights: [t - 20, t - 10, t] } : {}), { name: 'Cable Fly', sets: 3, reps: 12, weight: 30, rpe: 8 }]; });
      setCustomRoutine(cr); const w = 3 + R(9), key = w + '/Push/Bench Press', to = R(5) ? '' : 'Incline Barbell Bench Press', f = Object.assign({ load: String(45 + R(60) * 5), 'for': R(5) ? 'on' : 'only' }, to ? { swap: to } : {});
      const told = _pgLift(key, f), o = _pgDo('save:' + key, null, f); if (!o.ok) { if (told.can) bad.push([k, key, f, o]); continue; }
      const W = getCustomRoutine().weeks, tops = W.map((z) => top(z.push.find((r) => r.name === (to || 'Bench Press')))), c = so(told.say, tops, W.map((z) => _isDeloadWk(z)), w);
      if (!c) { n.not++; if (n.not < 4) (n.like = n.like || []).push(told.say); } else { n.said++; if (c.less) n.less++; if (c.up) n.up++; if (!c.on) n.alone++; if (c.wrong) bad.push([k, key, f, told.say, c.wrong, tops]); }
    }
    return { bad, n };
  }, [seedNo, String(SO)]);
  if (process.env.FP171_SAID) console.log(J(out.n)); assert(!out.bad.length && out.n.said > 150 && out.n.less > 20 && out.n.up > 20 && out.n.alone > 10, 'seed ' + seedNo + ': ' + J(out).slice(0, 1800));
}));

// Until web 20261229-10 a lift put back while another was still out took the place it had been written down with, whatever had come back or
// gone since: Barbell Row and then Barbell Curl taken off, Row and then Curl put back, and Curl stood first.
serial('F: taken off and put back one at a time in any order, a day keeps its order', () => using({ seed: seed() }, async (app, p) => {
  const seedNo = Number(process.env.FP171_SEED) || (Date.now() % 1e6);
  const out = await p.evaluate((seedNo) => {
    let x = seedNo; const R = (n) => { x = (x + 0x6D2B79F5) >>> 0; let t = Math.imul(x ^ (x >>> 15), x | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) % n; }, S = JSON.stringify, bad = [], raw = localStorage.getItem('kt_routine'); window.render = () => {}; let back = 0;
    for (let n = 0; n < 60 && !bad.length; n++) {
      const cr = JSON.parse(raw), all = ['Bench Press', 'Overhead Press', 'Dips', 'Face Pull', 'Lateral Raise', 'Skull Crushers'].slice(0, 3 + R(4)), pair = R(3) ? -1 : R(all.length - 1), log = [];
      cr.weeks.forEach((w) => { w.push = all.map((name, i) => ({ name, sets: 3, reps: 10, weight: 50, rpe: 8, isMain: i === 0, ss: i === pair })); }); lsSet('kt_routine', cr);
      const day = (w) => getCustomRoutine().weeks[w - 1].push, whole = () => day(5).map((r) => r.name + (r.isMain ? '*' : '') + (r.ss ? ' +' : '') + (r.rec === undefined ? '' : ' marked') + ' ' + r.weight + 'x' + r.sets + 'x' + r.reps).join(', '), was = whole();
      for (let k = 0; k < 14; k++) {
        const on = day(3).map((r) => r.name), gone = all.filter((a) => !on.includes(a)), put = gone.length && (k > 8 || !on.length || R(2)), name = put ? gone[R(gone.length)] : on[R(on.length)], act = put ? (R(3) ? 'back:3/Push/' + name : 'add:3/Push') : 'off:3/Push/' + name;
        if (put) back++; if (!on.length && !gone.length) break; if (k > 8 && !gone.length) break; const o = _pgDo(act, name); log.push(act + (act.startsWith('add') ? ' ' + name : ''));
        for (const w of [3, 5]) { const now = day(w).map((r) => r.name); if (!o.ok || S(now) !== S(all.filter((a) => now.includes(a)))) { bad.push([n, pair, all, log, o, now]); break; } } if (bad.length) break;
      }
      if (!bad.length) { for (const a of all) if (!day(3).some((r) => r.name === a)) _pgDo('back:3/Push/' + a); if (whole() !== was) bad.push([n, pair, log, 'all back', was, whole()]); }
    }
    return { bad: bad.slice(0, 1), back };
  }, seedNo);
  assert(!out.bad.length && out.back > 150, 'seed ' + seedNo + ': ' + J(out).slice(0, 1500));
}));

// The same where the coach wrote an exercise in two rows of a day, from week 6 on with the second one in a superset. A change for one week
// alone had made one row of them in every week after it, and no press at random ever met one (30 Dec 2026).
serial('H: at random where one stands in two rows: no week but those it is for, never a third row, nor one with a weight beside one without, the coach\u2019s day comes back, Undo to the byte', () => using({ seed: TWO() }, async (app, p) => {
  const seedNo = Number(process.env.FP171_SEED) || (Date.now() % 1e6);
  const out = await p.evaluate((seedNo) => {
    let x = seedNo, did = 0, only = 0, whole = 0, drawn = 0; const R = (n) => { x = (x + 0x6D2B79F5) >>> 0; let t = Math.imul(x ^ (x >>> 15), x | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) % n; }, S = JSON.stringify, bad = [], N = ['Arnold Press', 'Lat Pulldown', 'Hammer Curl', 'Barbell Row', 'Face Pull', 'Dips'];
    window._ktConfirm = (o) => o.onConfirm(); window.render = () => {}; { const cr = getCustomRoutine(), as = seedNo % 3; cr.weeks.forEach((w, i) => { const [c, h, l, f] = w.pull; w.pull = as === 0 ? [c, h, l, f] : as === 1 ? [c, l, h, f] : [h, c, l, f]; if (i > 4) w.pull[2].ss = true; }); setCustomRoutine(cr); }   // the heavy one first, the lighter one, or the two apart
    const first = JSON.parse(localStorage.getItem('kt_routine')).weeks, per = (v, i) => (Array.isArray(v) ? v[Math.min(i, v.length - 1)] : v);
    // a day as the runner reads it: every lift once, with its sets, the main one, and which stand in a superset (one that has become one row stands in none, as on the card). Which of the
    // two rows comes first is held by hand above: after five or six presses on it and its partner the lighter one can still come back in front
    const coachs = (w) => { const o = {}, l = w.pull || []; l.forEach((r) => { for (let i = 0; i < r.sets; i++) (o[r.name] = o[r.name] || []).push([per(r.reps, i), (r.weights && r.weights[i]) || r.weight, r.rpe]); }); const twice = (n) => l.filter((r) => r.name === n).length > 1 || (o[n] && n === 'Barbell Row'); if (o['Barbell Row']) o['Barbell Row'].sort(); return S([Object.keys(o).sort().map((n) => [n, o[n]]), l.filter((r) => r.isMain).map((r) => r.name), l.filter((r, i) => r.ss && !twice(r.name) && l[i + 1]).map((r) => r.name), l.some((r) => 'rec' in r || r.mainBy)]); };
    const top = (w, name) => Math.max(0, ...(w.pull || []).filter((r) => r.name === name).map((r) => _rowTop(r)));
    // a week as it is written, but for the record of where a lift stood (week.gone) that no later week has any more nor can have again: an exercise of the owner's own that a Reset has taken with it
    const kept = (w, W, i) => { const y = JSON.parse(S(w)); Object.keys(y.gone || {}).forEach((q) => { const [d, nm] = q.split('|'); if (!W.slice(i + 1).some((z) => (z[d] || []).concat(((z.recOut || {})[d] || []).map((e) => e.row)).some((r) => r && (r.name === nm || (r.rec && r.rec.name === nm))))) delete y.gone[q]; }); if (!Object.keys(y.gone || {}).length) delete y.gone; return S(y); };
    for (let n = 0; (n < 150 || (n < 600 && (did < 51 || only < 4 || whole < 3 || drawn < 6))) && !bad.length; n++) {   // on till enough of each kind has come: from one seed in two hundred it had not by then
      const W = getCustomRoutine().weeks, off = []; W.forEach((z, i) => { if (i > 1 && _progOut(z, 'pull').length) off.push(i + 1); });
      const what = ['save', 'save', 'save', 'save', 'add', 'off', 'main', 'place', 'back', 'order', 'coach', 'reset'][R(12)]; let w = 3 + R(10); if (/^(reset|back)$/.test(what) && off.length) w = off[R(off.length)];
      const rows = W[w - 1].pull, r = R(2) && rows.some((q) => q.name === 'Barbell Row') ? 'Barbell Row' : rows.length ? rows[R(rows.length)].name : 'x', out0 = _progOut(W[w - 1], 'pull');
      const f = what !== 'save' ? null : { swap: R(6) ? undefined : N[R(N.length)], load: R(3) ? undefined : String(R(6) ? 45 + R(50) * 5 : 0), sets: R(3) ? undefined : String(1 + R(6)), effort: R(4) ? undefined : String(6 + R(5)), 'for': R(2) ? 'on' : 'only', same: R(2) ? 'same' : 'every', climb: R(2) ? 'hold' : undefined };
      const id = what + ':' + w + '/Pull' + (/^(add|order|reset)$/.test(what) ? '' : '/' + (what === 'back' && out0.length ? out0[R(out0.length)].row.name : r)), v = what === 'add' ? N[R(N.length)] : what === 'place' ? String(R(5)) : null;
      const told = what === 'save' && _pgLift(w + '/Pull/' + r, f), was = localStorage.getItem('kt_routine'), o = _pgDo(id, v, f), now = localStorage.getItem('kt_routine'), A = JSON.parse(was).weeks, B = JSON.parse(now).weeks; if (o.ok) did++; else if (now !== was) bad.push([n, id, v, f, 'refused and written']);
      if (f && f['for'] === 'only' && now !== was) only++;
      B.forEach((b, i) => {
        if (S(b.push) !== S(A[i].push) || ((i < w - 1 || (f && f['for'] === 'only' && i > w - 1)) && kept(b, B, i) !== kept(A[i], B, i))) bad.push([n, id, v, f, 'week ' + (i + 1) + ' moved']);
        const by = {}; b.pull.forEach((q) => { (by[q.name] = by[q.name] || []).push(q); }); Object.keys(by).forEach((q) => { if (by[q].length > 2 || (by[q].length > 1 && by[q].some((y) => y.rec === null || ((y.rec && y.rec.name) || y.name) !== 'Barbell Row'))) bad.push([n, id, v, f, 'week ' + (i + 1) + ': rows of ' + q, by[q]]); if (by[q].some((y) => _rowTop(y) > 0) && by[q].some((y) => !_rowTop(y))) bad.push([n, id, v, f, 'week ' + (i + 1) + ': one with a weight and one without', by[q].map((y) => _rowTop(y))]); });
        if (new Set(b.pull.filter((q) => q.isMain).map((q) => q.name)).size > 1) bad.push([n, id, v, f, 'week ' + (i + 1) + ': two main lifts']);
      });
      if (told && o.ok && told.next && now !== was) { drawn++; const nm = f.swap || r, d = told.next.map((y, i) => (i >= w - 1 ? wDisp(top(B[i], nm)) || 0 : y || 0) - (y || 0)); if (d.some((y) => Math.abs(y) > 5)) bad.push([n, id, f, 'the picture', told.next, B.map((b) => top(b, nm))]); }   // to a plate: the two rows are rounded each for itself
      if (what === 'reset' && o.ok) { whole++; B.forEach((b, i) => { if (i >= w - 1 && coachs(b) !== coachs(first[i])) bad.push([n, id, 'week ' + (i + 1) + ' is not the coach\u2019s again', coachs(b), coachs(first[i])]); }); }
      if (o.ok && now !== was && !R(3)) { _toastUndo(); if (localStorage.getItem('kt_routine') !== was) bad.push([n, id, v, f, 'its Undo is not the byte']); }
    }
    return { bad: bad.slice(0, 3), did, only, whole, drawn };
  }, seedNo);
  assert(!out.bad.length && out.did > 50 && out.only > 3 && out.whole > 2 && out.drawn > 5, 'seed ' + seedNo + ': ' + J(out).slice(0, 1500));
}));
