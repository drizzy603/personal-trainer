// fp-spec: self-shelled
// 143: native Progress, the page's bridge to it (build 66), as 138 is for Settings.
// - The declaration: under the tabs66 flag hello names the five pieces and each native tab gets its model and one
//   present, Progress first; an older binary, the policy, this iPhone's switch, FP_PROGRESS false, a crash verdict, a
//   refused present, a model that throws, screens.off, a silent hello and the tab bar going each leave the whole web
//   Progress and do not touch Settings; and Settings going leaves Progress.
// - #screen holds a stand-in, never the web tab, exactly while native Progress is up; the page is see-through (every frame
//   sampled as it is painted) exactly while one of the two is up and the tab, also from one to the other.
// - The model goes by signature and only on its tab, and is not even built while nothing it reads has changed; the place
//   the page asks for is sent until it was reached.
// - A log's editor as a visit, also when native Progress goes under it; pictures to share, two days to compare and the
//   ways in; what its taps refuse; whose toasts and questions are. (About's row and sheet: spec 127.)
const { boot, assert, run } = require('../lib/harness');

let _chain = Promise.resolve();
const only = process.env.FP143_ONLY ? new RegExp(process.env.FP143_ONLY) : null;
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
const NAMES = ['coachHome', 'coach', 'progress', 'settings', 'tabs'];

// In the page, before its scripts. __msgs(from, screen): what the shell heard of a screen from call i on; __n(): the
// calls so far; __form(): what #screen holds, 'native' (the stand-in), 'web' (the web Progress) or 'other'.
const INIT = `(() => {
  window.fetch = async (url, o) => (String(url).includes('anthropic')
    ? new Response(JSON.stringify({ id: 'm', type: 'message', role: 'assistant', content: [{ type: 'text', text: '{"message":"ok","actions":[]}' }], stop_reason: 'end_turn', usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200, headers: { 'content-type': 'application/json' } })
    : new Response('', { status: 404 }));
  window.__w = (ms) => new Promise((r) => setTimeout(r, ms));
  window.__n = () => __fpShell.calls.length;
  window.__msgs = (from, screen) => __fpShell.calls.slice(from || 0).filter((c) => ['present', 'dismiss', 'model'].indexOf(c[0]) >= 0 && c[1] && c[1].screen === (screen || 'progress')).map((c) => c[0]);
  window.__models = () => __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'progress').map((c) => JSON.parse(c[1].json));
  window.__toast = () => { const t = document.getElementById('toast'); return t.classList.contains('show') ? t.textContent : ''; };
  window.__form = () => { const s = document.getElementById('screen'), p = s.querySelector('.kt-fp-ph');
    return p ? (p.getAttribute('data-fp-screen') === 'progress' && s.children.length === 1 ? 'native' : 'other') : /PROGRESS|ACTIVITY/i.test(s.textContent) && s.children.length > 1 && currentTab === 'progress' ? 'web' : 'other'; };
  // each frame, just before it is painted: is the page see-through exactly when a native tab is up and the tab, worked
  // out from the bridge's raw state?
  window.__frames = 0; window.__bad = []; window.__first = null;
  const frame = () => {
    try {
      const on = document.documentElement.classList.contains('fp-under'), sc = document.getElementById('screen');
      if (window._fp && _fp.over && sc) {
        const S = _fp.over[currentTab], up = !!S && _fp.tabs.mode && (S.wait === 'hello' || (!!_fp.shown[currentTab] && S.wait === ''));
        const unseen = getComputedStyle(sc).visibility === 'hidden';
        if (window.__first === null) window.__first = on;
        window.__frames++;
        if (on !== up || unseen !== up) window.__bad.push([window.__frames, currentTab, on, unseen, up]);
      }
    } catch (e) { window.__bad.push(String(e)); }
    requestAnimationFrame(frame);
  };
  requestAnimationFrame(frame);
})();`;
const pageBoot = (shell, o) => {
  o = o || {};
  return boot(Object.assign({ native: true, shell }, o, { init: INIT + (o.init || ''), seed: Object.assign({ kt_apikey: 'sk-ant-api03-test', kt_coach_msgs: '[]' }, o.seed || {}) }));
};
const ready = (app) => app.page.waitForFunction(() => window._fp && _fp.hello && typeof coachCardLoading !== 'undefined' && !coachCardLoading, null, { timeout: 15000 }).then(() => settle(app, 80));
const withPage = async (shell, o, fn) => { const app = await pageBoot(shell, o); try { await ready(app); await fn(app); } finally { await app.close(); } };
const off = (name) => 'Object.defineProperty(window, "' + name + '", { configurable: true, get: function () { return false; }, set: function () {} });';
// How each of the two stands, on the page's side and on the shell's, and what #screen holds on Progress.
const how = (app) => ev(app, () => { const s = __fpShell.state(), one = (t) => ({ up: _fpUp(t), off: _fp.off[t] || '', shell: s.scene ? s.scene[t] : null }); return { p: one('progress'), s: one('settings'), form: __form(), tab: currentTab, coach: _fpCoachMode(), tabs: _fp.tabs.mode }; });
const UP = { up: true, off: '', shell: 'native' };
const DOWN = (why) => ({ up: false, off: why, shell: 'web' });

// ── The declaration ──
serial('under tabs66 hello names the five pieces, then Progress\' model and one present, then Settings\'; renders with nothing new send nothing; this iPhone\'s switch off is one dismiss and on again the model and one present, Settings and the Coach untouched, and Settings\' own switch leaves Progress alone', async () => {
  await withPage('tabs66', {}, async (app) => {
    const out = await ev(app, async () => {
      const r = { hello: __fpShell.of('hello').map((h) => h.screens), first: __fpShell.calls.filter((c) => (c[0] === 'model' || c[0] === 'present') && /^(progress|settings)$/.test(c[1].screen)).map((c) => c[0] + ' ' + c[1].screen) };
      r.model = __models()[0];
      switchTab('progress'); await __w(40);
      let n = __n(); for (let i = 0; i < 5; i++) { render(); await __w(10); } await __w(30); r.quiet = __msgs(n); r.form = __form();
      const both = async (f) => { n = __n(); f(); render(); await __w(60); return [__msgs(n), __msgs(n, 'settings').filter((m) => m !== 'model'), __msgs(n, 'coachHome').filter((m) => m !== 'model'), __form()]; };
      r.off = await both(() => localStorage.setItem('kt_native_progress_off', '1'));
      r.on = await both(() => localStorage.removeItem('kt_native_progress_off'));
      r.setOff = await both(() => localStorage.setItem('kt_native_settings_off', '1'));
      r.setOn = await both(() => localStorage.removeItem('kt_native_settings_off'));
      n = __n(); toggleNativeChat(); await __w(60); toggleNativeChat(); await __w(60); r.chat = __msgs(n);
      return r;
    });
    assert(J(out.hello) === J([NAMES]), 'hello: ' + J(out.hello));
    assert(J(out.first) === J(['model progress', 'present progress', 'model settings', 'present settings']), 'the models first, one present each: ' + J(out.first));
    const m = out.model;
    assert(m.v === 1 && m.title === 'Progress' && m.today && m.logs >= 0 && m.tokens && m.pill && !('route' in m) && m.blocks[0].kind === 'month' && m.blocks.some((b) => b.id === 'more'), 'the screen (what it says: 142): ' + J([Object.keys(m), m.blocks.map((b) => b.id)]));
    assert(!out.quiet.length && out.form === 'native', 'five renders: nothing more, the stand-in: ' + J([out.quiet, out.form]));
    assert(J(out.off) === J([['dismiss'], [], [], 'web']) && J(out.on) === J([['model', 'present'], [], [], 'native']), 'its switch: ' + J([out.off, out.on]));
    assert(J(out.setOff) === J([[], ['dismiss'], [], 'native']) && J(out.setOn) === J([[], ['present'], [], 'native']) && !out.chat.length, 'the others\' switches: ' + J([out.setOff, out.setOn, out.chat]));
  });
});

serial('left out from the start: this iPhone\'s switch (one dismiss, no model), FP_PROGRESS false and the policy (nothing goes), each with native Settings up; a binary without the piece hears the hello it knows, and its Progress is the web\'s, whole', async () => {
  const go = async (shell, o, hello, msgs, p) => withPage(shell, o, async (app) => {
    const r = await ev(app, async () => { switchTab('progress'); await __w(60); return { hello: __fpShell.of('hello').map((x) => x.screens), msgs: __msgs(), cls: /fp-under/.test(document.documentElement.className), mark: sessionStorage.getItem('fp_prg') }; });
    const s = await how(app), what = shell + ' ' + J(o);
    assert(J(r) === J({ hello, msgs, cls: false, mark: null }), what + ': ' + J(r));
    if (p) assert(J(s) === J({ p, s: UP, form: 'web', tab: 'progress', coach: 'native', tabs: true }), what + ': ' + J(s)); else assert(s.form === 'web' && !s.p.up, what + ': ' + J(s));
    assert(await ev(app, () => !!document.getElementById('screen').querySelector('.cal-day[data-date]')), what + ': the web Progress with its calendar');
  });
  const four = NAMES.filter((n) => n !== 'progress');
  await go('tabs66', { seed: { kt_native_progress_off: '1' } }, [NAMES], ['dismiss'], DOWN(''));
  await go('tabs66', { init: off('FP_PROGRESS') }, [four], [], DOWN(''));
  await go('tabs66web', {}, [NAMES], [], DOWN(''));
  await go('tabs65', {}, [four], []);
  for (const shell of ['tabs65web', 'tabs63', 'tabs']) await go(shell, {}, [four], []);
  for (const shell of ['coach63', 'coach61', 'coach']) await go(shell, {}, [['coach']], []);
});

serial('what takes native Progress away for the document, one by one: a refused present (no second try), a model that cannot be built, screens.off, the shell\'s fallback, the page\'s own way out; the whole web Progress each time, Settings native wherever the tab bar stays', async () => {
  const go = async (o, fn, arg) => { const app = await pageBoot('tabs66', o); try { await ready(app); return [await ev(app, fn, arg), await how(app)]; } finally { await app.close(); } };
  let [r, s] = await go({ seed: { kt_native_progress_off: '1' } }, async () => {
    const P = Capacitor.Plugins.TrovoShell, was = P.present; let tries = 0;
    P.present = (a) => { if (a.screen !== 'progress') return was(a); tries++; return Promise.reject(new Error('no-model: refused by the spec')); };
    switchTab('progress'); localStorage.removeItem('kt_native_progress_off'); render(); await __w(80);
    render(); switchTab('log'); switchTab('progress'); await __w(60);
    return tries;
  });
  assert(r === 1 && J(s) === J({ p: DOWN('present'), s: UP, form: 'web', tab: 'progress', coach: 'native', tabs: true }), 'refused once, never tried again: ' + J([r, s]));
  [r, s] = await go({}, async () => {
    switchTab('progress'); await __w(40);
    const n = __n(); window._progressModel = () => { throw new Error('broken'); }; lsSet('kt_runs', getRuns().slice(1)); render(); await __w(80);
    return __msgs(n);
  });
  assert(J(r) === '["dismiss"]' && J(s) === J({ p: DOWN('model'), s: UP, form: 'web', tab: 'progress', coach: 'native', tabs: true }), 'a broken model: ' + J([r, s]));
  for (const on of ['progress', 'log']) {
    [r, s] = await go({}, async (on) => {
      switchTab(on); await __w(40);
      const n = __n(), a = await FPScreens.call('screens.off', { screen: 'progress', why: 'policy' }), form = __form(); if (on === 'log') switchTab('progress'); await __w(60);
      return { a, form, msgs: __msgs(n), snap: await FPScreens.call('progress.snapshot', {}) };
    }, on);
    assert(J(r) === J({ a: { ok: true }, form: on === 'log' ? 'other' : 'web', msgs: [], snap: { ok: false, error: 'off' } }) && J(s.p) === J({ up: false, off: 'policy', shell: 'native' }) && J(s.s) === J(UP) && s.form === 'web' && s.tabs && s.coach === 'native',
      'screens.off on ' + on + ', the web tab drawn before the answer: ' + J([r, s]));
  }
  [r, s] = await go({}, async () => { switchTab('progress'); await __w(40); const n = __n(); await FPScreens.call('screens.off', { screen: 'settings', why: 'policy' }); render(); await __w(60); return [__msgs(n), __form(), document.documentElement.classList.contains('fp-under')]; });
  assert(J(r) === '[[],"native",true]' && J(s.p) === J(UP) && s.s.off === 'policy' && !s.s.up, 'Settings off, Progress stays: ' + J([r, s]));
  for (const way of ['shell', 'page']) {
    [r, s] = await go({}, async (way) => {
      switchTab('progress'); await __w(40);
      const n = __n(); if (way === 'shell') await __fpShell.fallBack('policy'); else _fpTabsLeave('malformed', true); await __w(100);
      return [__msgs(n), sessionStorage.getItem('fp_prg'), document.documentElement.classList.contains('fp-under')];
    }, way);
    assert(J(r) === '[[],null,false]' && s.p.off === (way === 'shell' ? 'needs' : 'tabs') && !s.p.up && !s.s.up && s.form === 'web' && !s.tabs && s.tab === 'progress', way + ' leaves tabs mode: ' + J([r, s]));
  }
});

serial('a reload under native Progress: taken over with no present, see-through from its first frame, its snapshot from this document; one switched off meanwhile is dismissed once, one the page leaves out goes back to the web\'s, and a hello that never comes gives the web Progress at the failsafe', async () => {
  await withPage('tabs66', {}, async (app) => {
    await ev(app, () => { switchTab('progress'); }); await settle(app, 80);
    assert(await ev(app, () => sessionStorage.getItem('fp_prg')) === '1', 'the scene\'s mark');
    await app.reload(); await ready(app);
    let r = await ev(app, () => ({ msgs: __msgs().filter((m) => m !== 'model'), first: __first, bad: __bad.length, up: __fpShell.sent.filter((s) => /^progress\./.test(s[0])).map((s) => [s[0], s[2] && s[2].ok, s[2] && s[2].json ? JSON.parse(s[2].json).boot === _fpBoot : null]) }));
    let s = await how(app);
    assert(J(r) === J({ msgs: [], first: true, bad: 0, up: [['progress.snapshot', true, true]] }) && J(s) === J({ p: UP, s: UP, form: 'native', tab: 'progress', coach: 'native', tabs: true }), 'taken over: ' + J([r, s]));
    await ev(app, () => { localStorage.setItem('kt_native_progress_off', '1'); });
    await app.reload(); await ready(app);
    r = await ev(app, () => [__msgs(), __msgs(0, 'settings').filter((m) => m !== 'model'), __bad.length]); s = await how(app);
    assert(J(r) === '[["dismiss"],[],0]' && J(s.p) === J(DOWN('')) && J(s.s) === J(UP) && s.form === 'web', 'not wanted: one dismiss: ' + J([r, s]));
  });
  let app = await pageBoot('tabs66', { init: 'if (sessionStorage.getItem("__spec143off")) ' + off('FP_PROGRESS') });
  try {
    await ready(app);
    await ev(app, () => { switchTab('progress'); sessionStorage.setItem('__spec143off', '1'); }); await settle(app);
    await app.reload(); await ready(app);
    const r = await ev(app, () => [__msgs(), __bad.length]), s = await how(app);
    assert(J(r) === '[[],0]' && J(s.p) === J(DOWN('')) && J(s.s) === J(UP) && s.form === 'web', 'left out by the page: ' + J([r, s]));
  } finally { await app.close(); }
  app = await pageBoot('tabs66', { init: 'if (sessionStorage.getItem("__quiet")) { window.__fpShellHelloSilent = true; window.__fpTabsFailsafeMs = 400; }' });
  try {
    await ready(app);
    await ev(app, () => { switchTab('progress'); sessionStorage.setItem('__quiet', '1'); }); await settle(app);
    await app.reload();
    await app.page.waitForFunction(() => window._fp && !_fp.tabs.mode, null, { timeout: 15000 }); await settle(app, 80);
    const r = await ev(app, () => [__first, __bad.length, __form(), sessionStorage.getItem('fp_prg'), _fp.off.progress, _fp.off.settings]);
    assert(J(r) === '[true,0,"web",null,"tabs","tabs"]', 'no hello: see-through until the failsafe, then the web Progress: ' + J(r));
  } finally { await app.close(); }
});

// ── The see-through page, the stand-in and the visit ──
const step = async (app, what) => {
  await settle(app, 60);
  const r = await ev(app, () => ({ frames: __frames, bad: __bad.slice(0, 3), n: __bad.length, cls: document.documentElement.classList.contains('fp-under'), s: __fpShell.state(), tab: currentTab, form: __form(), covered: _fpCovered() }));
  assert(r.frames > 0 && !r.n, what + ': ' + r.n + ' of ' + r.frames + ' frames wrong: ' + J(r.bad));
  const sc = r.s.scene, up = /^(progress|settings)$/.test(sc.selected) && sc[sc.selected] === 'native';
  assert(r.cls === (r.s.live && up) && sc.selected === r.tab && (r.tab !== 'progress' || r.form === (sc.progress === 'native' ? 'native' : 'web')), what + ': the shell sees it otherwise: ' + J([r.cls, r.tab, r.form, sc]));
  return r;
};
serial('Progress to Settings to Log to Progress to the Coach and back, by the bar, by the page and in one task: see-through at every painted frame of the two native tabs, never off between them; both rooms; with Settings the web\'s and with Progress the web\'s', async () => {
  for (const [theme, seed] of [['heavyweight', {}], ['dark', {}], ['dark', { kt_native_settings_off: '1' }], ['heavyweight', { kt_native_progress_off: '1' }]]) {
    await withPage('tabs66', { seed: Object.assign({ kt_theme: theme }, seed) }, async (app) => {
      const what = theme + ' ' + J(seed), way = ['progress', 'settings', 'log', 'progress', 'coach', 'progress', 'settings', 'progress'];
      for (const t of way) { await ev(app, (t) => __fpShell.tap(t), t); await step(app, what + ', the bar to ' + t); }
      for (const t of way) { await ev(app, (t) => { switchTab(t); }, t); await step(app, what + ', the page to ' + t); }
      const r = await ev(app, async () => {
        const seen = []; let gone = 0;
        const html = document.documentElement, o = new MutationObserver(() => { if (!html.classList.contains('fp-under')) gone++; });
        switchTab('progress'); await __w(40); o.observe(html, { attributes: true, attributeFilter: ['class'] });
        for (const t of ['settings', 'progress', 'settings', 'progress']) { switchTab(t); seen.push([html.classList.contains('fp-under'), _fpCovered()]); }
        await __w(60); o.disconnect(); return { seen, gone };
      });
      if (!Object.keys(seed).length) assert(r.gone === 0 && r.seen.every((x) => x[0] && x[1]), what + ': never off between the two: ' + J(r));
      await step(app, what + ', after');
    });
  }
});

serial('a move off native Progress is answered once the page is on the glass, one to native Settings at once; the tab bar\'s, a link\'s and the policy\'s', async () => {
  await withPage('tabs66', {}, async (app) => {
    const out = await ev(app, async () => {
      const html = document.documentElement, r = {}; let gone = null;
      new MutationObserver(() => { if (gone === null && !html.classList.contains('fp-under')) gone = __frames; }).observe(html, { attributes: true, attributeFilter: ['class'] });
      const back = async () => { await __fpShell.tap('progress'); await __w(80); };
      const go = async (f) => { gone = null; const n = __frames, a = await f(); return { a: JSON.stringify(a), n: gone === null ? null : __frames - gone, all: __frames - n, form: __form() }; };
      await back(); r.log = await go(() => __fpShell.tap('log'));
      await back(); r.link = await go(() => __fpShell.select('log', 'deepLink'));
      await back(); r.settings = await go(() => __fpShell.tap('settings'));
      await back(); r.off = await go(() => FPScreens.call('screens.off', { screen: 'progress', why: 'policy' }));
      return r;
    });
    assert(out.log.n >= 3 && out.link.n >= 3 && out.off.n >= 3 && out.off.form === 'web', 'the third frame: ' + J(out));
    assert(out.settings.n === null && out.settings.all <= 1, 'to native Settings, at once: ' + J(out));
  });
});

const openLog = async (app, id) => {
  const n = await ev(app, () => __fpShell.sheetsLog.length), a = await ev(app, (id) => FPScreens.call('progress.open', { id }), id);
  assert(J(a) === '{"ok":true}', id + ' opens: ' + J(a));
  await app.page.waitForFunction((n) => __fpShell.sheetsLog.length > n && !document.querySelector('.fp-hold'), n, { timeout: 5000 });
  return n;
};
serial('a log\'s editor over native Progress is a visit: the overlay alone is seen, one sheets true and one false; the edit it saves reaches the screen by itself with a new logs number, its toast the shell\'s; the same for a workout and an activity; the bar and a reload under it', async () => {
  await withPage('tabs66', {}, async (app) => {
    await ev(app, () => { if (!getSportLogs().length) lsSet('kt_sports', [{ id: 'sp1', date: todayISO(), type: 'Tennis', duration: 60 }]); switchTab('progress'); }); await settle(app);
    const ids = await ev(app, () => { const d = (x) => x.id + ':' + x.date.slice(0, 10), w = getSessions().filter((s) => _hasSetsToEdit(s))[0]; return ['run:' + d(getRuns()[0]), 'session:' + d(w), 'sport:' + d(getSportLogs()[0])]; });
    for (const id of ids) {
      const n = await openLog(app, 'edit:' + id);
      const r = await ev(app, () => { const see = (e) => getComputedStyle(e).visibility === 'visible', top = _fpSheetsNodes(); return { visit: _fpVisit(), covered: _fpCovered(), top: top.length, seen: top.every(see), rest: [...document.body.children].filter((e) => top.indexOf(e) < 0 && !/^(SCRIPT|STYLE)$/.test(e.tagName) && see(e) && getComputedStyle(e).display !== 'none').length }; });
      assert(J(r) === J({ visit: true, covered: false, top: 1, seen: true, rest: 0 }), id + ': the overlay alone: ' + J(r));
      await ev(app, () => { const e = _fpSheetsNodes()[0]; (e.querySelector('[aria-label="Close"]') || [...e.querySelectorAll('button')].filter((b) => /cancel|✕/i.test(b.textContent))[0]).click(); });
      await app.page.waitForFunction(() => !_fpSheetsNodes().length, null, { timeout: 5000 });
      await settle(app); assert(J(await ev(app, (n) => __fpShell.sheetsLog.slice(n).map((x) => x[1]), n)) === '[true,false]' && await ev(app, () => _fpCovered()), id + ': closed');
    }
    await step(app, 'three editors');
    await openLog(app, 'edit:' + ids[0]);
    const r = await ev(app, async () => {
      const was = __models().pop(), n = __n(), id = getRuns()[0].id; const e = _fpSheetsNodes()[0], num = document.getElementById('re_dist');
      num.focus(); num.value = '7.31'; num.dispatchEvent(new Event('input', { bubbles: true })); num.dispatchEvent(new Event('change', { bubbles: true }));
      [...e.querySelectorAll('button')].filter((b) => /^save/i.test(b.textContent.trim()))[0].click(); await __w(120);
      const now = __models().pop();
      return { km: getRuns().filter((x) => x.id === id)[0].distance, msgs: __msgs(n), logs: now.logs > was.logs, toasts: __fpShell.calls.slice(n).filter((c) => c[0] === 'toast').length, web: __toast(), left: _fpSheetsNodes().length, form: __form() };
    });
    assert(+r.km === 7.31 && J(r.msgs) === '["model"]' && r.logs && r.toasts === 1 && !r.web && !r.left && r.form === 'native', 'saved: one model, the shell\'s toast: ' + J(r));
    await openLog(app, 'edit:' + ids[1]);
    await ev(app, () => __fpShell.tap('settings')); await step(app, 'the bar to Settings under the editor');
    await ev(app, () => __fpShell.tap('progress')); await step(app, 'and back');
    assert(await ev(app, () => _fpVisit()), 'the visit again');
    await app.reload(); await ready(app); await step(app, 'a reload under it');
    assert(await ev(app, () => _fpCovered() && !_fpVisit()), 'the list alone');
  });
});

const where = (app, what) => ev(app, async (what) => {
  const n = __n(); document.getElementById('toast').classList.remove('show');
  showToast(what + ' toast'); _ktConfirm({ title: what + '?', body: 'b', confirmLabel: 'Yes', onConfirm: () => {} }); await __w(50);
  const r = [__fpShell.calls.slice(n).filter((c) => c[0] === 'toast').map((c) => c[1].text), __fpShell.calls.slice(n).filter((c) => c[0] === 'confirm').map((c) => c[1].title), __toast(), [...document.querySelectorAll('.kt-close-sheet-ttl')].map((e) => e.textContent)];
  document.querySelectorAll('.kt-close-sheet').forEach((e) => e.remove()); return r;
}, what);
serial('a toast and a question on native Progress are the shell\'s, in a visit the question is the page\'s, on Log and on a web Progress both are; asked before hello they wait and go where they belong at its answer', async () => {
  const SHELL = (w) => J([[w + ' toast'], [w + '?'], '', []]), PAGE = (w) => J([[], [], w + ' toast', [w + '?']]);
  await withPage('tabs66', {}, async (app) => {
    let r = await where(app, 'log'); assert(J(r) === PAGE('log'), 'Log: ' + J(r));
    await ev(app, () => switchTab('progress')); await settle(app);
    r = await where(app, 'prg'); assert(J(r) === SHELL('prg'), 'native Progress: ' + J(r));
    await openLog(app, await ev(app, () => 'edit:run:' + getRuns()[0].id + ':' + getRuns()[0].date.slice(0, 10)));
    r = await where(app, 'visit'); assert(J(r) === J([['visit toast'], [], '', ['visit?']]), 'in a visit: ' + J(r));
    await ev(app, () => { localStorage.setItem('kt_native_progress_off', '1'); render(); }); await settle(app);
    r = await where(app, 'web'); assert(J(r) === PAGE('web'), 'the web Progress: ' + J(r));
  });
  for (const go of ['stay', 'settings', 'off', 'log']) {
    const app = await pageBoot('tabs66', { init: 'if (sessionStorage.getItem("__late")) window.__fpShellHelloHold = true;' });
    try {
      await ready(app); await ev(app, () => { switchTab('progress'); }); await settle(app);
      await ev(app, (go) => { sessionStorage.setItem('__late', '1'); if (go === 'off') localStorage.setItem('kt_native_progress_off', '1'); }, go);
      await app.reload();
      const r = await ev(app, async (go) => {
        const o = { hello: !!_fp.hello, covered: _fpCovered() };
        showToast('boot toast'); _ktConfirm({ title: 'boot?', onConfirm: () => {} });
        o.early = [__fpShell.of('toast').length, __fpShell.of('confirm').length, __toast(), document.querySelectorAll('.kt-close-sheet').length];
        if (go === 'log' || go === 'settings') switchTab(go);
        for (let i = 0; i < 500 && !window.__fpShellHelloGo; i++) await __w(20);
        __fpShellHelloGo(); for (let i = 0; i < 200 && !_fp.hello; i++) await __w(20); await __w(120);
        return Object.assign(o, { said: [__fpShell.of('toast').map((t) => t.text), __fpShell.of('confirm').map((c) => c.title), __toast(), [...document.querySelectorAll('.kt-close-sheet-ttl')].map((e) => e.textContent)] });
      }, go);
      assert(!r.hello && r.covered && J(r.early) === '[0,0,"",0]' && J(r.said) === (go === 'stay' || go === 'settings' ? SHELL('boot') : PAGE('boot')), go + ': ' + J(r));
    } finally { await app.close(); }
  }
});

// A press at the middle of the newest logged day of the web Progress, with a real pointer.
const pressDay = async (app) => {
  const at = await ev(app, () => { const l = _calActiveDays(); _calNavToDate(l[l.length - 1]); calSelectedDate = null; render(); const d = document.querySelector('#screen .cal-day[data-date="' + l[l.length - 1] + '"]'); d.scrollIntoView({ block: 'center' }); const b = d.getBoundingClientRect(); return [b.x + b.width / 2, b.y + b.height / 2]; });
  await settle(app, 450); await app.page.mouse.click(at[0], at[1]); await settle(app, 100);
  return ev(app, () => !!document.getElementById('calDayOverlay'));
};
serial('a present that is never answered leaves the web Progress, seen and pressable; a toast said meanwhile is not lost', async () => {
  await withPage('tabs66', { seed: { kt_native_progress_off: '1' } }, async (app) => {
    const r = await ev(app, async () => {
      const P = Capacitor.Plugins.TrovoShell, was = P.present; P.present = (a) => (a.screen === 'progress' ? new Promise(() => {}) : was(a));
      localStorage.removeItem('kt_native_progress_off'); switchTab('progress'); render(); await __w(120);
      return { form: __form(), under: document.documentElement.classList.contains('fp-under'), up: _fpUp('progress'), covered: _fpCovered() };
    });
    assert(J(r) === '{"form":"web","under":false,"up":false,"covered":false}', 'the web Progress: ' + J(r));
    assert(await pressDay(app), 'a day pressed opens');
    const t = await ev(app, async () => { closeCalDay(); await __w(30); showToast('kept words'); const now = __toast(), shell = __fpShell.of('toast').length; switchTab('log'); await __w(80); return [now || __toast(), shell]; });
    assert(J(t) === '["kept words",0]', 'its words: ' + J(t));
  });
});

serial('native Progress goes while a log\'s editor is open over it, by the policy, this iPhone\'s switch, a model that breaks and the tab bar: the editor stays and saves, and the web Progress under it is seen and takes the next press', async () => {
  for (const way of ['policy', 'switch', 'model', 'bar']) await withPage('tabs66', {}, async (app) => {
    await ev(app, () => { lsSet('kt_runs', getRuns()); switchTab('progress'); }); await settle(app);
    await openLog(app, await ev(app, () => 'edit:run:' + getRuns()[0].id + ':' + getRuns()[0].date.slice(0, 10)));
    await ev(app, async (way) => {
      if (way === 'policy') await FPScreens.call('screens.off', { screen: 'progress', why: 'policy' });
      if (way === 'switch') { localStorage.setItem('kt_native_progress_off', '1'); render(); }
      if (way === 'model') { window._progressModel = () => { throw new Error('broken'); }; lsSet('kt_runs', getRuns()); render(); }
      if (way === 'bar') await __fpShell.fallBack('policy');
    }, way); await settle(app, 150);
    let r = await ev(app, () => [_fpSheetsNodes().map((e) => e.id), _fpUp('progress'), document.documentElement.classList.contains('fp-under'), _fpCovered(), __form()]);
    assert(J(r) === '[["runEditOverlay"],false,false,false,"web"]', way + ', the editor over the web Progress: ' + J(r));
    r = await ev(app, async () => {
      const id = getRuns()[0].id, n = __fpShell.of('toast').length, e = document.getElementById('re_dist'); e.value = '6.66'; e.dispatchEvent(new Event('input', { bubbles: true })); e.dispatchEvent(new Event('change', { bubbles: true }));
      [...document.querySelectorAll('#runEditOverlay button')].filter((b) => /^save/i.test(b.textContent.trim()))[0].click(); await __w(120);
      return [+getRuns().filter((x) => x.id === id)[0].distance, _fpSheetsNodes().length, __fpShell.of('toast').length - n, !!__toast()];
    });
    assert(J(r) === '[6.66,0,0,true]', way + ', saved, its toast the page\'s: ' + J(r));
    assert(await pressDay(app), way + ': the next press opens its day');
  });
});

serial('a run deleted in its editor over native Progress leaves the screen with one model, its Undo the shell\'s; Undo brings the run back and the screen as it was', async () => {
  await withPage('tabs66', {}, async (app) => {
    await ev(app, () => { lsSet('kt_runs', getRuns()); switchTab('progress'); }); await settle(app);   // in the order every write puts them in
    const was = await ev(app, () => ({ runs: localStorage.getItem('kt_runs'), blocks: JSON.stringify(__models().pop().blocks), n: getRuns().length }));
    await openLog(app, await ev(app, () => 'edit:run:' + getRuns()[0].id + ':' + getRuns()[0].date.slice(0, 10)));
    const n = await ev(app, () => __n());
    await app.page.click('#runEditOverlay button:has-text("Delete run")'); await settle(app, 200);
    if (await ev(app, () => !!document.querySelector('.kt-close-sheet button'))) { await settle(app, 400); await app.page.locator('.kt-close-sheet button', { hasText: /delete/i }).first().click(); await settle(app, 200); }
    let r = await ev(app, (n) => ({ left: _fpSheetsNodes().length, covered: _fpCovered(), runs: getRuns().length, msgs: __msgs(n), toast: __fpShell.calls.slice(n).filter((c) => c[0] === 'toast').map((c) => [c[1].text, !!c[1].undo]), blocks: JSON.stringify(__models().pop().blocks) }), n);
    assert(r.left === 0 && r.covered && r.runs === was.n - 1 && J(r.msgs) === '["model"]' && J(r.toast) === '[["Run deleted",true]]' && r.blocks !== was.blocks, 'deleted: ' + J(Object.assign({}, r, { blocks: 0 })));
    r = await ev(app, async () => { const a = await FPScreens.call('toast.undo', { id: __fpShell.of('toast').pop().undo }); await __w(80); return { a, runs: localStorage.getItem('kt_runs'), blocks: JSON.stringify(__models().pop().blocks) }; });
    assert(r.a.ok && r.runs === was.runs && r.blocks === was.blocks, 'undone: ' + J([r.a, r.runs === was.runs, r.blocks === was.blocks]));
  });
});

// ── The model, its route and its taps ──
// Noon on a day of the week by the page's clock: today when it is that day, else the coming one.
const noonOn = (dow) => { const d = new Date(); d.setHours(12, 0, 0, 0); d.setDate(d.getDate() + ((dow - d.getDay() + 7) % 7)); return d; };
// On its Sunday the week is told in one row once something is logged in it (the logs here are yesterday's); no other day has
// the row. The case ran on the day it was run on, and failed on its first Sunday (27 Dec, in UTC): both days at every run now.
serial('odd logs still give a screen with something on it: what can be shown of them, else the empty one; a Sunday adds the week\'s row and a Saturday none', async () => {
 for (const [dow, wrap] of [[0, ['recap']], [6, []]]) {
  await withPage('tabs66', { clock: { time: noonOn(dow) }, seed: { kt_sessions: '[]', kt_runs: '[]', kt_sports: '[]' } }, async (app) => {
    const r = await ev(app, async () => {
      const day = addDays(todayISO(), -1), o = {};
      for (const [what, k, l] of [['a workout with no sets', 'kt_sessions', [{ id: 5, date: day, type: 'Push', wk: 6, exercises: [] }]], ['a run with no day', 'kt_runs', [{ id: 6, date: 'soon', distance: 5 }]], ['an activity with no id', 'kt_sports', [{ date: day, type: 'Tennis' }]], ['a workout with neither', 'kt_sessions', [{ id: 7, date: 'soon', type: 'Push', exercises: [] }]]]) {
        lsSet(k, l); switchTab('progress'); render(); await __w(60);
        o[what] = __models().pop().blocks.map((b) => b.id); lsSet(k, []); switchTab('log'); await __w(30);
      }
      return o;
    });
    // the workout without sets and the activity stand on their day; the run has none, and is a longest run all the same
    assert(await ev(app, () => new Date().getDay()) === dow, 'the page is not on day ' + dow);
    assert(J(r) === J({ 'a workout with no sets': ['month', ...wrap, 'tiles', 'more'], 'a run with no day': ['tiles', 'running', 'more'], 'an activity with no id': ['month', ...wrap, 'tiles', 'more'], 'a workout with neither': ['empty', 'more'] }), 'on day ' + dow + ': ' + J(r));
  });
 }
});

serial('a copy that lands in iCloud Drive while Progress is up makes a new model by itself: what the backup reminder says is in it', async () => {
  await withPage('tabs66', {}, async (app) => {
    const r = await ev(app, async () => {
      Capacitor.Plugins.TrovoShare = { saveToICloud: async () => ({ saved: true }) };
      localStorage.removeItem('kt_icloud_backup'); lsSet('kt_last_export', 0); lsSet('kt_backup_snooze', 0);
      switchTab('progress'); await __w(60);
      const said = () => (__models().pop().blocks.filter((b) => b.id === 'backup')[0] || {}).foot || '', o = { before: said() }, n = __n();
      _backupToICloud('{}', 'mon'); await __w(80);
      return Object.assign(o, { after: said(), msgs: __msgs(n), day: localStorage.getItem('kt_icloud_backup') === todayISO() });
    });
    assert(/no copy in iCloud Drive/.test(r.before) && r.day && r.after === '' && J(r.msgs) === '["model"]', J(r));
  });
});

serial('the route to About\'s Native Progress sheet opens it, and nothing under a binary without the piece', async () => {
  for (const [shell, want] of [['tabs66', ['fpPrgOverlay']], ['tabs65', []]]) {
    await withPage(shell, { seed: { kt_dev_nav: 'settings/progress-sheet' } }, async (app) => {
      await settle(app, 250);
      const r = await ev(app, () => [_fpSheetsNodes().map((e) => e.id), currentTab]);
      assert(J(r) === J([want, 'settings']), shell + ': ' + J(r));
    });
  }
});

serial('the model is built only on its tab and only when something it reads has changed: a log, a restore, the unit, the room; bookkeeping moves nothing; the snapshot counts as its push', async () => {
  await withPage('tabs66', {}, async (app) => {
    const r = await ev(app, async () => {
      const was = window._progressModel; let built = 0; window._progressModel = (v) => { built++; return was(v); };
      const go = async (f) => { const n = __n(), b = built; f(); render(); await __w(60); return [built - b, __msgs(n)]; };
      const o = {};
      o.log = await go(() => lsSet('kt_runs', getRuns().map((x, i) => (i ? x : Object.assign({}, x, { feel: 2 })))));
      o.there = await go(() => switchTab('progress'));
      o.none = await go(() => {}); o.own = await go(() => lsSet('kt_wch_log', [])); o.theme = await go(() => applyTheme('dark'));
      o.unit = await go(() => setUnitD('mi')); o.rest = await go(() => localStorage.setItem('kt_rest_default', '95')); o.del = await go(() => lsSet('kt_runs', getRuns().slice(1)));
      const v = () => _histVersion, moved = (f) => { const was = v(); f(); return v() - was; };
      o.moves = [moved(() => lsSet('kt_wch_log', [])), moved(() => lsSet('kt_bw', getBodyWeights())), moved(() => lsDel('kt_run_goal')), moved(() => setRunGoal('5')), moved(() => lsSet('kt_apikey', 'sk-ant-api03-test'))];
      render(); await __w(60);
      const s = await FPScreens.call('progress.snapshot', {}); o.snap = [s.ok, JSON.parse(s.json).title]; o.after = await go(() => {});
      return o;
    });
    assert(J(r.log) === '[0,[]]' && J(r.there) === '[1,["model"]]', 'off its tab nothing is built, on it once: ' + J(r));
    assert(J(r.none) === '[0,[]]' && J(r.own) === '[0,[]]', 'nothing new, nothing built: ' + J(r));
    assert(J([r.theme, r.unit, r.del]) === '[[1,["model"]],[1,["model"]],[1,["model"]]]' && J(r.rest) === '[1,[]]', 'the room, the unit and a log change it; the rest\'s length builds one, and the same words are not sent again: ' + J(r));
    assert(J(r.moves) === '[0,1,1,1,0]', 'the counter moves with what a backup holds, not with bookkeeping or the key: ' + J(r.moves));
    assert(J(r.snap) === '[true,"Progress"]' && J(r.after) === '[0,[]]', 'the snapshot is its push: ' + J(r));
  });
});

serial('the place the page asks for goes with the model once when it names no page, and with every model until its last page was read when it does; pages that are not there are left out; the web Progress gets none', async () => {
  await withPage('tabs66', {}, async (app) => {
    const r = await ev(app, async () => {
      const o = {}, last = () => __models().pop().route, page = window._prgPage;
      window._prgPage = (k) => (/^(goals|week)$/.test(k) ? { key: k, title: k, blocks: [] } : null);
      const touch = async () => { lsSet('kt_runs', getRuns().map((x, i) => (i ? x : Object.assign({}, x, { feel: (x.feel || 0) + 1 })))); render(); await __w(60); };
      _prgGo([], 'month'); switchTab('progress'); await __w(60); o.top = last(); await touch(); o.topAfter = last() || null;
      _prgGo(['goals', 'nowhere', 'week'], ''); await __w(60); o.cut = last(); await FPScreens.call('progress.read', { what: 'page', key: 'goals' }); await touch(); o.cutAfter = last() || null;
      _prgGo(['goals', 'week']); await __w(60); o.page = last(); await touch(); o.still = last();
      o.one = await FPScreens.call('progress.read', { what: 'page', key: 'goals' }); await touch(); o.half = last();
      o.two = await FPScreens.call('progress.read', { what: 'page', key: 'week' }); await touch(); o.done = last() || null;
      window._prgPage = page; localStorage.setItem('kt_native_progress_off', '1'); render(); _prgGo(['goals']); o.web = _prgRoute;
      return o;
    });
    assert(J(r.top) === '{"path":[],"n":1,"at":"month"}' && r.topAfter === null, 'a place on the main screen, once: ' + J(r));
    assert(J(r.cut) === '{"path":["goals"],"n":2}' && r.cutAfter === null, 'up to the first page that is not there, and reached with the last one that is: ' + J(r));
    assert(J(r.page) === '{"path":["goals","week"],"n":3}' && J(r.still) === J(r.page) && J(r.half) === J(r.page) && r.done === null, 'until its last page was read: ' + J(r));
    assert(J(r.one) === '{"ok":true,"page":{"key":"goals","title":"goals","blocks":[]}}' && r.two.ok && r.web === null, 'the page itself: ' + J(r));
  });
});

serial('a page read through the bridge is the page as it stands: after an edit the next read has it, one that has gone is stale and sends the screen again; nothing undefined goes', async () => {
  await withPage('tabs66', {}, async (app) => {
    const r = await ev(app, async () => {
      switchTab('progress'); await __w(60);
      const o = {}, run = getRuns()[0], day = 'day:' + run.date.slice(0, 10), read = (key) => FPScreens.call('progress.read', { what: 'page', key });
      const bare = (x) => (x && typeof x === 'object' ? Object.values(x).some(bare) : x === undefined), facts = (a) => a.page.blocks.filter((b) => b.mark === 2)[0].facts[0][0];
      const all = await Promise.all([day, 'goals', 'week', 'lifts', 'totals', 'pace', 'weight'].map(read));
      o.ok = all.every((a) => a.ok && a.page.title && a.page.blocks.length && !bare(a)); o.was = facts(all[0]);
      lsSet('kt_runs', getRuns().map((x, i) => (i ? x : Object.assign({}, x, { distance: 12.3 })))); render(); await __w(60); o.now = facts(await read(day));
      const n = __n(); ['kt_runs', 'kt_sessions', 'kt_sports'].forEach((k) => lsSet(k, [])); o.gone = await read(day); await __w(60); o.msgs = __msgs(n);
      return o;
    });
    assert(r.ok && r.was !== r.now && r.now === '12.3 km' && J(r.gone) === '{"ok":false,"error":"stale"}' && J(r.msgs) === '["model"]', J(r));
  });
});

serial('a picture to share: asked for, the model says it is ready once it is drawn, one read hands it over and forgets it; the same picture the web shares; one that cannot be drawn says so', async () => {
  await withPage('tabs66', {}, async (app) => {
    const r = await ev(app, async () => {
      const o = {}, call = (n, a) => FPScreens.call('progress.' + n, a), last = () => __models().pop(), until = async (f) => { for (let i = 0; i < 300 && !f(); i++) await __w(20); return f(); };
      const shared = []; window._shareFile = (f) => { shared.push(f); }; const toasts = (n) => __fpShell.calls.slice(n).filter((c) => c[0] === 'toast').map((c) => c[1].text);
      const b64 = async (f) => { const b = new Uint8Array(await f.arrayBuffer()); let s = ''; b.forEach((x) => { s += String.fromCharCode(x); }); return btoa(s); };
      switchTab('progress'); await __w(60);
      const mk = getSessions()[0].date.slice(0, 7), w = getSessions()[0]; o.none = last().picture || null;
      for (const [what, key, web] of [['month', mk, () => shareMonthlyCard(mk)], ['workout', String(w.id), () => shareSessionCard(w.id)]]) {
        const n = __n(), id = what + ':' + key, x = o[what] = {};
        x.ask = await call('share', { what, key }); x.busy = (await call('share', { what: 'month', key: mk })).error; x.early = (await call('read', { what: 'picture', key: id })).error;
        await until(() => last().picture); x.said = last().picture; x.models = __msgs(n).length; x.toasts = toasts(n);
        x.other = (await call('read', { what: 'picture', key: 'month:2001-01' })).error;
        const p = await call('read', { what: 'picture', key: id }); await __w(60); x.name = p.name; x.kinds = Object.keys(p).join(); x.after = last().picture || null; x.again = (await call('read', { what: 'picture', key: id })).error;
        const k = shared.length; web(); await until(() => shared.length > k); x.web = [shared[k].name, shared[k].type, (await b64(shared[k])) === p.png];
      }
      o.wrap = localStorage.getItem('kt_last_wrap'); const wm = _wrapMonthKey(); localStorage.removeItem('kt_last_wrap'); delete _lsCache.kt_last_wrap;
      lsSet('kt_runs', getRuns().concat([{ id: 77, date: wm + '-05', distance: 5, time: '25:00', type: 'easy' }]));
      await call('share', { what: 'month', key: wm }); await until(() => last().picture); o.seen = lsGet('kt_last_wrap') === wm;
      o.no = []; for (const a of [{ what: 'month', key: '2001-01' }, { what: 'month', key: 'all' }, { what: 'workout', key: '7' }]) o.no.push((await call('share', a)).error);
      const draw = window._drawWrapCard; window._drawWrapCard = () => { throw new Error('no canvas'); };
      let n = __n(); await call('share', { what: 'month', key: mk }); await until(() => (last().picture || {}).state === 'failed'); o.failed = [last().picture, toasts(n), (await call('read', { what: 'picture', key: 'month:' + mk })).error];
      window._drawWrapCard = draw; n = __n(); await call('share', { what: 'month', key: mk }); await until(() => __msgs(n).length); o.healed = last().picture;
      // one the owner walked away from is nobody's any more, drawn already or not; nor is one whose workout has gone
      const fonts = window._shareCardFonts; let go; window._shareCardFonts = () => new Promise((f) => { go = f; });
      await call('read', { what: 'picture', key: 'month:' + mk }); await __w(40);
      await call('share', { what: 'month', key: mk }); await __w(40); switchTab('log'); await __w(40); switchTab('progress'); await __w(40); window._shareCardFonts = fonts; go(); await __w(400); o.left = [last().picture || null, (await call('read', { what: 'picture', key: 'month:' + mk })).error];
      await call('share', { what: 'month', key: mk }); await until(() => last().picture); switchTab('log'); await __w(40); switchTab('progress'); await __w(60); o.left.push(last().picture || null);
      await call('share', { what: 'workout', key: String(w.id) }); await until(() => last().picture); lsSet('kt_sessions', getSessions().filter((s) => s.id !== w.id)); render(); await __w(60); o.left.push(last().picture || null, (await call('read', { what: 'picture', key: 'workout:' + w.id })).error);
      switchTab('log'); await __w(40); o.away = (await call('share', { what: 'month', key: mk })).error;
      return o;
    });
    for (const what of ['month', 'workout']) {
      const x = r[what];
      assert(x.ask.ok && x.busy === 'busy' && x.early === 'stale' && x.said.state === 'ready' && x.said.what === what && Object.keys(x.said).join() === 'what,key,state' && x.models === 1 && !x.toasts.length, what + ' asked for: ' + J(x));
      assert(x.other === 'stale' && x.kinds === 'ok,png,name' && x.after === null && x.again === 'stale', what + ' handed over once: ' + J(x));
      assert(J(x.web) === J([x.name, 'image/png', true]) && /^fitness-programmer-\d{4}-\d\d(-\d\d|-wrapped)\.png$/.test(x.name), what + ', the web\'s own picture: ' + J(x));
    }
    assert(r.none === null && r.seen === true && J(r.no) === '["stale","stale","stale"]' && r.away === 'stale', J(r));
    assert(J(r.left) === '[null,"stale",null,null,"stale"]', 'walked away from: ' + J(r.left));
    assert(r.failed[0].state === 'failed' && J(r.failed[1]) === '["Could not make the picture"]' && r.failed[2] === 'stale' && r.healed.state === 'ready', 'not drawn: ' + J([r.failed, r.healed]));
  });
});

serial('a picture whose faces never load is given up after ten seconds on screen, and the next can be asked for', async () => {
  await withPage('tabs66', { clock: { time: new Date() } }, async (app) => {
    const mk = await ev(app, async () => { switchTab('progress'); await __w(60); window.__fonts = window._shareCardFonts; window._shareCardFonts = () => new Promise(() => {}); const k = getSessions()[0].date.slice(0, 7); await FPScreens.call('progress.share', { what: 'month', key: k }); return k; });
    const st = () => ev(app, () => (__models().pop().picture || {}).state || '');
    await app.page.clock.runFor(8000); assert(await st() === '', 'still at it');
    await app.page.clock.runFor(4000); assert(await st() === 'failed', 'given up: ' + await st());
    const r = await ev(app, async (key) => { window._shareCardFonts = window.__fonts; return (await FPScreens.call('progress.share', { what: 'month', key })).ok; }, mk);
    assert(r === true, 'asked again');
  });
});

serial('Compare opens the web\'s sheet on the two days it was given: workouts of one day of the plan first, else the two that share most lifts, else runs; the day sheet and the record history open too', async () => {
  const day = (n) => new Date(Date.now() - n * 864e5).toISOString().slice(0, 10), ex = (n) => ({ name: n, sets: 1, reps: [5], weight: 100, weightLog: [100], rpe: 8 });
  const S = (id, n, type, lifts) => ({ id, date: day(n), type, week: 1, exercises: lifts.map(ex) }), R = (id, n, km) => ({ id, date: day(n), distance: km, time: '25:00', type: 'easy' });
  const seed = { kt_sports: '[]', kt_sessions: J([S(6, 2, 'Arms', ['Curl', 'Bench Press']), S(5, 2, 'Legs', ['Back Squat', 'Leg Curl']), S(4, 5, 'Pull', ['Barbell Row']), S(3, 9, 'Push', ['Bench Press', 'Curl']), S(2, 9, 'Legs', ['Back Squat']), Object.assign(S(7, 10, 'Push', []), { exercises: [{ name: 'Bench Press', sets: 2, reps: [0, 0], weight: 100 }] }), S(1, 12, 'Push', ['Curl', 'Bench Press'])]), kt_runs: J([R(13, 2, 4), R(12, 3, 5), R(11, 5, 6), R(10, 9, 4)]) };
  await withPage('tabs66', { seed }, async (app) => {
    const r = await ev(app, async (d) => {
      const o = {}, open = async (id, args) => { const a = await FPScreens.call('progress.open', { id, args }); await __w(150); const s = [...document.querySelectorAll('.kt-sheet-overlay')].map((e) => e.id + ' ' + (e.querySelector('[tabindex="-1"]') || {}).textContent); _fpSheetsNodes().forEach((e) => e.remove()); await __w(150); return a.ok ? s.join(' / ') : a.error; };
      switchTab('progress'); await __w(60);
      const c = async (a, b) => { const x = await open('compare', { a, b }); return x.indexOf('cmp') === 0 ? [cmpKind, cmpPicks.join(), x] : x; };
      o.slot = await c(d[9], d[2]); o.lifts = await c(d[12], d[2]); o.runs = await c(d[5], d[3]); o.none = await c(d[4], d[2]); o.mixed = await c(d[12], d[3]); const n = __n(); o.undone = await c(d[10], d[2]); o.said = __fpShell.calls.slice(n).filter((x) => x[0] === 'toast').map((x) => x[1].text); o.same = await c(d[2], d[2]);
      o.bad = [await open('compare'), await open('compare', { a: d[2] }), await open('compare', { a: d[2], b: 'soon' })];
      o.day = await open('day:' + d[5]); o.empty = await open('day:' + d[4]); o.rec = await open('records:Curl'); o.norec = await open('records:Nothing'); o.form = [__form(), cmpOn];
      return o;
    }, Array.from({ length: 13 }, (_, n) => day(n)));
    assert(J(r.slot.slice(0, 2)) === '["lift","2,5"]' && J(r.lifts.slice(0, 2)) === '["lift","1,6"]' && J(r.runs.slice(0, 2)) === '["run","11,12"]' && /^cmpSheetOverlay Legs$/.test(r.slot[2]), 'the pair: ' + J(r));
    assert(r.none === 'stale' && r.mixed === 'invalid' && r.undone === 'invalid' && J(r.said) === '["Nothing to compare on these two days"]' && r.same === 'stale' && J(r.bad) === '["bad-args","bad-args","bad-args"]', 'no pair: ' + J(r));
    assert(/^calDayOverlay /.test(r.day) && r.empty === 'stale' && r.rec === 'prHistOverlay Curl' && r.norec === 'stale' && J(r.form) === '["native",false]', 'the web\'s sheets: ' + J(r));
  });
});

serial('the ways in: Today\'s volume opens the bars of the weeks, a dev route its place or its page; with the web Progress each does what it did', async () => {
  for (const [nav, want] of [['progress', null], ['progress/calendar', { path: [], at: 'month' }], ['progress/day', 'day'], ['progress/records', 'records'], ['progress/goals', { path: ['goals'] }], ['progress/lift:Bench Press', { path: ['lift:Bench Press'] }], ['progress/nowhere', { path: [] }], ['progress/compare', 'compare']]) {
    await withPage('tabs66', { seed: { kt_dev_nav: nav } }, async (app) => {
      await settle(app, 250);
      const r = await ev(app, () => { const m = __models().filter((x) => x.route)[0], l = _prLedger().latest; return { tab: currentTab, form: __form(), route: m ? m.route : null, day: 'day:' + _calActiveDays().pop(), rec: 'records:' + l.name, open: _fpSheetsNodes().map((e) => e.id) }; });
      const path = want === 'day' ? [r.day] : want === 'records' ? [r.rec] : null, route = r.route && (delete r.route.n, r.route);
      assert(r.tab === 'progress' && r.form === 'native' && J(r.open) === J(want === 'compare' ? ['cmpSheetOverlay'] : []) && J(route) === J(want === 'compare' ? null : path ? { path } : want), nav + ': ' + J(r));
    });
  }
  const tile = () => { [...document.querySelectorAll('.kt-glance-tile')].filter((e) => /Volume/.test(e.textContent))[0].click(); return __w(80); };
  await withPage('tabs66', {}, async (app) => {
    await ev(app, tile); const r = await ev(app, () => [currentTab, __form(), __models().pop().route]);
    assert(J(r) === '["progress","native",{"path":[],"n":1,"at":"weeks"}]', 'Today\'s volume: ' + J(r));
  });
  await withPage('tabs66web', {}, async (app) => {
    await ev(app, tile); const r = await ev(app, () => [currentTab, __form(), _prgRoute]);
    assert(J(r) === '["progress","web",null]', 'the web Progress: ' + J(r));
  });
  for (const [nav, open] of [['progress/day', 'calDayOverlay'], ['progress/records', 'prHistOverlay'], ['progress/compare', 'cmpSheetOverlay']]) await withPage('tabs66web', { seed: { kt_dev_nav: nav } }, async (app) => {
    await settle(app, 250); const r = await ev(app, () => [__form(), _fpSheetsNodes().map((e) => e.id)]);
    assert(J(r) === J(['web', [open]]), nav + ' on the web Progress: ' + J(r));
  });
});

serial('what the taps refuse: off, bad-args, stale, busy, failed; an edit needs the log\'s id and its day both; with nothing logged the empty screen and its way to the starter', async () => {
  const say = (app, list) => ev(app, async (list) => { const o = []; for (const [n, a] of list) { const r = await FPScreens.call('progress.' + n, a); o.push(r.ok ? 'ok' : r.error); } return o; }, list);
  await withPage('tabs66', {}, async (app) => {
    const x = await ev(app, () => ({ id: getRuns()[0].id, day: getRuns()[0].date.slice(0, 10) })), id = 'edit:run:' + x.id + ':' + x.day;
    let r = await say(app, [['open', { id }]]); assert(J(r) === '["stale"]', 'off its tab: ' + J(r));
    await ev(app, () => switchTab('progress')); await settle(app);
    r = await say(app, [['read', { what: 'page' }], ['read', { what: 'song', key: 'goals' }], ['read', { what: 'page', key: 'nowhere' }], ['read', { what: 'picture', key: 'month:2026-12' }],
      ['act', {}], ['act', { id: 'week', value: 3 }], ['act', { id: 'week', value: '3' }], ['share', { what: 'x', key: 'a' }], ['share', { what: 'month', key: '2026-12' }],
      ['open', {}], ['open', { id: 'x', args: [] }], ['open', { id: 'edit:run:' + x.id + ':2001-01-01' }], ['open', { id: 'edit:session:' + x.id + ':' + x.day }], ['open', { id: 'edit:run:' + x.id }], ['open', { id: 'start' }]]);
    assert(J(r) === J(['bad-args', 'bad-args', 'stale', 'stale', 'bad-args', 'bad-args', 'ok', 'bad-args', 'stale', 'bad-args', 'bad-args', 'stale', 'stale', 'stale', 'stale']), 'refusals: ' + J(r));
    r = await say(app, [['open', { id }], ['open', { id }]]); await settle(app, 120);
    assert(J(r) === '["ok","busy"]' || J(r) === '["ok","ok"]', 'two in a row: ' + J(r));
    assert(await ev(app, () => _fpSheetsNodes().length) === 1, 'one editor');
    r = await ev(app, async () => {
      document.querySelectorAll(_FP_COVER_SEL).forEach((e) => { if (e.id !== 'wf-view' && e.id !== 'pp-view') e.remove(); });
      window._prgPage = () => { throw new Error('the owner\'s words'); };
      const a = await FPScreens.call('progress.read', { what: 'page', key: 'lift:My lift' });
      return [a, /the owner|My lift/.test(localStorage.getItem('kt_err_log') || ''), /page lift/.test(localStorage.getItem('kt_err_log') || '')];
    });
    assert(J(r) === '[{"ok":false,"error":"failed"},false,true]', 'a page that cannot be built says its kind, no more: ' + J(r));
    await ev(app, () => { localStorage.setItem('kt_native_progress_off', '1'); render(); });
    r = await say(app, [['snapshot', {}], ['read', { what: 'page', key: 'goals' }], ['act', { id: 'week' }], ['open', { id }], ['share', { what: 'month', key: '2026-12' }]]);
    assert(r.every((a) => a === 'off'), 'not shown: ' + J(r));
  });
  const none = { kt_sessions: '[]', kt_runs: '[]', kt_sports: '[]' };
  for (const plan of [true, false]) {
    await withPage('tabs66', { seed: Object.assign({}, none, plan ? {} : { kt_routine: 'null' }) }, async (app) => {
      await ev(app, () => switchTab('progress')); await settle(app);
      const b = await ev(app, () => __models().pop().blocks);
      assert(J(b.map((x) => x.id)) === '["empty","more"]' && b[0].kind === 'empty' && b[0].title === 'Nothing here yet' && b[0].text === 'Your first workout, run or activity starts this page.'
        && J(b[0].button) === J(plan ? { title: 'Go to Log', tap: { tab: 'log' } } : { title: 'Build a plan', tap: { open: 'start' } }), 'nothing logged: ' + J(b));
      const r = await say(app, [['open', { id: 'start' }]]); await settle(app, 150);
      const s = await ev(app, () => [currentTab, !!document.getElementById('starterOverlay')]);
      assert(J([r, s]) === J(plan ? [['stale'], ['progress', false]] : [['ok'], ['log', true]]), 'the starter: ' + J([r, s]));
      if (!plan) await step(app, 'on Log, an ordinary page');
    });
  }
});
