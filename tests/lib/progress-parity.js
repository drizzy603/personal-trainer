// Native Progress beside the web's (build 66): run in the page, it reads one figure from both, the web's from what it draws
// (_calDayHTML, renderProgress) or counts (_monthStats, _calKinds, calcStreakDays, _plateauLifts, getMilestones), and
// answers what differs. `may` is the whole list of what is allowed to: each such difference is counted under its name, any
// other is in `bad`. `n` says how many figures were compared, so that a check of nothing shows.
function parity() {
  const bad = [], may = { 'the week number is left out of a day': 0, 'a day of more than planned reads plainly': 0, 'no "of" before the programme starts': 0,
    'several spellings are one lift': 0, 'the load is the best set\'s, not the entry\'s first': 0, 'an entry with no set done says so': 0 }, n = {};
  const same = (what, web, native, why) => { const k = what.split(' ')[0]; n[k] = (n[k] || 0) + 1; if (JSON.stringify(web) === JSON.stringify(native)) return; if (why) may[why]++; else if (bad.length < 12) bad.push(what + ': the web ' + JSON.stringify(web) + ', native ' + JSON.stringify(native)); };
  const box = (html) => { const d = document.createElement('div'); d.innerHTML = html; return d; }, txt = (e) => (e ? e.textContent.replace(/\u00a0/g, ' ').trim() : '');
  const m = _progressModel(1), by = {}; m.blocks.forEach((b) => { by[b.id] = b; });
  const num = (v) => Math.round(v).toLocaleString('en-US'), tenth = (v) => (Math.round(v * 10) / 10).toLocaleString('en-US');
  // The months: what each day held, and the sums under it.
  ((by.month || {}).months || []).forEach((x) => {
    const on = _calKinds(x.id, getSessions(), getRuns(), getSportLogs()), st = _monthStats(x.id), days = Object.keys(on).filter(_prgIso);
    same('days ' + x.id, days.sort().map((d) => +d.slice(8) + ':' + ((on[d].w ? 1 : 0) + (on[d].r ? 2 : 0) + (on[d].s ? 4 : 0))), [...x.days].map((k, i) => (k === '0' ? '' : i + 1 + ':' + k)).filter(Boolean));
    same('active ' + x.id, days.length, +x.big);
    const vol = wDisp(st.volume), km = Math.round(dDisp(st.km) * 10) / 10;
    same('sums ' + x.id, [Math.round(vol) > 0 ? num(vol) + ' ' + _uW() : null, km > 0 ? tenth(km) + ' ' + _uD() : null, st.prs ? String(st.prs) : null], x.facts.map((f) => f && f[0]));
  });
  // The week and the streak.
  const t = (by.tiles || { tiles: [] }).tiles, wk = t.filter((x) => x.dots)[0];
  if (wk) {
    const row = /THIS WEEK<\/span>[\s\S]*?(\d+)(?: \/ (\d+))? DAYS?</.exec(renderProgress()) || [], plain = +wk.big.split(' of ')[0];
    same('week done', +row[1], plain);
    if (row[2]) same('week planned', +row[2], +wk.big.split(' of ')[1] || 0, !/ of /.test(wk.big) && (!_programmeStarted() ? 'no "of" before the programme starts' : +row[1] > +row[2] ? 'a day of more than planned reads plainly' : ''));
  }
  same('streak', calcStreakDays() || null, t.filter((x) => !x.dots).map((x) => +x.big)[0] || null);
  // Each day's card, line by line.
  _calActiveDays().filter(_prgIso).slice(-40).forEach((d) => {
    const web = box(_calDayHTML(d)), p = _prgPage('day:' + d), items = [...web.querySelectorAll('.kt-cd-item')], T = 'day ' + d + ' ';
    if (!p) { bad.push('no page for ' + d); return; }
    same(T + 'logs', items.length, p.blocks.length); if (items.length !== p.blocks.length) return;
    items.forEach((it, i) => {
      const b = p.blocks[i], w = it.querySelector('.kt-cd-wk'), min = /^(.*?)(?: \u00b7 (\S+ min))?$/.exec(txt(it.querySelector('.kt-cd-ttl')));
      if (w) { may['the week number is left out of a day']++; w.remove(); }
      const sub = txt(it.querySelector('.kt-cd-sub')), said = (s) => s.split(' \u00b7 ').filter(Boolean).join(', ');
      if (b.mark === 4) { same(T + 'activity', [min[1], min[2] || ''], [b.title, (/^\S+ min/.exec(b.sub || '') || [''])[0]]); } else same(T + 'head', [txt(it.querySelector('.kt-cd-ttl')), said(sub)], [b.title, b.sub || '']);
      same(T + 'note', txt(it.querySelector('.kt-cd-note')), (b.note || '').trim());
      if (b.mark === 2) same(T + 'run', [...it.querySelectorAll('.kt-cd-stat')].map((x) => txt(x.querySelector('b')).replace(' /', ' per ')).filter((x) => x !== '\u2014'), (b.facts || []).map((f) => f[0]));
      if (b.mark !== 1) return;
      const rows = [...it.querySelectorAll('.hist-ex-row')]; same(T + 'lifts', rows.length, (b.lines || []).length);
      rows.forEach((r, j) => {
        const l = (b.lines || [])[j] || {}, name = r.querySelector('.hist-ex-name'), tag = name.querySelector('span'), mark = txt(tag); if (tag) tag.remove();
        same(T + 'lift', [txt(name), mark], [l.title, l.tag === 'Record' ? 'PR' : /first time/.test(l.sub) ? 'FIRST' : '']);
        same(T + 'lift note', txt(r.querySelector('.hist-ex-note')), (l.note || '').trim());
        const load = txt(r.querySelector('.hist-ex-weight')), got = l.value || '';
        same(T + 'load', load, / \u00d7 /.test(got) || / (lb|kg)$/.test(got) ? got.split(' \u00d7 ')[0].replace(/^\+/, '') : 'BW',
          l.sub === 'No set done' || /^No set done,/.test(l.sub) ? 'an entry with no set done says so' : 'the load is the best set\'s, not the entry\'s first');
      });
      same(T + 'supersets', (it.innerHTML.match(/>SS<\/div>/g) || []).length > 0, (b.lines || []).some((l) => /superset/.test(l.sub)));
    });
  });
  // Milestones reached, and lifts that stand still (a lift of one name; several are judged as one lift here).
  same('milestones', Object.keys(getMilestones() || {}).filter((k) => MILESTONE_DEFS.some((D) => D.steps.some((s) => k === D.k + '-' + s))).sort(), ((((_prgPage('milestones') || {}).blocks || []).filter((b) => b.id === 'earned')[0] || {}).rows || []).map((r) => r.id.slice(2)).sort());
  const ser = _e1rmSeries(), names = Object.create(null); Object.keys(ser).forEach((k) => { (names[_liftKey(k)] = names[_liftKey(k)] || []).push(k); });
  const stuck = Object.create(null); _plateauLifts().forEach((p) => { stuck[p.name] = p.days; });
  ((by.strength || {}).rows || []).filter((r) => r.kind === 'lift').forEach((r) => {
    const all = names[_liftKey(r.title)], got = /^No new best in (\d+) days$/.exec(r.sub || '');
    same('still ' + r.title, stuck[all[0]] || 0, got ? +got[1] : 0, all.length > 1 && 'several spellings are one lift');
    const last = ser[all[0]][ser[all[0]].length - 1], day = ser[all[0]].filter((p) => p.date === last.date);
    same('estimate ' + r.title, _rmDisp(Math.max(...day.map((p) => p.rm))), +r.num, all.length > 1 && 'several spellings are one lift');
  });
  // Where a lift is heading: the load, the same on both.
  box(renderStrengthTrends()).querySelectorAll('[data-n]').forEach((r) => {
    const all = names[_liftKey(r.dataset.n)], web = /([\d.]+ (?:lb|kg)) \u2248/.exec(txt(r)), row = ((((_prgPage('lift:' + r.dataset.n) || {}).blocks || []).filter((b) => b.id === 'lift.block')[0] || {}).rows || []).filter((x) => x.id === 'lift.pace')[0];
    if (web && all.length === 1) same('pace ' + r.dataset.n, web[1].replace(/^.*days/, ''), row && row.value);
  });
  // The records of a lift, as RECORD HISTORY has them.
  _prgLifts().slice(0, 6).forEach((L) => { const c = _prChain(L.name), p = _prgPage('records:' + L.name); same('records ' + L.name, c ? c.map((e) => [e.date, e.w > 0 ? _prLoadTxt(e.name, e.w) + ' \u00d7 ' + e.r : e.r]) : null,
    p && p.blocks[0].rows.slice().reverse().map((r, i) => [c[i].date, c[i].w > 0 ? r.title : parseInt(r.title, 10)])); });
  return { bad, may, n };
}
module.exports = { parity };
