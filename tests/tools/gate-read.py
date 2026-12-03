#!/usr/bin/env python3
"""The gates' one reader (tests/tools/fpkit-gate.sh, web-gate.sh, sim-gate.sh; tests/README.md, The gates).

  gate-read.py sim RUNTIME TYPE
      The simulator a gate runs on. RUNTIME is MAJOR.MINOR (26.5, 27.0, 27.2; anything else: exit 2), TYPE a device
      type's name ('iPhone 17 Pro'). Reads `xcrun simctl list --json` (devicetypes, runtimes, devices, pairs), or the
      file GATE_SIM_JSON names. Takes the newest available iOS runtime whose version is RUNTIME or RUNTIME.x, and on it
      the available devices of that type that are no pair's phone (a watch is paired with it: another tool's) and whose
      name does not start with FP-wrist (the watch simulators' phones); the first by name (byte order), then UDID.
      Prints `<udid> <name>`, exit 0, or one line starting `needs: ` (the runtime to install, or the simctl line that
      makes a device), exit 1.

  gate-read.py modes DIR
      The web gate's comparison over DIR (web-gate.sh's output folder): web-<mode>.log and web-<mode>.rc for the six
      runs (classic, shadow, inert1, shadow-inert1, inert60, utc), tree-start.txt and tree-end.txt. Classic is the
      base: shadow, inert1, shadow-inert1 and inert60 must hold the same cases with the same results per spec, in any
      order (`── specs/<file>` heads, `  PASS  <name>` / `  FAIL  <name>` lines, names cut at 120 characters; an inert
      mode's spec with no cases is a self-shelled spec it skipped), utc the same number of cases and of FAILs per spec;
      every log present, every .rc 0, and the tree the same at the end as at the start. Prints a
      `DIFFER <mode> <spec>: classic N cases, <mode> M` line for each spec that differs, one
      `<mode> specs S, cases C, FAIL F` line a mode, `the tree changed while the gate ran` when it did, and last
      `WEB MODES AGREE` (exit 0) or `WEB MODES DIFFER` (exit 1).

  gate-read.py slept FROM TO
      The Mac's sleeps over a window (FROM and TO in epoch seconds, both ends counted): reads `pmset -g log`, or the
      file GATE_PMSET_LOG names. An event is a line `YYYY-MM-DD HH:MM:SS +HHMM <event> ...` whose event column is
      exactly Sleep (an assertion naming a sleep, a DarkWake or a Wake is none), its time read with the line's own
      offset. Prints `slept N`, then each event's line as pmset wrote it; exit 0.

  gate-read.py --self-test
      Every rule above on made-up listings and logs. Last line `gate-read self-test: N cases, every one as expected`
      (exit 0), or `FAIL: <row>: <what came>` lines, then `gate-read self-test: N cases, F failed` (exit 1).

Exit 2: a usage error. Python 3.9, standard library only.
"""
import datetime
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile


def main(argv):
    if argv[:1] == ['--self-test'] and len(argv) == 1:
        return self_test()
    if argv[:1] == ['sim'] and len(argv) == 3:
        if not re.fullmatch(r'[0-9]+\.[0-9]+', argv[1]):
            print('usage: gate-read.py sim RUNTIME TYPE  (RUNTIME: MAJOR.MINOR, as 27.2)', file=sys.stderr)
            return 2
        source = os.environ.get('GATE_SIM_JSON')
        if source:
            with open(source) as f:
                listing = json.load(f)
        else:
            listing = json.loads(subprocess.check_output(['xcrun', 'simctl', 'list', '--json']))
        code, line = pick_sim(listing, argv[1], argv[2])
        print(line)
        return code
    if argv[:1] == ['modes'] and len(argv) == 2:
        code, lines = compare_modes(argv[1])
        for line in lines:
            print(line)
        return code
    if argv[:1] == ['slept'] and len(argv) == 3:
        try:
            start, end = float(argv[1]), float(argv[2])
        except ValueError:
            print('usage: gate-read.py slept FROM TO  (epoch seconds)', file=sys.stderr)
            return 2
        source = os.environ.get('GATE_PMSET_LOG')
        if source:
            with open(source, encoding='utf-8', errors='replace') as f:
                text = f.read()
        else:
            text = subprocess.run(['pmset', '-g', 'log'], stdout=subprocess.PIPE,
                                  stderr=subprocess.DEVNULL).stdout.decode('utf-8', 'replace')
        found = sleeps(text, start, end)
        print('slept %d' % len(found))
        for line in found:
            print(line)
        return 0
    print('usage: gate-read.py sim RUNTIME TYPE | modes DIR | slept FROM TO | --self-test', file=sys.stderr)
    return 2


# ---------------------------------------------------------------------------------------------------------------------
# sim: the simulator a gate runs on.

def _ver(s):
    return tuple(int(p) for p in s.split('.'))


def pick_sim(listing, runtime, type_name):
    """(0, '<udid> <name>') or (1, 'needs: ...'); see the docstring at the top."""
    runtimes = []
    for r in listing.get('runtimes', []):
        if '.iOS-' not in r.get('identifier', '') or not r.get('isAvailable', False):
            continue
        v = r.get('version', '')
        if v == runtime or v.startswith(runtime + '.'):
            runtimes.append((_ver(v), r))
    if not runtimes:
        return (1, "needs: the iOS %s simulator runtime (install it in Xcode's Settings, Components)" % runtime)
    rt = max(runtimes, key=lambda vr: vr[0])[1]
    type_id = None
    for t in listing.get('devicetypes', []):
        if t.get('name') == type_name:
            type_id = t.get('identifier')
            break
    if not type_id:
        return (1, 'needs: the %s device type (this Xcode has none)' % type_name)
    paired = set()
    for p in listing.get('pairs', {}).values():
        paired.add((p.get('phone') or {}).get('udid'))
    devices = [d for d in listing.get('devices', {}).get(rt['identifier'], [])
               if d.get('isAvailable', False) and d.get('deviceTypeIdentifier') == type_id
               and d.get('udid') not in paired and not d.get('name', '').startswith('FP-wrist')]
    if not devices:
        return (1, "needs: an %s on iOS %s that no watch is paired with (make one: xcrun simctl create 'FP gate %s %s' %s %s)"
                % (type_name, runtime, type_name, runtime, type_id, rt['identifier']))
    devices.sort(key=lambda d: (d['name'].encode('utf-8'), d['udid']))
    return (0, '%s %s' % (devices[0]['udid'], devices[0]['name']))


# ---------------------------------------------------------------------------------------------------------------------
# modes: the web gate's comparison (the session's web-gate.sh, ported).

INERT = ('inert1', 'shadow-inert1', 'inert60')


def _parse_log(path):
    """spec -> [(status, name[:120])], in the log's order; a spec skipped whole has no cases."""
    out, spec = {}, None
    with open(path, encoding='utf-8', errors='replace') as f:
        for line in f:
            m = re.match(r'^── (specs/\S+)', line)
            if m:
                spec = m.group(1)
                out.setdefault(spec, [])
                continue
            m = re.match(r'^  (PASS|FAIL)  (.*)$', line.rstrip('\n'))
            if m and spec:
                out[spec].append((m.group(1), m.group(2)[:120]))
    return out


def _read(path):
    try:
        with open(path, encoding='utf-8', errors='replace') as f:
            return f.read()
    except OSError:
        return None


def compare_modes(d):
    """(0 or 1, lines); see the docstring at the top."""
    lines, bad = [], 0
    res = {}
    for m in MODES:
        p = os.path.join(d, 'web-%s.log' % m)
        if os.path.exists(p):
            res[m] = _parse_log(p)
        else:
            lines.append('missing web-%s.log' % m)
            bad += 1
    base = res.get('classic', {})
    fails = lambda cases: sum(1 for s, _ in cases if s == 'FAIL')
    if 'classic' in res:
        for m in MODES[1:]:
            if m not in res:
                continue
            r = res[m]
            for spec, want in base.items():
                cases = r.get(spec)
                if cases is None:
                    bad += 1
                    lines.append('DIFFER %s %s: classic %d cases, %s has no such spec' % (m, spec, len(want), m))
                    continue
                if m in INERT and len(cases) == 0:
                    continue   # a self-shelled spec, skipped
                if m == 'utc':   # utc: the same counts
                    same = (len(want), fails(want)) == (len(cases), fails(cases))
                else:            # the five modes: the same cases with the same results, in any order
                    same = sorted(want) == sorted(cases)
                if not same:
                    bad += 1
                    lines.append('DIFFER %s %s: classic %d cases, %s %d' % (m, spec, len(want), m, len(cases)))
            for spec, cases in r.items():
                if spec not in base:
                    bad += 1
                    lines.append('DIFFER %s %s: classic has no such spec, %s %d' % (m, spec, m, len(cases)))
    for m in MODES:
        if m in res:
            r = res[m]
            lines.append('%s specs %d, cases %d, FAIL %d' % (m, len(r), sum(len(c) for c in r.values()),
                                                             sum(fails(c) for c in r.values())))
    for m in MODES:
        rc = _read(os.path.join(d, 'web-%s.rc' % m))
        if rc is None:
            bad += 1
            lines.append('missing web-%s.rc' % m)
        elif rc.strip() != '0':
            bad += 1
            lines.append('%s: exit %s' % (m, rc.strip() or '(empty)'))
    start, end = _read(os.path.join(d, 'tree-start.txt')), _read(os.path.join(d, 'tree-end.txt'))
    if start is None or end is None:
        bad += 1
        lines.append('missing %s' % ('tree-start.txt' if start is None else 'tree-end.txt'))
    elif start != end:
        bad += 1
        lines.append('the tree changed while the gate ran')
    lines.append('WEB MODES AGREE' if bad == 0 else 'WEB MODES DIFFER')
    return (0 if bad == 0 else 1, lines)


# ---------------------------------------------------------------------------------------------------------------------
# slept: the Sleep events in pmset's log over a window.

PMSET_EVENT = re.compile(r'^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d) ([+-]\d{4}) +(\S+)')


def sleeps(text, start, end):
    """The lines of `text` (pmset -g log) whose event column is exactly Sleep and whose time, read with the line's own
    UTC offset, lies in [start, end] (epoch seconds, both ends counted); as pmset wrote them, in its order."""
    out = []
    for line in text.split('\n'):
        m = PMSET_EVENT.match(line)
        if not m or m.group(3) != 'Sleep':
            continue
        try:
            t = datetime.datetime.strptime('%s %s' % (m.group(1), m.group(2)), '%Y-%m-%d %H:%M:%S %z').timestamp()
        except ValueError:
            continue
        if start <= t <= end:
            out.append(line.rstrip('\r'))
    return out


# ---------------------------------------------------------------------------------------------------------------------
# The self-test.

def _listing():
    pro, pro_max = 'com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro', 'com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max'
    r265, r270, r2701 = ('com.apple.CoreSimulator.SimRuntime.iOS-26-5', 'com.apple.CoreSimulator.SimRuntime.iOS-27-0',
                         'com.apple.CoreSimulator.SimRuntime.iOS-27-0-1')

    def dev(udid, name, kind=pro, available=True):
        return {'udid': udid, 'name': name, 'isAvailable': available, 'deviceTypeIdentifier': kind, 'state': 'Shutdown'}

    def pair(phone):
        return {'watch': {'name': 'a watch', 'udid': 'WATCH-' + phone, 'state': 'Shutdown'},
                'phone': {'name': 'a phone', 'udid': phone, 'state': 'Shutdown'}, 'state': '(active, disconnected)'}
    return {
        'devicetypes': [{'name': 'iPhone 17 Pro', 'identifier': pro}, {'name': 'iPhone 17 Pro Max', 'identifier': pro_max}],
        'runtimes': [{'version': '26.5', 'identifier': r265, 'isAvailable': True},
                     {'version': '27.0', 'identifier': r270, 'isAvailable': True},
                     {'version': '27.0.1', 'identifier': r2701, 'isAvailable': True}],
        'devices': {r265: [dev('W1', 'FP-wrist iPhone 17 Pro'), dev('B1', 'B phone'), dev('A1', 'A phone'),
                           dev('C1', 'C max', pro_max)],
                    r270: [dev('Z1', 'Z phone')],
                    r2701: [dev('Y1', 'Y phone'), dev('X0', 'X phone', available=False)]},
        'pairs': {'P1': pair('A1'), 'P2': pair('W1')},
    }


def _write_modes(d, logs=None, rcs=None, tree_end='abc1234\n'):
    """Six runs as web-gate.sh writes them; `logs` maps a mode to its spec -> cases (None: no cases, a skip head)."""
    a = [('PASS', 'a one'), ('PASS', 'a two')]
    b = [('PASS', 'b one')]
    base = {'specs/01-a.spec.js': a, 'specs/02-b.spec.js': b}
    logs = logs or {}
    rcs = rcs or {}
    for m in MODES:
        specs = logs.get(m, base)
        if specs is None:
            continue
        out = ['Store: made up', '']
        for spec, cases in specs.items():
            if cases is None:
                out.append('── %s skipped: names its own shells (its classic and shadow runs cover this mode)' % spec)
                continue
            out.append('── %s' % spec)
            out.extend('  %s  %s' % c for c in cases)
        with open(os.path.join(d, 'web-%s.log' % m), 'w') as f:
            f.write('\n'.join(out) + '\n')
        with open(os.path.join(d, 'web-%s.rc' % m), 'w') as f:
            f.write('%s\n' % rcs.get(m, 0))
    with open(os.path.join(d, 'tree-start.txt'), 'w') as f:
        f.write('abc1234\n')
    with open(os.path.join(d, 'tree-end.txt'), 'w') as f:
        f.write(tree_end)
    return d


PMSET = ("2026-12-02 01:08:20 -0400 Sleep               \tEntering Sleep state due to 'Clamshell Sleep':TCPKeepAlive=active Using AC (Charge:100%) 583 secs\n"
         "2026-12-02 01:08:30 -0400 Assertions          \tPID 501(caffeinate) Released PreventUserIdleSystemSleep \"caffeinate command-line tool\" 00:00:10\n"
         "2026-12-02 01:08:32 -0400 DarkWake            \tDarkWake from Deep Idle [CDNP] : due to SMC.OutboxNotEmpty/ Using AC (Charge:100%) 20 secs\n"
         "2026-12-02 05:18:28 +0000 Sleep               \tEntering Sleep state due to 'Maintenance Sleep':TCPKeepAlive=active Using AC (Charge:100%) 988 secs\n"
         "2026-12-02 01:20:00 -0400 Wake                \tWake from Normal Sleep [CDNVA] : due to UserActivity Assertion/ Using BATT (Charge:99%)\n"
         "2026-12-01 23:00:00 -0400 Sleep               \tEntering Sleep state due to 'Idle Sleep':TCPKeepAlive=active Using BATT (Charge:98%) 60 secs\n")


def self_test():
    n, failed = [0], [0]

    def row(name, ok, came=''):
        n[0] += 1
        if not ok:
            failed[0] += 1
            print('FAIL: %s: %s' % (name, came))

    def run(args):
        return subprocess.run([sys.executable, os.path.abspath(__file__)] + args, stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE, universal_newlines=True)

    L = _listing()
    L_ONLY_PAIRED = _listing()
    r265 = 'com.apple.CoreSimulator.SimRuntime.iOS-26-5'
    L_ONLY_PAIRED['devices'][r265] = [x for x in L_ONLY_PAIRED['devices'][r265] if x['udid'] not in ('B1', 'C1')]

    def sim(listing, rt, kind):
        try:
            return pick_sim(listing, rt, kind)
        except NameError:
            raise
        except Exception as e:   # a row reports what came, never stops the others
            return ('raised', repr(e))

    # FP-wrist sorts after 'A phone' and 'B phone' and W1 is paired too, so the row also asks a listing where W1 is
    # unpaired and the only iPhone 17 Pro of 26.5: its name alone must keep it out
    L_WRIST = _listing()
    L_WRIST['devices'][r265] = [x for x in L_WRIST['devices'][r265] if x['udid'] in ('W1', 'C1')]
    del L_WRIST['pairs']['P2']
    r = sim(L, '26.5', 'iPhone 17 Pro')
    rw = sim(L_WRIST, '26.5', 'iPhone 17 Pro')
    row('sim: pairs and FP-wrist are passed over', r == (0, 'B1 B phone') and rw[0] == 1, (r, rw))
    r = sim(L, '27.0', 'iPhone 17 Pro')
    row('sim: the newest patch, an unavailable device passed over', r == (0, 'Y1 Y phone'), r)
    r = sim(L, '27.2', 'iPhone 17 Pro')
    row('sim: needs a runtime', r == (1, "needs: the iOS 27.2 simulator runtime (install it in Xcode's Settings, Components)"), r)
    r = sim(L_ONLY_PAIRED, '26.5', 'iPhone 17 Pro')
    row('sim: needs a device', r == (1, "needs: an iPhone 17 Pro on iOS 26.5 that no watch is paired with (make one: xcrun simctl create 'FP gate iPhone 17 Pro 26.5' com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro com.apple.CoreSimulator.SimRuntime.iOS-26-5)"), r)
    p = run(['sim', '27', 'iPhone 17 Pro'])
    row('sim: MAJOR alone is a usage error', p.returncode == 2, 'exit %d: %s%s' % (p.returncode, p.stdout, p.stderr))

    root = tempfile.mkdtemp(prefix='gate-read.')
    try:
        def folder(name, **kw):
            d = os.path.join(root, name)
            os.mkdir(d)
            return _write_modes(d, **kw)
        a = [('PASS', 'a one'), ('PASS', 'a two')]
        b = [('PASS', 'b one')]
        d_ok = folder('ok')
        d_shadow = folder('shadow', logs={'shadow': {'specs/01-a.spec.js': [('PASS', 'a one'), ('FAIL', 'a two')],
                                                     'specs/02-b.spec.js': b}})
        skipped = {'specs/01-a.spec.js': a, 'specs/02-b.spec.js': None}
        d_skip = folder('skip', logs={'inert1': skipped, 'shadow-inert1': skipped, 'inert60': skipped})
        d_utc_order = folder('utc-order', logs={'utc': {'specs/02-b.spec.js': b,
                                                        'specs/01-a.spec.js': [('PASS', 'a two'), ('PASS', 'a one')]}})
        d_utc_short = folder('utc-short', logs={'utc': {'specs/01-a.spec.js': [('PASS', 'a one')], 'specs/02-b.spec.js': b}})
        d_rc = folder('rc', rcs={'inert60': 1})
        d_missing = folder('missing', logs={'inert60': None})
        d_tree = folder('tree', tree_end='abc1234\n M index.html\n')

        def modes(d):
            try:
                return compare_modes(d)
            except NameError:
                raise
            except Exception as e:
                return ('raised', [repr(e)])

        r = modes(d_ok)
        row('modes: all agree', r[0] == 0 and r[1][-1] == 'WEB MODES AGREE', r)
        r = modes(d_shadow)
        row('modes: shadow fails a case classic passes',
            'DIFFER shadow specs/01-a.spec.js: classic 2 cases, shadow 2' in r[1], r)
        r = modes(d_skip)
        row('modes: an inert mode skips a self-shelled spec', r[0] == 0, r)
        r1, r2 = modes(d_utc_order), modes(d_utc_short)
        row('modes: utc in another order agrees, utc one case short differs', r1[0] == 0 and r2[0] == 1, (r1, r2))
        r = modes(d_rc)
        row('modes: a run that exited 1 differs', r[0] == 1, r)
        r = modes(d_missing)
        row('modes: a missing log differs', r[0] == 1, r)
        r = modes(d_tree)
        row('modes: the tree changed', 'the tree changed while the gate ran' in r[1] and r[0] == 1, r)
    finally:
        shutil.rmtree(root, ignore_errors=True)

    # slept: only the event column counts (an assertion naming a sleep, a DarkWake, a Wake are no Sleep events), each
    # line's time read with its own offset (05:18:28 +0000 is 01:18:28 at -0400), both ends of the window counted
    lines = PMSET.split('\n')
    start = datetime.datetime(2026, 12, 2, 1, 0, 0, tzinfo=datetime.timezone(datetime.timedelta(hours=-4))).timestamp()
    r = sleeps(PMSET, start, start + 30 * 60)
    row('slept', r == [lines[0], lines[3]], r)

    if failed[0]:
        print('gate-read self-test: %d cases, %d failed' % (n[0], failed[0]))
        return 1
    print('gate-read self-test: %d cases, every one as expected' % n[0])
    return 0


MODES = ['classic', 'shadow', 'inert1', 'shadow-inert1', 'inert60', 'utc']


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
