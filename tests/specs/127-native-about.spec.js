// fp-spec: self-shelled
// 127: Settings > About under build 61's binary (plan task P10; contract 10.5, 3.5, 3.10, D39, D43, T-G9, T-G10).
// - Build 60's binary (inert, coach): no Native tab bar row; the chat's row, its sheet, Try again (coach alone) and the
//   switch's toast are byte for byte the page's before the tabs half (BASE_PAGE(), 91708ae) under the same status, and
//   neither #fp-chat-switch, #fp-chat-retry nor #fp-policy-check exists; BACKUP_KEYS, RAW_STRING_KEYS and
//   _FP_KEY_NAMES equal that page's but for the keys the case names (the tab bar's switch is the shell's: no kt_* key).
// - A 61 binary, states through window.__fpShellStatus: every Native tab bar line and pill (the OS, this iPhone's
//   switch by switches or off, the policy file, a crash, the breaker's two trips, the page build by off or by
//   fellBack's page and refused, the other fellBack words and needs root as "Back from the next launch"); the Native
//   Coach's lines for crash, policy, the breaker, page and needs (read through the piece needed); "Off: needs iOS 26
//   or later" offers no switch and no Try again, and its switch sends nothing; "Check the switches now" repaints both
//   rows and the open sheet from status {refresh: true}'s answer and says when and how the switches were last checked.
// - The real flows: the tab root's "On" twice (the bar, the Coach tab), 60's overlay under coach61, this iPhone's
//   Native Coach switch, a broken coachHome model, the chat's present refused (under the native Coach tab, where
//   coachHome stays negotiated, and as 60's overlay), the page's own way out ("the tab bar went away", the status read
//   again at once although its cache was fresh), "Starting..." before hello answers.
// - The stable ids, each once where contract 10.5 puts it; the tab bar's switch (one setSwitch from a click on
//   #fp-tabs-switch; the shell's fallback takes the page out of tabs mode; on again reads "Back from the next launch";
//   offered under coach61 too, where the policy file still holds); Try again (#fp-tabs-retry resets tabs,
//   #fp-chat-retry resets coachHome then coach); both 61 sheets list the shell-wide counters with "Tab changes outside
//   the funnel"; the tab bar's sheet pads as the chat's does in both modes; dev.nav settings/tabs-sheet opens it under
//   61 and nothing under 60; a 60 TrovoShell under a 61 flag (no setSwitch) shows no tab bar row.
// - P14 fix-1 (delta 17.1, H11's counters.leftAny): both 61 sheets list "Left its window in any state" right after
//   "Left its window while open", reading counters.leftAny (a value apart from leftWindow's, so a row reading the
//   wrong field fails; a status without the field reads 0 while its other counters, none of them 0, read their own,
//   so no fallback to another counter passes); the mock's own status carries leftAny as FPCore writes it; build 60's
//   sheet (inert, coach) keeps its own four rows, none for leftAny even when a status carries it.
// - Build 65's Native Settings (row, sheet, states): the row only under a binary with the piece, after the Native tab
//   bar's; every state's line, pill and note, with the switch and Try again where the state has them; the real ways it
//   goes (this iPhone's switch both ways at once, with its sheet open too; a refused present, a broken model, the tab
//   bar gone, FP_SETTINGS false, no hello); Try again resets settings alone; no other sheet or row changes for it.
// - Build 66's Native Progress: the same row and sheet with its own name, right after Native Settings', and its row and
//   page in native Settings.
// Every boot names its shell (the mark above): FP_SHELL_INERT runs skip this spec.
const { boot, assert, run, CANONICAL_61, SHELL_METHODS, BASE_PAGE } = require('../lib/harness');

// One case at a time: each starts its own browser.
let _chain = Promise.resolve();
function serial(name, fn) {
  const prev = _chain;
  let done;
  _chain = new Promise((r) => { done = r; });
  run(name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const ev = (app, fn, arg) => app.page.evaluate(fn, arg);
const J = (x) => JSON.stringify(x);

// In the page, before its scripts: waits, text, the rows as they read, and a repaint of Settings from a status (the
// rows read it again through their own refresh: stale at once, then painted).
const HELP = `(() => {
  window.__w = (ms) => new Promise((r) => setTimeout(r, ms));
  window.__until = async (f, ms) => { const t0 = performance.now(); while (!f() && performance.now() - t0 < (ms || 5000)) await __w(16); return f(); };
  window.__txt = (sel) => { const el = typeof sel === 'string' ? document.querySelector(sel) : sel; return el ? el.innerText.replace(/\\s+/g, ' ').trim() : null; };
  window.__rows = () => ({ tabs: [__txt('#fp-tabs-sub'), __txt('#fp-tabs-pill')], coach: [__txt('#fp-chat-sub'), __txt('#fp-chat-pill')] });
  window.__again = async (st) => {
    if (st !== undefined) window.__fpShellStatus = st;
    const n = __fpShell.of('status').length;
    _fpChat.at = 0;
    if (currentTab !== 'settings') switchTab('settings'); else render();
    await __until(() => __fpShell.of('status').length > n && !_fpChat.busy);
    await __w(0);
  };
  window.__toast = () => { const t = document.getElementById('toast'); return t ? t.textContent : null; };
})();`;
const pageBoot = (shell, extra) => {
  const o = Object.assign({ native: true, shell }, extra || {});
  o.init = HELP + (o.init || '');
  return boot(o);
};
// Hello answered and the boot's own renders done.
const ready = (app) => app.page.waitForFunction(() => window._fp && _fp.hello, null, { timeout: 15000 }).then(() => app.page.waitForTimeout(80));

// Statuses as FPCore's ScreenStatus writes them (ShellStatus.swift): a piece, the counters, a 61 status.
const AT = Date.now() - 60000;
const count = (launch, total, last) => ({ launch, total, last: last || null });
const COUNTERS = { since: AT - 86400000, leftWindow: count(0, 0), hidden: count(0, 0), trips: count(0, 1, AT),
  markers: Object.assign(count(0, 1, AT), { found: [] }), strays: count(1, 3, AT), leftAny: count(0, 0) };
const piece = (o) => Object.assign({ on: true, live: false, off: null, trip: null, why: null, at: null, canReset: false }, o || {});
const OFF = (off, o) => piece(Object.assign({ on: false, off }, o || {}));
const ST61 = (o) => Object.assign({ v: 1, shell: '61', page: '20261012-2', verdicts: [], root: 'classic', fellBack: null,
  switches: { tabs: true }, policy: { at: null, result: null }, counters: COUNTERS,
  screens: { coach: piece(), coachHome: OFF('needs', { needs: ['tabs'] }), tabs: OFF('needs', { needs: ['root'] }) } }, o || {});
const withPieces = (o, screens) => { const s = ST61(o); Object.assign(s.screens, screens); return s; };
const FELL = (why) => ({ root: 'tabs', fellBack: { why, at: AT } });

// ── Build 60's binary ────────────────────────────────────────────────────────────────────────────────────────────
// Spec 118's C5 crash status, with a trip and the counters it lists.
const CRASH60 = { v: 1, shell: '60', page: 'P1', verdicts: [{ piece: 'coach', shell: '60', page: 'P1', why: 'crash marker', at: AT }],
  screens: { coach: { on: false, live: false, off: 'crash', trip: null, why: 'crash marker', at: AT, canReset: true } },
  counters: { since: AT - 86400000, leftWindow: count(0, 0), hidden: count(0, 2, AT), trips: count(0, 1, AT), markers: Object.assign(count(1, 1, AT), { found: ['presenting coach@P1 shell 60'] }) } };
// The About row and sheet under build 60's flag, the same steps on either page: the row, the sheet, Try again, the
// switch's toasts, and the key lists.
async function ABOUT60() {
  const r = {};
  await __again();
  r.row = document.getElementById('fp-chat-row').outerHTML;
  r.tabsRow = !!document.getElementById('fp-tabs-row');
  openNativeChatSheet();
  await __until(() => !_fpChat.busy && /SAFETY/.test(__txt('#fpChatBody') || '') && !/Reading the counters/.test(__txt('#fpChatBody')));
  await __w(0);
  r.sheet = document.getElementById('fpChatOverlay').outerHTML;
  r.ids61 = ['fp-chat-switch', 'fp-chat-retry', 'fp-policy-check', 'fp-tabs-row', 'fpTabsOverlay'].filter((id) => document.getElementById(id));
  const retry = [...document.querySelectorAll('#fpChatBody .settings-row')].find((x) => /Try the native chat again/.test(x.textContent));
  r.retry = !!retry;
  const n = __fpShell.of('reset').length;
  if (retry) retry.click();
  await __until(() => __fpShell.of('reset').length > n && /back from the next launch/.test(__toast() || ''));
  await __w(0);
  r.reset = __fpShell.of('reset');
  r.retryToast = __toast();
  r.rowAfter = document.getElementById('fp-chat-row').outerHTML;
  r.sheetAfter = document.getElementById('fpChatOverlay').outerHTML;
  closeNativeChatSheet();
  toggleNativeChat(); await __w(20);
  r.offToast = __toast(); r.offRow = document.getElementById('fp-chat-row').outerHTML;
  toggleNativeChat(); await __w(20);
  r.onToast = __toast();
  if (typeof openNativeTabsSheet === 'function') openNativeTabsSheet();
  r.tabsSheet = !!document.getElementById('fpTabsOverlay');
  r.keys = { backup: BACKUP_KEYS.slice(), raw: RAW_STRING_KEYS.slice(), names: Object.keys(_FP_KEY_NAMES) };
  return r;
}

serial('build 60\'s binary: no tab bar row; the chat\'s row, sheet, Try again (coach alone) and toasts are byte for byte the page\'s before the tabs half; no 61 id; no key added to BACKUP_KEYS, RAW_STRING_KEYS or _FP_KEY_NAMES', async () => {
  const init = 'window.__fpShellStatus = ' + J(CRASH60) + ';';
  const base = await pageBoot('inert', { html: BASE_PAGE(), init });
  let a;
  try { await ready(base); a = await ev(base, ABOUT60); } finally { await base.close(); }
  const cur = await pageBoot('inert', { init });
  let b;
  try { await ready(cur); b = await ev(cur, ABOUT60); } finally { await cur.close(); }
  for (const k of ['row', 'sheet', 'rowAfter', 'sheetAfter', 'offRow']) assert(a[k] === b[k], k + ' is byte for byte the base page\'s: ' + J([a[k], b[k]]));
  for (const k of ['retryToast', 'offToast', 'onToast']) assert(a[k] === b[k], k + ' is the base page\'s: ' + J([a[k], b[k]]));
  assert(/Native Coach chat/.test(b.row) && /Off: the app closed with it open/.test(b.row) && b.retry && /Hidden under a native screen/.test(b.sheet),
    'the row and sheet say what spec 118\'s C5 reads: ' + J([b.row, b.retry]));
  assert(J(b.reset) === '[{"screen":"coach"}]' && J(a.reset) === J(b.reset), 'Try again resets coach alone, as before: ' + J([a.reset, b.reset]));
  assert(!b.tabsRow && !b.tabsSheet && J(b.ids61) === '[]', 'no tab bar row or sheet and no 61 id under build 60\'s binary: ' + J(b));
  // The keys added since the base page, each with its lists. Build 65's own switch and those of build 66 to 69 join the names (as the
  // Native Coach's is there), in no backup list; the day the body goal was set (web 20261223-74) stands beside the goal in both.
  a.keys.names.push('kt_native_settings_off', 'kt_native_progress_off', 'kt_native_log_off', 'kt_native_workout_off', 'kt_native_programme_off');
  for (const l of [a.keys.backup, a.keys.names]) { assert(l.includes('kt_bw_goal'), 'the goal is in the list'); l.splice(l.indexOf('kt_bw_goal') + 1, 0, 'kt_bw_goal_set'); }
  assert(J(a.keys) === J(b.keys), 'BACKUP_KEYS and RAW_STRING_KEYS equal the base page\'s, _FP_KEY_NAMES too, but for the keys added since: ' + J([a.keys, b.keys]));
  assert(!b.keys.backup.concat(b.keys.raw, b.keys.names).some((k) => /tabs?_?(bar|switch|off|root)|native_tab/.test(k)), 'no tab bar key: ' + J(b.keys));
  // build 60 with the chat on: the row as spec 118 reads it, still no tab bar row and no 61 id
  const chat = await pageBoot('coach');
  try {
    await ready(chat);
    const out = await ev(chat, async () => {
      await __again();
      openNativeChatSheet(); await __until(() => !_fpChat.busy); await __w(0);
      return { row: __txt('#fp-chat-row'), tabsRow: !!document.getElementById('fp-tabs-row'),
        ids: ['fp-chat-switch', 'fp-chat-retry', 'fp-policy-check'].filter((id) => document.getElementById(id)), title: __txt('#fpChatTitle') };
    });
    assert(/^Native Coach chat On . the iPhone.s own chat screen On$/.test(out.row) && out.title === 'Native Coach chat' && !out.tabsRow && J(out.ids) === '[]',
      'build 60 with its chat: today\'s row and title, no tab bar row, no 61 id: ' + J(out));
  } finally { await chat.close(); }
});

// ── A 61 binary: every line through __fpShellStatus ─────────────────────────────────────────────────────────────────
// [name, status, the tab bar's line and pill, the Native Coach's line and pill (null: not read)]
const LINES = [
  ['this iPhone\'s switch (switches and off device)', withPieces({ switches: { tabs: false } }, { tabs: OFF('device') }),
    ['Off on this iPhone', 'Off'], ['Back from the next launch', 'Off']],
  ['this iPhone\'s switch (switches alone)', ST61({ switches: { tabs: false } }), ['Off on this iPhone', 'Off'], null],
  ['this iPhone\'s switch (off device alone)', withPieces({}, { tabs: OFF('device') }), ['Off on this iPhone', 'Off'], null],
  ['the policy file', withPieces({}, { tabs: OFF('policy'), coach: OFF('policy') }), ['Off by the policy file', 'Off'], ['Off by the policy file', 'Off']],
  ['a crash', withPieces({ verdicts: [{ piece: 'tabs', shell: '61', page: 'P', why: 'tabs marker', at: AT }] },
    { tabs: OFF('crash', { why: 'tabs marker', at: AT, canReset: true }), coach: OFF('crash', { why: 'crash marker', at: AT, canReset: true }) }),
    ['Off: the app closed during a tab change', 'Off'], ['Off: the app closed with it open', 'Off']],
  ['the breaker, no hello', withPieces({}, { tabs: OFF('breaker', { trip: 'no-hello', at: AT, canReset: true }), coach: OFF('breaker', { trip: 'no-hello', at: AT, canReset: true }) }),
    ['Paused: no hello', 'Paused'], ['Paused: no hello', 'Paused']],
  ['the breaker, failures', withPieces({}, { tabs: OFF('breaker', { trip: 'failures', at: AT, canReset: true }), coach: OFF('breaker', { trip: 'failures', at: AT, canReset: true }) }),
    ['Paused: calls kept failing', 'Paused'], ['Paused: calls kept failing', 'Paused']],
  ['the page build (off page)', withPieces({}, { tabs: OFF('page', { canReset: true }), coach: OFF('page', { canReset: true }) }),
    ['Off: this version of the page doesn’t use it', 'Off'], ['Off: this version of the page doesn’t use it', 'Off']],
  ['fellBack page', withPieces(FELL('page'), { tabs: piece() }), ['Off: this version of the page doesn’t use it', 'Off'], ['Back from the next launch', 'Off']],
  ['fellBack refused', withPieces(FELL('refused'), { tabs: piece() }), ['Off: this version of the page doesn’t use it', 'Off'], null],
  ['fellBack failures (its trip cleared)', withPieces(FELL('failures'), { tabs: piece() }), ['Back from the next launch', 'Off'], null],
  ['fellBack policy (the policy back on)', withPieces(FELL('policy'), { tabs: piece() }), ['Back from the next launch', 'Off'], null],
  ['fellBack switch (switched on again)', withPieces(FELL('switch'), { tabs: piece() }), ['Back from the next launch', 'Off'], null],
  ['fellBack no-hello (its trip cleared)', withPieces(FELL('no-hello'), { tabs: piece() }), ['Back from the next launch', 'Off'], null],
  ['needs root', ST61(), ['Back from the next launch', 'Off'], ['Back from the next launch', 'Off']],
  ['iOS 17 or 18', withPieces({}, { tabs: OFF('os', { canReset: true }) }), ['Off: needs iOS 26 or later', 'Off'], null],
];
serial('a 61 binary, through __fpShellStatus: every tab bar line and pill, the Native Coach\'s status lines, iOS 17/18 with no switch and no Try again, and "Check the switches now" repainting both rows and the open sheet from its answer', async () => {
  const app = await pageBoot('inert61');
  try {
    await ready(app);
    const out = await ev(app, async (LINES) => {
      const r = { lines: [] };
      for (const [name, st] of LINES) { await __again(st); r.lines.push([name, __rows()]); }
      // the row as a whole, once: title, line, pill
      r.whole = [__txt('#fp-tabs-row'), __txt('#fp-chat-row')];
      // iOS 17 or 18 (the last status): the sheet has no switch and no Try again, and the switch sends nothing
      openNativeTabsSheet(); await __until(() => !_fpChat.busy); await __w(0);
      r.os = { head: __txt('#fpTabsHead'), sw: !!document.getElementById('fp-tabs-switch'), retry: !!document.getElementById('fp-tabs-retry'),
        check: document.querySelectorAll('#fpTabsBody #fp-policy-check').length };
      const n0 = __fpShell.of('setSwitch').length;
      toggleNativeTabs(); await __w(30);
      r.os.sent = __fpShell.of('setSwitch').length - n0;
      closeNativeTabsSheet();
      return r;
    }, LINES);
    for (let i = 0; i < LINES.length; i++) {
      const [name, , tabs, coach] = LINES[i], got = out.lines[i][1];
      assert(out.lines[i][0] === name && J(got.tabs) === J(tabs), name + ': the tab bar reads ' + J(tabs) + ': ' + J(got.tabs));
      if (coach) assert(J(got.coach) === J(coach), name + ': the Native Coach reads ' + J(coach) + ': ' + J(got.coach));
    }
    assert(out.whole[0] === 'Native tab bar Off: needs iOS 26 or later Off' && out.whole[1] === 'Native Coach Back from the next launch Off',
      'the rows: Native tab bar and Native Coach, each title, line and pill: ' + J(out.whole));
    assert(out.os.head === 'Off: needs iOS 26 or later' && !out.os.sw && !out.os.retry && out.os.check === 1 && out.os.sent === 0,
      'iOS 17 or 18: no switch, no Try again (whatever canReset says), its switch sends nothing; Check the switches now stays: ' + J(out.os));
    // Check the switches now: status {refresh: true}, its answer repaints both rows and the open sheet
    const chk = await ev(app, async ({ A, B, C }) => {
      const r = {};
      await __again(A);
      openNativeTabsSheet(); await __until(() => !_fpChat.busy); await __w(0);
      r.before = { rows: __rows(), sub: __txt('#fpTabsBody #fp-policy-check .settings-row-sub'), head: __txt('#fpTabsHead') };
      window.__fpShellStatus = B;   // what the shell will answer once it has fetched the file
      window.__fpShellRefreshDelay = 1000;
      const n0 = __fpShell.calls.length;
      document.querySelector('#fpTabsBody #fp-policy-check').click();
      await __w(20);
      r.during = __txt('#fpTabsBody #fp-policy-check .settings-row-sub');
      await __until(() => !_fpChat.chk); await __w(0);
      r.calls = __fpShell.calls.slice(n0).filter((c) => c[0] === 'status').map((c) => c[1]);
      r.after = { rows: __rows(), sub: __txt('#fpTabsBody #fp-policy-check .settings-row-sub'), head: __txt('#fpTabsHead') };
      closeNativeTabsSheet();
      // in the Native Coach's sheet too, with a fetch that failed
      window.__fpShellStatus = C;
      openNativeChatSheet(); await __until(() => !_fpChat.busy); await __w(0);
      document.querySelector('#fpChatBody #fp-policy-check').click();
      await __until(() => !_fpChat.chk); await __w(0);
      r.chat = { sub: __txt('#fpChatBody #fp-policy-check .settings-row-sub'), checks: document.querySelectorAll('#fp-policy-check').length };
      // a refresh the shell refuses: an error toast, and the line as it was
      __fpShell.refuse.status = 'bad message: status';
      document.querySelector('#fpChatBody #fp-policy-check').click();
      await __until(() => !_fpChat.chk); await __w(0);
      r.refused = { toast: __toast(), sub: __txt('#fpChatBody #fp-policy-check .settings-row-sub') };
      delete __fpShell.refuse.status;
      closeNativeChatSheet();
      return r;
    }, {
      A: withPieces({ policy: { at: Date.now() - 125000, result: 'unchanged' } }, { tabs: OFF('policy'), coach: OFF('policy') }),
      B: withPieces({ policy: { at: Date.now(), result: 'applied' } }, { tabs: OFF('needs', { needs: ['root'] }), coach: piece() }),
      C: withPieces({ policy: { at: Date.now(), result: 'fetch failed, nothing changed: timed out' } }, {}),
    });
    assert(J(chk.before.rows) === J({ tabs: ['Off by the policy file', 'Off'], coach: ['Off by the policy file', 'Off'] }) && chk.before.sub === 'Checked 2 min ago'
      && chk.before.head === 'Off by the policy file', 'before: both rows off by the policy file, checked 2 min ago: ' + J(chk.before));
    assert(chk.during === 'Checking…' && J(chk.calls) === '[{"refresh":true}]', 'one status {refresh: true}, "Checking..." meanwhile: ' + J([chk.during, chk.calls]));
    assert(J(chk.after.rows) === J({ tabs: ['Back from the next launch', 'Off'], coach: ['Back from the next launch', 'Off'] })
      && chk.after.head === 'Back from the next launch' && chk.after.sub === 'Checked just now · the switches changed',
      'its answer repaints both rows and the open sheet: ' + J(chk.after));
    assert(chk.chat.sub === 'Checked just now · couldn’t reach the file' && chk.chat.checks === 1, 'the Native Coach\'s sheet carries it too, and says a fetch failed: ' + J(chk.chat));
    assert(chk.refused.toast === 'Couldn’t check the switches — try again' && chk.refused.sub === chk.chat.sub, 'a refused refresh: a toast, the line kept: ' + J(chk.refused));
  } finally { await app.close(); }
});

// A shell that never answers the check: the row is the owner's again after 60 s of the page being on screen.
serial('Check the switches now with no answer: 60 s on screen (hidden time apart), then as a check that failed: its toast, the line as it was, the row free; an answer after that is taken in with no toast, and ends no later check', async () => {
  const app = await pageBoot('tabs', { init: 'window.__fpShellStatus = ' + J(withPieces({}, { tabs: piece({ live: true }) })) + ';' });
  try {
    await ready(app);
    await ev(app, () => {
      switchTab('settings'); openNativeTabsSheet();
      const P = Capacitor.Plugins.TrovoShell, was = P.status; window.__held = []; window.__toasts = [];
      P.status = (a) => (a && a.refresh ? new Promise((yes, no) => { __held.push({ yes: (o) => was().then((st) => yes(Object.assign(st, o))), no: () => no(new Error('late')) }); }) : was(a));
      const say = window.showToast; window.showToast = function (m, k) { __toasts.push([m, k || '']); return say.apply(this, arguments); };
    });
    await app.page.waitForFunction(() => !_fpChat.busy && _fpChat.st);
    await app.page.clock.install();
    await app.page.clock.pauseAt(Date.now() + 60000);
    const run_ = (ms) => app.page.clock.runFor(ms);
    const press = () => ev(app, () => { document.querySelector('#fpTabsBody #fp-policy-check').click(); });
    const at = () => ev(app, () => [__txt('#fpTabsBody #fp-policy-check .settings-row-sub'), __toasts.splice(0), __held.length]);
    const seen = (v) => ev(app, (v) => { Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => v }); document.dispatchEvent(new Event('visibilitychange')); }, v);
    const is = async (want, why) => { const g = await at(); assert(J(g) === J(want), why + ': ' + J(g) + ' for ' + J(want)); };
    const FAILED = [['Couldn’t check the switches — try again', 'err']], WAITS = 'Checking…', NEVER = 'Not checked yet';
    await is([NEVER, [], 0], 'before');
    await press(); await is([WAITS, [], 1], 'pressed');
    await run_(40000); await is([WAITS, [], 1], '40 s on');
    await seen('hidden'); await run_(300000); await seen('visible'); await is([WAITS, [], 1], 'the app away for 5 minutes');
    await run_(18000); await press(); await is([WAITS, [], 1], '58 s on screen, and a press while it is out asks nothing');
    await run_(4000); await is([NEVER, FAILED, 1], '62 s on screen');
    await press(); await is([WAITS, [], 2], 'free: a press asks again');
    await ev(app, () => __held[0].yes({ policy: { at: Date.now(), result: 'applied' } })); await run_(20);
    await is([WAITS, [], 2], 'the first one\'s late answer leaves the second out');
    assert(await ev(app, () => _fpChat.st.policy.result) === 'applied', 'and is taken in');
    await ev(app, () => __held[1].yes({ policy: { at: Date.now(), result: 'unchanged' } })); await run_(20);
    await is(['Checked just now', [], 2], 'the second answered');
    await run_(120000); await is(['Checked just now', [], 2], 'and nothing of it comes later');
    await press(); await run_(61000); await is(['Checked 3 min ago', FAILED, 3], 'the third never answered');
    await ev(app, () => __held[2].yes({ policy: { at: Date.now(), result: 'applied' } })); await run_(20);
    await is(['Checked just now · the switches changed', [], 3], 'its late answer, by itself');
    await press(); await run_(61000); await ev(app, () => __held[3].no()); await run_(20);
    assert(J((await at())[1]) === J(FAILED), 'one toast for a check that ran out and then failed');
  } finally { await app.close(); }
});

serial('the tab bar\'s switch with no answer: 60 s on screen, then as a change that failed: its toast, the switch as it was and free; an answer after that is taken in with no toast, and ends no later change', async () => {
  const app = await pageBoot('tabs', { init: 'window.__fpShellStatus = ' + J(withPieces({}, { tabs: piece({ live: true }) })) + ';' });
  try {
    await ready(app);
    await ev(app, () => {
      switchTab('settings'); openNativeTabsSheet();
      const P = Capacitor.Plugins.TrovoShell; window.__held = []; window.__toasts = [];
      P.setSwitch = (a) => new Promise((yes) => { __held.push({ on: a.on, yes: () => P.status().then((st) => yes(Object.assign(st, { switches: { tabs: a.on } }))) }); });
      const say = window.showToast; window.showToast = function (m, k) { __toasts.push([m, k || '']); return say.apply(this, arguments); };
    });
    await app.page.waitForFunction(() => !_fpChat.busy && _fpChat.st);
    await app.page.clock.install();
    await app.page.clock.pauseAt(Date.now() + 60000);
    const run_ = (ms) => app.page.clock.runFor(ms);
    const press = () => ev(app, () => { document.querySelector('#fpTabsBody #fp-tabs-switch').click(); });
    const is = async (want, why) => { const g = await ev(app, () => [document.querySelector('#fpTabsBody #fp-tabs-switch').getAttribute('aria-checked'), __toasts.splice(0), __held.map((h) => h.on)]); assert(J(g) === J(want), why + ': ' + J(g) + ' for ' + J(want)); };
    const FAILED = [['Couldn’t change it — try again', 'err']];
    await press(); await run_(40000); await press(); await is(['true', [], [false]], '40 s on, and a press while it is out asks nothing');
    await ev(app, () => { Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => 'hidden' }); }); await run_(300000);
    await ev(app, () => { delete document.visibilityState; }); await run_(18000); await is(['true', [], [false]], 'the app away for 5 minutes, 58 s on screen');
    await run_(4000); await is(['true', FAILED, [false]], '62 s on screen');
    await press(); await is(['true', [], [false, false]], 'free: a press asks again');
    await ev(app, () => __held[0].yes()); await run_(20); await press(); await is(['false', [], [false, false]], 'the first one\'s late answer is taken in and leaves the second out');
    await ev(app, () => __held[1].yes()); await run_(20); await is(['false', [['Native tab bar off', '']], [false, false]], 'the second answered');
    await run_(120000); await is(['false', [], [false, false]], 'and nothing of it comes later');
  } finally { await app.close(); }
});

// The Native Coach's needs: under a live tab root with the Coach's pieces left out of hello (__fpShellOff), the line of
// the piece needed.
serial('a 61 binary, the Native Coach under a live tab root: needs reads the needed piece\'s line; coachHome\'s own policy and page', async () => {
  const app = await pageBoot('tabs', { init: 'window.__fpShellOff = ["coach"];' });
  try {
    await ready(app);
    const out = await ev(app, async (S) => {
      const r = { negotiated: _fp.hello.screens.slice(), mode: _fpTabsLive() };
      for (const st of S) { await __again(st); r[st.__name] = __rows(); }
      return r;
    }, [
      Object.assign(withPieces({ root: 'tabs' }, { tabs: piece({ live: true }), coach: OFF('breaker', { trip: 'failures', at: AT, canReset: true }), coachHome: OFF('needs', { needs: ['coach'] }) }), { __name: 'needs' }),
      Object.assign(withPieces({ root: 'tabs' }, { tabs: piece({ live: true }), coach: OFF('needs', { needs: ['coachHome'] }), coachHome: OFF('policy') }), { __name: 'policy' }),
      Object.assign(withPieces({ root: 'tabs' }, { tabs: piece({ live: true }), coach: OFF('needs', { needs: ['coachHome'] }), coachHome: OFF('page', { canReset: true }) }), { __name: 'page' }),
    ]);
    assert(J(out.negotiated) === '["tabs"]' && out.mode, 'the bar alone is negotiated: ' + J(out));
    assert(J(out.needs.coach) === '["Paused: calls kept failing","Paused"]' && J(out.needs.tabs) === '["On · the iPhone’s own tab bar","On"]',
      'coachHome off for needs coach reads coach\'s line; the bar is on: ' + J(out.needs));
    assert(J(out.policy.coach) === '["Off by the policy file","Off"]', 'coachHome off by the policy file: ' + J(out.policy));
    assert(J(out.page.coach) === '["Off: this version of the page doesn’t use it","Off"]', 'coachHome declined by the page build: ' + J(out.page));
  } finally { await app.close(); }
});

// ── The real flows ──────────────────────────────────────────────────────────────────────────────────────────────────
serial('the tab root: both rows on; this iPhone\'s Native Coach switch both ways at once; a broken coachHome model; the page\'s own way out ("the tab bar went away", the bar declined by the page build)', async () => {
  const app = await pageBoot('tabs');
  try {
    await ready(app);
    const out = await ev(app, async () => {
      const r = {};
      await __again();
      r.on = __rows();
      toggleNativeChat(); await __w(30);
      r.off = { rows: __rows(), toast: __toast(), dismissed: __fpShell.of('dismiss').map((a) => a.screen) };
      toggleNativeChat(); await __w(30);
      r.back = { rows: __rows(), toast: __toast() };
      // a coachHome model the page cannot build: the web Coach for the document
      const real = _coachHomeModel;
      _coachHomeModel = () => { throw new Error('boom'); };
      toggleNativeChat(); await __w(30); toggleNativeChat(); await __w(60);
      _coachHomeModel = real;
      await __again();
      r.model = { rows: __rows(), off: _fp.off.coachHome };
      // the page leaves tabs mode on its own once its hello asked for the bar (the failsafe's way): dismiss tabs. The
      // status read a moment ago is fresh (its 1.5 s cache), yet the leave's own render reads it again at once: the
      // page's side changed, so the rows never stand on the status from before the shell fell back.
      _fpChat.at = Date.now();
      const n = __fpShell.of('status').length;
      _fpTabsLeave('test', true);
      await __until(() => __fpShell.of('status').length > n && !_fpChat.busy, 1000); await __w(0);
      r.left = { rows: __rows(), mode: _fp.tabs.mode, dismiss: __fpShell.of('dismiss').filter((a) => a.screen === 'tabs').length,
        fellBack: __fpShell.state().scene.fellBack && __fpShell.state().scene.fellBack.why, reread: __fpShell.of('status').length > n };
      return r;
    });
    assert(J(out.on) === J({ tabs: ['On · the iPhone’s own tab bar', 'On'], coach: ['On · the iPhone’s own Coach tab', 'On'] }), 'the tab root, both on: ' + J(out.on));
    assert(J(out.off.rows.coach) === '["Off · the app shows its web Coach","Off"]' && out.off.toast === 'Native Coach off'
      && out.off.dismissed.indexOf('coachHome') >= 0 && J(out.off.rows.tabs) === J(out.on.tabs),
      'the switch: the web Coach at once (coachHome dismissed), the bar stays: ' + J(out.off));
    assert(J(out.back.rows) === J(out.on) && out.back.toast === 'Native Coach on', 'and back on at once: ' + J(out.back));
    assert(out.model.off === 'model' && J(out.model.rows.coach) === '["Paused: it couldn’t be drawn · back from the next launch","Paused"]',
      'a broken coachHome model: ' + J(out.model));
    assert(!out.left.mode && out.left.dismiss === 1 && out.left.fellBack === 'page' && out.left.reread
      && J(out.left.rows.coach) === '["Off this launch: the tab bar went away · back from the next launch","Off"]'
      && J(out.left.rows.tabs) === '["Off: this version of the page doesn’t use it","Off"]',
      'the page\'s own way out: the Native Coach went with the bar, the bar declined by this page build: ' + J(out.left));
  } finally { await app.close(); }
});

serial('before hello answers, under the tab root: both rows "Starting..."', async () => {
  const app = await pageBoot('tabs', { init: 'window.__fpShellHelloSilent = true;' });
  try {
    await app.page.waitForFunction(() => typeof render === 'function' && window._fp && _fp.tabs.mode, null, { timeout: 15000 });
    const out = await ev(app, async () => { await __again(); return { rows: __rows(), hello: !!_fp.hello, mode: _fp.tabs.mode }; });
    assert(!out.hello && out.mode && J(out.rows) === J({ tabs: ['Starting…', 'Off'], coach: ['Starting…', 'Off'] }), 'Starting...: ' + J(out));
  } finally { await app.close(); }
});

// The chat refused while the native Coach tab is up: the page gives the Coach tab back with it (D3), coachHome still
// negotiated, so the row reads the chat's reason, never the Coach tab's On.
serial('under the tab root, the chat\'s present refused: the Native Coach reads "it couldn\'t open", not the Coach tab\'s On', async () => {
  const app = await pageBoot('tabs', { seed: { kt_apikey: 'sk-ant-test', kt_coach_msgs: '[]' },
    init: '(() => { window.fetch = async () => new Response(JSON.stringify({ id: "m", type: "message", role: "assistant", content: [{ type: "text", text: "{}" }], stop_reason: "end_turn", usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200 }); })();' });
  try {
    await ready(app);
    const out = await ev(app, async () => {
      await __until(() => _fp.shown.coachHome);
      const r = { home: !!_fp.shown.coachHome };
      __fpShell.refuse.present = 'not-native: test';
      switchTab('coach'); coachView = 'chat'; render();
      await __until(() => _fp.off.coach === 'present'); await __w(30);
      await __again();
      r.after = { rows: __rows(), off: Object.assign({}, _fp.off), home: !!_fp.shown.coachHome, liveHome: _fpLive('coachHome') };
      return r;
    });
    assert(out.home && out.after.off.coach === 'present' && !out.after.off.coachHome && out.after.liveHome && !out.after.home,
      'the chat refused; coachHome still negotiated, the Coach tab given back: ' + J(out));
    assert(J(out.after.rows.coach) === '["Paused: it couldn’t open · back from the next launch","Paused"]'
      && J(out.after.rows.tabs) === '["On · the iPhone’s own tab bar","On"]', 'the Native Coach says why, the bar stays on: ' + J(out.after.rows));
  } finally { await app.close(); }
});

serial('the stable ids, each once where contract 10.5 puts it; Try again: #fp-tabs-retry resets tabs, #fp-chat-retry resets coachHome then coach; both sheets list the shell-wide counters', async () => {
  const st = withPieces(FELL('failures'), {
    tabs: OFF('breaker', { trip: 'failures', at: AT, canReset: true }),
    coach: OFF('crash', { why: 'crash marker', at: AT, canReset: true }), coachHome: OFF('needs', { needs: ['coach'] }) });
  const app = await pageBoot('tabs', { init: 'window.__fpShellStatus = ' + J(st) + ';' });
  try {
    await ready(app);
    const out = await ev(app, async () => {
      const r = {};
      await __again();
      openNativeChatSheet(); openNativeTabsSheet();
      await __until(() => !_fpChat.busy); await __w(0);
      const IDS = ['fp-chat-row', 'fp-chat-sub', 'fp-chat-pill', 'fpChatOverlay', 'fp-chat-switch', 'fp-chat-retry',
        'fp-tabs-row', 'fp-tabs-sub', 'fp-tabs-pill', 'fpTabsOverlay', 'fp-tabs-switch', 'fp-tabs-retry'];
      r.counts = IDS.map((id) => document.querySelectorAll('#' + id).length);
      const $ = (id) => document.getElementById(id), inside = (id, up) => !!($(id) && $(up) && $(up).contains($(id)) && $(id) !== $(up));
      const rows = [...document.querySelectorAll('#screen .settings-row')];
      r.where = {
        rows: !!($('fp-chat-row') && $('screen').contains($('fp-chat-row')) && $('screen').contains($('fp-tabs-row'))),
        next: rows.indexOf($('fp-tabs-row')) === rows.indexOf($('fp-chat-row')) + 1,
        about: (() => { const g = $('fp-tabs-row').closest('.settings-group'); const hd = g && g.previousElementSibling; return !!(hd && /About/i.test(hd.textContent)); })(),
        chatParts: inside('fp-chat-sub', 'fp-chat-row') && inside('fp-chat-pill', 'fp-chat-row'),
        tabsParts: inside('fp-tabs-sub', 'fp-tabs-row') && inside('fp-tabs-pill', 'fp-tabs-row'),
        overlays: $('fpChatOverlay').parentNode === document.body && $('fpTabsOverlay').parentNode === document.body,
        chatSheet: inside('fp-chat-switch', 'fpChatBody') && inside('fp-chat-retry', 'fpChatBody'),
        tabsSheet: inside('fp-tabs-switch', 'fpTabsBody') && inside('fp-tabs-retry', 'fpTabsBody'),
        checks: [document.querySelectorAll('#fpChatBody #fp-policy-check').length, document.querySelectorAll('#fpTabsBody #fp-policy-check').length],
        roles: ['fp-chat-row', 'fp-tabs-row', 'fp-chat-switch', 'fp-tabs-switch', 'fp-chat-retry', 'fp-tabs-retry'].map((id) => $(id).getAttribute('role')),
        checked: [$('fp-chat-switch').getAttribute('aria-checked'), $('fp-tabs-switch').getAttribute('aria-checked')],
      };
      r.safety = [__txt('#fpChatBody'), __txt('#fpTabsBody')];
      r.titles = [__txt('#fpChatTitle'), __txt('#fpTabsTitle')];
      r.intros = ['#fpChatOverlay', '#fpTabsOverlay'].map((o) => __txt(document.querySelector(o + ' .kt-sheet-head').nextElementSibling));
      // Try again, the tab bar's
      const n0 = __fpShell.of('reset').length;
      $('fp-tabs-retry').click();
      await __until(() => __fpShell.of('reset').length > n0 && !$('fp-tabs-retry')); await __w(0);
      r.tabsRetry = { reset: __fpShell.of('reset').slice(n0), toast: __toast(), row: __rows().tabs };
      // the Native Coach's: coachHome, then coach
      const n1 = __fpShell.of('reset').length;
      $('fp-chat-retry').click();
      await __until(() => __fpShell.of('reset').length >= n1 + 2 && !$('fp-chat-retry')); await __w(0);
      r.chatRetry = { reset: __fpShell.of('reset').slice(n1), toast: __toast() };
      return r;
    });
    assert(J(out.counts) === J(new Array(12).fill(1)), 'each of the twelve ids exists once: ' + J(out.counts));
    const w = out.where;
    assert(w.rows && w.next && w.about && w.chatParts && w.tabsParts, 'the rows in Settings > About, the tab bar\'s right after the Native Coach\'s, each with its line and pill: ' + J(w));
    assert(w.overlays && w.chatSheet && w.tabsSheet && J(w.checks) === '[1,1]', 'the sheets on <body>, each with its switch, Try again and Check the switches now: ' + J(w));
    assert(J(w.roles) === '["button","button","switch","switch","button","button"]' && J(w.checked) === '["true","true"]', 'controls, the switches as switches: ' + J(w));
    assert(J(out.titles) === '["Native Coach","Native tab bar"]', 'the sheets\' titles: ' + J(out.titles));
    assert(out.intros[0] === 'The Coach tab drawn by the iPhone: its home, the connect screen and the chat. The app keeps the conversation either way: the web Coach shows whenever the native one is off.'
      && /^The iPhone.s own tab bar under Log, Progress, Coach and Settings\. /.test(out.intros[1]), 'the sheets\' intros (contract 10.5\'s for the Native Coach): ' + J(out.intros));
    for (const s of out.safety) {
      assert(/Left its window while open Stays 0: native screens and tab changes never take the app out of its window 0 this launch . 0 in all/.test(s)
        && /Hidden while in use Stays 0: the app keeps showing under native screens and tab changes 0 this launch . 0 in all/.test(s)
        && /Tab changes outside the funnel Stays 0: every tab change goes one way 1 this launch . 3 in all/.test(s)
        && /Breaker trips Last: .+? 0 this launch . 1 in all/.test(s) && /Crash markers Last: .+? 0 this launch . 1 in all/.test(s),
        'the shell-wide counters: ' + s);
    }
    assert(J(out.tabsRetry.reset) === '[{"screen":"tabs"}]' && out.tabsRetry.toast === 'The native tab bar is back from the next launch'
      && J(out.tabsRetry.row) === '["Back from the next launch","Off"]', '#fp-tabs-retry resets tabs: ' + J(out.tabsRetry));
    assert(J(out.chatRetry.reset) === '[{"screen":"coachHome"},{"screen":"coach"}]' && out.chatRetry.toast === 'The native Coach is back from the next launch',
      '#fp-chat-retry resets coachHome, then coach: ' + J(out.chatRetry));
  } finally { await app.close(); }
});

serial('the tab bar\'s switch under the tab root: one setSwitch {screen:\'tabs\', on:false} from a click; the shell falls back and the page leaves tabs mode; on again reads "Back from the next launch"; no kt_* key; Check the switches now with the shell\'s fetch', async () => {
  const app = await pageBoot('tabs');
  try {
    await ready(app);
    await ev(app, () => __again());
    const keys0 = await ev(app, () => Array.from({ length: localStorage.length }, (_, i) => localStorage.key(i)).filter((k) => /^kt_/.test(k)).sort());
    await app.page.click('#fp-tabs-row');
    await ev(app, () => __until(() => document.getElementById('fpTabsOverlay') && !_fpChat.busy));
    const before = await ev(app, () => ({ sub: __txt('#fpTabsBody #fp-policy-check .settings-row-sub'), head: __txt('#fpTabsHead'), mode: _fp.tabs.mode }));
    await ev(app, () => { window.__fpShellRefreshDelay = 1000; });
    await app.page.click('#fpTabsBody #fp-policy-check');
    const during = await ev(app, () => __txt('#fpTabsBody #fp-policy-check .settings-row-sub'));
    await ev(app, () => __until(() => !_fpChat.chk));
    const checked = await ev(app, () => ({ sub: __txt('#fpTabsBody #fp-policy-check .settings-row-sub'), calls: __fpShell.of('status').filter((a) => a && a.refresh) }));
    await app.page.click('#fp-tabs-switch');
    await ev(app, () => __until(() => !_fp.tabs.mode && /Off on this iPhone/.test(__txt('#fp-tabs-sub') || '')));
    await app.page.waitForTimeout(60);
    const off = await ev(app, () => ({ calls: __fpShell.of('setSwitch'), rows: __rows(), toast: __toast(), cls: document.documentElement.classList.contains('fp-tabs'),
      tabs: getComputedStyle(document.getElementById('tabs')).display, fellBack: __fpShell.state().scene.fellBack && __fpShell.state().scene.fellBack.why,
      head: __txt('#fpTabsHead'), sw: [__txt('#fp-tabs-switch'), document.getElementById('fp-tabs-switch').getAttribute('aria-checked')] }));
    await app.page.click('#fp-tabs-switch');
    await ev(app, () => __until(() => __fpShell.of('setSwitch').length === 2 && /Back from the next launch/.test(__txt('#fp-tabs-sub') || '')));
    const on = await ev(app, () => ({ calls: __fpShell.of('setSwitch'), rows: __rows(), toast: __toast(),
      sw: [__txt('#fp-tabs-switch'), document.getElementById('fp-tabs-switch').getAttribute('aria-checked')] }));
    const keys1 = await ev(app, () => Array.from({ length: localStorage.length }, (_, i) => localStorage.key(i)).filter((k) => /^kt_/.test(k)).sort());
    assert(before.mode && before.head === 'On · the iPhone’s own tab bar' && before.sub === 'Not checked yet', 'the sheet before: ' + J(before));
    assert(during === 'Checking…' && checked.sub === 'Checked just now' && J(checked.calls) === '[{"refresh":true}]',
      'Check the switches now: Checking..., then when it checked: ' + J([during, checked]));
    assert(J(off.calls) === '[{"screen":"tabs","on":false}]' && off.fellBack === 'switch' && !off.cls && off.tabs !== 'none',
      'one setSwitch off; the shell fell back and the page left tabs mode (its own #tabs shows): ' + J(off));
    assert(J(off.rows.tabs) === '["Off on this iPhone","Off"]' && off.head === 'Off on this iPhone' && off.toast === 'Native tab bar off' && J(off.sw) === '["Native tab bar Off on this iPhone · on again from the next launch Off","false"]',
      'the row, the sheet and the switch say off on this iPhone: ' + J(off));
    assert(J(off.rows.coach) === '["Off this launch: the tab bar went away · back from the next launch","Off"]', 'the Native Coach went with the bar: ' + J(off.rows));
    assert(J(on.calls) === '[{"screen":"tabs","on":false},{"screen":"tabs","on":true}]' && J(on.rows.tabs) === '["Back from the next launch","Off"]'
      && on.toast === 'Native tab bar on from the next launch' && on.sw[1] === 'true', 'on again: from the next launch: ' + J(on));
    assert(J(keys0) === J(keys1), 'the switch is the shell\'s: no kt_* key came or went: ' + J([keys0, keys1]));
  } finally { await app.close(); }
});

serial('coach61 (a classic root): 60\'s overlay chat is the Native Coach\'s "On"; the tab bar\'s switch is offered (the policy file still holds); the tab bar\'s sheet pads as the chat\'s; a present refused', async () => {
  const app = await pageBoot('coach61', { seed: { kt_apikey: 'sk-ant-test', kt_coach_msgs: '[]' },
    init: '(() => { window.fetch = async () => new Response(JSON.stringify({ id: "m", type: "message", role: "assistant", content: [{ type: "text", text: "{}" }], stop_reason: "end_turn", usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200 }); })();' });
  try {
    await ready(app);
    const out = await ev(app, async () => {
      const r = {};
      await __again();
      r.on = __rows();
      openNativeTabsSheet(); await __until(() => !_fpChat.busy); await __w(0);
      document.getElementById('fp-tabs-switch').click();
      await __until(() => __fpShell.of('setSwitch').length === 1 && !_fpChat.sw); await __w(0);
      r.off = __rows();
      document.getElementById('fp-tabs-switch').click();
      await __until(() => __fpShell.of('setSwitch').length === 2 && !_fpChat.sw); await __w(0);
      r.back = __rows();
      r.calls = __fpShell.of('setSwitch');
      const pad = (sel) => parseFloat(getComputedStyle(document.querySelector(sel)).paddingBottom);
      r.pad = [pad('#fpTabsOverlay .kt-sheet')];
      closeNativeTabsSheet();
      openNativeChatSheet(); await __w(0);
      r.pad.push(pad('#fpChatOverlay .kt-sheet'));
      closeNativeChatSheet();
      // the overlay chat refused: this document's own reason
      __fpShell.refuse.present = 'not-native: test';
      switchTab('coach'); coachView = 'chat'; render();
      await __until(() => _fp.off.coach === 'present');
      await __again();
      r.refused = __rows();
      return r;
    });
    assert(J(out.on) === J({ tabs: ['Off by the policy file', 'Off'], coach: ['On · the iPhone’s own chat screen', 'On'] }), 'a classic root: ' + J(out.on));
    assert(J(out.calls) === '[{"screen":"tabs","on":false},{"screen":"tabs","on":true}]' && J(out.off.tabs) === '["Off on this iPhone","Off"]'
      && J(out.back.tabs) === '["Off by the policy file","Off"]', 'the switch is offered on a classic root; on again, the policy file still holds: ' + J(out));
    assert(out.pad[0] === 24 && out.pad[1] === 24, 'the tab bar\'s sheet pads as the chat\'s (max(env(), 16) + 8): ' + J(out.pad));
    assert(J(out.refused.coach) === '["Paused: it couldn’t open · back from the next launch","Paused"]', 'a present refused: ' + J(out.refused));
  } finally { await app.close(); }
  // under the tab root the sheet pads from the shell's numbers, as the chat's (the NATIVE TAB BAR block)
  const tabs = await pageBoot('tabs');
  try {
    await ready(tabs);
    const pad = await ev(tabs, async () => {
      switchTab('settings'); await __w(30);
      const p = (sel) => parseFloat(getComputedStyle(document.querySelector(sel)).paddingBottom);
      openNativeTabsSheet(); await __w(0); const a = p('#fpTabsOverlay .kt-sheet'); closeNativeTabsSheet();
      openNativeChatSheet(); await __w(0); const b = p('#fpChatOverlay .kt-sheet'); closeNativeChatSheet();
      return [a, b, parseFloat(document.documentElement.style.getPropertyValue('--fp-sheet-b'))];
    });
    assert(pad[0] === pad[2] + 8 && pad[1] === pad[0], 'under the tab root: --fp-sheet-b + 8, as the chat\'s sheet: ' + J(pad));
  } finally { await tabs.close(); }
});

serial('dev.nav settings/tabs-sheet opens the tab bar\'s sheet under 61 and nothing under 60; a 60 TrovoShell under a 61 flag (no setSwitch) shows no tab bar row', async () => {
  const flag61 = Object.assign(JSON.parse(CANONICAL_61.tabs), { dev: { nav: 'settings/tabs-sheet' } });
  const a = await pageBoot(flag61);
  try {
    await ready(a);
    await a.page.waitForFunction(() => document.getElementById('fpTabsOverlay'), null, { timeout: 5000 });
    const out = await ev(a, () => ({ tab: currentTab, title: __txt('#fpTabsTitle'), mode: _fp.tabs.mode }));
    assert(out.tab === 'settings' && out.title === 'Native tab bar' && out.mode, '61: the route opens #fpTabsOverlay on Settings: ' + J(out));
  } finally { await a.close(); }
  const b = await pageBoot({ v: 1, min: 1, shell: '60', screens: [], binary: ['coach'], dev: { nav: 'settings/tabs-sheet' } });
  try {
    await ready(b);
    await b.page.waitForFunction(() => currentTab === 'settings', null, { timeout: 5000 });
    await b.page.waitForTimeout(100);
    const out = await ev(b, () => ({ sheet: !!document.getElementById('fpTabsOverlay'), row: !!document.getElementById('fp-tabs-row') }));
    assert(!out.sheet && !out.row && b.errors.length === 0, '60: nothing opens, no row, no error: ' + J([out, b.errors]));
  } finally { await b.close(); }
  const c = await pageBoot('tabs', { shellMethods: SHELL_METHODS['60'] });
  try {
    await ready(c);
    const out = await ev(c, async () => {
      switchTab('settings'); await __w(40);
      openNativeChatSheet(); await __w(40);
      return { row: !!document.getElementById('fp-tabs-row'), check: !!document.getElementById('fp-policy-check'), title: __txt('#fp-chat-row .settings-row-title') };
    });
    assert(!out.row && !out.check && out.title === 'Native Coach', 'no setSwitch: no tab bar row and no Check the switches now; the Native Coach row stays: ' + J(out));
  } finally { await c.close(); }
});

// ── P14 fix-1: About's SAFETY row for leftAny (delta 17.1) ───────────────────────────────────────────────────────────
// In the page: a sheet body's SAFETY rows in order, each [label, note, value] (_fpStoreStat's three parts); null
// without the eyebrow.
const SAFETY = `window.__safety = (id) => {
  const b = document.getElementById(id), eb = b && [...b.children].find((x) => x.textContent === 'SAFETY'), r = [];
  for (let el = eb && eb.nextElementSibling; el; el = el.nextElementSibling) {
    const l = el.firstElementChild, n = l && l.firstElementChild, v = el.lastElementChild;
    r.push([l && l.firstChild && l.firstChild.nodeType === 3 ? l.firstChild.textContent : null, n ? n.textContent : null, v && v !== l ? v.textContent : null]);
  }
  return eb ? r : null;
};`;
serial('P14 fix-1: both 61 sheets list "Left its window in any state" right after "Left its window while open", reading counters.leftAny (0 for a status without it); the mock\'s status carries leftAny as FPCore writes it; build 60\'s sheet has no such row', async () => {
  const LEFT = 'Left its window in any state', SUB = 'Stays 0: not in the background either, nor for a link or a share';
  const ORDER = ['Left its window while open', LEFT, 'Hidden while in use', 'Tab changes outside the funnel', 'Breaker trips', 'Crash markers'];
  const reads = (launch, total) => launch + ' this launch · ' + total + ' in all';
  // leftAny apart from leftWindow (0, 0): a row reading the wrong field fails
  const st = ST61({ counters: Object.assign({}, COUNTERS, { leftAny: count(1, 2, AT) }) });
  // The same without leftAny and every other counter apart from 0 (leftWindow 3, 4 and hidden 5, 6 here; strays,
  // trips and markers already are), so the row's 0 cannot come from a fallback to another counter.
  const bare = JSON.parse(J(st));
  delete bare.counters.leftAny;
  Object.assign(bare.counters, { leftWindow: count(3, 4, AT), hidden: count(5, 6, AT) });
  const app = await pageBoot('tabs', { init: SAFETY + 'window.__fpShellStatus = ' + J(st) + ';' });
  try {
    await ready(app);
    const out = await ev(app, async (bare) => {
      const read = async (s) => {
        await __again(s);
        openNativeChatSheet(); openNativeTabsSheet();
        await __until(() => !_fpChat.busy); await __w(0);
        const c = _fpChat.st && _fpChat.st.counters;
        return { chat: __safety('fpChatBody'), tabs: __safety('fpTabsBody'), leftAny: c ? (c.leftAny === undefined ? 'absent' : c.leftAny) : null };
      };
      // the status sent, the same without leftAny, then the mock's own (window.__fpShellStatus null)
      return { sent: await read(), bare: await read(bare), mock: await read(null) };
    }, bare);
    assert(J(out.sent.leftAny) === J(count(1, 2, AT)) && out.bare.leftAny === 'absent',
      'the page read the status sent (leftAny 1, 2), then the same without the field: ' + J({ sent: out.sent.leftAny, bare: out.bare.leftAny }));
    for (const k of ['chat', 'tabs']) {
      const s = out.sent[k], b = out.bare[k], m = out.mock[k];
      assert(s && J(s.map((r) => r[0])) === J(ORDER), k + ': six SAFETY rows, "' + LEFT + '" right after "Left its window while open": ' + J(s));
      assert(J(s[1]) === J([LEFT, SUB, reads(1, 2)]) && s[0][2] === reads(0, 0), k + ': the row reads counters.leftAny (1, 2), not leftWindow (0, 0): ' + J(s.slice(0, 2)));
      assert(b && J(b.map((r) => r[0])) === J(ORDER) && J(b[1]) === J([LEFT, SUB, reads(0, 0)]) && b[0][2] === reads(3, 4) && b[2][2] === reads(5, 6),
        k + ': a status without leftAny reads 0 there, while leftWindow (3, 4) and hidden (5, 6) read their own: ' + J(b));
      assert(m && J(m[1]) === J([LEFT, SUB, reads(0, 0)]), k + ': the mock\'s own status reads 0: ' + J(m));
    }
    const la = out.mock.leftAny;
    assert(la && typeof la === 'object' && J(Object.keys(la).sort()) === '["last","launch","total"]' && la.launch === 0 && la.total === 0 && la.last === null,
      'the mock\'s status carries counters.leftAny as FPCore writes it ({launch, total, last}): ' + J(la));
  } finally { await app.close(); }
  // build 60's binary (inert, coach): its own four SAFETY rows, none for leftAny even when a status carries it
  const st60 = (coach) => ({ v: 1, shell: '60', page: null, verdicts: [], screens: { coach },
    counters: { since: AT - 86400000, leftWindow: count(0, 0), hidden: count(0, 0), trips: count(0, 0),
      markers: Object.assign(count(0, 0), { found: [] }), leftAny: count(1, 2, AT) } });
  for (const [shell, coach] of [['inert', OFF('policy')], ['coach', piece({ live: true })]]) {
    const b = await pageBoot(shell, { init: SAFETY + 'window.__fpShellStatus = ' + J(st60(coach)) + ';' });
    try {
      await ready(b);
      const rows = await ev(b, async () => {
        await __again();
        openNativeChatSheet(); await __until(() => !_fpChat.busy); await __w(0);
        return __safety('fpChatBody');
      });
      assert(rows && J(rows.map((r) => r[0])) === J(['Left its window while open', 'Hidden under a native screen', 'Breaker trips', 'Crash markers']),
        shell + ' (build 60): the sheet\'s own four rows, no "' + LEFT + '": ' + J(rows));
    } finally { await b.close(); }
  }
});

// The two Native sheets under build 61's binary are dialogs a screen reader moves into, as Routines is: each named by its
// title and the title focused once painted (focus stayed on the Settings row under the scrim, found from the owner's
// frames on 14 Nov; web 20261115-3). Build 60's chat sheet stays as it was (the byte check above).
serial('under build 61\'s binary the Native Coach and Native tab bar sheets are dialogs named by their titles, the title focused; build 60\'s chat sheet has neither', async () => {
  // opens a sheet, reads its dialog attributes and where focus went, closes it
  const look = (app, a) => ev(app, (a) => {
    window[a.open]();
    const sheet = document.querySelector('#' + a.overlay + ' .kt-sheet');
    const r = sheet ? { role: sheet.getAttribute('role'), modal: sheet.getAttribute('aria-modal'), by: sheet.getAttribute('aria-labelledby'),
      focus: document.activeElement ? document.activeElement.id : null } : null;
    if (a.close) window[a.close]();
    return r;
  }, a);
  const tabs = await pageBoot('tabs');
  try {
    await ready(tabs);
    await ev(tabs, () => switchTab('settings'));
    for (const a of [{ open: 'openNativeChatSheet', overlay: 'fpChatOverlay', title: 'fpChatTitle', close: 'closeNativeChatSheet' },
      { open: 'openNativeTabsSheet', overlay: 'fpTabsOverlay', title: 'fpTabsTitle', close: 'closeNativeTabsSheet' }]) {
      const s = await look(tabs, a);
      assert(s && s.role === 'dialog' && s.modal === 'true' && s.by === a.title && s.focus === a.title, '61, ' + a.open + ': a dialog named by its title, the title focused: ' + J(s));
    }
    assert(tabs.errors.length === 0, '61: no page errors: ' + tabs.errors.join(' | '));
  } finally { await tabs.close(); }
  const init = 'window.__fpShellStatus = ' + J(CRASH60) + ';';
  const sixty = await pageBoot('inert', { init });
  try {
    await ready(sixty);
    await ev(sixty, () => switchTab('settings'));
    const s = await look(sixty, { open: 'openNativeChatSheet', overlay: 'fpChatOverlay', title: 'fpChatTitle' });
    assert(s && s.role === null && s.modal === null && s.by === null && s.focus !== 'fpChatTitle', '60: the chat sheet as it was, no dialog role, focus left where it was: ' + J(s));
  } finally { await sixty.close(); }
});

// ── Build 65: Native Settings ──────────────────────────────────────────────────────────────────────────────────────
const SHELL_NOTE = 'so this version shows the web Settings.';
const ST65 = (settings, more, tabs) => withPieces(Object.assign({ shell: '65', root: 'tabs' }, more || {}),
  { coach: piece({ live: true }), coachHome: piece({ live: true }), tabs: tabs || piece({ live: true }), settings: settings || piece({ live: true }) });
// [name, status, line, pill, the note's start and end, switch shown, Try again shown]
const SET_LINES = [
  ['iOS below 26, whatever else', ST65(OFF('needs', { needs: ['tabs'], canReset: true }), { root: 'classic' }, OFF('os')), 'Off: needs iOS 26 or later', 'Off',
    ['Native Settings needs the iPhone’s own tab bar, which needs iOS 26 or later, so on this iPhone the app shows its web Settings.'], false, false],
  ['the policy file', ST65(OFF('policy')), 'Off by the policy file', 'Off',
    ['The app’s remote switch has native Settings off for now. It comes back from the next launch after the switch does.'], true, false],
  ['a crash', ST65(OFF('crash', { why: 'settings marker', at: AT, canReset: true })), 'Off: the app closed with it open', 'Off',
    ['The app closed while native Settings was open (found today ', '), so this version of the app shows its web Settings. Nothing was lost.'], true, true],
  ['no hello', ST65(OFF('breaker', { trip: 'no-hello', at: AT, canReset: true })), 'Paused: no hello', 'Paused',
    ['The page didn’t check in with native Settings in time (today ', '), ' + SHELL_NOTE], true, true],
  ['failures', ST65(OFF('breaker', { trip: 'failures', at: AT, canReset: true })), 'Paused: calls kept failing', 'Paused',
    ['Calls between the page and native Settings failed several times in a row (today ', '), ' + SHELL_NOTE], true, true],
  ['this page build', ST65(OFF('page', { canReset: true })), 'Off: this version of the page doesn’t use it', 'Off',
    ['The page the app is running leaves native Settings out, so the app shows its web Settings. A newer page brings it back.'], true, true],
  ['the tab bar off', ST65(OFF('needs', { needs: ['tabs'] }), {}, OFF('policy')), 'Off: the native tab bar is off', 'Off',
    ['Native Settings needs the iPhone’s own tab bar. It comes back with it.'], true, false],
  ['on again, not yet up', ST65(piece()), 'Back from the next launch', 'Off', ['Native Settings is on again from the next time the app starts.'], true, false],
  ['nothing fits', ST65(OFF('gone')), 'Not available now · the app shows its web Settings', 'Off', null, true, false],
];
const SET_READ = `window.__set = () => ({ row: ['fp-set-sub', 'fp-set-pill'].map((id) => { const e = document.getElementById(id); return e && e.textContent; }), head: __txt('#fpSetHead'), note: (() => { const h = document.getElementById('fpSetHead'), n = h && h.nextElementSibling; return n ? n.textContent : null; })(),
    sw: __txt('#fp-set-switch'), retry: __txt('#fp-set-retry') });
  window.__open = async () => { openNativeSettingsSheet(); await __until(() => !_fpChat.busy); await __w(0); return __set(); };`;
const near = (got, want) => (want ? !!got && got.indexOf(want[0]) === 0 && (want.length < 2 ? got === want[0] : got.slice(-want[1].length) === want[1]) : got === null);
const SW_ON = 'Native Settings Uses the iPhone’s own Settings screen whenever it can On', SW_OFF = 'Native Settings Off on this iPhone · the app shows its web Settings Off';

serial('build 65: the Native Settings row stands after the Native tab bar\'s, only under a binary with the piece; every state of the shell\'s reads its line, pill and note, with the switch and Try again where it has them', async () => {
  const app = await pageBoot('tabs65web', { init: SET_READ });
  try {
    await ready(app);
    const out = await ev(app, async (LINES) => {
      const r = { lines: [] };
      for (const [name, st] of LINES) { await __again(st); const s = await __open(); closeNativeSettingsSheet(); r.lines.push([name, s]); }
      const rows = [...document.querySelectorAll('.settings-row')], i = rows.findIndex((x) => x.id === 'fp-set-row');
      r.around = [rows[i - 1].id, rows[i].querySelector('.settings-row-title').textContent, rows[i + 1].querySelector('.settings-row-title').textContent];
      return r;
    }, SET_LINES);
    SET_LINES.forEach(([name, , line, pill, note, sw, retry], i) => {
      const g = out.lines[i][1];
      assert(J(g.row) === J([line, pill]) && g.head === line && near(g.note, note), name + ': ' + J(g));
      assert(g.sw === (sw ? SW_ON : null) && g.retry === (retry ? 'Try native Settings again Back from the next launch ›' : null), name + ', the switch and Try again: ' + J(g));
    });
    assert(J(out.around) === J(['fp-tabs-row', 'Native Settings', 'Error log']), 'its place: ' + J(out.around));
    // this iPhone's switch comes before the policy, a crash and the page build, and the sheet's words change with it
    const off = await ev(app, async (st) => { localStorage.setItem('kt_native_settings_off', '1'); await __again(st); const s = await __open(); closeNativeSettingsSheet(); return s; }, SET_LINES[2][1]);
    assert(J(off.row) === '["Off on this iPhone","Off"]' && off.note === 'Switched off on this iPhone. Turn it on to use the iPhone’s own Settings screen again.' && off.sw === SW_OFF, 'switched off: ' + J(off));
    // Try again, its words and what is reset; a failed one says so
    const again = await ev(app, async (st) => {
      localStorage.removeItem('kt_native_settings_off'); await __again(st); await __open();
      const n = __fpShell.of('reset').length; __fpShell.refuse.reset = 'no'; document.getElementById('fp-set-retry').click(); await __w(60);
      const failed = __toast(); delete __fpShell.refuse.reset;
      document.getElementById('fp-set-retry').click(); await __w(60);
      const r = { failed, toast: __toast(), reset: __fpShell.of('reset').slice(n).map((x) => x.screen), after: __set() };
      closeNativeSettingsSheet(); return r;
    }, SET_LINES[2][1]);
    assert(again.failed === 'Couldn’t turn it back on — no' && again.toast === 'Native Settings is back from the next launch' && again.reset.every((x) => x === 'settings') && again.reset.length >= 1
      && again.after.row[0] === 'Back from the next launch' && again.after.head === 'Back from the next launch' && again.after.retry === null, 'Try again: ' + J(again));
    const sheet = await ev(app, async () => { await __open(); const o = document.getElementById('fpSetOverlay'), d = o.querySelector('.kt-sheet');
      return { title: __txt('#fpSetTitle'), text: o.innerText.replace(/\s+/g, ' '), role: d.getAttribute('role'), by: d.getAttribute('aria-labelledby'), focus: document.activeElement.id, checks: document.querySelectorAll('#fpSetBody #fp-policy-check').length }; });
    assert(sheet.title === 'Native Settings' && sheet.role === 'dialog' && sheet.by === 'fpSetTitle' && sheet.focus === 'fpSetTitle' && sheet.checks === 1
      && sheet.text.indexOf('Settings drawn by the iPhone. The app works the same either way: its web Settings shows whenever the native one is off. NATIVE SETTINGS') > 0
      && sheet.text.indexOf('Check the switches now') < sheet.text.indexOf('SAFETY') && /Left its window while open/.test(sheet.text), 'the sheet: ' + J(sheet));
  } finally { await app.close(); }
  for (const shell of ['tabs63', 'tabs', 'coach', 'inert']) {
    const old = await pageBoot(shell);
    try {
      await ready(old);
      const r = await ev(old, async () => { await __again(); openNativeSettingsSheet(); return { row: !!document.getElementById('fp-set-row'), sheet: !!document.getElementById('fpSetOverlay'), text: /Native Settings/.test(document.getElementById('screen').textContent) }; });
      assert(!r.row && !r.sheet && !r.text, shell + ': no row and no sheet: ' + J(r));
    } finally { await old.close(); }
  }
});

serial('build 65: the switch acts at once both ways, with its web sheet open too; what the page itself knows: live, a refused present, a broken model, the tab bar gone, FP_SETTINGS false, before hello, no status', async () => {
  const at = (app) => ev(app, () => ({ up: _fpSetUp(), visit: _fpVisit(), key: localStorage.getItem('kt_native_settings_off'), said: __fpShell.of('toast').map((t) => t.text).pop() || null, web: __toast() }));
  let app = await pageBoot('tabs65', { init: SET_READ });
  try {
    await ready(app);
    await ev(app, () => { switchTab('settings'); }); await app.page.waitForTimeout(80);
    let s = await ev(app, () => __open()), a = await at(app);
    assert(J(s.row) === J(['On · the iPhone’s own Settings screen', 'On']) && s.note === 'The iPhone draws Settings and its pages.' && s.sw === SW_ON && s.retry === null && a.up && a.visit, 'live: ' + J([s, a]));
    await ev(app, () => document.getElementById('fp-set-switch').click()); await app.page.waitForTimeout(80);
    s = await ev(app, () => __set()); a = await at(app);
    assert(J(s.row) === '["Off on this iPhone","Off"]' && s.head === 'Off on this iPhone' && s.sw === SW_OFF && !a.up && !a.visit && a.key === '1' && a.web === 'Native Settings off', 'off at once: ' + J([s, a]));
    await ev(app, () => document.getElementById('fp-set-switch').click()); await app.page.waitForTimeout(80);
    s = await ev(app, () => __set()); a = await at(app);
    assert(s.head === 'On · the iPhone’s own Settings screen' && s.sw === SW_ON && a.up && a.visit && a.key === null && a.said === 'Native Settings on', 'on again at once, a visit over the new list: ' + J([s, a]));
    // three quick taps end where the last one put it
    await ev(app, () => { for (let i = 0; i < 3; i++) document.getElementById('fp-set-switch').click(); }); await app.page.waitForTimeout(80);
    s = await ev(app, () => __set()); a = await at(app);
    assert(s.head === 'Off on this iPhone' && !a.up && a.key === '1' && await ev(app, () => __fpShell.state().scene.settings) === 'web', 'three taps: ' + J([s, a]));
    // switched on, and the shell refuses it: the open sheet says so
    await ev(app, () => { const P = Capacitor.Plugins.TrovoShell, was = P.present; P.present = (x) => (x.screen === 'settings' ? Promise.reject(new Error('no-model: refused by the spec')) : was(x)); document.getElementById('fp-set-switch').click(); });
    await app.page.waitForTimeout(100);
    s = await ev(app, () => __set());
    assert(J(s.row) === J(['Paused: it couldn’t open · back from the next launch', 'Paused']) && s.head === s.row[0] && s.note === 'The iPhone didn’t open native Settings this time, so the app shows its web Settings until it starts again.', 'refused: ' + J(s));
  } finally { await app.close(); }
  const one = async (what, opts, doing, line, pill, note) => {
    app = await pageBoot('tabs65', Object.assign({}, opts, { init: SET_READ + (opts.init || '') }));
    try {
      await app.page.waitForFunction(() => typeof render === 'function' && window._fp && _fp.tabs.mode, null, { timeout: 15000 });
      if (!/hello/i.test(what)) await ready(app);
      await ev(app, doing); await app.page.waitForTimeout(80);
      const s = await ev(app, async () => { await __again(); return __open(); });
      assert(J(s.row) === J([line, pill]) && s.head === line && s.note === note, what + ': ' + J(s));
    } finally { await app.close(); }
  };
  await one('a broken model', {}, () => { switchTab('settings'); window._settingsModel = () => { throw new Error('broken'); }; render(); }, 'Paused: it couldn’t be drawn · back from the next launch', 'Paused',
    'Settings couldn’t be drawn natively this time, so the app shows its web Settings until it starts again.');
  await one('the tab bar gone', {}, () => __fpShell.fallBack('switch'), 'Off: the native tab bar is off', 'Off', 'Native Settings needs the iPhone’s own tab bar. It comes back with it.');
  await one('the page leaves the tab bar', {}, () => _fpTabsLeave('malformed', true), 'Off: the native tab bar is off', 'Off', 'Native Settings needs the iPhone’s own tab bar. It comes back with it.');
  await one('FP_SETTINGS false', { init: 'Object.defineProperty(window, "FP_SETTINGS", { configurable: true, get: function () { return false; }, set: function () {} });' }, () => {}, 'Off: this version of the page doesn’t use it', 'Off',
    'The page the app is running leaves native Settings out, so the app shows its web Settings. A newer page brings it back.');
  await one('before hello', { init: 'window.__fpShellHelloSilent = true;' }, () => {}, 'Starting…', 'Off', null);
  await one('screens.off, on again since', {}, () => FPScreens.call('screens.off', { screen: 'settings', why: 'policy' }), 'Back from the next launch', 'Off', 'Native Settings is on again from the next time the app starts.');
  app = await pageBoot('tabs65web', { init: SET_READ });
  try {
    await ready(app);
    const s = await ev(app, async () => { Capacitor.Plugins.TrovoShell.status = () => new Promise(() => {}); _fpChat.st = null; switchTab('settings'); await __w(40); return __set().row; });
    assert(J(s) === '["Checking native Settings…","Off"]', 'no status: ' + J(s));
  } finally { await app.close(); }
});

// ── Build 66: Native Progress ──────────────────────────────────────────────────────────────────────────────────────
// The same row and sheet with Progress' name and words; the states are Settings' (above), each word of it about Progress.
const ST66 = (progress, more, tabs) => { const s = ST65(null, more, tabs); s.shell = '66'; s.screens.progress = progress || piece({ live: true }); return s; };
const PRG_LINES = [
  ['iOS below 26, whatever else', ST66(OFF('needs', { needs: ['tabs'], canReset: true }), { root: 'classic' }, OFF('os')), 'Off: needs iOS 26 or later', 'Off',
    ['Native Progress needs the iPhone’s own tab bar, which needs iOS 26 or later, so on this iPhone the app shows its web Progress.'], false, false],
  ['the policy file', ST66(OFF('policy')), 'Off by the policy file', 'Off',
    ['The app’s remote switch has native Progress off for now. It comes back from the next launch after the switch does.'], true, false],
  ['a crash', ST66(OFF('crash', { why: 'progress marker', at: AT, canReset: true })), 'Off: the app closed with it open', 'Off',
    ['The app closed while native Progress was open (found today ', '), so this version of the app shows its web Progress. Nothing was lost.'], true, true],
  ['no hello', ST66(OFF('breaker', { trip: 'no-hello', at: AT, canReset: true })), 'Paused: no hello', 'Paused',
    ['The page didn’t check in with native Progress in time (today ', '), so this version shows the web Progress.'], true, true],
  ['failures', ST66(OFF('breaker', { trip: 'failures', at: AT, canReset: true })), 'Paused: calls kept failing', 'Paused',
    ['Calls between the page and native Progress failed several times in a row (today ', '), so this version shows the web Progress.'], true, true],
  ['this page build', ST66(OFF('page', { canReset: true })), 'Off: this version of the page doesn’t use it', 'Off',
    ['The page the app is running leaves native Progress out, so the app shows its web Progress. A newer page brings it back.'], true, true],
  ['the tab bar off', ST66(OFF('needs', { needs: ['tabs'] }), {}, OFF('policy')), 'Off: the native tab bar is off', 'Off',
    ['Native Progress needs the iPhone’s own tab bar. It comes back with it.'], true, false],
  ['on again, not yet up', ST66(piece()), 'Back from the next launch', 'Off', ['Native Progress is on again from the next time the app starts.'], true, false],
  ['nothing fits', ST66(OFF('gone')), 'Not available now · the app shows its web Progress', 'Off', null, true, false],
];
const PRG_READ = SET_READ.replace(/fp-set-/g, 'fp-prg-').replace(/fpSetHead/g, 'fpPrgHead').replace('openNativeSettingsSheet', 'openNativeProgressSheet');
const PRG_ON = 'Native Progress Uses the iPhone’s own Progress screen whenever it can On', PRG_OFF = 'Native Progress Off on this iPhone · the app shows its web Progress Off';

serial('build 66: the Native Progress row right after Native Settings\', only under a binary with the piece; every state\'s line, pill, note, switch and Try again (progress alone) in the web sheet, and the same line and value in native Settings with its own page', async () => {
  const app = await pageBoot('tabs66web', { init: PRG_READ });
  try {
    await ready(app);
    const out = await ev(app, async (LINES) => {
      const r = { lines: [] };
      for (const [name, st] of LINES) { await __again(st); const s = await __open(); closeNativeProgressSheet(); r.lines.push([name, s]); }
      const rows = [...document.querySelectorAll('.settings-row')], i = rows.findIndex((x) => x.id === 'fp-prg-row');
      r.around = [rows[i - 1].id, rows[i].querySelector('.settings-row-title').textContent, rows[i + 1].querySelector('.settings-row-title').textContent];
      return r;
    }, PRG_LINES);
    PRG_LINES.forEach(([name, , line, pill, note, sw, retry], i) => {
      const g = out.lines[i][1];
      assert(J(g.row) === J([line, pill]) && g.head === line && near(g.note, note), name + ': ' + J(g));
      assert(g.sw === (sw ? PRG_ON : null) && g.retry === (retry ? 'Try native Progress again Back from the next launch ›' : null), name + ', the switch and Try again: ' + J(g));
    });
    assert(J(out.around) === J(['fp-set-row', 'Native Progress', 'Error log']), 'its place: ' + J(out.around));
    const again = await ev(app, async (st) => {
      await __again(st); await __open(); const n = __fpShell.of('reset').length; document.getElementById('fp-prg-retry').click(); await __w(60);
      const o = document.getElementById('fpPrgOverlay'), d = o.querySelector('.kt-sheet');
      return { toast: __fpShell.of('toast').map((x) => x.text).pop(), reset: __fpShell.of('reset').slice(n), title: __txt('#fpPrgTitle'), role: d.getAttribute('role'), by: d.getAttribute('aria-labelledby'), focus: document.activeElement.id, text: o.innerText.replace(/\s+/g, ' ') };
    }, PRG_LINES[2][1]);
    assert(again.toast === 'Native Progress is back from the next launch' && J(again.reset) === '[{"screen":"progress"}]', 'Try again: ' + J(again));
    assert(again.title === 'Native Progress' && again.role === 'dialog' && again.by === 'fpPrgTitle' && again.focus === 'fpPrgTitle'
      && again.text.indexOf('Progress drawn by the iPhone. The app works the same either way: its web Progress shows whenever the native one is off. NATIVE PROGRESS') > 0, 'the sheet: ' + J(again));
  } finally { await app.close(); }
  const live = await pageBoot('tabs66', { init: PRG_READ });
  try {
    await ready(live);
    await ev(live, () => { switchTab('settings'); }); await live.page.waitForTimeout(80);
    const row = () => ev(live, () => { const m = _settingsModel(0), x = m.sections.reduce((a, s) => a.concat(s.rows), []), i = x.findIndex((r) => r.id === 'about.progress'), p = m.pages.filter((q) => q.id === 'nativeprogress')[0];
      return { after: x[i - 1].id, title: x[i].title, sub: x[i].sub || '', value: x[i].value, page: x[i].page, rows: p.sections.reduce((a, s) => a.concat(s.rows), []).map((r) => r.id), on: _fpUp('progress'), web: document.getElementById('fp-prg-sub').textContent }; });
    let r = await row();
    assert(J(r) === J({ after: 'about.set', title: 'Native Progress', sub: '', value: 'On', page: 'nativeprogress', rows: r.rows, on: true, web: 'On · the iPhone’s own Progress screen' })
      && ['nativeprogress.switch', 'nativeprogress.note', 'nativeprogress.check'].every((x) => r.rows.indexOf(x) >= 0) && r.rows.indexOf('nativeprogress.retry') < 0, 'in native Settings: ' + J(r));
    const act = (value) => ev(live, async (value) => { const n = __fpShell.calls.length, a = await FPScreens.call('settings.act', { id: 'nativeprogress.switch', value }); await __w(80); return [a, localStorage.getItem('kt_native_progress_off'), __fpShell.calls.slice(n).filter((c) => /^(present|dismiss)$/.test(c[0])).map((c) => c[0] + ' ' + c[1].screen), __fpShell.of('toast').map((t) => t.text).pop()]; }, value);
    r = await act('off'); assert(J(r) === '[{"ok":true},"1",["dismiss progress"],"Native Progress off"]', 'off there: ' + J(r));
    r = await row(); assert(r.value === 'Off' && r.sub === '' && !r.on && r.web === 'Off on this iPhone', 'its row then: ' + J(r));
    r = await act('on'); assert(J(r) === '[{"ok":true},null,["present progress"],"Native Progress on"]', 'and on: ' + J(r));
    r = await ev(live, () => __open()); assert(r.head === 'On · the iPhone’s own Progress screen' && r.sw === PRG_ON && r.note === 'The iPhone draws Progress and its pages.', 'the web sheet, live: ' + J(r));
    r = await ev(live, async () => { document.getElementById('fp-prg-switch').click(); await __w(60); return [__set().head, __set().sw, _fpUp('progress'), _fpUp('settings')]; });
    assert(J(r) === J(['Off on this iPhone', PRG_OFF, false, true]), 'its switch: ' + J(r));
  } finally { await live.close(); }
  for (const shell of ['tabs65', 'tabs63', 'inert']) {
    const old = await pageBoot(shell);
    try {
      await ready(old);
      const r = await ev(old, async () => { await __again(); openNativeProgressSheet(); return [!!document.getElementById('fp-prg-row'), !!document.getElementById('fpPrgOverlay'), /Native Progress/.test(document.getElementById('screen').textContent), /nativeprogress|about\.progress/.test(JSON.stringify(_settingsModel(0)))]; });
      assert(J(r) === '[false,false,false,false]', shell + ': nothing of it: ' + J(r));
    } finally { await old.close(); }
  }
});

// ── Build 67: Native Log ────────────────────────────────────────────────────────────────────────────────────────────
// And with Log's name and words; the states are Settings' (above), each word of it about Log.
const ST67 = (log, more, tabs) => { const s = ST65(null, more, tabs); s.shell = '67'; s.screens.log = log || piece({ live: true }); return s; };
const LOG_LINES = [
  ['iOS below 26, whatever else', ST67(OFF('needs', { needs: ['tabs'], canReset: true }), { root: 'classic' }, OFF('os')), 'Off: needs iOS 26 or later', 'Off',
    ['Native Log needs the iPhone’s own tab bar, which needs iOS 26 or later, so on this iPhone the app shows its web Log.'], false, false],
  ['the policy file', ST67(OFF('policy')), 'Off by the policy file', 'Off',
    ['The app’s remote switch has native Log off for now. It comes back from the next launch after the switch does.'], true, false],
  ['a crash', ST67(OFF('crash', { why: 'log marker', at: AT, canReset: true })), 'Off: the app closed with it open', 'Off',
    ['The app closed while native Log was open (found today ', '), so this version of the app shows its web Log. Nothing was lost.'], true, true],
  ['no hello', ST67(OFF('breaker', { trip: 'no-hello', at: AT, canReset: true })), 'Paused: no hello', 'Paused',
    ['The page didn’t check in with native Log in time (today ', '), so this version shows the web Log.'], true, true],
  ['failures', ST67(OFF('breaker', { trip: 'failures', at: AT, canReset: true })), 'Paused: calls kept failing', 'Paused',
    ['Calls between the page and native Log failed several times in a row (today ', '), so this version shows the web Log.'], true, true],
  ['this page build', ST67(OFF('page', { canReset: true })), 'Off: this version of the page doesn’t use it', 'Off',
    ['The page the app is running leaves native Log out, so the app shows its web Log. A newer page brings it back.'], true, true],
  ['the tab bar off', ST67(OFF('needs', { needs: ['tabs'] }), {}, OFF('policy')), 'Off: the native tab bar is off', 'Off',
    ['Native Log needs the iPhone’s own tab bar. It comes back with it.'], true, false],
  ['on again, not yet up', ST67(piece()), 'Back from the next launch', 'Off', ['Native Log is on again from the next time the app starts.'], true, false],
  ['nothing fits', ST67(OFF('gone')), 'Not available now · the app shows its web Log', 'Off', null, true, false],
];
const LOG_READ = SET_READ.replace(/fp-set-/g, 'fp-log-').replace(/fpSetHead/g, 'fpLogHead').replace('openNativeSettingsSheet', 'openNativeLogSheet');
const LOG_ON = 'Native Log Uses the iPhone’s own Log screen whenever it can On', LOG_OFF = 'Native Log Off on this iPhone · the app shows its web Log Off';

serial('build 67: the Native Log row right after Native Progress\', only under a binary with the piece; every state\'s line, pill, note, switch and Try again (log alone) in the web sheet, and the same line and value in native Settings with its own page', async () => {
  const app = await pageBoot('tabs67web', { init: LOG_READ });
  try {
    await ready(app);
    const out = await ev(app, async (LINES) => {
      const r = { lines: [] };
      for (const [name, st] of LINES) { await __again(st); const s = await __open(); closeNativeLogSheet(); r.lines.push([name, s]); }
      const rows = [...document.querySelectorAll('.settings-row')], i = rows.findIndex((x) => x.id === 'fp-log-row');
      r.around = [rows[i - 1].id, rows[i].querySelector('.settings-row-title').textContent, rows[i + 1].querySelector('.settings-row-title').textContent];
      return r;
    }, LOG_LINES);
    LOG_LINES.forEach(([name, , line, pill, note, sw, retry], i) => {
      const g = out.lines[i][1];
      assert(J(g.row) === J([line, pill]) && g.head === line && near(g.note, note), name + ': ' + J(g));
      assert(g.sw === (sw ? LOG_ON : null) && g.retry === (retry ? 'Try native Log again Back from the next launch ›' : null), name + ', the switch and Try again: ' + J(g));
    });
    assert(J(out.around) === J(['fp-prg-row', 'Native Log', 'Error log']), 'its place: ' + J(out.around));
    const again = await ev(app, async (st) => {
      await __again(st); await __open(); const n = __fpShell.of('reset').length; document.getElementById('fp-log-retry').click(); await __w(60);
      const o = document.getElementById('fpLogOverlay'), d = o.querySelector('.kt-sheet');
      return { toast: __fpShell.of('toast').map((x) => x.text).pop(), reset: __fpShell.of('reset').slice(n), title: __txt('#fpLogTitle'), role: d.getAttribute('role'), by: d.getAttribute('aria-labelledby'), focus: document.activeElement.id, text: o.innerText.replace(/\s+/g, ' ') };
    }, LOG_LINES[2][1]);
    assert(again.toast === 'Native Log is back from the next launch' && J(again.reset) === '[{"screen":"log"}]', 'Try again: ' + J(again));
    assert(again.title === 'Native Log' && again.role === 'dialog' && again.by === 'fpLogTitle' && again.focus === 'fpLogTitle'
      && again.text.indexOf('Log drawn by the iPhone. The app works the same either way: its web Log shows whenever the native one is off. NATIVE LOG') > 0, 'the sheet: ' + J(again));
  } finally { await app.close(); }
  const live = await pageBoot('tabs67', { init: LOG_READ });
  try {
    await ready(live);
    await ev(live, () => { switchTab('settings'); }); await live.page.waitForTimeout(80);
    const row = () => ev(live, () => { const m = _settingsModel(0), x = m.sections.reduce((a, s) => a.concat(s.rows), []), i = x.findIndex((r) => r.id === 'about.log'), p = m.pages.filter((q) => q.id === 'nativelog')[0];
      return { after: x[i - 1].id, title: x[i].title, sub: x[i].sub || '', value: x[i].value, page: x[i].page, rows: p.sections.reduce((a, s) => a.concat(s.rows), []).map((r) => r.id), on: _fpUp('log'), web: document.getElementById('fp-log-sub').textContent }; });
    let r = await row();
    assert(J(r) === J({ after: 'about.progress', title: 'Native Log', sub: '', value: 'On', page: 'nativelog', rows: r.rows, on: true, web: 'On · the iPhone’s own Log screen' })
      && ['nativelog.switch', 'nativelog.note', 'nativelog.check'].every((x) => r.rows.indexOf(x) >= 0) && r.rows.indexOf('nativelog.retry') < 0, 'in native Settings: ' + J(r));
    // a workout open: Log is the page's for as long as it is, and nothing is off
    const under = r; await ev(live, async () => { openDeckRunner('Push'); await __w(300); switchTab('settings'); await __w(150); }); r = await row();
    const words = await ev(live, () => { const s = _fpSetState('log'); return [s.line, s.pill, s.note]; });
    assert(J(r) === J(Object.assign({}, under, { on: false })) && J(words) === J(['On \u00b7 the iPhone\u2019s own Log screen', 'On', 'The iPhone draws Log and its pages.']), 'with a workout open: ' + J([r, words]));
    await ev(live, async () => { switchTab('log'); await __w(60); closeDeckRunner(); await __w(200); switchTab('settings'); await __w(80); });
    const act = (value) => ev(live, async (value) => { const n = __fpShell.calls.length, a = await FPScreens.call('settings.act', { id: 'nativelog.switch', value }); await __w(80); return [a, localStorage.getItem('kt_native_log_off'), __fpShell.calls.slice(n).filter((c) => /^(present|dismiss)$/.test(c[0])).map((c) => c[0] + ' ' + c[1].screen), __fpShell.of('toast').map((t) => t.text).pop()]; }, value);
    r = await act('off'); assert(J(r) === '[{"ok":true},"1",["dismiss log"],"Native Log off"]', 'off there: ' + J(r));
    r = await row(); assert(r.value === 'Off' && r.sub === '' && !r.on && r.web === 'Off on this iPhone', 'its row then: ' + J(r));
    r = await act('on'); assert(J(r) === '[{"ok":true},null,["present log"],"Native Log on"]', 'and on: ' + J(r));
    r = await ev(live, () => __open()); assert(r.head === 'On · the iPhone’s own Log screen' && r.sw === LOG_ON && r.note === 'The iPhone draws Log and its pages.', 'the web sheet, live: ' + J(r));
    r = await ev(live, async () => { document.getElementById('fp-log-switch').click(); await __w(60); return [__set().head, __set().sw, _fpUp('log'), _fpUp('settings')]; });
    assert(J(r) === J(['Off on this iPhone', LOG_OFF, false, true]), 'its switch: ' + J(r));
  } finally { await live.close(); }
  for (const shell of ['tabs66', 'tabs65', 'inert']) {
    const old = await pageBoot(shell);
    try {
      await ready(old);
      const r = await ev(old, async () => { await __again(); openNativeLogSheet(); return [!!document.getElementById('fp-log-row'), !!document.getElementById('fpLogOverlay'), /Native Log/.test(document.getElementById('screen').textContent), /nativelog|about\.log/.test(JSON.stringify(_settingsModel(0)))]; });
      assert(J(r) === '[false,false,false,false]', shell + ': nothing of it: ' + J(r));
    } finally { await old.close(); }
  }
});

// ── Build 68: the native workout ────────────────────────────────────────────────────────────────────────────────────
// The same row, sheet and page with words of its own: it is a thing of the Log's, not a tab, so its sentences say "the
// native workout", and it needs the native Log.
const ST68 = (workout, more, tabs, log) => { const s = ST67(log, more, tabs); s.shell = '68'; s.screens.workout = workout || piece({ live: true }); return s; };
const WK_LINES = [
  ['iOS below 26, whatever else', ST68(OFF('needs', { needs: ['log'], canReset: true }), { root: 'classic' }, OFF('os'), OFF('needs', { needs: ['tabs'] })), 'Off: needs iOS 26 or later', 'Off',
    ['The native workout needs the iPhone’s own tab bar, which needs iOS 26 or later, so on this iPhone the app shows its web workout.'], false, false],
  ['the policy file', ST68(OFF('policy')), 'Off by the policy file', 'Off',
    ['The app’s remote switch has the native workout off for now. It comes back from the next launch after the switch does.'], true, false],
  ['a crash', ST68(OFF('crash', { why: 'workout marker', at: AT, canReset: true })), 'Off: the app closed with it open', 'Off',
    ['The app closed while the native workout was open (found today ', '), so this version of the app shows its web workout. Nothing was lost.'], true, true],
  ['no hello', ST68(OFF('breaker', { trip: 'no-hello', at: AT, canReset: true })), 'Paused: no hello', 'Paused',
    ['The page didn’t check in with the native workout in time (today ', '), so this version shows the web workout.'], true, true],
  ['failures', ST68(OFF('breaker', { trip: 'failures', at: AT, canReset: true })), 'Paused: calls kept failing', 'Paused',
    ['Calls between the page and the native workout failed several times in a row (today ', '), so this version shows the web workout.'], true, true],
  ['this page build', ST68(OFF('page', { canReset: true })), 'Off: this version of the page doesn’t use it', 'Off',
    ['The page the app is running leaves the native workout out, so the app shows its web workout. A newer page brings it back.'], true, true],
  ['the native Log off by the policy file', ST68(OFF('needs', { needs: ['log'] }), {}, null, OFF('policy')), 'Off: the native Log is off', 'Off',
    ['The native workout opens over the native Log. It comes back with it.'], true, false],
  ['the tab bar off, and the Log with it', ST68(OFF('needs', { needs: ['log'] }), {}, OFF('policy'), OFF('needs', { needs: ['tabs'] })), 'Off: the native tab bar is off', 'Off',
    ['The native workout needs the iPhone’s own tab bar. It comes back with it.'], true, false],
  ['on again, not yet up', ST68(piece()), 'Back from the next launch', 'Off', ['The native workout is on again from the next time the app starts.'], true, false],
  ['nothing fits', ST68(OFF('gone')), 'Not available now · the app shows its web workout', 'Off', null, true, false],
];
const WK_READ = SET_READ.replace(/fp-set-/g, 'fp-wk-').replace(/fpSetHead/g, 'fpWkHead').replace('openNativeSettingsSheet', 'openNativeWorkoutSheet');
const WK_ON = 'Native workout Uses the iPhone’s own workout screen whenever it can On', WK_OFF = 'Native workout Off on this iPhone · the app shows its web workout Off';

serial('build 68: the Native workout row right after Native Log\'s, only under a binary with the piece; every state\'s line, pill, note, switch and Try again (workout alone) in the web sheet, and the same line and value in native Settings with its own page; its switch acts at once in the middle of a workout, both ways, and falls with the native Log\'s', async () => {
  const app = await pageBoot('tabs68web', { init: WK_READ });
  try {
    await ready(app);
    const out = await ev(app, async (LINES) => {
      const r = { lines: [] };
      for (const [name, st] of LINES) { await __again(st); const s = await __open(); closeNativeWorkoutSheet(); r.lines.push([name, s]); }
      const rows = [...document.querySelectorAll('.settings-row')], i = rows.findIndex((x) => x.id === 'fp-wk-row');
      r.around = [rows[i - 1].id, rows[i].querySelector('.settings-row-title').textContent, rows[i + 1].querySelector('.settings-row-title').textContent];
      return r;
    }, WK_LINES);
    WK_LINES.forEach(([name, , line, pill, note, sw, retry], i) => {
      const g = out.lines[i][1];
      assert(J(g.row) === J([line, pill]) && g.head === line && near(g.note, note), name + ': ' + J(g));
      assert(g.sw === (sw ? WK_ON : null) && g.retry === (retry ? 'Try the native workout again Back from the next launch ›' : null), name + ', the switch and Try again: ' + J(g));
    });
    assert(J(out.around) === J(['fp-log-row', 'Native workout', 'Error log']), 'its place: ' + J(out.around));
    const again = await ev(app, async (st) => {
      await __again(st); await __open(); const n = __fpShell.of('reset').length; document.getElementById('fp-wk-retry').click(); await __w(60);
      const o = document.getElementById('fpWkOverlay'), d = o.querySelector('.kt-sheet');
      return { toast: __fpShell.of('toast').map((x) => x.text).pop(), reset: __fpShell.of('reset').slice(n), title: __txt('#fpWkTitle'), role: d.getAttribute('role'), by: d.getAttribute('aria-labelledby'), focus: document.activeElement.id, text: o.innerText.replace(/\s+/g, ' ') };
    }, WK_LINES[2][1]);
    assert(again.toast === 'The native workout is back from the next launch' && J(again.reset) === '[{"screen":"workout"}]', 'Try again: ' + J(again));
    assert(again.title === 'Native workout' && again.role === 'dialog' && again.by === 'fpWkTitle' && again.focus === 'fpWkTitle'
      && again.text.indexOf('The workout, drawn by the iPhone. The app works the same either way: its web workout shows whenever the native one is off. NATIVE WORKOUT') > 0, 'the sheet: ' + J(again));
  } finally { await app.close(); }
  const live = await pageBoot('tabs68', { init: WK_READ });
  try {
    await ready(live);
    await ev(live, () => { switchTab('settings'); }); await live.page.waitForTimeout(80);
    const row = () => ev(live, () => { const m = _settingsModel(0), x = m.sections.reduce((a, s) => a.concat(s.rows), []), i = x.findIndex((r) => r.id === 'about.workout'), p = m.pages.filter((q) => q.id === 'nativeworkout')[0];
      return { after: x[i - 1].id, title: x[i].title, sub: x[i].sub || '', value: x[i].value, page: x[i].page, rows: p.sections.reduce((a, s) => a.concat(s.rows), []).map((r) => r.id + (r.kind === 'note' ? ' ' + r.text : '')), up: _fpUp('workout'), web: document.getElementById('fp-wk-sub').textContent }; });
    let r = await row();
    const ROWS = ['nativeworkout.switch', 'nativeworkout.note The workout, drawn by the iPhone. The web workout shows whenever it is off.', 'nativeworkout.check'];
    assert(J(r) === J({ after: 'about.log', title: 'Native workout', sub: '', value: 'On', page: 'nativeworkout', rows: ROWS, up: false, web: 'On · the iPhone’s own workout screen' }), 'none open, and on: ' + J(r));
    const words = () => ev(live, () => { const s = _fpSetState('workout'); return [s.line, s.pill, s.note]; });
    await ev(live, async () => { openDeckRunner('Push'); await __w(300); __fpShell.size('small'); await __w(60); if (currentTab !== 'settings') { __fpShell.tap('settings'); await __w(80); } }); r = await row();
    assert(r.up && r.value === 'On' && r.sub === '' && J(await words()) === J(['On · the iPhone’s own workout screen', 'On', 'The iPhone draws the workout, all of the screen or a small bar over the tab bar.']), 'one open: ' + J([r, await words()]));
    // in the middle of it: the page's own workout stands over Log, whose tab is the page's then
    const act = (value, id) => ev(live, async ([value, id]) => { const n = __fpShell.calls.length, a = await FPScreens.call('settings.act', { id, value }); await __w(120); return [a, localStorage.getItem('kt_native_workout_off'), __fpShell.calls.slice(n).filter((c) => /^(present|dismiss)$/.test(c[0])).map((c) => c[0] + ' ' + c[1].screen).sort(), __fpShell.of('toast').map((t) => t.text).pop(), runnerOpen]; }, [value, id || 'nativeworkout.switch']);
    r = await act('off'); assert(J(r) === '[{"ok":true},"1",["dismiss log","dismiss workout"],"Native workout off",true]', 'off in the middle: ' + J(r));
    r = await row(); assert(r.value === 'Off' && r.sub === '' && !r.up && r.web === 'Off on this iPhone', 'its row then: ' + J(r));
    r = await act('on'); assert(J(r) === '[{"ok":true},null,["present log","present workout"],"Native workout on",true]', 'and on: ' + J(r));
    // the native Log's own switch takes it along, and says why
    r = await act('off', 'nativelog.switch'); assert(J(r) === '[{"ok":true},null,["dismiss log","dismiss workout"],"Native Log off",true]', 'the Log off: ' + J(r));
    r = await row(); assert(r.value === 'Off' && r.sub === 'Off: the native Log is off' && r.web === 'Off: the native Log is off', 'and its reason: ' + J(r));
    r = await act('on', 'nativelog.switch'); assert(J(r) === '[{"ok":true},null,["present log","present workout"],"Native Log on",true]', 'the Log on: ' + J(r));
    r = await ev(live, () => __open()); assert(r.head === 'On · the iPhone’s own workout screen' && r.sw === WK_ON, 'the web sheet, live: ' + J(r));
    r = await ev(live, async () => { document.getElementById('fp-wk-switch').click(); await __w(80); return [__set().head, __set().sw, _fpUp('workout'), _fpUp('settings')]; });
    assert(J(r) === J(['Off on this iPhone', WK_OFF, false, true]), 'its switch: ' + J(r));
  } finally { await live.close(); }
  for (const shell of ['tabs67', 'tabs66', 'inert']) {
    const old = await pageBoot(shell);
    try {
      await ready(old);
      const r = await ev(old, async () => { await __again(); openNativeWorkoutSheet(); return [!!document.getElementById('fp-wk-row'), !!document.getElementById('fpWkOverlay'), /Native workout/.test(document.getElementById('screen').textContent), /nativeworkout|about\.workout/.test(JSON.stringify(_settingsModel(0)))]; });
      assert(J(r) === '[false,false,false,false]', shell + ': nothing of it: ' + J(r));
    } finally { await old.close(); }
  }
});

// ── Build 69: the native programme ──────────────────────────────────────────────────────────────────────────────────
// The same row, sheet and page once more. It is a page of the tab it was asked from: its switch presents and dismisses
// nothing, and it needs the tab bar alone.
const ST69 = (programme, more, tabs) => { const s = ST68(null, more, tabs); s.shell = '69'; s.screens.programme = programme || piece({ live: true }); return s; };
const PG_LINES = [
  ['iOS below 26, whatever else', ST69(OFF('needs', { needs: ['tabs'], canReset: true }), { root: 'classic' }, OFF('os')), 'Off: needs iOS 26 or later', 'Off',
    ['The native programme needs the iPhone’s own tab bar, which needs iOS 26 or later, so on this iPhone the app shows its web programme.'], false, false],
  ['the policy file', ST69(OFF('policy')), 'Off by the policy file', 'Off',
    ['The app’s remote switch has the native programme off for now. It comes back from the next launch after the switch does.'], true, false],
  ['a crash', ST69(OFF('crash', { why: 'programme marker', at: AT, canReset: true })), 'Off: the app closed with it open', 'Off',
    ['The app closed while the native programme was open (found today ', '), so this version of the app shows its web programme. Nothing was lost.'], true, true],
  ['failures', ST69(OFF('breaker', { trip: 'failures', at: AT, canReset: true })), 'Paused: calls kept failing', 'Paused',
    ['Calls between the page and the native programme failed several times in a row (today ', '), so this version shows the web programme.'], true, true],
  ['this page build', ST69(OFF('page', { canReset: true })), 'Off: this version of the page doesn’t use it', 'Off',
    ['The page the app is running leaves the native programme out, so the app shows its web programme. A newer page brings it back.'], true, true],
  ['the tab bar off', ST69(OFF('needs', { needs: ['tabs'] }), {}, OFF('policy')), 'Off: the native tab bar is off', 'Off',
    ['The native programme needs the iPhone’s own tab bar. It comes back with it.'], true, false],
  ['on again, not yet up', ST69(piece()), 'Back from the next launch', 'Off', ['The native programme is on again from the next time the app starts.'], true, false],
  ['nothing fits', ST69(OFF('gone')), 'Not available now · the app shows its web programme', 'Off', null, true, false],
];
const PG_READ = SET_READ.replace(/fp-set-/g, 'fp-pg-').replace(/fpSetHead/g, 'fpPgHead').replace('openNativeSettingsSheet', 'openNativeProgrammeSheet');
const PG_ON = 'Native programme Uses the iPhone’s own programme screen whenever it can On', PG_OFF = 'Native programme Off on this iPhone · the app shows its web programme Off';

serial('build 69: the Native programme row right after Native workout\'s, only under a binary with the piece; every state\'s line, pill, note, switch and Try again (programme alone) in the web sheet, and the same line and value in native Settings with its own page; its switch acts at once both ways and moves nothing on the glass', async () => {
  const app = await pageBoot('tabs69web', { init: PG_READ });
  try {
    await ready(app);
    const out = await ev(app, async (LINES) => {
      const r = { lines: [] };
      for (const [name, st] of LINES) { await __again(st); const s = await __open(); closeNativeProgrammeSheet(); r.lines.push([name, s]); }
      const rows = [...document.querySelectorAll('.settings-row')], i = rows.findIndex((x) => x.id === 'fp-pg-row');
      r.around = [rows[i - 1].id, rows[i].querySelector('.settings-row-title').textContent, rows[i + 1].querySelector('.settings-row-title').textContent];
      return r;
    }, PG_LINES);
    PG_LINES.forEach(([name, , line, pill, note, sw, retry], i) => {
      const g = out.lines[i][1];
      assert(J(g.row) === J([line, pill]) && g.head === line && near(g.note, note), name + ': ' + J(g));
      assert(g.sw === (sw ? PG_ON : null) && g.retry === (retry ? 'Try the native programme again Back from the next launch ›' : null), name + ', the switch and Try again: ' + J(g));
    });
    assert(J(out.around) === J(['fp-wk-row', 'Native programme', 'Error log']), 'its place: ' + J(out.around));
    const again = await ev(app, async (st) => {
      await __again(st); await __open(); const n = __fpShell.of('reset').length; document.getElementById('fp-pg-retry').click(); await __w(60);
      const o = document.getElementById('fpPgOverlay'), d = o.querySelector('.kt-sheet');
      return { toast: __fpShell.of('toast').map((x) => x.text).pop(), reset: __fpShell.of('reset').slice(n), title: __txt('#fpPgTitle'), role: d.getAttribute('role'), by: d.getAttribute('aria-labelledby'), focus: document.activeElement.id, text: o.innerText.replace(/\s+/g, ' ') };
    }, PG_LINES[2][1]);
    assert(again.toast === 'The native programme is back from the next launch' && J(again.reset) === '[{"screen":"programme"}]', 'Try again: ' + J(again));
    assert(again.title === 'Native programme' && again.role === 'dialog' && again.by === 'fpPgTitle' && again.focus === 'fpPgTitle'
      && again.text.indexOf('The programme, drawn by the iPhone. The app works the same either way: its web programme shows whenever the native one is off. NATIVE PROGRAMME') > 0, 'the sheet: ' + J(again));
  } finally { await app.close(); }
  const live = await pageBoot('tabs69', { init: PG_READ });
  try {
    await ready(live);
    await ev(live, () => { switchTab('settings'); }); await live.page.waitForTimeout(80);
    const row = () => ev(live, () => { const m = _settingsModel(0), x = m.sections.reduce((a, s) => a.concat(s.rows), []), i = x.findIndex((r) => r.id === 'about.programme'), p = m.pages.filter((q) => q.id === 'nativeprogramme')[0];
      return { after: x[i - 1].id, title: x[i].title, sub: x[i].sub || '', value: x[i].value, page: x[i].page, rows: p.sections.reduce((a, s) => a.concat(s.rows), []).map((r) => r.id + (r.kind === 'note' ? ' ' + r.text : '')), web: document.getElementById('fp-pg-sub').textContent }; });
    let r = await row();
    const ROWS = ['nativeprogramme.switch', 'nativeprogramme.note The programme, drawn by the iPhone. The web programme shows whenever it is off.', 'nativeprogramme.check'];
    assert(J(r) === J({ after: 'about.workout', title: 'Native programme', sub: '', value: 'On', page: 'nativeprogramme', rows: ROWS, web: 'On · the iPhone’s own programme screen' }), 'on: ' + J(r));
    const words = await ev(live, () => { const s = _fpSetState('programme'); return [s.line, s.pill, s.note]; });
    assert(J(words) === J(['On · the iPhone’s own programme screen', 'On', 'The iPhone draws your programme and what changes it.']), 'its words: ' + J(words));
    const act = (value) => ev(live, async (value) => { const n = __fpShell.calls.length, a = await FPScreens.call('settings.act', { id: 'nativeprogramme.switch', value }); await __w(120); return [a, localStorage.getItem('kt_native_programme_off'), __fpShell.calls.slice(n).filter((c) => /^(present|dismiss)$/.test(c[0])).length, __fpShell.of('toast').map((t) => t.text).pop(), _fpTabWanted('programme')]; }, value);
    r = await act('off'); assert(J(r) === '[{"ok":true},"1",0,"Native programme off",false]', 'off: ' + J(r));
    r = await row(); assert(r.value === 'Off' && r.sub === '' && r.web === 'Off on this iPhone', 'its row then: ' + J(r));
    r = await act('on'); assert(J(r) === '[{"ok":true},null,0,"Native programme on",true]', 'and on: ' + J(r));
    r = await ev(live, () => __open()); assert(r.head === 'On · the iPhone’s own programme screen' && r.sw === PG_ON, 'the web sheet, live: ' + J(r));
    r = await ev(live, async () => { document.getElementById('fp-pg-switch').click(); await __w(80); return [__set().head, __set().sw, _fpTabWanted('programme'), _fpUp('settings')]; });
    assert(J(r) === J(['Off on this iPhone', PG_OFF, false, true]), 'its switch: ' + J(r));
  } finally { await live.close(); }
  for (const shell of ['tabs68', 'tabs66', 'inert']) {
    const old = await pageBoot(shell);
    try {
      await ready(old);
      const r = await ev(old, async () => { await __again(); openNativeProgrammeSheet(); return [!!document.getElementById('fp-pg-row'), !!document.getElementById('fpPgOverlay'), /Native programme/.test(document.getElementById('screen').textContent), /nativeprogramme|about\.programme/.test(JSON.stringify(_settingsModel(0)))]; });
      assert(J(r) === '[false,false,false,false]', shell + ': nothing of it: ' + J(r));
    } finally { await old.close(); }
  }
});
