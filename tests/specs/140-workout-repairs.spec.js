// 140: repairs on the workout screen. Each case is a flow the owner can make, by taps and typing in the open workout, that
// went wrong on the page before it (web 20261222-36), with the neighbouring states that must stay as they were. The
// numbers are the job's items.
// FP140_PAGE=<file> runs the cases on another page text, to show which fail on an older page; FP140_ONLY=<regex> runs
// some of them: neither is ever a pass of the spec.
const { boot, assert, run, SEED } = require('../lib/harness');

const PAGE = process.env.FP140_PAGE ? require('fs').readFileSync(process.env.FP140_PAGE, 'utf8') : null;
const ONLY = process.env.FP140_ONLY ? new RegExp(process.env.FP140_ONLY) : null;
if (PAGE || ONLY) { process.exitCode = 1; process.on('exit', () => console.error('  FP140_PAGE or FP140_ONLY is set: not a pass of spec 140')); }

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

// ── 1, 2. A swapped lift is the new lift ─────────────────────────────────────
const HAMMER = 'Hammer Curl';   // its last log: 30 x 12, its best set 35 x 6
const OLD = () => J([session(-7, { 'Bench Press': [[185, 8], [185, 7]], [HAMMER]: [[30, 12], [35, 6]] })]);
serial('1: a swap takes the new lift\u2019s load and LAST, everything else of the card stays', () => using({ seed: plan([BENCH(), INCLINE()], { seed: { kt_sessions: OLD() } }) }, async (app) => {
  await app.start();
  await app.edit(); await app.pick(HAMMER);
  eq([await app.val(app.ew), await app.val(app.es), await app.val(app.er)], ['35', '2', '8'], 'the sheet after the pick: load, sets, reps');
  await app.save();
  const card = await app.raw('#runner-root .kt-r-card[onclick]');
  assert(/LAST · 35 × 6/.test(card) && !/185/.test(card), 'READY names the new lift\u2019s last set and load: ' + card.slice(0, 160));
  assert(/MAIN LIFT/.test(card) && /2 sets × 8/.test(card) && /RPE 8/.test(card), 'main mark, sets, reps and RPE stay: ' + card.slice(0, 200));
  await app.card(); eq(await app.weight(), '35', 'the stepper');
  assert(/TARGET 35 × 8 · LAST 35 × 6/.test(await app.raw('#runner-root .kt-eng-target')), 'LOGGING: ' + await app.raw('#runner-root .kt-eng-target'));
}));
serial('1: a load changed by hand stays through the pick, and picking the lift itself again gives its own load back', () => using({ seed: plan([BENCH(), INCLINE()], { seed: { kt_sessions: OLD() } }) }, async (app) => {
  await app.start();
  await app.edit(); await app.pick(HAMMER); await app.pick('Bench Press');
  eq(await app.val(app.ew), '185', 'back on the lift itself');
  await app.type(app.ew, '42.5'); await app.pick(HAMMER);
  eq(await app.val(app.ew), '42.5', 'typed, then picked');
  await app.save(); await app.card(); eq(await app.weight(), '42.5', 'the stepper');
}));
serial('1: a lift nobody has logged starts at 0', () => using({ seed: plan([BENCH()]) }, async (app) => {
  await app.start(); await app.edit(); await app.pick('Face Pull');
  eq(await app.val(app.ew), '0', 'the load');
}));
serial('1: with the switch on the programme gets what it got, and the card has the number of its row this week', () => using({ seed: plan([BENCH(), INCLINE()], { seed: { kt_sessions: OLD() } }) }, async (app) => {
  await app.start(); await app.edit(); await app.pick(HAMMER); await app.programme(); await app.save();
  const rows = [(await app.week(6))[0], (await app.week(8))[0]];
  eq(rows.map((r) => [r.name, r.weight, r.sets, r.reps]), [[HAMMER, 35, 2, 8], [HAMMER, 35, 2, 8]], 'the programme');
  await app.card(); eq(await app.weight(), '35', 'the stepper');
}));
serial('1: in a deload week the card takes the deload\u2019s share, with the switch on or off', () => using({ seed: plan((w) => [lift('Bench Press', 2, 8, w === 12 ? 100 : 200, { isMain: true })], { week: 12, seed: { kt_sessions: J([session(-7, { 'Barbell Row': [[150, 8]] })]) } }) }, async (app) => {
  await app.start(); await app.edit(); await app.pick('Barbell Row');
  eq(await app.val(app.ew), '75', 'half of the working load, as the programme would write it');
  await app.programme(); await app.save();
  eq((await app.week(12))[0].weight, 75, 'and does');
}));
serial('2: the sheet says before Save that logged sets go with the swap', () => using({ seed: plan([lift('Bench Press', 3, 8, 185), INCLINE()]) }, async (app) => {
  await app.start(); await app.log(1); await app.skipRest(); await app.edit();
  assert(!/will count for/.test(await app.sheetText()), 'nothing said before a pick');
  await app.pick('Face Pull');
  assert(/Your logged set will count for Face Pull\./.test(await app.sheetText()), 'one set: ' + (await app.sheetText()).slice(0, 160));
  await app.save(); eq(await app.rows(), ['185 × 8'], 'it does');
  await app.log(1); await app.skipRest(); await app.edit(); await app.pick('Cable Fly');
  assert(/Your 2 logged sets will count for Cable Fly\./.test(await app.sheetText()), 'two sets: ' + (await app.sheetText()).slice(0, 160));
}));
serial('2: with nothing logged the sheet says nothing', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app) => {
  await app.start(); await app.edit(); await app.pick('Face Pull');
  assert(!/will count for/.test(await app.sheetText()), 'nothing to say');
}));

// The logged sets go along, so a load for the new lift is known: the one just lifted. It fell to 0, and the rest was logged as nothing.
const savedLift = async (app, name) => { const s = (await app.get('kt_sessions')).find((x) => x.date === day(0)), e = s.exercises.find((x) => x.name === name); return [e.reps, e.weightLog]; };
for (const [what, unit, was, field] of [['', 'lb', 60, '60'], [' (kg)', 'kg', 60.6271, '27.5']]) serial('2: a wrong pick put right after the first set keeps the load just lifted when nothing is known of the new lift' + what, () => using({ native: true, init: NATIVE_TIMER, seed: plan([lift('Dumbbell Bench Press', 3, 8, was, { isMain: true })], { seed: { kt_unit_w: unit } }) }, async (app, p) => {
  await app.start(); await app.log(1); await app.skipRest(); await app.edit(); await app.pick('Incline Dumbbell Press');
  eq(await app.val(app.ew), field, 'the sheet'); await app.save();
  if (!(await app.logging())) await app.card();
  eq(await app.weight(), field, 'the card'); await app.log(1);
  eq((await next(p)).lock, ['Incline Dumbbell Press', 3, 3, field + ' ' + unit + ' \u00d7 8'], 'the Lock Screen');
  await app.log(1); eq(await app.rows(), Array(3).fill(field + ' \u00d7 8'), 'the sets'); await app.btn('Finish session'); await app.wait(300);
  const [reps, loads] = await savedLift(app, 'Incline Dumbbell Press');
  assert(J(reps) === '[8,8,8]' && loads.every((w) => Math.abs(w - was) < 0.1), 'saved: ' + J([reps, loads]));
}));
serial('2: with a load per set it is the next set\u2019s; the programme gets the lift with no load, as it did', () => using({ seed: plan([lift('Bench Press', 3, [3, 8, 8], 225, { weights: [225, 185, 185] }), INCLINE()]) }, async (app) => {
  await app.start(); await app.log(1); await app.skipRest(); await app.edit(); await app.pick('Face Pull'); await app.programme();
  eq(await app.val(app.ew), '185', 'the sheet'); await app.save(); await app.log(1); eq(await app.rows(), ['225 \u00d7 3', '185 \u00d7 8'], 'the sets');
  eq((await app.week(6)).map((r) => [r.name, r.weight]), [['Face Pull', 0], ['Incline Press', 60]], 'the programme');
}));
serial('2: a lift with a load of its own takes it after a set too, a bodyweight lift stays bodyweight, and one known then one unknown', () => using({ seed: plan([lift('Bench Press', 3, 8, 185), INCLINE()], { seed: { kt_sessions: OLD() } }) }, async (app) => {
  await app.start(); await app.log(1); await app.skipRest(); await app.edit();
  const seen = []; for (const n of [HAMMER, 'Dips', 'Face Pull', 'Bench Press']) { await app.pick(n); seen.push(await app.val(app.ew)); }
  eq(seen, ['35', '0', '185', '185'], 'the field after each pick');
  const none = []; for (const n of ['Plank', 'Hanging Leg Raise', 'Lying Leg Raise', 'Ab Wheel Rollout', 'Russian Twist']) { await app.pick(n); none.push(await app.val(app.ew)); }
  eq(none, ['0', '0', '0', '0', '185'], 'a lift done with no weight takes none over; one that may hold a plate does');
}));

// ── 3. Records ───────────────────────────────────────────────────────────────
const RECORD = '#runner-root .kt-pr-eyebrow';
const BUZZ = `window.__buzz = []; navigator.vibrate = (x) => { window.__buzz.push(x); return true; };`;
serial('3: only a set that beats the record and every earlier set of the workout is a new record', () => using({ init: BUZZ, seed: plan([lift('Bench Press', 5, 5, 200)], { seed: { kt_sessions: J([session(-7, { 'Bench Press': [[195, 5]] })]), kt_prs: J({ 'Bench Press': 195 }) } }) }, async (app, p) => {
  const heavy = () => p.evaluate(() => { const n = window.__buzz.filter((x) => x === 140).length; window.__buzz = []; return n; });
  await app.start(); await app.log(1);
  assert(/BEST WAS 195 LB/.test(await app.raw(RECORD)), 'the first set over it');
  eq([await heavy(), await app.rows()], [1, ['200 × 5 ◆']], 'its buzz and row');
  await app.log(1);
  assert(!(await app.has(RECORD)), 'the same load again is no record');
  eq([await heavy(), await app.rows()], [0, ['200 × 5 ◆', '200 × 5']], 'no buzz, no mark');
  await app.skipRest(); await app.btn('+'); await app.log(1);
  assert(/BEST WAS 200 LB/.test(await app.raw(RECORD)), 'a heavier one beats the set before it: ' + await app.raw(RECORD));
  eq(await heavy(), 1, 'its buzz');
  // corrected to what the first set was, the third is no record; an earlier set corrected up takes it too
  await p.click('#runner-root .kt-lr:nth-child(3) .kt-lr-act'); await app.type('#kt-edit-w', '200'); await p.click('#runner-root button:text-is("✓")');
  eq([await app.has(RECORD), await app.rows()], [false, ['200 × 5 ◆', '200 × 5', '200 × 5']], 'corrected down');
}));
serial('3: an earlier set corrected above the record set takes the record; a first-ever lift says nothing', () => using({ seed: plan([lift('Bench Press', 4, 5, 200), lift('Face Pull', 2, 10, 40)], { seed: { kt_sessions: J([session(-7, { 'Bench Press': [[205, 5]] })]), kt_prs: J({ 'Bench Press': 205 }) } }) }, async (app, p) => {
  await app.start(); await app.log(1); await app.skipRest(); await app.type(app.W, '210'); await app.log(1);
  assert(/BEST WAS 205 LB/.test(await app.raw(RECORD)), 'the second set');
  await p.click('#runner-root .kt-lr:nth-child(1) .kt-lr-act'); await app.type('#kt-edit-w', '215'); await p.click('#runner-root button:text-is("✓")');
  eq([await app.has(RECORD), await app.rows()], [false, ['215 × 5 ◆', '210 × 5']], 'the first is the record now');
  await app.pill(2); await app.log(1);
  eq([await app.has(RECORD), await app.rows()], [false, ['40 × 10']], 'a lift with no record');
}));

// ── 4. The rest names what comes next ────────────────────────────────────────
const NATIVE_TIMER = `Capacitor.Plugins.TrovoTimer = { startTimer: (o) => { (window.__lock = window.__lock || []).push(o); return Promise.resolve(); }, endTimer: () => { window.__ended = (window.__ended || 0) + 1; return Promise.resolve(); } };`;
const next = (p) => p.evaluate(() => { const c = (document.querySelector('#runner-root .kt-r-card[onclick] .kt-rest-next') || {}).textContent || ''; const l = (window.__lock || []).slice(-1)[0]; return { card: (c.match(/UP NEXT.*$/) || [''])[0].trim(), lock: l && [l.exerciseName, l.nextSet, l.totalSets, l.detail] }; });
serial('4: in a superset the rest names the partner that comes, as the Lock Screen does', () => using({ native: true, init: NATIVE_TIMER, seed: plan([lift('Bench Press', 4, 8, 185, { ss: true }), lift('Barbell Row', 4, 10, 135), RAISE()]) }, async (app, p) => {
  await app.start(); await app.log(1);
  eq(await app.face(), ['LOGGING', 'Barbell Row'], 'the first half hands over with no rest');
  await app.log(1);
  eq(await next(p), { card: 'UP NEXT · Bench Press · SET 2185 lb × 8', lock: ['Bench Press', 2, 4, '185 lb × 8'] }, 'the shared rest');
  assert((await app.meta()).join('|') === '02 / 03 · SET 1 LOGGED|NEXT · SET 2', 'the top line: ' + (await app.meta()).join('|'));
  await p.click('#runner-root .kt-rest-adj:text-is("+30s")');
  eq((await next(p)).lock.slice(0, 3), ['Bench Press', 2, 4], 'after +30s');
  await app.skipRest(); eq(await app.face(), ['LOGGING', 'Bench Press'], 'and it comes');
}));
serial('4: the rest after the second half\u2019s own last set names the first half, not a set it does not have', () => using({ native: true, init: NATIVE_TIMER, seed: plan([lift('Bench Press', 3, 8, 185, { ss: true }), lift('Barbell Row', 1, 10, 135), RAISE()]) }, async (app, p) => {
  await app.start(); await app.log(2);
  eq(await next(p), { card: 'UP NEXT · Bench Press · SET 2185 lb × 8', lock: ['Bench Press', 2, 3, '185 lb × 8'] }, 'the rest');
  await app.skipRest(); await app.log(1);
  eq(await next(p), { card: 'UP NEXT · SET 3185 lb × 8', lock: ['Bench Press', 3, 3, '185 lb × 8'] }, 'alone again, the lift names no one');
}));
serial('4: a plain rest reads as before, per-set targets too', () => using({ native: true, init: NATIVE_TIMER, seed: plan([lift('Bench Press', 3, [3, 8, 8], 225, { weights: [225, 185, 185] })]) }, async (app, p) => {
  await app.start(); await app.log(1);
  eq(await next(p), { card: 'UP NEXT · SET 2185 lb × 8', lock: ['Bench Press', 2, 3, '185 lb × 8'] }, 'the rest');
}));

// Build 64's page stamp, alerts allowed.
const SHELL64 = `Capacitor.Plugins.TrovoOta = { status: () => Promise.resolve({ bundleBuild: '20261203-1' }) }; Capacitor.Plugins.LocalNotifications.checkPermissions = () => Promise.resolve({ display: 'granted' }); Capacitor.Plugins.LocalNotifications.schedule = (a) => { (window.__alerts = window.__alerts || []).push(a.notifications[0].body); return Promise.resolve({}); };`;
serial('4: the rest of an extra set names the next lift with sets to do, and with nothing left the finish', () => using({ native: true, init: NATIVE_TIMER + SHELL64, seed: plan([BENCH(), INCLINE(), RAISE()]) }, async (app, p) => {
  const extra = async () => { await app.btn('+1 set'); await p.click('#runner-root .kt-eng-done'); await app.wait(60); return Object.assign(await next(p), { alert: await p.evaluate(() => (window.__alerts || []).slice(-1)[0]) }); };
  await app.start(); await app.log(2);
  eq(await extra(), { card: 'UP NEXT · Incline Press · SET 160 lb × 10', lock: ['Incline Press', 1, 2, '60 lb × 10'], alert: 'Incline Press \u2014 set 1 of 2' }, 'the next lift');
  await p.click('#runner-root .kt-rest-adj:text-is("+30s")');
  eq((await next(p)).lock, ['Incline Press', 1, 2, '60 lb × 10'], 'after +30s');
  await app.skipRest(); eq(await app.face(), ['DONE', 'Bench Press'], 'where the rest lands');
  await app.pill(2); await app.log(1); await app.skipRest(); await app.pill(1);
  eq((await extra()).card, 'UP NEXT · Incline Press · SET 260 lb × 10', 'a lift begun goes on where it is');
  await app.skipRest(); await app.pill(2); await app.log(1); await app.pill(1);
  eq((await extra()).card, 'UP NEXT · Lateral Raise · SET 120 lb × 15', 'a finished one is passed over');
  await app.skipRest(); await app.pill(3); await app.log(2);
  eq(await extra(), { card: 'UP NEXTFinish session', lock: ['Lateral Raise', 0, 2, 'Finish session'], alert: 'Every set is done \u2014 finish the session' }, 'nothing left');
  await app.skipRest(); assert(await app.hasBtn('Finish session'), 'and the card says so too');
}));

// ── 5, 6, 7. Done is done ────────────────────────────────────────────────────
serial('5, 6: the rest of an extra set ends on the finished card, which counts the sets it has', () => using({ seed: plan([BENCH()]) }, async (app, p) => {
  await app.start(); await app.log(2);
  eq([(await app.meta())[1], await app.raw('#runner-root .kt-done-meta')], ['2/2 SETS LOGGED', '2/2 SETS LOGGED'], 'as planned');
  await app.btn('+1 set'); eq(await app.face(), ['LOGGING', 'Bench Press'], '+1 set'); await p.click('#runner-root .kt-eng-done');
  eq((await app.meta())[1], '3 SETS LOGGED', 'in its rest');
  await app.skipRest();
  eq(await app.face(), ['DONE', 'Bench Press'], 'the rest skipped');
  eq(await app.raw('#runner-root .kt-done-meta'), '3 SETS LOGGED', 'its line');
  assert(await app.hasBtn('+1 set') && await app.hasBtn('Finish session'), 'and the way on');
  await app.btn('+1 set'); await p.click('#runner-root .kt-eng-done');
  await p.evaluate(() => { runnerRestEndsAt = Date.now() - 1; });   // the clock runs out
  await app.wait(1300);
  eq(await app.face(), ['DONE', 'Bench Press'], 'the rest run out');
}));
serial('5: a rest that leads to a planned set, or back to the partner, ends in LOGGING', () => using({ seed: plan([lift('Bench Press', 3, 8, 185, { ss: true }), lift('Barbell Row', 1, 10, 135)]) }, async (app) => {
  await app.start(); await app.log(2); await app.skipRest();
  eq(await app.face(), ['LOGGING', 'Bench Press'], 'back to the partner');
  await app.log(1); await app.skipRest();
  eq(await app.face(), ['LOGGING', 'Bench Press'], 'a planned set');
}));
serial('7: Sets lowered to what is done is DONE at once; raised again it is READY', () => using({ seed: plan([lift('Bench Press', 4, 8, 185), RAISE()]) }, async (app) => {
  await app.start(); await app.log(2); await app.skipRest(); await app.edit();
  await app.type(app.es, '2'); await app.save();
  eq(await app.face(), ['DONE', 'Bench Press'], 'lowered from LOGGING');
  await app.edit(); await app.type(app.es, '3'); await app.save();
  eq(await app.face(), ['READY', 'Bench Press'], 'raised');
  await app.card(); await app.edit(); await app.type(app.ew, '190'); await app.save();
  eq([await app.face(), await app.weight()], [['LOGGING', 'Bench Press'], '190'], 'another edit leaves LOGGING open');
}));

// ── 8 to 11. The way through ─────────────────────────────────────────────────
serial('8: the percent is sets logged of sets planned', () => using({ seed: plan([lift('Bench Press', 4, 8, 185)]) }, async (app, p) => {
  const bar = () => p.$eval('#runner-root .kt-r-bar-fill', (e) => e.style.width);
  await app.start(); await app.log(1); await app.wait(700);
  eq([await app.pct(), await bar()], ['25%', '25%'], 'one of four');
  await app.log(3); await app.wait(700);
  eq([await app.pct(), await bar()], ['100%', '100%'], 'all of them');
  await app.btn('+1 set'); await p.click('#runner-root .kt-eng-done'); await app.wait(700);
  eq(await app.pct(), '100%', 'an extra set');
}));
serial('8: a skipped lift raises nothing', () => using({ seed: plan([BENCH(), INCLINE(), RAISE()]) }, async (app) => {
  await app.start(); await app.btn('Skip →'); await app.btn('Skip →'); await app.wait(700);
  eq(await app.pct(), '0%', 'two skipped'); await app.log(1); await app.wait(700); eq(await app.pct(), '17%', 'one set of six');
}));
serial('9: Next exercise and the timed move go to the next lift with sets to do', () => using({ seed: plan([BENCH(), INCLINE(), RAISE(), lift('Face Pull', 1, 12, 30)]) }, async (app, p) => {
  await app.start(); await app.pill(2); await app.log(2);
  await app.pill(1); await app.log(2);
  assert(/Next · Lateral Raise/.test(await app.raw('#runner-root .kt-done-foot')), 'the foot names it: ' + await app.raw('#runner-root .kt-done-foot'));
  await app.btn('Next exercise →'); eq(await app.face(), ['READY', 'Lateral Raise'], 'Next');
  await app.pill(1); await app.btn('+1 set'); await app.card();
  await app.pill(4); await app.log(1);
  await app.pill(2); await app.edit(); await app.type(app.es, '3'); await app.save(); await app.log(1); await app.wait(3400);
  eq(await app.face(), ['READY', 'Lateral Raise'], 'the timed move');
}));
serial('9: with nothing left after it any card is the end of the workout, and names what is not done', () => using({ seed: plan([BENCH(), INCLINE(), RAISE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await app.pill(3); await app.log(2);
  assert(await app.hasBtn('Finish session') && await app.has('#runner-date'), 'the last lift');
  eq(await app.raw('#runner-root .kt-done-left'), 'Not done: Bench Press, Incline Press', 'what is left');
  await p.click('#runner-root .kt-done-left'); eq(await app.face(), ['READY', 'Bench Press'], 'and goes there');
  await app.log(1); eq(await app.hasBtn('Next exercise →'), true, 'a lift after it to do'); await app.btn('Next exercise →');
  await app.log(2); await app.wait(3400);
  eq(await app.face(), ['DONE', 'Incline Press'], 'the last sets of the workout, on the middle card: no timed move');
  assert(await app.hasBtn('Finish session') && await app.has('#runner-date') && !(await app.has('#runner-root .kt-done-left')), 'Finish, the log date, nothing left');
  await p.fill('#runner-date', day(-1)); await app.btn('Finish session');
  const s = (await app.get('kt_sessions'))[0];
  eq([s.date, s.exercises.map((e) => [e.name, e.sets])], [day(-1), [['Bench Press', 2], ['Incline Press', 2], ['Lateral Raise', 2]]], 'filed whole');
}));
serial('10: the timed move waits while a question or a sheet is open', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app) => {
  await app.start(); await app.log(2);
  await app.btn('← Today'); await app.wait(3500);
  eq((await app.face())[1], 'Bench Press', 'behind the question'); await app.answer('Keep working');
  await app.wait(1500); eq((await app.face())[1], 'Incline Press', 'then it moves');
}));
serial('10: Log all\u2019s move waits too', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.card(); await p.click('#runner-root .kt-eng-logall'); await app.answer('Log all');
  await app.btn('← Today'); await app.wait(1700);
  eq((await app.face())[1], 'Bench Press', 'behind the question'); await app.answer('Keep working');
  await app.wait(1500); eq((await app.face())[1], 'Incline Press', 'then it moves');
}));
serial('11: a row edit left open is closed by leaving its card, and stops no other card', () => using({ seed: plan([BENCH(), lift('Incline Press', 1, 10, 60), RAISE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await p.click('#runner-root .kt-lr-act'); await app.type('#kt-edit-w', '100');
  await app.pill(2); await app.log(1); await app.wait(3400);
  eq((await app.face())[1], 'Lateral Raise', 'the other card moves on');
  await app.pill(1); eq([await app.has('#kt-edit-w'), await app.rows()], [false, ['185 × 8']], 'closed as Cancel does');
  // on its own card it still holds the move
  await app.log(1); await p.click('#runner-root .kt-lr-act'); await app.wait(3400);
  eq([(await app.face())[1], await app.has('#kt-edit-w')], ['Bench Press', true], 'open on this card: no move');
}));
serial('11: a correction being typed when a superset\u2019s rest ends is still there on the way back', () => using({ seed: plan([lift('Bench Press', 3, 8, 185, { ss: true }), lift('Barbell Row', 3, 10, 135)]) }, async (app, p) => {
  await app.start(); await app.log(2); await p.click('#runner-root .kt-lr-act'); await app.type('#kt-edit-w', '140');
  await p.evaluate(() => { runnerRestEndsAt = Date.now() - 1; }); await app.wait(1300);
  eq(await app.face(), ['LOGGING', 'Bench Press'], 'the rest is over');
  await app.pill(2); eq(await app.val('#kt-edit-w'), '140', 'the typed load');
}));

// ── 12 to 23. Sentences that are not true ────────────────────────────────────
const relaunch = async (app) => { await app.wait(700); await app.page.reload({ waitUntil: 'load' }); await app.page.waitForFunction(() => typeof coachCardLoading !== 'undefined' && !coachCardLoading); };
serial('12: leaving with nothing logged says so; with a set logged the question is the old one', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app) => {
  await app.start(); await app.btn('Skip →'); await app.btn('← Today');
  eq(await app.ask(), { t: 'Leave workout?', b: 'Nothing is logged yet, so there is nothing to save.', btns: ['Keep working', 'Leave workout'] }, 'nothing logged');
  await app.answer('Keep working'); await app.log(1); await app.btn('← Today');
  eq(await app.ask(), { t: 'Leave workout?', b: 'Save what you’ve done, or discard it.', btns: ['Keep working', 'Save & finish early', 'Discard & exit'] }, 'one set logged');
  await app.answer('Discard & exit'); eq([await app.has('#runner-root .kt-r-card'), (await app.get('kt_sessions')).length], [false, 0], 'left');
}));
serial('12: Leave workout leaves', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app) => {
  await app.start(); await app.btn('Skip →'); await app.btn('← Today'); await app.answer('Leave workout');
  eq([await app.has('#runner-root .kt-r-card'), await app.get('kt_runner_draft'), (await app.get('kt_sessions')).length], [false, null, 0], 'left, nothing kept');
}));
serial('13: skipping the last lift with nothing logged promises no saved session', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app) => {
  await app.start(); await app.btn('Skip →'); await app.btn('Skip →');
  eq(await app.ask(), { t: 'Skip Incline Press and finish?', b: 'Nothing is logged, so there is nothing to save.', btns: ['Cancel', 'Leave workout'] }, 'nothing logged');
  await app.answer('Cancel'); await app.pill(1); await app.log(1); await app.pill(2); await app.btn('Skip →');
  const a = await app.ask();
  assert(/Finishing saves the session/.test(a.b) && a.btns[1] === 'Finish session', 'a set logged: the old question: ' + J(a));
  await app.answer('Finish session'); eq((await app.get('kt_sessions')).length, 1, 'saved');
}));
serial('13: and its button leaves', () => using({ seed: plan([BENCH()]) }, async (app) => {
  await app.start(); await app.btn('Skip →'); await app.answer('Leave workout');
  eq([await app.has('#runner-root .kt-r-card'), (await app.get('kt_sessions')).length], [false, 0], 'left');
}));
serial('14: discarding a workout from Today says what it does and ends its rest clock', () => using({ native: true, init: NATIVE_TIMER, seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await relaunch(app);
  await p.click('.kt-resume-discard');
  eq((await app.ask()).btns, ['Keep it', 'Discard workout'], 'the buttons');
  const ended = await p.evaluate(() => window.__ended || 0);
  await app.answer('Discard workout');
  eq([await p.evaluate(() => window.__ended || 0) > ended, await app.has('.kt-resume-banner'), await app.get('kt_runner_draft')], [true, false, null], 'the Live Activity ended, the workout gone');
}));
serial('15: the Edit sheet names the way back as Settings does', () => using({ seed: plan([BENCH()]) }, async (app) => {
  await app.start(); await app.edit();
  assert(/Restore previous programme undoes it/.test(await app.sheetText()), await app.sheetText());
}));
const TOPSET = () => J([session(-7, { 'Bench Press': [[135, 12], [185, 5], [155, 8]] })]);
serial('16: LAST pairs the heaviest load with its own reps, on READY as in LOGGING', () => using({ seed: plan([BENCH()], { seed: { kt_sessions: TOPSET() } }) }, async (app) => {
  await app.start();
  assert(/LAST · 185 × 5/.test(await app.raw('#runner-root .kt-r-card-last')), 'READY: ' + await app.raw('#runner-root .kt-r-card-last'));
  await app.card(); assert(/LAST 185 × 5/.test(await app.raw('#runner-root .kt-eng-target')), 'LOGGING');
}));
serial('17: a bodyweight set reads BW in the toast and the list; a loaded lift at 0 keeps its 0', () => using({ seed: plan([lift('Pull-ups', 3, 10, 0), lift('Face Pull', 2, 12, 0)]) }, async (app) => {
  await app.start(); await app.log(1);
  eq([(await app.toast()).replace(/Undo$/, ''), await app.rows()], ['Set 1 logged · BW × 10', ['BW × 10']], 'bodyweight');
  await app.skipRest(); await app.type(app.W, '25'); await app.log(1);
  eq([(await app.toast()).replace(/Undo$/, ''), (await app.rows())[1]], ['Set 2 logged · 25 lb × 10', '25 × 10'], 'with a belt');
  await app.pill(2); await app.log(1);
  eq([(await app.toast()).replace(/Undo$/, ''), await app.rows()], ['Set 1 logged · 0 lb × 12', ['0 × 12']], 'a cable at 0');
}));
serial('18: Log all speaks of one set as one', () => using({ seed: plan([lift('Bench Press', 1, 8, 185), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.card();
  eq(await app.txt('#runner-root .kt-eng-logall'), 'Log the set at target →', 'the button'); await p.click('#runner-root .kt-eng-logall');
  const a = await app.ask(); eq(a.t, 'Log the set at target?', 'the question'); assert(!/all sets/.test(a.b), 'its line: ' + a.b);
  await p.click('.kt-close-sheet button[id$="ok"]'); assert(/^Set logged at target/.test(await app.toast()), 'the toast: ' + await app.toast());
  await app.pill(2); await app.card(); eq(await app.txt('#runner-root .kt-eng-logall'), 'Log all 2 sets at target →', 'two'); await p.click('#runner-root .kt-eng-logall');
  eq((await app.ask()).t, 'Log all 2 sets at target?', 'the question'); await app.answer('Log all');
  assert(/^All 2 sets logged at target/.test(await app.toast()), 'the toast: ' + await app.toast());
}));
const complete = async (app) => { await app.page.waitForSelector('#completeSheetOverlay'); return { title: await app.raw('#completeSheetOverlay .kt-sheet-title'), tiles: await app.page.$$eval('#completeSheetOverlay .kt-cmp-tile', (a) => a.map((e) => e.textContent)), ins: await app.raw('#kt-complete-insight') }; };
const UPPER = (r) => { r.dayNames = { Push: 'Upper A' }; };
serial('19: COMPLETE: more workouts than planned, a real duration, the day\u2019s own name, a real minus', () => using({ seed: plan([lift('Bench Press', 1, 10, 90)], { onlyToday: true, edit: UPPER, seed: { kt_sessions: J([session(0, { Squat: [[100, 5]] }, { type: 'Legs' }), session(-7, { 'Bench Press': [[100, 10]] })]) } }) }, async (app, p) => {
  await app.start(); await app.log(1); await app.btn('Finish session');
  const c = await complete(app);
  eq([c.title, c.tiles[1], c.tiles[3]], ['Upper A done — 2 this week.', 'Duration—', 'Vs last Upper A\u221210%'], 'two of one planned, seconds long, lighter');
}));
serial('19: a gain names the day as written; the length of a real workout stands', () => using({ seed: plan([lift('Bench Press', 1, 10, 110)], { edit: UPPER, seed: { kt_prs: J({ 'Bench Press': 300 }), kt_sessions: J([session(-7, { 'Bench Press': [[300, 1]] }, { type: 'Pull' }), session(-7, { 'Bench Press': [[100, 10]] })]) } }) }, async (app, p) => {
  await app.start(); await app.log(1); await p.evaluate(() => { runnerSession.startedAt -= 45 * 60000; }); await app.btn('Finish session');
  const c = await complete(app);
  assert(/^Duration45:0\d$/.test(c.tiles[1]) && c.tiles[3] === 'Vs last Upper A+10%' && /on your last Upper A\./.test(c.ins) && c.title === 'Upper A done — 1 of 7 this week.', J(c));
}));
serial('19: a workout left open for a day has no length, and one filed in an earlier week no count', () => using({ seed: plan([lift('Bench Press', 1, 10, 110)]) }, async (app, p) => {
  await app.start(); await app.log(1); await p.evaluate(() => { runnerSession.startedAt -= 6 * 3600000; });
  await p.fill('#runner-date', day(-7)); await app.btn('Finish session');
  const c = await complete(app);
  eq([c.title, c.tiles[1]], ['Push done.', 'Duration—'], 'last week, six hours');
}));
const EASY = () => J([session(-7, { 'Bench Press': [[180, 8], [180, 8]] })]).replace(/"rpe":8/g, '"rpe":6').replace(/\[8,8\]/g, (m) => m);
serial('20: no TRY for more in a deload week', () => using({ seed: plan((w) => [lift('Bench Press', 2, 8, w === 12 ? 110 : 180)], { week: 12, seed: { kt_sessions: EASY() } }) }, async (app) => {
  await app.start(); await app.card(); eq(await app.has('#runner-root .kt-overload'), false, 'the deload');
}));
serial('20: in a working week it is offered as before', () => using({ seed: plan([lift('Bench Press', 2, 8, 180)], { seed: { kt_sessions: EASY() } }) }, async (app) => {
  await app.start(); await app.card(); assert(/^TRY 185 LB/.test(await app.raw('#runner-root .kt-overload')), 'offered');
}));
// Every set of last time is asked for the reps today asks of that set, and the offer is the first set's load, one step up.
serial('20: TRY for more goes by each set\u2019s own reps, and by the first set\u2019s load', async () => {
  for (const [what, today, last, want] of [
    ['5, 8, 8 after 5, 5, 5', [180, 180, 180].map((w, i) => [w, [5, 8, 8][i]]), [[180, 5], [180, 5], [180, 5]], null],
    ['12, 10, 8 after 12, 10, 8', [[180, 12], [180, 10], [180, 8]], [[180, 12], [180, 10], [180, 8]], 'TRY 185 LB \u2192 last 180 \u00d7 8 @ RPE 6'],
    ['12, 10, 8 after 12, 9, 8', [[180, 12], [180, 10], [180, 8]], [[180, 12], [180, 9], [180, 8]], null],
    ['8 in each of two after a third set of 7', [[180, 8], [180, 8]], [[180, 8], [180, 8], [180, 7]], null],
    ['a last set to the max', [[180, 5], [180, 'Max']], [[180, 5], [180, 3]], 'TRY 185 LB \u2192 last 180 \u00d7 3 @ RPE 6'],
    ['loads that climb', [[140, 12], [160, 10], [180, 8]], [[140, 12], [160, 10], [180, 8]], 'TRY 145 LB \u2192 last 140 \u00d7 12 @ RPE 6'],
    ['a top set and back-offs', [[200, 5], [160, 8], [160, 8]], [[200, 5], [160, 8], [160, 8]], 'TRY 205 LB \u2192 last 200 \u00d7 5 @ RPE 6'],
  ]) {
    const l = lift('Bench Press', today.length, today.map((x) => x[1]), today[0][0]); if (today.some((x) => x[0] !== today[0][0])) l.weights = today.map((x) => x[0]);
    await using({ seed: plan([l], { seed: { kt_sessions: J([session(-7, { 'Bench Press': last })]).replace(/"rpe":8/g, '"rpe":6') } }) }, async (app) => {
      await app.start(); await app.card(); eq((await app.has('#runner-root .kt-overload')) ? await app.raw('#runner-root .kt-overload') : null, want, what);
    });
  }
});
const NOTE = 'Hold every rep two seconds at the chest & keep the last set honest. '.repeat(6).trim();
serial('22: the sheet before START shows the week\u2019s note, three lines at most', () => using({ page: { viewport: { width: 375, height: 812 } }, seed: plan([BENCH()], { edit: (r) => { r.weeks[5].wkNote = NOTE; r.weeks[6].wkNote = 'next'; } }) }, async (app, p) => {
  await p.click('#screen [onclick*="startTodaySession()"]');
  assert((await app.raw('.kt-ov-focus')) === 'FOCUS' + NOTE, 'the note: ' + await app.raw('#sessionOverviewOverlay'));
  const h = await p.$eval('.kt-ov-focus > :last-child', (e) => [e.getBoundingClientRect().height, parseFloat(getComputedStyle(e).lineHeight), e.scrollHeight > e.clientHeight]);
  assert(h[0] <= h[1] * 3 + 1 && h[0] > h[1] * 2 && h[2], 'three lines: ' + J(h));
}));
serial('22: no note, no line', () => using({ seed: plan([BENCH()]) }, async (app, p) => { await p.click('#screen [onclick*="startTodaySession()"]'); eq(await app.has('.kt-ov-focus'), false, 'FOCUS'); }));
serial('23: a name with an apostrophe or an ampersand reads as written in the toast and the question', () => using({ seed: plan([lift('Farmer\u0027s Walk', 2, 10, 60), INCLINE()], { edit: (r) => { r.dayNames = { Pull: 'Mo\u0027s <b>Back</b> & Bi' }; r.weeks.forEach((w) => { w.pull = [lift('Barbell Row', 2, 8, 135)]; }); } }) }, async (app, p) => {
  await app.start(); await app.edit(); await app.add('Face Pull');
  eq(await app.toast(), 'Face Pull added after Farmer\u0027s Walk', 'the toast');
  await p.click('#runner-ex-edit-sheet button:text-is("\u2715")'); await app.log(1); await relaunch(app);
  await p.click('.kt-adhoc-pill');
  eq((await app.ask()).btns[1], 'Discard and start Mo\u0027s <b>Back</b> & Bi', 'the question');
}));
serial('23: the other question with an ampersand reads as before', () => using({ seed: plan([BENCH()]) }, async (app, p) => {
  await p.evaluate(() => startNewProgramme()); eq((await app.ask()).btns[1], 'Archive & start fresh', 'its button');
}));

// ── 21, 26 to 29. The Edit sheet and the programme ───────────────────────────
const REACH = (app) => app.raw('#runner-ex-edit-sheet button[onclick*="runnerExEditToggleApply"]');
const MIDDELOAD = { week: 8, edit: (r) => { r.weeks[7].bName = 'DELOAD'; } };
const dl = (name, o) => (w) => [lift(name, w === 8 ? 2 : 3, 8, w === 8 ? 100 : 180, o)];
serial('21: in a deload week the switch and the toast say what the change reaches', () => using({ seed: plan((w) => [...dl('Bench Press')(w), lift('Incline Press', 3, 10, 60)], MIDDELOAD) }, async (app) => {
  const later = async () => (await app.get('kt_routine')).weeks.slice(8).map((w) => w.push.map((r) => [r.name, r.weight, r.sets]));
  await app.start(); const was = await later(); await app.edit();
  assert(/This week onward · Restore previous programme undoes it/.test(await REACH(app)), 'nothing changed yet: ' + await REACH(app));
  await app.type(app.ew, '110'); assert(/This week only · Restore previous programme undoes it/.test(await REACH(app)), 'a load typed: ' + await REACH(app));
  await app.programme(); assert(/This week only/.test(await REACH(app)), 'and with the switch on'); await app.save();
  eq([await app.toast(), J(await later()) === J(was), (await app.week(8))[0].weight], ['Programme updated for this week', true, 110], 'saved');
  await app.pill(2); await app.edit(); await app.sheet('−'); assert(/This week onward/.test(await REACH(app)), 'sets the later weeks share: ' + await REACH(app));
  await app.programme(); await app.save();
  assert(/^Programme updated from this week on/.test(await app.toast()), await app.toast()); eq((await app.week(9))[1].sets, 2, 'they follow');
  await app.pill(1); await app.edit(); await app.pick('Face Pull'); assert(/This week onward/.test(await REACH(app)), 'a swap: ' + await REACH(app));
}));
serial('21: a working week says what it said', () => using({ seed: plan([lift('Bench Press', 2, 8, 185)]) }, async (app) => {
  await app.start(); await app.edit(); await app.type(app.ew, '190'); assert(/This week onward/.test(await REACH(app)), 'the switch');
  await app.programme(); await app.save(); eq(await app.toast(), 'Programme updated from this week on · keeps the climb', 'the toast');
}));
const list = (app) => app.page.$$eval('#runner-root .kt-r-pill', (a) => a.length);
serial('26: Add exercise saves what was changed on the lift first', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app) => {
  await app.start(); await app.edit(); await app.type(app.ew, '190'); await app.type(app.es, '4'); await app.add('Face Pull');
  await app.page.click('#runner-ex-edit-sheet button:text-is("✕")');
  const card = await app.raw('#runner-root .kt-r-card[onclick]');
  assert(/190lb/.test(card) && /4 sets × 8/.test(card), 'the first lift: ' + card.slice(0, 160)); eq(await list(app), 3, 'and the added one');
}));
serial('26: with the switch on both reach the programme; a refused save adds nothing', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app) => {
  await app.start(); await app.edit(); await app.pick('Cable Fly'); await app.programme(); await app.add('Face Pull');
  eq((await app.week(7)).map((r) => r.name), ['Cable Fly', 'Face Pull', 'Incline Press'], 'the programme');
  await app.page.click('#runner-ex-edit-sheet button:text-is("✕")');
  await app.edit(); await app.pick('Barbell Row'); await app.add('Barbell Row');
  assert(/already in today/.test(await app.toast()), 'the lift just picked: ' + await app.toast()); eq(await list(app), 3, 'not twice');
}));
serial('26: nothing changed, nothing saved: a set-by-set lift keeps its loads', () => using({ seed: plan([lift('Bench Press', 3, [3, 8, 8], 225, { weights: [225, 185, 185] })]) }, async (app) => {
  await app.start(); await app.edit(); await app.add('Face Pull'); await app.page.click('#runner-ex-edit-sheet button:text-is("✕")');
  await app.log(1); await app.skipRest(); eq([await app.weight(), await app.reps()], ['185', '8'], 'the second set');
}));
serial('27: the sheet\u2019s fields show what counts once they are left', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  const leave = () => p.click('#runner-ex-edit-sheet div:text-is("Edit Exercise")');
  await app.start(); await app.edit();
  const put = async (sel, v) => { await app.type(sel, v); await leave(); return app.val(sel); };
  eq([await put(app.es, ''), await put(app.es, '0'), await put(app.es, '99'), await put(app.es, '3')], ['1', '1', '20', '3'], 'sets');
  eq([await put(app.er, ''), await put(app.er, '0'), await put(app.er, '12')], ['8', '1', '12'], 'reps');
  eq([await put(app.ew, ''), await put(app.ew, '99999'), await put(app.ew, '187.5')], ['0', '5000', '187.5'], 'load');
  await app.type(app.es, '20'); await p.click('#runner-ex-edit-sheet input#runner-ex-sets-input + button'); eq(await app.val(app.es), '20', 'the + stops there');
}));
serial('27: in kg a typed load stays as typed', () => using({ seed: plan([BENCH()], { seed: { kt_unit_w: 'kg' } }) }, async (app, p) => {
  await app.start(); await app.edit(); await app.type(app.ew, '81.25'); await p.click('#runner-ex-edit-sheet div:text-is("Edit Exercise")'); eq(await app.val(app.ew), '81.25', 'the sheet');
  await p.click('#runner-ex-edit-sheet button:text-is("✕")'); await app.card();
}));
serial('28: one toast says what happened today and in the programme', () => using({ seed: plan([BENCH(), INCLINE(), lift('DB Lateral Raise', 2, 15, 20)]) }, async (app) => {
  await app.start(); await app.edit(); await app.programme(); await app.add('Face Pull');
  eq(await app.toast(), 'Face Pull added after Bench Press. Programme updated from this week on · keeps the climb', 'added');
  await app.sheet('Remove from today');
  eq(await app.toast(), 'Face Pull removed from today. Programme updated from this week on · keeps the climb', 'removed');
  assert(!(await app.week(6)).some((r) => r.name === 'Face Pull'), 'both reached the programme');
  await app.pill(3); await app.edit(); await app.sheet('Remove from today'); assert(/^DB Lateral Raise removed from today/.test(await app.toast()), 'the switch off');
  await app.pill(1); await app.edit(); await app.programme(); await app.add('DB Lateral Raise');
  eq(await app.toast(), 'DB Lateral Raise added after Bench Press. That lift is already on this day — the programme was not changed', 'back on today, in the programme all along');
}));
// A changed lift, then Add exercise, the switch on: two edits of the programme, and the toast told one of them.
const OFF = async (app, n) => { await app.pill(n); await app.edit(); await app.sheet('Remove from today'); await app.pill(1); await app.edit(); await app.programme(); };   // off today's list only: the programme keeps it
const NAMES = async (app, w) => (await app.week(w)).map((r) => r.name);
serial('28: the change refused and the added lift taken: the toast says both', () => using({ seed: plan([BENCH(), INCLINE(), lift('Face Pull', 2, 10, 40)]) }, async (app) => {
  await app.start(); await OFF(app, 3); await app.pick('Face Pull'); await app.add('Cable Fly');
  eq([await NAMES(app, 6), await NAMES(app, 7)], [['Bench Press', 'Incline Press', 'Face Pull', 'Cable Fly'], ['Bench Press', 'Incline Press', 'Face Pull', 'Cable Fly']], 'the programme');
  eq(await app.toast(), 'Cable Fly added after Face Pull. Programme updated from this week on, but not Bench Press: Face Pull is already on this day', 'the toast');
}));
serial('28: the change taken and the added lift refused: the toast says both', () => using({ seed: plan([BENCH(), INCLINE(), lift('Face Pull', 2, 10, 40)]) }, async (app) => {
  await app.start(); await OFF(app, 3); await app.type(app.ew, '190'); await app.add('Face Pull');
  eq([(await app.week(6)).map((r) => [r.name, r.weight]), await NAMES(app, 7)], [[['Bench Press', 190], ['Incline Press', 60], ['Face Pull', 40]], ['Bench Press', 'Incline Press', 'Face Pull']], 'the programme');
  eq(await app.toast(), 'Face Pull added after Bench Press. Programme updated from this week on, but not Face Pull: it is already on this day', 'the toast');
}));
serial('28: both refused: the programme was not changed', () => using({ seed: plan([BENCH(), INCLINE(), lift('Face Pull', 2, 10, 40), lift('Cable Fly', 2, 12, 30)]) }, async (app) => {
  await app.start(); const was = J(await app.get('kt_routine')); await OFF(app, 4); await app.programme(); await app.page.click('#runner-ex-edit-sheet button:text-is("\u2715")');
  await OFF(app, 3); await app.pick('Face Pull'); await app.add('Cable Fly');
  eq([await app.toast(), J(await app.get('kt_routine')) === was], ['Cable Fly added after Face Pull. That lift is already on this day \u2014 the programme was not changed', true], 'the toast, the programme');
}));
serial('28: in a deload week a changed load is that week\u2019s and the added lift goes on: the toast says which', () => using({ seed: plan((w) => [...dl('Bench Press')(w), INCLINE()], MIDDELOAD) }, async (app) => {
  await app.start(); await app.edit(); await app.type(app.ew, '110'); await app.programme(); await app.add('Face Pull');
  eq([(await app.week(8))[0].weight, (await app.week(9))[0].weight, await NAMES(app, 9)], [110, 180, ['Bench Press', 'Face Pull', 'Incline Press']], 'the programme');
  eq(await app.toast(), 'Face Pull added after Bench Press. Programme updated: Bench Press for this week, Face Pull from this week on', 'the toast');
}));
serial('28: both taken with one reach: said once', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app) => {
  await app.start(); await app.edit(); await app.type(app.ew, '190'); await app.programme(); await app.add('Face Pull');
  eq(await app.toast(), 'Face Pull added after Bench Press. Programme updated from this week on \u00b7 keeps the climb', 'the toast');
}));
serial('29: removing a logged set has an Undo that puts it back in its place', () => using({ seed: plan([lift('Bench Press', 3, 8, 185), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await app.skipRest(); await app.type(app.W, '190'); await app.type(app.N, '6'); await p.click('#runner-root .kt-rpe-chip:text-is("10")'); await app.log(2);
  const rows = await app.rows(); eq(rows, ['185 × 8', '190 × 6', '190 × 8'], 'three sets');
  await p.click('#runner-root .kt-lr:nth-child(2) .kt-lr-act'); await p.click('#runner-root .kt-lr button:text-is("Remove")');
  eq(await app.rows(), ['185 × 8', '190 × 8'], 'removed'); await app.undo();
  eq([await app.rows(), await app.face()], [rows, ['DONE', 'Bench Press']], 'back, and the card is done again');
  await app.btn('← Today'); await app.answer('Save & finish early');
  const e = (await app.get('kt_sessions'))[0].exercises[0]; eq([e.sets, e.weightLog, e.reps, e.rpeLog], [3, [185, 190, 190], [8, 6, 8], [8, 10, 10]], 'as it was filed');
}));
serial('29: after its Undo the steppers read what they read', () => using({ seed: plan([lift('Bench Press', 4, 8, 185), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await app.skipRest(); await app.type(app.W, '200'); await app.log(1); await app.skipRest(); await app.type(app.W, '205'); await app.type(app.N, '5');
  await p.click('#runner-root .kt-lr:nth-child(1) .kt-lr-act'); await p.click('#runner-root .kt-lr button:text-is("Remove")'); await app.undo();
  eq([await app.rows(), await app.face(), await app.weight(), await app.reps()], [['185 × 8', '200 × 8'], ['LOGGING', 'Bench Press'], '205', '5'], 'back');
}));
serial('29: removing a lift has an Undo: its place, sets, pair and numbers', () => using({ seed: plan([lift('Bench Press', 3, 8, 185, { ss: true }), lift('Barbell Row', 3, 10, 135), RAISE()]) }, async (app, p) => {
  await app.start(); await app.log(2); await app.skipRest(); await app.pill(2); await app.card(); await app.type(app.W, '140');
  await app.edit(); await app.sheet('Remove from today'); await app.answer('Remove'); eq(await list(app), 2, 'removed');
  await app.undo(); eq([await list(app), await app.face(), await app.rows()], [3, ['READY', 'Barbell Row'], ['135 × 10']], 'back in its place with its set');
  await app.card(); eq(await app.weight(), '140', 'the stepper'); await p.click('#runner-root .kt-eng-done'); await app.skipRest();
  eq(await app.face(), ['LOGGING', 'Bench Press'], 'and its pair'); await app.log(1); eq(await app.face(), ['LOGGING', 'Barbell Row'], 'both ways');
}));
serial('29: no Undo when the programme changed too; one when it did not', () => using({ seed: plan([BENCH(), INCLINE(), RAISE()]) }, async (app) => {
  const undo = () => app.has('#toast.show .kt-toast-undo');
  await app.start(); await app.pill(2); await app.edit(); await app.programme(); await app.sheet('Remove from today'); eq(await undo(), false, 'the programme changed');
  await app.pill(1); await app.edit(); await app.add('Face Pull'); await app.sheet('Remove from today'); eq(await undo(), true, 'only today');
}));

// ── 24, 25. The card\u2019s own fields ────────────────────────────────────────────
serial('24: an emptied field keeps its number, and shows it again once left', () => using({ seed: plan([lift('Bench Press', 4, 8, 185), INCLINE()]) }, async (app, p) => {
  const leave = () => p.evaluate(() => document.activeElement.blur());
  await app.start(); await app.card();
  await app.type(app.W, ''); await leave(); eq(await app.weight(), '185', 'the load'); await app.type(app.N, ''); await leave(); eq(await app.reps(), '8', 'the reps');
  await app.type(app.W, ''); await p.$eval('#runner-root .kt-eng-done', (b) => b.click()); eq(await app.rows(), ['185 × 8'], 'Log set with the load empty');
  await app.skipRest(); await app.type(app.N, ''); await p.$eval('#runner-root .kt-eng-done', (b) => b.click()); eq((await app.rows())[1], '185 × 8', 'with the reps empty');
  await app.skipRest(); await app.type(app.W, '0'); await leave(); eq(await app.weight(), '0', 'a typed 0'); await app.log(1); eq((await app.rows())[2], '0 × 8', 'counts');
  await app.skipRest(); await app.type(app.W, '9999'); await leave(); eq(await app.weight(), '5000', 'over the top');
}));
serial('24: in kg a typed load stays as typed', () => using({ seed: plan([BENCH()], { seed: { kt_unit_w: 'kg' } }) }, async (app, p) => {
  await app.start(); await app.card(); await app.type(app.W, '81.25'); await p.evaluate(() => document.activeElement.blur()); eq(await app.weight(), '81.25', 'the field');
}));
serial('25: a redraw from elsewhere leaves the field being typed in alone', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.card(); await app.type(app.W, '19'); await p.evaluate(() => render()); await p.keyboard.type('0');
  eq(await app.weight(), '190', 'the load'); await p.evaluate(() => render()); eq(await p.evaluate(() => document.activeElement.classList.contains('kt-step-input')), true, 'the keys stay');
  await app.type(app.N, '1'); await p.evaluate(() => render()); await p.keyboard.type('2'); eq(await app.reps(), '12', 'the reps');
  await p.click('#runner-root .kt-rpe-chip:text-is("9")'); eq(await p.$eval('#runner-root .kt-rpe-chip.on', (e) => e.textContent), '9', 'a tap elsewhere on the card still shows');
  await app.log(1); eq(await app.rows(), ['190 × 12'], 'filed');
}));
// ── 30. Rest alerts ──────────────────────────────────────────────────────────
const DENIED = NATIVE_TIMER + `; Capacitor.Plugins.LocalNotifications = { checkPermissions: () => Promise.resolve({ display: 'denied' }), requestPermissions: () => Promise.resolve({ display: 'denied' }), schedule: () => Promise.resolve(), cancel: () => Promise.resolve(), getPending: () => Promise.resolve({ notifications: [] }) };`;
serial('30: Rest alerts are off comes after the set\u2019s Undo, once', () => using({ native: true, init: DENIED, seed: plan([lift('Bench Press', 4, 8, 185)]) }, async (app) => {
  await app.start(); await app.log(1); await app.wait(600);
  assert(/^Set 1 logged/.test(await app.toast()) && await app.has('#toast .kt-toast-undo'), 'the Undo stands: ' + await app.toast());
  await app.wait(6300); assert(/^Rest alerts are off/.test(await app.toast()), 'then it comes: ' + await app.toast());
  await app.wait(2600); await app.log(1); await app.wait(7500); assert(!/Rest alerts/.test(await app.toast()), 'and not again');
}));
serial('30: Rest alerts are off never takes the place of a refusal just shown', () => using({ native: true, init: DENIED, seed: plan([lift('Overhead Press', 4, 8, 115), INCLINE()]) }, async (app) => {
  await app.start(); await app.log(1); await app.skipRest();
  await app.pill(2); await app.edit(); await app.pick('Overhead Press');
  const said = await app.toast(); assert(/already in today/.test(said), 'the refusal: ' + said);
  await app.wait(1500); eq(await app.toast(), said, 'a second and a half later');
  await app.wait(3000); assert(/^Rest alerts are off/.test(await app.toast()), 'then it comes: ' + await app.toast());
}));

// ── 31 to 35. Ways in, names, the watch ──────────────────────────────────────
const START = (p) => p.evaluate(() => { switchTab('settings'); window._trovoOpen('trovo://start'); });
const ways = (app) => app.page.evaluate(() => ({ tab: currentTab, sub: logSubTab, sheet: !!document.getElementById('sessionOverviewOverlay'), runner: !!document.querySelector('#runner-root .kt-r-card'), done: !!document.querySelector('#screen .kt-session-done') }));
serial('31: the widget\u2019s START on a day already logged opens Log on the day, no second workout', () => using({ seed: plan([BENCH()], { seed: { kt_sessions: J([session(0, { 'Bench Press': [[185, 8]] })]) } }) }, async (app, p) => {
  await START(p); await app.wait(500);
  eq(await ways(app), { tab: 'log', sub: 'workout', sheet: false, runner: false, done: true }, 'where it lands');
  // the log deleted on its day: START is back, and the link opens the sheet
  await p.evaluate(() => { switchTab('progress'); openCalDay(todayISO()); }); await p.click('#calDayOverlay [onclick*="deleteSession("]'); if (await app.ask()) await p.click('.kt-close-sheet button[id$="ok"]');
  eq((await app.get('kt_sessions')).length, 0, 'deleted'); await START(p); await app.wait(500);
  const w = await ways(app); eq([w.tab, w.sheet, w.done], ['log', true, false], 'the sheet before START');
}));
serial('31: another day\u2019s log stops nothing, and a workout under way is resumed', () => using({ seed: plan([BENCH()], { seed: { kt_sessions: J([session(0, { Squat: [[185, 8]] }, { type: 'Legs' }), session(-1, { 'Bench Press': [[185, 8]] })]) } }) }, async (app, p) => {
  await START(p); await app.wait(500); eq((await ways(app)).sheet, true, 'the sheet'); await p.click('#sessionOverviewOverlay [onclick*="openDeckRunner()"]');
  await app.log(1); await START(p); await app.wait(500);
  const w = await ways(app); eq([w.sheet, w.runner, await app.rows()], [false, true, ['185 × 8']], 'the same workout');
}));
const heads = (app) => app.page.$$eval('#runner-ex-picker-list > div', (a) => a.map((e) => e.textContent.trim()).filter(Boolean));
const picker = async (app) => { await app.start(); await app.edit(); await app.page.click('#runner-ex-edit-sheet [onclick*="_openRunnerExPicker()"]'); };
const create = async (app, name) => { await app.page.fill('#runner-ex-picker-q', name); await app.page.click('#runner-ex-picker-list button:has-text("Create")'); return (await app.get('kt_custom_ex')).map((e) => [e.name, e.cat]); };
serial('32: the picker\u2019s day section reads the day\u2019s own name, on Legs2 too, where a new lift is one for the legs', () => using({ seed: plan([lift('Leg Press', 2, 10, 200), INCLINE()], { slot: 'Legs2', edit: (r) => { r.dayNames = { Legs2: 'Lower B' }; } }) }, async (app) => {
  await picker(app); const h = await heads(app); eq(h[0], 'Lower B day', 'the section: ' + J(h));
  eq(await create(app, 'Sissy Squat Xx'), [['Sissy Squat Xx', 'Legs']], 'filed');
}));
serial('32: on a day outside the four a new lift goes where the sheet\u2019s lift is, and the section with it', () => using({ seed: plan([lift('Barbell Row', 2, 10, 100), lift('My Own Thing', 2, 10, 60)], { slot: 'Day6', edit: (r) => { r.dayNames = { Day6: 'Weekend day' }; } }) }, async (app, p) => {
  await picker(app); const h = await heads(app); eq(h[0], 'Weekend day', 'the section: ' + J(h)); assert(await app.has('#runner-ex-picker-list div:text-is("Weekend day") + button[data-n="Pull Up"]'), 'its lifts');
  eq(await create(app, 'Seal Row Xx'), [['Seal Row Xx', 'Pull']], 'from a pull lift');
  await p.click('#runner-ex-edit-sheet button:text-is("\u2715")'); await app.pill(2); await app.edit(); await p.click('#runner-ex-edit-sheet [onclick*="_openRunnerExPicker()"]');
  eq((await create(app, 'Odd Lift Xx'))[1], ['Odd Lift Xx', 'Push'], 'from a lift nobody knows');
}));
serial('32: the stock days read as before, and the swap picker marks what is already in today', () => using({ seed: plan([lift('Barbell Bench Press', 2, 8, 185), lift('Cable Fly', 2, 10, 60)]) }, async (app, p) => {
  await picker(app); eq((await heads(app))[0], 'Push day', 'the section');
  const mark = (n) => p.$$eval('#runner-ex-picker-list button[data-n="' + n + '"]', (a) => a.map((e) => /IN TODAY/.test(e.textContent)));
  eq([(await mark('Cable Fly'))[0], (await mark('Barbell Bench Press'))[0], (await mark('Dips'))[0]], [true, false, false], 'the swap picker');
  await p.click('#runner-ex-picker-list button[data-n="Dips"]'); await p.click('#runner-ex-edit-sheet [onclick*="_openRunnerExPicker()"]');
  eq([(await mark('Cable Fly'))[0], (await mark('Barbell Bench Press'))[0], (await mark('Dips'))[0]], [true, false, false], 'with another picked, its own lift can be taken back');
  await p.click('#runner-ex-picker-list button[data-n="Barbell Bench Press"]'); await app.sheet('+ Add exercise after');
  eq([(await mark('Cable Fly'))[0], (await mark('Barbell Bench Press'))[0], (await mark('Dips'))[0]], [true, true, false], 'the add picker');
}));
const names = (p, sel) => p.$$eval(sel, (a) => a.map((e) => e.getAttribute('aria-label')));
serial('33: every button and field of the card and the sheet has a name', () => using({ seed: plan([lift('Bench Press', 4, 8, 185), lift('Farmer\u0027s "Walk"', 1, 10, 60)]) }, async (app, p) => {
  await app.start(); await app.log(1); await app.skipRest();
  eq(await names(p, '#runner-root .kt-step-row > *'), ['Less weight', 'Weight in lb', 'More weight', 'Fewer reps', 'Reps', 'More reps'], 'the card');
  eq(await p.$$eval('#runner-root .kt-r-pill', (a) => a.map((e) => [e.getAttribute('aria-label'), e.getAttribute('aria-current')])), [['Bench Press, 1 of 4 sets', 'true'], ['Farmer\u0027s "Walk", 0 of 1 set', null]], 'the pills');
  await p.click('#runner-root .kt-lr-act'); eq(await names(p, '#runner-root .kt-lr button'), ['Save set 1', 'Cancel', 'Remove set 1'], 'the row edit'); await p.click('#runner-root .kt-lr button[aria-label="Cancel"]');
  await app.edit(); eq(await names(p, '#runner-ex-edit-sheet button[onclick*="Step"]'), ['Fewer sets', 'More sets', 'Fewer reps', 'More reps', 'Less weight', 'More weight'], 'the sheet');
  eq(await names(p, '#runner-ex-edit-sheet button[onclick="closeRunnerExEdit()"]'), ['Close'], 'its close');
}));
serial('33: in kg, and past the plan', () => using({ seed: plan([lift('Bench Press', 1, 8, 185)], { seed: { kt_unit_w: 'kg' } }) }, async (app, p) => {
  await app.start(); await app.log(1); await app.btn('+1 set'); eq((await names(p, '#runner-root .kt-step-row > *'))[1], 'Weight in kg', 'the field');
  await app.log(1); eq(await names(p, '#runner-root .kt-r-pill'), ['Bench Press, 2 sets'], 'the pill');
}));
for (const [what, o] of [['', {}], [' in Lime', { theme: 'dark' }], [' under the native bar', { shell: 'tabs' }]]) {
  serial('34: a toast over the Edit sheet leaves Save Changes free' + what, () => using({ native: !!o.shell, shell: o.shell, seed: plan([BENCH()], { seed: { kt_theme: o.theme || 'heavyweight' } }) }, async (app, p) => {
    await app.start(); await app.edit(); await app.sheet('Remove from today'); await app.wait(500);
    const g = await p.evaluate(() => { const r = (e) => { const b = e.getBoundingClientRect(); return [Math.round(b.top), Math.round(b.bottom)]; }; const b = [...document.querySelectorAll('#runner-ex-edit-sheet button')].find((e) => /Save Changes/.test(e.textContent)); return { toast: r(document.getElementById('toast')), on: document.getElementById('toast').classList.contains('show'), save: r(b) }; });
    assert(g.on && g.toast[0] >= 8 && g.toast[0] <= 40 && g.toast[1] < g.save[0], 'it stands at the top: ' + J(g));
  }));
}
// What the watch sends after a set: its reps per lift, and the load of the set just logged.
const wrist = (p, reps, weights) => p.evaluate(([reps, weights]) => { window.__mock.listeners.filter((l) => l.name === 'watchLive').forEach((l) => l.fn({ json: JSON.stringify({ dayName: 'Push', slot: 'Push', startedAt: runnerSession.startedAt, reps, weights: weights || {} }) })); }, [reps, weights]);
const TOP = () => lift('Bench Press', 3, [3, 8, 6], 225, { weights: [225, 185, 175] });
serial('35: after a set from the watch the phone stands at the next set\u2019s own load and reps', () => using({ native: true, seed: plan([TOP(), INCLINE()]) }, async (app, p) => {
  await app.start(); await wrist(p, { 'Bench Press': [3] }, { 'Bench Press': 225 });
  eq(await app.rows(), ['225 × 3'], 'the set'); await p.click('#runner-root [onclick*="_takeOverPhone()"]');
  eq([await app.weight(), await app.reps()], ['185', '8'], 'the second set'); await app.log(1); eq(await app.rows(), ['225 × 3', '185 × 8'], 'logged here');
  await app.skipRest(); eq([await app.weight(), await app.reps()], ['175', '6'], 'the third');
}));
serial('35: an older watch that names no load, and a plain lift, keep what they had', () => using({ native: true, seed: plan([TOP(), INCLINE()]) }, async (app, p) => {
  await app.start(); await wrist(p, { 'Bench Press': [3, 8] }); await p.click('#runner-root [onclick*="_takeOverPhone()"]');
  eq([await app.weight(), await app.reps()], ['175', '6'], 'the third set');
  await app.card(); await wrist(p, { 'Bench Press': [3, 8], 'Incline Press': [10] }, { 'Incline Press': 65 }); await p.click('#runner-root [onclick*="_takeOverPhone()"]');
  eq([await app.weight(), await app.reps(), await app.rows()], ['65', '10', ['65 × 10']], 'a load changed on the wrist stays');
}));
serial('35: a row removed takes its own watch mark along, and Undo brings it back', () => using({ native: true, seed: plan([lift('Bench Press', 5, 8, 185), INCLINE()]) }, async (app, p) => {
  const marks = () => p.$$eval('#runner-root .kt-lr-act', (a) => a.map((e) => /\u231a/.test(e.textContent)));
  await app.start(); await app.log(2); await wrist(p, { 'Bench Press': [8, 8, 7] }); eq(await marks(), [false, false, true], 'the third is the watch\u2019s');
  await p.click('#runner-root .kt-lr:nth-child(1) .kt-lr-act'); await p.click('#runner-root .kt-lr button:text-is("Remove")'); eq([await marks(), await app.rows()], [[false, true], ['185 × 8', '185 × 7']], 'the first removed');
  await app.undo(); eq(await marks(), [false, false, true], 'and back');
  await p.click('#runner-root .kt-lr:nth-child(3) .kt-lr-act'); await p.click('#runner-root .kt-lr button:text-is("Remove")'); eq(await marks(), [false, false], 'its own removed');
}));

// ── What the two checks of these repairs left open ───────────────────────────
const PAIRS = (app) => app.page.evaluate(() => runnerSession.exercises.map((e) => e.name + (e.ss ? ' +' : '')));
const LIFT3 = () => [BENCH(), INCLINE(), RAISE()];
const SMALL = (w, h) => ({ viewport: { width: w, height: h }, hasTouch: true, isMobile: true });
const LARGER = async (app) => { await app.page.evaluate(() => { applyDynamicType(1.25); render(); }); };
serial('36: a lift added after one just paired goes in after the pair, which stays', () => using({ seed: plan(LIFT3()) }, async (app, p) => {
  await app.start(); await app.edit(); await app.sheet('Superset with'); await p.click('#runner-ex-edit-sheet button:has-text("Lateral Raise")'); await app.programme(); await app.add('Face Pull');
  eq(await PAIRS(app), ['Bench Press +', 'Lateral Raise', 'Face Pull', 'Incline Press'], 'today');
  assert(/^Face Pull added after Lateral Raise/.test(await app.toast()), 'the toast says where: ' + await app.toast());
  const w = await app.week(6), at = (n) => w.findIndex((r) => r.name === n); assert(at('Face Pull') === at('Lateral Raise') + 1, 'and in the programme: ' + J(w.map((r) => r.name)));
}));
serial('36: added after the second half of a pair, or after a lift with none, nothing else changes', () => using({ seed: plan([lift('Bench Press', 2, 8, 185, { isMain: true, ss: true }), INCLINE(), RAISE()]) }, async (app) => {
  await app.start(); await app.pill(2); await app.edit(); await app.add('Face Pull');
  eq(await PAIRS(app), ['Bench Press +', 'Incline Press', 'Face Pull', 'Lateral Raise'], 'after the partner');
  await app.page.click('#runner-ex-edit-sheet button:text-is("\u2715")'); await app.pill(4); await app.edit(); await app.add('Cable Fly');
  eq(await PAIRS(app), ['Bench Press +', 'Incline Press', 'Face Pull', 'Lateral Raise', 'Cable Fly'], 'after a lift alone');
}));
serial('37: the Undo of a removed lift says so when the lift is back by then', () => using({ seed: plan([BENCH(), INCLINE(), lift('Cable Fly', 2, 9, 70)]) }, async (app) => {
  await app.start(); await app.pill(3); await app.log(1); await app.skipRest(); await app.edit(); await app.sheet('Remove from today'); await app.answer('Remove');
  await app.pill(2); await app.edit(); await app.pick('Cable Fly'); await app.page.evaluate(() => { window.__undo = _toastUndoFn; }); await app.save();
  await app.page.evaluate(() => window.__undo());
  eq(await PAIRS(app), ['Bench Press', 'Cable Fly'], 'the list'); eq(await app.toast(), 'Cable Fly is back in today\u2019s session already. Its removed sets were not put back.', 'the toast');
}));
serial('38: an extra set taken back leaves the lift finished, with its way on', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.log(2); await app.btn('+1 set'); await app.log(1); eq((await app.rows()).length, 3, 'three sets');
  await app.undo(); eq([await app.face(), (await app.rows()).length, await app.hasBtn('Next exercise \u2192')], [['DONE', 'Bench Press'], 2, true], 'by the toast');
  await app.btn('+1 set'); await app.log(1); await app.skipRest(); await p.click('#runner-root .kt-lr:nth-child(3) .kt-lr-act'); await p.click('#runner-root .kt-lr button:text-is("Remove")');
  eq([await app.face(), (await app.rows()).length], [['DONE', 'Bench Press'], 2], 'by its row');
}));
serial('38: a planned set taken back is logged again', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app) => {
  await app.start(); await app.log(2); await app.undo(); eq([await app.face(), (await app.rows()).length], [['LOGGING', 'Bench Press'], 1], 'the last planned one');
}));
serial('39: NEXT UP names the lift the button goes to', () => using({ seed: plan(LIFT3()) }, async (app) => {
  const up = () => app.page.evaluate(() => { const e = document.querySelector('#runner-root .kt-r-card-next-name'); return e ? e.textContent : null; });
  await app.start(); eq(await up(), 'Incline Press', 'in order');
  await app.pill(2); await app.log(2); await app.pill(1); eq([await app.face(), await up()], [['READY', 'Bench Press'], 'Lateral Raise'], 'the next one is done');
  await app.pill(3); await app.log(2); await app.pill(1); eq(await up(), null, 'nothing after it is left');
}));
serial('39: Skip opens the lift that NEXT UP names, past the finished ones', () => using({ seed: plan([...LIFT3(), lift('Face Pull', 1, 12, 30)]) }, async (app) => {
  const up = () => app.page.evaluate(() => { const e = document.querySelector('#runner-root .kt-r-card-next-name'); return e ? e.textContent : null; });
  const skip = async () => { const said = await up(); await app.btn('Skip \u2192'); return [said, await app.face()]; };
  await app.start(); eq(await skip(), ['Incline Press', ['READY', 'Incline Press']], 'nothing done: card by card');
  await app.log(2); await app.pill(1); eq(await skip(), ['Lateral Raise', ['READY', 'Lateral Raise']], 'the next one is done');
  await app.log(2); await app.pill(1); eq(await skip(), ['Face Pull', ['READY', 'Face Pull']], 'the next two are done');
  await app.btn('Skip \u2192'); eq((await app.ask()).t, 'Skip Face Pull and finish?', 'the last card asks'); await app.answer('Cancel');
  await app.log(1); await app.pill(1); eq(await skip(), [null, ['DONE', 'Incline Press']], 'nothing after it is left: the next card, no question');
}));
serial('39: in a superset whose second half is done, Skip goes past it as NEXT UP says', () => using({ seed: plan([lift('Bench Press', 2, 8, 185, { ss: true }), lift('Barbell Row', 1, 10, 135), RAISE()]) }, async (app) => {
  await app.start(); await app.pill(2); await app.log(1); await app.pill(1);
  if (await app.logging()) await app.card();
  eq(await app.raw('#runner-root .kt-r-card-next-name'), 'Lateral Raise', 'NEXT UP');
  await app.btn('Skip \u2192'); eq(await app.face(), ['READY', 'Lateral Raise'], 'Skip');
}));
serial('40: on the smallest phone with Larger Text a finished card keeps room for its sets', () => using({ page: SMALL(320, 568), seed: plan([lift('Bulgarian Split Squat With Dumbbells', 2, 10, 50), lift('Single Arm Cable Lateral Raise', 2, 12, 20), BENCH()]) }, async (app, p) => {
  await LARGER(app); await app.start(); await app.pill(3); await app.log(2);
  const m = await p.evaluate(() => { const q = (s) => document.querySelector('#runner-root ' + s), l = q('.kt-done-left span'); return { left: !!l, lines: Math.round(l.getBoundingClientRect().height / (parseFloat(getComputedStyle(l).lineHeight) * 1.25)), room: q('.kt-done-scroll').clientHeight, sees: q('.kt-done-scroll').scrollHeight }; });
  assert(m.left && m.lines <= 2 && m.room >= 24, 'two lines at most, and the sets can be scrolled to: ' + J(m));
}));
for (const theme of ['heavyweight', 'dark']) serial('40: on the smallest phone the line of what is not done names a lift, and takes no room for it: ' + theme, () => using({ page: SMALL(320, 568), seed: plan(LIFT3(), { seed: { kt_theme: theme } }) }, async (app, p) => {
  await app.start(); await app.pill(3); await app.log(2);
  const m = await p.evaluate(() => {
    const q = (s) => document.querySelector('#runner-root .kt-r-card[onclick] ' + s), l = q('.kt-done-left span'), b = l.getBoundingClientRect(), t = l.firstChild, at = t.data.indexOf('Bench'), g = document.createRange();
    g.setStart(t, at); g.setEnd(t, at + 5); const w = g.getBoundingClientRect(), k = q('.kt-done-btn').getBoundingClientRect(), f = q('.kt-done-foot');
    return { text: t.data, named: w.top >= b.top - 1 && w.bottom <= b.bottom + 1 && w.right <= b.right + 1, line: Math.round(b.height), button: Math.round(k.height), beside: b.right <= k.left };
  });
  assert(m.named && m.beside && m.line <= m.button, 'the first name begins in sight, beside the button and no higher: ' + J(m));
}));
serial('41: a long name never pushes the next load off the resting card', () => using({ page: SMALL(402, 874), seed: plan([lift('Bulgarian Split Squat With Dumbbells', 2, 10, 50, { ss: true }), lift('Bench Press', 2, 8, 185, { isMain: true })]) }, async (app, p) => {
  await LARGER(app); await app.start(); await app.log(1); await p.click('#runner-root .kt-eng-done');
  const m = await p.evaluate(() => {
    const card = document.querySelector('#runner-root .kt-r-card[onclick]').getBoundingClientRect();
    const line = Array.from(document.querySelectorAll('#runner-root .kt-rest *')).find((e) => /^UP NEXT/.test(e.textContent) && e.nextElementSibling && !e.nextElementSibling.classList.contains('nm') && /\u00d7/.test(e.nextElementSibling.textContent));
    const a = line.getBoundingClientRect(), b = line.nextElementSibling.getBoundingClientRect(), set = Array.from(line.querySelectorAll('span')).pop() || line;
    return { text: line.textContent, load: line.nextElementSibling.textContent, high: Math.round(a.height), under: Math.round(b.bottom - card.bottom), out: Math.round(set.getBoundingClientRect().right - card.right) };
  });
  eq([m.text, m.load], ['UP NEXT \u00b7 Bulgarian Split Squat With Dumbbells \u00b7 SET 2', '50 lb \u00d7 10'], 'what it says');
  assert(m.under < 0 && m.high < 24 && m.out < 0, 'on one line, all of it inside the card: ' + J(m));
}));
// How a text reads on its card: the contrast after every opacity over it, and its face.
const reads = (p, sel) => p.$eval(sel, (e) => {
  const c = e.closest('.kt-r-card'), g = document.createElement('canvas').getContext('2d', { willReadFrequently: true });
  const rgb = (v) => { g.clearRect(0, 0, 1, 1); g.fillStyle = v; g.fillRect(0, 0, 1, 1); return Array.from(g.getImageData(0, 0, 1, 1).data); };
  const bg = rgb(getComputedStyle(c).backgroundColor), ink = rgb(getComputedStyle(e).color);
  let a = ink[3] / 255; for (let x = e; x !== c; x = x.parentElement) a *= parseFloat(getComputedStyle(x).opacity);
  const lum = (v) => v.map((x) => x / 255).map((x) => (x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4))).reduce((t, x, i) => t + x * [0.2126, 0.7152, 0.0722][i], 0);
  const l = [lum(bg.slice(0, 3)), lum([0, 1, 2].map((i) => ink[i] * a + bg[i] * (1 - a)))].sort((x, y) => y - x);
  return { contrast: Math.round((l[0] + 0.05) / (l[1] + 0.05) * 10) / 10, solid: bg[3] === 255, face: getComputedStyle(e).fontFamily.split(',')[0].replace(/["']/g, ''), weight: getComputedStyle(e).fontWeight };
});
for (const [theme, face, weight] of [['heavyweight', 'Archivo', '700'], ['dark', 'JetBrains Mono', '400']]) serial('41: the line of the rest that says what comes next can be read, alone and in a superset: ' + theme, () => using({ page: SMALL(430, 932), seed: plan([lift('Bench Press', 2, 8, 185, { ss: true }), INCLINE(), lift('Face Pull', 2, 12, 30)], { seed: { kt_theme: theme } }) }, async (app, p) => {
  const L = '#runner-root .kt-r-card[onclick] .kt-rest-next .lbl', bad = [];
  const look = async (want) => { const text = await app.raw(L), r = await reads(p, L); if (text !== want || !r.solid || r.contrast < 4.5 || r.face !== face || r.weight !== weight) bad.push(text + ': ' + J(r)); };
  await app.start(); await app.log(2); await look('UP NEXT \u00b7 Bench Press \u00b7 SET 2');
  await app.skipRest(); await app.pill(3); await app.log(1); await look('UP NEXT \u00b7 SET 2');
  assert(!bad.length, bad.join('\n        '));
}));
serial('42: a change to a lift the programme does not have that day says so', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app) => {
  await app.start(); await app.edit(); await app.pick('Dips'); await app.type(app.ew, '50'); await app.save(); const was = J(await app.get('kt_routine'));
  await app.edit(); await app.programme(); await app.type(app.ew, '60'); await app.save();
  eq([await app.toast(), J(await app.get('kt_routine')) === was], ['Dips is not in the programme on this day \u2014 the programme was not changed', true], 'alone');
  await app.edit(); await app.programme(); await app.type(app.ew, '70'); await app.add('Cable Fly');
  eq(await app.toast(), 'Cable Fly added after Dips. Programme updated from this week on, but not Dips: it is not in the programme on this day', 'with a lift added');
}));
serial('43: a long message stays long enough to be read, a short one goes as before', () => using({ seed: plan([BENCH()]) }, async (app) => {
  const at = (msg, ms) => app.page.evaluate(([msg, ms]) => new Promise((r) => { showToast(msg); setTimeout(() => r(document.getElementById('toast').classList.contains('show')), ms); }), [msg, ms]);
  eq([await at('Set removed', 2600), await at('Face Pull added after Bench Press. Programme updated: Bench Press for this week, Face Pull from this week on', 4000)], [false, true], 'shown');
}));
serial('44: the Edit sheet\u2019s fields and the picker\u2019s back button have names', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.edit();
  eq(await p.evaluate(() => ['sets', 'reps', 'weight'].map((k) => document.getElementById('runner-ex-' + k + '-input').getAttribute('aria-label'))), ['Sets', 'Reps', 'Weight in lb'], 'the fields');
  await app.sheet('+ Add exercise after'); const back = await p.$('#runner-ex-edit-sheet button[aria-label="Back"]'); assert(back, 'the way back'); await back.click(); assert(await app.has(app.ew), 'goes back to the sheet');
}));
serial('45: "Leave workout?" right after a set: the message of the set lies over none of its buttons', () => using({ page: SMALL(390, 844), seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  for (const room of ['heavyweight', 'dark']) {
    await p.evaluate((r) => applyTheme(r), room);
    await app.start(); await app.log(1); await p.click('#runner-root [onclick*="confirmCloseRunner"]');
    const m = await p.evaluate(async () => {
      await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
      document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) { /* one that never ends */ } });
      const t = document.getElementById('toast'), b = Array.from(document.querySelectorAll('#kt-close-runner-sheet .kt-close-sheet-btn'));
      return { said: t.classList.contains('show') ? t.textContent : '', names: b.map((e) => e.textContent), under: b.filter((e) => { const r = e.getBoundingClientRect(), q = t.getBoundingClientRect(); return q.bottom > r.top && q.top < r.bottom; }).map((e) => e.textContent) };
    });
    assert(/^Set 1 logged/.test(m.said) && m.names.length === 3, room + ', the message is up and so is the question: ' + J(m));
    eq(m.under, [], room + ', buttons under the message');
    await p.click('#kt-close-runner-sheet [onclick*="discard"]');
  }
}));
// "Discard workout?" asked of the waiting workout, the widget opening that workout under the question, then yes: the workout
// went, but its emptied layer stayed over all of Log, which took no tap until the app was started again.
serial('46: a waiting workout discarded after the widget opened it leaves Log in reach; kept, it stays open', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  const look = () => p.evaluate(() => { const e = document.elementFromPoint(innerWidth / 2, innerHeight * 0.6); return [runnerOpen, _runnerInProgress(), getComputedStyle(document.getElementById('runner-root')).display !== 'none', !!(e && e.closest('#runner-root')), !!localStorage.getItem('kt_runner_draft')]; });
  for (const answer of ['Keep it', 'Discard workout']) {
    if (answer === 'Keep it') { await app.start(); await app.log(1); }
    await p.evaluate(() => { _flushRunnerDraft(); }); await relaunch(app); await p.click('.kt-resume-discard');
    await p.evaluate(() => { _handleDeepLink('trovo://start'); }); await app.wait(400);
    eq((await look()).slice(0, 2), [true, true], answer + ': the widget opened it under the question');
    await app.answer(answer); await app.wait(400);
    eq(await look(), answer === 'Keep it' ? [true, true, true, true, true] : [false, false, false, false, false], answer + ': open, under way, its layer there, over Log, its draft');
  }
  await app.start(); assert(await app.has('#runner-root .kt-r-card'), 'the next workout starts');
}));
