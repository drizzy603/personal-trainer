#!/usr/bin/env python3
"""The native Progress' screens for test-native.sh (build 66): the main screen with nothing logged, the main screen with
logs, and each page behind it, one launch on its dev route each, shot once the app says it is drawn.

  progress-routes.py --phone UDID [--rooms heavyweight,dark] [--out screenshots/out/native]
  progress-routes.py --self-test        # the judging on made-up launches (no simulator)

The app is the one the phone holds. A route is `-devNav progress` or `-devNav progress/<page>`, which the page hands to the
native tab as a place to go to. The shot waits for ShellProbe's `progress.wait {path}` (the screen's content there, its
pages open, its stack at rest), not for a set time: a route that never gets there fails the run, and its shot is of
whatever stood there instead. A launch passes with the pages it asked for open and something drawn in them; the run also
wants every kind of block this binary draws (the flag's `progress.kinds`) on one screen at least, and every page the
bundled page has (`_PRG_PAGES`) on the list below, so a new one is not left out in silence.

Your week is there on Sundays alone: on another day it is said and not shot. Where the Progress tab is the page's own (iOS
below 26, a binary before 66, the screen switched off) there is nothing to shoot here: said, exit 0, and test-native.sh's
own progress routes show the page's screens.

The logs on the phone are the run's own while it lasts (three weeks of lifts, two runs, an old activity, weigh-ins, goals)
and are put back at the end, read back in a launch of their own; what the first launch kept is also in --out's
progress-routes-kept.json until then, so a run cut off half way loses nothing. The caller holds the simulators' lock
(test-native.sh does). Exit 0 when every check passes, 1 when one fails.
"""
import argparse
import datetime
import importlib.util
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def _load(name):
    spec = importlib.util.spec_from_file_location(name.replace('-', '_'), os.path.join(HERE, name + '.py'))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)       # nothing runs on import
    return m


glass = _load('tab-glass')           # its probe (one launch, a shot at every mark), its steps and native-store.py's Sim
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
    sunday, thursday = [len(routes(datetime.date(2026, 12, d))) for d in (27, 24)]
    n += 1
    if (sunday, thursday) != (14, 13):
        bad.append('the list')
    print('%s  the list: 14 screens on a Sunday, Your week not on another day' % ('ok  ' if (sunday, thursday) == (14, 13) else 'FAIL'))
    print('progress-routes: %d cases, %s' % (n, '%d wrong' % len(bad) if bad else 'every verdict as expected'))
    return 1 if bad else 0


def main():
    ap = argparse.ArgumentParser(description='The native Progress\' screens, each shot once it is drawn.')
    ap.add_argument('--phone')
    ap.add_argument('--rooms', default='heavyweight,dark')
    ap.add_argument('--out', default=os.path.join(HERE, '..', '..', 'screenshots', 'out', 'native'))
    ap.add_argument('--self-test', action='store_true')
    opts = ap.parse_args()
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
    ev = glass.probe(sim, 'keep', [[wait(1000), js('kept', KEEP_JS), js('ask', ASK_JS), {'op': 'progress.wait', 'path': [], 'ms': 8000}, state('at')]],
                     ['-devNav', 'progress'], None)
    kept, ask = (ev.first('js', label='kept') or {}).get('result'), (ev.first('js', label='ask') or {}).get('result') or {}
    mode = ((ev.state('at') or {}).get('progress') or {}).get('mode')
    if mode != 'native':
        print('  the Progress tab is the page\'s here (%s): no native screens to shoot' % (mode or 'no tab root'))
        sys.exit(1 if ev.timedOut else 0)
    if not isinstance(kept, dict) or not kept:
        print('  FAIL  what the phone holds could not be read: nothing was changed')
        sys.exit(1)
    kept_at = os.path.join(out, 'progress-routes-kept.json')
    with open(kept_at, 'w') as f:
        json.dump(kept, f)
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
                said(os.path.basename(shot), why or ('' if os.path.exists(shot) else 'no shot'))
        said('every kind of block this binary draws is on one of them', ', '.join(sorted(set(ask.get('kinds') or ['none read']) - kinds)))
    finally:
        glass.probe(sim, 'put', [[wait(800), js('put', pst.RESTORE_JS, snap=kept, keyKind=KEY, probeKey=pst.PROBE_KEY), wait(2500)]], [], None)
        ev = glass.probe(sim, 'same', [[wait(800), js('same', pst.SAME_JS, snap=kept, probeKey=pst.PROBE_KEY)]], [], None)
        now = (ev.first('js', label='same') or {}).get('result') or {}
        other = now.get('diff') if isinstance(now.get('diff'), list) else ['not read']
        said('what the phone held is back (%s values)' % now.get('compared'), ', '.join(other) + ' (kept in %s)' % kept_at if other else '')
        if not other:
            os.remove(kept_at)
    print('  %s' % ('FAIL: %d of the native Progress checks' % len(bad) if bad else 'the native Progress: every screen drawn; look at the shots'))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
