// fp-spec: self-shelled
// 163: the native workout, the page's bridge to it (build 68), as 160 is for the Log: how it is declared, its two sizes and
// the tabs, a fall in the middle of a workout, a page that starts again under it, sheets over it, links, midnight, the watch.
// The workout is a layer: all of the screen over the native Log, or a small bar over the tab bar, on every tab.
// __glass (tests/lib/bridge.js) says what is on the glass at every frame.
const { assert, run } = require('../lib/harness');
const { ev, J, settle, pageBoot, ready } = require('../lib/bridge');
const { states, drive } = require('../lib/workout-states');

let _chain = Promise.resolve();
const only = process.env.FP163_ONLY ? new RegExp(process.env.FP163_ONLY) : null;
// FP163_PAGE=<file>: the cases on another page text, to see one fail on the code before its repair (then always exit 1).
const PAGE = process.env.FP163_PAGE ? require('fs').readFileSync(process.env.FP163_PAGE, 'utf8') : null;
if (PAGE) process.exitCode = 1;
function serial(name, fn) {
  if (only && !only.test(name)) { process.exitCode = 1; return; }
  const prev = _chain;
  let done;
  _chain = new Promise((r) => { done = r; });
  run('163 ' + name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const same = (what, got, want) => assert(J(got) === J(want), what + ':\n      ' + J(got) + '\n  not ' + J(want));
const STATES = states();
// A state of tests/lib/workout-states.js on a booted page (o: more of boot's, o.shell another shell).
async function using(name, fn, o) {
  o = o || {};
  const st = STATES[name];
  const app = await pageBoot(o.shell || 'tabs68', Object.assign({ clock: { time: new Date(st.now) } }, PAGE ? { html: PAGE } : {}, o, { seed: Object.assign({ kt_apikey: '' }, st.seed, o.seed || {}) }));
  try {
    await ready(app); await ev(app, () => { if (!localStorage.getItem('kt_apikey')) localStorage.removeItem('kt_apikey'); }); await drive(app.page, st.do); await settle(app);
    await fn(app, app.page);
    assert(!app.errors.length, name + ': no page error: ' + app.errors.join(' | '));
  } finally { await app.close(); }
}
// Where the glass is and what the page holds: the size and the tab, what is on the glass, whether the page's own deck was ever
// drawn in this document, and the workout itself.
const look = (app) => ev(app, () => { const s = __fpShell.state().scene, m = _wkThere() ? _wkModel(0) : null; return { size: s.workout, tab: s.selected, glass: __glass(), decks: window.__decks || 0, open: runnerOpen, state: m && m.state, count: m && m.count.text, at: m && m.at && m.at.lift + ' ' + m.at.set, ends: m && m.rest ? m.rest.ends : 0, total: m && m.rest ? m.rest.total : 0, ask: m && m.ask ? m.ask.lift + ' ' + m.ask.set : '' }; });
const calls = (app, from) => ev(app, (n) => __msgs(n, 'workout').filter((x) => x !== 'model'), from || 0);

// ── A page that starts again under it ──
serial('a reload in a rest: the workout stands as it stood, all of the screen, its rest and its question going on, never the page\'s own deck', () => using('record', async (app) => {
  const was = await look(app); same('before', [was.size, was.glass, was.at, was.total, was.ask], ['full', 'workout', 'Bench Press 1', 150, 'Bench Press 0']);
  await ev(app, () => _flushRunnerDraft()); await app.reload(); await ready(app); await settle(app);
  same('after', await look(app), was); same('taken over: nothing is presented again', await calls(app), []);
  const r = await ev(app, async () => { const r = _wkModel(0).rest, a = _wkAct('rest.skip', r.less.tap.value); await __w(20); return [a.ok, runnerResting, _wkSet({ id: 'log', lift: 'Bench Press', set: 1, count: '4', nonce: 'x' }).ok, runnerCompleted['Bench Press']]; });
  same('and goes on', r, [true, false, true, 2]);
}));
serial('a reload with the small bar on another tab, and with an extra set open', () => using('done', async (app) => {
  await ev(app, async () => { _wkAct('more:Bench Press'); await __w(20); await __fpShell.size('small'); await __fpShell.tap('progress'); await __w(60); });
  const was = await look(app); same('before', [was.size, was.tab, was.glass, was.at, was.count], ['small', 'progress', 'native+bar', 'Bench Press 4', '16 of 16 sets']);
  await ev(app, () => _flushRunnerDraft()); await app.reload(); await ready(app); await settle(app);
  same('after', await look(app), was);
}));
serial('a rest that ended while there was no page is over', () => using('record', async (app) => {
  await ev(app, () => _flushRunnerDraft()); await app.page.clock.fastForward(200000); await ev(app, () => { sessionStorage.setItem('fp_wk_at', sessionStorage.getItem('fp_wk_at').replace(/"ends":\d+/, '"ends":' + (Date.now() - 1000))); });
  await app.reload(); await ready(app); const r = await look(app); same('no rest, the next set', [r.open, r.at, r.total, r.size], [true, 'Bench Press 1', 0, 'full']);
}));
serial('after a start of the app itself it waits, the small bar with Resume; so does another workout than the one noted', async () => {
  // (as the next page starts: the one before writes its note as it goes)
  for (const how of ['sessionStorage.clear()', 'sessionStorage.setItem("fp_wk_at", sessionStorage.getItem("fp_wk_at").replace(/"id":[0-9]+/, \'"id":1\'))']) await using('record', async (app) => {
    await ev(app, () => _flushRunnerDraft()); await app.page.addInitScript('if (!sessionStorage.getItem("__once")) { ' + how + '; sessionStorage.setItem("__once", "1"); }');
    await app.reload(); await ready(app); await settle(app);
    const r = await look(app); same(how.slice(0, 22), [r.open, r.state, r.total, r.at], [false, 'waiting', 0, 'Bench Press 1']);
  });
});
serial('the piece gone meanwhile: the page\'s own deck, open on the same exercise with the same sets and the rest running', () => using('record', async (app) => {
  await ev(app, () => _flushRunnerDraft()); await app.page.addInitScript('window.__fpShellOff = ["workout"];'); await app.reload(); await ready(app); await settle(app, 200);
  same('the deck', await ev(app, () => [runnerOpen, __runs(), __glass(), runnerSession.exercises[runnerExIdx].name, runnerCompleted['Bench Press'], runnerResting, !!document.querySelector('#runner-root .kt-rest')]), [true, true, 'runner', 'Bench Press', 1, true, true]);
}));
