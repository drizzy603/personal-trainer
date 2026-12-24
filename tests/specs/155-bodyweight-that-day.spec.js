// The pounds of a lift that moves the body count what the body weighed on the day it was done, not what it weighs today: an
// old pull-up workout used to change its total and its month's with every new weigh-in. The day's weight is the newest
// weigh-in up to that day; a day before the first one takes that first one; with none on file the added load alone counts,
// as before. The estimated max stays on one body weight for all its points: there a pound up or down on the scale is
// neither a gain nor a stall. FP155_PAGE=<file> runs the cases on another page text; FP155_ONLY=<regex> runs some of them.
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
  eq(await p.evaluate(() => _shareCardModel(getSessions()[0]).vsLast), 0, '200 for ten against 190 + 10 for ten: no more, no less');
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
