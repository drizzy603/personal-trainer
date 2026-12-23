// 145: the Progress tab says what is so (rows R1, R2, R4, R10). Each case is a screen the owner can open, read as it stands
// there, that said something else than it counts on the page before it (web 20261223-8):
// - R1: Weekly distance has every week of its span, 0 where none was run, ten at most.
// - R2: the distance on Runs is called all-time; this week's follows it.
// - R4: the sentence about body weight rounds as body weight.
// - R10: the 5k goal is a time; no goal set, none shown.
// FP145_PAGE=<file> runs the cases on another page text, to show which fail on an older page; FP145_ONLY=<regex> runs
// some of them: neither is ever a pass of the spec.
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

// ── R2. The Runs figure is called what it is ─────────────────────────────────
serial('R2: the distance of all time says so; this week\'s follows it', () => using({ seed: plan({ seed: store({ kt_runs: [jog(TUE, 5, '27:30'), jog(add(wk(-2), 1), 8, '44:00')] }) }) }, async (app, p) => {
  await app.tab('progress'); await app.seg('Runs');
  eq((await app.band())[1], ['13km', 'all-time · 5 km this wk'], 'the middle figure');
  await app.day(TUE); await p.click('#cdBody button:text-is("Delete")');
  eq((await app.band())[1], ['8km', 'all-time'], 'with no run this week');
}));

// ── R4. Body weight ──────────────────────────────────────────────────────────
serial('R4: the sentence about body weight keeps its tenth', () => using({ hero: 'bw', seed: plan({ seed: store({ kt_unit_w: 'kg', kt_bw: [{ date: TUE, weight: 177 }, { date: add(MON, -20), weight: 178.6 }] }), }) }, async (app) => {
  await app.page.evaluate((s) => { lsSet('kt_sessions', [s]); }, sess(MON));
  await app.tab('progress');
  eq((await app.hero()).slice(0, 3), ['Body weight.', '80.3 kg', '↓ −0.7\u00a0kg total.'], 'the sentence');
  assert(/^Body Weight80\.3kg/.test(await app.card('Body Weight')), 'as its card: ' + await app.card('Body Weight'));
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
