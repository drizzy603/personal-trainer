// 121: the page's hooks for the native copy (plan task S6), whatever STORE says.
// - Settings › About › Storage reads the shell's TrovoStore plugin: no row in the browser, none with the plugin but
//   without the shell's flag (window.__FP_SHELL), and with both the row reads the plugin's status ("In step · N items ·
//   X KB"), or how else the copy stands now (a wipe found at this start, changes made without it, off and why). Its
//   sheet shows what the starts found (changes made without the copy, changes this iPhone lost, unexplained
//   differences), fallbacks, timings, breaker trips and crash markers; Put back previews, asks, then stages (one kept
//   value, or everything a wipe took); a value the copy kept as none goes back as a removal, its button and question
//   say Remove and what is deleted; the Native copy switch, Export a copy, and "Test: quit after next save" only
//   where the shell offers it.
// - The end of boot: the OTA confirm goes even when the first render is the coach route (it returns before the first
//   paint's confirm), exactly once; a shell's TrovoShell hears bootDone {page} at the end of boot, only with the flag.
// - The tools' launch arguments arrive in the flag (dev.nav once per launch, dev.theme painted and never saved);
//   kt_dev_nav still works without it.
// - The privacy copy is true with or without a native copy.
// The watch drain's re-send to the store before the wrist's queue is cleared is spec 120's.
// Every native boot names shell: 'none': each builds the shell it means in opts.init (the flag or none, TrovoStore,
// TrovoShell), and FP_SHELL_INERT=1 must not paint the harness's inert flag and TrovoShell mock over it.
const { boot, assert, run } = require('../lib/harness');

// One case at a time: each starts its own browser.
let _chain = Promise.resolve();
function serial(name, fn) {
  const prev = _chain;
  let done;
  _chain = new Promise((r) => { done = r; });
  run(name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const ev = (app, fn, arg) => app.page.evaluate(fn, arg);
const settle = (app, ms) => app.page.waitForTimeout(ms || 120);

const FLAG = { v: 1, min: 1, shell: '60', screens: [] };
const NOW = Date.now();

// StoreAttach.status() as the shell's TrovoStore plugin returns it: attached, the last start in step.
function inStep() {
  return {
    shell: '60', page: '20261010-3', facade: 'attached', why: null,
    document: { at: NOW, attached: true, boot: 3, rule: 0, label: 'in step', helloMs: 2.4, bootDone: true },
    deviceSwitchOn: true, policyFacade: 'on', policyRepair: 'off', breakerArmed: false, breakerTrips: 0, skippingThisLaunch: false,
    crashVerdicts: [], markerFoundAtLaunch: null, storeClosedWhy: null,
    counters: { prompts: 120, promptMs: 36, promptMaxMs: 1.8, hellos: 3, posts: 0, postsApplied: 0, postsStale: 0 },
    pagesAlive: 1,
    store: {
      state: 'ready', build: 60, schema: 1, minReader: 60, keys: 24, bytes: 180224, tombstones: 2, unknownEnc: 0, boot: 3, conflicts: 0,
      lastHello: { at: NOW, boot: 3, rule: 0, label: 'in step', adopted: {}, wouldRepair: [] },
      counts: { counts: { hellos: 3, inStep: 2, migrate: 1 }, maxMs: {} },
      wipeOffer: null, putBackStaged: false, putBackWaiting: 0, snaps: ['2026-10-11.json'], inStep: true,
    },
    testQuit: null, testQuitArmed: false, testKill: false,
  };
}
// The start after a hard kill: WebKit had lost two saves the copy kept (rule 6), with history behind it.
function lagged() {
  const st = inStep();
  st.document.rule = 6; st.document.label = 'lag';
  st.breakerTrips = 2; st.breakerLastTrip = NOW - 86400000;
  st.crashVerdicts = [{ piece: 'store', shell: '60', page: '20261009-1', why: 'crash marker: the app closed during a native copy save', at: NOW - 3600000 }];
  st.store.inStep = false; st.store.conflicts = 2;
  st.store.lastHello = { at: NOW, boot: 3, rule: 6, label: 'lag', adopted: { lag: ['kt_runner_draft', 'kt_sessions'] }, wouldRepair: ['kt_runner_draft', 'kt_sessions'] };
  st.store.counts.counts = { hellos: 9, inStep: 5, migrate: 1, olderBuild: 1, lag: 1, wouldRepairKeys: 2, unexplained: 1, full: 3, busy: 1, err: 0 };
  return st;
}
const ROWS = [
  { id: 7, at: NOW - 60000, key: 'kt_sessions', why: 'lag', h: '2:a:b', hnew: '1:c:d', units: 5120 },
  { id: 6, at: NOW - 7200000, key: 'kt_last_open', why: 'older build', h: '13:e:f', hnew: '13:g:h', units: 13 },
];
const PLAN = { items: [{ key: 'kt_sessions', outcome: 'put back', added: 1, origin: 'conflict:7' }], count: 1 };

// The document-start script: a TrovoStore plugin standing in for the shell's (recording each call), optionally the
// shell's flag, TrovoShell and TrovoOta, and the first render forced onto the coach route.
function init(cfg) {
  return '(' + function (cfg) {
    window.__ts = { calls: [], status: cfg.status, rows: cfg.rows || [], plan: cfg.plan || { items: [], count: 0 }, events: [] };
    var P = window.Capacitor && window.Capacitor.Plugins;
    var copy = function (o) { return JSON.parse(JSON.stringify(o)); };
    if (P && cfg.status) {
      P.TrovoStore = {
        status: function () { __ts.calls.push(['status']); return Promise.resolve(copy(__ts.status)); },
        conflicts: function (o) { __ts.calls.push(['conflicts', o]); return Promise.resolve({ rows: copy(__ts.rows) }); },
        putBack: function (o) {
          __ts.calls.push(['putBack', o]);
          var r = copy(__ts.plan); r.staged = !o.preview && r.count > 0;
          return Promise.resolve(r);
        },
        setSwitch: function (o) { __ts.calls.push(['setSwitch', o]); __ts.status.deviceSwitchOn = !!o.on; return Promise.resolve({ on: !!o.on }); },
        exportCopy: function () { __ts.calls.push(['exportCopy']); return Promise.resolve({ shared: true, keys: 24, bytes: 180224, name: 'x.json' }); },
      };
      if (cfg.testKill) {
        P.TrovoStore.testKill = function (o) { __ts.calls.push(['testKill', o]); __ts.status.testQuitArmed = !!o.arm; return Promise.resolve({ armed: !!o.arm }); };
      }
    }
    if (P && cfg.ota) {
      P.TrovoOta = {
        confirm: function () { __ts.events.push(['confirm', typeof window._trovoOpen]); return Promise.resolve(); },
        status: function () { return Promise.resolve({}); },
      };
    }
    if (P && cfg.shellPlugin) {
      P.TrovoShell = { bootDone: function (o) { __ts.events.push(['bootDone', typeof window._trovoOpen, o]); return Promise.resolve({ ok: true }); } };
    }
    if (P && cfg.icon) P.TrovoIcon = { set: function (o) { __ts.events.push(['icon', o.name]); return Promise.resolve({ changed: true }); } };
    if (cfg.flag) window.__FP_SHELL = cfg.flag;
    if (cfg.coachFirst) {
      // `var currentTab = 'log'` assigns through this setter: the boot render sees the coach route.
      var v, first = true;
      Object.defineProperty(window, 'currentTab', { configurable: true, get: function () { return v; },
        set: function (x) { v = first ? 'coach' : x; first = false; } });
    }
  } + ')(' + JSON.stringify(cfg) + ');';
}
const rowText = (app) => ev(app, () => { const r = document.getElementById('fp-store-row'); return r ? r.textContent : null; });

serial('the Storage row: none in the browser or without the shell\'s flag, the plugin\'s status with both', async () => {
  // The browser and the PWA: no plugin.
  let app = await boot();
  try {
    await ev(app, () => switchTab('settings'));
    assert(await rowText(app) === null, 'no row in the browser');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
  // A shell before 60: native, no TrovoStore.
  app = await boot({ native: true, shell: 'none' });
  try {
    await ev(app, () => switchTab('settings'));
    assert(await rowText(app) === null, 'no row on a shell without the plugin');
  } finally { await app.close(); }
  // The plugin but no flag: nothing changes, and the plugin is never asked.
  app = await boot({ native: true, shell: 'none', init: init({ status: inStep() }) });
  try {
    await ev(app, () => switchTab('settings'));
    await settle(app, 200);
    const out = await ev(app, () => ({ row: !!document.getElementById('fp-store-row'), calls: __ts.calls.length, sheet: (openStorageSheet(), !!document.getElementById('fpStoreOverlay')) }));
    assert(!out.row && out.calls === 0 && !out.sheet, 'without the flag: no row, no sheet, no call: ' + JSON.stringify(out));
  } finally { await app.close(); }
  // Both: the row reads the mocked status.
  app = await boot({ native: true, shell: 'none', init: init({ status: inStep(), flag: FLAG }) });
  try {
    await ev(app, () => switchTab('settings'));
    await app.page.waitForFunction(() => /In step/.test((document.getElementById('fp-store-sub') || {}).textContent || ''), null, { timeout: 3000 });
    const out = await ev(app, () => {
      const row = document.getElementById('fp-store-row');
      const group = row.closest('.settings-group');
      return { title: row.querySelector('.settings-row-title').textContent, sub: document.getElementById('fp-store-sub').textContent,
        group: group && group.querySelector('.settings-group-hd').textContent, role: row.getAttribute('role'), calls: __ts.calls.map((c) => c[0]) };
    });
    assert(out.title === 'Storage' && out.sub === 'In step · 24 items · 176 KB', 'the row reads the status: ' + JSON.stringify(out));
    assert(out.group === 'About' && out.role === 'button', 'in Settings › About, a control: ' + JSON.stringify(out));
    assert(out.calls.indexOf('status') >= 0, 'the status came from the plugin');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
});

serial('the Storage sheet: counts from the status, Put back after a preview, the switch, Export a copy, the TestFlight test', async () => {
  let app = await boot({ native: true, shell: 'none', init: init({ status: lagged(), rows: ROWS, plan: PLAN, flag: FLAG }) });
  try {
    await ev(app, () => switchTab('settings'));
    await app.page.waitForFunction(() => /this iPhone lost/.test((document.getElementById('fp-store-sub') || {}).textContent || ''), null, { timeout: 3000 });
    assert(await ev(app, () => document.getElementById('fp-store-sub').textContent) === 'Kept 2 changes this iPhone lost · Put back', 'the row says what the copy kept');
    await ev(app, () => document.getElementById('fp-store-row').click());
    await app.page.waitForFunction(() => /Workouts/.test((document.getElementById('fpStoreBody') || {}).textContent || ''), null, { timeout: 3000 });
    const sheet = await ev(app, () => {
      const body = document.getElementById('fpStoreBody');
      const stat = (label) => { const el = [...body.querySelectorAll('div')].find((d) => d.firstElementChild && d.firstElementChild.firstChild && d.firstElementChild.firstChild.textContent === label); return el ? el.lastElementChild.textContent : null; };
      return { text: body.textContent, older: stat('Changes made without the copy'), lost: stat('Changes this iPhone lost'),
        unexplained: stat('Unexplained differences'), fallbacks: stat('Fallbacks'), timings: stat('Timings'), trips: stat('Breaker trips'),
        markers: stat('Crash markers'), putBacks: body.querySelectorAll('button[data-id]').length, a11y: [...body.querySelectorAll('.settings-row')].map((r) => r.getAttribute('role')),
        lastVisit: /Last visit/.test(body.textContent), limit: (__ts.calls.filter((c) => c[0] === 'conflicts')[0] || [])[1] };
    });
    assert(sheet.older === '1 time' && sheet.lost === '1 time · 2 items' && sheet.unexplained === '1', 'what the starts found: ' + JSON.stringify(sheet));
    assert(sheet.trips === '2' && sheet.markers === '1' && /save 0\.3 ms/.test(sheet.timings), 'breaker trips, crash markers and timings: ' + JSON.stringify(sheet));
    assert(/full 3, busy 1, error 0/.test(sheet.text), 'the native answers behind the fallbacks: ' + sheet.text);
    assert(/would repair: Workout in progress, Workouts/.test(sheet.text) && /This iPhone lost it, the copy kept it/.test(sheet.text), 'the last start and the kept values read in the owner\'s words');
    assert(sheet.putBacks === 1 && sheet.a11y.indexOf('switch') >= 0, 'a Put back per kept value, the switch is a switch: ' + JSON.stringify(sheet));
    assert(!sheet.lastVisit && /Not listed: 1 value of the app’s own bookkeeping \(visits, logs, caches\)/.test(sheet.text),
      'the app\'s own bookkeeping (Last visit) is left out of Put back, and said so: ' + sheet.text);
    assert(sheet.limit && sheet.limit.limit === 200, 'enough rows that bookkeeping never crowds out an older kept value: ' + JSON.stringify(sheet.limit));
    assert(!/Test: quit after next save/.test(sheet.text), 'no test row where the shell does not offer it');

    // Put back: a preview first, then the owner's yes stages it.
    await ev(app, () => document.querySelector('#fpStoreBody button[data-id="7"]').click());
    await app.page.waitForFunction(() => !!document.querySelector('.kt-close-sheet'), null, { timeout: 3000 });
    const ask = await ev(app, () => ({ title: document.querySelector('.kt-close-sheet-ttl').textContent, calls: __ts.calls.filter((c) => c[0] === 'putBack') }));
    assert(ask.title === 'Put back Workouts (+1 record)?' && ask.calls.length === 1 && ask.calls[0][1].preview === true && ask.calls[0][1].conflicts[0] === 7,
      'the preview, then the question: ' + JSON.stringify(ask));
    await ev(app, () => document.querySelector('.kt-close-sheet [id$="ok"]').click());
    await settle(app, 150);
    const staged = await ev(app, () => ({ calls: __ts.calls.filter((c) => c[0] === 'putBack'), sheet: !!document.getElementById('fpStoreOverlay'), toast: (document.getElementById('toast') || {}).textContent || '' }));
    assert(staged.calls.length === 2 && !staged.calls[1][1].preview && staged.calls[1][1].conflicts[0] === 7, 'staged on the yes: ' + JSON.stringify(staged.calls));
    assert(!staged.sheet && /Putting it back/.test(staged.toast), 'the sheet closes while the shell reloads: ' + JSON.stringify(staged));

    // Nothing to put back (it changed since): said, nothing staged.
    await ev(app, () => { __ts.plan = { items: [{ key: 'kt_sessions', outcome: 'changed since', origin: 'conflict:7' }], count: 0 }; openStorageSheet(); });
    await app.page.waitForFunction(() => !!document.querySelector('#fpStoreBody button[data-id="7"]'), null, { timeout: 3000 });
    await ev(app, () => document.querySelector('#fpStoreBody button[data-id="7"]').click());
    await settle(app, 150);
    const none = await ev(app, () => ({ ask: !!document.querySelector('.kt-close-sheet'), toast: (document.getElementById('toast') || {}).textContent || '', n: __ts.calls.filter((c) => c[0] === 'putBack').length }));
    assert(!none.ask && /changed since then/.test(none.toast) && none.n === 3, 'a value that changed since stays: ' + JSON.stringify(none));

    // The Native copy switch asks before it turns the copy off, then says when it takes effect.
    await ev(app, () => [...document.querySelectorAll('#fpStoreBody .settings-row')].find((r) => /Native copy/.test(r.textContent)).click());
    await app.page.waitForFunction(() => !!document.querySelector('.kt-close-sheet'), null, { timeout: 3000 });
    await ev(app, () => document.querySelector('.kt-close-sheet [id$="ok"]').click());
    await app.page.waitForFunction(() => __ts.calls.some((c) => c[0] === 'setSwitch'), null, { timeout: 3000 });
    await settle(app, 150);
    const sw = await ev(app, () => ({ call: __ts.calls.filter((c) => c[0] === 'setSwitch')[0], toast: (document.getElementById('toast') || {}).textContent || '',
      row: [...document.querySelectorAll('#fpStoreBody .settings-row')].find((r) => /Native copy/.test(r.textContent)).getAttribute('aria-checked') }));
    assert(sw.call[1].on === false && /off from the next start/.test(sw.toast) && sw.row === 'false', 'the switch: ' + JSON.stringify(sw));
    // A crash verdict offers the way back while the switch is on.
    await ev(app, () => { __ts.status.deviceSwitchOn = true; _fpStoreRefresh(true); });
    await app.page.waitForFunction(() => /Try the copy again/.test((document.getElementById('fpStoreBody') || {}).textContent || ''), null, { timeout: 3000 });
    await ev(app, () => [...document.querySelectorAll('#fpStoreBody .settings-row')].find((r) => /Try the copy again/.test(r.textContent)).click());
    await app.page.waitForFunction(() => __ts.calls.filter((c) => c[0] === 'setSwitch').length === 2, null, { timeout: 3000 });
    assert(await ev(app, () => __ts.calls.filter((c) => c[0] === 'setSwitch')[1][1].on === true), 'Try again turns it on (clearing the crash verdict)');

    // Export a copy.
    await ev(app, () => [...document.querySelectorAll('#fpStoreBody .settings-row')].find((r) => /Export a copy/.test(r.textContent)).click());
    await app.page.waitForFunction(() => __ts.calls.some((c) => c[0] === 'exportCopy'), null, { timeout: 3000 });
    await settle(app, 100);
    assert(/Native copy exported · 24 items/.test(await ev(app, () => (document.getElementById('toast') || {}).textContent || '')), 'the export is confirmed');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }

  // The switch turned while an earlier status is still out: that one was asked for before the change, so another is.
  app = await boot({ native: true, shell: 'none', init: init({ status: inStep(), flag: FLAG }) });
  try {
    await ev(app, () => { switchTab('settings'); openStorageSheet(); });
    await app.page.waitForFunction(() => _fpStore.st && !_fpStore.busy && _fpStore.rows, null, { timeout: 3000 });
    const out = await ev(app, async () => {
      const w = (ms) => new Promise((r) => setTimeout(r, ms)), P = Capacitor.Plugins.TrovoStore, was = P.status, before = JSON.parse(JSON.stringify(__ts.status));
      const sw = () => [...document.querySelectorAll('#fpStoreBody .settings-row')].find((r) => /^Native copy/.test(r.querySelector('.settings-row-title').textContent)).getAttribute('aria-checked');
      let give = null; P.status = () => { __ts.calls.push(['status']); return new Promise((r) => { give = () => r(before); }); };
      _fpStoreRefresh(true); P.status = was; __ts.calls.length = 0;
      toggleNativeCopy(); await w(20); document.querySelector('.kt-close-sheet [id$="ok"]').click(); await w(60);
      const held = [__ts.calls.map((c) => c[0]).join(), sw()]; give(); await w(60);
      return { held, after: [__ts.calls.map((c) => c[0]).join(), sw()] };
    });
    assert(JSON.stringify(out) === JSON.stringify({ held: ['setSwitch', 'false'], after: ['setSwitch,status', 'false'] }), 'the switch while a status is out: ' + JSON.stringify(out));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }

  // TestFlight: the shell offers the test (status.testKill and the method).
  const st = inStep(); st.testKill = true;
  st.testQuit = { armedAt: NOW - 120000, firedAt: NOW - 60000, key: 'kt_runner_draft', op: 'w', shell: '60', page: '20261010-3',
    after: { at: NOW - 30000, rule: 6, label: 'lag', wouldRepair: ['kt_runner_draft'], adopted: {} } };
  app = await boot({ native: true, shell: 'none', init: init({ status: st, flag: FLAG, testKill: true }) });
  try {
    await ev(app, () => { switchTab('settings'); openStorageSheet(); });
    await app.page.waitForFunction(() => /Test: quit after next save/.test((document.getElementById('fpStoreBody') || {}).textContent || ''), null, { timeout: 3000 });
    const text = await ev(app, () => document.getElementById('fpStoreBody').textContent);
    assert(/quit after saving Workout in progress · on reopening, this iPhone had lost the save; the copy kept it \(Put back above\)\./.test(text), 'the last test says what the reopening found: ' + text);
    await ev(app, () => [...document.querySelectorAll('#fpStoreBody .settings-row')].find((r) => /Test: quit after next save/.test(r.textContent)).click());
    await app.page.waitForFunction(() => !!document.querySelector('.kt-close-sheet'), null, { timeout: 3000 });
    const warn = await ev(app, () => document.querySelector('.kt-close-sheet-sub').textContent);
    assert(/may lose that save/.test(warn) && /before you resume or log anything/.test(warn) && /puts it back if not/.test(warn),
      'the test says the save may stay missing until it is put back, and to come here first: ' + warn);
    await ev(app, () => document.querySelector('.kt-close-sheet [id$="ok"]').click());
    await app.page.waitForFunction(() => __ts.calls.some((c) => c[0] === 'testKill'), null, { timeout: 3000 });
    const arm = await ev(app, () => __ts.calls.filter((c) => c[0] === 'testKill')[0][1]);
    assert(arm.arm === true && arm.keys.indexOf('kt_runner_draft') >= 0 && arm.keys.indexOf('kt_sessions') >= 0 && arm.keys.indexOf('kt_last_open') < 0,
      'armed for the training saves, never the app\'s bookkeeping: ' + JSON.stringify(arm));
    await app.page.waitForFunction(() => /Armed/.test((document.getElementById('fpStoreBody') || {}).textContent || ''), null, { timeout: 3000 });
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
});

serial('a value the copy held as none goes back as a removal: the row says Remove and the question says what is deleted', async () => {
  // Seen on the iOS 27 simulator: "kt_streak_days · older build · had no value" previewed as a plain "put back", the
  // question promised that nothing is removed, and the key was deleted.
  const rows = [
    { id: 12, at: NOW - 60000, key: 'kt_streak_days', why: 'older build', h: '-', hnew: '751:a:b', units: null },
    { id: 11, at: NOW - 60000, key: 'kt_bw', why: 'older build', h: '-', hnew: '40:c:d', units: null },
    { id: 10, at: NOW - 90000, key: 'kt_routine', why: 'older build', h: '900:e:f', hnew: '880:g:h', units: 900 },
  ];
  const removal = { items: [{ key: 'kt_streak_days', outcome: 'put back', origin: 'conflict:12', removes: true }], count: 1 };
  const app = await boot({ native: true, shell: 'none', init: init({ status: inStep(), rows, plan: removal, flag: FLAG }) });
  try {
    await ev(app, () => { switchTab('settings'); openStorageSheet(); });
    await app.page.waitForFunction(() => !!document.querySelector('#fpStoreBody button[data-id="12"]'), null, { timeout: 3000 });
    const btns = await ev(app, () => [10, 11, 12].map((id) => { const b = document.querySelector('#fpStoreBody button[data-id="' + id + '"]'); return b ? [b.textContent, b.getAttribute('aria-label')] : null; }));
    assert(btns[2] && btns[2][0] === 'Remove' && btns[2][1] === 'Remove Streak days (it had no value before)', 'a value held as none is a removal, said on its button: ' + JSON.stringify(btns));
    assert(btns[1] === null, 'a log held as none has nothing to put back, so no button: ' + JSON.stringify(btns));
    assert(btns[0] && btns[0][0] === 'Put back' && btns[0][1] === 'Put back Programme', 'a kept value is put back as before: ' + JSON.stringify(btns));

    // The question names the deletion and never says that nothing is removed.
    await ev(app, () => document.querySelector('#fpStoreBody button[data-id="12"]').click());
    await app.page.waitForFunction(() => !!document.querySelector('.kt-close-sheet'), null, { timeout: 3000 });
    const ask = await ev(app, () => ({ title: document.querySelector('.kt-close-sheet-ttl').textContent, body: document.querySelector('.kt-close-sheet-sub').textContent,
      ok: document.querySelector('.kt-close-sheet [id$="ok"]').textContent.trim() }));
    assert(ask.title === 'Remove Streak days?' && /deletes Streak days from this iPhone/.test(ask.body) && !/nothing is removed/i.test(ask.body),
      'the question says it deletes: ' + JSON.stringify(ask));
    assert(ask.ok === 'Remove', 'and its button says so: ' + JSON.stringify(ask));
    await ev(app, () => document.querySelector('.kt-close-sheet [id$="ok"]').click());
    await app.page.waitForFunction(() => __ts.calls.filter((c) => c[0] === 'putBack').length === 2, null, { timeout: 3000 });
    const staged = await ev(app, () => __ts.calls.filter((c) => c[0] === 'putBack')[1][1]);
    assert(!staged.preview && JSON.stringify(staged.conflicts) === '[12]', 'staged on the yes: ' + JSON.stringify(staged));

    // A kept value that goes back replaces nothing for good: that question still says nothing is removed.
    await ev(app, () => { __ts.plan = { items: [{ key: 'kt_routine', outcome: 'put back', origin: 'conflict:10' }], count: 1 }; openStorageSheet(); });
    await app.page.waitForFunction(() => !!document.querySelector('#fpStoreBody button[data-id="10"]'), null, { timeout: 3000 });
    await ev(app, () => document.querySelector('#fpStoreBody button[data-id="10"]').click());
    await app.page.waitForFunction(() => !!document.querySelector('.kt-close-sheet'), null, { timeout: 3000 });
    const ask2 = await ev(app, () => ({ title: document.querySelector('.kt-close-sheet-ttl').textContent, body: document.querySelector('.kt-close-sheet-sub').textContent }));
    assert(ask2.title === 'Put back Programme?' && /Nothing is removed/.test(ask2.body) && /can be put back too/.test(ask2.body) && !/deletes/.test(ask2.body),
      'a plain Put back: ' + JSON.stringify(ask2));

    // A log names the records it brings back (a workout deleted on purpose is seen coming back), and how to undo it.
    await ev(app, () => {
      const t = todayISO();
      __ts.plan = { items: [
        { key: 'kt_runs', outcome: 'put back', added: 1, origin: 'conflict:10', records: [t + ' easy'] },
        { key: 'kt_sessions', outcome: 'put back', added: 4, origin: 'conflict:10', records: [t + ' Back + Biceps', t + ' Push', t + ' Legs', t + ' Arms'] }], count: 2 };
      document.querySelector('.kt-close-sheet [id$="cancel"], .kt-close-sheet button:not([id$="ok"])').click();
      openStorageSheet();
    });
    await app.page.waitForFunction(() => !document.querySelector('.kt-close-sheet') && !!document.querySelector('#fpStoreBody button[data-id="10"]'), null, { timeout: 3000 });
    await ev(app, () => document.querySelector('#fpStoreBody button[data-id="10"]').click());
    await app.page.waitForFunction(() => !!document.querySelector('.kt-close-sheet'), null, { timeout: 3000 });
    const ask3 = await ev(app, () => document.querySelector('.kt-close-sheet-sub').textContent);
    assert(/: Runs \(\+1 record: [A-Z][a-z]{2} \d{1,2} Easy run\), Workouts \(\+4 records: [A-Z][a-z]{2} \d{1,2} Back \+ Biceps, [A-Z][a-z]{2} \d{1,2} Push, [A-Z][a-z]{2} \d{1,2} Legs and 1 more\)\./.test(ask3)
      && /To undo that, delete those records/.test(ask3), 'the records that come back are named: ' + ask3);
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
});

serial('everything a start lost goes back in one Put back, and the row says Put back until each of it is back', async () => {
  // A finish WebKit lost (rule 6, four keys), then a Put back of the workout alone: the next start is in step, but the
  // working weights, the records and the draft's removal are still the copy's to put back (store.losses).
  const partial = inStep();
  partial.store.conflicts = 9;
  partial.store.losses = [{ boot: 4, at: NOW - 60000, why: 'lag', ids: [21, 22, 23, 24], items: [
    { key: 'kt_prs', outcome: 'put back', origin: 'conflict:21' },
    { key: 'kt_runner_draft', outcome: 'put back', origin: 'conflict:22', removes: true },
    { key: 'kt_weights', outcome: 'put back', origin: 'conflict:24' }] }];
  const rows = [
    { id: 25, at: NOW - 30000, key: 'kt_sessions', why: 'putback', h: '9:a:b', hnew: '12:c:d', units: 4000, boot: 5 },
    { id: 24, at: NOW - 60000, key: 'kt_weights', why: 'lag', h: '30:e:f', hnew: '28:g:h', units: 30, boot: 4 },
    { id: 23, at: NOW - 60000, key: 'kt_sessions', why: 'lag', h: '12:c:d', hnew: '9:a:b', units: 4200, boot: 4 },
    { id: 22, at: NOW - 60000, key: 'kt_runner_draft', why: 'lag', h: '-', hnew: '800:i:j', units: null, boot: 4 },
    { id: 21, at: NOW - 60000, key: 'kt_prs', why: 'lag', h: '20:k:l', hnew: '18:m:n', units: 20, boot: 4 },
  ];
  const plan = { items: [
    { key: 'kt_prs', outcome: 'put back', origin: 'conflict:21' },
    { key: 'kt_runner_draft', outcome: 'put back', origin: 'conflict:22', removes: true },
    { key: 'kt_sessions', outcome: 'nothing to add', added: 0, origin: 'conflict:23' },
    { key: 'kt_weights', outcome: 'put back', origin: 'conflict:24' }], count: 3 };
  const app = await boot({ native: true, shell: 'none', init: init({ status: partial, rows, plan, flag: FLAG }) });
  try {
    await ev(app, () => switchTab('settings'));
    await app.page.waitForFunction(() => /Put back/.test((document.getElementById('fp-store-sub') || {}).textContent || ''), null, { timeout: 3000 });
    assert(await ev(app, () => document.getElementById('fp-store-sub').textContent) === 'Kept 3 changes this iPhone lost · Put back',
      'an in-step start whose loss is still open keeps the row on Put back');
    await ev(app, () => openStorageSheet());
    await app.page.waitForFunction(() => !!document.querySelector('#fpStoreBody button[data-boot="4"]'), null, { timeout: 3000 });
    const group = await ev(app, () => {
      const b = document.querySelector('#fpStoreBody button[data-boot="4"]'), row = b.parentElement;
      return { text: row.textContent, label: b.getAttribute('aria-label'), n: document.querySelectorAll('#fpStoreBody button[data-boot]').length,
        first: document.querySelector('#fpStoreBody button[data-boot], #fpStoreBody button[data-id]') === b };
    });
    assert(group.n === 1 && group.label === 'Put back everything this start lost (3)', 'one Put back for the start: ' + JSON.stringify(group));
    assert(/Everything this start lost/.test(group.text) && /Records, Workout in progress, Working weights/.test(group.text), 'it names what that start lost: ' + group.text);
    assert(group.first, 'above the single kept values');
    // One preview and one staged call carry every id that start gave up.
    await ev(app, () => document.querySelector('#fpStoreBody button[data-boot="4"]').click());
    await app.page.waitForFunction(() => !!document.querySelector('.kt-close-sheet'), null, { timeout: 3000 });
    const ask = await ev(app, () => ({ title: document.querySelector('.kt-close-sheet-ttl').textContent, body: document.querySelector('.kt-close-sheet-sub').textContent }));
    assert(ask.title === 'Put back everything this start lost?', 'the question: ' + JSON.stringify(ask));
    assert(/writes the kept copy back: Records, Working weights\./.test(ask.body) && /It deletes Workout in progress from this iPhone/.test(ask.body) && !/nothing is removed/i.test(ask.body),
      'it says what goes back and what is deleted: ' + ask.body);
    await ev(app, () => document.querySelector('.kt-close-sheet [id$="ok"]').click());
    await app.page.waitForFunction(() => __ts.calls.filter((c) => c[0] === 'putBack').length === 2, null, { timeout: 3000 });
    const calls = await ev(app, () => __ts.calls.filter((c) => c[0] === 'putBack').map((c) => c[1]));
    assert(calls[0].preview === true && JSON.stringify(calls[0].conflicts) === '[21,22,23,24]' && !calls[1].preview && JSON.stringify(calls[1].conflicts) === '[21,22,23,24]',
      'one intent for the whole start: ' + JSON.stringify(calls));

    // Every key back (or changed since): the loss is gone and the row is in step again, whatever the last start was.
    const done = inStep(); done.store.losses = []; done.store.inStep = false;
    done.store.lastHello = { at: NOW, boot: 6, rule: 6, label: 'lag', adopted: { lag: ['kt_weights'] }, wouldRepair: ['kt_weights'] };
    // Two starts that lost: one Put back each, the row counts what is still missing once per key.
    const two = inStep();
    two.store.losses = [
      { boot: 9, at: NOW - 1000, why: 'lag', ids: [40, 41], items: [{ key: 'kt_sessions', outcome: 'put back', added: 1, origin: 'conflict:40' }, { key: 'kt_weights', outcome: 'put back', origin: 'conflict:41' }] },
      { boot: 7, at: NOW - 86400000, why: 'lag', ids: [30], items: [{ key: 'kt_sessions', outcome: 'put back', added: 2, origin: 'conflict:30' }] }];
    // A wipe's follow-up while its snapshot is offered: the offer is the one Put back.
    const wiped = inStep();
    wiped.store.wipeOffer = { at: NOW - 3600000, snap: '2026-10-11-130750-wiped.json', keys: 73, seq: 10 };
    wiped.store.losses = [{ boot: 3, at: NOW - 3000000, why: 'wiped', ids: [5, 6], items: [{ key: 'kt_routine', outcome: 'put back', origin: 'conflict:5' }] }];
    // A loss of the app's own bookkeeping alone (a watch log line) is no news for the owner.
    const books = inStep();
    books.store.losses = [{ boot: 8, at: NOW - 5000, why: 'lag', ids: [50], items: [{ key: 'kt_wch_log', outcome: 'put back', origin: 'conflict:50' }] }];
    const lines = await ev(app, (all) => all.map((st) => _fpStoreLine(st)), [done, two, wiped, books]);
    assert(lines[0] === 'In step · 24 items · 176 KB', 'a loss put back in full: ' + lines[0]);
    assert(lines[1] === 'Kept 2 changes this iPhone lost · Put back', 'two starts, two keys still missing: ' + lines[1]);
    assert(lines[2] === 'In step · the copy kept what a wipe took · Put back', 'what a wipe took: ' + lines[2]);
    assert(lines[3] === 'In step · 24 items · 176 KB', 'bookkeeping alone: ' + lines[3]);
    await ev(app, (st) => { __ts.status = st; __ts.rows = []; openStorageSheet(); }, two);
    await app.page.waitForFunction(() => document.querySelectorAll('#fpStoreBody button[data-boot]').length === 2, null, { timeout: 3000 });
    const labels = await ev(app, () => [...document.querySelectorAll('#fpStoreBody button[data-boot]')].map((b) => b.dataset.boot + ' ' + b.getAttribute('aria-label')));
    assert(JSON.stringify(labels) === '["9 Put back everything this start lost (2)","7 Put back everything this start lost (1)"]', 'newest start first: ' + JSON.stringify(labels));
    await ev(app, (st) => { __ts.status = st; openStorageSheet(); }, wiped);
    await app.page.waitForFunction(() => /Everything the copy kept/.test((document.getElementById('fpStoreBody') || {}).textContent || ''), null, { timeout: 3000 });
    assert(await ev(app, () => document.querySelectorAll('#fpStoreBody button[data-boot]').length) === 0, 'the wipe\'s offer stands for its follow-up');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
});

serial('the row says how the copy stands now: a wipe this start, an offer waiting, changes made without it, off', async () => {
  const wipe = { at: NOW - 3600000, snap: '2026-10-11-130750-wiped.json', keys: 73, seq: 10 };
  // Rule 3 this start: the copy kept its set and stays off for the document.
  const wipedNow = inStep();
  wipedNow.facade = 'off'; wipedNow.why = 'store: wiped'; wipedNow.document.attached = false;
  wipedNow.store.inStep = false; wipedNow.store.wipeOffer = wipe;
  wipedNow.store.lastHello = { at: NOW, boot: 3, rule: 3, label: 'wiped', adopted: {}, wouldRepair: [] };
  // Later starts are in step; the offer waits in the sheet's Put back list.
  const offerWaits = inStep(); offerWaits.store.wipeOffer = wipe;
  // A start after an older build, or after a launch with the copy switched off.
  const without = inStep(); without.store.inStep = false;
  without.store.lastHello = { at: NOW, boot: 3, rule: 4, label: 'older build', adopted: { 'older build': ['kt_bw', 'kt_last_open'] }, wouldRepair: [] };
  // The same start when all it found was the app's own bookkeeping (the visit's stamp, a log): no news for the owner.
  const booksOnly = JSON.parse(JSON.stringify(without)); booksOnly.store.lastHello.adopted = { 'older build': ['kt_coach_card_2026-10-01', 'kt_last_open'], wiped: [] };
  const booksTwo = JSON.parse(JSON.stringify(without)); booksTwo.store.lastHello.adopted = { 'older build': ['kt_last_open'], other: ['kt_theme'] };
  const switchedOff = inStep(); switchedOff.facade = 'off'; switchedOff.why = 'Storage\'s Native copy switch is off'; switchedOff.deviceSwitchOn = false;
  const closed = inStep(); delete closed.store; closed.facade = 'off'; closed.storeClosedWhy = 'crash marker: the app closed during a native copy save';
  const unreadable = inStep(); unreadable.store = { state: 'unreadable', why: 'file is not a database', counts: { counts: {} } };
  // Wiped at an earlier start (the store's last record still says rule 3), then switched off: the switch is the news.
  const offAfterWipe = JSON.parse(JSON.stringify(switchedOff)); offAfterWipe.store.wipeOffer = wipe;
  offAfterWipe.store.lastHello = { at: NOW - 86400000, boot: 2, rule: 3, label: 'wiped', adopted: {}, wouldRepair: [] };
  const app = await boot({ native: true, shell: 'none', init: init({ status: offerWaits, flag: FLAG }) });
  try {
    const lines = await ev(app, (all) => all.map((st) => _fpStoreLine(st)), [wipedNow, offerWaits, without, switchedOff, closed, unreadable, offAfterWipe, booksOnly, booksTwo]);
    assert(lines[0] === 'This iPhone’s data was wiped · the copy kept 73 items', 'the wiped start: ' + lines[0]);
    assert(lines[1] === 'In step · 24 items · 176 KB', 'an offer waiting does not take the row over: ' + lines[1]);
    assert(lines[2] === 'In step · caught up with changes made without it · 24 items · 176 KB', 'rule 4: ' + lines[2]);
    assert(lines[7] === 'In step · 24 items · 176 KB', 'rule 4, its own bookkeeping alone: ' + lines[7]);
    assert(lines[8] === lines[2], 'rule 4, one of the owner\'s among them: ' + lines[8]);
    assert(lines[3] === 'Off · switched off on this iPhone', 'the switch: ' + lines[3]);
    assert(lines[4] === 'Off this launch · paused after the app closed during a save', 'a crash verdict: ' + lines[4]);
    assert(/^Off · the copy can’t be read/.test(lines[5]), 'an unreadable store: ' + lines[5]);
    assert(lines[6] === 'Off · switched off on this iPhone', 'an earlier wipe does not hide that the copy is off: ' + lines[6]);
    // The waiting offer: Put back of everything the copy kept, after a preview.
    await ev(app, () => { __ts.plan = { items: [{ key: 'kt_routine', outcome: 'put back', origin: 'snap:x' }, { key: 'kt_sessions', outcome: 'put back', added: 3, origin: 'snap:x' }], count: 2 }; switchTab('settings'); openStorageSheet(); });
    await app.page.waitForFunction(() => /Everything the copy kept/.test((document.getElementById('fpStoreBody') || {}).textContent || ''), null, { timeout: 3000 });
    await ev(app, () => [...document.querySelectorAll('#fpStoreBody button')].find((b) => b.getAttribute('onclick') === '_fpStorePutBackWipe()').click());
    await app.page.waitForFunction(() => !!document.querySelector('.kt-close-sheet'), null, { timeout: 3000 });
    const ask = await ev(app, () => ({ title: document.querySelector('.kt-close-sheet-ttl').textContent, body: document.querySelector('.kt-close-sheet-sub').textContent }));
    assert(ask.title === 'Put back everything the copy kept?' && /Programme, Workouts \(\+3 records\)/.test(ask.body), 'the question names what goes back: ' + JSON.stringify(ask));
    await ev(app, () => document.querySelector('.kt-close-sheet [id$="ok"]').click());
    await app.page.waitForFunction(() => __ts.calls.filter((c) => c[0] === 'putBack').length === 2, null, { timeout: 3000 });
    const calls = await ev(app, () => __ts.calls.filter((c) => c[0] === 'putBack').map((c) => c[1]));
    assert(calls[0].wipe === true && calls[0].preview === true && calls[1].wipe === true && !calls[1].preview, 'preview, then the staged Put back of the wipe: ' + JSON.stringify(calls));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
});

serial('the OTA confirm is sent when the first render is the coach route, once', async () => {
  const app = await boot({ native: true, shell: 'none', seed: { kt_ota_attempt: '20200101-1' }, init: init({ ota: true, coachFirst: true }) });
  try {
    await settle(app, 400);
    const out = await ev(app, () => ({ route: _lastRenderedRoute, tab: currentTab, events: __ts.events, confirmed: _otaConfirmed,
      attempt: localStorage.getItem('kt_ota_attempt') }));
    assert(out.tab === 'coach' && /^coach/.test(out.route), 'the first render was the coach route: ' + JSON.stringify(out));
    const confirms = out.events.filter((e) => e[0] === 'confirm');
    assert(confirms.length === 1 && confirms[0][1] === 'function', 'one confirm, sent at the end of boot: ' + JSON.stringify(out.events));
    assert(out.confirmed === true && out.attempt === null, 'the old shells\' breaker key goes too: ' + JSON.stringify(out));
    // A later paint off the coach route sends nothing more.
    await ev(app, () => switchTab('log'));
    await settle(app, 100);
    assert(await ev(app, () => __ts.events.filter((e) => e[0] === 'confirm').length) === 1, 'still one confirm');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
});

serial('the first paint confirms as before; bootDone reaches TrovoShell at the end of boot only with the flag', async () => {
  // No flag (every shell before 60): the confirm from the first paint, before the end of boot, and no bootDone.
  let app = await boot({ native: true, shell: 'none', init: init({ ota: true, shellPlugin: true }) });
  try {
    await settle(app, 300);
    const ev1 = await ev(app, () => __ts.events);
    assert(ev1.length === 1 && ev1[0][0] === 'confirm' && ev1[0][1] === 'undefined', 'one confirm from the first paint, nothing else: ' + JSON.stringify(ev1));
  } finally { await app.close(); }
  // The flag: the same confirm, and bootDone with the page's build once boot is over.
  app = await boot({ native: true, shell: 'none', init: init({ ota: true, shellPlugin: true, flag: FLAG }) });
  try {
    await settle(app, 300);
    const out = await ev(app, () => ({ events: __ts.events, build: APP_BUILD }));
    const confirms = out.events.filter((e) => e[0] === 'confirm'), dones = out.events.filter((e) => e[0] === 'bootDone');
    assert(confirms.length === 1 && confirms[0][1] === 'undefined', 'the confirm still comes from the first paint: ' + JSON.stringify(out.events));
    assert(dones.length === 1 && dones[0][1] === 'function' && dones[0][2].page === out.build, 'bootDone {page} once, at the end of boot: ' + JSON.stringify(out.events));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
});

serial('the tools\' launch arguments come in the flag: dev.nav once per launch, dev.theme painted and never saved', async () => {
  let app = await boot({ native: true, shell: 'none', init: init({ flag: Object.assign({}, FLAG, { dev: { nav: 'settings', theme: 'dark' } }), icon: true }) });
  try {
    await app.page.waitForFunction(() => currentTab === 'settings', null, { timeout: 3000 });
    const out = await ev(app, () => ({ room: document.documentElement.getAttribute('data-room'), theme: currentTheme, saved: localStorage.getItem('kt_theme'),
      nav: localStorage.getItem('kt_dev_nav') }));
    assert(out.room === 'dark' && out.theme === 'dark' && out.saved === null && out.nav === null, 'the room for this launch, nothing written: ' + JSON.stringify(out));
    await settle(app, 2700);
    assert(await ev(app, () => __ts.events.filter((e) => e[0] === 'icon').length) === 0, 'the Home Screen icon is left alone under a dev room');
    // The same launch reloads the page (Put back, a WebContent restart): the room again, the route not again.
    await app.reload();
    await settle(app, 400);
    const again = await ev(app, () => ({ tab: currentTab, room: document.documentElement.getAttribute('data-room') }));
    assert(again.tab === 'log' && again.room === 'dark', 'once per launch: ' + JSON.stringify(again));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
  // settings/storage-sheet opens the Storage sheet (test-native.sh shoots it).
  app = await boot({ native: true, shell: 'none', init: init({ status: inStep(), flag: Object.assign({}, FLAG, { dev: { nav: 'settings/storage-sheet' } }) }) });
  try {
    await app.page.waitForFunction(() => /In step/.test((document.getElementById('fpStoreHead') || {}).textContent || ''), null, { timeout: 3000 });
    assert(await ev(app, () => currentTab) === 'settings', 'the route lands in Settings with the sheet open');
  } finally { await app.close(); }
  // Without the flag, kt_dev_nav still routes (and is taken).
  app = await boot({ seed: { kt_dev_nav: 'progress' } });
  try {
    await app.page.waitForFunction(() => currentTab === 'progress', null, { timeout: 3000 });
    assert(await ev(app, () => localStorage.getItem('kt_dev_nav')) === null, 'kt_dev_nav is consumed');
  } finally { await app.close(); }
});

// A Debug shell's test tools point the coach's calls at a stand-in for the Messages API on this device's loopback
// (-fpApiBase, in the flag as dev.api: test-native.sh drives a real coach turn with no key and no network). Only an
// http(s) origin on the loopback is taken; anything else, no dev.api, no flag (the browser, the PWA, every shell before
// 60) is Anthropic's, so the key never goes anywhere else.
serial('a test launch points the coach at a stand-in for the Messages API (dev.api, the loopback only); nothing else does', async () => {
  const STUB = 'http://127.0.0.1:47999', ANTHROPIC = 'https://api.anthropic.com/v1/messages';
  const calls = async (app) => ev(app, async () => {
    const seen = [];
    window.fetch = async (url) => {
      seen.push(String(url));
      return new Response(JSON.stringify({ id: 'msg', type: 'message', role: 'assistant', model: 'claude-sonnet-5-5',
        content: [{ type: 'text', text: 'Stand-in reply.' }], stop_reason: 'end_turn', usage: { input_tokens: 1, output_tokens: 1 } }),
        { status: 200, headers: { 'content-type': 'application/json' } });
    };
    const r = coachSend('Is anyone there?');
    if (r.ok) await r.done;
    _pingApiKey('sk-test');   // Settings' key check
    await new Promise((res) => setTimeout(res, 60));
    const last = coachMessages[coachMessages.length - 1];
    return { seen, reply: last && last.role === 'assistant' ? last.content : null };
  });
  const cases = [
    ['the loopback', { api: STUB }, STUB + '/v1/messages'],
    ['localhost over https', { api: 'https://localhost:8443' }, 'https://localhost:8443/v1/messages'],
    ['another host', { api: 'https://example.com' }, ANTHROPIC],
    ['a host that only starts like the loopback', { api: 'http://127.0.0.1.example.com' }, ANTHROPIC],
    ['a path after the origin', { api: STUB + '/v1' }, ANTHROPIC],
    ['another scheme', { api: 'ftp://127.0.0.1:21' }, ANTHROPIC],
    ['no dev.api', { theme: 'heavyweight' }, ANTHROPIC],
  ];
  for (const [what, dev, want] of cases) {
    const app = await boot({ native: true, shell: 'none', seed: { kt_apikey: 'sk-test', kt_coach_msgs: '[]' }, init: init({ flag: Object.assign({}, FLAG, { dev }) }) });
    try {
      const out = await calls(app);
      assert(out.seen.length === 2 && out.seen.every((u) => u === want), what + ': the chat turn and the key check go to ' + want + ': ' + JSON.stringify(out.seen));
      assert(out.reply === 'Stand-in reply.', what + ': the turn reads the answer: ' + JSON.stringify(out.reply));
    } finally { await app.close(); }
  }
  // the browser, the PWA and every shell before 60: no flag, Anthropic's
  const app = await boot({ seed: { kt_apikey: 'sk-test', kt_coach_msgs: '[]' } });
  try {
    const out = await calls(app);
    assert(out.seen.length === 2 && out.seen.every((u) => u === ANTHROPIC), 'no flag: ' + JSON.stringify(out.seen));
  } finally { await app.close(); }
});

serial('the privacy copy is true with or without a native copy', async () => {
  const app = await boot();
  try {
    const text = await ev(app, () => { openPrivacy(); return document.getElementById('pp-view').textContent; });
    assert(/second, native copy of the same data beside it/.test(text) && /If you back up the iPhone itself, the app's data is part of that backup/.test(text), 'the native copy is described');
    assert(/Uninstalling the app deletes everything it kept on the phone, the native copy and the backup files under On My iPhone included/.test(text), 'uninstalling deletes both copies');
    assert(!/lives in localStorage on your phone\. We do not/.test(text), 'the old single-copy sentence is gone');
  } finally { await app.close(); }
});

// Under build 61's binary the native copy's row and sheet are named Native copy (Settings > Data keeps its own Storage
// row: the owner's answer to q-5, 12 Nov), and the sheet is a dialog a screen reader moves into, its title focused
// once painted (web 20261115-3); under build 60's binary both stay Storage and the sheet is as it was.
serial('under build 61\'s binary the row and its sheet are Native copy, a dialog that takes focus; under build 60\'s both stay Storage, as they were', async () => {
  const FLAG61 = { v: 1, min: 1, shell: '61', screens: [], binary: ['coach', 'coachHome', 'tabs'] };
  for (const [flag, name] of [[FLAG61, 'Native copy'], [FLAG, 'Storage']]) {
    const b61 = flag === FLAG61, tag = (b61 ? '61' : '60') + ': ';
    const app = await boot({ native: true, shell: 'none', init: init({ status: inStep(), flag }) });
    try {
      await ev(app, () => switchTab('settings'));
      await app.page.waitForFunction(() => /In step/.test((document.getElementById('fp-store-sub') || {}).textContent || ''), null, { timeout: 3000 });
      const out = await ev(app, () => {
        const title = document.querySelector('#fp-store-row .settings-row-title').textContent;
        openStorageSheet();
        const sheet = document.querySelector('#fpStoreOverlay .kt-sheet');
        return { title, sheetTitle: document.getElementById('fpStoreTitle').textContent, role: sheet.getAttribute('role'), modal: sheet.getAttribute('aria-modal'),
          by: sheet.getAttribute('aria-labelledby'), focus: document.activeElement ? document.activeElement.id : null };
      });
      assert(out.title === name && out.sheetTitle === name, tag + 'the row and the sheet are named ' + name + ': ' + JSON.stringify(out));
      if (b61) assert(out.role === 'dialog' && out.modal === 'true' && out.by === 'fpStoreTitle' && out.focus === 'fpStoreTitle', tag + 'a dialog named by its title, the title focused: ' + JSON.stringify(out));
      else assert(out.role === null && out.modal === null && out.by === null && out.focus !== 'fpStoreTitle', tag + 'the sheet as it was: ' + JSON.stringify(out));
      assert(app.errors.length === 0, tag + 'no page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
});
