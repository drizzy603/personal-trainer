// Hunt 2026-09-26 "go" fixes, data safety (web 20260930-4):
// - Archiving reports failure and never duplicates the newest entry; a new programme, a restored
//   archive, the starter plan and the next round stop (or roll the archive back) instead of
//   replacing a programme that reached Programme History nowhere.
// - A restore is all or nothing: its undo copy must fit first, and a write that fails puts every
//   key back ("Restored N data items" over half of each dataset).
// - The demo-weights sweep also runs on restored data.
// - So is one whose entries are damaged (web 20261222-52): the app threw half way, with the sessions replaced and not a word.
const { boot, assert, run } = require('../lib/harness');

const FULL = `(keys) => { const orig = Storage.prototype.setItem; window.__origSet = orig; Storage.prototype.setItem = function (k, v) { if (keys.indexOf(k) >= 0) { const e = new Error('QuotaExceededError'); e.name = 'QuotaExceededError'; throw e; } return orig.call(this, k, v); }; }`;
const ROOM = `() => { if (window.__origSet) Storage.prototype.setItem = window.__origSet; }`;

run('a programme is never replaced without reaching Programme History', async () => {
  const app = await boot({ native: true });
  try {
    const out = await app.page.evaluate(async ([FULL, ROOM]) => {
      const wait = ms => new Promise(res => setTimeout(res, ms));
      const full = eval(FULL), room = eval(ROOM), r = {};
      const confirm = () => { const b = document.querySelector('.kt-close-sheet [id$="ok"]'); if (b) b.click(); };
      const cur = () => localStorage.getItem('kt_routine');
      const hist = () => getRoutineArchive().length;
      // archiving the same programme twice adds one entry
      lsSet('kt_routine_archive', []);
      r.dedupe = [archiveCurrentRoutine(), archiveCurrentRoutine(), hist()];
      lsSet('kt_routine_archive', []);
      const before = cur();
      // a new programme with the archive full
      full(['kt_routine_archive']);
      startNewProgramme(); await wait(20); confirm(); await wait(30);
      room();
      r.newProg = { kept: cur() === before, hist: hist(), toast: (document.getElementById('toast') || {}).textContent };
      // the starter plan with the archive full
      full(['kt_routine_archive']);
      applyStarterRoutine({ goal: 'strength', days: 3, exp: 'intermediate', equip: 'full', focus: 'balanced' }); await wait(20);
      room();
      r.starter = cur() === before;
      // the next round: the routine write fails, the archive entry is taken back, a retry adds nothing new
      lsSet('kt_routine_next', { startsOn: todayISO(), at: todayISO() });
      full(['kt_routine']);
      const a1 = _applyNextRound(false), h1 = hist();
      const a2 = _applyNextRound(false), h2 = hist();
      room();
      r.round = { a1, a2, h1, h2, kept: cur() === before, still: !!_nextRoundSet() };
      lsDel('kt_routine_next');
      return r;
    }, [FULL, ROOM]);
    assert(out.dedupe[0] && out.dedupe[1] && out.dedupe[2] === 1, 'archiving the same programme twice adds one entry: ' + JSON.stringify(out.dedupe));
    assert(out.newProg.kept && out.newProg.hist === 0 && /out of space/.test(out.newProg.toast || ''), 'a new programme stops when the archive cannot be written: ' + JSON.stringify(out.newProg));
    assert(out.starter, 'the starter plan stops too');
    assert(out.round.a1 === null && out.round.a2 === null && out.round.h1 === 0 && out.round.h2 === 0 && out.round.kept && out.round.still, 'a failed round swap takes its archive entry back and stays set: ' + JSON.stringify(out.round));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
});

run('a damaged backup: broken entries are left out and named; one the app cannot read changes nothing and says so, an undo copy too', async () => {
  const app = await boot({ native: true });
  try {
    const out = await app.page.evaluate(async () => {
      const all = () => { const o = {}; Array.from({ length: localStorage.length }, (_, i) => localStorage.key(i)).sort().forEach((k) => { if (!/^(kt_err_log|kt_wch_log|kt_last_open|fp_)/.test(k)) o[k] = localStorage.getItem(k); }); return o; };
      const diff = (a, b) => Object.keys(Object.assign({}, a, b)).filter((k) => a[k] !== b[k]);
      const copy = (x) => JSON.parse(JSON.stringify(x)), toast = () => (document.getElementById('toast') || {}).textContent, r = {};
      const good = buildBackupJSON(), room = currentTheme;
      localStorage.setItem('kt_pre_restore', '{"at":' + (Date.now() - 1000) + ',"data":{"kt_runs":[]}}');   // an earlier restore's copy: it stays when this one stops
      // whatever the app trips over in a file: here a step after everything was written
      const real = window._syncPRCache; window._syncPRCache = () => { throw new TypeError('quoting the file'); };
      const cannot = Object.assign(copy(good), { kt_routine: { name: 'X', weeks: [{ wk: 1 }] }, kt_sessions: [], kt_week: 1, kt_theme: 'dark', kt_coach_msgs: [{ role: 'user', content: 'from the file' }] });
      for (const undo of [false, true]) {
        const was = all(), week = currentWeek, chat = JSON.stringify(coachMessages); localStorage.removeItem('kt_err_log');
        const res = _applyImportedData(copy(cannot), { undo });
        r[undo ? 'undo' : 'restore'] = { res, changed: diff(was, all()), week: currentWeek === week, chat: JSON.stringify(coachMessages) === chat, room: currentTheme === room && document.documentElement.dataset.room === room, toast: toast(), log: localStorage.getItem('kt_err_log') || '' };
      }
      window._syncPRCache = real;
      const some = Object.assign(copy(good), { kt_sessions: [null, 'x'].concat(good.kt_sessions, 7), kt_runs: [null].concat(good.kt_runs), kt_routine_backup: { name: 'X', weeks: 'twelve' } });
      r.some = { res: _applyImportedData(copy(some)), sessions: getSessions().length === good.kt_sessions.length, runs: getRuns().length === good.kt_runs.length, backup: (localStorage.getItem('kt_routine_backup') || '').indexOf('twelve') < 0, toast: toast() };
      ['log', 'progress', 'settings', 'log'].forEach((t) => switchTab(t)); r.some.drawn = document.getElementById('screen').textContent.length > 200;
      r.good = [_applyImportedData(copy(good)), toast()];
      return r;
    });
    for (const k of ['restore', 'undo']) {
      const x = out[k], what = k === 'undo' ? 'Undo' : 'Restore';
      assert(x.res === false && !x.changed.length && x.week && x.chat && x.room && x.toast === what + ' stopped \u2014 the backup is damaged. Nothing was changed.' && /restore stopped \(TypeError\)|undo of a restore stopped \(TypeError\)/.test(x.log) && !/quoting/.test(x.log), k + ': ' + JSON.stringify(x).slice(0, 600));
    }
    assert(out.some.res === true && out.some.sessions && out.some.runs && out.some.backup && out.some.drawn && /^Restored \d+ data items\. Damaged entries were left out: Workouts, Runs, Previous programme$/.test(out.some.toast), 'broken entries: ' + JSON.stringify(out.some));
    assert(out.good[0] === true && /^Restored \d+ data items$/.test(out.good[1]), 'a sound one after it: ' + JSON.stringify(out.good));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
});

run('a restore is all or nothing, and sweeps demo weights', async () => {
  const app = await boot({ native: true });
  try {
    const out = await app.page.evaluate(async ([FULL, ROOM]) => {
      const wait = ms => new Promise(res => setTimeout(res, ms));
      const full = eval(FULL), room = eval(ROOM), r = {};
      const backup = buildBackupJSON();
      backup.kt_runs = backup.kt_runs.slice(0, 1);
      backup.kt_sessions = backup.kt_sessions.concat(backup.kt_sessions.map(s => Object.assign({}, s, { id: s.id + 1 })));
      backup.kt_weights = Object.assign({}, backup.kt_weights || {}, { 'Cable Fly': 42.5, 'Hammer Curl': 30 });
      const runs0 = localStorage.getItem('kt_runs'), sess0 = localStorage.getItem('kt_sessions');
      // the big write fails half way: nothing changes
      full(['kt_sessions']);
      const res1 = _applyImportedData(JSON.parse(JSON.stringify(backup)));
      room();
      r.partial = { res: res1, runs: localStorage.getItem('kt_runs') === runs0, sess: localStorage.getItem('kt_sessions') === sess0, toast: (document.getElementById('toast') || {}).textContent, cacheRuns: getRuns().length };
      // no room for the undo copy: nothing is restored
      full(['kt_pre_restore']);
      const res2 = _applyImportedData(JSON.parse(JSON.stringify(backup)));
      room();
      r.noUndo = { res: res2, runs: localStorage.getItem('kt_runs') === runs0, toast: (document.getElementById('toast') || {}).textContent };
      // a restore that fits: applied, and the demo loads it carried are swept
      const res3 = _applyImportedData(JSON.parse(JSON.stringify(backup)));
      await wait(30);
      const w = getWeights();
      r.ok = { res: res3, runs: getRuns().length, demo: [w['Cable Fly'], w['Hammer Curl']] };
      return r;
    }, [FULL, ROOM]);
    assert(out.partial.res === false && out.partial.runs && out.partial.sess && /ran out of space/.test(out.partial.toast || ''), 'a failed write puts everything back: ' + JSON.stringify(out.partial));
    assert(out.noUndo.res === false && out.noUndo.runs && /undo copy/.test(out.noUndo.toast || ''), 'no room for the undo copy: nothing restored: ' + JSON.stringify(out.noUndo));
    assert(out.ok.res !== false && out.ok.runs === 1 && out.ok.demo[0] === undefined && out.ok.demo[1] === undefined, 'a restore that fits is applied and swept: ' + JSON.stringify(out.ok));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join('|'));
  } finally { await app.close(); }
});
