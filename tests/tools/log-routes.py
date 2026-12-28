#!/usr/bin/env python3
"""The native Log's screens for test-native.sh (build 67): the main screen with no programme, then, on a plan and logs of
the run's own, each place, a rest day and another lift day of the week, each page behind them and each form, one launch on
its dev route each, shot once the app says it is drawn.

  log-routes.py --phone UDID [--shell BUILD] [--rooms heavyweight,dark] [--out screenshots/out/native]
  log-routes.py --self-test        # the judging on made-up launches (no simulator)

The app is the one the phone holds. A route is `-devNav log/<place>`, `log/day/<iso>`, `log/<page's key>` or
`log/form/<form>`, which the page hands to the native tab as a place to go to (its route). The shot waits for ShellProbe's
`log.wait {path, form}` (the screen's content there, its pages open, its stack at rest, and for a form its sheet standing),
not for a set time: a route that never gets there fails the run, and its shot is of whatever stood there instead. A launch
passes with the place, the day, the pages and the form it asked for on the glass and something drawn there: blocks in the
store (fields in a form), and in the shot more than progress-routes.py's INK of ink where the blocks stand: from under the
place tabs (and the week's strip, where the state names one; on a page from under its title) to the top of the button that
floats over the tab bar, or to the bar where there is none. The tabs, the strip and the float are many times INK by
themselves, so an empty list between them fails; a main screen whose place tabs cannot be found in the shot fails too. Where
the page has that button (the probe's `float`), its own view must have measured a height for it and it must stand in the shot:
the list of controls alone is read from the iPhone's copy of the model, not from what was drawn. A form's shot is read as progress-routes.py reads one, between the title and the tab bar.

A day's launch is held to the kind of day it asked for as well: a lift day with no log on it (today's, and the other one of
the week) lists its exercises, the rest day lists none, and the first shot's screen with no programme lists none and has
the starter plan's button floating over the bar, the Coach's with a key (the last control ShellProbe names: it lists a
screen's float after everything else). The run's own week has a rest day and another lift day with no log on them on every
weekday, so a week that has not fails the run.

Which pages there are is asked of the page once the logs are in (`_lgPage` by each key): one that is not there with these
logs is said and not shot, unless it is one the run's own logs must give (MUST), which fails. The run wants every page the
bundled page has (`_LG_PAGES`) and every form (`_LG_FORMS`) on its list, so a new one is not left out in silence. The kinds
of block this binary draws (the flag's `log.kinds`) that stood on no screen of the run are said, never judged: a coach's
card, a question and a notice need states these logs do not make.

Where the binary need not offer the native Log (iOS below 26, a binary before 67) and its flag names no `log.kinds`, there is
nothing to shoot here: said, exit 0. From build 67 on iOS 26 or later a flag that names none fails the run (the piece gone
from the flag is a fault there, not a quiet line): the build is --shell (test-native.sh passes the built app's
CFBundleVersion), else the CFBundleVersion of the app the phone holds, and a build or runtime that cannot be read stops the
run. Where the flag offers the native Log and the tab is the page's all the same, or the app gave no answer, the run fails.

The logs on the phone are the run's own while it lasts (progress-routes.py's, with a measurement, and this week's plan with
a lift day today) and are put back at the end, read back in a launch of their own; what the first launch kept is also in
--out's log-routes-kept.json until then (readable by this user alone), so a run cut off half way loses nothing: the next
one on the same phone puts it back first. A kept file of progress-routes.py's of this phone still there (or one that does
not say whose it is) stops the run: that tool puts its own back first; one of another phone is that phone's and stops
nothing. The caller holds the simulators' lock (test-native.sh does). Exit 0 when every check passes, 1 when
one fails.
"""
import argparse
import importlib.util
import os
import plistlib
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))


def _load(name):
    spec = importlib.util.spec_from_file_location(name.replace('-', '_'), os.path.join(HERE, name + '.py'))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)       # nothing runs on import
    return m


prt = _load('progress-routes')       # the native Progress' tool: how a run keeps the phone's values, and a shot's ink
glass, pst = prt.glass, prt.pst
state, js, wait, mark = glass.state, glass.js, glass.wait, glass.mark

_GONE = "'kt_milestones'].forEach"
assert _GONE in prt.NOTHING_JS and 'return true;' in prt.LOGS_JS
NOTHING_JS = prt.NOTHING_JS.replace(_GONE, "'kt_milestones', 'kt_measurements', 'kt_runner_draft', 'kt_skips'].forEach")
# progress-routes.py's logs, a measurement, and this week's plan with a lift day today (the plan's first lift day's workout).
LOGS_JS = prt.LOGS_JS.replace('return true;', r"""
var cr = getCustomRoutine(), plan = getWeekPlanForWeek(3).map(function (p) { return p.type; });
plan[wd] = plan.filter(function (t) { return _planEntry(t).isLift; })[0];
cr.weekPlan = plan; cr.weeks.forEach(function (w) { delete w.weekPlan; });
setCustomRoutine(cr);
lsSet('kt_measurements', [{ date: d(3), waist: 32, chest: 40 }]);
['kt_runner_draft', 'kt_skips'].forEach(function (k) { localStorage.removeItem(k); });
return true;
""")
FLAG_JS = "var l = (window.__FP_SHELL || {}).log || {}; return { kinds: l.kinds || null, fields: l.fields || null };"
# What there is to shoot, once the logs are in: the pages by their keys, the week's days, the page's own lists.
ASK_JS = r"""
var slot = getWeekPlan().map(function (p) { return p.type; }).filter(function (t) { return _planEntry(t).isLift; })[0];
var r = (lsGet('kt_runs') || [])[0];
var keys = { 'else': 'else', workout: 'workout:' + slot, notices: 'notices', move: 'move:' + todayISO(), thisweek: 'thisweek', readiness: 'readiness',
  run: r ? 'run:' + r.id + ':' + r.date : '', weighins: 'weighins', measured: 'measured', kinds: 'kinds' };
var has = {};
Object.keys(keys).forEach(function (k) { var p = null; try { p = keys[k] ? _lgPage(keys[k]) : null; } catch (e) {} has[k] = !!p; });
return { pages: Object.keys(_LG_PAGES), forms: Object.keys(_LG_FORMS), keys: keys, has: has, started: _programmeStarted(),
  days: _lgWeek().map(function (d) { return { iso: d.iso, today: !!d.today, kind: String(d.act && d.act.type), logs: d.logs.length }; }) };
"""
PAGES = ('else', 'workout', 'notices', 'move', 'thisweek', 'readiness', 'run', 'weighins', 'measured', 'kinds')
MUST = ('else', 'workout', 'move', 'thisweek', 'run', 'weighins', 'measured', 'kinds')     # the run's own logs give these
FORMS = (('run', 'run'), ('weight', 'body'), ('measures', 'body'), ('activity', 'plus'))    # a form, the place it opens over
PLACES = (('workout', 'workout'), ('run', 'run'), ('body', 'body'), ('plus', 'sport'))      # a place, its sub-tab in a route


def want(path=(), place=None, day=None, form=None, kind=None):
    """What a route's launch must show: the pages open, and where each is given the place, the day and the form; `kind`,
    where the day's page is of a kind the blocks tell: `lift` (its exercises listed), `rest` (none), `none` (no
    programme: the float offers to make one)."""
    return {'path': list(path), 'place': place, 'day': day, 'form': form, 'kind': kind}


NO_PLAN = ('starter', 'intake')      # the float of the screen with no programme: the starter plan's questions, or the Coach's with a key
EMPTY = want(kind='none')            # what the run's first shot must show
OTHER = ('progress-routes-kept.json', 'progress-routes.py')      # the tool that keeps the same values in the same folder, and its file


def routes(ask):
    """[(the shot's name, the route, what it must show)] on the page's answer, and what of it is not shot: [(what, why,
    whether that fails)]."""
    now = next((d for d in ask.get('days') or [] if d.get('today')), None) or {}
    # today is the lift day the run's plan puts there; with a log on it its page shows what was done, and is held to no kind
    out, left = [('log-native', 'log/workout', want(place='workout', day='today', kind='lift' if now.get('kind') == 'lift' and not now.get('logs') else None))], []
    out += [('log-place-' + p, 'log/' + sub, want(place=p, day='none')) for p, sub in PLACES[1:]]
    days = [d for d in ask.get('days') or [] if not d.get('today')]
    for name, kind in (('rest', 'rest'), ('lift', 'lift')):
        d = next((x for x in days if x.get('kind') == kind and not x.get('logs')), None)
        if d:
            out.append(('log-day-' + name, 'log/day/' + d['iso'], want(place='workout', day='another', kind=kind)))
        else:   # the run's own week (three lift days, today one more, logs on three days at most) has both on every weekday
            left.append(('a %s day of the week that is not today' % name, 'this week has none with no log on it', True))
    for k in PAGES:
        if (ask.get('has') or {}).get(k):
            out.append(('log-page-' + k, 'log/' + ask['keys'][k], want(path=[k])))
        else:
            left.append(('the page ' + k, 'not there with these logs', k in MUST))
    out += [('log-form-' + f, 'log/form/' + f, want(place=p, form=f)) for f, p in FORMS]
    return out, left


LOG_BUILD, TABS_OS = 67, 26                 # the first build with the native Log; the first iOS with the tab root


def build_of(app):
    """An app's build (its Info.plist's CFBundleVersion, as text), None when it cannot be read."""
    if not app:
        return None
    try:
        with open(os.path.join(app, 'Info.plist'), 'rb') as f:
            v = plistlib.load(f).get('CFBundleVersion')
    except Exception:  # noqa: BLE001 -- no file, no plist, no dictionary: not read
        return None
    return str(v) if v not in (None, '') else None


def must_offer(shell, runtime):
    """Whether this binary must offer the native Log here: True from build 67 on iOS 26 or later (a tab root under the
    tools' launches, which run on the compiled defaults), False before either, None when the build (`shell`) or the
    runtime (`iOS-27-0`) cannot be read."""
    try:
        build, major = int(shell), int(str(runtime).split('-')[1])
    except (TypeError, ValueError, IndexError):
        return None
    return build >= LOG_BUILD and major >= TABS_OS


def shoots(flag, at, must=False):
    """Whether there is a native Log to shoot: (True, ''), (False, '') where the binary offers none and need not, or
    (False, why) where it offers one that is not there, where it must offer one (`must`) and its flag names none, or
    where nothing was read."""
    if not isinstance(flag, dict) or 'kinds' not in flag or not isinstance(at, dict):
        return False, 'the app gave no answer: whose the Log tab is was not read'
    mode = (at.get('log') or {}).get('mode')
    if mode == 'native':
        return True, ''
    if flag['kinds']:
        return False, 'the binary offers the native Log, and the tab is %s' % ('the page\'s' if mode else 'on no tab root')
    return False, ('this build must offer the native Log here, and its flag names no log.kinds (the piece is gone from the flag: a '
                   'switch, the policy or a verdict took it, or the binary lost it); the tab is %s' % ('the page\'s' if mode else 'on no tab root')) if must else ''


def judge(name, w, ev):
    """What is wrong with a route's launch, '' when nothing is."""
    got, own = ev.first('log.wait') or {}, (ev.state('at') or {}).get('log') or {}
    if ev.timedOut:
        return 'the launch never ended'
    if got.get('ok') is not True:
        return 'never drawn: %s' % (got.get('error') or 'no answer')
    here = (own.get('path') or []) + ([own['card']] if own.get('card') else [])
    if here != w['path']:
        return 'open: %s' % (' > '.join(here) or 'the main screen')
    for k in ('place', 'day'):
        if w[k] is not None and own.get(k) != w[k]:
            return '%s: %s' % (k, own.get(k))
    form = own.get('form') or {}
    if form.get('kind') != w['form']:
        return 'form: %s' % (form.get('kind') or 'none')
    if w['form'] and not form.get('fields'):
        return 'a form with no fields'
    if not own.get('blocks'):
        return 'nothing drawn'
    blocks = ', '.join(own['blocks'])
    if name == 'log-native' and 'empty' in own['blocks']:   # today's plan, not a hint to make one
        return 'blocks: %s' % blocks
    listed = 'exercises' in own['blocks']
    if w.get('kind') == 'lift' and not listed:
        return 'a lift day with no exercises on it: blocks: %s' % blocks
    if w.get('kind') == 'rest' and listed:
        return 'a rest day with exercises on it: blocks: %s' % blocks
    button = own.get('float', 'untold')          # its height over the bar as its view measured it, None where the page has none
    if button is not None and not (type(button) in (int, float) and button > 0):
        return 'the button over the tab bar: %s' % ('the app\'s report says nothing of it' if button == 'untold' else 'in the page\'s model, and none was laid out')
    last = (own.get('controls') or [None])[-1]   # ShellProbe lists a screen's float after everything else on it
    if w.get('kind') == 'none' and (listed or last not in NO_PLAN):
        return 'not the screen with no programme: blocks: %s; its last control: %s' % (blocks, last or 'none')
    return ''


# A shot's blocks. progress-routes.py's ink is read from under the title to the tab bar, and on the Log the place tabs, the
# week's strip and the float alone are many times INK there: an empty list passed. So the Log's ink is read where the blocks
# stand: on a main screen from under the place tabs (and the strip, where the state names one) to the float's top, on a page
# from under its title to the float's top; the tab bar's top where there is no float. In points, measured on the recorded
# shots at the standard text size (iPhone 17 Pro, both rooms): larger text makes a head taller, and its lower lines then
# count as blocks (the reading is weaker there, never wrong the other way).
HEAD = (120, 330)        # where the place tabs' band begins, under a headline of one line or two (168 and 208 measured)
TABS_TALL = (36, 56)     # the band's height (44 measured)
STRIP = 90               # from the band's bottom to under the strip's last line (86 measured)
GAP = 6
FLOAT_TALL, FLOAT_NEAR = 24, 40     # a float: this tall at least (58 measured), ending this near above the bar at most (11)
ROOM = 24                # less than this between head and float: nothing to read


def buttoned(at):
    """Whether a state's screen has the button over the tab bar."""
    return ((at or {}).get('log') or {}).get('float') is not None


def facing(at):
    """What a state says of its shot: ('main' | 'page' | 'form', whether a week's strip stands under the place tabs, the
    tab bar's frame in points or None)."""
    own = (at or {}).get('log') or {}
    frame = (glass.root_of(at).get('bar') or {}).get('frame')
    frame = frame if isinstance(frame, dict) and all(isinstance(frame.get(k), (int, float)) for k in 'xywh') else None
    if own.get('form'):
        return 'form', False, frame
    if own.get('path') or own.get('card'):
        return 'page', False, frame
    return 'main', any(str(c).startswith('strip:') for c in own.get('controls') or []), frame


def drawn_in(w, h, rgb, frame, main, strip, button=False, step=6):
    """What is wrong with the blocks of a shot (its pixels, the tab bar's frame in points, a main screen or a page, a
    strip or none, the button over the bar or none): '' when there is ink where they stand, and the button where it does."""
    s = w / float(frame['x'] * 2 + frame['w']) if frame else 3.0            # pixels a point
    end = int((frame['y'] - 2) * s) if frame else round(h * 0.891)          # just above the tab bar
    far = lambda p, g, by: max(abs(a - b) for a, b in zip(p, g)) > by
    # the ground: a main screen's is its head's (a chart can fill more of the screen than the ground does), a page's the
    # commonest colour under its title (its cards)
    seen = [rgb(x, y) for y in (range(0, int(HEAD[1] * s), step) if main else range(round(h * 0.132), min(end, h), step)) for x in range(0, w, step)]
    ground = max(set(seen), key=seen.count)
    rows = []                                                              # (y, how much of the row is ink, how much is not the ground)
    for y in range(0, min(end, h), step):
        px = [rgb(x, y) for x in range(0, w, step)]
        rows.append((y, sum(1 for p in px if far(p, ground, 40)) / len(px), sum(1 for p in px if far(p, ground, 4)) / len(px)))

    def runs(is_):
        out, a, b = [], None, None
        for y, ink, tint in rows + [(None, 0, 0)]:
            if y is not None and is_(ink, tint):
                a, b = (y if a is None else a), y + step
            elif a is not None:
                out.append((a, b))
                a = None
        return out
    top = round(h * 0.132)                                                 # a page: under its title, as progress-routes.py reads
    if main:
        tabs = [(a, b) for a, b in runs(lambda ink, tint: tint >= 0.5 and ink < 0.6)
                if HEAD[0] * s <= a <= HEAD[1] * s and TABS_TALL[0] * s <= b - a <= TABS_TALL[1] * s]
        if not tabs:
            return 'the place tabs were not found in the shot: its head cannot be told from its blocks'
        top = int(tabs[0][1] + (GAP + (STRIP if strip else 0)) * s)
    floats = [(a, b) for a, b in runs(lambda ink, tint: ink >= 0.6) if b - a >= FLOAT_TALL * s and b >= end - FLOAT_NEAR * s and a > h * 0.5]
    if button and not floats:
        return 'the button over the tab bar is not in the shot'
    bottom = int(floats[-1][0] - 4 * s) if floats else end
    if bottom - top < ROOM * s:
        return 'no room between the head and the float to read the blocks in (%d pt)' % ((bottom - top) / s)
    band = [rgb(x, y) for y in range(top, bottom, step) for x in range(0, w, step)]
    ground = max(set(band), key=band.count)
    n = sum(1 for p in band if far(p, ground, 40)) / len(band)
    return '' if n > prt.INK else 'nothing drawn between the head and the %s: %.1f%% of it is ink' % ('float' if floats else 'tab bar', 100 * n)


def shot_px(path):
    """A shot's pixels (width, height, rgb(x, y)), None when there is no file or it cannot be read."""
    return prt.chat.bmp_px(prt.chat.nsh.png_bmp(path)) if os.path.isfile(path) else None


def undrawn(path, at, px=shot_px):
    """What is wrong with a route's shot, '' when something is drawn where its blocks stand (a form: on the shot, as
    progress-routes.py reads one)."""
    kind, strip, frame = facing(at)
    if kind == 'form':
        return prt.blank(path)
    got = px(path)
    if not got:
        return 'no shot' if not os.path.isfile(path) else 'the shot could not be read'
    return drawn_in(*got, frame, kind == 'main', strip, buttoned(at))


def verdict(name, w, ev, shot, px=shot_px):
    """What is wrong with a route's launch or with its shot, '' when nothing is."""
    return judge(name, w, ev) or undrawn(shot, ev.state('at'), px)


def self_test():
    bad, n = [], 0
    own = {'path': [], 'card': None, 'blocks': ['exercises', 'line'], 'place': 'workout', 'day': 'today', 'form': None, 'float': 70}
    right = [dict(ev='log.wait', ok=True, ms=300), dict(ev='state', label='at', log=own), dict(ev='done')]

    def made(rows, late=False):
        ev = glass.ns.Events(rows)
        ev.timedOut = late
        return ev

    def with_(**kw):
        rows = [dict(r) for r in right]
        rows[1]['log'] = dict(own, **kw)
        return rows

    def case(what, ok, detail=''):
        nonlocal n
        n += 1
        print('%s  %s%s' % ('ok  ' if ok else 'FAIL', what, '' if ok else ' -- %r' % (detail,)))
        if not ok:
            bad.append(what)
    today, form = want(place='workout', day='today'), {'kind': 'run', 'fields': ['number', 'time'], 'typed': 0}
    heads = ['place:#1', 'place:#2', 'place:#3', 'place:#4'] + ['strip:#%d' % i for i in range(1, 8)]
    noplan = {'blocks': ['note', 'rows'], 'controls': ['place:#1', 'place:#2', 'place:#3', 'place:#4', 'tab.coach', 'how', 'backup', 'starter'], 'day': 'none'}
    for what, name, w, ev, said in (
            ('today on Workout', 'log-native', today, made(right), ''),
            ('a page', 'log-page-thisweek', want(path=['thisweek']), made(with_(path=['thisweek'], blocks=['rows'])), ''),
            ('a form over its place', 'log-form-run', want(place='run', form='run'), made(with_(place='run', day='none', form=form)), ''),
            ('the screen with no programme, as a run recorded it (28 Dec 2026, iOS 27.0)', 'log-empty', want(kind='none'), made(with_(**noplan)), ''),
            ('the same with a key (the float asks for the Coach\'s questions)', 'log-empty', want(kind='none'),
             made(with_(**dict(noplan, controls=noplan['controls'][:-1] + ['intake']))), ''),
            ('a programme\'s today where the screen with no programme should be', 'log-empty', want(kind='none'), made(with_(controls=heads + ['else', 'schedule', 'start'])),
             'not the screen with no programme: blocks: exercises, line; its last control: start'),
            ('a rest day today where the screen with no programme should be', 'log-empty', want(kind='none'),
             made(with_(blocks=['ask', 'rows', 'rows', 'tiles'], controls=heads + ['form:#1'])), 'not the screen with no programme: blocks: ask, rows, rows, tiles; its last control: form:#1'),
            ('a screen with no programme whose state lists no control', 'log-empty', want(kind='none'), made(with_(blocks=['note', 'rows'])),
             'not the screen with no programme: blocks: note, rows; its last control: none'),
            ('a list of exercises over the starter plan\'s float', 'log-empty', want(kind='none'), made(with_(controls=noplan['controls'])),
             'not the screen with no programme: blocks: exercises, line; its last control: starter'),
            ('the starter plan\'s link on the list, the float today\'s Start', 'log-empty', want(kind='none'),
             made(with_(blocks=['note', 'rows'], controls=noplan['controls'] + ['start'])), 'not the screen with no programme: blocks: note, rows; its last control: start'),
            ('a rest day, asked for as one', 'log-day-rest', want(place='workout', day='another', kind='rest'), made(with_(day='another', blocks=['ask', 'rows'])), ''),
            ('a lift day, asked for as one', 'log-day-lift', want(place='workout', day='another', kind='lift'), made(with_(day='another')), ''),
            ('a lift day where the rest day was asked for', 'log-day-rest', want(place='workout', day='another', kind='rest'), made(with_(day='another')),
             'a rest day with exercises on it: blocks: exercises, line'),
            ('a rest day where the lift day was asked for', 'log-day-lift', want(place='workout', day='another', kind='lift'), made(with_(day='another', blocks=['ask', 'rows'])),
             'a lift day with no exercises on it: blocks: ask, rows'),
            ('today a rest day where the plan put a lift day', 'log-native', want(place='workout', day='today', kind='lift'), made(with_(blocks=['ask', 'rows', 'rows', 'tiles'])),
             'a lift day with no exercises on it: blocks: ask, rows, rows, tiles'),
            ('a launch that never ended', 'log-native', today, made(right, late=True), 'the launch never ended'),
            ('a screen that never came', 'log-native', today, made([dict(ev='log.wait', ok=False, error='no model')] + right[1:]), 'never drawn: no model'),
            ('no probe at all', 'log-native', today, made([]), 'never drawn: no answer'),
            ('another page', 'log-page-thisweek', want(path=['thisweek']), made(with_(path=['else'])), 'open: else'),
            ('the main screen where a page should be', 'log-page-thisweek', want(path=['thisweek']), made(right), 'open: the main screen'),
            ('another place', 'log-place-run', want(place='run', day='none'), made(with_(day='none')), 'place: workout'),
            ('today where another day should be', 'log-day-rest', want(place='workout', day='another'), made(right), 'day: today'),
            ('no form where one should stand', 'log-form-run', want(place='run', form='run'), made(with_(place='run')), 'form: none'),
            ('another form', 'log-form-run', want(place='run', form='run'), made(with_(place='run', form=dict(form, kind='weight'))), 'form: weight'),
            ('a form left over a place', 'log-place-run', want(place='run', day='none'), made(with_(place='run', day='none', form=form)), 'form: run'),
            ('a form with no fields', 'log-form-run', want(place='run', form='run'), made(with_(place='run', form=dict(form, fields=[]))), 'a form with no fields'),
            ('nothing on it', 'log-native', today, made(with_(blocks=[])), 'nothing drawn'),
            ('the empty screen where a plan should be', 'log-native', today, made(with_(blocks=['empty'])), 'blocks: empty'),
            ('a day whose page has no button over the bar', 'log-day-rest', want(place='workout', day='another'), made(with_(day='another', float=None)), ''),
            ('a button of the page\'s model that was never laid out, though the last control the report names is its own', 'log-native', today,
             made(with_(controls=heads + ['start'], float=0)), 'the button over the tab bar: in the page\'s model, and none was laid out'),
            ('a report that says nothing of the button', 'log-native', today, made([dict(r, log={k: v for k, v in r.get('log', {}).items() if k != 'float'}) for r in right]),
             'the button over the tab bar: the app\'s report says nothing of it')):
        got = judge(name, w, ev)
        case(what, got == said, got)
    offers, none = {'kinds': ['month'], 'fields': ['number']}, {'kinds': None, 'fields': None}
    case('the native tab is shot', shoots(offers, {'log': {'mode': 'native'}}) == (True, ''))
    case('a binary that offers none is no fault, on the tab root or the classic one', [shoots(none, x) for x in ({'log': {'mode': 'web'}}, {'log': None})] == [(False, '')] * 2)
    for what, a, at in (('offered, and the tab is the page\'s', offers, {'log': {'mode': 'web'}}), ('offered, and no tab root', offers, {'log': None}),
                        ('no state', offers, None), ('no answer of the page', {}, {'log': {'mode': 'web'}}), ('neither', {}, None)):
        case('a run fails where: ' + what, shoots(a, at)[0] is False and bool(shoots(a, at)[1]), shoots(a, at))
    # the build says whether a flag without the Log is a fault (from 67 on iOS 26 or later) or nothing to shoot
    case('a build 67 on iOS 26 or later must offer the native Log; a build before it, or iOS below 26, need not',
         [must_offer(*x) for x in (('67', 'iOS-26-5'), (67, 'iOS-27-0'), ('68', 'iOS-27-2'), ('66', 'iOS-27-0'), ('61', 'iOS-26-5'), ('67', 'iOS-18-5'))]
         == [True, True, True, False, False, False])
    case('a build or a runtime that cannot be read is neither: the run stops', [must_offer(*x) for x in ((None, 'iOS-26-5'), ('', 'iOS-26-5'), ('x', 'iOS-27-0'), ('67', '?'))] == [None] * 4)
    for at in ({'log': {'mode': 'web'}}, {'log': None}):
        got = shoots(none, at, must=True)
        case('a build that must offer the native Log and whose flag names none fails, on %s' % ('the tab root' if at['log'] else 'no tab root'),
             got[0] is False and 'names no log.kinds' in got[1], got)
    case('a flag that offers it is judged as before whatever the build says', shoots(offers, {'log': {'mode': 'native'}}, must=True) == (True, '')
         and shoots(offers, {'log': {'mode': 'web'}}, must=True) == shoots(offers, {'log': {'mode': 'web'}}))
    with tempfile.TemporaryDirectory() as d:
        case('no Info.plist, or no app at all: the build is not read', build_of(d) is None and build_of('') is None and build_of(None) is None)
        with open(os.path.join(d, 'Info.plist'), 'wb') as f:
            plistlib.dump({'CFBundleVersion': '67', 'CFBundleShortVersionString': '1.3'}, f)
        case('the build is the app\'s CFBundleVersion', build_of(d) == '67', build_of(d))
        with open(os.path.join(d, 'Info.plist'), 'w') as f:
            f.write('not a plist')
        case('an Info.plist that cannot be read gives none', build_of(d) is None)
    # a shot's blocks: the ink between the head (the place tabs, the week's strip) and the float, in a made-up picture
    def picture(pts=402, tabs=168, strip=True, rows=True, float_=True, page=False, dark=False, float_from=722):
        """rgb(x, y) of a 3x shot: a headline, the place tabs' band, the strip, rows of words, the float, the bar."""
        ground, tint, ink, blue = ((11, 11, 12), (28, 28, 30), (240, 240, 240), (183, 240, 0)) if dark else ((247, 245, 239), (236, 234, 228), (20, 20, 20), (10, 67, 245))
        words = lambda x: (x // 9) % 3 == 0 and 40 < x < pts * 3 - 40

        def rgb(x, y):
            yp = y / 3.0
            if page and 50 < yp < 74:
                return ink if words(x) and x < 600 else ground                      # Back and the page's title
            if not page and 84 < yp < tabs - 46:
                return ink if words(x) else ground                                  # the headline, one line or two
            if not page and tabs <= yp < tabs + 44:
                return (ink if 14 < yp - tabs < 30 and words(x) else tint) if 36 < x < pts * 3 - 36 else ground
            if not page and strip and tabs + 60 <= yp < tabs + 130:
                return ink if words(x) and int(yp) % 12 < 8 else ground             # the week's strip: names, numbers, days
            if rows and (tabs + 154 if not page else 120) <= yp < min(700, float_from - 20):
                return ink if words(x) and int(yp) % 50 < 12 else ground            # rows of words
            if float_ and float_from <= yp < 780:
                return blue if 36 < x < pts * 3 - 36 else ground
            if yp >= 800:
                return ink if words(x) and yp < 850 else ground                     # the tab bar's items
            return ground
        return rgb
    frame = lambda pts=402, tall=874: {'x': 0, 'y': tall - 83, 'w': pts, 'h': 83}
    reads = lambda rgb, main=True, strip=True, pts=402, tall=874: drawn_in(pts * 3, tall * 3, rgb, frame(pts, tall), main, strip)
    case('a screen with rows of words between the strip and the float reads as drawn, in either room and on the wider phone',
         reads(picture()) == '' and reads(picture(dark=True)) == '' and reads(picture(pts=440), pts=440) == '', (reads(picture()), reads(picture(dark=True)), reads(picture(pts=440), pts=440)))
    got = reads(picture(rows=False))
    case('the same screen with an empty list fails, though its place tabs, strip and float are more than INK of the old reading',
         got.startswith('nothing drawn between the head and the float') and prt.share(1206, 2622, picture(rows=False)) > prt.INK, (got, prt.share(1206, 2622, picture(rows=False))))
    case('an empty list fails with no float (a rest day), under a headline of two lines, in Lime and on a place with no strip',
         all(reads(picture(rows=False, **k), strip=k.get('strip', True)).startswith('nothing drawn') for k in ({'float_': False}, {'tabs': 208}, {'dark': True}, {'strip': False})),
         [reads(picture(rows=False, **k), strip=k.get('strip', True)) for k in ({'float_': False}, {'tabs': 208}, {'dark': True}, {'strip': False})])
    case('rows without a float, under two lines of headline and with no strip read as drawn',
         [reads(picture(**k), strip=k.get('strip', True)) for k in ({'float_': False}, {'tabs': 208}, {'strip': False})] == [''] * 3)
    case('a strip the state names is never taken for blocks: an empty list under it fails; without one the band begins under the tabs',
         reads(picture(rows=False), strip=True) != '' and reads(picture(rows=False, strip=True), strip=False) == '')
    asks = lambda rgb, main=True: drawn_in(1206, 2622, rgb, frame(), main, True, button=True)
    case('where the page has the button over the bar it must stand in the shot, on a main screen and on a page, in either room; the same rows without it fail',
         [asks(picture()), asks(picture(dark=True)), asks(picture(page=True), main=False)] == [''] * 3
         and {asks(picture(float_=False)), asks(picture(float_=False, dark=True)), asks(picture(page=True, float_=False), main=False)} == {'the button over the tab bar is not in the shot'},
         (asks(picture()), asks(picture(dark=True)), asks(picture(page=True), main=False), asks(picture(float_=False))))
    got = reads(lambda x, y: (247, 245, 239) if y < 2000 else picture()(x, y))
    case('a main screen whose place tabs are not in the shot fails: its head cannot be told from its blocks', 'place tabs' in got, got)
    case('a page: rows under its title read as drawn; with none, a float alone does not pass for them',
         reads(picture(page=True), main=False) == '' and reads(picture(page=True, rows=False), main=False).startswith('nothing drawn'),
         (reads(picture(page=True), main=False), reads(picture(page=True, rows=False), main=False)))
    got = reads(picture(tabs=320, float_from=470))
    case('a head so tall that the float stands right under it leaves nothing to read: said, and failed', got.startswith('no room between the head and the float'), got)
    case('with no frame of the tab bar in the state the shot is read at 3 pixels a point, to just above where the bar stands',
         drawn_in(1206, 2622, picture(), None, True, True) == '' and drawn_in(1206, 2622, picture(rows=False), None, True, True).startswith('nothing drawn'),
         (drawn_in(1206, 2622, picture(), None, True, True), drawn_in(1206, 2622, picture(rows=False), None, True, True)))
    at = {'shell': {'root': {'bar': {'frame': frame()}}}, 'log': {'path': [], 'card': None, 'form': None, 'controls': ['place:#1', 'strip:#1', 'else']}}
    case('what a state says of its shot: a main screen with its strip, a place without one, a page, a card, a form',
         [facing(x) for x in (at, dict(at, log=dict(at['log'], controls=['place:#1', 'else'])), dict(at, log=dict(at['log'], path=['thisweek'])),
                              dict(at, log=dict(at['log'], card='day')), dict(at, log=dict(at['log'], form={'kind': 'run'})), None)]
         == [('main', True, frame()), ('main', False, frame()), ('page', False, frame()), ('page', False, frame()), ('form', False, frame()), ('main', False, None)])
    empty = lambda _p: (1206, 2622, picture(rows=False))
    case('a route\'s shot is read by what its state says: an empty list fails on a main screen with its strip, and the same pixels would pass as a page\'s or a place\'s without one',
         undrawn('x.png', at, empty).startswith('nothing drawn') and undrawn('x.png', dict(at, log=dict(at['log'], path=['thisweek'])), empty) == ''
         and undrawn('x.png', dict(at, log=dict(at['log'], controls=['place:#1'])), empty) == '',
         (undrawn('x.png', at, empty), undrawn('x.png', dict(at, log=dict(at['log'], path=['thisweek'])), empty)))
    bare = lambda _p: (1206, 2622, picture(float_=False))
    case('a state whose page has the button fails on a shot without it; one whose page has none, or a form over it, does not ask for it',
         undrawn('x.png', dict(at, log=dict(at['log'], float=70)), bare) == 'the button over the tab bar is not in the shot'
         and undrawn('x.png', dict(at, log=dict(at['log'], float=None)), bare) == '' and undrawn('x.png', at, bare) == '',
         undrawn('x.png', dict(at, log=dict(at['log'], float=70)), bare))
    launch = lambda: made([dict(right[0]), dict(right[1], shell=at['shell'], log=dict(own, controls=at['log']['controls'])), dict(right[2])])
    case('a route passes with its launch right and its blocks drawn; a launch that is right over an empty list fails by its shot, and a wrong launch by its own words',
         [verdict('log-native', today, launch(), 'x.png', lambda _p: (1206, 2622, picture())), verdict('log-native', today, launch(), 'x.png', empty)[:14],
          verdict('log-native', today, made(right, late=True), 'x.png', empty)] == ['', 'nothing drawn ', 'the launch never ended'],
         [verdict('log-native', today, launch(), 'x.png', lambda _p: (1206, 2622, picture())), verdict('log-native', today, launch(), 'x.png', empty)])
    with tempfile.TemporaryDirectory() as d:
        gone, junk = os.path.join(d, 'gone.png'), os.path.join(d, 'junk.png')
        with open(junk, 'w') as f:
            f.write('not a picture')
        case('a shot that is not there, or cannot be read, fails, a form\'s too',
             [undrawn(gone, at), undrawn(junk, at), undrawn(gone, dict(at, log=dict(at['log'], form={'kind': 'run'})))] == ['no shot', 'the shot could not be read', 'no shot'],
             [undrawn(gone, at), undrawn(junk, at), undrawn(gone, dict(at, log=dict(at['log'], form={'kind': 'run'})))])
    keys = {k: k for k in PAGES}
    ask = {'keys': dict(keys, workout='workout:Push', move='move:2026-12-28', run='run:7:2026-12-27'), 'has': {k: True for k in PAGES},
           'days': [{'iso': '2026-12-28', 'today': True, 'kind': 'lift', 'logs': 0}, {'iso': '2026-12-29', 'today': False, 'kind': 'rest', 'logs': 0},
                    {'iso': '2026-12-30', 'today': False, 'kind': 'lift', 'logs': 0}]}
    todo, left = routes(ask)
    case('the list on a week with every page: today, three places, two days, ten pages, four forms, nothing left out',
         [x[0] for x in todo] == ['log-native', 'log-place-run', 'log-place-body', 'log-place-plus', 'log-day-rest', 'log-day-lift']
         + ['log-page-' + k for k in PAGES] + ['log-form-' + f for f, _p in FORMS] and not left, ([x[0] for x in todo], left))
    case('a page\'s route is its key, a day\'s its date, a form\'s its name',
         dict((x[0], x[1]) for x in todo).get('log-page-workout') == 'log/workout:Push' and dict((x[0], x[1]) for x in todo).get('log-day-rest') == 'log/day/2026-12-29'
         and dict((x[0], x[1]) for x in todo).get('log-form-measures') == 'log/form/measures')
    case('each day\'s route is held to its kind, and today to the lift day the plan put there',
         {x[0]: x[2].get('kind') for x in todo if x[0] in ('log-native', 'log-day-rest', 'log-day-lift', 'log-place-run')} ==
         {'log-native': 'lift', 'log-day-rest': 'rest', 'log-day-lift': 'lift', 'log-place-run': None}, [(x[0], x[2]) for x in todo[:6]])
    todo, left = routes(dict(ask, has=dict(ask['has'], readiness=False, notices=False), days=ask['days'][:2]))
    case('a page that is not there with these logs is left out and said, and does not fail; a day the week has not fails',
         not [x for x in todo if x[0] in ('log-page-readiness', 'log-page-notices', 'log-day-lift')] and [(x[0], x[2]) for x in left] ==
         [('a lift day of the week that is not today', True), ('the page notices', False), ('the page readiness', False)], left)
    todo, left = routes(dict(ask, days=[ask['days'][0], ask['days'][2]]))
    case('a week with no rest day but today fails', [x for x in left if x[2]] == [('a rest day of the week that is not today', 'this week has none with no log on it', True)], left)
    todo, left = routes(dict(ask, days=[dict(ask['days'][0]), dict(ask['days'][1], logs=1), dict(ask['days'][2], logs=2)]))
    case('days that all hold a log are no days to shoot: both fail', [x[0] for x in left if x[2]] ==
         ['a rest day of the week that is not today', 'a lift day of the week that is not today'], left)
    todo, left = routes(dict(ask, days=[dict(ask['days'][0], logs=1)] + ask['days'][1:]))
    case('today with a log on it is held to no kind (its page shows what was done)', todo[0][2].get('kind') is None and not left, todo[0])
    todo, left = routes(dict(ask, has=dict(ask['has'], weighins=False)))
    case('a page the run\'s own logs must give fails when it is not there', [x for x in left if x[2]] == [('the page weighins', 'not there with these logs', True)], left)
    todo, left = routes({})
    case('no answer at all: today, the places and the forms are still asked for, every page and both days said', len(todo) == 8 and len([x for x in left if x[2]]) == len(MUST) + 2
         and todo[0][2].get('kind') is None, (todo, left))
    other = getattr(prt, 'kept_other', None) or (lambda *_a: 'no kept_other')
    with tempfile.TemporaryDirectory() as d:
        q = os.path.join(d, 'progress-routes-kept.json')
        case('no kept file of progress-routes.py: nothing in the way', other(q, 'A', 'progress-routes.py') == '', other(q, 'A', 'progress-routes.py'))
        prt.keep_file(q, 'A', {'a': 'b'})
        said = other(q, 'A', 'progress-routes.py')
        case('progress-routes.py\'s kept file of this phone stops the run, naming the file and the tool to run first',
             q in said and 'progress-routes.py' in said and 'run that tool first' in said, said)
        case('progress-routes.py\'s kept file of another phone is that phone\'s: this run goes on', other(q, 'B', 'progress-routes.py') == '', other(q, 'B', 'progress-routes.py'))
        with open(q, 'w') as f:
            f.write('{"kept": {"a": "b"}}')
        case('one that does not say whose it is stops the run', 'cannot be read' in other(q, 'B', 'progress-routes.py'), other(q, 'B', 'progress-routes.py'))
    # main() itself, on a made-up phone
    kinds, fields = ['exercises', 'line', 'rows'], ['number', 'time']
    asked = {'started': True, 'keys': ask['keys'], 'has': ask['has'], 'days': ask['days'], 'pages': list(PAGES), 'forms': [f for f, _p in FORMS]}

    def run(flag=dict(kinds=kinds, fields=fields), mode='native', ask=asked, held={'a': 'b'}, diff=(), wrong=None, bare=None, files=(), keep=True, shell='67'):
        """(its end, its FAIL lines, its launches' names, the shots read, whether its kept file is there after it, what was put back, all it said)."""
        read = []

        def answer(name, steps):
            if name == 'keep':
                return [{'ev': 'js', 'label': 'kept', 'result': held}, {'ev': 'js', 'label': 'flag', 'result': flag}, {'ev': 'state', 'label': 'at', 'log': {'mode': mode}}, {'ev': 'done'}] if keep else None
            if name == 'ask':
                return [{'ev': 'js', 'label': 'ask', 'result': ask}, {'ev': 'done'}]
            if name == 'same':
                return [{'ev': 'js', 'label': 'same', 'result': {'compared': 1, 'diff': list(diff)}}, {'ev': 'done'}]
            if name in ('data', 'put'):
                return [{'ev': 'done'}]
            w = EMPTY if name == 'log-empty' else next(x[2] for x in routes(asked)[0] if x[0] == name)
            at_ = dict(own, path=list(steps[0]['path']), place=w['place'], day=w['day'], form=dict(form, kind=w['form']) if w['form'] else None)
            if w['kind'] == 'none':
                at_.update(noplan)
            elif w['kind'] == 'rest':
                at_.update(blocks=['ask', 'rows'])
            if wrong:
                wrong(name, at_)
            return [{'ev': 'log.wait', 'ok': True, 'ms': 1}, {'ev': 'state', 'label': 'at', 'log': at_}, {'ev': 'done'}]

        def drawn(path, _at, _px=None):
            read.append(os.path.basename(path))
            return 'nothing drawn' if os.path.basename(path) == bare else ''
        with tempfile.TemporaryDirectory() as d:
            for f, text in files:
                with open(os.path.join(d, f), 'w') as o:
                    o.write(text)
            rc, said_, launches = prt.played(main, ['--phone', 'A', '--out', d, '--rooms', 'heavyweight,dark', '--shell', shell], answer, {'undrawn': drawn})
            there = os.path.exists(os.path.join(d, 'log-routes-kept.json'))
        put = [s for nm, steps, _a in launches if nm == 'put' for s in steps if s.get('label') == 'put']
        return rc, [ln.strip() for ln in said_.splitlines() if 'FAIL' in ln], prt.ran(launches, NOTHING_JS), read, there, [s['args']['snap'] for s in put], said_
    names, each = [r[0] for r in routes(asked)[0]], routes(asked)[0]
    room = lambda r: ['%s %s %s%s' % (nm, rt, r, ' form' if w['form'] else '') for nm, rt, w in each]
    got, KEEP = run(), 'keep log'
    case('main: a run that goes right: the phone\'s values read first, the empty screen before the logs go in, both rooms shot, every shot read, the values put back and read again, exit 0',
         got[:6] == (0, [], [KEEP, 'data none', 'log-empty log heavyweight', 'log-empty log dark', 'data logs', 'ask log'] + room('heavyweight') + room('dark') + ['put', 'same'],
                     ['log-empty.png', 'log-empty-2-dark.png'] + [x + '.png' for x in names] + [x + '-2-dark.png' for x in names], False, [{'a': 'b'}]), got)
    mine, theirs = '{"phone": "A", "kept": {"c": "d"}}', 'progress-routes-kept.json'
    got = run(files=[(theirs, mine)])
    case('main: progress-routes.py\'s kept file of this phone stops it before its first launch', got[0] == 1 and got[2] == [] and any('run that tool first' in x for x in got[1]), got)
    got = run(files=[(theirs, mine), ('log-routes-kept.json', mine)])
    case('main: beside one of its own too (that tool\'s is the newer: its own does not go back over it)', got[0] == 1 and got[2] == [] and got[4], got)
    got = run(files=[('log-routes-kept.json', '{"phone": "B", "kept": {"c": "d"}}')])
    case('main: its own kept file of another phone stops it before its first launch', got[0] == 1 and got[2] == [] and got[4], got)
    got = run(files=[('log-routes-kept.json', mine)])
    case('main: its own kept file of this phone goes back first, then the run goes on', got[0] == 0 and got[2][:3] == ['put', 'same', KEEP] and got[5] == [{'c': 'd'}, {'a': 'b'}], got)
    got = run(files=[('log-routes-kept.json', mine)], diff=['kt_runs'])
    case('main: what goes back first and is not all back stops it there', got[0] == 1 and got[2] == ['put', 'same'] and got[4], got)
    got = run(shell='66', flag={'kinds': None, 'fields': None}, mode='web')
    case('main: a build before 67 that offers none: nothing shot, nothing kept, exit 0', got[:6] == (0, [], [KEEP], [], False, []), got)
    got = run(flag={'kinds': None, 'fields': None}, mode='web')
    case('main: a build 67 whose flag names none: it fails, nothing changed', got[0] == 1 and got[2] == [KEEP] and 'must offer the native Log' in got[1][0] and not got[4], got)
    got = run(shell='x')
    case('main: a build that cannot be read stops it before its first launch', got[0] == 1 and got[2] == [], got)
    for why, kw in (('the tab is the page\'s though the binary offers it', {'mode': 'web'}), ('the first launch never ended', {'keep': False}), ('what the phone holds was not read', {'held': None})):
        got = run(**kw)
        case('main: %s: it stops, nothing changed, exit 1' % why, got[0] == 1 and got[2] == [KEEP] and len(got[1]) == 1 and not got[4], got)

    def spoil(at_name, **kw):
        return lambda name, at_: at_.update(kw) if name == at_name else None
    for why, kw, part in (('a page this list does not know', {'ask': dict(asked, pages=list(PAGES) + ['new'])}, 'every page the page has is on the list: new'),
                          ('a form this list does not know', {'ask': dict(asked, forms=asked['forms'] + ['swim'])}, 'every form the page has is on the list: swim'),
                          ('a programme that has not started', {'ask': dict(asked, started=False)}, 'the page said what there is to shoot'),
                          ('a page these logs must give and do not', {'ask': dict(asked, has=dict(ask['has'], weighins=False))}, 'the page weighins'),
                          ('what the phone held not back as it was', {'diff': ['kt_runs']}, 'what the phone held is back')):
        got = run(**kw)
        f_ = [x for x in got[1] if not x.startswith('FAIL: ')]
        case('main: %s fails that and nothing else, and the values still go back, exit 1' % why, got[0] == 1 and len(f_) == 1 and part in f_[0] and got[2][-2:] == ['put', 'same']
             and got[4] is ('diff' in kw), got[:3])
    got = run(wrong=lambda name, at_: at_.update(own) if name == 'log-empty' else None)
    case('main: a programme\'s today where its first shot should be the screen with no programme fails in both rooms, exit 1',
         got[0] == 1 and [x.split('  ')[1].split(':')[0] for x in got[1][:2]] == ['log-empty.png', 'log-empty-2-dark.png'] and len(got[1]) == 3, got[1])
    got = run(wrong=spoil('log-place-run', place='body'))
    case('main: a screen that is not the one asked for fails in both rooms, exit 1', got[0] == 1 and got[1][:2] == ['FAIL  log-place-run.png: place: body', 'FAIL  log-place-run-2-dark.png: place: body']
         and len(got[1]) == 3, got[1])
    got = run(bare='log-native.png')
    case('main: a shot with nothing on it fails, exit 1', got[0] == 1 and got[1][0] == 'FAIL  log-native.png: nothing drawn' and len(got[1]) == 2, got[1])
    got = run(flag={'kinds': kinds + ['coach'], 'fields': fields})
    case('main: a kind of block that stood on no screen is said and fails nothing', got[0] == 0 and 'stood on no screen of the run: coach' in got[6], got[1])
    case('the run\'s logs are progress-routes.py\'s with the plan and a measurement, and nothing is cleared that they need',
         'kt_measurements' in LOGS_JS and 'cr.weekPlan = plan' in LOGS_JS and LOGS_JS.count('return true;') == 1 and 'kt_measurements' in NOTHING_JS)
    print('log-routes: %d cases, %s' % (n, '%d wrong' % len(bad) if bad else 'every verdict as expected'))
    return 1 if bad else 0


def main(argv=None):
    ap = argparse.ArgumentParser(description='The native Log\'s screens, each shot once it is drawn.')
    ap.add_argument('--phone')
    ap.add_argument('--rooms', default='heavyweight,dark')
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
    shell = opts.shell or build_of(sim.sh('xcrun', 'simctl', 'get_app_container', sim.udid, glass.BID, check=False).strip())
    rt, _name = sim.runtime()
    must = must_offer(shell, rt)
    if must is None:
        print('  FAIL  the app\'s build (%s) or the phone\'s runtime (%s) could not be read: whether this binary must offer the native Log is not known '
              '(pass --shell <CFBundleVersion>)' % (shell or 'not read', rt))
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
    kept_at = os.path.join(out, 'log-routes-kept.json')
    theirs = prt.kept_other(os.path.join(out, OTHER[0]), opts.phone, OTHER[1])     # before its own: beside one of this tool's, theirs is the newer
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
    ev = glass.probe(sim, 'keep', [[wait(1000), js('kept', prt.KEEP_JS), js('flag', FLAG_JS), {'op': 'log.wait', 'path': [], 'ms': 8000}, state('at')]],
                     ['-devNav', 'log'], None)
    kept, flag = (ev.first('js', label='kept') or {}).get('result'), (ev.first('js', label='flag') or {}).get('result') or {}
    here, why = shoots(flag, ev.state('at'), must)
    if why or not here:
        print('  FAIL  ' + why if why else '  this binary (build %s on %s) offers no native Log here: no native screens to shoot' % (shell, rt))
        sys.exit(1 if why or ev.timedOut else 0)
    if not isinstance(kept, dict) or not kept:
        print('  FAIL  what the phone holds could not be read: nothing was changed')
        sys.exit(1)
    prt.keep_file(kept_at, opts.phone, kept)
    kinds, fields = set(), set()

    def shoot(name, route, w, theme, shot):
        """One route's launch and its verdict; a workout the launch before left waiting has no part in these logs."""
        if os.path.exists(shot):
            os.remove(shot)
        steps = [{'op': 'log.wait', 'path': w['path'], 'form': bool(w['form']), 'ms': 12000}, wait(500), state('at'), dict(mark('shot'), hold=4000)]
        ev = glass.probe(sim, name, [steps], ['-devNav', route, *theme], lambda _l: shot)
        own = (ev.state('at') or {}).get('log') or {}
        kinds.update(own.get('blocks') or [])
        fields.update((own.get('form') or {}).get('fields') or [])
        said(os.path.basename(shot), verdict(name, w, ev, shot))
    try:
        rooms = [r for r in opts.rooms.replace(' ', ',').split(',') if r]
        # the data goes in at the end of the launch before the one that draws it, and is given time to be written down
        glass.probe(sim, 'data', [[wait(800), js('data', NOTHING_JS), wait(2500)]], [], None)
        for i, room in enumerate(rooms):
            shoot('log-empty', 'log', EMPTY, [] if room == 'default' else ['-devTheme', room], os.path.join(out, 'log-empty' + ('' if i == 0 else '-%d-%s' % (i + 1, room)) + '.png'))
        glass.probe(sim, 'data', [[wait(800), js('data', LOGS_JS), wait(2500)]], [], None)
        ev = glass.probe(sim, 'ask', [[wait(800), {'op': 'log.wait', 'path': [], 'ms': 8000}, js('ask', ASK_JS)]], ['-devNav', 'log'], None)
        ask = (ev.first('js', label='ask') or {}).get('result')
        ask = ask if isinstance(ask, dict) else {}
        said('the page said what there is to shoot, on a programme that has started', '' if ask.get('started') is True and ask.get('days') else 'answer: %s' % str(ask)[:200])
        said('every page the page has is on the list', ', '.join(sorted(set(ask.get('pages') or ['none read']) ^ set(PAGES))))
        said('every form the page has is on the list', ', '.join(sorted(set(ask.get('forms') or ['none read']) ^ {f for f, _p in FORMS})))
        todo, left = routes(ask)
        for what, why, fails in left:
            if fails:
                said(what, why)
            else:
                print('  %s: %s, not shot' % (what, why))
        for i, room in enumerate(rooms):
            theme = [] if room == 'default' else ['-devTheme', room]
            for name, route, w in todo:
                shoot(name, route, w, theme, os.path.join(out, name + ('' if i == 0 else '-%d-%s' % (i + 1, room)) + '.png'))
        for what, got, all_ in (('block', kinds, flag.get('kinds')), ('field', fields, flag.get('fields'))):
            rest = sorted(set(all_ or []) - got)
            print('  kinds of %s this binary draws that stood on no screen of the run: %s' % (what, ', '.join(rest) or 'none'))
    finally:
        put_back(kept)
    print('  %s' % ('FAIL: %d of the native Log checks' % len(bad) if bad else 'the native Log: every screen drawn; look at the shots'))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
