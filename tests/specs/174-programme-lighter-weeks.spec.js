// Rules of the programme's engine that no case held until each of them was broken in turn (30 Dec 2026): what a lift put in or swapped in is
// given in a lighter week, and the buttons and words of the web's sheet for one exercise. The programme and every answer are typed by hand.
const { serial, J, eq, lift, plan, session, using } = require('../lib/workout')('174');

const light = (w) => w % 4 === 0, R = (name, sets, reps, weight, rpe, o) => Object.assign(lift(name, sets, reps, weight, o), { rpe });   // weeks 4, 8 and 12
const PUSH = (w) => (light(w) ? [R('Bench Press', 2, 6, 130, 6, { isMain: true }), R('Overhead Press', 2, 8, 70, 6), R('Cable Fly', 2, 10, 20, 6), R('Triceps Pushdown', 1, 10, 35, 5)]
  : [R('Bench Press', 4, 6, 170 + w * 5, 8, { isMain: true }), R('Overhead Press', 3, 10, 100, 8), R('Cable Fly', 3, 12, 30, 8), R('Triceps Pushdown', 4, 10, 50, 9)]);
const PULL = (w) => [R('Barbell Row', 3, 8, light(w) ? 100 : 150, 8, { isMain: true }), R('Pull Up', 3, 8, 0, 8), R('Plank', 3, 30, 0, 8)];
const LOG = { kt_sessions: J([session(-1, { 'Bench Press': [[185, 6]], 'Arnold Press': [[35, 10]] })]) };
const seed = () => plan(PUSH, { week: 3, seed: LOG, edit: (r) => { r.startedAt = 0; r.weekPlan = ['Push', 'Pull', 'Rest', 'Push', 'Rest', 'Arms', 'Rest']; r.weeks.forEach((w, i) => { delete w.weekPlan; w.pull = PULL(i + 1); w.arms = [R('Barbell Curl', 3, 10, 0, 8, { isMain: true })]; w.legs = []; w.bName = light(i + 1) ? 'Deload' : 'BASE'; }); } });
// A lift in some weeks after a change made on a copy: "3x10 @8 50" is its sets, reps, effort and load, "-" that it is not on the day.
const made = (p, change, key, name, weeks) => p.evaluate(`(() => { const cr = JSON.parse(JSON.stringify(getCustomRoutine())); (${change})(cr); return ${J(weeks)}.map((w) => { const r = (cr.weeks[w - 1][${J(key)}] || []).find((x) => x.name === ${J(name)}); return r ? r.sets + 'x' + r.reps + ' @' + r.rpe + ' ' + r.weight : '-'; }); })()`);

serial('A: put in for good, a lighter week gives it the sets, reps and effort its other lifts have there', () => using({ seed: seed() }, async (app, p) => {
  eq(await made(p, "(cr) => _progAdd(cr, 'push', { name: 'Dips', sets: 5, reps: 12, rpe: 9, weight: 0 }, 2, null, { firstIsMain: false })", 'push', 'Dips', [2, 3, 4, 5, 8]), ['-', '5x12 @9 0', '2x10 @6 0', '5x12 @9 0', '2x10 @6 0'], 'the middle one of 2, 2 and 1 sets, of 8, 10 and 10 reps, of 6, 6 and 5');
  eq(await made(p, "(cr) => _progAdd(cr, 'push', { name: 'Plank', sets: 3, reps: 45, rpe: 8, weight: 0 }, 2, null, { firstIsMain: false })", 'push', 'Plank', [3, 4]), ['3x45 @8 0', '2x45 @6 0'], 'seconds are no reps: a hold keeps its own');
}));

serial('A: a weight in a lighter week: typed for it, it stands; known from working weeks, it takes the share the day has there', () => using({ seed: seed() }, async (app, p) => {
  const add = (day, name, lb, o) => `(cr) => _progAdd(cr, '${day}', { name: '${name}', sets: 3, reps: 10, rpe: 7, weight: ${lb} }, 3, null, Object.assign({ firstIsMain: false }, ${J(o || {})}))`, loads = async (...a) => (await made(p, ...a)).map((x) => x.split(' ').pop());
  eq(await loads(add('push', 'Arnold Press', 50, { onlyThisWeek: true }), 'push', 'Arnold Press', [3, 4, 5]), ['-', '50', '-'], 'week 4 alone, 50 lb typed');
  eq(await loads(add('push', 'Arnold Press', 50, { onlyThisWeek: true, workScale: true }), 'push', 'Arnold Press', [3, 4, 5]), ['-', '35', '-'], 'week 4 alone, 50 lb is what it is trained with: seven tenths, as the three beside it');
  eq(await loads(add('push', 'Arnold Press', 50), 'push', 'Arnold Press', [3, 4, 5, 8]), ['-', '35', '50', '35'], 'from week 4 on'); eq(await loads(add('arms', 'Hammer Curl', 100), 'arms', 'Hammer Curl', [3, 4, 5]), ['-', '60', '100'], 'no other weight on the day: six tenths');
  const swap = (day, from, to, lb) => `(cr) => _progSwap(cr, '${day}', '${from}', '${to}', 3, ${lb}, { workScale: true, markOwner: true })`;
  eq(await loads(swap('push', 'Overhead Press', 'Arnold Press', 50), 'push', 'Arnold Press', [3, 4, 5]), ['-', '35', '50'], 'in the place of one with 70 of 100 there'); eq(await loads(swap('pull', 'Pull Up', 'Lat Pulldown', 120), 'pull', 'Lat Pulldown', [3, 4, 5]), ['-', '80', '120'], 'of one with no weight: as the row beside it, 100 of 150');
  eq(await loads(swap('arms', 'Barbell Curl', 'Preacher Curl', 100), 'arms', 'Preacher Curl', [3, 4, 5]), ['-', '60', '100'], 'and nothing beside it: six tenths');
}));

serial('A: a weight known from working weeks, given in a lighter one, starts at the next working week that has the lift', () => using({ seed: seed() }, async (app, p) => {
  const loads = async (...a) => (await made(p, ...a)).map((x) => x.split(' ').pop());
  eq(await loads("(cr) => { cr.weeks[4].push = cr.weeks[4].push.filter((r) => r.name !== 'Overhead Press'); _progCarryLoad(cr, 'push', 'Overhead Press', 3, 110, { workScale: true }); }", 'push', 'Overhead Press', [3, 4, 5, 6, 7, 8, 9]), ['100', '70', '-', '110', '110', '77.5', '110'], 'week 5 has none of it');
  eq(await loads("(cr) => { cr.weeks[3].push[2].weight = 0; _progSwap(cr, 'push', 'Cable Fly', 'Pec Deck', 3, 40, { workScale: true, markOwner: true }); }", 'push', 'Pec Deck', [3, 4]), ['-', '27.5'], 'in the place of one without a weight there: seven tenths of 40, as the others beside it');
}));

serial('A: the coach\u2019s swap goes by its new name in the order kept of that day, and leaves another day\u2019s', () => using({ seed: seed() }, async (app, p) => {
  eq(await p.evaluate(() => { const cr = JSON.parse(JSON.stringify(getCustomRoutine())); cr.weeks[3].ord = { pull: ['Pull Up', 'Barbell Row', 'Plank'] }; cr.weeks[4].ord = { push: ['Cable Fly', 'Bench Press', 'Overhead Press', 'Triceps Pushdown'] };
    _progSwap(cr, 'push', 'Cable Fly', 'Pec Deck', 3, 40, { workScale: true }); return [3, 4].map((i) => [cr.weeks[i].push.find((r) => r.name === 'Pec Deck').weight, cr.weeks[i].ord]); }), [[27.5, { pull: ['Pull Up', 'Barbell Row', 'Plank'] }], [40, { push: ['Pec Deck', 'Bench Press', 'Overhead Press', 'Triceps Pushdown'] }]], 'two thirds of 40 in the lighter week, as the one before it had');
}));

// Asked for one lighter week alone, the numbers he names are that week's. They had given way to the middle of the others there: 3 sets of 15 asked for, 2 of 10 on the day (30 Dec 2026, found at random).
serial('A: the Coach adds one for a lighter week alone: what he names stands, the rest is the week\u2019s own', () => using({ seed: seed() }, async (app, p) => {
  const first = await p.evaluate(() => localStorage.getItem('kt_routine')), tool = (o) => p.evaluate(([first, o]) => { localStorage.setItem('kt_routine', first); _lsCache = {}; const q = executeCoachTool('edit_programme_exercise', Object.assign({ day: 'Push', action: 'add', from_week: 4 }, o)); return [q.ok].concat([4, 5, 8].map((w) => { const r = getCustomRoutine().weeks[w - 1].push.find((x) => x.name === o.exercise); return r ? r.sets + 'x' + r.reps + ' @' + r.rpe + ' ' + r.weight + (r.rec === undefined ? '' : ', marked') : '-'; })); }, [first, o]);
  eq(await tool({ exercise: 'Face Pull', sets: 3, reps: 15, rpe: 7, weight: 20, only_this_week: true }), [true, '3x15 @7 20', '-', '-'], 'all of it named'); eq(await tool({ exercise: 'Face Pull', reps: 15, only_this_week: true }), [true, '2x15 @6 0', '-', '-'], 'the repetitions alone');
  eq(await tool({ exercise: 'Face Pull', sets: 3, reps: 15, rpe: 7, weight: 30 }), [true, '2x10 @6 20', '3x15 @7 30', '2x10 @6 20'], 'from there on, a lighter week has what its others have');
}));

serial('A: changed set by set, a row\u2019s own weight is its first set\u2019s', () => using({ seed: seed() }, async (app, p) => {
  const run = (k, lb) => p.evaluate(([k, lb]) => { const cr = JSON.parse(JSON.stringify(getCustomRoutine())); Object.assign(cr.weeks[2].push[0], { sets: 3, reps: [5, 8, 8], weight: 225, weights: [225, 185, 185] }); _progEditRun(cr, 'push', 'Bench Press', 2, k, { weight: lb }, { markOwner: true }); const r = cr.weeks[2].push[0]; return [r.weight, r.weights]; }, [k, lb]);
  eq([await run(0, 235), await run(1, 195)], [[235, [235, 185, 185]], [225, [225, 195, 195]]], 'the top set, and the two after it');
}));

serial('A: two rows of one lift, both the owner\u2019s, are made one row of the owner\u2019s', () => using({ seed: seed() }, async (app, p) => {
  eq(await p.evaluate(() => { const w = { push: [{ name: 'Bench Press', sets: 3, reps: 5, weight: 185 }, { name: 'Dips', sets: 1, reps: 5, weight: 40, rec: null }, { name: 'Dips', sets: 2, reps: 8, weight: 25, rec: null }] }, did = _progMergeLift(w, 'push', 'Dips'); return [did, w.push.length, w.push[1].sets, w.push[1].rec === null]; }), [true, 2, 3, true], 'three sets, and no version of the coach\u2019s');
}));

serial('W: the web\u2019s sheet: a weight with its unit, how far its buttons go, Make main lift where it is not, what may take its place', () => using({ seed: seed() }, async (app, p) => {
  const open = (slot, name) => p.evaluate(([s, n]) => { if (!document.querySelector('.kt-rt-step')) openRoutines(); _rtOpenEdit(s, n); }, [slot, name]), steps = () => p.evaluate(() => [...document.querySelectorAll('.kt-rt-step')].map((e) => e.querySelector('.kt-rt-step-l').firstChild.textContent + ' ' + e.querySelector('.kt-rt-step-v').textContent));
  const links = () => p.evaluate(() => [...document.querySelectorAll('.kt-rt-link')].map((e) => e.textContent)), more = async (what, n, less) => { for (let i = 0; i < n; i++) await p.click(`.kt-rt-sb[aria-label="${less ? 'Less' : 'More'} ${what}"]`); return (await steps()).find((x) => x.indexOf(what) === 0); };
  await open('Push', 'Bench Press'); eq([await steps(), await links()], [['Sets 4', 'Reps 6', 'Weight 185 lb', 'RPE 8', 'Place 1 of 4'], ['Remove from this day']], 'the main lift');
  eq([await more('Sets', 7), await more('Sets', 10, true), await more('RPE', 3), await more('RPE', 6, true)], ['Sets 10', 'Sets 1', 'RPE 10', 'RPE 5'], 'from 1 to 10 sets, from 5 to 10');
  await open('Push', 'Overhead Press'); eq([await steps(), await links()], [['Sets 3', 'Reps 10', 'Weight 100 lb', 'RPE 8', 'Place 2 of 4'], ['Make main lift', 'Remove from this day']], 'another');
  await p.evaluate(() => { _rtEdit.reps = 49; }); eq(await more('Reps', 2), 'Reps 50', 'fifty reps'); await p.evaluate(() => { _rtEdit.reps = 2; }); eq(await more('Reps', 2, true), 'Reps 1', 'one');
  await open('Pull', 'Plank'); eq((await steps()).slice(1, 3), ['Seconds 30', 'Weight \u2014'], 'a hold with no weight'); await p.evaluate(() => { _rtEdit.reps = 595; }); eq(await more('Seconds', 2), 'Seconds 600', 'ten minutes'); await p.evaluate(() => { _rtEdit.reps = 10; }); eq(await more('Seconds', 2, true), 'Seconds 5', 'five seconds');
  const hits = () => p.evaluate(() => [...document.querySelectorAll('.kt-bd-hit')].map((e) => e.firstChild.textContent + ': ' + e.querySelector('span').textContent)); await open('Push', 'Overhead Press'); await p.evaluate(() => { _rtEdit.picking = true; _rtEdit.q = ''; _paintRoutines(); });
  eq((await hits())[0], 'Arnold Press: 35 lb last time', 'what works the same, and when it was done'); await p.evaluate(() => { _rtEdit.q = 'arnold'; _paintRoutines(); }); eq((await hits())[0], 'Arnold Press: Push', 'what is found, and where it belongs');
}));
