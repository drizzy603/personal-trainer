// Today slot system (screen 04): one banner max, losers become chips,
// tapping a chip promotes it, dismissal drops the chip.
const { boot, assert, run } = require('../lib/harness');

run('slot system packs the Today stack', async () => {
  const app = await boot();
  try {
    const out = await app.page.evaluate(() => {
      lsSet('kt_readiness', { date: todayISO(), score: 64, zone: 'steady', parts: { sleep: 6.1, hrvDelta: -8, rhrDelta: 0 } });
      const all = getSessions(), last = all[0].id;   // the card stands while the log holds its workout on its day
      all[0].date = todayISO(); lsSet('kt_sessions', all);
      lsSet('kt_debrief', { id: last, date: todayISO(), text: 'Solid session.' });
      // Pin the date-dependent monthly-wrap candidate — it legitimately fires
      // during the first week of any month and would add a third chip.
      lsSet('kt_last_wrap', _wrapMonthKey());
      // The week's wrap is the same kind of candidate: on a Sunday from 17:00, and on a Monday, it is a
      // third chip (27 Dec 2026, a Sunday: this case failed in all five modes on GitHub at 18:20 UTC and
      // passed here at 14:50; the page before had the same rule).
      lsSet('kt_last_weekwrap', _mostRecentMonday());
      lapsePending = { days: 5, to: 7, from: 6 };
      switchLogSub('workout'); render();
      const q = (sel) => document.querySelectorAll(sel).length;
      const banner = () => (document.querySelector('.kt-resume-banner') || {}).textContent || '';
      const s1 = { strips: q('.kt-util-strip'), chips: q('.kt-util-chip'), banners: q('.kt-resume-banner'), text: banner() };
      promoteTodayItem('debrief');
      const s2 = { banners: q('.kt-resume-banner'), text: banner() };
      lapsePending = null; todayBannerOverride = null;
      lsSet('kt_debrief_seen', last); render();
      const s3 = { chips: q('.kt-util-chip'), banners: q('.kt-resume-banner') };
      // Readiness chip opens the detail sheet (A2 grammar: score + inputs).
      openReadinessSheet();
      const sheet = document.getElementById('readinessOverlay');
      const s4 = {
        open: !!sheet,
        score: sheet ? sheet.textContent.indexOf('64') !== -1 : false,
        sleep: sheet ? sheet.textContent.indexOf('SLEEP') !== -1 : false,
        hrv: sheet ? sheet.textContent.indexOf('HRV VS 30D') !== -1 : false,
      };
      closeReadinessSheet();
      s4.closed = !document.getElementById('readinessOverlay');
      lsDel('kt_readiness'); lsDel('kt_debrief'); lsDel('kt_debrief_seen'); render();
      return { s1, s2, s3, s4 };
    });
    assert(out.s1.strips === 1 && out.s1.banners === 1, 'one strip, one banner');
    assert(out.s1.text.indexOf('WELCOME BACK') > -1, 'lapse outranks debrief');
    assert(out.s1.chips === 2, 'readiness + debrief chips, got ' + out.s1.chips);
    assert(out.s2.banners === 1 && out.s2.text.indexOf('DEBRIEF') > -1, 'chip promotion swaps the banner');
    assert(out.s3.banners === 0 && out.s3.chips === 1, 'dismissed item drops its chip');
    assert(out.s4.open && out.s4.score && out.s4.sleep && out.s4.hrv, 'readiness sheet shows score + inputs');
    assert(out.s4.closed, 'readiness sheet closes');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
});
