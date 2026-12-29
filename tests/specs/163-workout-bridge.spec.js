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

serial('the widget\'s link over a summary nobody put away: it goes, and the link does what it always does', async () => {
  const link = (app) => ev(app, async () => { window._trovoOpen('trovo://start'); await __w(320); });
  await using('end', async (app) => { await link(app); const r = await look(app); same('the same day: its log', [r.size, r.glass, r.state, r.open, await ev(app, () => !!_wk.end)], ['web', 'native', null, false, false]); });
  await using('end', async (app) => {   // Tuesday, Pull
    await app.page.clock.fastForward(20 * 3600000); await settle(app, 200); await ev(app, () => { _dayTick(); }); await link(app); const r = await look(app); same('the next day\'s workout', [r.size, r.glass, r.state, r.open, await ev(app, () => _wkModel(0).title)], ['full', 'workout', 'open', true, 'Pull day']);
  });
});
serial('the native workout goes while the summary stands: the Log has it, and the summary does not come back hours later', () => using('end', async (app) => {
  await ev(app, async () => { _fpTabSwitch('workout', false); await __w(150); }); let r = await look(app); same('gone', [r.glass, r.open, await ev(app, () => [!!_wk.end, getSessions().length])], ['native', false, [false, 3]]);
  await ev(app, async () => { _fpTabSwitch('workout', true); await __w(200); }); r = await look(app); same('on again', [r.size, r.glass, r.state], ['web', 'native', null]);
}));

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
  const t = await ev(app, async () => { const e = document.getElementById('toast'); await Promise.all(e.getAnimations().map((a) => a.finished.catch(() => 0))); const r = e.getBoundingClientRect();   // once it stands still
    return [Math.round(innerHeight - r.bottom), parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--fp-bar-up'))]; });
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

serial('a cold start by the link, the shell\'s answer to the Log later than the page waits: the page\'s own deck shows the open workout meanwhile, then the native one, on the same set', async () => {
  const st = STATES.waiting, app = await pageBoot('tabs68', Object.assign({ clock: { time: new Date(st.now) } }, PAGE ? { html: PAGE } : {}, { seed: st.seed, init: 'window.__fpShellHelloHold = true; window.__lag = (k) => (k === "present" ? 3500 : null);' }));
  try {
    await settle(app, 500); await ev(app, () => { _handleDeepLink('trovo://start'); }); await settle(app, 900); await ev(app, () => { __fpShellHelloGo(); }); await settle(app, 2300);
    same('late', await ev(app, () => [__form(), __glass(), runnerOpen, __runs(), Object.values(runnerCompleted).reduce((a, n) => a + n, 0)]), ['web', 'runner', true, true, 7]);
    await app.page.waitForFunction(() => __fpShell.state().scene.workout === 'full', null, { timeout: 12000 }); await settle(app, 700); const r = await look(app); same('and then', [r.size, r.glass, r.open, r.count, await ev(app, () => __runs())], ['full', 'workout', true, '7 of 16 sets', false]);
  } finally { await app.close(); }
});
serial('a slow start: the page\'s own deck, begun on the web Log before the shell had answered, stands until the native workout has come over it, on the same set', async () => {
  const st = STATES.first, app = await pageBoot('tabs68', Object.assign({ clock: { time: new Date(st.now) } }, PAGE ? { html: PAGE } : {}, { seed: st.seed, init: 'window.__fpShellHelloHold = true; window.__lag = (k) => (k === "present" ? 250 : null);' }));
  try {
    const t = await ev(app, async () => { for (let i = 0; i < 400 && __form() !== 'web'; i++) await __w(10); openDeckRunner('Push'); await __w(80); return [__form(), __glass(), runnerOpen]; });
    same('the deck', t, ['web', 'runner', true]);
    const m = await mark(app); await ev(app, () => { __fpShellHelloGo(); }); await app.page.waitForFunction(() => __fpShell.state().scene.workout === 'full', null, { timeout: 8000 }); await settle(app, 700);
    const s = await ev(app, (n) => __seen.slice(n).map((x, i, a) => [x[0], (a[i + 1] ? a[i + 1][1] : __frames) - x[1]]), m.seen); assert(s.every((x) => !/^ground/.test(x[0]) || x[1] <= 2) && s[s.length - 1][0] === 'workout', 'on the glass, with how many frames each: ' + J(s));
    const r = await look(app); same('the same workout', [r.size, r.open, r.at], ['full', true, 'Bench Press 0']);
  } finally { await app.close(); }
});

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
serial('the page went in a rest and comes back after its end: the record and the question went with the rest', () => using('record', async (app) => {
  await ev(app, () => _flushRunnerDraft()); await app.page.addInitScript('if (!sessionStorage.getItem("__once")) { sessionStorage.setItem("__once", "1"); sessionStorage.setItem("fp_wk_at", sessionStorage.getItem("fp_wk_at").replace(/"ends":[0-9]+/, \'"ends":1000\')); }');
  await app.reload(); await ready(app); await settle(app);
  same('the next set alone', await ev(app, () => { const m = _wkModel(1); return [m.at.lift + ' ' + m.at.set, m.rest ? 'rest' : '', m.button.title, m.record ? m.record.title : '', m.ask ? m.ask.lift : '', runnerRestEndsAt]; }), ['Bench Press 1', '', 'Log set 2', '', '', 0]);
}));
serial('the last set of all was logged before the page went: its question and its record still stand', () => using('done', async (app) => {
  const said = () => ev(app, () => { const m = _wkModel(1); return [m.button.title, m.record ? m.record.title : '', m.ask ? m.ask.lift + ' ' + m.ask.set : '']; }), was = await said(); same('before', [was[0], was[2]], ['Finish workout', 'Cable Fly 2']);
  await ev(app, () => _flushRunnerDraft()); await app.reload(); await ready(app); await settle(app); same('after', await said(), was);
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

// ── A walk at random ──
// Presses of what the model offers, sizes, tabs, sheets, questions and their answers, Undos, links, the watch, switches and
// reloads in any order, one into the other, over a shell that takes up to .3 s for every call (a leg in ten refuses the
// workout's present, and the Log's when that comes back in the same leg: without the Log there is no native workout). At every frame: never the bare ground once something has stood there, never the page's own deck while
// nothing has taken the native workout away. At rest after each leg: what the page's own state asks for is on the glass, in
// the size the shell has told, its model is the one that was sent last, the rest is one that can be, the draft on the disk
// is the workout. It walks FP163_LEGS=<n> legs, and on until it has seen every state; another walk: FP163_SEED=<n>.
const SEED = +process.env.FP163_SEED || 68, LEGS = +process.env.FP163_LEGS || 12;
const LEG = (app, seed) => ev(app, async (seed) => {
  let s = seed; const rnd = () => { s = (s + 0x6d2b79f5) >>> 0; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  const pick = (a) => a[Math.floor(rnd() * a.length)], TABS = ['log', 'log', 'progress', 'settings', 'coach'], call = (k, a) => FPScreens.call(k, a);
  const mod = () => { const w = __fpShell.state().scene; return w && w.workout !== 'web' && w.workoutModel || null; };   // what is drawn
  const press = (t) => t && call('workout.act', t.value === undefined ? { id: t.act } : { id: t.act, value: t.value });
  const at = (m) => m && m.at && { lift: m.at.lift, set: m.at.set };
  const DO = {
    tap: () => { const t = pick(TABS); return [t, () => __fpShell.tap(t)]; },
    page: () => { const t = pick(TABS); return [t, () => switchTab(t)]; },
    start: () => ['', () => call('log.act', { id: 'start', value: 'Push' })],
    other: () => ['', () => openDeckRunner('Pull')],
    main: () => ['', () => { const m = mod(); if (!m || !m.button) return; if (m.button.tap.act === 'log') return call('workout.set', Object.assign({ id: 'log', nonce: 'w' + s, count: m.at.count.text }, at(m))); return press(m.button.tap); }],
    rest: () => { const k = pick(['less', 'more']); return [k, () => { const m = mod(); if (m && m.rest) return press(m.rest[k].tap); }]; },
    effort: () => { const v = pick(['10', '8', '6']); return [v, () => { const m = mod(); if (m && m.ask) return call('workout.set', { id: 'effort', lift: m.ask.lift, set: m.ask.set, value: v }); }]; },
    numbers: () => { const w = pick(['95', '200', '0']); return [w, () => { const m = mod(); if (m && m.at) return call('workout.set', Object.assign({ id: 'numbers', load: w, count: '6' }, at(m))); }]; },
    fix: () => { const k = pick(['fix', 'remove']); return [k, () => { const m = mod(), l = m && m.lifts.filter((x) => x.sets.some((y) => y.state === 'done'))[0]; if (l) return call('workout.set', Object.assign({ id: k, lift: l.lift || l.name, set: 0, seen: l.sets.filter((y) => y.state === 'done').length }, k === 'fix' ? { load: '100', count: '7' } : {})); }]; },
    lift: () => { const v = pick(['go', 'skip', 'take', 'more', 'all']), n = Math.floor(rnd() * 5); return [v + n, () => { const m = mod(), l = m && m.lifts[n % m.lifts.length]; if (l) return call('workout.act', { id: v + ':' + (l.lift || l.name) }); }]; },
    size: () => { const z = pick(['full', 'full', 'small']); return [z, () => __fpShell.size(z)]; },
    open: () => { const v = pick(['add', 'cues', 'edit', 'swap']); return [v, () => { const m = mod(), l = m && m.lifts[0]; if (l) return call('workout.open', { id: v === 'add' ? v : v + ':' + (l.lift || l.name) }); }]; },
    esc: () => ['', () => document.body.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true, cancelable: true }))],
    end: () => { const v = pick(['finish', 'finish', 'discard', 'done']); return [v, () => call('workout.act', { id: v })]; },
    answer: () => { const yes = rnd() < 0.65; return [yes, () => { const q = __fpShell.of('confirm').pop(); if (q) return call('confirm', { id: q.id, yes }); }]; },
    undo: () => ['', () => { const t = __fpShell.of('toast').pop(); if (t && t.undo) return call('toast.undo', { id: t.undo }); }],
    link: () => ['', () => _handleDeepLink('trovo://start')],
    wrist: () => { const n = 1 + Math.floor(rnd() * 3), over = rnd() < 0.25; return [n + (over ? ' over' : ''), () => { if (runnerSession) _onWatchLive(JSON.stringify({ dayName: _dayLabel(runnerSession.dayName), slot: runnerSession.dayName, startedAt: runnerSession.startedAt, reps: { [runnerSession.exercises[0].name]: Array(n).fill(5) }, weights: {}, ended: over })); }]; },
    toast: () => ['', () => showToast('said')],
    render: () => ['', () => render()],
    turn: () => { const o = rnd() < 0.5; return [o, async () => { __fpShell.tap('settings'); for (let i = 0; i < 80 && currentTab !== 'settings'; i++) await __w(10); if (currentTab !== 'settings') return; if (o) window.__why = 'the switch'; _fpTabSwitch('workout', !o); }]; },   // where the switch is
  };
  const KIND = ['tap', 'tap', 'page', 'start', 'start', 'start', 'other', 'main', 'main', 'main', 'main', 'main', 'main', 'rest', 'effort', 'numbers', 'fix', 'fix', 'lift', 'lift', 'size', 'size', 'open', 'open', 'esc', 'esc', 'esc', 'end', 'end', 'answer', 'answer', 'answer', 'undo', 'link', 'wrist', 'toast', 'render', 'turn'];
  const refuses = rnd() < 0.1, trail = [refuses ? 'refuses' : 'takes'], bad = []; let from = window.__walked || 0, decks = window.__decks || 0;
  if (localStorage.getItem('kt_native_workout_off')) window.__why = 'the switch';
  if (refuses) { window.__why = 'refused'; __fpShell.refuse.present = 'off: refused by the walk'; }
  window.__lag = (k) => (/^(present|dismiss|model|sheets|selectTab)$/.test(k) ? Math.round(rnd() * 300) : null);
  const look = () => {
    for (; from < __seen.length; from++) {
      const g = __seen[from][0], next = __seen[from + 1], n = (next ? next[1] : __frames) - __seen[from][1];
      if (/^error/.test(g) || (/^ground/.test(g) && n > 2 && !__seen[from][4])) bad.push(g + ' for ' + n + ' frames at ' + __seen[from][2]);
    }
    if (!window.__why && (window.__decks || 0) > decks) bad.push('the page\'s own deck');
    decks = window.__decks || 0; window.__walked = from;
  };
  for (let i = 0; i < 10; i++) {
    const k = pick(KIND), d = DO[k](); trail.push(Math.round(performance.now()) + ' ' + k + (d[0] === '' ? '' : ':' + d[0]));
    try { await Promise.race([Promise.resolve(d[1]()), __w(5)]); } catch (e) { bad.push(k + ' threw ' + e); }
    look(); await __w(rnd() < 0.3 ? 0 : rnd() * 320);
  }
  await __w(1000); look(); delete __fpShell.refuse.present;
  const st = __fpShell.state(), sc = st.scene, rest = [], off = !!localStorage.getItem('kt_native_workout_off') || _fp.off.workout || _fp.off.log || '', there = _wkThere(), g = __glass(), sheets = _fpSheetsOpen();
  if ((sc.workout !== 'web') !== (there && !off)) rest.push('the workout is ' + sc.workout + ', there ' + there + ', off ' + off);
  if (sc.workout !== 'web' && _wk.size !== sc.workout) rest.push('its size here ' + _wk.size + ', on the glass ' + sc.workout);
  const up = currentTab === 'coach' ? _fpCoachMode() === 'native' : _fpUp(currentTab);
  const want = sc.workout === 'full' ? (sheets ? 'visit' : 'workout') : (off && runnerOpen && currentTab === 'log' ? 'runner' : !up ? 'web' : sheets ? 'visit' : 'native') + (sc.workout === 'small' ? '+bar' : '');
  if (g !== want) rest.push('on the glass ' + g + ', due ' + want);
  if (sc.workout !== 'web' && there) {
    const drop = (m) => { m = JSON.parse(JSON.stringify(m)); delete m.rev; delete m.show; return m; }, a = JSON.stringify(drop(sc.workoutModel)), b = JSON.stringify(drop(_wkModel(0)));
    if (a !== b) { let i = 0; while (a[i] === b[i]) i++; rest.push('its model: sent …' + a.slice(Math.max(0, i - 60), i + 60) + ', now …' + b.slice(Math.max(0, i - 60), i + 60)); }
    const m = _wkModel(0), n = m.lifts.reduce((t, l) => t + l.sets.filter((x) => x.state === 'done').length, 0);
    if (m.state === 'open') {
      if (m.rest && !(m.at && m.rest.ends > Date.now() - 2000 && m.rest.total > 0)) rest.push('a rest that leads nowhere: ' + JSON.stringify(m.rest).slice(0, 120));
      if (m.ask && !runnerCompleted[m.ask.lift]) rest.push('a question about no set');
      if (m.count.text.indexOf(n + ' of ') !== 0) rest.push('the count ' + m.count.text + ' of ' + n);
      _flushRunnerDraft(); const d = JSON.parse(localStorage.getItem('kt_runner_draft')); if (!d || JSON.stringify(d.completed || d.c) !== JSON.stringify(runnerCompleted)) rest.push('the draft: ' + (d ? Object.keys(d).join() : 'none'));
    }
  }
  if (sc.workout === 'web' && !there && localStorage.getItem('kt_runner_draft')) rest.push('a draft of nothing');
  if (!off) window.__why = '';
  return { bad: bad.concat(rest), trail, glass: __seen.map((x) => x[0] + '@' + x[2]).slice(-14), seen: __seen.map((x) => x[0]), reload: rnd() < 0.3 };
}, seed);
serial('a walk at random over everything it offers: the glass is never empty and never the page\'s own deck, and at rest it shows what the page holds', async () => {
  const saw = {}, all = () => ['native', 'workout', 'visit', 'native+bar', 'runner'].every((g) => saw[g]);
  await using('first', async (app) => {
    for (let leg = 0; leg < LEGS || (leg < 60 && !all()); leg++) {
      const r = await LEG(app, SEED * 1000 + leg);
      assert(!r.bad.length, 'seed ' + SEED + ', leg ' + leg + ': ' + r.bad.join('\n      ') + '\n  ' + r.trail.join(' | ') + '\n  ' + r.glass.join(' '));
      r.seen.forEach((g) => { saw[g] = 1; });
      if (r.reload) { await app.reload(); await ready(app); await settle(app, 250); }
    }
  }, NONE);
  assert(all(), 'it saw them all: ' + J(saw));
});
