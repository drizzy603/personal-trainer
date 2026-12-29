"""The native programme's drills (build 69): what the owner is left with when something ends, turns off, is pressed twice,
comes by a link or takes longer than it should while a page of it stands on Settings, the Log or Progress. All on the tab
root but the last, on the bundled page, offline, on the twelve weeks of programme-routes.py (PLAN_JS: week 3, today a Push
day, an Arms day with nothing on it, last week's Push as it was done). What the page's store holds comes back as that tool
reads it (STORED_JS), and as the bytes of the programme and the logs (BYTES_JS).

The words of the checks. The PROGRAMME on a tab: that tab selected and native, a page of the programme on top of its stack,
read, the web view hidden under it, the bar up, the programme's crash mark on disk and the tab's own gone; a WORKOUT the
same with a filed one. A SHEET: one of the two with the exercise, the list or a set standing on its sheet. The TAB: its own
screen with no page of the programme on it (e_progress.py's SCREEN). The page's ROUTINES: its own sheet over Settings as a
visit, what stands there when the native one is off.

  pgm-wckill    the page's process killed with a page of it open: a day of another week, an exercise with a number typed, the
                list to add from, a set of a workout on Progress. The glass stays, frame by frame, until the next document has
                taken it over: the same week, day and number, and Save then saves it
  pgm-instant   killed in the very moment of a press of Save, of an exercise taken off and of one moved (0, 60 and 250 ms
                after it): the store holds the change whole or not at all, and the glass says what the store holds
  pgm-policy    screens.programme "off" in the policy file with a page of it on Settings, with an exercise open on its sheet
                and with one on the Log: the TAB at once, its sheet gone with it, the other pieces untouched; Routines is then
                the page's own; "on" again: the next document has the native one again
  pgm-switch    this iPhone's switch (About > Native programme): off, the TAB at once; on, the next press on Routines brings
                the PROGRAMME, in this document
  pgm-twice     double taps: an exercise (one sheet), Save (one change, one message), an exercise chosen from the list (one
                added), one taken off (the next one stays), the day's last workout (one page), what an empty day starts with
  pgm-tabs      a page of it on Settings and another on the Log at once: each keeps its week, what is changed on one is there
                on the other, one crash mark at most, the one of the page in front
  pgm-marker    a crash marker of the programme left behind: the next launch has every other piece, Routines is the page's own,
                About says why; Try the native programme again brings it back at the launch after
  pgm-breaker   three programme.* questions with no answer: the native programme alone goes off, the TAB stands there
  pgm-busy      a page that answers nothing for 3 s and for 9 s: the press is held, a second one does nothing, the change is
                made once; past the shell's own wait it says so, and what was typed still stands to be saved again
  pgm-links     trovo://start over a page of it (the workout on the Log), and back on Settings the page still there; the
                same with trovo://share and the Coach
  pgm-classic   the classic root: no native programme. The probe's steps are errors that do nothing, About says the bar is off

SELF_TEST(case) (native-shell.py --self-test runs it): a made-up state that is right for each word above, then one fault at
a time.
"""
import importlib.util
import os
import sys

import native_shell as shell
from native_shell import intent, js, mark, state, step, wait


def _module(name, base):
    m = sys.modules.get(name)
    if m is None:   # loaded by itself
        spec = importlib.util.spec_from_file_location(name, os.path.join(os.path.dirname(os.path.abspath(__file__)), base))
        m = importlib.util.module_from_spec(spec)
        sys.modules[name] = m
        spec.loader.exec_module(m)
    return m


prg = _module('shellscen_e_progress', 'e_progress.py')
lg = _module('shellscen_f_log', 'f_log.py')
routes = _module('programme_routes', os.path.join('..', 'programme-routes.py'))

S_KILL, S_INSTANT, S_POLICY, S_SWITCH, S_TWICE, S_TABS = 'pgm-wckill', 'pgm-instant', 'pgm-policy', 'pgm-switch', 'pgm-twice', 'pgm-tabs'
S_MARKER, S_BREAKER, S_BUSY, S_LINKS, S_CLASSIC = 'pgm-marker', 'pgm-breaker', 'pgm-busy', 'pgm-links', 'pgm-classic'
PIECE = 'programme'
ON_SETTINGS = ['-devNav', 'settings']
NOW, LATER, LOGGED = routes.NOW, routes.LATER, routes.LOGGED
SWITCH_JS = "_fpTabSwitch('programme', args.on); return { key: localStorage.getItem('kt_native_programme_off') };"
RETRY_JS = "var b = document.getElementById('fp-pg-retry'); if (!b) return { clicked: false }; b.click(); return { clicked: true };"
ROUTINES_JS = "return { open: !!document.getElementById('routinesOverlay'), native: _pgOn() };"
KILL = step('killWebContent')
WATCH = step('watchTabs', ms=20000)


# ── what a state shows ───────────────────────────────────────────────────────────────────────────────────────────────

FIELDS = ('kind', 'read', 'week', 'rows', 'days', 'top', 'sheet', 'lift', 'can', 'pages', 'outcomes')


def face(e, tab='settings'):
    """What the owner sees of a tab at a state, and the page of the programme on it."""
    own = (e or {}).get('programme') or {}
    return dict(prg.face(e, tab), mark=any(l.startswith('presenting programme@') for l in shell.screen_markers(e)), **{k: own.get(k) for k in FIELDS})


def is_page(f, kind='plan', tab='settings', top=None, **want):
    """The PROGRAMME (or a WORKOUT, by `kind`) on that tab, with that on its sheet or none; `want`: more of its fields."""
    return prg.on_tab(f, tab) and f['mode'] == 'native' and f['visit'] is False and f['screen'] is True and f['web'] is False and f['bar'] is True and f['sheets'] == 0 \
        and f['mark'] is True and f['marker'] is False and f['kind'] == kind and f['read'] is True and f['top'] == top and f['sheet'] == ('up' if top else None) \
        and all(f[k] == v for k, v in want.items())


def is_tab(f, tab='settings', path=()):
    """That tab's own screen, with no page of the programme on it."""
    return prg.is_screen(f, path, tab=tab) and f['kind'] is None and f['mark'] is False


def is_routines(f):
    """The page's own Routines over Settings."""
    return prg.is_visit(f, 'settings') and f['kind'] is None and f['mark'] is False


# ── steps ────────────────────────────────────────────────────────────────────────────────────────────────────────────

press, tap, type_ = routes.press, routes.tap, routes.step


def there(top=None, ms=12000, **k):
    return routes.stands(top, ms=ms, **k)


def seed():
    return [js('seed', routes.PLAN_JS), wait(900), step('settings.wait', path=[], ms=8000)]


def seeded(c, s, ev):
    r = prg.result(ev, 'seed')
    return c.rep.check(s, 'the drill\'s own twelve weeks are in place (week 3, today a Push day)', r.get('push') == [175, 30, 50, 100], r)


OPEN = [step('settings.press', id='programme.routines'), there()]
BACK = [step('settings.back'), wait(700)]


def on_log():
    """The Log's own way to the whole programme. The Log is told what it shows once it is the tab: a press in that very moment
    met the rows from before the drill's programme, and not one of its own."""
    return [step('tapTab', tab='log'), wait(900), step('log.wait', path=[], ms=12000), step('log.press', id='thisweek'), step('log.wait', path=['thisweek'], ms=8000), step('log.press', id='pg:plan'), there()]


def on_progress():
    """Edit on the card of the day last week's workout was done on."""
    return [step('tapTab', tab='progress'), wait(900), step('progress.wait', path=[], ms=12000), *routes.LAST_MONTH, step('progress.press', id='day:#last'), step('progress.wait', path=['day'], ms=8000),
            step('progress.press', id='pg:#1'), there(kind='log')]


def look(label):
    """Steps: a state, and what the page's store holds then."""
    return [state(label), js('store ' + label, routes.STORED_JS), js('bytes ' + label, routes.BYTES_JS)]


def held(ev, label):
    return prg.result(ev, 'store ' + label)


def bytes_of(ev, label):
    return (ev.first('js', label='bytes ' + label) or {}).get('result')


def faults(ev):
    """The programme's steps that a finger could not have made, or that ran out."""
    return [{k: x.get(k) for k in ('ev', 'what', 'error') if k in x} for x in ev if str(x.get('ev')).startswith('programme.') and x.get('ok') is not True]


def took(x):
    """A press the page took: its button was there, and it was not one too soon."""
    return x.get('ok') is True and x.get('counted') is True


def counted(ev, what):
    return [x.get('counted') for x in ev.all('programme.press') if x.get('what') == what]


def frames(ev, kill, until):
    """The root's frames from the watch before the `kill`th kill to the state `until`: [(tab, the page shows, on its plain
    ground, the bar)], each once in a row; None when nobody looked."""
    rows = [(e.get('tab'), e.get('page') is True, e.get('ground') is True, e.get('bar') is True) for e in prg.around(ev, kill, until)]
    return [r for i, r in enumerate(rows) if not i or rows[i - 1] != r] or None


def about_pg(ev, label):
    ab = shell.about_of(ev, label)
    return {'sub': ab.get('pgSub'), 'retry': ab.get('pgRetry'), 'sheet': (ab.get('pgSheet') or '')[:300], 'status': shell.ab_screen(ab, PIECE)}


def quiet(c, s, ev, but=()):
    """No question to the page failed and nothing is counted against a screen."""
    failed = [x for x in prg.failures(ev) if x[1] not in but]
    last = ev.all('state')[-1] if ev.all('state') else None
    book = {k: v for k, v in ((shell.shellst(last).get('book') or {}).get('screens') or {}).items() if any(v.get(n) for n in ('failures', 'modelFailures', 'recent', 'recentModels', 'trip'))}
    return c.rep.check(s, 'no question to the page failed, and nothing is counted against a screen', not failed and not book, {'failed': failed, 'book': book})


def swapped(l, i, to):
    """A list of exercises with the one at `i` put to `to`."""
    l = list(l)
    l[i] = to
    return l


# ── the page's process killed ────────────────────────────────────────────────────────────────────────────────────────

def scen_kill(c):
    s = S_KILL
    ev = shell.shell_probe(c.sim, 'pgm-wckill', [
        [wait(1500), *seed(), *OPEN, press('week', n=5), press('day', i=1), there(), *look('plan'), mark('plan'), WATCH, KILL],
        [wait(2500), there(), *look('after'), mark('after-kill'), press('week', n=3), press('day', i=0), press('lift', i=0), there('lift'), type_('load'), type_('load'), there('lift'), *look('lift'), WATCH, KILL],
        [wait(2500), there('lift'), *look('after 2'), mark('after-kill-2'), press('save'), there(), wait(300), *look('saved'), tap('add'), there('list'), *look('list'), WATCH, KILL],
        [wait(2500), there('list'), *look('after 3'), mark('after-kill-3'), press('pick', i=0), there(), wait(300), *look('added'), *BACK, *on_progress(), press('set', lift=0, set=2), there('set', kind='log'), type_('count'),
         wait(600), *look('set'), WATCH, KILL],
        [wait(2500), there('set', kind='log'), *look('after 4'), mark('after-kill-4'), press('save'), there(kind='log'), wait(300), *look('set saved'), step('progress.back'), wait(900), *look('back'), mark('back')]],
        args=ON_SETTINGS, timeout=300)
    seeded(c, s, ev)
    f = {n: face(ev.state(n), t) for t, names in (('settings', ('plan', 'after', 'lift', 'after 2', 'saved', 'list', 'after 3', 'added')), ('progress', ('set', 'after 4', 'set saved', 'back'))) for n in names}
    boots = [shell.fp(ev.state(n)).get('boot') for n in ('plan', 'after', 'after 2', 'after 3', 'after 4')]
    c.rep.check(s, 'each kill started a new document (five boots)', all(boots) and len(set(boots)) == 5, boots)
    c.rep.check(s, 'killed on another day of week 5: the page stays there, and the next document goes on with it', is_page(f['plan'], week=5, rows=4) and is_page(f['after'], week=5, rows=4), {n: f[n] for n in ('plan', 'after')})
    c.rep.check(s, 'killed with a number typed on an exercise: the sheet and the number stay, and Save then saves it, in this week and on',
                is_page(f['lift'], top='lift', lift='typed', can=True) and is_page(f['after 2'], top='lift', lift='typed', can=True) and is_page(f['saved'], rows=4)
                and held(ev, 'after 2').get('now') == NOW and held(ev, 'saved').get('now') == swapped(NOW, 0, 'Bench Press 4x6 185') and held(ev, 'saved').get('later') == swapped(LATER, 0, 'Bench Press 4x6 190'),
                {n: f[n] for n in ('lift', 'after 2', 'saved')} | {'store': held(ev, 'saved')})
    c.rep.check(s, 'killed with the list open: it stays, and what is chosen from it is on the day, once', is_page(f['list'], top='list') and is_page(f['after 3'], top='list') and is_page(f['added'], rows=5)
                and len(held(ev, 'added').get('now') or []) == 5, {n: f[n] for n in ('list', 'after 3', 'added')} | {'store': held(ev, 'added')})
    c.rep.check(s, 'killed on Progress with a set of a workout being put right: its number stays and is saved', is_page(f['set'], 'log', 'progress', 'set', can=True) and is_page(f['after 4'], 'log', 'progress', 'set', can=True)
                and is_page(f['set saved'], 'log', 'progress') and held(ev, 'set saved').get('log') == swapped(LOGGED, 0, 'Bench Press 170/170/170 6/6/6'), {n: f[n] for n in ('set', 'after 4', 'set saved')} | {'store': held(ev, 'set saved')})
    c.rep.check(s, 'Back leaves Progress as it was', is_tab(f['back'], 'progress'), f['back'])
    spans = {n: frames(ev, i, n) for i, n in enumerate(('after', 'after 2', 'after 3', 'after 4'))}
    bad = {n: rows for n, rows in spans.items() if not rows or any(page or ground for _, page, ground, _ in rows)}
    c.rep.check(s, 'at every frame from each kill until the next document has taken over: the native page, never the web view', not bad, bad or spans)
    c.rep.check(s, 'every press found its button and every wait its end', not faults(ev), faults(ev))
    quiet(c, s, ev)


def scen_instant(c):
    s = S_INSTANT
    acts = (('save', [press('lift', i=0), there('lift'), type_('load'), there('lift')], press('save'), lambda b: swapped(b, 0, 'Bench Press 4x6 180')),
            ('take', [press('lift', i=2), there('lift')], tap('menu.off'), lambda b: b[:2] + b[3:]),
            ('move', [there()], press('place', **{'from': 1, 'to': 0}), lambda b: [b[1], b[2], b[0], b[3]]))
    after = (0, 60, 250)
    phases, names = [[wait(1500), *seed(), *OPEN]], []
    for name, way, act, _ in acts:
        for ms in after:
            label = '%s %d' % (name, ms)
            names.append((label, name, ms))
            phases[-1] += [*way, act, *([wait(ms)] if ms else []), KILL]
            # whatever stands there is put away, then the programme is what it was at the start
            phases.append([wait(2500), step('programme.wait', ms=6000), step('programme.press', what='close'), there(), *look(label), js('anew', routes.PLAN_JS), wait(1200), there()])
    ev = shell.shell_probe(c.sim, 'pgm-instant', phases, args=ON_SETTINGS, timeout=300)
    seeded(c, s, ev)
    want = {name: fn(NOW) for name, _, _, fn in acts}
    for label, name, ms in names:
        f, now = face(ev.state(label)), held(ev, label).get('now')
        c.rep.check(s, 'killed %d ms after %s: the change is there whole or not at all, and the day on the glass has as many exercises as the store' % (ms, {'save': 'Save', 'take': 'an exercise was taken off', 'move': 'one was moved'}[name]),
                    now in (NOW, want[name]) and is_page(f, rows=len(now)), {'face': f, 'store': now})
        c.rep.fact(s, '%s, %d ms: the change %s' % (name, ms, 'is there' if now == want[name] else 'is not there'))
    quiet(c, s, ev)


# ── the policy file, and this iPhone's switch ────────────────────────────────────────────────────────────────────────

def scen_policy(c):
    s = S_POLICY
    base, args = prg.policy_file(c)
    off = prg.hook(shell.policy_json(c, programme='off'))
    routines = [step('settings.press', id='programme.routines'), wait(2000), state('routines'), js('own routines', ROUTINES_JS), mark('routines'), js('close', prg.CLOSE_JS), wait(900)]
    ev = shell.shell_probe(c.sim, 'pgm-policy', [
        [wait(1500), *seed(), *OPEN, press('week', n=5), there(), state('plan'), off, wait(2200), state('off'), mark('policy-off'), *routines, *shell.about('pg', 'about'), mark('about'), js('close', prg.CLOSE_JS), wait(900),
         prg.hook(base), wait(1500), state('on again'), step('reload')],
        [wait(2000), step('settings.wait', path=[], ms=8000), *OPEN, state('next document'), press('lift', i=0), there('lift'), type_('load'), there('lift'), *look('lift'), off, wait(2200), *look('off sheet'), mark('policy-off-sheet'),
         step('tapTab', tab='progress'), step('progress.wait', path=[], ms=8000), step('tapTab', tab='settings'), wait(900), state('off sheet 2'), prg.hook(base), wait(900), step('reload')],
        [wait(2000), *on_log(), state('on log'), off, wait(2200), state('off log'), mark('policy-off-log'), prg.hook(base), wait(900)]], args=[*ON_SETTINGS, *args], timeout=300)
    seeded(c, s, ev)
    f = {n: face(ev.state(n)) for n in ('plan', 'off', 'routines', 'on again', 'next document', 'lift', 'off sheet', 'off sheet 2')} | {n: face(ev.state(n), 'log') for n in ('on log', 'off log')}
    gone = shell.fp(ev.state('off')).get('off') or {}
    c.rep.check(s, 'screens.programme "off" with week 5 open on Settings: Settings\' own list at once, and only the programme withdrawn', is_page(f['plan'], week=5) and is_tab(f['off']) and gone == {PIECE: 'withdrawn'},
                {'plan': f['plan'], 'off': f['off'], 'why': gone})
    c.rep.check(s, 'Routines is then the page\'s own, as a visit over the list', is_routines(f['routines']) and prg.result(ev, 'own routines') == {'open': True, 'native': False}, {'face': f['routines'], 'own': prg.result(ev, 'own routines')})
    a = about_pg(ev, 'about')
    c.rep.check(s, 'About > Native programme says "%s", with nothing to reset; the other pieces stay' % shell.POLICY_LINE, a['sub'] == shell.POLICY_LINE and a['retry'] is False and a['status'].get('off') == 'policy'
                and prg.others_native(ev.state('off')), a)
    c.rep.check(s, '"on" again changes nothing in this document; the next one has it again', is_tab(f['on again']) and is_page(f['next document'], rows=4) and prg.offered(ev.state('next document')) == [c.pieces] * 3,
                {n: f[n] for n in ('on again', 'next document')} | {'pieces': prg.offered(ev.state('next document'))})
    c.rep.check(s, '"off" with an exercise open and a number typed: sheet and page go, nothing is saved, and a finger on the bar lands again (Progress, then Settings)',
                is_page(f['lift'], top='lift', lift='typed') and is_tab(f['off sheet']) and bytes_of(ev, 'lift') == bytes_of(ev, 'off sheet') is not None and is_tab(f['off sheet 2']), {n: f[n] for n in ('lift', 'off sheet', 'off sheet 2')})
    c.rep.check(s, '"off" with it open on the Log: the Log\'s page under it is in front', is_page(f['on log'], tab='log') and is_tab(f['off log'], 'log', ['thisweek']), {n: f[n] for n in ('on log', 'off log')})
    c.rep.check(s, 'every press found its button and every wait its end', not faults(ev), faults(ev))
    quiet(c, s, ev)


def scen_switch(c):
    s = S_SWITCH
    ev = shell.shell_probe(c.sim, 'pgm-switch', [[
        wait(1500), *seed(), *on_log(), press('week', n=4), there(), state('here'), js('off', SWITCH_JS, on=False), wait(1800), state('off'), mark('off'), step('log.press', id='programme'), wait(1800), state('web'), mark('web'),
        js('close', prg.CLOSE_JS), wait(900), *shell.about('pg', 'about'), js('close', prg.CLOSE_JS), wait(900), js('on', SWITCH_JS, on=True), wait(1500), step('settings.wait', path=[], ms=8000), *OPEN, state('on'), mark('on')]],
        args=ON_SETTINGS, timeout=170)
    seeded(c, s, ev)
    f = {n: face(ev.state(n), 'log') for n in ('here', 'off', 'web')} | {'on': face(ev.state('on'))}
    c.rep.check(s, 'switched off on this iPhone with it open on the Log: the Log\'s own page at once, the key written, the other pieces untouched', is_page(f['here'], tab='log', week=4) and is_tab(f['off'], 'log', ['thisweek'])
                and prg.result(ev, 'off').get('key') == '1' and prg.others_native(ev.state('off')), {'here': f['here'], 'off': f['off']})
    c.rep.check(s, 'the whole programme is then the page\'s own, as a visit over the Log', prg.is_visit(f['web'], 'log') and f['web']['kind'] is None, f['web'])
    a = about_pg(ev, 'about')
    c.rep.check(s, 'About > Native programme says it is off on this iPhone, with nothing to try again', 'this iPhone' in str(a['sub']) and a['retry'] is False, a)
    c.rep.check(s, 'switched on again: Routines brings the native one in this document, the key gone', is_page(f['on'], rows=4) and prg.result(ev, 'on').get('key') is None, f['on'])
    c.rep.check(s, 'every press found its button and every wait its end', not faults(ev), faults(ev))
    quiet(c, s, ev)


# ── pressed twice, and two tabs ──────────────────────────────────────────────────────────────────────────────────────

def scen_twice(c):
    s = S_TWICE
    load = shell.load1()
    twice = lambda x, ms=250: [x, wait(ms), x]      # noqa: E731
    ev = shell.shell_probe(c.sim, 'pgm-twice', [[
        wait(1500), *seed(), *OPEN, *look('start'),
        press('lift', i=0), press('lift', i=1), there('lift'), state('one sheet'), type_('load'), there('lift'), *twice(press('save')), wait(900), there(), *look('saved'), step('undo'), wait(900), there(), *look('undone'),
        tap('add'), there('list'), wait(500), *twice(press('pick', i=0)), wait(900), there(), *look('added'), step('undo'), wait(900), there(),
        press('lift', i=2), there('lift'), wait(500), tap('menu.off'), wait(250), press('lift', i=2), wait(1200), *look('taken'), press('close'), there(), step('undo'), wait(900), there(), *look('undone 2'),
        press('day', i=2), wait(500), press('build'), wait(400), tap('add'), wait(900), there(), *look('built'), step('undo'), wait(900), there(), press('day', i=0), wait(500), *twice(tap('last')), wait(1500), there(kind='log'), *look('one page'),
        step('settings.back'), wait(900), there(), *look('end'), mark('end')]], args=ON_SETTINGS, timeout=200)
    seeded(c, s, ev)
    f = {n: face(ev.state(n)) for n in ('one sheet', 'saved', 'undone', 'added', 'taken', 'built', 'one page', 'end')}
    h = {n: held(ev, n) for n in ('start', 'saved', 'added', 'taken', 'built', 'end')}
    b = {n: bytes_of(ev, n) for n in ('start', 'undone', 'undone 2', 'end')}
    c.rep.check(s, 'an exercise pressed and the one beside it right after: one sheet', is_page(f['one sheet'], top='lift') and [took(x) for x in ev.all('programme.press')[:2]] == [True, False], f['one sheet'])
    c.rep.check(s, 'Save pressed twice: one change, and the second press opened nothing', is_page(f['saved'], rows=4) and h['saved'].get('now') == swapped(NOW, 0, 'Bench Press 4x6 180'), {'face': f['saved'], 'store': h['saved']})
    c.rep.check(s, 'chosen twice from the list: one exercise more', is_page(f['added'], rows=5) and len(h['added'].get('now') or []) == 5, {'face': f['added'], 'store': h['added']})
    c.rep.check(s, 'taken off, and pressed again where the next one now stands: that one is still on the day', len(h['taken'].get('now') or []) == 3 and h['taken'].get('now') == NOW[:2] + NOW[3:], h['taken'])
    c.rep.check(s, 'the button of an empty day pressed twice, its meaning another one the second time: what the day starts with, and no list opened over it', is_page(f['built']) and f['built']['top'] is None and (h['built'].get('arms') or 0) > 0, {'face': f['built'], 'store': h['built']})
    c.rep.check(s, 'the day\'s last workout pressed twice: one page of it, and one Back brings the programme again', is_page(f['one page'], 'log') and f['one page']['pages'] == 2 and is_page(f['end'], pages=1), {n: f[n] for n in ('one page', 'end')})
    c.rep.check(s, 'after each Undo the programme and the logs are the start\'s, to the byte', bool(b['start']) and b['undone'] == b['start'] and b['undone 2'] == b['start'] and b['end'] == b['start'], b)
    c.rep.fact(s, '1-minute load %.0f at its start, %.0f at its end; presses that could not be made: %s' % (load, shell.load1(), faults(ev)))
    quiet(c, s, ev)


def scen_tabs(c):
    s = S_TABS
    ev = shell.shell_probe(c.sim, 'pgm-tabs', [[
        wait(1500), *seed(), *OPEN, press('week', n=5), there(), state('settings'), *on_log(), press('week', n=3), there(), press('lift', i=0), there('lift'), type_('load'), there('lift'), press('save'), there(), wait(300),
        *look('log'), step('tapTab', tab='settings'), wait(900), there(), *look('settings again'), press('lift', i=0), there('lift'), state('there too'), mark('there-too'), step('tapTab', tab='log'), press('close'), there(), step('tapTab', tab='log'), wait(900), there(), state('log again'),
        step('tapTab', tab='progress'), step('progress.wait', path=[], ms=8000), state('progress'), step('tapTab', tab='settings'), wait(900), there(), state('settings last')]], args=ON_SETTINGS, timeout=170)
    seeded(c, s, ev)
    f = {n: face(ev.state(n)) for n in ('settings', 'settings again', 'there too', 'settings last')} | {n: face(ev.state(n), 'log') for n in ('log', 'log again')} | {'progress': face(ev.state('progress'), 'progress')}
    c.rep.check(s, 'a page on Settings (week 5) and one on the Log (week 3) at once: each keeps its week', is_page(f['settings'], week=5) and is_page(f['log'], tab='log', week=3) and is_page(f['settings again'], week=5)
                and is_page(f['log again'], tab='log', week=3) and is_page(f['settings last'], week=5), {n: f[n]['week'] for n in f})
    c.rep.check(s, 'what was changed on the Log is in the programme from this week on', held(ev, 'log').get('now') == swapped(NOW, 0, 'Bench Press 4x6 180') and held(ev, 'log').get('later') == swapped(LATER, 0, 'Bench Press 4x6 185'),
                held(ev, 'log'))
    shut = [(x.get('tab'), x.get('error')) for x in ev.all('tapTab') if x.get('activated') is not True]
    c.rep.check(s, 'with an exercise open on Settings the bar under it takes no tap; once it is closed it does', is_page(f['there too'], top='lift') and [x[0] for x in shut] == ['log'] and f['log again']['sheet'] is None and f['log again']['tab'] == 'log',
                {'taps that did nothing': shut} | {n: f[n] for n in ('there too', 'log again')})
    c.rep.check(s, 'on Progress there is no page of it, and only Progress\' own crash mark', is_tab(f['progress'], 'progress'), f['progress'])
    c.rep.check(s, 'every press found its button and every wait its end', not faults(ev), faults(ev))
    quiet(c, s, ev)


# ── off after a crash, or after three questions with no answer ───────────────────────────────────────────────────────

def off_launch(c, s, ev, label, line, off):
    e = ev.state(label)
    rest = c.left(PIECE)
    c.rep.check(s, 'only the native programme is off: %s offered and negotiated, the tabs native' % ', '.join(rest), is_tab(face(e)) and prg.offered(e) == [rest] * 3 and prg.others_native(e), {'face': face(e), 'pieces': prg.offered(e)})
    a = about_pg(ev, 'about')
    c.rep.check(s, 'About > Native programme says "%s" and offers to try it again' % line, a['sub'] == line and a['retry'] is True and a['status'].get('off') == off, a)


def try_again(c, s, name, line, verdicts=False):
    ev = shell.shell_probe(c.sim, name + '-retry', [[wait(1500), *shell.about('pg', 'before'), js('retry', RETRY_JS), wait(1500), js('after', shell.ABOUT_READ_JS), js('close', prg.CLOSE_JS), wait(900), state('retried')]],
                           args=ON_SETTINGS, verdicts=verdicts)
    if verdicts:   # and Settings' own, left as the tool ends the app on it
        shell.clear_runner_markers(c, s, c.sim.path('Library', 'Application Support', 'FPShell'))
    resets = [x.get('screen') for x in shell.page_events(ev, 'reset')]
    b, a = about_pg(ev, 'before'), about_pg(ev, 'after')
    c.rep.check(s, 'Try the native programme again asks the shell to reset it alone; the row says it is back from the next launch', b['sub'] == line and prg.result(ev, 'retry').get('clicked') is True
                and resets == [PIECE] and a['sub'] == shell.BACK_LINE, {'before': b['sub'], 'after': a['sub'], 'resets': resets})
    ev = shell.shell_probe(c.sim, name + '-back', [[wait(1500), step('settings.wait', path=[], ms=8000), *OPEN, state('back'), mark('back')]], args=ON_SETTINGS, verdicts=verdicts)
    e = ev.state('back')
    c.rep.check(s, 'the next launch has the native programme again', is_page(face(e), rows=4) and prg.offered(e) == [c.pieces] * 3 and not shell.trip_of(e, PIECE) and not shell.verdicts(e, c, PIECE),
                {'face': face(e), 'pieces': prg.offered(e)})


def scen_marker(c):
    s = S_MARKER
    shell.ensure_page(c)
    ev = shell.shell_probe(c.sim, 'pgm-marker-seed', [[wait(1500), *seed(), state('seeded')]], args=ON_SETTINGS)
    seeded(c, s, ev)
    path, line = shell.plant(c, PIECE, s)
    ev = shell.shell_probe(c.sim, 'pgm-marker', [[wait(1500), step('settings.wait', path=[], ms=8000), state('marker'), step('settings.press', id='programme.routines'), wait(1800), state('routines'), js('own routines', ROUTINES_JS),
                                                  mark('routines'), js('close', prg.CLOSE_JS), wait(900), *shell.about('pg', 'about'), mark('about'), js('close', prg.CLOSE_JS), wait(900), state('left')]],
                           args=ON_SETTINGS, verdicts=True, timeout=120)
    e, launch = ev.state('marker'), ev.first('launch') or {}
    vs = shell.verdicts(e, c, PIECE)
    c.rep.check(s, 'the marker is found once, gives one verdict for this shell and page build, and is removed', launch.get('markersFound') == [line] and len(vs) == 1 and not os.path.exists(path),
                {'found': launch.get('markersFound'), 'verdicts': vs, 'file there': os.path.exists(path)})
    off_launch(c, s, ev, 'marker', shell.CRASH_LINE, 'crash')
    c.rep.check(s, 'Routines is the page\'s own', is_routines(face(ev.state('routines'))) and prg.result(ev, 'own routines') == {'open': True, 'native': False}, face(ev.state('routines')))
    shell.clear_runner_markers(c, s, os.path.dirname(path))
    try_again(c, s, 'pgm-marker', shell.CRASH_LINE, verdicts=True)


def scen_breaker(c):
    s = S_BREAKER
    calls = [intent('question %d' % i, 'programme.act', id='probe.nothing', nonce='probe %d' % i) for i in (1, 2, 3)]   # an act no page knows: refused, whenever it is heard
    ev = shell.shell_probe(c.sim, 'pgm-breaker', [[wait(1500), *seed(), *OPEN, state('native'), step('blockPage', ms=17000), wait(150), *calls, wait(4500), state('tripped'), mark('tripped')]], args=ON_SETTINGS, timeout=140)   # each waits 5 s
    seeded(c, s, ev)
    e = ev.state('tripped')
    outs = [(ev.first('intent-step', label='question %d' % i) or {}).get('outcome') for i in (1, 2, 3)]
    book = (shell.shellst(e).get('book') or {}).get('screens') or {}
    tripped, off = sorted(k for k, v in book.items() if (v or {}).get('trip')), shell.fp(e).get('off') or {}
    c.rep.check(s, 'three in a row turn off the native programme alone (failures), for this page build', outs == ['failed timeout'] * 3 and tripped == [PIECE] and (book[PIECE].get('trip') or {}).get('reason') == 'failures'
                and book[PIECE].get('pageBuild') == c.page and off == {PIECE: 'failures'}, {'outcomes': outs, 'book': book, 'off': off})
    c.rep.check(s, 'Settings\' own list stands there once the page answers again; the other tabs stay native', is_page(face(ev.state('native')), rows=4) and is_tab(face(e)) and prg.others_native(e), {'tripped': face(e)})
    ev = shell.shell_probe(c.sim, 'pgm-breaker-next', [[wait(1500), step('settings.wait', path=[], ms=8000), state('next'), *shell.about('pg', 'about'), mark('about')]], args=ON_SETTINGS)
    off_launch(c, s, ev, 'next', shell.PAUSED_LINE, 'breaker')
    try_again(c, s, 'pgm-breaker', shell.PAUSED_LINE)


# ── a page that is slow to answer, and links ─────────────────────────────────────────────────────────────────────────

def scen_busy(c):
    s = S_BUSY
    ev = shell.shell_probe(c.sim, 'pgm-busy', [[
        wait(1500), *seed(), *OPEN, press('lift', i=0), there('lift'), type_('load'), there('lift'), step('blockPage', ms=3000), wait(100), press('save'), wait(1200), press('save'), state('waiting'), mark('waiting'), wait(3000), there(),
        *look('answered'), press('lift', i=0), there('lift'), type_('load'), there('lift'), step('blockPage', ms=9000), wait(100), press('save'), wait(6500), state('given up'), mark('given-up'), wait(4500), there('lift', ms=20000), *look('heard'),
        press('save'), wait(600), *look('answered 2'), mark('answered-late'), press('close'), there(), state('closed')]], args=ON_SETTINGS, timeout=170)
    seeded(c, s, ev)
    f = {n: face(ev.state(n)) for n in ('waiting', 'answered', 'given up', 'heard', 'answered 2', 'closed')}
    b, once = counted(ev, 'save'), swapped(NOW, 0, 'Bench Press 4x6 180')
    c.rep.check(s, 'a page that is busy for 3 s: the press counts, a second one while it is out does not, and the change is made once when the page answers', b[:2] == [True, False] and is_page(f['answered'], rows=4)
                and held(ev, 'answered').get('now') == once, {'counted': b, 'answered': f['answered'], 'store': held(ev, 'answered')})
    toast = lg.overlay(ev.state('given up')).get('toast')
    # the page did what it was asked once it could: the exercise says so, there is nothing left to save, and a press then is none
    c.rep.check(s, 'busy for 9 s, longer than the shell waits: it says that the press did not go through, and the number still stands to be saved', bool(toast) and f['given up']['lift'] == 'typed' and f['given up']['can'] is True,
                {'toast': bool(toast), 'given up': f['given up']})
    c.rep.check(s, 'the page saves it once it can, the exercise says that there is nothing left to save, and one more press saves nothing', b[2:] == [True, False] and is_page(f['heard'], top='lift') and f['heard']['can'] is False
                and held(ev, 'heard').get('now') == swapped(NOW, 0, 'Bench Press 4x6 185') and held(ev, 'answered 2') == held(ev, 'heard') and is_page(f['closed'], rows=4),
                {'counted': b, 'heard': f['heard'], 'store': held(ev, 'answered 2'), 'closed': f['closed']})
    c.rep.fact(s, 'the presses of Save that counted: %s; the answers: %s' % (b, [(r.get('name'), r.get('outcome'), r.get('ms')) for r in shell.intents(ev, 'programme.act')]))


def scen_links(c):
    s = S_LINKS
    ev = shell.shell_probe(c.sim, 'pgm-links', [[
        wait(1500), *seed(), *OPEN, press('week', n=5), there(), state('here'), step('openURL', url='trovo://start'), step('waitTab', tab='log', ms=8000), step('workout.wait', size='full', ms=12000), state('start'), mark('start'),
        step('workout.press', what='smaller'), step('workout.wait', size='small', ms=8000), step('tapTab', tab='settings'), wait(900), there(), state('still there'), mark('still-there'), press('lift', i=0), there('lift'),
        step('openURL', url='trovo://share'), step('waitTab', tab='coach', ms=8000), wait(1500), state('share'), step('tapTab', tab='settings'), wait(900), there(), state('there again')]], args=ON_SETTINGS, timeout=170)
    seeded(c, s, ev)
    f = {n: face(ev.state(n)) for n in ('here', 'still there', 'there again')}
    st, sh = ev.state('start'), ev.state('share')
    c.rep.check(s, 'trovo://start over week 5 of it: the day\'s workout on the Log', is_page(f['here'], week=5) and shell.root(st).get('selected') == 'log' and ((st or {}).get('workout') or {}).get('place') == 'full'
                and (st or {}).get('programme') is None, {'tab': shell.root(st).get('selected'), 'workout': ((st or {}).get('workout') or {}).get('place')})
    c.rep.check(s, 'back on Settings, the workout small over the bar: the page is where it was left', is_page(f['still there'], week=5), f['still there'])
    c.rep.check(s, 'trovo://share with an exercise open: the Coach is in front, no sheet left over it, and the page still on Settings', shell.root(sh).get('selected') == 'coach' and is_page(f['there again'], week=5), f['there again'])
    c.rep.check(s, 'every press found its button and every wait its end', not faults(ev), faults(ev))
    quiet(c, s, ev)


# ── the classic root ─────────────────────────────────────────────────────────────────────────────────────────────────

def scen_classic(c):
    s = S_CLASSIC
    ev = shell.shell_probe(c.sim, 'pgm-classic', [[wait(1500), state('settings'), press('week', n=3), there(ms=300), wait(600), state('after steps'), *shell.about('pg', 'about'), state('about'), mark('about')]], args=ON_SETTINGS)
    e = ev.state('settings')
    c.rep.check(s, 'there is no native programme: the flag offers no such piece', prg.offered(e) == [c.pieces] * 3 and PIECE not in c.pieces, prg.offered(e))
    errs = [x.get('error') for x in ev if str(x.get('ev')).startswith('programme.')]
    c.rep.check(s, 'its steps are errors that do nothing', len(errs) == 2 and all(str(x).startswith('no tab root') for x in errs) and not [r for r in shell.intents(ev) if str(r.get('name')).startswith('programme.')], errs)
    line = shell.TABS_OS if c.os_major and c.os_major < 26 else shell.NEEDS_BAR
    a = about_pg(ev, 'about')
    c.rep.check(s, 'About > Native programme says "%s", with nothing to press for it' % line, a['sub'] == line and a['retry'] is False and bool(a['sheet']), a)


# ── the judging, with no simulator ───────────────────────────────────────────────────────────────────────────────────

def SELF_TEST(case):
    base = {'root': 'tabs', 'fell': None, 'tab': 'settings', 'mode': 'native', 'visit': False, 'screen': True, 'path': ['pg'], 'card': None, 'drawn': 0, 'web': False, 'clear': True, 'bar': True, 'pageTab': 'settings', 'sheets': 0,
            'marker': False, 'mark': True, 'kind': 'plan', 'read': True, 'week': 5, 'rows': 4, 'days': [4, 4, 0], 'top': None, 'sheet': None, 'lift': None, 'can': None, 'pages': 1, 'outcomes': {}}
    sheet = dict(base, top='lift', sheet='up', lift='typed', can=True)
    log = dict(base, tab='progress', pageTab='progress', kind='log', rows=2)
    under = dict(base, path=[], drawn=40, marker=True, mark=False, kind=None, read=None, week=None, rows=None, pages=None)
    web = dict(under, visit=True, web=True, bar=False, sheets=1, marker=False)
    wrong = {'root': 'classic', 'fell': 'switch', 'tab': 'coach', 'pageTab': 'coach', 'mode': 'web', 'path': ['pg', 'pg'], 'drawn': 0, 'sheets': 1, 'kind': 'log', 'week': 3, 'top': 'list', 'sheet': 'moving'}

    def other(good, k):
        if k == 'kind':
            return 'plan' if good['kind'] != 'plan' else 'log'
        if k == 'sheets':
            return 0 if good['sheets'] else 1
        return wrong[k] if k in wrong else not good[k]
    for word, fn, good, flips in (
            ('the PROGRAMME', lambda f: is_page(f, week=5), base, ('root', 'fell', 'tab', 'pageTab', 'mode', 'visit', 'screen', 'web', 'bar', 'sheets', 'mark', 'marker', 'kind', 'read', 'week', 'top', 'sheet')),
            ('a SHEET', lambda f: is_page(f, top='lift', can=True), sheet, ('mode', 'visit', 'web', 'bar', 'mark', 'marker', 'kind', 'top', 'sheet', 'can')),
            ('a WORKOUT', lambda f: is_page(f, 'log', 'progress'), log, ('tab', 'pageTab', 'mode', 'web', 'mark', 'marker', 'kind', 'read')),
            ('the TAB', is_tab, under, ('root', 'fell', 'tab', 'pageTab', 'mode', 'visit', 'screen', 'path', 'drawn', 'web', 'bar', 'sheets', 'marker', 'mark', 'kind')),
            ('the page\'s ROUTINES', is_routines, web, ('root', 'fell', 'tab', 'pageTab', 'mode', 'visit', 'web', 'clear', 'bar', 'sheets', 'marker', 'mark', 'kind'))):
        case('pgm-*: a state that is right reads as %s' % word, fn(good) is True, good)
        let = [k for k in flips if fn(dict(good, **{k: other(good, k)}))]
        case('pgm-*: %s with any one of %d fields wrong does not' % (word, len(flips)), not let, let)
    words = (is_page, lambda f: is_page(f, top='lift'), lambda f: is_page(f, 'log', 'progress'), is_tab, is_routines)
    case('pgm-*: no state reads as two of them', all(sum(bool(fn(f)) for fn in words) == 1 for f in (base, sheet, log, under, web)), [[bool(fn(f)) for fn in words] for f in (base, sheet, log, under, web)])
    case('pgm-*: a state that never came reads as none of them', not any(fn(face(None)) for fn in words), face(None))
    ok = {'tab': 'settings', 'page': False, 'ground': False, 'bar': True}

    def launch(rows):
        return shell.ns.Events([{'ev': 'watchTabs', 't': 100}, *[dict(r, ev='tabs', t=110 + i) for i, r in enumerate(rows)], {'ev': 'state', 'label': 'after', 't': 900}])
    case('pgm-wckill: the frames after a kill come back one for each change, and none is no pass', frames(launch([ok, ok, dict(ok, page=True, ground=True), ok]), 0, 'after')
         == [('settings', False, False, True), ('settings', True, True, True), ('settings', False, False, True)] and frames(launch([]), 0, 'after') is None)


SCENARIOS = [
    (S_KILL, scen_kill, 121, False, {'roots': 'tabs'}),
    (S_INSTANT, scen_instant, 122, False, {'roots': 'tabs'}),
    (S_POLICY, scen_policy, 123, False, {'roots': 'tabs'}),
    (S_SWITCH, scen_switch, 124, False, {'roots': 'tabs'}),
    (S_TWICE, scen_twice, 125, False, {'roots': 'tabs'}),
    (S_TABS, scen_tabs, 126, False, {'roots': 'tabs'}),
    (S_MARKER, scen_marker, 127, False, {'roots': 'tabs'}),
    (S_BREAKER, scen_breaker, 128, False, {'roots': 'tabs'}),
    (S_BUSY, scen_busy, 129, False, {'roots': 'tabs'}),
    (S_LINKS, scen_links, 130, False, {'roots': 'tabs'}),
    (S_CLASSIC, scen_classic, 131, False, {'roots': 'classic'}),
]
