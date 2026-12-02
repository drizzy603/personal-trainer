// fp-spec: self-shelled
// 135: build 63's typing replies, the page's half (DESIGN.md v2 sections 1, 2 and 4; shell contract additions of 2).
// - Which turns stream: a turn of the native chat (60's overlay or the tab root's Coach stack) whose document's flag
//   offers features ['stream'] with TrovoShell's coachFetch, coachCancel and coachLive, decided at the turn's start.
//   Under inert61, coach61, tabs, the 63-off shape (63's methods, no 'stream'), the 63 flag with no native chat
//   (kt_native_off), the 63 flag over 61's methods, 63's binary on an iPhone below iOS 18 (no stream offered: C-N3)
//   and the page an OTA ships with FP_STREAM false, every page path
//   that reads the stream (a turn's start, Stop, Try again, Clear chat, setup, About) throws nothing, takes fetch,
//   calls no coachFetch, coachCancel or coachLive and puts no liveId in a model; About shows no Typing replies line
//   under 60-62's binaries and, under 63's, an Off one with its first reason (never On: D8). Under coach63 and tabs63
//   the same paths stream (positive controls).
// - Spec 114's parity table on 'none' (the web composer, fetch) and coach63 (coach.send, coachFetch), each case on
//   Playwright's paused clock: the requests {url, headers, body} byte for byte, the messages (content, _error,
//   _errKind, _tools), _coachNoFallback and the retry waits equal, and 114's own expectations hold.
// - The live reply: every live push is the landed reply's model entry over the text so far, the last one equal to the
//   landed entry with its actions emptied; no coachLive after the landing model; liveId in a model exactly while a
//   streaming turn loads; one rev counter, rising; the landed reply keeps the reserved id and the first live text's
//   time.
// - Stop: one coachCancel, after the generation moved; the text written so far kept as the reply cut short (_partial,
//   the reserved id, its first words' time, its model entry the live row's own, no chips) before Stopped., stored, late
//   live answers changing nothing; Try again replaces it and sends again from the owner's message; Stop before any
//   words, or over blank ones, keeps none; Stop after a tool round keeps the words and the with-tools note; a Stop
//   inside the turn's first 500 ms refused (just-sent), the reply landing; Clear chat cancels; in the web chat a cut
//   reply offers no chips and Try again replaces it through fetch.
// - Timers on Playwright's clock: idleMs 180 000 (300 000 in setup) and totalMs 600 000 in every coachFetch; a reply
//   that goes silent is not cut at 180 s (fetch's race), and at totalMs + 30 s it is cancelled once, its live words
//   taken back, on the TIMEOUT copy; a refused attempt's own fetch is cut at 180 s as fetch always was. The shell's own
//   fail reasons each on today's copy: timeout and idle the TIMEOUT one, network (and a cancelled nobody asked for, or
//   a reason the page does not know) Could not connect.
// - Refused and latched: a refusal of any code (off, url, stale, offline, bad) sends that attempt through fetch (one
//   request, the same bytes) and every later one of the document. A channel that breaks before a live answer
//   (cb(null, err), the plugin's reject, a throw, no callback id, a non-object, an unknown kind, another attempt's id,
//   a live answer without texts) is refused bad: one coachCancel, the page's own fetch, the latch; after a live answer
//   the same breaks, a refusal and fail incomplete are an incomplete answer: the words taken back, "Couldn't read
//   response.", no resend; two in a document (a streamed 200 whose body is no JSON counts) latch.
// - An error event inside a stream (a 529 done after live text) retracts the live text and retries as a 529 does, a
//   new attempt id; a D3 retraction (texts []) is drawn (an empty body, or the earlier round's words) and the reply
//   lands as the last live push. A burst of live answers is pushed at most once a frame; an answer whose seq is not
//   above the last one taken is dropped. A chat taken down under a typing reply gets nothing; presented again it gets
//   the live row at once.
// - D12: a Stopped setup turn's return no longer ends a newer turn (coachLoading stays on; fails on the page before
//   build 63: FP135_PAGE), under fetch and under the stream.
// - The key: in every coachFetch's headers (the stub saw it there), nowhere else: not in the mock's records (redacted),
//   coachLive, models, the shell's log, kt_wch_log, any other key of either storage, _fp, _fpStream, the DOM or the
//   console.
// - After Stop or Clear chat (F-C, F-D): an answer that comes after the owner's tap (a refusal, a malformed answer,
//   cb(null, err), at a tool turn's second round, in setup too) is a cancel: no request through fetch, no latch, nothing
//   counted; Stops the shell answers with a break count for nothing. A reply that ends in the background (F-B: the
//   shell's background task ran out) keeps the words shown as the reply cut short, as Stop does (after a tool round
//   with its pill, not cut short), under "The reply stopped when you left the app." with Try again; never counted:
//   three in a document leave typing on. A live answer that empties a row with words waits 100 ms for the final (web
//   20261201-1).
// - About > Native Coach > Typing replies under 63's binary, a status and never a control (its value ON or OFF, no
//   handler, role, tab stop, pointer, pill or pressed state: its background the same under a press): On; Off by the policy file; Off after a crash, with Try typing replies
//   again (reset {screen:'stream'}); a plain Off for a reason the page has no words for; "Off for now" after the latch;
//   Off with FP_STREAM false; Off with the native Coach off (before the shell's own reason); Off for the native Coach
//   whenever its own row does not read On (the Coach tab the page turned off for the document); "Off: needs iOS 18 or
//   later" on an iPhone below iOS 18 (the shell's why os, C-N3: read first, never with Try again, the sheet otherwise
//   the policy file's byte for byte; the mock standing there as Swift's binary does, __fpShellIOS).
// Every native boot names its shell (the mark above): FP_SHELL_INERT runs skip this spec.
'use strict';
const { boot, assert, run, SHELL_METHODS, CANONICAL_63 } = require('../lib/harness');

// One case at a time: each starts its own browser (or two side by side, where a case compares two paths).
// FP135_ONLY=<regex> runs only the cases whose name matches, for work on one of them: such a run always exits 1 (it is
// never a pass of the spec).
const ONLY = process.env.FP135_ONLY ? new RegExp(process.env.FP135_ONLY) : null;
if (ONLY) { process.exitCode = 1; process.on('exit', () => console.error('  FP135_ONLY is set: a filtered run, not a pass of spec 135')); }
// FP135_PAGE=<file> serves that page text in place of index.html on every boot that passes no page of its own, to show
// that a case fails on an older page (D12 on the page before build 63, say): never a pass of the spec either.
const PAGE = process.env.FP135_PAGE ? require('fs').readFileSync(process.env.FP135_PAGE, 'utf8') : null;
if (PAGE) { process.exitCode = 1; process.on('exit', () => console.error('  FP135_PAGE is set: the cases ran on ' + process.env.FP135_PAGE + ', not on this page')); }
let _chain = Promise.resolve();
function serial(name, fn) {
  if (ONLY && !ONLY.test(name)) return;
  const prev = _chain;
  let done;
  _chain = new Promise((r) => { done = r; });
  run(name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const ev = (app, fn, arg) => app.page.evaluate(fn, arg);
const J = (x) => JSON.stringify(x);

// The key: a canary made for this run, and the pieces of it a leak could show (the whole, every 8 characters of its
// random part).
const RAND = (() => { const c = 'abcdefghijklmnopqrstuvwxyz0123456789'; let s = ''; for (let i = 0; i < 16; i++) s += c[Math.floor(Math.random() * c.length)]; return s; })();
const KEY = 'sk-test-canary-63-' + RAND;
const PIECES = [KEY].concat(Array.from({ length: RAND.length - 7 }, (_, i) => RAND.slice(i, i + 8)));

// Replies as the Messages API writes them.
const text = (t) => ({ type: 'text', text: t });
const ok = (content, stop, extra) => ({ body: Object.assign({ id: 'msg', type: 'message', role: 'assistant', model: 'claude-sonnet-5-5', content,
  stop_reason: stop || 'end_turn', usage: { input_tokens: 10, output_tokens: 5 } }, extra || {}) });
const err = (status, type, message, headers) => ({ status, body: { type: 'error', error: { type, message } }, headers });
const LONG = 'Your week held up well. Bench moved from 160 to 165 lb for five, squat stayed at 225 for three sets of five, and the two easy runs sat right on 5:30 per km with a heart rate that never crossed 150. Keep the plan as it is for one more week, then add a top set of three on the bench.';
const RUN = '%%type: Run analysis\nGood session. Faster than planned, but your heart rate says it stayed easy.\n%%metric: PACE | 8:07 | vs 8:15 goal | -8s | good\n%%metric: AVG HR | 168 | vs cap 165 | +3 | warn\n%%takeaway: Aerobic base is improving - same pace, 6 bpm lower.\n%%action: Set goal pace 8:05 | Set my run goal pace to 8:05/km\n%%action: Tempo on Thursday | Schedule a tempo run on Thursday';

// In the page, before its scripts.
// - __fetch(replies): the stub Messages API on window.fetch; the chat's requests (those with tools) recorded in
//   __sent {url, headers, body: the exact string, at: Date.now()} and answered from the list in order, the last
//   repeating (hold: until __release(), the oldest held first; wait ms; never; throws: a network error; raw: a body
//   that is not the JSON); any
//   other coach call (the Today card, the debrief) answered aside with a card and not recorded.
// - __cancels: TrovoShell.coachCancel as the page calls it, with _coachGen and coachLoading at the call (__wrapCancel()
//   after the shell's mock is in).
// - __waits: the coach loop's retry sleeps as it asks for them (a 429, 503 or 529), in ms: a setTimeout called straight
//   from a Promise executor in runCoachTurn (the races' timers are _withTimeout's, a toast's its own); __ran counts
//   those the spec has run on the clock (__wrapTimers() once the page is up: it wraps the clock's own setTimeout).
// - __hops(n): n tasks of real time (no timer: a paused clock holds __w and __until).
// - __leaks(P, logs): each place that holds one of the key's pieces (spec 123's scan, and the stream's own records);
//   __logs(): the page's _fpLog lines from now on; __about(): Settings > About > Native Coach opened and its Typing
//   replies rows read.
const HELP = `(() => {
  window.__w = (ms) => new Promise((r) => setTimeout(r, ms));
  window.__until = async (f, ms) => { const t0 = Date.now(); while (!f() && Date.now() - t0 < (ms || 8000)) await __w(16); return f(); };
  window.__hops = (n) => new Promise((r) => { let k = n || 1; const c = new MessageChannel(); c.port1.onmessage = () => { if (--k <= 0) r(); else c.port2.postMessage(0); }; c.port2.postMessage(0); });
  window.__waits = []; window.__ran = 0;
  window.__wrapTimers = () => {
    if (window.setTimeout.__wrapped) return;
    const st = window.setTimeout;
    const w = function (f, ms) {
      try { if (/new Promise \\(<anonymous>\\)\\s+at (async )?runCoachTurn /.test(String(new Error().stack))) window.__waits.push(ms); } catch (e) {}
      return st.apply(this, arguments);
    };
    w.__wrapped = true;
    window.setTimeout = w;
  };
  window.__fetch = (replies) => {
    window.__sent = window.__sent || []; window.__hold = []; let n = 0;
    window.fetch = async (url, o) => {
      let body = {};
      try { body = JSON.parse(String((o && o.body) || '{}')); } catch (e) {}
      if (!/\\/v1\\/messages$/.test(String(url))) return new Response('', { status: 404 });
      if (!body.tools) return new Response(JSON.stringify({ id: 'c', type: 'message', role: 'assistant', content: [{ type: 'text', text: '{"message":"ok","actions":[]}' }], stop_reason: 'end_turn', usage: { input_tokens: 1, output_tokens: 1 } }), { status: 200, headers: { 'content-type': 'application/json' } });
      const i = n++;
      window.__sent.push({ url: String(url), headers: Object.assign({}, o && o.headers), body: String((o && o.body) || ''), at: Date.now() });
      const r = replies[Math.min(i, replies.length - 1)] || {};
      if (r.hold) await new Promise((z) => window.__hold.push(z));
      if (r.wait) await new Promise((z) => setTimeout(z, r.wait));
      if (r.never) await new Promise(() => {});
      if (r.throws) throw new TypeError('Failed to fetch');
      return new Response(r.raw !== undefined ? r.raw : JSON.stringify(r.body), { status: r.status || 200, headers: Object.assign({ 'content-type': 'application/json' }, r.headers || {}) });
    };
  };
  window.__release = () => { const z = (window.__hold || []).shift(); if (z) z(); return !!z; };
  window.__cancels = [];
  window.__wrapCancel = () => {
    const P = window.Capacitor && Capacitor.Plugins && Capacitor.Plugins.TrovoShell;
    if (!P || typeof P.coachCancel !== 'function' || P.coachCancel.__wrapped) return;
    const f = P.coachCancel;
    P.coachCancel = function (a) { window.__cancels.push({ id: a && a.id, gen: window._coachGen, loading: window.coachLoading, turn: !!_fpStream.turn }); return f.apply(this, arguments); };
    P.coachCancel.__wrapped = true;
  };
  // the conversation as the parity compares it
  window.__msgs = () => coachMessages.map((m) => ({ role: m.role, content: typeof m.content === 'string' ? m.content : JSON.stringify(m.content),
    _error: !!m._error, _errKind: m._errKind || null, _local: !!m._local, _stopped: !!m._stopped, _partial: m._partial || null,
    _tools: Array.isArray(m._tools) ? m._tools.map((t) => ({ name: t.name, result: t.result })) : null }));
  // every place that could hold a piece of the key (P), by name: each TrovoShell call (coachFetch's options as the mock
  // keeps them, x-api-key redacted), what the mock sent the page and heard, the models, the live pushes, every attempt's
  // record and answers, the mock's faults, the _fpLog lines (logs: __logs() from before the turns), the watch's
  // context, sessionStorage, _fp and _fpStream, every localStorage key but kt_apikey (kt_wch_log and kt_err_log
  // among them), the DOM, and under STORE=shadow all the native store's mock holds or heard
  window.__leaks = (P, logs) => {
    const ls = {}, ss = {};
    for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); if (k !== 'kt_apikey') ls[k] = localStorage.getItem(k); }
    for (let i = 0; i < sessionStorage.length; i++) { const k = sessionStorage.key(i); ss[k] = sessionStorage.getItem(k); }
    const at = { calls: JSON.stringify(__fpShell.calls), sent: JSON.stringify(__fpShell.sent), models: JSON.stringify(__fpShell.models()), lives: JSON.stringify(__fpShell.lives()),
      streams: JSON.stringify(__fpShell.streams), faults: JSON.stringify([__fpShell.badArgs, __fpShell.cbErrors]), fpLog: JSON.stringify(logs),
      watch: JSON.stringify(window.__mock ? __mock.updateContext : null), sessionStorage: JSON.stringify(ss), fp: JSON.stringify(_fp), fpStream: JSON.stringify(_fpStream),
      localStorage: JSON.stringify(ls), dom: document.documentElement.outerHTML };
    if (window.__ktMock) at.store = JSON.stringify([__ktMock.log, __ktMock.posts, __ktMock.postResults, __ktMock.rows(), __ktMock.journal(), __ktMock.snaps().map((n) => __ktMock.readSnap(n)), __ktMock.conflicts()]);
    return Object.keys(at).filter((k) => P.some((p) => at[k].indexOf(p) >= 0));
  };
  window.__logs = () => {
    const logs = [], fl = window._fpLog;
    window._fpLog = function (t) { logs.push(String(t)); return fl.apply(this, arguments); };
    return logs;
  };
  // Settings > About > Native Coach, opened and its status read: the Typing replies row and its Try again row as read
  window.__about = async () => {
    switchTab('settings'); await __w(30);
    const n = __fpShell.of('status').length;
    openNativeChatSheet();
    await __until(() => __fpShell.of('status').length > n && !_fpChat.busy, 4000);
    await __w(30);
    return __aboutRow();
  };
  window.__aboutRow = async () => {
    const tx = (id) => { const e = document.getElementById(id); return e ? e.innerText.replace(/\\s+/g, ' ').trim() : null; };
    return { row: tx('fp-stream-row'), retry: tx('fp-stream-retry'), ctl: await __aboutCtl() };
  };
  // the Typing replies row as a control would show itself (null: no row): its handler, role, tab stop and pointer,
  // whether it draws a status (its value in the settings value face) rather than a switch's pill, and its background
  // under a press (press: __press, the row held :active as a finger on it holds it, its background at rest, pressed and
  // at rest again); plain = a status: none of a control's marks, and a press that changes nothing (a tappable row
  // flashes its background under the finger)
  window.__aboutCtl = async () => {
    if (typeof _a11yPass === 'function') _a11yPass();
    const r = document.getElementById('fp-stream-row');
    if (!r) return null;
    const v = r.querySelector('.settings-row-val'), last = r.lastElementChild;
    const o = { onclick: r.getAttribute('onclick'), role: r.getAttribute('role'), tabindex: r.getAttribute('tabindex'), checked: r.getAttribute('aria-checked'),
      cursor: getComputedStyle(r).cursor, val: v ? v.textContent : null, valLast: !!v && v === last,
      pill: !!last && last.tagName === 'SPAN' && !last.className && /border-radius:12px/.test(last.getAttribute('style') || '') };
    o.press = typeof window.__press === 'function' ? await window.__press('#fp-stream-row') : null;
    o.still = !!o.press && o.press.pressed === o.press.rest && o.press.after === o.press.rest;
    o.plain = o.onclick === null && o.role === null && o.tabindex === null && o.checked === null && o.cursor === 'default' && !o.pill && o.valLast && (o.val === 'ON' || o.val === 'OFF') && o.still;
    return o;
  };
  // __race(k, how, answer): the k-th coachFetch from now (1: the next) is answered one task after the owner's Stop (how
  // 'stop': coach.stop) or Clear chat ('clear'), which lands in the task right after the call: the order the bridge
  // gives them when the shell's answer is on its way as the owner taps. answer: an object (a final answer, its id
  // filled in), a string (a malformed answer) or {err} (cb(null, err)). Every other call goes to the shell's mock.
  // window.__raced: the call's id, the generation and requests before it, Stop's answer (stopP, a promise), the
  // generation and loading state as the answer goes (the tap acted by then), and answered once it went.
  window.__race = (k, how, answer) => {
    const P = Capacitor.Plugins.TrovoShell, orig = P.coachFetch;
    let n = 0;
    window.__raced = null;
    P.coachFetch = function (o, cb) {
      if (++n !== k) return orig.apply(this, arguments);
      const r = window.__raced = { id: o.id, gen0: _coachGen, sent0: (window.__sent || []).length, answered: false };
      const a = new MessageChannel(), b = new MessageChannel();
      a.port1.onmessage = () => {
        r.loading0 = coachLoading; r.sinceTurn = Date.now() - _coachTurnAt;
        if (how === 'clear') { clearCoachHistory(); r.stopP = Promise.resolve({ ok: true, clear: true }); }
        else r.stopP = __fpShell.call('coach.stop');
        b.port2.postMessage(0);
      };
      b.port1.onmessage = () => {
        r.gen1 = _coachGen; r.loading1 = coachLoading;   // the tap has acted (its intent's own microtasks are done)
        r.answered = true;
        if (answer && typeof answer === 'object' && answer.err) cb(null, new Error(answer.err));
        else if (answer && typeof answer === 'object') cb(Object.assign({ id: o.id }, answer));
        else cb(answer);
      };
      a.port2.postMessage(0);
      return 'race' + k;
    };
  };
  // the coach models and live pushes in call order: [kind, rev, payload]
  window.__pushes = () => (window.__fpShell ? __fpShell.calls.filter((c) => c[0] === 'coachLive' || (c[0] === 'model' && c[1] && c[1].screen === 'coach'))
    .map((c) => (c[0] === 'model' ? ['model', c[1].rev, JSON.parse(c[1].json)] : ['live', c[1].rev, JSON.parse(c[1].json).live, c[1].boot])) : []);
})();`;
// __press(selector) in the page: the element's background (its color and image as DevTools computes them) at rest,
// held :active (a script cannot press it; DevTools sets the state a finger on it sets) and at rest again; null when
// nothing matches. About's Typing replies row reads it (__aboutCtl).
async function armPress(app) {
  let cdp = null;
  await app.page.exposeFunction('__press', async (sel) => {
    if (!cdp) { cdp = await app.page.context().newCDPSession(app.page); await cdp.send('DOM.enable'); await cdp.send('CSS.enable'); }
    const { root } = await cdp.send('DOM.getDocument', { depth: 0 });
    const { nodeId } = await cdp.send('DOM.querySelector', { nodeId: root.nodeId, selector: sel });
    if (!nodeId) return null;
    const bg = async () => {
      const { computedStyle } = await cdp.send('CSS.getComputedStyleForNode', { nodeId });
      const v = (n) => (computedStyle.find((p) => p.name === n) || {}).value;
      return v('background-color') + ' ' + v('background-image');
    };
    const rest = await bg();
    await cdp.send('CSS.forcePseudoState', { nodeId, forcedPseudoClasses: ['active'] });
    let pressed;
    try { pressed = await bg(); } finally { await cdp.send('CSS.forcePseudoState', { nodeId, forcedPseudoClasses: [] }); }
    return { rest, pressed, after: await bg() };
  });
  return app;
}
const pageBoot = (shell, extra) => {
  const o = Object.assign({ native: true, shell, seed: { kt_apikey: KEY, kt_coach_msgs: '[]' } }, extra || {});
  o.seed = Object.assign({ kt_apikey: KEY, kt_coach_msgs: '[]' }, (extra && extra.seed) || {});
  o.init = HELP + (o.init || '');
  if (PAGE && (o.html === undefined || o.html === null)) o.html = PAGE;
  return boot(o).then(armPress);
};
// Hello answered (under a flag), the boot's morning card done; then coachCancel wrapped.
const ready = async (app) => {
  await app.page.waitForFunction(() => (!window.__FP_SHELL || (window._fp && _fp.hello)) && typeof coachCardLoading !== 'undefined' && !coachCardLoading,
    null, { timeout: 15000 });
  await app.page.waitForTimeout(60);
  await ev(app, () => window.__wrapCancel());
};
// The chat on screen: under a tab root the native Coach tab's Open Chat, else the Coach tab's chat view (native where
// the shell has it).
const openChat = async (app) => {
  await ev(app, async () => {
    if (window._fp && _fp.tabs && _fp.tabs.mode) {
      if (currentTab !== 'coach') await __fpShell.tap('coach');
      await __until(() => _fp.shown.coachHome, 3000);
      if (_fp.shown.coachHome) { await __fpShell.call('coachHome.openChat'); await __w(30); return; }
    }
    switchTab('coach'); coachView = 'chat'; render();
    await __w(30);
  });
};
// The owner's words: the native composer (coach.send) while the native chat is up, else the web composer's Send.
const send = (app, words, nonce) => ev(app, (a) => {
  if (window._fp && _fp.shown && _fp.shown.coach) return __fpShell.call('coach.send', { text: a.words, nonce: a.nonce || ('n' + Math.random()) });
  const inp = document.getElementById('coach-input');
  if (!inp) return { ok: false, error: 'no composer' };
  inp.value = a.words; sendCoachMessage();
  return { ok: true, web: true };
}, { words, nonce });
const landed = (app, ms) => app.page.waitForFunction(() => !coachLoading, null, { timeout: ms || 15000 }).then(() => app.page.waitForTimeout(80));
const stream = (app) => ev(app, () => ({ calls: __fpShell.of('coachFetch').length, cancels: __fpShell.of('coachCancel').length, lives: __fpShell.of('coachLive').length,
  streams: __fpShell.streams.map((s) => ({ id: s.id, n: s.n, fetched: s.fetched, cancelled: s.cancelled, final: s.final, keyed: s.keyed, answers: s.answers.map((a) => a[0]),
    last: s.answers.length ? s.answers[s.answers.length - 1][1] : null, opts: { idleMs: s.options.idleMs, totalMs: s.options.totalMs, boot: s.options.boot, url: s.options.url, key: s.options.headers['x-api-key'] } })),
  latch: _fpStream.latch, incomplete: _fpStream.incomplete }));

// ── Which turns stream ────────────────────────────────────────────────────────────────────────────────────────────
// Every page path that reads the stream, one after another in one document: a turn, a turn Stopped (coach.stop, or
// the web Stop button), Try again (coach.retry, or the web chip), a turn under Clear chat, setup's first turn, and
// About's Native Coach sheet. Five requests in all.
const WALK_REPLIES = [ok([text('First.')]), Object.assign({ hold: true }, ok([text('Late.')])), ok([text('Again.')]),
  Object.assign({ hold: true }, ok([text('Cleared.')])), ok([text('What are your goals?')])];
async function walk(app) {
  await ev(app, (R) => window.__fetch(R), WALK_REPLIES);
  await openChat(app);
  const native = await ev(app, () => !!(window._fp && _fp.shown && _fp.shown.coach));
  const out = { native, steps: [] };
  const step = async (label, fn, arg) => { out.steps.push([label, await ev(app, fn, arg)]); };
  await send(app, 'How was my week?', 'w1');
  await landed(app);
  await send(app, 'And the next one?', 'w2');
  await app.page.waitForTimeout(700);   // past the first half second, while the reply is out
  await step('stop', (nat) => {
    if (nat) return __fpShell.call('coach.stop');
    const b = document.getElementById('coach-send'); if (b) b.click(); return { web: true, loading: coachLoading };
  }, native);
  await app.page.waitForTimeout(60);
  await step('retry', (nat) => {
    if (nat) return __fpShell.call('coach.retry');
    const b = document.querySelector('button[onclick="coachRetryLast()"]'); if (b) b.click(); return { web: true, chip: !!b };
  }, native);
  await landed(app);
  await send(app, 'One more thing', 'w3');
  await app.page.waitForTimeout(300);
  await step('clear', () => { clearCoachHistory(); return { loading: coachLoading, msgs: coachMessages.length }; });
  await app.page.waitForTimeout(60);
  await step('setup', () => { startRoutineIntake(); return { intake: intakeMode, loading: coachLoading }; });
  await landed(app);
  await ev(app, () => { if (intakeMode) _setIntakeMode(false); });
  // the requests of the turns Stop and Clear chat left behind answer now, into nothing
  out.released = await ev(app, async () => { const n = [__release(), __release()].filter(Boolean).length; await __w(150); return n; });
  // About > Native Coach, its status read
  await ev(app, async () => {
    switchTab('settings'); await __w(30);
    const n = __fpShell.of('status').length;
    openNativeChatSheet();
    await __until(() => __fpShell.of('status').length > n && !_fpChat.busy, 4000);
    await __w(30);
  });
  out.about = await ev(app, () => { const r = document.getElementById('fp-stream-row'); return r ? r.innerText.replace(/\s+/g, ' ').trim() : null; });
  out.retryRow = await ev(app, () => !!document.getElementById('fp-stream-retry'));
  out.ctl = await ev(app, () => __aboutCtl());
  out.sent = await ev(app, () => window.__sent.length);
  out.liveIdModels = await ev(app, () => __pushes().filter((p) => p[0] === 'model' && p[2].liveId).length);
  out.loadingModels = await ev(app, () => __pushes().filter((p) => p[0] === 'model' && p[2].loading).length);
  out.methods = await ev(app, () => ['coachFetch', 'coachCancel', 'coachLive'].map((m) => (window.__fpShell ? __fpShell.of(m).length : 0)));
  out.msgs = await ev(app, () => coachMessages.map((m) => m.role + ':' + String(m.content).slice(0, 40)));
  out.errors = app.errors.slice();
  return out;
}
// D8: under 60-62's binaries no line; under 63's the line always shows, On or Off with its first reason, as a status
// (its value ON or OFF in the settings value face), never a switch: no handler, role, tab stop, pointer, pill or pressed
// state.
const WALK = [
  // [label, boot options, About's Typing replies line (null: none), streams]
  ['inert61', { shell: 'inert61' }, null, false],
  ['coach61', { shell: 'coach61' }, null, false],
  ['tabs', { shell: 'tabs' }, null, false],
  ['the 63-off shape (off63)', { shell: 'off63' }, 'Typing replies Off by the policy file OFF', false],
  ['coach63 with the native Coach off on this iPhone', { shell: 'coach63', seed: { kt_native_off: '1' } }, 'Typing replies Off: the native Coach is off OFF', false],
  ['coach63 over 61\'s TrovoShell (no coachFetch)', { shell: 'coach63', shellMethods: SHELL_METHODS['61'] }, 'Typing replies Back from the next launch OFF', false],
  // C-N3: 63's binary below iOS 18 offers no stream (its flag leaves 'stream' out) and says why, os
  ['coach63 on an iPhone below iOS 18 (no stream offered there)', { shell: 'coach63', init: 'window.__fpShellIOS = 17;' }, 'Typing replies Off: needs iOS 18 or later OFF', false],
  ['coach63 with FP_STREAM false (the page an OTA ships)', { shell: 'coach63', html: (s) => { const t = s.replace('FP_STREAM=true,', 'FP_STREAM=false,'); if (t === s) throw new Error('no FP_STREAM=true in the page'); return t; } },
    'Typing replies Off: this version of the page doesn’t use it OFF', false],
  ['coach63', { shell: 'coach63' }, 'Typing replies On · replies type out as the coach writes them ON', true],
  ['tabs63', { shell: 'tabs63' }, 'Typing replies On · replies type out as the coach writes them ON', true],
];
for (const [label, opts, about, streams] of WALK) {
  serial('which turns stream: ' + label + (streams ? ': every turn of the native chat streams (coachFetch for each request, coachCancel at Stop and Clear chat, coachLive, liveId while loading); About says On'
    : ': a turn, Stop, Try again, Clear chat, setup and About throw nothing and take fetch; no coachFetch, coachCancel, coachLive or liveId; About ' + (about ? 'Off with its reason' : 'without the line')), async () => {
    const app = await pageBoot(opts.shell, opts);
    try {
      await ready(app);
      const w = await walk(app);
      const tag = label + ': ';
      assert(w.errors.length === 0, tag + 'no page errors: ' + w.errors.join(' | '));
      assert(w.sent === 5 && w.released === 2, tag + 'the five requests reached the Messages API, the two left behind answering at the end: ' + J(w));
      const stop = w.steps.find((s) => s[0] === 'stop')[1], retry = w.steps.find((s) => s[0] === 'retry')[1];
      assert(w.native ? (stop.ok === true && retry.ok === true) : (stop.web && retry.chip), tag + 'Stop and Try again went through: ' + J(w.steps));
      assert(w.msgs.length >= 2, tag + 'setup\'s turn answered: ' + J(w.msgs));
      if (streams) {
        assert(w.native && w.methods[0] === 5 && w.methods[1] === 2 && w.methods[2] >= 1, tag + 'coachFetch for each request, coachCancel at Stop and Clear chat, coachLive: ' + J(w.methods));
        assert(w.liveIdModels >= 1 && w.liveIdModels === w.loadingModels, tag + 'every loading model carries liveId: ' + J([w.liveIdModels, w.loadingModels]));
      } else {
        assert(J(w.methods) === '[0,0,0]', tag + 'no coachFetch, coachCancel or coachLive: ' + J(w.methods));
        assert(w.liveIdModels === 0, tag + 'no model carries liveId: ' + w.liveIdModels);
      }
      assert(w.about === about && (!about || !w.retryRow), tag + 'About\'s Typing replies line: ' + J([w.about, w.retryRow]));
      assert(about ? !!(w.ctl && w.ctl.plain) : w.ctl === null, tag + 'the line is a status, not a control: ' + J(w.ctl));
    } finally { await app.close(); }
  });
}

// ── Spec 114's parity table: 'none' (the web composer, fetch) beside coach63 (coach.send, coachFetch) ────────────────
// Both documents stand at one instant of Playwright's clock (the prompts read it), paused before the first send. From
// then the page's time moves only by the loop's own retry sleeps, each run in full once the loop has asked for it
// (__waits), and a quarter second after each turn (the models, the toasts): what the stub Messages API saw, when, and
// what the conversation holds are then the same bytes on both paths, or the stream path changed something.
const T0 = Date.now();
const AT = T0 + 120000;
const settle = async (app) => {
  for (let k = 0; k < 12; k++) {
    const h = await app.page.waitForFunction(() => (!coachLoading ? 'done' : (window.__waits.length > window.__ran ? 'wait' : '')), null, { timeout: 15000 });
    if ((await h.jsonValue()) === 'done') break;
    const w = await ev(app, () => window.__waits[window.__ran++]);
    await app.page.clock.runFor(w);
  }
  await app.page.clock.runFor(250);
};
const firstDiff = (a, b) => {
  let i = 0;
  while (i < a.length && i < b.length && a[i] === b[i]) i++;
  return i >= a.length && i >= b.length ? null : 'at ' + i + ' of ' + a.length + '/' + b.length + ': ' + J(a.slice(Math.max(0, i - 40), i + 60)) + ' against ' + J(b.slice(Math.max(0, i - 40), i + 60));
};
// One case on one path: the page up, the chat open, the clock paused at AT, then the case's steps ({replies}: the
// stub's answers from here; {run, arg}: in the page; {say}: the owner's words, then the turn settled).
async function parityRun(shell, c) {
  const app = await pageBoot(shell, { clock: { time: T0 }, seed: c.seed });
  try {
    await ready(app);
    await ev(app, () => window.__wrapTimers());
    await openChat(app);
    await app.page.clock.pauseAt(AT);
    const native = await ev(app, () => !!(window._fp && _fp.shown && _fp.shown.coach));
    let n = 0;
    for (const s of c.steps) {
      if (s.replies) await ev(app, (R) => window.__fetch(R), s.replies);
      else if (s.run) await ev(app, s.run, s.arg);
      else {
        const r = await send(app, s.say, 'p' + (++n));
        assert(r && r.ok === true, shell + ': ' + c.name + ': "' + s.say + '" was sent: ' + J(r));
        await settle(app);
      }
    }
    const out = await ev(app, () => ({
      now: Date.now(),
      sent: __sent.map((s) => ({ url: s.url, headers: s.headers, body: s.body })), at: __sent.map((s) => s.at), waits: __waits.slice(),
      msgs: __msgs(), stored: localStorage.getItem('kt_coach_msgs'), usage: localStorage.getItem('kt_coach_usage'), noFallback: _coachNoFallback,
      loading: coachLoading, profile: JSON.stringify(getProfile()),
      labels: coachMessages.map((m) => (Array.isArray(m._tools) ? m._tools.map((t) => toolCallLabel(t)) : null)),
      shown: (document.getElementById('screen') || {}).innerText || '',
    }));
    out.native = native;
    out.st = shell === 'none' ? null : await stream(app);
    out.errors = app.errors.slice();
    return out;
  } finally { await app.close(); }
}
const B = (s) => JSON.parse(s.body);
const SONNET = 'claude-sonnet-5-5', HAIKU = 'claude-haiku-4-5-20251001', BETA = 'server-side-fallback-2026-07-01';
const lastOf = (o) => o.msgs[o.msgs.length - 1];
const rate = (status, type, message, after) => err(status, type, message, after === undefined ? undefined : { 'retry-after': String(after) });
const PARITY = [
  { name: 'a Sonnet 5.5 turn with a tool round: fallback on, effort medium, no thinking or tool_choice, append-only, the thinking block echoed unchanged, the fallback marker dropped (114:75-78)',
    steps: [{ replies: [
      ok([{ type: 'thinking', thinking: '', signature: 'sig-1' }, { type: 'tool_use', id: 'tu1', name: 'save_profile', input: { goals: 'Strength' } }], 'tool_use'),
      ok([{ type: 'fallback', from: { model: SONNET }, to: { model: 'claude-sonnet-5' } }, text('Noted: strength is the goal.')]),
    ] }, { say: 'remember I train for strength' }],
    check: (o, tag) => {
      assert(o.sent.length === 2 && o.sent[0].url === 'https://api.anthropic.com/v1/messages' && o.sent[1].url === o.sent[0].url, tag + 'one tool round and the reply, to the Messages API: ' + J(o.sent.map((s) => s.url)));
      const a = o.sent[0], b = o.sent[1], A = B(a), Bd = B(b);
      assert(A.model === SONNET && Bd.model === SONNET, tag + 'both requests run Sonnet 5.5');
      assert(a.headers['anthropic-beta'] === BETA && A.fallbacks === 'default', tag + 'the server-side fallback rides along: ' + J([a.headers['anthropic-beta'], A.fallbacks]));
      assert(A.output_config && A.output_config.effort === 'medium', tag + 'medium effort: ' + J(A.output_config));
      assert(!('thinking' in A) && !('tool_choice' in A) && !('stream' in A) && !('stream' in Bd), tag + 'no thinking setting, no forced tool call and no stream key in the page\'s body: ' + Object.keys(A).join(','));
      assert(a.headers['x-api-key'] === KEY && a.headers['anthropic-dangerous-direct-browser-access'] === 'true' && a.headers['anthropic-version'] === '2023-06-01'
        && a.headers['content-type'] === 'application/json', tag + 'the usual headers');
      const n = A.messages.length;
      assert(J(Bd.messages.slice(0, n)) === J(A.messages), tag + 'the conversation is only appended to within a turn');
      assert(J(Bd.system) === J(A.system) && J(Bd.tools) === J(A.tools), tag + 'the system prompt and tools stay the same within a turn');
      const asst = Bd.messages[n], res = Bd.messages[n + 1];
      assert(asst.role === 'assistant' && J(asst.content[0]) === J({ type: 'thinking', thinking: '', signature: 'sig-1' }) && asst.content[1].type === 'tool_use' && asst.content.length === 2,
        tag + 'the thinking block goes back unchanged before its tool call: ' + J(asst));
      assert(res.role === 'user' && res.content[0].type === 'tool_result' && res.content[0].tool_use_id === 'tu1', tag + 'then the tool result: ' + J(res));
      const last = lastOf(o);
      assert(last.content === 'Noted: strength is the goal.' && J(last._tools.map((t) => t.name)) === '["save_profile"]' && !last._error && !last._local,
        tag + 'the reply after a fallback reads as usual, the marker dropped: ' + J(last));
      assert(JSON.parse(o.profile).goals === 'Strength', tag + 'the tool ran: ' + o.profile);
    } },
  { name: 'a Haiku turn carries no fallback and no effort (114:114)', seed: { kt_coach_model: HAIKU },
    steps: [{ replies: [ok([text('Solid week.')])] }, { say: 'how was my week' }],
    check: (o, tag) => {
      const a = o.sent[0], A = B(a);
      assert(o.sent.length === 1 && A.model === HAIKU && A.max_tokens === 16384, tag + 'the Haiku setting runs Haiku: ' + J([o.sent.length, A.model, A.max_tokens]));
      assert(!('anthropic-beta' in a.headers) && !('fallbacks' in A) && !('output_config' in A), tag + 'no fallback and no effort: ' + J([a.headers, Object.keys(A)]));
      assert(lastOf(o).content === 'Solid week.', tag + 'the reply: ' + J(lastOf(o)));
    } },
  { name: 'the intake turn runs Sonnet 5.5 with its headroom, the default effort and the fallback (114, the intake turn)', seed: { kt_coach_model: HAIKU },
    steps: [{ replies: [ok([text('How many days a week can you train?')])] }, { run: () => { _setIntakeMode(true); render(); } }, { say: '4 days a week, full gym' }],
    check: (o, tag) => {
      const a = o.sent[0], A = B(a);
      assert(o.sent.length === 1 && A.model === SONNET && A.max_tokens === 24576, tag + 'intake runs Sonnet 5.5 with its headroom: ' + J([A.model, A.max_tokens]));
      assert(!('output_config' in A) && A.fallbacks === 'default' && a.headers['anthropic-beta'] === BETA, tag + 'the default effort and the fallback: ' + J(Object.keys(A)));
      assert(lastOf(o).content === 'How many days a week can you train?', tag + 'the reply: ' + J(lastOf(o)));
      if (o.st) assert(o.st.streams[0].opts.idleMs === 300000 && o.st.streams[0].opts.totalMs === 600000, tag + 'setup\'s idle bound is its old total, 300 s: ' + J(o.st.streams[0].opts));
    } },
  { name: 'a 400 over the fallback sends the request again at once without it, for the rest of the session (114:142)',
    steps: [{ replies: [err(400, 'invalid_request_error', 'fallbacks: unexpected value for beta server-side-fallback-2026-07-01'), ok([text('Hi.')])] },
      { say: 'hello' }, { say: 'and now?' }],
    check: (o, tag) => {
      const how = o.sent.map((s) => [s.headers['anthropic-beta'] || '', B(s).fallbacks || '']);
      assert(J(how) === J([[BETA, 'default'], ['', ''], ['', '']]), tag + 'again at once without the fallback, and without it from then on: ' + J(how));
      assert(o.noFallback === true && J(o.waits) === '[]' && o.at[1] === o.at[0], tag + 'the session flag set, no wait before the resend: ' + J([o.noFallback, o.waits, o.at]));
      assert(J(o.msgs.map((m) => m.content)) === J(['hello', 'Hi.', 'and now?', 'Hi.']) && !o.msgs.some((m) => m._error), tag + 'both replies: ' + J(o.msgs));
    } },
  { name: 'a 400 about something else is not retried and shows its error (114:143)',
    steps: [{ replies: [err(400, 'invalid_request_error', 'messages.0.content: Input should be a valid list')] }, { say: 'again' }],
    check: (o, tag) => {
      const last = lastOf(o);
      assert(o.sent.length === 1 && last._error && last._local && !last._errKind && /valid list/.test(last.content) && o.noFallback === false, tag + 'one request, its error shown: ' + J([o.sent.length, last, o.noFallback]));
    } },
  { name: 'a 400 whose body is no JSON reads "API error 400"',
    steps: [{ replies: [{ status: 400, raw: '<html><body>Bad Request</body></html>', headers: { 'content-type': 'text/html' } }] }, { say: 'hello?' }],
    check: (o, tag) => {
      const last = lastOf(o);
      assert(o.sent.length === 1 && last._error && last.content === 'API error 400' && !last._errKind, tag + 'one request, API error 400: ' + J([o.sent.length, last]));
      if (o.st) assert(o.st.incomplete === 0 && o.st.latch === '', tag + 'an error\'s unreadable body is no incomplete answer: ' + J([o.st.incomplete, o.st.latch]));
    } },
  { name: 'a tool called by a name that differs only in letter case runs as that tool; an unknown name answers unknown tool (114:160-163)',
    steps: [{ replies: [
      ok([{ type: 'tool_use', id: 'a', name: 'Save_Profile', input: { dislikes: 'dips' } }, { type: 'tool_use', id: 'b', name: 'save_profiles', input: { likes: 'squats' } }], 'tool_use'),
      ok([text('Got it.')]),
    ] }, { say: 'I avoid dips, and I like squats' }],
    check: (o, tag) => {
      const m2 = B(o.sent[1]).messages, results = m2[m2.length - 1].content.map((b) => ({ id: b.tool_use_id, err: !!b.is_error, out: JSON.parse(b.content) }));
      const [a, b] = results, p = JSON.parse(o.profile), last = lastOf(o);
      assert(o.sent.length === 2 && a.id === 'a' && !a.err && a.out.ok && p.dislikes === 'dips', tag + 'the miscased name runs save_profile: ' + J(a));
      assert(b.id === 'b' && b.err && /unknown tool: save_profiles/.test(b.out.error) && !p.likes, tag + 'an unknown name is still an error the model can correct: ' + J(b));
      assert(last.content === 'Got it.' && last._tools[0].name === 'save_profile' && o.labels[o.labels.length - 1][0] === 'Profile updated', tag + 'its pill reads as the tool it ran: ' + J([last, o.labels]));
    } },
  { name: 'a declined reply says the coach cannot help with it (114:180)',
    steps: [{ replies: [{ body: { id: 'msg', type: 'message', role: 'assistant', model: SONNET, content: [], stop_reason: 'refusal',
      stop_details: { type: 'refusal', category: 'general_harms', explanation: '' }, usage: { input_tokens: 10, output_tokens: 0 } } }] }, { say: 'something it declines' }],
    check: (o, tag) => {
      const last = lastOf(o);
      assert(o.sent.length === 1 && last.content === 'The coach can’t help with that request. Try asking it another way.' && last._error && last._local, tag + 'the decline is named: ' + J(last));
      assert(o.native || /can’t help with that request/.test(o.shown), tag + 'and shown in the web chat');
    } },
  { name: 'a 401 and a 403 say the key was not accepted (Open Settings), without a retry',
    steps: [{ replies: [err(401, 'authentication_error', 'invalid x-api-key'), err(403, 'permission_error', 'This key cannot use the API')] }, { say: 'hello' }, { say: 'hello again' }],
    check: (o, tag) => {
      const notes = o.msgs.filter((m) => m.role === 'assistant');
      assert(o.sent.length === 2 && notes.length === 2 && notes.every((m) => m._error && m._errKind === 'key' && m.content === 'Anthropic did not accept your API key. Check it in Settings › AI Coach.'),
        tag + 'one request each, the key\'s copy: ' + J([o.sent.length, notes]));
    } },
  { name: 'a 400 over the credit balance says out of credit',
    steps: [{ replies: [err(400, 'invalid_request_error', 'Your credit balance is too low to access the Anthropic API. Please go to Plans & Billing to upgrade or purchase credits.')] }, { say: 'hello' }],
    check: (o, tag) => {
      const last = lastOf(o);
      assert(o.sent.length === 1 && last._error && last._errKind === 'billing' && last.content === 'Your Anthropic account is out of credit. Add credit at console.anthropic.com, then try again.',
        tag + 'one request, the credit copy: ' + J([o.sent.length, last]));
    } },
  { name: 'a 429 with retry-after 3 waits 3 s and sends the same bytes again',
    steps: [{ replies: [rate(429, 'rate_limit_error', 'Slow down', 3), ok([text('Fine.')])] }, { say: 'hello' }],
    check: (o, tag) => {
      assert(o.sent.length === 2 && J(o.waits) === '[3000]' && o.at[1] - o.at[0] === 3000, tag + 'the wait is the header\'s: ' + J([o.sent.length, o.waits, o.at]));
      assert(J(o.sent[1]) === J(o.sent[0]) && lastOf(o).content === 'Fine.' && !lastOf(o)._error, tag + 'the same request again, then the reply: ' + J(lastOf(o)));
    } },
  { name: 'three 529s with no retry-after wait 2.5 s and 5 s, then show the API\'s words',
    steps: [{ replies: [rate(529, 'overloaded_error', 'Overloaded')] }, { say: 'hello' }],
    check: (o, tag) => {
      const last = lastOf(o);
      assert(o.sent.length === 3 && J(o.waits) === '[2500,5000]' && o.at[1] - o.at[0] === 2500 && o.at[2] - o.at[1] === 5000, tag + 'two more shots, 2.5 s and 5 s apart: ' + J([o.sent.length, o.waits, o.at]));
      assert(J(o.sent[1]) === J(o.sent[0]) && J(o.sent[2]) === J(o.sent[0]), tag + 'the same request each time');
      assert(last._error && last.content === 'Overloaded' && !last._errKind, tag + 'then the error: ' + J(last));
    } },
  { name: 'a 503 with retry-after 40 waits the 30 s cap, a 429 with retry-after 1 the 2 s floor',
    steps: [{ replies: [rate(503, 'api_error', 'Unavailable', 40), rate(429, 'rate_limit_error', 'Slow down', 1), ok([text('Back.')])] }, { say: 'hello' }],
    check: (o, tag) => {
      assert(o.sent.length === 3 && J(o.waits) === '[30000,2000]' && o.at[1] - o.at[0] === 30000 && o.at[2] - o.at[1] === 2000, tag + 'the cap and the floor: ' + J([o.sent.length, o.waits, o.at]));
      assert(lastOf(o).content === 'Back.' && !lastOf(o)._error, tag + 'then the reply: ' + J(lastOf(o)));
    } },
  { name: 'a network rejection says Could not connect',
    steps: [{ replies: [{ throws: true }] }, { say: 'hello' }],
    check: (o, tag) => {
      const last = lastOf(o);
      assert(o.sent.length === 1 && last._error && last._local && !last._errKind && last.content === 'Could not connect. Check your internet connection.', tag + 'one request, the network copy: ' + J([o.sent.length, last]));
      if (o.st) assert(o.st.streams[0].answers.join() === 'fail' && o.st.streams[0].last.reason === 'network' && o.st.latch === '' && o.st.incomplete === 0, tag + 'the shell answered fail network: nothing latched or counted: ' + J(o.st));
    } },
  { name: 'a reply cut off at max_tokens carries on in the next request, its text glued',
    steps: [{ replies: [ok([text('The plan is to add')], 'max_tokens'), ok([text(' weight each week.')])] }, { say: 'what is the plan?' }],
    check: (o, tag) => {
      const m2 = B(o.sent[1]).messages, last = lastOf(o);
      assert(o.sent.length === 2 && /^You were cut off \(max_tokens\)\. Continue exactly where you left off\.$/.test(m2[m2.length - 1].content) && m2[m2.length - 2].role === 'assistant',
        tag + 'the nudge after the cut reply: ' + J(m2.slice(-2)));
      assert(last.content === 'The plan is to add weight each week.' && !last._error && o.msgs.length === 2, tag + 'one reply, glued: ' + J(o.msgs));
    } },
];
for (const c of PARITY) {
  serial('parity with fetch (spec 114\'s table): ' + c.name, async () => {
    const [web, nat] = await Promise.all([parityRun('none', c), parityRun('coach63', c)]);
    for (const [o, tag] of [[web, 'none: '], [nat, 'coach63: ']]) {
      assert(o.errors.length === 0, tag + 'no page errors: ' + o.errors.join(' | '));
      assert(o.loading === false, tag + 'the turn ended');
      c.check(o, tag);
    }
    assert(!web.native && nat.native, 'the web chat under none, the native chat under coach63: ' + J([web.native, nat.native]));
    // the stream path: every request through coachFetch, each attempt answered once and for all, nothing cancelled
    const st = nat.st;
    assert(st.calls === nat.sent.length && st.streams.length === nat.sent.length && st.streams.every((s) => s.fetched && s.final && s.keyed && !s.cancelled) && st.cancels === 0,
      'coach63: one coachFetch for each request, each with the key and a final answer, none cancelled: ' + J(st));
    assert(new Set(st.streams.map((s) => s.id)).size === st.streams.length && st.streams.every((s) => s.opts.boot && s.opts.url === 'https://api.anthropic.com/v1/messages' && s.opts.key === '[redacted]' && s.opts.totalMs === 600000),
      'coach63: an id of its own for every attempt, the boot, the url, the total bound; the mock\'s record holds no key: ' + J(st.streams.map((s) => [s.id, s.opts])));
    // the parity itself
    for (let i = 0; i < Math.max(web.sent.length, nat.sent.length); i++) {
      const a = web.sent[i], b = nat.sent[i];
      assert(a && b && a.url === b.url && J(a.headers) === J(b.headers), 'request ' + (i + 1) + ': the same url and headers: ' + J([a && [a.url, a.headers], b && [b.url, b.headers]]).split(KEY).join('<key>'));
      assert(a.body === b.body, 'request ' + (i + 1) + ': the same body, byte for byte: ' + firstDiff(a.body, b.body));
    }
    assert(J(web.msgs) === J(nat.msgs), 'the conversation (content, _error, _errKind, _tools): ' + firstDiff(J(web.msgs), J(nat.msgs)));
    assert(web.noFallback === nat.noFallback, '_coachNoFallback: ' + J([web.noFallback, nat.noFallback]));
    assert(J(web.waits) === J(nat.waits) && J(web.at) === J(nat.at) && web.now === nat.now, 'the retry waits, and when each request went: ' + J([web.waits, nat.waits, web.at, nat.at, web.now, nat.now]));
    assert(web.stored === nat.stored, 'kt_coach_msgs, byte for byte: ' + firstDiff(String(web.stored), String(nat.stored)));
    assert(web.usage === nat.usage, 'kt_coach_usage: ' + J([web.usage, nat.usage]));
    assert(web.profile === nat.profile, 'the profile the tools wrote: ' + J([web.profile, nat.profile]));
  });
}

// ── The live reply ───────────────────────────────────────────────────────────────────────────────────────────────────
// A streamed turn in the chat's pushes ([kind, rev, payload, boot?] in call order, from `from` on): from the first model
// that says loading to the model the reply lands with (the first after it that does not).
const turnOf = (P, from) => {
  const i0 = P.findIndex((p, i) => i >= (from || 0) && p[0] === 'model' && p[2].loading);
  let i1 = -1;
  for (let i = i0 + 1; i0 >= 0 && i < P.length; i++) if (P[i][0] === 'model' && !P[i][2].loading) { i1 = i; break; }
  if (i0 < 0 || i1 < 0) return { i0, i1, during: [], lives: [], models: [], landing: null, after: [], rid: null };
  const during = P.slice(i0, i1);
  return { i0, i1, during, lives: during.filter((p) => p[0] === 'live'), models: during.filter((p) => p[0] === 'model'), landing: P[i1], after: P.slice(i1 + 1), rid: P[i0][2].liveId || null };
};
const rising = (P) => P.every((p, i) => i === 0 || p[1] > P[i - 1][1]);
// The entry the page builds for a reply of these words, as the live reply's stand-in (quiet: no chips), after the
// message at index `after` (its day is the day before the reply's).
const entriesFor = (app, texts, rid, at, after) => ev(app, (a) => {
  const u = coachMessages[a.after], day = u && u.at ? _ymdLocal(new Date(u.at)) : '';
  return a.texts.map((x) => JSON.stringify(_coachMsgModel({ role: 'assistant', content: String(x).trim(), at: a.at || null, _mid: a.rid }, day, true)));
}, { texts, rid, at, after });
const prefixes = (before, t, chunk) => {
  const out = [];
  for (let k = chunk; k < t.length; k += chunk) out.push(before + t.slice(0, k));
  out.push(before + t);
  return out;
};
// The words so far as the chat is sent them (chatui-1's contract): a last line that has not ended is held back when it
// starts with "%" or is a table's separator row being written under a table row (the RUN reply it serves holds no
// line-start mark or star, so _fpOpenLine changes nothing there).
const shownOf = (t) => {
  const i = t.lastIndexOf('\n'), last = t.slice(i + 1), prev = i >= 0 ? t.slice(t.lastIndexOf('\n', i - 1) + 1, i) : '';
  return /^\s*%/.test(last) || (i >= 0 && /^\s*\|[\s|:-]*$/.test(last) && /^\s*\|/.test(prev)) ? t.slice(0, i + 1) : t;
};
const quietOf = (entry) => { const e = JSON.parse(JSON.stringify(entry)); if (e.body && e.body.k === 'cmb') e.body.actions = []; return e; };
// What every streamed turn's pushes must hold, whatever it streamed: one rev counter rising; liveId (the reply's
// reserved id) in every model while the turn loads and in none outside; every live push that id and this boot's; no
// coachLive once the reply has landed.
const liveRules = (P, t, tag) => {
  assert(t.landing, tag + 'the turn is in the pushes, from a loading model to its landing: ' + J(P.map((p) => [p[0], p[1]])));
  assert(rising(P), tag + 'one rev counter, rising over models and live pushes: ' + J(P.map((p) => [p[0], p[1]])));
  assert(typeof t.rid === 'string' && /^m\d+\.\w+$/.test(t.rid), tag + 'the loading model carries liveId, a message id: ' + J(t.rid));
  assert(t.models.every((p) => p[2].loading === true && p[2].liveId === t.rid && !p[2].messages.some((m) => m.id === t.rid)),
    tag + 'every model while the turn loads carries that liveId, and no message with it yet: ' + J(t.models.map((p) => [p[1], p[2].loading, p[2].liveId])));
  const idle = P.filter((p) => p[0] === 'model' && !p[2].loading);
  assert(idle.length >= 2 && idle.every((p) => !('liveId' in p[2])), tag + 'no liveId in a model that is not loading: ' + J(idle.map((p) => [p[1], p[2].loading, p[2].liveId])));
  const boot = t.landing[2].boot;
  assert(t.lives.every((p) => p[2] && p[2].id === t.rid && p[2].role === 'assistant' && p[3] === boot), tag + 'every live push is the reserved id\'s, sent with this boot: ' + J(t.lives.map((p) => [p[1], p[2] && p[2].id, p[3]])));
  assert(t.after.every((p) => p[0] !== 'live'), tag + 'no coachLive once the reply has landed: ' + J(t.after.map((p) => [p[0], p[1]])));
};

serial('the live reply (coach63): each push is the landed reply\'s entry over the words so far, the last one the landed entry itself; liveId only while the turn loads; nothing live after the landing; the landed message keeps the reserved id and the first live text\'s time; never through render()', async () => {
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = { chunk: 40, delay: 30 };' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)])]);
    await openChat(app);
    const t0 = Date.now();
    const r = await send(app, 'How was my week?', 'l1');
    await landed(app);
    await app.page.waitForTimeout(250);   // past the live push's own timer
    const P = await ev(app, () => __pushes());
    const t = turnOf(P);
    liveRules(P, t, '');
    assert(r.ok === true && r.id && r.id !== t.rid, 'the owner\'s message has its own id, the reply\'s is reserved after it: ' + J([r, t.rid]));
    assert(t.lives.length >= 3, 'the reply came in steps: ' + t.lives.length + ' live pushes');
    assert(t.models.length === 1 && t.during[0][0] === 'model' && t.during.slice(1).every((p) => p[0] === 'live'),
      'while the reply types nothing goes through render(): one loading model, then live pushes only: ' + J(t.during.map((p) => [p[0], p[1]])));
    // each push: the entry of the reply over a prefix of its words, growing
    const at = t.lives[0][2].at, texts = prefixes('', LONG, 40);
    const exp = await entriesFor(app, texts, t.rid, at, 0);
    const where = t.lives.map((p) => exp.indexOf(J(p[2])));
    assert(where.every((k, i) => k >= 0 && (i === 0 || k > where[i - 1])), 'each live push is the reply\'s own entry over the words so far, longer each time: ' + J(where));
    assert(where[where.length - 1] === exp.length - 1, 'the last live push holds the whole reply: ' + J(where));
    // the landing
    const landedEntry = t.landing[2].messages[t.landing[2].messages.length - 1];
    assert(landedEntry.id === t.rid && J(t.lives[t.lives.length - 1][2]) === J(quietOf(landedEntry)), 'the last live push before the landing is the landed entry: ' + firstDiff(J(t.lives[t.lives.length - 1][2]), J(quietOf(landedEntry))));
    const m = await ev(app, () => ({ msgs: coachMessages.map((x) => ({ role: x.role, content: x.content, at: x.at, mid: x._mid, partial: x._partial || null })),
      stored: JSON.parse(localStorage.getItem('kt_coach_msgs')), turn: _fpStream.turn, att: _fpStream.att }));
    const last = m.msgs[m.msgs.length - 1];
    assert(m.msgs.length === 2 && last.content === LONG && last.mid === t.rid && !last.partial, 'the landed message is the reply, under the reserved id: ' + J(last));
    assert(typeof at === 'number' && at >= t0 && last.at === at && t.lives.every((p) => p[2].at === at) && m.stored[1].at === at && !('_mid' in m.stored[1]),
      'it keeps the moment its first words came, as every live push carried it (stored too, without the id): ' + J([t0, at, last.at, m.stored[1]]));
    assert(m.turn === null && m.att === null, 'the turn and its attempt are over: ' + J([m.turn, m.att]));
    const s = await stream(app);
    assert(s.calls === 1 && s.cancels === 0 && s.streams[0].final && s.streams[0].answers[s.streams[0].answers.length - 1] === 'done', 'one coachFetch, answered done, nothing cancelled: ' + J(s));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('the live reply (tabs63): a %% reply types out under its own eyebrow with no chips, and lands as the last live push with its actions; the hub\'s line stays "Coach is replying…" and is not rebuilt for each step', async () => {
  const app = await pageBoot('tabs63', { init: 'window.__fpShellStream = { chunk: 60, delay: 25 };' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(RUN)])]);
    await openChat(app);
    const homes0 = await ev(app, () => __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'coachHome').length);
    await send(app, 'How was my run?', 'l2');
    await landed(app);
    await app.page.waitForTimeout(250);
    const P = await ev(app, () => __pushes());
    const t = turnOf(P);
    liveRules(P, t, '');
    assert(t.lives.length >= 3, 'the reply came in steps: ' + t.lives.length);
    const lastLive = t.lives[t.lives.length - 1][2], landedEntry = t.landing[2].messages[t.landing[2].messages.length - 1];
    assert(landedEntry.id === t.rid && landedEntry.eyebrow === 'COACH · Run analysis' && landedEntry.body.k === 'cmb' && landedEntry.body.actions.length === 2,
      'the landed reply: its eyebrow, its blocks, its two actions: ' + J([landedEntry.id, landedEntry.eyebrow, landedEntry.body.k, landedEntry.body.actions]));
    assert(t.lives.every((p) => !p[2].body.actions || p[2].body.actions.length === 0), 'no live push offers a chip');
    assert(J(lastLive) === J(quietOf(landedEntry)), 'the last live push is the landed entry with its actions emptied: ' + firstDiff(J(lastLive), J(quietOf(landedEntry))));
    // the last step is the done's: the reply's whole text (its last line ended with the reply)
    const shown = prefixes('', RUN, 60).map((x, i, a) => (i < a.length - 1 ? shownOf(x) : x)).filter((x, i, a) => i === 0 || x !== a[i - 1]);
    const exp = await entriesFor(app, shown, t.rid, lastLive.at, 0);
    const where = t.lives.map((p) => exp.indexOf(J(p[2])));
    assert(where.every((k, i) => k >= 0 && (i === 0 || k > where[i - 1])), 'each live push is the reply\'s own entry over the words so far, a %% line still being written held back until its newline: ' + J(where));
    assert(t.lives.every((p) => J(p[2]).indexOf('%') < 0), 'no live push shows marker text: ' + J(t.lives.map((p) => p[2].body)));
    // the hub: its Open Chat line says replying, by signature (one model as the turn starts, one as it lands)
    const homes = await ev(app, (n) => __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'coachHome').slice(n).map((c) => c[1].json), homes0);
    assert(homes.length >= 1 && homes.length <= 2 && homes[0].indexOf('Coach is replying…') >= 0 && homes.every((h) => h.indexOf('Good session') < 0 || h.indexOf('Coach is replying…') < 0),
      'the hub model went by signature, saying Coach is replying…, never per live step: ' + J(homes.map((h) => h.length)));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('the live reply across rounds: a tool round\'s words stay as the next round types under them, one reserved id for the turn, the pill in the loading model; a round that carries on a cut reply is glued as the landed reply is', async () => {
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = { chunk: 50, delay: 20 };' });
  try {
    await ready(app);
    await openChat(app);
    // (1) a tool round, then the reply
    await ev(app, (R) => window.__fetch(R), [ok([text('On it.'), { type: 'tool_use', id: 'tu1', name: 'save_profile', input: { goals: 'Strength' } }], 'tool_use'), ok([text(LONG)])]);
    await send(app, 'remember I train for strength, and how was my week?', 'r1');
    await landed(app);
    await app.page.waitForTimeout(250);
    let P = await ev(app, () => __pushes());
    let t = turnOf(P);
    liveRules(P, t, 'tool round: ');
    const toolModels = t.models.filter((p) => p[2].running && p[2].running.length);
    assert(t.models.length >= 2 && toolModels.length >= 1 && toolModels[0][2].running[0].label === 'Profile updated', 'tool round: the pill rides in a loading model after the tool ran: ' + J(t.models.map((p) => [p[1], p[2].running])));
    let exp = await entriesFor(app, ['On it.'].concat(prefixes('On it.\n\n', LONG, 50)), t.rid, t.lives[0][2].at, 0);
    let where = t.lives.map((p) => exp.indexOf(J(p[2])));
    assert(where[0] === 0 && where.every((k, i) => k >= 0 && (i === 0 || k > where[i - 1])) && where[where.length - 1] === exp.length - 1,
      'tool round: the first round\'s words, then the second round\'s under them as its own paragraph, up to the whole reply: ' + J(where));
    const iTool = t.during.indexOf(toolModels[0]);
    assert(t.during.slice(iTool + 1).every((p) => p[0] !== 'live' || exp.indexOf(J(p[2])) >= 1), 'tool round: after the tool no live push drops the first round\'s words');
    let landedEntry = t.landing[2].messages[t.landing[2].messages.length - 1], lastLive = t.lives[t.lives.length - 1][2];
    assert(landedEntry.id === t.rid && landedEntry.pills.length === 1 && J(['id', 'role', 'at', 'day', 'eyebrow', 'body'].map((k) => lastLive[k])) === J(['id', 'role', 'at', 'day', 'eyebrow', 'body'].map((k) => landedEntry[k])),
      'tool round: the landed reply is the last live push (id, time, day, eyebrow, body), now with its pill: ' + J([lastLive.id, landedEntry.id, landedEntry.pills]));
    const s1 = await stream(app);
    assert(s1.calls === 2 && s1.streams[0].id !== s1.streams[1].id && s1.cancels === 0, 'tool round: an attempt id for each round: ' + J(s1.streams.map((x) => x.id)));
    // (2) a reply cut at max_tokens carries on: glued, no paragraph break
    const n0 = P.length;
    await ev(app, () => { window.__fpShellStream = { chunk: 0, delay: 20 }; });
    await ev(app, (R) => window.__fetch(R), [ok([text('The plan is to add')], 'max_tokens'), ok([text(' weight each week.')])]);
    await send(app, 'what is the plan?', 'r2');
    await landed(app);
    await app.page.waitForTimeout(250);
    P = await ev(app, () => __pushes());
    t = turnOf(P, n0);
    liveRules(P, t, 'carry-on: ');
    exp = await entriesFor(app, ['The plan is to add', 'The plan is to add weight each week.'], t.rid, t.lives[0][2].at, 2);
    where = t.lives.map((p) => exp.indexOf(J(p[2])));
    assert(J(where) === '[0,1]', 'carry-on: the cut words, then the same words carried on with no break: ' + J([where, t.lives.map((p) => p[2].body)]));
    landedEntry = t.landing[2].messages[t.landing[2].messages.length - 1];
    assert(J(t.lives[1][2]) === J(quietOf(landedEntry)) && (await ev(app, () => coachMessages[coachMessages.length - 1].content)) === 'The plan is to add weight each week.',
      'carry-on: the landed reply is the last live push: ' + J(landedEntry.body));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// ── The live text at every prefix (final review chatui-1) ─────────────────────────────────────────────────────────────
// The page's half of the contract with the SwiftUI chat: no live entry ends in a marker line that has not ended (a last
// line that starts with "%", held back until its newline comes) or in a table's separator row being written; no list,
// numbered, heading, quote or rule mark alone, and no open `**` or trailing star of one (cut before it: a bold phrase
// comes whole, and an open `**` that md() can no longer pair or that runs past 80 characters is let go, the line sent
// as written); a live
// entry whose body has nothing to draw (no text, no section) is a retraction, and a %% block with its eyebrow and no
// sections yet is content (the head of the card that will land); at every prefix of a reply what the chat is sent is
// something the finished reply contains, and it never goes back to nothing once it showed something.
// typingPrefix(a, b): a is b as it types: strings a prefix, arrays no longer with every element but the last equal,
// objects the same keys, each a typing prefix.
const typingPrefix = (a, b) => {
  if (typeof a !== typeof b || Array.isArray(a) !== Array.isArray(b) || (a === null) !== (b === null)) return false;
  if (typeof a === 'string') return b.startsWith(a);
  if (Array.isArray(a)) return a.length <= b.length && a.every((x, i) => (i < a.length - 1 ? J(x) === J(b[i]) : typingPrefix(x, b[i])));
  if (a && typeof a === 'object') { const ka = Object.keys(a).sort(), kb = Object.keys(b).sort(); return J(ka) === J(kb) && ka.every((k) => typingPrefix(a[k], b[k])); }
  return a === b;
};
const nothingToDraw = (e) => !e.body || (e.body.k === 'md' && e.body.blocks.length === 0);
const PREFIX_REPLIES = [
  ['a %% reply (type, words, metric rows, a takeaway, actions)', '', RUN],
  ['a reply with a pipe table', '', 'Here is the week:\n\n| Lift | Sets | Load |\n|---|:---:|---|\n| Squat | 3 | 225 |\n| Bench | 3 | 165 |\n\nKeep both there.'],
  ['a plain reply (a % inside a line is words)', '', 'Your easy runs held 5:30 per km, about 5% faster than last month.\n\nKeep the long run where it is and add one stride session.'],
  // the first round's words end on a whole marker line (its round ended there): drawn from the second round's start
  ['the second round of a %% reply, under a first round that ended on a marker line', '%%type: Strength review\n%%metric: SQUAT | 225 | vs 225 | 0 | plain', 'Bench moved up.\n%%metric: BENCH | 165 | vs 160 | +5 | good\n%%takeaway: Hold the squat one more week.'],
  ['a bulleted list', '', 'Three things this week:\n\n- Sleep eight hours\n* Two easy runs\n+ One heavy squat day\n\nThat is all.'],
  ['a numbered list', '', 'Do these in order:\n\n1. Warm up for ten minutes\n2) Squat three sets of five\n10. Stretch\n\nDone.'],
  ['headings', '', '## This week\n\nKeep the squat at 225.\n\n### Next week\n\nAdd five pounds.'],
  ['a rule', '', 'Your week is done.\n\n---\n\nNext week starts Monday.\n\n***\n\nRest well.'],
  ['bold words', '', 'Squat **225 for five** today, then **rest** tomorrow.\n\n- **Bench** at 165\n- **Row** at 135\n\n**Sleep** comes first.'],
];
serial('the live text at every prefix: a %% reply, a pipe table, plain words, a second round, lists, headings, a rule and bold words: no marker line, separator row, lone list or heading mark or open ** before it completes, the eyebrow whole from the first push, a typing prefix of the finished reply, never back to nothing, plain words never held', async () => {
  const app = await pageBoot('coach63');
  try {
    await ready(app);
    const bad = [];   // the first break of each reply, so a failing run names every reply that breaks
    for (const [label, total, full] of PREFIX_REPLIES) {
      const check = (ok, what) => { if (!ok) throw new Error(what); };
      const out = await ev(app, (a) => {
        const T = { gen: _coachGen, rid: 'm900.t', at: 1, total: a.total, cont: false, texts: [] };
        const day = _coachLastDay(), whole = (a.total ? a.total + '\n\n' : '') + a.full;
        const fin = _coachMsgModel({ role: 'assistant', content: whole.trim(), at: 1, _mid: 'm900.t' }, day, true);
        const raw = [], live = [];
        for (let n = 0; n <= a.full.length; n++) {
          const p = a.full.slice(0, n);
          T.texts = p ? [p] : [];
          live.push(_fpLiveEntry(T));
          raw.push(_coachMsgModel({ role: 'assistant', content: ((a.total ? a.total + '\n\n' : '') + p).trim(), at: 1, _mid: 'm900.t' }, day, true));
        }
        // a done: the attempt's text blocks are whole (the page marks the turn so), and the reply is drawn as it lands
        T.texts = [a.full]; T.whole = true;
        return { fin, live, raw, done: _fpLiveEntry(T) };
      }, { total, full });
      const tag = label + ': ';
      let seen = false;
      try {
        out.live.forEach((e, n) => {
          const at = ' at ' + n + ' ' + J(full.slice(Math.max(0, n - 24), n)) + ': ' + J([e.eyebrow, e.body]);
          if (nothingToDraw(e)) { check(!seen, tag + 'never back to nothing once it showed something' + at); return; }
          seen = true;
          check(e.id === out.fin.id && e.role === 'assistant' && e.at === out.fin.at && e.day === out.fin.day, tag + 'the reply\'s own id, time and day' + at);
          check(e.eyebrow === out.fin.eyebrow, tag + 'the eyebrow is the finished reply\'s, whole (' + J(out.fin.eyebrow) + ')' + at);
          check(typingPrefix(e.body, out.fin.body), tag + 'what the chat is sent is the finished reply as it types (no marker text, no half-made row)' + at);
        });
        check(seen && J(out.done) === J(out.fin), tag + 'at the done the live entry is the finished reply\'s own: ' + firstDiff(J(out.done), J(out.fin)));
        if (label.startsWith('a plain')) check(out.live.every((e, n) => J(e) === J(out.raw[n])), tag + 'a % inside a line holds nothing: every prefix as written');
      } catch (e) { bad.push(e.message); }
    }
    assert(bad.length === 0, bad.length + ' of ' + PREFIX_REPLIES.length + ' replies break the contract:\n    ' + bad.join('\n    '));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('the unfinished last line as the chat is sent it (_fpOpenLine): cut at an unpaired ** and at a trailing run of stars that pairs nothing, held whole while only a mark is left; a ** in a code span, a closed italic, 3*5 and an italic being typed as written; an open ** that md() can no longer pair or that runs past 80 characters let go, a bold-italic phrase whole, and at every prefix a prefix of the line that never gets shorter', async () => {
  const app = await pageBoot('coach63');
  try {
    await ready(app);
    const ROWS = [['Squat **Bo', 'Squat '], ['Squat **', 'Squat '], ['Squat *', 'Squat '], ['Squat **Bold text*', 'Squat '], ['**Bold** and **mo', '**Bold** and '],
      ['**Bold**', '**Bold**'], ['an *easy*', 'an *easy*'], ['Keep it *easy', 'Keep it *easy'], ['3*5 sets', '3*5 sets'], ['225 lb', '225 lb'],
      ['-', ''], ['- ', ''], ['- *', ''], ['- **Be', ''], ['1.', ''], ['12', ''], ['##', ''], ['---', ''], ['>', ''], ['**', ''], ['*', ''],
      ['Use `a**b` here', 'Use `a**b` here'], ['Use `**` then **Bo', 'Use `**` then '], ['an *easy**', 'an *easy*']];
    // The hold lets go of an open ** that md() can no longer pair (a later star inside it) or that runs past 80
    // characters: the line as written. A bold-italic phrase and a bold with a star after it come whole.
    const LONG_OPEN = ['See **the *big* lift** and then a long tail of words that runs on well past the end of the bold', '2**10 is 1024, which is how quickly a number grows when you double it ten times, one step after another',
      '**3*5**', '**Week 3 (*deload*)**', '***Great work***', '**A***'];
    const W80 = 'hold the bar tight and drive it up through the floor with your legs, then lock out'.slice(0, 80);
    assert(W80.length === 80 && !W80.includes('*'), 'eighty characters with no star: ' + W80.length);
    const MORE = LONG_OPEN.map((l) => [l, l]).concat([['Squat **' + W80, 'Squat '], ['Squat **' + W80 + '!', 'Squat **' + W80 + '!']]);
    const got = await ev(app, (R) => R.map(([line]) => _fpLiveShown({ gen: _coachGen, rid: 'm1.t', at: 1, total: 'Hello.', cont: false, texts: ['Hi.\n' + line], whole: false })), ROWS.concat(MORE));
    const bad = ROWS.concat(MORE).map(([line, want], i) => [line, want, got[i]]).filter((r) => r[2] !== 'Hello.\n\nHi.\n' + r[1]);
    assert(bad.length === 0, 'each row [line, shown, got]: ' + J(bad));
    // The walk: at every prefix of each line the line's sent part is a prefix of it (or nothing), never shorter than at
    // the prefix before (nothing the model did not write, no step back).
    const WALK = LONG_OPEN.concat(ROWS.map((r) => r[0]), ['**Bold** and **more** here', '- **Bench** at 165', 'Use `**` then **Bo', '*Note:***Bold** here', 'an *easy** day']);
    const walked = await ev(app, (L) => L.map((line) => { const o = []; for (let n = 0; n <= line.length; n++) o.push(_fpOpenLine(line.slice(0, n))); return o; }), WALK);
    const steps = [];
    WALK.forEach((line, k) => {
      let was = 0;
      walked[k].forEach((o, n) => {
        if (o !== '' && !line.slice(0, n).startsWith(o)) steps.push([line, n, o, 'not a prefix']);
        else if (o.length < was) steps.push([line, n, o, 'shorter than ' + was]);
        was = Math.max(was, o.length);
      });
    });
    assert(steps.length === 0, 'each step [line, prefix length, sent, why]: ' + J(steps));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// ── Stop (D5) ────────────────────────────────────────────────────────────────────────────────────────────────────────
// The k-th attempt of the document has given n live answers, and its turn is past its first half second (from then a
// Stop is taken).
const typing = (app, n, k) => app.page.waitForFunction((a) => {
  const s = __fpShell.streams[a.k];
  return !!s && s.answers.filter((x) => x[0] === 'live').length >= a.n && Date.now() - _coachTurnAt >= 560;
}, { n, k: k || 0 }, { timeout: 15000 });
// Stop as the native chat sends it, with what the page held at that instant.
const stopNow = (app, how) => ev(app, async (how) => {
  const T = _fpStream.turn;
  const o = { g0: _coachGen, t0: performance.now(), rid: T && T.rid, at: T && T.at, liveText: T ? _fpLiveText(T).trim() : null };
  if (how === 'clear') clearCoachHistory(); else o.a = await __fpShell.call('coach.stop');
  o.g1 = _coachGen; o.loading = coachLoading; o.turn = _fpStream.turn; o.n = coachMessages.length;
  return o;
}, how || 'stop');
// What the page and the shell's mock hold once a Stop (at the mock's time t0) has settled.
const afterStop = (app, t0) => ev(app, (t0) => ({
  cancels: __cancels.slice(), msgs: __msgs(), mids: coachMessages.map((m) => m._mid || null), ats: coachMessages.map((m) => m.at || null),
  stored: localStorage.getItem('kt_coach_msgs'), livesAfter: __fpShell.lives().filter((l) => l.at > t0).length,
  streams: __fpShell.streams.map((s) => ({ id: s.id, cancelled: s.cancelled, final: s.final,
    after: s.answers.filter((a) => a[2] > t0).map((a) => a[0] + (a[1] && a[1].reason ? ':' + a[1].reason : '')) })),
  open: __fpShell.open(), loading: coachLoading, P: __pushes(), sent: __sent.map((s) => s.body), profile: JSON.stringify(getProfile()),
  turn: _fpStream.turn, att: _fpStream.att, latch: _fpStream.latch,
}), t0);
const CHIPPED = '%%type: Run analysis\n%%action: Set goal pace 8:05 | Set my run goal pace to 8:05/km\n' + LONG;
const STOPPED = { content: 'Stopped.', _local: true, _stopped: true, _error: false };
const isNote = (m, want) => m && m.role === 'assistant' && Object.keys(want).every((k) => m[k] === want[k]);

serial('Stop (coach63): one coachCancel, after the generation moved; what was written stays as the reply cut short (_partial, the reserved id, its first words\' time, drawn as its live row was, no chips), ahead of Stopped., stored; live answers still on their way change nothing; Try again replaces it and sends again from the owner\'s message', async () => {
  // six steps of the reply, then the shell says nothing more until it is cancelled (the Stop cannot come too late)
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [{ chunk: 40, delay: 150, hang: 6, late: 2 }, { chunk: 0 }];' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(CHIPPED)]), ok([text('Second time round.')])]);
    await openChat(app);
    await send(app, 'How was my run?', 's1');
    await typing(app, 4);   // 160 characters in: past the %%action line
    const st = await stopNow(app);
    await app.page.waitForTimeout(250);
    const o = await afterStop(app, st.t0);
    assert(st.a && st.a.ok === true && st.g1 === st.g0 + 1 && st.loading === false && st.turn === null, 'coach.stop took: the generation moved, nothing loading, no turn: ' + J(st));
    assert(o.cancels.length === 1 && o.cancels[0].id === o.streams[0].id && o.cancels[0].gen === st.g0 + 1,
      'one coachCancel, for the open attempt, sent after the generation moved: ' + J([o.cancels, st.g0, o.streams[0].id]));
    assert(o.streams[0].cancelled && o.streams[0].final && J(o.streams[0].after) === J(['live', 'live', 'fail:cancelled']) && o.open.length === 0,
      'the shell ended the attempt: two live answers that were on their way, then cancelled: ' + J(o.streams));
    assert(o.livesAfter === 0, 'no coachLive after the Stop (the late answers drew nothing): ' + o.livesAfter);
    // the reply cut short
    const part = o.msgs[1], known = prefixes('', CHIPPED, 40).map((x) => x.trim());
    assert(o.msgs.length === 3 && part.role === 'assistant' && part._partial === 1 && !part._local && !part._error && !part._stopped && part._tools === null,
      'the owner\'s words, the reply cut short, the note: ' + J(o.msgs));
    assert(part.content && part.content === st.liveText && known.indexOf(part.content) >= 3, 'its words are what the coach had written at the Stop: ' + J([part.content, st.liveText]));
    assert(o.mids[1] === st.rid && typeof st.at === 'number' && o.ats[1] === st.at, 'under the reserved id, at its first words\' time: ' + J([o.mids, st.rid, o.ats, st.at]));
    assert(isNote(o.msgs[2], STOPPED), 'then Stopped.: ' + J(o.msgs[2]));
    const stored = JSON.parse(o.stored);
    assert(stored.length === 3 && J(Object.keys(stored[1]).sort()) === J(['_partial', 'at', 'content', 'role']) && stored[1]._partial === 1 && stored[1].content === part.content && stored[1].at === st.at
      && stored[2]._local === true && stored[2]._stopped === true,
      'stored as cut short (its id stays in memory): ' + J(stored.slice(1)));
    // the model the Stop pushed: the reply drawn exactly as its live row was, no chips, no pills; Try again on the note
    const t = turnOf(o.P);
    const m = t.landing && t.landing[2];
    assert(m && m.loading === false && !('liveId' in m) && m.messages.length === 3 && t.models.every((p) => p[2].liveId === st.rid), 'the Stop\'s model: not loading, no liveId, three messages: ' + J(m && [m.loading, m.liveId, m.messages.length]));
    const [asLive] = await entriesFor(app, [part.content], st.rid, st.at, 0);
    const chips = await ev(app, () => _coachMsgModel(coachMessages[1], _ymdLocal(new Date(coachMessages[0].at)), false).body.actions.length);
    assert(J(m.messages[1]) === asLive && m.messages[1].body.actions.length === 0 && chips === 1 && m.messages[1].pills.length === 0,
      'the reply cut short is its live row\'s own entry: no chips (its words hold an action), no pills: ' + firstDiff(J(m.messages[1]), asLive) + ' ' + chips);
    assert(m.messages[2].stopped === true && m.messages[2].chip === 'retry' && m.messages[1].chip === null, 'Try again sits on the note: ' + J(m.messages.map((x) => x.chip)));
    // Try again
    const n0 = o.P.length;
    const r = await ev(app, () => __fpShell.call('coach.retry'));
    await landed(app);
    await app.page.waitForTimeout(150);
    const again = await afterStop(app, st.t0);
    assert(r.ok === true && again.msgs.length === 2 && again.msgs[1].content === 'Second time round.' && !again.msgs[1]._partial && again.msgs[0].role === 'user',
      'Try again: the reply cut short and its note are gone, the new reply in their place: ' + J([r, again.msgs]));
    assert(again.sent.length === 2 && J(JSON.parse(again.sent[1]).messages) === J(JSON.parse(again.sent[0]).messages),
      'sent again from the owner\'s message (no cut reply, no bridge turn): ' + J(JSON.parse(again.sent[1] || '{}').messages));
    assert(again.mids[1] && again.mids[1] !== st.rid && again.streams.length === 2 && again.streams[1].id !== again.streams[0].id && again.cancels.length === 1 && again.stored.indexOf('_partial') < 0,
      'a new reply id and a new attempt id; nothing more cancelled; no _partial stored: ' + J([again.mids, again.streams.map((s) => s.id), again.cancels.length]));
    const t2 = turnOf(again.P, n0);
    liveRules(again.P, t2, 'Try again: ');
    assert(!t2.landing[2].messages.some((x) => x.id === st.rid), 'Try again: the landed conversation holds no message under the cut reply\'s id');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('Stop before any words keeps no reply: a stream that has answered nothing, and one whose only text is blank, leave Stopped. alone (never a blank reply); the next question then goes without the stopped one, which stays on screen (P2)', async () => {
  for (const [label, cfg, reply, lives] of [['nothing yet', { hang: true }, 'Never seen.', 0], ['blank text only', { chunk: 3, hang: 1 }, '\n\n  Then the words.', 1]]) {
    const app = await pageBoot('coach63', { init: 'window.__fpShellStream = ' + J(cfg) + ';' });
    try {
      await ready(app);
      await ev(app, (R) => window.__fetch(R), [ok([text(reply)])]);
      await openChat(app);
      await send(app, 'How was my week?', 'b1');
      await typing(app, lives);
      await app.page.waitForTimeout(120);
      const st = await stopNow(app);
      await app.page.waitForTimeout(200);
      const o = await afterStop(app, st.t0);
      const tag = label + ': ';
      assert(st.a && st.a.ok === true && st.liveText === '', tag + 'coach.stop took with no words written: ' + J(st));
      assert(o.msgs.length === 2 && o.msgs[0].role === 'user' && isNote(o.msgs[1], STOPPED) && !o.msgs.some((x) => x._partial) && o.stored.indexOf('_partial') < 0,
        tag + 'the owner\'s words and Stopped., no reply cut short: ' + J(o.msgs));
      assert(o.cancels.length === 1 && o.cancels[0].gen === st.g0 + 1 && o.streams[0].cancelled && o.streams[0].final && o.open.length === 0, tag + 'one coachCancel, the attempt ended: ' + J([o.cancels, o.streams]));
      const t = turnOf(o.P);
      assert(t.landing && !('liveId' in t.landing[2]) && t.landing[2].messages.length === 2 && t.landing[2].messages[1].chip === 'retry' && o.livesAfter === 0,
        tag + 'the Stop\'s model: two messages, Try again, no liveId; nothing live after: ' + J(t.landing && t.landing[2].messages.map((x) => [x.role, x.chip])));
      // P2 (web 20261201-2): the next question goes on a stream that answers, without the stopped one
      await ev(app, () => { window.__fpShellStream = { chunk: 0 }; });
      await send(app, 'And my sleep?', 'b2');
      await landed(app);
      const o2 = await state(app);
      const body = JSON.parse(o2.calls[1].body);
      assert(o2.calls.length === 2 && J(body.messages) === J([{ role: 'user', content: 'And my sleep?' }]) && o2.msgs.length === 4 && o2.msgs[0].content === 'How was my week?' && isNote(o2.msgs[1], STOPPED) && o2.msgs[2].content === 'And my sleep?',
        tag + 'the next question goes without the stopped one, which stays on screen with its note: ' + J([body.messages, o2.msgs]));
      assert(app.errors.length === 0, tag + 'no page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
});

// chatui-1: a marker line still being written is held back from the chat, so a Stop over it keeps what the chat showed.
serial('Stop while a %% line is still being written keeps what the chat showed: the reply cut short ends before that line (its model entry the last live push), and over a half-written %%type line alone no reply is kept', async () => {
  const HALF = '%%type: Run analysis\nGood session.\n%%metric: PACE | 8:07 | vs 8:15 goal | -8s | good\nMore words.';
  for (const [label, chunk, shown] of [['a half-written metric line', 41, '%%type: Run analysis\nGood session.'], ['a half-written type line', 15, '']]) {
    const app = await pageBoot('coach63', { init: 'window.__fpShellStream = ' + J({ chunk, delay: 30, hang: 1 }) + ';' });
    try {
      await ready(app);
      await ev(app, (R) => window.__fetch(R), [ok([text(HALF)])]);
      await openChat(app);
      await send(app, 'How was my run?', 'h1');
      await typing(app, 1);
      await app.page.waitForTimeout(120);
      const st = await stopNow(app);
      await app.page.waitForTimeout(200);
      const o = await afterStop(app, st.t0);
      const tag = label + ': ';
      assert(st.a && st.a.ok === true && st.liveText === HALF.slice(0, chunk), tag + 'coach.stop took with the words so far ending in the half-written line: ' + J(st));
      const t = turnOf(o.P), lives = t.lives;
      if (!shown) {
        assert(o.msgs.length === 2 && isNote(o.msgs[1], STOPPED) && !o.msgs.some((x) => x._partial) && o.stored.indexOf('_partial') < 0,
          tag + 'nothing was shown, so no reply is kept: the owner\'s words and Stopped.: ' + J(o.msgs));
        assert(lives.every((p) => p[2].body.k === 'md' && p[2].body.blocks.length === 0), tag + 'the chat was sent nothing to draw: ' + J(lives.map((p) => p[2].body)));
      } else {
        const part = o.msgs[1];
        assert(o.msgs.length === 3 && part._partial === 1 && part.content === shown && isNote(o.msgs[2], STOPPED), tag + 'the reply cut short is the words the chat showed, without the half-written line: ' + J(o.msgs));
        assert(JSON.parse(o.stored)[1].content === shown, tag + 'stored so: ' + J(JSON.parse(o.stored)[1]));
        const m = t.landing && t.landing[2], last = lives[lives.length - 1][2];
        assert(m && J(m.messages[1]) === J(last) && J(last).indexOf('%') < 0, tag + 'its model entry is the last live push, with no marker text: ' + firstDiff(J(m && m.messages[1]), J(last)));
      }
      assert(app.errors.length === 0, tag + 'no page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
});

// P5 (web 20261201-4): an open ** is held back from the chat, so a Stop over it keeps what the chat showed.
serial('Stop while a bold phrase is still open keeps what the chat showed: the reply cut short ends before the open ** (its model entry the last live push, no star in it), and over an open bold that opens the reply no reply is kept', async () => {
  for (const [label, full, chunk, shown] of [['an open bold mid-line', 'Keep the plan.\nSquat **225 for five** today.', 25, 'Keep the plan.\nSquat'], ['an open bold that opens the reply', '**Rest** tomorrow.', 4, '']]) {
    const app = await pageBoot('coach63', { init: 'window.__fpShellStream = ' + J({ chunk, delay: 30, hang: 1 }) + ';' });
    try {
      await ready(app);
      await ev(app, (R) => window.__fetch(R), [ok([text(full)])]);
      await openChat(app);
      await send(app, 'What is the plan?', 'o1');
      await typing(app, 1);
      await app.page.waitForTimeout(120);
      const st = await stopNow(app);
      await app.page.waitForTimeout(200);
      const o = await afterStop(app, st.t0);
      const tag = label + ': ';
      assert(st.a && st.a.ok === true && st.liveText === full.slice(0, chunk), tag + 'coach.stop took with the words so far ending in the open bold: ' + J(st));
      const t = turnOf(o.P), lives = t.lives;
      if (!shown) {
        assert(o.msgs.length === 2 && isNote(o.msgs[1], STOPPED) && o.stored.indexOf('_partial') < 0,
          tag + 'nothing was shown, so no reply is kept: the owner\'s words and Stopped.: ' + J(o.msgs));
      } else {
        assert(o.msgs.length === 3 && o.msgs[1]._partial === 1 && o.msgs[1].content === shown && isNote(o.msgs[2], STOPPED) && JSON.parse(o.stored)[1].content === shown,
          tag + 'the reply cut short is the words the chat showed, without the open bold, stored so: ' + J(o.msgs));
        const m = t.landing && t.landing[2], last = lives[lives.length - 1][2];
        assert(m && J(m.messages[1]) === J(last) && J(last).indexOf('*') < 0, tag + 'its model entry is the last live push, with no star in it: ' + firstDiff(J(m && m.messages[1]), J(last)));
      }
      assert(app.errors.length === 0, tag + 'no page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
});

serial('Stop after a tool round (tabs63): the words of both rounds stay as the reply cut short, without pills; the tool rides in the note (Stopped. Changes made before the stop are kept:), which offers no Try again; the change stays applied', async () => {
  const app = await pageBoot('tabs63', { init: 'window.__fpShellStream = [{ chunk: 0 }, { chunk: 40, delay: 150, hang: 4 }];' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text('On it.'), { type: 'tool_use', id: 'tu1', name: 'save_profile', input: { goals: 'Strength' } }], 'tool_use'), ok([text(LONG)])]);
    await openChat(app);
    await send(app, 'remember I train for strength, and how was my week?', 't1');
    await typing(app, 2, 1);
    const st = await stopNow(app);
    await app.page.waitForTimeout(250);
    const o = await afterStop(app, st.t0);
    const part = o.msgs[1], note = o.msgs[2], known = prefixes('On it.\n\n', LONG, 40).map((x) => x.trim());
    assert(st.a && st.a.ok === true && o.msgs.length === 3 && part._partial === 1 && part._tools === null && part.content === st.liveText && known.indexOf(part.content) >= 1,
      'the reply cut short holds the first round\'s words and the second\'s so far, and no tools: ' + J([st.a, o.msgs]));
    assert(o.mids[1] === st.rid && o.ats[1] === st.at, 'under the reserved id, at its first words\' time: ' + J([o.mids, st.rid]));
    assert(isNote(note, { content: 'Stopped. Changes made before the stop are kept:', _local: true, _stopped: false }) && J(note._tools.map((x) => x.name)) === '["save_profile"]',
      'the note carries the tool that ran: ' + J(note));
    assert(JSON.parse(o.profile).goals === 'Strength', 'the change stays applied: ' + o.profile);
    assert(o.cancels.length === 1 && o.cancels[0].id === o.streams[1].id && o.cancels[0].gen === st.g0 + 1 && o.streams[0].final && !o.streams[0].cancelled && o.streams[1].cancelled,
      'one coachCancel, for the second round\'s attempt: ' + J([o.cancels, o.streams]));
    const t = turnOf(o.P), m = t.landing && t.landing[2];
    assert(m && !('liveId' in m) && m.messages.length === 3 && m.messages[1].id === st.rid && m.messages[1].pills.length === 0 && m.messages[2].pills.length === 1
      && m.messages[2].local === true && m.messages[2].chip === null && m.running.length === 0,
      'the Stop\'s model: the reply without pills, the note with the pill and no Try again: ' + J(m && m.messages.map((x) => [x.id, x.pills.length, x.chip])));
    assert(o.livesAfter === 0 && app.errors.length === 0, 'nothing live after the Stop; no page errors: ' + J([o.livesAfter, app.errors]));
  } finally { await app.close(); }
});

serial('a Stop inside the turn\'s first half second is refused (just-sent): no coachCancel, the reply types on and lands whole', async () => {
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = { chunk: 40, delay: 40 };' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)])]);
    await openChat(app);
    const r = await ev(app, async () => {
      const a = await __fpShell.call('coach.send', { text: 'How was my week?', nonce: 'e1' });
      await __hops(3);   // the second tap of a double tap
      const b = await __fpShell.call('coach.stop');
      return { a, b, loading: coachLoading, gen: _coachGen };
    });
    assert(r.a.ok === true && J(r.b) === J({ ok: false, error: 'just-sent' }) && r.loading === true, 'coach.stop inside the first half second answers just-sent, the turn still loading: ' + J(r));
    await landed(app);
    await app.page.waitForTimeout(200);
    const o = await afterStop(app, 0);
    assert(o.cancels.length === 0 && o.streams.length === 1 && o.streams[0].final && !o.streams[0].cancelled, 'no coachCancel, the attempt ran to its end: ' + J([o.cancels, o.streams.map((s) => [s.cancelled, s.final])]));
    assert(o.msgs.length === 2 && o.msgs[1].content === LONG && !o.msgs[1]._partial && !o.msgs.some((x) => x._stopped), 'the reply landed whole, no note: ' + J(o.msgs.map((x) => [x.role, x.content.length, x._partial, x._stopped])));
    const P = o.P, t = turnOf(P);
    liveRules(P, t, '');
    assert(t.lives.length >= 3 && (await ev(app, (g) => _coachGen === g, r.gen)), 'the reply typed on in steps, in the same generation: ' + t.lives.length);
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('Clear chat under a reply that is typing: one coachCancel after the generation moved, the conversation empty, nothing kept or stored, and what the attempt still answers changes nothing; the next turn streams as usual', async () => {
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [{ chunk: 40, delay: 150, hang: 5, late: 2 }, { chunk: 0 }];' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)]), ok([text('Fresh start.')])]);
    await openChat(app);
    await send(app, 'How was my week?', 'c1');
    await typing(app, 3);
    const st = await stopNow(app, 'clear');
    await app.page.waitForTimeout(250);
    const o = await afterStop(app, st.t0);
    assert(st.g1 === st.g0 + 1 && st.n === 0 && st.loading === false && st.turn === null && st.liveText, 'Clear chat moved the generation and emptied the chat under live words: ' + J(st));
    assert(o.cancels.length === 1 && o.cancels[0].id === o.streams[0].id && o.cancels[0].gen === st.g0 + 1, 'one coachCancel, after the generation moved: ' + J([o.cancels, st.g0]));
    assert(J(o.streams[0].after) === J(['live', 'live', 'fail:cancelled']) && o.open.length === 0 && o.livesAfter === 0, 'the attempt ended; its late answers drew nothing: ' + J([o.streams, o.livesAfter]));
    assert(o.msgs.length === 0 && o.stored === null && o.loading === false, 'no message kept or stored: ' + J([o.msgs, o.stored, o.loading]));
    const idle = o.P.filter((p) => p[0] === 'model' && !p[2].loading), last = idle[idle.length - 1][2];
    assert(last.messages.length === 0 && !('liveId' in last) && last.empty, 'the chat\'s model is the empty chat: ' + J([last.messages.length, last.liveId, !!last.empty]));
    // the next turn
    await send(app, 'Starting over: how was my week?', 'c2');
    await landed(app);
    await app.page.waitForTimeout(150);
    const o2 = await afterStop(app, st.t0);
    assert(o2.msgs.length === 2 && o2.msgs[1].content === 'Fresh start.' && o2.streams.length === 2 && o2.streams[1].final && !o2.streams[1].cancelled && o2.cancels.length === 1 && o2.latch === '',
      'the next turn streams and lands: ' + J([o2.msgs, o2.streams, o2.cancels.length, o2.latch]));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// privacy-6: the last live push's JSON (the reply's words) is the page's only copy of it outside the conversation; it
// goes when its turn ends, at Stop and at Clear chat, so a cleared chat leaves none of its words in the page.
serial('the last live push\'s JSON is not kept after its turn: gone once the reply lands, at Stop and at Clear chat (the words with it), and the next turn types as usual', async () => {
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [{ chunk: 40, delay: 150 }, { chunk: 40, delay: 150, hang: 5 }, { chunk: 40, delay: 150, hang: 5 }, { chunk: 40, delay: 20 }];' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)])]);
    await openChat(app);
    const held = () => ev(app, (w) => ({ sent: _fpStream.sent, words: JSON.stringify(_fpStream).indexOf(w) >= 0 }), LONG.slice(0, 30));
    const cases = [];
    // (1) a reply that lands
    await send(app, 'How was my week?', 'k1');
    await typing(app, 2);
    await app.page.waitForFunction(() => coachLoading && !!_fpStream.sent, null, { timeout: 5000 });   // its live push is a frame later
    const mid = await held();
    await landed(app);
    await app.page.waitForTimeout(150);
    cases.push(['landed', await held()]);
    // (2) Stop, (3) Clear chat, each under live words
    for (const [how, k] of [['stop', 1], ['clear', 2]]) {
      await send(app, 'Again: how was my week?', 'k' + (k + 1));
      await typing(app, 3, k);
      await stopNow(app, how);
      await app.page.waitForTimeout(250);
      cases.push([how, await held()]);
    }
    assert(mid.sent && mid.words, 'while the reply types the page holds its last live push (the chat\'s dedupe): ' + J(mid).slice(0, 200));
    assert(cases.every(([, h]) => h.sent === '' && !h.words), 'after the turn none of it is held: ' + J(cases.map(([w, h]) => [w, h.sent.slice(0, 80), h.words])));
    // the next turn still types out
    const n0 = (await stream(app)).lives;
    await send(app, 'Last one: how was my week?', 'k4');
    await landed(app);
    await app.page.waitForTimeout(250);
    const s = await stream(app);
    assert(s.calls === 4 && s.lives - n0 >= 3, 'the next turn streamed and typed out: ' + J([s.calls, s.lives - n0]));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('a reply Stop cut short in the web chat (the native chat off later, or a 62 phone): no chips though its words hold an action, Try again replaces it through fetch, and it is stored as cut short', async () => {
  const at = Date.now() - 60000;
  const msgs = (partial) => J([{ role: 'user', content: 'How was my run?', at }, Object.assign({ role: 'assistant', content: CHIPPED.slice(0, 200), at: at + 1000 }, partial ? { _partial: 1 } : {}),
    { role: 'assistant', content: 'Stopped.', _local: true, _stopped: true, at: at + 2000 }]);
  const chipsOf = (app) => ev(app, () => ({ chips: document.querySelectorAll('#screen .kt-cmb-actions button').length, retry: document.querySelectorAll('#screen .kt-chat-retry button').length,
    cmb: document.querySelectorAll('#screen .kt-cmb').length }));
  let app = await pageBoot('none', { seed: { kt_coach_msgs: msgs(false) } });
  try {
    await ready(app);
    await openChat(app);
    const c = await chipsOf(app);
    assert(c.chips === 1 && c.retry === 1 && c.cmb === 1, 'the control: the same reply not marked cut short offers its chip: ' + J(c));
  } finally { await app.close(); }
  app = await pageBoot('none', { seed: { kt_coach_msgs: msgs(true) } });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text('Fresh answer.')])]);
    await openChat(app);
    const c = await chipsOf(app);
    assert(c.chips === 0 && c.retry === 1 && c.cmb === 1, 'cut short: drawn, with Try again and no chip: ' + J(c));
    const kept = await ev(app, () => { saveCoachHistory(); return JSON.parse(localStorage.getItem('kt_coach_msgs')).map((m) => m._partial || 0); });
    assert(J(kept) === '[0,1,0]', 'saved again as cut short: ' + J(kept));
    await ev(app, () => document.querySelector('#screen .kt-chat-retry button').click());
    await landed(app);
    const o = await ev(app, () => ({ msgs: __msgs(), sent: __sent.map((s) => JSON.parse(s.body).messages) }));
    assert(o.msgs.length === 2 && o.msgs[1].content === 'Fresh answer.' && !o.msgs[1]._partial && o.sent.length === 1 && J(o.sent[0]) === J([{ role: 'user', content: 'How was my run?' }]),
      'Try again: one request, from the owner\'s message alone, and the new reply in the cut one\'s place: ' + J(o));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// ── Timers (D6) ──────────────────────────────────────────────────────────────────────────────────────────────────────
const TOO_LONG = 'Response is taking too long — Anthropic may be busy. If generating a programme, try asking for a shorter one first (e.g. 4 weeks).';
const UNREAD = 'Couldn\'t read response.';
const NO_NET = 'Could not connect. Check your internet connection.';
const LEFT = 'The reply stopped when you left the app.';
const BRIDGE = '(The connection dropped mid-reply. Continue from where you left off, or briefly summarize what you already did.)';
const isErr = (m, content) => isNote(m, { content, _error: true, _local: true, _errKind: null, _stopped: false });
// What a case reads once its turns are over (the key never leaves the page: keyed says whether a request carried it).
const state = (app) => ev(app, (KEY) => ({
  now: Date.now(), loading: coachLoading, gen: _coachGen, msgs: __msgs(), ats: coachMessages.map((m) => m.at || null), cancels: __cancels.slice(),
  sent: __sent.map((s) => ({ url: s.url, body: s.body, keyed: s.headers['x-api-key'] === KEY, at: s.at })),
  calls: __fpShell.of('coachFetch').map((c) => ({ id: c.id, idleMs: c.idleMs, totalMs: c.totalMs, boot: c.boot === _fpBoot, url: c.url, body: c.body })),
  streams: __fpShell.streams.map((s) => ({ id: s.id, fetched: s.fetched, cancelled: s.cancelled, final: s.final,
    answers: s.answers.map((a) => a[0] + (a[1] && a[1].reason ? ':' + a[1].reason + (a[1].code ? ':' + a[1].code : '') : a[1] && a[1].status ? ':' + a[1].status : '')),
    liveLen: s.answers.filter((a) => a[0] === 'live').map((a) => (a[1] && Array.isArray(a[1].texts) ? a[1].texts.join('').length : -1)) })),
  logs: __fpShell.of('log').map((l) => l.level + ' ' + l.text).filter((l) => l.indexOf('stream') >= 0),
  latch: _fpStream.latch, incomplete: _fpStream.incomplete, turn: _fpStream.turn, att: _fpStream.att, P: __pushes(),
}), KEY);
const API = 'https://api.anthropic.com/v1/messages';
// The answers of an attempt the shell ended after n live answers, in Swift's order (FPUI StreamTransport: its fail()
// and an error event's done take the live text back first): the n, its retraction ({texts: []}, liveLen 0), the final;
// with none shown, the final alone.
const ended = (n, fin) => Array(n).fill('live').concat(n ? ['live'] : [], [fin]);
const retracted = (s, n) => !n || (s.liveLen.length === n + 1 && s.liveLen[n] === 0 && s.liveLen.slice(0, n).every((k) => k > 0));
// The live pushes of the turn that starts at push `from`, as places in a list of words: each push's entry found among the
// entries of those words (the reply's stand-in under its id, after message `after`); -1 for one that is none of them.
const livePlaces = async (app, P, from, words, after) => {
  const t = turnOf(P, from);
  const first = t.lives.find((p) => p[2].at);
  const exp = await entriesFor(app, words, t.rid, first ? first[2].at : null, after || 0);
  return { t, exp, where: t.lives.map((p) => exp.indexOf(J(p[2]))) };
};

serial('timers on the clock: a reply that goes silent after its first words is not cut at fetch\'s 180 s; 630 s after the attempt began (totalMs and 30 s) the page cancels it once, takes its live words back and says the reply is taking too long, with no second request and no move of the generation', async () => {
  const app = await pageBoot('coach63', { clock: { time: T0 }, init: 'window.__fpShellStream = { chunk: 40, hang: 2 };' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)])]);
    await openChat(app);
    await app.page.clock.pauseAt(AT);
    const r = await send(app, 'How was my week?', 'k1');
    assert(r.ok === true, 'sent: ' + J(r));
    await app.page.waitForFunction(() => __fpShell.streams.length === 1 && __fpShell.streams[0].answers.length === 2, null, { timeout: 10000 });
    const g0 = await ev(app, () => _coachGen);
    await app.page.clock.runFor(181000);
    const a = await state(app);
    assert(a.now === AT + 181000 && a.loading === true && a.msgs.length === 1 && a.cancels.length === 0 && a.P.filter((p) => p[0] === 'live').length === 1,
      '181 s in, past fetch\'s race: still typing, its first words drawn, nothing cancelled: ' + J([a.now - AT, a.loading, a.msgs, a.cancels]));
    assert(J(a.calls.map((c) => [c.idleMs, c.totalMs, c.boot, c.url])) === J([[180000, 600000, true, API]]), 'coachFetch carried idleMs 180 000, totalMs 600 000, this boot and the Messages URL: ' + J(a.calls));
    await app.page.clock.runFor(448000);
    const b = await state(app);
    assert(b.now === AT + 629000 && b.loading === true && b.msgs.length === 1 && b.cancels.length === 0, '629 s in: still waiting: ' + J([b.now - AT, b.loading, b.msgs, b.cancels]));
    await app.page.clock.runFor(1500);
    await ev(app, () => __hops(6));
    await app.page.clock.runFor(200);
    const c = await state(app);
    assert(c.loading === false && c.msgs.length === 2 && isErr(c.msgs[1], TOO_LONG) && c.ats[1] === AT + 630000, 'at 630 s the turn ended on the too-long copy: ' + J([c.loading, c.msgs, c.ats[1] - AT]));
    assert(c.cancels.length === 1 && c.cancels[0].id === c.streams[0].id && c.cancels[0].gen === g0 && c.gen === g0, 'one coachCancel for the attempt, the generation where it was (no Stop): ' + J([c.cancels, g0, c.gen]));
    assert(c.streams[0].cancelled && c.streams[0].final && J(c.streams[0].answers) === J(['live', 'live', 'fail:cancelled']) && c.sent.length === 1 && c.calls.length === 1,
      'the shell ended it; one request in all: ' + J([c.streams, c.sent.length, c.calls.length]));
    assert(c.latch === '' && c.incomplete === 0 && c.turn === null && c.att === null, 'nothing latched or counted, the turn over: ' + J([c.latch, c.incomplete, c.turn, c.att]));
    const { t, where } = await livePlaces(app, c.P, 0, ['', LONG.slice(0, 80)]);
    assert(J(where) === '[1,0]', 'its first words drawn, then taken back (an empty body under the same id): ' + J([where, t.lives.map((p) => p[2].body)]));
    const m = t.landing[2];
    assert(m.loading === false && !('liveId' in m) && m.messages.length === 2 && m.messages[1].error === true && m.messages[1].chip === 'retry', 'the landing model: the note with Try again, no liveId: ' + J(m.messages.map((x) => [x.error, x.chip])));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('the shell\'s own timers and failures, each on today\'s copy: fail timeout (its total) and fail idle (no bytes for idleMs) say the reply is taking too long, fail network and an unasked fail cancelled say Could not connect, with the live words taken back, no coachCancel, no second request and nothing latched', async () => {
  const ROWS = [['timeout', { fail: { after: 0, reason: 'timeout' } }, 0, TOO_LONG], ['idle', { chunk: 40, delay: 30, fail: { after: 2, reason: 'idle' } }, 2, TOO_LONG],
    ['network after live words', { chunk: 40, delay: 30, fail: { after: 2, reason: 'network' } }, 2, NO_NET], ['cancelled, unasked', { fail: { after: 0, reason: 'cancelled' } }, 0, NO_NET],
    ['a reason the page does not know', { fail: { after: 0, reason: 'melted' } }, 0, NO_NET]];
  for (const [label, cfg, lives, copy] of ROWS) {
    const app = await pageBoot('coach63', { init: 'window.__fpShellStream = ' + J(cfg) + ';' });
    try {
      await ready(app);
      await ev(app, (R) => window.__fetch(R), [ok([text(LONG)])]);
      await openChat(app);
      await send(app, 'How was my week?', 'f1');
      await landed(app);
      await app.page.waitForTimeout(150);
      const o = await state(app), tag = label + ': ';
      assert(o.msgs.length === 2 && isErr(o.msgs[1], copy), tag + 'the turn ended on its copy: ' + J(o.msgs));
      assert(o.cancels.length === 0 && o.sent.length === 1 && o.calls.length === 1 && o.streams[0].final && !o.streams[0].cancelled
        && J(o.streams[0].answers) === J(ended(lives, 'fail:' + cfg.fail.reason)) && retracted(o.streams[0], lives),
        tag + 'no coachCancel, one request, the attempt over: ' + J([o.cancels, o.sent.length, o.streams]));
      assert(o.latch === '' && o.incomplete === 0 && o.logs.length === 0, tag + 'nothing latched, counted or logged: ' + J([o.latch, o.incomplete, o.logs]));
      const { t, where } = await livePlaces(app, o.P, 0, [''].concat(prefixes('', LONG, 40)));
      if (lives) assert(where.length >= 2 && where[where.length - 1] === 0 && where.slice(0, -1).every((k) => k >= 1), tag + 'its words drawn, then taken back: ' + J(where));
      else assert(where.length === 0, tag + 'no live push: ' + J(where));
      assert(t.landing[2].messages[1].chip === 'retry' && !('liveId' in t.landing[2]), tag + 'the note offers Try again: ' + J(t.landing[2].messages.map((x) => x.chip)));
      assert(app.errors.length === 0, tag + 'no page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
});

// ── Refused and latched (D8); a broken channel; incomplete answers ───────────────────────────────────────────────────
serial('refused, for every code (off, url, stale, offline, bad): the attempt goes through fetch with the same bytes (one request), the reply lands under its reserved id, and every later turn of the document takes fetch with no coachFetch and no liveId; one log line says so', async () => {
  for (const code of ['off', 'url', 'stale', 'offline', 'bad']) {
    const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [{ refuse: ' + J(code) + ' }, { chunk: 40 }];' });
    try {
      await ready(app);
      await ev(app, (R) => window.__fetch(R), [ok([text('First.')]), ok([text('Second.')])]);
      await openChat(app);
      await send(app, 'hello', 'r1');
      await landed(app);
      await app.page.waitForTimeout(100);
      const o1 = await state(app), tag = 'refused ' + code + ': ';
      assert(o1.calls.length === 1 && J(o1.streams[0].answers) === J(['fail:refused:' + code]) && o1.streams[0].fetched === false && o1.cancels.length === 0,
        tag + 'one coachFetch, refused before anything was sent, nothing to cancel: ' + J([o1.streams, o1.cancels]));
      assert(o1.sent.length === 1 && o1.sent[0].keyed && o1.sent[0].url === o1.calls[0].url && o1.sent[0].body === o1.calls[0].body, tag + 'the page\'s own fetch sent that request, once, the same bytes: ' + J([o1.sent.length, o1.sent[0] && o1.sent[0].url]));
      assert(o1.msgs.length === 2 && o1.msgs[1].content === 'First.' && !o1.msgs[1]._error && o1.latch === code, tag + 'the reply landed; the document is latched: ' + J([o1.msgs, o1.latch]));
      assert(J(o1.logs) === J(['error fp: stream: off for this document (' + code + '): replies come back whole']), tag + 'one log line: ' + J(o1.logs));
      const t1 = turnOf(o1.P);
      assert(t1.rid && t1.lives.length === 0 && t1.landing[2].messages[1].id === t1.rid && !('liveId' in t1.landing[2]), tag + 'the turn began as a streaming one (liveId), drew nothing live, and landed under that id: ' + J([t1.rid, t1.lives.length]));
      const n0 = o1.P.length;
      await send(app, 'and again', 'r2');
      await landed(app);
      await app.page.waitForTimeout(100);
      const o2 = await state(app), t2 = turnOf(o2.P, n0);
      assert(o2.calls.length === 1 && o2.sent.length === 2 && o2.msgs.length === 4 && o2.msgs[3].content === 'Second.' && o2.cancels.length === 0, tag + 'the next turn: fetch alone: ' + J([o2.calls.length, o2.sent.length, o2.msgs]));
      assert(t2.landing && t2.models.length >= 1 && t2.models.every((p) => !('liveId' in p[2])) && t2.lives.length === 0, tag + 'and no liveId in its models: ' + J(t2.models.map((p) => p[2].liveId)));
      assert(app.errors.length === 0, tag + 'no page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
});

serial('a refusal at a turn\'s second round (the policy went off mid-turn): the later rounds go through fetch, the live row follows with each earlier round\'s words, and a Stop keeps them all as the reply cut short, with nothing to cancel', async () => {
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [{ chunk: 0 }, { refuse: "off" }];' });
  try {
    await ready(app);
    const tool = (id, input) => ({ type: 'tool_use', id, name: 'save_profile', input });
    await ev(app, (R) => window.__fetch(R), [ok([text('On it.'), tool('tu1', { goals: 'Strength' })], 'tool_use'), ok([text('Half way.'), tool('tu2', { likes: 'squats' })], 'tool_use'),
      Object.assign({ hold: true }, ok([text(LONG)]))]);
    await openChat(app);
    await send(app, 'remember I train for strength and like squats, and how was my week?', 'm1');
    await app.page.waitForFunction(() => window.__sent.length === 3 && Date.now() - _coachTurnAt >= 560, null, { timeout: 15000 });
    await app.page.waitForTimeout(150);   // the row's push, a frame after the third round began
    const mid = await state(app);
    assert(mid.calls.length === 2 && J(mid.streams[1].answers) === J(['fail:refused:off']) && mid.latch === 'off' && mid.sent.length === 3 && mid.loading,
      'round one streamed, round two was refused and went through fetch, round three is out through fetch: ' + J([mid.streams, mid.latch, mid.sent.length]));
    const r = await livePlaces(app, mid.P.concat([['model', 1e9, { loading: false, messages: [] }]]), 0, ['On it.', 'On it.\n\nHalf way.'], 0);
    assert(J(r.where) === '[0,1]', 'the live row: the first round\'s words, then the second\'s under them once the third began: ' + J([r.where, r.t.lives.map((p) => p[2].body)]));
    const st = await stopNow(app);
    await ev(app, async () => { __release(); await __w(200); });   // the Stopped round's request answers into nothing
    const o = await afterStop(app, st.t0);
    assert(st.a.ok === true && o.msgs.length === 3 && o.msgs[1]._partial === 1 && o.msgs[1].content === 'On it.\n\nHalf way.' && o.mids[1] === st.rid,
      'Stop kept both rounds\' words as the reply cut short, under the reserved id: ' + J(o.msgs));
    assert(isNote(o.msgs[2], { content: 'Stopped. Changes made before the stop are kept:', _local: true }) && o.msgs[2]._tools.length === 2 && o.cancels.length === 0,
      'the note carries both tools; no attempt was open, so nothing was cancelled: ' + J([o.msgs[2], o.cancels]));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('a refused attempt\'s own fetch runs under today\'s race: with no answer it is cut at 180 s on the too-long copy (the stream\'s 630 s is not its bound), and nothing is cancelled', async () => {
  const app = await pageBoot('coach63', { clock: { time: T0 }, init: 'window.__fpShellStream = { refuse: "off" };' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [{ never: true }]);
    await openChat(app);
    await app.page.clock.pauseAt(AT);
    await send(app, 'How was my week?', 'k2');
    await app.page.waitForFunction(() => window.__sent.length === 1, null, { timeout: 10000 });
    await app.page.clock.runFor(179000);
    const a = await state(app);
    assert(a.loading === true && a.msgs.length === 1 && a.latch === 'off', '179 s in: the refused attempt\'s fetch is still out: ' + J([a.loading, a.msgs, a.latch]));
    await app.page.clock.runFor(1500);
    const b = await state(app);
    assert(b.loading === false && b.msgs.length === 2 && isErr(b.msgs[1], TOO_LONG) && b.ats[1] === AT + 180000 && b.cancels.length === 0 && b.sent.length === 1,
      'cut at 180 s, as fetch always was: ' + J([b.loading, b.msgs, b.ats[1] - AT, b.cancels, b.sent.length]));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// A channel that breaks before any live answer is a refusal (bad): the page asks the shell to end the attempt, sends the
// request itself and latches. `after`: run in the page once it is up.
const BROKEN = [
  ['cb(null, err), as Capacitor rejects a call', { reject: { after: 0, message: 'no host' } }, null, 0],
  ['the plugin rejecting the call (UNAVAILABLE)', {}, () => { __fpShell.refuse.coachFetch = 'UNAVAILABLE: no bridge'; }, 0],
  ['coachFetch throwing', {}, () => { window.__fpShellThrow = ['coachFetch']; }, 0],
  ['coachFetch returning no callback id', {}, () => { Capacitor.Plugins.TrovoShell.coachFetch = function () { window.__nulls = (window.__nulls || 0) + 1; return null; }; }, 0],
  ['an answer that is no object', { bad: { after: 0 } }, null, 1],
  ['an answer of a kind the page does not know', { bad: { after: 0, answer: { t: 'weird' } } }, null, 1],
  ['an answer under another attempt\'s id', { bad: { after: 0, answer: { t: 'done', id: 'a999.other', status: 200, headers: {}, body: '{}' } } }, null, 1],
  ['a live answer without texts', { bad: { after: 0, answer: { t: 'live', seq: 1 } } }, null, 1],
];
serial('a channel that breaks before any live answer is refused bad: ' + BROKEN.map((b) => b[0]).join('; ') + ': each time the page asks the shell to end the attempt (one coachCancel), sends the request itself, lands the reply and latches', async () => {
  for (const [label, cfg, after, mockSent] of BROKEN) {
    const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [' + J(cfg) + ', { chunk: 40 }];' });
    try {
      await ready(app);
      await ev(app, (R) => window.__fetch(R), [ok([text('First.')])]);
      await openChat(app);
      if (after) await ev(app, after);
      await send(app, 'hello', 'x1');
      await landed(app);
      await app.page.waitForTimeout(100);
      const o = await state(app), tag = label + ': ';
      assert(o.msgs.length === 2 && o.msgs[1].content === 'First.' && !o.msgs[1]._error && o.latch === 'bad', tag + 'the reply landed through fetch; latched bad: ' + J([o.msgs, o.latch]));
      // the mock's own forward of the request (a malformed answer comes after it) and the page's fetch
      assert(o.sent.length === mockSent + 1 && o.sent.every((s) => s.keyed), tag + 'the page sent the request itself, once: ' + J([o.sent.length, mockSent]));
      assert(o.cancels.length === 1 && o.cancels[0].gen === o.gen, tag + 'one coachCancel for the attempt (nothing of it may run on): ' + J(o.cancels));
      assert(o.incomplete === 0 && o.logs.filter((l) => /off for this document \(bad\)/.test(l)).length === 1, tag + 'no incomplete counted; the latch logged once: ' + J([o.incomplete, o.logs]));
      await send(app, 'and again', 'x2');
      await landed(app);
      const o2 = await state(app);
      assert(o2.msgs.length === 4 && o2.msgs[3].content === 'First.' && o2.sent.length === mockSent + 2 && o2.cancels.length === 1 && o2.streams.length <= 1,
        tag + 'the next turn takes fetch: ' + J([o2.msgs.length, o2.sent.length, o2.streams.length]));
      assert(app.errors.length === 0, tag + 'no page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
});

// After a live answer the same breaks are an incomplete answer: no resend.
const BROKEN_LIVE = [
  ['cb(null, err)', { chunk: 40, delay: 30, reject: { after: 2, message: 'gone' } }, 1],
  ['an answer that is no object', { chunk: 40, delay: 30, bad: { after: 2 } }, 1],
  ['a refusal', { chunk: 40, delay: 30, fail: { after: 2, reason: 'refused', code: 'off' } }, 0],
  ['fail incomplete (the stream broke off)', { chunk: 40, delay: 30, cut: 2 }, 0],
];
serial('after a live answer a break is an incomplete answer (' + BROKEN_LIVE.map((b) => b[0]).join('; ') + '): the live words taken back, "Couldn\'t read response." with Try again, no second request, one counted and nothing latched; the next turn still streams', async () => {
  for (const [label, cfg, cancels] of BROKEN_LIVE) {
    const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [' + J(cfg) + ', { chunk: 40 }];' });
    try {
      await ready(app);
      await ev(app, (R) => window.__fetch(R), [ok([text(LONG)]), ok([text('Second.')])]);
      await openChat(app);
      await send(app, 'How was my week?', 'i1');
      await landed(app);
      await app.page.waitForTimeout(150);
      const o = await state(app), tag = label + ': ';
      assert(o.msgs.length === 2 && isErr(o.msgs[1], UNREAD) && o.sent.length === 1 && o.calls.length === 1, tag + 'the copy, and no second request: ' + J([o.msgs, o.sent.length, o.calls.length]));
      assert(o.incomplete === 1 && o.latch === '' && o.cancels.length === cancels, tag + 'one incomplete answer counted, nothing latched: ' + J([o.incomplete, o.latch, o.cancels]));
      assert(o.logs.filter((l) => l === 'error fp: stream: an incomplete answer (1 this document)').length === 1, tag + 'logged once: ' + J(o.logs));
      const { t, where } = await livePlaces(app, o.P, 0, [''].concat(prefixes('', LONG, 40)));
      assert(where.length >= 2 && where[where.length - 1] === 0 && where.slice(0, -1).every((k) => k >= 1), tag + 'its words drawn, then taken back: ' + J(where));
      assert(t.landing[2].messages[1].chip === 'retry', tag + 'the note offers Try again');
      const n0 = o.P.length;
      await send(app, 'and again', 'i2');
      await landed(app);
      await app.page.waitForTimeout(100);
      const o2 = await state(app);
      assert(o2.calls.length === 2 && o2.streams[1].final && o2.msgs.length === 4 && o2.msgs[3].content === 'Second.' && o2.latch === '', tag + 'the next turn streams: ' + J([o2.calls.length, o2.msgs, o2.latch]));
      liveRules(o2.P, turnOf(o2.P, n0), tag + 'the next turn: ');
      assert(app.errors.length === 0, tag + 'no page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
});

serial('two incomplete answers in a document latch it, and a streamed 200 whose body is no JSON counts as one: after a stream that broke off and a reply that could not be read, the third turn takes fetch with no coachFetch', async () => {
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [{ chunk: 40, delay: 30, cut: 2 }, { chunk: 40, delay: 30, body: "<html>not the reply</html>" }, { chunk: 40 }];' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)]), ok([text(LONG)]), ok([text('Third time.')])]);
    await openChat(app);
    await send(app, 'one', 'j1');
    await landed(app);
    const o1 = await state(app);
    assert(isErr(o1.msgs[1], UNREAD) && o1.incomplete === 1 && o1.latch === '', 'the first: a stream that broke off, counted: ' + J([o1.msgs, o1.incomplete, o1.latch]));
    const n1 = o1.P.length;
    await send(app, 'two', 'j2');
    await landed(app);
    await app.page.waitForTimeout(150);
    const o2 = await state(app);
    assert(o2.calls.length === 2 && J(o2.streams[1].answers.slice(-1)) === J(['done:200']) && o2.msgs.length === 4 && isErr(o2.msgs[3], UNREAD),
      'the second: a done 200 whose body is no JSON reads as could-not-read: ' + J([o2.streams[1].answers, o2.msgs.slice(2)]));
    assert(o2.incomplete === 2 && o2.latch === 'incomplete' && o2.cancels.length === 0, 'counted as the second incomplete answer, which latches the document: ' + J([o2.incomplete, o2.latch]));
    assert(J(o2.logs) === J(['error fp: stream: an incomplete answer (1 this document)', 'error fp: stream: an incomplete answer (2 this document)', 'error fp: stream: off for this document (incomplete): replies come back whole']),
      'the log says each: ' + J(o2.logs));
    const { where } = await livePlaces(app, o2.P, n1, [''].concat(prefixes('', LONG, 40)), 2);
    assert(where.length >= 2 && where[where.length - 1] === 0 && where.slice(0, -1).every((k) => k >= 1), 'its live words were taken back: ' + J(where));
    await send(app, 'three', 'j3');
    await landed(app);
    const o3 = await state(app);
    assert(o3.calls.length === 2 && o3.sent.length === 3 && o3.msgs.length === 6 && o3.msgs[5].content === 'Third time.' && !o3.msgs[5]._error, 'the third turn takes fetch and lands: ' + J([o3.calls.length, o3.sent.length, o3.msgs.slice(4)]));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// ── After Stop or Clear chat (F-C, F-D); a reply that ends in the background (F-B) ───────────────────────────────────
// F-C: a tool turn's first round streams (its answer held back 650 ms, so the turn is past its first half second); its
// second round's coachFetch is answered one task after the owner's tap, which lands in the task between (__race). Until
// web 20261124-2 the page then sent that round's request itself, with the key, for a turn the owner had ended, and
// latched the document off the stream (review P-R1).
const TOOL1 = ok([text('On it.'), { type: 'tool_use', id: 'tu1', name: 'save_profile', input: { goals: 'Strength' } }], 'tool_use');
const RACE = [
  // [label, the tap, the answer that comes one task after it, setup's turn]
  ['Stop, then a refusal (off)', 'stop', { t: 'fail', reason: 'refused', code: 'off' }, false],
  ['Stop, then a malformed answer', 'stop', 'not an answer', false],
  ['Stop, then cb(null, err)', 'stop', { err: 'gone' }, false],
  ['Clear chat, then a refusal (stale)', 'clear', { t: 'fail', reason: 'refused', code: 'stale' }, false],
  ['setup\'s turn: Stop, then a refusal (off)', 'stop', { t: 'fail', reason: 'refused', code: 'off' }, true],
];
serial('an answer that comes after Stop or Clear chat ended its attempt is a cancel (' + RACE.map((r) => r[0]).join('; ') + '), at a tool turn\'s second round: no request through fetch after the tap, one coachCancel, nothing latched, counted or logged; the turn ends as the tap left it, and the next turn streams', async () => {
  for (const [label, how, answer, setup] of RACE) {
    const app = await pageBoot('coach63', { init: 'window.__fpShellStream = { chunk: 0, first: 650 };' });
    try {
      await ready(app);
      await ev(app, (R) => window.__fetch(R), [TOOL1, ok([text('Next turn.')])]);
      await openChat(app);
      await ev(app, (a) => window.__race(2, a.how, a.answer), { how, answer });
      if (setup) await ev(app, () => { startRoutineIntake(); });
      else await send(app, 'remember I train for strength, and how was my week?', 'z1');
      await app.page.waitForFunction(() => window.__raced && window.__raced.answered, null, { timeout: 15000 });
      await app.page.waitForTimeout(300);   // whatever the late answer set off
      const r = await ev(app, async () => { const x = Object.assign({}, window.__raced); x.stop = await x.stopP; delete x.stopP; x.on = _fpStreamOn(); return x; });
      const o = await state(app), tag = label + ': ';
      assert(r.loading0 === true && r.sinceTurn >= 500 && r.gen1 === r.gen0 + 1 && r.loading1 === false && r.stop && r.stop.ok === true,
        tag + 'the tap was taken in the task after the second round\'s call, before its answer: ' + J(r));
      assert(o.sent.length === 1 && r.sent0 === 1 && o.streams.length === 1 && o.calls.length === 1, tag + 'one request in all, the first round\'s: none through fetch after the tap: ' + J([o.sent.length, r.sent0, o.calls.length]));
      assert(o.cancels.length === 1 && o.cancels[0].id === r.id && o.cancels[0].gen === r.gen1, tag + 'one coachCancel, the tap\'s, for the second round\'s attempt: ' + J([o.cancels, r.id]));
      assert(o.latch === '' && o.incomplete === 0 && r.on === true && o.logs.length === 0, tag + 'nothing latched, counted or logged; typing still on: ' + J([o.latch, o.incomplete, r.on, o.logs]));
      assert(o.loading === false && o.turn === null && o.att === null, tag + 'the turn is over: ' + J([o.loading, o.turn, o.att]));
      if (how === 'clear') assert(o.msgs.length === 0, tag + 'Clear chat left the chat empty: ' + J(o.msgs));
      else {
        assert(o.msgs.length === 3 && o.msgs[0].role === 'user' && o.msgs[1]._partial === 1 && o.msgs[1].content === 'On it.'
          && isNote(o.msgs[2], { content: 'Stopped. Changes made before the stop are kept:', _local: true }) && J(o.msgs[2]._tools.map((t) => t.name)) === '["save_profile"]',
        tag + 'Stop left the first round\'s words as the reply cut short and the note with its tool: ' + J(o.msgs));
      }
      // the next turn streams
      if (setup) await ev(app, () => { if (intakeMode) _setIntakeMode(false); });
      const n0 = o.P.length;
      await send(app, 'and now?', 'z2');
      await landed(app);
      await app.page.waitForTimeout(150);
      const o2 = await state(app);
      assert(o2.calls.length === 2 && o2.streams.length === 2 && o2.streams[1].final && o2.streams[1].answers.slice(-1)[0] === 'done:200' && o2.sent.length === 2
        && o2.msgs[o2.msgs.length - 1].content === 'Next turn.' && o2.latch === '', tag + 'the next turn streams and lands: ' + J([o2.calls.length, o2.streams, o2.sent.length, o2.msgs.slice(-1)]));
      liveRules(o2.P, turnOf(o2.P, n0), tag + 'the next turn: ');
      assert(app.errors.length === 0, tag + 'no page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
});

// F-D: the shell's final answer for an attempt the owner ended can be a break, not cancelled (the stream broke as the
// cancel crossed it). Until web 20261124-2 each counted toward the latch, so two Stops turned typing off (review P-R2).
serial('Stops the shell answers with a break count for nothing: two Stops and a Clear chat under typing replies, each attempt then ending incomplete, leave the count at 0 and nothing latched or logged; the fourth turn streams and About says On', async () => {
  const BREAK = { chunk: 40, delay: 150, hang: 3, onCancel: 'incomplete' };
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = ' + J([BREAK, BREAK, BREAK, { chunk: 40 }]) + ';' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)]), ok([text(LONG)]), ok([text(LONG)]), ok([text('Fourth.')])]);
    await openChat(app);
    for (const [k, how] of [[0, 'stop'], [1, 'stop'], [2, 'clear']]) {
      await send(app, 'Question ' + (k + 1), 'g' + k);
      await typing(app, 2, k);
      const st = await stopNow(app, how);
      await app.page.waitForTimeout(250);
      const o = await state(app), tag = how + ' ' + (k + 1) + ': ';
      assert(st.g1 === st.g0 + 1 && (how === 'clear' || (st.a && st.a.ok === true)), tag + 'taken: ' + J(st));
      assert(o.streams[k].cancelled && o.streams[k].final && o.streams[k].answers.slice(-1)[0] === 'fail:incomplete', tag + 'the shell ended the attempt incomplete: ' + J(o.streams[k]));
      assert(o.incomplete === 0 && o.latch === '' && o.logs.length === 0 && o.cancels.length === k + 1, tag + 'nothing counted, latched or logged: ' + J([o.incomplete, o.latch, o.logs, o.cancels.length]));
      assert(o.sent.length === k + 1 && o.calls.length === k + 1, tag + 'one request a turn, none sent again: ' + J([o.sent.length, o.calls.length]));
    }
    const n0 = (await state(app)).P.length;
    await send(app, 'Question 4', 'g3');
    await landed(app);
    await app.page.waitForTimeout(150);
    const o = await state(app);
    assert(o.calls.length === 4 && o.streams[3].final && o.streams[3].answers.slice(-1)[0] === 'done:200' && o.msgs[o.msgs.length - 1].content === 'Fourth.' && o.incomplete === 0 && o.latch === '',
      'the fourth turn streams and lands: ' + J([o.calls.length, o.streams[3], o.msgs.slice(-1), o.incomplete, o.latch]));
    liveRules(o.P, turnOf(o.P, n0), 'the fourth turn: ');
    const about = await ev(app, () => __about());
    assert(about.row === 'Typing replies On · replies type out as the coach writes them ON', 'About says On: ' + J(about));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// F-B: the shell's background task ran out (the owner left the app during the reply): a final {t:'fail',
// reason:'background'}, whether or not a response had begun. From web 20261201-1 the words shown stay as the reply cut
// short, as Stop keeps them, under their own note; never counted.
serial('a reply that ends in the background keeps the words it showed (F-B, web 20261201-1): mid-words they stay as the reply cut short (_partial, the reserved id, its first words\' time, drawn as its last live push, nothing empty pushed after the shell\'s retraction) under "The reply stopped when you left the app." with Try again, which replaces both and asks again from the owner\'s message; before any response the note alone; one request each, nothing cancelled, counted or latched, one log line each; three in a document leave typing on: the fourth turn streams and About says On', async () => {
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [{ chunk: 40, delay: 30, background: 2 }, { chunk: 40 }, { background: true, first: 200 }, { chunk: 40, delay: 30, background: 3 }, { chunk: 40 }];' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)]), ok([text('Again.')]), ok([text(LONG)]), ok([text(LONG)]), ok([text('Fourth.')])]);
    await openChat(app);
    const MID = 'info fp: stream: a reply ended in the background after live words (not counted)', EARLY = 'info fp: stream: a reply ended in the background (not counted)';
    const turn = async (words, nonce) => { await send(app, words, nonce); await landed(app); await app.page.waitForTimeout(150); return state(app); };
    // (1) mid-words
    const o1 = await turn('one', 'bg1'), part = o1.msgs[1];
    assert(J(o1.streams[0].answers) === J(ended(2, 'fail:background')) && retracted(o1.streams[0], 2) && !o1.streams[0].cancelled, 'the shell: two live answers, its retraction, then the background end: ' + J(o1.streams[0]));
    assert(o1.msgs.length === 3 && part._partial === 1 && part.content === LONG.slice(0, 80).trim() && !part._local && !part._error && part._tools === null && isErr(o1.msgs[2], LEFT), 'mid-words: the reply cut short, then the note: ' + J(o1.msgs));
    assert(o1.sent.length === 1 && o1.calls.length === 1 && o1.cancels.length === 0 && o1.incomplete === 0 && o1.latch === '' && J(o1.logs) === J([MID]), 'one request, nothing cancelled, counted or latched, one log line: ' + J([o1.sent.length, o1.cancels, o1.incomplete, o1.latch, o1.logs]));
    const r1 = await livePlaces(app, o1.P, 0, [''].concat(prefixes('', LONG, 40))), last1 = r1.t.lives[r1.t.lives.length - 1][2], m1 = r1.t.landing[2];
    assert(r1.where.length >= 1 && r1.where.every((k, i, a) => k >= 1 && k <= 2 && (i === 0 || k > a[i - 1])) && r1.where[r1.where.length - 1] === 2, 'the words grew and no empty body was pushed: ' + J(r1.where));
    assert(m1.messages[1].id === r1.t.rid && J(m1.messages[1]) === J(last1) && o1.ats[1] === r1.t.lives[0][2].at && m1.messages[1].chip === null && m1.messages[2].chip === 'retry', 'drawn as its last live push, Try again on the note: ' + firstDiff(J(m1.messages[1]), J(last1)));
    const stored = JSON.parse(await ev(app, () => localStorage.getItem('kt_coach_msgs')));
    assert(J(Object.keys(stored[1]).sort()) === J(['_partial', 'at', 'content', 'role']), 'stored as cut short: ' + J(stored[1]));
    // (1b) Try again replaces both and asks again from the owner's message
    await ev(app, () => __fpShell.call('coach.retry'));
    await landed(app); await app.page.waitForTimeout(150);
    const o1b = await state(app);
    assert(o1b.msgs.length === 2 && o1b.msgs[1].content === 'Again.' && o1b.sent.length === 2 && J(B(o1b.sent[1]).messages) === J([{ role: 'user', content: 'one' }]), 'Try again: ' + J([o1b.msgs, B(o1b.sent[1]).messages]));
    // (2) before any response: the note alone
    const o2 = await turn('two', 'bg2'), t2 = turnOf(o2.P, o1b.P.length);
    assert(o2.msgs.length === 4 && isErr(o2.msgs[3], LEFT) && J(o2.streams[2].answers) === J(['fail:background']) && J(o2.logs) === J([MID, EARLY]), 'before any response: the note alone: ' + J([o2.msgs.slice(2), o2.logs]));
    assert(o2.streams[2].fetched && o2.sent.length === 3 && o2.calls.length === 3 && t2.i1 >= 0 && t2.lives.length === 0, 'before any response: the request out once, nothing drawn live: ' + J([o2.streams[2], o2.sent.length, o2.calls.length, t2.i1, t2.lives.length]));
    // (3) mid-words again
    const n0 = o2.P.length, o3 = await turn('three', 'bg3');
    assert(o3.msgs.length === 7 && o3.msgs[5]._partial === 1 && o3.msgs[5].content === LONG.slice(0, 120).trim() && isErr(o3.msgs[6], LEFT) && J(o3.logs) === J([MID, EARLY, MID]) && o3.incomplete === 0 && o3.latch === '', 'the third: ' + J(o3.msgs.slice(4)));
    assert(o3.sent.length === 4 && o3.calls.length === 4, 'the third: one request: ' + J([o3.sent.length, o3.calls.length]));
    const r3 = await livePlaces(app, o3.P, n0, [''].concat(prefixes('', LONG, 40)), 4);
    assert(r3.where.every((k, i, a) => k >= 1 && k <= 3 && (i === 0 || k > a[i - 1])) && r3.where[r3.where.length - 1] === 3, 'the third: no empty body pushed: ' + J(r3.where));
    // (4) typing is still on
    const n4 = o3.P.length, o4 = await turn('four', 'bg4');
    assert(o4.msgs.length === 9 && o4.msgs[8].content === 'Fourth.' && o4.streams[4].answers.slice(-1)[0] === 'done:200' && o4.cancels.length === 0, 'the fourth turn streams and lands: ' + J(o4.msgs.slice(7)));
    assert(o4.sent.length === 5 && o4.calls.length === 5, 'the fourth: one request: ' + J([o4.sent.length, o4.calls.length]));
    liveRules(o4.P, turnOf(o4.P, n4), 'the fourth turn: ');
    const about = await ev(app, () => __about());
    assert(about.row === 'Typing replies On · replies type out as the coach writes them ON' && about.ctl && about.ctl.plain, 'About says On: ' + J(about));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// After a tool round (the save_profile of TOOL1) the reply keeps both rounds' words and its pill, not cut short (the
// tools ran: Try again must not run them twice), so Try again carries on from it with the bridge turn; a tool round
// with no words reads the placeholder for leaving the app.
serial('a reply that ends in the background after a tool round keeps both rounds\' words with the pill, not cut short, under "The reply stopped when you left the app."; Try again carries on from it (the bridge turn), the tool never run twice; with no words the reply reads "I made these changes before you left the app:"', async () => {
  const TOOL_ONLY = ok([{ type: 'tool_use', id: 'tu2', name: 'save_profile', input: { goals: 'Speed' } }], 'tool_use');
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [{ chunk: 0 }, { chunk: 40, delay: 30, background: 2 }, { chunk: 0 }, { chunk: 0 }, { background: true, first: 200 }];' });
  try {
    await ready(app);
    await ev(app, () => { window.__tools = []; const f = executeCoachTool; window.executeCoachTool = function (n) { __tools.push(n); return f.apply(this, arguments); }; });
    await ev(app, (R) => window.__fetch(R), [TOOL1, ok([text(LONG)]), ok([text('Carried on.')]), TOOL_ONLY, ok([text(LONG)])]);
    await openChat(app);
    const turn = async (fn) => { await fn(); await landed(app); await app.page.waitForTimeout(150); return [await state(app), await ev(app, () => __tools.slice())]; };
    // (1) a tool round, then the next round's words, then the background end
    const Q = 'remember I train for strength, and how was my week?';
    const [o, tools] = await turn(() => send(app, Q, 'tb1'));
    const kept = 'On it.\n\n' + LONG.slice(0, 80).trim();
    assert(o.msgs.length === 3 && o.msgs[1].content === kept && o.msgs[1]._partial === null && !o.msgs[1]._local && J(o.msgs[1]._tools.map((t) => t.name)) === '["save_profile"]' && isErr(o.msgs[2], LEFT) && J(tools) === '["save_profile"]', 'both rounds\' words, the pill, the note: ' + J([o.msgs, tools]));
    const t = turnOf(o.P);
    assert(t.landing[2].messages[1].id === t.rid && t.landing[2].messages[1].pills.length === 1 && t.landing[2].messages[2].chip === 'retry', 'the reply under the reserved id with its pill, Try again on the note: ' + J(t.landing[2].messages.map((x) => [x.id, x.pills.length, x.chip])));
    // (2) Try again: the reply stays, the coach carries on from it, no tool runs again
    const [o2, tools2] = await turn(() => ev(app, () => __fpShell.call('coach.retry')));
    assert(o2.msgs.length === 3 && o2.msgs[1].content === kept && o2.msgs[2].content === 'Carried on.' && J(B(o2.sent[2]).messages) === J([{ role: 'user', content: Q }, { role: 'assistant', content: kept }, { role: 'user', content: BRIDGE }]) && J(tools2) === '["save_profile"]', 'Try again: ' + J([o2.msgs, B(o2.sent[2]).messages, tools2]));
    // (3) a tool round with no words, then the background end before any response
    const [o3, tools3] = await turn(() => send(app, 'and I train for speed too', 'tb2'));
    assert(o3.msgs.length === 6 && o3.msgs[4].content === 'I made these changes before you left the app:' && o3.msgs[4]._partial === null && J(o3.msgs[4]._tools.map((x) => x.name)) === '["save_profile"]' && isErr(o3.msgs[5], LEFT) && tools3.length === 2, 'no words: the placeholder with the pill, then the note: ' + J([o3.msgs.slice(3), tools3]));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// The hold (web 20261201-1): Swift takes the live words back ({texts: []}) one task before its final, so a live answer
// that empties a row with words waits FP_LIVE_HOLD (100 ms) for that final; a D3 retraction (no final after it) is
// applied once the hold runs out. Each row on Playwright's clock, its shell scripted: [ms after the send, texts or a
// fail reason].
serial('the hold, on Playwright\'s clock: a live answer that empties a row with words is applied 100 ms late or at the final if that comes first; a background end inside the hold keeps the words with nothing empty pushed, a network end takes them back at once; a D3 retraction with no final for 100 ms empties the row at 100 ms and a later background end keeps nothing; new words inside the hold stay; blank words and a half-written %% line are not kept', async () => {
  const ROWS = [   // [label, steps [ms, texts | fail reason], live text seen at ms, the replies after the owner's, live pushes: false none empty, true the last one empty, null either]
    ['a background end 50 ms after the retraction', [[100, ['Hello there']], [200, []], [250, 'background']], { 299: null }, ['Hello there', LEFT], false],
    ['a D3 retraction, then a background end 200 ms after it', [[100, ['Hello there']], [200, []], [400, 'background']], { 299: 'Hello there', 300: '' }, [LEFT], true],
    ['a network end 50 ms after the retraction', [[100, ['Hello there']], [200, []], [250, 'network']], { 299: null }, [NO_NET], true],
    ['new words inside the hold', [[100, ['Hello']], [200, []], [250, ['Hello there']], [400, 'background']], { 350: 'Hello there' }, ['Hello there', LEFT], false],
    ['blank words, then a background end', [[100, [' \n ']], [200, []], [250, 'background']], { 299: null }, [LEFT], null],
    ['a half-written %% line, then a background end', [[100, ['Good session.\n%%metric: PA']], [200, []], [250, 'background']], { 299: null }, ['Good session.', LEFT], false],
  ];
  const bad = [];   // every row that breaks, so a failing run names each one
  for (const [label, steps, seen, want, endsEmpty] of ROWS) {
    const app = await pageBoot('coach63', { clock: { time: T0 } });
    try {
      await ready(app);
      await ev(app, (R) => window.__fetch(R), [ok([text('unused')])]);
      await openChat(app);
      await app.page.clock.pauseAt(AT);
      await ev(app, (S) => {
        Capacitor.Plugins.TrovoShell.coachFetch = function (a, cb) { let seq = 0; S.forEach(([ms, x]) => setTimeout(() => cb(Array.isArray(x) ? { t: 'live', id: a.id, seq: ++seq, texts: x } : { t: 'fail', id: a.id, reason: x }), ms)); return 'cb-hold'; };
      }, steps);
      const r = await send(app, 'hi', 'h1');
      const got = {};
      let now = 0;
      for (const ms of Object.keys(seen).map(Number).sort((x, y) => x - y)) {
        await app.page.clock.runFor(ms - now); now = ms;
        await ev(app, () => __hops(4));
        got[ms] = await ev(app, () => (_fpStream.turn ? _fpLiveText(_fpStream.turn) : null));
      }
      await app.page.clock.runFor(1000 - now);
      await ev(app, () => __hops(6));
      const o = await state(app);
      const replies = o.msgs.slice(1).map((m) => m.content), lives = o.P.filter((p) => p[0] === 'live').map((p) => p[2]);
      const ok1 = r.ok === true && J(got) === J(seen) && J(replies) === J(want) && (want.length !== 2 || o.msgs[1]._partial === 1)
        && (endsEmpty === false ? !lives.some(nothingToDraw) : endsEmpty === true ? lives.length >= 1 && nothingToDraw(lives[lives.length - 1]) : true) && app.errors.length === 0;
      if (!ok1) bad.push(label + ': ' + J({ sent: r, seen: got, replies, partial: o.msgs[1] ? o.msgs[1]._partial : null, lives: lives.map((e) => (nothingToDraw(e) ? 'empty' : 'words')), errors: app.errors }));
    } finally { await app.close(); }
  }
  assert(bad.length === 0, bad.join('\n    ') + '\n    (' + bad.length + ' of ' + ROWS.length + ' rows)');
});

// A Stop inside the hold keeps nothing of the words the shell took back (as before the hold): live words at 600 ms,
// their retraction at 700 ms, Stop at 720 ms (a Stop in a turn's first 500 ms is refused).
serial('a Stop inside the hold, on Playwright\'s clock: the words the shell took back are not kept; the owner\'s message, then "Stopped.", nothing cut short stored', async () => {
  const app = await pageBoot('coach63', { clock: { time: T0 } });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text('unused')])]);
    await openChat(app);
    await app.page.clock.pauseAt(AT);
    await ev(app, () => {
      Capacitor.Plugins.TrovoShell.coachFetch = function (a, cb) { setTimeout(() => cb({ t: 'live', id: a.id, seq: 1, texts: ['Hello there'] }), 600); setTimeout(() => cb({ t: 'live', id: a.id, seq: 2, texts: [] }), 700); return 'cb-hold-stop'; };
    });
    const r = await send(app, 'hi', 'hs1');
    await app.page.clock.runFor(650); await ev(app, () => __hops(4));
    const seen = await ev(app, () => (_fpStream.turn ? _fpLiveText(_fpStream.turn) : null));
    await app.page.clock.runFor(70); await ev(app, () => __hops(4));
    const held = await ev(app, () => !!(_fpStream.att && _fpStream.att.hold !== null));
    const st = await ev(app, () => __fpShell.call('coach.stop'));
    await app.page.clock.runFor(500); await ev(app, () => __hops(6));
    const o = await state(app), stored = await ev(app, () => localStorage.getItem('kt_coach_msgs'));
    assert(r.ok === true && seen === 'Hello there' && held && st && st.ok === true, 'the words shown, the hold pending at 720 ms, the Stop taken: ' + J([r, seen, held, st]));
    assert(J(o.msgs.map((m) => [m.role, m.content])) === J([['user', 'hi'], ['assistant', 'Stopped.']]) && isNote(o.msgs[1], STOPPED), 'the owner\'s message, then the Stop note: ' + J(o.msgs));
    assert(!/_partial/.test(stored || ''), 'nothing cut short stored: ' + stored);
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// ── An error event, a D3 retraction, a burst, the chat away ──────────────────────────────────────────────────────────
serial('an error event inside a stream (overloaded after the first words): the live words are taken back, the turn waits as after a 529 and sends the same bytes again under a new attempt id, and the reply types out again from its start and lands as its last live push', async () => {
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [{ chunk: 40, delay: 40, error: { after: 3, status: 529, type: "overloaded_error", message: "Overloaded" } }, { chunk: 40, delay: 40 }];' });
  try {
    await ready(app);
    await ev(app, () => window.__wrapTimers());
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)])]);
    await openChat(app);
    await send(app, 'How was my week?', 'v1');
    await landed(app);
    await app.page.waitForTimeout(200);
    const o = await state(app), waits = await ev(app, () => __waits.slice());
    assert(o.msgs.length === 2 && o.msgs[1].content === LONG && !o.msgs[1]._error, 'the reply landed whole: ' + J(o.msgs.map((m) => [m.role, m.content.length, m._error])));
    assert(o.sent.length === 2 && o.sent[1].body === o.sent[0].body && J(waits) === '[2500]' && o.sent[1].at - o.sent[0].at >= 2500, 'as after a 529: a 2.5 s wait, then the same bytes again: ' + J([o.sent.length, waits, o.sent.map((s) => s.at)]));
    assert(o.calls.length === 2 && o.calls[0].id !== o.calls[1].id && J(o.streams[0].answers) === J(ended(3, 'done:529')) && retracted(o.streams[0], 3) && o.streams[1].answers.slice(-1)[0] === 'done:200',
      'a new attempt id; the first ended on the error event\'s 529 (after its retraction), the second on the reply: ' + J(o.streams));
    assert(o.cancels.length === 0 && o.incomplete === 0 && o.latch === '', 'nothing cancelled, counted or latched: ' + J([o.cancels, o.incomplete, o.latch]));
    const { t, exp, where } = await livePlaces(app, o.P, 0, [''].concat(prefixes('', LONG, 40)));
    liveRules(o.P, t, '');
    const z = where.indexOf(0), rest = where.slice(z + 1);
    assert(z >= 1 && where.lastIndexOf(0) === z && where.slice(0, z).every((k, i) => k >= 1 && k <= 3 && (i === 0 || k > where[i - 1])), 'the first attempt\'s words grew, then were taken back (an empty body under the reply\'s id): ' + J(where));
    assert(rest.length >= 2 && rest[0] <= 3 && rest.every((k, i) => k >= 1 && (i === 0 || k > rest[i - 1])) && rest[rest.length - 1] === exp.length - 1, 'the second attempt typed out from its start to the whole reply: ' + J(where));
    const landedEntry = t.landing[2].messages[1];
    assert(landedEntry.id === t.rid && J(t.lives[t.lives.length - 1][2]) === J(quietOf(landedEntry)), 'and landed as its last live push');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('a D3 retraction (a live answer with texts []): the live words go (an empty body under the same id; after a tool round, back to that round\'s words, never empty), and the reply the shell then hands over is drawn at once and lands as the last live push', async () => {
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = [{ chunk: 40, delay: 200, retract: 3 }, { chunk: 0 }, { chunk: 40, delay: 200, retract: 2 }];' });
  try {
    await ready(app);
    await openChat(app);
    // (1) one round
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)])]);
    await send(app, 'How was my week?', 'd1');
    await landed(app);
    await app.page.waitForTimeout(200);
    let o = await state(app);
    const texts = await ev(app, () => __fpShell.streams.map((s) => s.answers.filter((a) => a[0] === 'live').map((a) => a[1].texts.join('').length)));
    assert(J(o.streams[0].answers) === J(['live', 'live', 'live', 'live', 'done:200']) && J(texts[0]) === '[40,80,120,0]', 'the shell: three steps of words, then texts [], then the reply: ' + J([o.streams[0].answers, texts[0]]));
    let r = await livePlaces(app, o.P, 0, [''].concat(prefixes('', LONG, 40)));
    liveRules(o.P, r.t, 'one round: ');
    let z = r.where.indexOf(0);
    assert(z >= 1 && z === r.where.length - 2 && r.where.slice(0, z).every((k, i) => k >= 1 && k <= 3 && (i === 0 || k > r.where[i - 1])) && r.where[z + 1] === r.exp.length - 1,
      'one round: the words grew, went (an empty body), and the whole reply was drawn: ' + J(r.where));
    let landedEntry = r.t.landing[2].messages[1];
    assert(o.msgs[1].content === LONG && J(r.t.lives[r.t.lives.length - 1][2]) === J(quietOf(landedEntry)) && o.sent.length === 1 && o.cancels.length === 0 && o.incomplete === 0,
      'one round: landed as the last live push; one request, nothing cancelled or counted: ' + J([o.sent.length, o.cancels, o.incomplete]));
    // (2) after a tool round: the retraction leaves that round's words
    const n0 = o.P.length;
    await ev(app, (R) => { window.__sent.length = 0; window.__fetch(R); }, [ok([text('On it.'), { type: 'tool_use', id: 'tu1', name: 'save_profile', input: { goals: 'Strength' } }], 'tool_use'), ok([text(LONG)])]);
    await send(app, 'remember I train for strength, and how was my week?', 'd2');
    await landed(app);
    await app.page.waitForTimeout(200);
    o = await state(app);
    r = await livePlaces(app, o.P, n0, ['On it.'].concat(prefixes('On it.\n\n', LONG, 40)), 2);
    liveRules(o.P, r.t, 'after a tool round: ');
    z = r.where.lastIndexOf(0);
    assert(r.where[0] === 0 && z >= 2 && z === r.where.length - 2 && r.where.slice(1, z).every((k, i, a) => k >= 1 && k <= 2 && (i === 0 || k > a[i - 1])) && r.where[z + 1] === r.exp.length - 1,
      'after a tool round: its words, the next round\'s under them, back to its words alone (never an empty body), then the whole reply: ' + J(r.where));
    landedEntry = r.t.landing[2].messages[r.t.landing[2].messages.length - 1];
    assert(o.msgs[o.msgs.length - 1].content === 'On it.\n\n' + LONG && landedEntry.pills.length === 1 && J(quietOf(Object.assign({}, landedEntry, { pills: [] }))) === J(r.t.lives[r.t.lives.length - 1][2]),
      'after a tool round: landed as the last live push, with its pill: ' + J(landedEntry.pills));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('a burst of live answers is drawn at most once a frame: fifty and more answers on tasks of their own reach the chat in a few coachLive pushes, each the words so far, the last the whole reply', async () => {
  const app = await pageBoot('coach63', { init: 'window.__fpShellStream = { chunk: 5 };' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)])]);
    await openChat(app);
    const k = await ev(app, async () => {
      let ticks = 0, on = true;
      (function loop() { if (!on) return; ticks++; requestAnimationFrame(loop); })();
      await new Promise((r) => requestAnimationFrame(r));
      const k0 = ticks, t0 = performance.now();
      await __fpShell.call('coach.send', { text: 'How was my week?', nonce: 'q1' });
      while (coachLoading && performance.now() - t0 < 10000) await __hops(1);
      const out = { ticks: ticks - k0, ms: performance.now() - t0 };
      on = false;
      return out;
    });
    await app.page.waitForTimeout(150);
    const o = await state(app), answers = o.streams[0].answers.filter((a) => a === 'live').length;
    const { t, exp, where } = await livePlaces(app, o.P, 0, prefixes('', LONG, 5));
    liveRules(o.P, t, '');
    assert(answers >= 50 && o.msgs[1].content === LONG, 'the shell sent the reply in ' + answers + ' live answers: ' + J(o.streams[0].answers.length));
    assert(t.lives.length >= 1 && t.lives.length <= k.ticks + Math.floor(k.ms / 50) + 2 && t.lives.length < answers / 2,
      'no more pushes than frames (and the one at the reply\'s end): ' + J({ pushes: t.lives.length, answers, frames: k.ticks, ms: Math.round(k.ms) }));
    assert(where.every((x, i) => x >= 0 && (i === 0 || x > where[i - 1])) && where[where.length - 1] === exp.length - 1, 'each push the words so far, the last the whole reply: ' + J(where));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('live answers that cross on their way (a seq not above the last one taken) are dropped: the row never steps back to older words', async () => {
  const app = await pageBoot('coach63', {});
  try {
    await ready(app);
    await openChat(app);
    // a shell whose answers cross: seq 2, then 1 (late), then 2 again, then 3, then the reply
    await ev(app, (reply) => {
      Capacitor.Plugins.TrovoShell.coachFetch = function (a, cb) {
        const steps = [{ t: 'live', id: a.id, seq: 2, texts: ['Hello there'] }, { t: 'live', id: a.id, seq: 1, texts: ['Hello'] }, { t: 'live', id: a.id, seq: 2, texts: ['Hell'] },
          { t: 'live', id: a.id, seq: 3, texts: ['Hello there, friend'] }, { t: 'done', id: a.id, status: 200, headers: { 'content-type': 'application/json' }, body: JSON.stringify(reply) }];
        let i = 0;
        const next = () => { cb(steps[i++]); if (i < steps.length) setTimeout(next, 120); };
        setTimeout(next, 120);
        return 'cb1';
      };
    }, ok([text('Hello there, friend.')]).body);
    await send(app, 'hi', 'x9');
    await landed(app);
    await app.page.waitForTimeout(200);
    const P = await ev(app, () => __pushes());
    const { t, where } = await livePlaces(app, P, 0, ['Hello', 'Hell', 'Hello there', 'Hello there, friend', 'Hello there, friend.']);
    liveRules(P, t, '');
    assert(J(where) === '[2,3,4]', 'the row grew (Hello there; Hello there, friend; the reply) and never showed the late answers\' older words: ' + J([where, t.lives.map((p) => p[2].body)]));
    assert((await ev(app, () => coachMessages[coachMessages.length - 1].content)) === 'Hello there, friend.' && app.errors.length === 0, 'the reply landed; no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('the chat away under a typing reply (tabs63: Back to the hub, then Open Chat): nothing is pushed while it is down; presented again it opens on the loading model with liveId and gets the live row over the words so far at once, from the page (the shell sends nothing more); a Stop then keeps exactly that row as the reply cut short', async () => {
  // four steps of the reply, then the shell says nothing more until it is cancelled
  const app = await pageBoot('tabs63', { init: 'window.__fpShellStream = { chunk: 40, delay: 250, hang: 4 };' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text(LONG)])]);
    await openChat(app);
    await send(app, 'How was my week?', 'h1');
    await typing(app, 2);
    const away = await ev(app, async () => {
      const a = await __fpShell.call('coach.back');
      await __w(30);
      const o = { a, shown: !!_fp.shown.coach, home: !!_fp.shown.coachHome, pushes: __pushes().length, answers: __fpShell.streams[0].answers.length };
      await __until(() => __fpShell.streams[0].answers.length >= 4, 5000);   // the reply keeps coming while the chat is down
      await __w(120);
      o.pushes2 = __pushes().length; o.answers2 = __fpShell.streams[0].answers.length; o.loading = coachLoading; o.text = _fpLiveText(_fpStream.turn);
      return o;
    });
    assert(away.a.ok === true && !away.shown && away.home && away.loading, 'Back took the chat down under the reply, the hub up: ' + J(away));
    assert(away.answers < 4 && away.answers2 === 4 && away.pushes2 === away.pushes && away.text === LONG.slice(0, 160), 'while it is down no chat model and no coachLive goes, though the reply keeps coming: ' + J(away));
    const back = await ev(app, async () => {
      const n = __pushes().length;
      const a = await __fpShell.call('coachHome.openChat');
      await __w(150);
      return { a, shown: !!_fp.shown.coach, after: __pushes().slice(n), answers: __fpShell.streams[0].answers.length };
    });
    const lives = back.after.filter((p) => p[0] === 'live');
    assert(back.a.ok === true && back.shown && back.answers === 4 && back.after.length >= 2 && back.after[0][0] === 'model' && back.after[0][2].loading === true && typeof back.after[0][2].liveId === 'string',
      'presented again: it opens on the loading model with liveId: ' + J(back.after.map((p) => [p[0], p[1]])));
    const rid = back.after[0][2].liveId;
    const [row] = await entriesFor(app, [away.text], rid, lives.length ? lives[0][2].at : null, 0);
    assert(lives.length === 1 && J(lives[0][2]) === row, 'and gets one live push from the page: the reply\'s row over all the words so far: ' + J(lives.map((p) => [p[1], p[2].id])));
    // Stop: the reply cut short is that row
    const st = await stopNow(app);
    await app.page.waitForTimeout(200);
    const o = await afterStop(app, st.t0), t = turnOf(o.P), m = t.landing && t.landing[2];
    assert(st.a.ok === true && o.msgs.length === 3 && o.msgs[1]._partial === 1 && o.msgs[1].content === away.text.trim() && o.cancels.length === 1, 'Stop kept the words as the reply cut short: ' + J([st.a, o.msgs, o.cancels]));
    assert(m && !('liveId' in m) && J(m.messages[1]) === row && rising(o.P), 'drawn as the live row was (nothing moves), on the one rev counter: ' + firstDiff(J(m && m.messages[1]), row));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// ── D12: setup's first turn keeps to its own generation ─────────────────────────────────────────────────────────────
// Setup's first turn in flight, Stop, and the owner's answer at once (a newer turn); then the Stopped turn's request
// answers. Until build 63's page its return ended the newer turn's loading state: Send showed for Stop, and a second
// send ran two turns at once (FP135_ONLY='^D12' FP135_PAGE=<the page at bdadc1e> shows it failing there).
async function d12(shell) {
  const app = await pageBoot(shell, shell === 'none' ? {} : { init: 'window.__fpShellStream = { chunk: 0 };' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [Object.assign({ hold: true }, ok([text('What are your goals?')])), Object.assign({ hold: true }, ok([text('How many days a week can you train?')]))]);
    await openChat(app);
    await ev(app, () => { startRoutineIntake(); });
    await app.page.waitForFunction(() => coachLoading && intakeMode && window.__sent.length === 1 && Date.now() - _coachTurnAt >= 560, null, { timeout: 10000 });
    const r = await ev(app, async () => {
      const o = { native: !!(window._fp && _fp.shown && _fp.shown.coach), streamed: typeof _fpStream !== 'undefined' && !!_fpStream.turn };
      coachStop();
      o.sent = coachSend('Four days a week, in a full gym', { nonce: 'd12' }).ok;
      __release();   // the Stopped turn's request answers (under the stream its attempt was cancelled, and that answer comes by itself)
      await __w(200);
      o.loading = coachLoading; o.requests = __sent.length;
      const b = document.getElementById('coach-send');
      o.slot = b ? b.getAttribute('aria-label') : null;
      const again = coachSend('And one more thing', { nonce: 'd12b' });
      o.second = again.ok ? 'sent' : again.error;
      return o;
    });
    if (r.loading && r.second === 'busy') {
      await ev(app, () => { __release(); });
      await landed(app);
    }
    r.end = await ev(app, () => ({ msgs: __msgs().map((m) => m.content), requests: __sent.length, loading: coachLoading }));
    r.errors = app.errors.slice();
    return r;
  } finally { await app.close(); }
}
serial('D12: a Stopped setup turn\'s return does not end a newer turn (it kept no generation of its own until build 63\'s page): after Stop and the owner\'s answer, the old request answering leaves the newer turn loading, Stop still in Send\'s place and a further send refused busy; under fetch (the web chat) and under the stream (coach63)', async () => {
  for (const shell of ['none', 'coach63']) {
    const r = await d12(shell), tag = shell + ': ';
    assert(r.sent === true && (shell === 'none' ? !r.native && !r.streamed : r.native && r.streamed), tag + 'setup\'s turn was ' + (shell === 'none' ? 'the web chat\'s, through fetch' : 'the native chat\'s, streamed') + ': ' + J(r));
    assert(r.loading === true, tag + 'the Stopped turn has returned and the newer turn is still loading: ' + J(r));
    assert(r.second === 'busy' && (shell !== 'none' || r.slot === 'Stop the reply'), tag + 'so a further send is refused busy' + (shell === 'none' ? ' and Send\'s slot is still Stop' : '') + ': ' + J([r.second, r.slot]));
    assert(r.requests === 2 && r.end.requests === 2 && r.end.loading === false
      && J(r.end.msgs) === J(['I want to generate my training programme.', 'Stopped.', 'Four days a week, in a full gym', 'How many days a week can you train?']),
      tag + 'two requests in all, and the newer turn\'s reply landed once: ' + J(r.end));
    assert(r.errors.length === 0, tag + 'no page errors: ' + r.errors.join(' | '));
  }
});

// ── The key (D9) ─────────────────────────────────────────────────────────────────────────────────────────────────────
serial('the key rides only in coachFetch\'s x-api-key header (the stand-in API saw it on every request) and is nowhere else after a tool round, a Stop, a 401, a broken stream, a refusal and About: not in the mock\'s records (redacted), coachLive, a model, the shell\'s log, _fpLog, kt_wch_log or any other key of either storage, _fp, _fpStream, the DOM or the console', async () => {
  const lines = [];
  const STREAMS = [{ chunk: 0 }, { chunk: 40, delay: 20 }, { chunk: 40, delay: 150, hang: 4 }, {}, { chunk: 40, delay: 20, reject: { after: 2, message: 'gone' } }, { refuse: 'bad' }];
  const app = await pageBoot('tabs63', { init: 'window.__fpShellStream = ' + J(STREAMS) + ';' });
  app.page.on('console', (m) => lines.push(m.text()));
  try {
    await ready(app);
    await ev(app, () => { window.__keyLogs = __logs(); });
    await ev(app, (R) => window.__fetch(R), [ok([text('On it.'), { type: 'tool_use', id: 'tu1', name: 'save_profile', input: { goals: 'Strength' } }], 'tool_use'), ok([text(LONG)]),
      ok([text(LONG)]), err(401, 'authentication_error', 'invalid x-api-key'), ok([text(LONG)]), ok([text('Whole.')])]);
    await openChat(app);
    await send(app, 'remember I train for strength, and how was my week?', 'y1');   // a tool round, then the reply
    await landed(app);
    await send(app, 'and the week before?', 'y2');   // Stopped as it types
    await typing(app, 2, 2);
    await stopNow(app);
    await app.page.waitForTimeout(150);
    await ev(app, () => __fpShell.call('coach.retry'));   // Try again: a 401
    await landed(app);
    await send(app, 'once more', 'y3');   // the stream breaks after its first words
    await landed(app);
    await send(app, 'and again', 'y4');   // refused: the page's own fetch, and the latch
    await landed(app);
    await app.page.waitForTimeout(150);
    const about = await ev(app, () => __about());
    const o = await state(app);
    const how = await ev(app, ({ P, KEY }) => {
      const out = { leaks: __leaks(P, window.__keyLogs), logs: window.__keyLogs.length };
      // the scan sees a piece where one is: planted, found, removed
      sessionStorage.setItem('__plant', 'x' + P[3] + 'y'); out.planted = __leaks(P, window.__keyLogs); sessionStorage.removeItem('__plant');
      out.heads = __fpShell.of('coachFetch').map((c) => Object.keys(c.headers).sort().join(',') + ' ' + c.headers['x-api-key']);
      out.keyed = __fpShell.streams.map((s) => s.keyed);
      out.sentKeys = __sent.map((s) => s.headers['x-api-key'] === KEY);
      out.elsewhere = __sent.map((s) => P.some((p) => s.body.indexOf(p) >= 0 || s.url.indexOf(p) >= 0 || Object.keys(s.headers).some((h) => h !== 'x-api-key' && String(s.headers[h]).indexOf(p) >= 0)));
      out.wch = localStorage.getItem('kt_wch_log') !== null; out.err = localStorage.getItem('kt_err_log') !== null;
      return out;
    }, { P: PIECES, KEY });
    // what the document went through
    assert(o.calls.length === 6 && o.sent.length === 6 && o.latch === 'bad' && o.incomplete === 1 && o.cancels.length === 2, 'six attempts through coachFetch, six requests, a Stop, a broken stream and a refusal: ' + J([o.calls.length, o.sent.length, o.latch, o.incomplete, o.cancels.length]));
    assert(o.msgs.some((m) => m._errKind === 'key') && o.msgs.some((m) => m.content === UNREAD) && o.msgs[o.msgs.length - 1].content === 'Whole.' && about.row && /Off for now/.test(about.row),
      'the key\'s error, the could-not-read note, the last reply, About read: ' + J([o.msgs.map((m) => m.content.slice(0, 30)), about]));
    // where the key is
    assert(how.keyed.length === 6 && how.keyed.every(Boolean) && how.sentKeys.length === 6 && how.sentKeys.every(Boolean), 'every coachFetch carried the key in its headers, and the stand-in API saw it on every request: ' + J([how.keyed, how.sentKeys]));
    assert(how.heads.every((h) => /^(anthropic-beta,)?anthropic-dangerous-direct-browser-access,anthropic-version,content-type,x-api-key \[redacted\]$/.test(h)), 'the headers are fetch\'s own, the key under x-api-key (redacted in the mock\'s record): ' + J(how.heads));
    assert(!how.elsewhere.some(Boolean), 'no request carries it in its url, its body or another header');
    // and where it is not
    assert(J(how.planted) === '["sessionStorage"]', 'the scan finds a planted piece: ' + J(how.planted));
    assert(J(how.leaks) === '[]', 'the key is nowhere else: ' + J(how.leaks));
    assert(how.logs >= 3 && how.wch, 'the scan read the page\'s log lines (' + how.logs + ') and kt_wch_log: ' + J([how.logs, how.wch, how.err]));
    assert(!lines.some((l) => PIECES.some((p) => l.indexOf(p) >= 0)), 'no console line carries it (' + lines.length + ' lines)');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// ── About > Native Coach > Typing replies (D8), beyond the walk's rows ───────────────────────────────────────────────
serial('About > Typing replies under 63\'s binary, a status and never a control (its value ON or OFF, no handler, role, tab stop, pointer, pill or pressed state): Off after a crash with "Try typing replies again" (reset {screen:\'stream\'} once, then Back from the next launch); Off with no reason the page knows; Off for the native Coach before the shell\'s own reason; "Off for now" once the document fell back', async () => {
  const CRASH = 'window.__fpShellFeatures = [{ name: "stream", on: false, why: "crashes", canReset: true }];';
  const plain = (a, tag) => assert(a.ctl && a.ctl.plain, tag + ': the row is a status, not a control: ' + J(a.ctl));
  // (1) a crash verdict, cleared from the sheet
  let app = await pageBoot('off63', { init: CRASH });
  try {
    await ready(app);
    const a = await ev(app, () => __about());
    assert(a.row === 'Typing replies Off: the app closed while a reply was typing out OFF' && a.retry === 'Try typing replies again Back from the next launch ›', 'after a crash: Off with its reason, and the way back: ' + J(a));
    plain(a, 'after a crash');
    const b = await ev(app, async () => {
      document.getElementById('fp-stream-retry').click();
      await __until(() => __fpShell.of('reset').length >= 1 && !document.getElementById('fp-stream-retry'), 4000);
      await __w(60);
      const t = document.getElementById('toast');
      return Object.assign(await __aboutRow(), { resets: __fpShell.of('reset'), toast: (t && t.textContent) || '', toasts: __fpShell.of('toast').map((x) => x.text) });
    });
    assert(J(b.resets) === J([{ screen: 'stream' }]) && b.row === 'Typing replies Back from the next launch OFF' && b.retry === null, 'Try again: one reset of stream, then back from the next launch: ' + J(b));
    plain(b, 'after Try again');
    assert((b.toast + ' ' + b.toasts.join(' ')).indexOf('Typing replies are back from the next launch') >= 0, 'and a toast says so: ' + J([b.toast, b.toasts]));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
  // (2) a reason this page has no words for; (3) the native Coach off on this iPhone comes before the shell's reason
  for (const [label, opts, row, retry] of [
    ['a reason the page does not know', { init: 'window.__fpShellFeatures = [{ name: "stream", on: false, why: "unavailable", canReset: false }];' }, 'Typing replies Off OFF', null],
    ['the native Coach off, and a crash verdict', { init: CRASH, seed: { kt_native_off: '1' } }, 'Typing replies Off: the native Coach is off OFF', 'Try typing replies again Back from the next launch ›'],
  ]) {
    app = await pageBoot('off63', opts);
    try {
      await ready(app);
      const a = await ev(app, () => __about());
      assert(a.row === row && a.retry === retry, label + ': ' + J(a));
      plain(a, label);
      assert(app.errors.length === 0, label + ': no page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
  // (4) the document fell back
  app = await pageBoot('coach63', { init: 'window.__fpShellStream = { refuse: "off" };' });
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text('Whole.')])]);
    await openChat(app);
    const before = await ev(app, () => __about());
    await openChat(app);
    await send(app, 'hello', 'a1');
    await landed(app);
    const after = await ev(app, () => __about());
    assert(before.row === 'Typing replies On · replies type out as the coach writes them ON' && before.retry === null, 'On before the refusal: ' + J(before));
    plain(before, 'On');
    assert(after.row === 'Typing replies Off for now: replies come in one piece OFF' && after.retry === null, '"Off for now" after it (the latch lasts for the document, which can end before the app does): ' + J(after));
    plain(after, 'Off for now');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

serial('About > Typing replies agrees with the Native Coach row (tabs63, contract-1): once the page turned the Coach tab off for the document (its model could not be built), Native Coach says Paused and Typing replies "Off: the native Coach is off", and a turn takes the page\'s own fetch', async () => {
  const app = await pageBoot('tabs63');
  try {
    await ready(app);
    await ev(app, (R) => window.__fetch(R), [ok([text('Whole.')])]);
    const b = await ev(app, async () => {
      if (currentTab !== 'coach') await __fpShell.tap('coach');
      await __until(() => _fp.shown.coachHome, 3000);
      const f = window._coachHomeModel;
      window._coachHomeModel = () => { throw new Error('a page bug'); };
      try { _fpPushModel('coachHome', true); } finally { window._coachHomeModel = f; }
      await __w(100);
      return { off: _fp.off.coachHome, home: !!_fp.shown.coachHome, live: _fpLive('coach') };
    });
    assert(b.off === 'model' && !b.home && b.live, 'the Coach tab went web for the document, the chat still negotiated: ' + J(b));
    const a = await ev(app, () => __about());
    const head = await ev(app, () => document.getElementById('fpChatHead').innerText.trim());
    assert(head === 'Paused: it couldn’t be drawn · back from the next launch' && a.row === 'Typing replies Off: the native Coach is off OFF' && a.retry === null && a.ctl && a.ctl.plain, 'the two rows agree: ' + J([head, a]));
    await ev(app, () => closeNativeChatSheet());
    await openChat(app);
    await send(app, 'hello', 'c1');
    await landed(app);
    const t = await ev(app, () => ({ sent: __sent.length, fetches: __fpShell.of('coachFetch').length, last: String(coachMessages[coachMessages.length - 1].content) }));
    assert(t.sent === 1 && t.fetches === 0 && t.last === 'Whole.', 'the turn went through the page\'s own fetch: ' + J(t));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// ── An iPhone below iOS 18 (C-N3, F-G) ───────────────────────────────────────────────────────────────────────────────
// 63's binary there offers no stream (its flag leaves 'stream' out) and its status says why, os, with no way back
// (canReset false), decided before anything else (Swift's order: the OS, the policy file, crashes, no transport). The
// row reads as the tab bar's own iOS line does: first of the reasons, the page's own included (nothing on this iPhone
// turns typing on), and never with Try again, whatever canReset says; the rest of the sheet, the dialog included, is
// the one a policy-off status draws, byte for byte. The mock stands there with __fpShellIOS (the walk's iOS row runs
// every page path on it).
const IOS17 = 'window.__fpShellIOS = 17;';
const OS_ROW = 'Typing replies Off: needs iOS 18 or later OFF';
const OS_ENTRY = [{ name: 'stream', on: false, why: 'os', canReset: false }];
serial('About > Typing replies on an iPhone below iOS 18 (the shell\'s why os, C-N3): "Off: needs iOS 18 or later", a status with no Try again and no other control, read before every other reason; the sheet otherwise the policy file\'s byte for byte; the mock stands there as Swift\'s binary (no stream in the flag, os first, reset leaves it, coachFetch refused off); a turn in the native chat takes the page\'s own fetch', async () => {
  const plain = (a, tag) => assert(a.ctl && a.ctl.plain, tag + ': the row is a status, not a control: ' + J(a.ctl));
  // the sheet as the page drew it, its dialog, and the row as a screen reader reads it (its text: no label of its own)
  const sheet = () => {
    const o = document.getElementById('fpChatOverlay'), d = o && o.querySelector('.kt-sheet'), r = document.getElementById('fp-stream-row');
    return { html: o ? o.outerHTML : null, dialog: d ? [d.getAttribute('role'), d.getAttribute('aria-modal'), d.getAttribute('aria-labelledby')] : null,
      focus: document.activeElement ? document.activeElement.id : null,
      row: r ? { label: r.getAttribute('aria-label'), hidden: r.getAttribute('aria-hidden'), sub: (document.getElementById('fp-stream-sub') || {}).textContent, text: r.textContent } : null };
  };
  // (1) the reference: 63's binary with the stream off by the policy file
  let app = await pageBoot('off63');
  let policy;
  try {
    await ready(app);
    const a = await ev(app, () => __about());
    assert(a.row === 'Typing replies Off by the policy file OFF' && a.retry === null, 'the policy file\'s row: ' + J(a));
    policy = await ev(app, sheet);
    assert(J(policy.dialog) === J(['dialog', 'true', 'fpChatTitle']) && policy.focus === 'fpChatTitle', 'the sheet is a dialog named by its title, the title focused: ' + J([policy.dialog, policy.focus]));
    assert(app.errors.length === 0, 'policy: no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
  // (2) coach63's binary on iOS 17
  app = await pageBoot('coach63', { init: IOS17 });
  try {
    await ready(app);
    const sh = await ev(app, async () => ({ flag: JSON.stringify(window.__FP_SHELL), features: (await Capacitor.Plugins.TrovoShell.status({})).features, on: _fpStreamOn() }));
    assert(sh.flag === CANONICAL_63.off63 && sh.on === false, 'the flag Swift builds there offers no stream (off63\'s bytes), and the page streams nothing: ' + J(sh));
    assert(J(sh.features) === J(OS_ENTRY), 'status().features says why, os, with no way back: ' + J(sh.features));
    const a = await ev(app, () => __about());
    assert(a.row === OS_ROW && a.retry === null, 'the row reads "Off: needs iOS 18 or later", with no Try again: ' + J(a));
    plain(a, 'iOS 17');
    const s = await ev(app, sheet);
    assert(s.row && s.row.label === null && s.row.hidden === null && s.row.sub === 'Off: needs iOS 18 or later' && s.row.text === 'Typing repliesOff: needs iOS 18 or laterOFF',
      'a screen reader reads the row\'s own words: ' + J(s.row));
    const want = policy.html.replace('>Off by the policy file<', '>Off: needs iOS 18 or later<');
    assert(want !== policy.html && s.html === want, 'the sheet is the policy file\'s, that one line apart: ' + firstDiff(String(s.html), want));
    assert(J(s.dialog) === J(policy.dialog) && s.focus === policy.focus, 'the dialog and its focus as they were: ' + J([s.dialog, s.focus]));
    // a turn in the native chat: the page's own fetch, nothing of the stream
    await ev(app, () => closeNativeChatSheet());
    await ev(app, (R) => window.__fetch(R), [ok([text('Whole.')])]);
    await openChat(app);
    const nat = await ev(app, () => !!(_fp.shown && _fp.shown.coach));
    await send(app, 'hello', 'i1');
    await landed(app);
    const t = await ev(app, () => ({ sent: window.__sent.length, methods: ['coachFetch', 'coachCancel', 'coachLive'].map((m) => __fpShell.of(m).length),
      liveId: __pushes().filter((p) => p[0] === 'model' && p[2].liveId).length, last: coachMessages.length ? String(coachMessages[coachMessages.length - 1].content) : null }));
    assert(nat && t.sent === 1 && J(t.methods) === '[0,0,0]' && t.liveId === 0 && t.last === 'Whole.', 'a turn in the native chat went through fetch: one request, no coachFetch, coachCancel or coachLive, no liveId: ' + J([nat, t]));
    // the mock as Swift's binary there: a coachFetch whose options fit is refused off, nothing fetched (the per-call
    // check), and reset {screen:'stream'} answers the status, still os
    const probe = await ev(app, () => new Promise((res) => {
      const out = [], n = __fpShell.streams.length;
      Capacitor.Plugins.TrovoShell.coachFetch({ id: 'os-probe', boot: _fpBoot, url: 'https://api.anthropic.com/v1/messages', headers: { 'content-type': 'application/json' },
        body: '{"model":"m","max_tokens":1,"messages":[]}', idleMs: 1000, totalMs: 2000 }, (x, e) => {
        out.push(e ? 'error ' + e.message : x);
        if (e || !x || x.t !== 'live') res({ out, fetched: __fpShell.streams[n].fetched, sent: window.__sent.length, bad: __fpShell.badArgs.slice() });
      });
    }));
    assert(J(probe.out) === J([{ t: 'fail', reason: 'refused', code: 'off', id: 'os-probe' }]) && probe.fetched === false && probe.sent === 1 && probe.bad.length === 0,
      'the mock refuses a coachFetch off there, nothing fetched: ' + J(probe));
    const r = await ev(app, async () => (await Capacitor.Plugins.TrovoShell.reset({ screen: 'stream' })).features);
    assert(J(r) === J(OS_ENTRY), 'reset {screen:\'stream\'} answers the status, still os: ' + J(r));
    assert(app.errors.length === 0, 'iOS 17: no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
  // (3) the OS first: before a crash verdict (Swift's order, in the mock), before the page's own reasons, and never
  // with Try again (a shell that offered a reset with os gets none)
  const CRASH = 'window.__fpShellFeatures = [{ name: "stream", on: false, why: "crashes", canReset: true }];';
  for (const [label, opts] of [
    ['a crash verdict beside it', { shell: 'off63', init: CRASH + IOS17 }],
    ['the native Coach off on this iPhone', { shell: 'coach63', init: IOS17, seed: { kt_native_off: '1' } }],
    // (over FP135_PAGE's page when it is set, as every other boot of this case)
    ['the page an OTA ships with FP_STREAM false', { shell: 'coach63', init: IOS17, html: (p) => { const s = PAGE || p, t = s.replace('FP_STREAM=true,', 'FP_STREAM=false,'); if (t === s) throw new Error('no FP_STREAM=true in the page'); return t; } }],
    ['a shell whose os entry says canReset', { shell: 'off63', init: 'window.__fpShellFeatures = [{ name: "stream", on: false, why: "os", canReset: true }];' }],
  ]) {
    app = await pageBoot(opts.shell, opts);
    try {
      await ready(app);
      const a = await ev(app, () => __about());
      assert(a.row === OS_ROW && a.retry === null, label + ': the OS line, no Try again: ' + J(a));
      plain(a, label);
      assert(app.errors.length === 0, label + ': no page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
});
