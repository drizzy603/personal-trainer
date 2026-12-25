// 157: with the iPhone's larger text the web screens' words grow, not only their boxes. An iPhone's WebKit sizes a text by
// `-webkit-text-size-adjust` of its written size and leaves every zoom out of it: at the plain 100% the page asked for, Larger
// Text (a zoom on the root) made each box larger and no word from Sep to Dec 2026, headlines and fields came out smaller, and
// the page took the zoom away at every second return to the app, since the text it reads the iPhone's size from was read
// without the zoom as well. Seen in the simulator's pictures, and measured there: 16px words 99 points wide at either size,
// 124 with the property at the zoom's own percentage. So there every element with words of its own asks for the zoom it
// stands in, by rules an iPhone alone reads: Chromium in a phone's shape (Android's, and a spec's page with `isMobile`) sizes
// a text by the zoom and by the percentage, and would draw it twice as much larger. The cases put those rules where Chromium
// reads them and look up what each text asks for; that the words do grow is native-chat.py's to hold, on an iPhone's engine.
// FP157_PAGE=<file> runs the cases on another page text; FP157_ONLY=<regex> runs some of them.
const fs = require('fs'), path = require('path');
const { serial, J, eq, assert, plan, using } = require('../lib/planned');
const HTML = process.env.FP157_PAGE || path.join(__dirname, '..', '..', 'index.html');

// The rules an iPhone alone reads, read here too. How many there are.
const IPHONE = () => {
  const rules = [...document.styleSheets].flatMap((s) => { try { return [...s.cssRules]; } catch (e) { return []; } }).filter((r) => /-webkit-touch-callout/.test(r.conditionText || '')).flatMap((r) => [...r.cssRules]);
  const st = document.createElement('style'); st.textContent = rules.map((r) => r.cssText).join('\n'); document.head.appendChild(st);
  return rules.length;
};
const iphone = async (p) => assert(await p.evaluate(IPHONE) > 0, 'the page has rules for an iPhone alone');
// Elements with words of their own whose percentage is not the zoom they stand in: [class or id, percentage, zoom].
const ODD = () => {
  const own = (e) => e.matches('input,textarea,select') || [...e.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim());
  const out = [];
  let n = 0;
  document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) {} });   // the percentage slides with `transition:all`
  document.querySelectorAll('body *').forEach((e) => {
    if (e.closest('svg,script,style,template,noscript') || !own(e)) return;
    if (!e.getClientRects().length) return;   // drawn nowhere: its zoom reads 1
    const s = getComputedStyle(e);
    n++; const adj = parseFloat(s.webkitTextSizeAdjust) / 100, z = e.currentCSSZoom;
    if (Math.abs(adj - z) > 0.004) out.push([e.className || e.id || e.tagName, s.webkitTextSizeAdjust, Math.round(z * 1000) / 1000]);
  });
  return { n, out: out.slice(0, 4), odd: out.length };
};
const right = async (p, what) => { const r = await p.evaluate(ODD); assert(r.n > 5, what + ': only ' + r.n + ' elements with words'); assert(!r.odd, what + ': ' + r.odd + ' of ' + r.n + ' texts, ' + J(r.out)); };
const SIZES = [1.25, 1.12, 1];

serial('every screen asks for the zoom it stands in', () => using({ seed: plan() }, async (app, p) => {
  await iphone(p);
  for (const z of SIZES) {
    await p.evaluate((z) => { applyDynamicType(z); }, z);
    for (const go of ["switchTab('log')", "switchTab('progress')", "switchTab('coach')", "switchTab('settings')", 'openRoutines()', 'openStarterIntake()']) {
      await p.evaluate((go) => { (0, eval)(go); }, go); await app.wait(30); await right(p, go + ' at ' + z);
    }
    await p.evaluate(() => document.querySelectorAll('[id$="Overlay"]').forEach((e) => e.remove()));
  }
}));

// A small phone: the big things and then the small words of the card give way, by zooms of their own.
serial('the open workout, whose big things zoom by themselves', () => using({ seed: plan({ days: Array(7).fill('Push') }), page: { viewport: { width: 375, height: 667 }, hasTouch: true, isMobile: true } }, async (app, p) => {
  await iphone(p);
  await p.evaluate(() => { applyDynamicType(1.25); render(); openDeckRunner('Push'); });
  const R = '#runner-root .kt-r-card[onclick] ', own = () => p.$eval('#runner-root .kt-r-card[onclick]', (c) => parseFloat(c.style.getPropertyValue('--r-big')) || 1);
  await right(p, 'READY'); let low = await own();
  await p.evaluate(() => document.querySelector('#runner-root .kt-r-card[onclick]').click()); await p.waitForSelector(R + '.kt-eng-done');
  await right(p, 'LOGGING'); low = Math.min(low, await own());
  await p.$eval(R + '.kt-eng-done', (e) => e.click()); await p.waitForSelector(R + '.kt-rest-time');
  await right(p, 'REST'); low = Math.min(low, await own());
  assert(low < 1, 'the card did give way: --r-big ' + low);
}));

// Whatever zooms by itself is named there, by the same variable, and nothing else asks for a percentage.
serial('no zoom without its percentage in the page\'s styles', async () => {
  const css = [...fs.readFileSync(HTML, 'utf8').matchAll(/<style[^>]*>([\s\S]*?)<\/style>/g)].map((m) => m[1]).join('\n').replace(/\/\*[\s\S]*?\*\//g, '');
  const at = css.indexOf('@supports (-webkit-touch-callout:none){'), end = css.indexOf('\n}', at);
  assert(at >= 0 && end > at, 'a block an iPhone alone reads');
  const rules = (text, prop) => [...text.matchAll(/([^{}]+)\{([^{}]*)\}/g)].flatMap((m) => { const v = m[2].match(new RegExp('(?:^|;)\\s*' + prop + ':([^;]+)')); return v ? m[1].split(',').map((x) => [x.trim(), v[1].trim()]) : []; });
  const its = rules(css.slice(css.indexOf('{', at) + 1, end), '-webkit-text-size-adjust'), rest = css.slice(0, at) + css.slice(end + 2);
  const want = rules(rest, 'zoom').map(([x, v]) => [x, 'calc(100%*var(--dt-z,1)*' + v + ')']).concat([['html', 'calc(100%*var(--dt-z,1))'], ['body', 'calc(100%*var(--dt-z,1))']]);
  const sorted = (l) => l.map((x) => x.join(' ')).sort();
  assert(want.length > 2, 'the workout\'s own zooms');
  eq(sorted(its), sorted(want), 'an iPhone\'s rules');
  eq(rules(rest, '-webkit-text-size-adjust'), [['html', '100%'], ['body', '100%']], 'any other percentage');
});

serial('no other engine is asked: there a text would grow twice', () => using({ seed: plan(), page: { viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true } }, async (app, p) => {
  const wide = (z) => p.evaluate((z) => { applyDynamicType(z); const s = document.createElement('span'); s.textContent = 'Good evening'; s.style.cssText = 'position:fixed;left:0;top:0;white-space:nowrap;font-size:16px;'; document.body.appendChild(s); const w = s.getBoundingClientRect().width; s.remove(); return w; }, z);
  const one = await wide(1), more = await wide(1.25);
  assert(Math.abs(more / one - 1.25) < 0.03, 'a word at 125%: ' + J([one, more]));
}));

// The iPhone's reading of the probe: its text at the system's size (21px, two steps up), by the percentage, the zoom taken out.
serial('the size read again at each return to the app stays what it was', () => using({ seed: plan() }, async (app, p) => {
  await iphone(p);
  const got = await p.evaluate(() => {
    const real = window.getComputedStyle, out = [];
    window.getComputedStyle = function (e, s) { const c = real.call(window, e, s); return e && e.id === 'kt-dt-probe' ? { fontSize: 21 * parseFloat(c.webkitTextSizeAdjust) / 100 / e.currentCSSZoom + 'px' } : c; };
    for (let i = 0; i < 4; i++) { applyDynamicType(); out.push(document.documentElement.style.zoom); }
    window.getComputedStyle = real;
    return out;
  });
  eq(got, ['1.24', '1.24', '1.24', '1.24'], 'the zoom at each return');
}));
