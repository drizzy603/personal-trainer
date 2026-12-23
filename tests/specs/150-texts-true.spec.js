// What the app tells its owner about itself is so (web 20261223-80): How It Works, the privacy policy (privacy.html and
// the copy opened from Settings), the lines beside a switch, and the backup reminder on Progress. Numbers, names and
// paths in those texts are read back from the code that makes them, so a change there fails here until the words follow.
// FP150_PAGE and FP150_ONLY: tests/lib/planned.js.
const fs = require('fs');
const path = require('path');
const { serial, J, eq, assert, at, add, MON, WED, THU, sess, jog, sport, weighed, newest, plan, store, using } = require('../lib/planned');
const S = require('../lib/settings-states');

const KEY = { kt_apikey: 'sk-ant-api03-test' };
const POLICY = fs.readFileSync(path.join(__dirname, '..', '..', 'privacy.html'), 'utf8');

// The page's own requests, answered here; __vis is what document.visibilityState says ('hidden': a page nobody sees).
const NET = (vis) => `(() => {
  window.__vis = ${J(vis || 'visible')}; window.__asked = [];
  Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => window.__vis });
  Object.defineProperty(document, 'hidden', { configurable: true, get: () => window.__vis === 'hidden' });
  window.fetch = async (url, o) => {
    if (!String(url).includes('anthropic')) return new Response('', { status: 404 });
    window.__asked.push(JSON.parse(o.body));
    return new Response(JSON.stringify({ id: 'm', type: 'message', role: 'assistant', stop_reason: 'end_turn', usage: { input_tokens: 1, output_tokens: 1 },
      content: [{ type: 'text', text: '{"message":"Note ' + window.__asked.length + '.","actions":[]}' }] }), { status: 200, headers: { 'content-type': 'application/json' } });
  };
  window.__see = (v) => { window.__vis = v; document.dispatchEvent(new Event('visibilitychange')); };
})();`;
const asked = (p) => p.evaluate(() => window.__asked.length);

// ── A. The morning note goes out only when somebody can read it ──────────────
serial('A1: a start nobody sees asks for no note; the note is asked for once, as the page shows', () => using({ init: NET('hidden'), seed: plan({ seed: KEY }) }, async (app, p) => {
  await app.wait(300); await p.evaluate(() => { render(); render(); }); await app.wait(100);
  eq([await asked(p), await p.evaluate(() => document.visibilityState)], [0, 'hidden'], 'unseen');
  assert(/\w/.test((await app.card())[0]), 'the page\u2019s own words stand meanwhile');
  await p.evaluate(() => __see('visible')); await app.wait(300);
  eq([await asked(p), (await app.card())[0]], [1, 'Note 1.'], 'shown');
  await p.evaluate(() => { __see('hidden'); render(); __see('visible'); }); await app.wait(300);
  eq([await asked(p), (await app.card())[0]], [1, 'Note 1.'], 'away and back');
}));
serial('A2: woken in the background the next morning, the page waits until it is opened', () => using({ init: NET(), seed: plan({ days: ['Push', 'Rest', 'Pull', 'Legs', 'Push', 'Rest', 'Rest'], seed: KEY }) }, async (app, p) => {
  await app.wait(300); eq([await asked(p), (await app.card())[0]], [1, 'Note 1.'], 'Wednesday');
  await p.evaluate(() => __see('hidden')); await p.clock.setFixedTime(at(THU, 5)); await p.evaluate(() => render()); await app.wait(200);
  eq(await asked(p), 1, 'Thursday at five, unseen');
  await p.evaluate(() => __see('visible')); await app.wait(300);
  eq([await asked(p), (await app.card())[0]], [2, 'Note 2.'], 'opened');
}));
serial('A3: another tab or a day that is done asks for nothing as the page shows', async () => {
  await using({ init: NET('hidden'), seed: plan({ seed: KEY }) }, async (app, p) => {
    await p.evaluate(() => { switchTab('progress'); __see('visible'); }); await app.wait(200); eq(await asked(p), 0, 'on Progress');
    await app.tab('log'); await app.wait(300); eq(await asked(p), 1, 'on Log');
  });
  await using({ init: NET('hidden'), seed: plan({ seed: Object.assign(store({ kt_sessions: [sess(WED, 'Pull')] }), KEY) }) }, async (app, p) => {
    await p.evaluate(() => __see('visible')); await app.wait(300); eq(await asked(p), 0, 'the day is done');
  });
});
serial('A4: with no key a start nobody sees draws the page\u2019s own words, as ever', () => using({ init: NET('hidden'), seed: plan({}) }, async (app, p) => {
  const before = await app.card(); await p.evaluate(() => __see('visible')); await app.wait(200);
  assert(/\w/.test(before[0]), 'drawn'); eq([await app.card(), await asked(p)], [before, 0], 'and the same as the page shows');
}));

// ── B. Every goal the owner set is one the Coach is told ─────────────────────
serial('B: the bench and squat goals are in the Coach\u2019s prompt, in the unit on screen', async () => {
  const goals = async (seed) => { let r; await using({ seed: plan({ seed }) }, async (app, p) => { r = (await p.evaluate(() => buildSystemPrompt())).split('\n').filter((l) => /^(BENCH|SQUAT) GOAL/.test(l)); }); return r; };
  eq(await goals({ kt_bench_goal: '225', kt_squat_goal: '315' }), ['BENCH GOAL: 225 lb', 'SQUAT GOAL: 315 lb'], 'in lb');
  eq(await goals({ kt_bench_goal: '220.5', kt_squat_goal: '0', kt_unit_w: 'kg' }), ['BENCH GOAL: 100 kg'], 'one, in kg');
  eq(await goals({ kt_bench_goal: '0', kt_squat_goal: '0' }), [], 'none set');
});

// ── C. The two pages ─────────────────────────────────────────────────────────
const flat = (s) => s.replace(/\s+/g, ' ').trim();
// the three texts, as read: How It Works, the policy in the app, the policy on the web
const texts = async (p) => {
  const r = await p.evaluate((html) => {
    const d = new DOMParser().parseFromString(html, 'text/html'); d.querySelectorAll('style,script').forEach((e) => e.remove());
    const t = (e) => { const c = e.cloneNode(true); c.querySelectorAll('p,li,div,h1,h2,h3').forEach((x) => x.append(' ')); return c.textContent; };
    return { how: t(document.getElementById('wf-view')), app: t(document.getElementById('pp-view')), web: t(d.body) };
  }, POLICY);
  return { how: flat(r.how), app: flat(r.app), web: flat(r.web) };
};
serial('C1: what the texts say the Coach and the notes are sent is what is sent', async () => {
  const days = (n, make) => newest(Array.from({ length: n }, (_, i) => make(add(MON, -3 * (i + 1)), i)));
  const logs = { kt_sessions: days(16, (d) => sess(d, 'Push')), kt_runs: days(12, (d) => jog(d, 5, '25:00', { hr: 150 })),
    kt_sports: days(16, (d) => sport(d, 'Swimming')), kt_bw: days(9, (d, i) => weighed(d, 180 + i)) };
  const chat = Array.from({ length: 40 }, (_, i) => ({ role: i % 2 ? 'assistant' : 'user', content: 'Message ' + i }));
  await using({ init: NET(), seed: plan({ seed: Object.assign(store(Object.assign({ kt_coach_msgs: chat, kt_prs: {} }, logs)), KEY) }) }, async (app, p) => {
    await app.wait(300);
    const T = await texts(p), prompt = await p.evaluate(() => buildSystemPrompt());
    const told = (k) => logs[k].filter((x) => prompt.includes('id:' + x.id)).length, n = [told('kt_sessions'), told('kt_runs'), told('kt_sports'), told('kt_bw')];
    const said = (t) => { const m = t.match(/last (\d+) workouts, (\d+) runs, (\d+) other activities and (\d+) weigh-ins/); return m && m.slice(1).map(Number); };
    eq([said(T.how), said(T.web), said(T.app)], [n, n, n], 'the logs a chat message carries');
    // the note on Today: the last n workouts, whole
    const note = (await p.evaluate(() => __asked[0].messages[0].content)), m = T.web.match(/last (\d+) workouts in full/);
    eq(m && Number(m[1]), logs.kt_sessions.filter((x) => note.includes(String(x.id))).length, 'the logs the note on Today carries');
    // the chat's own words: the last n messages, the photos of the last k
    const sent = await p.evaluate(async () => { const r = coachSend('Now what?'); if (r.ok) await r.done; return __asked[__asked.length - 1].messages; });
    const w = T.web.match(/last (\d+) messages of the chat/); assert(w && Math.abs(Number(w[1]) - sent.length) <= 1, 'the chat\u2019s messages: ' + (w && w[1]) + ' said, ' + sent.length + ' sent');
  });
});
serial('C2: the numbers on How It Works are the app\u2019s', () => using({ seed: plan({}) }, async (app, p) => {
  const T = await texts(p), one = (re) => { const m = T.how.match(re); assert(m, 'the text no longer says ' + re); return m[1]; };
  const c = await p.evaluate(() => ({ lib: EXERCISE_DB.length, qs: STARTER_QS.length, weeks: buildStarterRoutine({ goal: 'muscle', days: 3, runs: 0, equip: 'full', exp: 1 }).weeks.length,
    ten: Math.max(...(buildIntakeSystemPrompt().match(/^\d+\. /gm) || []).map(parseFloat)) }));
  const lib = Number(one(/Search (\d+)\+ exercises/)); assert(lib <= c.lib && c.lib < lib + 10, 'the library: ' + lib + '+ said, ' + c.lib);
  eq([Number(one(/build an? (\d+)-week starter plan/)), one(/The starter asks up to (\w+), one tap each/), one(/The Coach asks up to (\w+)/)], [c.weeks, { 5: 'five' }[c.qs], { 10: 'ten' }[c.ten]], 'the two ways in');
  // the examples in small type are what the runner writes for some load
  const eg = await p.evaluate(() => { const f = (s) => s.replace(/\u00a0/g, ' ').toUpperCase(), r = { warm: {}, plates: {} };
    for (let w = 45; w <= 500; w += 2.5) { r.warm[f(_warmupRamp(w, true))] = w; r.plates[f(_plateMath(w))] = w; } return r; });
  const mono = await p.evaluate(() => [...document.querySelectorAll('#wf-view .mono')].map((e) => e.textContent.replace(/\u00a0/g, ' ').toUpperCase()));
  assert(mono.some((x) => eg.warm[x]) && mono.some((x) => eg.plates[x]), 'a warm-up and a plate line the runner would write: ' + J(mono.slice(0, 3)));
  // every week of the starter plan carries one of the four blocks shown
  const cards = await p.evaluate(() => [...document.querySelectorAll('#wf-view .ed-block-id')].map((e) => e.textContent.toUpperCase()));
  eq(cards, await p.evaluate(() => _starterBlocks({ goal: 'muscle' }).map((b) => b.name)), 'the starter plan\u2019s blocks');
}));
// Every place the three texts send the owner to: the group and the row are in Settings.
serial('C3: every path in the texts leads somewhere', async () => {
  const today = new Date(), iso = today.getFullYear() + '-' + String(today.getMonth() + 1).padStart(2, '0') + '-' + String(today.getDate()).padStart(2, '0'), st = S.states(iso).everyday;
  const { boot } = require('../lib/harness'), app = await boot(Object.assign(process.env.FP150_PAGE ? { html: fs.readFileSync(process.env.FP150_PAGE, 'utf8') } : {}, { native: true, shell: 'tabs65', seed: st.seed, init: S.init({ keep: st.seed }) }));
  try {
    const p = app.page; await p.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 });
    const T = await texts(p), groups = await p.evaluate(() => _settingsModel(1).sections.map((s) => [s.head || '', s.rows.map((r) => r.title || '')])), seen = [];
    Object.keys(T).forEach((k) => { let i = -1;
      while ((i = T[k].indexOf('Settings \u2192 ', i + 1)) >= 0) {
        if (/iOS $/.test(T[k].slice(0, i))) continue;   // the iPhone's own Settings
        const rest = T[k].slice(i + 11), g = groups.filter((x) => x[0] && rest.startsWith(x[0].split(' \u00b7 ')[0]))[0];
        assert(g, k + ': no such group: ' + rest.slice(0, 50));
        const after = rest.slice(g[0].split(' \u00b7 ')[0].length);
        if (after.startsWith(' \u2192 ')) { const r = g[1].filter((t) => t && after.slice(3).startsWith(t))[0]; assert(r, k + ': no such row in ' + g[0] + ': ' + after.slice(3, 50)); seen.push(r); }
      } });
    ['Routines', 'Restore previous programme', 'Export backup', 'Apple Health', 'Native copy', 'Remove key'].forEach((r) => assert(seen.indexOf(r) >= 0, 'named in none: ' + r + ' (' + seen + ')'));
  } finally { await app.close(); }
});
serial('C4: both copies of the policy say where data goes, on one date, and their links lead somewhere', () => using({ seed: plan({}) }, async (app, p) => {
  const T = await texts(p), FACTS = { 'iCloud Drive': /iCloud Drive/, GitHub: /GitHub/, Anthropic: /Anthropic/, 'the first name': /first name/i, 'the note on Today': /note on Today/, 'the note after a workout': /after a workout|after each workout/,
    'the watch app\u2019s own switch': /Workout tracking/, 'sleep and heart data': /sleep/i, photos: /photo/i, 'removing the key': /Removing the key \(Settings \u2192 AI Coach \u2192 Remove key\) stops all/, 'what stays after the app is deleted': /[Uu]ninstalling|[Dd]eleting the app/ };
  ['app', 'web'].forEach((k) => Object.keys(FACTS).forEach((f) => assert(FACTS[f].test(T[k]), 'the policy ' + (k === 'app' ? 'in the app' : 'on the web') + ' says nothing of ' + f)));
  const day = (s) => { const d = new Date(s); return [d.getFullYear(), d.getMonth(), d.getDate()]; };
  eq(day(T.app.match(/LAST UPDATED (\d+ [A-Z]+ \d{4})/)[1]), day(T.web.match(/Last updated: (\w+ \d+, \d{4})/)[1]), 'the dates');
  const hrefs = [...POLICY.matchAll(/<a [^>]*href="([^"]+)"/g)].map((m) => m[1]).filter((h) => !/^(https:|mailto:)/.test(h));
  hrefs.forEach((h) => assert(!/^\//.test(h) && fs.existsSync(path.join(__dirname, '..', '..', h === './' ? 'index.html' : h)), 'the site\u2019s own link ' + h + ' leads nowhere'));
  assert(hrefs.length >= 2, 'two ways back');
}));
// Sentences that were untrue, each by what made it so.
serial('C5: what was untrue is said nowhere any more', () => using({ native: true, seed: plan({ seed: Object.assign({ kt_hk_last_sync: '1', kt_readiness_on: '1', kt_health_write: '1' }, KEY) }) }, async (app, p) => {
  const T = await texts(p), NOT = [/exclusively on your device/, /nothing leaves your device/, /phone home/i, /only when you chat/, /never writes to Health/, /everything stays on-device/, /All data on-device/, /full history/, /automatically\. "?couldn/,
    /count toward your (activity )?rings/, /only on this phone/, /no questions asked/, /[Uu]ndo any programme change/, /after every set/, /10-question intake/, /single tool call/, /About \u2192 Storage/, /delete or correct any log/, /used solely to send your messages/];
  const sheets = await p.evaluate(() => { openHealthSettings(); const h = document.body.innerText; document.querySelectorAll('.kt-sheet-overlay').forEach((e) => e.remove()); openProfileSheet(); const q = [...document.querySelectorAll('.kt-sheet-overlay')].pop().textContent; return h + ' ' + q; });
  const all = { how: T.how, 'the policy in the app': T.app, 'the policy on the web': T.web, 'the sheets': flat(sheets) };
  Object.keys(all).forEach((k) => NOT.forEach((re) => assert(!re.test(all[k]), k + ' still says ' + re)));
}));

// ── D. The lines beside the Health switches ──────────────────────────────────
serial('D: saving lifts and the readiness score say what the switch does', async () => {
  const subs = async (seed) => { let r; await using({ native: true, seed: plan({ seed: Object.assign({ kt_hk_last_sync: '1' }, seed) }) }, async (app, p) => {
    r = await p.evaluate(() => { openHealthSettings(); const o = {}; document.querySelectorAll('.settings-row').forEach((e) => { const t = e.querySelector('.settings-row-title'), s = e.querySelector('.settings-row-sub'); if (t && s) o[t.textContent] = s.textContent; }); return [o['Save lifts to Apple Health'], o['Readiness score']]; }); }); return r; };
  const ON = { kt_readiness_on: '1' }, HR = 'Sleep, HRV & resting HR each morning \u00b7 ';
  eq(await subs({}), ['Off \u2014 lifts you finish on this phone stay out of Health', 'Off \u2014 recovery-aware training'], 'both off');
  eq(await subs(Object.assign({ kt_health_write: '1' }, ON)), ['Lifts you finish on this phone appear in Health as workouts', HR + 'kept on this phone'], 'both on, no key');
  eq((await subs(Object.assign({}, ON, KEY)))[1], HR + 'sent to the Coach', 'a key saved');
});

// ── E. The backup reminder on Progress ───────────────────────────────────────
serial('E: the reminder stands only where there is no recent copy, and says which', async () => {
  const twelve = store({ kt_sessions: newest(Array.from({ length: 12 }, (_, i) => sess(add(MON, -3 * (i + 1)), 'Push'))) }), ago = (n) => String(at(add(WED, -n)).getTime());
  const says = async (native, seed) => { let r; await using({ native, seed: plan({ seed: Object.assign({}, twelve, seed) }) }, async (app, p) => { await app.tab('progress');
    r = await p.evaluate(() => { const b = document.querySelector('#screen [onclick^="snoozeBackupNudge"]'); return b ? b.parentElement.previousElementSibling.lastElementChild.textContent : null; }); }); return r; };
  eq(await says(false, {}), '12 logs live only in this browser.', 'a browser');
  eq(await says(false, { kt_last_export: ago(40) }), 'Last backup Nov 6, 2026.', 'a browser, an old backup');
  eq(await says(false, { kt_last_export: ago(5) }), null, 'a browser, a new backup');
  eq(await says(true, { kt_icloud_backup: add(WED, -2) }), null, 'an iPhone with its copy in iCloud Drive');
  eq(await says(true, { kt_icloud_backup: add(WED, -12) }), 'No copy in iCloud Drive since Dec 4, 2026.', 'an iPhone whose copy is old');
  eq(await says(true, {}), '12 logs, no copy in iCloud Drive from this phone.', 'an iPhone with none');
});
