// FPCore's fixtures of native Settings (build 65), built by the page itself: the model _settingsModel(rev) answers in the
// states of tests/lib/settings-states.js, one file each in ios/App/FPKit/Tests/FPCoreTests/Fixtures/settings.
//   node tests/golden/dump-settings.js          writes them
//   node tests/golden/dump-settings.js --check  exits 1 when the page builds others (tests/golden/check.sh runs it)
// What would change by itself is fixed: the clock (the golden CLOCK, UTC), the document's id, the page's own build and
// the storage's sizes. Spec 137 holds the words; these files hold what FPCore must be able to read.
const fs = require('fs');
const path = require('path');
const { boot } = require('../lib/harness');
const { CLOCK, CLOCK_INIT } = require('./coach-cases');
const { states, init } = require('../lib/settings-states');

const ROOT = path.resolve(__dirname, '..', '..');
const OUT = path.join(ROOT, 'ios/App/FPKit/Tests/FPCoreTests/Fixtures/settings');
const SHELL = 'tabs65';
const KB = 1024, MB = 1048576;
// file: the state, the caller's rev, the storage's sizes, and a script for what a state adds (a route, a row at work)
const FILES = {
  everyday: { state: 'everyday', rev: 1, bytes: { data: 148 * KB, chat: 5 * KB, cache: 0 } },
  empty: { state: 'empty', rev: 2, bytes: { data: 3 * KB, chat: 0, cache: 0 } },
  'kg-miles-lime': { state: 'kg-miles-lime', rev: 3, bytes: { data: 120 * KB, chat: 0, cache: 0 } },
  // the pages whose rows are there only while they are open, open; times are moments, not this Mac's noon
  'undo-and-warnings': { state: 'undo-and-warnings', rev: 4, bytes: { data: 0.3 * MB, chat: 5 * KB, cache: 4.2 * MB }, more: "var at = Date.UTC(2026, 9, 8, 12); _setPath = ['copy', 'errors', 'history'];" +
    " localStorage.setItem('kt_err_log', JSON.stringify([{ t: at, m: 'demo error 1' }, { t: at - 86400000, m: 'demo error 2' }])); localStorage.setItem('kt_wch_log', '[\"18:02:11 plan pushed\",\"18:02:10 hello\"]');" +
    " _fpStore.rows = [{ id: 7, key: 'kt_weights', why: 'lag', units: 900, at: at }, { id: 6, key: 'kt_theme', why: 'unexplained', units: null, at: at }];" },
  schedule: { state: 'schedule', rev: 5, bytes: { data: 121 * KB, chat: 0, cache: 0 }, more: "_setRouteTo(['schedule', 'day.wed'], 'day.wed.naming');" },
  // build 68's binary: the pages of native Progress, native Log and the native workout in About, one switched off on this iPhone
  'native-tabs': { state: 'everyday', rev: 8, shell: 'tabs68', bytes: { data: 148 * KB, chat: 5 * KB, cache: 0 }, more: "localStorage.setItem('kt_native_progress_off', '1');" },
  // build 69's binary: the rows that lead to the programme's own page, its switch in About, and a place there the page asks for
  'native-programme': { state: 'everyday', rev: 9, shell: 'tabs69', bytes: { data: 148 * KB, chat: 5 * KB, cache: 0 }, more: "_histVersion = 5; _setRouteTo(['pg:plan']);" },
  'coach-off': { state: 'coach-off', rev: 6, bytes: { data: 148 * KB, chat: 5 * KB, cache: 0 } },
  busy: { state: 'everyday', rev: 7, bytes: { data: 148 * KB, chat: 5 * KB, cache: 0 }, more: "_setBusy['data.backupnow'] = {}; _setBusy['coach.removekey'] = { ask: true }; _setBusy['workout.reminder'] = { on: true };" },
};
async function pageModels() {
  const all = states(CLOCK.slice(0, 10), true), now = Date.parse(CLOCK + 'Z'), files = {};
  for (const name of Object.keys(FILES)) {
    const f = FILES[name], st = all[f.state];
    const app = await boot({ native: true, shell: f.shell || SHELL, seed: st.seed, page: { timezoneId: 'UTC' }, init: CLOCK_INIT + ';' + init({ bare: st.bare, keep: st.seed, now }) });
    try {
      await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 });
      await app.page.evaluate((a) => {
        APP_BUILD = '20261222-1';
        switchTab('settings'); (0, eval)(a.after); _fpStoreRefresh(true); _fpChatRefresh(true);
      }, { after: st.after || '' });
      await app.page.waitForFunction(() => _fpStore.st && _fpChat.st && !_fpStore.busy && !_fpChat.busy);
      const text = await app.page.evaluate((f) => {
        const b = f.bytes; window._storageBytes = () => ({ total: b.data + b.chat + b.cache, data: b.data, chat: b.chat, cache: b.cache });
        _fpBoot = 'b1791561600000-c3'; _fp.shown.settings = false; (0, eval)(f.more || '');
        return _nativeJSON(_settingsModel(f.rev));
      }, f);
      if (app.errors.length) throw new Error(name + ': page errors: ' + app.errors.join(' | '));
      files[name] = JSON.stringify(JSON.parse(text), null, 1) + '\n';
    } finally { await app.close(); }
  }
  return files;
}
// The files whose text is not what the page builds now, and any file no state writes (kinds.json, each kind once, is written by hand).
async function drift() {
  const now = await pageModels(), bad = [];
  Object.keys(now).forEach((n) => { const p = path.join(OUT, n + '.json'); if (!fs.existsSync(p) || fs.readFileSync(p, 'utf8') !== now[n]) bad.push(n); });
  if (fs.existsSync(OUT)) fs.readdirSync(OUT).forEach((f) => { if (/\.json$/.test(f) && !now[f.slice(0, -5)] && f !== 'kinds.json') bad.push(f + ' (no state writes it)'); });
  return bad;
}
module.exports = { pageModels, drift, FILES, OUT };

if (require.main === module) {
  (async () => {
    if (process.argv.includes('--check')) {
      const bad = await drift();
      if (bad.length) { console.error('FAIL: the page builds other native Settings models for ' + bad.join(', ') + ' (node tests/golden/dump-settings.js writes them)'); process.exit(1); }
      console.log('ok: the page-built native Settings models match their fixtures');
      return;
    }
    const now = await pageModels();
    fs.mkdirSync(OUT, { recursive: true });
    Object.keys(now).forEach((n) => fs.writeFileSync(path.join(OUT, n + '.json'), now[n]));
    console.log('wrote ' + Object.keys(now).length + ' models to ' + path.relative(ROOT, OUT));
  })().catch((e) => { console.error('FAIL: ' + (e && e.stack || e)); process.exit(1); });
}
