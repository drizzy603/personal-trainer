// 146: Log, Coach and Settings say what is so (rows L1 to L16). Each case is a screen the owner can open, read as it
// stands there, that said something else than the log, the plan and the clock hold on the page before it (web
// 20261223-68):
// - L1: with no programme there is no week: not over Log, on Coach, in the chat, in Settings, nor for the coach, who
//   writes a new one from week 1 on.
// - L2: before week 1's Monday every heading says when it starts; week 1's note is week 1's.
// - L3: Settings names the week and its block, no share of a programme whose week is still under way.
// - L4: a finished day has no advice for before it on the coach's card, with a key or without.
// - L5: a rest day on which something was done says so, on its headline and on the card.
// - L6: Run says the run logged on a day that planned none.
// - L7: the next run is read from its own week, and wears that week's badge.
// - L8: a set round held by a workout under way starts when that is saved, not on a Monday gone by, on its sheet too.
// - L9: a card put away stays away until tomorrow.
// - L10: a strip says what is on the log now.
// - L11: a body goal starts where it was set, whatever becomes of that weigh-in.
// - L12: the Health card names Apple Health, and the day when it is not today.
// - L13: one figure for how long a day takes.
// - L14: a refusal wears the error look.
// - L15, L16: the empty space's promise; an activity's intensity by its own name.
// FP146_PAGE and FP146_ONLY, the days and the pages: tests/lib/planned.js.
const { serial, J, eq, assert, at, add, MON, TUE, WED, THU, FRI, SAT, SUN, wk, sess, jog, sport, weighed, plan, none, store, using } = require('../lib/planned');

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
serial('L1: the coach writes a new programme from week 1 on, however many weeks went by without one', async () => {
  const runs = [jog(TUE, 5, '27:30'), jog(add(MON, -13), 5, '28:00'), jog(add(MON, -20), 5, '28:30')];
  await using({ seed: none(Object.assign({ kt_week_monday: wk(-3) }, KEY, store({ kt_runs: runs }))) }, async (app, p) => {
    const t = await p.evaluate(() => buildSystemPrompt());
    assert(await p.evaluate(() => currentWeek) === 4 && t.indexOf('Build a programme (there is none now) \u2192 one update_routine_weeks call covering every week from 1 on (1 through 12 unless they want another length)') > 0
      && !/the user is on week|ONLY weeks|Do NOT include weeks|Past weeks|Weeks before the current/.test(t), 'asked for: ' + (t.match(/^.*update_routine_weeks call covering.*$/m) || [''])[0].slice(0, 300));
    const r = await p.evaluate(() => { const res = executeCoachTool('update_routine_weeks', { weekPlan: ['Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest', 'Rest'], weeks: [1, 2, 3, 4, 5, 6].map((wk) => ({ wk, bName: 'BASE', bColor: '#06b6d4', push: [{ name: 'Bench Press', sets: 3, reps: 8, weight: 135, isMain: true }], pull: [], legs: [] })) }); return [res.ok, res.error || '', (getCustomRoutine() || { weeks: [] }).weeks.length, currentWeek, _weekAnchor()]; });
    eq(r, [true, '', 6, 1, wk(1)], 'and saved, from the next Monday');
  });
  // with one, the weeks gone by stay as they were lived
  await using({ seed: plan({ week: 6, seed: KEY }) }, async (app, p) => eq(await p.evaluate(() => { const r = executeCoachTool('update_routine_weeks', { weeks: [{ wk: 3, bName: 'BASE', bColor: '#06b6d4', push: [{ name: 'Bench Press', sets: 3, reps: 8, weight: 1 }] }] }); return [r.ok, r.skipped, getCustomRoutine().weeks[2].push.length > 1]; }), [false, [3], true], 'a week gone by'));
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
serial('L7: none left this week, and none next week', () => using({ now: at(SUN), seed: plan({ days: ['Push', 'Run', 'Pull', 'Rest', 'Legs', 'Rest', 'Rest'], edit: (r) => { r.weeks.forEach((w) => { w.runs = { Tue: { type: 'easy', km: 6 } }; }); r.weeks[6].weekPlan = ['Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest', 'Rest']; r.weeks[6].runs = {}; }, seed: TRAINED }) }, async (app) => {
  eq(await nextRun(app), ['Run.', 'This week.', 'No more runs this week. Tap below to log one anyway.'], 'this week had one');
}));
serial('L7: the badge is of the week the run is in', async () => {
  const day = (more) => ({ now: at(SAT), seed: plan({ week: 12, days: RUNMON, edit: RUNS, seed: Object.assign({ kt_final_since: MON }, TRAINED, more) }) });
  const read = async (o) => { let r; await using(o, async (app) => { r = [(await nextRun(app))[0], await app.has('#screen .kt-hero-deload')]; }); return r; };
  eq(await read(day({})), ['21 km', true], 'the lighter week again');
  eq(await read(day({ kt_routine_next: J({ startsOn: wk(1), at: FRI, afterEnd: true }) })), ['10 km', false], 'the next round\u2019s week 1');
});

// ── L8. A round that waits ───────────────────────────────────────────────────
const DRAFT = { v: 1, savedAt: at(WED, 9, 50).getTime(), session: { type: 'Push', startedAt: at(WED, 9).getTime(), exercises: [{ name: 'Bench Press', sets: 3, reps: '8', weight: 185, logged: [] }] } };
const nrWords = (p) => p.evaluate(() => { const c = _nextRoundCard(), d = document.createElement('div'); d.innerHTML = c.html + '<i>' + _rtRoundRow(getCustomRoutine()) + '</i>'; return [d.querySelector('.kt-resume-ttl').textContent, d.querySelector('i span').textContent]; });
const nrSheet = (p) => p.evaluate(() => { openNextRound(); const t = (s) => document.querySelector('#nrSheet ' + s).textContent, r = [t('.kt-rt-chip'), t('#nrGo'), t('.kt-rt-note')]; closeNextRound(); return r; });
serial('L8: a round held by a workout under way says what it waits for', async () => {
  const set = (startsOn) => ({ kt_final_since: startsOn > MON ? MON : wk(-1), kt_routine_next: J({ startsOn, at: add(MON, -3) }) });
  await using({ seed: plan({ week: 12, seed: Object.assign(set(MON), { kt_runner_draft: J(DRAFT) }) }) }, async (app, p) => {
    eq(await nrWords(p), ['Round 2 starts when the workout under way is saved, built from your best lifts of this round.', 'Round 2 starts when the workout under way is saved'], 'held since Monday');
    eq(await nrSheet(p), ['After this workout', 'Keep it', 'This programme ended Sun, Dec 13. Week 12 repeats until the next round starts. The next round starts when the workout under way is saved.'], 'its sheet');
    const told = await p.evaluate(() => _nextRoundPrompt());
    assert(told.indexOf('to start when the workout under way is saved') > 0 && told.indexOf(MON) < 0, 'the coach: ' + told);
  });
  await using({ seed: plan({ week: 12, seed: set(wk(1)) }) }, async (app, p) => {
    eq(await nrWords(p), ['Round 2 starts Mon, Dec 21, built from your best lifts of this round.', 'Round 2 starts Mon, Dec 21'], 'next Monday: as before');
    eq(await nrSheet(p), ['Mon, Dec 21', 'Keep it for Mon, Dec 21', 'This is the last week of the programme. It ends Sun, Dec 20. The round is built on the morning it starts, so sessions before then still count.'], 'its sheet, as before');
  });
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
const bw = (rows) => rows.map(([date, weight, more]) => weighed(date, weight, more));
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
const body = (rows, goal) => ({ seed: plan({ seed: Object.assign(store({ kt_bw: bw(rows) }), goal ? { kt_bw_goal: goal } : {}) }) });
const setGoal = async (app, p, v) => { await p.fill('#bwGoalInput', String(v)); await app.btn('Set'); };
const toGoal = async (app) => (await app.hero())[2].split(' \u00b7 ').pop();
serial('L11: a weigh-in deleted, brought back or typed again leaves the goal its start', async () => {
  await using(body([[TUE, 220]]), async (app, p) => {
    await app.sub('Body'); await setGoal(app, p, 210); await app.wait(20); await weigh(app, p, 215);
    await p.click('#screen button[aria-label^="Delete 220 lb"]'); eq((await band(p)).slice(0, 2), ['215 Start', '215 Now'], 'gone');
    await p.click('#toast button'); eq((await band(p)).slice(0, 2), ['220 Start', '215 Now'], 'and back');
  });
  await using(body([[wk(-30), 200]]), async (app, p) => {
    await app.sub('Body'); await weigh(app, p, 222); await app.wait(20); await setGoal(app, p, 210); eq((await band(p))[0], '222 Start', 'mistyped');
    await p.click('#screen button[aria-label^="Delete 222 lb"]'); await app.wait(20); await weigh(app, p, 221);
    eq([await band(p), await toGoal(app)], [['221 Start', '221 Now', '210 Goal', 'not yet'], '11 lb to goal.'], 'typed again');
  });
  await using(body([[TUE, 220], [wk(-2), 212], [wk(-30), 200]]), async (app, p) => {
    await app.sub('Body'); await setGoal(app, p, 210); await app.wait(20); await weigh(app, p, 216);
    await p.evaluate(() => { const e = getBodyWeights().filter((x) => x.weight === 220)[0]; executeCoachTool('delete_log', { store: 'bodyweight', id: e.id }); render(); });
    eq([await band(p), await toGoal(app)], [['216 Start', '216 Now', '210 Goal', 'not yet'], '6 lb to goal.'], 'deleted by the Coach: the one typed since');
  });
  for (const [day, w] of [[wk(-1), 178], [TUE, 179]]) await using(body([[day, w], [wk(-30), 190]]), async (app, p) => {
    await app.sub('Body'); await weigh(app, p, 188); await app.wait(20); await setGoal(app, p, 180); eq((await band(p))[0], '188 Start', 'mistyped, over ' + w);
    await p.click('#screen button[aria-label^="Delete 188 lb"]'); eq((await band(p))[0], w + ' Start', 'gone, with none typed since');
    await app.wait(20); await weigh(app, p, 183); eq([await band(p), await toGoal(app)], [['183 Start', '183 Now', '180 Goal', 'not yet'], '3 lb to goal.'], 'typed again');
  });
});
serial('L11: a goal set before the day\u2019s weigh-in starts at that one, not at one of months ago', () => using(body([[wk(-30), 200]]), async (app, p) => {
  await app.sub('Body'); await setGoal(app, p, 210); await app.wait(20); await weigh(app, p, 220);
  eq([await band(p), await toGoal(app)], [['220 Start', '220 Now', '210 Goal', 'not yet'], '10 lb to goal.'], 'weighed after');
}));
serial('L11: nor at one of days ago on the other side of it, whatever day the new one is of', async () => {
  const said = async (rows, goal, w, date) => { let r; await using(body(rows), async (app, p) => { await app.sub('Body'); await setGoal(app, p, goal); await app.wait(20); if (date) await p.fill('#bwDate', date); await weigh(app, p, w); r = [...await band(p), await toGoal(app)]; }); return r; };
  eq(await said([[wk(-30), 200]], 210, 220, TUE), ['220 Start', '220 Now', '210 Goal', 'not yet', '10 lb to goal.'], 'yesterday\u2019s, typed after the goal');
  eq(await said([[wk(-1), 178]], 180, 183), ['183 Start', '183 Now', '180 Goal', 'not yet', '3 lb to goal.'], '178 last week, 180 to get down to');
  eq(await said([[wk(-1), 178]], 190, 183), ['178 Start', '183 Now', '190 Goal', 'not yet', '7 lb to goal.'], '178 last week, 190 to get up to: on its way');
  eq((await said([[MON, 178]], 180, 183)).slice(0, 4), ['178 Start', '183 Now', '180 Goal', 'reached'], 'of two days ago: past it');
  // met at the first weigh-in since: no further past it than the last one was short of it
  eq(await said([[wk(-1), 201]], 200, 199.5), ['201 Start', '199.5 Now', '200 Goal', 'reached', 'goal reached.'], '201 last week, 200 to get down to');
  eq(await said([[wk(-1), 178]], 180, 180.4), ['178 Start', '180.4 Now', '180 Goal', 'reached', 'goal reached.'], '178 last week, 180 to get up to');
  eq((await said([[wk(-1), 201]], 200, 199)).slice(0, 4), ['201 Start', '199 Now', '200 Goal', 'reached'], 'as far past it as it was short of it');
  eq((await said([[wk(-2), 190]], 180, 177)).slice(0, 4), ['190 Start', '177 Now', '180 Goal', 'reached'], 'most of the way done before it was set');
  // typed weeks after the goal: no word of the weight it was set at, so the old weigh-in still counts, one of two months before it no more
  const later = async (rows, ws = 199.5) => { let r; await using(body(rows), async (app, p) => { await app.sub('Body'); await setGoal(app, p, 200); await p.evaluate(() => { const g = lsGet('kt_bw_goal_set'); g.at -= 28 * 864e5; lsSet('kt_bw_goal_set', g); }); for (const w of [].concat(ws)) { await weigh(app, p, w); await app.wait(20); } r = (await band(p)).slice(0, 4); }); return r; };
  eq(await later([[wk(-8), 204], [wk(-12), 208]]), ['204 Start', '199.5 Now', '200 Goal', 'reached'], 'a month between weigh-ins');
  eq(await later([[wk(-14), 204], [wk(-18), 208]]), ['199.5 Start', '199.5 Now', '200 Goal', 'not yet'], 'ten weeks between the last one and the goal');
  // the goal itself, to the figure, then past it: the old weigh-in tells the way
  for (const old of [wk(-8), wk(-14)]) eq(await later([[old, 204], [wk(-20), 208]], [200, 199]), ['204 Start', '199 Now', '200 Goal', 'reached'], 'the goal itself first, then a pound past it, after ' + old);
  eq(await later([[wk(-8), 196]], [200, 198]), ['196 Start', '198 Now', '200 Goal', 'not yet'], 'the goal itself, then back under it');
});
// Which way a goal was meant can only be guessed where the next weigh-in lands on the other side of it. 600 people at random
// whose way is known: on it already, drifted off it or level, some who know what they weigh now, some who go by the last number
// typed, weighing in from daily to monthly, one in four after a gap. The same 600 every time.
serial('L11: reached or not yet at the first weigh-in since, for 600 people at random', () => using(body([[TUE, 200]]), async (app, p) => {
  const r = await p.evaluate(() => {
    let s = 7; const rnd = () => { s = (s + 0x6D2B79F5) | 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
    const pick = (a) => a[Math.floor(rnd() * a.length)], noise = () => (rnd() + rnd() + rnd() + rnd() - 2) / 0.58, day = (t) => addDays(addDays(todayISO(), -60), t), id = (t, h) => new Date(day(t) + 'T00:00:00').getTime() + h * 3600e3;
    const out = { people: 0, crossed: 0, wrong: [] };
    while (out.people < 600) {
      const w0 = 130 + rnd() * 130, to = rnd() < 0.62 ? -1 : 1, x = rnd(), pace = (0.3 + rnd() * 1.9) / 7, was = x < 0.45 ? to * pace : x < 0.75 ? -to * (0.2 + rnd() * 1.3) / 7 : 0, will = rnd() < 0.75 ? to * pace : 0, sd = w0 * (0.002 + rnd() * 0.003);
      const w = (t) => Math.round((w0 + (t <= 0 ? was : will) * t + noise() * sd) * 10) / 10, every = pick([1, 2, 3, 7, 7, 7, 14, 30]), gap = rnd() < 0.25 ? Math.floor(rnd() * 45) : 0;
      const today = rnd() < 0.45, last = today ? 0 : -(1 + Math.floor(rnd() * every)) - gap, byLast = today || rnd() < (last <= -28 ? 0.2 : 0.5), scale = !byLast && rnd() < 0.6, rows = [], now = w(0);
      for (let t = last - every * Math.ceil((14 + rnd() * 76) / every); t <= last; t += every) rows.push({ id: id(t, 8), date: day(t), weight: w(t) });
      const at = rows[rows.length - 1], base = byLast ? at.weight : scale ? now : w0 + noise(), goal = Math.round(base + to * (1 + rnd() * rnd() * 24)); if ((goal - base) * to < 0.5) continue;
      const t1 = scale ? 0 : today ? every : gap ? pick([0, 0, 1, 2, every]) : Math.max(0, last + every), next = { id: id(t1, 14), date: day(t1), weight: scale ? now : w(t1) };
      lsSet('kt_bw_goal_set', { goal, at: id(0, 12), from: at.id }); lsSet('kt_bw', rows.concat([next])); out.people++; if ((goal - at.weight) * (goal - next.weight) < 0) out.crossed++;
      const met = next.weight === goal || (next.weight - goal) * to > 0; if (_bwGoalFact(getBodyWeights(), goal).reached !== met) out.wrong.push([to < 0 ? 'to lose' : 'to gain', at.weight + ' ' + -last + ' days ago', 'goal ' + goal, next.weight + ' on day ' + t1, met ? 'met' : 'not met'].join(', '));
    }
    return out;
  });
  assert(r.people === 600 && r.crossed > 15, 'people with a goal between two weigh-ins: ' + r.crossed);
  assert(r.wrong.length <= 9, 'wrong for ' + r.wrong.length + ' of 600, as ' + r.wrong.slice(0, 4).join(' | '));
}));
serial('L11: the goal that stands, set again, does not start over; a full phone keeps the one it had', async () => {
  await using(body([[TUE, 190], [wk(-30), 200]], '175'), async (app, p) => {
    await app.sub('Body'); const was = await band(p); await app.btn('Set'); eq([was[0], await band(p), await app.get('kt_bw_goal_set')], ['200 Start', was, null], 'a goal from before this');
    await p.evaluate(() => { executeCoachTool('set_bw_goal', { weight: 175 }); render(); }); eq(await band(p), was, 'by the Coach');
    await p.evaluate(() => { const set = Storage.prototype.setItem; Storage.prototype.setItem = function (k, v) { if (k === 'kt_bw_goal_set') throw new DOMException('full', 'QuotaExceededError'); return set.call(this, k, v); }; });
    await setGoal(app, p, 185); eq([await p.evaluate(() => getBWGoal()), /storage full/.test((await app.toast())[0]), await p.inputValue('#bwGoalInput')], [175, true, '185'], 'full: said so, and the box keeps what was typed');
  });
});
serial('L11: a goal from before this is read as it was; the day it was set goes with a backup and with the goal', async () => {
  await using(body([[TUE, 215], [wk(-30), 200]], '225'), async (app, p) => {
    await app.sub('Body'); eq(await band(p), ['200 Start', '215 Now', '225 Goal', 'not yet'], 'the first weigh-in ever');
    await setGoal(app, p, 205); eq(await p.evaluate(() => [lsGet('kt_bw_goal_set').goal, BACKUP_KEYS.indexOf('kt_bw_goal_set') > 0]), [205, true], 'set');
    await p.evaluate(() => { setBWGoal(0); render(); }); eq(await p.evaluate(() => [getBWGoal(), localStorage.getItem('kt_bw_goal_set')]), [0, null], 'cleared');
  });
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
