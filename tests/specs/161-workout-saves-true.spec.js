// 161: the open workout files what its card shows, and says what it files. Each case is a flow the owner can make, by taps
// and typing, that went wrong on the page before it (web 20261227-6), with the neighbouring states that must stay as they
// were. The letters are the job's items.
// FP161_PAGE=<file> runs the cases on another page text, to show which fail on an older page; FP161_ONLY=<regex> runs
// some of them: neither is ever a pass of the spec.
const { assert } = require('../lib/harness');
const { serial, J, eq, day, lift, BENCH, INCLINE, plan, session, using } = require('../lib/workout')('161');

const R = '#runner-root ';
const relaunch = async (app) => { await app.wait(700); await app.page.reload({ waitUntil: 'load' }); await app.page.waitForFunction(() => typeof coachCardLoading !== 'undefined' && !coachCardLoading); };
const chip = (app, n) => app.page.click(R + '.kt-rpe-chip:text-is("' + n + '")');
// The newest workout filed: a lift's loads, reps and efforts.
const filed = async (app, name) => { const e = (await app.get('kt_sessions'))[0].exercises.find((x) => x.name === name); return [e.weightLog, e.reps, e.rpeLog]; };
const logAll = async (app) => { await app.page.click(R + '.kt-eng-logall'); const q = await app.ask(); await app.answer(/^Log the set/.test(q.t) ? 'Log set' : 'Log all'); return q; };
const finish = async (app) => { await app.btn('Finish session'); await app.page.waitForSelector('#completeSheetOverlay'); };
const complete = (app) => app.raw('#completeSheetOverlay');

// ── A. Log all ───────────────────────────────────────────────────────────────
// The effort chosen on the card was dropped for the plan's, and the question said "at the programmed weight" while the
// load on the stepper is what was filed.
serial('A: Log all files the effort chosen on the card, and its question says what it will file', () => using({ seed: plan([lift('Bench Press', 3, 8, 185, { isMain: true })]) }, async (app) => {
  await app.start(); await app.card(); await app.type(app.W, '190'); await chip(app, 9);
  const q = await logAll(app);
  await finish(app); eq(await filed(app, 'Bench Press'), [[190, 190, 190], [8, 8, 8], [9, 9, 9]], 'loads, reps and efforts filed');
  eq([q.t, q.b], ['Log all 3 sets at target?', 'Marks all 3 sets done: 190 lb \u00d7 8 each, at RPE 9.'], 'the question');
}));
serial('A: with nothing changed it files the plan, a load and reps of its own for each set too', () => using({ seed: plan([lift('Bench Press', 3, [3, 8, 8], 225, { isMain: true, weights: [225, 185, 185] })]) }, async (app) => {
  await app.start(); await app.card();
  eq((await logAll(app)).b, 'Marks all 3 sets done: 225 lb \u00d7 3, 185 lb \u00d7 8 and 185 lb \u00d7 8, at RPE 8.', 'the question');
  await finish(app); eq(await filed(app, 'Bench Press'), [[225, 185, 185], [3, 8, 8], [8, 8, 8]], 'loads, reps and efforts filed');
}));
serial('A: one set, a lift with the body alone, and kg', () => using({ seed: plan([lift('Pull Up', 1, 8, 0), lift('Bench Press', 2, 5, 220.5)], { seed: { kt_unit_w: 'kg' } }) }, async (app) => {
  await app.start(); await app.card();
  const one = await logAll(app); eq([one.t, one.b], ['Log the set at target?', 'Marks the set done: BW \u00d7 8, at RPE 8.'], 'one set');
  await app.wait(1500); await app.card(); eq((await logAll(app)).b, 'Marks all 2 sets done: 100 kg \u00d7 5 each, at RPE 8.', 'in kg');
}));

// ── B. A lift held for time counts seconds ───────────────────────────────────
serial('B: a plank is held for seconds on every face of the card, a press keeps its reps', () => using({ native: true, init: LOCK(), seed: plan([lift('Plank', 3, 45, 0), BENCH()]) }, async (app, p) => {
  await app.start();
  assert(/3 sets \u00d7 45 s(?!e)/.test(await app.raw(R + '.kt-r-target-sets')), 'READY: ' + await app.raw(R + '.kt-r-target-sets'));
  await app.card();
  eq(await p.evaluate(() => { const s = document.querySelector('#runner-root .kt-step.reps'); return [s.querySelector('.kt-step-lbl').textContent].concat([...s.querySelectorAll('[aria-label]')].map((e) => e.getAttribute('aria-label'))); }),
    ['SECONDS', 'Fewer seconds', 'Seconds', 'More seconds'], 'the second stepper');
  eq(await app.raw(R + '.kt-eng-target'), 'TARGET BW \u00d7 45 s', 'the target');
  assert(!/reps? left/.test(await app.raw(R + '.kt-eng')), 'no reps left in the tank of a plank: ' + await app.raw(R + '.kt-eng'));
  await app.log(1);
  assert(/^Set 1 logged \u00b7 BW \u00d7 45 s/.test(await app.toast()), 'the message: ' + await app.toast());
  eq(await app.rows(), ['BW \u00d7 45 s'], 'the row');
  assert(/BW \u00d7 45 s$/.test(await app.raw(R + '.kt-rest-next')), 'the rest: ' + await app.raw(R + '.kt-rest-next'));
  eq((await p.evaluate(() => window.__lock)).pop().detail, 'Bodyweight \u00d7 45 s', 'the Lock Screen');
  await app.skipRest(); await app.pill(2); await app.card();
  eq([await app.raw(R + '.kt-step.reps .kt-step-lbl'), await app.raw(R + '.kt-eng-target')], ['REPS', 'TARGET 185 \u00d7 8'], 'a press');
}));
function LOCK() { return `Capacitor.Plugins.TrovoTimer = { startTimer: (o) => { (window.__lock = window.__lock || []).push(o); return Promise.resolve(); }, endTimer: () => Promise.resolve() };`; }

// ── C. A correction that cannot be read ──────────────────────────────────────
serial('C: a set corrected to nothing readable stays open and says why; a real one is saved', () => using({ seed: plan([lift('Bench Press', 3, 8, 185, { isMain: true }), INCLINE()]) }, async (app, p) => {
  const load = R + '#kt-edit-w', reps = R + '#kt-edit-r', save = () => p.click(R + 'button[aria-label="Save set 1"]');
  await app.start(); await app.log(1); await p.click(R + '.kt-lr-act');
  await app.type(load, ''); await save();
  eq([await app.has(load), await app.toast()], [true, 'Type the load of set 1, or 0 for none'], 'an emptied load');
  await app.type(load, '190'); await app.type(reps, '0'); await save();
  eq([await app.has(load), await app.toast(), await app.val(load)], [true, 'Type the reps of set 1, 1 or more', '190'], 'no reps: what was typed stays');
  await app.type(reps, '7'); await save();
  eq([await app.has(load), await app.rows()], [false, ['190 \u00d7 7']], 'saved');
}));
serial('C: a set done with the body alone is corrected as before', () => using({ seed: plan([lift('Pull Up', 2, 8, 0), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await p.click(R + '.kt-lr-act'); await app.type(R + '#kt-edit-r', '6'); await p.click(R + 'button[aria-label="Save set 1"]');
  eq(await app.rows(), ['BW \u00d7 6'], 'saved');
}));

// ── D. Undo after a swap ─────────────────────────────────────────────────────
serial('D: the Undo of a set follows its lift through a swap', () => using({ seed: plan([lift('Bench Press', 3, 8, 185, { isMain: true }), INCLINE()]) }, async (app) => {
  await app.start(); await app.log(1); await app.skipRest(); await app.card(); await app.edit(); await app.pick('Face Pull'); await app.save();
  assert(/^Set 1 logged/.test(await app.toast()), 'the message still stands: ' + await app.toast());
  await app.undo(); eq([await app.toast(), await app.has(R + '.kt-lr')], ['Set removed', false], 'the set is gone');
}));
serial('D: and the Undo of Log all', () => using({ seed: plan([lift('Bench Press', 2, 8, 185, { isMain: true }), INCLINE()]) }, async (app) => {
  await app.start(); await app.card(); await logAll(app); await app.edit(); await app.pick('Face Pull'); await app.save();
  assert(/logged at target/.test(await app.toast()), 'the message still stands: ' + await app.toast());
  await app.undo(); eq([await app.toast(), await app.has(R + '.kt-lr'), await app.pct()], ['Log all undone', false, '0%'], 'its sets are gone');
}));

// ── E. The Coach's review and COMPLETE compare with the same workout ─────────
serial('E: with two workouts of the day a week ago, the review is given the one COMPLETE names', () => {
  // The one done at 18:00, and one done at 06:00 that was filed after it.
  const at = (h) => new Date(day(-7) + 'T' + h + ':00:00').getTime();
  const late = session(-7, { 'Bench Press': [[180, 8], [180, 8]] }, { id: at('18'), startedAt: at('18') });
  const early = session(-7, { 'Bench Press': [[95, 5], [95, 5]] }, { id: at('21'), startedAt: at('06') });
  return using({ seed: plan([BENCH()], { seed: { kt_sessions: J([early, late]) } }) }, async (app, p) => {
    await app.start(); await app.log(1); await app.skipRest(); await app.log(1); await finish(app);
    assert(/Vs last Push\+3%/.test(await complete(app)), 'COMPLETE stands against the later one: ' + (await complete(app)).slice(0, 260));
    const said = await p.evaluate(() => _debriefPrompt(getSessions()[0]).split('\n').find((l) => /^Previous Push/.test(l)));
    assert(/180/.test(said) && !/95/.test(said), 'the review too: ' + said);
  });
});

// ── F. ABOVE THE PLAN ────────────────────────────────────────────────────────
serial('F: the heading ABOVE THE PLAN goes with its last button', () => using({ seed: plan([lift('Bench Press', 1, 8, 185, { isMain: true }), lift('Incline Press', 1, 10, 60)]) }, async (app, p) => {
  await app.start(); await app.card(); await app.type(app.W, '195'); await p.click(R + '.kt-eng-done'); await app.wait(3300);
  await app.card(); await app.type(app.W, '70'); await p.click(R + '.kt-eng-done'); await finish(app);
  const carry = (n) => p.click('#completeSheetOverlay .kt-carry-row button[data-n="' + n + '"]');
  assert(/ABOVE THE PLAN/.test(await complete(app)), 'offered');
  await carry('Bench Press'); assert(/ABOVE THE PLAN/.test(await complete(app)), 'one left: the heading stays');
  await carry('Incline Press'); assert(!/ABOVE THE PLAN/.test(await complete(app)), 'none left: it goes');
}));

// ── G. START under another day's workout ─────────────────────────────────────
const TWO = () => plan([BENCH(), INCLINE()], { edit: (r) => r.weeks.forEach((w) => { w.legs = [lift('Back Squat', 2, 5, 225, { isMain: true })]; }) });
const waiting = async (app, sets) => { await app.page.evaluate(() => openDeckRunner('Legs')); if (sets) await app.log(sets); await relaunch(app); };
const START = (app) => app.page.click('#screen [onclick*="startTodaySession()"]');
serial('G: START on a push day asks before it takes the place of a legs workout with a set logged', () => using({ seed: TWO() }, async (app) => {
  await waiting(app, 1); await START(app);
  eq(await app.ask(), { t: 'Legs is under way', b: '1 set logged. Starting Push discards it.', btns: ['Cancel', 'Discard and start Push'] }, 'the question');
  await app.answer('Cancel'); assert(!(await app.has(R + '.kt-r-card')) && await app.has('.kt-resume-discard'), 'kept, and still offered');
  await START(app); await app.answer('Discard and start Push');
  eq(await app.face(), ['READY', 'Bench Press'], 'Push opens');
}));
serial('G: START goes on with today\u2019s own workout as before', () => using({ seed: TWO() }, async (app) => {
  await app.start(); await app.log(1); await relaunch(app); await START(app);
  eq([await app.ask(), await app.face(), await app.rows()], [null, ['READY', 'Bench Press'], ['185 \u00d7 8']], 'resumed');
}));

// ── H. An extra set ──────────────────────────────────────────────────────────
serial('H: an extra set says which set it is, with Cues and Edit at hand', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  const top = () => app.raw(R + '.kt-r-card-top');
  await app.start(); await app.log(1); await app.skipRest(); await app.log(1); eq(await top(), '01 / 022/2 SETS LOGGEDEdit', 'done');
  await app.btn('+1 set'); eq(await top(), '01 / 02 \u00b7 SET 3CuesEdit', 'the third of two');
  await p.click(R + '.kt-eng-done'); eq(await top(), '01 / 023 SETS LOGGEDEdit', 'its rest, as before');
}));

// ── I. A note is the lift's whose sheet it was typed in ──────────────────────
serial('I: a note typed while the watch moves the card on stays with its lift', () => using({ native: true, seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.card(); await app.btn('Cues'); await p.fill('#runnerCueNote', 'Feet flat');
  await p.evaluate(() => { runnerGoTo(1); });   // what a set logged on the wrist does to the card (_onWatchLive)
  await p.click('#runnerCueOverlay .kt-sheet-x');
  eq(Object.keys(await app.get('kt_ex_notes') || {}), ['Bench Press'], 'the note');
}));

// ── J. A round waits for every workout that can be resumed ───────────────────
serial('J: a workout begun today is waited for as long as it is offered, however long it lay', () => using({ seed: plan([BENCH(), INCLINE()]) }, async (app, p) => {
  await app.start(); await app.log(1); await app.wait(400);
  const say = () => p.evaluate(() => {
    const d = JSON.parse(localStorage.getItem('kt_runner_draft')), out = {}, was = [runnerSession, runnerOpen, runnerResumePending];
    const put = (date, hours) => { d.date = date; d.savedAt = Date.now() - hours * 3600e3; localStorage.setItem('kt_runner_draft', JSON.stringify(d)); };
    runnerOpen = false;
    [['today, 1 h', todayISO(), 1], ['today, 9 h', todayISO(), 9], ['yesterday, 7 h', addDays(todayISO(), -1), 7], ['yesterday, 9 h', addDays(todayISO(), -1), 9]].forEach(([k, date, h]) => {
      put(date, h); const held = _roundWaitsForWorkout(); out[k] = [held, _restoreRunnerDraft()];
    });
    [runnerSession, runnerOpen, runnerResumePending] = was; return out;
  });
  eq(await say(), { 'today, 1 h': [true, true], 'today, 9 h': [true, true], 'yesterday, 7 h': [true, true], 'yesterday, 9 h': [false, false] }, 'the round waits, the workout can be resumed');
}));

// ── K. What a screen reader is told ──────────────────────────────────────────
serial('K: a logged set\u2019s Edit, its two fields and the log date have names', () => using({ seed: plan([BENCH()]) }, async (app, p) => {
  const names = (sel) => p.$$eval(R + sel, (a) => a.map((e) => e.getAttribute('aria-label') || (e.labels && e.labels[0] && e.labels[0].textContent) || e.textContent));
  await app.start(); await app.log(1); await app.skipRest(); await app.log(1);
  eq(await names('.kt-lr-act'), ['Edit set 1, 185 \u00d7 8', 'Edit set 2, 185 \u00d7 8'], 'the rows');
  eq(await names('#runner-date'), ['Log date'], 'the date');
  await p.click(R + '.kt-lr-act'); eq(await names('.kt-lr input'), ['Load of set 1 in lb', 'Reps of set 1'], 'the fields');
}));

// ── L. The page's own words after a lighter week's workout ───────────────────
serial('L: in a lighter week less is what the week asks, not a worry', () => using({ seed: plan((w) => [lift('Bench Press', 1, 8, w === 12 ? 135 : 185, { isMain: true })], { week: 12, seed: { kt_sessions: J([session(-7, { 'Bench Press': [[185, 8]] }, { week: 11 })]) } }) }, async (app, p) => {
  await app.start(); await app.log(1); await finish(app);
  eq(await app.raw('#kt-complete-insight'), 'Lighter than last time by 27%, as this week asks. The rest is part of the plan.', 'COMPLETE');
}));
serial('L: in a working week it asks, as before', () => using({ seed: plan([lift('Bench Press', 1, 8, 135, { isMain: true })], { seed: { kt_sessions: J([session(-7, { 'Bench Press': [[185, 8]] })]) } }) }, async (app) => {
  await app.start(); await app.log(1); await finish(app);
  eq(await app.raw('#kt-complete-insight'), 'Lighter than last time by 27% \u2014 fine if it was planned. If not, sleep and food come first.', 'COMPLETE');
}));

// ── M. A record's rest ───────────────────────────────────────────────────────
for (const theme of ['heavyweight', 'dark']) serial('M: beside a record the clock is the smaller of the two: ' + theme, () => using({ page: { viewport: { width: 402, height: 874 }, hasTouch: true, isMobile: true }, seed: plan([lift('Bench Press', 3, 5, 195, { isMain: true })], { seed: { kt_theme: theme, kt_sessions: J([session(-7, { 'Bench Press': [[190, 5]] })]) } }) }, async (app, p) => {
  await app.start(); await app.log(1);
  const px = await p.evaluate(() => ['.kt-pr-hero', '.kt-rest-mini .kt-rest-time'].map((s) => parseFloat(getComputedStyle(document.querySelector('#runner-root ' + s)).fontSize)));
  assert(px[1] < px[0], 'the record ' + px[0] + ' px, the clock ' + px[1] + ' px');
}));
