// 157: with the iPhone's larger text the web screens' words grow, not only their boxes. An iPhone's WebKit sizes a text by
// `-webkit-text-size-adjust` of its written size and leaves every zoom out of it, where Chromium and the Mac's WebKit take
// no notice of the property: at the plain 100% the page asked for, Larger Text (a zoom on the root) made each box larger and
// no word from Sep to Dec 2026, headlines and fields came out smaller, and the page took the zoom away at every second
// return to the app, since the text it reads the iPhone's size from was read without the zoom as well. Seen in the simulator's
// pictures, and measured there: 16px words 99 points wide at either size, 124 with the property at the zoom's own percentage.
// So every element with words of its own asks for the zoom it stands in. That the words do grow is native-chat.py's to hold.
// FP157_PAGE=<file> runs the cases on another page text; FP157_ONLY=<regex> runs some of them.
const fs = require('fs'), path = require('path');
const { serial, J, eq, assert, plan, using } = require('../lib/planned');
const HTML = process.env.FP157_PAGE || path.join(__dirname, '..', '..', 'index.html');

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
  await p.evaluate(() => { applyDynamicType(1.25); render(); openDeckRunner('Push'); });
  const R = '#runner-root .kt-r-card[onclick] ', own = () => p.$eval('#runner-root .kt-r-card[onclick]', (c) => parseFloat(c.style.getPropertyValue('--r-big')) || 1);
  await right(p, 'READY'); let low = await own();
  await p.evaluate(() => document.querySelector('#runner-root .kt-r-card[onclick]').click()); await p.waitForSelector(R + '.kt-eng-done');
  await right(p, 'LOGGING'); low = Math.min(low, await own());
  await p.$eval(R + '.kt-eng-done', (e) => e.click()); await p.waitForSelector(R + '.kt-rest-time');
  await right(p, 'REST'); low = Math.min(low, await own());
  assert(low < 1, 'the card did give way: --r-big ' + low);
}));

// What has a zoom says its percentage in the same rule, by the same variable.
serial('no zoom without its percentage in the page\'s styles', async () => {
  const html = [...fs.readFileSync(HTML, 'utf8').matchAll(/<style[^>]*>([\s\S]*?)<\/style>/g)].map((m) => m[1]).join('\n').replace(/\/\*[\s\S]*?\*\//g, '');
  const zooms = [...html.matchAll(/[{;"'\s]zoom:\s*([^;}"']+)/g)].map((m) => ({ v: m[1].trim(), rule: html.slice(html.lastIndexOf('{', m.index), html.indexOf('}', m.index)) }));
  assert(zooms.length >= 2, 'the runner\'s: ' + zooms.length);
  const bare = zooms.filter((z) => !z.rule.includes('-webkit-text-size-adjust:calc(100%*var(--dt-z,1)*' + z.v + ')')).map((z) => z.v);
  eq(bare, [], 'zooms without it');
  const said = [...html.matchAll(/text-size-adjust:([^;}]+)/g)].map((m) => m[1]).filter((v) => !/^calc\(100%\*var\(--dt-z,1\)(\*var\(--r-(big|small),1\))?\)$/.test(v));
  eq(said, [], 'any other percentage');
});

// The iPhone's reading of the probe: its text at the system's size (21px, two steps up), by the percentage, the zoom taken out.
serial('the size read again at each return to the app stays what it was', () => using({ seed: plan() }, async (app, p) => {
  const got = await p.evaluate(() => {
    const real = window.getComputedStyle, out = [];
    window.getComputedStyle = function (e, s) { const c = real.call(window, e, s); return e && e.id === 'kt-dt-probe' ? { fontSize: 21 * parseFloat(c.webkitTextSizeAdjust) / 100 / e.currentCSSZoom + 'px' } : c; };
    for (let i = 0; i < 4; i++) { applyDynamicType(); out.push(document.documentElement.style.zoom); }
    window.getComputedStyle = real;
    return out;
  });
  eq(got, ['1.24', '1.24', '1.24', '1.24'], 'the zoom at each return');
}));
