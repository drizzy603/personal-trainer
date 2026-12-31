// The rule for a load of one week alone and for a load from a week on (index.html: _progLine, _progCarryLoad), told a second time: from its description in docs/notes/programme.md, not from the page's code.
// One lift in one row, the weeks as plain objects. Spec 176 sends random programmes through both and wants the same loads in every week after every change; its hand-made cases go through it too, where it knows the steps.
// A week: {dl: a deload (its number is always that week's alone), at: the line's load in lb, reps: the line's repetitions; own, was: a load of its own and the line's then; oreps: repetitions of its own}. st: by week, the last load said from it on.
const LB = 2.2046226218, copy = (x) => JSON.parse(JSON.stringify(x));

const rule = (kg) => {
  const P = kg ? Math.round(1.25 * LB * 1000) / 1000 : 2.5, step = kg ? Math.round(2.5 * LB * 10) / 10 : 5;
  const snap = (v) => (!(v > 0) ? 0 : kg ? Math.round(Math.max(1.25, Math.round(v / LB / 1.25) * 1.25) * LB * 10) / 10 : Math.max(P, Math.round(v / P) * P));
  const near = (a, b) => Math.abs(a - b) < P / 2, same = (a, b) => Math.abs(a - b) < 0.05, e1 = (w, r) => w * (1 + r / 30), has = (x) => x.own !== undefined, bare = (x) => { delete x.own; delete x.was; }, key = (w) => JSON.stringify(w.map((y) => y.at));

  // What a week shows: the line's load, or its own. Its own goes along with a line that has moved where it was within a tenth of it; clearly off, it stays as given, and keeps its share only where the line comes to lie under it. A deload always keeps its share.
  const shown = (x) => {
    if (!has(x)) return x.at;
    if (!(x.own > 0) || !(x.was > 0) || x.at === x.was) return x.own;
    const q = x.at / x.was; if (x.dl) return snap(x.own * q);
    if (Math.abs(x.own / x.was - 1) <= 0.1) return snap(q >= 0.75 && q <= 1.25 ? x.own + x.at - x.was : x.own * q);
    return q < 1 && x.own > x.at + 0.05 ? snap(x.own * q) : x.own;
  };
  const off = (x) => (x.dl || !has(x) || Math.abs(shown(x) - x.at) <= 0.1 * x.at ? 0 : shown(x) < x.at ? -1 : 1);
  const ofItsOwn = (x, v) => { if (near(v, x.at) && x.oreps === undefined) bare(x); else { x.own = v; x.was = x.at; } };

  // For one week alone: a note, unless it is the line's own number.
  const alone = (w, c, N, reps) => {
    const x = w[c], v = N === undefined ? shown(x) : snap(N); if (reps !== undefined) { if (reps === x.reps) delete x.oreps; else x.oreps = reps; }
    ofItsOwn(x, v);
  };

  // The week in which a lighter week c of the plan (Pc there) is over: the first after it that is back at the level before it, or, for the first week of all, at that of the next. And back at one go: a plan that climbs back
  // week by week has begun anew. One of the weeks till then rises over all of them since c by more than two plates, by more than a tenth, and, a week, by more than twice what is usual in this plan (the middle one of its other steps, each shared out over the weeks it takes).
  const atOnce = (w, c, u, Pc) => {
    const at = w.map((x, j) => [j, j === c ? Pc : x.at]).filter(([j, v]) => !w[j].dl && v > 0), i0 = at.findIndex(([j]) => j === c); let top = at[i0][1], goes = false; const weeks = (i) => at[i][0] - at[i - 1][0];
    for (let i = i0 + 1; i < at.length && at[i][0] <= u; i++) {
      const by = at[i][1] - top, rest = at.map(([, v], k) => (k && k !== i ? (v - at[k - 1][1]) / weeks(k) : null)).filter((v) => v !== null).sort((a, b) => a - b), n = rest.length, usual = n ? (rest[Math.floor((n - 1) / 2)] + rest[Math.floor(n / 2)]) / 2 : 0;
      if (by > 2 * P + 0.05 && by > 0.1 * top && by / weeks(i) > 2 * usual) goes = true; top = Math.max(top, at[i][1]); }
    return goes;
  };
  const level = (w, c, Pc) => {
    const up = (q) => (x) => !x.dl && x.at > q * Pc && x.at > Pc + 2 * P - 0.05, before = w.slice(0, c).filter((x) => !x.dl && x.at > 0), after = w.slice(c + 1).filter((x) => !x.dl && x.at > 0);
    const B = before.length ? before.filter(up(1.1)).pop() : after.slice(0, 1).filter(up(1.25))[0];
    const u = B ? w.findIndex((x, j) => j > c && up(1.1)(x) && x.at >= 0.9 * B.at) : -1; return u >= 0 && atOnce(w, c, u, Pc) ? u : -1;
  };
  // A lift that is held, or a flat one that the owner has given a new load: held, or a plate more every second week. A deload keeps its share.
  const climb = (w, c, N, Pc, hold) => {
    const u = Pc > 0 ? level(w, c, Pc) : -1, U = u < 0 ? 0 : w[u].at; let last = N, prev = Pc, k = 0; if (U && w.some((x, j) => j > c && x.dl)) said.more++;
    for (let j = c + 1; j < w.length; j++) { const x = w[j], L = x.at;
      if (x.dl) { x.at = snap(last * (prev > 0 && L > 0 ? L / (U && L > prev - 0.05 ? U : prev) : 0.6)); continue; }
      if (L > 0) prev = L; k++; last = hold ? N : snap(N + P * Math.floor(k / 2)); x.at = last; }
  };
  // Every other week goes along: by the same pounds within a quarter, else by the same share; where the repetitions change with the load, a week that keeps its own by what these make of it; a deload by the share of the working week before it.
  // u: the week the level is back, where the limit holds. No week gets more than it had, or than the level, or than the new load with the plan's own climb from there on.
  const along = (w, c, N, Pc, r0, r1, u, goes) => {
    const d = N - Pc, q = N / Pc, band = q >= 0.75 && q <= 1.25, eq = e1(N, r1) / e1(Pc, r0), Ut = u < 0 ? 0 : w[u].at, top = (x) => { const b = Math.max(x.at, Ut); return Math.max(b, (N + b - Ut) * e1(1, r1) / e1(1, x.reps)); };
    let po = Ut || Pc, pn = Ut ? top(w[u]) : N;
    return w.map((x, j) => { if (j === c) { po = Ut || Pc; pn = Ut ? top(w[u]) : N; } if (!goes(x, j) || !(x.at > 0)) return null; const L = x.at; let v;
      if (r0 !== r1 && x.reps !== r1 && (!Ut || !x.dl)) v = L * eq; else if (x.dl) v = Ut && L > po - 0.05 ? L * (top(w[u]) / Ut) : L * (pn / po); else v = band ? L + d : L * q;
      v = snap(v); if (Ut && !x.dl && v > top(x)) v = snap(top(x)); if (!x.dl) { po = L; pn = v; } return { v, top: Ut ? top(x) : 0 }; });
  };
  const move = (w, c, N, Pc, r0, r1, o) => {
    const later = w.filter((y, j) => j > c && !y.dl), flat = Pc > 0 && !same(N, Pc) && later.length > 0 && later.every((y) => Math.abs(y.at - Pc) <= 0.05), goes = o.goes || ((x, j) => j > c);
    const hold = o.hold || (o.climbs === 'hold' && !o.asked);   // climbs: what the owner has chosen for it, 'hold' or 'up' (a flat lift that their number has made climb), stays so under a new number, but where their sheet asks them again: it does where every week to come stands at one load
    if (!(Pc > 0) || hold || (flat && (o.owner || o.climbs))) { climb(w, c, N, Pc, hold); return hold ? 'hold' : 'up'; }
    let to = along(w, c, N, Pc, r0, r1, -1, goes); const u = N > Pc ? level(w, c, Pc) : -1;
    if (u >= 0) { const b = along(w, c, N, Pc, r0, r1, u, goes); if (to.some((t, j) => t && j > c && !w[j].dl && t.v > 1.1 * b[j].top && t.v > b[j].top + 2.5 * P)) { to = b; said.limited++; } }   // the limit: only upwards, and only where the plain rule goes far over it
    to.forEach((t, j) => { if (t) w[j].at = t.v; }); return '';
  };

  // New repetitions from week c on: in the later working weeks that had what c had.
  const follow = (w, c, reps) => { const r0 = w[c].reps; if (reps !== undefined && reps !== r0) w.forEach((y, j) => { if (j === c || (j > c && !y.dl && y.reps === r0)) y.reps = reps; }); };
  // From week c on. o: owner, hold, reps; rWas, the repetitions by week where they were changed before.
  const from = (w, st, c, N, o = {}) => {
    const x = w[c]; if (x.dl) return alone(w, c, N, o.reps);
    const rWas = o.rWas || w.map((y) => y.reps), next = w.findIndex((y, j) => j > c && !y.dl); let old = rWas[c];
    if (!o.rWas) follow(w, c, o.reps); if (o.reps !== undefined || x.oreps === x.reps) delete x.oreps;   // repetitions said of that week alone stay in it
    if (N === undefined) return; N = snap(N);
    // clearly of its own till now: with it end those of the same side right behind it
    const side = off(x); for (let j = c + 1; side && j < w.length; j++) { if (w[j].dl) continue; if (off(w[j]) !== side) break; if (w[j].oreps === undefined) bare(w[j]); else w[j].own = w[j].was = w[j].at; }
    if (o.owner && near(N, x.at)) { if (x.oreps !== undefined) x.own = x.was = x.at; else bare(x); return; }   // the line's own number over one for that week alone: no other week moves by it
    // The last number counts: it takes the place of the one said from this week on, as long as that stands as it was left; of the one from the next working week on that it is nearer to than to this week's own; of the same number from any later week; but a number that took the lift down is not taken back by one that takes it up, nor the other way round.
    // st[c]: was, over: the loads before it, and the numbers it took the place of, as they come back when the load of then is typed again; base: the loads without any of these, where a new number starts from.
    const again = () => near(N, w[c].at) && old === x.reps, stands = (k) => (st[k] && st[k].to === key(w.slice(k)) && (k === c ? old : rWas[k]) === st[k].now ? st[k] : null), put = (k, l) => { said.more++; l.forEach((v, i) => { w[k + i].at = v; }); delete st[k]; };
    const asked = !!o.owner && x.at > 0 && w.some((y, j) => j > c && !y.dl) && w.every((y, j) => j <= c || y.dl || same(y.at, x.at)), wasL = w.slice(c).map((y) => y.at), wasR = old, over = []; let climbs = '', keep = again();   // keep: there is nothing new, and its note stays as it is
    for (let m = keep ? null : stands(c), gone = []; m && m.was; m = (m.over.find(([k]) => k === c) || [])[1]) { gone = m.over.concat(gone.filter(([k]) => k !== c)); if (near(N, m.was[0]) && x.reps === m.reps) { keep = true; said.back++; put(c, m.was); old = m.reps; gone.reverse().forEach(([k, q]) => { st[k] = q.old || q; }); break; } }
    for (let k = c; !keep && k < w.length && !again();) { const s = stands(k);
      if (!s || (k > c && (s.reps !== s.now || (w[k].at - s.base[0]) * (N - w[c].at) < 0 || !(near(N, w[k].at) || (k === next && Math.abs(N - w[k].at) < Math.abs(N - w[c].at)))))) { k++; continue; }
      over.push([k, s]); climbs = climbs || s.climbs; put(k, s.base); if (k === c) old = s.reps; k = c; }
    if (!keep && st[c]) over.push([c, { old: st[c] }]);   // one that is not known now (another number has moved those loads since) comes back with a mistake put right
    const base = w.slice(c).map((y) => y.at), Pc = x.at;
    x.at = N; if (x.oreps !== undefined && N > 0) x.own = x.was = N; else { bare(x); delete x.oreps; }
    if (!(N > 0)) w.forEach((y, j) => { if (j > c) { y.at = 0; bare(y); delete y.oreps; } }); else climbs = move(w, c, N, Pc, old, x.reps, Object.assign({ climbs, asked }, o));
    if (keep) return;
    if (key(w.slice(c)) !== JSON.stringify(wasL) || x.reps !== wasR) st[c] = { reps: wasR, now: x.reps, was: wasL, base, over, climbs, to: key(w.slice(c)) }; else delete st[c];
  };

  // The +5, the 10% off, carry forward: they start in the first week from c on that is neither a deload nor clearly a lighter one of its own, from what stands there (the heavier of its own number and the line's), and are not taken back by a later number.
  // They are a load from that week on, and the line is what it is measured by. 10% off a heavier number of that week alone that is no less than its line brings that number down, and no other week.
  const stands = (w, c) => { const j = w.findIndex((x, i) => i >= c && !x.dl && off(x) >= 0); return j < 0 ? null : { j, lb: Math.max(shown(w[j]), w[j].at) }; };
  const tap = (w, st, c, N, o = {}) => {
    const s = stands(w, c); if (!s) return; const x = w[s.j], Pc = x.at, own = x.oreps !== undefined; N = snap(N);
    if (o.way < 0 && N > Pc - 0.05) { if (N < shown(x) - 0.05) alone(w, s.j, N); return; }
    x.at = N; if (own) x.own = x.was = N; else bare(x);
    const first = w.findIndex((y, j) => j >= c && !y.dl); move(w, s.j, N, Pc, x.reps, x.reps, Object.assign({ goes: (y, j) => j > s.j || (j < s.j && j >= first && !o.carry) }, o));   // the lines of the weeks it passes over go along, a deload between them too
    delete st[s.j];
  };
  const plus = (w, st, c, way) => { const s = stands(w, c); if (!s) return; const N = way > 0 ? snap(s.lb + step) : snap(s.lb * 0.9); if ((N - s.lb) * way > 0) tap(w, st, c, N, { way }); };

  // How often it was not the plain rule by itself: the limit; something taken back, or a deload behind a lighter stretch.
  const said = { limited: 0, more: 0, back: 0 };
  return { P, snap, shown, off, level, alone, follow, from, tap, plus, stands, said };
};

// The steps of spec 176's hand-made cases that the rule knows, and weeks 5 to 12 (or all) after them; null where it does not.
const { from, alone, shown, off, snap } = rule(false);
const told = (lift, steps) => {
  const B = lift === 'Bench Press', st = {}, w = Array.from({ length: 12 }, (_, j) => ({ dl: j === 11, at: B ? (j === 11 ? 120 : 172.5 + 2.5 * j) : j === 11 ? 12.5 : 20, reps: B ? 5 : 12 })); let first = 4, no = lift !== 'Bench Press' && lift !== 'Face Pull';
  for (const [who, a, b, c, d] of steps) {
    if (who === 'owner' || who === 'web' || who === 'coach') {
      const o = d || {}, reps = o.count !== undefined ? +o.count : o.reps, x = w[a - 1], cur = shown(x); if (Object.keys(o).some((k) => !['climb', 'count', 'reps'].includes(k)) || typeof b !== 'number' || (who === 'coach' && x.dl && c !== 'alone')) return null;
      const N = b && Math.abs(snap(b) - cur) < 0.05 ? undefined : b, rn = reps === undefined || reps === (x.oreps === undefined ? x.reps : x.oreps) ? undefined : reps, own = x.own !== undefined;
      if (who === 'coach' && N === undefined && rn === undefined && !(own && c !== 'alone')) { no = true; continue; }
      if (c === 'alone') alone(w, a - 1, N, rn); else from(w, st, a - 1, N === undefined && own && (who === 'coach' || off(x)) ? b : N, { owner: who !== 'coach', hold: o.climb === 'hold', reps: rn });
    } else if (who === 'raw') Object.keys(a).forEach((n) => { if (w[n - 1].own !== undefined) no = true; w[n - 1].at = a[n]; });
    else if (who === 'dl' || who === 'work') Object.assign(w[a - 1], { dl: who === 'dl', at: b });
    else if (who === 'climb') w.forEach((x, j) => { x.at = Array.isArray(a) ? a[j] : a + b * j; if (c) x.reps = c[j]; });
    else if (who === 'all') first = 0; else if (who !== 'now') return null;
  }
  return no ? null : w.slice(first).map((x) => String(shown(x))).join(' ');
};

// ── Random programmes ── of many shapes, and one to seven changes: by the owner's sheet or the Coach's tool, for a week alone or from it on, now and then with repetitions, held, and the taps between them.
const rnd = (seed) => { let s = seed >>> 0; return () => { s = (s + 0x6D2B79F5) >>> 0; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; };
const programme = (seed) => {
  const r = rnd(seed), of = (a) => a[Math.floor(r() * a.length)], kg = r() < 0.25, S = (v) => rule(kg).snap(Math.max(v, 1)), shape = of(['line', 'line', 'flat', 'waves', 'easy4', 'blocks', 'down', 'light', 'rawlight', 'rawlight', 'taper', 'jump']), small = shape === 'light' || r() < 0.2;
  const base = small ? of([15, 20, 30, 37.5, 45]) : of([95, 135, 172.5, 225]), step = small ? of([0, 2.5]) : of([0, 2.5, 5, 7.5]), reps0 = of([5, 5, 8, 10]), W = Array.from({ length: 12 }, (_, j) => ({ dl: false, at: S(base + step * j), reps: reps0 }));
  if (shape === 'flat') W.forEach((x) => { x.at = S(base); });
  if (shape === 'waves') W.forEach((x, j) => { if (j % 2) { x.at = S(x.at * of([0.7, 0.75, 0.8])); if (r() < 0.3) x.reps = reps0 + 5; } });
  if (shape === 'easy4') W.forEach((x, j) => { if (j % 4 === 3) x.at = S(x.at * 0.78); });
  if (shape === 'blocks') W.forEach((x, j) => { const b = Math.floor(j / 4); x.at = S(base * (1 + 0.08 * b) + step * (j % 4)); if (r() < 0.9) x.reps = [reps0 + 5, reps0, Math.max(3, reps0 - 2)][b]; });
  if (shape === 'down') W.forEach((x, j) => { x.at = S(base * 1.3 - step * j); });
  if (shape === 'jump') { const k = 5 + Math.floor(r() * 5), q = of([0.6, 0.8, 1.25, 1.5]); W.forEach((x, j) => { if (j >= k) x.at = S(x.at * q); }); }
  if (shape === 'taper') [9, 10, 11].forEach((j, i) => { W[j].at = S(W[j].at * [0.9, 0.75, 0.6][i]); });
  if (shape === 'rawlight') for (let n = 1 + Math.floor(r() * 3); n--;) { const j = 4 + Math.floor(r() * 8); W[j].at = S(W[j].at * of([0.3, 0.5, 0.6, 0.75, 1.3])); }
  [11, 7, 3].forEach((j) => { if (r() < (j === 11 ? 0.8 : 0.35)) { W[j].dl = true; W[j].at = S(W[j].at * 0.62); } });
  const cur = 1 + Math.floor(r() * 7), steps = [], taps = r() < 0.4;
  for (let n = 1 + Math.floor(r() * 7); n--;) {
    if (taps && r() < 0.35) { const t = of(['plus', 'plus', 'off', 'carry']); steps.push(t === 'carry' ? [t, cur, 1 + Math.round(r() * 30) / 100] : [t, cur]); continue; }
    const last = steps.filter((s) => s[3] === 'on').pop(), c = last && r() < 0.35 ? Math.max(cur, last[1] + of([0, 0, 0, -1, 1])) : cur + (r() < 0.55 ? 0 : Math.floor(r() * (12 - cur + 1)));
    const k = Math.min(12, c), here = W[k - 1].at, load = of([() => here + of([-10, -5, -2.5, 2.5, 5, 10, 20]), () => here * (0.5 + r()), () => of(W).at, () => (last ? last[2] + of([0, 0, 2.5, -2.5, 5]) : here + 5), () => here])();
    const d = {}, coach = r() < 0.3; if (r() < 0.12) d[coach ? 'reps' : 'count'] = coach ? of([3, 5, 8, 10]) : String(of([3, 5, 8, 10])); if (!coach && r() < 0.12) d.climb = 'hold';
    steps.push([coach ? 'coach' : 'owner', k, S(load), r() < 0.36 ? 'alone' : 'on'].concat(Object.keys(d).length ? [d] : []));
  }
  return { seed, kg, shape, cur, W, steps };
};

// In the page: each programme, then its changes one after the other, and what the weeks have after each. without: only those that are not of one week alone (for a page that has no word for these).
const inPage = ({ cases, without }) => {
  const nm = 'Bench Press', base = window.__base || (window.__base = localStorage.getItem('kt_routine')), all = () => getCustomRoutine().weeks.map((w) => _rowTop(w.push.find((x) => x.name === nm))); window._ktConfirm = (q) => q.onConfirm(); window.render = () => {};
  return cases.map((z) => {
    const R = JSON.parse(base); localStorage.setItem('kt_unit_w', z.kg ? 'kg' : 'lb');
    R.weeks.forEach((w, j) => { const e = w.push.find((x) => x.name === nm), x = z.W[j]; w.bName = x.dl ? 'DELOAD' : 'BASE'; delete w.had; delete w.ord; delete w.recOut; ['alone', 'said', 'rec', 'weights'].forEach((k) => delete e[k]); e.weight = x.at; e.reps = x.reps; });
    localStorage.setItem('kt_routine', JSON.stringify(R)); _lsCache = {}; currentWeek = z.cur; localStorage.setItem('kt_week', String(z.cur));
    return z.steps.map(([who, a, b, c, d]) => {
      let o = { ok: true };
      try {
        if (without && (c === 'alone' || (who === 'owner' && z.W[a - 1].dl))) return { P: all() };
        if (who === 'owner') o = _pgDo('save:' + a + '/Push/' + nm, null, Object.assign({ load: String(wDisp(b)), 'for': c === 'alone' ? 'only' : 'on' }, d || {}));
        else if (who === 'coach') o = executeCoachTool('edit_programme_exercise', Object.assign({ day: 'Push', exercise: nm, action: 'change', from_week: a, weight: wDisp(b) }, c === 'alone' ? { only_this_week: true } : {}, d || {}));
        else { localStorage.removeItem('kt_weights'); _lsCache = {}; const L = _prescribedLb(nm);
          if (who === 'plus') _writeLoadLocal(nm, _progTargetLb({ weight: L }), 1); else if (who === 'off') _writeLoadLocal(nm, _snapU(L * 0.9), -1);
          else { const W = getCustomRoutine().weeks, j = without ? W.findIndex((w, j) => j >= a - 1 && !_isDeloadWk(w)) : (_progStands(W, a - 1, 'push', nm) || { from: -1 }).from; if (j >= 0) carryForward('Push', nm, _snapU(Math.max(L * b, L + _plateLb())), j); } }   // lifted: b times what it stands at, a plate over it at the least, as it is offered
      } catch (e) { o = { ok: false, message: 'ERR ' + e.message }; }
      if (without) return { P: all() };
      const l = _progLine(getCustomRoutine().weeks, 'push', nm); return { ok: !!(o && o.ok), msg: o && o.ok ? '' : JSON.stringify(o).slice(0, 160), P: l.map((x) => x.P), L: l.map((x) => x.L) };
    });
  });
};

// The rule beside what the page made of it: null, or the first change after which they differ. beside: another page's loads after each change (inPage's without), which must be the lines as long as the rule has said nothing but the plain thing.
const compare = (z, out, beside) => {
  const M = rule(z.kg), w = copy(z.W), st = {}, eq = (a, b) => a.every((v, j) => Math.abs(v - b[j]) < 0.06); let i = 0, plain = !!beside && !z.steps.some((q) => q[3] === 'alone' && q[4] && (q[4].count || q[4].reps)), counted = 0;
  for (const [who, a0, b, c, d] of z.steps) {
    const p = out[i++], o = d || {}, w0 = copy(w), st0 = copy(st); let a = a0, hidden = false;
    if (/plus|off|carry/.test(who)) { const s = M.stands(w, a - 1); if (!s || w.slice(a - 1, s.j + 1).some((x) => x.own !== undefined)) plain = false; }   // a tap goes by that week's own load, or starts after it
    if (who === 'plus' || who === 'off') M.plus(w, st, a - 1, who === 'plus' ? 1 : -1);
    else if (who === 'carry') { const s = M.stands(w, a - 1); if (s) M.tap(w, st, a - 1, Math.max(s.lb * b, s.lb + M.P), { owner: true, carry: true }); }
    else {
      // his is a working weight: in a deload it starts in the next working week, his repetitions in both
      let rWas; if (who === 'coach' && c !== 'alone' && w[a - 1].dl) { rWas = w.map((y) => y.reps); if (o.reps !== undefined) M.follow(w, a - 1, o.reps); a = w.findIndex((y, j) => j >= a && !y.dl) + 1; if (!a) continue; }
      const reps = o.count !== undefined ? +o.count : o.reps, x = w[a - 1], own = x.own !== undefined, clear = M.off(x) !== 0, eff = x.oreps === undefined || (who === 'coach' && c !== 'alone') ? x.reps : x.oreps, on = c !== 'alone';
      const rn = rWas ? (x.reps === rWas[a - 1] ? undefined : x.reps) : reps === undefined || (reps === eff && !(on && x.oreps !== undefined && x.oreps !== reps)) ? undefined : reps, untouched = Math.abs(b - M.shown(x)) < 0.05, N = untouched && (who === 'owner' || rn === undefined) ? undefined : b, says = N === undefined && on && (who === 'coach' ? own || p.ok : own && clear);   // the Coach's number that stands there anyway may make the row his
      if (beside && own && on && (N === undefined || Math.abs(b - x.at) < M.P / 2)) plain = false;   // the number beside the week's own, or the line's own number: nothing was typed on a page that has no word for it
      if (N !== undefined || rn !== undefined || says) { if (on) M.from(w, st, a - 1, says ? b : N, { owner: who === 'owner', hold: o.climb === 'hold', reps: rWas ? undefined : rn, rWas }); else M.alone(w, a - 1, N, rn); }
      hidden = own && on && N === undefined;
    }
    const P = w.map(M.shown), L = w.map((y) => y.at);
    // Nothing to be seen of it: "nothing was changed", and the programme stays as it was.
    if ((!p.ok || hidden) && JSON.stringify(w) !== JSON.stringify(w0) && eq(P, p.P) && !eq(L, p.L)) { w.splice(0, w.length, ...w0); Object.keys(st).forEach((k) => delete st[k]); Object.assign(st, st0); if (eq(w.map((y) => y.at), p.L)) continue; }
    if (!eq(P, p.P) || !eq(L, p.L)) return { i, why: p.ok ? 'other loads' : 'refused: ' + p.msg, P, L, page: p };
    if (plain && (M.said.more || M.said.limited)) plain = false; if (plain) { counted++; if (!eq(beside[i - 1].P, L)) return { i, why: 'other than the page beside it', P: beside[i - 1].P, L: beside[i - 1].P, page: p }; }
  }
  z.plain = counted; z.limited = M.said.limited; z.back = M.said.back; return null;
};
const course = (z, out, e) => { const f = (P, L) => P.map((v, j) => v + (Math.abs(L[j] - v) > 0.05 ? '(' + L[j] + ')' : '')).join(' ');
  return `seed ${z.seed} ${z.shape}${z.kg ? ' kg' : ''} now ${z.cur}: change ${e.i}, ${e.why}\n  plan ${z.W.map((x) => x.at + (x.dl ? 'D' : '') + 'x' + x.reps).join(' ')}\n` + z.steps.slice(0, e.i).map((s, i) => '  ' + JSON.stringify(s) + ' -> ' + f(out[i].P, out[i].L)).join('\n') + '\n  the rule ' + f(e.P, e.L); };

module.exports = { rule, told, programme, inPage, compare, course };
