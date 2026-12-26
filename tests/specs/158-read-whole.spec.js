// 158: what stands on the web screens can be read, and whole (seen on the phone in the pictures of 24 Dec 2026). A long goal
// was cut at the edge of its one-line field in the athlete profile; the library's stale weeks ("6 WKS AGO") and the hints of
// every field were a grey of about 2:1 on paper; a lift's way in Routines ended in "deload wk 8 65 lb" (spec 149 holds those words).
// FP158_PAGE=<file> runs the cases on another page text; FP158_ONLY=<regex> runs some of them.
const { serial, J, eq, assert, WED, add, sess, plan, using } = require('../lib/planned');

const GOAL = 'Bench 225 lb for a clean single by the summer, a 25 minute 5k before that, and keep the left shoulder quiet the whole way: no dips, no upright rows, and nothing overhead two days in a row.';
const fields = (p) => p.evaluate(() => [...document.querySelectorAll('#profileOverlay [id^="pf-"]')].map((e) => ({
  id: e.id.slice(3), cut: Math.max(e.scrollHeight - e.clientHeight, e.scrollWidth - e.clientWidth), lines: Math.round((e.clientHeight - 20) / (16 * 1.35)), size: parseFloat(getComputedStyle(e).fontSize) })));

for (const [width, zoom] of [[320, 1.25], [430, 1]]) {
  serial('the athlete profile shows a long goal whole, ' + width + ' wide at ' + zoom, () => using({ seed: plan({ seed: { kt_profile: J({ goals: GOAL, experience: '4 years' }) } }), page: { viewport: { width, height: 844 } } }, async (app, p) => {
    await p.evaluate((z) => { applyDynamicType(z); openProfileSheet(); }, zoom); await app.wait(60);
    let f = await fields(p);
    eq(f.filter((x) => x.cut > 1 || x.size < 16).map((x) => x.id), [], 'cut, or typed under 16px');
    assert(f[0].id === 'goals' && f[0].lines >= 4, 'the goal in lines: ' + J(f[0]));
    eq(f.filter((x) => /experience|likes|sports|notes/.test(x.id) && x.lines !== 1).map((x) => x.id), [], 'the others are one line high');   // a hint may take two
    // it grows as it is typed in; Return ends the typing, as in a one-line field, and adds no line
    await p.click('#pf-likes'); await p.keyboard.type('Heavy triples, long easy runs by the river, and any session that ends with sleds', { delay: 0 });
    f = await fields(p); const likes = f.find((x) => x.id === 'likes'); assert(likes.lines >= 2 && likes.cut <= 1, 'grown: ' + J(likes));
    await p.keyboard.press('Enter');
    eq(await p.evaluate(() => [document.activeElement.id, /\n/.test(document.getElementById('pf-likes').value)]), ['', false], 'Return');
    await p.fill('#pf-dislikes', 'Burpees\nand rowing');   // pasted with a line break
    await p.click('#profileOverlay .btn-primary');
    const got = await app.get('kt_profile');
    eq([got.goals, got.experience, got.likes.slice(0, 13), got.dislikes], [GOAL, '4 years', 'Heavy triples', 'Burpees and rowing'], 'saved');
  }));
}

// A field is made low for a moment to be measured. WebKit then holds the shorter sheet to its new end and does not give the
// place back (a sheet at its end jumped 129 px at the first letter typed). Chromium waits, and scrolls to the cursor after a
// key: so the case holds the sheet as WebKit does, and the letters come by the field's own event.
serial('the sheet stands still while a long field is typed in, and a saved text with a line break is no change', () => using({ seed: plan({ seed: { kt_profile: J({ goals: 'Bench 225\nRun a 5k', notes: GOAL }) } }), page: { viewport: { width: 375, height: 667 } } }, async (app, p) => {
  await p.evaluate(() => {
    const real = Object.getOwnPropertyDescriptor(Element.prototype, 'scrollHeight').get;
    Object.defineProperty(Element.prototype, 'scrollHeight', { configurable: true, get() { const v = real.call(this), s = this.tagName === 'TEXTAREA' && this.closest('.kt-sheet'); if (s) s.scrollTop = Math.min(s.scrollTop, real.call(s) - s.clientHeight); return v; } });
    openProfileSheet();
  });
  await app.wait(60);
  const at = () => p.evaluate(() => { document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) {} }); const s = document.querySelector('#profileOverlay .kt-sheet');   // it comes up from below
    return [Math.round(s.scrollTop), Math.round(document.getElementById('pf-notes').getBoundingClientRect().top)]; });
  const put = (v) => p.evaluate((v) => { const n = document.getElementById('pf-notes'); n.value = v; n.dispatchEvent(new Event('input', { bubbles: true })); }, v);
  await p.evaluate(() => { document.querySelector('#profileOverlay .kt-sheet').scrollTop = 9999; });
  const was = await at(); assert(was[0] > 60, 'scrolled to its end: ' + J(was));
  await put(GOAL + '.'); eq(await at(), was, 'the sheet and the field after a letter');
  await put(GOAL); eq(await at(), was, 'and after it is taken back');
  await p.click('#profileOverlay .btn-primary');
  eq([(await app.toast())[0], (await app.get('kt_profile')).goals], ['No changes', 'Bench 225\nRun a 5k'], 'saved with nothing changed');
}));

serial('a long field is whole after the text size changes under the open sheet', () => using({ seed: plan({ seed: { kt_profile: J({ goals: GOAL }) } }), page: { viewport: { width: 375, height: 667 } } }, async (app, p) => {
  await p.evaluate(() => { applyDynamicType(1); openProfileSheet(); }); await app.wait(60);
  for (const z of [1.24, 1.12, 1]) { await p.evaluate((z) => applyDynamicType(z), z); eq((await fields(p)).filter((x) => x.cut > 1).map((x) => x.id), [], 'cut at ' + z); }
}));

// Each text's colour over the first solid ground behind it, with every opacity on the way counted.
const CONTRAST = (sel) => {
  document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) {} });   // a sheet fades in
  const rgb = (c) => { const x = document.createElement('canvas').getContext('2d'); x.fillStyle = c; x.fillRect(0, 0, 1, 1); return [...x.getImageData(0, 0, 1, 1).data]; };
  const lum = (c) => { const v = c.slice(0, 3).map((x) => { x /= 255; return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4); }); return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]; };
  return [...document.querySelectorAll(sel)].filter((e) => e.getClientRects().length).map((e) => {
    const hint = 'placeholder' in e; let o = 1, g = null;
    for (let n = e; n && n.nodeType === 1; n = n.parentNode) { const s = getComputedStyle(n); o *= parseFloat(s.opacity); if (!g) { const b = rgb(s.backgroundColor); if (b[3] === 255) g = b; } }
    const h = getComputedStyle(e, hint ? '::placeholder' : null), c = rgb(h.color); if (hint) o *= parseFloat(h.opacity);
    const f = c.slice(0, 3).map((x, i) => x * o * c[3] / 255 + g[i] * (1 - o * c[3] / 255)), a = lum(f), b = lum(g);
    return [(hint ? e.id : e.textContent.trim()), Math.round((Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05) * 100) / 100];
  });
};
for (const room of ['heavyweight', 'dark']) {
  serial('hints and the library\'s stale weeks read at 4.5:1, ' + room, () => using({ seed: plan({ seed: { kt_theme: room, kt_sessions: J([sess(add(WED, -2), 'Push', { 'Bench Press': [[185, 8]] }), sess(add(WED, -44), 'Pull', { 'Barbell Row': [[135, 8]] })]) } }) }, async (app, p) => {
    const faint = async (sel, least) => { const r = await p.evaluate(CONTRAST, sel); assert(r.length >= least, sel + ': ' + r.length); eq(r.filter((x) => !(x[1] >= 4.5)).slice(0, 5), [], sel); return r; };
    await p.evaluate(() => openExLib()); await app.wait(40);
    const r = await faint('#exlibList .kt-mono', 20); assert(r.some((x) => /^6 WKS AGO$/.test(x[0])), 'the stale one: ' + J(r.slice(0, 6)));
    await faint('#exlibSearch', 1);
    await p.evaluate(() => { closeExLib(); openProfileSheet(); }); await faint('#profileOverlay textarea', 7);
    await p.evaluate(() => { closeProfileSheet(); switchTab('log'); }); await app.sub('Run'); await p.evaluate(() => openRunLog()); await app.wait(40); await faint('#screen .kt-rlog-input[placeholder]', 3);
  }));
}
