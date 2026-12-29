#!/usr/bin/env python3
"""The selected Coach, Settings, Progress or Log tab under the glass bar, read from the app's own pixels (plan 11-shell.md H9 fix-1, What (3);
contract 6.1, delta 16.1 and 16.3).

iOS 26.x draws the glass tab bar's platter and items in the style it reads from what lies under the bar, iOS 27 in its
container's (FPUI TabBarLook). FPKit's test host draws no window (it has no window scene), so TabBarGroundTests checks
what 26.x reads there and this reads what it draws: the real app on an iOS 26+ simulator, every Coach screen the shell
owns, the Coach tab WEB over the page, the native Settings (build 65), the native Progress (build 66), the native Log
(build 67), the native workout's small bar over the tab bar (build 68) and the native programme's page on Settings (build 69),
in each room and each phone appearance. The selected item (its glyph and its title: Coach on the Coach's
screens, Settings on Settings', Progress on Progress', Log on the Log's) must stand at least --min to 1 (default 3: WCAG 1.4.11's contrast for a UI component) against the
capsule it sits on and against the platter.

  tab-glass.py --phone UDID --app App.app [--no-install] [--rooms lime,heavyweight] [--looks light,dark]
               [--only waiting,connect,hub,chat,toast,web,webafter,hubagain,chatagain,settings,settingspage,settingsafter,
                       progress,progresspage,progressafter,log,logday,logplace,logworkout,logafter,
                       worksmall,workother,workafter,programme,programmeday,programmeback]
               [--out DIR] [--min 3]

Nine launches per room and phone appearance (FPUI ShellProbe, Debug builds only: -fpShellProbe, -fpOffline,
-fpIgnoreMarker, -devNav coach, -devTheme; the page's coach calls go to a closed loopback port, -fpApiBase):
  waiting  the Coach tab's WAITING ground (contract 1.4: from the scene's start until the page declares coachHome, at
           most 3 s after its hello's answer), held for a launch of its own: the first launch stages a page that never
           says hello through the app's own TrovoOta.stage (build 29991231-1, never confirmed), the next launch serves it
           and the tab root waits on the WAITING ground (the hello deadline is 15 s; the launch ends long before), and the
           launch after it serves the bundle again (TrovoOta's breaker: a staged page never confirmed is wiped). Its
           frames are shot one after another until three of them, HOLD_S apart at least, show WAITING, or for BURST_S at
           most; a frame is WAITING when nothing but the room's ground is drawn between the status bar and the bar and
           the bar is drawn (a tab that is not selected stands out of the platter: the selected one is what the run
           judges, so it is never asked). The WAITING ground must hold to the last frame, and that frame is read (the
           first WAITING frame is reported: the glass may still be settling in it). A failed hold keeps every frame
  connect  the connect screen (the key taken away inside the page)
  hub      the hub (the probe's key, never a real one, put in inside the page)
  chat     the chat pushed over the hub (coachHome.openChat, the hub's own intent)
  toast    the pushed chat with the page's toast forwarded over it
  web      the Coach tab WEB (the third launch, a policy file turning screens.coachHome off): the page's own Coach
           screen under the bar, the room's page as the owner sees it there
and the fourth, a round trip inside one scene (the owner's own switch, About's Native Coach, flipped off and on again
as the page flips it: toggleNativeChat):
  webafter   the Coach tab turned WEB in a scene that showed the hub: the page's Coach screen under the bar while the
             hidden stack still holds the hub, the stack's ground out of the view tree
  hubagain   the hub again, the switch put back: NATIVE once more, the ground back under the stack
  chatagain  the chat pushed over that hub: its conversation ends above its composer, so the stack's ground alone lies
             under the bar there, and a ground that did not come back after WEB shows here alone (a scratch app that
             never puts it back, iOS 26.5: 1.36:1 in Lime on a light phone and 1.04:1 in Heavyweight on a dark one,
             every other check of the run passing)
The fifth is the native Settings' (build 65; -devNav settings), whose list, not the page, lies under the bar:
  settings       the list from the launch
  settingspage   a page of its own pushed over it (Theme: short, so the ground alone lies under the bar)
  settingsafter  the list again, back from that page and from a visit (one of the page's sheets over the list, the bar
                 down meanwhile; closed)
The sixth is the native Progress' (build 66; -devNav progress), with a programme, a workout and a run put in first:
  progress       the main screen, its cards under the bar
  progresspage   a page pushed over it (Programme week: short, so the ground alone lies under the bar)
  progressafter  the main screen again, back from that page and from a visit (the run's editor, a sheet of the page)
The seventh is the native Log's (build 67; -devNav log), on a week of its own put in first: today the one lift day, every
other day a rest day, so that today's page has the button that floats over the bar and another day's has none; the native
workout is switched off for it by a policy file, so that the workout is the page's own:
  log         the main screen on today, its Start floating over the bar
  logday      another day of the week's strip, a rest day: no float
  logplace    another place (the second of the model's), its own float
  logworkout  the workout open (Start, the overview, Begin workout): the tab is the page's own for as long as it is, the
              page's runner under the bar
  logafter    the native Log again, on today, once that workout is finished and its COMPLETE sheet closed: after the
              day, the place and the workout
The eighth is the native workout's (build 68; -devNav log, the same week): full it takes the tab bar down, small it stands
in a bar of its own over it, so that the glass has something new above it on every tab:
  worksmall   the workout under way and small, over the Log
  workother   the same on Progress
  workafter   the Log again, the small bar gone, after the workout was brought up full once more and discarded
The ninth is the native programme's (build 69; -devNav settings, a plan of its own), a page on Settings' stack:
  programme      the programme on a day with exercises, "Add an exercise" floating over the bar
  programmeday   a day with nothing on it, its strong button over the bar
  programmeback  the list again after Back
Whether the float stands there is the iPhone's word: the probe's `float` is the height the button's own view measured for
itself (null where the page of the iPhone's model has none), and its list of controls, read from that model, names a float
last. The page's own model, asked at each state, says which float that page has, if any (the expectation: the day's page
must be found in it, and the place it answered for must be the one on the glass).
Each shot is read only for the state it claims: the probe's state just before it must show Coach selected (Settings in
the fifth launch, Progress in the sixth, Log in the seventh and eighth, Progress under `workother`: there the Log NATIVE on its main screen with the place, the
day and the float each state names, the page's own with its runner open under `logworkout`, and that workout seen before
`logafter`), the bar shown, the tab's mode (NATIVE or WEB), its root (connect or hub), the chat pushed or not and the toast up. The fourth
launch's shots also need the hub NATIVE before the switch went off, the tab WEB while it was off, and the switch off
and back as the page answers; the fifth's the list NATIVE with no visit, Theme alone open under `settingspage` and no page
open under the other two, and the visit seen to have come and gone before `settingsafter`; the sixth's the same way, its main screen drawn with its
month, Programme week alone open under `progresspage` and the visit gone before `progressafter`; the eighth's the workout
small with its bar over the tab bar on that native tab, and none of it left under `workafter`, the workout seen full with the
tab bar down before.

The reading: the bar's frame from the root's describe() (points; the shot's scale from its width), the platter inside it
by PLATTERS (21 pt in from each side and 62 pt tall from the bar's top: the iPhone 17 Pro's 402 x 83 pt bar, run on iOS
26.4.1, 26.5 and 27.0, and the Pro Max's 440 x 83 pt bar, read in frames of the paired phones on 26.5 and 27.0; a bar of
another size has no numbers here and ends the run, exit 2, before anything is misread), the selected item's quarter of it
(its middle 60% across, 70% down). The capsule is that region's median colour, the item its 97th percentile of contrast
with the capsule, the platter the median of the whole platter; contrast is WCAG's, (L1 + 0.05) / (L2 + 0.05) of sRGB
relative luminance. The other items' numbers and the platter's luminance are reported, never judged: the glass has more
than one look that passes (on iOS 26.x the phone's glass turned to the room's ground over the stack's ground alone, the
room's own over the hub and over the room's page).

The app's data on the phone is replaced (uninstalled, installed) unless --no-install, which runs the app the phone holds
and needs it to be --app's (its executables' hashes). Either way the run changes that data and puts nothing back: the
Coach key is taken away, the owner's Native Coach switch is flipped off and on again (kt_native_off ends unset) and a
page is staged through TrovoOta and thrown out by its breaker, so never point it at a phone whose data is wanted. The
phone's appearance is put back as found. The run holds the paired simulators' lock
(~/Library/Caches/FPKit/sim.lock, tests/tools/simlock.sh) unless its caller already does. Build the app first:
tests/tools/fp-build.sh glass. Frames, a contact sheet (sheet.png) and results.json go to --out (default
screenshots/out/tab-glass/<runtime>).

Exit 0 when every check passes; 1 when any fails, each failure saying what; 2 on bad arguments, a phone below iOS 26, a
bar PLATTERS has no numbers for, an app that is not --app's under --no-install, or no Pillow.

  tab-glass.py --self-test    the reading and the judging of the Log's five states on one recorded launch's readings, then one field wrong at a time, and the workout's three
                              (no simulator)
"""
import argparse
import datetime
import hashlib
import importlib.util
import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location('native_store', os.path.join(HERE, 'native-store.py'))
ns = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(ns)   # its Sim, Events, read_log and Report (nothing runs on import)
Sim, read_log, Report = ns.Sim, ns.read_log, ns.Report

BID = 'app.kt.trainer'
TABS = ('log', 'progress', 'coach', 'settings')     # the bar's order (ShellTabs.ids)
ROOMS = {'lime': ('dark', (0x0b, 0x0b, 0x0c)), 'heavyweight': ('heavyweight', (0xf7, 0xf5, 0xef))}   # -devTheme, bg
LOOKS = ('light', 'dark')
AGAIN = ('webafter', 'hubagain', 'chatagain')        # the fourth launch's states, in its order
SETTINGS = ('settings', 'settingspage', 'settingsafter')   # the fifth launch's (build 65)
PROGRESS = ('progress', 'progresspage', 'progressafter')   # the sixth launch's (build 66)
LOG = ('log', 'logday', 'logplace', 'logworkout', 'logafter')   # the seventh launch's (build 67)
WORK = ('worksmall', 'workother', 'workafter')       # the eighth launch's (build 68)
PROGRAMME = ('programme', 'programmeday', 'programmeback')   # the ninth launch's (build 69)
STATES = ('waiting', 'connect', 'hub', 'chat', 'toast', 'web') + AGAIN + SETTINGS + PROGRESS + LOG + WORK + PROGRAMME
# The bar's size -> the platter's inset from each side and its height, points: the iPhone 17 Pro's bar and the Pro Max's
# (iPhone 17 Pro Max, iPhone 18 Pro Max), each measured from the platter's edges in a frame over Lime's dark ground.
PLATTERS = {(402, 83): (21.0, 62.0), (440, 83): (21.0, 62.0)}
PROBE_KEY = 'sk-ant-probe-not-a-key'                # never a real key; the page's coach calls go to LOOPBACK
LOOPBACK = 'http://127.0.0.1:9'
TOAST = 'Probe saved'
WEB_POLICY = 'fp-tab-glass-web.json'
DECK_POLICY = 'fp-tab-glass-deck.json'              # the native workout off: the Log's launch has the page's own under the bar
BURST_S, HOLD_S = 12.0, 1.5
HOLD_BUILD = '29991231-1'                           # newer than any bundle: TrovoOta serves it once
HOLD_HTML = ('<!doctype html><html><head><meta charset="utf-8"><meta name="build" content="%s"><title>WAITING hold</title>'
             '</head><body style="background:#808080"><!-- tab-glass.py: a page that never says hello, so the Coach tab '
             'stays WAITING. %s --></body></html>' % (HOLD_BUILD, 'x' * 10240))   # TrovoOta.stage takes 10,000 characters up

NOKEY_JS = "var had = localStorage.getItem('kt_apikey') !== null; localStorage.removeItem('kt_apikey'); render(); return { had: had };"
KEY_JS = "localStorage.setItem('kt_apikey', args.key); render(); return true;"
TOAST_JS = "showToast(args.text); return true;"
STAGE_JS = ("var p = window.Capacitor && Capacitor.Plugins && Capacitor.Plugins.TrovoOta;"
            "if (!p) return { error: 'no TrovoOta' };"
            "try { await p.stage({ html: args.html, build: args.build }); return { staged: args.build }; }"
            "catch (e) { return { error: String(e && e.message || e) }; }")
# The owner's own switch (Settings > About > Native Coach) as the page flips it: kt_native_off set or cleared, and the
# Coach tab out of the shell's hands or back in them at once (the tab root and its bar stay either way).
SWITCH_JS = ("toggleNativeChat(); return { off: localStorage.getItem('kt_native_off') !== null, "
             "tabs: document.documentElement.classList.contains('fp-tabs') };")
# What Progress' screen needs to have its cards: the starter programme, a workout of two days ago, yesterday's run.
LOGS_JS = r"""
var d = function (n) { return addDays(todayISO(), -n); };
if (!getCustomRoutine()) { setCustomRoutine(buildStarterRoutine({goal: 'muscle', days: 3, runs: 0, equip: 'full', exp: 1})); _startProgramme(); }
lsSet('kt_sessions', [{ id: 1700000000001, date: d(2), type: 'Push', week: 1, note: '', prs: [],
  exercises: [{ name: 'Bench Press', sets: 2, reps: [6, 6], weight: 160, weightLog: [160, 160], rpe: 8 }] }]);
lsSet('kt_runs', [{ id: 1700000000002, date: d(1), distance: 5.2, time: '27:30', type: 'easy', note: '' }]);
render(); return true;
"""
# What the Log's launch needs: the starter programme in its week 3, this week's plan one lift day, today, and six rest days.
LOG_PLAN_JS = r"""
if (!getCustomRoutine()) { setCustomRoutine(buildStarterRoutine({goal: 'muscle', days: 3, runs: 0, equip: 'full', exp: 1})); _startProgramme(); }
var cr = getCustomRoutine(), dow = (new Date(args.today + 'T12:00:00').getDay() + 6) % 7;
lsSet('kt_week', 3); currentWeek = 3; localStorage.setItem('kt_week_monday', addDays(args.today, -dow));
var slot = getWeekPlanForWeek(3).map(function (p) { return p.type; }).filter(function (t) { return _planEntry(t).isLift; })[0];
cr.weekPlan = [0, 1, 2, 3, 4, 5, 6].map(function (i) { return i === dow ? slot : 'Rest'; });
cr.weeks.forEach(function (w) { delete w.weekPlan; });
// a workout an earlier launch of this run finished or left open is gone: today's page must offer its Start again
if (typeof _runnerInProgress === 'function' && _runnerInProgress()) _runnerDraftGone();
localStorage.removeItem('kt_runner_draft');
var ok = setCustomRoutine(cr) !== false && lsSet('kt_sessions', []) !== false;
if (typeof recomputePRs === 'function') recomputePRs();
render();
var now = getWeekPlan()[dow] || {};
return { ok: ok, started: _programmeStarted(), week: currentWeek, today: now.isLift ? 'lift' : String(now.type), places: _lgModel(0).places.map(function (p) { return p.id; }) };
"""
# What the page's own model says of the float of the page of the Log that is on the glass (building it writes nothing):
# the place is the page's sub-tab, which the iPhone keeps in step; the day is given, since only the iPhone knows it.
# `page` is whether that day's page was found, `tap` the float's tap as the model has it and `floats` the taps of every
# float the place's pages have. This is the expectation only: whether the float stands on the glass is read from the
# iPhone's own report (`log_states`).
FLOAT_JS = r"""
var id = _lgPlace(logSubTab), p = _lgModel(0).places.filter(function (x) { return x.id === id; })[0];
var pg = p && p.pages.filter(function (x) { return id !== 'workout' || x.id === args.iso; })[0];
var taps = (p ? p.pages : []).map(function (x) { return (x.float && x.float.tap) || null; }).filter(function (t) { return !!t; });
return { place: id, page: !!pg, float: !!(pg && pg.float), tap: (pg && pg.float && pg.float.tap) || null, floats: taps,
         runner: typeof runnerOpen !== 'undefined' && !!runnerOpen };
"""
BEGIN_JS = ("var b = Array.prototype.filter.call(document.querySelectorAll('button'), function (x) { return x.textContent.trim() === 'Begin workout'; })[0];"
            " if (!b) return { clicked: false }; b.click(); return { clicked: true };")
SETS_JS = "if (typeof runnerOpen === 'undefined' || !runnerOpen) return { open: false }; runnerLogAllAtTarget(); return { open: true };"
FINISH_JS = "if (typeof runnerOpen === 'undefined' || !runnerOpen) return { open: false }; runnerFinishSession(); return { open: true };"
COMPLETE_JS = "closeCompleteSheet(); return true;"
SWITCH_MS = 4500                                    # past the switch's own toast and the tab's change of hands


# ── the probe ────────────────────────────────────────────────────────────────────────────────────────────────────────

def state(label):
    return {'op': 'state', 'label': label}


def js(label, src, **args):
    return {'op': 'js', 'label': label, 'src': src, 'args': args}


def wait(ms):
    return {'op': 'wait', 'ms': ms}


def mark(label):
    return {'op': 'mark', 'label': label, 'hold': 1800}


def intent(label, name):
    return {'op': 'intent', 'label': label, 'name': name, 'args': {}}


RUNS = [0]


def probe(sim, name, phases, args, shots, timeout=120):
    """One launch running `phases`: every `mark` gets a shot at shots(label), 0.6 s after it (the frame settles)."""
    RUNS[0] += 1
    tag = 'tg%02d-%s' % (RUNS[0], name)
    pdir = sim.path('Documents', 'fp-probe')
    os.makedirs(pdir, exist_ok=True)
    with open(os.path.join(pdir, tag + '.json'), 'w') as f:
        json.dump({'phases': phases}, f)
    logp = os.path.join(pdir, tag + '.jsonl')
    if os.path.exists(logp):
        os.remove(logp)
    sim.terminate()
    t0 = time.time()
    sim.launch(['-fpShellProbe', tag + '.json', '-fpShellProbeLog', tag + '.jsonl', '-fpOffline', '-fpIgnoreMarker',
                '-fpApiBase', LOOPBACK, *args])
    shot = set()
    ev = read_log(logp)
    while time.time() - t0 < timeout:
        time.sleep(0.25)
        ev = read_log(logp)
        for e in ev.all('mark'):
            label = e.get('label')
            if label and label not in shot:
                shot.add(label)
                time.sleep(0.6)
                sim.screenshot(shots(label))
        if ev.first('done'):
            break
    ev = read_log(logp)
    ev.timedOut = not ev.first('done')
    sim.terminate()
    return ev


def held(sim, theme, path, bar, bg):
    """The launch that serves the staged page that never says hello: its frames shot one after another until the WAITING
    ground has shown in three of them across HOLD_S, or for BURST_S at most (the hello deadline is 15 s), returned as
    [(seconds after launch, path, WAITING or not)]."""
    sim.terminate()
    t0 = time.time()
    sim.launch(['-devNav', 'coach', '-devTheme', theme, '-fpOffline', '-fpIgnoreMarker'])
    frames = []
    while time.time() - t0 < BURST_S:
        p = path(len(frames))
        a = time.time()
        sim.screenshot(p)
        if not os.path.exists(p):
            continue
        frames.append((round((a + time.time()) / 2 - t0, 2), p, waiting_frame(p, bar, bg)))
        w = [f for f in frames if f[2]]
        if len(w) >= 3 and w[-1][0] - w[0][0] >= HOLD_S and frames[-1][2]:
            break
    sim.terminate()
    return frames


def root_of(e):
    return ((e or {}).get('shell') or {}).get('root') or {}


def overlay_of(e):
    return (((e or {}).get('shell') or {}).get('screens') or {}).get('overlay') or {}


# ── the pixels ───────────────────────────────────────────────────────────────────────────────────────────────────────

def lum(p):
    def c(v):
        v /= 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * c(p[0]) + 0.7152 * c(p[1]) + 0.0722 * c(p[2])


def ratio(a, b):
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)


def hexc(p):
    return '#%02x%02x%02x' % tuple(p[:3])


class UnknownBar(Exception):
    """A bar the reading has no numbers for."""


def platter(bar):
    """The platter's inset from each side of the bar and its height, by the bar's size."""
    got = PLATTERS.get((int(round(bar['w'])), int(round(bar['h']))))
    if not got:
        raise UnknownBar('no platter numbers for a %g x %g pt bar (known: %s): measure this phone\'s platter in a frame '
                         'and add it to PLATTERS' % (bar['w'], bar['h'], ', '.join('%d x %d' % k for k in sorted(PLATTERS))))
    return got


def read_bar(path, bar):
    """The platter and its four items in a shot, from the bar's frame in points."""
    inset, tall = platter(bar)
    im = Image.open(path).convert('RGB')
    s = im.size[0] / float(bar['x'] * 2 + bar['w'])          # the bar spans the window: its width is the window's
    x0, x1, y0 = bar['x'] + inset, bar['x'] + bar['w'] - inset, bar['y']
    y1 = y0 + tall
    q = (x1 - x0) / 4.0
    allpx = [im.getpixel((int(x * s), int(y * s))) for y in range(int(y0) + 2, int(y1) - 2, 2)
             for x in range(int(x0) + 4, int(x1) - 4, 2)]
    pl = sorted(lum(p) for p in allpx)[len(allpx) // 2]
    items = {}
    for k, tab in enumerate(TABS):
        rx0, rx1 = x0 + k * q + q * 0.2, x0 + (k + 1) * q - q * 0.2
        ry0, ry1 = y0 + tall * 0.15, y1 - tall * 0.15
        px = [im.getpixel((x, y)) for y in range(int(ry0 * s), int(ry1 * s)) for x in range(int(rx0 * s), int(rx1 * s))]
        ls = sorted((lum(p), p) for p in px)
        cap = ls[len(ls) // 2]
        r = sorted((ratio(l, cap[0]), l, p) for l, p in ls)
        top = r[int(len(r) * 0.97)]
        items[tab] = {'capsule': hexc(cap[1]), 'item': hexc(top[2]), 'onCapsule': round(top[0], 2),
                      'onPlatter': round(ratio(top[1], pl), 2)}
    return {'platterL': round(pl, 3), 'items': items}


def waiting_frame(path, bar, bg):
    """Whether a frame shows the WAITING ground: between the status bar and the bar nothing but the room's ground (every
    sample within 10/255 of it), and the bar drawn: a tab that is not selected stands out of the platter (its region
    not flat). The selected one is never asked: it is what the run judges, and without the ground it all but vanished."""
    im = Image.open(path).convert('RGB')
    W, H = im.size
    s = W / float(bar['x'] * 2 + bar['w'])
    for y in range(int(70 * s), int((bar['y'] - 8) * s), int(6 * s)):
        for x in range(int(8 * s), W - int(8 * s), int(6 * s)):
            p = im.getpixel((x, y))
            if max(abs(p[i] - bg[i]) for i in range(3)) > 10:
                return False
    try:
        items = read_bar(path, bar)['items']
    except (IndexError, ValueError):
        return False
    return any(items[t]['onCapsule'] > 1.5 for t in TABS if t != 'coach')


def sheet(out, rows, path):
    """A contact sheet: each row a room and appearance, each tile the bottom 40% of a state's frame, labelled."""
    tiles = []
    for label, cells in rows:
        row = []
        for st, p, verdict in cells:
            if not p or not os.path.exists(p):
                continue
            im = Image.open(p).convert('RGB')
            W, H = im.size
            t = im.crop((0, int(H * 0.6), W, H)).resize((W // 4, int(H * 0.4) // 4))
            d = ImageDraw.Draw(t)
            d.rectangle((0, 0, t.size[0], 13), fill=(0, 120, 0) if verdict else (200, 0, 0))
            d.text((3, 1), '%s %s' % (label, st), fill=(255, 255, 255))
            row.append(t)
        if row:
            tiles.append(row)
    if not tiles:
        return
    tw, th = tiles[0][0].size
    cols = max(len(r) for r in tiles)
    out_im = Image.new('RGB', (cols * (tw + 4), len(tiles) * (th + 4)), (128, 128, 128))
    for j, r in enumerate(tiles):
        for i, t in enumerate(r):
            out_im.paste(t, (i * (tw + 4), j * (th + 4)))
    out_im.save(path)


# ── the run ──────────────────────────────────────────────────────────────────────────────────────────────────────────

def bin_hashes(app):
    out = {}
    for rel in ('App', 'App.debug.dylib'):
        p = os.path.join(app, rel)
        if os.path.exists(p):
            with open(p, 'rb') as f:
                out[rel] = hashlib.sha256(f.read()).hexdigest()[:16]
    return out


def appearance(sim, look=None):
    if look:
        sim.sh('xcrun', 'simctl', 'ui', sim.udid, 'appearance', look)
        return look
    return sim.sh('xcrun', 'simctl', 'ui', sim.udid, 'appearance', check=False).strip()


def judge(rep, scen, what, path, bar, minimum, results, key, tab='coach'):
    """Reads the selected item (`tab`) in a shot and records the verdict."""
    r = read_bar(path, bar)
    c = r['items'][tab]
    ok = c['onCapsule'] >= minimum and c['onPlatter'] >= minimum
    others = ', '.join('%s %.2f' % (t, r['items'][t]['onCapsule']) for t in TABS if t != tab)
    rep.check(scen, '%s: the selected %s item %s stands %.2f:1 on its capsule %s and %.2f:1 on the platter (L %.3f), '
              'at least %g:1 (the others on theirs: %s)' % (what, tab.capitalize(), c['item'], c['onCapsule'], c['capsule'], c['onPlatter'],
                                                           r['platterL'], minimum, others), ok, os.path.basename(path))
    results[key] = dict(r, shot=os.path.basename(path), ok=ok, bar=bar)
    return ok


def run_combo(sim, rep, opts, room, look, only, results, cells):
    theme, bg = ROOMS[room]
    scen = '%s/%s' % (room, look)
    pre = os.path.join(opts.out, '%s-%s' % (room, look))
    appearance(sim, look)
    native = [s for s in ('waiting', 'connect', 'hub', 'chat', 'toast') if s in only]
    if native:
        steps = [js('no key', NOKEY_JS), wait(1500), state('connect'), mark('connect')]
        if {'hub', 'chat', 'toast'} & set(only):
            steps += [js('key', KEY_JS, key=PROBE_KEY), wait(1500), state('hub'), mark('hub')]
        if {'chat', 'toast'} & set(only):
            steps += [intent('open chat', 'coachHome.openChat'), {'op': 'waitCoach', 'label': 'chat up', 'until': 'up', 'ms': 8000},
                      wait(1200), state('chat'), mark('chat')]
        if 'toast' in only:
            steps += [js('toast', TOAST_JS, text=TOAST), wait(300), state('toast'), mark('toast'), wait(2500)]
        steps += [js('key away', NOKEY_JS), wait(300)]
        if 'waiting' in only:
            steps += [js('stage', STAGE_JS, html=HOLD_HTML, build=HOLD_BUILD)]
        ev = probe(sim, '%s-%s' % (room, look), [steps], ['-devNav', 'coach', '-devTheme', theme],
                   lambda label: '%s-%s.png' % (pre, label))
        bar = (root_of(ev.state('connect')).get('bar') or {}).get('frame')
        if not bar:
            rep.check(scen, 'the probe launch reached the connect screen and reported the bar', False,
                      {'timedOut': ev.timedOut, 'states': [e.get('label') for e in ev.all('state')]})
            return
        expect = {
            'connect': lambda r, o: r.get('coach', {}).get('mode') == 'native' and r.get('coach', {}).get('root') == 'connect'
            and not r.get('coach', {}).get('pushed'),
            'hub': lambda r, o: r.get('coach', {}).get('mode') == 'native' and r.get('coach', {}).get('root') == 'hub'
            and not r.get('coach', {}).get('pushed'),
            'chat': lambda r, o: r.get('coach', {}).get('mode') == 'native' and r.get('coach', {}).get('pushed') is True,
            'toast': lambda r, o: r.get('coach', {}).get('pushed') is True and o.get('toast') == TOAST,
        }
        for st in ('connect', 'hub', 'chat', 'toast'):
            if st not in only:
                continue
            e = ev.state(st)
            r, o = root_of(e), overlay_of(e)
            p = '%s-%s.png' % (pre, st)
            seen = r.get('selected') == 'coach' and (r.get('bar') or {}).get('hidden') is False and expect[st](r, o)
            if not rep.check(scen, '%s: the shot\'s state (Coach selected, the bar shown, %s)' % (st, {
                    'connect': 'NATIVE on the connect screen', 'hub': 'NATIVE on the hub', 'chat': 'the chat pushed',
                    'toast': 'the chat pushed, the page\'s toast up'}[st]),
                    seen and os.path.exists(p), {'selected': r.get('selected'), 'bar': (r.get('bar') or {}).get('hidden'),
                                                 'coach': r.get('coach'), 'toast': o.get('toast'), 'shot': os.path.exists(p)}):
                cells.append((st, p if os.path.exists(p) else None, False))
                continue
            ok = judge(rep, scen, st, p, (r.get('bar') or {}).get('frame'), opts.min, results, '%s/%s' % (scen, st))
            cells.append((st, p, ok))
        if 'waiting' in only:
            staged = (ev.last('js', label='stage') or {}).get('result') or {}
            if not rep.check(scen, 'the WAITING hold staged (TrovoOta.stage: a page that never says hello, build %s)' % HOLD_BUILD,
                             isinstance(staged, dict) and staged.get('staged') == HOLD_BUILD, staged):
                cells.append(('waiting', None, False))
                return
            frames = held(sim, theme, lambda i: '%s-held-%02d.png' % (pre, i), bar, bg)
            waiting = [(t, p) for t, p, w in frames if w]
            ok = rep.check(scen, 'WAITING held: the room\'s ground alone above the bar in three frames %.1f s apart at least, '
                           'to the last frame' % HOLD_S, len(waiting) >= 3 and waiting[-1][0] - waiting[0][0] >= HOLD_S
                           and frames[-1][2], '%d of %d frames in %.1f s, WAITING at %s s' % (
                               len(waiting), len(frames), frames[-1][0] if frames else 0, ', '.join('%.2f' % t for t, _ in waiting)))
            if ok:
                for t, p, w in frames:
                    if not w:
                        os.remove(p)
            if waiting:
                t, p = waiting[0]
                c = read_bar(p, bar)['items']['coach']
                rep.fact(scen, 'WAITING\'s first frame (%.2f s): the Coach item %.2f:1 on its capsule, %.2f:1 on the platter (%s)'
                         % (t, c['onCapsule'], c['onPlatter'], os.path.basename(p)))
                last = '%s-waiting.png' % pre
                os.replace(waiting[-1][1], last)
                ok = judge(rep, scen, 'WAITING (its last frame, %.2f s after launch)' % waiting[-1][0], last, bar, opts.min,
                           results, '%s/waiting' % scen) and ok
                cells.insert(0, ('waiting', last, ok))
            else:
                cells.insert(0, ('waiting', None, False))
    if 'web' in only:
        with open(sim.path(WEB_POLICY), 'w') as f:
            f.write('{"v":1,"screens":{"coachHome":"off"}}')
        ev = probe(sim, '%s-%s-web' % (room, look), [[wait(2500), state('web'), mark('web')]],
                   ['-devNav', 'coach', '-devTheme', theme, '-fpPolicyFile', WEB_POLICY, '-fpPolicyEvery', '0'],
                   lambda label: '%s-%s.png' % (pre, label))
        os.remove(sim.path(WEB_POLICY))
        r = root_of(ev.state('web'))
        p = '%s-web.png' % pre
        seen = r.get('selected') == 'coach' and (r.get('bar') or {}).get('hidden') is False and \
            (r.get('coach') or {}).get('mode') == 'web' and (r.get('web') or {}).get('slot') == 'coach'
        if not rep.check(scen, 'web: the shot\'s state (Coach selected, the bar shown, the tab WEB with the page in it)',
                         seen and os.path.exists(p), {'selected': r.get('selected'), 'bar': (r.get('bar') or {}).get('hidden'),
                                                      'coach': r.get('coach'), 'web': r.get('web'), 'fellBack': r.get('fellBack'),
                                                      'shot': os.path.exists(p)}):
            cells.append(('web', p if os.path.exists(p) else None, False))
        else:
            ok = judge(rep, scen, 'web (the page\'s Coach screen)', p, r['bar']['frame'], opts.min, results, '%s/web' % scen)
            cells.append(('web', p, ok))
    if set(AGAIN) & set(only):
        run_again(sim, rep, opts, room, look, only, results, cells)
    if set(SETTINGS) & set(only):
        run_settings(sim, rep, opts, room, look, only, results, cells)
    if set(PROGRESS) & set(only):
        run_progress(sim, rep, opts, room, look, only, results, cells)
    if set(LOG) & set(only):
        run_log(sim, rep, opts, room, look, only, results, cells)
    if set(WORK) & set(only):
        run_workout(sim, rep, opts, room, look, only, results, cells)
    if set(PROGRAMME) & set(only):
        run_programme(sim, rep, opts, room, look, only, results, cells)


def run_again(sim, rep, opts, room, look, only, results, cells):
    """The fourth launch, a round trip inside one scene: the hub, the owner's switch off (the Coach tab WEB), the
    switch back (the hub again) and the chat pushed over it. The switch always goes back, whatever `only` asks for."""
    theme, _ = ROOMS[room]
    scen = '%s/%s' % (room, look)
    pre = os.path.join(opts.out, '%s-%s' % (room, look))
    steps = [js('no key', NOKEY_JS), wait(1500), js('key', KEY_JS, key=PROBE_KEY), wait(1500), state('before'),
             js('native off', SWITCH_JS), wait(SWITCH_MS), state('webafter')]
    if 'webafter' in only:
        steps += [mark('webafter')]
    steps += [js('native on', SWITCH_JS), wait(SWITCH_MS), state('hubagain')]
    if 'hubagain' in only:
        steps += [mark('hubagain')]
    if 'chatagain' in only:
        steps += [intent('open chat', 'coachHome.openChat'),
                  {'op': 'waitCoach', 'label': 'chat up', 'until': 'up', 'ms': 8000}, wait(1200), state('chatagain'),
                  mark('chatagain')]
    steps += [js('key away', NOKEY_JS), wait(300)]
    ev = probe(sim, '%s-%s-again' % (room, look), [steps], ['-devNav', 'coach', '-devTheme', theme],
               lambda label: '%s-%s.png' % (pre, label))
    off = (ev.last('js', label='native off') or {}).get('result')
    on = (ev.last('js', label='native on') or {}).get('result')
    before = root_of(ev.state('before')).get('coach') or {}
    between = root_of(ev.state('webafter'))
    went = before.get('mode') == 'native' and before.get('root') == 'hub' and not before.get('pushed') \
        and isinstance(off, dict) and off.get('off') is True
    turned = went and (between.get('coach') or {}).get('mode') == 'web' \
        and (between.get('web') or {}).get('slot') == 'coach'
    back = turned and isinstance(on, dict) and on.get('off') is False
    expect = {   # the state's own Coach tab as it must read, then the check's words and the reading's name
        'webafter': (lambda c: turned, 'the tab WEB with the page in it, in a scene that showed the NATIVE hub until '
                     'the owner\'s switch went off', 'webafter (the page\'s Coach screen over the hidden stack)'),
        'hubagain': (lambda c: back and c.get('mode') == 'native' and c.get('root') == 'hub' and not c.get('pushed'),
                     'NATIVE on the hub again, the switch put back after the tab was WEB',
                     'hubagain (the hub after the tab was WEB)'),
        'chatagain': (lambda c: back and c.get('mode') == 'native' and c.get('pushed') is True,
                      'the chat pushed over that hub', 'chatagain (the chat pushed after the tab was WEB)'),
    }
    for st in AGAIN:
        if st not in only:
            continue
        r = root_of(ev.state(st))
        frame = (r.get('bar') or {}).get('frame')
        p = '%s-%s.png' % (pre, st)
        holds, says, what = expect[st]
        seen = r.get('selected') == 'coach' and (r.get('bar') or {}).get('hidden') is False and bool(frame) \
            and bool(holds(r.get('coach') or {}))
        if not rep.check(scen, '%s: the shot\'s state (Coach selected, the bar shown, %s)' % (st, says),
                         seen and os.path.exists(p),
                         {'selected': r.get('selected'), 'bar': (r.get('bar') or {}).get('hidden'),
                          'coach': r.get('coach'), 'web': r.get('web'), 'before': before, 'off': off, 'on': on,
                          'fellBack': r.get('fellBack'), 'timedOut': ev.timedOut, 'shot': os.path.exists(p)}):
            cells.append((st, p if os.path.exists(p) else None, False))
            continue
        ok = judge(rep, scen, what, p, frame, opts.min, results, '%s/%s' % (scen, st))
        cells.append((st, p, ok))


CLOSE_JS = "document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); return true;"


def run_settings(sim, rep, opts, room, look, only, results, cells):
    """The fifth launch: the native Settings' list under the bar, a page of its own over it, and the list again after
    that page and a visit. Every step runs whatever `only` asks for; only the asked states are shot."""
    steps = [wait(2500), *held_shot('settings', only), {'op': 'settings.press', 'id': 'about.theme'}, wait(1200), *held_shot('settingspage', only),
             {'op': 'settings.back'}, wait(1200), {'op': 'settings.press', 'id': ns.VISIT_ROW}, wait(1500), state('visit'),
             js('close', CLOSE_JS), wait(1500), *held_shot('settingsafter', only)]
    native_tab(sim, rep, opts, room, look, only, results, cells, 'settings', SETTINGS, [steps], {
        'settings': ([], 'the native list, no page open', 'settings (the native list)'),
        'settingspage': (['theme'], 'its Theme page open', 'settingspage (the Theme page over the list)'),
        'settingsafter': ([], 'the list again after a page and a visit, the bar down during the visit', 'settingsafter (the list after a visit)')})


def run_progress(sim, rep, opts, room, look, only, results, cells):
    """The sixth launch: the native Progress' main screen under the bar, a short page over it, and the main screen again
    after that page and a visit from it."""
    drawn = lambda path: {'op': 'progress.wait', 'path': path, 'ms': 8000}
    edit = {'op': 'intent', 'label': 'edit', 'name': 'progress.open', 'args': {'id': 'edit:run:1700000000002:' + yesterday()}}
    steps = [wait(1500), js('logs', LOGS_JS), wait(1000), drawn([]), *held_shot('progress', only), {'op': 'progress.press', 'id': 'week'}, drawn(['week']), wait(400),
             *held_shot('progresspage', only), {'op': 'progress.back'}, drawn([]), edit, wait(1500), state('visit'), js('close', CLOSE_JS), wait(1500),
             drawn([]), *held_shot('progressafter', only)]
    native_tab(sim, rep, opts, room, look, only, results, cells, 'progress', PROGRESS, [steps], {
        'progress': ([], 'the native main screen, no page open', 'progress (the native main screen)'),
        'progresspage': (['week'], 'its Programme week page open', 'progresspage (Programme week over the main screen)'),
        'progressafter': ([], 'the main screen again after a page and a visit, the bar down during the visit', 'progressafter (the main screen after a visit)')})


TAP_KINDS = ('page', 'act', 'open', 'share', 'tab', 'day', 'place', 'form')   # what a tap may name, one of them: FPCore's ProgressTap


def tap_id(tap):
    """The id ShellProbe's `progressControls` gives the control that sends `tap`, a tap as the page's model has it: an
    act's, a page's or a screen's own id, `form:<key>`, `strip:<day>`, `place:<id>`, `tab.<id>`, `share:<what>:<key>`.
    None for what FPCore's ProgressTap does not take (two things named, or none, or one with no text)."""
    if not isinstance(tap, dict):
        return None
    names = [k for k in TAP_KINDS if k in tap]
    if len(names) != 1:
        return None
    k, v = names[0], tap[names[0]]
    if k == 'share':
        ok = isinstance(v, dict) and isinstance(v.get('what'), str) and isinstance(v.get('key'), str)
        return 'share:%s:%s' % (v['what'], v['key']) if ok else None
    if not isinstance(v, str):
        return None
    if k == 'tab':
        return 'tab.coach.chat' if v == 'coach' and tap.get('chat') is True else 'tab.' + v
    return {'day': 'strip:', 'place': 'place:', 'form': 'form:'}.get(k, '') + v


def told_as(raw):
    """How ShellProbe's report tells a control's id (its `told`): a word of the page's own whole, one with a `:` as its
    kind and `#`, which a number follows in the report (`form:#1`): which one of that kind it is on its screen."""
    if not isinstance(raw, str) or not raw:
        return None
    parts = raw.split(':')
    if len(parts) < 2:
        return raw
    return (':'.join(parts[:2]) if parts[0] in ('edit', 'move', 'delete', 'share') and len(parts) > 2 else parts[0]) + ':#'


def is_named(last, name):
    """Whether `last`, a control of the iPhone's report, is the one `told_as` names."""
    if not isinstance(last, str) or not isinstance(name, str) or not name:
        return False
    return last == name if not name.endswith(':#') else last.startswith(name) and last[len(name):].isdigit()


def log_states(ev):
    """What each state of the Log's launch read: {state: {selected, bar, mode, visit, path, drawn, place, day, float,
    floatOf, runner, page, tap, near, last, over, frame}}. The iPhone's: all but `float`, `floatOf`, `runner`, `page`,
    `tap` and `near`, which are the page's answer about its own model (FLOAT_JS). `last` is the last control of the
    iPhone's report of the screen on top: ShellProbe's `progressControls` lists a screen's float after everything else on
    it, from the iPhone's copy of the model; `over` is the height the float's own view measured (None: the page has none).
    `tap` is the page's float as that report would name it (`told_as`), `near` every float of the place's pages so
    named."""
    out = {}
    for st in LOG:
        e = ev.state(st)
        r, own = root_of(e), (e or {}).get('log') or {}
        f = (ev.last('js', label='float ' + st) or {}).get('result')
        f = f if isinstance(f, dict) else {}
        controls, floats = own.get('controls'), f.get('floats')
        near = sorted(set(filter(None, (told_as(tap_id(t)) for t in floats)))) if isinstance(floats, list) else None
        out[st] = {'selected': r.get('selected'), 'bar': (r.get('bar') or {}).get('hidden'), 'mode': (r.get('log') or {}).get('mode'),
                   'visit': own.get('visit'), 'path': own.get('path'), 'drawn': bool(own.get('blocks')), 'place': own.get('place'), 'day': own.get('day'),
                   'float': f.get('float'), 'floatOf': f.get('place'), 'runner': f.get('runner'), 'page': f.get('page'), 'tap': told_as(tap_id(f.get('tap'))),
                   'near': near, 'last': controls[-1] if isinstance(controls, list) and controls else None, 'over': own.get('float', 'untold'), 'frame': (r.get('bar') or {}).get('frame')}
    return out


def floats_so(g):
    """Whether the iPhone reports the float as the page's model has it for the page on the glass, which must have been
    found. With a float: the report's last control is that float, and its view measured a height. With none: the iPhone
    has none either, and its last control is none of the floats the place's other pages have (there must be one: today's),
    so the float that stood there a press ago is gone. The
    report names a control with a `:` in its id by its kind alone, so a page whose own last control is of its float's
    kind reads the same with the float and without it (a place's form; today's Start is told whole)."""
    if g.get('page') is not True:
        return False
    if g.get('float') is True:
        return is_named(g.get('last'), g.get('tap')) and type(g.get('over')) in (int, float) and g['over'] > 0
    near = g.get('near')
    return bool(g.get('float') is False and g.get('tap') is None and g.get('over', 'untold') is None and isinstance(g.get('last'), str) and near
                and not any(is_named(g.get('last'), n) for n in near))


def log_holds(st, got, plan):
    """Whether the Log's state `st` is the one its shot claims, on what `log_states` read (`got`) and the plan's answer."""
    g = got.get(st) or {}
    planned = isinstance(plan, dict) and plan.get('ok') is True and plan.get('started') is True and plan.get('today') == 'lift'
    shown = planned and g.get('selected') == 'log' and g.get('bar') is False and bool(g.get('frame'))
    native = shown and g.get('mode') == 'native' and g.get('visit') is False and g.get('path') == [] and g.get('drawn') and g.get('runner') is False
    if st == 'log':
        return bool(native and g.get('place') == 'workout' and g.get('day') == 'today' and g.get('floatOf') == 'workout' and g.get('float') is True and floats_so(g))
    if st == 'logday':
        return bool(native and g.get('place') == 'workout' and g.get('day') == 'another' and g.get('floatOf') == 'workout' and g.get('float') is False and floats_so(g))
    if st == 'logplace':   # the place the page answered for is the one on the glass
        return bool(native and g.get('place') not in (None, 'workout') and g.get('floatOf') == g.get('place') and g.get('float') is True and floats_so(g))
    if st == 'logworkout':
        return bool(shown and g.get('mode') == 'web' and g.get('runner') is True)
    w = got.get('logworkout') or {}
    return bool(native and g.get('place') == 'workout' and g.get('day') == 'today' and w.get('mode') == 'web' and w.get('runner') is True)


LOG_SAYS = {
    'log': ('the native Log on today, Workout, its Start floating over the bar', 'log (today, with the float)'),
    'logday': ('the native Log on another day, a rest day with no float', 'logday (a rest day, no float)'),
    'logplace': ('the native Log on another place, with that place\'s float', 'logplace (another place, with its float)'),
    'logworkout': ('the workout open: the tab the page\'s own, its runner under the bar', 'logworkout (the page\'s runner under the bar)'),
    'logafter': ('the native Log on today again, after the day, the place and the workout', 'logafter (the native Log after the workout)')}


def run_log(sim, rep, opts, room, look, only, results, cells):
    """The seventh launch: the native Log under the bar on today (the float over the bar), on a rest day (no float), on
    another place, then the workout open in the tab (the page's own) and the native Log again once it is finished. Every
    step runs whatever `only` asks for; only the asked states are shot."""
    theme, _ = ROOMS[room]
    scen = '%s/%s' % (room, look)
    pre = os.path.join(opts.out, '%s-%s' % (room, look))
    day = datetime.date.today()
    dow = day.weekday()
    other = 1 if dow else 2                      # the strip's days count from Monday, 1 to 7: a day that is not today
    iso = lambda n: (day - datetime.timedelta(days=dow - (n - 1))).isoformat()
    drawn = {'op': 'log.wait', 'path': [], 'ms': 8000}
    press = lambda cid: [{'op': 'log.press', 'id': cid}, wait(1200), drawn]
    at = lambda st, d: [js('float ' + st, FLOAT_JS, iso=iso(d)), *held_shot(st, only)]
    steps = [wait(1500), js('plan', LOG_PLAN_JS, today=day.isoformat()), wait(1000), drawn, *at('log', dow + 1),
             *press('strip:#%d' % other), *at('logday', other), *press('place:#2'), *at('logplace', dow + 1),
             *press('place:#1'), *press('strip:#%d' % (dow + 1)), {'op': 'log.press', 'id': 'start'}, wait(1500), js('begin', BEGIN_JS), wait(2500),
             *at('logworkout', dow + 1), js('sets', SETS_JS), wait(900), js('finish', FINISH_JS), wait(2600), js('complete', COMPLETE_JS), wait(1500), drawn, *at('logafter', dow + 1)]
    with open(sim.path(DECK_POLICY), 'w') as f:
        f.write('{"v":1,"screens":{"workout":"off"}}')
    ev = probe(sim, '%s-%s-log' % (room, look), [steps], ['-devNav', 'log', '-devTheme', theme, '-fpPolicyFile', DECK_POLICY, '-fpPolicyEvery', '0'],
               lambda label: '%s-%s.png' % (pre, label), timeout=180)
    os.remove(sim.path(DECK_POLICY))
    plan = (ev.last('js', label='plan') or {}).get('result')
    got = log_states(ev)
    for st in LOG:
        if st not in only:
            continue
        p = '%s-%s.png' % (pre, st)
        says, what = LOG_SAYS[st]
        g = dict(got[st])
        frame = g.pop('frame')
        ok = log_holds(st, got, plan) and os.path.exists(p)
        detail = dict(g, shot=os.path.exists(p))
        if not ok:   # what the launch did, only where it is needed
            detail.update(plan=plan, steps=[{k: x.get(k) for k in ('ev', 'id', 'ok', 'error')} for x in ev if str(x.get('ev')).startswith('log.')],
                          begin=(ev.last('js', label='begin') or {}).get('result'), timedOut=ev.timedOut)
        if not rep.check(scen, '%s: the shot\'s state (Log selected, the bar shown, %s)' % (st, says), ok, detail):
            cells.append((st, p if os.path.exists(p) else None, False))
            continue
        ok = judge(rep, scen, what, p, frame, opts.min, results, '%s/%s' % (scen, st), tab='log')
        cells.append((st, p, ok))


def work_states(ev):
    """What each state of the workout's launch read, all of it the iPhone's: the tab, the tab bar, who holds that tab, whether a page's sheet
    is up, and the workout: its place (full, small, or web: none of the shell's), its bar over the tab bar, the model's state."""
    out = {}
    for st in WORK + ('workfull',):
        e = ev.state(st)
        r, own = root_of(e), (e or {}).get('workout') or {}
        tab = r.get('selected')
        out[st] = {'selected': tab, 'bar': (r.get('bar') or {}).get('hidden'), 'mode': (r.get(tab) or {}).get('mode'), 'visit': ((e or {}).get(tab) or {}).get('visit'),
                   'place': own.get('place'), 'over': own.get('accessory'), 'state': ((own.get('store') or {}).get('model') or {}).get('state'), 'frame': (r.get('bar') or {}).get('frame')}
    return out


def work_holds(st, got):
    """Whether the workout's state `st` is the one its shot claims, on what `work_states` read."""
    g, full = got.get(st) or {}, got.get('workfull') or {}
    shown = g.get('selected') == ('progress' if st == 'workother' else 'log') and g.get('bar') is False and bool(g.get('frame')) and g.get('mode') == 'native' and g.get('visit') is False
    if st == 'workafter':
        return bool(shown and g.get('place') == 'web' and g.get('over') is False and full.get('place') == 'full' and full.get('bar') is True and full.get('over') is False)
    return bool(shown and g.get('place') == 'small' and g.get('over') is True and g.get('state') == 'open')


WORK_SAYS = {
    'worksmall': ('the workout small, its bar over the tab bar, on the Log', 'worksmall (the small workout over the Log)'),
    'workother': ('the workout small, its bar over the tab bar, on Progress', 'workother (the small workout over Progress)'),
    'workafter': ('no workout any more, after it was full and discarded', 'workafter (the Log after the workout)')}


def run_workout(sim, rep, opts, room, look, only, results, cells):
    """The eighth launch: a workout under way made small, on the Log and on Progress, then full once more and discarded. Every
    step runs whatever `only` asks for; only the asked states are shot."""
    theme, _ = ROOMS[room]
    scen = '%s/%s' % (room, look)
    pre = os.path.join(opts.out, '%s-%s' % (room, look))
    press = lambda what: {'op': 'workout.press', 'what': what}
    stands = lambda size: {'op': 'workout.wait', 'size': size, 'ms': 12000}
    drawn = {'op': 'log.wait', 'path': [], 'ms': 8000}
    steps = [wait(1500), js('plan', LOG_PLAN_JS, today=datetime.date.today().isoformat()), wait(1000), drawn, {'op': 'log.press', 'id': 'start'}, stands('full'), press('button'), stands('full'),
             press('smaller'), stands('small'), wait(1200), *held_shot('worksmall', only), {'op': 'tapTab', 'tab': 'progress'}, {'op': 'waitTab', 'tab': 'progress', 'ms': 6000}, wait(1200),
             *held_shot('workother', only), {'op': 'tapTab', 'tab': 'log'}, {'op': 'waitTab', 'tab': 'log', 'ms': 6000}, wait(900), press('larger'), stands('full'), state('workfull'),
             js('discard', 'discardDeckRunner(); return true;'), wait(2000), drawn, *held_shot('workafter', only)]
    ev = probe(sim, '%s-%s-workout' % (room, look), [steps], ['-devNav', 'log', '-devTheme', theme], lambda label: '%s-%s.png' % (pre, label), timeout=180)
    got = work_states(ev)
    for st in WORK:
        if st not in only:
            continue
        p = '%s-%s.png' % (pre, st)
        says, what = WORK_SAYS[st]
        g = dict(got[st])
        frame = g.pop('frame')
        ok = work_holds(st, got) and os.path.exists(p)
        detail = dict(g, shot=os.path.exists(p))
        if not ok:
            detail.update(full=got['workfull'], plan=(ev.last('js', label='plan') or {}).get('result'), timedOut=ev.timedOut,
                          steps=[{k: x.get(k) for k in ('ev', 'id', 'what', 'size', 'ok', 'error')} for x in ev if str(x.get('ev')).startswith(('log.', 'workout.'))])
        if not rep.check(scen, '%s: the shot\'s state (%s selected, the bar shown, %s)' % (st, 'Progress' if st == 'workother' else 'Log', says), ok, detail):
            cells.append((st, p if os.path.exists(p) else None, False))
            continue
        ok = judge(rep, scen, what, p, frame, opts.min, results, '%s/%s' % (scen, st), tab='progress' if st == 'workother' else 'log')
        cells.append((st, p, ok))


# Today's day with its exercises, and one two days on with nothing on it.
PLAN_JS = r"""
setCustomRoutine(buildStarterRoutine({goal: 'muscle', days: 3, runs: 0, equip: 'full', exp: 1})); _startProgramme();
var cr = getCustomRoutine(), wd = (new Date().getDay() + 6) % 7, plan = ['Rest', 'Rest', 'Rest', 'Rest', 'Rest', 'Rest', 'Rest'];
plan[wd] = 'Push'; plan[(wd + 2) % 7] = 'Arms';
cr.weekPlan = plan; cr.weeks.forEach(function (w) { delete w.weekPlan; w.arms = []; });
setCustomRoutine(cr); render();
return { push: getCustomRoutine().weeks[currentWeek - 1].push.length, arms: getCustomRoutine().weeks[currentWeek - 1].arms.length };
"""


def on_programme(st, e):
    """The page of the programme a state names is the one on the glass: read, no sheet over it, its button laid out over the bar."""
    own = (e or {}).get('programme') or {}
    return own.get('kind') == 'plan' and own.get('read') is True and own.get('sheet') is None and own.get('top') is None \
        and (own.get('over') or 0) > 44 and bool(own.get('rows')) is (st == 'programme')


def run_programme(sim, rep, opts, room, look, only, results, cells):
    """The ninth launch: the programme as a page on Settings' stack, a day of it that is empty, and the list after Back."""
    stands = {'op': 'programme.wait', 'kind': 'plan', 'ms': 12000}
    steps = [wait(1500), js('plan', PLAN_JS), wait(1000), {'op': 'settings.wait', 'path': [], 'ms': 8000}, {'op': 'settings.press', 'id': 'programme.routines'}, stands, wait(500),
             *held_shot('programme', only), {'op': 'programme.press', 'what': 'day', 'i': 1}, stands, wait(500), *held_shot('programmeday', only), {'op': 'settings.back'}, wait(1200), *held_shot('programmeback', only)]
    native_tab(sim, rep, opts, room, look, only, results, cells, 'settings', PROGRAMME, [steps], {
        'programme': (['pg'], 'the programme open over it, its button over the bar', 'programme (the programme over the list)'),
        'programmeday': (['pg'], 'an empty day of the programme, its strong button over the bar', 'programmeday (an empty day of it)'),
        'programmeback': ([], 'the list again after Back', 'programmeback (the list after the programme)')}, tag='programme', page=on_programme)


def yesterday():
    return (datetime.date.today() - datetime.timedelta(days=1)).isoformat()


def held_shot(st, only):
    """A state and its shot, when it is asked for. A longer hold than the other launches': the step after a shot is what
    the next state is not (a page, a sheet over the bar), and a shot on a loaded Mac took over 1.8 s once (22 Dec 2026)."""
    return [state(st)] + ([dict(mark(st), hold=4000)] if st in only else [])


def native_tab(sim, rep, opts, room, look, only, results, cells, tab, states, phases, expect, tag=None, page=None):
    """One launch on a native tab: each of its states as `expect` has it (the pages open, the check's words, the
    reading's name), the one whose name ends in `after` only when the visit before it was seen, then its item read. `page`:
    what says that a page the tab does not draw itself (the programme's, `pg`) is the one a state names."""
    theme, _ = ROOMS[room]
    scen = '%s/%s' % (room, look)
    pre = os.path.join(opts.out, '%s-%s' % (room, look))
    ev = probe(sim, '%s-%s-%s' % (room, look, tag or tab), phases, ['-devNav', tab, '-devTheme', theme],
               lambda label: '%s-%s.png' % (pre, label))

    def native(st, e, path):
        r, own = root_of(e), (e or {}).get(tab) or {}
        drawn = page(st, e) if page and path == ['pg'] else bool(own.get('rows') or own.get('blocks'))
        return r.get('selected') == tab and (r.get(tab) or {}).get('mode') == 'native' and own.get('visit') is False \
            and own.get('path') == path and drawn and (r.get('bar') or {}).get('hidden') is False
    v = root_of(ev.state('visit'))
    visited = (v.get(tab) or {}).get('visit') is True and (v.get('bar') or {}).get('hidden') is True
    for st in states:
        if st not in only:
            continue
        e = ev.state(st)
        r = root_of(e)
        p = '%s-%s.png' % (pre, st)
        path, says, what = expect[st]
        if not rep.check(scen, '%s: the shot\'s state (%s selected, the bar shown, %s)' % (st, tab.capitalize(), says),
                         native(st, e, path) and (visited or not st.endswith('after')) and os.path.exists(p),
                         {'selected': r.get('selected'), 'bar': (r.get('bar') or {}).get('hidden'), 'root': r.get(tab),
                          'path': ((e or {}).get(tab) or {}).get('path'), 'visited': visited,
                          'steps': [{k: x.get(k) for k in ('ev', 'id', 'what', 'ok', 'error')} for x in ev if str(x.get('ev')).startswith((tab + '.', 'programme.'))],
                          'fellBack': r.get('fellBack'), 'timedOut': ev.timedOut, 'shot': os.path.exists(p)}):
            cells.append((st, p if os.path.exists(p) else None, False))
            continue
        ok = judge(rep, scen, what, p, r['bar']['frame'], opts.min, results, '%s/%s' % (scen, st), tab=tab)
        cells.append((st, p, ok))


def self_test():
    """The Log's states as `log_states` reads them from a launch's events and `log_holds` judges them. The good readings
    are one recorded launch's, field for field (iOS 26.5, 28 Dec 2026, lime/light: each state's line of that run's log
    and the bar's frame of its results.json), with the five fields this tool did not read then put in as the page and
    ShellProbe give them: `page`, `tap` and `near` from the page's model of that week, `last`, the last control of
    the iPhone's report, as native-shell's run of the same day recorded it for today's screen (`start`; `schedule`
    once the workout is logged; `resume` over a workout under way) and for a form's float (`form:#1`); a rest day's
    last control, its Move row, is on no record; and `over`, the 70 points a float takes over the bar. Then one field wrong at a time, each of which must fail the state it
    belongs to (and `logafter` when the workout was not seen), the events `log_states` must read each field from, and
    the two rules ShellProbe names a control by."""
    plan = {'ok': True, 'started': True, 'today': 'lift'}
    frame = {'h': 83, 'w': 402, 'x': 0, 'y': 791}
    base = {'selected': 'log', 'bar': False, 'mode': 'native', 'visit': False, 'path': [], 'drawn': True, 'place': 'workout', 'day': 'today',
            'float': True, 'floatOf': 'workout', 'runner': False, 'page': True, 'tap': 'start', 'near': ['start'], 'last': 'start', 'over': 70, 'frame': frame}
    good = {'log': dict(base),
            'logday': dict(base, day='another', float=False, tap=None, last='move:#1', over=None),
            'logplace': dict(base, place='run', day='none', floatOf='run', tap='form:#', near=['form:#'], last='form:#1'),
            'logworkout': dict(base, mode='web', runner=True, tap='resume', near=['resume'], last='resume'),
            'logafter': dict(base, float=False, tap=None, near=[], last='schedule', over=None)}
    rows = []

    def case(name, ok, detail=''):
        rows.append((name, bool(ok)))
        print('%s  %s%s' % ('ok  ' if ok else 'FAIL', name, '' if ok else ' -- %s' % (detail,)))
    case('the five states of the Log\'s launch as they were recorded all hold', all(log_holds(st, good, plan) for st in LOG), {st: log_holds(st, good, plan) for st in LOG})
    faults = {
        'log': (('selected', 'progress'), ('bar', True), ('mode', 'web'), ('visit', True), ('path', ['thisweek']), ('drawn', False), ('place', 'body'), ('day', 'another'),
                ('float', False), ('floatOf', 'body'), ('runner', True), ('frame', None), ('page', False), ('page', None), ('last', 'schedule'), ('last', None),
                ('tap', None), ('tap', 'form:#'), ('over', 0), ('over', None), ('over', 'untold')),
        'logday': (('day', 'today'), ('float', True), ('mode', 'web'), ('place', 'body'), ('floatOf', 'body'), ('floatOf', None), ('page', False), ('page', None),
                   ('last', 'start'), ('last', None), ('near', []), ('near', None), ('near', ['move:#']), ('tap', 'start'), ('over', 70), ('over', 0), ('over', 'untold')),
        'logplace': (('place', 'workout'), ('place', 'body'), ('place', None), ('float', False), ('floatOf', 'workout'), ('floatOf', 'body'), ('floatOf', None),
                     ('mode', 'web'), ('path', ['weighins']), ('page', False), ('last', 'weighins'), ('last', 'form:#'), ('last', None), ('tap', None),
                     ('over', 0), ('over', None), ('over', 'untold')),
        'logworkout': (('mode', 'native'), ('runner', False), ('bar', True), ('selected', 'coach'), ('frame', None)),
        'logafter': (('mode', 'web'), ('day', 'another'), ('place', 'body'), ('visit', True), ('runner', True))}
    for st, wrong in faults.items():
        for k, v in wrong:
            got = dict(good, **{st: dict(good[st], **{k: v})})
            case('%s with %s %r does not hold' % (st, k, v), log_holds(st, got, plan) is False)
    got = dict(good, logplace=dict(good['logplace'], place=None, floatOf=None))
    case('logplace with no place read on either side does not hold', log_holds('logplace', got, plan) is False)
    got = dict(good, logplace=dict(good['logplace'], place='workout', floatOf='workout', tap='start', near=['start'], last='start'))
    case('logplace still on Workout, with Workout\'s own float, does not hold', log_holds('logplace', got, plan) is False)
    # a page and an iPhone that agree, on the float the state does not claim
    for st, fields, what in (('log', dict(float=False, tap=None, last='schedule', near=['resume'], over=None), 'today\'s page with no float, and none on the glass'),
                             ('logday', dict(float=True, tap='start', last='start', over=70), 'a day with a float, and that float on the glass'),
                             ('logplace', dict(float=False, tap=None, last='tab.progress', near=['start'], over=None), 'a place with no float, and none on the glass')):
        case('%s on %s does not hold' % (st, what), log_holds(st, dict(good, **{st: dict(good[st], **fields)}), plan) is False)
    for k, v in (('mode', 'native'), ('runner', False)):
        got = dict(good, logworkout=dict(good['logworkout'], **{k: v}))
        case('logafter does not hold when the workout before it read %s %r (it was not seen open)' % (k, v), log_holds('logafter', got, plan) is False)
    for k, v in (('ok', False), ('started', False), ('today', 'Rest')):
        case('no state holds on a plan that answered %s %r' % (k, v), not any(log_holds(st, good, dict(plan, **{k: v})) for st in LOG))
    case('no state holds with no answer from the plan', not any(log_holds(st, good, None) for st in LOG))

    # the events of that launch, as the probe writes them: what `log_states` must make the readings above from
    heads = ['thisweek', 'place:#1', 'place:#2', 'place:#3', 'place:#4'] + ['strip:#%d' % n for n in range(1, 8)]
    start, run = {'act': 'start', 'value': 'Push'}, {'form': 'run'}
    told = {'log': (heads + ['else', 'coach.hide', 'tab.coach.chat', 'tab.progress', 'move:#1', 'schedule', 'start'], start, [start]),
            'logday': (['today'] + heads + ['move:#1'], None, [start]),
            'logplace': (heads[:5] + ['tab.progress', 'form:#1'], run, [run]),
            'logworkout': (heads + ['discard', 'tab.progress', 'resume'], {'act': 'resume'}, [{'act': 'resume'}]),
            'logafter': (heads + ['fold:#1', 'day:#1', 'else', 'coach.hide', 'tab.coach.chat', 'tab.progress', 'schedule'], None, [])}

    def events(change=None):
        out = ns.Events()
        for st in LOG:
            g, (controls, tap, floats) = good[st], told[st]
            e = {'ev': 'state', 'label': st, 'shell': {'root': {'selected': g['selected'], 'bar': {'hidden': g['bar'], 'frame': dict(frame)}, 'log': {'mode': g['mode'], 'visit': g['visit']}}},
                 'log': {'mode': g['mode'], 'visit': g['visit'], 'path': list(g['path']), 'card': None, 'blocks': ['exercises', 'line', 'rows', 'coach', 'tiles', 'buttons'],
                         'controls': list(controls), 'place': g['place'], 'day': g['day'], 'form': None, 'float': g['over'], 'rev': 3, 'y': 0.0}}
            j = {'ev': 'js', 'label': 'float ' + st, 'ok': True,
                 'result': {'place': g['floatOf'], 'page': True, 'float': g['float'], 'tap': tap, 'floats': list(floats), 'runner': g['runner']}}
            if change:
                change(st, e, j)
            out += [j, e]
        return out
    read = log_states(events())
    case('log_states makes the recorded readings from the launch\'s events, field for field', read == good,
         {st: {k: (read[st].get(k), good[st][k]) for k in good[st] if read[st].get(k) != good[st][k]} for st in LOG if read[st] != good[st]})
    case('and every state then holds', all(log_holds(st, read, plan) for st in LOG))

    def without(what):
        def change(st, e, j):
            if what == 'controls':
                del e['log']['controls']
            elif what == 'no controls':
                e['log']['controls'] = []
            elif what == 'answer':
                del j['result']
            elif what == 'page':
                j['result']['page'] = False
            elif what == 'tap':
                j['result']['tap'] = None
            elif what == 'another place':                    # the page answered for a place that is not the one on the glass
                j['result']['place'] = 'body'
            elif what == 'floats':
                del j['result']['floats']
            elif what == 'float gone':                       # the iPhone lists a screen's float last: here it lists none
                e['log']['controls'] = [c for c in e['log']['controls'][:-1]] if j['result']['float'] else e['log']['controls']
            elif what == 'float there':                      # and here one the page's model does not have
                e['log']['controls'] = e['log']['controls'] + (['start'] if not j['result']['float'] else [])
            elif what == 'float not laid out':               # the model on the iPhone has it, its view measured nothing
                e['log']['float'] = 0 if j['result']['float'] else None
            elif what == 'float untold':
                del e['log']['float']
        return log_states(events(change))
    for what, fails in (('controls', ('log', 'logday', 'logplace')), ('no controls', ('log', 'logday', 'logplace')), ('answer', LOG), ('page', ('log', 'logday', 'logplace')),
                        ('tap', ('log', 'logplace')), ('another place', ('log', 'logday', 'logplace')), ('floats', ('logday',)), ('float gone', ('log', 'logplace')), ('float there', ('logday',)),
                        ('float not laid out', ('log', 'logplace')), ('float untold', ('log', 'logday', 'logplace'))):
        r = without(what)
        held = tuple(st for st in LOG if not log_holds(st, r, plan))
        want = tuple(st for st in LOG if st in fails or (st == 'logafter' and 'logworkout' in fails))
        case('a launch whose events read "%s" fails %s and nothing else' % (what, ', '.join(want)), held == want, held)

    # the workout's launch, as the probe writes its states
    kept = {'selected': 'log', 'bar': False, 'mode': 'native', 'visit': False, 'place': 'small', 'over': True, 'state': 'open', 'frame': frame}
    works = {'worksmall': dict(kept), 'workother': dict(kept, selected='progress'), 'workafter': dict(kept, place='web', over=False, state=None),
             'workfull': dict(kept, bar=True, place='full', over=False)}
    wev = ns.Events()
    for st, g in works.items():
        wev.append({'ev': 'state', 'label': st, 'shell': {'root': {'selected': g['selected'], 'bar': {'hidden': g['bar'], 'frame': dict(frame)}, 'log': {'mode': 'native'}, 'progress': {'mode': 'native'}}},
                    'log': {'visit': False}, 'progress': {'visit': False}, 'workout': {'place': g['place'], 'accessory': g['over'], 'store': {'model': {'state': g['state']} if g['state'] else None}}})
    case('work_states reads the workout\'s launch from its events, field for field', work_states(wev) == works, work_states(wev))
    case('the workout\'s three states then hold', all(work_holds(st, works) for st in WORK), {st: work_holds(st, works) for st in WORK})
    case('none holds on a launch with no states', not any(work_holds(st, work_states(ns.Events())) for st in WORK))
    for st in WORK:
        for k, v in (('selected', 'coach'), ('bar', True), ('mode', 'web'), ('visit', True), ('place', 'full'), ('over', works[st]['over'] is False), ('frame', None)) + ((('state', 'end'),) if st != 'workafter' else ()):
            case('%s with %s %r does not hold' % (st, k, v), work_holds(st, dict(works, **{st: dict(works[st], **{k: v})})) is False)
    for k, v in (('place', 'small'), ('bar', False), ('over', True)):
        case('workafter does not hold when the workout before it read %s %r (it was not seen full)' % (k, v), work_holds('workafter', dict(works, workfull=dict(works['workfull'], **{k: v}))) is False)

    # the programme's page, as the probe reports it
    full = {'kind': 'plan', 'read': True, 'sheet': None, 'top': None, 'over': 60, 'rows': 4}
    empty = dict(full, rows=0)
    case('a day with exercises is the state programme, one with nothing on it programmeday, neither the other',
         [on_programme(st, {'programme': p}) for st in ('programme', 'programmeday') for p in (full, empty)] == [True, False, False, True])
    for k, v in (('kind', 'log'), ('read', False), ('sheet', 'up'), ('top', 'list'), ('over', 0), ('over', None), ('rows', 0)):
        case('programme with %s %r does not hold' % (k, v), on_programme('programme', {'programme': dict(full, **{k: v})}) is False)
    case('nor with no page of it on the glass', on_programme('programme', {'programme': None}) is False and on_programme('programme', None) is False)

    # how the report names a control: FPCore's ProgressTap and ShellProbe's progressControls and told()
    for tap, raw in (({'act': 'start', 'value': 'Push'}, 'start'), ({'form': 'run'}, 'form:run'), ({'form': 'activity:Yoga'}, 'form:activity:Yoga'),
                     ({'open': 'build:Push'}, 'build:Push'), ({'page': 'thisweek'}, 'thisweek'), ({'share': {'what': 'week', 'key': '2026-12-21'}}, 'share:week:2026-12-21'),
                     ({'tab': 'progress'}, 'tab.progress'), ({'tab': 'coach', 'chat': True}, 'tab.coach.chat'), ({'day': '2026-12-28'}, 'strip:2026-12-28'),
                     ({'place': 'body'}, 'place:body'), ({'act': 'start', 'form': 'run'}, None), ({}, None), (None, None), ({'act': None}, None), ({'share': 'week'}, None)):
        case('a tap %r is the control %r' % (tap, raw), tap_id(tap) == raw, tap_id(tap))
    for raw, name in (('start', 'start'), ('form:run', 'form:#'), ('form:activity:Yoga', 'form:#'), ('build:Push', 'build:#'), ('share:week:2026-12-21', 'share:week:#'),
                      ('move:2026-12-28', 'move:#'), ('delete:weight:17', 'delete:weight:#'), ('tab.coach.chat', 'tab.coach.chat'), (None, None), ('', None)):
        case('the report tells the control %r as %r' % (raw, name), told_as(raw) == name, told_as(raw))
    for last, name, yes in (('start', 'start', True), ('form:#1', 'form:#', True), ('form:#12', 'form:#', True), ('form:#', 'form:#', False), ('form:#x', 'form:#', False),
                            ('schedule', 'start', False), (None, 'start', False), ('start', None, False), ('formal:#1', 'form:#', False), ('start2', 'start', False)):
        case('a last control %r %s the float told as %r' % (last, 'is' if yes else 'is not', name), is_named(last, name) is yes, is_named(last, name))
    bad = [n for n, ok in rows if not ok]
    print('tab-glass self-test: %d cases, %s' % (len(rows), 'every verdict as expected' if not bad else '%d FAILED' % len(bad)))
    return 1 if bad else 0


def hold_sim_lock():
    """Re-runs this script under tests/tools/simlock.sh's hold of the paired simulators (a hold of this run's caller
    counts: simlock takes it as held)."""
    if os.environ.get('FP_TAB_GLASS_LOCKED') == '1':
        return
    env = dict(os.environ, FP_TAB_GLASS_LOCKED='1')
    script = '. "$1"; shift; simlock tab-glass; "$@"'
    os.execvpe('bash', ['bash', '-c', script, 'bash', os.path.join(HERE, 'simlock.sh'), sys.executable, os.path.abspath(__file__),
                        *sys.argv[1:]], env)


def main():
    ap = argparse.ArgumentParser(description='The selected Coach, Settings, Progress or Log tab under the glass bar, from the app\'s pixels (H9 fix-1).')
    ap.add_argument('--phone', help='the simulator\'s UDID (an iPhone of an iOS 26+ runtime)')
    ap.add_argument('--app', help='the Debug App.app (tests/tools/fp-build.sh glass builds one)')
    ap.add_argument('--self-test', action='store_true', help='the reading and the judging of the Log\'s states, on one recorded launch\'s readings (no simulator)')
    ap.add_argument('--no-install', action='store_true', help='run the app the phone holds: it must be --app\'s')
    ap.add_argument('--rooms', default='lime,heavyweight', help='rooms, comma separated (lime, heavyweight)')
    ap.add_argument('--looks', default='light,dark', help='phone appearances, comma separated (light, dark)')
    ap.add_argument('--only', default=','.join(STATES), help='states, comma separated (%s)' % ', '.join(STATES))
    ap.add_argument('--out', default='', help='where the frames go (default screenshots/out/tab-glass/<runtime>)')
    ap.add_argument('--min', type=float, default=3.0, help='the least contrast the selected item may have (default 3)')
    opts = ap.parse_args()
    if opts.self_test:
        sys.exit(self_test())
    if not opts.phone or not opts.app:
        ap.error('--phone and --app are needed (or --self-test)')
    rooms = [x for x in opts.rooms.split(',') if x]
    looks = [x for x in opts.looks.split(',') if x]
    only = [x for x in opts.only.split(',') if x]
    for name, got, known in (('room', rooms, ROOMS), ('appearance', looks, LOOKS), ('state', only, STATES)):
        bad = [x for x in got if x not in known]
        if bad or not got:
            ap.error('unknown or no %s: %s (known: %s)' % (name, ', '.join(bad) or '-', ', '.join(known)))
    if not os.path.isdir(opts.app) or not os.path.exists(os.path.join(opts.app, 'Info.plist')):
        ap.error('no app at %s' % opts.app)
    if opts.min <= 1:
        ap.error('--min must be above 1')
    hold_sim_lock()
    sim = Sim(opts.phone)
    sim.boot()
    rt, name = sim.runtime()
    try:
        major = int(rt.split('-')[1])
    except (IndexError, ValueError):
        major = 0
    if major < 26:
        print('FAIL: %s runs %s: the tab root needs iOS 26 or later' % (name, rt))
        sys.exit(2)
    opts.out = os.path.abspath(opts.out or os.path.join(HERE, '..', '..', 'screenshots', 'out', 'tab-glass', rt))
    os.makedirs(opts.out, exist_ok=True)
    if opts.no_install:
        try:
            have = sim.sh('xcrun', 'simctl', 'get_app_container', sim.udid, BID).strip()
        except RuntimeError:
            have = ''
        if not have or bin_hashes(have) != bin_hashes(opts.app):
            print('FAIL: --no-install, but the app on %s is not %s' % (name, opts.app))
            sys.exit(2)
    else:
        sim.uninstall()
        sim.install(opts.app)
    found = appearance(sim)
    rep = Report('tab-glass')
    results, rows = {}, []
    print('tab-glass on %s (%s), %s, min %g:1, out %s' % (name, rt, opts.app, opts.min, opts.out), flush=True)
    unknown = None
    try:
        for room in rooms:
            for look in looks:
                cells = []
                run_combo(sim, rep, opts, room, look, only, results, cells)
                rows.append(('%s/%s' % (room, look), cells))
    except UnknownBar as e:
        unknown = e
    finally:
        sim.terminate()
        if found in LOOKS:
            appearance(sim, found)
    if unknown:
        print('FAIL: %s' % unknown)
        sys.exit(2)
    sheet(opts.out, rows, os.path.join(opts.out, 'sheet.png'))
    with open(os.path.join(opts.out, 'results.json'), 'w') as f:
        json.dump({'runtime': rt, 'phone': name, 'app': os.path.abspath(opts.app), 'min': opts.min, 'results': results,
                   'failed': [list(r) for r in rep.failed]}, f, indent=1)
    n = len(rep.rows)
    print('\n%d of %d checks passed on %s (%s); frames and sheet.png in %s' % (n - len(rep.failed), n, name, rt, opts.out))
    for r in rep.failed:
        print('FAILED [%s] %s' % (r[0], r[1]))
    sys.exit(1 if rep.failed else 0)


if __name__ == '__main__':
    try:
        from PIL import Image, ImageDraw
    except ImportError:
        print('FAIL: tab-glass.py reads the frames with Pillow (python3 -m pip install --user pillow)')
        sys.exit(2)
    main()
