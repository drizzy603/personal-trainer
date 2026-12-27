// fp-spec: self-shelled
// 160: native Log, the page's bridge to it (build 67), as 143 is for Progress.
// - A cold start draws no web Log: #screen holds a stand-in from the first frame until the shell has taken the present;
//   refused, left out of hello's reply, a model that throws or 3 s without an answer give the whole web Log, and a late
//   answer still takes over. What a paint of the web Log sets going besides (the coach's note, the watch, the widget)
//   goes on under the stand-in.
// - An open workout has Log to itself: the native Log goes as it opens and is presented again as it closes, over the
//   workout's last frame, which takes no touch meanwhile (0.4 s at most, then the web Log is there whole).
// - A path of the page into Log goes with the model as its route until log.at says where the iPhone stands; the link on
//   each kind of day, the tools' routes, midnight, a workout's minutes.
// - A walk at random over all of it (the last case, about a minute).
// What is on the glass (__glass) is worked out at every frame from the shell's scene and the page together: 'native', 'web'
// (the web Log or another web tab, whole), 'runner' (the open workout), 'visit' (a page sheet over the native list),
// 'ground' (nothing at all) or 'over' (a whole page over a native list).
const { boot, assert, run } = require('../lib/harness');
const { plan, isoOf } = require('../lib/planned');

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
  const real = {}, line = []; let last = 0;
  if (window.Capacitor) Object.defineProperty(Capacitor.Plugins, 'TrovoShell', { configurable: true, get: () => px, set: (v) => Object.assign(real, v) });
  const px = new Proxy(real, { get: (t, k) => typeof t[k] !== 'function' || !window.__lag ? t[k] : (a, b) => {
    const ms = window.__lag(k, a || {}); if (ms === null || ms === undefined) return t[k](a, b);
    const due = last = Math.max(last, performance.now() + (ms === 'lost' ? 0 : ms));
    return new Promise((ok, no) => {
      const job = () => { let r; try { r = Promise.resolve(t[k](a, b)); } catch (e) { r = Promise.reject(e); } if (ms !== 'lost') r.then(ok, no); };
      line.push(job); setTimeout(() => { while (line.indexOf(job) >= 0) line.shift()(); }, due - performance.now());   // two timers can come in the other order
    });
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
    if (st.doc.sheetsOpen && t === 'coach') return _fpSheetsOpen() ? 'visit' : 'native';   // over the Coach a sheet stands on the page's stand-in, since build 61
    return !st.doc.sheetsOpen ? 'native' : under ? (_fpSheetsOpen() ? 'visit' : 'native') : page === 'runner' ? 'runner' : 'over';
  };
  // every change of what is on the glass, with the frame it came at and the time; __forms: every change of what #screen holds
  window.__frames = 0; window.__seen = []; window.__forms = [];
  const frame = () => {
    try {
      if (window.__fpShell && window._fp && document.getElementById('screen') && typeof _fpSheetsOpen === 'function') {
        window.__frames++;
        const g = __glass(), l = __seen[__seen.length - 1], f = __form();
        if (!l || l[0] !== g) __seen.push([g, __frames, Math.round(performance.now()), currentTab, _fp.over.log.cold, !!localStorage.getItem('kt_native_log_off')]);
        if (__forms[__forms.length - 1] !== f) __forms.push(f);
        const now = performance.now(), dead = document.getElementById('runner-root').inert;   // how long at most the workout's last frame took no touch
        window.__deadAt = dead ? window.__deadAt || now : 0; if (dead) window.__dead = Math.max(window.__dead || 0, now - __deadAt);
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
    // a later model of Log's own (its card or its Health read landed since) is no part of the declarations
    assert(/^\["model log","present log","model progress","present progress","model settings","present settings"(,"model log")*\]$/.test(J(out.first)), 'the models first, one present each: ' + J(out.first));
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

// ── The long visit: a workout open on the phone ──
// A programme whose every day is of one kind, so that today is, whatever day the spec runs on.
const every = (type, o, on) => { const d = on ? new Date(on) : new Date(); d.setHours(12); d.setDate(d.getDate() - (d.getDay() + 6) % 7); return plan(Object.assign({ days: Array(7).fill(type), week: 6, monday: isoOf(d) }, o || {})); };
const LIFT = every('Push', { seed: { kt_apikey: 'sk-ant-api03-test' } });
const WALK = LAG + 'window.__lag = ((f) => (k, a) => window.__lagTo && window.__lagTo(k, a) !== undefined ? window.__lagTo(k, a) : f(k, a))(window.__lag);';
// what was on the glass since frame n (what stood there first included), and the calls since call i
const since = (app, m) => ev(app, (m) => ({ glass: __seen.filter((x, i) => x[0] !== 'moving' && (x[1] > m.f || !__seen[i + 1] || __seen[i + 1][1] > m.f)).map((x) => x[0]).filter((g, i, a) => g !== a[i - 1]).join(' '), msgs: __msgs(m.n).filter((x) => x !== 'model').join(' '), forms: __forms.slice(m.k).join(' ') }), m);
const mark = (app) => ev(app, () => ({ f: __frames, n: __n(), k: __forms.length }));
const press = (app, text) => ev(app, (text) => { const b = [...document.querySelectorAll('button')].filter((x) => x.offsetParent !== null && x.textContent.trim().startsWith(text)).pop(); if (!b) throw new Error('no button ' + text); b.click(); }, text);
const act = (app, id, value) => ev(app, (a) => FPScreens.call('log.act', a), value === undefined ? { id } : { id, value });
const native = (app) => app.page.waitForFunction(() => _fp.over.log.up && _fpUp('log'), null, { timeout: 15000 }).then(() => settle(app, 80));
const withDay = async (seed, o, fn) => { const app = await pageBoot('tabs67', Object.assign({ seed: Object.assign({}, seed, { kt_theme: (o && o.theme) || 'heavyweight' }) }, o || {}, { init: WALK + ((o && o.init) || '') })); try { await native(app); await fn(app); } finally { await app.close(); } };
const OPEN = 200;   // longer than three frames and the shell's 40 ms

serial('START from the native list: its overview is a visit; Begin workout goes over it with the page in front, dismiss before sheets false; finished, the present goes first, the last frame stands dead to touches until its answer, and COMPLETE is a visit over the native list: never the web Log, never the ground', async () => {
  for (const theme of ['heavyweight', 'dark']) await withDay(LIFT, { theme }, async (app) => {
    let m = await mark(app), r = await act(app, 'start', 'Push');
    assert(J(r) === '{"ok":true}', 'start: ' + J(r)); await settle(app, OPEN);
    r = await since(app, m); assert(r.glass === 'native visit' && r.msgs === 'sheets true' && !r.forms, 'the overview: ' + J(r));
    m = await mark(app); await press(app, 'Begin workout'); await settle(app, OPEN);
    r = await since(app, m); let s = await how(app);
    assert(r.glass === 'visit runner' && r.msgs === 'dismiss sheets false' && !r.forms && J(s.l) === J(DOWN('')) && s.form === 'native', 'Begin workout: ' + J([r, s]));
    assert(J(await act(app, 'resume')) === '{"ok":false,"error":"off"}' && await ev(app, () => !_fpCovered() && !_fpToShell() && !document.getElementById('runner-root').inert), 'the page has Log to itself');
    // finished
    await ev(app, () => { runnerToggleEngaged(); runnerCompleteSet(); }); await settle(app, 100); m = await mark(app);
    r = await ev(app, async () => { runnerFinishSession(); const el = document.getElementById('runner-root'); return [el.style.display, el.inert, document.getElementById('runner-seal').inert, __form()]; });
    assert(J(r) === '["block",true,true,"native"]', 'the last frame stands: ' + J(r)); await settle(app, 700);
    r = await since(app, m); s = await how(app);
    assert(r.glass === 'runner native visit' && r.msgs === 'present sheets true' && !r.forms && J(s.l) === J(UP), 'finished: ' + J([r, s]));
    m = await mark(app); await ev(app, () => closeCompleteSheet()); await settle(app, 400); r = await since(app, m);
    assert(r.glass === 'visit native' && r.msgs === 'sheets false' && await ev(app, () => { const e = document.getElementById('runner-root'); return e.style.display === 'none' && !e.inert && __models().pop().logs > __models()[0].logs; }), 'COMPLETE closed: ' + J(r));
  });
});

serial('a workout opened with no sheet: the page draws it behind the native list and the list goes with the third frame; closed again before that, nothing is said; left with nothing logged, by its Discard sheet, by the watch, and for another day\'s workout; opened from another tab the native list is not seen', async () => {
  await withDay(LIFT, {}, async (app) => {
    const open = async (f, arg) => { const m = await mark(app); await ev(app, f, arg); await settle(app, OPEN); return since(app, m); };
    let r = await ev(app, async () => { const n = __n(), f = __frames; let at = null; const iv = setInterval(() => { if (at === null && __msgs(n).indexOf('dismiss') >= 0) at = __frames - f; }, 1); openDeckRunner('Pull'); const now = [__msgs(n).length, __runs()]; await __w(200); clearInterval(iv); return [now, at]; });
    assert(J(r[0]) === '[0,true]' && r[1] >= 3, 'the third frame: ' + J(r));
    r = await open(() => { confirmCloseRunner(); }); assert(r.glass === 'runner native' && r.msgs === 'present' && !r.forms, 'left: ' + J(r));
    r = await open(() => { openDeckRunner('Pull'); closeDeckRunner(); }); assert(r.glass === 'native' && r.msgs === '' && !r.forms, 'in one task: ' + J(r));
    r = await open(async () => { openDeckRunner('Pull'); await new Promise((ok) => requestAnimationFrame(ok)); closeDeckRunner(); }); assert(r.glass === 'native' && r.msgs === '' && !r.forms, 'after a frame: ' + J(r));
    r = await open(() => FPScreens.call('log.act', { id: 'start', value: 'Pull' })); assert(r.glass === 'native runner' && r.msgs === 'dismiss', 'another day by its act: ' + J(r));
    await ev(app, () => { runnerToggleEngaged(); runnerCompleteSet(); });
    r = await open(() => { confirmCloseRunner(); }); assert(r.glass === 'runner' && r.msgs === 'sheets true', 'its sheet: ' + J(r));
    let m = await mark(app); await press(app, 'Discard'); await settle(app, OPEN); r = await since(app, m); assert(r.glass === 'runner native' && r.msgs === 'present sheets false' && !r.forms, 'discarded: ' + J(r));
    // another day over one with nothing logged, and the watch's end
    await open(() => { openDeckRunner('Pull'); }); r = await open(() => { openDeckRunner('Legs'); }); assert(r.glass === 'runner' && r.msgs === '' && await ev(app, () => runnerSession.type) === 'Legs', 'another day: ' + J(r));
    r = await open(() => { closeDeckRunner(); setTimeout(drainWatchSessions, 60); }); assert(r.glass === 'runner native' && r.msgs === 'present', 'the watch ends it: ' + J(r));
    // from another tab
    for (const t of ['progress', 'settings', 'coach']) {
      await open(() => { openDeckRunner('Pull'); }); await ev(app, () => { runnerToggleEngaged(); runnerCompleteSet(); }); await ev(app, () => { runnerOpen = false; runnerResumePending = true; paintRunner(); }); await settle(app, OPEN);
      await ev(app, (t) => { switchTab(t); }, t); await settle(app, OPEN);
      r = await open(() => { openDeckRunner(); }); assert(/^(native|visit) runner$/.test(r.glass) && r.msgs === 'dismiss' && await ev(app, () => __fpShell.calls.filter((c) => c[0] === 'dismiss' || c[0] === 'selectTab').pop()[0]) === 'selectTab', t + ', the dismiss before the tab: ' + J(r));
      await ev(app, () => { closeDeckRunner(); }); await settle(app, OPEN);
    }
  });
});

serial('Log left and entered with a workout open, by the bar and by the page: the workout there, the others native, one present in all once it closes, also closed while another tab is on; a reload in the middle starts cold on the native list with Resume; Discard asks the shell\'s way', async () => {
  await withDay(LIFT, {}, async (app) => {
    await ev(app, () => { openDeckRunner('Push'); runnerToggleEngaged(); runnerCompleteSet(); }); await settle(app, OPEN);
    let m = await mark(app), r;
    for (const how2 of ['bar', 'page']) for (const t of ['progress', 'log', 'settings', 'log', 'coach', 'log']) { await ev(app, ([w, t]) => (w === 'bar' ? __fpShell.tap(t) : void switchTab(t)), [how2, t]); await settle(app, 160); }
    r = await since(app, m); assert(r.glass === 'runner native runner native runner native runner native runner native runner native runner' && r.msgs === '', 'to and fro: ' + J(r));
    await ev(app, () => __fpShell.tap('settings')); await settle(app, OPEN); m = await mark(app);
    await ev(app, () => { closeDeckRunner(); }); await settle(app, OPEN); await ev(app, () => __fpShell.tap('log')); await settle(app, OPEN);
    r = await since(app, m); assert(r.glass === 'native' && r.msgs === 'present', 'closed under Settings: ' + J(r));
    await ev(app, () => { openDeckRunner('Push'); runnerToggleEngaged(); runnerCompleteSet(); _flushRunnerDraft(); }); await settle(app, OPEN);
    await app.reload(); await native(app); r = await seen(app); let s = await how(app);
    assert(J(r) === '["ground native","native"]' && J(s.l) === J(UP) && await ev(app, () => runnerResumePending && !runnerOpen), 'a reload: ' + J([r, s]));
    m = await mark(app); r = await act(app, 'resume'); await settle(app, OPEN); r = [r, await since(app, m)];
    assert(r[0].ok && r[1].glass === 'native runner' && r[1].msgs === 'dismiss' && await ev(app, () => _runnerLoggedSets()) === 1, 'Resume: ' + J(r));
    await ev(app, () => _flushRunnerDraft()); await app.reload(); await native(app); r = await act(app, 'discard'); await settle(app);
    const c = await ev(app, () => __fpShell.of('confirm')); assert(r.ok && c.length === 1 && c[0].title === 'Discard workout?' && c[0].confirm === 'Discard workout' && c[0].tone === 'danger', 'it asks: ' + J([r, c]));
    m = await mark(app); r = await ev(app, async (id) => { const a = await FPScreens.call('confirm', { id, yes: true }); await __w(200); return [a.ok, _runnerInProgress(), localStorage.getItem('kt_runner_draft'), JSON.stringify(__models().pop()).indexOf('Resume')]; }, c[0].id);
    assert(J(r) === '[true,false,null,-1]' && (await since(app, m)).glass === 'native', 'gone: ' + J(r));
    r = [await act(app, 'resume'), await act(app, 'discard'), await act(app, 'start', 'Yoga'), await act(app, 'start'), await act(app, 'start', 5)];
    assert(J(r) === J([1, 2, 3, 4].map(() => ({ ok: false, error: 'stale' })).concat({ ok: false, error: 'bad-args' })), 'nothing there: ' + J(r));
  });
});

serial('Discard asked of a waiting workout that the widget\'s link then opens under the question: yes discards it and Log is there, native and web alike, no emptied workout over it; no leaves it open', async () => {
  const left = Object.assign({}, LIFT);
  await withDay(LIFT, {}, async (app) => { left.kt_runner_draft = await ev(app, async () => { openDeckRunner('Push'); runnerToggleEngaged(); runnerCompleteSet(); _flushRunnerDraft(); return localStorage.getItem('kt_runner_draft'); }); });
  const at = (app) => ev(app, () => { const e = document.getElementById('runner-root'), f = document.elementFromPoint(innerWidth / 2, innerHeight * 0.6); return [__glass(), runnerOpen, _runnerInProgress(), !!(f && f.closest('#runner-root')), e.style.display, runnerRestTick === null, localStorage.getItem('kt_runner_draft') === null]; });
  for (const yes of [true, false]) await withDay(left, {}, async (app) => {
    assert((await act(app, 'discard')).ok, 'it asks'); await settle(app);
    await ev(app, () => { _handleDeepLink('trovo://start'); }); await settle(app, 400);
    let r = await at(app); assert(r[0] === 'runner' && r[1], 'the link opens it: ' + J(r));
    const m = await mark(app); await ev(app, (yes) => FPScreens.call('confirm', { id: __fpShell.of('confirm').pop().id, yes }), yes); await settle(app, 400);
    r = [await at(app), await since(app, m)];
    assert(yes ? J(r[0]) === '["native",false,false,false,"none",true,true]' && r[1].glass === 'runner native' && r[1].msgs === 'present' : r[0][0] === 'runner' && r[0][1] && r[0][2] && r[0][3], (yes ? 'discarded: ' : 'kept: ') + J(r));
    if (yes) { await ev(app, () => { openDeckRunner('Pull'); }); await settle(app, OPEN); r = await at(app); assert(r[0] === 'runner' && r[1] && r[3], 'the next one: ' + J(r)); }
  });
  for (const shell of ['tabs67web', 'tabs66', 'none']) {
    const app = await pageBoot(shell, { seed: left });
    try {
      await app.page.waitForFunction(() => document.querySelector('.kt-resume-discard')); await ev(app, () => document.querySelector('.kt-resume-discard').click());
      await ev(app, () => { _handleDeepLink('trovo://start'); }); await settle(app, 400); await press(app, 'Discard workout'); await settle(app, 300);
      const r = await ev(app, () => [runnerOpen, _runnerInProgress(), document.getElementById('runner-root').style.display, __form(), !!document.querySelector('#screen .kt-hero'), localStorage.getItem('kt_runner_draft')]);
      assert(J(r) === '[false,false,"none","web",true,null]', shell + ': ' + J(r));
    } finally { await app.close(); }
  }
});

serial('the shell\'s answers to a closed workout: late, the last frame goes after .4 s and the web Log is there whole, then the native one; refused and a model that throws, the web Log at once and for good; never, the web Log answers taps; the switch turned off meanwhile', async () => {
  const go = async (o, fn) => withDay(LIFT, o, async (app) => { await ev(app, () => { openDeckRunner('Push'); }); await settle(app, OPEN); await fn(app); });
  const close = async (app, wait) => { const m = await mark(app); await ev(app, () => { closeDeckRunner(); }); await settle(app, wait); return since(app, m); };
  await go({}, async (app) => {
    await ev(app, () => { window.__lagTo = (k) => (k === 'present' ? 900 : undefined); });
    const m = await mark(app); await ev(app, () => { closeDeckRunner(); showToast('left'); }); await settle(app, 250);
    let r = await ev(app, () => [__glass(), document.getElementById('runner-root').inert, __toast()]); assert(J(r) === '["runner",true,""]', 'standing: ' + J(r));
    await settle(app, 350); r = await ev(app, () => [__glass(), __form(), !!document.querySelector('#screen .kt-hero'), __toast(), document.getElementById('runner-root').style.display]); assert(J(r) === '["web","web",true,"left","none"]', 'then the web Log: ' + J(r));
    await settle(app, 700); r = await since(app, m); const s = await how(app); assert(r.glass === 'runner web native' && r.msgs === 'present' && J(s.l) === J(UP), 'then the native one: ' + J([r, s]));
  });
  await go({}, async (app) => {
    await ev(app, () => { __fpShell.refuse.present = 'off: refused by the spec'; });
    const r = await close(app, OPEN), s = await how(app); assert(r.glass === 'runner web' && r.msgs === 'present dismiss' && J(s.l) === J(DOWN('present')) && s.form === 'web', 'refused: ' + J([r, s]));
  });
  await go({}, async (app) => {
    await ev(app, () => { window._lgModel = () => { throw new Error('broken'); }; });
    const r = await close(app, OPEN), s = await how(app); assert(r.glass === 'runner web' && r.msgs === '' && s.l.off === 'model' && s.form === 'web', 'a broken model: ' + J([r, s]));
  });
  await go({}, async (app) => {
    await ev(app, () => { window.__lagTo = (k) => (k === 'present' ? 'lost' : undefined); }); await close(app, 600);
    const r = await ev(app, () => { [...document.querySelectorAll('#screen .log-subtab')].filter((b) => b.textContent === 'Body')[0].click(); return [logSubTab, __form(), _fpWaits(), document.documentElement.classList.contains('fp-under')]; });
    assert(J(r) === '["body","web",false,false]', 'never answered: ' + J(r));
  });
  // closed while another tab is on, Log entered before the shell has answered: the stand-in as at a cold start, .4 s at most (lost: the
  // shell shows its own then, and the page behind it is whole)
  for (const [ms, glass] of [[250, 'native ground native'], [900, 'native ground web native'], ['lost', 'native ground native']]) await go({}, async (app) => {
    await ev(app, () => __fpShell.tap('settings')); await settle(app, OPEN); const m = await mark(app);
    await ev(app, async (ms) => { window.__lagTo = (k) => (k === 'present' ? ms : undefined); closeDeckRunner(); await __w(20); __fpShell.tap('log'); }, ms); await settle(app, 1300);
    const r = await since(app, m), f = await ev(app, () => [__form(), document.documentElement.classList.contains('fp-under')]);
    assert(r.glass === glass && J(f) === J(ms === 'lost' ? ['web', false] : ['native', true]), 'entered early, ' + ms + ': ' + J([r, f]));
  });
  await go({}, async (app) => {
    await ev(app, () => { localStorage.setItem('kt_native_log_off', '1'); });
    const r = await close(app, OPEN), s = await how(app); assert(r.glass === 'runner web' && r.msgs === '' && s.form === 'web' && J(s.l) === J(DOWN('')), 'switched off: ' + J([r, s]));
  });
});

serial('a workout resumed before hello has answered, by a link: it is on the glass by itself, Log is declared the page\'s, and closing it brings the native Log', async () => {
  const app = await pageBoot('tabs67', { seed: LIFT, init: WALK });
  try {
    await native(app); await ev(app, () => { openDeckRunner('Push'); runnerToggleEngaged(); runnerCompleteSet(); _flushRunnerDraft(); sessionStorage.setItem('__late', '1'); }); await settle(app, OPEN);
    await app.page.addInitScript('if (sessionStorage.getItem("__late")) window.__fpShellHelloHold = true;');
    await app.reload(); await ev(app, async () => { _handleDeepLink('trovo://start'); await __w(300); });
    let r = await seen(app); assert(J(r) === '["ground runner","native"]', 'resumed: ' + J(r));
    await ev(app, () => { __fpShellHelloGo(); }); await settle(app, OPEN);
    r = [await seen(app), await ev(app, () => __msgs().filter((m) => !/sheets/.test(m)))]; assert(J(r) === '[["ground runner","native"],["dismiss"]]', 'hello: ' + J(r));
    await ev(app, () => { closeDeckRunner(); }); await settle(app, OPEN); r = await seen(app); assert(J(r) === '["ground runner native","native"]', 'closed: ' + J(r));
  } finally { await app.close(); }
});

// ── Places, links, midnight ──
const route = (app) => ev(app, () => (__models().pop() || {}).route || null);
serial('a path of the page into a place of Log goes with the model as route, its number rising, again with every model until the iPhone says where it stands; where it stands moves the page\'s sub-tab, looks for a workout in Health as the web\'s switch does and asks for nothing back; an unpinned activity shown for the visit; what it refuses', async () => {
  await withDay(LIFT, {}, async (app) => {
    const r = await ev(app, async () => {
      const o = { ways: [] }; let asked = 0; window.checkRecentHealthRun = () => { asked++; }; const last = () => __models().pop();
      for (const s of ['run', 'body', 'Tennis', 'sport', 'workout']) { asked = 0; switchLogSub(s); await __w(560); const m = last(); o.ways.push([s, m.route, m.places.some((p) => p.id === m.route.place), asked]); }
      lsSet('kt_bw', [{ id: 5, date: todayISO(), weight: 181 }].concat(getBodyWeights())); render(); await __w(130); o.again = last().route;
      let n = __n(); o.at = await FPScreens.call('log.at', { place: 'workout', day: todayISO() }); await __w(130); o.quiet = [__msgs(n), logSubTab];
      lsSet('kt_bw', getBodyWeights().slice(1)); render(); await __w(130); o.none = last().route || null;
      asked = 0; n = __n(); o.moved = [await FPScreens.call('log.at', { place: 'run' }), logSubTab, last().route || null]; await __w(560); o.health = asked;
      o.other = [await FPScreens.call('log.at', { place: 'sport:Tennis', path: ['goals'], form: 'run' }), logSubTab]; o.body = [await FPScreens.call('log.at', { place: 'body' }), logSubTab];
      o.bad = []; for (const a of [{}, { place: 'nowhere' }, { place: 'sport:Nowhere' }, { place: 'run', day: 'monday' }, { place: 'run', path: 'goals' }, { place: 'run', path: [1] }, { place: 'run', form: 2 }]) o.bad.push((await FPScreens.call('log.at', a)).error);
      o.still = logSubTab; switchTab('progress'); await __w(130); switchLogSub('run'); o.away = [logSubTab, currentTab]; await __w(130); switchTab('log'); await __w(130); o.back = last().route;
      return o;
    });
    const want = [['run', 'run', 1], ['body', 'body', 0], ['Tennis', 'sport:Tennis', 1], ['sport', 'plus', 1], ['workout', 'workout', 0]].map(([s, place, h], i) => [s, { path: [], n: i + 1, place }, true, h]);
    assert(J(r.ways) === J(want) && J(r.again) === J(want[4][1]), 'the ways: ' + J([r.ways, r.again]));
    assert(r.at.ok && J(r.quiet) === '[[],"workout"]' && r.none === null, 'where it stands ends it: ' + J([r.at, r.quiet, r.none]));
    assert(J(r.moved) === '[{"ok":true},"run",null]' && r.health === 1 && J([r.other, r.body]) === '[[{"ok":true},"Tennis"],[{"ok":true},"body"]]', 'the sub-tab follows: ' + J([r.moved, r.health, r.other, r.body]));
    assert(J(r.bad) === J(Array(7).fill('bad-args')) && r.still === 'body', 'refused: ' + J([r.bad, r.still]));
    assert(J(r.away) === '["run","progress"]' && r.back.place === 'run' && r.back.n === 6, 'asked for under another tab: ' + J([r.away, r.back]));
  });
});

serial('trovo://start on each kind of day, on the native Log and at a cold start: a lift day\'s overview, a run day its form, an activity\'s place and form, an empty day the build sheet, a rest day, before the start and no programme today\'s page with no red words, a day that is done lands there', async () => {
  const today = () => { const d = new Date(); return isoOf(d); };
  const soon = () => { const d = new Date(); d.setHours(12); d.setDate(d.getDate() + 8 - (d.getDay() || 7)); return isoOf(d); };
  const lift = { id: 77, date: today(), type: 'Push', week: 6, note: '', prs: [], exercises: [{ name: 'Bench Press', sets: 1, reps: [8], weight: 185, weightLog: [185], rpe: 8 }] };
  const days = [
    ['lift', LIFT, 'workout', undefined, 'sessionOverviewOverlay'],
    ['lift, done', every('Push', { seed: { kt_sessions: J([lift]) } }), 'workout', undefined, ''],
    ['run', every('Run'), 'run', 'run', ''],
    ['an activity', every('Tennis'), 'sport:Tennis', 'activity:Tennis', ''],
    ['empty', every('Arms', { edit: (r) => r.weeks.forEach((w) => { w.arms = []; }) }), 'workout', undefined, 'buildDayOverlay'],
    ['rest', every('Rest'), 'workout', undefined, ''],
    ['before the start', every('Push', { week: 1, monday: soon() }), 'workout', undefined, ''],
    ['no programme', Object.assign(every('Push', { week: 1 }), { kt_routine: 'null' }), 'workout', undefined, ''],
  ];
  for (const cold of [false, true]) for (const [what, seed, place, form, sheet] of days) {
    const app = await pageBoot('tabs67', { seed, init: WALK + (cold ? 'window.__fpShellHelloDelay = 250;' : '') });
    try {
      if (!cold) { await native(app); await ev(app, () => { switchTab('settings'); }); await settle(app); await ev(app, () => { __fpShell.select('log', 'deepLink'); }); }
      await ev(app, () => { _handleDeepLink('trovo://start'); }); await native(app); await settle(app, 350);
      const r = await ev(app, () => ({ route: (__models().pop() || {}).route, sheets: _fpSheetsNodes().map((e) => e.id), toasts: __fpShell.of('toast').map((t) => t.text), web: __toast(), forms: [...new Set(__forms)].join(' '), log: runLogOpen, tab: currentTab })), g = (await seen(app))[0];
      const ok = r.route && r.route.place === place && r.route.form === form && !r.route.path.length;
      assert(ok && J([r.sheets, r.toasts, r.web, r.log, r.tab]) === J([sheet ? [sheet] : [], [], '', false, 'log']) && !/web/.test(r.forms) && !/web|over/.test(g.replace(/^native /, '')), (cold ? 'cold, ' : '') + what + ': ' + J([r, g]));
    } finally { await app.close(); }
  }
});

serial('trovo://start on a run day where the native Log is expected and does not come (refused, a broken model, no answer in 3 s): the web Log opens its form as it does on its own, once; a late answer still brings the native Log with the place and the form; an activity\'s day opens none, as on the web', async () => {
  const go = async (what, seed, init, form, then) => {
    const app = await pageBoot('tabs67', { seed, init: WALK + init });
    try {
      await ev(app, () => { window.__opened = 0; const f = window.openRunLog; window.openRunLog = function () { window.__opened++; return f.apply(this, arguments); }; _handleDeepLink('trovo://start'); });
      const early = await ev(app, () => [__opened, __form()]); assert(J(early) === '[0,"native"]', what + ', while it waits: ' + J(early));
      await app.page.waitForFunction(() => __form() === 'web', null, { timeout: 15000 }); await settle(app, 200);
      const look = () => ev(app, () => [__opened, runLogOpen, !!document.getElementById('kt-rlog-dist'), logSubTab, currentTab]);
      let r = await look(); assert(J(r) === J(form), what + ': ' + J(r));
      if (form[0]) {   // what is typed in it stays, whatever paints
        await ev(app, async () => { document.getElementById('kt-rlog-dist').value = '7'; render(); switchTab('progress'); await __w(60); switchTab('log'); await __w(60); });
        r = [await look(), await ev(app, () => document.getElementById('kt-rlog-dist').value)]; assert(J(r) === J([form, '7']), what + ', painted again: ' + J(r));
      }
      if (then) await then(app, what);
    } finally { await app.close(); }
  };
  const RUN = every('Run'), open = [1, true, true, 'run', 'log'];
  const refuse = 'window.__lagTo = (k, a) => { if (k === "present" && a.screen === "log") { __fpShell.refuse.present = "no-model: refused by the spec"; setTimeout(() => { __fpShell.refuse = {}; }, 401); return 400; } };';
  await go('refused', RUN, refuse, open);
  await go('a broken model', RUN, 'window.__fpShellHelloDelay = 400; const _s = setInterval(() => { if (window._lgModel) { window._lgModel = () => { throw new Error("broken"); }; clearInterval(_s); } }, 0);', open);
  await go('an activity', every('Tennis'), refuse, [0, false, false, 'Tennis', 'log']);
  await go('hello late', RUN, 'window.__fpShellHelloHold = true;', open, async (app, what) => {
    await ev(app, () => { __fpShellHelloGo(); }); await native(app);
    const r = await ev(app, () => { const R = (__models().pop() || {}).route || {}; return [__glass(), R.place, R.form, __opened]; }); assert(J(r) === '["native","run","run",1]', what + ', then native: ' + J(r));
  });
});

serial('the tools\' routes: a sub-tab, a day, a page and a form of native Log, each in the first model that goes; on the web Log a sub-tab as before and nothing for the rest', async () => {
  const day = isoOf(new Date());
  for (const [nav, want, sub] of [['log/workout', { place: 'workout' }, 'workout'], ['log/run', { place: 'run' }, 'run'], ['log/body', { place: 'body' }, 'body'], ['log/sport', { place: 'plus' }, 'sport'],
    ['log/day/' + day, { place: 'workout', day }, 'workout'], ['log/thisweek', { path: ['thisweek'], place: 'workout' }, 'workout'], ['log/lift:Bench Press', { path: ['lift:Bench Press'], place: 'workout' }, 'workout'], ['log/nothere', { place: 'workout' }, 'workout'],
    ['log/form/run', { place: 'run', form: 'run' }, 'run'], ['log/form/weight', { place: 'body', form: 'weight' }, 'body'], ['log/form/activity:Tennis', { place: 'sport:Tennis', form: 'activity:Tennis' }, 'Tennis'], ['log/form/activity', { place: 'plus', form: 'activity' }, 'sport'], ['log/form/measures', { place: 'body', form: 'measures' }, 'body']]) {
    await withPage('tabs67', { seed: Object.assign({}, LIFT, { kt_dev_nav: nav, kt_sessions: J([{ id: 9, date: isoOf(new Date(Date.now() - 4 * 864e5)), type: 'Push', week: 5, note: '', prs: [], exercises: [{ name: 'Bench Press', sets: 1, reps: [8], weight: 185, weightLog: [185], rpe: 8 }] }]) }) }, async (app) => {
      await settle(app, 200); const r = await route(app), s = await ev(app, () => [logSubTab, currentTab, __form()]);
      if (r) delete r.n; assert(J(r) === J(Object.assign({ path: [] }, want)) && J(s) === J([sub, 'log', 'native']), nav + ': ' + J([r, s]));
    });
  }
  for (const [nav, sub] of [['log/body', 'body'], ['log/form/run', 'workout'], ['log/thisweek', 'workout']]) await withPage('tabs67web', { seed: { kt_dev_nav: nav } }, async (app) => { await settle(app, 200); assert(J(await ev(app, () => [logSubTab, __form(), __toast()])) === J([sub, 'web', '']), nav + ' on the web'); });
});

serial('midnight and a workout\'s minutes change the model and ask for no place; with nothing under way a minute sends nothing; a tap on Log\'s own tab says nothing back; an activity taken off Log\'s tabs while it shows goes to +', async () => {
  // by the clock on a Sunday, whose midnight begins a week too, and on a Wednesday, whatever day the spec runs on
  for (const dow of [0, 3]) { const at = new Date(); at.setDate(at.getDate() + (dow - at.getDay() + 7) % 7); at.setHours(23, 57, 0, 0); await withDay(every('Push', { seed: { kt_apikey: 'sk-ant-api03-test' } }, at), { clock: { time: at } }, async (app) => {
    let r = await ev(app, async () => { const n = __n(); _dayTick(); await __w(40); const a = await __fpShell.tap('log'); await __w(40); return [__msgs(n), a, __models().pop().route || null]; });
    assert(J(r[0]) === '[]' && r[1] && r[1].ok && r[2] === null, 'a quiet minute and a tap: ' + J(r));
    await ev(app, () => { openDeckRunner('Push'); }); await settle(app, OPEN); await ev(app, () => { runnerOpen = false; runnerResumePending = true; paintRunner(); }); await settle(app, OPEN);
    const said = () => ev(app, () => { const m = /Started (?:(\d+) minutes? ago|just now)/.exec(JSON.stringify(__models().pop())); return m && +(m[1] || 0); });
    const a = await said(); await app.page.clock.fastForward(61000); await settle(app, 80); const b = await said(); assert(a !== null && b === a + 1, 'the minutes: ' + J([a, b]));
    r = await ev(app, () => __models().pop().today); await app.page.clock.fastForward(180000); await settle(app, 150);
    const t = await ev(app, () => [__models().pop().today, todayISO(), __models().pop().route || null, logSubTab, new Date().getDay(), localStorage.getItem('kt_week_monday') === todayISO()]);   // the week's Monday follows the calendar (nothing is logged: the week's number stays)
    assert(t[0] === t[1] && t[0] !== r && t[2] === null && t[3] === 'workout' && t[4] === (dow + 1) % 7 && t[5] === !dow, 'midnight: ' + J([dow, r, t]));
  }); }
  await withDay(LIFT, { seed: Object.assign({}, LIFT, { kt_log_tabs: '["run","Tennis"]' }) }, async (app) => {
    const r = await ev(app, async () => { await FPScreens.call('log.at', { place: 'sport:Tennis' }); toggleLogTab('Tennis'); await __w(40); const m = __models().pop(); return [logSubTab, m.route && m.route.place, m.places.map((p) => p.id)]; });
    assert(J(r) === '["sport","plus",["workout","run","plus"]]', 'taken off: ' + J(r));
  });
});

serial('a run logged from Apple Health while native Log stands on Run: its toast says so, with Undo (the web Log says it in its form)', async () => {
  await withDay(LIFT, {}, async (app) => {
    const r = await ev(app, async () => {
      switchLogSub('run'); await __w(100); const before = localStorage.getItem('kt_runs'), n = __fpShell.of('toast').length;
      _hkPendingRun = { uuid: 'u-1', type: 'run', startDate: new Date().toISOString(), distanceKm: 5.2, durationSec: 1710, avgHr: 150 }; logPendingHealthRun(); await __w(150);
      const t = __fpShell.of('toast')[n] || {}, k = getRuns().length; if (t.undo) await FPScreens.call('toast.undo', { id: t.undo }); await __w(80);
      return [t.text, k - (JSON.parse(before) || []).length, getRuns().length === (JSON.parse(before) || []).length];
    });
    assert(J(r) === '["5.2 km run logged from Apple Health",1,true]', 'said, and taken back: ' + J(r));
  });
});

// ── A walk at random ──
// Presses, tabs, sheets, workouts, links, switches and reloads in any order, one into the other, over a shell that takes
// up to .3 s for every call (a leg in five 1.5 s for a present, with a workout to close; a leg in ten refuses it).
// At every frame: never the bare ground once something has stood there (but on a Log entered while its present is on the
// way), never a whole page over a native list (but while the switch just turned off is on its way to the shell), never
// the web Log while nothing has taken the native one away, and a closed workout's last frame dead to touches for a moment
// only. At rest after each leg: what the page's own state asks for is on the glass, alone, and it answers where a finger
// goes. Another walk: FP160_SEED=<n>, FP160_LEGS=<n>.
const SEED = +process.env.FP160_SEED || 67, LEGS = +process.env.FP160_LEGS || 26;
const LEG = (app, seed) => ev(app, async (seed) => {
  let s = seed; const rnd = () => { s = (s + 0x6d2b79f5) >>> 0; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  const pick = (a) => a[Math.floor(rnd() * a.length)], TABS = ['log', 'log', 'log', 'progress', 'settings', 'coach'], call = (k, a) => FPScreens.call(k, a);
  const front = () => runnerOpen && currentTab === 'log';
  const btn = (text) => { const b = [...document.querySelectorAll('.kt-sheet-overlay button,.kt-close-sheet button')].filter((x) => x.offsetParent !== null && x.textContent.trim().startsWith(text)).pop(); if (b) b.click(); };
  const DO = {
    tap: () => { const t = pick(TABS); return [t, () => __fpShell.tap(t)]; },
    page: () => { const t = pick(TABS); return [t, () => switchTab(t)]; },
    work: () => { const d = pick(['Push', 'Push', 'Pull']); return [d, () => openDeckRunner(d)]; },
    close: () => ['', () => { if (runnerOpen) closeDeckRunner(); }],
    leave: () => ['', () => { if (front()) confirmCloseRunner(); }],
    set: () => ['', () => { if (front()) { runnerToggleEngaged(); runnerCompleteSet(); } }],
    finish: () => ['', () => { if (front() && _runnerLoggedSets()) runnerFinishSession(); }],
    start: () => ['', () => call('log.act', { id: 'start', value: 'Push' })],
    begin: () => ['', () => btn('Begin workout')],
    resume: () => ['', () => call('log.act', { id: 'resume' })],
    discard: () => ['', () => { call('log.act', { id: 'discard' }); btn('Discard'); }],
    answer: () => { const yes = rnd() < 0.6; return [yes, () => { const q = __fpShell.of('confirm').pop(); if (q) call('confirm', { id: q.id, yes }); }]; },
    sheet: () => ['', () => openRoutines()],
    esc: () => ['', () => document.body.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true, cancelable: true }))],
    link: () => ['', () => _handleDeepLink('trovo://start')],
    sub: () => { const t = pick(['workout', 'run', 'body', 'sport']); return [t, () => switchLogSub(t)]; },
    at: () => { const t = pick(['workout', 'run', 'body', 'plus']); return [t, () => call('log.at', { place: t })]; },
    toast: () => ['', () => showToast('said')],
    render: () => ['', () => render()],
    home: () => ['', () => { localStorage.removeItem('kt_native_log_off'); switchTab('log'); }],
    turn: () => { const o = rnd() < 0.5; return [o, () => { if (o) { localStorage.setItem('kt_native_log_off', '1'); window.__why = 'the switch'; } else localStorage.removeItem('kt_native_log_off'); render(); }]; },
  };
  const KIND = ['tap', 'tap', 'tap', 'page', 'work', 'work', 'work', 'close', 'close', 'leave', 'set', 'set', 'finish', 'start', 'start', 'begin', 'begin', 'begin', 'resume', 'resume', 'discard', 'answer', 'answer', 'sheet', 'esc', 'esc', 'esc', 'link', 'sub', 'at', 'toast', 'render', 'turn'];
  const how = rnd(), trail = [how < 0.2 ? 'slow' : how < 0.3 ? 'refuses' : 'quick'];
  if (how < 0.3) window.__why = trail[0]; else if (localStorage.getItem('kt_native_log_off')) window.__why = 'the switch';
  window.__lagTo = (k) => (k === 'present' && how < 0.2 ? 1500 : Math.round(rnd() * 300));
  if (how >= 0.2 && how < 0.3) __fpShell.refuse.present = 'off: refused by the walk';
  const bad = []; let from = window.__walked || 0;
  const look = () => {
    for (; from < __seen.length; from++) {
      const g = __seen[from][0], had = __seen.slice(0, from).some((x) => !/ground|moving/.test(x[0]));
      if (/^error/.test(g) || (g === 'over' && !__seen[from][5]) || (g === 'ground' && had && !__seen[from][4]) || (g === 'web' && !window.__why)) bad.push(g + ' at ' + __seen[from][2]);
    }
    window.__walked = from;
  };
  for (let i = 0; i < 8; i++) {
    const k = how < 0.2 && i > 4 ? ['home', 'work', 'close'][i - 5] : pick(KIND), d = DO[k](); trail.push(Math.round(performance.now()) + ' ' + k + (d[0] === '' ? '' : ':' + d[0]));
    try { await Promise.race([Promise.resolve(d[1]()), __w(5)]); } catch (e) { bad.push(k + ' threw ' + e); }
    look(); await __w(how < 0.2 && k === 'work' ? 700 : rnd() < 0.4 ? 0 : rnd() * 260);
  }
  await __w(how < 0.2 ? 2600 : 1000); look(); delete __fpShell.refuse.present;
  const sheets = _fpSheetsOpen(), g = __glass(), open = front(), off = !!localStorage.getItem('kt_native_log_off'), gone = _fp.off.log || '';
  const up = currentTab === 'coach' ? _fpCoachMode() === 'native' : _fpUp(currentTab), want = open ? 'runner' : !up ? 'web' : sheets ? 'visit' : 'native';
  const at = document.elementFromPoint(innerWidth / 2, innerHeight * 0.6), root = document.getElementById('runner-root'), rest = [];
  if (window.__dead > 1200) rest.push('a workout\'s last frame dead for ' + Math.round(__dead) + ' ms'); const stood = window.__dead || 0; window.__dead = 0;
  if (g !== want) rest.push('on the glass ' + g + ', due ' + want);
  if (currentTab === 'log' && !open && up !== (!off && !gone)) rest.push('native Log ' + up + ', gone: ' + gone);
  if (!!__fpShell.state().doc.sheetsOpen !== sheets) rest.push('sheets ' + sheets);
  if (root.inert || (root.style.display === 'block') !== open) rest.push('the workout\'s layer: ' + root.style.display + ' ' + root.inert);
  if (want === 'native' && currentTab === 'log' && !(await call('log.snapshot')).ok) rest.push('no snapshot');
  if (want !== 'native') { const o = at && at.closest('#screen') ? 'web' : at && at.closest('#runner-root') ? 'runner' : at && at !== document.body && at.id !== 'app' ? 'sheet' : 'nothing'; if (o !== (sheets ? 'sheet' : want)) rest.push('a finger finds ' + o + ' ' + (at && (at.id || at.className || at.tagName))); }
  if (want === 'web' && currentTab === 'log' && __form() !== 'web') rest.push('#screen holds ' + __form());
  if (!off && !gone && _fpUp('log')) window.__why = '';
  return { bad: bad.concat(rest), trail, glass: __seen.map((x) => x[0] + ' ' + x[3] + '@' + x[2]).slice(-14), seen: __seen.map((x) => x[0]).concat(stood > 350 ? ['waited'] : []), reload: rnd() < (how < 0.3 ? 0.6 : 0.25) };
}, seed);

serial('a walk at random over the shell\'s messages and the page\'s own openings: what is on the glass is never empty, never dead, never two', async () => {
  const saw = {};
  await withDay(LIFT, {}, async (app) => {
    for (let leg = 0; leg < LEGS; leg++) {
      const r = await LEG(app, SEED * 1000 + leg);
      assert(!r.bad.length, 'seed ' + SEED + ', leg ' + leg + ': ' + J([r.bad, r.trail, r.glass]));
      r.seen.forEach((g) => { saw[g] = 1; });
      if (r.reload) { await app.reload(); await app.page.waitForFunction(() => window._fp && _fp.hello && window.__glass && !/moving|ground/.test(__glass()), null, { timeout: 15000 }); }
    }
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  });
  assert(SEED !== 67 || LEGS < 26 || ['native', 'runner', 'visit', 'web', 'waited'].every((g) => saw[g]), 'it saw them all: ' + J(saw));
});
