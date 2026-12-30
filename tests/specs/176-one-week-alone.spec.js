// A weight that is one week's alone is no measure for the weeks after it (30 Dec 2026). The Coach made week 6 a light one, 100 lb where the bench stood at 185, and then
// whatever changed "from this week on" measured the weeks to come by that 100: the +5 on Today made 357.5 lb of the next week's 187.5, the 10% off a stalled lift 320, a swap 300.
// Such a row says what its load would be on the line of the weeks after it (row.alone, _progLine). The bench here: 172.5 in week 1 and 2.5 more a week, week 12 a deload at 120.
// The numbers are typed by hand from what is right. FP176_ONLY, FP176_PAGE; the random cases: FP176_SEED, FP176_RUNS (400 programmes each, 100 with the mirrored storage, where every write takes longer and the engine is the same).
const { serial, J, eq, lift, plan, open, using } = require('../lib/workout')('176');
const { assert } = require('../lib/harness');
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
    if (who === 'weeks') { const W = getCustomRoutine().weeks; o = executeCoachTool('update_routine_weeks', { weeks: Object.keys(a).map((n) => { const w = W[n - 1], x = { wk: +n, bName: (d && d[n]) || w.bName, bColor: w.bColor }; x.push = w.push.map((e) => e.rec || e).map((e) => Object.assign({ name: e.name, sets: e.sets, reps: e.reps, rpe: e.rpe, weight: e.name === nm ? a[n] : e.weight, isMain: !!e.isMain }, e.name === nm ? c : {})); return x; }) }); if (b) said.push(o.message); }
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
    // workouts of the weeks gone by, the newest first; the lift on a second, lighter day too
    if (who === 'logs') lsSet('kt_sessions', Object.keys(a).map(Number).sort((x, y) => y - x).map((n) => ({ id: n, type: 'Push', date: _ymdLocal(new Date(Date.now() - 6048e5 * (currentWeek - n))), exercises: [{ name: nm, isMain: true, sets: 3, reps: [5, 5, 5], weight: a[n], weightLog: [a[n], a[n], a[n]], rpe: 8, rpeLog: [8, 8, 8] }] })));
    if (who === 'days') { const r = getCustomRoutine(); r.weeks.forEach((w) => { w.pull = [{ name: nm, sets: 3, reps: 5, weight: _snapU(w.push.find((x) => x.name === nm).weight * a), rpe: 7 }]; }); setCustomRoutine(r); }
    if (who === 'off') { said.push('off ' + _stalledLb(nm) + (a ? ', ' + (_loadFrom(nm) || 'no week ahead') : '')); _writeLoadLocal(nm, _snapU(_stalledLb(nm) * 0.9), -1); }
    if (who === 'carry') { const k = _carryCandidates({ id: 7, type: 'Push', date: _ymdLocal(new Date(Date.now() - 864e5 * (b || 0))), exercises: [{ name: nm, sets: 3, reps: [5, 5, 5], weight: a, weightLog: [a, a, a] }] })[0]; said.push(k ? 'offered' + (k.light ? ': ' + _carryAsks(k) : '') : 'not offered'); if (k) carryForward(k.slot, k.name, k.to, k.c); }
    if (who === 'card') { runnerSession = { type: 'Push', startedAt: 1, exercises: [] }; o = _runnerApplyToProgramme('rename', { oldName: nm, ex: { name: nm, sets: 3, reps: 5, weight: a }, touched: { weight: true }, at: 0 }); said.push(o.msg); o.ok = o.n > 0; runnerSession = null; }
    if (who === 'swap') { o = coach({ action: 'swap', from_week: a, rename_to: b, weight: c }); name = b; }
    if (who === 'reset') { o = _pgDo('reset:' + a + '/Push', null, null); name = nm; }
    if (who === 'his') o = _pgDo('coach:' + a + '/Push/' + nm, null, null);
    if (who === 'add') o = _pgDo('add:' + a + '/Push', nm, null);
    if (who === 'kg' || who === 'lb') { setUnitW(who); _lsCache = {}; }
    if (who === 'now') { currentWeek = a; localStorage.setItem('kt_week', String(a)); }
    if (who === 'all') first = 0;   // every week is shown
    if (who === 'climb') { const r = getCustomRoutine(); r.weeks.forEach((w, j) => { const e = w.push.find((x) => x.name === nm); e.weight = Array.isArray(a) ? a[j] : a + b * j; if (c) e.reps = c[j]; }); setCustomRoutine(r); }   // the lift's own loads, week by week
    if (who === 'round') localStorage.setItem('kt_routine', JSON.stringify(_nextRoundBuild(getCustomRoutine()).routine)), _lsCache = {};
    if (!o || !o.ok) said.push(who + ' refused: ' + JSON.stringify(o).slice(0, 200)); });
  const W = getCustomRoutine().weeks;
  return W.slice(first === undefined ? 4 : first | 0).map((x) => x.push.filter((z) => z.name === name).map((r) => _rowLoadText(r, '0').replace(/ (lb|kg)$/, '')).join('+') || '-').join(' ') + (said.length ? ' | ' + said.join(' | ') : '');
}, [nm, steps, first]);

const ANEW = ['weeks', { 6: 150, 7: 152.5, 8: 155, 9: 157.5, 10: 160, 11: 162.5 }], THREE = ['weeks', { 6: 150, 7: 152.5, 8: 155 }], ALL = (lb) => ['weeks', { 6: 185, 7: 187.5, 8: lb, 9: 192.5, 10: 195, 11: 197.5, 12: 120 }];
const LATER = { 7: 152.5, 8: 155, 9: 157.5, 10: 160, 11: 162.5 }, L = [6, 100, 'alone'], LOW = [['owner', 6, 100, 'on', { climb: 'hold' }]], ON190 = '182.5 190 192.5 195 197.5 200 202.5 122.5';
const UP = [10, 12.5, 15, 17.5, 20, 22.5, 25, 27.5, 30, 32.5, 35, 22.5], ONE = [135, 140, 145, 150, 155, 160, 165, 170, 175, 180, 185, 120], BACK = [['coach', 7, 100], ['coach', 6, 132.5, 'alone'], ['coach', 7, 187.5]], TENTH = { 7: 207.5, 8: 210, 9: 212.5, 10: 215, 11: 217.5 };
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
  ['a try at a heavy one: 5 more there are 5 more for the others', B, [['owner', 6, 230, 'alone'], ['plus', 230]], '182.5 235 192.5 195 197.5 200 202.5 122.5 | stands at 230, from this week on'],
  ['240 lifted there: ten more for all', B, [['owner', 6, 230, 'alone'], ['carry', 240]], '182.5 240 197.5 200 202.5 205 207.5 125 | offered'],
  ['235 on the card there is that week\u2019s', B, [['owner', 6, 230, 'alone'], ['card', 235]], '182.5 235 187.5 190 192.5 195 197.5 120 | Programme updated for this week'],
  ['a week beside the line is no week of its own: 195 on the card goes on', B, [['owner', 6, 190, 'alone'], ['card', 195]], '182.5 195 197.5 200 202.5 205 207.5 125 | Programme updated from this week on \u00b7 keeps the climb'],
  ['10% off is off what the lift stands at', B, [['coach', ...L], ['off', 1]], '182.5 100 170 172.5 175 177.5 180 110 | off 187.5, from next week on'],
  ['three light ones of his before a lower stretch: 10% off that', B, [['owner', 9, 150, 'on'], ['coach', 6, 100, 'alone'], ['coach', 7, 100, 'alone'], ['coach', 8, 100, 'alone'], ['off', 1]], '182.5 100 100 100 135 137.5 140 85 | off 150, from week 9 on'],
  ['120 lifted there is no weight to carry', B, [['coach', ...L], ['carry', 120]], '182.5 100 187.5 190 192.5 195 197.5 120 | not offered'],
  // as one lifted in a deload week: the light week is over, and the next one asks for 187.5
  ['195 is, from the next week on', B, [['coach', ...L], ['carry', 195]], '182.5 100 195 197.5 200 202.5 205 125 | offered: your next working week asks for'],
  ['lifted a week ago, in one that was light', B, [['raw', { 5: 100 }], ['carry', 195, 7]], '100 195 197.5 200 202.5 205 207.5 125 | offered: this week asks for'],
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
  ['two rows, and one in the week after', B, [['two', 0.8], ['coach', ...L], ['owner', 7, 110, 'alone'], ['coach', 6, 190, 'on']], '182.5+145 190+152.5 192.5/192.5/192.5/152.5/152.5 195+157.5 197.5+160 200+160 202.5+162.5 122.5+97.5'],
  // from before the app wrote it down
  ['a light week nothing is said of', B, [['raw', { 6: 100 }], ['plus', 185]], '182.5 100 190 192.5 195 197.5 200 122.5 | stands at 187.5, from next week on'],
  ['one of the owner\u2019s, no light one', B, [['owner', 6, 160, 'alone'], ['unmark'], ['owner', 6, 190, 'on']], ON190],
  // down to 130 and up again: weeks 8 and 11 come out a plate beside his 190 and 197.5, by the rounding alone
  ['a plate beside his number is no week of its own', B, [['owner', 6, 130, 'on'], ['owner', 6, 185, 'on'], ['owner', 8, 195, 'on']], '182.5 185 187.5 195 200 202.5 207.5 127.5'],
  // 155 is no light week before 180, though it would be one before the 192.5 after that: the week he makes light then still stands for its 180
  ['a lower one before one he makes light is what it is', B, [['raw', { 7: 155, 8: 180 }], ['coach', 8, 90, 'alone'], ['owner', 7, 170, 'on']], '182.5 185 170 90 207.5 210 212.5 130'],
  // 20 before them and 12.5 after the first: that is no climb, the 20 of week 9 is what stands there
  ['two light ones, the second not as light, in a flat lift', F, [['raw', { 7: 7.5, 8: 12.5 }], ['owner', 7, 25, 'on']], '20 20 25 25 27.5 27.5 30 20'],
  // 25 from week 7 on, then 17.5 from week 8 on, which climbs back to the Coach's own 20 by week 9: with week 8 a light one only that 20 is left to be seen, and the 25 is the owner's line all the same
  ['a line of the owner\u2019s that comes back to the Coach\u2019s', F, [['owner', 7, 25, 'on'], ['owner', 8, 17.5, 'on'], ['coach', 8, 10, 'alone'], ['owner', 7, 10, 'alone'], ['owner', 7, 30, 'on']], '20 20 30 22.5 25 25 25 15'],
  // 160 is no light week: only the owner's change says what it is
  ['one from before the mark, and a new one beside it', B, [['owner', 7, 160, 'alone'], ['unmark'], ['owner', 9, 120, 'alone'], ['owner', 7, 190, 'on']], '182.5 185 190 192.5 120 197.5 200 122.5'],
  ['one from before the mark, and a week he writes anew', B, [['owner', 7, 160, 'alone'], ['unmark'], ['weeks', { 9: 120 }], ['owner', 7, 190, 'on']], '182.5 185 190 192.5 120 197.5 200 122.5'],
  // 200, then 120 and 122.5, then 170 and up: a line of the owner's, and no light weeks between 182.5 and 170 once the 200 is a week of its own
  ['a low stretch of the owner\u2019s line after a week of its own', B, [['owner', 6, 200, 'on'], ['owner', 7, 120, 'on'], ['owner', 9, 170, 'on'], ['owner', 6, 230, 'alone'], ['owner', 6, 205, 'on']], '182.5 205 125 127.5 175 177.5 177.5 110'],
  ['one he makes light before one that was', B, [['raw', { 7: 100 }], ['coach', 6, 120, 'alone'], ['owner', 6, 190, 'on']], ON190],
  ['two light ones and a third he makes one', B, [['raw', { 6: 120, 7: 120 }], ['coach', 8, 100, 'alone'], ['owner', 6, 190, 'on']], ON190],
  ['two of them', B, [['raw', { 6: 100, 7: 110 }], ['owner', 6, 190, 'on']], ON190],
  // 60 lb and 5 more a week: two weeks on that is a sixth more, and the climb all the same
  ['one of a light lift that climbs fast', B, [['raw', { 1: 40, 2: 45, 3: 50, 4: 55, 5: 60, 6: 35, 7: 70, 8: 75, 9: 80, 10: 85, 11: 90, 12: 50 }], ['owner', 6, 70, 'on']], '60 70 75 80 85 90 95 52.5'],
  ['two of them, one far lighter', B, [['raw', { 6: 80, 7: 125 }], ['owner', 6, 190, 'on']], ON190],
  // "from week 8 on" is what the toast says: the light week before it stays as it is
  ['two of them, and the +5 after them', B, [['raw', { 6: 100, 7: 110 }], ['plus', 195]], '182.5 100 110 200 202.5 205 207.5 125 | stands at 190, from week 8 on'],
  // 15 more from this week on, 12.5 for the second row: also in the light week after it, which nothing is said of
  ['one to come in two rows, and the +5', B, [['raw', { 7: 110 }], ['two', 0.8], ['plus', 195]], '182.5+145 200+160 120+95 205+165 207.5+167.5 210+167.5 212.5+170 130+102.5 | stands at 185, from this week on'],
  // a guess is a guess: where the Coach gives a number like the light one, all move by as much
  ['the Coach makes it 110', B, [['raw', { 6: 100 }], ['coach', 6, 110, 'on']], '182.5 110 197.5 200 202.5 205 207.5 125'],
  ['the Coach makes it 110, in two rows', B, [['raw', { 6: 100 }], ['two', 0.8], ['coach', 6, 110, 'on']], '182.5+145 110+87.5 197.5+157.5 200+160 202.5+162.5 205+162.5 207.5+165 125+100'],
  ['the Coach makes it 157.5, which is neither', B, [['raw', { 6: 100 }], ['coach', 6, 157.5, 'on']], '182.5 157.5 160 162.5 165 167.5 170 102.5'],
  ['one week of it alone, and then on', B, [['raw', { 6: 100 }], ['coach', 6, 110, 'alone'], ['coach', 6, 190, 'on']], ON190],
  ['the owner says of it that it goes on', B, [['raw', { 6: 100 }], ['goes']], '182.5 100 102.5 102.5 105 105 107.5 65 | "only" | 100 lb from week 6 on, up to 107.5 lb by week 11.'],
  ['every second week a light one is a plan', B, [['raw', { 6: 100, 8: 100, 10: 100 }], ['plus', 100]], '182.5 105 192.5 105 197.5 105 202.5 122.5 | stands at 100, from this week on'],
  ['the Coach cannot say so by himself', B, [['weeks', { 6: 185 }, 0, { alone: [0.5, 5] }], ['owner', 6, 190, 'on']], ON190],
  // the owner's 200 and 300 stood round week 7, which had the Coach's 187.5 for itself: with his weeks back round it, it is on the line
  ['the Coach\u2019s number for one week alone among the owner\u2019s, then Reset', B, [['owner', 6, 200, 'on'], ['owner', 8, 300, 'on'], ['owner', 7, 187.5, 'alone'], ['reset', 6], ['owner', 7, 200, 'on']], '182.5 185 200 202.5 205 207.5 210 127.5'],
  ['then his version of it back', B, [['owner', 6, 200, 'on'], ['owner', 8, 300, 'on'], ['owner', 7, 187.5, 'alone'], ['his', 6], ['owner', 7, 200, 'on']], '182.5 185 200 202.5 205 207.5 210 127.5'],
  ['or he writes that week anew in between, with the same number', B, [['owner', 6, 200, 'on'], ['owner', 8, 300, 'on'], ['owner', 7, 187.5, 'alone'], ['weeks', { 7: 187.5 }], ['reset', 6], ['owner', 7, 200, 'on']], '182.5 185 200 202.5 205 207.5 210 127.5'],
  ['his one week, typed for the weeks after it as well, then Reset: it is that week\u2019s alone again', B, [['coach', 7, 150, 'alone'], ['owner', 7, 190, 'on'], ['owner', 7, 150, 'on'], ['reset', 7], ['owner', 7, 190, 'on']], '182.5 185 190 192.5 195 197.5 200 122.5'],
  ['his light week for a lift the owner had swapped in that week, given back', B, [['swapto', 6, 'Dumbbell Press', 'only'], ['weeks', { 6: 160 }], ['reset', 6], ['owner', 6, 190, 'on']], ON190],
  // Two light weeks of a small lift: the two around them have the same load, which says more than that the first might climb to the third in between (12.5 to 20 is six plates in three weeks)
  ['two light weeks of a small lift nobody spoke of', F, [['raw', { 6: 12.5, 7: 7.5 }], ['coach', 6, 25, 'on']], '20 25 25 25 25 25 25 15'],
  // The owner goes light for some weeks (100 from week 6 on) and has the Coach's numbers back from week 9 or 10 on. For what is lifted that is where the lift stands until then: 5 more from this week on.
  // His light week 8 that nobody has spoken of is told from the weeks around it, and what is written of the weeks before it goes by its place on the line, not by its 100. Right after a light one it ends with that one.
  ['his light week behind two he writes anew: 160 from now on', B, [['raw', { 8: 100 }], ['weeks', { 6: 150, 7: 152.5 }], ['owner', 6, 160, 'on']], '182.5 160 162.5 165 167.5 170 172.5 105'],
  ['the same, 160 of his from now on', B, [['raw', { 8: 100 }], ['weeks', { 6: 150, 7: 152.5 }], ['coach', 6, 160]], '182.5 160 162.5 165 167.5 170 172.5 105'],
  ['the same, the 10% off', B, [['raw', { 8: 100 }], ['weeks', { 6: 150, 7: 152.5 }], ['off']], '182.5 150 152.5 100 172.5 175 177.5 107.5 | off 192.5'],
  ['the same, 200 in the first week after them', B, [['raw', { 8: 100 }], ['weeks', { 6: 150, 7: 152.5 }], ['owner', 9, 200, 'on']], '182.5 150 152.5 100 200 202.5 205 125'],
  ['the same, and his line moved after them', B, [['raw', { 8: 100 }], ['weeks', { 6: 150, 7: 152.5 }], ['weeks', { 9: 202.5, 10: 205, 11: 207.5 }], ['owner', 6, 200, 'on']], '182.5 200 202.5 205 210 212.5 215 125'],
  ['his light week right behind three he writes anew: 10 less in these', B, [['raw', { 10: 105 }], ['weeks', { 7: 165, 8: 165, 9: 165 }], ['owner', 7, 155, 'on']], '182.5 185 155 155 155 100 187.5 115'],
  ['the same, and then 187.5 again', B, [['raw', { 10: 105 }], ['weeks', { 7: 165, 8: 165, 9: 165 }], ['owner', 7, 155, 'on'], ['owner', 7, 187.5, 'on']], '182.5 185 187.5 187.5 187.5 105 197.5 120'],
  ['his light week right behind three he writes anew, the owner\u2019s 155 over them, and then 195', B, [['raw', { 10: 105 }], ['weeks', { 7: 125, 8: 125, 9: 125 }], ['owner', 7, 155, 'on'], ['owner', 7, 195, 'on']], '182.5 185 195 195 195 110 205 125'],
  ['with one ordinary week between, and 115 in his three from now on', B, [['raw', { 10: 105 }], ['weeks', { 6: 100, 7: 100, 8: 100 }], ['owner', 6, 115, 'on']], '182.5 115 115 115 207.5 112.5 212.5 130'],
  ['two of his at 220 before it, the week after it said', B, [['raw', { 8: 100 }], ['weeks', { 6: 220, 7: 222.5 }], ['owner', 9, 200, 'on']], '182.5 220 222.5 100 200 202.5 205 125'],
  ['one he writes right before it: 160 from there on', B, [['raw', { 8: 100 }], ['weeks', { 7: 150 }], ['owner', 7, 160, 'on']], '182.5 185 160 162.5 165 167.5 170 102.5'],
  ['one he writes with one between: 160 from there on leaves it a light one', B, [['raw', { 8: 100 }], ['weeks', { 6: 150 }], ['owner', 6, 160, 'on']], '182.5 160 162.5 87.5 167.5 170 172.5 105'],
  // it keeps its share of the line, as a deload does: pound for pound a line down by a fifth had made 65 of the 100
  ['his light week 8, and 150 from now on', B, [['raw', { 8: 100 }], ['owner', 6, 150, 'on']], '182.5 150 152.5 82.5 157.5 160 162.5 97.5'],
  ['the same, down by more than a quarter', B, [['raw', { 8: 100 }], ['owner', 6, 135, 'on']], '182.5 135 137.5 72.5 140 142.5 145 87.5'],
  ['light until week 9, then the Coach\u2019s again: the +5', B, [...LOW, ['reset', 10], ['plus', 100]], '182.5 105 105 105 105 200 202.5 122.5 | stands at 100, from this week on'],
  ['the same with a deload in it', B, [['dl', 8, 130], ...LOW, ['reset', 10], ['plus', 100]], '182.5 105 105 72.5 105 200 202.5 122.5 | stands at 100, from this week on'],
  ['the 10% off there', B, [...LOW, ['reset', 10], ['off']], '182.5 90 90 90 90 185 187.5 115 | off 100'],
  ['110 lifted there', B, [...LOW, ['reset', 10], ['carry', 110]], '182.5 110 110 110 110 205 207.5 125 | offered'],
  // the same four from before the mark: several alike in a row are where the lift stands until then (_progNow)
  ['light until week 9 before the mark: the +5', B, [...LOW, ['reset', 10], ['unmark'], ['plus', 100]], '182.5 105 105 105 105 200 202.5 122.5 | stands at 100, from this week on'],
  ['with a deload in it, before the mark', B, [['dl', 8, 130], ...LOW, ['reset', 10], ['unmark'], ['plus', 100]], '182.5 105 105 72.5 105 200 202.5 122.5 | stands at 100, from this week on'],
  ['the 10% off there, before the mark', B, [...LOW, ['reset', 10], ['unmark'], ['off']], '182.5 90 90 90 90 185 187.5 115 | off 100'],
  ['110 lifted there, before the mark', B, [...LOW, ['reset', 10], ['unmark'], ['carry', 110]], '182.5 110 110 110 110 205 207.5 125 | offered'],
  // 105 there: the light weeks go up by 5, their deload with them, and so do the Coach\u2019s from week 9 on. They are no light weeks one by one: the 100 was said of all of them (his 197.5 had come down to 112.5).
  ['105 from now on there, and its deload', B, [['dl', 8, 130], ...LOW, ['reset', 9], ['owner', 6, 105, 'on']], '182.5 105 105 72.5 197.5 200 202.5 122.5'],
  ['light for week 7 and the deload after it', B, [['dl', 8, 130], ['owner', 7, 100, 'on'], ['reset', 9], ['owner', 7, 110, 'on']], '182.5 185 110 77.5 202.5 205 207.5 125'],
  ['another exercise in its place there', B, [['dl', 8, 130], ...LOW, ['reset', 9], ['swap', 6, 'Incline Press', 105]], '- 105 105 72.5 202.5 205 207.5 125'],
  ['light for two weeks, back on the plan\u2019s own numbers, then 105', B, [...LOW, ['owner', 8, 190, 'on'], ['owner', 6, 105, 'on']], '182.5 105 105 195 195 197.5 197.5 117.5'],
  // The same as a page before the mark left it: nothing tells them from single weeks then, and 105 is said of all the weeks from then on; the deload is 70 % of what stands before it, as it was
  ['105 from now on there, from before the mark', B, [['dl', 8, 130], ...LOW, ['reset', 9], ['unmark'], ['owner', 6, 105, 'on']], '182.5 105 107.5 75 110 110 112.5 67.5'],
  ['light for week 7 and the deload after it, from before the mark', B, [['dl', 8, 130], ['owner', 7, 100, 'on'], ['reset', 9], ['unmark'], ['owner', 7, 110, 'on']], '182.5 185 110 77.5 112.5 115 115 70'],
  ['another exercise in its place there, from before the mark', B, [['dl', 8, 130], ...LOW, ['reset', 9], ['unmark'], ['swap', 6, 'Incline Press', 105]], '- 105 107.5 75 110 110 112.5 67.5'],
  // a step the owner makes right after a week of its own, and takes back: that week's place is the one on the line there is now, not the share it was of the 100
  ['100 from next week on, taken back: the +5', B, [['owner', 7, 100, 'on', { climb: 'hold' }], ['owner', 6, 150, 'alone'], ['reset', 7], ['plus', 185]], '182.5 150 190 192.5 195 197.5 200 122.5 | stands at 187.5, from next week on'],
  ['and 190 from now on', B, [['owner', 7, 100, 'on', { climb: 'hold' }], ['owner', 6, 150, 'alone'], ['reset', 7], ['owner', 6, 190, 'on']], ON190],
  ['250 from next week on, taken back', B, [['owner', 7, 250, 'on'], ['owner', 6, 150, 'alone'], ['reset', 7], ['owner', 6, 190, 'on']], ON190],
  ['100 from next week on, then 190', B, [['owner', 7, 100, 'on', { climb: 'hold' }], ['owner', 6, 150, 'alone'], ['owner', 7, 190, 'on', { climb: 'hold' }], ['owner', 6, 200, 'on']], '182.5 200 205 205 205 205 205 125'],   // it stood at 185: 15 more
  ['100 from next week on, and it stands: 5 more there too, as without the 150', B, [['owner', 7, 100, 'on', { climb: 'hold' }], ['owner', 6, 150, 'alone'], ['owner', 6, 190, 'on']], '182.5 190 105 105 105 105 105 62.5'],
  // the working week it stood beside has another exercise now, and only the deload is left: by the Coach's own numbers for the two weeks
  ['its next working week has another exercise by now', B, [['dl', 8, 130], ['owner', 7, 195, 'alone'], ['swapto', 9, 'Overhead Press', 'on', { load: '60' }], ['name', 'Bench Press'], ['owner', 7, 200, 'on']], '182.5 185 200 137.5 - - - -'],
  // whatever was made of the weeks to come: none leaves both what it had and what is typed by more than a tenth
  ['light for four weeks, 200 planned after them, and 185 from now on', B, [...LOW, ['owner', 10, 200, 'on', { climb: 'hold' }], ['owner', 6, 185, 'on']], '182.5 185 185 185 185 200 200 120'],
  ['300 by mistake, 200 planned after it, and 200 from now on', B, [['owner', 6, 300, 'on', { climb: 'hold' }], ['owner', 10, 200, 'on', { climb: 'hold' }], ['owner', 6, 200, 'on']], '182.5 200 200 200 200 200 200 122.5'],
  // A step the owner made stands in the line as one: all the weeks after it go the same way (three of them had stayed at 205 to 207.5 behind the 225).
  ['a step of a tenth, and as much again', B, [['weeks', { 6: 180, 7: 182.5, 8: 182.5, 9: 182.5, 10: 182.5, 11: 182.5, 12: 115 }], ['owner', 7, 202.5, 'on'], ['owner', 6, 202.5, 'on']], '182.5 202.5 225 225 227.5 227.5 230 145'],
  // a lighter week of the Coach's goes by his working weeks: by those before it, and where the owner has made these light, by the next one
  // Load and repetitions together: 8 where 5 stood. A deload keeps its 5, and its load goes as that of the others does and by what 8 repetitions make of a load (38/35). It was the share of a week it had nothing to do with: 240 beside 200, 40 beside 110
  ['185 for 8 from now on, 200 planned after them', B, [...LOW, ['owner', 10, 200, 'on', { climb: 'hold' }], ['owner', 6, 185, 'on', { count: '8' }]], '182.5 185 185 185 185 200 200 130'],
  ['where those have 3 repetitions, which they keep', B, [...LOW, ['owner', 10, 200, 'on', { climb: 'hold', count: '3' }], ['owner', 6, 185, 'on', { count: '8' }]], '182.5 185 185 185 185 212.5 212.5 127.5'],
  ['110 for 8 in a light stretch with a deload in it', B, [['dl', 8, 130], ...LOW, ['reset', 9], ['owner', 6, 110, 'on', { count: '8' }]], '182.5 110 110 82.5 202.5 205 207.5 137.5'],
  ['the same from before the mark', B, [['dl', 8, 130], ...LOW, ['reset', 9], ['unmark'], ['owner', 6, 110, 'on', { count: '8' }]], '182.5 110 112.5 85 115 115 117.5 77.5'],
  // the weeks before week 8 have 12 repetitions still, those after it have 6 by the time the load is carried: 20 there was no longer the 20 here, and week 9 had 35
  ['22.5 for 6 from a light week nothing is said of', F, [['raw', { 8: 12.5 }], ['owner', 8, 22.5, 'on', { count: '6', climb: 'hold' }]], '20 20 20 22.5 22.5 22.5 22.5 15'],
  ['and the Coach says it', F, [['raw', { 8: 12.5 }], ['coach', 8, 22.5, 'on', { reps: 6 }]], '20 20 20 22.5 22.5 22.5 22.5 12.5'],
  // the owner's repetitions make a copy of what the Coach has in that week: his 7.5 there is no line of his, and the deload had 40
  ['22.5 for 6 from a light week right before a deload', F, [['dl', 9, 12.5], ['raw', { 8: 7.5 }], ['owner', 8, 22.5, 'on', { count: '6', climb: 'hold' }]], '20 20 20 22.5 15 22.5 22.5 15'],
  // his light week of 100 has the plan's own 190 by the owner: that is the line again, and no try at a heavy one over his 100 (375 stood in week 9)
  ['his light week put on the line, and 195 from there on', B, [['raw', { 8: 100 }], ['owner', 8, 190, 'on'], ['owner', 8, 195, 'on']], '182.5 185 187.5 195 197.5 200 202.5 122.5'],
  ['and on the open workout\u2019s card', B, [['raw', { 6: 100 }], ['owner', 6, 185, 'on'], ['card', 195]], '182.5 195 197.5 200 202.5 205 207.5 125 | Programme updated from this week on \u00b7 keeps the climb'],
  ['with a deload right after it', F, [['dl', 9, 12.5], ['raw', { 8: 12.5 }], ['owner', 8, 20, 'on', { climb: 'hold' }], ['owner', 8, 22.5, 'on', { climb: 'hold' }]], '20 20 20 22.5 15 22.5 22.5 15'],
  ['one of his at 150, no light week by itself, put there on a page before the mark', B, [['raw', { 8: 150 }], ['owner', 8, 190, 'alone'], ['unmark'], ['owner', 8, 195, 'on']], '182.5 185 187.5 195 197.5 200 202.5 122.5'],
  // with week 6 a week of its own the other two of three light ones are the owner's line still: week 7 goes from 100 to 110
  ['one of three light weeks alone, then 110 from the next on', B, [['dl', 8, 130], ...LOW, ['owner', 10, 200, 'on', { climb: 'hold' }], ['owner', 6, 60, 'alone'], ['owner', 7, 110, 'on']], '182.5 60 110 77.5 110 210 210 125'],
  // the owner's 100 of week 7 stays when the Coach moves the line, and what he has under it goes with his line: his 187.5 of before stood between 150 and 155 after Use coach\u2019s
  ['the Coach\u2019s 150 from now on, and Use coach\u2019s in the owner\u2019s week', B, [['owner', 7, 100, 'alone'], ['weight', 150], ['his', 7]], '182.5 150 152.5 155 157.5 160 162.5 97.5'],
  ['the same said of the exercise', B, [['owner', 7, 100, 'alone'], ['coach', 6, 150, 'on'], ['his', 7]], '182.5 150 152.5 155 157.5 160 162.5 97.5'],
  ['his 25 from now on, then the owner\u2019s 30: the deload after the owner\u2019s week has its share of 25', F, [['dl', 8, 12.5], ['owner', 7, 10, 'alone'], ['weight', 25], ['owner', 6, 30, 'on', { climb: 'hold' }]], '20 30 10 17.5 30 30 30 17.5'],
  // the same where the week of its own is his: his line there is the 22.5 of now, not one by the 20 he had once
  ['his own 10 in week 7 alone, his 22.5 from now on, then the owner\u2019s 30', F, [['dl', 8, 12.5], ['owner', 6, 25, 'on'], ['coach', 7, 10, 'alone'], ['weight', 22.5], ['owner', 6, 30, 'on', { climb: 'hold' }]], '20 30 10 17.5 30 30 30 20'],
  // a week of the owner's that has the very load of his new line is on it, and his from then on: Use coach\u2019s went on offering the 187.5 there
  ['the owner\u2019s 150 in week 6 alone, then the Coach\u2019s 150: it is his line there', B, [['owner', 6, 150, 'alone'], ['weight', 150], ['his', 6]], '182.5 150 152.5 155 157.5 160 162.5 97.5 | his refused: {"ok":false,"error":"stale"}'],
  ['his 25 from now on where the owner had 25 in two weeks alone, then the owner\u2019s 30', F, [['dl', 8, 12.5], ['owner', 6, 25, 'alone'], ['owner', 7, 25, 'alone'], ['weight', 25], ['owner', 6, 30, 'on', { climb: 'hold' }]], '20 30 30 17.5 30 30 30 17.5'],
  // two of a block\u2019s three weeks have a number of their own: the third, at the block\u2019s 100, is no light week between them and the 190
  ['two weeks alone of a block of three, then 110 for the block', B, [['owner', 6, 100, 'on', { climb: 'hold' }], ['owner', 9, 190, 'on'], ['coach', 6, 60, 'alone'], ['owner', 7, 60, 'alone'], ['owner', 6, 110, 'on']], '182.5 110 110 110 200 200 202.5 120'],
  // A light week of his at four fifths is one too, and what is put on the line of the weeks around it is on the line, whatever stood there: 195 after the plan\u2019s own 190 wrote 250 into the week after it.
  ['a light week at four fifths from before the mark, then 190 from there on', B, [['raw', { 8: 150 }], ['owner', 8, 190, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['190 there alone, then 195 from there on', B, [['raw', { 8: 150 }], ['owner', 8, 190, 'alone'], ['owner', 8, 195, 'on']], '182.5 185 187.5 195 197.5 200 202.5 122.5'],
  ['the Coach writes it anew at 190, then 195 from there on', B, [['raw', { 8: 150 }], ['weeks', { 8: 190 }], ['owner', 8, 195, 'on']], '182.5 185 187.5 195 197.5 200 202.5 122.5'],
  ['one at 165, too near to be told: 190 there alone, then 195', B, [['raw', { 8: 165 }], ['owner', 8, 190, 'alone'], ['owner', 8, 195, 'on']], '182.5 185 187.5 195 197.5 200 202.5 122.5'],
  ['the same by the Coach', B, [['raw', { 8: 165 }], ['coach', 8, 190, 'alone'], ['coach', 8, 195, 'on']], '182.5 185 187.5 195 197.5 200 202.5 122.5'],
  ['and where he writes it anew', B, [['raw', { 8: 165 }], ['weeks', { 8: 190 }], ['owner', 8, 195, 'on']], '182.5 185 187.5 195 197.5 200 202.5 122.5'],
  ['and in the week that is now', B, [['raw', { 6: 165 }], ['owner', 6, 185, 'alone'], ['owner', 6, 190, 'on']], ON190],
  // The Coach writes several weeks at once. All the working ones, and he leaves the deload: that is his line, the last one of them too (it stayed at 162.5 between 165 and the deload, after the 10% off at 162.5 beside 145)
  ['the Coach writes every working week anew: the +5', B, [ANEW, ['plus', 150]], '182.5 155 157.5 160 162.5 165 167.5 122.5 | stands at 150, from this week on'],
  ['155 from now on there', B, [ANEW, ['owner', 6, 155, 'on']], '182.5 155 157.5 160 162.5 165 167.5 122.5'],
  ['the 10% off after that', B, [ANEW, ['off']], '182.5 135 137.5 140 142.5 145 147.5 110 | off 150'],
  ['the Coach\u2019s 160 there', B, [ANEW, ['weight', 160]], '182.5 160 162.5 165 167.5 170 172.5 127.5'],
  ['his last two weeks, and 190 from now on', B, [['weeks', { 10: 230, 11: 232.5 }], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 235 237.5 122.5'],
  // three or more of them, and he leaves the ones after them: a stretch of his, a step down and one up again, as one the owner makes. What is added there is added to it and to the weeks after it (these had come down to 162.5) ...
  ['three weeks at 150 by the Coach, and 155 from now on', B, [THREE, ['owner', 6, 155, 'on']], '182.5 155 157.5 160 197.5 200 202.5 122.5'],
  ['the +5 there', B, [THREE, ['plus', 150]], '182.5 155 157.5 160 197.5 200 202.5 122.5 | stands at 150, from this week on'],
  ['the 10% off in three weeks at 100 he wrote at once', B, [['owner', 9, 150, 'on'], ['weeks', { 6: 100, 7: 100, 8: 100 }], ['off']], '182.5 90 90 90 140 142.5 145 90 | off 100'],
  // ... and 185 in the middle of three weeks at 100 is no measure for the weeks after them (356 stood there)
  ['three weeks at 100 by the Coach, and 185 from the second on', B, [['weeks', { 6: 100, 7: 100, 8: 100 }], ['owner', 7, 185, 'on']], '182.5 100 185 185 192.5 195 197.5 120'],
  // the same after a 10% off there: the app\u2019s own change makes no line of his of that stretch (445 stood after it)
  ['the 10% off in his three weeks at 100, then 185 from now on', B, [['weeks', { 6: 100, 7: 100, 8: 100 }], ['off'], ['owner', 6, 185, 'on']], '182.5 185 185 185 192.5 195 197.5 120 | off 100'],
  // He sends every week again as it stands, and one of them light or heavy: that one alone is changed.
  ['every week sent again, one of them light: the +5', B, [ALL(120), ['plus', 185]], '182.5 190 192.5 120 197.5 200 202.5 122.5 | stands at 185, from this week on'],
  ['every week sent again, one of them heavy: the +5', B, [ALL(225), ['plus', 185]], '182.5 190 192.5 225 197.5 200 202.5 122.5 | stands at 185, from this week on'],
  ['every week sent again, one of them light: 190 from that one on', B, [ALL(120), ['owner', 8, 190, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['every week sent again, one of them light: his 200 from now on', B, [ALL(120), ['coach', 6, 200]], '182.5 200 202.5 120 207.5 210 212.5 130'],
  // The week right before what he writes anew was said to be on the line, and that has gone up without it: a light one by now, as in a programme that always read so (285 stood in the next week)
  ['his 150 from now on, then every week after this one at 187.5 and more, then 185', B, [['weight', 150], ['weeks', { 7: 187.5, 8: 190, 9: 192.5, 10: 195, 11: 197.5 }], ['coach', 6, 185]], '182.5 185 187.5 190 192.5 195 197.5 97.5'],
  // his own steps within it are none of the owner's: he writes 100, 115, 130 there (week 8 stayed where it was when 5 more came to 6 and 7)
  ['three weeks at 100, 115 and 130 by the Coach: the +5', B, [['weeks', { 6: 100, 7: 115, 8: 130 }], ['plus', 100]], '182.5 105 120 135 197.5 200 202.5 122.5 | stands at 100, from this week on'],
  ['the same, and 90 from now on', B, [['weeks', { 6: 100, 7: 115, 8: 130 }], ['owner', 6, 90, 'on']], '182.5 90 105 120 182.5 185 187.5 115'],
  ['the same, then 100 again', B, [['weeks', { 6: 100, 7: 115, 8: 130 }], ['owner', 6, 90, 'on'], ['owner', 6, 100, 'on']], '182.5 100 115 130 192.5 195 197.5 120'],
  // a way back that ends on his line: no step is to be seen where it does. What is typed on it goes up to the line, not over it (227.5 stood in week 9)
  ['his way back at 140, 160 and 180: 185 from now on', B, [['weeks', { 6: 140, 7: 160, 8: 180 }], ['owner', 6, 185, 'on']], '182.5 185 187.5 190 192.5 195 197.5 120'],
  ['the same: 165 from now on', B, [['weeks', { 6: 140, 7: 160, 8: 180 }], ['owner', 6, 165, 'on']], '182.5 165 185 190 192.5 195 197.5 120'],
  // (115 took the later weeks up with it, and with them the line the way back leads to)
  ['his way back at 100, 115 and 130: 115 from now on, then 165', B, [['weeks', { 6: 100, 7: 115, 8: 130 }], ['owner', 6, 115, 'on'], ['owner', 6, 165, 'on']], '182.5 165 187.5 207.5 207.5 210 212.5 130'],
  ['his way back at 140, 160 and 180: 150 from now on, 10 more for them all', B, [['weeks', { 6: 140, 7: 160, 8: 180 }], ['owner', 6, 150, 'on']], '182.5 150 170 190 202.5 205 207.5 125'],
  // and after his own 125 there, which leaves the weeks after them where they were: a stretch still (285 stood after it)
  ['his 125 from now on over his three weeks at 100, then 185', B, [['weeks', { 6: 100, 7: 100, 8: 100 }], ['coach', 6, 125], ['owner', 6, 185, 'on']], '182.5 185 185 185 192.5 195 197.5 120'],
  ['his weight for the lift over his three weeks at 100, then 185', B, [['weeks', { 6: 100, 7: 100, 8: 100 }], ['weight', 125], ['owner', 6, 185, 'on']], '182.5 185 185 185 192.5 195 197.5 120'],
  ['five weeks at 235 by the Coach, the last one left: the +5', B, [['weeks', { 6: 235, 7: 237.5, 8: 240, 9: 242.5, 10: 245 }], ['plus', 235]], '182.5 240 242.5 245 247.5 250 202.5 122.5 | stands at 235, from this week on'],
  ['a light week among four he writes, and 215 there from it on', B, [['weeks', { 6: 205, 7: 207.5, 8: 120, 9: 212.5 }], ['owner', 8, 215, 'on']], '182.5 205 207.5 215 217.5 200 202.5 122.5'],
  // two of them are weeks of their own
  ['two weeks at 100 by the Coach, and 185 from the second on', B, [['weeks', { 6: 100, 7: 100 }], ['owner', 7, 185, 'on']], '182.5 100 185 187.5 190 192.5 195 117.5'],
  // The Coach set 190 for all the weeks from now on, so 195 in week 8 was on his line. He writes the weeks on both sides of it anew, and not that one: it is a light week by now, and 240 there puts it on the line (287.5 stood after it).
  ['the Coach writes the weeks around one anew, then the owner puts that one beside them', B, [['weight', 190], ['weeks', { 6: 235, 7: 237.5, 9: 242.5, 10: 245, 11: 247.5 }], ['owner', 8, 240, 'on']], '182.5 235 237.5 240 242.5 245 247.5 122.5'],
  ['the same where he sends it as it stands', B, [['weight', 190], ['weeks', { 6: 235, 7: 237.5, 8: 195, 9: 242.5, 10: 245, 11: 247.5 }], ['owner', 8, 240, 'on']], '182.5 235 237.5 240 242.5 245 247.5 122.5'],
  // the owner's 190 from week 6 on took his light week along by 5: by his own numbers it is one still, and 195 there is on the line (232.5 stood in the week after it)
  ['his light week, gone along with 5 more from now on, then 195 from there on', B, [['raw', { 8: 155 }], ['owner', 6, 190, 'on'], ['owner', 8, 195, 'on']], '182.5 190 192.5 195 197.5 200 202.5 122.5'],
  ['a light stretch from before the mark, and 200 after it: its deload goes with it', B, [['dl', 8, 130], ...LOW, ['owner', 9, 200, 'on'], ['unmark'], ['owner', 6, 110, 'on']], '182.5 110 112.5 80 117.5 117.5 120 72.5'],
  ['his deload behind four light weeks of the owner\u2019s', B, [['dl', 10, 130], ['coach', 11, 150, 'alone'], ...LOW, ['reset', 10], ['owner', 6, 185, 'on']], '182.5 185 185 185 185 130 150 120'],
  ['and 105 from now on there', B, [['dl', 10, 130], ['coach', 11, 150, 'alone'], ...LOW, ['reset', 10], ['owner', 6, 105, 'on']], '182.5 105 105 105 105 132.5 150 122.5'],
  ['or in all of them', B, [['swapto', 6, 'Dumbbell Press'], ['weeks', { 6: 160 }]].concat([6, 7, 8, 9, 10, 11, 12].map((w) => ['reset', w]), [['owner', 6, 190, 'on']]), ON190],
  // ── What three readers found in the page of 30 Dec, number 19 ──
  // The first and the last week have weeks on one side only: where these climb, the first one lies on that climb, and is no light one.
  ['a light lift that climbs a plate a week, from its first week on', F, [['now', 1], ['all'], ['climb', UP], ['owner', 1, 12.5, 'on']], '12.5 15 17.5 20 22.5 25 27.5 30 32.5 35 37.5 25'],
  ['the same by the Coach', F, [['now', 1], ['all'], ['climb', UP], ['coach', 1, 15]], '15 20 22.5 27.5 30 35 37.5 42.5 45 50 52.5 35'],
  ['one that climbs two plates a week', F, [['now', 1], ['all'], ['climb', UP.map((x, j) => j < 11 ? 2 * x - 10 : 35)], ['owner', 1, 12.5, 'on']], '12.5 17.5 22.5 27.5 32.5 37.5 42.5 47.5 52.5 57.5 62.5 37.5'],
  ['one that climbs a plate every second week', F, [['now', 1], ['all'], ['climb', [10, 12.5, 12.5, 15, 15, 17.5, 17.5, 20, 20, 22.5, 22.5, 12.5]], ['owner', 1, 12.5, 'on']], '12.5 15 15 17.5 17.5 20 20 22.5 22.5 25 25 15'],
  ['a heavier first week by itself, then its own number again', B, [['now', 1], ['all'], ['climb', ONE], ['owner', 1, 145, 'alone'], ['owner', 1, 135, 'on']], '135 140 145 150 155 160 165 170 175 180 185 120'],
  ['an easy first week of his put on the line, and then 140', B, [['now', 1], ['all'], ['climb', [100].concat(ONE.slice(1))], ['owner', 1, 135, 'alone'], ['owner', 1, 140, 'on']], '140 145 150 155 160 165 170 175 180 185 190 122.5'],
  // the owner's step from the second week on makes no light week of the first one, which stands as he wrote it
  ['215 from the second week on, then 145 from the first on: 10 more on both sides of the step', B, [['now', 1], ['all'], ['climb', ONE], ['owner', 2, 215, 'on', { climb: 'hold' }], ['owner', 1, 145, 'on']], '145 225 225 225 225 225 225 225 225 225 225 147.5'],
  // The last working week has no working week after it that tells where the line is.
  ['a light last working week, and another number for the lighter week after it: the next round', B, [['owner', 11, 100, 'alone'], ['owner', 12, 80, 'on'], ['round']], '182.5 185 187.5 190 192.5 195 197.5 80'],
  ['the same by the Coach', B, [['coach', 11, 100, 'alone'], ['coach', 12, 140, 'alone'], ['round']], '182.5 185 187.5 190 192.5 195 197.5 140'],
  ['the same in weeks he writes anew', B, [['coach', 11, 100, 'alone'], ['weeks', { 12: 140 }], ['round']], '182.5 185 187.5 190 192.5 195 197.5 140'],
  ['no lighter week at the end, and the last one by itself', B, [['work', 12, 200], ['owner', 12, 150, 'alone'], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 200 202.5 150'],
  ['the same: the next round', B, [['work', 12, 200], ['owner', 12, 150, 'alone'], ['round']], '182.5 185 187.5 190 192.5 195 197.5 200'],
  ['the last one alone, where it had no load before and no lighter one follows: his line there', B, [['work', 12, 0], ['weeks', { 12: 200 }], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 200 202.5 205'],
  ['the last one alone in weeks he writes anew, where no lighter one follows', B, [['work', 12, 200], ['weeks', { 12: 150 }], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 200 202.5 150'],
  ['the same: the next round', B, [['work', 12, 200], ['weeks', { 12: 150 }], ['round']], '182.5 185 187.5 190 192.5 195 197.5 200'],
  ['one beside the line there goes along, and is none in the next round', B, [['work', 12, 200], ['owner', 12, 190, 'alone'], ['owner', 6, 190, 'on'], ['round']], '182.5 190 192.5 195 197.5 200 202.5 205'],
  ['the same, and the Coach writes the others anew', B, [['work', 12, 200], ['coach', 12, 150, 'alone'], ['weeks', { 9: 200, 10: 202.5, 11: 205 }], ['round']], '182.5 185 187.5 190 200 202.5 205 200'],
  // A jump of his own is no climb: more than a quarter, and more than two plates a week.
  ['100 from next week on by the Coach, this one by itself, and taken back: the +5', B, [...BACK, ['plus', 182.5]], '182.5 132.5 187.5 192.5 192.5 197.5 197.5 122.5 | stands at 187.5, no offer'],
  ['the same: the 10% off', B, [...BACK, ['off', 1]], '182.5 132.5 170 175 175 180 180 112.5 | off 187.5, from next week on'],
  ['the same: 185 from now on', B, [...BACK, ['owner', 6, 185, 'on']], '182.5 185 187.5 192.5 192.5 197.5 197.5 122.5'],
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
  ['a step in the line set in kilos, this week by itself, and 190 in pounds: 5 more on both sides of it', B, [['kg'], ['owner', 7, 45, 'on'], ['owner', 6, 60, 'alone'], ['lb'], ['owner', 6, 190, 'on']], '182.5 190 105 105 107.5 107.5 110 65'],
  ['trained as planned in a week by itself before a lower stretch: nothing to carry on', B, [['owner', 7, 100, 'on'], ['owner', 6, 132.5, 'alone'], ['carry', 132.5]], '182.5 132.5 100 102.5 102.5 105 105 65 | not offered'],
  // ── A week the owner had changed for itself before the page knew the mark ──
  ['160 alone from before the mark: the +5 starts next week', B, [['owner', 6, 160, 'alone'], ['unmark'], ['plus', 185]], '182.5 160 190 192.5 195 197.5 200 122.5 | stands at 187.5, from next week on'],
  ['the same: the 10% off', B, [['owner', 6, 160, 'alone'], ['unmark'], ['off', 1]], '182.5 160 170 172.5 175 177.5 180 110 | off 187.5, from next week on'],
  ['the same: 170 lifted there is no 170 for the weeks after it', B, [['owner', 6, 160, 'alone'], ['unmark'], ['carry', 170]], '182.5 160 187.5 190 192.5 195 197.5 120 | not offered'],
  ['the same: the sheet turned to "from this week on"', B, [['owner', 6, 160, 'alone'], ['unmark'], ['goes']], '182.5 160 162.5 165 167.5 170 172.5 105 | "only" | 160 lb from week 6 on, up to 172.5 lb by week 11.'],
  ['the same: another exercise from next week on by the Coach', B, [['owner', 7, 160, 'alone'], ['unmark'], ['swap', 7, 'Incline Press', 150]], '- - 150 152.5 155 155 157.5 95'],
  ['220 alone from before the mark, then 190 from now on', B, [['owner', 6, 220, 'alone'], ['unmark'], ['owner', 6, 190, 'on']], ON190],
  ['160 alone next week from before the mark, and 190 from now on: it stays', B, [['owner', 7, 160, 'alone'], ['unmark'], ['owner', 6, 190, 'on']], '182.5 190 160 195 197.5 200 202.5 122.5'],
  ['a plate less than his from before the mark is on the line', B, [['owner', 6, 182.5, 'alone'], ['unmark'], ['owner', 6, 190, 'on']], '182.5 190 195 197.5 200 202.5 205 125'],
  // the other repetitions of that week are no measure either: 180 for six is as much as 185 for five
  ['150 for eight from before the mark, then 180 for six from now on', B, [['owner', 6, 150, 'alone', { count: '8' }], ['unmark'], ['owner', 6, 180, 'on', { count: '6' }]], '182.5 180 187.5 190 192.5 195 197.5 120'],
  ['his light week of 100 for ten, then 180 for six from now on', B, [['weeks', { 6: 100 }, 0, { reps: 10 }], ['unmark'], ['owner', 6, 180, 'on', { count: '6' }]], '182.5 180 187.5 190 192.5 195 197.5 120'],
  ['his light week of 135 for ten, the owner\u2019s 172.5 for five there, then 180 for six from now on', B, [['weeks', { 6: 135 }, 0, { reps: 10 }], ['owner', 6, 172.5, 'alone', { count: '5' }], ['unmark'], ['owner', 6, 180, 'on', { count: '6' }]], '182.5 180 182.5 185 187.5 190 192.5 120'],   // here the weeks after it take the six too, at 5 less: as much as before
  ['his light week 8, of which the owner has changed the sets alone: it goes along as it did', B, [['raw', { 8: 100 }], ['owner', 8, 100, 'alone', { sets: '4' }], ['owner', 6, 190, 'on']], '182.5 190 192.5 102.5 197.5 200 202.5 122.5'],
  ['his light 150, the owner\u2019s 180 there from before the mark: the +5', B, [['raw', { 6: 150 }], ['owner', 6, 180, 'alone'], ['unmark'], ['plus', 180]], '182.5 180 187.5 190 192.5 195 197.5 120 | stands at 185, no offer'],
  ['the same: 190 from now on', B, [['raw', { 6: 150 }], ['owner', 6, 180, 'alone'], ['unmark'], ['owner', 6, 190, 'on']], ON190],
  ['the same: the 10% off', B, [['raw', { 6: 150 }], ['owner', 6, 180, 'alone'], ['unmark'], ['off', 1]], '182.5 167.5 170 172.5 175 177.5 180 110 | off 185, from this week on'],
  ['three light weeks from before the mark and the deload behind them: 190 ends them', B, [['dl', 9, 120], ...LOW, ['reset', 10], ['unmark'], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 122.5 200 202.5 122.5'],
  ['a light next week from before the mark, and the deload made light with it, stay under 190 from now on', B, [['dl', 8, 130], ['owner', 7, 100, 'on'], ['reset', 9], ['unmark'], ['owner', 6, 190, 'on']], '182.5 190 100 70 197.5 200 202.5 122.5'],
  // Changes "from this week on" alone, as most programmes only ever know them. Two plates of rounding on a light lift are no step in the line (30 is two thirds of 45, 45 is half as much again, 65 for 45: the last weeks had stayed at 65),
  // nor are the Coach's numbers under the owner's, which a tap leaves where they are (the last two weeks went to 80 and 82.5)
  ['a light lift taken down, brought back and raised', B, [['climb', [45, 45, 45, 45, 45, 45, 45, 45, 45, 45, 45, 27.5]], ['owner', 6, 30, 'on'], ['owner', 6, 45, 'on'], ['owner', 6, 65, 'on']], '45 65 65 72.5 72.5 75 75 50'],
  ['the last two weeks a plate up, +5 three times, and the Coach\u2019s 80', B, [['climb', [37.5, 40, 42.5, 45, 47.5, 50, 52.5, 55, 57.5, 60, 62.5, 37.5]], ['owner', 10, 62.5, 'on'], ['plus', 50], ['plus', 55], ['plus', 60], ['coach', 6, 80]], '47.5 80 82.5 85 87.5 92.5 95 57.5 | stands at 50, from this week on | stands at 55, from this week on | stands at 60, from this week on'],
  // He writes every week anew, and from week 8 on the owner's own numbers stand. He has left no week, so what he wrote before them is his line, not two weeks by themselves (the lift stood at 185 still, no +5, and week 7 kept its 172.5)
  ...[['owner', 6, 185, 'on'], ['plus', 170]].map((x, i) => ['the owner\u2019s 150 from week 8 on, he writes every week anew, and then ' + x.join(' '), B, [['owner', 8, 150, 'on'], ['weeks', { 6: 170, 7: 172.5, 8: 175, 9: 177.5, 10: 180, 11: 182.5, 12: 110 }], x], ['182.5 185 187.5 165 167.5 170 172.5 105', '182.5 175 177.5 155 157.5 160 162.5 97.5 | stands at 170, from this week on'][i]]),
  ['the owner\u2019s 210 from week 8 on, he writes every week anew, and then the Coach\u2019s 180', B, [['owner', 8, 210, 'on'], ['weeks', { 6: 170, 7: 172.5, 8: 175, 9: 177.5, 10: 180, 11: 182.5, 12: 110 }], ['coach', 6, 180]], '182.5 180 182.5 220 222.5 225 227.5 137.5'],
  // He writes all the weeks lower, and the owner has 190 from week 8 on. The two weeks before it are what he has just said, not light ones nobody has spoken of (the lift stood at 190, no +5; and his 150 from now on left week 7 at 132.5)
  ...[['plus', 130], ['coach', 6, 150], ['owner', 6, 150, 'on']].map((x, i) => ['he writes them all lower, the owner\u2019s 190 from week 8 on, and then ' + x.join(' '), B, [['weeks', { 6: 130, 7: 132.5, 8: 132.5, 9: 135, 10: 135, 11: 137.5, 12: 85 }], ['owner', 8, 190, 'on'], x], ['182.5 135 137.5 195 197.5 197.5 202.5 125 | stands at 130, from this week on', '182.5 150 152.5 190 192.5 192.5 197.5 122.5', '182.5 150 152.5 190 192.5 192.5 197.5 122.5'][i]]),
  // The same with the owner's own from next week on: this one week of his is light beside theirs, and not by his own numbers (it was 210 after his 150)
  ...[['plus', 130], ['coach', 6, 150], ['off']].map((x, i) => ['the owner\u2019s 190 from week 7 on, he writes them all lower, and then ' + x.join(' '), B, [['owner', 7, 190, 'on'], ['weeks', { 6: 130, 7: 132.5, 8: 132.5, 9: 135, 10: 135, 11: 137.5, 12: 85 }], x], ['182.5 135 195 197.5 200 202.5 205 125 | stands at 130, from this week on', '182.5 150 190 192.5 195 197.5 200 122.5', '182.5 117.5 177.5 180 182.5 185 187.5 115 | off 130'][i]]),
  // A light one by his own numbers stays one: 130 before his 172.5, under the owner's 190
  ['the owner\u2019s 190 from week 7 on, he writes them all, this week light, and then 5 more on next week\u2019s 190', B, [['owner', 7, 190, 'on'], ['weeks', { 6: 130, 7: 187.5, 8: 190, 9: 192.5, 10: 195, 11: 197.5, 12: 120 }], ['plus', 190]], '182.5 130 195 197.5 200 202.5 205 125 | stands at 190, from next week on'],
  // A step in the line that is held back never comes to less than the week before it: 180 from week 10 on was more than the owner's 157.5 there, and with 187.5 from now on week 10 came to 187.5 after a 195
  ['the owner\u2019s 150, the Coach\u2019s 180 from week 10 on, and then 187.5', B, [['owner', 6, 150, 'on'], ['coach', 10, 180], ['owner', 6, 187.5, 'on']], '182.5 187.5 190 192.5 195 195 197.5 120'],
  // nor where it all goes down and a lower stretch before it stays: the higher one came to 117.5 behind a 122.5
  ['140 from week 7 on, 180 from week 10 on, and then 120', B, [['owner', 7, 140, 'on'], ['owner', 10, 180, 'on'], ['owner', 6, 120, 'on']], '182.5 120 120 122.5 122.5 122.5 125 77.5'],
  // and the other way round: a lower one behind a higher one that stays is no more than that
  ['230 from week 7 on, 200 from week 10 on, and then 260', B, [['owner', 7, 230, 'on'], ['owner', 10, 200, 'on'], ['owner', 6, 260, 'on']], '182.5 260 262.5 265 267.5 267.5 270 162.5'],
  ['the owner\u2019s 130, the Coach\u2019s 160 from week 9 on, and then 185', B, [['owner', 6, 130, 'on'], ['coach', 9, 160], ['owner', 6, 185, 'on']], '182.5 185 187.5 187.5 187.5 190 192.5 117.5'],
  // he writes every week anew, near the line, and the last one comes out as it was: that is his line, no stretch before a week he left
  ...[['weight', 80], ['plus', 90]].map((x, i) => ['he writes them all, the last as it was, under the owner\u2019s: ' + x.join(' '), B, [['climb', [95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 95, 57.5]], ['owner', 6, 100, 'on'], ['weeks', { 6: 90, 7: 90, 8: 92.5, 9: 92.5, 10: 92.5, 11: 95, 12: 57.5 }], ['his', 6], x], ['95 80 80 82.5 82.5 82.5 85 52.5', '95 95 95 97.5 97.5 97.5 100 60 | stands at 90, from this week on'][i]]),
  // The weeks from the next one on were moved first, and this one is then brought to them: its number is on their line, not one of its own beside a place they have left. Measured by its old 185, the next change threw them far down.
  ['next week on 170, 167.5 this week, and then 172.5', B, [['owner', 7, 170, 'on'], ['owner', 6, 167.5, 'alone'], ['owner', 6, 172.5, 'on']], '182.5 172.5 175 177.5 180 182.5 185 112.5'],
  ...[['owner', 6, 155, 'on'], ['weight', 155], ['coach', 6, 155]].map((x) => ['the Coach writes next week on anew, then this one, and then 155 by ' + x[0], B, [['weeks', LATER], ['weeks', { 6: 150 }], x], '182.5 155 157.5 160 162.5 165 167.5 122.5']),
  ['the Coach writes next week on anew, then this one, and only the sets change', B, [['weeks', LATER], ['weeks', { 6: 150 }], ['owner', 6, 150, 'on', { sets: 4 }]], '182.5 150 152.5 155 157.5 160 162.5 120'],
  ['the Coach\u2019s 170 from next week on, 170 this week too, and then 175', B, [['coach', 7, 170], ['coach', 6, 170, 'alone'], ['owner', 6, 175, 'on']], '182.5 175 175 177.5 180 182.5 185 112.5'],
  // on a lift that goes up ten a week, next week's weight tried this week is still one of its own
  ['ten more a week, next week\u2019s 310 this week alone, and then 315', B, [['climb', [250, 260, 270, 280, 290, 300, 310, 320, 330, 340, 350, 210]], ['owner', 6, 310, 'alone'], ['owner', 6, 315, 'on']], '290 315 325 335 345 355 365 220'],
  // What he writes in several calls is what he would have written in one: the weeks to come are his line.
  ['the Coach writes the rest one week at a time, and then 5 more', B, [...[6, 7, 8, 9, 10, 11].map((n) => ['weeks', { [n]: 135 + 2.5 * n }]), ['plus', 150]], '182.5 155 157.5 160 162.5 165 167.5 122.5 | stands at 150, from this week on'],
  ['the Coach writes the rest in three calls, and then 5 more', B, [['weeks', { 6: 150, 7: 152.5, 8: 155 }], ['weeks', { 9: 157.5, 10: 160 }], ['weeks', { 11: 162.5 }], ['plus', 150]], '182.5 155 157.5 160 162.5 165 167.5 122.5 | stands at 150, from this week on'],
  // but a week he made lighter as it came, three weeks running, is one of its own each time
  ['the Coach makes this week lighter, three weeks running, and then 190', B, [['weeks', { 6: 150 }], ['now', 7], ['weeks', { 7: 152.5 }], ['now', 8], ['weeks', { 8: 155 }], ['owner', 8, 195, 'on']], '182.5 150 152.5 195 197.5 200 202.5 122.5'],
  // A deload that becomes a working week had no place on the line: 120 was the load of its deload.
  ['the last week, a deload, becomes a test at 205: the next round has it so', B, [['weeks', { 12: 205 }, false, null, { 12: 'TEST' }], ['round']], '182.5 185 187.5 190 192.5 195 197.5 205'],
  ['the last week, a deload, becomes a test at 205, and then 140 from now on', B, [['weeks', { 12: 205 }, false, null, { 12: 'TEST' }], ['owner', 6, 140, 'on']], '182.5 140 142.5 145 147.5 150 152.5 160'],
  ['a deload in the middle becomes a working week, and then 5 more', B, [['dl', 8, 120], ['weeks', { 8: 190 }, false, null, { 8: 'BASE' }], ['owner', 6, 190, 'on']], '182.5 190 192.5 195 197.5 200 202.5 122.5'],
  // The next round. A light week of the plan is one again, also where it had a number of its own; the others go back to the line, on the plates, and one gone by to the line of its days.
  ...['owner', 'coach'].map((who) => ['a light week of the plan, 130 there alone by the ' + who + ', and the next round', B, [['raw', { 8: 145 }], [who, 8, 130, 'alone'], ['round']], '182.5 185 187.5 145 192.5 195 197.5 120']),
  ['a first week of its own, 180 from the second on, and the next round', B, [['now', 1], ['all'], ['owner', 1, 100, 'alone'], ['now', 2], ['owner', 2, 180, 'on'], ['round']], '177.5 180 182.5 185 187.5 190 192.5 195 197.5 200 202.5 122.5'],
  ['a week of its own, less from the week after it on, and the next round', B, [['now', 8], ['owner', 8, 120, 'alone'], ['now', 9], ['owner', 9, 162.5, 'on'], ['round']], '182.5 185 187.5 190 162.5 165 167.5 102.5'],
  ['a start that was too low, put right from week 2 on, and the next round', B, [['climb', 100, 2.5], ['now', 2], ['all'], ['owner', 2, 135, 'on'], ['did', 155], ['round']], '140 142.5 145 150 152.5 155 160 162.5 165 170 172.5 175'],
  ['the same by the Coach', B, [['climb', 100, 2.5], ['now', 2], ['all'], ['coach', 2, 135, 'on'], ['did', 155], ['round']], '140 142.5 145 150 152.5 155 160 162.5 165 170 172.5 175'],
  ['the same in weeks he writes anew', B, [['climb', 100, 2.5], ['now', 2], ['all'], ['weeks', { 2: 135, 3: 137.5, 4: 142.5, 5: 145, 6: 147.5, 7: 152.5, 8: 155, 9: 157.5, 10: 162.5, 11: 165, 12: 167.5 }], ['did', 155], ['round']], '140 142.5 145 150 152.5 155 160 162.5 165 170 172.5 175'],
  ['a light lift: a tap of +5 in week 2 makes week 1 no light one for the next round', B, [['climb', [35, 37.5, 40, 42.5, 45, 47.5, 50, 52.5, 55, 57.5, 60, 30]], ['now', 2], ['all'], ['plus', 37.5], ['did', 60], ['round']], '55 57.5 62.5 65 70 72.5 75 80 82.5 85 90 45 | stands at 37.5, from this week on'],
  ['a first week that is a light one stays one after a tap of +5', B, [['climb', [80, 102.5, 105, 107.5, 110, 112.5, 115, 117.5, 120, 122.5, 125, 65]], ['now', 2], ['all'], ['plus', 102.5], ['did', 130], ['round']], '80 117.5 120 122.5 125 127.5 130 132.5 135 137.5 140 72.5 | stands at 102.5, from this week on'],
  // What a lift stands at: a workout saved last week as the plan had it is no reason to stand higher than the plan does from this week on. The +5 was offered on last week's 182.5 and undid the lowering, 10% off made 167.5 of the 150.
  ...['owner', 'coach'].map((who) => ['last week\u2019s 182.5 saved, 150 from this week on by the ' + who + ': no +5', B, [['saved', 182.5], [who, 6, 150, 'on'], ['offer']], '182.5 150 152.5 155 157.5 160 162.5 97.5 | stands at 150, no offer']),
  ['a light week saved as it was typed, 100 from this week on: no +5', B, [['now', 5], ['owner', 5, 120, 'alone'], ['now', 6], ['saved', 120], ['owner', 6, 100, 'on'], ['offer']], '120 100 102.5 102.5 105 105 107.5 65 | stands at 100, no offer'],
  ['last week\u2019s 182.5 saved, 150 from this week on, and 10% off', B, [['saved', 182.5, 1, 8], ['saved', 180, 2, 8], ['owner', 6, 150, 'on'], ['off', 1]], '182.5 135 137.5 140 142.5 145 147.5 87.5 | off 150, from this week on'],
  ...['owner', 'coach'].map((who) => ['182.5 saved, then 150 from that same week on by the ' + who + ': no +5 the week after', B, [['saved', 182.5], ['now', 5], [who, 5, 150, 'on'], ['now', 6], ['offer']], '150 152.5 155 157.5 160 162.5 165 100 | stands at 152.5, no offer']),
  ['175 from this week on by the owner, a small step down: no +5', B, [['saved', 182.5], ['owner', 6, 175, 'on'], ['offer']], '182.5 175 177.5 180 182.5 185 187.5 115 | stands at 175, no offer'],
  ['the Coach\u2019s 200 from this week on, and the owner takes it down to 170', B, [['saved', 182.5], ['weight', 200], ['owner', 6, 170, 'on'], ['offer']], '182.5 170 172.5 175 177.5 180 182.5 112.5 | stands at 170, no offer'],
  // a workout over the plan that was brought down before it stands for itself
  ['150 from last week on, and 165 lifted: the +5 is on that', B, [['saved', 180, 2], ['now', 5], ['owner', 5, 150, 'on'], ['now', 6], ['saved', 165], ['offer']], '150 152.5 155 157.5 160 162.5 165 100 | stands at 165, +5 to 170 from this week on'],
  ['the Coach\u2019s 150 from this week on, and 165 lifted this week', B, [['saved', 182.5], ['weight', 150], ['saved', 165, 0], ['offer']], '182.5 150 152.5 155 157.5 160 162.5 97.5 | stands at 165, no offer'],
  ['the Coach\u2019s 140 from this week on, and 182.5 lifted all the same', B, [['saved', 182.5], ['weight', 140], ['saved', 182.5, 0], ['offer']], '182.5 140 142.5 145 147.5 150 152.5 92.5 | stands at 182.5, +5 to 187.5 from this week on'],
  // A plan in waves, and one with fewer pounds for more repetitions: done as they had it, the lift stands at what they have this week. The +5 there wrote 165 into the light week and 220 into the heavy one after it.
  ['heavy and light weeks by turns: no +5 in a light one', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['saved', 160], ['offer']], '160 120 160 120 160 120 160 100 | stands at 120, no offer'],
  ['three weeks up and one back: no +5 in the week back', B, [['climb', [150, 160, 170, 160, 170, 145, 165, 175, 150, 170, 180, 110]], ['saved', 170], ['offer']], '170 145 165 175 150 170 180 110 | stands at 145, no offer'],
  ['210 for three, then 170 for eight: no +5 on the 210', B, [['climb', [200, 202.5, 205, 207.5, 210, 170, 172.5, 175, 177.5, 180, 182.5, 110], 0, [3, 3, 3, 3, 3, 8, 8, 8, 8, 8, 8, 8]], ['saved', 210], ['offer']], '210 170 172.5 175 177.5 180 182.5 110 | stands at 170, no offer'],
  // a deload now, and the plan after it a step back: that is how it goes up again, as before; unless the owner has taken it down, or it stays down
  // what was lifted this week over this week's plan stands for itself, though the plan had gone up by as much the week before
  ['80 clean last week, up from 75, and 85 lifted this week over its 80: nothing is offered any more', B, [['climb', [75, 75, 75, 75, 80, 80, 80, 80, 80, 80, 80, 50]], ['saved', 80], ['saved', 85, 0], ['offer']], '80 80 80 80 80 80 80 50 | stands at 85, no offer'],
  // Light and heavy weeks by turns are the plan, though the second light one is a hair less light than the first (15.2 % and 13.9 %): a new number in a light one moves all by as much.
  ['heavy and light by turns, up: 10 more from the second week on', B, [['climb', [95, 72.5, 100, 77.5, 105, 80, 110, 85, 115, 87.5, 120, 55], 0, [6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 6]], ['now', 2], ['owner', 2, 82.5, 'on'], ['all']], '95 82.5 110 87.5 115 90 120 95 125 97.5 130 60'],
  ['the same in the web\u2019s Routines', B, [['climb', [95, 72.5, 100, 77.5, 105, 80, 110, 85, 115, 87.5, 120, 55], 0, [6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 6]], ['now', 2], ['web', 2, 82.5, 'on'], ['all']], '95 82.5 110 87.5 115 90 120 95 125 97.5 130 60'],
  ['the same, and 10% off in the second week', B, [['climb', [95, 72.5, 100, 77.5, 105, 80, 110, 85, 115, 87.5, 120, 55], 0, [6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 6]], ['now', 2], ['saved', 95, 1, 8], ['off', 1], ['all']], '95 65 92.5 70 97.5 72.5 102.5 77.5 107.5 80 112.5 52.5 | off 72.5, from this week on'],
  ['light and heavy by turns, a light lift: 5 more from the first week on', B, [['climb', [35, 50, 42.5, 60, 50, 70, 57.5, 80, 65, 90, 72.5, 55], 0, [10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6]], ['now', 1], ['owner', 1, 40, 'on'], ['all']], '40 55 47.5 65 55 75 62.5 85 70 95 77.5 60'],
  ['heavy and light by turns, down: 5 more from the last light week on', B, [['climb', [120, 87.5, 115, 85, 110, 80, 105, 77.5, 100, 72.5, 95, 55], 0, [6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 6]], ['now', 10], ['owner', 10, 77.5, 'on'], ['all']], '120 87.5 115 85 110 80 105 77.5 100 77.5 100 57.5'],
  // by turns with the same repetitions, a quarter apart: a jump that comes back the week after is no step in the line, however much is changed
  ['heavy and light by turns, five each: 100 from a heavy week on by the Coach', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['now', 5], ['coach', 5, 100, 'on'], ['all']], '160 120 160 120 100 75 100 75 100 75 100 62.5'],
  ['the same by the owner, and from a light one: 75', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['now', 4], ['owner', 4, 75, 'on'], ['all']], '160 120 160 75 100 75 100 75 100 75 100 62.5'],
  ['the same: 155 from a light one on is no 207.5 for the heavy ones', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['now', 4], ['coach', 4, 155, 'on'], ['all']], '160 120 160 155 160 155 160 155 160 155 160 100'],
  ['the same, 100 from week 9 on, and then 100 from this week on', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['now', 5], ['owner', 9, 100, 'on'], ['owner', 5, 100, 'on'], ['all']], '160 120 160 120 100 75 100 75 100 75 100 62.5'],
  ['sixes and tens by turns, coming down: a light week that is held leaves the heavy ones alone', B, [['climb', [125, 85, 115, 77.5, 105, 70, 95, 62.5, 85, 55, 75, 50], 0, [6, 10, 6, 10, 6, 10, 6, 10, 6, 10, 6, 10]], ['work', 12, 50], ['now', 3], ['owner', 3, 87.5, 'on'], ['all']], '125 85 87.5 50 77.5 52.5 67.5 47.5 57.5 42.5 47.5 37.5'],
  ['a plan that comes down with light weeks just under four fifths: 165 for 275 is 0.6 of them all', B, [['climb', [285, 225, 275, 215, 265, 207.5, 255, 200, 245, 192.5, 235, 185]], ['work', 12, 185], ['now', 3], ['web', 3, 165, 'on'], ['all']], '285 225 165 130 160 125 152.5 120 147.5 115 140 110'],
  ['a light lift whose second block starts lower, and the owner has the first as low: all go along', B, [['climb', [35, 40, 45, 50, 55, 60, 65, 70, 52.5, 57.5, 62.5, 40]], ['owner', 6, 45, 'on'], ['owner', 9, 52.5, 'on'], ['owner', 6, 60, 'on'], ['all']], '35 40 45 50 55 60 67.5 72.5 70 80 90 57.5'],
  // the repetitions change with the load, over a step of the owner's that stands: so does the week of its own repetitions in it
  ['100 from week 9 on, eights from week 11 on, and then 130 for twelve from this week on', B, [['owner', 9, 100, 'on'], ['owner', 11, 105, 'on', { count: '8' }], ['owner', 6, 130, 'on', { count: '12' }]], '182.5 130 132.5 132.5 100 102.5 105 70'],   // week 11 is as it was, and the deload after it too
  ['the same with the eights first', B, [['owner', 9, 100, 'on', { count: '8' }], ['owner', 10, 102.5, 'on', { count: '5' }], ['owner', 6, 130, 'on', { count: '12' }]], '182.5 130 132.5 132.5 100 102.5 102.5 80'],   // the deload, still in fives, was 67.5 beside a week in fives
  ['triples from week 10 on, 150 from week 7 on, and then 150 for four from this week on', B, [['owner', 10, 195, 'on', { count: '3' }], ['owner', 7, 150, 'on'], ['owner', 6, 150, 'on', { count: '4' }]], '182.5 150 150 152.5 155 157.5 160 97.5'],   // all from week 7 on as it was
  ['two rows, the second in eights, 100 from week 9 on, and then 130 for twelve from this week on', B, [['two', 0.8, 8], ['coach', 9, 100, 'on'], ['coach', 6, 130, 'on', { reps: 12 }]], '182.5+145 130+102.5 132.5+105 132.5+105 100+80 102.5+80 102.5+82.5 75+50'],
  // the Coach's own number for the last week but one, a plate over the last: by what he had there before, not by the new one, it is one of its own
  ['steps of five, 192.5 for week 10 alone by the Coach, and then 90 for all weeks', B, [['climb', 140, 5], ['weeks', { 10: 192.5 }], ['owner', 6, 90, 'on', { climb: 'hold' }]], '160 90 90 90 90 92.5 90 92.5'],   // the lighter week 12 has 195 here, for 190
  // his line steps down in week 9 and climbs on: that is no light week between two heavy ones, though the weeks around it are not far apart
  ['his line a step lower from week 9 on, 200 from this week on for 140: every week goes by the share', B, [['climb', [180, 180, 180, 180, 190, 190, 195, 195, 155, 160, 165, 100]], ['owner', 6, 140, 'on'], ['owner', 9, 155, 'on'], ['owner', 6, 200, 'on'], ['all']], '180 180 180 180 190 200 202.5 202.5 222.5 225 235 142.5'],
  // two easy weeks side by side are one stretch, no plan of easy weeks: the light number typed for all weeks is for all weeks
  ['two light weeks running, and their own number from this week on', B, [['raw', { 6: 130, 7: 130 }], ['owner', 6, 130, 'on']], '182.5 130 132.5 132.5 135 137.5 140 85'],
  // a light one nobody spoke of right after a week of its own ends with it, and is on the line from then on
  ['a week of its own and a light one right after it: 150 from there on, and then 190', B, [['weeks', { 6: 110 }], ['raw', { 7: 120 }], ['owner', 6, 150, 'on'], ['coach', 6, 190, 'on']], '182.5 190 192.5 197.5 200 202.5 205 122.5'],
  ['the same on a light lift that climbs fast', B, [['climb', [40, 45, 50, 30, 55, 60, 65, 40, 75, 80, 85, 50]], ['dl', 4, 30], ['dl', 8, 40], ['weeks', { 6: 35 }], ['raw', { 7: 40 }], ['owner', 6, 50, 'on'], ['coach', 6, 62.5, 'on'], ['all']], '40 45 50 30 55 62.5 67.5 42.5 77.5 82.5 87.5 52.5'],
  ['a week the owner has put at 100, and 190 again from the next one on: 120 from this week on leaves it at that', B, [['owner', 7, 100, 'on'], ['owner', 8, 190, 'on'], ['owner', 6, 120, 'on']], '182.5 120 100 122.5 122.5 127.5 127.5 77.5'],
  // three weeks up and an easy one, that nobody has named a deload: they come again, so they are the plan's, and 5 more in one are 5 more for all. A number like that of the others is measured by them.
  ['three weeks up and an easy one: 5 more from the easy one on', B, [['climb', [100, 105, 110, 85, 105, 110, 115, 90, 110, 115, 120, 95]], ['now', 4], ['owner', 4, 90, 'on'], ['all']], '100 105 110 90 110 115 120 95 115 120 125 100'],
  ['the same, 112.5 from the easy one on', B, [['climb', [100, 105, 110, 85, 105, 110, 115, 90, 110, 115, 120, 95]], ['now', 4], ['owner', 4, 112.5, 'on'], ['all']], '100 105 110 112.5 110 115 120 95 115 120 125 100'],
  ['one easy week, the only one: 90 from it on is what the weeks after it come to', B, [['climb', [100, 105, 110, 85, 105, 110, 115, 117.5, 120, 122.5, 125, 75]], ['now', 4], ['owner', 4, 90, 'on'], ['all']], '100 105 110 90 87.5 92.5 97.5 100 102.5 105 107.5 65'],
  // The plan goes down by itself, or by the owner's hand: what was lifted over or under the plan before says nothing against it.
  ['light weeks by turns, and the heavy one lifted over its plan: no +5 in the light one', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['saved', 167.5], ['offer']], '160 120 160 120 160 120 160 100 | stands at 120, no offer'],
  ['the same, and 10% off in the light one', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['saved', 167.5, 1, 8], ['saved', 120, 2, 8], ['off', 1]], '160 107.5 147.5 107.5 147.5 107.5 147.5 92.5 | off 120, from this week on'],
  ['the heavy one lifted under its plan, and 10% off in the light one', B, [['climb', [160, 120, 160, 120, 160, 120, 160, 120, 160, 120, 160, 100]], ['saved', 152.5, 1, 8], ['saved', 120, 2, 8], ['off', 1]], '160 107.5 147.5 107.5 147.5 107.5 147.5 92.5 | off 120, from this week on'],
  ['fives and eights by turns, the fives lifted over their plan: no +5 on the eights', B, [['climb', [185, 175, 185, 175, 185, 175, 185, 175, 185, 175, 185, 110], 0, [5, 8, 5, 8, 5, 8, 5, 8, 5, 8, 5, 5]], ['saved', 192.5], ['offer']], '185 175 185 175 185 175 185 110 | stands at 175, no offer'],
  ['a light week right after a deload, by turns: no +5 there', B, [['climb', [160, 120, 160, 120, 160, 100, 120, 160, 120, 160, 120, 100]], ['dl', 6, 100], ['saved', 167.5], ['offer']], '160 100 120 160 120 160 120 100 | stands at 120, no offer'],
  ['190 lifted over the plan, then 170 from this week on by the owner: no +5', B, [['saved', 190], ['owner', 6, 170, 'on'], ['offer']], '182.5 170 172.5 175 177.5 180 182.5 110 | stands at 170, no offer'],
  ['172.5 lifted under the plan, 130 from this week on, and 10% off', B, [['saved', 172.5, 1, 8], ['saved', 172.5, 2, 8], ['owner', 6, 130, 'on'], ['off', 1]], '182.5 117.5 120 120 122.5 125 127.5 77.5 | off 130, from this week on'],
  ['190 lifted over the plan, then the Coach\u2019s 150 from this week on: no +5', B, [['saved', 190], ['coach', 6, 150, 'on'], ['offer']], '182.5 150 152.5 155 157.5 160 162.5 97.5 | stands at 150, no offer'],
  ['a deload, then a step back that climbs over it again: the +5 is offered', B, [['climb', [140, 145, 150, 155, 160, 110, 150, 155, 160, 165, 170, 120]], ['dl', 6, 110], ['saved', 160], ['offer']], '160 110 150 155 160 165 170 120 | stands at 160, +5 to 165 from next week on'],
  ['a deload, and the owner\u2019s 150 from the week after it on: no +5', B, [['dl', 6, 110], ['saved', 182.5], ['owner', 7, 150, 'on'], ['offer']], '182.5 110 150 152.5 155 157.5 160 97.5 | stands at 150, no offer'],
  ['a deload, and the Coach\u2019s 150 from the week after it on: no +5', B, [['dl', 6, 110], ['saved', 182.5], ['coach', 7, 150, 'on'], ['offer']], '182.5 110 150 152.5 155 157.5 160 97.5 | stands at 150, no offer'],
  ['200 saved last week, over the plan: the +5 is on that', B, [['saved', 200], ['offer', 1]], '182.5 205 207.5 210 212.5 215 217.5 132.5 | stands at 200, +5 to 205 from this week on'],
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
serial('one week alone: a light first week stays one in the next round', () => using(seed(), async (app, p) => {
  eq((await press(p, B, [['raw', { 1: 100 }], ['did', 200], ['round']], 0)).split(' ').slice(0, 4).join(' '), '100 180 182.5 185', 'weeks 1 to 4: 200 for five was lifted, so 180 to start with');
}));
serial('one week alone: in kilos as in pounds, also when the unit changes in between', () => using(seed(), async (app, p) => {
  const alone = await press(p, B, [['coach', ...L], ['kg'], ['owner', 6, 90, 'on']]);
  await p.evaluate(() => { localStorage.setItem('kt_unit_w', 'lb'); });
  eq(alone, '83 90 91.25 92.5 93.75 95 96.25 58.75', 'after the switch');   // 185 lb is 83.9 kg there: 6.1 more a week, the deload its share; week 5 is 182.5 lb still
}));
serial('one week alone: the mark stays in the programme, and no word of it goes to a workout, the watch or the Coach', () => using(seed(), async (app, p) => {
  await press(p, B, [['coach', ...L]]);
  const o = await p.evaluate(() => { const r = getCustomRoutine().weeks[5].push[0]; return { mark: [Math.round(r.alone.of * 1000) / 1000, r.alone.reps, r.alone.next, Object.keys(r.alone).length], said: JSON.stringify(_routineReadback([6])), card: JSON.stringify(getSessionExercises('Push')) }; });
  eq(o.mark, [0.987, 5, 187.5, 3], 'the week says where it stands on the line'); assert(!/alone/.test(o.said + o.card), 'the mark got out: ' + o.said + o.card);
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

// A top set and its back-offs in one row: the workout's card changes the sets of the one on screen, week by week as a row of its own. Which weeks are light ones is read off the whole row there too.
serial('one week alone: the top set of a row with a load for each set, with a light week of his after one of the owner\u2019s own', () => using(seed(), async (app, p) => {
  const go = (steps, set, lb) => p.evaluate(([steps, set, lb]) => { window._ktConfirm = (q) => q.onConfirm(); const r = getCustomRoutine(), W = r.weeks, all = () => W2().map((w) => w.push[0]).map((e) => (e.weights || [e.weight]).join('/')).join(' '), W2 = () => getCustomRoutine().weeks.slice(5);
    W.forEach((w, j) => { const e = w.push[0], t = j === 11 ? 135 : j === 7 ? 112.5 : 212.5 + 2.5 * j; Object.keys(e).forEach((k) => { if (/^(rec|alone)$/.test(k)) delete e[k]; }); Object.assign(e, { sets: 3, reps: [5, 8, 8], weight: t, weights: [t, t - 40, t - 40] }); }); localStorage.removeItem('kt_routine_backup'); setCustomRoutine(r);
    steps.forEach(([w, x, f]) => _pgDo('save:' + w + '/Push/Bench Press', null, { load: String(x), 'for': f })); const was = all();
    runnerSession = { type: 'Push', startedAt: 1, exercises: [] }; const o = _runnerApplyToProgramme('rename', { oldName: 'Bench Press', ex: { name: 'Bench Press', sets: 3, reps: 5, weight: lb }, touched: { weight: true }, at: set }); runnerSession = null; const l = _progLine(getCustomRoutine().weeks, 0, (w) => _progHeavy(w, 'push', 'Bench Press'));
    return [was, all(), l.slice(5).map((x) => Math.round(x.L * 2) / 2).join(' ')]; }, [steps, set, lb]);
  // week 7 the owner's 150 for itself, week 8 his light 112.5: the top set 5 up from week 6 on
  eq(await go([[7, 150, 'only']], 0, 230), ['225/185/185 150/122.5/122.5 112.5/72.5/72.5 232.5/192.5/192.5 235/195/195 237.5/197.5/197.5 135/95/95', '230/185/185 150/122.5/122.5 115/72.5/72.5 237.5/192.5/192.5 240/195/195 242.5/197.5/197.5 137.5/95/95', '230 232.5 235 237.5 240 242.5 137.5'], 'the top set 5 up');
  eq((await go([], 0, 230))[1], '230/185/185 232.5/187.5/187.5 115/72.5/72.5 237.5/192.5/192.5 240/195/195 242.5/197.5/197.5 137.5/95/95', 'without a week of its own');
}));

// At random: what is right without a word of the light weeks is right with them. The same change from week c on, once with weights for single weeks before it and once without: from c on both
// have the same loads. A week further on that is out of line by itself stands as typed, or lower where the line comes under it; one beside the line (a tenth at most) goes along with it.
serial('at random: a weight for one week alone leaves no trace in the others', () => using(seed(), async (app, p) => {
  const base = await p.evaluate(() => localStorage.getItem('kt_routine')), bad = [], met = {}; let did = 0; await p.evaluate('window.MAKE=' + MAKE);
  for (let s = SEED; s < SEED + RUNS && !bad.length; s++) { const o = await p.evaluate(TRACE, [s, base]); did += o.did; Object.keys(o.met).forEach((k) => { met[k] = (met[k] || 0) + o.met[k]; }); o.bad.forEach((b) => bad.push([s].concat(b))); }
  assert(!bad.length, 'FP176_SEED=' + (bad[0] || [])[0] + ' FP176_RUNS=1: ' + J(bad).slice(0, 1800));
  if (RUNS >= 300) eq(['owner', 'coach', 'weeks', 'raw', 'line', 'ahead', 'near', 'heavy', 'run', 'kg', 'two', 'climbs', 'end:owner', 'end:coach', 'end:weight', 'end:swap', 'end:plus', 'end:off', 'again', 'reps', 'from week 1', 'the first one', 'the last one'].filter((k) => !(met[k] > (k === 'raw' ? 0 : 5))), [], 'met: ' + J(met));   // one nobody spoke of is met about ten times
  assert((met.unread || 0) <= 1 + 0.01 * (met.raw || 0), 'light weeks nobody spoke of that were not told from the others: ' + met.unread + ' of ' + met.raw);
}));
// The programme of a seed, on the page, and what is done to it: a lift, sometimes in two rows or with a load for each set, beside one or two others; in pounds or kilos, with deloads or none.
function MAKE(seedNo, base, now) {
  let x = seedNo * 7919 + 13; const R = (n) => { x = (x * 1103515245 + 12345) & 0x7fffffff; return (x >> 8) % n; }, any = (a) => a[R(a.length)];
  const kg = seedNo % 2 === 1; localStorage.setItem('kt_unit_w', kg ? 'kg' : 'lb'); window._ktConfirm = (q) => q.onConfirm(); window.render = () => {};
  const pl = (lb) => kg ? wStore(Math.round(lb / 2.20462 / 1.25) * 1.25) : Math.round(lb / 2.5) * 2.5, unit = (lb) => String(wDisp(pl(lb))), nm = any(['Bench Press', 'Overhead Press', 'Cable Fly']), light = any([[4, 8, 12], [12], [6, 12], []]);
  // the day: the lift, sometimes in two rows or with a load for each set, beside one or two others
  const w0 = any([45, 95, 135, 185, 225]), step = any([0, 2.5, 5]), two = R(4) === 0, climbs = R(5) === 0, reps = any([5, 8, '8-10']);
  const row = (n, w, i, sets, rp) => { const lo = light.includes(i + 1), t = pl((w + (n === nm ? step : 0) * i) * (lo ? 0.6 : 1)), r = { name: n, sets, reps: rp, weight: t, rpe: 8 }; if (climbs && n === nm && sets > 1) { r.weights = Array.from({ length: sets }, (_, k) => pl(t * (1 - 0.1 * (sets - 1 - k)))); r.weight = r.weights[0]; } return r; };
  const cr = JSON.parse(base); cr.weeks.forEach((w, i) => { w.bName = light.includes(i + 1) ? 'DELOAD' : 'BASE'; ['recOut', 'ord', 'pull', 'legs', 'legs2', 'arms'].forEach((k) => delete w[k]); w.push = [row(nm, w0, i, 3, reps), row('Barbell Row', 95, i, 3, 8)]; w.push[0].isMain = true; if (two) w.push.push(row(nm, w0 * 0.8, i, 2, 10)); }); setCustomRoutine(cr);
  const put = (raw) => { localStorage.setItem('kt_routine', raw); localStorage.removeItem('kt_weights'); localStorage.removeItem('kt_routine_backup'); _lsCache = {}; window._routineScope = null; }, dl = (w) => _isDeloadWk(getCustomRoutine().weeks[w - 1]);
  const own = (w, lb, only, more) => _pgDo('save:' + w + '/Push/' + nm, null, Object.assign({ load: unit(lb), 'for': only ? 'only' : 'on' }, more || {})), tool = (w, lb, only, more) => executeCoachTool('edit_programme_exercise', Object.assign({ day: 'Push', exercise: nm, action: 'change', from_week: w, weight: +unit(lb) }, only ? { only_this_week: true } : {}, more || {}));
  const anew = (w, lb) => { const W = getCustomRoutine().weeks[w - 1], g = pl(lb) / _rowTop(_progHeavy(W, 'push', nm)); return executeCoachTool('update_routine_weeks', { weeks: [{ wk: w, bName: W.bName, bColor: W.bColor, push: W.push.map((e) => { const f = (v) => +unit(e.name === nm ? v * g : v), r = { name: e.name, sets: e.sets, reps: e.reps, rpe: e.rpe, weight: f(e.weight), isMain: !!e.isMain }; if (e.weights) r.weights = e.weights.map(f); return r; }) }] }); };
  currentWeek = now || 6; const tops = () => getCustomRoutine().weeks.map((w) => { const l = _progRanked(w, 'push', nm).concat(_progRanked(w, 'push', 'Incline Press')); return l.map((r) => _rowTop(r)); });
  return { R, any, kg, pl, unit, nm, light, w0, two, climbs, put, dl, own, tool, anew, tops, plate: kg ? 2.76 : 2.5 };
}
function TRACE([seedNo, base]) {
  const now = seedNo % 4 === 3 ? 1 : 6, end0 = seedNo % 5 < 2 ? 0 : 1;   // in the first week of the programme too, and up to its last working week
  const { R, any, kg, pl, unit, nm, light, w0, two, climbs, put, dl, own, tool, anew, tops, plate } = MAKE(seedNo, base, now), S = JSON.stringify, bad = [], met = {}, saw = (k) => { met[k] = (met[k] || 0) + 1; }; let did = 0;
  if (kg) saw('kg'); if (two) saw('two'); if (climbs) saw('climbs');
  // the line: as the Coach wrote it, or moved by the owner first, from one week on or two
  const lines = Array.from({ length: R(3) }, () => [now + R(5), w0 * (0.8 + R(9) / 20)]), work = Array.from({ length: 13 - now }, (_, i) => now + i).filter((w) => !dl(w)), c = R(2) ? work[0] : work[R(Math.max(1, work.length - 1))], end = any(['owner', 'owner', 'coach', 'weight', 'swap', 'plus', 'off'].filter((e) => c === now || !/weight|plus|off/.test(e)));
  lines.forEach(([w, lb]) => { if (!dl(w) && own(w, lb, false).ok) saw('line'); }); const lined = localStorage.getItem('kt_routine');
  const Y = w0 * (0.7 + R(13) / 20), climb = R(4) === 0 ? { climb: 'hold' } : {}, n2 = !two && seedNo % 3 === 0 && /owner|coach/.test(end) && [3, 6, 12][seedNo % 9 / 3], last = () => { if (end === 'owner') return own(c, Y, false, n2 ? Object.assign({ count: String(n2) }, climb) : climb); if (end === 'coach') return tool(c, Y, false, n2 ? { reps: n2 } : {}); if (end === 'weight') return executeCoachTool('set_exercise_weight', { name: nm, weight: +unit(Y) }); if (end === 'swap') return tool(c, Y, false, { action: 'swap', rename_to: 'Incline Press' }); return null; };
  const from0 = localStorage.getItem('kt_routine'), tap = end === 'plus' || end === 'off', put1 = () => { put(from0); currentWeek = now; };
  // +5 and 10% off, from what the lift stands at: as good as pressed in the first week that is none of its own
  const taps = () => { const L = _prescribedLb(nm); if (end === 'plus') _writeLoadLocal(nm, _progTargetLb({ weight: L }), 1); else _writeLoadLocal(nm, _snapU(L * 0.9), -1); return { ok: true }; };
  put1(); const from = tops(), line = _progLine(getCustomRoutine().weeks, 0, (w) => _progHeavy(w, 'push', nm)), L0 = (w) => line[w - 1].L; if (!tap && Math.abs(pl(Y) - L0(c)) < plate / 2) return { bad, met, did };   // no change without them
  // a run of weeks from c on, clearly lighter or heavier than the line, and perhaps one further on by itself
  const ones = {}, run = 1 + R(3), log = []; let at = work.indexOf(c), raw = false;
  for (let i = 0; i < run && at + i < work.length - end0; i++) ones[work[at + i]] = any(tap ? [0.4, 0.5, 0.6, 0.7] : [0.4, 0.5, 0.6, 0.7, 0.8, 1.25]);
  const far = at + run + 1; if (R(2) && far < work.length - end0 && end !== 'swap') ones[work[far]] = any([0.4, 0.6, 0.8, 0.94, 1.06, 1.25]);
  if (line.some((x) => x.one)) return { bad: [[seedNo, 'a week the owner has spoken of is read as one of its own', S(from.map((l) => l[0])), 'lines ' + S(lines)]], met, did };
  const order = Object.keys(ones).map(Number), blind = !lines.length && run < (now === 1 && !at ? 2 : 3) && order.length === Math.min(run, work.length - 1 - at) && order.every((w) => ones[w] <= 0.6); if (R(2)) order.reverse();
  order.forEach((w) => { const who = any(blind ? ['raw', 'raw', 'coach', 'weeks', 'owner'] : ['owner', 'coach', 'weeks']), lb = L0(w) * ones[w], o = who === 'owner' ? own(w, lb, true) : who === 'coach' ? tool(w, lb, true) : who === 'weeks' ? anew(w, lb) : { ok: true };
    if (who === 'raw') { const q = getCustomRoutine(); q.weeks[w - 1].push.forEach((r) => { if (r.name !== nm) return; const g = pl(lb) / L0(w); r.weight = pl(r.weight * g); if (r.weights) r.weights = r.weights.map((v) => pl(v * g)); }); setCustomRoutine(q); raw = true; }
    if (o && o.ok) saw(who); log.push([w, who, Math.round(lb), o && o.ok]); });
  // Weeks side by side that he has written one call after the other are a stretch from three on, and his line where they go up to the last working one: by hand above.
  const his = work.filter((w) => log.some((q) => q[0] === w && q[1] === 'weeks' && q[3])), side = (w) => { let n = 1; for (let i = work.indexOf(w); his.includes(work[i + n]); n++); return n; };
  if (his.some((w) => side(w) > 2 || (side(w) > 1 && his.includes(work[work.length - 1]) && work.indexOf(w) + side(w) === work.length))) return { bad, met, did };
  // One nobody spoke of may lie too near the weeks around it to be told from them: how many do is held below. (Two light weeks that open the programme are not tried: nothing tells them from a step.)
  const read = _progLine(getCustomRoutine().weeks, 0, (w) => _progHeavy(w, 'push', nm)), raws = log.filter((q) => q[1] === 'raw').map((q) => q[0]);
  if (raws.some((w) => read[w - 1] && !read[w - 1].guess)) { saw('unread'); return { bad, met, did }; }
  // A number of the Coach's that lies beside his own line is his line from then on (_progAnew): with the owner's steps in the line the two sides are no longer measured alike.
  if (lines.length && log.some(([w, who, lb, ok]) => who === 'weeks' && ok && line[w - 1].H > 0 && Math.abs(lb / line[w - 1].H - 1) <= 0.12)) return { bad, met, did };
  // One of the Coach's off the line of the two weeks around it (the owner's step comes right after it) that is put on that line is no week of its own: by hand above.
  const ord = line.filter((x) => x && x.work), beside = (w, v) => { const y = line[w - 1], k = ord.indexOf(y), on = (g, h) => g && h ? { L: 2 * g.L - h.L } : null, a = ord[k - 1] || on(ord[k + 1], ord[k + 2]), b = ord[k + 1] || on(ord[k - 1], ord[k - 2]), lo = Math.min(a.L, b.L), hi = Math.max(a.L, b.L), t = 1.5 * plate; return y.at && hi <= 1.1 * lo && (y.L < lo - t ? v > y.L && v <= hi + t : y.L > hi + t && v < y.L && v >= lo - t); };
  // Nor is one that is put on the line of the weeks after it where a step comes right after it: by hand above too.
  const joins = (w, v) => { const y = line[w - 1], i = ord.indexOf(y), n = ord[i + 1], m = ord[i + 2], on = m ? [n.L - (m.L - n.L), n.L - (m.L - n.L) / (m.n - n.n) * (n.n - y.n)] : []; return !!n && ((Math.abs(y.L - n.L) > 1.1 * plate && Math.abs(v - n.L) <= 6 * plate) || on.some((e) => Math.abs(y.L - e) > 1.1 * plate && Math.abs(v - e) <= 1.6 * plate)); };   // on: where the climb of the two after it goes back to
  if (lines.length && log.some(([w, who]) => who !== 'raw' && (beside(w, tops()[w - 1][0]) || joins(w, tops()[w - 1][0])))) return { bad, met, did };
  // what they are now: his new number for a week the owner has changed himself is not in the programme
  const guess = (w) => log.some((q) => q[0] === w && q[1] === 'raw') && w > c;   // nobody spoke of it: a part of the plan, which goes along
  const typed = tops(), made = localStorage.getItem('kt_routine'), one = (w) => ones[w] && Math.abs(typed[w - 1][0] - L0(w)) >= plate / 2, free = work.filter((w) => w >= c && !one(w))[0], kind = {}; let on = !tap;
  work.filter((w) => w >= c).forEach((w) => { if (!one(w)) { on = false; return; } kind[w] = on ? 'run' : 'ahead'; }); if (Object.values(kind).filter((k) => k === 'run').length > 1) saw('run');
  if (tap && !free) return { bad, met, did };   // no week left that takes it
  if (now === 1) saw('from week 1'); if (one(work[work.length - 1])) saw('the last one'); if (one(1)) saw('the first one');
  // without them, and with them. still: what is typed stands there already and the weeks after it stay as they are, so there was nothing to save
  put1(); let a = { ok: true }; if (tap) { currentWeek = free; taps(); currentWeek = now; } else a = last(); const want = tops(), wanted = localStorage.getItem('kt_routine'); if (!a || !a.ok) return { bad, met, did };
  put(made); const b = tap ? taps() : last(), got = tops(), gotten = localStorage.getItem('kt_routine'), still = gotten === made; did++; saw('end:' + end); if (n2) saw('reps');
  const q0 = pl(Y) / L0(c), quarter = Math.min(Math.abs(q0 - 0.75), Math.abs(q0 - 1.25)) < 0.04, edge = raw && !tap && (quarter || (/coach|weight/.test(end) && Math.abs(pl(Y) / typed[c - 1][0] - 1) <= 0.25));   // a line read off the weeks around it may be a plate beside the real one, and a change of a quarter goes the other way there; a number of the Coach's like the light one moves them all by as much
  if (!edge && (!b || !b.ok)) bad.push(['the change was refused', S(b)]);
  got.forEach((l, j) => { const w = j + 1, m = want[j], say = (t, x) => bad.length || bad.push([t, 'week ' + w, 'has ' + l, 'should have ' + x, 'without them ' + m, 'typed ' + typed[j], 'stood ' + from[j], S(log), end + ' from ' + c + ' on: ' + unit(Y) + ' ' + S(climb), nm + (kg ? ' kg' : ' lb'), 'lines ' + S(lines), 'light ' + light]);
    if (w < c || edge) return; const folded = still || typed[j].length !== from[j].length; if (!folded && l.length !== m.length) return say('another number of rows', m.length);   // the owner's own change makes the two rows of its week one
    if (kind[w] !== 'ahead') return l.slice(0, folded ? 1 : 9).forEach((v, i) => { if (!(i && quarter) && Math.abs(v - m[i]) > (i || raw || dl(w) || end === 'swap' ? (i ? 3 : raws.includes(1) ? 2 : 1) * plate + 0.3 : 0.06)) say('a trace', m); });   // a second row goes by its share of the first one, read off loads that are on their plates; a light first week by the climb behind it: a plate beside its place, and one of rounding
    if (tap && w < free) return Math.abs(l[0] - typed[j][0]) > 0.06 && say('before the week the tap starts in', typed[j]);
    const t = typed[j][0], l0 = L0(w), v0 = m[0], q = v0 / l0, apart = Math.abs(t / l0 - 1) > 0.1 && !guess(w); saw('ahead'); if (!apart) saw('near'); if (t > l0) saw('heavy');
    // by a share: v0 stands on its plates already, which moves what it makes of t by up to half a plate more
    const x = end === 'swap' || guess(w) ? t * q : apart ? (t <= v0 + 0.06 || q >= 1 ? t : t * q) : q >= 0.75 && q <= 1.25 ? t + v0 - l0 : t * q;
    if (!l.some((y) => Math.abs(y - x) <= (x === t && end !== 'swap' ? 0.06 : (end === 'swap' || guess(w) ? 1 : x === t * q ? 0.5 + t / l0 / 2 : 0.5) * plate + 0.3))) say(apart ? 'one ahead, not as typed' : 'one beside the line did not go along', x);
  });
  // and once more on what it has become, by the owner or the Coach: what was typed over a light week may not make a week of its own of it
  if (!bad.length && !edge && !still && !tap && end !== 'swap') {
    const Y2 = pl(Y * [1.07, 0.93, 1.3][Math.floor(seedNo / 4) % 3]), again = (raw) => { put(raw); currentWeek = now; const r = Math.floor(seedNo / 2) % 2 ? own(c, Y2, false, { climb: 'hold' }) : tool(c, Y2, false); return r && r.ok ? tops() : null; }, w2 = again(wanted), g2 = again(gotten);
    if (w2 && g2) { saw('again'); g2.forEach((l, j) => { const w = j + 1; if (w >= c && kind[w] !== 'ahead' && !bad.length && Math.abs(l[0] - w2[j][0]) > (raw || dl(w) ? 2 : 1) * plate + 0.3) bad.push(['a trace at the second change', 'week ' + w, S(g2.map((x) => x[0])), 'without them ' + S(w2.map((x) => x[0])), 'before it ' + S(got.map((x) => x[0])), 'typed ' + S(typed.map((x) => x[0])), S(log), end + ' from ' + c + ' on: ' + unit(Y) + ' ' + S(climb) + ', then ' + unit(Y2) + (Math.floor(seedNo / 2) % 2 ? ' by the owner' : ' by the Coach'), nm + (kg ? ' kg' : ' lb'), 'lines ' + S(lines), 'light ' + light]); }); }
    put(gotten); }
  // a lighter week stays under the line of the working weeks beside it, where it was
  const under = (l) => l.map((x, j) => { const b = x && !x.work && [l.slice(0, j).filter((y) => y && y.work).pop(), l.slice(j + 1).filter((y) => y && y.work)[0]].filter(Boolean).map((y) => y.L); return !b || !b.length || x.P <= Math.max(...b) + 0.06; }), after = _progLine(getCustomRoutine().weeks, 0, (w) => _progHeavy(w, 'push', nm)), was = under(line);
  if (end !== 'swap') under(after).forEach((ok, j) => { if (!ok && was[j] && j >= c - 1) bad.push(['a lighter week over the others', 'week ' + (j + 1), S(got.map((l) => l[0])), 'stood ' + S(from.map((l) => l[0])), S(log), end + ' from ' + c + ' on: ' + unit(Y) + (n2 ? ' for ' + n2 : ''), 'lines ' + S(lines)]); });
  if (!edge && S(got) !== S(typed) && getCustomRoutine().weeks.slice(c - 1).some((w) => w.push.some((r) => r.alone)) && !Object.values(kind).includes('ahead')) bad.push(['a mark is left behind', S(log), end]);
  return { bad, met, did };
}
// Changes "from this week on" and nothing else, one after the other, as most programmes only ever know them, now and then a plate from a later week on (more is a step of the owner's own on a light lift). There the plain rule is all there is: as many pounds in every week as in this one, up to
// a quarter, and past that the same share. No week may be taken for one of its own, and no rounding for a step in the line.
serial('at random: changes from this week on, one after the other, go by the plain rule', () => using(seed(), async (app, p) => {
  const base = await p.evaluate(() => localStorage.getItem('kt_routine')), bad = [], met = {}; await p.evaluate('window.MAKE=' + MAKE);
  for (let s = SEED; s < SEED + RUNS && !bad.length; s++) { const o = await p.evaluate(PLAIN, [s, base]); Object.keys(o.met).forEach((k) => { met[k] = (met[k] || 0) + o.met[k]; }); o.bad.forEach((b) => bad.push([s].concat(b))); }
  assert(!bad.length, 'FP176_SEED=' + (bad[0] || [])[0] + ' FP176_RUNS=1: ' + J(bad).slice(0, 1800));
  assert(!(met['stands still'] > Math.max(1, RUNS / 200)), 'weeks that stand still: ' + met['stands still'] + ' of ' + RUNS);
  if (RUNS >= 300) eq(['owner', 'coach', 'weight', 'plus', 'off', 'carry', 'later', 'by pounds', 'by share', 'light lift', 'kg'].filter((k) => !(met[k] > 20)), [], 'met: ' + J(met));
}));
function PLAIN([seedNo, base]) {
  const { R, any, kg, pl, unit, nm, light, w0, two, put, dl, own, tool, tops, plate } = MAKE(seedNo, base), S = JSON.stringify, bad = [], met = {}, saw = (k) => { met[k] = (met[k] || 0) + 1; }, work = [6, 7, 8, 9, 10, 11, 12].filter((w) => !dl(w)), c = work[0], log = [];
  put(localStorage.getItem('kt_routine')); if (kg) saw('kg'); if (w0 < 60) saw('light lift');
  for (let q = 0, n = 3 + R(4); q < n && !bad.length; q++) {
    const was = tops().map((l) => l[0]), how = any(['owner', 'owner', 'coach', 'weight', 'plus', 'plus', 'off', 'carry', 'later']), from = how === 'later' ? any(work.slice(1)) : c, flat = work.every((w) => w < from || Math.abs(was[w - 1] - was[from - 1]) < 0.06);
    const N = how === 'plus' ? _progTargetLb({ weight: _prescribedLb(nm) }) : how === 'off' ? _snapU(_prescribedLb(nm) * 0.9) : how === 'later' ? pl(was[from - 1] + any([-1, 1]) * plate) : pl(any([was[c - 1], w0]) * (0.6 + R(19) / 20));
    if (!(N > 0) || Math.abs(N - was[from - 1]) < 0.06) continue; const mine = /owner|carry/.test(how) || (how === 'later' && q % 2); let o = { ok: true };
    if (how === 'plus') _writeLoadLocal(nm, N, 1); else if (how === 'off') _writeLoadLocal(nm, N, -1); else if (how === 'weight') o = executeCoachTool('set_exercise_weight', { name: nm, weight: +unit(N) }); else if (how === 'carry') carryForward('Push', nm, N, c - 1); else o = mine ? own(from, N, false) : tool(from, N, false);
    const got = tops().map((l) => l[0]), r = N / was[from - 1], by = (P) => r >= 0.75 && r <= 1.25 ? P + N - was[from - 1] : P * r; log.push([how, from, +unit(N)].join(' ')); saw(how); saw(r >= 0.75 && r <= 1.25 ? 'by pounds' : 'by share'); if (!o || !o.ok) { bad.push(['refused', S(o), S(log)]); break; }
    if (mine && flat) continue;   // a flat lift of the owner's climbs from then on
    const want = work.map((w) => (w < from ? was[w - 1] : w === from ? N : by(was[w - 1]))), over = work.map((w, i) => got[w - 1] - want[i]), near = (w, i) => Math.abs(over[i]) <= (w > from ? plate / 2 + 0.3 : 0.06) || (two && w > from && over[i] > 0 && over[i] <= 1.5 * plate + 0.3);   // the lighter of two rows, by its own share, may come out a plate above the other
    // Now and then the rounding of several changes still looks like a step on a light lift. Then the weeks after it stand still for a while; they never fall, nor go over the rule.
    if (!work.every(near) && work.every((w, i) => near(w, i) || (w > from && over[i] < 0 && got[w - 1] >= got[work[i - 1] - 1] - 0.06))) { saw('stands still'); break; }
    work.forEach((w, i) => { if (!bad.length && !near(w, i)) bad.push(['week ' + w + ': ' + got[w - 1] + ' where ' + Math.round(want[i] * 10) / 10 + ' is the plain rule', S(log), 'before ' + S(was.slice(5)), 'after ' + S(got.slice(5)), nm + (kg ? ' kg' : ' lb') + (two ? ' in two rows' : ''), 'light ' + light]); });
  }
  return { bad, met };
}
// At random: what the Coach writes for several weeks at once. All the working weeks that are left, be it but for one: that is as good as a programme that has always read so. Three weeks or more, and others left after them:
// those go as they would there, and the ones left get no load further than a tenth from what they had and what the new one comes to on the line they were on (a light one among them: its share of that). Two weeks: as said one by one.
// And it is all one whether he sends the weeks along that he leaves as they are.
serial('at random: several weeks the Coach writes at once are his line, or a stretch of it', () => using(seed(), async (app, p) => {
  const base = await p.evaluate(() => localStorage.getItem('kt_routine')), bad = [], met = {}; await p.evaluate('window.MAKE=' + MAKE);
  for (let s = SEED; s < SEED + RUNS && !bad.length; s++) { const o = await p.evaluate(BLOCK, [s, base]); Object.keys(o.met).forEach((k) => { met[k] = (met[k] || 0) + o.met[k]; }); o.bad.forEach((b) => bad.push([s].concat(b))); }
  assert(!bad.length, 'FP176_SEED=' + (bad[0] || [])[0] + ' FP176_RUNS=1: ' + J(bad).slice(0, 1800));
  if (RUNS >= 300) eq(['all', 'but one', 'stretch', 'two', 'whole', 'before 1', 'before 2', 'before 3', 'before 4', 'owner', 'coach', 'weight', 'plus', 'off', 'again', 'left'].filter((k) => !(met[k] > 5)), [], 'met: ' + J(met));
}));
function BLOCK([seedNo, base]) {
  const { R, any, pl, unit, nm, light, w0, put, dl, own, tool, tops, plate } = MAKE(seedNo, base), S = JSON.stringify, bad = [], met = {}, saw = (k) => { met[k] = (met[k] || 0) + 1; }, raw = () => localStorage.getItem('kt_routine');
  const work = [6, 7, 8, 9, 10, 11, 12].filter((w) => !dl(w)), top = (w) => _rowTop(_progHeavy(getCustomRoutine().weeks[w - 1], 'push', nm)), kind = any(['all', 'but one', 'stretch', 'two']); if (work.length < 5) return { bad, met };
  // the weeks he writes, and at what: a new line of his own, up to half as heavy or a third heavier
  const n = work.length, len = kind === 'stretch' ? 3 + R(n - 3) : 2, i0 = kind === 'all' || kind === 'but one' ? R(2) : R(n - len), left = kind === 'but one' ? i0 + 1 + R(n - i0 - 2) : -1, g = any([0.5, 0.6, 0.7, 0.8, 0.9, 1.1, 1.2, 1.3]), up = any([0, 2.5, 5].concat(kind === 'stretch' ? [w0 * g * 0.12] : []));
  const set = work.slice(i0, kind === 'all' || kind === 'but one' ? n : i0 + len).filter((w) => w !== work[left]), to = (w) => w0 * g + up * (w - 6), c = R(2) ? work[0] : any(set), before = R(5), whole = R(2);
  // before it: nothing, a weight of the Coach's from now on, a number of his for one of these weeks alone, a change of the owner's that is taken back, or a light week in his plan
  const line0 = tops(); if (before === 1) executeCoachTool('set_exercise_weight', { name: nm, weight: +unit(w0 * (0.85 + R(7) / 20)) }); if (before === 2) tool(any(set), w0 * any([0.5, 0.75, 1.2]), true); if (before === 3) { own(any(work), w0 * any([0.6, 0.8, 1.15]), false); _pgDo('reset:6/Push', null, null); }
  let dip = 0; const steep = tops().map((l) => l[0]).filter((x, i) => !dl(i + 1)).some((x, i, l) => i && l[i - 1] <= 0.85 * x);   // a light week cannot be told from a climb of a sixth at a step
  if (before === 4 && !steep) { const q = getCustomRoutine(), w = any(work.slice(1, -1)), g = any([0.5, 0.6]); dip = w; q.weeks[w - 1].push.forEach((r) => { if (r.name !== nm) return; r.weight = pl(r.weight * g); if (r.weights) r.weights = r.weights.map((v) => pl(v * g)); }); setCustomRoutine(q); }   // a light week of his nobody has spoken of
  saw('before ' + before);
  const was = tops(), from = raw(), base1 = before === 2 || before === 4 ? line0 : was, heavy = (w) => pl(to(w)), write = (weeks) => executeCoachTool('update_routine_weeks', { weeks: weeks.map((w) => { const W = getCustomRoutine().weeks[w - 1], q = set.includes(w) ? heavy(w) / top(w) : 1; return { wk: w, bName: W.bName, bColor: W.bColor, push: W.push.map((e) => { const f = (v) => +unit(e.name === nm ? v * q : v), r = { name: e.name, sets: e.sets, reps: e.reps, rpe: e.rpe, weight: f(e.weight), isMain: !!e.isMain }; if (e.weights) r.weights = e.weights.map(f); return r; }) }; }) });
  if (set.some((w) => Math.abs(heavy(w) - was[w - 1][0]) < plate / 2) || S(work.map((w) => was[w - 1][0])) === S(work.map(heavy))) return { bad, met };   // he changes every one of them
  const all = [6, 7, 8, 9, 10, 11, 12], o = write(whole ? all : set); if (!o || !o.ok) return { bad: [['the weeks were refused', S(o)]], met }; saw(kind); if (whole) saw('whole'); const made = raw(), had = tops();
  // the other way to the same programme: without a history, or week by week, or the weeks he leaves not sent
  const plain = () => { const r = JSON.parse(made); r.weeks.forEach((w) => { delete w.recOut; delete w.ord; w.push.forEach((e) => { delete e.alone; delete e.rec; delete e.mainBy; }); }); return S(r); };
  let ways = []; if (kind === 'all' || kind === 'but one') ways.push(['a programme that always read so', plain()]); if (kind === 'two') ways.push(['week by week, in either order'].concat([set, set.slice().reverse()].map((l) => { put(from); l.forEach((w) => write([w])); return raw(); }))); if (whole) { put(from); write(set); ways.push(['the others not sent', raw()]); }
  // then a change, and one more
  let mid = null; const Y = pl(w0 * (0.55 + R(17) / 20)), end = any(c === 6 ? ['owner', 'owner', 'coach', 'weight', 'plus', 'off'] : ['owner', 'coach']), hold = R(3) ? {} : { climb: 'hold' }, Y2 = pl(Y * any([1.05, 0.9, 1.25])), press = () => { currentWeek = 6; const L = _prescribedLb(nm); if (end === 'plus') _writeLoadLocal(nm, _progTargetLb({ weight: L }), 1); else if (end === 'off') _writeLoadLocal(nm, _snapU(L * 0.9), -1); else if (end === 'weight') executeCoachTool('set_exercise_weight', { name: nm, weight: +unit(Y) }); else if (end === 'coach') tool(c, Y, false); else own(c, Y, false, hold); };
  const go = (r, twice) => { put(r); press(); mid = tops(); if (twice) (seedNo % 4 < 2 ? own(c, Y2, false, hold) : tool(c, Y2, false)); return tops(); }, told = [kind + ' ' + S(set) + ' at ' + S(set.map(heavy)), 'before ' + before, whole ? 'all sent' : 'only these sent', end + ' from ' + c + ' on: ' + unit(Y) + (end === 'owner' ? ' ' + S(hold) : ''), 'then ' + unit(Y2), 'stood ' + S(had.map((l) => l[0])), nm + (kgs() ? ' kg' : ' lb'), 'light ' + light];
  function kgs() { return localStorage.getItem('kt_unit_w') === 'kg'; }
  [false, true].forEach((twice) => { if (bad.length) return; const got = go(made, twice), flat = hold.climb && (twice && seedNo % 4 < 2 || end === 'owner'); saw(twice ? 'again' : end);
    const after = mid; ways.forEach(([name, ...l]) => { const want = l.map((r) => go(r, twice)); if (!bad.length && !want.some((x) => S(got) === S(x))) bad.push(['not as ' + name + (twice ? ', at the second change' : ''), S(got.map((l) => l[0])), 'and there ' + S(want.map((x) => x.map((l) => l[0])))].concat(told)); });
    if (kind !== 'stretch' || bad.length) return;
    // in the stretch as in a programme without a history; after it within the bounds
    const want = go(plain(), twice), N = got[c - 1][0], z = work.find((w) => w > set[set.length - 1]), up1 = twice ? after[z - 1][0] / had[z - 1][0] : 1, prev = twice ? after : had;
    // what is typed on a way back goes no further than his line there
    if (c >= set[0] && !(twice && S(after) !== S(mid))) set.filter((w) => w >= c).forEach((w) => { const v = got[w - 1][0], x = want[w - 1][0], l = base1[w - 1][0] * up1, to = N * base1[w - 1][0] / base1[c - 1][0], hi = Math.max(prev[w - 1][0], l, to), lo = Math.min(prev[w - 1][0], l, to), t = 1.5 * plate + 0.3;
      if (!bad.length && Math.abs(v - x) > 0.06 && !flat && !(x > hi + t - plate && v >= hi - 1.5 * plate && v < x) && !(x < lo - t + plate && v <= lo + 1.5 * plate && v > x)) bad.push(['in the stretch, week ' + w + (twice ? ', at the second change' : ''), S(got.map((l) => l[0])), 'and without a history ' + S(want.map((l) => l[0]))].concat(told)); });
    if (!flat) work.filter((w) => w > (c < set[0] ? c : set[set.length - 1])).forEach((w) => { saw('left'); const h = had[w - 1][0], k = w === dip && !set.includes(w) ? h / base1[w - 1][0] : 1, y = N * k * base1[w - 1][0] / base1[c - 1][0], v = got[w - 1][0]; if (!bad.length && (v > 1.2 * Math.max(h, y, N * k) + 2 * plate || v < 0.8 * Math.min(h, y, N * k) - 2 * plate)) bad.push(['after the stretch, week ' + w + (twice ? ', at the second change' : '') + ': ' + v + ' where it had ' + h + ' and the new one comes to ' + Math.round(y), S(got.map((l) => l[0]))].concat(told)); });
  });
  return { bad, met };
}
