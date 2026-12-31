// A past workout for a native screen (build 69, web 20261229-9): every set as it was logged, and what one press changes in it. What it
// says and the bytes it files are typed by hand; the filing itself (_sessFix) is spec 166's.
const { serial, J, eq, day, lift, plan, session, using } = require('../lib/workout')('170');
const { assert } = require('../lib/harness');

const PUSH = [lift('Bench Press', 3, 8, 190, { isMain: true }), lift('Cable Fly', 3, 10, 30), lift('Triceps Pushdown', 3, 10, 50), lift('Plank', 3, 45, 0), lift('Dips', 3, 8, 0)];
// Yesterday: a lift, a superset of two, a hold and one with the body alone. The week before, the same lifts lighter.
const LAST = () => { const s = session(-1, { 'Bench Press': [[185, 8], [185, 8], [190, 6]], 'Cable Fly': [[30, 10], [30, 10]], 'Triceps Pushdown': [[50, 12]], Plank: [[0, 45]] }, { type: 'Push', label: 'Chest + Back', supersets: [1] }); s.exercises[0].rpeLog = [7, 8, 10]; s.exercises[1].rpeLog = ['', 6]; return s; };
const BEFORE = () => session(-8, { 'Bench Press': [[180, 8]], 'Triceps Pushdown': [[47.5, 10], [45, 12]] });
const seed = (more) => plan(PUSH, { edit: (r) => { r.startedAt = 0; }, seed: Object.assign({ kt_sessions: J([LAST(), BEFORE(), session(-15, { 'Cable Fly': [[25, 12]] })]), kt_weights: J({ 'Bench Press': 190, 'Cable Fly': 30, 'Triceps Pushdown': 50 }) }, more || {}) });
const KEY = () => LAST().id + ':' + day(-1), B = '\u00d7';
const read = (p, name, key) => p.evaluate(([k, n]) => { const was = localStorage.getItem('kt_sessions'), o = _pgLog(k, n); if (localStorage.getItem('kt_sessions') !== was) throw new Error('it wrote'); return o; }, [key == null ? KEY() : key, name]);
// One press, filed as the native screen's acts will file it.
const press = (p, what, a, key) => p.evaluate(([k, w, a]) => { const o = _pgLogTo(k, w, a); if (!o.to) return o; const s = _pgLogOf(k).s, did = _sessFix(s.id, o.to, s.date); window.__did = did; return did ? o.say : 'nothing'; }, [key || KEY(), what, a]);
const stands = (p) => p.evaluate(() => { const s = getSessions()[0]; return s.exercises.map((e) => e.name + ': ' + e.weightLog.map((w, i) => w + 'x' + e.reps[i]).join(' ') + ' @' + (e.rpeLog || []).join(',')).concat(s.supersets ? 'tied ' + s.supersets : []); });
const undo = (p) => p.evaluate(() => window.__did.undo());

serial('A: every set as it was logged, in words and as it is typed', () => using({ native: true, seed: seed() }, async (app, p) => {
  const o = await read(p); eq([o.title, o.sub.replace(/^[A-Z][a-z]+, [A-Z][a-z]+ \d+(, \d{4})?/, 'DAY'), o.say, o.add], ['Chest + Back', 'DAY, 7 sets, 5,300 lb lifted', 'Tap a set to put it right. Your records and your working weights follow.', { page: 'log:' + KEY() }], 'its head');
  eq(o.lifts.map((l) => l.sets[0].lines), [['185 lb', '8 reps'], ['30 lb', '10 reps'], ['50 lb', '12 reps'], ['45 s']], 'the same in the two lines of a field');
  eq((await p.evaluate((k) => { const l = getSessions(), s = l[0]; s.startedAt = s.id - 52 * 6e4; lsSet('kt_sessions', l); return _pgLog(k); }, KEY())).sub.replace(/^[A-Z][a-z]+, [A-Z][a-z]+ \d+(, \d{4})?/, 'DAY'), 'DAY, 52 minutes, 7 sets, 5,300 lb lifted', 'and how long it took');
  eq((await p.evaluate((k) => { const s = Object.assign({}, _pgLogOf(k).s, { exercises: [{ name: 'Plank', reps: [45], weightLog: [0] }] }); return _pgFigures(s, 1); }, KEY())), ['52 minutes', '1 set'], 'with nothing lifted no pounds are said');
  eq(o.lifts.map((l) => [l.i, l.name, l.menu.map((m) => m.title + (m.red ? '!' : '') + ' ' + (m.tap.page || m.tap.act).replace(/^(log\.out|log):.*\//, '$1/')).join(', ')].concat(l.sets.map((s) => [s.n, s.text, s.load, s.count, s.effort || '', s.left || ''].join(' | '))).join('\n')), [
    `0\nBench Press\nThis was another exercise log/0, Take it out of this workout! log.out/0\n1 | 185 lb ${B} 8 | 185 | 8 | 7 | 3 more possible\n2 | 185 lb ${B} 8 | 185 | 8 | 8 | 2 more possible\n3 | 190 lb ${B} 6 | 190 | 6 | 10 | to the limit`,
    `1\nCable Fly\nThis was another exercise log/1, Take it out of this workout! log.out/1\n1 | 30 lb ${B} 10 | 30 | 10 |  | \n2 | 30 lb ${B} 10 | 30 | 10 | 6 | 4 or more possible`, `2\nTriceps Pushdown\nThis was another exercise log/2, Take it out of this workout! log.out/2\n1 | 50 lb ${B} 12 | 50 | 12 | 8 | 2 more possible`, '3\nPlank\nThis was another exercise log/3, Take it out of this workout! log.out/3\n1 | 45 s | 0 | 45 |  | '], 'the lifts');
  eq(o.lifts.map((l) => l.sets[0].spoken), ['Set 1, 185 lb, 8 reps, 3 more possible', 'Set 1, 30 lb, 10 reps', 'Set 1, 50 lb, 12 reps, 2 more possible', 'Set 1, 45 seconds'], 'read aloud');
  eq(o.lifts.map((l) => [l.by.load.unit, l.by.load.step, l.by.load.word, l.by.count.word, l.by.count.step, l.by.effort && l.by.effort.text, l.by.effort && l.by.effort.options.map((x) => x.title).join('')]),
    [['lb', 5, 'No weight typed', 'reps', 1, 'How many more could you have done?', '01234+'], ['lb', 2.5, 'No weight typed', 'reps', 1, 'How many more could you have done?', '01234+'], ['lb', 2.5, 'No weight typed', 'reps', 1, 'How many more could you have done?', '01234+'], ['lb', 2.5, 'Body weight', 'seconds', 5, null, null]], 'how each is typed');
  eq([await read(p, null, '1:' + day(-1)), await read(p, null, KEY().replace(day(-1), day(-2))), await read(p, null, 'x'), await read(p, null, '')], [null, null, null, null], 'what is not there');
}));

serial('A: an old log, a lift with no name, kilos', () => using({ seed: seed({ kt_unit_w: 'kg', kt_sessions: J([Object.assign(LAST(), { label: undefined, supersets: undefined, exercises: [{ name: 'Bench Press', sets: [{ reps: '8', weight: 225.5, rpe: 9 }, { reps: 6, weight: 231.5 }] }, { sets: 2, reps: 5, weight: 100 }] })]) }) }, async (app, p) => {
  const o = await read(p); eq([o.title, o.lifts.map((l) => l.name + ': ' + l.sets.map((s) => s.text + ' ' + (s.left || '')).join(', '))], ['Push', [`Bench Press: 102.5 kg ${B} 8 1 more possible, 105 kg ${B} 6 `, `Lift: 45.5 kg ${B} 5 , 45.5 kg ${B} 5 `]], 'read as it is');
  eq(await press(p, 'set', { i: 0, set: 0, count: '7' }), `Bench Press, set 1: 102.5 kg ${B} 7`, 'the reps alone'); eq((await stands(p))[0], 'Bench Press: 225.5x7 231.5x6 @9,', 'the load is not rounded');
}));

serial('B: a set typed anew: what was touched, and no more', () => using({ native: true, seed: seed() }, async (app, p) => {
  const was = await stands(p); eq(was[4], 'tied 1', 'as it was');
  eq(await press(p, 'set', { i: 0, set: 2, load: '187.5' }), `Bench Press, set 3: 187.5 lb ${B} 6`, 'the load'); eq((await stands(p))[0], 'Bench Press: 185x8 185x8 187.5x6 @7,8,10', 'its reps and its effort stay'); await undo(p);
  eq(await press(p, 'set', { i: 0, set: 0, load: '180', count: '9', effort: '9' }), `Bench Press, set 1: 180 lb ${B} 9`, 'all three'); eq((await stands(p))[0], 'Bench Press: 180x9 185x8 190x6 @9,8,10', 'filed'); await undo(p); eq(await stands(p), was, 'and back');
  eq(await press(p, 'set', { i: 1, set: 0, effort: '8' }), `Cable Fly, set 1: 30 lb ${B} 10`, 'an effort nobody had said'); eq((await stands(p))[1], 'Cable Fly: 30x10 30x10 @8,6', 'there now'); await undo(p);
  eq(await press(p, 'set', { i: 3, set: 0, count: '60' }), 'Plank, set 1: 60 s', 'a hold'); await undo(p); eq(await press(p, 'set', { i: 0, set: 0, load: '185', count: '8' }), 'nothing', 'as it stands: nothing to do');
  const no = []; for (const a of [{ i: 0, set: 0, load: 'x' }, { i: 0, set: 0, load: '9999' }, { i: 0, set: 0, count: '0' }, { i: 0, set: 0, count: '201' }, { i: 3, set: 0, count: '3601' }, { i: 0, set: 0, count: '5.5' }, { i: 3, set: 0, count: '30,5' }, { i: 0, set: 0, effort: '3' }, { i: 3, set: 0, effort: '8' }, { i: 0, set: 4, count: '5' }, { i: 7, set: 0, count: '5' }]) { const o = await press(p, 'set', a); no.push([o.error, o.field, o.text].filter(Boolean).join(': ')); }
  eq(no, ['invalid: load: Type the weight, or 0 for none.', 'invalid: load: Up to 5,000 lb.', 'invalid: count: Say how many reps you did.', 'invalid: count: Up to 200 reps.', 'invalid: count: Up to 3,600 seconds.', 'invalid: count: Whole reps only.', 'invalid: count: Whole seconds only.', 'bad-args', 'bad-args', 'stale', 'stale'], 'what cannot be'); eq(await stands(p), was, 'and nothing was written');
}));

serial('B: one set more, one less, and a lift with its last', () => using({ native: true, seed: seed() }, async (app, p) => {
  const was = await stands(p); eq(await press(p, 'set', { i: 0, set: 3 }), 'Bench Press, set 4 added', 'as the last one was'); eq((await stands(p))[0], 'Bench Press: 185x8 185x8 190x6 190x6 @7,8,10,10', 'filed'); await undo(p);
  eq(await press(p, 'set', { i: 0, set: 3, count: '4', effort: '9' }), 'Bench Press, set 4 added', 'with its own reps'); eq((await stands(p))[0], 'Bench Press: 185x8 185x8 190x6 190x4 @7,8,10,9', 'filed'); await undo(p);
  eq(await press(p, 'less', { i: 0, set: 1 }), 'Bench Press, set 2 taken out', 'one less'); eq((await stands(p))[0], 'Bench Press: 185x8 190x6 @7,10', 'that one'); await undo(p);
  eq(await press(p, 'less', { i: 2, set: 0 }), 'Triceps Pushdown taken out', 'its last: the lift goes'); eq((await stands(p)).map((x) => x.split(':')[0]), ['Bench Press', 'Cable Fly', 'Plank'], 'and nothing is tied to what follows'); await undo(p); eq(await stands(p), was, 'and back');
  eq(await press(p, 'out', { i: 0 }), 'Bench Press taken out', 'a lift with all of its sets'); eq((await stands(p)).map((x) => x.split(':')[0]), ['Cable Fly', 'Triceps Pushdown', 'Plank', 'tied 0'].map((x) => x.split(':')[0]), 'nothing is tied to what follows'); await undo(p); eq(await stands(p), was, 'and back');
  await press(p, 'less', { i: 0, set: 0 }); await press(p, 'less', { i: 0, set: 0 }); await press(p, 'less', { i: 0, set: 0 }); eq(await stands(p), ['Cable Fly: 30x10 30x10 @,6', 'Triceps Pushdown: 50x12 @8', 'Plank: 0x45 @8', 'tied 0'], 'the two tied ones moved up together');
  await press(p, 'less', { i: 2, set: 0 }); await press(p, 'less', { i: 1, set: 0 }); await press(p, 'less', { i: 0, set: 0 }); eq((await press(p, 'less', { i: 0, set: 0 })).text, 'It is the last set. You can delete the workout on Progress, on its day.', 'a workout keeps one'); eq([(await press(p, 'out', { i: 0 })).text, (await press(p, 'out', { i: 4 })).error], ['It is the only exercise. You can delete the workout on Progress, on its day.', 'stale'], 'and one lift'); eq((await read(p)).lifts[0].menu.length, 1, 'which is not offered');
  await p.evaluate(() => { const l = getSessions(), e = l[0].exercises[0]; e.sets = 20; e.reps = Array(20).fill(10); e.weightLog = Array(20).fill(30); lsSet('kt_sessions', l); }); eq((await press(p, 'set', { i: 0, set: 20 })).text, 'Twenty sets are the most.', 'nor more than twenty');
  eq([(await press(p, 'less', { i: 0, set: 20 })).error, (await press(p, 'less', { i: 0, set: 21 })).error], ['stale', 'stale'], 'none there to take out');
}));

serial('B: the lift it really was, and one left out then', () => using({ native: true, seed: seed() }, async (app, p) => {
  const was = await stands(p); eq(await press(p, 'name', { i: 2, name: ' Rope Pushdown ' }), 'Now logged as Rope Pushdown', 'another name'); eq((await stands(p)).slice(2), ['Rope Pushdown: 50x12 @8', 'Plank: 0x45 @8', 'tied 1'], 'its sets, and still tied'); await undo(p);
  eq([(await press(p, 'name', { i: 2, name: 'Bench Press' })).text, (await press(p, 'name', { i: 2, name: 'Bench Press (Backoff)' })).text, (await press(p, 'name', { i: 2, name: ' ' })).error, (await press(p, 'name', { i: 9, name: 'Dips' })).error], ['Bench Press is in this workout already.', 'Bench Press is in this workout already.', 'bad-args', 'stale'], 'not one that is there'); eq([(await press(p, 'name', { i: 2, name: 'flat barbell bench press' })).text, (await press(p, 'lift', { name: 'cable flyes', load: '30', count: '10' })).text], ['Bench Press is in this workout already.', 'Cable Fly is in this workout already.'], 'nor by another name');
  eq(await press(p, 'name', { i: 2, name: 'Triceps Pushdown' }), 'nothing', 'its own'); let o = await read(p, 'Dips'); eq([o.title, o.sub, o.set.load, o.set.count, o.by.load.word], ['Dips', 'Set 1', '0', '', 'Body weight'], 'one never done: how many is asked');
  eq((await press(p, 'lift', { name: 'Dips' })).text, 'Say how many reps you did.', 'and has to be said'); eq(await press(p, 'lift', { name: 'Dips', load: '0', count: '12' }), 'Dips added', 'said'); eq((await stands(p)).slice(3), ['Plank: 0x45 @8', 'Dips: 0x12 @', 'tied 1'], 'behind the others'); await undo(p);
  eq(await press(p, 'lift', { name: 'Face Pull', load: '42.5', count: '15', effort: '8' }), 'Face Pull added', 'with its load'); eq((await stands(p))[4], 'Face Pull: 42.5x15 @8', 'and its effort'); await undo(p); eq(await stands(p), was, 'and back'); eq((await press(p, 'lift', { name: 'Plank', count: '30' })).text, 'Plank is in this workout already.', 'nor twice');
  await press(p, 'less', { i: 2, set: 0 }); o = await read(p, 'Triceps Pushdown'); eq([o.set.text, o.set.load, o.set.count], [`47.5 lb ${B} 10`, '47.5', '10'], 'one done before: as its best set was the time before');
  for (const [a, want] of [[{}, '47.5x10'], [{ count: '12' }, '47.5x12'], [{ load: '50' }, '50x10']]) { eq(await press(p, 'lift', Object.assign({ name: 'Triceps Pushdown' }, a)), 'Triceps Pushdown added', 'taken as it stands: ' + J(a)); eq((await stands(p)).filter((x) => /^Triceps/.test(x)), ['Triceps Pushdown: ' + want + ' @'], 'what the sheet showed is what is filed: ' + J(a)); await undo(p); } eq(await read(p, 'Plank'), null, 'not one that is there');
  o = await read(p, 'Cable Fly', BEFORE().id + ':' + day(-8)); eq(o.set.text, `25 lb ${B} 12`, 'an older workout: as it was before that one, not since');
}));

serial('B: a press changes what it was shown on, or nothing: an answer that was lost, an Undo meanwhile', () => using({ native: true, seed: seed() }, async (app, p) => {
  const was = await stands(p), S2 = 'Set 2, 185 lb, 8 reps, 2 more possible', S3 = 'Set 3, 190 lb, 6 reps, to the limit', no = async (w, a) => (await press(p, w, a)).error;
  eq(await press(p, 'set', { i: 0, set: 1, count: '6', was: S2 }), `Bench Press, set 2: 185 lb ${B} 6`, 'the set that was shown'); eq(await no('set', { i: 0, set: 1, count: '7', was: S2 }), 'stale', 'it reads otherwise by now'); await undo(p);
  eq(await no('set', { i: 0, set: 3, was: S2 }), 'stale', 'another one is the last by now: nothing is put behind it'); eq(await press(p, 'set', { i: 0, set: 3, was: S3 }), 'Bench Press, set 4 added', 'one more behind the last one shown'); eq(await no('set', { i: 0, set: 3, count: '4', was: S3 }), 'stale', 'pressed again: the one just added is not written over'); eq((await stands(p))[0], 'Bench Press: 185x8 185x8 190x6 190x6 @7,8,10,10', 'it stands'); await undo(p);
  eq([await no('less', { i: 0, set: 1, was: S3 }), await press(p, 'less', { i: 0, set: 1, was: S2 }), await no('less', { i: 0, set: 1, was: S2 })], ['stale', 'Bench Press, set 2 taken out', 'stale'], 'one less'); await undo(p);
  eq([await no('name', { i: 2, name: 'Rope Pushdown', was: 'Cable Fly' }), await press(p, 'name', { i: 2, name: 'Rope Pushdown', was: 'Triceps Pushdown' })], ['stale', 'Now logged as Rope Pushdown'], 'another name'); await undo(p);
  eq([await no('out', { i: 0, name: 'Cable Fly' }), await press(p, 'out', { i: 0, name: 'Bench Press' }), await no('out', { i: 0, name: 'Bench Press' })], ['stale', 'Bench Press taken out', 'stale'], 'an exercise'); await undo(p); eq(await stands(p), was, 'and back');
  eq((await read(p)).lifts.map((l) => l.menu[1].tap.value), ['Bench Press', 'Cable Fly', 'Triceps Pushdown', 'Plank'], 'its menu names it');
  await p.evaluate(() => { setUnitW('kg'); }); eq(await no('set', { i: 0, set: 1, load: '180', was: S2 }), 'stale', 'typed as pounds, and it is kilos by now');
}));

serial('B: in kilos one left out then is filed as it was lifted before, not as it reads; a carry and what lifts nothing go further than reps with a weight do', () => using({ native: true, seed: seed({ kt_unit_w: 'kg' }) }, async (app, p) => {
  await press(p, 'less', { i: 2, set: 0 }); const o = await read(p, 'Triceps Pushdown'); eq(o.set.load, '21.5', 'shown'); eq(await press(p, 'lift', { name: 'Triceps Pushdown', load: '21.5', count: '10' }), 'Triceps Pushdown added', 'pressed as it is shown'); eq((await stands(p)).filter((x) => /^Triceps/.test(x)), ['Triceps Pushdown: 47.5x10 @'], 'the pounds it was'); await undo(p);
  eq((await press(p, 'set', { i: 0, set: 0, load: '2300' })).text, 'Up to 2,250 kg.', 'the most'); eq(await press(p, 'lift', { name: 'Farmer Carry', load: '40', count: '400' }), 'Farmer Carry added', 'four hundred steps'); eq([(await press(p, 'lift', { name: 'Leg Press', load: '100', count: '201' })).text, await press(p, 'lift', { name: 'Jumping Jacks', count: '250' })], ['Up to 200 reps.', 'Jumping Jacks added'], 'what lifts nothing may be done as often as one likes');
}));

const choose = (p, key, text) => p.evaluate(([k, t]) => _pgChoose(k, t), ['log:' + KEY() + key, text || '']);
serial('C: which lift: what the day has in the programme, what was done, what is found', () => using({ seed: seed() }, async (app, p) => {
  let o = await choose(p, ''); eq([o.title, o.lists.map((l) => l.title + ': ' + l.rows.map((r) => r.title).join(', '))], ['Add to this workout', ['On Push in your programme: Dips']], 'one left out'); o = await choose(p, '/2'); eq([o.title, o.lists[0].title, o.lists[0].rows.some((r) => r.title === 'Bench Press')], ['What was it?', 'Works the same muscles', false], 'another name');
  o = await choose(p, '/2', 'bench press'); eq(o.lists[0].rows.find((r) => r.title === 'Bench Press').off, 'In this workout', 'said of what is there'); eq((await choose(p, '', 'Zercher thing')).make, { id: 'Zercher thing', title: 'Make \u201cZercher thing\u201d your own exercise' }, 'one of your own');
  eq([await choose(p, '/9'), await p.evaluate(() => _pgChoose('log:1:2026-01-01'))], [null, null], 'not there'); await p.evaluate(() => { getCustomRoutine().startedAt = Date.now(); }); eq((await choose(p, '')).lists.map((l) => l.title), [], 'a workout of an older round: this programme says nothing of it');
  await p.evaluate(() => { localStorage.removeItem('kt_routine'); _lsCache = {}; }); o = await choose(p, ''); eq([o.title, o.lists], ['Add to this workout', []], 'no programme: the workout is still there');
}));

for (const kg of [false, true]) serial('D: two hundred presses at random leave what a simple list of sets would' + (kg ? ', in kilos' : ''), () => using({ native: true, seed: seed(kg ? { kt_unit_w: 'kg' } : {}) }, async (app, p) => {
  const seedNo = Number(process.env.FP170_SEED) || (Date.now() % 1e6);
  const out = await p.evaluate(([key, seedNo, kg]) => {
    let x = seedNo; const R = (n) => { x = (x + 0x6D2B79F5) >>> 0; let t = Math.imul(x ^ (x >>> 15), x | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) % n; }, bad = [];
    const at = () => _pgLogOf(key), M = at().to.map((l) => ({ name: l.name, tie: 0, sets: l.sets.map((s) => [s[0], s[1], s[2]]) })); M[1].tie = M[2].tie = 1;
    const NEW = ['Dips', 'Face Pull', 'Leg Press', 'Hammer Curl', 'Goblet Squat', 'Arnold Press'];
    for (let n = 0; n < 200 && !bad.length; n++) {
      const i = R(M.length), l = M[i], k = R(l.sets.length + 1), what = ['set', 'set', 'less', 'set', 'lift', 'name', 'out'][R(7)], a = { i, set: k }; let ok = true;
      if (what === 'set') { const y = l.sets[k] || l.sets[l.sets.length - 1].slice(); if (l.sets.length >= 20 && k === l.sets.length) ok = false; else { const z = y.slice(); if (R(2)) { const y = R(80) * (kg ? 1.25 : 2.5); if (!kg || Math.round(z[1] / 2.2046226218 * 2) / 2 !== y) z[1] = wStore(y); a.load = String(y); } if (R(2)) { z[0] = 1 + R(20); a.count = String(z[0]); } if (l.name !== 'Plank' && R(2)) { z[2] = 6 + R(5); a.effort = String(z[2]); } l.sets[k] = z; } }
      else if (what === 'out') { if (M.length === 1) ok = false; else { if (l.tie) M.forEach((m) => { m.tie = 0; }); M.splice(i, 1); } }
      else if (what === 'less') { if (k >= l.sets.length || (M.length === 1 && l.sets.length === 1)) ok = false; else { l.sets.splice(k, 1); if (!l.sets.length) { if (l.tie) M.forEach((m) => { m.tie = 0; }); M.splice(i, 1); } } }
      else { a.name = NEW[R(NEW.length)]; if (M.some((m) => m !== (what === 'name' ? l : 0) && m.name === a.name)) ok = false; else if (what === 'name') l.name = a.name; else { a.load = '20'; a.count = '9'; M.push({ name: a.name, tie: 0, sets: [[9, wStore(20), undefined]] }); } }
      const o = _pgLogTo(key, what, a); if (!!o.to !== ok) { bad.push([n, what, a, o.error || 'taken']); break; }
      if (o.to) { const s = at().s; _sessFix(s.id, o.to, s.date); }
      const S = at(), got = S.to.map((l, i) => ({ name: l.name, tie: (S.s.supersets || []).some((t) => t === i || t === i - 1) ? 1 : 0, sets: l.sets.map((s) => [s[0], s[1], s[2] || undefined]) })), want = M.map((l) => ({ name: l.name, tie: l.tie, sets: l.sets.map((s) => [s[0], s[1], s[2] || undefined]) }));
      if (JSON.stringify(got) !== JSON.stringify(want)) bad.push([n, what, a, got, want]);
    }
    return bad;
  }, [KEY(), seedNo, kg]);
  assert(!out.length, 'seed ' + seedNo + ': ' + J(out).slice(0, 900));
}));
