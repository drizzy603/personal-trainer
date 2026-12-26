// 157: with the iPhone's larger text the web screens' words grow once, as their boxes do. Larger Text is a zoom on the root, and
// iPhones do not agree on what it does to a word: up to iOS 26 WebKit sizes a text by `-webkit-text-size-adjust` of its written
// size and leaves every zoom out (each box grew and no word from Sep to Dec 2026, headlines and fields came out smaller, and
// the page took the zoom away at every second return to the app, since the text it reads the iPhone's size from was read
// without the zoom as well); iOS 27, as every other engine, draws it by the zoom, and by the percentage besides. Measured on
// the simulators of 26.5, 27.0 and 27.3: 16px words 171 points wide are 171, 212 and 212 at 124%, and 212, 263 and 263 with the
// percentage at the zoom's own. So the page asks its engine (_zoomLeavesWords) and wears html.kt-tsa where the zoom leaves
// the words out: there every element with words of its own asks for the zoom it stands in. No engine of these specs is that
// old: the cases answer the question for it and look up what each text asks for; that the words do grow, and once, is
// native-chat.py's to hold, on each iPhone's engine.
// FP157_PAGE=<file> runs the cases on another page text; FP157_ONLY=<regex> runs some of them.
const fs = require('fs'), path = require('path');
const { serial, J, eq, assert, plan, using, sess, jog, add, WED } = require('../lib/planned');
const HTML = process.env.FP157_PAGE || path.join(__dirname, '..', '..', 'index.html');

// The page on an iPhone up to iOS 26, whose engine leaves the zoom out of the words.
const iphone = (p) => p.evaluate(() => { window._zoomLeavesWords = () => true; _wordsStill = null; });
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
  const rules = (prop) => [...css.matchAll(/([^{}]+)\{([^{}]*)\}/g)].flatMap((m) => { const v = m[2].match(new RegExp('(?:^|;)\\s*' + prop + ':([^;]+)')); return v ? m[1].replace(/:is\(([^()]*)\)/, (x, l) => l.split(',').join(',html.kt-tsa ')).split(',').map((x) => [x.trim(), v[1].trim()]) : []; });
  const its = rules('-webkit-text-size-adjust'), sorted = (l) => l.map((x) => x.join(' ')).sort();
  const want = rules('zoom').map(([x, v]) => ['html.kt-tsa ' + x, 'calc(100%*var(--dt-z,1)*' + v + ')']).concat([['html.kt-tsa', 'calc(100%*var(--dt-z,1))'], ['html.kt-tsa body', 'calc(100%*var(--dt-z,1))'], ['html', '100%'], ['body', '100%']]);
  assert(want.length > 6, 'the workout\'s own zooms');
  eq(sorted(its), sorted(want), 'the percentages asked for');
});

// iOS 27 and the rest: asked for no percentage, at any size, and a word is as much larger as its box.
serial('an engine whose words grow by themselves is asked for nothing: they would grow twice', () => using({ seed: plan(), page: { viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true } }, async (app, p) => {
  const at = (z) => p.evaluate((z) => { applyDynamicType(z); const s = document.createElement('span'); s.textContent = 'Good evening'; s.style.cssText = 'position:fixed;left:0;top:0;white-space:nowrap;font-size:16px;'; document.body.appendChild(s); const w = s.getBoundingClientRect().width; s.remove(); return [w, document.documentElement.classList.contains('kt-tsa'), getComputedStyle(document.body).webkitTextSizeAdjust]; }, z);
  const one = await at(1), more = await at(1.25);
  eq([one.slice(1), more.slice(1)], [[false, '100%'], [false, '100%']], 'what the page asks for');
  assert(Math.abs(more[0] / one[0] - 1.25) < 0.03, 'a word at 125%: ' + J([one[0], more[0]]));
}));

// The question itself: a word's width under the root's zoom against its width with that zoom taken back, put once a document.
serial('the engine is asked once, by a word under the zoom', () => using({ seed: plan() }, async (app, p) => {
  const got = await p.evaluate(() => {
    const real = Element.prototype.getBoundingClientRect, ask = _zoomLeavesWords, root = document.documentElement, out = [];
    let still = false, n = 0;
    // 26's answer: as wide with the zoom as without it; 27's: as much wider as the zoom.
    Element.prototype.getBoundingClientRect = function () { const r = real.call(this); if (this.textContent !== 'Hamburgefonstiv') return r; n++; const z = still || /zoom:/.test(this.style.cssText) ? 1 : parseFloat(root.style.zoom) || 1; return { width: 124 * z }; };
    for (still of [true, false]) for (const z of [1.05, 1.12, 1.24, 1.25]) { root.style.zoom = String(z); out.push(ask(z)); }
    still = true; _wordsStill = null; n = 0;
    [1, 1.24, 1.24, 1, 1.12].forEach((z) => { applyDynamicType(z); out.push(root.classList.contains('kt-tsa')); });
    out.push(n);
    Element.prototype.getBoundingClientRect = real; return out;
  });
  eq(got, [true, true, true, true, false, false, false, false, false, true, true, false, true, 2], 'its answers, the class at each size, and how often it was asked');
}));

// Each iPhone's reading of the probe: its text at the system's size (21px, two steps up), up to 26 by the percentage with the
// zoom taken out, from 27 by the percentage alone.
for (const ios of [26, 27]) serial('the size read again at each return to the app stays what it was, on iOS ' + ios, () => using({ seed: plan() }, async (app, p) => {
  if (ios < 27) await iphone(p);
  const got = await p.evaluate((ios) => {
    const real = window.getComputedStyle, out = [];
    window.getComputedStyle = function (e, s) { const c = real.call(window, e, s); return e && e.id === 'kt-dt-probe' ? { fontSize: 21 * parseFloat(c.webkitTextSizeAdjust) / 100 / (ios < 27 ? e.currentCSSZoom : 1) + 'px' } : c; };
    for (let i = 0; i < 4; i++) { applyDynamicType(); out.push(document.documentElement.style.zoom); }
    window.getComputedStyle = real;
    return out;
  }, ios);
  eq(got, ['1.24', '1.24', '1.24', '1.24'], 'the zoom at each return');
}));

// Now that the words grow, a name that stood on one line has less room: it takes another, never three dots, and no word
// leaves the box drawn round it. (Up to web 20261225-9: "B...", "Ben..." in the strength rows, a lift of today's cut beside its
// load, "Programme" of "Programme history" written over "1 ARCHIVED", Lime's card of the theme sheet and the address in the privacy policy past the glass.)
const CUT = () => {
  const out = new Set(), short = (e) => e.textContent.trim().slice(0, 34);
  document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) {} });
  document.querySelectorAll('body *').forEach((e) => {
    if (e.closest('svg,script,style,template') || !e.getClientRects().length || ![...e.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim())) return;
    for (let q = e, i = 0; q && i < 3; q = q.parentElement, i++) { const s = getComputedStyle(q); if (s.textOverflow === 'ellipsis' && s.overflowX !== 'visible' && q.scrollWidth > q.clientWidth + 1) { out.add('cut: ' + short(q)); break; } }
    const r = document.createRange(); r.selectNodeContents(e); const t = r.getBoundingClientRect(), box = e.closest('button,.settings-row-body,.chart-card,.kt-sheet,.ed-contact'), b = box && box.getBoundingClientRect();
    if (b && (t.right > b.right + 1 || t.left < b.left - 1)) out.add('out of its box: ' + short(e));
    if (t.right > innerWidth + 1 && !e.closest('.exlib-tabs,.kt-pr-row,[style*="overflow-x:auto"]')) out.add('past the glass: ' + short(e));
  });
  return [...out];
};
serial('a name takes another line, never three dots', () => {
  const named = (r) => r.weeks.forEach((w) => ['Barbell Back Squat', 'Romanian Deadlift', 'Standing Calf Raise', 'Bulgarian Split Squat'].forEach((n, i) => { if (w.Legs && w.Legs[i]) w.Legs[i].name = n; }));
  const lift = (n, lb) => sess(add(WED, -n), 'Legs', { 'Barbell Back Squat': [[lb, 5], [lb, 5]], 'Incline Dumbbell Press': [[lb - 100, 10]] });
  const seed = plan({ edit: named, days: ['Push', 'Rest', 'Legs', 'Rest', 'Pull', 'Rest', 'Run'], seed: { kt_sessions: J([lift(1, 215), lift(8, 210), lift(15, 205)]), kt_runs: J([jog(add(WED, -2), 5, '26:10'), jog(add(WED, -9), 5, '27:00')]) } });
  return using({ seed, page: { viewport: { width: 375, height: 812 } } }, async (app, p) => {
    await p.evaluate(() => archiveCurrentRoutine());
    for (const room of ['heavyweight', 'dark']) for (const z of [1.25, 1.12]) {
      await p.evaluate(([room, z]) => { applyTheme(room); applyDynamicType(z); }, [room, z]);
      for (const go of ["switchTab('log')", "switchTab('progress')", "switchTab('settings')", 'openThemeSheet()', 'openRoutines()', 'openExLib()', 'openPrivacy()', 'openWorkflow()']) {
        await p.evaluate((go) => { document.querySelectorAll(_FP_COVER_SEL).forEach((e) => { if (!/-view$/.test(e.id)) e.remove(); }); closeWorkflow(); closePrivacy(); (0, eval)(go); }, go); await app.wait(40);
        eq(await p.evaluate(CUT), [], room + ', ' + go + ' at ' + z);
      }
    }
  });
});
