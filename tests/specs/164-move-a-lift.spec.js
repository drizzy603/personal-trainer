// An exercise can be moved up or down within its day (web 20261229-3): from the week it is done in on, a superset whole,
// past the same lifts in every later week. The order the coach wrote is kept beside it (week.ord), for "Put it back" and Reset.
const { serial, J, eq, dow, lift, plan, using } = require('../lib/workout')('164');
const { assert } = require('../lib/harness');

const day = (names, o) => names.map((n, i) => lift(n.replace('+', ''), 3, 10, 50 + i * 5, Object.assign({ isMain: i === 0 }, /\+$/.test(n) ? { ss: true } : {}, o || {})));
const PUSH = ['Bench Press', 'Overhead Press', 'Cable Fly+', 'Triceps Pushdown', 'Lateral Raise'];
// The order of a day in every week, a superset's opener with its +.
const orders = (p, slot) => p.evaluate((k) => getCustomRoutine().weeks.map((w) => (w[k] || []).map((r) => r.name + (r.ss ? '+' : '')).join(' ')), slot || 'push');
const move = (p, name, to, week, o) => p.evaluate(([n, t, w, o]) => _commitRoutine((cr) => _progMove(cr, 'push', n, t, w - 1, o), { scope: 'test' }), [name, to, week, o || null]);
const twelve = (f) => Array.from({ length: 12 }, (_, i) => f(i + 1));

serial('A: it moves from this week on, and the weeks before stay as they were', () => using({ seed: plan(day(PUSH)) }, async (app, p) => {
  const was = PUSH.join(' '), up = 'Bench Press Lateral Raise Overhead Press Cable Fly+ Triceps Pushdown';
  eq(await move(p, 'Lateral Raise', 1, 6), 7, 'weeks changed'); eq(await orders(p), twelve((w) => (w < 6 ? was : up)), 'up by two places');
  await move(p, 'Lateral Raise', 3, 6); eq(await orders(p), twelve(() => was), 'and down to the end again');
  await move(p, 'Bench Press', 1, 6, { onlyThisWeek: true }); eq(await orders(p), twelve((w) => (w === 6 ? 'Overhead Press Bench Press Cable Fly+ Triceps Pushdown Lateral Raise' : was)), 'one week alone, the main lift too');
  eq(await p.evaluate(() => getCustomRoutine().weeks[5].push.map((r) => [r.name, !!r.isMain, r.rec === undefined])[1]), ['Bench Press', true, true], 'it stays the main lift, and no row reads as changed');
  eq([await move(p, 'Bench Press', 1, 6), await move(p, 'Nothing', 1, 6), await move(p, 'Lateral Raise', 99, 6), await move(p, 'Overhead Press', -4, 6)], [0, 0, 0, 0], 'where it stands, one that is not there, past either end');
}));

serial('A: a superset moves whole, and nothing lands between its two lifts', () => using({ seed: plan(day(PUSH)) }, async (app, p) => {
  const at = async (name, to) => { await move(p, name, to, 1); return (await orders(p))[0]; };
  eq(await at('Triceps Pushdown', 0), 'Cable Fly+ Triceps Pushdown Bench Press Overhead Press Lateral Raise', 'its second lift takes the first along');
  eq(await at('Lateral Raise', 1), 'Cable Fly+ Triceps Pushdown Lateral Raise Bench Press Overhead Press', 'right behind the pair');
  eq(await at('Lateral Raise', 0), 'Lateral Raise Cable Fly+ Triceps Pushdown Bench Press Overhead Press', 'and past both of it');
  eq(await at('Cable Fly', 3), 'Lateral Raise Bench Press Overhead Press Cable Fly+ Triceps Pushdown', 'to the end');
}));

// Weeks 1 to 7 as above; from week 8 on another block: no Overhead Press, a new lift, the raise early.
const LATER = ['Bench Press', 'Lateral Raise', 'Incline Press', 'Cable Fly+', 'Triceps Pushdown'];
serial('A: a week with other lifts goes past the ones it has, and one that has it there already stays', () => using({ seed: plan((w) => day(w < 8 ? PUSH : w < 11 ? LATER : ['Bench Press', 'Incline Press'])) }, async (app, p) => {
  await move(p, 'Lateral Raise', 1, 6);   // over the pair and the press: in week 8 it stands before the pair already
  eq((await orders(p)).slice(5), ['Bench Press Lateral Raise Overhead Press Cable Fly+ Triceps Pushdown', 'Bench Press Lateral Raise Overhead Press Cable Fly+ Triceps Pushdown'].concat(Array(3).fill(LATER.join(' ')), Array(2).fill('Bench Press Incline Press')), 'the raise');
  await move(p, 'Bench Press', 2, 6);   // past the raise and the press
  eq((await orders(p)).slice(5), ['Lateral Raise Overhead Press Bench Press Cable Fly+ Triceps Pushdown', 'Lateral Raise Overhead Press Bench Press Cable Fly+ Triceps Pushdown'].concat(Array(3).fill('Lateral Raise Bench Press Incline Press Cable Fly+ Triceps Pushdown'), Array(2).fill('Bench Press Incline Press')), 'the bench');
}));

serial('B: the coach\u2019s order is kept once, and put back on its own or with the day', () => using({ seed: plan(day(PUSH)) }, async (app, p) => {
  const ord = () => p.evaluate(() => getCustomRoutine().weeks.map((w) => (w.ord ? w.ord.push.join(' ') : '')));
  const was = PUSH.join(' '), names = was.replace('+', '');
  await move(p, 'Lateral Raise', 1, 6); await move(p, 'Bench Press', 2, 6); eq(await ord(), twelve((w) => (w < 6 ? '' : names)), 'the first move keeps it, the second does not');
  await p.evaluate(() => _commitRoutine((cr) => _progOrdBack(cr, 'push', 5), { scope: 'test' })); eq([await orders(p), await ord()], [twelve(() => was), twelve(() => '')], 'put back');
  await move(p, 'Lateral Raise', 1, 6); await move(p, 'Lateral Raise', 3, 6); eq([await orders(p), await ord()], [twelve(() => was), twelve(() => '')], 'moved back by hand: nothing is kept');
  // with other changes: a lift taken off after the move, one swapped, one added
  const day6 = () => p.evaluate(() => getCustomRoutine().weeks[5].push.map((r) => r.name + (r.ss ? '+' : '')).join(' '));
  await move(p, 'Lateral Raise', 0, 6);
  await p.evaluate(() => { _commitRoutine((cr) => _progRemove(cr, 'push', 'Overhead Press', 5), { scope: 'test' }); _commitRoutine((cr) => _progSwap(cr, 'push', 'Lateral Raise', 'Face Pull', 5, 0, { markOwner: true }), { scope: 'test' }); _commitRoutine((cr) => _progAdd(cr, 'push', { name: 'Dips', sets: 3, reps: 10, rpe: 8, weight: 0 }, 5, 'Bench Press'), { scope: 'test' }); });
  eq(await day6(), 'Face Pull Bench Press Dips Cable Fly+ Triceps Pushdown', 'changed four ways');
  await p.evaluate(() => _commitRoutine((cr) => _progResetSlot(cr, 'push', 5), { scope: 'test' })); eq([await orders(p), await ord()], [twelve(() => was), twelve(() => '')], 'Reset');
  // the coach's own swap is the programme's: its lift comes back in the old one's place
  await move(p, 'Overhead Press', 0, 6); await p.evaluate(() => _commitRoutine((cr) => _progSwap(cr, 'push', 'Overhead Press', 'Landmine Press', 5, 0, {}), { scope: 'test' })); await p.evaluate(() => _commitRoutine((cr) => _progOrdBack(cr, 'push', 5), { scope: 'test' }));
  eq([await day6(), await ord()], [was.replace('Overhead Press', 'Landmine Press'), twelve(() => '')], 'the coach swapped it since'); await p.evaluate(() => _commitRoutine((cr) => _progSwap(cr, 'push', 'Landmine Press', 'Overhead Press', 5, 0, {}), { scope: 'test' }));
  // taken off before the move
  await p.evaluate(() => _commitRoutine((cr) => _progRemove(cr, 'push', 'Overhead Press', 5), { scope: 'test' })); await move(p, 'Lateral Raise', 0, 6);
  await p.evaluate(() => _commitRoutine((cr) => _progResetSlot(cr, 'push', 5), { scope: 'test' })); eq([await orders(p), await ord()], [twelve(() => was), twelve(() => '')], 'Reset, one taken off first');
}));

// Taken off, moved, put back, then the coach's day: the order kept beside the day did not know the one that was off (29 Dec 2026).
serial('B: the order that is kept knows the lifts that are off the day', () => using({ seed: plan(day(['Bench Press', 'Overhead Press', 'Dips', 'Lateral Raise', 'Triceps Pushdown'])) }, async (app, p) => {
  const was = 'Bench Press Overhead Press Dips Lateral Raise Triceps Pushdown', go = (f) => p.evaluate((s) => _commitRoutine(new Function('cr', 'return ' + s), { scope: 'test' }), f), at6 = async () => (await orders(p))[5];
  const off = (n) => go(`_progRemove(cr, 'push', '${n}', 5)`), back = (n) => go(`_progRestoreOut(cr, 'push', function(e){ return e.row.name==='${n}'; }, 5)`), reset = () => go(`_progResetSlot(cr, 'push', 5)`);
  await off('Dips'); await move(p, 'Lateral Raise', 0, 6); await back('Dips'); await reset(); eq(await at6(), was, 'one off, another moved');
  await off('Overhead Press'); await off('Dips'); await go(`_progAdd(cr, 'push', { name: 'Face Pull', sets: 3, reps: 10, rpe: 8, weight: 0 }, 5, 'Bench Press')`); await move(p, 'Triceps Pushdown', 0, 6); await back('Dips'); await back('Overhead Press'); await reset(); eq(await at6(), was, 'two off and one added');
  await off('Bench Press'); await move(p, 'Overhead Press', 3, 6); await reset(); eq([await orders(p), await p.evaluate(() => getCustomRoutine().weeks.filter((w) => w.ord || w.recOut).length)], [twelve(() => was), 0], 'the first of the day, and nothing is left behind');
}));

// A mark with nothing behind it, or three in a chain, as an old backup can hold them: a move pairs no strangers.
serial('B: a superset mark that ties nothing ties nothing after a move either', () => using({ seed: plan(day(['Bench Press', 'Cable Fly+', 'Triceps Pushdown+', 'Lateral Raise', 'Hammer Curl+'])) }, async (app, p) => {
  await move(p, 'Hammer Curl', 0, 6); eq((await orders(p))[5], 'Hammer Curl Bench Press Cable Fly+ Triceps Pushdown Lateral Raise', 'the last one to the front, and the chain is a pair and one more');
  await move(p, 'Bench Press', 3, 6); eq((await orders(p))[5], 'Hammer Curl Cable Fly+ Triceps Pushdown Lateral Raise Bench Press', 'and past the pair');
}));

serial('B: a day the coach writes anew has the coach\u2019s new order, another day keeps the owner\u2019s, and a next round is the programme\u2019s own', () => using({ seed: plan(day(PUSH), { edit: (r) => r.weeks.forEach((w) => { w.pull = [lift('Barbell Row', 3, 8, 135, { isMain: true }), lift('Face Pull', 3, 12, 40)]; }) }) }, async (app, p) => {
  const ord = () => p.evaluate(() => Object.keys(getCustomRoutine().weeks[5].ord || {}));
  await move(p, 'Lateral Raise', 0, 6); await p.evaluate(() => _commitRoutine((cr) => _progMove(cr, 'pull', 'Face Pull', 0, 5), { scope: 'test' })); eq((await ord()).sort(), ['pull', 'push'], 'both days moved');
  await p.evaluate(() => executeCoachTool('update_routine_weeks', { weeks: [{ wk: 6, bName: 'Build', bColor: 'blue', push: [{ name: 'Overhead Press', sets: 3, reps: 8, weight: 100, isMain: true }, { name: 'Bench Press', sets: 3, reps: 8, weight: 150 }] }] }));
  eq([await ord(), (await orders(p))[5], (await orders(p, 'pull'))[5]], [['pull'], 'Overhead Press Bench Press', 'Face Pull Barbell Row'], 'after the coach\u2019s rewrite of Push');
  eq(await p.evaluate(() => _nextRoundBuild(getCustomRoutine()).routine.weeks.filter((w) => w.ord).length), 0, 'a next round');
}));

// Random days and moves against what a move means, said another way: the same rows, pairs whole, the others among themselves
// as before, and in every week it touches the lift stands past each lift it went past here.
serial('C: 4000 random moves', () => using({ seed: plan(day(PUSH)) }, async (app, p) => {
  const bad = await p.evaluate(() => {
    let s = 20261229; const rnd = (n) => { s = (s * 48271) % 2147483647; return s % n; };
    const POOL = 'ABCDEFGHIJ'.split(''), out = [];
    const mk = () => { const pool = POOL.slice(), n = 1 + rnd(7), L = []; while (L.length < n) L.push({ name: pool.splice(rnd(pool.length), 1)[0], weight: rnd(200) }); for (let i = 0; i < L.length - 1; i++) if (rnd(4) === 0) { L[i].ss = true; i++; } return L; };
    const units = (L) => { const U = []; for (let i = 0; i < L.length; i++) { if (L[i].ss && L[i + 1]) { U.push([L[i].name, L[i + 1].name]); i++; } else U.push([L[i].name]); } return U; };
    for (let t = 0; t < 4000 && out.length < 3; t++) {
      const base = mk(), cr = { weeks: Array.from({ length: 5 }, (_, j) => ({ push: j === 4 || rnd(3) ? JSON.parse(JSON.stringify(base)) : mk() })) }, c = rnd(4), was = JSON.parse(JSON.stringify(cr));
      const U = units(cr.weeks[c].push), k = rnd(U.length), x = U[k][rnd(U[k].length)], to = rnd(U.length), only = rnd(4) === 0;
      const n = _progMove(cr, 'push', x, to, c, { onlyThisWeek: only }), want = U.filter((u, i) => i !== k); want.splice(to, 0, U[k]);
      const past = [].concat(...(to < k ? U.slice(to, k) : U.slice(k + 1, to + 1))), say = (w) => out.push([t, w, x, to, c, only, was.weeks.map((q) => units(q.push).join(' | ')), cr.weeks.map((q) => units(q.push).join(' | '))]);
      let touched = 0;
      cr.weeks.forEach((w, j) => {
        const A = was.weeks[j].push, B = w.push, same = JSON.stringify(A) === JSON.stringify(B); if (!same) touched++;
        const key = (L) => L.map((r) => JSON.stringify(r)).sort().join(); if (key(A) !== key(B)) return say('other rows');
        if (JSON.stringify(units(A).map(String).sort()) !== JSON.stringify(units(B).map(String).sort())) return say('a pair broken');
        if (j < c || (only && j > c)) { if (!same) say('a week it does not reach'); return; }
        if (j === c && JSON.stringify(units(B)) !== JSON.stringify(want)) return say('this week');
        const uA = units(A), uB = units(B), mine = (U) => U.findIndex((u) => u.includes(x)), rest = (U) => JSON.stringify(U.filter((u, i) => i !== mine(U)));
        if (rest(uA) !== rest(uB)) return say('the others moved');
        if (mine(uB) < 0 || to === k) { if (!same) say('nothing to move'); return; }
        const there = uB.map((u, i) => (i !== mine(uB) && u.some((q) => past.includes(q)) ? i : -1)).filter((i) => i >= 0);
        if (there.some((i) => (to < k ? i < mine(uB) : i > mine(uB)))) return say('not past them all');
        if (!there.length && !same) say('moved past nothing');
        if (!same && j !== c) { const before = uA.map((u, i) => (i !== mine(uA) && u.some((q) => past.includes(q)) ? i : -1)).filter((i) => i >= 0); if (before.every((i) => (to < k ? i > mine(uA) : i < mine(uA)))) say('stood right already'); if (!(to < k ? there.includes(mine(uB) + 1) : there.includes(mine(uB) - 1))) say('further than it went'); }
      });
      if (n !== touched) say('counted ' + n + ', not ' + touched);
    }
    return out;
  });
  assert(!bad.length, J(bad));
}));

// Whatever was moved, added, taken off and put back, in any order: Reset gives the coach's day, and so do the three ways back one after the
// other. A lift of the owner's in front of one that was taken off had it come back in the wrong place, with nothing left to tap (29 Dec 2026).
serial('C: a thousand walks through a day end where they began', () => using({ seed: plan(day(PUSH)) }, async (app, p) => {
  const seed = Number(process.env.FP164_SEED) || 20261229, bad = await p.evaluate((seed) => {
    let s = seed; const rnd = (n) => { s = (s * 48271) % 2147483647; return s % n; }, out = [], row = (n) => ({ name: n, sets: 3, reps: 10, rpe: 8, weight: 50 });
    for (let t = 0; t < 1000 && out.length < 4; t++) {
      const n = 3 + rnd(4), base = 'ABCDEF'.slice(0, n).split('').map(row); if (rnd(3) === 0) base[rnd(n - 1)].ss = true; base[0].isMain = true;
      const was = JSON.stringify(base.map((r) => [r.name, !!r.ss, !!r.isMain])), cr = { weeks: [{ push: JSON.parse(JSON.stringify(base)) }] }, w = cr.weeks[0], walk = [], own = 'UVWXYZ'.split('');
      for (let k = 0; k < 2 + rnd(7); k++) {
        const L = w.push, x = L.length ? L[rnd(L.length)].name : '', op = rnd(6);
        if (op < 2 && L.length > 1) { const to = rnd(L.length); walk.push('move ' + x + ' to ' + to); _progMove(cr, 'push', x, to, 0); }
        else if (op === 2 && L.length > 1) { walk.push('off ' + x); _progRemove(cr, 'push', x, 0); }
        else if (op === 3 && own.length) { const a = own.shift(), after = rnd(2) ? x : null; walk.push('add ' + a + ' after ' + after); _progAdd(cr, 'push', row(a), 0, after); }
        else if (op === 4) { const o = _progOut(w, 'push'); if (o.length) { const b = o[rnd(o.length)].row.name; walk.push('back ' + b); _progRestoreOut(cr, 'push', (e) => e.row.name === b, 0); } }
        else if (op === 5) { walk.push('order'); _progOrdBack(cr, 'push', 0); }
        _progSsRec(cr);   // as every change goes through _commitRoutine
      }
      const say = (c) => JSON.stringify(c.weeks[0].push.map((r) => [r.name, !!r.ss, !!r.isMain])), left = (c) => !!(c.weeks[0].ord || c.weeks[0].recOut);
      const A = JSON.parse(JSON.stringify(cr)), B = JSON.parse(JSON.stringify(cr)); _progResetSlot(A, 'push', 0);
      if (say(A) !== was || left(A)) out.push([t, 'reset', was, walk.join(', '), say(A), left(A)]);
      const first = rnd(2); if (first) _progOrdBack(B, 'push', 0); _progRestoreOut(B, 'push', () => true, 0); if (!first) _progOrdBack(B, 'push', 0); B.weeks[0].push.filter((r) => r.rec === null).forEach((r) => _progRemove(B, 'push', r.name, 0));
      const names = B.weeks[0].push.map((r) => r.name).join(''), want = base.map((r) => r.name).join(''); if (names !== want) out.push([t, first ? 'order, then back' : 'back, then order', want, walk.join(', '), names]);
    }
    return out;
  }, seed);
  assert(!bad.length, 'seed ' + seed + ':\n  ' + bad.map((b) => b.join(' | ')).join('\n  '));
}));

serial('D: Routines: its place, a step at a time, saved with the rest, with an Undo and a way back', () => using({ native: true, seed: plan(day(PUSH)) }, async (app, p) => {
  const S = '#rtSheet ', place = () => app.raw(S + '.kt-rt-step.place .kt-rt-step-v'), names = () => p.$$eval('#rt-card-Push .kt-rt-open', (a) => a.map((e) => e.dataset.n));
  const raw = () => p.evaluate(() => localStorage.getItem('kt_routine')), was = await raw();
  await p.evaluate(() => { switchTab('settings'); openRoutines('Push'); }); await p.click('#rt-card-Push .kt-rt-open[data-n="Lateral Raise"]');
  eq([await place(), await p.$$eval(S + '.kt-rt-step.place button', (a) => a.map((e) => [e.getAttribute('aria-label'), e.disabled]))], ['4 of 4', [['Move up', false], ['Move down', true]]], 'the last one');
  await p.click(S + '[aria-label="Move up"]'); await app.wait(400); await p.click(S + '[aria-label="Move up"]'); eq(await place(), '2 of 4', 'two up'); eq(await raw(), was, 'nothing written yet');
  await p.click('#rtSave'); eq(await names(), ['Bench Press', 'Lateral Raise', 'Overhead Press', 'Cable Fly', 'Triceps Pushdown'], 'saved');
  assert(/^Push updated from week 6 on/.test(await app.toast()), 'the message: ' + await app.toast());
  assert(/You changed the order/.test(await app.raw('#rt-card-Push')), 'the day says so'); assert(/1 change by you/.test(await app.raw(S + '.kt-rt-sub')), 'and the page counts it: ' + await app.raw(S + '.kt-rt-sub'));
  await app.undo(); eq(await raw(), was, 'Undo, to the byte'); eq(await names(), PUSH.map((n) => n.replace('+', '')), 'and on the sheet');
  // a pair moves whole and says so; only this week; the way back
  await app.wait(700); await p.click('#rt-card-Push .kt-rt-open[data-n="Cable Fly"]'); eq(await app.raw(S + '.kt-rt-step.place'), 'Place with Triceps Pushdown\u21913 of 4\u2193', 'a pair');
  await p.click(S + '[aria-label="Move up"]'); await p.click(S + '.kt-rt-chip:has-text("only")'); await p.click('#rtSave');
  eq((await orders(p)).slice(4, 7), [PUSH.join(' '), 'Bench Press Cable Fly+ Triceps Pushdown Overhead Press Lateral Raise', PUSH.join(' ')], 'this week alone');
  assert(!/Reset Push/.test(await app.raw('#rt-card-Push')), 'one way back is enough');
  await app.wait(700); await p.click('#rt-card-Push .kt-rt-link:has-text("Put it back")'); eq((await orders(p))[5], PUSH.join(' '), 'put back'); assert(!/You changed the order/.test(await app.raw('#rt-card-Push')), 'and no longer said');
  // swapped and moved in one Save
  await app.wait(700); await p.click('#rt-card-Push .kt-rt-open[data-n="Lateral Raise"]'); await p.evaluate(() => _rtSwapPick('Face Pull')); await p.click(S + '[aria-label="Move up"]'); await p.click('#rtSave');
  eq((await orders(p))[7], 'Bench Press Overhead Press Face Pull Cable Fly+ Triceps Pushdown', 'another lift, one place up');
}));

serial('D: today, the workout and the watch follow the new order', () => using({ native: true, seed: plan(day(PUSH)) }, async (app, p) => {
  await move(p, 'Lateral Raise', 0, 6); await p.evaluate(() => { switchTab('log'); switchLogSub('workout'); });
  const want = ['Lateral Raise', 'Bench Press', 'Overhead Press', 'Cable Fly', 'Triceps Pushdown'];
  eq(await p.evaluate(() => _watchPlanForDate(todayISO()).exercises.map((e) => e.name)), want, 'the watch');
  await app.start(); eq(await p.evaluate(() => runnerSession.exercises.map((e) => e.name)), want, 'the workout'); eq(await app.face(), ['READY', 'Lateral Raise'], 'and its first card');
}));
