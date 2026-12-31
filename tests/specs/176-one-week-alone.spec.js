// A weight that is one week's alone is no measure for the weeks after it (30 Dec 2026). The Coach made week 6 a light one, 100 lb where the bench stood at 185, and then
// whatever changed "from this week on" measured the weeks to come by that 100: the +5 on Today made 357.5 lb of the next week's 187.5, the 10% off a stalled lift 320, a swap 300.
// Such a row says what its load would be on the line of the weeks after it (row.alone, _progLine). The bench here: 172.5 in week 1 and 2.5 more a week, week 12 a deload at 120.
// The numbers are typed by hand from what is right. FP176_ONLY, FP176_PAGE; the random cases: FP176_SEED, FP176_RUNS (400 programmes each, 100 with the mirrored storage, where every write takes longer and the engine is the same).
const { serial, J, eq, lift, plan, open, using } = require('../lib/workout')('176');
const { assert } = require('../lib/harness'), RULE = require('../lib/one-week-rule');
const RUNS = Number(process.env.FP176_RUNS || (process.env.STORE ? 100 : 400)), SEED = Number(process.env.FP176_SEED || (Date.now() % 1e6)), B = 'Bench Press', F = 'Face Pull';
const seed = () => ({ seed: plan(() => [lift(B, 3, 5, 200, { isMain: true }), lift(F, 3, 12, 20)], { week: 6, edit: (r) => {
  r.startedAt = 0; r.weeks.forEach((w, j) => { const lo = j === 11; w.bName = lo ? 'DELOAD' : 'BASE'; w.push[0].weight = lo ? 120 : 172.5 + 2.5 * j; w.push[1].weight = lo ? 12.5 : 20; }); } }) });

// What is pressed, one after the other, and what weeks 5 to 12 have then of the lift.
const press = (p, nm, steps, first) => p.evaluate(([nm, steps, first]) => {
  const said = [], coach = (q) => executeCoachTool('edit_programme_exercise', Object.assign({ day: 'Push', exercise: nm, action: 'change' }, q)); let name = nm; window._ktConfirm = (q) => q.onConfirm();
  steps.forEach(([who, a, b, c, d]) => { let o = { ok: true };
    if (who === 'owner') o = _pgDo('save:' + a + '/Push/' + nm, null, Object.assign({ load: String(b), 'for': c === 'alone' ? 'only' : 'on' }, d || {}));
    if (who === 'web') { openRoutines(); _rtOpenEdit('Push', nm); _rtEdit.w = b; _rtSet('scope', c === 'alone' ? 'only' : 'on'); _rtSave(); }
    if (who === 'coach') o = coach(Object.assign({ from_week: a, weight: b }, c === 'alone' ? { only_this_week: true } : {}, d || {}));
    if (who === 'weeks') { const W = getCustomRoutine().weeks; o = executeCoachTool('update_routine_weeks', { weeks: Object.keys(a).map((n) => { const w = W[n - 1], x = { wk: +n, bName: (d && d[n]) || w.bName, bColor: w.bColor }, to = [].concat(a[n]); let k = 0; x.push = w.push.map((e) => e.rec || e).map((e) => Object.assign({ name: e.name, sets: e.sets, reps: e.reps, rpe: e.rpe, weight: e.name === nm ? to[k++] || to[0] : e.weight, isMain: !!e.isMain }, e.name === nm ? c : {})); return x; }) }); if (b) said.push(o.message); }
    if (who === 'raw' || who === 'two') { const r = getCustomRoutine(); r.weeks.forEach((w, j) => { const e = w.push.find((x) => x.name === nm); if (who === 'raw' && a[j + 1]) e.weight = a[j + 1]; if (who === 'two') w.push.push({ name: nm, sets: 2, reps: b || 5, weight: _snapU(e.weight * a), rpe: 7 }); }); setCustomRoutine(r); }   // as a page before the mark left it; a second row of the same lift
    if (who === 'dl' || who === 'work') { const r = getCustomRoutine(), w = r.weeks[a - 1], lo = who === 'dl'; w.bName = lo ? 'DELOAD' : 'BASE'; w.push.forEach((e) => { e.weight = e.name === nm ? b : lo ? 12.5 : 20; }); setCustomRoutine(r); }   // that week a deload, or an ordinary one
    if (who === 'unmark') { const r = getCustomRoutine(); r.weeks.forEach((w) => w.push.forEach((e) => { delete e.alone; if (e.rec) delete e.rec.alone; })); setCustomRoutine(r); }
    if (who === 'goes') { said.push(JSON.stringify(_pgLift('6/Push/' + nm, {}).asks[0].value)); const m = _pgLift('6/Push/' + nm, { 'for': 'on' }); said.push(m.can ? m.say : 'cannot be saved'); o = _pgDo('save:6/Push/' + nm, null, { 'for': 'on' }); }   // the sheet as it opens, and its one answer turned
    if (who === 'webgoes') { openRoutines(); _rtOpenEdit('Push', nm); said.push(_rtEdit.scope); _rtSet('scope', 'from'); _rtSave(); }
    if (who === 'name') name = nm = a;
    if (who === 'known') lsSet('kt_weights', { [a]: b });
    if (who === 'swapto') { o = _pgDo('save:' + a + '/Push/' + nm, null, Object.assign({ swap: b }, c ? { 'for': c } : {}, d || {})); name = b; }
    if (who === 'did') lsSet('kt_sessions', [{ id: 9, type: 'Push', date: todayISO(), exercises: [{ name: nm, sets: 3, reps: [5, 5, 5], weight: a, weightLog: [a, a, a] }] }]);
    if (who === 'weight') o = executeCoachTool('set_exercise_weight', { name: nm, weight: a });
    // a workout of so many weeks ago as the app saves it: what was lifted is the working weight then
    if (who === 'saved') { const day = _ymdLocal(new Date(Date.now() - 6048e5 * (b === undefined ? 1 : b))), e = { name: nm, isMain: true, sets: 5, reps: [5, 5, 5, 5, 5], weight: a, weightLog: [a, a, a, a, a], rpe: c || 7, rpeLog: Array(5).fill(c || 7) }, s = { id: Date.now() - 6048e5 * (b === undefined ? 1 : b), type: 'Push', date: day, exercises: [e] }; lsSet('kt_sessions', [s].concat(getSessions())); _setWorkingWeights([e], day, s, { live: true }); }
    if (who === 'offer') { lsDel('kt_last_prog_week'); const x = _progressionLifts().find((y) => y.name === nm); said.push('stands at ' + _prescribedLb(nm) + (x ? ', +5 to ' + _progTargetLb(x) + ' ' + _loadFrom(nm) : ', no offer')); if (x && a) applyProgressionLocal(); }
    // the +5 as Today offers it: on what was lifted last week, every set clean
    if (who === 'plus') { lsSet('kt_sessions', [{ id: 8, type: 'Push', date: _ymdLocal(new Date(Date.now() - 864e5 * 7)), exercises: [{ name: nm, isMain: true, sets: 5, reps: [5, 5, 5, 5, 5], weight: a, weightLog: [a, a, a, a, a], rpe: 7, rpeLog: [7, 7, 7, 7, 7] }] }]); lsDel('kt_last_prog_week');
      const was = localStorage.getItem('kt_routine'), on = _progressionLifts().some((x) => x.name === nm); said.push('stands at ' + _prescribedLb(nm) + (on ? ', ' + _loadFrom(nm) : ', no offer')); if (on) applyProgressionLocal(); if (on && localStorage.getItem('kt_routine') === was) said.push('nothing changed'); lsDel('kt_sessions'); }
    if (who === 'asks') { const ex = (n, lb) => ({ name: n, isMain: true, sets: 5, reps: Array(5).fill(n === nm ? 5 : 12), weight: lb, weightLog: [lb, lb, lb, lb, lb], rpe: 7, rpeLog: [7, 7, 7, 7, 7] }), was = [window.getApiKey, window._coachAsk, window.switchTab, window.openCoachChat]; lsSet('kt_sessions', [{ id: 8, type: 'Push', date: _ymdLocal(new Date(Date.now() - 864e5 * 7)), exercises: [ex(nm, a)].concat(b ? ex(b, c) : []) }]); lsDel('kt_last_prog_week');
      window.getApiKey = () => 'k'; window._coachAsk = (m) => said.push(m.match(/Propose.*?tools\./)[0]); window.switchTab = window.openCoachChat = () => {}; startProgression(); [window.getApiKey, window._coachAsk, window.switchTab, window.openCoachChat] = was; lsDel('kt_sessions'); }   // what the Coach is asked
    // workouts of the weeks gone by, the newest first; the lift on a second, lighter day too
    if (who === 'logs') lsSet('kt_sessions', Object.keys(a).map(Number).sort((x, y) => y - x).map((n) => ({ id: n, type: 'Push', date: _ymdLocal(new Date(Date.now() - 6048e5 * (currentWeek - n))), exercises: [{ name: nm, isMain: true, sets: 3, reps: [5, 5, 5], weight: a[n], weightLog: [a[n], a[n], a[n]], rpe: 8, rpeLog: [8, 8, 8] }] })));
    if (who === 'days') { const r = getCustomRoutine(); r.weeks.forEach((w) => { w.pull = [{ name: nm, sets: 3, reps: 5, weight: _snapU(w.push.find((x) => x.name === nm).weight * a), rpe: 7 }]; }); setCustomRoutine(r); }
    if (who === 'pull') o = _pgDo('save:' + a + '/Pull/' + nm, null, { load: String(b), 'for': 'on' });   // on its second day
    if (who === 'off') { said.push('off ' + _stalledLb(nm) + (a ? ', ' + (_loadFrom(nm) || 'no week ahead') : '')); _writeLoadLocal(nm, _snapU(_stalledLb(nm) * 0.9), -1); }
    if (who === 'carry') { const w = getSessions()[0], k = _carryCandidates(w && w.exercises[0].weightLog[0] === a ? w : { id: 7, type: 'Push', date: _ymdLocal(new Date(Date.now() - 864e5 * (b || 0))), exercises: [{ name: nm, sets: 3, reps: [5, 5, 5], weight: a, weightLog: [a, a, a] }] })[0]; said.push(k ? 'offered' + (k.light ? ': ' + _carryAsks(k) : '') : 'not offered'); if (k) carryForward(k.slot, k.name, k.to, k.c); }
    if (who === 'card') { runnerSession = { type: 'Push', startedAt: 1, exercises: [] }; o = _runnerApplyToProgramme('rename', { oldName: nm, ex: { name: nm, sets: 3, reps: 5, weight: a }, touched: { weight: true }, at: b || 0 }); said.push(o.msg); o.ok = o.n > 0; runnerSession = null; }
    if (who === 'swap') { o = coach({ action: 'swap', from_week: a, rename_to: b, weight: c }); name = b; }
    if (who === 'tool') o = coach(a);   // the Coach's tool with just these words
    if (who === 'do') o = _pgDo(a, null, b || null);   // an act of the native sheets
    if (who === 'reset') { o = _pgDo('reset:' + a + '/Push', null, null); name = nm; }
    if (who === 'his') o = _pgDo('coach:' + a + '/Push/' + nm, null, null);
    if (who === 'add') o = _pgDo('add:' + a + '/Push', nm, null);
    if (who === 'kg' || who === 'lb') { setUnitW(who); _lsCache = {}; }
    if (who === 'note') { const c = getCustomRoutine(); _progHeavy(c.weeks[a - 1], 'push', nm).alone = b; setCustomRoutine(c); }   // a note as no page of ours writes it now
    if (who === 'now') { currentWeek = a; localStorage.setItem('kt_week', String(a)); }
    if (who === 'all') first = 0;   // every week is shown
    if (who === 'forget') { const c = getCustomRoutine(); c.weeks.forEach((w) => { delete w.gone; }); setCustomRoutine(c); }   // where a lift stood that is out: no page wrote it down before this one
    // a week goes by: all that has a time in it is a week older
    if (who === 'week') { const mv = (iso) => addDays(iso, -7), ss = getSessions(), r = getCustomRoutine(); ss.forEach((s) => { s.date = mv(s.date); s.id -= 6048e5; }); lsSet('kt_sessions', ss); localStorage.setItem('kt_week_monday', mv(localStorage.getItem('kt_week_monday') || _mostRecentMonday())); r.weeks.forEach((w) => Object.keys(w.had || {}).forEach((k) => { const h = w.had[k]; if (Array.isArray(h)) h[1] -= 6048e5; else w.had[k] = Object.fromEntries(Object.entries(h).map(([i, v]) => [i - 6048e5, v])); })); lsSet('kt_routine', r); _lsCache = {}; autoAdvanceWeek(); }
    if (who === 'climb') { const r = getCustomRoutine(); r.weeks.forEach((w, j) => { const e = w.push.find((x) => x.name === nm); e.weight = Array.isArray(a) ? a[j] : a + b * j; if (c) e.reps = c[j]; }); setCustomRoutine(r); }   // the lift's own loads, week by week
    if (who === 'round') localStorage.setItem('kt_routine', JSON.stringify(_nextRoundBuild(getCustomRoutine()).routine)), _lsCache = {};
    if (!o || !o.ok) said.push(who + ' refused: ' + JSON.stringify(o).slice(0, 200)); });
  const W = getCustomRoutine().weeks;
  return W.slice(first === undefined ? 4 : first | 0).map((x) => x.push.filter((z) => z.name === name).map((r) => _rowLoadText(r, '0').replace(/ (lb|kg)$/, '')).join('+') || '-').join(' ') + (said.length ? ' | ' + said.join(' | ') : '');
}, [nm, steps, first]);

const ANEW = ['weeks', { 6: 150, 7: 152.5, 8: 155, 9: 157.5, 10: 160, 11: 162.5 }], THREE = ['weeks', { 6: 150, 7: 152.5, 8: 155 }], ALL = (lb) => ['weeks', { 6: 185, 7: 187.5, 8: lb, 9: 192.5, 10: 195, 11: 197.5, 12: 120 }];
const LATER = { 7: 152.5, 8: 155, 9: 157.5, 10: 160, 11: 162.5 }, L = [6, 100, 'alone'], LOW = [['owner', 6, 100, 'on', { climb: 'hold' }]], ON190 = '182.5 190 192.5 195 197.5 200 202.5 122.5';
const UP = [10, 12.5, 15, 17.5, 20, 22.5, 25, 27.5, 30, 32.5, 35, 22.5], ONE = [135, 140, 145, 150, 155, 160, 165, 170, 175, 180, 185, 120], BACK = [['coach', 7, 100], ['coach', 6, 132.5, 'alone'], ['coach', 7, 187.5]], TENTH = { 7: 207.5, 8: 210, 9: 212.5, 10: 215, 11: 217.5 };
const UP2 = [150, 152.5, 122.5, 152.5, 155, 125, 155, 157.5, 127.5, 157.5, 160, 110], TURN = [160, 120, 165, 122.5, 170, 127.5, 175, 130, 180, 135, 185, 110], TURN5 = [160, 120, 165, 125, 170, 127.5, 175, 132.5, 180, 135, 185, 100];   // two up and an easy one; heavy and light by turns
const FLAT2 = [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100], EVEN2 = FLAT2.slice(0, 11).concat(120), BLOCK4 = [150, 155, 160, 165, 155, 162.5, 170, 177.5, 165, 175, 185, 125], EASY4 = [150, 155, 160, 120, 155, 160, 165, 125, 160, 165, 170, 120];
const TURNS = [185, 140, 185, 140, 185, 140, 185, 140, 185, 140, 185, 120], OUT = [200, 150, 200, 150, 200, 200, 150, 200, 150, 200, 150, 130], IB = 'Incline Bench Press', FLIP = (n, lb, back) => [['weeks', { [n]: lb }, '', {}, { [n]: 'DELOAD' }], ['weeks', { [n]: back }, '', {}, { [n]: 'BASE' }]], BLOCK = (lb) => Object.assign({ 6: 205, 7: 207.5, 9: 212.5, 10: 215, 11: 217.5 }, lb ? { 8: lb } : {});
const HAND = [ // name, the lift, what is pressed, weeks 5 to 12
  ['the owner\u2019s, then 190 from now on', B, [['owner', ...L], ['owner', 6, 190, 'on']], ON190],
  ['the same in the web\u2019s sheet', B, [['web', ...L], ['web', 6, 190, 'on']], ON190],
  ['the Coach\u2019s, then his 190 from now on', B, [['coach', ...L], ['coach', 6, 190, 'on']], ON190],
  ['the Coach\u2019s, then the owner\u2019s 190', B, [['coach', ...L], ['owner', 6, 190, 'on']], ON190],
  ['the owner\u2019s, then the Coach sets the weight to 190', B, [['owner', ...L], ['weight', 190]], ON190],
  ['the Coach writes that week anew, then 190', B, [['weeks', { 6: 100 }], ['owner', 6, 190, 'on']], ON190],
  ['two weeks running: 190 from the first on ends both', B, [['owner', ...L], ['owner', 7, 110, 'alone'], ['owner', 6, 190, 'on']], ON190],
  ['two weeks he writes anew', B, [['weeks', { 6: 100, 7: 110 }], ['owner', 6, 190, 'on']], ON190],
  ['typed backwards, the second week first', B, [['coach', 7, 110, 'alone'], ['owner', ...L], ['owner', 6, 190, 'on']], ON190],
  ['one with no weight at all that week', B, [['owner', 6, 0, 'alone'], ['owner', 6, 190, 'on']], ON190],
  // 200 from week 9 on: +7.5 there, and the light week's 185 is still the line's
  ['weeks further on that the owner has raised keep that', B, [['owner', 9, 220, 'on'], ['owner', ...L], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 225 227.5 230 140'],
  ['the weeks after it raised since: its place on the line went up with them', B, [['owner', ...L], ['owner', 7, 200, 'on'], ['owner', 6, 210, 'on']], '182.5 210 212.5 215 217.5 220 222.5 135'],
  // his new block comes in two calls: after the first its weeks look like ones on their own, after the second they are the line
  ['a block written in two calls is a line of its own', B, [['weeks', { 6: 200, 7: 202.5, 8: 205 }], ['weeks', { 9: 207.5, 10: 210, 11: 212.5, 12: 130 }], ['owner', 6, 210, 'on']], '182.5 210 212.5 215 217.5 220 222.5 135'],
  ['and one far lighter', B, [['weeks', { 6: 120, 7: 122.5, 8: 125 }], ['weeks', { 9: 127.5, 10: 130, 11: 132.5, 12: 80 }], ['owner', 6, 130, 'on']], '182.5 130 132.5 135 137.5 140 142.5 85'],
  ['week 8 alone, ahead: it stays as typed', B, [['owner', 8, 100, 'alone'], ['owner', 6, 190, 'on']], '182.5 190 192.5 100 197.5 200 202.5 122.5'],
  ['the line comes down under it: it goes down too', B, [['owner', 8, 150, 'alone'], ['owner', 6, 140, 'on']], '182.5 140 142.5 115 147.5 150 152.5 92.5'],
  ['a heavy one ahead, and the line far down', B, [['owner', 8, 230, 'alone'], ['owner', 6, 100, 'on']], '182.5 100 102.5 125 105 105 107.5 65'],
  ['the +5 leaves the light week and starts at the next', B, [['coach', ...L], ['plus', 185]], '182.5 100 190 192.5 195 197.5 200 122.5 | stands at 187.5, from next week on'],
  // the Coach's next three weeks a little heavier than the rest are no weeks to leave out: the lift stands there
  ['three weeks he wrote a little heavier: the +5 goes on from there', B, [['weeks', { 6: 200, 7: 202.5, 8: 205 }], ['plus', 200]], '182.5 205 207.5 210 197.5 200 202.5 122.5 | stands at 200, from this week on'],
  ['a try at a heavy one, and 5 more: 235 from this week on', B, [['owner', 6, 230, 'alone'], ['plus', 230]], '182.5 235 237.5 242.5 245 247.5 250 152.5 | stands at 230, from this week on'],
  ['240 lifted there and carried on', B, [['owner', 6, 230, 'alone'], ['carry', 240]], '182.5 240 242.5 247.5 250 252.5 255 155 | offered'],
  ['235 on the card there is that week\u2019s', B, [['owner', 6, 230, 'alone'], ['card', 235]], '182.5 235 187.5 190 192.5 195 197.5 120 | Programme updated for this week'],
  ['a week beside the line is no week of its own: 195 on the card goes on', B, [['owner', 6, 190, 'alone'], ['card', 195]], '182.5 195 197.5 200 202.5 205 207.5 125 | Programme updated from this week on \u00b7 keeps the climb'],
  ['10% off is off what the lift stands at', B, [['coach', ...L], ['off', 1]], '182.5 100 170 172.5 175 177.5 180 110 | off 187.5, from next week on'],
  ['three light ones of his before a lower stretch: 10% off that', B, [['owner', 9, 150, 'on'], ['coach', 6, 100, 'alone'], ['coach', 7, 100, 'alone'], ['coach', 8, 100, 'alone'], ['off', 1]], '182.5 100 100 100 135 137.5 140 85 | off 150, from week 9 on'],
  ['120 lifted there is no weight to carry', B, [['coach', ...L], ['carry', 120]], '182.5 100 187.5 190 192.5 195 197.5 120 | not offered'],
  // as one lifted in a deload week: the light week is over, and the next one asks for 187.5
  ['195 is, from the next week on', B, [['coach', ...L], ['carry', 195]], '182.5 100 195 197.5 200 202.5 205 125 | offered: your next working week asks for'],
  ['lifted a week ago, in a light week of the plan', B, [['raw', { 5: 100 }], ['carry', 195, 7]], '100 195 197.5 200 202.5 205 207.5 125 | offered'],
  ['186 is not: the next week asks for more', B, [['coach', ...L], ['carry', 187.5]], '182.5 100 187.5 190 192.5 195 197.5 120 | not offered'],
  ['110 on the open workout\u2019s card, with the programme, is that week\u2019s', B, [['coach', ...L], ['card', 110]], '182.5 110 187.5 190 192.5 195 197.5 120 | Programme updated for this week'],
  ['a swap from that week on', B, [['coach', ...L], ['swap', 6, 'Incline Press', 160]], '- 160 162.5 165 167.5 167.5 170 105'],
  ['a swap with no weight said: the light week stays light', B, [['coach', ...L], ['known', 'Incline Press', 140], ['swapto', 6, 'Incline Press']], '- 75 142.5 145 145 147.5 150 90'],
  // a weight in week 6 alone, and none after it: what is typed for the new one is its first, there and further on, a plate more every second week (spec 175 found it still at 100)
  ['a swap with a weight typed, where only that week has one', B, [['owner', 6, 0, 'on'], ['owner', ...L], ['swapto', 6, 'Incline Press', 'on', { load: '50' }]], '- 50 50 52.5 52.5 55 55 32.5'],
  ['one added on that day beside a light one', F, [['coach', 6, 10, 'alone'], ['name', 'Lateral Raise'], ['known', 'Lateral Raise', 20], ['add', 6]], '- 20 20 20 20 20 20 12.5'],
  ['the last working week, its deload after it', B, [['owner', 11, 100, 'alone'], ['owner', 11, 190, 'on']], '182.5 185 187.5 190 192.5 195 190 115'],
  ['back at its own number it is on the line', B, [['owner', ...L], ['owner', 6, 185, 'alone'], ['owner', 6, 190, 'on']], ON190],
  // a change of more than a quarter goes by its share: 100 where the line had 185
  ['100 from now on, said of a week that has it', B, [['coach', ...L], ['coach', 6, 100, 'on']], '182.5 100 102.5 102.5 105 105 107.5 65'],
  ['and in the sheet, by its one answer turned: the number was typed before', B, [['owner', ...L], ['goes']], '182.5 100 102.5 102.5 105 105 107.5 65 | "only" | 100 lb from week 6 on, up to 107.5 lb by week 11.'],
  ['in the web\u2019s sheet too', B, [['owner', ...L], ['webgoes']], '182.5 100 102.5 102.5 105 105 107.5 65 | only'],
  ['a week like the others is asked as ever, and has nothing to save', B, [['goes']], '182.5 185 187.5 190 192.5 195 197.5 120 | "on" | cannot be saved'],
  ['Reset gives the Coach\u2019s light week back, still that week\u2019s alone', B, [['coach', ...L], ['owner', 6, 150, 'on'], ['reset', 6], ['owner', 6, 190, 'on']], ON190],
  ['the light week sent again as it stands stays one', B, [['weeks', { 6: 100 }], ['weeks', { 6: 100 }, 1], ['owner', 6, 190, 'on']], ON190 + ' | Week 6 already like that: nothing was changed'],
  ['a flat lift climbs from there as it would have', F, [['coach', 6, 10, 'alone'], ['owner', 6, 25, 'on']], '20 25 25 27.5 27.5 30 30 20'],
  ['and with a week of its own ahead', F, [['owner', 8, 10, 'alone'], ['owner', 6, 25, 'on']], '20 25 25 10 27.5 30 30 20'],
  ['one of the owner\u2019s own', 'Lateral Raise', [['add', 6], ['owner', 6, 20, 'on', { climb: 'hold' }], ['owner', 7, 10, 'alone'], ['owner', 7, 25, 'on', { climb: 'hold' }]], '- 20 25 25 25 25 25 15'],
  ['the next round starts without it', B, [['owner', 8, 100, 'alone'], ['round']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['nor with one of a lift in two rows close to each other', B, [['two', 0.97], ['coach', 6, 230, 'alone'], ['round']], '182.5+177.5 185+180 187.5+182.5 190+185 192.5+187.5 195+190 197.5+192.5 120+117.5'],
  // the owner's change from week 8 on made one row of the two there: the second row of weeks 6 and 7 has no week after it to stand by, and goes by the first one
  ['two rows, and one from week 8 on', B, [['two', 0.8], ['owner', 8, 200, 'on'], ['coach', 7, 100, 'alone'], ['coach', ...L], ['coach', 6, 190, 'on']], '182.5+145 190+152.5 192.5+155 205/205/205/165/165 207.5/207.5/207.5/170/170 210/210/210/170/170 212.5/212.5/212.5/172.5/172.5 127.5/127.5/127.5/102.5/102.5'],
  // the owner's line from week 6 on, 20 under the Coach's; week 8 alone is the Coach's own then, and says nothing of week 7
  ['his light week in the owner\u2019s line is not his line', B, [['owner', 6, 165, 'on'], ['coach', 8, 100, 'alone'], ['owner', 7, 170, 'on']], '182.5 165 170 100 175 177.5 180 110'],
  // week 8 stays the owner's 210; the Coach has a heavy one there now, on his own line, and that line is not the owner's
  ['his heavy week under the owner\u2019s line', F, [['owner', 6, 30, 'on', { climb: 'hold' }], ['weeks', { 8: 28 }], ['owner', 7, 10, 'alone'], ['coach', 7, 35, 'on']], '20 30 35 35 35 35 35 22.5'],
  // 130 where 185 stood: week 8 would be the heavier one of the two at 135, so it comes down by its share, and its second row with it (it had stayed at 120, over the 95)
  ['two rows: a light week comes down as one', B, [['two', 0.9], ['coach', 8, 135, 'alone'], ['coach', 6, 130, 'on']], '182.5+165 130+117.5 132.5+120 95+85 135+120 137.5+122.5 140+125 85+75'],
  // 100 for 80 is a quarter more, 20 lb in every week. The second row's 75 comes to 95 on its plates, 27 per cent: by its share it went past the first one (142.5 beside 140, 155 beside 150)
  ['two rows, a quarter more: the second goes the way of the first', B, [['raw', { 1: 30, 2: 40, 3: 50, 4: 40, 5: 70, 6: 80, 7: 90, 8: 100, 9: 110, 10: 120, 11: 130, 12: 75 }], ['two', 0.94], ['coach', 6, 100, 'on']], '70+65 100+95 110+105 120+115 130+122.5 140+132.5 150+142.5 87.5+82.5'],
  // the owner's one week makes the two rows of week 7 one: the second row of week 6 stands beside the first as before, not beside week 8's
  ['two rows, and one in the week after', B, [['two', 0.8], ['coach', ...L], ['owner', 7, 110, 'alone'], ['coach', 6, 190, 'on']], '182.5+145 190+152.5 192.5/192.5/192.5/155/155 195+157.5 197.5+160 200+160 202.5+162.5 122.5+97.5'],
  // the owner's one week makes the two rows of week 6 one, and the week after, of its own on the same side, goes back on the line with both of its rows
  ['two rows, and the one behind it on the same side', B, [['two', 0.8], ['owner', 6, 230, 'alone'], ['coach', 7, 235, 'alone'], ['coach', 6, 205, 'on']], '182.5+145 205/205/205/162.5/162.5 207.5+165 210+167.5 212.5+170 215+170 217.5+172.5 132.5+105'],
  // in a week with a number of its own the heaviest row says whether they come down with the line, and by how much: 150 is over the new 147.5, the other's 120 is on its 120
  ['two rows, week 9 at 150, and 140 from this week on, which is one row by the owner\u2019s own number for it', B, [['two', 0.8], ['owner', 6, 205, 'alone'], ['coach', 9, 150, 'alone'], ['coach', 6, 140, 'on']], '182.5+145 140/140/140/110/110 142.5+115 145+117.5 115+92.5 150+120 152.5+122.5 92.5+72.5'],
  // the same where a mistake is put right: 172.5 is more than a tenth under its line, the other's 140 just within it
  ['two rows, week 9 at 172.5, 230 from this week on, and a mistake put right', B, [['two', 0.8], ['coach', 9, 172.5, 'alone'], ['coach', 6, 230, 'on'], ['coach', 6, 300, 'on'], ['coach', 6, 230, 'on']], '182.5+145 230+182.5 232.5+185 235+187.5 172.5+140 240+190 242.5+192.5 147.5+115'],
  // a deload behind a week that the owner's own number has made one row: its lighter row goes as the heavier one does, not by the last week that has two
  ['two rows, 260 from week 11 on, the owner\u2019s 300 for that week, and 225 from this week on', B, [['two', 0.8], ['coach', 11, 260, 'on'], ['owner', 11, 300, 'alone'], ['coach', 6, 225, 'on']], '182.5+145 225+180 227.5+182.5 230+185 232.5+187.5 235+187.5 300/300/300/240/240 182.5+145'],
  // on light loads the plates had put the back-off sets of week 8 at 12.5, over the 10 of the first ones
  ['two rows, a light lift far down: the lighter one never comes out over the heavier', B, [['raw', { 1: 30, 2: 32.5, 3: 35, 4: 37.5, 5: 40, 6: 42.5, 7: 45, 8: 47.5, 9: 50, 10: 52.5, 11: 55, 12: 35 }], ['two', 0.9], ['coach', 6, 10, 'on']], '40+35 10+10 10+10 10+10 12.5+12.5 12.5+12.5 12.5+12.5 7.5+7.5'],
  // 215 for week 8 stays as given where the line comes up to it, and is no measure for it when he says it once more
  ['the Coach\u2019s 215 for week 8, 210 from this week on, his 215 once more for that week alone, and 150 from this week on', B, [['coach', 8, 215, 'alone'], ['owner', 6, 210, 'on'], ['coach', 8, 215, 'alone'], ['owner', 6, 150, 'on']], '182.5 150 152.5 175 157.5 160 162.5 97.5 | coach refused: {"ok":false,"error":"Bench Press on Push is like that already. Nothing was changed."}'],
  // A working weight starts in the first working week. A deload before that one stays as it is, also with a number of its own; one behind a light week that was passed over keeps its share, as it does without that week's number
  ['a deload this week, 90 in it by the owner, and the +5', B, [['dl', 6, 110], ['owner', 6, 90, 'alone'], ['plus', 187.5]], '182.5 90 192.5 195 197.5 200 202.5 122.5 | stands at 187.5, from next week on'],
  ['a light week of the owner\u2019s and a deload right after it: the +5', B, [['dl', 7, 110], ['owner', 6, 100, 'alone'], ['plus', 190]], '182.5 100 112.5 195 197.5 200 202.5 122.5 | stands at 190, from week 8 on'],
  ['the same: 10% off', B, [['dl', 7, 110], ['owner', 6, 100, 'alone'], ['off', 1]], '182.5 100 97.5 170 172.5 175 177.5 107.5 | off 190, from week 8 on'],
  // In two rows this week, which the Coach's 100 leaves two, and one from the next on: the second row's line goes along as well, 147.5 x 190 / 185. (His 190 from this week on puts both on their lines)
  ['a light week in two rows, one from the next on: the +5, and then this week on its line', B, [['two', 0.8], ['owner', 7, 190, 'on'], ['coach', 6, 100, 'alone'], ['plus', 190], ['coach', 6, 190, 'on']], '182.5+145 190+152.5 195/195/195/157.5/157.5 197.5/197.5/197.5/160/160 200/200/200/162.5/162.5 202.5/202.5/202.5/162.5/162.5 205/205/205/165/165 125/125/125/97.5/97.5 | stands at 190, from next week on'],
  // The line's own number said once more over a week of its own changes nothing but that week: what was said before is remembered as it is without them
  ...[[], [['owner', 6, 120, 'alone'], ['coach', 6, 150, 'on']]].map((two) => ['the Coach\u2019s 150 from this week on, 170 from the next, ' + (two.length ? 'the owner\u2019s 120 for this one and his 150 once more, ' : '') + 'and 200 from this week on', B, [['coach', 6, 150, 'on'], ['coach', 7, 170, 'on'], ...two, ['coach', 6, 200, 'on']], '182.5 200 202.5 205 207.5 210 212.5 130']),
  // A lift the owner holds at 150 stays held under the Coach's number, as it climbs on where they let it climb (below). Another number of the owner's own asks them again
  ['150 held from this week on by the owner, and then the Coach\u2019s 155: held', B, [['owner', 6, 150, 'on', { climb: 'hold' }], ['coach', 6, 155, 'on']], '182.5 155 155 155 155 155 155 95'],
  ['and his 160 after that', B, [['owner', 6, 150, 'on', { climb: 'hold' }], ['coach', 6, 155, 'on'], ['coach', 6, 160, 'on']], '182.5 160 160 160 160 160 160 97.5'],
  ['150 held from this week on by the owner, and then their 155, not held: the plan\u2019s own climb', B, [['owner', 6, 150, 'on', { climb: 'hold' }], ['owner', 6, 155, 'on']], '182.5 155 157.5 160 162.5 165 167.5 102.5'],
  // Said again with its repetitions, a number for one week is no new one either: 15 of a deload's 12.5 stays that share of it
  ['the owner\u2019s 15 for 3 in the deload, 10 from this week on, the same 10 for 3 there once more by the Coach, and 30 from this week on', F, [['owner', 12, 15, 'alone', { count: '3' }], ['owner', 6, 10, 'on', { climb: 'hold' }], ['coach', 12, 10, 'alone', { reps: 3 }], ['owner', 6, 30, 'on', { climb: 'hold' }]], '20 30 30 30 30 30 30 25'],
  // A number that took the lift down is not taken back by one that takes it up, nor the other way round: in heavy and light weeks by turns 150 is less for the one and more for the other
  ['heavy and light by turns: the heavy weeks down to 150 from the next on, then 150 for this light one on', B, [['climb', TURNS], ['owner', 7, 150, 'on'], ['owner', 6, 150, 'on']], '185 150 160 115 160 115 160 105'],
  ['and 147.5 for it', B, [['climb', TURNS], ['owner', 7, 150, 'on'], ['owner', 6, 147.5, 'on']], '185 147.5 157.5 112.5 157.5 112.5 157.5 102.5'],
  ['the light weeks up to 170 from the next on, then 170 for this heavy one on', B, [['climb', [140].concat(TURNS.slice(0, 10), 120)], ['owner', 7, 170, 'on'], ['owner', 6, 170, 'on']], '140 170 155 170 155 170 155 132.5'],
  // A flat lift climbs from the owner's number on. The Coach's from the same week, or from the one before it, takes the place of the number, not of that
  ['a flat lift, the owner\u2019s 25 and then the Coach\u2019s 30 from this week on: it climbs on', F, [['owner', 6, 25, 'on'], ['coach', 6, 30, 'on']], '20 30 30 32.5 32.5 35 35 22.5'],
  ['and his 27.5 after that', F, [['owner', 6, 25, 'on'], ['coach', 6, 30, 'on'], ['coach', 6, 27.5, 'on']], '20 27.5 27.5 30 30 32.5 32.5 20'],
  ['the owner\u2019s 25 from next week on, the Coach\u2019s from this one', F, [['owner', 7, 25, 'on'], ['coach', 6, 25, 'on']], '20 25 25 27.5 27.5 30 30 20'],
  ['the owner\u2019s 25, held, and then the Coach\u2019s 30: held', F, [['owner', 6, 25, 'on', { climb: 'hold' }], ['coach', 6, 30, 'on']], '20 30 30 30 30 30 30 20'],
  // The sheet asks "Let it climb" or "Keep it there" only where the lift is at one weight from that week on. Where it did not ask, a lift that is held stays held: 25 from next week on, kept there, and then 30 from this one climbed again.
  ['the owner\u2019s 25 from next week on, held, and then their 30 from this one: held', F, [['owner', 7, 25, 'on', { climb: 'hold' }], ['owner', 6, 30, 'on']], '20 30 30 30 30 30 30 20'],
  ['and 25 from this one, the same number', F, [['owner', 7, 25, 'on', { climb: 'hold' }], ['owner', 6, 25, 'on']], '20 25 25 25 25 25 25 15'],
  ['and 35 after it, not held: asked, it climbs', F, [['owner', 7, 25, 'on', { climb: 'hold' }], ['owner', 6, 30, 'on'], ['owner', 6, 35, 'on']], '20 35 35 37.5 37.5 40 40 25'],
  ['and the 20 there was: the 25 from next week on again, held', F, [['owner', 7, 25, 'on', { climb: 'hold' }], ['owner', 6, 30, 'on'], ['owner', 6, 20, 'on']], '20 20 25 25 25 25 25 15'],
  ['the Coach\u2019s 30 from this week on after it: held', F, [['owner', 7, 25, 'on', { climb: 'hold' }], ['coach', 6, 30, 'on']], '20 30 30 30 30 30 30 20'],
  ['not held, it climbs on with the 30', F, [['owner', 7, 25, 'on'], ['owner', 6, 30, 'on']], '20 30 30 32.5 32.5 35 35 22.5'],
  // ── a deload with a number of its own ── it is no measure for the others either, and keeps its share of what it would have
  ['the owner\u2019s 100 for the deload, then 200 from this week on', B, [['owner', 12, 100, 'alone'], ['owner', 6, 200, 'on']], '182.5 200 202.5 205 207.5 210 212.5 107.5'],
  ['110 for the deload of this week, and another exercise in its place at 60: half of the 120 it is by the plan', B, [['dl', 6, 120], ['owner', 6, 110, 'alone'], ['swapto', 6, 'Incline Press', 'on', { load: '60' }]], '- 60 95 95 97.5 97.5 100 60'],
  ['100 for the deload, and he sends that week as it stands: the next round has the plan\u2019s again', B, [['coach', 12, 100, 'alone'], ['weeks', { 12: 100 }], ['round']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  // the plan is light in weeks 6 and 7, and week 8, where it is back at its level, is one row there by the owner's own number for it: what holds for the heaviest row holds for the other
  ['two rows, 190 in a lighter stretch, and the week it ends has a number of the owner\u2019s', B, [['raw', { 6: 100, 7: 100 }], ['two', 0.8], ['owner', 8, 150, 'alone'], ['coach', 6, 190, 'on']], '182.5+145 190+152.5 190+152.5 150/150/150/120/120 192.5+155 195+155 197.5+157.5 120+95'],
  // A light week nobody has set for itself is the plan's (raw): it goes along with the others as any week does, and no +5 is offered in it. What is typed in it for all weeks takes none of the others over
  // the level the plan has after it, or over the number typed: 190 typed over a 100 is no 357.5 for the next week's 187.5.
  ['a light week of the plan: no +5 in it', B, [['raw', { 6: 100 }], ['plus', 185]], '182.5 100 187.5 190 192.5 195 197.5 120 | stands at 100, no offer'],
  ['one of the owner\u2019s from before the note was kept is a week of the plan', B, [['owner', 6, 160, 'alone'], ['unmark'], ['owner', 6, 190, 'on']], '182.5 190 190 192.5 195 197.5 200 122.5'],
  // down to 130 and up again: the 130 leaves nothing behind
  ['130 from now on, 185 again, and then 195 from week 8 on', B, [['owner', 6, 130, 'on'], ['owner', 6, 185, 'on'], ['owner', 8, 195, 'on']], '182.5 185 187.5 195 197.5 200 202.5 122.5'],
  ['a lower one before one he makes light is what it is', B, [['raw', { 7: 155, 8: 180 }], ['coach', 8, 90, 'alone'], ['owner', 7, 170, 'on']], '182.5 185 170 90 207.5 210 212.5 130'],
  ['two light ones, the second not as light, in a flat lift: none over the 25 typed', F, [['raw', { 7: 7.5, 8: 12.5 }], ['owner', 7, 25, 'on']], '20 20 25 25 25 25 25 15'],
  // 25 from week 7 on, then 17.5 from week 8 on, which climbs back to the Coach's own 20 by week 9: with week 8 a light one only that 20 is left to be seen, and the 25 is the owner's line all the same
  ['a line of the owner\u2019s that comes back to the Coach\u2019s', F, [['owner', 7, 25, 'on'], ['owner', 8, 17.5, 'on'], ['coach', 8, 10, 'alone'], ['owner', 7, 10, 'alone'], ['owner', 7, 30, 'on']], '20 20 30 22.5 25 25 25 15'],
  // 200, then 120 and 122.5, then 170 and up: a line of the owner's, and 5 more for all of it
  ['a low stretch of the owner\u2019s line after a week of its own', B, [['owner', 6, 200, 'on'], ['owner', 7, 120, 'on'], ['owner', 9, 170, 'on'], ['owner', 6, 230, 'alone'], ['owner', 6, 205, 'on']], '182.5 205 125 127.5 175 177.5 177.5 110'],
  ['one he makes light before one the plan has light: that one goes along by 5', B, [['raw', { 7: 100 }], ['coach', 6, 120, 'alone'], ['owner', 6, 190, 'on']], '182.5 190 105 195 197.5 200 202.5 122.5'],
  ['two light ones and a third he makes one', B, [['raw', { 6: 120, 7: 120 }], ['coach', 8, 100, 'alone'], ['owner', 6, 190, 'on']], '182.5 190 190 100 192.5 195 197.5 120'],
  ['two of them: 190 from the first on', B, [['raw', { 6: 100, 7: 110 }], ['owner', 6, 190, 'on']], '182.5 190 190 190 192.5 195 197.5 120'],
  ['one of a light lift that climbs fast', B, [['raw', { 1: 40, 2: 45, 3: 50, 4: 55, 5: 60, 6: 35, 7: 70, 8: 75, 9: 80, 10: 85, 11: 90, 12: 50 }], ['owner', 6, 70, 'on']], '60 70 70 75 80 85 90 50'],
  ['two of them, one far lighter', B, [['raw', { 6: 80, 7: 125 }], ['owner', 6, 190, 'on']], '182.5 190 190 190 192.5 195 197.5 120'],
  // 15 more from this week on, also in the light week after it
  ['one to come in two rows, and the +5', B, [['raw', { 7: 110 }], ['two', 0.8], ['plus', 195]], '182.5+145 200+160 125+100 205+165 207.5+167.5 210+167.5 212.5+170 130+102.5 | stands at 185, from this week on'],
  ['the Coach makes it 110', B, [['raw', { 6: 100 }], ['coach', 6, 110, 'on']], '182.5 110 197.5 200 202.5 205 207.5 125'],
  ['the Coach makes it 110, in two rows', B, [['raw', { 6: 100 }], ['two', 0.8], ['coach', 6, 110, 'on']], '182.5+145 110+87.5 197.5+157.5 200+160 202.5+162.5 205+162.5 207.5+165 125+100'],
  ['the Coach makes it 157.5: the others stay', B, [['raw', { 6: 100 }], ['coach', 6, 157.5, 'on']], '182.5 157.5 187.5 190 192.5 195 197.5 120'],
  ['one week of it alone, and then on', B, [['raw', { 6: 100 }], ['coach', 6, 110, 'alone'], ['coach', 6, 190, 'on']], '182.5 190 190 192.5 195 197.5 200 122.5'],
  ['the sheet there: from this week on, and nothing to save', B, [['raw', { 6: 100 }], ['goes']], '182.5 100 187.5 190 192.5 195 197.5 120 | "on" | cannot be saved'],
  ['the Coach cannot say so by himself', B, [['weeks', { 6: 185 }, 0, { alone: [0.5, 5] }], ['owner', 6, 190, 'on']], ON190],
  // the owner's 200 and 300 stood round week 7, which had the Coach's 187.5 for itself: with his weeks back round it, it is on the line
  ['the Coach\u2019s number for one week alone among the owner\u2019s, then Reset', B, [['owner', 6, 200, 'on'], ['owner', 8, 300, 'on'], ['owner', 7, 187.5, 'alone'], ['reset', 6], ['owner', 7, 200, 'on']], '182.5 185 200 202.5 205 207.5 210 127.5'],
  ['then his version of it back', B, [['owner', 6, 200, 'on'], ['owner', 8, 300, 'on'], ['owner', 7, 187.5, 'alone'], ['his', 6], ['owner', 7, 200, 'on']], '182.5 185 200 202.5 205 207.5 210 127.5'],
  ['or he writes that week anew in between, with the same number', B, [['owner', 6, 200, 'on'], ['owner', 8, 300, 'on'], ['owner', 7, 187.5, 'alone'], ['weeks', { 7: 187.5 }], ['reset', 6], ['owner', 7, 200, 'on']], '182.5 185 200 202.5 205 207.5 210 127.5'],
  ['his one week, typed for the weeks after it as well, then Reset: it is that week\u2019s alone again', B, [['coach', 7, 150, 'alone'], ['owner', 7, 190, 'on'], ['owner', 7, 150, 'on'], ['reset', 7], ['owner', 7, 190, 'on']], '182.5 185 190 192.5 195 197.5 200 122.5'],
  ['his light week for a lift the owner had swapped in that week, given back', B, [['swapto', 6, 'Dumbbell Press', 'only'], ['weeks', { 6: 160 }], ['reset', 6], ['owner', 6, 190, 'on']], ON190],
  ['two light weeks of a small lift: the second goes along, the others are none over 25', F, [['raw', { 6: 12.5, 7: 7.5 }], ['coach', 6, 25, 'on']], '20 25 15 25 25 25 25 15'],
  // Weeks the Coach writes for themselves (6 and 7) before a light week of the plan (8): what is typed is measured by their place on the line, 185, and the light one goes along.
  ['his light week behind two he writes anew: 160 from now on', B, [['raw', { 8: 100 }], ['weeks', { 6: 150, 7: 152.5 }], ['owner', 6, 160, 'on']], '182.5 160 162.5 75 167.5 170 172.5 105'],
  ['the same, 200 in the first week after them', B, [['raw', { 8: 100 }], ['weeks', { 6: 150, 7: 152.5 }], ['owner', 9, 200, 'on']], '182.5 150 152.5 100 200 202.5 205 125'],
  ['three he writes anew are his line, and a light week of the plan right behind them: 10 less for all', B, [['raw', { 10: 105 }], ['weeks', { 7: 165, 8: 165, 9: 165 }], ['owner', 7, 155, 'on']], '182.5 185 155 155 155 95 187.5 115'],
  ['the same, and then 187.5: what follows them stays at its 197.5', B, [['raw', { 10: 105 }], ['weeks', { 7: 165, 8: 165, 9: 165 }], ['owner', 7, 155, 'on'], ['owner', 7, 187.5, 'on']], '182.5 185 187.5 187.5 187.5 127.5 197.5 120'],
  ['with one ordinary week between, and 115 in his three from now on', B, [['raw', { 10: 105 }], ['weeks', { 6: 100, 7: 100, 8: 100 }], ['owner', 6, 115, 'on']], '182.5 115 115 115 207.5 120 212.5 130'],
  ['two of his at 220 before a light week of the plan, the week after it said', B, [['raw', { 8: 100 }], ['weeks', { 6: 220, 7: 222.5 }], ['owner', 9, 200, 'on']], '182.5 220 222.5 100 200 202.5 205 125'],
  // within a quarter it goes pound for pound, as every other week; beyond that by the share
  ['a light week of the plan, and 150 from now on', B, [['raw', { 8: 100 }], ['owner', 6, 150, 'on']], '182.5 150 152.5 65 157.5 160 162.5 97.5'],
  ['the same, down by more than a quarter', B, [['raw', { 8: 100 }], ['owner', 6, 135, 'on']], '182.5 135 137.5 72.5 140 142.5 145 87.5'],
  ['light until week 9, then the Coach\u2019s again: the +5', B, [...LOW, ['reset', 10], ['now', 7], ['plus', 100]], '182.5 100 105 105 105 200 202.5 122.5 | stands at 100, from this week on'],
  ['the same with a deload in it', B, [['dl', 8, 130], ...LOW, ['reset', 10], ['now', 7], ['plus', 100]], '182.5 100 105 72.5 105 200 202.5 122.5 | stands at 100, from this week on'],
  ['the 10% off there', B, [...LOW, ['reset', 10], ['off']], '182.5 90 90 90 90 185 187.5 115 | off 100'],
  ['110 lifted there', B, [...LOW, ['reset', 10], ['carry', 110]], '182.5 110 110 110 110 205 207.5 125 | offered'],
  // 105 there: the light weeks go up by 5, their deload by its share, and so do the Coach's from week 9 on
  ['105 from now on there, and its deload', B, [['dl', 8, 130], ...LOW, ['reset', 9], ['owner', 6, 105, 'on']], '182.5 105 105 72.5 197.5 200 202.5 122.5'],
  ['light for week 7 and the deload after it', B, [['dl', 8, 130], ['owner', 7, 100, 'on'], ['reset', 9], ['owner', 7, 110, 'on']], '182.5 185 110 77.5 202.5 205 207.5 125'],
  ['another exercise in its place there', B, [['dl', 8, 130], ...LOW, ['reset', 9], ['swap', 6, 'Incline Press', 105]], '- 105 105 72.5 202.5 205 207.5 125'],
  ['light for two weeks, back on the plan\u2019s own numbers, then 105', B, [...LOW, ['owner', 8, 190, 'on'], ['owner', 6, 105, 'on']], '182.5 105 105 195 195 197.5 197.5 117.5'],
  // a step the owner makes right after a week of its own, and takes back: that week's place is the one on the line there is now, not the share it was of the 100
  ['100 from next week on, taken back: the +5', B, [['owner', 7, 100, 'on', { climb: 'hold' }], ['owner', 6, 150, 'alone'], ['reset', 7], ['plus', 185]], '182.5 150 190 192.5 195 197.5 200 122.5 | stands at 187.5, from next week on'],
  ['and 190 from now on', B, [['owner', 7, 100, 'on', { climb: 'hold' }], ['owner', 6, 150, 'alone'], ['reset', 7], ['owner', 6, 190, 'on']], ON190],
  ['250 from next week on, taken back', B, [['owner', 7, 250, 'on'], ['owner', 6, 150, 'alone'], ['reset', 7], ['owner', 6, 190, 'on']], ON190],
  ['100 from next week on, held, then 190, held, then 200 from this one', B, [['owner', 7, 100, 'on', { climb: 'hold' }], ['owner', 6, 150, 'alone'], ['owner', 7, 190, 'on', { climb: 'hold' }], ['owner', 6, 200, 'on']], '182.5 200 200 200 200 200 200 122.5'],   // 190 ends the 100, and 200 the 190, and it is held as that was
  ['100 from next week on, and it stands: 5 more there too, as without the 150', B, [['owner', 7, 100, 'on', { climb: 'hold' }], ['owner', 6, 150, 'alone'], ['owner', 6, 190, 'on']], '182.5 190 105 105 105 105 105 62.5'],
  // the working week it stood beside has another exercise now, and only the deload is left: by the Coach's own numbers for the two weeks
  ['its next working week has another exercise by now', B, [['dl', 8, 130], ['owner', 7, 195, 'alone'], ['swapto', 9, 'Overhead Press', 'on', { load: '60' }], ['name', 'Bench Press'], ['owner', 7, 200, 'on']], '182.5 185 200 137.5 - - - -'],
  // What is typed from this week on takes back the number typed before it, and goes no higher in the weeks after than the plan has it there
  ['light for four weeks, 200 planned after them, and 185 from now on', B, [...LOW, ['owner', 10, 200, 'on', { climb: 'hold' }], ['owner', 6, 185, 'on']], '182.5 185 185 185 185 200 200 120'],
  // The owner has moved the line under a week the Coach names by itself: his number is that week's, the line stays the owner's, and his own comes back with Reset.
  ['200 from now on, the Coach\u2019s 100 for week 9, Reset, and 195 from week 9 on', B, [['owner', 6, 200, 'on'], ['coach', 9, 100, 'alone'], ['reset', 6], ['owner', 9, 195, 'on']], '182.5 185 187.5 190 195 197.5 200 122.5'],
  ['his week 9 at 100, 200 from now on, his week 9 again at 120, and 210 from there on', B, [['weeks', { 9: 100 }], ['owner', 6, 200, 'on'], ['weeks', { 9: 120 }], ['owner', 9, 210, 'on']], '182.5 200 202.5 205 210 212.5 215 132.5'],
  ['the same, but Reset and 195 from there on', B, [['weeks', { 9: 100 }], ['owner', 6, 200, 'on'], ['weeks', { 9: 120 }], ['reset', 6], ['owner', 9, 195, 'on']], '182.5 185 187.5 190 195 197.5 200 122.5'],
  ['his week 9 at 100, 200 from now on, and then a line of his: the owner\u2019s stands in every week', B, [['weeks', { 9: 100 }], ['owner', 6, 200, 'on'], ANEW], '182.5 200 202.5 205 207.5 210 212.5 130'],
  ['and Reset brings his', B, [['weeks', { 9: 100 }], ['owner', 6, 200, 'on'], ANEW, ['reset', 6]], '182.5 150 152.5 155 157.5 160 162.5 120'],
  ['his 205 for this week, said by the owner from this week on, his 215 for this week, and 210 from this week on', B, [['weeks', { 6: 205 }], ['owner', 6, 205, 'on'], ['weeks', { 6: 215 }], ['coach', 6, 210, 'on']], '182.5 210 212.5 215 217.5 220 222.5 135'],
  ['the same, but Reset and 195 from this week on', B, [['weeks', { 6: 205 }], ['owner', 6, 205, 'on'], ['weeks', { 6: 215 }], ['reset', 6], ['owner', 6, 195, 'on']], '182.5 195 197.5 200 202.5 205 207.5 125'],
  // A number typed by mistake takes the place of one said from a later week on. Put right, it gives that one back; another number is a new one, and takes the place of both.
  ['200 from next week on, 210 from this one by mistake, and 185 again: the 200 stands as before', B, [['owner', 7, 200, 'on'], ['owner', 6, 210, 'on'], ['owner', 6, 185, 'on']], '182.5 185 200 202.5 205 207.5 210 127.5'],
  ['the same after two mistakes', B, [['owner', 7, 200, 'on'], ['owner', 6, 210, 'on'], ['owner', 6, 220, 'on'], ['owner', 6, 185, 'on']], '182.5 185 200 202.5 205 207.5 210 127.5'],
  ['the same with the repetitions wrong as well', B, [['owner', 7, 200, 'on'], ['owner', 6, 210, 'on', { count: '8' }], ['owner', 6, 185, 'on', { count: '5' }]], '182.5 185 200 202.5 205 207.5 210 127.5'],
  ['150 from now on, 200 from next week on, 205 from now on by mistake, and 150 again', B, [['owner', 6, 150, 'on'], ['owner', 7, 200, 'on'], ['owner', 6, 205, 'on'], ['owner', 6, 150, 'on']], '182.5 150 200 202.5 207.5 210 212.5 127.5'],
  ['200 from next week on, 210 by mistake, 185 again, and then 187.5 from next week on: as the plan was', B, [['owner', 7, 200, 'on'], ['owner', 6, 210, 'on'], ['owner', 6, 185, 'on'], ['owner', 7, 187.5, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['200 from next week on, 195 from this one, and then 150: a new number takes the place of both', B, [['owner', 7, 200, 'on'], ['owner', 6, 195, 'on'], ['owner', 6, 150, 'on']], '182.5 150 152.5 155 157.5 160 162.5 97.5'],
  ['a flat lift the owner has made climb, a mistake of the Coach\u2019s, and his own number for the one before it: it climbs as it did', F, [['owner', 6, 30, 'on'], ['coach', 6, 300, 'on'], ['coach', 6, 30, 'on']], '20 30 30 32.5 32.5 35 35 22.5'],
  ['the same after two of them', F, [['owner', 6, 30, 'on'], ['coach', 6, 300, 'on'], ['coach', 6, 200, 'on'], ['coach', 6, 30, 'on']], '20 30 30 32.5 32.5 35 35 22.5'],
  // 200 from this week on moves the 230 said from next week on, and is taken back in the end: then the 230 is known again, though a mistake had stood in its place
  ['230 from next week on, 200 from this one, a mistake for next week put right, and then 225 from this one', B, [['owner', 7, 230, 'on'], ['coach', 6, 200, 'on'], ['coach', 7, 300, 'on'], ['coach', 7, 245, 'on'], ['owner', 6, 225, 'on']], '182.5 225 227.5 230 232.5 235 237.5 145'],
  // one row with a load for each set, back from 45 on its line: the sets below the heaviest are two plates off by then, and the 205 from week 8 on is known all the same
  ['two rows, 205 from week 8 on, 100 for next week and 45 for that one, and then 205 from next week on', B, [['two', 0.8], ['owner', 8, 205, 'on'], ['owner', 7, 100, 'alone'], ['owner', 8, 45, 'alone'], ['owner', 7, 205, 'on']], '182.5+145 185+147.5 205/205/205/165/165 207.5/207.5/207.5/170/170 210/210/210/172.5/172.5 212.5/212.5/212.5/172.5/172.5 215/215/215/175/175 130/130/130/102.5/102.5'],
  // a lighter set changed by itself in the workout is a change of another kind: the next number starts from it
  ['two rows, 205 from this week on, the second at 170 in the workout, and then 210', B, [['two', 0.8], ['owner', 6, 205, 'on'], ['card', 170, 3], ['owner', 6, 210, 'on']], '182.5+145 210/210/210/175/175 212.5/212.5/212.5/182.5/182.5 215/215/215/185/185 217.5/217.5/217.5/187.5/187.5 220/220/220/187.5/187.5 222.5/222.5/222.5/190/190 135/135/135/112.5/112.5 | Programme updated from this week on \u00b7 keeps the climb'],
  // his number for next week is a plate over the line in the one row alone. With 80 taken back it goes up with its line before anything else is asked of that week: else the other row were the heaviest there
  ['two rows, 80 from this week on, 82.5 for the heavier one next week, and then 205 from this week on', B, [['two', 0.465], ['coach', 6, 80, 'on'], ['weeks', { 7: [82.5, 37.5] }], ['coach', 6, 205, 'on']], '182.5+85 205+95 215+97.5 210+97.5 212.5+100 215+100 217.5+102.5 132.5+60'],
  ['a line of the Coach\u2019s, a mistake on it put right, and then his week right before it: it is on that line', B, [['weeks', { 7: 150, 8: 152.5, 9: 155, 10: 157.5, 11: 160 }], ['owner', 7, 300, 'on'], ['owner', 7, 150, 'on'], ['weeks', { 6: 147.5 }], ['owner', 6, 160, 'on']], '182.5 160 162.5 165 167.5 170 172.5 130'],
  ['300 by mistake, 200 from week 10 on, both held, and then 200 from now on: both are taken back, and it is held', B, [['owner', 6, 300, 'on', { climb: 'hold' }], ['owner', 10, 200, 'on', { climb: 'hold' }], ['owner', 6, 200, 'on']], '182.5 200 200 200 200 200 200 122.5'],
  ['the same, not held', B, [['owner', 6, 300, 'on'], ['owner', 10, 200, 'on'], ['owner', 6, 200, 'on']], '182.5 200 202.5 205 207.5 210 212.5 130'],
  // the same number typed a second time, now from this week on, takes back the first: 20 more for all, not 40
  ['202.5 from next week on, then from this one on', B, [['weeks', { 6: 180, 7: 182.5, 8: 182.5, 9: 182.5, 10: 182.5, 11: 182.5, 12: 115 }], ['owner', 7, 202.5, 'on'], ['owner', 6, 202.5, 'on']], '182.5 202.5 205 205 205 205 205 130'],
  // Load and repetitions together: 8 where 5 stood. A deload keeps its 5, and its load goes by what 8 repetitions make of a load (38/35), or with the working weeks where these are held at the plan's level
  ['185 for 8 from now on, 200 planned after them', B, [...LOW, ['owner', 10, 200, 'on', { climb: 'hold' }], ['owner', 6, 185, 'on', { count: '8' }]], '182.5 185 185 185 185 200 200 120'],
  ['where those have 3 repetitions, which they keep', B, [...LOW, ['owner', 10, 200, 'on', { climb: 'hold', count: '3' }], ['owner', 6, 185, 'on', { count: '8' }]], '182.5 185 185 185 185 212.5 212.5 127.5'],
  ['110 for 8 in a light stretch with a deload in it', B, [['dl', 8, 130], ...LOW, ['reset', 9], ['owner', 6, 110, 'on', { count: '8' }]], '182.5 110 110 82.5 202.5 205 207.5 142.5'],
  // the weeks after it have 6 by the time the load is carried: none comes to more than the 22.5
  ['22.5 for 6 from a light week of the plan', F, [['raw', { 8: 12.5 }], ['owner', 8, 22.5, 'on', { count: '6', climb: 'hold' }]], '20 20 20 22.5 22.5 22.5 22.5 15'],
  ['and the Coach says it', F, [['raw', { 8: 12.5 }], ['coach', 8, 22.5, 'on', { reps: 6 }]], '20 20 20 22.5 22.5 22.5 22.5 15'],
  ['22.5 for 6 from a light week right before a deload', F, [['dl', 9, 12.5], ['raw', { 8: 7.5 }], ['owner', 8, 22.5, 'on', { count: '6', climb: 'hold' }]], '20 20 20 22.5 15 22.5 22.5 15'],
  // 190 is taken back by the 195: measured by the 100 it would be 375 for week 9
  ['a light week of the plan at 190 from there on, and then at 195', B, [['raw', { 8: 100 }], ['owner', 8, 190, 'on'], ['owner', 8, 195, 'on']], '182.5 185 187.5 195 195 197.5 200 122.5'],
  ['and on the open workout\u2019s card', B, [['raw', { 6: 100 }], ['owner', 6, 185, 'on'], ['card', 195]], '182.5 195 195 197.5 200 202.5 205 125 | Programme updated from this week on \u00b7 keeps the climb'],
  ['with a deload right after it', F, [['dl', 9, 12.5], ['raw', { 8: 12.5 }], ['owner', 8, 20, 'on', { climb: 'hold' }], ['owner', 8, 22.5, 'on', { climb: 'hold' }]], '20 20 20 22.5 15 22.5 22.5 15'],
  // with week 6 a week of its own the other two of three light ones are the owner's line still: week 7 goes from 100 to 110
  ['one of three light weeks alone, then 110 from the next on', B, [['dl', 8, 130], ...LOW, ['owner', 10, 200, 'on', { climb: 'hold' }], ['owner', 6, 60, 'alone'], ['owner', 7, 110, 'on']], '182.5 60 110 77.5 110 210 210 125'],
  // the owner's 100 of week 7 stays when the Coach moves the line, and what he has under it goes with his line: his 187.5 of before stood between 150 and 155 after Use coach\u2019s
  ['the Coach\u2019s 150 from now on, and Use coach\u2019s in the owner\u2019s week', B, [['owner', 7, 100, 'alone'], ['weight', 150], ['his', 7]], '182.5 150 152.5 155 157.5 160 162.5 97.5'],
  ['the same said of the exercise', B, [['owner', 7, 100, 'alone'], ['coach', 6, 150, 'on'], ['his', 7]], '182.5 150 152.5 155 157.5 160 162.5 97.5'],
  ['his 25 from now on, then the owner\u2019s 30, with a week of the owner\u2019s own: the deload after it goes by the line', F, [['dl', 8, 12.5], ['owner', 7, 10, 'alone'], ['weight', 25], ['owner', 6, 30, 'on', { climb: 'hold' }]], '20 30 10 20 30 30 30 20'],
  ['his own 10 in week 7 alone, his 22.5 from now on, then the owner\u2019s 30', F, [['dl', 8, 12.5], ['owner', 6, 25, 'on'], ['coach', 7, 10, 'alone'], ['weight', 22.5], ['owner', 6, 30, 'on', { climb: 'hold' }]], '20 30 10 20 30 30 30 20'],
  // a week of the owner's that has the very load of his new line is on it, and his from then on: Use coach\u2019s went on offering the 187.5 there
  ['the owner\u2019s 150 in week 6 alone, then the Coach\u2019s 150: it is his line there', B, [['owner', 6, 150, 'alone'], ['weight', 150], ['his', 6]], '182.5 150 152.5 155 157.5 160 162.5 97.5 | his refused: {"ok":false,"error":"stale"}'],
  ['his 25 from now on where the owner had 25 in two weeks alone, then the owner\u2019s 30', F, [['dl', 8, 12.5], ['owner', 6, 25, 'alone'], ['owner', 7, 25, 'alone'], ['weight', 25], ['owner', 6, 30, 'on', { climb: 'hold' }]], '20 30 30 20 30 30 30 20'],
  // two of a block\u2019s three weeks have a number of their own: the third, at the block\u2019s 100, is no light week between them and the 190
  ['two weeks alone of a block of three, then 110 for the block', B, [['owner', 6, 100, 'on', { climb: 'hold' }], ['owner', 9, 190, 'on'], ['coach', 6, 60, 'alone'], ['owner', 7, 60, 'alone'], ['owner', 6, 110, 'on']], '182.5 110 110 110 200 200 202.5 120'],
  // A light week of the plan that has 190 for itself: 195 from there on is measured by the plan's 150 or 165, and takes no other week over its level
  ['a light week of the plan at four fifths, then 190 from there on', B, [['raw', { 8: 150 }], ['owner', 8, 190, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['190 there alone, then 195 from there on', B, [['raw', { 8: 150 }], ['owner', 8, 190, 'alone'], ['owner', 8, 195, 'on']], '182.5 185 187.5 195 195 197.5 200 122.5'],
  ['the Coach writes it anew at 190, then 195 from there on', B, [['raw', { 8: 150 }], ['weeks', { 8: 190 }], ['owner', 8, 195, 'on']], '182.5 185 187.5 195 195 197.5 200 122.5'],
  ['and in the week that is now', B, [['raw', { 6: 165 }], ['owner', 6, 185, 'alone'], ['owner', 6, 190, 'on']], '182.5 190 190 192.5 195 197.5 200 122.5'],
  // The Coach writes several weeks at once. All the working ones, and he leaves the deload: that is his line, the last one of them too (it stayed at 162.5 between 165 and the deload, after the 10% off at 162.5 beside 145)
  ['the Coach writes every working week anew: the +5', B, [ANEW, ['now', 7], ['plus', 150]], '182.5 150 155 157.5 160 162.5 165 122.5 | stands at 152.5, from this week on'],
  ['155 from now on there', B, [ANEW, ['owner', 6, 155, 'on']], '182.5 155 157.5 160 162.5 165 167.5 122.5'],
  ['the 10% off after that', B, [ANEW, ['off']], '182.5 135 137.5 140 142.5 145 147.5 110 | off 150'],
  ['the Coach\u2019s 160 there', B, [ANEW, ['weight', 160]], '182.5 160 162.5 165 167.5 170 172.5 127.5'],
  ['his last two weeks, and 190 from now on', B, [['weeks', { 10: 230, 11: 232.5 }], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 235 237.5 122.5'],
  // three or more of them, and he leaves the ones after them: a stretch of his, a step down and one up again, as one the owner makes. What is added there is added to it and to the weeks after it (these had come down to 162.5) ...
  ['three weeks at 150 by the Coach, and 155 from now on', B, [THREE, ['owner', 6, 155, 'on']], '182.5 155 157.5 160 197.5 200 202.5 122.5'],
  ['the +5 there', B, [THREE, ['now', 7], ['plus', 150]], '182.5 150 155 157.5 195 197.5 200 122.5 | stands at 152.5, from this week on'],
  ['the 10% off in three weeks at 100 he wrote at once', B, [['owner', 9, 150, 'on'], ['weeks', { 6: 100, 7: 100, 8: 100 }], ['off']], '182.5 90 90 90 140 142.5 145 90 | off 100'],
  // ... and 185 in the middle of three weeks at 100 is no measure for the weeks after them: they stay
  ['three weeks at 100 by the Coach, and 185 from the second on', B, [['weeks', { 6: 100, 7: 100, 8: 100 }], ['owner', 7, 185, 'on']], '182.5 100 185 185 192.5 195 197.5 120'],
  // the same after a 10% off there
  ['the 10% off in his three weeks at 100, then 185 from now on', B, [['weeks', { 6: 100, 7: 100, 8: 100 }], ['off'], ['owner', 6, 185, 'on']], '182.5 185 185 185 185 187.5 190 117.5 | off 100'],
  // He sends every week again as it stands, and one of them light or heavy: that one alone is changed.
  ['every week sent again, one of them light: the +5', B, [ALL(120), ['plus', 185]], '182.5 190 192.5 120 197.5 200 202.5 122.5 | stands at 185, from this week on'],
  ['every week sent again, one of them heavy: the +5', B, [ALL(225), ['plus', 185]], '182.5 190 192.5 225 197.5 200 202.5 122.5 | stands at 185, from this week on'],
  ['every week sent again, one of them light: 190 from that one on', B, [ALL(120), ['owner', 8, 190, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['every week sent again, one of them light: his 200 from now on', B, [ALL(120), ['coach', 6, 200]], '182.5 200 202.5 120 207.5 210 212.5 130'],
  ['his 150 from now on, then every week after this one at 187.5 and more, then 185', B, [['weight', 150], ['weeks', { 7: 187.5, 8: 190, 9: 192.5, 10: 195, 11: 197.5 }], ['coach', 6, 185]], '182.5 185 187.5 190 192.5 195 197.5 97.5'],
  // his own steps within it go along
  ['three weeks at 100, 115 and 130 by the Coach, and 90 from now on', B, [['weeks', { 6: 100, 7: 115, 8: 130 }], ['owner', 6, 90, 'on']], '182.5 90 105 120 182.5 185 187.5 115'],
  ['the same, then 100 again', B, [['weeks', { 6: 100, 7: 115, 8: 130 }], ['owner', 6, 90, 'on'], ['owner', 6, 100, 'on']], '182.5 100 115 130 192.5 195 197.5 120'],
  // a way back that ends on his line: what is typed on it goes up to the line, not over it
  ['his way back at 140, 160 and 180: 185 from now on', B, [['weeks', { 6: 140, 7: 160, 8: 180 }], ['owner', 6, 185, 'on']], '182.5 185 185 185 197.5 200 202.5 122.5'],
  ['the same: 165 from now on', B, [['weeks', { 6: 140, 7: 160, 8: 180 }], ['owner', 6, 165, 'on']], '182.5 165 180 180 192.5 195 197.5 120'],
  // (the 165 takes back the 115)
  ['his way back at 100, 115 and 130: 115 from now on, then 165', B, [['weeks', { 6: 100, 7: 115, 8: 130 }], ['owner', 6, 115, 'on'], ['owner', 6, 165, 'on']], '182.5 165 190 192.5 192.5 195 197.5 120'],
  ['his way back at 140, 160 and 180: 150 from now on, 10 more for them all', B, [['weeks', { 6: 140, 7: 160, 8: 180 }], ['owner', 6, 150, 'on']], '182.5 150 170 190 202.5 205 207.5 125'],
  // and after his own 125 there
  ['his 125 from now on over his three weeks at 100, then 185', B, [['weeks', { 6: 100, 7: 100, 8: 100 }], ['coach', 6, 125], ['owner', 6, 185, 'on']], '182.5 185 185 185 192.5 195 197.5 120'],
  ['his weight for the lift over his three weeks at 100, then 185', B, [['weeks', { 6: 100, 7: 100, 8: 100 }], ['weight', 125], ['owner', 6, 185, 'on']], '182.5 185 185 185 192.5 195 197.5 120'],
  ['five weeks at 235 by the Coach, the last one left: the +5', B, [['weeks', { 6: 235, 7: 237.5, 8: 240, 9: 242.5, 10: 245 }], ['plus', 235]], '182.5 240 242.5 245 247.5 250 202.5 122.5 | stands at 235, from this week on'],
  ['a light week among four he writes, and 215 there from it on', B, [['weeks', { 6: 205, 7: 207.5, 8: 120, 9: 212.5 }], ['owner', 8, 215, 'on']], '182.5 205 207.5 215 215 215 215 130'],
  // two of them are weeks of their own
  ['two weeks at 100 by the Coach, and 185 from the second on', B, [['weeks', { 6: 100, 7: 100 }], ['owner', 7, 185, 'on']], '182.5 100 185 187.5 190 192.5 195 117.5'],
  ['the Coach writes the weeks around one anew, then the owner puts that one beside them', B, [['weight', 190], ['weeks', { 6: 235, 7: 237.5, 9: 242.5, 10: 245, 11: 247.5 }], ['owner', 8, 240, 'on']], '182.5 235 237.5 240 242.5 245 247.5 122.5'],
  ['the same where he sends it as it stands', B, [['weight', 190], ['weeks', { 6: 235, 7: 237.5, 8: 195, 9: 242.5, 10: 245, 11: 247.5 }], ['owner', 8, 240, 'on']], '182.5 235 237.5 240 242.5 245 247.5 122.5'],
  // the owner's 190 from week 6 on took the light week along by 5
  ['a light week of the plan, gone along with 5 more from now on, then 195 from there on', B, [['raw', { 8: 155 }], ['owner', 6, 190, 'on'], ['owner', 8, 195, 'on']], '182.5 190 192.5 195 197.5 200 202.5 122.5'],
  ['his deload behind four light weeks of the owner\u2019s', B, [['dl', 10, 130], ['coach', 11, 150, 'alone'], ...LOW, ['reset', 10], ['owner', 6, 185, 'on']], '182.5 185 185 185 185 130 150 120'],
  ['and 105 from now on there', B, [['dl', 10, 130], ['coach', 11, 150, 'alone'], ...LOW, ['reset', 10], ['owner', 6, 105, 'on']], '182.5 105 105 105 105 137.5 150 122.5'],
  ['or in all of them', B, [['swapto', 6, 'Dumbbell Press'], ['weeks', { 6: 160 }]].concat([6, 7, 8, 9, 10, 11, 12].map((w) => ['reset', w]), [['owner', 6, 190, 'on']]), ON190],
  // ── What three readers found in the page of 30 Dec, number 19 ──
  ['a light lift that climbs a plate a week, from its first week on', F, [['now', 1], ['all'], ['climb', UP], ['owner', 1, 12.5, 'on']], '12.5 15 17.5 20 22.5 25 27.5 30 32.5 35 37.5 25'],
  ['the same by the Coach', F, [['now', 1], ['all'], ['climb', UP], ['coach', 1, 15]], '15 20 22.5 27.5 30 35 37.5 42.5 45 50 52.5 35'],
  ['one that climbs two plates a week', F, [['now', 1], ['all'], ['climb', UP.map((x, j) => j < 11 ? 2 * x - 10 : 35)], ['owner', 1, 12.5, 'on']], '12.5 17.5 22.5 27.5 32.5 37.5 42.5 47.5 52.5 57.5 62.5 37.5'],
  ['one that climbs a plate every second week', F, [['now', 1], ['all'], ['climb', [10, 12.5, 12.5, 15, 15, 17.5, 17.5, 20, 20, 22.5, 22.5, 12.5]], ['owner', 1, 12.5, 'on']], '12.5 15 15 17.5 17.5 20 20 22.5 22.5 25 25 15'],
  ['a heavier first week by itself, then its own number again', B, [['now', 1], ['all'], ['climb', ONE], ['owner', 1, 145, 'alone'], ['owner', 1, 135, 'on']], '135 140 145 150 155 160 165 170 175 180 185 120'],
  ['an easy first week of his put on the line, and then 140', B, [['now', 1], ['all'], ['climb', [100].concat(ONE.slice(1))], ['owner', 1, 135, 'alone'], ['owner', 1, 140, 'on']], '140 140 145 150 155 160 165 170 175 180 185 120'],
  // the owner's step from the second week on makes no light week of the first one, which stands as he wrote it
  ['215 from the second week on, then 145 from the first on: 10 more on both sides of the step', B, [['now', 1], ['all'], ['climb', ONE], ['owner', 2, 215, 'on', { climb: 'hold' }], ['owner', 1, 145, 'on']], '145 225 225 225 225 225 225 225 225 225 225 147.5'],
  // A number for the last working week alone, and another for the lighter week after it.
  ['a light last working week, and another number for the lighter week after it: the next round', B, [['owner', 11, 100, 'alone'], ['owner', 12, 80, 'on'], ['round']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['the same by the Coach', B, [['coach', 11, 100, 'alone'], ['coach', 12, 140, 'alone'], ['round']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['the same in weeks he writes anew', B, [['coach', 11, 100, 'alone'], ['weeks', { 12: 140 }], ['round']], '182.5 185 187.5 190 192.5 195 197.5 140'],
  ['no lighter week at the end, and the last one by itself', B, [['work', 12, 200], ['owner', 12, 150, 'alone'], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 200 202.5 150'],
  ['the same: the next round', B, [['work', 12, 200], ['owner', 12, 150, 'alone'], ['round']], '182.5 185 187.5 190 192.5 195 197.5 200'],
  ['the last one alone, where it had no load before and no lighter one follows: his line there', B, [['work', 12, 0], ['weeks', { 12: 200 }], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 200 202.5 205'],
  ['the last working week written anew by the Coach: nothing is after it, so that is his line there', B, [['work', 12, 200], ['weeks', { 12: 150 }], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 200 202.5 155'],
  ['the same: the next round', B, [['work', 12, 200], ['weeks', { 12: 150 }], ['round']], '182.5 185 187.5 190 192.5 195 197.5 150'],
  ['one beside the line there goes along, and is none in the next round', B, [['work', 12, 200], ['owner', 12, 190, 'alone'], ['owner', 6, 190, 'on'], ['round']], '182.5 190 192.5 195 197.5 200 202.5 205'],
  ['the same, and the Coach writes the others anew', B, [['work', 12, 200], ['coach', 12, 150, 'alone'], ['weeks', { 9: 200, 10: 202.5, 11: 205 }], ['round']], '182.5 185 187.5 190 200 202.5 205 200'],
  ['100 from next week on by the Coach, this one by itself, and taken back: the +5', B, [...BACK, ['plus', 182.5]], '182.5 132.5 187.5 190 192.5 195 197.5 120 | stands at 187.5, no offer'],
  ['the same: the 10% off', B, [...BACK, ['off', 1]], '182.5 132.5 170 172.5 175 177.5 180 110 | off 187.5, from next week on'],
  ['the same: 185 from now on', B, [...BACK, ['owner', 6, 185, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['100 for some weeks by the Coach, 190 again, and then 185 from now on', B, [['coach', 6, 100], ['coach', 9, 190], ['owner', 6, 185, 'on']], '182.5 185 190 190 190 190 195 117.5'],
  ['this week light and the others heavier in one go, and then 200 from now on', B, [['weeks', Object.assign({ 6: 100 }, TENTH)], ['owner', 6, 200, 'on']], '182.5 200 207.5 210 212.5 215 217.5 120'],
  ['a light one of his, then all of them a tenth heavier, and 200 from now on', B, [['coach', ...L], ['weeks', Object.assign({ 6: 110 }, TENTH)], ['owner', 6, 200, 'on']], '182.5 200 207.5 210 212.5 215 217.5 120'],
  // What Today offers in a light week of its own starts after it: it goes by what the lift has there.
  ['a light week, and last week\u2019s weight clean: next week has the 5 more already', B, [['owner', ...L], ['plus', 182.5]], '182.5 100 187.5 190 192.5 195 197.5 120 | stands at 187.5, no offer'],
  ['two light weeks, and 185 clean', B, [['owner', ...L], ['owner', 7, 100, 'alone'], ['plus', 185]], '182.5 100 100 190 192.5 195 197.5 120 | stands at 190, no offer'],
  ['the last working week a light one: no +5', B, [['now', 11], ['owner', 11, 100, 'alone'], ['plus', 195]], '182.5 185 187.5 190 192.5 195 100 120 | stands at 197.5, no offer'],
  ['the same: the 10% raises nothing', B, [['now', 11], ['owner', 11, 100, 'alone'], ['off', 1]], '182.5 185 187.5 190 192.5 195 100 120 | off 197.5, no week ahead'],
  ['a deload, and a light week right after it: the 10%', B, [['dl', 6, 110], ['owner', 7, 100, 'alone'], ['off', 1]], '182.5 110 100 170 172.5 175 177.5 107.5 | off 190, from week 8 on'],
  ['the same: the +5', B, [['dl', 6, 110], ['owner', 7, 100, 'alone'], ['plus', 190]], '182.5 110 100 195 197.5 200 202.5 122.5 | stands at 190, from week 8 on'],
  // Where the plan goes down from here on, last week's weight is no reason for more.
  ['100 from next week on, and this week by itself: no +5 on last week\u2019s weight', B, [['owner', 7, 100, 'on'], ['owner', 6, 132.5, 'alone'], ['plus', 182.5]], '182.5 132.5 100 102.5 102.5 105 105 65 | stands at 100, no offer'],
  ['100 from now on: no +5 on last week\u2019s weight', B, [['owner', 6, 100, 'on'], ['plus', 182.5]], '182.5 100 102.5 102.5 105 105 107.5 65 | stands at 100, no offer'],
  ['a lighter block of the Coach\u2019s from now on: no +5 on last week\u2019s weight', B, [ANEW, ['plus', 182.5]], '182.5 150 152.5 155 157.5 160 162.5 120 | stands at 150, no offer'],
  ['200 lifted over the plan, and 160 from now on: no +5 on last week\u2019s weight either', B, [['owner', 6, 160, 'on'], ['plus', 200]], '182.5 160 162.5 165 167.5 170 172.5 105 | stands at 160, no offer'],
  // three light weeks behind the owner, each said to be alone in its week: what was lifted in them is no sign that the lift stands lower
  ['a stalled lift after three light weeks: 10% off what the plan has', B, [['now', 3], ['owner', 3, 100, 'alone'], ['now', 4], ['owner', 4, 100, 'alone'], ['now', 5], ['owner', 5, 100, 'alone'], ['now', 6], ['logs', { 1: 172.5, 2: 175, 3: 100, 4: 100, 5: 100 }], ['off', 1]], '100 167.5 170 172.5 175 177.5 180 110 | off 185, from this week on'],
  ['a light week on the heavy one of two days: no +5 that would change nothing', B, [['days', 0.8], ['owner', ...L], ['plus', 182.5]], '182.5 100 187.5 190 192.5 195 197.5 120 | stands at 187.5, no offer'],
  // 45 kg from next week on is a step in the line. Back in pounds its weeks stand on pound plates, 100 100 102.5 102.5 105 and a deload at 62.5: a hair beside what they were, and the same step
  // A tap is a number from that week on, and the line is what it is measured by: 210 lifted in a week of 205 for itself is 25 over its 185.
  ['a heavier week by itself, 210 lifted there and carried on: the weeks after it climb from there', B, [['owner', 6, 205, 'alone'], ['carry', 210]], '182.5 210 212.5 215 217.5 220 222.5 135 | offered'],
  ['the same, and the week after', B, [['owner', 6, 205, 'alone'], ['saved', 210, 0], ['carry', 210], ['week'], ['offer']], '182.5 210 212.5 215 217.5 220 222.5 135 | offered | stands at 212.5, +5 to 215 from this week on'],
  ['a stalled lift in a heavier week by itself: 10% off what was lifted, and the others go down as much', B, [['logs', { 2: 177.5, 3: 175, 4: 175, 5: 172.5 }], ['owner', 6, 210, 'alone'], ['off', 1]], '182.5 157.5 160 162.5 165 167.5 170 102.5 | off 175, from this week on'],
  ['the same, where 10% off comes to what the plan has: that week is on it again, and no other moves', B, [['logs', { 3: 205, 4: 205, 5: 205 }], ['owner', 6, 230, 'alone'], ['off', 1]], '182.5 185 187.5 190 192.5 195 197.5 120 | off 205, from this week on'],
  ['the same, where it is still more than the plan has: that week alone comes down', B, [['logs', { 3: 215, 4: 215, 5: 215 }], ['owner', 6, 240, 'alone'], ['off', 1]], '182.5 192.5 187.5 190 192.5 195 197.5 120 | off 215, from this week on'],
  // The +5 is kept back where the plan goes down from what the lift was done at, not where the lift was done at the lower number already.
  ['80 lifted for 100, then the Coach\u2019s 80 from that week on: the +5 the week after', B, [['climb', [100, 100, 100, 100, 100, 100, 100, 100, 100, 100, 100, 60]], ['saved', 80, 0], ['coach', 6, 80, 'on'], ['week'], ['offer']], '100 80 80 80 80 80 80 47.5 | stands at 80, +5 to 85 from this week on'],
  ['150 lifted for 185, then 150 from that week on by the owner: the +5 the week after', B, [['saved', 150, 0], ['owner', 6, 150, 'on'], ['week'], ['offer']], '182.5 150 152.5 155 157.5 160 162.5 97.5 | stands at 152.5, +5 to 155 from this week on'],
  ['182.5 and then 150 lifted in one week, and 150 from that week on: no +5 on the first of them', B, [['now', 5], ['saved', 182.5, 0.00002, 6], ['saved', 150, 0.00001, 6], ['owner', 5, 150, 'on'], ['week'], ['offer', 1]], '150 152.5 155 157.5 160 162.5 165 100 | stands at 152.5, no offer'],
  ['heavy and light weeks by turns, the heavy one done with the light one\u2019s load: no +5 in the light one', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['saved', 120], ['offer', 1]], '160 120 160 120 160 120 160 100 | stands at 120, no offer'],
  ...['owner', 'coach'].map((who) => ['175 lifted for 182.5 last week, and 175 from this week on by the ' + who + ': no +5 back to what it was', B, [['saved', 175], [who, 6, 175, 'on'], ['offer', 1]], '182.5 175 177.5 180 182.5 185 187.5 115 | stands at 175, no offer']),
  // After Reset nothing the owner said from those weeks on is known any more, also where it came out at the coach's own numbers.
  ...[['reset', 6], ['his', 6]].map((x) => ['180 from this week on, 187.5 from next week on, all the coach\u2019s again (' + x[0] + '), and 200 from this week on', B, [['owner', 6, 180, 'on'], ['owner', 7, 187.5, 'on'], x, ['owner', 6, 200, 'on']], '182.5 200 202.5 205 207.5 210 212.5 130']),
  ['100 from next week on, Use coach\u2019s on another lift of the day, and 187.5 again: it is all as it was', B, [['owner', 7, 100, 'on'], ['name', 'Face Pull'], ['owner', 6, 30, 'on'], ['his', 6], ['name', B], ['owner', 7, 187.5, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  // And what the coach had said before it, which the owner's number took the place of, counts again: his 230 from week 9 on, and then from this one.
  ...[['reset', 7], ['his', 7]].map((x) => ['the Coach\u2019s 230 from week 9 on, the owner\u2019s from week 7 on, all the coach\u2019s again (' + x[0] + '), and his 230 from this week on', B, [['coach', 9, 230, 'on'], ['owner', 7, 230, 'on'], x, ['coach', 6, 230, 'on']], '182.5 230 232.5 235 237.5 240 242.5 147.5']),
  // The owner's own number for a week, where an older word of the coach's was, comes to lie on his new line: the line goes on through it, also in his next reply.
  ['his 230 from week 7 on, the owner\u2019s 150 for that week alone, his line through it, one week more in the next reply, and 177.5 from there on', B, [['coach', 7, 230, 'on'], ['owner', 7, 150, 'alone'], ['weeks', { 6: 145, 8: 152.5, 9: 155 }], ['weeks', { 10: 157.5 }], ['coach', 10, 177.5, 'on']], '182.5 145 150 152.5 155 177.5 260 157.5'],
  // Carry forward: what was lifted is held against what the plan had for it then.
  ['185 lifted as planned, then 150 from that week on by the owner: nothing to carry on', B, [['saved', 185, 0, 7], ['owner', 6, 150, 'on'], ['carry', 185]], '182.5 150 152.5 155 157.5 160 162.5 97.5 | not offered'],
  ['the same by the Coach', B, [['saved', 185, 0, 7], ['weight', 150], ['carry', 185]], '182.5 150 152.5 155 157.5 160 162.5 97.5 | not offered'],
  ['190 lifted over the plan, then 150 from that week on: nothing to carry on either', B, [['saved', 190, 0, 7], ['owner', 6, 150, 'on'], ['carry', 190]], '182.5 150 152.5 155 157.5 160 162.5 97.5 | not offered'],
  // What the Coach writes for several weeks is the line in the weeks between them too, those with a number of their own among them.
  ['the Coach\u2019s 210 for week 8 alone, then the block around it with the same number there, and 215 from it on', B, [['coach', 8, 210, 'alone'], ['weeks', BLOCK(210)], ['now', 8], ['owner', 8, 215, 'on']], '182.5 205 207.5 215 217.5 220 222.5 122.5'],
  ['the same, and he leaves week 8 out', B, [['coach', 8, 210, 'alone'], ['weeks', BLOCK()], ['now', 8], ['owner', 8, 215, 'on']], '182.5 205 207.5 215 217.5 220 222.5 122.5'],
  ['the owner\u2019s 210 for week 8 alone, then his block with the same number', B, [['owner', 8, 210, 'alone'], ['weeks', BLOCK(210)], ['now', 8], ['owner', 8, 215, 'on']], '182.5 205 207.5 215 217.5 220 222.5 122.5'],
  ['100 for week 8 alone by the Coach, and he writes the block around it with that week as it stands', B, [['coach', 8, 100, 'alone'], ['weeks', BLOCK(100)], ['now', 8], ['owner', 8, 215, 'on']], '182.5 205 207.5 215 217.5 220 222.5 122.5'],
  ['the same, and he leaves it out', B, [['coach', 8, 100, 'alone'], ['weeks', BLOCK()], ['now', 8], ['owner', 8, 215, 'on']], '182.5 205 207.5 215 217.5 220 222.5 122.5'],
  ['100 for week 8 alone by the owner, and he writes the block with that week as it stands', B, [['owner', 8, 100, 'alone'], ['weeks', BLOCK(100)], ['now', 8], ['owner', 8, 215, 'on']], '182.5 205 207.5 215 217.5 220 222.5 122.5'],
  ['the same, and he leaves it out', B, [['owner', 8, 100, 'alone'], ['weeks', BLOCK()], ['now', 8], ['owner', 8, 215, 'on']], '182.5 205 207.5 215 217.5 220 222.5 122.5'],
  ['the same, and he has the line\u2019s own number there', B, [['owner', 8, 100, 'alone'], ['weeks', BLOCK(210)], ['now', 8], ['owner', 8, 215, 'on']], '182.5 205 207.5 215 217.5 220 222.5 122.5'],
  ['the owner\u2019s light week in the block, and Reset', B, [['owner', 8, 100, 'alone'], ['weeks', BLOCK()], ['reset', 6]], '182.5 205 207.5 210 212.5 215 217.5 120'],
  ['100 for week 8 alone by the Coach, then the block at half of it all: that week fits it', B, [['coach', 8, 100, 'alone'], ['weeks', { 6: 95, 7: 97.5, 8: 100, 9: 102.5, 10: 105, 11: 107.5 }], ['now', 8], ['coach', 8, 105, 'on']], '182.5 95 97.5 105 107.5 110 112.5 125'],
  ['170 for week 8, then the block around it, and 200 from now on', B, [['weeks', { 8: 170 }], ['weeks', { 6: 165, 7: 167.5, 8: 170, 9: 172.5, 10: 175, 11: 177.5 }], ['owner', 6, 200, 'on']], '182.5 200 202.5 205 207.5 210 212.5 142.5'],
  ['the same, and the next round', B, [['weeks', { 8: 170 }], ['weeks', { 6: 165, 7: 167.5, 8: 170, 9: 172.5, 10: 175, 11: 177.5 }], ['round'], ['all']], '172.5 175 177.5 180 182.5 165 167.5 170 172.5 175 177.5 120'],
  ['two weeks of his, then the block around them, and 5 more from now on', B, [['weeks', { 7: 152.5, 8: 155 }], ['weeks', { 6: 150, 7: 152.5, 8: 155, 9: 157.5, 10: 160, 11: 162.5 }], ['owner', 6, 155, 'on']], '182.5 155 157.5 160 162.5 165 167.5 122.5'],
  ['a week of his close to the plan, then the block around it, and 10 more from it on', B, [['coach', 8, 200, 'alone'], ['weeks', { 6: 195, 7: 197.5, 8: 200, 9: 202.5, 10: 205, 11: 207.5 }], ['now', 8], ['owner', 8, 210, 'on']], '182.5 195 197.5 210 212.5 215 217.5 125'],
  ...[{ 6: 170 }, {}].map((x) => ['this week by himself close to the plan, then the weeks after it' + (x[6] ? ', this one with them as it stands' : '') + ', and 10 more', B, [['coach', 6, 170, 'alone'], ['weeks', Object.assign({ 7: 172.5, 8: 175, 9: 177.5, 10: 180, 11: 182.5 }, x)], ['owner', 6, 180, 'on']], '182.5 180 182.5 185 187.5 190 192.5 127.5']),
  ['a block that climbs twice as fast, one of its weeks written before', B, [['coach', 8, 200, 'alone'], ['weeks', { 6: 190, 7: 195, 8: 200, 9: 205, 10: 210, 11: 215 }], ['now', 8], ['owner', 8, 210, 'on']], '182.5 190 195 210 215 220 225 125'],
  ['his third week written first, then the two before it: a line of three', B, [['weeks', { 8: 155 }], ['weeks', { 6: 150, 7: 152.5 }], ['owner', 6, 155, 'on']], '182.5 155 157.5 160 197.5 200 202.5 122.5'],
  ['heavy and light by turns, a light week of his, then the block around it', B, [['climb', TURNS], ['coach', 8, 155, 'alone'], ['weeks', { 6: 155, 7: 205, 8: 155, 9: 205, 10: 155, 11: 205 }], ['now', 8], ['owner', 8, 165, 'on']], '185 155 205 165 215 165 215 125'],
  ['the same, a heavy week made light for itself alone, and he leaves it out', B, [['climb', TURNS], ['coach', 7, 140, 'alone'], ['weeks', { 6: 155, 8: 155, 9: 205, 10: 155, 11: 205 }], ['now', 7], ['owner', 7, 205, 'on']], '185 155 205 155 205 155 205 120'],
  ['heavy and light by turns, the weeks after this one written anew, then this one', B, [['climb', TURNS], ['weeks', { 7: 205, 8: 155, 9: 205, 10: 155, 11: 205 }], ['weeks', { 6: 155 }], ['owner', 6, 165, 'on']], '185 165 215 165 215 165 215 125'],
  // A line of his goes on in the next reply: the weeks right behind it with what comes next in it, and not one he makes a little lighter in it.
  ['his three weeks, two more behind them in the next reply, and then 5 more', B, [['weeks', { 6: 150, 7: 152.5, 8: 155 }], ['weeks', { 9: 157.5, 10: 160 }], ['now', 9], ['owner', 9, 162.5, 'on']], '182.5 150 152.5 155 162.5 165 202.5 122.5'],
  ['his three weeks, one more behind them, and then 5 more', B, [['weeks', { 6: 150, 7: 152.5, 8: 155 }], ['weeks', { 9: 157.5 }], ['now', 9], ['owner', 9, 162.5, 'on']], '182.5 150 152.5 155 162.5 200 202.5 122.5'],
  ['the same with a week of the owner\u2019s between, and 5 more than he has there', B, [['owner', 9, 100, 'alone'], ['weeks', { 6: 150, 7: 152.5, 8: 155 }], ['weeks', { 10: 160 }], ['now', 9], ['owner', 9, 162.5, 'on']], '182.5 150 152.5 155 162.5 165 202.5 122.5'],
  ['his line to the end, then one week of it a little lighter, and the line\u2019s next number there', B, [['weeks', { 6: 205, 7: 207.5, 8: 210, 9: 212.5, 10: 215, 11: 217.5 }], ['weeks', { 9: 205 }], ['now', 9], ['owner', 9, 215, 'on']], '182.5 205 207.5 210 215 217.5 220 122.5'],
  ['heavy and light by turns, three of them his, the next heavy one in the next reply, and 5 more', B, [['climb', TURNS], ['weeks', { 6: 155, 7: 205, 8: 155 }], ['weeks', { 9: 205 }], ['now', 9], ['owner', 9, 210, 'on']], '185 155 205 155 210 145 190 122.5'],
  ['his number for one week before a lower line that climbs back to it: a week of its own', B, [['climb', [95, 97.5, 100, 102.5, 105, 107.5, 110, 112.5, 115, 117.5, 120, 70]], ['now', 5], ['coach', 6, 102.5, 'on'], ['weeks', { 5: 112.5 }], ['owner', 5, 107.5, 'on']], '107.5 105 107.5 110 112.5 115 117.5 70'],
  ['three weeks of his in the middle of the plan, the week before them in the next reply, and 10 more', B, [['climb', Array(11).fill(185).concat(110)], ['weeks', { 7: 250, 8: 250, 9: 250 }], ['weeks', { 6: 250 }], ['coach', 6, 260, 'on']], '185 260 260 260 260 195 195 115'],
  ['the owner\u2019s light week between his line and one that was said to start behind it', B, [['coach', 11, 170, 'on'], ['owner', 10, 100, 'alone'], ['weeks', { 7: 160, 8: 162.5, 9: 165 }], ['now', 10], ['owner', 10, 172.5, 'on']], '182.5 185 160 162.5 165 172.5 175 105'],
  ['his line in two replies on both sides of the owner\u2019s light week, ten more than the plan, and 5 more', B, [['now', 5], ['owner', 8, 100, 'alone'], ['weeks', { 5: 192.5, 6: 195, 7: 197.5 }], ['weeks', { 9: 202.5, 10: 205, 11: 207.5 }], ['now', 8], ['owner', 8, 205, 'on']], '192.5 195 197.5 205 207.5 210 212.5 122.5'],
  ['the Coach\u2019s light week at the end, the owner\u2019s line over it, and his number for the week before: a week of its own', B, [['coach', 11, 100, 'alone'], ['owner', 11, 197.5, 'on'], ['weeks', { 10: 150 }], ['now', 10], ['owner', 10, 200, 'on']], '182.5 185 187.5 190 192.5 200 202.5 122.5'],
  // Out of the day for one week and back: it stands on the line it had there.
  ...[['the Coach\u2019s swap out and back', [['tool', { action: 'swap', from_week: 6, rename_to: IB, weight: 100, only_this_week: true }], ['tool', { exercise: IB, action: 'swap', from_week: 6, rename_to: B, weight: 200, only_this_week: true }]]], ['the owner\u2019s swap out and back', [['do', 'save:6/Push/' + B, { swap: IB, 'for': 'only', load: '100' }], ['do', 'save:6/Push/' + IB, { swap: B, 'for': 'only', load: '200' }]]],
    ['taken off and put back by the Coach', [['tool', { action: 'remove', from_week: 6, only_this_week: true }], ['tool', { action: 'add', from_week: 6, weight: 200, sets: 3, reps: 5, only_this_week: true }]]]].map(([who, way]) => [who + ' for a heavy week alone, in heavy and light weeks by turns, then 5 more from now on', B, [['climb', OUT], ...way, ['owner', 6, 205, 'on']], '200 205 155 205 155 205 155 135']),
  ['swapped out and back for this week alone, then 5 more from now on', B, [['tool', { action: 'swap', from_week: 6, rename_to: IB, weight: 100, only_this_week: true }], ['tool', { exercise: IB, action: 'swap', from_week: 6, rename_to: B, weight: 185, only_this_week: true }], ['owner', 6, 190, 'on']], ON190],
  ['the same, back with a lighter one for this week', B, [['tool', { action: 'swap', from_week: 6, rename_to: IB, weight: 100, only_this_week: true }], ['tool', { exercise: IB, action: 'swap', from_week: 6, rename_to: B, weight: 150, only_this_week: true }], ['owner', 6, 190, 'on']], ON190],
  // His number the owner took back at once, and Reset: his next one is measured by the plan, as if the owner had said nothing (115 at 110 for 185 is 67.5; by way of his 147.5 and its 92.5 it was 70).
  ['his 147.5 from week 11 on, the owner\u2019s 185 there again, Reset, and his 110', B, [['climb', [135, 140, 145, 150, 155, 160, 165, 170, 175, 180, 185, 115]], ['coach', 11, 147.5, 'on'], ['owner', 11, 185, 'on'], ['reset', 10], ['coach', 11, 110, 'on']], '155 160 165 170 175 180 110 67.5'],
  ['the same with Use the Coach\u2019s', B, [['climb', [135, 140, 145, 150, 155, 160, 165, 170, 175, 180, 185, 115]], ['coach', 11, 147.5, 'on'], ['owner', 11, 185, 'on'], ['his', 11], ['coach', 11, 110, 'on']], '155 160 165 170 175 180 110 67.5'],
  // A week the Coach makes a deload and then a working week again stands on the line it had there too.
  ['a week the Coach makes a deload and a working week again, and 190 from now on', B, [...FLIP(6, 110, 185), ['owner', 6, 190, 'on']], ON190],
  ['the same with a heavy week, in heavy and light weeks by turns, and 5 more', B, [['climb', OUT], ...FLIP(6, 120, 200), ['owner', 6, 205, 'on']], '200 205 155 205 155 205 155 135'],
  ['with a light week there, and the Coach\u2019s 5 more', B, [['climb', [200, 150, 200, 150, 200, 150, 200, 150, 200, 150, 200, 130]], ...FLIP(6, 90, 150), ['coach', 6, 155, 'on']], '200 155 205 155 205 155 205 132.5'],
  ['with a heavy week to come, and 5 more when it is there', B, [['climb', [150, 200, 150, 200, 150, 200, 150, 200, 150, 200, 150, 130]], ...FLIP(8, 120, 200), ['now', 8], ['owner', 8, 205, 'on']], '150 200 150 205 155 205 155 135'],
  ['his 200 from now on while week 8 is a deload: it comes back where the weeks around it are', B, [['weeks', { 8: 115 }, '', {}, { 8: 'DELOAD' }], ['coach', 6, 200, 'on'], ['weeks', { 8: 205 }, '', {}, { 8: 'BASE' }], ['owner', 8, 210, 'on']], '182.5 200 202.5 210 212.5 215 217.5 132.5'],
  ['the owner\u2019s 200 from now on, week 8 a deload and back, Reset, and his 195 from week 8 on: on his own line', B, [['owner', 6, 200, 'on'], ...FLIP(8, 115, 190), ['reset', 6], ['coach', 8, 195, 'on']], '182.5 185 187.5 195 197.5 200 202.5 122.5'],
  ['two weeks at once', B, [['weeks', { 7: 112.5, 8: 115 }, '', {}, { 7: 'DELOAD', 8: 'DELOAD' }], ['weeks', { 7: 187.5, 8: 190 }, '', {}, { 7: 'BASE', 8: 'BASE' }], ['owner', 7, 200, 'on']], '182.5 185 200 202.5 205 207.5 210 127.5'],
  ['a week in which the owner has a number of their own', B, [['owner', 8, 150, 'alone'], ...FLIP(8, 115, 190), ['owner', 8, 210, 'on']], '182.5 185 187.5 210 212.5 215 217.5 132.5'],
  // Meanwhile another number starts in the week behind it, and one before it: its own line has gone with the one before it (190 + 15).
  ['his 250 from week 9 on and his 200 from this one on, while week 8 is a deload: it comes back at 205', B, [['weeks', { 8: 115 }, '', {}, { 8: 'DELOAD' }], ['coach', 9, 250, 'on'], ['coach', 6, 200, 'on'], ['weeks', { 8: 150 }, '', {}, { 8: 'BASE' }], ['owner', 8, 210, 'on']], '182.5 200 202.5 210 270 272.5 277.5 170'],
  // Before the closing deload too, which goes by that week: 150 for it alone stays that (120 at 205 for 197.5 is 125; at 205 for 150 it would be 165).
  ['the last working week with 150 for itself, taken off there and put back with it, and 205 from it on', B, [['coach', 11, 150, 'alone'], ['tool', { action: 'remove', from_week: 11, only_this_week: true }], ['tool', { action: 'add', from_week: 11, weight: 150, sets: 3, reps: 5, only_this_week: true }], ['owner', 11, 205, 'on']], '182.5 185 187.5 190 192.5 195 205 125'],
  // A number typed wrong from that very week on is still known when the lift is back in it: put right, every week shows what it did.
  ['260 for 200 in heavy and light weeks by turns, taken off there and put back, and the 200 again', B, [['climb', OUT], ['owner', 6, 260, 'on'], ['tool', { action: 'remove', from_week: 6, only_this_week: true }], ['tool', { action: 'add', from_week: 6, weight: 260, sets: 3, reps: 5, only_this_week: true }], ['owner', 6, 200, 'on']], '200 200 150 200 150 200 150 130'],
  // In two rows of a day the second goes by its share of the first there too, also where the week before it has one row now.
  ['two rows, a week a deload while his 200 is said, and back, and 210 from it on', B, [['two', 0.8], ['owner', 6, 230, 'alone'], ['weeks', { 7: [112.5, 90] }, '', {}, { 7: 'DELOAD' }], ['coach', 6, 200, 'on'], ['weeks', { 7: [202.5, 162.5] }, '', {}, { 7: 'BASE' }], ['coach', 7, 210, 'on']], '182.5+145 200/200/200/157.5/157.5 210+167.5 212.5+170 215+172.5 217.5+172.5 220+175 135+105'],
  // A week that comes back with just what it had is no new number of his: what was said before is still known (100 again for the week before it takes the 100 from there on away with it), and a number for it alone is one again.
  ['his 200 from week 11 on, a deload there and back, and 210', B, [['climb', [45, 50, 55, 60, 65, 70, 75, 80, 85, 90, 95, 60]], ['coach', 9, 102.5, 'on'], ['coach', 11, 100, 'on'], ...FLIP(11, 60, 100), ['owner', 11, 110, 'on']], '65 70 75 80 102.5 107.5 110 67.5'],
  ['his 150 for the last working week alone, a deload there and back, and 190 from now on', B, [['coach', 11, 150, 'alone'], ...FLIP(11, 90, 150), ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 200 150 122.5'],
  // A lift that climbs week by week does so over two easy weeks in a row too: no lighter stretch that the plan comes back from at one go.
  ['two deloads in a row, 110 for 145, and 130 in the week before them', B, [['climb', [120, 125, 130, 135, 140, 145, 150, 90, 90, 165, 170, 100]], ['dl', 8, 90], ['dl', 9, 90], ['coach', 6, 110, 'on'], ['coach', 7, 130, 'on']], '140 110 130 80 80 145 150 90'],
  // Where nobody knows what line it had, his number is the line if it is on that of the weeks around it.
  ['the plan\u2019s own deload made a working week, and 200 from there on', B, [['dl', 8, 115], ['weeks', { 8: 190 }, '', {}, { 8: 'BASE' }], ['owner', 8, 200, 'on']], '182.5 185 187.5 200 202.5 205 207.5 125'],
  ['the same in heavy and light weeks by turns: a heavy one, and 5 more', B, [['climb', [150, 200, 150, 200, 150, 200, 150, 200, 150, 200, 150, 130]], ['dl', 8, 120], ['weeks', { 8: 200 }, '', {}, { 8: 'BASE' }], ['owner', 8, 205, 'on']], '150 200 150 205 155 205 155 135'],
  ['an easy working week in place of the deload is a week of its own', B, [['dl', 8, 115], ['weeks', { 8: 150 }, '', {}, { 8: 'BASE' }], ['owner', 8, 190, 'on']], '182.5 185 187.5 190 190 192.5 195 117.5'],
  ['swapped out for a heavy week alone by a page that did not write down where it stood, and back, and 5 more', B, [['climb', OUT], ['tool', { action: 'swap', from_week: 6, rename_to: IB, weight: 100, only_this_week: true }], ['forget'], ['tool', { exercise: IB, action: 'swap', from_week: 6, rename_to: B, weight: 200, only_this_week: true }], ['owner', 6, 205, 'on']], '200 205 155 205 155 205 155 135'],
  // The upward limit is for a lighter stretch the plan comes back from at one go, not for a lift that climbs back from a lower load week by week.
  ['the Coach\u2019s 140 for 185 from now on, and a week later 165', B, [['climb', 160, 5], ['coach', 6, 140, 'on'], ['now', 7], ['owner', 7, 165, 'on']], '180 140 165 170 175 180 185 190'],
  ['his 60 for 85 from now on, and a week later 77.5', B, [['climb', 60, 5], ['weight', 60], ['now', 7], ['owner', 7, 77.5, 'on']], '80 60 77.5 82.5 85 90 92.5 95'],
  ['a lift that climbs ten a week, taken down to 60 and a week later up to 87.5', B, [['climb', [60, 70, 80, 90, 100, 60, 70, 80, 90, 100, 110, 65]], ['now', 7], ['owner', 7, 87.5, 'on']], '100 60 87.5 97.5 107.5 117.5 127.5 75'],
  // The last number counts, also where Reset or "Use the Coach's" lies between the two.
  ...[['reset', 6], ['his', 6]].map((x) => ['the Coach\u2019s 100 from now on, the owner\u2019s 150 for this week alone, ' + (x[0] === 'his' ? 'Use coach\u2019s' : 'Reset') + ', and his 185', B, [['coach', 6, 100, 'on'], ['owner', 6, 150, 'alone'], x, ['coach', 6, 185, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120']),
  ['his 60 for 85, the owner\u2019s 90 for this week alone, Reset, and the owner\u2019s 75', B, [['climb', 60, 5], ['weight', 60], ['owner', 6, 90, 'alone'], ['reset', 6], ['owner', 6, 75, 'on']], '80 75 80 85 90 95 100 105'],
  ['the Coach\u2019s 100 from now on, the owner\u2019s swap for another lift, Reset, and his 185', B, [['coach', 6, 100, 'on'], ['swapto', 6, IB, 'on', { load: '60' }], ['reset', 6], ['coach', 6, 185, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['his 100 from now on, a set more by the owner, his 120, Reset, and his 185', B, [['coach', 6, 100, 'on'], ['do', 'save:6/Push/' + B, { sets: '4', 'for': 'on' }], ['weight', 120], ['reset', 6], ['coach', 6, 185, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['the same, and Use coach\u2019s', B, [['coach', 6, 100, 'on'], ['do', 'save:6/Push/' + B, { sets: '4', 'for': 'on' }], ['weight', 120], ['his', 6], ['coach', 6, 185, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  // The Coach is asked for the +5 from the week it is for.
  ['a light week by the Coach, and he is asked for the +5', B, [['coach', ...L], ['asks', 185]], '182.5 100 187.5 190 192.5 195 197.5 120 | Propose a +5 lb progression on each from next week on and apply it to my routine with your tools.'],
  ['the same with a second lift that has no such week', B, [['coach', ...L], ['asks', 185, F, 20]], '182.5 100 187.5 190 192.5 195 197.5 120 | Propose a +5 lb progression on each (Bench Press from next week on, Face Pull from this week on) and apply it to my routine with your tools.'],
  ['he is asked for the +5 in a plan with no such week', B, [['asks', 185]], '182.5 185 187.5 190 192.5 195 197.5 120 | Propose a +5 lb progression on each from this week on and apply it to my routine with your tools.'],
  // The owner's number for one week goes along with the Coach's change, and stays theirs.
  ['195 for week 8 alone by the owner, then the Coach\u2019s 180 from now on, and Reset', B, [['owner', 8, 195, 'alone'], ['coach', 6, 180, 'on'], ['reset', 6]], '182.5 180 182.5 185 187.5 190 192.5 117.5'],
  ['the same, and Use coach\u2019s in that week', B, [['owner', 8, 195, 'alone'], ['coach', 6, 180, 'on'], ['his', 8]], '182.5 180 182.5 185 187.5 190 192.5 117.5'],
  // A lift the plan names no load for, and a number for this week alone: what is lifted there moves that number, and the others stay without.
  ...[[['plus', 100], '105', ' | stands at 100, from this week on'], [['off', 1], '90', ' | off 100, from this week on'], [['carry', 110], '110', ' | offered'], [['weight', 110], '110', '']].map(([x, lb, say]) => ['no load in the plan, 100 for this week alone, and then ' + x.join(' '), B, [['climb', Array(12).fill(0)], ['owner', 6, 100, 'alone'], x], '0 ' + lb + ' 0 0 0 0 0 0' + say]),
  ['a week\u2019s own number and the line under it set in kilos, and then, in pounds, one for this week alone: the other stays', B, [['kg'], ['owner', 8, 52.5, 'alone'], ['owner', 6, 50, 'on'], ['lb'], ['owner', 6, 90, 'alone']], '182.5 90 112.5 70 115 115 117.5 72.5'],
  ['a note this page cannot read is none', B, [['note', 6, { of: 0.5, next: 187.5 }], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 200 202.5 122.5'],
  ['nor is a plain 0', B, [['note', 6, 0], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 200 202.5 122.5'],
  ['a step in the line set in kilos, this week by itself, and 190 in pounds: 5 more on both sides of it', B, [['kg'], ['owner', 7, 45, 'on'], ['owner', 6, 60, 'alone'], ['lb'], ['owner', 6, 190, 'on']], '182.5 190 105 105 107.5 107.5 110 65'],
  ['trained as planned in a week by itself before a lower stretch: nothing to carry on', B, [['owner', 7, 100, 'on'], ['owner', 6, 132.5, 'alone'], ['carry', 132.5]], '182.5 132.5 100 102.5 102.5 105 105 65 | not offered'],
  // \u2500\u2500 A week changed for itself before the page kept the note, or by an older page: a week of the plan \u2500\u2500
  ['160 alone from before the note: no +5 in it', B, [['owner', 6, 160, 'alone'], ['unmark'], ['plus', 185]], '182.5 160 187.5 190 192.5 195 197.5 120 | stands at 160, no offer'],
  ['the same: the 10% off', B, [['owner', 6, 160, 'alone'], ['unmark'], ['off', 1]], '182.5 145 172.5 175 177.5 180 182.5 110 | off 160, from this week on'],
  // other repetitions in that week: 180 for six is as much as 185 for five, and the others stay
  ['150 for eight in a week of the plan, then 180 for six from now on', B, [['owner', 6, 150, 'alone', { count: '8' }], ['unmark'], ['owner', 6, 180, 'on', { count: '6' }]], '182.5 180 187.5 190 192.5 195 197.5 120'],
  ['his light week of 100 for ten, then 180 for six from now on', B, [['weeks', { 6: 100 }, 0, { reps: 10 }], ['unmark'], ['owner', 6, 180, 'on', { count: '6' }]], '182.5 180 187.5 190 192.5 195 197.5 120'],
  ['a light week of the plan, of which the owner has changed the sets alone: it goes along', B, [['raw', { 8: 100 }], ['owner', 8, 100, 'alone', { sets: '4' }], ['owner', 6, 190, 'on']], '182.5 190 192.5 105 197.5 200 202.5 122.5'],
  // Changes "from this week on" alone, as most programmes only ever know them.
  ['a light lift taken down, brought back and raised', B, [['climb', [45, 45, 45, 45, 45, 45, 45, 45, 45, 45, 45, 27.5]], ['owner', 6, 30, 'on'], ['owner', 6, 45, 'on'], ['owner', 6, 65, 'on']], '45 65 65 67.5 67.5 70 70 42.5'],
  ['the last two weeks a plate up, +5 three times, and the Coach\u2019s 80', B, [['climb', [37.5, 40, 42.5, 45, 47.5, 50, 52.5, 55, 57.5, 60, 62.5, 37.5]], ['owner', 10, 62.5, 'on'], ['plus', 50], ['plus', 55], ['plus', 60], ['coach', 6, 80]], '47.5 80 82.5 85 87.5 92.5 95 57.5 | stands at 50, from this week on | stands at 55, from this week on | stands at 60, from this week on'],
  // He writes every week anew, and from week 8 on the owner's own numbers stand: what he wrote before them is his line, not two weeks by themselves
  ['the owner\u2019s 150 from week 8 on, he writes every week anew, and then 185 from now on', B, [['owner', 8, 150, 'on'], ['weeks', { 6: 170, 7: 172.5, 8: 175, 9: 177.5, 10: 180, 11: 182.5, 12: 110 }], ['owner', 6, 185, 'on']], '182.5 185 187.5 165 167.5 170 172.5 105'],
  ['the same, and the +5 a week later', B, [['owner', 8, 150, 'on'], ['weeks', { 6: 170, 7: 172.5, 8: 175, 9: 177.5, 10: 180, 11: 182.5, 12: 110 }], ['now', 7], ['plus', 170]], '182.5 170 175 152.5 155 157.5 160 97.5 | stands at 172.5, from this week on'],
  ['the owner\u2019s 210 from week 8 on, he writes every week anew, and then the Coach\u2019s 180', B, [['owner', 8, 210, 'on'], ['weeks', { 6: 170, 7: 172.5, 8: 175, 9: 177.5, 10: 180, 11: 182.5, 12: 110 }], ['coach', 6, 180]], '182.5 180 182.5 220 222.5 225 227.5 137.5'],
  // He writes all the weeks lower, and the owner has 190 from week 8 on: the two weeks before it are what he has just said
  ...[['coach', 6, 150], ['owner', 6, 150, 'on']].map((x) => ['he writes them all lower, the owner\u2019s 190 from week 8 on, and then ' + x.join(' '), B, [['weeks', { 6: 130, 7: 132.5, 8: 132.5, 9: 135, 10: 135, 11: 137.5, 12: 85 }], ['owner', 8, 190, 'on'], x], '182.5 150 152.5 190 192.5 192.5 197.5 122.5']),
  ['the same, and the +5 a week later', B, [['weeks', { 6: 130, 7: 132.5, 8: 132.5, 9: 135, 10: 135, 11: 137.5, 12: 85 }], ['owner', 8, 190, 'on'], ['now', 7], ['plus', 130]], '182.5 130 135 192.5 195 195 200 125 | stands at 132.5, from this week on'],
  // The same with the owner's own from next week on. No +5 on 130 there: the plan had more last week, and has more next week
  ...[['plus', 130], ['coach', 6, 150], ['off']].map((x, i) => ['the owner\u2019s 190 from week 7 on, he writes them all lower, and then ' + x.join(' '), B, [['raw', { 5: 130 }], ['owner', 7, 190, 'on'], ['weeks', { 6: 130, 7: 132.5, 8: 132.5, 9: 135, 10: 135, 11: 137.5, 12: 85 }], x], ['130 135 195 197.5 200 202.5 205 125 | stands at 130, from this week on', '130 150 190 192.5 195 197.5 200 122.5', '130 117.5 177.5 180 182.5 185 187.5 115 | off 130'][i]]),
  ['the owner\u2019s 190 from week 7 on, he writes them all, this week light, and then 5 more on next week\u2019s 190', B, [['owner', 7, 190, 'on'], ['weeks', { 6: 130, 7: 187.5, 8: 190, 9: 192.5, 10: 195, 11: 197.5, 12: 120 }], ['plus', 190]], '182.5 130 195 197.5 200 202.5 205 125 | stands at 190, from next week on'],
  // 180 from week 10 on is the level again: nothing after the 187.5 goes over it but by what is typed
  ['the owner\u2019s 150, the Coach\u2019s 180 from week 10 on, and then 187.5', B, [['owner', 6, 150, 'on'], ['coach', 10, 180], ['owner', 6, 187.5, 'on']], '182.5 187.5 187.5 187.5 187.5 187.5 190 115'],
  // What is typed from this week on is said of all of them, by the same pounds or, beyond a quarter, the same share: also of a stretch the owner has set before.
  ['140 from week 7 on, 180 from week 10 on, and then 120', B, [['owner', 7, 140, 'on'], ['owner', 10, 180, 'on'], ['owner', 6, 120, 'on']], '182.5 120 90 92.5 92.5 117.5 117.5 72.5'],
  ['230 from week 7 on, 200 from week 10 on, and then 260', B, [['owner', 7, 230, 'on'], ['owner', 10, 200, 'on'], ['owner', 6, 260, 'on']], '182.5 260 322.5 327.5 330 280 285 172.5'],
  ['the owner\u2019s 130, the Coach\u2019s 160 from week 9 on, and then 185', B, [['owner', 6, 130, 'on'], ['coach', 9, 160], ['owner', 6, 185, 'on']], '182.5 185 185 185 185 185 185 112.5'],
  // he writes every week anew, near the line, and the last one comes out as it was: that is his line, no stretch before a week he left
  ...[[['weight', 80]], [['now', 7], ['plus', 90]]].map((x, i) => ['he writes them all, the last as it was, under the owner\u2019s: ' + x[x.length - 1].join(' '), B, [['climb', [95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 57.5]], ['owner', 6, 100, 'on'], ['weeks', { 6: 90, 7: 90, 8: 92.5, 9: 92.5, 10: 92.5, 11: 95, 12: 57.5 }], ['his', 6], ...x], ['95 80 80 82.5 82.5 82.5 85 52.5', '95 90 95 97.5 97.5 97.5 100 60 | stands at 90, from this week on'][i]]),
  // The weeks from the next one on were moved first, and this one is then brought to them: the last number is one for them all
  ['next week on 170, 167.5 this week, and then 172.5', B, [['owner', 7, 170, 'on'], ['owner', 6, 167.5, 'alone'], ['owner', 6, 172.5, 'on']], '182.5 172.5 175 177.5 180 182.5 185 112.5'],
  ...[['owner', 6, 155, 'on'], ['weight', 155], ['coach', 6, 155]].map((x) => ['the Coach writes next week on anew, then this one, and then 155 by ' + x[0], B, [['weeks', LATER], ['weeks', { 6: 150 }], x], '182.5 155 157.5 160 162.5 165 167.5 122.5']),
  ['the Coach writes next week on anew, then this one, and only the sets change', B, [['weeks', LATER], ['weeks', { 6: 150 }], ['owner', 6, 150, 'on', { sets: 4 }]], '182.5 150 152.5 155 157.5 160 162.5 120'],
  ['the Coach\u2019s 170 from next week on, 170 this week too, and then 175', B, [['coach', 7, 170], ['coach', 6, 170, 'alone'], ['owner', 6, 175, 'on']], '182.5 175 177.5 180 182.5 185 187.5 115'],
  // on a lift that goes up ten a week, next week's weight tried this week is still one of its own
  ['ten more a week, next week\u2019s 310 this week alone, and then 315', B, [['climb', [250, 260, 270, 280, 290, 300, 310, 320, 330, 340, 350, 210]], ['owner', 6, 310, 'alone'], ['owner', 6, 315, 'on']], '290 315 325 335 345 355 365 220'],
  // What he writes in several calls is what he would have written in one: the weeks to come are his line.
  ['the Coach writes the rest one week at a time, and then the +5', B, [...[6, 7, 8, 9, 10, 11].map((n) => ['weeks', { [n]: 135 + 2.5 * n }]), ['now', 7], ['plus', 150]], '182.5 150 155 157.5 160 162.5 165 122.5 | stands at 152.5, from this week on'],
  ['the Coach writes the rest in three calls, and then the +5', B, [['weeks', { 6: 150, 7: 152.5, 8: 155 }], ['weeks', { 9: 157.5, 10: 160 }], ['weeks', { 11: 162.5 }], ['now', 7], ['plus', 150]], '182.5 150 155 157.5 160 162.5 165 122.5 | stands at 152.5, from this week on'],
  // but a week he made lighter as it came, three weeks running, is one of its own each time
  ['the Coach makes this week lighter, three weeks running, and then 190', B, [['weeks', { 6: 150 }], ['now', 7], ['weeks', { 7: 152.5 }], ['now', 8], ['weeks', { 8: 155 }], ['owner', 8, 195, 'on']], '182.5 150 152.5 195 197.5 200 202.5 122.5'],
  // A deload that becomes a working week had no place on the line: 120 was the load of its deload.
  ['the last week, a deload, becomes a test at 205: the next round has it so', B, [['weeks', { 12: 205 }, false, null, { 12: 'TEST' }], ['round']], '182.5 185 187.5 190 192.5 195 197.5 205'],
  ['the last week, a deload, becomes a test at 205, and then 140 from now on', B, [['weeks', { 12: 205 }, false, null, { 12: 'TEST' }], ['owner', 6, 140, 'on']], '182.5 140 142.5 145 147.5 150 152.5 160'],
  ['a deload in the middle becomes a working week, and then 5 more', B, [['dl', 8, 120], ['weeks', { 8: 190 }, false, null, { 8: 'BASE' }], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 200 202.5 122.5'],
  // The next round. A light week of the plan is one again, also where it had a number of its own; the others go back to the line. A first week lower than the second starts level with it.
  ...['owner', 'coach'].map((who) => ['a light week of the plan, 130 there alone by the ' + who + ', and the next round', B, [['raw', { 8: 145 }], [who, 8, 130, 'alone'], ['round']], '182.5 185 187.5 145 192.5 195 197.5 120']),
  ['a first week of its own, 180 from the second on, and the next round', B, [['now', 1], ['all'], ['owner', 1, 100, 'alone'], ['now', 2], ['owner', 2, 180, 'on'], ['round']], '172.5 180 182.5 185 187.5 190 192.5 195 197.5 200 202.5 122.5'],
  ['a week of its own, less from the week after it on, and the next round', B, [['now', 8], ['owner', 8, 120, 'alone'], ['now', 9], ['owner', 9, 162.5, 'on'], ['round']], '182.5 185 187.5 190 162.5 165 167.5 102.5'],
  ['a start that was too low, put right from week 2 on, and the next round', B, [['climb', 100, 2.5], ['now', 2], ['all'], ['owner', 2, 135, 'on'], ['did', 155], ['round']], '140 140 142.5 147.5 150 152.5 157.5 160 162.5 167.5 170 172.5'],
  ['the same by the Coach', B, [['climb', 100, 2.5], ['now', 2], ['all'], ['coach', 2, 135, 'on'], ['did', 155], ['round']], '140 140 142.5 147.5 150 152.5 157.5 160 162.5 167.5 170 172.5'],
  ['the same in weeks he writes anew', B, [['climb', 100, 2.5], ['now', 2], ['all'], ['weeks', { 2: 135, 3: 137.5, 4: 142.5, 5: 145, 6: 147.5, 7: 152.5, 8: 155, 9: 157.5, 10: 162.5, 11: 165, 12: 167.5 }], ['did', 155], ['round']], '140 140 142.5 147.5 150 152.5 157.5 160 162.5 167.5 170 172.5'],
  ['a light lift, a tap of +5 in week 2, and the next round', B, [['climb', [35, 37.5, 40, 42.5, 45, 47.5, 50, 52.5, 55, 57.5, 60, 30]], ['now', 2], ['all'], ['plus', 37.5], ['did', 60], ['round']], '55 67.5 70 75 77.5 82.5 87.5 90 95 97.5 102.5 52.5 | stands at 37.5, from this week on'],
  ['a light first week, a tap of +5 in week 2, and the next round', B, [['climb', [80, 102.5, 105, 107.5, 110, 112.5, 115, 117.5, 120, 122.5, 125, 65]], ['now', 2], ['all'], ['plus', 102.5], ['did', 130], ['round']], '117.5 117.5 120 122.5 125 127.5 130 132.5 135 137.5 140 72.5 | stands at 102.5, from this week on'],
  // What a lift stands at: a workout saved last week as the plan had it is no reason to stand higher than the plan does from this week on. The +5 was offered on last week's 182.5 and undid the lowering, 10% off made 167.5 of the 150.
  ...['owner', 'coach'].map((who) => ['last week\u2019s 182.5 saved, 150 from this week on by the ' + who + ': no +5', B, [['saved', 182.5], [who, 6, 150, 'on'], ['offer']], '182.5 150 152.5 155 157.5 160 162.5 97.5 | stands at 150, no offer']),
  ['a light week saved as it was typed, 100 from this week on: no +5', B, [['now', 5], ['owner', 5, 120, 'alone'], ['now', 6], ['saved', 120], ['owner', 6, 100, 'on'], ['offer']], '120 100 102.5 102.5 105 105 107.5 65 | stands at 100, no offer'],
  ['last week\u2019s 182.5 saved, 150 from this week on, and 10% off', B, [['saved', 182.5, 1, 8], ['saved', 180, 2, 8], ['owner', 6, 150, 'on'], ['off', 1]], '182.5 135 137.5 140 142.5 145 147.5 87.5 | off 150, from this week on'],
  ...['owner', 'coach'].map((who) => ['182.5 saved, then 150 from that same week on by the ' + who + ': no +5 the week after', B, [['saved', 182.5, 0], [who, 6, 150, 'on'], ['week'], ['offer']], '182.5 150 152.5 155 157.5 160 162.5 97.5 | stands at 152.5, no offer']),
  ['175 from this week on by the owner, a small step down: no +5', B, [['saved', 182.5], ['owner', 6, 175, 'on'], ['offer']], '182.5 175 177.5 180 182.5 185 187.5 115 | stands at 175, no offer'],
  ['the Coach\u2019s 200 from this week on, and the owner takes it down to 170', B, [['saved', 182.5], ['weight', 200], ['owner', 6, 170, 'on'], ['offer']], '182.5 170 172.5 175 177.5 180 182.5 110 | stands at 170, no offer'],
  // a workout over the plan that was brought down before it stands for itself
  ['150 from last week on, and 165 lifted: the +5 is on that', B, [['saved', 180, 2], ['now', 5], ['owner', 5, 150, 'on'], ['now', 6], ['saved', 165], ['offer']], '150 152.5 155 157.5 160 162.5 165 100 | stands at 165, +5 to 170 from this week on'],
  ['the Coach\u2019s 150 from this week on, and 165 lifted this week', B, [['saved', 182.5], ['weight', 150], ['saved', 165, 0], ['offer']], '182.5 150 152.5 155 157.5 160 162.5 97.5 | stands at 165, no offer'],
  ['the Coach\u2019s 140 from this week on, and 182.5 lifted all the same: nothing more this week', B, [['saved', 182.5], ['weight', 140], ['saved', 182.5, 0], ['offer']], '182.5 140 142.5 145 147.5 150 152.5 92.5 | stands at 182.5, no offer'],
  ['and the week after: the +5 is on what was lifted', B, [['saved', 182.5], ['weight', 140], ['saved', 182.5, 0], ['week'], ['offer']], '182.5 140 142.5 145 147.5 150 152.5 92.5 | stands at 182.5, +5 to 187.5 from this week on'],
  // A plan in waves, and one with fewer pounds for more repetitions: done as they had it, the lift stands at what they have this week. The +5 there wrote 165 into the light week and 220 into the heavy one after it.
  ['heavy and light weeks by turns: no +5 in a light one', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['saved', 160], ['offer']], '160 120 160 120 160 120 160 100 | stands at 120, no offer'],
  ['three weeks up and one back: no +5 in the week back', B, [['climb', [150, 160, 170, 160, 170, 145, 165, 175, 150, 170, 180, 110]], ['saved', 170], ['offer']], '170 145 165 175 150 170 180 110 | stands at 145, no offer'],
  ['210 for three, then 170 for eight: no +5 on the 210', B, [['climb', [200, 202.5, 205, 207.5, 210, 170, 172.5, 175, 177.5, 180, 182.5, 110], 0, [3, 3, 3, 3, 3, 8, 8, 8, 8, 8, 8, 8]], ['saved', 210], ['offer']], '210 170 172.5 175 177.5 180 182.5 110 | stands at 170, no offer'],
  // what was lifted this week over this week's plan stands for itself, though the plan had gone up by as much the week before
  ['80 clean last week, up from 75, and 85 lifted this week over its 80: nothing is offered any more', B, [['climb', [75, 75, 75, 75, 80, 80, 80, 80, 80, 80, 80, 50]], ['saved', 80], ['saved', 85, 0], ['offer']], '80 80 80 80 80 80 80 50 | stands at 85, no offer'],
  // Light and heavy weeks by turns are the plan: a new number in a light one moves all by as much.
  ['heavy and light by turns, up: 10 more from the second week on', B, [['climb', [95, 72.5, 100, 77.5, 105, 80, 110, 85, 115, 87.5, 120, 55], 0, [6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 6]], ['now', 2], ['owner', 2, 82.5, 'on'], ['all']], '95 82.5 110 87.5 115 90 120 95 125 97.5 130 60'],
  ['the same in the web\u2019s Routines', B, [['climb', [95, 72.5, 100, 77.5, 105, 80, 110, 85, 115, 87.5, 120, 55], 0, [6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 6]], ['now', 2], ['web', 2, 82.5, 'on'], ['all']], '95 82.5 110 87.5 115 90 120 95 125 97.5 130 60'],
  ['the same, and 10% off in the second week', B, [['climb', [95, 72.5, 100, 77.5, 105, 80, 110, 85, 115, 87.5, 120, 55], 0, [6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 6]], ['now', 2], ['saved', 95, 1, 8], ['off', 1], ['all']], '95 65 92.5 70 97.5 72.5 102.5 77.5 107.5 80 112.5 52.5 | off 72.5, from this week on'],
  ['light and heavy by turns, a light lift: 5 more from the first week on', B, [['climb', [35, 50, 42.5, 60, 50, 70, 57.5, 80, 65, 90, 72.5, 55], 0, [10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6]], ['now', 1], ['owner', 1, 40, 'on'], ['all']], '40 55 47.5 65 55 75 62.5 85 70 95 77.5 60'],
  ['heavy and light by turns, down: 5 more from the last light week on', B, [['climb', [120, 87.5, 115, 85, 110, 80, 105, 77.5, 100, 72.5, 95, 55], 0, [6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 6]], ['now', 10], ['owner', 10, 77.5, 'on'], ['all']], '120 87.5 115 85 110 80 105 77.5 100 77.5 100 57.5'],
  // by turns with the same repetitions, a quarter apart; more than the heavy ones have is no measure for them
  ['heavy and light by turns, five each: 100 from a heavy week on by the Coach', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['now', 5], ['coach', 5, 100, 'on'], ['all']], '160 120 160 120 100 75 100 75 100 75 100 62.5'],
  ['the same by the owner, and from a light one: 75', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['now', 4], ['owner', 4, 75, 'on'], ['all']], '160 120 160 75 100 75 100 75 100 75 100 62.5'],
  ['the same: 155 from a light one on is no 207.5 for the heavy ones', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['now', 4], ['coach', 4, 155, 'on'], ['all']], '160 120 160 155 160 155 160 155 160 155 160 100'],
  ['the same, 100 from week 9 on, and then 100 from this week on', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['now', 5], ['owner', 9, 100, 'on'], ['owner', 5, 100, 'on'], ['all']], '160 120 160 120 100 75 100 75 100 75 100 62.5'],
  ['sixes and tens by turns, coming down: 27.5 less for all', B, [['climb', [125, 85, 115, 77.5, 105, 70, 95, 62.5, 85, 55, 75, 50], 0, [6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 10]], ['work', 12, 50], ['now', 3], ['owner', 3, 87.5, 'on'], ['all']], '125 85 87.5 50 77.5 42.5 67.5 35 57.5 27.5 47.5 22.5'],
  ['a plan that comes down with light weeks just under four fifths: 165 for 275 is 0.6 of them all', B, [['climb', [285, 225, 275, 215, 265, 207.5, 255, 200, 245, 192.5, 235, 185]], ['work', 12, 185], ['now', 3], ['web', 3, 165, 'on'], ['all']], '285 225 165 130 160 125 152.5 120 147.5 115 140 110'],
  ['a light lift whose second block starts lower, and the owner has the first as low: all go along', B, [['climb', [35, 40, 45, 50, 55, 60, 65, 70, 52.5, 57.5, 62.5, 40]], ['owner', 6, 45, 'on'], ['owner', 9, 52.5, 'on'], ['owner', 6, 60, 'on'], ['all']], '35 40 45 50 55 60 67.5 72.5 70 80 90 57.5'],
  // the repetitions change with the load, over a step the owner has made before: every week goes along, by its own repetitions
  ['100 from week 9 on, eights from week 11 on, and then 130 for twelve from this week on', B, [['owner', 9, 100, 'on'], ['owner', 11, 105, 'on', { count: '8' }], ['owner', 6, 130, 'on', { count: '12' }]], '182.5 130 132.5 132.5 70 72.5 87.5 60'],
  ['the same with the eights first', B, [['owner', 9, 100, 'on', { count: '8' }], ['owner', 10, 102.5, 'on', { count: '5' }], ['owner', 6, 130, 'on', { count: '12' }]], '182.5 130 132.5 132.5 85 72.5 72.5 57.5'],
  ['triples from week 10 on, 150 from week 7 on, and then 150 for four from this week on', B, [['owner', 10, 195, 'on', { count: '3' }], ['owner', 7, 150, 'on'], ['owner', 6, 150, 'on', { count: '4' }]], '182.5 150 152.5 155 157.5 152.5 155 95'],
  ['two rows, the second in eights, 100 from week 9 on, and then 130 for twelve from this week on', B, [['two', 0.8, 8], ['coach', 9, 100, 'on'], ['coach', 6, 130, 'on', { reps: 12 }]], '182.5+145 130+102.5 132.5+105 132.5+105 70+55 72.5+55 72.5+57.5 52.5+35'],
  ['steps of five, 192.5 for week 10 alone by the Coach, and then 90 for all weeks', B, [['climb', 140, 5], ['weeks', { 10: 192.5 }], ['owner', 6, 90, 'on', { climb: 'hold' }]], '160 90 90 90 90 92.5 90 92.5'],
  // his line steps down in week 9 and climbs on
  ['his line a step lower from week 9 on, 200 from this week on for 140: every week goes by the share', B, [['climb', [180, 180, 180, 180, 190, 190, 195, 195, 155, 160, 165, 100]], ['owner', 6, 140, 'on'], ['owner', 9, 155, 'on'], ['owner', 6, 200, 'on'], ['all']], '180 180 180 180 190 200 202.5 202.5 222.5 225 235 142.5'],
  // two easy weeks of the plan side by side, and the first one's own number: nothing is changed
  ['two light weeks running, and their own number from this week on', B, [['raw', { 6: 130, 7: 130 }], ['owner', 6, 130, 'on']], '182.5 130 130 190 192.5 195 197.5 120'],
  // a light week of the plan right after a week of its own
  ['a week of its own and a light one right after it: 150 from there on, and then 190', B, [['weeks', { 6: 110 }], ['raw', { 7: 120 }], ['owner', 6, 150, 'on'], ['coach', 6, 190, 'on']], '182.5 190 125 195 197.5 200 202.5 122.5'],
  ['the same on a light lift that climbs fast', B, [['climb', [40, 45, 50, 30, 55, 60, 65, 40, 75, 80, 85, 50]], ['dl', 4, 30], ['dl', 8, 40], ['weeks', { 6: 35 }], ['raw', { 7: 40 }], ['owner', 6, 50, 'on'], ['coach', 6, 62.5, 'on'], ['all']], '40 45 50 30 55 62.5 42.5 42.5 77.5 82.5 87.5 52.5'],
  ['a week the owner has put at 100, and 190 again from the next one on: 120 from this week on goes for all', B, [['owner', 7, 100, 'on'], ['owner', 8, 190, 'on'], ['owner', 6, 120, 'on']], '182.5 120 65 122.5 122.5 127.5 127.5 77.5'],
  // three weeks up and an easy one, that nobody has named a deload: 5 more in one are 5 more for all, and 112.5 there is no more than 112.5 for a week that had less
  ['three weeks up and an easy one: 5 more from the easy one on', B, [['climb', [100, 105, 110, 85, 105, 110, 115, 90, 110, 115, 120, 95]], ['now', 4], ['owner', 4, 90, 'on'], ['all']], '100 105 110 90 110 115 120 95 115 120 125 100'],
  ['the same, 112.5 from the easy one on', B, [['climb', [100, 105, 110, 85, 105, 110, 115, 90, 110, 115, 120, 95]], ['now', 4], ['owner', 4, 112.5, 'on'], ['all']], '100 105 110 112.5 112.5 117.5 122.5 112.5 117.5 122.5 127.5 100'],
  ['one easy week, the only one: 5 more from it on', B, [['climb', [100, 105, 110, 85, 105, 110, 115, 117.5, 120, 122.5, 125, 75]], ['now', 4], ['owner', 4, 90, 'on'], ['all']], '100 105 110 90 110 115 120 122.5 125 127.5 130 77.5'],
  // The plan goes down by itself, or by the owner's hand: what was lifted over or under the plan before says nothing against it.
  ['light weeks by turns, and the heavy one lifted over its plan: no +5 in the light one', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['saved', 167.5], ['offer']], '160 120 160 120 160 120 160 100 | stands at 120, no offer'],
  ['the same, and 10% off in the light one', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['saved', 167.5, 1, 8], ['saved', 120, 2, 8], ['off', 1]], '160 107.5 147.5 107.5 147.5 107.5 147.5 92.5 | off 120, from this week on'],
  ['the heavy one lifted under its plan, and 10% off in the light one', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['saved', 152.5, 1, 8], ['saved', 120, 2, 8], ['off', 1]], '160 107.5 147.5 107.5 147.5 107.5 147.5 92.5 | off 120, from this week on'],
  ['fives and eights by turns, the fives lifted over their plan: no +5 on the eights', B, [['climb', [185, 175, 185, 175, 185, 175, 185, 175, 185, 175, 185, 110], 0, [5, 8, 5, 8, 5, 8, 5, 8, 5, 8, 5, 5]], ['saved', 192.5], ['offer']], '185 175 185 175 185 175 185 110 | stands at 175, no offer'],
  ['a light week right after a deload, by turns: no +5 there', B, [['climb', [160, 120, 160, 120, 160, 100, 120, 160, 120, 160, 120, 100]], ['dl', 6, 100], ['saved', 167.5], ['offer']], '160 100 120 160 120 160 120 100 | stands at 120, no offer'],
  ['190 lifted over the plan, then 170 from this week on by the owner: no +5', B, [['saved', 190], ['owner', 6, 170, 'on'], ['offer']], '182.5 170 172.5 175 177.5 180 182.5 110 | stands at 170, no offer'],
  ['172.5 lifted under the plan, 130 from this week on, and 10% off', B, [['saved', 172.5, 1, 8], ['saved', 172.5, 2, 8], ['owner', 6, 130, 'on'], ['off', 1]], '182.5 117.5 120 120 122.5 125 127.5 77.5 | off 130, from this week on'],
  ['190 lifted over the plan, then the Coach\u2019s 150 from this week on: no +5', B, [['saved', 190], ['coach', 6, 150, 'on'], ['offer']], '182.5 150 152.5 155 157.5 160 162.5 97.5 | stands at 150, no offer'],
  ['a deload, then a step back that climbs over it again: no +5 on what was lifted before it', B, [['climb', [140, 145, 150, 155, 160, 110, 150, 155, 160, 165, 170, 120]], ['dl', 6, 110], ['saved', 160], ['offer']], '160 110 150 155 160 165 170 120 | stands at 150, no offer'],
  ['a deload, and the owner\u2019s 150 from the week after it on: no +5', B, [['dl', 6, 110], ['saved', 182.5], ['owner', 7, 150, 'on'], ['offer']], '182.5 110 150 152.5 155 157.5 160 97.5 | stands at 150, no offer'],
  ['a deload, and the Coach\u2019s 150 from the week after it on: no +5', B, [['dl', 6, 110], ['saved', 182.5], ['coach', 7, 150, 'on'], ['offer']], '182.5 110 150 152.5 155 157.5 160 97.5 | stands at 150, no offer'],
  ['200 saved last week, over the plan: the +5 is on that', B, [['saved', 200], ['offer', 1]], '182.5 205 207.5 210 212.5 215 217.5 132.5 | stands at 200, +5 to 205 from this week on'],
  // What the fourth independent read found on page 20261230-25: the week's own number was kept as a share of the week next door, and read off the weeks around it.
  ['two up and an easy one: 145 for this week alone, then 160 from it on is 5 more for all', B, [['now', 5], ['all'], ['climb', UP2], ['owner', 5, 145, 'alone'], ['owner', 5, 160, 'on']], '150 152.5 122.5 152.5 160 130 160 162.5 132.5 162.5 165 112.5'],
  ['the same, then 150: 5 less for all', B, [['now', 5], ['all'], ['climb', UP2], ['owner', 5, 145, 'alone'], ['owner', 5, 150, 'on']], '150 152.5 122.5 152.5 150 120 150 152.5 122.5 152.5 155 107.5'],
  ['the same in week 8', B, [['now', 8], ['all'], ['climb', UP2], ['owner', 8, 147.5, 'alone'], ['owner', 8, 162.5, 'on']], '150 152.5 122.5 152.5 155 125 155 162.5 132.5 162.5 165 112.5'],
  ['two up and an easy one, in bigger steps', B, [['now', 5], ['all'], ['climb', [150, 157.5, 130, 155, 162.5, 135, 160, 167.5, 140, 165, 172.5, 115]], ['owner', 5, 150, 'alone'], ['owner', 5, 165, 'on']], '150 157.5 130 155 165 137.5 162.5 170 142.5 167.5 175 117.5'],
  ['a heavy week lowered for itself and put back, then 5 more: 5 more for all', B, [['now', 5], ['all'], ['climb', TURN], ['owner', 5, 150, 'alone'], ['owner', 5, 170, 'alone'], ['owner', 5, 175, 'on']], '160 120 165 122.5 175 132.5 180 135 185 140 190 112.5'],
  ['the same where the heavy weeks are alike', B, [['now', 5], ['all'], ['climb', FLAT2], ['owner', 5, 140, 'alone'], ['owner', 5, 160, 'alone'], ['owner', 5, 165, 'on']], '160 120 160 120 165 125 165 125 165 125 165 102.5'],
  ['the same at the top of a block', B, [['now', 4], ['all'], ['climb', BLOCK4], ['owner', 4, 150, 'alone'], ['owner', 4, 165, 'alone'], ['owner', 4, 170, 'on']], '150 155 160 170 160 167.5 175 182.5 170 180 190 127.5'],
  ['a heavy week lowered for itself and put back is no week of its own in the next round', B, [['now', 5], ['all'], ['climb', TURN], ['owner', 5, 150, 'alone'], ['owner', 5, 170, 'alone'], ['round']], '160 120 165 122.5 170 127.5 175 130 180 135 185 110'],
  ['by turns: 140 for a heavy week alone, then 155 from it on is 5 less for all', B, [['now', 5], ['all'], ['climb', FLAT2], ['owner', 5, 140, 'alone'], ['owner', 5, 155, 'on']], '160 120 160 120 155 115 155 115 155 115 155 97.5'],
  ['by turns: 150 for a heavy week alone, then its own 160 from it on: all as it was', B, [['now', 5], ['all'], ['climb', FLAT2], ['owner', 5, 150, 'alone'], ['owner', 5, 160, 'on']], '160 120 160 120 160 120 160 120 160 120 160 100'],
  ['the same with 130', B, [['now', 5], ['all'], ['climb', FLAT2], ['owner', 5, 130, 'alone'], ['owner', 5, 160, 'on']], '160 120 160 120 160 120 160 120 160 120 160 100'],
  ['by turns: 130 for a heavy week alone is that week\u2019s, and the next round has 160 there again', B, [['now', 5], ['all'], ['climb', FLAT2], ['owner', 5, 130, 'alone'], ['round']], '160 120 160 120 160 120 160 120 160 120 160 100'],
  ['by turns and climbing: 140 for a heavy week alone, then its own 170 from it on', B, [['now', 5], ['all'], ['climb', TURN5], ['owner', 5, 140, 'alone'], ['owner', 5, 170, 'on']], '160 120 165 125 170 127.5 175 132.5 180 135 185 100'],
  ['by turns and climbing: 140 for a light week alone, then 132.5 from it on is 5 more for all', B, [['now', 6], ['all'], ['climb', TURN5], ['owner', 6, 140, 'alone'], ['owner', 6, 132.5, 'on']], '160 120 165 125 170 132.5 180 137.5 185 140 190 102.5'],
  ['the top of a block: 150 for it alone, then 160 from it on is 5 less for all', B, [['now', 4], ['all'], ['climb', BLOCK4], ['owner', 4, 150, 'alone'], ['owner', 4, 160, 'on']], '150 155 160 160 150 157.5 165 172.5 160 170 180 122.5'],
  ['the top week before a taper: 175 for it alone, then 180 from it on is 10 less for all', B, [['now', 9], ['all'], ['climb', [150, 155, 160, 165, 170, 175, 180, 185, 190, 170, 150, 100]], ['owner', 9, 175, 'alone'], ['owner', 9, 180, 'on']], '150 155 160 165 170 175 180 185 180 160 140 92.5'],
  ['by turns: 150 for a heavy week alone, its 170 lifted after all: nothing to carry forward', B, [['now', 5], ['all'], ['climb', TURN], ['owner', 5, 150, 'alone'], ['carry', 170]], '160 120 165 122.5 150 127.5 175 130 180 135 185 110 | not offered'],
  ['a plan that comes down a plate a week, lifted as planned: no +5', B, [['climb', [185, 182.5, 180, 177.5, 175, 172.5, 170, 167.5, 165, 162.5, 160, 110]], ['saved', 175], ['offer', 1]], '175 172.5 170 167.5 165 162.5 160 110 | stands at 172.5, no offer'],
  ['a plate up and down by turns, lifted as planned: no +5 in the lighter week', B, [['climb', [100, 97.5, 100, 97.5, 100, 97.5, 100, 97.5, 100, 97.5, 100, 70]], ['saved', 100], ['offer', 1]], '100 97.5 100 97.5 100 97.5 100 70 | stands at 97.5, no offer'],
  ['a plan that comes down two plates a week, lifted a plate under it: no +5', B, [['climb', [205, 200, 195, 190, 185, 180, 175, 170, 165, 160, 155, 110]], ['saved', 182.5], ['offer', 1]], '185 180 175 170 165 160 155 110 | stands at 180, no offer'],
  ['120 for twelve from week 9 on, then 100 typed for 185 and put right: week 9 as typed', B, [['owner', 9, 120, 'on', { count: '12' }], ['owner', 6, 100, 'on'], ['owner', 6, 185, 'on']], '182.5 185 187.5 190 120 122.5 122.5 90'],
  ['140 from week 9 on, then 100 typed for 185 and put right', B, [['owner', 9, 140, 'on'], ['owner', 6, 100, 'on'], ['owner', 6, 185, 'on']], '182.5 185 187.5 190 140 142.5 142.5 87.5'],
  ['140 from week 9 on, then 15 down and up again twice', B, [['owner', 9, 140, 'on'], ['owner', 6, 170, 'on'], ['owner', 6, 185, 'on'], ['owner', 6, 170, 'on'], ['owner', 6, 185, 'on']], '182.5 185 187.5 190 140 142.5 142.5 87.5'],
  ['three easier weeks of the Coach\u2019s, then 100 typed for 185 and put right', B, [['weeks', { 7: 140, 8: 142.5, 9: 145 }], ['owner', 6, 100, 'on'], ['owner', 6, 185, 'on']], '182.5 185 140 142.5 145 195 197.5 120'],
  ['a step down in the Coach\u2019s plan, then 100 typed for 185 and put right', B, [['climb', [172.5, 175, 177.5, 180, 182.5, 185, 187.5, 190, 140, 142.5, 145, 120]], ['owner', 6, 100, 'on'], ['owner', 6, 185, 'on']], '182.5 185 187.5 190 140 142.5 145 120'],
  ['220 from week 10 on, then 100 typed for 185 and put right', B, [['owner', 10, 220, 'on'], ['owner', 6, 100, 'on'], ['owner', 6, 185, 'on']], '182.5 185 187.5 190 192.5 220 222.5 135'],
  ['180 for this week alone, then 150 for ten from next week on, then this week\u2019s own 185: next week stays', B, [['owner', 6, 180, 'alone'], ['owner', 7, 150, 'on', { count: '10' }], ['owner', 6, 185, 'on']], '182.5 185 150 152.5 155 157.5 160 110'],
  ['the same, the two typed the other way round', B, [['owner', 7, 150, 'on', { count: '10' }], ['owner', 6, 180, 'alone'], ['owner', 6, 185, 'on']], '182.5 185 150 152.5 155 157.5 160 110'],
  ['175 for this week alone, then 150 from next week on, then this week\u2019s own 185', B, [['owner', 6, 175, 'alone'], ['owner', 7, 150, 'on'], ['owner', 6, 185, 'on']], '182.5 185 150 152.5 155 157.5 160 97.5'],
  ['170 for this week alone, then 220 from next week on, then 180 from this week on is 5 less for all', B, [['owner', 6, 170, 'alone'], ['owner', 7, 220, 'on'], ['owner', 6, 180, 'on']], '182.5 180 215 217.5 220 222.5 225 137.5'],
  ['by turns: 80 typed for a light week\u2019s 120 and put right: all as it was', B, [['climb', EVEN2], ['owner', 6, 80, 'on'], ['owner', 6, 120, 'on']], '160 120 160 120 160 120 160 120'],
  ['the same with 60', B, [['climb', EVEN2], ['owner', 6, 60, 'on'], ['owner', 6, 120, 'on']], '160 120 160 120 160 120 160 120'],
  ['the same with 200', B, [['climb', EVEN2], ['owner', 6, 200, 'on'], ['owner', 6, 120, 'on']], '160 120 160 120 160 120 160 120'],
  ['the same with 90, by the Coach', B, [['climb', EVEN2], ['coach', 6, 90], ['coach', 6, 120]], '160 120 160 120 160 120 160 120'],
  ['150 for week 8 alone, then 100 typed for 185 and put right: week 8 as typed', B, [['owner', 8, 150, 'alone'], ['owner', 6, 100, 'on'], ['owner', 6, 185, 'on']], '182.5 185 187.5 150 192.5 195 197.5 120'],
  ['the same with a missed digit', B, [['owner', 8, 150, 'alone'], ['owner', 6, 18.5, 'on'], ['owner', 6, 185, 'on']], '182.5 185 187.5 150 192.5 195 197.5 120'],
  ['230 for week 8 alone, then 130 typed for 185 and put right', B, [['owner', 8, 230, 'alone'], ['owner', 6, 130, 'on'], ['owner', 6, 185, 'on']], '182.5 185 187.5 230 192.5 195 197.5 120'],
  ['three up and an easy one: 125 for the easy week alone, and the same number from it on by the owner: nothing was typed', B, [['climb', EASY4], ['now', 4], ['owner', 4, 125, 'alone'], ['owner', 4, 125, 'on'], ['all']], '150 155 160 125 155 160 165 125 160 165 170 120'],
  ['the same, then 130 from it on', B, [['climb', EASY4], ['now', 4], ['owner', 4, 125, 'alone'], ['owner', 4, 130, 'on'], ['all']], '150 155 160 130 165 170 175 135 170 175 180 127.5'],
  ['the same by the Coach', B, [['climb', EASY4], ['now', 4], ['coach', 4, 125, 'alone'], ['coach', 4, 125], ['all']], '150 155 160 125 160 165 170 130 165 170 175 122.5'],
  ['the week before the easy one: 130 for itself, then its own 160 from it on: the easy week stays easy', B, [['climb', EASY4], ['now', 3], ['owner', 3, 130, 'alone'], ['owner', 3, 160, 'on'], ['all']], '150 155 160 120 155 160 165 125 160 165 170 120'],
  ['the same, then 165', B, [['climb', EASY4], ['now', 3], ['owner', 3, 130, 'alone'], ['owner', 3, 165, 'on'], ['all']], '150 155 165 125 160 165 170 130 165 170 175 122.5'],
  ['the same after a heavy try of 180', B, [['climb', EASY4], ['now', 3], ['owner', 3, 180, 'alone'], ['owner', 3, 160, 'on'], ['all']], '150 155 160 120 155 160 165 125 160 165 170 120'],
  ['the same in week 7', B, [['climb', EASY4], ['now', 7], ['owner', 7, 140, 'alone'], ['owner', 7, 170, 'on'], ['all']], '150 155 160 120 155 160 170 130 165 170 175 122.5'],
  ['195 lifted over the plan, and only a lighter day of the lift goes down: the +5 is offered', B, [['days', 0.8], ['pull', 6, 130], ['saved', 195], ['offer', 1]], '182.5 200 202.5 205 207.5 210 212.5 130 | stands at 195, +5 to 200 from this week on'],
  ['155 of the Coach\u2019s for this week, then in a second call a new line for the weeks after it, then 190 from now on', B, [['weeks', { 6: 155 }], ['weeks', { 7: 190, 8: 192.5, 9: 195, 10: 197.5, 11: 200 }], ['owner', 6, 190, 'on']], '182.5 190 195 197.5 200 202.5 205 122.5'],
];
// They share one page, put back to its start before each: with a page for each of them they took a minute.
const NAMED = HAND.filter(([name]) => !process.env.FP176_ONLY || new RegExp(process.env.FP176_ONLY).test('one week alone: ' + name)); let shared = null;
NAMED.forEach(([name, nm, steps, want], i) => serial('one week alone: ' + name, async () => {
  try {
    if (!shared) { shared = await open(seed()); await shared.page.evaluate(() => { const all = {}; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); all[k] = localStorage.getItem(k); } const was = JSON.stringify(all); window.__again = () => { localStorage.clear(); Object.entries(JSON.parse(was)).forEach(([k, v]) => localStorage.setItem(k, v)); _lsCache = {}; currentWeek = 6; window._routineScope = null; runnerSession = null; window._rtEdit = null; }; }); }
    await shared.page.evaluate(() => window.__again()); const got = await press(shared.page, nm, steps);
    if (got !== want) { let own; await using(seed(), async (app, p) => { own = await press(p, nm, steps); }); eq(got, want, J(steps) + (own === got ? '' : ' (on a page of its own ' + own + ')')); }
    assert(!shared.errors.length, 'no page error: ' + shared.errors.join(' | '));
  } finally { if (i === NAMED.length - 1 && shared) await shared.close(); }
}));

// A day of his that has gone from a week altogether, as the arms' do once every exercise is off: he can still write that week.
serial('one week alone: every exercise taken off the arms\u2019 day, and the Coach writes a week that has it', () => using(seed(), async (app, p) => {
  const o = await p.evaluate(() => { const r = getCustomRoutine(), C = 'Barbell Curl'; r.weeks.forEach((w) => { w.arms = [{ name: C, sets: 3, reps: 10, weight: 60, rpe: 8, isMain: true }]; }); setCustomRoutine(r); window._ktConfirm = (q) => q.onConfirm();
    const off = _pgDo('off:6/Arms/' + C, null, null), wk = (n, arms) => ({ wk: n, bName: 'BASE', bColor: '#123456', push: [{ name: 'Bench Press', sets: 3, reps: 5, rpe: 8, weight: 170, isMain: true }], pull: [], legs: [], arms }), at = () => getCustomRoutine().weeks[6];
    const a = executeCoachTool('update_routine_weeks', { weeks: [wk(7, [])] }), was = [at().push[0].weight, (at().arms || []).length], b = executeCoachTool('update_routine_weeks', { weeks: [wk(7, [{ name: C, sets: 3, reps: 10, rpe: 8, weight: 65 }])] });
    return [!!off.ok, !!a.ok, was, !!b.ok]; });
  eq(o, [true, true, [170, 0], true], 'taken off, the week written, what it holds, and written again with the curl');
}));
serial('one week alone: a light first week of the plan starts level with the second in the next round', () => using(seed(), async (app, p) => {
  eq((await press(p, B, [['raw', { 1: 100 }], ['did', 200], ['round']], 0)).split(' ').slice(0, 4).join(' '), '180 180 182.5 185', 'weeks 1 to 4: 200 for five was lifted, so 180 to start with');
}));
serial('one week alone: in kilos as in pounds, also when the unit changes in between', () => using(seed(), async (app, p) => {
  const alone = await press(p, B, [['coach', ...L], ['kg'], ['owner', 6, 90, 'on']]);
  await p.evaluate(() => { localStorage.setItem('kt_unit_w', 'lb'); });
  eq(alone, '83 90 91.25 92.5 93.75 95 96.25 58.75', 'after the switch');   // 185 lb is 83.9 kg there: 6.1 more a week, the deload its share; week 5 is 182.5 lb still
}));
serial('one week alone: the mark stays in the programme, and no word of it goes to a workout, the watch or the Coach', () => using(seed(), async (app, p) => {
  await press(p, B, [['coach', ...L]]);
  const o = await p.evaluate(() => { const r = getCustomRoutine().weeks[5].push[0]; return { mark: r.alone, load: r.weight, said: JSON.stringify(_routineReadback([6])), card: JSON.stringify(getSessionExercises('Push')) }; });
  eq([o.mark, o.load], [{ at: 185, reps: 5, own: 100, was: 185 }, 100], 'the week says what the line has there, what was typed, and what the line had then'); assert(!/alone/.test(o.said + o.card), 'the mark got out: ' + o.said + o.card);
  await app.start(); assert(!/"alone"/.test(await p.evaluate(() => JSON.stringify(runnerSession) + JSON.stringify(localStorage.kt_runner_draft || ''))), 'the open workout carries it');
}));

serial('one week alone: a flat lift, 30 for this week alone, and then from this week on: the sheet asks whether it climbs', () => using(seed(), async (app, p) => {
  await press(p, F, [['owner', 6, 30, 'alone']]);
  const asks = (k) => p.evaluate((k) => (_pgLift('6/Push/Face Pull', { 'for': k }).asks || []).map((a) => a.id + ' ' + a.value), k);
  eq([await asks('only'), await asks('on')], [['for only'], ['for on', 'climb climb']], 'the native sheet');
  eq(await p.evaluate(() => { openRoutines(); _rtOpenEdit('Push', 'Face Pull'); const at = () => /HELD THIS FLAT/i.test(document.body.innerText), was = at(); _rtSet('scope', 'from'); return [was, at()]; }), [false, true], 'the web\u2019s');
  eq(await p.evaluate(() => { const o = _pgDo('save:6/Push/Face Pull', null, { 'for': 'on', climb: 'hold' }); return [!!o.ok, getCustomRoutine().weeks.slice(4).map((w) => w.push[1].weight).join(' ')]; }), [true, '20 30 30 30 30 30 30 20'], 'and "Keep it there" keeps it');
}));
serial('one week alone: sets and a load changed together in the workout of a light week: the sets go on, the load stays, and both are said', () => using(seed(), async (app, p) => {
  await press(p, B, [['owner', ...L]]); await app.start(); await app.edit(); await app.type(app.es, '4'); await app.type(app.ew, '110');
  assert(/This week onward, the weight this week only/.test(await app.sheetText()), 'the switch: ' + (await app.sheetText()).slice(-260));
  await app.programme(); await app.save();
  eq([(await app.toast()).replace(/ ?(UNDO|Undo).*$/, ''), await p.evaluate(() => getCustomRoutine().weeks.slice(4, 11).map((w) => w.push[0].sets + 'x' + w.push[0].weight).join(' '))], ['Programme updated from this week on \u00b7 110 lb this week only', '3x182.5 4x110 4x187.5 4x190 4x192.5 4x195 4x197.5'], 'the toast, and weeks 5 to 11');
}));
serial('one week alone: a light week is no week to ask for more: the card on Today, and the hint in the workout', () => using(seed(), async (app, p) => {
  const said = () => p.evaluate(() => fallbackCoachCard(getTodayActivity()).message), hint = async () => { await app.start(); await app.card(); const o = [await app.has('#runner-root .kt-overload'), await p.evaluate(() => (_wkModel(0).at.hint || { button: {} }).button.title || '')]; await p.evaluate(() => { runnerSession = null; runnerOpen = false; localStorage.removeItem('kt_runner_draft'); runnerCompleted = {}; runnerWeights = {}; runnerEngaged = false; paintRunner(); render(); }); return o; };
  await p.evaluate(() => { const d = _ymdLocal(new Date(Date.now() - 6048e5)); lsSet('kt_sessions', [{ id: 8, type: 'Push', date: d, exercises: [{ name: 'Bench Press', isMain: true, sets: 3, reps: [5, 5, 5], weight: 182.5, weightLog: [182.5, 182.5, 182.5], rpe: 7, rpeLog: [7, 7, 7] }] }]); render(); });
  const a = [/light on purpose/.test(await said()), await hint()]; await press(p, B, [['owner', ...L]]); await p.evaluate(() => render());
  eq([a, await said(), await hint()], [[false, [true, 'Try 187.5 lb']], 'Bench Press is light on purpose this week: 100 lb. Leave it there, even if it feels easy.', [false, '']], 'an ordinary week, then the light one');
}));

// A top set and its back-offs in one row: the workout's card changes the sets of the one on screen, week by week as a row of its own. Week 8 is a light one of the plan, and goes along.
serial('one week alone: the top set of a row with a load for each set, with a light week of the plan after one of the owner\u2019s own', () => using(seed(), async (app, p) => {
  const go = (steps, set, lb) => p.evaluate(([steps, set, lb]) => { window._ktConfirm = (q) => q.onConfirm(); const r = getCustomRoutine(), W = r.weeks, all = () => W2().map((w) => w.push[0]).map((e) => (e.weights || [e.weight]).join('/')).join(' '), W2 = () => getCustomRoutine().weeks.slice(5);
    W.forEach((w, j) => { const e = w.push[0], t = j === 11 ? 135 : j === 7 ? 112.5 : 212.5 + 2.5 * j; Object.keys(e).forEach((k) => { if (/^(rec|alone)$/.test(k)) delete e[k]; }); Object.assign(e, { sets: 3, reps: [5, 8, 8], weight: t, weights: [t, t - 40, t - 40] }); }); localStorage.removeItem('kt_routine_backup'); setCustomRoutine(r);
    steps.forEach(([w, x, f]) => _pgDo('save:' + w + '/Push/Bench Press', null, { load: String(x), 'for': f })); const was = all();
    runnerSession = { type: 'Push', startedAt: 1, exercises: [] }; const o = _runnerApplyToProgramme('rename', { oldName: 'Bench Press', ex: { name: 'Bench Press', sets: 3, reps: 5, weight: lb }, touched: { weight: true }, at: set }); runnerSession = null; const l = _progLine(getCustomRoutine().weeks, 'push', 'Bench Press');
    return [was, all(), l.slice(5).map((x) => Math.round(x.L * 2) / 2).join(' ')]; }, [steps, set, lb]);
  // week 7 the owner's 150 for itself: the top set 5 up from week 6 on
  eq(await go([[7, 150, 'only']], 0, 230), ['225/185/185 150/122.5/122.5 112.5/72.5/72.5 232.5/192.5/192.5 235/195/195 237.5/197.5/197.5 135/95/95', '230/185/185 150/122.5/122.5 117.5/72.5/72.5 237.5/192.5/192.5 240/195/195 242.5/197.5/197.5 137.5/95/95', '230 232.5 117.5 237.5 240 242.5 137.5'], 'the top set 5 up');
  eq((await go([], 0, 230))[1], '230/185/185 232.5/187.5/187.5 117.5/72.5/72.5 237.5/192.5/192.5 240/195/195 242.5/197.5/197.5 137.5/95/95', 'without a week of its own');
}));

// ── At random ── The rule beside itself, told a second time (tests/lib/one-week-rule.js). First the steps above that it knows, against the numbers typed there.
serial('one week alone: the rule told a second time comes to the numbers typed above', async () => {
  const known = HAND.map(([name, nm, steps, want]) => [name, RULE.told(nm, steps), want.split(' | ')[0]]).filter((x) => x[1]);
  eq(known.filter(([, got, want]) => got !== want), [], 'other numbers'); assert(known.length >= 120, 'it knows only ' + known.length + ' of ' + HAND.length);
});
// Then programmes of many shapes, each with up to seven changes: after every one the page has the same load in every week, and the same line under it.
serial('at random: the page does what the rule says, told a second time', () => using(seed(), async (app, p) => {
  const met = {}, saw = (k, n) => { if (n) met[k] = (met[k] || 0) + n; };
  for (let s = SEED; s < SEED + RUNS; s += 100) { const cases = Array.from({ length: Math.min(100, SEED + RUNS - s) }, (_, i) => RULE.programme(s + i)), outs = await p.evaluate(RULE.inPage, { cases });
    cases.forEach((z, k) => { const e = RULE.compare(z, outs[k]); assert(!e, e && 'FP176_SEED=' + z.seed + ' FP176_RUNS=1\n' + RULE.course(z, outs[k], e)); saw('kg', +z.kg); saw('the limit', z.limited); saw('put right', z.back); z.steps.forEach((q) => { saw(q[0], 1); saw(q[3], 1); if (q[4]) saw(Object.keys(q[4]).join(), 1); }); }); }
  if (RUNS >= 300) eq(['kg', 'the limit', 'put right', 'owner', 'coach', 'alone', 'on', 'plus', 'off', 'carry', 'climb', 'count', 'reps'].filter((k) => !(met[k] > 5)), [], 'met: ' + J(met));
}));
// And promises by themselves, on lifts the second telling has no word for: in two rows of a day, with a load for each set. (Tops are what is compared: a set below follows its row.)
const promise = (title, fn, names) => serial('at random: ' + title, () => using(seed(), async (app, p) => {
  const base = await p.evaluate(() => localStorage.getItem('kt_routine')), met = {}; await p.evaluate('window.MAKE=' + MAKE);
  for (let s = SEED; s < SEED + RUNS; s++) { const o = await p.evaluate(fn, [s, base]); assert(!o.bad, 'FP176_SEED=' + s + ' FP176_RUNS=1: ' + J(o.bad || '').slice(0, 1800)); o.met.forEach((k) => { met[k] = (met[k] || 0) + 1; }); }
  if (RUNS >= 300) eq(names.filter((k) => !(met[k] > 5)), [], 'met: ' + J(met));
}));
// The programme of a seed, on the page, and what is done to it.
function MAKE(seedNo, base) {
  let x = seedNo * 7919 + 13; const R = (n) => { x = (x + 0x6D2B79F5) >>> 0; let t = Math.imul(x ^ (x >>> 15), x | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) % n; }, any = (a) => a[R(a.length)];
  const kg = seedNo % 2 === 1; localStorage.setItem('kt_unit_w', kg ? 'kg' : 'lb'); window._ktConfirm = (q) => q.onConfirm(); window.render = () => {};
  const pl = (lb) => _snapU(lb), unit = (lb) => String(wDisp(pl(lb))), nm = any(['Bench Press', 'Overhead Press', 'Cable Fly']), light = any([[4, 8, 12], [12], [6, 12], []]), now = R(4) ? 6 : 1, met = new Set(kg ? ['kg'] : []);
  // the day: the lift, sometimes in two rows or with a load for each set, beside another
  const w0 = any([45, 95, 135, 185, 225]), step = any([0, 2.5, 5]), two = R(4) === 0, climbs = R(5) === 0, reps = any([5, 8, '8-10']); if (two) met.add('two rows'); if (climbs) met.add('a load for each set'); if (!step) met.add('flat');
  const row = (n, w, i, sets, rp) => { const lo = light.includes(i + 1), t = pl((w + (n === nm ? step : 0) * i) * (lo ? 0.6 : 1)), r = { name: n, sets, reps: rp, weight: t, rpe: 8 }; if (climbs && n === nm && sets > 1) { r.weights = Array.from({ length: sets }, (_, k) => pl(t * (1 - 0.1 * (sets - 1 - k)))); r.weight = r.weights[0]; } return r; };
  const cr = JSON.parse(base); cr.weeks.forEach((w, i) => { w.bName = light.includes(i + 1) ? 'DELOAD' : 'BASE'; ['recOut', 'ord', 'pull', 'legs', 'legs2', 'arms'].forEach((k) => delete w[k]); w.push = [row(nm, w0, i, 3, reps), row('Barbell Row', 95, i, 3, 8)]; w.push[0].isMain = true; if (two) w.push.push(row(nm, w0 * 0.8, i, 2, 10)); }); setCustomRoutine(cr);
  const raw = () => localStorage.getItem('kt_routine'), put = (r) => { localStorage.setItem('kt_routine', r); localStorage.removeItem('kt_weights'); localStorage.removeItem('kt_routine_backup'); _lsCache = {}; currentWeek = now; }, all = Array.from({ length: 13 - now }, (_, i) => now + i), work = all.filter((w) => !light.includes(w)), easy = (w) => light.includes(w);
  // of every week, by row: the line, and what it shows
  const look = () => getCustomRoutine().weeks.map((w) => _progRanked(w, 'push', nm).map((r) => { const o = _progOf(w, r); return [o.L, o.P, !!o.a]; })), at = (w) => look()[w - 1][0];
  const owner = (w, lb, only, more) => _pgDo('save:' + w + '/Push/' + nm, null, Object.assign({ load: unit(lb), 'for': only ? 'only' : 'on' }, more || {})), coach = (w, lb, only, more) => executeCoachTool('edit_programme_exercise', Object.assign({ day: 'Push', exercise: nm, action: 'change', from_week: w, weight: +unit(lb) }, only ? { only_this_week: true } : {}, more || {}));
  // weeks as the Coach writes them; to: {week: load}; the others as they are
  const weeks = (list, to, bName) => executeCoachTool('update_routine_weeks', { weeks: list.map((w) => { const W = getCustomRoutine().weeks[w - 1], g = to[w] ? to[w] / _rowTop(_progHeavy(W, 'push', nm)) : 1; return { wk: w, bName: bName || W.bName, bColor: W.bColor, push: W.push.map((e) => { const f = (v) => +unit(e.name === nm ? v * g : v), r = { name: e.name, sets: e.sets, reps: e.reps, rpe: e.rpe, weight: f(e.weight), isMain: !!e.isMain }; if (e.weights) r.weights = e.weights.map(f); return r; }) }; }) });
  // Is a week of his perhaps no week of its own? (By his own rows, also where the owner's are over them.) Where none follows that has no number of its own; where one of a line that was said to start behind it, or of one of his before it, is near; and where another of his own is moved as it is.
  const joins = (w, lb) => {
    const W = getCustomRoutine().weeks, own = look().map((r) => r[0][2]), l = W.map((x) => { const o = _progOf(x, _hisRanked(x, 'push', nm)[0]); return [o.L, o.P, !!o.a]; }), said = (q) => W[q - 1].push.concat(W[q - 1].push.map((r) => r.rec || {})).map((r) => r.said).filter(Boolean)[0], plain = work.filter((q) => q !== w && !l[q - 1][2] && !own[q - 1]), next = plain.find((q) => q > w), near = (q) => Math.abs(pl(lb) - l[q - 1][0]) <= 2.7 * _plateLb() * (q === next || plain.filter((x) => x < w).pop() === q ? Math.abs(q - w) : 1);
    return !next || plain.some((q) => Math.abs(q - w) <= 4 && near(q) && (q > w ? !!said(next) : work.some((x) => x < w && (said(x) || {}).his))) || work.some((q) => q !== w && l[q - 1][2] && (Math.abs(l[q - 1][1] / l[q - 1][0] - lb / l[w - 1][0]) < 0.2 || Math.abs(l[q - 1][1] - l[q - 1][0] - lb + l[w - 1][0]) < 3.5 * _plateLb()));
  };
  const press = ([who, w, lb, only, more]) => { met.add(who); if (more) Object.keys(more).forEach((k) => met.add(k)); return who === 'weeks' ? weeks([w], { [w]: pl(lb) }) : (who === 'owner' ? owner : coach)(w, lb, only, more); };
  return { R, any, pl, unit, nm, two, now, work, all, easy, met, raw, put, look, at, press, weeks, joins, plate: _plateLb() };
}
// The same changes "from this week on", with numbers for single weeks between them and without: the lines are the same. (In one row and in two; the owner's number for one week makes its two rows one, with repetitions of its own: new ones are tried of one row alone, and the second row of the others goes by its share.)
promise('a number for one week alone leaves no trace in the line', ([seedNo, base]) => {
  const { R, any, pl, nm, two, now, work, all, easy, met, raw, put, look, at, press, joins, plate } = MAKE(seedNo, base), S = JSON.stringify, log = [], start = raw(); let A = start, B = start, folded = false, bad = null;
  const same = (a, b) => a.every((l, j) => l.every((x, i) => !b[j][i] || Math.abs(x[0] - b[j][i][0]) < (i && folded ? 3 * plate + 0.3 : 0.06))), on = (r, fn) => { put(r); const o = fn(); return [raw(), look(), o]; };
  for (let n = 1 + R(4); n-- && !bad;) {
    put(A); for (let k = R(4); k--;) { const w = any(all), who = any(easy(w) ? ['owner', 'coach'] : ['owner', 'coach', 'weeks']), lb = at(w)[0] * any([0.4, 0.5, 0.6, 0.75, 0.94, 1.06, 1.25]), was = look(); if (who === 'weeks' && joins(w, lb)) continue; if (easy(w)) met.add('a deload');
      press([who, w, lb, true]); log.push([who, w, pl(lb), 'alone']); const l = look(); if (l.some((x, j) => x.length !== was[j].length)) folded = true; if (!same(l, was)) { bad = ['a line moved by it', S(log), 'before ' + S(was), 'after ' + S(l)]; break; } }
    A = raw(); if (bad) break; const tap = !n && !R(3), free = work.find((w) => { const x = at(w); return !x[2] || x[1] >= 0.9 * x[0]; });
    if (tap) { put(A); if (!free || at(free)[2]) break; const way = R(2) ? 1 : -1, go = (c) => () => { currentWeek = c; const L = _prescribedLb(nm); _writeLoadLocal(nm, way > 0 ? _progTargetLb({ weight: L }) : _snapU(L * 0.9), way); currentWeek = now; }, was = look(), a = on(A, go(now))[1], b = on(B, go(free))[1], b0 = on(B, go(now))[1], c = free - 1; met.add(way > 0 ? 'plus' : 'off'); if (easy(now)) met.add('a deload now'); if (free !== work[0]) met.add('passed over');
      // from the week it starts in on it is as without them; before the first working week nothing moves; and between the two, where the light ones are passed over, the lines go along as they do without them (by as much: 10% off another week can be a plate more, and so can the share of a second row; and by pounds in both, for 5 more on 22 is more than a quarter and on 30 is not)
      const pounds = (x, j) => Math.abs(x[j][0][0] / was[j][0][0] - 1) <= 0.25;
      if (!same(a.slice(c), b.slice(c)) || !same(a.slice(0, work[0] - 1), was) || (Math.abs(a[c][0][0] - b0[c][0][0]) < 0.06 && pounds(a, c) && pounds(b0, work[0] - 1) && !a.slice(0, c).every((l, j) => l.every((x, i) => !b0[j][i] || Math.abs(x[0] - b0[j][i][0]) < (i ? plate + 0.3 : 0.06))))) bad = [way > 0 ? '+5' : '10% off', S(log), 'before ' + S(was), 'with them ' + S(a), 'without, from week ' + free + ' ' + S(b), 'without ' + S(b0)]; break; }
    put(B); const w = R(2) ? work[0] : any(work), lb = pl(at(w)[0] * (0.7 + R(13) / 20)), who = any(['owner', 'coach']), more = R(4) ? null : who === 'owner' ? (two || R(2) ? { climb: 'hold' } : { count: '3' }) : two ? null : { reps: 3 }; put(A); if (Math.abs(at(w)[1] - lb) < 0.06) break;   // the week's own number typed again is no new one
    const q = [who, w, lb, false, more], a = on(A, () => press(q)), b = on(B, () => press(q)); log.push(q); A = a[0]; B = b[0]; met.add('on'); if (a[1].some((l) => l.some((x) => x[2]))) met.add('ones ahead'); if (!same(a[1], b[1])) bad = ['other lines', S(log), 'with them ' + S(a[1]), 'without ' + S(b[1])];
  }
  return { bad, met: [...met] };
}, ['kg', 'two rows', 'a load for each set', 'flat', 'owner', 'coach', 'weeks', 'a deload', 'on', 'ones ahead', 'plus', 'off', 'a deload now', 'passed over', 'climb', 'count', 'reps']);
// A number typed wrong, once or more, and put right: every week shows what it did, and the next change comes to the same.
promise('a number typed wrong and put right leaves nothing behind', ([seedNo, base]) => {
  const { R, any, pl, work, all, easy, met, raw, put, look, at, press, joins, plate } = MAKE(seedNo, base), S = JSON.stringify, log = [], actor = () => any(['owner', 'coach']); put(raw());
  const change = () => { const only = !R(3), w = any(only ? all : work), who = only && !easy(w) ? any(['owner', 'coach', 'weeks']) : actor(), lb = at(w)[0] * (0.6 + R(17) / 20); return who === 'weeks' && joins(w, lb) ? null : [who, w, pl(lb), only]; };
  const c = any(work), had = [at(c)[0]]; for (let k = R(5); k--;) { const q = change(); if (q) { press(q); log.push(q); had.push(at(c)[0]); } }   // had: what its line has been, which a wrong number of the same is taken to put right
  const [L0, , own] = at(c); if (own) return { met: [] }; const before = raw(), was = look();
  let n = 0; for (let k = 1 + R(3); k--;) { const near = work[work.indexOf(c) + 1], lb = pl(R(3) || !near ? L0 * (0.5 + R(21) / 20) : at(near)[0] + any([0, plate, 2 * plate])); if (had.concat(at(c)[0]).some((h) => Math.abs(lb - h) < plate / 2)) continue; const q = [actor(), c, lb, false]; press(q); log.push(q); n++; }
  if (!n) return { met: [] }; const q = [actor(), c, L0, false]; press(q); log.push(q); met.add('put right'); if (n > 1) met.add('twice'); if (was.some((l) => l[0][2])) met.add('ones ahead');
  const same = (a, b) => a.every((l, j) => [0, 1].every((i) => Math.abs(l[0][i] - b[j][0][i]) < 0.06) && (l.length !== b[j].length || l.every((x, i) => Math.abs(x[0] - b[j][i][0]) < 0.06))), after = raw(), is = look(); if (!same(is, was)) return { bad: ['not as it stood', S(log), 'before ' + S(was), 'after ' + S(is)], met: [] };
  const next = change(); if (!next || next[0] === 'weeks') return { met: [...met] }; press(next); const a = look(); put(before); press(next); const b = look(); return same(a, b) ? { met: [...met, 'and after it'] } : { bad: ['the next change comes to something else', S(log), S(next), 'with it ' + S(a), 'without ' + S(b)], met: [] };
}, ['kg', 'two rows', 'a load for each set', 'flat', 'put right', 'twice', 'ones ahead', 'and after it']);
// A week that is without the lift for a while (swapped for another there, by either, or taken off) or a deload of the Coach\u2019s, and then has again what it had: it is as though nothing had been, and the next number comes to
// the same. Where other numbers were said meanwhile, the other weeks are exactly where they would be, and its own line is about there: it goes by the weeks beside it. (A deload\u2019s load the owner has moved stays theirs when he
// makes a working week of it: the owner\u2019s rows win over the weeks he writes, as they always have. And a number in place of one said before from there on goes by what was written down then, which a week that is out breaks.)
promise('a week out for a while and back is as though nothing had been', ([seedNo, base]) => {
  const { R, any, pl, unit, two, nm, work, met, raw, put, look, at, press, weeks, plate } = MAKE(seedNo, base), S = JSON.stringify, log = [], IB = 'Incline Bench Press'; put(raw()); const tops = work.map((x) => at(x)[0]), flat = tops.every((v) => v === tops[0]);   // one that the owner sets climbs, a plate every few weeks that have it
  const change = (not) => { const w = any(work.filter((x) => x !== not)); return [any(['owner', 'coach']), w, pl(at(w)[0] * (0.6 + R(17) / 20)), !R(3)]; }, go = (r, fn) => { put(r); fn(); return [raw(), look()]; };
  for (let k = R(3); k--;) { const q = change(); press(q); log.push(q); }
  const w = any(work.filter((x) => x < 12)), kind = any(two ? ['deload'] : ['deload', 'deload', 'his swap', 'the owner\u2019s swap', 'taken off']), tool = (more) => executeCoachTool('edit_programme_exercise', Object.assign({ day: 'Push', from_week: w, only_this_week: true }, more)), sets = getCustomRoutine().weeks[w - 1].push.find((e) => e.name === nm), before = raw(), was = look();
  const out = { deload: () => weeks([w], { [w]: pl(at(w)[1] * 0.6) }, 'DELOAD'), 'his swap': () => tool({ exercise: nm, action: 'swap', rename_to: IB, weight: +unit(60) }), 'the owner\u2019s swap': () => _pgDo('save:' + w + '/Push/' + nm, null, { swap: IB, 'for': 'only', load: unit(60) }), 'taken off': () => tool({ exercise: nm, action: 'remove' }) }[kind];
  const rows = (r) => { put(r); return JSON.parse(S(getCustomRoutine().weeks[w - 1].push)).map((e) => { const o = { name: e.name, sets: e.sets, reps: e.reps, rpe: e.rpe, weight: +unit(e.weight), isMain: !!e.isMain }; if (e.weights) o.weights = e.weights.map((v) => +unit(v)); return o; }); };
  const back = (lb, its) => ({ deload: () => executeCoachTool('update_routine_weeks', { weeks: [{ wk: w, bName: 'BASE', bColor: '#fff', push: its }] }), 'his swap': () => tool({ exercise: IB, action: 'swap', rename_to: nm, weight: +unit(lb) }), 'the owner\u2019s swap': () => _pgDo('save:' + w + '/Push/' + IB, null, { swap: nm, 'for': 'only', load: unit(lb) }), 'taken off': () => tool({ exercise: nm, action: 'add', weight: +unit(lb), sets: sets.sets, reps: String(sets.reps) }) }[kind]);
  if (kind === 'deload' && _progHeavy(getCustomRoutine().weeks[w - 1], 'push', nm).rec !== undefined) return { met: [] };   // the owner\u2019s own row there: it stays over the deload he writes
  let A = go(before, out), B = [before, was]; met.add(kind); log.push(kind + ' in week ' + w); const mid = []; for (let k = R(2) ? 0 : 1 + R(2); k--;) { put(B[0]); const q = change(w); if (kind === 'deload' && !q[3] && q[1] < w) q[0] = 'coach'; if (log.some((x) => x[3] === false && x[1] >= q[1])) q[3] = true; if (flat && !q[3]) q[0] = 'coach'; if (at(q[1])[2]) q[3] = true; mid.push(q); A = go(A[0], () => press(q)); B = go(B[0], () => press(q)); log.push(q); }
  const lb = B[1][w - 1][0][1];
  A = go(A[0], back(lb, rows(B[0]))); log.push('back at ' + lb); const loose = mid.some((q) => !q[3]), near = (a, b) => Math.abs(a - b) < 0.06 || (loose && Math.abs(a - b) <= 0.1 * b + 2 * plate);
  const same = (a, b, all) => a.every((l, j) => l.length === b[j].length && l.every((x, i) => { const y = b[j][i], t = i ? 3 * plate + 0.3 : 0.06; return ((loose && (all || j === w - 1 || !work.includes(j + 1)) && near(x[0], y[0])) || Math.abs(x[0] - y[0]) < t) && Math.abs(x[1] - y[1]) < (all && j === w - 1 && y[2] ? 1e9 : loose && (all || !work.includes(j + 1)) ? 0.1 * y[1] + 2 * plate : t); }));   // the second row of a day goes by its share of the first, a deload by the last working week before it, a number of its own by the line it was written again beside
  if (mid.length) met.add('others meanwhile'); if (!same(A[1], B[1])) return { bad: ['not as if nothing had been', S(log), 'with it ' + S(A[1]), 'without ' + S(B[1])], met: [] };
  put(B[0]); const q = change(); if (!q[3] && mid.some((x) => !x[3] && x[1] >= q[1])) return { met: [...met] }; A = go(A[0], () => press(q)); B = go(B[0], () => press(q)); log.push(q); if (!q[3]) met.add(q[1] === w ? 'and on from there' : 'and on'); return same(A[1], B[1], true) ? { met: [...met] } : { bad: ['the next number comes to something else', S(log), 'with it ' + S(A[1]), 'without ' + S(B[1])], met: [] };
}, ['kg', 'two rows', 'a load for each set', 'flat', 'deload', 'his swap', 'the owner\u2019s swap', 'taken off', 'others meanwhile', 'and on from there', 'and on']);
// Reset, or Use coach\u2019s of the lift, is as though the owner had said nothing from that week on: every week is as the Coach had it, and the next numbers come to the same.
promise('after Reset it is as though the owner had never said a number from there on', ([seedNo, base]) => {
  const { R, any, pl, nm, work, all, easy, met, raw, put, look, at, press, plate } = MAKE(seedNo, base), S = JSON.stringify, log = [], c = any(work), near = (w, lb) => Math.abs(at(w)[0] - lb) < 0.06 && !at(w)[2], some = (w) => pl(at(w)[0] * (0.6 + R(17) / 20)); put(raw());
  for (let k = R(3); k--;) { const w = any(work), q = ['coach', w, some(w), !R(3)]; press(q); log.push(q); met.add('his own before it'); }
  const before = raw(), was = look(), same = (a, b) => { const folded = a.some((l, j) => l.length !== b[j].length); return a.every((l, j) => l.every((x, i) => !b[j][i] || (x[2] === b[j][i][2] && Math.abs(x[0] - b[j][i][0]) < (i && folded ? 3 * plate + 0.3 : 0.06) && Math.abs(x[1] - b[j][i][1]) < (i && folded ? 3 * plate + 0.3 : 0.06)))); }; let n = 0;   // two rows of a day that the owner's number has made one stay one, and the second of the others goes by its share
  for (let k = 1 + R(4); k--;) { const w = any(all.filter((x) => x >= c)), his = !R(3), q = ['owner', w, his ? was[w - 1][0][0] : some(w), easy(w) || !R(3)]; if (near(w, q[2])) continue; press(q); log.push(q); n++; if (his) met.add('his number again'); if (q[3]) met.add('one week alone'); }
  if (!n || !getCustomRoutine().weeks.slice(c - 1).some((w) => w.push.some((r) => r.rec !== undefined))) return { met: [] };   // nothing of the owner's is there any more: no Reset is offered
  const one = R(2), o = _pgDo(one ? 'coach:' + c + '/Push/' + nm : 'reset:' + c + '/Push', null, null); if (!o || o.ok === false) return { met: [] }; met.add(one ? 'Use coach\u2019s' : 'Reset'); log.push(one ? 'Use coach\u2019s' : 'Reset', c);
  const after = raw(), is = look(); if (!same(is, was)) return { bad: ['not as the Coach had it', S(log), 'before ' + S(was), 'after ' + S(is)], met: [] };
  const q = [0, 0].map(() => { const w = any(all), v = some(w), p = [any(['owner', 'coach']), w, v, easy(w) || !R(3)]; press(p); return p; }), a = look(); put(before); q.forEach(press); const b = look(); if (q.some((p) => !p[3])) met.add('and after it');
  return same(a, b) ? { met: [...met] } : { bad: ['the next numbers come to something else', S(log), S(q), 'with it ' + S(a), 'without ' + S(b)], met: [] };
}, ['kg', 'two rows', 'a load for each set', 'flat', 'his own before it', 'his number again', 'one week alone', 'Use coach\u2019s', 'Reset', 'and after it']);
// What the Coach writes for several weeks: three or more, or all that are left, are the line, and a week among them with a number of its own (his or the owner's) keeps it and has that line under it; one or two with others
// after them are weeks of their own. It is all one whether he sends the weeks along that he leaves as they are, whether he writes them in one call or in several of one reply, and for a line whether he writes it in two replies.
promise('several weeks the Coach writes are the line, one or two are weeks of their own', ([seedNo, base]) => {
  const { R, any, pl, work, met, raw, put, look, press, weeks, joins, plate } = MAKE(seedNo, base), S = JSON.stringify, L = () => look().map((l) => l[0] && l[0][0]), seen = []; put(raw()); if (work.length < 5) return { met: [] };
  for (let k = R(3); k--;) { seen.push(L()); press(['coach', any(work), look()[any(work) - 1][0][0] * (0.8 + R(9) / 20), false]); }   // his own changes before it
  const kind = any(['to the end', 'a stretch', 'one or two', 'two replies']), few = kind === 'one or two', n = work.length, len = few ? 1 + R(2) : 3 + R(n - 3), i0 = kind === 'to the end' ? R(n - 2) : R(n - len), set = work.slice(i0, kind === 'to the end' ? n : i0 + len), was = L(), g = 0.5 + R(21) / 20;
  const line = {}, to = {}, own = {}, joined = [], tol = (Math.abs(g - 1) <= 0.25 ? 5 : 0) + 2.5 + 1.6 * plate; work.forEach((w) => { line[w] = pl(was[w - 1] * g + (kind === 'two replies' ? 0 : any([0, 0, 2.5]))); });   // line: what he has in mind for each week
  // One inside it and one beside it with a number for itself alone: far from what he has in mind for it, or just that.
  const inner = few || set.length < 4 || R(2) ? 0 : any(set.slice(1, -1)), aside = R(3) ? 0 : any(work.filter((w) => !set.includes(w))) || 0;
  for (const w of [inner, aside].filter(Boolean)) { const fits = w === inner && !R(4), who = any(['owner', 'coach']), v = fits ? line[w] : pl(line[w] * any([0.5, 0.7, 1.4])); if (Math.abs(v - was[w - 1]) < plate || (!fits && Math.abs(v - line[w]) < tol + 3 * plate)) return { met: [] }; if (w === aside && seen.length && Math.min(...set.map((q) => Math.abs(work.indexOf(q) - work.indexOf(w)))) < 2) return { met: [] };   // between his line and one that was said to start behind it: by hand above
    press([who, w, v, true]); own[w] = v; if (w === inner && who === 'coach' && fits) joined.push(w); met.add(w === inner ? 'a week of its own in it' : 'one beside it'); if (fits) met.add('on it already'); if (who === 'owner') met.add('the owner\u2019s'); }
  const told = set.filter((w) => w !== inner), had = look(), before = raw(), last = told[told.length - 1]; told.forEach((w) => { to[w] = line[w]; });
  if (told.some((w) => Math.abs(to[w] - had[w - 1][0][1]) < 0.06 || Math.abs(to[w] - was[w - 1]) < plate)) return { met: [] }; if (few && told.some((w) => joins(w, to[w]))) return { met: [] };
  const k = 1 + R(told.length - 1), parts = [told.slice(0, k), told.slice(k)]; if (R(2)) parts.reverse();
  if (kind === 'two replies') {   // the few of the second reply go on with the line of the first where they are near it now and were not before; and so does a week of its own that lies between the two
    const first = parts[0].concat(joined).sort((x, y) => x - y), fore = parts[1][0] < parts[0][0], b = fore ? parts[1][parts[1].length - 1] : parts[1][0], a = first.filter((w) => (fore ? w > b : w < b))[fore ? 'shift' : 'pop'](), close = (x) => parts[0].some((w) => Math.abs(x - to[w]) <= 2.7 * plate * Math.abs(w - b));
    if ((parts[1].length < 3 || (inner - a) * (inner - b) < 0) && Math.abs(line[a] - line[b]) > 2.4 * plate * Math.abs(a - b)) return { met: [] }; if (parts[1].length < 3 && parts[1].some((w) => close(was[w - 1]))) return { met: [] };
  }
  met.add(kind); const ways = kind === 'two replies' ? { 'in two replies': () => parts.forEach((p) => weeks(p, to)) } : { 'in one call': () => weeks(told, to), 'with the others': () => weeks(work, to), 'one by one': () => { _coachTurnScope = 'coach:one'; (R(2) ? told : told.slice().reverse()).forEach((w) => weeks([w], to)); _coachTurnScope = null; } };
  for (const way of Object.keys(ways)) { put(before); ways[way](); const is = look(), off = (a, b) => Math.abs(a - b) > 0.06;
    const j = is.findIndex((l, i) => { const w = i + 1, x = l[0], y = had[i]; if (w === inner) return off(x[1], own[w]) || Math.abs(x[0] - line[w]) > tol; if (!told.includes(w)) return l.length !== y.length || l.some((r, q) => off(r[0], y[q][0]) || off(r[1], y[q][1])); return off(x[1], to[w]) || (few ? !x[2] || off(x[0], was[i]) : l.some((r) => r[2]) || off(x[0], to[w])); });
    if (j >= 0) return { bad: [kind + ', ' + way, 'week ' + (j + 1), S(to), 'its own ' + S(own), 'in mind ' + S(line), 'before ' + S(had), 'after ' + S(is)], met: [] };
    // What it is for: two plates more than he had in mind for that week, from it on, are about two plates more in the weeks after it.
    const v = pl(line[inner] + 2 * plate); if (!inner || line[inner] < 60 || Math.abs(v - own[inner]) < plate || seen.concat([was]).some((l) => Math.abs(l[inner - 1] - v) < plate)) continue;
    press(['coach', inner, v, false]); const then = look(), q = told.find((w) => w > inner && Math.abs(then[w - 1][0][1] - to[w] - 2 * plate) > tol + plate); if (q) return { bad: ['two plates more from week ' + inner + ' on, ' + way, 'week ' + q, S(to), 'its own ' + S(own), 'in mind ' + S(line), 'before ' + S(is), 'after ' + S(then)], met: [] }; met.add('and two plates more from there'); }
  return { met: [...met] };
}, ['kg', 'two rows', 'a load for each set', 'flat', 'to the end', 'a stretch', 'one or two', 'two replies', 'a week of its own in it', 'one beside it', 'on it already', 'the owner\u2019s', 'and two plates more from there']);
