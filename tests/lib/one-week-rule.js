// The rule for a load of one week alone and for a load from a week on (index.html: _progLine, _progCarryLoad), told a second time: from its description in docs/notes/programme.md, not from the page's code.
// One lift in one row, the weeks as plain objects. Spec 176 sends random programmes through both and wants the same loads in every week after every change; its hand-made cases go through it too, where it knows the steps.
// A week: {dl: a deload (its number is always that week's alone), at: the line's load in lb, reps: the line's repetitions; own, was: a load of its own and the line's then; oreps: repetitions of its own; mine: that load is the owner's, not the Coach's; under: the Coach's own number for that week beneath it; front: how many pounds a limit has let it go up further than the heavier weeks; lost: how many pounds the numbers of lighter weeks have taken off it}. st: by week, the last load said from it on.
const LB = 2.2046226218, copy = (x) => JSON.parse(JSON.stringify(x));

const rule = (kg) => {
  const P = kg ? Math.round(1.25 * LB * 1000) / 1000 : 2.5, step = kg ? Math.round(2.5 * LB * 10) / 10 : 5;
  const snap = (v) => (!(v > 0) ? 0 : kg ? Math.round(Math.max(1.25, Math.round(v / LB / 1.25) * 1.25) * LB * 10) / 10 : Math.max(P, Math.round(v / P) * P));
  const near = (a, b) => Math.abs(a - b) < P / 2, same = (a, b) => Math.abs(a - b) < 0.05, e1 = (w, r) => w * (1 + r / 30), has = (x) => x.own !== undefined, bare = (x) => { delete x.own; delete x.was; delete x.mine; delete x.under; }, key = (w) => JSON.stringify(w.map((y) => y.at));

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

  // A number said from a week on, or a tap, over repetitions of that week's own: what the line comes to by it (L), and that week (own). Where the week is as hard as the line, at its own repetitions, or has the line's load,
  // the line goes as far as that week's own number does, but no further than the number itself where that goes the same way. A light or a heavy week's number counts as it reads. on: a tap, by the load the lift stands at:
  // one on the line's is said of the line, and the week goes along with it (own: 0).
  // heavy: a light week done as a heavy one (below); a tap there is said of what was done, and the line goes as far as that does. by: what that week's own number goes from and to, which is what the weeks to come go by.
  const reads = (x, N, on, heavy) => {
    const is = shown(x), hard = (v) => Math.abs(v - x.at) <= 0.1 * x.at, plain = { L: N, own: N }; if (!has(x) || !(x.at > 0) || !(is > 0) || !(N > 0)) return plain;
    const q = N / is, v = snap(q >= 0.75 && q <= 1.25 && x.at + N - is > 0 ? x.at + N - is : x.at * q), ofLine = on > 0 && Math.abs(on - x.at) < Math.abs(on - is); if (heavy && !ofLine) return { L: v, own: N, did: [is, N] };
    if (x.oreps === undefined) return plain; if (ofLine) return { L: N, own: 0 }; if (!hard(is) && !hard(e1(is, x.oreps) / e1(1, x.reps))) return plain; return !(on > 0) && (v > x.at) === (N > x.at) && Math.abs(N - x.at) < Math.abs(v - x.at) ? plain : { L: v, own: N, by: [is, N] };
  };

  // For one week alone: a note, unless it is the line's own number. The number that week shows already is nothing new, be it said with other repetitions: it stays the number it was given as, over the line it was given over.
  const alone = (w, c, N, reps, theirs) => {
    const x = w[c], v = N === undefined ? shown(x) : snap(N), stood = has(x) && same(v, shown(x)); if (!theirs) delete x.under; else if (has(x) && !x.mine) x.under = [x.own, 0, x.was]; x.mine = !!theirs; if (reps !== undefined) { if (reps === x.reps) delete x.oreps; else x.oreps = reps; }
    if (!stood || (near(v, x.at) && x.oreps === undefined)) ofItsOwn(x, v);
  };

  // The week in which a lighter week c of the plan (Pc there) is over: the first after it that is back at the level before it, or, for the first week of all, at that of the next. And back at one go: a plan that climbs back
  // week by week has begun anew. (For a tap over a number of that week's own it may be a level the plan comes to for the first time: the heavier block after a lighter one.) One of the weeks till then rises over all of them since c by more than two plates, by more than a tenth, and, a week, by more than twice what is usual in this plan (the middle one of its other steps, each shared out over the weeks it takes).
  const atOnce = (w, c, u, Pc) => {
    const at = w.map((x, j) => [j, j === c ? Pc : x.at]).filter(([j, v]) => !w[j].dl && v > 0), i0 = at.findIndex(([j]) => j === c); let top = at[i0][1], goes = false; const weeks = (i) => at[i][0] - at[i - 1][0];
    for (let i = i0 + 1; i < at.length && at[i][0] <= u; i++) {
      const by = at[i][1] - top, rest = at.map(([, v], k) => (k && k !== i ? (v - at[k - 1][1]) / weeks(k) : null)).filter((v) => v !== null).sort((a, b) => a - b), n = rest.length, usual = n ? (rest[Math.floor((n - 1) / 2)] + rest[Math.floor(n / 2)]) / 2 : 0;
      if (by > 2 * P + 0.05 && by > 0.1 * top && by / weeks(i) > 2 * usual) goes = true; top = Math.max(top, at[i][1]); }
    return goes;
  };
  const level = (w, c, Pc, tap) => {
    const up = (q) => (x) => !x.dl && x.at > q * Pc && x.at > Pc + 2 * P - 0.05, before = w.slice(0, c).filter((x) => !x.dl && x.at > 0), after = w.slice(c + 1).filter((x) => !x.dl && x.at > 0);
    const B = before.length ? before.filter(up(1.1)).pop() : after.slice(0, 1).filter(up(1.25))[0];
    const u = B ? w.findIndex((x, j) => j > c && up(1.1)(x) && x.at >= 0.9 * B.at) : tap ? w.findIndex((x, j) => j > c && up(1.1)(x) && atOnce(w, c, j, Pc)) : -1; return u >= 0 && atOnce(w, c, u, Pc) ? u : -1;
  };
  // A light week done as a heavy one: its own number is nearer to a load that the plan comes to later, at one go, than to that week's line.
  const asHeavy = (w, c) => { const x = w[c], is = shown(x); return has(x) && w.some((y, j) => j > c && !y.dl && y.at > 1.1 * x.at && y.at > x.at + 2 * P - 0.05 && Math.abs(is - y.at) < Math.abs(is - x.at) && atOnce(w, c, j, x.at)); };
  // A lift that is held, or a flat one that the owner has given a new load: held, or a plate more every second week. A deload keeps its share.
  const climb = (w, c, N, Pc, hold) => {
    const u = Pc > 0 ? level(w, c, Pc) : -1, U = u < 0 ? 0 : w[u].at; let last = N, prev = Pc, k = 0; w.forEach((x, j) => { if (j >= c) note(x); }); if (U && w.some((x, j) => j > c && x.dl)) said.more++;
    for (let j = c + 1; j < w.length; j++) { const x = w[j], L = x.at;
      if (x.dl) { x.at = snap(last * (prev > 0 && L > 0 ? L / (U && L > prev - 0.05 ? U : prev) : 0.6)); continue; }
      if (L > 0) prev = L; k++; last = hold ? N : snap(N + P * Math.floor(k / 2)); x.at = last; }
  };
  // Every other week goes along: by the same pounds within a quarter, else by the same share; where the repetitions change with the load, a week that keeps its own by what these make of it; a deload by the share of the working week before it.
  // No week loses its weight by it: where the pounds are more than it holds, it goes by the share. did: a tap in a light week done as a heavy one, from what to what; the others go by as much as that did, not by the share of the light week's line.
  // u: the week the level is back, where the limit holds. No week gets more than it had, or than the level, or than the new load with the plan's own climb from there on.
  // What it had: for fewer repetitions than then it is so much more load (T, by week: what a load of then is at the repetitions of now); and with what the numbers of lighter weeks have taken off it (lost), where they took some off the level's week too.
  // front: a week that has gone up further than the heavier ones, which the limit held, gives that much back before any of these goes down (f pounds of it, for a week that has gone f pounds less far): they are moved as if it had stood that much lower, and stay where that would take them up.
  // A deload that did not go up with the light week before it stays with the first of these. pair: what that one had and has now. Where the limit holds, or something is given back, a deload goes as hard as the week it goes by has become (under the limit no harder for more repetitions alone), and else by its share, or by the number itself where it keeps its own repetitions.
  // reps0: the repetitions by week the loads belong to; where a number that had changed them is taken back it is only known of week c.
  const along = (w, c, N, Pc, r0, r1, u, goes, did, by, way, reps0) => {
    const [z0, z1] = did || [Pc, N], [y0, y1] = by || [z0, z1], U = u < 0 ? null : w[u], front = (x) => x.front || 0, lost = (x) => x.lost || 0;
    const T = w.map((x, j) => (r0 === r1 ? 1 : e1(1, j === c ? r0 : reps0 ? reps0[j] : x.reps === r1 ? r0 : x.reps) / e1(1, x.reps)));
    const stood = (x, j) => (x.at + (lost(U) ? lost(x) : 0)) * Math.max(1, T[j]), top = (x, j) => { const l = stood(U, u), b = Math.max(stood(x, j), l); return Math.max(b, (z1 + b - l) * e1(1, r1) / e1(1, x.reps)); };
    const as = (x, f) => { const d = y1 - y0 + f, q = y1 / (y0 - f); return snap(r0 !== r1 && x.reps !== r1 ? x.at * (e1(N, r1) / e1(Pc - f, r0)) : q >= 0.75 && q <= 1.25 && x.at + d > 0 ? x.at + d : x.at * q); };
    const F = way || front(w[c]) > Math.min(y0, Pc) - P ? 0 : front(w[c]), less = (x) => (F - front(x) >= P / 2 ? F - front(x) : 0), move1 = (x, f) => { const v = as(x, 0); return f && v < x.at - 0.05 ? Math.min(x.at, as(x, f)) : v; };
    const hi = F ? w.findIndex((x, j) => j > c && !x.dl && x.at > 0 && less(x)) : -1, h = w[hi], pair = !F ? null : h ? (as(h, 0) < h.at - 0.05 ? [h.at, move1(h, less(h)), T[hi]] : null) : y1 < y0 - 0.05 ? [y0 - F, Math.min(y0 - F, y1), T[c]] : null;
    const start = U ? [U.at, top(U, u), T[u]] : [y0, y1, T[c]]; let last = start, pf = front(w[c]);
    const to = w.map((x, j) => { if (j === c) { last = start; pf = front(x); } if (!goes(x, j) || !(x.at > 0)) return null; const L = x.at; let v;
      if (!x.dl) { v = move1(x, pair ? less(x) : 0); if (U && v > top(x, j)) v = snap(top(x, j)); last = [L, v, T[j]]; pf = front(x); return { v, top: U ? top(x, j) : 0 }; }
      const g = U && L > last[0] - 0.05 ? start : pair && pf > 0 && !front(x) ? pair : last; return { v: snap(L * (U || pair ? (g[1] / g[0]) * (U ? Math.min(1, T[j] / g[2]) : T[j] / g[2]) : r0 !== r1 && x.reps !== r1 ? e1(N, r1) / e1(Pc, r0) : g[1] / g[0])), top: 0 }; });
    // How far in front each is from here on: as much further as it has gone than the first of the heavier ones, by pounds or by its share, as these would go back; where all went alike, as before (by its share, where they went by shares).
    const far = U ? [U.at, to[u].v, T[u]] : pair, m = far ? far[1] - far[0] * far[2] : 0, own = Pc - front(w[c]), plates = U ? own * T[c] >= 0.75 * (own * T[c] + m) : y1 / (y0 - (h ? less(h) : F)) >= 0.75, q = y1 / y0, inBand = q >= 0.75 && q <= 1.25;
    const ahead = (x, j, L, v, plain) => (!far ? front(x) * (plain ? 1 : v / L) : U && !front(x) && !x.dl && L > U.at - 0.05 ? 0 : (front(x) - L) * T[j] + v - (x.dl ? L * T[j] * (far[1] / (far[0] * far[2]) - 1) : plates ? m : ((L - front(x)) * T[j] * m) / (far[0] * far[2])));
    // What a lighter week's number has taken off each. A number said of a week as heavy as it is makes that its own load; a tap does not, nor the number that stands there.
    const taken = (x, j, L, v) => (x.dl ? 0 : same(N, Pc) && r0 === r1 ? lost(x) : L > 1.1 * own && L > own + 2 * P - 0.05 ? (L + lost(x)) * T[j] - v : way ? lost(x) : 0);
    return Object.assign(to, { notes: w.map((x, j) => (j === c ? [ahead(x, j, Pc, N, inBand), taken(x, j, Pc, N)] : to[j] ? [ahead(x, j, x.at, to[j].v, !x.dl && inBand && (r0 === r1 || x.reps === r1)), taken(x, j, x.at, to[j].v)] : [front(x), lost(x)])) });
  };
  const note = (x, f) => ['front', 'lost'].forEach((k, i) => { if (f && f[i] >= P / 2) x[k] = Math.round(f[i] * 100) / 100; else delete x[k]; }), notes = (x) => [x.front || 0, x.lost || 0];
  const move = (w, c, N, Pc, r0, r1, o) => {
    const [z0, z1] = o.did || [Pc, N], later = w.filter((y, j) => j > c && !y.dl), flat = z0 > 0 && !same(z1, z0) && later.length > 0 && later.every((y) => Math.abs(y.at - z0) <= 0.05 && (w[c].front || 0) - (y.front || 0) < P / 2), goes = o.goes || ((x, j) => j > c);
    const hold = o.hold || (o.climbs === 'hold' && !o.asked);   // climbs: what the owner has chosen for it, 'hold' or 'up' (a flat lift that their number has made climb), stays so under a new number, but where their sheet asks them again: it does where every week to come stands at one load
    if (!(Pc > 0) || hold || (flat && (o.owner || o.climbs))) { climb(w, c, z1, z0, hold); return hold ? 'hold' : 'up'; }
    let to = along(w, c, N, Pc, r0, r1, -1, goes, o.did, o.by, o.way, o.reps0); const u = z1 > z0 ? level(w, c, Pc, o.tap) : -1;
    if (u >= 0) { const b = along(w, c, N, Pc, r0, r1, u, goes, o.did, o.by, o.way, o.reps0); if (to.some((t, j) => t && j > c && !w[j].dl && t.v > 1.1 * b[j].top && t.v > b[j].top + 2.5 * P)) { to = b; said.limited++; } }   // the limit: only upwards, and only where the plain rule goes far over it
    to.forEach((t, j) => { if (t) w[j].at = t.v; }); to.notes.forEach((f, j) => note(w[j], f)); return '';
  };

  // A week's own number (b) said to go on, with no repetitions beside it (rn): its own go with it, unless the number is the line's anyway.
  const goesOn = (x, b, rn) => (rn === undefined && x.oreps !== undefined && !near(b, x.at) ? x.oreps : rn);
  // New repetitions from week c on: in the later working weeks that had what c had. A week's own that the line comes to have too are its own no more.
  const follow = (w, c, reps) => { const r0 = w[c].reps; if (reps !== undefined && reps !== r0) w.forEach((y, j) => { if (j === c || (j > c && !y.dl && y.reps === r0)) { y.reps = reps; if (y.oreps === reps) delete y.oreps; } }); };
  // From week c on. o: owner, hold, reps; rWas, the repetitions by week where they were changed before; plain: said in a deload before it, and so not of the repetitions week c has for itself.
  const from = (w, st, c, N, o = {}) => {
    const theirs = (j) => (o.his ? !!o.his[j] && !same(o.his[j][0], w[j].own) : w[j].mine), sideOf = (j) => (!o.owner && has(w[j]) && theirs(j) ? (o.his ? o.his[j][1] : 0) : off(w[j])), x = w[c]; if (x.dl) return alone(w, c, N, o.reps, o.owner);
    const rWas = o.rWas || w.map((y) => y.reps), next = w.findIndex((y, j) => j > c && !y.dl); let old = rWas[c];
    if (!o.rWas) follow(w, c, o.reps); if (o.reps !== undefined || x.oreps === x.reps) delete x.oreps;   // repetitions said of that week alone stay in it
    if (N === undefined) return; N = snap(N); const say = near(N, x.at) || o.plain ? { L: N, own: N } : reads(x, N); N = say.L;   // from here on N is the line's
    // clearly of its own till now: with it end those of the same side right behind it. The Coach ends his own, and sees them through a number of the owner's, which stays. (his, by week, where the page is known: the number his version has for that week alone, the side it is on and the line it was said over, null where the week is his.)
    const side = sideOf(c); for (let j = c + 1; side && j < w.length; j++) { if (w[j].dl) continue; if (sideOf(j) !== side) break; if (!o.owner && theirs(j)) continue; if (w[j].oreps === undefined) bare(w[j]); else w[j].own = w[j].was = w[j].at; }
    if (o.owner && near(N, x.at)) { if (x.oreps !== undefined) x.own = x.was = x.at; else bare(x); return; }   // the line's own number over one for that week alone: no other week moves by it
    // The last number counts: it takes the place of the one said from this week on, as long as that stands as it was left; of the one from the next working week on that it is nearer to than to this week's own; of the same number from any later week; but a number that took the lift down is not taken back by one that takes it up, nor the other way round. And the number of a later week stays where the plan had been on another level there than this week (further off than two and a half plates a week, and than its usual step a week and a plate; where heavy and light weeks take turns that is the step between two of a kind), and he had brought it nearer to this one's: a lighter block is not back by the next number.
    // st[c]: was, over: the loads before it, and the numbers it took the place of, as they come back when the load of then is typed again; base: the loads without any of these, where a new number starts from, of: the repetitions they are of.
    const mid = (l) => { const t = l.slice().sort((p, q) => p - q), n = t.length; return n ? (t[Math.floor((n - 1) / 2)] + t[Math.floor(n / 2)]) / 2 : 0; }, brought = (k, base) => {
      const plan = w.map((y, j) => [j, j < k ? y.at : base[j - k], y.dl]).filter(([, v, dl]) => v > 0 && !dl), next = [1, 2].map((d) => mid(plan.slice(d).map(([j, v], i) => Math.abs(v - plan[i][1]) / (j - plan[i][0])))), kinds = [2, 3, 4].map((d) => plan.flatMap(([j, v]) => plan.filter(([i]) => j - i === d).map(([, u]) => Math.abs(v - u) / d))).filter((t) => t.length).map(mid), alike = Math.min(...kinds), by = kinds.length && alike < Math.min(...next) / 2 ? [alike] : next, n = k - c, off = Math.abs(base[0] - w[c].at);
      return off > Math.max(2.5 * P * n, Math.min(...by) * n + P) + 0.05 && off > Math.abs(w[k].at - w[c].at) + 0.05; };
    const again = () => near(N, w[c].at) && old === x.reps, stands = (k) => (st[k] && st[k].to === key(w.slice(k)) && (k === c ? old : rWas[k]) === st[k].now ? st[k] : null), put = (k, l, f) => { said.more++; l.forEach((v, i) => { w[k + i].at = v; note(w[k + i], f[i]); }); delete st[k]; };
    const asked = !!o.owner && x.at > 0 && w.some((y, j) => j > c && !y.dl) && w.every((y, j) => j <= c || y.dl || same(y.at, x.at)), known = () => w.slice(c).map(notes), wasL = w.slice(c).map((y) => y.at), wasF = known(), wasR = old, over = []; let climbs = '', keep = again();   // keep: there is nothing new, and its note stays as it is
    for (let m = keep ? null : stands(c), gone = []; m && m.was; m = (m.over.find(([k]) => k === c) || [])[1]) { gone = m.over.concat(gone.filter(([k]) => k !== c)); if (near(N, m.was[0]) && x.reps === m.reps) { keep = true; said.back++; put(c, m.was, m.wasF); old = m.reps; gone.reverse().forEach(([k, q]) => { st[k] = q.old || q; }); break; } }
    for (let k = c; !keep && k < w.length && !again();) { const s = stands(k);
      if (!s || (k > c && (s.reps !== s.now || (w[k].at - s.base[0]) * (N - w[c].at) < 0 || brought(k, s.base) || !(near(N, w[k].at) || (k === next && Math.abs(N - w[k].at) < Math.abs(N - w[c].at)))))) { k++; continue; }
      over.push([k, s]); climbs = climbs || s.climbs; put(k, s.base, s.baseF); if (k === c) old = s.of; k = c; }
    const by = keep || over.length ? undefined : say.by;   // where a number before it is taken back, the lines tell how far it goes: that week's own number is that one's still
    if (!keep && st[c]) over.push([c, { old: st[c] }]);   // one that is not known now (another number has moved those loads since) comes back with a mistake put right
    const base = w.slice(c).map((y) => y.at), baseF = known(), ofBase = old, Pc = x.at;
    x.at = N; if (x.oreps !== undefined && N > 0) { x.own = say.own; x.was = N; } else { bare(x); delete x.oreps; }
    if (!(N > 0)) w.forEach((y, j) => { if (j > c) { y.at = 0; bare(y); delete y.oreps; } if (j >= c) note(y); }); else climbs = move(w, c, N, Pc, old, x.reps, Object.assign({ climbs, asked, by, reps0: old === rWas[c] ? rWas : null }, o));
    if (!o.owner) w.forEach((y, j) => { if (j > c && has(y) && y.oreps === undefined && theirs(j) && !(o.his && o.his[j] && o.his[j][0]) && same(shown(y), y.at)) bare(y); });   // his line has come to the very number the owner had typed for that week, in which he has none of his own: it is on it now
    if (!o.owner) w.forEach((y, j) => { const h = o.his ? o.his[j] : y.under, v = j > c && has(y) && theirs(j) && h && h[0] && Object.assign({}, y, { own: h[0], was: h[2] }); if (v && same(shown(v), shown(y))) { y.own = v.own; y.was = v.was; delete y.mine; delete y.under; } });   // and where he has one, it is his number that stands there when both show the same
    if (keep) return;
    if (key(w.slice(c)) !== JSON.stringify(wasL) || x.reps !== wasR) st[c] = { reps: wasR, now: x.reps, was: wasL, wasF, base, baseF, of: ofBase, over, climbs, to: key(w.slice(c)) }; else delete st[c];
  };

  // The +5, the 10% off, carry forward: they start in the first week from c on that is neither a deload nor clearly a lighter one of its own, from what stands there (the heavier of its own number and the line's), and are not taken back by a later number.
  // They are a load from that week on, and the line is what it is measured by. 10% off a heavier number of that week alone that is no less than its line brings that number down, and no other week.
  const stands = (w, c) => { const j = w.findIndex((x, i) => i >= c && !x.dl && off(x) >= 0); return j < 0 ? null : { j, lb: Math.max(shown(w[j]), w[j].at) }; };
  const tap = (w, st, c, N, o = {}) => {
    const s = stands(w, c); if (!s) return; const x = w[s.j], Pc = x.at, tried = has(x); N = snap(N); const say = reads(x, N, o.way ? s.lb : N, asHeavy(w, s.j)), own = x.oreps !== undefined || say.own !== say.L;
    if (o.way < 0 && say.L > Pc - 0.05) { if (N < shown(x) - 0.05) alone(w, s.j, N); return; }
    N = say.L; if (!own) bare(x); else if (say.own) { x.own = say.own; x.was = N; } x.at = N;
    const first = w.findIndex((y, j) => j >= c && !y.dl); move(w, s.j, N, Pc, x.reps, x.reps, Object.assign({ tap: tried, did: say.did, by: say.by, goes: (y, j) => j > s.j || (j < s.j && j >= first && !o.carry) }, o));   // the lines of the weeks it passes over go along, a deload between them too
    delete st[s.j];
  };
  const plus = (w, st, c, way) => { const s = stands(w, c); if (!s) return; const N = way > 0 ? snap(s.lb + step) : snap(s.lb * 0.9); if ((N - s.lb) * way > 0) tap(w, st, c, N, { way }); };

  // How often it was not the plain rule by itself: the limit; something taken back, or a deload behind a lighter stretch.
  const said = { limited: 0, more: 0, back: 0 };
  return { P, snap, shown, off, level, alone, follow, from, tap, plus, stands, goesOn, said };
};

// The steps of spec 176's hand-made cases that the rule knows, and weeks 5 to 12 (or all) after them; null where it does not.
const { from, alone, shown, off, snap, goesOn } = rule(false);
const told = (lift, steps) => {
  const B = lift === 'Bench Press', st = {}, w = Array.from({ length: 12 }, (_, j) => ({ dl: j === 11, at: B ? (j === 11 ? 120 : 172.5 + 2.5 * j) : j === 11 ? 12.5 : 20, reps: B ? 5 : 12 })); let first = 4, no = lift !== 'Bench Press' && lift !== 'Face Pull';
  for (const [who, a, b, c, d] of steps) {
    if (who === 'owner' || who === 'web' || who === 'coach') {
      const o = d || {}, reps = o.count !== undefined ? +o.count : o.reps, x = w[a - 1], cur = shown(x); if (Object.keys(o).some((k) => !['climb', 'count', 'reps'].includes(k)) || typeof b !== 'number' || (who === 'coach' && x.dl && c !== 'alone')) return null;
      const N = b && Math.abs(snap(b) - cur) < 0.05 ? undefined : b, rn = reps === undefined || reps === (x.oreps === undefined ? x.reps : x.oreps) ? undefined : reps, own = x.own !== undefined;
      if (who === 'coach' && N === undefined && rn === undefined && !(own && c !== 'alone')) { no = true; continue; }
      const goes = N === undefined && own && (who === 'coach' || (off(x) && rn === undefined)) && c !== 'alone';   // that week's own number, said to go on: with its repetitions. On the sheet that is so where nothing else is typed: other repetitions typed there are what goes on
      if (c === 'alone') alone(w, a - 1, N, rn, who !== 'coach'); else from(w, st, a - 1, goes ? b : N, { owner: who !== 'coach', hold: o.climb === 'hold', reps: goes ? goesOn(x, b, rn) : rn });
    } else if (who === 'raw') Object.keys(a).forEach((n) => { if (w[n - 1].own !== undefined) no = true; w[n - 1].at = a[n]; delete w[n - 1].front; delete w[n - 1].lost; });
    else if (who === 'dl' || who === 'work') Object.assign(w[a - 1], { dl: who === 'dl', at: b, front: 0, lost: 0 });
    else if (who === 'climb') w.forEach((x, j) => { x.at = Array.isArray(a) ? a[j] : a + b * j; delete x.front; delete x.lost; if (c) x.reps = c[j]; });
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
    const d = {}, coach = r() < 0.3; if (r() < 0.2) d[coach ? 'reps' : 'count'] = coach ? of([3, 5, 8, 10]) : String(of([3, 5, 8, 10])); if (!coach && r() < 0.12) d.climb = 'hold';
    steps.push([coach ? 'coach' : 'owner', k, S(load), r() < 0.36 ? 'alone' : 'on'].concat(Object.keys(d).length ? [d] : []));
  }
  return { seed, kg, shape, cur, W, steps };
};

// A plan with an easy week every second, third or fourth, or with a far heavier block behind it: a number said in one of the lighter weeks (or 10% off, up to three times), now and then with other repetitions, and later the plan's own number again from that week or another of its kind on (c2).
const eased = (seed) => {
  const r = rnd(seed), of = (a) => a[Math.floor(r() * a.length)], kg = r() < 0.25, S = rule(kg).snap, every = of([2, 2, 3, 4, 0]), share = of([0.7, 0.75, 0.8]), base = of([95, 135, 172.5, 225]), step = of([0, 2.5, 5]), reps = of([5, 5, 8, 10]), k = 6 + Math.floor(r() * 4);
  const W = Array.from({ length: 12 }, (_, j) => ({ dl: j === 11, at: S((base + step * j) * (every ? (j % every === every - 1 ? share : 1) : j >= k ? of([1.4]) : 1) * (j === 11 ? 0.62 : 1)), reps }));
  const light = W.map((x, j) => j).filter((j) => j < 11 && (every ? j % every === every - 1 : j < k)), c1 = of(light), c2 = of(light.filter((j) => j >= c1)), who = of(['owner', 'coach']), key = who === 'coach' ? 'reps' : 'count', say = (n) => (who === 'coach' ? n : String(n)), other = of([3, 5, 8, 10].filter((n) => n !== reps)), turn = r() < 0.2;
  const weigh = turn ? (1 + reps / 30) / (1 + other / 30) : 1, steps = r() < 0.2 ? Array(of([1, 2, 3])).fill(['off', c1 + 1]) : [[who, c1 + 1, S(W[c1].at * weigh * (0.5 + r() * 1.1)), 'on'].concat(turn ? [{ [key]: say(other) }] : [])];
  return { seed, kg, shape: every ? 'easy' + every : 'block', cur: c1 + 1, W, c2, steps: steps.concat([[who, c2 + 1, W[c2].at, 'on'].concat(turn && steps[0][0] !== 'off' ? [{ [key]: say(reps) }] : [])]) };
};

// In the page: each programme, then its changes one after the other, and what the weeks have after each. without: only those that are not of one week alone (for a page that has no word for these).
const inPage = ({ cases, without }) => {
  const nm = 'Bench Press', base = window.__base || (window.__base = localStorage.getItem('kt_routine')), all = () => getCustomRoutine().weeks.map((w) => _rowTop(w.push.find((x) => x.name === nm))); window._ktConfirm = (q) => q.onConfirm(); window.render = () => {};
  return cases.map((z) => {
    const R = JSON.parse(base); localStorage.setItem('kt_unit_w', z.kg ? 'kg' : 'lb');
    R.weeks.forEach((w, j) => { const e = w.push.find((x) => x.name === nm), x = z.W[j]; w.bName = x.dl ? 'DELOAD' : 'BASE'; ['had', 'ord', 'recOut', 'gone'].forEach((k) => delete w[k]); ['alone', 'said', 'rec', 'weights'].forEach((k) => delete e[k]); e.weight = x.at; e.reps = x.reps; });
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
      if (o && !o.ok && /Cannot read|undefined|not a function|not defined/.test(o.error || '')) throw new Error('the page broke: ' + o.error);
      const l = _progLine(getCustomRoutine().weeks, 'push', nm); return { ok: !!(o && o.ok), msg: o && o.ok ? '' : JSON.stringify(o).slice(0, 160), P: l.map((x) => x.P), L: l.map((x) => x.L), R: l.map((x) => +x.r.reps), Q: l.map((x) => +x.reps), H: l.map((x, j) => { const h = x.r.rec; return h ? [h.alone ? h.alone.own : 0, _progOff(_progOf(getCustomRoutine().weeks[j], h)), h.alone ? h.alone.was : 0] : null; }) };   // R: the repetitions of the week, Q: those of its line; H: the number that his version of a week the owner has changed has for that week alone, its side, and the line it was said over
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
      let rWas; if (who === 'coach' && c !== 'alone' && w[a - 1].dl) { rWas = w.map((y) => y.reps); if (o.reps !== undefined) { M.follow(w, a - 1, o.reps); delete w[a - 1].oreps; } a = w.findIndex((y, j) => j >= a && !y.dl) + 1; if (!a) continue; }
      const reps = o.count !== undefined ? +o.count : o.reps, x = w[a - 1], own = x.own !== undefined, clear = M.off(x) !== 0, eff = x.oreps === undefined || (who === 'coach' && c !== 'alone') ? x.reps : x.oreps, on = c !== 'alone';
      const rn = rWas ? (x.reps === rWas[a - 1] ? undefined : x.reps) : reps === undefined || (reps === eff && !(on && x.oreps !== undefined && x.oreps !== reps)) ? undefined : reps, untouched = Math.abs(b - M.shown(x)) < 0.05, N = untouched && (who === 'owner' || rn === undefined) ? undefined : b, says = N === undefined && on && (who === 'coach' ? own || p.ok : own && clear && rn === undefined);   // the Coach's number that stands there anyway may make the row his
      if (beside && own && on && (N === undefined || Math.abs(b - x.at) < M.P / 2)) plain = false;   // the number beside the week's own, or the line's own number: nothing was typed on a page that has no word for it
      if (N !== undefined || rn !== undefined || says) { if (on) M.from(w, st, a - 1, says ? b : N, { owner: who === 'owner', hold: o.climb === 'hold', reps: rWas ? undefined : says ? M.goesOn(x, b, rn) : rn, rWas, plain: !!rWas, his: i > 1 ? out[i - 2].H : null }); else M.alone(w, a - 1, N, rn, who === 'owner'); }
      hidden = own && on && N === undefined;
    }
    const P = w.map(M.shown), L = w.map((y) => y.at);
    // Nothing to be seen of it: "nothing was changed", and the programme stays as it was.
    if ((!p.ok || hidden) && JSON.stringify(w) !== JSON.stringify(w0) && eq(P, p.P) && !eq(L, p.L)) { w.splice(0, w.length, ...w0); Object.keys(st).forEach((k) => delete st[k]); Object.assign(st, st0); if (eq(w.map((y) => y.at), p.L)) continue; }
    if (!eq(P, p.P) || !eq(L, p.L)) return { i, why: p.ok ? 'other loads' : 'refused: ' + p.msg, P, L, page: p };
    const R = w.map((y) => (y.oreps === undefined ? y.reps : y.oreps)), Q = w.map((y) => y.reps); if (!eq(R, p.R) || !eq(Q, p.Q)) return { i, why: 'other repetitions: ' + R.join(' ') + ', of the line ' + Q.join(' ') + '; on the page ' + p.R.join(' ') + ', of the line ' + p.Q.join(' '), P, L, page: p };
    // The page beside it takes the weight from a week that holds less than the plan comes down by; from there on the two are no longer beside each other.
    if (plain && (M.said.more || M.said.limited)) plain = false; if (plain) { const q = beside[i - 1].P, gone = (j) => !(q[j] > 0) && L[j] > 0; counted++; if (!L.every((v, j) => gone(j) || Math.abs(v - q[j]) < 0.06)) return { i, why: 'other than the page beside it', P: q, L: q, page: p }; if (L.some((v, j) => gone(j))) plain = false; }
  }
  z.plain = counted; z.limited = M.said.limited; z.back = M.said.back; return null;
};
const course = (z, out, e) => { const f = (P, L) => P.map((v, j) => v + (Math.abs(L[j] - v) > 0.05 ? '(' + L[j] + ')' : '')).join(' ');
  return `seed ${z.seed} ${z.shape}${z.kg ? ' kg' : ''} now ${z.cur}: change ${e.i}, ${e.why}\n  plan ${z.W.map((x) => x.at + (x.dl ? 'D' : '') + 'x' + x.reps).join(' ')}\n` + z.steps.slice(0, e.i).map((s, i) => '  ' + JSON.stringify(s) + ' -> ' + f(out[i].P, out[i].L)).join('\n') + '\n  the rule ' + f(e.P, e.L); };

module.exports = { rule, told, programme, eased, inPage, compare, course };
