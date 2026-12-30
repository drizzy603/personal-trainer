# Supero regression tests

Playwright suites that boot `index.html` in headless Chromium against the demo
seed (`seed-dump.json`, generated from `screenshots/seed-demo.js`) and drive the
app through its JS globals. `lib/harness.js` serves the repo over local HTTP,
seeds localStorage before boot, and can mock the Capacitor bridge (`native:
true`) so watch/widget code paths run as they do inside the iOS shell. All
network traffic is blocked except the local server.

Run everything:

```sh
./tests/run.sh
```

First run installs Playwright into `tests/node_modules` (gitignored). Suites:

- `01-boot` — boot smoke, all four tabs render, no page errors, voice logging stays removed
- `02-runner` — engage a Push session, log a set, finish, entry lands in `kt_sessions`
- `03-watch-sync` — wrist sessions drain into the log; double-log guard in both directions
- `04-progress` — Progress tab charts, week dots, and history render
- `05-sheets` — all six overlay sheets mount on the shared R2 shell (surface, scrim, ✕, grabber)
- `06-today-slots` — Today slot system: one banner, chip promotion, dismissal drops chips
- `07-themes-visuals` — theme-room tokens, share-card draw path, editorial empty states

Specs that read a screen on a day of a programme (146 and up) make it with
`lib/planned.js`: `using({ now, seed: plan({ days, week, edit, seed }) }, fn)`
opens the page on a set clock in one week of December 2026 with the plan and the
logs given, and `none()` is a phone with no programme. A page error fails the
case. `FP146_PAGE=<file>` runs spec 146's cases on another page text, to see them
fail on the page before a change, and `FP146_ONLY=<regex>` runs some of them:
either way it exits 1, never a pass (each spec by its own number).

`lib/workout.js` is the open workout under test, driven by taps and typing (specs 140 and 161):
`require('../lib/workout')('161')` gives `plan`, `session`, `open` and their kin and reads `FP161_ONLY=<regex>` (some cases)
and `FP161_PAGE=<file>` (the cases on another page text, to see one fail on the code before its repair); either always exits 1.

Run these before any commit that touches app logic in `index.html` (verify.sh
covers syntax; these cover behavior).

## The store matrix

```sh
STORE=shadow ./tests/run.sh
```

runs every spec as a build 60 shell runs the page: each document starts with the
flag `window.__ktStore`, `lib/ktstore-mock.js` (a JavaScript reference of FPStore's
native side, kept in sessionStorage so it survives a reload) answering the KT1
prompt channel, and the shipped facade
`ios/App/FPKit/Sources/FPStore/Resources/ktstore.js`, all before the seed and the
page. Every write goes to WebKit first and is mirrored to the mock store; each
`app.close()` checks that the store, WebKit and the page's reads hold the same
values (a difference fails the spec as `store drift`). Per-spec results must equal
the classic run's. CI runs it as its own mode (beside classic, the two inert modes and
shadow + inert61; classic and shadow in four shards each, the inert modes in two:
`.github/workflows/tests.yml`); `publish.sh`
adds the shadow run when the facade, the mock or the harness changed, and the two
inert runs when the page's bridge to the shell or the harness changed.

A spec that reads the whole storage does it by index (`localStorage.length`, `localStorage.key(i)`), as
the page does: here `localStorage` is the facade, whose own keys are its methods, so
`Object.keys(localStorage)` finds no saved key. Run a new spec in this mode before pushing it.

`boot({store: 'shadow'})` turns it on for one boot whatever STORE says
(`store: 'classic'` turns it off). Specs 119 and 120 drive the mock through
`window.__ktMock`: `device({shell:false})` is a store-less build from the next
document on, `device({seed:false})` stops the harness re-seeding WebKit at each
load (a real relaunch does not), `next({wipe | restore | plant | unreadable})`
changes WebKit behind the facade at the next document start, `fail({...})` makes
the store answer full, busy, err or nothing, and `status()`, `values()`,
`conflicts()`, `stagePutBack()` read and act as Settings › About › Storage will
(`status(true)` with the losses still open, as the shell's Storage reads it).
Spec 120 also runs the page's own Storage sheet over the mock (a TrovoStore
plugin in front of `__ktMock`): a finish WebKit lost goes back in one Put back.

Spec 121 covers the page's side of Storage with a mocked TrovoStore plugin: the
row only with the shell's flag (`window.__FP_SHELL`) and the plugin, the sheet's
counts and actions (Put back after a preview, one Put back for everything a start
lost, Remove for a value kept as none, the Native copy switch, Export a copy, the
TestFlight-only test quit), `bootDone` and the OTA confirm at the end of boot
(also when the first render is the coach route), and the tools'
`dev.nav`/`dev.theme` in the flag.

## The shell contracts

```sh
./tests/run.sh; STORE=shadow ./tests/run.sh; FP_SHELL_INERT=1 ./tests/run.sh
STORE=shadow FP_SHELL_INERT=1 ./tests/run.sh; FP_SHELL_INERT=60 ./tests/run.sh   # the five modes
SHARD=1/2 ./tests/run.sh; SHARD=2/2 ./tests/run.sh                              # any mode in two halves
./tests/run.sh --list                                                           # what a run would run
```

Shell contracts (plan tasks C3 and P1): `boot({shell})` runs a boot under one contract an installable
shell speaks. Build 60's, byte for byte (a build 60 phone keeps getting OTA pages): `'none'` (no flag,
every shell up to 59 and the PWA; the default), `'inert'` (60's `window.__FP_SHELL` with no native
screen on: its binary has the chat, which the mock's policy keeps off, as the published file did until
3836ede (2026-10-13), so Settings › About shows the row saying so) and `'coach'` (60's native Coach
chat). Build 61's, each `JSON.parse` of contract 2.1's canonical string (the strings FPCore's
ContractTests hold): `'inert61'` (classic root, nothing native), `'coach61'` (classic root, 60's
overlay chat), `'tabs'` (tab root, everything on) and `'tabsWeb'` (tab root, the native Coach tab
off). Build 63's (typing replies, DESIGN section 2), each `JSON.parse` of `CANONICAL_63` (exported; keys
sorted as FPCore serializes a flag): `'coach63'` (61's `coach61` with `features: ['stream']` and shell `'63'`:
the classic root with the overlay chat and typing replies), `'tabs63'` (61's `tabs` likewise: the tab
root, everything on, typing replies) and `'off63'` (63's binary with typing replies off by the policy
file, a stream verdict or no transport: `coach61`'s screens under shell `'63'`, no `features`):

```
coach63 {"binary":["coach","coachHome","tabs"],"features":["stream"],"min":1,"screens":["coach"],"shell":"63","v":1}
tabs63  {"binary":["coach","coachHome","tabs"],"features":["stream"],"min":1,"screens":["coach","coachHome","tabs"],"shell":"63","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}
off63   {"binary":["coach","coachHome","tabs"],"min":1,"screens":["coach"],"shell":"63","v":1}
```

Build 65's (native Settings), each `JSON.parse` of `CANONICAL_65` (exported; ContractTests holds the same strings):
`'tabs65'` (`tabs63` with the piece `settings` on, and `settings.kinds`, the row kinds the binary draws) and
`'tabs65web'` (the same binary with `settings` off by the policy file, and so no `settings` key):

```
tabs65    {"binary":["coach","coachHome","settings","tabs"],"features":["stream"],"min":1,"screens":["coach","coachHome","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"65","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}
tabs65web {"binary":["coach","coachHome","settings","tabs"],"features":["stream"],"min":1,"screens":["coach","coachHome","tabs"],"shell":"65","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}
```

Build 66's (native Progress), `CANONICAL_66`: `'tabs66'` (`tabs65` with the piece `progress` on, and
`progress.kinds`, the block kinds the binary draws) and `'tabs66web'` (the same binary with `progress` off by the
policy file, and so no `progress` key):

```
tabs66    {"binary":["coach","coachHome","progress","settings","tabs"],"features":["stream"],"min":1,"progress":{"kinds":["bars","big","curve","empty","log","month","note","rows","stepper","tiles"]},"screens":["coach","coachHome","progress","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"66","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}
tabs66web {"binary":["coach","coachHome","progress","settings","tabs"],"features":["stream"],"min":1,"screens":["coach","coachHome","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"66","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}
```

Build 67's (native Log), `CANONICAL_67`: `'tabs67'` (`tabs66` with the piece `log` on, `log.kinds`, the block kinds,
and `log.fields`, the form fields the binary draws; Progress draws the same kinds) and `'tabs67web'` (the same binary
with `log` off by the policy file, and so no `log` key):

```
tabs67    {"binary":["coach","coachHome","log","progress","settings","tabs"],"features":["stream"],"log":{"fields":["choice","date","describe","faces","link","moves","number","stepper","text","time"],"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","log","progress","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"67","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}
tabs67web {"binary":["coach","coachHome","log","progress","settings","tabs"],"features":["stream"],"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","progress","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"67","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}
```

Build 68's (the native workout, a layer over the native Log), `CANONICAL_68`: `'tabs68'` (`tabs67` with the piece `workout`
on; it has no kinds) and `'tabs68web'` (the same binary with `workout` off by the policy file). Build 69's (the native
programme, a page that every native tab can hold: never presented), `CANONICAL_69`: `'tabs69'` and `'tabs69web'`, in the same way:

```
tabs68    {"binary":["coach","coachHome","log","progress","settings","tabs","workout"],"features":["stream"],"log":{"fields":["choice","date","describe","faces","link","moves","number","stepper","text","time"],"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","log","progress","settings","tabs","workout"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"68","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}
tabs68web {"binary":["coach","coachHome","log","progress","settings","tabs","workout"],"features":["stream"],"log":{"fields":["choice","date","describe","faces","link","moves","number","stepper","text","time"],"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","log","progress","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"68","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}
tabs69    {"binary":["coach","coachHome","log","programme","progress","settings","tabs","workout"],"features":["stream"],"log":{"fields":["choice","date","describe","faces","link","moves","number","stepper","text","time"],"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","log","programme","progress","settings","tabs","workout"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"69","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}
tabs69web {"binary":["coach","coachHome","log","programme","progress","settings","tabs","workout"],"features":["stream"],"log":{"fields":["choice","date","describe","faces","link","moves","number","stepper","text","time"],"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","log","progress","settings","tabs","workout"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"69","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}
```

A flag object works too. `SHELL_METHODS` (exported) is what each binary registers on TrovoShell:
`'60'` the 11 of today, `'61'` contract 3.1's 14 (its first 11 are 60's), `'63'` 61's 14 then
`coachFetch`, `coachCancel` and `coachLive` (62 and 64 to 69 added none; `'65'` to `'69'` are 63's list). The rule (`boot`, `is63` and `is61`): a flag
that lists `features` (empty or not) or names a shell of 63 or later gets the 63 list; else one whose
`binary` names `tabs` the 61 list; any other the 60 list. `opts.shellMethods` overrides it (a 60
TrovoShell under a 61 flag, 61's under a 63 flag). `FP_SHELL_INERT=1` stays `'inert61'` (61 and 62
phones run a 63 page by OTA before they install 63).

**The five modes.** `FP_SHELL_INERT` runs every native boot that names no shell under an inert flag:
`1` is `'inert61'` (the newest installable one), `60` is build 60's `'inert'`; `''` or `0` none;
anything else exits 2. Classic, `STORE=shadow`, `FP_SHELL_INERT=1`, both at once and
`FP_SHELL_INERT=60` must give identical per-spec results; no mode runs the suite with tabs negotiated
(specs that measure the page's own bar would change), so tabs mode is held by specs that name their
shells. `SHARD=i/n` runs the i-th of every n specs of the sorted list (round robin, for CI's jobs);
`--list` prints the run's specs, the skip and the shard applied, and exits 0.

**Self-shelled specs.** A spec whose every native boot names its shell says `// fp-spec: self-shelled`
in its first five lines: `run.sh` skips it whenever `FP_SHELL_INERT` is set (printing why: its classic
and shadow runs cover those modes), and the harness throws on any native boot of it that names no
shell. A spec that builds its own flag or TrovoShell in `opts.init` (sets `window.__FP_SHELL`, a
TrovoShell or a TrovoStore itself, as 120 and 121 do) names `shell: 'none'`, so an inert run never
paints the harness's flag and mock over its own.

**The mock.** Under 60's flags it is the C3 mock: hello negotiates as FPCore does, `status` is a
spec's `window.__fpShellStatus` or the flag's binary screens on or off by the policy file, `reset`,
and every call recorded in `window.__fpShell` (`calls`, `of(name)`, `models()`, `call(name, args)`, a
spec's direct `FPScreens.call`; `refuse[name]` rejects a method with a spec's message). Under 61's
flags it models the shell (contract 2-4, 8, 10.3, 15.3):
- **The scene** outlives the document (sessionStorage `__fpShellMock`; a new browser is a new scene):
  `root` (`tabs` iff the scene's first flag has `tabs`), `fellBack` (`{why, at}`: `page`, `refused`,
  `no-hello`, `failures`, `policy`, `switch`), `selected`, `seq`, `rev`, `bar`, the Coach tab's mode
  (`waiting` until the scene's first `coachHome` declaration or 3 s after a hello with none, `native`,
  `web`), the pushed chat, the last `coachHome` model, `switches`, `declined`, `strays`, `policy`. A
  document in a fallen-back scene starts with no `tabs` in its flag. Per document: the sheets state
  (closed at every start), the negotiated set, covered.
- **The rules** are one self-contained function, `MOCK_RULES` (exported): the dependency rule, hello's
  negotiation with the fallback at hello and its declines, the bar's height per tab, Coach mode and
  sheets, the funnel's messages, the fallback's messages (none to a document that has not said hello:
  only its rule changes). The page's mock runs the same source. Spec 122 holds both to the shared
  tables the Swift tests read, `Fixtures/shell/negotiation.json` and `bar.json` (P13): every row in
  Node, and through the page's mock every row but the cascades whose event takes `coach`, `coachHome` or
  `settings` on its own (their trip or withdrawal, three failed shell intents while they are live).
  The mock has no door for those (it keeps no breaker and withdraws nothing mid-document), so the spec
  names them on every run, pins them, and sends their `screens.off` to `index.html` itself. A decline
  the mock records before the document's hello (`dismiss tabs` first) carries no page build, since it
  learns the build at the hello (FPCore records the build it serves); the spec names that row too.
- **hello** answers `{v, screens, up?, why?, tabs?}` (build 61's reply; under `__fpShellDoc` build 62's, with `doc` too), then (next task) the resync: `shell.covered` for
  the selected tab's mode and the snapshots of what is up; never `tabs.select`. `selectTab` runs the
  funnel and answers `{tab, seq}` (`off`, `bad-tab`); `sheets` answers `{bar}` 16 ms later; `setSwitch`
  (`no-switch` but for `tabs`; off falls back `switch`); `present`/`dismiss` (`coachHome` declares the
  Coach tab, `coach` pushes, `dismiss tabs` falls back `page` with no `screens.off tabs`); `status` adds
  `root`, `fellBack`, `switches`, `policy`, `counters.strays`, `counters.leftAny` (always 0: the
  mock's web view never leaves its window) and `off` `os`/`device`/`page`/`needs`
  (each piece's own reason first, then what it needs as FPCore's `Pieces.resolve` names it);
  `status {refresh: true}` stamps the policy check. Refusals read `<code>: <words>`.
- **Settings** (build 65's flags) is web until `present {screen:'settings'}` is accepted (refused
  `not-presentable` without a live tab root, `off` when this document did not negotiate it, `no-model` before
  its model; no waiting state and no net), then native until a dismiss, the fallback or a hello that leaves it
  out; it survives a reload, is named in `up` and then asked `settings.snapshot`. `shell.covered` goes only when
  it changes: Coach to native Settings and back sends none, a sheet open over native Settings (a visit) sends
  off, its close on (`MOCK_RULES().covers`). `state().scene` has `settings` and `settingsModel`.
- **Shell to page** messages go through one FIFO queue, one at a time, never resent, each recorded in
  `__fpShell.sent` as `[name, args, answer, t0, t1]`. `__fpShell.composer` stands for the native
  composer's words: a shell-side `screens.off {screen:'coach'}` carries them as `draft`, cleared only
  by an answer with `took: true`. The mock waits for each answer as long as `intents.json` says for that
  intent (`intentTimeouts`, exported: 2 s for most, 5 s for a snapshot, 15 s for `settings.restore`), then
  records `{timeout: true}`.
- **Helpers**: `__fpShell.tap(tab)` (the owner's tap; a re-tap sends `again: true`),
  `select(tab, 'deepLink' | 'stray')`, `bar(h, safe)`, `fallBack(why, draft)`, `state()`, `ask(name, args)`
  (an intent through the mock's own queue, with its timeout; `call` goes straight to the page).
- **Knobs** (`opts.init`): `__fpShellHelloSilent`, `__fpShellHelloDelay` (ms), `__fpShellPre {selected,
  seq}`, `__fpShellHelloTabs` (the reply's `tabs` replaced; `null` drops it), `__fpShellOff` (pieces off
  before this hello), `__fpShellBar {h, safe}`, `__fpShellThrow` (methods that throw synchronously),
  `__fpShellUp`, `__fpShellStatus`, `__fpShellCross` (a tap crosses the next `selectTab`),
  `__fpShellSheetsDelay`, `__fpShellSheetsSilent`, `__fpShellRefreshDelay`, `__fpShellIOS` (the iPhone's
  iOS: below 26 `tabs` off `os`; below 18 under a build 63 binary, set in `opts.init`, also the stream as
  Swift's binary stands there: the flag's `features` without `stream`, `status().features`
  `[{name:'stream', on:false, why:'os', canReset:false}]` before any other reason, `__fpShellFeatures`
  included, `reset {screen:'stream'}` answering that same entry, and a `coachFetch` refused `off`, nothing
  fetched), `__fpShellDoc` (build 62's hello: every reply, refusals included, carries `doc`, the
  scene's count of its documents, 1 for its first; opt-in, so every spec that does not set it tests the 61
  reply the shipped binaries send: spec 132's build 62 cases and spec 122's P1 set it). A restart that lost
  WebKit's sessionStorage while the scene lived is the page's marks (`fp_tab`, `fp_chat`, `fp_seen`) removed
  with `__fpShellMock` kept, then a reload.

**Build 63's mock** (typing replies; the full rules are the comment above `shellMock` in
`tests/lib/harness.js`):
- **Every call's options** are checked against `intents.json`'s `messages[].args` for its method (each arg
  there of its type, an optional one left out or present, no other key; Capacitor sends `{}` for no
  options). A misfit is recorded in `__fpShell.badArgs` and, under a 63 flag, in the scene's
  sessionStorage `__fpShellFaults` (`{bad, cb}`), which `close()` reads: a boot under a 63 flag throws at
  close on a misfit or on a `coachFetch` callback that threw (`__fpShell.cbErrors`; Capacitor swallows
  such a throw), unless it passed `opts.shellArgs: 'allow'`. The misfit is still answered as Swift
  answers it: `coachFetch` with a final `{t:'fail', reason:'refused', code:'bad'}`, `coachCancel`
  `{ok:true, known:false}`, `coachLive` `{ok:true}`.
- **`coachFetch`** is a callback method, as Capacitor's `CAPPluginReturnCallback` builds one:
  `coachFetch(options, cb)` returns a callback id at once and answers only through `cb(data)` or
  `cb(null, err)`, each answer in a task of its own (no JavaScript timer, so a paused Playwright clock does
  not hold them; a knob's delay is a timer and is held), never again after its final answer. It records
  the call with `x-api-key` redacted (`'[redacted]'`), calls the page's current `window.fetch` with the
  url, headers and body it was given (a spec's stub answers, as the stand-in Messages API does) and
  answers as Swift does: a 200 JSON reply's non-empty text blocks so far as live answers
  `{t:'live', id, seq, texts}`, then `{t:'done', id, status, headers, body}` (headers: content-type,
  retry-after and request-id as the reply carried them; body: the reply as it came); any other status a
  done with its body as is; a fetch that throws `{t:'fail', reason:'network'}`. An attempt whose live
  text showed ends in Swift's order: a retraction (`texts: []`, the next seq), then the final in the next
  task. `coachCancel({id})` answers `{ok:true, known}` and ends that attempt with `{t:'fail',
  reason:'cancelled'}`; `coachLive({boot, rev, json})` answers `{ok:true}`. `__fpShell.refuse.coachFetch`
  (a spec's message) answers `cb(null, err)`, as the plugin's reject; `__fpShell.refuse[name]` rejects any
  other method. `__fpShell.streams` holds each attempt (`{n, id, cbid, options, keyed, fetched, planned,
  answers: [[t, answer, at]], cancelled, final}`), `__fpShell.lives()` the `coachLive` payloads parsed,
  `__fpShell.open()` the attempts still open.
- **`status()`** under a 63 binary lists `features: [{name:'stream', on, why?, canReset}]`: on iff the
  flag has `stream`, else off `policy`; `__fpShellFeatures` (a spec's list) in its place. `reset
  {screen:'stream'}` turns on only an entry off for `crashes` (a policy or unavailable off stays off).
- **Knobs** (`opts.init`): `__fpShellStream` shapes each attempt: an object for every attempt, an array
  (the attempt's place in this document, the last repeating) or a function `(n, options)` returning one.
  Its keys (n counts live answers): `chunk` (characters a live step; 0 or none: one live answer per text
  block, at its end), `delay` (ms between answers), `first` (before the first; default `delay`), `cut n`
  (then `fail incomplete`), `error {after, status (529), type, message, retryAfter}` (an error event: a
  done of that status), `hang n` (nothing more until a cancel; `true`: nothing at all), `refuse '<code>'`
  (refused at once, nothing fetched), `reject {after, message}` (`cb(null, err)`), `fail {after, reason,
  code}`, `background n` (then `fail background`; `true`: with the request out and nothing back, after
  `first`), `late n` (live answers still on their way when a cancel comes), `onCancel '<reason>'` (the
  final a cancel gets, in place of `cancelled`), `retract n` (D3: then `texts: []` and the done), `bad
  {after, answer}` (a malformed answer, then nothing), `noId` (answers without `id`), `body` (the done's
  body in place of the reply's). `__fpShellFeatures` is `status().features` in place of the flag's;
  `__fpShellIOS` below 18 is the stream off `os` (see the knobs above). `__fpShellFaults` is not a knob: it
  is the sessionStorage key where the misfits wait for `close()`.

**Boot options** for build 61: `opts.html` (another page text served as `/index.html`: a string or a
function of the page's own, such as an OTA switch or a page whose main script throws), `BASE_PAGE()`
(91708ae's `index.html` through `git show`, pinned for good: the page before the tabs half; CI checks
out with `fetch-depth: 0`), `opts.clock` (`{time}`: Playwright's clock installed before the page loads,
for the 16 s failsafe), `opts.shellMethods`, and `opts.pageErrors`: under a 61 flag `close()` throws
when the page threw, unless the boot passed `pageErrors: 'allow'` (an error only tabs mode throws could
stop a 61 phone's boot before the OTA confirm, and the breaker would reject the staged page for good). Build
63 adds `opts.shellArgs` (`'allow'`: see the mock above).

**Both at once.** `STORE=shadow FP_SHELL_INERT=1 ./tests/run.sh` is build 61 with no native screen
up: every document starts with the native copy in shadow, and every native boot runs under the
shell's flag and TrovoShell with no screen negotiated. `boot({store: 'shadow', shell: 'inert61'})`
does the same for one boot (the store's scripts first, then the seed and the native mock,
`opts.init`, and the shell's flag and TrovoShell last). Spec 118 drives the bridge
(`window.FPScreens.call`); spec 122 holds the harness's own cases; `tests/golden/check.sh` holds the
chat's HTML, the page's coach models and FPCore's fixtures together.

## Two pages side by side

`node tests/tools/page-beside.js <before> [after]` (each a page file or a commit; without `after`, this
checkout's page) reads both pages on the same three logs at the same minute (the demo seed, a year nobody
edited in lb and km, one in kg and miles): Progress on its three segments, every lift's curve, every
month, week and day sheet, Today, Compare, the posters' and the share card's models, the Sunday recap, the
Monday review and what the coach is told. It prints what differs, before => after, and only counts what
moved in a drawing. A few seconds; exit 1 when anything differs. It is for reading after a change to a
function several places share, never a gate: a change that means to move a figure moves it here too.

## Native Settings (build 65)

The page builds the list the iPhone draws (`_settingsModel`) and does what each row asks; `docs/notes/settings.md`
says how. No spec draws the native list: the FPKit tests do (FPKit README, The native Settings).

- **`lib/settings-states.js`** holds the phones both specs and the dump run on, as data only: `states(today)` gives, by
  name, a state's `seed` (localStorage over `seed-dump.json`; `bare: true` starts from no `kt_*` key but the seed's own)
  and `after` (a script for what a boot drops or rewrites): `everyday`, `empty`, `empty-backup`, `kg-miles-lime`,
  `starter-name`, `undo-and-warnings`, `undo-expired`, `schedule`, `one-day`, `coach-off`, `settings-off`. The dates count
  from `today`, so a spec runs on the real day and the dump on its fixed one. `init(o)` is the boot's `opts.init`: it takes
  a bare state's keys out at every load and stands in for TrovoStore (`window.__store`, `inStep()` by default;
  `store: false` leaves it out). What a state's rows must read is never written there.
- **Spec 137**, the model and the acts. Every row of every state (id, kind, title, sub, value, tone, icon, place) against
  a table typed out by hand in the spec, never computed with the page's own helpers. Parity: every control of the web
  Settings, its day editor, its Log tabs and Theme sheets, and the six sheets that are pages of the native list (Native
  tab bar, Native Coach, Native copy, Error log, Programme history, Apple Health) has its native place, and every native
  row its web one (but those the spec names in `ADDED`), so a row added to one side alone fails. Each act runs on one page
  and the web's own press on another in the same state: what is stored, said and asked must be the same. A binary that
  draws fewer kinds gets each of those six rows as a `web` row that opens its sheet. Then equal values, the refusals, questions and how they end, the slow
  rows, a row whose work throws, and the fixtures (`dump-settings.js`'s `drift()`). A case that writes files runs the
  page's daily backup to its end first (`ownBackup`): that backup starts by itself some 800 ms after a paint.
- **Spec 138**, the bridge: what the page declares and when, every way native Settings goes for the document, a reload
  under it, whose a toast and a question are on each tab and in a visit, the scene's mark `fp_set`, each web row opened
  and closed over the list, each way out of a sheet to another tab, the hold (400 ms there, 50 elsewhere), what changes
  without a render, the routes and dev routes, what a page reads again as it opens and which rows are there only while it
  is open (Native copy's kept values, the logs' lines, the archive), a check of the switches never answered (on
  Playwright's clock; its web sheet is spec 127's), and the key and a backup's text in no answer, model, log or call.
  `html.fp-under` is sampled just before every painted frame of every case and must be on exactly while Settings is the
  tab and native Settings is up.
- **Spec 142**, what build 66's native Progress says and does (`_progressModel`, `_prgPage`, `progress.act`). Every line of
  the states in `lib/progress-states.js` (`states()`, whose models are FPCore's fixtures too, and the odd logs of `rare()`)
  against a table typed out by hand; "4 weeks" for a lift's last two workouts at every distance from each other and from today; every page a tap leads to is there;
  `lib/progress-parity.js` reads each figure from both Progress tabs, and what may differ is on its list. Each act (a
  delete, a move, the week, a goal, the backup) runs on one page and the web's own way on another with the same log: what
  is stored must be the same, and Undo gives it back to the byte, but for the order of the loads in `kt_weights` and
  `kt_prs`. `golden/dump-progress.js` writes the page-built files of `Fixtures/progress` (`--check` as `dump-settings.js`'s).
- **Spec 159**, what build 67's native Log says (`_lgModel`, `_lgPage`, `_lgForm`): every line of the states in
  `lib/log-states.js` (a strip and its days, the notices, the other places, the pages behind them, the forms with the line
  under their figures and what each refuses) against a table typed out by hand. `lib/log-parity.js` reads each figure from
  the native model, the web's Log, Progress and what the widget is told, and what may differ is on its list.
  `golden/dump-log.js` writes the page-built files of `Fixtures/log` (`--check` as `dump-settings.js`'s).
  What its taps do stands beside the web's own way: each form, act, screen and picture on two copies of one log, pressed
  twice each, with their Undos; and a hundred random runs of them (`FP159_RUNS=<n> FP159_SEED=<n>` for others; a failure
  names its state, its seed and the steps before).
  `FP159_ONLY=<regex>` runs some cases and then always exits 1.
- **Spec 143**, the bridge of build 66's native Progress, as 138 is for Settings: the declaration beside Settings', each
  way the one goes while the other stays, a reload and a silent hello under it, the stand-in in `#screen`, the see-through
  from one native tab to the other, a log's editor as a visit (also when native Progress goes under it), when a model is
  built at all, the route, a picture to share (the web's own, handed over once), two days to compare, the ways in, what its
  taps refuse.
- **Spec 160**, the bridge of build 67's native Log: the declaration, a cold start (no web Log at any frame until the
  shell has answered, or 3 s), an open workout, which has Log to itself and gives it back, the shell's answers late,
  refused and never, the places a path of the page asks for, the link on each kind of day, the tools' routes, midnight.
  `__glass()` works out at every frame what is on the glass from the shell's scene and the page together; `__lag` makes
  the shell slow, its calls in their order. Its last case walks at random over all of it for about a minute: another
  walk is `FP160_ONLY='a walk' FP160_SEED=<n> FP160_LEGS=<n>`, and a failure names its seed, its leg and the steps.
- **Spec 162**, what build 68's native workout says and does (`_wkModel`, `_wkSet`, `_wkAct`, `_wkOpen`): every state of
  `lib/workout-states.js`, driven as the glass drives it (`drive`), against lines typed out by hand; each press, its question,
  its Undo and what it refuses; the page's sheets over it; the Log beside it; and random workouts on it and on the page's own
  deck, which hold the same sets after every step and file the same bytes (`FP162_RUNS=<n> FP162_SEED=<n>` for others; a
  failure names its seed and its steps in words). `golden/dump-workout.js` writes the page-built files of `Fixtures/workout`.
- **Spec 163**, its bridge: the declaration, both sizes, the visits, links, a page that starts again, the pieces falling in the
  middle of a workout, a slow shell; what is on the glass at every painted frame (`__glass()`). Its last case walks at random
  over all of it (`FP163_ONLY='walk at random' FP163_SEED=<n> FP163_LEGS=<n>`).
- **Specs 169 to 171**, what build 69's native programme reads and does, on the page alone (`_pgPlan`, `_pgLift`, `_pgChoose`,
  `_pgLog`, `_pgDo`): the whole programme with its climb, the day in front, one exercise with what is typed in its fields and
  the sentence that says what a change will do, the lists, a filed workout; each press beside the web's own way with the same
  stored bytes, its Undo and what it refuses; exercises taken off and put back in any order (at random, against a model of
  its own). `golden/dump-programme.js` writes the page-built files of `Fixtures/programme`.
- **Spec 172**, its bridge: how it is named and never presented, the doors to it in Settings, the Log and Progress (in every
  state of `lib/log-states.js` the three tabs say with it what they say without it, but for where those doors lead), the
  page's own ways there, what its four intents answer and refuse, one press one number, what makes it read again, and every
  way it can go off. `FP172_PAGE=<file>` runs it on another page text.
- These are self-shelled, run their cases one at a time, and take `FP137_ONLY=<regex>`, `FP138_ONLY`, `FP142_ONLY`, `FP143_ONLY`, `FP160_ONLY`, `FP162_ONLY`, `FP163_ONLY` or `FP172_ONLY`
  to run some (the exit code is then 1 whatever they print). The web's About row and sheet for it are spec 127's, the shell's rules
  and the six intents' first refusals spec 122's.
- **`golden/dump-settings.js`** writes the page-built files of `Fixtures/settings` that FPCore's `SettingsModelTests` and
  FPUI's view tests read (seven models, under `tabs65`, UTC, with the golden clock and the boot id, build and storage
  sizes fixed); `--check` exits 1 naming the files the page would write otherwise, and any file no state writes but
  `kinds.json`, which is written by hand; `undo-and-warnings` has the pages open whose rows are there only then.
  `golden/check.sh` and spec 137 run the check. After a change to a row's words or fields run it without `--check`, read
  the diff and commit the files with the page.
- **The tools' visits** (a page sheet over the list) all press one row, `VISIT_ROW` in `tools/native-store.py`: the
  combos of `native-chat.py`, `tab-glass.py` and the `set-*` drills. It must be a row of kind `web`, which
  `native-shell.py --self-test` checks in `Fixtures/settings/everyday.json`.

## The native store on a simulator

```sh
./tests/native-store.sh               # build as build 61 at least, every scenario on iOS 26.x and 27.0
./tests/native-store.sh --downgrade   # also build 59 at its own commit: the 59 <-> 60 drill
```

runs the same facade in the real app: StoreAttach (FPHost) in the real Capacitor
shell, the real page and FPStore, on the iPhone of each runtime's first paired
iPhone + Watch. The app's Debug build takes each scenario's steps from launch
arguments (`-fpProbe`), so nothing writes WebKit's file behind the facade, and
`tools/native-store.py` reads WebKit's `localstorage.sqlite3` and the store's
`store.sqlite` itself to decide (migration, writes while hidden and in the
background, a WebContent kill, the SIGKILL sweep, WebKit unreadable or wiped and
Put back, the policy file, the store breaker, a crash marker, a scene reconnect,
an OTA page, Settings › About › Storage through the real TrovoStore plugin). It
reinstalls the app on that phone and leaves it with the scenario seed.
`--downgrade`'s build 59 has no `-fpOffline` fence, so every launch of it runs with
no key in WebKit (round D, C-3: before it its page's morning card reached
api.anthropic.com with the seed's probe key and came back 401): `kt_apikey` is taken
out of WebKit's file before each launch of build 59 and given back after it (the
migration's build 59 writes the seed less the key, which goes into WebKit's file once
the tree's build is installed), so the tree's own launches find what they found
before and the check that the key never reaches the store holds as it did. Each
launch of build 59 has its own check: no key in WebKit's file at the launch or after
it, and none in the page at the drill's step.

The scene scenario runs FPUI's ShellProbe beside the store probe
(`-fpShellProbe`), sets the shell's own state aside (Application Support/FPShell
and the UserDefaults copies fp.shell.switches, fp.shell.breakers,
fp.shell.counters, fp.policy) and puts it back, failing its last check and
naming the kept copy when it cannot. The copies are read and written through the
simulator's cfprefsd (`defaults` spawned with the app's container as its home,
only the keys named; the daemon is never stopped, the plist never rewritten),
as `tools/probe-selftest.py` does. With them it reads back the Native copy
switch (`fp.store.off`, absent or false = on), which the room round turns off
and on again (`-fpStoreSwitch`), even when the copies could not be put back: one
that differs from what was found fails that last check by name and is put back
as found through the daemon (the line says whether that held), so [ota],
[wiped] and [storage] after it still run with the phone's switch. Right after
the room round's `-fpStoreSwitch on` launch its own check reads the switch
through the daemon, not from the app's report: it must be false or absent. A
failure on its value is evidence that the app's write never reached cfprefsd
(store-diag's H7); a read that fails is named in the line. The room round also
takes the room last drawn (`fp.room.last`) out before a launch whose first frame
must be the store's, or Heavyweight for want of any: every launch writes it
again. `--ota-build` defaults to the bundled
page's date with suffix 99, and the seed's round dates count from today. The
[boot] check (facade boot under 50 ms in nine attached launches of ten: one
may meet a busy Mac, most often the migration's, which writes every key) is
load-sensitive all the same: run the tool with nothing else on the simulators.

`../test-native.sh` (the "test it" flow) drives its routes with launch arguments
too (`-devNav <route>`, `-devTheme <room>`), builds as build 61 at least so the
native copy stays attached (a new store's minReader is 60), runs every route once
per room on one app container, and checks the native copy against WebKit's file
before the watch step.

The three tools (`native-store.sh`, `native-shell.sh`, `../test-native.sh`) hold
the paired simulators for the whole run: each takes `~/Library/Caches/FPKit/sim.lock`
first (`tools/simlock.sh`: it waits as long as a live holder holds, naming it every
10 minutes, and breaks a lock whose holder is gone, or one naming no holder once it
is 2 hours old; an agent's `fplock sim.lock` around a tool counts as the tool's
hold). Each then builds through `tools/fp-build.sh` into
`~/Library/Caches/FPKit/<checkout>/dd-<tool>` (`dd-store`, `dd-shell`, `dd-native`;
`<checkout>` is `main` or the worktree's folder name, never `/tmp`), checks the
scene rule on the built app (`tools/scene-plist.sh`) and writes `build-id.txt`
beside it: HEAD, the tree's state, the bundled page's stamp, the build number.
The one exception is `native-store.sh --downgrade`'s second app, build 59 built
at its own commit into `/tmp/supero-build59` by the script's own xcodebuild,
with no `build-id.txt` and no scene check: build 59 predates the rule (it still
names its storyboards).
`--no-build` runs that build only when it is this tree's and the page staged in
`ios/App/App/public` is the one it bundled, else exits 1 naming the difference;
`--no-build=any` runs it anyway, its identity first.

## The native screens on a simulator

```sh
./tests/native-shell.sh               # build as build 61 at least; the tab root on iOS 26.x and 27.x, the classic root on 27.x
./tests/native-shell.sh --os 27 --root tabs --only chat,wckill
./tests/native-shell.sh --list        # the scenarios in run order, the modules' included (no build)
python3 tests/tools/native-shell.py --self-test    # the module loader on scratch modules (no simulator)
```

runs the screen bridge (plan tasks C5 and T16: the TrovoShell plugin, FPUI's
ShellBridge, ScreenHost and PageLink, and build 61's tab root) in the real app on
the real page: the app's Debug build takes each scenario's steps from launch
arguments (`-fpShellProbe`), and `tools/native-shell.py` decides from what it
reports.

**Two roots** (`--root tabs|classic|both`, both by default). The tab pass
launches with `-fpOffline` alone (the compiled policy: every piece on), so an
iOS 26+ phone builds the tab root: the native tab bar and the native Coach tab,
the chat pushed on its stack. The classic pass, on iOS 27.x only whatever `--os`
says (plan D-T5: the owner's OS), writes the policy offs (`coachHome` and `tabs`
off, plan 13-tests-release.md section 6) into the container as
`fp-policy-offs.json` and adds `-fpPolicyFile fp-policy-offs.json
-fpPolicyEvery 0` to every launch, which gives build 60's look on 61's binary
(the page's own bar, the chat presented over the page): what 61's first launches
showed while policy.json had `coachHome` and `tabs` off (until d4d5127,
2026-11-12), and what a phone gets whenever `tabs` is off for it. `--os` takes
any installed major; on iOS 17 or 18 the root is classic by the OS. Each pass
starts from a fresh container (the app uninstalled and installed, so no decline,
verdict, switch or stored policy an earlier run left decides the root;
`--keep-data` installs over it), seeds the probe's key, a starter programme and
a short conversation, and checks the root its launches build before any scenario
runs.

**Build 60's nine and `teardown`, under both roots**: `smoke` (`-fpSmoke` logging
`fp: ping ok v1` in that launch's process, the root, hello's negotiation, the
flag's 83-point bar, Settings › About's Native tab bar and Native Coach rows:
"Off by the policy file" and "On · the iPhone's own chat screen" on the classic
root by policy, and the share hook's files in the App Group's container with
the page's own share reads held off: build 62's `pendingShare.json` and
`pendingShare.jpg`, or `pendingShare.jpg` alone from an older binary's hook, which
names no layout; both removed after);
`chat` (classic: presented `.overFullScreen`; tab root: pushed on the NATIVE Coach
stack, `host: stack`, not modal, the web view hidden in the Coach slot, the bar
shown; a message, the model switch, a forwarded confirm and Undo toast, the
screen marker, Back to the hub with the page still covered; Lime dark on a light
phone and Heavyweight light on a phone set to dark (`simctl ui appearance`, put
back after), on the tab root the bar both as the root asks for it and as the shot
draws it: the mean luminance of the bar's frame, under 80 for Lime, over 200 for
Heavyweight, read through `sips`); `focus`
(a focused web field, then the chat up and down by the page, Back and the edge
pan, or navPop on the tab root: no keyboard comes back, the document not
scrolled; from build 67 the field needs the page itself on the glass, so on the tab
root this launch's policy file says `screens.log` "off": `web_log`, the way of every
check that is about the page and not about the tab; `interactivePop` on with Back, off in setup); `wckill` (WebContent
killed with the chat up: the new document takes it over, on the tab root
coachHome too with the Coach tab NATIVE throughout, resynced, nothing resent, the
open confirm stale; the scene's marks, `fp_chat` `t` or `1`, are there at the new
document's start and nothing is counted at its hello; on both roots the new document
found `fp_seen` (on the classic root its only mark: the classic root writes no
`fp_tab`), hello's `doc` reads 1 then 2, and no blind line, whatever its number, is
in the shell's log or the breadcrumbs since the kill: build 62's review, R2); `marker` (a planted crash marker, on the tab root the chat's
and then the hub's: the web Coach once, About's row and counters, Try again; under
a binary whose status lists features, build 63's, also `section.stream.marker` left
at 1: one verdict for the pair, typing replies off for crashes with the native chat
still up, About's Typing replies row "Off: the app closed while a reply was typing
out" with "Try typing replies again", which resets `stream` for the next launch);
`policy` (`screens.coach` "off" at once, on the tab root `screens.coachHome` too,
the bar staying); `breaker` (three timeouts: pings on the classic root, `coach.*`
intents on the tab root, which count for the chat alone); `counters` (the web view
out of its window; on the tab root a stray selection, listed by both 61 sheets;
after that nothing leaves the window or hides the page again);
`inactive` (no marker while the app is away); `teardown` (plan delta 17.10, 20-order
9 item 35: the scene torn down and connected again by the App's replay,
`sceneCycle`, with the chat up, since UIKit never destroys an iPhone app's only
scene: a new root in a new window around a new web view, and 5 s later the web
view, the root and the window it replaced all let go, ShellProbe's `replaced`).
Spec 118 holds the page's half of build 60's (its C5 cases), specs 122-127 the
page's half of the tab root's.

**From build 65 a tab root's Settings is the iPhone's own list**, and the web
Settings lies under it, hidden. The base scenarios count it as a piece (from
`CFBundleVersion` 65, and below it by the checkout's own `ShellContract.binaryScreens`,
for the number is bumped only before an archive), open About's sheets as visits over
the list, read the web rows by their text whether or not they show (`textContent`; a
hidden element has no `innerText`), a sheet by what it shows, and hold the native
row (the model the page sends) to the web row's words. `smoke` names whose Settings
the owner sees on its root.

**Modules.** Every `tools/shellscen/*.py` (not `_*.py`) is loaded with importlib
and exports `SCENARIOS = [(name, function, rank, backgrounds[, marks]), ...]`;
`marks` is `True`/`False` (`leaves`) or a dict `{'leaves': bool, 'roots':
'tabs' | 'classic' | 'both'}` with either key left out, so a tab-root-only row
is `(name, function, rank, False, {'roots': 'tabs'})`. The base ten run first,
then the modules' by rank (ties by file name, then place); a pass on a root a row
leaves out skips it and says so (never counted as run), and a pass with nothing
of `--only` to run on its root ends before it boots or installs anything;
`--list` shows a row's roots when they are not both. `--only` takes any name,
and a module that does not load or a malformed row stops the run before the
build. A module reaches the runner's helpers with
`import native_shell as shell` (`shell_probe`, `state`, `js`, `wait`, `mark`,
`intent`, `step`, `shot`, `sim_lock_held`, `appearance`, `drawn_bar`, the readers
and About's steps; the docstring of `tools/native-shell.py` lists them) and gets
the context `c` (`c.sim`, `c.rep`, `c.root`, `c.tabs`, `c.os`, `c.page`,
`c.shell`).

`shellscen/a_restart.py` (build 62's restart flag, the tab root only): `wckill-log`
(a scene begun on Log, Progress tapped, or Coach and the hub's Open Chat, then the
WebContent killed: the marks kept, nothing counted, and no blind line, whatever its
number, in the shell's log or the breadcrumbs since the kill) and `wckill-net` (the same with
WebKit's Networking process ended in the same turn through ShellProbe's
`killNetwork`: every sessionStorage key gone, the scene kept) and `wckill-crash`
(the Networking process killed from the host with SIGKILL, as jetsam ends it, by
the pid the probe's state reports, while the page lives on: its live sessionStorage
reads empty at once; then the WebContent killed). With shots on, the kill waits for
the page's answer to the mark's shot wait, and comes within about 100 ms of it (1
to 98 ms in the six kills of 3 Dec's check runs on iOS 26.5 and 27.0):
that wait polls the go file over `capacitor://`, and WebKit ends a scheme-handler
load that is open when the Networking process dies without ever finishing or
failing it (`WebURLSchemeTaskProxy::stopLoading` at
`networkProcessConnectionClosed`), so the poll's `await fetch` never settles,
ShellProbe's js step never answers and the launch runs out its 150 s (seen in
3 Dec's gate and forced on iOS 26.5, not run on 27.x). A check holds the kill's
own time (`at`) against the events' `wall`. Its anchor is the `shot-wait
before-kill-<half>` js event with shots on and the `before kill` state with shots
off; the live read cannot start before the anchor's wall plus 2500 ms (the wait
step before it), so the kill must come after the anchor (shots on) and before the
earlier of the anchor plus 2500 ms and the `marks live` event's wall: a kill that
came late cannot pass on a live read taken before the crash, even one sent while
that read ran. Each reads the marks
the new document found at its start, before its scripts ran (the probe's
document-start script), both processes' pids, hello's `doc` (1, then 2) and the
page's answer: a blind document says `shell: document 2 booted without the scene's
marks` once and counts nothing (on 61's page the same restart counted the owner's
own tab, `_photoAsked` 1: R0, 19 Nov, iOS 26.5 and 27.0).

`shellscen/b_stream.py` (build 63's typing replies, both roots): `wckill-stream`
(`tools/coach-stub.py` streaming a long reply an event every half second through
`-fpApiBase`; the question sent from the native composer, the WebContent killed
once the chat draws the reply being written: the stand-in sees the stream closed
within 2 s of the kill, before its last event, nothing is sent again, and the live
text is gone with the chat up on the new boot's model; then the new document's chat
works: a second question sent after the kill streams from the new boot, the probe
hears its coachFetch answer `done` (200) on that boot, the real plugin's callback
path to its final answer, and the reply lands with nothing loading). From round D
(F1) the shell cancels a killed document's attempt when its web view is asked for
the reload Capacitor answers the death with, and a check holds that moment: the
probe's `newLoad` event with `form` `reload` after the kill, 1 attempt `cancelled`,
no later than the next document's start (the app before round D has no such event:
it cancelled only when the next document started, D7). The close check's detail and
the scenario's last fact say, in seconds from the kill, when the reload was asked
(`reload`), when the stand-in saw the close (`lag`) and when the next document
started (`newDocument`); before round D a close past 2 s that followed the next
document by a few milliseconds was the WebContent's restart time (1.3 to 4.5 s on
iOS 27.0 on a loaded Mac, 25 Nov). The base `chat` and `wckill`
keep the page's own stub (`STUB_JS`): their launches pass `-fpOffline` and no
`-fpApiBase`, so the transport refuses the API's URL (`offline`) and the page's own
fetch reaches the stub. `shellscen/c_stall.py` (round D, F1, both roots):
`wckill-stall`, wckill-stream's launch with every WebContent process of the
simulator held stopped (SIGSTOP from the host) from the kill for 8 s, so the next
document cannot start before then: the hold must hold (the next document's
WebContent read stopped while held, not the one killed, let go no sooner than 7.5 s
after the kill, the next document started after the release), and then
wckill-stream's own checks, the close within 2 s of the kill among them, which now
measures the shell alone: from F1's fix the shell cancels a document's attempts when
its web view is asked for a new main-frame load (Capacitor's reload at the death),
where before it waited for the next document (on 25 Nov, iOS 27.0, the close came
9.6 s after the kill, the stream running on into a dead document: the scenario fails
there on a build before the fix). Every process it stopped is let go in a `finally`.
`shellscen/d_settings.py` (build 65's native Settings; the tab root but the last):
`set-wckill` (the WebContent killed during a visit: the list still up on the new
document, the bar back, the next taps working), `set-nobar` (the native bar switched
off from inside, by its own switch while a sheet is up in a visit: the classic root at
once with the page's own Settings, back at the launch after the switch is on again), `set-policy`
(the policy file's `screens.settings` "off" with a page of the list open: the page's
own Settings at once, the bar and the Coach untouched, "on" from the next document),
`set-coach` (the list, the hub, the chat, the list again; the chat's own Open
Settings; a page left open on the list still open after the chat and its Back),
`set-twice` (a double tap on Restore previous programme and on Import: one question,
one swap, one file picker), `set-restore` (Export backup's file read by the
runner and handed to Import in the picker's place, answered yes, then Undo last
restore), `set-marker` (`presenting settings@...` left behind: the page's own
Settings next launch, About's reason, Try native Settings again), `set-breaker`
(three `settings.*` questions with no answer: a fact says everything that went off,
a check that it is the list alone) and `set-classic` (the classic root: no native
Settings, the probe's steps errors, About saying why).
`shellscen/e_progress.py` (build 66's native Progress, with four workouts and two runs
of its own; the tab root but the last): `prg-wckill` (the WebContent killed with a
lift's page open and again under a log's editor: the page stays on the glass, no frame
between either kill and the next document's take-over shows the web's Progress, the next taps work, an editor opened from
a day's card closes back onto the card), `prg-policy` (the policy file's `screens.progress` "off" with a page open: the web's Progress at once,
Settings, the bar and the Coach untouched, "on" from the next document), `prg-both`
(both native tabs taken away at once, by the policy file and by the bar's own switch,
with Progress and with Settings in front: `watchTabs` writes down the root at every
frame and the page its own frames, and the web view may have its plain ground only once
the page has drawn the tab), `prg-tabs` (a page left open and scrolled is there after
Settings, Log, the Coach, the chat and its Back; from build 67 the Log on that tour is
the iPhone's own screen, the page under it holding only its stand-in), `prg-twice` (a day, Delete and its
yes, each pressed twice: one card, a question and nothing gone, the second yes taken to the app
and refused by it, one log gone, and Undo), `prg-data` (a
run and a workout deleted, each moved, the programme's week, a goal: after each Undo every
stored key is as it was but those the app moves by itself, the working weight the
workout had set and the record among them; the probe log holds a sum of each, never the
value; the card follows the moved log and leaves a day with nothing on
it), `prg-marker` (`presenting progress@...` left behind),
`prg-breaker` (three `progress.*` questions with no answer: native Progress alone goes
off) and `prg-classic` (the classic root: no native Progress, the steps errors, About
saying why).
`shellscen/f_log.py` (build 67's native Log, on a plan and logs of its own: week 3,
today a lift, a run or a rest day as the drill needs; the tab root but the last):
`log-cold` (five cold starts, each shot about twice a second and
read as a grid of the glass: the room's ground with nothing on it, then the native Log
as it stands at rest, never the page's own Log; before the room's ground only the
launch screen's paper, never after it; the shots begun less than 0.6 s after the app's own launch event are not judged, and that event came 1.3 to 3 s after the tap on the icon in the recorded runs, so the Home Screen's way in and the launch screen's first moments are held by nothing here; each shot is stamped before its capture and after it (a capture takes 0.4 s at the median and up to 1.4 s) and no bare shot may end 3 s or more after the document's
start, the page's own bound, while the time WebKit took to begin the document stands
beside the result (1.3 s on a calm simulator, 3.4 s right after another
tool's run) and is bounded only widely: the Log's first shot must have ended within 12 s of the launch; more than one shot that cannot be read fails the start, and the fact line says how many; the present heard within 3 s of the document's start and no "the web one
meanwhile" line; a fact with every start's times and the load; one more start in Lime,
whose ground is not the launch screen's; no paint of the page's before the present either (WebKit's own `first-contentful-paint`, which a shot can miss: a page that drew its Log for a moment under the bare ground is caught by it); then the same judging on a start with the Log
off by the policy file, where all four checks must fail; no start of the drill goes badly (none holds hello or the present's answer back, and this binary has no launch argument that does), so that a start which goes badly ends on the web Log, whole, is held on the page's side only, by spec 160 in Chromium, and the page's line "the web one meanwhile" was read above 0 on an app once, on a page altered for that (28 Dec 2026), never at a start of the shipped page), `log-links` (a cold start
by `trovo://start` on a lift day: the overview as a visit, on a run day: the Run place
with its form (its sheet up: the probe's wait for it must answer, the state's `form` being the store's word), on a rest day: today's page and no toast; by `trovo://share`: the Coach
first), `log-workout` (Start, Begin workout, away to Progress and back, the app ended
and Resume, Discard and its question, a second workout finished and COMPLETE closed:
the workout is the page's own in the tab's slot with the bar where it was, no crash
mark of the Log's while it is open, and frame by frame the page on its plain ground only
while the runner stands on it), `log-wckill` (the WebContent killed with a page of the
Log open, with a form standing and with the workout open: the page stays, the form's
place is kept and the next taps work, the workout waits with Resume; each of the launch's six waits must answer, the form's sheet's among them, and every press find its control), `log-policy`
(`screens.log` "off" with a page open, with a form standing and with the workout open; after the form's "off" a finger on the bar must land twice, on Progress and on the Log again, which a sheet left standing would stop;
only the Log goes, "on" from the next document), `log-switch` (this iPhone's switch off
and on, at once both ways, the key written and gone, About's line), `log-forms` (a form
closed while its sheet still comes up, a second form asked for while the first still
goes (that its sheet stands is the probe's 8 s wait for a form whose sheet is up, never the store's word alone; each of the launch's seven waits is held to what it was meant to answer, the two of 1 ms that must run out too), the sheet's rest under a finger on the bar (three fingers: on RestView as the sheet has come up and 0.15 s later, on the form 0.55 s after the first, so a rest of 0.15 s or less or of 0.6 s or more fails; the rest is 0.35 s), then each of the four forms' saves as the intent `log.save` with fields typed in the tool (the page's half of a save: no form is open, and no tool presses the sheet's own Save or types into it, since this binary's probe has no step for either)
and undone: every log key, the programme and the goals as before to
the byte; the keys the app keeps for itself are listed as a fact, not judged),
`log-twice` (Start, a day, a weigh-in's Delete, Undo and a save with one nonce (the intent `log.save` again, with fields typed in the tool: the page's half), each
pressed twice; for Delete at once, 0.6 s apart and 1.3 s apart; each result names who
held the second press, the page's `busy` or one of the shell's two lines, and the load
stands beside it), `log-marker` and `log-breaker` (the crash mark and three questions
with no answer turn the Log off alone for the pair; About says why; Try native Log
again) and `log-classic` (the classic root: no native Log, the steps errors, About
saying why). The other native tabs are read beside `log-policy`, `log-switch`, `log-marker` and `log-breaker` only; the other drills do not read them. This binary's probe does not
know the forms' own steps (`log.type`, `log.save`, `log.cancel` and their kin answer
`unknownStep`): the run says so as a fact, and no drill types into a form.
`shellscen/g_workout.py` (build 68's native workout, on f_log's plan with today a lift day; the tab root but the
last; every state is read both on the glass and in the page: the size, the sheet, the sets done, the draft):
`wkt-wckill` (the WebContent killed with the workout full in a rest, small on Progress, with a set's correction
standing, with Finish's question open and with a sheet of the page's over it: at every frame until the next document
has taken over the workout stands at its size, the next presses work, and one workout is filed with its two sets),
`wkt-instant` (killed 0, 60 and 250 ms after a press of Log set: the set is there once or not at all, and the glass
and the page say the same), `wkt-policy` (`screens.workout` "off" with it full, with the correction standing and
small on Progress: the page's own workout screen goes on with the same sets, every other piece stays, "on" from the
next document), `wkt-switch` (this iPhone's switch off and on in the middle: switched on again it is the small bar, at
once), `wkt-twice` (Start, Log set three times, Finish and its yes, Done, Discard, its yes and its Undo, each pressed
again at once), `wkt-marker` and `wkt-breaker` (the crash mark, and three questions with no answer, turn the workout
off alone; each question of the workout's waits 5 s, so the page is held for 17), `wkt-links` (`trovo://start` with a
workout left under way, cold and with it small on another tab, and with none; `trovo://share` over it), `wkt-away`
(another app in front over a rest's end: no crash mark on disk, no rest and no "Go" at the return), `wkt-busy` (a page
stuck for 3 s and for 9 s, longer than the shell waits: each press logs one set at most) and `wkt-classic`. The
scenarios of f_log and e_progress that need the page's own workout screen under the native Log run with a policy file
that turns `screens.workout` off.
`shellscen/h_programme.py` (build 69's native programme, on programme-routes.py's twelve weeks; the tab root but the last;
what the page's store holds is read beside the glass, and after an Undo to the byte): `pgm-wckill` (the WebContent killed
with another day of week 5 open, with a number typed on an exercise, with the list open and with a set of a workout on
Progress: the page, its sheet and the number stay at every frame, and Save then saves), `pgm-instant` (killed 0, 60 and
250 ms after Save, an exercise taken off and one moved: the change is there whole or not at all, and the day on the glass
is the store's), `pgm-policy` and `pgm-switch` (`screens.programme` "off" and this iPhone's switch, with a page of it on
Settings, with its sheet up and on the Log: the tab's own screen at once, nothing saved, Routines the page's own), `pgm-twice`
(an exercise, Save, one from the list, one taken off, an empty day's button, the day's last workout, each pressed again at
once), `pgm-tabs` (a page of it on two tabs at once: each keeps its week, and one crash mark at most stands), `pgm-marker`
and `pgm-breaker` (the programme off alone, About saying why, back at the launch after Try again), `pgm-busy` (a page stuck
for 3 s and for 9 s: one change at most, and what was typed still there), `pgm-links` (`trovo://start` and `trovo://share`
over it) and `pgm-classic`.
A module may export `SELF_TEST(case)`: `native-shell.py --self-test` runs it
(b_stream's: its judging on a made-up launch, then one fault at a time; c_stall's:
the hold on a made-up process table, then the judging, today's close at 9.6 s
among the faults; d_settings', e_progress' and f_log's: a made-up state for each thing the owner
can see of the tab, then one field wrong at a time; e_progress' also judges `prg-both`'s
frames, a double tap's and a write's facts that way, f_log's the cold start's shots, the
forms' saves and slides, the double taps and the workout's frames, and log-forms, log-links, log-wckill and log-policy themselves run on made-up launches, right and then with a sheet that never stood or one left standing).

**What every run checks besides**: over every state of every launch,
`leftWindow` and `leftWindowAny` 0 (but in scenarios that take the web view out
on purpose, `leaves`), no `visibilitychange` (but where the app goes to the
background, `backgrounds`, and in a `leaves` scenario once it has left), no
fallback for want of a hello, every launch run to its end (no probe timed out);
each mark holds the app still until its shot is on disk (the probe waits in the
page for a go file the runner writes once `simctl io screenshot` has returned,
60 s at most), so a shot never shows the next step however slow a loaded machine
makes it: a shot counts only when the page went on at or after the shot's end (the
wait's wall time), else it is late and fails, but for a `transient` mark (a toast,
whose own life is shorter: its cap stays under it), which is reported. Before a
launch that reads verdicts, what the launch before it left goes: a screen marker
its last state listed with the screen up is removed (a fact); any other screen
marker, or a section or model marker at 1 (`section.tabs.marker`, build 63's `section.stream.marker`,
`model.<screen>.marker`), is a failed check naming the file and
that launch (a fact when that launch timed out). Shots land in
`screenshots/out/native-shell/` as
`<runtime>-<root>-<scenario>-<launch>-<label>.png`, a scenario's older shots of
the same runtime and root removed first: read every one.

## The native Progress in test-native.sh

After its routes `../test-native.sh` runs `tools/progress-routes.py` (build 66): native
Progress with nothing logged, with logs, and each page behind it by its own dev route
(`progress/week`, `progress/lift:Bench Press`), in each room. A shot is taken when the
app says that screen is drawn (ShellProbe's `progress.wait`), never after a set time, and
a route that ends somewhere else, or whose shot is blank between the title and the tab
bar, fails the run (what is drawn there, and a day's card over the dimmed month, is for
whoever looks at the shots), as do a tab that is the page's though the binary offers the
native one, a page of
the web's `_PRG_PAGES` that is not on the tool's list and a kind of block of Progress' own
(the tool's OWN_KINDS, FPCore's `ProgressModel.kinds`, as far as the flag names them) that
no shot shows. From build 67 the flag's `progress.kinds` names the native Log's kinds of
block too (that binary draws every kind on either tab, and no screen of Progress holds
them): they are said, and stand on log-routes.py's shots; a flag that was not read, or that
names none of Progress' own kinds, fails the run. The logs are the tool's own and what the phone held is put
back: a run that was cut off leaves them in `progress-routes-kept.json` beside the shots,
and the next one on that phone puts them back first. A `log-routes-kept.json` of the same
phone beside the shots (a run of the tool below that was cut off) stops the run: that tool
puts its own back at its next run. `--self-test` holds its judging with
no simulator.

Then `tools/log-routes.py` (build 67) does the same for the native Log: its main screen
with no programme, then, on the same logs with a lift day today and a measurement, today
on Workout, each other place (`log/run`, `log/body`, `log/sport`), a rest day and another
lift day of the week (`log/day/<date>`), each page behind them by its key (`log/thisweek`,
`log/workout:<day>`, `log/weighins` ...) and each of the four forms (`log/form/weight`), in
each room. A shot waits for ShellProbe's `log.wait` (for a form, its sheet standing), and a
launch passes with the place, the day, the pages and the form it asked for on the glass,
blocks in the store, fields in a form and ink in the shot where its blocks stand: from under
the place tabs (and the week's strip; a page's title) to the top of the float, the tab bar's
where there is none, so an empty list between a head and a float fails (a form's shot is read
whole, as native Progress'). A day is held to its kind too: a lift day with no log on it lists
its exercises, the rest day none, and the screen with no programme lists none and floats the
starter plan's button (the Coach's with a key); a week of the run's own with no such rest day
or other lift day fails. Which pages there are is asked of
the page once the logs are in: one that is not there with these logs is said and not shot
(readiness needs Health's figures), one the logs must give fails; a page of `_LG_PAGES` or
a form of `_LG_FORMS` that is not on the tool's list fails. The kinds of block and field
the binary draws that stood on no screen are said, not judged. From build 67 on iOS 26 or
later a flag that offers no native Log fails the run (`--shell`, the app's CFBundleVersion,
which test-native.sh passes, else the build of the app the phone holds; before 67, or below
iOS 26, it is said and nothing is shot). What the phone held is put
back as progress-routes.py does (`log-routes-kept.json`), and a kept file of that tool's
of the same phone still there stops this one (one of another phone does not). test-native.sh
itself refuses nothing: it runs progress-routes.py first, which puts its own values back, and
only where that fails does log-routes.py stop, the script going on to the chat and ending 1;
after a log-routes.py run that was cut off, progress-routes.py stops, log-routes.py puts its
values back and runs, and the script ends 1 that once. Where the page has the button over the
tab bar, its own view must have measured a height (the probe's `float`) and the shot must show
it. `--self-test` holds its judging with no simulator, and its whole run on a made-up phone
(what stops it before its first launch, what fails it, and that what the phone held goes back
whatever came), as progress-routes.py's does.

Then `tools/workout-routes.py` (build 68) walks a whole workout through in the real app, in each room, and shoots it at
every face: `main` (the first set, the list of exercises, small over the Log and over another tab, a rest with its
question, the next set's numbers and a set put right on their sheets, "Go", a record, a sheet of the page's over it, an
exercise left out, both halves of a pair, the question before the end, the summary, the Log after it), `odd` (seconds, the
body alone, a range, to the limit, the keys up in a field and on a sheet) and `waiting` (left with a set done, it waits at
the next start and goes on). Its stops press what a finger would (ShellProbe's `workout.press`, refused where that button
is not there or not to be pressed) and wait until nothing is under way; each is held to what the app reports (the size, the
sheet, what comes next, the rest) and to ink in the shot where its parts stand. How long Start and each set took to be
answered is said, never judged. What the phone held is put back as the other two do (`workout-routes-kept.json`), and
`--self-test` holds its judging with no simulator.

Then `tools/programme-routes.py` (build 69) walks the native programme, in each room, on twelve weeks of its own: `plan`
(from Settings' Routines: this week, a later one, a lighter one, one that is over, another day, a day with nothing on it and
what it starts with, an exercise with its numbers typed, for this week alone and for the weeks after, the list to swap and
to add from, another order), `log` (the day's last workout, a set put right, one more set, an exercise that was left out,
Back) and `doors` (the Log's whole programme, Edit on the card of a day on Progress). Its stops press through ShellProbe's
`programme.*` steps and wait until nothing is under way. A change is held to what the page's store then holds, typed by hand
in the tool, and each is undone with the toast's own button: the two keys then hold the very bytes the launch began with.
What the phone held is put back as the other three do (`programme-routes-kept.json`), and `--self-test` holds its judging
with no simulator.

## The live native chat in test-native.sh

`../test-native.sh` drives the live native Coach (plan tasks C7 and T21) after its
routes, through `tools/native-chat.py` on the same phone and container, under one
root: `--root tabs` (the default: `-fpOffline` alone, so an iOS 26+ phone builds
the tab root, the chat pushed on the native Coach tab's stack) or `--root classic`
(section 6's policy offs written into the container as `fp-policy-offs.json`, every
launch with `-fpPolicyFile fp-policy-offs.json -fpPolicyEvery 0`: build 60's look,
the chat presented `.overFullScreen`, the only root where that style is asserted;
an iOS 17 or 18 phone builds the classic root either way). `prepare` keeps every
localStorage value but the key's (only whether there is one and whether it is the
probe's), adds the probe's key and a starter programme where there are none, puts a
workout left under way away by the page's own way (its small bar stands over the tab
bar on every tab, and the combos hold the bar at its own 83; the shell's last drill
leaves one on that phone; `restore` brings it back), lets a programme that only begins
next Monday begin this week (a new starter programme does, and tab-glass's ninth
launch leaves one: no day of this week is in it, and the combos ask for one), and
checks the root: a tab pass that finds the classic one (a decline, a verdict, a
trip, the bar's switch off: plan delta 16.7) turns it back on through TrovoShell and
launches again; the shell's folder and UserDefaults copies (`fp.policy` among
them: a launch with `-fpPolicyFile` rewrites it) are kept before the first launch
and put back after the last (`tools/probe-selftest.py`'s helpers, through the
simulator's cfprefsd).
Then: `-fpSmoke`'s ping and the root's pieces negotiated; the keyboard sequences
(the simulator's software keyboard turned on, the phone at Large: the native
composer on the keys, typed words in the chat's store, Back with the keys up, a
pop to the hub on the tab root, the composer's words kept across a present and a
relaunch, a web field's keys gone when the chat covers it, on the tab root when the
Coach tab is selected (the field is on Log with the page itself on the glass: from
build 67 that launch's policy file says `screens.log` "off"), a short chat's newest message in view as the keys come up,
and the page's pending photo in the native composer, its preview measured in the
shots: 140 pt with the keys down, its cap; with them up still drawn, square, no taller than its cap of 96 pt (N5's) nor than with the keys down, at least 60 pt, under the header's line and above the field, and at the cap, 90 to 96.5 pt, only where the composer has the room, a window of 440 x 956 pt or more: on the 402 x 874 pt phone it is 73.3 pt); a real coach turn
from the native composer on `tools/coach-stub.py`, a stand-in for Anthropic's
Messages API on the Mac's loopback (the Debug argument `-fpApiBase` hands it to the
page as `window.__FP_SHELL.dev.api`; spec 121 holds the page to taking only a
loopback origin; every other launch gets a closed loopback port; from build 63 the
chat's turns reach it through the native stream transport, which the stub answers
as the API streams): the echo,
Thinking, the reply with a tool pill and PLAN CHANGES, Undo through the forwarded
confirm, Keep changes, Send and Stop while scrolled to the top each bringing the end
into view, a reader scrolled up keeping their place, the chat where the root puts
it through the turn (on the tab root pushed, Coach selected, the bar visible);
`connect` on the tab root (the key taken out inside the page, the native connect
screen in both rooms with its ground drawn in the room, an invalid key refused with
the page's toast, the probe's key saved on the stand-in and verified, the hub;
neither key in a probe log; from build 65 also the native Settings' own key field,
an invalid key refused and a canary saved and verified, which is then in no probe
log, console file (`--out`'s `connect-console`), unified-log line, container file
but WebKit's LocalStorage or stand-in record, the probe's key put back over it; a
phone holding a key that is not the probe's fails `connect`, which then takes nothing out and types nothing: the tool never reads a
key's value, only whether there is one and whether it is the probe's, so it could
not put one back after a crash; remove the key in Settings first, or run on a
phone that holds the probe's key or none); then, in both rooms x `simctl ui
appearance light|dark` x `content_size large|extra-extra-large`, four launches by
route: `coach/chat`, `coach` (the native hub, its ground drawn in the room),
`log/workout` (a web tab under the glass bar: from build 67 by this launch's policy
file, `screens.log` "off", since its checks are about the page on the glass; then, from build 67 on the tab root, three
launches on the native Log's own routes, `log/day/<another day of this week>`, `log/body` and `log/form/weight`: the Log
NATIVE on that day, on that place, and with the weight form's sheet standing over it, the web view hidden under it, the
list in its room's ground whatever the phone says and the bar asking for the room's look) and `settings` (from build 65 on the tab
root the native list, its ground and bar drawn in the room, then a visit, one of the
page's sheets over it; elsewhere the page's own Settings), each proving the phone's appearance
from the app (the page's `prefers-color-scheme` against the combo's: simctl reads
its own setting back even on a phone whose apps never get it) and, where the page
itself is on screen (`log/workout`; `coach` on the classic root) and on `settings`,
the native list and the visit too, drawing no band
behind the status bar (the page's side margin, slice by slice down the bar's
height, against the same margin just under it, within 6 of 255 either way: from
iOS 27.0 UIKit's top scroll edge effect drew the web view's paper there on a dark
phone, a grey haze 101 lighter than Lime's ground, until `ShellWebView` hid the
effect), the bar asking for
the room's look
and, over the chat, the hub, the native list and the native Log's day and place, drawing it (the mean luminance of its frame in the
shot, `native-shell.py`'s bounds; over a web tab the glass shows the page's own
cards through it, so only the look asked is checked there. Over the native Log the mean is judged on iOS 26.x too, where the glass is drawn from the rows under it: 16 shots of a day and of Body on iOS 26.5 read 234 to 240 of 255 in Heavyweight and 32 to 43 in Lime, 28 Dec 2026. The gate runs `combos` on the tab root of iOS 26.5, 27.0 and 27.2: up to iOS 26 WebKit sizes a text apart from its zoom, so the page's words under Larger Text are another case there, and no browser suite shows it. Run by hand it is `--only live,combos`: `combos` judges the chat on the messages `live` left, and alone on an empty chat it fails at every launch of it); `typing` (build 63:
a canary set as the key, the stand-in streaming: a long reply's words growing in
steps across frames, the probe's live fields and the page's `coachLive` pushes;
with every word out and the stream held from its end the live row whole; across
the landing frame the reply's mark within 1 pt and the offset moved only by what
the rows above it gained or lost (the conversation's change of height less what
came under the reply, within 1 pt), the landed reply the live one, on a chat of its
newest 26 messages (padded to 26 when shorter: below the page's cap); Stop ending the stand-in's request within about 1 s and
keeping the words as the reply cut short before "Stopped.", Try again replacing
them; a streamed tool round landing PLAN CHANGES in view, its thinking echo
unchanged; every chat request streamed with the canary as its key and no browser
header; then the same turns under a policy file with `screens.stream` "off": no
features, no live row, no `coachFetch`, no stream key at the stand-in, the same
stored messages; then the cap pass (round D, F3): the page sets the chat to its cap
of 60 messages, a long question and a long coach reply the oldest, and one streamed
turn of the same long reply: the question's push drops the first, the model that
lands the reply the second, and across that landing the reply's top must not move,
as above (before round D the offset stayed and the reply jumped up by the dropped
reply's height: 318.47 pt on 25 Nov, iOS 27.0), the chat still 60 messages with both
tall ones gone, and the rows above the reply at least 200 pt shorter in the model
that landed it (the pass measured the drop); then the burst pass (build 64, T4): a
reply taller than a screen whose words the stand-in writes in one chunk with its end
held 3 s (coach-stub's `oneChunk`): the live row shows it whole at once, across the
landing frame its mark holds as above, the page stores the stand-in's words exactly
and the native chat's landed row is that reply, and at the end of the conversation
it is no taller than a second launch's fresh layout of the same chat by more than
48 pt (`END_BLANK`: the dots' room the landing holds under the reply); each launch with its own canary (the
probe's key put back before each streamed launch ends), in no probe log, console output (simctl's
`--stdout`/`--stderr`, kept in `--out`'s `typing-console` folder: simctl writes
nothing into a folder under `$TMPDIR`; the paths must be absolute, as the launch
service opens them itself and refuses the whole launch of a relative one ("denied by
service delegate (SBMainWorkspace)"), so `Sim.launch` refuses one before simctl and
native-chat.py makes `--out` absolute, G-1), unified log line, container file but
WebKit's LocalStorage (CFNetwork's shared URL cache among them), or stand-in
record; and no request of the app at all in the shared URL cache
(`Library/Caches/app.kt.trainer/Cache.db`, read in every state its WAL holds), the
page's own included, before typing's launches or after them (round D, F2: build 63
makes a cache of no capacity the shared one at launch and removes the old one's
files; until then CapacitorHttp kept every request the page sent itself there, the
classic root's coach card, the other one-shots and every turn with typing replies
off, each with its `x-api-key` and body, and Disconnect never cleared them); an old
cache planted before the streamed launch (a Cache.db of CFNetwork's own schema with
one request in its main file and one only in its WAL, the `-shm`, a body under
`fsCachedData`, each holding a canary of its own) all gone after it: every file gone
or another in its place, that canary in no file under the Caches folder. Both fail on
a build before F2's fix); the app's Larger Text off keeping the empty composer at its
Large height;
`restore` in two launches, never a reload. It puts back what it changed in the
container and the phone's settings, after Ctrl-C or a SIGTERM too (a SIGTERM exits
143). No tool stops the simulator's cfprefsd any more (`tools/native-store.py`
moved to the daemon route on 3 Dec, after a stop in that day's gate on iOS 27.0
exited in 2 ms without writing and left the Native copy switch, `fp.store.off`,
off for every later scenario): after a stop of
`com.apple.cfprefsd.xpc.daemon` the phone's appearance no longer reaches apps until
SpringBoard starts again or the phone reboots (`simctl ui appearance dark` reads
back dark and every launch stays light), which is how the "phone dark" half of the
combos ran on a light phone until T21's review. The shell's copies are read and
written through the daemon instead, by `defaults` spawned with the app's data
container as its home, and held to the container's plist; a phone left in that
state by anything else fails each combo's appearance check, which names the
remedy. Every mark holds the app until its shot is on disk (`native-shell.py`'s go
files); a shot that left no file fails the run, and a scenario's older shots of the
root are removed before it runs (by name: test-native.sh's route shots share the
folder). Shots in `screenshots/out/native/` (`coach-chat-*`, `coach-home-*`,
`tabs-log-*`, `tabs-logday-*`, `tabs-logbody-*`, `tabs-logform-*`, `connect-*`, `keys-*`, `live-*`, `typing-*`, `textoff-*`; `classic-` in front on
the classic root). A run names the app it ran (its build, its page's stamp and
`fp-build.sh`'s fingerprint, the `app` of a build's `build-id.txt`).
`python3 tools/native-chat.py --self-test` holds the run's own judging without a
simulator: a missing, late or misnamed shot, a state that reports no
visibilitychange list, the bar's container unreported, a launch on another phone
appearance than its combo's, a band behind the status bar in made-up shots (lighter
or darker, a shade over the bound and under it, a shot or a screen width that
cannot be read), the three launches on the native Log's own routes (each run on a
made-up launch, right and with one thing wrong at a time), the keys scenario's photo
measured in made-up shots, which shots a scenario clears, the copies' keep and put-back, how
a run ends, and `typing`'s readers and its whole check list on a made-up run (right,
then with one fault at a time). `python3 tools/coach-stub.py --script
FILE` serves the stand-in on its own (one JSON line per request). A request whose
body has `"stream": true` (the native transport splices it in) is answered as the
API streams (R1's event order, fields and padding, chunk boundaries anywhere), with
per-turn knobs for the pace, silences with pings, a cut, an error event, a hang, a
429 before, a max_tokens cut inside a tool input (no `content_block_stop` for the
open block, as the API sends it, and its unstreamed twin), a fallback or a refusal
after output, the whole stream in one chunk (`oneChunk`, its end held under `holdEnd`); one without it is answered byte for byte as before streams.
`python3 tools/coach-stub.py --self-test` (no app) proves that against the file as
it was (a2cb2ec, through git) and reads every streamed shape back, the complete
ones reassembled by FPCore itself (`fpstream read` in
`~/Library/Caches/FPKit/r1/fpstream`, or the reader `--fpstream` or `FPSTREAM` names),
the max_tokens cut among them: FPCore closes its open tool block at message_stop
(F-A) and must make the message the stand-in meant, key order included (an fpstream
built before F-A reads it as incomplete and fails that case). The FPCore half is by
hand: `fpstream` is not in the repository (it is built there against a snapshot of
FPKit in `r1/snap`, so it reads FPCore as that snapshot has it: after a change to
FPCore's stream reader, refresh the snapshot and rebuild it). Without the reader, or
with `--no-fpcore`, the self-test says so in a banner at its start and its end, runs
none of the cases judged on FPCore's reads (none of them counted as passed), counts
the reads not made, and exits 3 when everything else passed (1 when a case failed),
never 0.

`python3 tools/launch-safety.py` (no simulator) reads every launch of the phone app
in `tools/`, `../test-native.sh`, the `*.sh` here and `../screenshots/` and fails
unless each passes `-fpOffline` or `-fpApiBase` for certain (so no tool run can reach
the real API through build 63's native transport); the few that cannot reach one
(build 59's drill, a probe launch's own running process brought back to the
foreground) are listed with their reason, and a stale row fails too. It also reads
`-fpOffline`'s fence (round C, O-1) out of FPHost's `StoreAttach.swift` and fails
without it: that Debug document-start script refuses every page fetch to an absolute
http(s) URL whose host is not the loopback (127.0.0.1 or localhost, any port; read by
URL parsing, so `127.0.0.1.example.com` and `localhost@example.com` are refused), as a
fetch is refused on a phone with no connection, so the page's own coach calls (the
morning card at boot, the one-shots) under a launch with `-fpOffline` and no
`-fpApiBase` never leave the Mac either (before the fence they reached
api.anthropic.com with the probe's key and came back 401). The script must sit inside
`#if DEBUG` with the GitHub Pages rule first, and with node it is run over a stand-in
fetch (nothing is sent): refused for the API, another host, those two spellings and
`[::1]`, let through for the loopback on any port, relative and `capacitor://` URLs
and a loopback Request. Each `-fpOffline` launch's row then says the page's own fetch
is fenced; build 59's drill (an old binary, no fence) is noted on every run, and a
launch with `-fpApiBase` alone is noted (its other fetches unfenced). Build 59's row
says why no request can leave (round D, C-3): the drill runs every launch of that
binary with no key in WebKit (`native-store.py`'s `webkit_take_key` takes `kt_apikey`
out of WebKit's file first and gives it back after the launch), build 59's page sends
a coach call only with a key, and the drill hook's own wrapper refuses its update
check; the row names `webkit_take_key`, and the launch fails unless its function calls
it for certain before it (a plain call at the body's top level, not under an `if`, not
after the launch). Only calls are read for a launch in a Python string: a docstring, a
bare string statement or a comment that says `simctl launch` launches nothing (L1).
It also fails unless `SharedURLCache.app.atLaunch()` is the first statement of
`didFinishLaunching` in `ios/App/App/AppDelegate.swift` (comments may come before it,
nothing else, not even a `#if`), and says what it read in its `atLaunch:` line.
`--self-test` holds the reader on made-up sources (the fence read back through Swift's
string rules, 2b6d6cd's Pages-only script, a prefix rule, `[::1]` let through, the rule
outside `#if DEBUG`, no block, the Pages rule not first; prose naming a launch; a
drill launch with its key removal, without it, under an `if`, after it; `atLaunch()`
first after comments, after another statement, under `#if DEBUG`, in a closure, on
another object, missing, second on one line, only in `willFinishLaunching`). CI runs
it, with `stream-fixtures.py --check`, in the Tool checks workflow
(`.github/workflows/tools.yml`) on every push that touches a file either reads.

## The probe's self-test and the Release strings check

```sh
DD=$(tests/tools/fp-build.sh selftest)    # the Debug app, built as 61 at least
python3 tests/tools/probe-selftest.py --phone <paired iPhone, iOS 26 or 27> --app "$DD"/Build/Products/Debug-iphonesimulator/App.app
tests/tools/release-strings.sh <Release App.app> <Debug App.app>                 # a Release `build`
tests/tools/release-strings.sh --archive <App.xcarchive> <Debug App.app>        # an archive (stripped; its dSYM read)
```

`tools/probe-selftest.py` proves FPUI's ShellProbe (`-fpShellProbe`) before the
shell scenarios lean on it (plan task T15, contract 15.3): one launch per step on
the tab root (`tapTab`, `retapTab`, `stray`, `waitTab`, `press {where: hub}`,
`navPop`, `back`, `edgeBack`, `waitCoach`, `type` and `nativeFocus` into the
composer and the key field, the App's `openURL`, `openURLOnActive`, `share` and
`sceneCycle` hooks, `-fpOpenURL`, `sceneDestroy`, `blockPage` with its confirming
`ping`, native Settings' `settings.press`, `.back` and `.retap`, native Progress'
`progress.press`, `.back`, `.close`, `.retap`, `.scroll` and `.wait`, the native Log's
`log.press`, `.back`, `.close`, `.retap`, `.wait` and, in its error form only (its success is never run for the Log), `.scroll` (build 67; the app's build number is read from `--app`'s Info.plist, and from 67 on the Log's launch fails where the tab is the page's, which before 67 passes as it did: a flag that did not offer the Log left every check of the native Log unrun; Settings' launch from build 65 and Progress' from build 66 are held the same way, where a verdict or a breaker the container had kept left that tab the page's, its native checks unrun and the launch passing; a Log that is the page's own has no model, and its report leaves `place` and `day` out, which the fields' check takes as right, the two coming together and a native Log saying both: until 28 Dec every step of such a launch failed on the two keys beside the one check that says why), and `watchTabs`), each event's fields and types and each step's error form (a tab that is not
one, a bar a sheet hides, the shell's confirm over the bar and the hub); setup's
chat (Cancel, no control named Back); the classic root a device switch pins
({kind: classic}, every tab-root step an error); every state's reports
(`shell.root`, each screen's `host`, `leftWindowAny`, `input`, `replaced`, a key
window, the page's tabs-mode fields, `settings`, `progress` and `log`: ids and kinds, for
Progress and the Log never a lift's name, a log's number or a day, for the Log's form its
kind, its fields' kinds and how many were typed in) and every event kind's fields (`funnel`,
`screenChanged` in contract 8.1's words, page messages with their receipt time,
`intent` records with no argument, `type`, `draft` and `share` with no field
beyond their own (lengths, never the words), `trovoOpen`, `ping`, `fellBack` in
contract 10.3's words); the share hook in build 62's layout on a build signed to run
locally (`FP_BUILD_SIGN=local`: the App Group's container): `pendingShare.json`
{v: 1, id, at, bytes, comment} and `pendingShare.jpg` as the runner reads them at
each step, `TrovoShare.getPendingShare({keep:true})` leaving both and answering the
id, a clear by another id leaving them, the page's read through `trovo://share`
keeping the photo and clearing the share by its id (both files gone), then build
61's layout (`layout: "61"`: the jpg, the words in the group's defaults) read and
deleted with no id, then the plugin's checks before each removal (build 62's review,
F-S3: a clear by the share's id once the runner renamed another photo over its photo
leaves that photo and answers `cleared: false`, build 61's read then taking it as an
unpaired photo; a clear whose removal fails, the runner having made the container
read-only, rejects (review round 2: the page's error path asks again) and leaves both
files, and the next clear takes them; the container is made writable again whatever the launch came to), and the
base64 slot (`legacy: true`); the shell's counters moving only where a step moves them; and a
canary (`sk-ant-test-` and 16 random characters) typed into the native key field
and saved by CONNECT, found in no probe log (each log read after the app ended),
and (build 63, where the key also rides in each coachFetch's headers) in no line of
the unified log since the run began (the app's processes and subsystem, info and
debug), no console output `typeKey`'s launch printed (`simctl --stdout/--stderr`)
and no file of the app's data container or App Group but WebKit's LocalStorage,
where `kt_apikey` lives by design (preferences, FPShell, FPStore, caches,
HTTPStorages, tmp: whole, or 12 of its characters in a row, as UTF-8, UTF-16LE or
UTF-16BE). `python3 tools/probe-selftest.py --self-test` holds those readers on
made-up files and logs, and the shared URL cache's readers that native-chat's
`typing` uses (strict since round D: a canary in a cached request fails whoever
sent it; every request in every state the WAL holds; no Cache.db, an empty one or
one with no request read as none, a file that is no database as unreadable; the
planted old cache, CFNetwork's schema with a request only in its WAL, read back,
and what of it is left named).
The page's coach calls go to a closed loopback port (`-fpApiBase`), so the canary
never leaves the Mac. A phone holding a key that is not the probe's fails the
`typeKey` launch, which then types nothing: remove the key first. The run keeps what
the container holds (never the key's value), the shell's folder and its UserDefaults
copies (`fp.shell.switches`, `fp.shell.breakers`, `fp.shell.counters`, `fp.policy`:
read and written through the simulator's cfprefsd, by `defaults` spawned with the
app's container as its home; the daemon is never stopped, see the section above),
turns a remembered decline of the tab bar
back on through About's Try again (the paired phones hold one for page build
20261012-2), and puts all of it back at the end, proven by one more launch that
reads it. It holds the paired simulators itself (`sim.lock`) unless its caller
does, and exits 1 naming every check that failed; `--no-install` runs only the app
the phone holds, which must be `--app` (else exit 2: install it first).
`tools/release-strings.sh` is RELEASE-STRINGS: each slice of a Release binary has
none of the Debug-only type names, long literals and members (by demangled symbol),
each first found in the same slice of the Debug build; and the two are tied together
(every Release slice carries build 61's shell types, both apps bundle the same page).
`--archive` reads the symbols from the archive's `dSYMs/App.app.dSYM` (its UUID
checked against the binary, slice by slice), since an archive's binary is stripped;
a simulator Debug build of the same commit will do (slices match by architecture).

## The plugin's stored calls (PLUGIN-CALLBACK)

```sh
tests/tools/plugin-callback/run.sh                        # the tree's TrovoShellPlugin.swift: exit 0
git show ac43789:ios/App/CapApp-SPM/Sources/CapApp-SPM/TrovoShellPlugin.swift > /tmp/plugin-ac43789.swift
tests/tools/plugin-callback/run.sh /tmp/plugin-ac43789.swift   # the plugin before N-R4's fix: exit 1, LEAK
```

`tools/plugin-callback/run.sh` (build 63 round C, C-N4; no simulator, about 20 s)
proves N-R4: coachFetch is a callback method, Capacitor stores a kept-alive call after
the plugin's method returns, and a final answer that releases the call before that
store leaves it stored (until the next navigation's reset). It compiles the tree's
real `ios/App/CapApp-SPM/Sources/CapApp-SPM/TrovoShellPlugin.swift` (or the file
given) with `main.swift` against `CapacitorStandIn.swift`, a module named Capacitor
that keeps `CapacitorBridge.handleJSCall`'s order (Capacitor 8.3.1,
`CapacitorBridge.swift` 507-536: on the serial `bridge` queue one block performs the
@objc method, then reads `keepAlive` and saves the call), for Mac Catalyst, into
`~/Library/Caches/FPKit/<checkout>/plugin-callback/<the file's hash>` (nothing built
lands in the tree). Eight cases (a refusal answered at once, no host, a host's error, a
refusal a main-queue turn later, live answers then a final with a late live after
it, a coachCancel right behind each fetch, and round D's two releases, F1: the host
ends each call with a `CancellationError`, at once or after one live answer with a
late live and a late done behind it) run under three timings of the main
thread around that block: `gap` (main runs between the `keepAlive` read and the
save: the race, every time), `before` (between the method and the read) and `none`
(as Capacitor runs). It passes when no call is stored after its final answer, each
call had one final answer after its live answers (kept with `save` true; a released
call none, its live answers only and nothing after the release), none was
rejected, and the host heard the calls in the page's order; a stored call is named
`LEAK`. The plugin before round D answers a release with a final "refused bad" (the
two release cases fail, `finals per call [1]`), and a release that does not wait for
Capacitor's store leaks 20 under `gap`. Before it builds, it reads the Capacitor the
app links: capacitor-swift-pm's version in the Xcode project's `Package.resolved`
(`ios/App/App.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/`) and the `exact:`
pin in `ios/App/CapApp-SPM/Package.swift`, and prints which version it checked.
capacitor-swift-pm ships Capacitor as a binary, so `handleJSCall` is read from the
source in `node_modules/@capacitor/ios` (`PLUGIN_CALLBACK_CAPACITOR` names another
folder to read), which must be that same version. It says loudly, at the start and
the end, when either file cannot be read or names no version, the two disagree, the
app's Capacitor is not 8.3.1 (the version the stand-in mirrors),
`node_modules/@capacitor/ios` is another version than the app's or has no readable
version, or its `handleJSCall` no longer performs, reads `keepAlive` and saves in
that order; a run that passed then exits 3. Exit 1: a case failed; 2: bad arguments
or the build failed. CI's iOS build job runs it on every push that touches `ios/` or
this folder (from build 64); run it by hand after a change to the plugin and before an
archive.

## The glass bar, read from the app's pixels

```sh
DD=$(tests/tools/fp-build.sh glass)       # the Debug app, built as 61 at least
python3 tests/tools/tab-glass.py --phone <an iPhone 17 Pro or Pro Max simulator, iOS 26 or 27> --app "$DD"/Build/Products/Debug-iphonesimulator/App.app
```

`tools/tab-glass.py` reads the selected Coach, Settings, Progress or Log tab under the native glass bar from
screenshots of the real app (plan task H9 fix-1, contract 6.1): the Coach tab's
WAITING ground (held for a launch by a staged page that never says hello), the
connect screen, the hub, the pushed chat with and without the page's toast, Coach
WEB (a policy file turning `screens.coachHome` off), and a round trip inside one
scene (the owner's Native Coach switch off and on again, as the page flips it):
Coach WEB over the hidden stack that still holds the hub, the hub again and the
chat pushed over it; the native Settings (build 65: its list, its Theme page
over it, and the list again after a visit); and the native Progress (build 66: its
main screen, Programme week over it, and the main screen again after a visit); and the native Log (build 67, on a
week of its own, today the one lift day: today with its Start floating over the bar, a rest day with no float, another
place with its float, the workout open in the tab, where the page's runner lies under the bar, and the native Log again
once that workout is finished; whether the float is on the glass is the iPhone's word (the height its own view measured for itself, null where the page has none, and a screen's last control, which names it), held against the page's model, in which the day's page must be found and whose place must be the one on the glass, and `--self-test` holds the
reading and the judging of these five states, on one recorded launch's readings with one field wrong at a time); all of it in each room and each phone
appearance, 212 checks. The Log's launch has the native workout switched off by a policy file; the native workout's own
(build 68) reads the Log and Progress with the workout small, its bar over the tab bar, and the Log again after it; the native
programme's (build 69) a page of it on Settings' stack, a day with exercises and one with none, each with its button over the
bar, and the list after Back. The selected
item must stand 3:1 at least (`--min`) against its capsule and against the platter,
and a shot is read only when the probe's state just before it shows the screen it
claims. iOS 26.x draws the glass from what a scroll view under the bar shows and in
the phone's style where none lies there, iOS 27 in the bar container's style (FPUI
`TabBarLook`). FPKit's test host draws no window, so `TabBarGroundTests` holds what
26.x reads (the stack's ground under every Coach screen, out of the view tree in
WEB) and this tool what it draws: with the ground taken away (H9's code) the run
fails on iOS 26.5, Lime on a light phone at 1.36:1 and Heavyweight on a dark phone
at 1.04:1 on WAITING, the chat and the chat under a toast (as the run stood before
the round trip), and with the ground not put back after WEB (a scratch change) on
the chat pushed after the round trip alone, at the same two numbers. The platter's
numbers cover the iPhone 17 Pro's bar (402 x 83 pt, the runs here) and the Pro
Max's (440 x 83 pt, read in frames of both paired phones); a bar of another size
ends the run with exit 2: measure its platter and add it to `PLATTERS`. The run
replaces the app and its data on the phone (never point it at a phone whose data is
wanted; `--no-install` runs the app the phone holds, which must be `--app`), puts
the phone's appearance back, holds the paired simulators itself (`sim.lock`) unless
its caller does, and writes the frames, `sheet.png` and `results.json` to `--out`
(default `screenshots/out/tab-glass/<runtime>`). Exit 1 names every failed check; 2
is bad arguments, an OS below 26, a bar with no numbers, another app under
`--no-install`, or no Pillow. The simulator gate (`tests/tools/sim-gate.sh`, The
gates) runs it on iOS 26.5 and 27.0: run that gate, or this tool on an iOS 26.5 and
an iOS 27.0 simulator, after a change to the tab root, the Coach stack, the native
Settings, the native Progress or the bar's look, and on the merged tree before an archive.

## The gates

```sh
tests/tools/fpkit-gate.sh                     # fast steps, then iOS 26.5, 27.0, 27.2 and 27.3
RUNTIMES=27.2 tests/tools/fpkit-gate.sh       # one runtime (none: the fast steps only)
tests/tools/fpkit-gate.sh --dry-run           # the phones, and what it would run
tests/tools/web-gate.sh                       # five modes and UTC, golden, the comparison
tests/tools/sim-gate.sh                       # the twelve simulator steps, one set at a time
STEPS=chat272t tests/tools/sim-gate.sh        # some steps (in the gate's order)
tests/tools/sim-gate.sh --dry-run             # the phones, and what it would run
tests/tools/sim-gate.sh --self-test           # its step rules on stub steps
python3 tests/tools/gate-read.py --self-test  # the reader's own test
```

`tools/fpkit-gate.sh` is the gate before every merge that touches FPKit. It runs CI's
three fast steps in the fpkit-ios job's order (each `.github/scripts/*-test.sh`,
`fpkit-lint.sh`, `fpkit-parts.sh check`; a failure fails the gate and the later steps
still run), builds FPKit for testing once (into
`~/Library/Caches/FPKit/<checkout>/dd-fpkit`), then runs the whole suite on an iPhone
17 Pro of iOS 26.5, 27.0, 27.2 and 27.3, one runtime at a time, as CI does
(`TEST_RUNNER_CI=true`, no parallel testing, 15 minutes a case, up to 20 when a case
asks). Before each runtime it shuts every simulator down and waits while the 1-minute
load is 8 or more (at most 15 minutes, then it says `NOT SETTLED` and starts anyway),
and it waits while another xcodebuild names that phone. A runtime passes when
xcodebuild exits 0 and its log has a passed case, no failed case and none past the
allowance. A runtime that fails with a `pmset` Sleep event in its test run's window
is named `cut by a sleep (the lid closed?)` and run once more (into
`test-<runtime>.rerun.log`, which decides it). The three take about 45 minutes (46
on 1 Dec). It holds `sim.lock` and
keeps the Mac awake for the whole run, reads back every file git names first
(iCloud's evicted files), puts Package.resolved back when it was unchanged at the
start, and writes each step's log, `build.log`, `test-<runtime>.log` and `run.log` to
`~/Library/Caches/FPKit/<checkout>/gates/fpkit/` (`GATE_OUT` names another folder).
`RUNTIMES` picks the runtimes (MAJOR.MINOR words; `none`, the fast steps only), and
`ONLY` adds xcodebuild words to each test run
(`ONLY=-only-testing:FPUITests/ShellBridgeTabsTests` reruns a part). A runtime with
no usable phone (no such runtime, or no iPhone 17 Pro on it that no watch is paired
with and whose name does not start with FP-wrist) is `NOT RUN` with a `needs:` line,
which names the runtime to install or the `xcrun simctl create` line that makes the
phone; the other runtimes still run. The last line is `FPKIT GATE PASS on <sha>`
(exit 0) only when every step and every runtime passed; a failure or a NOT RUN ends
`FPKIT GATE FAIL on <sha>` (exit 1), and `--dry-run`, which only picks the phones and
prints what it would run, exits 1 when a runtime would not run.

`tools/web-gate.sh` runs the whole web suite six times, two at a time: classic with
`STORE=shadow`, `FP_SHELL_INERT=1` with both together, `FP_SHELL_INERT=60` with
`TZ=UTC` (STORE, FP_SHELL_INERT and SHARD unset first), then `tests/golden/check.sh`.
Then it compares the runs: classic is the base, the other four modes must hold the
same cases with the same results in every spec (in any order; a self-shelled spec an
inert mode skipped is passed over), UTC the same number of cases and of FAILs, every
run must exit 0, and HEAD, every change to a tracked file and every untracked file
(each with a hash of its content) must be the same at the end as at the start, so an
edit while it runs voids it even on a tree that started changed (`the tree changed
while the gate ran`). A mode that fails with a `pmset` Sleep event in its own run's
window is named `cut by a sleep (the lid closed?)` and run once more, two at a time,
before golden (its first log kept as `web-<mode>.cut.log`; the second run decides).
It takes about 45 minutes (42 on 2 Dec), no lock (no simulator), and keeps the Mac
awake; its logs go to `~/Library/Caches/FPKit/<checkout>/gates/web/`. The last line
is `WEB GATE PASS on <sha>` (exit 0) only when golden passed and the modes agree,
else `WEB GATE FAIL on <sha>` (exit 1), after a `DIFFER <mode> <spec>` line for each
spec that differs.

`tools/sim-gate.sh` is the simulator gate, before an archive and after a change to
the native shell or the native chat. It runs twelve steps in this order whatever
order `STEPS` names them in (`STEPS` takes their tokens; an unknown one exits 2):
`native-shell` (`./tests/native-shell.sh --root both`, token `shell`; its modules,
native Settings' drills `set-*` and native Progress' `prg-*` among them, run inside it), `probe-26.5`
and `probe-27.0` (probe-selftest.py; `probe265`, `probe270`), `test-native`
(`./test-native.sh`; `native`), `glass-26.5` and `glass-27.0` (tab-glass.py;
`glass265`, `glass270`), `chat-27.0-tabs`, `chat-27.0-classic`, `chat-27.2-tabs` and
`chat-26.5-tabs` (native-chat.py `--only live,combos,typing` after the app is
installed; `chat270t`, `chat270c`, `chat272t`, `chat265t`), `chat-26.5-classic` (`--only
live,typing`; `chat265c`), and `native-store` last
(`./tests/native-store.sh --downgrade`; `store`), whose `[boot]` bound is
load-sensitive. The selftest app (`FP_BUILD_SIGN=local tests/tools/fp-build.sh
selftest`) is built once before the first probe step and the native app
(`tests/tools/fp-build.sh native`) once before the first glass or chat step; a failed
build fails only the steps that need it (`NOT RUN, build failed`). Before each step
it shuts every simulator down and waits while the 1-minute load is 8 or more (at most
15 minutes), and it holds `sim.lock` and `caffeinate -dims` for the whole run: on 30
Nov five simulators were booted at once on this 16 GB Mac (swap 14.5 of 15.4 GB) and
glass-27.0 failed in 52 minutes, then passed alone in 4. A closed lid sleeps the Mac
whatever caffeinate holds (2 Dec: the lid closed, and every failure of the night lay
inside a sleep), so a step that fails with a `pmset` Sleep event in its window is
named `cut by a sleep (the lid closed?)` and run once more (into `<step>.rerun.log`,
which decides it, never a third time), and a step that passes with one gets one line
saying so. Its phones are gate-read.py's (an iPhone 17 Pro of that runtime), never one
a watch is paired with: probe-selftest and native-chat need no watch, though their
docstrings say the paired iPhone; native-shell.sh, test-native.sh and native-store.sh
take their own paired simulators. A missing phone fails only its step (`NOT RUN,
needs: ...`). It takes about two hours and writes `<step>.log` and each tool's
`--out` folder to `~/Library/Caches/FPKit/<checkout>/gates/sim/`. The last line is
`SIM GATE PASS on <sha>: <p> of <n> steps passed; <k> cut by a sleep` (exit 0) only
when every step passed, else the same with `FAIL` (exit 1). `--dry-run` picks the
phones and prints what it would run (exit 0); `--self-test` holds the step rules on
stub steps over a made-up `pmset` log.

`tools/gate-read.py` is the gates' one reader: `sim RUNTIME TYPE` picks the phone
(the newest patch of that runtime, an available device of that type that no watch is
paired with and whose name does not start with FP-wrist, the first by name),
`modes DIR` makes the comparison above, and `slept FROM TO` lists the Sleep events of
`pmset -g log` in a window (only the event column counts, each line's time read with
its own offset). `python3 tests/tools/gate-read.py --self-test` holds the three on
made-up listings and logs (13 cases).
