"""Native Settings' drills (build 65): what the owner is left with when something ends, turns off or is pressed twice while
the Settings tab is the iPhone's own list. All on the tab root but the last, on the bundled page, offline.

Three words the checks use. The LIST in front: Settings selected and native, no visit, the list on screen with the
page's rows, the web view hidden under it, the bar shown. A VISIT: one of the page's own sheets over the list, the web
view shown and see-through, the bar down. The page's own Settings (WEB): the web view shown, neither it nor the page
(html.fp-under, which leaves nothing of the web Settings to see) see-through any more, the bar shown.

  set-wckill    the WebContent killed during a visit: the new document starts with the list still up, the bar comes back,
                the list never turned into the page's own, and the next taps work (a page of the list, then a visit)
  set-nobar     the native tab bar switched off from inside (its own switch, while one of the page's sheets is up): the
                scene falls back at once to the classic root with the page's own Settings under the page's own bar, the
                sheet still open; About > Native Settings then says the bar is off, and offers nothing to press; the next
                launch is classic too; the switch on again brings the native list back at the launch after
  set-policy    the policy file's screens.settings "off" with a page of the list open: WEB at once, the bar and the Coach
                untouched, About says the policy file did it (nothing to reset); "on" again counts from the next document
  set-coach     Coach and back: the list, the hub, the chat pushed over it, Settings by the bar with the chat left there;
                the Coach tab then opens on the hub, as it does from every tab; the chat's own Open Settings lands on the
                list; a page left open on the list is still open after a visit to the chat and its Back; no intent fails
  set-twice     a double tap on Restore previous programme and on Import: one question each, a yes swaps the programmes
                once (twice would bring the first one back), a no leaves every key as it was; Import with no file asks
                for the file picker once
  set-restore   a restore round trip through the list's own rows: Export backup writes its file, the data changes,
                Import reads that file, asks, and puts the old data back; Undo last restore asks and brings the change
                back. The file is read from the app's Documents folder by the runner and handed to the row in the file
                picker's place (ShellProbe's `settings.press` value)
  set-marker    a crash marker of the list left behind (presenting settings@...): the next launch shows the page's own
                Settings under the native bar with the Coach still native, About says why, once; Try native Settings
                again brings the list back at the launch after
  set-breaker   three settings.* questions in a row with no answer (the page's thread blocked): what goes off is written
                down (the list alone, for this page build: the bar and the Coach stay); About says it is paused; Try
                native Settings again brings it back at the next launch
  set-classic   the classic root: there is no native Settings. The page's own draws under the page's own bar, the flag
                names no kinds, ShellProbe's three steps are errors that do nothing, About says the native bar is off

SELF_TEST(case) (native-shell.py --self-test runs it): the readings of a made-up state that is right for each word above,
then one fault at a time, and each drill's own judging on made-up facts.
"""
import glob
import json
import os

import native_shell as shell
from native_shell import intent, js, mark, state, step, wait

S_KILL, S_BAR, S_POLICY, S_COACH = 'set-wckill', 'set-nobar', 'set-policy', 'set-coach'
S_TWICE, S_RESTORE, S_MARKER, S_BREAKER, S_CLASSIC = 'set-twice', 'set-restore', 'set-marker', 'set-breaker', 'set-classic'
ON_SETTINGS = ['-devNav', 'settings']
MIN_ROWS = 20                 # the list has about forty; a page of it a handful
PAGE_ROW, SHEET_ROW = 'programme.schedule', shell.VISIT_ROW   # a page of the list's own; a sheet of the page's
CLOSE_JS = "document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); return true;"
SET_RETRY_JS = "var b = document.getElementById('fp-set-retry'); if (!b) return { clicked: false }; b.click(); return { clicked: true };"
BAR_FLIP_JS = "toggleNativeTabs(); return true;"
# What a restore and a programme swap change, as stored (never the key; the values stay in the probe's own log).
DATA_JS = r"""
var o = {};
['kt_user_name', 'kt_runs', 'kt_sessions', 'kt_routine', 'kt_weights', 'kt_unit_w', 'kt_coach_msgs'].forEach(function (k) { o[k] = localStorage.getItem(k); });
var day = function (r) { return r && r.dayNames ? r.dayNames.Push || '' : ''; };
return { data: o, now: day(lsGet('kt_routine')), aside: day(lsGet('kt_routine_backup')), undo: !!localStorage.getItem('kt_pre_restore') };
"""
# Two programmes that differ by one day's name: the one in use, and the one Restore previous programme brings back.
TWO_JS = r"""
var r = getCustomRoutine(); if (!r) return { error: 'no programme' };
var a = JSON.parse(JSON.stringify(r)), b = JSON.parse(JSON.stringify(r));
a.dayNames = Object.assign({}, a.dayNames, { Push: args.now }); b.dayNames = Object.assign({}, b.dayNames, { Push: args.aside });
delete b._w; delete b._clock;
var ok = lsSet('kt_routine', a) !== false && lsSet('kt_routine_backup', b) !== false; render();
return { ok: ok };
"""
UNDER_JS = "return { under: document.documentElement.classList.contains('fp-under') };"
NAME_JS = "_saveUserName(args.name); return localStorage.getItem('kt_user_name');"
CHANGE_JS = r"""
_saveUserName(args.name);
var runs = (lsGet('kt_runs') || []).slice();
runs.unshift({ id: Date.now(), date: todayISO(), distance: 3.21, time: '20:00', type: 'easy' });
lsSet('kt_runs', runs); render();
return { runs: runs.length };
"""


# ── what a state shows ───────────────────────────────────────────────────────────────────────────────────────────────

def face(e):
    """What the owner sees of Settings at a state, read from the root, the list's host and the page."""
    r, w, b, se = shell.root(e), shell.rweb(e), shell.rbar(e), (e or {}).get('settings') or {}
    return {'root': r.get('kind'), 'fell': (r.get('fellBack') or {}).get('why'), 'tab': r.get('selected'),
            'mode': shell.rsettings(e).get('mode'), 'visit': shell.rsettings(e).get('visit'), 'list': shell.settings_host(e).get('onScreen'),
            'path': se.get('path'), 'rows': len(se.get('rows') or []), 'web': w.get('hidden') is False, 'clear': w.get('clear'),
            'bar': b.get('hidden') is False, 'pageTab': shell.page(e).get('tab'), 'sheets': shell.page(e).get('sheetsOpen') or 0,
            'marker': any(l.startswith('presenting settings@') for l in shell.screen_markers(e))}


def own(label):
    """Steps: a state where the page's own Settings should stand, and whether the page is still see-through there."""
    return [state(label), js('under ' + label, UNDER_JS)]


def own_face(ev, label):
    """The face at an own() state, with `under`: html.fp-under (None when it was not read)."""
    return dict(face(ev.state(label)), under=result(ev, 'under ' + label).get('under'))


def on_tab(f):
    return f['root'] == 'tabs' and f['fell'] is None and f['tab'] == 'settings' and f['pageTab'] == 'settings'


def is_list(f, path=()):
    """The LIST in front (or, with `path`, that page of it)."""
    return on_tab(f) and f['mode'] == 'native' and f['visit'] is False and f['list'] is True and f['path'] == list(path) \
        and f['rows'] >= (1 if path else MIN_ROWS) and f['web'] is False and f['bar'] is True and f['sheets'] == 0 and f['marker'] is True


def is_visit(f):
    return on_tab(f) and f['mode'] == 'native' and f['visit'] is True and f['web'] is True and f['clear'] is True and f['bar'] is False \
        and f['sheets'] >= 1 and f['marker'] is False


def is_web(f, sheets=0):
    return on_tab(f) and f['mode'] == 'web' and f['visit'] is False and not f['list'] and f['web'] is True and not f['clear'] \
        and f['bar'] is (sheets == 0) and f['sheets'] == sheets and f['marker'] is False and f.get('under') is False


def is_classic(f, sheets=0):
    return f['root'] == 'classic' and f['pageTab'] == 'settings' and not f['mode'] and not f['list'] and f['sheets'] == sheets \
        and f['marker'] is False and f.get('under') is False


def is_fallen(f):
    """The bar switched off in a visit: the page's own Settings, its sheet still open, on a tab root that fell back."""
    return f['fell'] is not None and not f['list'] and f['web'] is True and not f['clear'] and f['pageTab'] == 'settings' and f['sheets'] == 1 \
        and f['marker'] is False and f.get('under') is False


def press(row, value=None, ms=1200):
    return [step('settings.press', id=row, **({} if value is None else {'value': value})), wait(ms)]


def presses(ev):
    return [{k: x.get(k) for k in ('id', 'ok', 'error') if k in x} for x in ev.all('settings.press')]


def result(ev, label):
    r = (ev.first('js', label=label) or {}).get('result')
    return r if isinstance(r, dict) else {}


def failures(ev):
    """The intents that failed or found no page (an answer, a refusal included, is neither)."""
    return [(r.get('name'), r.get('outcome')) for r in shell.intents(ev) if str(r.get('outcome', '')).startswith('failed')]


def about_set(ev, label):
    ab = shell.about_of(ev, label)
    return {'sub': ab.get('setSub'), 'retry': ab.get('setRetry'), 'sheet': (ab.get('setSheet') or '')[:300],
            'status': shell.ab_screen(ab, 'settings')}


def offered(e):
    """The pieces the document is offered, says and gets: (the flag's, the hello's, the link's), each sorted."""
    return [sorted((shell.page(e).get('flag') or {}).get('screens') or []), sorted((shell.fp(e).get('hello') or {}).get('screens') or []),
            sorted(shell.shellst(e).get('negotiated') or [])]


# ── the page's process killed during a visit ─────────────────────────────────────────────────────────────────────────

def scen_kill(c):
    s = S_KILL
    ev = shell.shell_probe(c.sim, 'set-wckill', [
        [wait(1800), state('list'), *press(SHEET_ROW, ms=1800), state('visit'), mark('visit'), step('killWebContent')],
        [state('start'), wait(2500), state('after'), mark('after-kill'), *press(PAGE_ROW), state('page'), *press('schedule.wed'), state('day'),
         step('settings.retap'), wait(1200), *press(SHEET_ROW, ms=1800), state('visit again'), js('close', CLOSE_JS), wait(1500), state('closed')]],
        args=ON_SETTINGS, timeout=150)
    f = {n: face(ev.state(n)) for n in ('list', 'visit', 'start', 'after', 'page', 'day', 'visit again', 'closed')}
    c.rep.check(s, 'before the kill: the native list, then a visit over it (one of the page\'s sheets)', is_list(f['list']) and is_visit(f['visit']),
                {'list': f['list'], 'visit': f['visit'], 'presses': presses(ev)})
    b0, b1 = shell.fp(ev.state('visit')).get('boot'), shell.fp(ev.state('after')).get('boot')
    kill = (ev.first('killWebContent') or {}).get('t', 9e9)
    c.rep.check(s, 'the kill started a new document (a new boot, the scene\'s second)', bool(b0) and bool(b1) and b0 != b1
                and (shell.shellst(ev.state('after')).get('documents') or 0) >= 2, {'boot': [b0, b1], 'documents': shell.shellst(ev.state('after')).get('documents')})
    gone = [e for e in ev.all('state') if e.get('t', 0) > kill and shell.rsettings(e).get('mode') != 'native']
    c.rep.check(s, 'the visit ended with the page: the bar is back and the list in front, native in every state since the kill',
                f['start']['mode'] == 'native' and is_list(f['after']) and not gone, {'start': f['start'], 'after': f['after'], 'not native': [e.get('label') for e in gone]})
    c.rep.check(s, 'the next taps work: a page of the list, a day on it, the list again by the tab, and a visit that opens and closes',
                is_list(f['page'], ['schedule']) and is_list(f['day'], ['schedule', 'day.wed']) and is_visit(f['visit again']) and is_list(f['closed']),
                {n: f[n] for n in ('page', 'day', 'visit again', 'closed')} | {'presses': presses(ev)})
    book = (shell.shellst(ev.state('closed')).get('book') or {}).get('screens')
    c.rep.check(s, 'nothing counted as a failure of the new document', not [x for x in failures(ev)] and not book, {'failed': failures(ev), 'book': book})


# ── the native tab bar switched off from inside ──────────────────────────────────────────────────────────────────────

def scen_bar(c):
    s = S_BAR
    ev = shell.shell_probe(c.sim, 'set-nobar', [[wait(1800), state('list'), *press(SHEET_ROW, ms=1800), state('visit'), js('off', BAR_FLIP_JS), wait(3000),
                                                 *own('off'), mark('bar-off'), js('close', CLOSE_JS), wait(1200), *shell.about('set', 'about'),
                                                 state('about'), mark('about')]], args=ON_SETTINGS, timeout=150)
    f = {n: face(ev.state(n)) for n in ('list', 'visit')} | {'off': own_face(ev, 'off')}
    sw = [(x.get('screen'), x.get('on')) for x in shell.page_events(ev, 'setSwitch')]
    c.rep.check(s, 'the bar\'s own switch, turned off in a visit over the list, asks the shell once (setSwitch tabs off)', is_list(f['list']) and is_visit(f['visit'])
                and len(sw) == 1 and sw[0][0] == 'tabs' and sw[0][1] in (False, 0), {'list': f['list'], 'visit': f['visit'], 'setSwitch': sw})
    p = shell.page(ev.state('off'))
    c.rep.check(s, 'the scene falls back at once: no native list, the page\'s own Settings with the sheet still open, in the page\'s own look '
                '(tabs mode over)', is_fallen(f['off']) and not p.get('tabsMode'),
                {'off': f['off'], 'tabsMode': p.get('tabsMode'), 'fellBack': shell.root(ev.state('off')).get('fellBack')})
    a = about_set(ev, 'about')
    c.rep.check(s, 'About > Native Settings says "%s", with nothing to press for it' % shell.NEEDS_BAR, a['sub'] == shell.NEEDS_BAR and a['retry'] is False, a)
    ev = shell.shell_probe(c.sim, 'set-nobar-next', [[wait(1800), *own('next'), mark('next-launch'), js('sheet', "openNativeTabsSheet(); return true;"), wait(1500),
                                                      js('on', BAR_FLIP_JS), wait(1500), state('on')]], args=ON_SETTINGS)
    n = own_face(ev, 'next')
    c.rep.check(s, 'the next launch builds the classic root: the page\'s own Settings under the page\'s own bar', is_classic(n)
                and shell.page(ev.state('next')).get('tabsDisplay') not in (None, 'none'), n | {'tabsDisplay': shell.page(ev.state('next')).get('tabsDisplay')})
    ev = shell.shell_probe(c.sim, 'set-nobar-back', [[wait(1800), state('back')]], args=ON_SETTINGS)
    c.rep.check(s, 'the switch on again: the launch after has the native bar and the native list', is_list(face(ev.state('back'))), face(ev.state('back')))


# ── the policy file while the list is up ─────────────────────────────────────────────────────────────────────────────

def scen_policy(c):
    s = S_POLICY
    base = shell.policy_json(c)
    c.sim.terminate()
    with open(c.sim.path('fp-policy.json'), 'w') as f:
        f.write(base)

    def hook(text):
        return step('hook', name='policy', json=text)
    ev = shell.shell_probe(c.sim, 'set-policy', [
        [wait(1800), *press(PAGE_ROW), state('page'), hook(shell.policy_json(c, settings='off')), wait(2200), *own('off'), mark('policy-off'),
         *shell.about('set', 'about'), mark('about'), js('close', CLOSE_JS), wait(900), step('tapTab', tab='coach'), wait(1200), state('coach'),
         step('tapTab', tab='settings'), wait(900), hook(base), wait(1200), *own('on again'), step('reload')],
        [wait(2500), state('next document'), mark('next-document')]],
        args=[*ON_SETTINGS, '-fpPolicyFile', 'fp-policy.json', '-fpPolicyEvery', '0'], timeout=170)
    f = {n: face(ev.state(n)) for n in ('page', 'next document')} | {n: own_face(ev, n) for n in ('off', 'on again')}
    off = shell.fp(ev.state('off')).get('off') or {}
    so = shell.intents(ev, 'screens.off')
    c.rep.check(s, 'screens.settings "off" with a page of the list open: the page\'s own Settings at once (screens.off answered, "withdrawn"), the bar shown',
                is_list(f['page'], ['schedule']) and is_web(f['off']) and off.get('settings') == 'withdrawn' and bool(so)
                and all(r.get('outcome') == 'done' for r in so), {'page': f['page'], 'off': f['off'], 'why': off, 'screens.off': [r.get('outcome') for r in so]})
    co = ev.state('coach')
    c.rep.check(s, 'only Settings goes: the Coach tab stays native, nothing else is off', sorted(off) == ['settings'] and shell.rcoach(co).get('mode') == 'native'
                and shell.root(co).get('selected') == 'coach', {'off': off, 'coach': shell.rcoach(co)})
    a = about_set(ev, 'about')
    c.rep.check(s, 'About > Native Settings says "%s", with nothing to reset' % shell.POLICY_LINE, a['sub'] == shell.POLICY_LINE and a['retry'] is False
                and a['status'].get('off') == 'policy', a)
    c.rep.check(s, '"on" again changes nothing in this document; the next one has the native list again', is_web(f['on again'])
                and is_list(f['next document'], f['next document']['path'] or []) and offered(ev.state('next document')) == [c.pieces] * 3,
                {'on again': f['on again'], 'next': f['next document'], 'pieces': offered(ev.state('next document'))})


# ── Coach and back ───────────────────────────────────────────────────────────────────────────────────────────────────

def scen_coach(c):
    s = S_COACH
    open_chat = [step('press', label='Open Chat', where='hub'), step('waitCoach', label='chat up', until='up', ms=8000), wait(1500)]
    ev = shell.shell_probe(c.sim, 'set-coach', [[
        wait(1800), *shell.awake(), state('list'), step('tapTab', tab='coach'), wait(1500), state('hub'), *open_chat, state('chat'), step('tapTab', tab='settings'), wait(1500), state('list 2'), mark('list-over-chat'),
        step('tapTab', tab='coach'), wait(1500), state('hub 2'), *open_chat, state('chat 2'), intent('open settings', 'coach.openSettings'), wait(1800), state('list 3'),
        *press(PAGE_ROW), state('page'), step('tapTab', tab='coach'), wait(1500), *open_chat, state('chat 3'), step('back'),
        step('waitCoach', label='down', until='down', ms=5000), wait(900), state('hub 3'), step('tapTab', tab='settings'), wait(1200), state('page again')]],
        args=ON_SETTINGS, timeout=170)
    f = {n: face(ev.state(n)) for n in ('list', 'list 2', 'list 3', 'page', 'page again')}

    def coach_tab(n, chat):
        e = ev.state(n)
        up = shell.coach(e)
        return shell.root(e).get('selected') == 'coach' and shell.rcoach(e).get('mode') == 'native' and shell.rcoach(e).get('pushed') is chat \
            and bool(up.get('presented')) is chat and not shell.settings_host(e).get('onScreen') and not face(e)['marker']
    c.rep.check(s, 'the list, the Coach\'s hub, the chat, and the list again by the bar', is_list(f['list']) and coach_tab('hub', False) and coach_tab('chat', True)
                and is_list(f['list 2']), {'list': f['list'], 'hub': shell.rcoach(ev.state('hub')), 'chat': shell.rcoach(ev.state('chat')), 'list 2': f['list 2']})
    c.rep.check(s, 'back on Coach by the bar: the hub, as from every tab, and the chat opens again from it', coach_tab('hub 2', False) and coach_tab('chat 2', True),
                {n: shell.rcoach(ev.state(n)) for n in ('hub 2', 'chat 2')})
    op = ev.first('intent-step', label='open settings') or {}
    c.rep.check(s, 'the chat\'s own Open Settings lands on the native list', op.get('outcome') == 'done' and is_list(f['list 3']), {'intent': op.get('outcome'), 'list': f['list 3']})
    c.rep.check(s, 'Back takes the chat down to the hub, and Settings still has the page that was open on it', coach_tab('chat 3', True) and coach_tab('hub 3', False)
                and is_list(f['page'], ['schedule']) and is_list(f['page again'], ['schedule']),
                {'chat': shell.rcoach(ev.state('chat 3')), 'hub': shell.rcoach(ev.state('hub 3')), 'page': f['page'], 'again': f['page again']})
    c.rep.check(s, 'no question to the page failed on the way', not failures(ev), failures(ev))
    c.rep.fact(s, 'the page presented: %s' % ', '.join('%s %d' % (n, len([x for x in shell.page_events(ev, 'present') if x.get('screen') == n]))
                                                       for n in ('coachHome', 'coach', 'settings')))


# ── a double tap on a row that asks ──────────────────────────────────────────────────────────────────────────────────

def twice_checks(d):
    """The judging of set-twice, on what its launches gave (`d`): [(what, ok, detail)]."""
    return [
        ('a double tap on Restore previous programme asks one question', d['asked'] == 1 and d['open'] is True, {k: d[k] for k in ('asked', 'open')}),
        ('its yes swaps the two programmes once (twice would bring the first back)', d['now'] == 'Before' and d['aside'] == 'Now', {k: d[k] for k in ('now', 'aside')}),
        ('a double tap on Import asks one question, and a no leaves everything as it was', d['importAsked'] == 1 and d['sameAfterNo'] is True,
         {k: d[k] for k in ('importAsked', 'sameAfterNo')}),
        ('Import with no file asks for the file picker once: the second tap finds it up', d['picking'] == 'data.import' and d['pickers'] == 1 and d['refused'] is True,
         {k: d[k] for k in ('picking', 'pickers', 'refused')}),
    ]


def scen_twice(c):
    s = S_TWICE
    backup = json.dumps({'kt_user_name': 'Twice', 'kt_sessions': [], 'kt_runs': []})
    ev = shell.shell_probe(c.sim, 'set-twice', [[
        wait(1800), js('two', TWO_JS, now='Now', aside='Before'), wait(900), state('list'),
        step('settings.press', id='programme.restore'), step('settings.press', id='programme.restore'), wait(1500), state('asked'), mark('one-question'),
        step('confirm', yes=True), wait(1800), js('swapped', DATA_JS), state('swapped'),
        step('settings.press', id='data.import', value=backup), step('settings.press', id='data.import', value=backup), wait(1500), state('import asked'), mark('one-import'),
        step('confirm', yes=False), wait(1500), js('after no', DATA_JS), state('after no'),
        step('settings.press', id='data.import'), step('settings.press', id='data.import'), wait(2500), state('picker'), mark('one-picker')]],
        args=ON_SETTINGS, timeout=170)
    con = shell.page_events(ev, 'confirm')
    cut = (ev.first('confirm') or {}).get('t', 9e9)
    sw, no = result(ev, 'swapped'), result(ev, 'after no')
    st = shell.settings_host(ev.state('picker')).get('store') or {}
    notes = [x for x in st.get('events') or [] if x.startswith(('data.import: the file picker', 'press data.import: its picker is up'))]
    c.rep.check(s, 'two programmes that differ are in place, the list in front', result(ev, 'two').get('ok') is True and is_list(face(ev.state('list'))),
                {'two': result(ev, 'two'), 'list': face(ev.state('list'))})
    d = {'asked': len([x for x in con if x.get('t', 0) < cut]), 'open': bool((shell.screens(ev.state('asked')).get('overlay') or {}).get('confirm')),
         'now': sw.get('now'), 'aside': sw.get('aside'), 'importAsked': len([x for x in con if x.get('t', 0) >= cut]),
         'sameAfterNo': bool(sw.get('data')) and sw.get('data') == no.get('data') and no.get('undo') is False,
         'picking': st.get('picking'), 'pickers': len([x for x in notes if x.endswith('the file picker')]), 'refused': any('is up' in x for x in notes)}
    for what, ok, detail in twice_checks(d):
        c.rep.check(s, what, ok, detail | {'presses': presses(ev)})
    c.rep.check(s, 'after each question the list is in front again and its rows free', all(is_list(face(ev.state(n))) and not [
        r for r in (shell.settings_host(ev.state(n)).get('store') or {}).get('rows') or [] if r.get('busy') or r.get('out')] for n in ('swapped', 'after no')),
        {n: face(ev.state(n)) for n in ('swapped', 'after no')})


# ── a restore, there and back ────────────────────────────────────────────────────────────────────────────────────────

def restore_checks(d):
    """The judging of set-restore on the three readings (as exported, as changed, after each step): [(what, ok, detail)]."""
    def differ(a, b):
        return sorted(k for k in set(a or {}) | set(b or {}) if (a or {}).get(k) != (b or {}).get(k))
    back, undone = differ(d['exported'], d['restored']), differ(d['changed'], d['undone'])
    return [
        ('the data changed after the export (the name, a run)', {'kt_runs', 'kt_user_name'} <= set(differ(d['exported'], d['changed'])), differ(d['exported'], d['changed'])),
        ('Import, answered yes, puts back the data as it was exported', bool(d['restored']) and not back, {'differ': back}),
        ('Undo last restore, answered yes, brings the change back, and its row goes', bool(d['undone']) and not undone and d['rowBefore'] is True
         and d['rowAfter'] is False, {'differ': undone, 'row': [d['rowBefore'], d['rowAfter']]}),
    ]


def scen_restore(c):
    s = S_RESTORE
    folder = c.sim.path('Documents', 'Supero')
    for p in glob.glob(os.path.join(folder, 'supero-backup-*.json')):
        os.remove(p)
    ev = shell.shell_probe(c.sim, 'set-restore-export', [[
        wait(1800), js('name', NAME_JS, name='Before'), wait(600), js('exported', DATA_JS), step('settings.press', id='data.export'), wait(2500),
        state('exported'), mark('exported', cap=1500, transient=True), js('change', CHANGE_JS, name='After'), wait(900), js('changed', DATA_JS)]], args=ON_SETTINGS, timeout=120)
    files = sorted(glob.glob(os.path.join(folder, 'supero-backup-*.json')))
    toasts = [x.get('text') for x in shell.page_events(ev, 'toast')]
    text = ''
    if len(files) == 1:
        with open(files[0], encoding='utf-8') as fh:
            text = fh.read()
    try:
        whole = json.loads(text)
    except ValueError:
        whole = {}
    c.rep.check(s, 'Export backup writes one backup file, says so, and leaves the key out of it', len(files) == 1 and whole.get('kt_user_name') == 'Before'
                and shell.API_KEY not in text and any(str(t).startswith('Saved to Files') for t in toasts),
                {'files': [os.path.basename(p) for p in files], 'bytes': len(text), 'keys': len(whole), 'toasts': toasts})
    if not text:
        return
    exported, changed = result(ev, 'exported').get('data'), result(ev, 'changed').get('data')

    def undo_row(e):
        return any(r.get('id') == 'data.undorestore' for r in ((e or {}).get('settings') or {}).get('rows') or [])
    ev = shell.shell_probe(c.sim, 'set-restore-import', [[
        wait(1800), state('list'), step('settings.press', id='data.import', value=text), wait(2000), state('asked'), mark('asked'), step('confirm', yes=True), wait(2500),
        js('restored', DATA_JS), state('restored'), mark('restored'), step('settings.press', id='data.undorestore'), wait(1500), state('undo asked'), step('confirm', yes=True),
        wait(2500), js('undone', DATA_JS), state('undone')]], args=ON_SETTINGS, timeout=150)
    asked = [(e.get('label'), bool((shell.screens(e).get('overlay') or {}).get('confirm'))) for e in ev.all('state')]
    c.rep.check(s, 'each asks first, over the list, and is answered in the shell\'s question', dict(asked).get('asked') is True and dict(asked).get('undo asked') is True
                and [x.get('tapped') for x in ev.all('confirm')] == [True, True], {'questions': asked, 'answers': [x.get('tapped') for x in ev.all('confirm')], 'presses': presses(ev)})
    d = {'exported': exported, 'changed': changed, 'restored': result(ev, 'restored').get('data'), 'undone': result(ev, 'undone').get('data'),
         'rowBefore': undo_row(ev.state('restored')), 'rowAfter': undo_row(ev.state('undone'))}
    for what, ok, detail in restore_checks(d):
        c.rep.check(s, what, ok, detail)
    c.rep.check(s, 'the list is in front throughout, and no question to the page failed', all(is_list(face(ev.state(n))) for n in ('list', 'restored', 'undone')) and not failures(ev),
                {n: face(ev.state(n)) for n in ('list', 'restored', 'undone')} | {'failed': failures(ev)})


# ── off after a crash, or after three questions with no answer ───────────────────────────────────────────────────────

def off_launch(c, s, ev, label, line, off):
    """A launch with Settings off for this page build: the page's own under the native bar, every other piece there, and
    About saying why with Try native Settings again."""
    e = ev.state(label)
    f, rest = own_face(ev, label), c.left('settings')
    c.rep.check(s, 'only Settings is off: %s offered and negotiated, the page\'s own Settings under the native bar' % ', '.join(rest),
                is_web(f) and offered(e) == [rest] * 3, {'face': f, 'pieces': offered(e)})
    a = about_set(ev, 'about')
    c.rep.check(s, 'About > Native Settings says "%s" and offers Try native Settings again' % line, a['sub'] == line and a['retry'] is True
                and a['status'].get('off') == off, a)


def try_again(c, s, name, line, verdicts=False):
    """About's Try native Settings again, then the launch after it."""
    ev = shell.shell_probe(c.sim, name + '-retry', [[wait(1500), *shell.about('set', 'before'), js('retry', SET_RETRY_JS), wait(1500), js('after', shell.ABOUT_READ_JS),
                                                    *own('retried'), mark('retried')]], args=ON_SETTINGS, verdicts=verdicts)
    resets = [x.get('screen') for x in shell.page_events(ev, 'reset')]
    b, a = about_set(ev, 'before'), about_set(ev, 'after')
    c.rep.check(s, 'Try native Settings again asks the shell to reset settings alone; the row says it is back from the next launch',
                b['sub'] == line and result(ev, 'retry').get('clicked') is True and resets == ['settings'] and a['sub'] == shell.BACK_LINE and is_web(own_face(ev, 'retried'), 1),
                {'before': b['sub'], 'after': a['sub'], 'resets': resets, 'face': own_face(ev, 'retried')})
    ev = shell.shell_probe(c.sim, name + '-back', [[wait(1800), state('back'), mark('back')]], args=ON_SETTINGS, verdicts=verdicts)
    e = ev.state('back')
    c.rep.check(s, 'the next launch has the native list again', is_list(face(e)) and offered(e) == [c.pieces] * 3 and not shell.trip_of(e, 'settings')
                and not shell.verdicts(e, c, 'settings'), {'face': face(e), 'pieces': offered(e)})


def scen_marker(c):
    s = S_MARKER
    path, line = shell.plant(c, 'settings', s)
    ev = shell.shell_probe(c.sim, 'set-marker', [[wait(1500), *own('marker'), mark('web-settings'), *shell.about('set', 'about'), mark('about')]], args=ON_SETTINGS, verdicts=True)
    e, launch = ev.state('marker'), ev.first('launch') or {}
    vs = shell.verdicts(e, c, 'settings')
    c.rep.check(s, 'the marker is found once, gives one verdict for this shell and page build, and is removed', launch.get('markersFound') == [line] and len(vs) == 1
                and not os.path.exists(path), {'found': launch.get('markersFound'), 'verdicts': vs, 'file there': os.path.exists(path)})
    off_launch(c, s, ev, 'marker', shell.CRASH_LINE, 'crash')
    ev = shell.shell_probe(c.sim, 'set-marker-2', [[wait(1500), *own('again')]], args=ON_SETTINGS, verdicts=True)
    e, launch = ev.state('again'), ev.first('launch') or {}
    c.rep.check(s, 'it acts once: no marker at the next launch, no second verdict, still the page\'s own Settings', launch.get('markersFound') == []
                and len(shell.verdicts(e, c, 'settings')) == 1 and is_web(own_face(ev, 'again')), {'found': launch.get('markersFound'), 'verdicts': shell.verdicts(e, c, 'settings'), 'face': own_face(ev, 'again')})
    try_again(c, s, 'set-marker', shell.CRASH_LINE, verdicts=True)


def scen_breaker(c):
    s = S_BREAKER
    calls = [intent('question %d' % i, 'settings.page', path=[]) for i in (1, 2, 3)]
    ev = shell.shell_probe(c.sim, 'set-breaker', [[wait(1800), state('list'), step('blockPage', ms=9000), wait(150), *calls, wait(7500), *own('tripped'), mark('tripped')]],
                           args=ON_SETTINGS, timeout=140)
    e = ev.state('tripped')
    outs = [(ev.first('intent-step', label='question %d' % i) or {}).get('outcome') for i in (1, 2, 3)]
    book = (shell.shellst(e).get('book') or {}).get('screens') or {}
    tripped = sorted(k for k, v in book.items() if (v or {}).get('trip'))
    off = shell.fp(e).get('off') or {}
    c.rep.fact(s, 'three settings.page in a row with no answer (%s): off for page %s: %s; the page heard %s; the bar %s, the Coach tab %s, the link %s' % (
        ', '.join(map(str, outs)), (book.get('settings') or {}).get('pageBuild'), {k: (book[k].get('trip') or {}).get('reason') for k in tripped}, off,
        'stays' if shell.rbar(e).get('hidden') is False and not shell.root(e).get('fellBack') else 'went', shell.rcoach(e).get('mode'), shell.shellst(e).get('phase')))
    c.rep.check(s, 'three in a row turn off the native Settings alone (failures), for this page build', outs == ['failed timeout'] * 3 and tripped == ['settings']
                and (book['settings'].get('trip') or {}).get('reason') == 'failures' and book['settings'].get('pageBuild') == c.page and off == {'settings': 'failures'},
                {'outcomes': outs, 'book': book, 'off': off})
    c.rep.check(s, 'the page\'s own Settings stands there once the page answers again, under the native bar', is_list(face(ev.state('list'))) and is_web(own_face(ev, 'tripped')), own_face(ev, 'tripped'))
    ev = shell.shell_probe(c.sim, 'set-breaker-next', [[wait(1500), *own('next'), *shell.about('set', 'about'), mark('about')]], args=ON_SETTINGS)
    off_launch(c, s, ev, 'next', shell.PAUSED_LINE, 'breaker')
    try_again(c, s, 'set-breaker', shell.PAUSED_LINE)


# ── the classic root ─────────────────────────────────────────────────────────────────────────────────────────────────

def scen_classic(c):
    s = S_CLASSIC
    ev = shell.shell_probe(c.sim, 'set-classic', [[wait(1500), *own('settings'), mark('settings'), step('settings.press', id=PAGE_ROW), step('settings.back'), step('settings.retap'),
                                                   wait(600), *own('after steps'), *shell.about('set', 'about'), *own('about'), mark('about')]], args=ON_SETTINGS)
    e = ev.state('settings')
    flag = shell.page(e).get('flag') or {}
    c.rep.check(s, 'there is no native Settings: the page\'s own draws under the page\'s own bar; the flag names no kinds and no such piece', is_classic(own_face(ev, 'settings'))
                and shell.page(e).get('tabsDisplay') not in (None, 'none') and 'settings' not in flag and offered(e) == [c.pieces] * 3 and 'settings' not in c.pieces,
                {'face': own_face(ev, 'settings'), 'flag': sorted(flag), 'pieces': offered(e)})
    errs = [(ev.first(n) or {}).get('error') for n in ('settings.press', 'settings.back', 'settings.retap')]
    c.rep.check(s, 'the list\'s steps are errors that do nothing', all(str(x).startswith('no tab root') for x in errs) and is_classic(own_face(ev, 'after steps'))
                and not [r for r in shell.intents(ev) if str(r.get('name')).startswith('settings.')], {'errors': errs, 'face': own_face(ev, 'after steps')})
    line = shell.TABS_OS if c.os_major and c.os_major < 26 else shell.NEEDS_BAR
    a = about_set(ev, 'about')
    c.rep.check(s, 'About > Native Settings says "%s", its sheet open over the page as ever, with nothing to press for it' % line,
                a['sub'] == line and a['retry'] is False and bool(a['sheet']) and is_classic(own_face(ev, 'about'), 1), a | {'face': own_face(ev, 'about')})


# ── the judging, with no simulator ───────────────────────────────────────────────────────────────────────────────────

def kinds():
    """The kind of every row of the native list as the page builds it (FPCore's fixture, tests/golden/dump-settings.js)."""
    p = os.path.join(shell.HERE, '..', '..', 'ios', 'App', 'FPKit', 'Tests', 'FPCoreTests', 'Fixtures', 'settings', 'everyday.json')
    with open(p, encoding='utf-8') as f:
        return {r['id']: r['kind'] for s in json.load(f)['sections'] for r in s['rows']}


def SELF_TEST(case):
    k = kinds()
    case('set-*: the row the tools press for a visit opens a sheet of the page\'s (kind web), the one for a page a page (kind nav)',
         k.get(SHEET_ROW) == 'web' and k.get(PAGE_ROW) == 'nav' and k.get('about.theme') == 'nav', {i: k.get(i) for i in (SHEET_ROW, PAGE_ROW, 'about.theme')})
    base = {'root': 'tabs', 'fell': None, 'tab': 'settings', 'mode': 'native', 'visit': False, 'list': True, 'path': [], 'rows': 40, 'web': False,
            'clear': True, 'bar': True, 'pageTab': 'settings', 'sheets': 0, 'marker': True}
    visit = dict(base, visit=True, list=False, web=True, bar=False, sheets=1, marker=False)
    web = dict(base, mode='web', list=False, web=True, clear=False, path=[], rows=0, marker=False, under=False)
    classic = dict(base, root='classic', tab=None, mode=None, visit=None, list=None, web=False, clear=None, bar=False, marker=False, under=False)
    fallen = dict(web, root='classic', fell='switch', tab=None, mode=None, visit=None, bar=False, sheets=1)
    wrong = {'root': 'classic', 'fell': 'switch', 'tab': 'coach', 'visit': None, 'rows': 0, 'pageTab': 'log', 'path': ['theme']}
    for word, fn, good, flips in (('the LIST', is_list, base, ('root', 'fell', 'tab', 'visit', 'rows', 'pageTab', 'path', 'mode', 'list', 'web', 'bar', 'sheets', 'marker')),
                                  ('a VISIT', is_visit, visit, ('root', 'fell', 'tab', 'visit', 'pageTab', 'mode', 'web', 'clear', 'bar', 'sheets', 'marker')),
                                  ('WEB', is_web, web, ('root', 'fell', 'tab', 'visit', 'pageTab', 'mode', 'list', 'web', 'clear', 'bar', 'sheets', 'marker', 'under')),
                                  ('the bar switched off', is_fallen, fallen, ('pageTab', 'list', 'web', 'clear', 'sheets', 'marker', 'under'))):
        case('set-*: a state that is right reads as %s' % word, fn(good) is True, good)
        let = [k for k in flips if fn(dict(good, **{k: wrong[k] if k in wrong else ('native' if good['mode'] == 'web' else 'web') if k == 'mode'
                                                    else (0 if good['sheets'] else 1) if k == 'sheets' else not good[k]}))]
        case('set-*: %s with any one of %d fields wrong does not' % (word, len(flips)), not let, let)
    case('set-*: the classic root\'s Settings reads as such, and the list, a visit and WEB do not', is_classic(classic) and not any(map(is_classic, (base, visit, web))), classic)
    unread = [n for n, fn, good in (('WEB', is_web, web), ('classic', is_classic, classic), ('the bar switched off', is_fallen, fallen))
              for u in (True, None) if fn(dict(good, under=u))]
    case('set-*: the page\'s own Settings left see-through (html.fp-under: an empty screen), or its class unread, is none of its three words', not unread, unread)
    case('set-*: a state that never came reads as none of them', not any(fn(face(None)) for fn in (is_list, is_visit, is_web, is_classic)), face(None))
    good = {'asked': 1, 'open': True, 'now': 'Before', 'aside': 'Now', 'importAsked': 1, 'sameAfterNo': True, 'picking': 'data.import', 'pickers': 1, 'refused': True}
    case('%s: a run that went right passes' % S_TWICE, all(ok for _, ok, _ in twice_checks(good)), None)
    for k, v, i in (('asked', 2, 0), ('open', False, 0), ('now', 'Now', 1), ('aside', 'Before', 1), ('importAsked', 2, 2), ('sameAfterNo', False, 2), ('picking', None, 3), ('pickers', 2, 3)):
        got = [ok for _, ok, _ in twice_checks(dict(good, **{k: v}))]
        case('%s: %s = %r fails its own check alone' % (S_TWICE, k, v), got == [n != i for n in range(4)], got)
    old, new = {'kt_user_name': 'Before', 'kt_runs': '[]', 'kt_weights': '{}'}, {'kt_user_name': 'After', 'kt_runs': '[1]', 'kt_weights': '{}'}
    good = {'exported': old, 'changed': new, 'restored': dict(old), 'undone': dict(new), 'rowBefore': True, 'rowAfter': False}
    case('%s: a run that went right passes' % S_RESTORE, all(ok for _, ok, _ in restore_checks(good)), None)
    for k, v, i in (('restored', new, 1), ('restored', dict(old, kt_weights='{"a":1}'), 1), ('restored', None, 1), ('undone', old, 2), ('undone', None, 2), ('rowBefore', False, 2), ('rowAfter', True, 2)):
        got = [ok for _, ok, _ in restore_checks(dict(good, **{k: v}))]
        case('%s: %s wrong fails its own check alone' % (S_RESTORE, k), got == [n != i for n in range(3)], got)


SCENARIOS = [
    (S_KILL, scen_kill, 70, False, {'roots': 'tabs'}),
    (S_BAR, scen_bar, 71, False, {'roots': 'tabs'}),
    (S_POLICY, scen_policy, 72, False, {'roots': 'tabs'}),
    (S_COACH, scen_coach, 73, False, {'roots': 'tabs'}),
    (S_TWICE, scen_twice, 74, False, {'roots': 'tabs'}),
    (S_RESTORE, scen_restore, 75, False, {'roots': 'tabs'}),
    (S_MARKER, scen_marker, 76, False, {'roots': 'tabs'}),
    (S_BREAKER, scen_breaker, 77, False, {'roots': 'tabs'}),
    (S_CLASSIC, scen_classic, 78, False, {'roots': 'classic'}),
]
