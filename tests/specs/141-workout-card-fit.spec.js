// fp-spec: self-shelled
// 141: the open workout card fits every phone and text size. What does not fit scrolls inside the card, the face's main
// action (Log set n; -15s, +30s and Skip; the button on DONE) always stands whole on the card, a number in a stepper is
// never clipped, and the reader keeps the place on the card over a repaint. Each case is a workout made by taps, on a
// phone with its clock and home bar: the insets are written into the page's text (WebKit has no override for env()). The
// screen is a phone's too, three pixels to a point, and the letters stand as a phone sets them: headless Chromium on Linux
// puts each on a whole pixel unless told not to, whatever the screen, and the card's first line came out 5px too long.
// FP141_PAGE=<file> runs the cases on another page text, to show which fail on an older page; FP141_ONLY=<regex> runs
// some of them; FP141_ENGINE=webkit runs them in Playwright's WebKit: none of these is ever a pass of the spec.
// FP141_SHOTS=<folder> keeps a picture of every face looked at.
const ENGINE = process.env.FP141_ENGINE || '';
const pw = require('playwright'), launch = pw.chromium.launch.bind(pw.chromium);
pw.chromium.launch = (o) => (ENGINE && ENGINE !== 'chromium' ? pw[ENGINE].launch(o) : launch({ ...o, args: ['--font-render-hinting=none'] }));
const { boot, assert, run, SEED } = require('../lib/harness');

const PAGE = process.env.FP141_PAGE ? require('fs').readFileSync(process.env.FP141_PAGE, 'utf8') : null;
const ONLY = process.env.FP141_ONLY ? new RegExp(process.env.FP141_ONLY) : null;
const SHOTS = process.env.FP141_SHOTS || '';
if (SHOTS) require('fs').mkdirSync(SHOTS, { recursive: true });
if (PAGE || ONLY || ENGINE) { process.exitCode = 1; process.on('exit', () => console.error('  FP141_PAGE, FP141_ONLY or FP141_ENGINE is set: not a pass of spec 141')); }

// Two cases at a time: each starts its own browser.
const _lanes = [Promise.resolve(), Promise.resolve()];
let _n = 0;
function serial(name, fn) {
  if (ONLY && !ONLY.test(name)) return;
  const i = _n++ % _lanes.length, prev = _lanes[i];
  let done;
  _lanes[i] = new Promise((r) => { done = r; });
  run(name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const J = JSON.stringify;

// ── The programme ────────────────────────────────────────────────────────────
const isoOf = (d) => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
const day = (n) => { const d = new Date(); d.setHours(12, 0, 0, 0); d.setDate(d.getDate() + n); return isoOf(d); };
const dow = (new Date().getDay() + 6) % 7;
const lift = (name, sets, reps, weight, o) => Object.assign({ name, sets, reps, weight, rpe: 8 }, o || {});
const SHORT = () => [lift('Bench Press', 4, 8, 185, { isMain: true }), lift('Incline Press', 3, 10, 60), lift('Lateral Raise', 3, 15, 20)];
const LONG = () => [lift('Bulgarian Split Squat With Dumbbells', 4, 10, 50, { ss: true, isMain: true }), lift('Incline Dumbbell Press With Pause', 4, 10, 55), lift('Single Arm Cable Lateral Raise', 3, 12, 20)];
// Every day is a Push day with these lifts; the first one was logged light 8 days ago, so its first set is a record.
function plan(theme, exs, more) {
  const r = JSON.parse(SEED.kt_routine);
  r.weekPlan = Array(7).fill('Push');
  r.weeks.forEach((w) => {
    delete w.weekPlan; delete w.wkNote; w.runs = {}; w.sports = {};
    ['push', 'pull', 'legs', 'legs2', 'arms', 'day6', 'day7'].forEach((k) => { delete w[k]; });
    w.push = JSON.parse(J(exs));
  });
  return Object.assign({ kt_theme: theme, kt_routine: J(r), kt_week: '6', kt_week_monday: day(-dow), kt_prs: '{}', kt_weights: '{}', kt_runs: '[]', kt_sports: '[]',
    kt_sessions: J([{ id: 5, date: day(-8), type: 'Push', week: 5, note: '', prs: [], exercises: [{ name: exs[0].name, sets: 1, reps: [8], weight: 40, weightLog: [40], rpe: 8, rpeLog: [8] }] }]) }, more || {});
}

// ── The page ─────────────────────────────────────────────────────────────────
const INSETS = { 320: [20, 0], 360: [50, 34], 375: [20, 0], 390: [47, 34], 402: [62, 34], 430: [59, 34] };
const phone = (w) => (html) => (PAGE || html).replace(/env\(safe-area-inset-top(,\s*0(px)?)?\)/g, INSETS[w][0] + 'px').replace(/env\(safe-area-inset-bottom(,\s*0(px)?)?\)/g, INSETS[w][1] + 'px');
const R = '#runner-root ', CARD = R + '.kt-r-card[onclick] ';
async function open(w, h, opts) {
  const app = await boot(Object.assign({ html: phone(w), page: { viewport: { width: w, height: h }, hasTouch: true, isMobile: true, deviceScaleFactor: 3 } }, opts));
  const p = app.page;
  p.setDefaultTimeout(5000);
  await p.waitForFunction(() => !coachCardLoading);
  // The text size as the phone changes it: the page's own function, then a render.
  app.zoom = (z) => p.evaluate((z) => { applyDynamicType(z); render(); }, z);
  app.start = async () => { await p.click('#screen [onclick*="startTodaySession()"]'); await p.click('#sessionOverviewOverlay [onclick*="openDeckRunner()"]'); await p.waitForSelector(R + '.kt-r-card'); };
  // a tap on the card where nothing is: the space left of its first line
  app.card = () => p.evaluate(() => {
    const c = document.querySelector('#runner-root .kt-r-card[onclick]'), b = c.getBoundingClientRect(), at = document.elementFromPoint(b.left + 5, b.top + b.height / 2);
    if (!c.contains(at)) throw new Error('the card is covered there'); at.click();
  });
  app.face = () => p.evaluate(() => { const q = (s) => document.querySelector('#runner-root .kt-r-card[onclick] ' + s); return q('.kt-done') ? 'DONE' : q('.kt-rest') ? 'REST' : q('.kt-eng') ? 'LOGGING' : 'READY'; });
  // the row under edit, its fields and its buttons, on the card and over its foot (and inside the list that scrolls)
  app.rowWhole = () => p.evaluate(() => { const b = [...document.getElementById('kt-edit-w').parentNode.querySelectorAll('input,button')].map((x) => x.getBoundingClientRect()), e = { top: Math.min(...b.map((x) => x.top)), bottom: Math.max(...b.map((x) => x.bottom)) }, c = document.querySelector('#runner-root .kt-r-card[onclick]'), f = c.querySelector('.kt-r-foot.more,.kt-done-foot.more'), l = document.getElementById('kt-edit-w').closest('.kt-ledger'), own = /auto/.test(getComputedStyle(l).overflowY) && l.getBoundingClientRect(), low = own ? own.bottom : f ? f.getBoundingClientRect().top : c.getBoundingClientRect().bottom; return e.bottom <= low + 1 && e.top >= (own || c.getBoundingClientRect()).top - 1; });
  // Log set n and Skip as a finger does: what does not stand whole on the card is not tapped (Playwright would scroll to it)
  app.tap = (sel) => p.evaluate((sel) => { const e = document.querySelector(sel); if (!e) throw new Error('no ' + sel); e.click(); }, sel);
  app.log = () => app.tap(CARD + '.kt-eng-done');
  app.skip = () => app.tap(CARD + '.kt-rest-go');
  app.type = async (sel, v) => { await p.click(sel); await p.$eval(sel, (e) => e.select()); await p.keyboard.press('Backspace'); await p.keyboard.type(String(v)); };
  app.W = R + '.kt-step:not(.reps) input'; app.N = R + '.kt-step.reps input';
  return app;
}
async function using(w, h, opts, fn) {
  const app = await open(w, h, opts);
  try { await fn(app, app.page); assert(!app.errors.length, 'no page error: ' + app.errors.join(' | ')); } finally { await app.close(); }
}

// ── What a reader can reach on the card ──────────────────────────────────────
// cut: what stands outside the card, or outside the scrolling part's reach; more: how far the card scrolls; main: the
// face's main buttons that do not stand whole on the card; num: number fields with a clipped number; side: a sideways
// scroll; line: the hairline over the foot, or under the list of sets when it scrolls by itself; ell: first-line texts cut
// with an ellipsis; steps: the two steppers stand whole over the main action; head: how far the strip behind the clock
// lies over the header; order: on a card that does not scroll the main action stands over what follows it; small: what
// the card's sizes are scaled by; ready: what of READY's load, sets and plates is out of sight, and its way in.
const LOOK = () => {
  const zoom = parseFloat(document.documentElement.style.zoom) || 1;   // offsetHeight is a whole number: not exact enough over a long scroll
  document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) {} });
  const c = document.querySelector('#runner-root .kt-r-card[onclick]'), b = c.getBoundingClientRect(), o = { cut: [], more: 0, main: [], num: [], side: 0, line: false, ell: 0, order: '', ready: [] };
  const say = (e) => (e.getAttribute('aria-label') || (e.textContent || e.value || '').trim().slice(0, 24) || e.className);
  const scrolls = (e) => /auto|scroll/.test(getComputedStyle(e).overflowY) && getComputedStyle(e).display !== 'contents';
  const inside = (r, x) => r.top >= x.top - 1 && r.bottom <= x.bottom + 1 && r.left >= x.left - 1 && r.right <= x.right + 1;
  c.querySelectorAll('*').forEach((e) => {
    const r = e.getBoundingClientRect(); if (!r.width || !r.height) return;
    if (scrolls(e)) { o.more = Math.max(o.more, e.scrollHeight - e.clientHeight - (e.classList.contains('kt-ledger') ? 4 : 0));   // a row's own EDIT reaches a little under the list
      o.side = Math.max(o.side, e.scrollWidth - e.clientWidth); }
    let s = null; for (let a = e.parentElement; a && a !== c; a = a.parentElement) if (scrolls(a)) { s = a; break; }
    if (!s) { if (!inside(r, b)) o.cut.push(say(e)); return; }
    const x = s.getBoundingClientRect(), q = x.height / s.offsetHeight, k = Math.abs(q - 1) < .03 ? 1 : zoom, top = (r.top - x.top) / k + s.scrollTop, bot = (r.bottom - x.top) / k + s.scrollTop;
    if (top < -2 || bot > s.scrollHeight + 2 || r.left < x.left - 1 || r.right > x.right + 1) o.cut.push(say(e));
  });
  const main = [...c.querySelectorAll('.kt-eng-done,.kt-rest-adj,.kt-done-btn')];
  main.forEach((e) => {
    const r = e.getBoundingClientRect(), at = (x, y) => document.elementsFromPoint(x, y).find((n) => c.contains(n));
    if (!inside(r, b) || [[r.left + 6, r.top + r.height / 2], [r.right - 6, r.top + r.height / 2], [r.left + r.width / 2, r.top + 2], [r.left + r.width / 2, r.bottom - 2]].some((q) => { const n = at(q[0], q[1]); return !n || !e.contains(n); })) o.main.push(say(e));
  });
  c.querySelectorAll('.kt-step input').forEach((e) => { if (e.scrollWidth > e.clientWidth) o.num.push(e.value + ' ' + e.scrollWidth + '>' + e.clientWidth); });
  c.querySelectorAll('.kt-pr-hero').forEach((e) => {   // a record: on one line, whole, and no smaller than its room asks
    const g = document.createRange(), size = parseFloat(getComputedStyle(e).fontSize), own = e.closest('.kt-rest') ? Math.min(64, Math.max(44, .17 * innerWidth)) : Math.min(48, Math.max(36, .13 * innerWidth));
    g.selectNodeContents(e); const need = g.getBoundingClientRect().width, room = e.getBoundingClientRect().width;
    if (e.scrollWidth > e.clientWidth || need > room + 1 || e.offsetHeight > 1.5 * size) o.rec = 'cut or on two lines, ' + need.toFixed(0) + ' in ' + room.toFixed(0);
    else if (size < own - .6 && need < .95 * room) o.rec = size + 'px of ' + own + ', ' + need.toFixed(0) + ' wide in ' + room.toFixed(0);
  });
  c.querySelectorAll('.kt-r-card-top .kt-r-card-meta').forEach((e) => {
    const dots = getComputedStyle(e).textOverflow === 'ellipsis', was = e.style.textOverflow, g = document.createRange();
    e.style.textOverflow = 'clip'; g.selectNodeContents(e);   // WebKit measures a cut text as cut
    const need = g.getBoundingClientRect().width, room = e.getBoundingClientRect().width, by = need - room; e.style.textOverflow = was;
    if (by > 0.1) o.first = ' (' + say(e) + ': ' + need.toFixed(1) + ' in ' + room.toFixed(1) + ', --r-big ' + c.style.getPropertyValue('--r-big') + ', --r-meta ' + c.style.getPropertyValue('--r-meta') + ')';
    o.ell = Math.max(o.ell, by > 0 && dots ? Math.max(1, Math.round(by * 10) / 10) : by > 0.1 ? by : 0);
  });
  const st = c.querySelector('.kt-eng-row'), box = st && [...c.querySelectorAll('*')].find((e) => scrolls(e) && e.contains(st));   // the steppers, before a scroll
  o.steps = !box || st.getBoundingClientRect().bottom <= box.getBoundingClientRect().bottom + 1;
  o.line = [...c.querySelectorAll('.more')].some((f) => parseFloat(getComputedStyle(f)[f.classList.contains('kt-ledger') ? 'borderBottomWidth' : 'borderTopWidth']) > 0);
  // the strip behind the clock, by a box of its height: the engines differ in the unit of a zoomed page's numbers
  const m = document.createElement('div'); m.style.cssText = 'position:fixed;top:0;left:0;width:1px;height:' + getComputedStyle(document.body, '::before').height; document.body.appendChild(m);
  o.head = Math.round((m.getBoundingClientRect().bottom - document.querySelector('.kt-r-back').getBoundingClientRect().top) * 10) / 10; m.remove();
  const act = c.querySelector('.kt-eng .kt-r-foot,.kt-rest .kt-r-foot,.kt-eng-done,.kt-rest-controls');
  if (act && !c.querySelector('.over')) c.querySelectorAll(c.querySelector('.kt-eng') ? '.kt-eng-logall,.kt-rpe-row' : '.kt-ledger,.kt-rest-next').forEach((e) => { if (e.getBoundingClientRect().top < act.getBoundingClientRect().bottom - 1) o.order = say(e) + ' stands over the main action'; });
  const face = c.querySelector('.kt-eng:not(.over),.kt-rest:not(.over)');
  // (before the first set the face may stand in the card's own bottom padding: 'cut' holds the card's edge)
  if (face && face.scrollHeight > face.clientHeight + (c.querySelector('.kt-ledger') ? 3 : parseFloat(getComputedStyle(c).paddingBottom))) o.order = 'the face runs ' + (face.scrollHeight - face.clientHeight) + 'px past its foot, into the card\u2019s edge';
  o.small = ['--r-big', '--r-small'].map((v) => c.style.getPropertyValue(v)).join('');
  const hint = c.querySelector('.kt-r-card-hint');
  if (hint) {
    const sc = c.querySelector('.kt-r-target').parentNode.getBoundingClientRect(), g = document.createRange(), lines = (e) => { g.selectNodeContents(e); return g.getClientRects().length; };
    c.querySelectorAll('.kt-r-target,.kt-r-target-sets,.kt-r-target-plate').forEach((e) => { const q = e.getBoundingClientRect(); if (q.bottom > sc.bottom + 1.5) o.ready.push(e.className); });
    const skip = c.querySelector('.kt-r-skip-ex'), nx = c.querySelector('.kt-r-card-next'), text = (e) => { g.selectNodeContents(e); return g.getBoundingClientRect(); }; o.way = '';
    if (lines(hint) > 1 || lines(skip) > 1) o.way = 'the way in or Skip breaks into lines';
    else if (nx) { const air = text(nx.firstElementChild).left - text(skip).right; if (air < 8) o.way = 'only ' + air.toFixed(1) + 'px between Skip and NEXT UP'; }
  }
  return o;
};
// One face, looked at: nothing cut, the main action whole, no number clipped, no sideways scroll; where the card scrolls
// the hairline says so. o.fits: it must not scroll at all.
async function look(app, tag, bad, o) {
  o = o || {};
  const r = await app.page.evaluate(LOOK), fail = [];
  if (SHOTS) await app.page.screenshot({ path: SHOTS + '/' + tag.replace(/[^\w.]+/g, '-') + '.png' });
  if (r.cut.length) fail.push('cut: ' + r.cut.slice(0, 3).join(', '));
  if (r.main.length) fail.push('main action not whole: ' + r.main.join(', '));
  if (r.num.length) fail.push('number clipped: ' + r.num.join(', '));
  if (r.rec) fail.push('the record: ' + r.rec);
  if (r.side > 1) fail.push('scrolls sideways by ' + r.side);
  if (o.fits && r.more > 1) fail.push('scrolls by ' + r.more);
  if (!o.small && r.ell > 0.1) fail.push('first line cut by ' + r.ell + (r.first || ''));
  if (o.steps && !r.steps) fail.push('the steppers stand off the card');
  if (r.head > 0.5) fail.push('the strip behind the clock lies ' + r.head + 'px over the header');
  if (r.order) fail.push(r.order);
  if (r.way) fail.push(r.way);
  if (o.seen) r.ready.filter((c) => o.seen === 'all' || c === 'kt-r-target').forEach((c) => fail.push(c + ' out of sight'));
  if (o.full && r.small) fail.push('at the standard size the card is scaled: ' + r.small);
  if (r.more > 1 && !r.line) fail.push('scrolls by ' + r.more + ' with nothing that says so');
  if (process.env.FP141_TELL) console.log('    ' + tag + ' ' + J(r));
  if (fail.length) bad.push(tag + ': ' + fail.join('; '));
}
const none = (bad) => assert(!bad.length, bad.length + ' faces: ' + bad.join(' | '));   // on one line: GitHub shows a failure's first

// ── 1, 2. Every face on every phone ──────────────────────────────────────────
// One workout per phone, room and names; at each face the text size is switched under the open card.
async function tour(app, base, w, h, long) {
  const bad = [], big = w >= 390 && h >= 844 && !long;
  const both = async (face, o) => {
    for (const z of [1.25, 1]) { await app.zoom(z); await look(app, base + ' ' + z + ' ' + face, bad, { seen: !long && w >= 375 && (w >= 390 ? 'all' : 'load'), full: z === 1, small: w < 375, steps: /^LOGGING/.test(face) && !/open/.test(face) && !long && (w >= 390 || (w === 375 && z === 1)), fits: !!(o && o.fits && big) }); }
  };
  await app.start(); await both('READY');
  await app.card(); await both('LOGGING', { fits: true });
  for (let n = 1; n <= 3; n++) {
    await app.log(); if (long) { await both('PARTNER ' + n); await app.log(); }
    assert(await app.face() === 'REST', base + ': a rest after set ' + n);
    await both('REST ' + n, { fits: n === 1 }); await app.skip(); await both('LOGGING after ' + n, { fits: n === 1 });
  }
  await app.tap(CARD + '.kt-ledger .kt-lr:nth-child(2) .kt-lr-act');
  if (!(await app.rowWhole())) bad.push(base + ': the row just opened does not stand whole on the card');
  await both('LOGGING, row 2 open');
  await app.tap(CARD + '.kt-ledger button[aria-label="Cancel"]');
  await app.log(); if (long) await app.log(); await app.page.waitForTimeout(20);
  await both('last ' + (await app.face()));
  none(bad);
}
for (const [w, h] of [[375, 667], [390, 844], [402, 874]]) for (const theme of ['heavyweight', 'dark']) for (const long of [false, true]) {
  const base = w + ' ' + theme + (long ? ' long' : '');
  serial('1: ' + base + ': nothing cut, the main action whole' + (w >= 390 && !long ? ', an ordinary lift without a scroll' : ''), () => using(w, h, { seed: plan(theme, long ? LONG() : SHORT()) }, (app) => tour(app, base, w, h, long)));
}
serial('1: 320 heavyweight, as well as it goes', () => using(320, 568, { seed: plan('heavyweight', SHORT()) }, (app) => tour(app, '320 heavyweight', 320, 568, false)));
// READY with a heavy load, a coach's cues and a long name after it.
for (const [w, h] of [[375, 667], [390, 844], [402, 874]]) for (const theme of ['heavyweight', 'dark']) serial('1: ' + w + ' ' + theme + ', READY: the load' + (w >= 390 ? ', the sets and the plates' : '') + ' in sight, the way in on one line', () => using(w, h, { native: true, shell: 'tabs63', seed: plan(theme, [lift('Overhead Press', 4, 8, 162.5, { isMain: true }), lift('Incline Dumbbell Press With Pause', 3, 10, 60)]) }, async (app) => {
  const bad = [];
  await app.start();
  for (const z of [1.25, 1.1, 1]) { await app.zoom(z); await look(app, w + ' ' + theme + ' READY ' + z, bad, { seen: w >= 390 ? 'all' : 'load', full: z === 1 }); }
  none(bad);
}));
// A next lift with a short name is no wider than its eyebrow: NEXT UP still stands clear of Skip.
for (const theme of ['heavyweight', 'dark']) serial('1: 390 ' + theme + ', READY with a short name after it: NEXT UP stands clear of Skip', () => using(390, 844, { native: true, shell: 'tabs63', seed: plan(theme, [lift('Back Squat', 3, 5, 205, { isMain: true }), lift('Dips', 3, 12, 0)]) }, async (app) => {
  const bad = [];
  await app.start(); for (const z of [1.25, 1]) { await app.zoom(z); await look(app, '390 ' + theme + ' READY, Dips next ' + z, bad, { seen: 'all', full: z === 1 }); }
  none(bad);
}));
// The fullest face before a set: a warm-up of two lines and the offer of more, after an easy last time at today's load.
for (const [w, h] of [[390, 844], [402, 874]]) for (const shell of ['', 'tabs63']) serial('1: ' + w + ' dark' + (shell && ' ' + shell) + ', the offer to try more before set 1: nothing scrolls, Log set 1 in its place', () => using(w, h, Object.assign(shell ? { native: true, shell } : {}, { seed: plan('dark', SHORT(), { kt_sessions: J([{ id: 5, date: day(-8), type: 'Push', week: 5, note: '', prs: [], exercises: [{ name: 'Bench Press', sets: 4, reps: [8, 8, 8, 8], weight: 185, weightLog: [185, 185, 185, 185], rpe: 7, rpeLog: [7, 7, 7, 7] }] }]) }) }), async (app, p) => {
  const bad = [];
  await app.start(); await app.card();
  for (const z of [1, 1.1, 1.25, 1]) {   // 390 at 125% scrolls: its action is pinned under the steppers
    const fits = z < 1.25 || w > 390;
    await app.zoom(z); await look(app, w + ' ' + (shell || 'web') + ' TRY ' + z, bad, { fits, full: z === 1, steps: true }); if (!fits) continue;
    const o = await p.evaluate(() => ['.kt-warmup', '.kt-eng-row', '.kt-overload', '.kt-eng-done', '.kt-eng-logall', '.kt-rpe-row'].map((s) => Math.round(document.querySelector('#runner-root .kt-r-card[onclick] ' + s).getBoundingClientRect().top)));
    if (o.some((y, i) => i && y <= o[i - 1])) bad.push(z + ' out of their order (warm-up, steppers, TRY, Log set 1, Log all, effort): ' + o.join(' '));
  }
  none(bad);
}));
// Four sets at the standard size: the effort can be tapped before each, and Log set n moves by no more than a row.
for (const [w, h] of [[390, 844], [402, 874]]) for (const theme of ['heavyweight', 'dark']) serial('1: ' + w + ' ' + theme + ', four sets at the standard size: the effort chips stay under Log set n, which stays put', () => using(w, h, { seed: plan(theme, SHORT()) }, async (app, p) => {
  const bad = []; let was = null;
  await app.start(); await app.card();
  for (let n = 1; n <= 4; n++) {
    const o = await p.evaluate(() => {
      document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) {} });   // the card comes in from 8px below its place
      const q = (s) => document.querySelector('#runner-root .kt-r-card[onclick] ' + s).getBoundingClientRect();
      return { log: q('.kt-eng-done').top, miss: [...document.querySelectorAll('#runner-root .kt-r-card[onclick] .kt-rpe-chip')].filter((e) => { const r = e.getBoundingClientRect(); return !e.contains(document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2)) || !e.contains(document.elementFromPoint(r.left + r.width / 2, r.bottom - 2)); }).length };
    });
    if (o.miss) bad.push('before set ' + n + ' ' + o.miss + ' of 5 chips cannot be tapped');
    if (was !== null && Math.abs(o.log - was) > 48) bad.push('Log set ' + n + ' stands ' + Math.round(o.log - was) + 'px from Log set ' + (n - 1));
    was = o.log;
    if (n < 4) { await app.log(); await app.skip(); }
  }
  none(bad);
}));
// Where the card scrolls with sets done, they go under the effort chips, not only under the steppers.
serial('1: 360, two sets done: the effort chips stand on the card, the sets under them', () => using(360, 780, { seed: plan('heavyweight', SHORT()) }, async (app, p) => {
  await app.start(); await app.card(); for (let n = 1; n <= 2; n++) { await app.log(); await app.skip(); }
  const o = await p.evaluate(() => { const q = (s) => document.querySelector('#runner-root .kt-r-card[onclick] ' + s).getBoundingClientRect(); return { chips: q('.kt-rpe-row').bottom, sets: q('.kt-ledger').top, foot: q('.kt-r-foot').top, over: !!document.querySelector('#runner-root .over') }; });
  assert(o.over, 'the card scrolls here'); assert(o.chips <= o.foot + 1 && o.sets >= o.chips - 1, 'chips to ' + o.chips + ', the foot at ' + o.foot + ', the sets at ' + o.sets);
}));
// Six sets and a row edit: the sets done go under the steppers, and a row opened stays where the finger is.
serial('1: 390 dark, six sets of a lift: the steppers stay on the card, a row opens where it was tapped', () => using(390, 844, { seed: plan('dark', [lift('Bench Press', 6, 8, 185, { isMain: true })]) }, async (app, p) => {
  const bad = [];
  await app.start(); await app.card();
  const top = () => p.$eval(CARD + '.kt-ledger .kt-lr:first-child', (e) => Math.round(e.getBoundingClientRect().top - document.querySelector('#runner-root .kt-eng-row').getBoundingClientRect().top));
  for (let n = 1; n <= 5; n++) {
    await app.log(); await app.skip();
    for (const z of [1.25, 1]) {
      await app.zoom(z); await look(app, 'six sets ' + z + ' after ' + n, bad, { steps: true });
      const was = await top(); await app.tap(CARD + '.kt-lr-act'); const now = await top();
      if (!(await app.rowWhole())) bad.push(z + ' after ' + n + ': the row just opened does not stand whole');
      if ((was < 0) !== (now < 0)) bad.push(z + ' after ' + n + ': the sets jumped to the other side of the steppers under the finger');
      await look(app, 'six sets ' + z + ' after ' + n + ', row 1 open', bad); await app.tap(CARD + '.kt-ledger button[aria-label="Cancel"]');
    }
  }
  none(bad);
}));
// The phone changes the text size while the app is away: no render, and the card still fits.
serial('2: Larger Text switched on and off under an open card, without a repaint', () => using(390, 844, { seed: plan('heavyweight', SHORT()) }, async (app, p) => {
  const bad = [];
  await app.start(); await app.card();
  for (const z of [1.25, 1.1, 1]) { await p.evaluate((z) => applyDynamicType(z), z); await p.waitForTimeout(80); await look(app, 'size ' + z, bad, { fits: true, full: z === 1 }); }
  none(bad);
  assert(await p.evaluate(() => { const c = document.querySelector('#runner-root .kt-r-card[onclick]'); return !c.style.length && !c.querySelector('.over,.more'); }), 'at the standard size nothing is left of it');
}));
// The wrist logs: the phone's card mirrors, with sets enough to fill it.
serial('1: 375, the wrist\u2019s card with four sets', () => using(375, 667, { native: true, shell: 'none', seed: plan('heavyweight', [lift('Bench Press', 6, 8, 185, { isMain: true })]) }, async (app, p) => {
  const bad = [];
  await app.start();
  await p.evaluate(() => { window.__mock.listeners.filter((l) => l.name === 'watchLive').forEach((l) => l.fn({ json: JSON.stringify({ dayName: 'Push', slot: 'Push', startedAt: runnerSession.startedAt, reps: { 'Bench Press': [8, 8, 8, 8] }, weights: { 'Bench Press': 185 } }) })); });
  for (const z of [1.25, 1]) {
    await app.zoom(z); await look(app, 'wrist ' + z, bad);
    const w = await p.evaluate(() => { const c = document.querySelector('#runner-root .kt-r-card[onclick]').getBoundingClientRect(), b = document.querySelector('#runner-root [onclick*="_takeOverPhone()"]').getBoundingClientRect(); return b.bottom <= c.bottom && b.top >= c.top; });
    if (!w) bad.push('wrist ' + z + ': TAKE OVER ON PHONE is off the card');
  }
  none(bad);
}));
for (const [w, h] of [[375, 667], [390, 844]]) serial('6: ' + w + ' under the native tab bar', () => using(w, h, { native: true, shell: 'tabs63', seed: plan('heavyweight', SHORT()) }, (app) => tour(app, w + ' tabs63', w, h, false)));

// ── 3. The number in a stepper ───────────────────────────────────────────────
for (const [w, h, theme, unit] of [[320, 568, 'heavyweight', 'lb'], [375, 667, 'dark', 'kg'], [390, 844, 'heavyweight', 'kg'], [402, 874, 'dark', 'lb']])
  serial('3: ' + w + ' ' + theme + ', ' + unit + ': a number is never clipped, typed or stepped to', () => using(w, h, { seed: plan(theme, SHORT(), { kt_unit_w: unit }) }, async (app) => {
    const bad = [];
    await app.start(); await app.card();
    for (const z of [1.25, 1]) {
      await app.zoom(z);
      for (const v of ['185', '1005', '102.5', '97.75']) {
        await app.type(app.W, v); await look(app, w + ' ' + z + ' typed ' + v, bad, { small: w < 375 });
        const f = await app.page.$eval(app.W, (e) => parseFloat(getComputedStyle(e).fontSize)); if (f < 26) bad.push(v + ' is only ' + f + 'px');
        await app.tap(R + '.kt-step.reps button:last-child'); await look(app, w + ' ' + z + ' painted ' + v, bad, { small: w < 375 });
      }
      await app.type(app.N, '20'); await look(app, w + ' ' + z + ' 20 reps', bad, { small: w < 375 });
      await app.type(app.W, '185'); const back = await app.page.$eval(app.W, (e) => e.style.fontSize);
      if (w >= 390 && back) bad.push(z + ': 185 stays at ' + back + ' after a longer number');
    }
    none(bad);
  }));

// A typed load can need a second line for its plates, or none at all, without a repaint.
// The middle of a finished card is as wide as what stands in it: a long record ran out of the card at both ends, ".02.5 \u00d7 1".
for (const [w, h] of [[320, 568], [375, 667], [390, 844], [402, 874]]) for (const theme of ['heavyweight', 'dark']) serial('4: ' + w + ' ' + theme + ': a long record on the finished card stands whole', async () => {
  const bad = [];
  for (const load of [102.5, 1002.5]) await using(w, h, { seed: plan(theme, [lift('Bench Press', 1, 12, load, { isMain: true }), lift('Incline Press', 3, 10, 60)]) }, async (app) => {
    await app.start(); await app.card(); await app.log(); assert(await app.face() === 'DONE' && await app.page.$(CARD + '.kt-pr-hero'), 'finished, with a record');
    for (const z of [1.25, 1.12, 1]) { await app.zoom(z); await look(app, w + ' ' + theme + ' ' + load + ' ' + z + ' DONE', bad, { small: true }); }
  });
  none(bad);
});
serial('3: the plate line grows and goes while a load is typed, and the card still fits', () => using(390, 844, { seed: plan('dark', SHORT()) }, async (app) => {
  const bad = [];
  await app.zoom(1.25); await app.start(); await app.card();
  for (const v of ['997.5', '20', '185']) { const o = { fits: v !== '997.5' };   // nine plates a side: may scroll
    await app.type(app.W, v); await look(app, 'typed ' + v, bad, o); await app.tap(R + '.kt-step.reps button:last-child'); await look(app, 'painted ' + v, bad, o); }
  none(bad);
}));

// ── 4. The place on the card ─────────────────────────────────────────────────
for (const theme of ['heavyweight', 'dark']) serial('4: ' + theme + ': the place on the card stays over a repaint and a rest tick, a field keeps the keys, a tap still turns the card', () => using(375, 667, { seed: plan(theme, SHORT()) }, async (app, p) => {
  const at = () => p.evaluate(() => { const c = document.querySelector('#runner-root .kt-r-card[onclick]'), s = [...c.querySelectorAll('*')].find((e) => /auto|scroll/.test(getComputedStyle(e).overflowY) && getComputedStyle(e).display !== 'contents' && e.scrollHeight > e.clientHeight + 1); return s ? Math.round(s.scrollTop) : -1; });
  const to = (n) => p.evaluate((n) => { const c = document.querySelector('#runner-root .kt-r-card[onclick]'), s = [...c.querySelectorAll('*')].find((e) => /auto|scroll/.test(getComputedStyle(e).overflowY) && getComputedStyle(e).display !== 'contents' && e.scrollHeight > e.clientHeight + 1); if (s) s.scrollTop = n; }, n);
  await app.zoom(1.25); await app.start(); await app.card();
  await to(40); assert(await at() === 40, 'LOGGING scrolls: ' + await at());
  await app.tap(CARD + '.kt-rpe-chip:last-child'); assert(await at() === 40, 'after a tap on an effort: ' + await at());
  await p.evaluate(() => render()); assert(await at() === 40, 'after a render from elsewhere: ' + await at());
  for (const z of [1.2, 1.25]) { await p.evaluate((z) => applyDynamicType(z), z); await p.waitForTimeout(80); assert(await at() >= 30 && await at() <= 40, 'after the text size went to ' + z + ': ' + await at()); }
  // the keys up over the load, typed into, and a render from elsewhere
  await app.type(app.W, '190'); const was = await at();
  await p.evaluate(() => render());
  const f = await p.evaluate(() => { const e = document.activeElement; return [e.getAttribute('aria-label'), e.value]; });
  assert(J(f) === J(['Weight in lb', '190']) && await at() === was, 'the field keeps the keys and its place: ' + J(f) + ', ' + await at() + ' for ' + was);
  await p.evaluate(() => document.activeElement.blur());
  await to(30); await app.card(); assert(await app.face() === 'READY', 'a tap on the card after a scroll: READY');
  await app.card(); assert(await app.face() === 'LOGGING' && await at() === 0, 'and back, from the top: ' + await app.face() + ' ' + await at());
  await app.log(); await to(36); assert(await at() === 36, 'REST scrolls: ' + await at());
  const big = await p.$eval(CARD + '.kt-rest-time', (e) => parseFloat(getComputedStyle(e).fontSize)); assert(big <= 56, 'on a short screen the clock beside a record is a side line: ' + big + 'px');
  const t = await p.$eval(CARD + '.kt-rest-time', (e) => e.textContent); await p.waitForFunction((t) => document.querySelector('#runner-root .kt-rest-time').textContent !== t, t); await p.waitForTimeout(1050);
  assert(await at() === 36, 'after two ticks: ' + await at());
  await p.evaluate(() => render()); assert(await at() === 36, 'REST after a render: ' + await at());
  // a row edited in a rest, with the keys up
  await app.tap(CARD + '.kt-lr-act'); assert(await app.rowWhole(), 'the row opened in a rest stands whole on the card');
  await app.type(CARD + '#kt-edit-w', '180'); const w2 = await at();
  await p.waitForTimeout(1050); await p.evaluate(() => render());
  assert(await p.evaluate(() => document.activeElement.id + ' ' + document.activeElement.value) === 'kt-edit-w 180' && await at() === w2, 'the row keeps the keys over a tick and a render, at ' + w2 + ': ' + await at());
}));
// The list of sets that scrolls by itself, at the standard size.
serial('4: 390, four sets logged: the list of sets keeps its place over a repaint, an effort and a row edit', () => using(390, 844, { seed: plan('dark', [lift('Bench Press', 6, 8, 185, { isMain: true })]) }, async (app, p) => {
  const at = () => p.$eval(CARD + '.kt-ledger', (e) => Math.round(e.scrollTop)), L = CARD + '.kt-ledger';
  await app.start(); await app.card(); for (let n = 1; n <= 4; n++) { await app.log(); await app.skip(); }
  await p.$eval(L, (e) => { e.scrollTop = 50; }); assert(await at() === 50, 'the list scrolls: ' + await at());
  await p.evaluate(() => render()); assert(await at() === 50, 'after a render: ' + await at());
  await app.tap(CARD + '.kt-rpe-chip:last-child'); assert(await at() === 50, 'after an effort: ' + await at());
  await app.tap(L + ' .kt-lr:nth-child(3) .kt-lr-act'); assert(await app.rowWhole(), 'the row opened stands whole in the list');
  await app.tap(L + ' button[aria-label="Cancel"]');
  await app.log(); assert(await app.face() === 'REST' && await at() === 0, 'another face starts at its top: ' + await at());
}));
// Where the row under edit makes the whole card scroll, Save and Cancel give the small list back: at the set just corrected.
for (const [w, h, z, face] of [[375, 667, 1, 'REST'], [390, 844, 1.25, 'LOGGING']]) serial('4: ' + w + ' dark ' + z + ' ' + face + ': a set corrected down the list is in sight after Save and after Cancel', () => using(w, h, { native: true, shell: 'tabs63', seed: plan('dark', [lift('Bench Press', 6, 8, 185, { isMain: true })]) }, async (app, p) => {
  const L = CARD + '.kt-ledger', bad = [];
  await app.zoom(z); await app.start(); await app.card();
  for (let n = 1; n <= 4; n++) { await app.log(); if (n < 4 || face === 'LOGGING') await app.skip(); }
  const row = () => p.evaluate(() => { const l = document.querySelector('#runner-root .kt-r-card[onclick] .kt-ledger'), e = l.children[3], r = e.getBoundingClientRect(), x = r.left + 12, on = (y) => e.contains(document.elementFromPoint(x, y)); return { own: /auto/.test(getComputedStyle(l).overflowY), seen: on(r.top + 4) && on(r.bottom - 4), text: e.textContent }; });
  for (const how of ['Cancel', 'Save']) {
    await p.$eval(L, (e) => { e.scrollTop = 999; });
    assert(J(await row()).startsWith('{"own":true,"seen":true'), 'before: the small list, at its end: ' + J(await row()));
    await app.tap(L + ' .kt-lr:last-child .kt-lr-act'); assert(await app.rowWhole(), 'the row opened stands whole'); assert(!(await row()).own, 'and the whole card scrolls');
    if (how === 'Save') await app.type(CARD + '#kt-edit-w', '180');
    await app.tap(L + ' button[aria-label^="' + how + '"]');
    const o = await row(); if (!o.own || !o.seen || (how === 'Save' && !/180/.test(o.text))) bad.push('after ' + how + ': ' + J(o));
  }
  none(bad);
}));
// The end of a workout with lifts left out: 'Not done: …' stands over the button, and the date it is filed on stays in sight.
// A finished card that fits keeps its size.
const DATE = (p) => p.evaluate(() => { const c = document.querySelector('#runner-root .kt-r-card[onclick]'), s = c.querySelector('.kt-done-scroll'), r = c.querySelector('#runner-date').getBoundingClientRect(), b = s.getBoundingClientRect(); return { seen: Math.round(Math.max(0, Math.min(r.bottom, b.bottom) - Math.max(r.top, b.top)) / r.height * 100), left: !!c.querySelector('.kt-done-left'), more: s.scrollHeight - s.clientHeight > 1, mark: Math.round(parseFloat(getComputedStyle(c.querySelector('.kt-done-check')).fontSize)), gap: getComputedStyle(s).rowGap }; });
for (const theme of ['heavyweight', 'dark']) serial('5: 430 ' + theme + ': the log date of a workout ended with lifts left out is in sight', async () => {
  const bad = [];
  for (const [what, exs, n, full] of [['short names', SHORT, 3, true], ['short names', SHORT, 4, false], ['long names', LONG, 4, false]]) {
    const list = exs().map((e, i) => (i === 2 ? Object.assign(e, { sets: n }) : Object.assign(e, { ss: false })));
    await using(430, 932, { native: true, shell: 'tabs65', seed: plan(theme, list) }, async (app, p) => {
      await app.start(); await p.$eval(R + '.kt-r-pill:nth-child(3)', (e) => e.click()); await app.card();
      await p.click(CARD + '.kt-eng-logall'); await p.click('.kt-close-sheet-btn:text-is("Log all")'); await p.waitForTimeout(300);
      const o = await DATE(p); if (!o.left || o.seen < 90 || (full && (o.more || o.mark !== 64))) bad.push(what + ', ' + n + ' sets: ' + J(o));
    });
  }
  none(bad);
});
// The last set taken away from its open row: the list stays at the sets that are left, not back at set 1.
for (const [w, h] of [[390, 844], [402, 874]]) serial('4: ' + w + ' dark 1.25 LOGGING: the last of five sets removed, and the one before it is in sight', () => using(w, h, { native: true, shell: 'tabs63', seed: plan('dark', [lift('Bench Press', 6, 8, 185, { isMain: true })]) }, async (app, p) => {
  const L = CARD + '.kt-ledger';
  await app.zoom(1.25); await app.start(); await app.card(); for (let n = 1; n <= 5; n++) { await app.log(); await app.skip(); }
  await p.$eval(L, (e) => { e.scrollTop = 999; });
  await app.tap(L + ' .kt-lr:last-child .kt-lr-act'); assert(await app.rowWhole(), 'the row opened stands whole'); await app.tap(L + ' button[aria-label^="Remove"]');
  const o = await p.$eval(L, (l) => { const e = l.lastElementChild, r = e.getBoundingClientRect(), on = (y) => e.contains(document.elementFromPoint(r.left + 12, y)); return { sets: l.children.length, more: l.scrollHeight - l.clientHeight, at: Math.round(l.scrollTop), seen: on(r.top + 4) && on(r.bottom - 4) }; });
  assert(o.sets === 4 && o.more > 1 && o.seen, J(o));
}));
// One set, one shape: a load stepped past the offer to try more takes the offer's line away, and + stays under the finger
// (it stood 34px lower after the second tap: the third one fell on the card and closed it).
const HIP = 'Barbell Hip Thrust With Long Pause';
for (const [w, h, z, name] of [[390, 844, 1.25, 'Bench Press'], [390, 844, 1, HIP], [390, 844, 1.25, HIP], [402, 874, 1.25, HIP]]) serial('4: ' + w + ' dark ' + z + ' ' + name + ': + tapped five times in one place, past the offer to try more', () => using(w, h, { seed: plan('dark', [lift(name, 4, 8, 185, { isMain: true }), lift('Incline Press', 3, 10, 60)], { kt_sessions: J([{ id: 5, date: day(-8), type: 'Push', week: 5, note: '', prs: [], exercises: [{ name, sets: 4, reps: [8, 8, 8, 8], weight: 185, weightLog: [185, 185, 185, 185], rpe: 7, rpeLog: [7, 7, 7, 7] }] }]) }) }, async (app, p) => {
  const at = () => p.evaluate(() => {
    document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) {} });
    const q = (s) => document.querySelector('#runner-root .kt-r-card[onclick] ' + s), e = q('.kt-step:not(.reps) .kt-step-btn:last-of-type'); if (!e) return { closed: true };
    const r = e.getBoundingClientRect(); return { x: r.left + r.width / 2, y: r.top + r.height / 2, offer: !!q('.kt-overload'), load: q('.kt-step:not(.reps) input').value };
  });
  await app.zoom(z); await app.start(); await app.card();
  const was = await at(), bad = []; assert(was.offer && was.load === '185', 'the offer stands on the card: ' + J(was));
  for (let n = 1; n <= 5; n++) {
    await p.touchscreen.tap(was.x, was.y); await p.waitForTimeout(80);
    const o = await at(); if (o.closed) { bad.push('tap ' + n + ' closed the card'); break; }
    if (o.load !== String(185 + 2.5 * n) || Math.abs(o.y - was.y) > 4) bad.push('after tap ' + n + ': ' + o.load + ', + stands ' + Math.round(o.y - was.y) + 'px from the finger');
  }
  none(bad); assert(!(await at()).offer, 'the offer is gone by now');
}));
