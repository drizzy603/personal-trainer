// The programme's editor from any week (web 20261229-7): the draft of a change carries its own week (e.c), and what it does is
// said in one sentence read off the programme before and after. Routines makes its changes from this week on, as before.
const { serial, J, eq, lift, plan, session, using } = require('../lib/workout')('167');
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
  const BACK = "[6,7,8,9,10].forEach(function(i){ cr.weeks[i].push[0].weight=150+5*(i-6); });";
  const PYR = "[2,3].forEach(function(i){ var r=cr.weeks[i].push[0]; r.sets=3; r.reps=[8,6,4]; r.weights=[185,205,225]; r.weight=225; });";
  const T = [
    ['Bench Press', 3, {}, ''],
    ['Bench Press', 3, { w: 200 }, '200 lb from week 3 on, up to 240 lb by week 11.'],
    ['Bench Press', 3, { w: 200, scope: 'only' }, '200 lb in week 3 alone.'],
    // the plan starts lower again further on: "from week 3 on" alone would say that those weeks have it too
    ['Bench Press', 3, { w: 200 }, '200 lb from week 3 on, less in weeks 7 to 11, up to 210 lb by week 5.', BACK],
    ['Bench Press', 3, { w: 200 }, '200 lb from week 3 on, less in weeks 7 to 11.', BACK + ' [3,4].forEach(function(i){ cr.weeks[i].push[0].weight=190; });'],
    ['Bench Press', 3, { w: 200 }, '200 lb from week 3 on, less in week 8, up to 240 lb by week 11.', 'cr.weeks[7].push[0].weight=150;'],
    ['Bench Press', 3, { sets: 3, w: 200 }, '3 sets of 6 at 200 lb from week 3 on, less in weeks 7 to 11, up to 210 lb by week 5. Weeks 7 to 11 have 5 sets of 4. Lighter weeks keep their own sets.', BACK],
    ['Bench Press', 3, { sets: 3 }, '3 sets of 6 from week 3 on. Weeks 7 to 11 have 5 sets of 4. Lighter weeks keep their own sets.', BACK],   // the weight is not what is changed
    ['Bench Press', 3, { swapTo: 'DB Bench Press', w: 70 }, 'DB Bench Press instead of Bench Press from week 3 on, with 4 sets of 6 at 70 lb, less in weeks 7 to 11, up to 72.5 lb by week 4. Weeks 7 to 11 have 5 sets of 4.', BACK],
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
    ['Bench Press', 3, { w: 235 }, '3 sets: 8, 6, 4 at 192.5 to 235 lb from week 3 on, less in weeks 5 and 7 to 9, up to 240 lb by week 11. Week 5 has 4 sets of 6, weeks 7 to 11 have 5 sets of 4.', PYR],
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
    ['Bench Press', 3, { swapTo: 'Incline Press', w: 150 }, 'Incline Press instead of Bench Press from week 3 on, with 3 sets: 8, 6, 4 at 122.5 to 150 lb, less in weeks 5 and 7 to 9, up to 152.5 lb by week 11. Week 5 has 4 sets of 6, weeks 7 to 11 have 5 sets of 4.', PYR],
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
  eq(await p.evaluate((SET) => { const cr = getCustomRoutine(); new Function('cr', SET)(cr); return _rtDraft(cr, 'Push', 'Overhead Press', 2).w; }, SET), 265, 'the weight the sheet shows is the heaviest set\u2019s');
  eq(await holds(p, 'Overhead Press', 3, { w: 270 }, SET, [2, 3, 5, 6]), [[2, 3, E, [225, 245, 265], ''], [3, 3, E, [230, 250, 270], 'marked'], [5, 3, E, [232.5, 252.5, 272.5], 'marked'], [6, 3, E, [140, 152.5, 165], 'marked']], 'climbing, the lighter week by its share');
  eq(await holds(p, 'Overhead Press', 3, { w: 270, climb: 'hold' }, SET, [3, 4, 11]), [[3, 3, E, [230, 250, 270], 'marked'], [4, 3, E, [230, 250, 270], 'marked'], [11, 3, E, [230, 250, 270], 'marked']], 'held');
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

// Routines still said "From week 6 on" of numbers that stay in the lighter week (29 Dec 2026, before it went out).
serial('C: in a lighter week Routines says that its numbers stay there, and what goes on goes on', () => using({ native: true, seed: twelve({ week: 6 }) }, async (app, p) => {
  const S = '#rtSheet ', lbl = () => p.$$eval(S + '.kt-rt-lbl', (a) => a.map((e) => e.textContent)), chips = () => p.$$eval(S + '.kt-rt-chip', (a) => a.map((e) => e.textContent + (e.classList.contains('on') ? '*' : ''))), note = () => p.$$eval(S + '.kt-rt-light', (a) => a.map((e) => e.textContent).join('')), toast = () => p.evaluate(() => document.getElementById('toast').textContent.replace(/Undo$/, '')), sets = () => p.evaluate(() => getCustomRoutine().weeks.slice(5).map((w) => w.push[0].sets + 'x' + w.push[0].reps).join(' '));
  const open = (n) => p.evaluate((n) => { openRoutines(); _rtOpenEdit('Push', n); }, n), step = (f, d) => p.evaluate(([f, d]) => _rtStep(f, d), [f, d]), STAYS = 'A lighter week: the numbers you change here stay in week 6.';
  await p.evaluate(() => { const r = getCustomRoutine(); r.weeks.forEach((w) => { w.push[0].sets = 4; w.push[0].reps = 8; }); setCustomRoutine(r); }); await open('Bench Press'); eq([await lbl(), await chips(), await note()], [['HOW IT CLIMBS'], [], STAYS], 'no choice that changes nothing');
  await step('sets', -1); eq([await lbl(), await chips()], [['SETS AND REPS', 'HOW IT CLIMBS'], ['This lighter week*', 'Every week']], 'the sets can go on when they are to'); await p.click('#rtSave'); eq([await toast(), await sets()], ['Push updated for week 6', '3x8 4x8 4x8 4x8 4x8 4x8 4x8'], 'saved, and said');
  await open('Bench Press'); await step('reps', 1); await p.evaluate(() => _rtSet('every', 'every')); await p.click('#rtSave'); eq([await toast(), await sets()], ['Push updated from week 6 on', '3x9 4x9 4x9 4x9 4x9 4x9 4x8'], 'every week, but for the other lighter one');
  await open('Overhead Press'); await step('at', 1); eq([await lbl(), await chips(), await note()], [['APPLIES', 'HOW IT CLIMBS'], ['From week 6 on*', 'Week 6 only'], STAYS], 'a place is no number'); await p.click('#rtSave'); eq(await toast(), 'Push updated from week 6 on', 'it goes on');
  await open('Overhead Press'); await p.evaluate(() => _rtSwapPick('Arnold Press')); await step('reps', 2); eq([await lbl(), await note()], [['APPLIES', 'SETS AND REPS', 'HOW IT CLIMBS'], STAYS], 'nor is another exercise'); await p.click('#rtSave'); eq([await toast(), await p.evaluate(() => getCustomRoutine().weeks.slice(5, 8).map((w) => { const r = _progRow(w, 'push', 'Arnold Press'); return r.sets + 'x' + r.reps; }).join(' '))], ['Push updated from week 6 on', '3x10 3x8 3x8'], 'it goes on, its reps stay');
}));
serial('C: in a working week, and in the last one, it says what it did as before', () => using({ native: true, seed: twelve({ week: 11 }) }, async (app, p) => {
  const go = async (n, f, d, only) => { await p.evaluate(([n, f, d, only]) => { openRoutines(); _rtOpenEdit('Push', n); _rtStep(f, d); if (only) _rtSet('scope', 'only'); }, [n, f, d, only]); const t = await p.$$eval('#rtSheet .kt-rt-light', (a) => a.length); await p.click('#rtSave'); return [t, await p.evaluate(() => document.getElementById('toast').textContent.replace(/Undo$/, ''))]; };
  eq([await go('Overhead Press', 'w', 1), await go('Overhead Press', 'w', 1, true), await go('Bench Press', 'reps', 1)], [[0, 'Push updated from week 11 on'], [0, 'Push updated for week 11'], [0, 'Push updated for week 11']], 'week 12 is a lighter one with reps of its own');
}));

// A row can have a load for each set, and its own load is then its first set's (the open workout writes it so). What a lift is judged by and
// moved to is its heaviest: read off the first, a workout done as planned was offered as heavier, and one tap wrote loads nobody had lifted.
const RISING = (o) => plan((w) => [lift('Bench Press', 3, 5, 85 + 2.5 * (w - 1), { isMain: true, weights: [0, 10, 17.5].map((d) => 85 + 2.5 * (w - 1) + d) }), lift('Cable Fly', 3, 12, 30)], Object.assign({ week: 3, edit: (r) => { r.startedAt = 0; r.weeks.forEach((w, i) => { if (i === 5 || i === 11) w.bName = 'Deload'; }); } }, o || {}));
const bench = (p, ...W) => p.evaluate((W) => W.map((w) => getCustomRoutine().weeks[w - 1].push[0].weights.join('/')), W);
serial('C: a load for each set: judged and carried by the heaviest', () => using({ seed: RISING({ seed: { kt_sessions: '[]', kt_weights: '{}' } }) }, async (app, p) => {
  const log = (w) => p.evaluate((w) => _carryCandidates({ id: 5, type: 'Push', date: todayISO(), exercises: [{ name: 'Bench Press', sets: w.length, reps: w.map(() => 5), weight: w[w.length - 1], weightLog: w }] }).map((x) => [x.name, x.from, x.to]), w);
  eq(await bench(p, 3, 4, 5), ['90/100/107.5', '92.5/102.5/110', '95/105/112.5'], 'the plan'); eq(await log([90, 100, 107.5]), [], 'done as planned: nothing to carry'); eq(await log([97.5, 107.5, 115]), [['Bench Press', 107.5, 115]], 'three plates over');
  await p.evaluate(() => carryForward('Push', 'Bench Press', 115, 2)); eq(await bench(p, 2, 3, 4, 5), ['87.5/97.5/105', '97.5/107.5/115', '100/110/117.5', '102.5/112.5/120'], 'the heaviest is what was lifted, the others stay under it'); eq(await p.evaluate(() => getCustomRoutine().weeks[2].push[0].weight), 97.5, 'its own load is its first set\u2019s still');
  // the engine keeps the load of a set that was taken off, for the day it comes back: nobody lifts it meanwhile
  await p.evaluate(() => { openRoutines(); _rtOpenEdit('Push', 'Bench Press'); _rtStep('sets', -1); _rtSave(); }); eq([await p.evaluate(() => [getCustomRoutine().weeks[2].push[0].sets, _prescribedLb('Bench Press')]), await log([97.5, 107.5]), await log([105, 115])], [[2, 107.5], [], [['Bench Press', 107.5, 115]]], 'two sets of it: the second is the heaviest');
}));
serial('C: a load for each set: five pounds up, ten percent down and the Coach\u2019s load', () => using({ seed: RISING({ seed: { kt_weights: J({ 'Bench Press': 105 }), kt_sessions: J([Object.assign(session(-7, { 'Bench Press': [[87.5, 5], [97.5, 5], [105, 5]] }), { exercises: [{ name: 'Bench Press', isMain: true, sets: 3, reps: [5, 5, 5], weight: 105, weightLog: [87.5, 97.5, 105], rpe: 7, rpeLog: [7, 7, 7] }] })]) } }) }, async (app, p) => {
  const was = await bench(p, 3, 4), raw = await p.evaluate(() => localStorage.getItem('kt_routine')), again = () => p.evaluate((r) => { lsSet('kt_routine', JSON.parse(r)); lsSet('kt_weights', { 'Bench Press': 105 }); }, raw); eq(await p.evaluate(() => _progressionLifts().map((x) => [x.name, _prescribedLb(x.name), _progTargetLb(x)])), [['Bench Press', 107.5, 110]], 'offered from where the plan stands');
  await p.evaluate(() => _writeLoadLocal('Bench Press', 110, 1)); eq(await bench(p, 3, 4), ['92.5/102.5/110', '95/105/112.5'], 'up'); await again(); eq(await bench(p, 3, 4), was, 'and back');
  await p.evaluate(() => _writeLoadLocal('Bench Press', 97.5, -1)); eq(await bench(p, 3, 4), ['82.5/90/97.5', '82.5/92.5/100'], 'down'); await again();
  await p.evaluate(() => executeCoachTool('set_exercise_weight', { name: 'Bench Press', weight: 115 })); eq((await bench(p, 3))[0].split('/').pop(), '115', 'the Coach\u2019s');
}));

// "Your next 12 weeks" read the first set's load as the lift's: from 135, 185 and 225 it made 202.5, 277.5 and 337.5 (29 Dec 2026).
serial('C: a load for each set: the next round, an exercise put in, what the plan says and a lighter week', () => using({ seed: RISING({ seed: { kt_weights: '{}', kt_sessions: J([Object.assign(session(-1, { 'Bench Press': [[97.5, 5], [107.5, 5], [115, 5]] }), {})]) } }) }, async (app, p) => {
  const next = (reps) => p.evaluate((reps) => { const r = getCustomRoutine(); if (reps) r.weeks.forEach((w) => { w.push[0].reps = reps; }); const nb = _nextRoundBuild(r), x = nb.rows.find((q) => q.name === 'Bench Press'); return [x.from, x.to, x.reps, nb.routine.weeks.slice(0, 3).map((w) => w.push[0].weights.join('/')).join(' ')]; }, reps);
  eq(await bench(p, 1, 2, 3), ['85/95/102.5', '87.5/97.5/105', '90/100/107.5'], 'this round'); eq(await next(), [102.5, 105, 5, '87.5/97.5/105 90/100/107.5 92.5/102.5/110'], 'the next one starts a plate over this one, under the best of 115');
  await p.evaluate(() => { const l = getSessions(); l[0].exercises[0].reps = [8, 6, 3]; lsSet('kt_sessions', l); }); eq((await next([8, 6, 3])).slice(0, 3), [102.5, 105, 3], 'read at the reps of the heaviest set');
  eq(await p.evaluate(() => [_knownLoadLb('Bench Press', getCustomRoutine(), 2), _planSays('Bench Press', 107.5, 3), _planSays('Bench Press', 90, 3)]), [107.5, true, false], 'what it stands at is its heaviest set');
  eq(await p.evaluate(() => { const r = getCustomRoutine(); Object.assign(r.weeks[5].push[0], { weight: 60, weights: [60, 70, 75] }); setCustomRoutine(r); currentWeek = 6; return [_lightLoadLb('push', 'Bench Press'), _nearLoadLb('push', 'Bench Press')]; }), [75, { now: 75, near: 112.5 }], 'a lighter week');
}));

// Another exercise in the place of one whose sets climb took its own weight for the first set and climbed on from there: a 70 lb
// dumbbell became 70, 77.5 and 82.5, and in the place of 135, 185 and 225 it would have been 70, 95 and 117.5 (29 Dec 2026).
serial('C: a load for each set: another exercise in its place stands at its own weight with the heaviest one', () => using({ seed: RISING({ seed: { kt_weights: J({ 'DB Bench Press': 70 }) } }) }, async (app, p) => {
  const S = { swapTo: 'DB Bench Press' }, at = (a) => a.map((x) => x[3].join('/'));
  eq(at(await holds(p, 'Bench Press', 3, S, null, [3, 4, 5, 7])), ['57.5/65/70', '60/67.5/72.5', '62.5/67.5/72.5', '65/72.5/77.5'], 'the one it is known at, and it climbs as the heaviest set did');
  eq(at(await holds(p, 'Bench Press', 3, { ...S, w: 60 }, null, [3, 4, 5])), ['50/55/60', '52.5/57.5/62.5', '52.5/57.5/62.5'], 'a typed one'); eq(at(await holds(p, 'Bench Press', 3, { ...S, w: 60, scope: 'only' }, null, [3])), ['50/55/60'], 'in this week alone');
  eq(at(await holds(p, 'Bench Press', 6, S, 'Object.assign(cr.weeks[5].push[0], { weight: 60, weights: [60, 70, 75] });', [6, 7])), ['35/42.5/45', '60/65/70'], 'from a lighter week on: as light as that one is beside week 7, where it starts at its own');
  eq(await p.evaluate(() => { openDeckRunner('Push'); const w = _runnerSwapLoad('Bench Press', 'DB Bench Press'); closeDeckRunner(); return w; }), 70, 'on today\u2019s card, which has one weight for all of its sets');
  await p.evaluate(() => executeCoachTool('edit_programme_exercise', { day: 'Push', exercise: 'Bench Press', action: 'swap', rename_to: 'DB Bench Press', weight: 80 }));
  eq([await p.evaluate(() => getCustomRoutine().weeks[2].push[0].name), await bench(p, 3, 4)], ['DB Bench Press', ['67.5/75/80', '70/77.5/82.5']], 'the Coach\u2019s');
}));
// What stands on the screens was the first set's load, and "at 90 lb" over a workout that goes up to 107.5 is no word about it.
serial('C: a load for each set: what is said of it is all of them, or its heaviest', () => using({ seed: RISING({ seed: { kt_weights: '{}', kt_sessions: J([Object.assign(session(-7, { 'Bench Press': [[87.5, 5], [97.5, 5], [105, 5]] }), { exercises: [{ name: 'Bench Press', isMain: true, sets: 3, reps: [5, 5, 5], weight: 105, weightLog: [87.5, 97.5, 105], rpe: 8, rpeLog: [8, 8, 8] }] })]) } }) }, async (app, p) => {
  const text = (sel) => p.evaluate((s) => Array.from(document.querySelectorAll(s)).map((e) => e.innerText.replace(/\s+/g, ' ').trim()), sel);
  assert(/Bench Press is up at 107\.5 lb/.test((await text('#screen'))[0]), 'the headline: ' + (await text('#screen'))[0].slice(0, 300)); eq((await text('.kt-marquee-row'))[0], 'Bench Press MAIN 3\u00d75 \u00b7 90 to 107.5 lb', 'Today\u2019s row');
  eq(await p.evaluate(() => fallbackCoachCard(getTodayActivity()).message), 'Bench Press is up to 107.5 lb today. If warm-ups feel heavy, drop the working set to 105 \u00d7 5. Don\'t grind it.', 'the card');
  await p.evaluate(() => openSessionOverview(getTodayActivity())); eq((await text('.kt-ov-tgt'))[0], '3 sets \u00d7 5 \u00b7 90 to 107.5 lb', 'before the start'); await p.evaluate(() => { closeSessionOverview(); openRoutines(); });
  eq([(await text('.kt-rt-t'))[0], (await text('.kt-rt-h'))[0]], ['3\u00d75 \u00b7 90/100/107.5 lb', '\u2192 127.5 lb by wk 11 \u00b7 115 lb in deload wk 6'], 'Routines, and where it is heading');
  await p.evaluate(() => { _rtOpenEdit('Push', 'Bench Press'); _rtStep('w', 1); }); eq((await text('.kt-rt-cell .v')).slice(0, 2), ['3\u00d75 92.5 to 110', '3\u00d75 95 to 112.5'], 'how it climbs'); await p.evaluate(() => _rtSave());
  eq((await text('.kt-rt-coach'))[0].replace(/ Use .*/, ''), 'Coach: 3\u00d75 \u00b7 90/100/107.5 lb', 'and what the coach had');
  eq(await p.evaluate(() => { const b = _blockFacts().rows.find((x) => x.slot === 'Push'); return [b.start, b.now, b.gain]; }), [102.5, 105, 2.5], 'since the block began: a plate, not twenty');
  await p.evaluate(() => { _rtOpenEdit('Push', 'Bench Press'); _rtStep('sets', -1); _rtSave(); }); eq((await text('.kt-rt-t'))[0], '2\u00d75 \u00b7 92.5/102.5 lb', 'a set that was taken off is not said');
}));
serial('C: a load for each set: an exercise beside it that climbs by its heaviest set shows how the day climbs', () => using({ seed: plan((w) => [lift('Bench Press', 3, 5, 100, { isMain: true }), lift('Overhead Press', 3, 8, 50, { weights: [50, 60, 60 + 5 * w] })], { week: 1 }) }, async (app, p) => {
  eq(await p.evaluate(() => _progAccEvery(getCustomRoutine(), 'push', 0, 'Cable Fly')), 1, 'more than a plate a week'); eq(await p.evaluate(() => { const s = _progBorrowShape(getCustomRoutine(), 'push', 0, 'Cable Fly', false); return [s[1], s[12 - 1]].map((x) => Math.round(x * 100) / 100); }), [1.08, 1.85], 'and its shape');
}));

// A day that has an exercise twice, a top set and its back-offs: held row by row, the back-offs seemed to climb to the top set.
// The coach may write an exercise in two rows of one day: a top set and its back-offs, or a lighter row before the heavy one. Until 29 Dec 2026
// the first row was read as the exercise: with the lighter one first, five pounds up made 235 of 140, ten percent down 207.5 of it, and the
// next round 207.5 of 135; "carry it forward" was offered after a workout done as planned.
const ROWS = (light) => plan((w) => { const a = lift('Barbell Row', 2, 5, 135 + 2.5 * (w - 1)), b = lift('Barbell Row', 3, 5, 225 + 2.5 * (w - 1)); return (light ? [a, b] : [b, a]).concat(lift('Cable Fly', 3, 12, 30)); }, { week: 3, edit: (r) => { r.startedAt = 0; r.weeks.forEach((w, i) => { if (i === 5 || i === 11) w.bName = 'Deload'; }); }, seed: { kt_weights: J({ 'Barbell Row': 230 }), kt_sessions: J([session(-1, { 'Barbell Row': [[140, 5], [140, 5], [230, 5], [230, 5], [230, 5]] })]) } });
// The lighter week's eight repetitions were taken for what the week after it had been changed from, so the weeks of three went by another measure: down, as the weight went up.
serial('C: a weight the Coach gives in a lighter week moves every working week by the same step', () => using({ seed: plan((w) => [lift('Barbell Row', 3, w % 4 ? (w < 8 ? 5 : 3) : 8, w % 4 ? 175 + 5 * w : 140), lift('Cable Fly', 3, 12, 30)], { week: 4, edit: (r) => { r.startedAt = 0; r.weeks.forEach((w, i) => { w.bName = (i + 1) % 4 ? 'BASE' : 'Deload'; }); }, seed: { kt_weights: J({ 'Barbell Row': 190 }) } }) }, async (app, p) => {
  const row = () => p.evaluate(() => getCustomRoutine().weeks.slice(3).map((w) => w.push[0].weight + 'x' + w.push[0].reps).join(' ')), edit = (a) => p.evaluate((a) => executeCoachTool('edit_programme_exercise', Object.assign({ day: 'Push', exercise: 'Barbell Row', action: 'change' }, a)), a);
  eq(await row(), '140x8 200x5 205x5 210x5 140x8 220x3 225x3 230x3 140x8', 'the plan'); await edit({ weight: 210 });
  eq(await row(), '140x8 210x5 215x5 220x5 147.5x8 230x3 235x3 240x3 145x8', 'ten pounds more from the next working week on');
}));
// A weight and repetitions in one word of the Coach's: the lighter week's own eight were taken for what the working weeks had been changed from, though they were fives all along, and the weeks of three came out 25 lb under.
for (const [what, low, give, want] of [
  ['the working weeks have those already', 8, { weight: 210, reps: 5 }, '140x5 210x5 215x5 220x5 147.5x8 230x3 235x3 240x3 145x8'],
  ['they change along with it', 5, { weight: 190, reps: 8 }, '140x8 190x8 195x8 200x8 145x5 227.5x3 232.5x3 237.5x3 145x5'],
]) serial('C: a weight and repetitions the Coach gives in a lighter week, ' + what, () => using({ seed: plan((w) => [lift('Barbell Row', 3, w % 4 ? (w < 8 ? 5 : 3) : low, w % 4 ? 175 + 5 * w : 140), lift('Cable Fly', 3, 12, 30)], { week: 4, edit: (r) => { r.startedAt = 0; r.weeks.forEach((w, i) => { w.bName = (i + 1) % 4 ? 'BASE' : 'Deload'; }); }, seed: { kt_weights: J({ 'Barbell Row': 190 }) } }) }, async (app, p) => {
  const row = () => p.evaluate(() => getCustomRoutine().weeks.slice(3).map((w) => w.push[0].weight + 'x' + w.push[0].reps).join(' '));
  eq(await row(), '140x8 200x5 205x5 210x5 140x8 220x3 225x3 230x3 140x8'.replace(/x8/g, 'x' + low), 'the plan'); await p.evaluate((a) => executeCoachTool('edit_programme_exercise', Object.assign({ day: 'Push', exercise: 'Barbell Row', action: 'change' }, a)), give);
  eq(await row(), want, 'from the next working week on');
}));
// One row this week, two from week 5 on: the change took the first of the two there alone, the light one by what the heavy one was to go up.
for (const light of [true, false]) serial('C: a second row that only the weeks to come have, the ' + (light ? 'lighter' : 'heavier') + ' one first, goes with the heaviest of its week', () => using({ seed: plan((w) => { const h = lift('Barbell Row', 3, 5, 195 + 5 * w), l = lift('Barbell Row', 2, 5, 127.5 + 2.5 * w); return (w < 5 ? [h] : light ? [l, h] : [h, l]).concat(lift('Cable Fly', 3, 12, 30)); }, { week: 3, edit: (r) => { r.startedAt = 0; r.weeks.forEach((w) => { w.bName = 'BASE'; }); }, seed: { kt_weights: J({ 'Barbell Row': 210 }) } }) }, async (app, p) => {
  const raw = await p.evaluate(() => localStorage.getItem('kt_routine')), at = async (what, l) => { eq(await p.evaluate(() => getCustomRoutine().weeks.slice(0, 8).map((w) => w.push.filter((r) => r.name === 'Barbell Row').map((r) => r.weight).join('+'))), l.map((x) => light ? x : x.split('+').reverse().join('+')), what); await p.evaluate((r) => { lsSet('kt_routine', JSON.parse(r)); lsSet('kt_weights', { 'Barbell Row': 210 }); }, raw); };
  await at('as the coach wrote it', ['200', '205', '210', '215', '140+220', '142.5+225', '145+230', '147.5+235']);
  await p.evaluate(() => _writeLoadLocal('Barbell Row', 215, 1)); await at('five pounds up', ['200', '205', '215', '220', '142.5+225', '145+230', '147.5+235', '150+240']);
  await p.evaluate(() => _writeLoadLocal('Barbell Row', 190, -1)); await at('ten percent down', ['200', '205', '190', '195', '127.5+200', '130+205', '132.5+210', '135+215']);
  await p.evaluate(() => { carryForward('Push', 'Barbell Row', 215, 2); }); eq(await p.evaluate(() => getCustomRoutine().weeks[4].push.map((r) => r.rec ? r.rec.name + ' ' + r.rec.weight : '')), (light ? ['Barbell Row 140', 'Barbell Row 220'] : ['Barbell Row 220', 'Barbell Row 140']).concat(''), 'the owner\u2019s, with the coach\u2019s kept'); await at('carried forward', ['200', '205', '215', '220', '142.5+225', '145+230', '147.5+235', '150+240']);
  // where it is heading, for Routines and for the Coach: the heaviest one's way, and in week 5 each row's own (both read the first)
  const heads = (w) => p.evaluate((w) => { currentWeek = w; openRoutines(); const l = [...document.querySelectorAll('.kt-rt-row')].map((e) => e.innerText.replace(/\s+/g, ' ')).filter((t) => /Barbell Row/.test(t)).map((t) => (/[\d.]+ lb by wk 12/.exec(t.replace(/.* \u00b7 /, '')) || [t])[0]); closeRoutines(); return l; }, w);
  eq([await heads(3), await heads(5)], [['255 lb by wk 12'], light ? ['157.5 lb by wk 12', '255 lb by wk 12'] : ['255 lb by wk 12', '157.5 lb by wk 12']], 'where each is heading');
}));
for (const light of [true, false]) serial('C: in two rows of a day, the ' + (light ? 'lighter' : 'heavier') + ' one first, an exercise stands at the heavier one, and the other keeps its share', () => using({ seed: ROWS(light) }, async (app, p) => {
  const raw = await p.evaluate(() => localStorage.getItem('kt_routine')), again = () => p.evaluate((r) => { lsSet('kt_routine', JSON.parse(r)); lsSet('kt_weights', { 'Barbell Row': 230 }); }, raw);
  const rows = (R) => p.evaluate((R) => (R || getCustomRoutine()).weeks.slice(0, 7).map((w) => w.push.filter((r) => r.name === 'Barbell Row').map((r) => r.weight).join('+')), R), want = (...l) => l.map((x) => light ? x : x.split('+').reverse().join('+')), at = async (what, l) => { const g = await rows(); eq(g, want('135+225', '137.5+227.5', ...l), what); await again(); };
  await p.evaluate(() => _writeLoadLocal('Barbell Row', 235, 1)); await at('five pounds up', ['142.5+235', '145+237.5', '147.5+240', '150+242.5', '152.5+245']);
  await p.evaluate(() => _writeLoadLocal('Barbell Row', 207.5, -1)); await at('ten percent down', ['127.5+207.5', '130+210', '132.5+212.5', '135+215', '137.5+217.5']);
  await p.evaluate(() => executeCoachTool('set_exercise_weight', { name: 'Barbell Row', weight: 240 })); const up = ['145+240', '147.5+242.5', '150+245', '152.5+247.5', '155+250']; await at('the Coach\u2019s', up);
  await p.evaluate(() => executeCoachTool('edit_programme_exercise', { day: 'Push', exercise: 'Barbell Row', action: 'change', weight: 240 })); await at('the Coach\u2019s, on this day', up);
  const log = (top) => p.evaluate((top) => _carryCandidates({ id: 5, type: 'Push', date: todayISO(), exercises: [{ name: 'Barbell Row', sets: 5, reps: [5, 5, 5, 5, 5], weight: top, weightLog: [140, 140, top, top, top] }] }).map((x) => [x.name, x.from, x.to]), top);
  eq([await log(230), await log(240)], [[], [['Barbell Row', 230, 240]]], 'as planned, and a plate over it'); await p.evaluate(() => carryForward('Push', 'Barbell Row', 240, 2)); eq(await p.evaluate(() => getCustomRoutine().weeks[2].push.map((r) => [r.name, r.rec ? r.rec.name + ' ' + r.rec.weight : ''])), (light ? [['Barbell Row', 'Barbell Row 140'], ['Barbell Row', 'Barbell Row 230']] : [['Barbell Row', 'Barbell Row 230'], ['Barbell Row', 'Barbell Row 140']]).concat([['Cable Fly', '']]), 'both are the owner\u2019s now, and what the coach had is kept');
  // the coach writes the week anew, in two rows again: each of the owner's stands for its own of them (the second took the first one's place, and the heavy one was gone)
  const anew = await p.evaluate((light) => { const w = getCustomRoutine().weeks[2], a = { name: 'Barbell Row', sets: 2, reps: 5, weight: 130, rpe: 8 }, b = { name: 'Barbell Row', sets: 3, reps: 5, weight: 220, rpe: 8 }, raw = localStorage.getItem('kt_routine'); const r = executeCoachTool('update_routine_weeks', { weeks: [{ wk: 3, bName: 'BASE', bColor: '#0a43f5', push: (light ? [a, b] : [b, a]).concat({ name: 'Cable Fly', sets: 3, reps: 12, weight: 30, rpe: 8 }) }] }), l = getCustomRoutine().weeks[2].push.map((q) => q.name + ' ' + q.sets + 'x' + q.reps + ' ' + q.weight + (q.rec ? ' for ' + q.rec.sets + 'x' + q.rec.reps + ' ' + q.rec.weight : '')); lsSet('kt_routine', JSON.parse(raw)); return [r.ok, r.keptUserEdits, l, !!w]; }, light);
  const mine = ['Barbell Row 2x5 145 for 2x5 130', 'Barbell Row 3x5 240 for 3x5 220']; eq(anew, [true, ['Barbell Row'], (light ? mine : mine.reverse()).concat('Cable Fly 3x12 30'), true], 'and after the coach wrote the week anew'); await at('carried forward', up);
  // and Use coach's gives both rows back: each was the other's "already on Push", and it always refused
  await p.evaluate(() => { carryForward('Push', 'Barbell Row', 240, 2); _rtUseCoach('Push', 'Barbell Row'); }); eq(await p.evaluate((raw) => JSON.stringify(getCustomRoutine().weeks.map((w) => w.push)) === JSON.stringify(JSON.parse(raw).weeks.map((w) => w.push)), raw), true, 'the coach\u2019s again, both of them: ' + await rows()); await again();
  const next = await p.evaluate(() => { const nb = _nextRoundBuild(getCustomRoutine()), x = nb.rows.filter((q) => q.name === 'Barbell Row'); return { x: x.map((q) => [q.from, q.to, q.reps]), R: nb.routine }; }); eq([next.x, (await rows(next.R)).slice(0, 3)], [[[225, 227.5, 5]], want('137.5+227.5', '140+230', '142.5+232.5')], 'the next round');
  eq(await p.evaluate(() => [_knownLoadLb('Barbell Row', getCustomRoutine(), 2), _planSays('Barbell Row', 230, 3), _planSays('Barbell Row', 140, 3), _nearLoadLb('push', 'Barbell Row').now]), [230, true, false, 230], 'what it stands at');
}));
serial('C: a load for each set: the Coach\u2019s answer, the workout\u2019s card, the question about one weight, and one put back', () => using({ seed: RISING({ seed: { kt_sessions: '[]', kt_weights: '{}' } }) }, async (app, p) => {
  const raw = await p.evaluate(() => localStorage.getItem('kt_routine')), again = () => p.evaluate((r) => lsSet('kt_routine', JSON.parse(r)), raw);
  // what the Coach is told of its own change, and what its card says of it
  const o = await p.evaluate(() => { const a = executeCoachTool('edit_programme_exercise', { day: 'Push', exercise: 'Bench Press', action: 'change', sets: 3, reps: 6 }); return [a.series.slice(0, 2), executeCoachTool('set_exercise_weight', { name: 'Bench Press', weight: 115 }).ok, _planChangeRows([{ name: 'set_exercise_weight', input: { name: 'Bench Press', weight: 115 }, result: { ok: true } }])]; }); await again();
  eq(o, [['wk3 3\u00d76 90/100/107.5 lb (main)', 'wk4 3\u00d76 92.5/102.5/110 lb (main)'], true, [['Bench Press', '107.5 \u2192 115 lb', 'plan']]], 'the Coach\u2019s');
  // the first set comes first, whichever of the two its own load is
  const card = (own) => p.evaluate((own) => { const r = getCustomRoutine(); r.weeks[2].push[0].weight = own; setCustomRoutine(r); openDeckRunner('Push', true); const q = (s) => document.querySelector('#runner-root .kt-r-card ' + s), t = [q('.kt-r-target').textContent, q('.kt-r-target-sets').textContent]; closeDeckRunner(); runnerSession = null; localStorage.removeItem('kt_runner_draft'); return t; }, own);
  eq([await card(90), await card(107.5)], [['90lb', '3 sets \u00d7 5 reps, up to 107.5 lb'], ['90lb', '3 sets \u00d7 5 reps, up to 107.5 lb']], 'the card before the first set'); await again();
  // the first set stands still while the heaviest one climbs: nobody kept that at one weight
  const flat = (n) => p.evaluate((n) => { const r = getCustomRoutine(); r.weeks.forEach((w, i) => { w.push[0].weight = 85; w.push[0].weights = [85, 95, 100 + 2.5 * i]; }); setCustomRoutine(r); openRoutines(); _rtOpenEdit('Push', n); _rtStep('w', 1); const t = [...document.querySelectorAll('#rtSheet .kt-rt-lbl')].some((e) => e.textContent === 'THE COACH HELD THIS FLAT'); closeRoutines(); return t; }, n);
  eq([await flat('Bench Press'), await flat('Cable Fly')], [false, true], 'the question about one weight'); await again();
  // taken off and put back: the weeks that never had it take the weight it comes back at
  eq(await p.evaluate(() => { const r = getCustomRoutine(); [2, 3].forEach((i) => r.weeks[i].push.push({ name: 'Arnold Press', sets: 3, reps: 10, weight: 30, weights: [30, 35, 40], rpe: 8 })); setCustomRoutine(r); _commitRoutine((cr) => _progRemove(cr, 'push', 'Arnold Press', 2, { markOwner: true })); _commitRoutine((cr) => _progAdd(cr, 'push', { name: 'Arnold Press', sets: 3, reps: 10, weight: 0 }, 2, null, { markOwner: true })); return getCustomRoutine().weeks.slice(2, 7).map((w) => { const x = w.push.find((q) => q.name === 'Arnold Press'); return (x.weights || [x.weight]).join('/'); }).join(' '); }), '30/35/40 30/35/40 40 25 40', 'the weeks after it');
}));
serial('C: how the day climbs is read off each exercise once, however many rows it stands in', () => using({ seed: plan((w) => [lift('Bench Press', 1, 5, 200 + 5 * w, { isMain: true }), lift('Bench Press', 3, 8, 150 + 5 * w), lift('Barbell Row', 1, 5, 200), lift('Barbell Row', 3, 8, 150 + 2.5 * w), lift('Face Pull', 3, 12, 30), lift('Lateral Raise', 3, 12, w > 10 ? 25 : w > 5 ? 22.5 : 20)], { week: 3 }) }, async (app, p) => {
  const both = (f) => p.evaluate((f) => { const g = new Function('cr', f), one = JSON.parse(JSON.stringify(getCustomRoutine())); one.weeks.forEach((w) => ['Bench Press', 'Barbell Row'].forEach((n) => _progMergeLift(w, 'push', n))); return [g(getCustomRoutine()), g(one)]; }, f);
  eq(await both("return _progAccEvery(cr, 'push', 2, 'Face Pull');"), [4, 4], 'two plates in eight weeks: the raise alone climbs, and it is the same with the two rows made one');
  eq(await both("var s=_progBorrowShape(cr, 'push', 2, 'Face Pull', false); return [Math.round(s[10]*1000)/1000, Math.round(_progBorrowShape(cr, 'push', 2, 'Face Pull', true)[10]*1000)/1000];"), [[1.125, 1.186], [1.125, 1.186]], 'and so is its shape');
}));

// "Every week" wrote the owner's mark on weeks that had the number already: the Coach then left them out of what it changed there.
serial('C: a week whose numbers come out as they were is nobody\u2019s edit', () => using({ seed: twelve({ week: 3 }) }, async (app, p) => {
  const marks = () => p.evaluate(() => getCustomRoutine().weeks.map((w) => { const r = w.push[0]; return r.sets + 'x' + r.reps + (r.rec === undefined ? '' : '~'); }).join(' '));
  eq(await marks(), '4x6 4x6 4x6 4x6 4x6 2x6 5x4 5x4 5x4 5x4 5x4 2x4', 'the plan'); await p.evaluate(() => { openRoutines(); _rtOpenEdit('Push', 'Bench Press'); _rtStep('reps', -1); _rtStep('reps', -1); _rtSet('every', 'every'); _rtSave(); });
  eq(await marks(), '4x6 4x6 4x4~ 4x4~ 4x4~ 2x6 5x4 5x4 5x4 5x4 5x4 2x4', 'four in every week: seven to eleven had them'); await p.evaluate(() => { _rtOpenEdit('Push', 'Bench Press'); _rtStep('reps', 1); _rtStep('reps', 1); _rtSave(); });
  eq(await marks(), '4x6 4x6 4x6 4x6 4x6 2x6 5x6~ 5x6~ 5x6~ 5x6~ 5x6~ 2x4', 'and back again: the first three are the coach\u2019s once more');
}));

// Whatever the programme, with an exercise in one to three rows of a day, not the same number each week: what a new load for it keeps.
serial('C: at random, a new load moves every row of an exercise by the same share, and nothing else', () => using({ seed: plan(() => [lift('Barbell Row', 3, 5, 200)], { week: 3, edit: (r) => { r.startedAt = 0; } }) }, async (app, p) => {
  const out = await p.evaluate(([seed, runs]) => {
    let s = seed; const rnd = () => (s = (s * 48271) % 2147483647) / 2147483647, R = (n) => Math.floor(rnd() * n), any = (l) => l[R(l.length)], L = 'Barbell Row', up = (x) => Math.max(5, Math.round(x / 2.5) * 2.5), copy = (x) => JSON.parse(JSON.stringify(x)), top = (w) => Math.max(...w.push.filter((r) => r.name === L).map(_rowTop)), base = getCustomRoutine(), n = {}, bad = [];
    for (let k = 0; k < runs && bad.length < 3; k++) {
      const cr = copy(base), first = 90 + R(40) * 2.5, shares = [1, .55 + rnd() * .4, .4 + rnd() * .15].slice(0, 1 + R(3)), step = any([0, 2.5, 2.5, 5]), light = any([[4, 8, 12], [6, 12], []]), up1 = R(2);
      cr.weeks.forEach((w, i) => {
        const low = light.indexOf(i + 1) >= 0, t = (first + step * i) * (low ? .7 : 1); w.bName = low ? 'Deload' : 'BASE'; delete w.recOut;
        let l = shares.map((x, q) => { const y = up(t * x), sets = 1 + R(4), r = { name: L, sets, reps: any([5, 8, 3]), weight: y, rpe: 8 }; if (!q && step) r.isMain = true; if (sets > 1 && !R(4)) { r.weights = Array.from({ length: sets }, (_, z) => up(y * (1 - .05 * (sets - 1 - z)))); r.weight = R(2) ? r.weights[0] : y; r.reps = r.weights.map(() => 5); } return r; });
        if (!R(6)) l = l.slice(0, 1 + R(l.length)); if (up1) l.reverse(); w.push = l.concat({ name: 'Cable Fly', sets: 3, reps: 12, weight: 30 + 2.5 * Math.floor(i / 3), rpe: 8 });
      });
      const wk = 1 + R(10), c = wk - 1; currentWeek = wk; lsSet('kt_week', wk); setCustomRoutine(cr); const A = copy(getCustomRoutine()), at = _isDeloadWk(A.weeks[c]) ? c + 1 : c, T = top(A.weeks[at]), how = any(['plus', 'ten', 'coach', 'day', 'carry']), N = up(T * (how === 'ten' ? .9 : 1.03 + rnd() * .1)); lsSet('kt_weights', { [L]: T });
      if (how === 'plus') _writeLoadLocal(L, N, 1); else if (how === 'ten') _writeLoadLocal(L, N, -1); else if (how === 'coach') executeCoachTool('set_exercise_weight', { name: L, weight: N }); else if (how === 'day') executeCoachTool('edit_programme_exercise', { day: 'Push', exercise: L, action: 'change', weight: N }); else carryForward('Push', L, N, c);
      const B = copy(getCustomRoutine()), said = [], bare = (r) => { const x = copy(r); delete x.rec; return JSON.stringify(x); }, load = (r) => { const x = copy(r); ['rec', 'weight', 'weights'].forEach((f) => delete x[f]); return JSON.stringify(x); }; n[how] = (n[how] || 0) + 1;
      if (JSON.stringify(B).indexOf('\\u0001') >= 0) said.push('a name of its own is left'); if (JSON.stringify(A.weeks) === JSON.stringify(B.weeks) && how !== 'plus') said.push('nothing done');
      B.weeks.forEach((w, j) => {
        const a = A.weeks[j].push, b = w.push, mine = [], say = (t) => said.push('week ' + (j + 1) + ' ' + t);
        if (a.length !== b.length || a.some((r, i) => load(r) !== load(b[i]))) return say('has other rows'); a.forEach((r, i) => { if (r.name === L && j >= at) mine.push([_rowTop(r), _rowTop(b[i])]); else if (bare(r) !== bare(b[i])) say('changed ' + r.name); if (b[i].rec && b[i].rec.name !== r.name) say('keeps ' + b[i].rec.name); });
        mine.sort((x, y) => y[0] - x[0]); if (!mine.length) return; const g = mine[0][1] / mine[0][0];
        mine.forEach((x) => { if (Math.abs(x[1] - x[0] * g) > 7.6 || (N > T ? x[1] < x[0] : x[1] > x[0])) say(JSON.stringify(mine)); });
      });
      if (how !== 'plus' && Math.abs(top(B.weeks[at]) - N) > .01) said.push('stands at ' + top(B.weeks[at]));
      if (said.length) bad.push([k, how, 'week ' + wk, T + ' to ' + N].concat(said.slice(0, 3)));
    }
    return { n, bad };
  }, [SEED, RUNS]);
  eq(out.bad, [], 'random programmes, FP167_SEED=' + SEED); assert(Object.keys(out.n).length === 5 && Math.min(...Object.values(out.n)) > RUNS / 12, 'each way of it: ' + J(out.n));
}));

// Weeks with repetitions of their own, lighter ones among them, and a word of the Coach's in any of them: which weeks take the repetitions, where the load begins to count, and what each later week makes of it, by arithmetic of this file's own.
serial('C: at random, a weight the Coach gives, alone or with repetitions, in a lighter week or in another', () => using({ seed: plan(() => [lift('Barbell Row', 3, 5, 200)], { week: 3, edit: (r) => { r.startedAt = 0; } }) }, async (app, p) => {
  const out = await p.evaluate(([seed, runs]) => {
    let s = seed; const rnd = () => (s = (s * 48271) % 2147483647) / 2147483647, R = (n) => Math.floor(rnd() * n), any = (l) => l[R(l.length)], L = 'Barbell Row', up = (x) => Math.max(5, Math.round(x / 2.5) * 2.5), copy = (x) => JSON.parse(JSON.stringify(x)), base = getCustomRoutine(), n = {}, bad = [];
    for (let k = 0; k < runs && bad.length < 3; k++) {
      const cr = copy(base), light = any([[4, 8, 12], [6, 12], [5, 9]]), first = 100 + 2.5 * R(80), step = any([0, 2.5, 5]), each = R(3) ? [any([8, 10]), any([5, 6]), any([3, 5])] : [5, 5, 5], own = any([null, 5, 6, 8, 12]), share = any([.6, .65, .7]);
      cr.weeks.forEach((w, i) => { const low = light.includes(i + 1); w.bName = low ? 'Deload' : 'BASE'; delete w.recOut; w.push = [{ name: L, sets: 3, reps: low && own ? own : each[Math.floor(i / 4)], weight: up((first + step * i) * (low ? share : 1)), rpe: 8, isMain: true }]; });
      const low = R(2) === 0, wk = any(low ? light.filter((x) => x < 12) : [1, 2, 3, 7, 10, 11].filter((x) => !light.includes(x))), c = wk - 1; currentWeek = wk; lsSet('kt_week', wk); setCustomRoutine(cr);
      const a = copy(getCustomRoutine().weeks).map((w) => w.push[0]), at = low ? c + 1 : c, T = a[at].weight, N = up(T * (.7 + rnd() * .6)), reps = R(2) ? any([3, 5, 6, 8]) : null; if (N === T) continue;
      executeCoachTool('edit_programme_exercise', Object.assign({ day: 'Push', exercise: L, action: 'change', weight: N }, reps ? { reps } : {})); const b = getCustomRoutine().weeks.map((w) => w.push[0]), said = [], how = (low ? 'lighter' : 'working') + (reps ? ' with reps' : ''); n[how] = (n[how] || 0) + 1;
      const r = a.map((x, j) => reps && (j === c || (j > c && !light.includes(j + 1) && x.reps === a[c].reps)) ? reps : x.reps), other = r[at] !== a[at].reps, by = (w, q) => w * (1 + q / 30); let last = at;
      a.forEach((x, j) => {
        let e = x.weight; if (j === at) e = N; else if (j > at) { if (other && r[j] !== r[at]) e = x.weight * by(N, r[at]) / by(T, a[at].reps); else if (light.includes(j + 1)) e = x.weight * b[last].weight / a[last].weight; else e = N / T >= .75 && N / T <= 1.25 ? x.weight + N - T : x.weight * N / T; }
        if (Math.abs(b[j].weight - e) > 1.26 || b[j].reps !== r[j]) said.push('week ' + (j + 1) + ': ' + x.weight + 'x' + x.reps + ' became ' + b[j].weight + 'x' + b[j].reps + ', not ' + Math.round(e * 10) / 10 + 'x' + r[j]); if (j >= at && !light.includes(j + 1)) last = j;
      });
      if (said.length) bad.push([k, how, 'week ' + wk, JSON.stringify(light), T + ' to ' + N, reps].concat(said.slice(0, 3)));
    }
    return { n, bad };
  }, [SEED, RUNS]);
  eq(out.bad, [], 'random programmes, FP167_SEED=' + SEED); assert(Object.keys(out.n).length === 4 && Math.min(...Object.values(out.n)) > RUNS / 8, 'each way of it: ' + J(out.n));
}));

serial('B: in kilos, and a week that is over by the time Save is pressed', () => using({ seed: twelve({ seed: { kt_unit_w: 'kg' } }) }, async (app, p) => {
  eq(await said(p, 'Overhead Press', 3, { w: 45, climb: 'hold' }), '45 kg from week 3 on.', 'kilos');
  await p.evaluate(() => { openRoutines(); _rtOpenEdit('Push', 'Overhead Press'); _rtStep('sets', 1); currentWeek++; _rtSave(); });
  eq(await p.evaluate(() => [currentWeek, getCustomRoutine().weeks.map((w) => w.push[1].sets).join('')]), [7, '333333444443'], 'Routines writes from the week it is now');
}));
