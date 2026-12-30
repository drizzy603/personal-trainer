#!/usr/bin/env python3
"""The probe's self-test (plan 13-tests-release.md T15; contract 15.3 as delta 14.2 and 17 changed it): every step of
ShellProbe that the shell scenarios lean on, and every report they read, proven in the real app on the paired iPhone of
an iOS 26+ runtime before any scenario trusts them.

  probe-selftest.py --phone UDID --app App.app [--no-install] [--only a,b] [--out DIR]

One probe launch per step (FPUI ShellProbe, Debug builds only: `-fpShellProbe <steps>`, `-fpOffline`, `-fpIgnoreMarker`),
on the bundled page under test. Each step's event must be in the log and well formed (its fields there, with their
types, and the step doing what it says: a tap that selects, a pop that pops), and each step's error form an error event
that does nothing (never a fallback that would pass falsely). Every state must carry the reports of contract 15.3 with
their types: `shell.root` (RootTabController's describe(), or {kind: classic}), each screen's `host`, `leftWindow` and
`leftWindowAny`, the top screen's first text input as `input {kind, focused, hasText, ...}` (never its text), `replaced`,
and the page's tabs-mode fields (tabsMode, fpTabsClass, tabsDisplay, vars, zoom, lastOpen, visitFrom, awayFrom,
screenChild, phScreen, seqSeen, fpTab, sheetsOpen, holds). Every event of a kind the probe logs must carry its fields:
`funnel` runs, `screenChanged` (a why in contract 8.1's words; ScreenHost's own with no run), page messages with the
shell's receipt time (`selectTab`, `sheets`, `setSwitch` among them), `intent` records (never an argument), `trovoOpen`,
`ping`, `fellBack` (contract 10.3's words). A canary typed into the native key field, and saved by CONNECT, must appear
nowhere in any probe log of the run, read after the app ended (contract 5 K4), and no `type`, `draft` or `share` event
may carry the words it was given, nor any field beyond its own. The shell's own counters (hidden, leftAny, leftWindow, markers, trips, strays) move
only where a step moves them.

Launches, in this order (`--only` picks among them; prepare and restore always run):
  prepare        what the container holds, kept to put back (every localStorage value but the key's, which is never
                 read: only whether there is one); a key (the probe's) and a programme (the starter) when there are none;
                 a programme that only begins next Monday begun this week until the end (else no day of this week is in it);
                 the native chat's device switch on. The tab root must come up: a page build the shell remembers as
                 declining tabs (or a crash verdict or breaker trip) is turned back on through TrovoShell reset, About's
                 Try again, and launched once more. The shell's folder (Application Support/FPShell) and its UserDefaults
                 copies (fp.shell.switches, fp.shell.breakers, fp.shell.counters: read when the folder's file does not)
                 are kept first
  tapTab         taps on three bar items, Log among them, which is always the page's (each one tap run, its screen change under
                 its own run, the page hearing it), a tab that is not a tab (an error, no run); the first frame's run logged once at the root's adoption
  retapTab       the selected tab again: one run, `again`
  stray          `selectedIndex` set behind the funnel: counted and redirected (a stray run); a tab that is not a tab
  waitTab        met for the selected tab, not met (in its time) for another
  pageEvents     the page's own paths: switchTab (a `selectTab` page event and a `page` run) and a sheet opened and
                 closed (two `sheets` events, the bar hidden between them); a tap on the hidden bar (an error, no run)
  pressHub       `press {where: hub}`: a label no control has (an error event); Disconnect (the page's confirm, forwarded:
                 under it a tap on the bar and a press on the hub are errors that do nothing; Cancel keeps the key); then
                 Open Chat (the chat pushed)
  navPop         the pushed chat's finished interactive pop (the hub on top again); with nothing pushed, an error
  back           `back` on the pushed chat; then Back pressed by its name: exactly one control has it
  setup          Build My Programme on the hub (the programme set aside inside the page; setup's first turn to a closed
                 loopback port): setup's chat has no control named Back (the press's matches 0, only the model's
                 fallback, which the page refuses in setup) and one Cancel, which ends setup; the programme put back
  edgeBack       an edge pan let go early (the chat stays), then one carried through (it pops)
  waitCoach      met (up), not met in its time (down)
  typeComposer   `nativeFocus` and `type` into the composer (through the keys), then into its draft once it gave the
                 keys back; never the words in a step's event
  openURL        the App's openURL hook (trovo://start: a deepLink run to Log and a `trovoOpen` event), a URL with no
                 scheme (an error), the generic `hook` step and a hook the App never set (an error)
  openURLOnActive  armed, the app sent to the background (Settings, once the hook is armed) and brought back once its page
                 went hidden: opened as the scene came forward
  fpOpenURL      a share left in the legacy slot, then -fpOpenURL trovo://share (H9's cold link): read at scene connect,
                 the first frame on Coach, no _trovoOpen; the page's boot read of the parked link takes the photo and the
                 comment (before its own +2.5 s check could)
  share          the share hook as the build can take it (no App Group container: an error that writes nothing, read back
                 through trovo://share; a build signed to run locally: build 62's layout, pendingShare.json then
                 pendingShare.jpg, with the page's own reads held: TrovoShare.getPendingShare({keep:true}) leaves both
                 files and answers the share's id, a clear by another id leaves them, then trovo://share: the page reads
                 it, keeps it and clears it by its id, both files gone; then build 61's layout, the jpg with the words
                 in the group's defaults, read and deleted with no id; then the plugin's checks before each removal
                 (build 62's review, F-S3): a clear by the share's id once the runner renamed another photo over its
                 photo leaves that photo (cleared false), which build 61's read then takes as unpaired, and a clear
                 whose removal fails (the runner made the container read-only) rejects and leaves both files, as
                 review round 2 has it, the next clear taking them), then the legacy slot on purpose with a JPEG file beside the steps
                 (`jpeg`), read by trovo://share
  ping           `blockPage` while a tap's tabs.select waits: its timeout held, confirmed by a ping (`ping` event, done),
                 no fallback
  sceneCycle     the scene's connection replayed twice (the step, then the generic `hook` step): a new web view in a
                 new window each time, the next phase on the new page, the old page, root and window let go, a key window
  sceneDestroy   UIKit's own request to destroy the scene's session: refused on an iPhone, nothing replaced
  killNetwork    WebKit's Networking process ended through SPI with the WebContent in one turn: the next phase on a new
                 page, both processes' pids new (every state's procs), the document-start marks script answering in each
                 document; then the Networking process alone (webContent false), the phase going on
  classic        the tab bar's device switch off (`setSwitch`: a page event, the scene falls back now), a launch on the
                 classic root ({kind: classic}, the chat in the overlay, every tab-root step an error event), the switch
                 on again and the tab root back at the next launch
  settings       the Settings tab's three steps. While the tab is the page's (a page that does not name `settings`, or the
                 piece off) each is an error event that does nothing. While it is native: each an error from another tab;
                 the name card opens its page and `settings.back` closes it, a row no model has is an error, a row of the
                 page's opens its sheet as a visit (the bar down, the web view above the list, the steps errors under it)
                 and its close ends it, and `settings.retap` from an open page is back at the list
  progress       the Progress tab's steps (build 66), with two workouts of the run's own. From another tab, or while the tab
                 is the page's, each is an error event that does nothing; `watchTabs` says what is in front at each
                 change. While it is native: an id no control sends is an error that names none of the owner's words,
                 `progress.scroll` moves the screen on top and its place is kept under a page, a row opens its page,
                 `progress.back` closes it, `progress.retap` is back at the main screen, `progress.wait` ends only when the
                 pages it was given are drawn, a day's card comes up over it all with the bar down, `progress.back` cannot
                 reach under it, and `progress.close` puts it away
  log            the Log tab's steps (build 67). From another tab, or while the tab is the page's, each is an error event
                 that does nothing. The app's build number is read from --app's Info.plist (CFBundleVersion): from 67 on
                 the tab must be the iPhone's own here, or the launch fails (a flag that did not offer the Log left every
                 check below unrun and the launch passed); before 67 the page's Log passes as it did. While it is native: `log.wait` ends once the main screen is drawn (its places, the
                 week's seven days), an id no control sends is an error that names none of the owner's words, a row opens
                 its page (the week's once the programme has begun, else a workout's), `log.back` closes it, `log.retap`
                 is back at the main screen, `log.close` with no card is an error, a place pressed moves the glass and
                 sends no act
  programme      the steps on the native programme (build 69), on the page Settings' Routines opens, with a starter programme
                 of the launch's own. With no page of it on the glass each is an error event. On it: another week pressed counts, the same one again does not, an id
                 nothing has names what could be pressed, an exercise's sheet comes up and the page under it takes no
                 press, a stepper counts, its close takes the typing along, and after Back there is no page of it. No act
                 is sent in the whole launch
  typeKey        the connect screen (the probe's key taken away inside the page): with the programme set aside the same
                 way, the starter link pressed (coachHome.openStarter: the starter over Log, announced) and the programme
                 put back; then `type` before the field holds the keys (an error event, nothing typed), `nativeFocus`,
                 the canary (contract 5 K8: sk-ant-test- and 16 random characters) typed, the field's spoken label,
                 CONNECT pressed: the page saves it (API key saved; its key check goes to a closed loopback port, so the
                 canary never leaves the Mac); the probe's key then over it. A phone holding a key that is not the
                 probe's fails this launch and types nothing: the key would live only in the page's memory meanwhile
  restore        every localStorage value put back (and the key as it was), the native composer empty, read back in the
                 next launch (never a reload: a page reloaded under the tab root counts as hidden in use); then the
                 shell's folder and UserDefaults copies as found, a launch that reads them back (switches, every screen's
                 word, the counters' totals), and both put back once more

Exit 0 when every check passes; 1 when any fails, each failure naming what is missing or wrong; 2 on bad arguments, an
OS below 26 (no tab root), or --no-install with another app installed than --app.

The run holds the paired simulators (~/Library/Caches/FPKit/sim.lock, tests/tools/simlock.sh), unless this run's caller
already does (an agent's `fplock sim.lock`, a tool around it). Build the app first: `tests/tools/fp-build.sh selftest`
prints the folder it built into (the app is Build/Products/Debug-iphonesimulator/App.app in it). The probe logs are
copied into --out (default screenshots/out/probe-selftest/<runtime>); the steps files are removed from the app's
container at the end (one held the canary).
"""
import argparse
import hashlib
import importlib.util
import json
import math
import os
import plistlib
import re
import secrets
import shutil
import sqlite3
import string
import struct
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
BID = 'app.kt.trainer'
GROUP = 'group.app.kt.trainer'
TABS = ('log', 'progress', 'coach', 'settings')
PROBE_KEY = 'sk-ant-probe-not-a-key'    # the tools' stand-in key (native-shell.py's API_KEY): no real key is ever read
CANARY_PREFIX = 'sk-ant-test-'          # contract 5 K8's test canary: this prefix and 16 random characters
KEY_LABEL = 'Anthropic API Key'         # the connect screen's field, as VoiceOver reads it (contract 6.2: connect.label)
STARTER_LABEL = 'No key? Build a starter plan instead \u2192'   # the connect screen's starter link (connect.starter.label)
# The page's coach calls (the key check, setup's first turn) go to a closed port on this Mac (-fpApiBase): nothing the
# run types or sends leaves it (D-T8).
LOOPBACK = 'http://127.0.0.1:9'
PHOTO = 'selftest-photo.jpg'            # the share hook's `jpeg` file, beside the steps files
# The shell's own UserDefaults copies (ShellSwitches, the breaker book, ShellCounters) and the policy fetch's (PolicyFetch's
# state, which a launch with -fpPolicyFile rewrites): each is read when the file beside it does not, so they are put back
# as found too.
SHELL_PREFS = ('fp.shell.switches', 'fp.shell.breakers', 'fp.shell.counters', 'fp.policy')
RUNS = [0]


def _load(name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, file))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


nsh = _load('native_shell', 'native-shell.py')    # its Sim, Events, read_log and Report (native-store.py's)
Sim, Events, read_log, Report = nsh.Sim, nsh.Events, nsh.read_log, nsh.Report


# ── steps ────────────────────────────────────────────────────────────────────────────────────────────────────────────

def state(label, a11y=False):
    s = {'op': 'state', 'label': label}
    if a11y:
        s['a11y'] = True
    return s


def js(label, src, **args):
    return {'op': 'js', 'label': label, 'src': src, 'args': args}


def wait(ms):
    return {'op': 'wait', 'ms': ms}


def step(op, **kw):
    s = {'op': op}
    s.update(kw)
    return s


DONE = {'op': 'done'}


# ── the reports' shapes ──────────────────────────────────────────────────────────────────────────────────────────────
# A spec is a type word ('int', 'num', 'bool', 'str', 'list', 'dict', 'null', 'any'; joined by '|'), a dict (an object
# whose every key must be there, each checked against its own spec; one marked absent_ok may be left out), a one-item
# list (a list of that), or a function (None when the value is right, else what is wrong). shape() answers every
# problem as "path: what".

class absent_ok:
    """A key of an object that may be left out; where it is there it is held to `spec`."""
    def __init__(self, spec):
        self.spec = spec


def _is(word, v):
    return {'int': lambda: type(v) is int, 'num': lambda: type(v) in (int, float), 'bool': lambda: type(v) is bool,
            'str': lambda: type(v) is str, 'list': lambda: type(v) is list, 'dict': lambda: type(v) is dict,
            'null': lambda: v is None, 'any': lambda: True}[word]()


def _kind(v):
    return {bool: 'bool', int: 'int', float: 'num', str: 'str', list: 'list', dict: 'dict'}.get(type(v), 'null' if v is None else type(v).__name__)


def shape(v, spec, path='', out=None):
    out = [] if out is None else out
    if callable(spec):
        why = spec(v)
        if why:
            out.append('%s: %s' % (path or '.', why))
    elif isinstance(spec, str):
        if not any(_is(w, v) for w in spec.split('|')):
            out.append('%s: %s expected, got %s %s' % (path or '.', spec, _kind(v), json.dumps(v)[:60]))
    elif isinstance(spec, list):
        if type(v) is not list:
            out.append('%s: list expected, got %s' % (path or '.', _kind(v)))
        else:
            for i, x in enumerate(v):
                shape(x, spec[0], '%s[%d]' % (path, i), out)
    elif isinstance(spec, dict):
        if type(v) is not dict:
            out.append('%s: object expected, got %s %s' % (path or '.', _kind(v), json.dumps(v)[:60]))
        else:
            for k, sub in spec.items():
                if isinstance(sub, absent_ok):
                    if k in v:
                        shape(v[k], sub.spec, '%s.%s' % (path, k), out)
                elif k not in v:
                    out.append('%s.%s: missing' % (path, k))
                else:
                    shape(v[k], sub, '%s.%s' % (path, k), out)
    return out


def oneof(*vals):
    def f(v):
        return None if v in vals else 'one of %s expected, got %s' % ('/'.join(str(x) for x in vals), json.dumps(v)[:60])
    return f


def maybe(spec):
    """null, or spec."""
    def f(v):
        if v is None:
            return None
        p = shape(v, spec)
        return '; '.join(p) if p else None
    return f


def run_ok(v):
    p = shape(v, RUN)
    if not p and v.get('t1', 0) < v.get('t0', 0):
        p.append('t1 before t0')
    if not p and v.get('moved') is False and v.get('again') is not True:
        p.append('a run that did not move says again: true')
    if not p and v.get('source') == 'page' and 'intent' not in v:
        p.append('a page run names its intent (null for none)')
    if not p and v.get('source') == 'deepLink' and type(v.get('share')) is not bool:
        p.append('a deepLink run says share')
    return '; '.join(p) if p else None


TAB = oneof(*TABS)
TAB_OR_NULL = oneof(None, *TABS)
RECT = {'x': 'num', 'y': 'num', 'w': 'num', 'h': 'num'}
RUN = {'source': oneof('tap', 'page', 'deepLink', 'initial', 'stray', 'fallback'), 'from': TAB_OR_NULL, 'to': TAB,
       'seq': 'int', 'moved': 'bool', 't0': 'num', 't1': 'num'}
# contract 10.3's fixed words for a fallback (FPCore FellBackWhy)
FELL_BACK_WHY = oneof('page', 'refused', 'no-hello', 'failures', 'policy', 'switch')
ROOT_TABS = {
    'kind': oneof('tabs'), 'fellBack': maybe({'why': FELL_BACK_WHY, 'at': 'num'}), 'selected': TAB, 'seq': 'int', 'firstRoom': 'str',
    'web': {'slot': 'str', 'inWindow': 'bool', 'hidden': 'bool', 'a11yHidden': 'bool', 'frame': RECT, 'safeBottom': 'num'},
    'bar': {'hidden': 'bool', 'h': 'int', 'safe': 'int', 'rev': 'int', 'frame': RECT, 'slotInset': 'num', 'tint': 'str',
            'style': 'str', 'containerStyle': 'str|null', 'minimize': 'str'},
    'coach': {'mode': oneof('waiting', 'native', 'web'), 'root': 'str', 'pushed': 'bool', 'depth': 'int', 'interactivePop': 'bool',
              'held': 'bool'},
    'sheetsOpen': 'bool', 'strays': 'int', 'runs': [run_ok],
}


def root_ok(v):
    if type(v) is dict and v.get('kind') == 'classic':
        return None if set(v) == {'kind'} else 'a classic root says {kind: classic} alone, got %s' % sorted(v)
    p = shape(v, ROOT_TABS)
    if not p and len(v['runs']) > 50:
        p.append('runs: the last 50 at most, got %d' % len(v['runs']))
    return '; '.join(p) if p else None


def screens_entries_ok(v):
    if type(v) is not dict:
        return 'object expected'
    bad = ['%s.host: %s' % (k, json.dumps(x.get('host')) if type(x) is dict else 'no object') for k, x in v.items()
           if type(x) is not dict or x.get('host') not in ('overlay', 'stack')]
    return '; '.join(bad) if bad else None


STACK = {'selected': 'bool', 'native': 'bool', 'held': 'bool', 'depth': 'int', 'top': 'str|null', 'interactivePop': 'bool',
         'contentPop': 'bool|null', 'inWindow': 'bool', 'waiting': 'str|null', 'waitHeldByUIKit': 'bool',
         'homeRoute': 'str|null', 'homeRev': 'int|null', 'connecting': 'bool', 'keyField': oneof('empty', 'typed'),
         'homeGround': 'dict|null'}
SCREENS = {'up': ['str'], 'screens': screens_entries_ok, 'mode': oneof('stack', 'overlay'), 'stack': maybe(STACK),
           'latched': 'list', 'webViewInWindow': 'bool', 'markers': ['str'], 'overlay': 'dict', 'coach': 'dict', 'home': 'dict',
           'transitions': ['str']}
SHELL = {'bound': oneof(True), 'phase': 'str', 'boot': 'str|null', 'pageBuild': 'str|null', 'negotiated': ['str'], 'live': ['str'],
         'documents': 'int', 'bootDones': 'int', 'pending': 'int', 'book': 'dict', 'screens': SCREENS, 'markersFound': 'list',
         'leftWindow': 'int', 'leftWindowAny': 'int', 'gate': ['str'], 'status': 'dict', 'root': root_ok}
INPUT = {'kind': oneof('composer', 'key'), 'focused': 'bool', 'hasText': 'bool', 'inWindow': 'bool', 'field': 'str',
         'a11yOn': 'bool', 'a11yLabel': 'str|null'}
# the native Settings (build 65): ids, kinds and titles, never a value (the owner's words) nor the name card's title
def settings_rows_ok(v):
    if type(v) is not list:
        return 'list expected'
    bad = [x for x in v if type(x) is not dict or set(x) != {'id', 'kind', 'title'} or any(type(y) is not str for y in x.values())]
    return 'rows are {id, kind, title} alone: %s' % json.dumps(bad)[:200] if bad else None


SETTINGS = {'mode': oneof('web', 'native'), 'visit': 'bool', 'path': ['str'], 'rows': settings_rows_ok, 'rev': 'int|null'}
# the native Progress (build 66): kinds, counts and names without what they carry of the owner ("lift:#1"), in every state
def told_ok(v):
    """Ids as they may be told: a word of the page's own, or a kind and its place (`#n`), whatever the kind is."""
    if type(v) is not list or any(type(x) is not str for x in v):
        return 'list of ids expected'
    bad = [x.split(':')[0] + ':...' for x in v if ':' in x and not re.search(r':#\d+$', x)]
    return 'an id said with what it carries: %s' % ', '.join(sorted(set(bad))) if bad else None


def words_ok(v):
    """Kinds of pages and blocks: one plain word each, never what a key carries after it."""
    if type(v) is not list or any(type(x) is not str for x in v):
        return 'list of words expected'
    bad = [x for x in v if not re.match(r'[a-z0-9]+\Z', x)]
    return '%d of its words say more than a kind' % len(bad) if bad else None


def word_ok(v):
    return None if v is None else words_ok([v])


PROGRESS = {'mode': oneof('web', 'native'), 'visit': 'bool', 'path': words_ok, 'card': word_ok, 'blocks': words_ok, 'controls': told_ok,
            'month': 'int|null', 'ask': oneof(None, 'move', 'delete'), 'picks': 'int|null', 'rev': 'int|null', 'y': 'num|null'}
# the native Log (build 67): Progress' report, with where its glass is (the place's kind; whether a day is on it and whether
# it is today) and the form over it by its kind, its fields' kinds and how many were typed in, never what was typed
LOG_FORM = {'kind': word_ok, 'fields': words_ok, 'typed': 'int', 'live': 'bool', 'fault': word_ok, 'saving': 'bool', 'filling': 'bool'}
LOG = dict(PROGRESS, place=absent_ok(word_ok), day=absent_ok(oneof(None, 'none', 'today', 'another')), form=maybe(LOG_FORM))


def log_ok(v):
    """null, or the Log's report. A Log that is the page's own has no model, and its report then leaves place and day
    out (ProgressStore.describeGlass answers nothing): the two come together, and a native Log says both."""
    if v is None:
        return None
    p = shape(v, LOG)
    if type(v) is dict:
        said = [k for k in ('place', 'day') if k in v]
        if len(said) == 1:
            p.append('.%s is there and .%s is not' % (said[0], 'day' if said[0] == 'place' else 'place'))
        elif not said and v.get('mode') == 'native':
            p.append('a native Log says its .place and its .day')
    return '; '.join(p) if p else None


def taps_ok(v):
    """What can be pressed, by what it does (WorkoutProbe.taps, ProgrammeProbe.taps): words, a second one of a kind with
    its number behind it; never what an id carries after its colon."""
    if type(v) is not list or any(type(x) is not str for x in v):
        return 'list of words expected'
    bad = [x for x in v if not re.match(r'[a-zA-Z0-9]+(\.[a-zA-Z0-9]+)*(#[0-9]+)?\Z', x)]
    return '%d of its words say more than what they do' % len(bad) if bad else None


def asked_ok(v):
    """What a page of the programme asked for (ProgrammeStore.note): the intent, its verb, and how it ended."""
    if type(v) is not list or any(type(x) is not str for x in v):
        return 'list of lines expected'
    bad = [x for x in v if not re.match(r'(leaves its stack|programme\.[a-z]+ [a-zA-Z.]* ?sent|programme\.[a-z]+ [a-zA-Z.]*: (done|gone|not linked|refused .*|failed .*))\Z', x)]
    return '%d of its lines say more than a verb and an end' % len(bad) if bad else None


# the native workout (build 68; WorkoutProbe.report) and the native programme's page on the glass (build 69;
# ProgrammeProbe.report), null where there is none: kinds, counts and heights, never an exercise or a number of the owner's
WORKOUT = {'place': oneof('web', 'full', 'small'), 'full': 'bool', 'small': 'bool', 'accessory': 'bool', 'visit': 'bool', 'over': 'num', 'sheet': oneof(None, 'up', 'moving'),
           'sheetTall': 'num|null', 'awake': 'bool', 'go': 'bool', 'taps': taps_ok, 'made': 'bool', 'onScreen': 'bool', 'marker': 'str|null', 'store': 'dict'}
PROGRAMME = {'kind': oneof('plan', 'log'), 'read': 'bool', 'missing': 'bool', 'week': 'int', 'now': 'int|null', 'rows': 'int', 'lift': oneof(None, 'waits', 'open', 'typed'),
             'list': 'int|null', 'set': 'bool', 'working': lambda v: None if v is None else taps_ok([v]), 'outcomes': 'dict', 'events': asked_ok, 'top': oneof(None, 'lift', 'list', 'set'),
             'sheet': oneof(None, 'up', 'moving'), 'reach': 'num', 'over': 'num', 'taps': taps_ok, 'days': 'list|null', 'places': 'int|null', 'movable': 'bool', 'had': 'int',
             'can': 'bool|null', 'pages': 'int'}


PAGE = {
    'vis': 'str', 'visEvents': 'list|null', 'flag': 'dict|null', 'active': 'str|null', 'scrollY': 'num', 'innerHeight': 'num',
    'fp': {'hello': 'dict|null', 'shown': 'dict|null', 'covered': 'bool', 'v': 'int', 'boot': 'str|null'},
    'tab': 'str|null', 'view': 'str|null', 'ph': 'bool', 'webChat': 'bool', 'msgs': 'int',
    'tabsMode': 'bool', 'tabsLeft': 'bool', 'tabsWhy': 'str', 'fpTabsClass': 'bool', 'tabsDisplay': 'str|null',
    'vars': {'barUp': 'num|null', 'barH': 'num|null', 'safeB': 'num|null', 'clear': 'num|null', 'sheetB': 'num|null'},
    'zoom': 'num', 'lastOpen': 'num|null', 'visitFrom': 'num|null', 'awayFrom': 'num|null', 'screenChild': 'bool',
    'phScreen': 'str|null', 'seqSeen': 'int', 'coachMode': 'str|null', 'sheetsOpen': 'int|null', 'holds': 'int', 'fpTab': 'str|null',
}
# the pids of the page's WebContent and Networking processes (SPI getters; null for none)
PROCS = {'web': 'int|null', 'net': 'int|null'}
STATE = {'label': 'any', 'page': PAGE, 'shell': SHELL, 'keyboard': 'list', 'firstResponder': 'str', 'webResponder': 'bool',
         'webScrollY': 'num', 'input': maybe(INPUT), 'settings': maybe(SETTINGS), 'progress': maybe(PROGRESS), 'log': log_ok, 'workout': maybe(WORKOUT), 'programme': maybe(PROGRAMME), 'replaced': maybe({'by': 'str', 'webView': 'bool', 'root': 'bool', 'window': 'bool'}),
         'keyWindow': 'str', 'procs': PROCS}


# every event's own fields (ShellProbe.event)
COMMON = {'ev': 'str', 't': 'int', 'wall': 'int', 'appState': oneof(0, 1, 2)}


def _alt(ok_spec, err_spec, ok=lambda e: 'error' not in e):
    """One shape when the event says it acted (`ok`), another for its error form."""
    def f(e):
        p = shape(e, ok_spec if ok(e) else err_spec)
        return '; '.join(p) if p else None
    return f


def _all(*fs):
    def f(e):
        p = [x for x in (g(e) for g in fs) if x]
        return '; '.join(p) if p else None
    return f


def _only(*keys):
    """No field beyond the event's common ones and `keys` (a record that must never carry an argument)."""
    allowed = set(COMMON) | set(keys)

    def f(e):
        extra = sorted(k for k in e if k not in allowed)
        return 'carries %s beyond its record' % ', '.join(extra) if extra else None
    return f


def screen_changed_ok(e):
    """A VoiceOver screen change (ShellProbe's header): the tab root's (`by: root`) says why in contract 8.1's words, with
    the funnel run that made it (`run`: always one; `hold`: the run that entered the tab, if any; `mode`, `fallback`:
    none); ScreenHost's own (`by: screens`, why `screens`) has no run (delta 17.11: seq null)."""
    p = shape(e, {'by': oneof('root', 'screens'), 'seq': 'int|null', 'why': 'str', 'target': oneof('web', 'native', 'none'),
                  'rootSeq': 'int|null', 'selected': 'str|null', 'coachMode': 'str|null'})
    if not p and e['by'] == 'root':
        p = shape(e, {'why': oneof('run', 'hold', 'mode', 'visit', 'fallback')})
        if not p and e['why'] == 'run' and type(e['seq']) is not int:
            p.append('.seq: a run\'s own screen change names its run')
        if not p and e['why'] in ('mode', 'fallback') and e['seq'] is not None:
            p.append('.seq: no run makes a %s screen change, got %s' % (e['why'], e['seq']))
    elif not p:
        p = shape(e, {'why': oneof('screens'), 'seq': 'null'})
    return '; '.join(p) if p else None


TAPPED = {'tab': 'str', 'activated': 'bool', 'copies': 'int', 'selected': TAB, 'seq': 'int', 'runs': [run_ok], 'strays': 'int'}
WAITED = _alt({'ok': oneof(True), 'ms': 'int'}, {'ok': oneof(False), 'ms': 'int', 'error': 'str'}, ok=lambda e: e.get('ok') is True)
EVENTS = {
    'probe': {'steps': 'str', 'phases': 'int', 'pid': 'int', 'args': ['str']},
    'launch': {'shell': 'str', 'markersFound': 'list', 'ignored': 'bool', 'book': 'dict'},
    'installed': {'leftWindow': 'int', 'leftWindowAny': 'int'},
    'bootDone': {'page': 'str'},
    'bootDoneTimeout': {'seconds': 'num'},
    'phase': {'index': 'int', 'steps': 'int'},
    'document': {'n': 'int', 'effects': ['str']},
    'funnel': lambda e: run_ok(e) or (None if type(e.get('atAdopt', False)) is bool else 'atAdopt: bool expected'),
    'screenChanged': screen_changed_ok,
    'page': _all(lambda e: '; '.join(shape(e, {'method': 'str', 'recvT': 'int', 'recvWall': 'int'})) or None,
                 lambda e: '; '.join(shape(e, PAGE_METHODS.get(e.get('method'), {}))) or None),
    'pageRefused': {'method': 'str', 'recvT': 'int', 'recvWall': 'int', 'refused': 'str'},
    # PageLink's records: names, keys and outcomes, never an argument (delta 17.12, contract 5 K4)
    'intent': _all(lambda e: '; '.join(shape(e, {'seq': 'int', 'name': 'str', 'boot': 'str', 'key': 'str|null', 'sent': 'bool',
                                                  'outcome': 'str|null', 'ms': 'num|null'})) or None,
                   _only('seq', 'name', 'boot', 'key', 'sent', 'outcome', 'ms')),
    'trovoOpen': _alt({'url': 'str', 'handled': 'bool|null'}, {'url': 'str', 'error': 'str'}),
    'ping': {'confirming': oneof(True), 'outcome': 'str'},
    'fellBack': {'why': FELL_BACK_WHY},
    'state': STATE,
    'js': {'label': 'any', 'result': 'any'},
    'keyboard': {'kb': 'str', 'h': 'num'},
    'mark': {'label': 'any'},
    'tapTab': _alt(TAPPED, {'tab': 'any', 'activated': oneof(False), 'error': 'str'}, ok=lambda e: e.get('activated') is True),
    'retapTab': _alt(TAPPED, {'tab': 'any', 'activated': oneof(False), 'error': 'str'}, ok=lambda e: e.get('activated') is True),
    'stray': _alt({'tab': 'str', 'counted': 'int', 'strays': 'int', 'selected': TAB, 'seq': 'int', 'runs': [run_ok]},
                  {'tab': 'str', 'error': 'str'}),
    'waitTab': {'tab': 'str', 'met': 'bool', 'ms': 'int', 'selected': 'str|null'},
    'navPop': _alt({'started': oneof(True), 'depthBefore': 'int|null'}, {'started': oneof(False), 'error': 'str'},
                   ok=lambda e: e.get('started') is True),
    'press': lambda e: '; '.join(shape(e, {'pressed': 'bool', 'label': 'any'})
                                 + (shape(e, {'where': oneof('hub'), 'matches': 'int', 'control': 'str'}) if e.get('where') == 'hub' else [])
                                 + (shape(e, {'via': oneof('accessibility', 'model')}) if e.get('pressed')
                                    else shape(e, {'why': 'str'}))) or None,
    'type': _all(_alt({'length': 'int', 'kind': oneof('composer', 'key'), 'via': oneof('keys', 'draft')}, {'length': 'int', 'error': 'str'}),
                 _only('length', 'kind', 'via', 'error')),      # the words' length, never the words (contract 5 K4)
    'draft': _all(lambda e: '; '.join(shape(e, {'length': 'int|null'})) or None, _only('length')),
    'nativeFocus': {'ok': 'bool', 'kind': 'str|null', 'field': 'str|null'},
    'resign': {'ok': 'bool'},
    'settings.press': _all(_alt({'ok': oneof(True), 'id': 'str', 'kind': 'str', 'length': 'int|null'}, {'ok': oneof(False), 'error': 'str'}),
                           _only('ok', 'id', 'kind', 'length', 'error')),      # a value's length, never the value
    'settings.back': _alt({'ok': oneof(True), 'depthBefore': 'int'}, {'ok': oneof(False), 'error': 'str'}),
    'settings.retap': _alt(dict(TAPPED, ok=oneof(True)), {'ok': oneof(False), 'error': 'str'}, ok=lambda e: e.get('ok') is True),
    'settings.wait': WAITED, 'progress.wait': WAITED, 'log.wait': WAITED,
    'progress.press': _all(_alt({'ok': oneof(True), 'id': 'str', 'kind': oneof('tap', 'goal', 'ask', 'answer', 'glass', 'pick'), 'length': 'int|null'},
                                {'ok': oneof(False), 'error': 'str'}),
                           lambda e: told_ok([str(e.get('id') or '')] if e.get('ok') else (e.get('controls') or [])),
                           _only('ok', 'id', 'kind', 'length', 'error', 'controls')),      # a value's length, never the value
    'progress.back': _alt({'ok': oneof(True), 'depthBefore': 'int'}, {'ok': oneof(False), 'error': 'str'}),
    'progress.retap': _alt(dict(TAPPED, ok=oneof(True)), {'ok': oneof(False), 'error': 'str'}, ok=lambda e: e.get('ok') is True),
    'progress.close': _alt({'ok': oneof(True)}, {'ok': oneof(False), 'error': 'str'}),
    'progress.scroll': _alt({'ok': oneof(True), 'y': 'num'}, {'ok': oneof(False), 'error': 'str'}),
    'log.press': _all(_alt({'ok': oneof(True), 'id': 'str', 'kind': oneof('tap', 'goal', 'ask', 'answer', 'glass', 'pick'), 'length': 'int|null'},
                           {'ok': oneof(False), 'error': 'str'}),
                      lambda e: told_ok([str(e.get('id') or '')] if e.get('ok') else (e.get('controls') or [])),
                      _only('ok', 'id', 'kind', 'length', 'error', 'controls')),      # as progress.press: a value's length, never the value
    'log.back': _alt({'ok': oneof(True), 'depthBefore': 'int'}, {'ok': oneof(False), 'error': 'str'}),
    'log.retap': _alt(dict(TAPPED, ok=oneof(True)), {'ok': oneof(False), 'error': 'str'}, ok=lambda e: e.get('ok') is True),
    'log.close': _alt({'ok': oneof(True)}, {'ok': oneof(False), 'error': 'str'}),
    'log.scroll': _alt({'ok': oneof(True), 'y': 'num'}, {'ok': oneof(False), 'error': 'str'}),
    'programme.wait': WAITED,
    'programme.press': _all(_alt({'ok': oneof(True), 'what': 'str', 'counted': absent_ok('bool')}, {'ok': oneof(False), 'error': 'str'}), _only('ok', 'what', 'counted', 'error')),
    **{'programme.' + verb: _all(_alt({'ok': oneof(True), 'counted': 'bool'}, {'ok': oneof(False), 'error': 'str'}), _only('ok', 'counted', 'error')) for verb in ('step', 'type')},
    **{'programme.' + verb: _all(_alt({'ok': oneof(True)}, {'ok': oneof(False), 'error': 'str'}), _only('ok', 'error')) for verb in ('look', 'away')},
    'watchTabs': _alt({'ok': oneof(True), 'ms': 'num'}, {'ok': oneof(False), 'error': 'str'}),
    'tabs': _all(lambda e: '; '.join(shape(e, {'tab': TAB, 'native': 'bool', 'page': 'bool', 'ground': 'bool', 'bar': 'bool',
                                               'workout': oneof('small', 'full', 'web')})) or None,      # where a workout stands (build 68)
                 _only('tab', 'native', 'page', 'ground', 'bar', 'workout')),
    'openURL': _alt({'ran': oneof(True), 'url': 'str', 'opened': 'bool'}, {'ran': 'bool', 'error': 'str'}),
    'openURLOnActive': _alt({'url': 'str', 'fired': oneof(True), 'opened': 'bool'}, {'ran': 'bool', 'url': 'str', 'armed': oneof(True)},
                            ok=lambda e: 'fired' in e),
    'share': _all(_alt({'ran': oneof(True), 'jpeg': oneof('drawn', 'file'), 'bytes': 'int', 'stored': oneof('file', 'defaults'),
                        'legacy': 'bool', 'layout': oneof('62', '61', 'slot'), 'commentLength': 'int'}, {'ran': 'bool', 'error': 'str'}),
                  lambda e: 'build 62\'s layout without its id' if e.get('layout') == '62' and 'error' not in e and type(e.get('id')) is not str else None,
                  _only('ran', 'jpeg', 'bytes', 'stored', 'legacy', 'layout', 'id', 'commentLength', 'error')),
    'sceneCycle': _alt({'ran': oneof(True), 'root': oneof('tabs', 'classic'), 'newWebView': 'bool', 'newWindow': 'bool'},
                       {'error': 'str'}),
    'sceneDestroy': _alt({'session': 'str'}, {'error': 'str'}),
    'sceneDestroyRefused': {'error': 'str'},
    'sceneDestroyNoAnswer': {'ms': 'int'},
    'hook': _alt({'name': 'str', 'ran': oneof(True)}, {'name': 'str', 'ran': 'bool', 'error': 'str'}),
    'back': {},
    'edgeBack': {'started': 'bool', 'progress': 'num', 'finish': 'bool'},
    'waitCoach': {'label': 'any', 'until': 'str', 'met': 'bool', 'ms': 'int'},
    'blockPage': {'ms': 'int'},
    'killWebContent': {'before': PROCS},
    'killNetwork': _alt({'terminated': oneof(True), 'webContent': 'bool', 'before': PROCS}, {'terminated': oneof(False), 'error': 'str'},
                        ok=lambda e: e.get('terminated') is True),
    'axBundles': {'loaded': ['str']},
    'intent-step': {'label': 'any'},
    'done': {},
    'unknownStep': lambda e: 'a step the probe does not know: %s' % e.get('op'),
}
# The fields a page message's event adds for its method (ShellProbe.pageMessage).
PAGE_METHODS = {
    'selectTab': {'tab': 'str', 'intent': 'str|null'},
    'sheets': {'open': 'bool'},
    'setSwitch': {'screen': 'str', 'on': 'bool'},
    'hello': {'boot': 'str|null', 'page': 'str', 'screens': ['str'], 'v': 'int', 'doc': 'int|null'},   # doc: the reply's (62), null before
    'model': {'screen': 'str', 'rev': 'int'},
    'present': {'screen': 'str'},
    'dismiss': {'screen': 'str'},
    'bootDone': {'page': 'str'},
    'status': {'refresh': 'bool'},
    'reset': {'screen': 'str'},
    'visibility': {'state': 'str'},
    'toast': {'text': 'str'},
    'confirm': {'id': 'str', 'title': 'str'},
}


def event_problems(e):
    p = shape(e, COMMON)
    spec = EVENTS.get(e.get('ev'))
    if spec is not None:
        p += shape(e, spec)
    return p


# ── one launch ───────────────────────────────────────────────────────────────────────────────────────────────────────

class Ctx:
    def __init__(self, sim, rep, opts, out):
        self.sim, self.rep, self.opts, self.out = sim, rep, opts, out
        self.logs = []          # (tag, raw text) of every launch, for the canary scan
        self.tags = []          # every launch's steps file, removed at the end
        self.states = []        # (scenario, state event) of every launch
        self.away = set()       # scenarios that send the app to the background on purpose
        self.key_kind = None    # 'none', 'probe' or 'other': the key the run found (never its value)
        self.snap = None
        self.canary = new_canary()
        self.t0 = time.time()       # the run's start: the unified log is read from here
        self.consoles = []      # (tag, stdout path, stderr path) of the launches whose console is kept (simctl --stdout/--stderr)
        self.share_text = 'Probe photo ' + secrets.token_hex(4)
        self.cold_text = 'Probe cold share ' + secrets.token_hex(4)
        self.words = ('Probe typed ' + secrets.token_hex(4), ' and more ' + secrets.token_hex(3))
        self.group = None       # whether the build has the App Group container (a build signed to run locally)
        self.extra = []         # files the run put in the container beside the steps files (the share's JPEG), removed at the end

    def check(self, scen, name, ok, detail=''):
        """A check; its detail (what was there instead) is printed only when it fails."""
        return self.rep.check(scen, name, ok, '' if ok else detail)

    def launch(self, scen, name, phases, args=(), timeout=150, during=None, until='done', console=False):
        """One probe launch running `phases` (offline: the bundled page; markers ignored: the run ends each launch with
        simctl terminate, which can land with a screen up). A launch whose page never sent bootDone within the probe's
        30 s runs its phase on no page: launched once more. Every line of the log is checked here, and each known event's
        fields."""
        ev = None
        for attempt in (1, 2):
            ev = self._launch(name, phases, args, timeout, during, until, console)
            if not ev.first('bootDoneTimeout'):
                break
            self.rep.fact(scen, 'no bootDone within 30 s at launch %s (attempt %d): launched again' % (ev.tag, attempt))
        self.well_formed(scen, ev)
        for e in ev.all('state'):
            self.states.append((scen, e))
        return ev

    def _launch(self, name, phases, args, timeout, during, until, console=False):
        RUNS[0] += 1
        tag = 'selftest-%02d-%s' % (RUNS[0], name)
        out = err = None
        if console:   # what the app prints (its standard output and error), kept for the canary scan
            out, err = os.path.join(self.out, tag + '.stdout'), os.path.join(self.out, tag + '.stderr')
            self.consoles.append((tag, out, err))
        pdir = self.sim.path('Documents', 'fp-probe')
        os.makedirs(pdir, exist_ok=True)
        with open(os.path.join(pdir, tag + '.json'), 'w') as f:
            json.dump({'phases': phases}, f)
        self.tags.append(tag)
        logp = os.path.join(pdir, tag + '.jsonl')
        if os.path.exists(logp):
            os.remove(logp)
        self.sim.terminate()
        pid = self.sim.launch(['-fpShellProbe', tag + '.json', '-fpShellProbeLog', tag + '.jsonl', '-fpOffline', '-fpIgnoreMarker', *args],
                              stdout=out, stderr=err)
        t_end = time.time() + timeout
        ev = Events()
        while time.time() < t_end:
            time.sleep(0.25)
            ev = read_log(logp)
            if during:
                during(ev)
            if ev.first(until):
                break
        # the app ended first, then the log read whole: what it wrote after `done` (a late intent record, page event or
        # funnel run) is checked, scanned for the canary and copied too
        self.sim.terminate()
        ev = read_log(logp)
        raw = ''
        if os.path.exists(logp):
            with open(logp, encoding='utf-8', errors='replace') as f:
                raw = f.read()
        ev.pid, ev.tag, ev.timedOut, ev.raw = pid, tag, not ev.first(until), raw
        self.logs.append((tag, raw))
        with open(os.path.join(self.out, tag + '.jsonl'), 'w', encoding='utf-8') as f:
            f.write(raw)
        return ev

    def well_formed(self, scen, ev):
        lines = [l for l in ev.raw.splitlines() if l.strip()]
        bad, shapes = [], []
        for i, l in enumerate(lines):
            try:
                e = json.loads(l)
            except ValueError:
                bad.append('line %d is not JSON: %s' % (i + 1, l[:100]))
                continue
            if type(e) is not dict:
                bad.append('line %d is not a JSON object: %s' % (i + 1, l[:100]))
                continue
            for p in event_problems(e):
                shapes.append('%s (line %d, t %s): %s' % (e.get('ev'), i + 1, e.get('t'), p))
        why = bad[:3] or (['timed out; last events: %s' % [e.get('ev') for e in ev][-8:]] if ev.timedOut else '')
        self.check(scen, '%s: the log ran to done, every line a JSON event (%d lines)' % (ev.tag, len(lines)),
                   lines and not bad and not ev.timedOut, why)
        kinds = sorted({e.get('ev') for e in ev})
        self.check(scen, '%s: every event carries its fields with their types (%s)' % (ev.tag, ', '.join(kinds)), not shapes, shapes[:6])


# ── what the reports say ─────────────────────────────────────────────────────────────────────────────────────────────

def page(e):
    return (e or {}).get('page') or {}


def shellst(e):
    return (e or {}).get('shell') or {}


def root(e):
    return shellst(e).get('root') or {}


def scr(e):
    return shellst(e).get('screens') or {}


def stack(e):
    return scr(e).get('stack') or {}


def chat(e):
    return (scr(e).get('screens') or {}).get('coach') or {}


def first(ev, name, **kw):
    return ev.first(name, **kw) or {}


def runs_after(ev, e0):
    """The funnel events logged after event e0 (by the probe's clock)."""
    t = (e0 or {}).get('t', -1)
    return [e for e in ev.all('funnel') if e.get('t', -1) >= t and not e.get('atAdopt')]


def intents(ev, name=None):
    last = {}
    for e in ev.all('intent'):
        last[e['seq']] = e
    return [last[k] for k in sorted(last) if name is None or last[k].get('name') == name]


def tab_root_up(e):
    return root(e).get('kind') == 'tabs' and root(e).get('fellBack') is None


def short(o, keys):
    return {k: (o or {}).get(k) for k in keys}


# ── page scripts ─────────────────────────────────────────────────────────────────────────────────────────────────────
# Values cross between the page and this script as base64 of their UTF-16LE code units (native-chat.py's U16): a value can
# hold half an emoji, which JSON in Foundation refuses. The key's value never crosses at all.
U16 = r"""
function u16(s) { var bin = []; for (var i = 0; i < s.length; i++) { var c = s.charCodeAt(i); bin.push(String.fromCharCode(c & 255, c >> 8)); } return btoa(bin.join('')); }
function unU16(b) { var bin = atob(b), parts = [], chunk = [];
  for (var i = 0; i + 1 < bin.length; i += 2) { chunk.push(bin.charCodeAt(i) | (bin.charCodeAt(i + 1) << 8)); if (chunk.length === 8192) { parts.push(String.fromCharCode.apply(null, chunk)); chunk = []; } }
  parts.push(String.fromCharCode.apply(null, chunk)); return parts.join(''); }
function kept(k) { return ['kt_apikey', 'kt_last_open', 'kt_wch_log', 'kt_last_autobackup', 'kt_last_autobackup_hash'].indexOf(k) < 0 && k.indexOf('kt__store') !== 0; }
"""

# The prepare pattern (native-chat.py's scen_prepare): what the container holds, kept to put back; a key and a programme
# when there are none; the native chat's device switch on; a workout left under way put away by the page's own way, its
# draft among the kept values (it stands in a bar of its own over the tab bar, on every tab). kt_last_open (the visit stamp), kt_wch_log (the watch bridge's
# breadcrumbs: every boot adds one), the two stamps of the page's own daily backup (written at any paint of a day that has
# none yet, so also right after a put-back) and the native copy's own kt__store keys are the app's to move (spec 128 leaves
# the first two out too, shellscen's e_progress.py all of them); the key is never read out, only whether it is the probe's.
SNAP_JS = U16 + r"""
var o = {}, keys = [];
for (var i = 0; i < localStorage.length; i++) keys.push(localStorage.key(i));
keys.forEach(function (k) { if (kept(k)) o[u16(k)] = u16(localStorage.getItem(k)); });
var workout = typeof _runnerInProgress === 'function' && _runnerInProgress();
if (workout) _runnerDraftGone();
var key = localStorage.getItem('kt_apikey');
var keyKind = key === null ? 'none' : (key === args.probeKey ? 'probe' : 'other');
if (key === null) localStorage.setItem('kt_apikey', args.probeKey);
var programme = false;
if (!getCustomRoutine()) { setCustomRoutine(buildStarterRoutine({goal: 'muscle', days: 3, runs: 0, equip: 'full', exp: 1})); _startProgramme(); programme = true; }
// a programme that only begins next Monday has no day of this week: for the run it has begun
var ahead = typeof _programmeStarted === 'function' && !_programmeStarted();
if (ahead) _setWeek(1, getMondayISO());
var nativeOff = localStorage.getItem('kt_native_off') !== null;
localStorage.removeItem('kt_native_off');
render();
return { snap: o, keyKind: keyKind, programme: programme, ahead: ahead, nativeOff: nativeOff, workout: workout, values: Object.keys(o).length,
  build: (typeof APP_BUILD !== 'undefined') ? APP_BUILD : null, theme: localStorage.getItem('kt_theme') };
"""

# About's Try again for the bar and the hub (TrovoShell reset: a decline, crash verdicts and breaker records go) and the
# bar's device switch on: the tab root from the next launch. Each answer's own words come back.
RETRY_JS = r"""
var P = _fpPlugin(); if (!P) return { error: 'no TrovoShell' };
var out = {};
function say(k, p) { return Promise.resolve(p).then(function (s) { out[k] = s && s.screens ? s.screens[k === 'switch' ? 'tabs' : k] || 'ok' : 'ok'; },
  function (e) { out[k] = 'refused: ' + String(e && e.message || e); }); }
await say('tabs', P.reset({screen: 'tabs'}));
await say('coachHome', P.reset({screen: 'coachHome'}));
await say('switch', P.setSwitch({screen: 'tabs', on: true}));
return out;
"""

RESTORE_JS = U16 + r"""
var snap = {}, now = [], changed = [], removed = [];
Object.keys(args.snap).forEach(function (k) { snap[unU16(k)] = unU16(args.snap[k]); });
for (var i = 0; i < localStorage.length; i++) now.push(localStorage.key(i));
now.forEach(function (k) { if (kept(k) && !Object.prototype.hasOwnProperty.call(snap, k)) { localStorage.removeItem(k); removed.push(k); } });
Object.keys(snap).forEach(function (k) { if (kept(k) && localStorage.getItem(k) !== snap[k]) { localStorage.setItem(k, snap[k]); changed.push(k); } });
var key = localStorage.getItem('kt_apikey'), keyNow;
if (args.keyKind === 'none') { localStorage.removeItem('kt_apikey'); keyNow = 'none'; }
else if (args.keyKind === 'probe') { if (key !== args.probeKey) localStorage.setItem('kt_apikey', args.probeKey); keyNow = 'probe'; }
else keyNow = key === null ? 'missing' : (key === args.probeKey ? 'probe' : 'other');
return { changed: changed, removed: removed, key: keyNow };
"""

SAME_JS = U16 + r"""
var diff = [], n = 0;
Object.keys(args.snap).forEach(function (k) { var key = unU16(k); n++; if (localStorage.getItem(key) !== unU16(args.snap[k])) diff.push(key); });
for (var i = 0; i < localStorage.length; i++) { var k = localStorage.key(i); if (kept(k) && !args.snap[u16(k)]) diff.push(k + ' (added)'); }
var key = localStorage.getItem('kt_apikey');
return { diff: diff, compared: n, key: key === null ? 'none' : (key === args.probeKey ? 'probe' : 'other') };
"""

# The connect screen inside one document: the probe's key taken away (typeKey runs only while the phone holds the probe's
# key or none: a key that is not the probe's would live in nothing but the page's memory until it was put back), the
# page's own render pushes the hub's connect model.
KEY_ASIDE_JS = r"""
var had = localStorage.getItem('kt_apikey') !== null;
localStorage.removeItem('kt_apikey');
render();
return { had: had };
"""
# What the connect screen saved, never the key: whether there is one, its first 12 characters (the canary's prefix, or
# the probe key's) and its length.
SAVED_JS = r"""
var k = localStorage.getItem('kt_apikey');
return { saved: k !== null, prefix: k ? k.slice(0, 12) : null, length: k ? k.length : 0 };
"""
# The page's two composers and the shared photo, by size only.
COMPOSER_JS = r"""
var i = document.getElementById('coach-input');
return { web: i ? i.value.length : null, photo: (typeof pendingImage !== 'undefined' && pendingImage) ? pendingImage.data.length : 0 };
"""
# The page's own reads of a pending share (the boot's +2.5 s check, a return's +0.6 s) held off: one under way is let
# finish, then _shareBusy stays set, so a share the hook writes stays the runner's until SHARE_RELEASE_JS (native-shell's
# SHARE_HOLD_JS).
SHARE_HOLD_JS = r"""
for (var i = 0; i < 100 && window._shareBusy; i++) await new Promise(function (r) { setTimeout(r, 100); });
var busy = !!window._shareBusy;
if (!busy) window._shareBusy = true;
return { held: !busy && window._shareBusy === true };
"""
SHARE_RELEASE_JS = r"""
window._shareBusy = false;
return { released: true };
"""
# Build 62's TrovoShare asked as the page asks it (getPendingShare({keep:true})), by the runner: the answer's sizes and
# id, never the words.
SHARE_KEEP_READ_JS = r"""
var TS = window.Capacitor && Capacitor.Plugins && Capacitor.Plugins.TrovoShare;
if (!TS || typeof TS.clearPendingShare !== 'function') return { error: 'no build 62 TrovoShare' };
var r = await TS.getPendingShare({ keep: true });
return { photo: r && r.imageBase64 ? String(r.imageBase64).length : 0, commentLength: r && r.comment ? String(r.comment).length : 0,
  id: r && r.id ? String(r.id) : null };
"""
# A clear by an id the App Group's share does not have (a share the page took before a newer one was written).
SHARE_STALE_CLEAR_JS = r"""
var r = await Capacitor.Plugins.TrovoShare.clearPendingShare({ id: 'probe-stale-' + Date.now() });
return { cleared: !!(r && r.cleared) };
"""
# Build 62's review (F-S3), the plugin's checks right before each removal: the waiting share's id from a keep read, kept
# in the page's window for the clears after it; a clear by that id, its `cleared` as answered (null when it is no
# boolean); build 61's read, with no argument. Sizes and ids only, never the words.
SHARE_KEEP_ID_JS = r"""
var r = await Capacitor.Plugins.TrovoShare.getPendingShare({ keep: true });
window.__fpProbeShareId = r && r.id ? String(r.id) : null;
return { id: window.__fpProbeShareId, photo: r && r.imageBase64 ? String(r.imageBase64).length : 0 };
"""
SHARE_CLEAR_ID_JS = r"""
var id = window.__fpProbeShareId;
if (!id) return { error: 'no share id kept' };
try {
  var r = await Capacitor.Plugins.TrovoShare.clearPendingShare({ id: id });
  return { id: id, cleared: (r && typeof r.cleared === 'boolean') ? r.cleared : null };
} catch (e) {
  return { id: id, cleared: null, rejected: String((e && e.message) || e).slice(0, 80) };
}
"""
SHARE_PLAIN_READ_JS = r"""
var r = await Capacitor.Plugins.TrovoShare.getPendingShare();
return { photo: r && r.imageBase64 ? String(r.imageBase64).length : 0, commentLength: r && r.comment ? String(r.comment).length : 0,
  id: r && r.id ? String(r.id) : null };
"""
# The page's share state after its read: its share and photo lines (sizes and states only), the share it holds and the
# ids it kept and asked to clear.
SHARE_LINES_JS = r"""
var a = [];
try { a = JSON.parse(localStorage.getItem('kt_wch_log') || '[]').map(function (l) { return String(l).slice(15); })
  .filter(function (l) { return /^(share|photo): /.test(l); }).slice(0, 8); } catch (e) {}
return { lines: a, sid: typeof _shareSid === 'string' ? _shareSid : null,
  kept: (typeof _shareKept === 'object' && _shareKept) ? Object.keys(_shareKept) : null,
  clearing: (typeof _shareClearing === 'object' && _shareClearing) ? Object.keys(_shareClearing) : null };
"""
# The photo goes through the page's own remove (web 20261113-1 keeps a pending photo in IndexedDB until it is sent or
# removed): set to null by hand, its kept copy would come back at a later launch and open the chat over the next step.
CLEAR_JS = r"""
if (typeof clearPendingImage === 'function') clearPendingImage(); else if (typeof pendingImage !== 'undefined') pendingImage = null;
var i = document.getElementById('coach-input'); if (i) _fillComposer('');
render();
return true;
"""
# The connect screen's starter link shows only with no programme: the programme set aside the same way (page memory),
# then put back as it was, the starter overlay closed.
NO_PROGRAMME_JS = r"""
window.__fpProbeRoutine = localStorage.getItem('kt_routine');
lsDel('kt_routine');
render();
return { had: window.__fpProbeRoutine !== null, now: !!getCustomRoutine() };
"""
STARTER_JS = r"""
return { overlay: !!document.getElementById('starterOverlay'), tab: (typeof currentTab !== 'undefined') ? currentTab : null };
"""
PROGRAMME_BACK_JS = r"""
if (typeof closeStarterIntake === 'function') closeStarterIntake();
// the stored text as it was; the page's read cache forgets the key as lsDel does
if (window.__fpProbeRoutine) { localStorage.setItem('kt_routine', window.__fpProbeRoutine); delete _lsCache['kt_routine']; _todayActMemo = null; }
window.__fpProbeRoutine = null;
render();
return { back: !!getCustomRoutine(), overlay: !!document.getElementById('starterOverlay') };
"""
# The probe's key again, over what the connect screen saved (restore takes it away again when the phone had none).
KEY_BACK_JS = r"""
localStorage.setItem('kt_apikey', args.probeKey);
render();
return { back: localStorage.getItem('kt_apikey') === args.probeKey };
"""


# ── the launches ─────────────────────────────────────────────────────────────────────────────────────────────────────

def scen_prepare(c):
    s = 'prepare'
    ev = c.launch(s, 'prepare', [[wait(600), js('snap', SNAP_JS, probeKey=PROBE_KEY), wait(800), state('prepared'), DONE]])
    r = first(ev, 'js', label='snap').get('result') or {}
    c.snap, c.key_kind = r.get('snap'), r.get('keyKind')
    c.check(s, 'what the container holds is kept to put back (%s values; the key\'s never read)' % r.get('values'),
            isinstance(c.snap, dict) and c.key_kind in ('none', 'probe', 'other'), {k: r.get(k) for k in ('values', 'keyKind', 'error')})
    c.rep.fact(s, 'page %s, room %s; key %s%s; %s; the native chat\'s device switch %s%s' % (
        r.get('build'), r.get('theme'), c.key_kind, ' (the probe\'s added)' if c.key_kind == 'none' else '',
        'a starter programme added' if r.get('programme') else 'its own programme', 'turned on' if r.get('nativeOff') else 'on',
        ('; a workout left under way put away until the end' if r.get('workout') else '')
        + ('; the programme, which only begins next Monday, begun this week until the end' if r.get('ahead') else '')))
    e = ev.state('prepared')
    if tab_root_up(e):
        return True
    st = (shellst(e).get('status') or {}).get('screens') or {}
    c.rep.fact(s, 'the root is %s (tabs %s, coachHome %s): About\'s Try again (TrovoShell reset) and the bar\'s switch on, then '
                  'launched again' % (root(e).get('kind'), json.dumps(st.get('tabs')), json.dumps(st.get('coachHome'))))
    ev = c.launch(s, 'retry', [[wait(600), js('retry', RETRY_JS), DONE]])
    c.rep.fact(s, 'Try again answered: %s' % json.dumps(first(ev, 'js', label='retry').get('result')))
    ev = c.launch(s, 'root', [[wait(800), state('root'), DONE]])
    e = ev.state('root')
    st = (shellst(e).get('status') or {}).get('screens') or {}
    return c.check(s, 'the tab root is up (the steps under test need it)', tab_root_up(e),
                   {'root': short(root(e), ('kind', 'fellBack')), 'tabs': st.get('tabs'), 'coachHome': st.get('coachHome')})


def scen_tapTab(c):
    s = 'tapTab'
    # a pause after each tap: a web tab's screen change is posted once the page has drawn it, and a newer run before that
    # takes the announcement over (VoiceOver hears the tab it ends on)
    ev = c.launch(s, 'tapTab', [[wait(800), state('start'), step('tapTab', tab='settings'), step('waitTab', tab='settings', ms=3000),
                                 wait(900), step('tapTab', tab='log'), step('waitTab', tab='log', ms=3000), wait(900),
                                 step('tapTab', tab='progress'), step('waitTab', tab='progress', ms=3000), wait(700), state('after'),
                                 step('tapTab', tab='nope'), wait(600), state('after nope'), DONE]])
    taps = ev.all('tapTab')
    good = [t for t in taps if t.get('tab') in ('settings', 'log', 'progress')]
    c.check(s, 'tapTab on three bar items: each activated by one tap run (UIKit\'s path: a finger on the item\'s control)',
            len(good) == 3 and all(t.get('activated') is True and len(t.get('runs') or []) == 1 and t['runs'][0].get('source') == 'tap'
                                   and t['runs'][0].get('to') == t.get('tab') and t.get('selected') == t.get('tab') and t.get('copies', 0) >= 1
                                   for t in good), [short(t, ('tab', 'activated', 'selected', 'copies', 'runs', 'error')) for t in good])
    c.check(s, 'tapTab moves the selection when it names another tab (again false), and the run carries seq, t0 and t1',
            any(t.get('again') is False and t['runs'][0].get('moved') is True for t in good if t.get('runs')), [t.get('again') for t in good])
    a = ev.state('after')
    c.check(s, 'the root and the page both say progress after it (selected, the page\'s currentTab, its seq seen)',
            root(a).get('selected') == 'progress' and page(a).get('tab') == 'progress' and page(a).get('seqSeen') == root(a).get('seq'),
            {'root': root(a).get('selected'), 'page': page(a).get('tab'), 'seqSeen': page(a).get('seqSeen'), 'seq': root(a).get('seq')})
    bad, an = first(ev, 'tapTab', tab='nope'), ev.state('after nope')
    c.check(s, 'tapTab on a tab that is not one: an error event, nothing tapped (no run, never a fallback to selectedIndex)',
            bad.get('activated') is False and str(bad.get('error', '')).startswith('no tab nope') and not runs_after(ev, bad)
            and root(an).get('seq') == root(a).get('seq') and root(an).get('selected') == 'progress',
            {'event': bad, 'runs after': runs_after(ev, bad), 'seq': (root(a).get('seq'), root(an).get('seq'))})
    fun = [e for e in ev.all('funnel') if e.get('source') == 'tap']
    c.check(s, 'a funnel event for each tap run, the same run the step reports', sorted(e.get('seq') for e in fun)
            == sorted(t['runs'][0].get('seq') for t in good if t.get('runs')), {'funnel': [short(e, ('seq', 'to')) for e in fun]})
    moved = [t['runs'][0]['seq'] for t in good if t.get('runs') and t['runs'][0].get('moved')]
    sc = [e for e in ev.all('screenChanged') if e.get('by') == 'root' and e.get('seq') in moved]
    # VoiceOver's target on Settings (build 65) and on Progress (build 66) is the iPhone's own screen where the tab is that,
    # else the page; on Log always the page
    start = root(ev.state('start'))
    aim = {t: 'native' if (start.get(t) or {}).get('mode') == 'native' else 'web' for t in ('settings', 'log', 'progress')}
    c.check(s, 'each tap that moved posts its screen change under its own run (screenChanged by root, why run: %s)'
            % ', '.join('%s the %s' % (t.capitalize(), {'native': 'native screen', 'web': 'web view'}[aim[t]]) for t in aim),
            moved and {e.get('seq') for e in sc} == set(moved)
            and all(e.get('why') == 'run' and e.get('target') == aim.get(e.get('selected')) for e in sc),
            [short(e, ('seq', 'why', 'target', 'selected')) for e in ev.all('screenChanged')])
    sel = intents(ev, 'tabs.select')
    c.check(s, 'the page hears each run once (one tabs.select a tap, done)', len(sel) == len(good) and all(r.get('outcome') == 'done' for r in sel),
            [short(r, ('seq', 'outcome', 'ms')) for r in sel])
    adopt = [e for e in ev.all('funnel') if e.get('atAdopt')]
    c.check(s, 'the runs made before the root was adopted are logged once, marked atAdopt (the first frame\'s initial run)',
            any(e.get('source') == 'initial' for e in adopt), [short(e, ('source', 'to', 'seq')) for e in adopt])


def scen_retapTab(c):
    s = 'retapTab'
    ev = c.launch(s, 'retapTab', [[wait(800), step('tapTab', tab='settings'), step('waitTab', tab='settings', ms=3000), wait(500),
                                   step('retapTab'), wait(600), state('after'), DONE]])
    rt = first(ev, 'retapTab')
    c.check(s, 'retapTab: the selected tab tapped again, one run that did not move (again)', rt.get('activated') is True
            and rt.get('again') is True and rt.get('tab') == 'settings' and len(rt.get('runs') or []) == 1
            and rt['runs'][0].get('moved') is False and rt['runs'][0].get('source') == 'tap', rt)
    a = ev.state('after')
    c.check(s, 'still on settings, the seq moved on by the re-tap', root(a).get('selected') == 'settings' and root(a).get('seq') == rt.get('seq'),
            short(root(a), ('selected', 'seq')))


def scen_stray(c):
    s = 'stray'
    ev = c.launch(s, 'stray', [[wait(800), step('tapTab', tab='log'), step('waitTab', tab='log', ms=3000), wait(400), state('before'),
                                step('stray', tab='progress'), step('waitTab', tab='progress', ms=3000), wait(500), state('after'),
                                step('stray', tab='nope'), DONE]])
    b, a = ev.state('before'), ev.state('after')
    st = first(ev, 'stray', tab='progress')
    c.check(s, 'stray: selectedIndex set behind the funnel is counted and redirected (one stray run to progress)',
            st.get('counted') == 1 and st.get('strays') == root(b).get('strays', -9) + 1 and len(st.get('runs') or []) == 1
            and st['runs'][0].get('source') == 'stray' and st['runs'][0].get('to') == 'progress' and st.get('selected') == 'progress', st)
    c.check(s, 'after it: the root counts the stray and the page shows progress', root(a).get('strays') == root(b).get('strays', -9) + 1
            and root(a).get('selected') == 'progress' and page(a).get('tab') == 'progress',
            {'before': root(b).get('strays'), 'after': root(a).get('strays'), 'page': page(a).get('tab')})
    bad = first(ev, 'stray', tab='nope')
    c.check(s, 'stray on a tab that is not one: an error event', str(bad.get('error', '')).startswith('no tab nope'), bad)


def scen_waitTab(c):
    s = 'waitTab'
    ev = c.launch(s, 'waitTab', [[wait(800), step('tapTab', tab='settings'), step('waitTab', tab='settings', ms=3000),
                                  step('waitTab', tab='log', ms=400), DONE]])
    w = ev.all('waitTab')
    c.check(s, 'waitTab: met for the selected tab, within its time', len(w) == 2 and w[0].get('met') is True and w[0].get('selected') == 'settings'
            and w[0].get('ms', 9e9) <= 3000, w[:1])
    c.check(s, 'waitTab: not met for another tab, at its deadline, naming the selection', len(w) == 2 and w[1].get('met') is False
            and w[1].get('ms', 0) >= 400 and w[1].get('selected') == 'settings', w[1:])


def scen_pageEvents(c):
    s = 'pageEvents'
    ev = c.launch(s, 'pageEvents', [[wait(800), step('tapTab', tab='log'), step('waitTab', tab='log', ms=3000), wait(500),
                                     js('select', "switchTab('progress'); return true;"), step('waitTab', tab='progress', ms=3000), wait(600),
                                     state('selected'), js('sheet', "openThemeSheet(); return true;"), wait(1200), state('sheet open'),
                                     step('tapTab', tab='log'), wait(600), state('tapped under the sheet'),
                                     js('close', "closeThemeSheet(); return true;"), wait(1200), state('sheet closed'), DONE]])
    sel = [e for e in ev.all('page') if e.get('method') == 'selectTab']
    c.check(s, 'the page\'s switchTab sends selectTab, logged as a page event with the shell\'s receipt time (recvT, recvWall)',
            any(e.get('tab') == 'progress' for e in sel), [short(e, ('tab', 'intent', 'recvT', 'recvWall')) for e in sel])
    pr = [e for e in ev.all('funnel') if e.get('source') == 'page' and e.get('to') == 'progress']
    c.check(s, 'its funnel run says page (with its intent)', len(pr) == 1 and 'intent' in pr[0], pr)
    sh = [e for e in ev.all('page') if e.get('method') == 'sheets']
    opens = [e.get('open') for e in sh]
    c.check(s, 'a sheet opened and closed: sheets {open: true} then {open: false}, each with its receipt time', True in opens and False in opens
            and opens.index(True) < len(opens) - 1 - opens[::-1].index(False), [short(e, ('open', 'recvT', 'recvWall')) for e in sh])
    so, sc = ev.state('sheet open'), ev.state('sheet closed')
    c.check(s, 'the reports follow it: the bar hidden and the root\'s sheetsOpen while it is open, the page counting the sheet; back after',
            (root(so).get('bar') or {}).get('hidden') is True and root(so).get('sheetsOpen') is True and (page(so).get('sheetsOpen') or 0) >= 1
            and (root(sc).get('bar') or {}).get('hidden') is False and root(sc).get('sheetsOpen') is False and page(sc).get('sheetsOpen') == 0,
            {'open': [(root(so).get('bar') or {}).get('hidden'), root(so).get('sheetsOpen'), page(so).get('sheetsOpen'), page(so).get('holds')],
             'closed': [(root(sc).get('bar') or {}).get('hidden'), root(sc).get('sheetsOpen'), page(sc).get('sheetsOpen'), page(sc).get('holds')]})
    # delta 17.4: no finger can tap a bar a sheet has hidden, so the step taps nothing (the lookup found the item: the
    # refusal is the hit test's, not the tab id's); the launch's first tapTab (log, before the sheet) is not this one
    ut = ev.state('tapped under the sheet')
    hb = next((e for e in ev.all('tapTab') if e.get('tab') == 'log' and e.get('t', -1) >= (so or {}).get('t', 9e9)), {})
    between = [e for e in runs_after(ev, ev.first('state', label='sheet open')) if e.get('t', 9e9) <= (ut or {}).get('t', -1)]
    c.check(s, 'tapTab while a sheet hides the bar: an error event (the bar is hidden), no run, the selection and seq unchanged',
            hb.get('activated') is False and str(hb.get('error', '')).startswith('the bar is hidden') and (hb.get('copies') or 0) >= 1
            and not between and root(ut).get('selected') == 'progress' and root(ut).get('seq') == root(so).get('seq'),
            {'event': hb, 'runs': between, 'selected': root(ut).get('selected'), 'seq': (root(so).get('seq'), root(ut).get('seq'))})


def scen_pressHub(c):
    s = 'pressHub'
    # Disconnect asks first: the page forwards its confirm, which fills the screen from the shell's window over the bar and
    # the hub (delta 17.4, 17.13): neither a tap on the bar nor a press on the hub gets through it; Cancel keeps the key
    # (the first press by a name wakes accessibility in the page's process, which then answers nothing for up to 2.7 s:
    # waited out before the press that asks it something)
    ev = c.launch(s, 'pressHub', [[wait(1500), state('hub'), step('press', label='No Such Control', where='hub'), wait(3500),
                                   step('press', label='Disconnect', where='hub'), step('waitCoach', label='confirm', until='confirm', ms=5000),
                                   wait(500), state('confirm'), step('tapTab', tab='log'), step('press', label='Open Chat', where='hub'),
                                   wait(300), state('under the confirm'), step('press', label='Cancel', where='overlay'), wait(1200),
                                   state('cancelled'),
                                   step('press', label='Open Chat', where='hub'), step('waitCoach', label='up', until='up', ms=6000),
                                   wait(1200), state('chat'), DONE]], args=['-devNav', 'coach'])
    h = ev.state('hub')
    home = (scr(h).get('screens') or {}).get('coachHome') or {}
    c.check(s, 'the native hub is up: the Coach tab NATIVE at the stack\'s root, its screen hosted in the stack',
            root(h).get('selected') == 'coach' and (root(h).get('coach') or {}).get('mode') == 'native' and stack(h).get('top') == 'coachHome'
            and stack(h).get('homeRoute') == 'hub' and home.get('host') == 'stack',
            {'coach': root(h).get('coach'), 'top': stack(h).get('top'), 'homeRoute': stack(h).get('homeRoute'), 'coachHome': home})
    ps = ev.all('press')
    bad = next((p for p in ps if p.get('control') == 'No Such Control'), {})
    c.check(s, 'press {where: hub} on a label no control has: an error event (error and why alike), nothing pressed',
            bad.get('pressed') is False and bad.get('matches') == 0 and bad.get('error') == bad.get('why')
            and str(bad.get('error', '')).startswith('no control named'), bad)
    dc = next((p for p in ps if p.get('control') == 'Disconnect'), {})
    asked = [r for r in intents(ev, 'coachHome.disconnect')]
    conf = [e for e in ev.all('page') if e.get('method') == 'confirm']
    c.check(s, 'press {where: hub} on Disconnect: pressed through its element; the page took coachHome.disconnect and forwarded its confirm',
            dc.get('pressed') is True and dc.get('via') == 'accessibility' and dc.get('matches') == 1 and len(asked) == 1
            and asked[0].get('outcome') == 'done' and (first(ev, 'waitCoach', label='confirm').get('met') is True) and len(conf) == 1,
            {'press': dc, 'disconnect': asked, 'confirm': [short(e, ('id', 'title')) for e in conf], 'wait': first(ev, 'waitCoach', label='confirm')})
    cf, uc = ev.state('confirm'), ev.state('under the confirm')
    tb = first(ev, 'tapTab', tab='log')
    between = [e for e in runs_after(ev, cf) if e.get('t', 9e9) <= (uc or {}).get('t', -1)]
    c.check(s, 'tapTab under the shell\'s confirm: an error event (a finger lands on the confirm over the bar), no run, Coach still selected',
            tb.get('activated') is False and str(tb.get('error', '')).startswith("a finger on log lands on the shell's confirm")
            and not between and root(uc).get('selected') == 'coach' and root(uc).get('seq') == root(cf).get('seq'),
            {'event': tb, 'runs': between, 'selected': root(uc).get('selected')})
    oc = [p for p in ps if p.get('control') == 'Open Chat']
    hp = oc[0] if oc else {}
    c.check(s, 'press {where: hub} under the shell\'s confirm: an error event, nothing pressed (the hub is covered)',
            len(oc) == 2 and hp.get('pressed') is False and hp.get('error') == "the hub is covered: the shell's confirm is open"
            and not [r for r in intents(ev, 'coachHome.openChat') if r.get('t', 9e9) < (uc or {}).get('t', -1)], hp)
    cn, ca = next((p for p in ps if p.get('control') == 'Cancel'), {}), ev.state('cancelled')
    c.check(s, 'press {label: Cancel, where: overlay}: the confirm answered no, the key kept (the hub, not the connect screen)',
            cn.get('pressed') is True and stack(ca).get('homeRoute') == 'hub' and root(ca).get('selected') == 'coach',
            {'press': cn, 'route': stack(ca).get('homeRoute')})
    ok = oc[-1] if oc else {}
    c.check(s, 'press {where: hub} on Open Chat: pressed through its accessibility element, one match', ok.get('pressed') is True
            and ok.get('via') == 'accessibility' and ok.get('matches') == 1 and ok.get('where') == 'hub', ok)
    oc = intents(ev, 'coachHome.openChat')
    ch = ev.state('chat')
    c.check(s, 'the page took coachHome.openChat once and the chat is pushed over the hub (host stack)', len(oc) == 1
            and oc[0].get('outcome') == 'done' and chat(ch).get('host') == 'stack' and (root(ch).get('coach') or {}).get('depth') == 2,
            {'openChat': oc, 'chat': short(chat(ch), ('host', 'presented')), 'coach': root(ch).get('coach')})


def tab_wrong(offered, tab, native):
    """Why a tab is not whose it should be ('' when it is): the binary's flag offers it (`offered`, None when no flag was
    read), so it is the iPhone's own; else the page's."""
    if not isinstance(offered, list):
        return 'the flag was not read'
    return '' if (tab in offered) == native else 'offered, and the tab is the page\'s' if tab in offered else 'native, and not offered'


def whose_tab(c, s, st, tab, native):
    """The tab is native exactly when the flag offers it (the checks that follow need it native)."""
    offered = (page(st).get('flag') or {}).get('screens')
    c.check(s, 'the %s tab is the iPhone\'s own where the binary offers it' % tab.capitalize(), tab_wrong(offered, tab, native) == '',
            {'why': tab_wrong(offered, tab, native), 'offered': offered})
    return native


LOG_FROM = 67   # the first build whose binary has the native Log


def app_build(app):
    """The app's build number (its Info.plist's CFBundleVersion, which tests/native-shell.sh hands native-shell.py as
    --shell); None when it cannot be read or is no whole number."""
    try:
        with open(os.path.join(app, 'Info.plist'), 'rb') as f:
            return int(str(plistlib.load(f).get('CFBundleVersion')))
    except (OSError, ValueError, plistlib.InvalidFileException):
        return None


TAB_FROM = {'settings': 65, 'progress': 66, 'log': LOG_FROM}   # the first build whose binary has each native tab


def tab_owed(tab, build, native):
    """Why a tab that is the page's should be the iPhone's own ('' when it need not be). This tool runs on a tab root of
    iOS 26 or later with every piece on (-fpOffline: the compiled policy), where a binary hosts each tab it has itself:
    Settings from build 65, Progress from 66, the Log from 67. A flag that does not offer one there (the page's switch
    off, a verdict, a breaker, a piece the binary lost) left every check of that native tab unrun, and the launch
    passed. A build before the tab's first keeps the page's; an app whose build number cannot be read fails too,
    saying so."""
    if native:
        return ''
    if build is None:
        return 'the app\'s build number could not be read'
    return 'build %d has the native %s (from %d), and the tab is the page\'s' % (build, tab.capitalize(), TAB_FROM[tab]) if build >= TAB_FROM[tab] else ''


def log_owed(build, native):
    return tab_owed('log', build, native)


def owes(c, s, st, tab, native, mode):
    """The check of tab_owed for one launch: a tab that is the page's on a build that has the native one fails here."""
    build = app_build(c.opts.app)
    c.check(s, 'the %s tab is the iPhone\'s own on a build that has the native %s (%d or later; this tool runs on a tab root of iOS 26+ with every piece on)'
            % (tab.capitalize(), tab.capitalize(), TAB_FROM[tab]), tab_owed(tab, build, native) == '',
            {'why': tab_owed(tab, build, native), 'build': build, 'mode': mode, 'offered': (page(st).get('flag') or {}).get('screens')})


def scen_settings(c):
    s = 'settings'
    steps = [step('settings.press', id='name'), step('settings.back'), step('settings.retap')]
    ev = c.launch(s, 'settings', [[wait(1200), step('tapTab', tab='log'), step('waitTab', tab='log', ms=3000), wait(400), *steps,
                                   step('tapTab', tab='settings'), step('waitTab', tab='settings', ms=3000), wait(900), state('list'), DONE]])
    names = ('settings.press', 'settings.back', 'settings.retap')
    st = ev.state('list')
    se = (st or {}).get('settings') or {}
    native = se.get('mode') == 'native'
    c.rep.fact(s, 'the Settings tab is %s, %d rows' % ('native' if native else "the page's", len(se.get('rows') or [])))
    want = 'Settings is not on screen: log' if native else 'no native Settings'
    errs = [first(ev, n) for n in names]
    c.check(s, 'the three steps while the owner sees no native list (%s): error events, nothing done' % want,
            all(e.get('ok') is False and str(e.get('error', '')).startswith(want) for e in errs)
            and not [r for r in intents(ev) if str(r.get('name', '')).startswith('settings.') and r.get('name') != 'settings.snapshot'], errs)
    c.check(s, 'the state says whose the tab is, as the root does, with no visit and no page open',
            se.get('mode') == (root(st).get('settings') or {}).get('mode') and se.get('visit') is False and se.get('path') == [], se)
    owes(c, s, st, 'settings', native, se.get('mode'))
    if not whose_tab(c, s, st, 'settings', native):
        return
    c.check(s, 'the native list has the name card and rows of the page\'s own (kind web)',
            {'nav', 'web'} <= {r.get('kind') for r in se.get('rows') or []}, se.get('rows'))
    card = next((r['id'] for r in se.get('rows') or [] if r.get('title') == '(the name card)'), 'name')
    sheet = next((r['id'] for r in se.get('rows') or [] if r.get('kind') == 'web'), '')
    ev = c.launch(s, 'settingsNative', [[wait(1200), step('tapTab', tab='settings'), step('waitTab', tab='settings', ms=3000), wait(900),
                                         step('settings.press', id='no.such.row'), step('settings.press', id=card), wait(1200), state('page'),
                                         step('settings.back'), wait(1200), state('back'),
                                         step('settings.press', id=card), wait(1200), step('settings.retap'), wait(1200), state('retapped'),
                                         step('settings.press', id=sheet), wait(1500), state('visit'), *steps[1:],
                                         js('close', "document.dispatchEvent(new KeyboardEvent('keydown', {key:'Escape', bubbles:true})); return true;"),
                                         wait(1500), state('closed'), DONE]])
    def se_(n):
        return (ev.state(n) or {}).get('settings') or {}
    c.check(s, 'a row no model has: an error event', str(first(ev, 'settings.press', id='no.such.row').get('error', '')).startswith('no row'),
            first(ev, 'settings.press', id='no.such.row'))
    c.check(s, 'the name card opens its page; settings.back closes it', len(se_('page').get('path') or []) == 1 and se_('back').get('path') == [],
            [se_('page').get('path'), se_('back').get('path')])
    c.check(s, 'settings.retap from an open page: back at the list, the tab tapped once', se_('retapped').get('path') == []
            and first(ev, 'settings.retap').get('ok') is True, [se_('retapped').get('path'), first(ev, 'settings.retap')])
    v, b = ev.state('visit'), root(ev.state('visit'))
    c.check(s, 'a row of the page\'s: its sheet over the native list (a visit), the bar down, the web view shown', se_('visit').get('visit') is True
            and (b.get('bar') or {}).get('hidden') is True and (b.get('web') or {}).get('hidden') is False and (page(v).get('sheetsOpen') or 0) >= 1,
            {'settings': short(se_('visit'), ('mode', 'visit', 'path')), 'bar': (b.get('bar') or {}).get('hidden'), 'web': b.get('web')})
    under = [e for n in names[1:] for e in ev.all(n)[-1:]]
    c.check(s, 'the steps under it: error events', all(str(e.get('error', '')).startswith('Settings is covered') for e in under), under)
    d = root(ev.state('closed'))
    c.check(s, 'the sheet closed: the visit over, the bar back, the page hidden again', se_('closed').get('visit') is False
            and (d.get('bar') or {}).get('hidden') is False and (d.get('web') or {}).get('hidden') is True,
            {'settings': short(se_('closed'), ('mode', 'visit')), 'bar': (d.get('bar') or {}).get('hidden'), 'web': d.get('web')})


# Progress' own logs, two and nine days back (put back at the end with everything else): a lift with a page, a day with a card.
PROGRESS_JS = r"""
var d = function (n) { return addDays(todayISO(), -n); };
var lift = function (id, n) { return { id: id, date: d(n), type: 'Push', week: 1, note: '', prs: [],
  exercises: [{ name: 'Bench Press', sets: 2, reps: [6, 6], weight: 140 + n, weightLog: [140 + n, 140 + n], rpe: 8 }] }; };
var ok = lsSet('kt_sessions', [lift(1700000000002, 2), lift(1700000000001, 9)]) !== false;
if (typeof recomputePRs === 'function') recomputePRs();
render(); return { ok: ok };
"""


def scen_progress(c):
    s = 'progress'
    steps = [step('progress.press', id='week'), step('progress.scroll', to='end'), step('progress.back'), step('progress.retap'),
             step('progress.close'), step('progress.wait', ms=300)]
    names = [x['op'] for x in steps]
    ev = c.launch(s, 'progress', [[wait(1200), js('logs', PROGRESS_JS), step('tapTab', tab='log'), step('waitTab', tab='log', ms=3000), wait(400), *steps,
                                   step('watchTabs', ms=1500), step('tapTab', tab='progress'), step('progress.wait', ms=5000), wait(1500), state('main'), DONE]])
    st = ev.state('main')
    pr = (st or {}).get('progress') or {}
    native = pr.get('mode') == 'native'
    c.rep.fact(s, 'the Progress tab is %s, %d blocks, %d controls' % ('native' if native else "the page's", len(pr.get('blocks') or []), len(pr.get('controls') or [])))
    want = 'Progress is not on screen: log' if native else 'no native Progress'
    errs = [first(ev, n) for n in names]
    c.check(s, 'the six steps while the owner sees no native Progress (%s): error events, nothing done' % want,
            all(e.get('ok') is False and str(e.get('error', '')).startswith(want) for e in errs)
            and not [r for r in intents(ev) if str(r.get('name', '')).startswith('progress.') and r.get('name') not in ('progress.snapshot', 'progress.read')], errs)
    c.check(s, 'the state says whose the tab is, as the root does, with no visit, page or card open',
            pr.get('mode') == (root(st).get('progress') or {}).get('mode') and (pr.get('visit'), pr.get('path'), pr.get('card')) == (False, [], None), pr)
    seen = [short(e, ('tab', 'native', 'page', 'ground', 'bar')) for e in ev.all('tabs')]
    # the Log is the iPhone's own from build 67: the tab watched first is then native too, the page gone under it
    lognative = (root(st).get('log') or {}).get('mode') == 'native'
    whose_tab(c, s, st, 'log', lognative)
    faces = {True: 'native, the page gone', False: 'the page on its ground'}
    c.check(s, 'watchTabs says what is in front at each change: Log %s, then Progress %s, the bar up all along' % (faces[lognative], faces[native]), len(seen) >= 2
            and seen[0] == {'tab': 'log', 'native': lognative, 'page': not lognative, 'ground': not lognative, 'bar': True}
            and seen[-1] == {'tab': 'progress', 'native': native, 'page': not native, 'ground': not native, 'bar': True} and all(x['bar'] for x in seen), seen)
    owes(c, s, st, 'progress', native, pr.get('mode'))
    if not whose_tab(c, s, st, 'progress', native):
        return
    c.check(s, 'progress.wait ends once the screen is drawn; the main screen has its month, and rows that open pages',
            ev.all('progress.wait')[-1].get('ok') is True and 'month' in pr.get('blocks', []) and {'lift:#1', 'week', 'day:#1'} <= set(pr.get('controls') or []),
            {'wait': ev.all('progress.wait')[-1:], 'blocks': pr.get('blocks'), 'controls': pr.get('controls')})
    ev = c.launch(s, 'progressNative', [[wait(1200), step('tapTab', tab='progress'), step('progress.wait', ms=5000),
                                         step('progress.press', id='lift:No Such Lift'), step('progress.back'),
                                         step('progress.scroll', to='end'), wait(300), state('end'),
                                         step('progress.press', id='week'), step('progress.wait', path=['week'], ms=5000), wait(300), state('page'),
                                         step('progress.wait', path=[], ms=300), step('progress.back'), step('progress.wait', path=[], ms=5000), state('back'),
                                         step('progress.press', id='lift:#1'), step('progress.wait', path=['lift'], ms=5000), step('progress.retap'),
                                         step('progress.wait', path=[], ms=5000), state('retapped'), step('progress.close'),
                                         step('progress.press', id='day:#1'), step('progress.wait', path=['day'], ms=5000), wait(500), state('card'),
                                         step('progress.back'), step('progress.close'), step('progress.wait', path=[], ms=5000), wait(300), state('put away'), DONE]])
    def pr_(n):
        return (ev.state(n) or {}).get('progress') or {}
    pressed, backs, waits = ev.all('progress.press'), ev.all('progress.back'), ev.all('progress.wait')
    c.check(s, 'an id nothing on the screen sends: an error event with what could be pressed, the name it carried left out',
            pressed[:1] and pressed[0].get('ok') is False and pressed[0].get('id') == 'lift:' and 'week' in (pressed[0].get('controls') or []), pressed[:1])
    c.check(s, 'progress.back with no page open: an error event', backs[:1] and str(backs[0].get('error', '')).startswith('no page open'), backs[:1])
    c.check(s, 'progress.scroll moves the screen on top, and its place is kept under a page', (pr_('end').get('y') or 0) > 50
            and first(ev, 'progress.scroll').get('y') == pr_('end').get('y') == pr_('back').get('y'), [first(ev, 'progress.scroll').get('y'), pr_('end').get('y'), pr_('back').get('y')])
    c.check(s, 'progress.press opens the page its row names; progress.wait with the pages open ends then, and with others not',
            [w.get('ok') for w in waits] == [True, True, False, True, True, True, True, True] and pr_('page').get('path') == ['week'] and pr_('back').get('path') == [],
            {'waits': waits, 'path': [pr_('page').get('path'), pr_('back').get('path')]})
    c.check(s, 'progress.retap from an open page: back at the main screen, the tab tapped once', pr_('retapped').get('path') == []
            and first(ev, 'progress.retap').get('ok') is True and len(first(ev, 'progress.retap').get('runs') or []) == 1, [pr_('retapped').get('path'), first(ev, 'progress.retap')])
    closes, bars = ev.all('progress.close'), [(root(ev.state(n)).get('bar') or {}).get('hidden') for n in ('retapped', 'card', 'put away')]
    c.check(s, 'a day: its card over the main screen with the bar down, nothing under it to press back; progress.close puts it away, and with none up is an error',
            pr_('card').get('card') == 'day' and pr_('card').get('path') == [] and 'log' in pr_('card').get('blocks', []) and bars == [False, True, False]
            and str(backs[-1].get('error', '')).startswith('a card is over it') and pr_('put away').get('card') is None and [x.get('ok') for x in closes] == [False, True],
            {'card': pr_('card'), 'bar hidden': bars, 'back': backs[-1:], 'closes': closes})


# What a press on the Log could send to the page as work: none may go for a press that only turns the glass.
LOG_PRESSES = ('log.act', 'log.open', 'log.save', 'log.share')


def log_row(controls):
    """A row of the Log's main screen that opens one of its pages, and the page's word: the week's once the programme has
    begun, else the first workout's; (None, None) where the screen has neither."""
    for row in ('thisweek', 'workout:#1'):
        if row in (controls or []):
            return row, row.split(':')[0]
    return None, None


def scen_log(c):
    s = 'log'
    steps = [step('log.press', id='place:#1'), step('log.scroll', to='end'), step('log.back'), step('log.retap'), step('log.close'), step('log.wait', ms=300)]
    names = [x['op'] for x in steps]
    ev = c.launch(s, 'log', [[wait(1200), step('tapTab', tab='progress'), step('waitTab', tab='progress', ms=3000), wait(400), *steps,
                              step('tapTab', tab='log'), step('log.wait', ms=5000), wait(600), state('main'),
                              step('log.press', id='lift:No Such Lift'), step('log.back'), step('log.close'), DONE]])
    st = ev.state('main')
    lg = (st or {}).get('log') or {}
    native = lg.get('mode') == 'native'
    c.rep.fact(s, 'the Log tab is %s, %d blocks, %d controls' % ('native' if native else "the page's", len(lg.get('blocks') or []), len(lg.get('controls') or [])))
    want = 'Log is not on screen: progress' if native else 'no native Log'
    errs = [first(ev, n) for n in names]
    c.check(s, 'the six steps while the owner sees no native Log (%s): error events, nothing done' % want,
            all(e.get('ok') is False and str(e.get('error', '')).startswith(want) for e in errs)
            and not [r for r in intents(ev) if r.get('name') in LOG_PRESSES], errs)
    c.check(s, 'the state says whose the tab is, as the root does, with no visit, page, card or form, and where its glass is (a place, on today)',
            lg.get('mode') == (root(st).get('log') or {}).get('mode') and (lg.get('visit'), lg.get('path'), lg.get('card'), lg.get('form')) == (False, [], None, None)
            and (not native or (type(lg.get('place')) is str and lg.get('day') == 'today')), lg)
    build = app_build(c.opts.app)
    c.check(s, 'the Log tab is the iPhone\'s own on a build that has the native Log (67 or later; this tool runs on a tab root of iOS 26+ with every piece on)',
            log_owed(build, native) == '', {'why': log_owed(build, native), 'build': build, 'mode': lg.get('mode'), 'offered': (page(st).get('flag') or {}).get('screens')})
    if not whose_tab(c, s, st, 'log', native):
        return
    pressed, backs, waits, closes = ev.all('log.press'), ev.all('log.back'), ev.all('log.wait'), ev.all('log.close')
    row, word = log_row(lg.get('controls'))
    c.check(s, 'log.wait ends once the screen is drawn; the main screen has its places, the week\'s seven days and a row that opens a page',
            [w.get('ok') for w in waits] == [False, True] and {'place:#1', 'place:#2', 'strip:#1', 'strip:#7'} <= set(lg.get('controls') or []) and row is not None,
            {'waits': waits, 'blocks': lg.get('blocks'), 'controls': lg.get('controls')})
    c.check(s, 'an id nothing on the screen sends: an error event with what could be pressed, the name it carried left out',
            pressed[1:2] and pressed[1].get('ok') is False and pressed[1].get('id') == 'lift:' and 'place:#1' in (pressed[1].get('controls') or []), pressed[1:2])
    c.check(s, 'log.back with no page open and log.close with no card up: error events', len(backs) == 2 and str(backs[1].get('error', '')).startswith('no page open')
            and len(closes) == 2 and closes[1].get('ok') is False, {'backs': backs[1:], 'closes': closes[1:]})
    if row is None:
        return
    ev = c.launch(s, 'logNative', [[wait(1200), step('log.wait', ms=5000), step('log.press', id=row), step('log.wait', path=[word], ms=5000), wait(300), state('page'),
                                    step('log.wait', path=[], ms=300), step('log.back'), step('log.wait', path=[], ms=5000), state('back'),
                                    step('log.press', id=row), step('log.wait', path=[word], ms=5000), step('log.retap'), step('log.wait', path=[], ms=5000), state('retapped'),
                                    step('log.press', id='place:#2'), step('log.wait', path=[], ms=5000), wait(300), state('place'),
                                    step('log.press', id='place:#1'), step('log.wait', path=[], ms=5000), DONE]])
    def lg_(n):
        return (ev.state(n) or {}).get('log') or {}
    waits, backs = ev.all('log.wait'), ev.all('log.back')
    c.check(s, 'log.press opens the page its row names (%s); log.wait with the pages open ends then, and with others not; log.back closes it' % row,
            [w.get('ok') for w in waits] == [True, True, False, True, True, True, True, True] and lg_('page').get('path') == [word]
            and lg_('back').get('path') == [] and [b.get('ok') for b in backs] == [True], {'waits': waits, 'path': [lg_('page').get('path'), lg_('back').get('path')], 'backs': backs})
    c.check(s, 'log.retap from an open page: back at the main screen, the tab tapped once', lg_('retapped').get('path') == []
            and first(ev, 'log.retap').get('ok') is True and len(first(ev, 'log.retap').get('runs') or []) == 1, [lg_('retapped').get('path'), first(ev, 'log.retap')])
    c.check(s, 'a place pressed: the glass on another place, off the week\'s days, the main screen still (no page), and no act sent for any press of this launch',
            type(lg_('place').get('place')) is str and lg_('place').get('place') != lg.get('place') and lg_('place').get('day') == 'none'
            and lg_('place').get('path') == [] and not [r for r in intents(ev) if r.get('name') in LOG_PRESSES],
            {'main': short(lg, ('place', 'day')), 'place': short(lg_('place'), ('place', 'day', 'path')), 'acts': [r.get('name') for r in intents(ev) if r.get('name') in LOG_PRESSES]})


PROGRAMME_FROM = 69   # the first build whose binary has the native programme
NO_PAGE = 'no page of the programme is on the glass'
# The launch's own programme, begun this week, exercises on each of its days: the phone's can be one that another tool left (tab-glass's ninth
# launch empties the day two days on, and the page opens on the next one to come: on that one, iOS 26.5, 30 Dec 2026). Week 1, whatever week the
# phone's own is in: a week gone by is read, not changed, so week 2 let nothing be typed on a phone in week 3 (29 Dec). `restore` puts the phone's back.
OWN_PLAN_JS = r"""
setCustomRoutine(buildStarterRoutine({goal: 'muscle', days: 3, runs: 0, equip: 'full', exp: 1})); _startProgramme(); _setWeek(1, getMondayISO()); render();
return getCustomRoutine().weeks.length;
"""


def scen_programme(c):
    s = 'programme'
    press = lambda what, **kw: step('programme.press', what=what, **kw)
    stands = lambda **kw: step('programme.wait', ms=8000, **kw)
    steps = [press('week', n=1), step('programme.step', field='load', way=1), step('programme.type', field='load', value='100'), step('programme.look', value='row'), step('programme.away'),
             step('programme.wait', ms=300)]
    ev = c.launch(s, 'programme', [[wait(1200), js('a programme of its own', OWN_PLAN_JS), wait(300), step('tapTab', tab='settings'), step('settings.wait', path=[], ms=5000), wait(300), state('before'), *steps,
                                    step('settings.press', id='programme.routines'), stands(kind='plan'), state('plan'),
                                    press('week', n=2), stands(week=2), state('another week'), press('week', n=2), press('tap', id='nothing'), press('close'),
                                    press('lift', i=0), stands(sheet='lift'), state('sheet'), press('week', n=1), step('programme.step', field='sets', way=1), state('typed'),
                                    press('close'), stands(week=2), state('put away'), step('programme.wait', sheet='lift', ms=300),
                                    step('settings.back'), wait(1000), state('back'), DONE]])
    pg = lambda n: (ev.state(n) or {}).get('programme') or {}
    before, offered = ev.state('before'), (page(ev.state('before')).get('flag') or {}).get('screens') or []
    build = app_build(c.opts.app)
    c.rep.fact(s, 'the programme is %s; %s days in week %s' % ('offered' if 'programme' in offered else 'the page\'s own', len(pg('plan').get('days') or []), pg('plan').get('week')))
    c.check(s, 'with no page of it on the glass the state holds none, and its six steps are error events that do nothing', (before or {}).get('programme') is None
            and all((first(ev, x['op']) or {}).get('ok') is False and (first(ev, x['op']) or {}).get('error') == NO_PAGE for x in steps), [first(ev, x['op']) for x in steps])
    c.check(s, 'the programme is the iPhone\'s own on a build that has it (%d or later)' % PROGRAMME_FROM, 'programme' in offered or (build is not None and build < PROGRAMME_FROM),
            {'offered': offered, 'build': build})
    if 'programme' not in offered:
        return
    p, w, sh, ty, aw = pg('plan'), pg('another week'), pg('sheet'), pg('typed'), pg('put away')
    waits, presses = ev.all('programme.wait'), ev.all('programme.press')
    c.check(s, 'its page opened from Settings\' row: read, on the week the programme is in, its exercises and days there, no sheet', p.get('kind') == 'plan' and p.get('read') is True
            and p.get('week') == p.get('now') and (p.get('rows') or 0) > 0 and len(p.get('days') or []) > 0 and (p.get('top'), p.get('sheet'), p.get('pages')) == (None, None, 1)
            and ((ev.state('plan') or {}).get('settings') or {}).get('path') == ['pg'], p)
    c.check(s, 'programme.wait ends once that stands which it was given, and not before', [x.get('ok') for x in waits] == [False, True, True, True, True, False]
            and waits[-1:] and waits[-1].get('error') == 'no sheet is up', waits)
    c.check(s, 'another week pressed counts, the same one again does not; an id that nothing has names what could be pressed; nothing on a sheet can be pressed with none up',
            w.get('week') == 2 and w.get('now') == p.get('now') and [x.get('counted') for x in presses[1:3]] == [True, False] and presses[3:4] and presses[3].get('ok') is False
            and all(t in str(presses[3].get('error')) for t in w.get('taps') or ['?']) and presses[4:5] and presses[4].get('error') == 'no sheet is up', presses[1:5])
    c.check(s, 'an exercise pressed: its sheet up over the page; the page under it takes no press; a stepper counts and the state says that something was typed',
            presses[5:6] and presses[5].get('counted') is True and (sh.get('top'), sh.get('sheet'), sh.get('lift')) == ('lift', 'up', 'open') and presses[6:7] and presses[6].get('error') == 'a sheet is over it'
            and (ev.all('programme.step') + [{}])[1].get('counted') is True and ty.get('lift') == 'typed', {'presses': presses[5:7], 'sheet': short(sh, ('top', 'sheet', 'lift')), 'typed': ty.get('lift')})
    c.check(s, 'its close: the sheet gone, the page as it stood, and nothing sent to be saved in this whole launch', (aw.get('top'), aw.get('sheet'), aw.get('week')) == (None, None, 2)
            and not [r for r in intents(ev) if r.get('name') in ('programme.act', 'programme.open')], {'state': short(aw, ('top', 'sheet', 'week')), 'sent': [r.get('name') for r in intents(ev)]})
    c.check(s, 'after Back no page of it is on the glass', (ev.state('back') or {}).get('programme') is None and ((ev.state('back') or {}).get('settings') or {}).get('path') == [], (ev.state('back') or {}).get('programme'))


def scen_navPop(c):
    s = 'navPop'
    ev = c.launch(s, 'navPop', [[step('waitCoach', label='up', until='up', ms=8000), wait(1500), state('pushed'), step('navPop'),
                                 step('waitCoach', label='down', until='down', ms=5000), wait(1000), state('popped'), step('navPop'), DONE]],
                  args=['-devNav', 'coach/chat'])
    p, q = ev.state('pushed'), ev.state('popped')
    co = root(p).get('coach') or {}
    c.check(s, 'the chat pushed over the hub: depth 2, pushed, the chat\'s host the stack, iOS 26\'s content pop off while attached',
            co.get('mode') == 'native' and co.get('pushed') is True and co.get('depth') == 2 and chat(p).get('host') == 'stack'
            and stack(p).get('contentPop') is False, {'coach': co, 'host': chat(p).get('host'), 'contentPop': stack(p).get('contentPop')})
    n = ev.all('navPop')
    c.check(s, 'navPop: the finished interactive pop began through the latch (from depth 2)', len(n) == 2 and n[0].get('started') is True
            and n[0].get('depthBefore') == 2, n[:1])
    c.check(s, 'the hub on top again, the chat down, the page heard coach.back', (root(q).get('coach') or {}).get('depth') == 1
            and stack(q).get('top') == 'coachHome' and 'coach' not in (scr(q).get('up') or [])
            and [r.get('outcome') for r in intents(ev, 'coach.back')] == ['done'],
            {'coach': root(q).get('coach'), 'top': stack(q).get('top'), 'up': scr(q).get('up'), 'back': intents(ev, 'coach.back')})
    c.check(s, 'navPop with nothing pushed: an error event (no pop)', len(n) == 2 and n[1].get('started') is False and 'error' in n[1], n[1:])


def scen_back(c):
    s = 'back'
    ev = c.launch(s, 'back', [[step('waitCoach', label='up', until='up', ms=8000), wait(1200), state('pushed'), step('back'),
                               step('waitCoach', label='down', until='down', ms=5000), wait(800), state('back'),
                               step('press', label='Open Chat', where='hub'), step('waitCoach', label='up again', until='up', ms=6000),
                               wait(1200), step('press', label='Back'), step('waitCoach', label='down again', until='down', ms=5000),
                               wait(600), state('back2'), DONE]], args=['-devNav', 'coach/chat'])
    b = ev.state('back')
    c.check(s, 'back: the pushed chat\'s Back; the chat down, the hub on top, coach.back done', ev.first('back') is not None
            and 'coach' not in (scr(b).get('up') or []) and stack(b).get('top') == 'coachHome' and (root(b).get('coach') or {}).get('depth') == 1
            and (intents(ev, 'coach.back') or [{}])[0].get('outcome') == 'done',
            {'up': scr(b).get('up'), 'top': stack(b).get('top'), 'back': intents(ev, 'coach.back')})
    pb = next((p for p in ev.all('press') if p.get('label') == 'Back' or p.get('control') == 'Back'), {})
    c.check(s, 'the pushed chat has exactly one control named Back, pressed through it', pb.get('pressed') is True
            and pb.get('via') == 'accessibility' and pb.get('matches') == 1, pb)
    c.check(s, 'the chat down again after it', 'coach' not in (scr(ev.state('back2')).get('up') or []), scr(ev.state('back2')).get('up'))


def scen_setup(c):
    s = 'setup'
    # The hub's Build My Programme (the programme set aside inside the page, as typeKey's starter step does): setup's chat
    # pushed with Cancel and no Back (T15 item 1, "none in setup"); its first turn goes to the closed loopback port. Over
    # an earlier chat the page asks first (Start). `press {label: Back}` falls back to the chat model's Back when no
    # control has the name, so the proof is its matches (0) and its via (model, never accessibility); the page refuses
    # that coach.back in setup (intake) and the shell puts the chat up again. Cancel then asks to stop setup (Stop setup).
    ev = c.launch(s, 'setup', [[wait(1500), js('no programme', NO_PROGRAMME_JS), wait(1500), state('hub'),
                                step('press', label='Build My Programme', where='hub'), step('waitCoach', label='ask', until='confirm', ms=2500),
                                step('press', label='Start', where='overlay'), step('waitCoach', label='up', until='up', ms=8000),
                                step('waitCoach', label='settled', until='idle', ms=10000), wait(1000),
                                js('intake', "return { intake: intakeMode };"), state('setup'),
                                step('press', label='Back'), wait(1500), step('waitCoach', label='up again', until='up', ms=6000), wait(800),
                                state('after back'), step('press', label='Cancel'), step('waitCoach', label='stop?', until='confirm', ms=5000),
                                step('press', label='Stop setup', where='overlay'), wait(1500), js('ended', "return { intake: intakeMode };"),
                                state('stopped'), js('programme back', PROGRAMME_BACK_JS), wait(800), DONE]],
                  args=['-devNav', 'coach', '-fpApiBase', LOOPBACK], timeout=200)
    h = ev.state('hub')
    c.check(s, 'with no programme the hub offers Build My Programme (the hub route, the programme set aside)',
            stack(h).get('homeRoute') == 'hub' and (first(ev, 'js', label='no programme').get('result') or {}).get('now') is False,
            {'route': stack(h).get('homeRoute'), 'js': first(ev, 'js', label='no programme').get('result')})
    ps = ev.all('press')
    bp = next((p for p in ps if p.get('control') == 'Build My Programme'), {})
    si = intents(ev, 'coachHome.startIntake')
    st = ev.state('setup')
    c.check(s, 'press {where: hub} on Build My Programme: the page took coachHome.startIntake; setup\'s chat pushed over the hub',
            bp.get('pressed') is True and bp.get('via') == 'accessibility' and len(si) == 1 and si[0].get('outcome') == 'done'
            and (first(ev, 'js', label='intake').get('result') or {}).get('intake') is True and 'coach' in (scr(st).get('up') or [])
            and chat(st).get('host') == 'stack',
            {'press': bp, 'startIntake': si, 'intake': first(ev, 'js', label='intake').get('result'), 'up': scr(st).get('up')})
    back = next((p for p in ps if p.get('label') == 'Back' or p.get('control') == 'Back'), {})
    c.check(s, 'setup\'s chat has no control named Back: the press found none (matches 0) and only the model\'s fallback went (via model)',
            back.get('matches') == 0 and back.get('via') == 'model', back)
    cb = intents(ev, 'coach.back')
    ab = ev.state('after back')
    c.check(s, 'the page refused that Back in setup (coach.back: intake) and the chat is up again, still in setup',
            len(cb) == 1 and 'intake' in str(cb[0].get('outcome')) and 'coach' in (scr(ab).get('up') or [])
            and first(ev, 'waitCoach', label='up again').get('met') is True,
            {'coach.back': cb, 'up': scr(ab).get('up'), 'wait': first(ev, 'waitCoach', label='up again')})
    cn = next((p for p in ps if p.get('control') == 'Cancel'), {})
    stop = next((p for p in ps if p.get('control') == 'Stop setup'), {})
    c.check(s, 'setup\'s Cancel: one control of that name, pressed through it; the page asked to stop setup and the answer ended it',
            cn.get('pressed') is True and cn.get('via') == 'accessibility' and cn.get('matches') == 1
            and [r.get('outcome') for r in intents(ev, 'coach.cancelIntake')] == ['done'] and stop.get('pressed') is True
            and (first(ev, 'js', label='ended').get('result') or {}).get('intake') is False,
            {'cancel': cn, 'cancelIntake': intents(ev, 'coach.cancelIntake'), 'stop': stop, 'ended': first(ev, 'js', label='ended').get('result')})
    pb = first(ev, 'js', label='programme back').get('result') or {}
    c.check(s, 'the programme put back inside the page', pb.get('back') is True, pb)


def scen_edgeBack(c):
    s = 'edgeBack'
    ev = c.launch(s, 'edgeBack', [[step('waitCoach', label='up', until='up', ms=8000), wait(1200),
                                   step('edgeBack', progress=0.3, finish=False), wait(1200), state('held'),
                                   step('edgeBack', progress=0.8, finish=True), step('waitCoach', label='down', until='down', ms=5000),
                                   wait(800), state('popped'), DONE]], args=['-devNav', 'coach/chat'])
    e = ev.all('edgeBack')
    h, p = ev.state('held'), ev.state('popped')
    c.check(s, 'edgeBack let go early: started, the chat stays pushed', len(e) == 2 and e[0].get('started') is True and e[0].get('finish') is False
            and (root(h).get('coach') or {}).get('depth') == 2 and 'coach' in (scr(h).get('up') or []), {'event': e[:1], 'coach': root(h).get('coach')})
    c.check(s, 'edgeBack carried through: started, the chat popped to the hub', len(e) == 2 and e[1].get('started') is True
            and e[1].get('finish') is True and (root(p).get('coach') or {}).get('depth') == 1 and 'coach' not in (scr(p).get('up') or []),
            {'event': e[1:], 'coach': root(p).get('coach')})


def scen_waitCoach(c):
    s = 'waitCoach'
    ev = c.launch(s, 'waitCoach', [[step('waitCoach', label='up', until='up', ms=8000), step('waitCoach', label='down', until='down', ms=400),
                                    step('waitCoach', label='idle', until='idle', ms=4000), DONE]], args=['-devNav', 'coach/chat'])
    w = {e.get('label'): e for e in ev.all('waitCoach')}
    c.check(s, 'waitCoach up: met (the pushed chat)', (w.get('up') or {}).get('met') is True, w.get('up'))
    c.check(s, 'waitCoach down: not met within its 400 ms, the time it waited said', (w.get('down') or {}).get('met') is False
            and (w.get('down') or {}).get('ms', 0) >= 400, w.get('down'))
    c.check(s, 'waitCoach idle: met (no reply in flight)', (w.get('idle') or {}).get('met') is True, w.get('idle'))


def scen_typeComposer(c):
    s = 'typeComposer'
    w1, w2 = c.words
    ev = c.launch(s, 'typeComposer', [[step('waitCoach', label='up', until='up', ms=8000), wait(1200), step('nativeFocus'), wait(900),
                                       step('type', text=w1), wait(500), state('typed'), step('resign'), wait(700),
                                       step('type', text=w2), wait(300), state('drafted'), step('draft', text=''), wait(300),
                                       state('cleared'), DONE]], args=['-devNav', 'coach/chat'])
    nf = first(ev, 'nativeFocus')
    c.check(s, 'nativeFocus: the composer takes the keys (kind composer)', nf.get('ok') is True and nf.get('kind') == 'composer', nf)
    ty = ev.all('type')
    c.check(s, 'type through the keys while the composer holds them: kind composer, via keys, its length only', len(ty) == 2
            and ty[0].get('via') == 'keys' and ty[0].get('kind') == 'composer' and ty[0].get('length') == len(w1), ty[:1])
    t = ev.state('typed')
    inp = t.get('input') or {}
    c.check(s, 'the state\'s input: the composer, focused, holding text, in its window; never its text', inp.get('kind') == 'composer'
            and inp.get('focused') is True and inp.get('hasText') is True and inp.get('inWindow') is True and w1 not in json.dumps(inp), inp)
    c.check(s, 'the words reached the composer\'s store (its draft, where build 60\'s tools read it)', chat(t).get('draft') == w1, chat(t).get('draft'))
    c.check(s, 'type once the composer gave the keys back: into its draft (via draft), its length only', len(ty) == 2
            and ty[1].get('via') == 'draft' and ty[1].get('length') == len(w2) and chat(ev.state('drafted')).get('draft') == w1 + w2, ty[1:])
    c.check(s, 'draft \'\': the composer empty again', chat(ev.state('cleared')).get('draft') == '', chat(ev.state('cleared')).get('draft'))
    leak = [e.get('ev') for e in ev if e.get('ev') in ('type', 'draft', 'nativeFocus', 'resign') and any(w.strip() in json.dumps(e) for w in c.words)]
    c.check(s, 'no type, draft, nativeFocus or resign event carries the words', not leak, leak)


def scen_openURL(c):
    s = 'openURL'
    ev = c.launch(s, 'openURL', [[wait(800), step('tapTab', tab='progress'), step('waitTab', tab='progress', ms=3000), wait(400),
                                  step('openURL', url='trovo://start'), step('waitTab', tab='log', ms=4000), wait(800), state('opened'),
                                  step('openURL', url='no scheme here'), step('hook', name='openURL', url='trovo://start'), wait(800),
                                  step('hook', name='nope'), DONE]])
    ou = ev.all('openURL')
    c.check(s, 'openURL trovo://start: the App\'s hook opened it through the App delegate', len(ou) == 2 and ou[0].get('url') == 'trovo://start'
            and ou[0].get('opened') is True and ou[0].get('ran') is True, ou[:1])
    # the open runs the funnel inside the hook's own call, so its run is logged just before the step's event
    dl = [e for e in runs_after(ev, first(ev, 'waitTab', tab='progress')) if e.get('source') == 'deepLink']
    c.check(s, 'its funnel run: deepLink to Log (share false)', bool(dl) and dl[0].get('to') == 'log' and dl[0].get('share') is False
            and dl[0].get('t', 9e9) <= (ou[0].get('t', -1) if ou else -1), dl[:2])
    to = ev.all('trovoOpen')
    c.check(s, 'a trovoOpen event once the page\'s _trovoOpen returned (handled), with the root then', bool(to) and to[0].get('url') == 'trovo://start'
            and to[0].get('handled') is True and type(to[0].get('root')) is dict and to[0]['root'].get('selected') == 'log', to[:1])
    c.check(s, 'the root and the page on Log', root(ev.state('opened')).get('selected') == 'log' and page(ev.state('opened')).get('tab') == 'log',
            (root(ev.state('opened')).get('selected'), page(ev.state('opened')).get('tab')))
    c.check(s, 'openURL with no scheme: an error event, nothing opened', len(ou) == 2 and ou[1].get('error') == 'no url with a scheme', ou[1:])
    hk = ev.all('hook')
    c.check(s, 'the generic hook step runs the App\'s hook by name (openURL)', len(hk) == 2 and hk[0].get('name') == 'openURL'
            and hk[0].get('ran') is True and hk[0].get('opened') is True, hk[:1])
    c.check(s, 'a hook the App never set: an error event', len(hk) == 2 and hk[1].get('ran') is False
            and str(hk[1].get('error', '')).startswith('the App set no nope hook'), hk[1:])


def scen_openURLOnActive(c):
    s = 'openURLOnActive'
    c.away.add(s)
    # The trip follows the log, not the host's clock (a loaded Mac can take seconds to switch apps): Settings comes up once
    # the hook is armed; the app is brought back once its page has gone hidden (the page's visibility message, sent as
    # the app leaves the screen), or after 30 s without it; the phase waits up to 60 s for the link's tab.
    trip = {'stage': 'arming', 'at': 0.0, 'hidden': None}

    def away(ev):
        now = time.time()
        if trip['stage'] == 'arming' and ev.first('openURLOnActive', armed=True):
            c.sim.open_app('com.apple.Preferences')     # the app leaves the screen
            trip.update(stage='leaving', at=now)
        elif trip['stage'] == 'leaving':
            hidden = any(e.get('method') == 'visibility' and e.get('state') == 'hidden' for e in ev.all('page'))
            if hidden or now - trip['at'] > 30:
                trip.update(stage='back', hidden=hidden)
                c.sim.sh('xcrun', 'simctl', 'launch', c.sim.udid, BID, check=False)   # and comes back, as a widget's link brings it
    ev = c.launch(s, 'openURLOnActive', [[wait(800), step('tapTab', tab='progress'), step('waitTab', tab='progress', ms=3000), wait(300),
                                          step('openURLOnActive', url='trovo://start'), step('waitTab', tab='log', ms=60000), wait(800),
                                          state('back'), DONE]], during=away, timeout=200)
    armed, fired = first(ev, 'openURLOnActive', armed=True), first(ev, 'openURLOnActive', fired=True)
    c.rep.fact(s, 'the trip: %s' % ('the page went hidden, then the app was brought back' if trip['hidden']
                                     else 'brought back after 30 s with no hidden page seen' if trip['stage'] == 'back' else 'never armed'))
    c.check(s, 'openURLOnActive: armed for the next foreground', armed.get('url') == 'trovo://start' and armed.get('ran') is True, armed)
    c.check(s, 'fired as the scene came forward, opened through the App delegate', fired.get('opened') is True
            and fired.get('url') == 'trovo://start', fired or 'no fired event (the app never came back?)')
    dl = [e for e in runs_after(ev, armed) if e.get('source') == 'deepLink']
    c.check(s, 'the link\'s funnel run: deepLink to Log, at the return (none while it was armed)', bool(fired) and [e.get('to') for e in dl] == ['log']
            and dl[0].get('t', -1) <= fired.get('t', -1), {'runs': dl, 'fired at': fired.get('t')})


def scen_fpOpenURL(c):
    s = 'fpOpenURL'
    # A share waits in the legacy slot first (written once the page's own +2.5 s boot read has passed, so nothing reads it
    # in that launch); then a cold launch with -fpOpenURL trovo://share. Contract 9: the first frame's tab, the parked
    # link, no _trovoOpen. The page's boot read (TrovoWidget.consumeDeepLink at +0.4 s, then the share read after hello)
    # takes the photo and the comment before its own +2.5 s check could have: the share's selectTab {coach, chat} reaching
    # the shell less than 2.5 s after the page's script began says the parked link did it.
    pre = c.launch(s, 'fpOpenURL-share', [[wait(3200), step('share', comment=c.cold_text, legacy=True), DONE]])
    sh = first(pre, 'share')
    c.check(s, 'a share waits in the legacy slot (the photo drawn, nothing read it in that launch)', sh.get('stored') == 'defaults'
            and sh.get('jpeg') == 'drawn' and not [e for e in pre.all('page') if e.get('method') == 'selectTab'], sh)
    ev = c.launch(s, 'fpOpenURL', [[wait(1200), state('cold'), wait(3500), js('composer', COMPOSER_JS), state('read'),
                                    step('draft', text=''), js('clear', CLEAR_JS), DONE]], args=['-fpOpenURL', 'trovo://share'])
    first_run = [e for e in ev.all('funnel') if e.get('atAdopt') and e.get('source') == 'initial']
    k = ev.state('cold')
    c.check(s, '-fpOpenURL trovo://share is read at scene connect as a connection URL: the first frame on Coach (a cold share)',
            [e.get('to') for e in first_run] == ['coach'] and root(k).get('selected') == 'coach' and page(k).get('tab') == 'coach',
            {'initial': first_run, 'root': root(k).get('selected'), 'page': page(k).get('tab')})
    c.check(s, 'a cold link is parked for the page\'s boot read: no _trovoOpen evaluated (no trovoOpen event)', not ev.all('trovoOpen'),
            ev.all('trovoOpen'))
    got, rd = first(ev, 'js', label='composer').get('result') or {}, ev.state('read')
    c.check(s, 'the page\'s boot read took the parked link: the shared photo in hand, the comment in a composer',
            (got.get('photo') or 0) > 1000 and (chat(rd).get('draft') == c.cold_text or got.get('web') == len(c.cold_text)),
            {'composer': got, 'native draft length': len(chat(rd).get('draft') or '')})
    # The page's own check is set 2.5 s ahead (setTimeout) after its script stamped _visitFrom (Date.now(), earlier in the
    # same script): a read by that check reaches the shell no sooner than visitFrom + 2500 on the wall clock the shell's
    # receipt (recvWall) shares. A selectTab {coach, chat} received before that came from the parked link's read. No
    # visibilitychange in the launch (_arrive would move visitFrom). Load can only push the parked read past the bound
    # (a failure to rerun), never a +2.5 s read under it.
    vf = page(k).get('visitFrom')
    took = next((e for e in ev.all('page') if e.get('method') == 'selectTab' and e.get('tab') == 'coach' and e.get('intent') == 'chat'), {})
    lead = took.get('recvWall', 9e15) - vf if type(vf) in (int, float) else None
    c.check(s, 'it read the share through the parked link, not the page\'s +2.5 s check: its selectTab {coach, chat} reached the shell less '
               'than 2.5 s after the page\'s script began (visitFrom; under heavy load rerun)',
            bool(took) and lead is not None and lead < 2500 and not page(k).get('visEvents') and not page(rd).get('visEvents'),
            {'visitFrom': vf, 'selectTab recvWall': took.get('recvWall'), 'lead ms': lead,
             'visEvents': [page(k).get('visEvents'), page(rd).get('visEvents')]})


def scen_share(c):
    s = 'share'
    gc = c.sim.sh('xcrun', 'simctl', 'get_app_container', c.sim.udid, BID, GROUP, check=False).strip()
    c.group = bool(gc) and os.path.isdir(gc)
    c.rep.fact(s, 'this build has %s (%s)' % ('the App Group container' if c.group else 'no App Group container',
                                               'signed to run locally' if c.group else 'CODE_SIGNING_ALLOWED=NO: the share hook must refuse'))
    # the `jpeg` argument's file: a real JPEG beside the steps files (the app icon, through sips), removed at the end
    photo, size = c.sim.path('Documents', 'fp-probe', PHOTO), 0
    os.makedirs(os.path.dirname(photo), exist_ok=True)
    icon = os.path.join(REPO, 'ios', 'App', 'App', 'Assets.xcassets', 'AppIcon.appiconset', 'AppIcon-512@2x.png')
    c.sim.sh('sips', '-s', 'format', 'jpeg', '-s', 'formatOptions', '80', icon, '--out', photo, check=False)
    c.extra.append(photo)
    if os.path.exists(photo):
        size = os.path.getsize(photo)
    c.check(s, 'a JPEG for the hook\'s jpeg argument beside the steps files (%d bytes)' % size, size > 1000, photo)

    # The App Group's two files as the runner sees them at a step's event (the step after each is a wait, so the look
    # lands before the next step): the words file parsed, the photo's size.
    snaps = {}

    def files():
        jp, pp = os.path.join(gc, 'pendingShare.json'), os.path.join(gc, 'pendingShare.jpg')
        out = {'json': None, 'jpg': os.path.getsize(pp) if os.path.isfile(pp) else None}
        if os.path.isfile(jp):
            try:
                with open(jp, encoding='utf-8') as f:
                    out['json'] = json.load(f)
            except ValueError:
                out['json'] = 'unreadable'
        return out

    looks = [('62 written', 'share', None, 0), ('kept by the read', 'js', 'keep read', 0), ('after the stale clear', 'js', 'stale clear', 0),
             ('after the page\'s read', 'js', 'share lines', 0), ('61 written', 'share', None, 1), ('after the 61 read', 'js', 'share lines 61', 0),
             ('after the foreign clear', 'js', 'foreign clear', 0), ('after the unpaired read', 'js', 'unpaired read', 0),
             ('at the locked clear', 'js', 'locked clear', 0), ('after the clear again', 'js', 'clear again', 0)]
    # Build 62's review (F-S3): the runner's own hands on the container between steps. Once the keep read of the third
    # share has answered, another photo is renamed into place over its photo, as the extension renames a newer share's
    # (its size is not the words file's bytes); once the fourth share's has, the container is made read-only, so a
    # removal in it fails; it is made writable again once the clear under it has answered (and at the end, whatever
    # happened).
    hands = {}
    mode0 = os.stat(gc).st_mode & 0o7777 if c.group else None

    def js_done(ev, label):
        return any(e.get('label') == label for e in ev.all('js'))

    def during(ev):
        if not c.group:
            return
        if 'foreign' not in hands and js_done(ev, 'keep read 2'):
            pp = os.path.join(gc, 'pendingShare.jpg')
            hands['foreign'] = None
            if os.path.isfile(pp):
                with open(pp, 'rb') as f:
                    data = f.read() + b'\xff\xd9' * 32
                tmp = os.path.join(gc, '.probe-foreign.jpg')
                with open(tmp, 'wb') as f:
                    f.write(data)
                os.replace(tmp, pp)
                hands['foreign'] = len(data)
        if 'locked' not in hands and js_done(ev, 'keep read 3'):
            os.chmod(gc, 0o555)
            hands['locked'] = True
        for name, kind, label, k in looks:
            if name in snaps:
                continue
            got = ev.all(kind) if label is None else [e for e in ev.all(kind) if e.get('label') == label]
            if len(got) > k:
                snaps[name] = files()
        if hands.get('locked') and 'unlocked' not in hands and js_done(ev, 'locked clear'):
            os.chmod(gc, mode0)
            hands['unlocked'] = True

    phase = [wait(800)]
    if c.group:
        # build 62's layout, the page's own reads held: the plugin's keep read leaves both files, a clear by another id
        # leaves them; then trovo://share: the page reads it, keeps it and clears it by its id. Then build 61's layout,
        # read and deleted with no id.
        phase += [js('share hold', SHARE_HOLD_JS), step('share', comment=c.share_text), wait(1500),
                  js('keep read', SHARE_KEEP_READ_JS), wait(1500), js('stale clear', SHARE_STALE_CLEAR_JS), wait(1500),
                  js('share release', SHARE_RELEASE_JS), step('openURL', url='trovo://share'), wait(3500), state('shared file'),
                  js('composer file', COMPOSER_JS), js('share lines', SHARE_LINES_JS), wait(1500),
                  step('draft', text=''), js('clear file', CLEAR_JS),
                  step('share', comment=c.share_text, layout='61'), wait(1500), step('openURL', url='trovo://share'), wait(3500),
                  state('shared 61'), js('composer 61', COMPOSER_JS), js('share lines 61', SHARE_LINES_JS), wait(1500),
                  step('draft', text=''), js('clear 61', CLEAR_JS),
                  # build 62's review (F-S3), the page's own reads held again: a clear by the share's id once another photo
                  # was renamed over its photo (the runner's, as a newer share's would be) leaves that photo; build 61's
                  # read then takes it as an unpaired photo; a clear whose removal fails (the container read-only)
                  # rejects and leaves both files, and the next one takes them
                  js('share hold 2', SHARE_HOLD_JS), step('share', comment=c.share_text), wait(1500),
                  js('keep read 2', SHARE_KEEP_ID_JS), wait(1500), js('foreign clear', SHARE_CLEAR_ID_JS), wait(1500),
                  js('unpaired read', SHARE_PLAIN_READ_JS), wait(1500),
                  step('share', comment=c.share_text), wait(1500), js('keep read 3', SHARE_KEEP_ID_JS), wait(1500),
                  js('locked clear', SHARE_CLEAR_ID_JS), wait(1500), js('clear again', SHARE_CLEAR_ID_JS), wait(1500),
                  js('share release 2', SHARE_RELEASE_JS)]
    else:
        # the refused write is read back: trovo://share must find nothing (no photo, no comment, both composers empty)
        phase += [step('share', comment=c.share_text), step('openURL', url='trovo://share'), wait(3500), js('composer refused', COMPOSER_JS),
                  state('refused read')]
    phase += [step('share', comment=c.share_text, legacy=True, jpeg=PHOTO), step('openURL', url='trovo://share'), wait(3500), state('shared'),
              js('composer', COMPOSER_JS), step('draft', text=''), js('clear', CLEAR_JS), DONE]
    try:
        ev = c.launch(s, 'share', [phase], during=during)
    finally:
        if c.group and mode0 is not None:
            os.chmod(gc, mode0)   # the container writable again, whatever the launch came to
    if c.group:
        # whatever a failed step left in the container goes, so no later launch's page reads it as a share
        left = [n for n in ('pendingShare.json', 'pendingShare.jpg') if os.path.isfile(os.path.join(gc, n))]
        for n in left:
            os.remove(os.path.join(gc, n))
        c.check(s, 'nothing of the shares left in the App Group\'s container at the end', not left, left)
    sh = ev.all('share')
    one = sh[0] if sh else {}
    want_photo = lambda n: 4 * math.ceil(n / 3)
    if c.group:
        a = snaps.get('62 written') or {}
        w = a.get('json') if isinstance(a.get('json'), dict) else {}
        c.check(s, 'share (a build with the App Group): build 62\'s layout, the words file and the photo (stored file, layout 62, its id)',
                one.get('stored') == 'file' and one.get('legacy') is False and one.get('layout') == '62' and type(one.get('id')) is str
                and one.get('commentLength') == len(c.share_text), one)
        c.check(s, 'both files written as the extension writes them: pendingShare.json {v: 1, id, at, bytes, comment} naming the photo\'s size and the '
                   'event\'s id, the words in it, then pendingShare.jpg',
                bool(w) and w.get('v') == 1 and w.get('id') == one.get('id') and type(w.get('at')) is int and w.get('bytes') == a.get('jpg')
                and a.get('jpg') == one.get('bytes') and w.get('comment') == c.share_text,
                {'json': {k: (len(v) if k == 'comment' and isinstance(v, str) else v) for k, v in w.items()}, 'jpg': a.get('jpg'),
                 'event bytes': one.get('bytes')})
        kr = first(ev, 'js', label='keep read').get('result') or {}
        b = snaps.get('kept by the read') or {}
        c.check(s, 'TrovoShare.getPendingShare({keep:true}) answers the photo, the words and the share\'s id, and leaves both files',
                kr.get('photo') == want_photo(one.get('bytes') or 0) and kr.get('commentLength') == len(c.share_text) and kr.get('id') == one.get('id')
                and isinstance(b.get('json'), dict) and b['json'].get('id') == one.get('id') and b.get('jpg') == one.get('bytes'),
                {'answer': kr, 'files': {'json id': (b.get('json') or {}).get('id') if isinstance(b.get('json'), dict) else b.get('json'), 'jpg': b.get('jpg')}})
        sc = first(ev, 'js', label='stale clear').get('result') or {}
        cl = snaps.get('after the stale clear') or {}
        c.check(s, 'a clear by another id answers cleared: false and leaves both files (a newer share stays for the next read)',
                sc.get('cleared') is False and isinstance(cl.get('json'), dict) and cl.get('jpg') == one.get('bytes'),
                {'answer': sc, 'jpg': cl.get('jpg'), 'json': bool(cl.get('json'))})
        got, st = first(ev, 'js', label='composer file').get('result') or {}, ev.state('shared file')
        ln = first(ev, 'js', label='share lines').get('result') or {}
        d = snaps.get('after the page\'s read') or {}
        c.check(s, 'trovo://share: the page read the share with keep, the photo in hand and the words in a composer, kept it and cleared it by its id',
                got.get('photo') == want_photo(one.get('bytes') or 0) and (chat(st).get('draft') == c.share_text or got.get('web') == len(c.share_text))
                and ln.get('sid') == one.get('id') and one.get('id') in (ln.get('kept') or []) and one.get('id') in (ln.get('clearing') or [])
                and 'photo: kept' in (ln.get('lines') or []) and not [l for l in (ln.get('lines') or []) if l.startswith('share: not cleared')],
                {'composer': got, 'native draft length': len(chat(st).get('draft') or ''), 'page': ln})
        c.check(s, 'the page\'s clear removed both files', d.get('json') is None and d.get('jpg') is None, d)
        e61 = sh[1] if len(sh) > 1 else {}
        e = snaps.get('61 written') or {}
        c.check(s, 'share {layout: 61}: build 61\'s layout, the photo alone in the container (the words in the group\'s defaults), no id',
                e61.get('stored') == 'file' and e61.get('layout') == '61' and 'id' not in e61 and e.get('json') is None and e.get('jpg') == e61.get('bytes'),
                {'event': e61, 'files': e})
        g61, s61 = first(ev, 'js', label='composer 61').get('result') or {}, ev.state('shared 61')
        l61 = first(ev, 'js', label='share lines 61').get('result') or {}
        f = snaps.get('after the 61 read') or {}
        c.check(s, 'build 61\'s layout read and deleted as before: the photo in hand, the words from the group\'s defaults in a composer, no id, '
                   'nothing more cleared, the photo file gone',
                g61.get('photo') == want_photo(e61.get('bytes') or 0) and (chat(s61).get('draft') == c.share_text or g61.get('web') == len(c.share_text))
                and l61.get('sid') == '' and (l61.get('clearing') or []) == (ln.get('clearing') or []) and f.get('jpg') is None and f.get('json') is None,
                {'composer': g61, 'native draft length': len(chat(s61).get('draft') or ''), 'page': l61, 'files': f})
        # build 62's review (F-S3): the plugin checks each file again right before it removes it
        e2, e3 = (sh[2] if len(sh) > 2 else {}), (sh[3] if len(sh) > 3 else {})
        k2, fc = first(ev, 'js', label='keep read 2').get('result') or {}, first(ev, 'js', label='foreign clear').get('result') or {}
        g1, foreign = snaps.get('after the foreign clear') or {}, hands.get('foreign')
        c.check(s, 'a clear by the share\'s id once another photo was renamed over its photo (the runner\'s, its size not the words file\'s '
                   'bytes, as a newer share\'s would be) leaves that photo and answers cleared: false; the words file naming that id goes (F-S3)',
                e2.get('layout') == '62' and k2.get('id') == e2.get('id') and fc.get('id') == e2.get('id') and type(foreign) is int
                and foreign != e2.get('bytes') and fc.get('cleared') is False and g1.get('jpg') == foreign and g1.get('json') is None,
                {'share': {x: e2.get(x) for x in ('id', 'bytes', 'layout')}, 'keep read': k2, 'foreign photo': foreign, 'clear': fc, 'files': g1})
        ur, g2 = first(ev, 'js', label='unpaired read').get('result') or {}, snaps.get('after the unpaired read') or {}
        c.check(s, 'build 61\'s read (no keep) then takes that photo as an unpaired one, no id, and deletes it (its size still the bytes it read)',
                type(foreign) is int and ur.get('photo') == want_photo(foreign) and ur.get('id') is None and g2.get('jpg') is None
                and g2.get('json') is None, {'read': ur, 'files': g2})
        k3, lc = first(ev, 'js', label='keep read 3').get('result') or {}, first(ev, 'js', label='locked clear').get('result') or {}
        g3 = snaps.get('at the locked clear') or {}
        c.check(s, 'a clear whose removal fails (the runner made the App Group\'s container read-only) rejects, so the page\'s error '
                   'path asks again, and leaves both files (F-S3, review round 2)',
                hands.get('locked') is True and k3.get('id') == e3.get('id') and lc.get('id') == e3.get('id') and lc.get('cleared') is None
                and bool(lc.get('rejected'))
                and isinstance(g3.get('json'), dict) and g3['json'].get('id') == e3.get('id') and g3.get('jpg') == e3.get('bytes'),
                {'share': {x: e3.get(x) for x in ('id', 'bytes')}, 'keep read': k3, 'clear': lc, 'files': g3, 'hands': hands})
        ca, g4 = first(ev, 'js', label='clear again').get('result') or {}, snaps.get('after the clear again') or {}
        c.check(s, 'the next clear by that id, the container writable again, removes both files (cleared: true)',
                hands.get('unlocked') is True and ca.get('cleared') is True and g4.get('jpg') is None and g4.get('json') is None,
                {'clear': ca, 'files': g4, 'hands': hands})
    else:
        c.check(s, 'share with no App Group container: an error event that writes nothing (stored none), never the legacy slot unasked',
                one.get('ran') is True and one.get('stored') == 'none' and 'error' in one, one)
        got, rr = first(ev, 'js', label='composer refused').get('result') or {}, ev.state('refused read')
        c.check(s, 'read back, the refused share left nothing: trovo://share read no photo and no comment (both composers empty)',
                got.get('photo') == 0 and got.get('web') in (0, None) and (chat(rr).get('draft') or '') == '',
                {'composer': got, 'native draft length': len(chat(rr).get('draft') or '')})
    leg = sh[-1] if len(sh) > 1 else {}
    c.check(s, 'share {legacy: true, jpeg: <file>}: the base64 slot on purpose (stored defaults), the file\'s bytes, the comment\'s length only',
            leg.get('stored') == 'defaults' and leg.get('legacy') is True and leg.get('jpeg') == 'file' and leg.get('bytes') == size
            and size > 0 and leg.get('commentLength') == len(c.share_text), {'event': leg, 'file': size})
    c.check(s, 'no share event carries the comment', not [e for e in sh if c.share_text in json.dumps(e)], None)
    to = [e for e in ev.all('trovoOpen') if e.get('url') == 'trovo://share']
    c.check(s, 'trovo://share: a trovoOpen event (handled) and a deepLink run that says share', bool(to) and to[-1].get('handled') is True
            and any(e.get('source') == 'deepLink' and e.get('share') is True for e in ev.all('funnel')), {'trovoOpen': to[-1:]})
    got = first(ev, 'js', label='composer').get('result') or {}
    st = ev.state('shared')
    c.check(s, 'the page read the shared file and comment (TrovoShare\'s read): the file\'s photo in hand (its base64), the comment in a composer',
            got.get('photo') == want_photo(size) and size > 0
            and (chat(st).get('draft') == c.share_text or got.get('web') == len(c.share_text)),
            {'composer': got, 'want photo': want_photo(size), 'native draft length': len(chat(st).get('draft') or '')})


def scen_ping(c):
    s = 'ping'
    # tabs.select times out at 2 s and is held; its confirming ping goes next and has 2 s of its own: a page busy for 3 s
    # answers it (busy past 4 s, the ping times out too and the held timeout counts as a failure)
    ev = c.launch(s, 'ping', [[wait(800), step('tapTab', tab='progress'), step('waitTab', tab='progress', ms=3000), wait(500),
                               step('blockPage', ms=3000), step('tapTab', tab='settings'), wait(7000), state('free'), DONE]])
    bp = first(ev, 'blockPage')
    c.check(s, 'blockPage: the page\'s main thread busy for its ms', bp.get('ms') == 3000, bp)
    tp = first(ev, 'tapTab', tab='settings')
    c.check(s, 'a tap while the page is busy still runs the funnel natively', tp.get('activated') is True, tp)
    pg = ev.all('ping')
    sel = [r for r in intents(ev, 'tabs.select') if r.get('seq') and tp]
    c.check(s, 'the held timeout of tabs.select is confirmed by a ping, answered once the page is free (ping event, done)',
            any(p.get('confirming') is True and p.get('outcome') == 'done' for p in pg), {'ping': pg, 'tabs.select': [short(r, ('seq', 'outcome', 'ms')) for r in sel]})
    f = ev.state('free')
    c.check(s, 'a busy page trips nothing: no fallback, root and page on settings once it is free', not ev.all('fellBack')
            and root(f).get('fellBack') is None and root(f).get('selected') == 'settings' and page(f).get('tab') == 'settings',
            {'fellBack': ev.all('fellBack'), 'root': root(f).get('selected'), 'page': page(f).get('tab')})


def scen_sceneCycle(c):
    s = 'sceneCycle'
    ev = c.launch(s, 'sceneCycle', [
        [wait(800), state('before'), step('tapTab', tab='progress'), step('waitTab', tab='progress', ms=3000), step('sceneCycle')],
        [wait(1500), state('after'), step('tapTab', tab='settings'), step('waitTab', tab='settings', ms=3000), wait(400), state('cycled'),
         step('hook', name='sceneCycle')],
        [wait(1500), state('after hook'), DONE]], timeout=200)
    b, a, cy, ah = ev.state('before'), ev.state('after'), ev.state('cycled'), ev.state('after hook')
    c.check(s, 'before any teardown, replaced is null', b and 'replaced' in b and b.get('replaced') is None, (b or {}).get('replaced'))
    sc = ev.all('sceneCycle')
    c.check(s, 'sceneCycle: the App\'s replay; the new root a tab root, a new web view in a new window', len(sc) == 2
            and all(e.get('ran') is True and e.get('root') == 'tabs' and e.get('newWebView') is True and e.get('newWindow') is True for e in sc), sc)
    gone = {'by': 'sceneCycle', 'webView': False, 'root': False, 'window': False}
    c.check(s, 'the next phase ran on the new page, and the old page, root and window went (replaced)', a and a.get('replaced') == gone
            and root(a).get('kind') == 'tabs' and shellst(a).get('documents') == 1, {'replaced': (a or {}).get('replaced'), 'root': short(root(a), ('kind', 'seq'))})
    c.check(s, 'the new root takes taps', root(cy).get('selected') == 'settings', root(cy).get('selected'))
    # the old window let go (replaced.window false), so the scene's key window after a replay is the new one: SceneDelegate
    # made it key and visible (the state names the key window's type; nil when the scene has none)
    kw = {lb: (e or {}).get('keyWindow') for lb, e in (('before', b), ('after', a), ('cycled', cy), ('after hook', ah))}
    c.check(s, 'the scene has a key window, a UIWindow, before and after each replay', all(v == 'Optional(UIWindow)' for v in kw.values()), kw)
    c.check(s, 'the generic hook step replays it too (the phase ended there; replaced again, all let go)', ah and ah.get('replaced') == gone,
            (ah or {}).get('replaced'))
    c.check(s, 'three documents, three bootDones (one per page)', len(ev.all('bootDone')) == 3, len(ev.all('bootDone')))


def scen_sceneDestroy(c):
    s = 'sceneDestroy'
    ev = c.launch(s, 'sceneDestroy', [[wait(800), step('sceneDestroy'), wait(4000), state('asked'), DONE]])
    sd, sr, na = first(ev, 'sceneDestroy'), first(ev, 'sceneDestroyRefused'), first(ev, 'sceneDestroyNoAnswer')
    a = ev.state('asked')
    c.check(s, 'sceneDestroy: UIKit refuses it for this app (one scene on an iPhone); the phase goes on, nothing replaced',
            bool(sd.get('session')) and 'error' in sr and 'late' not in sr and not na and a and a.get('replaced') is None,
            {'asked': sd, 'refused': sr, 'noAnswer': na, 'replaced': (a or {}).get('replaced')})


START_MARKS_JS = 'return window.__fpStartMarks || null;'


def scen_killNetwork(c):
    """killNetwork (build 62's R0): the Networking process ended through SPI and the WebContent with it in one turn, the
    next phase on the new page, both pids new; the document-start marks script answered in each document; then the
    Networking process alone (`webContent: false`), the phase going on."""
    s = 'killNetwork'
    ev = c.launch(s, 'killNetwork', [
        [wait(1200), state('before'), js('start 1', START_MARKS_JS), step('tapTab', tab='progress'), step('waitTab', tab='progress', ms=3000),
         step('killNetwork')],
        [wait(1500), state('after'), js('start 2', START_MARKS_JS), step('killNetwork', webContent=False), wait(1500), state('net only'), DONE]],
        timeout=200)
    b, a, n = ev.state('before'), ev.state('after'), ev.state('net only')
    kn = ev.all('killNetwork')
    k1 = kn[0] if kn else {}
    pb, pa = (b or {}).get('procs') or {}, (a or {}).get('procs') or {}
    ints = all(type(x.get(k)) is int for x in (pb, pa) for k in ('web', 'net'))
    c.check(s, 'killNetwork: terminated through SPI with the WebContent, the pids it ended in its before (the state\'s procs)',
            k1.get('terminated') is True and k1.get('webContent') is True and k1.get('before') == pb and ints, {'event': k1, 'procs': [pb, pa]})
    c.check(s, 'the next phase ran on a new page whose WebContent and Networking processes are both new (pids)', ints and pb['web'] != pa['web']
            and pb['net'] != pa['net'] and shellst(a).get('documents') == 2 and len(ev.all('bootDone')) == 2,
            {'procs': [pb, pa], 'documents': shellst(a).get('documents'), 'bootDones': len(ev.all('bootDone'))})
    m1, m2 = (first(ev, 'js', label=x).get('result') for x in ('start 1', 'start 2'))
    c.check(s, 'the document-start marks script ran in each document (keys, nav; the first document\'s fp_tab null)',
            all(isinstance(m, dict) and type(m.get('keys')) is list and 'nav' in m for m in (m1, m2)) and m1.get('fp_tab') is None,
            [m1, m2])
    c.rep.fact(s, 'the marks the new document found at its start after the Networking process ended: %s' % (m2,))
    k2 = kn[1] if len(kn) > 1 else {}
    c.check(s, 'killNetwork {webContent: false}: the Networking process alone, the phase going on (a state after it)',
            k2.get('terminated') is True and k2.get('webContent') is False and n is not None, {'event': k2, 'state': bool(n)})
    c.rep.fact(s, 'after the Networking process alone ended: procs %s, documents %s, the page\'s tab %s' % (
        (n or {}).get('procs'), shellst(n).get('documents'), page(n).get('tab')))


def scen_classic(c):
    s = 'classic'
    off = r"""var P = _fpPlugin(); return Promise.resolve(P.setSwitch({screen: 'tabs', on: false})).then(function (st) {
      return { ok: true, root: st && st.root, tabs: st && st.screens && st.screens.tabs }; }, function (e) { return { error: String(e && e.message || e) }; });"""
    on = off.replace('on: false', 'on: true')
    ev = c.launch(s, 'switchOff', [[wait(800), step('tapTab', tab='progress'), step('waitTab', tab='progress', ms=3000), state('tabs'),
                                    js('off', off), wait(1500), state('fell back'), DONE]])
    sw = [e for e in ev.all('page') if e.get('method') == 'setSwitch']
    c.check(s, 'the page\'s setSwitch (the bar\'s device switch off): a page event with the shell\'s receipt time', len(sw) == 1
            and sw[0].get('screen') == 'tabs' and sw[0].get('on') is False, [short(e, ('screen', 'on', 'recvT', 'recvWall')) for e in sw])
    fb, f = ev.all('fellBack'), ev.state('fell back')
    c.check(s, 'off acts at once: a fellBack event (switch), the root\'s fellBack set, its kind still tabs, the page\'s own bar',
            [e.get('why') for e in fb] == ['switch'] and root(f).get('kind') == 'tabs' and (root(f).get('fellBack') or {}).get('why') == 'switch'
            and page(f).get('tabsMode') is False, {'events': fb, 'root': short(root(f), ('kind', 'fellBack')), 'tabsMode': page(f).get('tabsMode')})
    ev = c.launch(s, 'classic', [[step('waitCoach', label='up', until='up', ms=8000), wait(1200), state('classic'),
                                  step('press', label='Open Chat', where='hub'), step('tapTab', tab='log'), step('retapTab'),
                                  step('stray', tab='log'), step('navPop'), step('back'), step('waitCoach', label='down', until='down', ms=5000),
                                  js('on', on), DONE]], args=['-devNav', 'coach/chat'])
    k = ev.state('classic')
    c.check(s, 'the next launch builds the classic root: describe().root is {kind: classic}', root(k) == {'kind': 'classic'}, root(k))
    c.check(s, 'the chat in 60\'s overlay there (its host overlay, .overFullScreen), the page in classic mode', chat(k).get('host') == 'overlay'
            and chat(k).get('overFullScreen') is True and scr(k).get('mode') == 'overlay' and page(k).get('tabsMode') is False,
            {'chat': short(chat(k), ('host', 'overFullScreen', 'presented')), 'mode': scr(k).get('mode'), 'tabsMode': page(k).get('tabsMode')})
    ph = first(ev, 'press', where='hub')
    c.check(s, 'press {where: hub} under the classic root: an error event', ph.get('pressed') is False
            and ph.get('error') == "no hub: no tab root (the scene's root is classic)", ph)
    errs = {n: first(ev, n) for n in ('tapTab', 'retapTab', 'stray')}
    c.check(s, 'tapTab, retapTab and stray under the classic root: error events, nothing tapped',
            all(str(e.get('error', '')).startswith('no tab root') and e.get('activated', False) is False for e in errs.values()), errs)
    nv = first(ev, 'navPop')
    c.check(s, 'navPop with no Coach stack: an error event', nv.get('started') is False and 'no Coach stack' in str(nv.get('error')), nv)
    c.check(s, 'back on 60\'s overlay chat takes it down', first(ev, 'waitCoach', label='down').get('met') is True, first(ev, 'waitCoach', label='down'))
    ev = c.launch(s, 'tabsAgain', [[wait(800), state('again'), DONE]])
    c.check(s, 'the switch on again: the tab root back at the next launch', tab_root_up(ev.state('again')), short(root(ev.state('again')), ('kind', 'fellBack')))


def scen_typeKey(c):
    s = 'typeKey'
    if c.key_kind == 'other':
        # the connect screen needs the key gone and a canary saved in its place; a key that is not the probe's would live
        # only in the page's memory meanwhile, and a crash or a timeout would lose it for good: nothing is touched
        c.check(s, 'the phone holds a key that is not the probe\'s: typeKey sets nothing aside and types no canary (remove the '
                   'key, or run on a phone with the probe\'s key or none)', False, 'key: other')
        return
    can = c.canary
    # The connect screen (the key taken away inside the page): its starter link first (it shows only with no programme),
    # then the canary (contract 5 K8: sk-ant-test- and 16 random characters) typed into the key field and saved by
    # CONNECT, the key check sent to a closed loopback port (-fpApiBase), so the canary never leaves the Mac; the probe's
    # key then over it again (restore takes it away when the phone had none).
    ev = c.launch(s, 'typeKey', [[wait(1500), state('hub'), js('aside', KEY_ASIDE_JS), wait(2000), state('connect'),
                                  js('no programme', NO_PROGRAMME_JS), wait(1500), state('starter link'),
                                  step('press', label=STARTER_LABEL, where='hub'), wait(1500), js('starter', STARTER_JS), state('starter'),
                                  js('programme back', PROGRAMME_BACK_JS), wait(800),
                                  js('to coach', "switchTab('coach'); return true;"), step('waitTab', tab='coach', ms=3000), wait(1500),
                                  state('connect again'),
                                  step('type', text=can), wait(300), state('untyped'), step('nativeFocus'), wait(900),
                                  step('type', text=can), wait(500), state('typed', a11y=True), step('resign'), wait(500),
                                  step('press', label='CONNECT', where='hub'), step('waitCoach', label='toast', until='toast', ms=5000),
                                  wait(1500), js('saved', SAVED_JS), state('saved'),
                                  js('back', KEY_BACK_JS, probeKey=PROBE_KEY), wait(2000), state('hub again'), DONE]],
                  args=['-devNav', 'coach', '-fpApiBase', LOOPBACK], timeout=200, console=True)
    cn = ev.state('connect')
    inp = (cn or {}).get('input') or {}
    c.check(s, 'the connect screen: the hub\'s route connect, its key field the top screen\'s first input (kind key), empty',
            stack(cn).get('homeRoute') == 'connect' and stack(cn).get('keyField') == 'empty' and inp.get('kind') == 'key'
            and inp.get('hasText') is False, {'route': stack(cn).get('homeRoute'), 'input': inp})
    sl = ev.state('starter link')
    c.check(s, 'with no programme the connect screen draws its starter link', (first(ev, 'js', label='no programme').get('result') or {}).get('now') is False
            and stack(sl).get('homeRoute') == 'connect' and scr(sl).get('home', {}).get('starter') is True,
            {'route': stack(sl).get('homeRoute'), 'home': short(scr(sl).get('home'), ('route', 'connect', 'starter'))})
    pst = first(ev, 'press', control=STARTER_LABEL)
    op = intents(ev, 'coachHome.openStarter')
    st = first(ev, 'js', label='starter').get('result') or {}
    after = [e for e in ev.all('page') if pst.get('t', 9e9) <= e.get('t', -1) <= first(ev, 'js', label='starter').get('t', 9e9)]
    c.check(s, 'press {where: hub} on the starter link: through its element, one match; the page took coachHome.openStarter',
            pst.get('pressed') is True and pst.get('via') == 'accessibility' and pst.get('matches') == 1 and len(op) == 1
            and op[0].get('outcome') == 'done', {'press': pst, 'openStarter': op})
    c.check(s, 'the starter opened over Log: a selectTab page event (log) and a sheets {open: true} event after the press, the overlay up',
            any(e.get('method') == 'selectTab' and e.get('tab') == 'log' for e in after) and any(e.get('method') == 'sheets' and e.get('open') is True for e in after)
            and st.get('overlay') is True and st.get('tab') == 'log' and root(ev.state('starter')).get('selected') == 'log',
            {'page events': [short(e, ('method', 'tab', 'open')) for e in after][:6], 'page': st, 'root': root(ev.state('starter')).get('selected')})
    pb = first(ev, 'js', label='programme back').get('result') or {}
    ca = ev.state('connect again')
    c.check(s, 'the programme put back inside the page, the starter closed; back on Coach, the connect screen again',
            pb.get('back') is True and pb.get('overlay') is False and root(ca).get('selected') == 'coach'
            and stack(ca).get('homeRoute') == 'connect' and stack(ca).get('keyField') == 'empty',
            {'programme': pb, 'selected': root(ca).get('selected'), 'route': stack(ca).get('homeRoute')})
    ty = ev.all('type')
    c.check(s, 'type before the key field holds the keys: an error event, nothing typed (never a draft)', len(ty) == 2
            and ty[0].get('kind') == 'key' and str(ty[0].get('error', '')).startswith('the key field does not hold the keys')
            and 'via' not in ty[0] and ((ev.state('untyped') or {}).get('input') or {}).get('hasText') is False
            and stack(ev.state('untyped')).get('keyField') == 'empty', ty[:1])
    nf = first(ev, 'nativeFocus')
    c.check(s, 'nativeFocus: the key field takes the keys (kind key)', nf.get('ok') is True and nf.get('kind') == 'key', nf)
    c.check(s, 'type into the key field through the keys: kind key, via keys, its length only', len(ty) == 2 and ty[1].get('via') == 'keys'
            and ty[1].get('kind') == 'key' and ty[1].get('length') == len(can), ty[1:])
    t = ev.state('typed')
    ti = (t or {}).get('input') or {}
    c.check(s, 'the state\'s input: the key field, focused, holding text, its spoken label "%s" (accessibility on); never its text' % KEY_LABEL,
            ti.get('kind') == 'key' and ti.get('focused') is True and ti.get('hasText') is True and ti.get('a11yOn') is True
            and ti.get('a11yLabel') == KEY_LABEL and stack(t).get('keyField') == 'typed', ti)
    pk = first(ev, 'press', control='CONNECT')
    sk = intents(ev, 'coachHome.setKey')
    toasts = [e.get('text') for e in ev.all('page') if e.get('method') == 'toast' and e.get('t', -1) >= pk.get('t', 9e9)]
    c.check(s, 'CONNECT pressed through its element; the page saved the canary (coachHome.setKey done) and said so (API key saved)',
            pk.get('pressed') is True and pk.get('via') == 'accessibility' and len(sk) == 1 and sk[0].get('outcome') == 'done'
            and 'API key saved' in toasts and first(ev, 'waitCoach', label='toast').get('met') is True,
            {'press': pk, 'setKey': sk, 'toasts': toasts})
    sv, sd = first(ev, 'js', label='saved').get('result') or {}, ev.state('saved')
    c.check(s, 'kt_apikey holds the canary (its prefix and length; the key never read out); the hub, its key field empty again',
            sv.get('saved') is True and sv.get('prefix') == CANARY_PREFIX and sv.get('length') == len(can)
            and stack(sd).get('homeRoute') == 'hub' and stack(sd).get('keyField') == 'empty',
            {'saved': sv, 'route': stack(sd).get('homeRoute'), 'keyField': stack(sd).get('keyField')})
    back = first(ev, 'js', label='back').get('result') or {}
    c.check(s, 'the probe\'s key over the canary; the hub again', back.get('back') is True and stack(ev.state('hub again')).get('homeRoute') == 'hub',
            {'key': back, 'route': stack(ev.state('hub again')).get('homeRoute')})


def scen_restore(c):
    s = 'restore'
    if not isinstance(c.snap, dict):
        c.check(s, 'something to put back', False, 'prepare kept nothing')
        return
    # two launches, never a reload: a page reloaded under the tab root goes hidden in use, which the shell counts as a
    # fault (its `hidden` counter); WebKit is given time to write the values down before the app ends, and the next
    # launch reads what the first put back
    ev = c.launch(s, 'restore', [[wait(600), js('restore', RESTORE_JS, snap=c.snap, keyKind=c.key_kind, probeKey=PROBE_KEY),
                                  step('draft', text=''), wait(2500), DONE]])
    r = first(ev, 'js', label='restore').get('result') or {}
    ev = c.launch(s, 'restored', [[wait(900), js('same', SAME_JS, snap=c.snap, probeKey=PROBE_KEY), state('restored'), DONE]])
    same = first(ev, 'js', label='same').get('result') or {}
    c.rep.fact(s, 'put back %d value(s), removed %d: %s' % (len(r.get('changed') or []), len(r.get('removed') or []),
                                                         ', '.join(sorted((r.get('changed') or []) + (r.get('removed') or [])))[:300]))
    c.check(s, 'every localStorage value as the run found it (read in the next launch), the key as it was (%s)' % c.key_kind,
            same.get('diff') == [] and same.get('key') == ('none' if c.key_kind == 'none' else ('probe' if c.key_kind == 'probe' else 'other')),
            same)
    c.check(s, 'the native composer is empty', chat(ev.state('restored')).get('draft') in ('', None), chat(ev.state('restored')).get('draft'))


ORDER = ['tapTab', 'retapTab', 'stray', 'waitTab', 'pageEvents', 'pressHub', 'navPop', 'back', 'setup', 'edgeBack', 'waitCoach', 'typeComposer',
         'openURL', 'openURLOnActive', 'fpOpenURL', 'share', 'ping', 'sceneCycle', 'sceneDestroy', 'killNetwork', 'classic', 'settings', 'progress', 'log', 'programme', 'typeKey']


# ── the run's own checks ─────────────────────────────────────────────────────────────────────────────────────────────

# ── the key canary, wherever the app could write it (build 63: the key also rides in each coachFetch's headers) ──────

ALNUM = string.ascii_letters + string.digits
TEXT_WINDOW, BYTES_WINDOW = 8, 12      # the canary's random part read in windows of 8 in text, 12 in files (no chance hit)
ENCODINGS = ('utf-8', 'utf-16-le', 'utf-16-be')   # files: plain and UTF-8 text, WebKit's UTF-16LE, a binary plist's UTF-16BE
CANARY_SKIP = ('LocalStorage',)        # Library/WebKit/.../LocalStorage: kt_apikey lives there by design


def new_canary():
    """Contract 5 K8's test canary: sk-ant-test- and 16 random letters and digits (a window of it is no run of hex digits,
    which the unified log is full of)."""
    return CANARY_PREFIX + ''.join(secrets.choice(ALNUM) for _ in range(16))


def canary_pieces(canary, n=TEXT_WINDOW):
    """The canary whole and every n characters in a row of its random part."""
    rand = canary[len(CANARY_PREFIX):] if canary.startswith(CANARY_PREFIX) else canary
    return [canary] + sorted({rand[i:i + n] for i in range(max(0, len(rand) - n + 1))})


def text_hits(text, canary, n=TEXT_WINDOW):
    """The canary's pieces found in a text: [(piece)]."""
    return [p for p in canary_pieces(canary, n) if p in (text or '')]


def bytes_hits(data, canary, n=BYTES_WINDOW):
    """The canary's pieces found in a file's bytes, in any of ENCODINGS: [(piece, encoding)]."""
    return [(p, enc) for p in canary_pieces(canary, n) for enc in ENCODINGS if p.encode(enc) in data]


def container_roots(sim):
    """[(name, folder)]: the app's data container, and the App Group's when the build has one."""
    roots = [('data', sim.container())]
    try:
        g = sim.sh('xcrun', 'simctl', 'get_app_container', sim.udid, BID, GROUP).strip()
        if g and os.path.isdir(g):
            roots.append(('group', g))
    except RuntimeError:
        pass
    return roots


def scan_folders(roots, canary, n=BYTES_WINDOW, most=64 << 20):
    """Every file under the folders (but WebKit's LocalStorage, where the key lives by design, and the probe's steps files,
    which hold what the steps type) read for the canary. Returns (hits [(where, piece, encoding)], counts {area: files},
    unread [where])."""
    hits, counts, unread = [], {}, []
    for name, root in roots:
        for dp, dn, fn in os.walk(root):
            rel = os.path.relpath(dp, root)
            if rel.split(os.sep)[:2] == ['Library', 'WebKit'] or rel.startswith(os.path.join('Library', 'WebKit')):
                dn[:] = [d for d in dn if d not in CANARY_SKIP]
            for f in fn:
                r = os.path.normpath(os.path.join(rel, f))
                if r.startswith(os.path.join('Documents', 'fp-probe') + os.sep) and r.endswith('.json'):
                    continue
                parts = r.split(os.sep)
                area = os.sep.join(parts[:3] if parts[:2] == ['Library', 'Application Support'] else parts[:2] if parts[0] == 'Library' else parts[:1])
                counts['%s:%s' % (name, area)] = counts.get('%s:%s' % (name, area), 0) + 1
                p = os.path.join(dp, f)
                try:
                    if os.path.islink(p) or os.path.getsize(p) > most:
                        unread.append('%s:%s (%s)' % (name, r, 'a link' if os.path.islink(p) else 'over %d MB' % (most >> 20)))
                        continue
                    with open(p, 'rb') as fh:
                        data = fh.read()
                except OSError as e:
                    unread.append('%s:%s (%s)' % (name, r, e.__class__.__name__))
                    continue
                hits += [('%s:%s' % (name, r), piece, enc) for piece, enc in bytes_hits(data, canary, n)]
    return hits, counts, unread


# CFNetwork's shared URL cache in the app's data container (URLCache.shared: the page's own fetch through CapacitorHttp
# went there until build 63; the native stream transport's session is ephemeral, urlCache nil). A cached request keeps
# its headers, the x-api-key among them, and its body (measured 25 Nov: the real API's non-streamed 200 answers carry no
# Cache-Control, and CFNetwork keeps the POST with its request). From build 63 (round D, F2) the app makes a URLCache of
# no capacity the shared one at launch and removes the old cache's files (Cache.db, -wal, -shm, fsCachedData) from its
# own Caches folder: no request of the app may be in it at all, the page's own included.
URL_CACHE_DIR = os.path.join('Library', 'Caches', BID)
URL_CACHE = os.path.join(URL_CACHE_DIR, 'Cache.db')
BROWSER_HEADER = b'anthropic-dangerous-direct-browser-access'   # the page's own fetch sends it; the native transport never
# CFNetwork's own schema for Cache.db (read from the file iOS 26.5 wrote, 25 Nov; user_version 203), for the planted cache
CFURL_SCHEMA = [
    'CREATE TABLE cfurl_cache_response(entry_ID INTEGER PRIMARY KEY AUTOINCREMENT UNIQUE, \t version INTEGER, hash_value INTEGER, '
    'storage_policy INTEGER, request_key TEXT UNIQUE, \t time_stamp NOT NULL DEFAULT CURRENT_TIMESTAMP, partition TEXT)',
    'CREATE TABLE cfurl_cache_blob_data(entry_ID INTEGER PRIMARY KEY, response_object BLOB, request_object BLOB, \t\t\t  proto_props BLOB, '
    'user_info BLOB)',
    'CREATE TABLE cfurl_cache_receiver_data(entry_ID INTEGER PRIMARY KEY, isDataOnFS INTEGER, receiver_data BLOB)',
    'CREATE INDEX request_key_index ON cfurl_cache_response(request_key)',
    'CREATE INDEX time_stamp_index ON cfurl_cache_response(time_stamp)',
    'CREATE INDEX proto_props_index ON cfurl_cache_blob_data(entry_ID)',
    'CREATE INDEX receiver_data_index ON cfurl_cache_receiver_data(entry_ID)',
]
CFURL_USER_VERSION = 203


def wal_states(db, wal):
    """Every committed state of a SQLite database that its WAL still holds, as the bytes of a database file: the main
    file alone, then the main file with the WAL's frames (of the WAL's own salts, in order) applied up to each commit
    frame. A request a later one replaced within one launch (same URL, same row) is gone from the last state but its
    bytes stay in the WAL until a checkpoint: an earlier state shows it whole."""
    states = [db]
    if len(wal) < 32:
        return states
    magic, _ver, psz, _ck, s1, s2 = struct.unpack('>IIIIII', wal[:24])
    if magic not in (0x377f0682, 0x377f0683) or psz < 512 or psz & (psz - 1):
        return states
    pages, off = {}, 32
    while off + 24 + psz <= len(wal):
        pno, commit, f1, f2 = struct.unpack('>IIII', wal[off:off + 16])
        if (f1, f2) != (s1, s2):
            break
        pages[pno] = wal[off + 24:off + 24 + psz]
        if commit:
            snap = bytearray(db[:commit * psz].ljust(commit * psz, b'\0'))
            for p, data in pages.items():
                if p <= commit:
                    snap[(p - 1) * psz:p * psz] = data
            states.append(bytes(snap))
        off += 24 + psz
    return states


def _url_cache_scan(data_root):
    """Every request the shared URL cache keeps (Cache.db) or kept since its last checkpoint (every committed state its WAL
    holds, wal_states): [(entry_ID, url, request bytes)], each once. [] when there is no Cache.db, or a database with no
    cache table in it (an empty file is one); None when a state cannot be read as a SQLite database at all."""
    src = os.path.join(data_root, URL_CACHE)
    if not os.path.isfile(src):
        return []
    try:
        with open(src, 'rb') as f:
            db = f.read()
        wal = b''
        if os.path.isfile(src + '-wal'):
            with open(src + '-wal', 'rb') as f:
                wal = f.read()
    except OSError:
        return None
    out = []
    for i, state in enumerate(wal_states(db, wal)):
        with tempfile.TemporaryDirectory() as d:
            p = os.path.join(d, 'state-%d.db' % i)
            with open(p, 'wb') as f:
                f.write(state)
            try:
                con = sqlite3.connect('file:%s?immutable=1' % p, uri=True)
                try:
                    names = {r[0] for r in con.execute("SELECT name FROM sqlite_master WHERE type = 'table'")}
                    rows = []
                    if 'cfurl_cache_response' in names:
                        blob = 'cfurl_cache_blob_data' in names
                        rows = con.execute('SELECT r.entry_ID, r.request_key, %s FROM cfurl_cache_response r %s' % (
                            'b.request_object' if blob else 'NULL',
                            'LEFT JOIN cfurl_cache_blob_data b ON b.entry_ID = r.entry_ID' if blob else '')).fetchall()
                finally:
                    con.close()
            except sqlite3.Error:
                return None
        for eid, url, req in rows:
            row = (eid, url, bytes(req or b''))
            if row not in out:
                out.append(row)
    return out


def url_cache_requests(data_root):
    """Every request the shared URL cache keeps or kept since its last checkpoint: [(entry_ID, url, page_own)], each once,
    page_own when the request carries the browser opt-in header (the page's own fetch: CapacitorHttp). [] when there is
    none (no Cache.db, or one with no request); None when it cannot be read as one."""
    rows = _url_cache_scan(data_root)
    if rows is None:
        return None
    out = []
    for eid, url, req in rows:
        r = (eid, url, BROWSER_HEADER in req)
        if r not in out:
            out.append(r)
    return out


def url_cache_rows(data_root, canary):
    """The cached requests (url_cache_requests) that hold the canary: [(entry_ID, url, page_own)], each once. None when
    there is no cache, or it cannot be read as one."""
    if not os.path.isfile(os.path.join(data_root, URL_CACHE)):
        return None
    rows = _url_cache_scan(data_root)
    if rows is None:
        return None
    out = []
    for eid, url, req in rows:
        r = (eid, url, BROWSER_HEADER in req)
        if bytes_hits(req, canary) and r not in out:
            out.append(r)
    return out


def url_cache_empty(check, scen, sim, when):
    """Build 63 (round D, F2): the shared URL cache holds no request at all (in any committed state its WAL holds), the
    page's own included. Returns the requests found (None: unreadable)."""
    reqs = url_cache_requests(sim.container())
    check(scen, 'the shared URL cache (%s) holds no request %s, in any state its WAL holds, the page\'s own included (build 63 keeps '
                'none)' % (URL_CACHE, when), reqs == [],
          'unreadable as a SQLite database' if reqs is None else
          '%d request(s): %s' % (len(reqs), ', '.join('%s%s' % (u, ' (the page\'s own)' if own else '') for _e, u, own in reqs[:6])))
    return reqs


def _cf_request(url, canary):
    """A cached request as CFNetwork writes its request_object (a binary plist, Version 9): a page-own POST whose key is
    the canary and whose body holds it."""
    body = json.dumps({'model': 'claude-haiku-4-5', 'messages': [{'role': 'user', 'content': 'planted ' + canary}]}).encode()
    return plistlib.dumps({'Version': 9, 'Array': [
        False, {'_CFURLStringType': 15, '_CFURLString': url}, 600.0, 0, '__CFURLRequestNullTokenString__', True, 260,
        '__CFURLRequestNullTokenString__', '__CFURLRequestNullTokenString__', True, False, 0, 0.0, 0.0, 0, -1,
        '__CFURLRequestNullTokenString__', 2, 'POST',
        {'Accept': '*/*', 'Content-Type': 'application/json', 'anthropic-dangerous-direct-browser-access': 'true', 'x-api-key': canary,
         'anthropic-version': '2023-06-01', 'Content-Length': str(len(body))},
        '__CFURLRequestNullTokenString__', [body]]}, fmt=plistlib.FMT_BINARY)


def _cf_response(url):
    return plistlib.dumps({'Version': 1, 'Array': [
        {'_CFURLStringType': 15, '_CFURLString': url}, 817313576.6, 0, 200, {'Content-Type': 'application/json', 'Content-Length': '64'},
        '__CFURLResponseNullTokenString__', 'application/json']}, fmt=plistlib.FMT_BINARY)


def plant_url_cache(data_root, canary):
    """An old shared URL cache where CFNetwork keeps it (round D, F2), with the app closed: a Cache.db of CFNetwork's own
    schema and user_version in WAL mode, one cached request in its main file and one only in its WAL (a committed frame:
    a launch that ended before a checkpoint), each a page-own POST whose x-api-key is the canary, the first's answer in
    the database, the second's in a file under fsCachedData that its row names; and the -shm beside them. Any cache that
    was there goes first. Returns {'canary', 'files': {path relative to data_root: inode}}."""
    cdir = os.path.join(data_root, URL_CACHE_DIR)
    os.makedirs(cdir, exist_ok=True)
    for suf in ('', '-wal', '-shm'):
        if os.path.exists(os.path.join(cdir, 'Cache.db' + suf)):
            os.remove(os.path.join(cdir, 'Cache.db' + suf))
    fs = os.path.join(cdir, 'fsCachedData')
    os.makedirs(fs, exist_ok=True)
    name = '0D1E2F30-4152-4637-8899-AABBCCDDEEFF'
    with open(os.path.join(fs, name), 'wb') as f:
        f.write(json.dumps({'content': [{'type': 'text', 'text': 'an answer kept on disk ' + canary}]}).encode())
    with tempfile.TemporaryDirectory() as d:
        src = os.path.join(d, 'Cache.db')
        con = sqlite3.connect(src)
        try:
            con.execute('PRAGMA journal_mode=WAL')
            for q in CFURL_SCHEMA:
                con.execute(q)
            con.execute('PRAGMA user_version=%d' % CFURL_USER_VERSION)
            for eid, port, fs_name in ((1, 9, None), (2, 10, name)):
                url = 'http://127.0.0.1:%d/v1/messages' % port
                if eid == 2:
                    con.execute('PRAGMA wal_checkpoint(TRUNCATE)')   # the first request in the main file, the second in the WAL alone
                con.execute('INSERT INTO cfurl_cache_response (entry_ID, version, hash_value, storage_policy, request_key, partition) '
                            'VALUES (?, 0, ?, 0, ?, NULL)', (eid, 1000 + eid, url))
                con.execute('INSERT INTO cfurl_cache_blob_data VALUES (?, ?, ?, NULL, NULL)', (eid, _cf_response(url), _cf_request(url, canary)))
                con.execute('INSERT INTO cfurl_cache_receiver_data VALUES (?, ?, ?)',
                            (eid, 1 if fs_name else 0, fs_name.encode() if fs_name else ('{"answer":"%s"}' % canary).encode()))
                con.commit()
            for suf in ('', '-wal', '-shm'):   # copied while the connection is open: a close would checkpoint the WAL away
                shutil.copyfile(src + suf, os.path.join(cdir, 'Cache.db' + suf))
        finally:
            con.close()
    files = {}
    for rel in ('Cache.db', 'Cache.db-wal', 'Cache.db-shm', os.path.join('fsCachedData', name)):
        files[os.path.join(URL_CACHE_DIR, rel)] = os.stat(os.path.join(cdir, rel)).st_ino
    return {'canary': canary, 'files': files}


def planted_left(data_root, planted):
    """What is left of plant_url_cache's cache: [why], empty when all of it is gone: each planted file gone or another
    file in its place (another inode), and its canary in no file under the Caches folder (Library/Caches/<bundle id>)."""
    left = []
    for rel, ino in sorted(planted['files'].items()):
        p = os.path.join(data_root, rel)
        try:
            if os.stat(p).st_ino == ino:
                left.append('%s still there' % rel)
        except FileNotFoundError:
            pass
    cdir = os.path.join(data_root, URL_CACHE_DIR)
    for dp, _dn, fn in os.walk(cdir):
        for f in fn:
            try:
                with open(os.path.join(dp, f), 'rb') as fh:
                    data = fh.read()
            except OSError:
                continue
            if bytes_hits(data, planted['canary']):
                left.append('the canary in %s' % os.path.relpath(os.path.join(dp, f), data_root))
    return left


def unified_log(sim, since, pids=()):
    """The unified log since `since` (epoch seconds) of the app's processes (the app, its WebKit processes: a page's
    console lands in WebContent's) and its subsystem, every level (info, debug): its text, or '' when it could not be
    read."""
    pred = ('subsystem BEGINSWITH "app.kt.trainer" OR process == "App" OR process BEGINSWITH "com.apple.WebKit"'
            + ''.join(' OR processID == %d' % p for p in pids if isinstance(p, int) and p > 0))
    minutes = int((time.time() - since) / 60) + 2
    try:
        return sim.sh('xcrun', 'simctl', 'spawn', sim.udid, 'log', 'show', '--last', '%dm' % minutes, '--info', '--debug',
                      '--style', 'compact', '--predicate', pred, check=False, timeout=600)
    except (RuntimeError, subprocess.SubprocessError, OSError):
        return ''


def read_text(path):
    try:
        with open(path, encoding='utf-8', errors='replace') as f:
            return f.read()
    except OSError:
        return None


def canary_everywhere(check, scen, sim, canary, since, consoles=(), pids=(), extra_texts=(), log=None, what='the canary'):
    """The widened scan (build 63): the canary in no line of the unified log since the run began (the app's processes and
    subsystem, info and debug), no console output the run kept (simctl --stdout/--stderr), no file of the app's data
    container or App Group (preferences plists, FPShell, FPStore, caches, HTTPStorages, tmp: whole, or 12 of its
    characters in a row, as UTF-8, UTF-16LE or UTF-16BE) but WebKit's LocalStorage, where kt_apikey lives by design, and
    no text of `extra_texts` [(name, text)]. Each read must have read something: an unread place proves nothing.
    `log`: the unified log's text when a scan before this one read it (the same run). The shared URL cache (URL_CACHE,
    its -wal and -shm) is read as any other file: from build 63 (round D, F2) no request of the app is kept there, the
    page's own included, so a canary there fails whoever sent it (url_cache_rows names the cached requests that hold it).
    `what`: the canary's name in the checks. Returns the log's text."""
    log = unified_log(sim, since, pids) if log is None else log
    lines = log.count('\n')
    check(scen, 'the unified log since the run began was read (the app\'s processes and subsystem: %d lines)' % lines, lines >= 20,
          log[:300])
    hits = text_hits(log, canary)
    check(scen, '%s is in no line of the unified log (whole or any %d of its characters in a row)' % (what, TEXT_WINDOW), not hits,
          [l[:200] for l in log.splitlines() if any(h in l for h in hits)][:4])
    read, bad = 0, []
    for tag, out, err in consoles:
        for path in (out, err):
            t = read_text(path)
            if t is None:
                bad.append('%s: unread (%s)' % (tag, os.path.basename(path)))
                continue
            read += 1
            bad += ['%s %s: %s' % (tag, os.path.basename(path), h) for h in text_hits(t, canary)]
    if consoles:
        check(scen, '%s is in no console output the app printed (%d files of %d launches, simctl --stdout and --stderr)' % (
            what, read, len(consoles)), read == 2 * len(consoles) and not bad, bad[:4])
    hits, counts, unread = scan_folders(container_roots(sim), canary)
    cache_files = {'data:' + os.path.normpath(URL_CACHE) + s for s in ('', '-wal', '-shm')}
    rows = url_cache_rows(sim.container(), canary) if any(w in cache_files for w, _p, _e in hits) else None
    areas = ', '.join('%s %d' % (k, v) for k, v in sorted(counts.items()))
    check(scen, '%s is in no file of the app\'s containers but WebKit\'s LocalStorage (%d files: %s)' % (
        what, sum(counts.values()), areas), sum(counts.values()) > 0 and not hits,
          {'hits': hits[:6], 'unread': unread[:6], 'cached requests': rows})
    if unread:
        check(scen, 'every file of the containers was read (%d not: links, over 64 MB, refused)' % len(unread), False, unread[:6])
    more = [(name, h) for name, text in extra_texts for h in text_hits(text, canary)]
    if extra_texts:
        check(scen, '%s is in none of %s' % (what, ', '.join(n for n, _t in extra_texts)), not more, more[:4])
    return log


def canary_scan(c):
    """Contract 5 K4: the canary typed into the key field, and saved by CONNECT, is in no probe log of the run, whole or in
    any 8 characters of its random part; build 63 widens it (canary_everywhere): the unified log, typeKey's console, every
    file of the containers but WebKit's LocalStorage."""
    hits = []
    for tag, raw in c.logs:
        hits += ['%s: %s' % (tag, p if p != c.canary else 'the whole canary') for p in text_hits(raw, c.canary)]
    def events(raw):
        for l in raw.splitlines():
            try:
                yield json.loads(l)
            except ValueError:
                continue
    typed = any(type(e) is dict and e.get('ev') == 'type' and e.get('kind') == 'key' and e.get('via') == 'keys'
                for _, raw in c.logs for e in events(raw))
    c.check('canary', 'the canary was typed into the key field (else the scan below proves nothing)', typed, None)
    c.check('canary', 'the canary typed into the key field is in no probe log of the run (%d logs, whole or any 8 of its characters)' % len(c.logs),
            not hits, hits[:5])
    c.sim.terminate()
    canary_everywhere(c.check, 'canary', c.sim, c.canary, c.t0, c.consoles)


def aggregates(c):
    rows = [(s, shellst(e).get('leftWindow'), shellst(e).get('leftWindowAny')) for s, e in c.states]
    c.check('window', 'no state saw the web view leave its window (leftWindow and leftWindowAny 0, %d states)' % len(rows),
            rows and all(a == 0 and b == 0 for _, a, b in rows), sorted({s for s, a, b in rows if a or b}))
    vis = [(s, page(e).get('visEvents')) for s, e in c.states if s not in c.away]
    c.check('window', 'no visibilitychange in any state outside the background trip', all(v in ([], None) for _, v in vis),
            sorted({s for s, v in vis if v}))
    sp = [p for s, e in c.states for p in shape(e, STATE, 'state')]
    tabs = [(s, e) for s, e in c.states if root(e).get('kind') == 'tabs' and root(e).get('fellBack') is None]
    mode = [s for s, e in tabs if not (page(e).get('tabsMode') is True and page(e).get('fpTabsClass') is True
                                       and (page(e).get('vars') or {}).get('barUp') and page(e).get('tabsDisplay') == 'none')]
    c.check('reports', 'under a live tab root every state says tabs mode (tabsMode, html.fp-tabs, #tabs hidden, --fp-bar-up set)',
            tabs and not mode, sorted(set(mode)))
    c.check('reports', 'every state of the run carries contract 15.3\'s reports with their types (%d states)' % len(c.states), not sp, sp[:6])
    # The shell's counters (About's, kept across launches) see what one document's visEvents cannot: a page that went
    # hidden in use and was replaced, a web view that left its window in an earlier document. State to state, in run
    # order, each moves only where a step moves it: strays by one at the stray launch; hidden and leftAny on the
    # background trip.
    moved, prev = [], None
    for s, e in c.states:
        cur = counter_totals(e)
        for k in COUNTERS if prev else ():
            if cur[k] != prev[k]:
                ok = (k == 'strays' and s == 'stray' and cur[k] == prev[k] + 1) or (k in ('hidden', 'leftAny') and s in c.away)
                if not ok:
                    moved.append('%s (%s): %s %s -> %s' % (s, e.get('label'), k, prev[k], cur[k]))
        prev = cur
    c.check('window', 'the shell\'s fault counters (%s) moved only where a step moves them (%d states)' % (', '.join(COUNTERS), len(c.states)),
            c.states and not moved, moved[:6])


COUNTERS = ('hidden', 'leftAny', 'leftWindow', 'markers', 'trips', 'strays')


def counter_totals(e):
    cs = ((shellst(e).get('status') or {}).get('counters') or {})
    return {k: (cs.get(k) or {}).get('total', 0) for k in COUNTERS}


def shell_folder(sim):
    return sim.path('Library', 'Application Support', 'FPShell')


def put_back_shell(sim, saved):
    """The shell's folder as the run found it (the app ended): the decline, switches, policy copy and markers it held."""
    sim.terminate()
    live = shell_folder(sim)
    if os.path.isdir(live):
        shutil.rmtree(live)
    if saved is not None:
        shutil.copytree(saved, live)


# The shell's UserDefaults copies live in the app's preferences, which the simulator's cfprefsd holds. They are read and
# written through that daemon: `defaults` spawned in the simulator with the app's data container as its home
# (SIMCTL_CHILD_HOME and SIMCTL_CHILD_CFFIXED_USER_HOME, as the app's own process has it), so the domain it names is the
# app's own. What it reads is what the app's next launch reads, and the app reads what it writes (measured on iOS 27.0,
# 2026-11-10: an app's write read back 0.3 s after its launch ended, and on disk by then; a draft written this way stood
# in the next launch's composer). A `defaults` spawned without the container as its home names another file
# (<device>/data/Library/Preferences/<bundle id>.plist), which the app's UserDefaults reads too: nothing is written there.
# So that a simulator where the home does not carry the domain is noticed, every read is held to the container's plist.
# The daemon is never stopped (these helpers stopped it around a plist edit until T21's review): after a stop of
# com.apple.cfprefsd.xpc.daemon the phone's appearance no longer reaches apps until SpringBoard starts again or the
# phone reboots. `simctl ui appearance dark` is stored and read back and every launch stays light, so each "phone dark"
# launch that followed on that boot, of any tool, ran on a light phone.

def prefs_defaults(sim, *args):
    """`defaults <args>` in the simulator on the app's own preferences: its stdout's bytes (RuntimeError when it fails)."""
    home = sim.container()
    env = dict(os.environ, SIMCTL_CHILD_HOME=home, SIMCTL_CHILD_CFFIXED_USER_HOME=home)
    r = subprocess.run(['xcrun', 'simctl', 'spawn', sim.udid, 'defaults', *args], capture_output=True, timeout=180, env=env)
    if r.returncode != 0:
        raise RuntimeError('defaults %s: %s' % (' '.join(args[:3]), (r.stderr or r.stdout).decode('utf-8', 'replace').strip()[:300]))
    return r.stdout


def prefs_on_disk(sim, keys=SHELL_PREFS):
    """The copies in the container's plist as it is on disk now (cfprefsd writes a change there within a second): key ->
    value, or None when the file does not read (caught mid-write)."""
    p = sim.path('Library', 'Preferences', BID + '.plist')
    d = {}
    if os.path.exists(p):
        try:
            with open(p, 'rb') as f:
                d = plistlib.load(f)
        except (OSError, ValueError):
            return None
    return {k: d.get(k) for k in keys}


def read_shell_prefs(sim, keys=SHELL_PREFS, most=15):
    """The copies as the app's next launch reads them (the app ended): key -> bytes, None when absent. Read through the
    daemon and held to the container's plist, which must say the same within `most` s: RuntimeError otherwise (where
    `defaults` does not reach the app's own domain, nothing may be kept or put back through it)."""
    out = prefs_defaults(sim, 'export', BID, '-')
    try:
        d = plistlib.loads(out) if out.strip() else {}
    except ValueError as e:
        raise RuntimeError('defaults export %s: not a property list (%s)' % (BID, e))
    got = {k: d.get(k) for k in keys}
    t0 = time.time()
    while True:
        disk = prefs_on_disk(sim, keys)
        if disk == got:
            return got
        if time.time() - t0 >= most:
            break
        time.sleep(0.5)
    diff = sorted(k for k in keys if (disk or {}).get(k) != got.get(k))
    raise RuntimeError('the app\'s preferences as the simulator\'s cfprefsd gives them are not the container\'s plist (%s differ after '
                       '%d s): `defaults` with the container as its home does not name the app\'s domain here' % (', '.join(diff) or 'unread', most))


def put_back_shell_prefs(sim, found):
    """The copies as found (the app ended), every other key of the app's preferences left as the run left it (the store's
    own copies follow its database, which the run did not put back). Only a copy that differs is written."""
    now = read_shell_prefs(sim, tuple(found))
    for k, v in found.items():
        if now.get(k) == v:
            continue
        if v is None:
            prefs_defaults(sim, 'delete', BID, k)
        elif isinstance(v, bytes) and v:
            prefs_defaults(sim, 'write', BID, k, '-data', v.hex())
        else:
            raise RuntimeError('%s was found as %s, not as Data: not put back' % (k, type(v).__name__))


def found_totals(found):
    try:
        cs = json.loads(found['fp.shell.counters'] or b'{}')
    except ValueError:
        cs = {}
    return {k: (cs.get(k) or {}).get('total', 0) for k in COUNTERS}


def screens_word(e):
    st = (shellst(e).get('status') or {}).get('screens') or {}
    return {k: short(v, ('on', 'off', 'why', 'canReset', 'trip')) for k, v in st.items()}


def check_put_back(c, saved, found):
    """What the run changed in the shell's own state, put back and proven: the folder and the copies as found, then
    one launch that reads them (the switches and every screen's word as the run's first state had them, the counters'
    totals as found), then both put back once more (that launch leaves its crash markers) and the copies read back."""
    sim, s = c.sim, 'restore'
    put_back_shell(sim, saved)
    put_back_shell_prefs(sim, found)
    if c.states:
        start = c.states[0][1]
        ev = c._launch('asFound', [[wait(1200), state('as found'), DONE]], (), 90, None, 'done')
        e = ev.state('as found')
        got = {'switches': (shellst(e).get('status') or {}).get('switches'), 'screens': screens_word(e), 'counters': counter_totals(e)}
        want = {'switches': (shellst(start).get('status') or {}).get('switches'), 'screens': screens_word(start), 'counters': found_totals(found)}
        c.check(s, 'the next launch reads the shell\'s state as the run found it: its switches and every screen\'s word as at the run\'s '
                   'start, the counters\' totals as found', e and got == want, {'got': got, 'want': want})
    put_back_shell(sim, saved)
    put_back_shell_prefs(sim, found)
    now = read_shell_prefs(sim)
    c.check(s, 'the shell\'s UserDefaults copies (%s) as found' % ', '.join(SHELL_PREFS), now == found,
            sorted(k for k in SHELL_PREFS if now.get(k) != found.get(k)))


def app_print(app):
    """What --no-install compares: the build number and the hashes of the executables and the bundled page."""
    out = {}
    for rel in ('App', 'App.debug.dylib', 'public/index.html', 'Info.plist'):
        p = os.path.join(app, rel)
        if os.path.exists(p):
            with open(p, 'rb') as f:
                out[rel] = hashlib.sha256(f.read()).hexdigest()[:16]
    return out


def self_test():
    """No simulator: the canary's pieces, the text and bytes readers in every encoding, the container walk (WebKit's
    LocalStorage and the steps files left out, everything else read: preferences, FPShell, FPStore, caches, HTTPStorages,
    tmp, the App Group), the console and log checks on made-up texts, and how each reports a read that read nothing."""
    bad, n = [], [0]

    def case(what, ok, detail=''):
        n[0] += 1
        print('%s  %s%s' % ('ok  ' if ok else 'FAIL', what, (' -- %s' % (detail,))[:600] if not ok else ''))
        if not ok:
            bad.append(what)
    can = new_canary()
    rand = can[len(CANARY_PREFIX):]
    case('a canary: sk-ant-test- and 16 letters and digits', can.startswith(CANARY_PREFIX) and len(rand) == 16 and all(ch in ALNUM for ch in rand), can)
    # the native Progress' report and events say kinds and numbers, never what an id carries of the owner
    right = {'mode': 'native', 'visit': False, 'path': ['lift'], 'card': None, 'blocks': ['month', 'rows'], 'controls': ['mon.back', 'day:#1', 'delete:session:#1', 'goal.bench'],
             'month': 0, 'ask': None, 'picks': None, 'rev': 4, 'y': 0.0}
    case('the native Progress\' report: right as it is, and null with no tab root', shape(right, PROGRESS) == [] and maybe(PROGRESS)(None) is None, shape(right, PROGRESS))
    for what, change in (('a lift named', {'controls': ['lift:Bench Press']}), ('a log\'s number and day', {'controls': ['edit:run:1700000000005:2026-12-23']}),
                         ('a lift named by another kind', {'controls': ['records:Bench Press']}), ('a page with the lift it is of', {'path': ['lift:Bench Press']}),
                         ('a card with its day', {'card': 'day:2026-12-23'}), ('a block with a name', {'blocks': ['rows', 'Bench Press']}),
                         ('a question no log has', {'ask': 'rename'}), ('no place', {'y': 'top'})):
        case('and each fault is found: ' + what, len(shape(dict(right, **change), PROGRESS)) == 1, shape(dict(right, **change), PROGRESS))
    # the native Log's report: Progress' with a place, a day and a form, by their kinds
    form = {'kind': 'run', 'fields': ['number', 'time', 'choice'], 'typed': 2, 'live': True, 'fault': None, 'saving': False, 'filling': False}
    glass = dict(right, path=[], controls=['place:#1', 'strip:#7', 'thisweek'], place='sport', day='none', form=form)
    case('the native Log\'s report: right with a form over it and with none, on a day and off the days, and null with no tab root',
         shape(glass, LOG) == [] and shape(dict(glass, form=None, place='workout', day='today'), LOG) == [] and maybe(LOG)(None) is None, shape(glass, LOG))
    for what, change in (('a place with the activity it is of', {'place': 'sport:tennis'}), ('a day by its date', {'day': '2026-12-23'}),
                         ('a form with the activity it is of', {'form': dict(form, kind='activity:tennis')}), ('a form whose field says what was typed', {'form': dict(form, fields=['number', '5.2 km'])}),
                         ('a form that says what was typed where it counts it', {'form': dict(form, typed='5.2')}), ('a fault with its words', {'form': dict(form, fault='A run needs a distance')}),
                         ('a form with no word on its saving', {'form': {k: v for k, v in form.items() if k != 'saving'}}), ('a weigh-in by its number', {'controls': ['delete:weight:1700000000011']})):
        case('and each fault is found: ' + what, len(shape(dict(glass, **change), LOG)) == 1, shape(dict(glass, **change), LOG))
    # a Log that is the page's own has no model: its report leaves place and day out (ProgressStore.describeGlass)
    web = {k: v for k, v in dict(glass, mode='web', form=None, controls=[]).items() if k not in ('place', 'day')}
    in_state = lambda v: shape({'log': v}, {'log': STATE['log']})
    case('a Log that is the page\'s own says no place and no day, and its report is right without them; a native one says both',
         in_state(web) == [] and in_state(glass) == [] and in_state(None) == [] and len(in_state(dict(web, mode='native'))) == 1,
         [in_state(web), in_state(dict(web, mode='native'))])
    case('a place with no day, or a day with no place, is a fault whichever Log it is',
         all(len(in_state(dict(w, **one))) == 1 for w in (web, dict(web, mode='native')) for one in ({'place': 'workout'}, {'day': 'today'})),
         [in_state(dict(web, place='workout')), in_state(dict(web, mode='native', day='today'))])
    # the native workout's report and the native programme's: words, counts and heights
    shown = {'kind': 'plan', 'read': True, 'missing': False, 'week': 3, 'now': 3, 'rows': 4, 'lift': None, 'list': None, 'set': False, 'working': None, 'outcomes': {'programme.read': 'done'},
             'events': ['programme.at there sent', 'programme.read plan sent', 'programme.read plan: done', 'programme.act save sent', 'programme.act save: refused invalid', 'leaves its stack'],
             'top': None, 'sheet': None, 'reach': 0.0, 'over': 60.0, 'taps': ['foot.order', 'menu.place#2', 'menu.0.log.out', 'add'], 'days': [4, 3, 0], 'places': 3, 'movable': True, 'had': 0, 'can': None, 'pages': 1}
    case('the native programme\'s report: right as it is, and null with no page of it on the glass', shape(shown, PROGRAMME) == [] and maybe(PROGRAMME)(None) is None, shape(shown, PROGRAMME))
    for what, change in (('an exercise in what can be pressed', {'taps': ['off:3/Push/Bench Press']}), ('an exercise in what was asked for', {'events': ['programme.act save:3/Push/Bench Press sent']}),
                         ('an exercise in what is at work', {'working': 'save:3/Push/Bench Press'}), ('a number in place of whether anything was typed', {'lift': '225'}),
                         ('a page it has not', {'kind': 'library'}), ('no word on its sheet', {'sheet': 'open'})):
        case('and each fault is found: ' + what, len(shape(dict(shown, **change), PROGRAMME)) == 1, shape(dict(shown, **change), PROGRAMME))
    lifting = {'place': 'full', 'full': True, 'small': False, 'accessory': False, 'visit': False, 'over': 120.0, 'sheet': 'up', 'sheetTall': 402.0, 'awake': True, 'go': False,
               'taps': ['rest.less', 'menu.finish', 'lift.swap'], 'made': True, 'onScreen': True, 'marker': 'workout', 'store': {'size': 'full'}}
    case('the native workout\'s report: right as it is, and null with none of its own; a place it has not, or an exercise in what can be pressed, is a fault', shape(lifting, WORKOUT) == []
         and maybe(WORKOUT)(None) is None and all(len(shape(dict(lifting, **x), WORKOUT)) == 1 for x in ({'place': 'over'}, {'taps': ['swap:Bench Press']})), shape(lifting, WORKOUT))
    asked = dict({'ev': 'programme.press', 't': 1, 'wall': 1, 'appState': 0}, ok=True, what='lift', counted=True)
    case('a press on the programme says what kind it was and whether it counted, and nothing more', EVENTS['programme.press'](asked) is None and EVENTS['programme.press'](dict(asked, id='Bench Press'))
         and EVENTS['programme.press']({**{k: v for k, v in asked.items() if k not in ('ok', 'what', 'counted')}, 'ok': False, 'error': 'a sheet is over it'}) is None, EVENTS['programme.press'](asked))
    lpress = dict({'ev': 'log.press', 't': 1, 'wall': 1, 'appState': 0}, ok=True, id='delete:weight:#1', kind='tap', length=None)
    case('a press on the Log says its control by its place in the list; a weigh-in\'s number, a value, or a name in an error\'s list is a fault',
         EVENTS['log.press'](lpress) is None and EVENTS['log.press'](dict(lpress, id='delete:weight:1700000000011')) and EVENTS['log.press'](dict(lpress, value='181.4'))
         and EVENTS['log.press']({**lpress, 'ok': False, 'error': 'nothing', 'id': 'lift:', 'controls': ['lift:Bench Press']}) and True, EVENTS['log.press'](lpress))
    case('a state\'s report of the Log is held to its shape where the state is read: a place with the activity it is of is a fault there, a Log right as it is and none are not',
         len(shape({'log': dict(glass, place='sport:tennis')}, {'log': STATE['log']})) == 1 and shape({'log': glass}, {'log': STATE['log']}) == []
         and shape({'log': None}, {'log': STATE['log']}) == [], shape({'log': dict(glass, place='sport:tennis')}, {'log': STATE['log']}))
    case('a press on the Log says its kind in the probe\'s own words: any other word (a lift\'s name where the kind goes) is a fault',
         EVENTS['log.press'](dict(lpress, kind='Bench Press')) and EVENTS['log.press'](dict(lpress, kind=None)) and all(EVENTS['log.press'](dict(lpress, kind=k)) is None for k in ('tap', 'goal', 'ask', 'answer', 'glass', 'pick')),
         EVENTS['log.press'](dict(lpress, kind='Bench Press')))
    case('the row a launch opens a page by: the week\'s where the screen has it, else the first workout\'s, none where neither stands',
         log_row(['place:#1', 'workout:#1', 'thisweek']) == ('thisweek', 'thisweek') and log_row(['place:#1', 'workout:#1', 'workout:#2']) == ('workout:#1', 'workout')
         and log_row(['place:#1', 'starter']) == (None, None) and log_row(None) == (None, None))
    case('the Log tab offered and drawn by the page is a fault, as one drawn natively and not offered',
         tab_wrong(['tabs', 'log'], 'log', True) == '' and tab_wrong(['tabs'], 'log', False) == '' and tab_wrong(['tabs', 'log'], 'log', False) and tab_wrong(['tabs'], 'log', True) and True)
    # the Log's launch itself, on a made-up launch whose Log tab is the page's and which the flag does not offer: build 66's
    # launch passes each of its checks (the binary has no native Log), build 67's fails (it has, and the tab root of iOS 26+
    # this tool runs on shows the page's)
    def log_played(build, mode='web'):
        made = [dict(ev=n, ok=False, error='no native Log') for n in ('log.press', 'log.scroll', 'log.back', 'log.retap', 'log.close', 'log.wait')]
        made.append({'ev': 'state', 'label': 'main', 'log': {'mode': mode, 'visit': False, 'path': [], 'card': None, 'form': None, 'place': 'workout', 'day': 'today'},
                     'page': {'flag': {'screens': ['coach', 'coachHome', 'progress', 'settings', 'tabs']}}, 'shell': {'root': {'kind': 'tabs', 'log': {'mode': mode}}}})
        rows = []

        class Rep:
            def fact(self, *a):
                pass

            def check(self, scen, name, ok, detail=''):
                rows.append((bool(ok), name))
                return ok
        with tempfile.TemporaryDirectory() as app:
            if build is not None:
                with open(os.path.join(app, 'Info.plist'), 'wb') as f:
                    plistlib.dump({'CFBundleVersion': build}, f)

            class Made:
                rep, opts = Rep(), argparse.Namespace(app=app)

                def check(self, scen, name, ok, detail=''):
                    return self.rep.check(scen, name, ok, detail)

                def launch(self, scen, name, phases, **kw):
                    return Events(made)
            scen_log(Made())
        return rows
    case('the Log\'s launch on a build before 67 whose Log tab is the page\'s, not offered: each of its checks passes, as before',
         log_played('66') and all(ok for ok, _ in log_played('66')) and all(ok for ok, _ in log_played('61')), log_played('66'))
    for what, build in (('build 67', '67'), ('a later build', '70'), ('an app whose build number cannot be read', None), ('a build number that is no number', '6x')):
        lost = [name for ok, name in log_played(build) if not ok]
        case('the same launch on %s fails: the Log tab is the iPhone\'s own from build 67 on' % what, len(lost) == 1 and 'build' in lost[0], (lost, log_played(build)))
    # the same rule for the two native tabs before the Log: Settings from build 65, Progress from build 66
    case('a tab that is the page\'s is owed from the build that has the native one: Settings from 65, Progress from 66, the Log from 67; nothing is owed below, nor of a native tab; an unread build number is owed',
         [bool(tab_owed(*x)) for x in (('settings', 64, False), ('settings', 65, False), ('progress', 65, False), ('progress', 66, False), ('log', 66, False), ('log', 67, False),
                                        ('settings', 70, True), ('progress', None, True), ('progress', None, False), ('settings', None, False))]
         == [False, True, False, True, False, True, False, False, True, True], [tab_owed(*x) for x in (('settings', 65, False), ('progress', 66, False), ('progress', None, False))])

    def tab_played(scen, events, build):
        rows = []

        class Rep:
            def fact(self, *a):
                pass

            def check(self, scen, name, ok, detail=''):
                rows.append((bool(ok), name))
                return ok
        with tempfile.TemporaryDirectory() as app:
            if build is not None:
                with open(os.path.join(app, 'Info.plist'), 'wb') as f:
                    plistlib.dump({'CFBundleVersion': build}, f)

            class Made:
                rep, opts = Rep(), argparse.Namespace(app=app)

                def check(self, scen, name, ok, detail=''):
                    return self.rep.check(scen, name, ok, detail)

                def launch(self, scen, name, phases, **kw):
                    return Events(events)
            scen(Made())
        return rows
    offers = {'flag': {'screens': ['coach', 'coachHome', 'tabs']}}
    web_set = [dict(ev=n, ok=False, error='no native Settings') for n in ('settings.press', 'settings.back', 'settings.retap')] + [
        {'ev': 'state', 'label': 'list', 'settings': {'mode': 'web', 'visit': False, 'path': [], 'rows': []}, 'page': offers, 'shell': {'root': {'kind': 'tabs', 'settings': {'mode': 'web'}}}}]
    front = lambda tab: {'ev': 'tabs', 'tab': tab, 'native': False, 'page': True, 'ground': True, 'bar': True}
    web_prg = [dict(ev=n, ok=False, error='no native Progress') for n in ('progress.press', 'progress.scroll', 'progress.back', 'progress.retap', 'progress.close', 'progress.wait')] + [
        front('log'), front('progress'),
        {'ev': 'state', 'label': 'main', 'progress': {'mode': 'web', 'visit': False, 'path': [], 'card': None, 'blocks': [], 'controls': []}, 'page': offers,
         'shell': {'root': {'kind': 'tabs', 'progress': {'mode': 'web'}, 'log': {'mode': 'web'}}}}]
    for tab, scen, events, first_build in (('Settings', scen_settings, web_set, 65), ('Progress', scen_progress, web_prg, 66)):
        before = tab_played(scen, events, str(first_build - 1))
        case('%s\' launch on a build before %d whose tab is the page\'s, not offered: each of its checks passes, as before' % (tab, first_build),
             len(before) >= 3 and all(ok for ok, _ in before), before)
        for what, build in (('build %d' % first_build, str(first_build)), ('a later build', '70'), ('an app whose build number cannot be read', None)):
            lost = [name for ok, name in tab_played(scen, events, build) if not ok]
            case('the same launch on %s fails: the %s tab is the iPhone\'s own from build %d on' % (what, tab, first_build), len(lost) == 1 and 'build' in lost[0], lost)
    press = dict({'ev': 'progress.press', 't': 1, 'wall': 1, 'appState': 0}, ok=True, id='goal.bench', kind='goal', length=3)
    judge = EVENTS['progress.press']
    case('a press says its control and its value\'s length; the value itself, or a lift\'s name in an error\'s list, is a fault',
         judge(press) is None and judge(dict(press, value='185')) and judge(dict(press, id='lift:Bench Press'))
         and judge({**press, 'ok': False, 'error': 'nothing', 'id': 'lift:', 'controls': ['lift:Bench Press']}) and True, judge(press))
    case('a tab the binary offers and the page draws is a fault, and so is one nobody offered or no flag read',
         [tab_wrong(*x) for x in ((['tabs', 'progress'], 'progress', True), (['tabs'], 'progress', False))] == ['', '']
         and all(tab_wrong(*x) for x in ((['tabs', 'progress'], 'progress', False), (['tabs'], 'progress', True), (None, 'progress', False), (None, 'progress', True))))
    ps8, ps12 = canary_pieces(can), canary_pieces(can, BYTES_WINDOW)
    case('its pieces: the whole canary and 9 windows of 8 (text), 5 of 12 (files)', ps8[0] == can and len(ps8) == 10 and len(ps12) == 6
         and all(len(p) == 8 for p in ps8[1:]) and all(len(p) == 12 for p in ps12[1:]), (len(ps8), len(ps12)))
    # the marks round the pieces are none a canary can hold: between two letters, 7 of its characters read as 8 whenever
    # the canary's next one was that letter (1 run in 31 failed so, on a canary whose 11th character was y)
    case('a text holding 8 of its characters in a row is a hit; 7 are not', text_hits('-' + rand[3:11] + '.', can) == [rand[3:11]]
         and text_hits('-' + rand[3:10] + '.', can) == [], (text_hits('-' + rand[3:11] + '.', can), text_hits('-' + rand[3:10] + '.', can)))
    for made in ('abcdefghijylmnop', 'abxdefghijklmnop'):   # the two canaries the old marks failed on
        case('and on a canary whose characters beside the 7 are the letters x or y (%s)' % made, text_hits('-' + made[3:11] + '.', CANARY_PREFIX + made) == [made[3:11]]
             and text_hits('-' + made[3:10] + '.', CANARY_PREFIX + made) == [], text_hits('-' + made[3:10] + '.', CANARY_PREFIX + made))
    for enc in ENCODINGS:
        case('a file holding 12 of its characters as %s is a hit, named so' % enc, (rand[2:14], enc) in bytes_hits(b'\0\1' + rand[2:14].encode(enc) + b'\xff', can), enc)
    case('a file holding 11 is not; nor one with the key split by a byte', bytes_hits(rand[:11].encode(), can) == []
         and bytes_hits((rand[:6] + '\0' + rand[6:]).encode(), can) == [], bytes_hits(rand[:11].encode(), can))

    class FakeSim:
        udid = 'self-test'

        def __init__(self, data, group, log=''):
            self.data, self.group, self.log = data, group, log

        def container(self):
            return self.data

        def sh(self, *a, **_k):
            if 'get_app_container' in a:
                return self.group + '\n'
            if 'log' in a:
                return self.log
            return ''
    with tempfile.TemporaryDirectory() as d:
        data, group = os.path.join(d, 'data'), os.path.join(d, 'group')
        files = {
            ('data', 'Library/Preferences/app.kt.trainer.plist'): plistlib.dumps({'fp.policy': b'{"v":1}', 'fpDraft.coach': 'words'}, fmt=plistlib.FMT_BINARY),
            ('data', 'Library/Application Support/FPShell/switches.json'): b'{"tabs":true}',
            ('data', 'Library/Application Support/FPStore/store.sqlite'): b'SQLite format 3\0' + 'kt_theme'.encode('utf-16-le'),
            ('data', 'Library/Caches/app.kt.trainer/Cache.db'): b'cache',
            ('data', 'Library/HTTPStorages/app.kt.trainer/httpstorages.sqlite'): b'hsts',
            ('data', 'Library/WebKit/WebsiteData/Default/s/s/LocalStorage/localstorage.sqlite3'): ('kt_apikey' + can).encode('utf-16-le'),
            ('data', 'Documents/fp-probe/selftest-01-typeKey.json'): json.dumps({'phases': [[{'op': 'type', 'text': can}]]}).encode(),
            ('data', 'Documents/fp-probe/selftest-01-typeKey.jsonl'): b'{"ev":"type","length":28}\n',
            ('data', 'tmp/scratch'): b'nothing',
            ('group', 'Library/Preferences/group.app.kt.trainer.plist'): plistlib.dumps({'summary': 'week'}),
        }
        for (root, rel), b in files.items():
            p = os.path.join(data if root == 'data' else group, rel)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, 'wb') as f:
                f.write(b)
        sim = FakeSim(data, group)
        hits, counts, unread = scan_folders(container_roots(sim), can)
        case('a clean container: no hit, LocalStorage and the steps files left out, every other area read (both containers)',
             not hits and not unread and sum(counts.values()) == 8 and counts.get('data:Library/Application Support/FPShell') == 1
             and counts.get('data:Library/Application Support/FPStore') == 1 and counts.get('data:Library/Preferences') == 1
             and counts.get('data:Library/Caches') == 1 and counts.get('data:Library/HTTPStorages') == 1 and counts.get('data:tmp') == 1
             and counts.get('data:Documents') == 1 and counts.get('group:Library/Preferences') == 1, (hits, counts, unread))
        plants = [('data', 'Library/Preferences/app.kt.trainer.plist', plistlib.dumps({'k': can}, fmt=plistlib.FMT_BINARY), 'utf-8'),
                  ('data', 'Library/Preferences/app.kt.trainer.plist', plistlib.dumps({'k': can + '\u00e9'}, fmt=plistlib.FMT_BINARY), 'utf-16-be'),
                  ('data', 'Library/Application Support/FPShell/log.txt', ('x' + rand[1:13]).encode(), 'utf-8'),
                  ('data', 'Library/Caches/app.kt.trainer/Cache.db', can.encode('utf-16-le'), 'utf-16-le'),
                  ('data', 'Library/Application Support/FPStore/journal', can.encode(), 'utf-8'),
                  ('group', 'pendingShare.json', json.dumps({'comment': can}).encode(), 'utf-8')]
        for root, rel, b, enc in plants:
            p = os.path.join(data if root == 'data' else group, rel)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            was = open(p, 'rb').read() if os.path.exists(p) else None
            with open(p, 'wb') as f:
                f.write(b)
            hits, _c, _u = scan_folders(container_roots(sim), can)
            case('the canary planted in %s:%s (%s) is found there' % (root, rel, enc),
                 any(w == '%s:%s' % (root, os.path.normpath(rel)) and e == enc for w, _p, e in hits), hits[:3])
            if was is None:
                os.remove(p)
            else:
                with open(p, 'wb') as f:
                    f.write(was)
        rows = []

        def check(scen, name, ok, detail=''):
            rows.append((name, bool(ok), detail))
            return ok
        out1, err1 = os.path.join(d, 'a.stdout'), os.path.join(d, 'a.stderr')
        for p, t in ((out1, 'fp: ping ok v1\n'), (err1, '')):
            with open(p, 'w') as f:
                f.write(t)
        sim.log = ''.join('2026-11-24 12:00:%02d App[1:2] coach: line %d\n' % (i % 60, i) for i in range(40))
        canary_everywhere(check, 'x', sim, can, time.time() - 60, [('t', out1, err1)])
        case('a clean run passes the four widened checks (the log read, nothing in it, the console, the files)',
             len(rows) == 4 and all(ok for _n, ok, _d in rows), rows)
        del rows[:]
        sim.log = sim.log + '2026-11-24 12:01:00 App[1:2] stream: headers x-api-key ' + can[:20] + '\n'
        with open(err1, 'w') as f:
            f.write('key ' + rand[4:12])
        canary_everywhere(check, 'x', sim, can, time.time() - 60, [('t', out1, err1)])
        case('a log line or a console line holding a piece fails, the line named', [ok for _n, ok, _d in rows] == [True, False, False, True]
             and 'x-api-key' in str(rows[1][2]) and rand[4:12] in str(rows[2][2]), rows)
        del rows[:]
        sim.log = ''
        os.remove(out1)
        canary_everywhere(check, 'x', sim, can, time.time() - 60, [('t', out1, err1)])
        case('a log that read nothing and a console file that is not there fail (unread proves nothing)', rows[0][1] is False
             and rows[2][1] is False and 'unread' in str(rows[2][2]), rows)
        del rows[:]
        canary_everywhere(check, 'x', sim, can, time.time() - 60, [], extra_texts=[('the stand-in\'s records', '{"key": true, "x": "%s"}' % can)])
        case('a text handed in (the stand-in\'s records) is read too', rows[-1][1] is False and 'stand-in' in rows[-1][0], rows[-1:])
        # the shared URL cache (CFNetwork's Cache.db): from build 63 (round D, F2) no request of the app is kept there at
        # all, the page's own included
        sim.log = ''.join('2026-11-25 11:00:%02d App[1:2] coach: line %d\n' % (i % 60, i) for i in range(40))
        cache = os.path.join(data, URL_CACHE)

        def drop_cache():
            for suf in ('', '-wal', '-shm'):
                if os.path.exists(cache + suf):
                    os.remove(cache + suf)

        def url_cache(reqs, other=b''):
            drop_cache()
            con = sqlite3.connect(cache)
            con.execute('CREATE TABLE cfurl_cache_response (entry_ID INTEGER PRIMARY KEY, request_key TEXT)')
            con.execute('CREATE TABLE cfurl_cache_blob_data (entry_ID INTEGER PRIMARY KEY, response_object BLOB, request_object BLOB)')
            con.execute('CREATE TABLE cfurl_cache_receiver_data (entry_ID INTEGER PRIMARY KEY, receiver_data BLOB)')
            for i, req in enumerate(reqs, 1):
                con.execute('INSERT INTO cfurl_cache_response VALUES (?, ?)', (i, 'http://127.0.0.1:%d/v1/messages' % (62000 + i)))
                con.execute('INSERT INTO cfurl_cache_blob_data VALUES (?, ?, ?)', (i, b'resp', req))
            if other:
                con.execute('INSERT INTO cfurl_cache_receiver_data VALUES (?, ?)', (1, other))
            con.commit()
            con.close()
        page_req = plistlib.dumps({'Array': [{'x-api-key': can, 'anthropic-dangerous-direct-browser-access': 'true', 'Accept': '*/*'}]},
                                  fmt=plistlib.FMT_BINARY)
        native_req = plistlib.dumps({'Array': [{'x-api-key': can, 'Accept': '*/*'}]}, fmt=plistlib.FMT_BINARY)
        url_cache([page_req, b'another request'])
        case('the shared URL cache read from its database: the request that holds the canary, with or without the browser header',
             url_cache_rows(data, can) == [(1, 'http://127.0.0.1:62001/v1/messages', True)] and url_cache_rows(data, new_canary()) == []
             and url_cache_rows(os.path.join(d, 'nowhere'), can) is None, url_cache_rows(data, can))
        case('and every request it holds, the canary or not, each with whether the page sent it (the browser header)',
             url_cache_requests(data) == [(1, 'http://127.0.0.1:62001/v1/messages', True), (2, 'http://127.0.0.1:62002/v1/messages', False)]
             and url_cache_requests(os.path.join(d, 'nowhere')) == [], url_cache_requests(data))
        del rows[:]
        canary_everywhere(check, 'x', sim, can, time.time() - 60, [])
        case('a canary the page\'s own request left in the shared URL cache fails the scan (strict: build 63 keeps no request there), '
             'the cached request named', [ok for _n, ok, _d in rows] == [True, True, False] and 'Cache.db' in str(rows[2][2])
             and "'cached requests': [(1, 'http://127.0.0.1:62001/v1/messages', True)]" in str(rows[2][2]), rows)
        del rows[:]
        url_cache_empty(check, 'x', sim, 'after the launch')
        case('a cache holding requests fails url_cache_empty, the page\'s own among them named so', rows[0][1] is False
             and '2 request(s)' in str(rows[0][2]) and "62001/v1/messages (the page's own)" in str(rows[0][2]), rows)
        del rows[:]
        url_cache([b'another request'], other=can.encode())
        canary_everywhere(check, 'x', sim, can, time.time() - 60, [])
        case('a hit in the cache\'s file that no cached request holds fails as well', rows[2][1] is False, rows)
        del rows[:]
        drop_cache()
        url_cache_empty(check, 'x', sim, 'after the launch')
        with open(cache, 'wb') as f:
            pass
        url_cache_empty(check, 'x', sim, 'after the launch')
        url_cache([])
        url_cache_empty(check, 'x', sim, 'after the launch')
        with open(cache, 'wb') as f:
            f.write(b'not a database at all, 32 bytes or more of it, here and there')
        url_cache_empty(check, 'x', sim, 'after the launch')
        case('url_cache_empty passes with no Cache.db, an empty file and a cache with no request; a file that is no database fails it',
             [ok for _n, ok, _d in rows] == [True, True, True, False] and 'unreadable' in str(rows[3][2]), rows)
        del rows[:]
        drop_cache()

        def replaced_in_wal(first):
            """A cache in WAL mode whose row 1 held `first`, then a request without the canary (the same URL replaced
            within one launch), copied while its connection is open (a close would checkpoint the WAL away)."""
            drop_cache()
            src = os.path.join(d, 'wal-src.db')
            for suf in ('', '-wal', '-shm'):
                if os.path.exists(src + suf):
                    os.remove(src + suf)
            con = sqlite3.connect(src)
            con.execute('PRAGMA journal_mode=WAL')
            con.execute('CREATE TABLE cfurl_cache_response (entry_ID INTEGER PRIMARY KEY, request_key TEXT)')
            con.execute('CREATE TABLE cfurl_cache_blob_data (entry_ID INTEGER PRIMARY KEY, response_object BLOB, request_object BLOB)')
            con.execute('INSERT INTO cfurl_cache_response VALUES (1, ?)', ('http://127.0.0.1:63403/v1/messages',))
            con.execute('INSERT INTO cfurl_cache_blob_data VALUES (1, ?, ?)', (b'resp', first))
            con.commit()
            con.execute('UPDATE cfurl_cache_blob_data SET request_object = ? WHERE entry_ID = 1',
                        (plistlib.dumps({'Array': [{'x-api-key': PROBE_KEY, 'anthropic-dangerous-direct-browser-access': 'true'}]}),))
            con.commit()
            for suf in ('', '-wal'):
                shutil.copy2(src + suf, cache + suf)
            con.close()
        replaced_in_wal(page_req)
        states = wal_states(open(cache, 'rb').read(), open(cache + '-wal', 'rb').read())
        case('a request replaced within the WAL is read from the earlier state that held it (wal_states: the main file, then '
             'each commit)', len(states) >= 3 and url_cache_rows(data, can) == [(1, 'http://127.0.0.1:63403/v1/messages', True)]
             and bytes_hits(open(cache + '-wal', 'rb').read(), can), (len(states), url_cache_rows(data, can)))
        canary_everywhere(check, 'x', sim, can, time.time() - 60, [])
        case('so the canary the page\'s own request left in the WAL fails the scan, the cached request named',
             rows[2][1] is False and '63403' in str(rows[2][2]), rows)
        del rows[:]
        replaced_in_wal(native_req)
        canary_everywhere(check, 'x', sim, can, time.time() - 60, [])
        case('and one a request without the browser header left there fails as well', rows[2][1] is False, rows)
        del rows[:]
        drop_cache()
        # the planted old cache (round D, F2): CFNetwork's own schema, one request in the main file and one only in the WAL,
        # a body under fsCachedData; all of it must be gone after a launch of build 63
        pcan = new_canary()
        planted = plant_url_cache(data, pcan)
        pdir = os.path.join(data, URL_CACHE_DIR)
        st0 = wal_states(open(cache, 'rb').read(), open(cache + '-wal', 'rb').read())
        with tempfile.TemporaryDirectory() as d2:   # opened as SQLite opens it (CFNetwork's way): the WAL's request is read
            for suf in ('', '-wal', '-shm'):
                shutil.copyfile(cache + suf, os.path.join(d2, 'Cache.db' + suf))
            con = sqlite3.connect(os.path.join(d2, 'Cache.db'))
            seen_rows = con.execute('SELECT entry_ID, request_key FROM cfurl_cache_response ORDER BY entry_ID').fetchall()
            uv = con.execute('PRAGMA user_version').fetchone()[0]
            jm = con.execute('PRAGMA journal_mode').fetchone()[0]
            tables = sorted(r[0] for r in con.execute("SELECT name FROM sqlite_master WHERE type = 'table'"))
            con.close()
        fsf = [k for k in planted['files'] if 'fsCachedData' in k]
        case('the planted cache is CFNetwork\'s: its schema and user_version 203, WAL mode, a request in the main file and one only '
             'in the WAL (SQLite reads both), each holding the canary as its key; its fsCachedData body holds it too',
             seen_rows == [(1, 'http://127.0.0.1:9/v1/messages'), (2, 'http://127.0.0.1:10/v1/messages')] and uv == CFURL_USER_VERSION
             and jm == 'wal' and tables == ['cfurl_cache_blob_data', 'cfurl_cache_receiver_data', 'cfurl_cache_response', 'sqlite_sequence']
             and len(st0) == 2 and url_cache_rows(data, pcan) == [(1, 'http://127.0.0.1:9/v1/messages', True), (2, 'http://127.0.0.1:10/v1/messages', True)]
             and len(fsf) == 1 and bytes_hits(open(os.path.join(data, fsf[0]), 'rb').read(), pcan)
             and bytes_hits(open(cache + '-wal', 'rb').read(), pcan) and sorted(os.path.basename(k) for k in planted['files'] if 'fsCachedData' not in k) == ['Cache.db', 'Cache.db-shm', 'Cache.db-wal'],
             (seen_rows, uv, jm, tables, len(st0), url_cache_rows(data, pcan), planted))
        left = planted_left(data, planted)
        case('untouched, all of the planted cache is left: its four files named, the canary found in each that holds it',
             sum(1 for x in left if x.endswith('still there')) == 4 and sum(1 for x in left if x.startswith('the canary in')) == 3, left)
        for suf in ('', '-wal', '-shm'):
            os.remove(cache + suf)
        left = planted_left(data, planted)
        case('with the database\'s files gone and the fsCachedData body left, that body is named (still there, the canary in it)',
             left == ['%s still there' % fsf[0], 'the canary in %s' % fsf[0]], left)
        shutil.rmtree(os.path.join(pdir, 'fsCachedData'))
        with open(cache, 'wb') as f:
            pass
        case('all of it gone (a new empty Cache.db in its place is another file) reads as gone', planted_left(data, planted) == [], planted_left(data, planted))
        os.makedirs(os.path.join(pdir, 'WebKit', 'NetworkCache'), exist_ok=True)
        with open(os.path.join(pdir, 'WebKit', 'NetworkCache', 'copy'), 'wb') as f:
            f.write(pcan.encode('utf-16-le'))
        case('the canary in any other file under the Caches folder is named', planted_left(data, planted)
             == ['the canary in %s' % os.path.join(URL_CACHE_DIR, 'WebKit', 'NetworkCache', 'copy')], planted_left(data, planted))
        shutil.rmtree(os.path.join(pdir, 'WebKit'))
        drop_cache()
        canary_everywhere(check, 'x', sim, can, time.time() - 60, [], log='only one line\n')
        case('a log handed in is the one judged (not read again)', rows[0][1] is False and 'one line' in str(rows[0][2]), rows[:1])
        for suf in ('', '-wal', '-shm'):
            if os.path.exists(cache + suf):
                os.remove(cache + suf)
    # What a run puts back, the three page scripts run as the page runs them (Node when the Mac has it): a phone that never
    # backed up, a run's logs on it, the put-back, and the backup the page writes by itself at its next paint, with its two
    # stamps (28 Dec 2026: progress-routes.py's put-back on a new container failed on them, and every run after it stopped).
    if shutil.which('node'):
        store = {'kt_week_monday': '2026-12-28', 'kt_note': 'a\ud83d'}
        steps = [['snap', SNAP_JS, {}], ['write', {'kt_sessions': '[1]', 'kt_week_monday': 'x', 'kt_last_autobackup': 'd', 'kt_last_autobackup_hash': '1'}],
                 ['put', RESTORE_JS, {'keyKind': 'none'}], ['write', {'kt_last_autobackup': 'd', 'kt_last_autobackup_hash': '2', 'kt_last_open': '9', 'kt_wch_log': '[]'}],
                 ['same', SAME_JS, {}], ['write', {'kt_runs': '[]', 'kt_note': 'b'}], ['left', SAME_JS, {}]]
        js = '''var o = JSON.parse(require('fs').readFileSync(0, 'utf8')), m = new Map(Object.entries(o.store)), out = {}, snap = null;
var localStorage = { get length() { return m.size; }, key: function (i) { return Array.from(m.keys())[i]; }, getItem: function (k) { return m.has(k) ? m.get(k) : null; }, setItem: function (k, v) { m.set(k, String(v)); }, removeItem: function (k) { m.delete(k); } };
function getCustomRoutine() { return {}; } function render() {}
var gone = [];   // what the store held each time the page put a workout away
function _runnerInProgress() { return m.has('kt_runner_draft'); }
function _runnerDraftGone() { m.delete('kt_runner_draft'); gone.push(Array.from(m.keys()).filter(function (k) { return k !== 'kt_apikey'; })); }
var began = [];   // each week and Monday a run set, on a Wednesday
function _programmeStarted() { return '2026-12-30' >= m.get('kt_week_monday'); } function getMondayISO() { return '2026-12-28'; }
function _setWeek(n, mon) { m.set('kt_week', String(n)); m.set('kt_week_monday', mon); began.push([n, mon]); }
(async function () {
  for (var s of o.steps) {
    if (s[0] === 'write') { Object.keys(s[1]).forEach(function (k) { m.set(k, s[1][k]); }); continue; }
    var a = Object.assign({ probeKey: o.key, snap: snap }, s[2]);
    out[s[0]] = await (new (Object.getPrototypeOf(async function () {}).constructor)('args', 'localStorage', 'getCustomRoutine', 'render', '_runnerInProgress', '_runnerDraftGone', '_programmeStarted', 'getMondayISO', '_setWeek', s[1]))(a, localStorage, getCustomRoutine, render, _runnerInProgress, _runnerDraftGone, _programmeStarted, getMondayISO, _setWeek);
    if (s[0] === 'snap') snap = out.snap.snap;
  }
  console.log(JSON.stringify({ out: out, now: Array.from(m.keys()).sort(), monday: m.get('kt_week_monday'), gone: gone, began: began }));
})();'''
        r = subprocess.run(['node', '-e', js], input=json.dumps({'store': store, 'steps': steps, 'key': PROBE_KEY}), capture_output=True, text=True)
        try:
            got = json.loads(r.stdout)
        except ValueError:
            got = {'out': {}, 'error': r.stderr[-300:]}
        same, left = (got['out'].get(k) or {} for k in ('same', 'left'))
        case('what a run wrote is put back, and the page\'s own stamps (its visit, its log, its last backup) are no leftover',
             same.get('diff') == [] and same.get('compared') == 2 and same.get('key') == 'none' and got.get('monday') == '2026-12-28', got)
        case('a value that is not back and one that was added are named', left.get('diff') == ['kt_note', 'kt_runs (added)'], got)
        # A workout the run before left under way (29 Dec 2026: the shell's last drill leaves one, and native-chat's combos,
        # which hold the bar at its own 83, met it 139 high forty times, the workout's small bar over it on every tab).
        store = {'kt_week_monday': '2026-12-28', 'kt_runner_draft': '{"session":"Push"}'}
        steps = [['snap', SNAP_JS, {}], ['write', {'kt_note': 'x'}], ['put', RESTORE_JS, {'keyKind': 'none'}], ['same', SAME_JS, {}]]
        r = subprocess.run(['node', '-e', js], input=json.dumps({'store': store, 'steps': steps, 'key': PROBE_KEY}), capture_output=True, text=True)
        try:
            got = json.loads(r.stdout)
        except ValueError:
            got = {'out': {}, 'error': r.stderr[-300:]}
        snap, same = (got['out'].get(k) or {} for k in ('snap', 'same'))
        case('a workout left under way is put away for the run, by the page\'s own way, and is back at the end',
             snap.get('workout') is True and got.get('gone') == [['kt_week_monday']] and same.get('diff') == [] and same.get('compared') == 2, got)
        case('a programme that has begun is left as it stands', got.get('began') == [] and snap.get('ahead') is False, got)
        # A programme that only begins next Monday (30 Dec 2026: tab-glass's ninth launch leaves one, and this step's own starter
        # programme is one too: no day of this week is in it, and native-chat asks for one by its route, eight times).
        store = {'kt_week_monday': '2027-01-04', 'kt_week': '1'}
        r = subprocess.run(['node', '-e', js], input=json.dumps({'store': store, 'steps': steps, 'key': PROBE_KEY}), capture_output=True, text=True)
        try:
            got = json.loads(r.stdout)
        except ValueError:
            got = {'out': {}, 'error': r.stderr[-300:]}
        snap, same = (got['out'].get(k) or {} for k in ('snap', 'same'))
        case('a programme that only begins next Monday has begun this week for the run, and begins next Monday again at the end',
             snap.get('ahead') is True and got.get('began') == [[1, '2026-12-28']] and got.get('monday') == '2027-01-04' and same.get('diff') == [] and same.get('compared') == 2, got)
    if bad:
        print('probe-selftest self-test: %d of %d cases wrong' % (len(bad), n[0]))
        return 1
    print('probe-selftest self-test: %d cases, every one as expected' % n[0])
    return 0


def hold_sim_lock():
    """Re-runs this script under tests/tools/simlock.sh's hold of the paired simulators (a hold of this run's caller
    counts: simlock takes it as held)."""
    if os.environ.get('FP_SELFTEST_LOCKED') == '1':
        return
    env = dict(os.environ, FP_SELFTEST_LOCKED='1')
    script = '. "$1"; shift; simlock probe-selftest; "$@"'
    os.execvpe('bash', ['bash', '-c', script, 'bash', os.path.join(HERE, 'simlock.sh'), sys.executable, os.path.abspath(__file__),
                        *sys.argv[1:]], env)


def main():
    ap = argparse.ArgumentParser(description='The probe\'s self-test (T15): ShellProbe\'s steps and reports in the real app.')
    ap.add_argument('--phone', help='the simulator\'s UDID (an iPhone of an iOS 26+ runtime: the paired one)')
    ap.add_argument('--app', help='the Debug App.app to install (tests/tools/fp-build.sh selftest builds one)')
    ap.add_argument('--self-test', action='store_true', help='the canary scanners on made-up files and logs (no simulator)')
    ap.add_argument('--no-install', action='store_true', help='run the app the phone holds: it must be --app\'s')
    ap.add_argument('--only', default='', help='launches to run, comma separated (%s); prepare and restore always run' % ','.join(ORDER))
    ap.add_argument('--out', default='', help='where the probe logs are copied (default screenshots/out/probe-selftest/<runtime>)')
    opts = ap.parse_args()
    if opts.self_test:
        sys.exit(self_test())
    if not opts.phone or not opts.app:
        ap.error('--phone and --app are needed (or --self-test)')
    only = [x for x in opts.only.split(',') if x]
    unknown = [x for x in only if x not in ORDER]
    if unknown:
        ap.error('unknown launch(es): %s (known: %s)' % (', '.join(unknown), ', '.join(ORDER)))
    if not os.path.isdir(opts.app) or not os.path.exists(os.path.join(opts.app, 'Info.plist')):
        ap.error('no app at %s' % opts.app)
    hold_sim_lock()
    sim = Sim(opts.phone)
    sim.boot()
    rt, name = sim.runtime()
    try:
        major = int(rt.split('-')[1])
    except (IndexError, ValueError):
        major = 0
    if major < 26:
        print('probe-selftest: %s runs %s: the tab root (and so most of the probe\'s steps) needs iOS 26 or later' % (name, rt))
        sys.exit(2)
    out = os.path.abspath(opts.out) if opts.out else os.path.join(REPO, 'screenshots', 'out', 'probe-selftest', rt)   # absolute: the canary's console paths go to simctl (Sim.launch)
    os.makedirs(out, exist_ok=True)
    if opts.no_install:
        try:
            have = sim.sh('xcrun', 'simctl', 'get_app_container', opts.phone, BID).strip()
        except RuntimeError:
            have = ''
        mine, theirs = app_print(opts.app), app_print(have) if have else {}
        if not have or mine != theirs:
            diff = sorted(k for k in set(mine) | set(theirs) if mine.get(k) != theirs.get(k)) or ['no app installed']
            print('probe-selftest: --no-install: the app on %s is not %s (%s differ): run without --no-install' % (opts.phone, opts.app, ', '.join(diff)))
            sys.exit(2)
    else:
        sim.install(opts.app)
    rep = Report('%s %s' % (name, rt))
    print('== the probe\'s self-test on %s (%s, %s), app %s' % (name, rt, opts.phone, opts.app), flush=True)
    c = Ctx(sim, rep, opts, out)
    t0 = time.time()
    sim.terminate()
    pdir = sim.path('Documents', 'fp-probe')
    old = [f for f in (os.listdir(pdir) if os.path.isdir(pdir) else []) if f.startswith('selftest-')]
    for f in old:   # an earlier run's steps and logs: this run's logs are the only ones of their name
        os.remove(os.path.join(pdir, f))
    saved = None
    tmp = tempfile.mkdtemp(prefix='probe-selftest-')
    if os.path.isdir(shell_folder(sim)):
        saved = os.path.join(tmp, 'FPShell')
        shutil.copytree(shell_folder(sim), saved)
    rep.fact('prepare', 'the shell\'s folder kept to put back (%s)' % (', '.join(sorted(os.listdir(saved))) if saved else 'none yet'))
    found = read_shell_prefs(sim)
    rep.fact('prepare', 'the shell\'s UserDefaults copies kept to put back (%s)' % ', '.join(
        '%s %s' % (k, 'absent' if v is None else '%d bytes' % len(v)) for k, v in found.items()))
    up = False
    try:
        try:
            up = scen_prepare(c)
        except Exception as e:  # noqa: BLE001 -- a launch that breaks is a failure; restore still runs
            import traceback
            traceback.print_exc()
            rep.check('prepare', 'ran to the end', False, repr(e)[:300])
        if up:
            for scen in ORDER:
                if only and scen not in only:
                    continue
                print('-- %s' % scen, flush=True)
                try:
                    globals()['scen_' + scen](c)
                except Exception as e:  # noqa: BLE001
                    import traceback
                    traceback.print_exc()
                    rep.check(scen, 'ran to the end', False, repr(e)[:300])
        print('-- restore', flush=True)
        try:
            scen_restore(c)
        except Exception as e:  # noqa: BLE001
            import traceback
            traceback.print_exc()
            rep.check('restore', 'ran to the end', False, repr(e)[:300])
    finally:
        try:
            check_put_back(c, saved, found)
        except Exception as e:  # noqa: BLE001 -- the folder and the copies still go back
            import traceback
            traceback.print_exc()
            rep.check('restore', 'the shell\'s state put back and read back', False, repr(e)[:300])
            put_back_shell(sim, saved)
            put_back_shell_prefs(sim, found)
        shutil.rmtree(tmp, ignore_errors=True)
        pdir = sim.path('Documents', 'fp-probe')
        for p in [os.path.join(pdir, tag + '.json') for tag in c.tags] + c.extra:
            if os.path.exists(p):
                os.remove(p)
    rep.fact('restore', 'the shell\'s folder and UserDefaults copies put back as found; the steps files and the share\'s JPEG removed '
                        '(the logs stay, and are copied to %s)' % out)
    if up and (not only or 'typeKey' in only) and c.key_kind != 'other':
        canary_scan(c)
    if up:
        aggregates(c)
    print('== %s: %d checks, %d failed, %.0f s' % (rep.label, len(rep.rows), len(rep.failed), time.time() - t0), flush=True)
    for scen, nm, ok, detail in rep.failed:
        print('   FAILED [%s] %s -- %s' % (scen, nm, json.dumps(detail, default=str)[:600] if detail not in ('', None) else ''))
    sys.exit(1 if rep.failed else 0)


if __name__ == '__main__':
    main()
