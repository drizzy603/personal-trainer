// The clock stays readable with the keys up (web 20261224-7): iOS pans the visual viewport to the field that is typed in, and the
// strip behind the clock (body::before, fixed to the layout viewport) went up with the page, so the headline or a chart lay over
// the clock on Log, Progress and the web Settings. The strip follows the pan; nothing else moves. The chat has its own way
// (html.kb-open, spec 117), and a pinched page is the reader's own. Real keys: the simulator (the desktop has no such pan).
// FP152_PAGE and FP152_ONLY: tests/lib/planned.js.
const { serial, eq, assert, add, MON, WED, sess, newest, plan, store, using } = require('../lib/planned');

// A visual viewport to order, as spec 117's.
const INIT = `(() => {
  const et = new EventTarget(), st = { h: innerHeight, top: 0, scale: 1 };
  const fake = { get width(){ return innerWidth; }, get height(){ return st.h; }, get offsetTop(){ return st.top; }, get offsetLeft(){ return 0; }, get pageTop(){ return st.top; }, get pageLeft(){ return 0; }, get scale(){ return st.scale; },
    addEventListener: et.addEventListener.bind(et), removeEventListener: et.removeEventListener.bind(et), dispatchEvent: et.dispatchEvent.bind(et) };
  Object.defineProperty(window, 'visualViewport', { configurable: true, get(){ return fake; } });
  const said = () => new Promise((r) => { et.dispatchEvent(new Event('resize')); et.dispatchEvent(new Event('scroll')); requestAnimationFrame(() => requestAnimationFrame(() => setTimeout(r, 20))); });
  // keys(pan): the keyboard is up and the page panned by so much; keys(0, true): it is down again. Where the strip then stands, on the glass.
  window.__keys = async (pan, down, scale) => { st.h = down ? innerHeight : innerHeight - 336; st.top = pan; st.scale = scale || 1; await said(); return __strip(); };
  window.__strip = () => { const s = getComputedStyle(document.body, '::before'), m = s.transform.match(/matrix\\(([^)]*)\\)/), z = parseFloat(document.documentElement.style.zoom) || 1; return Math.round((m ? parseFloat(m[1].split(',')[5]) : 0) * z); };
})();`;
const phone = { viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true };
const KEY = store({ kt_apikey: 'sk-ant-api03-test' });
const LONG = store({ kt_progress_hero: { date: WED, pick: 'block' }, kt_sessions: newest([sess(add(MON, -7), 'Push', Object.fromEntries(['Bench Press', 'Overhead Press', 'Incline Dumbbell Press', 'Lateral Raise'].map((name) => [name, [[100, 8], [100, 8], [100, 8], [100, 8]]])), { week: 5 })]) });
const LOGS = store({ kt_progress_hero: { date: WED, pick: 'block' }, kt_sessions: newest([0, 1, 2, 3].map((i) => sess(add(MON, -7 * i), 'Push', null, { week: Math.max(1, 6 - i) }))) });

serial('Log, Progress and the web Settings: the strip behind the clock follows the pan and goes home with the keys', () => using({ page: phone, init: INIT, seed: plan({ seed: LOGS }) }, async (app, p) => {
  const on = async (go, field) => { await p.evaluate(go); await app.wait(120); await p.evaluate((f) => document.querySelector(f).focus(), field); return p.evaluate(async () => [__strip(), await __keys(210), await __keys(96), await __keys(0, true)]); };
  eq(await on(() => { switchTab('log'); logSubTab = 'run'; render(); openRunLog(); }, '#kt-rlog-dist'), [0, 210, 96, 0], 'the run form');
  eq(await on(() => { switchTab('log'); logSubTab = 'body'; render(); }, '#bwVal'), [0, 210, 96, 0], 'Body');
  eq(await on(() => { switchTab('progress'); }, '[aria-label^="Bench Press goal"]'), [0, 210, 96, 0], 'a goal on Progress');
  eq(await on(() => { switchTab('settings'); _schedEditDow = 0; render(); }, '#kt-dayname-input'), [0, 210, 96, 0], 'a day\u2019s name in Settings');
}));
serial('at the largest text the strip stands where the pan is on the glass', () => using({ page: phone, init: INIT, seed: plan({ seed: KEY }) }, async (app, p) => {
  await p.evaluate(() => { switchTab('log'); logSubTab = 'body'; render(); document.documentElement.style.zoom = '1.25'; document.documentElement.style.setProperty('--dt-z', '1.25'); document.querySelector('#bwVal').focus(); });
  eq(await p.evaluate(async () => [await __keys(210), await __keys(0, true)]), [210, 0], 'at 125%');
  await p.evaluate(() => { document.documentElement.style.zoom = ''; });
  eq(await p.evaluate(async () => [await __keys(162.7), await __keys(0, true)]), [162, 0], 'a pan of part of a point: the strip starts at the edge or above it, never below');
}));
serial('a pinched page is left alone, and so is one nobody types in; the chat keeps its own way, and leaves nothing behind', () => using({ page: phone, init: INIT, seed: plan({ seed: KEY }) }, async (app, p) => {
  await p.evaluate(() => { switchTab('log'); logSubTab = 'body'; render(); document.querySelector('#bwVal').focus(); });
  eq(await p.evaluate(async () => [await __keys(210, false, 1.6), await __keys(210)]), [0, 210], 'pinched, and not');
  // the field is left and iOS says nothing more: the strip goes home all the same
  eq(await p.evaluate(() => new Promise((r) => { document.activeElement.blur(); setTimeout(() => r(__strip()), 100); })), 0, 'the field left, the page still panned');
  await p.evaluate(() => __keys(0, true));
  await p.evaluate(() => { switchTab('coach'); coachView = 'chat'; render(); }); await app.wait(150); await p.evaluate(() => document.getElementById('coach-input').focus());
  const c = await p.evaluate(async () => { const up = await __keys(300); const r = [document.documentElement.classList.contains('kb-open'), up, document.documentElement.style.getPropertyValue('--kb-pan')]; document.getElementById('coach-input').blur(); await __keys(0, true); return r.concat(__strip(), document.documentElement.classList.contains('kb-open')); });
  eq(c, [true, 300, '', 0, false], 'the chat');
}));
serial('an open sheet that reaches the edge of the glass: the strip goes over it in the sheet\u2019s own colour, and only while it does', () => using({ page: phone, init: INIT, seed: plan({ seed: LONG }) }, async (app, p) => {
  // over the sheet's layer; in the sheet's colour; where on the glass
  const strip = (pan, down) => p.evaluate(async ([pan, down]) => { const at = await __keys(pan, down), s = getComputedStyle(document.body, '::before'), o = document.querySelector(_SHEETS_SEL); return [+s.zIndex > +getComputedStyle(o).zIndex, s.backgroundColor === getComputedStyle(o.firstElementChild).backgroundColor, at]; }, [pan, down]);
  await p.evaluate(() => { switchTab('progress'); openSessionEditor(getSessions()[0].id); }); await app.wait(400);
  const top = await p.evaluate(() => { const o = document.querySelector(_SHEETS_SEL), i = [...o.querySelectorAll('input')].pop(); i.focus(); return o.firstElementChild.getBoundingClientRect().top; });
  assert(top > 70 && top < 300, 'the sheet starts at ' + top);
  eq(await strip(300), [true, true, 300], 'the sheet runs off the top');
  eq(await strip(60), [false, false, 60], 'its top is in sight: the scrim is behind the clock');
  eq(await strip(300), [true, true, 300], 'and again');
  // over native Settings the page shows no strip of its own, but this one it does
  eq(await p.evaluate(async () => { const d = () => getComputedStyle(document.body, '::before').display, r = document.documentElement; r.classList.add('fp-under'); const a = d(); await __keys(60); const b = d(); r.classList.remove('fp-under'); return [a, b]; }), ['block', 'none'], 'a visit');
  eq(await strip(0, true), [false, false, 0], 'the keys gone');
  await p.evaluate(() => { document.querySelector(_SHEETS_SEL).remove(); document.getElementById('screen').style.background = 'rgb(255, 255, 255)'; document.querySelector('[aria-label^="Bench Press goal"]').focus(); });
  eq(await p.evaluate(async () => { const at = await __keys(210), s = getComputedStyle(document.body, '::before'); return [at, s.zIndex, document.documentElement.classList.contains('kb-over')]; }), [210, '100', false], 'a field of the page itself, whatever card it stands on');
}));
