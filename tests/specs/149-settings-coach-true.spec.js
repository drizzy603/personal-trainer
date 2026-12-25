// Settings, the coach's prompt and the Coach tab say what is so (web 20261223-72): eighteen lines a reader found untrue
// (C1 to C18), each on a state of the page made for it. What Settings says is read in the web list and in the model
// native Settings draws. FP149_PAGE and FP149_ONLY: tests/lib/planned.js.
const { serial, J, eq, assert, at, add, MON, TUE, WED, THU, wk, sess, plan, none, store, using } = require('../lib/planned');

const PPL2 = ['Push', 'Pull', 'Legs', 'Push', 'Pull', 'Legs', 'Rest'];
const KEY = { kt_apikey: 'sk-ant-api03-test' };
const prompt = (p) => p.evaluate(() => buildSystemPrompt());
const line = (t, re) => (t.split('\n').filter((l) => re.test(l))[0] || '').trim();
// a row of Settings: [what the web list says, what native Settings' model says], null where it is not there
const row = (p, title, id) => p.evaluate(([title, id]) => {
  if (currentTab !== 'settings') switchTab('settings');
  const w = [...document.querySelectorAll('#screen .settings-row')].filter((r) => { const t = r.querySelector('.settings-row-title'); return t && t.textContent === title; })[0];
  const q = (s) => { const e = w && w.querySelector(s); return e ? e.textContent : ''; };
  let n = null; _settingsModel(1).sections.forEach((s) => s.rows.forEach((r) => { if (r.id === id) n = r; }));
  return [w ? [title, q('.settings-row-sub'), q('.settings-row-val')] : null, n ? [n.title, n.sub || '', n.value || ''] : null];
}, [title, id]);
const sheet = (p, sel) => p.$eval(sel, (e) => e.textContent.replace(/\s+/g, ' ').trim());
const asked = (p) => p.evaluate(() => { const s = [...document.querySelectorAll('.kt-close-sheet')].pop(), t = (c) => { const e = s.querySelector(c); return e ? e.textContent : ''; }; return [t('.kt-close-sheet-ttl'), t('.kt-close-sheet-sub'), s.querySelector('[id$="ok"]').textContent.trim()]; });
const yes = (p) => p.evaluate(() => { [...document.querySelectorAll('.kt-close-sheet')].pop().querySelector('[id$="ok"]').click(); });

// ── C1, C2. A lift's page in the library ─────────────────────────────────────
const lib = (p, name) => p.evaluate((name) => {
  openExLib(name); const d = document.querySelector('#exlibList [onclick^="event.stopPropagation"]'), x = (e) => e.textContent.replace(/\s+/g, ' ').trim();
  const top = [...d.querySelectorAll('.kt-mono')].filter((e) => /^TOP SET/.test(e.textContent))[0];
  const hd = d.querySelector('.kt-ledger-hd'), rows = []; for (let e = hd && hd.nextElementSibling; e; e = e.nextElementSibling) rows.push([...e.children].map(x));
  const chip = [...d.querySelectorAll('.kt-mono')].filter((e) => / SESSIONS$/.test(e.textContent))[0];
  return { top: top ? x(top.nextElementSibling) : null, rows: rows, chip: chip ? chip.textContent : null, bars: d.querySelectorAll('.kt-bars .bar').length };
}, name);
serial('C1: the top set in the library has its own reps, and the ledger each set\u2019s', async () => {
  const s = store({ kt_sessions: [sess(TUE, 'Push', { 'Barbell Bench Press': [[135, 12], [155, 8], [185, 5]] }), sess(MON, 'Push', { 'Barbell Bench Press': [[180, 5], [180, 5]] })] });
  await using({ seed: plan({ seed: s }) }, async (app, p) => {
    const d = await lib(p, 'Barbell Bench Press');
    eq([d.top, d.rows, d.chip, d.bars], ['185lb \u00d7 5', [['Dec 15, 2026 \u00b7 Push', '3\u00d7(12/8/5) \u00b7 185 LB @ RPE 8'], ['Dec 14, 2026 \u00b7 Push', '2\u00d75 \u00b7 180 LB @ RPE 8']], '+5 LB \u00b7 2 SESSIONS', 2], 'in lb');
  });
  await using({ seed: plan({ seed: Object.assign({ kt_unit_w: 'kg' }, s) }) }, async (app, p) => eq((await lib(p, 'Barbell Bench Press')).top, '84kg \u00d7 5', 'in kg'));
});
serial('C2: a top set and its back-offs are one workout, with nothing to compare', () => using({ seed: plan({ seed: store({ kt_sessions: [(() => {
  const s = sess(TUE, 'Push', { 'Barbell Bench Press': [[205, 3]] }); s.exercises.push(sess(TUE, 'Push', { 'Barbell Bench Press': [[165, 8], [165, 8]] }).exercises[0]); return s; })()] }) }) }, async (app, p) => {
  const d = await lib(p, 'Barbell Bench Press');
  eq([d.top, d.rows, d.chip, d.bars], ['205lb \u00d7 3', [['Dec 15, 2026 \u00b7 Push', '3\u00d7(3/8/8) \u00b7 205 LB @ RPE 8']], null, 0], 'one workout');
}));

// ── C3. What the + tab has ───────────────────────────────────────────────────
const REST = ' Other activities stay reachable in the + tab. Run and Body are not in it, so keep the ones you log.';
serial('C3: the Log tabs say that Run and Body are not in the + tab', () => using({ seed: plan({ seed: { kt_log_tabs: '["Yoga"]' } }) }, async (app, p) => {
  eq(await p.evaluate(() => { openLogTabsEditor(); return document.querySelector('#logTabsSheetList > div').textContent; }), '1 of 3 pinned \u2014 these sit between Workout and +.' + REST, 'the sheet');
  eq(await p.evaluate(() => _settingsModel(1).pages.filter((x) => x.id === 'tabs')[0].sections[0].rows[0].text), 'Pick up to 3. They sit between Workout and + on the Log tab.' + REST, 'native Settings');
}));

// ── C4 to C6, C17. The coach's prompt ────────────────────────────────────────
serial('C4: a day of the plan is ticked when it was trained as often as it stands in the week', async () => {
  const tick = async (seed, now) => { let r; await using({ now: at(now || THU), seed }, async (app, p) => { const t = await prompt(p); r = [line(t, /^PUSH.*:$/), line(t, /^PULL.*:$/)]; }); return r; };
  const logs = (...a) => store({ kt_sessions: a });
  eq(await tick(plan({ days: PPL2, seed: logs(sess(MON, 'Push')) })), ['PUSH (1 of 2 done):', 'PULL:'], 'once of twice');
  eq(await tick(plan({ days: PPL2, seed: logs(sess(THU, 'Push'), sess(TUE, 'Pull'), sess(MON, 'Push')) })), ['PUSH \u2713:', 'PULL (1 of 2 done):'], 'twice');
  eq(await tick(plan({ days: PPL2, seed: logs(sess(MON, 'Push'), sess(MON, 'Push')) })), ['PUSH (1 of 2 done):', 'PULL:'], 'two on Monday: Thursday\u2019s is still to do');
  eq(await tick(plan({ seed: logs(sess(MON, 'Push'), sess(add(MON, -2), 'Pull')) })), ['PUSH \u2713:', 'PULL:'], 'once a week, and last week\u2019s does not count');
  eq(await tick(plan({ week: 1, monday: wk(1), seed: logs(sess(WED, 'Push', null, { week: 1 })) })), ['PUSH:', 'PULL:'], 'before the start');
});
serial('C5: in week 1 the coach is told nothing of weeks gone by', async () => {
  const PAST = /earlier weeks are|Do NOT include weeks|Past weeks|Weeks before the current/;
  await using({ seed: plan({ week: 1 }) }, async (app, p) => {
    const t = await prompt(p); assert(!PAST.test(t), 'week 1: ' + line(t, PAST));
    assert(/covering ONLY weeks 1 through 12 \(the user is on week 1 of 12\)\. Do NOT split/.test(t), 'what it may write: ' + line(t, /Rewrite \/ regenerate/));
  });
  await using({ seed: plan({ week: 2 }) }, async (app, p) => {
    const t = await prompt(p);
    assert(/weeks 2 through 12 \(the user is on week 2 of 12; earlier weeks are already completed and will be rejected\)\. Do NOT include weeks 1\.\.1 in the array\. Do NOT split/.test(t) && /Past weeks \(1\.\.1\) are HISTORY/.test(t) && /Weeks before the current one are locked/.test(t), 'week 2, as before: ' + line(t, /Rewrite \/ regenerate/));
  });
  await using({ seed: none() }, async (app, p) => { const t = await prompt(p); assert(!PAST.test(t) && !/the user is on week/.test(t), 'no programme: ' + line(t, /Rewrite \/ regenerate/)); });
});
serial('C6: the coach sends the owner to the stepper that is there', async () => {
  await using({ seed: plan({ seed: store({ kt_sessions: [sess(MON)] }) }) }, async (app, p) => {
    const t = await prompt(p);
    assert(t.indexOf('They can also change it themselves on the Progress tab, under History: Programme week, \u2212 / + (it shows once a workout, run or activity is logged).') > 0 && !/on the Log tab/.test(line(t, /The week counter is/)), 'told: ' + line(t, /The week counter is/).slice(-200));
    await app.tab('progress'); assert(/Programme week/.test(await app.words('#screen')), 'and there it is');
  });
  await using({ seed: none(store({ kt_sessions: [sess(MON)] })) }, async (app, p) => assert(!/change it themselves/.test(await prompt(p)), 'with no programme there is none'));
});
serial('C17: a block without a note is named alone', async () => {
  await using({ seed: plan({}) }, async (app, p) => eq(line(await prompt(p), /^BLOCK:/), 'BLOCK: ' + await p.evaluate(() => getWkData().bName), 'no note'));
  await using({ seed: plan({ edit: (r) => { r.weeks[5].wkNote = 'Heavy triples.'; } }) }, async (app, p) => assert(/^BLOCK: \S+ \u2014 Heavy triples\.$/.test(line(await prompt(p), /^BLOCK:/)), 'with one'));
});

// ── C7, C8, C14. Rows of Settings ────────────────────────────────────────────
const EXPORT = ['Export backup', 'Logs, programme, profile and Coach chat'];
serial('C7: the backup is called a backup, and says what is in it', () => using({ native: true, seed: plan({ seed: Object.assign({ kt_coach_msgs: J([{ role: 'user', content: 'Hi' }]), kt_profile: J({ injuries: 'knee' }) }, KEY) }) }, async (app, p) => {
  const r = await row(p, EXPORT[0], 'data.export'); eq([r[0] && r[0].slice(0, 2), r[1] && r[1].slice(0, 2)], [EXPORT, EXPORT], 'the row');
  const file = await p.evaluate(() => buildBackupJSON());
  assert(['kt_sessions', 'kt_routine', 'kt_profile', 'kt_coach_msgs'].every((k) => file[k]) && !file.kt_apikey, 'and that is in it: ' + Object.keys(file));
  await p.evaluate(() => { Capacitor.Plugins.Filesystem = {}; window._autoBackupIfDue = () => Promise.reject(new Error('x')); runAutoBackupNow(); }); await app.wait(50);
  eq(await app.toast(), ['Backup failed \u2014 use Export backup', true], 'a failed backup');
  await p.evaluate(() => openWorkflow()); assert(!/session log/i.test(await p.evaluate(() => document.body.textContent.replace(/[\s\S]*Back up now and then/, '').slice(0, 300))) && await p.evaluate(() => /Data \u2192 Export backup/.test(document.body.textContent)), 'How the app works');
}));
serial('C8: nearly full, Settings says what frees space', () => using({ seed: plan({}) }, async (app, p) => {
  const NEAR = 'Near the 5 MB limit \u2014 clear the Coach chat to free space';
  await p.evaluate(() => { localStorage.setItem('kt_cached_html', new Array(2200001).join('x')); render(); });
  const r = await row(p, 'Storage', 'data.storage'); eq([r[0][1], r[1][1]], [NEAR, NEAR], 'Storage');
  eq(await p.evaluate(() => { localStorage.setItem('kt_last_seen_build', '20991231-1'); localStorage.setItem('kt_cached_err', '1'); return _buildStatus(); }), 'Latest content couldn\u2019t be stored \u2014 free space (clear the Coach chat) and reopen', 'App build');
}));
serial('C14: the library\u2019s count has the owner\u2019s own exercises', () => using({ seed: plan({ seed: store({ kt_custom_ex: [{ name: 'Sandbag Toss', cat: 'Push', muscles: 'Shoulders', equip: 'Sandbag', desc: '', tips: [], _custom: true }] }) }) }, async (app, p) => {
  const n = await p.evaluate(() => getAllExercises().length), r = await row(p, 'Exercise library', 'programme.library');
  assert(n === await p.evaluate(() => EXERCISE_DB.length) + 1, 'the list: ' + n); eq([r[0][2], r[1][2]], [n + ' \u00b7 TIPS & CUES', n + ' exercises'], 'the row');
}));

// ── C9. Where a lift is heading ──────────────────────────────────────────────
serial('C9: a lift holds only when every working week holds it; else its turn is named too', async () => {
  const heads = (loads, unit, light) => (async () => { let r; await using({ seed: plan({ seed: unit ? { kt_unit_w: unit } : {}, edit: (r) => { r.weeks.forEach((w, i) => { w.push[0].weight = loads[Math.max(0, i - 5)]; w.push[0].isMain = true; }); if (light) r.weeks[light - 1].bName = 'DELOAD'; } }) }, async (app, p) => {
    r = await p.evaluate(() => { const n = getCustomRoutine().weeks[5].push[0].name; openRoutines(); const c = [...document.querySelectorAll('#rt-card-Push .kt-rt-open')].filter((b) => b.dataset.n === n)[0].querySelector('.kt-rt-h'); return [n, c ? c.textContent : '']; });
    const a = line(await prompt(p), /^\s*AHEAD/); assert(a === 'AHEAD ' + r[0] + ': ' + r[1].replace('\u2192 ', 'to '), 'the coach is told the same: ' + a); }); return r[1]; })();
  const D = ' \u00b7 100 lb in deload wk 12';
  eq(await heads([160, 175, 185, 190, 170, 160, 100]), '\u2192 190 lb by wk 9 \u00b7 160 lb by wk 11' + D, 'up and back');
  eq(await heads([160, 165, 170, 175, 180, 185, 100]), '\u2192 185 lb by wk 11' + D, 'a climb');
  eq(await heads([160, 160, 160, 160, 160, 160, 100]), 'holds through wk 11' + D, 'the same all the way');
  eq(await heads([160, 150, 140, 150, 155, 160, 100]), '\u2192 140 lb by wk 8 \u00b7 160 lb by wk 11' + D, 'down and back');
  eq(await heads([160, 160, 0, 0, 160, 160, 100]), '\u2192 160 lb by wk 11' + D, 'off for two weeks in between');
  eq(await heads([160, 160, 100, 160, 160, 160, 100], '', 8), 'holds through wk 11 \u00b7 100 lb in deload wk 8', 'a lighter week in between is no gap');
  eq(await heads([160, 175, 185, 190, 170, 165, 100], 'kg'), '\u2192 86 kg by wk 9 \u00b7 75 kg by wk 11 \u00b7 45.5 kg in deload wk 12', 'in kg');
});

// ── C10. The next round before this one ──────────────────────────────────────
serial('C10: before the start the next round\u2019s sheet counts no weeks left', async () => {
  const note = (p) => p.evaluate(() => { openNextRound(); return document.querySelector('#nrSheet .kt-rt-note').textContent; });
  await using({ now: at(THU), seed: plan({ week: 1, monday: wk(1) }) }, async (app, p) => eq(await note(p), 'This programme starts Mon, Dec 21 and has 12 weeks. Starting the next round replaces it. The round is built on the morning it starts, so sessions before then still count.', 'before'));
  await using({ now: at(THU), seed: plan({ week: 1 }) }, async (app, p) => assert(/^This programme has 11 weeks left after this one\. Starting the next round ends it early\./.test(await note(p)), 'under way, as before'));
});

// ── C11. With no programme ───────────────────────────────────────────────────
const OLD = (r) => [{ id: 7, archivedAt: add(MON, -40), routine: JSON.parse(r) }];
serial('C11: with no programme nothing is said to be archived', async () => {
  for (const key of [false, true]) await using({ seed: none(key ? KEY : {}) }, async (app, p) => {
    const r = await row(p, 'New programme', 'programme.new'), sub = 'Build a starter plan or one with the Coach'; eq([r[0][1], r[1][1]], [sub, sub], 'the row');
    await p.evaluate(() => startNewProgramme()); eq(await asked(p), ['Start a new programme?', 'Your chat with the Coach will be cleared for good. ' + (key ? 'The Coach will build your new one.' : 'Then build a starter plan or connect the Coach.'), 'Start fresh'], 'the question');
    await yes(p); eq(await app.toast(), [key ? 'Ask the Coach to build your programme' : 'Build a starter plan or connect the Coach', false], 'after it'); eq(await app.get('kt_routine_archive'), null, 'and nothing was');
  });
  const cr = plan({}).kt_routine;
  await using({ seed: none(store({ kt_routine_archive: OLD(cr) })) }, async (app, p) => {
    await p.evaluate(() => openRoutineArchiveModal()); eq(await sheet(p, '#routine-archive-modal p'), 'Previous programmes.', 'the history');
    await p.evaluate(() => restoreArchivedRoutine(7)); eq(await asked(p), ['Restore this programme?', '', 'Restore'], 'its question');
  });
  await using({ seed: plan({ seed: store({ kt_routine_archive: OLD(cr) }) }) }, async (app, p) => {
    const r = await row(p, 'New programme', 'programme.new'); eq([r[0][1], r[1][1]], ['Archive current and generate fresh', 'Archive current and generate fresh'], 'with one: as before');
    await p.evaluate(() => openRoutineArchiveModal()); eq(await sheet(p, '#routine-archive-modal p'), 'Previous programmes. Restoring one will archive your current first.', 'the history');
    await p.evaluate(() => startNewProgramme()); eq((await asked(p))[2], 'Archive & start fresh', 'the question'); await yes(p); eq((await app.toast())[0], 'Programme archived. Build a starter plan or connect the Coach', 'after it');
  });
});

// ── C12. Restore previous programme ──────────────────────────────────────────
serial('C12: Restore previous programme shows while there is another one to restore', () => using({ seed: plan({ seed: KEY }) }, async (app, p) => {
  const there = async () => [...(await row(p, 'Restore previous programme', 'programme.restore')).map(Boolean),
    await p.evaluate(() => { const was = [currentTab, coachView]; coachMessages = []; currentTab = 'coach'; coachView = 'chat'; render(); const c = [...document.querySelectorAll('.kt-chat-prog button')].some((b) => /Restore previous/.test(b.textContent)), m = _coachModel().empty.programme.actions.some((a) => a.do === 'restorePrevious'); currentTab = was[0]; coachView = was[1]; render(); return c && m; })];
  const change = () => p.evaluate(() => { _commitRoutine((cr) => { cr.weeks[5].push[0].sets = 9; return 1; }, { undoLabel: 'Push changed', scope: 'routines' }); });
  eq(await there(), [false, false, false], 'nothing changed yet');
  await change(); eq(await there(), [true, true, true], 'changed');
  await p.click('#toast button'); assert((await app.get('kt_routine_backup')).weeks, 'the copy is still kept'); eq(await there(), [false, false, false], 'taken back');
  await change(); await p.evaluate(() => restoreRoutineBackup()); await yes(p); eq(await there(), [true, true, true], 'restored: the other one waits');
}));
const restore = async (p) => { await p.click('#screen .settings-row:has-text("Restore previous programme")'); await yes(p); };
serial('C12: the same programme on another week is one to go back to', () => using({ seed: plan({ week: 4, edit: (r) => { r.inUseFrom = wk(-3); }, seed: store({ kt_sessions: [sess(MON, 'Push', null, { week: 4 })] }) }) }, async (app, p) => {
  const there = async () => (await row(p, 'Restore previous programme', 'programme.restore')).map(Boolean), clock = () => p.evaluate(() => [currentWeek, _programmeStarted(), _weekAnchor()]);
  await p.evaluate(() => startNewProgramme()); await yes(p); await p.evaluate(() => restoreArchivedRoutine(getRoutineArchive()[0].id)); await yes(p);
  eq([await clock(), await there()], [[1, false, wk(1)], [true, true]], 'brought back from Programme history it begins again');
  await restore(p); eq([await clock(), await there()], [[4, true, MON], [true, true]], 'one tap: the week it was on');
  await p.evaluate(() => { _setWeek(1, _nextMonday(todayISO())); render(); }); eq(await there(), [false, false], 'on the week the copy has, there is nothing to change');
}));
serial('C12: so is one that had ended, when its last week has only begun', () => using({ seed: plan({ week: 12, edit: (r) => { r.inUseFrom = wk(-13); }, seed: { kt_final_since: wk(-2) } }) }, async (app, p) => {
  const there = async () => (await row(p, 'Restore previous programme', 'programme.restore')).map(Boolean), ended = () => p.evaluate(() => [currentWeek, _roundInfo().ended]);
  await p.evaluate(() => startNewProgramme()); await yes(p); await p.evaluate(() => restoreArchivedRoutine(getRoutineArchive()[0].id)); await yes(p);
  await p.evaluate(() => { _setWeek(12); render(); }); eq([await ended(), await there()], [[12, false], [true, true]], 'back from Programme history and stepped to its last week');
  await restore(p); eq(await ended(), [12, true], 'as it was');
}));
serial('C12: a working weight alone is one too, until it is what it was', () => using({ seed: plan({ edit: (r) => r.weeks.forEach((w) => { w.push[4].weight = 0; }), seed: Object.assign(store({ kt_weights: { 'Lateral Raise': 15 } }), KEY) }) }, async (app, p) => {
  const there = async () => (await row(p, 'Restore previous programme', 'programme.restore')).map(Boolean), set = (w) => p.evaluate((w) => { _coachTurnScope = 'turn:' + w; executeCoachTool('set_exercise_weight', { name: getCustomRoutine().weeks[5].push[4].name, weight: w }); _coachTurnScope = null; _routineScope = null; render(); }, w);
  const name = await p.evaluate(() => getCustomRoutine().weeks[5].push[4].name), now = async () => (await app.get('kt_weights'))[name];
  eq(name, 'Lateral Raise', 'the demo\u2019s fifth lift'); await set(30); eq([await now(), await there()], [30, [true, true]], 'set by the Coach');
  await restore(p); eq(await now(), 15, 'and put back');
  await set(30); await p.evaluate((n) => { const w = getWeights(); w[n] = 40; lsSet('kt_weights', w); render(); }, name); eq(await there(), [false, false], 'moved on since: it would change nothing');
}));

// ── C13. Building a day ──────────────────────────────────────────────────────
serial('C13: a day built in the last week goes into that week', async () => {
  const said = (week) => { let r; return using({ seed: plan({ week, days: ['Push', 'Rest', 'Arms', 'Rest', 'Legs', 'Rest', 'Rest'], edit: (r) => r.weeks.forEach((w) => { w.arms = []; }), seed: week === 12 ? { kt_final_since: MON } : {} }) }, async (app, p) => {
    r = await p.evaluate(() => { openBuildDay('Arms'); const a = document.querySelector('#bdSheet .kt-bd-sub').textContent; closeBuildDay(); openRoutines(); return [a, document.querySelector('#rtSheet .kt-rt-sub').textContent.replace(/^.*?\. /, '')]; }); }).then(() => r); };
  const PICKED = 'Picked from your library, at the loads you have used where there are any. ';
  eq(await said(6), [PICKED + 'It goes into week 6 and every week after, and climbs with the programme.', 'A change here goes into week 6 and every week after, and keeps the programme\u2019s climb.'], 'week 6');
  eq(await said(12), [PICKED + 'It goes into week 12, the last of the programme.', 'A change here goes into week 12, the last of the programme.'], 'the last week');
});

// ── C15. A starter plan is no coach's ────────────────────────────────────────
serial('C15: Routines speaks of the plan under a starter plan, of the coach under the coach\u2019s', async () => {
  const read = (mark) => { let r; return using({ seed: plan({ edit: mark }) }, async (app, p) => {
    r = await p.evaluate(async () => {
      const n = getCustomRoutine().weeks[5].push.map((x) => x.name), o = {}, card = () => document.getElementById('rt-card-Push'), said = () => document.getElementById('toast').firstChild.textContent;
      _commitRoutine((cr) => _progCarryLoad(cr, 'push', n[0], 5, 300, { markOwner: true }), { scope: 'routines' });
      _commitRoutine((cr) => _progRemove(cr, 'push', n[1], 5), { scope: 'routines' });
      openRoutines(); o.lines = [...card().querySelectorAll('.kt-rt-coach')].map((e) => e.textContent.replace(/: .* lb/, ': \u2026 lb')); o.reset = card().querySelector('.kt-rt-reset').textContent;
      _rtUseCoach('Push', n[0]); o.used = said().replace(n[0], '\u2026'); _rtRestoreRemoved('Push'); o.back = said();
      _commitRoutine((cr) => _progCarryLoad(cr, 'push', n[0], 5, 300, { markOwner: true }), { scope: 'routines' });
      _rtResetDay('Push'); const q = [...document.querySelectorAll('.kt-close-sheet')].pop(); o.ask = q.querySelector('.kt-close-sheet-sub').textContent; q.querySelector('[id$="ok"]').click(); o.done = said(); return o;
    }); }).then(() => r); };
  eq(await read((r) => { r.name = 'Your starter block'; }), { lines: ['Plan: \u2026 lb Use the plan\u2019s', '1 lift of the plan removed \u00b7 Restore'], reset: 'Reset Push to the plan\u2019s version', used: '\u2026 back to the plan\u2019s version', back: 'Plan lifts restored',
    ask: 'Your changes to Push from week 6 on go back to the plan\u2019s version. Undo stays available for a few seconds.', done: 'Push reset to the plan\u2019s version' }, 'a starter plan');
  eq(await read(() => {}), { lines: ['Coach: \u2026 lb Use coach\u2019s', '1 coach lift removed \u00b7 Restore'], reset: 'Reset Push to the coach\u2019s version', used: '\u2026 back to the coach\u2019s version', back: 'Coach lifts restored',
    ask: 'Your changes to Push from week 6 on go back to the coach\u2019s version. Undo stays available for a few seconds.', done: 'Push reset to the coach\u2019s version' }, 'the coach\u2019s: as before');
});
serial('C15: and so does the coach\u2019s prompt', async () => {
  const mark = (name) => { let r; return using({ seed: plan({ edit: (r) => { if (name) r.name = name; } }) }, async (app, p) => { await p.evaluate(() => { const n = getCustomRoutine().weeks[5].push[0].name; _commitRoutine((cr) => _progCarryLoad(cr, 'push', n, 5, 300, { markOwner: true }), { scope: 'routines' }); }); r = ((await prompt(p)).match(/\[edited by the user; \S+ \S+/) || [''])[0]; }).then(() => r); };
  eq([await mark('Your starter block'), await mark()], ['[edited by the user; the plan', '[edited by the user; you had'], 'who had it otherwise');
});

// ── C10 too. Settings' Routines row ──────────────────────────────────────────
serial('Settings\u2019 Routines row names no week of a programme that has not begun', async () => {
  const said = (o) => { let r; return using(o, async (app, p) => { r = (await row(p, 'Routines', 'programme.routines')).map((x) => x[2]); }).then(() => r); };
  eq(await said({ now: at(THU), seed: plan({ week: 1, monday: wk(1) }) }), ['STARTS MON', 'Starts Mon'], 'before');
  eq(await said({ now: at(THU), seed: plan({ week: 1 }) }), ['WEEK 1 OF 12', 'Week 1 of 12'], 'begun: as before');
  eq(await said({ seed: none() }), ['NOT SET', 'Not set'], 'none');
});

// ── C16. Exchanges ───────────────────────────────────────────────────────────
serial('C16: an exchange is a question of the owner\u2019s', async () => {
  const U = (c) => ({ role: 'user', content: c }), A = (c, o) => Object.assign({ role: 'assistant', content: c }, o || {}), STOP = A('Stopped.', { _local: true, _stopped: true });
  const hub = async (msgs) => { let r; await using({ seed: plan({ seed: Object.assign({ kt_coach_msgs: J(msgs) }, KEY) }) }, async (app, p) => { await app.tab('coach');
    r = await p.evaluate(() => { const s = _coachHomeScreen(); return [document.querySelector('#screen .kt-hero-body').textContent, s.groups[0].rows[0].sub]; }); assert((await app.words('#screen')).indexOf(r[1]) > 0, 'the row says the model\u2019s line: ' + r[1]); }); return r; };
  const NEXT = 'Pick up where you left off, or start a new thread.';
  eq(await hub([U('How was my week?'), A('Good.'), U('And the runs?'), A('They', { _partial: 1 }), STOP]), ['2 exchanges so far. ' + NEXT, '2 exchanges \u00b7 Stopped.'], 'a note and a reply cut short are none');
  eq(await hub([U('Hi'), A('Hello.')]), ['1 exchange so far. ' + NEXT, '1 exchange \u00b7 Hello.'], 'one');
  eq(await hub([STOP]), [NEXT, 'Stopped.'], 'none left: no count');
  eq((await hub(Array.from({ length: 60 }, (_, i) => (i % 2 ? A('Reply.') : U('Question?')))))[1], '30+ exchanges \u00b7 Reply.', 'at the history\u2019s cap');
});

// ── C18. A day's suggested name ──────────────────────────────────────────────
serial('C18: a day of shoulder or triceps work is not called Chest', async () => {
  const L = (...n) => (r) => r.weeks.forEach((w) => { w.push = n.map((name) => ({ name, sets: 3, reps: 10, rpe: 8, weight: 50 })); });
  for (const [names, want] of [[['Overhead Press', 'DB Lateral Raise'], 'Shoulders'], [['Barbell Bench Press', 'Tricep Pushdown'], 'Chest + Arms'], [['Tricep Pushdown', 'Skull Crushers'], null], [['Barbell Bench Press', 'Incline Dumbbell Press'], 'Chest'], [['Barbell Bench Press', 'Overhead Press', 'Tricep Pushdown'], 'Chest + Shoulders + Arms']])
    await using({ seed: plan({ edit: L(...names) }) }, async (app, p) => {
      const r = await p.evaluate(() => { switchTab('settings'); _schedPick(0); const b = [...document.querySelectorAll('#screen .kt-sched-editor button')].filter((x) => /^Use /.test(x.textContent))[0]; return [b ? b.textContent : null, (_settingsModel(1).pages.filter((x) => x.id === 'day.mon')[0].sections[1].rows[1] || {}).title || null]; });
      const said = want && 'Use \u201c' + want + '\u201d'; eq(r, [said, said], names.join(', ') + (want ? '' : ': Arms, and that is another day\u2019s name'));
    });
});
