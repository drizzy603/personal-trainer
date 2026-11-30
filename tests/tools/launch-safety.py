#!/usr/bin/env python3
"""Every launch of the phone app by a tool passes -fpOffline or -fpApiBase (build 63, lane T: no tool run can reach the
real Messages API through the native stream transport), and -fpOffline's fence is in place (round C, O-1: nor through
the page's own fetch).

Build 63's transport sends a native-chat turn to the URL the page asks for. A Debug launch with -fpOffline refuses the
API's own URL (`offline`: the page then takes its own fetch, where a tool's page stub answers), and one with -fpApiBase
http://127.0.0.1:<port> makes the page ask a stand-in on this Mac's loopback. A launch with neither would send whatever
key the container holds (the probe's, or a canary) to api.anthropic.com. This reads the launches without running them:

  python3 tests/tools/launch-safety.py               # exit 0 when every launch passes; 1 names each that does not
  python3 tests/tools/launch-safety.py --self-test   # the reader on made-up sources

It also holds that SharedURLCache.app.atLaunch() is the first statement of AppDelegate's didFinishLaunching (build 63, F2:
the shared URL cache keeps nothing, the page's requests and their key included, only when no URLSession exists before it;
comments may come first, nothing else, not even a #if), and fails the run otherwise.

The fence: -fpOffline's Debug document-start script (FPHost StoreAttach.swift, DebugOptions) refuses every page fetch to
an absolute http(s) URL whose host is not the loopback (127.0.0.1 or localhost), so the page's own coach calls (the
morning card at boot, the one-shots) under a launch with -fpOffline and no -fpApiBase never leave the Mac either. This
reads the script out of the Swift source (it must sit inside `#if DEBUG`), checks its text (the GitHub Pages rule
first, the host read by URL parsing, the loopback alone let through) and, with node, runs it over a stand-in fetch
(nothing is sent anywhere): refused for the API, another host, 127.0.0.1.example.com, localhost@example.com and [::1];
let through for the loopback on any port, relative and capacitor:// URLs and a loopback Request; Pages refused its own
way. A fence that is missing or lets one through fails the run.

Read: tests/tools/*.py and shellscen/*.py, tests/tools/*.sh, tests/*.sh, test-native.sh, screenshots/*.py and *.sh.
A launch is (Python, by its syntax tree) a call `<sim>.launch(<arguments>)` on a Sim (`sim`, `self.sim`, `c.sim`), or a
call or list holding the words 'simctl', 'launch' in a row, or a `simctl launch` command in a string a call is handed (an
argument, or a name an argument reads; never a docstring, a bare string statement or a comment); (shell) a `simctl
launch` command line, continuation lines joined, comments left out. Its app arguments pass when -fpOffline or -fpApiBase is in them for certain: an element of the launch's own list,
of the list a function it calls returns at the end of its body, or of a variable's assignment at its function's top level
before the launch (an assignment under an `if` is not certain). Not the phone app's launches: another bundle (the watch,
Settings), Sim.launch and Sim.open_app themselves (doors: their callers are read; open_app's must name another bundle by
a constant). Every launch of the phone app is taken to hold a key (each tool seeds the probe's key or keeps the one the
container has). The few launches with neither flag that cannot reach a transport are listed in EXEMPT with the reason;
an EXEMPT row that matches no launch fails too (a stale row). A row may name a function the launch's own function must
call for certain before it (a plain call at its body's top level, ahead of the statement that holds the launch): build
59's drill launches an unfenced binary, kept off the network by taking the key out of WebKit first (round D, C-3), and
fails without that call. Each launch with -fpOffline for certain is reported with
its page's own fetch fenced; a launch with -fpApiBase alone is noted (its coach calls go to the loopback, its other
fetches unfenced); with the fence missing, every launch whose -fpApiBase is not certain is noted as before the fence
(a coach call the page sends with its own fetch, CapacitorHttp, would reach api.anthropic.com) and the run fails.
"""
import argparse
import ast
import glob
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))
APP = 'app.kt.trainer'
APP_NAMES = {APP, '$APP_ID', '${APP_ID}', 'BID', 'BUNDLE', '"$APP_ID"'}
FLAGS = ('-fpOffline', '-fpApiBase')
GLOBS = ('tests/tools/*.py', 'tests/tools/shellscen/*.py', 'tests/tools/*.sh', 'tests/*.sh', 'test-native.sh',
         'screenshots/*.py', 'screenshots/*.sh')
# (file, a piece of the launch's source, why it cannot reach the native stream transport[, False: its page's own fetch
# is not fenced either, noted on every run[, a function the launch's own function must call for certain before it, or
# the launch fails: what keeps an unfenced page's requests on the Mac]])
EXEMPT = [
    ('tests/tools/native-store.py', "c.sim.launch(['-fpDrill', tag + '.js'])",
     'build 59\'s binary (the 59 <-> 60 drill, built at its own commit into /tmp/supero-build59): it has no native stream transport '
     'and no -fpOffline fence, and no request can leave: it runs with no key in WebKit (webkit_take_key takes kt_apikey out of '
     'WebKit\'s file before every launch of it, and the drill checks the file before and after the launch and the page at its '
     'step), build 59\'s page sends a coach call only with a key (the morning card, the debrief and the AI fills read it first; '
     'the chat and the key check wait for a tap the drill never makes), and the drill hook\'s own fetch wrapper refuses its '
     'update check on GitHub Pages',
     False, 'webkit_take_key'),
    ('tests/tools/native-store.py', "c.sim.sh('xcrun', 'simctl', 'launch', c.sim.udid, BID, check=False)",
     'brings the probe launch\'s own process back to the foreground while it runs (the background and scene scenarios\' '
     '`during`); simctl launch opens a running app, whose process keeps the probe launch\'s -fpOffline'),
    ('tests/tools/probe-selftest.py', "c.sim.sh('xcrun', 'simctl', 'launch', c.sim.udid, BID, check=False)",
     'openURLOnActive\'s way back: the probe launch\'s own process, sent to Settings, brought back to the foreground while its '
     'phase waits (the steps go on in the same log after it: the process keeps its -fpOffline)'),
]


# ── Python ──────────────────────────────────────────────────────────────────────────────────────────────────────────

def _const(n):
    return n.value if isinstance(n, ast.Constant) and isinstance(n.value, str) else None


def _seq(n):
    """The elements of a list or tuple literal, else None."""
    return n.elts if isinstance(n, (ast.List, ast.Tuple)) else None


def _simctl_launch(items):
    """Index of 'launch' right after 'simctl' among a sequence of nodes, else None."""
    cs = [_const(x) for x in items]
    for i in range(len(cs) - 1):
        if cs[i] == 'simctl' and cs[i + 1] == 'launch':
            return i + 1
    return None


def _is_sim(n):
    return (isinstance(n, ast.Name) and n.id == 'sim') or (isinstance(n, ast.Attribute) and n.attr == 'sim')


class _Py:
    """One Python file: its functions (by name), each node's enclosing function, and the reader of what a launch's
    arguments hold for certain."""

    def __init__(self, path, src):
        self.path, self.src = path, src
        self.tree = ast.parse(src, path)
        self.funcs, self.parent = {}, {}
        for node in ast.walk(self.tree):
            for ch in ast.iter_child_nodes(node):
                self.parent[ch] = node
            if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
                self.funcs.setdefault(node.name, node)

    def enclosing(self, node):
        p = self.parent.get(node)
        while p is not None and not isinstance(p, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
            p = self.parent.get(p)
        return p

    def segment(self, node):
        return ast.get_source_segment(self.src, node) or ''

    def certain(self, node, at, depth=0):
        """The strings an expression holds for certain when evaluated at `at` (a launch call): constants of its list,
        of a function's final return, of a variable's top-level assignment before `at`, through starred and `+`."""
        if depth > 6 or node is None:
            return set()
        c = _const(node)
        if c is not None:
            return {c}
        els = _seq(node)
        if els is not None:
            out = set()
            for e in els:
                out |= self.certain(e.value if isinstance(e, ast.Starred) else e, at, depth + 1)
            return out
        if isinstance(node, ast.Starred):
            return self.certain(node.value, at, depth + 1)
        if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Add):
            return self.certain(node.left, at, depth + 1) | self.certain(node.right, at, depth + 1)
        if isinstance(node, ast.Call):
            f = node.func
            if isinstance(f, ast.Name) and f.id == 'list' and node.args:
                return self.certain(node.args[0], at, depth + 1)
            name = f.id if isinstance(f, ast.Name) else None
            fn = self.funcs.get(name) if name else None
            if fn and fn.body and isinstance(fn.body[-1], ast.Return):
                return self.certain(fn.body[-1].value, fn.body[-1], depth + 1)
            return set()
        if isinstance(node, ast.Name):
            fn = self.enclosing(at)
            body = fn.body if fn is not None and hasattr(fn, 'body') else self.tree.body
            out = None
            for st in body:
                if getattr(st, 'lineno', 0) >= getattr(at, 'lineno', 1 << 30):
                    break
                if isinstance(st, ast.Assign) and any(isinstance(t, ast.Name) and t.id == node.id for t in st.targets):
                    out = self.certain(st.value, st, depth + 1)
                elif isinstance(st, ast.AugAssign) and isinstance(st.target, ast.Name) and st.target.id == node.id and out is not None:
                    out = out | self.certain(st.value, st, depth + 1)
            return out or set()
        return set()

    def called_before(self, at):
        """The names of the functions the launch's own function calls for certain before it: a call by plain name that is a
        statement of its body's top level (an expression, or an assignment's value) ahead of the statement holding the
        launch (under an `if`, a loop, a `try` or a `with` it is not certain; after the launch it is too late)."""
        fn = self.enclosing(at)
        body = fn.body if isinstance(fn, (ast.FunctionDef, ast.AsyncFunctionDef)) else self.tree.body
        out = set()
        for st in body:
            if st.lineno >= at.lineno or (getattr(st, 'end_lineno', st.lineno) >= at.lineno):
                break
            v = st.value if isinstance(st, (ast.Expr, ast.Assign, ast.AnnAssign)) else None
            if isinstance(v, ast.Call) and isinstance(v.func, ast.Name):
                out.add(v.func.id)
        return frozenset(out)

    def possible(self, node, at=None):
        """Every string constant anywhere under the expression, in the functions it calls and in any assignment of a name
        it reads in its function (one level each)."""
        out = set()
        fn = self.enclosing(at) if at is not None else None
        for n in ast.walk(node):
            c = _const(n)
            if c is not None:
                out.add(c)
            if isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id in self.funcs:
                for m in ast.walk(self.funcs[n.func.id]):
                    if _const(m) is not None:
                        out.add(_const(m))
            if isinstance(n, ast.Name) and fn is not None:
                for st in ast.walk(fn):
                    tgt = st.targets if isinstance(st, ast.Assign) else [st.target] if isinstance(st, ast.AugAssign) else []
                    if any(isinstance(t, ast.Name) and t.id == n.id for t in tgt):
                        out |= {_const(m) for m in ast.walk(st.value) if _const(m) is not None}
        return out


def _python_sites(rel, src):
    """[(file, line, source, kind, certain, possible, bundle, called before)] for one Python file. kind: 'sim' (a Sim's launch),
    'simctl' (a call or list naming simctl launch), 'door' (Sim.launch or Sim.open_app themselves), 'other-app'."""
    py = _Py(rel, src)
    out = []
    seen = set()
    for node in ast.walk(py.tree):
        fn = py.enclosing(node)
        cls = py.enclosing(fn) if fn is not None else None
        in_sim = isinstance(cls, ast.ClassDef) and cls.name == 'Sim' and isinstance(fn, (ast.FunctionDef, ast.AsyncFunctionDef))
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute) and node.func.attr == 'launch' and _is_sim(node.func.value):
            arg = node.args[0] if node.args else next((k.value for k in node.keywords if k.arg == 'args'), None)
            out.append((rel, node.lineno, py.segment(node), 'sim', py.certain(arg, node), py.possible(arg, node) if arg is not None else set(), APP,
                        py.called_before(node)))
            continue
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute) and node.func.attr == 'open_app' and _is_sim(node.func.value):
            b = _const(node.args[0]) if node.args else None
            out.append((rel, node.lineno, py.segment(node), 'other-app' if b and b != APP else 'sim', set(), set(), b or '?', py.called_before(node)))
            continue
        items = node.args if isinstance(node, ast.Call) else _seq(node)
        if items is None:
            continue
        i = _simctl_launch(items)
        if i is None or id(node) in seen:
            continue
        seen.add(id(node))
        rest = [x for x in items[i + 1:] if not (_const(x) or '').startswith('--')]
        if in_sim and fn.name in ('launch', 'open_app'):
            out.append((rel, node.lineno, py.segment(node), 'door', set(), set(), 'Sim.%s' % fn.name, frozenset()))
            continue
        bundle = rest[1] if len(rest) > 1 else None
        bname = _const(bundle) if bundle is not None else None
        if bname is None and isinstance(bundle, ast.Name):
            bname = bundle.id
        if bname is None and isinstance(bundle, ast.Attribute):
            bname = bundle.attr
        args = rest[2:]
        cert, poss = set(), set()
        for a in args:
            cert |= py.certain(a, node)
            poss |= py.possible(a, node)
        kind = 'simctl' if (bname in APP_NAMES or bname is None) else 'other-app'
        out.append((rel, node.lineno, py.segment(node), kind, cert, poss, bname or '?', py.called_before(node)))
    # a shell command written as one Python string, read only where a call is handed it (round D, L1): a docstring, a
    # bare string statement or a comment that says "simctl launch" launches nothing
    for node in _call_strings(py):
        c = _const(node)
        if c and re.search(r'\bsimctl\s+launch\b', c):
            for line, cmd, bundle, args in _shell_commands(c):
                out.append((rel, node.lineno, c.strip()[:160], 'simctl' if bundle in APP_NAMES else 'other-app', set(args), set(args), bundle,
                            frozenset()))
    return out


def _call_strings(py):
    """The string constants a call is handed, each once, in source order: any under a call's arguments (positional or
    keyword, at any depth: a list, a `+`, a nested call), and any in the value of an assignment to a name such an
    argument reads (in the call's own function, or at the module's top level for a call outside one). Never a docstring,
    a bare string statement or a comment: those are prose, not a launch."""
    seen, out = set(), []

    def take(n):
        for m in ast.walk(n):
            if _const(m) is not None and id(m) not in seen:
                seen.add(id(m))
                out.append(m)

    for call in ast.walk(py.tree):
        if not isinstance(call, ast.Call):
            continue
        fn = py.enclosing(call)
        scope = fn if isinstance(fn, (ast.FunctionDef, ast.AsyncFunctionDef)) else None
        for a in list(call.args) + [k.value for k in call.keywords]:
            take(a)
            for nm in (m.id for m in ast.walk(a) if isinstance(m, ast.Name)):
                stmts = ast.walk(scope) if scope is not None else iter(py.tree.body)
                for st in stmts:
                    tgt = st.targets if isinstance(st, ast.Assign) else [st.target] if isinstance(st, (ast.AugAssign, ast.AnnAssign)) else []
                    if any(isinstance(t, ast.Name) and t.id == nm for t in tgt) and st.value is not None:
                        take(st.value)
    return sorted(out, key=lambda m: (m.lineno, m.col_offset))


# ── shell ───────────────────────────────────────────────────────────────────────────────────────────────────────────

def _shell_commands(text):
    """[(line, command, bundle, app arguments)] for every `simctl launch` command in shell text."""
    lines, out = text.split('\n'), []
    i = 0
    while i < len(lines):
        start, cur = i + 1, lines[i]
        while cur.rstrip().endswith('\\') and i + 1 < len(lines):
            i += 1
            cur = cur.rstrip()[:-1] + ' ' + lines[i]
        i += 1
        code = cur.split(' #', 1)[0] if not cur.lstrip().startswith('#') else ''
        for m in re.finditer(r'\bsimctl\s+launch\b(.*)', code):
            tail = re.split(r'\s(?:>|2>|\||;|&&|\|\|)\s?|\)\s*$', ' ' + m.group(1))[0] if m.group(1) else ''
            try:
                toks = shlex.split(tail, posix=True)
            except ValueError:
                toks = tail.split()
            toks = [t for t in toks if not t.startswith('--')]
            raw = tail.split()
            raw = [t for t in raw if not t.startswith('--')]
            bundle = raw[1] if len(raw) > 1 else '?'
            out.append((start, code.strip(), bundle, toks[2:]))
    return out


def _shell_sites(rel, text):
    out = []
    for line, cmd, bundle, args in _shell_commands(text):
        if cmd.lstrip().startswith('#'):
            continue
        out.append((rel, line, cmd, 'simctl' if bundle in APP_NAMES else 'other-app', set(args), set(args), bundle, frozenset()))
    return out


# ── the fence (round C, O-1) ────────────────────────────────────────────────────────────────────────────────────────

STORE_ATTACH = os.path.join('ios', 'App', 'FPKit', 'Sources', 'FPHost', 'StoreAttach.swift')
PAGES_RULE = "if (s.indexOf('https://drizzy603.github.io/') === 0) return Promise.reject(new Error('fpOffline'));"
# (what the page's fetch is given, as JavaScript; what the fence must do with it)
FENCE_CASES = [
    ("'https://api.anthropic.com/v1/messages'", 'refused'),
    ("new Request('https://api.anthropic.com/v1/messages', { method: 'POST', body: '{}' })", 'refused'),
    ("new URL('https://api.anthropic.com/v1/messages')", 'refused'),
    ("'https://example.com/'", 'refused'),
    ("'http://127.0.0.1.example.com/'", 'refused'),
    ("'http://localhost@example.com/'", 'refused'),
    ("'http://localhost.example.com:8080/x'", 'refused'),
    ("'http://[::1]:9/x'", 'refused'),
    ("'HTTPS://API.ANTHROPIC.COM/v1/messages'", 'refused'),
    ("'http://127.0.0.1:9/x'", 'passed'),
    ("'http://localhost:8080/x'", 'passed'),
    ("'https://127.0.0.1:4443/v1/messages'", 'passed'),
    ("new Request('http://127.0.0.1:9/v1/messages', { method: 'POST', body: '{}' })", 'passed'),
    ("'capacitor://localhost/x'", 'passed'),
    ("'build.txt'", 'passed'),
    ("'https://drizzy603.github.io/personal-trainer/build.txt?_=1'", 'pages'),
]
FENCE_JS = r'''
const script = require('fs').readFileSync(process.argv[2], 'utf8');
const cases = JSON.parse(process.argv[3]);
const seen = [];
globalThis.window = globalThis;
globalThis.location = { href: 'capacitor://localhost/index.html' };
// the fetch the shell finds at document start: a stand-in that records and answers at once (nothing is ever sent)
globalThis.fetch = function (u) { seen.push(String((u && u.url) || u)); return Promise.resolve({ status: 200 }); };
(0, eval)(script);
(async () => {
  const out = [];
  for (const [arg, want] of cases) {
    const before = seen.length;
    let how, msg = '';
    try { await window.fetch((0, eval)('(' + arg + ')')); how = 'passed'; }
    catch (e) { how = 'refused'; msg = String(e && e.message); }
    const asked = seen.length - before;
    const got = how === 'refused' && msg === 'fpOffline' ? 'pages' : how;
    out.push({ arg, want, got, asked, msg, kept: typeof window.__fpCapFetch === 'function' });
  }
  console.log(JSON.stringify(out));
})().catch((e) => { console.log(JSON.stringify({ error: String(e) })); });
'''


def _swift_literal(src, at):
    """The text of the Swift multi-line string literal that opens at src[at:] ('\"\"\"'): its lines less the closing
    delimiter's indentation, a line ending in a backslash joined to the next, the escapes \\\\ \\\" \\n \\t \\' read."""
    start = src.index('"""', at) + 3
    end = src.index('"""', start)
    body = src[start:end]
    lines = body.split('\n')[1:]              # the opening delimiter's line ends at its newline
    indent = lines[-1] if lines and not lines[-1].strip() else ''
    lines = lines[:-1] if lines and not lines[-1].strip() else lines
    text = ''
    for i, ln in enumerate(lines):
        ln = ln[len(indent):] if ln.startswith(indent) else ln.lstrip()
        if ln.endswith('\\') and not ln.endswith('\\\\'):
            text += ln[:-1]
        else:
            text += ln + ('\n' if i < len(lines) - 1 else '')
    return re.sub(r'\\(["\\nt\'])', lambda m: {'n': '\n', 't': '\t'}.get(m.group(1), m.group(1)), text)


def offline_script(src):
    """(script, why): -fpOffline's document-start script out of StoreAttach.swift's source, or (None, why not)."""
    m = re.search(r'if a\.contains\("-fpOffline"\) \{', src)
    if not m:
        return None, 'no `if a.contains("-fpOffline")` block in DebugOptions'
    depth = []   # the open #if branches before the block, innermost last ('else of …' once an #else has passed)
    for d in re.findall(r'^\s*#(if [^\n]+|else|endif)', src[:m.start()], re.M):
        if d.startswith('if'):
            depth.append(d.strip())
        elif d == 'else' and depth:
            depth[-1] = 'else of ' + depth[-1]
        elif d == 'endif' and depth:
            depth.pop()
    debug = 'if DEBUG' in depth
    if not debug:
        return None, 'the -fpOffline block is not inside #if DEBUG (a Release build would hold it)'
    a = src.find('documentStartScripts.append("""', m.end())
    close = src.find('\n        }\n', m.end())
    if a < 0 or (close >= 0 and a > close):
        return None, 'the -fpOffline block appends no document-start script'
    return _swift_literal(src, a), ''


def fence_check(src, node=None):
    """(ok, lines): whether -fpOffline's script is the fence. Its text first, then (with node) its behaviour over a
    stand-in fetch, case by case."""
    script, why = offline_script(src)
    if script is None:
        return False, [why]
    out, ok = [], True
    texts = [(PAGES_RULE, 'the GitHub Pages rule'), ('new URL(s, location.href)', 'the host read by URL parsing'),
             ("p.protocol === 'http:' || p.protocol === 'https:'", 'absolute http(s) URLs'),
             ("h !== '127.0.0.1' && h !== 'localhost'", 'the loopback alone let through'),
             ('return f.apply(this, arguments);', 'the rest handed to the fetch underneath'), ('__fpCapFetch', '__fpCapFetch kept')]
    for t, what in texts:
        if t not in script:
            ok = False
            out.append('the script lacks %s (%s)' % (what, t))
    if PAGES_RULE in script and 'new URL(' in script and script.index(PAGES_RULE) > script.index('new URL('):
        ok = False
        out.append('the GitHub Pages rule is not first')
    node = node if node is not None else shutil.which('node')
    if not node:
        out.append('no node on PATH: the script read by its text only, its behaviour not run')
        return ok, out
    with tempfile.NamedTemporaryFile('w', suffix='.js', delete=False) as f:
        f.write(script)
        sp = f.name
    with tempfile.NamedTemporaryFile('w', suffix='.js', delete=False) as f:
        f.write(FENCE_JS)
        hp = f.name
    try:
        r = subprocess.run([node, hp, sp, json.dumps(FENCE_CASES)], capture_output=True, text=True, timeout=60)
        res = json.loads((r.stdout.strip().splitlines() or ['{}'])[-1])
    except (OSError, ValueError, subprocess.TimeoutExpired) as e:
        return False, out + ['node could not run the script: %s' % e]
    finally:
        os.unlink(sp)
        os.unlink(hp)
    if not isinstance(res, list):
        return False, out + ['node: %s' % (res.get('error') if isinstance(res, dict) else res)]
    bad = 0
    for c in res:
        right = c['got'] == c['want'] and (c['asked'] == (1 if c['want'] == 'passed' else 0)) and c['kept']
        if not right:
            bad += 1
            out.append('%s: %s (asked the fetch underneath %d times%s), wanted %s' % (c['arg'], c['got'], c['asked'],
                                                                                    ': ' + c['msg'] if c['msg'] else '', c['want']))
    if bad:
        ok = False
    else:
        out.append('%d cases in node, every one as the fence must: %d refused, %d let through, Pages refused its own way' % (
            len(res), sum(1 for c in res if c['want'] == 'refused'), sum(1 for c in res if c['want'] == 'passed')))
    return ok, out


def fence(root=REPO):
    path = os.path.join(root, STORE_ATTACH)
    try:
        with open(path, encoding='utf-8') as f:
            src = f.read()
    except OSError as e:
        return False, ['cannot read %s (%s)' % (STORE_ATTACH, e.strerror)]
    return fence_check(src)


# ── atLaunch first (host-2) ─────────────────────────────────────────────────────────────────────────────────────────
# Build 63 (F2): CapacitorHttp sends the page's requests on URLSession.shared, whose cache kept each one on disk, its x-api-key
# and body included. SharedURLCache.app.atLaunch() empties the shared cache and removes the old one's files, and it holds only
# when it runs before any URLSession exists: as the first statement of AppDelegate's didFinishLaunching.

APP_DELEGATE = os.path.join('ios', 'App', 'App', 'AppDelegate.swift')
AT_LAUNCH = 'SharedURLCache.app.atLaunch()'


def _skip_blank(src, i):
    """The index of the first character at or after i that is neither white space nor inside a Swift comment."""
    while i < len(src):
        if src[i].isspace():
            i += 1
        elif src.startswith('//', i):
            j = src.find('\n', i)
            i = len(src) if j < 0 else j + 1
        elif src.startswith('/*', i):
            depth, i = 1, i + 2   # Swift block comments nest
            while i < len(src) and depth:
                if src.startswith('/*', i):
                    depth, i = depth + 1, i + 2
                elif src.startswith('*/', i):
                    depth, i = depth - 1, i + 2
                else:
                    i += 1
        else:
            break
    return i


def at_launch_check(src):
    """(ok, line): whether AT_LAUNCH is the first statement of `application(_:didFinishLaunchingWithOptions:)` in this Swift
    source (comments and white space before it allowed; nothing else, not even a #if), and a line saying what was read."""
    m = re.search(r'func\s+application\s*\(\s*_\s+\w+\s*:\s*UIApplication\s*,\s*didFinishLaunchingWithOptions\b', src)
    if not m:
        return False, 'no application(_:didFinishLaunchingWithOptions:) in %s' % APP_DELEGATE
    brace = src.find('{', m.end())
    if brace < 0:
        return False, 'didFinishLaunching has no body'
    i = _skip_blank(src, brace + 1)
    end = len(src)
    for stop in ('\n', ';'):
        j = src.find(stop, i)
        if 0 <= j < end:
            end = j
    stmt = src[i:end].strip()
    line = src.count('\n', 0, i) + 1
    if stmt == AT_LAUNCH:
        return True, '%s is didFinishLaunching\'s first statement (%s:%d): the shared URL cache keeps nothing before any URLSession exists' % (
            AT_LAUNCH, APP_DELEGATE, line)
    return False, 'didFinishLaunching\'s first statement is `%s` (%s:%d), not %s: a URLSession made before it would keep the page\'s ' \
                  'requests, the key included, in the shared cache on disk' % (stmt[:120], APP_DELEGATE, line, AT_LAUNCH)


def at_launch(root=REPO):
    try:
        with open(os.path.join(root, APP_DELEGATE), encoding='utf-8') as f:
            src = f.read()
    except OSError as e:
        return False, 'cannot read %s (%s)' % (APP_DELEGATE, e.strerror)
    return at_launch_check(src)


# ── the check ───────────────────────────────────────────────────────────────────────────────────────────────────────

def sites(root=REPO, globs=GLOBS):
    out = []
    me = os.path.abspath(__file__)
    for g in globs:
        for p in sorted(glob.glob(os.path.join(root, g))):
            if os.path.abspath(p) == me:
                continue   # this file's own made-up sources
            rel = os.path.relpath(p, root)
            with open(p, encoding='utf-8') as f:
                src = f.read()
            if p.endswith('.py'):
                out += _python_sites(rel, src)
            else:
                out += _shell_sites(rel, src)
    return out


def judge(found, exempt=EXEMPT, fenced=True):
    """(rows, failures, notes): one row per launch (file, line, verdict, why), a failure for each launch of the phone app
    with neither flag for certain and no EXEMPT row, and for each EXEMPT row that matches nothing. `fenced`: -fpOffline's
    fence is in place (fence()); without it each launch whose -fpApiBase is not certain is noted (the page's own fetch
    would reach the API), as before the fence."""
    rows, fails, notes, used = [], [], [], set()
    for rel, line, seg, kind, cert, poss, bundle, before in found:
        where = '%s:%d' % (rel, line)
        if kind == 'door':
            rows.append((where, 'door', '%s: its callers are read' % bundle))
            continue
        if kind == 'other-app':
            rows.append((where, 'other app', 'launches %s, not the phone app' % bundle))
            continue
        flags = [f for f in FLAGS if f in cert]
        if flags:
            off = '-fpOffline' in cert
            rows.append((where, 'ok', ' and '.join(flags) + ('; the page\'s own fetch fenced' if off and fenced else '')))
            if off and not fenced and '-fpApiBase' not in cert:
                notes.append('%s: -fpApiBase not certain (%s) and the fence is missing: a coach call the page sends with its own fetch '
                             '(CapacitorHttp) goes to api.anthropic.com unless a page stub answers it'
                             % (where, 'on some paths' if '-fpApiBase' in poss else 'none in sight'))
            elif not off:
                notes.append('%s: -fpApiBase without -fpOffline: the page\'s coach calls go to the loopback (_coachApiURL), its other '
                             'fetches (the OTA check on GitHub Pages) are not fenced' % where)
            continue
        ex = [j for j, row in enumerate(exempt) if row[0] == rel and row[1] in seg]
        if ex:
            used.update(ex)
            row = exempt[ex[0]]
            need = row[4] if len(row) > 4 else None
            if need and need not in before:
                rows.append((where, 'FAIL', 'exempt only after %s() at its function\'s top level before the launch, and it is not '
                                            'there: %s' % (need, seg.strip()[:120])))
                fails.append(where)
                continue
            rows.append((where, 'exempt', row[2]))
            if len(row) > 3 and row[3] is False:
                if need:
                    notes.append('%s: not fenced (this binary has no -fpOffline fence), and no request can leave: %s() runs before '
                                 'the launch' % (where, need))
                else:
                    notes.append('%s: not fenced: this binary has no -fpOffline fence, so a coach call its page sends with its own '
                                 'fetch can reach api.anthropic.com with whatever key the container holds (the seed\'s probe key)' % where)
            continue
        rows.append((where, 'FAIL', 'neither -fpOffline nor -fpApiBase for certain: %s' % seg.strip()[:160]))
        fails.append(where)
    for j, row in enumerate(exempt):
        if j not in used:
            fails.append('EXEMPT row %d (%s: %s) matches no launch: a stale row' % (j, row[0], row[1][:60]))
    return rows, fails, notes


def run():
    found = sites()
    fenced, flines = fence()
    rows, fails, notes = judge(found, fenced=fenced)
    if not fenced:
        fails.append('the -fpOffline fence (%s, DebugOptions) is missing or lets a request through' % STORE_ATTACH)
    width = max((len(w) for w, _v, _y in rows), default=10)
    for w, v, why in rows:
        print('%-*s  %-9s %s' % (width, w, v, why))
    for n in notes:
        print('note: ' + n)
    for ln in flines:
        print('fence: ' + ln)
    print('fence: %s' % ("-fpOffline's script refuses every page fetch to an absolute http(s) URL off the loopback: the page's own "
                          "fetch is fenced under every launch with -fpOffline" if fenced else 'FAIL: ' + fails[-1]))
    first, aline = at_launch()
    print('atLaunch: %s' % (aline if first else 'FAIL: ' + aline))
    if not first:
        fails.append('atLaunch: ' + aline)
    app = [r for r in rows if r[1] in ('ok', 'exempt', 'FAIL')]
    print('launch-safety: %d launch sites read (%d of the phone app: %d ok, %d exempt, %d failing; %d of other apps, %d doors); '
          'the fence %s%s' % (
              len(rows), len(app), sum(1 for r in rows if r[1] == 'ok'), sum(1 for r in rows if r[1] == 'exempt'),
              sum(1 for r in rows if r[1] == 'FAIL'), sum(1 for r in rows if r[1] == 'other app'), sum(1 for r in rows if r[1] == 'door'),
              'in place' if fenced else 'MISSING', '' if not fails else ': FAILED'))
    for f in fails:
        if f.startswith('EXEMPT'):
            print('FAIL ' + f)
    return 1 if fails else 0


def self_test():
    bad, n = [], [0]

    def case(what, ok, detail=''):
        n[0] += 1
        print('%s  %s%s' % ('ok  ' if ok else 'FAIL', what, (' -- %s' % (detail,))[:600] if not ok else ''))
        if not ok:
            bad.append(what)

    py = r'''"""A module docstring: xcrun simctl launch "$PHONE" app.kt.trainer -devNav coach (prose, no launch)."""
class Sim:
    def launch(self, args=()):
        return self.sh('xcrun', 'simctl', 'launch', self.udid, BID, *args)
    def open_app(self, bid):
        self.sh('xcrun', 'simctl', 'launch', self.udid, bid, check=False)

def launch_args(tag, args):
    extra = ['-fpIgnoreMarker']
    return ['-fpShellProbe', tag, '-fpOffline', *extra, *args]

def bare(sim):
    sim.launch(['-devNav', 'coach'])

def literal(sim):
    sim.launch(['-fpOffline', '-devNav', 'coach'])

def helper(c):
    c.sim.launch(launch_args('t', ['-devNav', 'x']))

def named(self):
    args = ['-fpApiBase', 'http://127.0.0.1:9']
    self.sim.launch(args)

def conditional(sim, x):
    if x:
        args = ['-fpOffline']
    else:
        args = []
    sim.launch(args)

def augmented(sim):
    args = ['-devNav', 'coach']
    args += ['-fpOffline']
    sim.launch(args)

def settings(sim):
    sim.open_app('com.apple.Preferences')

def app_again(sim):
    sim.open_app('app.kt.trainer')

def raw(c):
    c.sim.sh('xcrun', 'simctl', 'launch', c.sim.udid, BID, check=False)

def shoot(udid):
    args = ["xcrun", "simctl", "launch", udid, BUNDLE, "-fpOffline"]
    run(*args)

def text_cmd():
    os.system('xcrun simctl launch "$PHONE" app.kt.trainer -devNav coach')

def documented(sim):
    """Its console goes to files: xcrun simctl launch --console "$PHONE" app.kt.trainer -devNav coach (a docstring)."""
    'xcrun simctl launch "$PHONE" app.kt.trainer -devNav log (a bare string statement)'
    # xcrun simctl launch "$PHONE" app.kt.trainer -devNav progress (a comment)
    return None

class Doc:
    """xcrun simctl launch "$PHONE" app.kt.trainer -devNav settings (a class docstring)."""

def via_name():
    cmd = 'xcrun simctl launch "$PHONE" app.kt.trainer -devNav run'
    subprocess.run(cmd, shell=True)
'''
    sh = '''APP_ID=app.kt.trainer
xcrun simctl launch "$PHONE" $APP_ID -fpOffline -fpIgnoreMarker >/dev/null; sleep 4
xcrun simctl launch "$PHONE" $APP_ID -devNav coach >/dev/null
xcrun simctl launch "$WATCH" $WATCH_ID >/dev/null
xcrun simctl launch --console "$PHONE" $APP_ID \\
    -fpApiBase http://127.0.0.1:9 -devNav coach
# xcrun simctl launch "$PHONE" $APP_ID   (a comment)
'''
    found = _python_sites('t.py', py) + _shell_sites('t.sh', sh)
    rows, fails, notes = judge(found, exempt=[('t.py', "c.sim.sh('xcrun', 'simctl', 'launch', c.sim.udid, BID", 'a reason')])
    _r5, _f5, notes5 = judge(found, exempt=[('t.py', "c.sim.sh('xcrun', 'simctl', 'launch', c.sim.udid, BID", 'a reason', False)])
    by_line = {}
    for (rel, line, seg, kind, cert, poss, bundle, _b), (w, v, why) in zip(found, rows):
        by_line.setdefault((rel, seg.strip().split('\n')[0][:40]), v)

    def verdict(rel, piece):
        hits = [v for (r, s), v in by_line.items() if r == rel and piece in s]
        return hits[0] if hits else None
    case('a Sim launch with neither flag fails', verdict('t.py', "sim.launch(['-devNav', 'coach'])") == 'FAIL', by_line)
    case('a Sim launch with -fpOffline in its own list passes', verdict('t.py', "sim.launch(['-fpOffline'") == 'ok', by_line)
    case('through a helper\'s final return (launch_args) it passes', verdict('t.py', 'c.sim.launch(launch_args') == 'ok', by_line)
    case('through a variable assigned at the function\'s top level it passes (-fpApiBase)', verdict('t.py', 'self.sim.launch(args)') == 'ok', by_line)
    lines = {f[1]: row[1] for f, row in zip(found, rows) if f[0] == 't.py'}
    src_lines = py.split('\n')
    at = lambda piece: next((i + 1 for i, l in enumerate(src_lines) if piece in l), None)
    case('a flag assigned only under an if is not certain: that launch fails; one added by += at the top level passes',
         lines.get(at('        args = []') + 1) == 'FAIL'
         and lines.get(at('args += [\'-fpOffline\']') + 1) == 'ok', lines)
    case('Sim.launch and Sim.open_app themselves are doors', sorted(v for f, (w, v, _y) in zip(found, rows) if v == 'door') == ['door', 'door'], rows)
    case('open_app of another bundle is another app\'s launch; of the phone app it fails', lines.get(at("open_app('com.apple.Preferences')")) == 'other app'
         and lines.get(at("open_app('app.kt.trainer')")) == 'FAIL', lines)
    case('a raw simctl launch of the phone app with no flag passes only by its EXEMPT row', lines.get(at("c.sim.sh('xcrun', 'simctl', 'launch'")) == 'exempt', lines)
    case('a list naming simctl launch with -fpOffline passes (shoot.py\'s form)', lines.get(at('args = ["xcrun", "simctl", "launch"')) == 'ok', lines)
    case('a shell command inside a Python string is read: no flag, it fails', lines.get(at('os.system(')) == 'FAIL', lines)
    prose = [at('"""A module docstring'), at('"""Its console goes to files'), at("'xcrun simctl launch \"$PHONE\" app.kt.trainer -devNav log"),
             at('# xcrun simctl launch "$PHONE" app.kt.trainer -devNav progress'), at('"""xcrun simctl launch "$PHONE" app.kt.trainer -devNav settings')]
    case('a docstring (module, function, class), a bare string statement or a comment that says "simctl launch" is no launch site (L1)',
         all(prose) and not [f[:2] for f in found if f[0] == 't.py' and f[1] in prose], [f[:3] for f in found if f[0] == 't.py' and f[1] in prose])
    case('a shell command in a string assigned to a name a call is handed is read: no flag, it fails',
         lines.get(at("cmd = 'xcrun simctl launch")) == 'FAIL', lines)
    shl = {f[1]: row[1] for f, row in zip(found, rows) if f[0] == 't.sh'}
    case('shell: -fpOffline passes, none fails, the watch is another app, a continued line\'s -fpApiBase passes, a comment is no launch',
         shl == {2: 'ok', 3: 'FAIL', 4: 'other app', 5: 'ok'}, shl)
    case('the failures name each of the six launches that fail (bare, conditional, open_app of the phone app, the two strings, the shell line)',
         len([f for f in fails if not f.startswith('EXEMPT')]) == 6, fails)
    _r, f2, _n = judge(found, exempt=[('t.py', 'no such launch', 'x')])
    case('an EXEMPT row that matches no launch fails as stale', any(f.startswith('EXEMPT row 0') for f in f2), f2)
    case('with the fence in place a launch with -fpOffline is reported fenced and not noted',
         not any('not certain' in x for x in notes) and any(v == 'ok' and 'fenced' in why for _w, v, why in rows), (notes, rows))
    _r4, _f4, notes4 = judge(found, exempt=[('t.py', "c.sim.sh('xcrun', 'simctl', 'launch', c.sim.udid, BID", 'a reason')], fenced=False)
    case('with the fence missing a launch with -fpOffline but no certain -fpApiBase is noted (the page\'s own fetch)',
         any('-fpApiBase not certain (none in sight) and the fence is missing' in x for x in notes4), notes4)
    case('an EXEMPT row marked unfenced is noted (build 59\'s drill: no fence in that binary); one not marked is not',
         any('not fenced: this binary has no -fpOffline fence' in x for x in notes5) and not any('not fenced: this binary' in x for x in notes),
         (notes5, notes))
    case('a launch with -fpApiBase alone is noted: its other fetches are not fenced',
         any('-fpApiBase without -fpOffline' in x for x in notes), notes)
    # an EXEMPT row that names a call the launch's function must make first (round D, C-3: build 59's key removal)
    py59 = r'''def drill_ok(c):
    c.sim.terminate()
    took = take_key(c.sim)
    try:
        c.sim.launch(['-fpDrill', 'ok.js'])
    finally:
        give_key(c.sim, took)

def drill_none(c):
    c.sim.terminate()
    c.sim.launch(['-fpDrill', 'none.js'])

def drill_iffed(c, x):
    if x:
        take_key(c.sim)
    c.sim.launch(['-fpDrill', 'iffed.js'])

def drill_late(c):
    c.sim.launch(['-fpDrill', 'late.js'])
    take_key(c.sim)

def drill_method(c):
    c.store.take_key(c.sim)
    c.sim.launch(['-fpDrill', 'method.js'])
'''
    f59 = _python_sites('d.py', py59)
    ex59 = [('d.py', "c.sim.launch(['-fpDrill', '%s.js'])" % k, 'an old binary', False, 'take_key') for k in ('ok', 'none', 'iffed', 'late', 'method')]
    r59, fl59, n59 = judge(f59, exempt=ex59)
    v59 = {next(k for k in ('ok', 'none', 'iffed', 'late', 'method') if "'%s.js'" % k in f[2]): row[1] for f, row in zip(f59, r59)}
    case('a launch whose EXEMPT row names a call passes when its function makes that call for certain before it', v59.get('ok') == 'exempt', v59)
    case('without that call it fails, and so under an if, after the launch, or as another object\'s method of the same name',
         [v59.get(k) for k in ('none', 'iffed', 'late', 'method')] == ['FAIL'] * 4 and len(fl59) == 4, (v59, fl59))
    case('the failure says which call is missing; the passing row\'s note says no request can leave, not that a key can reach the API',
         any('exempt only after take_key()' in why for _w, v, why in r59 if v == 'FAIL')
         and any('no request can leave: take_key()' in x for x in n59) and not any('whatever key' in x for x in n59), (r59, n59))
    # and the real tree: every row of EXEMPT matches a launch there
    _r, f3, _n = judge(sites())
    case('in this tree no EXEMPT row is stale', not [f for f in f3 if f.startswith('EXEMPT')], f3)
    drill = [row for f, row in zip(sites(), _r) if f[0] == 'tests/tools/native-store.py' and '-fpDrill' in f[2]]
    case('in this tree build 59\'s drill launch is exempt with webkit_take_key() before it (C-3)',
         len(drill) == 1 and drill[0][1] == 'exempt' and 'no request can leave' in drill[0][2], drill)

    # the fence: -fpOffline's script read out of made-up StoreAttach.swift sources (and run in node when it is here)
    def swift(script_lines, debug=True, offline=True):
        body = '\n'.join('                ' + ln for ln in script_lines)
        block = ('        if a.contains("-fpOffline") {\n            documentStartScripts.append("""\n%s\n                """)\n        }\n' % body
                 if offline else '')
        return ('#if os(iOS)\nimport Foundation\n' + ('#if DEBUG\n' if debug else '') + 'struct DebugOptions {\n'
                '    var documentStartScripts: [String] = []\n    init(arguments a: [String] = []) {\n' + block + '    }\n}\n'
                + ('#endif\n' if debug else '') + '#endif\n')
    real = offline_script(open(os.path.join(REPO, STORE_ATTACH), encoding='utf-8').read())[0] or ''
    # the tree's script, written back as Swift source (one continued line), reads as itself
    one = swift([real + ''])
    got, _why = offline_script(one)
    case('the fence reader gives back the script it reads (Swift continuations and escapes undone)', got == real and bool(real), (got or '')[:200])
    ok, lines = fence_check(one)
    case('the tree\'s script is the fence: its text, and in node every case as the fence must', ok, lines)
    old = ["(function () { var f = window.fetch; window.__fpCapFetch = f; window.fetch = function (u) { \\",
           "var s = String((u && u.url) || u); \\",
           "if (s.indexOf('https://drizzy603.github.io/') === 0) return Promise.reject(new Error('fpOffline')); \\",
           "return f.apply(this, arguments); }; })();"]
    ok, lines = fence_check(swift(old))
    case('2b6d6cd\'s script (the GitHub Pages rule alone) is no fence: it fails, naming what it lacks', not ok and any('URL parsing' in x for x in lines), lines)
    if shutil.which('node'):
        ok, lines = fence_check(swift(old), node=None)
        case('in node, 2b6d6cd\'s script lets the API through', not ok and any("'https://api.anthropic.com/v1/messages': passed" in x for x in lines), lines)
        prefix = real.replace("if (h !== null && h !== '127.0.0.1' && h !== 'localhost') {",
                              "if (h !== null && h !== '127.0.0.1' && h !== 'localhost' && s.indexOf('http://127.0.0.1') !== 0 "
                              "&& s.indexOf('http://localhost') !== 0) {")
        ok, lines = fence_check(swift([prefix]))
        case('a fence that also lets a loopback-looking prefix through fails in node (127.0.0.1.example.com, localhost@example.com)',
             prefix != real and not ok and any('127.0.0.1.example.com' in x for x in lines) and any('localhost@example.com' in x for x in lines), lines)
        ipv6 = real.replace("h !== 'localhost')", "h !== 'localhost' && h !== '[::1]')")
        ok, lines = fence_check(swift([ipv6]))
        case('a fence that lets [::1] through fails (the loopback is 127.0.0.1 and localhost, as -fpApiBase\'s rule)',
             ipv6 != real and not ok and any('[::1]' in x for x in lines), lines)
    else:
        case('node is here for the fence\'s behaviour cases', False, 'no node on PATH')
    ok, lines = fence_check(swift([real], debug=False))
    case('a fence outside #if DEBUG fails (a Release build would hold it)', not ok and any('#if DEBUG' in x for x in lines), lines)
    ok, lines = fence_check(swift([], offline=False))
    case('no -fpOffline block fails', not ok and any('no `if a.contains' in x for x in lines), lines)
    pages_late = real.replace(PAGES_RULE + ' ', '').replace('return f.apply(this, arguments);', PAGES_RULE + ' return f.apply(this, arguments);')
    ok, lines = fence_check(swift([pages_late]))
    case('the GitHub Pages rule must come first', pages_late != real and not ok and any('not first' in x for x in lines), lines)

    # atLaunch first (host-2): SharedURLCache.app.atLaunch() is didFinishLaunching's first statement
    chk, rd = globals().get('at_launch_check'), globals().get('at_launch')

    def delegate(*body):
        return ('import UIKit\n@main\nclass AppDelegate: UIResponder, UIApplicationDelegate {\n'
                '    func application(_ application: UIApplication, willFinishLaunchingWithOptions launchOptions: '
                '[UIApplication.LaunchOptionsKey: Any]?) -> Bool { return true }\n'
                '    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: '
                '[UIApplication.LaunchOptionsKey: Any]?) -> Bool {\n' + ''.join('        %s\n' % b for b in body) +
                '        return true\n    }\n}\n')
    first = 'SharedURLCache.app.atLaunch()'
    notes = 'NotificationCenter.default.addObserver(self, selector: #selector(handleTimerEnd), name: .trovoTimerEnd, object: nil)'
    for what, src, want in (
            ('atLaunch first, after comments (the tree\'s shape) passes', delegate('// First (F2): the cache.', '/* a { brace } in a block comment */', first, notes), True),
            ('another statement before atLaunch fails', delegate(notes, first), False),
            ('a URLSession made before atLaunch fails', delegate('let s = URLSession.shared', first), False),
            ('atLaunch under #if DEBUG first fails (a Release build would not run it first)', delegate('#if DEBUG', first, '#endif'), False),
            ('atLaunch inside a closure first fails (not run as the first statement)', delegate('DispatchQueue.main.async { ' + first + ' }'), False),
            ('atLaunch on another object fails', delegate('SharedURLCache.other.atLaunch()'), False),
            ('no atLaunch at all fails', delegate(notes), False),
            ('atLaunch first in another method (willFinish only) fails', delegate(notes).replace(
                '{ return true }', '{ ' + first + '; return true }'), False),
            ('two statements on one line, atLaunch second, fails', delegate('_ = 1; ' + first), False),
            ('no didFinishLaunching at all fails', 'class AppDelegate {}\n', False)):
        if chk is None:
            case('the atLaunch reader: ' + what, False, 'no at_launch_check in launch-safety.py')
            continue
        ok, line = chk(src)
        case('the atLaunch reader: ' + what, ok == want and bool(line), (ok, line))
    if rd is None:
        case('in this tree SharedURLCache.app.atLaunch() is AppDelegate\'s first statement at launch', False, 'no at_launch in launch-safety.py')
    else:
        ok, line = rd()
        case('in this tree SharedURLCache.app.atLaunch() is AppDelegate\'s first statement at launch', ok, line)
        with tempfile.TemporaryDirectory() as d:
            p = os.path.join(d, APP_DELEGATE)
            os.makedirs(os.path.dirname(p))
            with open(p, 'w') as f:
                f.write(delegate(notes, first))
            ok, line = rd(d)
            case('a tree whose AppDelegate calls atLaunch second fails the run\'s reader, naming the first statement',
                 not ok and 'NotificationCenter' in line, line)
            ok, line = rd(os.path.join(d, 'nowhere'))
            case('an AppDelegate that cannot be read fails', not ok, line)
    if bad:
        print('launch-safety self-test: %d of %d cases wrong' % (len(bad), n[0]))
        return 1
    print('launch-safety self-test: %d cases, every one as expected' % n[0])
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--self-test', action='store_true')
    o = ap.parse_args()
    return self_test() if o.self_test else run()


if __name__ == '__main__':
    sys.exit(main())
