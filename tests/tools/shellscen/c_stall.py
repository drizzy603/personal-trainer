"""Build 63's cancel at the page's death (round D, F1: DESIGN section 8 round D, D7's trigger at a new main-frame load).

  wckill-stall  wckill-stream's launch (tests/tools/coach-stub.py streams a long reply slowly through -fpApiBase, the
                question sent from the native composer, the WebContent killed once the chat draws the reply being
                written), but every WebContent process of the simulator is held stopped (SIGSTOP from the host) from the
                kill for HOLD seconds, so the next document cannot start before then. Checked: the hold held (the
                process that runs the next document read stopped while held, it is not the one killed, the release came
                no sooner than HOLD - 0.5 s after the kill, and the next document started after it), without which the
                close check would measure the WebContent's restart again; and then wckill-stream's own checks
                (b_stream.judge): typing replies on, the turn live before the kill, a new document, the stand-in saw the
                stream closed within KILL_BOUND s of the kill and before its last event (the shell's own doing: it
                cancels a document's attempts when its web view is asked for a new main-frame load, as Capacitor's
                reload answers the death, F1), nothing sent again, the live text gone on the new boot's model, and once
                the processes are let go the new document's chat works (a question streams from the new boot, its
                coachFetch answers done 200, the reply lands). Both roots.

Until F1's fix the shell cancels a killed document's attempt only when the next document starts (ShellBridge's
documentStarted), so with the hold the close follows the release (9.6 s after the kill on 25 Nov, iOS 27.0, the stream
24 of 136 events into a dead document) and the close check fails: the fix's proof on the old code.

SELF_TEST(case) (native-shell.py --self-test runs it): the hold on a made-up process table (what it stops, when it lets
go), and the scenario's judging on a made-up launch that went right, then with one fault at a time.
"""
import importlib.util
import json
import os
import signal
import subprocess
import sys
import time

try:
    import native_shell as shell
    from native_shell import js, mark, state, step, wait
except ImportError:   # pragma: no cover -- only when the file is run on its own; native-shell.py registers itself first
    shell = None
    js = mark = state = step = wait = None

S_STALL = 'wckill-stall'
HOLD = 8.0             # seconds the WebContent processes are held stopped from the kill
HOLD_SLACK = 0.5       # the release may come this much sooner than HOLD after the kill's wall time (the host reads the kill late)
NONCE = 'probe-stream-stall-1'
NONCE2 = 'probe-stream-stall-2'


def _stream():
    """b_stream (wckill-stream): its question, reply, stand-in and judging. native-shell.py loads it before this module
    (file-name order); on its own it is loaded here under the loader's name."""
    name = 'shellscen_b_stream'
    if name not in sys.modules:
        spec = importlib.util.spec_from_file_location(name, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'b_stream.py'))
        mod = importlib.util.module_from_spec(spec)
        sys.modules[name] = mod
        spec.loader.exec_module(mod)
    return sys.modules[name]


def ps_rows():
    """[(pid, ppid, stat, command)] of the host's processes (the simulator's are among them)."""
    out = subprocess.run(['ps', '-axo', 'pid=,ppid=,stat=,command='], capture_output=True, text=True).stdout
    rows = []
    for line in out.splitlines():
        parts = line.strip().split(None, 3)
        if len(parts) == 4 and parts[0].isdigit() and parts[1].isdigit():
            rows.append((int(parts[0]), int(parts[1]), parts[2], parts[3]))
    return rows


def sim_launchd(udid, rows):
    """The pid of the simulator's own launchd (launchd_sim, its command naming the device's UDID), else None."""
    for pid, _ppid, _stat, cmd in rows:
        if 'launchd_sim' in cmd and udid in cmd:
            return pid
    return None


def webcontents(launchd, rows):
    """{pid: stat} of the WebContent processes the simulator's launchd started."""
    return {pid: stat for pid, ppid, stat, cmd in rows if ppid == launchd and 'com.apple.WebKit.WebContent' in cmd}


class Hold:
    """The launch's `during`: once the probe's log holds its killWebContent, every WebContent process of the simulator
    (the one the reload starts, and any started while held) is stopped, and HOLD s after the host read the kill all are
    let go (SIGCONT). Each held pid keeps when it was stopped and the stat ps read for it while held ('T...': stopped).
    release() lets every held process go; it runs again in the scenario's finally, so nothing stays stopped."""

    def __init__(self, udid, hold=HOLD, ps=ps_rows, kill=os.kill, clock=time.time):
        self.udid, self.hold, self.ps, self.kill, self.clock = udid, hold, ps, kill, clock
        self.launchd = None
        self.seen = None        # when the host read the kill (epoch s)
        self.held = {}          # pid -> {'at': epoch s, 'stat': the stat read while held, or 'gone'}
        self.released = None    # when every held process was let go (epoch s)
        self.errors = []

    def __call__(self, ev):
        if self.released is not None:
            return
        if self.seen is None:
            if not ev.first('killWebContent'):
                return
            self.seen = self.clock()
        rows = self.ps()
        if self.launchd is None:
            self.launchd = sim_launchd(self.udid, rows)
            if self.launchd is None:
                self.errors.append('no launchd_sim naming %s' % self.udid)
        wc = webcontents(self.launchd, rows) if self.launchd else {}
        for pid, rec in self.held.items():
            if pid in wc:
                rec['stat'] = wc[pid]
            elif rec.get('stat') is None:
                rec['stat'] = 'gone'
        for pid in wc:
            if pid not in self.held:
                try:
                    self.kill(pid, signal.SIGSTOP)
                    self.held[pid] = {'at': self.clock(), 'stat': None}
                except ProcessLookupError:
                    pass
                except OSError as x:
                    self.errors.append('SIGSTOP %d: %r' % (pid, x))
        if self.clock() - self.seen >= self.hold:
            self.release()

    def release(self):
        for pid in self.held:
            try:
                self.kill(pid, signal.SIGCONT)
            except ProcessLookupError:
                pass
            except OSError as x:
                self.errors.append('SIGCONT %d: %r' % (pid, x))
        if self.released is None:
            self.released = self.clock()


def judge_hold(c, s, ev, hold):
    """The hold held: the next document's WebContent (its pid in the 'new document' state) read stopped while held, not
    the one killed (the 'live' state's), let go no sooner than HOLD - HOLD_SLACK s after the kill, and the next document
    started after the release."""
    k = ev.first('killWebContent') or {}
    kw = k.get('wall') / 1000.0 if isinstance(k.get('wall'), (int, float)) else None
    rel = lambda t: None if not isinstance(t, (int, float)) or kw is None else round(t - kw, 3)
    killed = shell.procs(ev.state('live')).get('web')
    new = shell.procs(ev.state('new document')).get('web')
    doc2 = next((e for e in ev.all('document') if (e.get('n') or 0) >= 2), {})
    doc_at = doc2.get('wall') / 1000.0 if isinstance(doc2.get('wall'), (int, float)) else None
    rec = hold.held.get(new) if isinstance(new, int) else None
    ok = (isinstance(killed, int) and isinstance(new, int) and new != killed and rec is not None
          and str(rec.get('stat') or '').startswith('T') and hold.released is not None and kw is not None
          and hold.released - kw >= hold.hold - HOLD_SLACK and doc_at is not None and doc_at > hold.released and not hold.errors)
    c.rep.check(s, 'the next document\'s WebContent was held stopped about %g s from the kill (read stopped while held, not the one '
                   'killed, let go no sooner than %g s after the kill, the next document started after the release)' % (hold.hold, hold.hold - HOLD_SLACK),
                ok, {'killed': killed, 'new': new, 'held': {p: {'at': rel(r.get('at')), 'stat': r.get('stat')} for p, r in hold.held.items()},
                     'hostReadKill': rel(hold.seen), 'released': rel(hold.released), 'newDocument': rel(doc_at), 'errors': hold.errors})


def scen_stall(c):
    s = S_STALL
    bs = _stream()
    stubs = bs._stub_module()
    stub = stubs.CoachStub({'turns': [{'match': bs.Q2, 'final': bs.TEXT2, 'stream': {'pace': 0.05, 'chunk': 8}},
                                      {'match': bs.Q, 'final': bs.TEXT, 'stream': {'pace': 0.5, 'chunk': 6}}]})
    stub.start()
    hold = Hold(c.sim.udid)
    steps1 = [wait(1500), js('stream', shell.STREAM_STATE_JS), state('before'),
              {'op': 'send', 'text': bs.Q, 'nonce': NONCE},
              step('waitCoach', label='live', until='live', ms=20000), js('words', bs.LIVE_WAIT_JS, n=12, ms=20000), state('live'),
              mark('stall-live-before-kill'), {'op': 'killWebContent'}]
    steps2 = [state('new document'), wait(4000), js('msgs', bs.MSGS_JS), state('after kill'), mark('stall-after-kill'), wait(3000), state('later'),
              {'op': 'send', 'text': bs.Q2, 'nonce': NONCE2}, step('waitCoach', label='landed', until='reply', ms=30000), wait(600),
              js('msgs after', bs.MSGS_JS), state('after send'), mark('stall-after-resend'),
              {'op': 'draft', 'text': ''}]
    try:
        ev = shell.shell_probe(c.sim, S_STALL, [steps1, steps2], args=['-devNav', 'coach/chat', '-fpApiBase', stub.base],
                               timeout=200 + HOLD, during=hold)
    finally:
        hold.release()   # nothing stays stopped, whatever ended the launch
        stub.stop()
    judge_hold(c, s, ev, hold)
    bs.judge(c, s, ev, stub.requests)


def SELF_TEST(case):
    """The hold on a made-up process table, then the judging on a made-up launch: one that went right passes every check,
    each fault fails its check (today's app: the close after the release)."""
    Events = shell.Events
    bs = _stream()
    U = 'AAAAAAAA-0000-4000-8000-000000000001'

    # the hold: a fake clock, process table and kill
    class Fake:
        def __init__(self):
            self.t, self.sent, self.stopped = 1000.0, [], set()
            self.rows = [(10, 1, 'Ss', '/sbin/launchd_sim /Library/Developer/CoreSimulator/Devices/%s/data/var/run/launchd_bootstrap.plist' % U),
                         (11, 1, 'Ss', '/sbin/launchd_sim /Library/Developer/CoreSimulator/Devices/OTHER/data/x.plist'),
                         (20, 10, 'Ss', '/Library/.../com.apple.WebKit.WebContent.xpc/com.apple.WebKit.WebContent'),
                         (21, 10, 'Ss', '/Library/.../com.apple.WebKit.Networking.xpc/com.apple.WebKit.Networking'),
                         (30, 11, 'Ss', '/Library/.../com.apple.WebKit.WebContent.xpc/com.apple.WebKit.WebContent')]

        def ps(self):
            return [(p, pp, 'T' if p in self.stopped else st, cmd) for p, pp, st, cmd in self.rows]

        def kill(self, pid, sig):
            self.sent.append((pid, sig))
            if sig == signal.SIGSTOP:
                self.stopped.add(pid)
            elif sig == signal.SIGCONT:
                self.stopped.discard(pid)

        def clock(self):
            return self.t
    f = Fake()
    h = Hold(U, ps=f.ps, kill=f.kill, clock=f.clock)
    h(Events([{'ev': 'state', 'label': 'live'}]))
    case('%s: before the kill the hold stops nothing' % S_STALL, not f.sent and h.seen is None, (f.sent, h.seen))
    kill_ev = Events([{'ev': 'killWebContent', 'wall': 1000000}])
    f.rows = [r for r in f.rows if r[0] != 20] + [(22, 10, 'Ss', '/Library/.../com.apple.WebKit.WebContent.xpc/com.apple.WebKit.WebContent')]
    h(kill_ev)
    case('%s: at the kill it stops the simulator\'s WebContent (the new one), not its Networking process nor another '
         'simulator\'s WebContent' % S_STALL, f.sent == [(22, signal.SIGSTOP)] and h.launchd == 10, (f.sent, h.launchd))
    f.t += 2
    f.rows.append((23, 10, 'Ss', '/Library/.../com.apple.WebKit.WebContent.xpc/com.apple.WebKit.WebContent'))
    h(kill_ev)
    case('%s: a WebContent started while held is stopped too, and the held one reads stopped' % S_STALL,
         (23, signal.SIGSTOP) in f.sent and h.held[22]['stat'] == 'T', (f.sent, h.held))
    f.t += 5.9
    h(kill_ev)
    case('%s: nothing is let go before HOLD s' % S_STALL, h.released is None and not any(s == signal.SIGCONT for _p, s in f.sent), f.sent)
    f.t += 0.2
    h(kill_ev)
    case('%s: at HOLD s every held process is let go, once' % S_STALL, h.released == f.t and sorted(p for p, s in f.sent if s == signal.SIGCONT) == [22, 23],
         (h.released, f.sent))
    n = len(f.sent)
    f.rows.append((24, 10, 'Ss', '/Library/.../com.apple.WebKit.WebContent.xpc/com.apple.WebKit.WebContent'))
    h(kill_ev)
    case('%s: after the release the hold stops nothing more' % S_STALL, len(f.sent) == n, f.sent[n:])
    lost = Hold('BBBBBBBB-0000-4000-8000-000000000002', ps=f.ps, kill=f.kill, clock=f.clock)
    lost(kill_ev)
    case('%s: a simulator with no launchd_sim of its own is an error of the hold (nothing stopped)' % S_STALL,
         not lost.held and lost.errors and 'no launchd_sim' in lost.errors[0], lost.errors)
    g = Fake()
    h2 = Hold(U, ps=g.ps, kill=g.kill, clock=g.clock)
    h2(kill_ev)
    h2.release()
    case('%s: release() (the finally) lets go what is held before HOLD s' % S_STALL, (20, signal.SIGCONT) in g.sent and not g.stopped, g.sent)

    # the judging: a made-up launch (W the kill's wall time in ms)
    W = 1795560000000

    def S(label, t, boot, web, live=None, loading=False, presented=True, documents=1):
        return {'ev': 'state', 'label': label, 't': t, 'page': {'fp': {'boot': boot}}, 'procs': {'web': web, 'net': 5},
                'shell': {'documents': documents, 'screens': {'coach': {'live': live or {}, 'loading': loading, 'boot': boot},
                                                              'screens': {'coach': {'presented': presented, 'boot': boot}}}}}

    def good():
        ev = [{'ev': 'js', 'label': 'stream', 'result': {'features': ['stream'], 'on': True, 'latch': ''}},
              S('before', 1, 'b0', 20), {'ev': 'page', 'method': 'coachFetch', 'boot': 'b0', 't': 2, 'answer': None},
              {'ev': 'waitCoach', 'label': 'live', 'met': True}, {'ev': 'js', 'label': 'words', 'result': {'met': True, 'chars': 30}},
              S('live', 3, 'b0', 20, {'id': 'r1', 'liveId': 'r1', 'chars': 30}, True), {'ev': 'killWebContent', 't': 4, 'wall': W},
              {'ev': 'newLoad', 'form': 'reload', 'cancelled': 1, 't': 4.04, 'wall': W + 40},
              {'ev': 'document', 'n': 2, 'wall': W + 9632},
              S('new document', 5, 'b1', 22, documents=2), {'ev': 'js', 'label': 'msgs', 'result': {'msgs': [{'role': 'user', 'content': bs.Q}]}},
              S('after kill', 6, 'b1', 22, documents=2), S('later', 7, 'b1', 22, documents=2),
              {'ev': 'page', 'method': 'coachFetch', 'boot': 'b1', 't': 8.5, 'answer': 'done', 'status': 200},
              {'ev': 'waitCoach', 'label': 'landed', 'met': True},
              {'ev': 'js', 'label': 'msgs after', 'result': {'msgs': [{'role': 'user', 'content': bs.Q}, {'role': 'user', 'content': bs.Q2},
                                                                      {'role': 'assistant', 'content': bs.TEXT2}], 'loading': False}},
              S('after send', 9, 'b1', 22, documents=2)]
        reqs = [{'tools': 17, 'question': bs.Q, 'kind': 'question', 'stream': True, 'ended': 'client-closed', 'closedAt': W / 1000.0 + 0.3,
                 'events': 12, 'planned': 136},
                {'tools': 17, 'question': bs.Q2, 'kind': 'question', 'stream': True, 'ended': 'complete', 'events': 9, 'planned': 9}]
        hd = Hold(U)
        hd.seen, hd.released = W / 1000.0 + 0.05, W / 1000.0 + 8.055
        hd.held = {20: {'at': W / 1000.0 + 0.05, 'stat': 'gone'}, 22: {'at': W / 1000.0 + 0.4, 'stat': 'Ts'}}
        return ev, reqs, hd

    class Rep:
        def __init__(self):
            self.rows, self.facts = [], []

        def check(self, scen, name, ok, detail=''):
            self.rows.append((name, bool(ok), detail))
            return ok

        def fact(self, scen, text):
            self.facts.append(text)

    def run(mutate=None):
        ev, reqs, hd = good()
        if mutate:
            mutate(ev, reqs, hd)
        c = type('C', (), {})()
        c.rep = Rep()
        e = Events(json.loads(json.dumps(ev)))
        judge_hold(c, S_STALL, e, hd)
        bs.judge(c, S_STALL, e, reqs)
        return [n for n, ok, _d in c.rep.rows if not ok], c.rep.rows

    def st(ev, label):
        return next(e for e in ev if e.get('ev') == 'state' and e.get('label') == label)
    bad, rows = run()
    case('%s: a made-up launch that went right passes every check (%d)' % (S_STALL, len(rows)), not bad and len(rows) == 9, rows)

    def one(why, part, mutate, most=1):
        f, _rows = run(mutate)
        case('%s: %s fails "%s..."' % (S_STALL, why, part), any(part in n for n in f) and len(f) <= most, f)
    # today's app (F1 open): the shell cancels at the next document's start, 17 ms after it, so after the release
    one('a close that follows the next document\'s start after the release (9.649 s)', 'closed within',
        lambda ev, r, h: r[0].update(closedAt=W / 1000.0 + 9.649))
    # the app before round D: no cancel at the reload, so the close follows the next document's start (25 Nov: 9.649 s)
    one('the app before round D (no newLoad reload; the close 17 ms after the next document)', 'closed within',
        lambda ev, r, h: (ev.remove(next(e for e in ev if e.get('ev') == 'newLoad')), r[0].update(closedAt=W / 1000.0 + 9.649)), most=2)
    one('a stream that ran on to its end', 'closed within', lambda ev, r, h: r[0].update(ended='complete', events=136, closedAt=None))
    one('the question sent again', 'nothing was sent again', lambda ev, r, h: r.append(dict(r[0], ended='complete')))
    one('nothing held (no WebContent stopped)', 'was held stopped', lambda ev, r, h: h.held.clear())
    one('the next document\'s WebContent never stopped (a process the hold missed)', 'was held stopped', lambda ev, r, h: h.held.pop(22))
    one('the held process never read stopped', 'was held stopped', lambda ev, r, h: h.held[22].update(stat='Ss'))
    one('let go 3 s after the kill', 'was held stopped', lambda ev, r, h: setattr(h, 'released', W / 1000.0 + 3))
    one('the next document started before the release', 'was held stopped', lambda ev, r, h: next(e for e in ev if e.get('ev') == 'document').update(wall=W + 7000))
    one('the new document on the killed process\'s pid', 'was held stopped',
        lambda ev, r, h: [st(ev, x)['procs'].update(web=20) for x in ('new document', 'after kill', 'later', 'after send')])
    one('a signal the host could not send', 'was held stopped', lambda ev, r, h: h.errors.append('SIGSTOP 22: PermissionError'))
    one('the new document\'s chat not working after the release', 'the new document\'s chat works',
        lambda ev, r, h: [e.update(met=False) for e in ev if e.get('label') == 'landed'])


SCENARIOS = [
    (S_STALL, scen_stall, 61, False),
]
