# FPKit

The native half of Fitness Programmer's move from the Capacitor web view to SwiftUI, one screen at a time.
The approved plan for going native (decision.md, section 4 "Where the code lives") puts the native code in
this local Swift package. The page (`index.html`) stays the engine: it keeps every rule and every write
until each one is ported, and FPKit grows around it. Build 60 brings the first two pieces: a native copy of
the owner's data that follows WebKit and never writes it (FPStore, in shadow), and the native Coach chat.

**Status.** The package skeleton (plan task S1, package part) gave each target a placeholder,
`<Target>Module.swift`, naming the module (a ready category for its log lines under the app's
`app.kt.trainer` subsystem); later tasks add their files beside them. FPCore holds the shell contract,
the coach model and the rest of C4, and the policy file's state (S7). FPStore holds the native store
(plan task S2, see [FPStore](#fpstore-the-native-store) below). The App target links all four products
(the rest of S1, see [In the app](#in-the-app)). FPHost attaches the store to the app's web view, fetches
the policy file and serves Settings > About > Storage through the TrovoStore plugin (S5, S6, S7; see
[FPHost](#fphost-the-store-in-the-app) below): the app calls it from `AppDelegate.swift`, which also injects
`window.__FP_SHELL`. FPUI holds the SwiftUI Coach chat (C6, see [FPUI](#fpui-the-native-coach-chat)
below) and the shell's side of the screen bridge (C5, see [The screen bridge](#the-screen-bridge-in-the-app)
below): the TrovoShell plugin brings the page's messages to `ShellBridge`, `ScreenHost` puts the chat up over
the page on the page's own model, and `PageLink` carries the chat's intents back; the page side is in
`index.html` (C1-C3 and C5's take-over: `coachSend`, message ids and block models, `FPScreens`, the coach
model, inert without the flag and a TrovoShell plugin). The live chat (C7, see [The live chat](#the-live-chat-coachstore)
below): `CoachStore` keeps the page's models in order, echoes the owner's message until the page's own takes its place,
puts back what never reached the page, and keeps the composer across presents and launches; test-native.sh drove it in
build 60's app, a coach turn included, on a stand-in for the Messages API (build 61's code: below). The published
policy file has had `screens.coach` on since 2026-10-13 (after the owner checked build 60's store on the phone); a phone
takes it at its next policy fetch (a cold launch or a return to the foreground, at most every 15 minutes) and shows the
native chat from the next launch.

Build 61 adds the native tab bar and the native Coach tab. So far this package holds the shell's side and the models
both sides share: FPCore's pieces and the tabs and coach home models (see
[FPCore](#fpcore-the-contract-the-pieces-and-the-models)), the tab root (which the App target's SceneDelegate builds
around the page in code, see [In the app](#in-the-app)), the bridge's tabs half, the shell's short-section markers and
its tab bar switch (see [The screen bridge](#the-screen-bridge-in-the-app)); and the Coach tab's view and store (see
[The native Coach tab](#the-native-coach-tab-coachhomeview-and-coachhomestore)), which ScreenHost hosts at the Coach
stack's root from H10, so the page's `present coachHome` turns the Coach tab native. The published policy file has had
`screens.coachHome` and `screens.tabs` on since d4d5127 (2026-11-12). The simulator tools run a build of this tree
under both roots: tests/native-shell.sh's scenarios on the tab root (iOS 26.x and 27.x) and on the classic root (iOS
27.x), and test-native.sh's live chat on the tab root, where the chat is pushed in the Coach tab's stack (see
[tests/native-shell.sh](#testsnative-shellsh) and tests/README.md).

Build 63 adds typing replies: a native-chat turn's request goes through the shell, which streams it from the Messages API,
puts the stream back together as the JSON a non-streamed request returns (FPCore's `Stream/`, see
[Stream](#stream-build-63-a-streamed-answer-put-back-together)) and sends the reply's text as it grows; the page builds
the live reply with the finished reply's own builder and the chat draws it where it will land (the bridge's
`coachFetch`, `coachCancel` and `coachLive`, FPUI's `StreamTransport.swift`, CoachStore's live entry: see
[The screen bridge](#the-screen-bridge-in-the-app) and [The live chat](#the-live-chat-coachstore)). Stop ends the request
at once and keeps what was written; the confirm sheet in the shell's overlay window stands clear of the home indicator.
The web chat and every one-shot call keep the page's own one-piece fetch. `docs/notes/coach.md` (typing replies) holds the
page's half and the rules both sides keep.

Build 65 makes the Settings tab native: the page builds one list (`SettingsModel`: rows of ten kinds, and the pages
behind them), the iPhone draws it, and a press goes back as one of six `settings.*` intents. The page keeps every rule
and every write, and its own sheets still open, over the native list (see
[The native Settings](#the-native-settings-the-list-its-store-and-its-host)). `docs/notes/settings.md` holds
the page's half.

## Targets

| Target | Builds on | Runs on | Will hold (plan tasks) |
|---|---|---|---|
| FPCore | Foundation only | iOS, macOS | The shell contract and its negotiation, lone-surrogate mending, the coach model and its tokens, blocks, intents, the link state, breakers and crash-marker policy (C4); the policy file's state (S7); build 61's pieces (`ShellPieces`), the tabs model and the coach home model (H1-H3, N2); build 63's `Stream/` (the SSE decoder, the assembler, coachFetch's types, `StreamFeature`); build 65's `SettingsModel` |
| FPStore | FPCore, the system SQLite3 | iOS, macOS | KTStore: every `kt_*` value in exact UTF-16, the wire codec, the seven-rule reconcile (observe only in build 60), the journal, snaps and Put back (S2); the shadow facade `Resources/ktstore.js` (S3) |
| FPHost | FPCore, FPStore, WebKit | iOS only | StoreAttach and KTUIProxy (S5), crash markers, the policy fetch (S7), what Settings > About > Storage does and the shell flag (S6); the first frame's room (H9); build 63's `-fpOffline` fence and `SharedURLCache` (the shared URL cache of no capacity, set at launch) |
| FPUI | FPCore, SwiftUI, WebKit | iOS only | ShellBridge, ScreenHost, PageLink and the slide transition (C5), room themes, fonts and the Coach views (C6, C7); build 61's tab root, ScreenHost's stack mode, the bridge's tabs half, the shell's markers and switch (H4-H8), the Coach tab's view and store (N7, N8); build 63's stream transport, the bridge's three methods and the chat's live reply; build 65's `Settings/`, the Settings slot and `SettingsOverlays.swift` |

Test targets: FPCoreTests and FPStoreTests, run by `swift test` on the Mac; FPHostTests and FPUITests (iOS
only), run by `xcodebuild test` on an iOS simulator.

## Rules

- swift-tools-version 5.9, Swift 5 language mode. iOS 17 is the app's floor (`@Observable`, PhotosPicker);
  macOS 14 lets `swift test` run on the Mac.
- FPCore imports Foundation only. FPCoreTests reads its sources and fails on any other import, because
  the Mac compiler accepts WebKit, SwiftUI and SQLite3 there without complaint.
- FPHost and FPUI keep every source inside `#if os(iOS)`. On the Mac they build as empty modules, so
  `swift test` never compiles their code: use the iOS build below.
- FPStore keeps values as BLOBs of the page's UTF-16 code units, never TEXT (TEXT corrupts half an emoji).
  `kt_apikey` never enters the store.
- Each target has its own block in `Package.swift`. A branch changes only its own target's block.
- No test reaches a network (build 63): `ShellBridge.environment.coachTransport` defaults to `NoTransport`, which
  refuses `off`, and only the app installs the live one (`SuperoViewController.capacitorDidLoad`, in AppDelegate.swift);
  a test that streams injects a transport (`ScriptedTransport`), a session configuration whose `protocolClasses` holds
  `StreamStub` (never `URLProtocol.registerClass`; the stub fails a case on any request it was not scripted for), or
  talks to a socket server of its own on 127.0.0.1 (`LoopbackServer`; SharedURLCacheTests' `CacheLoopback`).
- Only the App target links FPKit. CapApp-SPM cannot depend on it (the Capacitor CLI rewrites its
  `Package.swift`), so the thin plugin classes there will reach FPKit through host protocols the App target
  sets.

## FPCore: the contract, the pieces and the models

What the shell and the page agree on, held as data both sides' tests read (`FPCoreModule.swift` lists every file).
`Tests/FPCoreTests/intents.json` lists contract v1's 56 intents (Swift to page, through `FPScreens.call`; the last twenty-five are build 65's six `settings.*`, the five `progress.*` of build 66, the seven `log.*` of build 67 and the seven `workout.*` of build 68) and the page's
17 TrovoShell messages (`messages`, in the plugin's order, with their args: build 61's 14, then build 63's `coachFetch`,
`coachCancel` and `coachLive`); IntentTests and ContractTests read it (ContractTests also reads TrovoShellPlugin.swift's
method table by `#filePath`: the 17 names in `PageMessage.methods`' order, `coachFetch` a callback, the rest promises),
and spec 122 holds TrovoShellPlugin's `pluginMethods`, the harness's `SHELL_METHODS['63']` (whose first 14 are
`SHELL_METHODS['61']`) and the page's `_FP_INTENTS` to it.

The native pieces (`ShellContract.binaryScreens`) are `coach` (the chat), `coachHome` (the native Coach tab), `settings`
(the native Settings tab, from build 65), `progress` (build 66), `log` (build 67), `workout` (build 68, a layer over the Log) and `tabs` (the native tab bar root), and they depend on each other. `ShellPieces` (`Pieces.swift`) is the one rule for
the gate at scene connect, every hello, every cascade inside a document and the status Settings > About shows: `tabs` is
on iff its own checks pass and the scene's root is a live tab root; `coachHome` iff its own checks pass, `tabs` is on
and `coach`'s own checks pass; `settings` iff its own checks pass and `tabs` is on, and nothing needs it; `progress` (build 66) and `log` (build 67) exactly as `settings` (`ShellTabs.overPage`), and none of the three needs another; `workout` (build 68, the open workout: a layer over the Log, `ShellTabs.layers`) iff its own checks pass and `log` is on, so whatever takes the Log takes it too, and nothing needs it; `coach` is joint with `coachHome` under a live tab root (the Coach tab's stack is its
only host there) and alone under a classic root (60's overlay); a piece off only because of another reports what it
`needs`. A hello under a live tab root whose answer leaves `tabs` out falls the scene back first; for `page` (the hello
left `tabs` out) and `policy` (its own checks no longer pass) the hello is then negotiated on the classic rule, so
`coach` alone may come back at once, and a version refusal (`refused`) is answered as the refusal. The page build
declines `tabs` for `page` and `refused` (and for `dismiss tabs`), and `coachHome` for a hello that names `tabs` without
it while it was on offer; `coach` and `settings` are never declined (every page before build 65's leaves `settings` out), and nothing is declined under a classic root or after the fallback.
`Fixtures/shell/negotiation.json` holds the rule as a table (resolve, hello, cascade and root-change rows), which
PiecesTests and LinkStateTests read, and `Fixtures/shell/bar.json` the bar's hidden state per selected tab, Coach mode
and sheets (RootTabControllerTests); spec 122 holds the page's mock (`tests/lib/harness.js` `MOCK_RULES`) to both. A
rule change edits the table first, then the Swift side, then the mock.

The page builds two more models, decoded as tolerantly as CoachModel (only `v` is required): `TabsModel` (contract 6.1),
what the bar wears (room, `paper`, the selected and idle colours, each tab's title and accessibility label; the bar's
order and glyphs are the shell's; compiled per-room defaults for the first frame), and `CoachHomeModel` (contract 6.2),
the Coach tab's root (the hub or the connect screen, `resume` for the shell's hold, meta, hero, the connect block, the
hub's groups of rows, the room's tokens with the hub's `home*` sizes; never the key). Their fixtures are in
`Fixtures/tabs` and `Fixtures/coachHome`: the page-built ones from `node tests/golden/dump-coach-home.js`, the hand-made
ones from `Tools/tabs-fixtures.js` and `Tools/coach-home-fixtures.js` (see `Tests/FPCoreTests/Fixtures/README.md`). The
hub's meta row as the page lays it out is `Fixtures/layout/meta-row.json`, from `node tests/golden/dump-meta-row.js` on
a Mac (checked byte for byte on darwin; on CI's Linux only the cases, the row's styles and its boxes, the row's flex
items among them, since the lines and tiles come from the text rasterizer). The label and the headline break where the
phone's web view does: `WebLineBreaks` (FPUI) gives WebKit's breakable positions (iOS 26.5's; on iOS 27 the curly
quotes and the guillemets take sides, as that runtime's WebKit gives them): a break after a hyphen ("STRENGTH-" over
"ENDURANCE") and at a space before a slash ("UPPER" over "/ LOWER"), never after a slash inside a name
("HYPERTROPHY/STRENGTH").

`CoachHomeModelTests` reads both kinds. Each page-built `Fixtures/coachHome` file (P6) is read as the page's whole
model, contract 6.2's keys in their JSON types (rev, boot, room, paper, dynTypeOn, route and resume as sent; meta, hero,
connect and groups key by key; the room's whole palette, every token its compiled one), and the nine scenarios against
the web's rules (route, meta, hero, the connect block, rows, Open Chat's sub and its count, "30+ exchanges" once the
history is at the page's cap of 60 messages (`hub-capped`, build 64's P4), the 65-character preview cut whole,
`resume` true in `hub-resume` alone). `tests/golden/check.sh` runs it, with CoachModelTests, BlocksTests and
TabsModelTests, after the page's own checks.

`CoachModelTests` holds every page-built `Fixtures/coach` file alike (N16): its palette (every ColorToken, satAccent
left out only where the accent stands in for it, its room's chat-model keys, each the compiled colour) and its scale
(type, space, radius, font). The decode budgets (`testSixtyMessagesDecodeQuickly` 0.25 s,
`CoachHomeModelTests.testA4KBModelDecodesQuickly` 16 ms) time the test thread's CPU time (`threadCPUSeconds`,
`clock_gettime(CLOCK_THREAD_CPUTIME_ID)`) with the 10x CI slack, so a loaded Mac's waits for a core do not fail them.

`SettingsModel` (build 65, `SettingsModel.swift`, whose header lists every key) is the native Settings tab: the list's
sections, the pages behind it, each row with its kind and that kind's fields, and `route`, a place the page asks for.
It is decoded as tolerantly as the others: only `v` is required, a field of the wrong type is as unset, an entry that is
not what its list holds is left out and counted (`skipped`), and a kind this build does not know keeps its title and
value and does nothing. `SettingsModel.kinds` is also what the shell flag names (`settings: {kinds}`, exactly when
`settings` is among its `screens`), so a new kind is added there, in the views and in `Fixtures/settings/kinds.json`.
The key, or a part of it, is in no field. The intents `settings.setKey` and `settings.restore` print their `secret` and
their `text` as `•••` (`Intent.unprinted`).

Its fixtures are in `Fixtures/settings`. All but `kinds.json` are the page's own: `node tests/golden/dump-settings.js`
builds seven models with `_settingsModel(rev)` in Chromium from the states of `tests/lib/settings-states.js`, with the clock, the
document's id, the page's build and the storage's sizes fixed; `--check` (run by `tests/golden/check.sh` and spec 137)
fails when the page builds others. `kinds.json` is written by hand and no page sends it: a row of every kind, a kind
nobody knows, wrong types, an entry that is no row. `SettingsModelTests` reads `kinds.json` value by value, and each
page-built file whole: every key it holds must be one the decoder reads, of its JSON type, and each decoded row said
again must be the row that was sent. The decoder takes a renamed key as unset without a word, so that case is what finds
one: a new key gets its place in the case's lists.

`WorkoutModel` (build 68, `WorkoutModel.swift`) is the open workout, whole at every change: the exercises with their
sets, `at` (the set to be done next and its two numbers), `rest`, `ask`, `offer`, the one big `button`, `say`, and at
the end the summary, a page of the Log's blocks with two of its own touches (`facts` that are `big`, `records`). It is
stricter than the others where nothing could stand: another version or state, no `id`, no exercise that can be read, no
button, a summary without its Done. All else is left out and named in `skipped`. What only the glass knows is
`WorkoutKept`: the numbers typed or stepped (`WorkoutFields`), each until the page puts others there (`at.n`, or another
set), sent only when touched; the exercise looked at while another is next; the answered question opened again; what the
page refused; and the page's wishes (`show`, `say`), followed once each and counted anew in every document. When only
the document is new and the exercise, the set and the unit are the same, the numbers on the glass stay and the page is
told them again (`Wish.tell`): it has started again from what was stored, and never heard of the last steps.
`WorkoutDesk.sheet` is the one sheet that stands over it, and `WorkoutFix` what stands on that of a set that is put
right. **`WorkoutDesk` decides every press**, and whoever holds the views only carries out its orders: which press
counts (two quick taps are one; what a press may have put under the finger rests 0.35 s, 0.9 s after one that takes
something away or answers for good, counted again from the change it made; the big button does another thing each time,
so it rests 0.9 s whenever its meaning changed or the rest it led back to is over; a row chosen in a "…" menu is a press
too, `Press.menu`, and rests the whole screen), what it asks of the page, the one nonce a set keeps until it is known to
be in, what an answer means, what the hand feels, the end of a rest told once. `WorkoutClock` gives a rest's digits,
words and share at a moment, and `PlateLine` the plates for the weight under the finger, which no message could follow.
Fixtures: `Fixtures/workout`, all the page's (`node tests/golden/dump-workout.js`): 28 workouts, each read whole and
written out again, and `plates.json`, the page's own line for every load a barbell shows.

`ProgrammeModel.swift` (build 69) holds what the page answers about the programme, one struct a read: `ProgrammePlan` (the
weeks, their days and exercises, each with its figures and its climb), `ProgrammeLift` (one exercise with its three numbers,
its questions and the sentence that says what a change will do), `ProgrammeChoice` (a list to choose from) and
`ProgrammeLog` (a filed workout, set by set, or the first set of an exercise that was left out). `ProgrammePlace` is a page's
key: `pg:plan`, `pg:plan:<week>/<day>`, `pg:log:<workout>`. **`ProgrammeDesk` is the logic of one such page, whatever draws
it**: what was read, what is open, what is typed, which press counts, what each asks, what an answer means. One read of a
kind is out at a time and what is typed meanwhile asks once more; one press is at work at a time, and one that nobody
answered keeps its number when it is made again, so it can never be done twice; an answer about something that was closed,
or that comes while another tab is in front, changes nothing; an exercise that was open and is gone by a change closes
without a word, since the change has its own words and its Undo. It hands back orders and never waits by itself.
`ProgrammeDesk.liftOnSheet` says whether an open exercise stands on the sheet or in its row's place. Pulled away by a finger
or by another tab (`Press.dragged`), what was typed for an exercise is kept by its key and stands there when it is opened
again; Cancel (`.close`) and a Save end it. Its tests walk at random over all of it, answers late, lost and out of order.
`ProgrammePlan.bars` makes the heights of the weeks' bars out of `heavy`, how heavy the day on the glass is in each week
beside its first (never out of sets and repetitions: those go down where the loads go up). `ProgrammeDrag` is the way of an
exercise that a finger takes to another place of its day: a superset is one place (`Day.places`), the others are passed
where they stood before, so that the way back is the way there; `Press.place` asks the page, and until its own order comes
the desk lays the move over the plan (`shownDay`), or takes it back when nothing came of it.
Fixtures: `Fixtures/programme`, all the page's (`node tests/golden/dump-programme.js`).

`ClimbPlot.swift` (build 69) places the picture of an exercise's weeks, for any width and for heights from 104 to 330 pt: the
working weeks a flight of stairs, one step a week, the lighter ones quiet treads low under it and outside the scale, so that
the climb has the whole room. While something is typed the flight as it was stays where the new one leaves it, with a band
between the two. At most three weights stand on it (the week under a finger, this week, the highest), each once. `week(at:)`
is the week a finger is on.

### Stream (build 63): a streamed answer put back together

`Sources/FPCore/Stream/` turns a streamed Messages API answer into exactly the JSON a non-streamed request returns, key
order and spellings included, and reads the page's three new calls. Pure: no I/O, no clock, no force unwrap or trap
(StreamFuzzTests). What the page gets must keep the loop's Sonnet rules: thinking blocks and their signatures echoed
unchanged, tool inputs as the API spelled them, no empty text block (an assistant turn holding one is a 400, as the
owner's recording run, R1, showed).

| File | Holds |
|---|---|
| `SSEDecoder.swift` | Server-sent events from bytes as they arrive (wire-rules B): lines end at LF, CRLF or a lone CR (a CR that ends a chunk waits for a LF), strict UTF-8 per whole line (never U+FFFD), one leading space dropped, `data` lines joined with `\n`, comments, `id` and `retry` ignored; at the end an event still waiting for its blank line is dropped, except a `message_stop` whose data is one (a lost last blank line must not fail a whole message) |
| `StreamAssembler.swift` | wire-rules C-H and N: message_start whole; blocks in index order; text and thinking joined as written; a signature replaced by its delta; a tool input buffered, read strictly at its stop and spliced as its deltas spelled it; redacted_thinking, fallback and unknown blocks whole; an unknown block or delta (or a delta that does not fit its block) and an unknown event whose data is a typed JSON object kept or ignored, never fatal, while an event (an unknown one included) whose data is not a typed JSON object ends the stream incomplete (wire-rules B8), as a protocol error does (a block out of order, a delta or stop for a block that is not open, a second message_start); message_delta overwrites only the usage counters it carries (cumulative, never added); complete only after `message_stop`, which closes every block still open (DESIGN section 8 F-A, the real API's max_tokens cut inside a tool input: the tool input through the repair under max_tokens or model_context_window_exceeded, a text block kept, an unsigned thinking block left out; `closed` counts them for the log); empty text blocks left out; `model` the last fallback block's `to.model`; D3's re-issues (`fallback-after-output`, decided as the block starts, and `refusal-after-output`: "output" is any block but a fallback or an empty text block, a thinking block included, F62 and F63); the live text (`texts`: the text blocks so far, never thinking, signatures or tool input) |
| `StreamReader.swift` | One response as its bytes arrive (`StreamOutcome`): as-is (any status but 200, or a JSON 200), a message, an error event (the status it stands for, its data as the body), a re-issue, or incomplete (also past 32 MiB); once the stream reached message_stop nothing read after it (a line that is not UTF-8 or too long, a body past 32 MiB) unmakes the message, and a decision already taken (an error event, D3) stands over a bad line after it in the same read (build 64, S1; F53b, F53c) |
| `StreamRules.swift` | `CoachStream`: `responseKind` (the media type before `;`, trimmed and lowercased: `application/json` and `+json` as-is; every other 200, a missing type included, a stream), the error event's status table (wire-rules F), `streamingBody` (`"stream":true,` after the body's first `{`; nil, refused `bad`, for a body that is not an object whose first member follows its `{`, or that has a top-level `stream`), `repairedToolInput` (a cut tool input made whole as jiter's partial mode makes it) |
| `StreamJSON.swift` | `RawJSON`: JSON kept as its source spelled it, so a spliced message carries the API's own bytes |
| `CoachFetch.swift` | `CoachHeaders` (names lowercased, every printed form `•••`, `forNativeRequest` without the browser's opt-in header); `CoachFetchRequest` (lenient, every field optional) and `validated()` to a `CoachFetchCall` or `bad`; `CoachFetchCode` (`off`, `url`, `stale`, `offline`, `bad`); `CoachFetchAnswer` (`live`, `done`, `fail`; `Reason` network, incomplete, timeout, idle, cancelled, refused, background; `handedHeaders` content-type, retry-after, request-id; every printed form is its `summary`, sizes only, never the reply's words); `urlRefusal` (the API's URL; in a Debug build only, inside `#if DEBUG`, the loopback's `/v1/messages` on any port, and `offline` for the API's URL under `-fpOffline`); `CoachLivePush` (every printed form its sizes, never `json`); `StreamFeature` (`minimumOS` 18; `Off` in its order `os`, `policy`, `crashes`, `unavailable`; the status entry, `canReset` for `crashes` only) |

Elsewhere in FPCore: `PageMessage`'s three cases (read leniently, never a throw: the handler validates), `ShellFlag.features`
(left out when empty, so every flag before 63's keeps its exact string), `CoachModel.liveId`, `Message(json:)` public
(the live entry decodes as a message), `CrashMarker.Piece.stream` (`stream@<page> shell <n>`), `ScreenStatus`'s
`features`, and intents.json's `{string}` arg type (coachFetch's headers).

The fixtures, `Tests/FPCoreTests/Fixtures/stream/*.json` (83; `Fixtures/README.md` has the row): F01-F63 with their
lettered variants and CT1-CT6 (78) come from `python3 ios/App/FPKit/Tools/stream-fixtures.py` (`--check` exits 1 on
drift; CI's Tool checks workflow runs it): add or change one there, never by hand. F62 and F63 (the fix wave, core-1)
hold D3's rule that a thinking block is output: a signed, stopped thinking block, then a fallback block (re-issued
`fallback-after-output`) or `stop_reason` refusal (`refusal-after-output`); with thinking not counted they pass through,
handing the page the declined model's signed thinking. `--check` also holds the five recorded fixtures to the SHA-256
pinned in the tool's `RECORDED` (core-5: one changed, missing or not pinned exits 1); a new recording updates `RECORDED`
in the same commit. The five `recorded-*` come only from `python3 -I
ios/App/FPKit/Tools/stream-recorded.py <the R1 folder>`, which reads the owner's recording run (kept outside the
repository) and nothing but its response, chunk and message files, replaces every message id, tool_use id and thinking
signature with a made-up value of the same length and alphabet, writes no header and checks its own reassembly against
the recorded message (13: against the non-streamed answer to the same request): never add a recorded file any other way.

Tests: `StreamTests.swift`: `StreamFixtureTests` (each fixture whole, a byte at a time, in its recorded chunks, split at
every single point while that reads at most 48 MiB, else 48 MiB / n points, and in 24 random chunkings, each to its
outcome; the recorded max_tokens cut as a message), `SSEDecoderTests`, `StreamRulesTests` (the media types, the error
table, the splice, the repair, RawJSON) and `StreamFuzzTests` (random bytes, broken fixtures, deep nesting);
`CoachFetchTests` (the 63 flag's canonical strings, which the harness's `CANONICAL_63` holds too, validation, no printed
form with the key or the body, the answers' and the live push's with the reply's words included, the URL rule, the answers' shapes, coachLive's entry, StreamFeature's order and status,
the marker line); `ContractTests` (17 methods and the plugin's table).

## FPUI: the native Coach chat

The SwiftUI chat (plan task C6), drawn from FPCore's `CoachModel` and sending FPCore's `Intent`s
through a `CoachHost` (C7's CoachStore fills it from the page link, its composer included; tests and previews from
fixtures, and then the chat keeps its own composer).
The page keeps every rule: it parses markdown and `%%` markers, builds every label, pill, chip and
PLAN CHANGES row, and decides what a message says; the views only draw the model. Nothing ever makes a
link from model text: runs go in verbatim with explicit faces, never through
`AttributedString(markdown:)`.

| File | Holds |
|---|---|
| `Theme/RoomTheme.swift` | The room a view draws in: the model's tokens as colours and faces, the room's flavour (paper or studio) for the few shapes the rooms draw differently, the text size and its factor |
| `Theme/Fonts.swift` | The faces in `Resources/Fonts` (made by `screenshots/live-activity/mkfonts.py`, set "chat"), registered at runtime; family + weight to a face, the system face for glyphs a face lacks (as the web's font stacks), WebKit's 14° synthetic italic, tabular figures |
| `Theme/Type.swift` | The text size: the system size clamped `.large...xxLarge` with the app's toggle on, `.large` off, and the web zoom's factor (1, 1.12, 1.24) every size scales by; CSS line boxes |
| `Coach/CoachChatView.swift` | The screen and `CoachHost`: header (the page's initial in it), the conversation (opens at its end, a short chat hugs the composer, a reply lands at its question, the owner's own Send, Stop, chip or Try again brings the end into view wherever the reader was, a reader at the end stays there when the keys come up; and a change of the scroll view's own height in a landing's update, the keys, the composer's lines or photo row, a turn of the phone, comes first (round F): `carry` takes the reader's place into the new height once (`carried`: a reader at the end has the end as last measured brought to the new bottom edge, the reply's mark moving with it; anyone else keeps the top edge), from the height's onChange, the measure laid out with that height or `land()`, whichever SwiftUI runs first, and `judge` (`measured`'s rules as one pure step) reads that measure, which can still show the old offset, against the carried place (`brought` counts the carry's own scroll as made, `ScrollWatch.bringsEnd`); where the landing's keep and the end cannot both hold (a reply landing at the cap as the keys come up for a reader at the end) the end wins, the reply moving by the keys' height alone, never by the row that went above it; never judge that measure on its raw offset (check E's F-A: round E's code left the end 300 pt under the composer) nor let the carry stop at the conversation's new end (its scroll to the end is followed by the reply's mark at its carried place; without it a PLAN CHANGES card landing under a long reply in the same update came into view past F-H)), composer (the host's draft when it keeps one, observed by the composer alone; `sendIntent`, the one builder of Send's `coach.send`), toast and confirm. Build 63: the reply being written (the host's `live`) and the rules that keep it still: `growth` (while a reply is in flight, and while the reply written in view is held after it lands: follow the end while the reply's mark is below the header, pin its start once it would pass it, never move a reader who scrolled; what lands under it, PLAN CHANGES or the newest chip, comes into view for a reader at the end as far as the reply's start stays at or under the header, F-H), `landing` (`.hold` for the reply that was live, `lastLive`, wherever the reader is: its mark, the reply's top, stays where it stood on screen whatever the landing model did to the rows above it, the page's cap of 60 dropping the oldest message, the earlier reply's PLAN CHANGES card moving to it, a day divider, F3; at the landing's own measure, the first that carries the landed model's key (`ChatScroll.key`, reported with the conversation's height, so a landing that moves nothing is measured too; `landingHold` decides), `keep` reads what changed above from the mark's place in the conversation, which no scroll changes, `keepAnchor` scrolls the mark back, and the growth rule judges only what came under the reply; a later change above the reply (an earlier card retired by Keep, Undo or Got it) or a scroll is the scroll view's, and the hold is never spent from `land()` or a dispatched block, whose order against that measure is not fixed; `.turn` for one whose words were taken back or never shown; `.end` for a note or a Stop and `.stay` for a reader who scrolled, as before), the room under that reply held from its landing until the conversation's next change (`ChatColumn`), so the dots going moves no word, and `ConversationAnchor` (iOS 18+: the scroll view's own size-change anchor only while idle, the chat's rule while a reply is in flight or has just landed; iOS 17 cannot split the roles and keeps `.defaultScrollAnchor(.bottom)`, one reason its flag offers no stream: `StreamFeature.minimumOS`) |
| `Coach/CoachStore.swift` | The live chat (C7): `CoachStore` and its `CoachComposerDraft`; see [The live chat](#the-live-chat-coachstore) |
| `Coach/CoachHeaderView.swift` | Back or Cancel, the avatar, the status eyebrow, title, WK/DAY and the model switch (spec 114's label and accessible name) |
| `Coach/CoachMessageViews.swift` | The column's parts in the web's order and rhythm: day dividers, seeds, the owner's bubble, replies, notes, Try again / Open Settings, tool pills, PLAN CHANGES, Thinking; what VoiceOver reads for a reply (`ReplySpeech`: one stop, its type first, a table cell by cell, metrics and the takeaway in words). Build 63: `ChatPart.tail` draws the reply being written by the finished reply's own view under `reply-<id>`, with its scroll mark (`ChatScrollKey`) and a bare Thinking (tools and dots, no second eyebrow) under it; `LiveTail` alone observes the live object, so a word that comes redraws the tail and never the messages; VoiceOver hears "Coach is replying", never the words as they come (the landed reply speaks once); `ChatColumn`, the conversation's rows laid out as a leading `VStack` lays them, the tail's among them, holding only the room from the reply's mark (`HeldFrom`) to the end, never the rows above it, and only under the look it was measured under (`ChatColumn.Under`: the room, the text size and its scale, the column's width; build 64: after a change of room or text size it records the new look's height at its first layout under it and holds that in place of the old look's until the conversation's next change) |
| `Coach/CoachBlockViews.swift` | md()'s blocks (paragraphs, lists with sub-items and numbered starts, headings, rules, tables in a horizontal scroller) and the `%%` sections (metric cards, the takeaway, chips), with the web's collapsing margins |
| `Coach/CoachInline.swift` | Runs to text: bold, italic and code to their faces, never a link |
| `Coach/CoachComposer.swift`, `Coach/CoachPhoto.swift` | One field that grows to four whole lines, then scrolls inside them, made anew whenever its face changes size (an empty one kept the line height it was made at); 44 pt photo button and Send (disabled with nothing to send, Stop while a reply is in flight); PhotosPicker, the photo prepared as spec 20 says (1568 px long edge, JPEG 0.82) |
| `Coach/CoachEmptyState.swift`, `Coach/CoachOverlays.swift`, `Coach/CoachLayout.swift` | The empty chat; forwarded toasts and confirms (build 63: `CoachConfirmSheet(bottomInset:)`, given the screen's bottom inset where it is drawn with no safe area, the shell's overlay window, ends its buttons max(inset, 16 px) + 8 px above the screen's edge, as the web's sheet sits, its background still running to the edge; nil, the chat's own confirm inside its safe area, 8 px as before); the flow and table layouts, `HeightCap` (the composer box: as tall as its draft up to four lines, never taller, where a frame with a max height grows to it), the page's icons, and `PressAreaButton` (a control drawn smaller than 44 pt, pressed as 44: the press shape goes inside the Button's label, never around the finished Button) |

FPUITests (`xcodebuild test` on an iOS simulator) read the coach fixtures from
`Tests/FPCoreTests/Fixtures/coach` in the source tree. `CoachRenderTests` renders every fixture, and
the variants it adds (`draft-4-lines`, `draft-6-lines`: a draft no fixture holds), in both rooms,
with the phone set to light and to dark (the two must be the same pixels: the chat wears its room,
not the phone's setting), on a 390 × 844 pt screen with a phone's safe areas. With
`TEST_RUNNER_FPUI_SHOTS=<dir>` it renders `.large`, `.xLarge` and `.xxLarge` and writes the PNGs there,
each whole conversation too (`TEST_RUNNER_FPUI_ONLY=a,b` limits it to some fixtures); without it,
`.large` only. Three of them (`heavyweight-chat`, `intake`, `empty`) render again over the 83 pt glass tab bar, as the
chat pushed in the Coach tab sits (build 61), the composer's bottom edge at least 8 pt above the bar (`-bar83.png`
beside the others). `Tools/chat-contact/run.sh <simulator UDID> <shots dir> <sheets dir>` adds the web
chat drawn for the same fixtures and variants by Playwright (`web-shots.js`, through `tests/lib/harness.js`, at
the web's zooms 1, 1.12 and 1.25) and builds one contact sheet per room, native beside web
(`sheet.py`). Use a simulator of your own, never the paired iPhone + Watch.

FPUITests alone (in this folder):

```sh
xcodebuild test -scheme FPKit-Package -destination 'platform=iOS Simulator,id=<UDID>' -only-testing:FPUITests
```

## The screen bridge in the app

Plan task C5 (decision.md sections 6 and 7): the shell's side of contract v1, in FPUI, with the thin TrovoShell plugin
in `ios/App/CapApp-SPM/Sources/CapApp-SPM/TrovoShellPlugin.swift` (calls hop to main and reach `ShellBridge` through
`ShellHostAdapter` in `AppDelegate.swift`, since CapApp-SPM cannot depend on FPKit). Build 61 (plan tasks H1-H9) adds the
tab root: the plugin's `selectTab`, `sheets` and `setSwitch` (14 methods, `intents.json`'s `messages`), the
RootTabController SceneDelegate builds around the page, ScreenHost's stack mode and the bridge's tabs half. Build 63 adds
typing replies: `coachFetch` (the plugin's one `CAPPluginReturnCallback` method), `coachCancel` and `coachLive` (17
methods), the stream transport and the chat's live reply. From build 66 fifteen of the seventeen come by a line of their
own (`PageLine`, below), all but `coachFetch` and `coachCancel`.

| File | Holds |
|---|---|
| `ShellBridge.swift` | `ShellBridge.shared`: bound to one web view (`install(webView:presenter:pageBuild:launch:)` from `capacitorDidLoad`, which decides the scene's root and answers the screens the page being served may present, for the flag: `ShellInstall`), with its LinkState (FPCore: the 15 s hello deadline in foreground time, negotiation, the 3-failure breaker, per piece from build 61, its held timeouts confirmed by a `ping` that ShellBridge sends: see Switches), PageLink and ScreenHost. The binding's chat store keeps the composer's words in the bridge's defaults (`fpDraft.coach`) and, from build 62, a photo picked in it in the bridge's folder (`FPShell/draft-photo`, `fpDraft.coachPhoto`): a scene's reconnect and a relaunch open on both (CoachStore). A document-start script posts `fpShell` at every main-frame document: the document before it is gone (its pending intents end unsent or unanswered and are never resent, its open confirm closes as stale; a screen it had up stays up). `hello` negotiates with ScreenGate for the hello's page build and names the screens still up from the document before (`up`, FPCore `HelloReply.takingOver`), which the page takes over; the shell then resyncs them (`shell.covered`, `coach.snapshot`). `bootDone` reaches the store breaker (FPHost `StoreAttach.bootDone`, through `environment`). The policy file's screen switches (FPHost `FPPolicy.changed`, through the App) take a screen down at once (`screens.off` "withdrawn"). Also `ShellWebView`, the app's WKWebView: it counts every time it leaves its window while the app is active (never by design), except during a scene's teardown (`ShellWebView.sceneEnding`, which SceneDelegate sets before it lets go of the window and the page and clears at the next connection); from H11 it also counts each such move in any app state (`leftWindowAny`, a move while the app is inactive or in the background included), in Release builds too, kept in the status's totals as `leftAny`. Build 61's tabs half (H7, H8): SceneDelegate's `ShellLaunch` lets `install` make the root a tab root iff `tabs` passes its own checks (the OS, the shell's switch, the policy, a crash verdict, the breaker, a decline), so the flag's `tabs` and the root agree, and `adopt(root:)` binds the RootTabController built for that decision (the link on the tab root's rule, ScreenHost's stack attached, the root's hooks to the page through weak captures; its log line names the selected tab, the Coach tab's mode and the root's first room). Hello's reply carries `tabs {selected, seq, bar}`, records the page build's declines and sets the Coach tab's mode (WEB when the reply leaves `coachHome` out; a WAITING tab's 3 s net). From build 62 every reply, refusals included, also carries `doc`, the document's number in its scene (FPCore `HelloReply.doc`: LinkState's `documentsSaidHello`, the count of this web view's documents, one scene connection's, that said hello, each boot once at its first hello, this one included, a new boot whose start went unseen too; a document that ended before its hello never counts, so the first to say hello is 1 whatever starts came before it: build 62's review, F-R1; a new web view's LinkState starts at 0; the notice line names it): the page reads a later document that finds none of the scene's marks in its sessionStorage, which a restart of WebKit's Networking process takes while the scene lives (tests/tools/shellscen/a_restart.py makes one on demand), and every document counted wrote its mark (`fp_seen`) before its hello. `selectTab` and `sheets` drive the root, `setSwitch` sets the shell's switch. `tabs.select` goes for the owner's taps, deep links and strays, never for a page selection, and `tabs.bar` for the shell's own bar changes; both are state, never resent: after a failed one the current selection or bar goes once the link is idle, with a new seq or rev, at most `restateLimit` (3) restates of a kind in a row, counted again from the page's next answer of that kind or the next document. A move into a web tab whose `tabs.select` no document answered is heard by VoiceOver after the next hello's answer has reached the page (`announceAfterHello`, the root's `pendingWebAnnounce`). The fallback, once per scene on the link's `fellBack` (a hello without `tabs`, `dismiss tabs`, no hello, a `tabs` trip, the policy, `setSwitch`): the root's half, ScreenHost out of the Coach tab's stack, `screens.off` for what the tab root's rule had negotiated (the chat's with the native composer's words, which leave it only on `took: true`), `shell.covered {on:false}` when the Coach tab covered the page, and a document-start script deleting the flag's `tabs` for the scene's later documents. `deepLink(_:)` is the one warm `trovo://` entry for both roots: under a live tab root it selects Log (`start`) or Coach (`share`) first; the URL is `_trovoOpen`'s argument, never script source. The native Coach tab (H10): `present coachHome` under a live tab root puts ScreenHost's home (N's hub or connect screen) at the Coach stack's root and turns the tab NATIVE, the root covering the page while Coach is selected (without a live tab root it is refused `not-presentable`); every `coachHome` model decodes as a CoachHomeModel inside `model coachHome@` (one that does not counts against `coachHome`), and a NATIVE tab's resync asks for `coachHome.snapshot`. While a probe runs (Debug), ShellBridge gives ShellProbe the funnel's runs, VoiceOver's screen changes, `_trovoOpen`'s return, the confirming pings and the page's messages at their answer, with the shell's receipt time. `ShellWebView` also hides its scroll view's top edge effect as it is made (`hideTopEdgeEffect`, both initializers, iOS 26+). From iOS 27.0 UIKit draws that effect behind the status bar (402 x 102 pt inside `WKScrollView`; on iOS 26.5 the view has no size), and on a dark phone it replays the scroll view's background, which Capacitor sets to `capacitor.config.json`'s paper in every room, over the page: the grey band over Lime's web tabs (+101 of 255 on the iOS 27.0 simulator, builds 60 and 61, both roots) and the light one under a Heavyweight sheet's scrim. No colour and no style: the web view's traits, the page's `prefers-color-scheme` and its keyboards stay the phone's (contract 6.1). The bottom effect stays the tab root's to hide (`RootTabController`); StackGround hides both of its own. Build 63's typing replies: `install` decides the flag's `features` (`ShellInstall.features`: `stream` on iOS 18+ with `environment.coachTransport` sending, the policy's `screens.stream` not off and no stream verdict for the pair; `streamOff`, which the status and every coachFetch read too). `pageCallback` takes the plugin's callback method (coachFetch) and never rejects: every answer a success, the last `final`, every failure a final `{t:'fail', reason:'refused', code}`, checked in this order (`bad` for another method, `stale` with no binding or from another web view, `bad` for a call that does not validate, `off` while typing replies are off, the policy read at every call, `stale` for a boot that is not the linked document's, `url` off the allowlist or `offline` under Debug `-fpOffline`, `bad` for an id in flight); a call that passes becomes a `StreamCall` in the binding's `attempts` (by boot and id) and goes to the transport, whose answers reach the page only while that attempt is open in the binding that started it. `coachCancel` cancels the linked boot's attempt by id (`{ok:true, known}`, then its final `cancelled`). `cancelAttempts` ends a boot's attempts unanswered at `documentGone`, and every attempt at a new document's start, at `detach` and at a new main-frame load asked of the web view (`newLoad`: `ShellWebView.willLoad`, told once per outside call before it hands `load`, `loadFileURL`, `loadHTMLString`, `load(_:mimeType:…)`, both `loadSimulatedRequest`s, `loadFileRequest`, `reload` or `reloadFromOrigin` to WebKit, never back/forward; Capacitor reloads after a WebContent's death, so the cancel comes at the death; only the attempts go then, nothing else of the link changes, and no private API or navigation delegate is touched), each releasing the attempt's stored plugin call unanswered (`StreamCall.release`: a `CancellationError` on the answer closure, which the plugin turns into a release once Capacitor has stored the call), so none outlives its attempt. `coachLive` answers `{ok:true}` first, then decodes and applies the entry inside `model coach` and the `stream` section, only the linked boot's and only while the chat is this document's; what does not read is dropped with a line at the first and every 200th (`liveDrops`) and counts against nothing. `reset` takes `stream` (and `coach` also clears a stream verdict; the line it logs says whether it cleared one and how typing replies stand for the next document, `streamResetLine`, the why in `describeStream`'s words), and `refreshFlagFeatures` adds a document-start script that sets or deletes the flag's `features` for the scene's later documents whenever that changes (a reset, a policy change naming `stream`) |
| `StreamTransport.swift` | Build 63: `CoachTransport` (what ShellBridge hands a call that passed: `start`, `cancel`, `sends`); `NoTransport`, the environment's default (sends nothing: no `features`, status why `unavailable`, every coachFetch refused `off`), so no test reaches a network unless it injects one; `URLStreamTransport.shared`, which `SuperoViewController.capacitorDidLoad` installs. Per attempt (`StreamAttempt`) one URLSession from the injected configuration's copy, made ephemeral (no URL cache, cookie or credential store) with `timeoutIntervalForRequest` = idle and the resource bound past the total, and one data task on the main queue: POST, the page's headers less the browser's opt-in, the page's body with `"stream":true,`; redirects declined (the 3xx is the answer); FPCore's StreamReader fed each chunk inside `mark` (the `stream` section); live answers at most every `liveEvery` (50 ms) and at each text block's stop, `texts: []` when taken back; D3's re-issue of the page's body as it is (`whole`), once; the total timer from the call (`timeout`), never restarted; `URLError.timedOut` is `idle`; at each of those ends (an error, the total timer, the background task's expiry) a stream that reached `message_stop` is handed on as its message, a 200 `done` (build 64, S1; the line says `message (after <reason>: <why>)`), never D3's re-issue; a background task per attempt whose expiry ends it `background`; the phone kept awake while any attempt is open and the app is active (build 64, `KeepAwake`, `.system` UIKit's `isIdleTimerDisabled`: turned on only when it was off, given back when no attempt is open, the app is not active or the page's link goes, and only while it still reads what this set; the workout's `navigator.wakeLock` is WebKit's own, apart from it); `away` (set when the app goes to the background during the attempt, or it began there; cleared only by a response or a non-empty chunk after the return) turns a `network`, `incomplete`, `idle` or `timeout` end into `background` (`awayReasons`); `Presence` (the app's state and the center UIKit's four application notifications come on, read where posted: tests inject their own) holds live answers while the app is not active and sends the newest at the return, or just before a reassembled message's final; one line per attempt through `logger` (id, status, bytes, ms, outcome, "repaired N, closed M", a re-issue's why) and nothing else |
| `PageLine.swift` | Page to Swift (build 66): the page's TrovoShell calls through a message handler of the shell's own (`fpShellLine`, answered as promises), never behind another plugin. Capacitor performs every plugin call, whichever plugin it is for, on ONE serial queue, so a plugin that waits for a system service holds back each call the page makes after it: on 24 Dec 2026, on a simulator, `LocalNotifications.cancel` waited 177 s for the notification service at a start, the models, questions and toasts of the native screens waited behind it, and Programme history opened in native Settings stood empty. `ShellBridge.lineScript` (`PageLine.script`), which `capacitorDidLoad` adds right AFTER it registered TrovoShell, points the plugin's methods at the handler, so no page knows of it; without the handler the plugin's own way is taken, and once the shell has let go of the web view a call is refused at once. `coachFetch` (a callback method) and `coachCancel` (which must never overtake its fetch) stay with the plugin. Each hello logs `shell: hello came by the page's own line`, which `tests/native-shell.sh`'s smoke scenario requires (only a launch of the app shows the order of the two scripts); `PageLineTests` hold the rest over a stand-in plugin that never answers |
| `PageLink.swift` | Swift to page: `window.FPScreens.call(name, args)` through `callAsyncJavaScript` in the page world, one intent at a time, first in first out, 2 s (5 s for a snapshot); every intent carries its document's boot, and a document that goes takes its intents with it (`documentGone`, never sent again). An error answer a page whose process just died also gives waits 0.8 s to show its document went before it counts. Tests only, beside `timeoutScale`: `inFlightName` and `timeOutInFlight(_:)` (the intent in the page times out now, as its timer would have); nothing in Sources calls them |
| `ScreenHost.swift` | Native screens over the page: `.overFullScreen` only (the web view never leaves its window: no `visibilitychange`, no leave and return path), one transition at a time (a dismissal right behind a present not yet started cancels both), the owner's Back and edge pan latched (the page hears `coach.back`; if it stays on the chat the screen goes up again), focus (the page's field blurred through `shell.covered` and editing ended before covering; the descriptor's `hasInitialFocus` is false), VoiceOver (the web view hidden while covered, the screen modal), `overrideUserInterfaceStyle` from the model's `paper` on every hosting controller and the toast window, the crash marker. The toast window (`ShellOverlay`): forwarded toasts 8 px under the chat's header (or the status bar), its strip only as tall as the toast; confirms over everything, the window key while one is open. The chat's `CoachStore` lives here, one per binding (C7): models go to it (`update`), the chat draws on it, its intents and their outcomes go through `Hooks.ask`, a document that goes reaches it (`forgetModels`). A presentation UIKit refuses without a word (another controller's delayed presentation: no completion and no presenting controller after 2 s) is not up: the page shows its own and the queue goes on. A toast still showing when the chat goes moves under the status bar. VoiceOver's escape on a screen goes back (Cancel during setup). The toast window follows a live change of the phone's text size. A hardware keyboard's Cmd+Return sends from the chat: the controller's own key command, ahead of the text view's Return (`CoachComposerDraft.sendAsked`, which the chat answers as its Send; the simulator's software keyboard drops modified keys, so a real key is a device check). Build 61's stack mode (H5): under a live tab root ShellBridge attaches the Coach tab's navigation stack (`attachStack`, the root's answers as a `StackState`), and the chat is pushed there, never presented: only while the Coach tab is NATIVE (`present coach` is refused `not-native` otherwise), never changing the selection, the bar left over it, animated only while Coach is selected, the tab not held and nothing presented over it; one push or pop at a time against UIKit's late and repeated `didShow` (out of the window an op is done once UIKit has taken it, after `settle`, a layout pass, ends a transition a tab switch cut); iOS 26's content pop off while attached, so the edge pan is the one interactive pop; at most one Coach-tab marker, for the screen on top while the app is active, Coach selected and the tab NATIVE. The native Coach tab's home (H10): one `CoachHomeStore` per binding (`home`, beside the chat's), its presses through `Hooks.ask` and its toast in the toast window, under the hub's meta row; `present("coachHome")` needs the stack and a model and puts ScreenHost's own controller of N's `CoachHomeRoot` (made once, reused; the first frame's room for its ground) at the stack's bottom through the root's `setHome`, the tab NATIVE, and the queue's next op waits a turn after that still change; `dismiss("coachHome")` turns the tab WEB, then takes a pushed chat off without animation. `coachHome` is up while that home is the bottom of a NATIVE stack (hello's `up` names it then), and a document going keeps its model only then; the Coach-tab marker and the toast's anchor follow the stack's top. `describe()`'s `screens` gives `coachHome` (`host: stack`, `presented`, `inWindow`, `route`, `rev`, `boot`) while it is up, never the key field's text, and its stack adds `homeRoute`, `homeRev`, `connecting`, `keyField` (`empty` or `typed`) and `homeGround`. The overlay stays for a classic root and after the fallback (`detachStack`). Build 63: `live(_:message:rev:boot:)` hands a coachLive entry to the chat's store (nothing else of the screen changes); `ShellOverlay` reads the screen's bottom inset (`homeInset`: the overlay window's own safe area, else, while it has none yet, that of a visible window of its scene as tall as the screen) at each layout and when `OverlayWindow` says its safe area moved, and passes it to the confirm sheet, since the window's hosting controller lays out with no safe area; `makeWindow` makes the window (the foreground scene's by default; tests make their own, the test host having no window scene), and `describe()` carries `bottomInset` |
| `SlideTransition.swift` | `ScreenSlideTransition` (SwiftUI has a `SlideTransition` of its own): the push-like slide in from the trailing edge with the page dimmed under it, out the same way, interactive from the leading edge; a cross-fade with Reduce Motion |
| `ShellProbe.swift` | Debug builds only: the shell scenarios' hands inside the app (`-fpShellProbe <steps>`: a JSON file in `Documents/fp-probe/` whose phase k runs once the process's k-th page has sent bootDone; one JSON line per event in `-fpShellProbeLog`), for tests/native-shell.sh, tests/tools/native-chat.py (test-native.sh) and tests/tools/probe-selftest.py: JavaScript in the page world, intents through the link, the owner's Back and edge pan, taps on the toast window, keys on the native composer, Send, presses on the chat's controls through their own accessibility actions (it turns the simulator's accessibility runtime on for them and back off when done), the conversation scrolled to its top or end, and the web view taken out of its window and back (the fault Settings > About counts). On the tab root (build 61, H11): `tapTab`/`retapTab` tap the bar item's control where a finger lands (`.touchUpInside` through `shouldSelect`, the item found by TabsModel's `a11y`, the control by the title it draws; a hidden bar, a finger that would land on the shell's confirm or outside the bar, or no funnel run of source `tap` after it is an error event, and nothing is tapped), `stray` (`selectedIndex` set behind the funnel: counted and redirected), `waitTab`, `navPop` (the Coach stack's finished pop through the latch), `press {label, where: hub}` (a control of the native hub or connect screen, only while the owner sees it, else an error event; with its match count), `type` (its length only; into the key field only while that field holds the keys, into the composer's draft when the composer does not) and `nativeFocus`; the App's hooks `openURL` and `openURLOnActive` (through the App delegate; an armed link opens in SceneDelegate's Debug `sceneWillEnterForeground`, before every foreground observer, where a real link lands), `share {comment, jpeg, layout, legacy}` (build 62's layout by default, `pendingShare.json` then `pendingShare.jpg`, its event naming the share's `id`; `layout: "61"` build 61's, the jpg with the words in the group's defaults; with no App Group container, as in an unsigned simulator build, an error event that writes nothing; `legacy: true` writes the base64 slot on purpose) and `sceneCycle` (StoreProbe's replay), and `sceneDestroy` (refused on an iPhone, `sceneDestroyRefused`, and the phase goes on). Every state carries `shell.root` (the root's `describe()`, or `{kind: classic}`), each screen's `host`, `leftWindow` and `leftWindowAny`, the page's tabs-mode fields, `input` (`kind`, `focused`, `hasText`, and `a11yLabel`, the label VoiceOver reads, after a press or a `state {a11y: true}`; never the text) and, after a `sceneCycle`, `replaced {by, webView, root, window}`; its events add `funnel` (the runs before the root was adopted logged once, `atAdopt`), `screenChanged`, `trovoOpen`, `ping` and `fellBack`, and the page's messages at their answer with `recvT` and `recvWall` (a refused one `pageRefused`). No event carries a step's text, the key field's text or an intent's argument. Build 63: a coachFetch is heard once, at its final answer, with its safe fields (id, boot, `bodyBytes`, `idleMs`, `totalMs`, the final's `t`, `reason`, `code`, `status`; never the headers or the body), coachCancel with `known`, coachLive with its boot, rev, `liveId` and `chars`, and a `newLoad {form, cancelled}` event at every load asked of the web view (the launch's first, then a reload after a kill, with the attempts it ended); every state's `shell.screens.coach.live` (CoachStore's `describeLive`, Debug-only and named in release-strings.sh) says which reply is being written, how long, at which rev, whether Stop froze it, `lastLiveID`, and where it stands (`markY`, `endGap`, `height`); `waitCoach` takes `live` (a reply whose words show) |
| `Tabs/RootTabController.swift` | The tab root (build 61, H4; iOS 26 and later): UIKit's glass tab bar over Log, Progress, Coach and Settings, with the one web view moved between the slots by one funnel (`select(_:source:)`: parked, selected without animation, placed, never out of the window; a selection set any other way is a stray, counted and redirected), the hold (a NATIVE Coach tab's home kept blank for a push on its way, until `releaseHold()` or 0.5 s), the bar's numbers (`h` 0 while hidden: a sheet open on a web tab, and for good after the fallback, as `Fixtures/shell/bar.json` has it; `predicted(screen:)` for the first frame), the Coach tab's modes per scene (WAITING, NATIVE, WEB; while Coach is selected and not WEB the web view waits hidden in the Coach slot), the fallback's UI half (`fallBack(why:at:)`: the bar hidden for good, the Coach tab WEB, editing ended first when the Coach stack hides, so no native field keeps the keys up over the page), VoiceOver's screen change for a run into a web tab once the page has drawn it (`announceWeb(seq:)`; `pendingWebAnnounce` names a run no document answered), the room's style on the bar's container (`paintBarContainer`, only while that container holds neither the web view nor a slot, its own style given back otherwise: iOS 27 draws the glass's content in the container's style) the table of native tabs over the page (`nativeTabs`: a row each with its slot, mode and quiet state: Settings, Progress from build 66, the Log from build 67) and the rules worked out in one place (build 65: `Rules`, see [The native Settings](#the-native-settings-the-list-its-store-and-its-host)), the web view's own ground in the room's colour (build 66: `applyWebGround`) and the rest after one of the page's sheets (`beginRest`), and `describe()` (the probe's `root` block: `firstRoom`, the bar with its `containerStyle`, the Coach stack, the funnel's runs). It sends nothing to the page: its `hooks` go through ShellBridge |
| `Tabs/TabSlots.swift` | The slots: `WebSlotController`, a plain full-bleed container (none in the app since the Log can be native; the tests' tables have fewer rows), `NativeSlotController` (build 65, a native tab's: the same while the tab is WEB; while it is NATIVE a `StackGround` and the native stack over the waiting web view, and in a visit the web view on top), and `CoachSlotController`, the Coach tab's: its `webArea`, where the web view waits hidden behind the stack or shows while the tab is WEB, above it the stack's `ground` (`StackGround`, H9 fix-1: a scroll view in the room's background that holds nothing, what iOS 26.x's glass bar reads under every Coach screen; in the view tree only while the stack shows, since hidden in it 26.x read it in the page's place in WEB) and above that `CoachNavigationController` (its system bar hidden, never presenting), rooted on the WAITING ground in the room's background. No slot pins the web view to the safe area or carries the room's style |
| `Tabs/NativeTabHost.swift` | What stands behind one native tab over the page (`NativeTabHost`: its store, stack and crash marker) and what the bridge reads of its model (`NativeTabModel`: rev, boot, room). ShellBridge makes one for every row of the root's table in one place (`tabHosts`), keeps them in `Binding.tabs` by the tab's id and speaks to them by that id alone: `SettingsHost`, and `BlockTabHost` for Progress and the Log |
| `Tabs/TabStack.swift` | What the native tabs' stacks share, from build 66: `TabStackController` (the stack under the system's own bar, back button and swipe; it and a store's `path`, `TabPages`, follow each other: a press, a route or a page that goes moves the stack, a back button, a finished swipe or the back button's menu moves the path; a swipe let go halfway changes nothing, and while a move is under way what the path asks waits for its end; `barLetsThrough`, Progress' only: the empty bar over a first screen takes every touch on a control beside its large title, so it takes none until the title stands in it or a page is open), `TabScreenController` (one screen and its title in the bar; the title's box is never of no size, `TabTitleBox`: iOS 26 leaves such a title out of the bar for good, and a page opened before its answer lost its name), `TabScroll` (what a screen's content passes under) and `TabAnchor` (where a scroll to a row or a block ends) |
| `Settings/`, `SettingsOverlays.swift` | Build 65's native Settings: see [The native Settings](#the-native-settings-the-list-its-store-and-its-host) |
| `Tabs/TabBarLook.swift` | What the bar wears (contract 6.1, D16): TabsModel's tint, idle colour, titles and accessibility labels (exactly `a11y`; before the first model the compiled defaults of the room read at launch) on UIKit's bar, with the shell's glyphs and order; the room's style (`paper`: light, else dark) on the bar, the Coach tab's navigation controller and the bar's container, never on the window, the root or a slot, so the web view's traits, its keyboards and the page's `prefers-color-scheme` stay the phone's. The glass differs by runtime: iOS 27 draws its content in the container's style, so the bar wears the room whatever lies under it; iOS 26.x reads what is drawn under the bar only where a scroll view lies under it (right over the room's own page and over the Coach stack's ground, flipped over content unlike the room: delta 16.3) and takes the phone's style where none does; `tests/tools/tab-glass.py` reads the selected Coach item's contrast on every Coach screen from the app's pixels (`tests/README.md`). On iOS 27.0 the glass bar draws unselected items in its own colour whatever `idle` says |
| `ShellMarkers.swift` | `SectionMarker` (build 61, H6; contract 10.2): the short-section crash markers, one file per kind in `Application Support/FPShell` beside build 60's `presenting.<screen>.marker`: `section.tabs.marker` (`tabs@<page> shell <n>`: the tab root's construction, each funnel run, each bar hide or show, the fallback) and `model.<screen>.marker` (`model <screen>@<page> shell <n>`: every model's decode and apply). A state byte, `1` inside a section and `0` outside, flipped by one `pwrite` each way on a descriptor kept open, as the store's marker is; nested sections hold it until the last one ends; `section.tabs.marker` is written whatever the app's state, `section.stream.marker` and `model.<screen>.marker` only for a section entered while the app is active (build 64, S2: a swipe-away or a background kill mid-reply turned typing replies, the chat, the Coach tab or the bar off). Build 60 never reads these files. Build 63 adds `section.stream.marker` (`stream@<page> shell <n>`): the stream transport's synchronous work and coachLive's decode and apply, never a network wait; a verdict turns typing replies off for the pair (61 and 62 list the file and read its line as nothing) |
| `ShellSwitches.swift` | The shell's own device switches (build 61, H6; contract 3.5): `tabs` alone, the native tab bar's, set by TrovoShell `setSwitch` (Settings > About > Native tab bar). `Application Support/FPShell/switches.json` (`{"tabs": false}`), written atomically and read first, with a copy in UserDefaults `fp.shell.switches` read only when the file does not: the copy is written first, and a file that could not be written while protected data is available is removed, so the next launch reads the copy. Off acts at once (the scene falls back, `switch`) and at every launch after; on from the next launch. The Native Coach chat's switch stays the page's `kt_native_off` |

**The breaker book and crash markers.** The screens' BreakerBook (the native breaker per screen and page build, and the
screens' crash verdicts) lives in the link, and every change goes through it (`editBook` for the markers found at launch
and the Debug clears); it is written to `Application Support/FPShell/breakers.json` (a copy in UserDefaults under
`fp.shell.breakers`, read only when the file does not) whenever the link says `bookChanged`. The store keeps its own
(`FPStore/breakers.json`). While a screen is up and the app active, `FPShell/presenting.<screen>.marker` holds
`presenting <screen>@<page build> shell <shell build>`; it goes when the screen goes and when the app stops being active
or enters the background (written again when it comes back with the screen up; a screen that goes up while the app is
away writes none, so a kill in the background is no crash), so only a death on screen leaves one. The next launch records the
verdict (that screen off for that shell and page build: the flag and every hello leave it out, so the page shows its web
screen; a new page or shell build is clean) and removes the file, so a marker acts once. Build 61 adds the short sections
(contract 10.2, `ShellMarkers.swift`), written whatever the app's state (from build 64 a `stream` or `model.<screen>` section entered while the app is not active writes none): `section.tabs.marker` around the tab root's
construction (inside SceneDelegate's build, to the end of its first layout pass) and its own sections, and
`model.<screen>.marker` around every model's decode and apply. A death inside one gives, at the next launch, the classic
root (`tabs`) or that piece off (`model`) for the (shell build, page build) pair; `-fpIgnoreMarker` covers these too. The
book also keeps each piece a page build declined (`declined`: a hello that left `tabs` out, a version refusal,
`dismiss tabs`, or `coachHome` left out beside `tabs`), and `breakers.json` keeps build 60's write rule: a failed write
leaves the older file in place. Build 63's `section.stream.marker` is read with the other sections at launch (so
`-fpIgnoreMarker` and the act-once rule apply): a death inside it gives the `stream` piece off for the pair (crash why
"the app closed while reading a reply as it was typed"), the flag's `features` empty and every coachFetch refused `off`;
a death in the transport's work leaves the native chat up, one in coachLive's decode and apply (inside `model coach` too)
turns the chat off with it.

**Switches.** The page's own (`FP_NATIVE`, Settings > About's `kt_native_off`), the policy file's `screens.coach`, a
crash verdict, the native breaker (no hello within 15 s of foreground time, or 3 failed intents or undecodable models in
a row). From build 61 an intent counts against its own piece (`coach.*`, `coachHome.*`, `settings.*`, `progress.*`, `log.*`, `tabs.*`: FPCore
`Intent.screen`) and the shell's own (`ping`, `shell.covered`, `confirm`, `toast.undo`, `screens.off`) against every
live piece, as a model counts against its screen. A timeout of `tabs.select`, `tabs.bar` or `shell.covered`
(`LinkState.heldOnTimeout`) is held: the link asks for a `ping` once it is idle (`pingWhenIdle`, which ShellBridge sends
at the end of the queue); any answer drops the holds uncounted (a busy page, not a broken one), the ping's failure
counts them and then itself, a ping that ends with no answer at all (`pingLost`) lets the next hold ask again, and a
document start drops them (D41). The shell keeps no device switch of its own in build 60. Build 61 adds the tab bar's
own (`ShellSwitches`, `FPShell/switches.json`: TrovoShell `setSwitch {screen: 'tabs', on}` from Settings > About >
Native tab bar; any other piece is refused `no-switch`), the policy file's `screens.coachHome` and `screens.tabs` (a
`tabs` off falls the scene back at once, a `coachHome` off turns the Coach tab WEB), the iOS 26 floor of `tabs` (`os`),
a page build's decline (`page`), the short sections' verdicts and the page's `FP_TABS`; a piece whose own checks pass
may still be off for another's (`needs`, FPCore's `ShellPieces`). Build 63's typing replies are a feature, not a screen
(`StreamFeature.off`, in this order): the iOS 18 floor (`os`), the policy file's `screens.stream` (read at every
coachFetch; a `policyChanged` naming `stream` withdraws no screen, only the flag's `features` for later documents),
a stream verdict (`crashes`) and no transport (`unavailable`); the page adds its own `FP_STREAM`, the native chat's
switches and its latch. Build 65's `settings` has the policy file's `screens.settings` (off gives the tab back to the page
at once), its crash verdict and breaker, and `needs` when `tabs` is off; the page adds `FP_SETTINGS` and its own device
switch, `kt_native_settings_off`.

**Settings > About says why** (decision.md section 6; section 11.9's counters). The flag names every screen the binary
has (`binary`), so the page keeps the Native Coach chat row whether the chat is on or off; TrovoShell `status` (FPCore
`ScreenStatus`) says, per screen, whether the next document may show it, whether this one does, and why not: `device`,
`policy`, `crash` (the verdict's words and time) or `breaker` (`no-hello` or `failures`, with the trip's detail). The row
reads "Off: the app closed with it open", "Paused: no hello", "Paused: calls kept failing" or "Off by the policy file", and
its sheet offers "Try the native chat again" where a verdict or a trip holds: TrovoShell `reset` clears the screen's crash
verdicts and its breaker record through the link's book (saved), for the next document; the one on screen keeps what it
negotiated. The sheet lists the shell's counters, kept across launches in UserDefaults `fp.shell.counters` (FPCore
`ShellCounters`) beside this launch's: the web view leaving its window while the app is active (ShellWebView), the page
going hidden while a native screen covers it and the app is in use (the page's TrovoShell `visibility`, sent on every
visibilitychange while covered; the shell counts a hidden page only while the app is active and only one that went hidden
after the app last became active, so leaving the app or a report that arrives on the way back is not counted), breaker
trips and crash markers. Before, the row needed a negotiated chat: it vanished exactly when the chat was off, and only the
Debug `-fpClearVerdicts` could clear a verdict. Build 61's status adds the reasons `os`, `page` and `needs` (with what the
piece needs), the root built at scene connect, the fallback (`fellBack {why, at}`), the shell's switches, the policy
file's last check (`status {refresh: true}`, About's "Check the switches now", fetches it first, at most once a minute)
and two counters, the strays (selections made outside the funnel) and `leftAny` (ShellWebView's moves out of its
window in any app state, H11; both 61 sheets list it as "Left its window in any state" (web 20261108-1)); `reset`
also forgets the piece's decline. Build 63's status adds `features: [{name: 'stream', on, why?, canReset}]` (why `os`,
`policy`, `crashes` or `unavailable`; `canReset` only for `crashes`), which About's Typing replies row reads (from build 64 `verdicts` lists a stream verdict too, so the SAFETY row counts it as held); `reset
{screen: 'stream'}` clears a stream verdict, `reset {screen: 'coach'}` (About's Try again for the Coach) clears one too,
both put the flag's `features` back for the scene's later documents, and under `os` or `unavailable` typing replies stay
off whatever a reset clears: its log line says whether it cleared a verdict and that they stay off, and why.

Debug launch arguments (besides FPHost's): `-fpSmoke` (after each hello a ping through the real link, logged as
`fp: ping ok v1`, subsystem `app.kt.trainer`), `-fpShellProbe <steps file>` with `-fpShellProbeLog <name>`; FPHost's
`-fpIgnoreMarker`, `-fpClearVerdicts` and `-fpClearBreaker` act on the screens' records too (the tools end the app with
`simctl terminate`, which can land with the chat up and leave a marker); from build 63 the bridge also reads FPHost's
`-fpOffline` (`ShellDebug.offline`): a coachFetch to the API's own URL is refused `offline`, so the page takes that
attempt down its own fetch (where a tool's `STUB_JS` answers or the fence refuses it), while one to `-fpApiBase`'s
loopback stand-in streams. From build 61 SceneDelegate reads, in a Debug
build only: `-fpOpenURL <url>`, one more connection URL for the process's first connection, parked for the page's boot
read as a cold `trovo://start` or `trovo://share` from the system is (`ShellFlagScript.Dev.openURL(arguments:)`: none
when the value is missing, empty or the next option, or has no scheme; a replayed connection gets none);
`-devTheme <room>` for the first frame's room when it names one of the page's rooms (`heavyweight`, `dark`; any other
value counts as none); and `-devNav <route>`'s head for the first frame's tab (`ShellTabs.firstTab`: Coach for a cold
`trovo://share`, `-fpOpenURL`'s included, else the route's head when it is Progress, Coach or Settings, else Log). The
policy starts at the process's first connection, before the gate decides the root (`FPPolicy.shared.start()` acts once
per process, so a replayed connection reads nothing new), and reads `-fpPolicyFile <path>` there whenever a fetch is due
(every launch with `-fpPolicyEvery 0`; a relative path is read from the app's home, its data container, and the file
wins over `-fpOffline` for the policy). A launch with a file naming `screens.tabs` off
(`{"v":1,"screens":{"tabs":"off"}}`) and `-fpPolicyEvery 0` gets the classic root; `-fpOffline` alone gives the compiled
defaults, every piece on, so the tab root on iOS 26+ unless the phone's own data turns `tabs` off (the shell's switch, a
verdict, a trip or a decline for the page build). FPHost's StoreProbe step `sceneCycle` replays a reconnect through the
App's `StoreProbe.sceneReplay` (SceneDelegate's own teardown, then its connection on the same window scene: a new
window, page and deep-link observer), its event naming the new root, `tabs` or `classic`.

Tests: `PageLinkTests` (a real WKWebView and a stand-in `FPScreens`: order, one at a time, the answers as the breaker
counts them, timeouts, a late answer dropped, nothing sent unlinked, a document that goes, a new document, an outcome
that asks again), `ScreenHostTests` (over a stand-in page in a window, with a stand-in for UIKit's presentation, which
never finishes in a test host without a window scene: `.overFullScreen`, the queue, the latch, the marker and the app's
activity, the confirm, the toast strip; the edge pan and the toast window need a window scene and are skipped without
one; from build 61 the `testStack...` cases, on a real UINavigationController as a tab of a UITabBarController in the
window with a stand-in StackState, each waiting on the queue going idle, never on a fixed time; from H10 the
`testHome...` cases: the home at the stack's bottom on a model, its dismiss before the chat's pop, the marker and the
toast's anchor following the top, a document going, the store emptied; and H10's
`testTheHomesPressesGoThroughAskAndItsToastToTheOverlay` and `testTheToastStripIsMeasuredOncePerToastAsTheAnchorMoves`:
the hub's presses and its toast, and the toast strip measured once per toast as the anchor moves) and `ShellBridgeTests`
(markers to verdicts once, hello and `up`, the resync, the policy's off, another web view's message refused; from build
61 the refusals' codes, the new messages with no tab root, the iOS 26 floor, held timeouts and their ping answered,
failed or lost, a section left open giving one verdict at the next launch, a model marker turning off its piece for its
pair only, `-fpIgnoreMarker` reporting the short sections and recording nothing, the last launch's section read before
this launch writes its own, the `tabs` section holding its marker while it runs, models and the resync's snapshot read
inside their markers, the switch file in the gate, a scene teardown that counts no fault, and from H11 a move of the
web view out of its window counted in any app state; from build 62 hello's `doc` on 60's list, counted by the documents
that said hello and never by a start that said none, build 62's review F-R1). Build 61's:
`RootTabControllerTests` (a real RootTabController on a real window, a RecordingWebView standing for the page: the
funnel never takes the web view out of the window, one funnel and its strays, focus, the bar against
`Fixtures/shell/bar.json`, the room on the bar and its container, the fallback, VoiceOver, the status bar, the hold, the
modes per scene and `describe()`, and from H11 each screen change naming the probe run it belongs to),
`ShellBridgeTabsTests` (ShellBridge with a live tab root built as SceneDelegate
builds it, over a stand-in page whose `FPScreens.call` answers as each case sets and keeps unanswered promises
reachable, since WebKit fails a call whose promise the page's garbage collector took: the root decision, `selectTab` and
its funnel, taps, re-taps and strays, `sheets`, `tabs.select` and `tabs.bar` as state, deep links,
covered, the teardown that frees the root and the web view, VoiceOver after the page's answer, a busy page
against a dead one; then hello with `tabs` and the declines, the fallback and each of its triggers, the Coach tab's
modes, the switch, the status, the composer's words handed over, `status {refresh}`; from H11 the probe's relays (each
screen change heard under its run, and a mode change or the fallback under none, a page message logged at its answer,
`tapTab` tapping only a bar a finger can reach, `sceneDestroy` holding what the scene held unless UIKit refuses, the
hub press an error unless the owner sees the hub, and under the shell's confirm); from H10 `present` and `dismiss` of
`coachHome` (the tab NATIVE on the store's model, WEB again with the pushed chat taken off), a reload keeping the
native tab on its last model until the snapshot, three undecodable hub models tripping `coachHome` and the chat with
it, the newest hub model's `resume` holding a tap into the native Coach tab, the chat going over the hub and coming
back with the marker and the anchor, the page's one pass putting the hub up and pushing the chat over it (from a web
tab too), a key typed into the connect screen's field in no part of `describe()`, the hub's ground in the first
frame's room, the hub's model and its snapshot applied inside their section, the drop and the teardown emptying the
home's store; from build 62 hello's `doc` per scene connection, on both roots and on a refusal (test 47), counted by the
documents that said hello, never by a start that said none, a second scene starting at 1 again (test 48)), `ShellProbeTests`
(Debug, H11: `tapTab` finding the control by the item's label and the title it draws and tapping nothing a finger
could not reach or under the shell's confirm, the hub pressed only while the owner sees it, `type` into the key field
only while it holds the keys and never into a draft, the input report naming its kind and never its text, the page state
script's tabs-mode fields, the accessibility search counting each element once) and `ShellMarkersTests` (the
section markers' state byte across a process that dies inside a section, the switch file read before its UserDefaults
copy). Build 63's: `StreamTransportTests` (URLStreamTransport over `StreamStub`, a URLProtocol stand-in injected through
the configuration's `protocolClasses` that fails a case on any request it was not scripted for, and over
`LoopbackServer`, a socket server on 127.0.0.1 inside the test file, for what only a real connection shows: the words
coming as written and a cancel closing the connection, the redirect declined with no request at its target; a stream
live then landing as the non-streamed message, non-200 and JSON 200 handed as they came, a cancel at once with nothing
after, the total and idle timers on short injected values, D3's re-issue (one total timer through it: the attempt ends
`timeout` at the total from its start, not from the re-issue; the stream stopped before its re-issue goes, not at the
attempt's end), coalescing (no two live answers closer than `liveEvery` but a text block's stop; a text that came too soon
after one, with nothing after it, brought by the trailing timer alone), each attempt's session keeping nothing whatever
configuration it is given (no URL cache, cookie store or credential store, no cookies, every request from the network), an error event (under both of the
loader's timings: the words before it shown, then taken back; or the whole stream in one read, nothing shown) and a cut
stream,
the background task's expiry before and after a response, a failure, bytes and the total timer after time in the
background, live answers held while the app is not active; from build 64 a stream that reached message_stop landing as
its message, never taken back or re-issued, after a lost connection (the app away too), the total timer or the background
task's expiry, and a refusal after output still `incomplete` there (S1); the phone kept awake while an attempt is open and
the app is active, given back when none is open or the app is not active, and only while it still reads what the
transport set (S5); no key in any logger line; its timing bounds, and the delays and timers under a second its cases
race, take CI's slack as `ScreenHostTests`' do (10 when the test process has `CI`, which `tests/tools/fpkit-gate.sh`
sets as CI does: only a run by hand without `TEST_RUNNER_CI` holds the written bounds, and it is owed after a change
to the transport's cancel or timers), and its cancel case polls for the stub's stop, prints what the stop took in
every run that saw one (`StreamTransportTests: the stub's stopLoading came N s after the cancel`, in the test log
only) and fails with that time past the bound (0.25 s, 2.5 s with `CI`: a stop late by less passes there) or saying
that none came in 3 s times the slack), `StreamBridgeTests` (ShellBridge
over `ScriptedTransport`: the flag's `features` from the transport, the policy, a verdict and the iOS 18 floor, the
stream marker's verdict for its pair, `reset` and the Coach's Try again clearing it, the section holding its marker,
the policy dropping and restoring the flag's `features` for later documents, every refusal a final success that starts
nothing, answers in order with the final closing the attempt, coachCancel, a document that goes, the policy read at
every call while an open attempt runs to its end, a slow page tripping nothing, coachLive only from the linked document
inside the stream section and only with the native chat, a new page asked of the web view ending the attempts at once
and answering nothing (two open at once too: both ended and released, counted 2), every cancel releasing the stored call, the shell's lines for typing replies' state and each
reset; from build 64 the idle timer given back when the page's link goes, a document gone or the scene's end (S5)), `ShellWebViewLoadTests` (every load form told once before WebKit takes it and WebKit's own answer returned, a
form WebKit reaches through another told once, back and forward never, a reload of a view that never loaded answered as
WebKit answers it) and the confirm sheet's case in `ScreenHostTests`
(`testTheShellsConfirmSheetSitsAboveTheHomeIndicator`, through ShellOverlay's own layout with `makeWindow`'s test
window: insets 34, 21 and 10). The live chat's are under [The live chat](#the-live-chat-coachstore). The Coach tab's
own are under [The native Coach tab](#the-native-coach-tab-coachhomeview-and-coachhomestore). In the real app,
`tests/native-shell.sh`, and the plugin's stored-call rule in `tests/tools/plugin-callback/run.sh` (a final answer, or a
call the shell released unanswered, let go only after Capacitor stored it; no simulator: the tree's
TrovoShellPlugin.swift against a stand-in of Capacitor 8.3.1's `handleJSCall`; CapApp-SPM has no test target and FPKit
cannot reach it).

### tests/native-shell.sh

The screen bridge and build 61's tab root in the real app on the real page, scenario by scenario through `ShellProbe`
and `tests/tools/native-shell.py` (plan tasks C5 and T16). The tab root runs on the first paired iPhone + Watch of iOS
26.x and of 27.x, the classic root on iOS 27.x only (`--root tabs|classic|both`, both by default; `--os`, `--phone`):
the classic pass stages an offs policy file and launches with `-fpPolicyFile` and `-fpPolicyEvery 0`, which is build
60's look on build 61's binary. Each pass replaces the app's data (the app uninstalled and installed, delta 16.7), seeds
its own key, programme and conversation, and checks the root its launches build before any scenario runs.

Build 60's nine scenarios and `teardown` run under both roots: `smoke` (`-fpSmoke`'s ping, the root the launch built,
hello, the flag's bar, About's rows, the share hook's files), `chat` (classic: presented `.overFullScreen` over the page;
tab root: pushed on the NATIVE Coach tab's stack; a message sent and answered, the model switch, a forwarded confirm and
an Undo toast, the screen marker, Back, and the rooms' appearance: Lime dark on a light phone, Heavyweight light on a
dark one, the phone's appearance proven from the page's `prefers-color-scheme`, and on the tab root the bar as drawn),
`focus` (a focused web field, then the chat up and down by the page, Back and the edge pan or `navPop`: no keyboard
comes back and the document is not scrolled), `wckill` (WebContent killed with the chat up: taken over and resynced on
the new boot, the Coach tab NATIVE throughout, nothing resent, the open confirm stale, the scene's sessionStorage marks
kept), `marker` (a planted crash marker
brings back the web Coach once; on the tab root the hub's marker too), `policy` (`screens.coach` off at once; on the tab
root `screens.coachHome` too), `breaker` (three timeouts turn it off for the page build), `counters` (the web view out
of its window; on the tab root a stray selection), `inactive` (no marker while the app is away) and `teardown` (the
scene torn down and connected again with the chat up: the web view, the root and the window it held all let go). Then
every module of `tests/tools/shellscen/*.py`, by rank; a row marked `{'roots': 'tabs'}` or `'classic'` runs on that
root's passes only: `a_restart.py`'s `wckill-log`, `wckill-net` and `wckill-crash` (build 62's restart flag: the
WebContent killed, or WebKit's Networking process ended with it through ShellProbe's Debug-only `killNetwork` or killed
from the host with SIGKILL as jetsam does, either of which takes every key of the scene's sessionStorage while the scene
lives; hello's `doc` 1 then 2, and the page's blind boot), and `b_stream.py`'s (build 63, both roots): `wckill-stream`
(`coach-stub.py` streaming a long reply through `-fpApiBase`, the WebContent killed while the chat draws it: the
stand-in sees the stream closed within 2 s of the kill, nothing sent again, the live text gone; then a second question
streams from the new boot, its coachFetch answered `done` through the real plugin, and lands; the probe's `newLoad`
reload after the kill cancelled the one attempt no later than the next document's start, and the close's detail gives
the reload, the close and the next document in seconds from the kill), and `c_stall.py`'s `wckill-stall` (both roots: the same launch with
every WebContent process of the simulator held stopped from the kill for 8 s, so the next document cannot start sooner
and the 2 s bound measures the shell's cancel at the death alone, not the WebContent's restart; it fails on a binary
that waits for the next document). Under a binary whose status
lists features, `marker` adds the stream round: `section.stream.marker` left at 1 gives one verdict for the pair, the
native chat still up, About's Typing replies row "Off: the app closed while a reply was typing out" and Try typing
replies again. The base `chat` and `wckill` keep the page's own stub (`STUB_JS`): their launches pass `-fpOffline` and no
`-fpApiBase`, so the transport refuses the API's URL `offline` and the page's own fetch reaches the stub.

Each mark holds the app until its shot is on disk (the page waits for a go file the runner writes once the screenshot
has returned), so a loaded Mac cannot shoot the next step. Shots land in `screenshots/out/native-shell/` as
`<runtime>-<root>-<scenario>-...png`: look at them. `python3 tests/tools/native-shell.py --self-test` runs the tool's
own cases with no simulator. tests/README.md, "The native screens on a simulator", lists every check.

## The live chat: CoachStore

Plan task C7 (`Sources/FPUI/Coach/CoachStore.swift`): what the native chat draws and where its taps go, between the page's
models and the owner's hands. ScreenHost keeps one per web view binding, so it outlives every presentation of the chat.

- **Models in order.** Within a document a model replaces the one drawn only when its `rev` is newer; an older or equal
  rev is stale and ignored (LinkState drops most of them first, but a snapshot's answer and a push can cross). A model of
  another document (the resync after a reload or a WebContent restart) replaces it whatever its rev. While the chat is up
  across a reload it keeps drawing the old document's model until the new one's arrives; down, the model goes with its
  document, so the chat never opens on a gone document's model.
- **The optimistic echo.** Send (and an empty chat's suggestion) shows the owner's message at once as their bubble,
  keyed by the send's nonce, over a day divider where the page would put one (`display`: the page's model with the
  messages on their way after its own). It gives way to the page's message when a model holds it: by the message id
  `coach.send` answers with, or, when the page's push overtakes that answer (pushes go through the plugin's queue), by a
  message of the owner's with the same words or photo said at or after the send. Never resent: a send the page refuses
  (`busy`, a reply in flight) or that never reached it (nothing linked) goes back in the composer at once, in front of
  anything typed since, with a toast in the room's error style ("Couldn't send that: your message is back in the box");
  one with no answer to rely on (a timeout, a broken bridge, its document gone) waits for the page's next model (the
  next document's, or the same document's 1.5 s on) and goes back only if that model does not hold it, or after 8 s with
  no word at all; one the page took but no model shows after 5 s (Clear chat) goes quietly. A send still being asked
  waits for its answer whatever models come meanwhile (one made right after a reload reaches the new page after the
  shell's resync snapshot, whose model cannot hold it yet). The scene going puts everything still on its way back in the
  composer, without a toast, but a message the page took (`.sent`, waiting for the model that holds it), which goes with
  its words and pick (build 62's review, F-S4): the next launch never offers it to send again.
- **The composer** (`CoachComposerDraft`) is the store's: the owner's words survive the chat going down and up again and a
  relaunch (UserDefaults `fpDraft.coach`, removed when the box is empty), and from build 62 so does a photo they picked,
  for 24 h (as long as the page keeps a photo): its prepared bytes in the binding's folder (`FPShell/draft-photo`, written
  atomically and kept out of the device's backups) and its media type, size, byte count and time under
  `fpDraft.coachPhoto`, written as it is picked (the file, then the key) and removed as it leaves (the key, then the file).
  Send and Remove take it, a send that comes back (refused, nothing linked, never arrived) writes it again, and the
  binding's teardown keeps the pick of a message still on its way (not one the page took), so a relaunch or a scene's
  reconnect opens on it. The
  next composer drops a file and key that do not agree (an end between the two writes), a pick 24 h old or dated more than
  a minute ahead of the clock, and bytes no preview comes from; a write that fails leaves nothing, so an older pick never
  comes back in a newer one's place. With no folder (or no defaults) the photo lives in memory only. A pick is never
  handed over to the web chat (`screens.off` carries words only). A pick brought back from an earlier launch that nothing
  in this binding has touched (`keptPickWaiting`) gives way to the first model that carries a page photo (a share opened
  the chat): `apply` drops it with its file and key, one line in the store's events, and the page's photo shows and goes
  with Send (`usePending`), as in build 61, whose pick never outlived a launch (build 62's review, F-S1). A pick made in
  this binding (a pick, or any change to the kept one: a new pick, Send, Remove, a send put back) keeps the two slots over
  the page's pending photo (the pick wins the preview and the send; the pending photo shows again after it).
  Only the composer observes it, so typing never repaints the conversation. The page's own draft (Build day's question,
  a shared photo's comment) goes in once per nonce, filling the box as the web composer fills from `coachPrefill`, and the
  page hears `coach.draftTaken`; a chat drawn on the store never sends its own.
- **Photos** by key: those this chat sends (`n:<nonce>`, as the page keys them, so the page's message draws the same
  photo as the echo did) and the page's pending one (a shared image), fetched once with `coach.image` (one the page will
  not give is not asked for again, and the chat says Photo). A photo sent with no words is held by a message of the
  owner's with a photo and no words said at or after it: the page keeps no photo key across a reload, so one whose answer
  a reload lost went back in the composer although the page had it.
- **Toasts and confirms** go through the bridge: the page forwards its own while the chat covers it and ScreenHost's
  window draws them; the store's own (a message not sent) go to the same window. A confirm open when its document goes
  closes there as stale. A confirm goes with the press of its button, so its window keeps the screen a third of
  a second longer and takes every touch (`ShellOverlay.linger`; over native Settings from build 65, over the Coach from
  66): without it the second tap of a double tap pressed what is behind the button, a row, a tab or Send. It never holds
  VoiceOver, the keys of the window under it (`OverlayWindow.canBecomeKey`), the next question or a toast's place, and
  the binding's teardown ends it (`close()`).
- **The reply being written** (build 63, `live`: `CoachLiveReply`, an ObservableObject of its own, so only the chat's
  live tail redraws as words come). `applyLive` takes the page's coachLive entries by rev within the drawn model's boot
  (an older or equal rev is `stale`, another boot's `otherBoot`); one shows only while the model is loading, names the
  entry's id in `liveId` and holds no message with it, and only while it has words (an empty entry is the page taking
  them back). `lastLiveID`, the live id that had words this turn, outlives the landing until the next turn starts or
  another document's model comes: the chat reads it where the reply lands (`.hold`), keeps that reply's top where it
  stood on screen and holds the room under it. Stop freezes the row at once (later entries of the turn wait) and asks
  `coach.stop`; anything but the page's ok
  (`just-sent` in a turn's first half second, a page that did not answer) lifts the freeze and the newest entry shows. The
  binding going ends it all; `describe()` gives the probe its fields (`describeLive`, Debug only), never the words.

Tests: `CoachStoreTests` (rev order and the next document's model, the echo by id and by words and time, a duplicate,
refused and unlinked sends back at once, a timeout decided by the next model, no word at all, taken but never shown, a
reload's resync putting back what the next document lacks and not what it saved, a send right after a reload waiting
for its answer, the binding going, the composer across presents and launches and drawn in the chat's box, the page's
draft once per nonce, Back to the host, a suggestion's echo, photos by key; build 62's kept pick: written with its
preview read back and not written again, Send and Remove leaving no file and no key, a refused or unlinked send keeping
it again, the teardown keeping one on its way, 24 h and a minute ahead of the clock, what is not whole dropped, a failed
write taking the older pick with it, nothing written without a folder or defaults; build 62's review: a kept pick giving
way to the first page photo and staying with none, a pick made or replaced in this binding keeping the two slots, the
teardown dropping a message the page took and putting back one with no answer to rely on), plus
`ScreenHostTests` and `ShellBridgeTests` cases for a reload under the live chat (the confirm closes stale, the send ends
with its document and is never sent again, the new boot's snapshot is drawn at rev 1, the words come back), for the
chat's own Send taking a kept pick along (Cmd+Return, the Send button's path) and putting it back when refused, for
the binding's composer on the bridge's folder (a scene's reconnect and a relaunch open on the same pick), and for a kept
pick giving way to the page's photo on the bridge's model path, Send taking the page's photo to the page. Build 63's, in
`CoachLiveTests.swift`: `CoachLiveTests` (16 cases: live entries by rev within the boot, shown only while the model names the id, a %% reply's
head (its eyebrow, no section yet) shown as content and only an empty body under the plain eyebrow taking the words back
(the page's real shapes; chatui-1),
`lastLiveID`'s life, the Stop freeze and its lift, only the live object publishing, `describe()` without the words, the
live reply under the id it lands under, `.hold` at the landing, the growth rule and a second change judged where the
first move left the view (`after`), `keep`'s arithmetic (what changed above the reply read
from the mark's place in the conversation, the growth rule judged on what came under it) and `keepAnchor`'s fractions,
`landingHold` (a landing key not yet carried, with the rows above changed: held; a key already carried, a quiet landing
or a scroll in the landing's own measure: nothing), `carried`, `judge` and `brought` (round F: a new height carried
once, a reader at the end to the new bottom edge and back down as the keys go, anyone else with the top kept; a measure
laid out with the new height and the old offset: a quiet landing still at the end, the cap's drop leaving the reply
where the keys put it, PLAN CHANGES under a short reply brought in as far as its start stays and left below a read-on
one, a pinned reader's jumped end, which the keep undoes, not taken for the end),
the room held only under the reply that was written), `ChatLiveScrollTests` (49 cases in a real 390 × 844 window: the
growth rule following the end, then pinning the reply's start, never moving a reader who scrolled, the dots going at
the landing moving no word, PLAN CHANGES landing under a short, a longer and
a pinned typed reply, an idle conversation keeping its end in view, words taken back; and replies landing while the rows
above them change in the same model: the oldest message dropped at the cap under a short, a pinned, a read-on and a
scrolled-up reader and with PLAN CHANGES under the reply, the earlier reply's card retired or moved to the reply that
lands, a day divider added; the reply's top within 1 pt in the settled chat and in every frame drawn, read by a display
link, the offset moved by exactly what the rows above gained or lost, no blank room under a card; and what follows a
landing: the earlier reply's card retired after a quiet landing, after a quiet landing and a drag, and after a landing
at the cap (the offset kept each time: the scroll view's), the reader's scroll after a quiet landing and in the same
turn as one (it stands), a landing at the cap while the chat is out of its window (the reply where the reader left it
on return); and round F's 18, the scroll view's height changing in the landing's update: the keys coming up as a quiet
reply lands under a reader at the end of a short reply, of a long one and of a chat shorter than the screen (check E's
F-A), the keys going as one lands, the keys with the cap's drop (the end wins: the reply moved by the keys' height
alone, no frame showing its top anywhere but where it stood or where it goes), with a short oldest message going, with
a day divider added, with PLAN CHANGES under a short reply (its start stops at the header) and under a long one (the
card waits below), the composer gaining a line and a photo coming into it as a quiet reply lands, the keys alone after
a quiet landing, a reader who scrolled up as the keys come up and as they go at the cap, a pinned reader as the
composer gains a line at the cap, as the photo leaves the composer and as the keys go while PLAN CHANGES moves to the reply,
and a reply not written in view landing as the keys come up (a guard that passes on the code before round F too);
and the fix wave's (chatui-2, L2): a reply longer than the screen that was not written in view landing at its question
(the reply's mark under the question near the header, read against a calibration chat that writes its first line live,
its end below the composer), with the keys coming up in its update and with nothing else, and the two-line form as the
keys come up; and the held room after a change of room or of Larger Text, and back again (S4)) and
`LiveRenderTests`
(both rooms: the live render and the landed one the same
pixels down to where the dots start; `TEST_RUNNER_FPUI_SHOTS` writes `native/live/<room>-*.png`).

### The coach's API base in a test launch

A real coach turn needs Anthropic's API and a key; a Debug build's `-fpApiBase http://127.0.0.1:<port>` hands the page
a stand-in instead (FPHost `ShellFlagScript.Dev.api`, FPCore `ShellFlag.devAPI`, `window.__FP_SHELL.dev.api`). The page's
`_coachApiURL()` takes it only when it is an http(s) origin on this device's loopback, else every coach call goes to
Anthropic as always, so a Release shell (no `dev` in its flag), an older shell, the PWA and the browser never change
(spec 121). In the simulator the page's fetch (CapacitorHttp, through URLSession) reaches the Mac's loopback with no ATS
exception. `tests/tools/coach-stub.py` is the stand-in: it answers `POST /v1/messages` as the API does (its shapes and
status codes; 401 without `x-api-key`, 400 without `anthropic-version` or with an unknown `tool_use_id`) from a script
of turns (a question's words to its opening text, tool call and closing words, with an optional delay), answers the
one-shot calls (Today's card, a debrief, the key check) with the JSON their callers parse, and records every request
(never the key itself). From build 63 the native chat's turns reach the stand-in through the stream transport (its Debug
allowlist takes `http://127.0.0.1:<port>/v1/messages` and `localhost`'s), and a body holding `"stream": true` is
answered as the API streams (R1's event order, fields and padding, chunk cuts anywhere, inside characters too, with
per-turn knobs: pace, silences with pings, a cut, an error event, a hang, a 429 before, a max_tokens cut inside a tool
input with no `content_block_stop`, a fallback or a refusal after output); a body without it is answered byte for byte
as before, and like the API it refuses an empty text block or a changed thinking signature in an echo (400).
`python3 tests/tools/coach-stub.py --self-test` proves both, the complete shapes read back by FPCore itself (an
`fpstream` reader built in `~/Library/Caches/FPKit/r1/fpstream`, or the one `--fpstream` or `FPSTREAM` names). The FPCore
half is by hand: `fpstream` is not in the repository (it is built against a snapshot of FPKit in `r1/snap`, so it reads
FPCore as that snapshot has it: after a change to FPCore's stream reader, refresh the snapshot and rebuild it). Without
the reader, or with `--no-fpcore`, the self-test says so in a banner at its start and its end, runs none of the cases
judged on FPCore's reads (none of them counted as passed) and exits 3 when everything else passed (1 when a case
failed), never 0.

### test-native.sh and the live chat

After its routes, `test-native.sh` runs `tests/tools/native-chat.py` on the same phone and app container, under the root
its launches build: `-fpOffline` alone, so the tab root on an iOS 26+ simulator (the chat pushed on the native Coach
tab's stack) and the classic root on iOS 17 and 18; `--root classic`, by hand, writes the policy offs into the container
and runs build 60's look on this binary (the chat presented `.overFullScreen`). Its scenarios: `prepare` (every
localStorage value kept to put back, as base64 of its UTF-16 code units since a value can hold half an emoji; a probe key
only if the container has none; the composer emptied; the root its launches build), `smoke` (`-fpSmoke` logs
`fp: ping ok v1`, the root's pieces negotiated), `keys` (with the simulator's software keyboard turned on: the native
composer takes the keys and sits above them, typed words reach the store, Back with the keys up leaves none and nothing
scrolled, a pop to the hub on the tab root, the words kept across a present and a relaunch, a web field's keys gone when
the chat covers it, on the tab root when the Coach tab is selected, the page's own dismiss with the native keys up, a
six-message chat at its end keeping its newest message in view as the keys come up, the page's pending photo drawn at
N5's caps), `live` (a coach turn on `coach-stub.py`: the echo shot before the page has it (its `coach.send` held 1.4 s in
the page world, under the link's 2 s), Thinking with Stop, the reply with a tool pill and PLAN CHANGES, Undo through the
forwarded confirm and Restore, a second turn's Keep changes, Send while scrolled to the top bringing the end into view
with the owner's message and the reply (the probe moves the conversation as a finger's drag does, between the drag's own
callbacks, and presses the chat's own Send: a press that fell back to the store's send skipped what the chat does on the
owner's action), Stop while scrolled to the top bringing it into view with the question and the note that says it
stopped, a reader who scrolls up while a reply is on its way keeping their place, a third card left for the next shots;
every press through the control's own accessibility action; under build 63 its turns stream, its fact line marking each
streamed request `S`), `connect` (the tab root's native connect screen in both
rooms: an invalid key refused with the page's toast, the probe's key saved on the stand-in and verified, neither key in
a probe log), `combos` (both rooms x `simctl ui appearance light|dark` x `content_size large|extra-extra-large`, three
launches each by route, `coach/chat`, `coach` and `log/workout`: the chat native where the root puts it, drawn in the
room's appearance whatever the phone says, at the phone's text size, the bar in the room's look; every launch proves the
phone's appearance from the app, the page's `prefers-color-scheme`, since simctl reads its own setting back even on a
phone whose apps never get it; the phone's settings put back), `typing` (build 63, after `combos` so `live`'s third card
stays for its shots: a canary set as the key and the stand-in streaming; a long reply's words growing in steps across
frames in the probe's live fields and the page's coachLive pushes, the live row whole with the stream held at its end,
the reply's mark and the conversation's offset still within 1 pt across the landing frame, Stop ending the stand-in's
request within about 1 s and keeping the words before "Stopped.", Try again replacing them, a streamed tool round
landing PLAN CHANGES in view with its thinking echo unchanged, every chat request streamed with the canary and no browser
header; then the same turns in a launch under a policy file with `screens.stream` "off": no features, no live row, no
coachFetch, the same stored messages; each launch's own canary in no probe log, console output, unified log line,
container file but WebKit's LocalStorage or stand-in record; no request of the app at all in CFNetwork's shared URL
cache, before the launches or after them, and an old cache planted before the streamed launch gone after it: see
[The shared URL cache](#fphost-the-store-in-the-app)), `textoff` (the app's Larger Text off and the phone at
extra-extra-large: the empty composer as tall as at Large) and `restore` (only the values that changed put back and read
back in the next launch, never a reload: a page reloaded under the tab root counts as hidden in use). The shell's
folder and its UserDefaults copies are kept and put back around the run, the copies through the simulator's cfprefsd
(`defaults` spawned with the app's container as its home). No tool stops that daemon any more (`tests/tools/native-store.py` moved to the same route on 3 Dec, after a stop in
that day's gate on iOS 27.0 exited in 2 ms without writing and left the Native copy switch off): after a stop the phone's
appearance no longer reaches apps until SpringBoard starts again. Every launch takes `-fpIgnoreMarker`. Shots in
`screenshots/out/native/` (`coach-chat-*`, `coach-home-*`, `tabs-log-*`, `connect-*`, `keys-*`, `live-*`, `typing-*`, `textoff-*`;
`classic-` in front on the classic root). tests/README.md, "The live native chat in test-native.sh", has each scenario's
checks.

test-native.sh's own route launches are still build 60's (a relaunch, `sleep 4` and a shot, no check of what they
landed on) until plan task T24: under the tab root they shoot the native bar and, on `coach`, the native hub.

## The native Coach tab: CoachHomeView and CoachHomeStore

Build 61's Coach tab root (plan tasks N7, N8 and N12), in FPUI beside the chat: FPCore's `CoachHomeModel` drawn as the
web draws its Coach tab, the owner's presses sent as `coachHome.*` intents. H10 hosts them: ScreenHost
keeps one CoachHomeStore per binding and, on the page's `present coachHome`, puts its controller of `CoachHomeRoot` at
the Coach stack's root through `RootTabController.setHome(_:)`, so the Coach tab turns NATIVE (`ScreenHost.swift` under
[The screen bridge in the app](#the-screen-bridge-in-the-app)).

| File | Holds |
|---|---|
| `Coach/CoachHomeView.swift` | The native Coach tab's root as the web draws its Coach tab (build 61, N7; contract 6.2, 8.3): FPCore's CoachHomeModel as the hub (its groups of rows) or the connect screen (the key field, CONNECT, the starter link), in the model's room at the chat's clamped text size (the headline alone keeps its size with Larger Text, as the page's does over `--dt-z`), every string the page's. It sends `CoachHomeAction`s to a `CoachHomeHost`, never intents. The key lives only in the connect block's `@State` and leaves the view only inside `.connect(secret:)`, whose printed forms show it as ••• |
| `Coach/CoachHomeStore.swift` | The Coach tab's store and root (build 61, N8; contract 15.2): `CoachHomeStore` holds the page's newest model (CoachStore's rev rule; a document that goes takes the model with it unless the tab is NATIVE) and sends the presses as `coachHome.*` intents through its hooks (CONNECT's `coachHome.setKey {secret}` once, nothing more until the page answers; the key in no property, event, outcome, toast, `describe()` or log line); `CoachHomeRoot` draws the first frame's ground until a model, then the hub, fading in (0.2 s, at once under Reduce Motion) |

Tests (FPUITests): `CoachHomeViewTests` (every coachHome fixture laid out in both rooms, VoiceOver's order and traits,
the key field secure, autocorrecting nothing and taking no focus by itself, one action per press, a typed canary leaving
no trace, the meta row's lines and avatar tile as the page lays them out: `Fixtures/layout/meta-row.json`, from
`node tests/golden/dump-meta-row.js`, and every break `WebLineBreaks` gives laid out in the runtime's own WKWebView:
every pair of characters up to U+00FF and 22 past it), `CoachHomeStoreTests` (models in rev order, a document going, the presses as
intents, the key sent once, `describe()`, CoachHomeRoot in a window and as a Coach stack's root) and
`CoachHomeRenderTests`, which draws every `Fixtures/coachHome` file and the `built-connect` variant in both rooms, light
and dark, at `.large`, `.xLarge` and `.xxLarge`, on 390 × 844 and 320 × 568 over the 83 pt bar, and holds Larger Text's
growth and cap, the column's exact end, and every string the model shows read back off the render by Vision
(`DrawnText`; the avatar by its tile; the meta label by its pixels too, on every runtime). With
`TEST_RUNNER_FPUI_SHOTS` it writes `native/home/<fixture>/...`, from which no contact sheet is made yet
(`Tools/chat-contact/run.sh` runs CoachRenderTests alone).

## The native Settings: the list, its store and its host

Build 65's Settings tab. The page says what stands in the list, in which order and with which words; nothing here decides
a rule of the page's, holds a copy of one or writes the owner's data. A new row of a kind this build draws needs no
Swift, and neither does a new page: Apple Health, Programme history, Native copy, Native Coach, Native tab bar and the
Error log became pages of the list by a page update. The page's own sheets (Routines, the athlete profile, the privacy
policy...) open over the list: a **visit**.

| File | Holds |
|---|---|
| `Settings/SettingsHost.swift` | One per binding, owned by ShellBridge beside ScreenHost: the store, the stack (made at the first `present`, kept for the scene and put into the root by `install(_:for:)`), and `presenting.settings.marker`. It hands on the page's models and tells the store what happens around it (`told`: left, visit on and off, gone, linked, retap). What is on screen it asks the root, and keeps no copy |
| `Settings/SettingsStore.swift` | The seam between the shell and the screens (its rules below). `press(_:value:)` is exactly what a row's control does; the controls and the probe both call it |
| `Settings/SettingsNavigationController.swift` | The tab's stack (`Tabs/TabStack.swift`) and the file picker |
| `Settings/SettingsList.swift`, `SettingsRows.swift`, `SettingsControls.swift`, `SettingsThemePictures.swift` | The screens. A plain scroll view of cards, not `List` (whose cells would take a field away under the owner's typing); a title and its value stand side by side while they fit on one line, else one under the other, so nothing is cut at 320 points and the largest text; a row at work has its spinner in its icon's place, where it takes no room from the words (beside them it wrapped the line under the title and the rows below hopped); the switch, the segments and the fields are UIKit's own, set back to what the store says after every touch; the two looks as small phones |
| `Settings/SettingsImport.swift` | A picked backup file as text: read away from the main thread, UTF-8, at most 20 MB, the picker's copy removed afterwards |
| `SettingsOverlays.swift` | The page's toast as a pill 16 points above the bar (above the home indicator while the bar is down, above the keyboard while that is up) and its question as a card in the middle of the dimmed screen, whose words scroll when they are too long, so the buttons always stand. ShellOverlay (ScreenHost.swift) takes the look when one is shown (`overNativeTab`) and keeps it whatever tab comes under it; over the Coach both are what they were. What the second tap of a double tap meets is under **Toasts and confirms** above |

**The store's rules.**
- *Models in order:* within a document only a newer rev replaces the one drawn, a model of another document always does.
- *A press shows at once.* The wanted value stands in the row until the page refuses it, until the intent is lost, or
  until the first model after the page's answer, which decides; with none in 1.5 s (`settleSeconds`) the row goes back to
  the model it has. While an intent is out for a row, that row sends nothing more; a row that runs something, or opens
  the page's sheet, also waits for that model. An intent that never reached the page puts the value back with one toast,
  however many were lost in the turn; a refusal has no toast of the store's, since the page has said why.
- *One of the page's screens at a time:* from the press of a `web` row until its sheet is up, the page has refused it or
  1.5 s have gone by, no other `web` row takes a press (two tapped almost at once opened two sheets, one on the other).
- *The pages open are the store's* (`path`), and the page is told each change (`settings.page`), and again by the next
  document's `linked()`. A page that leaves the model takes the pages over it along. A `route` is followed once per
  document and number, without animation. The page sends what is long on a page (the logs' lines, the archive, the kept
  values) only while it is told that page is open, so a page can come up short and grow at the next model.
- *Leaving and visits:* a tab, the app (gone to the background) or native Settings left saves what was typed and drops a
  half-typed key (`left()`); the app covered for a moment (Control Centre, a call, Face ID for a saved password) saves
  what was typed and leaves the key in its field (`away()`); a visit saves what was typed and puts the keyboard down, and
  its end gives VoiceOver the row that opened it.
- *A question's end* gives VoiceOver the row that asked (`question(_:here:)`: the row pressed last on the screen on top),
  where the system would read the screen from its start. A row the answer took away (Remove key, or an import's within
  `returnSeconds`) has the first row of its section stand in for it, else the list's title or the page's. ShellOverlay
  posts nothing of its own then (`returnsFocus`); over the Coach, and with no row that asked, it does as before.
- *A text* is sent once, when its field is left whichever way, before anything else of that moment, and only when it
  changed; no model overwrites a field that is typed in, and a text the page refused is not sent again by itself. Left,
  a field shows what its row shows (`ended` publishes); a press on an `action` row ends the typing first, so a name's
  suggestion shows as it is taken. A field takes no more than its row's `max` as the page's own does: what has no room
  does not go in, nothing makes way for it, and a longer name that was saved stays whole.
- *The key* is only in its secure field (a new, empty one each time the list, the app or the document is left:
  `keyField`), inside `press` and in the `settings.setKey` intent. The key, a typed text and an import's words are in no
  event, outcome, toast or `describe()`: keep it so for whatever is added there. Its row goes up under the title as the
  field takes the keys (`keyEntered`): the system brings the field alone above the keyboard, and Save Key stood behind it.
- *A row under a text field* (a day's `Use ...`, the only one the page sends) stood behind the keyboard the same way: such
  a field's group goes up under the title as the field takes the keys (`began`), and once more when the keyboard is up
  (`keysAreUp`), since a day's page ends too soon to go that far before. A field with nothing under it stays put.
  `UITextField` listens to `keyboardDidShow` too and scrolls the page itself (`scrollRectToVisible`, animated) to where the
  field alone stands on the keys. The scroll asked for in that moment can be lost to it (an iPhone SE, 2 of 9 taps; 10 of
  10 with some logging in the way), so where the page comes to rest it is asked again (`rested`, from the scroll view's
  phases) until it rests where it did before, for 1.5 s at most and never once a finger has dragged it (one that stops the
  moving page and lies still for more than 0.05 s first sees it go on under it, that once). `SettingsFieldTests` holds the
  whole of it on Mac Catalyst alone (an iPhone's test host runs no animated scroll and skips that case), so no gate does:
  after a change here run that class there, or tap a day's name field ten times over on an iPhone SE simulator.

**The slot and what is on screen.** `RootTabController.Rules` works everything out from five facts (the tab selected, the
Coach tab's mode, which tabs of the table are native, whether a page sheet is open, whether the root fell back): whether a native
screen covers the page (`covers`, what `shell.covered` says, sent only when it changes, so never between two native
tabs), a visit, the bar. `applyShown()` puts it on screen; ask `rules`, never keep a second copy. The Settings tab is
WEB until `present settings` is accepted, which is refused in this order: `not-presentable` (no live tab root), `off` (not
on for this document), `no-model`. There is no waiting state. A reload keeps the list up (hello's `up` names it, then
`settings.snapshot`, then `linked()`).
- *A visit* (`sheets {open: true}` while the native list shows): in one turn, before the page is answered, the web view
  comes above the list and the bar goes; the list keeps the bar's room at its bottom, so nothing in it moves, and is
  hidden from VoiceOver. That room is there before the bar goes and until it is back (`barRoom`, `settleBar`): at the
  list's very end any less in between lets UIKit slide it down for good. A page whose process dies in a visit leaves the
  list and the bar at the death, not at the next document's start. A second tap on the tab during a visit goes to the
  page alone, and the list takes no press at all while one is on (`SettingsStore.press`): a finger already down on a row
  when the web view came above it lifts on that row all the same (two rows tapped 0.3 s apart opened both their screens).
- *The web view is clear* while native Settings is the tab, a visit or not, and after it until the page has drawn the tab
  that follows (`webDrawn(seq:)`: that run's `tabs.select` answered or failed, or the hello, or the dismiss or
  `screens.off` of the tab on screen, that stood in for it; one of another tab gives nothing back); then it is opaque
  again. Until then the room's ground stands behind it in every slot and the
  root answers for the clock in the room's style. Never remove the `isLoading` observation: Capacitor makes the web view
  opaque again as its first load ends, after the hello. Never give the ground back at the tap: the web view's own ground
  would show for a frame or two with the page's next tab not drawn on it, and in Lime on a light phone a black clock on black.
- *The web view's own ground is the room's* (build 66, `applyWebGround`, at the root's init and at every `apply`). It shows
  wherever the page has drawn nothing: at a cold start, through a reload, on the way out of a native tab, and behind the
  keys once the page has moved up for them. Capacitor gives it capacitor.config.json's one colour, Heavyweight's paper,
  in every room; up to build 65 Lime flashed it for 70 to 190 ms at every start (3 of 3) and for 17 to 220 ms on the way
  out of native Settings (4 of 4). A classic root keeps Capacitor's: nothing tells it of a room that changes.
  Nor is a root that has fallen back told: until the scene ends it keeps the ground it had, and `fp.room.last` the room
  drawn before.
- *The rest* (build 66, `beginRest`): once a sheet of the page's has gone, or a selection has left it behind, what it
  covered takes no touch for 0.35 s: the bar on a web tab, the bar and the whole native screen on another (the list, the
  Coach's stack). A sheet's button that leads into the native Coach selects the tab first and closes its sheet after
  (Build day's "Ask the coach to build it"), so the rest begins at the selection (`Rules.uncovers`). The second of two
  quick taps on the sheet's own button
  pressed them ("Begin workout" tapped twice opened Progress over the workout). `RestView` lies over the root's view for
  that time and takes the touches; the page guards what it draws itself (its `TAP_REST`), ShellOverlay an answered
  question's (`linger`). The page's next sheet ends it at once. A native tab's own card asks for one too, and a button of
  Progress' that leads to another tab for one over the whole screen.
- *The crash marker* stands only while the list covers the page and the app is in use: a visit is the page's, and a kill
  in the background says nothing about this screen. A model's decode and apply are inside `model.settings.marker`.
  The list draws for the first time inside the change that shows it (a tap on the tab, or the tab turning NATIVE while it
  is the selected one), so there the root first has the marker of the tab just left taken away (the Coach's, or another native tab's),
  then sets this one and ends its own `tabs` section, all before anything draws (`handToList`): a death in that drawing
  turns Settings off and leaves the bar and the Coach tab. Turned NATIVE under one of the page's sheets (the web Settings'
  own switch), the list draws with neither: this marker is for a list that covers the page, and the `tabs` section has
  ended there too. Leaving the list keeps both markers until the change is over.
- *Where the list is sent* (a route's row or group, the row whose field takes the keys) comes to rest 12 points under the
  title, not behind it. `scrollTo` goes by the frame of the view that carries the id, which an alignment guide or an
  offset on that very view does not move: the id sits inside a view that is moved (`TabAnchor`).
- *The file picker* takes the room's light or dark look, and goes when Settings turns WEB under it (`setAside`), with
  nothing picked: the page would answer `off` to what it brought. iOS clears a picked copy away a minute after its pick, by
  its path, whatever stands there by then: the same backup picked twice about a minute apart can find its copy gone
  (`SettingsImport.Read.gone`, "Import failed — try again"; seen and made to happen on 27.0, 22 Dec).

Tests: `SettingsStoreTests` (each rule above, with a stand-in page and no view), `SettingsViewTests` (the stack and the
path following each other, a model that comes while a page is open, half swiped away or typed in, what VoiceOver meets on
every page of every settings fixture, the measures of the look, the longest words at 320 points at both ends of the text
size read back from the picture; with `TEST_RUNNER_FPUI_SHOTS` every fixture's list and pages as pictures),
`SettingsFieldTests` (a name's field with the keys on it: a paste that did not fit leaves no undo, which UIKit took back
with an exception),
`ShellBridgeSettingsTests` (a real tab root and the app's own web view class over a stand-in page: the refusals, covered,
a reload, a process that dies in a visit, leaving with a sheet open, the ground given back, the policy, the fallback, the
marker and its verdict, the key in no report), `ShellOverlayTests` (the pill and the card in ShellOverlay's window) and
the Settings cases of `RootTabControllerTests`. In CI the new classes run in `rest`. `SettingsFixtures.swift` builds a
model with whatever a case changes, for what no page-built file holds.

**What only the app or a phone shows.** The test host has no window scene: no glass, no keyboard, no system file picker,
no animated scroll (UIKit's own `setContentOffset(_:animated:)` never moves there on an iPhone; on Mac Catalyst it does),
and SwiftUI gives it no accessibility elements inside a scroll view, so the walks lay the column out without one. The
bar's glass over the list, a field clear of the keys, the list's way up to the key's row, the picker, the swipe under a finger, VoiceOver itself and whether
a sheet's opening ever flashes the web Settings are looked at in the running app, the last few on a phone. ShellProbe
presses a row by its id (`settings.press`), goes back (`settings.back`) and taps the tab again (`settings.retap`); its
state's `settings` names the mode, the visit, the pages open and the rows, never a value.

## The native Progress: its store and its host

Build 66's Progress tab, in Settings' place beside it: what a native tab does in the shell (the mode, the visit, the
marker, the ways out) is the same and said above. The page says what stands on the screen, in blocks; `ProgressBlocksView`
and its neighbours draw them, and no figure is worked out here.

| File | Holds |
|---|---|
| `Progress/BlockTab.swift` | What such a tab is told (build 67: the same code draws the Log): `BlockTab`, its id and the words of its intents, and `BlockTabModel`, what the store and the screens read of its model |
| `Progress/ProgressHost.swift` | One per binding and tab, as SettingsHost: the store, the stack and `presenting.<tab>.marker`. `BlockTabHost`, called `ProgressHost` and `LogHost` for its two models |
| `Progress/ProgressStore.swift` | The page's newest model, the pages open over it and what only the glass knows of each screen (`ProgressKept`, one a screen: the month, a switch's side, a range, the folds, the picks); a new model or a new document changes none of that but what it no longer has. When days are picked to compare, the month comes back in sight if its top is above the screen. A lift's name, a title and a typed goal are the owner's words: the log, the events and `describe()` name a key by its kind, what stands before its first colon (`word`) |
| `Progress/ProgressScreen.swift` | The stack and one screen of it |
| `Progress/ProgressDeck.swift` | What stands in the tab's slot: the stack, and over it, in the tree only while a day is open, the layer with the dimmed list, the day's card and a log's question; and the iPhone's share sheet |

- *A page behind the screen* is read when it is pressed (`progress.read`, over the link) and comes up with its answer;
  with none after 0.15 s (`pushSeconds`) it comes up with its row's title (a day with its date) and fills in. One that is
  `stale`, fails or is lost does not come up, or goes again, with "Could not open it". One press at a time, and only from
  the screen on top; leaving the tab, a visit or a tap on the tab lets go of one on its way.
- *Read again*: every page open, at every new model and once after Progress turns native again, one read a page at a time;
  a model that comes meanwhile has it read once more, and only the answer still waited for counts. `stale` then closes the
  page and those over it (the card lies over whatever is there and stays); a read that fails leaves the page as it is. The
  page answers no read while Progress is its own, so nothing is asked then (`native(_:)`).
- *A place* (`route`: pages, a block) is followed once per document and number, once Progress is native, without sliding,
  as far as there are pages. A day alone while the card is up is the card's next day (its log was moved).
- *The day's card* lies over the stack in the slot, never a UIKit sheet: an editor of the page's has to come up over it,
  and the web view it comes in lies over the slot's content in a visit. It is no screen of the stack (`path`). As tall as
  its day and at most 88 % of the screen, then it scrolls; from a long day to a short one it keeps its height, so ‹ and ›
  stay under the finger, and the month behind goes along. ✕, a tap on the dimmed list, a drag down on its head,
  VoiceOver's escape, the tab tapped again and leaving the tab close it. While it is up the bar is down
  (`RootTabController.setCard`, a rule beside the page's `sheets`), and a rest begins as it comes and as it goes. The card is
  laid out, so drawn, before the bar's own `tabs` section begins, and a bar still fading in after the last card ends its
  section first: a death in a day's drawing turns Progress off and leaves the bar, the Coach and Settings native. VoiceOver has the layer alone while the card is up, and what is behind it from
  the moment the card goes.
- *What a press sends* (`progress.act`, `.open`, `.share`, a tab): the same act once until it is settled, by the next model
  after its answer or 1.5 s without one; one of the page's screens at a time, and nothing else is pressed until it is up;
  a refusal is silent, since the page has said why (but `stale` of a screen: "Could not open it"), a lost answer is
  "That didn't go through". A goal typed stands in its row until the page's word, a model or, when nothing changed, the
  answer alone. When a visit ends every page open is read again.
- *A picture*: asked for, waited for in the models (`picture`, 15 s at most, and not past the tab), read once, written as
  a file under the page's name for as long as the share sheet is up, which wears the room. The newest Share is the one
  waited for (the page refuses one while it draws: `busy`). Under one of the page's sheets, and while the app is in the
  background, the share sheet waits and the 15 s stand still. After one of the page's sheets the picture is asked for anew,
  however far it was (`Wanted.old`): its log may have been corrected there. `Info.plist`'s NSPhotoLibraryAddUsageDescription
  is for the share sheet's Save Image.
- *A finger on a curve* brings a view's body up again at every move: the points, their words, the widest figure and the plot
  are worked out once for what they come from (`ProgressOnce`), whatever the log's length.
- *Move's calendar* is UIKit's own picker at the height it asks for (`ProgressDayPicker`): SwiftUI's stands higher until
  the first tap on a day, which moved the days from under the finger. The narrow phones' wheel is scaled to its card.
- *The tab tapped again*: the card closes, else back to the main screen, else to its top.
- A *new document* leaves the pages open on the glass until its first model reads them again.

Tests: `ProgressStoreTests` (each rule, with a stand-in page and no view), `ProgressStackTests` (the screens in a window:
titles, the way back, where a scroll to a block ends, the card's size) and `ShellBridgeProgressTests` (the piece, its own ways out beside
native Settings, the marker, a reload, the teardown, a page read over the link, through the bridge; it and
ShellBridgeSettingsTests stand on `TabBridgeCase`). A key in the link's records and the probe's log is cut to its kind
(`PageLink.key`).

## The native Log: the first tab

Build 67's Log tab stands on the native Progress' store, host, stack and deck (`BlockTab.log`); its first screen is the page
its first place opens on (`LogModel`: places, each with its pages by the day). In the shell it is a tab over the page like the
two others, with one difference: a launch begins on it, before the page has sent anything.

- *The first frame* is the room's bare ground. A page that may give the Log away draws only a stand-in there, with no ground
  of its own, so from `adopt` on the web view is clear over the slot's ground (`RootTabController.awaitNative()`), as it is
  after a native tab. `Binding.standIn` says that this still holds: set at the install when the scene's first tab is the
  Log and the Log is native in this binary and on (a launch on another tab, a share's or a tool's, is as in builds 65 and 66), it ends at the tab's `present` (one refused too), at its `dismiss`, at a hello whose answer leaves
  the tab out, at its `screens.off` and at the fallback, and the page gets its ground once it has run that answer. Another
  tab tapped meanwhile is the page's as ever, and back on the Log the ground is bare again. A document that goes before it
  came changes nothing.
- *Its main screen is several*: a page for each place and each day of its week. `ProgressStore.glass` (`LogKept`) says which
  one is on the glass and keeps a scroll, folds and ranges for each; it outlives a reload, as the pages open do. `LogMain`
  draws it with `LogScreen`; the title behind the glass and the bar's way back follow the day.
- *Where the glass is* (`log.at`: place, day, the pages over it) goes to the page once for each move and each document, and
  once in any case after a `route`, which the page sends with every model until it hears so. One that did not arrive goes
  again at the next move or model. A route's place and day come with its last page, without sliding; a day the week no
  longer has is today.
- *The button over the bar* is each screen's own and lies under a card; the shell's toast stands above it
  (`NativeTabHost.over`, read by the bridge's `barHeight`; not during a visit, whose screen is the page's).
- *Of two quick taps the second presses only what the first one did* (`restSeconds`, the page's own rule, 0.35 s): what
  came under the finger with the first, another day's button or a new model's row, is not pressed. The days and the places
  are free of it: quick taps along the week each count.
- *The tab tapped again*: a card or the pages close, else today's page of the place, at its top.
- *A workout* is the page's, so the Log goes (`dismiss`) while it is open and is presented again when it closes, and the web
  view is clear again before that `present` is answered. It comes back on today's page of its place, at the top, nothing over
  it (`takenBack`), and for a moment takes no touch: the second of two quick taps on the workout's last button would press it
  (`setMode`'s `beginRest`; not at a start, where the page had only a stand-in). A link's workout may take the tab while another one is in front.
  Both ways the glass waits for what the page has DRAWN, never for what it has run (films of 26 Dec 2026, a busy simulator).
  In, out of the overview (the page in front, its sheet over the list): a picture of the list stays behind the clear web view
  until the page's third frame (`leftBehind`; without it the sheet stood over bare ground for 0.28 s). Out, to COMPLETE: the
  first visit begun after the list came back keeps the list in front, and `sheets` unanswered (the page holds its sheet for
  that), until the page's third frame (`visitWaits`; without it the workout stood there again for 0.09 to 0.15 s). 1 s at most.
- *`log.read` of a `fill`* (a form filled in from words, through the Coach) takes up to 35 s: it goes beside PageLink's queue,
  which it would hold up, and waits 40 s (`Intent.waits`).

- *A notice that took another's place* under the same id (two of one kind) is something new under the finger: the press that
  hid the first does not press the second inside the rest (`changed(from:to:)`, by the notice's words).

### Its forms

A form (a run, a weigh-in, measures, an activity) is the page's description (`LogForm`, read by `log.read {what:'form'}`) in a
sheet of the iPhone's. `Log/LogForms.swift` has the store's half and the sheet.

- *One at a time*, `ProgressStore.form` (`LogFormUp`: the form and what is known of it beside its words). What is typed is the
  glass' (`glass.drafts`, by the form's key): it outlives the sheet, a tab, a model and a reload, and nothing of it is in a
  log line, `describe()` or a probe report.
- *The sheet* is `LogFormSheet`, presented by the tab's deck over the list and the bar, as high as the form (its own
  measure, `LogFormActions.tall`) and then the whole glass, in the room's look. `ProgressDeck.formChanged()` is the one place
  that brings it up and takes it down; UIKit takes no dismissal of a sheet it still brings up, so one closed on its way up
  goes once it stands, and a form that comes while the last sheet still slides away comes up after it.
  It comes up under the finger that pressed its button, with its Save where that button was: until it has stood for the
  store's rest (`LogFormSheet.rest`, 0.35 s) a `RestView` over the form takes every touch. On 27 Dec the second of two
  taps on Body's button, 0.7 s after the first, pressed Save and filed a weigh-in nobody meant (the weight form is
  whole with nothing typed). The rise and the rest together reach about 0.9 s from the first tap: in the fixed app at a
  quiet load a second tap 0.3 to 0.9 s after the first pressed nothing (fourteen pairs), and one 1.0 s or 1.1 s after
  it pressed Save as a tap of its own. Once, at a load of 27, a second tap 0.5 s after the first took the sheet down
  again as it stood, nothing saved: UIKit's own dismissal, not seen again in ten quiet pairs 0.45 to 0.55 s apart (a
  tap that UIKit took as one beside the rising sheet is the guess, not shown). The sheet is a plain controller and the form's hosting controller its child, so that the
  `RestView` lies beside the form's view and never in it: SwiftUI reports a view of ours in a hosting controller's
  view as a fault ("may result in a broken view hierarchy"), and XCTest took 5 s to write that fault down.
  The slot and the sheet are `Tabs/SheetSlot.swift`'s, which the workout's sheets use too, and `ProgressDeck.forms` is
  the deck's. The two moves are asked of its `sheets` (UIKit's own; the tests put a stand-in there, because with no app
  around them UIKit never ends a sheet's way up and takes no dismissal of one, animated or not: the slide itself is seen
  only in the app, through the probe's form steps). From build 68 the sheet takes no drag either while it rests.
- *What closes it first, with its words kept:* a drag, a tab the page selects, a sheet of the page's (a visit), a workout
  (`dismiss`), a fallback, the tab's own `native(false)`. Cancel and a save that went through let the words go, and so does
  a form nobody typed into. The list that comes back under the finger rests for a moment (`beginRest(whole:)`), and only
  where the form went by the owner's own hand (Save, Cancel, a drag, a link: `Hooks.formed(true)`); a tab, a workout or a
  screen of the page's that takes its place does not rest.
- *The page hears it*: `log.at` carries `form` while one is up; a `route`'s form comes up over its place.
- *The line under the figures* (`check`) is asked 0.15 s after the last key with everything as it stands; an answer to older
  words is dropped, and none is asked while a save is on its way.
- *Save* sends everything with a nonce that stays the draft's until it is filed or let go, so a save sent twice, or again
  after `invalid`, `failed` or no answer, is one log. `invalid` is said at its field with the page's words, anything else
  under the form (the page's `text`, else "That did not go through"), and each one is a new fault (`Fault.n`), also at the
  same field. A refusal's `field` and `text` reach the store through `PageLink.send(_:reply:)` and `Hooks.said`:
  `IntentOutcome` keeps only the code.
- *Another type of activity* is another form (`activity:<type>`): it is read, the words the two share go along
  (`LogKept.open(_:from:)`) under the same nonce, and the button that opened the first finds them again (`forms.became`).
- *"Describe it"* (`fill`) types what the page found into the fields as if typed; what it could not do is a fault at the
  describe field.
- *A link in a form* closes the sheet, asks the page for its screen, and when that visit has ended the form is read anew and
  comes back with its words (`forms.back`: only a visit that began within 3 s of the link is the form's).

ShellProbe presses it with `log.press`, `.back`, `.close`, `.retap`, `.scroll` and `.wait`, as Progress; its state's `log` adds
the place on the glass by its kind and whether the day is today's, and `form`: the kind of the form that is up, its fields'
kinds, how many were typed into, whether a line and a fault stand. A form has `log.type {field, value | moves}`, `.fill
{value}`, `.link {field?}`, `.save`, `.cancel` and `.away` (dragged down); while one is up the list's steps are errors, and
`log.wait` ends only when its sheet has gone (`form: true`: when one stands).

Tests: `LogStoreTests` (what the store asks and shows when it is the Log's, where the glass is and what the page hears of it,
the forms without a sheet) and `ShellBridgeLogTests` (the piece, the first frame at every way in and out, that it falls
alone, the marker, a reload, a workout in and out, the toast over the button, the form's sheet and what closes it). What
shows on the glass in the first frame only the app can say: the test host draws no pixels.

## The native Log: what it draws

Build 67's Log tab. Its pages are Progress' blocks and are drawn by `ProgressBlocksView`; the kinds that joined with it
and the main screen round them are here. A view takes its block or its model, the room and closures, never a store.

| File | Holds |
|---|---|
| `Log/LogScreen.swift` | The main screen: the head, the places and the week over the page they choose, and the page's button over the bar. A press on a day or a place goes to its own closure, any other to `ProgressActions`; into `LogKept` it writes a fold, a chart's range and where a page came to rest |
| `Log/LogMain.swift` | `LogScreen` as the first screen of the stack, on the store; and a page's button over the bar |
| `Log/LogHead.swift` | The title with its line, the places' control, the week. The title keeps the height of the highest page of its place, so a turned day moves nothing under it; a shorter one stands on the places, its free room over it. A day's number, disc and tick grow no further than its column holds (`LogDayLook.fit`), and the week's side room is 4 on a phone of 345 points and under |
| `Log/LogExercises.swift`, `LogBlocks.swift`, `LogRows.swift` | The blocks: on the ground where the environment says `logMain`, else on cards |
| `Log/LogParts.swift` | What they share: the tick, the record's mark, the two buttons, words in several inks |

`LogScreenTests` reads and presses the whole column and scrolls a phone's glass; with `FPUI_SHOTS` it and `LogViewTests`
draw every typed state in both rooms at four sizes.

## The native workout: a layer over the Log

Build 68's open workout (piece `workout`, which needs `log`). It is no tab and no presented screen. To the bridge it is one
more native tab by the name of its piece: models, `present`, `dismiss`, a new document and the app's moments come the same
way (`WorkoutHost`, a `NativeTabHost`). To the tab root it is a layer with two sizes, and only the root says where it stands
(`RootTabController.workout`: `web`, `full`, `small`; `setWorkout(_:owner:)` is the one way to a size).

| File | Holds |
|---|---|
| `Workout/WorkoutStore.swift` | What stands between the shell and the views: it carries out the orders of FPCore's `WorkoutDesk` (an intent, a size, a buzz, words, a sheet) and keeps the clocks: the end of a rest, "Go", the picture, the screen that stays on |
| `Workout/WorkoutHost.swift` | The binding's half: both sizes made once, in the room the root wears; the crash marker; `Awake` |
| `Workout/WorkoutFullController.swift`, `WorkoutScreen.swift` | The full size: the layer with its sheets, and the screen under way (which face stands there, both its drawings, the big button, a finger to the side, the keys) |
| `Workout/WorkoutFace.swift`, `WorkoutRest.swift` | What stands between the way and the big button: a set to do, an exercise that is looked at, the end of it all; and the rest, whose clock is the whole screen |
| `Workout/WorkoutPieces.swift` | What the faces share: the row at the top, the way, an exercise's name and menu, its sets as fields, the big button; the colours of the water; how much room there is |
| `Workout/WorkoutFigure.swift`, `WorkoutParts.swift` | A set's two numbers with their − and +, the question about effort; the moments a clock is drawn anew |
| `Workout/WorkoutSheet.swift` | The sheets over it, one at a time: all the exercises, the next set's numbers during a rest, a set that is put right |
| `Workout/WorkoutEnd.swift` | The summary on the Log's blocks once the workout is filed |
| `Workout/WorkoutBar.swift` | The small size, inside UIKit's own bar over the tab bar |
| `Workout/WorkoutProbe.swift` | Debug builds only: ShellProbe's hands on it |

- *Full* it lies in the Log's slot, over the native Log's stack and under a visit, with the bar down: only while the Log is
  native, and another tab in front makes it small in the same turn. The arrow takes it back to the tab it was opened from.
  What moves is drawn alone, the layer or a picture of it (`slideWorkout`): its place, its safe area and what a finger finds
  are the last ones from the start.
- *Small* it is `UITabBarController.bottomAccessory`, on every tab. Measured in the running app on iOS 26.5, 27.0 and 27.2
  (28 Dec 2026): 48 pt high, 8 pt over the bar, and the slot's bottom inset goes from 83 to 139 at once. It does NOT go with
  the tab bar: `setTabBarHidden(true)` leaves it and moves it down into the bar's place, so whatever takes the bar down takes
  it off before and puts it back after (`setBar`, `applySmall`), never with an animation (UIKit gives the room back at once
  while the glass still fades). It is made once and drawn anew in place. The page hears its height with the bar's.
- *A summary has no small size*: `workoutFiled`, set before a model's own wish for a size is followed.
- *The order of a turn* that changes the size: `shell.covered`, `tabs.select`, `tabs.bar`, and `workout.at` last of all
  (`hooks.workoutPlaced`), so the page knows where it stands when it hears the size.
- *A visit* over the full workout is as over any native screen; while one is up the store asks nothing for the share sheet
  and its own sheets have gone. The one difference is the way in: a workout presented with the page in front would
  show the page's old frame, so the first visit after it waits for the page's third frame, as after the Log's own return.
- *The crash marker* `presenting.workout.marker` stands while the full workout covers the page and the app is in use, never
  small, never in a visit; a verdict takes the workout alone, and the Log stays. The one moment more: while the small bar
  comes up. UIKit draws it inside the layout that shows it, which is the tab bar's own section: a death there would take the
  bar, the Coach and every native screen along at the next launch. So `Hooks.smallComes` brings it up with the workout's
  mark on disk and the bar's section set aside (`SectionMarker.aside`), and a model that comes while it is small draws it in
  that model's own section. What is drawn later with no model (a press, "Go") stands under no mark.
- *Between two documents* the last model stands with its button at rest (`documentGone(keep:)`); the next document puts the
  workout back from its draft and hears the size once more (`linked()`). It sends no `show`, and nothing is presented anew.
- *The iPhone does not lock* while the workout fills the screen, the app is in use and the last touch is under 15 minutes old
  (`TouchEar` hears every finger and takes none). `Awake` holds the idle timer for whoever needs it, this and a typing reply
  alike, and gives back what it found.
- *"Go"* stands for one second from a rest's end, whether the page has answered or not (`WorkoutStore.over`): not after one
  that was skipped or moved, nor for one that ended while the app slept. The store keeps the model the rest ended with
  (`ended`), which the screen draws meanwhile: the page's next one has no rest any more. A press there is the big button's.
- *A toast* stands over what reaches highest from the bottom: the big button of the full workout (`over`, told by the
  screen's own layout), the small bar, the tab bar. It moves when any of them does and when another screen comes to the
  front (`barMoved`, from `barChanged`, `nativeShown` and `Hooks.floated`).
- *What an answer means* is the desk's: a refusal is silence, a failure a toast ("That didn't go through. Try again."),
  `invalid` stands at its field. On the correction's sheet a failure is said over its Save, for a toast would lie under it.
- *Nothing of the owner's is told*: no event, outcome, `describe()` or probe report holds an exercise's name or a number of
  theirs; an exercise is known by its place in the list.

**The full size, drawn** (look A: one exercise fills the screen). The row at the top, the way (a stroke for each exercise,
as wide as its sets, filled as far as it is done; all of it opens the list) and the big button keep their places and their
identity whatever stands between them. Every size is a point at the large text size and goes through the room's `px`.

- *The water.* While a rest runs the screen is drawn twice: in the room's colours, and over it in the water's
  (`RoomTheme.water`), cut off at the edge that falls as the time does. Only the first is pressed and read; a press shows on
  both, by its name (`workoutPressed`). `testBothDrawingsLieOnEachOther` holds them to the pixel. While the water covers the
  strip of the iPhone's own clock that one is light, in the paper room too (`NativeTabFront.darkAtTheTop`).
- *SwiftUI never draws the last moment of a timeline* (iOS 27.0: at the time of the last entry it drew the one before it
  again). What the first rest offers waits six seconds for its words and never got them. Every timeline here ends one
  moment later than it needs to (`WorkoutMoments`); never give one a schedule of its own.
- *How much room there is* says `WorkoutRoom`: under 720 (in the text's own points, without the strip of the clock) the air
  goes and the numbers get smaller, under 350 across the fields and the offer change their shape. Larger words are as large
  as the glass has room for (`RoomTheme.fitting`): a record's rest with its question, its offer and the button was taller
  than a 320 × 693 screen at the largest size. It goes by the glass alone, so nothing changes its size from set to set.
  Where a rest is still too much, the line of the plates goes first, then the sets (`ViewThatFits`).
- *The next set's numbers* share one size and stand in the middle of their place with the unit beside them; a long unit on
  a narrow phone is drawn smaller, so that the number keeps half of the room (`WorkoutFigures`). What a set reads as comes
  from the page (`Set.lines`), but for the next one while a finger changes it (FPCore's `WorkoutWords`). Typing takes the
  way, the sets and the slot away; the button stands over the keys and files what is typed. VoiceOver hears the next set
  with the numbers that stand there now (`WorkoutSets.Next`), the others in the page's words.
- *A field is asked to take the keys once.* An answer that stands at a field wants it to have them (`LogFormWish`, the
  forms' and the workout's alike): the wish is met the moment the keys come and never asked again, so a screen drawn
  anew after the owner has put them away leaves them away; and nothing asks while nobody sees the full size (`wrong`: a
  field refused meanwhile asks as the workout fills the screen again).
- *A long row of sets* scrolls: two rows are drawn while a rest runs, one in each water, and the second follows the first
  (`workoutSlid`). A finger that begins on it moves the row, not the exercises: the pan to the side
  (`ProgressMonthSwipe`, Progress' month) waits for a scroll view under the finger that is wider than its room.
- *To the side from anywhere* (build 69): on the name, a number, − and +, or where nothing stands. `ProgressSideways` hangs
  UIKit's pan on the list the face stands in (`ListFinger`, a view behind the part it is for), as the list's own scrolling
  hangs there; SwiftUI's `.gesture`, up to build 68, heard only of fingers that came down on something drawn and that no button
  kept (film, 29 Dec: five swipes from five places, none turned the page). Once a − or + that is held has begun to count, the
  finger is its (`StepHold`, the store's one: it keeps the time by the button, so that another button's end, or a button that
  goes away under nobody's finger, lets go of none but its own).
- *A "…" menu* is UIKit's own and opens without asking the desk. So the row chosen in it goes to the desk
  (`Press.menu`), and the whole screen rests (`Hooks.chosen`, `RootTabController.beginRest(whole: true)`): before, the
  second of two quick taps on Discard opened the exercise's own menu over the question (`testTheMenus`, seen on film on
  28 Dec).
- *A record* is drawn where the question stands: over it in the rest, and at the end once nothing is left
  (`WorkoutAllDone`), where a last set's record was felt in the hand and written nowhere. The exercise it is of, named
  wherever another one stands beside it, has the first line beside the word to itself (`WorkoutRecordPlate.parts`): in
  one line with the word its name was cut off with three dots (`testARecordsNameIsWhole` draws two names that differ in
  their last letter).
- *A workout that waits* (a draft that was left) is only seen: nothing on it is pressed but the big button and the row at
  the top.
- *Its own sheets and the Log's forms* share `Tabs/SheetSlot.swift`. `SheetSlot` is the one sheet a controller has over
  it, by its kind: another thing of the same kind is drawn by the sheet that is up, one of another kind comes once that
  has gone, and over anything else of the iPhone's none comes. `FittedSheet` is as tall as what stands on it, and takes
  no touch and no drag until it has stood for its rest, 0.35 s for a form and for the workout's alike; the workout's
  desk takes no press at all for 0.9 s, counted from the press that asked for the sheet. What takes the workout away
  takes the sheet along, and nothing on it is saved.

ShellProbe presses it with `workout.press`, `.step`, `.type`, `.away` and `.wait` (`WorkoutProbe` lists them) and its state's
`workout` says where it stands, which sheet is over it, whether the screen is kept on, and what there is to press.

Tests: `WorkoutStoreTests` (what the store asks and when, the clocks, the picture, the screen kept on),
`RootTabControllerTests` section 17 (the two sizes, the order of a turn, the small bar with the tab bar),
`ShellBridgeWorkoutTests` (the piece, the marker, a reload, a visit, the sheet and what takes it away, the probe's hands),
`SheetSlotTests` and `AwakeTests`; `WorkoutScreenTests`, `WorkoutSheetTests` and `WorkoutBarTests` (what stands there, on six
glasses from 320 × 568 to 440 × 956, in both rooms and up to the largest words: that nothing is cut, that no two things to
press overlap, what a finger does; with `FPUI_SHOTS` they draw every state, and `readings.txt` holds what VoiceOver meets in
each). Which press counts is `WorkoutDeskTests`' in FPCore.

## The native programme: a page of the native tabs

Build 69's programme (piece `programme`, which needs `tabs`) is no tab, no layer and no presented screen: a page that every
native tab can hold (`ShellTabs.pages`), pushed on the stack of the tab it was asked from and read by its key. `present
programme` is refused, `not-presentable: programme is never presented`, and there is no host of its own.

| File | Holds |
|---|---|
| `Programme/ProgrammeStore.swift` | `ProgrammeStore`, one page: it carries out the orders of FPCore's `ProgrammeDesk` (an intent and its answer, a toast, the way off the stack). `ProgrammeShelf`, those that stand on one tab's stack: made as a key comes into the path, let go as it leaves, one of them on the glass at most |
| `Programme/ProgrammeScreen.swift` | The page itself, by what the desk holds: the programme (the weeks over it, a day, its button over the tab bar), a filed workout, or that it could not be read, with Try again |
| `Programme/ProgrammeWeeks.swift` | The weeks as bars, how heavy the day on the glass is in each; a finger that runs along them turns the week, for VoiceOver they are one adjustable element |
| `Programme/ProgrammeDayView.swift` | A day in the week on the glass: its head, the other days (`LogSegments`), what is said of it, its exercises or what it could start with, its last workout, the next round |
| `Programme/ProgrammeRows.swift` | Its exercises, each a press; one that is held (UIKit's long press, 0.38 s) comes loose and goes with the finger, the list along with it near the end of what is seen (`ProgrammeCarrier`) |
| `Programme/ProgrammeSheet.swift` | The one sheet over a page of it (`ProgrammeSheet`, held by the shelf over its tab's own controller): the exercise that is open, the list, a set. `ProgrammeSheetHolder.Drawn` is what stands on it; until the next thing's answer has come what stood there stays, so nothing slides down to come up again. `ProgrammeLiftSheet` gives an exercise's numbers one place between the head and Save, whatever is asked |
| `Programme/ProgrammeLiftView.swift` | An exercise to be changed: its weight, how many sets of how many, how hard, its weeks, the questions, the sentence over the button. What holds it comes with it |
| `Programme/ProgrammeClimb.swift` | The picture of its weeks (`ClimbPlot`), as they are and with what is typed; a finger along it reads each week |
| `Programme/ProgrammeChoiceView.swift` | The list to choose an exercise from, with what it was last done with |
| `Programme/ProgrammeProbe.swift` | Debug builds only: ShellProbe's hands on it (`programme.wait`, `.press`, `.step`, `.type`, `.look`, `.away`; its state's `programme` says what stands there) |
| `Programme/ProgrammeLogView.swift` | A filed workout with every set to be put right, a set's own sheet (the workout's `WorkoutNumbersView`), and a day with nothing on it yet |

- The stores of Settings, Progress and the Log each have a shelf and tell it three things: the path (`stands`), whether the
  tab is in front and native, and every model (`model(boot:logs:)`). They push a key of the programme's at once and never
  read it themselves. Settings' model names no such page: it holds one exactly while the model carries `logs`.
- **What is asked for a page that comes on the glass goes last in the turn**: the root tells the hosts of a move before the
  page hears `tabs.select`, and a page asked for its programme before that would answer for the tab before (`away`).
- **The sheet is the tab's, not the page's**: it stands over the tab's own controller (`shelf.stand(over:)`), so it covers the bar
  as every sheet does; `NativeTabHost.sheet` tells the shell how far it reaches, and a toast stands over it. It comes up only
  once there is something to draw. A finger that pulls it away, another tab and a screen of the page's put it away by the same
  way (`putAway`), and none of them loses what was typed for an exercise.
- `logs` rises whenever something the page reads has changed: another number, another document, a sheet of the page's that
  went and the tab in front again read it anew. Another document counts from the start, so its first model always does.
- **The bar has two lines** (`TabUnder` in `Tabs/TabStack.swift`): the week over what it is, and in another week than this one
  the way back to it, a press. A page over this one (a day's last workout) comes by the desk's order `.push` and the shelf.
- **Whose drag it is.** Up and down is the list's. To the side it is the day beside this one's, and where there is none that
  way, or from the screen's left edge, the way back's (`ProgressSideways`; iOS 26 takes a drag to the right anywhere on a
  pushed page as Back, so the day's own is asked first). A finger that rests on a row takes the row, and then nobody else's:
  UIKit's long press on the list (`ProgrammeLongPress`), which SwiftUI's press under the finger does not stop
  (`Finger.canBePrevented`: that one begins with the touch, and what has begun stops every other gesture of its finger; as a
  `.gesture` of SwiftUI's the hold never began on a row). The press goes on under the hold and comes as the finger lifts:
  `ProgrammeHold.free` keeps it from opening the exercise, until that finger is off the glass, however long before that its row
  was lost (another week chosen with a second finger, a newer plan). A second finger moves nothing: the way to the side is
  measured from where the first one came down. None of this shows in a test's process, where no finger comes down:
  film it (tests/README.md, or by hand on a phone), with a finger that reports a point a frame.
- **What a press on a filed workout was shown on goes along with it** (`Set.seen`, `List.was`): the page changes that set and that
  exercise or, where something else stands at the place by now, nothing (`stale`).
- **An answer is never cut**: a question's answers (`ProgressSegments`) take the page's shorter words (`Option.short`) where the
  whole ones do not stand side by side at the smallest size, and the whole ones again where there is room.
- **The exercise's sheet keeps its height**: what the sentence over Save takes beyond two lines the numbers' scroller gives
  (`ProgrammeLiftFoot(longer:)`, `ProgrammeLiftSheet.High.more`), so neither − and + nor Save moves under the finger.
- **One mark a tab** (`ScreenMarkers.change`): `presenting.programme.marker` stands while a page of it is on the glass, in the
  place of the tab's own, so a death there turns the programme off and leaves the tab.
- Switched off in the middle, by the policy file, a verdict or this iPhone's switch, its pages go from every stack
  (`programmeOff`, or the page's answer `off`), and the tab stays native.

## FPStore: the native store

A native copy of every `kt_*` value WebKit's `localStorage` holds, in the page's exact UTF-16 code units,
kept in step by the shell-owned facade (`Resources/ktstore.js`, plan task S3). Build 60 is **shadow only**:
WebKit stays in charge, the store follows it, records what it would have repaired, keeps every value it gave
up, and never writes WebKit by itself. The facade's protocol (KT1) is written out in `KTProtocol.swift`.

| File | Holds |
|---|---|
| `KTWire.swift` | `U16` and `KTKey` (code units, never `String`), the value hash `len:fnv1a32:djb2` (the facade's `H()`), JSON string literals both ways, the one-pass snapshot encoder, an exact JSON scanner |
| `KTProtocol.swift` | KT1: heads (`hello [nowk]`, `put`, `w`/`d`/`c B:S`, `pb`, `p B:S`), the hello payload and gap note, answers, async post bodies, reserved keys |
| `KTStore.swift` | The store: open, the prompt channel, async posts, hello and put, rule 3, Put back, snapshots, status for Settings > About > Storage, shell values in `meta` |
| `KTSQLite.swift` | The one connection: exact binding, and any step result other than ROW or DONE as an error, never "the end of the table" |
| `KTJournal.swift` | `journal` with `hprev`, kept per key: its last 32 writes plus everything from the last 10 minutes |
| `KTReconcile.swift` | The seven rules (below), a pure function of the hello and the store's state |
| `KTSnaps.swift` | `snaps/` files written beside their name and renamed: daily (7 kept), `migrate`, `wiped`, `manual` (30 days) |
| `KTPutBack.swift` | Put back's plan, and the record merge by id for the five log keys |
| `Resources/ktstore.js` | The page facade the shell injects at document start (shadow only): WebKit first, then the synchronous mirror; on any answer but `ok` the gap note in WebKit and an async post with (boot, seq); the witness and the gap note in hello; `window.__ktStoreState` with `acked(key)` and `remirror(key)`; never a prompt without the flag; `kt_apikey` never crosses |
| `KTFacade.swift` | The facade's source from `Bundle.module`, and the flag script StoreAttach injects before it (`window.__ktStore = {proto:1, shell}`) |

On disk: `Application Support/FPStore/store.sqlite` (+ `-wal`, `-shm`) and `snaps/`. One connection on one
serial queue, `busy_timeout` 2 s; WAL with `synchronous=NORMAL`, `FULL` for a transaction that writes
`kt_sessions`, `kt_runs`, `kt_sports`, `kt_bw` or `kt_measurements`. Schema v1, additive forever: `kv(k, v
BLOB or NULL tombstone, enc, h, seq, at, src, boot, pseq)`, `journal`, `meta` (`schema`, `minReader`,
`wkExcluded`, first/last shell, diagnostics, the shell's `policy` and `breaker`), `conflicts` (30 days) and
`putback`.

Rules the store keeps:
- Values are BLOBs of exact UTF-16LE, never TEXT: a lone surrogate, U+2028, NUL and 200k-character values
  survive. `kt_apikey` and the facade's own `kt__store*` keys never enter kv, the journal, snaps or exports.
- `PRAGMA quick_check` at open. A file that cannot be read (damaged, not a store, not yet unlocked, a WAL
  without its database) is never read as empty, recreated or overwritten: the store is off for the launch
  and `status()` says why. `meta.minReader` above this build: off, nothing written. A row whose `enc` this
  build does not know is never adopted, repaired or deleted.
- Async posts apply only when their (boot, seq) is newer than the key's last write.
- Put back is staged in Storage and written by the facade at the next document start (log keys merged by
  id, other keys only while unchanged since); the values it replaces go to `conflicts`, so it can be put
  back in turn. A kept "no value" (an older build created the key, a loss took back a removal) goes back as a
  removal, and its plan item says so (`removes: true`), so Storage asks "Remove ...?" instead of promising
  that nothing is removed; a log is merged, never removed, and its item names the records it adds (`records`,
  "<date> <day name or type>", at most 20): a merge is undone only by deleting them again.
- Every value given up names the start that gave it up (`boot`). `status(losses: true)` (what Storage reads;
  the status each hello reads leaves it out) groups each start's "lag" and "wiped" rows into one loss, kept
  while Put back of it would still write or remove something: Storage offers "Put back everything this start
  lost" as one intent, and its row says Put back until each key is back or changed since.

The reconcile at every document start decides from the `kt_last_open` witness. Every outcome but rule 3
leaves kv equal to WebKit:

| # | Situation | The store |
|---|---|---|
| 1 | store unreadable, or `minReader` above this build | attaches nothing |
| 2 | WebKit unreadable (`hello nowk`) | facade off; reconciles nothing |
| 3 | no witness in WebKit, WebKit near-empty, the store holds a full set | snapshot first, adopt nothing, offer Put back of the snapshot; the follow-up gives nothing up (facade off) until a snapshot exists |
| 4 | witness neither in the store's history nor vouched for by the gap note | an older or facade-less build ran: adopt every difference, deletions included (conflicts "older build"); nothing refilled |
| 5 | witness known; the gap note names a missed op on the key (or a missed clear), and the store took no write of the key after it | the store missed that write: adopt |
| 6 | witness known; WebKit's whole manifest equals the store's state at one journal seq (a key the store wrote after an op it missed is read from that op on) | WebKit lost a suffix: would-repair counted, newer values to conflicts ("lag"), adopt |
| 7 | anything else | adopt; conflicts "unexplained"; counted |

Tests (`Tests/FPStoreTests`): `WireTests` (the facade's literals, hashes, hello and gap notes from
`Vectors/vectors.json`, and the gap note op by op as the facade must write it, each missed op's stamp `s`
and a missed clear's `c` included), `ReconcileTests` (every S2 reconcile row through the protocol on a fake
device, and the classifier on its own), `StoreTests` (the file, answers, journal, snapshots, conflicts, Put
back, timing), `FacadeTests` (the shipped `ktstore.js` run by JavaScriptCore against this store: no prompt
without the flag, migration, exact writes, native failures and the gap note, the repeated delete, the witness,
WebKit wiped and unreadable, Put back) and `KillTests` (a writer SIGKILLed mid-burst keeps every acknowledged
write). The Playwright store matrix runs the same `ktstore.js` in Chromium over `tests/lib/ktstore-mock.js`, a
JavaScript reference of this module: `STORE=shadow ./tests/run.sh`, and specs 119 and 120. KillTests starts
this test binary again through the `xctest` runner with `FPSTORE_KILL_DIR` set; in an ordinary run its child
test is skipped. The vectors come from JavaScript itself (the facade, plan task S3, must write its gap notes
as `noteAfter()` there does); after changing the facade's hash, literals or note:

```sh
node tests/tools/ktstore-vectors.js           # rewrite Vectors/vectors.json
node tests/tools/ktstore-vectors.js --check   # exit 1 if the committed file is stale
```

## FPHost: the store in the app

FPHost binds the store to the shell's web view (plan task S5) and fetches the policy file (S7, the shell half).
Everything runs on the main thread, where WebKit calls the UI delegate and the message handler; store work the
page does not wait on goes to a utility queue.

| File | Holds |
|---|---|
| `StoreAttach.swift` | `StoreAttach.shared`: `install(webView:pageFolder:)` (from `capacitorDidLoad`) puts KTUIProxy in front of Capacitor's UI delegate and checks it is the delegate; only then does it add the facade's two document-start scripts (the flag, then `ktstore.js`, main frame only) and the async `ktStore` handler. A Debug build's own document-start scripts (`DebugOptions`, the `-fpOffline` fence among them) go in before any of those checks, once per web view, so a launch whose check fails (`-fpBreakProxy`, no UI delegate, KTUIProxy not taking the delegate's place, `ktstore.js` missing) still runs inside the fence; on the bound path they stand after Capacitor's scripts and before the flag (host-1). At each document start (the facade's `hello`) the gate decides first: Storage's Native copy switch (`fp.store.off`), the policy file's `store.facade`, a store crash verdict for this (shell build, page build) pair, a launch after a document that never finished booting (`StoreGate`); off means hello is answered off without touching the store. Otherwise the store breaker is armed and the store answers; `bootDone` disarms it. The breaker and the crash verdicts are one record, `FPStore/breakers.json`, written atomically at every change before the page goes on (a copy in UserDefaults is read only when the file does not: UserDefaults reaches its disk later, through cfprefsd, and an app killed and installed again soon after came back to an older record there). Bound to the web view by weak reference: a newer web view takes over and the older one is detached (`sceneConnected`, `sceneDisconnected`). A checkpoint and the day's snapshot when the app goes to the background. `status()` is what Storage shows. From build 61 `firstFrameRoom()` gives SceneDelegate the first frame's room: the owner's `kt_theme` as the store holds it (`heavyweight` or `dark` exactly, read once inside the store's marker, nothing written), nil while the store is not ready, no page is bound or StoreGate is off for the page being served (the store may lag WebKit then). From build 63 its Debug `-fpOffline` script is also the offline fence (below). |
| `KTUIProxy.swift` | The UI delegate proxy: forwards alert, confirm, prompt and createWebViewWith (and, through `responds(to:)`/`forwardingTarget(for:)`, every other method) to Capacitor's handler, so Capacitor's own synchronous prompts (the CapacitorHttp check) still work; answers a `\u0001KT1 ` prompt only from the main frame of a `capacitor://` page, and never forwards one (Capacitor would show it as an alert) |
| `StoreMarker.swift` | The store's crash marker, `FPStore/store.marker`: a state byte set around every store operation with `pwrite` on a descriptor kept open, so a process that dies inside one leaves it set; the next launch turns the facade off for that pair (and leaves the store closed) until a new shell or page build, or the owner clears it |
| `PolicyFetch.swift` | `FPPolicy.shared`: `policy.json` from GitHub Pages (beside build.txt) at launch (`start()`, from SceneDelegate's connection) and on foreground, at most every 15 minutes; posts `FPPolicy.changed` (native screens follow at once; the store reads `effective` at each document start). From build 61 the last good copy and the fetch stamps live in `Application Support/FPShell/policy-state.json`, written atomically and read first, with a copy in UserDefaults `fp.policy` (build 60 reads only this one) read only when the file does not; a file that could not be written while protected data is available is removed, so the next launch reads the copy. `fetchIfDue(force:done:)` serves About's "Check the switches now" (ShellBridge's `status {refresh: true}`) |
| `SharedURLCache.swift` | Build 63: the process's shared URL cache keeps nothing: `atLaunch()` makes a URLCache of no capacity the shared one (`install()`, its own folder `fp-no-url-cache`, never swept) and removes the old cache's files (`removeOldFiles()`; see below) |
| `StoreProbe.swift` | Debug builds only: the scenario runner's hands inside the app (`-fpProbe <steps>`), for tests/native-store.sh. From build 61 its `sceneCycle` step replays a reconnect through `StoreProbe.sceneReplay`, which the App sets to SceneDelegate's own teardown and connection |
| `StoreTestQuit.swift` | Storage's "Test: quit after next save" (TestFlight and Debug builds): the arm (a write or remove of one of the keys the page names, within ten minutes) and the record kept beside the store across the quit (`FPStore/testquit.json`), which the next launch's first document start completes with what it found (in step, or the keys WebKit lost that the store kept) |
| `ShellFlagScript.swift` | `window.__FP_SHELL` for this binary (FPCore `ShellFlag`): `screens` as FPUI's ShellBridge works them out from ScreenGate when the web view is set up (the page never reads it; each hello's answer is what counts) and, in a Debug build, `dev` from the test tools' `-devNav <route>`, `-devTheme <room>` and `-fpApiBase <origin>` (the coach's stand-in API). From build 61 the flag carries `tabs` (the first frame's tab and the bar's guess, `ShellLaunch.flag`) only when the scene's root is a tab root, and `Dev.openURL(arguments:)` reads SceneDelegate's `-fpOpenURL`. Every Debug reader (`Dev(arguments:)` included) sits inside `#if DEBUG` itself: an unused function is not stripped from a Release build, whose strings would carry its launch arguments |

**Settings > About > Storage** (plan task S6). The page reads and acts on the store through the TrovoStore plugin
(`ios/App/CapApp-SPM/Sources/CapApp-SPM/TrovoStorePlugin.swift`), which reaches StoreAttach through
`StoreHostAdapter` in `AppDelegate.swift` (CapApp-SPM cannot depend on FPKit): `status()` (StoreAttach's status
plus whether the test is offered), `conflicts({limit})`, `putBack({conflicts | snap | wipe, preview})` (staged Put
back makes the plugin reload the page, so the facade writes the values into WebKit before the page's first script),
`setSwitch({on})` (the Native copy switch; on also clears the store's crash verdicts), `exportCopy()` (the store as
one JSON file, handed to the share sheet; never a `supero-backup-*` name) and, where `TrovoStorePlugin.testKillAllowed`
(a Debug build, or a TestFlight install's sandbox receipt), `testKill({arm, keys})`. The page shows the row only with
the shell's flag and the plugin.

The page's `bootDone` (the end of its boot, whatever painted first; it also sends the OTA confirm when the first
render was the coach route) reaches StoreAttach through the TrovoShell plugin (plan task C5: `ShellBridge` hands it to
`environment.bootDone`, which `AppDelegate.swift` points at `StoreAttach.bootDone`). The OTA confirm no longer stands in
for it (`.trovoOtaConfirmed` is still posted, and nothing listens): a document that paints but never finishes its boot
now arms the store breaker as the plan says.

A new store gets `minReader` 60, so a build numbered below 60 refuses its own store from its second launch
(attach nothing, "minReader"). Release builds take release-ios.sh's number (build 60 was the first); the native
tools build through `tests/tools/fp-build.sh` as build 61 at least (the project's own number when higher).

Debug launch arguments (never read by a Release build): `-fpStoreSwitch on|off`, `-fpClearVerdicts`,
`-fpClearBreaker`, `-fpBreakProxy`, `-fpIgnoreBootDone`, `-fpIgnoreMarker`, `-fpNoWebKit`, `-fpOffline`,
`-fpProbe <steps file>` with `-fpProbeLog <name>`, `-fpPolicyFile <path>`, `-fpPolicyEvery <seconds>`, and the
tools' `-devNav <route>` / `-devTheme <room>` (into `window.__FP_SHELL.dev`: test-native.sh and
screenshots/shoot.py drive the page's dev-nav hook with them instead of writing `kt_dev_nav` into WebKit's file) and
`-fpApiBase <origin>` (`dev.api`: the coach's stand-in for the Messages API on the loopback, see
[The coach's API base](#the-coachs-api-base-in-a-test-launch)).
`-fpOffline` keeps the page's own update check off, fences every other page fetch off the loopback (build 63: below),
makes the stream transport refuse the real API's URL `offline` and, without `-fpPolicyFile`, fetches no policy file either:
the compiled defaults are in force for the launch (every piece on, whatever the phone's last good copy says), so from
build 61 an iOS 26+ phone takes the tab root unless its own data turns `tabs` off. From build 61 `-fpPolicyFile` and
`-devNav` also act at the scene's connection before the root is decided (the policy file can pin the classic root;
the route's head is the first tab), and `-devTheme` right after it (the first frame's room, once the root is chosen),
beside SceneDelegate's own `-fpOpenURL`: see the screen bridge's Debug launch arguments above.

**The offline fence** (build 63). `-fpOffline`'s document-start script (`DebugOptions`, inside `#if
DEBUG`) refuses, after its GitHub Pages rule, every page fetch to an absolute http(s) URL whose host is not this device's
loopback (`127.0.0.1` or `localhost`, any port; `[::1]`, `127.0.0.2` and every other spelling refused, as `_coachApiURL`
and the transport's Debug allowlist refuse them). The host is read by `new URL(s, location.href)` (a string, a URL or a
Request), never by a prefix, so `127.0.0.1.example.com` and `localhost@example.com` are refused, and so is a URL that does
not parse. The refusal is what the page meets on a phone with no connection, CapacitorHttp's (enabled in
`capacitor.config.json`): a `Capacitor.Exception` (a plain Error where Capacitor is absent) with the message "The
Internet connection appears to be offline." and code `NSURLErrorDomain`, which every coach path reads as its network
failure. Relative, `capacitor://`, `data:`, `blob:` and loopback URLs go to the fetch underneath (kept as
`__fpCapFetch`) with the page's own arguments, the same objects, a tool's
`STUB_JS` sits on top and answers first, and `window.__fpOfflineFenced` counts the refusals (never the URL). Before it a
tool launch with the probe's key sent the page's own morning card to the real API, which answered 401.
`OfflineFenceTests` runs the script in a WKWebView over a stand-in fetch (refused and passed URLs in all three forms, the
refusal Capacitor's own `Exception` where a stand-in of Capacitor 8.3.1's is up, the passed arguments handed down whole,
a stub on top), `StoreAttachTests.testTheOfflineScriptIsTheFence` holds its text,
`StoreAttachTests.testTheOfflineFenceIsInEveryWebViewWhicheverCheckEndsTheBinding` holds it in the web view on each of
install()'s four early returns and on the bound path (once, before the flag), and `tests/tools/launch-safety.py` fails
without it. The fonts' network fallback (`@font-face` srcs on GitHub Pages, no key) is not a fetch and stays outside.

**The shared URL cache** (build 63). CapacitorHttp sends the page's own requests on `URLSession.shared`, whose cache
kept each one in `Library/Caches/app.kt.trainer/Cache.db` (and its WAL, larger bodies under `fsCachedData`) since
CapacitorHttp was enabled: the request with its `x-api-key` and whole body, and the answer (the API's non-streamed
answers carry no Cache-Control), and Disconnect and Clear Chat History never touched it. Builds 61 and 62 still keep it;
no page can reach it. At launch, before any URLSession exists (`SharedURLCache.app.atLaunch()`, the
first thing `didFinishLaunching` does), the app makes a URLCache of no capacity the shared one and removes `Cache.db`,
`Cache.db-wal`, `Cache.db-shm` and `fsCachedData` from its own Caches folder (`Library/Caches/<bundle id>`), nothing
else; each removal is logged by its file name (category `cache`), and a failure never stops the launch. Nothing the app
does needs that cache: the page's files come from the capacitor scheme handler,
WebKit's cache is another, and the policy fetch and the stream transport are ephemeral. `SharedURLCacheTests` (the
removal taking exactly the old files, once; a failed removal said and the launch going on; the shared cache of no
capacity; a request on the loopback kept whole by a default cache and not at all by this one, through `URLSession.shared`
and a `.default` session alike) holds it, and native-chat's `typing` plants an old cache and allows no cached request.

**A background launch can boot the page.** A watch message or a Health delivery can launch the phone app with no one
looking. The hub answers the watch from its cache either way, and the web view may never load; but UIKit can also
connect the scene in the background, and then the page boots and says hello (seen on the iOS 26.5 simulator after a
watch wake with the app killed: the store attached, in step, the breaker disarmed at bootDone, the marker idle). Both
cases happen (`docs/notes/shell.md`'s watch bullet says so too). The device checklist should cover a watch wake and a Health
delivery with the app killed, then Storage for breaker trips and crash markers.

### tests/native-store.sh

The store on the real App target and the real page, scenario by scenario, on the iOS 26.x and 27.0
simulators (the phone of each runtime's first paired iPhone + Watch, by UDID): migration, a write while the
web view is out of the window, background and back, a WebContent kill, a launch without the facade, WebKit
unreadable, a checkpoint and snapshots racing page writes, the policy file, the store breaker, a planted
crash marker, no flag without a verified proxy, a scene disconnect and reconnect, an OTA page staged and
served, WebKit wiped and Put back, Settings > About > Storage through the real TrovoStore plugin (Put back of a
value an older build replaced, the test quit and its report, the Native copy switch across launches, the sheet and
Export a copy), the SIGKILL sweep, and with `--downgrade` the 59 <-> 60 drill on build 59 built at its own commit. `tests/tools/native-store.py` reads WebKit's and the store's SQLite files and
decides. See the header of `tests/native-store.sh` for its options.

## In the app

`App.xcodeproj` references this folder as a local package (an `XCLocalSwiftPackageReference` beside CapApp-SPM's), and
the App target depends on FPCore, FPStore, FPHost and FPUI, linked statically into the app like CapApp-SPM. Only the App
target's two configurations moved to iOS 17.0. The project level stays at 15.0 because `cap sync` writes CapApp-SPM's
`.iOS(.v15)` from the first `IPHONEOS_DEPLOYMENT_TARGET` in `project.pbxproj`; the widget (16.2), the share extension
(15.0) and the watch targets keep theirs. `AppDelegate.swift` imports FPCore, FPHost and FPUI and holds all of the App
target's side of FPKit (objectVersion 60 means hand-edited file references, so no new App-target source files):
from build 63 `didFinishLaunching` starts with `SharedURLCache.app.atLaunch()`, before any URLSession exists;
`instanceDescriptor()` sets `hasInitialFocus = false` (the shell owns focus), `webView(with:configuration:)` returns
`ShellWebView`, and `capacitorDidLoad` binds `ShellBridge` (the root decision and the flag's `screens` and `tabs` from
it), installs StoreAttach, registers TrovoShell and TrovoStore through their host adapters, adds `ShellBridge.lineScript`
right after TrovoShell's own script (build 66, PageLine: never before it) and forwards
`FPPolicy.changed` to the native screens (from build 63 it sets `URLStreamTransport.shared` as the bridge's
`coachTransport` before `install` decides the flag's `features`, passes them to the flag script, and
`ShellHostAdapter.shellCallback` takes the plugin's callback method to `ShellBridge.pageCallback`); the SceneDelegate
starts the policy fetch and lets the store and the screens
go when a scene disconnects.

From build 61 `Info.plist` names no main or scene storyboard (`UIMainStoryboardFile` and `UISceneStoryboardFile` are
gone; `UILaunchStoryboardName` stays; `Main.storyboard` is still compiled, and nothing references it; never put either
key back: with a scene storyboard UIKit builds its own window around Main.storyboard's SuperoViewController before the
connection runs) and the SceneDelegate builds the window and its root in code at each connection (CLAUDE.md, "Scene
lifecycle"): it starts the policy (once per process: a replayed connection's start does nothing) and rebinds the store,
parks the connection's URLs for the page's boot read, makes the one SuperoViewController with its `ShellLaunch` (the
first frame's tab, `ShellTabs.firstTab`, and the bar's guess, `RootTabController.predicted(screen:)`) and loads its
view, so `ShellBridge.install(..., launch:)` decides the root before the page loads; it reads the first frame's room (a
Debug `-devTheme`, else `StoreAttach.firstFrameRoom()`: the store's `kt_theme`, or, where the store cannot say (its gate
off: after a start that was cut short, the device switch, the policy, a verdict), the room of the last TabsModel drawn,
UserDefaults `fp.room.last` (build 66); else Heavyweight), builds the tab root inside the `tabs` short
section and hands it to `ShellBridge.adopt(root:)` (or keeps build 60's classic root, the SuperoViewController itself),
sets the root once and only then calls `makeKeyAndVisible()`. Its one `.trovoDeepLink` observer hands warm links to
`ShellBridge.deepLink`; the teardown removes it, lets the store and ShellBridge go, sets `ShellWebView.sceneEnding` and
lets go of the window and the page.

Adding the package changed `originHash` in
`App.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`, and Xcode then re-resolved every
pin, moving `ion-ios-filesystem` (the Filesystem plugin's library, `from: "1.1.1"`) from 1.1.2 to 1.1.4.
The committed file keeps the pins as they were under the new hash. If a later change to the package graph
rewrites the file again, keep the pins unless that change means to move them. The hash also depends on the
checkout's path: a build in another worktree or checkout rewrites `originHash` (and Xcode may move
`ion-ios-filesystem` to 1.1.4 with it), so put the file back with `git checkout` before committing there, and
at the merge resolve once in the main checkout and commit that file with the `ion-ios-filesystem` pin chosen
deliberately (a dirty tree stops ./publish.sh).

## Testing

From the repo root:

```sh
swift test --package-path ios/App/FPKit
```

**Inside iCloud Drive** (this repo lives in `~/Documents`), that stops at CodeSign with "resource fork,
Finder information, or similar detritus not allowed". iCloud flags every `*.xctest` folder as a package,
and SwiftPM signs Mac debug test bundles to give them the debugger entitlement. Either keep the build
folder outside iCloud, once per checkout, in the folder the native tools name for it (`main` for the main checkout,
else the worktree's folder name with dashes for its spaces: `fp_tree_name` in `tests/tools/simlock.sh`), from the
repository's root:

```sh
n=$(bash -c '. tests/tools/simlock.sh && fp_tree_name')
rm -rf ios/App/FPKit/.build
mkdir -p ~/Library/Caches/FPKit/"$n"
ln -s ~/Library/Caches/FPKit/"$n" ios/App/FPKit/.build
```

or skip that signing step:

```sh
swift test --package-path ios/App/FPKit --disable-get-task-allow-entitlement
```

CI runners are not in iCloud and need neither. If the link's folder is ever deleted, SwiftPM fails with
"couldn't be saved in the folder": run the four lines again.

The iOS build of every target, which compiles FPHost and FPUI (no simulator boots; run it in this folder):

```sh
xcodebuild -scheme FPKit-Package -destination 'generic/platform=iOS Simulator' build
```

Every test target on an iOS simulator (FPCoreTests, FPStoreTests less KillTests, which is macOS only,
FPHostTests: KTUIProxy in a real WKWebView, the crash marker, the policy fetch and its file, StoreAttach's first frame's
room, build 63's offline fence and shared URL cache; and FPUITests: the chat's views, renders, composer, photo and
press areas on the coach
fixtures, the screen bridge, the tab root and the bridge under it, the shell's markers and switch, the Coach tab's view,
store and renders on the coachHome fixtures, build 63's stream transport, its bridge and the live reply, and build 65's
native Settings: its store, its screens on the settings fixtures, the bridge and the overlay over it):

```sh
xcodebuild -scheme FPKit-Package -destination 'platform=iOS Simulator,id=<udid>' \
  -parallel-testing-enabled NO test
```

CI (`.github/workflows/ios-build.yml`) builds the app, runs `swift test` on macOS (job `fpkit-mac`) and both commands
above (job `fpkit-ios`) with Xcode 27.1 on GitHub's `xcode-27` image (generally available
since 2026-10-15 by GitHub's changelog; runner-images' README still badges it a preview), and runs the iOS tests again
on `macos-26` (`macos-latest`: Xcode 26.x and iOS 26.x runtimes only; `xcode-27` has no iOS 26 runtime). Xcode 27.1
built the app until 2026-11-03, when the App Store moved the owner's Mac to Xcode 27.2; `xcode-27` has only 27.2's RC,
so CI stays on 27.1 until it carries 27.2's release (`XCODE_SHIP` in the workflow). The whole iOS
suite runs on two runtimes, in sixteen parts, each on its own runner and an iPhone 17 Pro: eight groups, `renders`
(`CoachHomeRenderTests`, `CoachRenderTests`), `tabs` (`ShellBridgeTabsTests`, `RootTabControllerTests`), `stack`
(`ScreenHostTests`, `CoachHomeStoreTests`, `CoachHomeViewTests`), `live` (build 63's live reply and stream:
`CoachLiveTests`, `ChatLiveScrollTests`, `LiveRenderTests`, `StreamTransportTests`, `StreamBridgeTests`,
`ComposerTests`, `StreamFixtureTests`), `settings` (the four classes of native Settings), `log` (the five of the native
Log), `workout` (the five of the native workout and the four of native Progress) and `rest` (every other test: it skips
exactly the named classes, so a new class always runs somewhere), each on iOS 27.0 built by Xcode 27.1 and, as
`renders-26`, `tabs-26` and so on, on iOS 26.5 built by Xcode 26.6 (the tab root and the native Coach tab support iOS 26
and later, FPKit iOS 17 and later). 27.0 is the runtime the Mac's gates run: the image also has 27.1, which no gate has run yet, and
`fpkit-sim.py` takes exactly the runtime a part names (saying which newer one it left out); 26.0 to 26.4 run in no part.
A 26 part tests iOS 26.5's own UIKit, SwiftUI and WebKit and its linked-on-or-after checks
(Xcode 26.6 links against the iOS 26.5 SDK, the runtime's own, and the runtime knows no later SDK, so the checks read as
they do for the app linked against 27.x); the compiler and the SDK's Swift code built into the client (`@inlinable`,
`@_alwaysEmitIntoClient`, `@backDeployed`) are Xcode 26.6's, not the app's. So FPKit must keep compiling with Xcode
26.6, which cannot compile an API only the iOS 27 SDK declares, even behind `#available`, and the shipped pair, the Mac's
own Xcode build on iOS 26.x, runs on the Mac: every FPKit iOS gate runs the whole suite on iOS 26.5 and 27.0 with the
Xcode the app ships with, before every merge that touches FPKit (`docs/notes/testing.md` says so too; `tests/tools/fpkit-gate.sh`
runs it, on iOS 27.2 as well).
`.github/scripts/fpkit-parts.sh` is the one place that names the classes and each part's runtime; it makes the parts
from the groups, so no group runs on one runtime alone. Its own test and `fpkit-sim.py`'s (`.github/scripts/*-test.sh`,
also run by hand: `bash .github/scripts/fpkit-parts-test.sh`) run first in every part. A named class that no longer
exists, a matrix row missing, extra, on another runtime or with its `ios` unquoted (GitHub reads 27.0 as the number 27),
a part that runs no test or a named class that ran none fails the job; a part whose test step passes 22 minutes warns
that it is time to rebalance or split again. By 16ee484's parts, a runner's test step is about 2.3 minutes of building
plus 2.8 times a calm Mac's seconds for its classes; with H10's and H11's tests a calm Mac takes about 200 s for
`renders`, 230 for `tabs`, 200 for `stack` and 95 for `rest`, so 7 to 13 minutes a part on either runtime. A run takes
eighteen macOS runners and GitHub runs five macOS jobs at once below its Enterprise plan, so the parts run in four waves.
Build 63's classes ran in `rest` until it reached 22.2 minutes on CI on 1 Dec (3225ae5; a calm Mac 271 s for rest on iOS
27.0): from build 64 its live-reply and stream classes are the `live` group (150 of those seconds), and the others
(FPCore's other stream tests, `ShellWebViewLoadTests`, `OfflineFenceTests`, `SharedURLCacheTests`) stay in `rest`.
Builds 65 to 68 brought `rest` to 1,340 s of the Mac's, more than three times any other part (18.7 minutes on 26.5 on 27
Dec, and on 27.0 the step's 30 minutes ended it every time): on 29 Dec the native screens' classes became `settings`,
`log` and `workout`, and `rest` is back at about 250. A new screen's classes join the lightest of the three or make a
group of their own; left in `rest` they bring it back there.

Timing in the bridge's tests (the cases GitHub's runners failed until 0c51f91). `ShellBridgeTests` and
`ShellBridgeTabsTests` build their bridges with `ShellBridgeTests.patient` (`LinkState.Config(helloDeadline: 3600)`):
the contract's 15 s hello deadline runs from the document's start and these cases say hello by hand once the stand-in
page has loaded, so a slow load would say it late and trip every piece `no-hello` (read as `breaker`; under a tab root
the scene falls back). A case about the deadline passes its own config (test 17). A case about what follows a timeout
makes the timeout by hand, `PageLink.timeOutInFlight(name)` once the page has the intent (`inFlightName`), and never
scales the clock (`timeoutScale`) under answers it waits for: scaled down, the confirming ping and the restates run out
too on a loaded machine. A stand-in page keeps its never-answered promises referenced (`window.__pending`), or WebKit
ends the call when the page's collector takes them. FPUITests' own `get()` (`ThrownErrors.swift`) reports a refusal
thrown out of a case in its own words; Xcode's host otherwise names the last error its throw hook saw (CI's
'InvalidTransition' and 'Client not entitled'). `annotate-xc.sh`'s "started and never finished" is not proof of a crash:
read it with the failure-line counts.

Waits that run out say what they saw (`Tests/FPUITests/WaitDiagnostics.swift`). This is logging, not a cure: test08's
failure of 1 Dec on CI (run 46582929937, "never: the push done") has no known cause. `ShellBridgeTabsTests`' polled
waits (`until`, `expect`, `timeOut`) keep their condition, bound, 20 ms poll and Date() deadline; each poll is stamped on
three clocks, and a wait that runs out keeps its words and adds one bracket of numbers: its length on the wall clock, the
uptime clock (stops in sleep) and the continuous clock, its polls, its longest gap between two polls and when in the wait
it began, ScreenHost's state read at the deadline (`describe()`'s busy, ops and stack fields and the link's queue) and the
watchdog's first capture of the main thread, with where the poll loop stood. A gap between two polls counts whatever the
wait's condition awaits, and many conditions read the stand-in page (`evaluate`, 5 s times the CI factor) with the main
thread free, so each capture says `in ok()` (the condition was awaiting) or `between polls` (the main thread did not come
back to the loop). Read it so: wall far above up, the wall clock jumped; a longest gap near the bound with `between
polls`, the main thread stood still, and the capture and the `FPWATCH` lines say where; with `in ok()`, the condition
itself was slow (a page read that did not answer), not the main thread; neither, the main thread ran and the awaited
state never came, and the host's state says which. The watchdog is a background thread that works only while a
wait runs: when the wait's last poll is 5 s old on the uptime clock (again at 15 s and 30 s of the same silence) it
suspends the main thread for a moment, reads its registers, walks its frame pointers into a buffer allocated before and
resumes it. Between the suspend and the resume it must allocate nothing, take no lock and print nothing (the main thread
may hold malloc's, dyld's or the Swift runtime's lock): frames are named (dladdr) and printed only after, one write a
line. A capture never fails a case. `.github/scripts/annotate-xc.sh` makes a log's `FPWATCH` lines one notice a job
("poll silences", also for a run that passed: `--silences`), and `WaitDiagnosticsTests` (parts `rest` and `rest-26`;
the notice leaves its silences out) holds the bracket's text, a wait whose main thread is held 9.5 s on purpose, which
still passes and whose capture must name the function that held it, between polls, and one whose condition awaits 9 s,
whose capture must say `in ok()`. From build 64 the shell's answer to each page message a case sends (`message`) is
such a wait too, 30 s times the CI factor: one that never comes fails its case with `never: the shell's answer to
<method>` and the bracket (on 1 Dec, under a load near 400, test06 waited 27 minutes in an unbounded `message` and the
allowance did not end it); test49 holds the bound, and no `message` may sit inside a wait's condition.

`.build` (SwiftPM's build folder, or the link to it) is ignored by the root `.gitignore`. xcodebuild leaves
an empty `.swiftpm/` folder here, which git does not see.
