// 145: the Progress tab says what is so (rows R1 to R12). Each case is a screen the owner can open, read as it stands
// there, that said something else than it counts on the page before it (web 20261223-8):
// - R1: Weekly distance has every week of its span, 0 where none was run, ten at most.
// - R2: the distance on Runs is called all-time; this week's follows it.
// - R3: Compare reads a run's time as the day sheet does (it did before too: held here).
// - R4: the sentence about body weight rounds as body weight.
// - R5: the streak's sentence counts training days under a programme, days in a row without one, and promises a day
//   only when that day is a training day.
// - R6: with no programme: no week, no "of" beside the days, no week stepper.
// - R7: the sentence about the programme knows its first week, its last, its end and one that has not started.
// - R8: the calendar moves on with the month, unless the owner has paged to another.
// - R9: the empty page promises what comes, and when; the empty Sports card names the button.
// - R10: the 5k goal is a time; no goal set, none shown.
// - R11: a tie is no loss.
// - R12: a workout with no lifts offers no Edit sets.
// - R13: a milestone earned is not the next one too, and the gold streak chip says the streak there is.
// - R14: the reminders follow a round the moment it is set, and go with the programme.
// - R15: the Monday review of a week that planned nothing says so.
// FP145_PAGE=<file> runs the cases on another page text, to show which fail on an older page; FP145_ONLY=<regex> runs
// some of them: neither is ever a pass of the spec. What else a change moves on the tab: tools/page-beside.js.
const { boot, assert, run, SEED } = require('../lib/harness');

const PAGE = process.env.FP145_PAGE ? require('fs').readFileSync(process.env.FP145_PAGE, 'utf8') : null;
const ONLY = process.env.FP145_ONLY ? new RegExp(process.env.FP145_ONLY) : null;
if (PAGE || ONLY) { process.exitCode = 1; process.on('exit', () => console.error('  FP145_PAGE or FP145_ONLY is set: not a pass of spec 145')); }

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
const MON = '2026-12-14', TUE = add(MON, 1), WED = add(MON, 2), THU = add(MON, 3), SAT = add(MON, 5), SUN = add(MON, 6);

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
  const seed = Object.assign({}, opts.seed || {});
  if (opts.hero) seed.kt_progress_hero = J({ date: isoOf(now), pick: opts.hero });   // the day's sentence, drawn once a day
  const app = await boot(Object.assign(PAGE ? { html: PAGE } : {}, opts, { seed, clock: { time: now } }));
  const p = app.page, S = '#screen ';
  p.setDefaultTimeout(5000);
  app.tab = (t) => p.click('.tab[data-tab="' + t + '"]');
  app.seg = (t) => p.click(S + '.kt-prog-toggle button:text-is("' + t + '")');
  app.head = () => p.$eval(S + '.kt-meta-label', (e) => e.textContent.trim());
  app.hero = () => p.evaluate(() => {
    const g = document.querySelector('#screen .kt-prog-hero-greet'), n = document.querySelector('#screen .kt-prog-hero-num'), two = n.querySelector('span');
    return [g.textContent, n.textContent.slice(0, n.textContent.length - two.textContent.length), two.textContent, document.querySelector('#screen .kt-prog-hero-body').textContent];
  });
  app.text = () => p.$eval('#screen', (e) => e.textContent.replace(/\s+/g, ' '));
  app.band = () => p.$$eval(S + '.kt-statband > div', (a) => a.map((e) => [e.children[0].textContent, e.children[1].textContent]));
  // the card a small title heads, in the words of the markup
  app.card = (lbl) => p.evaluate((lbl) => {
    const h = [...document.querySelectorAll('#screen .chart-card .chart-lbl, #screen .chart-card h2')].find((e) => e.textContent.trim().indexOf(lbl) === 0);
    return h ? h.closest('.chart-card').textContent.replace(/\s+/g, ' ').trim() : null;
  }, lbl);
  // a line chart's points, each tapped and read from its toast
  app.points = (lbl) => p.evaluate((lbl) => {
    const h = [...document.querySelectorAll('#screen .chart-card .chart-lbl')].find((e) => e.textContent.trim().indexOf(lbl) === 0);
    if (!h) return null;
    return [...h.closest('.chart-card').querySelectorAll('circle[onclick]')].map((c) => { c.dispatchEvent(new MouseEvent('click', { bubbles: true })); return document.getElementById('toast').textContent; });
  }, lbl);
  // a goal row: its name, its figures, the line under its bar, and the field after it
  app.goal = (name) => p.evaluate((name) => {
    const n = [...document.querySelectorAll('#screen .chart-card div')].find((e) => !e.children.length && e.textContent === name);
    if (!n) return null;
    const row = n.parentElement.parentElement, f = row.nextElementSibling && row.nextElementSibling.querySelector('input');
    return [n.nextElementSibling.textContent, row.children[2] ? row.children[2].textContent : '', f ? f.value : null];
  }, name);
  app.month = () => p.$eval(S + '.kt-cal-month', (e) => e.textContent);
  app.day = (d) => p.click(S + '.cal-day[data-date="' + d + '"]');
  app.get = (k) => p.evaluate((k) => { try { return JSON.parse(localStorage.getItem(k)); } catch (e) { return localStorage.getItem(k); } }, k);
  return app;
}
async function using(opts, fn) {
  const app = await open(opts);
  try { await fn(app, app.page); assert(!app.errors.length, 'no page error: ' + app.errors.join(' | ')); } finally { await app.close(); }
}

// ── R1. Weekly distance has every week ───────────────────────────────────────
const wk = (n) => add(MON, 7 * n);   // the Monday n weeks from this one
const M = (iso) => at(iso, 12).toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
serial('R1: a month off stands in Weekly distance as weeks of 0', () => using({ seed: plan({ seed: store({ kt_runs: newest([
  jog(add(wk(-8), 1), 10, '55:00'), jog(add(wk(-7), 1), 7, '40:00'), jog(add(wk(-7), 4), 5, '28:00'),
  jog(add(wk(-2), 1), 8, '44:00'), jog(add(wk(-1), 1), 9, '50:00'), jog(TUE, 5, '27:30')]) }) }) }, async (app) => {
  await app.tab('progress'); await app.seg('Runs');
  eq(await app.points('Weekly distance'), [10, 12, 0, 0, 0, 0, 8, 9, 5].map((km, i) => M(wk(i - 8)) + ' · ' + km), 'a point a week');
  assert(/^Weekly distance · km5km this wk/.test(await app.card('Weekly distance')), 'the last week is named as before: ' + await app.card('Weekly distance'));
  // the line stays between its lowest week and its highest: drawn round, it dipped under 0 between two weeks of 0
  const out = await app.page.evaluate(() => [...document.querySelectorAll('#screen .chart-card svg')].map((s) => {
    const line = [...s.querySelectorAll('path')].find((e) => e.getAttribute('fill') === 'none'), ys = [...s.querySelectorAll('circle[onclick]')].map((c) => +c.getAttribute('cy'));
    let over = 0; for (let i = 0, n = line.getTotalLength(); i <= n; i += .5) { const y = line.getPointAtLength(i).y; over = Math.max(over, y - Math.max(...ys), Math.min(...ys) - y); }
    return Math.round(over * 10) / 10;
  }));
  assert(out.length >= 2 && out.every((o) => o <= .1), 'no line leaves the range of its points: ' + J(out));
}));
serial('R1: ten weeks at most, ending with the last week that has a run; miles too', () => using({ seed: plan({ seed: store({ kt_unit_d: 'mi', kt_runs: newest([
  jog(add(wk(-40), 1), 6, '33:00'), jog(add(wk(-11), 1), 6, '33:00'), jog(add(wk(-4), 1), 10, '55:00'), jog(add(wk(-2), 1), 5, '27:30')]) }) }) }, async (app) => {
  await app.tab('progress'); await app.seg('Runs');
  eq(await app.points('Weekly distance'), [3.7, 0, 0, 0, 0, 0, 0, 6.2, 0, 3.1].map((mi, i) => M(wk(i - 11)) + ' · ' + mi), 'ten weeks');
  assert((await app.card('Weekly distance')).indexOf('3.1mi · wk of ' + M(wk(-2))) > 0, 'the last week is named: ' + await app.card('Weekly distance'));
}));

// The lowest place of the chart's line, its curves walked, and the place of 0.
const lowest = (p, lbl) => p.evaluate((lbl) => {
  const c = [...document.querySelectorAll('#screen .chart-card .chart-lbl')].find((e) => e.textContent.trim().indexOf(lbl) === 0).closest('.chart-card');
  const line = c.querySelector('path[fill="none"]'), n = line.getTotalLength(); let y = 0;
  for (let i = 0; i <= 400; i++) y = Math.max(y, line.getPointAtLength(n * i / 400).y);
  return [Math.round(y * 10) / 10, Math.max(...[...c.querySelectorAll('circle[onclick]')].map((e) => +e.getAttribute('cy')))];
}, lbl);
serial('R1: a week in miles is rounded once', () => using({ seed: plan({ seed: store({ kt_unit_d: 'mi', kt_runs: newest([jog(add(wk(-2), 1), 18.1, '99:00'), jog(add(wk(-1), 1), 14.4, '80:00'), jog(TUE, 14.36, '80:00')]) }) }) }, async (app) => {
  await app.tab('progress'); await app.seg('Runs');
  eq(await app.points('Weekly distance'), [11.2, 8.9, 8.9].map((mi, i) => M(wk(i - 2)) + ' · ' + mi), 'from the kilometres run');
  assert(/^Weekly distance · mi8\.9mi this wk/.test(await app.card('Weekly distance')), 'its figure too: ' + await app.card('Weekly distance'));
}));
serial('R1: the line rests on 0 through the empty weeks and never goes under it', async () => {
  for (const weeks of [[-8, -7, -2, -1, 0], [-9, -5, -4, 0], [-3, 0]]) await using({ seed: plan({ seed: store({ kt_runs: newest(weeks.map((n, i) => jog(add(wk(n), 1), [12, 3, 9, 0.4, 14][i], '55:00'))) }) }) }, async (app, p) => {
    await app.tab('progress'); await app.seg('Runs');
    eq(await lowest(p, 'Weekly distance'), [100, 100], 'runs in the weeks ' + weeks);
  });
});

// ── R2. The Runs figure is called what it is ─────────────────────────────────
serial('R2: the distance of all time says so; this week\'s follows it', () => using({ seed: plan({ seed: store({ kt_runs: [jog(TUE, 5, '27:30'), jog(add(wk(-2), 1), 8, '44:00')] }) }) }, async (app, p) => {
  await app.tab('progress'); await app.seg('Runs');
  eq((await app.band())[1], ['13km', 'all-time 5 km this wk'], 'the middle figure');
  eq(await p.$eval('#screen .kt-statband > div:nth-child(2) .kt-statband-lbl', (e) => e.innerText.toLowerCase().split(/\n+/).map((x) => x.trim())), ['all-time', '5 km this wk'], 'each on a line of its own');
  await app.day(TUE); await p.click('#cdBody button:text-is("Delete")');
  eq((await app.band())[1], ['8km', 'all-time'], 'with no run this week');
}));

// ── R3. Compare and an old run's time ────────────────────────────────────────
serial('R3: Compare reads an old time as the day sheet does', () => using({ seed: plan({ seed: store({ kt_runs: [jog(TUE, 5, '25.50'), jog(MON, 8, '45 min')] }) }) }, async (app, p) => {
  await app.tab('progress'); await app.seg('Runs');
  await app.day(TUE);
  eq(await p.$$eval('#cdBody .kt-cd-stat b', (a) => a.map((e) => e.textContent)), ['5 km', '25:50', '5:10 /km'], 'the day sheet');
  await p.click('#cdBody .kt-sheet-x');
  await p.click('#screen .kt-vs-btn');
  for (const s of ['.kt-vs-pick >> nth=0', '.kt-vs-pick >> nth=1']) await p.click(s);
  await p.waitForSelector('.kt-sheet .kt-vs-row');
  const rows = await p.$$eval('.kt-sheet .kt-vs-row', (a) => a.map((e) => e.textContent.replace(/\s+/g, ' ')));
  const time = rows.find((r) => /^TIME/.test(r)), pace = rows.find((r) => /^PACE/.test(r));
  assert(/45:00.*25:50/.test(time) && /5:38.*5:10/.test(pace), 'the same times: ' + J([time, pace]));
}));

// ── R4. Body weight ──────────────────────────────────────────────────────────
serial('R4: the sentence about body weight keeps its tenth', () => using({ hero: 'bw', seed: plan({ seed: store({ kt_unit_w: 'kg', kt_bw: [{ date: TUE, weight: 177 }, { date: add(MON, -20), weight: 178.6 }] }), }) }, async (app) => {
  await app.page.evaluate((s) => { lsSet('kt_sessions', [s]); }, sess(MON));
  await app.tab('progress');
  eq((await app.hero()).slice(0, 3), ['Body weight.', '80.3 kg', '↓ −0.7\u00a0kg total.'], 'the sentence');
  assert(/^Body Weight80\.3kg/.test(await app.card('Body Weight')), 'as its card: ' + await app.card('Body Weight'));
}));

serial('R4: the Sunday recap\'s change is the difference of the two weights shown', async () => {
  for (const [a, b, want] of [[180, 180.5, 'up 0.3 kg'], [180.6, 180.1, 'down 0.2 kg'], [180.1, 180.2, null]]) await using({ now: at(SUN, 18), seed: plan({ seed: store({ kt_unit_w: 'kg', kt_sessions: [sess(MON)], kt_bw: [{ date: SAT, weight: b }, { date: TUE, weight: a }] }) }) }, async (app) => {
    await app.tab('progress');
    const t = (await app.text()).match(/Body weight (up|down) [\d.]+ kg this week/);
    eq(t ? t[0].slice(12, -10) : null, want, a + ' then ' + b + ' lb');
  });
});

// ── R5. The streak ───────────────────────────────────────────────────────────
const S5 = (dates, o) => plan(Object.assign({}, o, { seed: Object.assign(store({ kt_sessions: newest(dates.map((d) => sess(d))) }), (o && o.seed) || {}) }));
const body = async (app) => { await app.tab('progress'); const h = await app.hero(); return [h[1], h[3]]; };
serial('R5: a training day still to do: the promise stands', () => using({ hero: 'streak', seed: S5([MON]) }, async (app) => {
  eq(await body(app), ['1', 'One log today and the streak ticks to 2. Don\'t let it drop.'], 'Wednesday, a lift day');
}));
serial('R5: a rest day promises nothing for today, and tomorrow only when it is a training day', () => using({ hero: 'streak', now: at(THU), seed: S5([MON, WED]) }, async (app, p) => {
  eq(await body(app), ['2', 'Nothing is due today. Stack tomorrow and you\'re at 3.'], 'Thursday, Legs on Friday');
  await p.evaluate((r) => { lsSet('kt_runs', [r]); render(); }, jog(THU, 5, '27:30'));
  eq(await body(app), ['2', 'Logged today. Stack tomorrow and you\'re at 3.'], 'a run on the rest day');
}));
serial('R5: logged today, a rest day tomorrow', () => using({ hero: 'streak', seed: S5([MON, WED]) }, async (app) => {
  eq(await body(app), ['2', 'Logged today. Nothing is due tomorrow.'], 'Wednesday');
}));
serial('R5: nothing due today or tomorrow', () => using({ hero: 'streak', now: at(SAT), seed: S5([MON, WED, add(MON, 4)]) }, async (app) => {
  eq(await body(app), ['3', 'Nothing is due today or tomorrow. The streak stands.'], 'Saturday');
}));
serial('R5: seven and more under a programme are training days without a miss', () => using({ hero: 'streak',
  seed: S5([MON, WED, wk(-1), add(wk(-1), 2), add(wk(-1), 4), wk(-2), add(wk(-2), 2), add(wk(-2), 4)]) }, async (app) => {
  eq(await body(app), ['8', '8 training days without a miss. This is the kind of consistency that compounds.'], 'eight over seventeen days');
}));
serial('R5: with no programme seven days are days in a row, and every day counts', () => using({ hero: 'streak', seed: none(store({ kt_sessions: newest([0, 1, 2, 3, 4, 5, 6].map((n) => sess(add(WED, -n)))) })) }, async (app, p) => {
  eq(await body(app), ['7', '7 days in a row. This is the kind of consistency that compounds.'], 'no programme');
  await p.evaluate(() => { lsSet('kt_sessions', getSessions().slice(1)); render(); });
  eq(await body(app), ['6', 'One log today and the streak ticks to 7. Don\'t let it drop.'], 'not yet logged today');
}));
serial('R5: with no programme now, a streak over an old programme\'s rest days is no row of days', () => {
  const lived = {}; for (let n = 0; n < 40; n++) { const d = add(WED, -n), w = (at(d).getDay() + 6) % 7; lived[d] = [1, 0, 1, 0, 1, 0, 0][w]; }
  return using({ hero: 'streak', seed: none(store({ kt_streak_days: lived, kt_sessions: newest([MON, WED, wk(-1), add(wk(-1), 2), add(wk(-1), 4), wk(-2), add(wk(-2), 2), add(wk(-2), 4)].map((d) => sess(d))) })) }, async (app) => {
    eq(await body(app), ['8', '8 training days without a miss. This is the kind of consistency that compounds.'], 'eight over seventeen days');
  });
});
serial('R5: tomorrow is read on the round that starts then', () => using({ hero: 'streak', now: at(SUN), seed: S5([MON, WED, add(MON, 4), SUN], { week: 12,
  edit: (r) => { r.weeks[0].weekPlan = ['Rest', 'Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest']; }, seed: { kt_final_since: MON, kt_routine_next: J({ startsOn: wk(1), at: 1, afterEnd: true }) } }) }, async (app) => {
  eq(await body(app), ['3', 'Logged today. Nothing is due tomorrow.'], 'round 2 starts tomorrow with a rest day');
}));

// Everything the page has saved, read by index: with STORE=shadow `localStorage` is the native copy's facade, whose own
// keys are its methods, so Object.keys(localStorage) finds none of the saved ones there.
const stored = (p) => p.evaluate(() => { const o = {}; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); o[k] = localStorage.getItem(k); } return o; });

// The next round is set for Monday and the app stays shut that day: Monday is the new round's day, as the sentence of
// Sunday said, whatever the old round had on a Monday.
[['a rest day in the new round only', 'Rest', 'Push', 3, 3, 'Nothing is due today or tomorrow. The streak stands.'], ['a training day in the new round only', 'Push', 'Rest', 2, 0, 'Nothing is due today. Stack tomorrow and you\'re at 3.']].forEach(([name, neu, old, sun, want, said]) =>
  serial('R5: a round that started on a Monday nobody opened, ' + name, async () => {
    const wkOf = (mon) => [mon, 'Rest', 'Rest', 'Pull', 'Legs', 'Rest', 'Rest'];
    let seed = plan({ week: 12, days: wkOf(old), edit: (r) => { r.weeks[0].weekPlan = wkOf(neu); }, seed: Object.assign({ kt_final_since: MON, kt_routine_next: J({ startsOn: wk(1), at: MON, afterEnd: true }) },
      store({ kt_runs: newest([jog(THU, 5, '30:00'), jog(add(MON, 4), 5, '30:00'), jog(MON, 5, '30:00')]) })) });
    for (const now of [SUN, add(MON, 8)]) await using({ now: at(now), seed }, async (app, p) => {
      const got = await p.evaluate(() => [getCustomRoutine().cycle || 1, calcStreakDays(), _streakWords(_streakFact())]);
      if (now === SUN) eq(got, [1, sun, said], 'on Sunday');
      else eq(got.slice(0, 2), [2, want], 'on Tuesday');
      seed = await stored(p);
    });
  }));

// A Monday the app was open on keeps what it said there: the round was set only on the Tuesday, on a sheet left up since
// Sunday, or was held back by a workout left open, on a page left up or a phone locked each evening; let go before the page
// is seen again (the workout ended on the wrist), or on a phone whose clock went back a minute that morning, or that has lost
// the last visit since.
[['a training day in the new round only', 'Push', 'Rest', 2], ['a rest day in the new round only', 'Rest', 'Push', 0]].forEach(([name, neu, old, want]) => ['set on the Tuesday', 'held by a workout', 'held by a workout and locked each evening', 'held by a workout, locked each evening and let go unseen', 'held by a workout, locked each evening, the clock put back a minute', 'held by a workout, locked each evening, the last visit lost'].forEach((how) =>
  serial('R5: a Monday the app was open on stays the old round\'s, ' + how + ', ' + name, async () => {
    const wkOf = (mon) => [mon, 'Rest', 'Rest', 'Pull', 'Legs', 'Rest', 'Rest'], held = how !== 'set on the Tuesday';
    const seed = plan({ week: 12, days: wkOf(old), edit: (r) => { r.weeks[0].weekPlan = wkOf(neu); }, seed: Object.assign({ kt_final_since: MON }, held ? { kt_routine_next: J({ startsOn: wk(1), at: MON, afterEnd: true }) } : {},
      store({ kt_runs: newest([jog(THU, 5, '30:00'), jog(add(MON, 4), 5, '30:00')].concat(old === 'Rest' ? [] : [jog(MON, 5, '30:00')])) })) });
    const now = (p) => p.evaluate(() => [getCustomRoutine().cycle || 1, calcStreakDays()]);
    await using({ now: at(SUN), seed }, async (app, p) => {
      await p.evaluate((held) => (held ? openDeckRunner('Pull', true) : openNextRound()), held);
      for (const d of [add(MON, 7), add(MON, 8)]) {
        if (/unseen/.test(how) && d > add(MON, 7)) { await p.clock.setSystemTime(DAY(7, 22)); await see(p, 'hidden'); await p.clock.setSystemTime(DAY(8, 5)); }
        else if (/locked/.test(how)) await away(p, at(add(d, -1), 22), at(d, 8)); else { await p.clock.setSystemTime(at(d)); await p.evaluate(() => _dayTick()); }
        eq((await now(p))[0], 1, 'the old round on ' + d);
      }
      if (/minute/.test(how)) await away(p, DAY(8, 8, 5), DAY(8, 8, 4));
      if (/lost/.test(how)) { await see(p, 'hidden'); await p.evaluate(() => localStorage.removeItem('kt_last_open')); await see(p, 'visible'); }
      if (held) await p.evaluate(() => discardDeckRunner()); else await p.click('#nrGo');
      eq(await now(p), [2, want], 'on Tuesday, as the round comes in');
    });
  })));

// The round's Monday with the app shut, a rest day in the new round and a training day in the old one: nothing was due.
// neu, old: what the new round and the old one have on a Monday.
const ROUND = (neu = 'Rest', old = 'Push', o = {}) => { const wkOf = (mon) => [mon, 'Rest', 'Rest', 'Pull', 'Legs', 'Rest', 'Rest']; return plan({ week: 12, days: wkOf(old), edit: (r) => { r.weeks[0].weekPlan = wkOf(neu); }, seed: Object.assign({ kt_final_since: MON, kt_routine_next: J({ startsOn: wk(1), at: MON, afterEnd: true }) },
  store({ kt_runs: newest([jog(THU, 5, '30:00'), jog(add(MON, 4), 5, '30:00')].concat(old === 'Rest' ? [] : [jog(MON, 5, '30:00')])) }), o) }); };
const streakNow = (p) => p.evaluate(() => [getCustomRoutine().cycle || 1, calcStreakDays()]);
serial('R5: a run of that Monday counts, put in before the round came in or after it', async () => {
  for (const when of ['before', 'after']) {
    let seed = ROUND();
    await using({ now: at(SUN), seed }, async (app, p) => { eq(await streakNow(p), [1, 3], 'on Sunday'); seed = await stored(p); });
    const run = jog(add(MON, 7), 5, '30:00');
    if (when === 'before') seed.kt_runs = J([run].concat(JSON.parse(seed.kt_runs)));
    await using({ now: at(add(MON, 8)), seed }, async (app, p) => {
      if (when === 'after') { eq(await streakNow(p), [2, 3], 'on Tuesday'); await p.evaluate((r) => { lsSet('kt_runs', [r].concat(getRuns())); render(); }, run); }
      eq(await streakNow(p), [2, 4], 'with Monday\'s run, put in ' + when);
    });
  }
});
const see = (p, v) => p.evaluate((v) => { Object.defineProperty(document, 'visibilityState', { get: () => v, configurable: true }); Object.defineProperty(document, 'hidden', { get: () => v === 'hidden', configurable: true }); document.dispatchEvent(new Event('visibilitychange')); }, v);
const away = async (p, from, to) => { await p.clock.setSystemTime(from); await see(p, 'hidden'); await p.clock.setSystemTime(to); await see(p, 'visible'); await p.evaluate(() => _dayTick()); };   // the phone locked, and opened again
const DAY = (n, h, m) => at(add(MON, n), h, m);
const UNSEEN = "Object.defineProperty(document, 'visibilityState', { get: () => 'hidden', configurable: true }); Object.defineProperty(document, 'hidden', { get: () => true, configurable: true });";   // init: a page started in the background
serial('R5: a workout left open holds the round back, and a phone locked meanwhile changes no day', async () => {
  for (const [neu, old, sun, want] of [['Rest', 'Push', 3, 3], ['Push', 'Rest', 2, 0]]) for (const locks of [0, 1, 2]) await using({ now: at(SUN), seed: ROUND(neu, old) }, async (app, p) => {
    await p.evaluate(() => openDeckRunner('Pull', true));
    await away(p, at(SUN, 11), DAY(8, 8));
    eq(await streakNow(p), [1, sun], neu + ' for ' + old + ': on Tuesday, held, nothing is lost yet');
    for (let i = 0; i < locks; i++) await away(p, DAY(8, 8, 10 + i), DAY(8, 8, 20 + i));
    await p.evaluate(() => discardDeckRunner());
    eq(await streakNow(p), [2, want], neu + ' for ' + old + ': the round in, the phone locked ' + locks + ' times meanwhile');
  });
});
// Held back and then never begun: the Monday nobody opened the app on ends no streak, and what was done on it counts.
[['cancelled', (p) => p.evaluate(() => cancelNextRound())],
  ['another programme put back', async (p) => { await p.evaluate(() => { restoreArchivedRoutine(5); }); await p.click('button:text-is("Restore")'); }],
  ['the week stepped back', (p) => p.evaluate(() => { adjustWeek(-1); })]].forEach(([how, off]) =>
  serial('R5: a round held back and never begun leaves no day missed: ' + how, async () => {
    const other = JSON.parse(plan({ days: ['Rest', 'Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest'] }).kt_routine);
    for (const [neu, old, sun] of [['Push', 'Rest', 2], ['Rest', 'Push', 3]]) for (const done of [0, 1]) await using({ now: at(SUN), seed: ROUND(neu, old, store({ kt_routine_archive: [{ id: 5, archivedAt: add(MON, -90), routine: other }] })) }, async (app, p) => {
      await p.evaluate(() => openDeckRunner('Pull', true));
      await away(p, at(SUN, 11), DAY(8, 8));
      if (done) await p.evaluate((r) => { lsSet('kt_runs', [r].concat(getRuns())); render(); }, jog(add(MON, 7), 5, '30:00'));
      await off(p);
      await p.evaluate(() => { discardDeckRunner(); });
      eq(await streakNow(p), [1, sun + done], neu + ' for ' + old + (done ? ', a run that Monday' : ''));
    });
  }));
serial('R5: a round held into the week after leaves its first week to the round before', () => using({ now: at(SUN), seed: S5([MON, WED, add(MON, 4)], { week: 12, edit: (r) => { r.weeks[0].weekPlan = ['Rest', 'Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest']; },
  seed: { kt_final_since: MON, kt_routine_next: J({ startsOn: wk(1), at: MON, afterEnd: true }) } }) }, async (app, p) => {
  eq(await streakNow(p), [1, 3], 'on Sunday');
  await p.evaluate(() => openDeckRunner('Pull', true));
  await away(p, at(SUN, 11), DAY(11, 8));
  await p.evaluate((a) => { lsSet('kt_runs', a); render(); }, [jog(add(MON, 11), 5, '30:00'), jog(add(MON, 9), 5, '30:00'), jog(add(MON, 7), 5, '30:00')]);
  eq(await streakNow(p), [1, 6], 'on Friday, its three days done');
  await away(p, DAY(11, 9), DAY(14, 8));
  await p.evaluate(() => { discardDeckRunner(); });
  eq(await streakNow(p), [2, 6], 'begun a week late, on the Monday after');
}));
serial('R5: a round first opened the week after it was to start leaves that week to the round before', async () => {
  for (const [neu, old, sun, want] of [['Rest', 'Push', 3, 2], ['Push', 'Rest', 2, 4]]) {
    let seed = ROUND(neu, old);
    await using({ now: at(SUN), seed }, async (app, p) => { eq(await streakNow(p), [1, sun], neu + ' for ' + old + ': on Sunday'); seed = await stored(p); });
    seed.kt_runs = J([jog(add(MON, 11), 5, '30:00'), jog(add(MON, 10), 5, '30:00')].concat(JSON.parse(seed.kt_runs)));
    await using({ now: DAY(14, 8), seed }, async (app, p) => eq(await streakNow(p), [2, want], neu + ' for ' + old + ': on the Monday after, two runs in that week'));
  }
});
serial('R5: a round held back while the watch trained its first week keeps that week', () => using({ now: at(SUN), seed: S5([MON, WED, add(MON, 4)], { week: 12, edit: (r) => { [0, 1].forEach((i) => { r.weeks[i].weekPlan = ['Rest', 'Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest']; }); },
  seed: { kt_final_since: MON, kt_routine_next: J({ startsOn: wk(1), at: MON, afterEnd: true }) } }) }, async (app, p) => {
  await p.evaluate(() => openDeckRunner('Pull', true));
  await away(p, at(SUN, 11), DAY(15, 8));
  const worn = ['Push', 'Pull', 'Legs'].map((t, i) => { const s = sess(add(MON, 8 + 2 * i), t); s.wristStartedAt = at(s.date, 18).getTime(); s.exercises[0].rpeLog = [8, 8]; return s; }).reverse();
  await p.evaluate((a) => { lsSet('kt_sessions', a.concat(getSessions())); render(); }, worn);
  await away(p, DAY(15, 9), DAY(15, 10));
  await p.evaluate(() => { discardDeckRunner(); });
  eq([await streakNow(p), await app.get('kt_week')], [[2, 6], 2], 'in its second week, three and three');
}));
serial('R5: the phone locked while the swap waits for the watch changes no day', async () => {
  let seed = ROUND();
  await using({ now: at(SUN), seed }, async (app, p) => { eq(await streakNow(p), [1, 3], 'on Sunday'); seed = await stored(p); });
  await using({ native: true, now: DAY(8, 8), seed, init: 'Capacitor.Plugins.TrovoWatch.getPendingSessions = () => new Promise((r) => setTimeout(() => r({ sessions: [] }), 4000));' }, async (app, p) => {
    eq((await streakNow(p))[1], 3, 'on Tuesday, the watch not heard yet');
    await away(p, DAY(8, 8, 1), DAY(8, 8, 2));
    await p.clock.runFor(8000);
    eq(await streakNow(p), [2, 3], 'the round in');
  });
});
serial('R5: a start nobody saw is no visit', async () => {
  let seed = ROUND(), last;
  await using({ now: at(SUN, 23), seed }, async (app, p) => { await p.evaluate(() => { openDeckRunner('Pull', true); _flushRunnerDraft(); }); await see(p, 'hidden'); seed = await stored(p); last = seed.kt_last_open; });
  await using({ now: DAY(7, 5), seed, init: UNSEEN }, async (app, p) => {
    eq([(await streakNow(p))[0], await p.evaluate(() => localStorage.getItem('kt_last_open'))], [1, last], 'at five on Monday, in the background, held by the draft: Sunday was the last visit');
    await see(p, 'hidden'); eq(await p.evaluate(() => localStorage.getItem('kt_last_open')), last, 'and still when that page ends');
    seed = await stored(p);
  });
  await using({ now: DAY(8, 8), seed }, async (app, p) => {
    eq(await streakNow(p), [2, 3], 'on Tuesday, a rest Monday behind it');
    assert(await p.evaluate(() => +localStorage.getItem('kt_last_open')) >= DAY(8, 8).getTime(), 'a start that is seen is one');
  });
  await using({ now: DAY(8, 5), seed, init: UNSEEN }, async (app, p) => {
    await p.clock.setSystemTime(DAY(8, 8)); await see(p, 'visible'); await p.clock.setSystemTime(DAY(8, 8, 30)); await see(p, 'hidden');
    assert(await p.evaluate(() => +localStorage.getItem('kt_last_open')) >= DAY(8, 8, 30).getTime(), 'started in the background, then seen: leaving it is a departure');
  });
});
// A day gone by is judged once, on the programme it passed under: what the owner makes of a Monday on the Tuesday, with the
// round still held by a workout, says nothing of the Monday before.
serial('R5: a weekday changed while the round waits changes no day gone by', async () => {
  const both = (mon) => plan({ week: 12, days: [mon, 'Rest', 'Rest', 'Pull', 'Legs', 'Rest', 'Rest'], seed: Object.assign({ kt_final_since: MON, kt_routine_next: J({ startsOn: wk(1), at: MON, afterEnd: true }) },
    store({ kt_runs: newest([jog(THU, 5, '30:00'), jog(add(MON, 4), 5, '30:00')].concat(mon === 'Rest' ? [] : [jog(MON, 5, '30:00')])) })) });
  for (const [what, seed, sun, held, to, want] of [['a rest day in both rounds, made a training day', both('Rest'), 2, 2, 'Push', 2], ['a training day in both, missed, made a rest day', both('Push'), 3, 0, 'Rest', 0],
    ['the old round\'s alone, made a training day', ROUND('Rest', 'Push'), 3, 3, 'Run', 3], ['the new round\'s alone, made a rest day', ROUND('Push', 'Rest'), 2, 2, 'Rest', 0]]) for (const leftUp of [0, 1]) await using({ now: at(SUN), seed }, async (app, p) => {
    eq(await streakNow(p), [1, sun], what + ': on Sunday');
    await p.evaluate(() => openDeckRunner('Pull', true));
    await away(p, at(SUN, 11), DAY(8, 8));
    eq(await streakNow(p), [1, held], what + ': on Tuesday, held');
    await p.evaluate((to) => setWeekPlanDay(0, to), to);
    eq([await p.evaluate(() => getWeekPlanForWeek(currentWeek)[0].type), await streakNow(p)], [to, [1, held]], what + ': Monday changed');
    if (leftUp) { await p.clock.setSystemTime(DAY(9, 8)); await p.evaluate(() => _dayTick()); }
    await p.evaluate(() => discardDeckRunner());
    eq(await streakNow(p), [2, want], what + ': the round in' + (leftUp ? ', the page left up till Wednesday' : ''));
  });
});
// The phone suspended while the swap waits for the watch: the timer long due may fire before the page is told it is seen.
serial('R5: a wait for the watch slept through knows the days that passed', async () => {
  const deaf = 'Capacitor.Plugins.TrovoWatch.getPendingSessions = () => new Promise(() => {});';
  const tue = plan({ week: 12, days: ['Rest', 'Push', 'Rest', 'Pull', 'Legs', 'Rest', 'Rest'], edit: (r) => { r.weeks[0].weekPlan = ['Rest', 'Rest', 'Rest', 'Pull', 'Legs', 'Rest', 'Rest']; }, seed: Object.assign({ kt_final_since: MON, kt_routine_next: J({ startsOn: wk(1), at: MON, afterEnd: true }) },
    store({ kt_runs: newest([jog(TUE, 5, '30:00'), jog(THU, 5, '30:00'), jog(add(MON, 4), 5, '30:00')]) })) });
  for (const [what, from, init, first, back] of [['started unseen on Monday, opened on Tuesday', ROUND(), deaf + UNSEEN, DAY(7, 5), DAY(8, 8)], ['opened on Monday, then on Wednesday', tue, deaf, DAY(7, 8), DAY(9, 8)]]) {
    let seed = from;
    await using({ now: at(SUN), seed }, async (app, p) => { eq(await streakNow(p), [1, 3], what + ': on Sunday'); seed = await stored(p); });
    await using({ native: true, now: first, seed, init }, async (app, p) => {
      eq(await streakNow(p), [1, 3], what + ': the watch not heard yet');
      await see(p, 'hidden'); await p.clock.setSystemTime(back); await p.clock.runFor(8000);
      eq(await streakNow(p), [2, 3], what + ': the timer first');
      await see(p, 'visible'); await p.evaluate(() => _dayTick()); await p.clock.runFor(8000);
      eq(await streakNow(p), [2, 3], what + ': and seen');
    });
  }
});
// A phone with no room left: a day and its note are written together or not at all, and what did not fit is written later.
serial('R5: a save that fails leaves no day half judged', async () => {
  const full = (p, key, word) => p.evaluate(([key, word]) => { const set = Storage.prototype.setItem; window.__room = () => { Storage.prototype.setItem = set; };
    Storage.prototype.setItem = function (k, v) { if (k === key && String(v).includes(word)) throw new DOMException('full', 'QuotaExceededError'); return set.call(this, k, v); }; }, [key, word]);
  const next = (p) => p.evaluate((d) => { const s = (k) => JSON.parse(localStorage.getItem(k) || '{}') || {}; return [(s('kt_routine_next').shut || {})[d] || 0, s('kt_streak_days')[d] === 2]; }, wk(1));
  for (const [neu, old, sun, want, mark] of [['Rest', 'Push', 3, 3, 2], ['Push', 'Rest', 2, 0, 1]]) {
    const held = async (p, key, word) => { await p.evaluate(() => { openDeckRunner('Pull', true); _flushRunnerDraft(); }); await full(p, key, word); await away(p, at(SUN, 11), DAY(8, 8)); };
    await using({ now: at(SUN), seed: ROUND(neu, old) }, async (app, p) => {
      await held(p, 'kt_routine_next', '"shut"');
      eq(await next(p), [0, false], neu + ' for ' + old + ': no note, no day');
      await p.evaluate(() => discardDeckRunner());
      eq(await streakNow(p), [2, want], neu + ' for ' + old + ': the round in, the note never saved');
    });
    let seed;
    await using({ now: at(SUN), seed: ROUND(neu, old) }, async (app, p) => {
      await held(p, 'kt_streak_days', '');
      eq(await next(p), [mark, false], neu + ' for ' + old + ': the note alone');
      await p.evaluate(() => { __room(); _flushRunnerDraft(); }); seed = await stored(p);
    });
    await using({ now: DAY(8, 14), seed }, async (app, p) => {
      eq([await next(p), await streakNow(p)], [[mark, true], [1, sun]], neu + ' for ' + old + ': opened again that afternoon, still held');
      await p.evaluate(() => cancelNextRound());
      eq(await streakNow(p), [1, sun], neu + ' for ' + old + ': and called off');
    });
  }
});
// A last visit that is missing, no time at all or later than the clock tells of no day the app was open on.
serial('R5: a last visit that cannot be tells of no day', async () => {
  const ahead = String(DAY(12, 8).getTime());
  for (const [neu, old, want] of [['Rest', 'Push', 3], ['Push', 'Rest', 0]]) {
    let sunday;
    await using({ now: at(SUN), seed: ROUND(neu, old) }, async (app, p) => { sunday = await stored(p); });
    for (const v of [null, '0', 'soon', ahead]) {
      const seed = Object.assign({}, sunday, { kt_last_open: v }); if (v === null) delete seed.kt_last_open;
      await using({ now: DAY(8, 8), seed }, async (app, p) => eq(await streakNow(p), [2, want], neu + ' for ' + old + ', last visit ' + v));
    }
    await using({ now: at(SUN), seed: ROUND(neu, old) }, async (app, p) => {
      await see(p, 'hidden'); await p.evaluate((v) => localStorage.setItem('kt_last_open', v), ahead);
      await p.clock.setSystemTime(DAY(8, 8)); await see(p, 'visible');
      eq(await streakNow(p), [2, want], neu + ' for ' + old + ', a page left up, last visit ' + ahead);
    });
  }
});
// Called off or moved away, and back in the same visit it comes in on: on the days between the page showed the programme in
// force, and until the round is back they are that programme's.
serial('R5: a round moved away and back takes none of the days between', async () => {
  const D = (i, x) => ['Rest', 'Rest', 'Rest', 'Pull', 'Legs', 'Rest', 'Rest'].map((t, k) => (k === i ? x : t));
  const seed = (i, neu, old) => plan({ week: 12, days: D(i, old), edit: (r) => { r.weeks[0].weekPlan = D(i, neu); }, seed: Object.assign({ kt_final_since: MON, kt_routine_next: J({ startsOn: wk(1), at: MON, afterEnd: true }) },
    store({ kt_runs: newest([jog(THU, 5, '30:00'), jog(add(MON, 4), 5, '30:00')].concat(old === 'Rest' ? [] : [jog(add(MON, i), 5, '30:00')])) })) });
  const ways = { 'called off, and Undo': [(p) => p.evaluate(() => { const s = showUndoToast; showUndoToast = (t, f) => { window.__undo = f; }; cancelNextRound(); showUndoToast = s; }), (p) => p.evaluate(() => __undo())],
    'two weeks more, and taken back': [(p) => p.evaluate(() => { const r = JSON.parse(JSON.stringify(getCustomRoutine())); r.weeks.push(r.weeks[11], r.weeks[11]); _snapshotRoutineForUndo('msg:1'); setCustomRoutine(r); render(); }), async (p) => { await p.evaluate(() => { restoreRoutineBackup(); }); await p.click('button:text-is("Restore")'); }] };
  const due = (p) => p.evaluate(() => { const n = _nextRoundSet(); return !!n && n.startsOn <= todayISO(); });
  for (const [way, [off, back]] of Object.entries(ways)) for (const [neu, old, sun, want] of [['Push', 'Rest', 2, 2], ['Rest', 'Push', 3, 0]]) {
    const what = way + ', ' + neu + ' for ' + old;
    await using({ now: at(SUN), seed: seed(2, neu, old) }, async (app, p) => {
      await p.evaluate(() => openDeckRunner('Pull', true));
      await away(p, at(SUN, 11), DAY(8, 8));
      eq([await due(p), await streakNow(p)], [true, [1, sun]], what + ': held on Tuesday'); await off(p);
      await away(p, DAY(8, 9), DAY(10, 8));
      eq([await due(p), await streakNow(p)], [false, [1, want]], what + ': on Thursday, still away'); await back(p);
      eq(await due(p), true, what + ': back'); await p.evaluate(() => discardDeckRunner());
      eq(await streakNow(p), [2, want], what + ': the round in, Wednesday the programme\'s before it');
    });
    if (way === 'called off, and Undo') await using({ now: at(SUN), seed: seed(0, neu, old) }, async (app, p) => {
      await off(p); await away(p, at(SUN, 22), DAY(8, 23, 50));
      eq([await due(p), await streakNow(p)], [false, [1, want]], what + ': late on Tuesday, away since Sunday'); await back(p);
      await p.clock.setSystemTime(DAY(9, 0, 2)); await p.evaluate(() => _dayTick());
      eq(await streakNow(p), [2, want], what + ': the round in at midnight, Monday the programme\'s before it');
    });
  }
});
// A day that is today again or still to come has not gone by: the clock stood ahead, or a flight went west past midnight.
serial('R5: a clock ahead and put right leaves no day to come judged', async () => {
  const next = (p) => p.evaluate(() => { const s = (k) => JSON.parse(localStorage.getItem(k) || '{}') || {}, t = todayISO(), l = s('kt_streak_days'); return [Object.keys(s('kt_routine_next').shut || {}).filter((d) => d >= t), Object.keys(l).filter((d) => d >= t && l[d] === 2)]; });
  for (const [neu, old, sun, then, want] of [['Rest', 'Push', 3, () => cancelNextRound(), [1, 0]], ['Push', 'Rest', 2, () => _commitRoutine((r) => { r.weeks[0].weekPlan[0] = 'Rest'; return 1; }, { scope: 'x' }), [2, 2]]]) await using({ now: at(SUN), seed: ROUND(neu, old) }, async (app, p) => {
    await p.evaluate(() => openDeckRunner('Pull', true));
    await away(p, at(SUN, 11), DAY(10, 8)); await away(p, DAY(10, 9), at(SUN, 12));
    eq([await next(p), await streakNow(p)], [[[], []], [1, sun]], neu + ' for ' + old + ': Sunday again');
    await p.evaluate(then); await p.evaluate(() => discardDeckRunner());
    await away(p, at(SUN, 13), DAY(8, 8));
    eq(await streakNow(p), want, neu + ' for ' + old + ': on Tuesday');
  });
  for (const [neu, old, want] of [['Rest', 'Push', 0], ['Push', 'Rest', 2]]) await using({ now: at(SUN), seed: ROUND(neu, old) }, async (app, p) => {
    await p.evaluate(() => openDeckRunner('Pull', true));
    await away(p, at(SUN, 11), DAY(8, 0, 30)); await away(p, DAY(8, 0, 35), DAY(7, 18, 30));
    eq(await next(p), [[], []], neu + ' for ' + old + ': Monday again, west of there');
    await away(p, DAY(7, 19), DAY(8, 8)); await p.evaluate(() => discardDeckRunner());
    eq(await streakNow(p), [2, want], neu + ' for ' + old + ': the app was open on that Monday');
  });
});
// Data put back: the days since they were last used are the new round's, what the app showed on them was other data.
serial('R5: Sunday\'s backup put back on Tuesday knows its Monday', async () => {
  let seed = ROUND(), file, monday;
  await using({ now: at(SUN), seed }, async (app, p) => { file = await p.evaluate(() => buildBackupJSON()); seed = await stored(p); });
  await using({ now: DAY(7), seed }, async (app, p) => { eq(await streakNow(p), [2, 3], 'on Monday, a rest day, the round in'); monday = await stored(p); });
  const made = (t) => Object.assign({}, file, { _manifest: Object.assign({}, file._manifest, { exportedAt: t }) }), late = Object.assign({}, file, { _manifest: undefined, kt_routine_next: Object.assign({}, file.kt_routine_next, { at: add(MON, 8) }) });
  for (const [f, want, name] of [[file, 3, 'as made on Sunday'], [made(SUN), 3, 'its day alone'], [made(undefined), 3, 'with no day'], [made(DAY(8, 7).toISOString()), 0, 'made on Tuesday: the app was open on that Monday'], [late, 0, 'its round set on the Tuesday']]) {
    await using({ now: DAY(8, 8), seed: monday }, async (app, p) => {
      assert(await p.evaluate((f) => _applyImportedData(f), f), 'restored, ' + name);
      eq(await streakNow(p), [1, want], 'restored on Tuesday, ' + name); seed = await stored(p);
    });
    await using({ now: DAY(8, 9), seed }, async (app, p) => eq(await streakNow(p), [2, want], 'opened again, the round in, ' + name));
  }
});
serial('R5: a backup from a Monday the app was open on keeps that Monday, on a phone shut since Sunday that a workout holds back', async () => {
  for (const [neu, old, want] of [['Rest', 'Push', 0], ['Push', 'Rest', 2]]) {
    const held = async (p, to) => { await p.evaluate(() => openDeckRunner('Pull', true)); await away(p, at(SUN, 11), to); };
    let file;
    await using({ now: at(SUN), seed: ROUND(neu, old) }, async (app, p) => { await held(p, DAY(7, 8)); await p.clock.setSystemTime(DAY(7, 20)); file = await p.evaluate(() => buildBackupJSON()); });
    await using({ now: at(SUN), seed: ROUND(neu, old) }, async (app, p) => {
      await held(p, DAY(8, 8));
      assert(await p.evaluate((f) => _applyImportedData(f), file), 'restored on Tuesday');
      await p.evaluate(() => discardDeckRunner());
      eq(await streakNow(p), [2, want], neu + ' for ' + old + ': the round in');
    });
  }
});
serial('R5: and so do the data Undo last restore puts back', async () => {
  let seed = ROUND(), other = none(store({ kt_sessions: newest([sess(SUN)]) }));
  await using({ now: at(SUN), seed: other }, async (app, p) => { other = await p.evaluate(() => buildBackupJSON()); });
  await using({ now: at(SUN, 20), seed }, async (app, p) => { assert(await p.evaluate((f) => _applyImportedData(f), other), 'other data restored on Sunday'); seed = await stored(p); });
  await using({ now: DAY(7), seed: none(seed) }, async (app, p) => { eq(await p.evaluate(() => hasCustomRoutine()), false, 'on Monday the app shows them'); seed = await stored(p); });
  await using({ now: DAY(8, 8), seed: none(seed) }, async (app, p) => {
    await p.evaluate(() => { _undoLastRestore(); }); await p.click('button:text-is("Undo restore")');
    eq(await streakNow(p), [1, 3], 'undone on Tuesday'); seed = await stored(p);
  });
  await using({ now: DAY(8, 9), seed }, async (app, p) => eq(await streakNow(p), [2, 3], 'opened again, the round in'));
});
// Nothing written down, or a day here and there (an older page's data): the days before a later round are the round's before.
serial('R5: before a later round that has begun a missed Friday is missed and a rest Sunday counts nothing', async () => {
  for (const lived of [{}, { [add(MON, -2)]: 2 }]) await using({ now: at(WED), seed: S5([MON, wk(-1), add(wk(-1), 2)], { week: 1, edit: (r) => { r.cycle = 2; }, seed: store({ kt_streak_days: lived, kt_runs: [jog(add(MON, -1), 5, '30:00')] }) }) }, async (app, p) => {
    eq(await streakNow(p), [2, 1], 'round 2 since Monday, last Friday\'s Legs missed, a run on the Sunday, written down: ' + J(lived));
  });
});
// A later round that starts next Monday, put back on a Tuesday from Programme History: the days before it ask nothing,
// as before a first round, and as Today and the programme's sentence say.
serial('R5: before a later round starts nothing is due', async () => {
  const daily = ['Push', 'Run', 'Pull', 'Run', 'Legs', 'Run', 'Rest'], old = JSON.parse(plan({ days: daily, edit: (r) => { r.cycle = 2; r.startedAt = at(add(MON, -90)).getTime(); r.weekPlan = daily; } }).kt_routine);
  let seed = plan({ week: 6, days: daily, edit: (r) => { r.cycle = 2; r.weekPlan = daily; r.name = 'now'; }, seed: store({ kt_routine_archive: [{ id: 5, archivedAt: add(MON, -20), routine: old }], kt_runs: newest([jog(MON, 5, '30:00'), jog(add(MON, -2), 5, '30:00'), jog(add(MON, -3), 5, '30:00')]) }) });
  const said = (p) => p.evaluate(() => [calcStreakDays(), _streakWords(_streakFact()), _blockWords(_blockFact()).body, /KEEP IT/.test(_streakChip())]);
  const START = 'It starts Mon, Dec 21. Nothing is due before then.';
  await using({ now: at(TUE), seed }, async (app, p) => {
    eq((await said(p)).slice(0, 2), [3, 'One log today and the streak ticks to 4. Don\'t let it drop.'], 'a run is due today');
    await p.evaluate(() => { restoreArchivedRoutine(5); }); await p.click('button:text-is("Restore")');
    eq(await said(p), [3, 'Nothing is due today or tomorrow. The streak stands.', START, false], 'put back');
    seed = await stored(p);
  });
  await using({ now: at(THU), seed }, async (app, p) => {
    eq(await said(p), [3, 'Nothing is due today or tomorrow. The streak stands.', START, false], 'on Thursday, nothing done on Wednesday');
    await p.evaluate((r) => { lsSet('kt_runs', [r].concat(getRuns())); render(); }, jog(WED, 5, '30:00'));
    eq((await said(p))[0], 4, 'a run on one of those days counts');
    seed = await stored(p);
  });
  await using({ now: at(add(MON, 8)), seed }, async (app, p) => {
    eq((await said(p))[0], 0, 'on the Tuesday after its Monday was missed');
  });
});

// ── R6. No programme ─────────────────────────────────────────────────────────
const dots = (app) => app.page.evaluate(() => { const l = [...document.querySelectorAll('#screen span')].find((e) => e.textContent === 'THIS WEEK'); return l ? l.nextElementSibling.textContent : null; });
serial('R6: with no programme there is no week, no "of" and no stepper', () => using({ seed: none(store({ kt_sessions: [sess(TUE)], kt_runs: [jog(MON, 5, '27:30')] })) }, async (app, p) => {
  await app.tab('progress');
  eq([await app.head(), await dots(app)], ['PROGRESS', '2 DAYS'], 'the head and the week');
  assert((await app.text()).indexOf('Programme week') < 0, 'no Programme week stepper');
  await app.seg('Runs'); eq(await dots(app), '2 DAYS', 'on Runs');
  await p.evaluate(() => { lsSet('kt_runs', []); render(); }); eq(await dots(app), '1 DAY', 'one day');
}));
serial('R6: with one, all three stand', () => using({ seed: S5([MON]) }, async (app, p) => {
  await app.tab('progress');
  eq([await app.head(), await dots(app)], ['PROGRESS · WEEK 06 / 12 · BUILD', '1 / 3 DAYS'], 'the head and the week');
  await p.click('#screen button[aria-label="Next week"]');
  eq(await app.head(), 'PROGRESS · WEEK 07 / 12 · BUILD', 'the stepper steps');
}));

// ── R7. The programme's own sentence ─────────────────────────────────────────
const block = (name, o, want) => serial('R7: ' + name, () => using({ hero: 'block', now: o.now, seed: S5([o.log || MON], o) }, async (app) => {
  await app.tab('progress');
  eq(await app.hero(), want, name);
}));
block('its first week', { week: 1 }, ['First week.', 'Week 1', 'of 12.', 'Plenty of programme left to write.']);
block('the first week of two', { week: 1, edit: (r) => { r.weeks.length = 2; } }, ['First week.', 'Week 1', 'of 2.', 'One more week after this one.']);
block('a week of its first half', { week: 6 }, ['Mid-programme.', 'Week 6', 'of 12.', '50% through the programme. Plenty of programme left to write.']);
block('a week of its second half', { week: 9 }, ['Mid-programme.', 'Week 9', 'of 12.', '75% through the programme. Back half. Push.']);
block('its last weeks', { week: 11 }, ['Mid-programme.', 'Week 11', 'of 12.', '92% through the programme. Final stretch — make it count.']);
block('its last week', { week: 12, seed: { kt_final_since: MON } }, ['Last week.', 'Week 12', 'of 12.', 'It ends Sun, Dec 20. Final stretch — make it count.']);
block('once it is over', { week: 12, seed: { kt_final_since: wk(-1) } }, ['Programme done.', 'Week 12', 'of 12.', 'It ended Sun, Dec 13. Week 12 repeats until your next 12 weeks start.']);
block('ended early by the round set', { week: 6, seed: { kt_routine_next: J({ startsOn: wk(1), at: MON }) } }, ['Mid-programme.', 'Week 6', 'of 12.', 'Your next 12 weeks start Mon, Dec 21.']);
block('ended early in its first week', { week: 1, seed: { kt_routine_next: J({ startsOn: wk(2), at: MON }) } }, ['First week.', 'Week 1', 'of 12.', 'Your next 12 weeks start Mon, Dec 28.']);
block('with a round set to follow it', { week: 11, seed: { kt_routine_next: J({ startsOn: wk(1), at: MON, afterEnd: true }) } }, ['Mid-programme.', 'Week 11', 'of 12.', '92% through the programme. Final stretch — make it count.']);
serial('R7: a round held back past its Monday is not still to start then', () => using({ now: at(add(MON, -1)), hero: 'block', seed: S5([add(MON, -3)], { week: 6, monday: wk(-1), seed: { kt_routine_next: J({ startsOn: MON, at: wk(-1) }) } }) }, async (app, p) => {
  const said = () => p.evaluate(() => _blockWords(_blockFact()).body);
  eq(await said(), 'Your next 12 weeks start Mon, Dec 14.', 'on Sunday');
  await p.evaluate(() => openDeckRunner('Pull', true));
  await away(p, at(add(MON, -1), 11), at(TUE, 8));
  eq([(await streakNow(p))[0], await said()], [1, '58% through the programme. Back half. Push.'], 'on Tuesday, held');
}));
block('before it starts', { week: 1, monday: wk(1) }, ['Not started yet.', 'Week 1', 'of 12.', 'It starts Mon, Dec 21. Nothing is due before then.']);

// ── R8. The calendar and a new month ─────────────────────────────────────────
serial('R8: the calendar moves on with the month while the app is open', () => using({ now: at('2026-11-30', 23, 57), seed: S5(['2026-11-30'], { monday: '2026-11-30' }) }, async (app, p) => {
  await app.tab('progress');
  eq(await app.month(), 'NOVEMBER 2026', 'before midnight');
  await p.clock.runFor('06:00');
  eq(await app.month(), 'DECEMBER 2026', 'after it');
  eq(await p.$eval('#screen .cal-day.today', (e) => e.dataset.date), '2026-12-01', 'with today on it');
}));
serial('R8: it moves on when the app comes back to another tab first, and an open day waits', () => using({ now: at('2026-12-31', 22), seed: S5(['2026-12-30'], { monday: '2026-12-28' }) }, async (app, p) => {
  await app.tab('progress'); await app.day('2026-12-30');
  await p.clock.runFor('03:00:00');
  eq([await app.month(), await p.$eval('#cdTitle', (e) => e.textContent)], ['DECEMBER 2026', 'Wednesday, Dec 30, 2026'], 'the day sheet keeps its month behind it');
  await p.click('#cdBody .kt-sheet-x'); await app.tab('log'); await app.tab('progress');
  eq(await app.month(), 'JANUARY 2027', 'then the new month');
}));
serial('R8: a month the owner paged to stays', () => using({ now: at('2026-11-30', 23, 57), seed: S5(['2026-11-30', '2026-10-14'], { monday: '2026-11-30' }) }, async (app, p) => {
  await app.tab('progress');
  await p.click('#screen button[aria-label="Previous month"]');
  await p.clock.runFor('06:00');
  eq(await app.month(), 'OCTOBER 2026', 'still October');
  await p.click('#screen button[aria-label="Next month"]'); await p.click('#screen button[aria-label="Next month"]');
  eq(await app.month(), 'DECEMBER 2026', 'and › goes on to December');
}));

// ── R9. The empty page ───────────────────────────────────────────────────────
const promises = (p) => p.$$eval('#screen .kt-empty-contract', (a) => a.map((e) => [e.children[0].textContent, e.children[1].textContent]));
serial('R9: the empty page promises what comes, and when', () => using({ seed: plan() }, async (app, p) => {
  await app.tab('progress');
  eq(await promises(p), [['AFTER SESSION 1', 'This week’s volume appears here, a bar for each week from your second'],
    ['AFTER 3 SESSIONS OF A LIFT', 'Its strength curve, for the four you log most. Bench and squat show an estimated one-rep max from the first'], ['AFTER YOUR FIRST PR', 'Records ledger, each one marked PR']], 'three promises');
  // and they are kept: one session, then a second week, then a third session of the lift, then six lifts
  const has = async () => { const t = await app.text(); return [(await app.band())[0][0], /2,960/.test((await app.band())[1][0]), /WEEKLY VOLUME/.test(t), !!(await app.card('Strength')), /1 PR · latest Bench Press/.test(t)]; };
  const log = (a) => p.evaluate((a) => { lsSet('kt_sessions', a); recomputePRs(); render(); }, a);
  const max = () => app.card('Est. 1RM');
  await log([sess(TUE, 'Pull', { 'Barbell Row': [[115, 8]] })]);
  eq(await max(), null, 'a first workout with neither: no one-rep max');
  await log([sess(TUE)]);
  eq(await has(), ['1', true, false, false, false], 'after session 1: the week\'s volume; the first time is no record');
  eq(await max(), 'Est. 1RM (Epley formula)Bench234lb', 'after the first bench: its one-rep max');
  const lighter = (d) => sess(d, 'Push', { 'Bench Press': [[180, 8]] });
  await log([sess(TUE), sess(wk(-1))]);
  eq(await has(), ['2', true, true, false, false], 'in a second week: the bars; the same load is no record');
  await log([sess(TUE), lighter(wk(-1))]);
  eq(await has(), ['2', true, true, false, true], 'the first record');
  await log([sess(TUE), sess(wk(-1)), lighter(wk(-2))]);
  eq(await has(), ['3', true, true, true, true], 'after three of the lift: its strength curve');
  const six = ['Bench Press', 'Overhead Press', 'Incline Press', 'Dips', 'Back Squat', 'Lateral Raise'], some = (n) => Object.fromEntries(six.slice(n).map((l) => [l, [[90, 8]]]));
  await log([sess(TUE, 'Push', some(0)), sess(MON, 'Push', some(0)), sess(wk(-1), 'Push', some(0)), sess(wk(-2), 'Push', some(2))]);
  eq((await p.$$eval('#screen [onclick^="toggleStrengthChart"]', (a) => a.map((e) => e.dataset.n))).sort(), six.slice(2).sort(), 'six lifts with three sessions: the four logged most');
  eq(await max(), 'Est. 1RM (Epley formula)Bench114lbSquat114lb', 'bench and squat keep theirs');
}));
serial('R9: the empty Sports card names the button that is there', () => using({ seed: S5([MON]) }, async (app, p) => {
  await app.tab('progress'); await app.seg('Sports');
  assert((await app.text()).indexOf('Log rides, WODs, or matches with + on the Log tab') > 0, 'the card: ' + (await app.text()).match(/No activities yet.{0,120}/));
  await app.tab('log');
  eq(await p.$$eval('.log-subtab', (a) => a.map((e) => e.textContent).pop()), '+', 'the button');
  eq(await p.$eval('.tab[data-tab="log"]', (e) => e.textContent.trim()), 'Log', 'the tab');
}));

// ── R10. The 5k goal ─────────────────────────────────────────────────────────
serial('R10: the 5k goal is a time, and shows none that was not set', () => using({ seed: plan({ seed: store({ kt_runs: [jog(TUE, 5, '26:00'), jog(MON, 5, '30:00')], kt_5k_goal: 'null' }) }) }, async (app, p) => {
  await app.tab('progress');
  eq(await app.goal('5k Time'), ['26:00 / set a target', '', ''], 'no goal: as Bench Press');
  await app.seg('Runs'); eq((await app.goal('5k Time')).slice(0, 2), ['26:00', ''], 'on Runs, which has no field for it');
  await app.seg('Lifts');
  await p.fill('input[aria-label="5k goal time, minutes"]', '24.5'); await p.press('input[aria-label="5k goal time, minutes"]', 'Enter');
  eq([await app.goal('5k Time'), await app.get('kt_5k_goal')], [['26:00 / 24:30', '94%', '24.5'], 1470], 'a goal typed');
  await app.seg('Runs'); eq((await app.goal('5k Time')).slice(0, 2), ['26:00 / 24:30', '94%'], 'on Runs');
  await app.seg('Lifts');
  await p.fill('input[aria-label="5k goal time, minutes"]', '27'); await p.press('input[aria-label="5k goal time, minutes"]', 'Enter');
  eq(await app.goal('5k Time'), ['26:00 / 27:00', '✓ Goal reached', '27'], 'reached');
  await p.fill('input[aria-label="5k goal time, minutes"]', ''); await p.press('input[aria-label="5k goal time, minutes"]', 'Enter');
  eq([await app.goal('5k Time'), await app.get('kt_5k_goal')], [['26:00 / set a target', '', ''], null], 'emptied');
}));
serial('R10: with no 5k yet the line that asks for one stands clear of its field', () => using({ seed: plan({ seed: store({ kt_sessions: [sess(MON)] }) }) }, async (app, p) => {
  await app.tab('progress');
  const gap = await p.evaluate(() => { const f = document.querySelector('#screen input[aria-label="5k goal time, minutes"]'), l = f.parentElement.previousElementSibling; return [l.textContent, Math.round(f.getBoundingClientRect().top - l.getBoundingClientRect().bottom)]; });
  assert(/^5k — log a ~5 km run/.test(gap[0]) && gap[1] >= 4, 'the line and the field: ' + J(gap));
}));
serial('R10: the same time in miles, and over an hour', () => using({ seed: plan({ seed: store({ kt_unit_d: 'mi', kt_5k_goal: 3660, kt_runs: [jog(TUE, 5, '1:02:00')] }) }) }, async (app) => {
  await app.tab('progress');
  eq(await app.goal('5k Time'), ['1:02:00 / 1:01:00', '98%', '61'], 'a slow 5k');
}));

serial('R10: a goal is reached when its two figures say so', async () => {
  const line = async (o, seg, name) => { let r; await using({ seed: plan({ seed: Object.assign(store(o), o) }) }, async (app) => { await app.tab('progress'); if (seg) await app.seg(seg); r = (await app.goal(name)).slice(0, 2); }); return r; };
  const bench = (w) => J([sess(TUE, 'Push', { 'Bench Press': [[w, 1]] })]), run5 = (t) => J([jog(TUE, 5, t)]);
  eq(await line({ kt_sessions: bench(224.9), kt_bench_goal: '225' }, '', 'Bench Press'), ['224.9 lb / 225 lb', '99%'], 'a tenth of a pound short');
  eq(await line({ kt_sessions: bench(224.9), kt_bench_goal: '225', kt_unit_w: 'kg' }, '', 'Bench Press'), ['102 kg / 102 kg', '✓ Goal reached'], 'the same in kg, where the two figures are one');
  eq(await line({ kt_runs: run5('25:05'), kt_5k_goal: '1500' }, 'Runs', '5k Time'), ['25:05 / 25:00', '99%'], '5 seconds short');
  eq(await line({ kt_runs: run5('25:00'), kt_5k_goal: '1500' }, 'Runs', '5k Time'), ['25:00 / 25:00', '✓ Goal reached'], 'on the second');
  eq(await line({ kt_runs: run5('25:05'), kt_run_goal: '5:00' }, 'Runs', 'Avg pace'), ['5:01 / 5:00 /km', '99%'], 'the pace, a second short');
  eq(await line({ kt_runs: run5('25:00'), kt_run_goal: '5:00' }, 'Runs', 'Avg pace'), ['5:00 / 5:00 /km', '✓ Goal hit'], 'the pace, met');
  eq(await line({ kt_runs: run5('25:15'), kt_run_goal: '5:02.6', kt_unit_d: 'mi' }, 'Runs', 'Avg pace'), ['8:08 / 8:07 /mi', '99%'], 'the pace a mile, a second short');
});
serial('R10: the body weight goal too', async () => {
  for (const [now, goal, met, shown, says, o] of [[180.1, 180, false, ['200', '180.1', '180'], '0.1 lb to goal.'], [180, 180, true, ['200', '180', '180'], 'at your goal.'], [209.9, 210, false, ['200', '209.9', '210'], '0.1 lb to goal.'], [210, 210, true, ['200', '210', '210'], 'at your goal.'],
    [181.1, 180.9, true, ['90.7', '82.1', '82.1'], 'at your goal.', { kt_unit_w: 'kg' }], [180.5, 180.4, false, ['90.7', '81.9', '81.8'], '0.1 kg to goal.', { kt_unit_w: 'kg' }], [200, 200, true, ['200', '200', '200'], 'at your goal.'], [199, 200, false, ['200', '199', '200'], '1 lb to goal.']])
    await using({ seed: plan({ seed: Object.assign(store({ kt_bw_goal: String(goal), kt_bw: [{ date: TUE, weight: now }, { date: wk(-3), weight: 200 }] }), o) }) }, async (app, p) => {
      await p.click('.log-subtab:text-is("Body")');
      const t = await app.text(), hero = await p.$eval('#screen .kt-hero-body', (e) => e.textContent);
      eq([/Goal reached/.test(t), (await app.band()).slice(0, 3).map((x) => x[0]), hero.slice(-says.length)], [met, shown, says], now + ' for a goal of ' + goal + (o ? ' in kg' : ''));
    });
});

// ── R11. Ties ────────────────────────────────────────────────────────────────
serial('R11: a tie is neither a win nor a loss', () => using({ seed: plan({ seed: store({ kt_sports: [
  sport(WED, 'Tennis', { setsWon: 2, setsLost: 1 }), sport(TUE, 'Tennis', { setsWon: 1, setsLost: 1 }), sport(MON, 'Tennis', { setsWon: 0, setsLost: 2 }), sport(wk(-1), 'Tennis', { setsWon: 2 }),
  sport(WED, 'Pickleball', { setsWon: 1, setsLost: 1 }),
  sport(WED, 'Basketball', { result: 'Win' }), sport(TUE, 'Basketball', { result: 'Draw' }), sport(MON, 'Basketball', { result: 'Practice' }), sport(wk(-1), 'Basketball', { result: 'Loss' })] }) }) }, async (app) => {
  await app.tab('progress'); await app.seg('Sports');
  assert(/2Wwins1Llosses67%win rate/.test(await app.card('Tennis')), 'three of the four were decided: ' + await app.card('Tennis'));
  assert(/1Wwins1Llosses50%win rate/.test(await app.card('Basketball')), 'a win, a loss, a draw and a practice: ' + await app.card('Basketball'));
  assert(/0Wwins0Llosses—win rate/.test(await app.card('Pickleball')), 'only a tie: ' + await app.card('Pickleball'));
}));

// ── R12. A workout with no lifts ─────────────────────────────────────────────
serial('R12: a workout with no lifts offers no Edit sets; one with lifts still does', () => using({ seed: plan({ seed: store({ kt_sessions: [sess(TUE, 'Push', {}), sess(MON)] }) }) }, async (app, p) => {
  const acts = () => p.$$eval('#cdBody .kt-cd-acts button', (a) => a.map((e) => e.textContent));
  await app.tab('progress'); await app.day(TUE);
  eq(await acts(), ['Share card', 'Delete'], 'no lifts');
  await p.click('#cdBody .kt-sheet-x'); await app.day(MON);
  eq(await acts(), ['Share card', 'Edit sets', 'Delete'], 'lifts');
  await p.click('#cdBody button:text-is("Edit sets")'); await p.waitForSelector('#se_0_0_r');
}));

// ── R13. Milestones ──────────────────────────────────────────────────────────
serial('R13: a milestone earned is not the next one too', () => using({ seed: plan({ seed: store({ kt_milestones: { 'km-25': 1, 'km-50': add(MON, -40) }, kt_runs: [jog(TUE, 40, '4:00:00')] }) }) }, async (app) => {
  await app.tab('progress'); await app.seg('Runs');
  const t = await app.text();
  assert(/✓\s*50 km run all-time/.test(t) && !/○\s*50 km run/.test(t) && /○\s*100 km run all-time\s*40% THERE/.test(t), 'the shelf: ' + (t.match(/MILESTONES.{0,260}/i) || [t.slice(-600)])[0]);
}));
serial('R13: the gold streak chip says the streak there is', () => using({ now: at(WED, 18), seed: S5([MON, wk(-1), add(wk(-1), 2), add(wk(-1), 4), add(wk(-2), 2), add(wk(-2), 4)], { seed: { kt_milestones: '{}' } }) }, async (app, p) => {
  const chip = () => p.$eval('#screen .kt-streak-chip', (e) => e.textContent), put = (f, x) => p.evaluate(([f, x]) => { lsSet('kt_sessions', f === 'in' ? [x].concat(getSessions()) : getSessions().filter((s) => s.date !== x)); checkMilestones(); render(); }, [f, x]);
  eq(await chip(), '6-DAY STREAK · TRAIN TODAY TO KEEP IT', 'six, a training day');
  await put('in', sess(WED, 'Pull')); eq(await chip(), '◆ 7-DAY STREAK', 'the seventh, today');
  const card = () => p.$eval('#screen .kt-session-done', (e) => (e.textContent.match(/◆ [^◆]*?(STREAK|LOGGED)/) || [''])[0]);
  eq(await card(), '◆ 7-DAY STREAK', 'the finished workout under it');
  await put('out', add(wk(-1), 4)); eq([await chip(), await card()], ['2-DAY STREAK', ''], 'last Friday\'s deleted');
}));
serial('R13: and all of it when a day filled in joins two', () => using({ now: at(WED, 18), seed: S5([MON, WED, wk(-1), add(wk(-1), 4), wk(-2), add(wk(-2), 2), add(wk(-2), 4)], { seed: { kt_milestones: '{}' } }) }, async (app, p) => {
  const chip = () => p.$eval('#screen .kt-streak-chip', (e) => e.textContent);
  eq(await chip(), '3-DAY STREAK', 'last Wednesday missed');
  await p.evaluate((x) => { lsSet('kt_sessions', getSessions().concat([x]).sort((a, b) => (a.date < b.date ? 1 : -1))); checkMilestones(); render(); }, sess(add(wk(-1), 2)));
  eq(await chip(), '◆ 8-DAY STREAK', 'filled in');
}));

// ── R14. The reminders ───────────────────────────────────────────────────────
// Set on the Monday of the last week, the round changes nothing in the seven days the widget shows.
serial('R14: the reminders follow a round the moment it is set', () => using({ native: true, now: at(MON, 8),
  init: 'window.__rem = []; Capacitor.Plugins.LocalNotifications.schedule = (a) => { window.__rem.push(a.notifications); return Promise.resolve({}); };',
  seed: plan({ week: 12, edit: (r) => { r.weeks[0].weekPlan = ['Rest', 'Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest']; }, seed: { kt_final_since: MON, kt_notif_daily: '1', kt_notif_hour: '9' } }) }, async (app, p) => {
  const times = () => p.evaluate(() => window.__rem.length), days = () => p.evaluate(() => window.__rem[window.__rem.length - 1].map((n) => _ymdLocal(new Date(n.schedule.at)) + ' ' + n.title.slice(9, -4)));
  const sync = () => p.evaluate(() => { render(); clearTimeout(_nativeSyncTimer); _runNativeSync(); });
  await sync();
  eq((await days()).slice(0, 6), [MON + ' push', WED + ' pull', add(MON, 4) + ' legs', wk(1) + ' push', add(wk(1), 2) + ' pull', add(wk(1), 4) + ' legs'], 'this round\'s days');
  const n = await times(); await sync(); eq(await times(), n, 'nothing changed: not set again');
  await p.evaluate(() => { setNextRound('monday'); }); await sync();
  eq((await days()).slice(0, 6), [MON + ' push', WED + ' pull', add(MON, 4) + ' legs', add(wk(1), 1) + ' push', add(wk(1), 3) + ' pull', add(wk(1), 5) + ' legs'], 'the new round\'s from next Monday');
  await p.evaluate(() => { cancelNextRound(); }); await sync();
  eq((await days())[3], wk(1) + ' push', 'taken back');
}));
serial('R14: with the programme gone its reminders go', () => using({ native: true, now: at(MON, 8),
  init: "window.__rem = []; Capacitor.Plugins.LocalNotifications.schedule = (a) => { window.__rem.push('set ' + a.notifications.length); return Promise.resolve({}); }; Capacitor.Plugins.LocalNotifications.cancel = (a) => { if (a.notifications.length > 1) window.__rem.push('cleared ' + a.notifications.length); return Promise.resolve({}); };",
  seed: plan({ seed: { kt_notif_daily: '1', kt_notif_hour: '9' } }) }, async (app, p) => {
  const sync = () => p.evaluate(() => { render(); clearTimeout(_nativeSyncTimer); _runNativeSync(); const r = window.__rem; window.__rem = []; return r; });
  eq((await sync()).slice(-2), ['cleared 28', 'set 12'], 'three days a week for 28 days');
  await p.evaluate(() => { resetCustomRoutine(); }); await p.click('button:text-is("Reset")');
  eq(await sync(), ['cleared 28'], 'reset');
  eq(await sync(), [], 'once');
}));

// ── R15. The Monday review ───────────────────────────────────────────────────
serial('R15: a week that planned nothing was not done to plan', () => using({ now: at(MON), seed: plan({ edit: (r) => { r.weeks[4].weekPlan = Array(7).fill('Rest'); }, seed: store({ kt_runs: [jog(wk(-1), 5, '30:00')] }) }) }, async (app, p) => {
  await p.evaluate(() => { startWeeklyReview(); });
  const t = await p.$eval('#weekReviewOverlay', (e) => e.textContent.replace(/\s+/g, ' '));
  assert(/^WEEK 5 WRAPPEDNothing was planned last week\. What you did still counts\./.test(t) && t.indexOf('DONE1 day, 0 planned') > 0, 'the sheet: ' + t.slice(0, 200));
}));
