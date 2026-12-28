#!/usr/bin/env python3
"""The native Progress' screens for test-native.sh (build 66): the main screen with nothing logged, the main screen with
logs, and each page behind it, one launch on its dev route each, shot once the app says it is drawn.

  progress-routes.py --phone UDID [--rooms heavyweight,dark] [--out screenshots/out/native]
  progress-routes.py --self-test        # the judging on made-up launches (no simulator)

The app is the one the phone holds. A route is `-devNav progress` or `-devNav progress/<page>`, which the page hands to the
native tab as a place to go to. The shot waits for ShellProbe's `progress.wait {path}` (the screen's content there, its
pages open, its stack at rest), not for a set time: a route that never gets there fails the run, and its shot is of
whatever stood there instead. A launch passes with the pages it asked for open and something drawn in them: blocks in the
store, and in the shot, between the title and the tab bar, more than INK of the pixels ink (a day's card lies
over the main screen, dimmed: whether the card itself is blank only a look at its shot says). The run also
wants every kind of block Progress' own screens are made of (OWN_KINDS, FPCore's ProgressModel.kinds, as far as the flag's
`progress.kinds` names them) on one screen at least, and every page the bundled page has (`_PRG_PAGES`) on the list below,
so a new one is not left out in silence. From build 67 the flag names the native Log's kinds of block too (that binary
draws every kind on either tab): those are said, and stand on log-routes.py's shots.

Your week is there on Sundays alone: on another day it is said and not shot. Where the binary does not offer the native
Progress (iOS below 26, a binary before 66, the screen switched off: the flag names no `progress.kinds`) there is nothing to
shoot here: said, exit 0, and test-native.sh's own progress routes show the page's screens. Where it offers it and the tab
is the page's all the same (its model failed, the present was refused, the root fell back), or the app gave no answer, the
run fails.

The logs on the phone are the run's own while it lasts (three weeks of lifts, two runs, an old activity, weigh-ins, goals)
and are put back at the end, read back in a launch of their own; what the first launch kept is also in --out's
progress-routes-kept.json until then (readable by this user alone), so a run cut off half way loses nothing: the next one on
the same phone puts it back first. A kept file of another phone, or one that cannot be read, stops the run. So does
log-routes.py's kept file (log-routes-kept.json in --out) of this phone, or one that does not say whose it is: that tool's
run was cut off, the logs on the phone are its own, and it puts the real ones back at its next run (one of another phone
stops nothing). The caller holds the simulators' lock (test-native.sh does). Exit 0 when every check passes, 1 when one
fails.
"""
import argparse
import contextlib
import datetime
import importlib.util
import io
import json
import os
import re
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))


def _load(name):
    spec = importlib.util.spec_from_file_location(name.replace('-', '_'), os.path.join(HERE, name + '.py'))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)       # nothing runs on import
    return m


glass = _load('tab-glass')           # its probe (one launch, a shot at every mark), its steps and native-store.py's Sim
chat = _load('native-chat')          # a shot's pixels, through macOS's own sips
pst = _load('probe-selftest')        # how a run keeps what the phone holds and puts it back
state, js, wait, mark = glass.state, glass.js, glass.wait, glass.mark

# What the phone holds, as probe-selftest.py keeps it and puts it back: every value of the page's but the key, which is
# neither read nor touched here (KEY).
KEEP_JS = pst.U16 + r"""
var o = {}, keys = [];
for (var i = 0; i < localStorage.length; i++) keys.push(localStorage.key(i));
keys.forEach(function (k) { if (kept(k)) o[u16(k)] = u16(localStorage.getItem(k)); });
return o;
"""
KEY = 'other'
NOTHING_JS = """
['kt_sessions', 'kt_runs', 'kt_sports', 'kt_bw', 'kt_prs', 'kt_weights', 'kt_routine', 'kt_week', 'kt_week_monday', 'kt_final_since',
 'kt_bench_goal', 'kt_squat_goal', 'kt_5k_goal', 'kt_run_goal', 'kt_bw_goal', 'kt_bw_goal_set', 'kt_milestones'].forEach(function (k) { localStorage.removeItem(k); });
return true;
"""
LOGS_JS = r"""
var d = function (n) { return addDays(todayISO(), -n); };
var lift = function (id, n, type, name, w) { return { id: id, date: d(n), type: type, week: 3, note: n === 2 ? 'Slept well' : '', prs: [],
  exercises: [{ name: name, sets: 3, reps: [6, 6, 5], weight: w, weightLog: [w, w, w], rpe: 8 }] }; };
var wd = (new Date().getDay() + 6) % 7;
setCustomRoutine(buildStarterRoutine({goal: 'muscle', days: 3, runs: 0, equip: 'full', exp: 1})); _startProgramme();
localStorage.setItem('kt_week_monday', d(wd)); lsSet('kt_week', 3);
lsSet('kt_sessions', [lift(1700000000004, 2, 'Push', 'Bench Press', 165), lift(1700000000003, 6, 'Legs', 'Back Squat', 215),
  lift(1700000000002, 9, 'Push', 'Bench Press', 160), lift(1700000000001, 16, 'Push', 'Bench Press', 150), lift(1700000000000, 20, 'Legs', 'Back Squat', 200)]);
lsSet('kt_runs', [{ id: 1700000000006, date: d(1), distance: 5.2, time: '27:30', type: 'easy', note: '' },
  { id: 1700000000005, date: d(11), distance: 21.1, time: '1:58:00', type: 'long', note: '' }]);
lsSet('kt_milestones', { 'km-25': d(11) });        // Milestones is a page once one is earned
lsSet('kt_sports', [{ id: 1700000000007, date: d(40), type: 'Tennis', duration: 60, notes: '' }]);
lsSet('kt_bw', [{ id: 1700000000010, date: d(1), weight: 182 }, { id: 1700000000009, date: d(8), weight: 183.4 }, { id: 1700000000008, date: d(15), weight: 184 }]);
lsSet('kt_bench_goal', 185);
return true;
"""
ASK_JS = "return { pages: typeof _PRG_PAGES === 'object' ? Object.keys(_PRG_PAGES) : null, kinds: ((window.__FP_SHELL || {}).progress || {}).kinds || null };"
LIFT = 'Bench Press'


def routes(today):
    """[(the shot's name, the route, the pages open)], one for each page of `_PRG_PAGES`."""
    named = {'day': 'day', 'lift': 'lift:' + LIFT, 'records': 'records:' + LIFT}      # progress/day is the newest day with a log
    pages = ['day', 'lift', 'records', 'lifts', 'week', 'pace', 'weight', 'goals', 'milestones', 'activities', 'totals', 'recap']
    out = [('progress-empty', 'progress', []), ('progress-native', 'progress', [])]
    return out + [('progress-page-' + p, 'progress/' + named.get(p, p), [p]) for p in pages if p != 'recap' or today.weekday() == 6]


INK = 0.003          # a page's shot: more of it than this is ink (a blank one 0, the emptiest page 0.008)


def share(w, h, rgb, step=6):
    """How much of a shot, between the title and the tab bar, is ink (0 to 1): far from its commonest colour, as words, lines
    and marks are and an empty card is not."""
    seen = [rgb(x, y) for y in range(round(h * 0.132), round(h * 0.891), step) for x in range(0, w, step)]
    ground = max(set(seen), key=seen.count)
    return sum(1 for p in seen if max(abs(a - b) for a, b in zip(p, ground)) > 40) / len(seen)


def blank(path):
    """What is wrong with a shot, '' when something is drawn on it."""
    px = chat.bmp_px(chat.nsh.png_bmp(path)) if os.path.isfile(path) else None
    if not px:
        return 'no shot' if not os.path.isfile(path) else 'the shot could not be read'
    n = share(*px)
    return '' if n > INK else 'a blank page: %.1f%% of it is ink' % (100 * n)


def shoots(ask, at):
    """Whether there is a native Progress to shoot: (True, ''), (False, '') where the binary offers none, or (False, why)
    where it offers one that is not there, or nothing was read."""
    if not isinstance(ask, dict) or 'kinds' not in ask or not isinstance(at, dict):
        return False, 'the app gave no answer: whose the Progress tab is was not read'
    mode = (at.get('progress') or {}).get('mode')
    if mode == 'native':
        return True, ''
    return False, 'the binary offers the native Progress, and the tab is %s' % ('the page\'s' if mode else 'on no tab root') if ask['kinds'] else ''


def kept_before(path, phone):
    """The values a run cut off half way left in `path`: (values or None, '' or why the run must stop)."""
    if not os.path.exists(path):
        return None, ''
    try:
        with open(path) as f:
            o = json.load(f)
        if o['phone'] != phone:
            return None, '%s holds what phone %s held before a run that was cut off: run it there, or put the file away' % (path, o['phone'])
        if not o['kept'] or not isinstance(o['kept'], dict):
            raise ValueError('no values')
        return o['kept'], ''
    except (OSError, ValueError, KeyError, TypeError) as e:
        return None, '%s, of a run that was cut off, cannot be read (%s): look at it, or put it away' % (path, type(e).__name__)


OTHER = ('log-routes-kept.json', 'log-routes.py')      # the tool that keeps the same values in the same folder, and its file


def kept_other(path, phone, tool):
    """The other tool's kept file: '' or why this run must stop before it changes anything. A run of that tool on this phone
    was cut off and the phone still holds its logs: kept here as what the phone held, they would go back in the place of
    the real values. A file of another phone is that phone's and nothing to this run; one that does not say whose it is
    stops it."""
    if not os.path.exists(path):
        return ''
    try:
        with open(path) as f:
            who = json.load(f)['phone']
        if not isinstance(who, str) or not who:
            raise ValueError('no phone')
    except (OSError, ValueError, KeyError, TypeError) as e:
        return '%s, of a %s run that was cut off, cannot be read (%s): look at it, or put it away' % (path, tool, type(e).__name__)
    if who != phone:
        return ''
    return '%s is there, of a %s run on this phone that was cut off: run that tool first, it puts its values back' % (path, tool)


def keep_file(path, phone, kept):
    """Written whole or not at all, for this user alone."""
    fd = os.open(path + '.new', os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, 'w') as f:
        json.dump({'phone': phone, 'kept': kept}, f)
    os.replace(path + '.new', path)


# The kinds of block Progress' own screens are made of: FPCore's ProgressModel.kinds (the self-test holds the two together).
# Build 66's flag names exactly these. A binary with the native Log draws every kind on either tab, so from build 67
# `progress.kinds` names the Log's seven too, which no screen of Progress holds: they stand on log-routes.py's shots.
OWN_KINDS = ('bars', 'big', 'curve', 'empty', 'log', 'month', 'note', 'rows', 'stepper', 'tiles')


def unseen(flag, seen):
    """What the run's shots left out: (the kinds of Progress' own that the flag names and that stood on no screen of the
    run, the kinds the flag names beside Progress' own: the native Log's, said and left to log-routes.py). A flag that
    was not read, or that names none of Progress' own kinds, leaves nothing to judge: that fails too."""
    if not flag:
        return ['none read'], []
    own = set(flag) & set(OWN_KINDS)
    if not own:
        return ['none of Progress\' own kinds is in the flag: %s' % ', '.join(sorted(flag))], []
    return sorted(own - set(seen)), sorted(set(flag) - set(OWN_KINDS))


def judge(name, path, ev):
    """What is wrong with a route's launch, '' when nothing is."""
    w, own = ev.first('progress.wait') or {}, (ev.state('at') or {}).get('progress') or {}
    if ev.timedOut:
        return 'the launch never ended'
    if w.get('ok') is not True:
        return 'never drawn: %s' % (w.get('error') or 'no answer')
    here = (own.get('path') or []) + ([own['card']] if own.get('card') else [])
    if here != path:
        return 'open: %s' % (' > '.join(here) or 'the main screen')
    if not own.get('blocks'):
        return 'nothing drawn'
    return '' if ('empty' in own['blocks']) == (name == 'progress-empty') else 'blocks: %s' % ', '.join(own['blocks'])


def played(main, argv, answer, names):
    """For the self-tests: `main` run for real on a made-up phone, and then (how it ended, what it printed, its launches as
    [(name, steps, arguments)]). `answer(name, steps)` gives a launch's rows, None one that never ended; `names` are
    stand-ins put in `main`'s own module for the length of the run. `ran(launches)` says them short."""
    asked, out, g = [], io.StringIO(), main.__globals__

    class Phone:
        def __init__(self, udid):
            self.udid = udid

        def runtime(self):
            return 'iOS-27-0', 'made up'

    def probe(_sim, name, phases, args, _shots, timeout=0):
        asked.append((name, phases[0], list(args)))
        rows = answer(name, phases[0])
        ev = glass.ns.Events(rows or [])
        ev.timedOut = rows is None
        return ev
    was, own = (glass.Sim, glass.probe), {k: g[k] for k in names}
    glass.Sim, glass.probe = Phone, probe
    g.update(names)
    try:
        with contextlib.redirect_stdout(out):
            try:
                main(argv)
                rc = 0
            except SystemExit as e:
                rc = e.code or 0
    finally:
        glass.Sim, glass.probe = was
        g.update(own)
    return rc, out.getvalue(), asked


def ran(launches, nothing):
    """Launches in a few words each: `data` with which logs it puts in, a route with its room, and whether it waits for a form."""
    out = []
    for name, steps, args in launches:
        put = [s['src'] == nothing for s in steps if s.get('label') == 'data']
        opt = dict(zip(args[::2], args[1::2]))
        out.append(name + (' none' if put[0] else ' logs') if put else ' '.join([name] + [opt[k] for k in ('-devNav', '-devTheme') if k in opt] + ['form'] * any(s.get('form') for s in steps)))
    return out


def self_test():
    bad, n = [], 0
    right = [dict(ev='progress.wait', ok=True, ms=300),
             dict(ev='state', label='at', progress={'path': ['week'], 'card': None, 'blocks': ['stepper']}), dict(ev='done')]

    def made(rows, late=False):
        ev = glass.ns.Events(rows)
        ev.timedOut = late
        return ev

    def with_(i, **kw):
        rows = [dict(r) for r in right]
        rows[i].update(kw)
        return rows
    own = right[1]['progress']
    cases = [
        ('a page drawn', 'p', ['week'], made(right), ''),
        ('a day drawn as a card', 'p', ['day'], made(with_(1, progress=dict(own, path=[], card='day', blocks=['log']))), ''),
        ('the main screen with nothing logged', 'progress-empty', [], made(with_(1, progress=dict(own, path=[], blocks=['empty', 'rows']))), ''),
        ('a launch that never ended', 'p', ['week'], made(right, late=True), 'the launch never ended'),
        ('a page that never came', 'p', ['week'], made(with_(0, ok=False, error='open: the main screen')), 'never drawn: open: the main screen'),
        ('another page', 'p', ['week'], made(with_(1, progress=dict(own, path=['goals']))), 'open: goals'),
        ('nothing on it', 'p', ['week'], made(with_(1, progress=dict(own, blocks=[]))), 'nothing drawn'),
        ('the empty screen where logs should be', 'progress-native', [], made(with_(1, progress=dict(own, path=[], blocks=['empty']))), 'blocks: empty'),
        ('no probe at all', 'p', ['week'], made([]), 'never drawn: no answer'),
    ]
    for what, name, path, ev, want in cases:
        n += 1
        got = judge(name, path, ev)
        print('%s  %s%s' % ('ok  ' if got == want else 'FAIL', what, '' if got == want else ' -- %r' % got))
        if got != want:
            bad.append(what)
    def case(what, ok, detail=''):
        nonlocal n
        n += 1
        print('%s  %s%s' % ('ok  ' if ok else 'FAIL', what, '' if ok else ' -- %r' % (detail,)))
        if not ok:
            bad.append(what)
    offers, none = {'pages': ['week'], 'kinds': ['month']}, {'pages': ['week'], 'kinds': None}
    case('the native tab is shot', shoots(offers, {'progress': {'mode': 'native'}}) == (True, ''))
    case('a binary that offers none is no fault, on the tab root or the classic one', [shoots(none, x) for x in ({'progress': {'mode': 'web'}}, {'progress': None})] == [(False, '')] * 2)
    for what, a, at in (('offered, and the tab is the page\'s', offers, {'progress': {'mode': 'web'}}), ('offered, and no tab root', offers, {'progress': None}),
                        ('no state', offers, None), ('no answer of the page', {}, {'progress': {'mode': 'web'}}), ('neither', {}, None)):
        case('a run fails where: ' + what, shoots(a, at)[0] is False and bool(shoots(a, at)[1]), shoots(a, at))
    paper, white, ink = (247, 245, 239), (255, 255, 255), (20, 20, 20)
    for what, rgb, want in (('a page with a line of words', lambda x, y: ink if 400 < y < 440 and x < 900 and (x // 9) % 2 else paper, False),
                            ('a title and a tab bar alone', lambda x, y: ink if y < 330 or y > 2370 else paper, True),
                            ('an empty card', lambda x, y: white if 400 < y < 700 and 50 < x < 1150 else paper, True)):
        case('%s: %s' % (what, 'blank' if want else 'drawn'), (share(1206, 2622, rgb) <= INK) == want, share(1206, 2622, rgb))
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, 'kept.json')
        case('no kept file: nothing to put back', kept_before(p, 'A') == (None, ''))
        keep_file(p, 'A', {'a': 'b'})
        case('a kept file of this phone is put back first; one of another phone stops the run', kept_before(p, 'A') == ({'a': 'b'}, '') and kept_before(p, 'B')[0] is None and bool(kept_before(p, 'B')[1])
             and os.stat(p).st_mode & 0o777 == 0o600, (kept_before(p, 'A'), kept_before(p, 'B')))
        for text in ('{"phone": "A", "ke', '[]', '{"phone": "A", "kept": {}}'):
            with open(p, 'w') as f:
                f.write(text)
            case('a kept file that cannot be read stops the run: %s' % text, kept_before(p, 'A')[0] is None and bool(kept_before(p, 'A')[1]), kept_before(p, 'A'))
        other = globals().get('kept_other') or (lambda *_a: 'no kept_other')
        q = os.path.join(d, 'log-routes-kept.json')
        case('no kept file of the other tool: nothing in the way', other(q, 'A', 'log-routes.py') == '', other(q, 'A', 'log-routes.py'))
        keep_file(q, 'A', {'a': 'b'})
        said = other(q, 'A', 'log-routes.py')
        case('the other tool\'s kept file of this phone stops the run, naming the file and the tool to run first',
             q in said and 'log-routes.py' in said and 'run that tool first' in said, said)
        case('the other tool\'s kept file of another phone is that phone\'s: nothing in the way', other(q, 'B', 'log-routes.py') == '', other(q, 'B', 'log-routes.py'))
        for text in ('{"phone": "A", "ke', '[]', '{}', '{"phone": 5, "kept": {"a": "b"}}', '{"phone": "", "kept": {"a": "b"}}'):
            with open(q, 'w') as f:
                f.write(text)
            case('the other tool\'s kept file that does not say whose it is stops the run on either phone: %s' % text,
                 all('cannot be read' in other(q, x, 'log-routes.py') for x in ('A', 'B')), [other(q, x, 'log-routes.py') for x in ('A', 'B')])
    own = ['bars', 'big', 'curve', 'empty', 'log', 'month', 'note', 'rows', 'stepper', 'tiles']
    logs = ['ask', 'buttons', 'coach', 'exercises', 'facts', 'line', 'notice']
    case('build 66\'s flag, every kind on a screen: nothing left out', unseen(own, set(own)) == ([], []), unseen(own, set(own)))
    case('build 66\'s flag, one kind on no screen: named', unseen(own, set(own) - {'curve'}) == (['curve'], []), unseen(own, set(own) - {'curve'}))
    case('build 67\'s flag names the Log\'s kinds too (a binary with the native Log draws all of them on either tab): Progress\' own on its '
         'screens is all this run can show, and the others are said as the Log\'s', unseen(sorted(own + logs), set(own)) == ([], logs),
         unseen(sorted(own + logs), set(own)))
    case('build 67\'s flag, one of Progress\' own kinds on no screen: named, whatever else stood there',
         unseen(sorted(own + logs), (set(own) - {'bars'}) | {'notice'}) == (['bars'], logs), unseen(sorted(own + logs), (set(own) - {'bars'}) | {'notice'}))
    case('a flag whose kinds were not read fails the run', unseen(None, set(own))[0] == ['none read'] and unseen([], set(own))[0] == ['none read'],
         (unseen(None, set(own)), unseen([], set(own))))
    case('a flag that names none of Progress\' own kinds fails the run: nothing would be judged', bool(unseen(logs, set(logs))[0]), unseen(logs, set(logs)))
    swift = os.path.join(HERE, '..', '..', 'ios', 'App', 'FPKit', 'Sources', 'FPCore', 'ProgressModel.swift')
    try:
        with open(swift) as f:
            m = re.search(r'struct ProgressModel\b.*?public static let kinds = \[(.*?)\]', f.read(), re.S)
        named = re.findall(r'"([a-z]+)"', m.group(1)) if m else None
    except OSError as e:
        named = 'cannot read: %s' % e
    case('Progress\' own kinds here are FPCore\'s ProgressModel.kinds', list(globals().get('OWN_KINDS') or ()) == named, (globals().get('OWN_KINDS'), named))
    # main() itself, on a made-up phone
    every = ['day', 'lift', 'records', 'lifts', 'week', 'pace', 'weight', 'goals', 'milestones', 'activities', 'totals', 'recap']

    def run(kinds=own + logs, mode='native', pages=every, held={'a': 'b'}, diff=(), wrong=None, bare=None, files=(), keep=True):
        """(its end, its FAIL lines, its launches' names, the shots read, whether its kept file is there after it, the rows of the script that put them back)."""
        read = []

        def answer(name, steps):
            if name == 'keep':
                return [{'ev': 'js', 'label': 'kept', 'result': held}, {'ev': 'js', 'label': 'ask', 'result': {'kinds': kinds, 'pages': pages}},
                        {'ev': 'state', 'label': 'at', 'progress': {'mode': mode}}, {'ev': 'done'}] if keep else None
            if name == 'same':
                return [{'ev': 'js', 'label': 'same', 'result': {'compared': 1, 'diff': list(diff)}}, {'ev': 'done'}]
            if name in ('data', 'put'):
                return [{'ev': 'done'}]
            seen = ['empty', 'rows'] if name == 'progress-empty' else [k for k in own if k != 'empty']
            at = {'path': steps[0]['path'], 'card': None, 'blocks': seen}
            if wrong:
                wrong(name, at)
            return [{'ev': 'progress.wait', 'ok': True, 'ms': 1}, {'ev': 'state', 'label': 'at', 'progress': at}, {'ev': 'done'}]

        def drawn(path):
            read.append(os.path.basename(path))
            return 'a blank page' if os.path.basename(path) == bare else ''
        with tempfile.TemporaryDirectory() as d:
            for f, text in files:
                with open(os.path.join(d, f), 'w') as o:
                    o.write(text)
            rc, said_, asked = played(main, ['--phone', 'A', '--out', d, '--rooms', 'heavyweight,dark'], answer, {'blank': drawn})
            there = os.path.exists(os.path.join(d, 'progress-routes-kept.json'))
        put = [s for nm, steps, _a in asked if nm == 'put' for s in steps if s.get('label') == 'put']
        return rc, [ln.strip() for ln in said_.splitlines() if 'FAIL' in ln], ran(asked, NOTHING_JS), read, there, [s['args']['snap'] for s in put]
    todo, each = [r[0] for r in routes(datetime.date.today())], routes(datetime.date.today())
    room = lambda r: ['data none', '%s %s %s' % (each[0][0], each[0][1], r), 'data logs'] + ['%s %s %s' % (nm, rt, r) for nm, rt, _p in each[1:]]
    got, KEEP = run(), 'keep progress'
    case('main: a run that goes right: the phone\'s values read first, both rooms shot, each screen on its own logs, every shot read, the values put back and read again, exit 0',
         got == (0, [], [KEEP] + room('heavyweight') + room('dark') + ['put', 'same'], [x + '.png' for x in todo] + [x + '-2-dark.png' for x in todo], False, [{'a': 'b'}]), got)
    mine, theirs = '{"phone": "A", "kept": {"c": "d"}}', 'log-routes-kept.json'
    got = run(files=[(theirs, mine)])
    case('main: log-routes.py\'s kept file of this phone stops it before its first launch', got[0] == 1 and got[2] == [] and any('run that tool first' in x for x in got[1]), got)
    got = run(files=[('progress-routes-kept.json', '{"phone": "B", "kept": {"c": "d"}}')])
    case('main: its own kept file of another phone stops it before its first launch', got[0] == 1 and got[2] == [] and got[4], got)
    got = run(files=[('progress-routes-kept.json', mine)])
    case('main: its own kept file of this phone goes back first, then the run goes on', got[0] == 0 and got[2][:3] == ['put', 'same', KEEP] and got[5] == [{'c': 'd'}, {'a': 'b'}], got)
    got = run(files=[('progress-routes-kept.json', mine)], diff=['kt_runs'])
    case('main: what goes back first and is not all back stops it there', got[0] == 1 and got[2] == ['put', 'same'] and got[4], got)
    got = run(kinds=None, mode='web')
    case('main: a binary that offers none: nothing shot, nothing kept, exit 0', got == (0, [], [KEEP], [], False, []), got)
    for why, kw in (('the tab is the page\'s though the binary offers it', {'mode': 'web'}), ('the first launch never ended', {'keep': False}), ('what the phone holds was not read', {'held': None})):
        got = run(**kw)
        case('main: %s: it stops, nothing changed, exit 1' % why, got[0] == 1 and got[2] == [KEEP] and len(got[1]) == 1 and not got[4], got)

    def spoil(at_name, **kw):
        return lambda name, at: at.update(kw) if name == at_name else None
    for why, kw, part in (('a page this list does not know', {'pages': every + ['new']}, 'every page the web has is on the list: new'),
                          ('a page of the list the page has no more', {'pages': every[1:]}, 'every page the web has is on the list: day'),
                          ('a kind of Progress\' own on no screen', {'wrong': lambda name, at: at.update(blocks=[k for k in at['blocks'] if k != 'curve'])}, 'every kind of block'),
                          ('the flag\'s kinds cut to the Log\'s', {'kinds': logs}, 'every kind of block'),
                          ('what the phone held not back as it was', {'diff': ['kt_runs']}, 'what the phone held is back')):
        got = run(**kw)
        f_ = [x for x in got[1] if not x.startswith('FAIL: ')]
        case('main: %s fails that and nothing else, and the values still go back, exit 1' % why, got[0] == 1 and len(f_) == 1 and part in f_[0] and got[2][-2:] == ['put', 'same']
             and got[4] is ('diff' in kw), got)
    got = run(wrong=spoil('progress-page-goals', path=['pace']))
    case('main: a screen that is not the one asked for fails in both rooms, exit 1', got[0] == 1 and [x.split('  ')[1].split(':')[0] for x in got[1][:2]] == ['progress-page-goals.png', 'progress-page-goals-2-dark.png']
         and len(got[1]) == 3, got[1])
    got = run(bare='progress-native.png')
    case('main: a blank shot fails, exit 1', got[0] == 1 and got[1][0] == 'FAIL  progress-native.png: a blank page' and len(got[1]) == 2, got[1])
    sunday, thursday = [len(routes(datetime.date(2026, 12, d))) for d in (27, 24)]
    n += 1
    if (sunday, thursday) != (14, 13):
        bad.append('the list')
    print('%s  the list: 14 screens on a Sunday, Your week not on another day' % ('ok  ' if (sunday, thursday) == (14, 13) else 'FAIL'))
    print('progress-routes: %d cases, %s' % (n, '%d wrong' % len(bad) if bad else 'every verdict as expected'))
    return 1 if bad else 0


def main(argv=None):
    ap = argparse.ArgumentParser(description='The native Progress\' screens, each shot once it is drawn.')
    ap.add_argument('--phone')
    ap.add_argument('--rooms', default='heavyweight,dark')
    ap.add_argument('--out', default=os.path.join(HERE, '..', '..', 'screenshots', 'out', 'native'))
    ap.add_argument('--self-test', action='store_true')
    opts = ap.parse_args(argv)
    if opts.self_test:
        sys.exit(self_test())
    if not opts.phone:
        ap.error('--phone is needed (or --self-test)')
    out = os.path.abspath(opts.out)
    os.makedirs(out, exist_ok=True)
    sim, bad = glass.Sim(opts.phone), []

    def said(what, why):
        print('  %s  %s%s' % ('FAIL' if why else 'ok  ', what, ': ' + why if why else ''), flush=True)
        if why:
            bad.append(what)

    def put_back(kept):
        """The values put back, and read in a launch of their own: what differs then."""
        glass.probe(sim, 'put', [[wait(800), js('put', pst.RESTORE_JS, snap=kept, keyKind=KEY, probeKey=pst.PROBE_KEY), wait(2500)]], [], None)
        ev = glass.probe(sim, 'same', [[wait(800), js('same', pst.SAME_JS, snap=kept, probeKey=pst.PROBE_KEY)]], [], None)
        now = (ev.first('js', label='same') or {}).get('result') or {}
        other = now.get('diff') if isinstance(now.get('diff'), list) else ['not read']
        said('what the phone held is back (%s values)' % now.get('compared'), ', '.join(other) + ' (kept in %s)' % kept_at if other else '')
        if not other:
            os.remove(kept_at)
    kept_at = os.path.join(out, 'progress-routes-kept.json')
    before, why = kept_before(kept_at, opts.phone)
    if before:
        print('  a run before this one was cut off: what the phone held then goes back first')
        put_back(before)
        why = 'it is not all back' if bad else ''
    # its own values first: a file of log-routes.py's beside one of its own is the older of the two
    why = why or kept_other(os.path.join(out, OTHER[0]), opts.phone, OTHER[1])
    if why:
        print('  FAIL  ' + why)
        sys.exit(1)
    ev = glass.probe(sim, 'keep', [[wait(1000), js('kept', KEEP_JS), js('ask', ASK_JS), {'op': 'progress.wait', 'path': [], 'ms': 8000}, state('at')]],
                     ['-devNav', 'progress'], None)
    kept, ask = (ev.first('js', label='kept') or {}).get('result'), (ev.first('js', label='ask') or {}).get('result') or {}
    here, why = shoots(ask, ev.state('at'))
    if why or not here:
        print('  FAIL  ' + why if why else '  this binary offers no native Progress here: no native screens to shoot')
        sys.exit(1 if why or ev.timedOut else 0)
    if not isinstance(kept, dict) or not kept:
        print('  FAIL  what the phone holds could not be read: nothing was changed')
        sys.exit(1)
    keep_file(kept_at, opts.phone, kept)
    todo = routes(datetime.date.today())
    here = {p[0] for _n, _r, p in todo if p} | {'recap'}
    said('every page the web has is on the list', ', '.join(sorted(set(ask.get('pages') or ['none read']) ^ here)))
    if not any(p == ['recap'] for _n, _r, p in todo):
        print('  Your week is there on Sundays alone: not shot today')
    kinds = set()
    try:
        for i, room in enumerate(r for r in opts.rooms.replace(' ', ',').split(',') if r):
            theme = [] if room == 'default' else ['-devTheme', room]
            for name, route, path in todo:
                shot = os.path.join(out, name + ('' if i == 0 else '-%d-%s' % (i + 1, room)) + '.png')
                if os.path.exists(shot):
                    os.remove(shot)
                # the data goes in at the end of the launch before the one that draws it, and is given time to be written down
                if name in ('progress-empty', 'progress-native'):
                    glass.probe(sim, 'data', [[wait(800), js('data', NOTHING_JS if name == 'progress-empty' else LOGS_JS), wait(2500)]], [], None)
                ev = glass.probe(sim, name, [[{'op': 'progress.wait', 'path': path, 'ms': 12000}, wait(500), state('at'), dict(mark('shot'), hold=4000)]],
                                 ['-devNav', route, *theme], lambda _l: shot)
                why = judge(name, path, ev)
                kinds |= set(((ev.state('at') or {}).get('progress') or {}).get('blocks') or [])
                said(os.path.basename(shot), why or blank(shot))
        missing, others = unseen(ask.get('kinds'), kinds)
        said('every kind of block Progress\' own screens are made of is on one of them', ', '.join(missing))
        if others:
            print('  kinds of block this binary draws beside them, the native Log\'s (log-routes.py says which stood on its screens): %s' % ', '.join(others))
    finally:
        put_back(kept)
    print('  %s' % ('FAIL: %d of the native Progress checks' % len(bad) if bad else 'the native Progress: every screen drawn; look at the shots'))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
