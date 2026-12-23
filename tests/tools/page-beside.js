// Two pages side by side on the same log at the same minute: every word and figure of Progress, Today, the day sheets,
// Compare, the posters, the Monday review and what the coach is told, and what differs between them.
//
//   node tests/tools/page-beside.js <before> [after]
//
// <before> is a page file or a commit (its index.html); [after] the same, this checkout's page without it. The logs: the
// demo seed, and a year nobody edited in lb and km (a Sunday) and in kg and miles (a Wednesday). Prints one line a
// difference, before => after, in words where the words differ and as markup where they do not; what moved in a chart's
// drawing alone is counted, not printed. Exit 0: nothing differs. 1: something does, for you to read. 2: no such page.
// It is a reading aid for a change to a shared function, never a gate: a change that means to move a figure moves it here.
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const { boot, SEED } = require('../lib/harness');
const ROOT = path.resolve(__dirname, '..', '..'), J = JSON.stringify;

function page(arg) {
  if (!arg) return fs.readFileSync(path.join(ROOT, 'index.html'), 'utf8');
  if (fs.existsSync(arg)) return fs.readFileSync(arg, 'utf8');
  try { return execFileSync('git', ['show', arg + ':index.html'], { cwd: ROOT, encoding: 'utf8', maxBuffer: 256 * 1024 * 1024, stdio: ['ignore', 'pipe', 'ignore'] }); }
  catch (e) { console.error('no page file and no commit: ' + arg); process.exit(2); }
}

// ── The logs ─────────────────────────────────────────────────────────────────
const at = (iso, h) => new Date(iso + 'T' + String(h || 10).padStart(2, '0') + ':00:00');
const add = (iso, n) => { const d = at(iso, 12); d.setDate(d.getDate() + n); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); };
const MON = '2026-12-14';
// Three lift days, two runs and an activity a week, a weigh-in a week, loads that climb; stamped as the app stamps them.
function year(end) {
  const S = [], R = [], P = [], B = [], best = {};
  let id = 0;
  for (let w = 51; w >= 0; w--) {
    const m = add(MON, -7 * w), up = Math.floor((51 - w) / 4) * 5;
    const lift = (n, type, lifts) => {
      const date = add(m, n); if (date > end) return;
      const prs = Object.keys(lifts).filter((k) => { const top = Math.max(...lifts[k].map((x) => x[0])); if (!(top > (best[k] || 0))) return false; best[k] = top; return true; });
      S.push({ id: at(date, 18).getTime() + (++id), date, type, week: Math.max(1, 6 - w), note: '', prs, startedAt: at(date, 17).getTime(),
        exercises: Object.keys(lifts).map((name) => { const s = lifts[name]; return { name, sets: s.length, reps: s.map((x) => x[1]), weight: Math.max(...s.map((x) => x[0])), weightLog: s.map((x) => x[0]), rpe: 8 }; }) });
    };
    lift(0, 'Push', { 'Bench Press': [[135 + up, 8], [135 + up, 8], [135 + up, 7]], 'Overhead Press': [[75 + up, 8], [75 + up, 8]] });
    lift(2, 'Pull', { 'Barbell Row': [[115 + up, 10], [115 + up, 10]], 'Pull Up': [[0, 8], [0, 6]] });
    lift(4, 'Legs', { 'Back Squat': [[185 + up, 5], [185 + up, 5]], 'Romanian Deadlift': [[155 + up, 8]] });
    const run = (n, km, pace) => { const date = add(m, n), t = Math.round(km * (pace - (51 - w))); if (date <= end) R.push({ id: at(date, 7).getTime() + (++id), date, distance: km, time: Math.floor(t / 60) + ':' + String(t % 60).padStart(2, '0'), type: 'easy', note: '', hr: 140 + (w % 9) }); };
    run(1, 5, 360); run(5, 8 + (w % 5), 390);
    const date = add(m, 3), kind = [['Tennis', { setsWon: w % 2 ? 2 : 0, setsLost: 1 }], ['Cycling', { distance: 20 + (w % 7) }], ['Basketball', { result: w % 2 ? 'Win' : 'Loss' }]][w % 3];
    if (date <= end) P.push({ id: at(date, 12).getTime() + (++id), date, type: kind[0], duration: 60, data: kind[1], notes: '' });
    B.push({ id: at(m, 6).getTime(), date: m, weight: Math.round((190 - (51 - w) * 0.2) * 10) / 10 });
  }
  return { kt_sessions: J(S.reverse()), kt_runs: J(R.reverse()), kt_sports: J(P.reverse()), kt_bw: J(B.reverse()), kt_prs: J(best), kt_bench_goal: '225', kt_squat_goal: '315', kt_bw_goal: '175', kt_5k_goal: '1500' };
}
function plan(seed) {
  const r = JSON.parse(SEED.kt_routine);
  r.weekPlan = ['Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest', 'Rest'];
  r.weeks.forEach((w) => { delete w.weekPlan; delete w.wkNote; w.runs = {}; w.sports = {}; });
  return Object.assign({ kt_routine: J(r), kt_week: '6', kt_week_monday: MON, kt_streak_seeded: '1' }, seed);
}
const LOGS = [
  ['the demo seed', at('2026-07-21', 20), { kt_streak_seeded: '1' }],
  ['a year in lb and km, a Sunday', at(add(MON, 6), 20), plan(year(add(MON, 6)))],
  ['a year in kg and miles, a Wednesday', at(add(MON, 2), 20), plan(Object.assign(year(add(MON, 2)), { kt_unit_w: 'kg', kt_unit_d: 'mi' }))],
];

// ── Everything there is to read, as {place: [tokens]} ────────────────────────
const READ = async () => {
  const out = {}, $ = (id) => document.getElementById(id), last = () => [...document.querySelectorAll('.kt-sheet-overlay')].pop();
  const html = (el) => (el ? el.innerHTML : 'none').replace(/\b([cs]g)\d+/g, '$1').split(/(?=<)|(?<=>)/).map((x) => x.trim()).filter(Boolean);
  const screen = () => html($('screen'));
  switchTab('log'); out.today = screen();
  progressTab = 'lifts'; switchTab('progress'); await new Promise((r) => setTimeout(r, 30));
  ['runs', 'sports', 'lifts'].forEach((t) => { setProgressTab(t); out[t] = screen(); });
  _progressHeroVariants().forEach((v) => { out['sentence ' + v.key] = [v.greeting, v.line1, v.line2, v.body]; });
  showAllPRs = true; render(); out.records = screen(); showAllPRs = false; render();
  [...document.querySelectorAll('#screen [data-n]')].map((e) => e.dataset.n).forEach((n) => { toggleStrengthChart(n); out['curve ' + n] = html([...document.querySelectorAll('#screen [data-n]')].find((e) => e.dataset.n === n).parentElement); toggleStrengthChart(n); });
  const days = _calActiveDays(), now = [calYear, calMonth];
  [...new Set(days.map((d) => d.slice(0, 7)))].forEach((m) => { calYear = +m.slice(0, 4); calMonth = +m.slice(5) - 1; render(); out['month ' + m] = html(document.querySelector('#screen .kt-cal-card')).concat(JSON.stringify(_monthStats(m))); });
  [calYear, calMonth] = now; render();
  [...new Set(days.map(_mondayKeyOf))].forEach((w) => { out['week ' + w] = [JSON.stringify(_weekStats(w, 6))]; });
  days.forEach((d) => { const e = document.createElement('div'); e.innerHTML = _calDayHTML(d); out['day ' + d] = html(e); });
  ['lift', 'run'].forEach((k) => {
    const L = k === 'run' ? getRuns() : getSessions(); cmpOn = true; cmpKind = k; cmpPicks = [String(L[0].id), String(L[3].id)]; render();
    out['compare ' + k] = html($('cal-detail')).concat(html($('cmp-tray'))); openCompareSheet(); out['compare sheet ' + k] = html(last()); last().remove(); _cmpExit();
  });
  getSessions().slice(0, 12).forEach((s) => { out['share card ' + s.date + ' ' + s.type] = [JSON.stringify(_shareCardModel(s))]; });
  out.recap = [renderWeekRecap(getSessions(), getRuns())]; out.review = _buildWeekReviewMsg().split('\n');
  openLocalWeekReview(); out['review sheet'] = html(last()); if (last()) last().remove();
  out.coach = buildSystemPrompt().split('\n');
  out.stored = Object.keys(localStorage).sort().filter((k) => k !== 'kt_last_open' && k !== 'kt_wch_log');
  return out;
};

// The runs of tokens that differ, as [before, after] in words, or as markup when the words are the same.
function hunks(a, b) {
  const n = a.length, m = b.length, L = Array.from({ length: n + 1 }, () => new Uint16Array(m + 1)), out = [];
  for (let i = n - 1; i >= 0; i--) for (let j = m - 1; j >= 0; j--) L[i][j] = a[i] === b[j] ? L[i + 1][j + 1] + 1 : Math.max(L[i + 1][j], L[i][j + 1]);
  let i = 0, j = 0, x = [], y = [];
  const put = () => {
    if (!x.length && !y.length) return;
    const words = (t) => t.filter((s) => s[0] !== '<').join(' ');
    out.push(words(x) !== words(y) ? [words(x), words(y)] : [x.join(''), y.join('')]); x = []; y = [];
  };
  while (i < n || j < m) {
    if (i < n && j < m && a[i] === b[j]) { put(); i++; j++; } else if (j >= m || (i < n && L[i + 1][j] >= L[i][j + 1])) x.push(a[i++]); else y.push(b[j++]);
  }
  put();
  return out;
}
const shapeless = (h) => h.map((x) => x.replace(/ (d|cx|cy|x|y)="[^"]*"/g, ''));

(async () => {
  const pages = [page(process.argv[2] || (console.error('which page before?'), process.exit(2))), page(process.argv[3])];
  let all = 0;
  for (const [name, time, seed] of LOGS) {
    const got = await Promise.all(pages.map(async (html) => {
      const app = await boot({ html, clock: { time }, seed: Object.assign({}, seed, { kt_progress_hero: J({ date: at('2026-01-01').toISOString().slice(0, 10), pick: 'total' }) }), init: 'Math.random = function () { return 0.3; };' });
      try { await app.page.waitForFunction(() => !coachCardLoading); const r = await app.page.evaluate(READ); if (app.errors.length) throw new Error('page error: ' + app.errors.join(' | ')); return r; } finally { await app.close(); }
    }));
    const seen = new Map(); let drawn = 0;
    [...new Set(got.flatMap((g) => Object.keys(g)))].forEach((k) => hunks(got[0][k] || [], got[1][k] || []).forEach((h) => {
      const [x, y] = shapeless(h); if (x === y) { drawn++; return; }
      const t = J(h[0].slice(0, 400)) + ' => ' + J(h[1].slice(0, 400)); seen.set(t, (seen.get(t) || []).concat(k));
    }));
    console.log('\n' + name + ': ' + Object.keys(got[1]).length + ' places read, ' + seen.size + ' differences' + (drawn ? ', ' + drawn + ' places in a drawing moved' : ''));
    seen.forEach((where, t) => console.log('  [' + where.slice(0, 3).join(', ') + (where.length > 3 ? ' and ' + (where.length - 3) + ' more' : '') + '] ' + t));
    all += seen.size + drawn;
  }
  process.exitCode = all ? 1 : 0;
})().catch((e) => { console.error(e); process.exit(3); });
