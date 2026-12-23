// 147: Today (Log > Workout) and what opens from it say what is so (rows T1 to T15 and T20 to T23). Each case is a screen
// the owner can open, read as it stands there, that said something else than the plan, the log and the clock hold on
// the page before it (web 20261223-68):
// - T1, T11: before the start, the first lift day by its own date; lift days a week only where every week has as many.
// - T2, T3: +5 lb is earned by every planned set, and offered only while the plan does not hold it already.
// - T4: on a lighter week the coach's card asks for no more and takes nothing off a second time.
// - T5, T6: the debrief goes with its workout, the low-readiness card with today's.
// - T7, T8, T9, T10: nothing adjusts, nothing is planned, no week has begun before it has.
// - T12, T13: the review and the wrap agree on a week; Sunday's wrap waits for Sunday's own session.
// - T14, T15: the 10% and the carried load are named by the week they are of.
// - T20, T21: a rest day with a lift still open says so, also while one of two is skipped.
// - T22, T23: one figure for one workout's volume; a new round names what it starts from.
// FP147_PAGE and FP147_ONLY, the days and the pages: tests/lib/planned.js.
const { serial, eq, assert, at, add, MON, TUE, WED, THU, FRI, SUN, wk, sess, jog, sport, newest, plan, none, store, using } = require('../lib/planned');

const BP = 'Bench Press';
// a Push with the bench as its main lift: n sets of w for r at that effort
const bench = (date, w, r, rpe, o, n = 4) => { const s = sess(date, 'Push', { [BP]: Array(n).fill([w, r]) }, o); Object.assign(s.exercises[0], { isMain: true, rpe, rpeLog: Array(n).fill(rpe) }); return s; };
const load = (r, wk, w) => { r.weeks[wk - 1].push[0].weight = w; };
const light = (r, wk, w) => { r.weeks[wk - 1].bName = 'DELOAD'; load(r, wk, w); };
const QUIET = { kt_last_weekwrap: '"' + wk(-1) + '"', kt_last_review_week: '6' };   // last week's wrap and review are answered
// what stands over the headline: the card on show and the chips beside it
const slots = (p) => p.evaluate(() => [...document.querySelectorAll('#screen .kt-resume-eyebrow, #screen .kt-util-chip .lbl')].map((e) => e.textContent));
const slot = async (p, id) => { await p.evaluate((id) => promoteTodayItem(id), id); return p.evaluate(() => { const e = document.querySelector('#screen .kt-resume-ttl'); return e ? e.textContent : null; }); };
const benchPlan = (p) => p.evaluate(() => getCustomRoutine().weeks.map((w) => w.push[0].weight));

// ── Before the start ─────────────────────────────────────────────────────────
const ahead = (o = {}) => plan(Object.assign({ week: 1, monday: wk(1) }, o));
const under = (app) => app.words('#screen .kt-rest-cta > .kt-marquee-reps');
serial('T1: before the start the first lift day has its own date', async () => {
  for (const days of [['Rest', 'Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest'], ['Run', 'Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest']]) await using({ now: at(THU), seed: ahead({ days }) }, async (app) => {
    eq((await app.hero())[2], 'Your 12-week plan is saved \u2014 3 lift days a week. The first lift day is Push, Tuesday, December 22. Nothing is due before Monday.', 'after a ' + days[0]);
    eq(await under(app), 'TUESDAY \u00b7 FIRST LIFT \u00b7 PUSH', 'under the buttons');
  });
  await using({ now: at(SUN), seed: ahead({ days: ['Run', 'Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest'] }) }, async (app) => assert(/December 22\. Nothing is due before tomorrow\.$/.test((await app.hero())[2]), 'on the Sunday: ' + (await app.hero())[2]));
  await using({ now: at(THU), seed: ahead() }, async (app) => {
    eq((await app.hero())[2], 'Your 12-week plan is saved \u2014 3 lift days a week. Day 1 is Push, Monday, December 21. Nothing is due before then.', 'on the Monday: as before');
    eq(await under(app), 'MONDAY \u00b7 DAY 1 \u00b7 PUSH', 'under the buttons, as before');
  });
});
serial('T11: lift days a week are said only where the weeks are alike', () => using({ now: at(THU), seed: ahead({ days: ['Push', 'Rest', 'Pull', 'Rest', 'Rest', 'Rest', 'Rest'], edit: (r) => r.weeks.slice(1).forEach((w) => { w.weekPlan = ['Push', 'Pull', 'Rest', 'Legs', 'Push', 'Rest', 'Rest']; }) }) }, async (app) => {
  assert((await app.hero())[2].startsWith('Your 12-week plan is saved \u2014 2 lift days in week 1. Day 1 is Push'), (await app.hero())[2]);
}));
serial('T8, T9: before the start nothing is planned, and a workout done anyway is of no week', () => using({ now: at(THU), seed: ahead({ seed: store({ kt_sessions: [sess(THU, 'Push', null, { week: 1 }), sess(TUE, 'Pull', null, { week: 12 })] }) }) }, async (app, p) => {
  eq(await app.words('#screen .kt-glance-tile'), '2Sessionsthis week', 'the ring: the count alone');
  eq(await app.words('#screen .kt-session-done-sub'), 'Session complete', 'the done card');
  await p.evaluate(() => openCompleteSheet({ rec: getSessions()[0], planned: 1 })); eq(await app.words('#completeSheetOverlay .kt-sheet-title'), 'Push done.', 'the COMPLETE sheet');
}));
serial('T8, T9: once begun, as before', () => using({ now: at(MON, 19), seed: plan({ week: 1, seed: store({ kt_sessions: [sess(MON, 'Push', null, { week: 1 })] }) }) }, async (app) => {
  eq([await app.words('#screen .kt-glance-tile'), await app.words('#screen .kt-session-done-sub')], ['1/3Sessionsthis week', 'Session complete \u00b7 Week 1'], 'week 1');
}));
serial('T10: no week of the programme is now before it starts', async () => {
  const badge = async (app, p) => { await p.evaluate(() => openProgrammeModal()); return [await app.words('#prog-modal .wk-row-now'), await app.words('#wk-row-1 .wk-row-num')]; };
  await using({ now: at(THU), seed: ahead() }, async (app, p) => eq(await badge(app, p), ['STARTS MON', 'Wk 1'], 'ahead'));
  await using({ now: at(THU), seed: plan({ week: 1 }) }, async (app, p) => eq(await badge(app, p), ['NOW', 'Wk 1'], 'begun: as before'));
});

// ── The earned +5 ────────────────────────────────────────────────────────────
// Bench at 160 last week (week 5), clean; edit sets what the plan asks for from this week on.
const EARNED = (edit, o = {}) => ({ now: at(MON), seed: plan({ week: o.week || 6, edit: (r) => { load(r, o.week ? o.week - 1 : 5, 160); edit(r); }, seed: Object.assign({}, QUIET, o.week ? { kt_last_review_week: String(o.week) } : {}, store({ kt_sessions: [bench(wk(-1), 160, 8, 7, { week: o.week ? o.week - 1 : 5 }, o.sets)], kt_weights: { [BP]: 160 } })) }) });
const review = async (app, p) => { await p.evaluate(() => openLocalWeekReview()); const t = await app.words('#weekReviewOverlay'); await p.evaluate(() => closeLocalWeekReview()); return [/EARNED/.test(t), /Apply the earned/.test(t)]; };
const OFFER = 'Bench Press hit every set cleanly last week. +5 lb is earned.';
serial('T2: a +5 the plan holds already is offered nowhere', async () => {
  await using(EARNED((r) => load(r, 6, 165)), async (app, p) => {
    eq((await slots(p)).filter((t) => /PROGRESSION|\+5/.test(t)), [], 'no card and no chip');
    eq(await review(app, p), [false, false], 'nor in the review');
    eq(await p.evaluate(() => _cardSignals()), 'none', 'nor for the coach\u2019s morning note');
  });
  await using(EARNED((r) => load(r, 6, 160)), async (app, p) => {
    eq(await slot(p, 'progression'), OFFER, 'not there yet: as before');
    eq(await review(app, p), [true, true], 'and in the review');
    await app.btn('Apply +5 lb'); eq([(await benchPlan(p))[5], await slots(p)], [165, []], 'taken, it is done with');
  });
});
serial('T2: in a lighter week the next working week\u2019s load decides', async () => {
  await using(EARNED((r) => { light(r, 6, 100); load(r, 7, 165); }), async (app, p) => eq((await slots(p)).filter((t) => /PROGRESSION|\+5/.test(t)), [], 'it is up already'));
  await using(EARNED((r) => { light(r, 6, 100); load(r, 7, 160); }), async (app, p) => {
    eq(await slot(p, 'progression'), OFFER, 'it is not');
    await app.btn('Apply +5 lb'); eq((await benchPlan(p)).slice(5, 7), [100, 165], 'the +5 starts there');
  });
  await using(EARNED((r) => { r.weeks.forEach((w) => { w.push[0].weight = 0; }); light(r, 6, 0); }), async (app, p) => eq((await slots(p)).filter((t) => /PROGRESSION|\+5/.test(t)), [], 'no load in the plan: it would go up in the lighter week itself'));
  await using(EARNED((r) => load(r, 12, 100), { week: 12 }), async (app, p) => eq((await slots(p)).filter((t) => /PROGRESSION|\+5/.test(t)), [], 'in the last week, a lighter one, there is none to put it in'));
});
serial('T2: in kg the two loads are compared as they are shown', () => using(Object.assign(EARNED((r) => load(r, 6, 165)), {}), async (app, p) => {
  await p.evaluate(() => { localStorage.setItem('kt_unit_w', 'kg'); render(); });   // a plan in lb read in kg: 75 kg is the target already
  eq([await p.evaluate(() => fmtW(getCustomRoutine().weeks[5].push[0].weight)), (await slots(p)).filter((t) => /PROGRESSION|\+2/.test(t)), await review(app, p)], ['75 kg', [], [false, false]], 'offered nowhere');
}));
serial('T3: a week with a planned set left out was not clean', async () => {
  await using(EARNED((r) => load(r, 6, 160), { sets: 3 }), async (app, p) => {
    eq((await slots(p)).filter((t) => /PROGRESSION|\+5/.test(t)), [], '3 of the 4 sets');
    assert(!/clean last week|Today earns/.test((await app.card())[0]), 'the card: ' + (await app.card())[0]);
    assert(/ \u2014 last time was RPE 7\.$/.test((await app.hero())[2]), 'the headline: ' + (await app.hero())[2]);
  });
  // a top set and its back-offs, two rows of one lift: four sets asked for, four done
  await using(EARNED((r) => { load(r, 6, 160); const d = r.weeks[4].push; d[0].sets = 1; d.splice(1, 0, Object.assign({}, d[0], { sets: 3 })); }), async (app, p) => eq(await slot(p, 'progression'), OFFER, 'a lift listed twice'));
});

// ── The coach's card on a lighter week ───────────────────────────────────────
const LIGHT = 'Bench Press is light on purpose this week: 100 lb. Leave it there, even if it feels easy.';
const STALL = [bench(wk(-1), 160, 8, 8, { week: 5 }), bench(wk(-2), 160, 8, 8, { week: 4 }), bench(wk(-3), 160, 8, 8, { week: 3 }), bench(wk(-4), 170, 8, 8, { week: 2 })];
serial('T4: on a lighter week the card leaves the load where it is', async () => {
  const day = (edit, logs) => ({ now: at(MON), seed: plan({ edit, seed: Object.assign({}, QUIET, store({ kt_sessions: logs })) }) });
  const L = (r) => light(r, 6, 100);
  for (const [what, logs] of [['last week was clean', [bench(wk(-1), 160, 8, 7, { week: 5 })]], ['the lift is stalled', STALL], ['last time was hard', [bench(wk(-1), 160, 8, 9.5, { week: 5 })]], ['nothing logged', []]]) await using(day(L, logs), async (app) => eq(await app.card(), [LIGHT, ['Got it']], what));
  const WEEK = ['This week is light on purpose. Keep it that way, even if it feels easy.', ['Got it']];
  await using(day((r) => light(r, 6, 0), []), async (app) => eq(await app.card(), WEEK, 'no load in the plan'));
  await using({ now: at(MON), seed: plan({ edit: (r) => { r.weeks.forEach((w) => { w.push[0].weight = 0; }); light(r, 6, 0); }, seed: Object.assign({}, QUIET, store({ kt_weights: { [BP]: 160 } })) }) }, async (app) => eq(await app.card(), WEEK, 'nor anywhere in it: the working weight is no lighter one'));
  await using(day((r) => { load(r, 5, 160); light(r, 6, 160); load(r, 7, 165); r.weeks[5].push[0].sets = 2; }, []), async (app) => eq(await app.card(), WEEK, 'last week\u2019s load for fewer sets, in a plan that climbs'));
  await using(day((r) => { load(r, 5, 160); light(r, 6, 160); load(r, 7, 160); r.weeks[5].push[0].sets = 2; }, STALL), async (app, p) => {
    eq(await app.card(), WEEK, 'the same load for fewer sets');
    eq(await p.evaluate(() => _cardSignals()), 'a lighter (deload) week: its loads are low on purpose, nothing to add or take off', 'what the coach\u2019s morning note is told');
  });
  await using(day((r) => load(r, 6, 160), [bench(wk(-1), 160, 8, 7, { week: 5 })]), async (app) => eq((await app.card())[0], 'Bench Press was clean last week at 160 lb. Today earns +5 lb \u2014 same reps, same tempo.', 'a working week: as before'));
});

// ── What goes with its workout ───────────────────────────────────────────────
serial('T5: a debrief goes with its workout, and comes back with it', () => using({ now: at(MON, 19), seed: plan({ seed: Object.assign({}, QUIET, store({ kt_sessions: [sess(MON, 'Push', null, { week: 6 }), sess(wk(-1), 'Push', null, { week: 5 })] })) }) }, async (app, p) => {
  await p.evaluate(() => { openCompleteSheet({ rec: getSessions()[0], planned: 1 }); closeCompleteSheet(); render(); });
  const said = async () => (await slots(p)).some((t) => /DEBRIEF/.test(t));
  eq(await said(), true, 'after the workout');
  await p.evaluate(() => deleteSession(getSessions()[0].id)); eq([await said(), (await app.hero())[0]], [false, 'Today is'], 'deleted');
  await p.evaluate(() => _toastUndo()); eq(await said(), true, 'back');
}));
serial('T6: no low-readiness card once today\u2019s workout is done', async () => {
  const day = (logs) => ({ now: at(WED, 19), seed: plan({ seed: Object.assign({ kt_apikey: 'sk-ant-test' }, QUIET, store({ kt_readiness: { date: WED, score: 41, parts: { sleep: 5 } }, kt_sessions: logs })) }), init: 'const f = window.fetch; window.fetch = (u, o) => /anthropic/.test(String(u)) ? new Promise(() => {}) : f(u, o);' });
  const said = async (p) => (await slots(p)).filter((t) => /LOW READ|RECOVERY/.test(t));
  await using(day([sess(WED, 'Pull', null, { week: 6 })]), async (app, p) => eq(await said(p), [], 'done'));
  await using(day([sess(WED, 'Legs', null, { week: 6 })]), async (app, p) => eq(await said(p), ['LOW READINESS \u00b7 41'], 'another day\u2019s workout leaves today\u2019s to do'));
});
serial('T7: starting early moves nothing, and is not said to', () => using({ now: at(MON), seed: plan({ week: 1, days: ['Rest', 'Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest'] }) }, async (app) => {
  eq((await app.hero())[2], 'Your first session, Push, is Tuesday. Start it today if you are keen.', 'the first day');
}));

// ── The week behind ──────────────────────────────────────────────────────────
const last = (n) => add(wk(-1), n);
serial('T12: the review counts what was planned and done, as the wrap beside it does', async () => {
  const run = async (o, title, done, told) => using({ now: at(MON), seed: plan(Object.assign({}, o, { seed: store(o.seed) })) }, async (app, p) => {
    await p.evaluate(() => openLocalWeekReview()); const t = await app.words('#weekReviewOverlay');
    assert(t.indexOf('WEEK 5 WRAPPED' + title) === 0 && t.indexOf('DONE' + done) > 0, done + ': ' + t.slice(0, 220));
    assert(told.test(await p.evaluate(() => _buildWeekReviewMsg())), 'the coach: ' + await p.evaluate(() => _buildWeekReviewMsg()));
  });
  const L = (n, t, h) => sess(last(n), t, null, { week: 5 });
  const FULL = 'Every planned day done.', SHORT = 'One short of the plan.';
  const three = { kt_sessions: [L(4, 'Legs'), L(0, 'Pull'), L(0, 'Push')] };
  await run({ seed: three }, FULL, '3 of 3 planned', /3 lifts \(Legs, Pull, Push\) on 2 days vs 3 planned activity days, 3 of them done\./);
  await using({ now: at(MON), seed: plan({ seed: store(three) }) }, async (app) => assert(/WRAPPED.*Three for three\..*3\/3Sessions/.test(await app.words('#screen')), 'the wrap: ' + (await app.words('#screen')).slice(0, 200)));
  await run({ seed: { kt_sessions: [L(4, 'Push'), L(0, 'Push'), L(0, 'Pull')] } }, SHORT, '2 of 3 planned', /on 2 days vs 3 planned activity days\./);   // Push twice is one planned day
  const mixed = { days: ['Push', 'Run', 'Pull', 'Rest', 'Yoga', 'Rest', 'Rest'] };
  await run(Object.assign({ seed: { kt_sessions: [L(2, 'Pull'), L(0, 'Push')], kt_runs: [jog(last(2), 5, '30:00')], kt_sports: [sport(last(2), 'Yoga')] } }, mixed), FULL, '4 of 4 planned', /on 2 days vs 4 planned activity days, 4 of them done\./);
  await run(Object.assign({ seed: { kt_sessions: [L(2, 'Pull'), L(0, 'Push')], kt_runs: [jog(last(0), 5, '30:00')], kt_sports: [sport(last(2), 'Cycling')] } }, mixed), SHORT, '3 of 4 planned', /3 of them done\./);   // a ride is no yoga
});
serial('T13: Sunday\u2019s wrap waits for Sunday\u2019s own session', async () => {
  const day = (hour, days, logs, edit) => ({ now: at(SUN, hour), seed: plan({ days, edit, seed: store(Object.assign({ kt_last_review_week: 6 }, logs)) }) });
  const LAST = ['Push', 'Rest', 'Pull', 'Rest', 'Rest', 'Rest', 'Legs'], two = [sess(WED, 'Pull', null, { week: 6 }), sess(MON, 'Push', null, { week: 6 })], ran = [jog(SUN, 5, '27:30')];
  const due = async (o) => { let r; await using(o, async (app, p) => { r = await p.evaluate(() => /WRAPPED/.test(document.getElementById('screen').textContent)); }); return r; };
  eq(await due(day(9, LAST, { kt_sessions: two, kt_runs: ran })), false, 'a run is not Sunday\u2019s legs');
  eq(await due(day(9, LAST, { kt_sessions: [sess(SUN, 'Legs', null, { week: 6 })].concat(two) })), true, 'legs done');
  eq(await due(day(18, LAST, { kt_sessions: two, kt_runs: ran })), true, 'the evening');
  eq(await due(day(9, undefined, { kt_sessions: two })), true, 'a rest Sunday');
  eq(await due(day(9, LAST.slice(0, 6).concat('Run'), { kt_sessions: two, kt_runs: ran })), true, 'a run Sunday\u2019s run');
  eq(await due(day(9, LAST.slice(0, 6).concat('Arms'), { kt_sessions: two }, (r) => r.weeks.forEach((w) => { w.arms = []; }))), true, 'a lift day with no lift in it is nothing to wait for');
});

// ── Loads by the week they are of ────────────────────────────────────────────
serial('T14: the 10% is named by the weeks it comes off', async () => {
  const flat = (more, week = 6) => ({ now: at(MON), seed: plan({ week, edit: (r) => { r.weeks.forEach((w) => { w.push[0].weight = 160; }); more(r); }, seed: Object.assign({}, QUIET, { kt_last_review_week: String(week), kt_last_prog_week: String(week), kt_round_snooze: '"' + MON + '"' }, store({ kt_sessions: STALL, kt_weights: { [BP]: 160 } })) }) });
  const go = async (app, p) => { const card = await slot(p, 'plateau'); await app.btn('Fix it'); return [card.replace(/^Bench Press has stalled for \d+ days\. /, ''), (await app.toast())[0].replace(/Undo$/, '')]; };
  await using(flat(() => {}), async (app, p) => {
    eq(await go(app, p), ['Take 10% off from this week on and build from there \u2014 applied for you.', 'Bench Press deloaded to 145 lb from this week on'], 'a working week');
    eq((await benchPlan(p)).slice(4), [160, 145, 145, 145, 145, 145, 145, 145], 'every week of it');
  });
  await using(flat((r) => light(r, 6, 95)), async (app, p) => {
    eq(await go(app, p), ['Take 10% off from next week on and build from there \u2014 applied for you.', 'Bench Press deloaded to 145 lb from next week on'], 'a lighter week');
    eq((await benchPlan(p)).slice(5, 8), [95, 145, 145], 'it keeps its own load');
  });
  await using(flat((r) => { light(r, 6, 95); light(r, 7, 95); }), async (app, p) => eq((await go(app, p))[1], 'Bench Press deloaded to 145 lb from week 8 on', 'two of them'));
  await using(flat((r) => light(r, 12, 95), 12), async (app, p) => {
    eq(await go(app, p), ['Only its working weight can come down, by 10% \u2014 no week ahead in the programme changes.', 'Bench Press working weight set to 145 lb \u2014 no week ahead changes'], 'the last week, a lighter one');
    eq((await benchPlan(p)).slice(10), [160, 95], 'and none does');
  });
});
serial('T14: in a lighter week the 10% comes off what the lift stands at, not off a climb it did not follow', async () => {
  const fix = async (o, name) => { let r; await using(o, async (app, p) => { await slot(p, 'plateau'); await app.btn('Fix it'); r = [(await app.toast())[0].replace(/Undo$/, ''), await p.evaluate((n) => getWeights()[n], name), await benchPlan(p)]; }); return r; };
  const at160 = (edit) => ({ now: at(MON), seed: plan({ edit, seed: Object.assign({}, QUIET, { kt_last_prog_week: '6' }, store({ kt_sessions: STALL, kt_weights: { [BP]: 160 } })) }) });
  const UP = [140, 150, 160, 170, 180, 110, 185, 190, 195, 200, 205, 120];
  let r = await fix(at160((r) => { r.weeks.forEach((w, i) => { w.push[0].weight = UP[i]; }); r.weeks[5].bName = 'DELOAD'; }), BP);
  eq([r[0], r[1], r[2].slice(4, 8)], ['Bench Press deloaded to 145 lb from next week on', 145, [180, 110, 145, 150]], 'mid-programme');
  r = await fix(at160((r) => { r.weeks.forEach((w, i) => { w.push[0].weight = UP[i]; }); r.weeks[5].bName = 'BUILD'; r.weeks[5].push[0].weight = 180; }), BP);
  eq(r.slice(0, 2), ['Bench Press deloaded to 145 lb from this week on', 145], 'a working week whose plan has run away from it: 10% off 180 lb was more than it stands at');
  r = await fix(at160((r) => { r.weeks.forEach((w) => { w.push[0].weight = 0; }); light(r, 6, 0); }), BP);
  eq(r.slice(0, 2), ['Bench Press deloaded to 145 lb from this week on', 145], 'no load in the plan: this week\u2019s changes too');
  // The working weight is the newest log\u2019s load. A lighter week\u2019s log, or an easy day\u2019s, says nothing of what the lift stands at.
  const after = (now, week, top, edit) => ({ now, seed: plan({ week, monday: week === 7 ? wk(1) : MON, edit: (r) => { r.weeks.forEach((w) => { w.push[0].weight = 160; }); edit(r); }, seed: Object.assign({}, QUIET, { kt_last_prog_week: String(week), kt_last_review_week: String(week), kt_last_weekwrap: '"' + (week === 7 ? MON : wk(-1)) + '"' }, store({ kt_sessions: top.concat(STALL), kt_weights: { [BP]: top[0].exercises[0].weight } })) }) });
  const L6 = (r) => light(r, 6, 95), done6 = [bench(MON, 95, 8, 6, { week: 6 })];
  r = await fix(after(at(WED), 6, done6, L6), BP);
  eq([r[0], r[1], r[2].slice(5, 8)], ['Bench Press deloaded to 145 lb from next week on', 145, [95, 145, 145]], 'a lighter week, its workout logged');
  r = await fix(after(at(wk(1)), 7, done6, L6), BP);
  eq([r[0], r[1], r[2].slice(5, 8)], ['Bench Press deloaded to 145 lb from this week on', 145, [95, 145, 145]], 'the Monday after it');
  r = await fix(after(at(WED), 6, [bench(MON, 100, 8, 6, { week: 6 })], () => {}), BP);
  eq(r.slice(0, 2), ['Bench Press deloaded to 145 lb from this week on', 145], 'an easy day');
  // brought down since the last workout (the coach, Routines): 10% off that, never back up
  r = await fix({ now: at(MON), seed: plan({ edit: (r) => r.weeks.forEach((w, i) => { w.push[0].weight = i < 5 ? 160 : 140; }), seed: Object.assign({}, QUIET, { kt_last_prog_week: '6' }, store({ kt_sessions: STALL, kt_weights: { [BP]: 140 } })) }) }, BP);
  eq(r.slice(0, 2), ['Bench Press deloaded to 125 lb from this week on', 125], 'a load brought down since');
  // the app\u2019s own starter plan in its last week, the lift still where week 3 had it
  await using({ now: at(MON), seed: none(Object.assign({}, QUIET, { kt_last_review_week: '8' })) }, async (app, p) => {
    const [name, from] = await p.evaluate((days) => {
      applyStarterRoutine({ goal: 'muscle', days: 3, runs: 0, equip: 'full', exp: 1 }); _setWeek(8);
      const W = getCustomRoutine().weeks, n = W[0].push[0].name, w = W[2].push[0].weight, own = getWeights(); own[n] = w; lsSet('kt_weights', own);
      lsSet('kt_sessions', days.map((d, i) => ({ id: i + 1, date: d, type: 'Push', week: 7 - i, note: '', prs: [], exercises: [{ name: n, isMain: true, sets: 4, reps: Array(4).fill(i === 3 ? 10 : 8), weight: w, weightLog: Array(4).fill(w), rpe: 8 }] })));
      lsSet('kt_last_prog_week', 8); lsDel('kt_last_plateau_week'); lsSet('kt_round_snooze', todayISO()); render(); return [n, w];
    }, [wk(-1), wk(-2), wk(-3), wk(-4)]);
    await slot(p, 'plateau'); await app.btn('Fix it'); const now = await p.evaluate((n) => getWeights()[n], name);
    assert(now < from && now >= from * 0.85, name + ' came down: ' + from + ' to ' + now);
  });
});
serial('T14: a week that names no load is lifted at the working weight: the weeks after it move too', async () => {
  const tap = async (o, id, btn, get) => { let r; await using(o, async (app, p) => { await slot(p, id); await app.btn(btn); r = [(await app.toast())[0].replace(/Undo$/, ''), await p.evaluate((n) => getWeights()[n], BP), await get(p)]; }); return r; };
  const UP = [140, 150, 160, 160, 160, 0, 160, 165, 170, 175, 180, 120], up = (r) => r.weeks.forEach((w, i) => { w.push[0].weight = UP[i]; });
  const day = (edit, logs, more) => ({ now: at(MON), seed: plan({ edit, seed: Object.assign({}, QUIET, more, store({ kt_sessions: logs, kt_weights: { [BP]: 160 } })) }) });
  eq(await tap(day((r) => { up(r); r.weeks[5].bName = 'DELOAD'; }, STALL, { kt_last_prog_week: '6' }), 'plateau', 'Fix it', benchPlan), ['Bench Press deloaded to 145 lb from this week on', 145, [140, 150, 160, 160, 160, 0, 145, 150, 155, 160, 165, 110]], 'the 10%, in a lighter week without a load');
  const CLEAN = [bench(wk(-1), 160, 8, 7, { week: 5 })];
  eq((await tap(day(up, CLEAN), 'progression', 'Apply +5 lb', benchPlan)).slice(1), [165, [140, 150, 160, 160, 160, 0, 165, 170, 175, 180, 185, 122.5]], 'the +5, in a working week without one');
  eq((await tap(day((r) => { up(r); load(r, 7, 170); }, CLEAN), 'progression', 'Apply +5 lb', benchPlan)).slice(1), [165, [140, 150, 160, 160, 160, 0, 170, 165, 170, 175, 180, 120]], 'and a plan that gives more already is left as it is');
});
serial('T14: a lift on a heavy and a light day keeps the two apart', async () => {
  const two = (r) => { r.weeks.forEach((w) => { w.push[0].weight = 160; w.legs.push({ name: BP, sets: 3, reps: 8, rpe: 7, weight: 120 }); }); }, days = (p) => p.evaluate(() => { const w = getCustomRoutine().weeks[6]; return [w.push[0].weight, w.legs[w.legs.length - 1].weight]; });
  const day = (logs, more) => ({ now: at(MON), seed: plan({ edit: two, seed: Object.assign({}, QUIET, more, store({ kt_sessions: logs, kt_weights: { [BP]: 120 } })) }) });
  const easy = [sess(wk(-1), 'Legs', { [BP]: [[120, 8], [120, 8], [120, 8]] }, { week: 5 })];
  await using(day(easy.concat(STALL), { kt_last_prog_week: '6' }), async (app, p) => { await slot(p, 'plateau'); await app.btn('Fix it'); eq([(await app.toast())[0].replace(/Undo$/, ''), await days(p)], ['Bench Press deloaded to 145 lb from this week on', [145, 110]], '10% off each'); });
  await using(day(easy.concat([bench(wk(-1), 160, 8, 7, { week: 5 })])), async (app, p) => { await slot(p, 'progression'); await app.btn('Apply +5 lb'); eq(await days(p), [165, 125], 'a step on each'); });
});
serial('T15: a carry from a lighter week names the week whose load it beats', async () => {
  const day = (now, week, edit, logWeek) => ({ now, seed: plan({ week, monday: week === 7 ? wk(1) : MON, edit, seed: Object.assign({}, { kt_last_weekwrap: '"' + (week === 7 ? MON : wk(-1)) + '"', kt_last_review_week: String(week) }, store({ kt_sessions: [bench(week === 7 ? SUN : MON, 180, 8, 8, { week: 6 })] })) }) });
  const L = (r) => { light(r, 6, 100); load(r, 7, 165); };
  await using(day(at(TUE), 6, L), async (app, p) => eq(await slot(p, 'carry'), 'Bench Press went 180 lb \u2014 your next working week asks for 165 lb. Carry it forward?', 'in it'));
  await using(day(at(wk(1)), 7, L), async (app, p) => eq(await slot(p, 'carry'), 'Bench Press went 180 lb \u2014 this week asks for 165 lb. Carry it forward?', 'the Monday after'));
  await using(day(at(TUE), 6, (r) => load(r, 6, 160)), async (app, p) => eq(await slot(p, 'carry'), 'Bench Press went 180 lb \u2014 the plan said 160 lb. Carry it forward?', 'a working week: as before'));
});

// ── A rest day with something open ───────────────────────────────────────────
const PENDING = 'Nothing new is planned today. Push from Monday is still open: do it now, or skip it and rest.', REST = 'No lifts, no runs. Walk, stretch, eat well \u2014 recovery is part of the work.';
serial('T20: a rest day\u2019s card knows the lift still open, and a day it cannot read', async () => {
  await using({ now: at(TUE), seed: plan({ seed: store({ kt_sessions: [sess(add(MON, -3), 'Legs', null, { week: 5 })] }) }) }, async (app) => {
    eq((await app.card())[0], PENDING, 'open');
    await app.wait(200); await app.btn('Skip it, stay on plan'); eq((await app.card())[0], REST, 'skipped, at once');
  });
  await using({ seed: plan({ days: ['Push', 'Rest', 'Sauna', 'Rest', 'Legs', 'Rest', 'Rest'] }) }, async (app) => eq((await app.card())[0], 'I can\u2019t read what today is set to. Choose it above, or train anything below.', 'unreadable'));
});
serial('T20: a missed day by its own name, whatever signs are in it', () => using({ now: at(TUE), seed: plan({ edit: (r) => { r.dayNames = { Push: 'Chest <b>& Arms' }; }, seed: store({ kt_sessions: [sess(add(MON, -3), 'Legs', null, { week: 5 })] }) }) }, async (app) => {
  eq((await app.hero())[2], 'Monday\u2019s chest <b>& arms session wasn\u2019t logged. Do it today, or skip it and stay on plan.', 'as it was typed');
}));
serial('T21: with another day still open a skip is not back on plan', () => using({ now: at(WED), seed: plan({ days: ['Push', 'Pull', 'Rest', 'Rest', 'Legs', 'Rest', 'Rest'], seed: store({ kt_sessions: [sess(add(MON, -3), 'Legs', null, { week: 5 })] }) }) }, async (app) => {
  await app.btn('Skip it, stay on plan'); eq([(await app.toast())[0], (await app.hero())[1]], ['Pull skipped', 'Push still open.'], 'one of two');
  await app.btn('Skip it, stay on plan'); eq([(await app.toast())[0], (await app.hero())[1]], ['Push skipped \u2014 back on plan', 'No workout.'], 'both');
}));

// ── Figures ──────────────────────────────────────────────────────────────────
serial('T22: one workout\u2019s volume is one whole number on every card', async () => {
  for (const [sets, want] of [[[[118.9, 8], [118.9, 8], [118.9, 8]], '1,295'], [[[95.1, 10], [95.1, 10], [95.1, 10]], '1,294']]) await using({ now: at(WED, 19), seed: plan({ seed: Object.assign({ kt_unit_w: 'kg' }, store({ kt_sessions: [sess(WED, 'Pull', { 'Barbell Row': sets }, { week: 6 })] })) }) }, async (app, p) => {
    const hero = (await app.hero())[2].match(/\u00b7 ([\d,.]+) kg/)[1], done = await app.words('#screen [data-m05="today-vol"]'), tile = (await app.words('#screen .kt-glance-val')).replace(/ ?kg/, '');
    await p.evaluate(() => openCompleteSheet({ rec: getSessions()[0], planned: 1 })); const sheet = (await app.words('#completeSheetOverlay .kt-cmp-val')).replace(/ ?kg/, '');
    eq([hero, done, tile, sheet], [want, want, want, want], 'headline, done card, tile, COMPLETE');
  });
});
serial('T23: a new round names what it starts from, not every lift', () => using({ now: at(MON), seed: plan({ week: 1, edit: (r) => { r.cycle = 2; }, seed: store({ kt_round_intro: { cycle: 2, top: [{ name: BP, to: 167.5 }], until: wk(1) } }) }) }, async (app, p) => {
  eq(await slot(p, 'roundintro'), 'Starting from what you proved last round: Bench Press 167.5 lb.', 'one lift logged');
}));
