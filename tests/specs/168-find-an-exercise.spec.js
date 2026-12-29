// Finding an exercise by what is typed (web 20261229-8): every word of it begins a word of the name, as it is written or by the
// usual short names, then of its muscles or what it is done with. What the old search found is found still, and one rule
// (_exFind) serves every list: Routines, an empty day, the open workout and the library page.
const { serial, J, eq, lift, plan, using, session } = require('../lib/workout')('168');
const { assert } = require('../lib/harness');

const find = (p, q, n) => p.evaluate(([q, n]) => _exFind(q).slice(0, n || 99).map((e) => e.name), [q, n]);
const FOUR = [lift('Bench Press', 3, 8, 185, { isMain: true }), lift('Overhead Press', 3, 8, 115), lift('Cable Fly', 3, 12, 30), lift('Tricep Pushdown', 3, 12, 50)];
const MINE = plan(FOUR, { seed: { kt_sessions: J([session(-2, { 'Flat DB Press': [[60, 8]], 'Barbell Curl': [[65, 10]] })]), kt_custom_ex: J([{ name: 'Wall Walk', cat: 'Push', muscles: 'Shoulders', equip: 'None' }]) } });

const BARE = Object.assign({}, MINE, { kt_sessions: '[]' });
serial('A: the words of a name, in any order and by the usual short names', () => using({ seed: BARE }, async (app, p) => {
  const T = [['dumbbell lateral raise', 'DB Lateral Raise'], ['dumbb lat', 'DB Lateral Raise'], ['lateral db', 'DB Lateral Raise'], ['dumbbell shoulder press', 'Seated DB Shoulder Press'], ['incline dumbbell curl', 'Incline DB Curl'],
    ['dumbbell bench', 'DB Bench Press'], ['Bench Press (Dumbbell)', 'DB Bench Press'], ['pullups', 'Pull Up'], ['pull up', 'Pull Up'], ['rdl', 'Romanian Deadlift'], ['lat pull down', 'Lat Pulldown'], ['ohp', 'Overhead Press'], ['flat bench', 'Barbell Bench Press'],
    ['bb row', 'Barbell Row'], ['squats', 'Barbell Back Squat'], ['wall w', 'Wall Walk'], ['leg press calf', 'Leg Press Calf Raise'], ['leg press', 'Leg Press']];
  const got = []; for (const [q] of T) got.push([q, (await find(p, q, 1))[0]]); eq(got, T, 'the first one found');
  eq(await p.evaluate(() => _exFind('').length), 0, 'nothing typed'); eq((await find(p, 'leg press calf', 2)), ['Leg Press Calf Raise', 'Leg Press'], 'the lift it is told apart from comes after it'); eq((await find(p, 'pres', 60)).slice(0, 20).filter((n) => !/Press/.test(n)), [], 'half a word');
  eq([await find(p, 'zercher xyz'), await find(p, '  ')], [[], []], 'nothing');
  eq([await find(p, 'body weight'), await find(p, 'body weight squat')], [await find(p, 'bodyweight'), ['Sissy Squat', 'Pistol Squat', 'Skater Squat', 'Barbell Back Squat']], 'body weight, in two words: what is done with it, then the lift it is nearest to');
  eq([await find(p, 'single-arm front raise'), await find(p, 'bodyweight split squat')], [['Front Raise'], ['Bulgarian Split Squat']], 'one that is not there: the nearest'); assert((await find(p, 'body weight')).includes('Glute Bridge'), 'what is done with the body alone');
  assert((await find(p, 'triceps cable')).every((n) => n) && (await find(p, 'triceps cable')).includes('Tricep Pushdown'), 'what it works and what it is done with: ' + J(await find(p, 'triceps cable')));
}));

serial('A: a muscle brings what works it most, half a word the names first', () => using({ seed: BARE }, async (app, p) => {
  const top = async (q, n) => (await find(p, q, n)).join(', ');
  eq(await top('chest', 6), 'Barbell Bench Press, Incline Dumbbell Press, Cable Fly, Dips, Push Up, DB Bench Press', 'chest'); eq(await top('back', 5), 'Pull Up, Seated Cable Row, Lat Pulldown, Chest Supported Row, Single Arm DB Row', 'back');
  eq(await top('hamstrings', 3), 'Romanian Deadlift, Seated Leg Curl, Lying Leg Curl', 'hamstrings'); eq(await top('biceps', 4), 'Hammer Curl, Barbell Curl, Incline DB Curl, Preacher Curl', 'biceps'); eq(await top('core', 4), 'Hanging Leg Raise, Cable Crunch, Plank, Ab Wheel Rollout', 'core');
  assert((await find(p, 'shoulders', 8)).every((n) => /Shoulder|Lateral|Overhead|Arnold|Face|Delt|Raise|Press/.test(n)), 'shoulders: ' + await top('shoulders', 8)); assert((await find(p, 'chest')).includes('Chest Supported Row'), 'and the names that say it still');
  eq((await find(p, 'dumbb press', 7)).filter((n) => !/^(?=.*(DB|Dumbbell))(?=.*Press)/.test(n)), [], 'dumbb press'); eq((await find(p, 'bb press', 3)).filter((n) => !/Barbell/.test(n)), [], 'bb press'); eq((await top('row', 2)), 'Barbell Row, Seated Cable Row', 'the plain one first');
}));

serial('A: whatever the old search found is found, the names before the muscles', () => using({ seed: MINE }, async (app, p) => {
  const r = await p.evaluate(() => {
    const all = getAllExercises(), lost = [], late = [], qs = {}; all.forEach((e) => { const n = e.name.toLowerCase(); [2, 3, 5].forEach((k) => { for (let i = 0; i + k <= n.length; i += 3) qs[n.slice(i, i + k)] = 1; }); String(e.muscles || '').toLowerCase().split(/[, ]+/).forEach((m) => { qs[m] = 1; }); });
    Object.keys(qs).filter((q) => q.trim() && /[a-z0-9]/.test(q)).forEach((q0) => {
      const q = q0.trim(), names = _exFind(q).map((e) => e.name), old = all.filter((e) => e.name.toLowerCase().indexOf(q) >= 0 || String(e.muscles || '').toLowerCase().indexOf(q) >= 0).map((e) => e.name), miss = old.filter((n) => names.indexOf(n) < 0 && !(n === 'DB Bench Press' && names.indexOf('Flat DB Press') >= 0));
      if (miss.length) lost.push([q, miss[0]]);
      const start = (n) => n.toLowerCase().split(/[^a-z0-9]+/).some((w) => w.indexOf(q) === 0); let seen = false; names.slice(1).forEach((n) => { if (n === 'Flat DB Press') return; if (!start(n)) seen = true; else if (seen && !/[^a-z0-9]/.test(q) && !/^(chest|back|lats|core|abs|(tricep|bicep|glute|hamstring|quad|shoulder|forearm|oblique|delt|pec)s?|traps|calves)$/.test(q)) late.push([q, n]); });
    });
    return { n: Object.keys(qs).length, lost: lost.slice(0, 5), late: late.slice(0, 5) };
  });
  assert(r.n > 1500, 'typed: ' + r.n); eq([r.lost, r.late], [[], []], 'lost, and names that begin so behind others');
}));

serial('A: a lift logged under a name of its own is one row, under that name, found by either', () => using({ seed: MINE }, async (app, p) => {
  eq([await find(p, 'flat db', 3), (await find(p, 'dumbbell bench', 1)), (await find(p, 'DB Bench Press', 1))], [['Flat DB Press'], ['Flat DB Press'], ['Flat DB Press']], 'as it was logged, as the library has it'); eq([(await find(p, 'fla'))[0], await find(p, 'at db')], ['Flat DB Press', ['Flat DB Press']], 'half a word of it, a piece out of its middle'); const press = await find(p, 'press'); assert(press.includes('Flat DB Press') && !press.includes('DB Bench Press') && new Set(press).size === press.length, J(press));
  eq(await p.evaluate(() => { const e = _exFind('flat db')[0]; return [e.cat, /Pectoral|Chest/i.test(e.muscles), /Dumbbell/.test(e.equip)]; }), ['Push', true, true], 'with what the library knows of it');
  const ms = await p.evaluate(() => { const s = getSessions(), one = s[0]; for (let i = 0; i < 499; i++) s.push(Object.assign({}, one, { id: 9e11 + i })); let n = 0; const old = _lastDone; window._lastDone = (x) => { n++; return old(x); }; const t = performance.now(); for (let i = 0; i < 20; i++) _exFind('press'); const d = (performance.now() - t) / 20; window._lastDone = old; return [n, d]; });
  assert(ms[0] === 0 && ms[1] < 60, 'one keystroke with 500 workouts, in ms: ' + J(ms));
}));

serial('A: instead of a lift, of the names found alike those that work its muscles come first', () => using({ seed: BARE }, async (app, p) => {
  const inst = (q, of, n) => p.evaluate(([q, of, n]) => _exFind(q, null, of).slice(0, n || 99).map((e) => e.name), [q, of, n]);
  // “dumbbell press” is a usual name of the DB Bench Press, so that one stays the first whatever it is to replace
  eq(await inst('dumbbell press', 'Overhead Press', 3), ['DB Bench Press', 'Seated DB Shoulder Press', 'Single-Arm DB Shoulder Press'], 'instead of a shoulder press'); eq((await find(p, 'dumbbell press', 3)).filter((n) => /Shoulder/.test(n)), [], 'on its own');
  eq([(await inst('dumbbell', 'Cable Fly', 2)).sort(), (await inst('cable', 'Barbell Curl', 1)), (await inst('press', 'Overhead Press', 3)).filter((n) => !/Shoulder|Arnold|Landmine/.test(n))], [['DB Fly', 'Incline DB Fly'], ['Cable Curl'], []], 'a fly, a curl, a press');
  assert((await inst('dumbbell press', 'Bench Press', 4)).every((n) => !/Shoulder/.test(n)), 'instead of a bench press: ' + J(await inst('dumbbell press', 'Bench Press', 4)));
  eq([(await inst('db bench press', 'Overhead Press', 1)), (await inst('dumbbell lateral raise', 'Bench Press', 1))], [['DB Bench Press'], ['DB Lateral Raise']], 'the one that is named stays the first');
  for (const q of ['dumbbell press', 'row', 'cable', 'chest', 'pull']) { const of = 'Overhead Press'; eq((await inst(q, of)).sort(), (await find(p, q)).sort(), 'as many are found: ' + q); eq(await inst(q, 'Nothing I know'), await find(p, q), 'a lift nobody knows: ' + q); }
}));

const hits = (p, sel) => p.$$eval(sel, (a) => a.map((e) => e.dataset.n));
serial('B: Routines, an empty day, the open workout and the library page all find it', () => using({ native: true, seed: MINE }, async (app, p) => {
  await p.evaluate(() => { switchTab('settings'); openRoutines('Push'); }); const C = '#rt-card-Push ';
  await p.click(C + '.kt-rt-add'); await p.type('#rtSearch', 'dumbbell lateral'); eq((await hits(p, C + '.kt-bd-hit'))[0], 'DB Lateral Raise', 'Routines, add');
  await p.evaluate(() => { _rtAdd = null; _rtOpenEdit('Push', 'Overhead Press'); }); await p.click('button:text-is("Change exercise \u203a")'); await p.type('#rtSwapSearch', 'arnold dumbb'); eq((await hits(p, '#rtSheet .kt-bd-hit'))[0], 'Arnold Press', 'Routines, swap'); await p.fill('#rtSwapSearch', 'dumbbell press'); eq((await hits(p, '#rtSheet .kt-bd-hit')).slice(0, 3), ['Flat DB Press', 'Seated DB Shoulder Press', 'Single-Arm DB Shoulder Press'], 'instead of a shoulder press');
  await p.evaluate(() => { closeRoutines(); openBuildDay('Arms'); }); await p.click('#bdSheet button:text-is("+ Add another")'); await p.type('#bdSearch', 'dumbbell incline curl'); eq((await hits(p, '#bdSheet .kt-bd-hit'))[0], 'Incline DB Curl', 'an empty day');
  await p.evaluate(() => { closeBuildDay(); openExLib(); _libSearch = 'dumbbell lateral raise'; _libFilter = 'All'; }); const lib = await p.evaluate(() => [/DB Lateral Raise/, /Barbell Back Squat/].map((r) => r.test(_renderExLibList()))); eq(lib, [true, false], 'the library page');
}));

serial('A: a fly from high to low is not the one from low to high', () => using({ seed: plan(FOUR, { seed: { kt_sessions: J([session(-2, { 'High-to-Low Cable Fly': [[30, 12]] }), session(-5, { 'Low-to-High Cable Fly': [[25, 12]] })]) } }) }, async (app, p) => {
  eq([(await find(p, 'low-to-high', 1)), (await find(p, 'low to high cable fly', 1))], [['Low-to-High Cable Fly'], ['Low-to-High Cable Fly']], 'found by its name, though the other was done since');
  const tips = await p.evaluate(() => [_exLibNear('High-to-Low Cable Fly').tips[0], _exLibEntry('Low-to-High Cable Fly').tips[0]].map((t) => /lowest setting/.test(t))); eq(tips, [false, true], 'nor does it tell to set the pulleys at the bottom');
}));

serial('B: a day with a paused bench press can still be given the bench press', () => using({ native: true, seed: plan([lift('Paused Bench Press', 3, 5, 165, { isMain: true }), lift('Cable Fly', 3, 12, 30)], { seed: { kt_sessions: J([session(-2, { 'Paused Bench Press': [[165, 5]] })]) } }) }, async (app, p) => {
  await p.evaluate(() => { switchTab('settings'); openRoutines('Push'); }); const C = '#rt-card-Push '; await p.click(C + '.kt-rt-add'); await p.type('#rtSearch', 'barbell bench press'); eq((await hits(p, C + '.kt-bd-hit'))[0], 'Barbell Bench Press', 'Routines, add');
  await p.evaluate(() => { _rtAdd = null; _rtOpenEdit('Push', 'Cable Fly'); }); await p.click('button:text-is("Change exercise \u203a")'); await p.type('#rtSwapSearch', 'bench press'); assert((await hits(p, '#rtSheet .kt-bd-hit')).includes('Barbell Bench Press'), 'Routines, swap');
  await p.evaluate(() => { closeRoutines(); openExLib(); _libSearch = 'bench press'; _libFilter = 'All'; }); eq(await p.evaluate(() => [/Barbell Bench Press/, /Paused Bench Press/].map((r) => r.test(_renderExLibList()))), [true, false], 'the library page'); await p.evaluate(() => { closeExLib(); switchTab('log'); }); await app.start(); await app.pill(1); await app.edit(); await p.click('#runner-ex-edit-sheet [onclick*="_openRunnerExPicker()"]');
  await p.fill('#runner-ex-picker-q', 'barbell bench press'); eq((await hits(p, '#runner-ex-picker-list button[data-n]'))[0], 'Barbell Bench Press', 'the open workout');
}));

serial('B: the open workout finds it too, and a day is not offered what it has', () => using({ native: true, seed: MINE }, async (app, p) => {
  const L = '#runner-ex-picker-list button[data-n]'; await app.start(); await app.pill(2); await app.edit(); await p.click('#runner-ex-edit-sheet [onclick*="_openRunnerExPicker()"]');
  await p.fill('#runner-ex-picker-q', 'dumbbell shoulder press'); eq((await hits(p, L)).slice(0, 2), ['Seated DB Shoulder Press', 'Single-Arm DB Shoulder Press'], 'best first'); await p.fill('#runner-ex-picker-q', 'row'); eq((await hits(p, L))[0], 'Barbell Row', 'row'); await p.fill('#runner-ex-picker-q', 'dumbbell'); eq((await hits(p, L)).slice(0, 2), ['Seated DB Shoulder Press', 'Single-Arm DB Shoulder Press'], 'instead of a shoulder press, whatever the alphabet says'); await p.fill('#runner-ex-picker-q', 'hamstrings'); eq((await hits(p, L)).slice(0, 4), ['Conventional Deadlift', 'Glute Ham Raise', 'Good Morning', 'Lying Leg Curl'], 'what works them most, not by the alphabet alone');
  await p.evaluate(() => { closeRunnerExEdit(); }); await p.evaluate(() => { openRoutines('Push'); }); await p.click('#rt-card-Push .kt-rt-add'); await p.type('#rtSearch', 'overhead'); const o = await hits(p, '#rt-card-Push .kt-bd-hit'); assert(o.length && !o.includes('Overhead Press'), 'it is on the day: ' + J(o));
  await p.fill('#rtSearch', ''); await p.type('#rtSearch', 'bench'); const b = await hits(p, '#rt-card-Push .kt-bd-hit'); assert(b.length > 3 && !b.includes('Barbell Bench Press') && !b.includes('Bench Press'), 'nor under the library\u2019s name for it: ' + J(b));
}));
