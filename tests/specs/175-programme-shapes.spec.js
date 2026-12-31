// The programme's native screen pressed at random over programmes made at random (30 Dec 2026): in pounds and in kilos, with ranges, "Max", a list
// of repetitions, holds, loads on top of body weight, sets that climb, an exercise some weeks do not have, a superset, lighter weeks here and there.
// Spec 171's own random cases (E, G, H) know pounds and plain repetitions. FP175_RUNS programmes from FP175_SEED on, 60 presses each: about 50 a second.
// In the second case the Coach changes exercises with his tool in between. To follow one programme: FP175_SEED=<n> FP175_RUNS=1 FP175_DAY='["Push",[8,9]]'
// prints that day in those weeks after each press that changed something.
const { serial, J, eq, lift, plan, using } = require('../lib/workout')('175');
const { assert } = require('../lib/harness');
const RUNS = Number(process.env.FP175_RUNS || 150), SEED = Number(process.env.FP175_SEED || (Date.now() % 1e6)), DAY = process.env.FP175_DAY ? JSON.parse(process.env.FP175_DAY) : null;

const pressed = (name, tool) => serial(name, () => using({ seed: plan(() => [lift('Bench Press', 3, 5, 200, { isMain: true })], { week: 3, edit: (r) => { r.startedAt = 0; r.weekPlan = ['Push', 'Pull', 'Rest', 'Push', 'Rest', 'Arms', 'Rest']; } }) }, async (app, p) => {
  if (DAY) p.on('console', (m) => { if (m.text()[0] === '#') console.log(m.text()); });
  const base = await p.evaluate(() => localStorage.getItem('kt_routine')), all = {}, bad = []; let did = 0;
  for (let s = SEED; s < SEED + RUNS && !bad.length; s++) { const o = await p.evaluate(ONE, [s, base, tool, DAY]); did += o.did; Object.keys(o.saw).forEach((k) => { all[k] = (all[k] || 0) + o.saw[k]; }); o.bad.forEach((b) => bad.push([s].concat(b))); }
  assert(!bad.length, 'FP175_SEED=' + (bad[0] || [])[0] + ' FP175_RUNS=1: ' + J(bad).slice(0, 1600));
  // that it has met what it is for
  if (RUNS >= 100) { assert(did > RUNS * 30, did + ' presses that did something'); eq(['kg', 'lb', 'range', 'Max', 'list', 'hold', 'body', 'climbs', 'gap', 'superset', 'bare', 'save', 'again', 'swap', 'add', 'off', 'main', 'place', 'back', 'order', 'coach', 'reset'].concat(tool ? ['tool'] : []).filter((k) => !(all[k] > 3)), [], 'met: ' + J(all)); }
}));
pressed('at random, days of every shape: what is typed stands, what is said is so, the coach\u2019s day comes back, Undo to the byte', false);
pressed('and with the Coach at it in between: the numbers he names are on the day, and nothing is torn', true);

// One programme and its presses, in the page.
function ONE([seedNo, base, tool, day]) {
  let x = seedNo * 7919 + 13, did = 0; const his = {}; const R = (n) => { x = (x + 0x6D2B79F5) >>> 0; let t = Math.imul(x ^ (x >>> 15), x | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) % n; }, any = (a) => a[R(a.length)], S = JSON.stringify, bad = [], saw = {}, say = (...m) => bad.push(m), met = (k) => { saw[k] = (saw[k] || 0) + 1; };
  const kg = seedNo % 2 === 1; met(kg ? 'kg' : 'lb'); localStorage.setItem('kt_unit_w', kg ? 'kg' : 'lb'); localStorage.setItem('kt_routine', base); ['kt_custom_ex', 'kt_weights', 'kt_routine_backup'].forEach((k) => localStorage.removeItem(k)); _lsCache = {};
  window._ktConfirm = (q) => q.onConfirm(); window.render = () => {};
  const G = ['Bench Press', 'Overhead Press', 'Barbell Row', 'Hammer Curl', 'Cable Fly', 'Triceps Pushdown', 'Face Pull', 'Leg Press', 'My Own Lift'], BODY = ['Pull-Up', 'Dips', 'Push-Up'], HOLD = ['Plank', 'Wall Sit', 'Dead Hang'], POOL = G.concat(BODY, HOLD, ['Skull Crushers', 'Arnold Press', 'Side Plank', 'Chin-Up']);
  const plates = (lb) => kg ? wStore(Math.round(lb / 2.20462 / 1.25) * 1.25) : Math.round(lb / 2.5) * 2.5, light = any([[4, 8, 12], [6, 12], []]);
  // a day: what each of its exercises is, and the day it makes in week w
  const aDay = () => {
    const names = G.concat(BODY, HOLD), l = [], n = 1 + R(5);
    while (l.length < n) {
      const nm = names.splice(R(names.length), 1)[0], held = HOLD.includes(nm), body = BODY.includes(nm), sets = 1 + R(5), how = held ? 'hold' : any(['', '', 'range', 'range', 'Max', 'list']), w = held ? 0 : body ? any([0, 0, 10, 25]) : any([0, 45, 95, 135, 200]);
      const e = { nm, sets, w, gap: R(4) ? 0 : 1 + R(12), rpe: any([7, 8, 8, 9, 10]), step: any([0, 0, 2.5, 5]), climbs: w > 0 && R(5) === 0 && sets > 1, reps: how === 'hold' ? any([20, 30, 45, 60]) : how === 'range' ? any(['8-10', '6-8', '10-12']) : how === 'Max' ? 'Max' : how === 'list' ? Array.from({ length: sets }, (_, i) => 12 - 2 * i) : 3 + R(12) };
      l.push(e); if (how) met(how); if (body && w) met('body'); if (!held && !w) met('bare'); if (e.climbs) met('climbs'); if (e.gap) met('gap');
    }
    const ss = l.length > 1 && R(3) === 0 ? R(l.length - 1) : -1, main = R(4) ? 0 : -1, there = (e, w) => !e.gap || w < e.gap; if (ss >= 0) met('superset');
    return (w) => l.map((e, i) => {
      if (!there(e, w)) return null; const t = e.w ? plates((e.w + e.step * w) * (light.includes(w) ? 0.6 : 1)) : 0, r = { name: e.nm, sets: e.sets, reps: Array.isArray(e.reps) ? e.reps.slice() : e.reps, weight: t, rpe: e.rpe };
      if (e.climbs) { r.weights = Array.from({ length: e.sets }, (_, k) => plates(t * (1 - 0.1 * (e.sets - 1 - k)))); r.weight = r.weights[e.sets - 1]; } if (i === main) r.isMain = true; if (i === ss && there(l[i + 1], w)) r.ss = true; return r;
    }).filter(Boolean);
  };
  const D = { push: aDay(), pull: aDay(), arms: aDay() }, cr = JSON.parse(base); cr.weeks.forEach((w, i) => { w.bName = light.includes(i + 1) ? 'Deload' : 'BASE'; delete w.recOut; delete w.ord; Object.keys(D).forEach((k) => { w[k] = D[k](i + 1); }); }); setCustomRoutine(cr);
  const first = JSON.parse(localStorage.getItem('kt_routine')).weeks, row = (w, k, nm) => (w[k] || []).find((q) => q.name === nm), oddly = (r) => (Array.isArray(r.weights) && r.weights.length !== +r.sets) || (Array.isArray(r.reps) && r.reps.length !== +r.sets);
  const coachs = (w, k) => S((w[k] || []).map((r) => { const o = {}; Object.keys(r).sort().forEach((q) => { if (r[q] !== false && r[q] !== undefined && !(q === 'alone' && !r[q])) o[q] = r[q]; }); return o; }));
  const top = (r) => r ? Math.max(...(Array.isArray(r.weights) && r.weights.length ? r.weights : [r.weight]).slice(0, +r.sets || 1).map((y) => parseFloat(y) || parseFloat(r.weight) || 0)) : null;
  // he can have an exercise in two rows himself: swapped away by the owner, added again by him, and swapped away or taken off once more
  const twice = (w, k) => { const l = (w[k] || []).filter((z) => z.rec !== null).map((z) => (z.rec || z).name).concat(((w.recOut || {})[k] || []).map((e) => e.row.name)); return new Set(l).size !== l.length; };
  // what the Coach asks of his tool, and what has to stand on the day after his yes
  const asks = (Slot, w, r) => { const act = any(['change', 'change', 'add', 'remove', 'swap']); return Object.assign({ day: Slot, exercise: act === 'add' ? any(POOL) : r, action: act, from_week: w }, R(2) ? { weight: kg ? R(60) * 2.5 : R(60) * 5 } : {}, R(3) ? {} : { sets: 1 + R(6) }, R(3) ? {} : { reps: any([1 + R(15), '8-10', 30]) }, R(4) ? {} : { rpe: 6 + R(5) },
    act === 'swap' ? { rename_to: any(POOL) } : {}, R(4) ? {} : { only_this_week: true }, R(4) ? {} : { every_week: true }, R(8) ? {} : { make_main: true }); };
  const got = (q, w, l, no) => {
    const nm = q.rename_to || q.exercise, e = (l || []).find((z) => z.name.toLowerCase() === nm.toLowerCase()), low = _isDeloadWk(w) && !q.only_this_week; if (q.action === 'remove') { if (e) no('taken off by the Coach, and there', S(e)); return; } if (!e) { no('his tool said yes, and it is not there'); return; }
    if (low && q.action === 'add') return;   // from a lighter week on: it has what the day\u2019s others have there
    if (q.sets && +e.sets !== q.sets) no('the Coach\u2019s sets', S(e)); if (q.rpe && +e.rpe !== q.rpe) no('the Coach\u2019s effort', S(e)); if (typeof q.reps === 'number' && String([].concat(e.reps)[0]) !== String(q.reps)) no('the Coach\u2019s repetitions', S(e));
    if (q.weight > 0 && !low && Math.abs(wDisp(top(e)) - q.weight) > (kg ? 0.63 : 1.26)) no('the Coach\u2019s weight', S(e), wDisp(top(e))); if (q.make_main && !e.isMain) no('the Coach\u2019s main lift', S(e));
  };
  const line = (z) => z.name + (z.isMain ? '*' : '') + (z.ss ? '+' : '') + ' ' + z.sets + 'x' + [].concat(z.reps).join('/') + ' ' + [].concat(z.weights || z.weight).join('/'), shown = (id, v, f) => console.log('#' + id + ' ' + S(v) + ' ' + S(f) + day[1].map((q) => { const w = getCustomRoutine().weeks[q - 1], k = day[0].toLowerCase(); return '\n    week ' + q + ': ' + (w[k] || []).map((z) => line(z) + (z.rec ? ' [' + line(z.rec) + ']' : z.rec === null ? ' [added]' : '')).join(', ') + (_progOut(w, k).length ? ' OUT ' + _progOut(w, k).map((e) => line(e.row) + ' at ' + e.at).join(', ') : ''); }).join(''));
  let alone = null;   // what was changed for one week alone just now: every second time the weight it has there is said again, now from that week on
  for (let n = 0; n < 60 && !bad.length; n++) {
    const redo = alone && R(2) ? alone : null; alone = null;
    const slot = redo ? redo.slot : any(['Push', 'Pull', 'Arms']), k = slot.toLowerCase(), w = redo ? redo.w : 3 + R(10), W = getCustomRoutine().weeks, rows = W[w - 1][k] || [], r0 = redo ? row(W[w - 1], k, redo.nm) : rows.length ? any(rows) : null, r = r0 ? r0.name : 'x', at = w + '/' + slot, out = _progOut(W[w - 1], k);
    const what = redo ? 'save' : any(['save', 'save', 'save', 'save', 'add', 'off', 'main', 'place', 'back', 'order', 'coach', 'reset'].concat(tool ? ['tool', 'tool', 'tool', 'tool', 'tool'] : [])), swap = what === 'save' && !redo && R(4) === 0 && any(POOL);
    const f = what !== 'save' ? null : Object.assign({}, swap ? { swap } : {}, R(3) ? { load: String(kg ? any([R(80) * 1.25, R(40) * 2.5, R(60)]) : any([R(60) * 5, R(120) * 2.5, R(300)])) } : {}, R(3) === 0 ? { sets: String(1 + R(6)) } : {}, R(3) === 0 ? { count: String(any([1 + R(15), 20 + R(60)])) } : {}, R(4) === 0 ? { effort: String(6 + R(5)) } : {}, { 'for': R(3) ? 'on' : 'only', same: R(2) ? 'same' : 'every', climb: R(3) ? 'climb' : 'hold' });
    if (redo) { ['sets', 'count', 'effort'].forEach((q) => delete f[q]); f.load = String(wDisp(top(r0) || 0)); f['for'] = 'on'; met('again'); }
    const id = what + ':' + at + (/^(add|order|reset)$/.test(what) ? '' : '/' + (what === 'back' && out.length ? any(out).row.name : r)), v = what === 'add' ? any(POOL) : what === 'place' ? String(R(6)) : null, was = localStorage.getItem('kt_routine'), q = what === 'tool' ? asks(slot, w, r) : null, no = (t, ...m) => say(t, n, id, v, q || f, S(r0), ...m); let told = null, o = null;
    try { told = what === 'save' && _pgLift(at + '/' + r, f); if (q) { const y = executeCoachTool('edit_programme_exercise', q); o = { ok: !!y.ok, text: y.ok ? y.message : y.error }; } else o = _pgDo(id, v, f); } catch (e) { no('it threw', String(e.stack || e).slice(0, 300)); break; }
    const now = localStorage.getItem('kt_routine'), A = JSON.parse(was).weeks, B = JSON.parse(now).weeks, wrote = now !== was, only = q ? !!q.only_this_week : f && f['for'] === 'only', nulls = (t) => /null|NaN/.test(t.replace(/"rec":null/g, '')); if (o.ok && wrote) { did++; met(what); if (swap) met('swap'); if (q) his[k] = true; if (day && slot === day[0]) shown(id, v, q || f); }
    if (!o.ok && wrote) no('refused, and written'); if (what === 'save' && !o.ok && told && told.can) no('its sheet offered Save, and it was refused', S(o)); if (nulls(now) && !nulls(was)) no('a hole in the programme');
    const words = [told && told.say, told && told.sets, o.text, document.getElementById('toast').textContent].filter(Boolean).join(' | '); if (/NaN|undefined|null|\[object| {2}/.test(words)) no('broken words', words);
    B.forEach((b, i) => ['push', 'pull', 'arms', 'legs'].forEach((d) => {
      const l = b[d] || [], a = A[i][d] || [], in_ = 'week ' + (i + 1) + ' ' + d; if ((i < w - 1 || d !== k || (only && i > w - 1)) && S(b[d]) !== S(A[i][d])) no('a day it is not for', in_);
      if (new Set(l.map((q) => q.name)).size !== l.length && !twice(A[i], d)) no('twice', in_, l.map((q) => q.name)); if (new Set(l.filter((q) => q.isMain).map((q) => q.name)).size > 1) no('two main lifts', in_);
      l.forEach((q, j) => { const y = a.find((z) => z.name === q.name), t = top(q); if (!(+q.sets >= 1)) no('no sets', in_, S(q)); if (oddly(q) && !(y && oddly(y))) no('its lists are not as long as its sets', in_, S(y), S(q)); if (q.ss && !l[j + 1]) no('a superset with nothing', in_); if (t > 0 && Math.abs(_snapU(t) - t) > 0.051 && !(y && Math.abs(top(y) - t) < 0.01)) no('off the plates', in_, S(y), S(q)); });
    }));
    if (what === 'save' && o.ok && wrote) {
      if (only) alone = { slot, w, nm: swap || r }; const nm = swap || r, q = row(B[w - 1], k, nm), tops = B.map((b) => { const t = (b[k] || []).filter((y) => y.name === nm).map((y) => top(y) || 0); return t.length ? wDisp(Math.max(...t)) : null; }); if (!q) { no('not there'); break; }   // in two rows of a day it stands at the heavier one
      if (told.next && told.next.some((y, i) => i >= w - 1 && Math.abs((y || 0) - (tops[i] || 0)) > 0.01)) no('the picture over Save', S(told.next), S(tops)); const again = _pgLift(at + '/' + nm); if (told.sets !== again.sets) no('the sheet said ' + told.sets + ', and says ' + again.sets);
      if (f.load !== undefined && Math.abs(+f.load - tops[w - 1]) > (kg ? 0.63 : 1.26) && Math.abs(wDisp(_snapU(wStore(+f.load))) - tops[w - 1]) > 0.01) no('the weight typed', S(q)); if (f.sets !== undefined && +q.sets !== +f.sets) no('the sets typed', S(q));
      if (f.count !== undefined && !told.count.fixed && [].concat(q.reps).some((y) => String(y) !== f.count)) no('the repetitions typed', S(q)); if (f.effort !== undefined && told.effort && +q.rpe !== +f.effort) no('the effort chosen', S(q));
    }
    if (q && o.ok) got(q, B[w - 1], B[w - 1][k], no);
    if (what === 'reset' && o.ok && wrote && !his[k]) B.forEach((b, i) => { if (i >= w - 1 && coachs(b, k) !== coachs(first[i], k)) no('not the coach\u2019s day', 'week ' + (i + 1), coachs(b, k), coachs(first[i], k)); });
    if (!q && o.ok && wrote) { if (!document.getElementById('toast').classList.contains('show')) no('nothing said'); if (!R(3)) { _toastUndo(); if (localStorage.getItem('kt_routine') !== was) no('its Undo'); } }
  }
  return { bad, did, saw };
}
