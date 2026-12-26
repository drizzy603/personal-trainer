// fp-spec: self-shelled
// 160: native Log, the page's bridge to it (build 67), as 143 is for Progress.
// - A cold start draws no web Log: #screen holds a stand-in from the first frame until the shell has taken the present;
//   refused, left out of hello's reply, a model that throws or 3 s without an answer give the whole web Log, and a late
//   answer still takes over. What a paint of the web Log sets going besides (the coach's note, the watch, the widget)
//   goes on under the stand-in.
// What is on the glass (__glass) is worked out at every frame from the shell's scene and the page together: 'native', 'web'
// (the web Log or another web tab, whole), 'runner' (the open workout), 'visit' (a page sheet over the native list),
// 'ground' (nothing at all) or 'over' (a whole page over a native list).
const { boot, assert, run } = require('../lib/harness');

let _chain = Promise.resolve();
const only = process.env.FP160_ONLY ? new RegExp(process.env.FP160_ONLY) : null;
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
const NAMES = ['coachHome', 'coach', 'log', 'progress', 'settings', 'tabs'];

// In the page, before its scripts. __lag(name, args): how long the shell takes to hear this call, in ms (its calls stay in
// their order, as over the bridge; null: at once), 'lost' for one it does its part of and never answers.
const INIT = `(() => {
  window.fetch = async (url, o) => { if (String(url).includes('anthropic')) { window.__asked = (window.__asked || 0) + 1; await new Promise((r) => setTimeout(r, window.__noteMs || 0));
    return new Response(JSON.stringify({ id: 'm', type: 'message', role: 'assistant', content: [{ type: 'text', text: '{"message":"A note from the coach","actions":[]}' }], stop_reason: 'end_turn', usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200, headers: { 'content-type': 'application/json' } }); }
    return new Response('', { status: 404 }); };
  const real = {}; let last = 0;
  if (window.Capacitor) Object.defineProperty(Capacitor.Plugins, 'TrovoShell', { configurable: true, get: () => px, set: (v) => Object.assign(real, v) });
  const px = new Proxy(real, { get: (t, k) => typeof t[k] !== 'function' || !window.__lag ? t[k] : (a, b) => {
    const ms = window.__lag(k, a || {}); if (ms === null || ms === undefined) return t[k](a, b);
    const due = last = Math.max(last, performance.now() + (ms === 'lost' ? 0 : ms));
    return new Promise((ok, no) => setTimeout(() => { let r; try { r = Promise.resolve(t[k](a, b)); } catch (e) { r = Promise.reject(e); } if (ms !== 'lost') r.then(ok, no); }, due - performance.now()));
  } });
  window.__w = (ms) => new Promise((r) => setTimeout(r, ms));
  window.__n = () => __fpShell.calls.length;
  window.__msgs = (from, screen) => __fpShell.calls.slice(from || 0).filter((c) => (['present', 'dismiss', 'model'].indexOf(c[0]) >= 0 && c[1] && c[1].screen === (screen || 'log')) || (c[0] === 'sheets' && !screen)).map((c) => c[0] === 'sheets' ? 'sheets ' + c[1].open : c[0]);
  window.__models = () => __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'log').map((c) => JSON.parse(c[1].json));
  window.__toast = () => { const t = document.getElementById('toast'); return t.classList.contains('show') ? t.textContent : ''; };
  window.__form = () => { const s = document.getElementById('screen'), p = s.querySelector('.kt-fp-ph');
    return p ? (p.getAttribute('data-fp-screen') === 'log' && s.children.length === 1 ? 'native' : 'other') : s.querySelector('.log-subtabs') ? 'web' : 'other'; };
  window.__runs = () => { const r = document.getElementById('runner-root'); return r.style.display === 'block' && !!r.firstElementChild; };
  window.__glass = () => {
    const st = __fpShell.state(), sc = st.scene, under = document.documentElement.classList.contains('fp-under'), ph = document.querySelector('#screen>.kt-fp-ph'), t = sc && sc.selected;
    if (!sc || t !== currentTab) return 'moving';
    const nat = st.live && (t === 'coach' ? sc.coach !== 'web' : sc[t] === 'native'), page = under ? 'ground' : t === 'log' && __runs() ? 'runner' : ph ? 'ground' : 'web';
    if (!nat) return page;
    return !st.doc.sheetsOpen ? 'native' : under ? (_fpSheetsOpen() ? 'visit' : 'native') : page === 'runner' ? 'runner' : 'over';
  };
  // every change of what is on the glass, with the frame it came at and the time; __forms: every change of what #screen holds
  window.__frames = 0; window.__seen = []; window.__forms = [];
  const frame = () => {
    try {
      if (window.__fpShell && window._fp && document.getElementById('screen') && typeof _fpSheetsOpen === 'function') {
        window.__frames++;
        const g = __glass(), l = __seen[__seen.length - 1], f = __form();
        if (!l || l[0] !== g) __seen.push([g, __frames, Math.round(performance.now())]);
        if (__forms[__forms.length - 1] !== f) __forms.push(f);
      }
    } catch (e) { window.__seen.push(['error ' + e]); }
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
const how = (app) => ev(app, () => { const s = __fpShell.state(), one = (t) => ({ up: _fpUp(t), off: _fp.off[t] || '', shell: s.scene ? s.scene[t] : null }); return { l: one('log'), p: one('progress'), s: one('settings'), form: __form(), tab: currentTab, coach: _fpCoachMode(), tabs: _fp.tabs.mode }; });
const UP = { up: true, off: '', shell: 'native' };
const DOWN = (why) => ({ up: false, off: why, shell: 'web' });
const seen = (app) => ev(app, () => [__seen.map((x) => x[0]).join(' '), __forms.join(' ')]);
const LAG = 'window.__lag = (k) => /^(hello|present|dismiss|model|sheets|selectTab)$/.test(k) ? 40 : null;';

// ── The declaration ──
serial('under tabs67 hello names the six pieces, then Log\'s model and one present, before the others\'; renders with nothing new send nothing; this iPhone\'s switch off is one dismiss and on again the model and one present, the others and the Coach untouched', async () => {
  await withPage('tabs67', {}, async (app) => {
    const out = await ev(app, async () => {
      const r = { hello: __fpShell.of('hello').map((h) => h.screens), first: __fpShell.calls.filter((c) => (c[0] === 'model' || c[0] === 'present') && /^(log|progress|settings)$/.test(c[1].screen)).map((c) => c[0] + ' ' + c[1].screen) };
      r.model = __models()[0];
      let n = __n(); for (let i = 0; i < 5; i++) { render(); await __w(10); } await __w(30); r.quiet = __msgs(n); r.form = __form();
      const both = async (f) => { n = __n(); f(); render(); await __w(60); return [__msgs(n), ['progress', 'settings', 'coachHome'].map((s) => __msgs(n, s).filter((m) => m !== 'model').length), __form()]; };
      r.off = await both(() => localStorage.setItem('kt_native_log_off', '1'));
      r.on = await both(() => localStorage.removeItem('kt_native_log_off'));
      r.other = await both(() => localStorage.setItem('kt_native_progress_off', '1'));
      return r;
    });
    assert(J(out.hello) === J([NAMES]), 'hello: ' + J(out.hello));
    assert(J(out.first) === J(['model log', 'present log', 'model progress', 'present progress', 'model settings', 'present settings']), 'the models first, one present each: ' + J(out.first));
    const m = out.model;
    assert(m.v === 1 && m.rev > 0 && m.boot && m.today && m.logs >= 0 && m.tokens && m.places.length > 1 && m.places[0].id === 'workout' && m.places[0].pages.length === 7 && !('route' in m), 'the screen: ' + J(Object.keys(m)));
    assert(!out.quiet.length && out.form === 'native', 'five renders: nothing more, the stand-in: ' + J([out.quiet, out.form]));
    assert(J(out.off) === J([['dismiss'], [0, 0, 0], 'web']) && J(out.on) === J([['model', 'present'], [0, 0, 0], 'native']) && J(out.other) === J([[], [1, 0, 0], 'native']), 'the switches: ' + J([out.off, out.on, out.other]));
  });
});

serial('left out from the start, the web Log is there at the first frame: this iPhone\'s switch, FP_LOG false, a binary without the piece (which hears the hello it knows), the policy file', async () => {
  const go = async (shell, o, hello, msgs, l) => withPage(shell, o, async (app) => {
    const r = await ev(app, () => ({ hello: __fpShell.of('hello').map((x) => x.screens), msgs: __msgs().filter((m) => !/sheets/.test(m)), mark: sessionStorage.getItem('fp_log'), forms: __forms.join(' '), under: document.documentElement.classList.contains('fp-under') })), s = await how(app), what = shell + ' ' + J(o);
    assert(J(r) === J({ hello, msgs, mark: null, forms: 'web', under: false }), what + ': ' + J(r));
    assert(s.form === 'web' && !s.l.up && (!l || J([s.l, s.p, s.s]) === J([l, UP, UP])), what + ': ' + J(s));
  });
  const five = NAMES.filter((n) => n !== 'log');
  await go('tabs67', { seed: { kt_native_log_off: '1' } }, [NAMES], ['dismiss'], DOWN(''));
  await go('tabs67', { init: off('FP_LOG') }, [five], [], DOWN(''));
  await go('tabs67web', {}, [NAMES], [], DOWN(''));
  await go('tabs66', {}, [five], []);
  await go('tabs65', {}, [five.filter((n) => n !== 'progress')], []);
  await go('coach63', {}, [['coach']], []);
});

// ── The cold start ──
serial('a cold start, hello and the present each on their way for a while: the ground, then the native Log, and no web Log in #screen at any frame; both rooms; hello late, the present late, the workout\'s day and a rest day; a toast said meanwhile is the shell\'s', async () => {
  for (const [what, o] of [['heavyweight', {}], ['dark', { seed: { kt_theme: 'dark' } }], ['hello late', { init: 'window.__fpShellHelloDelay = 700;' }], ['the present late', { init: LAG + 'window.__lag = (k, a) => k === "present" && a.screen === "log" ? 900 : 40;' }]]) {
    const app = await pageBoot('tabs67', Object.assign({}, o, { init: LAG + (o.init || '') }));
    try {
      await ev(app, () => { showToast('early'); });
      await app.page.waitForFunction(() => window._fp && _fp.over.log.up, null, { timeout: 15000 }); await settle(app, 120);
      const r = await seen(app), t = await ev(app, () => [__fpShell.of('toast').map((x) => x.text).indexOf('early') >= 0, __toast(), sessionStorage.getItem('fp_log')]), s = await how(app);
      assert(J(r) === '["ground native","native"]' && J(s.l) === J(UP) && s.form === 'native' && J(t) === '[true,"","1"]', what + ': ' + J([r, s, t]));
    } finally { await app.close(); }
  }
});

serial('the ways out of a cold start: hello leaves Log out, the present refused, a model that cannot be built, hello failing: the whole web Log at once, no try after it, the others native where the tab bar stays', async () => {
  const go = async (what, o, want, forms) => {
    const app = await pageBoot('tabs67', Object.assign({}, o, { init: LAG + (o.init || '') }));
    try {
      await app.page.waitForFunction(() => window.__form && __form() === 'web', null, { timeout: 15000 }); await settle(app, 300);
      const g = await seen(app), r = await ev(app, async () => { const n = __n(); render(); switchTab('progress'); switchTab('log'); await __w(200); return [__msgs(n).filter((m) => !/sheets/.test(m)), !!document.querySelector('#screen .kt-hero'), document.documentElement.classList.contains('fp-under')]; }), s = await how(app);
      assert(J(r) === '[[],true,false]' && J([s.l.up, s.l.off, s.form]) === J([false, want, 'web']) && s.p.up === s.tabs && /^ground web/.test(g[0]) && !/over/.test(g[0]) && /^native web/.test(g[1]), what + ': ' + J([g, r, s]));
    } finally { await app.close(); }
  };
  await go('left out', { init: 'window.__fpShellOff = ["log"];' }, '');
  await go('refused', { init: 'window.__lag = (k, a) => { if (k === "present" && a.screen === "log") { __fpShell.refuse.present = "no-model: refused by the spec"; setTimeout(() => { __fpShell.refuse = {}; }, 41); } return 40; };' }, 'present');
  await go('a broken model', { init: 'const _s = setInterval(() => { if (window._lgModel) { window._lgModel = () => { throw new Error("broken"); }; clearInterval(_s); } }, 0);' }, 'model');
  await go('hello fails', { init: 'window.__fpShellThrow = ["hello"];' }, 'tabs');
});

serial('3 s of a page somebody sees without an answer give the whole web Log, to hello and to the present alike, and its toast is said there; the late answer still takes the tab over', async () => {
  for (const which of ['hello', 'present']) {
    const app = await pageBoot('tabs67', { init: which === 'hello' ? 'window.__fpShellHelloHold = true;' : 'window.__lag = (k, a) => k === "present" && a.screen === "log" ? 4500 : null;' });
    try {
      const t0 = await ev(app, async () => { showToast('early'); for (let i = 0; i < 400 && __form() !== 'web'; i++) await __w(10); await __w(80); return [__form(), __seen.map((x) => x[0]).join(' '), (__seen[1] || [])[2] - __seen[0][2], __toast(), _fpToShell()]; });
      assert(t0[0] === 'web' && t0[1] === 'ground web' && t0[2] > 2500 && t0[2] < 4200 && t0[3] === 'early' && !t0[4], which + ', the web Log after 3 s: ' + J(t0));
      if (which === 'hello') await ev(app, () => { __fpShellHelloGo(); });
      await app.page.waitForFunction(() => _fp.over.log.up, null, { timeout: 8000 }); await settle(app, 100);
      const r = await seen(app), s = await how(app);
      assert(J(r) === '["ground web native","native web native"]' && J(s.l) === J(UP), which + ', the late answer: ' + J([r, s]));
    } finally { await app.close(); }
  }
});

serial('a reload under native Log is taken over with no present, never the web Log; one switched off meanwhile is dismissed, one the page leaves out is the web\'s; the shell\'s fallback and screens.off give the web Log whole', async () => {
  await withPage('tabs67', {}, async (app) => {
    await app.reload(); await ready(app);
    let r = await ev(app, () => [__msgs().filter((m) => !/model|sheets/.test(m)), __fpShell.sent.filter((s) => s[0] === 'log.snapshot').map((s) => [s[2] && s[2].ok, JSON.parse(s[2].json).boot === _fpBoot])]), g = await seen(app);
    assert(J(r) === '[[],[[true,true]]]' && J(g) === '["native","native"]', 'taken over: ' + J([r, g]));
    r = await ev(app, async () => { const n = __n(), a = await FPScreens.call('screens.off', { screen: 'log', why: 'policy' }); return [a, __form(), __msgs(n), await FPScreens.call('log.snapshot', {}), document.documentElement.classList.contains('fp-under')]; });
    assert(J(r) === J([{ ok: true }, 'web', [], { ok: false, error: 'off' }, false]), 'screens.off: ' + J(r));
    await ev(app, () => { localStorage.setItem('kt_native_log_off', '1'); }); await app.reload(); await ready(app);
    r = await ev(app, () => __msgs().filter((m) => !/sheets/.test(m)));
    const s = await how(app); assert(J(r) === '["dismiss"]' && J([s.l, s.p, s.s, s.form]) === J([DOWN(''), UP, UP, 'web']), 'not wanted: ' + J([r, s]));
  });
  await withPage('tabs67', {}, async (app) => {
    await ev(app, () => __fpShell.fallBack('policy')); await settle(app, 80);
    const s = await how(app); assert(s.l.off === 'needs' && s.form === 'web' && !s.tabs, 'the fallback: ' + J(s));
  });
});

serial('under the stand-in a look at Log sets going what the web\'s does: the coach\'s note asked for once, its landing sends the model; put away today it is not asked for, on Body and + it is not; the plan goes to the watch and the widget; the week stays inside the programme', async () => {
  const at = async (shell, seed, init) => {
    const app = await pageBoot(shell, { seed, init: 'window.__noteMs = 250; window.__sums = 0;' + 'setTimeout(function(){ Capacitor.Plugins.TrovoWidget.updateSummary = () => { window.__sums++; return Promise.resolve({}); }; }, 0);' + (init || '') });
    try {
      await app.page.waitForFunction(() => window._fp && _fp.hello, null, { timeout: 15000 });
      if (shell === 'tabs67') await app.page.waitForFunction(() => _fp.over.log.up, null, { timeout: 5000 });
      const n = await ev(app, () => __n()); await settle(app, 1500);
      return await ev(app, (n) => ({ asked: window.__asked || 0, note: !!(coachCard && /note from/.test(coachCard.message)), watch: __mock.updateContext.length > 0, sums: __sums > 0, week: currentWeek, form: __form(), n: __n() - n }), n);
    } finally { await app.close(); }
  };
  for (const seed of [{}, { kt_coach_card_off: 'today' }]) {
    const init = seed.kt_coach_card_off ? '(function(){ var d = new Date(), p = function (n) { return String(n).padStart(2, "0"); }; localStorage.setItem("kt_coach_card_off", d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate())); })();' : '';
    const web = await at('tabs67web', {}, init), nat = await at('tabs67', {}, init);
    assert(web.form === 'web' && nat.form === 'native' && J([nat.asked, nat.note, nat.watch, nat.sums]) === J([web.asked, web.note, web.watch, web.sums]) && nat.watch && nat.sums && nat.week === web.week, J(seed) + ': ' + J([web, nat]));
  }
  await withPage('tabs67', {}, async (app) => {
    const r = await ev(app, async () => {
      const o = {}; coachCard = null; coachCardDismissed = false; coachCardLoading = false; invalidateCoachCard(); localStorage.removeItem('kt_coach_card_off');
      window.getTodayActivity = () => ({ type: 'rest', dayName: 'Rest' }); window._doneToday = () => null;
      window.__asked = 0; window.__noteMs = 100; switchLogSub('body'); await __w(60); switchLogSub('sport'); await __w(60); o.other = __asked;
      switchLogSub('workout'); await __w(20); o.asked = __asked; const was = _fp.over.log.sum; let draws = 0; const rr = window.render; window.render = function () { draws++; return rr.apply(this, arguments); };
      await __w(200); o.draws = draws; o.card = !!coachCard; o.form = __form(); window.render = rr;
      currentWeek = 99; render(); o.week = currentWeek <= getTotalWeeks();
      return o;
    });
    assert(J(r) === '{"other":0,"asked":1,"draws":1,"card":true,"form":"native","week":true}', 'the note: ' + J(r));
  });
});
