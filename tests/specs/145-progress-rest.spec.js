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
// - guard: beside those, every figure and word of Progress, of Today, of the posters' models, of the Monday review and
//   of what the coach is told is as on the page before (e0b135f), on the demo seed and on a year of logs in lb/km and
//   kg/mi: each difference is named.
// FP145_PAGE=<file> runs the cases on another page text, to show which fail on an older page; FP145_ONLY=<regex> runs
// some of them: neither is ever a pass of the spec.
const { execFileSync } = require('child_process');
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
}));
serial('R1: ten weeks at most, ending with the last week that has a run; miles too', () => using({ seed: plan({ seed: store({ kt_unit_d: 'mi', kt_runs: newest([
  jog(add(wk(-40), 1), 6, '33:00'), jog(add(wk(-11), 1), 6, '33:00'), jog(add(wk(-4), 1), 10, '55:00'), jog(add(wk(-2), 1), 5, '27:30')]) }) }) }, async (app) => {
  await app.tab('progress'); await app.seg('Runs');
  eq(await app.points('Weekly distance'), [3.7, 0, 0, 0, 0, 0, 0, 6.2, 0, 3.1].map((mi, i) => M(wk(i - 11)) + ' · ' + mi), 'ten weeks');
  assert((await app.card('Weekly distance')).indexOf('3.11mi · wk of ' + M(wk(-2))) > 0, 'the last week is named: ' + await app.card('Weekly distance'));
}));

// The lowest place of the chart's line, its curves walked, and the place of 0.
const lowest = (p, lbl) => p.evaluate((lbl) => {
  const c = [...document.querySelectorAll('#screen .chart-card .chart-lbl')].find((e) => e.textContent.trim().indexOf(lbl) === 0).closest('.chart-card');
  const line = c.querySelector('path[fill="none"]'), n = line.getTotalLength(); let y = 0;
  for (let i = 0; i <= 400; i++) y = Math.max(y, line.getPointAtLength(n * i / 400).y);
  return [Math.round(y * 10) / 10, Math.max(...[...c.querySelectorAll('circle[onclick]')].map((e) => +e.getAttribute('cy')))];
}, lbl);
serial('R1: the line rests on 0 through the empty weeks and never goes under it', async () => {
  for (const weeks of [[-8, -7, -2, -1, 0], [-9, -5, -4, 0], [-3, 0]]) await using({ seed: plan({ seed: store({ kt_runs: newest(weeks.map((n, i) => jog(add(wk(n), 1), [12, 3, 9, 0.4, 14][i], '55:00'))) }) }) }, async (app, p) => {
    await app.tab('progress'); await app.seg('Runs');
    eq(await lowest(p, 'Weekly distance'), [100, 100], 'runs in the weeks ' + weeks);
  });
});

// ── R2. The Runs figure is called what it is ─────────────────────────────────
serial('R2: the distance of all time says so; this week\'s follows it', () => using({ seed: plan({ seed: store({ kt_runs: [jog(TUE, 5, '27:30'), jog(add(wk(-2), 1), 8, '44:00')] }) }) }, async (app, p) => {
  await app.tab('progress'); await app.seg('Runs');
  eq((await app.band())[1], ['13km', 'all-time · 5 km this wk'], 'the middle figure');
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
      seed = await p.evaluate(() => Object.fromEntries(Object.keys(localStorage).map((k) => [k, localStorage.getItem(k)])));
    });
  }));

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
  eq(await has(), ['1', true, false, false, true], 'after session 1: the week\'s volume and the first record');
  eq(await max(), 'Est. 1RM (Epley formula)Bench234lb', 'after the first bench: its one-rep max');
  await log([sess(TUE), sess(wk(-1))]);
  eq(await has(), ['2', true, true, false, true], 'in a second week: the bars');
  await log([sess(TUE), sess(wk(-1)), sess(wk(-2))]);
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
serial('R10: the same time in miles, and over an hour', () => using({ seed: plan({ seed: store({ kt_unit_d: 'mi', kt_5k_goal: 3660, kt_runs: [jog(TUE, 5, '1:02:00')] }) }) }, async (app) => {
  await app.tab('progress');
  eq(await app.goal('5k Time'), ['1:02:00 / 1:01:00', '98%', '61'], 'a slow 5k');
}));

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

// ── guard. Everything else says what it said ─────────────────────────────────
// The page before the rows above (web 20261223-8), beside this one, on the same log at the same minute: the whole tab on
// its three segments, the seven sentences, Today, the day sheets, Compare, the posters' models, the Monday review and the
// coach's prompt. What differs is listed here as [before, now]; a change to come that means to move a figure adds its own.
const BEFORE = 'e0b135f';
let _before = null;
const before = () => _before || (_before = execFileSync('git', ['show', BEFORE + ':index.html'], { cwd: require('path').resolve(__dirname, '..', '..'), encoding: 'utf8', maxBuffer: 256 * 1024 * 1024 }));
// A year nobody edited: three lifts days, two runs and an activity a week, a weigh-in a week, loads that climb.
function year(end) {
  const S = [], R = [], P = [], B = [], best = {};
  for (let w = 51; w >= 0; w--) {
    const m = add(MON, -7 * w), up = Math.floor((51 - w) / 4) * 5;
    const day = (n, type, lifts) => {
      const d = add(m, n); if (d > end) return;
      const s = sess(d, type, lifts, { week: Math.max(1, 6 - w), startedAt: at(d, 17).getTime() });
      s.exercises.forEach((e) => { if (!(best[e.name] >= e.weight)) { best[e.name] = e.weight; s.prs.push(e.name); } });
      S.push(s);
    };
    day(0, 'Push', { 'Bench Press': [[135 + up, 8], [135 + up, 8], [135 + up, 7]], 'Overhead Press': [[75 + up, 8], [75 + up, 8]] });
    day(2, 'Pull', { 'Barbell Row': [[115 + up, 10], [115 + up, 10]], 'Pull Up': [[0, 8], [0, 6]] });
    day(4, 'Legs', { 'Back Squat': [[185 + up, 5], [185 + up, 5]], 'Romanian Deadlift': [[155 + up, 8]] });
    const run = (n, km, sec) => { const d = add(m, n), t = Math.round(km * (sec - (51 - w))); if (d <= end) R.push(jog(d, km, Math.floor(t / 60) + ':' + String(t % 60).padStart(2, '0'), { hr: 140 + (w % 9) })); };
    run(1, 5, 360); run(5, 8 + (w % 5), 390);
    const sp = add(m, 3); if (sp <= end) P.push(w % 3 === 0 ? sport(sp, 'Tennis', { setsWon: w % 2 ? 2 : 0, setsLost: 1 }) : w % 3 === 1 ? sport(sp, 'Cycling', { distance: 20 + (w % 7) }) : sport(sp, 'Basketball', { result: w % 2 ? 'Win' : 'Loss' }));
    B.push({ id: at(m, 6).getTime(), date: m, weight: Math.round((190 - (51 - w) * 0.2) * 10) / 10 });
  }
  return { kt_sessions: S.reverse(), kt_runs: R.reverse(), kt_sports: P.reverse(), kt_bw: B.reverse(), kt_prs: best, kt_bench_goal: 225, kt_squat_goal: 315, kt_bw_goal: 175, kt_5k_goal: 1500 };
}
// Everything there is to read, as {place: [tokens]}.
const READ = async (days) => {
  const out = {}, wait = (ms) => new Promise((r) => setTimeout(r, ms));
  const html = (el) => el.innerHTML.replace(/\bcg\d+/g, 'cg').split(/(?=<)|(?<=>)/).map((x) => x.trim()).filter(Boolean);
  const lines = (s) => String(s).split('\n');
  switchTab('log'); out.today = html(document.getElementById('screen'));
  progressTab = 'lifts'; switchTab('progress'); await wait(30);
  ['lifts', 'runs', 'sports'].forEach((t) => { setProgressTab(t); out[t] = html(document.getElementById('screen')); });
  _progressHeroVariants().forEach((v) => { out['sentence ' + v.key] = [v.greeting, v.line1, v.line2, v.body]; });
  setProgressTab('lifts'); showAllPRs = true; render(); out.records = html(document.getElementById('screen')); showAllPRs = false; render();
  days.forEach((d) => { openCalDay(d); out['day ' + d] = html(document.getElementById('cdBody')); closeCalDay(); });
  ['lift', 'run'].forEach((k) => { cmpOn = true; cmpKind = k; const L = k === 'run' ? getRuns() : getSessions(); cmpPicks = [String(L[0].id), String(L[3].id)]; render(); out['compare ' + k] = html(document.getElementById('cal-detail')).concat(html(document.getElementById('cmp-tray'))); openCompareSheet();
    const sh = [...document.querySelectorAll('.kt-sheet-overlay')].pop(); out['compare sheet ' + k] = html(sh); sh.remove(); _cmpExit(); });
  const mon = getMondayISO();
  out.posters = [0, -1, -5, -30].map((n) => JSON.stringify(_weekStats(addDays(mon, 7 * n), 6))).concat([mon, addDays(mon, -40), addDays(mon, -200)].map((d) => JSON.stringify(_monthStats(d.slice(0, 7)))), getSessions().slice(0, 4).map((s) => JSON.stringify(_shareCardModel(s))));
  out.review = lines(_buildWeekReviewMsg());
  openLocalWeekReview(); const rv = [...document.querySelectorAll('.kt-sheet-overlay')].pop(); out['review sheet'] = rv ? html(rv) : ['none']; if (rv) rv.remove();
  out.coach = lines(buildSystemPrompt());
  out.stored = Object.keys(localStorage).sort().filter((k) => k !== 'kt_last_open' && k !== 'kt_wch_log');
  return out;
};
// The runs of tokens that differ, as [before, now] in words (or as markup when the words are the same).
function hunks(a, b) {
  const n = a.length, m = b.length, L = Array.from({ length: n + 1 }, () => new Uint16Array(m + 1)), out = [];
  for (let i = n - 1; i >= 0; i--) for (let j = m - 1; j >= 0; j--) L[i][j] = a[i] === b[j] ? L[i + 1][j + 1] + 1 : Math.max(L[i + 1][j], L[i][j + 1]);
  let i = 0, j = 0, x = [], y = [];
  const put = () => {
    if (!x.length && !y.length) return;
    const w = (t) => t.filter((s) => s[0] !== '<').join(' ');
    out.push(w(x) !== w(y) ? [w(x), w(y)] : [x.join(''), y.join('')]); x = []; y = [];
  };
  while (i < n || j < m) {
    if (i < n && j < m && a[i] === b[j]) { put(); i++; j++; } else if (j >= m || (i < n && L[i + 1][j] >= L[i][j + 1])) x.push(a[i++]); else y.push(b[j++]);
  }
  put();
  return out;
}
const guard = (name, o, want) => serial('guard: ' + name, async () => {
  const got = [];
  for (const html of [before(), PAGE]) {
    const app = await open(Object.assign({ hero: 'total' }, o, html ? { html } : {}));
    try { got.push(await app.page.evaluate(READ, o.days)); assert(!app.errors.length, 'no page error: ' + app.errors.join(' | ')); } finally { await app.close(); }
  }
  const diff = {};
  Object.keys(Object.assign({}, got[0], got[1])).forEach((k) => { const h = hunks(got[0][k] || [], got[1][k] || []); if (h.length) diff[k] = h; });
  eq(diff, want, name);
});
const BLOCK = [['Mid-block.', 'Mid-programme.'], ['of build. 50% through the programme. Back half. Push.', 'of 12. 50% through the programme. Plenty of programme left to write.']];   // R7
guard('the demo seed', { now: at('2026-07-21', 20), days: ['2026-07-21', '2026-07-20'], seed: { kt_streak_seeded: '1' } }, {
  lifts: [['9:30 / 5:00 /km', '47:30 / 25:00']],                                                                                        // R10
  runs: [['', 'all-time ·'], ['', '</span>'], ['9:30 / 5:00 /km', '47:30 / 25:00']],                                            // R2, R10
  sports: [['Log rides, WODs, or matches from the + tab —', 'Log rides, WODs, or matches with + on the Log tab —']],                    // R9
  'sentence block': BLOCK,
  records: [['9:30 / 5:00 /km', '47:30 / 25:00']],                                                                                      // R10
});
guard('a year in lb and km, on a Sunday', { now: at(SUN, 20), days: [add(MON, 4), SAT, THU], seed: plan({ seed: store(year(SUN)) }) }, {
  lifts: [['5:09 / 5:00 /km', '25:45 / 25:00']],                                                                                        // R10
  runs: [['', 'all-time ·'], ['', '</span>'], ['5:09 / 5:00 /km', '25:45 / 25:00']],                                          // R2, R10
  'sentence streak': [['One log today and the streak ticks to 25. Don\'t let it drop.', 'Nothing is due today. Stack tomorrow and you\'re at 25.']],   // R5
  'sentence block': BLOCK,
  records: [['5:09 / 5:00 /km', '25:45 / 25:00']],                                                                                      // R10
});
guard('a year in kg and miles', { now: at(WED, 20), days: [WED, TUE, add(wk(-1), 3)], seed: plan({ seed: store(Object.assign(year(WED), { kt_unit_w: 'kg', kt_unit_d: 'mi' })) }) }, {
  lifts: [['8:17 / 8:03 /mi', '25:45 / 25:00']],                                                                                        // R10
  runs: [['', 'all-time ·'], ['', '</span>'], ['8:17 / 8:03 /mi', '25:45 / 25:00']],                                      // R2, R10
  'sentence streak': [['23 days in a row. This is the kind of consistency that compounds.', '23 training days without a miss. This is the kind of consistency that compounds.']],   // R5
  'sentence block': BLOCK,
  'sentence bw': [['81.5 kg ↓ −4.5\u00a0kg total.', '81.6 kg ↓ −4.6\u00a0kg total.']],                                                            // R4
  records: [['8:17 / 8:03 /mi', '25:45 / 25:00']],                                                                                      // R10
});
