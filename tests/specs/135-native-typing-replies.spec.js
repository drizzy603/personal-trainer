// fp-spec: self-shelled
// 135: build 63's typing replies, the page's half (DESIGN.md v2 sections 1, 2 and 4; shell contract additions of 2).
// - Which turns stream: a turn of the native chat (60's overlay or the tab root's Coach stack) whose document's flag
//   offers features ['stream'] with TrovoShell's coachFetch, coachCancel and coachLive, decided at the turn's start.
//   Under inert61, coach61, tabs, the 63-off shape (63's methods, no 'stream'), the 63 flag with no native chat
//   (kt_native_off), the 63 flag over 61's methods and the page an OTA ships with FP_STREAM false, every page path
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
//   the reserved id, no chips) before Stopped., stored, late live answers changing nothing; Try again replaces it and
//   sends again from the owner's message; Stop before any text keeps none; Stop after a tool round keeps the text and
//   the with-tools note; a Stop inside the turn's first 500 ms refused (just-sent), the reply landing; Clear chat
//   cancels.
// - Timers on Playwright's clock: idleMs 180 000 (300 000 in setup) and totalMs 600 000 in every coachFetch; a stream
//   that never answers is not cut at 180 s (fetch's race), and at totalMs + 30 s it is cancelled once and takes the
//   TIMEOUT copy; the shell's own timeout and idle take the same copy.
// - Refused and latched: a refusal of any code (off, url, stale, offline, bad) sends that attempt through fetch (one
//   request) and every later one of the document; cb(null, err) before a live answer is refused bad (fetch, latch),
//   after one incomplete (no resend); a throw from coachFetch and Capacitor's reject (refuse) the same; incomplete is
//   "Couldn't read response.", and two in a document (a streamed 200 whose body is no JSON counts) latch.
// - An error event inside a stream (a 529 done after live text) retracts the live text and retries as a 529 does, a
//   new attempt id; a D3 retraction (texts []) is drawn and the reply lands as the last live push.
// - D12: a Stopped setup turn's return no longer ends a newer turn (coachLoading stays on; fails on the page before
//   build 63), under fetch and under the stream.
// - The key: in every coachFetch's headers (the stub saw it there), nowhere else: not in the mock's records (redacted),
//   coachLive, models, the shell's log, kt_wch_log, any other key of either storage, _fp, the DOM or the console.
// - About > Native Coach > Typing replies under 63's binary: On; Off by the policy file; Off after a crash, with Try
//   typing replies again (reset {screen:'stream'}); Off this launch after the latch; Off with FP_STREAM false; Off with
//   the native Coach off.
// Every native boot names its shell (the mark above): FP_SHELL_INERT runs skip this spec.
'use strict';
const { boot, assert, run, SHELL_METHODS } = require('../lib/harness');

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
//   repeating (hold: until __release(); wait ms; never; throws: a network error; raw: a body that is not the JSON); any
//   other coach call (the Today card, the debrief) answered aside with a card and not recorded.
// - __cancels: TrovoShell.coachCancel as the page calls it, with _coachGen and coachLoading at the call (__wrapCancel()
//   after the shell's mock is in).
// - __logs: what the page tells the shell's log (TrovoShell.log), for the key's scan.
const HELP = `(() => {
  window.__w = (ms) => new Promise((r) => setTimeout(r, ms));
  window.__until = async (f, ms) => { const t0 = Date.now(); while (!f() && Date.now() - t0 < (ms || 8000)) await __w(16); return f(); };
  window.__fetch = (replies) => {
    window.__sent = []; window.__hold = []; let n = 0;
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
    P.coachCancel = function (a) { window.__cancels.push({ id: a && a.id, gen: window._coachGen, loading: window.coachLoading }); return f.apply(this, arguments); };
    P.coachCancel.__wrapped = true;
  };
  // the conversation as the parity compares it
  window.__msgs = () => coachMessages.map((m) => ({ role: m.role, content: typeof m.content === 'string' ? m.content : JSON.stringify(m.content),
    _error: !!m._error, _errKind: m._errKind || null, _partial: m._partial || null,
    _tools: Array.isArray(m._tools) ? m._tools.map((t) => ({ name: t.name, result: t.result })) : null }));
  // the coach models and live pushes in call order: [kind, rev, payload]
  window.__pushes = () => (window.__fpShell ? __fpShell.calls.filter((c) => c[0] === 'coachLive' || (c[0] === 'model' && c[1] && c[1].screen === 'coach'))
    .map((c) => (c[0] === 'model' ? ['model', c[1].rev, JSON.parse(c[1].json)] : ['live', c[1].rev, JSON.parse(c[1].json).live, c[1].boot])) : []);
})();`;
const pageBoot = (shell, extra) => {
  const o = Object.assign({ native: true, shell, seed: { kt_apikey: KEY, kt_coach_msgs: '[]' } }, extra || {});
  o.seed = Object.assign({ kt_apikey: KEY, kt_coach_msgs: '[]' }, (extra && extra.seed) || {});
  o.init = HELP + (o.init || '');
  return boot(o);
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
// Playwright's clock (the boot passed clock), paused once the page is up; from then only runFor moves the page's time.
const pause = async (app) => {
  for (let k = 0; ; k++) {
    const t = await ev(app, () => Date.now());
    try { await app.page.clock.pauseAt(t + 200); return; } catch (e) { if (k >= 20 || !/past/.test(String(e && e.message))) throw e; }
  }
};
// On the paused clock: the page's timers run 250 ms at a time until no turn is in flight (60 s of the page's time at most).
const settleClock = async (app, maxMs) => {
  for (let t = 0; t < (maxMs || 60000); t += 250) {
    if (!(await ev(app, () => coachLoading))) break;
    await app.page.clock.runFor(250);
  }
  await app.page.clock.runFor(250);
};
const stream = (app) => ev(app, () => ({ calls: __fpShell.of('coachFetch').length, cancels: __fpShell.of('coachCancel').length, lives: __fpShell.of('coachLive').length,
  streams: __fpShell.streams.map((s) => ({ id: s.id, n: s.n, fetched: s.fetched, cancelled: s.cancelled, final: s.final, keyed: s.keyed, answers: s.answers.map((a) => a[0]),
    last: s.answers.length ? s.answers[s.answers.length - 1][1] : null, opts: { idleMs: s.options.idleMs, totalMs: s.options.totalMs, boot: s.options.boot, url: s.options.url, key: s.options.headers['x-api-key'] } })),
  latch: _fpStream.latch, incomplete: _fpStream.incomplete }));

// ── Which turns stream ────────────────────────────────────────────────────────────────────────────────────────────
// Every page path that reads the stream, one after another in one document: a turn, a turn Stopped (coach.stop, or
// the web Stop button), Try again (coach.retry, or the web chip), a turn under Clear chat, setup's first turn, and
// About's Native Coach sheet. Five requests in all.
const WALK_REPLIES = [ok([text('First.')]), Object.assign({ wait: 1500 }, ok([text('Late.')])), ok([text('Again.')]),
  Object.assign({ wait: 1500 }, ok([text('Cleared.')])), ok([text('What are your goals?')])];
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
  await app.page.waitForTimeout(1600);   // the turns Stop and Clear chat left behind have answered by now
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
  out.sent = await ev(app, () => window.__sent.length);
  out.liveIdModels = await ev(app, () => __pushes().filter((p) => p[0] === 'model' && p[2].liveId).length);
  out.loadingModels = await ev(app, () => __pushes().filter((p) => p[0] === 'model' && p[2].loading).length);
  out.methods = await ev(app, () => ['coachFetch', 'coachCancel', 'coachLive'].map((m) => (window.__fpShell ? __fpShell.of(m).length : 0)));
  out.msgs = await ev(app, () => coachMessages.map((m) => m.role + ':' + String(m.content).slice(0, 40)));
  out.errors = app.errors.slice();
  return out;
}
const WALK = [
  // [label, boot options, About's Typing replies line (null: none), streams]
  ['inert61', { shell: 'inert61' }, null, false],
  ['coach61', { shell: 'coach61' }, null, false],
  ['tabs', { shell: 'tabs' }, null, false],
  ['the 63-off shape (off63)', { shell: 'off63' }, 'Typing replies Off by the policy file Off', false],
  ['coach63 with the native Coach off on this iPhone', { shell: 'coach63', seed: { kt_native_off: '1' } }, 'Typing replies Off: the native Coach is off Off', false],
  ['coach63 over 61\'s TrovoShell (no coachFetch)', { shell: 'coach63', shellMethods: SHELL_METHODS['61'] }, 'Typing replies Back from the next launch Off', false],
  ['coach63 with FP_STREAM false (the page an OTA ships)', { shell: 'coach63', html: (s) => { const t = s.replace('FP_STREAM=true,', 'FP_STREAM=false,'); if (t === s) throw new Error('no FP_STREAM=true in the page'); return t; } },
    'Typing replies Off: this version of the page doesn’t use it Off', false],
  ['coach63', { shell: 'coach63' }, 'Typing replies On · replies type out as the coach writes them On', true],
  ['tabs63', { shell: 'tabs63' }, 'Typing replies On · replies type out as the coach writes them On', true],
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
      assert(w.sent === 5, tag + 'the five requests reached the Messages API: ' + J(w));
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
    } finally { await app.close(); }
  });
}
