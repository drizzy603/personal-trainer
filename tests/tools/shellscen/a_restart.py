"""Build 62's restart flag (its proof run, R0, made on build 61's code before the fix): whether the scene's marks, sessionStorage's fp_tab and fp_chat,
outlive a restart of WebKit's processes while the app and its scene live, and what the next document's hello then counts
as a place the owner asked for (_photoAsked: a kept share's chat stays shut for it, counted as left).

The marks live in WebKit's Networking process and the scene (the tab root's selection, its seq, the pushed chat) in the
app's. A WebContent kill leaves the Networking process running; a restart that loses the Networking process too would
leave the scene and lose the marks (CLAUDE.md's gap for build 62: the page then boots on the scene's first tab, and
hello's selection, where the owner already was, reads as a move). Both are made here on demand, on the tab root:

  wckill-log  no -devNav, so the scene's first tab is Log. Launch 1: Progress tapped on the bar (fp_tab progress), then
              the WebContent killed (-[WKWebView _killWebContentProcess]: Capacitor reloads the page into a new one).
              Launch 2: Coach tapped and the hub's Open Chat pressed (the chat pushed on the Coach stack: fp_chat t),
              then the WebContent killed.
  wckill-net  the same two launches, the Networking process ended with the WebContent in one turn (ShellProbe's
              killNetwork: -[WKWebsiteDataStore _terminateNetworkProcess], then _killWebContentProcess).
  wckill-crash the same two launches, the Networking process ended as jetsam ends it, SIGKILL from the host by the pid the
              probe's state reports, while the page lives on; with shots on, the kill waits for the page's answer to the
              mark's shot wait (_crash_at says why it waits; the host's 0.1 s read loop puts the kill within about
              100 ms of that answer, 1 to 98 ms on 3 Dec), else it follows the state; its marks read in that live page
              2.5 s after that answer (or about 2.75 s after that state, the mark's 250 ms hold included), then the
              WebContent killed. A requested termination (wckill-net) and a crash are WebKit's two ways to lose it.

Each launch reads the marks (MARKS_JS) in the first document, right before the kill, and in the new document once its
hello has answered, with the marks the new document found at its start, before its own scripts ran (the probe's
document-start script: a page writes fp_tab again when hello's selection moves it, and fp_chat again when it takes the
chat over); every state carries both processes' pids, so a kill is seen to replace what it ends. Checked: the moves
reached the page and the scene before the kill; the kill made a new document and replaced the processes it ended; the
new document's hello answered and the page shows the shell's tab (the chat taken over in launch 2); hello's reply
numbered the documents of the scene 1 then 2 (build 62's `doc`, R1, as the probe's hello events carry it); the page
kept that doc and marked the scene at each hello (fp_seen, R2). wckill-log also checks what a WebContent kill must
keep: the marks at the new document's start, no blind line, and no place counted at its hello. wckill-net reports what
the marks came to as a fact with its values (R0 measured it), and checks the page's answer to it: a document that found
none of the scene's marks booted blind (one line in the shell's log and one in the breadcrumbs, hello's tab adopted
with no place counted, _photoAsked 0); one that found them would have no line and count nothing either. wckill-crash
checks the same, that the kill landed inside the probe's own wait (after the page's answer to the mark's shot wait, with
shots on, and before the live read could start: _kill_window), and that the page lived through the Networking
process's crash (one document, one WebContent), with what its live sessionStorage read then as a fact.

R0 (19 Nov 2026, 61's page and shell): a WebContent kill kept fp_tab and fp_chat and counted nothing; with the
Networking process ended the new document found no sessionStorage key at all, booted on the scene's first tab (Log),
and its hello counted the owner's own tab as a move (_photoAsked 1), on iOS 26.5 and 27.0 alike.
"""
import os
import signal
import time

import native_shell as shell
from native_shell import js, mark, state, step, wait

S_LOG, S_NET, S_CRASH = 'wckill-log', 'wckill-net', 'wckill-crash'
MOVES = {
    # Progress tapped on the bar: the funnel's run, tabs.select to the page, its local switch writes fp_tab
    'progress': [step('tapTab', tab='progress'), wait(1200)],
    # Coach tapped (the hub, NATIVE), then the hub's Open Chat: the chat pushed on the Coach stack, fp_chat t
    'chat': [step('tapTab', tab='coach'), wait(1800), step('press', label='Open Chat', where='hub'),
             step('waitCoach', label='chat up', until='up', ms=8000), wait(1500)],
}
# wckill-crash's live read cannot start sooner than this after its anchor (_kill_window): the wait step before it
READ_AFTER = 2500
KILLS = {S_LOG: {'op': 'killWebContent'}, S_NET: {'op': 'killNetwork'}, S_CRASH: {'op': 'killWebContent'}}
# the page's line for a document that booted blind (build 62, R2): the shell's log has it with 'fp: ' in front; the
# new document of each launch is the scene's second to say hello, so a blind one says document 2. Its absence is read for
# any number (native_shell.blind_lines), so a document counted otherwise cannot pass for one that said none.
BLIND_LINE = shell.blind_line(2)


def _crash_at(label, after=None, kill=os.kill):
    """A `during` for shell_probe: once the state `label` is in the log, and the js step `after` (if named) has
    answered, the Networking process the state's procs name is ended with SIGKILL from the host (the simulator's
    processes are the host's), once. Returns (during, what): what['pid'] the pid it read, what['at'] when it sent the
    signal (epoch ms), what['error'] if it could not.

    `after` is the mark's shot wait: its poll of the go file is a capacitor:// load, and one open when the Networking
    process dies is dropped by WebKit (WebURLSchemeTaskProxy::stopLoading, never finished or failed), so the wait's
    await never settles and the probe's js step never answers (3 Dec's gate: the go file was written, the kill sent
    11 ms later, a poll had started 0.7 ms before it, and the launch ran to its timeout)."""
    what = {}

    def during(ev):
        if 'pid' in what:
            return
        e = ev.state(label)
        if not e or (after and not ev.first('js', label=after)):
            return
        pid = shell.procs(e).get('net')
        what['pid'] = pid
        if isinstance(pid, int) and pid > 0:
            try:
                kill(pid, signal.SIGKILL)
                what['at'] = int(time.time() * 1000)
            except OSError as x:
                what['error'] = repr(x)
        else:
            what['error'] = 'no Networking pid in the state'
    return during, what


def _kill_window(crash, ev, half, shots):
    """Whether the host's SIGKILL of wckill-crash landed inside the probe's own wait (its 2.5 s wait step, a native wait
    with none of the probe's loads open). The anchor is the page's answer to the mark's shot wait (its js event
    'shot-wait before-kill-<half>') with shots on, and the 'before kill' state with shots off; the live read (the js
    event 'marks live') cannot start before the anchor's wall plus READ_AFTER (2500 ms, the wait step that follows the
    shot wait; with shots off the mark's 250 ms hold comes before that step too, so there the bound sits 250 ms before
    the read's earliest start). So the kill must come after the anchor (shots on) and before min(anchor + READ_AFTER,
    the wall at which marks live answered): a kill that came late cannot pass on a live read taken before the crash,
    even one sent while that read ran. Times are the events' own `wall` (epoch ms, written as each step answered)
    against the kill's `at` (epoch ms, as the host sent it): the simulator's processes run on the host's clock. Returns
    (ok, detail)."""
    def num(x):
        return isinstance(x, (int, float)) and not isinstance(x, bool)
    at = (crash or {}).get('at')
    if shots:
        anchor = (ev.first('js', label='shot-wait before-kill-' + half) or {}).get('wall')
    else:
        anchor = (ev.state('before kill') or {}).get('wall')
    ml = (ev.first('js', label='marks live') or {}).get('wall')
    bound = min(anchor + READ_AFTER, ml) if num(anchor) and num(ml) else None
    ok = num(at) and num(bound) and at < bound and (not shots or anchor <= at)
    detail = {'kill at': at, 'marks live answered': ml, 'kill before (wall)': bound}
    if shots:
        detail['shot wait answered'] = anchor
        if num(at) and num(anchor):
            detail['kill after the shot wait (ms)'] = at - anchor
    else:
        detail['before kill state'] = anchor
        if num(at) and num(anchor):
            detail['kill after the state (ms)'] = at - anchor
    if num(at) and num(bound):
        detail['margin to the bound (ms)'] = bound - at
    if num(at) and num(ml):
        detail['live read answered after the kill (ms)'] = ml - at
    return ok, detail


def _launch(c, s, half):
    head = [wait(1500), js('marks first', shell.MARKS_JS), state('first')] + MOVES[half] + [
        js('marks before', shell.MARKS_JS), state('before kill'), mark('before-kill-' + half)]
    during, crash = None, None
    if s == S_CRASH:
        # the host kills the Networking process once it reads 'before kill' and the page's wait for the mark's shot has
        # answered (none of the probe's loads open: _crash_at); the page lives on
        during, crash = _crash_at('before kill', after=('shot-wait before-kill-' + half) if shell.PASS.out else None)
        head += [wait(READ_AFTER), js('marks live', shell.MARKS_JS), state('net crashed')]
    phases = [head + [KILLS[s]], [wait(1500), js('marks after', shell.MARKS_JS), state('after kill'), mark('after-kill-' + half)]]
    ev = shell.shell_probe(c.sim, '%s-%s' % (s.split('-')[1], half), phases, timeout=150, during=during)
    return ev, crash


def _boot_tab(start, flag):
    """The tab the new document booted on (the page's tabs boot block): fp_tab when it names a tab, else the flag's."""
    t = (start or {}).get('fp_tab')
    return t if t in shell.TAB_IDS else ((flag or {}).get('tabs') or {}).get('selected')


def _one(c, s, half):
    ev, crash = _launch(c, s, half)
    first, b, a = ev.state('first'), ev.state('before kill'), ev.state('after kill')
    m1, mb, ma = shell.marks_of(ev, 'marks first'), shell.marks_of(ev, 'marks before'), shell.marks_of(ev, 'marks after')
    st = ma.get('start') or {}
    want = 'progress' if half == 'progress' else 'coach'
    tag = '%s, %s' % (s, half)
    # the moves reached the page and the scene before the kill
    rb = shell.root(b)
    if half == 'progress':
        moved = mb.get('fp_tab') == 'progress' and mb.get('tab') == 'progress' and rb.get('selected') == 'progress' and (rb.get('seq') or 0) >= 1
    else:
        moved = (mb.get('fp_tab') == 'coach' and mb.get('fp_chat') == 't' and mb.get('tab') == 'coach' and mb.get('view') == 'chat'
                 and rb.get('selected') == 'coach' and shell.rcoach(b).get('pushed') is True and shell.coach(b).get('presented'))
    c.rep.check(s, '%s: the scene began on Log (no -devNav), and before the kill the page and the root stood where the moves put them '
                '(%s)' % (half, 'Progress: fp_tab progress, the root\'s seq 1 or more' if half == 'progress'
                          else 'Coach, the chat pushed on its stack: fp_tab coach, fp_chat t'),
                (((shell.page(first).get('flag') or {}).get('tabs') or {}).get('selected') == 'log' and m1.get('tab') == 'log' and moved),
                {'first': {k: m1.get(k) for k in ('tab', 'fp_tab', 'fp_chat', 'hello')},
                 'before': {k: mb.get(k) for k in ('tab', 'view', 'fp_tab', 'fp_chat', 'keys', 'asked')},
                 'root': {k: rb.get(k) for k in ('selected', 'seq')}, 'pushed': shell.rcoach(b).get('pushed')})
    # the kill: a new document, and the processes it ends replaced
    k = ev.first('killNetwork' if s == S_NET else 'killWebContent') or {}
    pb, pa = shell.procs(b), shell.procs(a)
    boot0, boot1 = shell.fp(b).get('boot'), shell.fp(a).get('boot')
    web_new = isinstance(pb.get('web'), int) and isinstance(pa.get('web'), int) and pb['web'] != pa['web']
    net_new = isinstance(pb.get('net'), int) and isinstance(pa.get('net'), int) and pb['net'] != pa['net']
    ok = bool(k) and bool(boot0) and bool(boot1) and boot0 != boot1 and (shell.shellst(a).get('documents') or 0) >= 2 and web_new
    if s == S_NET:
        ok = ok and k.get('terminated') is True and k.get('webContent') is True and net_new
    if s == S_CRASH:
        ok = ok and (crash or {}).get('pid') == pb.get('net') and 'at' in (crash or {}) and net_new
    c.rep.check(s, '%s: the kill made a new document and replaced %s (the pids before and after)' % (
        half, 'the WebContent and the Networking process' if s != S_LOG else 'the WebContent'), ok,
        {'kill': {x: k.get(x) for x in ('terminated', 'webContent', 'before', 'error') if x in k}, 'crash': crash, 'procs': [pb, pa],
         'boots': [boot0, boot1], 'documents': shell.shellst(a).get('documents')})
    if s == S_CRASH:
        # the Networking process's crash alone: the page lives on in the same WebContent (the selftest's network-only
        # kill showed it too); what its sessionStorage reads then is a fact
        shots = bool(shell.PASS.out)
        inside, when = _kill_window(crash, ev, half, shots)
        c.rep.check(s, '%s: the kill landed inside the probe\'s wait: %sbefore the live read could start (%d ms after %s) '
                    'and before it answered (marks live)' % (
                        half, 'after the page answered the mark\'s shot wait (shot-wait before-kill-%s), ' % half if shots
                        else 'no shots, so no shot wait to follow; ', READ_AFTER,
                        'that answer' if shots else 'the \'before kill\' state'), inside, when)
        nc, ml = ev.state('net crashed'), shell.marks_of(ev, 'marks live')
        c.rep.check(s, '%s: the page lived through the Networking process\'s crash (the same document and WebContent; the state after '
                    'it names another Networking process or none)' % half,
                    shell.fp(nc).get('boot') == boot0 and shell.procs(nc).get('web') == pb.get('web')
                    and shell.procs(nc).get('net') != pb.get('net') and (shell.shellst(nc).get('documents') or 0) == 1,
                    {'boot': shell.fp(nc).get('boot'), 'procs': [pb, shell.procs(nc)], 'documents': shell.shellst(nc).get('documents')})
        c.rep.fact(s, '%s: the live page, read %s (the crash %s ms after it), reads %s' % (
            half, '2.5 s after the page answered the mark\'s shot wait' if shots
            else 'about 2.75 s after the \'before kill\' state (the mark\'s 250 ms hold included)',
            when.get('kill after the shot wait (ms)', '?') if shots else (
                crash['at'] - b['wall'] if isinstance((crash or {}).get('at'), int) and isinstance((b or {}).get('wall'), int) else '?'),
            {x: ml.get(x) for x in ('fp_tab', 'fp_chat', 'fp_seen', 'keys', 'tab', 'asked')}))
    if s == S_LOG:
        c.rep.check(s, '%s: the Networking process went on through the WebContent kill (one pid)' % half,
                    isinstance(pb.get('net'), int) and pb.get('net') == pa.get('net'), [pb, pa])
    # build 62 (R1): hello's reply numbers the document in its scene, as the shell sent it (the probe's hello events)
    hellos = shell.page_events(ev, 'hello')
    docs = [h.get('doc') for h in hellos]
    c.rep.check(s, '%s: hello\'s reply numbered each document in its scene (doc 1 for the scene\'s first, 2 for the new one)' % half,
                docs == [1, 2] and [h.get('boot') for h in hellos] == [boot0, boot1], {'docs': docs, 'boots': [h.get('boot') for h in hellos]})
    # the new document: its hello answered, and the page shows the shell's tab (the chat taken over in launch 2)
    ra = shell.root(a)
    shows = ma.get('hello') is not None and ma.get('tab') == want and ra.get('selected') == want and shell.page(a).get('tab') == want
    if half == 'chat':
        shows = shows and ma.get('view') == 'chat' and shell.coach(a).get('presented') and shell.rcoach(a).get('pushed') is True
    c.rep.check(s, '%s: the new document\'s hello answered, and the page shows the shell\'s tab (%s)' % (
        half, want if half == 'progress' else 'coach, the chat taken over on the Coach stack'), shows,
        {'after': {x: ma.get(x) for x in ('tab', 'view', 'hello', 'seqSeen')}, 'root': {x: ra.get(x) for x in ('selected', 'seq')},
         'pushed': shell.rcoach(a).get('pushed')})
    kept = st.get('fp_tab') == want and (half != 'chat' or st.get('fp_chat') == 't')
    booted = _boot_tab(st, shell.page(a).get('flag'))
    logs = [x.get('text') for x in shell.page_events(ev, 'log', after=k.get('t', 0))]
    c.rep.fact(s, '%s: before the kill %s; at the new document\'s start %s; after its hello %s; booted on %s; the root %s seq %s; '
               'the processes %s -> %s; the page\'s log lines since the kill %s' % (
                   half, {x: mb.get(x) for x in ('fp_tab', 'fp_chat', 'fp_seen', 'keys', 'asked')},
                   {x: st.get(x) for x in ('fp_tab', 'fp_chat', 'fp_seen', 'keys', 'nav', 'error') if x in st},
                   {x: ma.get(x) for x in ('fp_tab', 'fp_chat', 'fp_seen', 'asked', 'hello', 'tab', 'view', 'seqSeen', 'nav', 'navOld', 'wch')},
                   booted, ra.get('selected'), ra.get('seq'), pb, pa, logs))
    # build 62 (R2): the page keeps the shell's doc and marks the scene at every hello (fp_seen); a later document that
    # found none of the scene's marks at its start booted blind: one line in the shell's log and in the breadcrumbs, and
    # hello's tab adopted without counting a place asked for
    h1, ha = m1.get('hello') or {}, ma.get('hello') or {}
    c.rep.check(s, '%s: the page kept the shell\'s doc (1, then 2) and marked the scene at each hello (fp_seen 1 in both documents)' % half,
                h1.get('doc') == 1 and ha.get('doc') == 2 and m1.get('fp_seen') == '1' and mb.get('fp_seen') == '1' and ma.get('fp_seen') == '1',
                {'hello': [h1, ha], 'fp_seen': [m1.get('fp_seen'), mb.get('fp_seen'), ma.get('fp_seen')]})
    blind = (ha.get('doc') or 0) > 1 and st.get('fp_seen') != '1' and st.get('fp_tab') not in shell.TAB_IDS
    said = shell.blind_lines(logs)   # any document's number
    crumbs = shell.blind_lines(shell.crumbs_since(ma.get('wchAll'), k.get('wall')))   # this launch's, since the kill
    if s == S_LOG:
        c.rep.check(s, '%s: a WebContent kill keeps the scene\'s marks (fp_tab %s%s and fp_seen 1 at the new document\'s start, before its '
                    'scripts), so it boots where the owner was, and its hello counts no place asked for (_photoAsked 0)' % (
                        half, want, ', fp_chat t' if half == 'chat' else ''),
                    kept and st.get('fp_seen') == '1' and not st.get('error') and booted == want and ma.get('asked') == 0,
                    {'start': st, 'booted': booted, 'asked': ma.get('asked')})
        c.rep.check(s, '%s: so it did not boot blind: no "shell: document N booted without the scene\'s marks", whatever N, in the shell\'s '
                    'log or the breadcrumbs since the kill (build 62, R2)' % half,
                    not blind and not said and not crumbs and type(k.get('wall')) in (int, float),
                    {'blind': blind, 'log': said, 'breadcrumbs': crumbs, 'kill wall': k.get('wall')})
    else:
        c.rep.fact(s, '%s: the marks %s the Networking process\'s end (fp_tab %r, fp_chat %r, fp_seen %r at the new document\'s start); '
                   'the page booted on %s and its hello counted %s place%s asked for (_photoAsked %r)' % (
                       half, 'OUTLIVED' if kept else 'were LOST with', st.get('fp_tab'), st.get('fp_chat'), st.get('fp_seen'), booted,
                       ma.get('asked'), '' if ma.get('asked') == 1 else 's', ma.get('asked')))
        c.rep.check(s, '%s: the new document %s, and its hello counted no place asked for (_photoAsked 0)' % (
            half, 'booted blind (doc 2, none of the scene\'s marks at its start): "%s" once in the shell\'s log and once in the '
            'breadcrumbs, hello\'s %s adopted uncounted' % (BLIND_LINE, want) if blind else 'found the scene\'s marks at its start: no blind line'),
            ma.get('asked') == 0 and ma.get('tab') == want and ((said == ['fp: ' + BLIND_LINE] or said == [BLIND_LINE]) and crumbs == [BLIND_LINE]
                                                                if blind else (not said and not crumbs)),
            {'blind': blind, 'start': st, 'asked': ma.get('asked'), 'tab': ma.get('tab'), 'log': said,
             'breadcrumbs since the kill': shell.crumbs_since(ma.get('wchAll'), k.get('wall'))})
    return {'kept': kept, 'asked': ma.get('asked'), 'booted': booted, 'start': st, 'after': ma, 'blind': blind}


def scen_log(c):
    for half in ('progress', 'chat'):
        _one(c, S_LOG, half)


def scen_net(c):
    for half in ('progress', 'chat'):
        _one(c, S_NET, half)


def scen_crash(c):
    for half in ('progress', 'chat'):
        _one(c, S_CRASH, half)


def SELF_TEST(case):
    """_crash_at on made-up logs: no kill before the state, none before the named shot wait answers, one kill after; and
    _kill_window on made-up walls: a kill inside the window, one before the shot wait, one after the live read could
    start but before it answered, one after it answered, and the no-shots case."""
    Events = shell.Events
    sent = []
    during, what = _crash_at('before kill', after='shot-wait before-kill-progress', kill=lambda p, s: sent.append((p, s)))
    st = {'ev': 'state', 'label': 'before kill', 'procs': {'net': 41, 'web': 42}}
    during(Events([{'ev': 'state', 'label': 'first'}]))
    during(Events([st, {'ev': 'mark', 'label': 'before-kill-progress'}]))
    case('%s: no kill while the page\'s wait for the mark\'s shot has not answered (its poll may be open)' % S_CRASH,
         not sent and not what, (sent, what))
    done = Events([st, {'ev': 'mark', 'label': 'before-kill-progress'}, {'ev': 'js', 'label': 'shot-wait before-kill-progress'}])
    during(done)
    during(done)
    case('%s: once it has answered, the Networking pid the state names is sent SIGKILL, once' % S_CRASH,
         sent == [(41, signal.SIGKILL)] and what.get('pid') == 41 and 'at' in what, (sent, what))
    sent2 = []
    during2, what2 = _crash_at('before kill', kill=lambda p, s: sent2.append((p, s)))
    during2(Events([st]))
    case('%s: with no shot wait (no shots) the kill follows the state' % S_CRASH,
         sent2 == [(41, signal.SIGKILL)] and what2.get('pid') == 41 and 'at' in what2, (sent2, what2))

    # _kill_window on made-up walls: the shot wait answered at 1000, the live read at 3600
    def log(sw=1000, ml=3600):
        return Events(([{'ev': 'js', 'label': 'shot-wait before-kill-chat', 'wall': sw}] if sw is not None else [])
                      + [{'ev': 'js', 'label': 'marks live', 'wall': ml}])
    case('%s: a kill 40 ms after the shot wait answered and before the live read lands inside the wait' % S_CRASH,
         _kill_window({'at': 1040}, log(), 'chat', True)[0] is True, _kill_window({'at': 1040}, log(), 'chat', True))
    case('%s: a kill before the shot wait answered (its poll may be open) does not' % S_CRASH,
         _kill_window({'at': 990}, log(), 'chat', True)[0] is False, _kill_window({'at': 990}, log(), 'chat', True))
    case('%s: a kill after the live read could start (shot wait + %d ms) and before it answered (it may have run before the crash) '
         'does not' % (S_CRASH, READ_AFTER),
         _kill_window({'at': 3550}, log(), 'chat', True)[0] is False, _kill_window({'at': 3550}, log(), 'chat', True))
    case('%s: the bound is strict: a kill 1 ms before the shot wait + %d ms lands inside, one at it does not' % (S_CRASH, READ_AFTER),
         _kill_window({'at': 3499}, log(), 'chat', True)[0] is True and _kill_window({'at': 3500}, log(), 'chat', True)[0] is False,
         [_kill_window({'at': t}, log(), 'chat', True) for t in (3499, 3500)])
    case('%s: a kill after the live read answered (the read taken before the crash) does not' % S_CRASH,
         _kill_window({'at': 3700}, log(), 'chat', True)[0] is False, _kill_window({'at': 3700}, log(), 'chat', True))
    case('%s: with shots on, no shot wait event (the page never answered it) is no window' % S_CRASH,
         _kill_window({'at': 1040}, log(sw=None), 'chat', True)[0] is False, _kill_window({'at': 1040}, log(sw=None), 'chat', True))
    case('%s: no kill sent (no `at`, as what holds after an error) is no window' % S_CRASH,
         _kill_window({'pid': 41, 'error': 'x'}, log(), 'chat', True)[0] is False, None)
    nolog = Events([{'ev': 'state', 'label': 'before kill', 'wall': 1000}, {'ev': 'js', 'label': 'marks live', 'wall': 3800}])
    case('%s: no shots: the kill _crash_at sent (what2) before the \'before kill\' state + %d ms lands inside the wait, with no '
         'shot wait to follow; one after that bound and before the live read answered, or after it answered, does not'
         % (S_CRASH, READ_AFTER), _kill_window(dict(what2, at=1040), nolog, 'progress', False)[0] is True
         and _kill_window(dict(what2, at=3600), nolog, 'progress', False)[0] is False
         and _kill_window(dict(what2, at=3900), nolog, 'progress', False)[0] is False,
         [_kill_window(dict(what2, at=t), nolog, 'progress', False) for t in (1040, 3600, 3900)])
    case('%s: no shots and no \'before kill\' state wall is no window' % S_CRASH,
         _kill_window(dict(what2, at=1040), Events([{'ev': 'js', 'label': 'marks live', 'wall': 3800}]), 'progress', False)[0] is False,
         None)


SCENARIOS = [
    (S_LOG, scen_log, 50, False, {'roots': 'tabs'}),
    (S_NET, scen_net, 51, False, {'roots': 'tabs'}),
    (S_CRASH, scen_crash, 52, False, {'roots': 'tabs'}),
]
