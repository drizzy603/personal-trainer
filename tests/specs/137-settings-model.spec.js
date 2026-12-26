// fp-spec: self-shelled
// 137: native Settings, the page's half (build 65): the model the iPhone draws, and what a tap on each row does.
// - _settingsModel(rev) in every state of tests/lib/settings-states.js: each group's heading and every row's id, kind,
//   title, sub, value, tone, icon and place, on the list and on every page behind it. The expected rows are typed out
//   here by hand from the table of rows, never computed with the page's own helpers: a wrong rule in the page fails.
// - No character of kt_apikey is in any model, answer, log line or error text (KEY and its middle part are looked for).
const { boot, assert, run } = require('../lib/harness');
const S = require('../lib/settings-states');

// The shell every boot runs under: build 65's, its Settings native.
const SHELL = 'tabs65';

let _chain = Promise.resolve();
const only = process.env.FP137_ONLY ? new RegExp(process.env.FP137_ONLY) : null;
function serial(name, fn) {
  if (only && !only.test(name)) { process.exitCode = 1; return; }
  const prev = _chain;
  let done;
  _chain = new Promise((r) => { done = r; });
  run(name, async () => { await prev; try { await fn(); } finally { done(); } });
}
const ev = (app, fn, arg) => app.page.evaluate(fn, arg);
const local = new Date();
const TODAY = local.getFullYear() + '-' + String(local.getMonth() + 1).padStart(2, '0') + '-' + String(local.getDate()).padStart(2, '0');
const D = (n) => S.day(TODAY, n);
const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const SAY = (iso) => MONTHS[Number(iso.slice(5, 7)) - 1] + ' ' + Number(iso.slice(8)) + ', ' + iso.slice(0, 4);   // Nov 30, 2026
const STATES = S.states(TODAY);

// Boots a state as a phone whose shell draws Settings: hello answered, the shell's Settings up by the page's own
// declaration (not under another shell, nor with this iPhone's switch off), Settings the tab, the statuses read.
async function open(name, o) {
  o = o || {};
  const st = STATES[name];
  const seed = Object.assign({}, st.seed, o.seed || {});
  const app = await boot(Object.assign({ native: true, shell: o.shell || SHELL, seed,
    init: S.init({ bare: st.bare, keep: seed, store: o.store, more: o.more }) }, o.boot || {}));
  await app.page.waitForFunction(() => !!(_fp.hello && _fp.tabs.mode), null, { timeout: 10000 });
  if ((o.shell || SHELL) === 'tabs65' && seed.kt_native_settings_off !== '1') await app.page.waitForFunction(() => _fp.set.up, null, { timeout: 10000 });
  await ev(app, (a) => {
    window.__said = []; window.__asked = [];
    ['showToast', 'showUndoToast'].forEach((f) => { const was = window[f]; window[f] = function (m, x) { __said.push([m, f === 'showToast' ? x || '' : 'undo']); return was.apply(this, arguments); }; });
    switchTab('settings');
    if (a.after) { (0, eval)(a.after); render(); }
  }, { after: st.after || '' });
  if (o.store !== false) await app.page.waitForFunction(() => _fpStore.at > 0 && !_fpStore.busy);
  await app.page.waitForFunction(() => _fpChat.at > 0 && !_fpChat.busy);
  return app;
}
async function withState(name, fn, o) {
  const app = await open(name, o);
  try { await fn(app); await keyless(app, name); } finally { await app.close(); }
}
const model = (app) => ev(app, () => JSON.parse(_nativeJSON(_settingsModel(7))));
// The key nowhere: not in the model, the logs, or anything said (its fixed front is in the field's placeholder).
async function keyless(app, what) {
  const text = await ev(app, () => [_nativeJSON(_settingsModel(1)), localStorage.getItem('kt_err_log'), localStorage.getItem('kt_wch_log'), JSON.stringify(window.__said)].join('\n'));
  const key = await ev(app, () => localStorage.getItem('kt_apikey') || '');
  assert(text.indexOf(S.KEY) < 0 && text.indexOf('api03-t') < 0 && (!key || text.indexOf(key) < 0), what + ': the key is in the model or a log');
}

// ── Rows, as typed ──
const row = (id, kind, title, o) => Object.assign({ id, kind }, title ? { title } : {}, o || {});
const nav = (id, title, page, o) => row(id, 'nav', title, Object.assign({ page }, o));
const web = (id, title, o) => row(id, 'web', title, o);
const act = (id, title, o) => row(id, 'action', title, o);
const info = (id, title, o) => row(id, 'info', title, o);
const flip = (id, title, on, o) => row(id, 'toggle', title, Object.assign({ on }, o));
const note = (id, text, o) => row(id, 'note', '', Object.assign({ text }, o));
const sect = (id, head, rows) => Object.assign({ id }, head ? { head } : {}, { rows });
const opts = (...a) => a.map((x) => (Array.isArray(x) ? { id: x[0], label: x[1] } : { id: x, label: x }));
const sorted = (v) => (Array.isArray(v) ? v.map(sorted) : v && typeof v === 'object' ? Object.keys(v).sort().reduce((o, k) => { o[k] = sorted(v[k]); return o; }, {}) : v);
const same = (a, b) => JSON.stringify(sorted(a)) === JSON.stringify(sorted(b));
const show = (v) => JSON.stringify(sorted(v));

// got and want are lists of sections: the ids and headings in order, then row by row.
function compare(what, got, want) {
  const bad = [];
  const heads = (l) => l.map((s) => s.id + (s.head ? ' "' + s.head + '"' : '')).join(' | ');
  if (heads(got) !== heads(want)) bad.push('groups\n      got  ' + heads(got) + '\n      want ' + heads(want));
  const ids = (l) => [].concat(...l.map((s) => s.rows.map((r) => r.id)));
  if (ids(got).join() !== ids(want).join()) bad.push('rows\n      got  ' + ids(got).join(' ') + '\n      want ' + ids(want).join(' '));
  const all = {};
  got.forEach((s) => s.rows.forEach((r) => { all[r.id] = r; }));
  want.forEach((s) => s.rows.forEach((r) => { if (all[r.id] && !same(all[r.id], r)) bad.push(r.id + '\n      got  ' + show(all[r.id]) + '\n      want ' + show(r)); }));
  assert(!bad.length, what + ':\n    ' + bad.join('\n    '));
}
// A page of the model while the shell's status is this one.
const under = (app, status, id) => ev(app, (a) => { const was = _fpChat.st; _fpChat.st = a.status; try { return JSON.parse(_nativeJSON(_settingsModel(1))).pages.find((p) => p.id === a.id).sections; } finally { _fpChat.st = was; } }, { status, id });
const noonOf = (iso) => { const [y, m, d] = iso.split('-').map(Number); return new Date(y, m - 1, d, 12).getTime(); };
const SHORT = (iso) => MONTHS[Number(iso.slice(5, 7)) - 1] + ' ' + Number(iso.slice(8));   // Nov 30
const page = (m, id) => { const p = m.pages.find((x) => x.id === id); assert(p, 'the model has the page ' + id); return p; };

// ── The list ──
const PROFILE = web('coach.profile', 'Athlete profile', { icon: 'person' });
const HINT = note('coach.hint', 'If the Coach starts hanging on every prompt, clearing old chats (especially ones with attached screenshots) usually fixes it.');
const KEYED = [info('coach.key', 'API key', { value: 'Connected', icon: 'key' }), act('coach.removekey', 'Remove key', { tone: 'red', icon: 'xmark.circle' }),
  act('coach.clearchat', 'Clear chat history', { tone: 'red', icon: 'trash' }),
  note('coach.key.note', 'Your key is stored only on this device. Anthropic bills usage to you, typically a few cents per chat.')];
const usage = (text) => note('coach.usage', text, { act: { id: 'coach.usage.reset', label: 'Reset' } });
const NEW = act('programme.new', 'New programme', { sub: 'Archive current and generate fresh', tone: 'accent', icon: 'plus' });
const NEW_NONE = act('programme.new', 'New programme', { sub: 'Build a starter plan or one with the Coach', tone: 'accent', icon: 'plus' });
const RESTORE = act('programme.restore', 'Restore previous programme', { sub: 'Swaps back the version before the last change', tone: 'accent', icon: 'arrow.uturn.backward' });
const LIBRARY = web('programme.library', 'Exercise library', { value: '264 exercises', icon: 'book.closed' });
const routines = (value) => web('programme.routines', 'Routines', { value, icon: 'list.bullet' });
const schedule = (value) => nav('programme.schedule', 'Weekly schedule', 'schedule', { value, icon: 'calendar' });
const HISTORY = nav('programme.history', 'Programme history', 'history', { value: '2 archived', icon: 'arrow.counterclockwise' });
const rest = (value) => sect('workout.rest', 'Workout', [nav('workout.rest', 'Default rest', 'rest', { value, icon: 'stopwatch' }),
  note('workout.rest.note', 'Used when your programme does not specify a rest period.')]);
const units = (w, d) => sect('workout.units', '', [
  row('workout.weight', 'choice', 'Weight', { spoken: 'Weight unit', style: 'segmented', choices: opts('lb', 'kg'), chosen: w, icon: 'dumbbell' }),
  row('workout.distance', 'choice', 'Distance', { spoken: 'Distance unit', style: 'segmented', choices: opts('km', 'mi'), chosen: d, icon: 'point.bottomleft.forward.to.point.topright.scurvepath' }),
  note('workout.units.note', 'Your log stays in lb and km underneath. Going from kg to lb also moves your programme’s loads onto lb plates; going back to kg restores the loads you have not changed since.')]);
const TEXT_ON = flip('workout.textsize', 'Follow iOS text size', true, { sub: 'Up to 125%', icon: 'textformat.size' });
const TEXT_OFF = flip('workout.textsize', 'Follow iOS text size', false, { sub: 'Off, fixed size', icon: 'textformat.size' });
const tabs = (value) => nav('workout.tabs', 'Log tabs', 'tabs', { value, icon: 'rectangle.split.2x1' });
const REMIND_ON = flip('workout.reminder', 'Training-day reminder', true, { sub: '19:00 on training days', icon: 'bell' });
const REMIND_OFF = flip('workout.reminder', 'Training-day reminder', false, { sub: 'Off, rest timer alerts always on', icon: 'bell' });
const REMIND_NOTE = note('workout.reminder.note', 'Reminders cover the next 4 weeks and refresh each time you open Fitness Programmer.');
const EXPORT = act('data.export', 'Export backup', { sub: 'Logs, programme, profile and Coach chat', tone: 'accent', icon: 'square.and.arrow.up' });
const HEALTH_ON = nav('data.health', 'Apple Health', 'health', { value: 'On', icon: 'heart' });
const HEALTH_OFF = nav('data.health', 'Apple Health', 'health', { sub: 'Connect to import Watch workouts', value: 'Off', icon: 'heart' });
const backup = (o) => info('data.backup', 'Auto-backup', Object.assign({ icon: 'arrow.down.to.line' }, o));
const BACKUP_NOW = act('data.backupnow', 'Back up now', { tone: 'accent', icon: 'arrow.clockwise' });
const IMPORT = act('data.import', 'Import backup', { chevron: true, picker: 'json', icon: 'square.and.arrow.down' });
const undo = (when) => act('data.undorestore', 'Undo last restore', { sub: 'Brings back what was here on ' + when, tone: 'accent', icon: 'arrow.counterclockwise' });
const storage = (value, o) => nav('data.storage', 'Storage', 'storage', Object.assign({ value, icon: 'cylinder.split.1x2' }, o));
const DATA_NOTE = note('data.note', 'Your data lives on this phone.');
const theme = (value) => nav('about.theme', 'Theme', 'theme', { value, icon: 'sun.max' });
const HOW = web('about.how', 'How the app works', { icon: 'info.circle' });
const PRIVACY = web('about.privacy', 'Privacy policy', { icon: 'shield' });
const build = (value, sub) => info('about.build', 'App build', { value, sub, icon: 'arrow.clockwise' });
const copy = (sub) => nav('about.copy', 'Native copy', 'copy', { sub, icon: 'doc.on.doc' });
const coach = (value, sub) => nav('about.coach', 'Native Coach', 'nativecoach', Object.assign({ value, icon: 'bubble.left' }, sub ? { sub } : {}));
const bar = (value, sub) => nav('about.bar', 'Native tab bar', 'bar', Object.assign({ value, icon: 'dock.rectangle' }, sub ? { sub } : {}));
const set = (value) => nav('about.set', 'Native Settings', 'native', { value, icon: 'slider.horizontal.3' });
const errors = (value) => nav('about.errors', 'Error log', 'errors', { value, icon: 'exclamationmark.triangle' });
const FOOT = sect('foot', '', [note('about.foot', 'Fitness Programmer · All data stored locally', { centred: true })]);
const me = (title, sub, avatar) => sect('me', '', [nav('name', title, 'name', { sub, avatar })]);
const IN_STEP = 'In step · 24 items · 176 KB';

// What the phone holds, counted here: key and value, two bytes a character.
async function stored(app) {
  const o = await ev(app, () => { const x = {}; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); x[k] = localStorage.getItem(k).length; } return x; });
  const sum = (f) => Object.keys(o).filter(f).reduce((n, k) => n + (k.length + o[k]) * 2, 0);
  const cache = sum((k) => k === 'kt_cached_html'), chat = sum((k) => k === 'kt_coach_msgs' || k === 'kt_coach_card'), total = sum(() => true);
  const say = (b) => (b >= 1048576 ? Math.round(b / 104857.6) / 10 + ' MB' : (b === 0 ? 0 : Math.max(1, Math.round(b / 1024))) + ' KB');
  return { total: say(total), chat: say(chat), cache: say(cache), data: say(total - chat - cache), bytes: total };
}
const stamp = (app) => ev(app, () => APP_BUILD);

serial('everyday: every group and row of the list', async () => {
  await withState('everyday', async (app) => {
    const m = await model(app), b = await stored(app), v = await stamp(app);
    assert(m.v === 1 && m.rev === 7 && m.title === 'Settings' && m.room === 'heavyweight' && m.paper === true && m.dynTypeOn === true && !('route' in m), 'the head of the model');
    assert(m.boot === await ev(app, () => _fpBoot) && m.tokens.color.accent === '#0a43f5', 'its boot and colours');
    assert(m.pages.map((p) => p.id).join(' ') === 'name schedule day.mon day.tue day.wed day.thu day.fri day.sat day.sun rest theme tabs storage copy nativecoach bar health errors history native', 'the pages: ' + m.pages.map((p) => p.id).join(' '));
    compare('everyday', m.sections, [
      me('Alex', 'Week 6 of 12', 'A'),
      sect('programme', 'Programme', [schedule('6 days'), routines('Week 6 of 12'), NEW, HISTORY, RESTORE, LIBRARY]),
      rest('1 min 30 s'), units('lb', 'km'), sect('workout', '', [TEXT_ON, tabs('Run, Body'), REMIND_ON, REMIND_NOTE]),
      sect('coach', 'AI Coach', [PROFILE, ...KEYED, usage('Your key so far: 42 turns · 310k tokens in (78% from cache) · 24k out · since ' + SAY(D(-22)) + '.'), HINT]),
      sect('data', 'Data', [EXPORT, HEALTH_ON, backup({ sub: 'Backed up today · iCloud ✓' }), BACKUP_NOW, IMPORT, storage(b.total), DATA_NOTE]),
      sect('about', 'About', [theme('Heavyweight'), HOW, PRIVACY, build(v, 'Up to date'), copy(IN_STEP), coach('On'), bar('On'), set('On'), errors('None recorded')]),
      FOOT,
    ]);
  });
});

const DAYS = [['mon', 'Monday'], ['tue', 'Tuesday'], ['wed', 'Wednesday'], ['thu', 'Thursday'], ['fri', 'Friday'], ['sat', 'Saturday'], ['sun', 'Sunday']];
const pick = (d, choices, chosen) => row('day.' + d + '.pick', 'choice', '', Object.assign({ spoken: DAYS.find((x) => x[0] === d)[1], style: 'list', choices }, chosen ? { chosen } : {}));
const line = (d, text) => note('day.' + d + '.line', text);
const naming = (d, slot, value, placeholder, suggest) => sect('day.' + d + '.naming', 'Name this day', [
  row('day.' + d + '.name.' + slot, 'text', '', { spoken: 'Name this day', value, placeholder, max: 24 }),
].concat(suggest ? [act('day.' + d + '.autoname.' + slot, 'Use “' + suggest + '”', { tone: 'accent' })] : []));
const main = (id, rows) => sect(id + '.main', '', rows);
const PICKS = ['60', '90', '120', '180', '240', '300'];
const restPage = (chosen) => [main('rest', [
  row('rest.pick', 'choice', '', Object.assign({ spoken: 'Default rest', style: 'list', choices: opts(['60', '1 min'], ['90', '1 min 30 s'], ['120', '2 min'], ['180', '3 min'], ['240', '4 min'], ['300', '5 min']) }, chosen ? { chosen } : {})),
  note('rest.note', 'Used when your programme does not specify a rest period. Adjust per set with −15s / +30s during a workout.')])];
const themePage = (chosen) => [main('theme', [row('theme.pick', 'choice', '', { spoken: 'Theme', style: 'pictures', choices: opts(['heavyweight', 'Heavyweight'], ['dark', 'Lime']), chosen })])];
const tabsPage = (on) => {
  const t = (id, title) => flip('tabs.' + id, title, on.indexOf(id) >= 0);
  return [main('tabs', [note('tabs.note', 'Pick up to 3. They sit between Workout and + on the Log tab. Other activities stay reachable in the + tab. Run and Body are not in it, so keep the ones you log.')]),
    sect('tabs.core', 'Core', [t('run', 'Run'), t('body', 'Body')]),
    sect('tabs.cardio', 'Cardio', [t('cycling', 'Cycling'), t('swimming', 'Swimming'), t('rowing', 'Rowing'), t('hiking', 'Hiking')]),
    sect('tabs.sports', 'Sports', [t('pickleball', 'Pickleball'), t('tennis', 'Tennis'), t('basketball', 'Basketball'), t('soccer', 'Soccer'), t('golf', 'Golf')]),
    sect('tabs.training', 'Training', [t('crossfit', 'CrossFit'), t('boxing', 'Boxing'), t('climbing', 'Climbing'), t('yoga', 'Yoga'), t('other', 'Other')])];
};
const storagePage = (b, near) => [main('storage', [info('storage.data', 'Training data', { value: b.data }), info('storage.chat', 'Chat', { value: b.chat }), info('storage.cache', 'Page cache', { value: b.cache }),
  note('storage.note', b.total + ' of about 5 MB on this phone.' + (near ? '\nNear the 5 MB limit — clear the Coach chat to free space' : ''))])];
const NAMEPAGE = (value) => [main('name', [row('name.first', 'text', '', { spoken: 'First name', value, placeholder: 'First name', max: 32 })])];
const nativePage = (on) => [main('native', [flip('native.switch', 'Native Settings', on), note('native.note', 'This screen, drawn by the iPhone. The web Settings shows whenever it is off.')])];
// The pages of the app's own machinery: the counters the shell keeps, and the check of the switches.
const check = (p, sub) => act(p + '.check', 'Check the switches now', { sub, tone: 'accent' });
// Each counter: how often in all at the right, 0 while it never happened; this launch's share, once there is one, leads the line under it.
const safety = (p, o) => {
  o = o || {};
  const one = (id, title, sub) => info(p + '.safety.' + id, title, { value: (o[id] || ['0'])[0], sub: (o[id] || [])[1] || sub });
  return sect(p + '.safety', 'Safety', [
    one('window', 'Left its window while open', 'Stays 0: native screens and tab changes never take the app out of its window'),
    one('any', 'Left its window in any state', 'Stays 0: not in the background either, nor for a link or a share'),
    one('hidden', 'Hidden while in use', 'Stays 0: the app keeps showing under native screens and tab changes'),
    one('strays', 'Tab changes outside the funnel', 'Stays 0: every tab change goes one way'),
    one('trips', 'Breaker trips', 'No hello in time, or calls failing in a row, pauses a native piece for that version'),
    one('marks', 'Crash markers', 'The app closing during a native screen or a tab change turns that piece off for that version')]);
};
const unread = (p) => sect(p + '.safety', 'Safety', [note(p + '.safety.wait', 'Reading the counters…')]);
const barNow = (title, sub) => sect('bar.now', '', [info('bar.state', title, sub ? { sub } : {})]);
const BARNOTE = note('bar.note', 'The iPhone’s own tab bar under Log, Progress, Coach and Settings. The app works the same either way: its own tab bar shows whenever the native one is off.');
const BARRETRY = act('bar.retry', 'Try the native tab bar again', { sub: 'Back from the next launch', tone: 'accent' });
const barMain = (rows, sub) => main('bar', rows.concat([BARNOTE, check('bar', sub || 'Not checked yet')]));
const BARPAGE = [barMain([flip('bar.switch', 'Native tab bar', true)]), safety('bar')];
const COACH_ON = flip('nativecoach.switch', 'Native Coach', true), COACH_OFF = flip('nativecoach.switch', 'Native Coach', false, { sub: 'Off on this iPhone · the app shows its web Coach' });
const coachNow = (title, sub) => sect('nativecoach.now', '', [info('nativecoach.state', title, sub ? { sub } : {})]);
const COACHNOTE = note('nativecoach.note', 'The Coach tab drawn by the iPhone: its home, the connect screen and the chat. The app keeps the conversation either way.');
const COACHRETRY = act('nativecoach.retry', 'Try the native Coach again', { sub: 'Back from the next launch', tone: 'accent' });
const typing = (value, sub) => info('nativecoach.typing', 'Typing replies', Object.assign({ value }, sub ? { sub } : {}));
const TYPES = [typing('On'), note('nativecoach.typing.note', 'Replies type out as the Coach writes them.')];
const NO_TYPES = [typing('Off'), note('nativecoach.typing.note', 'Typing replies need the native Coach.')];
const TYPERETRY = act('nativecoach.typing.retry', 'Try typing replies again', { sub: 'Back from the next launch', tone: 'accent' });
const coachPage = (now, first, types, sub, safe) => [].concat(now ? [now] : [], [main('nativecoach', first.concat([COACHNOTE]))],
  [sect('nativecoach.more', '', (types || []).concat(sub === null ? [] : [check('nativecoach', sub || 'Not checked yet')]))], [safe || safety('nativecoach')]);
const COACHPAGE = coachPage(null, [COACH_ON], TYPES);
const schedulePage = (values) => [main('schedule', DAYS.map((d, i) => nav('schedule.' + d[0], d[1], 'day.' + d[0], { value: values[i] }))
  .concat([note('schedule.note', 'Tap a day, then pick what it holds. Changes apply to every week without its own cadence.')]))];
function pagesAre(what, m, want) {
  Object.keys(want).forEach((id) => { const p = page(m, id); assert(p.title === want[id][0], what + ': the title of ' + id + ' is ' + p.title); compare(what + ' › ' + id, p.sections, want[id][1]); });
}

serial('everyday: every page behind the list', async () => {
  await withState('everyday', async (app) => {
    const m = await model(app), b = await stored(app);
    const types = opts('Push', 'Pull', 'Legs', ['Arms', 'Arms · empty'], 'Run', 'Rest', 'Cycling');
    pagesAre('everyday', m, {
      name: ['Your name', NAMEPAGE('Alex')],
      schedule: ['Weekly schedule', schedulePage(['Cycling', 'Run', 'Push', 'Pull', 'Rest', 'Cycling', 'Legs'])],
      'day.mon': ['Monday', [main('day.mon', [pick('mon', types, 'Cycling'), line('mon', 'Cycling')])]],
      'day.tue': ['Tuesday', [main('day.tue', [pick('tue', types, 'Run'), line('tue', 'Run day')])]],
      'day.wed': ['Wednesday', [main('day.wed', [pick('wed', types, 'Push'), line('wed', '~43 min · 5 exercises')]), naming('wed', 'push', '', 'Push', 'Shoulders + Chest')]],
      'day.thu': ['Thursday', [main('day.thu', [pick('thu', types, 'Pull'), line('thu', '~43 min · 5 exercises')]), naming('thu', 'pull', '', 'Pull', 'Back')]],
      'day.fri': ['Friday', [main('day.fri', [pick('fri', types, 'Rest'), line('fri', 'Rest — nothing scheduled')])]],
      'day.sat': ['Saturday', [main('day.sat', [pick('sat', types, 'Cycling'), line('sat', 'Cycling')])]],
      'day.sun': ['Sunday', [main('day.sun', [pick('sun', types, 'Legs'), line('sun', '~43 min · 5 exercises')]), naming('sun', 'legs', '', 'Legs')]],
      rest: ['Default rest', restPage('90')],
      theme: ['Theme', themePage('heavyweight')],
      tabs: ['Log tabs', tabsPage(['run', 'body'])],
      storage: ['Storage', storagePage(b)],
      nativecoach: ['Native Coach', COACHPAGE],
      bar: ['Native tab bar', BARPAGE],
      native: ['Native Settings', nativePage(true)],
    });
  });
});

const NOKEY = [row('coach.setkey', 'secret', 'API key', { placeholder: 'sk-ant-api03-...', button: 'Save Key', icon: 'key' }),
  note('coach.key.note', 'Stored only on this device. Get a key from your Anthropic account (console.anthropic.com → API Keys); Anthropic bills usage to you, typically a few cents per chat.')];
serial('empty: no programme, no key, no name, nothing backed up; with a kept programme, the restore row', async () => {
  const want = async (app, programme) => {
    const m = await model(app), b = await stored(app), v = await stamp(app);
    compare('empty', m.sections, [
      me('Set your name', 'No programme yet · tap to set name', '?'), sect('programme', 'Programme', programme),
      rest('1 min 30 s'), units('lb', 'km'), sect('workout', '', [TEXT_ON, tabs('Run, Body'), REMIND_OFF, REMIND_NOTE]),
      sect('coach', 'AI Coach', [PROFILE, ...NOKEY]),
      sect('data', 'Data', [EXPORT, HEALTH_OFF, backup({ sub: 'Daily to Files & iCloud Drive', value: 'Never', tone: 'orange' }), BACKUP_NOW, IMPORT, storage(b.total), DATA_NOTE]),
      sect('about', 'About', [theme('Heavyweight'), HOW, PRIVACY, build(v, 'Checking for new content…'), copy(IN_STEP), coach('On'), bar('On'), set('On'), errors('None recorded')]),
      FOOT,
    ]);
    assert(m.pages.map((p) => p.id).join(' ') === 'name rest theme tabs storage copy nativecoach bar health errors history native', 'no schedule and no day pages: ' + m.pages.map((p) => p.id).join(' '));
    pagesAre('empty', m, { name: ['Your name', NAMEPAGE('')], tabs: ['Log tabs', tabsPage(['run', 'body'])] });
  };
  await withState('empty', (app) => want(app, [routines('Not set'), NEW_NONE, LIBRARY]));
  await withState('empty-backup', (app) => want(app, [routines('Not set'), NEW_NONE, RESTORE, LIBRARY]));
});

serial('kg, miles and Lime: every off line, no tab pinned, a rest the list does not hold; the starter\'s own programme name', async () => {
  await withState('kg-miles-lime', async (app) => {
    const m = await model(app), b = await stored(app), v = await stamp(app);
    assert(m.room === 'dark' && m.paper === false && m.dynTypeOn === false && m.tokens.color.accent === '#d8ff63', 'Lime, text size off');
    compare('kg-miles-lime', m.sections, [
      me('Roberto', 'Week 6 of 12', 'R'), sect('programme', 'Programme', [schedule('6 days'), routines('Week 6 of 12'), NEW, LIBRARY]),
      rest('2 min 15 s'), units('kg', 'mi'), sect('workout', '', [TEXT_OFF, tabs('None'), REMIND_OFF, REMIND_NOTE]),
      sect('coach', 'AI Coach', [PROFILE, ...KEYED, HINT]),
      sect('data', 'Data', [EXPORT, HEALTH_OFF, backup({ sub: 'Backed up today · Files only' }), BACKUP_NOW, IMPORT, storage(b.total), DATA_NOTE]),
      sect('about', 'About', [theme('Lime'), HOW, PRIVACY, build(v, 'Up to date'), copy(IN_STEP), coach('On'), bar('On'), set('On'), errors('None recorded')]),
      FOOT,
    ]);
    pagesAre('kg-miles-lime', m, { name: ['Your name', NAMEPAGE('')], rest: ['Default rest', restPage(null)], theme: ['Theme', themePage('dark')], tabs: ['Log tabs', tabsPage([])] });
  });
  await withState('starter-name', async (app) => {
    const m = await model(app);
    compare('starter-name', m.sections.slice(0, 1), [me('Your starter block', 'Week 6 of 12 · tap to set name', 'Y')]);
  });
});

serial('undo and warnings: a restore to undo, an old backup, storage near full, errors, newer content; the undo copy past its week', async () => {
  await withState('undo-and-warnings', async (app) => {
    const m = await model(app), b = await stored(app), v = await stamp(app);
    assert(b.bytes > 4 * 1048576, 'the filler fills the storage: ' + b.total);
    compare('undo-and-warnings', m.sections, [
      me('Alex', 'Week 6 of 12', 'A'),
      sect('programme', 'Programme', [schedule('6 days'), routines('Week 6 of 12'), NEW, HISTORY, RESTORE, LIBRARY]),
      rest('1 min 30 s'), units('lb', 'km'), sect('workout', '', [TEXT_ON, tabs('Run, Body'), REMIND_ON, REMIND_NOTE]),
      sect('coach', 'AI Coach', [PROFILE, ...KEYED, usage('Your key so far: 42 turns · 310k tokens in (78% from cache) · 24k out · since ' + SAY(D(-22)) + '.'), HINT]),
      sect('data', 'Data', [EXPORT, HEALTH_ON, backup({ sub: 'Daily to Files & iCloud Drive', value: 'Last · ' + SAY(D(-5)), tone: 'orange' }), BACKUP_NOW, IMPORT, undo(SAY(D(-1))),
        storage(b.total, { sub: 'Near the 5 MB limit — clear the Coach chat to free space', tone: 'orange' }), DATA_NOTE]),
      sect('about', 'About', [theme('Heavyweight'), HOW, PRIVACY, build(v, 'Fetching latest content…'), copy(IN_STEP), coach('On'), bar('On'), set('On'), errors('3 recorded')]),
      FOOT,
    ]);
    pagesAre('undo-and-warnings', m, { storage: ['Storage', storagePage(b, true)] });
  });
  await withState('undo-expired', async (app) => {
    assert(await ev(app, () => _setRow(_settingsModel(1), 'data.undorestore')) === null, 'an undo copy eight days old: no row');
  });
});

serial('schedule: seven kinds of day, names, an empty day, an unknown word; one training day', async () => {
  await withState('schedule', async (app) => {
    const m = await model(app), b = await stored(app), v = await stamp(app);
    compare('schedule', m.sections, [
      me('Mary', 'Week 6 of 12', 'M'), sect('programme', 'Programme', [schedule('6 days'), routines('Week 6 of 12'), NEW, LIBRARY]),
      rest('1 min 30 s'), units('lb', 'km'), sect('workout', '', [TEXT_ON, tabs('Bike, Run, Body'), REMIND_OFF, REMIND_NOTE]),
      sect('coach', 'AI Coach', [PROFILE, ...KEYED, usage('Your key so far: 1 turn · 800 tokens in (25% from cache) · 812 out · since ' + SAY(D(-3)) + '.'), HINT]),
      sect('data', 'Data', [EXPORT, HEALTH_OFF, backup({ sub: 'Daily to Files & iCloud Drive', value: 'Last · ' + SAY(D(-2)) }), BACKUP_NOW, IMPORT, storage(b.total), DATA_NOTE]),
      sect('about', 'About', [theme('Heavyweight'), HOW, PRIVACY, build(v, 'Up to date'), copy(IN_STEP), coach('On'), bar('On'), set('On'), errors('None recorded')]),
      FOOT,
    ]);
    const types = opts(['Push', 'Chest + Back'], 'Pull', 'Legs', ['Legs2', 'Legs B'], ['Arms', 'Arms · empty'], 'Run', 'Rest', 'Cycling');
    pagesAre('schedule', m, {
      name: ['Your name', NAMEPAGE('Mary Ann')],
      schedule: ['Weekly schedule', schedulePage(['Chest + Back', 'Legs B', 'Arms', 'Cycling', 'Run', 'Rest', 'Zumba'])],
      'day.mon': ['Monday', [main('day.mon', [pick('mon', types, 'Push'), line('mon', '~43 min · 5 exercises')]), naming('mon', 'push', 'Chest + Back', 'Push', 'Shoulders + Chest')]],
      'day.tue': ['Tuesday', [main('day.tue', [pick('tue', types, 'Legs2'), line('tue', '~34 min · 4 exercises')]), naming('tue', 'legs2', '', 'Legs B')]],
      'day.wed': ['Wednesday', [main('day.wed', [pick('wed', types, 'Arms'), web('day.wed.build.arms', 'Build it', { sub: 'No exercises yet' })]), naming('wed', 'arms', '', 'Arms')]],
      'day.thu': ['Thursday', [main('day.thu', [pick('thu', types, 'Cycling'), line('thu', 'Cycling')])]],
      'day.fri': ['Friday', [main('day.fri', [pick('fri', types, 'Run'), line('fri', 'Run day')])]],
      'day.sat': ['Saturday', [main('day.sat', [pick('sat', types, 'Rest'), line('sat', 'Rest — nothing scheduled')])]],
      'day.sun': ['Sunday', [main('day.sun', [pick('sun', types, null), line('sun', 'Rest — nothing scheduled')])]],
      tabs: ['Log tabs', tabsPage(['cycling', 'run', 'body'])],
    });
  });
  await withState('one-day', async (app) => {
    const m = await model(app);
    compare('one-day', [sect('x', '', m.sections[1].rows.slice(0, 1))], [sect('x', '', [schedule('1 day')])]);
  });
});

const about = (m) => { const o = {}; m.sections.find((s) => s.id === 'about').rows.forEach((r) => { o[r.id] = [r.value || '', r.sub || '']; }); return o; };
serial('the native Coach switched off: Off and no line, the rest of About as it was', async () => {
  await withState('coach-off', async (app) => {
    const v = await stamp(app), m = await model(app);
    compare('coach-off', m.sections.filter((s) => s.id === 'about'), [sect('about', 'About', [theme('Heavyweight'), HOW, PRIVACY, build(v, 'Up to date'), copy(IN_STEP), coach('Off'), bar('On'), set('On'), errors('None recorded')])]);
  });
});

serial('about, faults: each line of App build, Native copy, Native Coach and Native tab bar', async () => {
  await withState('everyday', async (app) => {
    const bad = [];
    const check = (what, got, want) => { if (JSON.stringify(got) !== JSON.stringify(want)) bad.push(what + '\n      got  ' + JSON.stringify(got) + '\n      want ' + JSON.stringify(want)); };
    // A. App build
    const A = [
      ['a page staged for the next launch', { kt_ota_staged: '20991231-1' }, 'Latest content ready · applies on next launch'],
      ['a page kept the old way', { kt_cached_build: '20991231-1' }, 'Latest content ready · applies on next launch'],
      ['a page that could not start', { kt_ota_rejected: '20991231-1', kt_last_seen_build: '20991231-1' }, 'Latest content couldn’t start — this build stays until the next one'],
      ['a page that did not fit', { kt_last_seen_build: '20991231-1', kt_cached_err: 'quota' }, 'Latest content couldn’t be stored — free space (clear the Coach chat) and reopen'],
      ['a page on its way', { kt_last_seen_build: '20991231-1' }, 'Fetching latest content…'],
      ['none seen yet', { kt_last_seen_build: null }, 'Checking for new content…'],
    ];
    for (const [what, keys, want] of A) {
      const got = await ev(app, (keys) => {
        const was = {}; Object.keys(keys).forEach((k) => { was[k] = localStorage.getItem(k); if (keys[k] == null) localStorage.removeItem(k); else localStorage.setItem(k, keys[k]); });
        const r = _setRow(_settingsModel(1), 'about.build').sub;
        Object.keys(was).forEach((k) => { if (was[k] == null) localStorage.removeItem(k); else localStorage.setItem(k, was[k]); });
        return r;
      }, keys);
      check('build: ' + what, got, want);
    }
    // B. Native copy
    const st = (f) => { const x = S.inStep(Date.now()); f(x, x.store); return x; };
    const lag = (keys) => [{ why: 'lag', ids: [1], items: keys.map((key) => ({ key })) }];
    const B = [
      [null, 'Checking the native copy…'],
      [st((x) => { x.store = null; x.storeClosedWhy = 'disk full'; }), 'Off this launch · disk full'],
      [st((x) => { x.store = null; }), 'Off this launch · not open'],
      [st((x, s) => { s.state = 'unreadable'; }), 'Off · the copy can’t be read (left as it is)'],
      [st((x, s) => { s.state = 'refused'; }), 'Off · a newer build looks after the copy'],
      [st((x, s) => { x.facade = 'off'; x.why = 'store: wiped'; s.wipeOffer = { keys: 31 }; }), 'This iPhone’s data was wiped · the copy kept 31 items'],
      [st((x, s) => { x.facade = 'off'; x.why = 'store: wiped'; s.wipeOffer = { keys: 1 }; }), 'This iPhone’s data was wiped · the copy kept 1 item'],
      [st((x) => { x.facade = 'off'; x.why = 'native copy switch'; }), 'Off · switched off on this iPhone'],
      [st((x) => { x.facade = 'off'; x.why = 'policy'; }), 'Off · paused for now by the app’s remote switch'],
      [st((x) => { x.facade = 'off'; x.why = 'crash marker'; }), 'Off · paused after the app closed during a save'],
      [st((x) => { x.facade = 'off'; x.why = 'never finished booting'; }), 'Off · the last start didn’t finish · back at the next start'],
      [st((x) => { x.facade = 'off'; x.why = 'no flag'; }), 'Off · couldn’t attach to this page'],
      [st((x) => { x.facade = 'off'; x.why = 'webkit unreadable'; }), 'Off · the app’s storage couldn’t be read at this start'],
      [st((x) => { x.facade = 'off'; x.why = ''; }), 'Off · off'],
      [st((x) => { x.facade = 'waiting'; }), 'Starting…'],
      [st((x, s) => { s.losses = lag(['kt_sessions']); }), 'Kept 1 change this iPhone lost · Put back'],
      [st((x, s) => { s.losses = lag(['kt_sessions', 'kt_weights']); }), 'Kept 2 changes this iPhone lost · Put back'],
      [st((x, s) => { s.losses = [{ why: 'wiped', ids: [1], items: [{ key: 'kt_sessions' }] }]; }), 'In step · the copy kept what a wipe took · Put back'],
      [st((x, s) => { s.inStep = false; s.lastHello.rule = 4; s.lastHello.adopted = { 'older build': ['kt_sessions'] }; }), 'In step · caught up with changes made without it · 24 items · 176 KB'],
      [st((x, s) => { s.inStep = false; s.lastHello.rule = 7; s.lastHello.adopted = { unexplained: ['kt_bw'] }; }), 'In step · 1 unexplained difference · 24 items · 176 KB'],
      [st((x, s) => { s.inStep = false; s.lastHello.rule = 7; s.lastHello.adopted = { unexplained: ['kt_bw', 'kt_runs'] }; }), 'In step · 2 unexplained differences · 24 items · 176 KB'],
      [st((x, s) => { s.keys = 1; }), 'In step · 1 item · 176 KB'],
    ];
    for (const [status, want] of B) check('copy: ' + want, await ev(app, (status) => { const was = _fpStore.st; _fpStore.st = status; const r = _setRow(_settingsModel(1), 'about.copy').sub; _fpStore.st = was; return r; }, status), want);
    // D. Native tab bar: the reason first, whatever stands
    const tabsOff = (t, more) => Object.assign({ v: 1, root: 'tabs', switches: { tabs: true }, screens: { tabs: Object.assign({ on: false, live: false, off: null, trip: null, at: null }, t) } }, more);
    const T = [
      [tabsOff({ off: 'os' }), ['Off', 'Off: needs iOS 26 or later']],
      [tabsOff({}, { switches: { tabs: false } }), ['Off', '']],
      [tabsOff({ off: 'device' }), ['Off', '']],
      [tabsOff({ off: 'policy' }), ['Off', 'Off by the policy file']],
      [tabsOff({ off: 'crash' }), ['Off', 'Off: the app closed during a tab change']],
      [tabsOff({ off: 'breaker', trip: 'no-hello' }), ['Paused', 'Paused: no hello']],
      [tabsOff({ off: 'breaker', trip: 'failures' }), ['Paused', 'Paused: calls kept failing']],
      [tabsOff({ off: 'page' }), ['Off', 'Off: this version of the page doesn’t use it']],
      [tabsOff({ on: true }, { fellBack: { why: 'device' } }), ['Off', 'Back from the next launch']],
    ];
    for (const [status, want] of T) check('bar: ' + JSON.stringify(status), await ev(app, (status) => { const was = _fpChat.st; _fpChat.st = status; const r = _setRow(_settingsModel(1), 'about.bar'); _fpChat.st = was; return [r.value, r.sub || '']; }, status), want);
    const early = await ev(app, () => {   // before hello, and before any status
      const h = _fp.hello, st = _fpChat.st, out = [];
      const read = () => ['about.coach', 'about.bar'].forEach((id) => { const r = _setRow(_settingsModel(1), id); out.push([r.value, r.sub || '']); });
      _fp.hello = null; _fpChat.st = { v: 1, root: 'tabs', screens: { coach: { on: true }, coachHome: { on: true }, tabs: { on: true } } }; read();
      _fpChat.st = null; read();
      _fpChat.st = { v: 1, root: 'tabs', screens: {} }; read();
      _fp.hello = h; _fpChat.st = st; return out;
    });
    check('before hello, no status, nothing known', early, [['Off', 'Starting…'], ['Off', 'Starting…'], ['Off', 'Checking the native Coach…'], ['Off', 'Checking the tab bar…'],
      ['Off', 'Not available now · the app shows its web Coach'], ['Off', 'Not available now · the app shows its own tab bar']]);
    assert(!bad.length, bad.length + ' line(s):\n    ' + bad.join('\n    '));
  });
  // C. Native Coach: under a shell that offers the bar alone, as it does while a piece is off
  const flag = { v: 1, min: 1, shell: '63', binary: ['coach', 'coachHome', 'tabs', 'settings'], screens: ['tabs'], features: ['stream'], tabs: { bar: { h: 83, safe: 34 }, selected: 'log' } };
  await withState('everyday', async (app) => {
    const bad = [];
    const one = (piece, x) => ({ v: 1, root: 'tabs', switches: { tabs: true }, screens: Object.assign({ coach: { on: true, off: null }, coachHome: { on: true, off: null }, tabs: { on: true, live: true } }, { [piece]: Object.assign({ on: false, trip: null, at: null }, x) }) });
    const C = [];
    ['coachHome', 'coach'].forEach((p) => C.push(
      [one(p, { off: 'crash' }), {}, 'Off', 'Off: the app closed with it open'],
      [one(p, { off: 'breaker', trip: 'no-hello' }), {}, 'Paused', 'Paused: no hello'],
      [one(p, { off: 'breaker', trip: 'failures' }), {}, 'Paused', 'Paused: calls kept failing'],
      [one(p, { off: 'policy' }), {}, 'Off', 'Off by the policy file'],
      [one(p, { off: 'page' }), {}, 'Off', 'Off: this version of the page doesn’t use it'],
      [one(p, { on: true }), { [p]: 'present' }, 'Paused', 'Paused: it couldn’t open · back from the next launch'],
      [one(p, { on: true }), { [p]: 'model' }, 'Paused', 'Paused: it couldn’t be drawn · back from the next launch'],
      [one(p, { on: true }), { [p]: 'tabs' }, 'Off', 'Off this launch: the tab bar went away · back from the next launch']));
    C.push([one('coach', { on: true }), {}, 'Off', 'Back from the next launch']);
    for (const [status, off, value, sub] of C) {
      const got = await ev(app, (a) => { const st = _fpChat.st, o = _fp.off; _fpChat.st = a.status; _fp.off = a.off; const r = _setRow(_settingsModel(1), 'about.coach'); _fpChat.st = st; _fp.off = o; return [r.value, r.sub || '']; }, { status, off });
      if (got[0] !== value || got[1] !== sub) bad.push(JSON.stringify([status.screens, off]) + '\n      got  ' + JSON.stringify(got) + '\n      want ' + JSON.stringify([value, sub]));
    }
    assert(!bad.length, bad.length + ' line(s) of Native Coach:\n    ' + bad.join('\n    '));
  }, { shell: flag });
});

serial('Native tab bar, its page: how the bar stands and why, the switch, Try again, the last check, the counters', async () => {
  await withState('everyday', async (app) => {
    const at = noonOf(D(-2)), WHEN = SHORT(D(-2)) + ', 12:00 PM', SW = flip('bar.switch', 'Native tab bar', true), OFF = flip('bar.switch', 'Native tab bar', false, { sub: 'Off on this iPhone · on again from the next launch' });
    const n = (launch, total, last) => ({ launch, total, last: last || null });
    const st = (t, o) => Object.assign({ v: 1, root: 'tabs', switches: { tabs: true }, screens: { tabs: Object.assign({ on: false, live: false, off: null, trip: null, at: null, canReset: false }, t) }, verdicts: [], counters: {} }, o);
    const LAUNCH = 'The iPhone’s own tab bar is on again from the next time the app starts.';
    const C = [
      ['needs iOS 26', st({ off: 'os', canReset: true }), [barNow('Off: needs iOS 26 or later', 'The iPhone’s own tab bar needs iOS 26 or later, so on this iPhone the app shows its own tab bar.'), barMain([]), safety('bar')]],
      ['off on this iPhone', st({ off: 'device' }, { switches: { tabs: false } }), [barMain([OFF]), safety('bar')]],
      ['the policy file', st({ off: 'policy' }), [barNow('Off by the policy file', 'The app’s remote switch has the native tab bar off for now. It comes back from the next launch after the switch does.'), barMain([SW]), safety('bar')]],
      ['a crash', st({ off: 'crash', at, canReset: true }, { verdicts: [{}], counters: { markers: n(1, 2, at), trips: n(0, 1) } }),
        [barNow('Off: the app closed during a tab change', 'The app closed while the tab bar was changing tabs (found ' + WHEN + '), so this version of the app shows its own tab bar. Nothing was lost.'), barMain([SW, BARRETRY]),
          safety('bar', { marks: ['2 in all', '1 this launch · 1 verdict held · Last: ' + WHEN], trips: ['1 in all'] })]],
      ['no hello', st({ off: 'breaker', trip: 'no-hello', at, canReset: true }, { verdicts: [{}, {}], counters: { trips: n(1, 3, at), leftWindow: n(1, 1), leftAny: n(2, 4), hidden: n(0, 5), strays: n(3, 3) } }),
        [barNow('Paused: no hello', 'The page didn’t check in with the tab bar in time (' + WHEN + '), so this version shows the app’s own tab bar.'), barMain([SW, BARRETRY]),
          safety('bar', { window: ['1 in all', '1 this launch · Stays 0: native screens and tab changes never take the app out of its window'],
            any: ['4 in all', '2 this launch · Stays 0: not in the background either, nor for a link or a share'], hidden: ['5 in all'],
            strays: ['3 in all', '3 this launch · Stays 0: every tab change goes one way'], trips: ['3 in all', '1 this launch · Last: ' + WHEN],
            marks: ['0', '2 verdicts held · The app closing during a native screen or a tab change turns that piece off for that version'] })]],
      ['calls failing', st({ off: 'breaker', trip: 'failures' }), [barNow('Paused: calls kept failing', 'Calls between the page and the tab bar failed several times in a row, so this version shows the app’s own tab bar.'), barMain([SW]), safety('bar')]],
      ['the page', st({ off: 'page', canReset: true }), [barNow('Off: this version of the page doesn’t use it', 'The page the app is running doesn’t use the iPhone’s tab bar, so the app shows its own. A newer page brings it back.'), barMain([SW, BARRETRY]), safety('bar')]],
      ['back at the next launch', st({ on: true }, { fellBack: { why: 'device' } }), [barNow('Back from the next launch', LAUNCH), barMain([SW]), safety('bar')]],
      ['no status', null, [barMain([SW], 'Reading the switches…'), unread('bar')]],   // the bar itself is up: the page knows
      ['checked just now', st({ on: true, live: true }, { policy: { at: Date.now() - 1000, result: 'unchanged' } }), [barMain([SW], 'Checked just now'), safety('bar')]],
      ['checked, changed', st({ on: true, live: true }, { policy: { at: Date.now() - 1000, result: 'applied' } }), [barMain([SW], 'Checked just now · the switches changed'), safety('bar')]],
      ['checked, no net', st({ on: true, live: true }, { policy: { at: at, result: 'fetch failed: x' } }), [barMain([SW], 'Checked ' + WHEN + ' · couldn’t reach the file'), safety('bar')]],
      ['checked, bad file', st({ on: true, live: true }, { policy: { at: Date.now() - 1000, result: 'bad file' } }), [barMain([SW], 'Checked just now · the file couldn’t be read'), safety('bar')]],
      ['checked, none', st({ on: true, live: true }, { policy: { at: Date.now() - 1000, result: 'no file (404)' } }), [barMain([SW], 'Checked just now · no file found'), safety('bar')]],
      ['odd', { v: 1, screens: 'x', counters: 7, verdicts: 'x', switches: [], policy: 'x' }, [barMain([SW]), safety('bar')]],
    ];
    const bad = [];
    for (const [what, status, want] of C) {
      const got = await under(app, status, 'bar');
      try { compare('bar, ' + what, got, want); } catch (e) { bad.push(e.message); }
    }
    assert(!bad.length, bad.join('\n  '));
  });
});

serial('Native tab bar, its acts: the switch both ways, Try again, the check; busy until the shell has answered, free when it never does', async () => {
  await withState('everyday', async (app) => {
    await ev(app, () => {
      window.__calls = []; const P = Capacitor.Plugins.TrovoShell, S = { v: 1, root: 'tabs', switches: { tabs: true }, screens: { tabs: { on: true, live: true, off: null, canReset: true } }, counters: {}, policy: { at: 0 } };
      ['setSwitch', 'reset', 'status'].forEach((f) => { P[f] = (a) => { __calls.push([f, a || null]); return new Promise((r, x) => { window.__answer = (o) => r(Object.assign({}, S, o)); window.__refuse = () => x(new Error('no luck')); }); }; });
      _fpChat.st = S; _fpChat.at = Date.now();
    });
    const at = (id) => ev(app, (id) => { const r = _setRow(_settingsModel(1), id); return r && [r.busy === true, r.on, r.sub]; }, id);
    const calls = () => ev(app, () => __calls.splice(0));
    const go = async (id, value, call, says, then) => {
      assert((await act1(app, id, value)).ok, id + ' taken'); assert((await act1(app, id, value)).error === 'busy', id + ' twice'); await beat(app);
      const c = await calls(); assert(same(c, [call]), id + ' asks the shell ' + show(c));
      const r = await at(id); assert(r[0] === true && (value ? r[1] === (value === 'on') : true), id + ' while it waits: ' + show(r));
      await ev(app, then || (() => { __answer({}); })); await idle(app); await beat(app, 20);
      const s = await said(app); assert(same(s, says), id + ' says ' + show(s));
    };
    await go('bar.switch', 'off', ['setSwitch', { screen: 'tabs', on: false }], [['Native tab bar off', '']], () => { __answer({ switches: { tabs: false } }); });
    assert(same(await at('bar.switch'), [false, false, 'Off on this iPhone · on again from the next launch']), 'off: ' + show(await at('bar.switch')));
    await go('bar.switch', 'on', ['setSwitch', { screen: 'tabs', on: true }], [['Native tab bar on from the next launch', '']]);
    await go('bar.switch', 'off', ['setSwitch', { screen: 'tabs', on: false }], [['Couldn’t change it — no luck', 'err']], () => { __refuse(); });
    assert((await at('bar.switch'))[1] === true, 'refused: it stands as it was');
    await go('bar.retry', undefined, ['reset', { screen: 'tabs' }], [['The native tab bar is back from the next launch', '']]);
    await go('bar.retry', undefined, ['reset', { screen: 'tabs' }], [['Couldn’t turn it back on — no luck', 'err']], () => { __refuse(); });
    await go('bar.check', undefined, ['status', { refresh: true }], [], () => { __answer({ policy: { at: Date.now(), result: 'applied' } }); });
    assert((await at('bar.check'))[2] === 'Checked just now · the switches changed', 'checked: ' + show(await at('bar.check')));
    // no status yet: the switch reads it first, and turns what the owner asked for
    await ev(app, () => { _fpChat.st = null; }); await act1(app, 'bar.switch', 'off'); await beat(app);
    assert(same(await calls(), [['status', null]]), 'the status first'); await ev(app, () => { __answer({}); }); await beat(app);
    assert(same(await calls(), [['setSwitch', { screen: 'tabs', on: false }]]) && (await at('bar.switch'))[0], 'then the switch, busy all the while');
    await ev(app, () => { __answer({ switches: { tabs: false } }); }); await idle(app); await said(app);
    // an answer that never comes
    await ev(app, () => { window._SET_LONGEST = 80; }); await act1(app, 'bar.retry'); await idle(app);
    assert((await act1(app, 'bar.retry')).ok, 'free again'); await idle(app);
  });
});

serial('Native Coach, its page: how it stands and why, the switch, Try again, typing replies and each reason they are off, the counters', async () => {
  const at = noonOf(D(-2)), WHEN = SHORT(D(-2)) + ', 12:00 PM';
  const pieces = (x, o) => Object.assign({ v: 1, root: 'tabs', switches: { tabs: true }, verdicts: [], counters: {}, features: [{ name: 'stream', on: true, canReset: false }],
    screens: Object.assign({ coach: { on: true, live: true }, coachHome: { on: true, live: true }, tabs: { on: true, live: true } }, x) }, o);
  const types = (f) => pieces({}, { features: [Object.assign({ name: 'stream', on: false, canReset: false }, f)] });
  await withState('everyday', async (app) => {
    const bad = [], C = [
      ['no status', null, coachPage(null, [COACH_ON], null, 'Reading the switches…', unread('nativecoach'))],
      ['on', pieces({}), COACHPAGE],
      ['a status that names no stream', pieces({}, { features: undefined }), coachPage(null, [COACH_ON], [])],
      ['iOS 17', types({ why: 'os', canReset: true }), coachPage(null, [COACH_ON], [typing('Off', 'Off: needs iOS 18 or later')])],
      ['typing by the policy file', types({ why: 'policy' }), coachPage(null, [COACH_ON], [typing('Off', 'Off by the policy file')])],
      ['typing after a crash', types({ why: 'crashes', canReset: true }), coachPage(null, [COACH_ON], [typing('Off', 'Off: the app closed while a reply was typing out'), TYPERETRY])],
      ['typing not there', types({ why: 'unavailable' }), coachPage(null, [COACH_ON], [typing('Off')])],
      ['odd', { v: 1, screens: 'x', counters: 7, features: 'x', policy: 3 }, coachPage(null, [COACH_ON], [])],
    ];
    for (const [what, status, want] of C) { const got = await under(app, status, 'nativecoach'); try { compare('coach, ' + what, got, want); } catch (e) { bad.push(e.message); } }
    const latched = await ev(app, () => { _fpStream.latch = 'bad'; const r = _settingsModel(1).pages.find((p) => p.id === 'nativecoach').sections[1].rows; _fpStream.latch = null; return r; });
    if (!same(latched.slice(0, 1), [typing('Off', 'Off for now: replies come in one piece')])) bad.push('latched: ' + show(latched));
    assert(!bad.length, bad.join('\n  '));
  });
  // off: a shell that offers the bar alone
  const flag = { v: 1, min: 1, shell: '65', binary: ['coach', 'coachHome', 'settings', 'tabs'], screens: ['settings', 'tabs'], features: ['stream'], settings: { kinds: ['action', 'choice', 'info', 'log', 'nav', 'note', 'secret', 'text', 'toggle', 'web'] }, tabs: { bar: { h: 83, safe: 34 }, selected: 'log' } };
  await withState('everyday', async (app) => {
    const bad = [], C = [
      ['a crash', pieces({ coachHome: { on: false, off: 'crash', at, canReset: true } }, { verdicts: [{}], counters: { markers: { launch: 1, total: 1, last: at } } }),
        coachPage(coachNow('Off: the app closed with it open', 'The app closed while the native Coach was open (found ' + WHEN + '), so this version of the app shows its web Coach. Nothing was lost.'), [COACH_ON, COACHRETRY], NO_TYPES, '',
          safety('nativecoach', { marks: ['1 in all', '1 this launch · 1 verdict held · Last: ' + WHEN] }))],
      ['no hello', pieces({ coach: { on: false, off: 'breaker', trip: 'no-hello', canReset: true } }), coachPage(coachNow('Paused: no hello', 'The page didn’t check in with the native Coach in time, so this version shows the web Coach.'), [COACH_ON, COACHRETRY], NO_TYPES)],
      ['the policy file', pieces({ coachHome: { on: false, off: 'policy' } }), coachPage(coachNow('Off by the policy file', 'The app’s remote switch has the native Coach off for now. It comes back by itself when the switch does.'), [COACH_ON], NO_TYPES)],
      ['back at the next launch', pieces({}, {}), coachPage(coachNow('Back from the next launch', 'The native Coach is on again from the next time the app starts.'), [COACH_ON], NO_TYPES)],
    ];
    for (const [what, status, want] of C) { const got = await under(app, status, 'nativecoach'); try { compare('coach, ' + what, got, want); } catch (e) { bad.push(e.message); } }
    assert(!bad.length, bad.join('\n  '));
  }, { shell: flag });
  await withState('coach-off', async (app) => { pagesAre('coach-off', await model(app), { nativecoach: ['Native Coach', coachPage(null, [COACH_OFF], NO_TYPES)] }); });
  await withState('everyday', async (app) => {   // a shell without the bar's own switch: no check, as the sheet
    const r = await ev(app, () => { delete Capacitor.Plugins.TrovoShell.setSwitch; return _settingsModel(1).pages.filter((p) => p.id === 'nativecoach' || p.id === 'bar'); });
    assert(r.length === 1, 'no page for the bar'); compare('no setSwitch', JSON.parse(JSON.stringify(r[0].sections)), coachPage(null, [COACH_ON], TYPES, null));
  });
});

serial('Native Coach, its acts: Try again resets both pieces, typing replies one, each busy until the shell has answered', async () => {
  await withState('everyday', async (app) => {
    await ev(app, () => {
      window.__calls = []; const P = Capacitor.Plugins.TrovoShell, S = { v: 1, root: 'tabs', switches: { tabs: true }, screens: { tabs: { on: true, live: true }, coach: { canReset: true }, coachHome: { canReset: true } }, counters: {}, features: [{ name: 'stream', on: false, why: 'crashes', canReset: true }] };
      P.reset = (a) => { __calls.push(a.screen); return new Promise((r, x) => { window.__answer = () => r(Object.assign({}, S)); window.__refuse = () => x(new Error('no luck')); }); };
      _fpChat.st = S; _fpChat.at = Date.now();
    });
    const busy = (id) => ev(app, (id) => _setRow(_settingsModel(1), id).busy === true, id), calls = () => ev(app, () => __calls.splice(0).join());
    const answer = async (f) => { await ev(app, (f) => window[f](), f); await beat(app, 20); };
    assert((await act1(app, 'nativecoach.retry')).ok && (await act1(app, 'nativecoach.retry')).error === 'busy', 'taken once'); await beat(app);
    assert(await calls() === 'coachHome' && await busy('nativecoach.retry'), 'its home first'); await answer('__answer');
    assert(await calls() === 'coach' && await busy('nativecoach.retry') && !(await said(app)).length, 'then the chat, still busy'); await answer('__answer'); await idle(app);
    assert(same(await said(app), [['The native Coach is back from the next launch', '']]), 'said');
    await act1(app, 'nativecoach.typing.retry'); await beat(app); assert(await calls() === 'stream' && await busy('nativecoach.typing.retry'), 'typing replies'); await answer('__answer'); await idle(app);
    assert(same(await said(app), [['Typing replies are back from the next launch', '']]), 'said');
    await act1(app, 'nativecoach.typing.retry'); await beat(app); await answer('__refuse'); await idle(app);
    assert(same(await said(app), [['Couldn’t turn it back on — no luck', 'err']]), 'refused');
  });
});

// The native copy's page while the copy's status is st and the kept values rows (null: not read yet), open or not; bare: no
// facade in this document, so nothing of its own to count.
const copyAs = (app, st, rows, open, bare) => ev(app, (a) => {
  const was = [_fpStore.st, _fpStore.rows, _setPath, window.__ktStoreState]; if (a.bare) window.__ktStoreState = null; _fpStore.st = a.st; _fpStore.rows = a.rows; _setPath = a.open ? ['copy'] : [];
  try { return JSON.parse(_nativeJSON(_settingsModel(1))).pages.find((p) => p.id === 'copy').sections; } finally { _fpStore.st = was[0]; _fpStore.rows = was[1]; _setPath = was[2]; window.__ktStoreState = was[3]; }
}, { st, rows: rows === undefined ? null : rows, open: open !== false, bare });
const COPYNOTE = note('copy.note', 'A native copy of your data, kept on this iPhone beside the app’s own storage. It follows every save, is sent nowhere and never changes your data by itself.');
const COPYEXPORT = act('copy.export', 'Export a copy', { sub: 'Every item as one file, to save or send · never your API key', tone: 'accent' });
const COPYRETRY = act('copy.retry', 'Try the copy again', { sub: 'Paused after the app closed during a save · back from the next launch', tone: 'accent' });
const quit = (sub) => act('copy.testquit', 'Test: quit after next save', { sub, tone: 'accent' });
const QUIT = 'TestFlight only · the app quits right after your next saved change; open it again and come back here';
const backs = (id, title, sub) => act(id, title, { sub, value: 'Put back', tone: 'accent' });
const says = (text) => note('copy.back.line', text);
const WAITS = says('Reading what the copy kept…'), NOTHING = says('Nothing to put back: the copy has given nothing up in the last 30 days.');
const copyPage = (title, sub, o) => {
  o = o || {};
  const f = Object.assign({ older: '0 times', lost: '0 times · 0 items', unexplained: '0', fall: '0 this start', falls: 'full 0, busy 0, error 0', save: 'save —', times: 'longest — · facade start 2 ms · start check —', trips: '0', tripsSub: 'A start that never finished turns the copy off once', marks: '0' }, o.f);
  return [sect('copy.now', '', [info('copy.state', title, sub ? { sub } : {}), COPYNOTE]),
    main('copy', [o.off ? flip('copy.switch', 'Native copy', false, { sub: 'Off from the next start · the app runs on its own storage alone' }) : flip('copy.switch', 'Native copy', true, { sub: 'Follows every save · changes nothing by itself' })]
      .concat(o.retry ? [COPYRETRY] : [], [COPYEXPORT], o.quit || [])),
    sect('copy.back', 'Put back', o.back || [NOTHING]),
    sect('copy.found', 'Found at starts', [info('copy.found.older', 'Changes made without the copy', { value: f.older, sub: 'An older build, or a start with the copy off: taken over, deletions included' }),
      info('copy.found.lost', 'Changes this iPhone lost', { value: f.lost, sub: 'Would repair: the copy kept them for Put back' }), info('copy.found.unexplained', 'Unexplained differences', { value: f.unexplained })]),
    sect('copy.saves', 'Saves', [info('copy.saves.fallbacks', 'Fallbacks', { value: f.fall, sub: 'Saves the copy missed, taken at the next start · native answers: ' + f.falls }),
      info('copy.saves.timings', 'Timings', { value: f.save, sub: 'Average save to the copy · ' + f.times })]),
    sect('copy.safety', 'Safety', [info('copy.safety.trips', 'Breaker trips', { value: f.trips, sub: f.tripsSub }), info('copy.safety.marks', 'Crash markers', { value: f.marks, sub: 'The app closing during a save pauses the copy for that build' })])];
};
serial('Native copy, its page: how it stands, the switch, Try again, Export, the test quit, all it kept with what each row can do, the figures', async () => {
  const at = noonOf(D(-2)), WHEN = SHORT(D(-2)) + ', 12:00 PM', LAST = 'Last start ' + WHEN + ': in step';
  const st = (f) => { const x = S.inStep(at); if (f) f(x, x.store); return JSON.parse(JSON.stringify(x)); };
  const KEPT = [{ id: 7, key: 'kt_sessions', why: 'lag', units: 90000, at }, { id: 6, key: 'kt_theme', why: 'unexplained', units: null, at }, { id: 5, key: 'kt_runs', why: 'older build', units: null, at },
    { id: 5, key: 'kt_bw', why: 'lag', units: 3, at }, null, { id: 4, key: 'kt_last_open', why: 'lag', units: 13, at }, { id: 3, key: 'kt_new', why: 'putback', units: 13, at: 0 }];
  const keptRows = (can) => [can ? backs('copy.put.7', 'Workouts', 'This iPhone lost it, the copy kept it · 176 KB · ' + WHEN) : info('copy.put.7', 'Workouts', { sub: 'This iPhone lost it, the copy kept it · 176 KB · ' + WHEN }),
    can ? act('copy.put.6', 'Look', { sub: 'Changed without an explanation · had no value · ' + WHEN, value: 'Remove', tone: 'red' }) : info('copy.put.6', 'Look', { sub: 'Changed without an explanation · had no value · ' + WHEN }),
    info('copy.put.5', 'Runs', { sub: 'Changed without the copy · had no value · ' + WHEN }),
    can ? backs('copy.put.3', 'kt_new', 'Replaced by a Put back · under 1 KB') : info('copy.put.3', 'kt_new', { sub: 'Replaced by a Put back · under 1 KB' }),
    note('copy.back.left', 'Not listed: 2 values of the app’s own bookkeeping (visits, logs, caches), which never need putting back.')];
  await withState('everyday', async (app) => {
    const loss = (x) => Object.assign({ why: 'lag', ids: [7, 8], boot: 3, at, items: [{ key: 'kt_sessions' }, { key: 'kt_weights' }, { key: 'kt_odd' }] }, x);
    const C = [
      ['no status', null, null, true, [sect('copy.now', '', [info('copy.state', 'Checking the native copy…'), COPYNOTE])]],
      ['closed', st(), KEPT, false, copyPage(IN_STEP, LAST, { back: [WAITS] })],
      ['open, not read', st(), null, true, copyPage(IN_STEP, LAST, { back: [WAITS] })],
      ['nothing kept', st(), [], true, copyPage(IN_STEP, LAST)],
      ['only bookkeeping', st(), [{ id: 4, key: 'kt_last_open', units: 3, at }], true, copyPage(IN_STEP, LAST, { back: [says('Nothing to put back: the copy gave up only the app’s own bookkeeping (visits, logs, caches) in the last 30 days.')] })],
      ['a list', st(), KEPT, true, copyPage(IN_STEP, LAST, { back: keptRows(true) })],
      ['a list, switched off', st((x) => { x.deviceSwitchOn = false; }), KEPT, true, copyPage(IN_STEP, LAST, { back: keptRows(false), off: true })],
      ['fifty kept', st(), Array.from({ length: 50 }, (_, i) => ({ id: i + 1, key: 'kt_theme', why: 'lag', units: 3, at: 0 })), true,
        copyPage(IN_STEP, LAST, { back: Array.from({ length: 40 }, (_, i) => backs('copy.put.' + (i + 1), 'Look', 'This iPhone lost it, the copy kept it · under 1 KB')) })],
      ['a start\'s loss, a wipe\'s', st((x, s) => { s.losses = [loss(), loss({ boot: 2, why: 'wiped', items: [{ key: 'kt_runs' }], at: 0 })]; s.putBackStaged = true; }), [], true,
        copyPage('Kept 3 changes this iPhone lost · Put back', LAST, { back: [note('copy.staged', 'A Put back is waiting for the next start.'), backs('copy.loss.3', 'Everything this start lost (3)', 'Workouts, Working weights, 1 other app setting · ' + WHEN),
          backs('copy.loss.2', 'Everything the wipe took (1)', 'Runs'), NOTHING] })],
      ['a wipe, off', st((x, s) => { x.facade = 'off'; x.why = 'store: wiped'; s.wipeOffer = { keys: 31, snap: 's', at }; s.losses = [loss({ why: 'wiped' })]; }), [], true,
        copyPage('This iPhone’s data was wiped · the copy kept 31 items', LAST, { back: [backs('copy.wipe', 'Everything the copy kept', 'This iPhone’s data was wiped ' + WHEN + ' · 31 items'), NOTHING] })],
      ['a crash, the test armed', st((x) => { x.facade = 'off'; x.why = 'crash marker'; x.crashVerdicts = ['a']; x.testKill = true; x.testQuitArmed = true; x.markerFoundAtLaunch = true; x.breakerTrips = 2; x.breakerLastTrip = at; x.skippingThisLaunch = true; }), [], true,
        copyPage('Off · paused after the app closed during a save', LAST, { retry: true, quit: [quit('Armed · the app quits right after your next saved change (for 10 minutes) · tap to cancel')], f: { trips: '2 · off this launch', tripsSub: 'Last: ' + WHEN, marks: '1 · found at this launch' } })],
      ['a test that ran, the figures', st((x, s) => { x.testKill = true; x.testQuit = { firedAt: at, key: 'kt_sessions', after: { rule: 6, wouldRepair: ['kt_sessions'] } }; x.counters = { prompts: 4, promptMs: 10, promptMaxMs: 12.4 }; x.document.helloMs = 31;
          s.counts = { counts: { olderBuild: 1, lag: 2, wouldRepairKeys: 1, unexplained: 4, full: 1, busy: 2, err: 3 } }; }), [], true,
        copyPage(IN_STEP, LAST, { quit: [quit(QUIT), note('copy.testquit.note', 'Last test ' + WHEN + ': quit after saving Workouts · on reopening, this iPhone had lost the save; the copy kept it (Put back below).')],
          f: { older: '1 time', lost: '2 times · 1 item', unexplained: '4', falls: 'full 1, busy 2, error 3', save: 'save 2.5 ms', times: 'longest 12 ms · facade start 2 ms · start check 31 ms' } })],
      ['not open this launch', st((x) => { x.store = null; }), [], true, copyPage('Off this launch · not open', '')],
      ['no facade in this document', st(), [], true, copyPage(IN_STEP, LAST, { f: { fall: '—', times: 'longest — · facade start — · start check —' } }), true],
      ['odd', { store: { losses: 'x', wipeOffer: 7, lastHello: 0 }, counters: 'x', document: 3, crashVerdicts: 0, facade: 'attached' }, [], true, copyPage('In step · 0 items · 0 KB', '')],
    ];
    await ev(app, () => { _fpStorePlug().testKill = () => Promise.resolve({}); });
    const bad = [];
    for (const [what, s, rows, open, want, bare] of C) { const got = await copyAs(app, s, rows, open, bare); try { compare('copy, ' + what, got, want); } catch (e) { bad.push(e.message); } }
    assert(!bad.length, bad.join('\n  '));
  }, {});
});

serial('Native copy, its acts: off asks, on does not; Try again, Export, the test quit armed and cancelled; Put back asks with what its preview found, one row at a time, and is busy from the press to the end', async () => {
  await withState('everyday', async (app) => {
    const st = S.inStep(Date.now()); Object.assign(st, { testKill: true, crashVerdicts: ['a'] });
    st.store.losses = [{ why: 'lag', ids: [7, 8], boot: 3, at: 0, items: [{ key: 'kt_sessions' }, { key: 'kt_weights' }] }]; st.store.wipeOffer = { keys: 31, snap: 's', at: 0 };
    await ev(app, (st) => {
      window.__store = st; window.__calls = []; const P = Capacitor.Plugins.TrovoStore, hold = (f) => (a) => { __calls.push([f].concat(a ? [a] : [])); return new Promise((r, x) => { window.__answer = r; window.__refuse = () => x(new Error('no luck')); }); };
      ['setSwitch', 'exportCopy', 'testKill', 'putBack'].forEach((f) => { P[f] = hold(f); });
      P.conflicts = () => Promise.resolve({ rows: [{ id: 7, key: 'kt_sessions', why: 'lag', units: 9, at: 0 }] });
      _setPage(['copy']);
    }, st);
    await beat(app, 100);
    const calls = () => ev(app, () => __calls.splice(0)), busy = () => ev(app, () => Object.keys(_setBusy).join());
    const answer = async (o, status) => { await ev(app, (a) => { if (a.status) Object.assign(__store, a.status); if (a.o === 'no') __refuse(); else __answer(a.o); }, { o, status }); await beat(app); };
    const start = async (id, value) => { const r = await act1(app, id, value); assert(r.ok, id + ': ' + show(r)); assert((await act1(app, id, value)).error === 'busy', id + ' twice'); await beat(app); assert(await busy() === id, id + ' is at work, not ' + await busy()); };
    const over = async (what) => { await beat(app, 20); assert(await busy() === '', what + ' over, still busy: ' + await busy()); return said(app); };
    // off: a question, no first
    await start('copy.switch', 'off');
    const Q = { title: 'Turn the native copy off?', body: 'From the next start the app runs on its own storage alone, as it did before. Nothing is deleted; turn it back on any time.', button: 'Turn off', danger: true };
    assert(same(await question(app), Q), 'off asks ' + show(await question(app)));
    await reply(app, false); await beat(app, 250); assert(await busy() === '' && !(await calls()).length, 'no');
    await start('copy.switch', 'off'); await reply(app, true); await beat(app, 250);
    assert(await busy() === 'copy.switch' && same(await calls(), [['setSwitch', { on: false }]]), 'yes: busy until the copy has answered');
    await answer({ on: false }, { deviceSwitchOn: false });
    let s = await over('off'); assert(same(s, [['Native copy off from the next start', '']]), 'said ' + show(s));
    assert(await ev(app, () => _setRow(_settingsModel(1), 'copy.switch').on) === false && await ev(app, () => _setRow(_settingsModel(1), 'copy.retry')) === null, 'off, and no Try again');
    await start('copy.switch', 'on'); assert(!(await question(app)) && await ev(app, () => _setRow(_settingsModel(1), 'copy.switch').on) === true, 'on asks nothing and shows what was asked for');
    await answer('no'); s = await over('on'); assert(same(s, [['Couldn’t change it — no luck', 'err']]) && await ev(app, () => _setRow(_settingsModel(1), 'copy.switch').on) === false, 'refused: back to off');
    await start('copy.switch', 'on'); await answer({ on: true }, { deviceSwitchOn: true }); s = await over('on'); assert(same(s, [['Native copy on from the next start', '']]), 'said ' + show(s));
    await calls();
    await start('copy.retry'); assert(same(await calls(), [['setSwitch', { on: true }]]), 'Try again'); await answer({}, { crashVerdicts: [] }); s = await over('retry'); assert(same(s, [['The native copy is back from the next launch', '']]), 'said ' + show(s));
    await start('copy.export'); assert(same(await calls(), [['exportCopy']]), 'Export'); await answer({ shared: true, keys: 24 }); s = await over('export'); assert(same(s, [['Native copy exported · 24 items', '']]), 'said ' + show(s));
    await start('copy.export'); await answer('no'); s = await over('export'); assert(same(s, [['Export failed — no luck', 'err']]), 'said ' + show(s)); await calls();
    // the test quit
    await start('copy.testquit'); assert((await question(app)).title === 'Quit after the next save?' && (await question(app)).button === 'Arm the test', 'arming asks'); await reply(app, true); await beat(app);
    assert((await calls())[0][1].arm === true && await busy() === 'copy.testquit', 'armed'); await answer({ armed: true }, { testQuitArmed: true }); s = await over('arm'); assert(same(s, [['Armed · the app quits after your next save', '']]), 'said ' + show(s));
    await start('copy.testquit'); assert(!(await question(app)) && same(await calls(), [['testKill', { arm: false }]]), 'cancelling does not'); await answer({}, { testQuitArmed: false }); s = await over('cancel'); assert(same(s, [['Test cancelled', '']]), 'said ' + show(s));
    // Put back
    for (const [id, what, title] of [['copy.put.7', { conflicts: [7] }, 'Put back Workouts (+1 record)?'], ['copy.loss.3', { conflicts: [7, 8] }, 'Put back Workouts (+1 record)?'], ['copy.wipe', { wipe: true }, 'Put back Workouts (+1 record)?']]) {
      await start(id); assert(same(await calls(), [['putBack', Object.assign({ preview: true }, what)]]), id + ' looks first');
      assert((await act1(app, 'copy.switch', 'off')).error === 'busy' && (await act1(app, 'programme.new')).error === 'busy', 'no other question while it looks');
      await answer({ items: [{ key: 'kt_sessions', outcome: 'put back', added: 1, records: [D(-1) + ' Push'] }] });
      let q = await question(app); assert(q && q.title === title && q.button === 'Put back' && !q.danger, id + ' asks ' + show(q)); assert(await busy() === id, 'and is busy');
      await reply(app, false); await beat(app, 250); assert(await busy() === '' && !(await calls()).length, id + ': no');
      await start(id); await answer({ items: [{ key: 'kt_sessions', outcome: 'put back', added: 1 }] }); await reply(app, true); await beat(app, 200);
      assert(await busy() === id && same((await calls()).pop(), ['putBack', what]), id + ': yes'); await answer({ staged: true }); s = await over(id); assert(same(s, [['Putting it back — the app reloads', '']]), 'said ' + show(s));
      await calls();
    }
    await start('copy.put.7'); await answer({ items: [{ outcome: 'changed since' }] }); s = await over('changed since'); assert(!(await question(app)) && same(s, [['It changed since then, so it stays as it is', '']]), 'nothing to put back: ' + show(s));
    await start('copy.put.7'); await answer('no'); s = await over('unreadable'); assert(same(s, [['Couldn’t read the copy — no luck', 'err']]), 'said ' + show(s));
    assert((await act1(app, 'copy.put.8')).error === 'stale' && (await act1(app, 'copy.loss.9')).error === 'stale', 'only what is listed');
    // a preview that never comes, and one that comes after the row was free again
    const LATE = { items: [{ key: 'kt_sessions', outcome: 'put back', added: 1 }] }, open = () => ev(app, () => Object.keys(_fp.confirms).length);
    await ev(app, () => { window._SET_LONGEST = 100; }); await start('copy.put.7'); await beat(app, 300); assert(await busy() === '', 'free again');
    await answer(LATE); await beat(app, 100); assert(await open() === 0 && !(await question(app)), 'its preview opens no question any more: ' + show(await question(app)));
    await start('copy.put.7'); await beat(app, 300); await start('copy.switch', 'off'); await answer(LATE); await beat(app, 100);
    assert(await open() === 1 && same(await question(app), Q) && await busy() === 'copy.switch', 'nor takes the place of another row\'s: ' + show([await question(app), await busy()]));
    await reply(app, false); await beat(app, 250); await said(app); await calls();
    // the copy took the switch and never says how it stands after: the row says what was taken
    await ev(app, () => { const P = Capacitor.Plugins.TrovoStore; window.__status = P.status; P.status = () => new Promise(() => {}); });
    await start('copy.switch', 'off'); await reply(app, true); await beat(app); await answer({ on: false }); await beat(app, 300);
    const took = await ev(app, () => { const r = _setRow(_settingsModel(1), 'copy.switch'); return [!!r.busy, r.on, r.sub]; });
    assert(same(took, [false, false, 'Off from the next start \u00b7 the app runs on its own storage alone']) && same(await said(app), [['Native copy off from the next start', '']]), 'taken, and no status after: ' + show(took));
    await ev(app, () => { Capacitor.Plugins.TrovoStore.status = window.__status; });
    await ev(app, () => { _setPage([]); }); await beat(app);
    assert((await act1(app, 'copy.put.7')).error === 'stale', 'the page is closed: its rows are not in the model');
  });
});

// The error log's page with these two logs stored, open or not. A time reads as the iPhone writes it: 12/21/2026, 12:00:00 PM.
const errorsAs = (app, log, watch, open) => ev(app, (a) => {
  const put = (k, v) => { if (v == null) localStorage.removeItem(k); else localStorage.setItem(k, typeof v === 'string' ? v : JSON.stringify(v)); };
  put('kt_err_log', a.log); put('kt_wch_log', a.watch); _setPath = a.open ? ['errors'] : [];
  try { return JSON.parse(_nativeJSON(_settingsModel(1))).pages.find((p) => p.id === 'errors').sections; } finally { _setPath = []; }
}, { log, watch, open: open !== false });
const NOON = (iso) => Number(iso.slice(5, 7)) + '/' + Number(iso.slice(8)) + '/' + iso.slice(0, 4) + ', 12:00:00 PM';
const ERRNOTE = sect('errors.now', '', [note('errors.note', 'Device-local diagnostics — never sent anywhere. Copy and share when reporting a bug.')]);
const ERRNONE = sect('errors.log', '', [note('errors.none', 'No errors recorded — all clear.')]);
const errLines = (title, lines) => sect('errors.log', '', [row('errors.lines', 'log', title, { lines })]);
const watchLines = (lines) => sect('errors.sync', '', [row('errors.watch', 'log', 'Watch sync', { lines })]);
const ERREND = sect('errors.end', '', [act('errors.clear', 'Clear', { tone: 'red' }), web('errors.copy', 'Copy the log')]);
serial('Error log, its page: the lines only while it is open, each with its time; the watch\'s; none; a key an error quotes left out; odd logs', async () => {
  await withState('everyday', async (app) => {
    const at = (n) => noonOf(D(-n)), key = 'sk-ant-api03-quoted_by-an-error';
    const two = [{ t: at(1), m: 'Script error <b> & "x"' }, { t: at(3), m: 'demo\nof two lines \ud83d' }], C = [
      ['closed, with lines', two, ['18:02:11 push ok'], false, [ERRNOTE]],
      ['none', null, null, true, [ERRNOTE, ERRNONE]],
      ['two', two, null, true, [ERRNOTE, errLines('2 recorded', [NOON(D(-1)) + '\nScript error <b> & "x"', NOON(D(-3)) + '\ndemo\nof two lines ']), ERREND]],
      ['the watch\'s alone', [], ['18:02:11 push ok', '18:02:10 hello'], true, [ERRNOTE, ERRNONE, watchLines(['18:02:11 push ok', '18:02:10 hello']), ERREND]],
      ['both', [two[0]], ['a'], true, [ERRNOTE, errLines('1 recorded', [NOON(D(-1)) + '\nScript error <b> & "x"']), watchLines(['a']), ERREND]],
      ['a key in them', [{ t: at(1), m: 'bad header ' + key + '!' }, { t: at(1), m: 'x ' + S.KEY + ' y' }], ['k ' + key], true,
        [ERRNOTE, errLines('2 recorded', [NOON(D(-1)) + '\nbad header •••!', NOON(D(-1)) + '\nx ••• y']), watchLines(['k •••']), ERREND]],
      ['odd', '[null,{"t":"x","m":"no time"},{"t":' + at(1) + '},7]', '{"a":1}', true, [ERRNOTE, errLines('3 recorded', ['no time', NOON(D(-1)) + '\n', '']), ERREND]],
      ['unreadable', '{"a":1}', '[oops', true, [ERRNOTE, ERRNONE]],
    ];
    const bad = [];
    for (const [what, log, watch, open, want] of C) { const got = await errorsAs(app, log, watch, open); try { compare('errors, ' + what, got, want); } catch (e) { bad.push(e.message); } }
    assert(!bad.length, bad.join('\n  '));
    await ev(app, () => { localStorage.removeItem('kt_err_log'); localStorage.removeItem('kt_wch_log'); });
  });
});

// The programme history's page with this archive stored, open or not.
const historyAs = (app, list, open) => ev(app, (a) => {
  if (a.list == null) localStorage.removeItem('kt_routine_archive'); else localStorage.setItem('kt_routine_archive', a.list); delete _lsCache.kt_routine_archive; _setPath = a.open ? ['history'] : [];
  try { return JSON.parse(_nativeJSON(_settingsModel(1))).pages.find((p) => p.id === 'history').sections; } finally { _setPath = []; }
}, { list: list == null || typeof list === 'string' ? list : JSON.stringify(list), open: open !== false });
const HISTNOTE = note('history.note', 'Previous programmes. Restoring one will archive your current first.');
const HISTNONE = sect('history.now', '', [HISTNOTE, note('history.none', 'No archived programmes yet.')]);
const kept = (id, name, sub) => sect('history.' + id, '', [info('history.' + id + '.name', name, { sub }), act('history.' + id + '.restore', 'Restore this programme', { tone: 'accent' }), act('history.' + id + '.delete', 'Delete', { tone: 'red' })]);
serial('Programme history, its page: a card a programme only while it is open, its name, round, weeks and day; none; odd entries', async () => {
  await withState('everyday', async (app) => {
    const wk = (n) => Array.from({ length: n }, () => ({})), was = await ev(app, () => localStorage.getItem('kt_routine_archive')), shut = [sect('history.now', '', [HISTNOTE])];
    const C = [
      ['closed', was, false, shut], ['none, closed', null, false, shut], ['none', null, true, [HISTNONE]],
      ['the two', was, true, [shut[0], kept(2, 'Spring block', '12 weeks · archived ' + SAY(D(-60))), kept(1, 'Winter block', '12 weeks · archived ' + SAY(D(-150)))]],
      ['a round, one week, no day', [{ id: 9, routine: { blockName: 'Base <b> & "x"', name: 'no', cycle: 3, weeks: wk(1) } }], true, [shut[0], kept(9, 'Base <b> & "x" · round 3', '1 week')]],
      ['odd', [null, { id: 5 }, { id: 4, routine: {}, archivedAt: 'soon' }, { id: 4, routine: { name: 'Twin' } }, { routine: { name: 7, cycle: 'x', weeks: 'ab' } }, { id: '3"', routine: { name: 'Words' } }], true,
        [shut[0], kept(4, 'Programme', '0 weeks · archived —'), sect('history.x1', '', [info('history.x1.name', 'Twin', { sub: '0 weeks' })]), sect('history.x2', '', [info('history.x2.name', '7', { sub: '2 weeks' })]), sect('history.x3', '', [info('history.x3.name', 'Words', { sub: '0 weeks' })])]],
      ['not a list', '{"length":"x"}', true, [HISTNONE]], ['unreadable', '{oops', true, [HISTNONE]],
    ];
    const bad = [];
    for (const [what, list, open, want] of C) { const got = await historyAs(app, list, open); try { compare('history, ' + what, got, want); } catch (e) { bad.push(e.message); } }
    assert(!bad.length, bad.join('\n  '));
  });
});
serial('Programme history, its acts: a no leaves all as it was; the last one deleted leaves its page saying so and no sheet over it; only what is listed', async () => {
  await withState('everyday', async (app) => {
    const rows = () => ev(app, () => _settingsModel(1).pages.find((p) => p.id === 'history').sections.map((s) => s.id).join()), sheet = () => ev(app, () => !!document.getElementById('routine-archive-modal'));
    assert((await act1(app, 'history.2.delete')).error === 'stale', 'the page is not open');
    await ev(app, () => { _setPage(['history']); }); const was = await keep(app);
    for (const a of ['history.2.restore', 'history.2.delete']) {
      assert((await act1(app, a)).ok, a); await beat(app); assert((await act1(app, 'history.1.delete')).error === 'busy', 'one question at a time');
      await reply(app, false); await beat(app, 250); await idle(app); assert(same(changed(was, await keep(app)), {}) && !(await said(app)).length, a + ', no');
    }
    for (const [id, left] of [[2, 'history.now,history.1'], [1, 'history.now']]) {
      assert((await act1(app, 'history.' + id + '.delete')).ok, 'delete ' + id); await beat(app); await reply(app, true); await beat(app, 120); await idle(app);
      assert(await rows() === left && !(await sheet()), id + ' gone: ' + await rows());
    }
    assert(await ev(app, () => !_setRow(_settingsModel(1), 'programme.history') && !!_setRow(_settingsModel(1), 'history.none')), 'the list has no row any more, the page says none');
    assert((await act1(app, 'history.7.restore')).error === 'stale', 'not one of them');
  });
});

const HK = {
  import: sect('health.main', '', [act('health.import', 'Import from Apple Health', { sub: 'Pull workouts from your watch: runs, rides, sports', tone: 'accent', icon: 'heart' })]),
  auto: (on) => flip('health.auto', 'Auto-log Watch workouts', on, { sub: on ? 'New Watch workouts log when you open Fitness Programmer' : 'Off, confirm each workout with a tap', icon: 'checkmark' }),
  // where a score goes: to the Coach with a key, nowhere without one
  ready: (on, today, alone) => flip('health.readiness', 'Readiness score', on, { sub: !on ? (alone ? 'Off, a daily score from your sleep, HRV & resting HR' : 'Off, a daily score from your sleep, HRV & resting HR, sent to the Coach')
    : today ? (alone ? today : today + ' · sent to the Coach') : alone ? 'Sleep, HRV & resting HR each morning · kept on this phone' : 'Sleep, HRV & resting HR each morning · sent to the Coach', icon: 'waveform.path.ecg' }),
  bg: (on) => flip('health.background', 'Background Watch sync', on, { sub: on ? 'iOS wakes the app for new workouts; they are ready when you open it' : 'Off, new workouts are looked for only while the app is open', icon: 'arrow.triangle.2.circlepath' }),
  write: (on) => flip('health.write', 'Save lifts to Apple Health', on, { sub: on ? 'Lifts you finish on this phone appear in Health as workouts' : 'Off, lifts you finish on this phone stay out of Health', icon: 'heart' }),
  note: note('health.note', 'Read and write access is controlled by iOS. Revoke it any time in Settings › Privacy & Security › Health.'),
  reset: sect('health.end', '', [act('health.reset', 'Reset Apple Health import', { tone: 'red', icon: 'arrow.counterclockwise' })]),
};
serial('Apple Health, its page: import, the switches only once connected, each on and off, today\'s score, the reset only with something imported; odd data', async () => {
  await withState('everyday', async (app) => {
    const as = (o) => ev(app, (o) => {
      ['kt_hk_last_sync', 'kt_autolog_runs', 'kt_readiness_on', 'kt_readiness', 'kt_bg_sync', 'kt_health_write', 'kt_hk_imported'].forEach((k) => { if (o[k] == null) localStorage.removeItem(k); else localStorage.setItem(k, o[k]); delete _lsCache[k]; });
      return JSON.parse(_nativeJSON(_settingsModel(1))).pages.find((p) => p.id === 'health').sections;
    }, o);
    const ON = { kt_hk_last_sync: '1', kt_autolog_runs: '1', kt_readiness_on: '1', kt_bg_sync: '1', kt_health_write: '1', kt_hk_imported: '["a"]' }, sw = (...r) => sect('health.switches', '', r);
    const C = [
      ['never connected', {}, [HK.import, sw(HK.write(false), HK.note)]],
      ['never connected, lifts saved', { kt_health_write: '1' }, [HK.import, sw(HK.write(true), HK.note)]],
      ['connected, all off', { kt_hk_last_sync: '1', kt_readiness: JSON.stringify({ date: TODAY, score: 82, zone: 'Primed' }), kt_hk_imported: '[]' }, [HK.import, sw(HK.auto(false), HK.ready(false), HK.bg(false), HK.write(false), HK.note)]],
      ['all on', ON, [HK.import, sw(HK.auto(true), HK.ready(true), HK.bg(true), HK.write(true), HK.note), HK.reset]],
      ['a score today', Object.assign({}, ON, { kt_readiness: JSON.stringify({ date: TODAY, score: 82, zone: 'Primed' }) }), [HK.import, sw(HK.auto(true), HK.ready(true, 'Today: 82 · Primed'), HK.bg(true), HK.write(true), HK.note), HK.reset]],
      ['yesterday\'s score', Object.assign({}, ON, { kt_readiness: JSON.stringify({ date: D(-1), score: 82, zone: 'Primed' }) }), [HK.import, sw(HK.auto(true), HK.ready(true), HK.bg(true), HK.write(true), HK.note), HK.reset]],
      ['odd', { kt_hk_last_sync: 'x', kt_readiness_on: '1', kt_readiness: '7', kt_hk_imported: '{oops' }, [HK.import, sw(HK.auto(false), HK.ready(true), HK.bg(false), HK.write(false), HK.note)]],
    ];
    const bad = [];
    for (const [what, o, want] of C) { const got = await as(o); try { compare('health, ' + what, got, want); } catch (e) { bad.push(e.message); } }
    await ev(app, () => { localStorage.removeItem('kt_apikey'); });
    const T0 = { kt_readiness: JSON.stringify({ date: TODAY, score: 82, zone: 'Primed' }) };
    for (const [what, o, line] of [['no key, off', { kt_hk_last_sync: '1' }, HK.ready(false, '', true)], ['no key, on', { kt_hk_last_sync: '1', kt_readiness_on: '1' }, HK.ready(true, '', true)],
      ['no key, a score today', Object.assign({ kt_hk_last_sync: '1', kt_readiness_on: '1' }, T0), HK.ready(true, 'Today: 82 · Primed', true)]]) {
      const got = await as(o); try { compare('health, ' + what, got, [HK.import, sw(HK.auto(false), line, HK.bg(false), HK.write(false), HK.note)]); } catch (e) { bad.push(e.message); }
    }
    assert(!bad.length, bad.join('\n  '));
  });
});
serial('Apple Health, its acts: a switch shows what was asked for until iOS has answered, then the truth; off is at once; a refusal and an older app say so; import is busy to its end', async () => {
  await withState('everyday', async (app) => {
    await ev(app, () => { const T = Capacitor.Plugins.TrovoHealth = {}, hold = (f) => () => { (window.__calls = window.__calls || []).push(f); return new Promise((r, x) => { window.__answer = r; window.__refuse = () => x(new Error('no')); }); };
      ['requestAuth', 'requestWriteAuth', 'isAvailable', 'setBackgroundSync', 'getReadiness'].forEach((f) => { T[f] = hold(f); }); ['kt_readiness_on', 'kt_bg_sync', 'kt_health_write'].forEach((k) => localStorage.setItem(k, '0')); _setPath = ['health']; });
    const of = (id) => ev(app, (id) => { const r = _setRow(_settingsModel(1), id); return [r.on === undefined ? null : r.on, !!r.busy]; }, id), busy = () => ev(app, () => Object.keys(_setBusy).join());
    for (const [id, key, says, no] of [['health.readiness', 'kt_readiness_on', 'Readiness on — score appears each morning', ['Apple Health access failed', 'err']], ['health.background', 'kt_bg_sync', 'Watch workouts now sync in the background', ['Could not enable background sync', 'err']],
      ['health.write', 'kt_health_write', 'Finished lifts will be saved to Apple Health', ['Apple Health access failed', 'err']]]) {
      const stored1 = () => ev(app, (k) => localStorage.getItem(k), key);
      assert((await act1(app, id, 'on')).ok, id); await beat(app);
      assert(same(await of(id), [true, true]) && await stored1() === '0' && (await act1(app, id, 'off')).error === 'busy', id + ' asked for, not stored: ' + show(await of(id)));
      await ev(app, () => __refuse()); await beat(app); assert(same(await of(id), [false, false]) && same(await said(app), [no]), id + ' refused: back to off');
      await act1(app, id, 'on'); await beat(app); await ev(app, () => __answer({ granted: true })); await beat(app);
      assert(same(await of(id), [true, false]) && await stored1() === '1' && same(await said(app), [[says, '']]), id + ' on');
      await act1(app, id, 'off'); await beat(app); assert(same(await of(id), [false, false]) && await stored1() === '0' && !(await said(app)).length, id + ' off, at once');
      const n = await ev(app, () => __calls.length); assert((await act1(app, id, 'off')).ok, id); await beat(app); assert(await ev(app, () => __calls.length) === n && !(await said(app)).length, id + ' off already: nothing asked');
    }
    await act1(app, 'health.write', 'on'); await beat(app); await ev(app, () => __answer({ granted: false })); await beat(app);
    assert(same(await of('health.write'), [false, false]) && /^Apple Health declined/.test((await said(app))[0][0]), 'declined in iOS');
    await act1(app, 'health.import'); await beat(app); assert(await busy() === 'health.import' && (await act1(app, 'health.import')).error === 'busy', 'importing');
    await ev(app, () => __answer({ available: false })); await beat(app); assert(await busy() === '' && same(await said(app), [['Apple Health not available on this device', 'err']]), 'not on this device');
    await ev(app, () => { delete Capacitor.Plugins.TrovoHealth.getReadiness; }); await act1(app, 'health.readiness', 'on'); await beat(app);
    assert(await busy() === '' && same(await of('health.readiness'), [false, false]) && same(await said(app), [['Update Fitness Programmer from TestFlight first', 'err']]), 'an app too old for it');
  });
});

serial('native Settings switched off, and a binary without it', async () => {
  await withState('settings-off', async (app) => {
    const m = await model(app);
    assert(about(m)['about.set'][0] === 'Off', 'the row says Off');
    pagesAre('settings-off', m, { native: ['Native Settings', nativePage(false)] });
  });
  await withState('everyday', async (app) => {
    const m = await model(app);
    assert(!('about.set' in about(m)) && !m.pages.some((p) => p.id === 'native'), 'a binary without the piece: no row, no page');
  }, { shell: 'tabs63' });
  await withState('everyday', async (app) => {
    assert(!('about.copy' in about(await model(app))), 'a binary without TrovoStore: no Native copy row');
  }, { store: false });
});


serial('odd data: a broken programme, null weeks, no block name, a sport nobody knows: a model all the same, nothing written', async () => {
  const R = (f) => S.programme(f);
  const odd = {
    'null weeks': R((r) => { r.weeks = [null, null, null]; }),
    'this week null': R((r) => { r.weeks[5] = null; }),
    'weeks that are words': R((r) => { r.weeks = ['a', 'b', 'c', 'd', 'e', 'f', 'g']; }),
    'no block name': R((r) => { r.weeks.forEach((w) => { delete w.bName; }); }),
    'a cadence of numbers and nulls': R((r) => { r.weekPlan = [1, null, {}, 'Chess', '', 'push', 'Push']; }),
    'rows that are null': R((r) => { r.weeks[5].push = [null, 'x', 3]; r.weeks[5].pull = { a: 1 }; }),
    'names of other kinds': R((r) => { r.name = 7; r.user = { a: 1 }; r.dayNames = { Push: 9, Pull: null }; }),
    'no cadence, no name': R((r) => { delete r.weekPlan; delete r.name; r.dayNames = []; }),
    'not a programme': '{"weeks":5}',
  };
  const more = { kt_err_log: '{"a":1}', kt_routine_archive: '{"length":"x"}', kt_coach_usage: '{"turns":"3","since":5}', kt_log_tabs: '[null,7,"Chess","run"]', kt_rest_default: 'x', kt_last_autobackup: 'soon', kt_pre_restore: '{"at":"x"', kt_week: '99' };
  await withState('everyday', async (app) => {
    await ev(app, () => { _setPath = _settingsModel(0).pages.map((p) => p.id); });   // every page built whole
    for (const name of Object.keys(odd)) {
      const r = await ev(app, (a) => {
        Object.keys(a.more).forEach((k) => { if (k !== 'kt_week') localStorage.setItem(k, a.more[k]); delete _lsCache[k]; });
        localStorage.setItem('kt_routine', a.routine); delete _lsCache.kt_routine; currentWeek = 6;
        const snap = () => { const o = {}; for (let i = 0; i < localStorage.length; i++) o[localStorage.key(i)] = localStorage.getItem(localStorage.key(i)); return JSON.stringify(o); };
        const was = snap(), said = __said.length, html = document.getElementById('screen').innerHTML;
        try { const m = _settingsModel(1); return { rows: m.sections.map((s) => s.rows.length), pages: m.pages.length, json: _nativeJSON(m), wrote: snap() !== was, said: __said.slice(said), drew: document.getElementById('screen').innerHTML !== html }; }
        catch (e) { return { threw: String(e && e.stack || e) }; }
      }, { routine: odd[name], more });
      assert(!r.threw, name + ' threw: ' + r.threw);
      assert(!r.wrote && !r.drew && !r.said.length, name + ': the model wrote, drew or said something: ' + JSON.stringify([r.wrote, r.drew, r.said]));
      assert(r.rows.length === 9 && r.rows.every((n) => n > 0) && r.pages >= 6, name + ': its groups ' + r.rows + ', pages ' + r.pages);
      assert(!/undefined|NaN|\[object/.test(r.json), name + ': a hole in the words: ' + (/.{60}(undefined|NaN|\[object).{30}/.exec(r.json) || [''])[0]);
    }
    const ms = await ev(app, (routine) => {
      localStorage.setItem('kt_routine', routine); delete _lsCache.kt_routine;
      localStorage.setItem('kt_pre_restore', '{"at":' + (Date.now() - 1000) + ',"data":{"x":"' + new Array(1000001).join('y') + '"}}');
      _settingsModel(1); const t = performance.now(); for (let i = 0; i < 20; i++) _settingsModel(1); return (performance.now() - t) / 20;
    }, S.programme());
    console.log('        the model takes ' + ms.toFixed(1) + ' ms');
    assert(ms < 60, 'the model takes ' + ms + ' ms');
  });
});

serial('plain text: names with < > & quotes and a family emoji are whole, and never escaped', async () => {
  const odd = '<b>&"\'';
  await withState('schedule', async (app) => {
    const fam = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}';
    const m = JSON.parse(await ev(app, (a) => {
      localStorage.setItem('kt_user_name', a.fam + 'Al');
      const r = lsGet('kt_routine'); r.dayNames = { Push: a.odd, Legs2: a.fam }; r.weeks[5].weekPlan[6] = a.odd; lsSet('kt_routine', r);
      return _nativeJSON(_settingsModel(1));
    }, { odd, fam }));
    assert(m.sections[0].rows[0].avatar === fam && m.sections[0].rows[0].title === fam + 'Al', 'the family is one letter: ' + JSON.stringify(m.sections[0].rows[0]));
    const days = page(m, 'schedule').sections[0].rows;
    assert(days[0].value === odd && days[1].value === fam && days[6].value === odd, 'the days: ' + JSON.stringify(days.map((d) => d.value)));
    const mon = page(m, 'day.mon');
    assert(mon.sections[0].rows[0].choices[0].label === odd && mon.sections[1].rows[0].value === odd, 'the day page: ' + JSON.stringify(mon));
    await ev(app, () => { localStorage.setItem('kt_user_name', ' <i>&amp; '); });
    const n = await ev(app, () => _settingsModel(1).sections[0].rows[0]);
    assert(n.title === '<i>&amp;' && n.avatar === '<', 'the name card: ' + JSON.stringify(n));
  });
});

serial('kinds the binary lacks: a web row where there is one, else a plain line; a route; who reads the statuses', async () => {
  await withState('everyday', async (app) => {
    const r = await ev(app, () => {
      __FP_SHELL.settings = { kinds: ['web', 'info', 'note', 'action'] };
      const m = _settingsModel(1), all = {};
      m.sections.concat(...m.pages.map((p) => p.sections)).forEach((s) => s.rows.forEach((x) => { all[x.id] = x; }));
      delete __FP_SHELL.settings;
      return all;
    });
    assert(same(r['workout.tabs'], web('workout.tabs', 'Log tabs', { value: 'Run, Body', icon: 'rectangle.split.2x1' })), 'Log tabs: ' + show(r['workout.tabs']));
    assert(same(r['about.theme'], web('about.theme', 'Theme', { value: 'Heavyweight', icon: 'sun.max' })), 'Theme: ' + show(r['about.theme']));
    // the rows whose sheet is a page of the list here: without pages each opens its sheet
    const SHEETS = [web('programme.history', 'Programme history', { value: '2 archived', icon: 'arrow.counterclockwise' }), web('data.health', 'Apple Health', { value: 'On', icon: 'heart' }),
      web('about.copy', 'Native copy', { sub: IN_STEP, icon: 'doc.on.doc' }), web('about.coach', 'Native Coach', { value: 'On', icon: 'bubble.left' }),
      web('about.bar', 'Native tab bar', { value: 'On', icon: 'dock.rectangle' }), web('about.errors', 'Error log', { value: 'None recorded', icon: 'exclamationmark.triangle' })];
    const odd = SHEETS.filter((x) => !same(r[x.id], x)).map((x) => show(r[x.id]) + ' for ' + show(x));
    assert(!odd.length, 'the six sheets: ' + odd.join('; '));
    assert(same(r['workout.textsize'], info('workout.textsize', 'Follow iOS text size', { value: 'On', sub: 'Up to 125%', icon: 'textformat.size' })), 'a switch: ' + show(r['workout.textsize']));
    assert(same(r['rest.pick'], info('rest.pick', 'Default rest', { value: '1 min 30 s' })), 'a choice: ' + show(r['rest.pick']));
    assert(same(r['name.first'], info('name.first', 'First name', { value: 'Alex' })), 'a field: ' + show(r['name.first']));
    const routes = await ev(app, () => {
      const of = () => _settingsModel(1).route;
      const out = [];
      _setRouteTo(['schedule', 'day.wed']); out.push(of());
      _setRouteTo([], 'about.copy'); out.push(of());
      _setRouteTo(['schedule', 'day.nope', 'rest'], 'programme'); out.push(of());
      out.push(_setPage(['nope']), _setPage([3]), of() !== undefined, _setPage(['schedule']), of() === undefined);
      return out;
    });
    assert(same(routes, [{ path: ['schedule', 'day.wed'], n: 1 }, { path: [], at: 'about.copy', n: 2 }, { path: ['schedule'], at: 'programme', n: 3 },
      { ok: false, error: 'stale' }, { ok: false, error: 'bad-args' }, true, { ok: true }, true]), 'the routes: ' + show(routes));
  });
});


// ── Parity: the web's own rows, one by one ──
// Every control and row the web Settings draws, by its handler, and where the table puts it. A web row that is not
// here fails, and so does a model row the walk never reached, unless it is one of ADDED.
const WEBSHELL = 'tabs63';   // the web Settings on screen: a binary without the piece
const DOW = DAYS.map((d) => d[0]);
const PLACE = [
  [/^openUserNameEdit\(\)$/, () => ['name', 'name.first']],
  [/^_schedPick\((\d)\)$/, (m) => ['schedule.' + DOW[m[1]], 'programme.schedule']],
  [/^setWeekPlanDay\((\d),'(\w+)'\)$/, (m) => ['day.' + DOW[m[1]] + '.pick', '=' + m[2]]],
  [/^day-name (\d) (\w+)$/, (m) => ['day.' + DOW[m[1]] + '.name.' + m[2].toLowerCase()]],
  [/^day-auto (\d) (\w+)$/, (m) => ['day.' + DOW[m[1]] + '.autoname.' + m[2].toLowerCase()]],
  [/^day-line (\d)$/, (m) => ['day.' + DOW[m[1]] + '.line']],
  [/^day-build (\d) (\w+)$/, (m) => ['day.' + DOW[m[1]] + '.build.' + m[2].toLowerCase()]],
  [/^openRoutines\(\)$/, () => ['programme.routines']],
  [/^startNewProgramme\(\)$/, () => ['programme.new']],
  [/^openRoutineArchiveModal\(\)$/, () => ['programme.history']],
  [/^restoreRoutineBackup\(\)$/, () => ['programme.restore']],
  [/^openExLib\(\)$/, () => ['programme.library']],
  [/^event\.stopPropagation\(\);setRestDefault\((\d+)\);render\(\);$/, (m) => ['rest.pick', '=' + m[1], 'workout.rest']],
  [/^setUnitW\('(\w+)'\)$/, (m) => ['workout.weight', '=' + m[1]]],
  [/^setUnitD\('(\w+)'\)$/, (m) => ['workout.distance', '=' + m[1]]],
  [/^toggleDynType\(\)$/, () => ['workout.textsize']],
  [/^openLogTabsEditor\(\)$/, () => ['workout.tabs']],
  [/^toggleLogTab\('(\w+)'\)$/, (m) => ['tabs.' + m[1].toLowerCase()]],
  [/^toggleDailyReminder\(\)$/, () => ['workout.reminder']],
  [/^openProfileSheet\(\)$/, () => ['coach.profile']],
  [/^key-masked$/, () => ['coach.key']],
  [/^key-field$/, () => ['coach.setkey']],
  [/^saveApiKeyFromSettings\(\)$/, () => ['coach.setkey']],
  [/^clearApiKeyFromSettings\(\)$/, () => ['coach.removekey']],
  [/^_confirmClearChat\(\)$/, () => ['coach.clearchat']],
  [/^resetCoachUsage\(\)$/, () => ['coach.usage.reset', 'coach.usage']],
  [/^exportData\(\)$/, () => ['data.export']],
  [/^openHealthSettings\(\)$/, () => ['data.health']],
  [/^runAutoBackupNow\(\)$/, () => ['data.backup', 'data.backupnow']],
  [/^importData\(\)$/, () => ['data.import']],
  [/^_undoLastRestore\(\)$/, () => ['data.undorestore']],
  [/^_showStorageBreakdown\(\)$/, () => ['data.storage', 'storage.data', 'storage.chat', 'storage.cache']],
  [/^openThemeSheet\(\)$/, () => ['about.theme']],
  [/^applyTheme\('(\w+)'\)$/, (m) => ['theme.pick', '=' + m[1]]],
  [/^openWorkflow\(\)$/, () => ['about.how']],
  [/^openPrivacy\(\)$/, () => ['about.privacy']],
  [/^row App build /, () => ['about.build']],
  [/^openStorageSheet\(\)$/, () => ['about.copy']],
  [/^openNativeChatSheet\(\)$/, () => ['about.coach']],
  [/^openNativeTabsSheet\(\)$/, () => ['about.bar']],
  [/^openErrorLogSheet\(\)$/, () => ['about.errors']],
  // the sheets behind those rows: 'bar: ' is the Native tab bar's
  [/^health: importFromHealth\(\)$/, () => ['health.import']],
  [/^health: toggleAutoLogRuns\(\)$/, () => ['health.auto']],
  [/^health: toggleReadiness\(\)$/, () => ['health.readiness']],
  [/^health: toggleBgSync\(\)$/, () => ['health.background']],
  [/^health: toggleHealthWrite\(\)$/, () => ['health.write']],
  [/^health: resetHealthImport\(\)$/, () => ['health.reset']],
  [/^history: restoreArchivedRoutine\((\d+)\)$/, (m) => ['history.' + m[1] + '.restore', 'history.' + m[1] + '.name']],
  [/^history: deleteArchivedRoutine\((\d+)\)$/, (m) => ['history.' + m[1] + '.delete']],
  [/^errors: clearErrorLog\(\)$/, () => ['errors.clear']],
  [/^errors: line$/, () => ['errors.lines']],
  [/^errors: watch$/, () => ['errors.watch']],
  [/^errors: copyErrorLog\(\)$/, () => ['errors.copy']],
  [/^copy: toggleNativeCopy\(\)$/, () => ['copy.switch']],
  [/^copy: _fpStoreExport\(\)$/, () => ['copy.export']],
  [/^copy: = (.+)$/, (m) => ['copy.' + COPYSTATS[m[1]]]],
  [/^nativecoach: toggleNativeChat\(\)$/, () => ['nativecoach.switch']],
  [/^nativecoach: _fpPolicyCheck\(\)$/, () => ['nativecoach.check']],
  [/^nativecoach: row Typing replies$/, () => ['nativecoach.typing']],
  [/^nativecoach: = (.+)$/, (m) => ['nativecoach.' + STATS[m[1]]]],
  [/^bar: toggleNativeTabs\(\)$/, () => ['bar.switch']],
  [/^bar: _fpTabsRetry\(\)$/, () => ['bar.retry']],
  [/^bar: _fpPolicyCheck\(\)$/, () => ['bar.check']],
  [/^bar: = (.+)$/, (m) => ['bar.' + STATS[m[1]]]],
];
// Each line of figures in those sheets, by its words.
const COPYSTATS = { 'Changes made without the copy': 'found.older', 'Changes this iPhone lost': 'found.lost', 'Unexplained differences': 'found.unexplained', Fallbacks: 'saves.fallbacks', Timings: 'saves.timings', 'Breaker trips': 'safety.trips', 'Crash markers': 'safety.marks' };
const STATS = { 'Left its window while open': 'safety.window', 'Left its window in any state': 'safety.any', 'Hidden while in use': 'safety.hidden', 'Tab changes outside the funnel': 'safety.strays', 'Breaker trips': 'safety.trips', 'Crash markers': 'safety.marks' };
const ADDED = ['about.set', 'native.switch', 'copy.state'];   // the piece's own row and switch; data.backupnow shares the web row's tap
// Today's words behind each note (a stretch of them that the web screen or its sheet still shows).
const NOTES = { 'workout.rest.note': 'Used when your programme does not specify a rest period.', 'rest.note': 'Adjust per set with −15s / +30s during a workout.', 'workout.units.note': 'Your log stays in lb and km underneath. Going from kg to lb also moves your programme’s loads onto lb plates; going back to kg restores the loads you have not changed since.',
  'workout.reminder.note': 'next 4 weeks, refreshed each time you open Fitness Programmer', 'coach.key.note': 'typically a few cents per chat.', 'coach.hint': 'If the Coach starts hanging on every prompt',
  'data.note': 'lives on this phone', 'about.foot': 'Fitness Programmer · All data stored locally', 'schedule.note': 'Tap a day, then pick what it holds.', 'tabs.note': 'Other activities stay reachable in the + tab.', 'storage.note': 'about 5 MB on this phone', 'native.note': null,
  'health.note': 'Read and write access is controlled by iOS',
  'history.note': 'Previous programmes. Restoring one will archive your current first.', 'history.none': null,
  'errors.note': 'Device-local diagnostics — never sent anywhere. Copy and share when reporting a bug.', 'errors.none': 'No errors recorded — all clear.',
  'copy.note': 'A native copy of your data, kept on this iPhone beside the app’s own storage. It follows every save, is sent nowhere and never changes your data by itself.', 'copy.back.line': 'Reading what the copy kept…',
  'nativecoach.note': 'The Coach tab drawn by the iPhone: its home, the connect screen and the chat. The app keeps the conversation either way', 'nativecoach.typing.note': 'eplies type out as the coach writes them',
  'bar.note': 'The iPhone’s own tab bar under Log, Progress, Coach and Settings. The app works the same either way: its own tab bar shows whenever the native one is off.' };
// In the page: every handler on the web Settings, each day's editor, the Log tabs and Theme sheets, with what is marked.
function walkWeb() {
  const out = [], words = [], screen = document.getElementById('screen');
  const on = (el) => el.classList.contains('on') || el.getAttribute('aria-checked') === 'true';
  const take = (root) => {
    words.push(root.textContent);
    root.querySelectorAll('[onclick], input, .settings-row').forEach((el) => {
      const h = el.getAttribute('onclick') || '';
      if (/^_schedPick/.test(h) || el.id === 'kt-dayname-input' || el.closest('.kt-sched-editor')) return;   // the days' own walk
      if (el.id === 'settingsApiKeyInput') out.push(['key-field', false]);
      else if (h) out.push([h, on(el)]);
      else if (el.classList.contains('settings-row')) out.push(['row ' + el.querySelector('.settings-row-title').textContent, false]);
      else if (el.tagName === 'INPUT') out.push(['input ' + (el.id || el.placeholder), false]);
    });
    if (/•{4}/.test(root.textContent)) out.push(['key-masked', false]);
  };
  _schedEditDow = null; render(); take(screen);
  if (getCustomRoutine()) for (let d = 0; d < 7; d++) {
    _schedEditDow = null; render();
    out.push(['_schedPick(' + d + ')', false]);
    screen.querySelector('[onclick="_schedPick(' + d + ')"]').click();
    const ed = screen.querySelector('.kt-sched-editor'), slot = getWeekPlan()[d].type;
    ed.querySelectorAll('[onclick], input').forEach((el) => {
      const h = el.getAttribute('onclick') || '';
      if (el.id === 'kt-dayname-input') out.push(['day-name ' + d + ' ' + slot, false]);
      else if (/^setDayName/.test(h)) out.push(['day-auto ' + d + ' ' + slot, false]);
      else if (/^openBuildDay/.test(h)) out.push(['day-build ' + d + ' ' + slot, false]);
      else out.push([h, on(el)]);
    });
    if (!ed.querySelector('.kt-sched-build')) out.push(['day-line ' + d, false]);
    words.push(ed.textContent);
  }
  _schedEditDow = null; render();
  openLogTabsEditor(); document.querySelectorAll('#logTabsSheetList [onclick]').forEach((el) => out.push([el.getAttribute('onclick'), el.textContent.indexOf('✓') >= 0]));
  words.push(document.getElementById('logTabsOverlay').textContent); closeLogTabsEditor();
  const sheets = new Set(document.querySelectorAll('.kt-sheet-overlay')); openThemeSheet();
  const sheet = [...document.querySelectorAll('.kt-sheet-overlay')].find((x) => !sheets.has(x));
  sheet.querySelectorAll('[onclick*="applyTheme"]').forEach((el) => out.push([el.getAttribute('onclick'), currentTheme === /'(\w+)'/.exec(el.getAttribute('onclick'))[1]])); sheet.remove();
  // the sheets that are pages of their own: every button in them, and every line of figures
  [['bar', 'openNativeTabsSheet', 'fpTabsOverlay'], ['nativecoach', 'openNativeChatSheet', 'fpChatOverlay'], ['copy', 'openStorageSheet', 'fpStoreOverlay'], ['health', 'openHealthSettings', 'healthSheetOverlay'], ['errors', 'openErrorLogSheet', 'errLogOverlay'], ['history', 'openRoutineArchiveModal', 'routine-archive-modal']].forEach(([p, f, id]) => {
    window[f](); const el = document.getElementById(id); if (!el) return;
    el.querySelectorAll('.kt-sheet [onclick], .ex-modal-sheet [onclick]').forEach((b) => { if (!/kt-sheet-x|ex-modal-close/.test(b.className)) out.push([p + ': ' + b.getAttribute('onclick'), false]); });
    el.querySelectorAll('.settings-row:not([onclick])').forEach((b) => out.push([p + ': row ' + b.querySelector('.settings-row-title').textContent, false]));
    el.querySelectorAll('div[style*="space-between"][style*="border-top"]').forEach((l) => out.push([p + ': = ' + l.firstChild.firstChild.textContent, false]));
    if (p === 'errors') { if (el.querySelector('div[style*="border-bottom"]')) out.push(['errors: line', false]); if (/WATCH SYNC/.test(el.textContent)) out.push(['errors: watch', false]); }
    words.push(el.textContent); el.remove();
  });
  return { rows: out, words: words.join('\n') };
}
serial('parity: every web row has its place, every place its web row, and what is marked is marked', async () => {
  for (const name of ['everyday', 'empty', 'empty-backup', 'kg-miles-lime', 'undo-and-warnings', 'schedule', 'coach-off']) {
    const app = await open(name, { shell: WEBSHELL });
    try {
      const w = await ev(app, walkWeb);
      await ev(app, () => { _setPath = ['errors', 'history']; });   // their rows are there only while they are open
      const m = await model(app), rows = {}, reached = {}, bad = [];
      m.sections.concat(...m.pages.map((p) => p.sections)).forEach((s) => s.rows.forEach((r) => { rows[r.id] = r; if (r.act) rows[r.act.id] = r; }));
      w.rows.forEach(([h, marked]) => {
        const p = PLACE.find((x) => x[0].test(h));
        if (!p) { bad.push('the web has ' + h + ', which has no place'); return; }
        const ids = p[1](p[0].exec(h));
        ids.filter((x) => x[0] !== '=').forEach((id) => { reached[id] = 1; if (!rows[id]) bad.push('the web has ' + h + ', the model no ' + id); });
        const v = ids.find((x) => x[0] === '='), r = rows[ids[0]];
        if (!r) return;
        if (v) {
          if (!r.choices.some((c) => c.id === v.slice(1))) bad.push(ids[0] + ' does not offer ' + v);
          else if ((r.chosen === v.slice(1)) !== marked) bad.push(ids[0] + ' and the web disagree on ' + v + ': web ' + marked);
        } else if (r.kind === 'toggle' && /^tabs\./.test(r.id) && r.on !== marked) bad.push(r.id + ' and the web disagree: web ' + marked);
      });
      Object.keys(rows).forEach((id) => {
        if (reached[id] || ADDED.indexOf(id) >= 0) return;
        if (rows[id].kind === 'note' && NOTES[id] !== undefined) { if (name === 'everyday' && NOTES[id] && w.words.indexOf(NOTES[id]) < 0) bad.push('the web never says ' + id + '’s words'); return; }
        bad.push('the model has ' + id + ', the web nothing for it');
      });
      assert(w.rows.length > 30, name + ': the walk saw ' + w.rows.length + ' rows');
      assert(!bad.length, name + ':\n    ' + bad.join('\n    '));
    } finally { await app.close(); }
  }
});


// ── What a tap does ──
// Each act is run on one phone and today's web row pressed on another in the same state: what is stored, what is said
// and what is asked must be the same. Left out of the comparison: the visit's own stamps and logs.
const act1 = (app, id, value) => ev(app, (a) => _setAct(a.id, a.value), { id, value });
const idle = (app) => app.page.waitForFunction(() => { for (const k in _setBusy) return false; return true; }, null, { timeout: 5000 });
const beat = (app, ms) => app.page.waitForTimeout(ms || 60);
const OWN = /^(kt_last_open|kt_wch_log|kt_native_settings_off|fp_.*)$/;
const keep = async (app) => {
  const o = await ev(app, () => { const x = {}; for (let i = 0; i < localStorage.length; i++) x[localStorage.key(i)] = localStorage.getItem(localStorage.key(i)); return x; });
  Object.keys(o).forEach((k) => { if (OWN.test(k)) delete o[k]; else o[k] = o[k].replace(/\b1[6-9]\d{11}\b/g, '<ms>'); });
  return o;
};
const changed = (a, b) => { const o = {}; new Set(Object.keys(a).concat(Object.keys(b))).forEach((k) => { if (a[k] !== b[k]) o[k] = b[k] === undefined ? null : b[k]; }); return o; };
// The question up now, wherever it stands (the shell's or the web's sheet): {title, body, button}, or null.
const question = (app) => ev(app, () => {
  const ids = Object.keys(_fp.confirms), c = ids.length ? _fp.confirms[ids[ids.length - 1]] : null;
  if (c) return { title: c.title, body: c.body || '', button: c.confirmLabel || 'Confirm', danger: !/accent/.test(c.confirmStyle || '') };
  const all = document.querySelectorAll('.kt-close-sheet'), el = all[all.length - 1]; if (!el) return null;
  const s = el.querySelector('.kt-close-sheet-sub'), b = el.querySelectorAll('.kt-close-sheet-btn');
  return { title: el.querySelector('.kt-close-sheet-ttl').textContent, body: s ? s.textContent : '', button: b[1].textContent.trim(), danger: !/--accent\)/.test(b[1].style.background) };
});
const reply = (app, yes) => ev(app, (yes) => {
  const ids = Object.keys(_fp.confirms);
  if (ids.length) return FPScreens.call('confirm', { id: ids[ids.length - 1], yes });
  const all = document.querySelectorAll('.kt-close-sheet'), b = all[all.length - 1].querySelectorAll('.kt-close-sheet-btn'); b[yes ? 1 : 0].click();
}, yes);
const said = (app) => ev(app, () => __said.splice(0));
const press = (app, sel) => ev(app, (sel) => { const el = document.querySelector('#screen ' + sel); if (!el) throw new Error('no web row ' + sel); el.click(); }, sel);
const on = (h) => '[onclick="' + h.replace(/"/g, '\\"') + '"]';
// The page's own daily backup starts LATE ms after a paint here (800 in the page), as on a slow machine: a case that
// writes files must not count on the clock to have it over (ownBackup, which sets __own: none starts by itself then,
// whichever timer was to start it; clearing _nativeSyncTimer misses one, as the boot's first is no longer in it).
const LATE = 1050;
const FS = (o) => "var st = window.setTimeout; window.setTimeout = function (f, ms) { return f && f.name === '_runNativeSync' ? st.call(window, function () { if (!window.__own) f(); }, " + LATE + ") : st.call(window, f, ms); }; P.Filesystem = { mkdir: function () { return Promise.resolve(); }, writeFile: function (a) { (window.__files = window.__files || []).push(a.path); " +
  (o === 'hold' ? 'return new Promise(function (r, x) { window.__write = r; window.__fail = x; });' : o === 'fail' ? "return window.__full ? Promise.reject(new Error('disk full')) : Promise.resolve({});" : 'return Promise.resolve({});') + ' } };';
// The page's own daily backup, run now to its end, and none by itself after it; then the last one was five days ago.
const ownBackup = async (app) => {
  await ev(app, () => { window.__own = true; localStorage.removeItem('kt_last_autobackup'); _runNativeSync(); });
  await app.page.waitForFunction(() => { if (window.__write) __write({}); return localStorage.getItem('kt_last_autobackup') === todayISO() && !_backupDirty; }, null, { timeout: 10000 });
  await ev(app, (last) => { window.__full = true; window.__write = null; localStorage.setItem('kt_last_autobackup', last); }, D(-5));
};
// How the iPhone answers about notifications: now, and when it is asked.
const LN = (now, then) => "P.LocalNotifications.checkPermissions = function () { return Promise.resolve({ display: '" + now + "' }); }; P.LocalNotifications.requestPermissions = function () { window.__prompted = (window.__prompted || 0) + 1; return " +
  (then === 'hold' ? 'new Promise(function (r) { window.__allow = function (d) { r({ display: d }); }; })' : "Promise.resolve({ display: '" + then + "' })") + '; };';
const LOADS = S.programme((r) => { r.weeks.forEach((w) => { w.push[0].weight = 132.27735731092655; }); });   // 60 kg

// id, value: the act. web: what the owner presses today. says, asks: typed from the table. keys: what is written.
const ACTS = [
  { id: 'name.first', value: '  Robin ', state: 'everyday', web: (app) => ev(app, () => { openUserNameEdit(); const i = document.getElementById('kt-name-input'); i.value = '  Robin '; commitUserNameEdit({ target: i }); }), says: [['Name updated', '']], keys: { kt_user_name: 'Robin' } },
  { id: 'name.first', value: '   ', state: 'everyday', web: (app) => ev(app, () => { openUserNameEdit(); const i = document.getElementById('kt-name-input'); i.value = ' '; commitUserNameEdit({ target: i }); }), says: [['Name cleared', '']], keys: { kt_user_name: null } },
  { id: 'workout.weight', value: 'kg', state: 'everyday', web: (app) => press(app, on("setUnitW('kg')")), says: [], keys: ['kt_prs', 'kt_unit_w'] },
  { id: 'workout.weight', value: 'lb', state: 'kg-miles-lime', seed: { kt_routine: LOADS }, web: (app) => press(app, on("setUnitW('lb')")), says: [['Programme loads moved onto lb plates', 'undo']], keys: ['kt_prs', 'kt_routine', 'kt_unit_regrid', 'kt_unit_w'] },
  { id: 'workout.distance', value: 'mi', state: 'everyday', web: (app) => press(app, on("setUnitD('mi')")), says: [], keys: { kt_unit_d: 'mi' } },
  { id: 'workout.textsize', value: 'off', state: 'everyday', web: (app) => press(app, on('toggleDynType()')), says: [], keys: { kt_dyn_type: '0' } },
  { id: 'workout.textsize', value: 'on', state: 'kg-miles-lime', web: (app) => press(app, on('toggleDynType()')), says: [], keys: { kt_dyn_type: '1' } },
  { id: 'workout.reminder', value: 'off', state: 'everyday', web: (app) => press(app, on('toggleDailyReminder()')), says: [], keys: { kt_notif_daily: '0' } },
  { id: 'workout.reminder', value: 'on', state: 'kg-miles-lime', seed: { kt_notif_hour: '18' }, more: LN('granted'), web: (app) => press(app, on('toggleDailyReminder()')), says: [['Reminders on — 18:00 on training days', '']], keys: { kt_notif_daily: '1' } },
  { id: 'workout.reminder', value: 'on', state: 'kg-miles-lime', more: LN('denied'), web: (app) => press(app, on('toggleDailyReminder()')), says: [['Rest alerts are off — allow notifications for Fitness Programmer in iOS Settings', ''], ['Enable notifications for Fitness Programmer in iOS Settings', 'err']], keys: {} },
  { id: 'workout.reminder', value: 'on', state: 'kg-miles-lime', seed: { kt_notif_hour: '18' }, more: LN('prompt', 'granted'), web: (app) => press(app, on('toggleDailyReminder()')), says: [['Fitness Programmer will ask to notify you when a rest ends', ''], ['Reminders on — 18:00 on training days', '']], keys: { kt_notif_daily: '1', kt_notif_asked: '1' } },
  { id: 'workout.reminder', value: 'on', state: 'kg-miles-lime', more: LN('prompt', 'denied'), web: (app) => press(app, on('toggleDailyReminder()')), says: [['Fitness Programmer will ask to notify you when a rest ends', ''], ['Rest alerts stay off — change it any time in iOS Settings', ''], ['Enable notifications for Fitness Programmer in iOS Settings', 'err']], keys: { kt_notif_asked: '1' } },
  { id: 'coach.usage.reset', state: 'everyday', web: (app) => press(app, on('resetCoachUsage()')), says: [], keys: { kt_coach_usage: null } },
  { id: 'coach.removekey', state: 'everyday', web: (app) => press(app, on('clearApiKeyFromSettings()')), says: [['Key removed', '']], keys: { kt_apikey: null },
    asks: { title: 'Disconnect API key?', body: "You'll need to re-enter it to use the Coach again. Chat history and logged data are kept.", button: 'Disconnect', danger: true } },
  { id: 'coach.clearchat', state: 'everyday', seed: { kt_coach_msgs: '[{"role":"user","content":"hi"}]' }, web: (app) => press(app, on('_confirmClearChat()')), says: [['Chat history cleared', '']], keys: { kt_coach_msgs: null },
    asks: { title: 'Clear chat history?', body: 'Your routine, sessions, and all logged data are kept.', button: 'Clear', danger: true } },
  { id: 'programme.new', state: 'everyday', web: (app) => press(app, on('startNewProgramme()')), says: [['Programme archived. Ask the Coach to build your new one', '']], tab: 'coach', some: ['kt_routine', 'kt_routine_archive', 'kt_routine_backup'],
    asks: { title: 'Start a new programme?', body: 'Your current one will be archived and your chat with the Coach will be cleared for good. The Coach will build your new one.', button: 'Archive & start fresh', danger: true } },
  { id: 'programme.restore', state: 'everyday', web: (app) => press(app, on('restoreRoutineBackup()')), says: [['Previous programme restored', '']], some: ['kt_routine', 'kt_routine_backup'],
    asks: { title: 'Restore previous programme?', body: 'Your current one is set aside: restoring again brings it back.', button: 'Restore', danger: false } },
  { id: 'programme.restore', state: 'empty-backup', web: (app) => press(app, on('restoreRoutineBackup()')), says: [['Previous programme restored', '']], some: ['kt_routine'],
    asks: { title: 'Restore previous programme?', body: '', button: 'Restore', danger: false } },
  { id: 'data.undorestore', state: 'undo-and-warnings', web: (app) => press(app, on('_undoLastRestore()')), says: [['Restored 2 data items', '']], some: ['kt_sessions', 'kt_runs', 'kt_pre_restore'],
    asks: { title: 'Undo the last restore?', body: 'Brings back 3 sessions and 1 run from ' + SAY(D(-1)) + ', replacing what the restore put here.', button: 'Undo restore', danger: false } },
  { id: 'data.export', state: 'everyday', more: FS(), web: (app) => press(app, on('exportData()')), says: [['Saved to Files › On My iPhone › Fitness Programmer › Supero', '']], some: ['kt_last_export'], files: 1 },
  { id: 'data.export', state: 'everyday', more: FS('fail'), web: (app) => press(app, on('exportData()')), says: [['Export failed — disk full', 'err']], keys: {} },
  { id: 'data.backupnow', state: 'undo-and-warnings', more: FS(), web: (app) => press(app, on('runAutoBackupNow()')), says: [['Backed up to Files › On My iPhone › Fitness Programmer › Supero', '']], some: ['kt_last_autobackup'], wrote: { kt_last_autobackup: TODAY }, files: 2 },
  { id: 'data.backupnow', state: 'undo-and-warnings', more: FS('fail'), web: (app) => press(app, on('runAutoBackupNow()')), says: [['Backup failed — use Export backup', 'err']], some: ['kt_last_autobackup'], wrote: { kt_last_autobackup: null } },
  { id: 'rest.pick', value: '180', state: 'everyday', web: (app) => press(app, on('event.stopPropagation();setRestDefault(180);render();')), says: [], keys: { kt_rest_default: '180' } },
  { id: 'theme.pick', value: 'dark', state: 'everyday', web: (app) => ev(app, () => { openThemeSheet(); document.querySelector('[onclick="applyTheme(\'dark\')"]').click(); }), says: [], keys: { kt_theme: 'dark' } },
  { id: 'tabs.golf', value: 'on', state: 'everyday', web: (app) => ev(app, () => { openLogTabsEditor(); document.querySelector('[onclick="toggleLogTab(\'Golf\')"]').click(); }), says: [], keys: { kt_log_tabs: '["run","body","Golf"]' } },
  { id: 'tabs.run', value: 'off', state: 'everyday', web: (app) => ev(app, () => { openLogTabsEditor(); document.querySelector('[onclick="toggleLogTab(\'run\')"]').click(); }), says: [], keys: { kt_log_tabs: '["body"]' } },
  { id: 'tabs.golf', value: 'on', state: 'schedule', web: (app) => ev(app, () => { openLogTabsEditor(); document.querySelector('[onclick="toggleLogTab(\'Golf\')"]').click(); }), says: [['Up to 3 tabs — remove one first', 'err']], keys: {} },
  { id: 'day.tue.pick', value: 'Pull', state: 'schedule', web: (app) => ev(app, () => { _schedPick(1); document.querySelector('[onclick="setWeekPlanDay(1,\'Pull\')"]').click(); }), says: [], some: ['kt_routine', 'kt_routine_backup', 'kt_routine_backup_scope'] },
  { id: 'day.tue.name.legs2', value: 'Glutes', state: 'schedule', web: (app) => ev(app, () => { _schedPick(1); const i = document.getElementById('kt-dayname-input'); i.value = 'Glutes'; i.dispatchEvent(new Event('change')); }), says: [], some: ['kt_routine', 'kt_routine_backup'] },
  { id: 'day.mon.name.push', value: 'Push', state: 'schedule', web: (app) => ev(app, () => { _schedPick(0); const i = document.getElementById('kt-dayname-input'); i.value = 'Push'; i.dispatchEvent(new Event('change')); }), says: [], some: ['kt_routine'] },
  { id: 'day.tue.name.legs2', value: 'Golf', state: 'schedule', web: (app) => ev(app, () => { _schedPick(1); const i = document.getElementById('kt-dayname-input'); i.value = 'Golf'; i.dispatchEvent(new Event('change')); }), says: [['Can’t call it that — that is a sport', 'err']], keys: {} },
  { id: 'day.tue.name.legs2', value: 'chest + back', state: 'schedule', web: (app) => ev(app, () => { _schedPick(1); const i = document.getElementById('kt-dayname-input'); i.value = 'chest + back'; i.dispatchEvent(new Event('change')); }), says: [['Can’t call it that — another day is already called that', 'err']], keys: {} },
  { id: 'health.auto', value: 'on', state: 'everyday', seed: { kt_autolog_runs: '0' }, web: (app) => ev(app, () => { openHealthSettings(); document.querySelector('[onclick="toggleAutoLogRuns()"]').click(); }), says: [['Auto-log on — checking for new workouts', '']], keys: { kt_autolog_runs: '1' } },
  { id: 'health.auto', value: 'off', state: 'everyday', seed: { kt_autolog_runs: '1' }, web: (app) => ev(app, () => { openHealthSettings(); document.querySelector('[onclick="toggleAutoLogRuns()"]').click(); }), says: [], keys: { kt_autolog_runs: '0' } },
  { id: 'health.write', value: 'off', state: 'everyday', seed: { kt_health_write: '1' }, web: (app) => ev(app, () => { openHealthSettings(); document.querySelector('[onclick="toggleHealthWrite()"]').click(); }), says: [], keys: { kt_health_write: '0' } },
  { id: 'health.import', state: 'everyday', more: "P.TrovoHealth = { isAvailable: function () { return Promise.resolve({ available: true }); }, requestAuth: function () { return Promise.resolve({}); }, fetchRuns: function () { return Promise.resolve({ runs: [] }); } };",
    web: (app) => ev(app, () => { openHealthSettings(); document.querySelector('[onclick="importFromHealth()"]').click(); }), says: [['Already up to date', '']], some: ['kt_hk_imported'] },
  { id: 'health.reset', state: 'everyday', seed: { kt_hk_imported: '["a"]' }, web: (app) => ev(app, () => { openHealthSettings(); document.querySelector('[onclick="resetHealthImport()"]').click(); }), says: [['Import reset', '']], some: ['kt_hk_imported', 'kt_hk_last_sync'],
    asks: { title: 'Reset Apple Health import?', body: 'Forgets which workouts were imported or deleted, so the next import can bring them back, and removes unedited Apple Health runs. Runs you edited and imported activities stay in your log. Auto-log, readiness and background sync are switched off.', button: 'Reset', danger: true } },
  { id: 'history.1.restore', state: 'everyday', open: 'history', web: (app) => ev(app, () => { openRoutineArchiveModal(); document.querySelector('[onclick="restoreArchivedRoutine(1)"]').click(); }), says: [['Programme restored', '']], some: ['kt_routine', 'kt_routine_archive', 'kt_routine_backup'],
    asks: { title: 'Restore this programme?', body: 'Your current one will be archived.', button: 'Restore', danger: false } },
  { id: 'history.2.delete', state: 'everyday', open: 'history', web: (app) => ev(app, () => { openRoutineArchiveModal(); document.querySelector('[onclick="deleteArchivedRoutine(2)"]').click(); }), says: [], keys: ['kt_routine_archive'],
    asks: { title: 'Delete this programme?', body: 'This cannot be undone.', button: 'Delete', danger: true } },
  { id: 'errors.clear', state: 'undo-and-warnings', open: 'errors', web: (app) => ev(app, () => { openErrorLogSheet(); document.querySelector('[onclick="clearErrorLog()"]').click(); }), says: [['Error log cleared', '']], keys: { kt_err_log: null } },
  { id: 'copy.export', state: 'everyday', more: "P.TrovoStore.exportCopy = function () { return Promise.resolve({ shared: true, keys: 24 }); };", web: (app) => ev(app, () => { openStorageSheet(); document.querySelector('[onclick="_fpStoreExport()"]').click(); }), says: [['Native copy exported · 24 items', '']], keys: {} },
  { id: 'copy.switch', value: 'off', state: 'everyday', web: (app) => ev(app, () => { openStorageSheet(); document.querySelector('[onclick="toggleNativeCopy()"]').click(); }), says: [['Native copy off from the next start', '']], keys: {},
    asks: { title: 'Turn the native copy off?', body: 'From the next start the app runs on its own storage alone, as it did before. Nothing is deleted; turn it back on any time.', button: 'Turn off', danger: true } },
  { id: 'nativecoach.switch', value: 'off', state: 'everyday', web: (app) => ev(app, () => { openNativeChatSheet(); document.getElementById('fp-chat-switch').click(); }), says: [['Native Coach off', '']], keys: { kt_native_off: '1' } },
  { id: 'nativecoach.switch', value: 'on', state: 'coach-off', web: (app) => ev(app, () => { openNativeChatSheet(); document.getElementById('fp-chat-switch').click(); }), says: [['Native Coach on', '']], keys: { kt_native_off: null } },
  { id: 'nativecoach.check', state: 'everyday', web: (app) => ev(app, () => { openNativeChatSheet(); document.getElementById('fp-policy-check').click(); }), says: [], keys: {} },
  { id: 'bar.switch', value: 'off', state: 'everyday', web: (app) => ev(app, () => { openNativeTabsSheet(); document.getElementById('fp-tabs-switch').click(); }), says: [['Native tab bar off', '']], keys: {} },
  { id: 'bar.check', state: 'everyday', web: (app) => ev(app, () => { openNativeTabsSheet(); document.getElementById('fp-policy-check').click(); }), says: [], keys: {} },
  { id: 'day.mon.autoname.push', state: 'schedule', web: (app) => ev(app, () => { _schedPick(0); document.querySelector('.kt-sched-editor [onclick^="setDayName"]').click(); }), says: [], some: ['kt_routine'] },
];
for (let i = 0; i < ACTS.length; i++) {
  const a = ACTS[i];
  serial('act ' + (i + 1) + ': ' + a.id + (a.value !== undefined ? ' = ' + JSON.stringify(a.value) : '') + ' (' + a.state + ')', async () => {
    const go = async (web) => {
      const app = await open(a.state, { seed: a.seed, more: a.more, shell: web ? WEBSHELL : SHELL });
      try {
        if (a.more && /Filesystem/.test(a.more)) await ownBackup(app);   // the day's own backup is not the tap's
        await ev(app, () => { __said.length = 0; window.__files = []; });
        const was = await keep(app);
        if (web) await a.web(app);
        else {
          if (a.open) assert((await ev(app, (p) => _setPage([p]), a.open)).ok, 'the page ' + a.open);
          const r = await act1(app, a.id, a.value);
          assert(same(r, { ok: true }), 'the answer: ' + show(r));
        }
        await beat(app);
        const q = await question(app);
        if (a.asks) {
          assert(q, (web ? 'web' : 'native') + ': no question');
          Object.keys(a.asks).forEach((k) => assert(q[k] === a.asks[k], (web ? 'web' : 'native') + ' asks ' + JSON.stringify(q)));
          assert(same(changed(was, await keep(app)), {}), 'something was written before the answer');
          if (!web) {
            assert((await ev(app, (id) => _setRow(_settingsModel(1), id), a.id)).busy === true, 'the row is busy while its question is open');
            assert((await act1(app, a.id, a.value)).error === 'busy', 'a second press');
          }
          await reply(app, true);
          await beat(app, 120);
        } else assert(!q, 'a question nobody expected: ' + show(q));
        if (!web) await idle(app); else await beat(app, 80);
        const out = { wrote: changed(was, await keep(app)), said: await said(app), tab: await ev(app, () => currentTab), files: await ev(app, () => __files.length) };
        if (!web) await keyless(app, a.id);
        return out;
      } finally { await app.close(); }
    };
    const mine = await go(false), web = await go(true);
    assert(same(mine.said, a.says), 'said ' + show(mine.said) + ', want ' + show(a.says));
    assert(same(mine, web), 'the web row does otherwise:\n      native ' + show(mine).slice(0, 900) + '\n      web    ' + show(web).slice(0, 900));
    if (a.keys && !Array.isArray(a.keys)) assert(same(mine.wrote, a.keys), 'wrote ' + show(mine.wrote).slice(0, 600) + ', want ' + show(a.keys));
    if (Array.isArray(a.keys)) assert(same(Object.keys(mine.wrote).sort(), a.keys), 'wrote ' + Object.keys(mine.wrote));
    if (a.some) a.some.forEach((k) => assert(k in mine.wrote, 'did not write ' + k + ', only ' + Object.keys(mine.wrote)));
    if (a.wrote) Object.keys(a.wrote).forEach((k) => assert(mine.wrote[k] === a.wrote[k], k + ' is ' + show(mine.wrote[k]) + ' after it, want ' + show(a.wrote[k])));
    if (a.files !== undefined) assert(mine.files === a.files, mine.files + ' files written, want ' + a.files);
    assert(mine.tab === (a.tab || 'settings'), 'the tab after it: ' + mine.tab);
  });
}

serial('an equal value: ok, and nothing written, said or drawn, no undo point', async () => {
  await withState('schedule', async (app) => {
    const same0 = [['name.first', ' Mary Ann '], ['workout.weight', 'lb'], ['workout.distance', 'km'], ['workout.textsize', 'on'], ['workout.reminder', 'off'], ['rest.pick', '90'], ['theme.pick', 'heavyweight'],
      ['tabs.golf', 'off'], ['tabs.run', 'on'], ['day.mon.pick', 'Push'], ['day.mon.name.push', 'Chest + Back'], ['day.tue.name.legs2', ''], ['day.tue.name.legs2', 'Legs B'], ['day.wed.name.arms', 'arms'], ['native.switch', 'on'], ['bar.switch', 'on'], ['nativecoach.switch', 'on'], ['copy.switch', 'on'], ['health.write', 'off']];
    const was = await keep(app);
    await ev(app, () => { window.__drawn = 0; const r = window.render; window.render = function () { __drawn++; return r.apply(this, arguments); }; });
    for (const [id, v] of same0) {
      const r = await act1(app, id, v); await beat(app, 20);
      assert(same(r, { ok: true }), id + ': ' + show(r));
      const w = changed(was, await keep(app)), s = await said(app), n = await ev(app, () => __drawn);
      assert(same(w, {}) && !s.length && !n, id + ' = ' + v + ' wrote ' + show(w).slice(0, 200) + ', said ' + show(s) + ', drew ' + n);
    }
    assert(await ev(app, () => localStorage.getItem('kt_routine_backup')) === null, 'no undo point');
  });
});

serial('refusals: off, bad-args, stale; a day\'s name after its type changed; off the tab only words still land', async () => {
  await withState('schedule', async (app) => {
    const r = await ev(app, () => {
      const e = (x) => (x.ok ? 'ok' : x.error), out = {};
      _fp.shown.settings = false;
      out.off = [_setAct('workout.weight', 'kg'), _setOpen('about.how'), _setPage([]), _setKey('sk-ant-x'), _setRestore('{}')].map(e);
      out.early = [_setAct(3), _setAct('workout.weight', 4), _setOpen(null), _setKey(), _setRestore({}), _setPage('rest')].map(e);
      _fp.shown.settings = true;
      out.args = [_setAct('workout.textsize', 'yes'), _setAct('workout.textsize'), _setAct('workout.weight'), _setAct('name.first')].map(e);
      out.stale = [_setAct('nope'), _setAct('programme.restore'), _setAct('workout.weight', 'st'), _setAct('data.import'), _setAct('about.how'), _setAct('coach.key'), _setAct('coach.setkey', 'x'), _setAct('data.note'), _setAct('programme.schedule'),
        _setAct('day.mon.pick', 'Chess'), _setAct('day.mon.autoname.pull'), _setAct('day.xyz.name.push', 'A'), _setAct('day.mon.name.nope', 'A'), _setOpen('nope'), _setOpen('programme.new'), _setOpen('programme.history'), _setOpen('about.theme'), _setKey('sk-ant-x')].map(e);
      currentTab = 'log';
      out.away = [_setAct('workout.weight', 'kg'), _setAct('programme.new'), _setOpen('about.how'), _setAct('name.first', 'Mary Ann')].map(e);
      currentTab = 'settings';
      return out;
    });
    assert(r.off.every((x) => x === 'off'), 'not handed over: ' + r.off);
    assert(r.early.every((x) => x === 'bad-args'), 'wrong types come first: ' + r.early);
    assert(r.args.every((x) => x === 'bad-args'), 'a switch that is neither, a value missing: ' + r.args);
    assert(r.stale.every((x) => x === 'stale'), 'not offered now: ' + r.stale);
    assert(r.away.join() === 'stale,stale,stale,ok', 'another tab: ' + r.away);
    await beat(app);
    // typed for Legs B on Tuesday, then Tuesday became Pull: the name is still Legs B's
    assert((await act1(app, 'day.tue.pick', 'Pull')).ok, 'the pick'); await beat(app);
    assert((await act1(app, 'day.tue.name.legs2', 'Glutes')).ok, 'the name'); await beat(app);
    const names = await ev(app, () => lsGet('kt_routine').dayNames);
    assert(same(names, { Push: 'Chest + Back', Legs2: 'Glutes' }), 'the names: ' + show(names));
    // 24 characters of a day's name, 32 of the owner's, whole ones
    const fam = '\u{1F469}\u200D\u{1F467}';
    assert((await act1(app, 'name.first', fam.repeat(40))).ok, 'a long name'); await beat(app);
    assert(await ev(app, () => localStorage.getItem('kt_user_name')) === fam.repeat(32), 'cut at 32 whole characters');
  });
});

serial('a pick of the day already there takes no undo point, a new one takes one a visit', async () => {
  await withState('schedule', async (app) => {
    const back = () => ev(app, () => { const b = localStorage.getItem('kt_routine_backup'); return b ? JSON.parse(b).weeks[5].weekPlan.join() : null; });
    await act1(app, 'day.fri.pick', 'Run'); await beat(app);
    assert(await back() === null, 'the same day type');
    await act1(app, 'day.fri.pick', 'Rest'); await beat(app);
    await act1(app, 'day.sat.pick', 'Run'); await beat(app);
    assert(await back() === 'Push,Legs2,Arms,Cycling,Run,Rest,Zumba', 'the visit began here: ' + await back());
  });
});

serial('a question ended by no, by another tab, by another question or by the shell: its row is free again, one question at a time', async () => {
  for (const native of [false, true]) {
    await withState('everyday', async (app) => {
      const what = native ? 'asked by the iPhone' : 'asked by the page';
      await ev(app, (native) => { window._fpCovered = () => native; }, native);   // a question raised over a page sheet is the page's own
      const busy = () => ev(app, () => Object.keys(_setBusy).join());
      const was = await keep(app);
      await act1(app, 'coach.removekey'); await beat(app);
      assert(await busy() === 'coach.removekey' && (await question(app)).title === 'Disconnect API key?', what + ': open');
      const others = await ev(app, () => ['programme.new', 'programme.restore', 'coach.clearchat'].map((x) => _setAct(x).error).concat(_setRestore('{}').error, _setAct('workout.distance', 'km').ok));
      assert(others.join() === 'busy,busy,busy,busy,true', what + ': the other questions wait, a plain row does not: ' + others);
      await beat(app, 200);
      assert(await busy() === 'coach.removekey', what + ': still open, still busy');
      await reply(app, false); await beat(app, 250);
      assert(await busy() === '' && same(changed(was, await keep(app)), {}), what + ': no');
      await act1(app, 'coach.clearchat'); await beat(app);
      if (native) {
        await ev(app, () => { _fpConfirm({ title: 'Another?', confirmLabel: 'Yes', onConfirm() {} }); });
        await beat(app, 250);
        assert(await busy() === '', 'another question took its place');
        await act1(app, 'coach.removekey'); await beat(app);
        assert(await busy() === 'coach.removekey', 'asked again');
        await ev(app, () => { currentTab = 'log'; }); await beat(app, 250);
        assert(await busy() === '', 'the owner went to another tab: the shell closed it');
        await ev(app, () => { currentTab = 'settings'; });
      } else {
        await ev(app, () => { document.querySelector('.kt-close-sheet').click(); }); await beat(app, 250);
        assert(await busy() === '', 'a tap beside it');
      }
      assert((await act1(app, 'coach.removekey')).ok, what + ': free again');
    });
  }
  await withState('schedule', async (app) => {   // nothing to restore: said, not asked, not busy
    await ev(app, () => { lsSet('kt_routine_backup', Object.assign({}, lsGet('kt_routine'), { name: 'Before' })); });
    const r = await ev(app, () => { const x = _setAct('programme.restore'); lsDel('kt_routine_backup'); return x; }); await beat(app);
    assert(r.ok && same(await said(app), [['No previous programme saved', 'err']]) && await ev(app, () => !Object.keys(_setBusy).length), 'the backup went in between');
  });
});

const FILE = (o) => JSON.stringify(Object.assign({ kt_sessions: [{ id: 1, date: D(-3), type: 'Push', exercises: [] }, { id: 2, date: D(-2), type: 'Pull', exercises: [] }], kt_runs: [{ id: 3, date: D(-1), dist: 5, time: '25:00' }], _manifest: { exportedAt: D(-4), build: '20260101-1' } }, o));
serial('import: not JSON, no backup, the question, no, yes, busy meanwhile, as the web\'s own picker', async () => {
  await withState('everyday', async (app) => {
    const give = (t) => ev(app, (t) => _setRestore(t), t);
    const was = await keep(app);
    for (const [text, says] of [['not json', 'Import failed — invalid file'], ['{"a":1}', 'Import failed — not a Fitness Programmer backup'], ['null', 'Import failed — not a Fitness Programmer backup'], ['7', 'Import failed — not a Fitness Programmer backup']]) {
      assert((await give(text)).ok, 'answered first'); await beat(app);
      assert(same(await said(app), [[says, 'err']]) && !(await question(app)) && await ev(app, () => !Object.keys(_setBusy).length), text);
    }
    assert((await give(FILE())).ok, 'answered first');
    assert((await give(FILE())).error === 'busy', 'a second file while the first is read');
    await beat(app);
    const q = { title: 'Restore this backup?', body: '2 sessions and 1 runs will replace the data currently on this phone. Exported ' + SAY(D(-4)) + ' · build 20260101-1. You can undo this from Settings for 7 days.', button: 'Restore', danger: false };
    assert(same(await question(app), q), 'asks ' + show(await question(app)));
    assert((await give(FILE())).error === 'busy' && (await ev(app, () => _setRow(_settingsModel(1), 'data.import').busy)) === true, 'while the question is open');
    await reply(app, false); await beat(app, 250);
    assert(same(changed(was, await keep(app)), {}), 'no: nothing changed');
    assert((await give(FILE())).ok, 'again'); await beat(app);
    await reply(app, true); await beat(app, 120); await idle(app);
    assert(same(await said(app), [['Restored 2 data items', '']]), 'said');
    const mine = await keep(app);
    const web = await open('everyday', { shell: WEBSHELL });
    try {
      const [fc] = await Promise.all([web.page.waitForEvent('filechooser', { timeout: 10000 }), press(web, on('importData()'))]);
      await fc.setFiles({ name: 'b.json', mimeType: 'application/json', buffer: Buffer.from(FILE()) });
      await web.page.waitForFunction(() => document.querySelector('.kt-close-sheet'));
      assert(same(await question(web), q), 'the web asks ' + show(await question(web)));
      await reply(web, true); await beat(web, 120);
      const d = changed(mine, await keep(web));
      assert(same(d, {}), 'the web\'s restore leaves other data: ' + show(d).slice(0, 600));
    } finally { await web.close(); }
    const undo = await ev(app, () => _setRow(_settingsModel(1), 'data.undorestore'));
    assert(undo && undo.sub === 'Brings back what was here on ' + SAY(TODAY), 'the row to undo it: ' + show(undo));
  });
});

serial('slow rows: busy from the answer to the end, the model sent at both; the backup line stands meanwhile; the switch shows what was asked for', async () => {
  await withState('undo-and-warnings', async (app) => {
    await ev(app, () => { window.__sent = []; window._setPush = () => { const r = {}; ['data.backup', 'data.backupnow', 'data.export', 'workout.reminder', 'coach.usage'].forEach((id) => { const x = _setRow(_settingsModel(1), id); r[id] = x && [x.busy === true, x.on, x.value]; }); __sent.push(r); }; });
    const take = () => ev(app, () => __sent.splice(0));
    await ownBackup(app); await ev(app, () => { __said.length = 0; });
    assert((await act1(app, 'data.backupnow')).ok, 'answered at once');
    assert((await act1(app, 'data.backupnow')).error === 'busy', 'a second press');
    await beat(app);
    let s = await take();
    assert(s.length === 1 && s[0]['data.backupnow'][0] === true && s[0]['data.backup'][2] === 'Last · ' + SAY(D(-5)), 'busy, and the last date still stands: ' + show(s));
    await ev(app, () => { __write({}); }); await beat(app, 20); await ev(app, () => { __write({}); }); await idle(app);
    s = await take();
    assert(s.length === 1 && s[0]['data.backupnow'][0] === false && !s[0]['data.backup'][2], 'the end: ' + show(s));
    assert((await act1(app, 'data.export')).ok, 'export'); await beat(app);
    assert((await take())[0]['data.export'][0] === true, 'export is busy');
    await ev(app, () => { __fail({}); }); await idle(app);
    assert(same(await said(app), [['Backed up to Files › On My iPhone › Fitness Programmer › Supero', ''], ['Export failed — could not write the file', 'err']]) && (await take()).pop()['data.export'][0] === false, 'export ended');
    await act1(app, 'coach.usage.reset'); await beat(app);
    s = await take();
    assert(s.length === 1 && s[0]['coach.usage'] === null, 'a quick row sends the model once, after its work: ' + show(s));
    await act1(app, 'workout.distance', 'km'); await beat(app);
    assert((await take()).length === 1, 'an equal value sends it too');
  }, { more: FS('hold') });
  await withState('kg-miles-lime', async (app) => {
    const rem = () => ev(app, () => _setRow(_settingsModel(1), 'workout.reminder'));
    await act1(app, 'workout.reminder', 'on'); await beat(app);
    let r = await rem();
    assert(r.on === true && r.busy === true && / on training days$/.test(r.sub) && await ev(app, () => localStorage.getItem('kt_notif_daily')) === '0', 'while the iPhone asks: ' + show(r));
    assert((await act1(app, 'workout.reminder', 'off')).error === 'busy', 'busy meanwhile');
    await ev(app, () => { __allow('denied'); }); await idle(app);
    r = await rem();
    assert(r.on === false && !r.busy && r.sub === 'Off, rest timer alerts always on', 'refused: back to off: ' + show(r));
  }, { more: LN('prompt', 'hold') });
});

serial('the edges of the rules: the backup orange past 3 days, storage past 4 MB, Undo last restore for 7 days, a week past the end; a new rest is drawn; an unread status is asked for once; a yes that fails', async () => {
  await withState('everyday', async (app) => {
    const r = await ev(app, async (days) => {
      const id = (rows, x) => rows.filter((r) => r && r.id === x)[0] || null, MB4 = 4 * 1048576, out = {};
      const line = (d) => { localStorage.setItem('kt_last_autobackup', d); return id(_setData({ total: 9 }), 'data.backup').tone || ''; };
      out.backup = days.map(line);
      const near = (n) => { const x = id(_setData({ total: n }), 'data.storage'); return [x.tone || '', !!x.sub]; };
      out.storage = [near(MB4), near(MB4 + 1)];
      const undo = (ms) => { localStorage.setItem('kt_pre_restore', JSON.stringify({ at: Date.now() - ms, data: {} })); return !!id(_setData({ total: 9 }), 'data.undorestore'); };
      out.undo = [undo(7 * 86400000 - 60000), undo(7 * 86400000 + 60000)];
      localStorage.removeItem('kt_pre_restore');
      const n = getTotalWeeks(), was = currentWeek; currentWeek = n + 30;
      out.week = [_setRow(_settingsModel(1), 'programme.routines').value, _setRow(_settingsModel(1), 'name').sub, 'Week ' + n + ' of ' + n]; currentWeek = was;
      let drawn = 0; const rr = window.render; window.render = function () { drawn++; return rr.apply(this, arguments); };
      _setAct('rest.pick', '240'); await new Promise((d) => setTimeout(d, 40)); window.render = rr; out.drawn = drawn;
      const asks = [0, 0], a = [_fpStore.at, _fpChat.at], f = [window._fpStoreRefresh, window._fpChatRefresh];
      window._fpStoreRefresh = () => { asks[0]++; _fpStore.at = 1; }; window._fpChatRefresh = () => { asks[1]++; _fpChat.at = 1; };
      _settingsModel(1); await new Promise((d) => setTimeout(d, 20)); out.read = asks.slice();   // both read already: nothing asked
      _fpStore.at = _fpChat.at = 0; _settingsModel(1); _settingsModel(1); await new Promise((d) => setTimeout(d, 20)); _settingsModel(1); await new Promise((d) => setTimeout(d, 20));
      out.asks = asks; _fpStore.at = a[0]; _fpChat.at = a[1]; window._fpStoreRefresh = f[0]; window._fpChatRefresh = f[1];
      return out;
    }, [D(-3), D(-4)]);
    assert(same(r.backup, ['', 'orange']), 'the last backup 3 and 4 days ago: ' + show(r.backup));
    assert(same(r.storage, [['', false], ['orange', true]]), '4 MB and a byte more: ' + show(r.storage));
    assert(same(r.undo, [true, false]), 'a minute before and after 7 days: ' + show(r.undo));
    assert(r.week[0] === r.week[2] && r.week[1].indexOf(r.week[2]) === 0, 'thirty weeks past the end: ' + show(r.week));
    assert(r.drawn === 1, 'the page drawn again after a new rest: ' + r.drawn);
    assert(same(r.read, [0, 0]) && same(r.asks, [1, 1]), 'the two statuses asked for once each: ' + show([r.read, r.asks]));
    await ev(app, () => { localStorage.removeItem('kt_err_log'); window.clearCoachHistory = () => { throw new TypeError('quoting a chat'); }; });
    assert((await act1(app, 'coach.clearchat')).ok, 'asked'); await beat(app);
    assert((await question(app)).title === 'Clear chat history?', 'the question'); await reply(app, true); await idle(app);
    const log = await ev(app, () => localStorage.getItem('kt_err_log') || '');
    assert(/settings: coach\.clearchat failed \(TypeError\)/.test(log) && !/quoting/.test(log), 'the row is free and the log names it: ' + log.slice(0, 300));
  });
});

serial('a day\'s name saved half typed (the app was left) and then whole is one restore point a visit; a row that is gone goes from the iPhone at the first press', async () => {
  await withState('schedule', async (app) => {
    const r = await ev(app, async () => {
      const w = (ms) => new Promise((d) => setTimeout(d, ms)), names = (k) => (JSON.parse(localStorage.getItem(k) || '{}').dayNames || {}).Push, out = {};
      out.was = names('kt_routine');
      _setAct('day.mon.name.push', 'Che'); await w(30); _setAct('day.mon.name.push', 'Chest day'); await w(30);
      out.now = names('kt_routine'); out.back = names('kt_routine_backup');
      switchTab('log'); await w(30); switchTab('settings'); await w(30);
      _setAct('day.mon.name.push', 'Bench day'); await w(30); out.next = names('kt_routine_backup');
      return out;
    });
    assert(same(r, { was: 'Chest + Back', now: 'Chest day', back: 'Chest + Back', next: 'Chest day' }), 'Restore previous brings back ' + show(r));
  });
  await withState('undo-and-warnings', async (app) => {
    const r = await ev(app, async () => {
      const w = (ms) => new Promise((d) => setTimeout(d, ms)), has = () => __fpShell.calls.filter((c) => c[0] === 'model' && c[1].screen === 'settings').map((c) => !!_setRow(JSON.parse(c[1].json), 'data.undorestore')).pop();
      await w(80); const out = { first: has() }, s = JSON.parse(localStorage.getItem('kt_pre_restore'));
      s.at = Date.now() - 7 * 86400000 - 1000; localStorage.setItem('kt_pre_restore', JSON.stringify(s));
      const n = __fpShell.calls.length; out.said = (await FPScreens.call('settings.act', { id: 'data.undorestore' })).error; await w(120); out.after = has();
      const k = __fpShell.calls.length; out.again = _setOpen('no.such.row').error; await w(120); out.more = __fpShell.calls.slice(k).filter((c) => c[0] === 'model').length;
      return Object.assign(out, { sent: __fpShell.calls.slice(n, k).filter((c) => c[0] === 'model' && c[1].screen === 'settings').length });
    });
    assert(same(r, { first: true, said: 'stale', after: false, again: 'stale', more: 0, sent: 1 }), 'a row that ran out: ' + show(r));
  });
});

serial('presses the page had no time for: off and on again in one turn asks the iPhone once, two web rows in one turn open one screen', async () => {
  await withState('everyday', async (app) => {
    const both = await ev(app, () => [_setAct('workout.reminder', 'off'), _setAct('workout.reminder', 'on')]);
    assert(same(both, [{ ok: true }, { ok: true }]), 'both taken: ' + show(both));
    await beat(app);
    const r = await ev(app, () => _setRow(_settingsModel(1), 'workout.reminder'));
    assert(r.busy === true && r.on === true, 'the iPhone asks, so the row is busy: ' + show(r));
    assert((await act1(app, 'workout.reminder', 'on')).error === 'busy', 'a third press'); await beat(app);
    assert(await ev(app, () => __prompted) === 1, 'asked ' + await ev(app, () => __prompted) + ' times');
    await ev(app, () => { __allow('granted'); }); await idle(app);
    assert(await ev(app, () => localStorage.getItem('kt_notif_daily')) === '1' && (await said(app)).filter((t) => /^Reminders on/.test(t[0])).length === 1, 'on, said once');
  }, { more: LN('prompt', 'hold') });
  await withState('everyday', async (app) => {
    const r = await ev(app, async () => {
      const n = {}; ['openProfileSheet', 'openThemeSheet', 'openWorkflow'].forEach((f) => { const was = window[f]; n[f] = 0; window[f] = function () { n[f]++; return was.apply(this, arguments); }; });
      const three = [_setOpen('coach.profile'), _setOpen('coach.profile'), _setOpen('about.how')].map((x) => x.ok ? 'ok' : x.error);
      await new Promise((d) => setTimeout(d, 60));
      return { three, n, later: _setOpen('about.how').ok };
    });
    assert(same(r.three, ['ok', 'busy', 'busy']) && r.n.openProfileSheet === 1 && !r.n.openWorkflow && r.later === true, 'one screen a turn: ' + show(r));
  });
});

serial('a row whose work throws: the row is free, the model goes, the log names the row and never the words', async () => {
  await withState('empty', async (app) => {
    const canary = 'sk-ant-api03-CANARY-7f3a';
    const r = await ev(app, async (canary) => {
      const out = {}; window.__n = 0; window._setPush = () => { __n++; };
      window._pingApiKey = () => { throw new Error('bad header ' + canary); };
      out.empty = _setKey('  '); out.bad = _setKey('hello ' + canary); out.said = __said.splice(0);
      out.key = _setKey('  ' + canary + '\n'); out.twice = _setKey(canary);
      await new Promise((r) => setTimeout(r, 60));
      out.saved = localStorage.getItem('kt_apikey') === canary; out.said2 = __said.splice(0); out.again = _setKey(canary);
      out.log = localStorage.getItem('kt_err_log'); out.n = __n; out.busy = Object.keys(_setBusy);
      const m = _nativeJSON(_settingsModel(1)); out.leak = m.indexOf('CANARY') >= 0 || String(out.log).indexOf('CANARY') >= 0;
      return out;
    }, canary);
    assert(r.empty.error === 'invalid' && r.bad.error === 'invalid' && same(r.said, [['Enter a key first', 'err'], ['Invalid key — Anthropic keys start with sk-ant-', 'err']]), 'refused with a word: ' + show([r.empty, r.bad, r.said]));
    assert(r.key.ok && r.twice.error === 'stale' && r.saved && r.again.error === 'stale' && same(r.said2, [['API key saved', '']]), 'saved once: ' + show(r));
    assert(/settings: coach\.setkey failed \(Error\)/.test(r.log) && !r.leak && !r.busy.length && r.n >= 1, 'the throw: ' + show(r));
    await ev(app, () => { localStorage.removeItem('kt_err_log'); const set = Storage.prototype.setItem; Storage.prototype.setItem = function (k) { if (k === 'kt_unit_d') { const e = new Error('full of ' + 'words'); e.name = 'QuotaExceededError'; throw e; } return set.apply(this, arguments); }; });
    assert((await act1(app, 'workout.distance', 'mi')).ok, 'answered'); await beat(app);
    const full = await ev(app, () => ({ said: __said.splice(0), log: localStorage.getItem('kt_err_log'), d: _setRow(_settingsModel(1), 'workout.distance').chosen, busy: Object.keys(_setBusy).length }));
    assert(same(full.said, [["Couldn't save — storage full. Export your data.", 'err']]) && !/words/.test(full.log) && full.d === 'km' && !full.busy, 'a full phone: ' + show(full));
  });
});

serial('the switch of native Settings: this iPhone only, at once', async () => {
  await withState('everyday', async (app) => {
    const k = () => ev(app, () => localStorage.getItem('kt_native_settings_off'));
    await act1(app, 'native.switch', 'off'); await beat(app);
    assert(await k() === '1' && same(await said(app), [['Native Settings off', '']]), 'off');
    assert(same(await act1(app, 'native.switch', 'on'), { ok: false, error: 'off' }), 'not native any more: the way back is the web row\'s');
    await ev(app, () => { toggleNativeSettings(); }); await beat(app);
    assert(await k() === null && await ev(app, () => _fp.set.up && __fpShell.of('toast').map((t) => t.text).join()) === 'Native Settings on', 'on again');
  });
});

serial('a visit: each web row opens the screen it opens today', async () => {
  const OPENS = [['programme.routines', 'openRoutines()'], ['programme.library', 'openExLib()'], ['coach.profile', 'openProfileSheet()'], ['about.how', 'openWorkflow()'],
    ['about.privacy', 'openPrivacy()'], ['errors.copy', 'openErrorLogSheet()']];
  // what stands over the page now: the sheets by id, else How it works or the privacy page
  const over = (app) => ev(app, () => {
    const up = [...document.body.children].filter((e) => e.id && /overlay|modal|sheet/i.test(e.id + ' ' + e.className) && getComputedStyle(e).display !== 'none').map((e) => e.id);
    ['wf-view', 'pp-view'].forEach((id) => { const e = document.getElementById(id); if (e && getComputedStyle(e).display !== 'none') up.push(id); });
    return up.sort().join();
  });
  const clear = (app) => ev(app, () => { ['wf-view', 'pp-view'].forEach((id) => { document.getElementById(id).style.display = 'none'; }); [...document.body.children].forEach((e) => { if (e.id && /overlay|modal|sheet/i.test(e.id + ' ' + e.className) && !/wf-view|pp-view/.test(e.id)) e.remove(); }); document.body.style.overflow = ''; });
  // and on a shell that draws no pages, the six sheets that are pages of the list elsewhere
  const NOPAGES = [['programme.history', 'openRoutineArchiveModal()'], ['data.health', 'openHealthSettings()'], ['about.copy', 'openStorageSheet()'], ['about.coach', 'openNativeChatSheet()'],
    ['about.bar', 'openNativeTabsSheet()'], ['about.errors', 'openErrorLogSheet()']];
  const got = {}, want = {};
  await withState('everyday', async (app) => {
    const base = await over(app); assert(base === '', 'nothing over the page at first: ' + base);
    await ev(app, () => { __FP_SHELL.settings = { kinds: ['action', 'choice', 'info', 'note', 'secret', 'text', 'toggle', 'web'] }; });
    for (const [id] of NOPAGES) { const r = await ev(app, (id) => _setOpen(id), id); assert(r.ok, id + ' without pages: ' + show(r)); await beat(app); got[id] = await over(app); await clear(app); }
    await ev(app, () => { delete __FP_SHELL.settings; });
    for (const [id] of NOPAGES) { const r = await ev(app, (id) => _setOpen(id), id); assert(r.error === 'stale', id + ' is a page here: ' + show(r)); }
    for (const [id] of OPENS) { const r = await ev(app, (id) => { if (id === 'errors.copy') { _trapErr('one'); _setPath = ['errors']; } return _setOpen(id); }, id); assert(r.ok, id + ': ' + show(r)); await beat(app); got[id] = await over(app); await clear(app); }
  });
  const app = await open('everyday', { shell: WEBSHELL });
  try { for (const [id, h] of OPENS.concat(NOPAGES)) { await press(app, on(h)); await beat(app); want[id] = await over(app); await clear(app); } } finally { await app.close(); }
  OPENS.concat(NOPAGES).forEach(([id]) => assert(got[id] && got[id] === want[id], id + ' opens ' + got[id] + ', the web ' + want[id]));
  await withState('schedule', async (app) => {
    assert((await ev(app, () => _setOpen('day.wed.build.arms'))).ok, 'Build it'); await beat(app);
    assert(await over(app) === 'buildDayOverlay', 'Build it opens ' + await over(app));
    assert((await ev(app, () => _setOpen('day.mon.build.push'))).error === 'stale', 'not for a day with exercises');
  });
  await withState('empty', async (app) => { assert((await ev(app, () => _setOpen('programme.routines'))).ok, 'Routines'); await beat(app); assert(await over(app), 'without a programme it opens the week ladder\'s empty screen'); });
});

serial('the fixtures FPCore reads are what the page builds now', async () => {
  const bad = await require('../golden/dump-settings').drift();
  assert(!bad.length, 'other models for ' + bad.join(', ') + ' (node tests/golden/dump-settings.js writes them)');
});
