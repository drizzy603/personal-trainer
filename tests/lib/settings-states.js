// The states native Settings is held in (build 65): the seeds behind spec 137 and tests/golden/dump-settings.js.
// states(today) builds them around a day ('YYYY-MM-DD'), so the spec runs on today and the dump on its fixed clock. Each:
//   seed    localStorage at boot (strings), over tests/seed-dump.json; bare: no kt_* key at all but the seed's own
//   after   a script run once the page is up, for what a boot drops or rewrites (it draws nothing)
// The native copy's own figures of this document are fixed too (init): under STORE=shadow the real facade measures its start.
// Only data: what each state's rows must read is typed out in the spec.
const fs = require('fs');
const path = require('path');

const SEED = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'seed-dump.json'), 'utf8'));
const KEY = 'sk-ant-api03-test';
const day = (today, n) => { const d = new Date(today + 'T12:00:00Z'); d.setUTCDate(d.getUTCDate() + n); return d.toISOString().slice(0, 10); };
const noon = (iso, utc) => new Date(iso + 'T12:00:00' + (utc ? 'Z' : '')).getTime();   // where the page runs: UTC's noon is the next day already at UTC+12
// The demo programme with a change made to it.
function programme(change) { const r = JSON.parse(SEED.kt_routine); if (change) change(r); return JSON.stringify(r); }
const SEEN = "localStorage.setItem('kt_last_seen_build', APP_BUILD);";

// utc: the page runs in UTC whatever the zone here (the dump).
function states(today, utc) {
  const D = (n) => day(today, n);
  const one = {
    kt_user_name: 'Alex', kt_apikey: KEY,
    kt_coach_usage: JSON.stringify({ turns: 42, input: 68000, cacheRead: 242000, cacheWrite: 0, output: 24000, since: D(-22) }),
    kt_log_tabs: '["run","body"]', kt_notif_daily: '1', kt_notif_hour: '19', kt_hk_last_sync: String(noon(D(-1), utc)),
    kt_last_autobackup: D(0), kt_icloud_backup: D(0),
    kt_routine_archive: JSON.stringify([
      { id: 2, archivedAt: D(-60), routine: JSON.parse(programme((r) => { r.name = 'Spring block'; r.inUseFrom = D(-150); })) },
      { id: 1, archivedAt: D(-150), routine: JSON.parse(programme((r) => { r.name = 'Winter block'; r.inUseFrom = D(-240); })) },
    ]),
    kt_routine_backup: programme((r) => { r.weekPlan[0] = 'Rest'; }),
  };
  const five = (change) => programme((r) => {
    const w = r.weeks[5];
    r.dayNames = { Push: 'Chest + Back' };
    w.legs2 = [{ name: 'Romanian Deadlift', sets: 3, reps: 8, weight: 155, isMain: true }, { name: 'Hip Thrust', sets: 3, reps: 10, weight: 185 },
      { name: 'Leg Press', sets: 3, reps: 12, weight: 270 }, { name: 'Standing Calf Raise', sets: 3, reps: 15, weight: 90 }];
    w.weekPlan = ['Push', 'Legs2', 'Arms', 'Cycling', 'Run', 'Rest', 'Zumba'];
    if (change) change(r);
  });
  return {
    everyday: { seed: one, after: SEEN },
    empty: { bare: true, seed: {} },
    'empty-backup': { bare: true, seed: { kt_routine_backup: programme() } },
    'kg-miles-lime': { after: SEEN, seed: { kt_unit_w: 'kg', kt_unit_d: 'mi', kt_theme: 'dark', kt_dyn_type: '0', kt_notif_daily: '0',
      kt_rest_default: '135', kt_log_tabs: '[]', kt_apikey: KEY, kt_last_autobackup: D(0) } },
    'starter-name': { after: SEEN, seed: { kt_routine: programme((r) => { r.name = 'Your starter block'; }) } },
    'undo-and-warnings': {
      seed: Object.assign({}, one, { kt_last_autobackup: D(-5) }),
      after: "localStorage.setItem('kt_pre_restore', " + JSON.stringify(JSON.stringify({ at: noon(D(-1), utc), data: { kt_sessions: [{ id: 1 }, { id: 2 }, { id: 3 }], kt_runs: [{ id: 4 }] } })) + ');' +
        "localStorage.setItem('kt_err_log', " + JSON.stringify(JSON.stringify([1, 2, 3].map((n) => ({ t: noon(D(-n), utc), m: 'demo error ' + n })))) + ');' +
        "localStorage.setItem('kt_cached_html', new Array(2200001).join('x')); localStorage.setItem('kt_last_seen_build', '20991231-1');",
    },
    'undo-expired': { seed: one, after: SEEN + "localStorage.setItem('kt_pre_restore', " + JSON.stringify(JSON.stringify({ at: noon(D(-8), utc), data: { kt_sessions: [], kt_runs: [] } })) + ');' },
    schedule: { after: SEEN, seed: { kt_routine: five(), kt_user_name: 'Mary Ann', kt_apikey: KEY, kt_log_tabs: '["Cycling","run","body"]',
      kt_coach_usage: JSON.stringify({ turns: 1, input: 600, cacheRead: 200, cacheWrite: 0, output: 812, since: D(-3) }), kt_last_autobackup: D(-2) } },
    'one-day': { after: SEEN, seed: { kt_routine: five((r) => { r.weeks[5].weekPlan = ['Rest', 'Rest', 'Run', 'Rest', 'Rest', 'Rest', 'Rest']; }) } },
    'coach-off': { after: SEEN, seed: Object.assign({}, one, { kt_native_off: '1' }) },
    'settings-off': { after: SEEN, seed: Object.assign({}, one, { kt_native_settings_off: '1' }) },
  };
}

// The shell's TrovoStore plugin, answering window.__store (settings a state's own), and a bare state's keys taken out.
// The seed is written again at every load, so a bare state is bare after a reload too.
function init(o) {
  o = o || {};
  return '(function(){' +
    (o.bare ? 'var all = []; for (var i = 0; i < localStorage.length; i++) all.push(localStorage.key(i)); all.forEach(function (k) { if (/^kt_/.test(k) && !' + JSON.stringify(o.keep || {}) + '.hasOwnProperty(k)) localStorage.removeItem(k); });' : '') +
    'var P = window.Capacitor && window.Capacitor.Plugins;' +
    'if (P && ' + (o.store !== false) + ') {' +
    ' window.__store = ' + JSON.stringify(inStep(o.now || Date.now())) + ';' +
    ' P.TrovoStore = { status: function () { return window.__store ? Promise.resolve(JSON.parse(JSON.stringify(window.__store))) : new Promise(function () {}); },' +
    '  conflicts: function () { return Promise.resolve({ rows: [] }); }, setSwitch: function (a) { return Promise.resolve({ on: !!a.on }); } };' +
    ' (window.__ktStoreState || (window.__ktStoreState = { fallbacks: 0 })).bootMs = 2;' +
    '}' + (o.more || '') + '})();';
}
// StoreAttach.status(): attached, the last start in step, 24 items in 176 KB.
function inStep(now) {
  return { shell: '65', facade: 'attached', why: null, document: { at: now, attached: true, boot: 3, rule: 0, label: 'in step' },
    deviceSwitchOn: true, policyFacade: 'on', crashVerdicts: [], storeClosedWhy: null, counters: {},
    store: { state: 'ready', keys: 24, bytes: 180224, boot: 3, inStep: true, losses: [], lastHello: { at: now, boot: 3, rule: 0, label: 'in step', adopted: {}, wouldRepair: [] },
      counts: { counts: {} }, wipeOffer: null, putBackStaged: false } };
}
module.exports = { states, init, inStep, day, noon, programme, KEY, SEED };
