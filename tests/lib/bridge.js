// A native screen's bridge under test (specs 160 and 163): the shell's calls held back as over a real bridge, and what is on
// the glass at every frame, worked out from the stand-in shell's scene and the page together: 'native', 'web' (the web Log or
// another web tab, whole), 'runner' (the web's open workout), 'visit' (a page sheet over the native screen), 'ground' (nothing
// at all), 'over' (a whole page over a native screen), 'moving'; build 68: 'workout' (the native one, all of the screen) and
// '+bar' behind the others while it is the small bar.
const { boot } = require('./harness');
const ev = (app, fn, arg) => app.page.evaluate(fn, arg);
const J = (x) => JSON.stringify(x);
const settle = (app, ms) => app.page.waitForTimeout(ms || 60);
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
    if (st.live && sc.workout === 'full' && t === 'log') return !st.doc.sheetsOpen ? 'workout' : under ? (_fpSheetsOpen() ? 'visit' : 'workout') : 'over';
    return __under(st, sc, t, under, ph) + (st.live && sc.workout === 'small' ? '+bar' : '');
  };
  window.__under = (st, sc, t, under, ph) => {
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
        if (__runs()) window.__decks = (window.__decks || 0) + 1;   // frames in which the page's own deck was drawn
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
module.exports = { ev, J, settle, INIT, pageBoot, ready, withPage, off };
