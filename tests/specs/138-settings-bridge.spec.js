// fp-spec: self-shelled
// 138: native Settings, the page's bridge to it (build 65; the rows and what they do are spec 137's).
// - The declaration: under the tabs65 flag hello names the four pieces whatever this iPhone's switch says, then the
//   Settings model and one present, or one dismiss; each change of the wish sends one more; a refused present, a model
//   that cannot be built, screens.off, the tab bar going and FP_SETTINGS leave the web Settings for the document; a
//   reload under it is taken over or dismissed. The Coach's switch and Settings' own do not touch each other.
const { boot, assert, run } = require('../lib/harness');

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
