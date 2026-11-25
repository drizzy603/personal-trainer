"""Build 63's typing replies when the page dies mid-reply (DESIGN D7: a page restart mid-reply ends its request).

  wckill-stream  the stand-in for the Messages API (tests/tools/coach-stub.py on this Mac's loopback, -fpApiBase) streams a
                 long reply slowly (an event every half second); the probe sends a question from the native composer,
                 waits until the chat draws the reply being written (waitCoach live, and the page's live text holds some
                 words), then kills the WebContent (-[WKWebView _killWebContentProcess]: Capacitor reloads the page into a
                 new one). Checked: typing replies were on for the launch (the flag's features, the page's own test); the
                 turn streamed and was live before the kill; the kill made a new document; the stand-in saw the client
                 close the stream within KILL_BOUND seconds of the kill (its closedAt against the kill's wall time: the
                 shell cancels a boot's attempts when another boot's document starts or the old one is gone), before its
                 last event; nothing was sent again (one request for the question over the launch, one coachFetch, none
                 from the new document); the live text is gone (no live row, nothing loading) with the native chat still up
                 on the new boot's model. Both roots.

The rest of native-shell.py's chat and wckill scenarios keep the page's own stub (STUB_JS replaces fetch): their launches
pass -fpOffline and no -fpApiBase, so build 63's transport refuses the API's own URL (`offline`) and the page sends the
turn down its own fetch, where the stub answers, as before (tests/tools/launch-safety.py holds every launch to that).

SELF_TEST(case) (native-shell.py --self-test runs it): the scenario's judging on a made-up launch that went right, then
with one fault at a time.
"""
import importlib.util
import json
import os
import sys

try:
    import native_shell as shell
    from native_shell import js, mark, state, step, wait
except ImportError:   # pragma: no cover -- only when the file is run on its own; native-shell.py registers itself first
    shell = None
    js = mark = state = step = wait = None

S_KILL = 'wckill-stream'
KILL_BOUND = 2.0          # seconds: the stand-in sees the stream closed within this of the WebContent kill (DESIGN section 5)
Q = 'Probe: write slowly, the page dies while you type'
TEXT = ('A long reply written slowly, so the page can die while it types. ' * 12).strip()
NONCE = 'probe-stream-kill-1'
# Until the page's live text holds at least `n` characters (the turn's earlier rounds and this attempt's text blocks).
LIVE_WAIT_JS = r"""
var t0 = Date.now(), n = args.n || 1, L = '';
while (Date.now() - t0 < args.ms) {
  var T = window._fpStream && _fpStream.turn;
  L = (T && typeof _fpLiveText === 'function') ? _fpLiveText(T) : '';
  if (L.length >= n) return { met: true, chars: L.length, ms: Date.now() - t0 };
  await new Promise(function (r) { setTimeout(r, 50); });
}
return { met: false, chars: L.length, ms: Date.now() - t0 };
"""
MSGS_JS = r"""
return { msgs: coachMessages.slice(-6).map(function (m) { return { role: m.role, content: typeof m.content === 'string' ? m.content : '[blocks]',
  partial: !!m._partial, local: !!m._local, error: !!m._error }; }), loading: !!coachLoading };
"""


def _stub_module():
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    name = 'coach_stub'
    if name in sys.modules:
        return sys.modules[name]
    spec = importlib.util.spec_from_file_location(name, os.path.join(here, 'coach-stub.py'))
    mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod
    spec.loader.exec_module(mod)
    return mod


def _store(e):
    return shell.screens(e).get('coach') or {}


def _live(e):
    return _store(e).get('live') or {}


def kill_ends(rec, kill_wall_ms, bound=KILL_BOUND):
    """The kill ended the stand-in's stream: it saw the client close it within `bound` seconds after the kill's wall time
    (the same clock), before its last event. Returns (ok, what was seen)."""
    rec = rec or {}
    closed = rec.get('closedAt')
    lag = (closed - kill_wall_ms / 1000.0) if isinstance(closed, (int, float)) and isinstance(kill_wall_ms, (int, float)) else None
    ok = rec.get('ended') == 'client-closed' and lag is not None and -0.05 <= lag <= bound and (rec.get('events') or 0) < (rec.get('planned') or 0)
    return ok, {'ended': rec.get('ended'), 'lag': None if lag is None else round(lag, 3), 'events': rec.get('events'), 'planned': rec.get('planned'),
                'stream': rec.get('stream')}


def judge(c, s, ev, requests):
    """The scenario's checks on its launch's events and the stand-in's records."""
    sj = (ev.first('js', label='stream') or {}).get('result') or {}
    if not c.rep.check(s, 'typing replies are on for the launch (the flag\'s features [stream], the page\'s own test)',
                       sj.get('features') == ['stream'] and sj.get('on') is True, sj):
        return
    mine = [r for r in requests if r.get('tools') and (r.get('question') or '').startswith(Q[:200])]
    lv, b = ev.state('live'), ev.state('before')
    words = (ev.first('js', label='words') or {}).get('result') or {}
    c.rep.check(s, 'the turn streamed and the chat drew the reply being written before the kill (a live row, the page\'s live text '
                   'holding words)', bool(mine) and mine[0].get('stream') is True and _live(lv).get('id') and (_live(lv).get('chars') or 0) > 0
                and words.get('met') is True and (ev.first('waitCoach', label='live') or {}).get('met') is True,
                {'request': {k: (mine[0] if mine else {}).get(k) for k in ('stream', 'events', 'texts')}, 'live': _live(lv), 'words': words})
    a, later = ev.state('after kill'), ev.state('later')
    boot0, boot1 = shell.fp(b).get('boot'), shell.fp(a).get('boot')
    c.rep.check(s, 'the kill started a new document (a new boot)', boot0 and boot1 and boot0 != boot1 and (shell.shellst(a).get('documents') or 0) >= 2,
                {'boots': [boot0, boot1], 'documents': shell.shellst(a).get('documents')})
    k = ev.first('killWebContent') or {}
    ok, seen = kill_ends(mine[0] if mine else None, k.get('wall'))
    c.rep.check(s, 'the stand-in saw the stream closed within %g s of the WebContent kill, before its last event' % KILL_BOUND, ok, dict(seen, kill=k.get('wall')))
    # the probe hears a coachFetch once, at its final answer; the old document's may never answer (its attempt is
    # cancelled with the document), so at most one, and none of the new document's boot
    fetches = [e for e in shell.page_events(ev, 'coachFetch')]
    after = [e for e in fetches if boot1 and e.get('boot') == boot1]
    c.rep.check(s, 'nothing was sent again: one request for the question over the launch, at most one coachFetch heard, none of the new '
                   'document\'s', len(mine) == 1 and len(fetches) <= 1 and not after,
                {'requests': len(mine), 'coachFetch': [(e.get('boot'), e.get('answer'), e.get('reason')) for e in fetches]})
    gone = [x for x in (a, later) if x is not None]
    c.rep.check(s, 'the live text is gone after the new document\'s start: no live row, nothing loading, the native chat up on the new boot\'s model',
                len(gone) == 2 and all(not _live(x).get('id') and not _live(x).get('liveId') and _store(x).get('loading') is False
                                       and shell.coach(x).get('presented') and shell.coach(x).get('boot') == boot1 for x in gone),
                [{'live': _live(x), 'loading': _store(x).get('loading'), 'boot': shell.coach(x).get('boot'), 'presented': shell.coach(x).get('presented')}
                 for x in gone])
    msgs = ((ev.first('js', label='msgs') or {}).get('result') or {}).get('msgs') or []
    c.rep.fact(s, 'the new document\'s conversation ends %s; the stand-in wrote %s of %s events; the coachFetch answers %s' % (
        [(m.get('role'), (m.get('content') or '')[:40], 'part' if m.get('partial') else '') for m in msgs[-3:]],
        (mine[0] if mine else {}).get('events'), (mine[0] if mine else {}).get('planned'),
        [(e.get('answer'), e.get('reason'), e.get('code')) for e in fetches]))


def scen_kill(c):
    s = S_KILL
    stubs = _stub_module()
    stub = stubs.CoachStub({'turns': [{'match': Q, 'final': TEXT, 'stream': {'pace': 0.5, 'chunk': 6}}]})
    stub.start()
    steps1 = [wait(1500), js('stream', shell.STREAM_STATE_JS), state('before'),
              {'op': 'send', 'text': Q, 'nonce': NONCE},
              step('waitCoach', label='live', until='live', ms=20000), js('words', LIVE_WAIT_JS, n=12, ms=20000), state('live'),
              mark('stream-live-before-kill'), {'op': 'killWebContent'}]
    steps2 = [state('new document'), wait(4000), js('msgs', MSGS_JS), state('after kill'), mark('stream-after-kill'), wait(3000), state('later'),
              {'op': 'draft', 'text': ''}]
    try:
        ev = shell.shell_probe(c.sim, 'wckill-stream', [steps1, steps2], args=['-devNav', 'coach/chat', '-fpApiBase', stub.base], timeout=200)
    finally:
        stub.stop()
    judge(c, s, ev, stub.requests)


def SELF_TEST(case):
    """The scenario's judging with no simulator: a made-up launch that went right passes every check; each fault fails
    its check."""
    Events = shell.Events
    W = 1795560000000

    def S(label, t, boot, live=None, loading=False, presented=True, documents=1):
        return {'ev': 'state', 'label': label, 't': t, 'page': {'fp': {'boot': boot}},
                'shell': {'documents': documents, 'screens': {'coach': {'live': live or {}, 'loading': loading, 'boot': boot},
                                                              'screens': {'coach': {'presented': presented, 'boot': boot}}}}}

    def good():
        ev = [{'ev': 'js', 'label': 'stream', 'result': {'features': ['stream'], 'on': True, 'latch': ''}},
              S('before', 1, 'b0'), {'ev': 'page', 'method': 'coachFetch', 'boot': 'b0', 't': 2, 'answer': None},
              {'ev': 'waitCoach', 'label': 'live', 'met': True}, {'ev': 'js', 'label': 'words', 'result': {'met': True, 'chars': 30}},
              S('live', 3, 'b0', {'id': 'r1', 'liveId': 'r1', 'chars': 30}, True), {'ev': 'killWebContent', 't': 4, 'wall': W},
              S('new document', 5, 'b1', documents=2), {'ev': 'js', 'label': 'msgs', 'result': {'msgs': [{'role': 'user', 'content': Q}]}},
              S('after kill', 6, 'b1', documents=2), S('later', 7, 'b1', documents=2)]
        reqs = [{'tools': 17, 'question': Q, 'kind': 'question', 'stream': True, 'ended': 'client-closed', 'closedAt': W / 1000.0 + 0.8,
                 'events': 12, 'planned': 160}]
        return ev, reqs

    class Rep:
        def __init__(self):
            self.rows, self.facts = [], []

        def check(self, scen, name, ok, detail=''):
            self.rows.append((name, bool(ok), detail))
            return ok

        def fact(self, scen, text):
            self.facts.append(text)

    def run(mutate=None):
        ev, reqs = good()
        if mutate:
            mutate(ev, reqs)
        c = type('C', (), {})()
        c.rep = Rep()
        judge(c, S_KILL, Events(json.loads(json.dumps(ev))), reqs)
        return [n for n, ok, _d in c.rep.rows if not ok], c.rep.rows
    bad, rows = run()
    case('%s: a made-up launch that went right passes every check (%d)' % (S_KILL, len(rows)), not bad and len(rows) == 6, rows)
    ok, _ = kill_ends({'ended': 'client-closed', 'closedAt': W / 1000.0 + 1.9, 'events': 3, 'planned': 9}, W)
    no, _ = kill_ends({'ended': 'client-closed', 'closedAt': W / 1000.0 + 2.4, 'events': 3, 'planned': 9}, W)
    case('%s: a close seen 1.9 s after the kill ends the stream; 2.4 s after does not' % S_KILL, ok and not no)

    def one(why, part, mutate, most=2):
        f, rows = run(mutate)
        case('%s: %s fails "%s..."' % (S_KILL, why, part), any(part in n for n in f) and len(f) <= most, f)
    one('a stream closed 3 s after the kill', 'closed within', lambda ev, r: r[0].update(closedAt=W / 1000.0 + 3))
    one('a stream that ran to its end', 'closed within', lambda ev, r: r[0].update(ended='complete', events=160, closedAt=None))
    one('the question sent again', 'nothing was sent again', lambda ev, r: r.append(dict(r[0], ended='complete')))
    one('a coachFetch from the new document', 'nothing was sent again',
        lambda ev, r: ev.append({'ev': 'page', 'method': 'coachFetch', 'boot': 'b1', 't': 6.5}))
    one('a live row left after the kill', 'the live text is gone', lambda ev, r: ev[-1]['shell']['screens']['coach'].update(live={'id': 'r1', 'liveId': 'r1'}))
    # with no new boot the old document's coachFetch reads as the new one's and its model as another boot's: three checks
    one('no new document', 'a new document', lambda ev, r: [e['page']['fp'].update(boot='b0') for e in ev if e.get('label') in ('after kill', 'later')], most=3)
    f, _rows = run(lambda ev, r: ev[0]['result'].update(features=None, on=False))
    case('%s: a launch without typing replies stops at its first check' % S_KILL, len(f) == 1 and 'typing replies are on' in f[0], f)


SCENARIOS = [
    (S_KILL, scen_kill, 60, False),
]
