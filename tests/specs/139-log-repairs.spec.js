// 139: repairs on the Log tab. Each case is a flow the owner can make, by taps and typing, that went wrong on the page
// before it (web 20261222-2):
// - 1: a weigh-in or measurements that were saved leave an empty box and today's date (a second tap logged them twice);
//   a refused log, or one the storage would not take, keeps what was typed.
// - 2: what the owner changed in an open form of Log survives every redraw (a date, a menu, a field emptied), on Body, a
//   pinned activity, + and the run form; what they did not touch follows the page (a date nobody touched is the new day
//   after midnight); a form that was saved starts fresh.
// - 3: today's finished workout deleted or moved gives START back without a relaunch.
// - 4: a run or activity day already logged says done, on Log > Workout and on Log > Run, and so does the keyless card.
// - 5: a planned run is called what it is: tempo, intervals, long, any other type; easy only when it is. The run form
//   opens on that type.
// - 6: a refusal wears the error look.
// - 7, 8: the deload badge on Run speaks of no loads; one function says the week on every sub-tab.
// - 9: an activity day names the tab its button leads to.
// - 10: a deleted activity takes its strip along; undoing one refreshes the coach card as undoing a run does.
// - 11: the coach's note is drawn on Run too when it arrives; a number half typed then goes on where it was.
// - 12: ✕ on the Apple Health card puts away that workout, not the next ones.
// - 13: the review of a backdated run names its day.
// - 14: the body goal's toast says the number that was saved.
// - 15: an error names a day by its own name.
// - 16: every ✕ has a name.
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
  // the coach card's own load has settled: no redraw of its own lands in the middle of a case (settle: false: the case answers it itself)
  if (opts.settle !== false) await p.waitForFunction(() => !coachCardLoading);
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
// The form puts the focus into the distance a moment after it opens (80 ms, later on a busy phone).
serial('2: Run: the opening form never takes the focus out of a field of its own they have already gone to', () => using({ seed: plan('Rest') }, async (app, p) => {
  await app.sub('Run');
  await p.evaluate(() => { openRunLog(); document.getElementById('kt-rlog-time').focus(); });
  await p.waitForTimeout(250); await p.keyboard.type('31:00');
  eq([await app.val('kt-rlog-dist'), await app.val('kt-rlog-time'), await p.evaluate(() => document.activeElement.id)], ['', '31:00', 'kt-rlog-time'], 'what was typed for the time');
  await p.evaluate(() => { discardRunLog(); openRunLog(); });
  await p.waitForFunction(() => document.activeElement.id === 'kt-rlog-dist', null, { timeout: 5000 });   // left alone, it opens on the distance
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
serial('4: the keyless card gives no advice for a run or activity already done, and has it back once the log is gone', async () => {
  const card = (app) => app.page.$eval('.kt-coach-msg', (e) => e.textContent), buttons = (app) => app.page.$$eval('.kt-coach-actions .kt-coach-btn', (b) => b.map((x) => x.textContent));
  const done = (who) => who + ' is done for today. Eat well and get some sleep \u2014 recovery is part of the work.';
  await using({ seed: plan('Run', { run: { km: 6, type: 'Tempo run', hr: 145 } }) }, async (app, p) => {
    await app.sub('Run');
    const before = [await card(app), await buttons(app)];
    eq(before, ['Tempo run today, 6 km. Warm up first, then settle into a pace you can hold.', ['Got it', 'See pace']], 'still to do');
    await app.btn('Start run'); await p.fill('#kt-rlog-dist', '6'); await p.fill('#kt-rlog-time', '30:00'); await app.btn('Save run');
    eq([await card(app), await buttons(app)], [done('Your run'), ['Got it']], 'logged: Log > Run');
    await app.sub('Workout'); eq([await card(app), await buttons(app)], [done('Your run'), ['Got it']], 'logged: Log > Workout');
    await app.sub('Run'); await p.click('#rc-edit'); await p.click('#runEditOverlay button:has-text("Delete run")');
    eq([await card(app), await buttons(app)], before, 'deleted');
  });
  await using({ seed: plan('Cycling', { seed: { kt_sports: J([{ id: 1700000000001, date: day(0), type: 'Cycling', duration: 60, data: {}, notes: '' }]) } }) }, async (app) => {
    eq([await card(app), await buttons(app)], [done('Cycling'), ['Got it']], 'an activity');
  });
  // with a key too: the coach's note was written for the run still to do; it is back once the run's log is gone, and nothing is asked for meanwhile
  await using({ init: CARD_API, seed: plan('Run', { run: RUN5, seed: { kt_apikey: 'sk-ant-test' } }), settle: false }, async (app, p) => {
    await p.waitForFunction(() => window.__asked === 1);
    await p.evaluate(() => window.__card({ message: 'From the coach.', actions: [{ label: 'Got it', primary: true }] })); await p.waitForFunction(() => !coachCardLoading);
    await app.sub('Run'); await app.btn('Start run'); await p.fill('#kt-rlog-dist', '5'); await p.fill('#kt-rlog-time', '30:00'); await app.btn('Save run');
    eq([(await app.hero())[1], await card(app)], ['done.', done('Your run')], 'the coach\u2019s note: the run logged');
    await p.click('#rc-edit'); await p.click('#runEditOverlay button:has-text("Delete run")');
    eq([(await app.hero())[1], await card(app), await p.evaluate(() => window.__asked)], ['today.', 'From the coach.', 1], 'the coach\u2019s note: the run deleted');
  });
});

// Opened with the log already there, the card kept "done for today" after the log was gone, under a headline asking for the run.
const noteOf = (app) => app.page.$eval('.kt-coach-msg', (e) => e.textContent);
const EASY = 'Easy aerobic only today. Cap HR at 145 bpm \u2014 if your nose can\'t breathe through it, slow down.', DONE = (who) => who + ' is done for today. Eat well and get some sleep \u2014 recovery is part of the work.';
const RAN = { id: 1700000000001, date: day(0), distance: 5, time: '29:40', type: 'easy' };
for (const [how, seed] of [['no key', {}], ['a key, offline', { kt_apikey: 'sk-ant-test' }]]) serial('4: opened with the run already logged, then the run deleted: the card gives the day\u2019s advice again (' + how + ')', () => using({ seed: plan('Run', { run: { km: 5, type: 'easy', hr: 145 }, seed: Object.assign({ kt_runs: J([RAN]) }, seed) }) }, async (app, p) => {
  eq([(await app.hero())[1], await noteOf(app)], ['done.', DONE('Your run')], 'opened');
  await app.tab('progress'); await p.click('.cal-day.today'); await p.click('#calDayOverlay .kt-cd-btn.danger'); await app.tab('log');
  eq([(await app.hero())[1], await noteOf(app)], ['today.', EASY], 'deleted: Workout');
  await app.sub('Run'); eq(await noteOf(app), EASY, 'deleted: Run');
  await p.click('#toast .kt-toast-undo'); eq([(await app.hero())[1], await noteOf(app)], ['done.', DONE('Your run')], 'put back');
}));
serial('4: opened with the activity already logged, then moved to yesterday: the day\u2019s advice', () => using({ seed: plan('Cycling', { seed: { kt_sports: J([{ id: 1700000000001, date: day(0), type: 'Cycling', duration: 45, data: {}, notes: '' }]) } }) }, async (app, p) => {
  eq(await noteOf(app), DONE('Cycling'), 'opened');
  await app.tab('progress'); await p.click('.cal-day.today'); await p.fill('#calDayOverlay input[type=date]', day(-1)); await p.press('#calDayOverlay input[type=date]', 'Enter');
  await p.waitForFunction((d) => JSON.parse(localStorage.getItem('kt_sports'))[0].date === d, day(-1));
  await p.click('#calDayOverlay .kt-sheet-x'); await app.tab('log');
  const now = [(await app.hero())[1], await noteOf(app)];
  assert(now[0] === 'today.' && !/done for today/.test(now[1]), 'moved: ' + J(now));
}));
serial('4: left open past midnight, the next day\u2019s same run has its own advice', () => using({ clock: { time: LATE }, seed: plan('Run', { edit: (r) => { r.weekPlan = Array(7).fill('Run'); r.weeks.forEach((w) => { DOW.forEach((d) => { w.runs[d] = { km: 5, type: 'easy', hr: 145 }; }); }); }, seed: { kt_runs: J([RAN]) } }) }, async (app, p) => {
  eq(await noteOf(app), DONE('Your run'), 'opened');
  await over(app, p);
  eq([(await app.hero())[1], await noteOf(app)], ['today.', EASY], 'the new day');
}));

// ── 5. A planned run is called what it is ────────────────────────────────────
serial('5: Run and the keyless card say the planned type', async () => {
  const rows = [
    // type, km, the headline, Run's line, the card
    ['easy', 6, ['6 km', 'today.'], 'HR cap 145 bpm. Easy aerobic, nothing brave.', 'Easy aerobic only today. Cap HR at 145 bpm \u2014 if your nose can\'t breathe through it, slow down.'],
    [undefined, 6, ['6 km', 'today.'], 'HR cap 145 bpm. Easy aerobic, nothing brave.', 'Easy aerobic only today. Cap HR at 145 bpm \u2014 if your nose can\'t breathe through it, slow down.'],
    ['tempo', 6, ['6 km', 'today.'], 'HR cap 145 bpm. Tempo run today, 6 km.', 'Tempo run today, 6 km. Warm up first, then settle into a pace you can hold.'],
    ['Tempo', 6, ['6 km', 'today.'], 'HR cap 145 bpm. Tempo run today, 6 km.', 'Tempo run today, 6 km. Warm up first, then settle into a pace you can hold.'],
    ['intervals', 6, ['6 km', 'today.'], 'HR cap 145 bpm. Intervals today, 6 km in all.', 'Intervals today, 6 km in all. Warm up first, and jog between the fast parts.'],
    ['long', 12, ['12 km', 'today.'], 'HR cap 145 bpm. Long run today, 12 km.', 'Long run today, 12 km. Keep it easy enough to talk.'],
    ['race effort', 5, ['5 km', 'today.'], 'HR cap 145 bpm. Race effort today, 5 km.', 'Race effort today, 5 km.'],
    ['Z2', 6, ['6 km', 'today.'], 'HR cap 145 bpm. Zone-2 today, 6 km.', 'Zone-2 today, 6 km.'],
    ['hill <b>repeats</b>', 6, ['6 km', 'today.'], 'HR cap 145 bpm. Hill <b>repeats</b> today, 6 km.', 'Hill <b>repeats</b> today, 6 km.'],
    ['tempo', 0, ['Tempo', 'run today.'], 'HR cap 145 bpm. Tempo run today. Distance up to you.', 'Tempo run today. Warm up first, then settle into a pace you can hold.'],
    ['intervals', 0, ['Intervals', 'today.'], 'HR cap 145 bpm. Intervals today. Distance up to you.', 'Intervals today. Warm up first, and jog between the fast parts.'],
    ['easy', 0, ['Easy', 'run today.'], 'HR cap 145 bpm. Distance up to you.', 'Easy aerobic only today. Cap HR at 145 bpm \u2014 if your nose can\'t breathe through it, slow down.'],
  ];
  const bad = [];
  for (const [type, km, head, line, card] of rows) {
    await using({ seed: plan('Run', { run: { km, type, hr: 145 } }) }, async (app) => {
      await app.sub('Run');
      const h = await app.hero(), got = [h.slice(0, 2), h[2], await app.page.$eval('.kt-coach-msg', (e) => e.textContent)];
      if (J(got) !== J([head, line, card])) bad.push(type + ' ' + km + ': ' + J(got));
      await app.sub('Workout');
      const c2 = await app.page.$eval('.kt-coach-msg', (e) => e.textContent);
      if (c2 !== card) bad.push(type + ' ' + km + ' on Workout: ' + c2);
    });
  }
  assert(!bad.length, bad.join('\n        '));
});
serial('5: the run form opens on the planned type, and a run saved without touching it is that type', async () => {
  const bad = [];
  for (const [type, pill] of [['tempo', 'tempo'], ['Tempo run', 'tempo'], ['Long run', 'long'], ['Interval', 'intervals'], ['easy', 'easy'], [undefined, 'easy'], ['race effort', 'easy'], ['hill repeats', 'easy']]) {
    await using({ seed: plan('Run', { run: { km: 6, type } }) }, async (app, p) => {
      await app.sub('Run'); await app.btn('Start run');
      const on = await p.$$eval('.kt-rlog-pill.on', (b) => b.map((x) => x.textContent.toLowerCase()));
      await p.fill('#kt-rlog-dist', '6'); await p.fill('#kt-rlog-time', '30:00'); await app.btn('Save run');
      const got = [on, (await app.get('kt_runs')).map((r) => r.type)];
      if (J(got) !== J([[pill], [pill]])) bad.push(type + ': ' + J(got));
    });
  }
  assert(!bad.length, bad.join('\n        '));
  // a rest day has no planned type
  await using({ seed: plan('Rest') }, async (app, p) => { await app.sub('Run'); await app.btn('Log a run'); eq(await p.$$eval('.kt-rlog-pill.on', (b) => b.map((x) => x.textContent)), ['Easy'], 'a run nobody planned'); });
});
serial('5: miles, a deload week, the next run and the coach\u2019s note', async () => {
  await using({ seed: plan('Run', { run: { km: 10, type: 'tempo', note: 'Even splits.' }, seed: { kt_unit_d: 'mi' } }) }, async (app) => {
    await app.sub('Run');
    eq([(await app.hero())[2], await app.page.$eval('.kt-coach-msg', (e) => e.textContent)], ['Tempo run today, 6.21 mi. Even splits.', 'Tempo run today, 6.21 mi. Warm up first, then settle into a pace you can hold.'], 'miles and the note');
  });
  await using({ seed: plan('Run', { run: { km: 6, type: 'tempo' }, deload: true }) }, async (app) => {
    await app.sub('Run'); eq((await app.hero())[2], 'Tempo run today, 6 km. Deload week, no heroics.', 'a tempo run in a deload week');
  });
  await using({ seed: plan('Run', { run: { km: 6, type: 'easy' }, deload: true }) }, async (app) => {
    await app.sub('Run'); eq((await app.hero())[2], 'Easy aerobic \u2014 deload week, no heroics.', 'an easy run in a deload week');
  });
  const tomorrow = (dowOf() + 1) % 7;
  await using({ seed: plan('Rest', { edit: (r) => { r.weekPlan[tomorrow] = 'Run'; r.weeks.forEach((w) => { w.runs[DOW[tomorrow]] = { type: 'intervals' }; }); } }) }, async (app) => {
    await app.sub('Run'); eq((await app.hero())[0], 'Intervals', 'the next run with no distance');
  });
  await using({ seed: plan('Run', { run: { km: 6, type: 'race effort' } }) }, async (app) => {
    await app.sub('Run'); eq(await app.text('.kt-run-row .kt-marquee-name'), 'Race effort', 'the week\u2019s list under it');
  });
});

// ── 6. A refusal looks like one ──────────────────────────────────────────────
serial('6: every refusal of Log wears the error look', () => using({ seed: plan('Rest', { seed: { kt_log_tabs: '["run","body","Cycling"]' } }) }, async (app, p) => {
  const bad = [];
  const said = async (want) => { const t = await app.toast(); if (t.text !== want || !t.err) bad.push(want + ': ' + J(t)); };
  await app.sub('Body');
  await app.btn('Log'); await said('Enter a weight');
  await app.btn('Save Measurements'); await said('Enter at least one measurement');
  await app.sub('Run'); await app.btn('Log a run'); await app.btn('Save run'); await said('Enter distance and time');
  await app.sub('+'); await app.btn('Yoga'); await app.btn('Save Yoga'); await said('Enter a duration');
  await app.btn('EDIT FIELDS'); await p.click('#sportFieldsOverlay button:has-text("Add field")'); await said('Name the field first');
  await p.click('#sportFieldsOverlay button:text-is("Choice")'); await p.fill('#sfLabel', 'Style'); await p.click('#sportFieldsOverlay button:has-text("Add field")'); await said('Add at least one option');
  await p.click('#sportFieldsOverlay .kt-sheet-x');
  await app.btn('All \u203a'); await p.click('#sportCatalogOverlay button:has-text("CUSTOMIZE TABS")'); await p.click('#logTabsOverlay button:has-text("Swim")'); await said('Up to 3 tabs \u2014 remove one first');
  assert(!bad.length, bad.join('\n        '));
}));
// 500 km, ten kilometres in ten minutes and a heart rate of 300 were saved here, while the run editor and the iPhone's own form refuse them.
serial('6: the run form refuses what the run editor refuses, and keeps what was typed', () => using({ seed: plan('Rest', { seed: { kt_log_tabs: '["run","body","Cycling"]' } }) }, async (app, p) => {
  await app.sub('Run'); await app.btn('Log a run');
  const FAST = 'Nobody runs that fast. Check the distance and the time.', HR = 'A heart rate is between 30 and 240. Leave it empty if you have none.';
  for (const [km, time, hr, want] of [['500', '23:00:00', '', 'That is over 400 km. Check the distance.'], ['10', '10:00', '', FAST], ['105', '55:00', '', FAST], ['10', '55:00', '300', HR], ['10', '55:00', '12', HR]]) {
    await p.fill('#kt-rlog-dist', km); await p.fill('#kt-rlog-time', time); await p.fill('#kt-rlog-hr', hr); await app.btn('Save run');
    eq([await app.toast(), await app.get('kt_runs')], [{ text: want, err: true }, []], J([km, time, hr]));
    eq([await app.val('kt-rlog-dist'), await app.val('kt-rlog-time'), await app.val('kt-rlog-hr')], [km, time, hr], 'what was typed');
  }
  await p.fill('#kt-rlog-hr', '150'); await app.btn('Save run');
  eq((await app.get('kt_runs')).map((r) => [r.distance, r.time, r.hr]), [[10, '55:00', 150]], 'and a run that can be is saved');
}));
serial('6: the activity form\u2019s AI box: nothing described, an answer it cannot read, no connection', () => using({ seed: plan('Rest', { seed: { kt_log_tabs: '["Cycling"]' } }) }, async (app, p) => {
  const bad = [];
  const said = async (want) => { const t = await app.toast(); if (t.text !== want || !t.err) bad.push(want + ': ' + J(t)); };
  await p.evaluate(() => { localStorage.setItem('kt_apikey', 'sk-ant-test'); const real = window.fetch; window.__next = null; window.fetch = (u, o) => (/anthropic/.test(String(u)) && window.__next ? window.__next() : real(u, o)); });
  await app.sub('Bike');
  await app.btn('Fill fields with AI'); await said('Describe your session first');
  await p.fill('#spAIDesc', 'an hour on the road');
  await p.evaluate(() => { window.__next = () => Promise.resolve(new Response('{"content":[{"type":"text","text":"sorry"}]}')); });
  await app.btn('Fill fields with AI'); await app.wait(60); await said('Could not parse AI response \u2014 fill manually');
  await p.evaluate(() => { window.__next = () => Promise.reject(new TypeError('offline')); });
  await app.btn('Fill fields with AI'); await app.wait(60); await said('Request failed \u2014 check your connection');
  assert(!bad.length, bad.join('\n        '));
}));
serial('6: a Health connect that fails', () => using({ native: true, init: HEALTH, seed: plan('Rest') }, async (app, p) => {
  await app.sub('Run');
  await p.evaluate(() => { Capacitor.Plugins.TrovoHealth.fetchRuns = () => Promise.reject(new Error('no')); });
  await app.btn('Connect');
  await p.waitForFunction(() => /Health/.test(document.getElementById('toast').textContent));
  eq(await app.toast(), { text: 'Health import failed', err: true }, 'the toast');
}));

// ── 7, 8. The badge and the week ─────────────────────────────────────────────
serial('7: the deload badge on Run says nothing of loads', async () => {
  await using({ seed: plan('Run', { run: RUN5, deload: true }) }, async (app) => { await app.sub('Run'); eq(await app.page.$eval('.kt-hero-deload', (e) => e.textContent), '\u25c6 DELOAD WEEK', 'Run'); });
});
serial('8: the week reads the same on Workout, Run, Body and +', async () => {
  const labels = async (app) => { const out = []; for (const t of ['Workout', 'Run', 'Body', '+']) { await app.sub(t); out.push(await app.page.$eval('#screen .kt-meta-label', (e) => e.textContent)); } return out; };
  const D = DOW[dowOf()].toUpperCase(), seed = plan('Rest', { seed: { kt_log_tabs: '["run","body"]' } });
  const all = (w) => [w, w, w, w];
  await using({ seed }, async (app) => eq(await labels(app), all(D + ' \u00b7 WK 06 / 12'), 'under way'));
  await using({ seed: Object.assign({}, seed, { kt_week: '1', kt_week_monday: day(7 - dowOf()) }) }, async (app) => eq(await labels(app), all(D + ' \u00b7 STARTS MON'), 'before week 1'));
  await using({ seed: Object.assign({}, seed, { kt_routine: 'null', kt_week: '1' }) }, async (app) => eq(await labels(app), all(D + ' \u00b7 ' + new Date().toLocaleDateString('en-US', { month: 'short', day: 'numeric' }).toUpperCase()), 'no programme'));
});

// ── 9. The text names the button's place ─────────────────────────────────────
serial('9: an activity day names the tab its button opens', () => using({ seed: plan('Cycling') }, async (app, p) => {
  eq((await app.hero())[2], 'No lifts scheduled \u2014 log it from the Bike tab.', 'the text');
  eq(await app.text('#screen .kt-cta-title'), 'Bike tab', 'the button');
  await p.click('#screen .kt-cta'); eq(await app.text('.log-subtab.active'), 'Bike', 'where it leads');
}));

// ── 10. A deleted activity ───────────────────────────────────────────────────
const AI_CARD = { message: 'From Haiku.', actions: [{ label: 'Got it', primary: true }] };
const cards = (app) => app.page.evaluate(() => Array.from({ length: localStorage.length }, (_, i) => localStorage.key(i)).filter((k) => k.indexOf('kt_coach_card_') === 0).length);
serial('10: a deleted activity takes its strip along (another one\u2019s stays)', () => using({ seed: plan('Rest', { seed: { kt_log_tabs: '["Cycling"]', kt_sports: J([{ id: 1700000000001, date: day(-1), type: 'Yoga', duration: 20, data: {}, notes: '' }]) } }) }, async (app, p) => {
  await app.sub('Bike'); await p.fill('#spDuration', '45'); await app.btn('Log Cycling');
  eq(await app.has('.kt-sport-confirm'), true, 'the strip');
  await p.click('#screen button[onclick="deleteSportLog(1700000000001)"]');
  eq(await app.has('.kt-sport-confirm'), true, 'another log deleted: the strip stays');
  const id = (await app.get('kt_sports'))[0].id;
  await p.click('#screen button[onclick="deleteSportLog(' + id + ')"]');
  eq([await app.has('.kt-sport-confirm'), (await app.get('kt_sports')).length], [false, 0], 'its own log deleted');
}));
serial('10: undoing an activity drops the morning card written with it, as undoing a run does', () => using({ seed: plan('Rest', { seed: { kt_log_tabs: '["run","Cycling"]' } }) }, async (app, p) => {
  await app.sub('Run'); await app.btn('Log a run'); await p.fill('#kt-rlog-dist', '5'); await p.fill('#kt-rlog-time', '29:00'); await app.btn('Save run');
  await p.evaluate((c) => { lsSet('kt_coach_card_' + todayISO(), c); }, AI_CARD);
  await app.btn('UNDO'); eq(await cards(app), 0, 'a run undone');
  await app.sub('Bike'); await p.fill('#spDuration', '50'); await app.btn('Log Cycling');
  await p.evaluate((c) => { lsSet('kt_coach_card_' + todayISO(), c); }, AI_CARD);
  await app.btn('UNDO');
  eq([(await app.get('kt_sports')).length, await cards(app)], [0, 0], 'undone: the log and the morning card written with it are gone');
}));

// ── 11. The coach's note arrives ─────────────────────────────────────────────
serial('11: the note is drawn on Run when it arrives there, and an open form keeps its words', () => using({ init: CARD_API + '\n window.__hold = 1;', seed: plan('Run', { run: RUN5 }) }, async (app, p) => {
  await p.evaluate(() => { localStorage.setItem('kt_apikey', 'sk-ant-test'); coachCard = null; render(); });
  await p.waitForFunction(() => window.__asked === 1);
  await app.sub('Run'); await app.btn('Start run'); await p.fill('#kt-rlog-dist', '7');
  eq(await p.$eval('.kt-coach-eyebrow', (e) => e.textContent), 'COACH \u00b7 THINKING\u2026', 'while it is asked');
  await p.evaluate((c) => window.__card(c), AI_CARD); await app.wait(80);
  eq([await p.$eval('.kt-coach-msg', (e) => e.textContent), await app.val('kt-rlog-dist'), await p.evaluate(() => document.activeElement.id)], ['From Haiku.', '7', 'kt-rlog-dist'], 'once it is there');
}));
serial('11: a note that comes after the 8 s stand-in is drawn on Run too', () => using({ clock: {}, init: CARD_API, seed: plan('Run', { run: RUN5 }) }, async (app, p) => {
  await p.evaluate(() => { localStorage.setItem('kt_apikey', 'sk-ant-test'); coachCard = null; render(); });
  await app.sub('Run');
  await p.clock.runFor(8100); await app.wait(50);
  assert(/^Easy aerobic only today/.test(await p.$eval('.kt-coach-msg', (e) => e.textContent)), 'the stand-in after 8 s: ' + await app.text('.kt-coach-card'));
  await p.evaluate((c) => window.__card(c), AI_CARD); await app.wait(80);
  eq(await p.$eval('.kt-coach-msg', (e) => e.textContent), 'From Haiku.', 'the note');
}));

// A number field tells nobody where its cursor stands: painted anew, the next digit went in front of what was there
// (WebKit: in its place), and 10.5 km was saved as 0.51. A point typed last is not in the field's value either.
serial('11: a number half typed when the note arrives goes on where it was, and that number is saved', async () => {
  const bad = [];
  for (const [id, x, y, box] of [['dist', '1', '0.5', '10.5'], ['dist', '10.', '5', '10.5'], ['dist', '10', '.5', '10.5'], ['hr', '14', '8', '148'], ['time', '55', ':30', '55:30'], ['dist', '', '10.5', '10.5']]) {
    await using({ init: CARD_API, settle: false, seed: plan('Run', { run: RUN5, seed: { kt_apikey: 'sk-ant-test' } }) }, async (app, p) => {
      await p.waitForFunction(() => window.__asked === 1);
      await app.sub('Run'); await app.btn('Start run'); await app.wait(150);
      await p.click('#kt-rlog-' + id); await p.keyboard.type(x);
      await p.evaluate((c) => window.__card(c), AI_CARD); await p.waitForFunction(() => /From Haiku/.test(document.querySelector('.kt-coach-msg').textContent));
      await p.keyboard.type(y);
      const got = await app.val('kt-rlog-' + id);
      if (id !== 'dist') { await p.click('#kt-rlog-dist'); await p.keyboard.type('5'); }
      if (id !== 'time') { await p.click('#kt-rlog-time'); await p.keyboard.type('55:00'); }
      await app.btn('Save run');
      const r = (await app.get('kt_runs'))[0] || {}, saved = String(id === 'dist' ? r.distance : r[id]);
      if (got !== box || saved !== box) bad.push(id + ' ' + J(x) + ' then ' + J(y) + ': the box ' + got + ', saved ' + saved);
    });
  }
  assert(!bad.length, bad.join('\n        '));
});
serial('11: and when Apple Health answers: the distance, a weigh-in with its point typed, a digit put in the middle', () => using({ native: true, init: HEALTH, seed: plan('Rest', { seed: HK_ON }) }, async (app, p) => {
  await p.evaluate((r) => { window.__hk = [r]; window.__hkLag = 1500; }, hkRun('r1', 90, 5));
  await app.sub('Run'); await app.btn('Log a run'); await app.wait(150);
  await p.click('#kt-rlog-dist'); await p.keyboard.type('1');
  await p.evaluate(() => { document.querySelector('.kt-rlog-ttl').__before = 1; });
  await p.waitForFunction(() => !document.querySelector('.kt-rlog-ttl').__before);   // the answer is here: Run is painted again
  await p.keyboard.type('0.5');
  eq(await app.val('kt-rlog-dist'), '10.5', 'the distance');
  const redraw = () => p.evaluate(() => { render(); });   // what Health, the watch and the coach do when they land
  await app.sub('Body'); await p.click('#bwVal'); await p.keyboard.type('181.'); await redraw(); await p.keyboard.type('4');
  eq(await app.val('bwVal'), '181.4', 'the weigh-in');
  await p.fill('#msWaist', ''); await p.click('#msWaist'); await p.keyboard.type('31'); await p.keyboard.press('ArrowLeft'); await redraw(); await p.keyboard.type('2');
  eq(await app.val('msWaist'), '321', 'a digit in the middle');
}));
serial('11: a goal set with the cursor left in its box is the painted one: a goal changed elsewhere shows', () => using({ seed: plan('Rest') }, async (app, p) => {
  await app.sub('Body'); await app.wait(50); await p.fill('#bwGoalInput', ''); await p.click('#bwGoalInput'); await p.keyboard.type('170');
  await p.$eval('#screen button:text-is("Set")', (b) => b.click());   // a finger on the button leaves the cursor where it is
  eq([await app.val('bwGoalInput'), await p.evaluate(() => document.activeElement.id)], ['170', 'bwGoalInput'], 'once set');
  await p.evaluate(() => { lsSet('kt_bw_goal', 165); render(); });
  eq(await app.val('bwGoalInput'), '165', 'changed elsewhere');
}));

// ── 12. The Apple Health card put away ───────────────────────────────────────
serial('12: \u2715 puts that workout away for this launch, and the next one is offered', () => using({ native: true, init: HEALTH, seed: plan('Rest', { seed: HK_ON }) }, async (app, p) => {
  await p.evaluate((r) => { window.__hk = [r]; }, hkRun('r1', 200, 5));
  const look = async () => { await app.sub('Workout'); await app.sub('Run'); await app.wait(650); return (await app.has('#screen .kt-hk-card')) ? (await app.text('#screen .kt-hk-card')).match(/[\d.]+ km/)[0] : null; };
  eq(await look(), '5 km', 'the first workout');
  await p.click('#screen .kt-hk-card button:text-is("\u2715")');
  eq([await app.has('#screen .kt-hk-card'), await look()], [false, null], 'put away, and not back at the next look');
  // the same activity as another app wrote it to Health, a richer copy: still that workout
  await p.evaluate((r) => { window.__hk.push(Object.assign({}, r, { kcal: 300 })); }, Object.assign(hkRun('r1b', 200, 5.02), {}));
  eq(await look(), null, 'its other copy');
  await p.evaluate((r) => { window.__hk.push(r); }, hkRun('r2', 60, 8));
  eq(await look(), '8 km', 'the next workout');
  await app.btn('Log this run');
  eq((await app.get('kt_runs')).map((r) => r.distance), [8], 'logged');
  await app.btn('UNDO'); await app.wait(400);
  eq((await app.text('#screen .kt-hk-card')).match(/[\d.]+ km/)[0], '8 km', 'undone: offered again, the one put away is not');
}));

// ── 13. The review names the run's day ───────────────────────────────────────
serial('13: the review of a backdated run says its day, today\u2019s says Today', () => using({ seed: plan('Rest', { seed: { kt_runs: J([{ id: 1700000000001, date: day(-9), distance: 5, time: '30:00', type: 'easy' }]) } }) }, async (app, p) => {
  const last = () => p.evaluate(() => { const h = [...document.querySelectorAll('#screen .kt-ledger-hd')].find((e) => /VS YOUR/.test(e.textContent)); return h.parentElement.lastElementChild.firstElementChild.textContent; });
  await app.sub('Run'); await app.btn('Log a run'); await p.fill('#kt-rlog-dist', '5'); await p.fill('#kt-rlog-time', '29:00'); await p.fill('#kt-rlog-date', day(-3)); await app.btn('Save run');
  eq(await last(), dayWords(day(-3)), 'a run of three days ago');
  await p.click('#rc-edit'); await p.fill('#re_date', day(0)); await p.click('#runEditOverlay button:has-text("Save changes")');
  eq(await last(), 'Today', 'its date put right');
}));

// ── 14. The body goal ────────────────────────────────────────────────────────
serial('14: the goal\u2019s toast says the number saved', () => using({ seed: plan('Rest', { seed: { kt_unit_w: 'kg' } }) }, async (app, p) => {
  await app.sub('Body'); await p.fill('#bwGoalInput', '78.3'); await app.btn('Set');
  eq([(await app.toast()).text, await app.val('bwGoalInput')], ['Goal set: 78.3 kg', '78.3'], 'kg');
}));

// ── 15. A day by its own name ────────────────────────────────────────────────
serial('15: an empty day\u2019s error names the day as the owner does', () => using({ init: CARD_API, seed: plan('Legs2', { edit: (r) => { r.dayNames = { Legs2: 'Glutes' }; } }) }, async (app, p) => {
  await p.evaluate(() => { localStorage.setItem('kt_apikey', 'sk-ant-test'); coachCard = null; render(); });
  await p.waitForFunction(() => window.__asked === 1);
  await p.evaluate(() => window.__card({ message: 'Go lighter on the squats today.', actions: [{ label: 'Got it' }, { label: 'Adjust target', primary: true }] })); await app.wait(60);
  await app.btn('Adjust target');
  eq((await app.toast()).text, 'No Glutes exercises in your routine', 'the error');
}));

// ── 16. Names for VoiceOver ──────────────────────────────────────────────────
serial('16: the \u2715 of the Health card and of activity rows have names', () => using({ native: true, init: HEALTH, seed: plan('Rest', { seed: Object.assign({ kt_log_tabs: '["Cycling"]', kt_sports: J([{ id: 1700000000001, date: day(-1), type: 'Rock & "Roll"', duration: 20, data: {}, notes: '' }]) }, HK_ON) }) }, async (app, p) => {
  await p.evaluate((r) => { window.__hk = [r]; }, hkRun('r1', 90, 5));
  const names = () => p.evaluate(() => [...document.querySelectorAll('#screen button')].filter((b) => b.textContent.trim() === '\u2715').map((b) => b.getAttribute('aria-label')));
  await app.sub('Bike'); await p.waitForSelector('#screen .kt-hk-card');
  eq(await names(), ['Dismiss', 'Delete Rock & "Roll"'], 'on a pinned activity');
  await app.sub('+'); eq(await names(), ['Dismiss', 'Delete Rock & "Roll"'], 'on +');
}));
