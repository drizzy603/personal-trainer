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
  let n = 0, drawn = 0;
  document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) {} });   // the percentage slides with `transition:all`
  document.querySelectorAll('body *').forEach((e) => {
    if (e.closest('script,style,template,noscript') || !own(e)) return;
    if (!e.getClientRects().length) return;   // drawn nowhere: its zoom reads 1
    const s = getComputedStyle(e);
    n++; const adj = parseFloat(s.webkitTextSizeAdjust) / 100, z = e.closest('svg') ? 1 : e.currentCSSZoom;   // a drawing's words grow with the drawing
    if (e.closest('svg')) drawn++;
    if (Math.abs(adj - z) > 0.004) out.push([e.className || e.id || e.tagName, s.webkitTextSizeAdjust, Math.round(z * 1000) / 1000]);
  });
  return { n, drawn, out: out.slice(0, 4), odd: out.length };
};
const right = async (p, what) => { const r = await p.evaluate(ODD); assert(r.n > 5, what + ': only ' + r.n + ' elements with words'); assert(!r.odd, what + ': ' + r.odd + ' of ' + r.n + ' texts, ' + J(r.out)); return r.drawn; };
const SIZES = [1.25, 1.12, 1];

const LOGS = { kt_sessions: J([1, 8, 15].map((n, i) => sess(add(WED, -n), 'Legs', { 'Back Squat': [[215 - 5 * i, 5], [215 - 5 * i, 5]] }))), kt_runs: J([jog(add(WED, -2), 5, '26:10'), jog(add(WED, -9), 5, '27:00')]) };
serial('every screen asks for the zoom it stands in', () => using({ seed: plan({ seed: LOGS }) }, async (app, p) => {
  await iphone(p); let drawn = 0;
  for (const z of SIZES) {
    await p.evaluate((z) => { applyDynamicType(z); }, z);
    for (const go of ["switchTab('log')", "switchTab('progress')", "switchTab('coach')", "switchTab('settings')", 'openRoutines()', 'openStarterIntake()']) {
      await p.evaluate((go) => { (0, eval)(go); }, go); await app.wait(30); drawn += await right(p, go + ' at ' + z);
    }
    await p.evaluate(() => document.querySelectorAll('[id$="Overlay"]').forEach((e) => e.remove()));
  }
  assert(drawn > 8, 'words in the charts among them: ' + drawn);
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
  const want = rules('zoom').map(([x, v]) => ['html.kt-tsa ' + x, 'calc(100%*var(--dt-z,1)*' + v + ')']).concat([['html.kt-tsa svg', '100%'], ['html.kt-tsa', 'calc(100%*var(--dt-z,1))'], ['html.kt-tsa body', 'calc(100%*var(--dt-z,1))'], ['html', '100%'], ['body', '100%']]);
  assert(want.length > 6, 'the workout\'s own zooms');
  eq(sorted(its), sorted(want), 'the percentages asked for');
});

// iOS 27 and the rest: asked for no percentage, at any size, and a word is as much larger as its box.
serial('an engine whose words grow by themselves is asked for nothing: they would grow twice', () => using({ seed: plan(), page: { viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true } }, async (app, p) => {
  const at = (z) => p.evaluate((z) => { applyDynamicType(z); const s = document.createElement('span'); s.textContent = 'Good evening'; s.style.cssText = 'position:fixed;left:0;top:0;white-space:nowrap;font-size:16px;'; document.body.appendChild(s); const w = s.getBoundingClientRect().width; s.remove(); return [w, document.documentElement.classList.contains('kt-tsa'), getComputedStyle(document.body).webkitTextSizeAdjust]; }, z);
  const one = await at(1), more = await at(1.25);
  eq([one.slice(1), more.slice(1)], [[false, '100%'], [false, '100%']], 'what the page asks for');
  // once, not twice (1.56) nor at all: Linux gives each letter a whole number of pixels, 97 and 125 for these
  assert(Math.abs(more[0] / one[0] - 1.25) < 0.1, 'a word at 125%: ' + J([one[0], more[0]]));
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
    if (e.closest('svg,script,style,template,.kt-sr') || !e.getClientRects().length || ![...e.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim())) return;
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
    await p.evaluate(() => { archiveCurrentRoutine(); window._picks = () => { const s = getSessions(); switchTab('progress'); cmpOn = true; cmpKind = 'lift'; cmpPicks = [String(s[0].id), String(s[1].id)]; calSelectedDate = s[0].date; render(); }; });
    for (const room of ['heavyweight', 'dark']) for (const z of [1.25, 1.12]) {
      await p.evaluate(([room, z]) => { applyTheme(room); applyDynamicType(z); }, [room, z]);
      for (const go of ["switchTab('log')", "switchTab('progress')", "switchTab('settings')", 'openThemeSheet()', 'openRoutines()', 'openExLib()', 'openPrivacy()', 'openWorkflow()', "switchTab('log'); render(); startTodaySession()", '_picks()', '_picks(); openCompareSheet()', "cmpOn=false; switchTab('log')"]) {
        await p.evaluate((go) => { document.querySelectorAll(_FP_COVER_SEL).forEach((e) => { if (!/-view$/.test(e.id)) e.remove(); }); closeWorkflow(); closePrivacy(); (0, eval)(go); }, go); await app.wait(40);
        eq(await p.evaluate(CUT), [], room + ', ' + go + ' at ' + z);
      }
    }
  });
});

// The card's first line says which set it is; the lift's number before it goes where both have no room (the strip under the
// card says it too). It read "01 / 05 · SET..." from the first larger size on a narrow phone.
for (const [width, z, line] of [[320, 1.25, 'SET 1 OF 4'], [430, 1, '01 / 05 · SET 1 OF 4']]) serial('the open workout\'s first line is whole, ' + width + ' wide at ' + z, () => using({ page: { viewport: { width, height: 700 }, hasTouch: true } }, async (app, p) => {
  await p.evaluate((z) => { applyDynamicType(z); render(); openDeckRunner('Legs'); }, z);
  const CARD = '#runner-root .kt-r-card[onclick]';
  await p.evaluate((c) => document.querySelector(c).click(), CARD); await p.waitForSelector(CARD + ' .kt-eng-done');
  const look = () => p.evaluate((c) => { document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) {} }); const e = document.querySelector(c + ' .kt-r-card-top>.kt-r-card-meta'), g = document.createRange(); g.selectNodeContents(e); return [e.innerText, g.getBoundingClientRect().width <= e.getBoundingClientRect().width + 0.05, Math.round(document.querySelector(c + ' .kt-step-row').getBoundingClientRect().top)]; }, CARD);
  const was = await look(); eq(was.slice(0, 2), [line, true], 'the line, and whether it is whole');
  for (let i = 0; i < 3; i++) await p.$eval(CARD + ' .kt-step-row button:last-of-type', (b) => b.click());
  const now = await look(); eq(now.slice(0, 2), was.slice(0, 2), 'after three steps'); assert(Math.abs(now[2] - was[2]) <= 2, 'the steppers stay: ' + J([was[2], now[2]]));
}));

// The starter's questions scroll where they are longer than the phone: under the clock, never through it.
serial('the starter\'s questions pass under the clock', () => using({ html: () => fs.readFileSync(HTML, 'utf8').replace(/env\(safe-area-inset-top(,\s*0(px)?)?\)/g, '59px'), page: { viewport: { width: 320, height: 568 } } }, async (app, p) => {
  await p.evaluate(() => { applyDynamicType(1.25); openStarterIntake(); }); await app.wait(60);
  // the words that can come furthest up are brought to stand behind the clock
  const under = await p.evaluate(() => {
    document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) {} });
    const o = document.getElementById('starterOverlay'), r = document.createRange(), rects = () => [...o.querySelectorAll('*')].filter((e) => [...e.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim())).map((e) => { r.selectNodeContents(e); return [e.textContent.trim().slice(0, 30), r.getBoundingClientRect()]; });
    for (let y = 0; y <= o.scrollHeight - o.clientHeight; y += 6) { o.scrollTop = y; const hit = rects().find((x) => x[1].height && x[1].top > 4 && x[1].bottom < 55); if (hit) return hit[0]; }
    return null;
  });
  assert(under, 'some words pass behind the clock');
  const shot = (await p.screenshot({ clip: { x: 0, y: 0, width: 320, height: 59 } })).toString('base64');
  eq(await p.evaluate(async (b) => { const i = new Image(); i.src = 'data:image/png;base64,' + b; await i.decode(); const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const x = c.getContext('2d'); x.drawImage(i, 0, 0); const d = x.getImageData(0, 0, c.width, c.height).data, s = new Set(); for (let k = 0; k < d.length; k += 4) s.add([d[k], d[k + 1], d[k + 2]].join()); return s.size; }, shot), 1, 'colours behind the clock');
}));
