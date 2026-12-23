// 148: Run, Body, the activity tabs, + and the starter plan say what is so. Each case is a screen the owner can open,
// read as it stands there, that said something else than the log, the plan and the clock hold on the page before it
// (web 20261223-68):
// - an activity's own tab: its days are the plan's, with the note planned for it; no promise the schedule cannot keep;
//   the empty list names the form above it.
// - Run: the review compares pace and never time, and BEST is the log's best; an old programme's runs are read whole.
// - Body: a goal passed is reached; the trend is of the last weeks, and an old weigh-in has its day.
// - the AI fills say what went wrong. +: REST DAY needs a programme under way, TRY IT an activity never logged.
// - Apple Health: auto-log counts what it logged; an activity's editor promises what the run's does.
// - the starter plan: reps as built, distances in the owner's unit, no word of loads for a plan without any.
// FP148_PAGE and FP148_ONLY, the days and the pages: tests/lib/planned.js.
const { serial, J, eq, assert, at, add, MON, TUE, WED, THU, FRI, SAT, SUN, wk, sess, jog, sport, weighed, plan, none, store, using } = require('../lib/planned');

const KEY = { kt_apikey: 'sk-ant-test' };
const TABS = (...ids) => ({ kt_log_tabs: J(ids) });
const screenText = (app) => app.words('#screen');

// ── An activity's own tab ────────────────────────────────────────────────────
const YOGA = ['Push', 'Yoga', 'Pull', 'Rest', 'Legs', 'Rest', 'Rest'];
const FLOW = (r) => { r.weeks[5].sports = { Tue: { type: 'Yoga', note: 'Flow, 40 min' } }; };
const sched = async (app, tab) => { await app.sub(tab || 'Yoga'); return app.words('#screen .card:has(h2)'); };
serial('its schedule: the days the plan has, after an edit too, with the note that is its own', async () => {
  await using({ now: at(FRI), seed: plan({ days: YOGA, edit: FLOW, seed: TABS('Yoga') }) }, async (app, p) => {
    eq(await sched(app), 'Week 6 Yoga ScheduleTuesday \u00b7 YogaFlow, 40 min', 'as planned');
    await p.evaluate(() => { setWeekPlanDay(4, 'Yoga'); setWeekPlanDay(1, 'Push'); });
    eq(await sched(app), 'Week 6 Yoga ScheduleFriday \u00b7 YogaNo specific plan \u2014 log whatever you do.', 'Friday for Tuesday');
    await app.sub('Workout'); eq((await app.hero()).slice(0, 2), ['Yoga', 'today.'], 'as Today says');
  });
  await using({ now: at(WED), seed: plan({ days: ['Rest', 'Push', 'Cycling', 'Pull', 'Yoga', 'Legs', 'Rest'], edit: (r) => { r.weeks[5].sports = { Mon: { type: 'Cycling', note: 'Easy hour.' }, Wed: { type: 'Yoga', note: 'Flow, 40 min' } }; }, seed: TABS('Cycling') }) }, async (app) => {
    eq(await sched(app, 'Bike'), 'Week 6 Cycling ScheduleWednesday \u00b7 CyclingNo specific plan \u2014 log whatever you do.', 'the day it was moved to, without the yoga\u2019s note');
    await app.sub('Workout'); assert((await app.hero())[2].indexOf('Flow') < 0, 'nor on Today: ' + (await app.hero())[2]);
  });
});
serial('its empty line sends nobody where it cannot be added', async () => {
  const line = async (o, want, what) => using({ seed: plan(o) }, async (app) => eq(await sched(app), 'Week 6 Yoga ScheduleNo Yoga scheduled this week.' + want, what));
  await line({ seed: TABS('Yoga') }, 'Log it below any day.', 'the schedule does not offer it');
  await line({ edit: (r) => { r.weeks[8].weekPlan = YOGA; }, seed: TABS('Yoga') }, 'Add it via Edit split on the Workout tab.', 'it does: another week has it');
  await line({ seed: Object.assign(TABS('Yoga'), KEY) }, 'Ask the Coach to add it to your routine.', 'with a key, the Coach can');
});
serial('its empty list names the form above it', () => using({ seed: plan({ seed: TABS('Yoga') }) }, async (app) => {
  await app.sub('Yoga'); eq(await app.words('#screen .empty'), 'No activities logged yet.Log your first one above.', 'the foot');
}));

// ── The run review ───────────────────────────────────────────────────────────
const review = (p) => p.evaluate(() => { const h = document.querySelector('#screen .kt-ledger-hd'); return h ? [...h.parentElement.children].map((r) => [...r.children].map((c) => c.textContent).join(' | ')) : null; });
const seedRuns = (runs, more) => ({ seed: plan({ seed: Object.assign(store({ kt_runs: runs }), more || {}) }) });
const saveRun = async (app, p, km, time) => { await app.sub('Run'); await app.btn('Log a run'); await p.fill('#kt-rlog-dist', String(km)); await p.fill('#kt-rlog-time', time); await app.btn('Save run'); };
serial('the review: BEST is the log\u2019s best, and it stands among the rows', async () => {
  const older = [jog(add(MON, -1), 5, '28:00'), jog(add(MON, -4), 5, '28:30'), jog(add(MON, -7), 5, '29:00')], fast = jog(add(MON, -12), 5, '24:10');
  await using(seedRuns(older.concat(fast)), async (app, p) => {
    await saveRun(app, p, 5, '27:00');
    eq(await review(p), ['VS YOUR 5KS', 'Dec 2, 2026 | 4:50 /KM \u00b7 BEST', 'Dec 10, 2026 | 5:42 /KM \u00b7 +52 S', 'Dec 13, 2026 | 5:36 /KM \u00b7 +46 S', 'Today | 5:24 /KM \u00b7 +34 S'], 'just saved');
    await app.tab('progress'); await app.tab('log'); await app.sub('Run');
    eq((await review(p)).length, 5, 'and from the log');
  });
  await using(seedRuns(older), async (app, p) => {
    await saveRun(app, p, 5, '27:00');
    eq(await review(p), ['VS YOUR 5KS', 'Dec 7, 2026 | 5:48 /KM \u00b7 +24 S', 'Dec 10, 2026 | 5:42 /KM \u00b7 +18 S', 'Dec 13, 2026 | 5:36 /KM \u00b7 +12 S', 'Today | 5:24 /KM \u00b7 BEST'], 'the best is today\u2019s');
  });
  await using(seedRuns([]), async (app, p) => { await saveRun(app, p, 5, '27:00'); eq(await review(p), null, 'one run alone: nothing to compare'); });
});
serial('the review: runs of different lengths by pace, in the unit on screen', async () => {
  const runs = [jog(MON, 5, '27:00'), jog(add(MON, -4), 5.05, '27:10')], GOAL = { kt_run_goal: '5:30' };
  await using(seedRuns(runs, GOAL), async (app, p) => {
    await saveRun(app, p, 4.6, '26:40');
    eq(await review(p), ['VS YOUR 5KS', 'Dec 10, 2026 | 5:23 /KM \u00b7 BEST', 'Dec 14, 2026 | 5:24 /KM \u00b7 +1 S', 'Today | 5:48 /KM \u00b7 +25 S'], 'the shortest took less time and was the slowest');
    assert(/GOAL 5:30 \u2192 5:48 \u00b7 \+18 S\/KM/.test(await screenText(app)), 'the chip over it gives the same pace');
  });
  await using(seedRuns(runs, Object.assign({ kt_unit_d: 'mi' }, GOAL)), async (app, p) => {
    await saveRun(app, p, 2.86, '26:40');
    eq(await review(p), ['VS YOUR 3 MI', 'Dec 10, 2026 | 8:39 /MI \u00b7 BEST', 'Dec 14, 2026 | 8:41 /MI \u00b7 +2 S', 'Today | 9:20 /MI \u00b7 +41 S'], 'miles');
  });
});
// an older programme keeps its runs beside the plan, as runTue and runSat
serial('Run and Today read an old programme\u2019s runs', () => using({ now: at(TUE), seed: plan({ days: ['Push', 'Run', 'Pull', 'Rest', 'Legs', 'Run', 'Rest'], edit: (r) => r.weeks.forEach((w) => { delete w.runs; w.runTue = { type: 'tempo', km: 6, hr: 150 }; w.runSat = { type: 'long', distance: 12 }; }) }) }, async (app, p) => {
  eq((await app.hero()).slice(0, 2), ['6 km run', 'today.'], 'Today');
  await app.sub('Run'); eq(await app.hero(), ['6 km', 'today.', 'HR cap 150 bpm. Tempo run today, 6 km.'], 'the headline');
  eq(await p.$$eval('#screen .kt-run-row-main', (e) => e.map((r) => r.textContent)), ['TUETempo run6 kmHR <150', 'SATLong run12 km'], 'this week');
}));

// ── Body ─────────────────────────────────────────────────────────────────────
const body = (rows, more, now) => ({ now: now || at(WED), seed: plan({ seed: Object.assign(store({ kt_bw: rows.map(([d, w]) => weighed(d, w)) }), { kt_bw_goal: '' }, more || {}) }) });
const bodyHero = async (app) => { await app.sub('Body'); return (await app.hero()).concat(/Goal reached/.test(await screenText(app)) ? 'reached' : 'not yet'); };
serial('Body: past its goal a weight has reached it, on both lines', async () => {
  const down = (w) => [[TUE, w], [add(MON, -7), 185], [add(MON, -14), 190]];
  for (const w of [178, 174]) await using(body(down(w), { kt_bw_goal: '180' }), async (app) => { const h = await bodyHero(app); eq([h[2].split(' \u00b7 ').pop(), h[3]], ['goal reached.', 'reached'], w + ' lb'); });
  await using(body([[TUE, 183], [add(MON, -14), 170]], { kt_bw_goal: '180', kt_unit_w: 'kg' }), async (app) => { const h = await bodyHero(app); eq([h[2].split(' \u00b7 ').pop(), h[3]], ['goal reached.', 'reached'], 'upwards, in kg'); });
  await using(body([[TUE, 182], [add(MON, -14), 190]], { kt_bw_goal: '180' }), async (app) => { const h = await bodyHero(app); eq([h[2].split(' \u00b7 ').pop(), h[3]], ['2 lb to goal.', 'not yet'], 'short of it'); });
});
serial('Body: the trend is of the last weeks', async () => {
  const JULY = [[add(MON, -150), 190], [add(MON, -155), 192], [add(MON, -160), 193]];
  await using(body([[TUE, 184], [add(MON, -6), 183], [add(MON, -13), 181.5], [add(MON, -20), 180]].concat(JULY)), async (app) => eq(await bodyHero(app), ['184 lb,', 'trending up.', '+1.3 lb a week.', 'not yet'], 'up for three weeks, down since the summer'));
  await using(body([[TUE, 184]].concat(JULY)), async (app) => eq((await bodyHero(app)).slice(0, 2), ['184 lb,', 'on the scale.'], 'one weigh-in in months: no trend'));
  await using(body([[TUE, 180], [add(TUE, -28), 184], [add(TUE, -56), 188]]), async (app) => eq((await bodyHero(app)).slice(0, 3), ['180 lb,', 'trending down.', '\u22121 lb a week.'], 'once every four weeks'));
});
serial('Body: an old weigh-in has its day, and no rate', async () => {
  const JUNE = [['2026-06-17', 178], ['2026-06-10', 180]];
  await using(body(JUNE, { kt_bw_goal: '170' }), async (app) => eq((await bodyHero(app)).slice(0, 3), ['178 lb,', 'on Jun 17.', '8 lb to goal.'], 'half a year old'));
  await using(body(JUNE, {}, at('2027-01-13')), async (app) => eq((await bodyHero(app)).slice(0, 2), ['178 lb,', 'on Jun 17, 2026.'], 'of last year'));
  await using(body([[add(WED, -27), 178], [add(WED, -34), 180]]), async (app) => eq((await bodyHero(app)).slice(0, 3), ['178 lb,', 'trending down.', '\u22122 lb a week.'], 'under four weeks: as before'));
});

// ── The AI fills ─────────────────────────────────────────────────────────────
const AI = `(function(){ const real = window.fetch; window.fetch = (u, o) => /anthropic/.test(String(u)) ? Promise.resolve(new Response(JSON.stringify(window.__say || {}), { status: window.__status || 200 })) : real(u, o); })();`;
const answer = (p, status, text) => p.evaluate(([s, t]) => { window.__status = s; window.__say = t === null ? { type: 'error' } : { content: [{ type: 'text', text: t }] }; document.getElementById('toast').textContent = ''; }, [status, text]);
const REFUSED = 'Your API key was refused. Check it in Settings.', SILENT = 'The AI is not answering. Try again, or fill it in yourself.', NOTHING = 'Nothing found to fill in. Add a duration or a detail.';
serial('an AI fill says whether it was refused, unanswered or empty', () => using({ init: AI, seed: plan({ seed: Object.assign(TABS('Yoga', 'Cycling'), KEY) }) }, async (app, p) => {
  await app.sub('Yoga'); await p.fill('#spAIDesc', 'an hour of flow');
  const got = [];
  for (const [s, t] of [[401, null], [403, null], [529, null], [200, '{}'], [200, 'null'], [200, '{"duration":"about an hour","date":"last week"}'], [200, '{"duration":60}']]) {
    await answer(p, s, t); await app.btn('Fill fields with AI');
    await p.waitForFunction(() => document.getElementById('toast').textContent && !document.getElementById('spAIBtn').disabled); got.push(await app.toast());
  }
  eq(got, [[REFUSED, true], [REFUSED, true], [SILENT, true], [NOTHING, true], [NOTHING, true], [NOTHING, true], ['Fields filled \u2014 review and log', false]], 'the seven answers');
  eq(await p.evaluate(() => [document.getElementById('spDuration').value, document.getElementById('spDate').value]), ['60', WED], 'the form');
  // gone before the answer: to another tab, and to another activity's form
  const CLOSED = ['The form was closed before the AI answered.', true];
  for (const to of ['Workout', 'Bike']) {
    await app.sub('Yoga'); await p.fill('#spAIDesc', 'an hour of flow'); await answer(p, 200, '{"duration":60,"notes":"flow"}');
    await p.evaluate(() => { const f = window.fetch; window.fetch = (u, o) => f(u, o).then((r) => new Promise((go) => { window.__go = () => go(r); })); });
    await app.btn('Fill fields with AI'); await app.sub(to); await p.evaluate(() => window.__go()); await p.waitForFunction(() => document.getElementById('toast').textContent);
    eq([await app.toast(), await p.evaluate(() => (document.getElementById('spDuration') || {}).value || '')], [CLOSED, ''], 'gone to ' + to);
    await p.reload(); await p.waitForSelector('.log-subtab');
  }
  await p.evaluate(() => { openExLib(); toggleLibAdd(); });
  await p.fill('#exAddName', 'Zercher Squat');
  for (const [s, want] of [[401, REFUSED], [529, SILENT]]) {
    await answer(p, s, null); await p.click('#exlibAIBtn'); await p.waitForFunction(() => document.getElementById('toast').textContent && !document.getElementById('exlibAIBtn').disabled);
    eq(await app.toast(), [want, true], 'the library: ' + s);
  }
}));

// ── + ────────────────────────────────────────────────────────────────────────
const tiles = async (app, p) => { await app.sub('+'); return p.$$eval('#screen .kt-sport-tile', (e) => e.map((t) => t.textContent.replace(/[^\x20-\x7e]/g, '').trim())); };
const has = (list, name, tag, what) => assert(list.some((t) => t.indexOf(name) >= 0 && t.indexOf(tag) >= 0), what + ': ' + J(list));
serial('+: a rest day is a programme\u2019s, and only while it runs', async () => {
  const noon = at(WED, 13), rest = ['Push', 'Rest', 'Rest', 'Rest', 'Legs', 'Rest', 'Rest'], says = (l) => l.some((t) => /REST DAY/.test(t));
  await using({ now: noon, seed: none() }, async (app, p) => { const l = await tiles(app, p); eq(says(l), false, 'no programme'); has(l, 'Yoga', 'TRY IT', 'no programme'); });
  await using({ now: noon, seed: plan({ week: 1, monday: wk(1), days: rest }) }, async (app, p) => eq(says(await tiles(app, p)), false, 'before week 1'));
  await using({ now: noon, seed: plan({ days: rest }) }, async (app, p) => has(await tiles(app, p), 'Yoga', 'REST DAY', 'a rest day of the plan'));
});
serial('+: AGAIN for what is in the log, TRY IT for what never was', async () => {
  const logs = [sport(TUE, 'Yoga'), sport(MON, 'Yoga'), sport(add(MON, -1), 'Hiking')];
  await using({ now: at(WED, 13), seed: plan({ seed: store({ kt_sports: logs }) }) }, async (app, p) => { const l = await tiles(app, p); has(l, 'Yoga', 'AGAIN', 'Yoga'); has(l, 'Hiking', 'AGAIN', 'Hiking'); });
  await using({ now: at(WED, 13), seed: plan({ seed: store({ kt_sports: logs.slice(0, 1) }) }) }, async (app, p) => { const l = await tiles(app, p); has(l, 'Yoga', 'AGAIN', 'Yoga'); has(l, 'Hiking', 'TRY IT', 'Hiking'); });
});

// ── Apple Health ─────────────────────────────────────────────────────────────
const HEALTH = "Capacitor.Plugins.TrovoHealth = Object.assign({}, Capacitor.Plugins.TrovoHealth, { fetchRuns: () => Promise.resolve({ runs: window.__hk || [] }) });";
const hk = (h, km, type) => ({ uuid: 'u' + h, startDate: at(WED, h).toISOString(), endDate: at(WED, h, 40).toISOString(), durationSec: 2400, distanceKm: km, type: type || 'Run', avgHr: 140 });
serial('auto-log says how many workouts it logged', async () => {
  const says = (list, want, what) => using({ native: true, init: HEALTH, now: at(WED, 12), seed: plan({ seed: { kt_hk_last_sync: String(at(MON).getTime()), kt_hk_imported: '[]', kt_autolog_runs: '1' } }) }, async (app, p) => {
    await p.evaluate((l) => { window.__hk = l; checkRecentHealthRun(Date.now() - 12 * 3600e3); }, list);
    await p.waitForFunction((n) => getRuns().length + getSportLogs().length === n, list.length);
    eq((await app.toast())[0], want, what);
  });
  await says([hk(6, 6.2), hk(8, 3), hk(10, 20, 'Cycling')], '3 workouts logged from Apple Health', 'two runs and a ride');
  await says([hk(6, 6.2), hk(8, 3)], '2 workouts logged from Apple Health', 'two runs');
  await says([hk(6, 6.2)], 'Run logged from Apple Health \u00b7 6.2 km', 'one run');
  await says([hk(10, 20, 'Cycling')], 'Cycling logged from Apple Health', 'one ride');
});
serial('an activity from Apple Health: its editor promises what the run\u2019s does', () => using({ seed: plan({ seed: store({ kt_sports: [sport(TUE, 'Cycling', {}, { id: 71, notes: 'From Apple Health' })], kt_runs: [jog(TUE, 5, '27:00', { id: 72, note: 'From Apple Health' })] }) }) }, async (app, p) => {
  const SAID = 'From Apple Health \u2014 edits change this log, not the workout in Health.';
  await p.evaluate(() => openSportLogEditor(71)); assert((await app.words('#sportLogEditOverlay')).indexOf(SAID) > 0, 'the activity: ' + (await app.words('#sportLogEditOverlay')).slice(0, 160));
  await p.evaluate(() => { closeSportLogEditor(); openRunEditor(72); }); eq(await app.words('#runEditOverlay .kt-re-src'), SAID, 'the run');
}));

// ── The starter plan ─────────────────────────────────────────────────────────
const si = (app) => app.words('#starterOverlay');
const pick = (p, t) => p.click('#starterOverlay button:has(div:text-is("' + t + '"))');
const built = (p, a) => p.evaluate((a) => buildStarterRoutine(a), a);
serial('the starter plan: each goal names the reps its working weeks ask for', () => using({ seed: none() }, async (app, p) => {
  await p.evaluate(() => openStarterIntake());
  const said = await p.$$eval('#starterOverlay button > div', (e) => e.map((d) => d.children[1].textContent.match(/(\d+)-(\d+) reps$/)).map((m) => m && [+m[1], +m[2]]));
  const is = [];
  for (const goal of ['muscle', 'strength', 'lean', 'moving']) {
    const reps = (await built(p, { goal, days: 5, runs: 0, equip: 'full', exp: 1 })).weeks.slice(0, 7).reduce((l, w) => l.concat(['push', 'pull', 'legs', 'arms', 'legs2'].reduce((a, k) => a.concat(w[k].map((x) => x.reps)), [])), []);
    is.push([Math.min(...reps), Math.max(...reps)]);
  }
  eq(said, is, 'said against built'); eq(said[0], [6, 10], 'Build muscle');
}));
serial('the starter plan: its runs in the unit on screen', async () => {
  for (const [unit, one, two] of [['km', 'Easy 3 km', '3 km + 5 km, easy pace'], ['mi', 'Easy 1.86 mi', '1.86 mi + 3.11 mi, easy pace']]) await using({ seed: none({ kt_unit_d: unit }) }, async (app, p) => {
    await p.evaluate(() => openStarterIntake()); await pick(p, 'Build muscle'); await pick(p, '3 days');
    const t = await si(app); assert(t.indexOf(one) > 0 && t.indexOf(two) > 0, unit + ': ' + t);
  });
});
serial('the starter plan with nothing to load: no question about loads and no word of them', async () => {
  let plans;
  await using({ seed: none() }, async (app, p) => {
    await p.evaluate(() => openStarterIntake());
    for (const t of ['Get stronger', '5 days', 'Not for me', 'Bodyweight']) await pick(p, t);
    const t = await si(app);
    assert(t.indexOf('READY') > 0 && t.indexOf('How long have you trained?') < 0, 'four questions: ' + t.slice(0, 80));
    assert(t.indexOf('8 weeks \u2014 the sets get harder from week 4.') > 0 && t.indexOf('Bodyweight-built. Starts easy on purpose.') > 0 && !/loads climb|calibrates/.test(t), 'the reveal: ' + t.slice(-330));
    assert(/Legs BSINGLE-LEG FOCUS/.test(t), 'the second leg day: ' + t);
    await p.click('#starterOverlay button:has-text("Back")'); assert((await si(app)).indexOf('What do you have to lift?') > 0, 'Back: the question before');
    await pick(p, 'Full gym'); assert((await si(app)).indexOf('How long have you trained?') > 0, 'with a gym it is asked');
    await pick(p, 'A year or so'); const f = await si(app); assert(/loads climb from week 4/.test(f) && /Legs BHINGE PATTERN/.test(f), 'and its loads climb: ' + f.slice(-330));
    plans = [await built(p, { goal: 'muscle', days: 3, runs: 0, equip: 'bw' }), await built(p, { goal: 'lean', days: 3, runs: 0, equip: 'bw' }), await built(p, { goal: 'muscle', days: 3, runs: 0, equip: 'db', exp: 0 }), await built(p, { goal: 'strength', days: 3, runs: 0, equip: 'bw' })];
    eq(await p.evaluate(() => ['muscle', 'strength', 'lean', 'moving'].map((goal) => { const w = buildStarterRoutine({ goal, days: 3, runs: 0, equip: 'full', exp: 1 }).weeks[0]; return w.push[0].rpe + ': ' + /Leave (\w+) reps/.exec(w.wkNote)[1]; })), ['7: three', '7: three', '7: three', '6: four'], 'weeks 1 to 3: the reps left are those of the effort asked for');
  });
  const note = (r, week) => { let n; return using({ now: at(MON), seed: plan({ week, edit: (x) => { Object.keys(x).forEach((k) => delete x[k]); Object.assign(x, JSON.parse(J(r))); } }) }, async (app) => { n = (await app.hero())[2].replace(/^.*This week: /, ''); }).then(() => n); };
  eq([await note(plans[0], 4), await note(plans[0], 7)], ['Fewer reps, harder ones. Slow every rep down.', 'Fewer reps, each one clean. Rest long, move sharp.'], 'Today in weeks 4 and 7');
  eq(await note(plans[3], 7), 'Hardest week of the block. Rest long, move sharp.', 'where week 7 asks for more');
  eq(await note(plans[1], 4), 'Same reps, harder ones. Slow every rep down.', 'where the reps stay');
  eq(await note(plans[2], 4), 'Load climbs each week. Same bar speed, more weight.', 'with dumbbells');
  eq(await note(plans[2], 7), 'Heaviest week of the block. Rest long, move sharp.', 'and their week 7');
});
