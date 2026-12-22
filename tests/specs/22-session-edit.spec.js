// History set editing: reps/weights are correctable after the fact, legacy
// nested shapes normalize on save, and the PR book recomputes so a typo'd
// record doesn't outlive its session (delete recomputes too).
const { boot, assert, run } = require('../lib/harness');

run('edit corrects sets and PRs recompute both ways', async () => {
  const app = await boot({ seed: { kt_sessions: '[]', kt_prs: '{}', kt_weights: '{}' } });
  try {
    const out = await app.page.evaluate(() => {
      // Fat-fingered 1850 became a "permanent" PR under the old code.
      const sessions = [];
      sessions.push({ id: 11, date: '2026-08-17', type: 'Push', week: 1,
        exercises: [{ name: 'Barbell Bench Press', isMain: true, sets: 3, reps: [8,8,8], weight: 1850, weightLog: [185,185,1850], rpe: 8 }] });
      // Legacy nested shape to prove normalize-on-save.
      sessions.push({ id: 12, date: '2026-08-10', type: 'Push', week: 1,
        exercises: [{ name: 'Overhead Press', sets: [{reps:8,weight:95,rpe:7},{reps:8,weight:95,rpe:7}] }] });
      lsSet('kt_sessions', sessions);
      checkAndUpdatePRs(sessions[0].exercises);
      const prBefore = getPRs()['Barbell Bench Press'];

      switchTab('progress'); render();
      openSessionEditor(11);
      const sheet = !!document.getElementById('sessEditOverlay');
      document.getElementById('se_0_2_w').value = '185'; // fix the typo
      saveSessionEdit();
      const s = getSessions().find(x => x.id === 11);
      const prAfter = getPRs()['Barbell Bench Press'];

      // Legacy shape: edit + save normalizes to the flat shape.
      openSessionEditor(12);
      document.getElementById('se_0_1_r').value = '6';
      saveSessionEdit();
      const legacy = getSessions().find(x => x.id === 12).exercises[0];

      // Delete recomputes too: drop the bench session, PR entry vanishes.
      lsSet('kt_sessions', getSessions().filter(x => x.id !== 11));
      recomputePRs();
      const prGone = getPRs()['Barbell Bench Press'] === undefined;

      return { sheet, prBefore, prAfter, top: s.exercises[0].weight,
        legacyReps: legacy.reps, legacySets: legacy.sets, legacyW: legacy.weight, prGone };
    });
    assert(out.sheet, 'editor sheet opens from history');
    assert(out.prBefore === 1850 && out.prAfter === 185, 'PR recomputes down after the fix, got ' + out.prAfter);
    assert(out.top === 185, 'exercise top weight follows the corrected sets');
    assert(String(out.legacyReps) === '8,6' && out.legacySets === 2 && out.legacyW === 95, 'legacy nested shape normalizes on save');
    assert(out.prGone, 'deleting the only source of a PR removes it');
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});

// The edit rebuilt each lift from the fields it shows and left out the rest of the record: a lift's own note (older logs
// carry one, and the day's sheet shows it) and its superset mark were gone after a reps fix, in the sheet and by the coach.
run('an edited workout keeps what else its lifts carry', async () => {
  const day = '2026-08-17';
  const lifts = () => [
    { name: 'Barbell Bench Press', isMain: true, ss: true, sets: 2, reps: [8, 8], weight: 185, weightLog: [185, 185], rpe: 8, rpeLog: [8, 8], note: 'Elbows in' },
    { name: 'Cable Row', isMain: false, ss: false, sets: 2, reps: [10, 10], weight: 120, weightLog: [120, 120], rpe: 7, rpeLog: [7, 7] },
    { name: 'Overhead Press', sets: [{ reps: 8, weight: 95, rpe: 7 }, { reps: 8, weight: 95, rpe: 7 }], note: 'Belt off' }];
  const app = await boot({ seed: { kt_prs: '{}', kt_weights: '{}', kt_sessions: JSON.stringify([
    { id: 21, date: day, type: 'Push', week: 1, exercises: lifts() }, { id: 22, date: '2026-08-10', type: 'Push', week: 1, exercises: lifts() }]) } });
  try {
    const out = await app.page.evaluate((day) => {
      const of = id => getSessions().find(x => x.id === id).exercises;
      switchTab('progress'); render();
      openSessionEditor(21);
      document.getElementById('se_0_1_r').value = '6';
      saveSessionEdit();
      openCalDay(day);
      const shown = Array.from(document.querySelectorAll('.hist-ex-note')).map(n => n.textContent.trim());
      const said = executeCoachTool('edit_session', { id: 22, exercise: 'Barbell Bench Press', reps: [8, 7] });
      const legacy = executeCoachTool('edit_session', { id: 22, exercise: 'Overhead Press', reps: [8, 5] });
      return { sheet: of(21), shown, ok: said.ok && legacy.ok, coach: of(22) };
    }, day);
    for (const [who, x] of [['the sheet', out.sheet], ['the coach', out.coach]]) {
      assert(x[0].note === 'Elbows in' && x[0].ss === true, who + ': the note and the pair stay: ' + JSON.stringify(x[0]));
      assert(x[2].note === 'Belt off', who + ': an older entry keeps its note: ' + JSON.stringify(x[2]));
      assert(x[2].sets === 2 && Array.isArray(x[2].reps) && x[2].weight === 95, who + ': and still takes the flat shape: ' + JSON.stringify(x[2]));
      assert(!('note' in x[1]), who + ': none is made up: ' + JSON.stringify(x[1]));
    }
    assert(out.ok && out.sheet[0].reps.join() === '8,6' && out.coach[0].reps.join() === '8,7', 'the fixes went in');
    assert(out.shown.join('|') === 'Elbows in|Belt off', 'the day still shows them: ' + out.shown.join('|'));
    assert(app.errors.length === 0, 'no page errors: ' + app.errors.join(' | '));
  } finally { await app.close(); }
});
