// The pounds of a lift that moves the body count what the body weighed on the day it was done, not what it weighs today: an
// old pull-up workout used to change its total and its month's with every new weigh-in. The day's weight is the newest
// weigh-in up to that day; a day before the first one takes that first one; with none on file the added load alone counts,
// as before. The estimated max stays on one body weight for all its points: there a pound up or down on the scale is
// neither a gain nor a stall. So does a change of volume between two workouts (_volChange, the newer one's day): the same
// sets by a lighter body are the same work, not a lighter workout, and a heavier body alone makes no week the heaviest yet. FP155_PAGE=<file> runs the cases on another page text; FP155_ONLY=<regex> runs some of them.
const { serial, eq, assert, at, add, MON, TUE, WED, wk, sess, weighed, newest, plan, store, using } = require('../lib/planned');

const PU = 'Pull Up', BP = 'Bench Press';
const pulls = (date, added, reps, o) => sess(date, 'Pull', { [PU]: reps.map((r) => [added, r]) }, o);
const SEP = '2026-09-15', OCT = '2026-10-20', NOV = '2026-11-10';
// 180 lb on 1 October, 190 on 1 November, 200 on Monday
const scale = () => newest([weighed('2026-10-01', 180), weighed('2026-11-01', 190), weighed(MON, 200)]);
const logs = () => newest([pulls(SEP, 0, [10]), pulls(OCT, 0, [10]), pulls(NOV, 10, [10]), pulls(TUE, 0, [10])]);
const seeded = (o) => plan({ seed: store(Object.assign({ kt_sessions: logs(), kt_bw: scale() }, o || {})) });
// a workout's volume as the page has it: on the page before this rule, whatever calcVolume says
const boot = { init: 'window.__vol = function (s) { return typeof _volOf === "function" ? _volOf(s) : calcVolume(s.exercises || []); };' };
const months = (p) => p.evaluate(() => ['2026-09', '2026-10', '2026-11', '2026-12'].map((m) => _monthStats(m).volume));

serial('A: each workout counts the weight of its day', () => using({ ...boot, now: at(WED), seed: seeded() }, async (app, p) => {
  eq(await months(p), [1800, 1800, 2000, 2000], 'before the first weigh-in 180, October 180, November 190 + 10, this week 200');
  eq(await p.evaluate((n) => _e1rmSeries()[n].map((x) => x.e1rm), PU), [266.7, 266.7, 280, 266.7], 'the estimated max: all at 200, so only the 10 lb added in November stand out');
}));
serial('B: a new weigh-in moves nothing that is past', () => using({ ...boot, now: at(WED), seed: seeded() }, async (app, p) => {
  const was = [await months(p), await p.evaluate(() => { const o = {}; getSessions().forEach((s) => { o[s.date] = __vol(s); }); return o; })];
  await app.tab('log'); await app.sub('Body');
  await p.fill('#bwVal', '210');
  await p.click('#screen [onclick^="saveBodyWeight"]');
  eq((await app.get('kt_bw'))[0].weight, 210, 'weighed in today');
  eq([await months(p), await p.evaluate(() => { const o = {}; getSessions().forEach((s) => { o[s.date] = __vol(s); }); return o; })], was, 'every total');
}));
serial('C: one figure everywhere: Today, the day\u2019s sheet, Compare, the share card, the bars, the review', () => using({ ...boot, now: at(wk(1)), seed: seeded({ kt_sessions: newest([pulls(NOV, 10, [10]), pulls(TUE, 0, [10])]) }) }, async (app, p) => {
  const r = await p.evaluate((d) => {
    const s = getSessions().find((x) => x.date === d), sheet = document.createElement('div'); sheet.innerHTML = _calDayHTML(d);
    return [__vol(s), _cmpLiftStats(s).vol, _shareCardModel(s).volume, /2,000 lb/.test(sheet.textContent), _logSaid('lift', s)];
  }, NOV);
  eq(r, [2000, 2000, 2000, true, '1 set logged \u00b7 2,000 lb'], 'November\u2019s workout');
  assert(/Lift volume: 2,000 lb\./.test(await p.evaluate(() => _buildWeekReviewMsg())), 'last week\u2019s review');
  eq(await p.evaluate(() => _shareCardModel(getSessions()[0]).vsLast), -5, 'ten at 200 against ten at 200 + 10 in November: the 10 lb are the change, though both totals say 2,000');
}));
serial('D: a lighter body with the same reps is no stall, a heavier one no gain', () => using({ ...boot, now: at(WED), seed: seeded({ kt_sessions: newest([-40, -33, -26, -19, -12, -5].map((n) => pulls(add(WED, n), 0, [10]))), kt_bw: newest([-41, -34, -27, -20, -13, -6].map((n, i) => weighed(add(WED, n), [200, 196, 197, 194, 193, 190][i]))) }) }, async (app, p) => {
  eq(await p.evaluate(() => _plateauLifts()), [], 'no stall');
  eq(await p.evaluate((n) => [...new Set(_e1rmSeries()[n].map((x) => x.e1rm))], PU), [253.3], 'one figure, at 190');
  eq(await p.evaluate(() => getSessions().map((s) => __vol(s))), [1900, 1930, 1940, 1970, 1960, 2000], 'the pounds are each day\u2019s');
  const e = await p.evaluate(() => { const all = getSessions(), f = (s) => _cmpExStats('Pull Up', _cmpGroups(s)[0].pairs).e1; return f(all[0]) === f(all[5]); });
  assert(e, 'Compare: the same reps are the same');
}));
serial('E: with no weigh-in the added load alone, and a barbell lift never changes', () => using({ ...boot, now: at(WED), seed: seeded({ kt_bw: '[]', kt_sessions: newest([pulls(NOV, 10, [10]), sess(TUE, 'Push', { [BP]: [[185, 5]] })]) }) }, async (app, p) => {
  eq(await p.evaluate(() => getSessions().map((s) => __vol(s))), [925, 100], 'no weigh-in');
  await p.evaluate((d) => { lsSet('kt_bw', [{ id: 1, date: d, weight: 200 }]); }, TUE);
  eq(await p.evaluate(() => getSessions().map((s) => __vol(s))), [925, 2100], 'the first weigh-in counts for the days before it too');
}));
serial('F: the order the weigh-ins are kept in does not matter, nor a second one that day', () => using({ ...boot, now: at(WED), seed: seeded({ kt_bw: [weighed('2026-11-01', 190), weighed(MON, 205), weighed(MON, 200), weighed('2026-10-01', 180)] }) }, async (app, p) => {
  eq(await months(p), [1800, 1800, 2000, 2050], 'the newest entry of a day is the day\u2019s');
  eq(await p.evaluate((d) => [_bwOn(d), _bwOn(addDays(d, -1)), _bwOn('')], MON), [205, 190, 205], 'on the day, the day before, with no date the newest there is');
}));
// The same sets as last time by a body that weighs something else: no more work and no less, wherever the two are compared.
for (const [name, was, is] of [['lighter', 200, 188], ['heavier', 180, 192]]) serial('G: the same sets by a ' + name + ' body are the same work', () => using({ ...boot, now: at(WED), seed: seeded({ kt_sessions: newest([pulls(add(WED, -7), 0, [10, 10], { prs: [] })]), kt_bw: newest([weighed(add(WED, -8), was), weighed(TUE, is)]) }) }, async (app, p) => {
  await p.evaluate(async () => {
    openDeckRunner('Pull');
    runnerSession.exercises = [{ name: 'Pull Up', sets: 2, reps: 10, weight: 0, rpe: 8 }];
    runnerCompleted['Pull Up'] = 2; runnerRepsLog['Pull Up'] = [10, 10]; runnerWeightsLog['Pull Up'] = [0, 0]; runnerWeights['Pull Up'] = 0;
    runnerFinishSession();
  });
  await p.waitForSelector('#completeSheetOverlay');
  const t = await app.words('#completeSheetOverlay');
  assert(/VS LAST ?(\u00b1?0%|=|SAME|same|\u2014)/i.test(t) || !/VS LAST ?[+\u2212-]\d/i.test(t), 'the summary: ' + t.slice(0, 300));
  assert(!/ighter than last time|up \d+% on last|heavier/i.test(await p.evaluate(() => document.getElementById('kt-complete-insight').textContent)), 'its words: ' + await p.evaluate(() => document.getElementById('kt-complete-insight').textContent));
  eq(await p.evaluate(() => _shareCardModel(getSessions()[0]).vsLast), 0, 'the share card');
  eq(await p.evaluate(() => getSessions().map((s) => __vol(s))), [is * 20, was * 20], 'the totals stay each day\u2019s');
  // Compare shows the two totals and their difference, and praises neither
  const c = await p.evaluate(() => { const a = getSessions(), d = document.createElement('div'); d.innerHTML = _cmpLiftBody(a[1], a[0]); const r = [...d.querySelectorAll('*')].find((e) => e.children.length === 0 && e.textContent.trim() === 'VOLUME'); let row = r; while (row && !/lb/.test(row.textContent)) row = row.parentElement; return [row.textContent.replace(/\s+/g, ' ').trim(), [...row.querySelectorAll('[class]')].map((e) => e.className).join(' ')]; });
  assert(!/\bup\b/.test(c[1]), 'Compare: ' + c.join(' | '));
}));
serial('H: more work by a lighter body is more', () => using({ ...boot, now: at(WED), seed: seeded({ kt_sessions: newest([pulls(add(WED, -7), 0, [10]), pulls(TUE, 0, [11])]), kt_bw: newest([weighed(add(WED, -8), 200), weighed(TUE, 180)]) }) }, async (app, p) => {
  eq(await p.evaluate(() => getSessions().map((s) => __vol(s))), [1980, 2000], 'fewer pounds in all');
  eq(await p.evaluate(() => _shareCardModel(getSessions()[0]).vsLast), 10, 'and a tenth more work');
}));
// A week is called the heaviest yet for its training: more pounds in all, and more work with every week on one body weight.
for (const [what, was, reps, want] of [['the same sets by a heavier body', 190, [10, 10], false], ['less work by a heavier body, more pounds in all', 180, [10, 9], false], ['one more rep', 190, [10, 11], true], ['more work by a lighter body, fewer pounds in all', 212, [10, 11], false], ['the scale never moved, one more rep', 200, [10, 11], true]]) serial('I: heaviest week yet: ' + what, () => using({ ...boot, now: at(WED), seed: seeded({ kt_sessions: newest([pulls(add(WED, -7), 0, [10, 10]), pulls(TUE, 0, reps)]), kt_bw: newest([weighed(add(WED, -8), was), weighed(TUE, 200)]) }) }, async (app, p) => {
  eq(await p.evaluate(() => _weekStats().heaviest), want, 'the week');
}));
// What a lift is counted in when it is held or carried is seconds, metres or steps, never repetitions: three hangs of a minute
// at 200 lb read 36,000 lb lifted beside a bench of 2,400, a loaded carry its load for every metre. They lift no pounds and
// are no repetitions, in a total or a comparison; their sets are sets.
const HELD = [['Dead Hang', 0, 60], ['Towel Hang', 0, 30], ['dead hang (Paused)', 0, 45], ['RKC Plank', 0, 20], ['Long-Lever Plank', 0, 30], ['Copenhagen Plank', 0, 30], ['L-Sit', 0, 20], ['Weighted Plank', 45, 40], ['Barbell Static Hold', 225, 20], ['Plate Pinch', 20, 30], ['Wall Sit', 25, 60],
  ['Farmer Carry', 70, 40], ["Farmer's Carry", 140, 40], ["Farmer's Walk", 90, 30], ['Yoke Carry', 400, 20], ['Sled Push', 180, 20], ['Sled Drag', 90, 30]];
// and lifts whose names only sound like it: done in repetitions, they count as before, with the body where they move it
const DONE = [['Hang Power Clean', 135, 3], ['Power Clean from Hang', 135, 3], ['Snatch from the Hang', 95, 2], ['Clean Hang', 115, 2], ['Walking Lunge', 40, 12, 200], ['Hanging Leg Raise', 10, 10], ['Pause Squat', 185, 5], ['Pull Up', 10, 10, 200]];
serial('J: a lift held for time or carried for distance lifts no pounds', () => using({ ...boot, now: at(WED), seed: seeded({ kt_bw: [weighed('2026-10-01', 200)] }) }, async (app, p) => {
  const vols = (list, nested) => p.evaluate(([list, nested, d]) => list.map(([name, w, n]) => [name, __vol({ date: d, exercises: [
    { name: 'Bench Press', sets: 3, reps: [8, 8, 8], weight: 100, weightLog: [100, 100, 100] },
    nested ? { name, sets: [{ reps: n, weight: w }, { reps: String(n), weight: String(w) }] } : { name, sets: 2, reps: [n, n], weight: w, weightLog: [w, w] }] }) - 2400]), [list, nested, TUE]);
  for (const nested of [false, true]) {
    eq(await vols(HELD, nested), HELD.map(([name]) => [name, 0]), 'held or carried, ' + (nested ? 'the old shape' : 'as the app writes it'));
    eq(await vols(DONE, nested), DONE.map(([name, w, n, body]) => [name, 2 * n * (w + (body || 0))]), 'done in repetitions, ' + (nested ? 'the old shape' : 'as the app writes it'));
  }
}));
serial('K: two hangs of a minute after the bench: one total everywhere, 24 repetitions, five sets', () => using({ ...boot, now: at(WED), seed: seeded({ kt_bw: [weighed('2026-10-01', 200)], kt_sessions: newest([sess(add(WED, -7), 'Push', { [BP]: [[100, 8], [100, 8], [100, 8]] }), sess(WED, 'Push', { [BP]: [[100, 8], [100, 8], [100, 8]], 'Dead Hang': [[0, 60], [0, 60]] })]) }) }, async (app, p) => {
  await app.tab('log');
  const r = await p.evaluate((d) => {
    const [now, was] = getSessions(), text = (h) => { const e = document.createElement('div'); e.innerHTML = h; return e; };
    const c = text(_cmpLiftBody(was, now)), row = (k) => { let e = [...c.querySelectorAll('*')].find((x) => !x.children.length && x.textContent.trim() === k); while (!e.classList.contains('kt-vs-row')) e = e.parentElement; return e.querySelector('.kt-vs-v').textContent.replace(/\s+/g, ' ').trim(); };
    const m = _shareCardModel(now), g = _prgPage('day:' + d);
    return { today: _logSaid('lift', now), share: [m.volume, m.reps, m.sets, m.lifts, m.vsLast], month: _monthStats(d.slice(0, 7)).volume, week: _weekStats().volume, compare: ['VOLUME', 'REPS', 'SETS'].map(row), progress: /2,400 lb/.test(JSON.stringify(g)) && !/2[67],\d\d\d lb/.test(JSON.stringify(g)) };
  }, WED);
  eq(r.today, '5 sets logged \u00b7 2,400 lb', 'Today');
  eq(r.share, [2400, 24, 5, 2, 0], 'the share card: pounds, repetitions, sets, lifts, against last time');
  eq([r.month, r.week, r.progress], [4800, 2400, true], 'the month, the week, the day on Progress');
  eq(r.compare, ['2,400 to 2,400 lb', '24 to 24', '3 to 5'].map((x) => x.replace(' to ', ' \u2192 to ')), 'Compare');
}));
