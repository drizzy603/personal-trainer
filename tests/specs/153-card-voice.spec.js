// The open workout's card and VoiceOver (web 20261224-9): the card is tapped as a whole, so _a11yPass made it a button, and what
// stands inside a button does not exist to a screen reader: no weight could be changed, no set logged, no rest skipped (seen in
// iOS's own list of the screen, 27.0 simulator). An element that holds controls of its own is no button; "Tap to log" is one.
// FP153_PAGE and FP153_ONLY: tests/lib/planned.js.
const { serial, eq, assert, plan, store, using } = require('../lib/planned');

const SEED = plan({ seed: store({ kt_sessions: [] }) });
// The card in front: its role, and its controls that stand inside something a screen reader takes for one button.
const card = (p) => p.evaluate(() => { const c = [...document.querySelectorAll('#runner-root .kt-r-card')].filter((e) => !/peek/.test(e.className)).pop(), all = [...c.querySelectorAll('button,input,[onclick]')];
  return { role: c.getAttribute('role'), hidden: all.filter((e) => e.parentElement.closest('[role=button],button')).length, names: all.map((e) => (e.getAttribute('aria-label') || e.textContent).trim()) }; });
const enter = async (app, p, sel) => { await p.locator(sel).first().focus(); await p.keyboard.press('Enter'); await app.wait(500); };

serial('every face of the card gives its controls one by one, and the keyboard logs a set with them', () => using({ seed: SEED }, async (app, p) => {
  await p.evaluate(() => { openDeckRunner(); }); await app.wait(400);
  let c = await card(p); eq([c.role, c.hidden], [null, 0], 'ready: ' + c.names); assert(c.names.includes('Tap to log \u2192') && c.names.some((n) => /^Skip/.test(n)), 'ready: ' + c.names);
  await enter(app, p, '#runner-root .kt-r-card-hint');
  c = await card(p); eq([c.role, c.hidden], [null, 0], 'a set: ' + c.names); ['Less weight', 'More weight', 'Fewer reps', 'More reps', 'Log set 1'].forEach((n) => assert(c.names.includes(n), n + ' of ' + c.names));
  const kg = await p.evaluate(() => runnerWeights[_runnerEx().name]); await enter(app, p, '#runner-root [aria-label="More weight"]'); assert(await p.evaluate((w) => runnerWeights[_runnerEx().name] > w, kg), 'the weight goes up');
  await p.locator('#runner-root button', { hasText: 'Log set 1' }).first().focus(); await p.keyboard.press('Enter'); await app.wait(500);
  eq(await p.evaluate(() => [runnerCompleted[_runnerEx().name], runnerResting]), [1, true], 'logged');
  c = await card(p); eq([c.role, c.hidden], [null, 0], 'a rest: ' + c.names); ['Subtract 15 seconds', 'Add 30 seconds', 'Skip rest'].forEach((n) => assert(c.names.includes(n), n + ' of ' + c.names));
  await enter(app, p, '#runner-root [aria-label="Skip rest"]'); eq(await p.evaluate(() => runnerResting), false, 'skipped');
}));
serial('a tap anywhere on the card still opens the set; a row with nothing to press inside is still a button', () => using({ seed: SEED }, async (app, p) => {
  await p.evaluate(() => { openDeckRunner(); }); await app.wait(400);
  const at = await p.evaluate(() => { const r = [...document.querySelectorAll('#runner-root .kt-r-card')].filter((e) => !/peek/.test(e.className)).pop().getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height * 0.62]; });
  await p.mouse.click(...at); await app.wait(300); eq(await p.evaluate(() => runnerEngaged), true, 'open');
  eq(await p.evaluate(() => { const d = document.createElement('div'); d.innerHTML = '<div onclick="void 1">a row</div><div onclick="void 1">a row <button type="button">and its own</button></div>'; document.body.appendChild(d); _a11yPass(); return [...d.children].map((e) => [e.getAttribute('role'), e.getAttribute('tabindex')]); }), [['button', '0'], [null, null]], 'the rule');
}));
