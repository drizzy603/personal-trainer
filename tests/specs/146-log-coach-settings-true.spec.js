// 146: Log, Coach and Settings say what is so (rows L1 to L16). Each case is a screen the owner can open, read as it
// stands there, that said something else than the log, the plan and the clock hold on the page before it (web
// 20261223-68):
// - L1: with no programme there is no week: not over Log, on Coach, in the chat, in Settings, nor for the coach.
// - L2: before week 1's Monday every heading says when it starts; week 1's note is week 1's.
// - L3: Settings names the week and its block, no share of a programme whose week is still under way.
// - L4: a finished day has no advice for before it on the coach's card, with a key or without.
// - L5: a rest day on which something was done says so, on its headline and on the card.
// - L6: Run says the run logged on a day that planned none.
// - L7: the next run is read from its own week.
// - L8: a set round held by a workout under way starts when that is saved, not on a Monday gone by.
// - L9: a card put away stays away until tomorrow.
// - L10: a strip says what is on the log now.
// - L11: a body goal starts where it was set.
// - L12: the Health card names Apple Health, and the day when it is not today.
// - L13: one figure for how long a day takes.
// - L14: a refusal wears the error look.
// - L15, L16: the empty space's promise; an activity's intensity by its own name.
// FP146_PAGE=<file> runs the cases on another page text, to show which fail on an older page; FP146_ONLY=<regex> runs
// some of them: neither is ever a pass of the spec.
const { boot, assert, run, SEED } = require('../lib/harness');

const PAGE = process.env.FP146_PAGE ? require('fs').readFileSync(process.env.FP146_PAGE, 'utf8') : null;
const ONLY = process.env.FP146_ONLY ? new RegExp(process.env.FP146_ONLY) : null;
if (PAGE || ONLY) { process.exitCode = 1; process.on('exit', () => console.error('  FP146_PAGE or FP146_ONLY is set: not a pass of spec 146')); }

// One case at a time: each starts its own browser.
let _chain = Promise.resolve();
function serial(name, fn) {
  if (ONLY && !ONLY.test(name)) return;
  const prev = _chain;
  let done;
  _chain = new Promise((r) => { done = r; });
  run(name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const J = JSON.stringify;
const eq = (got, want, what) => assert(J(got) === J(want), what + ': ' + J(got) + ', not ' + J(want));

// ── Days: the page's clock is set, so a case is the same on any day it runs ──
const at = (iso, h, m) => new Date(iso + 'T' + String(h === undefined ? 10 : h).padStart(2, '0') + ':' + String(m || 0).padStart(2, '0') + ':00');
const isoOf = (d) => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
const add = (iso, n) => { const d = at(iso, 12); d.setDate(d.getDate() + n); return isoOf(d); };
const MON = '2026-12-14', TUE = add(MON, 1), WED = add(MON, 2), THU = add(MON, 3), FRI = add(MON, 4), SAT = add(MON, 5), SUN = add(MON, 6);

// ── Logs ─────────────────────────────────────────────────────────────────────
let _id = 0;
const sess = (date, type, lifts, o) => Object.assign({ id: at(date, 18).getTime() + (++_id), date, type: type || 'Push', week: 5, note: '', prs: [],
  exercises: Object.keys(lifts || { 'Bench Press': [[185, 8], [185, 8]] }).map((name) => { const s = (lifts || { 'Bench Press': [[185, 8], [185, 8]] })[name];
    return { name, sets: s.length, reps: s.map((x) => x[1]), weight: Math.max(...s.map((x) => x[0])), weightLog: s.map((x) => x[0]), rpe: 8 }; }) }, o || {});
const jog = (date, km, time, o) => Object.assign({ id: at(date, 7).getTime() + (++_id), date, distance: km, time, type: 'easy', note: '' }, o || {});
const sport = (date, type, data, o) => Object.assign({ id: at(date, 12).getTime() + (++_id), date, type, duration: 60, data: data || {}, notes: '' }, o || {});
const newest = (a) => a.slice().sort((x, y) => (x.date < y.date ? 1 : -1));

// The demo programme (12 weeks) on the days given, in week o.week since the Monday o.monday.
function plan(o = {}) {
  const r = JSON.parse(SEED.kt_routine);
  r.weekPlan = o.days || ['Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest', 'Rest'];
  r.weeks.forEach((w) => { delete w.weekPlan; delete w.wkNote; w.runs = {}; w.sports = {}; });
  if (o.edit) o.edit(r);
  return Object.assign({ kt_routine: J(r), kt_week: String(o.week || 6), kt_week_monday: o.monday || MON, kt_streak_seeded: '1', kt_sessions: '[]', kt_prs: '{}', kt_runs: '[]', kt_sports: '[]', kt_bw: '[]' }, o.seed || {});
}
const none = (seed) => Object.assign(plan({ week: 1 }), { kt_routine: 'null' }, seed || {});
const store = (o) => { const out = {}; Object.keys(o).forEach((k) => { out[k] = typeof o[k] === 'string' ? o[k] : J(o[k]); }); return out; };

// ── The page ─────────────────────────────────────────────────────────────────
async function open(opts = {}) {
  const now = opts.now || at(WED);
  const app = await boot(Object.assign(PAGE ? { html: PAGE } : {}, opts, { seed: Object.assign({}, opts.seed || {}), clock: { time: now } }));
  const p = app.page, S = '#screen ';
  p.setDefaultTimeout(5000);
  app.tab = (t) => p.click('.tab[data-tab="' + t + '"]');
  app.sub = (t) => p.click('.log-subtab:text-is("' + t + '")');
  app.btn = (t) => p.click(S + 'button:has-text("' + t + '")');
  app.head = () => p.$eval(S + '.kt-meta-label', (e) => e.textContent.trim());
  app.has = async (sel) => !!(await p.$(sel));
  app.words = (sel) => p.$eval(sel, (e) => e.textContent.replace(/\s+/g, ' ').trim());
  // the headline's two lines and the text under it
  app.hero = () => p.evaluate(() => {
    const h = document.querySelector('#screen .kt-hero-headline'), two = h.querySelector('.kt-line2'), b = document.querySelector('#screen .kt-hero-body');
    return [h.textContent.slice(0, h.textContent.length - two.textContent.length), two.textContent, b.textContent.trim()];
  });
  // the coach's card: its words and its buttons' (null when it is not there)
  app.card = () => p.evaluate(() => {
    const c = document.querySelector('#screen .kt-coach-card'), e = document.querySelector('#screen .kt-coach-empty');
    return c ? [c.querySelector('.kt-coach-msg').textContent, [...c.querySelectorAll('.kt-coach-btn')].map((b) => b.textContent)] : e ? e.textContent : null;
  });
  app.toast = () => p.evaluate(() => { const t = document.getElementById('toast'); return [t.textContent, /--red/.test(t.style.background)]; });
  app.get = (k) => p.evaluate((k) => { try { return JSON.parse(localStorage.getItem(k)); } catch (e) { return localStorage.getItem(k); } }, k);
  app.wait = (ms) => p.waitForTimeout(ms);
  return app;
}
async function using(opts, fn) {
  const app = await open(opts);
  try { await fn(app, app.page); assert(!app.errors.length, 'no page error: ' + app.errors.join(' | ')); } finally { await app.close(); }
}
const wk = (n) => add(MON, 7 * n);   // the Monday n weeks from this one
const KEY = { kt_apikey: 'sk-ant-test' };
const DONE = ' is done for today. Eat well and get some sleep \u2014 recovery is part of the work.';

// ── L1. No programme, no week ────────────────────────────────────────────────
const settingsTop = async (app) => { await app.tab('settings'); return app.words('#screen .profile-meta'); };
const chatMeta = (p) => p.evaluate(() => { switchTab('coach', { intent: 'chat' }); coachView = 'chat'; render(); const e = document.querySelector('#screen .coach-head-meta'); return [e ? e.textContent : null, _coachHeadModel().meta]; });
serial('L1: with no programme no line names a week, whatever number was left behind', async () => {
  for (const week of ['1', '7']) await using({ seed: none({ kt_week: week }) }, async (app, p) => {
    const heads = [];
    for (const t of ['Workout', 'Run', 'Body', '+']) { await app.sub(t); heads.push(await app.head()); }
    eq(heads, Array(4).fill('WED \u00b7 DEC 16'), 'Log');
    await app.tab('coach'); eq(await app.head(), 'COACH', 'Coach');
    eq(await p.evaluate(() => _coachHomeModel(1).meta.label), 'COACH', 'the native Coach');
    eq(await settingsTop(app), 'No programme yet \u00b7 tap to set name', 'Settings');
    eq(await p.evaluate(() => _settingsModel(1).sections[0].rows[0].sub), 'No programme yet \u00b7 tap to set name', 'the native Settings');
  });
  await using({ seed: none(Object.assign({ kt_user_name: 'Ana' }, KEY)) }, async (app, p) => {
    eq(await settingsTop(app), 'No programme yet', 'with a name');
    eq(await chatMeta(p), [null, null], 'the chat');
    const told = await p.evaluate(() => buildSystemPrompt());
    assert(told.indexOf('PROGRAMME WEEK') < 0 && told.indexOf('PROGRAMME: none yet') > 0, 'the coach: ' + (told.match(/^PROGRAMME.*$/m) || [''])[0].slice(0, 200));
  });
});

// ── L2. Before the start ─────────────────────────────────────────────────────
const ahead = (seed) => plan({ week: 1, monday: wk(1), edit: (r) => { r.weeks[0].wkNote = 'Learn the movements.'; }, seed: seed || {} });
serial('L2: before week 1 every heading says when it starts', async () => {
  await using({ now: at(THU), seed: ahead() }, async (app, p) => {
    eq([await app.head(), (await app.hero())[2].replace(/^.*before then\. ?/, '')], ['THU \u00b7 STARTS MON', 'Week 1: Learn the movements.'], 'Today, and week 1\u2019s own note');
    await app.tab('coach'); eq(await app.head(), 'COACH \u00b7 STARTS MON', 'Coach');
    eq(await settingsTop(app), 'Week 1 starts Monday', 'Settings');
    eq(await p.evaluate(() => _settingsModel(1).sections[0].rows[0].sub), 'Week 1 starts Monday', 'the native Settings');
    eq(await p.evaluate(() => { localStorage.setItem('kt_apikey', 'sk-ant-test'); return _coachHeadModel().meta; }), 'WK 01 \u00b7 STARTS MON', 'the chat, as before');
  });
  await using({ now: at(SUN), seed: ahead() }, async (app) => eq(await settingsTop(app), 'Week 1 starts tomorrow', 'on the Sunday'));
  await using({ now: at(MON), seed: plan({ week: 1, edit: (r) => { r.weeks[0].wkNote = 'Learn the movements.'; } }) }, async (app) => {
    eq([await app.head(), (await app.hero())[2].slice(-32)], ['MON \u00b7 WK 01 / 12', ' This week: Learn the movements.'], 'begun: this week\u2019s');
    eq(await settingsTop(app), 'Week 1 of 12 \u00b7 BASE', 'Settings');
    await app.tab('coach'); eq(await app.head(), 'COACH \u00b7 WK 01 / 12 \u00b7 BASE', 'Coach');
  });
});

// ── L3. The week in Settings ─────────────────────────────────────────────────
serial('L3: Settings names the week and its block, and calls no programme whole while its last week is under way', async () => {
  await using({ seed: plan({}) }, async (app) => eq(await settingsTop(app), 'Week 6 of 12 \u00b7 BUILD', 'mid-way'));
  await using({ now: at(MON), seed: plan({ week: 12, seed: { kt_final_since: MON } }) }, async (app) => eq(await settingsTop(app), 'Week 12 of 12 \u00b7 DELOAD', 'the first day of the last week'));
});

// ── L4. A finished day's card ────────────────────────────────────────────────
const RUNS = (r) => r.weeks.forEach((w, i) => { w.runs = { Mon: { type: 'long', km: 10 + i }, Wed: { type: 'tempo', km: 6 } }; });
const PULL = sess(WED, 'Pull', { 'Barbell Row': [[150, 8], [150, 8]] }, { week: 6 });
serial('L4: a finished lift day\u2019s card is done with it; its workout deleted, the advice is back', () => using({ now: at(WED, 18), seed: plan({ seed: store({ kt_sessions: [PULL] }) }) }, async (app, p) => {
  eq(await app.card(), ['Pull' + DONE, ['Got it']], 'done');
  await p.evaluate(() => { lsSet('kt_sessions', []); render(); });
  const c = await app.card();
  assert(/^Barbell Row is the main lift\./.test(c[0]) && c[1].join() === 'Got it,Adjust target', 'to do again: ' + J(c));
}));
serial('L4: the day by the name it was logged under; another day\u2019s workout leaves today\u2019s to do', async () => {
  const named = (r) => { r.dayNames = { Pull: 'Back + Biceps' }; };
  await using({ now: at(WED, 18), seed: plan({ edit: named, seed: store({ kt_sessions: [Object.assign({}, PULL, { label: 'Back + Biceps' })] }) }) }, async (app) => eq((await app.card())[0], 'Back + Biceps' + DONE, 'renamed'));
  await using({ now: at(WED, 18), seed: plan({ seed: store({ kt_sessions: [sess(WED, 'Legs', null, { week: 6 })] }) }) }, async (app) => assert(/^Barbell Row is the main lift\./.test((await app.card())[0]), 'Legs done on Pull\u2019s day: ' + J(await app.card())));
});
// with a key the note is the coach's, fetched before the workout; none is asked for once the day is done
const API = `(function(){ window.__asked = 0; const real = window.fetch; window.fetch = (u, o) => { if (!/anthropic/.test(String(u))) return real(u, o); window.__asked++;
  return Promise.resolve(new Response(JSON.stringify({ content: [{ type: 'text', text: '{"message":"Row heavy today.","actions":[{"label":"Got it","primary":false},{"label":"Adjust target","primary":true}]}' }] }), { status: 200, headers: { 'content-type': 'application/json' } })); }; })();`;
serial('L4: with a key too: the note of the morning goes with the workout, and none is asked for on a day that is done', async () => {
  await using({ init: API, seed: plan({ seed: KEY }) }, async (app, p) => {
    await p.waitForFunction(() => /Row heavy/.test(document.querySelector('#screen .kt-coach-msg').textContent));
    await p.evaluate((s) => { lsSet('kt_sessions', [s]); invalidateCoachCard(); render(); }, PULL);
    eq(await app.card(), ['Pull' + DONE, ['Got it']], 'after it');
    await app.wait(300); eq(await p.evaluate(() => window.__asked), 1, 'asked once');
  });
  await using({ init: API, now: at(WED, 18), seed: plan({ seed: Object.assign(store({ kt_sessions: [PULL] }), KEY) }) }, async (app, p) => {
    await app.wait(300); eq([await app.card(), await p.evaluate(() => window.__asked)], [['Pull' + DONE, ['Got it']], 0], 'opened after the workout');
    await p.evaluate(() => { lsSet('kt_sessions', []); invalidateCoachCard(); render(); });
    await p.waitForFunction(() => /Row heavy/.test(document.querySelector('#screen .kt-coach-msg').textContent));
  });
  await using({ init: API, seed: plan({ days: ['Push', 'Rest', 'Run', 'Rest', 'Legs', 'Rest', 'Rest'], edit: RUNS, seed: KEY }) }, async (app, p) => {
    await p.waitForFunction(() => /Row heavy/.test(document.querySelector('#screen .kt-coach-msg').textContent));
    await p.evaluate((r) => { lsSet('kt_runs', [r]); invalidateCoachCard(); render(); }, jog(WED, 6, '31:00'));
    eq((await app.card())[0], 'Your run' + DONE, 'a run day');
  });
});

// ── L5. Something done on a rest day ─────────────────────────────────────────
const REST = (logs, o) => Object.assign({ now: at(THU, 18), seed: plan({ seed: store(Object.assign({ kt_sessions: [sess(WED, 'Pull', null, { week: 6 }), sess(MON, 'Push', null, { week: 6 })] }, logs)) }) }, o || {});
serial('L5: a lift trained on a rest day is that day\u2019s, done', () => using(REST({ kt_sessions: [sess(THU, 'Legs', { 'Back Squat': [[225, 5], [225, 5], [225, 5]] }, { week: 6 })] }), async (app) => {
  eq(await app.hero(), ['Legs day,', 'done.', '3 sets logged \u00b7 3,375 lb. Nothing left to do today but recover.'], 'the headline');
  eq(await app.card(), ['Legs' + DONE, ['Got it']], 'the card');
}));
serial('L5: a run and an activity too', async () => {
  await using(REST({ kt_runs: [jog(THU, 5, '27:30')] }), async (app) => {
    eq(await app.hero(), ['5 km run,', 'done.', '5 km in 27:30. Nothing left to do today but recover.'], 'a run');
    eq(await app.card(), ['Your run' + DONE, ['Got it']], 'its card');
  });
  await using(REST({ kt_sports: [sport(THU, 'Yoga', {}, { duration: 40 })] }), async (app) => {
    eq(await app.hero(), ['Yoga,', 'done.', '40 min logged. Nothing left to do today but recover.'], 'an activity');
    eq(await app.card(), ['Yoga' + DONE, ['Got it']], 'its card');
  });
});
serial('L5: a lift still open this week is said first; a rest day with nothing done reads as before', async () => {
  await using(REST({ kt_sessions: [], kt_runs: [jog(THU, 5, '27:30')] }), async (app) => {
    eq((await app.hero()).slice(0, 2), ['Rest day.', 'Pull still open.'], 'Wednesday\u2019s Pull');
    eq((await app.card())[0], 'Your run' + DONE, 'and the run is done');
  });
  await using(REST({}), async (app) => {
    eq(await app.hero(), ['Rest day.', 'No workout.', 'Recover well \u2014 walk, stretch, eat well.'], 'nothing done');
    eq((await app.card())[0], 'No lifts, no runs. Walk, stretch, eat well \u2014 recovery is part of the work.', 'its card');
  });
  await using({ now: at(THU), seed: ahead(store({ kt_sessions: [sess(THU, 'Push', null, { week: 1 })] })) }, async (app) => {
    eq((await app.hero()).slice(0, 2), ['Week 1 starts', 'Monday.'], 'before the start');
    eq((await app.card())[0], 'Push' + DONE, 'and what was done today');
  });
});

// ── L6. A run nobody planned ─────────────────────────────────────────────────
serial('L6: Run says the run logged today when none was planned', async () => {
  await using({ seed: plan({ seed: store({ kt_runs: [jog(WED, 5, '27:30')] }) }) }, async (app) => {
    await app.sub('Run'); eq(await app.hero(), ['5 km', 'done.', '5 km in 27:30.'], 'on a lift day: the rest of the day is not its business');
  });
  await using({ seed: none(store({ kt_runs: [jog(WED, 5, '27:30')] })) }, async (app) => { await app.sub('Run'); eq(await app.hero(), ['5 km', 'done.', '5 km in 27:30.'], 'with no programme'); });
  await using({ seed: plan({}) }, async (app) => { await app.sub('Run'); eq(await app.hero(), ['Run.', 'This week.', 'No runs scheduled this week. Tap below to log one anyway.'], 'none logged: as before'); });
});

// ── L7. The next run ─────────────────────────────────────────────────────────
const RUNMON = ['Run', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest', 'Rest'];
const TRAINED = store({ kt_sessions: [sess(WED, 'Pull', null, { week: 6 })] });
const nextRun = async (app) => { await app.sub('Run'); return app.hero(); };
serial('L7: a run past Sunday is next week\u2019s own', async () => {
  await using({ now: at(SAT), seed: plan({ days: RUNMON, edit: RUNS, seed: TRAINED }) }, async (app) => eq(await nextRun(app), ['16 km', 'on monday.', 'Next run is Monday.'], 'week 7\u2019s, not week 6\u2019s 15'));
  await using({ now: at(SAT), seed: plan({ days: RUNMON, edit: (r) => { RUNS(r); r.weeks[6].weekPlan = ['Push', 'Run', 'Rest', 'Rest', 'Legs', 'Rest', 'Rest']; r.weeks[6].runs = { Tue: { type: 'easy', km: 4 } }; }, seed: TRAINED }) }, async (app) => eq(await nextRun(app), ['4 km', 'on tuesday.', 'Next run is Tuesday.'], 'a week with days of its own'));
  await using({ now: at(SAT), seed: plan({ week: 12, days: RUNMON, edit: RUNS, seed: Object.assign({ kt_final_since: MON }, TRAINED) }) }, async (app) => eq((await nextRun(app))[0], '21 km', 'after the last week it repeats'));
  await using({ now: at(SAT), seed: plan({ week: 12, days: RUNMON, edit: RUNS, seed: Object.assign({ kt_final_since: MON, kt_routine_next: J({ startsOn: wk(1), at: FRI, afterEnd: true }) }, TRAINED) }) }, async (app) => eq((await nextRun(app))[0], '10 km', 'a round set for Monday begins at its week 1'));
  await using({ now: at(SAT), seed: plan({ days: RUNMON, edit: RUNS }) }, async (app) => eq((await nextRun(app))[0], '15 km', 'nothing logged yet: Monday keeps the week, and its run'));
  await using({ now: at(TUE), seed: plan({ days: ['Run', 'Rest', 'Run', 'Rest', 'Legs', 'Rest', 'Rest'], edit: RUNS }) }, async (app) => eq((await nextRun(app)).slice(0, 2), ['6 km', 'on wednesday.'], 'within the week: as before'));
});

// ── L8. A round that waits ───────────────────────────────────────────────────
const DRAFT = { v: 1, savedAt: at(WED, 9, 50).getTime(), session: { type: 'Push', startedAt: at(WED, 9).getTime(), exercises: [{ name: 'Bench Press', sets: 3, reps: '8', weight: 185, logged: [] }] } };
const nrWords = (p) => p.evaluate(() => { const c = _nextRoundCard(), d = document.createElement('div'); d.innerHTML = c.html + '<i>' + _rtRoundRow(getCustomRoutine()) + '</i>'; return [d.querySelector('.kt-resume-ttl').textContent, d.querySelector('i span').textContent]; });
serial('L8: a round held by a workout under way says what it waits for', async () => {
  const set = (startsOn) => ({ kt_final_since: startsOn > MON ? MON : wk(-1), kt_routine_next: J({ startsOn, at: add(MON, -3) }) });
  await using({ seed: plan({ week: 12, seed: Object.assign(set(MON), { kt_runner_draft: J(DRAFT) }) }) }, async (app, p) => {
    eq(await nrWords(p), ['Round 2 starts when the workout under way is saved, built from your best lifts of this round.', 'Round 2 starts when the workout under way is saved'], 'held since Monday');
    const told = await p.evaluate(() => _nextRoundPrompt());
    assert(told.indexOf('to start when the workout under way is saved') > 0 && told.indexOf(MON) < 0, 'the coach: ' + told);
  });
  await using({ seed: plan({ week: 12, seed: set(wk(1)) }) }, async (app, p) => eq(await nrWords(p), ['Round 2 starts Mon, Dec 21, built from your best lifts of this round.', 'Round 2 starts Mon, Dec 21'], 'next Monday: as before'));
});

// ── L9. The card put away ────────────────────────────────────────────────────
const AWAY = 'All clear. The coach will check in tomorrow.';
serial('L9: put away, it stays away until tomorrow, through a launch and a saved log', async () => {
  let kept;
  await using({ seed: plan({}) }, async (app, p) => {
    await p.click('#screen .kt-coach-x'); eq(await app.card(), AWAY, 'put away');
    await p.evaluate(() => { invalidateCoachCard(); }); await p.reload(); await p.waitForSelector('#screen .kt-hero');
    await app.wait(200); eq(await app.card(), AWAY, 'after a launch');
    kept = await p.evaluate(() => { const o = {}; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); o[k] = localStorage.getItem(k); } return o; });
  });
  await using({ now: at(FRI), seed: kept }, async (app) => assert(Array.isArray(await app.card()), 'the next day there is a card: ' + J(await app.card())));
});

// ── L10. The strips ──────────────────────────────────────────────────────────
const bw = (rows) => rows.map(([date, weight, more]) => Object.assign({ id: at(date, 7).getTime() + (++_id), date, weight }, more || {}));
serial('L10: a weigh-in deleted takes its strip along, its Undo brings both back', () => using({ seed: plan({ seed: store({ kt_bw: bw([[TUE, 180]]) }) }) }, async (app, p) => {
  await app.sub('Body'); await p.fill('#bwVal', '181'); await p.click('#screen button:text-is("Log")');
  eq(await app.words('#screen .kt-rconfirm'), '\u2713 181 lb loggedUNDO', 'logged');
  await p.click('#screen button[aria-label^="Delete 181 lb"]');
  eq(await app.has('#screen .kt-rconfirm'), false, 'deleted');
  await p.click('#toast button, #toast .kt-toast-undo'); eq([await app.has('#screen .kt-rconfirm'), (await app.get('kt_bw')).length], [true, 2], 'back');
}));
serial('L10: an activity\u2019s strip follows its edit', () => using({ seed: plan({ seed: store({ kt_log_tabs: ['run', 'Yoga'] }) }) }, async (app, p) => {
  await app.sub('Yoga'); await p.fill('#spDuration', '50'); await p.click('#screen button:text-is("Log Yoga")');
  eq(await app.words('#screen .kt-sport-confirm'), '\u2713 Yoga \u00b7 50 min loggedUNDO', 'logged');
  await p.evaluate(() => { openSportLogEditor(getSportLogs()[0].id); }); await p.fill('#sleDuration', '35'); await p.evaluate(() => { saveSportLogEdit(getSportLogs()[0].id); });
  eq(await app.words('#screen .kt-sport-confirm'), '\u2713 Yoga \u00b7 35 min loggedUNDO', 'edited');
}));

// ── L11. The body goal ───────────────────────────────────────────────────────
const band = (p) => p.evaluate(() => [...document.querySelectorAll('#screen .kt-statband > div')].map((e) => e.children[0].textContent + ' ' + e.children[1].textContent).concat([/Goal reached/.test(document.getElementById('screen').textContent) ? 'reached' : 'not yet']));
const weigh = async (app, p, w) => { await p.fill('#bwVal', String(w)); await p.click('#screen button:text-is("Log")'); };
serial('L11: a goal set to lose what was gained starts at the weight it was set at', () => using({ seed: plan({ seed: store({ kt_bw: bw([[TUE, 220], [wk(-4), 212], [wk(-30), 200]]) }) }) }, async (app, p) => {
  await app.sub('Body'); await p.fill('#bwGoalInput', '210'); await app.btn('Set');
  eq(await band(p), ['220 Start', '220 Now', '210 Goal', 'not yet'], 'set');
  await weigh(app, p, 215); eq([await band(p), (await app.hero())[2].split(' \u00b7 ').pop()], [['220 Start', '215 Now', '210 Goal', 'not yet'], '5 lb to goal.'], 'half way');
  await app.btn('Set'); eq((await band(p))[0], '220 Start', 'set again to the same: not started over');
  await weigh(app, p, 209); eq([await band(p), (await app.hero())[2].split(' \u00b7 ').pop()], [['220 Start', '209 Now', '210 Goal', 'reached'], 'goal reached.'], 'past it: reached, on both lines');
  await p.fill('#bwGoalInput', '200'); await app.btn('Set'); eq((await band(p))[0], '209 Start', 'another goal starts now');
}));
serial('L11: the mark outlives its weigh-in; a goal from before it reads as it did', async () => {
  await using({ seed: plan({ seed: store({ kt_bw: bw([[TUE, 220, { goal: 210 }], [wk(-4), 212], [wk(-30), 200]]), kt_bw_goal: '210' }) }) }, async (app, p) => {
    await app.sub('Body'); await weigh(app, p, 216); eq((await band(p))[0], '220 Start', 'marked');
    await p.click('#screen button[aria-label^="Delete 220 lb"]'); eq((await band(p)).slice(0, 2), ['212 Start', '216 Now'], 'handed to its neighbour, not to the first weigh-in ever');
  });
  await using({ seed: plan({ seed: store({ kt_bw: bw([[TUE, 215], [wk(-30), 200]]), kt_bw_goal: '225' }) }) }, async (app, p) => { await app.sub('Body'); eq(await band(p), ['200 Start', '215 Now', '225 Goal', 'not yet'], 'no mark'); });
});

// ── L12. The Health card ─────────────────────────────────────────────────────
const HEALTH = "Capacitor.Plugins.TrovoHealth = Object.assign({}, Capacitor.Plugins.TrovoHealth, { fetchRuns: () => Promise.resolve({ runs: window.__hk || [] }) });";
const hk = (iso, h, m, km, o) => Object.assign({ uuid: 'u' + iso + h, startDate: at(iso, h, m).toISOString(), endDate: new Date(at(iso, h, m).getTime() + 18e5).toISOString(), durationSec: 1800, distanceKm: km, type: 'Run', avgHr: 140 }, o || {});
serial('L12: the Health card names Apple Health, and its day when that is not today', async () => {
  for (const [w, want] of [[hk(WED, 7, 10, 5), '07:10 AM'], [hk(TUE, 19, 40, 5), 'YESTERDAY 07:40 PM']]) await using({ native: true, init: HEALTH, now: at(WED, 9), seed: plan({ seed: { kt_hk_last_sync: String(at(MON).getTime()), kt_hk_imported: '[]' } }) }, async (app, p) => {
    await p.evaluate((w) => { window.__hk = [w]; checkRecentHealthRun(Date.now() - 36 * 3600e3); }, w);
    await p.waitForSelector('#screen .kt-hk-card');
    eq(await app.words('#screen .kt-hk-eyebrow'), 'APPLE HEALTH \u00b7 ' + want, 'its head');
  });
});

// ── L13. How long a day takes ────────────────────────────────────────────────
serial('L13: the reminder and Today give one figure for the same day', () => using({ native: true, now: at(MON, 8), seed: plan({ seed: { kt_notif_daily: '1', kt_notif_hour: '9' } }),
  init: 'window.__rem = []; Capacitor.Plugins.LocalNotifications.schedule = (a) => { window.__rem.push(a.notifications); return Promise.resolve({}); };' }, async (app, p) => {
  await p.evaluate(() => { render(); clearTimeout(_nativeSyncTimer); _runNativeSync(); });
  const said = (await app.hero())[2].match(/^(\d+) lifts \u00b7 (~\d+ min)/);
  eq(await p.evaluate(() => window.__rem[window.__rem.length - 1][0].body), said[1] + ' lifts planned \u00b7 ' + said[2], 'the reminder');
}));

// ── L14. Refusals ────────────────────────────────────────────────────────────
serial('L14: a refusal wears the error look, wherever it is given', () => using({ seed: plan({}) }, async (app, p) => {
  // every message the page's own text gives without the error look, read for the words of a refusal
  const plain = await p.evaluate(() => [...document.scripts].map((s) => s.textContent).join('\n').split('showToast(').slice(1).map((t) => t.match(/^'((?:[^'\\]|\\.)*)'\)/)).filter(Boolean).map((m) => m[1]));
  const bad = plain.filter((t) => /^(Enter|Invalid|No (working|previous)|Could|Can|Add your|Pick|Exercise name|An exercise|Request failed|AI returned|Copy failed|Time format|Update Fitness|Anthropic rejected|Enable notifications)/.test(t));
  eq(bad, [], 'refusals in the look of good news');
  await p.evaluate(() => { fillExWithAI(); }); eq(await app.toast(), ['Enter an exercise name first', true], 'one of them, seen');
}));

// ── L15, L16 ─────────────────────────────────────────────────────────────────
serial('L15: the empty space promises what comes, not an hour', () => using({ now: at(WED, 7), seed: plan({}) }, async (app) => eq(await app.words('#screen .kt-empty-contract-lbl'), 'THIS SPACE FILLS WITH YOUR FIRST SESSION', 'at seven in the morning')));
serial('L16: an intensity reads back as an intensity', () => using({ seed: plan({ seed: store({ kt_sports: [sport(TUE, 'Yoga', { intensity: 6 }, { duration: 50 })] }) }) }, async (app) => {
  await app.sub('+'); const t = await app.words('#screen'); assert(/50 min \u00b7 Intensity 6\/10/.test(t) && !/RPE 6/.test(t), 'RECENT: ' + t.slice(-200));
}));
