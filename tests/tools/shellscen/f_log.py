"""The native Log's drills (build 67): what the owner is left with on the tab a launch begins on, when it starts, when a
workout opens over it, when something ends, turns off or is pressed twice. All on the tab root but the last, on the bundled
page, offline; the plan and the logs are the drill's own (SEED_JS: week 3 of the pass's programme with today a lift, a run
or a rest day, whatever weekday the drill runs on; two workouts, two runs and three weigh-ins on earlier days). What is
stored comes back as a sum and a length for each key (e_progress.py's DATA_JS), so no figure or log stands in a probe
log. From build 68 the workout of these drills is the page's own (screens.workout "off" in the policy file of the launches
that open one): the iPhone's has the drills of g_workout.py.

The words of the checks are Progress' (e_progress.py), read for the Log, and three of its own. The SCREEN in front: Log
selected and native, no visit, the iPhone's screen drawn on a place and a day with the pages the drill opened, the web
view hidden under it, the bar shown, no form. A FORM: the same with one of the Log's forms standing over it as a sheet
(`form`: its kind). A VISIT: one of the page's own sheets over it. The WORKOUT (the long visit): the page's own runner in
the tab's slot, the bar up, the Log the page's for as long as it is open, and no crash mark of the native Log's. The page's
own Log (WEB): as Progress' word, with no runner on it.

  log-cold      five cold starts: the first state has the native Log in front and the page holding only its stand-in; the
                page presented the Log once, the shell heard it within 3 s of the document's start and the page never
                drew its own Log meanwhile (its line "the web one meanwhile", and WebKit's own first contentful paint,
                which a page holding only its stand-in has none of: told only where a frame was made in time, at two of
                the four starts that drew it in the proof); on the glass, shot by shot from 0.6 s
                after the app's own launch event (what the Home Screen shows before it is not judged), a ground with
                nothing on it and then the native Log as it stands at rest, never anything else between or after, the
                ground the room's, no bare shot ending 3 s or more after the document's start (a shot is stamped before
                its capture and after it, and the later stamp counts), the Log up within 12 s of the launch and at most
                one shot that could not be read; the times of each start are said, with the load. Then the same judging on a start with the Log off by the policy file, which must find the page's own
                Log (the drill's own proof that it can). No start here goes badly: none holds hello or the present's
                answer back, so "a start that goes badly ends on the web Log, whole" is held on the page's side only
                (spec 160, in Chromium), and the page's line "the web one meanwhile" was read above 0 on an app only with
                an altered page (one that does not wait for the shell at all), never by a start of the shipped one. The shipped binary has no launch argument that holds the shell's answer to the present
  log-links     a cold start by trovo://start on a lift day (START's own way: the overview as a visit over the native Log,
                no workout begun), on a run day (the Run place with its form standing: the probe's wait for its sheet
                answers) and on a rest day (today's page, no toast), and by trovo://share (the Coach is the first tab,
                nothing of the Log failed)
  log-workout   the workout opened from the float (the overview, a visit; Begin workout), left for another tab and found
                again, ended with the document and resumed, discarded by the Log's own question, begun again, finished
                (COMPLETE, a visit) and closed: the WORKOUT each time it is open, the SCREEN each time it is not, the bar
                where it was; frame by frame (`watchTabs` against the page's frames) the page is on the glass on its plain
                ground only while the runner stands on it
  log-wckill    the WebContent killed with a page of the Log open, with a form standing and with the workout open: the
                native screen stays on the glass until the next document has taken over (the first two), the next taps
                work, the workout waits to be resumed and resumes; every wait of the launch answers (KILL_WAITS)
  log-policy    the policy file's screens.log "off" with a page open, with a form standing and with the workout open: the
                page's own Log at once (the form's sheet gone: two taps on the bar land after it; the workout still open
                and the page's own Log behind it once it is left), Progress, Settings, the bar and the Coach untouched, About says the policy file did it
  log-switch    this iPhone's switch (About > Native Log): off, the page's own Log at once and the key written; on, the
                native one at once and the key gone; the other native tabs untouched
  log-forms     the forms' real slide: a form closed while its sheet still comes up (the page selects another tab; no
                sheet is left, the next tap on the bar lands), a second form asked for while the first one's sheet still
                goes (its sheet stands, alone: the probe's own wait for a sheet that is up says so, since the state's
                `form` is only the store's word; every wait of the launch is held to what it was meant to answer,
                FORM_WAITS), the sheet's rest (a finger where the bar is lands on RestView as the sheet has
                come up and still 0.15 s later, and on the form 0.55 s after the first: a rest of 0.15 s or less, or
                of 0.6 s or more, fails; what the drill does not hold is where Save lies under that finger); then each form's save as the intent log.save with fields typed
                in this tool (the page's half of a save: no form is open, and no tool presses the sheet's own Save or
                types into it) and undone by the toast: the form's own key back to the byte, no log, programme or goal
                changed
  log-twice     double taps: Start (one overview, one act taken), a day (the glass on that day), a weigh-in's Delete in
                one task (one row gone, the second refused busy), the row that moved up pressed 0.6 s later (held by the
                page's rest of its kind or by the shell's own press rule: the drill says which, and the load), two Deletes
                1.3 s apart (both go), Undo twice (one row back), the intent log.save sent twice with one nonce and fields typed in this
                tool (one log; the page's half: no tool presses a sheet's Save twice)
  log-marker    a crash marker of the screen left behind (presenting log@...): the next launch shows the page's own Log
                under the native bar, the other native tabs untouched, About says why, once; Try native Log again brings it
                back at the launch after
  log-breaker   three log.* questions in a row with no answer: the native Log alone goes off for this page build, About
                says it is paused; Try native Log again brings it back at the next launch
  log-classic   the classic root: there is no native Log. The page's own draws under the page's own bar, the flag names no
                kinds, ShellProbe's steps are errors that do nothing, About says the native bar is off

What no drill here does: type into a form, press its Save or Cancel, or drag its sheet. The probe of the binary that went
out as build 67 has those steps written (log.type, log.fill, log.link, log.save, log.cancel, log.away) but its run loop
does not know their names (`unknownStep`); log-forms says so as a fact at every run and takes the steps a probe has: a
form comes up by its button and goes when the page selects another tab. The four saves of log-forms and log-twice's
double save are the intent log.save with fields typed in this tool, sent with no form open: they hold the page's half of
a save (what it checks, files and undoes). What the sheet's own Save sends, and what typing into the sheet leaves in it,
no tool holds.

SELF_TEST(case) (native-shell.py --self-test runs it): the readings of a made-up state that is right for each word above,
then one fault at a time, each drill's own judging on made-up facts, and drills themselves run on made-up launches
(`played`: the probe's launch replaced, no simulator), right and then with one thing wrong.
"""
import datetime
import importlib.util
import os
import shutil
import struct
import sys
import tempfile
import time
import zlib

import native_shell as shell
from native_shell import intent, js, mark, state, step, wait

prg = sys.modules.get('shellscen_e_progress')
if prg is None:   # loaded by itself: Progress' drills are its model
    _spec = importlib.util.spec_from_file_location('shellscen_e_progress', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'e_progress.py'))
    prg = importlib.util.module_from_spec(_spec)
    sys.modules['shellscen_e_progress'] = prg
    _spec.loader.exec_module(prg)

S_COLD, S_LINKS, S_WORK, S_KILL, S_POLICY, S_SWITCH = 'log-cold', 'log-links', 'log-workout', 'log-wckill', 'log-policy', 'log-switch'
S_FORMS, S_TWICE, S_MARKER, S_BREAKER, S_CLASSIC = 'log-forms', 'log-twice', 'log-marker', 'log-breaker', 'log-classic'
LATE = 'the web one meanwhile'          # the page's line when it drew its own Log for want of an answer (_fpLate)
HELD = 'press: what was under the finger has just changed'   # the shell's own rule (ProgressStore.press)
# The probe's words for a form's sheet on its way up or down: the sheet's own, and the stack's, which UIKit says is in a
# transition for as long as a sheet presented over it moves (the probe asks the stack first).
MOVING = ('its sheet is moving', 'its stack is moving')
REST_STILL, REST_OVER = 150, 550        # log-forms' second and third finger on a form's sheet, ms after the first (the rest is 0.35 s)
NO_FORM = 'no form is up'               # the probe's word for a wait for a form while the store has none
# log-forms' first launch: what each of its seven waits is meant to answer. The second and the fifth are 1 ms long and
# meant to run out: a sheet on its way up (120 ms after its button), and the first form's sheet on its way down, or
# gone already, as the second is asked for. The fourth and the sixth are the only word that a form's sheet STANDS.
FORM_WAITS = ('ok', MOVING, 'ok', 'ok', MOVING + (NO_FORM,), 'ok', 'ok')
# log-wckill's launch: its six waits are all meant to answer (a page open, the main screen again, the form's sheet
# standing before its kill, and the Log at rest in each of the next documents)
KILL_WAITS = ('ok',) * 6
OUT = ': one is out'                    # the shell's line for a press whose act is still out (ProgressStore.send)
COLD_HOLD = 3000                        # the page's FP_COLD_HOLD (ms)
COLD_WIDE = 12000                       # from the app's launch to the Log on the glass at the latest (ms): a start that never loads its page
WAY_IN = 600                            # the Home Screen's own way into the app, from the app's launch (ms): its shots are not judged
GROUNDS = {'heavyweight': 245.0, 'dark': 11.0}   # a room's ground as a shot reads it (mean luminance)
# The system's own launch screen (LaunchScreen.storyboard: Heavyweight's paper in every room) stands until the app's first
# frame, which no log line times: in a room with another ground its shots are told from the app's by what follows them.
LAUNCH = GROUNDS['heavyweight']
RETRY_JS = "var b = document.getElementById('fp-log-retry'); if (!b) return { clicked: false }; b.click(); return { clicked: true };"
BEGIN_JS = ("var b = Array.prototype.filter.call(document.querySelectorAll('button'), function (x) { return x.textContent.trim() === 'Begin workout'; })[0];"
            " if (!b) return { clicked: false }; b.click(); return { clicked: true };")
# The plan and the logs, days counted back from args.today (the host's day, which is the simulator's); every id is fixed.
SEED_JS = r"""
var d = function (n) { return addDays(args.today, -n); };
var cr = getCustomRoutine(); if (!cr) return { ok: false, why: 'no programme' };
var dow = (new Date(args.today + 'T12:00:00').getDay() + 6) % 7;
lsSet('kt_week', 3); currentWeek = 3; localStorage.setItem('kt_week_monday', d(dow));
var plan = getWeekPlanForWeek(3).map(function (p) { return p.type; });
var slot = plan.filter(function (t) { return _planEntry(t).isLift; })[0];
plan[dow] = args.kind === 'lift' ? slot : args.kind === 'run' ? 'Run' : 'Rest';
cr.weekPlan = plan;
cr.weeks.forEach(function (w) { delete w.weekPlan; if (args.kind === 'run') { w.runs = w.runs || {}; w.runs[DOW_NAMES[dow]] = { km: 5, type: 'easy' }; } });
if (typeof _runnerInProgress === 'function' && _runnerInProgress()) _runnerDraftGone();   // a workout the launch before left open or waiting
['kt_runner_draft', 'kt_skips', 'kt_native_log_off'].forEach(function (k) { localStorage.removeItem(k); });
var lift = function (id, n, name, w) { var set = {}; set[name] = [null, w]; return { id: id, date: d(n), type: slot, week: 3, note: '', prs: [],
  exercises: [{ name: name, sets: 2, reps: [6, 6], weight: w, weightLog: [w, w], rpe: 8 }], wSet: set }; };
var run = function (id, n, km, time) { return { id: id, date: d(n), distance: km, time: time, type: 'easy', note: '' }; };
var bw = function (id, n, w) { return { id: id, date: d(n), weight: w }; };
var ok = setCustomRoutine(cr) !== false && lsSet('kt_sessions', [lift(1700000000002, 9, 'Bench Press', 150), lift(1700000000001, 16, 'Bench Press', 145)]) !== false
  && lsSet('kt_runs', [run(1700000000005, 8, 5.2, '27:30'), run(1700000000004, 11, 8, '44:00')]) !== false
  && lsSet('kt_bw', [bw(1700000000013, 8, 181), bw(1700000000012, 10, 182), bw(1700000000011, 12, 183)]) !== false;
['kt_sports', 'kt_measurements'].forEach(function (k) { lsSet(k, []); });
lsSet('kt_weights', { 'Bench Press': 150 });
if (typeof recomputePRs === 'function') recomputePRs();
render();
var now = getWeekPlan()[dow] || {};
return { ok: ok, week: currentWeek, started: _programmeStarted(), today: now.isLift ? 'lift' : now.isRun ? 'run' : now.isRest ? 'rest' : String(now.type) };
"""
LOOK_JS = r"""
var el = document.getElementById('runner-root');
return { under: document.documentElement.classList.contains('fp-under'), hollow: !!document.querySelector('#screen>.kt-fp-ph'),
  runner: typeof runnerOpen !== 'undefined' && !!runnerOpen, layer: !!(el && el.style.display === 'block'),
  waiting: typeof _runnerInProgress === 'function' && !!_runnerInProgress() && !(typeof runnerOpen !== 'undefined' && runnerOpen),
  key: localStorage.getItem('kt_native_log_off') };
"""
# The page's frames as e_progress.py's FRAMES_JS takes them, with whether the runner's layer stands in them.
FRAMES_JS = r"""
var all = window.__lgFrames = [], last = '', n = 0;
var look = function () {
  var el = document.getElementById('runner-root');
  var now = { tab: currentTab, under: document.documentElement.classList.contains('fp-under'), layer: !!(el && el.style.display === 'block') };
  var key = JSON.stringify(now); n = key === last ? n + 1 : 0; last = key;
  if (n < 2) { now.n = n; now.wall = Date.now(); all.push(now); }
  if (window.__lgFrames === all) requestAnimationFrame(look);
};
look(); return true;
"""
FRAMES_READ_JS = "var all = window.__lgFrames || []; window.__lgFrames = null; return { frames: all };"
COLD_JS = r"""
var S = (window._fp && _fp.over && _fp.over.log) || {};
return { origin: Math.round(performance.timeOrigin), room: document.documentElement.getAttribute('data-room'),
  paints: performance.getEntriesByType('paint').map(function (p) { return [p.name, Math.round(p.startTime)]; }) };
"""
SET_JS = r"""
if (typeof runnerOpen === 'undefined' || !runnerOpen) return { open: false };
runnerLogAllAtTarget();
var done = 0; Object.keys(runnerCompleted || {}).forEach(function (k) { done += Number(runnerCompleted[k]) || 0; });
return { open: true, sets: done };
"""
FINISH_JS = "if (typeof runnerOpen === 'undefined' || !runnerOpen) return { open: false }; runnerFinishSession(); return { open: true };"
COMPLETE_JS = "closeCompleteSheet(); return true;"
SWITCH_JS = "_fpTabSwitch('log', args.on); return { key: localStorage.getItem('kt_native_log_off') };"
BW_JS = "return { n: (lsGet('kt_bw') || []).length, runs: (lsGet('kt_runs') || []).length };"
TAB_JS = "switchTab(args.tab); return true;"
# key, the key its save writes, the fields this tool sends in log.save (every value text; typed here, never in the form:
# that these are what the sheet's own Save sends is held by nothing)
FORMS = (('run', 'kt_runs', {'km': '5', 'time': '27:30', 'type': 'easy'}), ('weight', 'kt_bw', {'weight': '181.4'}),
         ('measures', 'kt_measurements', {'waist': '32'}), ('activity', 'kt_sports', {'type': 'Cycling', 'minutes': '40'}))
# what a save or its Undo must leave alone, whatever else the app keeps for itself
LOGS = ('kt_sessions', 'kt_runs', 'kt_bw', 'kt_measurements', 'kt_sports', 'kt_routine', 'kt_weights', 'kt_prs', 'kt_week', 'kt_bw_goal', 'kt_streak_days')
FORM_STEPS = ('log.type', 'log.fill', 'log.link', 'log.save', 'log.cancel', 'log.away')


def other_day(weekday):
    """The strip's place (1 Monday to 7 Sunday) of the day after `weekday` (0 Monday), Monday's after a Sunday: a day that is not
    today. The second place, always pressed, was today's own on a Tuesday: nothing to change, nothing to tell (29 Dec's gate)."""
    return (weekday + 1) % 7 + 1


def today():
    return datetime.date.today().isoformat()


# ── what a state shows ───────────────────────────────────────────────────────────────────────────────────────────────

def face(e):
    """Progress' reading of a native tab, for the Log, with where its glass is and the form over it."""
    own = (e or {}).get('log') or {}
    return dict(prg.face(e, 'log'), place=own.get('place'), day=own.get('day'), form=(own.get('form') or {}).get('kind'))


def look(label):
    """Steps: a state, and what only the page knows of it."""
    return [state(label), js('own ' + label, LOOK_JS)]


def seen(ev, label):
    o = prg.result(ev, 'own ' + label)
    return dict(face(ev.state(label)), **{k: o.get(k) for k in ('under', 'hollow', 'runner', 'layer', 'waiting')})


def is_screen(f, path=(), place=None, day=None, form=None):
    return prg.is_screen(f, path, None, 'log') and f['form'] == form and place in (None, f['place']) and day in (None, f['day'])


def is_visit(f):
    return prg.is_visit(f, 'log') and f['form'] is None


def is_workout(f):
    return prg.on_tab(f, 'log') and f['mode'] == 'web' and f['visit'] is False and not f['screen'] and f['web'] is True and not f['clear'] and f['bar'] is True \
        and f['sheets'] == 0 and f['marker'] is False and f['form'] is None and f.get('runner') is True and f.get('layer') is True and f.get('under') is False


def is_web(f, sheets=0):
    return prg.is_web(f, sheets, 'log') and f['form'] is None and f.get('runner') is False


def is_classic(f):
    return prg.is_classic(f, 'log')


def seed(kind='rest'):
    return [js('seed', SEED_JS, today=today(), kind=kind), wait(900), step('log.wait', path=[], ms=8000)]


def seeded(c, s, ev, kind='rest'):
    r = prg.result(ev, 'seed')
    return c.rep.check(s, 'the drill\'s own plan and logs are in place (week 3, today a %s day)' % kind,
                       r.get('ok') is True and r.get('week') == 3 and r.get('started') is True and r.get('today') == kind, r)


def press(what, path=None, value=None, ms=400):
    return [step('log.press', id=what, **({} if value is None else {'value': value}))] + (
        [step('log.wait', path=list(path), ms=8000)] if path is not None else []) + [wait(ms)]


def steps_of(ev):
    return [{k: x.get(k) for k in ('ev', 'id', 'kind', 'ok', 'ms', 'error', 'op') if k in x} for x in ev if str(x.get('ev')).startswith('log.') or x.get('ev') == 'unknownStep']


def unfound(ev):
    """The Log's presses that found no control, and its waits that ran out."""
    return [x for x in steps_of(ev) if x.get('ev') in ('log.press', 'log.wait') and x.get('ok') is not True]


def waits_of(ev):
    """The launch's waits for the Log, in order: 'ok', or the probe's reason for the one that ran out."""
    return ['ok' if x.get('ok') is True else str(x.get('error')) for x in ev.all('log.wait')]


def wait_faults(got, want):
    """A launch's waits (`got`, waits_of) against what each was meant to answer (`want`: 'ok', or the reasons a wait
    that is meant to run out may give): [(which, its answer, what was meant)] for each that differs, counted from 1;
    which 0 when the launch had more or fewer waits than were meant, and then nothing else is said of them."""
    if len(got) != len(want):
        return [(0, '%d waits' % len(got), '%d waits' % len(want))]
    return [(i + 1, g, w) for i, (g, w) in enumerate(zip(got, want)) if g != w and not (isinstance(w, tuple) and g in w)]


def taps_after(ev, label):
    """The taps on the bar that followed a state, in order: (tab, True when the tap landed and was taken, else what
    stopped the finger)."""
    e = ev.state(label)
    at = next((i for i, x in enumerate(ev) if x is e), len(ev))
    return [(x.get('tab'), True if x.get('activated') is True else str(x.get('error'))) for x in ev[at:] if x.get('ev') == 'tapTab']


def unpressed(ev):
    """The Log's presses that found no control."""
    return [x for x in steps_of(ev) if x.get('ev') == 'log.press' and x.get('ok') is not True]


def notes(e):
    """The lines the Log's store wrote down (its last eighty)."""
    return ((shell.tab_host(e, 'log').get('store') or {}).get('events')) or []


def overlay(e):
    """The shell's own toast and question."""
    return shell.screens(e).get('overlay') or {}


def controls(e):
    return ((e or {}).get('log') or {}).get('controls') or []


def outcomes(ev, name='log.act', after=0, upto=9e15):
    return [r.get('outcome') for r in shell.intents(ev, name) if after < r.get('asked', 0) <= upto]


def about_log(ev, label):
    ab = shell.about_of(ev, label)
    return {'sub': ab.get('logSub'), 'retry': ab.get('logRetry'), 'sheet': (ab.get('logSheet') or '')[:300], 'status': shell.ab_screen(ab, 'log')}


def others_native(e):
    """The other native tabs stay the iPhone's."""
    return all(shell.rtab(e, t).get('mode') == 'native' for t in ('progress', 'settings')) and shell.rcoach(e).get('mode') == 'native'


def others(e):
    return {t: shell.rtab(e, t).get('mode') for t in ('progress', 'settings')} | {'coach': shell.rcoach(e).get('mode')}


def t_of(ev, label):
    return (ev.state(label) or {}).get('t', 0)


# ── a cold start ─────────────────────────────────────────────────────────────────────────────────────────────────────

def cells(png):
    """A shot's glass between the clock and the bar as a grid of mean luminances (12 by 19 cells), None when it cannot be read."""
    data = shell.png_bmp(png) if os.path.exists(png) else None
    if not data:
        return None
    w, h = shell.bmp_size(data)
    out = [shell.bmp_luma(data, (w * (0.06 + 0.075 * i), h * (0.09 + 0.04 * j), w * (0.06 + 0.075 * i) + 36, h * (0.09 + 0.04 * j) + 36), step=6) for j in range(19) for i in range(12)]
    return None if any(x is None for x in out) else out


def kind_of(grid, ref):
    """What a shot's grid shows: ('bare', its luminance) when every cell reads the same (a ground and nothing on it),
    ('log', ...) when it is the native Log as `ref`, its shot at rest, has it (under one cell in eight differs), else
    ('other', ...): something else is drawn."""
    lo, hi, mid = min(grid), max(grid), sorted(grid)[len(grid) // 2]
    if hi - lo <= 3:
        return ('bare', round(mid, 1))
    off = sum(1 for a, b in zip(grid, ref) if abs(a - b) > 6) if ref and len(ref) == len(grid) else len(grid)
    return ('log' if off * 8 < len(grid) else 'other', round(mid, 1))


def cold_checks(d):
    """The judging of one cold start, on what its launch gave (`d`): [(what, ok, detail)]. `shots` are (ms from the app's
    launch before the capture, the same after it, kind, luminance), those of the Home Screen's way in left out (begun
    less than WAY_IN after the app's own launch event, which itself comes 1.3 to 3 s after the tap on the icon: none of
    that glass is judged); `began` is the document's start on that clock; `unread` how many shots could not be read.
    The 3 s are the page's own (FP_COLD_HOLD): what it may wait on its stand-in once its document has begun. A shot
    shows the glass at some moment between its two stamps (a capture takes 0.4 s at the median and up to 1.4 s), so the
    bound is held on the later one: a bare shot may not END 3 s or more after the document's start. Before the
    document the glass waits for WebKit, as under every build, and how long that took is said beside the result: on a
    simulator that had just run another tool it took 3.4 s at a load of 3, and 1.3 s when calm. It is bounded only
    widely, by the last check: the Log's first shot has ended within COLD_WIDE of the launch."""
    kinds = [k for _, _, k, _ in d['shots']]
    at = kinds.index('log') if 'log' in kinds else None
    bare = [(t, u, l) for t, u, k, l in d['shots'][:at] if k == 'bare'] if at is not None else []
    gap = None if d['heard'] is None or d['origin'] is None else d['heard'] - d['origin']
    early = [at_ for name, at_ in d.get('paints') or [] if name == 'first-contentful-paint' and (gap is None or at_ < gap)]
    span = d['shots'][at][0] - bare[0][0] if bare else 0
    # the last shot that was still bare, counted from the document's start to the end of its capture
    late = None if d.get('began') is None else (bare[-1][1] - d['began'] if bare else 0)
    # the room's ground once it has shown, and before it only the launch screen's: paper after Lime's ground is a flash
    own = [abs(l - d['ground']) <= 8 for _, _, l in bare]
    since = own.index(True) if True in own else len(own)
    grounds = all(own[since:]) and all(abs(l - LAUNCH) <= 8 for _, _, l in bare[:since])
    up = d['shots'][at][1] if at is not None else None
    unread = d.get('unread')
    return [
        ('the first state has the native Log in front, on today, the page holding only its stand-in', is_screen(d['first'], place='workout', day='today') and d['first'].get('hollow') is True,
         d['first']),
        ('the page presented the Log once, the shell heard it within 3 s of the document\'s start, and the page never drew its own Log meanwhile',
         d['presents'] == 1 and gap is not None and 0 <= gap < COLD_HOLD and d['late'] == 0 and not early,
         {'presents': d['presents'], 'ms from the document': gap, 'late lines': d['late'], 'painted before the present, at': early}),
        ('on the glass from %.1f s after the app\'s own launch event on: a ground with nothing on it, then the native Log as it stands at rest, nothing else between or after; the ground is '
         'the room\'s (before it only the launch screen\'s, never after it); no bare shot ended 3 s or more after the document\'s start; at most one shot could not be read' % (WAY_IN / 1000.0),
         at is not None and set(kinds[:at]) <= {'bare'} and set(kinds[at:]) == {'log'} and grounds and late is not None and late < COLD_HOLD and type(unread) is int and unread <= 1,
         {'shots (begun, ended, kind)': [(t, u, k) for t, u, k, _ in d['shots']], 'grounds': sorted({l for _, _, l in bare}), 'the room\'s': d['ground'], 'the document began': d.get('began'),
          'the last bare shot ended, from the document\'s start': late, 'bare from the first judged shot (WebKit\'s start in it)': span, 'shots that could not be read': unread}),
        ('the native Log is on the glass within %d s of the app\'s launch: a start that does not load its page for many seconds fails here, whatever the document\'s own clock says'
         % (COLD_WIDE // 1000), up is not None and up <= COLD_WIDE, {'the Log\'s first shot ended': up, 'the document began': d.get('began')}),
    ]


def cold_start(c, name, tmp, ref, args=()):
    """One cold start, shot from the launch until its first state: what cold_checks judges, and the times for the report."""
    shots, t0 = [], time.time()

    def during(events):
        if len(shots) >= 40 or (events.first('state') and shots and shots[-1][3]):
            return
        p, t = os.path.join(tmp, '%s-%02d.png' % (name, len(shots))), time.time()
        c.sim.screenshot(p)
        shots.append((int(t * 1000), int(time.time() * 1000), p, bool(events.first('state'))))   # stamped before its capture and after it
    ev = shell.shell_probe(c.sim, name, [[step('log.wait', ms=8000), *look('first'), js('cold', COLD_JS), wait(1500), mark('start')]], args=args, during=during)
    launched = (ev.first('launch') or {}).get('wall') or int(t0 * 1000)
    grids = [(t - launched, u - launched, cells(p)) for t, u, p, _ in shots]
    read = [(t, u, kind_of(g, ref)) for t, u, g in grids if g]
    for _, _, p, _ in shots:
        if os.path.exists(p):
            os.remove(p)
    cold = prg.result(ev, 'cold')
    pres = [x for x in shell.page_events(ev, 'present') if x.get('screen') == 'log']
    d = {'first': seen(ev, 'first'), 'presents': len(pres), 'heard': pres[0].get('wall') if pres else None, 'origin': cold.get('origin'),
         'late': len([x for x in shell.page_events(ev, 'log') if LATE in str(x.get('text'))]), 'shots': [(t, u, k, l) for t, u, (k, l) in read if t >= WAY_IN],
         'ground': GROUNDS.get(cold.get('room'), GROUNDS['heavyweight']), 'unread': len(grids) - len(read), 'paints': cold.get('paints')}
    d['began'] = None if d['origin'] is None else d['origin'] - launched
    times = {'shots taken': len(grids), 'shots that could not be read': d['unread'], 'way in (not judged)': [(t, k) for t, _, (k, _) in read if t < WAY_IN], 'document began': None if d['origin'] is None else d['origin'] - launched,
             'present heard': None if d['heard'] is None else d['heard'] - launched, 'drawn after bootDone': (ev.first('log.wait') or {}).get('ms'), 'paints': cold.get('paints')}
    return d, times


def scen_cold(c):
    s = S_COLD
    tmp = tempfile.mkdtemp(prefix='fp-log-cold-')
    try:
        ref = []

        def rest(events):
            if events.first('state') and not ref:
                p = os.path.join(tmp, 'ref.png')
                c.sim.screenshot(p)
                ref.append(cells(p))
        ev = shell.shell_probe(c.sim, 'log-cold-seed', [[wait(1500), *seed('rest'), wait(900), *look('rest'), wait(2500)]], during=rest)
        seeded(c, s, ev)
        ref = ref[0] if ref else None
        c.rep.check(s, 'the native Log at rest is shot, to hold each start\'s shots against', bool(ref) and is_screen(seen(ev, 'rest'), place='workout', day='today')
                    and kind_of(ref, ref)[0] == 'log', {'face': seen(ev, 'rest'), 'cells': len(ref or [])})
        for i in range(1, 6):
            load = shell.load1()
            d, times = cold_start(c, 'log-cold-%d' % i, tmp, ref)
            for what, ok, detail in cold_checks(d):
                c.rep.check(s, 'start %d: %s' % (i, what), ok, detail)
            c.rep.fact(s, 'start %d (1-minute load %.0f), ms from the app\'s launch: %s; its shots (begun, ended, kind): %s' % (i, load, times, [(t, u, k) for t, u, k, _ in d['shots']]))
        # one start in Lime, whose ground is not the launch screen's: the first frame's room is the launch's own (-devTheme)
        lime = []

        def rest_lime(events):
            if events.first('state') and not lime:
                p = os.path.join(tmp, 'ref-lime.png')
                c.sim.screenshot(p)
                lime.append(cells(p))
        ev = shell.shell_probe(c.sim, 'log-cold-lime-rest', [[step('log.wait', ms=8000), wait(900), *look('rest'), wait(2500)]], args=['-devTheme', 'dark'], during=rest_lime)
        lime = lime[0] if lime else None
        load = shell.load1()
        d, times = cold_start(c, 'log-cold-lime', tmp, lime, args=['-devTheme', 'dark'])
        c.rep.check(s, 'a start in Lime: the Log at rest in that room was shot to hold it against, and the start read its ground as Lime\'s', bool(lime) and kind_of(lime, lime)[0] == 'log'
                    and kind_of(lime, ref)[0] == 'other' and is_screen(seen(ev, 'rest'), place='workout', day='today') and d['ground'] == GROUNDS['dark'],
                    {'face': seen(ev, 'rest'), 'ground': d['ground'], 'against Heavyweight\'s shot': kind_of(lime, ref)[0] if lime else None})
        for what, ok, detail in cold_checks(d):
            c.rep.check(s, 'the start in Lime: %s' % what, ok, detail)
        c.rep.fact(s, 'the start in Lime (1-minute load %.0f), ms from the app\'s launch: %s; its shots (begun, ended, kind, ground): %s' % (load, times, [(t, u, k, round(l)) for t, u, k, l in d['shots']]))
        d, times = cold_start(c, 'log-cold-web', tmp, ref, args=shell.web_log(c))
        got = [ok for _, ok, _ in cold_checks(d)]
        c.rep.check(s, 'the same judging on a start with the Log off by the policy file finds the page\'s own Log: its state, its present, its shots and the Log\'s coming each fail',
                    got == [False] * 4, {'checks': got, 'face': d['first'], 'shots': [(t, u, k) for t, u, k, _ in d['shots']], 'times': times})
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


# ── a cold start by a link ───────────────────────────────────────────────────────────────────────────────────────────

def scen_links(c):
    s = S_LINKS
    url = ['-fpOpenURL', 'trovo://start']
    for kind in ('lift', 'run', 'rest'):
        ev = shell.shell_probe(c.sim, 'log-links-seed-' + kind, [[wait(1500), *seed(kind), wait(600)]])
        seeded(c, s, ev, kind)
        # on a run day the form's sheet is waited for before the state is read: the state's `form` is the store's word,
        # and only the probe's wait says that the sheet is up
        stands = [step('log.wait', form=True, ms=8000)] if kind == 'run' else []
        ev = shell.shell_probe(c.sim, 'log-links-' + kind, [[wait(3200), *stands, *look('link'), mark('start-' + kind)]], args=[*url, *shell.web_workout(c)])
        f, e = seen(ev, 'link'), ev.state('link')
        if kind == 'lift':
            c.rep.check(s, 'trovo://start on a lift day: START\'s own way, the overview as a visit over the native Log, no workout begun yet', is_visit(f) and f['sheets'] == 1
                        and f.get('runner') is False and not prg.failures(ev), {'face': f, 'failed': prg.failures(ev)})
        elif kind == 'run':
            c.rep.check(s, 'trovo://start on a run day: the Run place with its form standing (its sheet up: the probe\'s wait for it answered within 8 s)',
                        is_screen(f, place='run', form='run') and waits_of(ev) == ['ok'] and not prg.failures(ev),
                        {'face': f, 'waits': waits_of(ev), 'failed': prg.failures(ev), 'notes': notes(e)[-6:], 'steps': steps_of(ev)})
        else:
            c.rep.check(s, 'trovo://start on a rest day: today\'s page of the native Log, and no toast', is_screen(f, place='workout', day='today') and not overlay(e).get('toast')
                        and not prg.failures(ev), {'face': f, 'toast': overlay(e).get('toast'), 'failed': prg.failures(ev)})
    ev = shell.shell_probe(c.sim, 'log-links-share', [[wait(3200), *look('link'), mark('share')]], args=['-fpOpenURL', 'trovo://share'])
    f, e = seen(ev, 'link'), ev.state('link')
    c.rep.check(s, 'trovo://share: the Coach is the first tab, the Log not in front and nothing of it failed', shell.root(e).get('selected') == 'coach' and f['pageTab'] == 'coach'
                and not f['screen'] and shell.rtab(e, 'log').get('mode') == 'native' and not prg.failures(ev),
                {'selected': shell.root(e).get('selected'), 'face': f, 'failed': prg.failures(ev)})


# ── the workout ──────────────────────────────────────────────────────────────────────────────────────────────────────

def stray(events, frames):
    """The moments the owner saw the page on its plain ground without the runner on it (`events`: the root's, frame by
    frame; `frames`: the page's): the page's own Log, or a bare ground. A moment is the root showing the page on its ground
    while the page's newest frame then, or one it drew before the root changed again, has no runner's layer. None when the
    page never came on its ground."""
    spans = []
    for i, e in enumerate(events):
        if e.get('ground'):
            spans.append((e.get('wall', 0), events[i + 1].get('wall', 9e15) if i + 1 < len(events) else 9e15, e))
    if not spans:
        return None
    bad = []
    for a, b, e in spans:
        before = [f for f in frames if f.get('wall', 9e15) <= a]
        inside = [f for f in frames if a < f.get('wall', 0) < b]
        off = [f for f in before[-1:] + inside if f.get('layer') is not True or f.get('tab') != 'log']
        if e.get('tab') != 'log' or not (before or inside) or off:
            bad.append({'root': {k: e.get(k) for k in ('tab', 'native', 'page', 'ground', 'bar', 'wall')}, 'page': off[:3]})
    return bad


def frames_of(ev, label):
    """The root's frames and the page's between the steps `frames <label>` and `frames read <label>`."""
    t0 = (ev.first('js', label='frames ' + label) or {}).get('t', 9e9)
    t1 = (ev.first('js', label='frames read ' + label) or {}).get('t', 0)
    return [e for e in ev.all('tabs') if t0 <= e.get('t', -1) <= t1], prg.result(ev, 'frames read ' + label).get('frames') or []


def watched(label, *steps):
    return [js('frames ' + label, FRAMES_JS), step('watchTabs', ms=9000), wait(300), *steps, js('frames read ' + label, FRAMES_READ_JS)]


def begin(label):
    """The float's Start, the overview it brings, Begin workout: states `<label> overview` and `<label>`."""
    return [*press('start', ms=1500), *look(label + ' overview'), js('begin ' + label, BEGIN_JS), wait(2200), *look(label)]


def scen_workout(c):
    s = S_WORK
    ev = shell.shell_probe(c.sim, 'log-workout', [
        [wait(1500), *seed('lift'), *look('screen'), *watched('in', *begin('workout')), mark('workout'), step('tapTab', tab='progress'), step('progress.wait', ms=8000), wait(300), state('away'),
         step('tapTab', tab='log'), wait(1200), *look('found again'), js('set', SET_JS), wait(900), step('reload')],
        [wait(1500), step('log.wait', ms=8000), *look('waiting'), mark('waiting'), *watched('resume', *press('resume', ms=2200), *look('resumed')), step('reload')],
        [wait(1500), step('log.wait', ms=8000), *press('discard', ms=900), state('asked'), mark('asked'), step('confirm', yes=True), wait(1500), step('log.wait', ms=8000), *look('discarded'),
         *begin('second'), js('set 2', SET_JS), wait(900), *watched('out', js('finish', FINISH_JS), wait(2600), *look('complete')), mark('complete'), js('close', COMPLETE_JS), wait(1500),
         step('log.wait', ms=8000), *look('done'), mark('done')]], args=shell.web_workout(c), timeout=240)
    seeded(c, s, ev, 'lift')
    names = ('screen', 'workout overview', 'workout', 'found again', 'waiting', 'resumed', 'discarded', 'second overview', 'second', 'complete', 'done')
    f = {n: seen(ev, n) for n in names}
    ctl = {n: controls(ev.state(n)) for n in ('screen', 'waiting', 'discarded', 'done')}
    c.rep.check(s, 'the float\'s Start brings the overview as a visit over the native Log, and Begin workout the WORKOUT: the page\'s runner in the tab\'s slot, the bar up, no crash mark of the Log\'s',
                is_screen(f['screen'], place='workout', day='today') and 'start' in ctl['screen'] and is_visit(f['workout overview']) and is_workout(f['workout']),
                {n: f[n] for n in ('screen', 'workout overview', 'workout')} | {'controls': ctl['screen'], 'steps': steps_of(ev)})
    away = ev.state('away')
    c.rep.check(s, 'left for Progress and found again: Progress is the iPhone\'s own meanwhile, the WORKOUT stands on Log as it was',
                prg.is_screen(prg.face(away), tab='progress') and is_workout(f['found again']), {'away': prg.face(away), 'again': f['found again']})
    bars = {n: (shell.rbar(ev.state(n)).get('frame'), shell.rbar(ev.state(n)).get('hidden')) for n in ('screen', 'workout', 'found again', 'waiting', 'resumed', 'discarded', 'second', 'done')}
    c.rep.check(s, 'the bar is where it was, and up, at the screen and at the workout alike', len({str(v) for v in bars.values()}) == 1 and bars['screen'][1] is False, bars)
    c.rep.check(s, 'ended with its document, the workout waits: the SCREEN with Resume and Discard, and Resume opens the WORKOUT again',
                is_screen(f['waiting'], place='workout') and f['waiting'].get('waiting') is True and {'resume', 'discard'} <= set(ctl['waiting']) and is_workout(f['resumed']),
                {'waiting': f['waiting'], 'controls': ctl['waiting'], 'resumed': f['resumed']})
    asked = overlay(ev.state('asked')).get('confirm')
    c.rep.check(s, 'Discard asks first, in the shell\'s own question; its yes leaves the SCREEN with Start again and nothing waiting',
                bool(asked) and (ev.first('confirm') or {}).get('tapped') is True and is_screen(f['discarded'], place='workout') and f['discarded'].get('waiting') is False
                and 'start' in ctl['discarded'], {'question': bool(asked), 'confirm': ev.first('confirm'), 'discarded': f['discarded'], 'controls': ctl['discarded']})
    c.rep.check(s, 'begun again and finished: COMPLETE is a visit over the native list, and once it is closed the SCREEN is back with no Start for a day that is done',
                is_visit(f['second overview']) and is_workout(f['second']) and (prg.result(ev, 'set 2').get('sets') or 0) > 0 and is_visit(f['complete'])
                and is_screen(f['done'], place='workout') and 'start' not in ctl['done'],
                {n: f[n] for n in ('second overview', 'second', 'complete', 'done')} | {'sets': prg.result(ev, 'set 2'), 'controls': ctl['done']})
    for label, what in (('in', 'in by the overview'), ('resume', 'in by Resume'), ('out', 'out by Save and finish')):
        root, frames = frames_of(ev, label)
        bad = stray(root, frames)
        c.rep.check(s, 'on the way %s, frame by frame: the page is on its plain ground only while the runner stands on it (never the page\'s own Log, never a bare ground)' % what,
                    bad == [], {'stray': bad, 'root': [{k: e.get(k) for k in ('tab', 'native', 'page', 'ground', 'bar', 'wall')} for e in root[-8:]], 'page': frames[-8:]})
    marks = {n: [l for l in shell.screen_markers(ev.state(n)) if l.startswith('presenting log@')] for n in ('workout', 'found again', 'resumed', 'second')}
    c.rep.check(s, 'no crash mark of the native Log stands while the workout is open, and no question to the page failed', not any(marks.values()) and not prg.failures(ev),
                {'marks': marks, 'failed': prg.failures(ev)})


# ── the page's process killed ────────────────────────────────────────────────────────────────────────────────────────

def scen_kill(c):
    s = S_KILL
    watch = step('watchTabs', ms=20000)
    ev = shell.shell_probe(c.sim, 'log-wckill', [
        [wait(1500), *seed('lift'), *press('thisweek', ['thisweek']), *look('page'), mark('page'), watch, step('killWebContent')],
        [state('start'), wait(2500), *look('after'), mark('after-kill'), step('log.back'), step('log.wait', path=[], ms=8000), wait(300), *press('place:run', ms=500), step('log.press', id='form:run'),
         step('log.wait', form=True, ms=8000), wait(500), *look('form'), mark('form'), watch, step('killWebContent')],
        [state('start 2'), wait(2500), *look('after 2'), mark('after-kill-2'), js('away', TAB_JS, tab='progress'), wait(1200), step('tapTab', tab='log'), step('log.wait', ms=8000),
         *press('place:workout', ms=500), *begin('workout'), mark('workout'), watch, step('killWebContent')],
        [state('start 3'), wait(2500), step('log.wait', ms=8000), *look('after 3'), mark('after-kill-3'), *press('resume', ms=2200), *look('resumed')]], args=shell.web_workout(c), timeout=240)
    seeded(c, s, ev, 'lift')
    f = {n: seen(ev, n) for n in ('page', 'after', 'form', 'after 2', 'workout', 'after 3', 'resumed')}
    boots = [shell.fp(ev.state(n)).get('boot') for n in ('page', 'after', 'after 2', 'after 3')]
    c.rep.check(s, 'each kill started a new document (four boots)', all(boots) and len(set(boots)) == 4, boots)
    c.rep.check(s, 'killed with a page of the Log open: the page stays on the glass, at the new document\'s start and once it is up',
                is_screen(f['page'], ['thisweek']) and face(ev.state('start'))['path'] == ['thisweek'] and is_screen(f['after'], ['thisweek']),
                {'page': f['page'], 'start': face(ev.state('start')), 'after': f['after'], 'steps': steps_of(ev)})
    c.rep.check(s, 'killed with a form standing: the native Log stays in front on its place, and the next taps work (another tab and back, the workout\'s place, Start)',
                is_screen(f['form'], place='run', form='run') and face(ev.state('start 2'))['mode'] == 'native' and is_screen(dict(f['after 2'], form=None), place='run')
                and is_workout(f['workout']), {n: f[n] for n in ('form', 'after 2', 'workout')} | {'start 2': face(ev.state('start 2')), 'steps': steps_of(ev)})
    c.rep.fact(s, 'the form after its page\'s end: %s' % ('still standing' if f['after 2']['form'] else 'gone with it'))
    bare = {n: prg.bared(prg.around(ev, i, u), False, 'log') for i, (n, u) in enumerate((('with a page open', 'after'), ('with a form standing', 'after 2')))}
    c.rep.check(s, 'at every frame from those two kills until the next document has taken over: the native screen, never the page\'s own Log nor the plain ground',
                all(x == [] for x in bare.values()), {'bared': bare, 'frames': [len(prg.around(ev, 0, 'after')), len(prg.around(ev, 1, 'after 2'))]})
    faults = wait_faults(waits_of(ev), KILL_WAITS)
    c.rep.check(s, 'every wait of the launch found what it waited for (the fourth is the only word that the form\'s sheet stood before its kill; the state\'s `form` is the store\'s), '
                'and every press found its control', not faults and not unpressed(ev), {'waits (which, its answer, what was meant)': faults, 'presses': unpressed(ev), 'steps': steps_of(ev)})
    c.rep.check(s, 'killed with the workout open: the next document has the SCREEN with the workout waiting, and Resume opens it again',
                is_screen(f['after 3'], place='workout') and f['after 3'].get('waiting') is True and 'resume' in controls(ev.state('after 3')) and is_workout(f['resumed']),
                {'after 3': f['after 3'], 'controls': controls(ev.state('after 3')), 'resumed': f['resumed']})
    c.rep.fact(s, 'the glass between the workout\'s kill and the next document (the root, frame by frame): %s' % [
        {k: e.get(k) for k in ('native', 'page', 'ground', 'bar')} for e in prg.around(ev, 2, 'after 3')][:8])
    book = (shell.shellst(ev.state('resumed')).get('book') or {}).get('screens')
    c.rep.check(s, 'nothing counted as a failure of the new documents', not prg.failures(ev) and not book, {'failed': prg.failures(ev), 'book': book})


# ── the policy file ──────────────────────────────────────────────────────────────────────────────────────────────────

def scen_policy(c):
    s = S_POLICY
    web = {'workout': 'off'} if c.workout else {}
    base, args = prg.policy_file(c, **web)
    off = prg.hook(shell.policy_json(c, log='off', **web))
    ev = shell.shell_probe(c.sim, 'log-policy', [
        [wait(1500), *seed('lift'), *press('thisweek', ['thisweek']), state('page'), off, wait(2200), *look('off'), mark('policy-off'),
         step('tapTab', tab='progress'), step('progress.wait', ms=8000), wait(400), state('progress'), step('tapTab', tab='settings'), step('settings.wait', ms=8000), wait(400), state('settings'),
         *shell.about('log', 'about'), mark('about'), js('close', prg.CLOSE_JS), wait(900), step('tapTab', tab='coach'), wait(1200), state('coach'), step('tapTab', tab='log'), wait(900),
         prg.hook(base), wait(1200), *look('on again'), step('reload')],
        [wait(1500), step('log.wait', ms=8000), *look('next document'), *press('place:run', ms=500), step('log.press', id='form:run'), step('log.wait', form=True, ms=8000), wait(500), *look('form'),
         off, wait(2200), *look('off form'), mark('policy-off-form'), step('tapTab', tab='progress'), step('progress.wait', ms=8000), wait(400), step('tapTab', tab='log'), wait(900),
         prg.hook(base), wait(900), step('reload')],
        [wait(1500), step('log.wait', ms=8000), *press('place:workout', ms=500), *begin('workout'), off, wait(2200), *look('off workout'), mark('policy-off-workout'),
         js('leave', "discardDeckRunner(); return true;"), wait(1500), *look('left'), prg.hook(base), wait(900)]], args=args, timeout=240)
    seeded(c, s, ev, 'lift')
    f = {n: seen(ev, n) for n in ('off', 'on again', 'next document', 'form', 'off form', 'workout', 'off workout', 'left')}
    page = face(ev.state('page'))
    gone, so = shell.fp(ev.state('off')).get('off') or {}, shell.intents(ev, 'screens.off')
    c.rep.check(s, 'screens.log "off" with a page of it open: the page\'s own Log at once (screens.off answered, "withdrawn"), the bar shown',
                is_screen(page, ['thisweek']) and is_web(f['off']) and gone.get('log') == 'withdrawn' and bool(so) and all(r.get('outcome') == 'done' for r in so),
                {'page': page, 'off': f['off'], 'why': gone, 'screens.off': [r.get('outcome') for r in so]})
    pr, st, co = ev.state('progress'), ev.state('settings'), ev.state('coach')
    c.rep.check(s, 'only the Log goes: Progress and Settings open as the iPhone\'s own, the Coach tab stays native, nothing else is off', sorted(gone) == ['log']
                and prg.is_screen(prg.face(pr), tab='progress') and prg.is_screen(prg.face(st, 'settings'), tab='settings') and shell.rcoach(co).get('mode') == 'native'
                and shell.root(co).get('selected') == 'coach', {'off': gone, 'progress': prg.face(pr), 'settings': prg.face(st, 'settings'), 'coach': shell.rcoach(co)})
    a = about_log(ev, 'about')
    c.rep.check(s, 'About > Native Log says "%s", with nothing to reset' % shell.POLICY_LINE, a['sub'] == shell.POLICY_LINE and a['retry'] is False and a['status'].get('off') == 'policy', a)
    c.rep.check(s, '"on" again changes nothing in this document; the next one has the native screen again', is_web(f['on again']) and is_screen(f['next document'])
                and prg.offered(ev.state('next document')) == [c.left(*web)] * 3, {'on again': f['on again'], 'next': f['next document'], 'pieces': prg.offered(ev.state('next document'))})
    # the state's `form` is the store's word: that no sheet is left on the glass is the two taps on the bar, which a
    # sheet over it would stop (as in log-forms' first check)
    free = taps_after(ev, 'off form')
    c.rep.check(s, '"off" with a form standing: its sheet goes (a finger on the bar lands again: Progress, then the Log), the page\'s own Log stands there',
                is_screen(f['form'], place='run', form='run') and is_web(f['off form']) and free == [('progress', True), ('log', True)], {'form': f['form'], 'off': f['off form'], 'taps': free})
    c.rep.check(s, '"off" with the workout open: the workout stays open as it was, and once it is left the page\'s own Log stands there',
                is_workout(f['workout']) and is_workout(f['off workout']) and is_web(f['left']), {n: f[n] for n in ('workout', 'off workout', 'left')})
    c.rep.check(s, 'every press found its control and no question to the page failed', not unfound(ev) and not prg.failures(ev), {'steps': unfound(ev), 'failed': prg.failures(ev)})


# ── this iPhone's switch ─────────────────────────────────────────────────────────────────────────────────────────────

def scen_switch(c):
    s = S_SWITCH
    ev = shell.shell_probe(c.sim, 'log-switch', [[
        wait(1500), *seed('rest'), *look('screen'), js('off', SWITCH_JS, on=False), wait(1800), *look('off'), mark('off'), *shell.about('log', 'about'), mark('about'),
        js('close', prg.CLOSE_JS), wait(900), step('tapTab', tab='log'), wait(900), *look('still off'), js('on', SWITCH_JS, on=True), wait(1800), step('log.wait', ms=8000), *look('on'), mark('on')]],
        timeout=150)
    seeded(c, s, ev)
    f = {n: seen(ev, n) for n in ('screen', 'off', 'still off', 'on')}
    c.rep.check(s, 'switched off on this iPhone: the page\'s own Log at once, the key written, the other native tabs untouched',
                is_screen(f['screen']) and is_web(f['off']) and prg.result(ev, 'off').get('key') == '1' and others_native(ev.state('off')),
                {'screen': f['screen'], 'off': f['off'], 'key': prg.result(ev, 'off'), 'others': others(ev.state('off'))})
    a = about_log(ev, 'about')
    c.rep.check(s, 'About > Native Log says it is off on this iPhone, with nothing to try again', 'this iPhone' in str(a['sub']) and a['retry'] is False, a)
    c.rep.check(s, 'switched on again: the native Log at once, in this document, the key gone; the other tabs still native', is_web(f['still off']) and is_screen(f['on'])
                and prg.result(ev, 'on').get('key') is None and others_native(ev.state('on')) and not prg.failures(ev),
                {'still off': f['still off'], 'on': f['on'], 'key': prg.result(ev, 'on'), 'others': others(ev.state('on')), 'failed': prg.failures(ev)})


# ── the forms ────────────────────────────────────────────────────────────────────────────────────────────────────────

def form_checks(d):
    """The judging of log-forms' saves, on the readings (`before`, then `<key>` and `<key> undone` of each form) and each
    save's answer: [(what, ok, detail)]."""
    out = []
    for key, store, _ in FORMS:
        did, back = prg.differ(d['before'], d[key]), prg.differ(d['before'], d[key + ' undone'])
        out.append(('%s: saved by the intent log.save with fields typed in this tool (the page\'s half; the sheet\'s own Save is pressed by no tool): %s written and no other log, the answer ok, '
                    'and Undo puts it back to the byte with every log, the programme and the goals as before'
                    % (key, store), bool(d['before']) and bool(d[key]) and [k for k in did if k in LOGS] == [store] and d['answers'].get(key) == 'done' and bool(d[key + ' undone'])
                    and not [k for k in back if k in LOGS], {'changed': did, 'answer': d['answers'].get(key), 'after Undo': back, 'compared': len(d['before'] or {})}))
    return out


def slide_checks(d):
    """The judging of log-forms' slides, on what the probe said at each moment: [(what, ok, detail)]."""
    return [
        ('a form closed while its sheet still came up: the probe saw the sheet moving, then no form and no sheet, and the next tap on the bar landed',
         d['up'] in MOVING and d['cut'] is None and d['cutRest'] is True and d['tapped'] is True, {k: d[k] for k in ('up', 'cut', 'cutRest', 'tapped')}),
        ('a second form asked for while the first one\'s sheet still went: its sheet stands (the probe\'s wait for a form whose sheet is up answered within 8 s), alone, and the '
         'first was put away', d['first'] == 'weight' and d['going'] in MOVING + (NO_FORM,) and d['second'] == 'measures' and d['stood'] is True and d['putAway'] is True,
         {k: d[k] for k in ('first', 'going', 'second', 'stood', 'putAway')}),
        # the first finger comes up to 50 ms (the probe's poll) after the sheet is up, so the second is 0.15 to 0.2 s into
        # the rest and the third 0.55 to 0.6 s after its start: a rest of 0.15 s or less, or of 0.6 s or more, fails
        ('the sheet\'s rest: a finger where the bar is lands on RestView as the sheet has come up and still %d ms later, and on the form itself %d ms after the first (the rest lasts '
         'longer than 0.15 s and less than 0.6 s: it is 0.35 s); nothing was tapped' % (REST_STILL, REST_OVER),
         len(d['taps']) == 3 and 'RestView' in d['taps'][0] and 'RestView' in d['taps'][1] and 'LogFormHolder' in d['taps'][2] and d['still'] == 'log',
         {k: d[k] for k in ('taps', 'still')}),
    ]


def scen_forms(c):
    s = S_FORMS
    tap = step('tapTab', tab='progress')
    ev = shell.shell_probe(c.sim, 'log-forms', [[
        wait(1500), *seed('rest'), *press('place:run', ms=500), step('log.press', id='form:run'), wait(120), step('log.wait', form=True, ms=1), js('cut', TAB_JS, tab='progress'),
        wait(1500), state('cut short'), mark('cut-short'), step('tapTab', tab='log'), step('log.wait', ms=8000), *look('back'), step('log.cancel'),
        *press('place:body', ms=500), state('body'), step('log.press', id='form:weight'), step('log.wait', form=True, ms=8000), tap, wait(REST_STILL), tap,
        wait(REST_OVER - REST_STILL), tap, *look('first'), mark('first'),
        js('away', TAB_JS, tab='progress'), js('again', TAB_JS, tab='log'), step('log.press', id='form:measures'), step('log.wait', form=True, ms=1),
        step('log.wait', form=True, ms=8000), wait(500), *look('second'), mark('second'), js('leave', TAB_JS, tab='progress'), wait(1500), state('left'),
        step('tapTab', tab='log'), step('log.wait', ms=8000), *look('end')]], timeout=150)
    seeded(c, s, ev)
    f = {n: seen(ev, n) for n in ('back', 'first', 'second', 'end')}
    waits = waits_of(ev)   # the launch's seven, in order (FORM_WAITS)
    said = {'up': waits[1], 'going': waits[4], 'stood': waits[5] == 'ok'} if len(waits) == len(FORM_WAITS) else {}
    lines = notes(ev.state('second'))
    taps = [str(x.get('error')) for x in ev.all('tapTab') if x.get('tab') == 'progress']
    back = [x for x in ev.all('tapTab') if x.get('tab') == 'log']
    d = {'up': said.get('up'), 'cut': ((ev.state('cut short') or {}).get('log') or {}).get('form'), 'cutRest': is_screen(f['back'], place='run'), 'tapped': bool(back) and back[0].get('activated') is True,
         'first': f['first']['form'], 'going': said.get('going'), 'second': f['second']['form'] if is_screen(f['second'], place='body', form='measures') else None, 'stood': said.get('stood'),
         'putAway': any(l.startswith('form weight put away') for l in lines), 'taps': taps, 'still': f['first']['tab']}
    for what, ok, detail in slide_checks(d):
        c.rep.check(s, what, ok, detail | {'steps': steps_of(ev), 'notes': lines[-10:]})
    faults = wait_faults(waits, FORM_WAITS)
    c.rep.check(s, 'every wait of the launch answered as it was meant to (the two of 1 ms ran out on a sheet that moved, the others found the Log at rest or a form\'s sheet standing), '
                'and every press found its control', not faults and not unpressed(ev), {'waits (which, its answer, what was meant)': faults, 'presses': unpressed(ev), 'steps': steps_of(ev)})
    left = ev.state('left')
    c.rep.check(s, 'the page selects another tab under a standing form: its sheet goes, Progress is in front, and the Log is found again on the form\'s place with no form',
                prg.is_screen(prg.face(left), tab='progress') and ((left or {}).get('log') or {}).get('form') is None and is_screen(f['end'], place='body'),
                {'progress': prg.face(left), 'end': f['end']})
    has = not [x for x in ev.all('unknownStep') if x.get('op') in FORM_STEPS]
    c.rep.fact(s, 'the probe of this binary %s' % ('has the forms\' own steps' if has else 'does not know the forms\' own steps (%s: unknownStep), so no drill types into a form, presses its Save or '
                                                   'Cancel or drags its sheet; the saves below are the intent log.save with fields typed in this tool (the page\'s half of a save)' % ', '.join(FORM_STEPS)))
    saves = []
    for key, _, fields in FORMS:
        saves += [intent('save ' + key, 'log.save', key=key, fields=dict(fields, date=today()), nonce='probe-' + key), wait(1500), prg.data(key), state(key), step('undo'), wait(1500),
                  prg.data(key + ' undone')]
    ev = shell.shell_probe(c.sim, 'log-forms-save', [[wait(1500), step('log.wait', ms=8000), prg.data('before'), *saves, *look('end')]], timeout=150)
    d = {x.get('label'): x['result'].get('data') for x in ev.all('js') if isinstance(x.get('result'), dict) and 'data' in x['result']}
    d = {k: d.get(k) for k in ['before'] + [x for key, _, _ in FORMS for x in (key, key + ' undone')]}
    d['answers'] = {key: (ev.first('intent-step', label='save ' + key) or {}).get('outcome') for key, _, _ in FORMS}
    for what, ok, detail in form_checks(d):
        c.rep.check(s, what, ok, detail)
    kept = {key: [k for k in prg.differ(d['before'], d[key + ' undone']) if k not in LOGS] for key, _, _ in FORMS}
    c.rep.fact(s, 'the keys the app keeps for itself that an Undo left other than before (not judged: known and open): %s' % kept)
    undos = [x.get('tapped') for x in ev.all('undo')]
    c.rep.check(s, 'each save said so in the shell\'s toast with its Undo, and the native Log is in front at the end', undos == [True] * len(FORMS) and is_screen(seen(ev, 'end')),
                {'undo tapped': undos, 'toasts': [overlay(ev.state(key)).get('toast') is not None for key, _, _ in FORMS], 'end': seen(ev, 'end')})


# ── pressed twice ────────────────────────────────────────────────────────────────────────────────────────────────────

SHELL_RULES = {'changed': 'the shell\'s press rule (what was under the finger had just changed)', 'out': 'the shell (the first press\'s act was still out)'}


def shell_lines(e):
    """How often each of the shell's two lines for a press it did not pass on stands in a state's notes."""
    lines = notes(e)
    return len([l for l in lines if l == HELD]), len([l for l in lines if l.endswith(OUT)])


def rose(a, b):
    """Which of the shell's lines was written between two readings of shell_lines: 'changed', 'out' or None."""
    return 'changed' if b[0] > a[0] else 'out' if b[1] > a[1] else None


def stepped(seq, i, j, by):
    """Whether reading j of `seq` is reading i plus `by`. A reading that did not answer (None, or no reading there at all)
    is False, never an error: the check it belongs to fails and the scenario's other checks are still judged."""
    try:
        a, b = seq[i], seq[j]
    except (IndexError, TypeError, KeyError):
        return False
    return all(isinstance(x, (int, float)) and not isinstance(x, bool) for x in (a, b)) and b == a + by


def twice_checks(d):
    """The judging of log-twice, on what its launches gave (`d`): [(what, ok, detail)]. A second press is held by the
    page (its act answered busy) or by the shell before the page hears of it (no second act, and the store's line for it:
    `quickHeld` and `slowHeld` say which, 'changed' or 'out'). One act with no line of the shell's is held by nobody known.
    The counts (`n`, `runs`) are compared through `stepped`: one that was not read fails its check and breaks nothing."""
    n, runs = (d[k] if isinstance(d[k], list) else [] for k in ('n', 'runs'))
    def held(acts, line):
        if acts == ['done', 'refused busy'] and not line:
            return 'the page (refused busy)'
        return SHELL_RULES.get(line) if acts == ['done'] else None
    return [
        ('Start pressed twice: one overview over the Log, one act taken, no workout begun', d['startSheets'] == 1 and d['start'].count('done') == 1 and len(d['start']) <= 2
         and d['runner'] is False, {k: d[k] for k in ('startSheets', 'start', 'runner')}),
        ('a day pressed twice: the glass on that day, told once', d['day'] not in (None, 'today') and d['dayAts'] == 1, {k: d[k] for k in ('day', 'dayAts')}),
        ('a weigh-in\'s Delete pressed twice in one task: one row gone, the second press held', held(d['quick'], d['quickHeld']) is not None and stepped(n, 0, 1, -1),
         {'acts': d['quick'], 'held by': held(d['quick'], d['quickHeld']), 'weigh-ins': n[:2]}),
        ('the row that moved up pressed 0.6 s after a Delete: held, nothing more gone', held(d['slow'], d['slowHeld']) is not None and stepped(n, 2, 3, -1),
         {'acts': d['slow'], 'held by': held(d['slow'], d['slowHeld']), 'weigh-ins': n[2:4]}),
        ('two Deletes 1.3 s apart both go', d['apart'] == ['done', 'done'] and stepped(n, 4, 5, -2), {'acts': d['apart'], 'weigh-ins': n[4:6]}),
        ('Undo pressed twice puts one row back', d['undos'][:1] == [True] and stepped(n, 6, 7, 1), {'undo tapped': d['undos'], 'weigh-ins': n[6:8]}),
        ('the intent log.save sent twice with one nonce and fields typed in this tool (the page\'s half; no tool presses a sheet\'s Save twice) files one log, both answered ok', d['saves'] == ['done', 'done'] and stepped(runs, 0, 1, 1), {'answers': d['saves'], 'runs': d['runs']}),
    ]


def scen_twice(c):
    s = S_TWICE
    load, other = shell.load1(), 'strip:#%d' % other_day(datetime.date.today().weekday())
    ev = shell.shell_probe(c.sim, 'log-twice-start', [[wait(1500), *seed('lift'), state('before'), step('log.press', id='start'), step('log.press', id='start'), wait(1800), *look('start'),
                                                       mark('one-overview'), js('close', prg.CLOSE_JS), wait(1200), step('log.wait', ms=8000), state('closed'), step('log.press', id=other),
                                                       step('log.press', id=other), wait(900), *look('day')]], args=shell.web_workout(c), timeout=120)
    seeded(c, s, ev, 'lift')
    st, day = seen(ev, 'start'), seen(ev, 'day')
    t0 = t_of(ev, 'closed')
    d = {'startSheets': st['sheets'], 'start': outcomes(ev, upto=t_of(ev, 'start')), 'runner': st.get('runner'), 'day': day['day'],
         'dayAts': len([r for r in shell.intents(ev, 'log.at') if r.get('asked', 0) > t0])}
    delete, bw = step('log.press', id='delete:weight:#1'), lambda n: js('bw %d' % n, BW_JS)
    save = intent('save', 'log.save', key='run', fields={'km': '3', 'time': '18:00', 'type': 'easy', 'date': today()}, nonce='probe-twice')
    ev2 = shell.shell_probe(c.sim, 'log-twice-delete', [[
        wait(1500), *seed('rest'), *press('place:body', ms=500), *press('weighins', ['weighins']), state('list'), bw(0), delete, delete, wait(2200), bw(1), state('quick'), step('undo'), wait(2200),
        bw(2), delete, wait(600), delete, wait(2200), bw(3), state('slow'), step('undo'), wait(2200),
        bw(4), delete, wait(1300), delete, wait(2200), bw(5), state('apart'), mark('two-gone'),
        bw(6), step('undo'), step('undo'), wait(1800), bw(7), state('undone'), save, dict(save, label='save again'), wait(1500), bw(8)]], timeout=150)
    n = [prg.result(ev2, 'bw %d' % i).get('n') for i in range(9)]
    t = [t_of(ev2, x) for x in ('list', 'quick', 'slow', 'apart')]
    held = [shell_lines(ev2.state(x)) for x in ('list', 'quick', 'slow')]
    d.update({'n': n, 'quick': outcomes(ev2, after=t[0], upto=t[1]), 'slow': outcomes(ev2, after=t[1], upto=t[2]), 'apart': outcomes(ev2, after=t[2], upto=t[3]),
              'quickHeld': rose(held[0], held[1]), 'slowHeld': rose(held[1], held[2]), 'undos': [x.get('tapped') for x in ev2.all('undo')][-2:],
              'saves': [(ev2.first('intent-step', label=x) or {}).get('outcome') for x in ('save', 'save again')],
              'runs': [prg.result(ev2, 'bw 7').get('runs'), prg.result(ev2, 'bw 8').get('runs')]})
    for what, ok, detail in twice_checks(d):
        c.rep.check(s, what, ok, detail | {'steps': steps_of(ev) if what.startswith(('Start', 'a day')) else steps_of(ev2)[:14]})
    c.rep.fact(s, '1-minute load %.0f at its start, %.0f at its end (over 20 the page\'s own rule is not what is measured); a second press in one task: acts %s, held by %s; 0.6 s later: acts %s, held by '
               '%s' % (load, shell.load1(), d['quick'], SHELL_RULES.get(d['quickHeld'], 'no line of the shell\'s'), d['slow'], SHELL_RULES.get(d['slowHeld'], 'no line of the shell\'s')))
    c.rep.check(s, 'every press found its control, and no question to the page failed', not unfound(ev) and not unfound(ev2) and not prg.failures(ev) and not prg.failures(ev2),
                {'steps': unfound(ev) + unfound(ev2), 'failed': prg.failures(ev) + prg.failures(ev2), 'controls': controls(ev2.state('list'))})


# ── off after a crash, or after three questions with no answer ───────────────────────────────────────────────────────

def off_launch(c, s, ev, label, line, off):
    """A launch with the Log off for this page build: the page's own under the native bar, every other piece there, and
    About saying why with Try native Log again."""
    e = ev.state(label)
    f, rest = seen(ev, label), c.left('log', 'workout')   # the workout stands over the native Log, and goes with it
    c.rep.check(s, 'only the Log is off: %s offered and negotiated, the other tabs native, the page\'s own Log under the native bar' % ', '.join(rest),
                is_web(f) and prg.offered(e) == [rest] * 3 and others_native(e), {'face': f, 'pieces': prg.offered(e), 'others': others(e)})
    a = about_log(ev, 'about')
    c.rep.check(s, 'About > Native Log says "%s" and offers Try native Log again' % line, a['sub'] == line and a['retry'] is True and a['status'].get('off') == off, a)


def try_again(c, s, name, line, verdicts=False):
    """About's Try native Log again, then the launch after it."""
    ev = shell.shell_probe(c.sim, name + '-retry', [[wait(1500), *shell.about('log', 'before'), js('retry', RETRY_JS), wait(1500), js('after', shell.ABOUT_READ_JS), js('close', prg.CLOSE_JS), wait(900),
                                                    step('tapTab', tab='log'), wait(1200), *look('retried'), mark('retried')]], verdicts=verdicts)
    resets = [x.get('screen') for x in shell.page_events(ev, 'reset')]
    b, a = about_log(ev, 'before'), about_log(ev, 'after')
    c.rep.check(s, 'Try native Log again asks the shell to reset log alone; the row says it is back from the next launch, and this one keeps the page\'s own',
                b['sub'] == line and prg.result(ev, 'retry').get('clicked') is True and resets == ['log'] and a['sub'] == shell.BACK_LINE and is_web(seen(ev, 'retried')),
                {'before': b['sub'], 'after': a['sub'], 'resets': resets, 'face': seen(ev, 'retried')})
    ev = shell.shell_probe(c.sim, name + '-back', [[wait(1500), step('log.wait', ms=8000), *look('back'), mark('back')]], verdicts=verdicts)
    e = ev.state('back')
    c.rep.check(s, 'the next launch has the native screen again', is_screen(seen(ev, 'back')) and prg.offered(e) == [c.pieces] * 3 and not shell.trip_of(e, 'log')
                and not shell.verdicts(e, c, 'log'), {'face': seen(ev, 'back'), 'pieces': prg.offered(e)})


def scen_marker(c):
    s = S_MARKER
    shell.ensure_page(c)
    path, line = shell.plant(c, 'log', s)
    ev = shell.shell_probe(c.sim, 'log-marker', [[wait(1500), *look('marker'), mark('web-log'), *shell.about('log', 'about'), mark('about')]], verdicts=True)
    e, launch = ev.state('marker'), ev.first('launch') or {}
    vs = shell.verdicts(e, c, 'log')
    c.rep.check(s, 'the marker is found once, gives one verdict for this shell and page build, and is removed', launch.get('markersFound') == [line] and len(vs) == 1
                and not os.path.exists(path), {'found': launch.get('markersFound'), 'verdicts': vs, 'file there': os.path.exists(path)})
    off_launch(c, s, ev, 'marker', shell.CRASH_LINE, 'crash')
    # the native Settings' marker is the runner's own leftover (About's sheet was a visit over it): gone before a launch that reads verdicts
    shell.clear_runner_markers(c, s, os.path.dirname(path))
    ev = shell.shell_probe(c.sim, 'log-marker-2', [[wait(1500), *look('again')]], verdicts=True)
    e, launch = ev.state('again'), ev.first('launch') or {}
    c.rep.check(s, 'it acts once: no marker at the next launch, no second verdict, still the page\'s own Log', launch.get('markersFound') == []
                and len(shell.verdicts(e, c, 'log')) == 1 and is_web(seen(ev, 'again')), {'found': launch.get('markersFound'), 'verdicts': shell.verdicts(e, c, 'log'), 'face': seen(ev, 'again')})
    try_again(c, s, 'log-marker', shell.CRASH_LINE, verdicts=True)


def scen_breaker(c):
    s = S_BREAKER
    calls = [intent('question %d' % i, 'log.act', id='probe.nothing') for i in (1, 2, 3)]   # an act no page knows: refused, whenever it is heard
    ev = shell.shell_probe(c.sim, 'log-breaker', [[wait(1500), step('log.wait', ms=8000), *look('screen'), step('blockPage', ms=9000), wait(150), *calls, wait(7500), *look('tripped'), mark('tripped')]],
                           timeout=140)
    e = ev.state('tripped')
    outs = [(ev.first('intent-step', label='question %d' % i) or {}).get('outcome') for i in (1, 2, 3)]
    book = (shell.shellst(e).get('book') or {}).get('screens') or {}
    tripped = sorted(k for k, v in book.items() if (v or {}).get('trip'))
    off = shell.fp(e).get('off') or {}
    c.rep.check(s, 'three in a row turn off the native Log (failures), for this page build, and nothing but the workout that stands over it', outs == ['failed timeout'] * 3 and tripped == ['log']
                and (book['log'].get('trip') or {}).get('reason') == 'failures' and book['log'].get('pageBuild') == c.page
                and off == {'log': 'failures'} | ({'workout': 'needs'} if c.workout else {}),
                {'outcomes': outs, 'book': book, 'off': off})
    c.rep.check(s, 'the page\'s own Log stands there once the page answers again, under the native bar; the other tabs stay native',
                is_screen(seen(ev, 'screen')) and is_web(seen(ev, 'tripped')) and others_native(e), {'face': seen(ev, 'tripped'), 'others': others(e)})
    ev = shell.shell_probe(c.sim, 'log-breaker-next', [[wait(1500), *look('next'), *shell.about('log', 'about'), mark('about')]])
    off_launch(c, s, ev, 'next', shell.PAUSED_LINE, 'breaker')
    try_again(c, s, 'log-breaker', shell.PAUSED_LINE)


# ── the classic root ─────────────────────────────────────────────────────────────────────────────────────────────────

STEPS = ('log.press', 'log.back', 'log.retap', 'log.scroll', 'log.close')


def scen_classic(c):
    s = S_CLASSIC
    ev = shell.shell_probe(c.sim, 'log-classic', [[wait(1500), *look('log'), mark('log'), step('log.press', id='place:#2'), *[step(n) for n in STEPS[1:]],
                                                   step('log.wait', ms=300), wait(600), *look('after steps'), *shell.about('log', 'about'), state('about'), mark('about')]])
    e = ev.state('log')
    flag = shell.page(e).get('flag') or {}
    c.rep.check(s, 'there is no native Log: the page\'s own draws under the page\'s own bar; the flag names no kinds and no such piece', is_classic(seen(ev, 'log'))
                and shell.page(e).get('tabsDisplay') not in (None, 'none') and 'log' not in flag and prg.offered(e) == [c.pieces] * 3 and 'log' not in c.pieces,
                {'face': seen(ev, 'log'), 'flag': sorted(flag), 'pieces': prg.offered(e)})
    errs = {n: (ev.first(n) or {}).get('error') for n in STEPS + ('log.wait',)}
    c.rep.check(s, 'the screen\'s steps are errors that do nothing', all(str(x).startswith('no tab root') for x in errs.values()) and is_classic(seen(ev, 'after steps'))
                and not [r for r in shell.intents(ev) if str(r.get('name')).startswith('log.')], {'errors': errs, 'face': seen(ev, 'after steps')})
    line = shell.TABS_OS if c.os_major and c.os_major < 26 else shell.NEEDS_BAR
    a = about_log(ev, 'about')
    c.rep.check(s, 'About > Native Log says "%s", its sheet open over the page as ever, with nothing to press for it' % line, a['sub'] == line and a['retry'] is False and bool(a['sheet']), a)


# ── the judging, with no simulator ───────────────────────────────────────────────────────────────────────────────────

def SELF_TEST(case):
    case('log-twice presses a day of the week that is not today, whatever today is', all(1 <= other_day(w) <= 7 and other_day(w) != w + 1 for w in range(7)), [other_day(w) for w in range(7)])
    base = {'root': 'tabs', 'fell': None, 'tab': 'log', 'mode': 'native', 'visit': False, 'screen': True, 'path': [], 'card': None, 'drawn': 4, 'web': False, 'clear': True, 'bar': True,
            'pageTab': 'log', 'sheets': 0, 'marker': True, 'place': 'workout', 'day': 'today', 'form': None, 'under': True, 'hollow': True, 'runner': False, 'layer': False, 'waiting': False}
    formed = dict(base, place='run', day='none', form='run')
    visited = dict(base, visit=True, screen=False, web=True, bar=False, sheets=1, marker=False)
    work = dict(base, mode='web', screen=False, web=True, clear=False, drawn=0, marker=False, under=False, runner=True, layer=True)
    web = dict(work, runner=False, layer=False, hollow=False)
    classic = dict(base, root='classic', tab=None, mode=None, visit=None, screen=None, path=None, drawn=0, web=False, clear=None, bar=False, marker=False, under=False, hollow=False)
    wrong = {'root': 'classic', 'fell': 'switch', 'tab': 'progress', 'visit': None, 'drawn': 0, 'pageTab': 'progress', 'path': ['workout'], 'card': 'day', 'form': 'weight'}

    def other(good, k):
        if k == 'mode':
            return 'native' if good['mode'] == 'web' else 'web'
        if k == 'sheets':
            return 0 if good['sheets'] else 1
        return wrong[k] if k in wrong else not good[k]
    for word, fn, good, flips in (
            ('the SCREEN', is_screen, base, ('root', 'fell', 'tab', 'visit', 'drawn', 'pageTab', 'path', 'card', 'mode', 'screen', 'web', 'bar', 'sheets', 'marker', 'form')),
            ('a FORM', lambda f: is_screen(f, place='run', form='run'), formed, ('root', 'tab', 'visit', 'pageTab', 'mode', 'screen', 'web', 'sheets', 'marker', 'form')),
            ('a VISIT', is_visit, visited, ('root', 'fell', 'tab', 'visit', 'pageTab', 'mode', 'web', 'clear', 'bar', 'sheets', 'marker', 'form')),
            ('the WORKOUT', is_workout, work, ('root', 'fell', 'tab', 'visit', 'pageTab', 'mode', 'screen', 'web', 'clear', 'bar', 'sheets', 'marker', 'form', 'runner', 'layer', 'under')),
            ('WEB', is_web, web, ('root', 'fell', 'tab', 'visit', 'pageTab', 'mode', 'screen', 'web', 'clear', 'bar', 'sheets', 'marker', 'under', 'hollow', 'form', 'runner')),
            ('the classic root\'s Log', is_classic, classic, ('root', 'pageTab', 'screen', 'sheets', 'marker', 'under', 'hollow'))):
        case('log-*: a state that is right reads as %s' % word, fn(good) is True, good)
        let = [k for k in flips if fn(dict(good, **{k: 'tabs' if k == 'root' and good['root'] == 'classic' else other(good, k)}))]
        case('log-*: %s with any one of %d fields wrong does not' % (word, len(flips)), not let, let)
    case('log-*: the SCREEN on another place or another day than the one asked for is not it', not is_screen(base, place='run') and not is_screen(base, day='another')
         and is_screen(base, place='workout', day='today'))
    case('log-*: a state that never came reads as none of them', not any(fn(dict(face(None), under=None, hollow=None, runner=None, layer=None))
                                                                         for fn in (is_screen, is_visit, is_workout, is_web, is_classic)), face(None))

    # made-up launches, as the probe writes them: a state of the tab root with the Log or Progress in front, what only the
    # page knows of it, a wait, a press; and a drill run on them with no simulator
    def made(label, tab='log', place='workout', day='today', form=None, lines=(), mode='native'):
        native, own = {'mode': 'native', 'visit': False}, mode == 'native' or tab != 'log'   # mode 'web': the Log is the page's own
        return {'ev': 'state', 'label': label, 'page': {'tab': tab, 'sheetsOpen': 0},
                'shell': {'root': {'kind': 'tabs', 'fellBack': None, 'selected': tab, 'web': {'hidden': own, 'clear': own}, 'bar': {'hidden': False},
                                   'log': dict(native, mode=mode), 'progress': native},
                          'log': {'onScreen': tab == 'log' and own, 'store': {'events': list(lines)}}, 'progress': {'onScreen': tab == 'progress'},
                          'screens': {'markers': ['presenting %s@20261227-5 shell 67' % tab] if own else []}},
                'log': {'path': [], 'card': None, 'blocks': ['strip', 'ask', 'rows'] if own else [], 'place': place, 'day': day, 'form': form and {'kind': form}},
                'progress': {'path': [], 'card': None, 'blocks': ['month', 'tiles']}}

    def owned(label, **but):
        return {'ev': 'js', 'label': 'own ' + label, 'result': dict({'under': True, 'hollow': True, 'runner': False, 'layer': False, 'waiting': False}, **but)}

    def waited(ok, ms, error=None):
        return dict({'ev': 'log.wait', 'ok': ok, 'ms': ms}, **({'error': error} if error else {}))

    def pressed(what):
        return {'ev': 'log.press', 'id': what, 'kind': 'tap', 'ok': True}

    def played(scen, launches):
        """A drill run on made-up launches: the probe's launch hands them out in order, and the drill ends at the first
        one there is none for. Its checks as [(ok, what)], and the launches it asked for as [(name, phases, the rest)]."""
        left, rows, sent, was = list(launches), [], [], shell.shell_probe

        class Out(Exception):
            pass

        class Rep:
            def check(self, s, what, ok, detail=None):
                rows.append((bool(ok), what))
                return ok

            def fact(self, s, what):
                pass

        def probe(sim, name, phases, **kw):
            sent.append((name, phases, kw))
            if not left:
                raise Out()
            return shell.ns.Events(left.pop(0))
        tmp = tempfile.mkdtemp(prefix='fp-log-played-')   # where a drill's policy files go

        class Sim:
            def terminate(self):
                pass

            def path(self, *parts):
                return os.path.join(tmp, *parts)
        shell.shell_probe = probe
        try:
            scen(type('Made', (), {'sim': Sim(), 'rep': Rep(), 'tabs': True, 'log': True, 'workout': False, 'pieces': ['coach', 'coachHome', 'log', 'progress', 'settings', 'tabs']})())
        except Out:
            pass
        finally:
            shell.shell_probe = was
            shutil.rmtree(tmp, ignore_errors=True)
        return rows, sent

    def ops(phases):
        """A launch's steps as (op, label or tab or id, form), phase after phase."""
        return [(x.get('op'), x.get('label') or x.get('tab') or x.get('id'), x.get('form')) for ph in phases for x in ph]

    rest, host = ['a finger on progress lands outside the bar (on %s)' % x for x in ('RestView', '_UIHostingView<LogFormHolder>')]
    wrote = ['log.at body sent', 'log.read weight sent', 'form weight up, 2 fields, 0 typed', 'log.at body sent', 'form weight put away', 'log.at body sent', 'log.read measures sent',
             'form measures up, 6 fields, 0 typed']

    def forms_launch(first=waited(True, 577), second=waited(True, 1007), press=pressed('form:#1'), taps=(rest, rest, host)):
        return [{'ev': 'js', 'label': 'seed', 'result': {'ok': True, 'week': 3, 'started': True, 'today': 'rest'}}, waited(True, 4), pressed('place:#2'), pressed('form:#1'),
                waited(False, 50, MOVING[1]), made('cut short', tab='progress'), {'ev': 'tapTab', 'tab': 'log', 'activated': True}, waited(True, 0), made('back', place='run', day='none'),
                owned('back'), {'ev': 'unknownStep', 'op': 'log.cancel'}, pressed('place:#3'), made('body', place='body', day='none'), pressed('form:#2'), first,
                *[{'ev': 'tapTab', 'tab': 'progress', 'activated': False, 'error': x} for x in taps], made('first', place='body', day='none', form='weight'), owned('first'), press,
                waited(False, 51, MOVING[1]), second, made('second', place='body', day='none', form='measures', lines=wrote), owned('second'), made('left', tab='progress'),
                {'ev': 'tapTab', 'tab': 'log', 'activated': True}, waited(True, 0), made('end', place='body', day='none'), owned('end')]

    def judge(name, fn, good, faults):
        case('%s: a run that went right passes' % name, all(ok for _, ok, _ in fn(good)), [x for x in fn(good) if not x[1]])
        for k, v, i in faults:   # i: the check it fails, or the checks
            got = [ok for _, ok, _ in fn(dict(good, **{k: v}))]
            case('%s: %s = %r fails its own check alone' % (name, k, v), got == [n not in (i if isinstance(i, tuple) else (i,)) for n in range(len(got))], got)

    # log-cold: a shot's grid, then a start's judging
    paper, log = [245.0] * 228, [245.0] * 100 + [60.0] * 100 + [245.0] * 28
    case('%s: a ground and nothing on it reads bare, the Log as its shot at rest has it reads log, with a few cells off too' % S_COLD,
         kind_of(paper, log) == ('bare', 245.0) and kind_of(log, log)[0] == 'log' and kind_of(log[:5] + [120.0] * 20 + log[25:], log)[0] == 'log')
    case('%s: the same words drawn elsewhere, half a Log, or a Log with no shot to hold it against read other' % S_COLD,
         kind_of(log[30:] + log[:30], log)[0] == 'other' and kind_of(log[:150] + [245.0] * 78, log)[0] == 'other' and kind_of(log, None)[0] == 'other')
    shot = lambda t, k, l, took=300: (t, t + took, k, l)   # a shot stamped before its capture and after it, `took` ms later
    shots = [shot(700, 'bare', 244.6), shot(1100, 'bare', 244.6), shot(1500, 'log', 244.9), shot(1900, 'log', 244.9)]
    cold = {'first': base, 'presents': 1, 'heard': 5000900, 'origin': 5000000, 'late': 0, 'shots': shots, 'ground': 245.0, 'began': 300, 'unread': 0, 'paints': []}
    judge(S_COLD, cold_checks, cold,
          (('first', web, 0), ('first', dict(base, hollow=False), 0), ('first', dict(base, day='another'), 0), ('presents', 0, 1), ('presents', 2, 1), ('heard', 5003100, 1),
           ('heard', None, 1), ('origin', None, 1), ('late', 1, 1), ('paints', [['first-paint', 40], ['first-contentful-paint', 59]], 1), ('shots', shots + [shot(2500, 'bare', 244.6)], 2), ('shots', shots[:2], (2, 3)), ('shots', [shot(700, 'bare', 11.0)] + shots[1:], 2),
           ('shots', [shots[0], shot(1100, 'other', 240.0)] + shots[2:], 2), ('shots', shots + [shot(2500, 'other', 240.0)], 2), ('shots', [shot(700, 'other', 240.0)] + shots[1:], 2),
           ('shots', [shots[0], shot(3400, 'bare', 244.6), shot(3900, 'log', 244.9)], 2), ('began', None, 2), ('shots', [], (2, 3)),
           # a shot is stamped before its capture and after it: the bound is held on the later stamp (2900 and 3600 ms from a document that began at 300)
           ('shots', [shots[0], shot(2900, 'bare', 244.6, 700), shot(3900, 'log', 244.9)], 2),
           ('unread', 2, 2), ('unread', 9, 2), ('unread', None, 2)))
    case('%s: a contentful paint that came after the present, or a first paint with nothing in it, passes' % S_COLD,
         all(ok for _, ok, _ in cold_checks(dict(cold, paints=[['first-paint', 40], ['first-contentful-paint', 900]]))))
    case('%s: a bare shot whose capture ended inside the 3 s passes, and so does a start with one shot that could not be read' % S_COLD,
         all(ok for _, ok, _ in cold_checks(dict(cold, shots=[shots[0], shot(2500, 'bare', 244.6, 700), shot(3900, 'log', 244.9)])))
         and all(ok for _, ok, _ in cold_checks(dict(cold, unread=1))))
    slow = [shot(700 + 500 * i, 'bare', 245.0) for i in range(23)] + [shot(12100, 'log', 245.0), shot(12600, 'log', 245.0)]
    got = [ok for _, ok, _ in cold_checks(dict(cold, shots=slow, began=11600, origin=5011600, heard=5011900))]
    case('%s: a start whose page was not loaded for 11.6 s passes the document\'s own 3 s and fails the wide bound from the launch (the Log\'s first shot ended after %d s), alone'
         % (S_COLD, COLD_WIDE // 1000), got == [True, True, True, False], got)
    case('%s: the same Log shot begun before the 12 s and ended after them fails it too; one that ended inside them passes' % S_COLD,
         [ok for _, ok, _ in cold_checks(dict(cold, shots=slow[:22] + [shot(11700, 'log', 245.0, 400)], began=11200, origin=5011200, heard=5011500))] == [True, True, True, False]
         and all(ok for _, ok, _ in cold_checks(dict(cold, shots=slow[:22] + [shot(11500, 'log', 245.0, 400)], began=11200, origin=5011200, heard=5011500))))
    case('%s: a start whose document began late (WebKit\'s own start) passes while the Log is up within 3 s of it, however long the glass was bare before' % S_COLD,
         all(ok for _, ok, _ in cold_checks({'first': base, 'presents': 1, 'heard': 5004074, 'origin': 5003358, 'late': 0, 'ground': 245.0, 'began': 3358, 'unread': 0,
                                             'shots': [shot(836, 'bare', 245.0), shot(1522, 'bare', 245.0), shot(2891, 'bare', 245.0), shot(3586, 'bare', 245.0), shot(4318, 'log', 245.0)]})))
    # cold_start itself on a made-up launch: three shots (a bare ground, one that cannot be read, the Log), each taking 30 ms
    def cold_played():
        tmp, was, t0, taken = tempfile.mkdtemp(prefix='fp-log-coldtest-'), shell.shell_probe, int(time.time() * 1000) - 1000, []

        def png(name, rows):
            def chunk(t, data):
                return struct.pack('>I', len(data)) + t + data + struct.pack('>I', zlib.crc32(t + data) & 0xffffffff)
            w, h = 160, 320
            raw = b''.join(b'\x00' + bytes((rows(y),) * 3) * w for y in range(h))
            with open(os.path.join(tmp, name), 'wb') as f:
                f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b''))
            return os.path.join(tmp, name)
        bare, drawn = png('bare.png', lambda y: 245), png('drawn.png', lambda y: 60 if 100 <= y < 200 else 245)
        left = [bare, None, drawn]

        class Sim:
            def screenshot(self, p):
                time.sleep(0.03)
                src = left.pop(0) if left else bare
                taken.append(p)
                if src:
                    shutil.copyfile(src, p)
                else:
                    with open(p, 'wb') as f:
                        f.write(b'no picture')

        def probe(sim, name, phases, args=(), during=None, **kw):
            ev = shell.ns.Events([{'ev': 'launch', 'wall': t0}])
            during(ev)
            during(ev)
            ev += [made('first'), owned('first'), {'ev': 'js', 'label': 'cold', 'result': {'origin': t0 + 300, 'room': 'heavyweight', 'paints': [['first-paint', 21]]}},
                   {'ev': 'page', 'method': 'present', 'screen': 'log', 'wall': t0 + 700}]
            during(ev)   # the one shot after the first state
            during(ev)   # and none after it
            return ev
        shell.shell_probe = probe
        try:
            ref = cells(drawn)
            return cold_start(type('Made', (), {'sim': Sim()})(), 'made', tmp, ref) + (len(taken), bool(ref))
        finally:
            shell.shell_probe = was
            shutil.rmtree(tmp, ignore_errors=True)
    d, times, taken, ref = cold_played()
    case('%s: a start\'s shots are read from their files, each stamped before its capture and after it (30 ms apart or more here), the last one taken after the first state'
         % S_COLD, ref and taken == 3 and [k for _, _, k, _ in d['shots']] == ['bare', 'log'] and all(u - t >= 30 for t, u, _, _ in d['shots']) and d['began'] == 300
         and d['presents'] == 1 and d['paints'] == [['first-paint', 21]], (taken, d['shots'], d['began'], d['paints']))
    case('%s: a shot that could not be read is counted, said beside the times, and one of them still passes' % S_COLD,
         d['unread'] == 1 and times.get('shots taken') == 3 and times.get('shots that could not be read') == 1 and all(ok for _, ok, _ in cold_checks(d)),
         (d['unread'], times, [w for w, ok, _ in cold_checks(d) if not ok]))
    dark = [shot(700, 'bare', 244.6), shot(1100, 'bare', 11.2), shot(1500, 'log', 30.0), shot(1900, 'log', 30.0)]
    judge(S_COLD + ' (Lime)', cold_checks, dict(cold, shots=dark, ground=11.0),
          (('shots', [dark[1], dark[0]] + dark[2:], 2), ('shots', [dark[0], dark[1], shot(1300, 'bare', 244.6, 100)] + dark[2:], 2), ('shots', [shot(700, 'bare', 120.0)] + dark[1:], 2),
           ('shots', [dark[0], shot(1100, 'bare', 60.0)] + dark[2:], 2), ('ground', 245.0, 2)))
    case('%s: a start in Lime with no shot of the launch screen, or none of the bare ground, passes too' % S_COLD,
         all(ok for _, ok, _ in cold_checks(dict(cold, shots=dark[1:], ground=11.0))) and all(ok for _, ok, _ in cold_checks(dict(cold, shots=[dark[0]] + dark[2:], ground=11.0))))
    case('%s: a start that is drawn from its first judged shot passes' % S_COLD, all(ok for _, ok, _ in cold_checks(dict(cold, shots=shots[2:]))))

    old = {'kt_runs': '5:a', 'kt_bw': '9:b', 'kt_measurements': '2:c', 'kt_sports': '2:d', 'kt_sessions': '7:e', 'kt_coach_card': '4:x'}

    def but(**kw):
        return dict(old, **kw)
    good = {'before': old, 'run': but(kt_runs='8:f'), 'run undone': but(), 'weight': but(kt_bw='9:g'), 'weight undone': but(), 'measures': but(kt_measurements='4:h'), 'measures undone': but(),
            'activity': but(kt_sports='6:i'), 'activity undone': but(), 'answers': {k: 'done' for k, _, _ in FORMS}}
    judge(S_FORMS, form_checks, good, (('run', old, 0), ('run', but(kt_runs='8:f', kt_bw='9:g'), 0), ('run undone', but(kt_runs='8:f'), 0), ('run undone', None, 0),
                                      ('run undone', but(kt_sessions='3:j'), 0), ('weight', but(kt_runs='8:f'), 1), ('weight undone', but(kt_bw='9:g'), 1), ('measures', None, 2),
                                      ('activity undone', but(kt_sports='6:i'), 3), ('answers', dict(good['answers'], weight='refused invalid'), 1),
                                      ('answers', dict(good['answers'], activity='failed timeout'), 3)))
    case('%s: a key the app keeps for itself may differ after Undo (said as a fact, not judged)' % S_FORMS,
         all(ok for _, ok, _ in form_checks(dict(good, **{'run': but(kt_runs='8:f', kt_coach_card='1:y'), 'run undone': but(kt_coach_card='1:y')}))))
    case('%s: a save\'s check says what it is, the intent log.save with fields typed in this tool (the page\'s half), and none claims the sheet\'s own Save' % S_FORMS,
         all('the intent log.save' in w and 'typed in this tool' in w and 'what its Save sends' not in w for w, _, _ in form_checks(good)), [w[:90] for w, _, _ in form_checks(good)])
    slide = {'up': MOVING[0], 'cut': None, 'cutRest': True, 'tapped': True, 'first': 'weight', 'going': MOVING[1], 'second': 'measures', 'stood': True, 'putAway': True,
             'taps': [rest, rest, host], 'still': 'log'}
    judge(S_FORMS + ' (slides)', slide_checks, slide, (('up', 'ok', 0), ('up', 'no form is up', 0), ('up', None, 0), ('cut', {'kind': 'run'}, 0), ('cutRest', False, 0), ('tapped', False, 0),
                                                      ('first', None, 1), ('going', 'ok', 1), ('going', None, 1), ('second', 'weight', 1), ('second', None, 1), ('putAway', False, 1), ('stood', False, 1), ('stood', None, 1),
                                                      ('taps', slide['taps'][:1], 2), ('taps', slide['taps'][:2], 2), ('taps', slide['taps'][1:], 2), ('taps', [host] * 3, 2),
                                                      ('taps', [rest, host, host], 2), ('taps', [rest] * 3, 2), ('taps', [rest, rest, 'None'], 2), ('taps', [host, rest, host], 2),
                                                      ('taps', slide['taps'] + [host], 2), ('still', 'progress', 2),
                                                      # off the bar, and not on the form: the dim beside a sheet, or an error of the step's own
                                                      ('taps', [rest, rest, 'a finger on progress lands outside the bar (on UIDimmingView)'], 2), ('taps', [rest, rest, 'no such tab'], 2)))
    rows, sent = played(scen_forms, [forms_launch()])
    seq = ops(sent[0][1])
    at = seq.index(('state', 'body', None))
    case('%s: the launch taps the bar three times under the first form: as its sheet has come up, %d ms later and %d ms after the first' % (S_FORMS, REST_STILL, REST_OVER),
         [x[:2] for x in seq[at:at + 9]] == [('state', 'body'), ('log.press', 'form:weight'), ('log.wait', None), ('tapTab', 'progress'), ('wait', None), ('tapTab', 'progress'), ('wait', None),
                                             ('tapTab', 'progress'), ('state', 'first')]
         and [x.get('ms') for x in sent[0][1][0][at + 3:at + 8] if x.get('op') == 'wait'] == [REST_STILL, REST_OVER - REST_STILL], seq[at:at + 9])
    words = 'the sheet\'s rest'
    for what, taps in (('cut to a tenth of a second (the second finger already lands on the form)', (rest, host, host)), ('that never ends', (rest, rest, rest)),
                       ('of none at all', (host, host, host))):
        rows, _ = played(scen_forms, [forms_launch(taps=taps)])
        case('%s: the drill on a launch with a rest %s fails the rest\'s check, alone' % (S_FORMS, what), [w.startswith(words) for ok, w in rows if not ok] == [True], [w for ok, w in rows if not ok])

    # a launch's waits against what each was meant to answer; `went`: log-forms' as three recorded runs gave them (iOS 27.0)
    went = ['ok', MOVING[1], 'ok', 'ok', MOVING[1], 'ok', 'ok']
    case('%s: the waits of a run that went right are as meant, with either word for a sheet on its way and with the first form gone already at the fifth' % S_FORMS,
         wait_faults(went, FORM_WAITS) == [] and wait_faults(['ok', MOVING[0], 'ok', 'ok', NO_FORM, 'ok', 'ok'], FORM_WAITS) == [], wait_faults(went, FORM_WAITS))
    for what, got, at in (('the second form\'s sheet never stood (its 8 s wait ran out)', went[:5] + [MOVING[0]] + went[6:], [6]),
                          ('the first form\'s sheet never stood', went[:3] + [MOVING[0]] + went[4:], [4]),
                          ('a form that stood at once where its sheet should still come up', went[:1] + ['ok'] + went[2:], [2]),
                          ('no form in the store 120 ms after its button', went[:1] + [NO_FORM] + went[2:], [2]),
                          ('a second form that stood at once', went[:4] + ['ok'] + went[5:], [5]),
                          ('the Log not found again at the end', went[:6] + ['Log is not on screen: progress is selected'], [7]),
                          ('a wait with no answer', went[:6] + ['None'], [7]), ('a wait missing', went[:6], [0]), ('one wait too many', went + ['ok'], [0])):
        case('%s: %s is named, alone' % (S_FORMS, what), [n for n, _, _ in wait_faults(got, FORM_WAITS)] == at, wait_faults(got, FORM_WAITS))
    case('%s: the waits are read from the launch in order, ok or the probe\'s reason' % S_FORMS,
         waits_of(shell.ns.Events([waited(True, 4), pressed('form:#1'), waited(False, 50, MOVING[1]), {'ev': 'log.wait', 'ms': 8003}])) == ['ok', MOVING[1], 'None'])

    # log-forms itself on a made-up first launch, the recorded run's (27 Dec, iOS 27.0), then the same with one thing wrong
    words = ('a second form asked for', 'every wait of the launch')
    rows, _ = played(scen_forms, [forms_launch()])
    case('%s: the drill on a launch that went right passes each of its checks, the waits\' among them' % S_FORMS, len(rows) == 6 and all(ok for ok, _ in rows)
         and [w for _, w in rows if w.startswith(words[1])], [w for ok, w in rows if not ok] or len(rows))
    rows, _ = played(scen_forms, [forms_launch(second=waited(False, 8003, MOVING[0]))])
    case('%s: a second form whose sheet never stood, the store saying all along that the form is up, fails "it stands" and the launch\'s waits, and nothing else' % S_FORMS,
         [w.startswith(words) for ok, w in rows if not ok] == [True, True] and len(rows) == 6, [w for ok, w in rows if not ok])
    rows, _ = played(scen_forms, [forms_launch(first=waited(False, 8001, MOVING[0]))])
    case('%s: a first form whose sheet never stood fails the launch\'s waits' % S_FORMS, [w.startswith(words[1]) for ok, w in rows if not ok] == [True], [w for ok, w in rows if not ok])
    rows, _ = played(scen_forms, [forms_launch(press=dict(pressed('form:#1'), ok=False, error='no control form:#1'))])
    case('%s: a press that found no control fails the same check' % S_FORMS, [w.startswith(words[1]) for ok, w in rows if not ok] == [True], [w for ok, w in rows if not ok])

    # log-links' run day: the form's sheet, not the store's word
    seeds = lambda kind: [{'ev': 'js', 'label': 'seed', 'result': {'ok': True, 'week': 3, 'started': True, 'today': kind}}]

    def run_day(*more):
        rows, sent = played(scen_links, [seeds('lift'), [], seeds('run'), [*more, made('link', place='run', day='none', form='run'), owned('link')]])
        return [ok for ok, w in rows if w.startswith('trovo://start on a run day')], [ops(x[1]) for x in sent]
    got, sent = run_day(waited(True, 0))
    at = [sent[3].index(x) if x in sent[3] else -1 for x in (('log.wait', None, True), ('state', 'link', None))]
    case('%s: on a run day the launch waits for the form\'s sheet before it reads the state (no such wait on a lift day, whose overview is a visit), and a launch whose wait answered passes'
         % S_LINKS, got == [True] and 0 <= at[0] < at[1] and not [x for x in sent[1] if x[0] == 'log.wait'], (got, at, sent[1]))
    case('%s: a run day whose form is the store\'s word alone fails: the wait for its sheet ran out, or there was none' % S_LINKS,
         run_day(waited(False, 8002, MOVING[0]))[0] == [False] and run_day()[0] == [False], (run_day(waited(False, 8002, MOVING[0]))[0], run_day()[0]))

    # log-wckill's waits, as two recorded runs gave them (all six answered), and a third whose press found nothing
    case('%s: the waits of a run that went right are as meant; a page that never opened, and a form whose sheet never stood before its kill, are named' % S_KILL,
         wait_faults(['ok'] * 6, KILL_WAITS) == [] and [n for n, _, _ in wait_faults(['ok', 'open: the main screen', 'ok', 'ok', 'ok', 'ok'], KILL_WAITS)] == [2]
         and [n for n, _, _ in wait_faults(['ok', 'ok', 'ok', MOVING[0], 'ok', 'ok'], KILL_WAITS)] == [4])

    def killed(form=waited(True, 719), press=pressed('thisweek')):
        rows, _ = played(scen_kill, [[waited(True, 0), press, waited(True, 653), {'ev': 'log.back', 'ok': True}, waited(True, 567), pressed('place:#2'), pressed('form:#1'), form,
                                      waited(True, 0), pressed('place:#1'), pressed('start'), waited(True, 0), pressed('resume')]])
        return [ok for ok, w in rows if w.startswith('every wait of the launch')]
    case('%s: the drill holds its launch\'s waits and presses: as recorded they pass, a form whose sheet never stood before its kill fails, and so does a press that found no control' % S_KILL,
         killed() == [True] and killed(form=waited(False, 8004, MOVING[0])) == [False] and killed(press=dict(pressed('thisweek'), ok=False, error='no control thisweek')) == [False],
         (killed(), killed(form=waited(False, 8004, MOVING[0]))))

    # log-policy's "off" with a form standing: the bar is free again
    tapped = lambda tab, why=None: dict({'ev': 'tapTab', 'tab': tab, 'activated': why is None}, **({'error': why} if why else {}))
    case('%s: the taps that followed a state are read in order, each activated or with what stopped the finger; those before it are not among them' % S_POLICY,
         taps_after(shell.ns.Events([tapped('coach'), made('off form'), tapped('progress', host), made('later'), tapped('log')]), 'off form') == [('progress', host), ('log', True)]
         and taps_after(shell.ns.Events([tapped('coach')]), 'off form') == [])

    def policy_off(*taps):
        rows, sent = played(scen_policy, [[made('form', place='run', day='none', form='run'), owned('form'), made('off form', place='run', day='none', mode='web'),
                                           owned('off form', under=False, hollow=False), *taps]])
        return [ok for ok, w in rows if w.startswith('"off" with a form standing')], ops(sent[0][1]) if sent else []
    got, sent = policy_off(tapped('progress'), tapped('log'))
    at = sent.index(('state', 'off form', None)) if ('state', 'off form', None) in sent else len(sent)
    case('%s: after "off" with a form standing the launch taps Progress and the Log on the bar, and with both taps landed the check passes' % S_POLICY,
         got == [True] and [x[:2] for x in sent[at:] if x[0] == 'tapTab'] == [('tapTab', 'progress'), ('tapTab', 'log')], (got, sent[at:]))
    case('%s: a sheet left over the bar (the finger lands on it), a tap that never came, or no tap at all fails it' % S_POLICY,
         policy_off(tapped('progress', host), tapped('log', host))[0] == [False] and policy_off(tapped('progress'))[0] == [False] and policy_off()[0] == [False]
         and policy_off(tapped('progress'), tapped('log', 'no funnel run followed'))[0] == [False])

    twice = {'startSheets': 1, 'start': ['done', 'refused busy'], 'runner': False, 'day': 'another', 'dayAts': 1, 'quick': ['done', 'refused busy'], 'quickHeld': None,
             'slow': ['done', 'refused busy'], 'slowHeld': None, 'apart': ['done', 'done'], 'n': [3, 2, 3, 2, 3, 1, 1, 2], 'undos': [True, False], 'saves': ['done', 'done'], 'runs': [2, 3]}
    judge(S_TWICE, twice_checks, twice, (('startSheets', 2, 0), ('startSheets', 0, 0), ('start', ['done', 'done'], 0), ('start', [], 0), ('start', ['done', 'refused busy', 'refused busy'], 0), ('runner', True, 0), ('day', 'today', 1), ('day', None, 1),
                                        ('dayAts', 2, 1), ('dayAts', 0, 1), ('quick', ['done', 'done'], 2), ('quick', ['done'], 2), ('quickHeld', 'changed', 2), ('quickHeld', 'out', 2), ('slowHeld', 'out', 3),
                                        ('n', [3, 1, 3, 2, 3, 1, 1, 2], 2), ('slow', ['done', 'done'], 3), ('slow', ['done'], 3), ('slow', ['refused busy'], 3),
                                        ('n', [3, 2, 3, 1, 3, 1, 1, 2], 3), ('apart', ['done', 'refused busy'], 4), ('n', [3, 2, 3, 2, 3, 2, 1, 2], 4), ('undos', [False, False], 5),
                                        ('n', [3, 2, 3, 2, 3, 1, 1, 3], 5), ('saves', ['done', 'refused busy'], 6), ('runs', [2, 4], 6), ('runs', [2, 2], 6)))
    case('%s: the double save\'s check says what it is, the intent log.save sent twice with fields typed in this tool' % S_TWICE,
         [w for w, _, _ in twice_checks(twice) if 'nonce' in w] and all('the intent log.save' in w and 'typed in this tool' in w for w, _, _ in twice_checks(twice) if 'nonce' in w),
         [w for w, _, _ in twice_checks(twice) if 'nonce' in w])
    def unread(**kw):   # a reading that did not answer is None: its check fails and the others are still judged
        try:
            return [ok for _, ok, _ in twice_checks(dict(twice, **kw))]
        except (TypeError, IndexError) as e:
            return 'the judging broke: %r' % (e,)
    for what, kw, lost in (('the count after the quick Delete', {'n': [3, None, 3, 2, 3, 1, 1, 2]}, {2}), ('the count before it', {'n': [None, 2, 3, 2, 3, 1, 1, 2]}, {2}),
                           ('every count', {'n': [None] * 8}, {2, 3, 4, 5}), ('the counts cut short', {'n': [3, 2, 3]}, {3, 4, 5}), ('no counts at all', {'n': None}, {2, 3, 4, 5}),
                           ('the runs after the saves', {'runs': [2, None]}, {6}), ('the runs before them', {'runs': [None, 3]}, {6}), ('no runs', {'runs': None}, {6})):
        case('%s: %s not read fails its own checks and breaks nothing' % (S_TWICE, what), unread(**kw) == [i not in lost for i in range(7)], unread(**kw))
    case('%s: a second press the shell held by itself passes too, with one act and its line' % S_TWICE,
         all(ok for _, ok, _ in twice_checks(dict(twice, slow=['done'], slowHeld='changed'))) and all(ok for _, ok, _ in twice_checks(dict(twice, quick=['done'], quickHeld='out')))
         and not all(ok for _, ok, _ in twice_checks(dict(twice, quick=['done'], quickHeld='some other line'))))
    line = lambda *l: {'shell': {'log': {'store': {'events': list(l)}}}}
    case('%s: the shell\'s two lines are told apart, and a line of neither kind is none' % S_TWICE,
         rose(shell_lines(line()), shell_lines(line(HELD))) == 'changed' and rose(shell_lines(line(HELD)), shell_lines(line(HELD, 'log.act delete' + OUT))) == 'out'
         and rose(shell_lines(line(HELD)), shell_lines(line(HELD, 'log.at body sent'))) is None)

    # log-workout: the root's frames against the page's
    nat = {'tab': 'log', 'native': True, 'page': False, 'ground': False, 'bar': True, 'wall': 1000}
    run = {'tab': 'log', 'native': False, 'page': True, 'ground': True, 'bar': True, 'wall': 1100}
    lay = [{'tab': 'log', 'under': False, 'layer': True, 'n': n, 'wall': 1040 + 16 * n} for n in (0, 1)]
    flat = {'tab': 'log', 'under': True, 'layer': False, 'n': 1, 'wall': 990}
    case('%s: the page on its ground once the runner stands in its frames is right, in and out' % S_WORK,
         stray([nat, run], [flat, *lay]) == [] and stray([nat, run, dict(nat, wall=1500)], [flat, *lay, dict(flat, wall=1510)]) == [], stray([nat, run], [flat, *lay]))
    for what, root, frames in (('before the runner is drawn', [nat, run], [flat, dict(lay[0], wall=1101)]), ('with no frame of the page at all', [nat, run], []),
                               ('with the runner gone before the Log is back', [nat, run, dict(nat, wall=1500)], [flat, *lay, dict(flat, wall=1400)]),
                               ('on another tab', [nat, dict(run, tab='progress')], [flat, *lay]),
                               ('while the page\'s newest frame, the runner on it, is of another tab', [nat, run], [flat, lay[0], dict(lay[1], tab='progress')]),
                               ('twice, the second time bare', [nat, run, dict(nat, wall=1500), dict(run, wall=1600)], [flat, *lay, dict(flat, wall=1510)])):
        got = stray(root, frames)
        case('%s: the page on its ground %s is found' % (S_WORK, what), bool(got) and len(got) == 1, got)
    case('%s: a page that never came on its ground is no pass' % S_WORK, stray([nat], [flat, *lay]) is None)


SCENARIOS = [
    (S_COLD, scen_cold, 90, False, {'roots': 'tabs'}),
    (S_LINKS, scen_links, 91, False, {'roots': 'tabs'}),
    (S_WORK, scen_workout, 92, False, {'roots': 'tabs'}),
    (S_KILL, scen_kill, 93, False, {'roots': 'tabs'}),
    (S_POLICY, scen_policy, 94, False, {'roots': 'tabs'}),
    (S_SWITCH, scen_switch, 95, False, {'roots': 'tabs'}),
    (S_FORMS, scen_forms, 96, False, {'roots': 'tabs'}),
    (S_TWICE, scen_twice, 97, False, {'roots': 'tabs'}),
    (S_MARKER, scen_marker, 98, False, {'roots': 'tabs'}),
    (S_BREAKER, scen_breaker, 99, False, {'roots': 'tabs'}),
    (S_CLASSIC, scen_classic, 100, False, {'roots': 'classic'}),
]
