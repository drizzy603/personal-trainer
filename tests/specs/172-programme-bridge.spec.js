// fp-spec: self-shelled
// 172: the native programme, the page's bridge to it (build 69): a page that every native tab can hold, read by its key. Nothing of it is
// presented or taken away; here is how it is declared, which doors lead to it from Settings, Log and Progress, the page's own ways there,
// what its messages answer and refuse, what makes it read again, and every way it can go off. What it reads and does: specs 169 to 171.
const { assert, run } = require('../lib/harness');
const { ev, J, settle, withPage, off } = require('../lib/bridge');
const { day, lift, plan, session } = require('../lib/workout')('172 helpers');
const LOG_STATES = require('../lib/log-states').states();

let _chain = Promise.resolve();
const only = process.env.FP172_ONLY ? new RegExp(process.env.FP172_ONLY) : null;
// FP172_PAGE=<file>: the cases on another page text, to see one fail on the code before its repair (then always exit 1).
const PAGE = process.env.FP172_PAGE ? require('fs').readFileSync(process.env.FP172_PAGE, 'utf8') : null;
if (PAGE || only) process.exitCode = 1;
function serial(name, fn) {
  if (only && !only.test(name)) return;
  const prev = _chain; let done; _chain = new Promise((r) => { done = r; });
  run('172 ' + name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const same = (what, got, want) => assert(J(got) === J(want), what + ':\n      ' + J(got).slice(0, 1500) + '\n  not ' + J(want).slice(0, 1500));

// Week 3 of 12; Push on Monday and Thursday, Pull on Tuesday and Friday, an Arms day with nothing on it; one workout done yesterday.
const PUSH = (w) => [lift('Bench Press', 4, 6, 170 + w * 5, { isMain: true }), lift('Overhead Press', 3, 10, 95), lift('Triceps Pushdown', 3, 10, 50)];
const LOG = () => session(-1, { 'Bench Press': [[185, 6], [185, 5]], 'Arnold Press': [[35, 10]] });
const seed = (o) => plan(PUSH, Object.assign({ week: 3, seed: { kt_sessions: J([LOG()]), kt_weights: J({ 'Bench Press': 185, 'Arnold Press': 35 }), kt_apikey: '' }, edit: (r) => { r.startedAt = 0; r.weekPlan = ['Push', 'Pull', 'Rest', 'Push', 'Rest', 'Arms', 'Rest']; r.weeks.forEach((w) => { delete w.weekPlan; w.pull = [lift('Barbell Row', 4, 6, 135, { isMain: true }), lift('Barbell Curl', 3, 10, 50)]; w.arms = []; w.legs = []; w.bName = 'BASE'; }); } }, o || {}));
const on = (shell, fn, o) => withPage(shell, Object.assign({ seed: Object.assign(seed(), (o || {}).seed || {}) }, PAGE ? { html: PAGE } : {}, (o || {}).boot || {}), async (app) => {
  await ev(app, () => { if (!localStorage.getItem('kt_apikey')) localStorage.removeItem('kt_apikey'); });
  await fn(app); assert(!app.errors.length, 'no page error: ' + app.errors.join(' | '));
});
const call = (app, name, a) => ev(app, async ([name, a]) => { const r = await FPScreens.call(name, a); await __w(60); return r; }, [name, a]);
const no = async (app, name, a) => { const r = await call(app, name, a); return r.ok ? 'ok' : r.error; };
const go = (app, tab) => ev(app, async (tab) => { switchTab(tab); await __w(80); }, tab);
let N = 0; const act = (app, id, value, fields, nonce) => call(app, 'programme.act', Object.assign({ id, nonce: nonce || 'n' + (++N) }, value === undefined ? {} : { value }, fields ? { fields } : {}));
// The newest model of a tab as the iPhone holds it, and everything in one that leads somewhere.
const model = (app, tab) => ev(app, (tab) => { const m = __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === tab).pop(); return m ? JSON.parse(m[1].json) : null; }, tab);
const doors = (m) => { const out = []; (function walk(x) { if (Array.isArray(x)) x.forEach(walk); else if (x && typeof x === 'object') { if (x.page && /^pg:/.test(x.page)) out.push((x.id || '') + ' ' + x.page); if (typeof x.open === 'string') out.push('open ' + x.open); if (x.kind === 'web') out.push('web ' + x.id); Object.keys(x).forEach((k) => walk(x[k])); } })(m); return out; };
const sheet = (app) => ev(app, () => { const e = document.querySelector('.kt-sheet-overlay'); return e ? e.id : ''; });
const said = (app) => ev(app, () => { const c = __fpShell.of('toast').pop(); return c ? c.text || c.message || c.msg : ''; });

serial('hello names it to a binary that has it and to no other; it is never presented, dismissed or sent a model, and the switches take it out', async () => {
  const hello = (app) => ev(app, () => [__fpShell.of('hello')[0].screens.join(' '), _fpTabWanted('programme'), __fpShell.calls.filter((c) => /^(present|dismiss|model)$/.test(c[0]) && c[1].screen === 'programme').length]);
  const all = 'coachHome coach log workout progress settings';
  await on('tabs69', async (app) => { same('69', await hello(app), [all + ' programme tabs', true, 0]); for (const t of ['settings', 'progress', 'coach', 'log']) await go(app, t); same('after a round', (await hello(app))[2], 0); });
  await on('tabs69web', async (app) => same('off by the policy file', await hello(app), [all + ' programme tabs', false, 0])); await on('tabs68', async (app) => same('68', await hello(app), [all + ' tabs', false, 0]));
  await on('tabs69', async (app) => same('off in the page', await hello(app), [all + ' tabs', false, 0]), { boot: { init: off('FP_PROGRAMME') } }); await on('tabs69', async (app) => same('off on this iPhone', (await hello(app)).slice(1), [false, 0]), { seed: { kt_native_programme_off: '1' } });
});

serial('its doors: Routines and an empty day in Settings, the whole programme and a day to build on Log, a workout\u2019s Edit; without the piece each is the web\u2019s, and the models are build 68\u2019s to the byte', async () => {
  const all = async (app) => { const o = {}; for (const t of ['log', 'settings', 'progress']) { await go(app, t); o[t] = await model(app, t); } o.day = (await call(app, 'progress.read', { what: 'page', key: 'day:' + day(-1) })).page; await go(app, 'log'); o.week = (await call(app, 'log.read', { what: 'page', key: 'thisweek' })).page; o.pull = (await call(app, 'log.read', { what: 'page', key: 'workout:Pull' })).page; return o; };
  let with69, web, old; await on('tabs69', async (app) => { with69 = await all(app); }); await on('tabs69web', async (app) => { web = await all(app); }); await on('tabs68', async (app) => { old = await all(app); });
  const D = (o) => [doors(o.settings).filter((x) => /pg:|routines|build/.test(x)), [...new Set(doors(o.log).filter((x) => /pg:|programme|build/.test(x)))], doors(o.day).filter((x) => /pg:|edit/.test(x)), doors(o.week).filter((x) => /pg:|programme/.test(x)), doors(o.pull).filter((x) => /pg:|programme/.test(x))], K = LOG().id + ':' + day(-1);
  const got = D(with69); same('69: Settings, a workout, the week', [got[0], got[2], got[3]], [['programme.routines pg:plan', 'day.sat.build.arms pg:plan:3/Arms'], [' pg:log:' + K], [' pg:plan']]); assert(got[1].length && got[1].every((x) => /pg:plan:3\/(Push|Pull|Arms)$/.test(x)), 'Log: ' + J(got[1]));
  same('off: Settings, a workout, the week', [D(web)[0], D(web)[2], D(web)[3]], [['web programme.routines', 'web day.sat.build.arms'], ['open edit:session:' + K], ['open programme']]); assert(!J(web).includes('pg:'), 'none of its keys');
  const clean = (o) => { const x = JSON.parse(J(o)); ['log', 'settings', 'progress'].forEach((t) => { delete x[t].rev; delete x[t].boot; }); x.settings.sections.forEach((q) => { q.rows = q.rows.filter((r) => r.id !== 'about.programme'); }); x.settings.pages = x.settings.pages.filter((q) => q.id !== 'nativeprogramme'); return x; };
  same('68\u2019s to the byte', J(clean(web)), J(clean(old))); assert(with69.settings.logs >= 0 && web.settings.logs === undefined, 'Settings says when to read again, under the piece alone');
});

// What a door is without the piece: the screen of the web's behind it.
const web = (x) => {
  if (Array.isArray(x)) return x.map(web); if (!x || typeof x !== 'object') return x;
  const m = typeof x.page === 'string' && /^pg:(plan|log)(?::(?:\d+\/)?(.+))?$/.exec(x.page);
  if (m && x.kind === 'nav') { const y = Object.assign({}, x, { kind: 'web' }); delete y.page; return y; }
  return m ? { open: m[1] === 'log' ? 'edit:session:' + m[2] : m[2] ? 'build:' + m[2] : 'programme' } : Object.keys(x).reduce((o, k) => { o[k] = web(x[k]); return o; }, {});
};
serial('in every state of the Log\u2019s table the three tabs and every page behind them say with the piece what they say without it, but for where its doors lead, and nothing of them is left out', async () => {
  const bad = []; let pages = 0, found = 0;
  for (const name of Object.keys(LOG_STATES)) {
    const st = LOG_STATES[name];
    await withPage('tabs69', Object.assign({ clock: { time: new Date(st.now) }, seed: Object.assign({ kt_apikey: '' }, st.seed) }, PAGE ? { html: PAGE } : {}), async (app) => {
      const [on, off, out] = await ev(app, () => {
        if (!localStorage.getItem('kt_apikey')) localStorage.removeItem('kt_apikey');
        const out = [], said = _setFailed; window._setFailed = function (id, e, tab) { out.push(tab + ' ' + id + ' ' + e); return said.apply(this, arguments); }; Object.keys(_prgBad).forEach((k) => { delete _prgBad[k]; });   // a block that throws is left out, and said once a document
        const look = () => {
          const o = { log: _lgModel(0), progress: _progressModel(0), settings: _settingsModel(0) }, pages = {}, todo = [];
          const walk = (x) => { if (Array.isArray(x)) x.forEach(walk); else if (x && typeof x === 'object') { if (typeof x.page === 'string' && !(x.page in pages) && !/^pg:/.test(x.page)) { pages[x.page] = null; todo.push(x.page); } Object.values(x).forEach(walk); } };
          walk([o.log, o.progress]); while (todo.length && Object.keys(pages).length < 400) { const k = todo.shift(); pages[k] = _lgPage(k) || _prgPage(k); walk(pages[k]); }
          delete o.settings.logs; o.settings.sections.forEach((q) => { q.rows = q.rows.filter((r) => r.id !== 'about.programme'); }); o.settings.pages = o.settings.pages.filter((q) => q.id !== 'nativeprogramme');
          return JSON.parse(JSON.stringify(Object.assign(o, { pages })));
        };
        const a = look(); localStorage.setItem('kt_native_programme_off', '1'); const b = look(); localStorage.removeItem('kt_native_programme_off'); return [a, b, out];
      });
      if (out.length) bad.push(name + ': left out: ' + out.join('; '));
      pages += Object.keys(off.pages).length; found += doors(on).filter((x) => /pg:/.test(x)).length;
      const flat = (o) => { const out = {}; (function walk(x, at) { if (x && typeof x === 'object') Object.keys(x).forEach((k) => walk(x[k], at + '/' + k)); else out[at] = x; })(o, ''); return out; }, A = flat(web(on)), B = flat(off);
      const at = [...new Set(Object.keys(A).concat(Object.keys(B)))].find((k) => A[k] !== B[k]); if (at) bad.push(name + at + ': ' + J(A[at]) + ' not ' + J(B[at]));
    });
  }
  assert(!bad.length, bad.length + ' states differ:\n      ' + bad.join('\n      ')); assert(pages > 500 && found > 100, 'pages ' + pages + ', doors ' + found);
});

serial('the page\u2019s own ways there: a route in the tab that stands, no web sheet; with a sheet up, on a web tab and with it off the web\u2019s own', async () => {
  await on('tabs69', async (app) => {
    const way = (f, tab) => ev(app, async ([f, tab]) => { (0, eval)(f); await __w(80); const m = __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === tab).pop(), o = document.querySelector('.kt-sheet-overlay'), r = JSON.parse(m[1].json).route; return [r ? r.path : null, o ? o.id : '']; }, [f, tab]);
    for (const [tab, f, key] of [['log', 'openRoutines()', 'pg:plan'], ['log', 'openRoutines("Pull")', 'pg:plan:3/Pull'], ['progress', 'openProgrammeModal()', 'pg:plan'], ['settings', 'openBuildDay("Arms")', 'pg:plan:3/Arms'], ['settings', 'openRoutines()', 'pg:plan']]) {
      await go(app, tab); same(tab + ' ' + f, await way(f, tab), [[key], '']); if (/Arms/.test(f)) same('reached', await no(app, 'settings.page', { path: [key] }), 'ok'); same('it stands there', await no(app, 'programme.at', { key }), 'ok');
      await ev(app, (tab) => _fpPushModel(tab, true), tab); await settle(app); same(tab + ': the route is over', (await model(app, tab)).route || null, null); same('and gone', await no(app, 'programme.at', { key: '' }), 'ok');
    }
    same('unknown pages', [await no(app, 'settings.page', { path: ['pg:plan:13/Push'] }), await no(app, 'settings.page', { path: ['pg:log:1:2026-01-01'] }), await no(app, 'settings.page', { path: ['pg:plan:3/Push/Bench Press'] })], ['stale', 'stale', 'stale']);
    await ev(app, () => _setRouteTo(['storage'])); await call(app, 'programme.at', { key: 'pg:plan' }); await ev(app, () => _fpPushModel('settings', true)); same('a way to another place stays', (await model(app, 'settings')).route.path, ['storage']);
    await go(app, 'log'); await ev(app, async () => { openNextRound(); await __w(60); openRoutines(); await __w(60); }); assert(await ev(app, () => !!document.getElementById('routinesOverlay')), 'over a sheet of the page the web one'); await ev(app, () => document.querySelectorAll('.kt-sheet-overlay').forEach((e) => e.remove()));
    await go(app, 'coach'); await ev(app, async () => { openRoutines(); await __w(60); }); same('on the Coach', await sheet(app), 'routinesOverlay');
  });
  await on('tabs69', async (app) => { await go(app, 'progress'); await ev(app, async () => { openRoutines(); await __w(60); }); same('on a web tab', [await sheet(app), await no(app, 'programme.read', { what: 'plan' })], ['routinesOverlay', 'away']); }, { seed: { kt_native_progress_off: '1' } });
  await on('tabs69', async (app) => { await ev(app, async () => { switchTab('coach', { intent: 'chat' }); coachView = 'chat'; render(); await __w(80); }); assert(await ev(app, () => _fp.shown.coach === true), 'the chat is up'); await ev(app, async () => { openRoutines(); await __w(60); }); same('over the chat', [await sheet(app), await no(app, 'programme.read', { what: 'plan' })], ['routinesOverlay', 'away']); }, { seed: { kt_apikey: 'sk-ant-api03-test' } });
  await on('tabs69web', async (app) => { await ev(app, async () => { openRoutines(); await __w(60); }); same('off', await sheet(app), 'routinesOverlay'); });
});

serial('what it reads: the whole programme with the next round and an empty day, a lift, a list, a past workout; what it refuses', () => on('tabs69', async (app) => {
  const read = (what, key, o) => call(app, 'programme.read', Object.assign({ what, key }, o)), K = LOG().id + ':' + day(-1);
  let r = await read('plan', ''); same('the programme', [r.ok, r.plan.title, r.plan.lead, r.plan.weeks.length, r.plan.round, r.plan.empty.Arms.say, r.plan.empty.Arms.coach], [true, 'Your programme', 'Week 3 of 12', 12, { title: 'Your next 12 weeks', sub: 'The same days and exercises, from where you stand now', tap: { open: 'nextround' } }, 'Nothing on Arms yet.', undefined]);
  await ev(app, () => { localStorage.setItem('kt_apikey', 'sk-ant-api03-test'); }); same('with a key', (await read('plan')).plan.empty.Arms.coach, { title: 'Ask the Coach to build it', tap: { open: 'coach:Arms' } });
  same('an empty day with what was found for it since', (await read('plan', '', { fields: { Arms: 'Preacher Curl\nCable Crunch' } })).plan.empty.Arms.rows.map((x) => x.title).slice(-2), ['Cable Crunch', 'Preacher Curl']);   // the one it was offered anyway stands where it stood
  r = await read('lift', '3/Push/Bench Press', { fields: { load: '195' } }); same('a lift', [r.lift.title, r.lift.can, /^195 lb from week 3 on/.test(r.lift.say)], ['Bench Press', true, true]); r = await read('choose', 'swap:3/Push/Overhead Press', { text: 'zercher hold' }); same('a list', [r.choose.title, r.choose.make], ['Instead of Overhead Press', { id: 'zercher hold', title: 'Make \u201czercher hold\u201d your own exercise' }]);
  r = await read('log', K); same('a workout', r.log.lifts.map((x) => x.name), ['Bench Press', 'Arnold Press']); same('a lift for it', (await read('log', K, { text: 'Dips' })).log.sub, 'Set 1');
  same('refused', [await no(app, 'programme.read', { what: 'week', key: 'x' }), await no(app, 'programme.read', { what: 'lift' }), await no(app, 'programme.read', { what: 'lift', key: '3/Push/Bench Press', fields: 'x' }), await no(app, 'programme.read', { what: 'lift', key: '3/Push/Nothing' }), await no(app, 'programme.read', { what: 'log', key: '1:2026-01-01' }), await no(app, 'programme.at', {}), await no(app, 'programme.act', { id: 'off:3/Push/Bench Press' }), await no(app, 'programme.open', { id: 'nothing' }), await no(app, 'programme.open', {}), await no(app, 'programme.read', { what: 'choose', key: 'add:3/Push', text: 5 }), await no(app, 'programme.act', { id: 'save:3/Push/Bench Press', nonce: 'f', fields: 'x' }), await no(app, 'programme.act', { id: 5, nonce: 'g' }), await no(app, 'programme.act', { id: 'add:3/Pull', value: 5, nonce: 'h' })], ['bad-args', 'bad-args', 'bad-args', 'stale', 'stale', 'bad-args', 'bad-args', 'stale', 'bad-args', 'bad-args', 'bad-args', 'bad-args', 'bad-args']);
  same('a fault', await ev(app, async () => { const a = window._pgPlan, b = window._pgDo, bad = () => { throw new TypeError('quoting a name'); }; window._pgPlan = window._pgDo = bad; const out = [await FPScreens.call('programme.read', { what: 'plan' }), await FPScreens.call('programme.act', { id: 'off:3/Push/Bench Press', nonce: 'g' })]; window._pgPlan = a; window._pgDo = b; const log = localStorage.getItem('kt_err_log'); return [out, /programme: read plan failed \(TypeError\)/.test(log), /programme: act off failed \(TypeError\)/.test(log), /quoting/.test(log + localStorage.getItem('kt_wch_log'))]; }), [[{ ok: false, error: 'failed' }, { ok: false, error: 'failed' }], true, true, false]);
  await go(app, 'coach'); same('on the Coach', [await no(app, 'programme.read', { what: 'plan' }), await no(app, 'programme.act', { id: 'off:3/Push/Bench Press', nonce: 'a' }), await no(app, 'programme.at', { key: 'pg:plan' }), await no(app, 'programme.open', { id: 'nextround' }), await no(app, 'programme.at', { key: '' })], ['away', 'away', 'away', 'away', 'ok']);
}));

serial('what a press does is done before it answers; the iPhone says it, its Undo takes it back, and the tab says that there is something new to read', async () => {
  for (const tab of ['settings', 'log', 'progress']) await on('tabs69', async (app) => {
    await go(app, tab); await call(app, 'programme.at', { key: 'pg:plan' }); const was = await ev(app, () => localStorage.getItem('kt_routine')), stamp = async () => (await model(app, tab)).logs, n0 = await stamp();
    const a = await ev(app, async () => { const p = FPScreens.call('programme.act', { id: 'off:3/Push/Overhead Press', nonce: 'one' }); const r = await p; return [r, getCustomRoutine().weeks[2].push.length]; }); await settle(app, 80);
    same(tab + ': done', a, [{ ok: true }, 2]); same('said by the iPhone', await said(app), 'Overhead Press taken off Push from week 3 on'); const n1 = await stamp(); assert(n1 > n0, 'something new to read: ' + n0 + ' ' + n1);
    same('the same nonce does nothing', [await act(app, 'off:3/Push/Triceps Pushdown', undefined, null, 'one'), await ev(app, () => getCustomRoutine().weeks[2].push.length)], [{ ok: true }, 2]);
    await ev(app, async () => { await FPScreens.call('toast.undo', { id: __fpShell.of('toast').pop().undo }); await __w(80); }); same('undone', await ev(app, () => localStorage.getItem('kt_routine')), was); assert(await stamp() > n1, 'and new again');
  });
});
serial('one stay is one step for Restore previous programme, the next stay another; the question is the iPhone\u2019s; a second set is not taken out by the press that took the first', () => on('tabs69', async (app) => {
  await go(app, 'settings'); const main = () => ev(app, () => getCustomRoutine().weeks[2].push.map((r) => r.name + ' ' + r.weight).join(', ')), back = () => ev(app, () => lsGet('kt_routine_backup').weeks[2].push.map((r) => r.name + ' ' + r.weight).join(', ')), A = await main();
  await call(app, 'programme.at', { key: 'pg:plan' }); await act(app, 'save:3/Push/Bench Press', undefined, { load: '190' }); await act(app, 'save:3/Push/Bench Press', undefined, { load: '195' }); same('the step before the stay', await back(), A); const B = await main(); assert(/Bench Press 195/.test(B), B);
  await go(app, 'coach'); await call(app, 'programme.at', { key: '' }); await go(app, 'settings'); await call(app, 'programme.at', { key: 'pg:plan' }); await act(app, 'save:3/Push/Bench Press', undefined, { load: '200' }); same('the next stay\u2019s', await back(), B);
  same('asked', [await act(app, 'reset:3/Push'), (await ev(app, () => __fpShell.of('confirm').pop())).title], [{ ok: true }, 'Back to the coach\u2019s Push?']); await ev(app, async () => { await FPScreens.call('confirm', { id: __fpShell.of('confirm').pop().id, yes: true }); await __w(80); }); same('yes', await main(), A);
  const K = LOG().id + ':' + day(-1), sets = () => ev(app, () => getSessions()[0].exercises[0].reps.length); same('two quick ones', [(await act(app, `log.less:${K}/0/0`)).ok, (await act(app, `log.less:${K}/0/0`)).error, await sets()], [true, 'busy', 1]); same('anything else at once', [(await act(app, `log.set:${K}/0/0`, undefined, { count: '7' })).ok, await ev(app, () => getSessions()[0].exercises[0].reps.join())], [true, '7']);
  // one that was left out, with nothing typed: how many is asked for. One more set whose answer never came, pressed again with other numbers
  const L = await act(app, `log.lift:${K}`, 'Dips', {}); same('left out, and nothing typed', [L.error, L.field, L.text], ['invalid', 'count', 'Say how many reps you did.']);
  const last = await ev(app, (k) => _pgLog(k).lifts[0].sets[0].spoken, K); same('one more, twice', [(await act(app, `log.set:${K}/0/1`, undefined, { was: last })).ok, (await act(app, `log.set:${K}/0/1`, undefined, { count: '5', was: last })).error, await ev(app, () => getSessions()[0].exercises[0].reps.join())], [true, 'stale', '7,7']);
}));

serial('one number is one press, the newest twenty that went in are known; one that was refused may come again with its number', () => on('tabs69', async (app) => {
  await go(app, 'settings'); const load = () => ev(app, () => getCustomRoutine().weeks[2].push[0].weight), save = async (n, lb) => { const r = await act(app, 'save:3/Push/Bench Press', undefined, { load: String(lb) }, 'k' + n); return [r.ok ? 'ok' : r.error, await load()]; };
  same('refused, then put right', [await save(0, 'x'), await save(0, 190)], [['invalid', 185], ['ok', 190]]); for (let n = 1; n <= 20; n++) same('press ' + n, await save(n, 200 + n * 5), ['ok', 200 + n * 5]);
  same('the oldest of twenty again', await save(1, 205), ['ok', 300]); same('the one before it', await save(0, 190), ['ok', 190]);
}));
serial('the page\u2019s own screens: the next round, and the Coach for an empty day once there is a key; one at a time, and what comes up under the finger rests; with no programme there is nothing to open, but a past workout is still there', async () => {
  await on('tabs69', async (app) => {
    await go(app, 'settings'); same('two at once', await ev(app, async () => { let rests = 0; const was = window._tapRest; window._tapRest = function () { rests++; return was.apply(this, arguments); }; const r = [FPScreens.call('programme.open', { id: 'nextround' }), FPScreens.call('programme.open', { id: 'nextround' })], a = [(await r[0]).ok, (await r[1]).error]; await __w(80); window._tapRest = was; return a.concat(document.querySelectorAll('.kt-sheet-overlay').length, rests); }), [true, 'busy', 1, 1]);
    same('no key', await no(app, 'programme.open', { id: 'coach:Arms' }), 'stale');
    await ev(app, () => { document.querySelectorAll('.kt-sheet-overlay').forEach((e) => e.remove()); clearCustomRoutine(); render(); }); await settle(app);
    const K = LOG().id + ':' + day(-1); same('no programme', [await no(app, 'settings.page', { path: ['pg:plan'] }), await no(app, 'programme.read', { what: 'plan' }), await no(app, 'programme.open', { id: 'nextround' }), await no(app, 'settings.page', { path: ['pg:log:' + K] }), await no(app, 'programme.read', { what: 'log', key: K })], ['stale', 'stale', 'stale', 'ok', 'ok']);
    await ev(app, () => _fpPushModel('settings', true)); same('its row is the web\u2019s', (await model(app, 'settings')).sections.find((q) => q.id === 'programme').rows.filter((r) => r.id === 'programme.routines').map((r) => r.kind + ' ' + (r.page || '')), ['web ']);
  });
  await on('tabs69', async (app) => { await go(app, 'settings'); same('with a key', await no(app, 'programme.open', { id: 'coach:Arms' }), 'ok'); await settle(app, 250); same('the Coach, with the words to send', await ev(app, () => [currentTab, /^Build my Arms day: /.test(_fp.draft ? _fp.draft.text || String(_fp.draft) : (document.getElementById('coach-input') || {}).value || '')]), ['coach', true]);
    await go(app, 'settings'); same('the first of the days too, and no day there is not', [await no(app, 'programme.open', { id: 'coach:Nothing' }), await no(app, 'programme.open', { id: 'coach:Push' })], ['stale', 'ok']); await settle(app, 250); }, { seed: { kt_apikey: 'sk-ant-api03-test' } });
});

// Midnight over an open page: the day marked as today, and on a Sunday the week, are another. The tabs' models say that there is something new to read.
serial('midnight over an open page, on a Tuesday and on a Sunday: every tab says that there is something new to read', async () => {
  for (const [at, was, now] of [['2026-10-06T23:58:00', ['2026-10-06', 3], ['2026-10-07', 3]], ['2026-10-11T23:58:00', ['2026-10-11', 3], ['2026-10-12', 4]]]) for (const tab of ['settings', 'progress', 'log']) await on('tabs69', async (app) => {
    const look = async () => [await ev(app, () => [todayISO(), _pgPlan().now]), (await model(app, tab)).logs];
    await go(app, tab); const a = await look(); same(tab + ', before', a[0], was);
    await app.page.clock.runFor(5 * 60000); await ev(app, async () => { _dayTick(); }); await settle(app); const b = await look(); same(tab + ', after', b[0], now); assert(b[1] !== a[1], `${at}, ${tab}: the model says it: ${J([a, b])}`);
  }, { seed: { kt_week_monday: '2026-10-05', kt_sessions: J([Object.assign(LOG(), { date: '2026-10-05' })]) }, boot: { clock: { time: new Date(at) } } });   // a week moves on only once something was done in it
});

serial('off in the middle, by the shell or by this iPhone\u2019s switch: the doors are the web\u2019s at once, its messages answer off; the switch brings it back at once', () => on('tabs69', async (app) => {
  await go(app, 'settings'); const row = async () => { const r = (await model(app, 'settings')).sections.find((s) => s.id === 'programme').rows.find((x) => x.id === 'programme.routines'); return r.kind + ' ' + (r.page || ''); }; same('on', await row(), 'nav pg:plan');
  const page = () => no(app, 'settings.page', { path: ['pg:plan'] }); same('its page stands', await page(), 'ok');
  const flip = (v) => call(app, 'settings.act', { id: 'nativeprogramme.switch', value: v }); same('switched off', [await flip('off'), await row(), await no(app, 'programme.read', { what: 'plan' }), await ev(app, () => localStorage.getItem('kt_native_programme_off'))], [{ ok: true }, 'web ', 'off', '1']); same('and on', [await flip('on'), await row(), await no(app, 'programme.read', { what: 'plan' })], [{ ok: true }, 'nav pg:plan', 'ok']);
  await ev(app, async () => { await __fpShell.call('screens.off', { screen: 'programme', why: 'policy' }); await __w(80); }); same('no page of it while it is off', await page(), 'stale'); same('by the shell', [await row(), await no(app, 'programme.read', { what: 'plan' }), await no(app, 'programme.act', { id: 'off:3/Push/Bench Press', nonce: 'z' })], ['web ', 'off', 'off']); same('the tab stands', await ev(app, () => __glass()), 'native');
}));

// The Log's own model says nothing of the programme, so it stood as it was, and with it the page of the programme open there and the row that leads to it (29 Dec 2026, in the app).
for (const tab of ['log', 'progress']) serial('off in the middle with ' + (tab === 'log' ? 'the Log' : 'Progress') + ' in front: it is told, so that what is open there is read again', () => on('tabs69', async (app) => {
  await go(app, tab); const told = () => ev(app, (tab) => { const l = __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === tab); return [l.length, l.length && JSON.parse(l[l.length - 1][1].json).logs]; }, tab), row = async () => tab === 'log' ? doors((await call(app, 'log.read', { what: 'page', key: 'thisweek' })).page).filter((x) => /pg:plan|open programme/.test(x)).join() : '';
  const step = async (what, fn, door) => { const a = await told(); await ev(app, fn); await ev(app, () => __w(80)); const b = await told(); assert(b[0] === a[0] + 1 && b[1] > a[1], what + ': one new model, and another number in it: ' + J([a, b])); if (tab === 'log') same(what + ', the row', await row(), door); };
  const was = await row(), web = 'open programme'; if (tab === 'log') assert(/pg:plan/.test(was), was);
  await step('switched off', () => { _fpTabSwitch('programme', false); }, web); await step('and on', () => { _fpTabSwitch('programme', true); }, was);
  await step('by the shell', () => __fpShell.call('screens.off', { screen: 'programme', why: 'policy' }), web);
}));

serial('a page that starts again under it answers as before, with nothing to take over', () => on('tabs69', async (app) => {
  await go(app, 'log'); await call(app, 'programme.at', { key: 'pg:plan' }); await app.reload(); await app.page.waitForFunction(() => window._fp && _fp.hello && _fp.shown.log); await settle(app, 120);
  same('read again', [await no(app, 'programme.at', { key: 'pg:plan' }), await no(app, 'programme.read', { what: 'plan' })], ['ok', 'ok']); same('no word of it', await ev(app, () => __fpShell.calls.filter((c) => /^(present|dismiss|model)$/.test(c[0]) && c[1].screen === 'programme').length), 0);
}));

serial('About: its row, its page with the switch, and in the web Settings its row and sheet', async () => {
  await on('tabs69', async (app) => { await go(app, 'settings'); const m = await model(app, 'settings'), r = m.sections.find((s) => s.id === 'about').rows.find((x) => x.id === 'about.programme'), p = m.pages.find((x) => x.id === 'nativeprogramme'); same('the row', [r.title, r.value, r.sub, r.page], ['Native programme', 'On', undefined, 'nativeprogramme']); same('the page', [p.title, p.sections.map((s) => s.rows.map((x) => x.id).join(' ')).join(' ').includes('nativeprogramme.switch'), J(p).includes('The programme, drawn by the iPhone. The web programme shows whenever it is off.')], ['Native programme', true, true]); });
  await on('tabs69', async (app) => { await go(app, 'settings'); same('the web row', await ev(app, () => [document.querySelector('#fp-pg-row .settings-row-title').textContent, document.getElementById('fp-pg-pill').textContent]), ['Native programme', 'On']); await ev(app, async () => { document.getElementById('fp-pg-row').click(); await __w(120); }); same('its sheet', await ev(app, () => [document.getElementById('fpPgTitle').textContent, !!document.getElementById('fp-pg-switch')]), ['Native programme', true]); await ev(app, async () => { document.getElementById('fp-pg-switch').click(); await __w(80); }); same('switched', await ev(app, () => localStorage.getItem('kt_native_programme_off')), '1'); }, { seed: { kt_native_settings_off: '1' } });
  const dev = (nav, look, seed) => on('tabs69', async (app) => { await app.page.waitForFunction(() => currentTab === 'settings'); await settle(app, 250); await look(app); }, { seed: Object.assign({ kt_dev_nav: nav }, seed) });
  await dev('settings/pg:plan:3/Arms', async (app) => same('a tool\u2019s way to a day', (await model(app, 'settings')).route.path, ['pg:plan:3/Arms'])); await dev('settings/programme-sheet', async (app) => same('and to the sheet', await ev(app, () => !!document.getElementById('fpPgTitle')), true));
  await on('tabs68', async (app) => { await go(app, 'settings'); assert(!J(await model(app, 'settings')).includes('programme.switch') && !J(await model(app, 'settings')).includes('Native programme'), 'nothing of it under 68'); });
});
