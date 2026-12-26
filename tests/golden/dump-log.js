// FPCore's fixtures of the native Log (build 67), built by the page itself: the model _lgModel(rev) answers in the states of
// tests/lib/log-states.js named in FILES (a file each), and the pages (page-*.json) and forms (form-*.json) as log.read
// answers them, in ios/App/FPKit/Tests/FPCoreTests/Fixtures/log.
//   node tests/golden/dump-log.js          writes them
//   node tests/golden/dump-log.js --check  exits 1 when the page builds others (tests/golden/check.sh runs it)
// What would change by itself is fixed: the clock (each state's own, UTC), the document's id and the count of changes.
// Spec 159 holds the words; these files hold what FPCore must be able to read. typed/ there is written by hand.
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const { boot } = require('../lib/harness');
const { states } = require('../lib/log-states');
const { at } = require('../lib/progress-states');

const ROOT = path.resolve(__dirname, '..', '..');
const OUT = path.join(ROOT, 'ios/App/FPKit/Tests/FPCoreTests/Fixtures/log');
const run = (d) => 'run:' + at(d, 7) + ':' + d;
// By state: the pages and the forms written beside its model, the file's name after page- or form- and the key asked for.
// model false: the pages and forms alone. seed: what is stored over the state's own.
const FILES = {
  monday: { page: { 'workout-plan': 'workout:Pull', week: 'thisweek', move: 'move:2026-12-14' } },
  friday: { page: { else: 'else', workout: 'workout:Pull', 'move-done': 'move:2026-12-16', day: 'day:2026-12-18' }, form: { 'run-another': 'run', weight: 'weight' } },
  rest: {}, 'under-way': { page: { 'workout-under': 'workout:Push' } }, 'under-way-rest': {}, watch: {}, light: {}, none: { form: { 'weight-first': 'weight' } }, before: {},
  odd: { page: { 'else-odd': 'else', 'week-odd': 'thisweek' }, form: { 'run-miles': 'run', 'weight-kg': 'weight', 'activity-miles': 'activity:Cycling' } },
  'round-held': {}, 'round-over': {}, 'round-new': {}, notices: { page: { notices: 'notices', lift: 'lift:Bench Press' } }, 'notices-done': {}, back: {},
  places: { page: { weighins: 'weighins', measured: 'measured', kinds: 'kinds', 'run-tempo': run('2026-12-16') }, form: { measures: 'measures', activity: 'activity', 'activity-sets': 'activity:Tennis', 'activity-plain': 'activity:Yoga' } },
  'runs-done': {}, pages: { page: { readiness: 'readiness', run: run('2026-12-15'), 'week-named': 'thisweek' } },
  'run-day': { form: { run: 'run' } }, 'none-key': { model: false, form: { crossfit: 'activity:CrossFit' } },
  'places-lime': { of: 'places', seed: { kt_theme: 'dark', kt_unit_w: 'kg', kt_unit_d: 'mi' } },
};
const text = (v) => JSON.stringify(v, null, 1) + '\n';
async function files() {
  const all = states(), out = {};
  let rev = 0;
  for (const name of Object.keys(FILES)) {
    const f = FILES[name], st = all[f.of || name];
    const app = await boot({ native: true, shell: 'tabs66', seed: Object.assign({}, st.seed, f.seed), clock: { time: new Date(st.now) }, page: { timezoneId: 'UTC' } });
    try {
      await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 });
      const got = await app.page.evaluate((a) => {
        if (a.st.watch) _onWatchLive(JSON.stringify(a.st.watch));
        if (a.st.away) lapsePending = a.st.away; if (a.st.health) _hkPendingRun = a.st.health;
        _fp.shown.log = true; _fpBoot = 'b1791561600000-c3'; _histVersion = 41;
        const o = { model: _nativeJSON(_lgModel(a.rev)), page: {}, form: {} };
        ['page', 'form'].forEach((k) => Object.keys(a[k]).forEach((n) => { o[k][n] = _nativeJSON(_lgRead(k, a[k][n])); }));
        return o;
      }, { rev: ++rev, st, page: f.page || {}, form: f.form || {} });
      if (app.errors.length) throw new Error(name + ': page errors: ' + app.errors.join(' | '));
      if (f.model !== false) out[name] = text(JSON.parse(got.model));
      ['page', 'form'].forEach((k) => Object.keys(got[k]).forEach((n) => { const p = JSON.parse(got[k][n]); if (!p.ok) throw new Error(name + ': no ' + k + ' ' + n + ': ' + got[k][n]); out[k + '-' + n] = text(p); }));
    } finally { await app.close(); }
  }
  return out;
}
// The files whose text is not what the page builds now, and any file no state writes.
async function drift() {
  const now = await files(), bad = [];
  Object.keys(now).forEach((n) => { const p = path.join(OUT, n + '.json'); if (!fs.existsSync(p) || fs.readFileSync(p, 'utf8') !== now[n]) bad.push(n); });
  if (fs.existsSync(OUT)) fs.readdirSync(OUT).forEach((f) => { if (/\.json$/.test(f) && !now[f.slice(0, -5)]) bad.push(f + ' (no state writes it)'); });
  return bad;
}
module.exports = { files, drift, OUT };

if (require.main === module) {
  (async () => {
    if (process.argv.includes('--check')) {
      const bad = await drift();
      if (bad.length) { console.error('FAIL: the page builds other native Log models for ' + bad.join(', ') + ' (node tests/golden/dump-log.js writes them)'); process.exit(1); }
      console.log('ok: the page-built native Log models match their fixtures');
      return;
    }
    const now = await files();
    fs.mkdirSync(OUT, { recursive: true });
    Object.keys(now).forEach((n) => fs.writeFileSync(path.join(OUT, n + '.json'), now[n]));
    console.log('wrote ' + Object.keys(now).length + ' models to ' + path.relative(ROOT, OUT));
  })().catch((e) => { console.error('FAIL: ' + (e && e.stack || e)); process.exit(1); });
}
