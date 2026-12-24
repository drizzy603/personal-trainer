// The first time a lift is done is the one to beat, not a record (the owner's choice, 24 Dec 2026). No count holds it: the
// month, the week, the recap, the review, what the coach is told, the dots over the volume bars, a day's badge, the PRs on
// file and their milestone. It is still cheered as what it is when the workout ends (FIRST TIME), and it opens the lift's
// list of records as FIRST. A first time is one no earlier workout holds, whatever the lift's sets are called and with or
// without a load: a pull-up done for weeks with the body alone sets a record with its first added load.
// FP154_PAGE=<file> runs the cases on another page text; FP154_ONLY=<regex> runs some of them.
const { serial, eq, assert, at, add, MON, TUE, WED, SUN, wk, sess, weighed, newest, plan, store, using } = require('../lib/planned');

const BP = 'Bench Press', ROW = 'Barbell Row', OHP = 'Overhead Press', SQ = 'Back Squat';
const one = (date, lifts, o) => { const l = {}; Object.keys(lifts).forEach((n) => { l[n] = [[lifts[n], 5]]; }); return sess(date, 'Push', l, o); };
const seeded = (logs, o) => plan({ seed: store(Object.assign({ kt_sessions: newest(logs) }, o || {})) });
const OCT = '2026-10-20', NOV = '2026-11-10', LAST = wk(-1);   // last week's Monday

// Bench: first in October, beaten in November and last week. Squat: first in November, never beaten. Row: first yesterday.
const logs = () => [
  one(OCT, { [BP]: 175 }, { prs: [BP] }),
  one(NOV, { [BP]: 185, [SQ]: 245 }, { prs: [BP, SQ] }),
  one(LAST, { [BP]: 190, [SQ]: 235 }, { prs: [BP] }),
  one(TUE, { [BP]: 180, [ROW]: 135 }, { prs: [ROW] }),
];

// ── What counts ──────────────────────────────────────────────────────────────
serial('A: the month, the week, the posters and the dots count what beat an earlier best', () => using({ now: at(WED), seed: seeded(logs()) }, async (app, p) => {
  eq(await p.evaluate(() => ['2026-10', '2026-11', '2026-12'].map((m) => _monthStats(m).prs)), [0, 1, 1], 'October, November, December');
  eq(await p.evaluate(() => _weekStats().prs), 0, 'this week: the row was a first');
  await app.tab('progress');
  eq(await p.$$eval('#screen .kt-cal-stat', (a) => a.map((e) => e.textContent).pop()), '1PR', 'the month on the Activity card');
  const dots = await p.$$eval('#screen .kt-bars .bar', (a) => a.map((b, i) => (b.querySelector('.pr-dot') ? i : -1)).filter((i) => i >= 0));
  eq(dots, [2, 6], 'a dot over November\u2019s record and last week\u2019s');   // eight bars, this week the last: NOV is five weeks ago
}));
serial('B: a day\u2019s sheet counts its records and marks a first as FIRST', () => using({ now: at(WED), seed: seeded(logs()) }, async (app, p) => {
  await app.tab('progress');
  const day = async (iso) => { await p.evaluate((d) => openCalDay(d), iso); return p.$eval('#calDayOverlay', (o) => [[...o.querySelectorAll('.kt-cd-pr')].map((e) => e.textContent), [...o.querySelectorAll('.hist-ex-name')].map((e) => e.textContent.replace(/\s+/g, ' ').trim())]); };
  eq(await day(TUE), [[], [BP, ROW + ' FIRST']], 'yesterday');
  eq(await day(NOV), [['1 PR'], [BP + ' PR', SQ + ' FIRST']], 'November');
}));
serial('C: the Sunday recap, the review and the message to the coach name no first', () => using({ now: at(wk(1)), seed: seeded(logs().concat(one(add(MON, 4), { [BP]: 195 }, { prs: [BP] }))) }, async (app, p) => {
  const msg = await p.evaluate(() => _buildWeekReviewMsg());
  assert(/PRs: Bench Press 195 lb\./.test(msg) && !/PRs:[^\n]*Row/.test(msg), 'the message: ' + msg);
  await p.evaluate(() => openLocalWeekReview());
  const t = await app.words('#weekReviewOverlay');
  assert(/RECORDS ?Bench Press 195 lb/.test(t) && !/Row/.test(t), 'the sheet: ' + t);
}));
serial('D: a week of nothing but firsts has no record and says none', () => using({ now: at(SUN), seed: seeded([one(MON, { [BP]: 135, [ROW]: 115 }, { prs: [BP, ROW] }), one(add(MON, 4), { [SQ]: 185 }, { prs: [SQ] })]) }, async (app, p) => {
  eq(await p.evaluate(() => [_weekStats().prs, _monthStats('2026-12').prs]), [0, 0], 'the counts');
  await app.tab('progress');
  assert(!/PR WEEK/.test(await app.words('#screen')), 'no PR WEEK');
  const recap = await p.evaluate(() => { const c = [...document.querySelectorAll('#screen .chart-card')].find((x) => /this week, wrapped/.test(x.textContent)); return c ? c.textContent.replace(/\s+/g, ' ') : ''; });
  assert(recap && !/PR/.test(recap), 'the recap: ' + recap);
}));

// ── The end of the workout still cheers a first ───────────────────────────────
// A finish on the page: today's lift day opened, one set of five of each of these lifts logged at these loads, filed on
// the day given (today without one).
async function finish(p, loads, date) {
  await p.evaluate(async ([loads, date]) => {
    openDeckRunner('Push');
    runnerSession.exercises = Object.keys(loads).map((n) => ({ name: n, sets: 1, reps: 5, weight: loads[n], rpe: 8 }));
    runnerSession.exercises.forEach((e) => { runnerCompleted[e.name] = 1; runnerRepsLog[e.name] = [5]; runnerWeightsLog[e.name] = [loads[e.name]]; runnerWeights[e.name] = loads[e.name]; });
    if (date) runnerSessionDate = date;
    window.__toasts = []; const st = window.__st = window.__st || showToast; showToast = function (m) { window.__toasts.push(m); return st.apply(this, arguments); };
    runnerFinishSession();
  }, [loads, date || '']);
  await p.waitForSelector('#completeSheetOverlay');
  return p.evaluate(() => { const o = document.getElementById('completeSheetOverlay');
    const heads = [...o.querySelectorAll('.kt-cmp-hd')].map((h) => h.textContent);
    return { toast: window.__toasts[0], heads: heads.filter((h) => /RECORD|FIRST/.test(h)), rows: [...o.querySelectorAll('.kt-cmp-pr')].map((r) => [r.firstChild.firstChild.textContent, r.querySelector('.kt-cmp-badge').textContent]), says: document.getElementById('kt-complete-insight').textContent }; });
}
serial('E: a first workout ends with FIRST TIME, and no record', () => using({ now: at(MON), seed: seeded([]) }, async (app, p) => {
  const c = await finish(p, { [BP]: 135, [OHP]: 75, [ROW]: 115 });
  eq([c.heads, c.rows], [['FIRST TIME'], [[BP, 'FIRST'], [OHP, 'FIRST'], [ROW, 'FIRST']]], 'the summary');
  eq([c.toast, c.says], ['First time \u00b7 3 lifts', 'First time on 3 lifts: these are the ones to beat.'], 'its words');
  eq(await p.evaluate(() => { const s = getSessions()[0], m = _shareCardModel(s); return [m.records.length, m.firsts, m.rows.map((r) => [r.pr, r.delta]), _cmpLiftStats(s).prN]; }), [0, 3, [[false, 'first time'], [false, 'first time'], [false, 'first time']], 0], 'the share card and Compare');
  await p.click('#completeSheetOverlay button:text-is("Done")');
  const today = await app.words('#screen');
  assert(!/\bPRs?\b/.test(today), 'Today speaks of no PR: ' + today.slice(0, 400));
}));
serial('F: one lift for the first time', () => using({ now: at(MON), seed: seeded([one(LAST, { [BP]: 185 }, { prs: [BP] })]) }, async (app, p) => {
  const c = await finish(p, { [BP]: 185, [ROW]: 115 });
  eq([c.heads, c.rows, c.toast, c.says], [['FIRST TIME'], [[ROW, 'FIRST']], 'First time \u00b7 Barbell Row 115 lb', 'First time on Barbell Row: that is the one to beat.'], 'the summary');
}));
serial('G: a record and a first: the record is the news, the first stands under it', () => using({ now: at(MON), seed: seeded([one(LAST, { [BP]: 185 }, { prs: [BP] })]) }, async (app, p) => {
  const c = await finish(p, { [BP]: 190, [ROW]: 115 });
  eq([c.heads, c.rows], [['PERSONAL RECORDS', 'FIRST TIME'], [[BP, 'PR'], [ROW, 'FIRST']]], 'the summary');
  eq(c.toast, 'PR \u00b7 Bench Press 190 lb', 'the toast');
  assert(/^A record on Bench Press\. /.test(c.says), 'the insight: ' + c.says);
  eq(await p.evaluate(() => { const s = getSessions()[0], m = _shareCardModel(s); return [m.records, m.rows.map((r) => r.pr), _cmpLiftStats(s).prN, _weekStats().prs]; }), [[{ name: BP, set: '190 lb \u00d7 5', gain: '+5 lb' }], [true, false], 1, 1], 'the share card, Compare and the week');
  await p.click('#completeSheetOverlay button:text-is("Done")');
  eq(await p.$eval('[data-m05="today-prs"]', (e) => e.parentElement.textContent), '1PR', 'Today\u2019s finished workout');
}));
serial('H: the review after the workout tells the coach which is which', () => using({ now: at(WED), seed: seeded([one(LAST, { [BP]: 185 }, { prs: [BP] }), one(TUE, { [BP]: 190, [ROW]: 115 }, { prs: [BP, ROW] })]) }, async (app, p) => {
  const t = await p.evaluate(() => _debriefPrompt(getSessions()[0]));
  assert(/\nNew PRs: Bench Press\n?/.test(t) && /\nFirst time doing: Barbell Row\n?/.test(t), t.slice(0, 900));
}));

// ── The lift's own list ──────────────────────────────────────────────────────
serial('I: the Records card counts lifts with a record, and still opens every lift\u2019s list', () => using({ now: at(WED), seed: seeded(logs()) }, async (app, p) => {
  await app.tab('progress');
  const card = () => p.$eval('#screen [onclick^="showAllPRs"]', (e) => e.innerText.replace(/\s+/g, ' ').trim());
  assert(/^1 PR \u00b7 latest Bench Press 190 lb DEC 7, 2026 \u00b7 \u00d75 ALL/.test(await card()), 'the card: ' + await card());
  await p.click('#screen [onclick^="showAllPRs"]');
  eq(await p.$$eval('.kt-pr-pill', (a) => a.map((e) => e.textContent.replace(/\s+/g, ' ').trim())), ['Back Squat 245 lb \u00d75 \u00b7 FIRST \u00b7 NOV 10, 2026', 'Bench Press 190 lb \u00d75 \u00b7 DEC 7, 2026', 'Barbell Row 135 lb \u00d75 \u00b7 FIRST \u00b7 DEC 15, 2026'], 'the pills');
  // the earned colour is a record's alone
  eq(await p.evaluate(() => { const rgb = (v) => { const d = document.createElement('i'); d.style.color = v; document.body.appendChild(d); const c = getComputedStyle(d).color; d.remove(); return c; }; const e = rgb('var(--earned-ink)'); return [...document.querySelectorAll('.kt-pr-pill .w')].map((w) => getComputedStyle(w).color === e); }), [false, true, false], 'which pill wears the earned colour');
  const list = async (n) => { await p.evaluate((n) => openPRHistory(n), n); return app.words('#prHistOverlay'); };
  const bench = await list(BP), squat = await list(SQ);
  assert(/2 records since Oct 20/.test(bench) && /CURRENT RECORD ?190 lb \u00d7 5/.test(bench) && /REPLACED \u00b7 2/.test(bench) && /175 lb \u00d7 5.*FIRST/.test(bench), 'bench: ' + bench);
  assert(/First logged Nov 10/.test(squat) && /THE FIRST ?245 lb \u00d7 5/.test(squat) && /No record yet: the next heavier set is the first one\./.test(squat) && !/CURRENT RECORD|1 record/.test(squat), 'squat: ' + squat);
}));
serial('J: with nothing beaten yet the card says so', () => using({ now: at(WED), seed: seeded([one(MON, { [BP]: 135, [ROW]: 115 }, { prs: [BP, ROW] })]) }, async (app, p) => {
  await app.tab('progress');
  const t = await p.$eval('#screen [onclick^="showAllPRs"]', (e) => e.innerText.replace(/\s+/g, ' ').trim());
  assert(/^No records yet BEAT A FIRST LOG TO SET ONE ALL/.test(t), 'the card: ' + t);
}));
serial('K: the exercise library\u2019s row', () => using({ now: at(WED), seed: seeded(logs()) }, async (app, p) => {
  const row = (n) => p.evaluate((n) => { const d = document.createElement('div'); const ex = getAllExercises().find((e) => e.name === n) || { name: n, cat: 'Push', muscles: '' }; d.innerHTML = _exDetailHTML(ex, _exSessionHistory(n, 6), false); const e = d.querySelector('.kt-ex-pr .l'); return e ? e.textContent.replace(/\s+/g, ' ').trim() : ''; }, n);
  assert(/PR \u00b7 190 lb \u00d7 5$/.test(await row(BP)), 'bench: ' + await row(BP));
  assert(/FIRST \u00b7 245 lb \u00d7 5$/.test(await row(SQ)), 'squat: ' + await row(SQ));
}));
serial('L: a workout put in before the first makes the first a record', () => using({ now: at(WED), seed: seeded([one(NOV, { [BP]: 185 }, { prs: [BP] })]) }, async (app, p) => {
  eq(await p.evaluate(() => _monthStats('2026-11').prs), 0, 'a first');
  await p.evaluate((s) => { lsSet('kt_sessions', getSessions().concat([s])); recomputePRs(); render(); }, one(OCT, { [BP]: 175 }));
  eq(await p.evaluate(() => [_monthStats('2026-10').prs, _monthStats('2026-11').prs]), [0, 1], 'October holds the first now');
}));

// ── PRs on file, their milestone, and what the coach reads ───────────────────
const many = (n, beaten) => { const a = {}, b = {}; for (let i = 0; i < n; i++) a['Lift ' + (i + 1)] = 100; for (let i = 0; i < beaten; i++) b['Lift ' + (i + 1)] = 110; return [one(OCT, a, { prs: Object.keys(a) }), one(NOV, b, { prs: Object.keys(b) })]; };
serial('M: PRs on file are the lifts whose first was beaten, and their milestone starts at that count', () => using({ now: at(WED), seed: seeded(many(12, 6), { kt_milestones: { 'sess-10': 1, 'pr-5': 1, 'pr-10': '2026-10-20' } }) }, async (app, p) => {
  eq(await p.evaluate(() => { const h = _progressHeroVariants().find((v) => v.key === 'prs'); return [h.line1, h.line2]; }), ['6', 'PRs on file.'], 'the opening sentence');
  const shelf = () => p.evaluate(() => { const d = document.createElement('div'); d.innerHTML = renderMilestones(); return [...d.querySelectorAll('span')].map((e) => e.textContent.replace(/\s+/g, ' ').trim()).filter((t) => /PRs on file/.test(t)); });
  // what the older count had earned (ten with six beaten) says nothing here, and an older page finds it as it left it
  const m = await app.get('kt_milestones');
  eq([m['beat-5'], m['beat-10'], m['pr-5'], m['pr-10'], m['sess-10']], [1, undefined, 1, '2026-10-20', 1], 'the milestones kept');
  eq(await shelf(), ['\u2713 5 PRs on file', '\u25cb 10 PRs on file'], 'the shelf: 5 earned, 10 the next one');
  // reached, it is earned and said; a later fall leaves it (earned once stays earned)
  const four = {}; for (let i = 6; i < 10; i++) four['Lift ' + (i + 1)] = 110;
  await p.evaluate((s) => { lsSet('kt_sessions', [s].concat(getSessions())); recomputePRs(); window.__fresh = checkMilestones({}); }, one(TUE, four));
  eq(await p.evaluate(() => window.__fresh), ['10 PRs on file'], 'ten lifts beaten');
  await p.evaluate(() => { lsSet('kt_sessions', getSessions().slice(1)); recomputePRs(); checkMilestones({ quiet: true }); });
  assert((await app.get('kt_milestones'))['beat-10'], 'earned once stays earned');
}));
serial('M2: a backup from an older page brings its count\u2019s steps in as reached, not as news', () => using({ now: at(WED), seed: seeded([]) }, async (app, p) => {
  const back = { kt_sessions: newest(many(12, 6)), kt_milestones: { 'pr-5': 1, 'pr-10': '2026-10-20' } };
  const r = await p.evaluate((d) => { window.__toasts = []; const st = showToast; showToast = function (m) { window.__toasts.push(m); return st.apply(this, arguments); };
    const ok = _applyImportedData(d); render(); return [ok, checkMilestones({}), lsGet('kt_milestones')['beat-5'], lsGet('kt_milestones')['beat-10'] || 0]; }, back);
  eq(r, [true, [], 1, 0], 'restored: nothing fresh, the step it has reached kept with no date');
}));
serial('N: the coach is told the PRs, and the first logs apart', () => using({ now: at(WED), seed: seeded(logs()) }, async (app, p) => {
  const [sys, facts] = await p.evaluate(() => [buildSystemPrompt(), _intakeKnownBlock()]);
  assert(/\nPRs: Bench Press 190 lb\n/.test(sys), 'the chat: ' + (/\nPRs:[^\n]*/.exec(sys) || [''])[0]);
  assert(/\nFIRST LOGS \(nothing beaten yet, not PRs\): Back Squat 245 lb, Barbell Row 135 lb\n/.test(sys), 'the chat\u2019s firsts: ' + (/\nFIRST LOGS[^\n]*/.exec(sys) || [''])[0]);
  assert(/PRs: Bench Press 190 lb\n/.test(facts) && /First logs \(no PR yet\): Back Squat 245 lb, Barbell Row 135 lb\n/.test(facts), 'setup: ' + facts);
}));
serial('O: a workout logged through the chat says both', () => using({ now: at(WED), seed: seeded([one(LAST, { [BP]: 185 }, { prs: [BP] })]) }, async (app, p) => {
  const r = await p.evaluate(() => executeCoachTool('log_session', { type: 'Push', date: todayISO(), exercises: [{ name: 'Bench Press', sets: 1, reps: [5], weight: 190 }, { name: 'Barbell Row', sets: 1, reps: [5], weight: 115 }] }));
  assert(r.ok && /2 exercises, 1 PR, 1 lift for the first time$/.test(r.message), JSON.stringify(r));
}));

// ── What is a first time, and what is a record ───────────────────────────────
const PU = 'Pull Up';
const set1 = (date, lifts, o) => sess(date, 'Pull', lifts, o);   // lifts: {name: [[load, reps], …]}
// one workout as every screen has it
const views = (p, date) => p.evaluate((d) => { const s = getSessions().find((x) => x.date === d), m = _shareCardModel(s);
  const t = document.createElement('div'); t.innerHTML = _calDayHTML(d);
  return { recs: _recNames(s), firsts: _firstsOf(s), said: _logSaid('lift', s).replace(/^.*lb/, ''), share: [m.records.map((r) => r.name), m.firsts, m.rows.map((r) => r.delta)], compare: _cmpLiftStats(s).prN,
    day: [[...t.querySelectorAll('.kt-cd-pr')].map((e) => e.textContent), [...t.querySelectorAll('.hist-ex-name')].map((e) => e.textContent.replace(/\s+/g, ' ').trim())] }; }, date);
serial('P: pull-ups done for weeks with the body alone: the first added load is a record', () => using({ now: at(WED), seed: seeded([set1(OCT, { [PU]: [[0, 8]] }), set1(NOV, { [PU]: [[0, 10]] }), set1(LAST, { [PU]: [[0, 9]] })], { kt_bw: [weighed(OCT, 180)] }) }, async (app, p) => {
  // with the body alone there is no list yet, and only the first of the three was a first time
  eq(await p.evaluate(() => [_prCount(), _prHead('Pull Up'), getSessions().map((s) => _firstsOf(s).length)]), [0, null, [0, 0, 1]], 'before');
  const c = await finish(p, { [PU]: 10 });
  eq([c.heads, c.rows, c.toast], [['PERSONAL RECORDS'], [[PU, 'PR']], 'PR \u00b7 Pull Up +10 lb'], 'the summary');
  assert(/^A record on Pull Up\. /.test(c.says), 'its words: ' + c.says);
  const v = await views(p, WED);
  eq([v.recs, v.firsts, v.share, v.compare, v.day], [[PU], [], [[PU], 0, ['+10 lb']], 1, [['1 PR'], [PU + ' PR']]], 'every screen');
  eq(await p.evaluate(() => [_monthStats('2026-12').prs, _weekStats().prs, _prCount()]), [1, 1, 1], 'the counts');
  await p.click('#completeSheetOverlay button:text-is("Done")');
  await p.evaluate((n) => openPRHistory(n), PU);
  const list = await app.words('#prHistOverlay');
  assert(/1 record since Oct 20/.test(list) && /CURRENT RECORD ?\+10 lb \u00d7 5/.test(list) && /BW \u00d7 8.*FIRST/.test(list), 'its list opens with the body alone: ' + list);
  const t = await p.evaluate(() => _debriefPrompt(getSessions()[0]));
  assert(/\nNew PRs: Pull Up\n/.test(t) && !/First time doing/.test(t), 'the review');
}));
serial('Q: a loaded lift saved without its load before: neither a first time nor a record', () => using({ now: at(WED), seed: seeded([sess(NOV, 'Push', { [ROW]: [[0, 10]] })]) }, async (app, p) => {
  const c = await finish(p, { [ROW]: 115 });
  eq([c.heads, c.rows], [[], []], 'the summary');
  assert(!/PR|irst time|record/i.test(c.toast + c.says), 'its words: ' + c.toast + ' | ' + c.says);
  const v = await views(p, WED);
  eq([v.recs, v.firsts, v.share, v.compare, v.day], [[], [], [[], 0, ['']], 0, [[], [ROW]]], 'every screen');
  await p.evaluate((n) => openPRHistory(n), ROW);
  const list = await app.words('#prHistOverlay');
  assert(/First load saved Dec 16/.test(list) && !/First logged/.test(list), 'its list: ' + list);
}));
serial('R: a lift under the names of its sets is one lift', () => using({ now: at(WED), seed: seeded([sess(OCT, 'Push', { 'Bench Press (Top Set)': [[200, 5]], 'Bench Press (Backoff)': [[155, 8]] }), sess(NOV, 'Push', { 'Bench Press (Backoff)': [[165, 8]] })]) }, async (app, p) => {
  eq(await p.evaluate(() => [_prLedger().names, _prCount(), _prHead('Bench Press').w, _prHead('Bench Press (Backoff)').w, getPRs()]), [['Bench Press (Top Set)'], 0, 200, 200, { 'Bench Press (Top Set)': 200, 'Bench Press (Backoff)': 200 }], 'one list, one best: a heavier back-off is no record');
  const c = await finish(p, { [BP]: 210 });
  eq([c.heads, c.rows, c.toast], [['PERSONAL RECORDS'], [[BP, 'PR']], 'PR \u00b7 Bench Press 210 lb'], 'the bare name beats the top set');
  eq(await p.evaluate(() => [_prLedger().names, _prCount(), _shareCardModel(getSessions()[0]).records]), [[BP], 1, [{ name: BP, set: '210 lb \u00d7 5', gain: '+10 lb' }]], 'its list, under the name of the record');
  // the next best of the workout, the runner's own test
  eq(await p.evaluate(() => { runnerWeightsLog['Bench Press (Top Set)'] = [205, 212.5]; const r = [_setRecord('Bench Press (Top Set)', 0), _setRecord('Bench Press (Top Set)', 1) > 0]; delete runnerWeightsLog['Bench Press (Top Set)']; return r; }), [null, true], 'BEST WAS is the lift\u2019s');
}));
serial('S: another kind of the lift keeps its own list, and opens it without a cheer', () => using({ now: at(WED), seed: seeded([one(NOV, { [BP]: 185 })]) }, async (app, p) => {
  const c = await finish(p, { 'Bench Press (Paused)': 165 });
  eq([c.heads, c.rows], [[], []], 'the summary');
  const v = await views(p, WED);
  eq([v.recs, v.firsts, v.share, v.day], [[], [], [[], 0, ['']], [[], ['Bench Press (Paused)']]], 'every screen');
  eq(await p.evaluate(() => [_prLedger().names, _prCount(), _prHead('Bench Press (Paused)').w]), [[BP, 'Bench Press (Paused)'], 0, 165], 'two lists');
}));
serial('T: a later change of the log moves every screen at once, and filing an old day cheers nothing that has been beaten', () => using({ now: at(WED), seed: seeded([one(MON, { [BP]: 185, [ROW]: 115 }, { prs: [BP, ROW] })]) }, async (app, p) => {
  let v = await views(p, MON);
  eq([v.recs, v.firsts, v.said, v.compare], [[], [BP, ROW], '', 0], 'two first times');
  // filed now for November, lighter: that day was the first, and Monday's is a record; the old day's own words speak of neither
  const c = await finish(p, { [BP]: 165, [ROW]: 125 }, NOV);
  eq([c.heads, c.rows], [[], []], 'nothing new today: both were done since, the row is lighter now');
  v = await views(p, NOV);
  eq([v.recs, v.firsts, v.share[1], v.compare], [[], [BP, ROW], 2, 0], 'November holds the first times');
  v = await views(p, MON);
  eq([v.recs, v.firsts, v.share, v.compare, v.day], [[BP], [], [[BP], 0, ['+20 lb', '\u221210 lb']], 1, [['1 PR'], [BP + ' PR', ROW]]], 'Monday: the bench a record, the row neither');
  // the bench renamed in November: Monday's is a first time again
  await p.evaluate((d) => { const a = getSessions(); a.find((x) => x.date === d).exercises[0].name = 'Dips'; lsSet('kt_sessions', a); recomputePRs(); }, NOV);
  v = await views(p, MON);
  eq([v.recs, v.firsts, v.compare], [[], [BP], 0], 'after the rename');
}));
serial('U: a first time with no load is one too, and the share card\u2019s number is its rows', () => using({ now: at(WED), seed: seeded([one(LAST, { [BP]: 185 })]) }, async (app, p) => {
  const c = await finish(p, { [BP]: 185, 'Push Up': 0, 'Cable Fly': 0 });
  eq([c.heads, c.rows, c.toast, c.says], [['FIRST TIME'], [['Push Up', 'FIRST'], ['Cable Fly', 'FIRST']], 'First time \u00b7 2 lifts', 'First time on Push Up and Cable Fly: these are the ones to beat.'], 'the summary');
  eq(await p.$$eval('#completeSheetOverlay .kt-cmp-pr', (a) => a.map((r) => r.textContent.replace(/\s+/g, ' ').trim())), ['Push UpBW \u00d7 5FIRST', 'Cable Fly5 repsFIRST'], 'its rows');
  eq((await views(p, WED)).share, [[], 2, ['same as last', 'first time', 'first time']], 'the share card');
  eq(await p.evaluate(() => _prLedger().names), [BP], 'and no list of records without a load');
}));
