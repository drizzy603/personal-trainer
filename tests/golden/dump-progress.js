// FPCore's fixtures of native Progress (build 66), built by the page itself: the screen _progressModel(rev) answers in the
// states of tests/lib/progress-states.js (a file each), and pages as progress.read answers them (page-*.json), in
// ios/App/FPKit/Tests/FPCoreTests/Fixtures/progress.
//   node tests/golden/dump-progress.js          writes them
//   node tests/golden/dump-progress.js --check  exits 1 when the page builds others (tests/golden/check.sh runs it)
// What would change by itself is fixed: the clock (each state's own, UTC), the document's id and the count of changes.
// Spec 142 holds the words; these files hold what FPCore must be able to read. typed/ there is written by hand.
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const { boot } = require('../lib/harness');
const { states } = require('../lib/progress-states');

const ROOT = path.resolve(__dirname, '..', '..');
const OUT = path.join(ROOT, 'ios/App/FPKit/Tests/FPCoreTests/Fixtures/progress');
// The pages written, by state: the file's name after page-, and the key asked for. The screen is written for every state but
// far-days, whose twenty years of months say nothing the others do not.
const NO_SCREEN = ['far-days'];
const PAGES = {
  everyday: { 'day-supersets': 'day:2026-12-14', 'day-watch': 'day:2026-12-16', 'day-run': 'day:2026-12-12', 'day-activity': 'day:2026-12-13', lift: 'lift:Bench Press', 'lift-bodyweight': 'lift:Pull Up', 'lift-once': 'lift:Back Squat',
    records: 'records:Bench Press', lifts: 'lifts', week: 'week', pace: 'pace', weight: 'weight', goals: 'goals', milestones: 'milestones', activities: 'activities', totals: 'totals' },
  'kg-miles-lime': { 'lift-lime': 'lift:Bench Press', 'pace-miles': 'pace', 'weight-kg': 'weight', 'goals-kg': 'goals' },
  empty: { 'goals-none': 'goals' },
  'only-runs': { 'pace-old': 'pace' },
  'only-activities': { 'activities-old': 'activities' },
  'before-start': { 'week-soon': 'week' },
  sunday: { recap: 'recap' },
  'old-shapes': { 'day-two': 'day:2026-12-11', 'day-old-shapes': 'day:2026-12-15' },
};
const text = (v) => JSON.stringify(v, null, 1) + '\n';
async function pageFiles() {
  const all = states(), files = {};
  let rev = 0;
  for (const name of Object.keys(all)) {
    const st = all[name], pages = PAGES[name] || {};
    if (NO_SCREEN.includes(name) && !PAGES[name]) continue;
    const app = await boot({ native: true, shell: 'tabs66', seed: st.seed, clock: { time: new Date(st.now) }, page: { timezoneId: 'UTC' } });
    try {
      await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 });
      const got = await app.page.evaluate(async (a) => {
        switchTab('progress'); _fpBoot = 'b1791561600000-c3'; _histVersion = 41;
        const out = { screen: _nativeJSON(_progressModel(a.rev)), pages: {} };
        for (const k of Object.keys(a.pages)) out.pages[k] = JSON.stringify(await FPScreens.call('progress.read', { what: 'page', key: a.pages[k] }));
        return out;
      }, { rev: ++rev, pages });
      if (app.errors.length) throw new Error(name + ': page errors: ' + app.errors.join(' | '));
      if (!NO_SCREEN.includes(name)) files[name] = text(JSON.parse(got.screen));
      Object.keys(got.pages).forEach((k) => { const p = JSON.parse(got.pages[k]); if (!p.ok) throw new Error(name + ': no page ' + k + ': ' + got.pages[k]); files['page-' + k] = text(p); });
    } finally { await app.close(); }
  }
  return files;
}
// The files whose text is not what the page builds now, and any file no state writes.
async function drift() {
  const now = await pageFiles(), bad = [];
  Object.keys(now).forEach((n) => { const p = path.join(OUT, n + '.json'); if (!fs.existsSync(p) || fs.readFileSync(p, 'utf8') !== now[n]) bad.push(n); });
  if (fs.existsSync(OUT)) fs.readdirSync(OUT).forEach((f) => { if (/\.json$/.test(f) && !now[f.slice(0, -5)]) bad.push(f + ' (no state writes it)'); });
  return bad;
}
module.exports = { pageFiles, drift, OUT };

if (require.main === module) {
  (async () => {
    if (process.argv.includes('--check')) {
      const bad = await drift();
      if (bad.length) { console.error('FAIL: the page builds other native Progress models for ' + bad.join(', ') + ' (node tests/golden/dump-progress.js writes them)'); process.exit(1); }
      console.log('ok: the page-built native Progress models match their fixtures');
      return;
    }
    const now = await pageFiles();
    fs.mkdirSync(OUT, { recursive: true });
    Object.keys(now).forEach((n) => fs.writeFileSync(path.join(OUT, n + '.json'), now[n]));
    console.log('wrote ' + Object.keys(now).length + ' models to ' + path.relative(ROOT, OUT));
  })().catch((e) => { console.error('FAIL: ' + (e && e.stack || e)); process.exit(1); });
}
