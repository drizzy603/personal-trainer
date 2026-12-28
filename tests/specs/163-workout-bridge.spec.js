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
// A state of tests/lib/workout-states.js on a booted page (o: more of boot's, o.shell another shell, o.do other steps than its own).
async function using(name, fn, o) {
  o = o || {};
  const st = STATES[name];
  const app = await pageBoot(o.shell || 'tabs68', Object.assign({ clock: { time: new Date(st.now) } }, PAGE ? { html: PAGE } : {}, o, { seed: Object.assign({ kt_apikey: '' }, st.seed, o.seed || {}) }));
  try {
    await ready(app); await ev(app, () => { if (!localStorage.getItem('kt_apikey')) localStorage.removeItem('kt_apikey'); }); await drive(app.page, o.do || st.do); await settle(app);
    await fn(app, app.page);
    assert(!app.errors.length, name + ': no page error: ' + app.errors.join(' | '));
  } finally { await app.close(); }
}
// Where the glass is and what the page holds: the size and the tab, what is on the glass, whether the page's own deck was ever
// drawn in this document, and the workout itself.
const look = (app) => ev(app, () => { const s = __fpShell.state().scene, m = _wkThere() ? _wkModel(0) : null; return { size: s.workout, tab: s.selected, glass: __glass(), decks: window.__decks || 0, open: runnerOpen, state: m && m.state, count: m && m.count.text, at: m && m.at && m.at.lift + ' ' + m.at.set, ends: m && m.rest ? m.rest.ends : 0, total: m && m.rest ? m.rest.total : 0, ask: m && m.ask ? m.ask.lift + ' ' + m.ask.set : '' }; });
const calls = (app, from) => ev(app, (n) => __msgs(n, 'workout').filter((x) => x !== 'model'), from || 0);

const seen = (app, from) => ev(app, (n) => __seen.slice(n).map((x) => x[0]).join(' '), from || 0);
const mark = (app) => ev(app, () => ({ n: __n(), seen: __seen.length }));
const act = (app, id, value) => ev(app, async ([id, value]) => { const a = await FPScreens.call('workout.act', value === undefined ? { id } : { id, value }); await __w(60); return a; }, [id, value]);
const NONE = { do: [] };   // a state's day with no workout begun

// ── How it comes and goes ──
serial('hello names the seven pieces; with no workout the glass hears one dismiss and no model; Start on the native Log brings the model and one present, all of the screen, never an overview or the page\'s own deck; with nothing logged Discard asks nothing and it goes; the Log stands under it all the while', () => using('first', async (app) => {
  same('hello', await ev(app, () => __fpShell.of('hello').map((h) => h.screens)), [['coachHome', 'coach', 'log', 'workout', 'progress', 'settings', 'tabs']]);
  same('with none', await ev(app, () => __msgs(0, 'workout')), ['dismiss']);
  same('the Log', (await look(app)).glass, 'native');
  let m = await mark(app);
  same('Start', await ev(app, async () => { const a = await FPScreens.call('log.act', { id: 'start', value: 'Push' }); await __w(150); return a; }), { ok: true });
  let r = await look(app); same('open', [r.size, r.tab, r.glass, r.decks, r.open, r.state, r.at], ['full', 'log', 'workout', 0, true, 'open', 'Bench Press 0']);
  same('said', await calls(app, m.n), ['present']); same('the Log hears nothing', (await ev(app, (n) => __msgs(n), m.n)).filter((x) => x === 'present' || x === 'dismiss'), []);
  same('on the glass', await seen(app, m.seen), 'workout');
  m = await mark(app); same('Discard', await act(app, 'discard'), { ok: true }); await settle(app);
  r = await look(app); same('gone', [r.size, r.glass, r.decks, r.open, r.state], ['web', 'native', 0, false, null]);
  same('said', await calls(app, m.n), ['dismiss']); same('no question', await ev(app, () => __fpShell.of('confirm').length), 0); same('on the glass', await seen(app, m.seen), 'native');
}, NONE));
serial('made small by its arrow it stands over every tab, on a web one too, whose own room under it grows by the small bar; a tap makes it full again over the Log; the page\'s own move to another tab makes it small', () => using('record', async (app) => {
  const room = () => ev(app, () => [_wk.size, currentTab, getComputedStyle(document.documentElement).getPropertyValue('--fp-bar-up').trim(), document.documentElement.classList.contains('fp-under')]);
  same('full', await room(), ['full', 'log', '83px', true]);
  await ev(app, async () => { await __fpShell.size('small'); await __w(60); }); same('small', [(await look(app)).glass, await room()], ['native+bar', ['small', 'log', '139px', true]]);
  await ev(app, async () => { __fpShell.tap('progress'); await __w(80); }); same('over a web tab', [(await look(app)).glass, await room()], ['web+bar', ['small', 'progress', '139px', false]]);
  await ev(app, async () => { await __fpShell.size('full'); await __w(80); }); same('full again', [(await look(app)).glass, (await room()).slice(0, 2)], ['workout', ['full', 'log']]);
  await ev(app, async () => { switchTab('coach'); await __w(80); }); let r = await look(app); same('the page\'s own move', [r.size, r.tab, r.glass, (await room())[0]], ['small', 'coach', 'native+bar', 'small']);
  await ev(app, async () => { _wkAct('discard'); await __w(20); await FPScreens.call('confirm', { id: __fpShell.of('confirm').pop().id, yes: true }); await __w(80); });
  r = await look(app); same('thrown away from there', [r.size, r.tab, r.glass, (await room()).slice(1)], ['web', 'coach', 'native', ['coach', '83px', false]]); same('never the deck', r.decks, 0);
}, { seed: { kt_native_progress_off: '1' } }));
serial('the widget\'s link: none under way, today\'s begins, full; a small one is full over the Log, from any tab; a waiting one is open again, full; on the full one nothing moves', async () => {
  const link = (app) => ev(app, async () => { window._trovoOpen('trovo://start'); await __w(260); });
  await using('first', async (app) => { await link(app); const r = await look(app); same('none', [r.size, r.glass, r.state, r.at, r.decks], ['full', 'workout', 'open', 'Bench Press 0', 0]); }, NONE);
  await using('resting', async (app) => {
    await ev(app, async () => { await __fpShell.size('small'); __fpShell.tap('settings'); await __w(80); }); const was = await look(app); same('small', was.glass, 'native+bar');
    await ev(app, async () => { await __fpShell.select('log', 'deepLink'); }); await link(app); const r = await look(app); same('full', [r.size, r.tab, r.glass, r.at, r.ends, r.decks], ['full', 'log', 'workout', was.at, was.ends, 0]);
    const m = await mark(app); await link(app); same('again', [await look(app), await calls(app, m.n), await seen(app, m.seen)], [r, [], '']);
  });
  await using('waiting', async (app) => { let r = await look(app); same('waiting', [r.size, r.glass, r.state, r.open], ['small', 'native+bar', 'waiting', false]); await link(app); const q = await look(app); same('open', [q.size, q.glass, q.state, q.count, q.decks], ['full', 'workout', 'open', r.count, 0]); });
});
serial('finished, its summary stands where it stood; Done brings the Log on its day; made small, or left for another tab, the summary is done with', async () => {
  for (const how of ['done', 'small', 'tab']) await using('end', async (app) => {
    let r = await look(app); same('the summary', [r.size, r.glass, r.state, r.open, r.decks], ['full', 'workout', 'end', false, 0]);
    await ev(app, async (how) => { if (how === 'done') _wkAct('done'); else if (how === 'small') await __fpShell.size('small'); else switchTab('coach'); await __w(120); }, how);
    r = await look(app); same(how, [r.size, r.tab, r.glass, r.state, r.decks], ['web', how === 'tab' ? 'coach' : 'log', 'native', null, 0]);
    if (how !== 'tab') same('the day it was filed', await ev(app, () => { const R = __models().pop().route; return R && [R.place, R.day]; }), ['workout', '2026-12-21']);
  });
});

// ── A fall in the middle of it ──
// In a rest after a record: today's own deck stands there at once on the same exercise, with the same sets and the same clock,
// and is a deck that works; once it is back (the switch) the native one is, as it stood.
const FALLS = {
  'the policy file': (app) => ev(app, () => __fpShell.drop('workout', 'withdrawn')),
  'three failures': (app) => ev(app, () => __fpShell.drop('workout', 'failures')),
  'this iPhone\'s switch': (app) => ev(app, () => _fpTabSwitch('workout', false)),
  'a model that throws': (app) => ev(app, () => { window._wkModel = () => { throw new Error('odd'); }; paintRunner(); }),
  'the native Log\'s end': (app) => ev(app, () => __fpShell.drop('log', 'failures')),
  'the tab bar\'s end': (app) => ev(app, () => __fpShell.fallBack('failures')),
};
for (const how of Object.keys(FALLS)) serial('it falls in a rest: ' + how, () => using('record', async (app) => {
  const was = await look(app); await FALLS[how](app); await settle(app, 150);
  const deck = await ev(app, () => [runnerOpen, __runs(), runnerSession.exercises[runnerExIdx].name, runnerCompleted['Bench Press'], runnerResting, runnerRestEndsAt, currentTab, !!document.querySelector('#runner-root .kt-pr-hero')]);
  same('the deck', deck, [true, true, 'Bench Press', 1, true, was.ends, 'log', true]);
  same('on the glass', await ev(app, () => __fpShell.state().live ? __glass() : __runs() ? 'runner' : 'web'), 'runner');
  same('it works', await ev(app, async () => { runnerSkipRest(); await __w(20); runnerEngaged = true; paintRunner(); await __w(20); runnerCompleteSet(); await __w(20); return [runnerCompleted['Bench Press'], runnerResting]; }), [2, true]);
  // the stand-in's scene falls back a task before its first message: a frame can come between the two, and no more
  const bare = await ev(app, () => __seen.reduce((n, x, i) => x[0] === 'ground' ? Math.max(n, (__seen[i + 1] || [0, __frames])[1] - x[1]) : n, 0));
  assert(bare <= (/tab bar/.test(how) ? 2 : 0), 'empty for ' + bare + ' frames: ' + await seen(app));
}));
serial('switched off in Settings in the middle and on again, twice: today\'s deck on the Log meanwhile, then the small bar over Settings, as a thing that comes back by itself; its clock runs through all of it', () => using('record', async (app) => {
  const ends = (await look(app)).ends, go = (tab) => ev(app, async (tab) => { __fpShell.tap(tab); await __w(120); }, tab), flip = (on) => ev(app, async (on) => { _fpTabSwitch('workout', on); await __w(150); }, on);
  await ev(app, async () => { await __fpShell.size('small'); });
  for (let i = 0; i < 2; i++) {
    await go('settings'); await flip(false); let r = await look(app); same('off', [r.glass, r.size, r.open], ['native', 'web', true]);
    await go('log'); same('the deck', await ev(app, () => [__glass(), runnerResting, runnerRestEndsAt]), ['runner', true, ends]);
    await go('settings'); await flip(true); r = await look(app); same('on', [r.size, r.glass, r.tab, r.state, r.at, r.ends], ['small', 'native+bar', 'settings', 'open', 'Bench Press 1', ends]);
    await go('log'); same('back on the Log', (await look(app)).glass, 'native+bar');
  }
}));
serial('a present refused at Start: the page\'s own deck opens on that workout at once', () => using('first', async (app) => {
  await ev(app, async () => { const P = __fpShell.present; window.__lagNo = 1; __fpShell.refuse.present = 'not-ready: the shell is busy'; await FPScreens.call('log.act', { id: 'start', value: 'Push' }); await __w(200); delete __fpShell.refuse.present; });
  same('the deck', await ev(app, () => [runnerOpen, __runs(), __glass(), runnerSession.exercises[0].name, _fp.off.workout]), [true, true, 'runner', 'Bench Press', 'present']);
}, NONE));
serial('one that waits when the native workout is switched off: the Log\'s own page has its Resume again, which opens the page\'s deck; on again, the small bar has it', () => using('waiting', async (app) => {
  const float = () => ev(app, () => { const m = __models().pop(), p = m.places[0].pages.find((x) => x.id === m.today); return p.float ? p.float.title : null; });
  same('the bar has it', [(await look(app)).glass, await float()], ['native+bar', null]);
  await ev(app, async () => { _fpTabSwitch('workout', false); await __w(120); }); same('off', [(await look(app)).glass, await float()], ['native', 'Resume']);
  await ev(app, async () => { _fpTabSwitch('workout', true); await __w(120); }); same('on', [(await look(app)).glass, await float()], ['native+bar', null]);
  await ev(app, async () => { _fpTabSwitch('workout', false); await __w(120); await FPScreens.call('log.act', { id: 'resume' }); await __w(200); }); same('Resume', await ev(app, () => [runnerOpen, __runs(), __glass()]), [true, true, 'runner']);
}));

// ── Over it and under it ──
serial('the page\'s own sheets are visits over it: the cues, the numbers, a swap, one more exercise; put away, it stands as before, and what was saved is on it; never the deck, never the bare ground', () => using('record', async (app) => {
  const was = await look(app);
  for (const id of ['cues:Bench Press', 'edit:Bench Press', 'swap:Cable Fly', 'add']) {
    const m = await mark(app), r = await ev(app, async (id) => { const a = await FPScreens.call('workout.open', { id }); await __w(450); return [a, _fpSheetsNodes().length > 0, __glass(), document.documentElement.classList.contains('fp-under')]; }, id);
    same(id, r, [{ ok: true }, true, 'visit', true]);
    await ev(app, async () => { for (let i = 0; i < 2 && _fpSheetsOpen(); i++) { document.body.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true, cancelable: true })); await __w(450); } });
    same(id + ' put away', [await look(app), await seen(app, m.seen), await ev(app, () => _fpSheetsNodes().length)], [was, 'visit workout', 0]);
  }
  await ev(app, async () => { await FPScreens.call('workout.open', { id: 'edit:Cable Fly' }); await __w(450); const i = document.getElementById('runner-ex-sets-input'); i.focus(); i.value = '5'; i.dispatchEvent(new Event('input', { bubbles: true })); i.dispatchEvent(new Event('change', { bubbles: true })); saveRunnerExEdit(); await __w(450); });
  same('saved', await ev(app, () => { const m = _wkModel(0); return [__glass(), m.lifts.find((l) => l.lift === 'Cable Fly' || l.name === 'Cable Fly').sets.length, m.count.text, JSON.parse(localStorage.getItem('kt_runner_draft')).session.exercises.find((e) => e.name === 'Cable Fly').sets]; }), ['workout', 5, '1 of 18 sets', 5]);
}));
serial('what it says and asks: the shell\'s while it covers the page or a native tab does, the page\'s own on a web tab, whose toast stands over the small bar', () => using('first', async (app) => {
  const say = () => ev(app, async () => { const n = __fpShell.of('toast').length, c = __fpShell.of('confirm').length; showToast('said'); _ktConfirm({ title: 'Asked?', body: 'b', confirmLabel: 'Yes', onConfirm() {} }); await __w(60);
    const own = [...document.querySelectorAll('.kt-close-sheet')].filter((e) => /Asked\?/.test(e.textContent)), r = [__fpShell.of('toast').slice(n).map((t) => t.text), __toast(), __fpShell.of('confirm').slice(c).map((q) => q.title), own.length];
    own.forEach((e) => e.remove()); return r; });
  same('full', await say(), [['said'], '', ['Asked?'], 0]);
  await ev(app, async () => { await __fpShell.size('small'); }); same('small over the native Log', await say(), [['said'], '', ['Asked?'], 0]);
  await ev(app, async () => { __fpShell.tap('progress'); await __w(80); }); same('small over a web tab', await say(), [[], 'said', [], 1]);
  const t = await ev(app, () => { const r = document.getElementById('toast').getBoundingClientRect(); return [Math.round(innerHeight - r.bottom), parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--fp-bar-up'))]; });
  assert(t[1] === 139 && t[0] >= t[1], 'the toast over the small bar: ' + J(t));
}, { seed: { kt_native_progress_off: '1' } }));
serial('midnight over an open one: it goes on as it stood, the Log under it turns to the new day; finished then, it is filed on the day it was begun, and Done brings that day', () => using('record', async (app) => {
  const was = await look(app); await app.page.clock.fastForward(300000); await settle(app, 200);
  const r = await look(app), day = await ev(app, () => [todayISO(), __models().pop().today]); same('the new day', day, ['2026-12-22', '2026-12-22']);
  same('as it stood, its rest over', [r.size, r.glass, r.open, r.at, r.count, r.total], [was.size, was.glass, true, was.at, was.count, 0]);
  await ev(app, async () => { await FPScreens.call('workout.act', { id: 'finish' }); await __w(60); await FPScreens.call('confirm', { id: __fpShell.of('confirm').pop().id, yes: true }); await __w(100); });
  same('filed', await ev(app, () => [_wkModel(0).state, getSessions().slice(-1).concat(getSessions()[0]).map((x) => x.date).includes('2026-12-21')]), ['end', true]);
  await act(app, 'done'); same('its day', await ev(app, () => { const R = __models().pop().route; return [__glass(), R && R.day]; }), ['native', '2026-12-21']);
}, { clock: { time: new Date('2026-12-21T23:57:00') } }));
serial('the watch: a set logged there stands in it at once and the button is the watch\'s until it is taken over; one the watch has finished is gone from the glass, no deck, the Log under it', () => using('record', async (app) => {
  const wrist = (reps, more) => ev(app, async ([reps, more]) => { _onWatchLive(JSON.stringify(Object.assign({ dayName: _dayLabel('Push'), slot: 'Push', startedAt: runnerSession.startedAt, reps: { 'Bench Press': reps }, weights: { 'Bench Press': 195 } }, more))); await __w(100); }, [reps, more || {}]);
  const now = () => ev(app, () => { const m = _wkModel(0); return [m.count.text, m.button.title, m.lifts[0].sets.filter((x) => x.wrist).length]; });
  await wrist([4, 5]); same('a set of its own', await now(), ['2 of 16 sets', 'Take over from your watch', 1]);
  same('taken over', [await act(app, 'takeover'), (await now())[1].slice(0, 9)], [{ ok: true }, 'Log set 3']);
  await wrist([4, 5, 5], { ended: true }); await settle(app, 200); const r = await look(app); same('finished there', [r.size, r.glass, r.open, r.decks], ['web', 'native', false, 0]);
}));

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
