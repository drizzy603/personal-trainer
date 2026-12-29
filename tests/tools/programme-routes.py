#!/usr/bin/env python3
"""The native programme for test-native.sh (build 69): every face of it in the real app, from Settings, the Log and Progress,
each change made as a finger makes it, read in the page's store, taken back by its Undo, and shot.

  programme-routes.py --phone UDID [--shell BUILD] [--rooms heavyweight,dark] [--walks plan,log,doors] [--out screenshots/out/native]
  programme-routes.py --self-test        # the judging on made-up launches (no simulator)

The app is the one the phone holds. A walk is one launch: its stops (STOPS) press what a finger would press, through
ShellProbe's `programme.*` steps, wait until the page stands there with nothing under way (`programme.wait`), and are shot.

  plan     Settings' Routines: this week, a later one, a lighter one, one that is over, another day, a day with nothing on it
           and what it starts with, an exercise and its numbers, for this week alone, saved, the list to swap it, what is
           found, the one that takes its place, the list to add one, the one that was added, another order
  log      the day's last workout, a set put right, one more set, an exercise that was left out, Back
  doors    the Log's whole programme, and Edit on the card of a day on Progress

A stop passes when every press of its counted, the app's own report says what the stop names (`want`: the page, the week, how
many exercises stand there, what lies on the sheet), the page's store holds what it names (`stored`), or after an Undo the
very bytes it held before (`back`), and its shot has something drawn where its parts stand.

Where the binary does not offer the native programme and need not (iOS below 26, a build before 69) there is nothing to
shoot: said, exit 0. From build 69 on iOS 26 or later a flag without it fails the run. The programme and the logs on the phone
are the run's own while it lasts and are put back at the end, read back in a launch of their own; what the first launch kept
is also in --out's programme-routes-kept.json until then (readable by this user alone): a run cut off half way loses nothing,
the next one on the same phone puts it back first, and a kept file of another of these tools for this phone stops the run.
The caller holds the simulators' lock (test-native.sh does). Exit 0 when every check passes, 1 when one fails.
"""
import argparse
import datetime
import importlib.util
import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))


def _load(name):
    spec = importlib.util.spec_from_file_location(name.replace('-', '_'), os.path.join(HERE, name + '.py'))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)       # nothing runs on import
    return m


wrt = _load('workout-routes')        # the native workout's walk: how a launch is read stop by stop, what a shot must show
lrt, prt, glass, pst = wrt.lrt, wrt.prt, wrt.glass, wrt.pst
state, js, wait = glass.state, glass.js, glass.wait
PROGRAMME_BUILD = 69                 # the first build with the native programme

# Twelve weeks of round loads that climb, weeks 4, 8 and 12 lighter; it is week 3 and today is a Push day. A Pull day with a
# lift that is held and one with the body alone, an Arms day with nothing on it, and last week's Push as it was done.
PLAN_JS = r"""
var d = function (n) { return addDays(todayISO(), -n); }, wd = (new Date().getDay() + 6) % 7;
if (typeof _runnerInProgress === 'function' && _runnerInProgress()) _runnerDraftGone();
['kt_runner_draft', 'kt_skips', 'kt_native_programme_off', 'kt_routine_next', 'kt_routine_backup', 'kt_measurements', 'kt_bw', 'kt_runs', 'kt_sports'].forEach(function (k) { localStorage.removeItem(k); });
setCustomRoutine(buildStarterRoutine({goal: 'muscle', days: 3, runs: 0, equip: 'full', exp: 1})); _startProgramme();
var cr = getCustomRoutine(), plan = ['Rest', 'Rest', 'Rest', 'Rest', 'Rest', 'Rest', 'Rest'];
plan[wd] = 'Push'; plan[(wd + 2) % 7] = 'Pull'; plan[(wd + 4) % 7] = 'Arms';
cr.weekPlan = plan; cr.weeks = Array.from({ length: 12 }, function (_, i) { return Object.assign(JSON.parse(JSON.stringify(cr.weeks[i % cr.weeks.length])), { wk: i + 1 }); });
var ex = function (name, sets, reps, weight, o) { return Object.assign({ name: name, sets: sets, reps: reps, weight: weight, rpe: 8, rest: 90 }, o || {}); };
cr.weeks.forEach(function (w, i) {
  var light = (i + 1) % 4 === 0, n = i - Math.floor(i / 4), up = function (from, step) { return light ? Math.round(from * 0.7 / 5) * 5 : from + step * n; };
  delete w.weekPlan; delete w.arms; w.legs = []; w.legs2 = [];
  w.bName = light ? 'Deload' : i < 4 ? 'Base Block' : i < 8 ? 'Strength Block' : 'Peak Block';
  w.push = [ex('Bench Press', 4, 6, up(165, 5), { isMain: true, rest: 150 }), ex('Cable Fly', 3, 12, up(25, 2.5), { ss: true }), ex('Triceps Pushdown', 3, 12, up(45, 2.5)), ex('Overhead Press', 3, 8, up(95, 2.5))];
  w.pull = [ex('Barbell Row', 4, 8, up(135, 5), { isMain: true }), ex('Pull Up', 3, 8, 0), ex('Plank', 3, 45, 0), ex('Face Pull', 3, 15, up(40, 2.5))];
  w.arms = [];
});
setCustomRoutine(cr);
localStorage.setItem('kt_week_monday', d(wd)); lsSet('kt_week', 3); currentWeek = 3;
lsSet('kt_sessions', [{ id: 1700000000002, date: d(7), type: 'Push', week: 2, note: '', prs: [], startedAt: 1, exercises: [
  { name: 'Bench Press', sets: 3, reps: [6, 6, 5], weight: 170, weightLog: [170, 170, 170], rpe: 8 }, { name: 'Overhead Press', sets: 2, reps: [8, 8], weight: 95, weightLog: [95, 95], rpe: 8 }] }]);
lsSet('kt_weights', { 'Bench Press': 170, 'Overhead Press': 95 }); lsSet('kt_milestones', {});
if (typeof recomputePRs === 'function') recomputePRs();
render();
return { today: getWeekPlan()[wd].type, push: getCustomRoutine().weeks[2].push.map(function (r) { return r.weight; }) };
"""
FLAG_JS = wrt.FLAG_JS
# What the page's store holds: this week's Push and the next working week's, the Arms day, the workout of last week.
STORED_JS = r"""
var w = getCustomRoutine().weeks, day = function (l) { return (l || []).map(function (r) { return r.name + ' ' + r.sets + 'x' + r.reps + ' ' + r.weight; }); };
return { now: day(w[2].push), later: day(w[4].push), arms: (w[2].arms || []).length,
         log: (lsGet('kt_sessions') || []).map(function (s) { return s.exercises.map(function (e) { return e.name + ' ' + [].concat(e.weightLog).join('/') + ' ' + [].concat(e.reps).join('/'); }); })[0] };
"""
# The very bytes of both, as one number each.
BYTES_JS = r"""
return ['kt_routine', 'kt_sessions'].map(function (k) { var s = localStorage.getItem(k) || '', h = 2166136261; for (var i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619); return s.length + ':' + (h >>> 0); });
"""


def press(what, **k):
    return dict({'op': 'programme.press', 'what': what}, **k)


def tap(name):
    return press('tap', id=name)


def stands(sheet=None, ms=12000, **k):
    """Until a page of the programme stands there read, with nothing under way, that on its sheet or no sheet."""
    return dict({'op': 'programme.wait', 'ms': ms}, **(dict(sheet=sheet, **k) if sheet else k))


def step(field, way=1):
    return {'op': 'programme.step', 'field': field, 'way': way}


UNDO = [{'op': 'undo'}, wait(900), stands()]                          # the toast's own button, and the page at rest again


def stop(shot, do, kind='plan', top=None, stored=None, back=False, gone=False, **want):
    """A face of the programme: how it is reached from the one before, and what must stand there. `stored`: what the page's
    store holds then (some of STORED_JS' answer); `back`: once this has been shot it is undone, and the bytes are those of the
    launch's start; `gone`: no page of it stands there any more."""
    return {'shot': shot, 'do': list(do), 'want': dict(want, kind=kind, top=top), 'stored': stored, 'back': back, 'gone': gone}


# Last week's workout stands in the month before while this one is not a week old.
LAST_MONTH = [] if datetime.date.today().day > 7 else [{'op': 'progress.press', 'id': 'month.back'}, wait(400)]
NOW = ['Bench Press 4x6 175', 'Cable Fly 3x12 30', 'Triceps Pushdown 3x12 50', 'Overhead Press 3x8 100']
LATER = ['Bench Press 4x6 180', 'Cable Fly 3x12 32.5', 'Triceps Pushdown 3x12 52.5', 'Overhead Press 3x8 102.5']
LOGGED = ['Bench Press 170/170/170 6/6/5', 'Overhead Press 95/95 8/8']
STOPS = {
    'plan': [
        stop('plan', [{'op': 'settings.press', 'id': 'programme.routines'}], week=3, rows=4, places=3, stored={'now': NOW, 'later': LATER}),
        stop('later', [press('week', n=11)], week=11, rows=4),
        stop('lighter', [press('week', n=4)], week=4, rows=4),
        stop('over', [press('week', n=1)], week=1, rows=4, movable=False),
        stop('pull', [press('week', n=3), press('day', i=1)], week=3, rows=4, places=4),
        stop('empty', [press('day', i=2), press('tick', i=1)], week=3, rows=0),
        stop('built', [press('build'), wait(300)], week=3, back=True),
        stop('lift', [press('day', i=0), press('lift', i=0)], top='lift', lift='open', can=False),
        stop('lift-typed', [step('load'), step('load')], top='lift', lift='typed', can=True),
        stop('lift-only', [press('answer', id='for', value='only')], top='lift', lift='typed', can=True),
        stop('lift-saved', [press('save'), wait(300)], rows=4, stored={'now': ['Bench Press 4x6 185'] + NOW[1:], 'later': LATER}, back=True),
        stop('lift-on', [press('lift', i=0), stands('lift'), step('load'), stands('lift'), press('save'), wait(300)], rows=4,
             stored={'now': ['Bench Press 4x6 180'] + NOW[1:], 'later': ['Bench Press 4x6 185'] + LATER[1:]}, back=True),
        stop('swap', [press('lift', i=3), stands('lift'), tap('menu.swap')], top='list'),
        stop('swap-found', [{'op': 'programme.look', 'value': 'dumbbell press'}, wait(300)], top='list'),
        stop('swapped', [press('pick', i=0)], top='lift', can=True),
        stop('swap-saved', [press('save'), wait(300)], rows=4, back=True),
        stop('add', [tap('add')], top='list'),
        stop('added', [press('pick', i=0), wait(300)], rows=5, back=True),
        stop('moved', [press('place', **{'from': 1, 'to': 0}), wait(300)], rows=4, stored={'now': [NOW[1], NOW[2], NOW[0], NOW[3]], 'later': [LATER[1], LATER[2], LATER[0], LATER[3]]}, back=True)],
    'log': [
        stop('log', [{'op': 'settings.press', 'id': 'programme.routines'}, stands(), tap('last')], kind='log', rows=2, stored={'log': LOGGED}),
        stop('set', [press('set', lift=0, set=2)], kind='log', top='set', can=False),
        stop('set-saved', [step('count'), press('save'), wait(300)], kind='log', rows=2, stored={'log': ['Bench Press 170/170/170 6/6/6', LOGGED[1]]}, back=True),
        stop('set-more', [press('set', lift=0, set=3)], kind='log', top='set', can=True),
        stop('set-added', [press('save'), wait(300)], kind='log', rows=2, stored={'log': ['Bench Press 170/170/170/170 6/6/5/5', LOGGED[1]]}, back=True),
        stop('left-out', [tap('add')], kind='log', top='list'),
        stop('left-out-set', [press('pick', i=0)], kind='log', top='set', can=True),
        stop('log-back', [press('close'), stands(), {'op': 'settings.back'}, wait(700)], week=3, rows=4)],
    'doors': [
        stop('door-log', [{'op': 'tapTab', 'tab': 'log'}, {'op': 'log.wait', 'path': [], 'ms': 12000}, {'op': 'log.press', 'id': 'thisweek'}, {'op': 'log.wait', 'path': ['thisweek'], 'ms': 8000},
                          {'op': 'log.press', 'id': 'pg:plan'}], week=3, rows=4),
        stop('door-progress', [{'op': 'tapTab', 'tab': 'progress'}, {'op': 'progress.wait', 'path': [], 'ms': 12000}, *LAST_MONTH, {'op': 'progress.press', 'id': 'day:#last'},
                               {'op': 'progress.wait', 'path': ['day'], 'ms': 8000}, {'op': 'progress.press', 'id': 'pg:#1'}], kind='log', rows=2)],
}
ROUTE = {'plan': 'settings', 'log': 'settings', 'doors': 'settings'}


def steps_of(stops):
    """A walk's phase for ShellProbe: a stop ends with its state, a mark to be shot, and its Undo where it has one."""
    # the page selects the launch route's own tab a moment after its hello: a tab tapped before that would be taken back
    out = [wait(1500), {'op': 'settings.wait', 'path': [], 'ms': 12000}, js('start', BYTES_JS)]
    for s in stops:
        w = s['want']
        out += s['do'] + [stands(w['top'], kind=w['kind'])]
        if s['stored']:
            out.append(js('stored', STORED_JS))
        out += [state(s['shot']), {'op': 'mark', 'label': s['shot'], 'hold': 2300}]
        if s['back']:
            out += UNDO + [js('back:' + s['shot'], BYTES_JS)]
    return out


# ── what the app says ────────────────────────────────────────────────────────────────────────────────────────────────

def judge(s, got, start=None, back=None):
    """What is wrong with a stop's own report, '' when nothing is. `got`: its slice, None where the launch never got there;
    `start`, `back`: the store's bytes at the launch's start and after this stop's Undo."""
    if got is None:
        return 'never reached'
    rows, at = got
    why = wrt.unmade(rows)
    if why:
        return why
    own = at.get('programme')
    if not isinstance(own, dict):
        return 'no page of the programme is on the glass'
    if own.get('sheet') != ('up' if s['want']['top'] else None):
        return 'the sheet is %s (%s)' % (own.get('top') or 'none', own.get('sheet'))
    for k, v in s['want'].items():
        if own.get(k) != v:
            return '%s: %s, not %s' % (k, own.get(k), v)
    if s['stored']:
        held = next((e.get('result') for e in reversed(rows) if e.get('ev') == 'js' and e.get('label') == 'stored'), None)
        for k, v in s['stored'].items():
            if not isinstance(held, dict) or held.get(k) != v:
                return 'the store holds %s: %s' % (k, held.get(k) if isinstance(held, dict) else held)
    if s['back'] and (not start or back != start):
        return 'after Undo the store is not what it was: %s, not %s' % (back, start)
    return ''


# ── what its shot shows ──────────────────────────────────────────────────────────────────────────────────────────────

WAY = 116                            # the page's own top, under the bar (points)
ROWS = {'page': 40, 'button': 8, 'sheet': 60}


def bands(s, at, tall):
    """Where a stop's shot must have ink: [(what, from, to, how many points of rows)], in points, on a screen that tall."""
    own = at.get('programme') or {}
    bar = ((glass.root_of(at).get('bar') or {}).get('frame') or {}).get('y') or tall - 83
    if s['want']['top']:
        return [('sheet', tall - (own.get('reach') or 0), tall, ROWS['sheet'])]
    over = own.get('over') or 0
    return [('page', WAY, bar - over, ROWS['page'])] + ([('button', bar - over, bar, ROWS['button'])] if over else [])


def undrawn(s, at, path, px=lrt.shot_px):
    """What is wrong with a stop's shot, '' when its parts are drawn."""
    got = wrt.scaled(px(path))
    if not got:
        return 'no shot' if not os.path.isfile(path) else 'the shot could not be read'
    for what, a, b, least in bands(s, at, got[1] / got[3]):
        n = wrt.inked(got, a, b)
        if n < least:
            return 'nothing drawn on the %s: %d pt of rows have ink between %d and %d' % (what, n, a, b)
    return ''


def shoots(flag, at, must=False):
    """Whether there is a native programme to walk through: (True, ''), (False, '') where the binary offers none and need
    not, or (False, why)."""
    if not isinstance(flag, dict) or 'screens' not in flag or not isinstance(at, dict):
        return False, 'the app gave no answer: whether it has the native programme was not read'
    offers = 'programme' in (flag['screens'] or [])
    if offers and (at.get('settings') or {}).get('mode') == 'native':
        return True, ''
    if offers:
        return False, 'the binary offers the native programme, and the Settings it is opened from is not the native one'
    return False, 'this build must offer the native programme here, and its flag does not name it (a switch, the policy or a verdict took it, or the binary lost it)' if must else ''


def must_offer(shell, runtime):
    """As log-routes.py's: whether this binary must offer the native programme here, None when that cannot be read."""
    got = lrt.must_offer(shell, runtime)
    return got if got is None else got and int(shell) >= PROGRAMME_BUILD


KEPT = 'programme-routes-kept.json'
OTHERS = ((lrt.OTHER[0], lrt.OTHER[1]), (prt.OTHER[0], prt.OTHER[1]), ('workout-routes-kept.json', 'workout-routes.py'))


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
    BYTES = ['9:1', '8:2']

    def report(s, **change):
        """The app's report at a stop where everything is right, with something changed."""
        w = s['want']
        own = {'kind': 'plan', 'week': 3, 'rows': 4, 'places': 3, 'movable': True, 'lift': None, 'can': None, 'sheet': 'up' if w['top'] else None, 'reach': 620 if w['top'] else 0, 'over': 60}
        own.update(w)
        own.update(change)
        return {'ev': 'state', 'label': s['shot'], 'programme': own, 'settings': {'mode': 'native'}, 'shell': {'root': {'selected': 'settings', 'bar': {'frame': {'x': 0, 'y': 791, 'w': 402, 'h': 83}}}}}
    held = lambda s, **k: [{'ev': 'js', 'label': 'stored', 'result': dict(s['stored'], **k)}] if s['stored'] else []
    wrong = [(k, why) for k, s in by.items() for why in [judge(s, (held(s), report(s)), BYTES, BYTES)] if why]
    case('every stop passes with the report it names', wrong == [], wrong)
    case('a stop the launch never got to fails', judge(by['lift'], None) == 'never reached')
    for what, s, change, said in (
            ('another week', 'later', {'week': 3}, 'week: 3, not 11'), ('an exercise too few', 'pull', {'rows': 3}, 'rows: 3, not 4'), ('a filed workout in its place', 'plan', {'kind': 'log'}, 'kind: log, not plan'),
            ('nothing on the sheet', 'lift', {'top': None, 'sheet': None}, 'the sheet is none (None)'), ('a sheet still on its way', 'lift', {'sheet': 'moving'}, 'the sheet is lift (moving)'),
            ('a sheet left over the page', 'built', {'top': 'lift', 'sheet': 'up'}, 'the sheet is lift (up)'), ('a change that cannot be saved', 'lift-typed', {'can': False}, 'can: False, not True'),
            ('a week that is over whose exercises can be moved', 'over', {'movable': True}, 'movable: True, not False')):
        got = judge(by[s], (held(by[s]), report(by[s], **change)), BYTES, BYTES)
        case('it fails with ' + what, got == said, got)
    got = judge(by['moved'], (held(by['moved'], now=NOW), report(by['moved'])), BYTES, BYTES)
    case('it fails with an order the store does not hold', got.startswith('the store holds now: '), got)
    got = judge(by['moved'], ([], report(by['moved'])), BYTES, BYTES)
    case('it fails with a store that gave no answer', got == 'the store holds now: None', got)
    for what, a, b in (('an Undo that left something', BYTES, ['9:1', '8:3']), ('an Undo nobody read', BYTES, None), ('a start nobody read', None, None)):
        got = judge(by['added'], ([], report(by['added'])), a, b)
        case('it fails with ' + what, got.startswith('after Undo the store is not what it was'), got)
    none = dict(report(by['plan']), programme=None)
    case('no page of it at all fails', judge(by['plan'], ([], none)) == 'no page of the programme is on the glass')
    got = judge(by['added'], ([{'ev': 'programme.press', 'ok': True, 'counted': False}], report(by['added'])), BYTES, BYTES)
    case('a press that did not count fails', got == 'programme.press: a press that did not count', got)

    # its shot, on made-up pictures of 402 x 874 points
    def picture(page=True, button=True, sheet=0):
        paper, ink = (247, 245, 239), (20, 20, 20)

        def rgb(x, y):
            p, word = y / 3.0, (x // 12) % 4 == 0 and 60 < x < 1140
            if sheet and p > 874 - sheet:
                return ink if word and int(p) % 40 < 14 else paper
            if page and 130 < p < 700 and int(p) % 50 < 20 or button and 740 < p < 782:
                return ink if word else paper
            return paper
        return 1206, 2622, rgb
    reads = lambda s, **k: undrawn(by[s], report(by[s]), 'x.png', lambda _p: picture(**k))
    case('a page with its button, and a sheet, are drawn', [reads('plan'), reads('lift', page=False, button=False, sheet=620)] == ['', ''], [reads('plan'), reads('lift', sheet=620)])
    for what, s, k, part in (('an empty page', 'plan', dict(page=False), 'page'), ('no button', 'plan', dict(button=False), 'button'), ('an empty sheet', 'lift', dict(page=False, button=False), 'sheet')):
        got = reads(s, **k)
        case('it fails with ' + what, got.startswith('nothing drawn on the ' + part), got)
    own, no = {'screens': ['settings', 'programme']}, {'screens': ['settings']}
    native = {'settings': {'mode': 'native'}}
    case('it walks where the flag names the programme and Settings is native; a binary without it need not',
         [shoots(own, native), shoots(no, native), shoots(no, native, must=True)[0], shoots(own, {'settings': {'mode': 'web'}})[0], shoots({}, native)[0]] == [(True, ''), (False, ''), False, False, False])
    case('from build 69 on iOS 26 or later it must be offered', [must_offer(*x) for x in (('69', 'iOS-26-5'), ('68', 'iOS-27-0'), ('69', 'iOS-18-5'), ('x', 'iOS-27-0'))] == [True, False, False, None])
    case('each stop waits until its page stands before it is read', all(steps_of([s])[3:][len(s['do'])]['op'] == 'programme.wait' for s in by.values()))
    case('a launch taps nothing in its first moment', steps_of(STOPS['doors'])[0] == {'op': 'wait', 'ms': 1500} and steps_of(STOPS['doors'])[1]['op'] == 'settings.wait', steps_of(STOPS['doors'])[:2])

    # main() itself, on a made-up phone
    kept = {'a': 'b'}

    def run(flag=own, spoil=None, bare=None, files=(), diff=(), shell='69', walks='plan,log,doors', after=BYTES):
        def answer(name, steps):
            if name == 'keep':
                return [{'ev': 'js', 'label': 'kept', 'result': kept}, {'ev': 'js', 'label': 'flag', 'result': flag}, {'ev': 'state', 'label': 'at', 'settings': {'mode': 'native'}}, {'ev': 'done'}]
            if name == 'same':
                return [{'ev': 'js', 'label': 'same', 'result': {'compared': 1, 'diff': list(diff)}}, {'ev': 'done'}]
            if name == 'data':
                return [{'ev': 'js', 'label': 'data', 'result': {'today': 'Push', 'push': [175, 30, 50, 100]}}, {'ev': 'done'}]
            out = []
            for st in steps:
                if st['op'] == 'js' and st['label'] == 'start':
                    out.append({'ev': 'js', 'label': 'start', 'result': BYTES})
                elif st['op'] == 'js' and st['label'].startswith('back:'):
                    out.append({'ev': 'js', 'label': st['label'], 'result': after})
                elif st['op'] == 'state' and st['label'] in by:
                    r = report(by[st['label']])
                    if spoil:
                        spoil(st['label'], r)
                    out += held(by[st['label']]) + [r]
            return out + [{'ev': 'done'}]
        with tempfile.TemporaryDirectory() as d:
            for f, text in files:
                with open(os.path.join(d, f), 'w') as o:
                    o.write(text)
            rc, said, launches = prt.played(main, ['--phone', 'A', '--out', d, '--rooms', 'heavyweight,dark', '--shell', shell, '--walks', walks], answer,
                                            {'undrawn': lambda s, _at, _path, _px=None: 'nothing drawn' if s['shot'] == bare else ''})
            there = os.path.exists(os.path.join(d, KEPT))
        return rc, [ln.strip() for ln in said.splitlines() if 'FAIL' in ln], [x[0] for x in launches], there, said
    got = run()
    case('main: a run that goes right walks each walk in each room and puts the phone\'s values back', got[0] == 0 and not got[1] and not got[3]
         and got[2] == ['keep'] + ['data', 'plan', 'data', 'log', 'data', 'doors'] * 2 + ['put', 'same'], got[:4])

    def one_less(label, r):
        if label == 'added':
            r['programme']['rows'] = 4
    got = run(spoil=one_less, walks='plan')
    case('main: a face that is not the one asked for fails in both rooms, and the values still go back', got[0] == 1 and len(got[1]) == 3 and all('added' in x for x in got[1][:2]) and got[2][-2:] == ['put', 'same'], got[:4])
    got = run(after=['9:1', '8:9'], walks='log')
    case('main: an Undo that is not one fails', got[0] == 1 and len(got[1]) == 5, got[1])
    got = run(bare='add', walks='plan')
    case('main: a sheet with nothing on it fails', got[0] == 1 and len(got[1]) == 3, got[1])
    got = run(flag=no, shell='68')
    case('main: a build before 69 that offers none: nothing walked, nothing kept, exit 0', got[0] == 0 and got[2] == ['keep'] and not got[3], got[:4])
    got = run(flag=no)
    case('main: a build 69 whose flag does not name it fails', got[0] == 1 and got[2] == ['keep'] and 'must offer' in got[1][0], got[:4])
    got = run(diff=['kt_runs'], walks='doors')
    case('main: values that are not back as they were fail, and stay in the file', got[0] == 1 and got[3], got[:4])
    mine = '{"phone": "A", "kept": {"c": "d"}}'
    got = run(files=[(KEPT, mine)], walks='doors')
    case('main: what a run cut off had kept goes back first', got[0] == 0 and got[2][:3] == ['put', 'same', 'keep'], got[:4])
    for f, _tool in OTHERS:
        got = run(files=[(f, mine)])
        case('main: %s of this phone stops it before its first launch' % f, got[0] == 1 and got[2] == [], got[:4])
    print('programme-routes: %d cases, %s' % (n, '%d wrong' % len(bad) if bad else 'every verdict as expected'))
    return 1 if bad else 0


def main(argv=None):
    ap = argparse.ArgumentParser(description='The native programme walked through, each face shot once it stands.')
    ap.add_argument('--phone')
    ap.add_argument('--rooms', default='heavyweight,dark')
    ap.add_argument('--walks', default='plan,log,doors')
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
    sim, bad = glass.Sim(opts.phone), []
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
    kept_at = os.path.join(out, KEPT)
    for f, tool in OTHERS:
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
    ev = glass.probe(sim, 'keep', [[wait(1000), js('kept', prt.KEEP_JS), js('flag', FLAG_JS), {'op': 'settings.wait', 'path': [], 'ms': 8000}, state('at')]], ['-devNav', 'settings'], None)
    kept, flag = (ev.first('js', label='kept') or {}).get('result'), (ev.first('js', label='flag') or {}).get('result') or {}
    here, why = shoots(flag, ev.state('at'), must)
    if why or not here:
        print('  FAIL  ' + why if why else '  this binary (build %s on %s) offers no native programme here: nothing to walk through' % (shell, rt))
        sys.exit(1 if why or ev.timedOut else 0)
    if not isinstance(kept, dict) or not kept:
        print('  FAIL  what the phone holds could not be read: nothing was changed')
        sys.exit(1)
    prt.keep_file(kept_at, opts.phone, kept)

    def walk(name, room, tail):
        """One walk in one room: its data, its launch, a verdict for every stop."""
        theme = [] if room == 'default' else ['-devTheme', room]
        ev = glass.probe(sim, 'data', [[wait(800), js('data', PLAN_JS), wait(2500)]], [], None)
        got = (ev.first('js', label='data') or {}).get('result')
        if not isinstance(got, dict) or got.get('push') != [175, 30, 50, 100]:
            return said('%s (%s): the programme is on the phone' % (name, room), 'answer: %s' % str(got)[:200])
        stops = STOPS[name]
        at = lambda label: os.path.join(out, 'programme-%s%s.png' % (label, tail))
        for s in stops:
            if os.path.exists(at(s['shot'])):
                os.remove(at(s['shot']))
        ev = glass.probe(sim, name, [steps_of(stops)], ['-devNav', ROUTE[name], *theme], at, timeout=300)
        by, told = wrt.slices(ev, {s['shot'] for s in stops}), {e.get('label'): e.get('result') for e in ev if e.get('ev') == 'js'}
        for s in stops:
            got, path = by.get(s['shot']), at(s['shot'])
            said(os.path.basename(path), judge(s, got, told.get('start'), told.get('back:' + s['shot'])) or undrawn(s, got[1], path))
        if ev.timedOut:
            said('%s (%s): the launch ended' % (name, room), 'never')
    try:
        for i, room in enumerate(r for r in opts.rooms.replace(' ', ',').split(',') if r):
            for name in opts.walks.split(','):
                walk(name, room, '' if i == 0 else '-%d-%s' % (i + 1, room))
    finally:
        put_back(kept)
    print('  %s' % ('FAIL: %d of the native programme\'s checks' % len(bad) if bad else 'the native programme: every face drawn, every change taken back; look at the shots'))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
