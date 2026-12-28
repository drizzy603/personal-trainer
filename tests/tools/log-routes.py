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
store (fields in a form), and in the shot, between the title and the tab bar, more than progress-routes.py's INK of ink.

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
one on the same phone puts it back first. A kept file of progress-routes.py's still there stops the run: that tool puts
its own back first. The caller holds the simulators' lock (test-native.sh does). Exit 0 when every check passes, 1 when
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


def want(path=(), place=None, day=None, form=None):
    """What a route's launch must show: the pages open, and where each is given the place, the day and the form."""
    return {'path': list(path), 'place': place, 'day': day, 'form': form}


def routes(ask):
    """[(the shot's name, the route, what it must show)] on the page's answer, and what of it is not shot: [(what, why,
    whether that fails)]."""
    out, left = [('log-native', 'log/workout', want(place='workout', day='today'))], []
    out += [('log-place-' + p, 'log/' + sub, want(place=p, day='none')) for p, sub in PLACES[1:]]
    days = [d for d in ask.get('days') or [] if not d.get('today')]
    for name, kind in (('rest', 'rest'), ('lift', 'lift')):
        d = next((x for x in days if x.get('kind') == kind and not x.get('logs')), None)
        if d:
            out.append(('log-day-' + name, 'log/day/' + d['iso'], want(place='workout', day='another')))
        else:
            left.append(('a %s day of the week that is not today' % name, 'this week has none', False))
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
    return 'blocks: %s' % ', '.join(own['blocks']) if name == 'log-native' and 'empty' in own['blocks'] else ''   # today's plan, not a hint to make one


def self_test():
    bad, n = [], 0
    own = {'path': [], 'card': None, 'blocks': ['exercises', 'line'], 'place': 'workout', 'day': 'today', 'form': None}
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
    for what, name, w, ev, said in (
            ('today on Workout', 'log-native', today, made(right), ''),
            ('a page', 'log-page-thisweek', want(path=['thisweek']), made(with_(path=['thisweek'], blocks=['rows'])), ''),
            ('a form over its place', 'log-form-run', want(place='run', form='run'), made(with_(place='run', day='none', form=form)), ''),
            ('the screen with no programme', 'log-empty', want(), made(with_(blocks=['empty', 'buttons'])), ''),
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
            ('the empty screen where a plan should be', 'log-native', today, made(with_(blocks=['empty'])), 'blocks: empty')):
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
    todo, left = routes(dict(ask, has=dict(ask['has'], readiness=False, notices=False), days=ask['days'][:2]))
    case('a page that is not there with these logs is left out and said, and so is a day the week has not: neither fails',
         not [x for x in todo if x[0] in ('log-page-readiness', 'log-page-notices', 'log-day-lift')] and [x[0] for x in left] ==
         ['a lift day of the week that is not today', 'the page notices', 'the page readiness'] and not any(x[2] for x in left), left)
    todo, left = routes(dict(ask, has=dict(ask['has'], weighins=False)))
    case('a page the run\'s own logs must give fails when it is not there', [x for x in left if x[2]] == [('the page weighins', 'not there with these logs', True)], left)
    todo, left = routes({})
    case('no answer at all: today, the places and the forms are still asked for, every page said', len(todo) == 8 and len([x for x in left if x[2]]) == len(MUST), (todo, left))
    case('the run\'s logs are progress-routes.py\'s with the plan and a measurement, and nothing is cleared that they need',
         'kt_measurements' in LOGS_JS and 'cr.weekPlan = plan' in LOGS_JS and LOGS_JS.count('return true;') == 1 and 'kt_measurements' in NOTHING_JS)
    print('log-routes: %d cases, %s' % (n, '%d wrong' % len(bad) if bad else 'every verdict as expected'))
    return 1 if bad else 0


def main():
    ap = argparse.ArgumentParser(description='The native Log\'s screens, each shot once it is drawn.')
    ap.add_argument('--phone')
    ap.add_argument('--rooms', default='heavyweight,dark')
    ap.add_argument('--out', default=os.path.join(HERE, '..', '..', 'screenshots', 'out', 'native'))
    ap.add_argument('--shell', default='', help='the app\'s build (CFBundleVersion); read from the app the phone holds when not given')
    ap.add_argument('--self-test', action='store_true')
    opts = ap.parse_args()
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
    kept_at, theirs = os.path.join(out, 'log-routes-kept.json'), os.path.join(out, 'progress-routes-kept.json')
    if os.path.exists(theirs):
        print('  FAIL  %s is there, of a progress-routes.py run that was cut off: run that tool first, it puts its values back' % theirs)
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
        said(os.path.basename(shot), judge(name, w, ev) or prt.blank(shot))
    try:
        rooms = [r for r in opts.rooms.replace(' ', ',').split(',') if r]
        # the data goes in at the end of the launch before the one that draws it, and is given time to be written down
        glass.probe(sim, 'data', [[wait(800), js('data', NOTHING_JS), wait(2500)]], [], None)
        for i, room in enumerate(rooms):
            shoot('log-empty', 'log', want(), [] if room == 'default' else ['-devTheme', room], os.path.join(out, 'log-empty' + ('' if i == 0 else '-%d-%s' % (i + 1, room)) + '.png'))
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
