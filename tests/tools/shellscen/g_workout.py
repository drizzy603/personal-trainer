"""The native workout's drills (build 68): what the owner is left with in the middle of a workout when something ends, turns
off, is pressed twice, comes by a link or takes longer than it should. All on the tab root but the last, on the bundled
page, offline, with the plan and the logs of the Log's drills (f_log.py's SEED_JS: week 3, today a lift day of the pass's
programme). What is stored comes back as sums and counts, so no exercise, load or name stands in a probe log.

The words of the checks. FULL: Log selected, the native workout over all of the screen, the bar down, the web view hidden
under it, no sheet over it, its crash mark on disk and the Log's gone. SMALL: its bar over the tab bar on the tab named,
the tab bar up, no crash mark of the workout's. A SHEET: FULL with one of the workout's own sheets standing (`kind`). A
VISIT: one of the page's sheets over FULL, no crash mark. The DECK: the page's own workout screen in the Log's slot, the
bar up (f_log.py's WORKOUT: what stands there when the native one is off). The LOG: the native Log with no workout over it
(f_log.py's SCREEN). In each the page has the same workout open with the same number of sets done as the glass says.

  wkt-wckill    the page's process killed in the middle: full in a rest, small on another tab, with the correction's sheet
                up, with the question of Finish open, with a sheet of the page's over it. The glass stays, frame by frame,
                until the next document has taken it over: the same size, the same sets, the rest still running; a question
                of the gone document is gone with it; the next presses work; the workout is filed once, whole
  wkt-instant   killed in the very moment of a press (0, 60 and 250 ms after it): afterwards the glass and the page say the
                same number of sets, the set is there once or not at all, and the next press logs the next one
  wkt-policy    screens.workout "off" in the policy file with the workout full, with a sheet up and small on another tab: the
                DECK at once with the same sets, nothing of the native one left on the glass, the native Log untouched; "on"
                again: the next document has the native one again, waiting, and Resume goes on with it
  wkt-switch    this iPhone's switch (About > Native workout): off, the DECK at once; on, the SMALL bar at once, the same sets
  wkt-twice     double taps: Start (one workout, no overview), Log set (one set, and the rest not skipped), Finish (one
                question, one yes, one log), Done (the LOG, nothing opened there), Discard and its Undo (the same bytes back)
  wkt-marker    a crash marker of the workout left behind: the next launch has the native Log with every other piece, START
                opens the page's overview, About says why; Try the native workout again brings it back at the launch after
  wkt-breaker   three workout.* questions with no answer: the native workout alone goes off, the DECK stands there with the
                same sets once the page answers again
  wkt-links     trovo://start with a workout left under way (cold: FULL, going on with it; warm, small on another tab: FULL)
                and with none (FULL, the day's own, nothing done); trovo://share over a workout (the Coach in front, the
                workout SMALL over the bar, nothing lost)
  wkt-away      another app in front while a rest runs out: no crash mark on disk meanwhile, the next set up on the way back
                with no "Go" standing, the rest's screen kept awake again
  wkt-busy      a page that answers nothing for 3 s and for 9 s: the press is held, a second one does nothing, the set is
                logged once when it answers; past the shell's own wait it says so, and a press made again logs no second set
  wkt-classic   the classic root: no native workout. The probe's steps are errors that do nothing, About says the bar is off

SELF_TEST(case) (native-shell.py --self-test runs it): a made-up state that is right for each word above, then one fault at
a time.
"""
import importlib.util
import os
import sys
import time

import native_shell as shell
from native_shell import intent, js, mark, state, step, wait


def _module(name, base):
    m = sys.modules.get(name)
    if m is None:   # loaded by itself
        spec = importlib.util.spec_from_file_location(name, os.path.join(os.path.dirname(os.path.abspath(__file__)), base))
        m = importlib.util.module_from_spec(spec)
        sys.modules[name] = m
        spec.loader.exec_module(m)
    return m


prg = _module('shellscen_e_progress', 'e_progress.py')
lg = _module('shellscen_f_log', 'f_log.py')

S_KILL, S_INSTANT, S_POLICY, S_SWITCH, S_TWICE = 'wkt-wckill', 'wkt-instant', 'wkt-policy', 'wkt-switch', 'wkt-twice'
S_MARKER, S_BREAKER, S_LINKS, S_AWAY, S_BUSY, S_CLASSIC = 'wkt-marker', 'wkt-breaker', 'wkt-links', 'wkt-away', 'wkt-busy', 'wkt-classic'

# What only the page knows: whether its workout is open, how many sets are done in it and in its draft, whether a rest runs.
OWN_JS = r"""
var el = document.getElementById('runner-root'), n = 0, draft = null;
var count = function (o) { var k = 0; Object.keys(o || {}).forEach(function (x) { k += Array.isArray(o[x]) ? o[x].length : Number(o[x]) || 0; }); return k; };
try { draft = JSON.parse(localStorage.getItem('kt_runner_draft') || 'null'); } catch (e) {}
if (typeof runnerSession !== 'undefined' && runnerSession) runnerSession.exercises.forEach(function (ex) { n += Math.max(0, ex.sets - _runnerTodo(ex)); });
return { open: typeof runnerOpen !== 'undefined' && !!runnerOpen, layer: !!(el && el.style.display === 'block'), sets: n,
  resting: typeof runnerResting !== 'undefined' && !!runnerResting, under: document.documentElement.classList.contains('fp-under'),
  waiting: typeof _runnerInProgress === 'function' && !!_runnerInProgress() && !runnerOpen, draft: !!draft,
  filed: (lsGet('kt_sessions') || []).filter(function (s) { return s.date === todayISO(); }).map(function (s) { var k = 0; s.exercises.forEach(function (e) { k += Array.isArray(e.reps) ? e.reps.length : Number(e.sets) || 0; }); return k; }),
  key: localStorage.getItem('kt_native_workout_off') };
"""
SHORT_JS = "runnerAddRest(-600); return { left: Math.round((runnerRestEndsAt - Date.now()) / 1000) };"    # a rest cut to its last five seconds
SWITCH_JS = "_fpTabSwitch('workout', args.on); return { key: localStorage.getItem('kt_native_workout_off') };"
SET_JS = "if (!runnerOpen) return { open: false }; if (runnerResting) runnerSkipRest(); runnerCompleteSet(); return { open: true };"   # the deck's own Log set
RETRY_JS = "var b = document.getElementById('fp-wk-retry'); if (!b) return { clicked: false }; b.click(); return { clicked: true };"
TAB_JS = "switchTab(args.tab); return true;"
WATCH = step('watchTabs', ms=20000)
KILL = step('killWebContent')
PIECE = 'workout'


# ── what a state shows ───────────────────────────────────────────────────────────────────────────────────────────────

def face(e):
    """What the owner sees of a workout at a state."""
    own = (e or {}).get('workout') or {}
    store = own.get('store') or {}
    m = store.get('model') or {}
    r, w, b = shell.root(e), shell.rweb(e), shell.rbar(e)
    marks = shell.screen_markers(e)
    return {'root': r.get('kind'), 'fell': (r.get('fellBack') or {}).get('why'), 'tab': r.get('selected'), 'pageTab': shell.page(e).get('tab'),
            'log': shell.rtab(e, 'log').get('mode'), 'place': own.get('place'), 'glass': own.get('onScreen'), 'over': own.get('accessory'), 'visit': own.get('visit'),
            'sheet': own.get('sheet'), 'kind': store.get('sheet'), 'bar': b.get('hidden') is False, 'web': w.get('hidden') is False, 'clear': w.get('clear'),
            'sheets': shell.page(e).get('sheetsOpen') or 0, 'state': m.get('state'), 'done': m.get('done'), 'of': m.get('of'), 'resting': m.get('resting'),
            'at': store.get('at'), 'boot': m.get('boot'), 'go': own.get('go'), 'awake': own.get('awake'),
            'marker': any(l.startswith('presenting workout@') for l in marks), 'logMarker': any(l.startswith('presenting log@') for l in marks)}


def look(label):
    """Steps: a state, and what only the page knows of it."""
    return [state(label), js('own ' + label, OWN_JS)]


def seen(ev, label):
    o = prg.result(ev, 'own ' + label)
    return dict(face(ev.state(label)), **{'page ' + k: o.get(k) for k in ('open', 'layer', 'sets', 'resting', 'under', 'waiting', 'draft', 'filed', 'key')})


def same(f, done=None):
    """The page has the same workout open with as many sets done as the glass says (`done`: that many)."""
    return f['done'] is not None and f['page sets'] == f['done'] and done in (None, f['done'])


def stands(f, tab='log'):
    """The native workout is there at all: the tab root live, the native Log under it, a workout that is open."""
    return f['root'] == 'tabs' and f['fell'] is None and f['tab'] == tab and f['pageTab'] == tab and f['log'] == 'native'


def is_full(f, done=None, state='open', kind=None):
    return stands(f) and f['place'] == 'full' and f['glass'] is True and f['visit'] is False and f['over'] is False and f['bar'] is False and f['web'] is False \
        and f['sheets'] == 0 and f['marker'] is True and f['logMarker'] is False and f['state'] == state and f['kind'] == kind and f['sheet'] == ('up' if kind else None) \
        and (state == 'end' or (f['page open'] is True and same(f, done)))


def is_small(f, done=None, tab='log', state='open'):
    return stands(f, tab) and f['place'] == 'small' and f['over'] is True and f['bar'] is True and f['web'] is False and f['sheets'] == 0 and f['sheet'] is None \
        and f['marker'] is False and f['state'] == state and same(f, done)


def is_visit(f):
    return stands(f) and f['place'] == 'full' and f['visit'] is True and f['web'] is True and f['clear'] is True and f['bar'] is False and f['sheets'] >= 1 \
        and f['marker'] is False and f['state'] == 'open'


def is_gone(f):
    """Nothing of the native workout on the glass."""
    return f['place'] == 'web' and f['over'] is False and f['sheet'] is None and f['marker'] is False and not f['glass']


def is_deck(f, done=None):
    """The page's own workout screen."""
    return f['root'] == 'tabs' and f['fell'] is None and f['tab'] == 'log' and f['pageTab'] == 'log' and f['log'] == 'web' and is_gone(f) and f['web'] is True \
        and not f['clear'] and f['bar'] is True and f['sheets'] == 0 and f['page open'] is True and f['page layer'] is True and f['page under'] is False \
        and done in (None, f['page sets'])


def is_log(ev, label):
    """The native Log with no workout over it, open or waiting."""
    f = seen(ev, label)
    return is_gone(f) and f['page open'] is False and lg.is_screen(dict(lg.face(ev.state(label)), runner=False), place='workout')


# ── steps ────────────────────────────────────────────────────────────────────────────────────────────────────────────

def press(what, **k):
    return step('workout.press', what=what, **k)


def there(size='full', sheet=None, ms=12000):
    """Until it stands at that size with nothing under way, that sheet over it or none."""
    return step('workout.wait', size=size, ms=ms, **({'sheet': sheet} if sheet else {}))


def tap(name):
    return press('tap', id=name)


def seed(kind='lift'):
    return lg.seed(kind)


def begin(sets=1):
    """Start, and that many sets logged, each rest but the last skipped: the workout stands, resting after its last set."""
    out = [step('log.press', id='start'), there()]
    for i in range(sets):
        out += [press('button'), there()] + ([press('button'), there()] if i + 1 < sets else [])
    return out


def faults(ev):
    """The workout's steps that a finger could not have made, or that ran out."""
    return [{k: x.get(k) for k in ('ev', 'what', 'id', 'size', 'error', 'counted') if k in x} for x in ev if str(x.get('ev')).startswith('workout.') and x.get('ok') is not True]


def counted(ev, what='button'):
    return [x.get('counted') for x in ev.all('workout.press') if x.get('what') == what]


def held(ev, kill, until):
    """The root's frames from the watch before the `kill`th kill to the state `until`: [(tab, the workout's size, the page on its
    ground, the bar)], each once in a row; None when nobody looked."""
    rows = [(e.get('tab'), e.get('workout'), e.get('ground') is True, e.get('bar') is True) for e in prg.around(ev, kill, until)]
    return [r for i, r in enumerate(rows) if not i or rows[i - 1] != r] or None


def about_wk(ev, label):
    ab = shell.about_of(ev, label)
    return {'sub': ab.get('wkSub'), 'retry': ab.get('wkRetry'), 'sheet': (ab.get('wkSheet') or '')[:300], 'status': shell.ab_screen(ab, PIECE)}


def quiet(c, s, ev, but=()):
    """No question to the page failed and nothing is counted against a screen."""
    failed = [x for x in prg.failures(ev) if x[1] not in but]
    last = ev.all('state')[-1] if ev.all('state') else None
    book = {k: v for k, v in ((shell.shellst(last).get('book') or {}).get('screens') or {}).items() if any(v.get(n) for n in ('failures', 'modelFailures', 'recent', 'recentModels', 'trip'))}
    return c.rep.check(s, 'no question to the page failed, and nothing is counted against a screen', not failed and not book, {'failed': failed, 'book': book})


# ── the page's process killed ────────────────────────────────────────────────────────────────────────────────────────

def scen_kill(c):
    s = S_KILL
    ev = shell.shell_probe(c.sim, 'wkt-wckill', [
        [wait(1500), *seed(), *begin(), wait(1200), *look('resting'), mark('resting'), WATCH, KILL],
        [state('start'), wait(2500), *look('after'), mark('after-kill'), there(), press('button'), there(), press('button'), there(), wait(900), *look('second'),
         press('smaller'), there('small'), step('tapTab', tab='progress'), step('waitTab', tab='progress', ms=4000), wait(900), *look('small'), mark('small'), WATCH, KILL],
        [state('start 2'), wait(2500), *look('after 2'), mark('after-kill-2'), press('larger'), there(), *look('full again'), press('open', lift=0, set=0), there(sheet='fix'), wait(300),
         *look('sheet'), mark('sheet'), WATCH, KILL],
        [state('start 3'), wait(2500), *look('after 3'), mark('after-kill-3'), press('close'), there(), tap('menu.finish'), wait(900), *look('question'), mark('question'), WATCH, KILL],
        [state('start 4'), wait(2500), *look('after 4'), mark('after-kill-4'), there(), tap('lift.cues'), wait(1500), *look('visit'), mark('visit'), WATCH, KILL],
        [state('start 5'), wait(2500), *look('after 5'), mark('after-kill-5'), there(), tap('menu.finish'), wait(900), step('confirm', yes=True), wait(1200), *look('end'), mark('end'), press('button'),
         there('web'), step('log.wait', path=[], ms=8000), wait(600), *look('done'), mark('done')]], timeout=300)
    lg.seeded(c, s, ev, 'lift')
    names = ('resting', 'after', 'second', 'small', 'after 2', 'full again', 'sheet', 'after 3', 'question', 'after 4', 'visit', 'after 5', 'end', 'done')
    f = {n: seen(ev, n) for n in names}
    first = {n: face(ev.state(n)) for n in ('start', 'start 2', 'start 3', 'start 4', 'start 5')}
    boots = [shell.fp(ev.state(n)).get('boot') for n in ('resting', 'after', 'after 2', 'after 3', 'after 4', 'after 5')]
    c.rep.check(s, 'each kill started a new document (six boots), and each took the workout over with a model of its own', all(boots) and len(set(boots)) == 6
                and [f[n]['boot'] for n in ('resting', 'after', 'after 2', 'after 3', 'after 4', 'after 5')] == boots, {'boots': boots, 'models': [f[n]['boot'] for n in names]})
    c.rep.check(s, 'killed full, in a rest: it stays full with its set done while there is no page, and the next document goes on with it, the rest still running',
                is_full(f['resting'], 1) and f['resting']['resting'] is True and first['start']['place'] == 'full' and first['start']['done'] == 1 and first['start']['resting'] is True
                and is_full(f['after'], 1) and f['after']['resting'] is True and f['after']['page resting'] is True, {n: f.get(n) or first[n] for n in ('resting', 'start', 'after')})
    c.rep.check(s, 'the next presses work: the rest skipped, the second set logged', is_full(f['second'], 2) and f['second']['resting'] is True, f['second'])
    c.rep.check(s, 'killed small, on Progress: the small bar stays over the bar there, before and after, and a press on it brings it up full',
                is_small(f['small'], 2, 'progress') and first['start 2']['place'] == 'small' and first['start 2']['done'] == 2 and is_small(f['after 2'], 2, 'progress') and is_full(f['full again'], 2),
                {n: f.get(n) or first[n] for n in ('small', 'start 2', 'after 2', 'full again')})
    c.rep.check(s, 'killed with the correction of a set standing: the workout stays under it, nothing is lost', is_full(f['sheet'], 2, kind='fix') and first['start 3']['place'] == 'full'
                and stands(f['after 3']) and f['after 3']['place'] == 'full' and same(f['after 3'], 2), {n: f.get(n) or first[n] for n in ('sheet', 'start 3', 'after 3')})
    c.rep.fact(s, 'the correction\'s sheet after its page\'s end: %s' % ('still standing' if f['after 3']['kind'] else 'gone with it'))
    asked, after = lg.overlay(ev.state('question')).get('confirm'), lg.overlay(ev.state('after 4')).get('confirm')
    c.rep.check(s, 'killed with the question of Finish open: the question goes with its document, the workout stays open, nothing is filed', bool(asked) and not after and is_full(f['after 4'], 2)
                and f['after 4']['page filed'] == [], {'asked': bool(asked), 'after': after, 'after 4': f['after 4']})
    c.rep.check(s, 'killed with a sheet of the page\'s over it: the sheet goes with the page, the workout is in front again', is_visit(f['visit']) and is_full(f['after 5'], 2),
                {'visit': f['visit'], 'start 5': first['start 5'], 'after 5': f['after 5']})
    want = (('full, in a rest', 'after', ('log', 'full', False)), ('small', 'after 2', ('progress', 'small', True)), ('with a sheet up', 'after 3', ('log', 'full', False)),
            ('with a question open', 'after 4', ('log', 'full', False)))
    spans = {what: held(ev, i, u) for i, (what, u, _) in enumerate(want)}
    bad = {what: rows for (what, _, (tab, size, bar)), rows in zip(want, spans.values()) if not rows or any(r != (tab, size, False, bar) for r in rows)}
    c.rep.check(s, 'at every frame from those four kills until the next document has taken over: the native workout at its size, never the page on its ground', not bad, bad or spans)
    c.rep.fact(s, 'the frames after the kill under a sheet of the page\'s (tab, size, page on its ground, bar): %s' % held(ev, 4, 'after 5'))
    c.rep.check(s, 'finished after all five: the summary, then the LOG, one workout filed with its two sets', f['end']['state'] == 'end' and is_log(ev, 'done') and f['done']['page filed'] == [2],
                {'end': f['end'], 'done': f['done']})
    c.rep.check(s, 'every press found its button and every wait its end', not [x for x in faults(ev) if x.get('what') != 'close'] and False not in counted(ev), faults(ev))
    quiet(c, s, ev)


def scen_instant(c):
    s = S_INSTANT
    after = (0, 60, 250)
    phases = [[wait(1500), *seed(), step('log.press', id='start'), there(), *look('before 0'), press('button')]]
    for i, ms in enumerate(after):
        phases[-1] += ([wait(ms)] if ms else []) + [KILL]
        phases.append([wait(2500), there(), *look('after %d' % i)] + ([] if i + 1 == len(after) else
                      # on to the next set: whatever the button says now, until it is a set's again
                      [js('no rest', 'if (runnerResting) runnerSkipRest(); return true;'), wait(900), there(), *look('before %d' % (i + 1)), press('button')]))
    phases[-1] += [js('no rest', 'if (runnerResting) runnerSkipRest(); return true;'), wait(900), there(), press('button'), there(), wait(600), *look('next'), mark('next')]
    ev = shell.shell_probe(c.sim, 'wkt-instant', phases, timeout=240)
    lg.seeded(c, s, ev, 'lift')
    for i, ms in enumerate(after):
        b, a = seen(ev, 'before %d' % i), seen(ev, 'after %d' % i)
        grown = None if a['done'] is None or b['done'] is None else a['done'] - b['done']
        c.rep.check(s, 'killed %d ms after a press of Log set: the glass and the page say the same, the set is there once or not at all' % ms, is_full(b) and is_full(a) and grown in (0, 1), {'before': b, 'after': a})
        c.rep.fact(s, '%d ms after the press: the set %s' % (ms, 'is there' if grown else 'is not there'))
    a, n = seen(ev, 'after %d' % (len(after) - 1)), seen(ev, 'next')
    c.rep.check(s, 'the next press logs the next set', is_full(n) and n['done'] == (a['done'] or 0) + 1, {'before': a, 'after': n})
    quiet(c, s, ev)


# ── the policy file, and this iPhone's switch ────────────────────────────────────────────────────────────────────────

def scen_policy(c):
    s = S_POLICY
    base, args = prg.policy_file(c)
    off = prg.hook(shell.policy_json(c, workout='off'))
    free = [step('tapTab', tab='progress'), step('progress.wait', ms=8000), wait(400), step('tapTab', tab='log'), wait(900)]
    ev = shell.shell_probe(c.sim, 'wkt-policy', [
        [wait(1500), *seed(), *begin(), *look('native'), off, wait(2200), *look('off'), mark('policy-off'), js('set', SET_JS), wait(900), *look('deck'),
         *shell.about('wk', 'about'), mark('about'), js('close', prg.CLOSE_JS), wait(900), step('tapTab', tab='log'), wait(900), prg.hook(base), wait(1500), *look('on again'), step('reload')],
        [wait(2000), there('small'), *look('next document'), mark('waiting'), press('larger'), there(), press('button'), there(), *look('resumed'), press('open', lift=0, set=0), there(sheet='fix'), wait(300),
         *look('sheet'), off, wait(2200), *look('off sheet'), mark('policy-off-sheet'), *free, *look('off sheet 2'), prg.hook(base), wait(900), step('reload')],
        [wait(2000), there('small'), press('larger'), there(), press('button'), there(), press('smaller'), there('small'), step('tapTab', tab='progress'), step('waitTab', tab='progress', ms=4000), wait(600),
         *look('small'), off, wait(2200), *look('off small'), mark('policy-off-small'), step('tapTab', tab='log'), wait(1200), *look('off small log'), js('leave', 'discardDeckRunner(); return true;'), wait(1500),
         *look('left'), prg.hook(base), wait(900)]], args=args, timeout=300)
    lg.seeded(c, s, ev, 'lift')
    f = {n: seen(ev, n) for n in ('native', 'off', 'deck', 'on again', 'next document', 'resumed', 'sheet', 'off sheet', 'off sheet 2', 'small', 'off small', 'off small log', 'left')}
    gone = shell.fp(ev.state('off')).get('off') or {}
    c.rep.check(s, 'screens.workout "off" with it full: the DECK at once with the same set done, and the page\'s own Log set goes on from there',
                is_full(f['native'], 1) and is_deck(f['off'], 1) and is_deck(f['deck'], 2) and gone == {PIECE: 'withdrawn'}, {n: f[n] for n in ('native', 'off', 'deck')} | {'off words': gone})
    a = about_wk(ev, 'about')
    c.rep.check(s, 'About > Native workout says "%s", with nothing to reset; the native Log and the other tabs stay' % shell.POLICY_LINE, a['sub'] == shell.POLICY_LINE and a['retry'] is False
                and a['status'].get('off') == 'policy' and lg.others_native(ev.state('off')), a | {'others': lg.others(ev.state('off'))})
    c.rep.check(s, '"on" again changes nothing in this document; the next one has the native workout again, waiting with both sets, and Resume goes on with it',
                is_deck(f['on again'], 2) and is_small(f['next document'], 2, state='waiting') and is_full(f['resumed'], 2) and prg.offered(ev.state('next document')) == [c.pieces] * 3,
                {n: f[n] for n in ('on again', 'next document', 'resumed')} | {'pieces': prg.offered(ev.state('next document'))})
    taps = [t for t in lg.taps_after(ev, 'off sheet')][:2]
    c.rep.check(s, '"off" with the correction\'s sheet standing: the sheet goes (a finger on the bar lands again: Progress, then the Log), the DECK stands there',
                is_full(f['sheet'], 2, kind='fix') and is_deck(f['off sheet'], 2) and taps == [('progress', True), ('log', True)] and is_deck(f['off sheet 2'], 2), {n: f[n] for n in ('sheet', 'off sheet', 'off sheet 2')} | {'taps': taps})
    c.rep.check(s, '"off" with it small on Progress: its bar goes, Progress stays, and the DECK is on Log, open; left, the native Log is there',
                is_small(f['small'], 2, 'progress') and is_gone(f['off small']) and f['off small']['tab'] == 'progress' and f['off small']['bar'] is True and is_deck(f['off small log'], 2) and is_log(ev, 'left'),
                {n: f[n] for n in ('small', 'off small', 'off small log', 'left')})
    c.rep.check(s, 'every press found its button and every wait its end', not faults(ev), faults(ev))
    quiet(c, s, ev)


def scen_switch(c):
    s = S_SWITCH
    ev = shell.shell_probe(c.sim, 'wkt-switch', [[
        wait(1500), *seed(), *begin(), *look('native'), js('off', SWITCH_JS, on=False), wait(1800), *look('off'), mark('off'), *shell.about('wk', 'about'), mark('about'),
        js('close', prg.CLOSE_JS), wait(900), step('tapTab', tab='log'), wait(900), *look('still off'), js('on', SWITCH_JS, on=True), wait(1800), there('small'), *look('on'), mark('on'),
        press('larger'), there(), press('button'), there(), press('button'), there(), wait(600), *look('goes on')]], timeout=170)
    lg.seeded(c, s, ev, 'lift')
    f = {n: seen(ev, n) for n in ('native', 'off', 'still off', 'on', 'goes on')}
    c.rep.check(s, 'switched off on this iPhone in the middle: the DECK at once with the same set, the key written, the native Log and the other tabs untouched',
                is_full(f['native'], 1) and is_deck(f['off'], 1) and prg.result(ev, 'off').get('key') == '1' and lg.others_native(ev.state('off')),
                {'native': f['native'], 'off': f['off'], 'others': lg.others(ev.state('off'))})
    a = about_wk(ev, 'about')
    c.rep.check(s, 'About > Native workout says it is off on this iPhone, with nothing to try again', 'this iPhone' in str(a['sub']) and a['retry'] is False, a)
    c.rep.check(s, 'switched on again: the small bar at once, in this document, the same set done, the key gone; a press brings it up and it goes on', is_deck(f['still off'], 1) and is_small(f['on'], 1)
                and prg.result(ev, 'on').get('key') is None and is_full(f['goes on'], 2), {n: f[n] for n in ('still off', 'on', 'goes on')})
    c.rep.check(s, 'every press found its button and every wait its end', not faults(ev), faults(ev))
    quiet(c, s, ev)


# ── pressed twice ────────────────────────────────────────────────────────────────────────────────────────────────────

def scen_twice(c):
    s = S_TWICE
    load = shell.load1()
    ev = shell.shell_probe(c.sim, 'wkt-twice', [[
        wait(1500), *seed(), step('log.press', id='start'), step('log.press', id='start'), there(), wait(600), *look('start'),
        press('button'), press('button'), wait(500), press('button'), wait(300), *look('logged'), there(), press('button'), there(), *look('rest over'),
        tap('menu.finish'), tap('menu.finish'), wait(900), state('asked'), step('confirm', yes=True), step('confirm', yes=True), wait(1200), *look('end'), there(),
        press('button'), press('button'), there('web'), step('log.wait', path=[], ms=8000), wait(900), *look('done'), mark('done')]], timeout=120)
    lg.seeded(c, s, ev, 'lift')
    f = {n: seen(ev, n) for n in ('start', 'logged', 'rest over', 'end', 'done')}
    c.rep.check(s, 'Start pressed twice: one workout, full, nothing done, no overview over it', is_full(f['start'], 0), f['start'])
    b = counted(ev)
    c.rep.check(s, 'Log set pressed three times within half a second: one set, and the rest it brought is not skipped', b[:3] == [True, False, False] and is_full(f['logged'], 1)
                and f['logged']['resting'] is True, {'counted': b, 'logged': f['logged']})
    c.rep.check(s, 'once it has stood, the same button skips the rest', b[3:4] == [True] and is_full(f['rest over'], 1) and f['rest over']['resting'] is False, f['rest over'])
    yes = [x.get('tapped') for x in ev.all('confirm')]
    c.rep.check(s, 'Finish pressed twice: one question; its yes pressed twice files one workout', bool(lg.overlay(ev.state('asked')).get('confirm')) and yes[:1] == [True] and True not in yes[1:]
                and f['end']['state'] == 'end' and f['end']['page filed'] == [1], {'yes': yes, 'end': f['end']})
    c.rep.check(s, 'Done pressed twice: the LOG, and the second press opened nothing there', b[4:6] == [True, False] and is_log(ev, 'done') and f['done']['page filed'] == [1], {'counted': b, 'done': f['done']})
    ev2 = shell.shell_probe(c.sim, 'wkt-twice-discard', [[
        wait(1500), *seed(), *begin(2), press('button'), there(), wait(1500), prg.data('before'), *look('before'), tap('menu.discard'), tap('menu.discard'), wait(900), step('confirm', yes=True), step('confirm', yes=True),
        wait(1500), *look('discarded'), mark('discarded', transient=True), step('undo'), step('undo'), wait(1800), prg.data('undone'), *look('undone'), mark('undone')]], timeout=120)
    lg.seeded(c, s, ev2, 'lift')
    g = {n: seen(ev2, n) for n in ('before', 'discarded', 'undone')}
    data = {n: (prg.result(ev2, n) or {}).get('data') for n in ('before', 'undone')}
    other = [k for k in prg.differ(data['before'], data['undone']) if k in lg.LOGS + ('kt_runner_draft',)]
    undos = [x.get('tapped') for x in ev2.all('undo')]
    c.rep.check(s, 'Discard and its yes pressed twice: the LOG with no workout left, nothing filed', is_full(g['before'], 2) and is_log(ev2, 'discarded') and g['discarded']['page draft'] is False
                and g['discarded']['page filed'] == [], g['discarded'])
    c.rep.check(s, 'its Undo pressed twice: the workout is back with both sets, every log and the programme as they were', undos[:1] == [True] and same(g['undone'], 2) and g['undone']['state'] in ('open', 'waiting')
                and bool(data['before']) and bool(data['undone']) and not [k for k in other if k != 'kt_runner_draft'], {'undone': g['undone'], 'differ': other, 'tapped': undos})
    c.rep.fact(s, '1-minute load %.0f at its start, %.0f at its end; the draft after Undo %s' % (load, shell.load1(), 'differs in its bytes (its own time stamps)' if 'kt_runner_draft' in other else 'is the same to the byte'))
    quiet(c, s, ev2)


# ── off after a crash, or after three questions with no answer ───────────────────────────────────────────────────────

BEGIN = [step('log.press', id='start'), wait(1500), state('overview'), js('begin', lg.BEGIN_JS), wait(2200)]


def off_launch(c, s, ev, label, line, off):
    e = ev.state(label)
    f, rest = seen(ev, label), c.left(PIECE)
    c.rep.check(s, 'only the native workout is off: %s offered and negotiated, the LOG in front, the other tabs native' % ', '.join(rest),
                is_log(ev, label) and prg.offered(e) == [rest] * 3 and lg.others_native(e), {'face': f, 'pieces': prg.offered(e), 'others': lg.others(e)})
    a = about_wk(ev, 'about')
    c.rep.check(s, 'About > Native workout says "%s" and offers to try it again' % line, a['sub'] == line and a['retry'] is True and a['status'].get('off') == off, a)


def try_again(c, s, name, line, verdicts=False):
    ev = shell.shell_probe(c.sim, name + '-retry', [[wait(1500), *shell.about('wk', 'before'), js('retry', RETRY_JS), wait(1500), js('after', shell.ABOUT_READ_JS), js('close', prg.CLOSE_JS), wait(900),
                                                    step('tapTab', tab='log'), wait(1200), state('retried')]], verdicts=verdicts)
    if verdicts:   # and the Log's own, left as the tool ends the app on it
        shell.clear_runner_markers(c, s, c.sim.path('Library', 'Application Support', 'FPShell'))
    resets = [x.get('screen') for x in shell.page_events(ev, 'reset')]
    b, a = about_wk(ev, 'before'), about_wk(ev, 'after')
    c.rep.check(s, 'Try the native workout again asks the shell to reset it alone; the row says it is back from the next launch', b['sub'] == line and prg.result(ev, 'retry').get('clicked') is True
                and resets == [PIECE] and a['sub'] == shell.BACK_LINE, {'before': b['sub'], 'after': a['sub'], 'resets': resets})
    ev = shell.shell_probe(c.sim, name + '-back', [[wait(1500), *seed(), step('log.press', id='start'), there(), *look('back'), mark('back')]], verdicts=verdicts)
    e = ev.state('back')
    c.rep.check(s, 'the next launch has the native workout again: START brings it up full', is_full(seen(ev, 'back'), 0) and prg.offered(e) == [c.pieces] * 3 and not shell.trip_of(e, PIECE)
                and not shell.verdicts(e, c, PIECE), {'face': seen(ev, 'back'), 'pieces': prg.offered(e)})


def scen_marker(c):
    s = S_MARKER
    shell.ensure_page(c)
    ev = shell.shell_probe(c.sim, 'wkt-marker-seed', [[wait(1500), *seed(), wait(900), state('seeded')]])
    lg.seeded(c, s, ev, 'lift')
    path, line = shell.plant(c, PIECE, s)
    ev = shell.shell_probe(c.sim, 'wkt-marker', [[wait(1500), *look('marker'), *shell.about('wk', 'about'), mark('about'), js('close', prg.CLOSE_JS), wait(900), step('tapTab', tab='log'),
                                                  step('log.wait', ms=8000), *BEGIN, *look('deck'), mark('deck'), js('leave', 'discardDeckRunner(); return true;'), wait(1200), state('left')]], verdicts=True, timeout=120)
    e, launch = ev.state('marker'), ev.first('launch') or {}
    vs = shell.verdicts(e, c, PIECE)
    c.rep.check(s, 'the marker is found once, gives one verdict for this shell and page build, and is removed', launch.get('markersFound') == [line] and len(vs) == 1 and not os.path.exists(path),
                {'found': launch.get('markersFound'), 'verdicts': vs, 'file there': os.path.exists(path)})
    off_launch(c, s, ev, 'marker', shell.CRASH_LINE, 'crash')
    over = lg.face(ev.state('overview'))
    c.rep.check(s, 'START opens the page\'s overview over the native Log, and Begin workout the DECK', prg.is_visit(over, 'log') and is_deck(seen(ev, 'deck'), 0), {'overview': over, 'deck': seen(ev, 'deck')})
    shell.clear_runner_markers(c, s, os.path.dirname(path))
    try_again(c, s, 'wkt-marker', shell.CRASH_LINE, verdicts=True)


def scen_breaker(c):
    s = S_BREAKER
    calls = [intent('question %d' % i, 'workout.act', id='probe.nothing') for i in (1, 2, 3)]   # an act no page knows: refused, whenever it is heard
    ev = shell.shell_probe(c.sim, 'wkt-breaker', [[wait(1500), *seed(), *begin(), wait(900), *look('native'), step('blockPage', ms=17000), wait(150), *calls, wait(4500), *look('tripped'), mark('tripped')]], timeout=140)   # each waits 5 s
    lg.seeded(c, s, ev, 'lift')
    e = ev.state('tripped')
    outs = [(ev.first('intent-step', label='question %d' % i) or {}).get('outcome') for i in (1, 2, 3)]
    book = (shell.shellst(e).get('book') or {}).get('screens') or {}
    tripped, off = sorted(k for k, v in book.items() if (v or {}).get('trip')), shell.fp(e).get('off') or {}
    c.rep.check(s, 'three in a row turn off the native workout alone (failures), for this page build', outs == ['failed timeout'] * 3 and tripped == [PIECE]
                and (book[PIECE].get('trip') or {}).get('reason') == 'failures' and book[PIECE].get('pageBuild') == c.page and off == {PIECE: 'failures'}, {'outcomes': outs, 'book': book, 'off': off})
    c.rep.check(s, 'the DECK stands there with the same set once the page answers again; the other tabs stay native', is_full(seen(ev, 'native'), 1) and is_deck(seen(ev, 'tripped'), 1) and lg.others_native(e),
                {'native': seen(ev, 'native'), 'tripped': seen(ev, 'tripped'), 'others': lg.others(e)})
    ev = shell.shell_probe(c.sim, 'wkt-breaker-next', [[wait(1500), js('leave', '_runnerDraftGone(); render(); return true;'), wait(900), *look('next'), *shell.about('wk', 'about'), mark('about')]])
    off_launch(c, s, ev, 'next', shell.PAUSED_LINE, 'breaker')
    try_again(c, s, 'wkt-breaker', shell.PAUSED_LINE)


# ── links ────────────────────────────────────────────────────────────────────────────────────────────────────────────

def scen_links(c):
    s = S_LINKS
    start, share = ['-fpOpenURL', 'trovo://start'], ['-fpOpenURL', 'trovo://share']
    ev = shell.shell_probe(c.sim, 'wkt-links-seed', [[wait(1500), *seed(), *begin(), wait(2500), *look('left')]])
    lg.seeded(c, s, ev, 'lift')
    ev = shell.shell_probe(c.sim, 'wkt-links-start', [[
        wait(3200), there(), *look('cold'), mark('cold'), press('smaller'), there('small'), step('tapTab', tab='progress'), step('waitTab', tab='progress', ms=4000), wait(900), *look('small'),
        step('openURL', url='trovo://start'), step('waitTab', tab='log', ms=8000), there(), *look('warm'), mark('warm'), step('openURL', url='trovo://share'), step('waitTab', tab='coach', ms=8000), wait(1500),
        *look('share'), mark('share'), step('tapTab', tab='log'), step('waitTab', tab='log', ms=8000), wait(900), *look('back on log'), press('larger'), there(), *look('full again'), wait(1500)]], args=start, timeout=150)
    f = {n: seen(ev, n) for n in ('cold', 'small', 'warm', 'share', 'back on log', 'full again')}
    c.rep.check(s, 'cold, a workout left under way: trovo://start goes on with it, FULL, its set done', is_full(seen(ev, 'cold'), 1) and not prg.failures(ev), {'cold': f['cold'], 'failed': prg.failures(ev)})
    c.rep.check(s, 'warm, with it small on Progress: trovo://start brings it up FULL on Log', is_small(f['small'], 1, 'progress') and is_full(f['warm'], 1), {n: f[n] for n in ('small', 'warm')})
    c.rep.check(s, 'trovo://share over it: the Coach is in front and the workout SMALL over the bar; back on Log it is small still, and a press brings it up',
                f['share']['tab'] == 'coach' and f['share']['place'] == 'small' and f['share']['over'] is True and f['share']['bar'] is True and same(f['share'], 1) and is_small(f['back on log'], 1) and is_full(f['full again'], 1),
                {n: f[n] for n in ('share', 'back on log', 'full again')})
    ev = shell.shell_probe(c.sim, 'wkt-links-share', [[wait(3200), *look('cold share'), mark('cold-share')]], args=share)
    g = seen(ev, 'cold share')
    c.rep.check(s, 'cold, a workout left under way: trovo://share brings the Coach first, the workout SMALL over the bar and waiting', g['tab'] == 'coach' and g['place'] == 'small' and g['over'] is True and g['bar'] is True
                and g['state'] == 'waiting' and same(g, 1) and not prg.failures(ev), g)
    ev = shell.shell_probe(c.sim, 'wkt-links-seed-2', [[wait(1500), *seed(), wait(900)]])
    lg.seeded(c, s, ev, 'lift')
    ev = shell.shell_probe(c.sim, 'wkt-links-new', [[wait(3200), there(), *look('new'), mark('new')]], args=start)
    c.rep.check(s, 'cold, none under way, a lift day: trovo://start begins the day\'s own, FULL, nothing done, no overview', is_full(seen(ev, 'new'), 0) and not prg.failures(ev), seen(ev, 'new'))


# ── away, and a page that is slow to answer ──────────────────────────────────────────────────────────────────────────

def scen_away(c):
    s = S_AWAY
    folder = c.sim.path('Library', 'Application Support', 'FPShell')
    seen_ = {}

    def during(events):
        if not events.first('mark', label='leave now'):
            return
        if 'gone' not in seen_:
            seen_['gone'] = time.time()
            c.sim.open_app('com.apple.Preferences')
        elif 'disk' not in seen_ and time.time() - seen_['gone'] >= 3:
            seen_['disk'] = sorted(n for n in os.listdir(folder) if n.startswith('presenting.'))
        elif 'back' not in seen_ and time.time() - seen_['gone'] >= 9:
            seen_['back'] = time.time()
            # its own process, which keeps the launch's arguments; were it gone, this one would be fenced too
            c.sim.sh('xcrun', 'simctl', 'launch', c.sim.udid, shell.ns.BID, '-fpOffline', check=False)
    ev = shell.shell_probe(c.sim, 'wkt-away', [[
        wait(1500), *seed(), *begin(), wait(600), js('short', SHORT_JS), *look('here'), mark('leave now'), wait(14000), there(ms=20000), *look('back'), mark('back')]], timeout=120, during=during)
    lg.seeded(c, s, ev, 'lift')
    f = {n: seen(ev, n) for n in ('here', 'back')}
    c.rep.check(s, 'before: FULL in the last seconds of a rest, the screen kept awake', is_full(f['here'], 1) and f['here']['resting'] is True and f['here']['awake'] is True, f['here'])
    c.rep.check(s, 'another app in front: no crash mark on disk (only a death on the glass leaves one)', seen_.get('disk') == [], seen_)
    c.rep.check(s, 'back after the rest\'s end: FULL with the next set up, no rest and no "Go" standing, the page saying the same, the mark and the wakefulness back',
                is_full(f['back'], 1) and f['back']['resting'] is False and f['back']['page resting'] is False and f['back']['go'] is False and f['back']['awake'] is True, f['back'])
    c.rep.check(s, 'every press found its button and every wait its end', not faults(ev), faults(ev))
    quiet(c, s, ev)


def scen_busy(c):
    s = S_BUSY
    ev = shell.shell_probe(c.sim, 'wkt-busy', [[
        wait(1500), *seed(), step('log.press', id='start'), there(), *look('before'), step('blockPage', ms=3000), wait(100), press('button'), wait(1200), press('button'), state('waiting'), mark('waiting'),
        wait(3000), there(), *look('answered'), js('no rest', 'if (runnerResting) runnerSkipRest(); return true;'), wait(1200), there(), *look('before 2'),
        step('blockPage', ms=9000), wait(100), press('button'), wait(6500), state('given up'), press('button'), wait(5500), there(ms=20000), *look('answered 2'), mark('answered-late')]], timeout=140)
    lg.seeded(c, s, ev, 'lift')
    f = {n: seen(ev, n) for n in ('before', 'answered', 'before 2', 'answered 2')}
    b = counted(ev)
    c.rep.check(s, 'a page that is busy for 3 s: the press counts, a second one while it is out does not, and the set is logged once when the page answers',
                is_full(f['before'], 0) and b[:2] == [True, False] and is_full(f['answered'], 1) and not lg.overlay(ev.state('answered')).get('confirm'), {'counted': b, 'before': f['before'], 'answered': f['answered']})
    toast = lg.overlay(ev.state('given up')).get('toast')
    c.rep.check(s, 'busy for 9 s, longer than the shell waits: it says that the press did not go through, and a press made again logs no second set', bool(toast) and is_full(f['before 2'], 1) and is_full(f['answered 2'], 2),
                {'toast': bool(toast), 'counted': b, 'before 2': f['before 2'], 'answered 2': f['answered 2'], 'outcomes': [(r.get('name'), r.get('outcome')) for r in shell.intents(ev) if str(r.get('name')).startswith('workout.')]})
    c.rep.fact(s, 'the presses that counted: %s; the answers: %s' % (b, [(r.get('name'), r.get('outcome'), r.get('ms')) for r in shell.intents(ev, 'workout.set')]))


# ── the classic root ─────────────────────────────────────────────────────────────────────────────────────────────────

def scen_classic(c):
    s = S_CLASSIC
    ev = shell.shell_probe(c.sim, 'wkt-classic', [[wait(1500), state('log'), press('button'), press('larger'), there(ms=300), wait(600), state('after steps'), *shell.about('wk', 'about'), state('about'), mark('about')]])
    e = ev.state('log')
    c.rep.check(s, 'there is no native workout: the flag offers no such piece', prg.offered(e) == [c.pieces] * 3 and PIECE not in c.pieces, prg.offered(e))
    errs = [x.get('error') for x in ev if str(x.get('ev')).startswith('workout.')]
    c.rep.check(s, 'its steps are errors that do nothing', len(errs) == 3 and all(str(x).startswith('no tab root') for x in errs) and not [r for r in shell.intents(ev) if str(r.get('name')).startswith('workout.')], errs)
    line = shell.TABS_OS if c.os_major and c.os_major < 26 else shell.NEEDS_BAR
    a = about_wk(ev, 'about')
    c.rep.check(s, 'About > Native workout says "%s", with nothing to press for it' % line, a['sub'] == line and a['retry'] is False and bool(a['sheet']), a)


# ── the judging, with no simulator ───────────────────────────────────────────────────────────────────────────────────

def SELF_TEST(case):
    base = {'root': 'tabs', 'fell': None, 'tab': 'log', 'pageTab': 'log', 'log': 'native', 'place': 'full', 'glass': True, 'over': False, 'visit': False, 'sheet': None, 'kind': None, 'bar': False, 'web': False,
            'clear': True, 'sheets': 0, 'state': 'open', 'done': 2, 'of': 9, 'resting': True, 'at': [0, 2], 'boot': 'b1', 'go': False, 'awake': True, 'marker': True, 'logMarker': False,
            'page open': True, 'page layer': False, 'page sets': 2, 'page resting': True, 'page under': True, 'page waiting': False, 'page draft': True, 'page filed': [], 'page key': None}
    small = dict(base, place='small', glass=False, over=True, bar=True, marker=False)
    fixed = dict(base, sheet='up', kind='fix')
    visited = dict(base, visit=True, web=True, sheets=1, marker=False)
    deck = dict(base, log='web', place='web', glass=False, web=True, clear=False, bar=True, marker=False, **{'page layer': True, 'page under': False, 'done': None})
    wrong = {'root': 'classic', 'fell': 'switch', 'tab': 'coach', 'pageTab': 'coach', 'log': 'web', 'place': 'small', 'sheet': 'moving', 'kind': 'list', 'state': 'waiting', 'done': 1, 'page sets': 1}

    def other(good, k):
        if k == 'log':
            return 'web' if good['log'] == 'native' else 'native'
        if k == 'place':
            return 'full' if good['place'] != 'full' else 'small'
        if k == 'sheets':
            return 0 if good['sheets'] else 1
        return wrong[k] if k in wrong else not good[k]
    for word, fn, good, flips in (
            ('FULL', lambda f: is_full(f, 2), base, ('root', 'fell', 'tab', 'pageTab', 'log', 'place', 'glass', 'over', 'visit', 'sheet', 'kind', 'bar', 'web', 'sheets', 'state', 'done', 'marker', 'logMarker', 'page open', 'page sets')),
            ('SMALL', lambda f: is_small(f, 2), small, ('root', 'fell', 'tab', 'pageTab', 'log', 'place', 'over', 'sheet', 'bar', 'web', 'sheets', 'state', 'done', 'marker', 'page sets')),
            ('a SHEET', lambda f: is_full(f, 2, kind='fix'), fixed, ('place', 'glass', 'visit', 'sheet', 'kind', 'bar', 'web', 'marker', 'page sets')),
            ('a VISIT', is_visit, visited, ('root', 'fell', 'tab', 'pageTab', 'log', 'place', 'visit', 'web', 'clear', 'bar', 'sheets', 'state', 'marker')),
            ('the DECK', lambda f: is_deck(f, 2), deck, ('root', 'fell', 'tab', 'pageTab', 'log', 'place', 'over', 'sheet', 'web', 'clear', 'bar', 'sheets', 'marker', 'page open', 'page layer', 'page under', 'page sets'))):
        case('wkt-*: a state that is right reads as %s' % word, fn(good) is True, good)
        let = [k for k in flips if fn(dict(good, **{k: other(good, k)}))]
        case('wkt-*: %s with any one of %d fields wrong does not' % (word, len(flips)), not let, let)
    case('wkt-*: no state reads as two of them', all(sum(bool(fn(f)) for fn in (is_full, is_small, is_visit, is_deck)) == 1 for f in (base, small, visited, deck)))
    none = dict(face(None), **{'page ' + k: None for k in ('open', 'layer', 'sets', 'resting', 'under', 'waiting', 'draft', 'filed', 'key')})
    case('wkt-*: a state that never came reads as none of them', not any(fn(none) for fn in (is_full, is_small, is_visit, is_deck, is_gone)), none)

    def launch(rows):
        looks = [{'ev': 'watchTabs', 't': 100}, *[dict(r, ev='tabs', t=110 + i) for i, r in enumerate(rows)], {'ev': 'state', 'label': 'after', 't': 900}]
        return shell.ns.Events(looks)
    ok = {'tab': 'log', 'workout': 'full', 'ground': False, 'bar': False}
    case('wkt-wckill: the frames after a kill come back one for each change, and none is no pass', held(launch([ok, ok, dict(ok, workout='web', ground=True), ok]), 0, 'after')
         == [('log', 'full', False, False), ('log', 'web', True, False), ('log', 'full', False, False)] and held(launch([]), 0, 'after') is None)


SCENARIOS = [
    (S_KILL, scen_kill, 110, False, {'roots': 'tabs'}),
    (S_INSTANT, scen_instant, 111, False, {'roots': 'tabs'}),
    (S_POLICY, scen_policy, 112, False, {'roots': 'tabs'}),
    (S_SWITCH, scen_switch, 113, False, {'roots': 'tabs'}),
    (S_TWICE, scen_twice, 114, False, {'roots': 'tabs'}),
    (S_MARKER, scen_marker, 115, False, {'roots': 'tabs'}),
    (S_BREAKER, scen_breaker, 116, False, {'roots': 'tabs'}),
    (S_LINKS, scen_links, 117, False, {'roots': 'tabs'}),
    (S_AWAY, scen_away, 118, True, {'roots': 'tabs'}),
    (S_BUSY, scen_busy, 119, False, {'roots': 'tabs'}),
    (S_CLASSIC, scen_classic, 120, False, {'roots': 'classic'}),
]
