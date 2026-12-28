// FPCore's fixtures of the native workout (build 68), built by the page itself: the model _wkModel(rev) answers in the states of
// tests/lib/workout-states.js named in FILES, in ios/App/FPKit/Tests/FPCoreTests/Fixtures/workout.
//   node tests/golden/dump-workout.js          writes them
//   node tests/golden/dump-workout.js --check  exits 1 when the page builds others (tests/golden/check.sh runs it)
// What would change by itself is fixed: the clock (each state's own, UTC, 7 seconds a press), the document's
// id and the count of changes. Spec 162 holds the words; these files hold what FPCore must be able to read. typed/ there is
// written by hand.
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const { boot } = require('../lib/harness');
const { states, drive } = require('../lib/workout-states');

const ROOT = path.resolve(__dirname, '..', '..');
const OUT = path.join(ROOT, 'ios/App/FPKit/Tests/FPCoreTests/Fixtures/workout');
const FILES = ['first', 'record', 'answered', 'next-lift', 'pair-a', 'pair-b', 'pair-half', 'done', 'skipped', 'more', 'watch', 'waiting', 'easy', 'kg', 'lime',
  'odd', 'odd-limit', 'odd-sets', 'odd-held', 'odd-body', 'odd-carry', 'odd-open', 'end', 'end-kg', 'end-carry', 'end-first', 'end-key', 'end-tenth'];
const text = (v) => JSON.stringify(v, null, 1) + '\n';
async function files() {
  const all = states(), out = {};
  let rev = 0;
  for (const name of FILES) {
    const st = all[name];
    const app = await boot({ native: true, shell: 'tabs68', seed: st.seed, clock: { time: new Date(st.now) }, page: { timezoneId: 'UTC' } });
    try {
      await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 });
      await app.page.evaluate((t) => { window.__now = t; Date.now = () => window.__now; }, Date.parse(st.now) + 5000);
      for (const step of st.do) {
        await drive(app.page, [step]);
        await app.page.evaluate((ms) => { window.__now += ms; }, step[0] === 'clock' ? step[1] * 60000 : 7000);
      }
      const got = await app.page.evaluate((rev) => { _fpBoot = 'b1791561600000-c3'; return _nativeJSON(_wkModel(rev)); }, ++rev);
      if (app.errors.length) throw new Error(name + ': page errors: ' + app.errors.join(' | '));
      out[name] = text(JSON.parse(got));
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
      if (bad.length) { console.error('FAIL: the page builds other native workouts for ' + bad.join(', ') + ' (node tests/golden/dump-workout.js writes them)'); process.exit(1); }
      console.log('ok: the page-built native workouts match their fixtures');
      return;
    }
    const now = await files();
    fs.mkdirSync(OUT, { recursive: true });
    Object.keys(now).forEach((n) => fs.writeFileSync(path.join(OUT, n + '.json'), now[n]));
    console.log('wrote ' + Object.keys(now).length + ' models to ' + path.relative(ROOT, OUT));
  })().catch((e) => { console.error('FAIL: ' + (e && e.stack || e)); process.exit(1); });
}
