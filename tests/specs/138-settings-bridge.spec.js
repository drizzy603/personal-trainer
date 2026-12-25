// fp-spec: self-shelled
// 138: native Settings, the page's bridge to it (build 65; the rows and what they do are spec 137's).
// - The declaration: under the tabs65 flag hello names the four pieces whatever this iPhone's switch says, then the
//   Settings model and one present, or one dismiss; each change of the wish sends one more; a refused present, a model
//   that cannot be built, screens.off, the tab bar going and FP_SETTINGS leave the web Settings for the document; a
//   reload under it is taken over or dismissed. The Coach's switch and Settings' own do not touch each other.
// - Whose a toast and a question are, on every tab and in a visit (a page sheet over native Settings); the scene's mark
//   fp_set, and what is raised before hello under it.
// - The page is see-through (html.fp-under) exactly while Settings is the tab and native Settings is up: every frame of
//   every case is sampled as it is painted, and compared with the shell's side after each step; each web row opened and
//   closed (one sheets true, one false), each way out of a sheet to another tab, the switches and a reload under it.
// - What changes without a render reaches the model once and only on its tab; the places the page asks for (routes); the
//   two texts of the web Settings that build 65 changed; the key and a backup's text in no answer, model or log. (Its own
//   About row and sheet: spec 127.)
const { boot, assert, run } = require('../lib/harness');
const S = require('../lib/settings-states');

let _chain = Promise.resolve();
const only = process.env.FP138_ONLY ? new RegExp(process.env.FP138_ONLY) : null;
function serial(name, fn) {
  if (only && !only.test(name)) { process.exitCode = 1; return; }
  const prev = _chain;
  let done;
  _chain = new Promise((r) => { done = r; });
  run(name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const ev = (app, fn, arg) => app.page.evaluate(fn, arg);
const J = (x) => JSON.stringify(x);
const settle = (app, ms) => app.page.waitForTimeout(ms || 60);
const NAMES = ['coachHome', 'coach', 'settings', 'tabs'];
const KEY = 'sk-ant-api03-test';

// In the page, before its scripts. __msgs(from): what the shell heard from call i on that is Settings' (present,
// dismiss, model) as 'present settings'; __said(): the page's own toast on screen; __n(): the calls so far.
const INIT = `(() => {
  window.fetch = async (url, o) => (String(url).includes('anthropic')
    ? new Response(JSON.stringify({ id: 'm', type: 'message', role: 'assistant', content: [{ type: 'text', text: '{"message":"ok","actions":[]}' }], stop_reason: 'end_turn', usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200, headers: { 'content-type': 'application/json' } })
    : new Response('', { status: 404 }));
  window.__w = (ms) => new Promise((r) => setTimeout(r, ms));
  window.__n = () => __fpShell.calls.length;
  window.__msgs = (from, screen) => __fpShell.calls.slice(from || 0).filter((c) => ['present', 'dismiss', 'model'].indexOf(c[0]) >= 0 && c[1] && c[1].screen === (screen || 'settings'))
    .map((c) => c[0]);
  window.__toast = () => { const t = document.getElementById('toast'); return t.classList.contains('show') ? t.textContent : ''; };
  window.__web = () => !!document.querySelector('#screen .settings-group');
  // each frame, just before it is painted: is the page see-through exactly when it should be?
  window.__frames = 0; window.__bad = []; window.__first = null;
  const frame = () => {
    try {
      const on = document.documentElement.classList.contains('fp-under'), sc = document.getElementById('screen');
      if (window._fp && _fp.set && sc) {
        const up = _fp.tabs.mode && (_fp.set.wait === 'hello' || (!!_fp.shown.settings && _fp.set.wait === '')), want = currentTab === 'settings' && up;
        const unseen = getComputedStyle(sc).visibility === 'hidden';
        if (window.__first === null) window.__first = on;
        window.__frames++;
        if (on !== want || unseen !== want) window.__bad.push([window.__frames, currentTab, on, unseen, up]);
      }
    } catch (e) { window.__bad.push(String(e)); }
    requestAnimationFrame(frame);
  };
  requestAnimationFrame(frame);
})();`;
const pageBoot = (shell, o) => {
  o = o || {};
  return boot(Object.assign({ native: true, shell }, o, { init: INIT + (o.init || ''),
    seed: Object.assign({ kt_apikey: KEY, kt_coach_msgs: '[]' }, o.seed || {}) }));
};
// Hello answered, the morning card fetched and the declarations' answers in.
const ready = (app) => app.page.waitForFunction(() => window._fp && _fp.hello && typeof coachCardLoading !== 'undefined' && !coachCardLoading, null, { timeout: 15000 }).then(() => settle(app, 80));
const withPage = async (shell, o, fn) => { const app = await pageBoot(shell, o); try { await ready(app); await fn(app); } finally { await app.close(); } };
const off = (name) => 'Object.defineProperty(window, "' + name + '", { configurable: true, get: function () { return false; }, set: function () {} });';
const how = (app) => ev(app, () => ({ declared: _fp.declared.settings, shown: !!_fp.shown.settings, off: _fp.off.settings || '', up: _fpSetUp(), web: __web(),
  shell: __fpShell.state().scene ? __fpShell.state().scene.settings : null, tab: currentTab, coach: _fpCoachMode(), tabs: _fp.tabs.mode }));

// ── The declaration ──
serial('under tabs65 hello names the four pieces, then the Settings model goes and one present; renders with nothing new send nothing; this iPhone\'s switch off is one dismiss and on again the model and one present; the Native Coach switch leaves Settings native', async () => {
  await withPage('tabs65', {}, async (app) => {
    const out = await ev(app, async () => {
      const r = { hello: __fpShell.of('hello').map((h) => h.screens), first: __msgs() };
      const m = __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'settings')[0];
      r.model = m && JSON.parse(m[1].json); r.rev = m && m[1].rev;
      let n = __n(); for (let i = 0; i < 5; i++) { render(); await __w(10); } await __w(30); r.quiet = __msgs(n);
      n = __n(); toggleNativeChat(); await __w(60); r.coachOff = { mine: __msgs(n), coach: __msgs(n, 'coachHome') };
      n = __n(); toggleNativeChat(); await __w(60); r.coachOn = { mine: __msgs(n), coach: __msgs(n, 'coachHome') };
      n = __n(); localStorage.setItem('kt_native_settings_off', '1'); render(); render(); await __w(60); r.off = __msgs(n); r.offUp = _fpSetUp(); r.offCoach = _fpCoachMode();
      n = __n(); localStorage.removeItem('kt_native_settings_off'); render(); render(); await __w(60); r.on = __msgs(n); r.onUp = _fpSetUp();
      return r;
    });
    assert(J(out.hello) === J([NAMES]), 'hello: ' + J(out.hello));
    assert(J(out.first) === '["model","present"]' && out.model && out.model.v === 1 && out.model.title === 'Settings' && out.model.sections.length > 5 && out.model.rev === out.rev,
      'the model first, then one present: ' + J([out.first, out.rev]));
    assert(!out.quiet.length, 'five renders: nothing more: ' + J(out.quiet));
    assert(J(out.coachOff) === J({ mine: [], coach: ['dismiss'] }) && J(out.coachOn) === J({ mine: [], coach: ['model', 'present'] }), 'the Coach\'s switch is the Coach\'s: ' + J([out.coachOff, out.coachOn]));
    assert(J(out.off) === '["dismiss"]' && out.offUp === false && out.offCoach === 'native', 'switched off: one dismiss, the Coach stays: ' + J(out));
    assert(J(out.on) === '["model","present"]' && out.onUp === true, 'switched on again: ' + J(out.on));
  });
});

serial('this iPhone\'s switch off from the start: hello still names Settings, one dismiss goes and no model; FP_SETTINGS false: hello names three and nothing of Settings goes; the policy (tabs65web) and shells 61 to 63: nothing of Settings goes, the web Settings stands', async () => {
  await withPage('tabs65', { seed: { kt_native_settings_off: '1' } }, async (app) => {
    const h = await ev(app, () => ({ hello: __fpShell.of('hello').map((x) => x.screens), msgs: __msgs() }));
    assert(J(h) === J({ hello: [NAMES], msgs: ['dismiss'] }), 'switched off: ' + J(h));
    const s = await how(app);
    assert(s.declared === 'dismiss' && !s.up && s.shell === 'web' && s.coach === 'native', 'the Coach is native, Settings the web\'s: ' + J(s));
  });
  await withPage('tabs65', { init: off('FP_SETTINGS') }, async (app) => {
    const h = await ev(app, () => ({ hello: __fpShell.of('hello').map((x) => x.screens), msgs: __msgs() }));
    assert(J(h) === J({ hello: [['coachHome', 'coach', 'tabs']], msgs: [] }), 'FP_SETTINGS false: ' + J(h));
    const s = await how(app);
    assert(!s.up && s.shell === 'web' && s.coach === 'native' && s.tabs, 'only Settings is left out: ' + J(s));
  });
  for (const shell of ['tabs65web', 'tabs63', 'tabs', 'coach63', 'coach61', 'coach', 'inert61']) {
    await withPage(shell, {}, async (app) => {
      const r = await ev(app, async () => { switchTab('settings'); await __w(60); return { msgs: __msgs(), up: _fpSetUp(), web: __web(), cls: document.documentElement.className, mark: sessionStorage.getItem('fp_set') }; });
      assert(!r.msgs.length && !r.up && r.web && !/fp-under/.test(r.cls) && r.mark === null, shell + ': ' + J(r));
    });
  }
});

serial('what takes native Settings away for the document: a refused present (no second try), a model that cannot be built, screens.off, the shell\'s fallback and the page\'s own way out of tabs mode; each leaves the web Settings, the last three send no present after it', async () => {
  // refused: the shell says no to Settings' present only
  await withPage('tabs65', { seed: { kt_native_settings_off: '1' } }, async (app) => {
    const r = await ev(app, async () => {
      const P = Capacitor.Plugins.TrovoShell, was = P.present;
      P.present = (a) => (a.screen === 'settings' ? was({ screen: 'none' }) && Promise.reject(new Error('no-model: refused by the spec')) : was(a));
      switchTab('settings');
      const n = __n(); localStorage.removeItem('kt_native_settings_off'); render(); await __w(80);
      const first = __fpShell.calls.slice(n).filter((c) => c[1] && (c[1].screen === 'settings' || c[1].screen === 'none') && c[0] !== 'model').map((c) => c[0] + ' ' + c[1].screen);
      const k = __n(); render(); switchTab('log'); switchTab('settings'); await __w(60);
      return { first, again: __msgs(k) };
    });
    assert(J(r) === J({ first: ['present none', 'dismiss settings'], again: [] }), 'refused once, then its dismiss, never tried again: ' + J(r));
    const s = await how(app);
    assert(s.off === 'present' && !s.up && s.web && s.coach === 'native', 'the web Settings: ' + J(s));
  });
  // a no that comes after this iPhone's switch went off and on again belongs to the first present: the second one's yes stands
  await withPage('tabs65', { seed: { kt_native_settings_off: '1' } }, async (app) => {
    const r = await ev(app, async () => {
      const P = Capacitor.Plugins.TrovoShell, was = P.present; let no = null;
      P.present = (a) => (a.screen === 'settings' && !no ? new Promise((y, n) => { no = n; }) : was(a));
      switchTab('settings');
      const k = __n(), sw = (off) => { if (off) localStorage.setItem('kt_native_settings_off', '1'); else localStorage.removeItem('kt_native_settings_off'); render(); };
      sw(false); await __w(30); sw(true); await __w(30); sw(false); await __w(60);
      no(new Error('no-model: refused by the spec, late')); await __w(80);
      return __msgs(k).filter((m) => m !== 'model');
    });
    const s = await how(app);
    assert(J(r) === '["dismiss","present"]' && !s.off && s.up && s.declared === 'present', 'a late no to a present that was taken back: ' + J([r, s]));
  });
  await withPage('tabs65', {}, async (app) => {
    const r = await ev(app, async () => {
      switchTab('settings'); await __w(40);
      const n = __n(); window._settingsModel = () => { throw new Error('broken'); }; render(); await __w(80);
      return __msgs(n);
    });
    const s = await how(app);
    assert(J(r) === '["dismiss"]' && s.off === 'model' && !s.up && s.shell === 'web' && s.web, 'a broken model: one dismiss, the web Settings: ' + J([r, s]));
  });
  await withPage('tabs65', {}, async (app) => {
    const r = await ev(app, async () => {
      switchTab('settings'); await __w(40);
      const n = __n(), a = await FPScreens.call('screens.off', { screen: 'settings', why: 'policy' }); render(); await __w(60);
      return { a, msgs: __msgs(n), snap: await FPScreens.call('settings.snapshot', {}) };
    });
    const s = await how(app);
    assert(J(r) === J({ a: { ok: true }, msgs: [], snap: { ok: false, error: 'off' } }) && s.off === 'policy' && !s.up && s.web && s.tabs && s.coach === 'native', 'screens.off: ' + J([r, s]));
  });
  for (const way of ['shell', 'page']) {
    await withPage('tabs65', {}, async (app) => {
      const r = await ev(app, async (way) => {
        switchTab('settings'); await __w(40);
        const n = __n(); if (way === 'shell') await __fpShell.fallBack('policy'); else _fpTabsLeave('malformed', true); await __w(100); render(); await __w(40);
        return __msgs(n);
      }, way);
      const s = await how(app);
      assert(!r.length && s.off === (way === 'shell' ? 'needs' : 'tabs') && !s.up && s.web && !s.tabs && s.tab === 'settings', way + ' leaves tabs mode: ' + J([r, s]));
    });
  }
});

serial('a reload under native Settings: up names it and the page takes it over with no present, its snapshot answers from this document; one this iPhone switched off meanwhile is dismissed once; a page with FP_SETTINGS false leaves it out and the shell goes back to the web Settings', async () => {
  await withPage('tabs65', {}, async (app) => {
    await ev(app, () => { switchTab('settings'); });
    await settle(app, 80);
    await app.reload(); await ready(app);
    let r = await ev(app, () => ({ msgs: __msgs(), up: __fpShell.sent.filter((s) => /^settings\./.test(s[0])).map((s) => [s[0], s[2] && s[2].ok, s[2] && s[2].json ? JSON.parse(s[2].json).boot === _fpBoot : null]) }));
    let s = await how(app);
    assert(r.msgs.indexOf('present') < 0 && r.msgs.indexOf('dismiss') < 0 && J(r.up) === J([['settings.snapshot', true, true]]) && s.up && s.declared === 'present' && s.tab === 'settings', 'taken over: ' + J([r, s]));
    await ev(app, () => { localStorage.setItem('kt_native_settings_off', '1'); });
    await app.reload(); await ready(app);
    r = await ev(app, () => __msgs()); s = await how(app);
    assert(J(r) === '["dismiss"]' && !s.up && s.shell === 'web' && s.web, 'not wanted: one dismiss: ' + J([r, s]));
  });
  const app = await pageBoot('tabs65', { init: 'if (sessionStorage.getItem("__spec138off")) ' + off('FP_SETTINGS') });
  try {
    await ready(app);
    await ev(app, () => { switchTab('settings'); sessionStorage.setItem('__spec138off', '1'); });
    await settle(app, 60);
    await app.reload(); await ready(app);
    const r = await ev(app, () => __msgs()), s = await how(app);
    assert(!r.length && !s.up && s.shell === 'web' && s.web, 'left out by the page: ' + J([r, s]));
  } finally { await app.close(); }
});

// ── Covered, toasts, questions, and the scene's mark ──
// Where a toast and a question went: what the shell heard from call i on, the page's own toast, the page's own sheet.
const where = (app, fn, arg) => ev(app, async ({ fn, arg }) => {
  const n = __n();
  document.getElementById('toast').classList.remove('show');
  const r = await (0, eval)('(' + fn + ')')(arg);
  await __w(50);
  return { r, toasts: __fpShell.calls.slice(n).filter((c) => c[0] === 'toast').map((c) => c[1].text), asks: __fpShell.calls.slice(n).filter((c) => c[0] === 'confirm').map((c) => c[1].title),
    webToast: __toast(), webAsk: [...document.querySelectorAll('.kt-close-sheet-ttl')].map((e) => e.textContent), covered: _fpCovered() };
}, { fn: String(fn), arg });
const SHELL_SAYS = (r, what) => J([r.toasts, r.asks, r.webToast, r.webAsk]) === J([[what + ' toast'], [what + '?'], '', []]);
const PAGE_SAYS = (r, what) => J([r.toasts, r.asks, r.webToast, r.webAsk]) === J([[], [], what + ' toast', [what + '?']]);
const BOTH = (what) => { showToast(what + ' toast'); _ktConfirm({ title: what + '?', body: 'b', confirmLabel: 'Yes', onConfirm: () => { window.__yes = what; } }); };
const shutAsk = (app) => ev(app, () => { document.querySelectorAll('.kt-close-sheet').forEach((e) => e.remove()); });

serial('a toast and a question on native Settings are the shell\'s, on Log and Progress the page\'s; in a visit the toast is the shell\'s and the question the page\'s own sheet; Coach to Settings and back stays covered; a web Coach beside native Settings gets its own; the yes and an Undo from the shell run once', async () => {
  await withPage('tabs65', {}, async (app) => {
    let r = await where(app, BOTH, 'log');
    assert(PAGE_SAYS(r, 'log') && !r.covered, 'Log: ' + J(r));
    await shutAsk(app); await ev(app, () => switchTab('settings')); await settle(app);
    r = await where(app, BOTH, 'set');
    assert(SHELL_SAYS(r, 'set') && r.covered, 'native Settings: ' + J(r));
    r = await ev(app, async () => { const id = __fpShell.of('confirm').pop().id, a = [await FPScreens.call('confirm', { id, yes: true }), await FPScreens.call('confirm', { id, yes: true })]; await __w(20); return [a, window.__yes]; });
    assert(J(r) === J([[{ ok: true }, { ok: false, error: 'stale' }], 'set']), 'the yes: ' + J(r));
    r = await ev(app, async () => { let n = 0; showUndoToast('Gone', () => { n++; }); const t = __fpShell.of('toast').pop(), a = [await FPScreens.call('toast.undo', { id: t.undo }), await FPScreens.call('toast.undo', { id: t.undo })]; await __w(20); return [t.text, a, n]; });
    assert(J(r) === J(['Gone', [{ ok: true }, { ok: false, error: 'stale' }], 1]), 'Undo: ' + J(r));
    await ev(app, () => openThemeSheet()); await settle(app);
    r = await where(app, BOTH, 'visit');
    assert(J([r.toasts, r.asks, r.webToast, r.webAsk, r.covered]) === J([['visit toast'], [], '', ['visit?'], false]), 'in a visit: ' + J(r));
    await shutAsk(app); await ev(app, () => closeThemeSheet()); await settle(app);
    r = await where(app, BOTH, 'after');
    assert(SHELL_SAYS(r, 'after') && r.covered, 'after it: ' + J(r));
    r = await ev(app, async () => { const l = []; for (const t of ['coach', 'settings', 'coach', 'settings']) { switchTab(t); l.push(_fpCovered()); await __w(30); l.push(_fpCovered()); } switchTab('progress'); l.push(_fpCovered()); return l; });
    assert(J(r) === J([true, true, true, true, true, true, true, true, false]), 'Coach and Settings by turns: ' + J(r));
    r = await where(app, BOTH, 'progress');
    assert(PAGE_SAYS(r, 'progress'), 'Progress: ' + J(r));
    await shutAsk(app);
  });
  await withPage('tabs65', { seed: { kt_native_off: '1' } }, async (app) => {
    await ev(app, () => switchTab('settings')); await settle(app);
    const r = await where(app, (what) => { switchTab('coach'); showToast(what + ' toast'); _ktConfirm({ title: what + '?', onConfirm: () => {} }); }, 'web coach');
    assert(PAGE_SAYS(r, 'web coach'), 'Settings to a web Coach, in the same task: ' + J(r));
  });
});

serial('the scene\'s mark: there while native Settings is up whichever tab shows, gone when it is not; a boot on Settings with it is see-through and covered before hello, and what was asked then goes to the shell once hello has answered, to the page when Settings is not native any more, and to Log when the owner has gone there', async () => {
  const mark = (app) => ev(app, () => sessionStorage.getItem('fp_set'));
  await withPage('tabs65', {}, async (app) => {
    assert(await mark(app) === '1', 'on Log, native Settings up');
    await ev(app, () => { switchTab('settings'); localStorage.setItem('kt_native_settings_off', '1'); render(); });
    assert(await mark(app) === null, 'switched off');
    await ev(app, () => { localStorage.removeItem('kt_native_settings_off'); render(); }); await settle(app);
    assert(await mark(app) === '1', 'on again');
    await ev(app, () => __fpShell.fallBack('policy')); await settle(app);
    assert(await mark(app) === null, 'the tab bar gone');
  });
  // hello is held until the boot's own question and toast have come (a set delay was over before a busy Mac had looked)
  const late = async (how, then) => {
    const app = await pageBoot('tabs65', { init: 'if (sessionStorage.getItem("__late")) window.__fpShellHelloHold = true;' });
    try {
      await ready(app);
      await ev(app, () => { switchTab('settings'); }); await settle(app);
      await ev(app, (how) => { sessionStorage.setItem('__late', '1'); if (how === 'off') localStorage.setItem('kt_native_settings_off', '1'); }, how);
      await app.reload();
      const r = await ev(app, async (how) => {
        const see = () => document.documentElement.classList.contains('fp-under'), o = { hello: !!_fp.hello, under: see(), covered: _fpCovered() };
        showToast('boot toast'); showUndoToast('boot undo', () => { window.__undone = 1; }); _ktConfirm({ title: 'boot?', onConfirm: () => { window.__yes = 'boot'; } });
        o.early = [__fpShell.of('toast').length, __fpShell.of('confirm').length, __toast(), document.querySelectorAll('.kt-close-sheet').length];
        if (how === 'log') switchTab('log');
        for (let i = 0; i < 500 && !window.__fpShellHelloGo; i++) await __w(20);
        __fpShellHelloGo();
        for (let i = 0; i < 200 && !_fp.hello; i++) await __w(20);
        await __w(120);
        return Object.assign(o, { toasts: __fpShell.of('toast').map((t) => t.text), asks: __fpShell.of('confirm').map((c) => c.title), webToast: __toast(), webAsk: [...document.querySelectorAll('.kt-close-sheet-ttl')].map((e) => e.textContent), after: see(), tab: currentTab });
      }, how);
      assert(!r.hello && r.under && r.covered && J(r.early) === '[0,0,"",0]', how + ': before hello see-through, covered, nothing said yet: ' + J(r));
      then(r);
    } finally { await app.close(); }
  };
  await late('on', (r) => assert(J([r.toasts, r.asks, r.webToast, r.webAsk, r.after]) === J([['boot toast', 'boot undo'], ['boot?'], '', [], true]), 'to the shell once linked: ' + J(r)));
  await late('off', (r) => assert(J([r.toasts, r.asks, r.webToast, r.webAsk, r.after]) === J([[], [], 'boot undoUndo', ['boot?'], false]), 'not native any more: the page\'s: ' + J(r)));
  await late('log', (r) => assert(J([r.toasts, r.asks, r.webToast, r.webAsk, r.after, r.tab]) === J([[], [], 'boot undoUndo', ['boot?'], false, 'log']), 'gone to Log: the page\'s: ' + J(r)));
});

// ── The see-through page and the visit ──
// Every frame from the document's first is sampled just before it is painted: html.fp-under is on, and #screen unseen,
// exactly while Settings is the tab and native Settings is up (worked out here from the bridge's raw state, not by the
// page's own functions). step() then compares with the shell's side: its selected tab and its Settings slot.
const step = async (app, what) => {
  await settle(app, 60);
  const r = await ev(app, () => ({ frames: __frames, bad: __bad.slice(0, 3), n: __bad.length, cls: document.documentElement.classList.contains('fp-under'), s: __fpShell.state(), tab: currentTab }));
  assert(r.frames > 0 && !r.n, what + ': ' + r.n + ' of ' + r.frames + ' frames wrong: ' + J(r.bad));
  assert(r.cls === (r.s.live && r.s.scene.selected === 'settings' && r.s.scene.settings === 'native') && r.s.scene.selected === r.tab, what + ': the shell sees it otherwise: ' + J([r.cls, r.tab, r.s.scene.selected, r.s.scene.settings]));
  return r;
};
const now = new Date();
const STATES = S.states(now.getFullYear() + '-' + String(now.getMonth() + 1).padStart(2, '0') + '-' + String(now.getDate()).padStart(2, '0'));
// A boot in one of spec 137's states, on native Settings.
const onSettings = async (name, o) => {
  o = o || {};
  const st = STATES[name];
  const app = await boot({ native: true, shell: 'tabs65', seed: Object.assign({}, st.seed, o.seed || {}), page: o.page,
    init: INIT + S.init({ bare: st.bare, keep: Object.assign({}, st.seed, o.seed || {}) }) + (o.init || '') });
  await app.page.waitForFunction(() => window._fp && _fp.set.up, null, { timeout: 15000 });
  await ev(app, (after) => { switchTab('settings'); if (after) (0, eval)(after); }, st.after || '');
  await settle(app, 100);
  return app;
};
const sheets = (app, from) => ev(app, (from) => __fpShell.sheetsLog.slice(from).map((x) => x[1]), from);
const logged = (app) => ev(app, () => __fpShell.sheetsLog.length);
const openRow = async (app, id) => {
  const n = await logged(app);
  const a = await ev(app, (id) => FPScreens.call('settings.open', { id }), id);
  assert(J(a) === '{"ok":true}', id + ' opens: ' + J(a));
  await app.page.waitForFunction((n) => __fpShell.sheetsLog.length > n && !document.querySelector('.fp-hold'), n, { timeout: 5000 });
  return n;
};
// A sheet the native list opens no more (its row is a page of its own there), as a visit all the same.
const openSheet = async (app, fn) => {
  const n = await logged(app);
  await ev(app, (fn) => { window[fn](); }, fn);
  await app.page.waitForFunction((n) => __fpShell.sheetsLog.length > n && !document.querySelector('.fp-hold'), n, { timeout: 5000 });
  return n;
};
const press = (app, words) => ev(app, (words) => {
  const top = _fpSheetsNodes().pop(), b = [...top.querySelectorAll('button,[onclick]')].filter((e) => e.textContent.trim().indexOf(words) === 0 || e.getAttribute('aria-label') === words)[0];
  if (!b) throw new Error('no button ' + words + ' in ' + (top.id || top.className));
  b.click();
}, words);
const left = (app) => ev(app, () => _fpSheetsNodes().map((e) => e.id || e.className));

serial('every row that opens a web screen over native Settings: the page is see-through before, during and after, the overlay alone is seen, one sheets true and one false, covered again and no focus moved once its own close is pressed', async () => {
  const seen = [];
  for (const state of ['everyday', 'schedule', 'empty']) {
    const app = await onSettings(state);
    try {
      const rows = await ev(app, () => { const m = _settingsModel(0), l = []; m.sections.concat(...m.pages.map((p) => p.sections)).forEach((s) => s.rows.forEach((r) => { if (r.kind === 'web') l.push(r.id); })); return l; });
      for (const id of rows) {
        const what = state + ' ' + id;
        await step(app, what + ' before');
        const n = await openRow(app, id);
        const r = await ev(app, () => {
          const see = (e) => getComputedStyle(e).visibility === 'visible', top = _fpSheetsNodes();
          return { visit: _fpVisit(), covered: _fpCovered(), top: top.length, seen: top.every(see), rest: [...document.body.children].filter((e) => top.indexOf(e) < 0 && !/^(SCRIPT|STYLE)$/.test(e.tagName) && see(e) && getComputedStyle(e).display !== 'none').map((e) => e.id || e.className || e.tagName) };
        });
        assert(r.visit && !r.covered && r.top === 1 && r.seen && !r.rest.length, what + ': the overlay alone: ' + J(r));
        await step(app, what + ' open');
        await press(app, await ev(app, () => (_fpSheetsNodes()[0].id.indexOf('-view') > 0 ? 'Back to App' : 'Close')));
        await app.page.waitForFunction(() => !_fpSheetsNodes().length, null, { timeout: 5000 });
        await step(app, what + ' closed');
        const e = await ev(app, () => ({ covered: _fpCovered(), focus: document.activeElement === document.body, shell: __fpShell.state().doc.covered }));
        assert(J(await sheets(app, n)) === '[true,false]' && e.covered && e.focus && e.shell, what + ': one true, one false, covered, no focus moved: ' + J([await sheets(app, n), e]));
        seen.push(id.replace(/^day\..*build.*$/, 'day.build'));
      }
    } finally { await app.close(); }
  }
  const all = ['programme.routines', 'programme.library', 'day.build', 'coach.profile', 'about.how', 'about.privacy'];
  assert(all.every((x) => seen.indexOf(x) >= 0), 'each web row was opened: ' + J(all.filter((x) => seen.indexOf(x) < 0)));
});

serial('a move off native Settings is answered once the page is on the glass: with its third frame after it is whole again, by the bar, a link and the policy\'s off; at once on every other move, and within .15 s on a page that draws no frames', async () => {
  await withPage('tabs65', {}, async (app) => {
    const out = await ev(app, async () => {
      const html = document.documentElement, r = {};
      let gone = null;
      new MutationObserver(() => { if (gone === null && !html.classList.contains('fp-under')) gone = __frames; }).observe(html, { attributes: true, attributeFilter: ['class'] });
      const settings = async () => { await __fpShell.tap('settings'); await __w(80); };
      // how many frames were painted between the page being whole again and the shell's answer, and how long the answer took
      const go = async (f) => { gone = null; const n = __frames, t = performance.now(), a = await f(); return { a: JSON.stringify(a), n: gone === null ? null : __frames - gone, all: __frames - n, ms: Math.round(performance.now() - t) }; };
      await settings(); r.log = await go(() => __fpShell.tap('log'));
      await settings(); r.progress = await go(() => __fpShell.tap('progress'));
      await settings(); r.link = await go(() => __fpShell.select('log', 'deepLink'));
      r.other = await go(() => __fpShell.tap('progress')); r.into = await go(() => __fpShell.tap('settings')); await __w(80);
      const raf = window.requestAnimationFrame; window.requestAnimationFrame = (f) => (f.name === 'frame' ? raf(f) : 0);   // a page nobody sees (this spec's own count goes on)
      r.unseen = await go(() => __fpShell.tap('log')); window.requestAnimationFrame = raf;
      await settings(); r.off = await go(() => FPScreens.call('screens.off', { screen: 'settings', why: 'policy' })); r.web = __web();
      return r;
    });
    for (const [k, tab] of [['log', 'log'], ['progress', 'progress'], ['link', 'log']]) assert(out[k].n >= 3 && out[k].a === J({ ok: true, tab }), k + ': the answer waits for the third frame: ' + J(out));
    assert(out.other.n === null && out.into.n === null && out.other.all <= 1 && out.into.all <= 1, 'no wait on a move that uncovers nothing: ' + J(out));
    assert(out.unseen.a === '{"ok":true,"tab":"log"}' && out.unseen.ms >= 140 && out.unseen.ms < 1000, 'a page that draws nothing answers all the same: ' + J(out));
    assert(out.off.n >= 3 && out.off.a === '{"ok":true}' && out.web === true, 'the policy\'s off waits as well: ' + J(out));
  });
});

serial('leaving a visit by the sheet\'s own buttons: Build it to the Coach, Routines without a programme to Log and its starter, a restore from Programme history, Week by week; and by the bar or a link with the sheet left open: the new tab is the ordinary page at once, one sheets false for each visit, nothing left behind', async () => {
  let app = await onSettings('schedule');
  try {
    const id = await ev(app, () => { let x = ''; _settingsModel(0).pages.forEach((p) => p.sections.forEach((s) => s.rows.forEach((r) => { if (/\.build\./.test(r.id)) x = r.id; }))); return x; });
    let n = await openRow(app, id);
    await press(app, 'Ask the coach');
    await step(app, 'Build it, Ask the coach');
    let r = await ev(app, () => ({ tab: currentTab, chat: !!_fp.shown.coach }));
    assert(r.tab === 'coach' && r.chat && J(await sheets(app, n)) === '[true,false]' && !(await left(app)).length, 'on the Coach: ' + J([r, await sheets(app, n), await left(app)]));
    await ev(app, () => switchTab('settings')); await step(app, 'back on Settings');
    // the bar with the sheet still open: no visit on the new tab, the visit again on the way back
    n = await openRow(app, 'about.how');
    await ev(app, () => __fpShell.tap('progress'));
    await step(app, 'the bar to Progress');
    r = await ev(app, () => ({ visit: _fpVisit(), covered: _fpCovered(), screen: getComputedStyle(document.getElementById('screen')).visibility, bg: getComputedStyle(document.body).backgroundColor }));
    assert(!r.visit && !r.covered && r.screen === 'visible' && r.bg !== 'rgba(0, 0, 0, 0)' && J(await left(app)) === '["wf-view"]' && J(await sheets(app, n)) === '[true]', 'an ordinary page with the sheet over it: ' + J([r, await left(app)]));
    await ev(app, () => __fpShell.tap('settings')); await step(app, 'and back');
    assert(await ev(app, () => _fpVisit()), 'the visit again');
    await press(app, 'Back to App'); await step(app, 'closed');
    assert(J(await sheets(app, n)) === '[true,false]', 'one of each: ' + J(await sheets(app, n)));
    // the widget's link while a sheet is up
    n = await openRow(app, 'coach.profile');
    await ev(app, () => { __fpShell.select('log', 'deepLink'); _trovoOpen('trovo://start'); });
    await settle(app, 250);
    await step(app, 'trovo://start in a visit');
    assert(await ev(app, () => currentTab) === 'log', 'on Log');
  } finally { await app.close(); }
  app = await onSettings('empty');
  try {
    const n = await openRow(app, 'programme.routines');
    await press(app, 'Build a starter plan');
    await step(app, 'to the starter');
    assert(await ev(app, () => currentTab) === 'log' && J(await left(app)) === '["starterOverlay"]' && J(await sheets(app, n)) === '[true]', 'the starter over Log, one overlay for the other in one task: ' + J([await left(app), await sheets(app, n)]));
    await ev(app, () => { const o = document.getElementById('starterOverlay'); (o.querySelector('[aria-label="Close"]') || o.querySelector('button')).click(); });
    await step(app, 'the starter closed');
    assert(!(await left(app)).length && J(await sheets(app, n)) === '[true,false]', 'closed: ' + J([await left(app), await sheets(app, n)]));
  } finally { await app.close(); }
  app = await onSettings('everyday');
  try {
    let n = await openSheet(app, 'openRoutineArchiveModal');
    await press(app, 'Restore this programme'); await settle(app);
    assert(J(await ev(app, () => [...document.querySelectorAll('.kt-close-sheet-ttl')].map((e) => e.textContent))) === '["Restore this programme?"]', 'its question is the page\'s own');
    await press(app, 'Restore');
    await step(app, 'restored');
    let r = await ev(app, () => ({ toasts: __fpShell.of('toast').map((t) => t.text), web: __toast(), tab: currentTab, covered: _fpCovered() }));
    assert(r.tab === 'settings' && r.covered && r.toasts.indexOf('Programme restored') >= 0 && !r.web && !(await left(app)).length && J(await sheets(app, n)) === '[true,false]', 'the shell\'s toast, both sheets gone: ' + J([r, await left(app), await sheets(app, n)]));
    n = await openRow(app, 'programme.routines');
    await press(app, 'Week by week'); await step(app, 'Week by week');
    await press(app, 'Close'); await step(app, 'closed');
    assert(J(await sheets(app, n)) === '[true,false]' && !(await left(app)).length, 'one sheet for the other: one visit: ' + J(await sheets(app, n)));
    // a row that asks, answered yes on the iPhone, leaves for the Coach
    await ev(app, () => FPScreens.call('settings.act', { id: 'programme.new' })); await settle(app);
    await ev(app, () => FPScreens.call('confirm', { id: __fpShell.of('confirm').pop().id, yes: true }));
    await step(app, 'New programme');
    r = await ev(app, () => ({ tab: currentTab, toasts: __fpShell.of('toast').map((t) => t.text) }));
    assert(r.tab === 'coach' && r.toasts.pop() === 'Programme archived. Ask the Coach to build your new one', 'on the native Coach with its toast: ' + J(r));
  } finally { await app.close(); }
});

serial('the switches and a restart: the tab bar switched off from its sheet in a visit gives the ordinary page with that sheet still usable; native Settings off and on under an open sheet; a reload is see-through from its first frame with the mark and never without; the web Settings under it keeps its layout; both rooms', async () => {
  let app = await onSettings('everyday');
  try {
    await openSheet(app, 'openNativeTabsSheet');
    await press(app, 'Native tab bar');
    await settle(app, 150);
    let r = await ev(app, () => ({ n: __bad.length, bad: __bad.slice(0, 3), cls: document.documentElement.className, tab: currentTab, tabs: _fp.tabs.mode, web: getComputedStyle(document.querySelector('#screen .settings-group')).visibility, left: _fpSheetsNodes().map((e) => e.id), mark: sessionStorage.getItem('fp_set') }));
    assert(!r.n && !/fp-under|fp-tabs/.test(r.cls) && r.tab === 'settings' && !r.tabs && r.web === 'visible' && J(r.left) === '["fpTabsOverlay"]' && r.mark === null, 'the bar off: ' + J(r));
    await press(app, 'Close'); assert(!(await left(app)).length, 'its sheet closes');
  } finally { await app.close(); }
  for (const theme of ['heavyweight', 'dark']) {
    app = await onSettings('everyday', { seed: { kt_theme: theme } });
    try {
      let r = await ev(app, () => {
        const cs = (e, p) => getComputedStyle(e, p), clear = (e) => cs(e).backgroundColor === 'rgba(0, 0, 0, 0)' && cs(e).backgroundImage === 'none', out = {};
        const kids = () => [...document.body.children].filter((e) => !/^(SCRIPT|STYLE)$/.test(e.tagName) && !e.matches(_FP_COVER_SEL + ',#wf-view,#pp-view'));
        const all = () => kids().concat(...kids().map((e) => [...e.querySelectorAll('*')]));
        out.on = { clear: [document.documentElement, document.body, document.getElementById('app')].map(clear), before: cs(document.body, '::before').display, seen: all().filter((e) => cs(e).visibility !== 'hidden').length };
        const s = document.getElementById('screen'); s.scrollTop = 300; out.height = s.scrollHeight;
        switchTab('log'); out.log = { seen: cs(document.getElementById('screen')).visibility, bg: !clear(document.body), before: cs(document.body, '::before').display };
        switchTab('settings'); out.again = { seen: all().filter((e) => cs(e).visibility !== 'hidden').length, height: document.getElementById('screen').scrollHeight, display: cs(document.getElementById('app')).display };
        return out;
      });
      assert(J(r.on) === J({ clear: [true, true, true], before: 'none', seen: 0 }), theme + ': see-through, all of it, at once: ' + J(r));
      assert(r.log.seen === 'visible' && r.log.bg && r.log.before !== 'none' && r.again.seen === 0 && r.again.height === r.height && r.height > 1200 && r.again.display !== 'none', theme + ': the ordinary page on Log, and the web Settings laid out under the native one: ' + J(r));
      await step(app, theme + ' there and back');
      await ev(app, () => { openErrorLogSheet(); }); await settle(app, 80);
      await ev(app, () => { localStorage.setItem('kt_native_settings_off', '1'); render(); });
      await step(app, theme + ' native Settings off under a sheet');
      assert(!(await ev(app, () => _fpVisit())), 'no visit');
      await ev(app, () => { localStorage.removeItem('kt_native_settings_off'); render(); });
      await step(app, theme + ' and on again');
      assert(await ev(app, () => _fpVisit() && _fpSheetsNodes().length === 1), 'a visit over the new list');
      await ev(app, () => closeErrorLogSheet()); await step(app, theme + ' closed');
      await app.reload();
      await app.page.waitForFunction(() => window._fp && _fp.hello);
      r = await step(app, theme + ' reloaded with the mark');
      assert(r.cls && await ev(app, () => __first === true), theme + ': see-through from the first frame: ' + J([r, await ev(app, () => __first)]));
      await ev(app, () => { sessionStorage.removeItem('fp_set'); sessionStorage.removeItem('__fpShellMock'); });
      await app.reload();
      await app.page.waitForFunction(() => window._fp && _fp.hello);
      assert(await ev(app, () => __first === false), theme + ': without the mark an ordinary page first');
      await ev(app, () => { if (currentTab !== 'settings') switchTab('settings'); });
      await step(app, theme + ' and then see-through once the shell has taken it');
    } finally { await app.close(); }
  }
});

serial('the hold: an unanswered sheets lets the overlay go at 400 ms over native Settings and at 50 ms on Log, Progress and the web Settings; with reduced motion the sheet of a visit is seen at the answer', async () => {
  const app = await onSettings('everyday');
  try {
    await ev(app, () => { window.__fpShellSheetsSilent = true; });
    await app.page.clock.install();
    await app.page.clock.pauseAt(Date.now() + 60000);
    const held = () => ev(app, () => { const e = document.getElementById('themeSheetOverlay') || document.querySelector('.kt-sheet-overlay'); return [e.classList.contains('fp-hold'), getComputedStyle(e).opacity]; });
    for (const [tab, ms, off] of [['settings', 400], ['log', 50], ['progress', 50], ['settings', 50, true]]) {
      await ev(app, ({ tab, off }) => { if (off) { localStorage.setItem('kt_native_settings_off', '1'); render(); } switchTab(tab); openThemeSheet(); }, { tab, off });
      await app.page.clock.runFor(ms - 5);
      let h = await held();
      assert(h[0] && h[1] === '0', tab + ': still held at ' + (ms - 5) + ' ms: ' + J(h));
      await app.page.clock.runFor(10);
      h = await held();
      assert(!h[0], tab + ': let go by ' + (ms + 5) + ' ms: ' + J(h));
      await ev(app, () => { closeThemeSheet(); document.querySelectorAll('.kt-sheet-overlay').forEach((e) => e.remove()); });
      await app.page.clock.runFor(500);
    }
  } finally { await app.close(); }
  const calm = await onSettings('everyday', { page: { reducedMotion: 'reduce' } });
  try {
    await openRow(calm, 'coach.profile');
    await settle(calm, 60);
    const r = await ev(calm, () => { const e = _fpSheetsNodes()[0]; return [matchMedia('(prefers-reduced-motion: reduce)').matches, e.classList.contains('fp-hold'), getComputedStyle(e).opacity, getComputedStyle(e).visibility]; });
    assert(J(r) === '[true,false,"1","visible"]', 'reduced motion: ' + J(r));
    await step(calm, 'reduced motion');
  } finally { await calm.close(); }
});

// ── Models that change without a render, and the places the page asks for ──
serial('Copy in the Error log: the log is what is selected as it is copied, over native Settings and over the web one', async () => {
  for (const shell of ['tabs65', 'tabs63']) await withPage(shell, {}, async (app) => {
    const r = await ev(app, async (native) => {
      _trapErr('one to copy'); switchTab('settings'); await __w(80);
      const out = { clip: [] };
      document.addEventListener('copy', () => { const a = document.activeElement; out.clip.push(a && a.tagName === 'TEXTAREA' ? a.value.slice(a.selectionStart, a.selectionEnd) : 'nothing (' + (a && a.tagName) + ')'); });
      if (native) { await FPScreens.call('settings.page', { path: ['errors'] }); await FPScreens.call('settings.open', { id: 'errors.copy' }); } else openErrorLogSheet();
      await __w(120); out.under = document.documentElement.classList.contains('fp-under');
      document.querySelector('#errLogOverlay [onclick*="copyErrorLog"]').click(); await __w(40);
      out.left = document.querySelectorAll('textarea[readonly]').length;
      return out;
    }, shell === 'tabs65');
    assert(r.under === (shell === 'tabs65') && r.clip.length === 1 && /^Fitness Programmer \S+ error log\n/.test(r.clip[0]) && /one to copy/.test(r.clip[0]) && !r.left, shell + ': ' + J(r).slice(0, 400));
  });
});

// The Settings models the shell heard from call i on, with what order they had among the selectTab calls.
const MODELS = `window.__models = (from) => __fpShell.calls.slice(from || 0).filter((c) => (c[0] === 'model' && c[1].screen === 'settings') || c[0] === 'selectTab')
    .map((c) => (c[0] === 'model' ? JSON.parse(c[1].json) : c[1].tab));
  window.__line = (m, id) => { let r = null; m.sections.concat(...m.pages.map((p) => p.sections)).forEach((s) => s.rows.forEach((x) => { if (x.id === id) r = [x.sub || '', x.value || '']; })); return r; };`;
serial('what changes without a render reaches native Settings, once each and only while Settings is the tab: the native copy\'s answer, the shell\'s, the build check, a staged page, an error, the log cleared, the daily backup and its iCloud copy', async () => {
  const app = await onSettings('everyday', { init: MODELS + `
    window.__files = (ok) => { const real = _plug; window._plug = (n) => (n === 'Filesystem' ? { writeFile: () => (ok ? Promise.resolve({}) : Promise.reject(new Error('no'))) }
      : n === 'TrovoShare' ? { saveToICloud: () => new Promise((r) => { window.__saved = () => r({ saved: true }); }) }
      : n === 'TrovoOta' ? { status: () => Promise.resolve({}), stage: () => Promise.resolve({}) } : real(n)); };
    window.__net = (stamp) => { window.fetch = async (url) => (String(url).indexOf('build.txt') > 0 ? new Response(stamp, { status: 200 }) : new Response('<meta name="build" content="' + stamp + '"/>', { status: 200 })); };` });
  try {
    const r = await ev(app, async () => {
      const out = {}, one = async (name, id, fn, ms) => {
        await __w(30); let n = __n(); await fn(); await __w(ms || 60);
        const m = __models(n).filter((x) => typeof x !== 'string');
        out[name] = [m.length, m.length ? __line(m[m.length - 1], id) : null];
      };
      __files(true);
      const live = buildNewer('20991231-1', APP_BUILD) && '20991231-1';
      await one('copy', 'about.copy', () => { _fpStore.st = null; _fpStore.at = 1; _fpStorePaint(); });
      await one('coach', 'about.bar', () => { _fpChat.st = { screens: { tabs: { off: 'os' } } }; _fpChat.at = Date.now(); _fpChatPaint(); });
      localStorage.removeItem('kt_last_seen_build'); render(); __net(APP_BUILD);
      await one('upToDate', 'about.build', () => _checkLiveStamp());
      __net(live);
      await one('staged', 'about.build', () => _checkLiveStamp(), 120);
      await one('error', 'about.errors', () => _trapErr('one more'));
      await one('cleared', 'about.errors', () => clearErrorLog());
      // The old date goes in with the call: the page's own daily backup (a render before this one schedules it) did it in
      // the gap otherwise, and its model went before the count began.
      await one('daily', 'data.backup', () => { localStorage.setItem('kt_last_autobackup', '2020-01-01'); localStorage.removeItem('kt_icloud_backup'); _backupDirty = true; return _autoBackupIfDue(); });
      await one('icloud', 'data.backup', () => __saved());
      const n = __n(); switchTab('log'); await __w(40);
      _fpStorePaint(); _fpChatPaint(); _trapErr('off the tab'); await _checkLiveStamp(); localStorage.setItem('kt_last_autobackup', '2020-01-01'); _backupDirty = true; await _autoBackupIfDue(); __saved(); await __w(80);
      out.off = __models(n).filter((x) => typeof x !== 'string').length;
      const k = __n(); switchTab('settings'); await __w(60);
      out.back = __models(k).filter((x) => typeof x !== 'string').map((m) => __line(m, 'about.errors')[1]);
      return out;
    });
    assert(r.copy[0] === 1, 'the native copy: ' + J(r.copy));
    assert(r.coach[0] === 1 && /needs iOS 26/.test(r.coach[1][0]), 'the shell\'s answer: ' + J(r.coach));
    assert(r.upToDate[0] === 1 && r.upToDate[1][0] === 'Up to date', 'the build check: ' + J(r.upToDate));
    assert(r.staged[0] >= 1 && r.staged[1][0] === 'Latest content ready \u00b7 applies on next launch', 'a staged page: ' + J(r.staged));
    assert(r.error[0] === 1 && /^\d+ recorded$/.test(r.error[1][1]), 'an error: ' + J(r.error));
    assert(r.cleared[0] === 1 && r.cleared[1][1] === 'None recorded', 'the log cleared: ' + J(r.cleared));
    assert(r.daily[0] === 1 && r.daily[1][0] === 'Backed up today \u00b7 Files only', 'the daily backup: ' + J(r.daily));
    assert(r.icloud[0] === 1 && r.icloud[1][0] === 'Backed up today \u00b7 iCloud \u2713', 'its iCloud copy: ' + J(r.icloud));
    assert(r.off === 0 && J(r.back) === '["1 recorded"]', 'nothing while Log is the tab, and the news once on the way back: ' + J([r.off, r.back]));
  } finally { await app.close(); }
});

serial('the places the page asks for: Schedule on a day and Edit split carry their route before Settings is selected, and every model until settings.page says where the iPhone stands, then none; the web Settings keep their own way; the dev routes', async () => {
  const withRoutes = async (shell, seed, fn) => { const app = await pageBoot(shell, { seed, init: MODELS }); try { await (shell === 'none' ? settle(app, 300) : ready(app)); await fn(app); } finally { await app.close(); } };
  await withRoutes('tabs65', {}, async (app) => {
    const go = (fn) => ev(app, async (fn) => {
      switchTab('log'); await __w(40);
      const n = __n(); (0, eval)(fn); const seen = __models(n).map((m) => (typeof m === 'string' ? m : m.route)); await __w(60);
      render(); await __w(30);
      const at = _setRoute && [_setRoute.path, _setRoute.at];
      return { seen, at };
    }, fn);
    let r = await go('_openCadenceFor(2)');
    assert(J(r.seen.slice(0, 2)) === J([{ path: ['schedule', 'day.wed'], n: 1 }, 'settings']) && J(r.at) === J([['schedule', 'day.wed'], '']), 'Schedule on Wednesday: ' + J(r));
    r = await ev(app, async () => {
      const a = await FPScreens.call('settings.page', { path: ['schedule', 'day.wed'] }), n = __n();
      setUnitD(_uD() === 'km' ? 'mi' : 'km'); await __w(40);
      return { a, routes: __models(n).map((m) => m.route || null), kept: _setRoute };
    });
    assert(J(r) === J({ a: { ok: true }, routes: [null], kept: null }), 'dropped once the iPhone stands there: ' + J(r));
    r = await go('[...document.querySelectorAll("#screen button")].filter((b) => /^Edit split/.test(b.textContent))[0].click()');
    assert(J(r.seen.slice(0, 2)) === J([{ path: [], n: 2, at: 'programme' }, 'settings']), 'Edit split: ' + J(r));
  });
  for (const [shell, seed] of [['tabs65web', {}], ['tabs65', { kt_native_settings_off: '1' }], ['tabs63', {}], ['none', {}]]) {
    await withRoutes(shell, seed, async (app) => {
      const r = await ev(app, async () => {
        _openCadenceFor(2); await __w(30);
        const day = _schedEditDow, open = document.getElementById('screen').textContent.indexOf('NAME THIS DAY') >= 0 || !!document.querySelector('#settings-workout-group');
        switchTab('log'); await __w(30);
        let to = ''; Element.prototype.scrollIntoView = function () { to = this.id; };
        [...document.querySelectorAll('#screen button')].filter((b) => /^Edit split/.test(b.textContent))[0].click(); await __w(200);
        return { day, open, to, route: _setRoute, tab: currentTab };
      });
      assert(J(r) === J({ day: 2, open: true, to: 'settings-workout-group', route: null, tab: 'settings' }), shell + ': the web\'s own way: ' + J(r));
    });
  }
  const dev = async (nav, want) => withRoutes('tabs65', { kt_dev_nav: nav }, async (app) => {
    await settle(app, 250);
    const r = await ev(app, () => ({ route: _setRoute && { path: _setRoute.path, at: _setRoute.at }, left: _fpSheetsNodes().map((e) => e.id), tab: currentTab, visit: _fpVisit() }));
    assert(J(r) === J(Object.assign({ route: null, left: [], tab: 'settings', visit: false }, want)), nav + ': ' + J(r));
  });
  await dev('settings', {});
  await dev('settings/storage', { route: { path: [], at: 'about.copy' } });
  for (const p of ['name', 'rest', 'theme', 'tabs', 'native', 'schedule', 'copy', 'nativecoach', 'bar', 'errors', 'history', 'health']) await dev('settings/' + p, { route: { path: [p], at: '' } });
  await dev('settings/schedule/wed', { route: { path: ['schedule', 'day.wed'], at: '' } });
  await dev('settings/storage-page', { route: { path: ['storage'], at: '' } });
  await dev('settings/tabs-sheet', { left: ['fpTabsOverlay'], visit: true });
  await dev('settings/chat-sheet', { left: ['fpChatOverlay'], visit: true });
  await dev('settings/native-sheet', { left: ['fpSetOverlay'], visit: true });
});

// ── The pages of the sheets behind About ──
// What the iPhone shows of a page: the last model it was sent, its rows as id, busy, on, sub (or the note's text), value.
const PAGE = `window.__page = (id) => { const l = __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'settings'), m = JSON.parse(l[l.length - 1][1].json), p = m.pages.find((x) => x.id === id);
    const o = {}; if (p) p.sections.forEach((s) => s.rows.forEach((r) => { o[r.id] = [!!r.busy, r.on, r.sub || r.text || '', r.value || '']; })); return p ? o : null; };
  window.__say = (n, a) => FPScreens.call(n, a);`;
serial('the Native tab bar\'s page, and the Native Coach\'s: opening it reads the shell again, once, and the answer goes by itself when it comes; the check shows Checking… until its answer; the switch off gives the ordinary page and leaves nothing busy', async () => {
  const app = await onSettings('everyday', { init: PAGE });
  try {
    const r = await ev(app, async () => {
      const P = Capacitor.Plugins.TrovoShell, was = P.status, out = {}; let give = null, asked = [];
      P.status = (a) => { asked.push(a || null); return new Promise((r) => { give = (o) => was().then((s) => r(Object.assign(s, o))); }); };
      out.page = await __say('settings.page', { path: ['bar'] }); await __w(60); out.asked = asked.splice(0); out.before = __page('bar')['bar.safety.trips'][3];
      let n = __n(); give({ counters: { trips: { launch: 4, total: 9 } } }); await __w(80);
      out.trips = __page('bar')['bar.safety.trips'][3]; out.models = __msgs(n).length;
      out.again = await __say('settings.page', { path: ['bar'] }); await __w(60); out.askedAgain = asked.length;
      out.act = await __say('settings.act', { id: 'bar.check' }); await __w(60); out.checking = __page('bar')['bar.check'].slice(0, 3); out.asked2 = asked.splice(0);
      give({ policy: { at: Date.now(), result: 'unchanged' } }); await __w(80); out.checked = __page('bar')['bar.check'].slice(0, 3);
      out.coach = await __say('settings.page', { path: ['nativecoach'] }); await __w(60); out.asked3 = asked.splice(0); give({ features: [{ name: 'stream', on: false, why: 'policy' }] }); await __w(80); out.typing = __page('nativecoach')['nativecoach.typing'].slice(2);
      P.status = was;
      out.off = await __say('settings.act', { id: 'bar.switch', value: 'off' }); await __w(200);
      out.gone = [_fp.tabs.mode, __web(), Object.keys(_setBusy).length, /fp-under/.test(document.documentElement.className), getComputedStyle(document.querySelector('#screen .settings-group')).visibility];
      return out;
    });
    assert(J(r) === J({ page: { ok: true }, asked: [null], before: '0', trips: '9 in all', models: 1, again: { ok: true }, askedAgain: 0,
      act: { ok: true }, checking: [true, null, 'Checking…'], asked2: [{ refresh: true }], checked: [false, null, 'Checked just now'], coach: { ok: true }, asked3: [null], typing: ['Off by the policy file', 'Off'], off: { ok: true }, gone: [false, true, 0, false, 'visible'] }), J(r));
  } finally { await app.close(); }
});

serial('the check of the switches, never answered: its row on the page is busy for the same 60 s on screen as the check, the app away or not, then free and says what it said, the toast once; a late answer goes to the iPhone by itself', async () => {
  const app = await onSettings('everyday', { init: PAGE });
  try {
    await ev(app, async () => {
      const P = Capacitor.Plugins.TrovoShell, was = P.status;
      P.status = (a) => (a && a.refresh ? new Promise((r) => { window.__late = () => was().then((s) => r(Object.assign(s, { policy: { at: Date.now(), result: 'applied' } }))); }) : was(a));
      await __say('settings.page', { path: ['bar'] }); await __w(60);
    });
    await app.page.clock.install();
    await app.page.clock.pauseAt(Date.now() + 60000);
    const row = async (id) => (await ev(app, (id) => __page('bar')[id], id)).slice(0, 3), toasts = () => ev(app, () => __fpShell.of('toast').map((t) => t.text));
    const had = (await toasts()).length;
    assert((await ev(app, () => __say('settings.act', { id: 'bar.check' }))).ok, 'taken'); await app.page.clock.runFor(58000);
    assert(J(await row('bar.check')) === J([true, null, 'Checking…']) && (await toasts()).length === had, 'at 58 s: ' + J(await row('bar.check')));
    await ev(app, () => { Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => 'hidden' }); }); await app.page.clock.runFor(120000);
    await ev(app, () => { delete document.visibilityState; }); await app.page.clock.runFor(200);
    const back = await ev(app, () => __say('settings.act', { id: 'bar.check' }));
    assert(back.error === 'busy' && J(await row('bar.check')) === J([true, null, 'Checking…']) && (await toasts()).length === had, 'back after 2 minutes away: ' + J([back, await row('bar.check')]));
    await app.page.clock.runFor(4000);
    assert(J(await row('bar.check')) === J([false, null, 'Not checked yet']) && J((await toasts()).slice(had)) === J(['Couldn’t check the switches — try again']), 'at 62 s: ' + J([await row('bar.check'), await toasts()]));
    await ev(app, () => __late()); await app.page.clock.runFor(200);
    assert(J(await row('bar.check')) === J([false, null, 'Checked just now · the switches changed']) && (await toasts()).length === had + 1, 'the late answer: ' + J([await row('bar.check'), await toasts()]));
  } finally { await app.close(); }
});

serial('the Error log\'s page: its lines go while it is open and leave with it, a new error by itself, Clear empties it; Copy the log opens today\'s sheet over it, and what the page wrote meanwhile is there after', async () => {
  const app = await onSettings('everyday', { init: PAGE });
  try {
    const r = await ev(app, async () => {
      const out = {}, of = () => { const p = __page('errors'); return Object.keys(p).join(); }, lines = () => { const l = __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'settings'), m = l[l.length - 1][1].json; return [/first of all/.test(m), /second of all/.test(m)]; };
      // the start's own push to the watch writes its line up to a second late, more on a busy machine: this case writes every line itself
      _wchLog = () => {}; localStorage.removeItem('kt_wch_log'); _trapErr('first of all'); await __w(60); out.shut = [of(), lines()];
      out.page = await __say('settings.page', { path: ['errors'] }); await __w(60); out.open = [of(), lines()];
      _trapErr('second of all'); await __w(60); out.more = lines();
      const n = __n(); out.act = await __say('settings.open', { id: 'errors.copy' }); await __w(120); out.visit = !!document.getElementById('errLogOverlay'); closeErrorLogSheet(); await __w(120);
      out.sheets = __fpShell.of('sheets').slice(-2).map((a) => a.open);
      out.clear = await __say('settings.act', { id: 'errors.clear' }); await __w(80); out.empty = [of(), lines()];
      out.gone = (await __say('settings.act', { id: 'errors.clear' })).error;
      _trapErr('first of all'); await __say('settings.page', { path: [] }); _trapErr('second of all'); await __w(60); out.left = [of(), lines()];
      return out;
    });
    assert(J(r) === J({ shut: ['errors.note', [false, false]], page: { ok: true }, open: ['errors.note,errors.lines,errors.clear,errors.copy', [true, false]], more: [true, true], act: { ok: true }, visit: true, sheets: [true, false],
      clear: { ok: true }, empty: ['errors.note,errors.none', [false, false]], gone: 'stale', left: ['errors.note', [false, false]] }), J(r));
  } finally { await app.close(); }
});

serial('Programme history\'s page: its programmes go while it is open; a restore from it says so by the shell\'s toast, with no sheet of the page\'s and nothing covered, and the page shows what it swapped', async () => {
  const app = await onSettings('everyday', { init: PAGE });
  try {
    const r = await ev(app, async () => {
      const out = {}, of = () => Object.keys(__page('history')).filter((k) => /name$/.test(k)).map((k) => __page('history')[k][2]).length;
      _trapErr('a model'); await __w(60); out.shut = of(); out.page = await __say('settings.page', { path: ['history'] }); await __w(60); out.open = of();
      out.act = await __say('settings.act', { id: 'history.1.restore' }); await __w(80);
      const id = Object.keys(_fp.confirms).pop(); out.asked = [_fp.confirms[id].title, __page('history')['history.1.restore'][0]]; const n = __fpShell.of('sheets').length;
      await __say('confirm', { id, yes: true }); await __w(200);
      out.said = __fpShell.of('toast').map((t) => t.text).pop(); out.now = [of(), __page('history')['history.1.name'] === undefined, __fpShell.of('sheets').length - n, Object.keys(_setBusy).length, _fpCovered()];
      return out;
    });
    assert(J(r) === J({ shut: 0, page: { ok: true }, open: 2, act: { ok: true }, asked: ['Restore this programme?', true], said: 'Programme restored', now: [2, true, 0, 0, true] }), J(r));
  } finally { await app.close(); }
});

serial('Apple Health\'s page: opening it asks iOS once for what is really on; a switch iOS has off goes by itself when the answer comes, said once, and an answer that never comes changes nothing', async () => {
  const app = await onSettings('everyday', { init: PAGE });
  try {
    const r = await ev(app, async () => {
      const T = Capacitor.Plugins.TrovoHealth = {}, out = {}, of = () => { const p = __page('health'); return [p['health.background'], p['health.write']].map((x) => x[1]); }; let give = null, asked = 0;
      T.getState = () => { asked++; return new Promise((r) => { give = r; }); };
      ['kt_bg_sync', 'kt_health_write'].forEach((k) => localStorage.setItem(k, '1')); render(); await __w(60); out.before = of(); out.shut = asked;
      out.page = await __say('settings.page', { path: ['health'] }); await __w(80); out.asked = asked; out.waiting = [of(), Object.keys(_setBusy).length];
      const n = __fpShell.of('toast').length; give({ backgroundSync: false, writeAuthorized: false }); await __w(120); out.after = of(); out.said = __fpShell.of('toast').slice(n).map((t) => t.text);
      return out;
    });
    assert(J(r) === J({ before: [true, true], shut: 0, page: { ok: true }, asked: 1, waiting: [[true, true], 0], after: [false, false], said: ['Health settings refreshed from iOS'] }), J(r));
  } finally { await app.close(); }
});

serial('the Native copy\'s page: opening it reads the copy\'s status and what it kept, once; the list says it is being read until it comes and then goes by itself; it leaves with the page and is read again at the next opening, the old one standing meanwhile; a copy that never answers leaves a line and nothing busy', async () => {
  const app = await onSettings('everyday', { init: PAGE });
  try {
    const r = await ev(app, async () => {
      const P = Capacitor.Plugins.TrovoStore, was = P.status, out = {}, asked = [], kept = (id) => ({ rows: [{ id, key: 'kt_weights', why: 'lag', units: 9, at: 0 }] }), of = (re) => Object.keys(__page('copy')).filter((k) => re.test(k));
      let give = null; P.status = () => { asked.push('status'); return was(); }; P.conflicts = (a) => { asked.push(a); return new Promise((r) => { give = r; }); };
      out.page = await __say('settings.page', { path: ['copy'] }); await __w(80); out.asked = asked.splice(0); out.before = __page('copy')['copy.back.line'];
      const n = __n(); give(kept(7)); await __w(80); out.list = of(/^copy\.(back|put)/); out.models = __msgs(n).length;
      out.again = await __say('settings.page', { path: ['copy'] }); await __w(60); out.askedAgain = asked.length;
      out.closed = await __say('settings.page', { path: [] }); _trapErr('a model'); await __w(60); out.shut = of(/^copy\.(back|put)/);
      out.open2 = await __say('settings.page', { path: ['copy'] }); await __w(60); out.asked2 = asked.splice(0); out.old = of(/^copy\.(back|put)/); give(kept(8)); await __w(80); out.new = of(/^copy\.(back|put)/);
      out.busy = Object.keys(_setBusy).length;
      return out;
    });
    const READ = ['status', { limit: 200 }];
    assert(J(r) === J({ page: { ok: true }, asked: READ, before: [false, null, 'Reading what the copy kept…', ''], list: ['copy.put.7'], models: 1, again: { ok: true }, askedAgain: 0, closed: { ok: true }, shut: ['copy.back.line'],
      open2: { ok: true }, asked2: READ, old: ['copy.put.7'], new: ['copy.put.8'], busy: 0 }), J(r));
  } finally { await app.close(); }
});

// ── The web Settings' own words ──
serial('Start a new programme? says the chat is cleared, with a programme and without, with a key and without, the same words on the web and natively; the web units note says what a switch moves', async () => {
  const GONE = 'our chat with the Coach will be cleared for good. ', KEY_END = 'The Coach will build your new one.', NO_KEY = 'Then build a starter plan or connect the Coach.';
  const NOTE = 'Your log stays in lb and km underneath. Going from kg to lb also moves your programme’s loads onto lb plates; going back to kg restores the loads you have not changed since.';
  for (const shell of ['tabs65', 'none']) {
    for (const [prog, key] of [[true, true], [true, false], [false, true], [false, false]]) {
      const app = await pageBoot(shell, { seed: Object.assign({}, key ? {} : { kt_apikey: '' }, prog ? {} : { kt_routine: '' }) });
      try {
        await (shell === 'none' ? settle(app, 200) : app.page.waitForFunction(() => window._fp && _fp.set.up, null, { timeout: 15000 }));
        const r = await ev(app, async ({ prog, key }) => {
          if (!key) localStorage.removeItem('kt_apikey'); if (!prog) localStorage.removeItem('kt_routine');
          const native = _fpSetUp(); if (native) { switchTab('settings'); await __w(40); const a = await FPScreens.call('settings.act', { id: 'programme.new' }); await __w(40); if (!a.ok) return { a }; } else { switchTab('settings'); startNewProgramme(); }
          const q = native ? __fpShell.of('confirm').pop() : { title: document.querySelector('.kt-close-sheet-ttl').textContent, body: document.querySelector('.kt-close-sheet-sub').textContent };
          return { title: q.title, body: q.body, note: [...document.querySelectorAll('#screen .settings-group div')].map((e) => e.textContent).filter((t) => /^Your log stays|^Display only/.test(t))[0] };
        }, { prog, key });
        const want = (prog ? 'Your current one will be archived and y' : 'Y') + GONE + (key ? KEY_END : NO_KEY);
        assert(r.title === 'Start a new programme?' && r.body === want, J([shell, prog, key]) + ': ' + J(r));
        assert(r.note === NOTE, 'the units note: ' + J(r.note));
      } finally { await app.close(); }
    }
  }
});

serial('the key and a backup\'s text go through the bridge and nowhere else: in no answer, model, log or call to the shell, taken, refused, or with the page\'s own work throwing words that quote them', async () => {
  const CANARY = 'sk-ant-api03-canary-138-abcdef', WORDS = 'canary words of a backup 138';
  const app = await onSettings('everyday', { seed: { kt_apikey: '' }, init: `window.__con = []; ['log','warn','error','info'].forEach((k) => { const was = console[k]; console[k] = function () { try { __con.push([].slice.call(arguments).map(String).join(' ')); } catch (e) {} return was.apply(console, arguments); }; });` });
  try {
    const r = await ev(app, async ({ CANARY, WORDS }) => {
      const out = { answers: [] }, ask = async (n, a) => { out.answers.push([n, await FPScreens.call(n, a)]); await __w(40); };
      localStorage.removeItem('kt_apikey'); render(); await __w(40);
      await ask('settings.setKey', { secret: 'not a key ' + CANARY });
      const take = window._keyTake; window._keyTake = (k) => { throw new Error('cannot keep ' + k); };
      await ask('settings.setKey', { secret: CANARY }); window._keyTake = take;
      const imp = window._importText; window._importText = (t) => { throw new Error('cannot read ' + t); };
      await ask('settings.restore', { text: '{"kt_name":"' + WORDS + '"}' }); window._importText = imp;
      await ask('settings.restore', { text: WORDS });
      await ask('settings.setKey', { secret: CANARY }); await __w(100);
      out.stored = localStorage.getItem('kt_apikey') === CANARY; render(); await __w(40);
      const heard = [JSON.stringify(out.answers), JSON.stringify(__fpShell.calls), JSON.stringify(__fpShell.sent.map((x) => x[2])), localStorage.getItem('kt_err_log'), localStorage.getItem('kt_wch_log'), __con.join('\n'), document.body.textContent.slice(0, 200000)];
      out.leak = heard.map((t, i) => [i, String(t).indexOf('canary') >= 0]).filter((x) => x[1]).map((x) => x[0]);
      out.log = (JSON.parse(localStorage.getItem('kt_err_log') || '[]')).map((e) => e.m);
      return out;
    }, { CANARY, WORDS });
    assert(r.stored && !r.leak.length, 'the key is kept and nothing repeats it or the backup: ' + J([r.stored, r.leak, r.answers.map((a) => [a[0], a[1].ok, a[1].error])]));
    assert(r.log.filter((m) => /^settings: /.test(m)).length === 2, 'the two failures are logged by the row\'s name: ' + J(r.log));
  } finally { await app.close(); }
});
