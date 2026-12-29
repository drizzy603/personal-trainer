// What a press on the programme's native screen does (build 69, web 20261229-10): saved, swapped, added, moved, taken off and put back, from
// the week it was pressed in on; each with its words, its Undo to the byte and what it refuses. The rules are the engine's own (specs 88,
// 103, 164, 167): here is that a press reaches them as the web's sheet does, and no week before it and no other day with it.
const { serial, J, eq, day, lift, plan, session, using } = require('../lib/workout')('171');
const { assert } = require('../lib/harness');

const light = (w) => w % 4 === 0;
const PUSH = (w) => [lift('Bench Press', light(w) ? 2 : 4, w < 9 ? 6 : 4, light(w) ? 130 : 170 + w * 5, { isMain: true }), lift('Overhead Press', 3, 10, light(w) ? 70 : 95), lift('Cable Fly', 3, 10, 30, { ss: true }), lift('Triceps Pushdown', 3, 10, 50)];
const LOG = () => session(-1, { 'Bench Press': [[185, 6], [185, 5]], 'Arnold Press': [[35, 10]] });
const seed = (o) => plan(PUSH, Object.assign({ week: 3, seed: { kt_sessions: J([LOG()]), kt_weights: J({ 'Bench Press': 185, 'Arnold Press': 35 }) }, edit: (r) => { r.startedAt = 0; r.weekPlan = ['Push', 'Pull', 'Rest', 'Push', 'Rest', 'Arms', 'Rest']; r.weeks.forEach((w, i) => { delete w.weekPlan; w.pull = [lift('Barbell Row', 4, 6, 135, { isMain: true }), lift('Barbell Curl', 3, 10, 50)]; w.arms = []; w.legs = []; w.bName = light(i + 1) ? 'Deload' : 'BASE'; }); } }, o || {}));
const KEYS = ['kt_routine', 'kt_sessions', 'kt_weights', 'kt_prs'];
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
  await one(p, 'save:3/Push/Bench Press', null, { sets: '5', count: '5' }, 'Bench Press: 5 sets of 5 from week 3 on'); await one(p, 'save:3/Push/Overhead Press', null, { swap: 'Arnold Press' }, 'Arnold Press instead of Overhead Press from week 3 on, with 3 sets of 10 at 35 lb', async () => eq(await names(p, 'Push', 7), 'Bench Press, Arnold Press, Cable Fly, Triceps Pushdown', 'in its place'));
  await quiet(p); eq([await press(p, 'save:3/Push/Bench Press', null, {}), await press(p, 'save:3/Push/Bench Press', null, { load: '185', sets: '4' }), await toast(p)], [{ ok: true }, { ok: true }, ''], 'nothing changed: nothing said');
}));

serial('B: added, taken off, put back; the main lift, the order, the coach\u2019s', () => using({ seed: seed() }, async (app, p) => {
  await one(p, 'add:3/Push', 'Arnold Press', null, 'Arnold Press added to Push from week 3 on', async () => eq(await has(p, 'Push', 2, 3, 4), ['2: Bench Press* 180x4x6, Overhead Press 95x3x10, Cable Fly 30x3x10, Triceps Pushdown 50x3x10', '3: Bench Press* 185x4x6, Overhead Press 95x3x10, Cable Fly 30x3x10, Triceps Pushdown 50x3x10, Arnold Press 35x3x10', '4: Bench Press* 130x2x6, Overhead Press 70x3x10, Cable Fly 30x3x10, Triceps Pushdown 50x3x10, Arnold Press 35x3x10'], 'at the weight it was done with, and in a lighter week as the day\u2019s cable work goes: the same'));
  const start = (await raw(p))[0]; await press(p, 'add:7/Push', 'Face Pull'); await one(p, 'add:3/Push', 'Arnold Press', null, 'Arnold Press added to Push from week 3 on', async () => eq(await names(p, 'Push', 7), 'Bench Press, Overhead Press, Cable Fly, Triceps Pushdown, Arnold Press, Face Pull', 'behind the lift it was put behind, in a longer week too')); await press(p, 'off:7/Push/Face Pull'); eq((await raw(p))[0], start, 'and as it was');
  await one(p, 'off:5/Push/Overhead Press', null, null, 'Overhead Press taken off Push from week 5 on', async () => { eq([await names(p, 'Push', 4), await names(p, 'Push', 5)], ['Bench Press, Overhead Press, Cable Fly, Triceps Pushdown', 'Bench Press, Cable Fly, Triceps Pushdown'], 'gone from there on'); });
  await one(p, 'main:3/Push/Overhead Press', null, null, 'Overhead Press is the main lift from week 3 on', async () => eq((await has(p, 'Push', 3))[0].match(/[A-Z][a-z A-Z]+\*/g), ['Overhead Press*'], 'one main lift')); await quiet(p); eq([await press(p, 'main:3/Push/Bench Press'), await toast(p)], [{ ok: true }, ''], 'it is that already');
  await one(p, 'place:3/Push/Overhead Press', '0', null, 'Overhead Press moved up from week 3 on', async () => eq(await names(p, 'Push', 3), 'Overhead Press, Bench Press, Cable Fly, Triceps Pushdown', 'first')); await one(p, 'place:3/Push/Bench Press', '9', null, 'Bench Press moved down from week 3 on', async () => eq(await names(p, 'Push', 3), 'Overhead Press, Cable Fly, Triceps Pushdown, Bench Press', 'last, behind the two')); eq(await press(p, 'place:3/Push/Overhead Press', '1'), { ok: true }, 'where it is');
  // what was changed, and the ways back
  await press(p, 'off:3/Pull/Barbell Row'); await press(p, 'off:3/Pull/Barbell Curl'); await one(p, 'back:3/Pull/Barbell Curl', null, null, 'Barbell Curl is back on Pull', async () => eq(await names(p, 'Pull', 3), 'Barbell Curl', 'the one that was asked for')); await press(p, 'back:3/Pull/Barbell Row'); await press(p, 'place:3/Push/Bench Press', '1'); await press(p, 'save:3/Push/Overhead Press', null, { load: '100', climb: 'hold' }); await press(p, 'save:3/Push/Cable Fly', null, { swap: 'Pec Deck' });
  await one(p, 'back:3/Pull/Barbell Curl', null, null, 'Barbell Curl is back on Pull', async () => eq(await names(p, 'Pull', 3), 'Barbell Row, Barbell Curl', 'there')); await one(p, 'order:3/Push', null, null, 'Push is in the coach\u2019s order again', async () => eq(await names(p, 'Push', 3), 'Bench Press, Overhead Press, Pec Deck, Triceps Pushdown', 'and changed as it is'));
  await one(p, 'coach:3/Push/Overhead Press', null, null, 'Overhead Press is as the coach had it', async () => eq((await has(p, 'Push', 3))[0].includes('Overhead Press 95x3x10'), true, '95 lb')); await one(p, 'coach:3/Push/Pec Deck', null, null, 'Cable Fly is back on Push', async () => eq(await names(p, 'Push', 3), 'Overhead Press, Bench Press, Cable Fly, Triceps Pushdown', 'in its place'));
  await quiet(p); eq(await press(p, 'reset:3/Push'), { ok: true }, 'asked first'); const was = await raw(p); eq([await p.evaluate(() => [...document.querySelectorAll('.kt-close-sheet-ttl,.kt-close-sheet-sub')].map((e) => e.textContent)), await toast(p)], [['Back to the coach\u2019s Push?', 'Your changes to Push from week 3 on go. You can undo it right after.'], ''], 'the question');
  eq(await p.evaluate(() => { const b = lsGet('kt_routine_backup'); delete b._w; delete b._clock; return [JSON.stringify(b), localStorage.getItem('kt_routine_backup_scope')]; }), [start, 'programme'], 'one visit is one step for Restore previous programme');
  await p.click('.kt-close-sheet-btn[id]'); eq([await toast(p), await names(p, 'Push', 3)], ['Push is the coach\u2019s again', 'Bench Press, Overhead Press, Cable Fly, Triceps Pushdown'], 'all of it back'); await undo(p); eq(await raw(p), was, 'and undone');
}));

serial('B: an empty day filled, and a name the library does not have', () => using({ seed: seed() }, async (app, p) => {
  await one(p, 'build:3/Arms', J(['Close Grip Bench Press', 'Barbell Curl', 'Hammer Curl']), null, '3 exercises on Arms from week 3 on', async () => eq(await has(p, 'Arms', 2, 3), ['2: ', '3: Close Grip Bench Press* 0x4x6, Barbell Curl 50x3x10, Hammer Curl 0x3x10'], 'with the sets and reps of that week, at weights known')); const own = () => p.evaluate(() => getCustomExercises().map((e) => e.name + ', ' + e.cat));
  eq(await own(), [], 'all of them known'); await one(p, 'add:3/Pull', 'Sandbag Heave', null, 'Sandbag Heave added to Pull from week 3 on'); eq(await own(), ['Sandbag Heave, Pull'], 'an exercise of their own'); await press(p, 'add:3/Pull', 'dumbbell lateral raise'); eq(await own(), ['Sandbag Heave, Pull'], 'a name the library knows in other words makes none');
  await press(p, 'save:3/Push/Overhead Press', null, { swap: 'Stone Press' }); eq([await own(), await names(p, 'Push', 3)], [['Sandbag Heave, Pull', 'Stone Press, Push'], 'Bench Press, Stone Press, Cable Fly, Triceps Pushdown'], 'nor does a swap need the library');
}));

// Put in before the weeks it stood in already, a lift took its new weight into those as well: 50 lb from week 5 on became 35 (29 Dec 2026).
serial('B: an exercise put in before the weeks that have it leaves those as they are', () => using({ seed: seed() }, async (app, p) => {
  const all = (slot, n) => p.evaluate(([k, n]) => getCustomRoutine().weeks.map((w) => ((w[k] || []).find((r) => r.name === n) || { weight: '-' }).weight).join(' '), [slot, n]);
  await press(p, 'add:5/Push', 'Arnold Press'); await press(p, 'save:5/Push/Arnold Press', null, { load: '50', climb: 'hold' }); const later = '50 50 50 50 50 50 50 50'; eq(await all('push', 'Arnold Press'), '- - - - ' + later, 'from week 5 on, at a weight of its own');
  await one(p, 'add:3/Push', 'Arnold Press', null, 'Arnold Press added to Push from week 3 on', async () => eq(await all('push', 'Arnold Press'), '- - 35 35 ' + later, 'on the day'));
  await press(p, 'build:5/Arms', J(['Barbell Curl'])); await press(p, 'save:5/Arms/Barbell Curl', null, { load: '80', climb: 'hold' }); const had = (await all('arms', 'Barbell Curl')).slice(8); assert(/^80 80 80 /.test(had), had); await one(p, 'build:3/Arms', J(['Barbell Curl', 'Hammer Curl']), null, '2 exercises on Arms from week 3 on', async () => eq(await all('arms', 'Barbell Curl'), '- - 50 30 ' + had, 'an empty day, with a lighter week'));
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
  await one(p, `log.lift:${K}`, 'Dips', { load: '0', count: '12' }, 'Dips added', async () => eq((await sets())[2], 'Dips 0x12', 'behind the others')); await quiet(p); eq([await press(p, `log.set:${K}/0/0`, null, { load: '185' }), await toast(p)], [{ ok: true }, ''], 'as it stands');
  const no = []; for (const a of [[`log.set:${K}/0/1`, null, { count: '0' }], [`log.set:${K}/5/0`, null, {}], [`log.name:${K}/1`, 'Bench Press'], ['log.set:1:2026-01-01/0/0', null, {}], [`log.drop:${K}`]]) { const o = await press(p, ...a); no.push([o.error, o.field, o.text].filter(Boolean).join(': ')); } eq(no, ['invalid: count: Say how many reps you did.', 'stale', 'invalid: Bench Press is in this workout already.', 'stale', 'bad-args'], 'why not');
}));

serial('E: a hundred and fifty presses at random: no week before, no other day, no lift twice, one main lift', () => using({ seed: seed() }, async (app, p) => {
  const seedNo = Number(process.env.FP171_SEED) || (Date.now() % 1e6);
  const out = await p.evaluate((seedNo) => {
    let x = seedNo, did = 0; const R = (n) => { x = (x * 1103515245 + 12345) & 0x7fffffff; return (x >> 8) % n; }, S = JSON.stringify, bad = [], N = ['Arnold Press', 'Dips', 'Hammer Curl', 'Pec Deck', 'Face Pull', 'Leg Press', 'Bench Press', 'Barbell Curl', 'Skull Crushers'];
    window._ktConfirm = (o) => o.onConfirm(); window.render = () => {};
    for (let n = 0; n < 150 && !bad.length; n++) {
      const slot = ['Push', 'Pull', 'Arms'][R(3)], k = slot.toLowerCase(), w = 3 + R(10), W = getCustomRoutine().weeks, rows = W[w - 1][k] || [], r = rows.length ? rows[R(rows.length)].name : 'x', what = ['save', 'save', 'save', 'add', 'off', 'main', 'place', 'back', 'order', 'coach', 'reset', 'build'][R(12)], at = w + '/' + slot;
      const out0 = _progOut(W[w - 1], k), f = what !== 'save' ? null : R(4) === 0 ? { swap: N[R(N.length)] } : { load: String(R(60) * 5), sets: R(2) ? String(1 + R(6)) : undefined, count: R(2) ? String(1 + R(12)) : undefined, 'for': R(3) ? 'on' : 'only', same: R(2) ? 'same' : 'every' };
      const id = what + ':' + at + (/^(add|order|reset|build)$/.test(what) ? '' : '/' + (what === 'back' && out0.length ? out0[R(out0.length)].row.name : r)), v = what === 'add' ? N[R(N.length)] : what === 'place' ? String(R(6)) : what === 'build' ? S([N[0], N[1]]) : null;
      const was = localStorage.getItem('kt_routine'), o = _pgDo(id, v, f), now = localStorage.getItem('kt_routine'); if (o.ok) did++; if (!o.ok && now !== was) bad.push([n, id, v, f, 'refused and written']);
      const A = JSON.parse(was).weeks, B = JSON.parse(now).weeks;
      B.forEach((b, i) => { ['push', 'pull', 'arms', 'legs'].forEach((d) => { const l = (b[d] || []).map((q) => q.name); if ((i < w - 1 || d !== k || (f && f['for'] === 'only' && i > w - 1)) && S(b[d]) !== S(A[i][d])) bad.push([n, id, v, f, 'week ' + (i + 1) + ' ' + d + ' moved']); if (new Set(l).size !== l.length) bad.push([n, id, v, f, 'twice', i + 1, l]); if ((b[d] || []).filter((q) => q.isMain).length > 1) bad.push([n, id, v, f, 'two main lifts', i + 1]); }); });
      if (o.ok && now !== was) { const t = document.getElementById('toast'), keep = R(3); if (!t.classList.contains('show')) bad.push([n, id, 'said nothing']); if (!keep) { _toastUndo(); if (localStorage.getItem('kt_routine') !== was) bad.push([n, id, v, f, 'its Undo is not the byte']); } }
    }
    return { bad: bad.slice(0, 3), did };
  }, seedNo);
  assert(!out.bad.length && out.did > 60, 'seed ' + seedNo + ': ' + J(out).slice(0, 900));
}));

// Until web 20261229-10 a lift put back while another was still out took the place it had been written down with, whatever had come back or
// gone since: Barbell Row and then Barbell Curl taken off, Row and then Curl put back, and Curl stood first.
serial('F: taken off and put back one at a time in any order, a day keeps its order', () => using({ seed: seed() }, async (app, p) => {
  const seedNo = Number(process.env.FP171_SEED) || (Date.now() % 1e6);
  const out = await p.evaluate((seedNo) => {
    let x = seedNo; const R = (n) => { x = (x * 1103515245 + 12345) & 0x7fffffff; return (x >> 8) % n; }, S = JSON.stringify, bad = [], raw = localStorage.getItem('kt_routine'); window.render = () => {}; let back = 0;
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
