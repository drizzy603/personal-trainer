#!/usr/bin/env python3
"""The native workout's screens for test-native.sh (build 68): a whole workout walked through in the real app, from the
Log's Start to the day it was filed on, and shot at every face it has.

  workout-routes.py --phone UDID [--shell BUILD] [--rooms heavyweight,dark] [--walks main,odd,waiting] [--out screenshots/out/native]
  workout-routes.py --self-test        # the judging on made-up launches (no simulator)

The app is the one the phone holds. A walk is one launch: its stops (STOPS) press what a finger would press, through
ShellProbe's `workout.*` steps, wait until the workout stands there with nothing under way (`workout.wait`), and are shot.

  main     the first set, the list, small over the Log and over another tab, a rest with its question, the offer of a buzz,
           the answer, the next set's numbers and a set put right on their sheets, small while resting, "Go", the next set, a
           record, the rest that leads to the next exercise, one that is done, a sheet of the page's over the workout, one
           that is left out, both halves of a pair, the question before the end, the summary, the Log after it
  odd      seconds, the body alone, a range, to the limit, the keys in a field, the keys on a sheet
  waiting  two launches: a workout is left with a set done; the next start has it waiting, small and full, and it goes on

A stop passes when every press of its counted, the app's own report says what the stop names (`want`: the size, the sheet,
the exercise and set that come next, whether a rest runs, what is asked), and its shot has something drawn where its parts
stand: rows with ink in them (ROWS: more than TINY of a row's pixels far from the row's own commonest colour, so that neither
an empty ground nor the water's edge counts), between the way at the top and the big button, and in the button's own band; on
a sheet from its top down; small, in the bar over the tabs. "Go" stands for one second: the shots of it are taken one after
another from before the rest's end, and the one that lies wholly inside that second is kept (none does on a slow Mac: said,
not failed). With the keys up (the walk `odd` runs with the simulator's hardware keyboard told to leave them alone) the big
button, or the sheet, must reach over them. The day the workout was filed on must hold the sets it logged.

Said, never judged: how long the workout took to come up after Start, and how long each logged set took to be answered on
the glass (from the press to the model that answers it).

Where the binary does not offer the native workout and need not (iOS below 26, a build before 68) there is nothing to shoot:
said, exit 0. From build 68 on iOS 26 or later a flag without it fails the run. The plan and the logs on the phone are the
run's own while it lasts and are put back at the end, read back in a launch of their own; what the first launch kept is also
in --out's workout-routes-kept.json until then (readable by this user alone), so a run cut off half way loses nothing: the
next one on the same phone puts it back first. A kept file of progress-routes.py or log-routes.py for this phone stops the
run: that tool puts its own back first. The caller holds the simulators' lock (test-native.sh does). Exit 0 when every check
passes, 1 when one fails.
"""
import argparse
import contextlib
import importlib.util
import os
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))


def _load(name):
    spec = importlib.util.spec_from_file_location(name.replace('-', '_'), os.path.join(HERE, name + '.py'))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)       # nothing runs on import
    return m


lrt = _load('log-routes')            # the native Log's tool: the app's build, whether a binary must offer a screen
prt = lrt.prt                        # the native Progress' tool: how a run keeps the phone's values, a made-up phone
glass, pst = prt.glass, prt.pst
state, js, wait = glass.state, glass.js, glass.wait
WORKOUT_BUILD = 68                   # the first build with the native workout

# The plan: today a Push day of round loads; the week before the same day, a little lighter, and before that a single of each
# at today's loads, so that a set as planned is no record and one step up is. args.push is the day's list, args.asked: the question about rest alerts was asked before.
PLAN_JS = r"""
var d = function (n) { return addDays(todayISO(), -n); };
['kt_runner_draft', 'kt_skips', 'kt_native_workout_off', 'kt_notif_asked', 'kt_routine_next', 'kt_measurements', 'kt_bw', 'kt_runs', 'kt_sports'].forEach(function (k) { localStorage.removeItem(k); });
setCustomRoutine(buildStarterRoutine({goal: 'muscle', days: 3, runs: 0, equip: 'full', exp: 1})); _startProgramme();
var wd = (new Date().getDay() + 6) % 7, cr = getCustomRoutine(), plan = ['Rest', 'Rest', 'Rest', 'Rest', 'Rest', 'Rest', 'Rest'];
plan[wd] = 'Push'; plan[(wd + 2) % 7] = 'Pull';
cr.weekPlan = plan;
cr.weeks.forEach(function (w) { delete w.weekPlan; w.push = JSON.parse(JSON.stringify(args.push)); });
setCustomRoutine(cr);
localStorage.setItem('kt_week_monday', d(wd)); lsSet('kt_week', 3);
var did = function (id, n, week, w) { return { id: id, date: d(n), type: 'Push', week: week, note: '', prs: [], exercises: args.push.map(function (p) {
  var load = Math.max(0, (p.weight || 0) - w), reps = parseInt(p.reps) || 8;
  return { name: p.name, sets: w > 5 ? 3 : 1, reps: w > 5 ? [reps, reps, reps] : [1], weight: load, weightLog: w > 5 ? [load, load, load] : [load], rpe: 8 }; }) }; };
lsSet('kt_sessions', [did(1700000000002, 7, 2, 10), did(1700000000001, 14, 1, 0)]);
lsSet('kt_weights', {}); lsSet('kt_milestones', {});
if (args.asked) localStorage.setItem('kt_notif_asked', '1');
if (typeof recomputePRs === 'function') recomputePRs();
return { today: getWeekPlan()[wd].type, start: typeof startTodaySession === 'function' };
"""
MAIN = [{'name': 'Bench Press', 'sets': 3, 'reps': 4, 'weight': 195, 'rpe': 8, 'rest': 150, 'isMain': True},
        {'name': 'Overhead Press', 'sets': 3, 'reps': 6, 'weight': 115, 'rpe': 8, 'rest': 120},
        {'name': 'Incline Dumbbell Press', 'sets': 3, 'reps': 10, 'weight': 60, 'rpe': 9, 'rest': 90},
        {'name': 'Cable Fly', 'sets': 2, 'reps': 12, 'weight': 35, 'rpe': 9, 'ss': True},
        {'name': 'Triceps Pushdown', 'sets': 2, 'reps': 12, 'weight': 55, 'rpe': 9, 'rest': 90}]
ODD = [{'name': 'Plank', 'sets': 2, 'reps': 45, 'weight': 0}, {'name': 'Pull Up', 'sets': 3, 'reps': 8, 'weight': 0},
       {'name': 'Dumbbell Curl', 'sets': 2, 'reps': '8-10', 'weight': 30}, {'name': 'Calf Raise', 'sets': 2, 'reps': 'Max', 'weight': 135}]
FLAG_JS = "var f = window.__FP_SHELL || {}; return { screens: f.screens || null };"
# The rest shortened from the page's side to the five seconds its own step stops at.
SHORT_JS = "runnerAddRest(-600); return { left: Math.round((runnerRestEndsAt - Date.now()) / 1000) };"
ESCAPE_JS = "document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true, cancelable: true })); return true;"

# Today's workouts as they were filed: each exercise with its sets.
FILED_JS = """
var x = (lsGet('kt_sessions') || []).filter(function (s) { return s.date === todayISO(); });
return x.length === 1 ? x[0].exercises.map(function (e) { return [e.name, e.reps, e.weightLog]; }) : x.length;
"""

START = {'op': 'log.press', 'id': 'start'}
GO_BURST = 6.0                  # the shots of "Go": for this long (s), from when five seconds of the rest are left


def press(what, **k):
    return dict({'op': 'workout.press', 'what': what}, **k)


def tap(name):
    return press('tap', id=name)


def stands(size='full', sheet=None, ms=12000, **k):
    """Until the workout stands at that size with nothing under way, that sheet over it or none."""
    return dict({'op': 'workout.wait', 'size': size, 'ms': ms}, **(dict(sheet=sheet, **k) if sheet else k))


def typed(field, value, **k):
    return dict({'op': 'workout.type', 'field': field, 'value': value}, **k)


# What a stop may name of the app's report: where it stands there.
IN_STORE = ('at', 'shown', 'looked')
IN_MODEL = ('state', 'done', 'of', 'resting', 'asks', 'offer', 'record')


def stop(shot, do, place='full', sheet=None, **want):
    """A face of the workout: how it is reached from the one before, and what must stand there. `visit`: a sheet of the
    page's lies over it; `question`: the shell's own question; `keys`: the keys are up; `gone`: the workout is over and the
    Log is there again; `filed`: what stands in the logs then; `go`: the second after a rest."""
    return {'shot': shot, 'do': list(do), 'want': dict(want, place=place, sheet=sheet)}


BACK = [press('close'), stands()]      # a sheet put away
STOPS = {
    'main': [
        stop('first', [START], at=[0, 0], done=0, resting=False, looked=False),
        stop('list', [press('list')], sheet='list'),
        stop('small', BACK + [press('smaller')], place='small', at=[0, 0]),
        stop('small-away', [{'op': 'tapTab', 'tab': 'progress'}, {'op': 'waitTab', 'tab': 'progress', 'ms': 4000}], place='small', tab='progress'),
        stop('rest', [press('larger'), stands(), press('button')], at=[0, 1], done=1, resting=True, asks=True, record=False, tab='log'),
        stop('offer', [wait(5000)], resting=True, offer=True),
        stop('answered', [press('effort', value='9')], resting=True, asks=False),
        stop('next', [press('numbers')], sheet='next', resting=True),
        stop('fix', BACK + [press('open', lift=0, set=0)], sheet='fix', resting=True),
        stop('small-rest', BACK + [press('smaller')], place='small', resting=True),
        stop('go', [press('larger'), stands(), js('short', SHORT_JS)], go=True),
        stop('second', [wait(6000)], at=[0, 1], done=1, resting=False),
        stop('record', [{'op': 'workout.step', 'field': 'load', 'way': 1}, press('button')], at=[0, 2], done=2, resting=True, record=True),
        stop('next-lift', [press('button'), stands(), press('button')], at=[1, 0], shown=1, done=3, resting=True, looked=False),
        stop('done-lift', [press('pick', lift=0)], shown=0, looked=True, resting=True),
        stop('visit', [tap('lift.cues'), wait(1500)], visit=True),
        stop('skipped', [js('escape', ESCAPE_JS), wait(900), stands(), press('button'), stands(), press('pick', lift=2), stands(), tap('lift.skip'), stands(),
                         press('pick', lift=2)], shown=2, looked=True, of=10),
        stop('pair', [press('button'), stands(), press('button')], at=[3, 0], resting=False, looked=False),
        stop('pair-half', [press('button')], at=[4, 0], resting=False),
        stop('question', [tap('menu.finish'), wait(900)], question=True),
        stop('end', [{'op': 'confirm', 'yes': True}, wait(700)], state='end'),
        stop('after', [tap('end.done'), js('filed', FILED_JS)], gone=True, filed=[['Bench Press', [4, 4, 4], [195, 200, 200]], ['Cable Fly', [12], [35]]])],
    'odd': [
        stop('held', [START], at=[0, 0], done=0),
        stop('held-rest', [press('button')], at=[0, 1], done=1, resting=True, asks=False),
        stop('body', [press('button'), stands(), press('pick', lift=1)], at=[1, 0], resting=False),
        stop('range', [press('pick', lift=2)], at=[2, 0]),
        stop('limit', [press('pick', lift=3)], at=[3, 0]),
        stop('keys', [typed('load', '140', keep=True), wait(900)], keys=True),
        stop('keys-sheet', [typed('load', '140'), typed('count', '12'), wait(600), press('button'), stands(), press('open', lift=3, set=0), stands(sheet='fix'),
                            typed('count', '15', fix=True, keep=True), wait(900)], sheet='fix', keys=True)],
    'waiting': [
        stop('waiting', [], place='small', state='waiting', done=1),
        stop('waiting-full', [press('larger')], state='waiting', done=1),
        stop('resumed', [press('button')], state='open', at=[0, 1], done=1)],
}
LEAVE = [START, stands(), press('button'), stands(), wait(2500)]                                # the workout the second launch finds
CLEAR = [tap('menu.discard'), wait(900), {'op': 'confirm', 'yes': True}, wait(1500), state('cleared')]      # and its end
PUSH = {'main': MAIN, 'odd': ODD, 'waiting': MAIN}


def steps_of(stops):
    """A walk's phase for ShellProbe. A stop ends with its state and a mark to be shot; "Go" is marked before it stands."""
    out = [{'op': 'log.wait', 'path': [], 'ms': 12000}] if any(START in s['do'] for s in stops) else []
    for s in stops:
        w = s['want']
        out += s['do']
        hold = {'op': 'mark', 'label': s['shot'], 'hold': 2300}
        if w.get('go'):
            out += [dict(hold, hold=50), stands(over=True, ms=20000), state(s['shot'])]
            continue
        if w.get('gone'):
            out += [stands('web'), {'op': 'log.wait', 'path': [], 'ms': 8000}, wait(500)]
        elif not (w.get('visit') or w.get('question') or w.get('keys')):
            out.append(stands(w['place'], w['sheet']))
        out += [state(s['shot']), hold]
    return out


# ── what the app says ────────────────────────────────────────────────────────────────────────────────────────────────

QUIET = ('state', 'mark', 'intent', 'page', 'funnel', 'screenChanged', 'done')      # events that are no answer to a step


def slices(ev, shots):
    """A launch's events by stop: {shot: (the events since the stop before, the stop's state)}."""
    out, rows = {}, []
    for e in ev:
        if e.get('ev') == 'state' and e.get('label') in shots:
            out[e['label']] = (rows, e)
            rows = []
        else:
            rows.append(e)
    return out


def unmade(rows):
    """What went wrong on the way to a stop, '' when nothing did."""
    for e in rows:
        name = e.get('ev')
        if name in ('unknownStep', 'pageRefused', 'error', 'jsError'):
            return '%s: %s' % (name, e.get('op') or e.get('refused') or e.get('error') or '?')
        if e.get('ok') is False or (e.get('error') and name not in QUIET):
            return '%s: %s' % (name, e.get('error') or 'no')
        if e.get('counted') is False:
            return '%s: a press that did not count' % name
        if e.get('met') is False or e.get('tapped') is False:
            return '%s: nothing came of it' % name
        if name == 'intent' and e.get('outcome') not in (None, 'done'):
            return 'the page answered %s with %s' % (e.get('name'), e.get('outcome'))
    return ''


def judge(s, got):
    """What is wrong with a stop's own report, '' when nothing is. `got`: its slice, None where the launch never got there."""
    if got is None:
        return 'never reached'
    rows, at = got
    # no press of this stop is an act: the one there is the iPhone's own word that the rest is over, and the page, which looks
    # at the same clock, may have ended it a moment before
    why = unmade([e for e in rows if not (s['want'].get('go') and (e.get('ev'), e.get('name'), e.get('outcome')) == ('intent', 'workout.act', 'refused stale'))])
    if why:
        return why
    w, own = s['want'], at.get('workout') or {}
    store = own.get('store') or {}
    model = store.get('model') or {}
    if w.get('gone'):
        if own.get('place') != 'web' or (at.get('log') or {}).get('mode') != 'native':
            return 'the workout is %s' % own.get('place')
        filed = next((e.get('result') for e in rows if e.get('ev') == 'js' and e.get('label') == 'filed'), None)
        return '' if filed == w.get('filed') else 'filed: %s' % (filed,)
    if own.get('place') != w['place']:
        return 'the workout is %s' % own.get('place')
    if w.get('tab') and glass.root_of(at).get('selected') != w['tab']:
        return 'the tab is %s' % glass.root_of(at).get('selected')
    if bool(own.get('visit')) != bool(w.get('visit')):
        return 'a sheet of the page\'s is over it' if own.get('visit') else 'no sheet of the page\'s came'
    if bool(glass.overlay_of(at).get('confirm')) != bool(w.get('question')):
        return 'no question is asked' if w.get('question') else 'a question is open'
    if store.get('sheet') != w['sheet'] or (w['sheet'] and own.get('sheet') != 'up'):
        return 'the sheet is %s (%s)' % (store.get('sheet') or 'none', own.get('sheet'))
    if w.get('go') and own.get('go') is not True:
        return 'no "Go"'
    if w.get('keys'):
        keys = (at.get('keyboard') or [{}])[-1]
        up = keys.get('h') or 0
        over = own.get('sheetTall') if w['sheet'] else own.get('over')
        if keys.get('ev') not in ('willShow', 'didShow') or up < 200:
            return 'the keys are not up'
        if (over or 0) < up + 40:
            return 'what stands over the keys (%d pt high) reaches %d up' % (up, over or 0)
    for k, v in w.items():
        have = store.get(k) if k in IN_STORE else model.get(k) if k in IN_MODEL else v
        if have != v:
            return '%s: %s, not %s' % (k, have, v)
    return ''


# ── what its shot shows ──────────────────────────────────────────────────────────────────────────────────────────────

TINY, FAR = 0.012, 40            # of a row's pixels; how far from the row's commonest colour (of 255) ink is
TOP, WAY = 62, 150               # the status bar's end, and where the way at the top has ended (points; the way itself ends higher)
SMALL = 56                       # the small bar over the tab bar: 48 pt of bar and its gap
ROWS = {'middle': 40, 'button': 12, 'sheet': 60, 'small': 12, 'way': 8}      # points of rows with ink that must be there


def inked(px, y0, y1, step=4):
    """How many points of rows between two heights (points) have ink in them. `px`: the shot (width, height, rgb(x, y))
    and its pixels a point."""
    w, h, rgb, s = px
    n = 0
    for y in range(max(0, int(y0 * s)), min(h, int(y1 * s)), step):
        row = [rgb(x, y) for x in range(0, w, 3)]
        ground = max(set(row), key=row.count)
        n += sum(1 for p in row if max(abs(a - b) for a, b in zip(p, ground)) > FAR) > TINY * len(row)
    return n * step / float(s)


def bands(s, at, tall):
    """Where a stop's shot must have ink: [(what, from, to, how many points of rows)], in points, on a screen that tall."""
    w, own = s['want'], at.get('workout') or {}
    bar = (glass.root_of(at).get('bar') or {}).get('frame') or {}
    over = own.get('over') or 0
    if w.get('gone') or w.get('visit') or w.get('question'):
        return [('screen', WAY, tall - 90, ROWS['middle'])]
    if w['place'] == 'small':
        y = bar.get('y') or tall - 83
        return [('small bar', y - SMALL, y, ROWS['small']), ('screen behind it', WAY, y - SMALL - 8, ROWS['middle'])]
    if w['sheet']:
        return [('sheet', tall - (own.get('sheetTall') or 0), tall, ROWS['sheet'])]
    if w.get('state') == 'end':
        return [('summary', TOP, tall - max(over, 90), ROWS['middle']), ('button', tall - max(over, 90), tall - 20, ROWS['button'])]
    return [('way', TOP, WAY, ROWS['way']), ('middle', WAY, tall - over, ROWS['middle']), ('button', tall - over, tall - 20, ROWS['button'])]


def scaled(px):
    """A shot with its pixels a point: iPhones draw 3, by a width of 1125 or more, else 2."""
    return px and (*px, 3.0 if px[0] >= 1080 else 2.0)


def undrawn(s, at, path, px=lrt.shot_px):
    """What is wrong with a stop's shot, '' when its parts are drawn."""
    got = scaled(px(path))
    if not got:
        return 'no shot' if not os.path.isfile(path) else 'the shot could not be read'
    for what, a, b, least in bands(s, at, got[1] / got[3]):
        n = inked(got, a, b)
        if n < least:
            return 'nothing drawn on the %s: %d pt of rows have ink between %d and %d' % (what, n, a, b)
    return ''


def verdict(s, got, path, px=lrt.shot_px):
    return judge(s, got) or undrawn(s, got[1], path, px)


# ── "Go" ─────────────────────────────────────────────────────────────────────────────────────────────────────────────

class Shooter(glass.Sim):
    """The phone, which takes the shot of a stop at its mark; for "Go" one after another, each with the moments it was begun
    and ended (wall clock, s)."""
    burst = ()
    taken = ()

    def screenshot(self, path):
        if os.path.basename(path) not in self.burst:
            return super().screenshot(path)
        self.taken, until = [], time.time() + GO_BURST
        while time.time() < until:
            p = '%s-%02d.png' % (path[:-4], len(self.taken))
            a = time.time()
            super().screenshot(p)
            self.taken.append((p, a, time.time()))


def the_go(taken, began):
    """The shot that lies wholly inside the second "Go" stands for (`began`: wall clock, s), None where none does."""
    inside = [p for p, a, b in taken if a >= began + 0.05 and b <= began + 0.95]
    return inside[0] if inside else None


@contextlib.contextmanager
def soft_keys(sim):
    """The simulator counts a hardware keyboard as attached and keeps its keys down for it (UIKit's automatic
    minimization): off meanwhile, and then as it was."""
    pref = ('xcrun', 'simctl', 'spawn', sim.udid, 'defaults')
    key = ('com.apple.keyboard.preferences', 'AutomaticMinimizationEnabled')
    was = sim.sh(*pref, 'read', *key, check=False).strip()
    sim.sh(*pref, 'write', *key, '-bool', 'NO')
    try:
        yield
    finally:
        if was in ('0', '1'):
            sim.sh(*pref, 'write', *key, '-bool', 'YES' if was == '1' else 'NO')
        else:
            sim.sh(*pref, 'delete', *key, check=False)


# ── how long it took ─────────────────────────────────────────────────────────────────────────────────────────────────

def answered_in(ev):
    """How long each logged set took to be answered on the glass (ms): from the press of the big button to the workout's
    next model, where that press asked `workout.set`."""
    out, at, asked = [], None, False
    for e in ev:
        if e.get('ev') == 'workout.press':
            at, asked = e.get('t') if e.get('counted') else None, False
        elif e.get('ev') == 'intent' and e.get('name') == 'workout.set' and at is not None:
            asked = True
        elif e.get('ev') == 'page' and e.get('method') == 'model' and e.get('screen') == 'workout' and at is not None and isinstance(e.get('t'), (int, float)):
            out.append(round(e['t'] - at))
            at = None
    return out


def shoots(flag, at, must=False):
    """Whether there is a native workout to walk through: (True, ''), (False, '') where the binary offers none and need not,
    or (False, why)."""
    if not isinstance(flag, dict) or 'screens' not in flag or not isinstance(at, dict):
        return False, 'the app gave no answer: whether it has the native workout was not read'
    offers = 'workout' in (flag['screens'] or [])
    if offers and (at.get('log') or {}).get('mode') == 'native':
        return True, ''
    if offers:
        return False, 'the binary offers the native workout, and the Log it starts from is not the native one'
    return False, 'this build must offer the native workout here, and its flag does not name it (a switch, the policy or a verdict took it, or the binary lost it)' if must else ''


def must_offer(shell, runtime):
    """As log-routes.py's: whether this binary must offer the native workout here, None when that cannot be read."""
    got = lrt.must_offer(shell, runtime)
    return got if got is None else got and int(shell) >= WORKOUT_BUILD


def self_test():
    bad, n = [], 0

    def case(what, ok, detail=''):
        nonlocal n
        n += 1
        print('%s  %s%s' % ('ok  ' if ok else 'FAIL', what, '' if ok else ' -- %r' % (detail,)))
        if not ok:
            bad.append(what)
    by = {s['shot']: s for walk in STOPS.values() for s in walk}
    case('every stop has a shot of its own', len(by) == sum(len(w) for w in STOPS.values()), sorted(by))

    def report(s, **change):
        """The app's report at a stop where everything is right, with something changed."""
        w = s['want']
        model = {'state': 'open', 'done': 0, 'of': 13, 'resting': False, 'asks': False, 'offer': False, 'record': False}
        model.update({k: w[k] for k in IN_MODEL if k in w})
        store = {'sheet': w['sheet'], 'at': [0, 0], 'shown': 0, 'looked': False, 'model': model}
        store.update({k: w[k] for k in IN_STORE if k in w})
        own = {'place': 'web' if w.get('gone') else w['place'], 'visit': bool(w.get('visit')), 'sheet': 'up' if w['sheet'] else None, 'sheetTall': 420, 'over': 430 if w.get('keys') else 110, 'go': bool(w.get('go')), 'store': store}
        keyboard = change.pop('keyboard', [{'ev': 'didHide', 'h': 0}, {'ev': 'didShow', 'h': 336}] if w.get('keys') else [])
        for k, v in change.items():
            (model if k in model else store if k in store and k != 'sheet' else own)[k] = v
        return {'ev': 'state', 'label': s['shot'], 'workout': own, 'log': {'mode': 'native'}, 'keyboard': keyboard,
                'shell': {'root': {'selected': w.get('tab', 'log'), 'bar': {'frame': {'x': 0, 'y': 791, 'w': 402, 'h': 83}}}, 'screens': {'overlay': {'confirm': 'c1' if w.get('question') else None}}}}
    logs = lambda s: [{'ev': 'js', 'label': 'filed', 'result': s['want']['filed']}] if 'filed' in s['want'] else []
    wrong = [(k, judge(s, (logs(s), report(s)))) for k, s in by.items() if judge(s, (logs(s), report(s)))]
    case('every stop passes with the report it names', wrong == [], wrong)
    case('a stop the launch never got to fails', judge(by['rest'], None) == 'never reached')
    for what, s, change, said in (
            ('the other size', 'first', {'place': 'small'}, 'the workout is small'), ('no rest', 'rest', {'resting': False}, 'resting: False, not True'),
            ('another set', 'record', {'at': [0, 1]}, 'at: [0, 1], not [0, 2]'), ('no question after a set', 'rest', {'asks': False}, 'asks: False, not True'),
            ('no record', 'record', {'record': False}, 'record: False, not True'), ('another exercise on the glass', 'done-lift', {'shown': 1}, 'shown: 1, not 0'),
            ('no "Go"', 'go', {'go': False}, 'no "Go"'), ('a sheet of the page\'s left over it', 'second', {'visit': True}, 'a sheet of the page\'s is over it'),
            ('no sheet of the page\'s', 'visit', {'visit': False}, 'no sheet of the page\'s came'), ('no summary', 'end', {'state': 'open'}, 'state: open, not end'),
            ('the workout still there after Done', 'after', {'place': 'full'}, 'the workout is full'), ('an exercise left out that still counts', 'skipped', {'of': 13}, 'of: 13, not 10'),
            ('no keys', 'keys', {'keyboard': []}, 'the keys are not up'), ('the keys down again', 'keys', {'keyboard': [{'ev': 'didShow', 'h': 336}, {'ev': 'didHide', 'h': 336}]}, 'the keys are not up'),
            ('the bar of a hardware keyboard alone', 'keys', {'keyboard': [{'ev': 'didShow', 'h': 69}]}, 'the keys are not up'),
            ('the big button under the keys', 'keys', {'over': 94}, 'what stands over the keys (336 pt high) reaches 94 up'),
            ('a sheet under them', 'keys-sheet', {'sheetTall': 340}, 'what stands over the keys (336 pt high) reaches 340 up')):
        got = judge(by[s], ([], report(by[s], **change)))
        case('it fails with ' + what, got == said, got)
    for what, rows, said in (('nothing filed', [{'ev': 'js', 'label': 'filed', 'result': 0}], 'filed: 0'), ('a load that is not the one that was logged', [{'ev': 'js', 'label': 'filed', 'result': [['Bench Press', [4, 4, 4], [195, 195, 200]]]}],
                             "filed: [['Bench Press', [4, 4, 4], [195, 195, 200]]]"), ('no answer from the page', [], 'filed: None')):
        got = judge(by['after'], (rows, report(by['after'])))
        case('it fails with ' + what, got == said, got)
    moving = report(by['list'])
    moving['workout']['sheet'] = 'moving'
    case('a sheet still on its way fails', judge(by['list'], ([], moving)) == 'the sheet is list (moving)', judge(by['list'], ([], moving)))
    off = report(by['small-away'])
    off['shell']['root']['selected'] = 'log'
    case('the wrong tab fails', judge(by['small-away'], ([], off)) == 'the tab is log')
    asks = report(by['second'])
    asks['shell']['screens']['overlay']['confirm'] = 'c2'
    case('a question left open fails', judge(by['second'], ([], asks)) == 'a question is open')
    for what, row, said in (('a press that did not count', {'ev': 'workout.press', 'ok': True, 'counted': False}, 'workout.press: a press that did not count'),
                            ('a step that could not be made', {'ev': 'workout.press', 'ok': False, 'error': 'a sheet is over it'}, 'workout.press: a sheet is over it'),
                            ('a wait that ran out', {'ev': 'workout.wait', 'ok': False, 'error': 'it is moving'}, 'workout.wait: it is moving'),
                            ('a step the probe does not know', {'ev': 'unknownStep', 'op': 'workout.wave'}, 'unknownStep: workout.wave'),
                            ('a tab that never came', {'ev': 'waitTab', 'met': False}, 'waitTab: nothing came of it'),
                            ('a question nobody could answer', {'ev': 'confirm', 'tapped': False}, 'confirm: nothing came of it'),
                            ('a refusal of the page\'s', {'ev': 'intent', 'name': 'workout.set', 'outcome': 'failed(stale)'}, 'the page answered workout.set with failed(stale)')):
        got = judge(by['rest'], ([row], report(by['rest'])))
        case('it fails after ' + what, got == said, got)
    crossed = {'ev': 'intent', 'name': 'workout.act', 'outcome': 'refused stale'}
    case('the page saw the rest end first: no fault', judge(by['go'], ([crossed], report(by['go']))) == '')
    case('any other act refused there fails', judge(by['go'], ([dict(crossed, outcome='failed off')], report(by['go']))) == 'the page answered workout.act with failed off')
    case('refused so at another stop it fails', judge(by['rest'], ([crossed], report(by['rest']))) == 'the page answered workout.act with refused stale')
    case('what is no answer to a step is no fault', judge(by['rest'], ([{'ev': 'page', 'method': 'model', 'error': None}, {'ev': 'workout.press', 'ok': True, 'counted': True}, {'ev': 'intent', 'outcome': 'done'}], report(by['rest']))) == '')
    got = slices([{'ev': 'a'}, {'ev': 'state', 'label': 'first', 'n': 1}, {'ev': 'state', 'label': 'other'}, {'ev': 'b'}, {'ev': 'state', 'label': 'list', 'n': 2}], {'first', 'list'})
    case('a launch is read stop by stop', [[e['ev'] for e in got[k][0]] for k in ('first', 'list')] == [['a'], ['state', 'b']] and got['list'][1]['n'] == 2, got)

    # its shot, on made-up pictures of 402 x 874 points
    def picture(way=True, middle=True, button=True, water=0, sheet=0, small=False):
        paper, blue, ink = (247, 245, 239), (10, 67, 245), (20, 20, 20)

        def rgb(x, y):
            p, word = y / 3.0, (x // 12) % 4 == 0 and 60 < x < 1140
            ground = blue if p < water else paper
            if sheet and p > 874 - sheet:
                return ink if word and int(p) % 40 < 14 else paper
            if way and 100 < p < 130 or middle and 200 < p < 700 and int(p) % 50 < 20:
                return ink if word else ground
            if button and 780 < p < 836:
                return (paper if word and 800 < p < 818 else blue) if 60 < x < 1146 else ground
            if small and 742 < p < 786:
                return ink if word and 756 < p < 772 else ground
            return ground
        return 1206, 2622, rgb
    reads = lambda s, **k: undrawn(by[s], report(by[s]), 'x.png', lambda _p: picture(**k))
    case('a full workout with its way, its middle and its button is drawn, with the water half way down too', [reads('first'), reads('rest', water=430)] == ['', ''], [reads('first'), reads('rest', water=430)])
    for what, s, k, part in (('an empty screen', 'first', dict(way=False, middle=False, button=False), 'way'), ('nothing between the way and the button', 'first', dict(middle=False), 'middle'),
                             ('no big button', 'first', dict(button=False), 'button'), ('nothing but the water\'s edge', 'rest', dict(middle=False, water=430), 'middle'),
                             ('an empty small bar', 'small', {}, 'small bar'), ('a sheet with nothing on it', 'list', dict(middle=False, button=False), 'sheet')):
        got = reads(s, **k)
        case('it fails with ' + what, got.startswith('nothing drawn on the ' + part), got)
    case('the small bar and a sheet are read where they stand', [reads('small', small=True), reads('fix', sheet=420)] == ['', ''], [reads('small', small=True), reads('fix', sheet=420)])
    case('a shot that is not there fails', undrawn(by['first'], report(by['first']), '/nowhere.png') == 'no shot')
    taken = [('a', 10.0, 10.4), ('b', 10.4, 10.8), ('c', 10.8, 11.2), ('d', 11.2, 11.6)]
    case('the shot of "Go" is one that lies wholly inside its second', [the_go(taken, 10.7), the_go(taken, 10.2), the_go([('a', 10, 11.5)], 10.1), the_go([], 1)] == ['c', 'b', None, None],
         [the_go(taken, 10.7), the_go(taken, 10.2)])
    rows = [{'ev': 'workout.press', 'counted': True, 't': 1000}, {'ev': 'page', 'method': 'model', 'screen': 'coach', 't': 1010}, {'ev': 'page', 'method': 'model', 'screen': 'workout', 't': 1043},
            {'ev': 'page', 'method': 'model', 'screen': 'workout', 't': 1500}, {'ev': 'workout.press', 'counted': False, 't': 2000}, {'ev': 'page', 'method': 'model', 'screen': 'workout', 't': 2050}]
    case('how long an answer took: from a press that counted to the workout\'s next model', answered_in(rows) == [43], answered_in(rows))
    own, none = {'screens': ['log', 'workout']}, {'screens': ['log']}
    native = {'log': {'mode': 'native'}}
    case('it walks where the flag names the workout and the Log is native; a binary without it need not',
         [shoots(own, native), shoots(none, native), shoots(none, native, must=True)[0], shoots(own, {'log': {'mode': 'web'}})[0], shoots({}, native)[0]] == [(True, ''), (False, ''), False, False, False])
    case('from build 68 on iOS 26 or later the workout must be offered', [must_offer(*x) for x in (('68', 'iOS-26-5'), ('67', 'iOS-27-0'), ('68', 'iOS-18-5'), ('x', 'iOS-27-0'))] == [True, False, False, None])
    presses = [st for w in STOPS.values() for s in w for st in s['do'] if st['op'] == 'workout.press']
    case('every walk is presses and waits, and each stop that is not named otherwise waits until it stands', len(presses) > 25
         and all(x['op'] == 'workout.wait' for s, x in ((s, steps_of([s])[-3]) for w in STOPS.values() for s in w if not any(s['want'].get(k) for k in ('go', 'gone', 'visit', 'question', 'keys')))))

    # main() itself, on a made-up phone
    kept = {'a': 'b'}

    def run(flag=own, mode='native', spoil=None, bare=None, files=(), diff=(), shell='68', walks='main,odd,waiting'):
        def answer(name, steps):
            if name == 'keep':
                return [{'ev': 'js', 'label': 'kept', 'result': kept}, {'ev': 'js', 'label': 'flag', 'result': flag}, {'ev': 'state', 'label': 'at', 'log': {'mode': mode}}, {'ev': 'done'}]
            if name == 'same':
                return [{'ev': 'js', 'label': 'same', 'result': {'compared': 1, 'diff': list(diff)}}, {'ev': 'done'}]
            if name in ('put', 'leave'):
                return [{'ev': 'workout.press', 'counted': True, 'ok': True}, {'ev': 'done'}]
            if name == 'data':
                return [{'ev': 'js', 'label': 'data', 'result': {'today': 'Push', 'start': True}}, {'ev': 'done'}]
            out = []
            for st in steps:
                if st['op'] == 'state' and st['label'] in by:
                    r = report(by[st['label']])
                    if spoil:
                        spoil(st['label'], r)
                    out += logs(by[st['label']]) + [dict(r, wall=0)]
            return out + [{'ev': 'done'}]

        def drawn(s, _at, _path, _px=None):
            return 'nothing drawn' if s['shot'] == bare else ''
        with tempfile.TemporaryDirectory() as d:
            for f, text in files:
                with open(os.path.join(d, f), 'w') as o:
                    o.write(text)
            rc, said, launches = prt.played(main, ['--phone', 'A', '--out', d, '--rooms', 'heavyweight,dark', '--shell', shell, '--walks', walks], answer, {'undrawn': drawn, 'Shooter': None, 'soft_keys': lambda _sim: contextlib.nullcontext()})
            there = os.path.exists(os.path.join(d, 'workout-routes-kept.json'))
        return rc, [ln.strip() for ln in said.splitlines() if 'FAIL' in ln], [x[0] for x in launches], there, said
    got = run()
    case('main: a run that goes right walks each walk in each room and puts the phone\'s values back', got[0] == 0 and not got[1] and not got[3]
         and got[2] == ['keep'] + ['data', 'main', 'data', 'odd', 'data', 'leave', 'waiting'] * 2 + ['put', 'same'], got[:4])

    def no_rest(label, r):
        if label == 'rest':
            r['workout']['store']['model']['resting'] = False
    got = run(spoil=no_rest, walks='main')
    case('main: a face that is not the one asked for fails in both rooms, and the values still go back', got[0] == 1 and len(got[1]) == 3 and all('rest' in x for x in got[1][:2]) and got[2][-2:] == ['put', 'same'], got[:4])
    got = run(bare='go', walks='main')
    case('main: a shot with nothing on it fails, "Go" aside where none was taken in time', got[0] == 0, got[:2])
    got = run(bare='list', walks='main')
    case('main: a sheet with nothing on it fails', got[0] == 1 and len(got[1]) == 3, got[1])
    got = run(flag=none, shell='67')
    case('main: a build before 68 that offers none: nothing walked, nothing kept, exit 0', got[0] == 0 and got[2] == ['keep'] and not got[3], got[:4])
    got = run(flag=none)
    case('main: a build 68 whose flag does not name the workout fails', got[0] == 1 and got[2] == ['keep'] and 'must offer' in got[1][0], got[:4])
    got = run(diff=['kt_runs'], walks='waiting')
    case('main: values that are not back as they were fail, and stay in the file', got[0] == 1 and got[3], got[:4])
    mine = '{"phone": "A", "kept": {"c": "d"}}'
    got = run(files=[('workout-routes-kept.json', mine)], walks='waiting')
    case('main: what a run cut off had kept goes back first', got[0] == 0 and got[2][:3] == ['put', 'same', 'keep'], got[:4])
    for f in ('progress-routes-kept.json', 'log-routes-kept.json'):
        got = run(files=[(f, mine)])
        case('main: %s of this phone stops it before its first launch' % f, got[0] == 1 and got[2] == [], got[:4])
    print('workout-routes: %d cases, %s' % (n, '%d wrong' % len(bad) if bad else 'every verdict as expected'))
    return 1 if bad else 0


def main(argv=None):
    ap = argparse.ArgumentParser(description='The native workout walked through, each face shot once it stands.')
    ap.add_argument('--phone')
    ap.add_argument('--rooms', default='heavyweight,dark')
    ap.add_argument('--walks', default='main,odd,waiting')
    ap.add_argument('--out', default=os.path.join(HERE, '..', '..', 'screenshots', 'out', 'native'))
    ap.add_argument('--shell', default='', help='the app\'s build (CFBundleVersion); read from the app the phone holds when not given')
    ap.add_argument('--self-test', action='store_true')
    opts = ap.parse_args(argv)
    if opts.self_test:
        sys.exit(self_test())
    if not opts.phone:
        ap.error('--phone is needed (or --self-test)')
    out = os.path.abspath(opts.out)
    os.makedirs(out, exist_ok=True)
    sim, bad = (Shooter or glass.Sim)(opts.phone), []
    shell = opts.shell or lrt.build_of(sim.sh('xcrun', 'simctl', 'get_app_container', sim.udid, glass.BID, check=False).strip())
    rt, _name = sim.runtime()
    must = must_offer(shell, rt)
    if must is None:
        print('  FAIL  the app\'s build (%s) or the phone\'s runtime (%s) could not be read (pass --shell <CFBundleVersion>)' % (shell or 'not read', rt))
        sys.exit(1)

    def said(what, why):
        print('  %s  %s%s' % ('FAIL' if why else 'ok  ', what, ': ' + why if why else ''), flush=True)
        if why:
            bad.append(what)

    def put_back(kept):
        """The values put back, and read in a launch of their own: what differs then."""
        glass.probe(sim, 'put', [[wait(800), js('put', pst.RESTORE_JS, snap=kept, keyKind=prt.KEY, probeKey=pst.PROBE_KEY), wait(2500)]], [], None)
        ev = glass.probe(sim, 'same', [[wait(800), js('same', pst.SAME_JS, snap=kept, probeKey=pst.PROBE_KEY)]], [], None)
        now = (ev.first('js', label='same') or {}).get('result') or {}
        other = now.get('diff') if isinstance(now.get('diff'), list) else ['not read']
        said('what the phone held is back (%s values)' % now.get('compared'), ', '.join(other) + ' (kept in %s)' % kept_at if other else '')
        if not other:
            os.remove(kept_at)
    kept_at = os.path.join(out, 'workout-routes-kept.json')
    for f, tool in ((lrt.OTHER[0], lrt.OTHER[1]), (prt.OTHER[0], prt.OTHER[1])):
        theirs = prt.kept_other(os.path.join(out, f), opts.phone, tool)
        if theirs:
            print('  FAIL  ' + theirs)
            sys.exit(1)
    before, why = prt.kept_before(kept_at, opts.phone)
    if before:
        print('  a run before this one was cut off: what the phone held then goes back first')
        put_back(before)
        why = 'it is not all back' if bad else ''
    if why:
        print('  FAIL  ' + why)
        sys.exit(1)
    ev = glass.probe(sim, 'keep', [[wait(1000), js('kept', prt.KEEP_JS), js('flag', FLAG_JS), {'op': 'log.wait', 'path': [], 'ms': 8000}, state('at')]], ['-devNav', 'log'], None)
    kept, flag = (ev.first('js', label='kept') or {}).get('result'), (ev.first('js', label='flag') or {}).get('result') or {}
    here, why = shoots(flag, ev.state('at'), must)
    if why or not here:
        print('  FAIL  ' + why if why else '  this binary (build %s on %s) offers no native workout here: nothing to walk through' % (shell, rt))
        sys.exit(1 if why or ev.timedOut else 0)
    if not isinstance(kept, dict) or not kept:
        print('  FAIL  what the phone holds could not be read: nothing was changed')
        sys.exit(1)
    prt.keep_file(kept_at, opts.phone, kept)
    times = {'up': [], 'set': []}

    def walk(name, room, tail):
        """One walk in one room: its data, its launch, a verdict for every stop."""
        theme = [] if room == 'default' else ['-devTheme', room]
        ev = glass.probe(sim, 'data', [[wait(800), js('data', PLAN_JS, push=PUSH[name], asked=name != 'main'), wait(2500)]], [], None)
        got = (ev.first('js', label='data') or {}).get('result')
        if not isinstance(got, dict) or got.get('today') != 'Push':
            return said('%s (%s): the plan is on the phone' % (name, room), 'answer: %s' % str(got)[:200])
        if name == 'waiting':
            ev = glass.probe(sim, 'leave', [[{'op': 'log.wait', 'path': [], 'ms': 12000}, *LEAVE]], ['-devNav', 'log', *theme], None)
            said('%s (%s): a workout is left with a set done' % (name, room), 'the launch never ended' if ev.timedOut else unmade(ev))
        stops = STOPS[name]
        at = lambda label: os.path.join(out, 'workout-%s%s.png' % (label, tail))
        for s in stops:
            if os.path.exists(at(s['shot'])):
                os.remove(at(s['shot']))
        sim.burst = [os.path.basename(at(s['shot'])) for s in stops if s['want'].get('go')]
        with (soft_keys(sim) if any(s['want'].get('keys') for s in stops) else contextlib.nullcontext()):
            ev = glass.probe(sim, name, [steps_of(stops) + (CLEAR if name == 'waiting' else [])], ['-devNav', 'log', *theme], at, timeout=300)
        by = slices(ev, {s['shot'] for s in stops})
        for s in stops:
            got, path = by.get(s['shot']), at(s['shot'])
            if s['want'].get('go') and got:
                shot = the_go(getattr(sim, 'taken', ()), (got[1].get('wall') or 0) / 1000.0)
                if not shot:
                    said(os.path.basename(path), judge(s, got))
                    print('        no shot of "Go" lies inside its second: not shot')
                    continue
                os.replace(shot, path)
            said(os.path.basename(path), verdict(s, got, path))
        if ev.timedOut:
            said('%s (%s): the launch ended' % (name, room), 'never')
        first = next((e for e in ev if e.get('ev') == 'workout.wait'), None)
        if name != 'waiting' and first and first.get('ok'):
            times['up'].append(first.get('ms'))
        times['set'] += answered_in(ev)
    try:
        for i, room in enumerate(r for r in opts.rooms.replace(' ', ',').split(',') if r):
            for name in opts.walks.split(','):
                walk(name, room, '' if i == 0 else '-%d-%s' % (i + 1, room))
    finally:
        put_back(kept)
    for what, ms in (('from Start to the workout at rest on the glass', times['up']), ('from a press to its answer in the store', times['set'])):
        if ms:
            print('  %s: %s ms (%d of them, the longest %d)' % (what, sorted(ms)[len(ms) // 2], len(ms), max(ms)))
    print('  %s' % ('FAIL: %d of the native workout\'s checks' % len(bad) if bad else 'the native workout: every face drawn; look at the shots'))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
