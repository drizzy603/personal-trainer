// Pages of specs that read a screen as it stands on a day of a programme (146 and up): a clock set to one week of
// December 2026 (Monday the 14th to Sunday the 20th), logs and programmes made in a line, one case at a time.
//   plan({days, week, monday, edit, seed})  the demo programme on those days, in that week, with nothing logged but `seed`
//   none(seed)                              a phone with no programme
//   using({now, seed, ...boot's own}, fn)   opens it and gives fn the app and its page; a page error fails the case
// FP<nnn>_PAGE=<file> runs a spec's cases on another page text, to show which fail on an older page; FP<nnn>_ONLY=<regex>
// runs some of them: neither is ever a pass of the spec.
const fs = require('fs');
const path = require('path');
const { boot, assert, run, SEED } = require('./harness');

// The page or the cases asked for on the command line, by the number the spec's file starts with.
const N = path.basename(require.main.filename).split('-')[0], P = 'FP' + N + '_PAGE', O = 'FP' + N + '_ONLY';
const PAGE = process.env[P] ? fs.readFileSync(process.env[P], 'utf8') : null;
const ONLY = process.env[O] ? new RegExp(process.env[O]) : null;
if (PAGE || ONLY) { process.exitCode = 1; process.on('exit', () => console.error('  ' + P + ' or ' + O + ' is set: not a pass of spec ' + N)); }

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
const weighed = (date, weight, o) => Object.assign({ id: at(date, 8).getTime() + (++_id), date, weight }, o || {});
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

module.exports = { serial, J, eq, assert, at, isoOf, add, MON, TUE, WED, THU, FRI, SAT, SUN, wk, sess, jog, sport, weighed, newest, plan, none, store, open, using };
