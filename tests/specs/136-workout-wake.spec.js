// 136: the phone stays awake while a workout is on the screen, and only then (_wakeSync).
// The page before this spec asked for navigator.wakeLock on a tab switch alone: a workout started on Log (the tab the
// app opens on) never held one, a return from another app or a lock never took it back, and Log > Workout with no
// workout open held one after any tab switch.
// - W1: one lock while the runner is open, the Log tab in front and the page visible: START, Resume, the page's own tab
//   bar, the iPhone's (tabs.select under the tabs shell), a return from another app (also on an engine that lets go
//   with no release event).
// - W2: let go 15 minutes after the last touch or key, or after the workout last came onto the screen; the next touch or
//   key takes it back, as does a tap on the iPhone's bar (Log's own too); a 5 minute rest never loses it; a repaint is
//   no touch. On Playwright's clock.
// - W3: never two locks or two requests at once; a grant that comes when the workout is off the screen is let go; the
//   lock's release event asks for nothing itself. A return or a touch during a request the engine then refuses asks once more.
// - W4: a refusal, a request that throws, or no navigator.wakeLock: no loop, no page error, asked again at the next paint.
// - W5: no workout open, nothing asked, whatever the owner does on Log; finish, discard, close and a workout the watch
//   ended let go; another day taking the workout's place keeps the one lock.
// - W6: no key stored, no call to the shell.
// The stand-in follows the browser: hiding the page releases every lock before visibilitychange, a request while hidden
// is refused, release() fires release once.
// FP136_PAGE=<file> runs the cases on another page text, to show which fail on an older page: never a pass of the spec.
const { boot, assert, run } = require('../lib/harness');

const PAGE = process.env.FP136_PAGE ? require('fs').readFileSync(process.env.FP136_PAGE, 'utf8') : null;
if (PAGE) { process.exitCode = 1; process.on('exit', () => console.error('  FP136_PAGE is set: the cases ran on ' + process.env.FP136_PAGE + ', not on this page')); }

// One case at a time: each starts its own browser.
let _chain = Promise.resolve();
function serial(name, fn) {
  const prev = _chain;
  let done;
  _chain = new Promise((r) => { done = r; });
  run(name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const J = JSON.stringify;
const MIN = 60000;

// __wl: req (requests made), max (most locks held at once), maxAsk (most requests in flight), held().
// Knobs: hold (requests wait for __wl.grant(), __wl.grantDead() (a lock let go before it is handed over) or __wl.refuse()), deny (refused), boom (request throws), mute (the engine
// lets go without a release event).
const WL = `(() => {
  const live = new Set(), waiting = [];
  const wl = window.__wl = { req: 0, max: 0, maxAsk: 0, hold: false, deny: false, boom: false, mute: false, rejections: 0,
    held: () => live.size, asking: () => waiting.length };
  const free = (w, quiet) => { if (w.released) return; live.delete(w); if (quiet) return; w.released = true; w.dispatchEvent(new Event('release')); };
  const mk = () => { const w = new EventTarget(); w.released = false; w.release = () => { free(w); return Promise.resolve(); };
    live.add(w); wl.max = Math.max(wl.max, live.size); return w; };
  const no = () => new DOMException('refused', 'NotAllowedError');
  wl.grant = () => { const p = waiting.shift(); p.ok(mk()); };
  wl.grantDead = () => { const p = waiting.shift(), w = mk(); free(w); p.ok(w); };
  wl.refuse = () => { const p = waiting.shift(); p.no(no()); };
  wl.letGo = () => { [...live].forEach((w) => free(w, wl.mute)); };
  const lock = { request: () => {
    wl.req++;
    if (wl.boom) throw no();
    if (wl.deny || document.visibilityState !== 'visible') return Promise.reject(no());
    if (!wl.hold) { wl.maxAsk = Math.max(wl.maxAsk, 1); return Promise.resolve(mk()); }
    return new Promise((ok, bad) => { waiting.push({ ok, no: bad }); wl.maxAsk = Math.max(wl.maxAsk, waiting.length); });
  } };
  Object.defineProperty(Navigator.prototype, 'wakeLock', { configurable: true, get: () => lock });
  let vis = 'visible';
  Object.defineProperty(Document.prototype, 'visibilityState', { configurable: true, get: () => vis });
  Object.defineProperty(Document.prototype, 'hidden', { configurable: true, get: () => vis === 'hidden' });
  window.__vis = (v) => { vis = v; if (v === 'hidden') wl.letGo(); document.dispatchEvent(new Event('visibilitychange')); };
  window.addEventListener('unhandledrejection', () => { wl.rejections++; });
  window.__start = () => { openDeckRunner('Push', true); };
})()`;

// The page as the phone runs it (native: the inert modes give it their flag).
const open = async (o) => {
  const app = await boot(Object.assign({ native: true, init: WL }, PAGE ? { html: PAGE } : {}, o || {}));
  await app.page.waitForTimeout(300);   // the boot's own later paints
  return app;
};
const ev = (app, f, a) => app.page.evaluate(f, a);
// After every promise the last step left (a request, its grant) has settled.
const st = (app) => ev(app, async () => {
  for (let i = 0; i < 12; i++) await Promise.resolve();
  return { held: __wl.held(), req: __wl.req, max: __wl.max, maxAsk: __wl.maxAsk, tab: currentTab, runner: !!runnerOpen };
});
const holds = async (app, n, what) => { const s = await st(app); assert(s.held === n, what + ': ' + n + ' held expected: ' + J(s)); return s; };
const step = async (app, f, n, what) => { await ev(app, f); return holds(app, n, what); };
const clean = async (app) => {
  const r = await ev(app, () => ({ rej: __wl.rejections, max: __wl.max, maxAsk: __wl.maxAsk }));
  assert(r.rej === 0 && app.errors.length === 0, 'no unhandled rejection, no page error: ' + J([r, app.errors]));
  assert(r.max <= 1 && r.maxAsk <= 1, 'never two locks or two requests at once: ' + J(r));
};
const kase = (name, fn, o) => serial(name, async () => {
  const app = await open(typeof o === 'function' ? o() : o);
  try { await fn(app); if (!o || !o.bare) await clean(app); } finally { await app.close(); }
});
// Playwright's clock, paused a little ahead of the page's now.
const pause = async (app) => {
  for (let k = 0; ; k++) {
    const t = await ev(app, () => Date.now());
    try { await app.page.clock.pauseAt(t + 200); return; } catch (e) { if (k >= 20 || !/past/.test(String(e && e.message))) throw e; }
  }
};
const after = (app, min) => app.page.clock.runFor(min * MIN);
// A finger (or a key) that lands on nothing: only the document's own listeners see it.
const touch = async (app) => { await app.page.mouse.move(2, 2); await app.page.mouse.down(); await app.page.mouse.up(); };

kase('W5: Log > Workout with no workout open asks for nothing: opened there, after a tab switch, its own sub-tab, a touch, a key, another app and back', async (app) => {
  await holds(app, 0, 'opened on Log');
  await step(app, () => { switchTab('progress'); switchTab('log'); }, 0, 'after Progress and back');
  await step(app, () => { switchLogSub('run'); switchLogSub('workout'); }, 0, 'Workout tapped again');
  await touch(app); await app.page.keyboard.press('Shift');
  await holds(app, 0, 'a touch and a key');
  await step(app, () => { __vis('hidden'); __vis('visible'); }, 0, 'another app and back');
  await step(app, () => { _dayTick(); }, 0, 'the minute tick');
  assert((await st(app)).req === 0, 'never asked: ' + J(await st(app)));
});

kase('W1: a workout started on Log, the tab the app opens on, holds one lock; it stays one through its sets and paints', async (app) => {
  await step(app, () => { __start(); }, 1, 'started');
  await ev(app, () => { runnerCompleteSet(); render(); paintRunner(); _dayTick(); });
  await touch(app); await app.page.keyboard.press('Shift');
  const s = await holds(app, 1, 'a set, paints, a tick, a touch and a key later');
  assert(s.req === 1, 'asked once: ' + J(s));
  const w6 = await ev(app, () => ({ keys: Array.from({ length: localStorage.length }, (_, i) => localStorage.key(i)).concat(Object.keys(sessionStorage)).filter((k) => /wake|awake/i.test(k)),
    calls: window.__fpShell ? __fpShell.calls.filter((c) => /wake|idle/i.test(JSON.stringify(c))).length : 0 }));
  assert(w6.keys.length === 0 && w6.calls === 0, 'W6: nothing stored, nothing sent to the shell: ' + J(w6));
});

kase('W1: the page\'s own tab bar: let go on Progress, Coach and Settings, taken back on Log, whatever Log\'s sub-tab', async (app) => {
  await step(app, () => { __start(); }, 1, 'started');
  for (const t of ['progress', 'coach', 'settings']) {
    await ev(app, (t) => { switchTab(t); }, t);
    await holds(app, 0, 'on ' + t);
    await step(app, () => { switchTab('log'); }, 1, 'back from ' + t);
  }
  await step(app, () => { switchLogSub('body'); }, 1, 'the workout still over Log > Body');
});

kase('W1: another app (or a lock) and back takes the lock again, every time', async (app) => {
  // by way of Progress, so a page that asks on a tab switch alone holds one here too and fails on the return
  await step(app, () => { __start(); switchTab('progress'); switchTab('log'); }, 1, 'a workout on the screen');
  const n = (await st(app)).req;
  for (let i = 0; i < 3; i++) {
    await step(app, () => { __vis('hidden'); }, 0, 'hidden');
    await step(app, () => { _dayTick(); paintRunner(); }, 0, 'a tick and a paint while hidden');
    await step(app, () => { __vis('visible'); }, 1, 'back, time ' + (i + 1));
  }
  const s = await st(app);
  assert(s.req === n + 3, 'one request each time, none while hidden: ' + J([n, s]));
});

kase('W1: an engine that lets go with no release event is asked again on the way back', async (app) => {
  await ev(app, () => { __wl.mute = true; });
  await step(app, () => { __start(); }, 1, 'started');
  await step(app, () => { __vis('hidden'); }, 0, 'hidden');
  await step(app, () => { __vis('visible'); }, 1, 'back');
});

kase('W1: a workout under way when the app closed: nothing at the boot, one lock after Resume', async (app) => {
  await ev(app, () => { __start(); runnerCompleteSet(); _flushRunnerDraft(); });
  await app.reload();
  await app.page.waitForTimeout(300);
  const s = await holds(app, 0, 'the boot offers Resume');
  assert(s.req === 0 && !s.runner, 'and asks for nothing: ' + J(s));
  await app.page.click('.kt-resume-cta');
  await holds(app, 1, 'resumed');
});

// Each way a workout ends; the wrist's end comes through the bridge's live message.
const ENDS = [
  ['finish', () => { runnerCompleteSet(); runnerFinishSession(); }],
  ['finish with nothing logged', () => { runnerFinishSession(); }],
  ['close', () => { closeDeckRunner(); }],
  ['discard', () => { runnerCompleteSet(); discardDeckRunner(); }],
  ['the watch ended it', () => { _onWatchLive(JSON.stringify({ dayName: 'Push', slot: 'Push', startedAt: Date.now(), reps: {}, weights: {}, ended: true })); }],
];
kase('W5: every way a workout ends lets go, and nothing asks after it', async (app) => {
  for (const [name, f] of ENDS) {
    await step(app, () => { __start(); }, 1, 'started for: ' + name);
    const n = (await st(app)).req;
    await ev(app, f);
    const s = await holds(app, 0, name);
    assert(!s.runner, name + ' closed the runner: ' + J(s));
    await touch(app);
    await step(app, () => { closeCompleteSheet(); render(); }, 0, 'after ' + name);
    assert((await st(app)).req === n, 'nothing asked after ' + name + ': ' + J([n, await st(app)]));
  }
});

kase('W3: another day taking the workout\'s place keeps the one lock', async (app) => {
  await step(app, () => { __start(); }, 1, 'Push');
  const s = await step(app, () => { openDeckRunner('Legs'); }, 1, 'Legs in its place');
  assert(s.runner && s.max === 1 && await ev(app, () => runnerSession.dayName) === 'Legs', 'Legs is open: ' + J(s));
});

kase('W3: one request in flight, however many paints, ticks and tab switches come during it', async (app) => {
  await ev(app, () => { __wl.hold = true; __start(); paintRunner(); render(); _dayTick(); switchTab('progress'); switchTab('log'); });
  let s = await holds(app, 0, 'not granted yet');
  assert(s.req === 1, 'one request: ' + J(s));
  s = await step(app, () => { __wl.grant(); }, 1, 'granted with the workout on the screen');
  assert(s.req === 1, 'and no other: ' + J(s));
});

kase('W3: a grant that comes when the workout is off the screen is let go at once (closed, another tab, hidden); the next workout asks afresh', async (app) => {
  await ev(app, () => { __wl.hold = true; });
  for (const [what, off, on] of [
    ['closed', () => { closeDeckRunner(); }, () => { __start(); }],
    ['another tab', () => { switchTab('progress'); }, () => { switchTab('log'); }],
    ['hidden', () => { __vis('hidden'); }, () => { __vis('visible'); }],
  ]) {
    await ev(app, () => { __start(); });
    assert(await ev(app, () => __wl.asking()) === 1, what + ': one request waits');
    await ev(app, off);
    await step(app, () => { __wl.grant(); }, 0, what + ', then granted');
    await ev(app, on);
    assert(await ev(app, () => __wl.asking()) === 1, what + ', back: asked afresh');
    await step(app, () => { __wl.grant(); }, 1, what + ', back and granted');
    await ev(app, () => { closeDeckRunner(); });
  }
});

kase('W3: hidden and back during one request: a refusal of it asks once more, and once only', async (app) => {
  await ev(app, () => { __wl.hold = true; __start(); __vis('hidden'); __vis('visible'); });
  let s = await holds(app, 0, 'still waiting');
  assert(s.req === 1, 'one request: ' + J(s));
  s = await step(app, () => { __wl.refuse(); }, 0, 'refused');
  assert(s.req === 2, 'the return asks once the refusal is in: ' + J(s));
  s = await step(app, () => { __wl.refuse(); }, 0, 'refused again');
  assert(s.req === 2, 'no loop: ' + J(s));
  await ev(app, () => { __wl.hold = false; paintRunner(); });
  await holds(app, 1, 'the next paint');
});

kase('W3: a touch during one request: a refusal of it asks once more; a lock handed over already let go is not taken for held', async (app) => {
  await ev(app, () => { __wl.hold = true; __start(); });
  await touch(app);
  let s = await holds(app, 0, 'still waiting');
  assert(s.req === 1, 'one request: ' + J(s));
  s = await step(app, () => { __wl.refuse(); }, 0, 'refused');
  assert(s.req === 2, 'the touch asks once the refusal is in: ' + J(s));
  s = await step(app, () => { __wl.grantDead(); }, 0, 'granted, already let go');
  assert(s.req === 2, 'nothing asked from it: ' + J(s));
  await ev(app, () => { paintRunner(); });
  await touch(app);
  s = await step(app, () => { __wl.grantDead(); }, 0, 'the same with a touch meanwhile');
  assert(s.req === 4, 'the touch asks again: ' + J(s));
  await ev(app, () => { __wl.refuse(); });
  await ev(app, () => { __wl.hold = false; paintRunner(); });
  await holds(app, 1, 'the next paint');
});

kase('W4: a refusal is not repeated by itself; the next paint asks, and the lock is held once the engine agrees', async (app) => {
  await ev(app, () => { __wl.deny = true; __start(); });
  await app.page.waitForTimeout(400);
  let s = await holds(app, 0, 'refused');
  const n = s.req;
  assert(n >= 1 && n <= 2, 'asked at the start and not in a loop: ' + J(s));   // a repaint of the runner's own may ask again
  await app.page.waitForTimeout(400);
  assert((await st(app)).req === n, 'left alone, it stays quiet: ' + J([n, await st(app)]));
  s = await step(app, () => { paintRunner(); }, 0, 'a paint');
  assert(s.req === n + 1, 'one request per paint: ' + J([n, s]));
  await ev(app, () => { __wl.deny = false; __wl.boom = true; paintRunner(); });
  s = await holds(app, 0, 'a request that throws');
  assert(await ev(app, () => document.getElementById('runner-root').style.display) === 'block', 'the workout is drawn all the same');
  await step(app, () => { __wl.boom = false; paintRunner(); }, 1, 'agreed');
});

for (const [name, js] of [
  ['no navigator.wakeLock', 'delete Navigator.prototype.wakeLock;'],
  ['navigator.wakeLock undefined', 'Object.defineProperty(Navigator.prototype, "wakeLock", { configurable: true, get: () => undefined });'],
]) {
  kase('W4: ' + name + ': the workout runs as before', async (app) => {
    const r = await ev(app, async () => {
      __start(); runnerCompleteSet(); __vis('hidden'); __vis('visible'); switchTab('progress'); switchTab('log'); _dayTick();
      const open = document.getElementById('runner-root').style.display;
      closeDeckRunner(); await new Promise((r) => setTimeout(r, 50));
      return { open, req: __wl.req };
    });
    assert(r.open === 'block' && r.req === 0, 'open, nothing asked: ' + J(r));
  }, { init: WL + ';' + js });
}

kase('W3: a lock the engine lets go of by itself (a low battery) asks for nothing from its own event; the next minute tick does', async (app) => {
  await pause(app);
  await step(app, () => { __start(); }, 1, 'started');
  const n = (await st(app)).req;
  const s = await step(app, () => { __wl.letGo(); }, 0, 'the engine let go');
  assert(s.req === n, 'nothing asked from the event: ' + J([n, s]));
  await after(app, 1.1);
  await holds(app, 1, 'the next minute tick');
}, { clock: {} });

kase('W2: a workout left alone lets go after 15 minutes, no sooner; a paint does not take it back, a touch does, then a key', async (app) => {
  await pause(app);
  await step(app, () => { __start(); }, 1, 'started');
  await after(app, 14.8);
  let s = await holds(app, 1, '14.8 minutes on');
  await after(app, 1.3);
  await holds(app, 0, '16.1 minutes on');
  s = await step(app, () => { paintRunner(); render(); _dayTick(); }, 0, 'a paint and a tick');
  await touch(app);
  await holds(app, 1, 'a touch');
  await after(app, 10);
  await app.page.keyboard.press('Shift');
  await after(app, 14.8);
  await holds(app, 1, '24.8 minutes after the touch, 14.8 after a key');
  await after(app, 1.3);
  await holds(app, 0, '16.1 after the key');
  await app.page.keyboard.press('Shift');
  await holds(app, 1, 'a key');
  await after(app, 16.1);
  await holds(app, 0, '16.1 after that');
  await step(app, () => { document.body.click(); }, 1, 'a click alone, as VoiceOver may send');
  await after(app, 16.1);
  await holds(app, 0, '16.1 after the click');
  await step(app, () => { document.body.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true })); }, 1, 'a finger that lands and scrolls, with no click');
}, { clock: {} });

kase('W2: a 5 minute rest never loses it, set after set', async (app) => {
  await pause(app);
  await step(app, () => { __start(); }, 1, 'started');
  for (let i = 0; i < 4; i++) {
    await touch(app);
    await after(app, 5);
    await holds(app, 1, 'rest ' + (i + 1));
  }
  const s = await st(app);
  assert(s.req === 1, 'one lock all along: ' + J(s));
}, { clock: {} });

kase('W2: coming back onto the screen counts as a touch: another app and back, another tab and back', async (app) => {
  await pause(app);
  await step(app, () => { __start(); }, 1, 'started');
  for (const [what, f] of [['another app', () => { __vis('hidden'); __vis('visible'); }], ['Progress', () => { switchTab('progress'); switchTab('log'); }]]) {
    await after(app, 16.1);
    await holds(app, 0, 'left alone');
    await step(app, f, 1, what + ' and back');
    await after(app, 14.8);
    await holds(app, 1, '14.8 minutes after ' + what);
  }
}, { clock: {} });

kase('W2: a clock set back does not stretch the 15 minutes', async (app) => {
  await pause(app);
  await step(app, () => { __start(); }, 1, 'started');
  // the phone's clock goes back a day (the page's timers run on)
  await ev(app, () => { const real = Date.now.bind(Date); Date.now = () => real() - 86400000; });
  await after(app, 1.1);
  await holds(app, 1, 'just after');
  await after(app, 16.1);
  await holds(app, 0, '17 minutes on');
}, { clock: {} });

kase('W1 on the iPhone\'s own tab bar (tabs): a bar tap away from Log lets go, one back to Log takes it, with no touch on the page; so does a tap while the workout had gone quiet, on Log itself too', async (app) => {
  await app.page.waitForFunction(() => window._fp && _fp.hello && _fp.tabs.mode, null, { timeout: 15000 });
  await pause(app);
  await step(app, () => { __start(); }, 1, 'started');
  // the shell's own steps run on timers, so the clock moves for each tap
  const tap = async (t) => { await ev(app, (t) => { __fpShell.tap(t); }, t); await app.page.clock.runFor(500); };
  await tap('progress'); await holds(app, 0, 'the bar to Progress');
  await tap('log'); await holds(app, 1, 'the bar back to Log');
  await after(app, 16.1);
  await holds(app, 0, 'left alone');
  await tap('coach'); await holds(app, 0, 'the bar to Coach');
  await tap('log');
  const s = await holds(app, 1, 'and back');
  assert(s.tab === 'log' && s.runner, 'the workout on Log: ' + J(s));
  await after(app, 16.1);
  await holds(app, 0, 'left alone again');
  await tap('log'); await holds(app, 1, 'Log tapped with Log in front');
}, { shell: 'tabs', clock: {} });
