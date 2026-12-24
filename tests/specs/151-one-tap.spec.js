// Two quick taps, one thing (web 20261223-84): the second tap of a quick double tap presses only what the first one pressed.
// Where the first put something else under the finger (the next row of a list, the question its button asks, the tab bar
// behind a closed sheet) it presses nothing, so two quick taps end where one ends; a stepper counts both, and its buttons
// stay under the finger. On iOS this was a second weigh-in deleted (real taps, .3 s apart). Keys, VoiceOver, a mouse's single
// clicks, another place and a tap made after the screen has stood for a third of a second are as ever.
// And one tap, one thing where a field is left for a button or another field (H, web 20261224-6): the field saves, the button acts
// and the other field has the keys.
// FP151_PAGE and FP151_ONLY: tests/lib/planned.js. FP151_ENGINE=webkit runs the cases in Playwright's WebKit: never a pass of the spec.
const pw = require('playwright'), ENGINE = process.env.FP151_ENGINE, launch = pw.chromium.launch.bind(pw.chromium);
pw.chromium.launch = (o) => (ENGINE ? pw[ENGINE].launch(o) : launch(o));
if (ENGINE) { process.exitCode = 1; process.on('exit', () => console.error('  FP151_ENGINE is set: not a pass of spec 151')); }
const { serial, J, eq, assert, add, MON, WED, sess, sport, weighed, newest, plan, none, store, using } = require('../lib/planned');

const phone = (w, h) => ({ viewport: { width: w, height: h }, hasTouch: true, isMobile: true });
// What lay under each click, before the page's own say (window hears it first): the control, and of how many records or which
// lift it was one. And the same number for every random thing drawn.
const INIT = `(() => { window.__under = []; let n = 7; Math.random = () => (n = (n * 16807) % 2147483647) / 2147483647;
  const about = () => ['kt_bw', 'kt_measurements', 'kt_sports'].map((k) => (JSON.parse(localStorage.getItem(k) || '[]') || []).length).concat(cfDraftMoves.length, runnerExIdx).join('.');
  window.addEventListener('click', (e) => { const c = e.target.closest('[onclick],button,input'); window.__under.push(c ? [c.getAttribute('onclick') || c.id, c.getAttribute('aria-label') || c.textContent.trim().slice(0, 30), about()].join(' ') : 'nothing'); }, true); })();`;
const boot = (seed, size, more) => Object.assign({ page: phone(...(size || [430, 932])), init: INIT, seed }, more || {});
const top = (p, sel) => p.$eval(sel, (e) => Math.round(e.getBoundingClientRect().top));
// the middle of a button, once a sheet has come to rest
const spot = async (p, sel) => { for (let i = 0, was; i < 20; i++) { const t = await top(p, sel).catch(() => null); if (t !== null && t === was) break; was = t; await p.waitForTimeout(100); } return p.evaluate((sel) => { const e = document.querySelector(sel); if (!e) throw new Error('not on the screen: ' + sel); e.scrollIntoView({ block: 'center' }); const r = e.getBoundingClientRect(), x = r.left + r.width / 2, y = r.top + r.height / 2; if (!e.contains(document.elementFromPoint(x, y))) throw new Error('covered: ' + sel); return [x, y]; }, sel); };
const tap = async (app, at, times, gap) => { await app.page.evaluate(() => { window.__under = []; }); for (let i = 0; i < times; i++) { if (i) await app.wait(gap); await app.page.touchscreen.tap(...at); } };
const under = (p) => p.evaluate(() => window.__under);
// Where the app stands: what is stored (clocks and ids out of it), the words of every layer on the screen, the open workout.
const stands = (p) => p.evaluate(() => {
  const out = {}, calm = (s) => s.replace(/\b1[6-9]\d{11}\b/g, '0').replace(/_ktcs_\w+/g, 'ask');
  for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); if (/^kt_/.test(k) && !/^kt_(last_open|wch_log|runner_draft|progress_hero)/.test(k)) out[k] = calm(localStorage.getItem(k)); }
  out.on = [...document.querySelectorAll('.kt-sheet-overlay,.kt-close-sheet,.ex-modal-bg,#runner-ex-edit-modal,#starterOverlay,#runner-root,#screen')].filter((e) => { const r = e.getBoundingClientRect(); return r.width && r.height; }).map((e) => calm((e.id || e.className) + ': ' + e.innerText).replace(/\d+:\d\d/g, '#:##').replace(/\s+/g, ' '));
  out.focus = document.activeElement.id;
  out.at = [currentTab, logSubTab, coachView, J2(runnerCompleted), runnerExIdx, runnerResting, runnerRestTotal]; function J2(x) { return JSON.stringify(x); }
  return out;
});

// ── A. Two quick taps end where one ends ─────────────────────────────────────
const bw = store({ kt_bw: newest([0, 1, 2, 3, 4, 5, 6, 7].map((i) => weighed(add(MON, -7 * i), 180 + i))) });
const CHAT = store({ kt_apikey: 'sk-ant-api03-test', kt_coach_msgs: [{ role: 'user', content: 'Hi', at: 1 }] });
const SS = (r) => r.weeks.forEach((w) => { w.pull.forEach((x) => { delete x.ss; }); w.pull[0].ss = true; });
const lift = async (app, p, day) => { await p.evaluate((d) => { openDeckRunner(d); runnerEngaged = true; paintRunner(); }, day || 'Pull'); await app.wait(200); };
// a sheet stands over the page, and this lies behind its scrim: where the finger goes
const beside = (sel) => async (app, p) => { await p.evaluate((sel) => { const r = document.querySelector(sel).getBoundingClientRect(); window.__beside = [r.left + r.width / 2, r.top + r.height / 2]; openThemeSheet(); }, sel); await app.wait(300); };
const FLOWS = {
  'a weigh-in is deleted: the next one lies under the finger': [boot(plan({ seed: bw })), (app) => app.sub('Body'), '#screen [onclick^="deleteBodyWeight("]', (s) => eq(JSON.parse(s.kt_bw).map((x) => x.weight), [181, 182, 183, 184, 185, 186, 187], 'the weigh-ins left')],
  'an activity is deleted: the next one': [boot(plan({ seed: store({ kt_sports: newest([0, 1, 2].map((i) => sport(add(MON, -7 * i), 'Swimming'))) }) })), (app) => app.sub('+'), '#screen [onclick^="deleteSportLog("]', (s) => eq(JSON.parse(s.kt_sports).length, 2, 'the activities left')],
  'a weigh-in filed twice goes: its twin': [boot(plan({ seed: store({ kt_bw: [weighed(MON, 180), weighed(MON, 180), weighed(add(MON, -7), 181)] }) })), (app) => app.sub('Body'), '#screen [onclick^="deleteBodyWeight("]', (s) => eq(JSON.parse(s.kt_bw).map((x) => x.weight), [180, 181], 'the weigh-ins left')],
  'the measurements of a day go: those taken later that day': [boot(plan({ seed: store({ kt_measurements: [{ date: MON, arms: 14 }, { date: MON, waist: 33 }].concat([1, 2, 3, 4].map((i) => ({ date: add(MON, -7 * i), waist: 33 + i }))) }) })), (app) => app.sub('Body'), '#screen [onclick^="deleteMeasurement("]', (s) => eq(JSON.parse(s.kt_measurements).slice(0, 2).map((x) => x.waist), [33, 34], 'the measurements left')],
  'a move of a WOD goes: the same move further on': [boot(plan()), async (app, p) => { await p.evaluate(() => { logSubTab = 'sport'; render(); pickSport('CrossFit'); ['Thrusters', 'Thrusters', 'Pull-ups'].forEach((n) => addCFMove(n)); render(); }); await app.wait(200); }, '#screen [onclick^="cfDraftMoves.splice("]', (s, p) => p.evaluate(() => cfDraftMoves.map((m) => m.name)).then((m) => eq(m, ['Thrusters', 'Pull-ups'], 'the moves left'))],
  'a lift is skipped: the next one\u2019s Skip': [boot(plan()), async (app, p) => { await p.evaluate(() => openDeckRunner('Pull')); await app.wait(300); }, '#runner-root .kt-r-skip-ex', (s) => eq(s.at[4], 1, 'the lift on the card')],
  'the Coach\u2019s model is switched: the switch back': [boot(plan({ seed: CHAT })), async (app, p) => { await app.tab('coach'); await p.evaluate(() => { coachView = 'chat'; render(); }); await app.wait(200); }, '#screen [onclick^="setCoachModel("]', (s, p) => p.evaluate(() => _coachModelName(coachModel)).then((m) => eq(m, 'Haiku 4.5', 'the model'))],
  'a sheet asks: its answer': [boot(plan({ week: 12 })), async (app, p) => { await p.evaluate(() => openNextRound()); await app.wait(300); }, '#nrSheet [onclick^="closeNextRound();startNewProgramme"]', (s) => assert(/Start a new programme\?/.test(s.on.join()) && s.kt_routine !== 'null' && !/"at"/.test(s.kt_routine_archive || ''), 'the question stands, nothing is archived: ' + J(s.on))],
  'a lift is taken off its day: the question\u2019s Remove': [boot(plan()), async (app, p) => { await p.evaluate(() => { openRoutines(); const b = [...document.querySelectorAll('#rtSheet .kt-rt-open')][1]; _rtOpenEdit(b.dataset.s, b.dataset.n); }); await app.wait(300); }, '#rtSheet [onclick^="_rtRemove("]', (s) => assert(/Remove Overhead Press\?/.test(s.on.join()) && !/recOut/.test(s.kt_routine), 'the question stands, the lift is on its day: ' + J(s.on))],
  'a set is logged: +30 s of its rest': [boot(plan(), [375, 667]), lift, '#runner-root .kt-eng-done', (s) => eq([s.at[3], s.at[5]], ['{"Barbell Row":1}', true], 'one set, resting')],
  'a set of a superset is logged: the other lift\u2019s set': [boot(plan({ edit: SS }), [375, 667]), lift, '#runner-root .kt-eng-done', (s) => eq([s.at[3], s.at[4], s.at[5]], ['{"Barbell Row":1}', 1, false], 'one set of the first lift, the second lift\u2019s turn')],
  'a workout begins: the tab bar': [boot(plan()), async (app, p) => { await p.evaluate(() => openSessionOverview('Pull')); await app.wait(300); }, '.kt-sheet-overlay .btn-primary,.kt-sheet-overlay button[onclick*="openDeckRunner"]', (s) => assert(s.at[0] === 'log' && /runner-root/.test(s.on.join()), 'the workout is open on Log: ' + J(s.at))],
  'a question is answered: the next one\u2019s answer': [boot(none()), async (app, p) => { await p.evaluate(() => openStarterIntake()); await app.wait(200); }, '#starterOverlay [onclick^="_siPick("]', (s) => assert(/QUESTION 2/.test(s.on.join()), 'the second question: ' + J(s.on))],
  'a sheet is put away beside it: the tab behind': [boot(plan()), beside('.log-subtab:nth-child(3)'), null, (s) => assert(!/themeSheet/.test(s.on.join()) && s.at[1] === 'workout', 'the sheet is gone, nothing behind it was pressed: ' + J(s.at))],
  'a sheet is put away beside it: the field behind': [boot(plan()), async (app, p) => { await app.sub('Body'); await beside('#bwVal')(app, p); }, null, (s) => eq([/themeSheet/.test(s.on.join()), s.focus], [false, ''], 'the sheet is gone, no keys come up')],
};
Object.keys(FLOWS).forEach((name) => serial('A: ' + name, async () => {
  const [o, go, sel, one] = FLOWS[name], got = [];
  for (const times of [1, 2]) await using(o, async (app, p) => {
    await app.wait(100); await go(app, p);
    const at = sel ? await spot(p, sel) : await p.evaluate(() => window.__beside);
    await tap(app, at, times, 120); await app.wait(500);
    got.push(await stands(p)); await one(got[got.length - 1], p, times); const u = await under(p); eq(u.length, times, 'taps heard'); if (times === 2) assert(u[0] !== u[1], 'the case is one no more: the same thing lay under both taps, ' + J(u));
  });
  eq(got[1], got[0], 'two taps end where one ends');
}));

// ── B. What is pressed again counts again, and stays under the finger ────────
const again = (name, o, go, sel, read, want) => serial('B: ' + name, async () => { for (const gap of [120, 600]) await using(o, async (app, p) => {
  await app.wait(100); await go(app, p); const at = await spot(p, sel), was = await top(p, sel), got = [await p.evaluate(read)];
  for (let i = 0; i < 3; i++) { await p.touchscreen.tap(...at); await app.wait(gap); got.push(await p.evaluate(read)); assert(Math.abs(await top(p, sel) - was) <= 2, 'the button stands where it stood, tap ' + (i + 1) + ': ' + await top(p, sel) + ', not ' + was); }
  eq(got, want, 'after each tap, ' + gap + ' ms apart');
}); });
const logs = store({ kt_progress_hero: { date: WED, pick: 'block' }, kt_sessions: newest([0, 1, 2, 3, 4].map((i) => sess(add(MON, -7 * i), 'Push', null, { week: Math.max(1, 6 - i) }))) });
const progress = async (app) => { await app.tab('progress'); await app.wait(100); };
const edit = async (app, p) => { await p.evaluate(() => { openRoutines(); const b = [...document.querySelectorAll('#rtSheet .kt-rt-open')][1]; _rtOpenEdit(b.dataset.s, b.dataset.n); }); await app.wait(300); };
// the headline says the week, and the line under it is a line more or less at weeks 2, 7, 10 and 12
again('the week goes on', boot(plan({ week: 6, seed: logs })), progress, '#screen [aria-label="Next week"]', () => currentWeek, [6, 7, 8, 9]);
again('the week goes back', boot(plan({ week: 8, seed: logs }), [390, 844]), progress, '#screen [aria-label="Previous week"]', () => currentWeek, [8, 7, 6, 5]);
again('the week goes back, Larger Text', boot(plan({ week: 8, seed: logs })), async (app, p) => { await p.evaluate(() => applyDynamicType(1.25)); await progress(app); }, '#screen [aria-label="Previous week"]', () => currentWeek, [8, 7, 6, 5]);
again('the months', boot(plan({ seed: logs })), progress, '#screen [aria-label="Previous month"]', () => calMonth, [11, 10, 9, 8]);
again('the day before, on a day\u2019s sheet', boot(plan({ seed: logs })), async (app, p) => { await p.evaluate((d) => openCalDay(d), MON); await app.wait(300); }, '#calDayOverlay [aria-label^="Previous day with a log"]', () => calSelectedDate, [0, 1, 2, 3].map((i) => add(MON, -7 * i)));
again('a lift\u2019s sets in Routines', boot(plan()), edit, '#rtSheet [aria-label="Less Sets"]', () => _rtEdit.sets, [4, 3, 2, 1]);
again('its reps', boot(plan(), [390, 844]), edit, '#rtSheet [aria-label="More Reps"]', () => _rtEdit.reps, [8, 9, 10, 11]);
again('the open set\u2019s reps', boot(plan(), [375, 667]), lift, '#runner-root [aria-label="Fewer reps"]', () => runnerReps['Barbell Row'], [8, 7, 6, 5]);
again('a longer rest', boot(plan()), async (app, p) => { await lift(app, p); await p.evaluate(() => runnerCompleteSet()); await app.wait(600); }, '#runner-root [aria-label="Add 30 seconds"]', () => Math.round(runnerRestTotal / 10) * 10, [90, 120, 150, 180]);

// ── C. The taps as iOS hands them on ─────────────────────────────────────────
// WebKit can send the clicks of both taps after the second finger has come down, and a click finds what stands there then.
// 'down': a finger comes and goes, no click yet; 'scroll': its press became a scroll; {late}: one that came down so many ms ago,
// heard now; a number: the click of a press, with that detail (0: a key's, a script's).
const HAND = `window.__hand = (at, steps) => { const o = (d) => ({ bubbles: true, cancelable: true, clientX: at[0], clientY: at[1], detail: d, view: window }), t = () => document.elementFromPoint(at[0], at[1]);
  let id = 40; steps.forEach((s) => { const P = (k) => { const e = new PointerEvent(k, Object.assign(o(0), { pointerId: id, pointerType: 'touch' })); if (s.late) Object.defineProperty(e, 'timeStamp', { value: performance.now() - s.late }); t().dispatchEvent(e); };
    if (s === 'down' || s.late) { id++; P('pointerdown'); P('pointerup'); } else if (s === 'scroll') { id++; P('pointerdown'); P('pointercancel'); } else ['mousedown', 'mouseup', 'click'].forEach((k) => t().dispatchEvent(new MouseEvent(k, o(s)))); }); };`;
const body = (fn, more = '') => using(boot(plan({ seed: bw }), null, { init: INIT + HAND + more }), async (app, p) => { await app.wait(100); await app.sub('Body'); await fn(app, p, await spot(p, '#screen [onclick^="deleteBodyWeight("]'), async () => (await app.get('kt_bw')).length); });
serial('C1: both clicks after the second press: one weigh-in goes, a stepper counts two', async () => {
  for (const steps of [['down', 'down', 2, 1], ['down', 'down', 1, 1], ['down', 1, 'down', 2]]) await body(async (app, p, at, left) => { await p.evaluate(([at, s]) => __hand(at, s), [at, steps]); eq(await left(), 7, 'left after ' + J(steps)); });
  await using(boot(plan({ week: 6, seed: logs }), null, { init: INIT + HAND }), async (app, p) => { await progress(app); await p.evaluate(([at, s]) => __hand(at, s), [await spot(p, '#screen [aria-label="Next week"]'), ['down', 'down', 2, 1]]); eq(await p.evaluate(() => currentWeek), 8, 'the week'); });
});
serial('C2: a press that scrolled, and one whose click never came, leave nothing behind', () => body(async (app, p, at, left) => {
  await p.evaluate((at) => __hand(at, ['scroll', 'down', 1]), at); eq(await left(), 7, 'after a scroll and a tap');
  await app.wait(400); await p.evaluate((at) => __hand(at, ['down']), at); await app.wait(1100); await p.evaluate((at) => __hand(at, ['down', 1]), at); eq(await left(), 6, 'a lost press, then a tap');
  await app.wait(400); await p.evaluate((at) => __hand(at, ['down', 1]), at); eq(await left(), 5, 'and the next');
  await app.wait(400); await p.evaluate((at) => __hand(at, ['down']), at); await app.wait(100); await p.evaluate((at) => __hand(at, ['down', 1]), at); await app.wait(400); await p.evaluate((at) => __hand(at, ['down', 1]), at); eq(await left(), 3, 'a press that slid away, the same again, and a third of a second later the next');
}));

// ── D. Everything else is as ever ────────────────────────────────────────────
serial('D1: after a third of a second, and at once in another place, a tap is a tap', () => body(async (app, p, at, left) => {
  await p.touchscreen.tap(...at); await app.wait(420); await p.touchscreen.tap(...at); eq(await left(), 6, 'the same spot, .42 s on');
  await app.wait(420); await p.touchscreen.tap(...at); const undo = await p.evaluate(() => { const b = [...document.querySelectorAll('#toast button')][0].getBoundingClientRect(); return [b.left + b.width / 2, b.top + b.height / 2]; });
  eq(await left(), 5, 'three gone'); await p.touchscreen.tap(...undo); await app.wait(50); eq(await left(), 6, 'Undo pressed at once');
}));
serial('D2: keys, a script\u2019s click and a click with no press of its own (VoiceOver) are never judged', () => body(async (app, p, at, left) => {
  await p.touchscreen.tap(...at); await p.evaluate(() => document.querySelector('#screen [onclick^="deleteBodyWeight("]').click()); eq(await left(), 6, 'a script\u2019s');
  await p.evaluate((at) => __hand(at, ['down', 0]), at); eq(await left(), 5, 'a key\u2019s, a finger resting there');
  await app.wait(1100); await p.touchscreen.tap(...at); eq(await left(), 4, 'a tap'); await p.evaluate((at) => __hand(at, [1]), at); eq(await left(), 3, 'VoiceOver\u2019s, at once');
}));
serial('D3: Enter answers a question at once', () => using(boot(plan({ seed: CHAT })), async (app, p) => {
  await app.tab('coach'); await tap(app, await spot(p, '#screen [onclick^="_confirmClearChat("]'), 1);
  const yes = await p.evaluate(() => { const b = [...document.querySelectorAll('.kt-close-sheet button')].filter((x) => /^Clear/.test(x.textContent.trim()))[0]; b.focus(); return !!b; }); assert(yes, 'the question is up');
  await p.keyboard.press('Enter'); await app.wait(80); eq(await app.has('.kt-close-sheet'), false, 'answered');
}));
serial('D4: a mouse: click after click is as ever, its double click is one', async () => {
  const mouse = (fn) => using({ seed: plan({ seed: bw }), init: INIT }, async (app, p) => { await app.sub('Body'); await fn(app, p, await spot(p, '#screen [onclick^="deleteBodyWeight("]')); });
  await mouse(async (app, p, at) => { await p.mouse.click(...at); await p.mouse.click(...at); eq((await app.get('kt_bw')).length, 6, 'two clicks'); });
  await mouse(async (app, p, at) => { await p.mouse.dblclick(...at); eq((await app.get('kt_bw')).length, 7, 'a double click'); });
  await mouse(async (app, p, at) => { await p.mouse.click(...at, { clickCount: 3, delay: 20 }); eq((await app.get('kt_bw')).length, 7, 'a triple click'); });
});
serial('D5: a tap on a field\u2019s label goes to the field, twice too', () => using(boot(plan({ seed: store({ kt_apikey: 'sk-ant-api03-test' }) })), async (app, p) => {
  await p.evaluate(() => openProfileSheet()); await app.wait(300); const at = await spot(p, 'label[for="pf-injuries"]');
  await tap(app, at, 2, 120); eq(await p.evaluate(() => document.activeElement.id), 'pf-injuries', 'the field has the focus');
}));

serial('D6: a row that differs from the next in its spoken name alone is another row', async () => {
  // every list today marks its rows; one that is forgotten still has its name
  const bare = `new MutationObserver(() => document.querySelectorAll('[data-n]').forEach((e) => e.removeAttribute('data-n'))).observe(document, { subtree: true, childList: true });`;
  await body(async (app, p, at, left) => { eq(await p.evaluate(() => document.querySelectorAll('[data-n]').length), 0, 'marks'); await tap(app, at, 2, 120); await app.wait(150); eq(await left(), 7, 'left after two quick taps'); }, bare);
});

// ── E. A page at work ────────────────────────────────────────────────────────
serial('E: a tap made while the first one\u2019s work goes on is a second tap, however long that takes', () => body(async (app, p, at, left) => {
  await p.evaluate(() => { const real = deleteBodyWeight; window.deleteBodyWeight = (i) => { const t = performance.now(); let n = 0; while (performance.now() - t < 700 && n < 4e8) n++; real(i); }; });
  await Promise.all([p.touchscreen.tap(...at), new Promise((r) => setTimeout(r, 200)).then(() => p.touchscreen.tap(...at))]); await app.wait(900); eq(await left(), 7, 'left');
  await p.touchscreen.tap(...at); await app.wait(900); eq(await left(), 6, 'and a tap once it has stood');
}));
serial('E2: a tap counts from when the finger came down, not from when a page busy with something else heard of it', () => body(async (app, p, at, left) => {
  await p.evaluate((at) => __hand(at, ['down', 1]), at); await app.wait(500);
  await p.evaluate((at) => __hand(at, [{ late: 300 }, 1]), at); eq(await left(), 7, 'down .2 s after the first, heard at .5 s');
  await app.wait(400); await p.evaluate((at) => __hand(at, [{ late: 300 }, 1]), at); eq(await left(), 6, 'down .6 s after it');
}));

// ── F. A burst of taps ───────────────────────────────────────────────────────
serial('F: a burst of quick taps is one; who goes on tapping at a steady pace gets through', async () => {
  for (const [times, want] of [[[0, 200, 400], 7], [[0, 150, 300, 450], 7], [[0, 130, 260, 390, 520], 7], [[0, 300, 600, 900], 6]]) await body(async (app, p, at, left) => {
    await p.evaluate(([at, times]) => Promise.all(times.map((t) => new Promise((r) => setTimeout(() => { __hand(at, ['down', 1]); r(); }, t)))), [at, times]); eq(await left(), want, 'left after taps at ' + times.join(', ') + ' ms');
  });
  // the question a burst put up is not answered by its end
  await using(boot(plan({ week: 12 }), null, { init: INIT + HAND }), async (app, p) => {
    await p.evaluate(() => openNextRound()); const at = await spot(p, '#nrSheet [onclick^="closeNextRound();startNewProgramme"]');
    await p.evaluate((at) => Promise.all([0, 200, 400].map((t) => new Promise((r) => setTimeout(() => { __hand(at, ['down', 1]); r(); }, t)))), at); await app.wait(300);
    assert(await app.has('.kt-close-sheet') && (await app.get('kt_routine')) && !((await app.get('kt_routine_archive')) || []).length, 'the question stands, nothing is archived');
  });
});

// ── G. A tap on something of the iPhone's own that brings the page ───────────
serial('G: the second tap on a native control presses nothing of the page that came up under it', async () => {
  const came = async (o, shell, up, intent, args, sel, read, was, then) => { for (const gap of [100, 450]) await using(boot(o, null, { native: true, shell }), async (app, p) => {
    await p.waitForFunction(up); eq(await p.evaluate(([i, a]) => FPScreens.call(i, a), [intent, args]), { ok: true }, intent); await app.wait(gap);
    const at = await p.evaluate((sel) => { const e = document.querySelector(sel); if (!e) throw new Error('not on the screen: ' + sel); e.scrollIntoView({ block: 'center' }); const r = e.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; }, sel);
    await p.touchscreen.tap(...at); await app.wait(200); eq(await p.evaluate(read), gap < 350 ? was : then, intent + ', a tap ' + gap + ' ms on');
  }); };
  await came(plan(), 'tabs65', () => { if (!window._fp || !_fp.set.up) return false; switchTab('settings'); return true; }, 'settings.open', { id: 'programme.routines' }, '.kt-sheet-x', () => !!document.querySelector('.kt-sheet-x'), true, false);
  await came(none(), 'tabs65', () => { if (!window._fp || !_fp.shown.coachHome) return false; switchTab('coach'); return true; }, 'coachHome.openStarter', {}, '#starterOverlay [onclick^="_siPick("]', () => document.getElementById('starterOverlay').innerText.match(/QUESTION \d/)[0], 'QUESTION 1', 'QUESTION 2');
  await came(plan({ seed: store({ kt_apikey: 'sk-ant-api03-test' }) }), 'tabs65web', () => window._fp && _fp.tabs.mode && _fp.shown.coachHome, 'coach.openSettings', {}, '#screen [onclick="toggleDynType()"]', () => localStorage.getItem('kt_dyn_type'), null, '0');
  await came(plan({ seed: CHAT }), 'coach61', () => { if (!window._fp || typeof FPScreens === 'undefined') return false; switchTab('coach'); coachView = 'chat'; render(); return true; }, 'coach.back', {}, '#screen [onclick^="_confirmClearChat("]', () => !!document.querySelector('.kt-close-sheet'), false, true);
});

// ── H. A field is left for a button or another field: one tap saves the one and presses the other ─────────
// The field saves as the finger comes down on the next thing; the paint that followed took that thing away before it had its
// click or the keys. Each flow: seed, the way there, the field, the words typed (never what it held: no change, no paint), what
// is pressed next, and what is then so: the value saved and shown, and the thing pressed at work.
const KEY = store({ kt_apikey: 'sk-ant-api03-test' });
const day = (dow) => async (app, p) => { await app.tab('settings'); await p.evaluate((d) => { _schedEditDow = d; render(); }, dow); };
const paceForm = async (app, p) => { await app.sub('Run'); await p.evaluate(() => { openRunLog(); toggleRunGoalEdit(); }); };
const LEAVE = {
  'the pace goal on Progress, then the week\u2019s +': [plan({ seed: logs }), async (app, p) => { await progress(app); await p.evaluate(() => setProgressTab('runs')); }, '#screen [placeholder="6:00"]', '5:40', '#screen [onclick="adjustWeek(1)"]', () => [getRunGoal(), currentWeek], ['5:40', 7], null],
  'a goal, then a bar of the volume chart, whose tap paints nothing itself': [plan({ seed: logs }), (app) => progress(app), '[aria-label^="Bench Press goal"]', '240', '#screen [onclick^="showToast(\'Week of Dec 14"]', () => [getBenchGoal(), document.getElementById('toast').textContent], [240, 'Week of Dec 14, 2026 \u00b7 2,960 lb'], /\/ 240 lb/],
  'the pace goal on Run, then Log a run': [plan(), async (app, p) => { await app.sub('Run'); await p.evaluate(() => toggleRunGoalEdit()); }, '#kt-run-goal-input', '5:40', '#screen [onclick="openRunLog()"]', () => [getRunGoal(), runLogOpen], ['5:40', true], /5:40/],
  'the name, then a day': [plan(), async (app, p) => { await app.tab('settings'); await p.evaluate(() => openUserNameEdit()); }, '#kt-name-input', 'Sam', '#screen .kt-day-chip:nth-child(4)', () => [localStorage.getItem('kt_user_name'), _schedEditDow], ['Sam', 3], /Sam/],
  'a day\u2019s name, then another day': [plan(), day(0), '#kt-dayname-input', 'Chest', '#screen .kt-day-chip:nth-child(3)', () => [_dayLabel('Push'), _schedEditDow], ['Chest', 2], null],
};
const FIELDS = {
  'a goal, then the next goal\u2019s': [plan({ seed: logs }), (app) => progress(app), '[aria-label^="Bench Press goal"]', '240', '[aria-label^="Back Squat goal"]', '335', () => [getBenchGoal(), getSquatGoal()], [240, 335], /\/ 240 lb[^]*\/ 335 lb/],
  'the pace goal, then the run form\u2019s distance': [plan({ seed: KEY }), paceForm, '#kt-run-goal-input', '5:40', '#kt-rlog-dist', '7', () => [getRunGoal(), document.getElementById('kt-rlog-dist').value], ['5:40', '7'], /5:40/],
  'a day\u2019s name, then the key\u2019s': [plan(), day(0), '#kt-dayname-input', 'Chest', '#settingsApiKeyInput', 'sk', () => [_dayLabel('Push'), document.getElementById('settingsApiKeyInput').value], ['Chest', 'sk'], null],
};
const shown = (p) => p.evaluate(() => document.getElementById('screen').innerText);
const counted = (p) => p.evaluate(() => { const r = render; window.__paints = 0; render = function () { window.__paints++; return r.apply(this, arguments); }; });
const typed = async (app, p, [, go, field, words, sel]) => {
  await app.wait(100); await go(app, p); await app.wait(100);
  const f = p.locator(field).first(); await f.scrollIntoViewIfNeeded(); await f.tap();
  if (await f.inputValue() === words) throw new Error('the field held these words already');
  await f.fill(words);
  const at = sel ? await p.locator(sel).first().evaluate((e) => { const s = document.getElementById('screen'), y = e.getBoundingClientRect(); if (y.bottom > innerHeight - 100) s.scrollTop += y.bottom - innerHeight + 200; else if (y.top < 120) s.scrollTop += y.top - 200; const r = e.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; }) : null;
  await app.wait(400); await counted(p); return at;
};
Object.keys(LEAVE).forEach((name) => serial('H: ' + name, () => using(boot(LEAVE[name][0]), async (app, p) => {
  const at = await typed(app, p, LEAVE[name]);
  await p.touchscreen.tap(at[0], at[1]); await app.wait(150);
  eq(await p.evaluate(LEAVE[name][5]), LEAVE[name][6], 'after one tap');
  if (LEAVE[name][7]) assert(LEAVE[name][7].test(await shown(p)), 'the screen says it');
  const n = await p.evaluate(() => window.__paints); assert(n > 0, 'and it is painted'); await app.wait(600);
  eq(await p.evaluate(() => window.__paints), n, 'nothing is painted again later');
})));
Object.keys(FIELDS).forEach((name) => ['a tap', 'the keyboard\u2019s way on (Tab)'].forEach((how) => {
  const F = FIELDS[name], tabs = /Tab/.test(how);
  if (tabs && !/goal\u2019s$/.test(name)) return;   // the other two have buttons between the fields
  serial('H: ' + name + ' field, by ' + how + ': the keys go on there, the paint waits until it is left', () => using(boot(F[0]), async (app, p) => {
    const at = await typed(app, p, F);
    if (tabs) await p.keyboard.press('Tab'); else await p.touchscreen.tap(at[0], at[1]);
    await app.wait(600);
    eq(await p.evaluate((sel) => [document.activeElement === document.querySelector(sel), window.__paints], F[4]), [true, 0], 'the second field has the keys, nothing was painted under them');
    await p.evaluate(() => document.activeElement.select()); await p.keyboard.type(F[5]);
    await p.evaluate(() => document.activeElement.blur()); await app.wait(60);
    eq(await p.evaluate(F[6]), F[7], 'both are there');
    if (F[8]) assert(F[8].test(await shown(p)), 'and the screen says so: ' + (await shown(p)).slice(0, 900));
    const n = await p.evaluate(() => window.__paints); assert(n >= 1 && n <= 2, 'painted once it was left: ' + n);
    await p.touchscreen.tap(5, 300); await app.wait(600); eq(await p.evaluate(() => window.__paints), n, 'and not again');
  }));
}));
serial('H: the second field left as it was: the paint comes with the keyboard\u2019s Done, or with the button it is left for', () => using(boot(FIELDS['a goal, then the next goal\u2019s'][0]), async (app, p) => {
  const F = FIELDS['a goal, then the next goal\u2019s']; let at = await typed(app, p, F);
  await p.touchscreen.tap(at[0], at[1]); await app.wait(600); eq(await p.evaluate(() => window.__paints), 0, 'the second field has the keys');
  await p.evaluate(() => document.activeElement.blur()); await app.wait(60); assert(/\/ 240 lb/.test(await shown(p)), 'Done');
  await p.locator(F[2]).first().tap(); await p.locator(F[2]).first().fill('245'); at = await p.locator(F[4]).first().evaluate((e) => { const r = e.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; });
  await app.wait(400); await p.touchscreen.tap(at[0], at[1]); await app.wait(600);
  const b = await p.locator('#screen [onclick="adjustWeek(1)"]').first().evaluate((e) => { e.scrollIntoView({ block: 'center' }); const r = e.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; });
  await app.wait(100); await p.touchscreen.tap(...b); await app.wait(150);
  eq(await p.evaluate(() => [getBenchGoal(), currentWeek]), [245, 7], 'after one tap each');
  assert(/\/ 245 lb/.test(await shown(p)), 'the screen says it');
}));
serial('H: what shows at once: Enter in the field, the keyboard\u2019s Done, a script\u2019s change, a name taken by a tap right after a scroll', async () => {
  const G = FIELDS['a goal, then the next goal\u2019s'], says = (n) => new RegExp('/ ' + n + ' lb');
  await using(boot(G[0]), async (app, p) => {
    await typed(app, p, G); await p.keyboard.press('Enter');
    assert(says(240).test(await shown(p)), 'Enter');
    const f = p.locator(G[2]).first(); await f.tap(); await f.fill('245'); await app.wait(1100);   // the tap into it is not on its way any more
    assert(await p.evaluate(([sel, re]) => { document.querySelector(sel).blur(); return new RegExp(re).test(document.getElementById('screen').innerText); }, [G[2], '/ 245 lb']), 'Done');
    await f.tap(); await f.fill('247'); await app.wait(400);   // a scroll takes its press away: Done right after it waits for nothing
    assert(await p.evaluate(([sel, re]) => { ['pointerdown', 'pointercancel'].forEach((k) => document.getElementById('screen').dispatchEvent(new PointerEvent(k, { bubbles: true, pointerId: 77, clientX: 20, clientY: 500, pointerType: 'touch' })));
      document.querySelector(sel).blur(); return new RegExp(re).test(document.getElementById('screen').innerText); }, [G[2], '/ 247 lb']), 'Done right after a scroll');
    assert(await p.evaluate(([sel, re]) => { const e = document.querySelector(sel); e.value = '250'; e.dispatchEvent(new Event('change')); return new RegExp(re).test(document.getElementById('screen').innerText); }, [G[2], '/ 250 lb']), 'a script');
  });
  await using(boot(plan()), async (app, p) => {
    await day(0)(app, p); await app.wait(100);
    const sel = '#screen [onclick*="setDayName("]'; assert(await p.locator(sel).count(), 'a name is offered');
    const at = await p.locator(sel).first().evaluate((e) => { e.scrollIntoView({ block: 'center' }); const r = e.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; });
    await app.wait(400); await counted(p);
    await p.evaluate((sel) => document.querySelector(sel).addEventListener('mousedown', (e) => e.preventDefault()), sel);   // as on the iPhone, a tap gives a button no focus
    // a press that moved off: it never gets a click
    await p.evaluate(() => document.getElementById('screen').dispatchEvent(new PointerEvent('pointerdown', { bubbles: true, clientX: 20, clientY: 500, pointerType: 'touch' })));
    await p.touchscreen.tap(...at);
    eq(await p.evaluate(() => window.__paints), 1, 'painted in the tap itself');
  });
});
serial('H: a press that never clicks holds the paint up for less than half a second; a paint that comes first has paid it', async () => {
  const G = FIELDS['a goal, then the next goal\u2019s'];
  await using(boot(G[0]), async (app, p) => {
    await typed(app, p, G); const b = await p.locator('#screen [onclick="adjustWeek(1)"]').first().evaluate((e) => { e.scrollIntoView({ block: 'center' }); const r = e.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; });
    await app.wait(100); await p.mouse.move(...b); await p.mouse.down(); await app.wait(100);
    eq(await p.evaluate(() => [getBenchGoal(), window.__paints]), [240, 0], 'saved, and the button still there');
    await app.wait(450); eq(await p.evaluate(() => window.__paints), 1, 'painted all the same'); await p.mouse.up();
  });
  await using(boot(G[0]), async (app, p) => {
    const at = await typed(app, p, G); await p.touchscreen.tap(at[0], at[1]); await app.wait(100);
    await p.evaluate(() => { switchTab('log'); }); await app.wait(100); const n = await p.evaluate(() => window.__paints);
    await p.touchscreen.tap(5, 300); await app.wait(600); eq(await p.evaluate(() => window.__paints), n, 'gone to Log: nothing is owed any more');
  });
  // the window itself loses the keys (Chromium says focusout, the field stays the active one): what is typed there stays
  await using(boot(G[0]), async (app, p) => {
    const at = await typed(app, p, G); await p.touchscreen.tap(at[0], at[1]); await app.wait(700); await p.keyboard.press('ControlOrMeta+a'); await p.keyboard.type('33');
    eq(await p.evaluate(() => { const e = document.activeElement; e.dispatchEvent(new FocusEvent('focusout', { bubbles: true })); return [window.__paints, e.isConnected, e.value]; }), [0, true, '33'], 'the window left');
  });
});
