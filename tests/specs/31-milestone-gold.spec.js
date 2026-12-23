// Pins for M&M item 10 (C1·B): a milestone crossed today gilds the surfaces
// where its number already lives — gold eyebrow + factual line on the done
// card, gold ◆ streak chip — and stands down the next day. Nothing modal.
const { boot, assert, run } = require('../lib/harness');

run('milestones gild the done card and streak chip in place, today only', async () => {
  const app = await boot();
  try {
    const out = await app.page.evaluate(() => {
      // Today is a Push lift day with a completed Push session.
      const cr = getCustomRoutine();
      const dow = (new Date().getDay() + 6) % 7;
      cr.weekPlan = cr.weekPlan || [];
      cr.weekPlan[dow] = 'Push';
      setCustomRoutine(cr);
      // It is the seventh training day in a row with its log, after one that was missed: the streak really is 7
      // (the chip says the streak there is, never the step a stamp names: spec 145, R13).
      const day = n => addDays(todayISO(), -n), lived = {};
      for (let n = 1; n <= 7; n++) lived[day(n)] = 1;
      lsSet('kt_streak_days', lived);
      ['kt_runs', 'kt_sports'].forEach(k => lsSet(k, (lsGet(k) || []).filter(x => x.date !== day(7))));
      const sessions = getSessions().filter(s => s.date < day(7));
      for (let n = 6; n >= 0; n--) sessions.unshift({ id: 9e12 - n, date: day(n), type: 'Push', week: currentWeek,
        exercises: [{ name: 'Bench Press', sets: 3, reps: [8, 8, 8], weight: 135, isMain: true }], prs: [] });
      lsSet('kt_sessions', sessions);
      // Milestones: one session-count and one streak threshold stamped today.
      lsSet('kt_milestones', { 'sess-10': todayISO(), 'streak-7': todayISO() });
      switchTab('log');
      const t = document.getElementById('screen').textContent;
      const html = document.getElementById('screen').innerHTML;
      const eyebrow = t.indexOf('◆ 10 SESSIONS LOGGED') > -1;
      const context = t.indexOf('10 sessions since') > -1;
      const chipGold = html.indexOf('◆ ') > -1 && !!document.querySelector('.kt-streak-chip .kt-milestone-tick');
      const chip = (document.querySelector('.kt-streak-chip') || {}).textContent, streak = calcStreakDays();
      // Stamped yesterday → everything stands down. (Calendar days, not 24 h: on the night the
      // clocks go back, 24 h before 23:30 is still today.)
      const yISO = addDays(todayISO(), -1);
      lsSet('kt_milestones', { 'sess-10': yISO, 'streak-7': yISO });
      render();
      const t2 = document.getElementById('screen').textContent;
      const stoodDown = t2.indexOf('◆ 10 SESSIONS LOGGED') === -1
        && !document.querySelector('.kt-streak-chip .kt-milestone-tick');
      return { eyebrow, context, chipGold, chip, streak, stoodDown };
    });
    assert(out.eyebrow, 'done card carries the gold milestone eyebrow');
    assert(out.context, 'one factual context line, no adjectives');
    assert(out.chipGold && out.streak === 7 && out.chip === '◆ 7-DAY STREAK',
      'streak chip goes gold with ◆ on the crossing day: ' + JSON.stringify([out.chipGold, out.streak, out.chip]));
    assert(out.stoodDown, 'gold stands down the next day');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});
