// The programme's editor from any week (web 20261229-7): the draft of a change carries its own week (e.c), and what it does is
// said in one sentence read off the programme before and after. Routines makes its changes from this week on, as before.
const { serial, J, eq, lift, plan, using } = require('../lib/workout')('167');
const { assert } = require('../lib/harness');

const SEED = Number(process.env.FP167_SEED || 1), RUNS = Number(process.env.FP167_RUNS || 300);
const PUSH = (w) => [lift('Bench Press', w === 6 || w === 12 ? 2 : w < 7 ? 4 : 5, w < 7 ? 6 : 4, w === 6 || w === 12 ? 130 : 175 + w * 5, { isMain: true }), lift('Overhead Press', 3, 8, 95), lift('Cable Fly', 3, 12, 30, { ss: true }), lift('Triceps Pushdown', 3, 12, 50), lift('Plank', 3, 45, 0)];
const twelve = (o) => plan(PUSH, Object.assign({ edit: (r) => r.weeks.forEach((w, i) => { if (i === 5 || i === 11) w.bName = 'Deload'; }) }, o || {}));

// What Routines would do in week k, against the draft with its own week, on random programmes and drafts.
serial('A: a draft of week 9 does in week 3 what Routines does once it is week 9', () => using({ seed: twelve() }, async (app, p) => {
  const bad = await p.evaluate(([seed, runs]) => {
    let s = seed; const rnd = (n) => { s = (s * 1103515245 + 12345) & 0x7fffffff; return Math.floor((s / 0x7fffffff) * n) % n; }, any = (a) => a[rnd(a.length)], out = [];
    const keep = currentWeek, J = JSON.stringify, base = J(getCustomRoutine());
    for (let i = 0; i < runs && out.length < 3; i++) {
      const cr = JSON.parse(base);
      for (let j = 0; j < rnd(5); j++) { const w = cr.weeks[rnd(12)].push; if (rnd(3)) { const r = any(w); r.weight = rnd(4) ? 20 + rnd(60) * 5 : 0; r.reps = any([5, 8, 10, '8-10', 'Max']); } else if (w.length > 2) w.splice(rnd(w.length), 1); }
      const c = rnd(12), row = cr.weeks[c].push.length && any(cr.weeks[c].push); if (!row) continue;
      const how = (e) => { if (rnd2[0]) e.sets = 1 + rnd2[1]; if (rnd2[2] && e.repsPlain) e.reps = 3 + rnd2[3]; if (rnd2[4]) e.w = Math.max(0, e.w + (rnd2[5] - 4) * 5); if (rnd2[6]) e.rpe = 6 + rnd2[7]; e.scope = rnd2[8] ? 'from' : 'only'; e.every = !!rnd2[9]; e.climb = rnd2[10] ? 'climb' : 'hold'; if (rnd2[11] === 0) e.swapTo = 'Dumbbell Shoulder Press'; e.at = Math.min(e.places - 1, rnd2[12]); return e; };
      const rnd2 = [rnd(2), rnd(6), rnd(2), rnd(12), rnd(3), rnd(9), rnd(2), rnd(4), rnd(4), rnd(2), rnd(2), rnd(6), rnd(5)];
      const a = JSON.parse(J(cr)), b = JSON.parse(J(cr));
      currentWeek = c + 1; const da = how(_rtDraft(cr, 'Push', row.name, c)); delete da.c; const ra = _rtApply(a, da);
      currentWeek = 1 + rnd(12); const rb = _rtApply(b, how(_rtDraft(cr, 'Push', row.name, c)));
      if (ra !== rb || J(a) !== J(b)) out.push([i, c + 1, row.name, ra, rb]);
    }
    currentWeek = keep; return out;
  }, [SEED, RUNS]);
  eq(bad, [], 'the same programme either way');
}));

const said = (p, name, c, fields, edit) => p.evaluate(([n, c, f, edit]) => {
  const cr = JSON.parse(JSON.stringify(getCustomRoutine())); if (edit) new Function('cr', edit)(cr);
  const e = Object.assign(_rtDraft(cr, 'Push', n, c - 1), f), t = _pgTry(cr, e); return t.refused ? 'refused' : t.say;
}, [name, c, fields, edit || null]);

serial('B: what a change does, in one sentence', () => using({ seed: twelve() }, async (app, p) => {
  const PYR = "[2,3].forEach(function(i){ var r=cr.weeks[i].push[0]; r.sets=3; r.reps=[8,6,4]; r.weights=[185,205,225]; r.weight=225; });";
  const T = [
    ['Bench Press', 3, {}, ''],
    ['Bench Press', 3, { w: 200 }, '200 lb from week 3 on, up to 240 lb by week 11.'],
    ['Bench Press', 3, { w: 200, scope: 'only' }, '200 lb in week 3 alone.'],
    ['Bench Press', 12, { w: 140 }, '140 lb in week 12, the last one.'],
    ['Bench Press', 6, { w: 140 }, '140 lb in week 6 alone.'],   // a lighter week's own
    ['Bench Press', 10, { w: 150 }, '150 lb from week 10 on, up to 152.5 lb by week 11.'],
    ['Bench Press', 11, { w: 200 }, '200 lb from week 11 on.'],
    ['Overhead Press', 3, { w: 100 }, '100 lb from week 3 on, up to 107.5 lb by week 10.'],
    ['Overhead Press', 3, { w: 100, climb: 'hold' }, '100 lb from week 3 on.'],
    ['Overhead Press', 3, { w: 0 }, 'No weight from week 3 on: you choose it as you train.'],
    ['Bench Press', 3, { sets: 5 }, '5 sets of 6 from week 3 on. Weeks 7 to 11 have 5 sets of 4. Lighter weeks keep their own sets.'],
    ['Bench Press', 3, { sets: 3, every: true }, '3 sets of 6 from week 3 on. Weeks 7 to 11 have 3 sets of 4. Lighter weeks keep their own sets.'],
    ['Bench Press', 3, { sets: 5, scope: 'only' }, '5 sets of 6 in week 3 alone.'],
    ['Bench Press', 8, { reps: 3 }, '5 sets of 3 from week 8 on. The lighter week keeps its own reps.'],
    ['Bench Press', 3, { sets: 5, reps: 5, w: 195 }, '5 sets of 5 at 195 lb from week 3 on, up to 230 lb by week 11. Weeks 7 to 11 have 5 sets of 4. Lighter weeks keep their own sets and reps.'],
    ['Bench Press', 3, { reps: 5 }, '4 sets of 5 from week 3 on. Weeks 7 and 9 to 11 have 5 sets of 4, week 8 has 3 sets of 3. Lighter weeks keep their own reps.', 'Object.assign(cr.weeks[7].push[0], {sets:3, reps:3});'],
    ['Bench Press', 3, { reps: 5 }, '4 sets of 5 from week 3 on. 5 later weeks have sets and reps of their own. Lighter weeks keep their own reps.', 'Object.assign(cr.weeks[7].push[0], {sets:3, reps:3}); Object.assign(cr.weeks[9].push[0], {sets:1, reps:1});'],
    ['Bench Press', 3, { reps: 5 }, '4 sets of 5 from week 3 on. Weeks 7 and 8 have 5 sets of 4. Lighter weeks keep their own reps.', '[8,9,10].forEach(function(i){ Object.assign(cr.weeks[i].push[0], {sets:4, reps:6}); });'],
    ['Bench Press', 3, { reps: 5 }, '4 sets of 5 from week 3 on. Week 11 has 5 sets of 4. Lighter weeks keep their own reps.', '[6,7,8,9].forEach(function(i){ cr.weeks[i].push.shift(); });'],
    ['Bench Press', 3, { w: 235 }, '3 sets: 8, 6, 4 at 192.5 to 235 lb from week 3 on, up to 240 lb by week 11. Week 5 has 4 sets of 6, weeks 7 to 11 have 5 sets of 4.', PYR],
    ['Overhead Press', 3, { rpe: 7 }, '3 more possible in each set from week 3 on. Lighter weeks keep their own effort.'],
    ['Overhead Press', 3, { reps: 6 }, '3 sets of 6 from week 3 on. Week 5 has 3 sets to the limit. Lighter weeks keep their own reps.', "cr.weeks[4].push[1].reps='Max';"],
    ['Plank', 3, { reps: 60 }, '3 sets of 60 s from week 3 on. Lighter weeks keep their own time.'],
    ['Overhead Press', 3, { at: 0 }, 'First on the day from week 3 on.'],
    ['Overhead Press', 3, { at: 0, w: 100, climb: 'hold' }, '100 lb and first on the day from week 3 on.'],
    ['Overhead Press', 3, { sets: 4, rpe: 7, at: 3 }, '4 sets of 8, 3 more possible in each set and fourth on the day from week 3 on. Lighter weeks keep their own sets and effort.'],
    ['Triceps Pushdown', 3, { at: 0, scope: 'only' }, 'First on the day in week 3 alone.'],   // its pair comes along
    ['Overhead Press', 3, { swapTo: 'Dumbbell Shoulder Press', w: 50 }, 'Dumbbell Shoulder Press instead of Overhead Press from week 3 on, with 3 sets of 8 at 50 lb.'],
    ['Bench Press', 3, { swapTo: 'Incline Press', w: 150 }, 'Incline Press instead of Bench Press from week 3 on, with 4 sets of 6 at 150 lb, up to 182.5 lb by week 11. Weeks 7 to 11 have 5 sets of 4.'],
    ['Overhead Press', 3, { swapTo: 'Dumbbell Shoulder Press' }, 'Dumbbell Shoulder Press instead of Overhead Press from week 3 on, with 3 sets of 8 at a weight you choose as you train.'],
    ['Overhead Press', 3, { swapTo: 'Pull-Ups', scope: 'only' }, 'Pull-Ups instead of Overhead Press in week 3 alone, with 3 sets of 8 at body weight.'],
    ['Bench Press', 3, { swapTo: 'Incline Press', w: 150 }, 'Incline Press instead of Bench Press from week 3 on, with 3 sets: 8, 6, 4 at 122.5 to 150 lb, up to 152.5 lb by week 11. Week 5 has 4 sets of 6, weeks 7 to 11 have 5 sets of 4.', PYR],
    ['Overhead Press', 3, { sets: 4, w: 0 }, '4 sets of 8 at a weight you choose as you train from week 3 on. Lighter weeks keep their own sets.'],
    ['Pull-Ups', 3, { w: 0 }, 'Body weight alone from week 3 on.', "cr.weeks.forEach(function(w){ w.push.push({name:'Pull-Ups', sets:3, reps:8, weight:25, rpe:8}); });"],
    ['Pull-Ups', 3, { w: 30, climb: 'hold' }, '+30 lb from week 3 on.', "cr.weeks.forEach(function(w){ w.push.push({name:'Pull-Ups', sets:3, reps:8, weight:25, rpe:8}); });"],
    ['Overhead Press', 3, { swapTo: 'Bench Press' }, 'refused'],
  ];
  // each part for the weeks it reaches: in a lighter week the weight is its own whatever is asked for the rest, and a week keeps its effort
  const EFFORT = 'cr.weeks.forEach(function(w, i){ w.push[0].rpe=i<4 ? 7 : 8; });', ALIKE = "cr.weeks.forEach(function(w, i){ if(i===5 || i===11) w.push[1].sets=4; });";
  T.push(['Bench Press', 6, { w: 140, sets: 3, every: true }, '140 lb in week 6 alone, 3 sets of 6 from week 6 on. Weeks 7 to 11 have 3 sets of 4. The lighter week keeps its own sets.'],
    ['Bench Press', 6, { w: 140, rpe: 7, every: true }, '140 lb in week 6 alone, 3 more possible in each set from week 6 on. The lighter week keeps its own effort.'],
    ['Bench Press', 6, { w: 140, sets: 3, rpe: 7 }, '3 sets of 6 at 140 lb and 3 more possible in each set in week 6 alone.'],
    ['Bench Press', 6, { at: 1, w: 140 }, '140 lb in week 6 alone, second on the day from week 6 on.'],
    ['Bench Press', 3, { rpe: 9 }, '1 more possible in each set from week 3 on. Weeks 5 and 7 to 11 keep 2 more possible. Lighter weeks keep their own effort.', EFFORT],
    ['Bench Press', 3, { rpe: 9, sets: 5 }, '5 sets of 6 and 1 more possible in each set from week 3 on. Weeks 7 to 11 have 5 sets of 4. Weeks 5 and 7 to 11 keep 2 more possible. Lighter weeks keep their own sets and effort.', EFFORT],
    ['Bench Press', 3, { rpe: 9, every: true }, '1 more possible in each set from week 3 on. Lighter weeks keep their own effort.', EFFORT],
    ['Overhead Press', 3, { sets: 4 }, '4 sets of 8 from week 3 on.', ALIKE],
    // what the plates make of a figure
    ['Bench Press', 3, { w: 187 }, '187.5 lb (rounded) from week 3 on, up to 227.5 lb by week 11.'], ['Bench Press', 6, { w: 141, sets: 3 }, '3 sets of 6 at 140 lb (rounded) in week 6 alone.'],
    ['Overhead Press', 3, { w: 96, sets: 4 }, '4 sets of 8 from week 3 on. Lighter weeks keep their own sets. 96 lb rounds to 95 lb, as it is now.'], ['Overhead Press', 3, { w: 96 }, ''],
    ['Overhead Press', 3, { swapTo: 'Dumbbell Shoulder Press', w: 51 }, 'Dumbbell Shoulder Press instead of Overhead Press from week 3 on, with 3 sets of 8 at 50 lb (rounded).']);
  const got = []; for (const [n, c, f, , edit] of T) got.push(await said(p, n, c, f, edit)); const off = T.map((t, i) => [t[0], t[1], J(t[2]), got[i], t[3]]).filter((x) => x[3] !== x[4]);
  assert(!off.length, off.map((x) => '\n      ' + x.join(' | ')).join(''));
  const part = (f, k) => p.evaluate(([f, k]) => { const cr = getCustomRoutine(), t = _pgTry(cr, Object.assign(_rtDraft(cr, 'Push', 'Overhead Press', 2), f)); return t[k]; }, [f, k]);
  eq([await part({ w: 96 }, 'near'), await part({ w: 97 }, 'near'), await part({}, 'near'), await part({ sets: 5 }, 'said'), await part({ swapTo: 'Incline D.B. Press', w: 50 }, 'said')], ['96 lb rounds to 95 lb, as it is now.', undefined, undefined, '5 sets of 8 from week 3 on', 'Incline D.B. Press instead of Overhead Press from week 3 on, with 3 sets of 8 at 50 lb'], 'why nothing is to be saved; and the first sentence by itself, whatever stands in a name');
  eq(await p.evaluate(() => { const cr = getCustomRoutine(), was = JSON.stringify(cr), e = Object.assign(_rtDraft(cr, 'Push', 'Bench Press', 8), { w: 230 }), t = _pgTry(cr, e); return [t.was, t.next, JSON.stringify(cr) === was]; }), [[180, 185, 190, 195, 200, 130, 210, 215, 220, 225, 230, 130], [180, 185, 190, 195, 200, 130, 210, 215, 230, 235, 240, 135], true], 'every week before and after, and nothing written');
}));

// Four of the rules under it, as the readers of 29 Dec 2026 found them broken: [week, sets, reps, loads] of the first weeks.
const holds = (p, name, c, fields, edit, weeks) => p.evaluate(([n, c, f, edit, weeks]) => {
  const cr = JSON.parse(JSON.stringify(getCustomRoutine())); if (edit) new Function('cr', edit)(cr);
  _rtApply(cr, Object.assign(_rtDraft(cr, 'Push', n, c - 1), f)); return weeks.map((w) => { const r = _progRow(cr.weeks[w - 1], 'push', f.swapTo || n); return [w, r.sets, r.reps, r.weights || r.weight, r.rec === undefined ? '' : 'marked']; });
}, [name, c, fields, edit || null, weeks]);
serial('C: a weight for each set stays one in the weeks after it, whether they climb or stand', () => using({ seed: twelve() }, async (app, p) => {
  const SET = "cr.weeks.forEach(function(w, i){ var r=w.push[1]; r.sets=3; r.reps=[8,6,4]; r.weights=i===5 ? [135,147.5,160] : [225,245,265]; r.weight=r.weights[0]; });", E = [8, 6, 4];
  eq(await holds(p, 'Overhead Press', 3, { w: 230 }, SET, [2, 3, 5, 6]), [[2, 3, E, [225, 245, 265], ''], [3, 3, E, [230, 250, 270], 'marked'], [5, 3, E, [232.5, 252.5, 275], 'marked'], [6, 3, E, [140, 152.5, 165], 'marked']], 'climbing, the lighter week by its share');
  eq(await holds(p, 'Overhead Press', 3, { w: 230, climb: 'hold' }, SET, [3, 4, 11]), [[3, 3, E, [230, 250, 270], 'marked'], [4, 3, E, [230, 250, 270], 'marked'], [11, 3, E, [230, 250, 270], 'marked']], 'held');
}));
serial('C: a weight that the plates make the one there is no change', () => using({ seed: twelve() }, async (app, p) => {
  eq(await holds(p, 'Overhead Press', 3, { w: 96 }, null, [3, 5, 8]), [[3, 3, 8, 95, ''], [5, 3, 8, 95, ''], [8, 3, 8, 95, '']], '96 over 95'); eq(await holds(p, 'Bench Press', 3, { w: 189 }, null, [3, 4]), [[3, 4, 6, 190, ''], [4, 4, 6, 195, '']], '189 over 190');
  eq(await holds(p, 'Overhead Press', 3, { w: 96, sets: 4 }, null, [3, 5]), [[3, 4, 8, 95, 'marked'], [5, 4, 8, 95, 'marked']], 'what else was changed is'); eq(await holds(p, 'Overhead Press', 3, { w: 97, climb: 'hold' }, null, [3, 5]), [[3, 3, 8, 97.5, 'marked'], [5, 3, 8, 97.5, 'marked']], '97 is 97.5');
  await p.evaluate(() => setUnitW('kg')); eq((await holds(p, 'Overhead Press', 3, { w: 42.9 }, 'cr.weeks.forEach(function(w){ w.push[1].weight=wStore(42.5); });', [3, 5])).map((x) => x[4]), ['', ''], 'in kilos');
}));
serial('C: a lift taken in with no weight has none, and one nobody typed a weight for has its own', () => using({ seed: twelve({ seed: { kt_weights: J({ 'Arnold Press': 35 }) } }) }, async (app, p) => {
  eq(await holds(p, 'Overhead Press', 3, { swapTo: 'Arnold Press', w: 0 }, null, [3, 6, 8]).then((a) => a.map((x) => x[3])), [0, 0, 0], 'typed as none'); eq(await holds(p, 'Overhead Press', 3, { swapTo: 'Arnold Press' }, null, [3, 8]).then((a) => a.map((x) => x[3])), [35, 35], 'not typed');
  eq(await holds(p, 'Overhead Press', 3, { swapTo: 'Arnold Press', w: 0, scope: 'only' }, null, [3]).then((a) => a.map((x) => x[3])), [0], 'in this week alone');
}));
serial('C: what is changed in a lighter week stays in it, unless it is for every week', () => using({ seed: twelve() }, async (app, p) => {
  const S = "cr.weeks.forEach(function(w){ w.push[0].reps=6; });", R = (a) => a.map((x) => [x[0], x[1], x[2], x[4]]);
  eq(R(await holds(p, 'Bench Press', 6, { reps: 8 }, S, [5, 6, 7, 11, 12])), [[5, 4, 6, ''], [6, 2, 8, 'marked'], [7, 5, 6, ''], [11, 5, 6, ''], [12, 2, 6, '']], 'the reps'); eq(R(await holds(p, 'Bench Press', 6, { sets: 3 }, S, [6, 7, 12])), [[6, 3, 6, 'marked'], [7, 5, 6, ''], [12, 2, 6, '']], 'the sets');
  eq(R(await holds(p, 'Bench Press', 6, { reps: 8, every: true }, S, [6, 7, 12])), [[6, 2, 8, 'marked'], [7, 5, 8, 'marked'], [12, 2, 6, '']], 'every week'); eq(R(await holds(p, 'Bench Press', 5, { reps: 8 }, S, [5, 6, 7])), [[5, 4, 8, 'marked'], [6, 2, 6, ''], [7, 5, 8, 'marked']], 'and from a working week on the working ones, as before');
}));

serial('B: in kilos, and a week that is over by the time Save is pressed', () => using({ seed: twelve({ seed: { kt_unit_w: 'kg' } }) }, async (app, p) => {
  eq(await said(p, 'Overhead Press', 3, { w: 45, climb: 'hold' }), '45 kg from week 3 on.', 'kilos');
  await p.evaluate(() => { openRoutines(); _rtOpenEdit('Push', 'Overhead Press'); _rtStep('sets', 1); currentWeek++; _rtSave(); });
  eq(await p.evaluate(() => [currentWeek, getCustomRoutine().weeks.map((w) => w.push[1].sets).join('')]), [7, '333333444443'], 'Routines writes from the week it is now');
}));
