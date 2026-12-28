"""Native Progress' drills (build 66): what the owner is left with when something ends, turns off or is pressed twice while
the Progress tab is the iPhone's own screen, and Settings beside it. All on the tab root but the last, on the bundled page,
offline; the logs are the drill's own (SEED_JS: four workouts, one of them 40 days back so that there is a month to go
back to, each with the working weight it set, two runs, week 3 of the seed's programme). What is stored comes back as a
sum and a length for each key (DATA_JS), so no lift, figure or log stands in a probe log.

Three words the checks use, as Settings' drills do (d_settings.py). The SCREEN in front: Progress selected and native, no
visit, the iPhone's screen drawn with the pages the drill opened (by kind: `lift`, `week`), the web view hidden under it,
the bar shown (down while a day's card is up); `drawn` counts the blocks the store holds for it, so what they look like is
for progress-routes.py's shots and for whoever looks at the drill's. A VISIT: one of the page's own sheets over it (a log's editor), the web view
shown and see-through, the bar down. The page's own Progress (WEB): the web view shown and nothing see-through any more
(html.fp-under), and #screen holding the web tab itself, not the stand-in that lies under the native one (`hollow`).

  prg-wckill    the WebContent killed with a lift's page open, and again during a visit from an editor: the page of the
                screen and its place stay on the glass at every frame from the kill until the next document has taken over
                (`watchTabs`), the bar comes back, no state since either kill shows the web's Progress, and the next taps
                work (Back, another page, a visit that opens and closes)
  prg-policy    the policy file's screens.progress "off" with a page open: WEB at once, Settings, the bar and the Coach
                untouched, About says the policy file did it (nothing to reset); "on" again counts from the next document
  prg-both      both native tabs taken away at once, by the policy file and by the bar's own switch, once with Progress
                and once with Settings in front: the page's own tab stands there, and the web view has its plain ground back
                only once the page had drawn that tab (the root frame by frame, `watchTabs`, against the page's frames);
                the switch on again brings both back at the launch after
  prg-tabs      Progress with a page open and scrolled, Settings, Log, the Coach, the chat and its Back, and Progress again:
                the page, its place and the month under it kept, each tab the one asked for (Log the iPhone's own screen
                from build 67, the page under it holding only its stand-in; the page's own before), one funnel run a tap,
                no question to the page failed
  prg-twice     a day pressed twice: one card. Delete pressed twice: its question is up and nothing is gone; its yes pressed
                twice, both taken to the app: it takes the first alone, one act, one log gone; Undo brings it back as it was
                stored
  prg-data      a run and a workout deleted, each moved (the card follows it), the programme's week: each with its Undo,
                every stored key equal to before but those the app moves by itself (OWN_KEYS); the workout is the newest of
                its lift and set its working weight, so its Undo has that to give back, and the record; a goal typed, refused
                when it is no weight, and typed back
  prg-marker    a crash marker of the screen left behind (presenting progress@...): the next launch shows the page's own
                Progress under the native bar, Settings and the Coach still native, About says why, once; Try native
                Progress again brings it back at the launch after
  prg-breaker   three progress.* questions in a row with no answer: native Progress alone goes off for this page build,
                About says it is paused; Try native Progress again brings it back at the next launch
  prg-classic   the classic root: there is no native Progress. The page's own draws under the page's own bar, the flag names
                no kinds, ShellProbe's steps are errors that do nothing, About says the native bar is off

SELF_TEST(case) (native-shell.py --self-test runs it): the readings of a made-up state that is right for each word above,
then one fault at a time, and each drill's own judging on made-up facts.
"""
import datetime
import os

import native_shell as shell
from native_shell import intent, js, mark, state, step, wait

S_KILL, S_POLICY, S_BOTH, S_TABS = 'prg-wckill', 'prg-policy', 'prg-both', 'prg-tabs'
S_TWICE, S_DATA, S_MARKER, S_BREAKER, S_CLASSIC = 'prg-twice', 'prg-data', 'prg-marker', 'prg-breaker', 'prg-classic'
ON_PROGRESS, ON_SETTINGS = ['-devNav', 'progress'], ['-devNav', 'settings']
CLOSE_JS = "document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); return true;"
RETRY_JS = "var b = document.getElementById('fp-prg-retry'); if (!b) return { clicked: false }; b.click(); return { clicked: true };"
BAR_FLIP_JS = "toggleNativeTabs(); return true;"
# The drill's own logs, days counted back from args.today (the host's day, which is the simulator's): every id is fixed.
SEED_JS = r"""
var d = function (n) { return addDays(args.today, -n); };
var lift = function (id, n, type, name, w, was) { var set = {}; set[name] = [was, w]; return { id: id, date: d(n), type: type, week: 3, note: '', prs: [],
  exercises: [{ name: name, sets: 2, reps: [6, 6], weight: w, weightLog: [w, w], rpe: 8 }], wSet: set }; };
var run = function (id, n, km, time) { return { id: id, date: d(n), distance: km, time: time, type: 'easy', note: '' }; };
var wd = (new Date(args.today + 'T12:00:00').getDay() + 6) % 7;
localStorage.setItem('kt_week_monday', d(wd)); lsSet('kt_week', 3); currentWeek = 3;
var ok = lsSet('kt_sessions', [lift(1700000000003, 2, 'Push', 'Bench Press', 160, 150), lift(1700000000002, 9, 'Legs', 'Back Squat', 200, 190),
  lift(1700000000001, 16, 'Push', 'Bench Press', 150, null), lift(1700000000000, 40, 'Legs', 'Back Squat', 190, null)]) !== false && lsSet('kt_runs', [run(1700000000005, 1, 5.2, '27:30'), run(1700000000004, 4, 8, '44:00')]) !== false;
['kt_sports', 'kt_bw'].forEach(function (k) { lsSet(k, []); });
lsSet('kt_bench_goal', 185); lsSet('kt_weights', { 'Bench Press': 160, 'Back Squat': 200 });
if (typeof recomputePRs === 'function') recomputePRs();
render();
return { ok: ok, week: currentWeek, started: _programmeStarted() };
"""
EDIT = 'edit:run:1700000000005:%s'
# Every value the page has stored, each as its length and a sum of it: equal or not is all the judging asks. OWN_KEYS are
# left out, which the app moves by itself, in its own time, whatever is pressed (the visit, the bridge's log, what the last
# automatic backup held), and the key, which is not read at all.
OWN_KEYS = ['kt_apikey', 'kt_last_open', 'kt_wch_log', 'kt_last_autobackup', 'kt_last_autobackup_hash']
DATA_JS = r"""
var o = {};
var sum = function (s) { for (var h = 5381, i = 0; i < s.length; i++) h = ((h * 33) ^ s.charCodeAt(i)) >>> 0; return s.length + ':' + h.toString(16); };
for (var i = 0; i < localStorage.length; i++) {
  var k = localStorage.key(i);
  if (args.own.indexOf(k) < 0 && k.indexOf('kt__store') !== 0) o[k] = sum(localStorage.getItem(k));
}
return { data: o, runs: (lsGet('kt_runs') || []).length };
"""
OWN_JS = r"""
return { under: document.documentElement.classList.contains('fp-under'), hollow: !!document.querySelector('#screen>.kt-fp-ph') };
"""
# The page's own frames from now on: an entry whenever what stands in #screen changes, one more once that frame is drawn
# (`through`: a timer's task, which runs after the frame's own layout and paint) and one at the second frame (n 1). A busy
# page draws its second frame late (25 Dec, a loaded Mac: 371 ms after the first), and its answer does not wait for it.
FRAMES_JS = r"""
var all = window.__prgFrames = [], last = '', n = 0;
var look = function () {
  var now = { tab: currentTab, under: document.documentElement.classList.contains('fp-under'), hollow: !!document.querySelector('#screen>.kt-fp-ph') };
  var key = JSON.stringify(now); n = key === last ? n + 1 : 0; last = key;
  if (n < 2) { now.n = n; now.wall = Date.now(); all.push(now); }
  if (!n) setTimeout(function () { if (key === last && window.__prgFrames === all) all.push(Object.assign({}, now, { through: true, wall: Date.now() })); }, 0);
  if (window.__prgFrames === all) requestAnimationFrame(look);
};
look(); return true;
"""
FRAMES_READ_JS = "var all = window.__prgFrames || []; window.__prgFrames = null; return { frames: all };"


# ── what a state shows ───────────────────────────────────────────────────────────────────────────────────────────────

def face(e, tab='progress'):
    """What the owner sees of a native tab at a state, read from the root, the tab's host and the page."""
    r, w, b, on = shell.root(e), shell.rweb(e), shell.rbar(e), shell.rtab(e, tab)
    own = (e or {}).get(tab) or {}
    return {'root': r.get('kind'), 'fell': (r.get('fellBack') or {}).get('why'), 'tab': r.get('selected'), 'mode': on.get('mode'),
            'visit': on.get('visit'), 'screen': shell.tab_host(e, tab).get('onScreen'), 'path': own.get('path'), 'card': own.get('card'),
            'drawn': len(own.get('blocks') or own.get('rows') or []), 'web': w.get('hidden') is False, 'clear': w.get('clear'), 'bar': b.get('hidden') is False,
            'pageTab': shell.page(e).get('tab'), 'sheets': shell.page(e).get('sheetsOpen') or 0,
            'marker': any(l.startswith('presenting %s@' % tab) for l in shell.screen_markers(e))}


def own(label):
    """Steps: a state where the page's own tab should stand, and whether the page is see-through or hollow there."""
    return [state(label), js('own ' + label, OWN_JS)]


def own_face(ev, label, tab='progress'):
    o = result(ev, 'own ' + label)
    return dict(face(ev.state(label), tab), under=o.get('under'), hollow=o.get('hollow'))


def on_tab(f, tab='progress'):
    return f['root'] == 'tabs' and f['fell'] is None and f['tab'] == tab and f['pageTab'] == tab


def is_screen(f, path=(), card=None, tab='progress'):
    """The SCREEN in front, with these pages open over it (by kind) and this card."""
    return on_tab(f, tab) and f['mode'] == 'native' and f['visit'] is False and f['screen'] is True and f['path'] == list(path) and f['card'] == card \
        and f['drawn'] > 0 and f['web'] is False and f['bar'] is (card is None) and f['sheets'] == 0 and f['marker'] is True


def is_visit(f, tab='progress'):
    return on_tab(f, tab) and f['mode'] == 'native' and f['visit'] is True and f['web'] is True and f['clear'] is True and f['bar'] is False \
        and f['sheets'] >= 1 and f['marker'] is False


def is_web(f, sheets=0, tab='progress'):
    return on_tab(f, tab) and f['mode'] == 'web' and f['visit'] is False and not f['screen'] and f['web'] is True and not f['clear'] \
        and f['bar'] is (sheets == 0) and f['sheets'] == sheets and f['marker'] is False and f.get('under') is False and f.get('hollow') is False


def is_classic(f, tab='progress'):
    return f['root'] == 'classic' and f['pageTab'] == tab and not f['mode'] and not f['screen'] and f['sheets'] == 0 \
        and f['marker'] is False and f.get('under') is False and f.get('hollow') is False


def is_fallen(f, tab='progress'):
    """The bar switched off: the page's own tab on a tab root that fell back."""
    return f['fell'] is not None and not f['screen'] and f['web'] is True and not f['clear'] and f['pageTab'] == tab and f['sheets'] == 0 \
        and f['marker'] is False and f.get('under') is False and f.get('hollow') is False


def log_stands(f, native):
    """The Log as a tab of the tour: the iPhone's own screen on a pass whose Log is native (build 67), the page then
    holding only its stand-in under it; else the page's own, on its plain ground."""
    if native:
        return is_screen(f, tab='log') and f.get('under') is True and f.get('hollow') is True
    return f['tab'] == 'log' and f['pageTab'] == 'log' and f['mode'] in (None, 'web') and f['web'] is True and not f['clear'] and f.get('under') is False and f.get('hollow') is False


def seed():
    return [js('seed', SEED_JS, today=datetime.date.today().isoformat()), wait(900), step('progress.wait', path=[], ms=8000)]


def seeded(c, s, ev):
    r = result(ev, 'seed')
    return c.rep.check(s, 'the drill\'s own logs are in place (four workouts, two runs, week 3 of the programme)',
                       r.get('ok') is True and r.get('week') == 3 and r.get('started') is True, r)


def data(label):
    return js(label, DATA_JS, own=OWN_KEYS)


def to_month(n):
    """From the month of today to the one with the day `n` days back: a press in the first days of a month, else nothing."""
    today = datetime.date.today()
    return [] if (today - datetime.timedelta(days=n)).month == today.month else press('month.back')


def press(what, path=None, value=None, ms=400):
    """A press, then (with `path`) the wait until these pages are the ones drawn."""
    return [step('progress.press', id=what, **({} if value is None else {'value': value}))] + (
        [step('progress.wait', path=list(path), ms=8000)] if path is not None else []) + [wait(ms)]


def visit():
    """A run's editor, the page's own sheet, over the screen."""
    day = (datetime.date.today() - datetime.timedelta(days=1)).isoformat()
    return [intent('edit', 'progress.open', id=EDIT % day), wait(1800)]


def from_card():
    """The same editor as the owner gets it: the run's day, and Edit on its card."""
    return [*to_month(1), *press('day:#last', ['day'], ms=600), step('progress.press', id='edit:run:#1'), wait(1800)]


def steps_of(ev):
    return [{k: x.get(k) for k in ('ev', 'id', 'kind', 'ok', 'ms', 'error') if k in x} for x in ev if str(x.get('ev')).startswith('progress.')]


def result(ev, label):
    r = (ev.first('js', label=label) or {}).get('result')
    return r if isinstance(r, dict) else {}


def failures(ev):
    """The intents that failed or found no page (an answer, a refusal included, is neither)."""
    return [(r.get('name'), r.get('outcome')) for r in shell.intents(ev) if str(r.get('outcome', '')).startswith('failed')]


def place(e):
    """Where the owner stands on the screen on top: how far down, and which month."""
    p = (e or {}).get('progress') or {}
    return {'y': p.get('y'), 'month': p.get('month')}


def about_prg(ev, label):
    ab = shell.about_of(ev, label)
    return {'sub': ab.get('prgSub'), 'retry': ab.get('prgRetry'), 'sheet': (ab.get('prgSheet') or '')[:300], 'status': shell.ab_screen(ab, 'progress')}


def offered(e):
    """The pieces the document is offered, says and gets: (the flag's, the hello's, the link's), each sorted."""
    return [sorted((shell.page(e).get('flag') or {}).get('screens') or []), sorted((shell.fp(e).get('hello') or {}).get('screens') or []),
            sorted(shell.shellst(e).get('negotiated') or [])]


def others_native(e):
    """The other two native tabs stay the iPhone's."""
    return shell.rtab(e, 'settings').get('mode') == 'native' and shell.rcoach(e).get('mode') == 'native'


# ── the page's process killed, with a page open and during a visit ───────────────────────────────────────────────────

def bared(events, visit, tab='progress'):
    """The frames from a kill on in which the owner saw anything but the native screen (`events`: the root's, `watchTabs`,
    its first look among them): the page where no `visit` was on, or the web view on its plain ground. None when nobody
    looked."""
    if not events:
        return None
    return [{k: e.get(k) for k in ('tab', 'native', 'page', 'ground', 't')} for e in events
            if e.get('tab') != tab or e.get('native') is not True or e.get('ground') is not False or (e.get('page') is not False and not visit)]


def around(ev, kill, until):
    """The root's frames from the watch before the `kill`th kill to the state `until`."""
    looks, end = ev.all('watchTabs'), (ev.state(until) or {}).get('t', 0)
    t0 = looks[kill].get('t', 9e9) if len(looks) > kill else 9e9
    return [e for e in ev.all('tabs') if t0 <= e.get('t', -1) <= end]


def scen_kill(c):
    s = S_KILL
    watch = step('watchTabs', ms=20000)
    ev = shell.shell_probe(c.sim, 'prg-wckill', [
        [wait(1500), *seed(), state('screen'), *press('lift:#1', ['lift']), step('progress.scroll', to='end'), wait(400), state('page'), mark('page'), watch, step('killWebContent')],
        [state('start'), wait(2500), state('after'), mark('after-kill'), step('progress.back'), step('progress.wait', path=[], ms=8000), wait(300), state('back'),
         *press('week', ['week']), state('other page'), *visit(), state('visit'), mark('visit'), watch, step('killWebContent')],
        [state('start 2'), wait(2500), state('after 2'), mark('after-kill-2'), step('progress.back'), step('progress.wait', path=[], ms=8000), *press('lift:#2', ['lift']), state('page 2'),
         step('progress.retap'), step('progress.wait', path=[], ms=8000), wait(300), *from_card(), state('visit 2'), mark('visit-over-card'), js('close', CLOSE_JS), wait(1500), state('closed'), mark('card-again'),
         step('progress.close'), step('progress.wait', path=[], ms=8000), wait(400), state('put away')]],
        args=ON_PROGRESS, timeout=200)
    names = ('screen', 'page', 'start', 'after', 'back', 'other page', 'visit', 'start 2', 'after 2', 'page 2', 'visit 2', 'closed', 'put away')
    f = {n: face(ev.state(n)) for n in names}
    seeded(c, s, ev)
    c.rep.check(s, 'before the first kill: the native screen, then a lift\'s page over it, scrolled to its end', is_screen(f['screen']) and is_screen(f['page'], ['lift']),
                {'screen': f['screen'], 'page': f['page'], 'steps': steps_of(ev)})
    boots = [shell.fp(ev.state(n)).get('boot') for n in ('page', 'after', 'after 2')]
    c.rep.check(s, 'each kill started a new document (three boots, the scene\'s third)', all(boots) and len(set(boots)) == 3
                and (shell.shellst(ev.state('after 2')).get('documents') or 0) >= 3, {'boots': boots, 'documents': shell.shellst(ev.state('after 2')).get('documents')})
    kill = (ev.first('killWebContent') or {}).get('t', 9e9)
    gone = [e.get('label') for e in ev.all('state') if e.get('t', 0) > kill and shell.rtab(e, 'progress').get('mode') != 'native']
    c.rep.check(s, 'killed with a page open: the page and its place stay on the glass, at the new document\'s start and once it is up',
                f['start']['path'] == ['lift'] and is_screen(f['after'], ['lift']) and place(ev.state('after')) == place(ev.state('page')) and not gone,
                {'start': f['start'], 'after': f['after'], 'place': [place(ev.state(n)) for n in ('page', 'start', 'after')], 'not native': gone})
    bare = {n: bared(around(ev, i, u), i == 1) for i, (n, u) in enumerate((('with a page open', 'after'), ('during a visit', 'after 2')))}
    c.rep.check(s, 'at every frame from each kill until the next document has taken over: the native screen, never the page\'s own Progress nor the plain ground',
                all(x == [] for x in bare.values()), {'bared': bare, 'frames': [len(around(ev, 0, 'after')), len(around(ev, 1, 'after 2'))]})
    c.rep.check(s, 'the next taps work: Back to the screen, and the programme\'s week from its pill', is_screen(f['back']) and is_screen(f['other page'], ['week']),
                {'back': f['back'], 'week': f['other page'], 'steps': steps_of(ev)})
    c.rep.check(s, 'killed during a visit (a run\'s editor over that page): the visit ends with the page, the bar is back, the same page in front',
                is_visit(f['visit']) and f['start 2']['mode'] == 'native' and is_screen(f['after 2'], ['week']), {n: f[n] for n in ('visit', 'start 2', 'after 2')})
    c.rep.check(s, 'the next taps work: another lift, the screen again by the tab, and a visit from a day\'s card that ends on the card', is_screen(f['page 2'], ['lift'])
                and is_visit(f['visit 2']) and f['visit 2']['card'] == 'day' and is_screen(f['closed'], card='day') and is_screen(f['put away']),
                {n: f[n] for n in ('page 2', 'visit 2', 'closed', 'put away')} | {'steps': steps_of(ev)})
    book = (shell.shellst(ev.state('closed')).get('book') or {}).get('screens')
    c.rep.check(s, 'nothing counted as a failure of the new documents', not failures(ev) and not book, {'failed': failures(ev), 'book': book})


# ── the policy file while a page is open ─────────────────────────────────────────────────────────────────────────────

def policy_file(c, **off):
    base = shell.policy_json(c, **off)
    c.sim.terminate()
    with open(c.sim.path('fp-policy.json'), 'w') as f:
        f.write(base)
    return base, ['-fpPolicyFile', 'fp-policy.json', '-fpPolicyEvery', '0']


def hook(text):
    return step('hook', name='policy', json=text)


def scen_policy(c):
    s = S_POLICY
    base, args = policy_file(c)
    ev = shell.shell_probe(c.sim, 'prg-policy', [
        [wait(1500), *seed(), *press('week', ['week']), state('page'), hook(shell.policy_json(c, progress='off')), wait(2200), *own('off'), mark('policy-off'),
         step('tapTab', tab='settings'), step('settings.wait', ms=8000), wait(400), state('settings'), *shell.about('prg', 'about'), mark('about'), js('close', CLOSE_JS), wait(900),
         step('tapTab', tab='coach'), wait(1200), state('coach'), step('tapTab', tab='progress'), wait(900), hook(base), wait(1200), *own('on again'), step('reload')],
        [wait(1500), step('progress.wait', ms=8000), state('next document'), mark('next-document')]], args=[*ON_PROGRESS, *args], timeout=170)
    seeded(c, s, ev)
    f = {n: face(ev.state(n)) for n in ('page', 'next document')} | {n: own_face(ev, n) for n in ('off', 'on again')}
    off, so = shell.fp(ev.state('off')).get('off') or {}, shell.intents(ev, 'screens.off')
    c.rep.check(s, 'screens.progress "off" with a page of it open: the page\'s own Progress at once (screens.off answered, "withdrawn"), the bar shown',
                is_screen(f['page'], ['week']) and is_web(f['off']) and off.get('progress') == 'withdrawn' and bool(so) and all(r.get('outcome') == 'done' for r in so),
                {'page': f['page'], 'off': f['off'], 'why': off, 'screens.off': [r.get('outcome') for r in so]})
    st, co = ev.state('settings'), ev.state('coach')
    c.rep.check(s, 'only Progress goes: Settings opens as the iPhone\'s list, the Coach tab stays native, nothing else is off', sorted(off) == ['progress']
                and is_screen(face(st, 'settings'), tab='settings') and shell.rcoach(co).get('mode') == 'native' and shell.root(co).get('selected') == 'coach',
                {'off': off, 'settings': face(st, 'settings'), 'coach': shell.rcoach(co)})
    a = about_prg(ev, 'about')
    c.rep.check(s, 'About > Native Progress says "%s", with nothing to reset' % shell.POLICY_LINE, a['sub'] == shell.POLICY_LINE and a['retry'] is False
                and a['status'].get('off') == 'policy', a)
    c.rep.check(s, '"on" again changes nothing in this document; the next one has the native screen again', is_web(f['on again'])
                and is_screen(f['next document']) and offered(ev.state('next document')) == [c.pieces] * 3,
                {'on again': f['on again'], 'next': f['next document'], 'pieces': offered(ev.state('next document'))})


# ── both native tabs taken away at once ──────────────────────────────────────────────────────────────────────────────

def too_soon(events, frames, tab):
    """The moments the web view had its plain ground (`events`: the root's, frame by frame) with the page not yet drawn as
    its own `tab`: no frame of it through before that moment (`frames`: the page's). None when the ground never came back."""
    came, was = [], False
    for e in events:
        if e.get('ground') and not was:
            came.append(e)
        was = bool(e.get('ground'))
    if not came:
        return None
    bad = []
    for e in came:
        so_far = [f for f in frames if f.get('wall', 9e15) <= e.get('wall', 0)]
        now = so_far[-1] if so_far else {}
        if e.get('tab') != tab or now.get('tab') != tab or now.get('under') is not False or now.get('hollow') is not False or not (now.get('n') or now.get('through')):
            bad.append({'root': {k: e.get(k) for k in ('tab', 'native', 'page', 'ground', 'bar', 'wall')}, 'page then': now})
    return bad


def both_off(c, s, ev, label, front, how):
    """The judging of one of prg-both's moments: `front` in front, both taken away `how`, the state `label` after it."""
    t0 = (ev.first('js', label='frames ' + label) or {}).get('t', 9e9)
    t1 = (ev.first('js', label='frames read ' + label) or {}).get('t', 0)
    seen = [e for e in ev.all('tabs') if t0 <= e.get('t', -1) <= t1]
    frames = result(ev, 'frames read ' + label).get('frames') or []
    f, bad = own_face(ev, label, front), too_soon(seen, frames, front)
    e = ev.state(label)
    left = {t: shell.rtab(e, t).get('mode') for t in ('progress', 'settings')}
    stands = is_web(f, tab=front) and left == {'progress': 'web', 'settings': 'web'} if how == 'policy' else is_fallen(f, front)
    c.rep.check(s, '%s in front, both taken away by %s: the page\'s own %s stands there' % (front.capitalize(), 'the policy file' if how == 'policy' else 'the bar\'s own switch',
                                                                                              front.capitalize()), stands, {'face': f, 'modes': left})
    c.rep.check(s, '%s in front, %s: the web view has its plain ground back only once the page had drawn that tab' % (front.capitalize(), how), bad == [],
                {'too soon': bad, 'root': seen[-6:], 'page': frames[-6:]})


def watched(label, act):
    return [js('frames ' + label, FRAMES_JS), step('watchTabs', ms=4000), wait(300), act, wait(2600), *own(label), js('frames read ' + label, FRAMES_READ_JS), mark('both-off-' + label)]


def scen_both(c):
    s = S_BOTH
    base, args = policy_file(c)
    gone = shell.policy_json(c, progress='off', settings='off')
    ev = shell.shell_probe(c.sim, 'prg-both-policy', [
        [wait(1500), *seed(), *press('week', ['week']), state('progress'), *watched('policy progress', hook(gone)), hook(base), wait(900), step('reload')],
        [wait(1500), step('progress.wait', ms=8000), step('tapTab', tab='settings'), step('settings.wait', ms=8000), wait(600), state('settings'), *watched('policy settings', hook(gone)),
         hook(base), wait(900)]], args=[*ON_PROGRESS, *args], timeout=170)
    seeded(c, s, ev)
    c.rep.check(s, 'each moment starts with the native tab in front', is_screen(face(ev.state('progress')), ['week']) and is_screen(face(ev.state('settings'), 'settings'), tab='settings'),
                {'progress': face(ev.state('progress')), 'settings': face(ev.state('settings'), 'settings'), 'steps': steps_of(ev)})
    both_off(c, s, ev, 'policy progress', 'progress', 'policy')
    both_off(c, s, ev, 'policy settings', 'settings', 'policy')
    for front, nav in (('progress', ON_PROGRESS), ('settings', ON_SETTINGS)):
        ev = shell.shell_probe(c.sim, 'prg-both-switch-' + front, [[wait(1500), step(front + '.wait', ms=8000), wait(600), state('up'), *watched('switch ' + front, js('off', BAR_FLIP_JS))]],
                               args=nav, timeout=120)
        c.rep.check(s, '%s: the native tab in front before the bar\'s switch' % front.capitalize(), is_screen(face(ev.state('up'), front), tab=front), face(ev.state('up'), front))
        both_off(c, s, ev, 'switch ' + front, front, 'switch')
        shell.shell_probe(c.sim, 'prg-both-on-' + front, [[wait(1500), js('sheet', "openNativeTabsSheet(); return true;"), wait(1500), js('on', BAR_FLIP_JS), wait(1500)]], args=nav)
    ev = shell.shell_probe(c.sim, 'prg-both-back', [[wait(1500), step('progress.wait', ms=8000), state('back'), step('tapTab', tab='settings'), step('settings.wait', ms=8000), wait(400), state('back 2')]],
                           args=ON_PROGRESS)
    b, b2 = face(ev.state('back')), face(ev.state('back 2'), 'settings')
    c.rep.check(s, 'the switch on again: the launch after has both native tabs again', is_screen(b) and is_screen(b2, tab='settings'), {'progress': b, 'settings': b2})


# ── every tab in turn ────────────────────────────────────────────────────────────────────────────────────────────────

def scen_tabs(c):
    s = S_TABS
    open_chat = [step('press', label='Open Chat', where='hub'), step('waitCoach', label='chat up', until='up', ms=8000), wait(1200)]
    ev = shell.shell_probe(c.sim, 'prg-tabs', [[
        wait(1500), *seed(), *shell.awake(), *press('month.back'), step('progress.scroll', to='end'), wait(300), state('screen'), *press('lift:#1', ['lift']), step('progress.scroll', to='end'), wait(300),
        state('page'), step('tapTab', tab='settings'), step('settings.wait', ms=8000), wait(400), state('settings'), step('tapTab', tab='log'), wait(1200), *own('log'),
        step('tapTab', tab='coach'), wait(1500), state('hub'), *open_chat, state('chat'), step('back'), step('waitCoach', label='down', until='down', ms=5000), wait(900), state('hub 2'),
        step('tapTab', tab='progress'), step('progress.wait', ms=8000), wait(400), state('page again'), mark('page-again'), step('progress.back'), step('progress.wait', path=[], ms=8000), wait(400),
        state('screen again'), step('tapTab', tab='log'), wait(1200), *own('log 2'), step('tapTab', tab='progress'), step('progress.wait', ms=8000), wait(400), state('from log')]],
        args=ON_PROGRESS, timeout=170)
    seeded(c, s, ev)
    f = {n: face(ev.state(n)) for n in ('screen', 'page', 'page again', 'screen again', 'from log')}
    at = {n: place(ev.state(n)) for n in f}
    c.rep.check(s, 'Settings is the iPhone\'s list, Log %s, the Coach the hub, the chat and the hub again' % (
                'the iPhone\'s own screen too, the page under it holding only its stand-in' if c.log else 'the page\'s own'),
                is_screen(face(ev.state('settings'), 'settings'), tab='settings')
                and all(log_stands(own_face(ev, n, 'log'), c.log) for n in ('log', 'log 2'))
                and [(shell.root(ev.state(n)).get('selected'), shell.rcoach(ev.state(n)).get('pushed')) for n in ('hub', 'chat', 'hub 2')] == [('coach', False), ('coach', True), ('coach', False)],
                {'settings': face(ev.state('settings'), 'settings'), 'log': own_face(ev, 'log', 'log'), 'log 2': own_face(ev, 'log 2', 'log'),
                 'coach': [shell.rcoach(ev.state(n)) for n in ('hub', 'chat', 'hub 2')]})
    c.rep.check(s, 'Progress again: the lift\'s page still open, where it was left', is_screen(f['page'], ['lift']) and is_screen(f['page again'], ['lift']) and at['page'] == at['page again']
                and type(at['page']['y']) in (int, float), {'before': f['page'], 'after': f['page again'], 'place': [at['page'], at['page again']]})
    c.rep.check(s, 'under it the screen at the month and the place it had, and again after Log', is_screen(f['screen']) and is_screen(f['screen again']) and is_screen(f['from log'])
                and at['screen'] == at['screen again'] == at['from log'] and at['screen']['month'] == -1, {'place': [at[n] for n in ('screen', 'screen again', 'from log')], 'steps': steps_of(ev)})
    taps = ev.all('tapTab')
    c.rep.check(s, 'one funnel run a tap, each to the tab it was on; no question to the page failed; no fallback', len(taps) == 6
                and all(t.get('activated') is True and [r.get('to') for r in t.get('runs') or []] == [t.get('tab')] for t in taps) and not failures(ev) and not ev.all('fellBack'),
                {'taps': [(t.get('tab'), t.get('activated'), [r.get('to') for r in t.get('runs') or []]) for t in taps], 'failed': failures(ev)})


# ── pressed twice ────────────────────────────────────────────────────────────────────────────────────────────────────

def differ(a, b):
    return sorted(k for k in set(a or {}) | set(b or {}) if (a or {}).get(k) != (b or {}).get(k))


def twice_checks(d):
    """The judging of prg-twice, on what its launch gave (`d`): [(what, ok, detail)]."""
    return [
        ('a day pressed twice brings up one card, read once', d['card'] == 'day' and d['reads'] == 1 and d['closed'] is None, {k: d[k] for k in ('card', 'reads', 'closed')}),
        ('Delete pressed twice: its question is up, and nothing is gone yet', d['ask'] == 'delete' and d['runsAsked'] == d['runs'], {k: d[k] for k in ('ask', 'runs', 'runsAsked')}),
        ('its yes pressed twice, and the app takes the first alone: one act, one log gone', d['answers'] == [True, False] and d['runsGone'] == d['runs'] - 1 and d['acts'] == 1,
         {k: d[k] for k in ('answers', 'runs', 'runsGone', 'acts')}),
        ('Undo brings it back as it was stored', bool(d['before']) and not differ(d['before'], d['undone']), {'differ': differ(d['before'], d['undone'])}),
    ]


def scen_twice(c):
    s = S_TWICE
    day, delete = [step('progress.press', id='day:#last')] * 2, step('progress.press', id='delete:run:#1')
    yes = step('progress.press', id='delete:run:#1', value='yes')
    ev = shell.shell_probe(c.sim, 'prg-twice', [[
        wait(1500), *seed(), *to_month(1), data('before'), *day, step('progress.wait', path=['day'], ms=8000), wait(600), state('card'), mark('one-card'), step('progress.close'), wait(900), state('closed'),
        step('progress.press', id='day:#last'), step('progress.wait', path=['day'], ms=8000), delete, delete, wait(600), state('asked'), data('asked'), mark('one-question'),
        yes, yes, wait(1500), data('gone'), state('gone'), step('undo'), wait(1500), data('undone'), state('undone')]], args=ON_PROGRESS, timeout=150)
    seeded(c, s, ev)
    card = ev.state('card') or {}
    reads = [r for r in shell.intents(ev, 'progress.read') if r.get('asked', 9e9) <= card.get('t', 0)]
    acts = shell.intents(ev, 'progress.act')
    d = {'card': (card.get('progress') or {}).get('card'), 'reads': len(reads), 'closed': ((ev.state('closed') or {}).get('progress') or {}).get('card'),
         'ask': ((ev.state('asked') or {}).get('progress') or {}).get('ask'), 'acts': len(acts),
         'answers': [x.get('ok') for x in ev.all('progress.press') if x.get('kind') == 'answer'], 'before': result(ev, 'before').get('data'), 'undone': result(ev, 'undone').get('data'),
         'runs': result(ev, 'before').get('runs') or 0, 'runsAsked': result(ev, 'asked').get('runs'), 'runsGone': result(ev, 'gone').get('runs')}
    for what, ok, detail in twice_checks(d):
        c.rep.check(s, what, ok, detail | {'steps': steps_of(ev)})
    f = {n: face(ev.state(n)) for n in ('card', 'closed', 'undone')}
    c.rep.check(s, 'the bar is down under the card and back once it is gone, the screen in front', is_screen(f['card'], card='day') and is_screen(f['closed'])
                and is_screen(f['undone']) and not failures(ev), f | {'failed': failures(ev)})


# ── what a press writes, and its Undo ────────────────────────────────────────────────────────────────────────────────

MOVES = (('delete run', 'run before', ['kt_runs']), ('move run', 'run before', ['kt_runs']), ('delete workout', 'workout before', ['kt_sessions', 'kt_weights', 'kt_prs']),
         ('move workout', 'workout before', ['kt_sessions', 'kt_weights']), ('week', 'goal before', ['kt_week']))


def data_checks(d):
    """The judging of prg-data on the readings (`before` of each launch, then each act's `<act>` and `<act> undone`):
    [(what, ok, detail)]."""
    out = []
    for act, first, keys in MOVES:
        did, back = differ(d[first], d[act]), differ(d[first], d[act + ' undone'])
        out.append(('%s: written (%s), and its Undo leaves every stored key as it was before' % (act, ', '.join(keys)),
                    bool(d[first]) and bool(d[act]) and set(keys) <= set(did) and bool(d[act + ' undone']) and not back, {'changed': did, 'after Undo': back, 'compared': len(d[first] or {})}))
    typed, wrong, back = differ(d['goal before'], d['goal']), differ(d['goal'], d['goal refused']), differ(d['goal before'], d['goal back'])
    out.append(('goal: a weight typed is written alone, words that are none change nothing, and the old one typed again is as before',
                bool(d['goal']) and typed == ['kt_bench_goal'] and bool(d['goal refused']) and not wrong and bool(d['goal back']) and not back, {'typed': typed, 'refused': wrong, 'back': back}))
    return out


def scen_data(c):
    s = S_DATA
    today = datetime.date.today()

    def back(n):
        return (today - datetime.timedelta(days=n)).isoformat()

    def reads(label, *steps):
        return [*steps, wait(1500), data(label), state(label)]

    def log(name, kind, n, to):
        """The log of `kind` on the day `n` days back: deleted, put back, moved to the day `to` back, put back."""
        def ask(what):
            return [step('progress.press', id='day:' + back(n)), step('progress.wait', path=['day'], ms=8000), wait(300), step('progress.press', id='%s:%s:#1' % (what, kind)), wait(300)]
        return [*to_month(n), data(name + ' before'),
                *ask('delete'), *reads('delete ' + name, step('progress.press', id='delete:%s:#1' % kind, value='yes')), *reads('delete %s undone' % name, step('undo')),
                *ask('move'), *reads('move ' + name, step('progress.press', id='move:%s:#1' % kind, value=back(to))), mark('moved-' + name), *reads('move %s undone' % name, step('undo'))]
    runs = shell.shell_probe(c.sim, 'prg-data', [[wait(1500), *seed(), *log('run', 'run', 1, 5)]], args=ON_PROGRESS, timeout=150)
    seeded(c, s, runs)
    # behind the lift's workout of 16 days ago, which then gives the working weight
    lifts = shell.shell_probe(c.sim, 'prg-data-2', [[wait(1500), step('progress.wait', path=[], ms=8000), *log('workout', 'session', 2, 20)]], args=ON_PROGRESS, timeout=150)
    rest = shell.shell_probe(c.sim, 'prg-data-3', [[
        wait(1500), step('progress.wait', path=[], ms=8000), data('goal before'), *press('goals', ['goals']), *reads('goal', step('progress.press', id='goal.bench', value='205')),
        *reads('goal refused', step('progress.press', id='goal.bench', value='heavy')), *reads('goal back', step('progress.press', id='goal.bench', value='185')), step('progress.back'),
        step('progress.wait', path=[], ms=8000), *press('week', ['week']), *reads('week', step('progress.press', id='week', value='4')), mark('week'), *reads('week undone', step('undo'))]],
        args=ON_PROGRESS, timeout=150)
    every = (runs, lifts, rest)
    d = {x.get('label'): x['result'].get('data') for ev in every for x in ev.all('js') if isinstance(x.get('result'), dict) and 'data' in x['result']}
    d = {k: d.get(k) for k in [x for act, first, _ in MOVES for x in (first, act, act + ' undone')] + ['goal', 'goal refused', 'goal back']}
    for what, ok, detail in data_checks(d):
        c.rep.check(s, what, ok, detail)
    moved = {'run': face(runs.state('move run')), 'workout': face(lifts.state('move workout'))}
    c.rep.check(s, 'the card follows the log it moved, to its new day', all(is_screen(f, card='day') for f in moved.values()), moved)
    empty = {n: face(ev.state(n)) for ev, name in ((runs, 'run'), (lifts, 'workout')) for n in ('delete ' + name, 'move %s undone' % name)}
    c.rep.check(s, 'a day left with nothing on it takes its card down (its one log deleted; the moved one put back)', all(is_screen(f) for f in empty.values()), empty)
    c.rep.check(s, 'every press found its control, and no question to the page failed', not [x for ev in every for x in steps_of(ev) if x.get('ok') is not True] and not [x for ev in every for x in failures(ev)],
                {'steps': [x for ev in every for x in steps_of(ev)], 'failed': [x for ev in every for x in failures(ev)]})


# ── off after a crash, or after three questions with no answer ───────────────────────────────────────────────────────

def off_launch(c, s, ev, label, line, off):
    """A launch with Progress off for this page build: the page's own under the native bar, every other piece there, and
    About saying why with Try native Progress again."""
    e = ev.state(label)
    f, rest = own_face(ev, label), c.left('progress')
    c.rep.check(s, 'only Progress is off: %s offered and negotiated, Settings and the Coach native, the page\'s own Progress under the native bar' % ', '.join(rest),
                is_web(f) and offered(e) == [rest] * 3 and others_native(e), {'face': f, 'pieces': offered(e), 'settings': shell.rtab(e, 'settings'), 'coach': shell.rcoach(e)})
    a = about_prg(ev, 'about')
    c.rep.check(s, 'About > Native Progress says "%s" and offers Try native Progress again' % line, a['sub'] == line and a['retry'] is True
                and a['status'].get('off') == off, a)


def try_again(c, s, name, line, verdicts=False):
    """About's Try native Progress again, then the launch after it."""
    ev = shell.shell_probe(c.sim, name + '-retry', [[wait(1500), *shell.about('prg', 'before'), js('retry', RETRY_JS), wait(1500), js('after', shell.ABOUT_READ_JS), js('close', CLOSE_JS), wait(900),
                                                    step('tapTab', tab='progress'), wait(1200), *own('retried'), mark('retried')]], args=ON_PROGRESS, verdicts=verdicts)
    resets = [x.get('screen') for x in shell.page_events(ev, 'reset')]
    b, a = about_prg(ev, 'before'), about_prg(ev, 'after')
    c.rep.check(s, 'Try native Progress again asks the shell to reset progress alone; the row says it is back from the next launch, and this one keeps the page\'s own',
                b['sub'] == line and result(ev, 'retry').get('clicked') is True and resets == ['progress'] and a['sub'] == shell.BACK_LINE and is_web(own_face(ev, 'retried')),
                {'before': b['sub'], 'after': a['sub'], 'resets': resets, 'face': own_face(ev, 'retried')})
    ev = shell.shell_probe(c.sim, name + '-back', [[wait(1500), step('progress.wait', ms=8000), state('back'), mark('back')]], args=ON_PROGRESS, verdicts=verdicts)
    e = ev.state('back')
    c.rep.check(s, 'the next launch has the native screen again', is_screen(face(e)) and offered(e) == [c.pieces] * 3 and not shell.trip_of(e, 'progress')
                and not shell.verdicts(e, c, 'progress'), {'face': face(e), 'pieces': offered(e)})


def scen_marker(c):
    s = S_MARKER
    shell.ensure_page(c)
    path, line = shell.plant(c, 'progress', s)
    ev = shell.shell_probe(c.sim, 'prg-marker', [[wait(1500), *own('marker'), mark('web-progress'), *shell.about('prg', 'about'), mark('about')]], args=ON_PROGRESS, verdicts=True)
    e, launch = ev.state('marker'), ev.first('launch') or {}
    vs = shell.verdicts(e, c, 'progress')
    c.rep.check(s, 'the marker is found once, gives one verdict for this shell and page build, and is removed', launch.get('markersFound') == [line] and len(vs) == 1
                and not os.path.exists(path), {'found': launch.get('markersFound'), 'verdicts': vs, 'file there': os.path.exists(path)})
    off_launch(c, s, ev, 'marker', shell.CRASH_LINE, 'crash')
    # the native Settings' marker is the runner's own leftover (About's sheet was a visit over it): gone before a launch that reads verdicts
    shell.clear_runner_markers(c, s, os.path.dirname(path))
    ev = shell.shell_probe(c.sim, 'prg-marker-2', [[wait(1500), *own('again')]], args=ON_PROGRESS, verdicts=True)
    e, launch = ev.state('again'), ev.first('launch') or {}
    c.rep.check(s, 'it acts once: no marker at the next launch, no second verdict, still the page\'s own Progress', launch.get('markersFound') == []
                and len(shell.verdicts(e, c, 'progress')) == 1 and is_web(own_face(ev, 'again')),
                {'found': launch.get('markersFound'), 'verdicts': shell.verdicts(e, c, 'progress'), 'face': own_face(ev, 'again')})
    try_again(c, s, 'prg-marker', shell.CRASH_LINE, verdicts=True)


def scen_breaker(c):
    s = S_BREAKER
    calls = [intent('question %d' % i, 'progress.act', id='probe.nothing') for i in (1, 2, 3)]   # an act no page knows: refused, whenever it is heard
    ev = shell.shell_probe(c.sim, 'prg-breaker', [[wait(1500), step('progress.wait', ms=8000), state('screen'), step('blockPage', ms=9000), wait(150), *calls, wait(7500), *own('tripped'), mark('tripped')]],
                           args=ON_PROGRESS, timeout=140)
    e = ev.state('tripped')
    outs = [(ev.first('intent-step', label='question %d' % i) or {}).get('outcome') for i in (1, 2, 3)]
    book = (shell.shellst(e).get('book') or {}).get('screens') or {}
    tripped = sorted(k for k, v in book.items() if (v or {}).get('trip'))
    off = shell.fp(e).get('off') or {}
    c.rep.check(s, 'three in a row turn off the native Progress alone (failures), for this page build', outs == ['failed timeout'] * 3 and tripped == ['progress']
                and (book['progress'].get('trip') or {}).get('reason') == 'failures' and book['progress'].get('pageBuild') == c.page and off == {'progress': 'failures'},
                {'outcomes': outs, 'book': book, 'off': off})
    c.rep.check(s, 'the page\'s own Progress stands there once the page answers again, under the native bar; Settings and the Coach stay native',
                is_screen(face(ev.state('screen'))) and is_web(own_face(ev, 'tripped')) and others_native(e), {'face': own_face(ev, 'tripped'), 'settings': shell.rtab(e, 'settings'), 'coach': shell.rcoach(e)})
    ev = shell.shell_probe(c.sim, 'prg-breaker-next', [[wait(1500), *own('next'), *shell.about('prg', 'about'), mark('about')]], args=ON_PROGRESS)
    off_launch(c, s, ev, 'next', shell.PAUSED_LINE, 'breaker')
    try_again(c, s, 'prg-breaker', shell.PAUSED_LINE)


# ── the classic root ─────────────────────────────────────────────────────────────────────────────────────────────────

STEPS = ('progress.press', 'progress.back', 'progress.retap', 'progress.scroll')


def scen_classic(c):
    s = S_CLASSIC
    ev = shell.shell_probe(c.sim, 'prg-classic', [[wait(1500), *own('progress'), mark('progress'), step('progress.press', id='week'), *[step(n) for n in STEPS[1:]],
                                                   step('progress.wait', ms=300), wait(600), *own('after steps'), *shell.about('prg', 'about'), state('about'), mark('about')]], args=ON_PROGRESS)
    e = ev.state('progress')
    flag = shell.page(e).get('flag') or {}
    c.rep.check(s, 'there is no native Progress: the page\'s own draws under the page\'s own bar; the flag names no kinds and no such piece', is_classic(own_face(ev, 'progress'))
                and shell.page(e).get('tabsDisplay') not in (None, 'none') and 'progress' not in flag and offered(e) == [c.pieces] * 3 and 'progress' not in c.pieces,
                {'face': own_face(ev, 'progress'), 'flag': sorted(flag), 'pieces': offered(e)})
    errs = {n: (ev.first(n) or {}).get('error') for n in STEPS + ('progress.wait',)}
    c.rep.check(s, 'the screen\'s steps are errors that do nothing', all(str(x).startswith('no tab root') for x in errs.values()) and is_classic(own_face(ev, 'after steps'))
                and not [r for r in shell.intents(ev) if str(r.get('name')).startswith('progress.')], {'errors': errs, 'face': own_face(ev, 'after steps')})
    line = shell.TABS_OS if c.os_major and c.os_major < 26 else shell.NEEDS_BAR
    a = about_prg(ev, 'about')
    c.rep.check(s, 'About > Native Progress says "%s", its sheet open over the page as ever, with nothing to press for it' % line,
                a['sub'] == line and a['retry'] is False and bool(a['sheet']), a)


# ── the judging, with no simulator ───────────────────────────────────────────────────────────────────────────────────

def SELF_TEST(case):
    base = {'root': 'tabs', 'fell': None, 'tab': 'progress', 'mode': 'native', 'visit': False, 'screen': True, 'path': [], 'card': None, 'drawn': 6, 'web': False,
            'clear': True, 'bar': True, 'pageTab': 'progress', 'sheets': 0, 'marker': True}
    visited = dict(base, visit=True, screen=False, web=True, bar=False, sheets=1, marker=False)
    web = dict(base, mode='web', screen=False, web=True, clear=False, drawn=0, marker=False, under=False, hollow=False)
    classic = dict(base, root='classic', tab=None, mode=None, visit=None, screen=None, path=None, drawn=0, web=False, clear=None, bar=False, marker=False, under=False, hollow=False)
    fallen = dict(web, fell='switch', mode='web', bar=False)
    wrong = {'root': 'classic', 'fell': 'switch', 'tab': 'settings', 'visit': None, 'drawn': 0, 'pageTab': 'log', 'path': ['lift'], 'card': 'day'}

    def other(good, k):
        if k == 'mode':
            return 'native' if good['mode'] == 'web' else 'web'
        if k == 'sheets':
            return 0 if good['sheets'] else 1
        return wrong[k] if k in wrong else not good[k]
    for word, fn, good, flips in (
            ('the SCREEN', is_screen, base, ('root', 'fell', 'tab', 'visit', 'drawn', 'pageTab', 'path', 'card', 'mode', 'screen', 'web', 'bar', 'sheets', 'marker')),
            ('a VISIT', is_visit, visited, ('root', 'fell', 'tab', 'visit', 'pageTab', 'mode', 'web', 'clear', 'bar', 'sheets', 'marker')),
            ('WEB', is_web, web, ('root', 'fell', 'tab', 'visit', 'pageTab', 'mode', 'screen', 'web', 'clear', 'bar', 'sheets', 'marker', 'under', 'hollow')),
            ('the bar switched off', is_fallen, fallen, ('pageTab', 'screen', 'web', 'clear', 'sheets', 'marker', 'under', 'hollow')),
            ('the classic root\'s Progress', is_classic, classic, ('root', 'pageTab', 'screen', 'sheets', 'marker', 'under', 'hollow'))):
        case('prg-*: a state that is right reads as %s' % word, fn(good) is True, good)
        let = [k for k in flips if fn(dict(good, **{k: 'tabs' if k == 'root' and good['root'] == 'classic' else other(good, k)}))]
        case('prg-*: %s with any one of %d fields wrong does not' % (word, len(flips)), not let, let)
    unread = [n for n, fn, good in (('WEB', is_web, web), ('classic', is_classic, classic), ('the bar switched off', is_fallen, fallen))
              for k in ('under', 'hollow') if fn(dict(good, **{k: None}))]
    case('prg-*: a page whose class or stand-in was not read is none of its words', not unread, unread)
    lg = dict(base, tab='log', pageTab='log', drawn=6, under=True, hollow=True)
    lw = dict(web, tab='log', pageTab='log')
    case('%s: the Log of the tour is the iPhone\'s own screen on a pass whose Log is native, the page\'s own on any other' % S_TABS,
         log_stands(lg, True) and log_stands(lw, False) and log_stands(dict(lw, mode=None), False))
    let = [k for k, v in (('mode', 'web'), ('screen', False), ('web', True), ('hollow', False), ('under', False), ('tab', 'progress'), ('drawn', 0), ('marker', False))
           if log_stands(dict(lg, **{k: v}), True)] + [k for k, v in (('mode', 'native'), ('web', False), ('clear', True), ('hollow', True), ('under', True), ('tab', 'progress'),
                                                                       ('pageTab', 'progress')) if log_stands(dict(lw, **{k: v}), False)]
    case('%s: the page\'s own Log where the native one is due, the native one where the page\'s is, or either with one field wrong, is not it' % S_TABS,
         not let and not log_stands(lw, True) and not log_stands(lg, False), let)
    case('prg-*: a card up: the bar down is right, the bar still there is not', is_screen(dict(base, card='day', bar=False), card='day') and not is_screen(dict(base, card='day'), card='day'))
    case('prg-*: a state that never came reads as none of them', not any(fn(face(None)) for fn in (is_screen, is_visit, is_web, is_classic, is_fallen)), face(None))

    # prg-both: the root's frames against the page's
    root = [{'tab': 'progress', 'native': True, 'page': False, 'ground': False, 'wall': 1000}, {'tab': 'progress', 'native': False, 'page': True, 'ground': True, 'wall': 1100}]
    under = {'tab': 'progress', 'under': True, 'hollow': True, 'n': 1, 'wall': 1000}
    drawn = [{'tab': 'progress', 'under': False, 'hollow': False, 'n': n, 'wall': 1050 + 16 * n} for n in (0, 1)]
    case('%s: the ground back after the page\'s second frame of its own tab is right' % S_BOTH, too_soon(root, [under, *drawn], 'progress') == [], too_soon(root, [under, *drawn], 'progress'))
    case('%s: and after its first one, once that is through' % S_BOTH, too_soon(root, [under, drawn[0], dict(drawn[0], through=True, wall=1090)], 'progress') == [])
    for what, ev, frames in (('before any frame of it', root, [under]), ('after one frame that is not through', root, [under, drawn[0]]),
                             ('with that frame through later', root, [under, drawn[0], dict(drawn[0], through=True, wall=1101)]),
                             ('with the frame drawn later', root, [under, drawn[0], dict(drawn[1], wall=1101)]),
                             ('while the page still held its stand-in', root, [under, *[dict(x, hollow=True) for x in drawn]]),
                             ('while the page was still see-through', root, [under, *[dict(x, under=True) for x in drawn]]),
                             ('on another tab', root, [under, *[dict(x, tab='log') for x in drawn]]),
                             ('back, gone and back too soon', root[1:] + [dict(root[0], wall=1200), dict(root[1], wall=1210)], [*drawn, dict(under, wall=1205)])):
        got = too_soon(ev, frames, 'progress')
        case('%s: the ground back %s is too soon' % (S_BOTH, what), bool(got) and len(got) == 1, got)
    case('%s: a ground that never came back is no pass' % S_BOTH, too_soon(root[:1], [under, *drawn], 'progress') is None)

    def judge(name, fn, good, faults):
        case('%s: a run that went right passes' % name, all(ok for _, ok, _ in fn(good)), [x for x in fn(good) if not x[1]])
        for k, v, i in faults:
            got = [ok for _, ok, _ in fn(dict(good, **{k: v}))]
            case('%s: %s = %r fails its own check alone' % (name, k, v), got == [n != i for n in range(len(got))], got)
    old = {'kt_runs': '5:a', 'kt_sessions': '9:b', 'kt_weights': '7:c', 'kt_prs': '6:d', 'kt_week': '1:3', 'kt_bench_goal': '3:e'}

    def but(**kw):
        return dict(old, **kw)
    less = but(kt_runs='3:f')
    judge(S_TWICE, twice_checks, {'card': 'day', 'reads': 1, 'closed': None, 'ask': 'delete', 'runs': 2, 'runsAsked': 2, 'runsGone': 1, 'answers': [True, False], 'acts': 1, 'before': old, 'undone': but()},
          (('card', None, 0), ('reads', 2, 0), ('closed', 'day', 0), ('ask', None, 1), ('runsAsked', 1, 1), ('runsGone', 0, 2), ('runsGone', 2, 2), ('acts', 2, 2), ('answers', [True, True], 2),
           ('answers', [True], 2), ('undone', less, 3), ('undone', None, 3)))
    good = {'run before': old, 'delete run': less, 'delete run undone': but(), 'move run': but(kt_runs='5:g'), 'move run undone': but(),
            'workout before': old, 'delete workout': but(kt_sessions='4:h', kt_weights='7:i', kt_prs='6:j'), 'delete workout undone': but(),
            'move workout': but(kt_sessions='9:k', kt_weights='7:i'), 'move workout undone': but(), 'goal before': old, 'week': but(kt_week='1:4'), 'week undone': but(),
            'goal': but(kt_bench_goal='3:l'), 'goal refused': but(kt_bench_goal='3:l'), 'goal back': but()}
    judge(S_DATA, data_checks, good, (('delete run', old, 0), ('delete run undone', less, 0), ('delete run undone', None, 0), ('delete run undone', but(kt_skips='9:m'), 0), ('move run', None, 1),
                                      ('move run undone', but(kt_streak_days='2:n'), 1), ('delete workout', but(kt_sessions='4:h', kt_prs='6:j'), 2), ('delete workout undone', but(kt_prs='6:j'), 2),
                                      ('move workout undone', but(kt_weights='7:i'), 3), ('week', old, 4), ('week undone', but(kt_week='1:4'), 4), ('goal', old, 5),
                                      ('goal', but(kt_bench_goal='3:l', kt_week='1:4'), 5), ('goal refused', but(kt_bench_goal='1:o'), 5), ('goal back', but(kt_bench_goal='3:l'), 5)))

    # prg-wckill: the frames from a kill on
    on = {'tab': 'progress', 'native': True, 'page': False, 'ground': False}
    over = dict(on, page=True)
    case('%s: the native screen from the kill on is right, and so is a visit that ends with its page' % S_KILL, bared([on], False) == [] and bared([over, on], True) == [])
    for what, frames, visit in (('the page in between', [on, dict(on, native=False, page=True, ground=True), on], False), ('the page over the list with no visit', [on, over], False),
                                ('its plain ground at the end of a visit', [over, dict(over, ground=True), on], True), ('the web tab after a visit', [over, dict(on, native=False, page=True)], True),
                                ('another tab', [dict(on, tab='log')], False)):
        case('%s: %s is found' % (S_KILL, what), len(bared(frames, visit) or []) == 1, bared(frames, visit))
    case('%s: with no frame seen nothing is right' % S_KILL, bared([], False) is None)


SCENARIOS = [
    (S_KILL, scen_kill, 80, False, {'roots': 'tabs'}),
    (S_POLICY, scen_policy, 81, False, {'roots': 'tabs'}),
    (S_BOTH, scen_both, 82, False, {'roots': 'tabs'}),
    (S_TABS, scen_tabs, 83, False, {'roots': 'tabs'}),
    (S_TWICE, scen_twice, 84, False, {'roots': 'tabs'}),
    (S_DATA, scen_data, 85, False, {'roots': 'tabs'}),
    (S_MARKER, scen_marker, 86, False, {'roots': 'tabs'}),
    (S_BREAKER, scen_breaker, 87, False, {'roots': 'tabs'}),
    (S_CLASSIC, scen_classic, 88, False, {'roots': 'classic'}),
]
