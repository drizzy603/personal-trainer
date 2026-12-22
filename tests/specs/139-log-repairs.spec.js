// 139: repairs on the Log tab. Each case is a flow the owner can make, by taps and typing, that went wrong on the page
// before it (web 20261222-2):
// - 1: a weigh-in or measurements that were saved leave an empty box and today's date (a second tap logged them twice);
//   a refused log, or one the storage would not take, keeps what was typed.
// - 2: what the owner changed in an open form of Log survives every redraw (a date, a menu, a field emptied), on Body, a
//   pinned activity, + and the run form; what they did not touch follows the page (a date nobody touched is the new day
//   after midnight); a form that was saved starts fresh.
// - 3: today's finished workout deleted or moved gives START back without a relaunch.
// - 4: a run or activity day already logged says done, on Log > Workout and on Log > Run.
// FP139_PAGE=<file> runs the cases on another page text, to show which fail on an older page; FP139_ONLY=<regex> runs
// some of them: neither is ever a pass of the spec.
const { boot, assert, run, SEED } = require('../lib/harness');

const PAGE = process.env.FP139_PAGE ? require('fs').readFileSync(process.env.FP139_PAGE, 'utf8') : null;
const ONLY = process.env.FP139_ONLY ? new RegExp(process.env.FP139_ONLY) : null;
if (PAGE || ONLY) { process.exitCode = 1; process.on('exit', () => console.error('  FP139_PAGE or FP139_ONLY is set: not a pass of spec 139')); }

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

// ── Days ─────────────────────────────────────────────────────────────────────
const isoOf = (d) => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
const day = (n, from) => { const d = from ? new Date(from) : new Date(); d.setHours(12, 0, 0, 0); d.setDate(d.getDate() + n); return isoOf(d); };
const dowOf = (d) => ((d ? new Date(d) : new Date()).getDay() + 6) % 7;
const monday = (from) => day(-dowOf(from), from);
const DOW = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
// The page's own words for a day ("Mon, Dec 14", with the year when it is another one).
const dayWords = (iso) => {
  const d = new Date(iso + 'T00:00:00'), o = { weekday: 'short', month: 'short', day: 'numeric' };
  if (d.getFullYear() !== new Date().getFullYear()) o.year = 'numeric';
  return d.toLocaleDateString('en-US', o);
};

// The demo programme with one lift a day, today set to `today`; o.run is today's planned run, o.edit changes the rest.
function plan(today, o = {}) {
  const r = JSON.parse(SEED.kt_routine), i = dowOf(o.at);
  const wp = ['Push', 'Rest', 'Pull', 'Rest', 'Legs', 'Rest', 'Rest'];
  wp[i] = today;
  r.weekPlan = wp;
  r.weeks.forEach((w) => {
    delete w.weekPlan; delete w.wkNote;
    ['push', 'pull', 'legs'].forEach((k) => { w[k] = w[k].slice(0, 1); });
    w.runs = {}; w.sports = {};
    if (o.run) w.runs[DOW[i]] = o.run;
    if (o.deload) w.bName = 'DELOAD';
  });
  if (o.edit) o.edit(r);
  return Object.assign({ kt_routine: J(r), kt_week: '6', kt_week_monday: monday(o.at), kt_sessions: '[]', kt_runs: '[]', kt_sports: '[]', kt_bw: '[]' }, o.seed || {});
}

// ── The page ─────────────────────────────────────────────────────────────────
async function open(opts = {}) {
  const app = await boot(Object.assign(PAGE ? { html: PAGE } : {}, opts));
  const p = app.page;
  p.setDefaultTimeout(5000);
  app.tab = (t) => p.click('.tab[data-tab="' + t + '"]');
  app.sub = (t) => p.click('.log-subtab:text-is("' + t + '")');
  app.btn = (t) => p.click('#screen button:has-text("' + t + '")');
  app.text = (sel) => p.$eval(sel, (e) => e.innerText.replace(/\s+/g, ' ').trim());
  app.has = async (sel) => !!(await p.$(sel));
  app.val = (id) => p.$eval('#' + id, (e) => e.value);
  app.get = (k) => p.evaluate((k) => { try { return JSON.parse(localStorage.getItem(k)); } catch (e) { return localStorage.getItem(k); } }, k);
  // line 1, line 2 and the paragraph, in the words of the markup (the room draws them in capitals)
  app.hero = () => p.evaluate(() => {
    const h = document.querySelector('#screen .kt-hero-headline'), two = h.querySelector('.kt-line2');
    return [h.textContent.slice(0, h.textContent.length - two.textContent.length), two.textContent, document.querySelector('#screen .kt-hero-body').textContent];
  });
  app.toast = () => p.evaluate(() => { const t = document.getElementById('toast'); return { text: t.textContent, err: t.style.background === 'var(--red)' && t.getAttribute('aria-live') === 'assertive' }; });
  app.wait = (ms) => p.waitForTimeout(ms);
  // the coach card's own load has settled: no redraw of its own lands in the middle of a case
  await p.waitForFunction(() => !coachCardLoading);
  return app;
}
async function using(opts, fn) {
  const app = await open(opts);
  try { await fn(app, app.page); assert(!app.errors.length, 'no page error: ' + app.errors.join(' | ')); } finally { await app.close(); }
}
const eq = (got, want, what) => assert(J(got) === J(want), what + ': ' + J(got) + ', not ' + J(want));

// Apple Health as the iPhone app sees it: window.__hk are its workouts, window.__hkLag how long it takes to answer.
const HEALTH = `
  window.__hk = window.__hk || []; window.__hkLag = 0;
  Capacitor.Plugins.TrovoHealth = {
    isAvailable: () => Promise.resolve({ available: true }), requestAuth: () => Promise.resolve({}),
    fetchRuns: ({ sinceMs }) => new Promise((ok) => setTimeout(() => ok({ runs: window.__hk.filter((r) => new Date(r.startDate).getTime() >= (sinceMs || 0)) }), window.__hkLag)),
  };`;
const HK_ON = { kt_hk_last_sync: String(Date.now() - 86400000), kt_hk_imported: '["old"]', kt_autolog_runs: '0' };
const hkRun = (uuid, minAgo, km) => ({ uuid, type: 'run', startDate: new Date(Date.now() - minAgo * 60000).toISOString(), distanceKm: km, durationSec: km * 330, avgHr: 150 });

// The Messages API for the morning card: held until __card(card) answers.
const CARD_API = `
  window.__asked = 0;
  { const real = window.fetch; window.fetch = (u, o) => {
      if (!/anthropic/.test(String(u && u.url || u))) return real(u, o);
      window.__asked++;
      return new Promise((ok) => { window.__card = (c) => ok(new Response(JSON.stringify({ content: [{ type: 'text', text: JSON.stringify(c) }] }), { status: 200, headers: { 'content-type': 'application/json' } })); });
    }; }`;

// ── 1. A weigh-in is logged once ─────────────────────────────────────────────
serial('1: a saved weigh-in leaves an empty box and today', () => using({ seed: plan('Rest') }, async (app, p) => {
  await app.sub('Body');
  await p.fill('#bwVal', '181.4'); await p.fill('#bwDate', day(-3));
  await app.btn('Log');
  eq((await app.get('kt_bw')).map((b) => [b.date, b.weight]), [[day(-3), 181.4]], 'the weigh-in');
  eq([await app.val('bwVal'), await app.val('bwDate')], ['', day(0)], 'the form after it');
  await app.btn('Log');
  eq((await app.get('kt_bw')).length, 1, 'a second tap logs nothing');
}));
serial('1: saved measurements leave empty fields and today', () => using({ seed: plan('Rest') }, async (app, p) => {
  await app.sub('Body');
  await p.fill('#msWaist', '32.5'); await p.fill('#msArms', '14'); await p.fill('#msDate', day(-2));
  await app.btn('Save Measurements');
  eq(await app.get('kt_measurements'), [{ date: day(-2), waist: 32.5, arms: 14 }], 'the measurements');
  eq([await app.val('msWaist'), await app.val('msArms'), await app.val('msDate')], ['', '', day(0)], 'the form after them');
}));
serial('1: a refused weigh-in, and one the storage would not take, keep what was typed', () => using({ seed: plan('Rest') }, async (app, p) => {
  await app.sub('Body');
  await p.fill('#bwVal', '181.4'); await p.fill('#bwDate', day(1));
  await p.fill('#msWaist', '33'); await p.fill('#msDate', day(1));
  await app.btn('Log'); await app.btn('Save Measurements');
  await app.btn('Set');   // a redraw after the refusals
  eq([await app.val('bwVal'), await app.val('bwDate'), await app.val('msWaist'), await app.val('msDate')], ['181.4', day(1), '33', day(1)], 'refused: as typed');
  await p.fill('#bwDate', day(-1));
  await p.evaluate(() => { const real = Storage.prototype.setItem; window.__full = true;
    Storage.prototype.setItem = function (k, v) { if (window.__full && k === 'kt_bw') throw new DOMException('full', 'QuotaExceededError'); return real.call(this, k, v); }; });
  await app.btn('Log');
  eq([await app.val('bwVal'), await app.val('bwDate')], ['181.4', day(-1)], 'storage full: as typed');
  await p.evaluate(() => { window.__full = false; });
  await app.btn('Log');
  eq([(await app.get('kt_bw')).length, await app.val('bwVal'), await app.val('msWaist')], [1, '', '33'], 'then saved: its own form is fresh, the other keeps its words');
}));

// ── 2. An open form survives every redraw ────────────────────────────────────
serial('2: Body: the chosen dates and the typed numbers stay through Set, and the goal is the one saved', () => using({ seed: plan('Rest', { seed: { kt_unit_w: 'kg' } }) }, async (app, p) => {
  await app.sub('Body');
  await p.fill('#bwVal', '80.2'); await p.fill('#bwDate', day(-4)); await p.fill('#msChest', '41'); await p.fill('#msDate', day(-5));
  await p.fill('#bwGoalInput', '78.34'); await app.btn('Set');
  eq([await app.val('bwVal'), await app.val('bwDate'), await app.val('msChest'), await app.val('msDate')], ['80.2', day(-4), '41', day(-5)], 'after Set');
  eq(await app.val('bwGoalInput'), '78.3', 'the goal box shows what was saved');
  await app.btn('Log');
  eq((await app.get('kt_bw'))[0].date, day(-4), 'the weigh-in lands on the chosen day');
  await p.fill('#bwGoalInput', ''); await p.fill('#bwVal', '80'); await app.btn('Log');
  eq(await app.val('bwGoalInput'), '', 'a goal emptied and not yet set stays emptied');
}));
serial('2: a pinned activity: date, menus and fields stay through + Add movement; saved, it starts fresh', () => using({ seed: plan('Rest', { seed: { kt_log_tabs: '["CrossFit"]' } }) }, async (app, p) => {
  await app.sub('CF');
  await p.fill('#spDate', day(-2)); await p.fill('#spDuration', '25'); await p.selectOption('#sp_format', 'AMRAP'); await p.selectOption('#sp_level', 'Scaled'); await p.fill('#spNotes', 'hot');
  await app.btn('+ Add movement'); await p.click('#cfPickerList button >> nth=0');
  const form = async () => [await app.val('spDate'), await app.val('spDuration'), await app.val('sp_format'), await app.val('sp_level'), await app.val('spNotes')];
  eq(await form(), [day(-2), '25', 'AMRAP', 'Scaled', 'hot'], 'after a movement');
  await app.btn('Log CrossFit');
  const rec = (await app.get('kt_sports'))[0];
  eq([rec.date, rec.duration, rec.data.format, rec.data.level, rec.data.movements.length], [day(-2), 25, 'AMRAP', 'Scaled', 1], 'the log');
  eq(await form(), [day(0), '', '', '', ''], 'the form after it');
  await app.btn('Log CrossFit');
  eq((await app.get('kt_sports')).length, 1, 'a second tap logs nothing');
}));
serial('2: a pinned activity: a Health check that lands mid-form changes nothing in it; a menu whose choice is gone falls back', () => using({ native: true, init: HEALTH, seed: plan('Rest', { seed: Object.assign({ kt_log_tabs: '["Cycling"]' }, HK_ON) }) }, async (app, p) => {
  await p.evaluate((r) => { window.__hk = [r]; window.__hkLag = 1200; }, hkRun('r1', 90, 5));
  await app.sub('Bike');
  await p.fill('#spDate', day(-1)); await p.selectOption('#sp_bikeType', 'Gravel');
  await p.waitForSelector('#screen .kt-hk-card');
  eq([await app.val('spDate'), await app.val('sp_bikeType')], [day(-1), 'Gravel'], 'after the Health card came');
  // the owner takes Gravel out of the menu
  await p.evaluate(() => { const f = getSportFields('Cycling'); f.find((x) => x.id === 'bikeType').opts = ['Road', 'Indoor']; lsSet('kt_sport_fields', { Cycling: f }); render(); });
  eq([await app.val('sp_bikeType'), await app.val('spDate')], ['', day(-1)], 'the menu without that choice');
}));
serial('2: +: a chosen date and menu stay through a redraw; saved, it starts fresh', () => using({ native: true, init: HEALTH, seed: plan('Rest', { seed: Object.assign({ kt_log_tabs: '["run"]' }, HK_ON) }) }, async (app, p) => {
  await p.evaluate((r) => { window.__hk = [r]; window.__hkLag = 1500; }, hkRun('r1', 90, 5));
  await app.sub('+'); await app.btn('All activities'); await p.click('#sportCatalogOverlay button:has-text("Cycling")');
  await p.fill('.kt-sport-date', day(-1)); await p.fill('.kt-sport-dur-input', '45'); await p.selectOption('#screen select.kt-sport-well-input', 'Indoor');
  await p.waitForSelector('#screen .kt-hk-card');
  eq([await p.inputValue('.kt-sport-date'), await p.inputValue('.kt-sport-dur-input'), await p.inputValue('#screen select.kt-sport-well-input')], [day(-1), '45', 'Indoor'], 'after the Health card came');
  await app.btn('Save Cycling');
  eq((await app.get('kt_sports')).map((x) => [x.date, x.duration, x.data.bikeType]), [[day(-1), 45, 'Indoor']], 'the log');
  await app.btn('All activities'); await p.click('#sportCatalogOverlay button:has-text("Cycling")');
  eq([await p.inputValue('.kt-sport-date'), await p.inputValue('.kt-sport-dur-input')], [day(0), ''], 'the next one');
}));
serial('2: Run: the form and a goal being typed stay through a redraw', () => using({ native: true, init: HEALTH, seed: plan('Rest', { seed: HK_ON }) }, async (app, p) => {
  await app.sub('Run'); await app.btn('Log a run');
  await p.fill('#kt-rlog-dist', '6'); await p.fill('#kt-rlog-time', '31:00'); await p.fill('#kt-rlog-date', day(-3)); await p.click('.kt-rlog-pill:text-is("Tempo")'); await p.click('.kt-rlog-face >> nth=3');
  await p.click('.kt-goal-line'); await p.fill('#kt-run-goal-input', '5:3');
  await p.evaluate(() => { render(); });   // what a Health check, the watch and the coach do when they land
  await p.waitForTimeout(50);
  eq([await app.has('#kt-run-goal-input') && await app.val('kt-run-goal-input'), await p.evaluate(() => document.activeElement.id)], ['5:3', 'kt-run-goal-input'], 'the goal half typed');
  await p.fill('#kt-run-goal-input', '5:30'); await p.press('#kt-run-goal-input', 'Enter');
  eq(await app.text('.kt-goal-line'), 'GOAL · 5:30 /km', 'the goal');
  eq([await app.val('kt-rlog-dist'), await app.val('kt-rlog-time'), await app.val('kt-rlog-date'), await app.text('.kt-rlog-pill.on')], ['6', '31:00', day(-3), 'Tempo'], 'the run form');
  await app.btn('Save run');
  eq((await app.get('kt_runs')).map((r) => [r.date, r.distance, r.type, r.feel]), [[day(-3), 6, 'tempo', 4]], 'the run');
}));
// Midnight with the page left open: the dates nobody touched are the new day's, the chosen ones stay.
const LATE = (() => { const d = new Date(); d.setHours(23, 58, 0, 0); return d; })();
const over = async (app, p) => { await p.clock.runFor(4 * 60000); assert(await p.evaluate(() => todayISO()) === day(1), 'the day rolled over'); };
serial('2: after midnight Body and a pinned activity: untouched dates are the new day, chosen ones stay', () => using({ clock: { time: LATE }, seed: plan('Rest', { seed: { kt_log_tabs: '["body","Cycling"]' } }) }, async (app, p) => {
  await app.sub('Body');
  await p.fill('#bwVal', '180'); await p.fill('#msWaist', '33'); await p.fill('#msDate', day(-1));
  await over(app, p);
  eq([await app.val('bwVal'), await app.val('bwDate'), await app.val('msWaist'), await app.val('msDate')], ['180', day(1), '33', day(-1)], 'Body');
  await app.sub('Bike');
  eq(await app.val('spDate'), day(1), 'the activity form');
}));
serial('2: after midnight the run form and +: an untouched date is the new day, a chosen one stays', () => using({ clock: { time: LATE }, seed: plan('Rest', { seed: { kt_log_tabs: '["run"]' } }) }, async (app, p) => {
  await app.sub('Run'); await app.btn('Log a run'); await p.fill('#kt-rlog-dist', '6'); await p.fill('#kt-rlog-time', '31:00');
  await over(app, p);
  eq([await app.val('kt-rlog-dist'), await app.val('kt-rlog-date')], ['6', day(1)], 'the run form');
  await app.btn('Save run');
  eq((await app.get('kt_runs'))[0].date, day(1), 'the run is the new day\u2019s');
}));
serial('2: after midnight +: an untouched date is the new day', () => using({ clock: { time: LATE }, seed: plan('Rest', { seed: { kt_log_tabs: '["run"]' } }) }, async (app, p) => {
  await app.sub('+'); await app.btn('Yoga'); await p.fill('.kt-sport-dur-input', '30');
  await over(app, p);
  eq([await p.inputValue('.kt-sport-dur-input'), await p.inputValue('.kt-sport-date')], ['30', day(1)], 'the + form');
  await app.btn('Save Yoga');
  eq((await app.get('kt_sports'))[0].date, day(1), 'the log is the new day\u2019s');
}));
serial('2: after midnight a chosen date on the run form and + stays', () => using({ clock: { time: LATE }, seed: plan('Rest', { seed: { kt_log_tabs: '["run"]' } }) }, async (app, p) => {
  await app.sub('Run'); await app.btn('Log a run'); await p.fill('#kt-rlog-date', day(-2));
  await app.tab('settings'); await app.tab('log');
  eq(await app.val('kt-rlog-date'), day(-2), 'the run form after another tab');
  await app.sub('+'); await app.btn('Yoga'); await p.fill('.kt-sport-date', day(-1));
  await over(app, p);
  eq(await p.inputValue('.kt-sport-date'), day(-1), 'the + form');
}));
serial('2: + keeps a chosen date while the activity is picked again, and drops it once the tab was left', () => using({ seed: plan('Rest', { seed: { kt_log_tabs: '["run"]' } }) }, async (app, p) => {
  await app.sub('+'); await app.btn('Yoga'); await p.fill('.kt-sport-date', day(-1));
  await app.btn('All \u203a'); await p.click('#sportCatalogOverlay button:has-text("Golf")');
  eq(await p.inputValue('.kt-sport-date'), day(-1), 'another activity');
  await app.sub('Workout'); await app.sub('+'); await app.btn('Yoga');
  eq(await p.inputValue('.kt-sport-date'), day(0), 'a new visit');
}));
serial('2: a form painted before midnight and saved before the page rolls over files the day it shows', () => using({ clock: { time: LATE }, seed: plan('Rest', { seed: { kt_log_tabs: '["run"]' } }) }, async (app, p) => {
  await app.sub('+'); await app.btn('Yoga'); await p.fill('.kt-sport-dur-input', '30');
  await p.evaluate(() => { _dayTick = function () {}; window.__shown = document.querySelector('.kt-sport-date').value; });
  await p.clock.setSystemTime(new Date(LATE.getTime() + 121000));
  const shown = await p.inputValue('.kt-sport-date');
  await app.btn('Save Yoga');
  eq((await app.get('kt_sports'))[0].date, shown, 'the + form');
  await app.sub('Run'); await p.clock.setSystemTime(LATE); await app.btn('Log a run'); await p.fill('#kt-rlog-dist', '6'); await p.fill('#kt-rlog-time', '31:00');
  await p.clock.setSystemTime(new Date(LATE.getTime() + 121000));
  const shownRun = await app.val('kt-rlog-date');
  await app.btn('Save run');
  eq([shownRun, (await app.get('kt_runs'))[0].date], [day(0), day(0)], 'the run form');
}));

// ── 3. A finished workout taken away again ───────────────────────────────────
async function trainToday(app, p) {
  await p.click('#screen .kt-cta'); await p.click('button:text-is("Begin workout")');
  await p.click('#runner-root .kt-r-card:not(.peek1):not(.peek2)'); await p.click('.kt-eng-logall'); await p.click('.kt-close-sheet-btn:text-is("Log all")');
  await p.click('.kt-done-btn'); await p.click('#completeSheetOverlay button:text-is("Done")');
}
serial('3: today\u2019s workout deleted: START again, and again done when it is put back', () => using({ seed: plan('Push') }, async (app, p) => {
  await trainToday(app, p);
  eq((await app.hero()).slice(0, 2), ['Push day,', 'done.'], 'after the workout');
  await app.tab('progress'); await p.click('.cal-day.today'); await p.click('#calDayOverlay .kt-cd-btn.danger');
  await app.tab('log');
  eq((await app.hero()).slice(0, 2), ['Today is', 'push day.'], 'after the delete');
  eq([await app.text('#screen .kt-cta-label'), await app.has('.kt-session-done'), await app.has('.kt-adhoc-row')], ['START', false, true], 'START and the other days');
  await p.click('#toast .kt-toast-undo');
  eq((await app.hero()).slice(0, 2), ['Push day,', 'done.'], 'after Undo');
  eq(await app.has('.kt-session-done'), true, 'the done card');
}));
serial('3: today\u2019s workout moved to another day: START again', () => using({ seed: plan('Push') }, async (app, p) => {
  await trainToday(app, p);
  await app.tab('progress'); await p.click('.cal-day.today'); await p.fill('#calDayOverlay input[type=date]', day(-1)); await p.press('#calDayOverlay input[type=date]', 'Enter');
  await p.waitForFunction((d) => JSON.parse(localStorage.getItem('kt_sessions'))[0].date === d, day(-1));
  await p.click('#calDayOverlay .kt-sheet-x'); await app.tab('log');
  eq([(await app.hero())[1], await app.text('#screen .kt-cta-label')], ['push day.', 'START'], 'after the move');
}));

// ── 4. A run or activity day already logged ──────────────────────────────────
const RUN5 = { km: 5, type: 'easy' };
serial('4: a run day: the run logged on it makes it done, on Workout and on Run', () => using({ seed: plan('Run', { run: RUN5 }) }, async (app, p) => {
  eq((await app.hero()).slice(0, 2), ['5 km run', 'today.'], 'before');
  eq(await app.text('#screen .kt-cta-title'), 'Run tab', 'the button');
  const pills = await app.text('.kt-adhoc-row');
  await p.click('#screen .kt-cta');
  await app.btn('Start run'); await p.fill('#kt-rlog-dist', '5.2'); await p.fill('#kt-rlog-time', '29:40'); await app.btn('Save run');
  eq((await app.hero()).slice(0, 2), ['5 km', 'done.'], 'Log > Run');
  await app.sub('Workout');
  eq(await app.hero(), ['5 km run,', 'done.', '5.2 km in 29:40. Nothing left to do today but recover.'], 'Log > Workout');
  eq([await app.has('#screen .kt-cta'), await app.text('.kt-adhoc-row')], [false, pills], 'no button, the pills stay');
  // the run taken away again
  await app.sub('Run'); await p.click('#rc-edit'); await p.click('#runEditOverlay button:has-text("Delete run")');
  eq((await app.hero()).slice(0, 2), ['5 km', 'today.'], 'deleted: Log > Run');
  await app.sub('Workout');
  eq([(await app.hero())[1], await app.text('#screen .kt-cta-title')], ['today.', 'Run tab'], 'deleted: Log > Workout');
}));
serial('4: a run day: no planned distance, a run with no time; yesterday\u2019s run does not count', async () => {
  const rec = (d, o) => J([Object.assign({ id: 1700000000001, date: d, distance: 5.2, time: '', type: 'easy' }, o)]);
  await using({ seed: plan('Run', { seed: { kt_runs: rec(day(0)) } }) }, async (app) => {
    eq(await app.hero(), ['Run day,', 'done.', '5.2 km logged. Nothing left to do today but recover.'], 'no distance, no time');
    await app.sub('Run');
    eq((await app.hero()).slice(0, 2), ['Easy run', 'done.'], 'on Run');
  });
  await using({ seed: plan('Run', { run: RUN5, seed: { kt_runs: rec(day(-1)), kt_unit_d: 'mi' } }) }, async (app) => {
    eq((await app.hero()).slice(0, 2), ['3.11 mi run', 'today.'], 'yesterday\u2019s run');
  });
  await using({ seed: plan('Push', { seed: { kt_runs: rec(day(0)) } }) }, async (app) => {
    eq([(await app.hero())[1], await app.text('#screen .kt-cta-label')], ['push day.', 'START'], 'a run on a lift day leaves the lift to do');
  });
  const lift = J([{ id: 1700000000002, date: day(0), type: 'Push', week: 6, exercises: [{ name: 'Bench Press', sets: 3, reps: [5, 5, 5], weight: 185 }] }]);
  const noted = (r) => { r.weeks[5].wkNote = 'Build the base.'; };
  await using({ seed: plan('Run', { run: RUN5, edit: noted, seed: { kt_runs: rec(day(0), { time: '1:02:30', distance: 12 }), kt_sessions: lift } }) }, async (app) => {
    eq([await app.hero(), await app.has('.kt-session-done'), await app.has('.kt-adhoc-row')], [['5 km run,', 'done.', '12 km in 1:02:30. Nothing left to do today but recover.'], true, false], 'a lift and the run both logged');
  });
  await using({ seed: plan('Run', { run: RUN5, edit: noted, seed: { kt_runs: rec(day(0), { time: '29:40' }) } }) }, async (app) => {
    eq((await app.hero())[2], '5.2 km in 29:40. Nothing left to do today but recover.', 'the week\u2019s note does not follow a day that is done');
  });
});
serial('4: an activity day: that activity logged on it makes it done, another one does not', () => using({ seed: plan('Cycling', { seed: { kt_sports: J([{ id: 1700000000001, date: day(0), type: 'Yoga', duration: 20, data: {}, notes: '' }]) } }) }, async (app, p) => {
  eq([(await app.hero()).slice(0, 2), await app.text('#screen .kt-cta-title')], [['Cycling', 'today.'], 'Bike tab'], 'yoga is not the ride');
  await p.click('#screen .kt-cta'); await p.fill('#spDuration', '60'); await app.btn('Log Cycling'); await app.sub('Workout');
  eq(await app.hero(), ['Cycling,', 'done.', '60 min logged. Nothing left to do today but recover.'], 'after the ride');
  eq([await app.has('#screen .kt-cta'), await app.has('.kt-adhoc-row')], [false, true], 'no button, the pills stay');
  await app.sub('Bike'); await p.click('#screen button[onclick="deleteSportLog(' + (await app.get('kt_sports'))[0].id + ')"]');
  await app.sub('Workout'); eq((await app.hero()).slice(0, 2), ['Cycling', 'today.'], 'the ride deleted');
  await app.sub('Bike'); await p.fill('#spNotes', 'forgot the clock'); await app.btn('Log Cycling'); await app.sub('Workout');
  eq((await app.hero())[2], 'Logged. Nothing left to do today but recover.', 'no duration');
}));

