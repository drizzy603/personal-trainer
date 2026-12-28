// What the app tells its owner about itself is so (web 20261223-80): How It Works, the privacy policy (privacy.html and
// the copy opened from Settings), the lines beside a switch, where a backup is said to be, and the backup reminder on
// Progress. What a case below names is read back from the code that makes it, so a change there fails here until the words
// follow; the other numbers and sentences are held by no case.
// FP150_PAGE and FP150_ONLY: tests/lib/planned.js.
const fs = require('fs');
const path = require('path');
const { serial, J, eq, assert, at, add, MON, WED, THU, sess, jog, sport, weighed, newest, plan, none, store, using } = require('../lib/planned');
const S = require('../lib/settings-states');

const KEY = { kt_apikey: 'sk-ant-api03-test' };
const ROOT = path.join(__dirname, '..', '..'), POLICY = fs.readFileSync(path.join(ROOT, 'privacy.html'), 'utf8'), PLIST = fs.readFileSync(path.join(ROOT, 'ios', 'App', 'App', 'Info.plist'), 'utf8');
const plist = (k) => PLIST.match(new RegExp('<key>' + k + '</key>\\s*<string>([^<]+)<'))[1];   // the names iOS shows: the app's, its iCloud folder's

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
serial('A3: another tab or page, a card put away, a day that is done and a phone with no programme ask for nothing as the page shows', async () => {
  const shown = async (seed, fn) => using({ init: NET('hidden'), seed }, async (app, p) => { if (fn) await fn(app, p); else { await p.evaluate(() => __see('visible')); await app.wait(300); } return asked(p).then((n) => eq(n, fn ? 1 : 0, 'asked')); });
  await shown(plan({ seed: KEY }), async (app, p) => {
    await p.evaluate(() => { switchTab('progress'); __see('visible'); }); await app.wait(200); eq(await asked(p), 0, 'on Progress');
    await app.tab('log'); await app.wait(300); eq(await asked(p), 1, 'on Log');
  });
  await shown(plan({ seed: KEY }), async (app, p) => {
    for (const page of ['Body', '+']) { await app.sub(page); await p.evaluate(() => { __see('hidden'); __see('visible'); }); await app.wait(200); eq(await asked(p), 0, 'on Log\u2019s ' + page); }
    await app.sub('Workout'); await app.wait(300);
  });
  await shown(plan({ seed: Object.assign(store({ kt_sessions: [sess(WED, 'Pull')] }), KEY) }));   // the day is done
  await shown(plan({ seed: Object.assign({ kt_coach_card_off: WED }, KEY) }));                    // the card was put away today
  await shown(none(KEY));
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
    // the chat's own words: the last n messages from the owner's first one on, and the photos of the newest only. Asked twice,
    // the second time with two replies in a row, so that one message more or fewer than the text says shows in one of them
    const w = T.web.match(/last (\d+) messages of the chat/), said20 = w && Number(w[1]); assert(said20, 'the text names how many messages');
    for (const twice of [false, true]) {
      const [sent, want, photos] = await p.evaluate(async ([twice, n]) => {
        const pic = { type: 'image', source: { type: 'base64', media_type: 'image/jpeg', data: 'AAAA' } };
        const h = Array.from({ length: 40 }, (_, i) => ({ role: i % 2 ? 'assistant' : 'user', content: i % 2 ? 'Message ' + i : [pic, { type: 'text', text: 'Message ' + i }] }));
        if (twice) h.splice(36, 0, { role: 'assistant', content: 'And this' });
        coachMessages = h; const r = coachSend('Now what?'); if (r.ok) await r.done;
        const last = h.slice(0, twice ? 41 : 40).concat({ role: 'user' }).slice(-n); while (last[0].role !== 'user') last.shift();
        const out = __asked[__asked.length - 1].messages; return [out.length, last.length, out.filter((m) => J(m.content).includes('"image"')).length];
        function J(x) { return JSON.stringify(x); }
      }, [twice, said20]);
      eq([sent, photos], [want, 1], 'the chat\u2019s messages and photos sent' + (twice ? ', two replies in a row' : ''));
    }
  });
});
serial('C1b: the readiness figures go along with a message only when the app has today\u2019s', async () => {
  const FIGURES = ['82/100', '7.5h sleep', 'HRV +4%', 'resting HR -2%'], sent = async (seed) => { let r; await using({ native: true, seed: plan({ seed }) }, async (app, p) => { r = await p.evaluate(() => buildSystemPrompt()); }); return FIGURES.filter((w) => r.includes(w)); };
  const of = (date) => ({ kt_readiness_on: '1', kt_readiness: J({ date, score: 82, zone: 'Primed', parts: { sleep: 7.5, hrvDelta: 4, rhrDelta: -2 } }) });
  eq(await sent(of(WED)), FIGURES, 'today\u2019s');
  eq([await sent(of(add(WED, -1))), await sent({})], [[], []], 'yesterday\u2019s, and none');
});
serial('C2: the ways in and the blocks on How It Works are the ones the app builds', () => using({ seed: plan({}) }, async (app, p) => {
  const T = await texts(p), one = (re) => { const m = T.how.match(re); assert(m, 'the text no longer says ' + re); return m[1]; };
  const c = await p.evaluate(() => ({ lib: EXERCISE_DB.length, qs: STARTER_QS.length, weeks: buildStarterRoutine({ goal: 'muscle', days: 3, runs: 0, equip: 'full', exp: 1 }).weeks.length,
    ten: Math.max(...(buildIntakeSystemPrompt().match(/^\d+\. /gm) || []).map(parseFloat)) }));
  const lib = Number(one(/Search (\d+)\+ exercises/)); assert(lib <= c.lib && c.lib < lib + 10, 'the library: ' + lib + '+ said, ' + c.lib);
  eq([Number(one(/build an? (\d+)-week starter plan/)), one(/The starter asks up to (\w+), one tap each/), one(/The Coach asks up to (\w+)/)], [c.weeks, { 5: 'five' }[c.qs], { 10: 'ten' }[c.ten]], 'the two ways in');
  // every week of the starter plan carries one of the four blocks shown, and each card says what its weeks hold
  const cards = await p.evaluate(() => [...document.querySelectorAll('#wf-view .ed-block')].map((e) => [e.querySelector('.ed-block-id').textContent.toUpperCase(), e.querySelector('.ed-block-desc').textContent]));
  eq(cards.map((x) => x[0]), await p.evaluate(() => _starterBlocks({ goal: 'muscle' }).map((b) => b.name)), 'the starter plan\u2019s blocks');
  one(/(The starter gives a load for each day's main lift if you train with weights)/);
  assert(/^Harder sets than Base\. With weights, the main lifts go up every week\.$/.test(cards[1][1]) && /^Fewer reps than any week before, and the heaviest loads if you train with weights\./.test(cards[2][1]), 'the cards\u2019 words: ' + J(cards));
  eq(await p.evaluate(() => { const out = [];
    ['muscle', 'strength', 'lean', 'moving'].forEach((goal) => ['full', 'db', 'bw'].forEach((equip) => {
      const W = buildStarterRoutine({ goal, equip, days: 5, runs: 0, exp: 1 }).weeks, of = (b) => W.filter((w) => w.bName === b), rows = (w) => LIFT_KEYS.reduce((a, k) => a.concat(w[k] || []), []);
      const reps = (b) => of(b).reduce((a, w) => a.concat(rows(w).filter((e) => !_heldLift(e.name)).map((e) => e.reps)), []), load = (w) => rows(w).filter((e) => e.isMain).map((e) => e.weight), say = (ok, what) => { if (!ok) out.push(goal + ', ' + equip + ': ' + what); };
      say(W.every((w) => rows(w).every((e) => (e.weight > 0) === (equip !== 'bw' && !!e.isMain))), 'a load for the main lifts alone, and only with weights');
      say(of('BUILD').every((w) => rows(w).every((e, i) => e.rpe > rows(W[0])[i].rpe)), 'Build is harder than Base');
      say(Math.max(...reps('PEAK')) < Math.min(...reps('BASE').concat(reps('BUILD'))), 'Peak has the fewest reps so far');
      if (equip === 'bw') return;
      of('BUILD').map(load).forEach((l, i, a) => { if (i) say(l.every((x, j) => x > a[i - 1][j]), 'Build goes up every week'); });
      say(load(of('PEAK')[0]).every((x, j) => W.every((w) => w.bName === 'PEAK' || load(w)[j] < x)), 'Peak is the heaviest');
    })); return out; }), [], 'what the starter plan holds');
}));
serial('C2b: the examples on How It Works are what the workout writes', async () => {
  const LIFT = 'Barbell Row', log = (rpe) => plan({ edit: (r) => r.weeks.forEach((w) => { w.pull = [{ name: LIFT, isMain: true, sets: 3, reps: 8, rpe: 7, weight: 185 }]; }),
    seed: store({ kt_sessions: newest(Array.from({ length: 10 }, (_, i) => { const s = sess(add(WED, -7 * (i + 1)), 'Pull', { [LIFT]: [[185, 8], [185, 8], [185, 8]] }); s.exercises[0].rpe = rpe; return s; })) }) });
  const say = (s) => s.replace(/\u00a0/g, ' ').toUpperCase().trim();
  let row; await using({ seed: log(7) }, async (app, p) => {
    row = await p.evaluate(() => { const o = {}; document.querySelectorAll('#wf-view .ed-row').forEach((e) => { const t = e.querySelector('.ed-row-title'), s = [...e.querySelectorAll('.ed-row-sub')].map((x) => x.textContent); if (t) o[t.textContent] = s; }); return o; });
    const num = (t, re) => { const m = (row[t] || [''])[0].match(re); assert(m, t + ' no longer says ' + re + ': ' + J(row[t])); return m[1]; };
    const [warm, plates] = await p.evaluate(([a, b]) => [_warmupRamp(a, true), _plateMath(b)], [Number(num('Warm-up ramp', /For (\d+) lb on a barbell:/)), Number(num('Plate math', /For (\d+) lb:/))]);
    eq([say(row['Warm-up ramp'][1]), say(row['Plate math'][1])], [say(warm), say(plates)], 'the warm-up and the plates');
    // the hint, from last week's sets; the effort a set is saved with when it is not tapped
    eq(num('Progression hints', /in every set last time, at about RPE (\d) or less/), '7', 'the hint\u2019s limit');
    await p.evaluate(() => { openDeckRunner('Pull'); runnerEngaged = true; paintRunner(); });
    eq(say(await p.$eval('#runner-root .kt-overload', (e) => e.textContent)), say(row['Progression hints'][1]), 'the hint');
    num('Effort per set', /(starts at the planned effort, then stays where you last tapped it)/);
    eq(await p.evaluate(() => { const go = () => { runnerResting = false; runnerEngaged = true; runnerCompleteSet(); }; go(); runnerSetRpe(10); go(); go(); const l = runnerRpeLog[runnerSession.exercises[0].name]; return l; }), [7, 10, 10], 'the effort saved: no tap, a tap on 10, no tap');
    // six seconds, and eight weights
    const secs = await p.evaluate(() => { const st = window.setTimeout; let ms = 0; window.setTimeout = (f, t) => { ms = Math.max(ms, t || 0); return st(f, t); }; showUndoToast('x', () => {}); window.setTimeout = st; return ms / 1000; });
    eq(num('Nothing is stuck', /undone for (\w+) seconds/), { 6: 'six' }[secs], 'the undo');
  });
  await using({ seed: log(7) }, async (app, p) => {
    const n = await p.evaluate(() => { toggleTodaySparkIdx(0); return ((document.getElementById('screen').textContent.match(/(\d+) sessions/i) || [])[1]); });
    const said = row['Peek any lift\u2019s trend'] || row["Peek any lift's trend"]; eq([said[0].match(/last (\w+) logged weights/)[1], said[1].match(/(\d+) SESSIONS/)[1]], [{ 8: 'eight' }[n], n], 'the weights a lift\u2019s line shows, of ten logs');
  });
  await using({ seed: log(8) }, async (app, p) => { await p.evaluate(() => { openDeckRunner('Pull'); runnerEngaged = true; paintRunner(); }); eq(await app.has('#runner-root .kt-overload'), false, 'a hint at RPE 8'); });
  // one set of the last time under today's reps: no hint
  const short = log(7), last = JSON.parse(short.kt_sessions); last[0].exercises[0].reps = [8, 8, 7]; short.kt_sessions = J(last);
  await using({ seed: short }, async (app, p) => { await p.evaluate(() => { openDeckRunner('Pull'); runnerEngaged = true; paintRunner(); }); eq(await app.has('#runner-root .kt-overload'), false, 'a hint after a set that fell short'); });
  // the mark on the card: a load over the best so far, not the same one again and not the first ever logged
  assert(/^When a set is heavier than your best so far on that lift, the card marks it\. The summary names it again when you finish\. The first time you do a lift is the one to beat, not a record\.$/.test(row['PR detection'][0]), 'the record line: ' + row['PR detection'][0]);
  for (const [seed, load, mark] of [[log(7), 185, false], [log(7), 190, true], [plan({ edit: (r) => r.weeks.forEach((w) => { w.pull = [{ name: LIFT, isMain: true, sets: 3, reps: 8, rpe: 7, weight: 185 }]; }) }), 190, false]]) await using({ seed }, async (app, p) => {
    eq(await p.evaluate(async (load) => { recomputePRs(); openDeckRunner('Pull'); runnerEngaged = true; runnerWeights['Barbell Row'] = load; paintRunner(); runnerCompleteSet(); await new Promise((r) => setTimeout(r, 150)); return /NEW RECORD/i.test(document.getElementById('runner-root').textContent); }, load), mark, 'a mark at ' + load + ' lb, ' + (seed.kt_sessions && seed.kt_sessions !== '[]' ? 'the best 185' : 'nothing logged before'));
  });
  await using({ seed: plan({ seed: store({ kt_bw: newest(Array.from({ length: 14 }, (_, i) => weighed(add(WED, -2 * i), 180 + i))) }) }) }, async (app, p) => {
    await app.sub('Body'); const n = await p.evaluate(() => document.querySelectorAll('#screen [onclick^="deleteBodyWeight("]').length);
    eq((row['Fix a wrong entry'][0].match(/Each of your last (\w+) weigh-ins has its \u00d7 on Log \u2192 Body/) || [])[1], { 10: 'ten' }[n], 'the weigh-ins with an \u00d7, of fourteen: ' + n);
  });
  eq(row['Daily auto-backup'][1], 'Files \u2192 iCloud Drive \u2192 ' + plist('NSUbiquitousContainerName'), 'the folder in iCloud Drive');
});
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
    const subs = await p.evaluate(() => { _switchTabLocal('log'); return [...document.querySelectorAll('#screen .log-subtab')].map((b) => b.textContent.trim()); }); let logs = 0;
    Object.keys(T).forEach((k) => [...T[k].matchAll(/Log \u2192 (\w+)/g)].forEach((m) => { logs++; assert(subs.indexOf(m[1]) >= 0, k + ': Log has no ' + m[1] + ' (' + subs + ')'); })); assert(logs, 'no path into Log');
    // the card a reply of the Coach's leaves, whose button takes the change back
    const card = await p.evaluate(() => { localStorage.setItem('kt_routine_backup_scope', 'x'); coachMessages = [{ role: 'assistant', content: 'Done.', _undo: 'x' }];
      const m = _planChangeModel([{ name: 'set_exercise_weight', input: { name: 'Bench Press', weight: 190 }, result: { ok: true } }], 0); return [m.head.split(' \u00b7 ')[0], m.actions[0].label]; });
    assert(T.how.includes(card.join(' \u2192 ')), 'the card reads ' + card);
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
    /count toward your (activity )?rings/, /only on this phone/, /no questions asked/, /[Uu]ndo any programme change/, /after every set/, /10-question intake/, /single tool call/, /About \u2192 Storage/, /delete or correct any log/, /used solely to send your messages/,
    /planned effort is saved/, /so your training history survives/, /when the AI Coach is asked/, /loads and effort are written out/, /first time you use a Health feature in Settings/, /neither keeps it nor sends it/, /unedited imports\b/, /Beat your record on a lift/, /or send it to the phone/, /A wrong weigh-in has its/, /workouts sync when you open/, /is in neither file/];
  const sheets = await p.evaluate(() => { openHealthSettings(); const h = document.body.innerText; document.querySelectorAll('.kt-sheet-overlay').forEach((e) => e.remove()); openProfileSheet(); const q = [...document.querySelectorAll('.kt-sheet-overlay')].pop().textContent; return h + ' ' + q; });
  const all = { how: T.how, 'the policy in the app': T.app, 'the policy on the web': T.web, 'the sheets': flat(sheets) };
  // the pages of native Settings, as the files FPCore reads hold them (spec 137: they are what the page builds)
  const FX = path.join(__dirname, '..', '..', 'ios/App/FPKit/Tests/FPCoreTests/Fixtures/settings');
  fs.readdirSync(FX).filter((f) => /\.json$/.test(f)).forEach((f) => { all['native Settings, ' + f] = fs.readFileSync(path.join(FX, f), 'utf8'); });
  assert(Object.keys(all).length > 8 && /Auto-log Watch workouts/.test(all['native Settings, everyday.json']), 'the native pages are read too');
  assert(/Kept on this phone and in your backups\./.test(all['the sheets']) && await p.evaluate(() => BACKUP_KEYS.indexOf('kt_profile') >= 0), 'the profile sheet says where the profile goes');
  Object.keys(all).forEach((k) => NOT.forEach((re) => assert(!re.test(all[k]), k + ' still says ' + re)));
}));

// ── D. The lines beside the Health switches ──────────────────────────────────
serial('D: each Health line says what its switch does', async () => {
  const subs = async (seed) => { let r; await using({ native: true, seed: plan({ seed: Object.assign({ kt_hk_last_sync: '1' }, seed) }) }, async (app, p) => {
    r = await p.evaluate(() => { openHealthSettings(); const o = {}; document.querySelectorAll('.settings-row').forEach((e) => { const t = e.querySelector('.settings-row-title'), s = e.querySelector('.settings-row-sub'); if (t && s) o[t.textContent] = s.textContent; }); return o; }); }); return r; };
  const LIFTS = 'Save lifts to Apple Health', READY = 'Readiness score', BACK = 'Background Watch sync', ON = { kt_readiness_on: '1' }, HR = 'Sleep, HRV & resting HR each morning \u00b7 ', SCORE = 'Off \u2014 a daily score from your sleep, HRV & resting HR';
  const off = await subs({}), on = await subs(Object.assign({ kt_health_write: '1', kt_bg_sync: '1' }, ON)), keyed = await subs(Object.assign({}, ON, KEY)), today = { kt_readiness: J({ date: WED, score: 82, zone: 'Primed' }) };
  eq([off[LIFTS], off[READY], off[BACK]], ['Off \u2014 lifts you finish on this phone stay out of Health', SCORE, 'Off \u2014 new workouts are looked for only while the app is open'], 'all off');
  eq([on[LIFTS], on[READY], on[BACK]], ['Lifts you finish on this phone appear in Health as workouts', HR + 'kept on this phone', 'iOS wakes the app for new workouts; they are ready when you open it'], 'all on, no key');
  eq([keyed[READY], (await subs(KEY))[READY]], [HR + 'sent to the Coach', SCORE + ', sent to the Coach'], 'a key saved');
  eq([(await subs(Object.assign({}, today, ON)))[READY], (await subs(Object.assign({}, today, ON, KEY)))[READY]], ['Today: 82 \u00b7 Primed', 'Today: 82 \u00b7 Primed \u00b7 sent to the Coach'], 'with today\u2019s score');
});
serial('D2: resetting the Health import does what its question says', () => using({ native: true, seed: plan({ seed: Object.assign({ kt_hk_last_sync: '1', kt_hk_imported: '["a","b","c"]', kt_hk_gone: '[{"id":"d"}]', kt_autolog_runs: '1', kt_readiness_on: '1', kt_bg_sync: '1' },
  store({ kt_runs: [jog(MON, 5, '25:00', { note: 'From Apple Health' }), jog(add(MON, -1), 8, '45:00', { note: 'From Apple Health', hkOrig: { km: 7 } })], kt_sports: [sport(add(MON, -2), 'Swimming', { avgHR: 120 }, { notes: 'From Apple Health' })] })) }) }, async (app, p) => {
  const said = await p.evaluate(() => { openHealthSettings(); const r = [...document.querySelectorAll('.settings-row')].filter((e) => /^Reset Apple Health import/.test(e.querySelector('.settings-row-title').textContent))[0], s = r.querySelector('.settings-row-sub').textContent; r.click(); return [s, document.querySelector('.kt-close-sheet-sub').textContent]; });
  eq(said[0], 'Clear sync state and unedited imported runs', 'the row');
  eq(said[1], 'Forgets which workouts were imported or deleted, so the next import can bring them back, and removes unedited Apple Health runs. Runs you edited and imported activities stay in your log. Auto-log, readiness and background sync are switched off.', 'the question');
  await p.click('.kt-close-sheet-btn:has-text("Reset")');
  eq(await p.evaluate(() => [getRuns().map((r) => r.distance), getSportLogs().length, ['kt_autolog_runs', 'kt_readiness_on', 'kt_bg_sync'].map((k) => localStorage.getItem(k)), localStorage.getItem('kt_hk_imported'), localStorage.getItem('kt_hk_gone')]), [[8], 1, ['0', '0', '0'], null, null], 'what it left');
}));

// ── E. The backup reminder on Progress ───────────────────────────────────────
serial('E: the reminder stands only where there is no recent copy, and says which', async () => {
  const twelve = store({ kt_sessions: newest(Array.from({ length: 12 }, (_, i) => sess(add(MON, -3 * (i + 1)), 'Push'))) }), ago = (n) => String(at(add(WED, -n)).getTime());
  const says = async (native, seed) => { let r; await using({ native, seed: plan({ seed: Object.assign({}, twelve, seed) }) }, async (app, p) => { await app.tab('progress');
    r = await p.evaluate(() => { const b = document.querySelector('#screen [onclick^="snoozeBackupNudge"]'); return b ? b.parentElement.previousElementSibling.lastElementChild.textContent : null; }); }); return r; };
  eq(await says(false, {}), '12 logs live only on this device.', 'a browser');
  eq(await says(false, { kt_last_export: ago(40) }), 'Last backup Nov 6, 2026.', 'a browser, an old backup');
  eq(await says(false, { kt_last_export: ago(5) }), null, 'a browser, a new backup');
  eq(await says(true, { kt_icloud_backup: add(WED, -7) }), null, 'an iPhone whose copy in iCloud Drive is a week old');
  eq(await says(true, { kt_icloud_backup: add(WED, -8) }), 'No copy in iCloud Drive since Dec 8, 2026.', 'a day older');
  eq(await says(true, {}), '12 logs, no copy in iCloud Drive from this phone.', 'an iPhone with none');
  eq([await says(true, { kt_last_export: ago(5) }), await says(true, { kt_backup_snooze: ago(5) })], [null, null], 'an iPhone with none, exported by hand or put off');
});
// Right under the reminder stand the programme's week buttons: gone at once, or at the next paint, it let them come up
// under the finger. Answered, it stands as tall as it was until the owner has left Progress.
const PHONES = [[375, 667], [402, 874], [440, 956]], twelveLogs = () => store({ kt_sessions: newest(Array.from({ length: 12 }, (_, i) => sess(add(MON, -3 * (i + 1)), 'Push'))) });
const HELD = `(() => { const t = setInterval(() => { const P = window.Capacitor && Capacitor.Plugins; if (!P) return; clearInterval(t);
  P.Filesystem = { mkdir: async () => {}, writeFile: async () => ({}) }; P.TrovoShare = { saveToICloud: () => new Promise((r) => { (window.__land = window.__land || []).push(r); }) }; }, 1); })();`;
const phone = ([width, height]) => ({ viewport: { width, height }, hasTouch: true, isMobile: true });
// the reminder: its sentence and whether its buttons can be pressed (null: not there); the middle of one of the buttons
const strip = (p) => p.evaluate(() => { const b = document.querySelector('#screen [onclick^="snoozeBackupNudge"]'); return b && [b.parentElement.previousElementSibling.lastElementChild.textContent, getComputedStyle(b).visibility === 'visible']; });
const mid = (p, what) => p.evaluate((what) => { const b = document.querySelector('#screen [onclick^="' + what + '"]'); b.scrollIntoView({ block: 'center' }); const r = b.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; }, what);
const OLD = ['No copy in iCloud Drive since Dec 4, 2026.', true], tall = (p) => p.$eval('#kt-backup-strip', (e) => Math.round(e.getBoundingClientRect().height));
// the answer after the next paints, and after another tab
const stays = async (app, p, says, was) => {
  eq(await tall(p), was, 'as tall as the reminder was, at once');
  await p.evaluate(() => { render(); render(); }); eq([await strip(p), await tall(p)], [[says, false], was], 'after more paints: the same answer, as tall as the reminder was');
  await app.tab('log'); await app.tab('progress'); eq(await strip(p), null, 'once Progress was left');
};
serial('E2: as a copy lands the reminder says so where it stands, and a late tap on it changes nothing', async () => {
  for (const [saved, size] of [[true, PHONES[0]], [true, PHONES[1]], [true, PHONES[2]], [false, PHONES[1]]]) await using({ native: true, init: HELD, page: phone(size), seed: plan({ seed: Object.assign({ kt_icloud_backup: add(WED, -12) }, twelveLogs()) }) }, async (app, p) => {
    await app.tab('progress'); await p.waitForFunction(() => window.__land && window.__land.length, null, { timeout: 15000 }); eq(await strip(p), OLD, 'before');
    const later = await mid(p, 'snoozeBackupNudge'), was = await tall(p);
    await p.evaluate((saved) => { window.__land[0]({ saved }); }, saved); await app.wait(100);
    if (!saved) return eq([await strip(p), await app.get('kt_icloud_backup')], [OLD, add(WED, -12)], 'no copy');
    eq([await strip(p), await app.get('kt_icloud_backup')], [['A copy is in iCloud Drive now.', false], WED], 'a copy');
    await p.touchscreen.tap(...later); await app.wait(150);
    eq([await app.get('kt_week'), await app.get('kt_backup_snooze')], [6, null], 'a tap meant for Later, ' + size);
    await stays(app, p, 'A copy is in iCloud Drive now.', was);
  });
});
serial('E3: two quick taps on Later or Export leave the programme\u2019s week alone', async () => {
  for (const native of [true, false]) for (const [what, says, key] of [['snoozeBackupNudge', 'No reminder for 30 days.', 'kt_backup_snooze'], ['exportData', native ? 'Backup saved.' : 'Backup downloaded.', 'kt_last_export']]) for (const size of PHONES)
    await using({ native, init: native ? HELD : '', page: phone(size), seed: plan({ seed: Object.assign(native ? { kt_icloud_backup: add(WED, -12) } : {}, twelveLogs()) }) }, async (app, p) => {
      await app.tab('progress'); const b = await mid(p, what), was = await tall(p);
      await p.touchscreen.tap(...b); await app.wait(120); await p.touchscreen.tap(...b); await app.wait(150);
      eq([await app.get('kt_week'), await strip(p), (await app.get(key)) > 0], [6, [says, false], true], what + ', ' + (native ? 'the app, ' : 'a browser, ') + size);
      await stays(app, p, says, was);
    });
});
serial('E4: what stands under an answered reminder is worked as ever; the keys go on from it', async () => {
  // Later, then the week back twice, or the calendar back twice: both taps count
  for (const [sel, want] of [['[onclick="adjustWeek(-1)"]', [4, [2026, 12]]], ['[aria-label="Previous month"]', [6, [2026, 10]]]]) for (const size of PHONES)
    await using({ native: true, init: HELD, page: phone(size), seed: plan({ seed: Object.assign({ kt_icloud_backup: add(WED, -12) }, twelveLogs()) }) }, async (app, p) => {
      await app.tab('progress'); await p.touchscreen.tap(...await mid(p, 'snoozeBackupNudge')); await app.wait(450);   // a third of a second on: the screen has moved, and a quicker tap on this spot would be the first one's second (spec 151)
      const b = await p.evaluate((sel) => { const e = document.querySelector('#screen ' + sel); e.scrollIntoView({ block: 'center' }); const r = e.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; }, sel);
      for (let i = 0; i < 2; i++) { await p.touchscreen.tap(...b); await app.wait(300); }
      eq([await app.get('kt_week'), await p.evaluate(() => [calYear, calMonth + 1])], want, sel + ' twice, ' + size);
    });
  await using({ native: true, init: HELD, seed: plan({ seed: Object.assign({ kt_icloud_backup: add(WED, -12) }, twelveLogs()) }) }, async (app, p) => {
    await app.tab('progress'); await p.focus('#screen [onclick^="snoozeBackupNudge"]'); await p.keyboard.press('Enter');
    eq([await strip(p), await p.evaluate(() => document.activeElement.id)], [['No reminder for 30 days.', false], 'kt-backup-strip'], 'Enter on Later');
  });
});
// Files shows the app's own folder under the app's name (looked at on iOS 27.0).
serial('F: an export and a backup made by hand say the folder they are in', () => using({ native: true, seed: plan({ seed: store({ kt_sessions: [sess(MON, 'Push')] }) }),
  init: `(() => { const t = setInterval(() => { const P = window.Capacitor && Capacitor.Plugins; if (!P) return; clearInterval(t); P.Filesystem = { mkdir: async () => {}, writeFile: async (a) => { (window.__wrote = window.__wrote || []).push(a); return {}; } }; }, 1); })();` }, async (app, p) => {
  for (const [go, word] of [['exportData', 'Saved'], ['runAutoBackupNow', 'Backed up']]) {
    const [toast, wrote] = await p.evaluate(async (go) => { window.__wrote = []; await new Promise((r) => window[go](r)); return [document.getElementById('toast').textContent, window.__wrote.map((a) => [a.directory, a.path.split('/')[0]])]; }, go);
    assert(wrote.length && wrote.every((w) => w[0] === 'DOCUMENTS' && w[1] === wrote[0][1]), go + ' wrote ' + J(wrote));
    eq(toast.replace(/^(Saved|Backed up) to /, '$1: '), word + ': Files \u203a On My iPhone \u203a ' + plist('CFBundleDisplayName') + ' \u203a ' + wrote[0][1], go);
  }
}));
serial('F2: the app keeps one backup for each day of the week, in Files and in iCloud Drive, as both policies say', () => using({ native: true, seed: plan({ seed: store({ kt_sessions: [sess(MON, 'Push')] }) }),
  init: `(() => { const t = setInterval(() => { const P = window.Capacitor && Capacitor.Plugins; if (!P) return; clearInterval(t); window.__wrote = window.__wrote || [];
    P.Filesystem = { mkdir: async () => {}, writeFile: async (a) => { window.__wrote.push(a.path); return {}; } }; P.TrovoShare = { saveToICloud: async (a) => { window.__wrote.push('cloud/' + a.name); return { saved: true }; } }; }, 1); })();` }, async (app, p) => {
  const T = await texts(p); assert(/keeps one for each day of the week/.test(T.app) && /keeps one for each day of the week/.test(T.web), 'both policies say it');
  const files = async (iso) => { await p.clock.setFixedTime(at(iso, 9)); await p.evaluate(async () => { window.__wrote = []; await new Promise((r) => runAutoBackupNow(r)); }); await app.wait(50); return p.evaluate(() => [...new Set(window.__wrote)].sort()); };
  const want = (d) => ['Supero/auto-backup-' + d + '.json', 'Supero/auto-backup-latest.json', 'cloud/supero-backup-' + d + '.json', 'cloud/supero-backup-latest.json'].sort();
  const days = ['wed', 'thu', 'fri', 'sat', 'sun', 'mon', 'tue', 'wed']; for (let i = 0; i < 8; i++) eq(await files(add(WED, i)), want(days[i]), 'day ' + i);
}));
