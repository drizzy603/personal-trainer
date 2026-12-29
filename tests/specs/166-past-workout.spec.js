// A past workout put right (web 20261229-5): a set corrected, taken off or added, a lift taken off, added or renamed, all of it
// through one function (_sessFix), the records and the working weights with it, and an Undo that puts the stores back to the byte.
// Before, only the figures of the sets that were there could be changed, and nothing could be undone.
const { serial, J, eq, day, lift, plan, session, using } = require('../lib/workout')('166');
const { assert } = require('../lib/harness');

const KEYS = ['kt_sessions', 'kt_weights', 'kt_prs', 'kt_ex_notes', 'kt_routine_backup'];
const LIFTS = [lift('Bench Press', 3, 8, 190, { isMain: true }), lift('Cable Row', 2, 10, 130)];
// Yesterday's workout is the one put right; the week before holds the same lifts. The working weights are the newest log's (the
// programme names others: a load that it prescribes stays when a log goes, as at a delete).
const LOGS = () => [session(-1, { 'Bench Press': [[185, 8], [185, 8], [190, 6]], 'Cable Row': [[120, 10], [120, 9]] }), session(-8, { 'Bench Press': [[180, 8], [180, 8]], 'Cable Row': [[115, 10]] })];
const SEEDED = (o = {}) => plan(LIFTS, { seed: Object.assign({ kt_sessions: J(LOGS()), kt_weights: J({ 'Bench Press': 190, 'Cable Row': 120 }), kt_prs: J({ 'Bench Press': 190, 'Cable Row': 120 }) }, o) });
const raw = (p) => p.evaluate((K) => K.map((k) => localStorage.getItem(k)), KEYS);
// what stands: each lift of the newest workout with its sets and efforts, the working weights, the records
const now = (p, n) => p.evaluate((n) => { const s = getSessions()[n || 0]; return { lifts: s.exercises.map((e) => e.name + ' ' + e.sets + ' ' + e.weight + ' ' + e.weightLog.map((w, i) => w + 'x' + e.reps[i]).join(' ') + ' @' + (e.rpeLog || []).join(',')), w: getWeights(), prs: getPRs() }; }, n);
// to: a change of the workout as it stands, then _sessFix. `f` is run in the page on [{i, name, sets: [[reps, lb, effort]]}]
const fix = (p, f, n) => p.evaluate(([f, n]) => { const s = getSessions()[n || 0], to = _sessTo(s), out = (0, eval)('(' + f + ')')(to) || to, did = _sessFix(s.id, out, s.date); window.__did = did; return did && { renamed: did.renamed }; }, [f.toString(), n]);
const undo = (p) => p.evaluate(() => window.__did.undo());

serial('A: a set corrected: its lift alone, and nothing else moves', () => using({ seed: SEEDED() }, async (app, p) => {
  const was = await raw(p); eq(await fix(p, (t) => { t[1].sets[1][0] = 8; }), { renamed: [] }, 'done'); const o = await now(p);
  eq(o.lifts, ['Bench Press 3 190 185x8 185x8 190x6 @8,8,8', 'Cable Row 2 120 120x10 120x8 @8,8'], 'the reps'); eq(o.w, { 'Bench Press': 190, 'Cable Row': 120 }, 'the working weights stay');
  eq((await now(p, 1)).lifts, ['Bench Press 2 180 180x8 180x8 @8,8', 'Cable Row 1 115 115x10 @8'], 'the week before is untouched');
  eq(await undo(p), true, 'undone'); eq(await raw(p), was, 'to the byte');
}));

serial('A: the top load corrected: the working weight and the record follow', () => using({ seed: SEEDED() }, async (app, p) => {
  const was = await raw(p); await fix(p, (t) => { t[0].sets[2][1] = 187.5; }); let o = await now(p);
  eq([o.lifts[0], o.w['Bench Press'], o.prs['Bench Press']], ['Bench Press 3 187.5 185x8 185x8 187.5x6 @8,8,8', 187.5, 187.5], 'follows'); await undo(p); eq(await raw(p), was, 'to the byte');
  // in the week before, a newer log of the lift holds the working weight; the record goes by the ledger
  await fix(p, (t) => { t[0].sets[0][1] = 200; }, 1); o = await now(p, 1); eq([o.w['Bench Press'], o.prs['Bench Press']], [190, 200], 'an older one'); await undo(p); eq(await raw(p), was, 'and back');
}));

serial('A: a set taken off goes with its load and its effort, one added comes with them', () => using({ seed: SEEDED() }, async (app, p) => {
  const was = await raw(p); await fix(p, (t) => { t[0].sets[0][2] = 7; t[0].sets[2][2] = 10; }); eq((await now(p)).lifts[0], 'Bench Press 3 190 185x8 185x8 190x6 @7,8,10', 'the efforts');
  await fix(p, (t) => { t[0].sets.splice(2, 1); }); let o = await now(p); eq([o.lifts[0], o.w['Bench Press'], o.prs['Bench Press']], ['Bench Press 2 185 185x8 185x8 @7,8', 185, 185], 'the top one gone'); await undo(p);
  await fix(p, (t) => { t[0].sets.splice(1, 1); }); o = await now(p); eq([o.lifts[0], o.w['Bench Press']], ['Bench Press 2 190 185x8 190x6 @7,10', 190], 'the middle one gone'); await undo(p);
  await fix(p, (t) => { t[1].sets.push([12, 100, 9]); }); eq((await now(p)).lifts[1], 'Cable Row 3 120 120x10 120x9 100x12 @8,8,9', 'one more');
  await fix(p, (t) => { t[1].sets.push([12, 100]); }); eq((await now(p)).lifts[1], 'Cable Row 4 120 120x10 120x9 100x12 100x12 @8,8,9,', 'one whose effort nobody said');
  assert((await raw(p))[0] !== was[0], 'the workout is another');
}));

serial('A: a lift with no set left goes; its working weight is the log before it, or none', () => using({ seed: SEEDED() }, async (app, p) => {
  const was = await raw(p); await fix(p, (t) => { t[1].sets = []; }); let o = await now(p);
  eq([o.lifts, o.w, o.prs], [['Bench Press 3 190 185x8 185x8 190x6 @8,8,8'], { 'Bench Press': 190, 'Cable Row': 115 }, { 'Bench Press': 190, 'Cable Row': 115 }], 'the row is gone'); await undo(p); eq(await raw(p), was, 'to the byte');
  await fix(p, (t) => t.slice(0, 1)); eq((await now(p)).w, { 'Bench Press': 190, 'Cable Row': 115 }, 'left out says the same'); await undo(p);
  await fix(p, (t) => t.slice(0, 1), 1); eq((await now(p)).w, { 'Bench Press': 190, 'Cable Row': 120 }, 'an older one: the newest log holds it'); await fix(p, (t) => t.slice(0, 1)); o = await now(p); eq([o.w, o.prs], [{ 'Bench Press': 190 }, { 'Bench Press': 190 }], 'in no log any more');
  await undo(p); await p.evaluate(() => { const l = getSessions(); l.find((x) => x.exercises.length === 2).wSet = { 'Bench Press': [null, 190], 'Cable Row': [112.5, 120] }; lsSet('kt_sessions', l); });
  await fix(p, (t) => t.slice(0, 1)); eq(await p.evaluate(() => [getWeights()['Cable Row'], getSessions()[0].wSet]), [112.5, { 'Bench Press': [null, 190] }], 'a stamped one gives back the load it replaced, and its stamp goes');
  eq(await fix(p, () => []), null, 'a workout keeps one lift: to be rid of it, it is deleted'); eq(await fix(p, (t) => { t[0].sets = []; }), null, 'nor without a set');
}));

serial('A: a lift that was left out then is added, and sets its working weight as a late log does', () => using({ seed: SEEDED({ kt_weights: J({ 'Bench Press': 190, 'Cable Row': 120, 'Hammer Curl': 40 }) }) }, async (app, p) => {
  const was = await raw(p); await fix(p, (t) => { t.push({ i: -1, name: 'Hammer Curl', sets: [[12, 30, 8], [12, 30, 9]] }, { i: -1, name: 'Face Pull', sets: [[15, 45]] }); }); const o = await now(p);
  eq(o.lifts.slice(2), ['Hammer Curl 2 30 30x12 30x12 @8,9', 'Face Pull 1 45 45x15 @'], 'two more'); eq(o.w, { 'Bench Press': 190, 'Cable Row': 120, 'Hammer Curl': 40, 'Face Pull': 45 }, 'a late log only raises one'); eq(o.prs['Face Pull'], 45, 'the record');
  await undo(p); eq(await raw(p), was, 'to the byte');
}));

serial('A: another name takes the note, the record and the working weight along', () => using({ seed: SEEDED({ kt_ex_notes: J({ 'Cable Row': 'Close handle' }) }) }, async (app, p) => {
  const was = await raw(p); eq(await fix(p, (t) => { t[1].name = 'Machine Row'; }, 1), { renamed: [{ from: 'Cable Row', to: 'Machine Row' }] }, 'said'); await undo(p); eq(await raw(p), was, 'to the byte');
  await fix(p, (t) => { t[1].name = 'Machine Row'; }); const o = await now(p); eq([o.lifts[1], o.w['Machine Row'], o.w['Cable Row'], o.prs['Machine Row'], o.prs['Cable Row']], ['Machine Row 2 120 120x10 120x9 @8,8', 120, 120, 120, 115], 'the other week still holds the old name');
  await undo(p); eq(await raw(p), was, 'and back');
}));

serial('A: nothing changed, no such workout, no room: nothing is written', () => using({ seed: SEEDED() }, async (app, p) => {
  const was = await raw(p); eq(await fix(p, () => {}), null, 'the same'); eq(await p.evaluate(() => _sessFix(12345, [{ i: 0, name: 'X', sets: [[1, 1]] }])), null, 'none of that id'); eq(await raw(p), was, 'nothing written');
  const o = await p.evaluate(() => { const real = Storage.prototype.setItem; Storage.prototype.setItem = function (k, v) { if (k === 'kt_sessions') throw new Error('full'); return real.call(this, k, v); };
    try { const s = getSessions()[0], to = _sessTo(s); to[0].sets[2][1] = 200; return { did: _sessFix(s.id, to, s.date), top: getSessions()[0].exercises[0].weight, w: getWeights()['Bench Press'] }; } finally { Storage.prototype.setItem = real; } });
  eq(o, { did: false, top: 190, w: 190 }, 'no room'); eq(await raw(p), was, 'and nothing half done');
}));

serial('A: Undo once more was written: this workout alone goes back; one changed again stays', () => using({ seed: SEEDED() }, async (app, p) => {
  await fix(p, (t) => { t[0].sets[2][1] = 200; t[1].sets = []; }); eq((await now(p)).w, { 'Bench Press': 200, 'Cable Row': 115 }, 'changed');
  await p.evaluate((d) => { const l = getSessions(); l.unshift({ id: Date.now(), date: d, type: 'Push', week: 6, prs: [], exercises: [{ name: 'Cable Row', sets: 1, reps: [10], weight: 125, weightLog: [125], rpe: 8 }] }); lsSet('kt_sessions', l); _setWorkingWeights(l[0].exercises, d, l[0]); recomputePRs(); }, day(0));
  await undo(p); const o = await now(p, 1); eq([o.lifts, o.w, o.prs], [['Bench Press 3 190 185x8 185x8 190x6 @8,8,8', 'Cable Row 2 120 120x10 120x9 @8,8'], { 'Bench Press': 190, 'Cable Row': 125 }, { 'Bench Press': 190, 'Cable Row': 125 }], 'the new log stands');
  await fix(p, (t) => { t[0].sets[0][0] = 5; }, 1); await p.evaluate(() => { window.__first = window.__did; }); await fix(p, (t) => { t[0].sets[0][0] = 4; }, 1); const held = await raw(p);
  eq(await p.evaluate(() => window.__first.undo()), false, 'changed since'); eq(await raw(p), held, 'it stays'); eq(await app.toast(), 'This workout has changed since. It stays as it is.', 'and says so');
}));

// Old imports keep their sets nested; what a fix does not touch stays with a lift.
serial('A: an old log\u2019s nested sets, notes and marks', () => using({ seed: SEEDED({ kt_sessions: J([Object.assign(session(-1, {}), { exercises: [{ name: 'Overhead Press', ss: true, note: 'Belt off', sets: [{ reps: 8, weight: 95, rpe: 7 }, { reps: 8, weight: 95, rpe: 9 }] }] })]) }) }, async (app, p) => {
  await fix(p, (t) => { t[0].sets[1][0] = 6; }); eq(await p.evaluate(() => { const e = getSessions()[0].exercises[0]; return [e.sets, e.reps, e.weightLog, e.rpeLog, e.note, e.ss]; }), [2, [8, 6], [95, 95], [7, 9], 'Belt off', true], 'all of it');
}));

// The Coach files a top set and its back-offs as two entries of one lift: the working weight was the lighter one's, the last.
serial('A: a lift that stands twice in a workout: its working weight is the heaviest entry\u2019s', () => using({ seed: SEEDED({ kt_sessions: J([session(-8, { 'Bench Press': [[180, 8]] })]), kt_weights: J({ 'Bench Press': 180 }) }) }, async (app, p) => {
  const log = (a, b) => p.evaluate(([a, b]) => { const e = (w, n) => ({ name: 'Bench Press', sets: n, reps: Array(n).fill(8), weight: w }); return [executeCoachTool('log_session', { date: todayISO(), type: 'Push', exercises: [e(a, 1), e(b, 3)] }).ok, getWeights()['Bench Press']]; }, [a, b]);
  eq(await log(225, 185), [true, 225], 'the top set first'); await fix(p, (t) => { t[1].sets[0][1] = 190; }); eq((await now(p)).w, { 'Bench Press': 225 }, 'a back-off corrected'); await fix(p, (t) => { t[0].sets[0][1] = 230; }); eq((await now(p)).w, { 'Bench Press': 230 }, 'the top set corrected');
  await fix(p, (t) => { t.splice(0, 1); }); eq((await now(p)).w, { 'Bench Press': 190 }, 'the top set\u2019s entry taken off'); await undo(p); eq((await now(p)).w, { 'Bench Press': 230 }, 'and back');
  await p.evaluate(() => deleteSession(getSessions()[0].id)); eq(await log(185, 225), [true, 225], 'the back-offs first'); await p.evaluate(() => deleteSession(getSessions()[0].id)); eq(await p.evaluate(() => getWeights()['Bench Press']), 180, 'deleted, the week before stands');
}));

// A top set and its back-offs stand under one name; one of them was another lift. The old name's working weight had gone along with
// the new one, at the other row's load, and the old name had none left (found by a reader, 29 Dec 2026).
serial('A: one of two of a name was another lift: each has the load it was done with', () => using({ seed: SEEDED({ kt_sessions: J([Object.assign(session(-1, {}), { wSet: { 'Bench Press': [180, 245] }, exercises: [[245, [3]], [185, [8, 8]]].map(([w, r]) => ({ name: 'Bench Press', sets: r.length, reps: r, weight: w, weightLog: r.map(() => w), rpe: 8 })) })]), kt_weights: J({ 'Bench Press': 245 }), kt_ex_notes: J({ 'Bench Press': 'Wide' }) }) }, async (app, p) => {
  const was = await raw(p); await fix(p, (t) => { t[0].name = 'Incline Bench Press'; }); let o = await now(p); eq([o.w, o.prs['Bench Press'], o.prs['Incline Bench Press']], [{ 'Bench Press': 185, 'Incline Bench Press': 245 }, 185, 245], 'the top set');
  eq(await p.evaluate(() => [lsGet('kt_ex_notes'), Object.keys(getSessions()[0].wSet)]), [{ 'Bench Press': 'Wide' }, ['Bench Press', 'Incline Bench Press']], 'the note stays with the name that is still there, and the log says what it set'); await undo(p); eq(await raw(p), was, 'to the byte');
  await fix(p, (t) => { t[1].name = 'Incline Bench Press'; }); o = await now(p); eq(o.w, { 'Bench Press': 245, 'Incline Bench Press': 185 }, 'the back-offs'); await undo(p); eq(await raw(p), was, 'to the byte again');
  await fix(p, (t) => { t[0].name = t[1].name = 'Incline Bench Press'; }); eq((await now(p)).w, { 'Incline Bench Press': 245 }, 'both: the name has gone, its load with it');
}));

// Two hundred changes made at random, each undone: the stores are what they were, and between the two the workout is what was
// asked for and the records are what the logs say when they are read anew.
serial('A: two hundred changes at random', () => using({ seed: SEEDED() }, async (app, p) => {
  const bad = await p.evaluate((K) => {
    let seed = 11; const R = (n) => { seed = (seed * 1103515245 + 12345) % 2147483648; return Math.floor(seed / 65536) % n; }, bad = [], text = () => K.map((k) => localStorage.getItem(k));
    for (let t = 0; t < 200 && bad.length < 5; t++) {
      const s = getSessions()[R(2)], to = _sessTo(s), was = text(), what = [];
      for (let c = 0; c <= R(3); c++) {
        const x = to[R(to.length)]; if (!x) break; const j = R(Math.max(1, x.sets.length)), k = R(7);
        if (k === 0 && x.sets[j]) x.sets[j][0] = 1 + R(12); else if (k === 1 && x.sets[j]) x.sets[j][1] = 5 * (20 + R(30)); else if (k === 2) x.sets.splice(j, 1); else if (k === 3) x.sets.push([1 + R(12), 5 * (20 + R(30)), 6 + R(5)]);
        else if (k === 4) x.name = ['Bench Press', 'Machine Row', 'Cable Row'][R(3)]; else if (k === 5) to.push({ i: -1, name: 'Face Pull', sets: [[10, 40]] }); else to.splice(to.indexOf(x), 1); what.push(k);
      }
      const want = to.filter((x) => x.sets.length).map((x) => [x.name, x.sets.map((y) => [y[0], y[1]])]), id = s.id, did = _sessFix(id, to, s.date), got = getSessions().find((x) => x.id === id).exercises.map((e) => [e.name, e.weightLog ? e.weightLog.map((w, i) => [e.reps[i], w]) : []]);
      if (!did) { if (JSON.stringify(text()) !== JSON.stringify(was)) bad.push(t + ' wrote though it answered ' + did); continue; }
      if (JSON.stringify(got) !== JSON.stringify(want)) bad.push(t + ' [' + what + '] ' + JSON.stringify(got) + ' not ' + JSON.stringify(want));
      if (JSON.stringify(getPRs()) !== JSON.stringify(_prHeads())) bad.push(t + ' records');
      if (did.undo() !== true || JSON.stringify(text()) !== JSON.stringify(was)) bad.push(t + ' [' + what + '] not undone');
    }
    return bad;
  }, KEYS); eq(bad, [], 'every one');
}));

serial('B: the sheet: a fix is said with an Undo; a Save with nothing changed says nothing', () => using({ seed: SEEDED() }, async (app, p) => {
  await p.evaluate(() => { switchTab('progress'); }); const was = await raw(p), open_ = () => p.evaluate(() => openSessionEditor(getSessions()[0].id)), save = () => p.click('#sessEditOverlay button:text-is("Save changes")');
  await open_(); await p.fill('#se_0_2_w', '195'); await save(); eq([await app.has('#sessEditOverlay'), (await now(p)).w['Bench Press']], [false, 195], 'saved'); assert(/^Workout corrected/.test(await app.toast()), await app.toast()); await app.undo(); eq(await raw(p), was, 'undone to the byte');
  await open_(); await p.fill('#se_1_name', 'Machine Row'); await save(); assert(/^Now logged as Machine Row/.test(await app.toast()), await app.toast()); await app.undo(); eq(await raw(p), was, 'and the name');
  await app.wait(200); await p.evaluate(() => { document.getElementById('toast').classList.remove('show'); }); await open_(); await save(); eq([await app.has('#sessEditOverlay'), await app.toast(), await raw(p)], [false, '', was], 'nothing to save');
}));

serial('B: the sheet in kg: a field nobody touched keeps the load as it is stored', () => using({ seed: SEEDED({ kt_unit_w: 'kg', kt_sessions: J([session(-1, { 'Bench Press': [[187.3, 8], [187.3, 8]], 'Cable Row': [[120, 10]] })]), kt_weights: J({ 'Bench Press': 187.3, 'Cable Row': 120 }) }) }, async (app, p) => {
  await p.evaluate(() => { switchTab('progress'); openSessionEditor(getSessions()[0].id); }); eq(await app.val('#se_0_0_w'), '85', 'shown rounded'); await p.fill('#se_0_1_r', '7'); await p.fill('#se_1_0_w', '60'); await p.click('#sessEditOverlay button:text-is("Save changes")');
  const o = await now(p); eq([o.lifts[0], o.w['Bench Press']], ['Bench Press 2 187.3 187.3x8 187.3x7 @8,8', 187.3], 'the untouched ones'); assert(Math.abs(o.w['Cable Row'] - 132.3) < 0.06, 'the typed one: ' + o.w['Cable Row']);
}));
