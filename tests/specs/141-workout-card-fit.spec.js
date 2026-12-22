// fp-spec: self-shelled
// 141: the open workout card fits every phone and text size. What does not fit scrolls inside the card, the face's main
// action (Log set n; -15s, +30s and Skip; the button on DONE) always stands whole on the card, a number in a stepper is
// never clipped, and the reader keeps the place on the card over a repaint. Each case is a workout made by taps.
// FP141_PAGE=<file> runs the cases on another page text, to show which fail on an older page; FP141_ONLY=<regex> runs
// some of them; FP141_ENGINE=webkit runs them in Playwright's WebKit: none of these is ever a pass of the spec.
// FP141_SHOTS=<folder> keeps a picture of every face looked at.
const ENGINE = process.env.FP141_ENGINE || '';
if (ENGINE) { const pw = require('playwright'); pw.chromium.launch = (o) => pw[ENGINE].launch(o); }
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
const R = '#runner-root ', CARD = R + '.kt-r-card[onclick] ';
async function open(w, h, opts) {
  const app = await boot(Object.assign(PAGE ? { html: PAGE } : {}, { page: { viewport: { width: w, height: h }, hasTouch: true, isMobile: true } }, opts));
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
  // the row under edit, its buttons too, on the card and over its foot
  app.rowWhole = () => p.evaluate(() => { const e = document.getElementById('kt-edit-w').parentNode.getBoundingClientRect(), c = document.querySelector('#runner-root .kt-r-card[onclick]'), f = c.querySelector('.more'), low = f ? f.getBoundingClientRect().top : c.getBoundingClientRect().bottom; return e.bottom <= low + 1 && e.top >= c.getBoundingClientRect().top; });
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
// scroll; line: the hairline over the foot; ell: first-line texts cut with an ellipsis;
// steps: the two steppers stand whole over the main action.
const LOOK = () => {
  const zoom = parseFloat(document.documentElement.style.zoom) || 1;   // offsetHeight is a whole number: not exact enough over a long scroll
  document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) {} });
  const c = document.querySelector('#runner-root .kt-r-card[onclick]'), b = c.getBoundingClientRect(), o = { cut: [], more: 0, main: [], num: [], side: 0, line: false, ell: 0 };
  const say = (e) => (e.getAttribute('aria-label') || (e.textContent || e.value || '').trim().slice(0, 24) || e.className);
  const scrolls = (e) => /auto|scroll/.test(getComputedStyle(e).overflowY) && getComputedStyle(e).display !== 'contents';
  const inside = (r, x) => r.top >= x.top - 1 && r.bottom <= x.bottom + 1 && r.left >= x.left - 1 && r.right <= x.right + 1;
  c.querySelectorAll('*').forEach((e) => {
    const r = e.getBoundingClientRect(); if (!r.width || !r.height) return;
    if (scrolls(e)) { o.more = Math.max(o.more, e.scrollHeight - e.clientHeight); o.side = Math.max(o.side, e.scrollWidth - e.clientWidth); }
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
  c.querySelectorAll('.kt-r-card-top .kt-r-card-meta').forEach((e) => {
    const dots = getComputedStyle(e).textOverflow === 'ellipsis', was = e.style.textOverflow, g = document.createRange();
    e.style.textOverflow = 'clip'; g.selectNodeContents(e);   // WebKit measures a cut text as cut
    const by = g.getBoundingClientRect().width - e.getBoundingClientRect().width; e.style.textOverflow = was;
    o.ell = Math.max(o.ell, by > 0 && dots ? Math.max(1, Math.round(by * 10) / 10) : by > 0.1 ? by : 0);
  });
  const st = c.querySelector('.kt-eng-row'), box = st && [...c.querySelectorAll('*')].find((e) => scrolls(e) && e.contains(st));   // the steppers, before a scroll
  o.steps = !box || st.getBoundingClientRect().bottom <= box.getBoundingClientRect().bottom + 1;
  const f = c.querySelector('.more'); o.line = !!f && parseFloat(getComputedStyle(f).borderTopWidth) > 0;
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
  if (r.side > 1) fail.push('scrolls sideways by ' + r.side);
  if (o.fits && r.more > 1) fail.push('scrolls by ' + r.more);
  if (!o.small && r.ell > 0.1) fail.push('first line cut by ' + r.ell);
  if (o.steps && !r.steps) fail.push('the steppers stand off the card');
  if (r.more > 1 && !o.ready && !r.line) fail.push('scrolls by ' + r.more + ' with nothing that says so');
  if (process.env.FP141_TELL) console.log('    ' + tag + ' ' + J(r));
  if (fail.length) bad.push(tag + ': ' + fail.join('; '));
}
const none = (bad) => assert(!bad.length, bad.length + ' faces:\n      ' + bad.join('\n      '));

// ── 1, 2. Every face on every phone ──────────────────────────────────────────
// One workout per phone, room and names; at each face the text size is switched under the open card.
async function tour(app, base, w, h, long) {
  const bad = [], big = w >= 390 && h >= 844 && !long;
  const both = async (face, o) => {
    for (const z of [1.25, 1]) { await app.zoom(z); await look(app, base + ' ' + z + ' ' + face, bad, { ready: face === 'READY', small: w < 375, steps: /^LOGGING/.test(face) && !/open/.test(face) && !long && (w >= 390 || (w === 375 && z === 1)), fits: !!(o && o.fits && big) }); }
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
  for (const z of [1.25, 1.1, 1]) { await p.evaluate((z) => applyDynamicType(z), z); await p.waitForTimeout(80); await look(app, 'size ' + z, bad, { fits: true }); }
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

// ── 4. The place on the card ─────────────────────────────────────────────────
for (const theme of ['heavyweight', 'dark']) serial('4: ' + theme + ': the place on the card stays over a repaint and a rest tick, a field keeps the keys, a tap still turns the card', () => using(375, 667, { seed: plan(theme, SHORT()) }, async (app, p) => {
  const at = () => p.evaluate(() => { const c = document.querySelector('#runner-root .kt-r-card[onclick]'), s = [...c.querySelectorAll('*')].find((e) => /auto|scroll/.test(getComputedStyle(e).overflowY) && getComputedStyle(e).display !== 'contents' && e.scrollHeight > e.clientHeight + 1); return s ? Math.round(s.scrollTop) : -1; });
  const to = (n) => p.evaluate((n) => { const c = document.querySelector('#runner-root .kt-r-card[onclick]'), s = [...c.querySelectorAll('*')].find((e) => /auto|scroll/.test(getComputedStyle(e).overflowY) && getComputedStyle(e).display !== 'contents' && e.scrollHeight > e.clientHeight + 1); if (s) s.scrollTop = n; }, n);
  await app.zoom(1.25); await app.start(); await app.card();
  await to(40); assert(await at() === 40, 'LOGGING scrolls: ' + await at());
  await app.tap(CARD + '.kt-rpe-chip:last-child'); assert(await at() === 40, 'after a tap on an effort: ' + await at());
  await p.evaluate(() => render()); assert(await at() === 40, 'after a render from elsewhere: ' + await at());
  // the keys up over the load, typed into, and a render from elsewhere
  await app.type(app.W, '190'); const was = await at();
  await p.evaluate(() => render());
  const f = await p.evaluate(() => { const e = document.activeElement; return [e.getAttribute('aria-label'), e.value]; });
  assert(J(f) === J(['Weight in lb', '190']) && await at() === was, 'the field keeps the keys and its place: ' + J(f) + ', ' + await at() + ' for ' + was);
  await p.evaluate(() => document.activeElement.blur());
  await to(30); await app.card(); assert(await app.face() === 'READY', 'a tap on the card after a scroll: READY');
  await app.card(); assert(await app.face() === 'LOGGING' && await at() === 0, 'and back, from the top: ' + await app.face() + ' ' + await at());
  await app.log(); await to(36); assert(await at() === 36, 'REST scrolls: ' + await at());
  const t = await p.$eval(CARD + '.kt-rest-time', (e) => e.textContent); await p.waitForFunction((t) => document.querySelector('#runner-root .kt-rest-time').textContent !== t, t); await p.waitForTimeout(1050);
  assert(await at() === 36, 'after two ticks: ' + await at());
  await p.evaluate(() => render()); assert(await at() === 36, 'REST after a render: ' + await at());
  // a row edited in a rest, with the keys up
  await app.tap(CARD + '.kt-lr-act'); assert(await app.rowWhole(), 'the row opened in a rest stands whole on the card');
  await app.type(CARD + '#kt-edit-w', '180'); const w2 = await at();
  await p.waitForTimeout(1050); await p.evaluate(() => render());
  assert(await p.evaluate(() => document.activeElement.id + ' ' + document.activeElement.value) === 'kt-edit-w 180' && await at() === w2, 'the row keeps the keys over a tick and a render, at ' + w2 + ': ' + await at());
}));
