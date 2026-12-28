// The open workout under test (specs 140 and 161): a day, a programme of one lift day, a logged workout, and the workout
// driven by taps and typing as the owner drives it. require('../lib/workout')('140') reads FP140_PAGE and FP140_ONLY.
const { boot, assert, run, SEED } = require('./harness');

module.exports = function (spec) {
const P_ = 'FP' + spec + '_PAGE', O_ = 'FP' + spec + '_ONLY';
const PAGE = process.env[P_] ? require('fs').readFileSync(process.env[P_], 'utf8') : null;
const ONLY = process.env[O_] ? new RegExp(process.env[O_]) : null;
if (PAGE || ONLY) { process.exitCode = 1; process.on('exit', () => console.error('  ' + P_ + ' or ' + O_ + ' is set: not a pass of spec ' + spec)); }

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

// ── Days and programmes ──────────────────────────────────────────────────────
const isoOf = (d) => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
const day = (n) => { const d = new Date(); d.setHours(12, 0, 0, 0); d.setDate(d.getDate() + n); return isoOf(d); };
const dow = (new Date().getDay() + 6) % 7;
const lift = (name, sets, reps, weight, o) => Object.assign({ name, sets, reps, weight, rpe: 8 }, o || {});
const BENCH = () => lift('Bench Press', 2, 8, 185, { isMain: true });
const INCLINE = () => lift('Incline Press', 2, 10, 60);
const RAISE = () => lift('Lateral Raise', 2, 15, 20);

// Every day of the week is the lift day `o.slot` (Push) with the lifts `exs`, week 6 of 12 (o.week); week 12 is the
// deload. o.edit(routine) changes the rest, o.seed the other keys. A list per week: exs is a function of the week number.
function plan(exs, o = {}) {
  const r = JSON.parse(SEED.kt_routine), slot = o.slot || 'Push';
  r.weekPlan = [0, 1, 2, 3, 4, 5, 6].map((i) => (o.onlyToday && i !== dow ? 'Rest' : slot));
  r.weeks.forEach((w, i) => {
    delete w.weekPlan; delete w.wkNote; w.runs = {}; w.sports = {};
    ['push', 'pull', 'legs', 'legs2', 'arms', 'day6', 'day7'].forEach((k) => { delete w[k]; });
    w[slot.toLowerCase()] = JSON.parse(J(typeof exs === 'function' ? exs(i + 1) : exs));
  });
  if (o.edit) o.edit(r);
  return Object.assign({ kt_routine: J(r), kt_week: String(o.week || 6), kt_week_monday: day(-dow), kt_sessions: '[]', kt_prs: '{}', kt_weights: '{}', kt_runs: '[]', kt_sports: '[]' }, o.seed || {});
}
// A logged workout n days ago: {lift: [[load, reps], ...]}.
const session = (n, lifts, o) => Object.assign({ id: new Date(day(n) + 'T10:00:00').getTime(), date: day(n), type: 'Push', week: 5, note: '', prs: [],
  exercises: Object.keys(lifts).map((name) => { const s = lifts[name]; return { name, sets: s.length, reps: s.map((x) => x[1]), weight: Math.max(...s.map((x) => x[0])), weightLog: s.map((x) => x[0]), rpe: 8, rpeLog: s.map(() => 8) }; }) }, o || {});

// ── The page ─────────────────────────────────────────────────────────────────
async function open(opts = {}) {
  const app = await boot(Object.assign(PAGE ? { html: PAGE } : {}, opts));
  const p = app.page, R = '#runner-root ', S = '#runner-ex-edit-sheet ';
  p.setDefaultTimeout(5000);
  app.txt = (sel) => p.$eval(sel, (e) => e.innerText.replace(/\s+/g, ' ').trim());
  app.raw = (sel) => p.$eval(sel, (e) => e.textContent.replace(/\s+/g, ' ').trim());   // the words of the markup, before the room's capitals
  app.has = async (sel) => !!(await p.$(sel));
  app.val = (sel) => p.$eval(sel, (e) => e.value);
  app.get = (k) => p.evaluate((k) => { try { return JSON.parse(localStorage.getItem(k)); } catch (e) { return localStorage.getItem(k); } }, k);
  app.wait = (ms) => p.waitForTimeout(ms);
  app.toast = () => p.evaluate(() => { const t = document.getElementById('toast'); return t.classList.contains('show') ? t.textContent : ''; });
  app.undo = () => p.click('#toast .kt-toast-undo');
  // START on Today, then Begin workout
  app.start = async () => { await p.click('#screen [onclick*="startTodaySession()"]'); await p.click('#sessionOverviewOverlay [onclick*="openDeckRunner()"]'); await p.waitForSelector(R + '.kt-r-card'); };
  app.btn = (t) => p.click(R + 'button:text-is("' + t + '")');
  app.hasBtn = (t) => app.has(R + 'button:text-is("' + t + '")');
  // a tap on an empty part of the card: READY <-> LOGGING
  app.card = () => p.evaluate(() => document.querySelector('#runner-root .kt-r-card[onclick]').click());
  app.logging = () => app.has(R + '.kt-eng');
  app.log = async (n) => { for (let i = 0; i < (n || 1); i++) { if (await app.has(R + '.kt-rest')) await p.click(R + '.kt-rest-go'); if (!(await app.logging())) await app.card(); await p.click(R + '.kt-eng-done'); } };
  app.skipRest = () => p.click(R + '.kt-rest-go');
  app.pill = (n) => p.$eval(R + '.kt-r-pill:nth-child(' + n + ')', (e) => e.click());   // the Undo of a toast may lie over the last ones
  // which face the card shows, and of which lift
  app.face = () => p.evaluate(() => {
    const q = (s) => document.querySelector('#runner-root .kt-r-card[onclick] ' + s), t = (s) => { const e = q(s); return e ? e.textContent.trim() : ''; };
    return [q('.kt-done') ? 'DONE' : q('.kt-rest') ? 'REST' : q('.kt-eng') ? 'LOGGING' : 'READY', t('.kt-done-name') || t('.kt-eng-name') || t('.kt-r-card-name')];
  });
  app.meta = () => p.$$eval(R + '.kt-r-card-top .kt-r-card-meta', (a) => a.map((e) => e.textContent));
  app.rows = () => p.$$eval(R + '.kt-lr-val', (a) => a.map((e) => e.textContent.trim()));
  app.weight = () => app.val(R + '.kt-step:not(.reps) input');
  app.reps = () => app.val(R + '.kt-step.reps input');
  app.pct = () => app.txt(R + '.kt-r-pct');
  // a field as a finger and the keyboard use it
  app.type = async (sel, v) => { await p.click(sel); await p.$eval(sel, (e) => e.select()); await p.keyboard.press('Backspace'); if (v !== '') await p.keyboard.type(String(v)); };
  app.W = R + '.kt-step:not(.reps) input'; app.N = R + '.kt-step.reps input';
  // the Edit sheet
  app.edit = () => p.click(R + '[onclick*="openRunnerExEdit("]');
  app.sheet = (t) => p.click(S + 'button:has-text("' + t + '")');
  app.pick = async (name) => { await p.click(S + '[onclick*="_openRunnerExPicker()"]'); await p.click('#runner-ex-picker-list button[data-n="' + name + '"]'); };
  app.add = async (name) => { await app.sheet('+ Add exercise after'); await p.click('#runner-ex-picker-list button[data-n="' + name + '"]'); };
  app.ew = '#runner-ex-weight-input'; app.es = '#runner-ex-sets-input'; app.er = '#runner-ex-reps-input';
  app.programme = () => app.sheet('Also update my programme');
  app.save = () => app.sheet('Save Changes');
  app.sheetText = () => app.raw(S);
  // a question
  app.ask = () => p.evaluate(() => { const s = document.querySelector('.kt-close-sheet'); return s ? { t: s.querySelector('.kt-close-sheet-ttl').textContent, b: (s.querySelector('.kt-close-sheet-sub') || {}).textContent || '', btns: [...s.querySelectorAll('button')].map((b) => b.textContent.trim()) } : null; });
  app.answer = (t) => p.click('.kt-close-sheet button:has-text("' + t + '")');
  app.week = async (w, slot) => (await app.get('kt_routine')).weeks[w - 1][slot || 'push'];
  await p.waitForFunction(() => !coachCardLoading);
  return app;
}
async function using(opts, fn) {
  const app = await open(opts);
  try { await fn(app, app.page); assert(!app.errors.length, 'no page error: ' + app.errors.join(' | ')); } finally { await app.close(); }
}

return { serial, J, eq, isoOf, day, dow, lift, BENCH, INCLINE, RAISE, plan, session, open, using };
};
