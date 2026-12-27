// The native Log beside the web's, beside Progress and beside what the widget is told (build 67): run in the page, it reads
// one figure from each and answers what differs. The web's are read from what it draws, never from the functions the native
// one asks. `may` is the whole list of what is allowed to differ: each such difference is counted under its name, any other is
// in `bad`. `n` says how many figures were compared, so that a check of nothing shows.
function parity() {
  const bad = [], n = {}, may = { 'the web lists a lift planned twice as two': 0, 'a lift that is held needs no load, and the web asks for one': 0, 'the page\'s own note has words of its own on each': 0,
    'a day no page can read is one of rest to the widget': 0, 'the widget is told only of what the plan holds': 0, 'the web\'s list goes by the place in the store, the native one by the day': 0 };
  const same = (what, web, native, why) => { const k = what.split(' ')[0]; n[k] = (n[k] || 0) + 1; if (JSON.stringify(web) === JSON.stringify(native)) return; if (why) may[why]++; else if (bad.length < 14) bad.push(what + ': the web ' + JSON.stringify(web) + ', native ' + JSON.stringify(native)); };
  const txt = (e) => (e ? e.textContent.replace(/[\u00a0\s]+/g, ' ').trim() : ''), all = (e, q) => [...e.querySelectorAll(q)];
  const apart = (e) => { const w = document.createTreeWalker(e, 4), out = []; while (w.nextNode()) out.push(w.currentNode.textContent); return out.join(' ').replace(/[\u00a0\s]+/g, ' ').trim(); };   // each word by itself, however the boxes stand
  const place = (t) => { currentTab = 'log'; logSubTab = t; render(); return document.getElementById('screen'); };
  _fp.shown.log = true;
  const m = JSON.parse(_nativeJSON(_lgModel(1))), page = (k) => { const a = _lgRead('page', k); return a.ok ? a.page : null; }, form = (k) => _lgRead('form', k).form;
  const at = (id) => m.places.filter((p) => p.id === id)[0], block = (p, id) => ((p && p.blocks) || []).filter((b) => b.id === id)[0] || {}, rows = (p, id) => block(p, id).rows || [];
  const T = todayISO(), W = at('workout'), today = W.pages.filter((p) => p.id === T)[0] || W.pages[0], digits = (s) => (String(s).match(/\d+/g) || []).map(Number);
  // ── Workout ── the strip, today's lifts or what was done of them, the figures, the coach's words.
  let s = place('workout');
  const chips = all(s, '.kt-wkstrip-chip'), strip = W.strip || [];
  if (chips.length && strip.length && strip[0].id === _mostRecentMonday()) chips.forEach((c, i) => {
    const d = strip[i]; same('strip ' + d.id, [txt(c.querySelector('.kt-wkstrip-d')), +txt(c.querySelector('.kt-wkstrip-n')), c.classList.contains('done'), c.classList.contains('today')], [d.dow.toUpperCase(), +d.num, !!d.done, !!d.today]);
  });
  const list = rows(today, 'list'), done = list.length > 0 && list.every((r) => r.state === 'done') && !/under/.test(JSON.stringify(today.blocks.map((b) => b.id)));
  const plan = [...all(s, '.kt-marquee-reps')].map((e) => [txt(e.closest('div[onclick],button,li') || e.parentElement.parentElement), txt(e)]).filter((x) => / \u00b7 |\u00d7/.test(x[1]) && !/^TOMORROW/.test(x[1]));
  if (plan.length && !done && list.length && list.every((r) => !r.state)) {
    const names = plan.map((x) => x[0]), twice = new Set(list.map((r) => r.title)).size < plan.length && plan.length !== list.length;
    same('lifts ', plan.length, list.length, twice && 'the web lists a lift planned twice as two');
    if (plan.length === list.length) list.forEach((r, i) => {
      same('lift ' + r.title, true, names[i].indexOf(r.title) === 0);
      const [sets, load] = plan[i][1].split(' \u00b7 '), own = r.unit ? r.num + ' ' + r.unit : { 'Body weight': 'BW', 'Your load': 'your load' }[r.word];
      same('load ' + r.title, load || '', own, load === 'your load' && _heldLift(r.title) && 'a lift that is held needs no load, and the web asks for one');
      same('sets ' + r.title, digits(sets), digits(String(r.sets).split(' at ')[0]));
      same('main ' + r.title, /MAIN/.test(names[i]), r.tag === 'Main lift');
    });
  }
  const was = all(s, '.hist-ex-name');
  if (was.length && done) {
    same('done ', was.length, list.length);
    list.forEach((r, i) => { const row = was[i].closest('.hist-ex-row') || was[i].parentElement; same('done ' + r.title, [txt(was[i]).replace(/ ?(PR|FIRST)$/, ''), txt(row.querySelector('.hist-ex-weight'))], [r.title, r.unit ? r.num + ' ' + r.unit : { 'Body weight': 'BW' }[r.word]]); });
    const stat = all(s, '.kt-statband-val').map(txt), facts = (block(today, 'facts').facts || []).map((f) => f[0]);
    if (stat.length === 2) same('facts ', [+stat[0], digits(stat[1].replace(/,/g, ''))[0] || 0], [+facts[0], digits(String(facts[1] || '0').replace(/,/g, ''))[0]]);
  }
  const said = s.querySelector('.kt-coach-msg'), coach = block(today, 'coach');
  if (said && coach.text) same('coach ', txt(said), coach.text, !(coachCard && coachCard.fromApi && !_doneToday(getTodayActivity())) && 'the page\'s own note has words of its own on each');
  const streak = /(\d+)-DAY STREAK/.exec(apart(s)), tiles = block(today, 'figures').tiles || [], tile = tiles.filter((x) => x.id === 'streak')[0];
  if (streak && tile) same('streak ', +streak[1], +tile.big);
  const other = all(s, '.kt-adhoc-pill').map(txt), els = page('else');
  if (other.length && els) other.forEach((w) => same('else ' + w, true, rows(els, 'lifts').some((r) => _dayShort(r.id.slice(2)) === w || r.title === w)));
  // ── What the widget is told of the days that are left of the week.
  _nativeSummaryDays(7).forEach((d) => {
    const x = strip.filter((c) => c.id === d.date)[0]; if (!x) return;
    same('widget ' + d.date, [d.kind === 'rest', d.done], [!!x.rest, d.kind === 'rest' ? false : !!x.done], x.done && !d.done ? 'the widget is told only of what the plan holds' : _planWeekFor(d.date).plan[(new Date(d.date + 'T00:00:00').getDay() + 6) % 7].isUnknown && 'a day no page can read is one of rest to the widget');
  });
  // ── Progress ── the same days and the same figures.
  const prg = _progressModel(1), pt = (prg.blocks.filter((b) => b.id === 'tiles')[0] || { tiles: [] }).tiles, wk = pt.filter((x) => x.dots)[0];
  if (tiles.length && wk) { const mine = tiles.filter((x) => x.id === 'week')[0]; if (mine) same('week ', wk.big, mine.big); }
  if (tile) same('streak ', (pt.filter((x) => !x.dots)[0] || {}).big, tile.big);
  W.pages.forEach((p) => {
    const l = rows(p, 'list').filter((r) => r.state === 'done'), day = page('day:' + p.id); if (!l.length || !day || rows(p, 'list').length !== l.length) return;
    const card = day.blocks.filter((b) => b.mark === 1).filter((b) => (b.lines || []).length === l.length && b.lines.every((x, i) => x.title === l[i].title))[0]; same('day ' + p.id, true, !!card); if (!card) return;
    l.forEach((r, i) => { const x = card.lines[i], load = String(x.value || '').split(' \u00d7 ')[0];
      same('result ' + p.id + ' ' + r.title, [/ (lb|kg)$/.test(load) ? load : '', x.tag === 'Record'], [r.unit ? r.num + ' ' + r.unit : '', r.mark === 'Record']); });
  });
  // ── Run ──
  s = place('run'); const run = at('run') && at('run').pages[0];
  if (run) {
    const planned = all(s, '.kt-run-row').map((r) => [txt(r.querySelector('.kt-marquee-idx')), txt(r.querySelector('.kt-run-row-km'))]), own = rows(run, 'week');
    planned.forEach((r) => { const x = own.filter((o) => o.title.slice(0, 3).toUpperCase() === r[0])[0]; same('run ' + r[0], true, !!x); if (x && r[1] !== '\u2014' && !x.tick) same('run ' + r[0] + ' km', r[1], x.value); });
    const g = /GOAL \u00b7 (\S+) \/(\w+)/.exec(apart(s)), goal = rows(run, 'goal')[0]; if (g && goal) same('goal ', g[1] + ' per ' + g[2].toLowerCase(), goal.value);
    getRuns().filter((r) => r && r.id != null && _prgCan('run', r)).slice(0, 12).forEach((r) => {
      const box = document.createElement('div'), p = page('run:' + r.id + ':' + r.date); box.innerHTML = renderRunReview(r.distance || r.dist, r.time, r.id); if (!p) { bad.push('no page of the run of ' + r.date); return; }
      const w = /GOAL \S+ \u2192 (\S+) \u00b7 (.)(\d+) S/.exec(txt(box)), like = rows(p, 'like'), g2 = block(p, 'goal').text || '';
      if (w) same('review ' + r.date, [w[2] === '+' ? 'slower' : 'faster', +w[3]], /Exactly/.test(g2) ? ['faster', 0] : [/slower/.test(g2) ? 'slower' : 'faster', /^\d+:/.test(g2) ? digits(g2)[0] * 60 + digits(g2)[1] : digits(g2)[0]]);
      const paces = all(box, 'span.kt-mono').map(txt).filter((x) => / \u00b7 (BEST|\+\d+ S)$/.test(x)).map((x) => x.split(' /')[0] + (/BEST$/.test(x) ? ' best' : '')).sort();
      if (paces.length > 1) same('like ' + r.date, paces, like.map((x) => x.value.split(' ')[0] + (x.tag === 'Best' ? ' best' : '')).sort());
    });
  }
  // ── Body ── the web shows its newest, native has them behind a page.
  s = place('body'); const body = at('body').pages[0], weighing = body.blocks.filter((b) => b.num)[0] || {}, goalRow = rows(body, 'goal').filter((r) => r.id === 'goal')[0];
  const lines = s.innerText.split('\n').map((x) => x.replace(/\u00a0/g, ' ').trim()).filter(Boolean);
  const weighed = lines.filter((x, i) => / (lb|kg)$/.test(x) && /^[A-Z][a-z]{2} \d+, \d{4}$/.test(lines[i - 1] || '')), mine = rows(page('weighins'), 'all');
  same('weighins ', weighed.slice().sort(), mine.slice(0, 60).map((r) => r.value).sort().filter((x, i, a) => weighed.length === a.length || weighed.includes(x)));
  if (weighed.length) same('weight ', weighed[0], weighing.num + ' ' + weighing.unit, getBodyWeights()[1] && getBodyWeights()[1].date === getBodyWeights()[0].date && 'the web\'s list goes by the place in the store, the native one by the day');
  const togo = /([\d.]+) (?:lb|kg) to goal/.exec(apart(s)); if (togo && goalRow) same('togo ', +togo[1], digits(goalRow.sub).length ? parseFloat(goalRow.sub) : 0);
  _PARTS.forEach((p) => {   // "33.5 IN · −0.5"
    const i = lines.indexOf(p[1]), w = i < 0 ? null : /^([\d.]+) IN(?: \u00b7 ?(.*))?$/.exec(lines[i + 1] + (/\u00b7$/.test(lines[i + 1]) ? ' ' + lines[i + 2] : '')), r = rows(body, 'parts').filter((x) => x.id === 'part:' + p[0])[0];
    if (w) same('part ' + p[1], [w[1] + ' in', w[2] && /^[\u2212+]/.test(w[2]) ? (w[2][0] === '+' ? 'Up ' : 'Down ') + w[2].slice(1) + ' in' : 'none'], r ? [r.value, /^(Up|Down)/.test(r.under || '') ? r.under : 'none'] : 'no row');
  });
  // ── Activities ──
  s = place('sport'); const plus = at('plus') && at('plus').pages[0], byDay = getSportLogs().every((l, i, a) => !i || a[i - 1].date >= l.date);
  if (plus) {
    const tabs = getLogTabs().map((t) => (typeof t === 'string' ? t : t.id)), ideas = all(s, '.kt-sport-tile-ctx').map((e) => lines2(e.parentElement)).filter((x) => tabs.indexOf(x) < 0);
    same('ideas ', ideas, rows(plus, 'ideas').filter((r) => /^do:/.test(r.id)).map((r) => r.title));
    const seen = all(s, '.kt-act-chip-badge').map((e) => txt(e.closest('div[onclick],button') || e.parentElement)), rec = rows(plus, 'recent');
    seen.slice(0, 5).forEach((t, i) => same('recent ' + i, true, !!rec[i] && t.indexOf(rec[i].title) >= 0, !byDay && 'the web\'s list goes by the place in the store, the native one by the day'));
  }
  function lines2(e) { const names = SPORTS.map((x) => x.id).filter((x) => e.textContent.indexOf(x) >= 0); return names[0] || txt(e); }
  // ── The forms ── every field the web asks for, by its name (one it shortens is written out), its unit and its choices.
  const long = { 'Avg speed': 'Average speed', 'Avg HR': 'Average heart rate', 'WOD name': 'Workout name', 'Score / time': 'Score or time', 'Pts scored': 'Points scored' };
  SPORTS.forEach((sp) => {
    const box = document.createElement('div'); box.innerHTML = renderSportSection(sp.id); const f = form('activity:' + sp.id).fields.filter((x) => /^f:/.test(x.id));
    getSportFields(sp.id).forEach((d) => {
      const el = box.querySelector('#sp_' + d.id), x = f.filter((y) => y.id === 'f:' + d.id)[0]; if (!el || !x) { bad.push('form ' + sp.id + ': no ' + d.id + (el ? ' on the native one' : ' on the web')); return; }
      same('form ' + sp.id + ' ' + d.id, [txt(el.parentElement.querySelector('label') || el.previousElementSibling).replace('1\u201310', '1 to 10').replace(/^[^(]+?(?=$| \()/, (l) => (!isSportFieldsCustomized(sp.id) && long[l]) || l), el.tagName === 'SELECT' ? all(el, 'option').map((o) => o.value).filter(Boolean) : null], [x.label + (x.unit ? ' (' + x.unit + ')' : ''), x.options ? x.options.map((o) => o[0]) : null]);
    });
  });
  return { bad, may, n };
}
module.exports = { parity };
