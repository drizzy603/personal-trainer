// FPCore's fixtures of the native programme (build 69), built by the page itself: what `programme.read` answers for the
// whole of it, for one exercise, for a list to choose from and for a workout that is filed, in
// ios/App/FPKit/Tests/FPCoreTests/Fixtures/programme (the files' first word says which: plan, lift, choose, log).
//   node tests/golden/dump-programme.js          writes them
//   node tests/golden/dump-programme.js --check  exits 1 when the page builds others (tests/golden/check.sh runs it)
// The clock is fixed (UTC). Specs 169 and 170 hold the words; these files hold what FPCore must be able to read.
process.env.TZ = 'UTC';
const fs = require('fs');
const path = require('path');
const { boot, SEED } = require('../lib/harness');

const ROOT = path.resolve(__dirname, '..', '..');
const OUT = path.join(ROOT, 'ios/App/FPKit/Tests/FPCoreTests/Fixtures/programme');
const J = JSON.stringify, text = (v) => JSON.stringify(v, null, 1) + '\n';

// ── A programme in its third week, on Thursday 8 October 2026 ──
const lift = (name, sets, reps, weight, o) => Object.assign({ name, sets, reps, weight, rpe: 8 }, o || {});
const light = (w) => w % 4 === 0;   // weeks 4, 8 and 12
const PUSH = (w) => [lift('Bench Press', light(w) ? 2 : 4, w < 9 ? 6 : 4, light(w) ? 130 : 170 + w * 5, { isMain: true }), lift('Overhead Press', 3, 10, light(w) ? 70 : 95), lift('Cable Fly', 3, 10, 30, { ss: true }), lift('Triceps Pushdown', 3, 10, 50)];
const PULL = () => [lift('Barbell Row', 4, 6, 135, { isMain: true }), lift('Barbell Curl', 3, 10, 50), lift('Plank', 3, 45, 0), lift('Pull Up', 3, 8, 0), lift('Reverse Fly', 3, '12-15', 20, { rpe: 7 })];
const set = (w, r, e) => [w, r, e || 8];
const workout = (date, lifts, o) => Object.assign({ id: Date.parse(date + 'T10:00:00Z'), date, type: 'Push', week: 2, note: '', prs: [],
  exercises: Object.keys(lifts).map((name) => { const s = lifts[name]; return { name, sets: s.length, reps: s.map((x) => x[1]), weight: Math.max(...s.map((x) => x[0])), weightLog: s.map((x) => x[0]), rpe: 8, rpeLog: s.map((x) => x[2]) }; }) }, o || {});
const LAST = workout('2026-10-06', { 'Bench Press': [set(185, 6, 7), set(185, 6), set(185, 5, 10)], 'Cable Fly': [set(30, 10), set(30, 10)], 'Triceps Pushdown': [set(50, 12)], Plank: [set(0, 45)] }, { label: 'Chest + Back', supersets: [1] });
const BEFORE = workout('2026-09-29', { 'Bench Press': [set(180, 6)], 'Arnold Press': [set(35, 10)] });
function seed(o = {}) {
  const r = JSON.parse(SEED.kt_routine);
  Object.assign(r, { weekPlan: ['Push', 'Pull', 'Run', 'Push', 'Rest', 'Arms', 'Rest'], startedAt: Date.parse('2026-09-21T00:00:00Z') });
  r.weeks.forEach((w, i) => {
    delete w.weekPlan; w.runs = {}; w.sports = {}; w.wkNote = i === 2 ? 'Leave two in the tank on every set.' : ''; ['push', 'pull', 'legs', 'legs2', 'arms', 'day6', 'day7'].forEach((k) => { w[k] = []; });
    w.push = PUSH(i + 1); w.pull = PULL(); w.bName = light(i + 1) ? 'Deload' : i < 8 ? 'BASE' : 'Strength block';
  });
  if (o.starter) r.starter = true;
  return Object.assign({ kt_routine: J(r), kt_week: String(o.week || 3), kt_week_monday: o.monday || '2026-10-05', kt_sessions: J([LAST, BEFORE]), kt_prs: '{}', kt_weights: '{}', kt_runs: '[]', kt_sports: '[]' }, o.more || {});
}
// What the owner has done to it from week 3 on: a weight, an order, one off, one more, another main lift.
const CHANGED = () => { const go = (f) => _commitRoutine(f, { scope: 'test' }); go((cr) => _rtApply(cr, Object.assign(_rtDraft(cr, 'Push', 'Overhead Press', 2), { w: 100, climb: 'hold' }))); go((cr) => _progMove(cr, 'push', 'Overhead Press', 2, 2));
  go((cr) => _progRemove(cr, 'pull', 'Barbell Curl', 2)); go((cr) => _progAdd(cr, 'pull', { name: 'Face Pull', sets: 3, reps: 12, rpe: 8, weight: 40 }, 2, 'Pull Up')); go((cr) => _progMakeMain(cr, 'pull', 'Pull Up', 2)); };
const KEY = LAST.id + ':2026-10-06';
// each state: its seed, what is done to it first, and its files: [what, key, fields, text]
const STATES = [
  { seed: seed(), files: {
    lift: ['lift', '3/Push/Bench Press'], 'lift-typed': ['lift', '3/Push/Bench Press', { load: '195', sets: '5', count: '5' }], 'lift-flat': ['lift', '3/Push/Overhead Press', { load: '100' }],
    'lift-bad': ['lift', '3/Push/Bench Press', { load: '195', sets: '0' }], 'lift-gone': ['lift', '2/Push/Bench Press'], 'lift-held': ['lift', '3/Pull/Plank'], 'lift-body': ['lift', '3/Pull/Pull Up'], 'lift-span': ['lift', '3/Pull/Reverse Fly'],
    'lift-swap': ['lift', '3/Push/Overhead Press', { swap: 'Arnold Press' }], 'lift-twice': ['lift', '3/Push/Overhead Press', { swap: 'Bench Press' }], 'lift-open': ['lift', '3/Push/Overhead Press', { swap: 'Lateral Raise' }],
    choose: ['choose', 'swap:3/Push/Overhead Press'], 'choose-add': ['choose', 'add:3/Push'], 'choose-found': ['choose', 'add:3/Push', null, 'press'], 'choose-none': ['choose', 'swap:3/Pull/Plank', null, 'qqq'], 'choose-log': ['choose', 'log:' + KEY],
    log: ['log', KEY], 'log-left-out': ['log', KEY, null, 'Barbell Curl'], 'log-new': ['log', KEY, null, 'Overhead Press'], 'log-known': ['log', KEY, null, 'Arnold Press'] } },
  // changed by the owner, a next round set, the Coach at hand, a workout under way
  { seed: seed({ more: { kt_routine_next: J({ startsOn: '2026-12-14', at: Date.parse('2026-10-08T10:00:00Z') }), kt_apikey: 'sk-ant-api03-test' } }), do: CHANGED, files: { plan: ['plan', ''], 'lift-coach': ['lift', '3/Push/Overhead Press'] } },
  // a starter plan in kilos, in a lighter week, with no Coach
  { seed: seed({ starter: true, week: 4, more: { kt_unit_w: 'kg' } }), do: () => { runnerSession = { startedAt: 1, exercises: [], type: 'Push' }; runnerOpen = true; }, files: { 'plan-kg': ['plan', ''], 'lift-kg': ['lift', '5/Push/Bench Press', { load: '90' }] } },
];
async function files() {
  const out = {};
  for (const st of STATES) {
    const app = await boot({ native: true, shell: 'tabs69', seed: st.seed, clock: { time: new Date('2026-10-08T12:00:00Z') }, page: { timezoneId: 'UTC' } });
    try {
      await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 });
      if (st.do) await app.page.evaluate(st.do);
      for (const name of Object.keys(st.files)) {
        const got = await app.page.evaluate(([what, key, f, t]) => { const r = _pgRead(what, key, f || undefined, t); return _nativeJSON(r.ok ? r[what] : r); }, st.files[name]);
        const v = JSON.parse(got); if (v.ok === false) throw new Error(name + ': ' + got);
        out[name] = text(v);
      }
      if (app.errors.length) throw new Error('page errors: ' + app.errors.join(' | '));
    } finally { await app.close(); }
  }
  return out;
}
// The files whose text is not what the page builds now, and any file no state writes.
async function drift() {
  const now = await files(), bad = [];
  Object.keys(now).forEach((n) => { const p = path.join(OUT, n + '.json'); if (!fs.existsSync(p) || fs.readFileSync(p, 'utf8') !== now[n]) bad.push(n); });
  if (fs.existsSync(OUT)) fs.readdirSync(OUT).forEach((f) => { if (/\.json$/.test(f) && !now[f.slice(0, -5)]) bad.push(f + ' (no state writes it)'); });
  return bad;
}
module.exports = { files, drift, OUT };

if (require.main === module) {
  (async () => {
    if (process.argv.includes('--check')) {
      const bad = await drift();
      if (bad.length) { console.error('FAIL: the page answers other programmes for ' + bad.join(', ') + ' (node tests/golden/dump-programme.js writes them)'); process.exit(1); }
      console.log('ok: the page-built programmes match their fixtures');
      return;
    }
    const now = await files();
    fs.mkdirSync(OUT, { recursive: true });
    Object.keys(now).forEach((n) => fs.writeFileSync(path.join(OUT, n + '.json'), now[n]));
    console.log('wrote ' + Object.keys(now).length + ' answers to ' + path.relative(ROOT, OUT));
  })().catch((e) => { console.error('FAIL: ' + (e && e.stack || e)); process.exit(1); });
}
