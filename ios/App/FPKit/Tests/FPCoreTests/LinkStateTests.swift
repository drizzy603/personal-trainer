import Foundation
import XCTest
import FPCore

/// The link state machine (C4 acceptance): the 15 s hello deadline, the 3-failure breaker, and the reset
/// on a new page build.
final class LinkStateTests: XCTestCase {
    private let shell = ShellContract(shell: "60", screens: ["coach"])
    private let t0 = Date(timeIntervalSince1970: 1_791_500_000)
    private let send = Intent.coachSend(text: "hi", image: nil, usePending: nil, nonce: "n1")
    private let ok = IntentOutcome.done(IntentReply(json: ["ok": true]))

    private func hello(_ page: String = "P1", boot: String? = "b1", v: Int = 1) -> HelloRequest {
        HelloRequest(v: v, page: page, screens: ["coach"], boot: boot)
    }

    private func linked(_ page: String = "P1", boot: String = "b1") -> LinkState {
        var s = LinkState(shell: shell)
        _ = s.documentStarted(pageBuild: page, at: t0)
        _ = s.hello(hello(page, boot: boot), ownChecks: ["coach"], at: t0 + 1)
        return s
    }

    private func trips(_ fx: [LinkEffect]) -> [Trip] {
        fx.compactMap { if case .screenOff(_, .tripped(let t)) = $0 { return t } else { return nil } }
    }

    // MARK: The hello deadline

    func testHelloWithinTheDeadlineLinks() {
        var s = LinkState(shell: shell)
        XCTAssertEqual(s.phase, .idle)
        XCTAssertEqual(s.documentStarted(pageBuild: "P1", at: t0), [])
        XCTAssertEqual(s.phase, .awaitingHello)
        XCTAssertEqual(s.waitedForHello(at: t0 + 5), 5)
        XCTAssertEqual(s.helloDeadline(from: t0 + 5), t0 + 15)
        let (reply, fx) = s.hello(hello(), ownChecks: ["coach"], at: t0 + 2)
        XCTAssertEqual(reply, HelloReply(v: 1, screens: ["coach"]))
        let link = LinkState.Link(boot: "b1", bootFromPage: true, v: 1, page: "P1", screens: ["coach"])
        XCTAssertEqual(fx, [.linked(link)])
        XCTAssertEqual(s.link, link)
        XCTAssertTrue(s.isLive("coach"))
        XCTAssertEqual(s.liveScreens, ["coach"])
        XCTAssertNil(s.waitedForHello(at: t0 + 100))
        XCTAssertNil(s.helloDeadline(from: t0 + 100))
        XCTAssertEqual(s.tick(at: t0 + 100), [], "a linked document has no deadline")
    }

    func testNoHelloInFifteenSecondsTurnsTheScreensOffForThePageBuild() {
        var s = LinkState(shell: shell)
        _ = s.documentStarted(pageBuild: "P1", at: t0)
        XCTAssertEqual(s.tick(at: t0 + 14.9), [])
        let fx = s.tick(at: t0 + 15)
        XCTAssertEqual(trips(fx).map(\.reason), [.noHello])
        XCTAssertEqual(fx.last, .bookChanged)
        XCTAssertEqual(s.phase, .unlinked(.noHello))
        XCTAssertEqual(s.book.trip(screen: "coach", pageBuild: "P1")?.detail, "no hello within 15 s")
        XCTAssertEqual(s.tick(at: t0 + 30), [], "once")
        // a hello after the trip forms the link with no screens
        let (reply, _) = s.hello(hello(), ownChecks: ["coach"], at: t0 + 20)
        XCTAssertEqual(reply.screens, [])
        XCTAssertEqual(reply.v, 1)
        XCTAssertFalse(s.isLive("coach"))
        XCTAssertEqual(s.link?.screens, [])
    }

    /// Only foreground time counts: a launch sent to the background mid-boot never trips it.
    func testOnlyForegroundTimeCounts() {
        var s = LinkState(shell: shell, foreground: false)
        _ = s.documentStarted(pageBuild: "P1", at: t0)
        XCTAssertNil(s.helloDeadline(from: t0))
        XCTAssertEqual(s.tick(at: t0 + 600), [], "ten minutes in the background")
        XCTAssertEqual(s.setForeground(true, at: t0 + 600), [])
        XCTAssertEqual(s.setForeground(true, at: t0 + 601), [], "no change, nothing to do")
        XCTAssertEqual(s.tick(at: t0 + 610), [])
        XCTAssertEqual(s.setForeground(false, at: t0 + 612), [])
        XCTAssertEqual(s.waitedForHello(at: t0 + 2000), 12)
        XCTAssertEqual(s.setForeground(true, at: t0 + 2000), [])
        XCTAssertEqual(s.helloDeadline(from: t0 + 2000), t0 + 2003)
        XCTAssertEqual(s.tick(at: t0 + 2002.5), [])
        XCTAssertEqual(trips(s.tick(at: t0 + 2003)).count, 1)
        // leaving the foreground past the deadline trips at that moment
        var t = LinkState(shell: shell)
        _ = t.documentStarted(pageBuild: "P1", at: t0)
        XCTAssertEqual(trips(t.setForeground(false, at: t0 + 16)).count, 1)
        // a clock that goes back never counts as time waited
        var u = LinkState(shell: shell)
        _ = u.documentStarted(pageBuild: "P1", at: t0)
        XCTAssertEqual(u.waitedForHello(at: t0 - 60), 0)
    }

    func testLateHelloIsAMissEvenWithoutATick() {
        var s = LinkState(shell: shell)
        _ = s.documentStarted(pageBuild: "P1", at: t0)
        let (reply, fx) = s.hello(hello(), ownChecks: ["coach"], at: t0 + 16)
        XCTAssertEqual(trips(fx).map(\.reason), [.noHello])
        XCTAssertEqual(reply.screens, [])
        XCTAssertEqual(s.link?.screens, [])
        XCTAssertEqual(s.book.trip(screen: "coach", pageBuild: "P1")?.at, t0 + 16)
    }

    /// The shell could not tell the build at the document start: the trip is kept under no build, and
    /// the late hello that names the build trips again under it, rather than clearing it as a new build.
    func testLateHelloIsAMissWhenTheBuildWasUnknownAtTheStart() {
        var s = LinkState(shell: shell)
        _ = s.documentStarted(pageBuild: nil, at: t0)
        XCTAssertEqual(trips(s.tick(at: t0 + 15)).count, 1)
        XCTAssertNotNil(s.book.trip(screen: "coach", pageBuild: nil))
        let (reply, fx) = s.hello(hello("P1"), ownChecks: ["coach"], at: t0 + 16)
        XCTAssertEqual(reply.screens, [])
        XCTAssertFalse(fx.contains(.breakersReset(pageBuild: "P1")), "the page's own trip is not another build's")
        XCTAssertEqual(trips(fx).map(\.reason), [.noHello])
        XCTAssertEqual(fx.last, .bookChanged)
        XCTAssertEqual(s.book.trip(screen: "coach", pageBuild: "P1")?.reason, .noHello)
        XCTAssertFalse(s.isLive("coach"))
    }

    func testHelloBeforeAnyDocumentStartAndWithoutABoot() {
        var s = LinkState(shell: shell)
        let (reply, _) = s.hello(hello(boot: nil), ownChecks: ["coach"], at: t0)
        XCTAssertEqual(reply.screens, ["coach"])
        XCTAssertEqual(s.documents, 1)
        XCTAssertEqual(s.link?.boot, "doc-1")
        XCTAssertEqual(s.link?.bootFromPage, false)
        XCTAssertEqual(s.pageBuild, "P1")
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 1, boot: "b-anything", decoded: true, at: t0).verdict, .apply,
                       "a link whose hello named no boot cannot tell a model's")
        XCTAssertEqual(s.documentStarted(pageBuild: "P1", at: t0 + 5), [.documentGone(boot: "doc-1")])
        XCTAssertEqual(s.hello(hello(boot: nil), ownChecks: ["coach"], at: t0 + 6).effects.last, .linked(LinkState.Link(
            boot: "doc-2", bootFromPage: false, v: 1, page: "P1", screens: ["coach"])))
    }

    func testRefusedContract() {
        var s = LinkState(shell: shell)
        _ = s.documentStarted(pageBuild: "P1", at: t0)
        let (reply, fx) = s.hello(hello(v: 0), ownChecks: ["coach"], at: t0 + 1)
        XCTAssertEqual(reply, HelloReply(v: 0, screens: [], why: "no-version"))
        XCTAssertEqual(fx, [])
        XCTAssertEqual(s.phase, .unlinked(.refused(.noVersion)))
        XCTAssertFalse(s.isLive("coach"))
        XCTAssertNil(s.link)
        XCTAssertEqual(s.tick(at: t0 + 60), [], "a refused page is not a missing hello")
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 1, boot: "b1", decoded: true, at: t0 + 2).verdict, .notLive)
        XCTAssertEqual(s.intentFinished(.ping, boot: "b1", outcome: .failed(.timeout), at: t0 + 2), [])
    }

    /// A reload while the page boots gives the new document its own 15 s; a document that ran out of
    /// time with no tick to see it is caught when the next one starts.
    func testEachDocumentHasItsOwnDeadline() {
        var s = LinkState(shell: shell)
        _ = s.documentStarted(pageBuild: "P1", at: t0)
        XCTAssertEqual(s.documentStarted(pageBuild: "P1", at: t0 + 10), [])
        XCTAssertEqual(s.tick(at: t0 + 20), [])
        XCTAssertEqual(trips(s.tick(at: t0 + 25)).count, 1)

        var missed = LinkState(shell: shell)
        _ = missed.documentStarted(pageBuild: "P1", at: t0)
        let fx = missed.documentStarted(pageBuild: "P1", at: t0 + 20)
        XCTAssertEqual(trips(fx).map(\.reason), [.noHello])
        XCTAssertEqual(missed.phase, .awaitingHello)
        XCTAssertEqual(missed.hello(hello(boot: "b2"), ownChecks: ["coach"], at: t0 + 21).reply.screens, [], "the page build tripped")

        var custom = LinkState(shell: shell, config: LinkState.Config(helloDeadline: 0.5))
        _ = custom.documentStarted(pageBuild: "P1", at: t0)
        XCTAssertEqual(trips(custom.tick(at: t0 + 0.5)).first?.detail, "no hello within 0.5 s")
    }

    // MARK: The breaker

    func testThreeFailedIntentsInARowTripTheScreen() {
        var s = linked()
        XCTAssertEqual(s.intentFinished(send, boot: "b1", outcome: .failed(.timeout), at: t0 + 2), [.bookChanged])
        XCTAssertEqual(s.intentFinished(send, boot: "b1", outcome: .failed(.timeout), at: t0 + 3), [.bookChanged])
        XCTAssertEqual(s.intentFinished(.coachStop, boot: "b1", outcome: ok, at: t0 + 4), [.bookChanged], "a success starts the count again")
        XCTAssertEqual(s.intentFinished(.coachStop, boot: "b1", outcome: ok, at: t0 + 4), [])
        _ = s.intentFinished(send, boot: "b1", outcome: .failed(.timeout), at: t0 + 5)
        _ = s.intentFinished(.coachRetry, boot: "b1", outcome: .failed(.page("exception")), at: t0 + 6)
        XCTAssertTrue(s.isLive("coach"))
        let fx = s.intentFinished(.coachBack, boot: "b1", outcome: .failed(.javascript("FPScreens is undefined")), at: t0 + 7)
        let trip = trips(fx).first
        XCTAssertEqual(trip?.reason, .failures)
        XCTAssertEqual(trip?.detail, "3 in a row: timeout, page exception, script error: FPScreens is undefined")
        XCTAssertEqual(fx, [.screenOff(screen: "coach", reason: .tripped(trip!)), .bookChanged])
        XCTAssertFalse(s.isLive("coach"))
        XCTAssertEqual(s.liveScreens, [])
        XCTAssertEqual(s.book.trip(screen: "coach", pageBuild: "P1"), trip)
        XCTAssertEqual(s.intentFinished(send, boot: "b1", outcome: .failed(.timeout), at: t0 + 8), [], "off already")
    }

    func testRefusalsAndAnswersFromAGoneDocumentNeverCount() {
        var s = linked()
        for _ in 0 ..< 5 { XCTAssertEqual(s.intentFinished(send, boot: "b1", outcome: .refused("busy"), at: t0), []) }
        for _ in 0 ..< 5 { XCTAssertEqual(s.intentFinished(.confirm(id: "c", yes: true), boot: "b0", outcome: .failed(.timeout), at: t0), []) }
        XCTAssertNil(s.book.screens["coach"])
        // the shell's own intents count against every live screen
        _ = s.intentFinished(.confirm(id: "c", yes: true), boot: "b1", outcome: .failed(.timeout), at: t0)
        XCTAssertEqual(s.book.screens["coach"]?.failures, 1)
        // and a refusal is an answer: the bridge works
        XCTAssertEqual(s.intentFinished(.confirm(id: "c", yes: true), boot: "b1", outcome: .refused("stale"), at: t0), [.bookChanged])
        XCTAssertEqual(s.book.screens["coach"]?.failures, 0)
    }

    /// A screen the host withdrew, or one that tripped, takes no more counts: a switch never leaves a
    /// trip behind that outlives it.
    func testIntentsForAScreenThatIsOffNeverCount() {
        var s = linked()
        _ = s.withdraw(["coach"])
        for _ in 0 ..< 4 {
            XCTAssertEqual(s.intentFinished(send, boot: "b1", outcome: .failed(.timeout), at: t0), [])
            XCTAssertEqual(s.intentFinished(.ping, boot: "b1", outcome: .failed(.timeout), at: t0), [])
            XCTAssertEqual(s.modelReceived(screen: "coach", rev: 1, boot: nil, decoded: false, at: t0).verdict, .notLive)
        }
        XCTAssertEqual(s.book, BreakerBook())
    }

    func testModelsUndecodableCountStaleRevsDrop() {
        var s = linked()
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 1, boot: "b1", decoded: true, at: t0).verdict, .apply)
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 1, boot: "b1", decoded: true, at: t0).verdict, .stale)
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 0, boot: "b1", decoded: true, at: t0).verdict, .stale)
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 2, boot: "b1", decoded: true, at: t0).verdict, .apply)
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 9, boot: "b0", decoded: true, at: t0).verdict, .otherBoot)
        XCTAssertEqual(s.modelReceived(screen: "settings", rev: 1, boot: "b1", decoded: true, at: t0).verdict, .notLive)
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 3, boot: nil, decoded: false, at: t0).effects, [.bookChanged])
        _ = s.modelReceived(screen: "coach", rev: 4, boot: nil, decoded: false, at: t0)
        let third = s.modelReceived(screen: "coach", rev: 5, boot: nil, decoded: false, at: t0)
        XCTAssertEqual(third.verdict, .undecodable)
        XCTAssertEqual(trips(third.effects).first?.detail, "3 in a row: undecodable model rev 3, undecodable model rev 4, undecodable model rev 5")
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 6, boot: "b1", decoded: true, at: t0).verdict, .notLive)
    }

    /// Intents and models each keep their own run: sends that keep failing trip the screen even while
    /// models still arrive, and models that never decode trip it even while intents work.
    func testEachKindKeepsItsOwnRun() {
        var s = linked()
        _ = s.intentFinished(send, boot: "b1", outcome: .failed(.timeout), at: t0)
        _ = s.intentFinished(send, boot: "b1", outcome: .failed(.timeout), at: t0)
        let model = s.modelReceived(screen: "coach", rev: 1, boot: "b1", decoded: true, at: t0)
        XCTAssertEqual(model.verdict, .apply)
        XCTAssertEqual(model.effects, [])
        XCTAssertEqual(s.book.screens["coach"]?.failures, 2, "a model is not an answer to a send")
        XCTAssertEqual(trips(s.intentFinished(send, boot: "b1", outcome: .failed(.timeout), at: t0)).first?.detail, "3 in a row: timeout, timeout, timeout")

        var m = linked()
        _ = m.modelReceived(screen: "coach", rev: 1, boot: nil, decoded: false, at: t0)
        _ = m.modelReceived(screen: "coach", rev: 2, boot: nil, decoded: false, at: t0)
        XCTAssertEqual(m.intentFinished(.coachStop, boot: "b1", outcome: ok, at: t0), [])
        XCTAssertEqual(m.book.screens["coach"]?.modelFailures, 2)
        XCTAssertEqual(m.modelReceived(screen: "coach", rev: 3, boot: "b1", decoded: true, at: t0).effects, [.bookChanged], "a model that decodes restarts the models' run")
        XCTAssertEqual(m.book.screens["coach"]?.modelFailures, 0)
        _ = m.modelReceived(screen: "coach", rev: 4, boot: nil, decoded: false, at: t0)
        _ = m.modelReceived(screen: "coach", rev: 5, boot: nil, decoded: false, at: t0)
        _ = m.intentFinished(.coachStop, boot: "b1", outcome: ok, at: t0)
        XCTAssertEqual(trips(m.modelReceived(screen: "coach", rev: 6, boot: nil, decoded: false, at: t0).effects).count, 1)
        XCTAssertFalse(m.isLive("coach"))
    }

    /// A trip holds across launches for its page build (the host keeps the book), and a new page build
    /// starts every breaker clean, from the document start or from the hello.
    func testTripHoldsAcrossLaunchesAndANewPageBuildResetsIt() {
        var s = LinkState(shell: shell)
        _ = s.documentStarted(pageBuild: "P1", at: t0)
        _ = s.tick(at: t0 + 15)
        let saved = s.book.encoded()

        var relaunch = LinkState(shell: shell, book: BreakerBook.decoded(saved))
        XCTAssertEqual(relaunch.documentStarted(pageBuild: "P1", at: t0 + 100), [], "the same page build: the trip stays")
        XCTAssertEqual(relaunch.hello(hello(), ownChecks: ["coach"], at: t0 + 101).reply.screens, [])

        var update = LinkState(shell: shell, book: BreakerBook.decoded(saved))
        XCTAssertEqual(update.documentStarted(pageBuild: "P2", at: t0 + 200), [.breakersReset(pageBuild: "P2"), .bookChanged])
        XCTAssertEqual(update.hello(hello("P2"), ownChecks: ["coach"], at: t0 + 201).reply.screens, ["coach"])
        XCTAssertTrue(update.isLive("coach"))

        var unknownAtStart = LinkState(shell: shell, book: BreakerBook.decoded(saved))
        XCTAssertEqual(unknownAtStart.documentStarted(pageBuild: nil, at: t0 + 300), [], "an unknown build clears nothing")
        let (reply, fx) = unknownAtStart.hello(hello("P2"), ownChecks: ["coach"], at: t0 + 301)
        XCTAssertEqual(fx.first, .breakersReset(pageBuild: "P2"))
        XCTAssertEqual(fx.last, .bookChanged)
        XCTAssertEqual(reply.screens, ["coach"])
        XCTAssertEqual(unknownAtStart.pageBuild, "P2")

        // the failure counts reset with the build too, of either kind
        var counting = linked()
        _ = counting.intentFinished(.coachStop, boot: "b1", outcome: .failed(.timeout), at: t0)
        _ = counting.modelReceived(screen: "coach", rev: 1, boot: nil, decoded: false, at: t0)
        var next = LinkState(shell: shell, book: counting.book)
        XCTAssertEqual(next.documentStarted(pageBuild: "P3", at: t0), [.breakersReset(pageBuild: "P3"), .bookChanged])
        XCTAssertNil(next.book.screens["coach"])

        // a record with nothing in it goes quietly
        var clean = linked()
        _ = clean.intentFinished(.coachStop, boot: "b1", outcome: .failed(.timeout), at: t0)
        _ = clean.intentFinished(.coachStop, boot: "b1", outcome: ok, at: t0)
        XCTAssertNotNil(clean.book.screens["coach"])
        XCTAssertEqual(clean.documentStarted(pageBuild: "P4", at: t0), [.documentGone(boot: "b1"), .bookChanged])
        XCTAssertNil(clean.book.screens["coach"])
    }

    // MARK: Documents, boots, switches

    /// Nothing is resent: when a document goes, its pending intents fail and its confirms close as stale.
    func testDocumentGoneOnReloadAndOnANewBoot() {
        var s = linked()
        XCTAssertEqual(s.documentStarted(pageBuild: "P1", at: t0 + 10), [.documentGone(boot: "b1")])
        XCTAssertEqual(s.phase, .awaitingHello)
        XCTAssertFalse(s.isLive("coach"))
        _ = s.hello(hello(boot: "b2"), ownChecks: ["coach"], at: t0 + 11)
        XCTAssertEqual(s.intentFinished(.coachStop, boot: "b1", outcome: .failed(.timeout), at: t0 + 12), [], "the old document's answer")
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 99, boot: "b1", decoded: true, at: t0 + 12).verdict, .otherBoot)
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 1, boot: "b2", decoded: true, at: t0 + 12).verdict, .apply, "revs start again per boot")
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 7, boot: "b2", decoded: true, at: t0 + 12).verdict, .apply)
        // a new boot that came without a document start seen: a new document all the same
        let (_, fx) = s.hello(hello(boot: "b3"), ownChecks: ["coach"], at: t0 + 20)
        XCTAssertEqual(fx, [.documentGone(boot: "b2"), .linked(LinkState.Link(boot: "b3", bootFromPage: true, v: 1, page: "P1", screens: ["coach"]))])
        XCTAssertEqual(s.link?.boot, "b3")
        XCTAssertEqual(s.documents, 3)
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 1, boot: "b3", decoded: true, at: t0 + 21).verdict, .apply)
        // the same boot again is a resync, not a new document
        XCTAssertEqual(s.hello(hello(boot: "b3"), ownChecks: ["coach"], at: t0 + 22).effects.count, 1)
        XCTAssertEqual(s.documents, 3)
        XCTAssertEqual(s.modelReceived(screen: "coach", rev: 1, boot: "b3", decoded: true, at: t0 + 23).verdict, .stale)
    }

    /// Build 62's review (F-R1): `documentsSaidHello` (hello's `doc`) counts the documents that said hello, each boot once
    /// at its first hello, and never a start that ended before its hello; `documents` still counts every start (the
    /// `doc-<n>` name of a hello with no boot). A new LinkState (a new web view: a scene's connection) starts at 0.
    func testHelloCountsTheDocumentsThatSaidHelloNotTheirStarts() {
        var s = LinkState(shell: shell)
        XCTAssertEqual(s.documentsSaidHello, 0)
        _ = s.documentStarted(pageBuild: "P1", at: t0)          // a document that ends before its hello
        _ = s.documentStarted(pageBuild: "P1", at: t0 + 1)
        XCTAssertEqual(s.documentsSaidHello, 0, "a start alone says nothing")
        _ = s.hello(hello(boot: "b2"), ownChecks: ["coach"], at: t0 + 2)
        XCTAssertEqual(s.documentsSaidHello, 1, "the first document to say hello")
        XCTAssertEqual(s.documents, 2, "two starts")
        _ = s.hello(hello(boot: "b2"), ownChecks: ["coach"], at: t0 + 3)
        XCTAssertEqual(s.documentsSaidHello, 1, "the same boot again counts nothing more")
        _ = s.documentStarted(pageBuild: "P1", at: t0 + 4)      // no hello in this one either
        _ = s.documentStarted(pageBuild: "P1", at: t0 + 5)
        _ = s.hello(hello(boot: "b4"), ownChecks: ["coach"], at: t0 + 6)
        XCTAssertEqual(s.documentsSaidHello, 2)
        // a new boot whose start went unseen counts, at its hello; a refused hello is a hello too
        _ = s.hello(hello(boot: "b5"), ownChecks: ["coach"], at: t0 + 7)
        XCTAssertEqual(s.documentsSaidHello, 3)
        XCTAssertEqual(s.hello(hello(boot: "b6", v: 0), ownChecks: ["coach"], at: t0 + 8).reply.why, "no-version")
        XCTAssertEqual(s.documentsSaidHello, 4)
        XCTAssertEqual(s.hello(hello(boot: "b6", v: 0), ownChecks: ["coach"], at: t0 + 9).reply.why, "no-version")
        XCTAssertEqual(s.documentsSaidHello, 4, "its second hello counts nothing more")
        // hellos with no boot: each document's own name, counted once
        _ = s.documentStarted(pageBuild: "P1", at: t0 + 10)
        _ = s.hello(hello(boot: nil), ownChecks: ["coach"], at: t0 + 11)
        _ = s.hello(hello(boot: nil), ownChecks: ["coach"], at: t0 + 12)
        XCTAssertEqual(s.documentsSaidHello, 5)
        XCTAssertEqual(LinkState(shell: shell, book: s.book).documentsSaidHello, 0, "a new web view's link starts at 0")
    }

    func testWithdrawIsImmediateAndLastsForTheDocument() {
        var s = linked()
        XCTAssertEqual(s.withdraw(["coach"]), [.screenOff(screen: "coach", reason: .withdrawn)])
        XCTAssertFalse(s.isLive("coach"))
        XCTAssertEqual(s.withdraw(["coach"]), [])
        XCTAssertEqual(s.book, BreakerBook(), "a switch is not a fault")
        XCTAssertEqual(s.hello(hello(), ownChecks: ["coach"], at: t0 + 2).reply.screens, [], "not back within the document")
        _ = s.documentStarted(pageBuild: "P1", at: t0 + 10)
        XCTAssertEqual(s.hello(hello(boot: "b2"), ownChecks: ["coach"], at: t0 + 11).reply.screens, ["coach"])
        XCTAssertTrue(s.isLive("coach"))
        // withdrawing before the hello: the screen does not link in this document
        var early = LinkState(shell: shell)
        _ = early.documentStarted(pageBuild: "P1", at: t0)
        XCTAssertEqual(early.withdraw(["coach"]), [], "nothing was live")
        XCTAssertEqual(early.hello(hello(), ownChecks: ["coach"], at: t0 + 1).reply.screens, [])
    }

    /// The page was told screens.off: the screen stays off for the document even when the book changes
    /// under it, and comes back at the next hello the book allows.
    func testAScreenOffStaysOffForTheDocument() {
        var s = linked()
        for _ in 0 ..< 3 { _ = s.intentFinished(send, boot: "b1", outcome: .failed(.timeout), at: t0) }
        XCTAssertFalse(s.isLive("coach"))
        XCTAssertEqual(s.editBook { $0.screens["coach"] = nil }, [.bookChanged])
        XCTAssertFalse(s.isLive("coach"))
        XCTAssertEqual(s.hello(hello(), ownChecks: ["coach"], at: t0 + 2).reply.screens, [])
        _ = s.documentStarted(pageBuild: "P1", at: t0 + 10)
        XCTAssertEqual(s.hello(hello(boot: "b2"), ownChecks: ["coach"], at: t0 + 11).reply.screens, ["coach"])
    }

    /// The store breaker and crash markers change the same book, through the link.
    func testEditBookCarriesTheStoreBreakerAndCrashMarkers() {
        var s = LinkState(shell: shell)
        XCTAssertEqual(s.editBook { _ = $0.store.launch(at: self.t0) }, [], "nothing armed, nothing changed")
        XCTAssertEqual(s.editBook { $0.store.documentStart(pageBuild: "P1", at: self.t0) }, [.bookChanged])
        XCTAssertNotNil(s.book.store.armed)
        XCTAssertEqual(s.editBook { $0.store.bootDone() }, [.bookChanged])
        XCTAssertNil(s.book.store.armed)
        let marker = CrashMarker(piece: .screen("coach"), pageBuild: "P1", shellBuild: "60")
        XCTAssertEqual(s.editBook { $0.recordStaleMarkers([marker], at: self.t0) }, [.bookChanged])
        let gate = ScreenGate.base(binary: shell.screens, deviceOff: [], policy: .defaults, book: s.book, shellBuild: shell.shell, pageBuild: "P1", os: 27)
        XCTAssertEqual(gate.on, [])
        _ = s.documentStarted(pageBuild: "P1", at: t0)
        XCTAssertEqual(s.hello(hello(), ownChecks: gate, at: t0 + 1).reply.screens, [])
        XCTAssertEqual(s.book.disabled.count, 1, "a crash verdict is not a page build's breaker record")
        _ = s.documentStarted(pageBuild: "P2", at: t0 + 10)
        XCTAssertEqual(s.book.disabled.count, 1, "and a new build leaves it alone: it names its own pair")
        // a crash verdict against a live screen waits for the next hello
        var live = linked()
        let other = CrashMarker(piece: .screen("coach"), pageBuild: "P1", shellBuild: "60")
        XCTAssertEqual(live.editBook { $0.recordStaleMarkers([other], at: self.t0) }, [.bookChanged])
        XCTAssertTrue(live.isLive("coach"))
        // a trip for the page build being served turns the live screen off at once
        let fx = live.editBook { _ = $0.trip(screen: "coach", pageBuild: "P1", reason: .failures, detail: "set by hand", at: self.t0) }
        XCTAssertEqual(trips(fx).map(\.detail), ["set by hand"])
        XCTAssertEqual(fx.last, .bookChanged)
        XCTAssertFalse(live.isLive("coach"))
        // and one for another build changes nothing here
        var elsewhere = linked()
        XCTAssertEqual(elsewhere.editBook { _ = $0.trip(screen: "coach", pageBuild: "P0", reason: .failures, detail: "old", at: self.t0) }, [.bookChanged])
        XCTAssertTrue(elsewhere.isLive("coach"))
    }

    func testAvailableScreensComeFromTheGate() {
        var s = LinkState(shell: shell)
        _ = s.documentStarted(pageBuild: "P1", at: t0)
        let gate = ScreenGate.base(binary: shell.screens, deviceOff: [], policy: Policy(screens: ["coach": .off]),
                                   book: s.book, shellBuild: shell.shell, pageBuild: "P1", os: 27)
        XCTAssertEqual(s.hello(hello(), ownChecks: gate, at: t0 + 1).reply.screens, [])
        XCTAssertFalse(s.isLive("coach"))
    }

    /// What screens.off tells the page.
    func testScreenOffReasonCodes() {
        let noHello = ScreenOffReason.tripped(Trip(reason: .noHello, at: t0, detail: "no hello within 15 s"))
        let failures = ScreenOffReason.tripped(Trip(reason: .failures, at: t0, detail: "3 in a row: timeout, timeout, timeout"))
        XCTAssertEqual([noHello.code, failures.code, ScreenOffReason.withdrawn.code], ["no-hello", "failures", "withdrawn"])
        XCTAssertEqual(Intent.screensOff(screen: "coach", why: ScreenOffReason.withdrawn.code).arguments, ["screen": "coach", "why": "withdrawn"])
        XCTAssertEqual(ScreenOffReason.needs(["coachHome"]).code, "needs", "build 61: a piece it needs went off (contract 4.2)")
        XCTAssertEqual(FellBackWhy.allCases.map { ScreenOffReason.fellBack($0).code }, ["page", "refused", "no-hello", "failures", "policy", "switch"],
                       "build 61: tabs gone with its root carries the fallback's word (contract 4.2)")
    }

    // MARK: Build 61: pieces that depend on each other (contract 2.2, 3.2, 10.3, I12)

    private let shell61 = ShellContract(shell: "61", screens: NegotiationTable.build61)
    private let all = NegotiationTable.build61
    private let shell65 = ShellContract(shell: "65", screens: NegotiationTable.build65)
    /// Every piece the rule knows, for the shared table's rows.
    private let shell69 = ShellContract(shell: "69", screens: ShellPieces.all)
    private let shell67 = ShellContract(shell: "67", screens: NegotiationTable.build67)
    private let shell66 = ShellContract(shell: "66", screens: NegotiationTable.build66)
    private let every = ShellPieces.all
    private let select = Intent.tabsSelect(tab: "progress", seq: 1, again: nil)

    /// A document of build 61 linked under the root by a hello naming all three, with `base` passing its own checks.
    private func linked61(base: [String] = NegotiationTable.build61, tabsRoot: Bool = true) -> LinkState {
        linked(shell61, naming: all, base: base, tabsRoot: tabsRoot)
    }

    /// The same with build 65's binary, by a hello naming all four, with build 66's and 67's, and with every piece.
    private func linked65() -> LinkState {
        linked(shell65, naming: NegotiationTable.build65, base: NegotiationTable.build65, tabsRoot: true)
    }

    private func linked66() -> LinkState {
        linked(shell66, naming: NegotiationTable.build66, base: NegotiationTable.build66, tabsRoot: true)
    }

    private func linked67() -> LinkState {
        linked(shell67, naming: NegotiationTable.build67, base: NegotiationTable.build67, tabsRoot: true)
    }

    private func linked69(base: [String] = ShellPieces.all, tabsRoot: Bool = true) -> LinkState {
        linked(shell69, naming: every, base: base, tabsRoot: tabsRoot)
    }

    private func linked(_ shell: ShellContract, naming screens: [String], base: [String], tabsRoot: Bool) -> LinkState {
        var s = LinkState(shell: shell)
        if tabsRoot { s.adoptTabRoot() }
        _ = s.documentStarted(pageBuild: "P1", at: t0)
        _ = s.hello(HelloRequest(v: 1, page: "P1", screens: screens, boot: "b1"), ownChecks: ScreenGate.Base(on: base), at: t0 + 1)
        return s
    }

    private func offs(_ fx: [LinkEffect]) -> [NegotiationTable.Off] { fx.compactMap(NegotiationTable.Off.init) }

    private func fellBack(_ fx: [LinkEffect]) -> [FellBackWhy] {
        fx.compactMap { if case .fellBack(let w) = $0 { return w } else { return nil } }
    }

    private func tripped(_ s: LinkState) -> [String] { every.filter { s.book.trip(screen: $0, pageBuild: "P1") != nil } }

    /// Contract 10.3: the host runs the fallback before it tells the page anything, so `fellBack` comes before every
    /// `screenOff` of its event (an in-order host would otherwise pop the chat, animated, outside the fallback's turn).
    private func assertFellBackFirst(_ fx: [LinkEffect], _ tag: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let i = fx.firstIndex(where: { if case .fellBack = $0 { return true } else { return false } }) else { return }
        XCTAssertFalse(fx[..<i].contains { if case .screenOff = $0 { return true } else { return false } },
                       "\(tag): fellBack before every screenOff: \(fx)", file: file, line: line)
    }

    /// Every hello row of negotiation.json through the link: the reply, the declines in the book, the fallback's effect
    /// and the rule after it, and the gate's `needs` on the link's book; under a live tab root coach and coachHome are
    /// both live or both off (I12), and a fallback at a hello turns nothing off (nothing was live yet).
    func testEveryHelloRowThroughTheLink() throws {
        for row in try NegotiationTable.rows("hello") {
            let tag = row["case"]?.string ?? "?"
            let base = NegotiationTable.strings(row["base"])
            let os = try XCTUnwrap(row["os"]?.int, tag)
            let root = try XCTUnwrap(row["root"]?.string, tag)
            let want = try XCTUnwrap(row["want"], tag)
            var s = LinkState(shell: shell69)
            if root == "tabs" { s.adoptTabRoot() }
            _ = s.documentStarted(pageBuild: "P1", at: t0)
            let deviceOff = Set(every).subtracting(base)
            let gate = ScreenGate.base(binary: every, deviceOff: deviceOff, policy: .defaults, book: s.book, shellBuild: "68", pageBuild: "P1", os: os)
            let hello = HelloRequest(v: try XCTUnwrap(row["hello"]?["v"]?.int, tag), page: "P1",
                                     screens: NegotiationTable.strings(row["hello"]?["screens"]), boot: "b1")
            let (reply, fx) = s.hello(hello, ownChecks: gate, at: t0 + 1)
            XCTAssertEqual(reply.v, want["v"]?.int, "\(tag): v")
            XCTAssertEqual(reply.why, want["why"]?.string, "\(tag): why")
            XCTAssertEqual(reply.screens, NegotiationTable.strings(want["screens"]), "\(tag): screens")
            XCTAssertEqual(s.liveScreens, reply.screens, "\(tag): live")
            XCTAssertEqual(every.filter { s.book.declined(piece: $0, page: "P1") }, NegotiationTable.strings(want["declined"]), "\(tag): declined")
            XCTAssertEqual(fellBack(fx).map(\.rawValue), want["fellBack"]?.string.map { [$0] } ?? [], "\(tag): fellBack")
            XCTAssertEqual(s.fellBackWhy?.rawValue, want["fellBack"]?.string, "\(tag): latched")
            XCTAssertEqual(s.tabsRoot, root == "tabs" && want["fellBack"]?.string == nil, "\(tag): the rule after the hello")
            XCTAssertEqual(offs(fx), [], "\(tag): nothing was live")
            if let why = fellBack(fx).first { XCTAssertEqual(fx.first, .fellBack(why), "\(tag): the fallback before anything else") }
            if !NegotiationTable.strings(want["declined"]).isEmpty { XCTAssertEqual(fx.last, .bookChanged, "\(tag): the declines are kept") }
            if s.tabsRoot { XCTAssertEqual(s.isLive("coach"), s.isLive("coachHome"), "\(tag): joint (I12)") }
            let after = ScreenGate.evaluate(binary: every, deviceOff: deviceOff, policy: .defaults, book: s.book, shellBuild: "68", pageBuild: "P1",
                                            tabsRoot: s.tabsRoot, os: os)
            XCTAssertEqual(NegotiationTable.needs(of: after.off), NegotiationTable.needs(want["needs"]), "\(tag): needs")
        }
    }

    /// The hello is negotiated from the pieces' own checks (`ScreenGate.base`), never from `evaluate`'s answer (contract
    /// 3.2, 10.3): under a tab root whose Coach tab is off by its own checks, a classic-mode page falls the root back and
    /// gets 60's overlay chat at once. `evaluate`'s answer for the tab root (the bar alone) would have lost the chat; its
    /// own type keeps it from being handed in by mistake, so only a deliberate wrap can (as the last line does).
    func testTheHelloIsNegotiatedFromThePiecesOwnChecks() {
        let own = ScreenGate.base(binary: all, deviceOff: ["coachHome"], policy: .defaults, book: BreakerBook(), shellBuild: "61",
                                  pageBuild: "P1", os: 27)
        XCTAssertEqual(own.on, ["coach", "tabs"])
        let ruled = ScreenGate.evaluate(binary: all, deviceOff: ["coachHome"], policy: .defaults, book: BreakerBook(), shellBuild: "61",
                                        pageBuild: "P1", tabsRoot: true, os: 27)
        XCTAssertEqual(ruled.on, ["tabs"], "the tab root's rule keeps the chat off with the Coach tab (joint)")
        func classicPage(_ checks: ScreenGate.Base) -> (reply: HelloReply, effects: [LinkEffect]) {
            var s = LinkState(shell: shell61)
            s.adoptTabRoot()
            _ = s.documentStarted(pageBuild: "P1", at: t0)
            return s.hello(HelloRequest(v: 1, page: "P1", screens: ["coach"], boot: "b1"), ownChecks: checks, at: t0 + 1)
        }
        let r = classicPage(own)
        XCTAssertEqual(r.reply.screens, ["coach"], "fallen back, the classic rule gives 60's overlay chat at once")
        XCTAssertEqual(fellBack(r.effects), [.page])
        XCTAssertEqual(classicPage(ScreenGate.Base(on: ruled.on)).reply.screens, [], "what the dependency-applied gate would have given")
    }

    /// Every cascade row of negotiation.json: the pieces that go off with the event, in the order the page hears it,
    /// which of them carry a breaker record (a cascade never does), and the fallback the link starts.
    func testEveryCascadeRow() throws {
        for row in try NegotiationTable.rows("cascade") {
            let tag = row["case"]?.string ?? "?"
            let root = try XCTUnwrap(row["root"]?.string, tag)
            let live = NegotiationTable.strings(row["live"])
            let event = try XCTUnwrap(row["event"], tag)
            let want = try XCTUnwrap(row["want"], tag)
            var s = linked69(base: live, tabsRoot: root == "tabs")
            XCTAssertEqual(s.liveScreens, live, "\(tag): set up")
            var fx: [LinkEffect] = []
            if let piece = event["trip"]?.string {
                // three failures in a row of the piece's own intents (errors: counted at once)
                let own: Intent = piece == "tabs" ? select : piece == "coachHome" ? .coachHomeOpenChat
                    : piece == "settings" ? .settingsAct(id: "workout.weight", value: "kg")
                    : piece == "progress" ? .progressAct(id: "week", value: "5")
                    : piece == "log" ? .logAct(id: "resume", value: nil)
                    : piece == "workout" ? .workoutAct(id: "rest.skip", value: "1797874925000")
                    : piece == "programme" ? .programmeAct(id: "off:3/Push/Cable Fly", value: nil, fields: nil, nonce: "n1") : .coachStop
                XCTAssertEqual(own.screen, piece, tag)
                for i in 0 ..< 3 { fx += s.intentFinished(own, boot: "b1", outcome: .failed(.page("exception")), at: t0 + 2 + Double(i)) }
            } else if event["tripShell"]?.bool == true {
                for i in 0 ..< 3 { fx += s.intentFinished(.toastUndo(id: "t"), boot: "b1", outcome: .failed(.javascript("x")), at: t0 + 2 + Double(i)) }
            } else if let piece = event["withdraw"]?.string {
                fx = s.withdraw([piece])
            } else {
                XCTFail("\(tag): an event this test does not know: \(event)")
            }
            let gone = NegotiationTable.offs(want["off"])
            XCTAssertEqual(offs(fx), gone, "\(tag): off")
            XCTAssertEqual(tripped(s), NegotiationTable.strings(want["trips"]), "\(tag): trips")
            XCTAssertEqual(fellBack(fx).map(\.rawValue), want["fellBack"]?.string.map { [$0] } ?? [], "\(tag): fellBack")
            assertFellBackFirst(fx, tag)
            XCTAssertFalse(gone.contains { $0.screen == "tabs" && $0.why == "withdrawn" }, "\(tag): every off of tabs is a fallback's word")
            XCTAssertEqual(s.tabsRoot, root == "tabs" && want["fellBack"]?.string == nil, "\(tag): the rule after")
            for o in gone where o.why == "needs" { XCTAssertNil(s.book.trip(screen: o.screen, pageBuild: "P1"), "\(tag): \(o.screen) has no trip") }
            XCTAssertEqual(s.liveScreens, live.filter { p in !gone.contains { $0.screen == p } }, "\(tag): the rest stays live")
            // what went off stays off for the document, even for a second hello of it
            let again = s.hello(HelloRequest(v: 1, page: "P1", screens: every, boot: "b1"), ownChecks: ScreenGate.Base(on: live), at: t0 + 9).reply.screens
            XCTAssertEqual(again, live.filter { p in !gone.contains { $0.screen == p } }, "\(tag): not back within the document")
        }
    }

    /// Every root-change row of negotiation.json: a fallback the host starts (`dismiss tabs` with `pageAsked`, the policy,
    /// the switch) opens with `fellBack`, then turns off every piece negotiated under the tab root's rule, coach included,
    /// with `needs`, and `tabs` with the fallback's word unless the page asked; `dismiss tabs` records the page build's
    /// decline; before a link it changes only the rule; once per scene; later documents negotiate on the classic rule.
    func testEveryRootChangeRow() throws {
        for row in try NegotiationTable.rows("rootChange") {
            let tag = row["case"]?.string ?? "?"
            let root = try XCTUnwrap(row["root"]?.string, tag)
            let base = NegotiationTable.strings(row["base"])
            let why = try XCTUnwrap(row["why"]?.string.flatMap(FellBackWhy.init(rawValue:)), tag)
            let pageAsked = try XCTUnwrap(row["pageAsked"]?.bool, tag)
            let want = try XCTUnwrap(row["want"], tag)
            var s = LinkState(shell: shell69)
            if root == "tabs" { s.adoptTabRoot() }
            _ = s.documentStarted(pageBuild: "P1", at: t0)
            let hello = HelloRequest(v: 1, page: "P1", screens: every, boot: "b1")
            if row["linked"]?.bool == true { _ = s.hello(hello, ownChecks: ScreenGate.Base(on: base), at: t0 + 1) }
            XCTAssertEqual(s.liveScreens, NegotiationTable.strings(row["live"]), "\(tag): set up")
            let before = s.book
            let fx = s.fallBack(why, pageAsked: pageAsked)
            let fell = want["fellBack"]?.string
            XCTAssertEqual(fellBack(fx).map(\.rawValue), fell.map { [$0] } ?? [], "\(tag): fellBack")
            if fell != nil { XCTAssertEqual(fx.first, .fellBack(why), "\(tag): first of all") }
            XCTAssertEqual(offs(fx), NegotiationTable.offs(want["off"]), "\(tag): off")
            XCTAssertFalse(s.tabsRoot, tag)
            XCTAssertEqual(s.fellBackWhy?.rawValue, fell, "\(tag): latched")
            let declined = NegotiationTable.strings(want["declined"])
            XCTAssertEqual(every.filter { s.book.declined(piece: $0, page: "P1") }, declined, "\(tag): declined")
            var expected = before
            for p in declined { _ = expected.decline(piece: p, page: "P1") }
            XCTAssertEqual(s.book, expected, "\(tag): a root change writes no record but the page build's decline")
            XCTAssertEqual(fx.last == .bookChanged, !declined.isEmpty, "\(tag): the decline is kept")
            if root == "tabs" { XCTAssertEqual(s.liveScreens, [], "\(tag): nothing native is left in the document") }
            XCTAssertEqual(s.fallBack(.policy), [], "\(tag): once per scene")
            let same = s.hello(hello, ownChecks: ScreenGate.Base(on: base), at: t0 + 2).reply.screens
            XCTAssertEqual(same, NegotiationTable.strings(want["sameDocument"]), "\(tag): same document")
            _ = s.documentStarted(pageBuild: "P1", at: t0 + 10)
            let next = s.hello(HelloRequest(v: 1, page: "P1", screens: every, boot: "b2"), ownChecks: ScreenGate.Base(on: base), at: t0 + 11).reply.screens
            XCTAssertEqual(next, NegotiationTable.strings(want["nextDocument"]), "\(tag): next document")
        }
    }

    /// The tab root is the host's to adopt, before the scene's first hello, and it falls back at most once per scene
    /// (contract 1.3): no later adoption brings it back, whoever started the fallback; a binary without tabs never has
    /// one, and a linked document never changes rule but by a fallback.
    func testTheTabRootIsTheHostsToAdoptAndFallsBackOnce() {
        var sixty = LinkState(shell: shell)
        sixty.adoptTabRoot()
        XCTAssertFalse(sixty.tabsRoot, "build 60's binary has no tab root")
        XCTAssertEqual(sixty.fallBack(.policy), [])
        var s = LinkState(shell: shell61)
        XCTAssertFalse(s.tabsRoot)
        XCTAssertNil(s.fellBackWhy)
        s.adoptTabRoot()
        XCTAssertTrue(s.tabsRoot)
        s.adoptTabRoot()
        XCTAssertTrue(s.tabsRoot)
        XCTAssertEqual(s.fallBack(.switch), [.fellBack(.switch)], "before a link only the rule changes, and fellBack says so")
        XCTAssertFalse(s.tabsRoot)
        XCTAssertEqual(s.fellBackWhy, .switch)
        XCTAssertEqual(s.fallBack(.policy), [], "once per scene")
        XCTAssertEqual(s.fellBackWhy, .switch, "the first word stays")
        s.adoptTabRoot()
        XCTAssertFalse(s.tabsRoot, "no adoption brings a fallen-back root back")
        // the rule follows the root: classic for every later document of the scene
        _ = s.documentStarted(pageBuild: "P1", at: t0)
        XCTAssertEqual(s.hello(HelloRequest(v: 1, page: "P1", screens: all, boot: "b1"), ownChecks: ScreenGate.Base(on: all), at: t0 + 1).reply.screens, ["coach"])
        XCTAssertEqual(s.withdraw(["tabs"]), [], "tabs is not live under the classic rule: nothing to fall back")
        // a linked document under the classic rule (60's overlay chat): an adoption now is ignored
        var c = linked61(tabsRoot: false)
        XCTAssertEqual(c.liveScreens, ["coach"])
        c.adoptTabRoot()
        XCTAssertFalse(c.tabsRoot, "adopted while linked: ignored")
        XCTAssertEqual(c.withdraw(["tabs"]), [])
        XCTAssertEqual(c.liveScreens, ["coach"], "the overlay chat stays")
        // a fallback the link started latches the same way: after a tabs trip, no adoption is taken
        var t = linked61()
        for i in 0 ..< 3 { _ = t.intentFinished(select, boot: "b1", outcome: .failed(.page("exception")), at: t0 + 2 + Double(i)) }
        XCTAssertEqual(t.fellBackWhy, .failures)
        _ = t.documentStarted(pageBuild: "P2", at: t0 + 10)   // a new page build starts the breakers clean, not the root
        t.adoptTabRoot()
        XCTAssertFalse(t.tabsRoot)
        XCTAssertEqual(t.hello(HelloRequest(v: 1, page: "P2", screens: all, boot: "b2"), ownChecks: ScreenGate.Base(on: all), at: t0 + 11).reply.screens, ["coach"])
    }

    /// A second hello of a linked document that leaves `tabs` out: the root falls back mid-document, so the pieces it
    /// negotiated go off for the document with `needs` (the answer tells the page about tabs: no `screens.off` for it),
    /// and the reply names none of them, though the classic rule alone would give the chat back.
    func testASecondHelloWithoutTabsFallsBackMidDocument() {
        var s = linked61()
        XCTAssertEqual(s.liveScreens, all)
        let (reply, fx) = s.hello(HelloRequest(v: 1, page: "P1", screens: ["coach"], boot: "b1"), ownChecks: ScreenGate.Base(on: all), at: t0 + 2)
        XCTAssertEqual(reply.screens, [], "coach went with the root change: not back within the document")
        XCTAssertEqual(fx, [.fellBack(.page), .screenOff(screen: "coach", reason: .needs(["coachHome"])), .screenOff(screen: "coachHome", reason: .needs(["tabs"])),
                            .linked(LinkState.Link(boot: "b1", bootFromPage: true, v: 1, page: "P1", screens: [])), .bookChanged])
        XCTAssertEqual(s.liveScreens, [])
        XCTAssertTrue(s.book.declined(piece: "tabs", page: "P1"), "the page build declines tabs")
        XCTAssertEqual(s.fellBackWhy, .page)
        // the scene's next document: the classic rule gives 60's overlay chat
        _ = s.documentStarted(pageBuild: "P1", at: t0 + 10)
        XCTAssertEqual(s.hello(HelloRequest(v: 1, page: "P1", screens: ["coach"], boot: "b2"), ownChecks: ["coach", "coachHome"], at: t0 + 11).reply.screens, ["coach"])
    }

    /// Three failed `tabs.select` trip `tabs` and nothing else: coach and coachHome go off with `needs` and no record of
    /// their own, the page hears them before the bar, and the root falls back; the next document is classic.
    func testThreeFailedTabsSelectTripTheBarAlone() throws {
        var s = linked61()
        var fx: [LinkEffect] = []
        for i in 0 ..< 3 { fx = s.intentFinished(select, boot: "b1", outcome: .failed(.page("exception")), at: t0 + 2 + Double(i)) }
        let trip = try XCTUnwrap(s.book.trip(screen: "tabs", pageBuild: "P1"))
        XCTAssertEqual(trip.detail, "3 in a row: page exception, page exception, page exception")
        XCTAssertEqual(fx, [.fellBack(.failures), .screenOff(screen: "coach", reason: .needs(["coachHome"])),
                            .screenOff(screen: "coachHome", reason: .needs(["tabs"])), .screenOff(screen: "tabs", reason: .tripped(trip)), .bookChanged],
                       "the fallback first (the host pops the chat inside it), then the page hears coach, coachHome, tabs")
        XCTAssertNil(s.book.screens["coach"], "a cascade writes no record")
        XCTAssertNil(s.book.screens["coachHome"])
        XCTAssertEqual(s.liveScreens, [])
        XCTAssertFalse(s.tabsRoot)
        XCTAssertEqual(s.intentFinished(.coachStop, boot: "b1", outcome: .failed(.timeout), at: t0 + 6), [], "off for the document: nothing counts")
        // the next document: tabs tripped for the page build, the classic rule: 60's overlay chat
        _ = s.documentStarted(pageBuild: "P1", at: t0 + 10)
        let gate = ScreenGate.base(binary: all, deviceOff: [], policy: .defaults, book: s.book, shellBuild: "61", pageBuild: "P1", os: 27)
        XCTAssertEqual(gate.on, ["coach", "coachHome"])
        XCTAssertEqual(s.hello(HelloRequest(v: 1, page: "P1", screens: all, boot: "b2"), ownChecks: gate, at: t0 + 11).reply.screens, ["coach"])
    }

    /// Three failed `shell.covered` count against every live piece, `tabs` included (D13): all three trip.
    func testThreeFailedShellCoveredTripEveryLivePiece() {
        var s = linked61()
        var fx: [LinkEffect] = []
        for i in 0 ..< 3 { fx = s.intentFinished(.shellCovered(on: true), boot: "b1", outcome: .failed(.javascript("x")), at: t0 + 2 + Double(i)) }
        XCTAssertEqual(tripped(s), all)
        XCTAssertEqual(offs(fx).map(\.description), ["coach failures", "coachHome failures", "tabs failures"])
        XCTAssertEqual(fellBack(fx), [.failures])
        XCTAssertEqual(fx.first, .fellBack(.failures))
    }

    /// Build 65: three failed `settings.*` turn native Settings off alone (the root stays, the page keeps the web one),
    /// an undecodable SettingsModel counts for it too, and a page-wide failure counts for it as for every live piece.
    func testThreeFailedSettingsIntentsTripSettingsAlone() throws {
        var s = linked65()
        XCTAssertEqual(s.liveScreens, NegotiationTable.build65)
        var fx: [LinkEffect] = []
        for i in 0 ..< 3 { fx = s.intentFinished(.settingsSnapshot, boot: "b1", outcome: .failed(.page("exception")), at: t0 + 2 + Double(i)) }
        let trip = try XCTUnwrap(s.book.trip(screen: "settings", pageBuild: "P1"))
        XCTAssertEqual(fx, [.screenOff(screen: "settings", reason: .tripped(trip)), .bookChanged])
        XCTAssertEqual(s.liveScreens, all)
        XCTAssertTrue(s.tabsRoot)
        var m = linked65()
        for rev in 1 ... 3 { fx = m.modelReceived(screen: "settings", rev: rev, boot: nil, decoded: false, at: t0 + 2).effects }
        XCTAssertEqual(offs(fx).map(\.description), ["settings failures"])
        XCTAssertEqual(m.liveScreens, all)
        // a refusal is an answer: `off`, `stale`, `invalid` and `unknown` count nothing
        var n = linked65()
        for i in 0 ..< 4 { _ = n.intentFinished(.settingsAct(id: "x", value: nil), boot: "b1", outcome: .refused(["off", "stale", "invalid", "unknown"][i]), at: t0 + 2 + Double(i)) }
        XCTAssertEqual(n.liveScreens, NegotiationTable.build65)
        var p = linked65()
        for i in 0 ..< 3 { fx = p.intentFinished(.ping, boot: "b1", outcome: .failed(.timeout), at: t0 + 2 + Double(i)) }
        XCTAssertEqual(tripped(p), NegotiationTable.build65)
        assertFellBackFirst(fx, "three timed-out pings")
    }

    /// Build 66: progress counts for itself alone, by its intents and by its models, and settings the same beside it.
    func testThreeFailuresOfOneTabOverThePageLeaveTheOtherLive() {
        var s = linked66()
        var fx: [LinkEffect] = []
        for i in 0 ..< 3 { fx = s.intentFinished(.progressSnapshot, boot: "b1", outcome: .failed(.timeout), at: t0 + 2 + Double(i)) }
        XCTAssertEqual(offs(fx).map(\.description), ["progress failures"])
        XCTAssertEqual(s.liveScreens, NegotiationTable.build65)
        var m = linked66()
        for rev in 1 ... 3 { fx = m.modelReceived(screen: "progress", rev: rev, boot: nil, decoded: false, at: t0 + 2).effects }
        XCTAssertEqual(offs(fx).map(\.description), ["progress failures"])
        XCTAssertEqual(m.liveScreens, NegotiationTable.build65)
        var n = linked66()
        for i in 0 ..< 3 { fx = n.intentFinished(.settingsSnapshot, boot: "b1", outcome: .failed(.page("exception")), at: t0 + 2 + Double(i)) }
        XCTAssertEqual(offs(fx).map(\.description), ["settings failures"])
        XCTAssertEqual(n.liveScreens, ["coach", "coachHome", "progress", "tabs"])
        // the page's own reasons count nothing
        var r = linked66()
        for (i, why) in ["off", "stale", "busy", "invalid"].enumerated() {
            _ = r.intentFinished(.progressOpen(id: "compare", args: nil), boot: "b1", outcome: .refused(why), at: t0 + 2 + Double(i))
        }
        XCTAssertEqual(r.liveScreens, NegotiationTable.build66)
    }

    /// Build 67: log counts for itself alone too; a form's `invalid` and `failed` are the page's own answers.
    func testThreeFailuresOfTheLogLeaveTheOtherTabsLive() {
        var s = linked67()
        var fx: [LinkEffect] = []
        for i in 0 ..< 3 { fx = s.intentFinished(.logSnapshot, boot: "b1", outcome: .failed(.timeout), at: t0 + 2 + Double(i)) }
        XCTAssertEqual(offs(fx).map(\.description), ["log failures"])
        XCTAssertEqual(s.liveScreens, NegotiationTable.build66)
        var m = linked67()
        for rev in 1 ... 3 { fx = m.modelReceived(screen: "log", rev: rev, boot: nil, decoded: false, at: t0 + 2).effects }
        XCTAssertEqual(offs(fx).map(\.description), ["log failures"])
        XCTAssertEqual(m.liveScreens, NegotiationTable.build66)
        var r = linked67()
        for (i, why) in ["off", "stale", "busy", "invalid", "failed"].enumerated() {
            _ = r.intentFinished(.logSave(key: "run", fields: [:], nonce: "n\(i)"), boot: "b1", outcome: .refused(why), at: t0 + 2 + Double(i))
        }
        XCTAssertEqual(r.liveScreens, NegotiationTable.build67)
    }

    /// Build 68: the workout counts for itself alone, the native Log under it stays; what the page refuses is an answer.
    func testThreeFailuresOfTheWorkoutLeaveTheLogLive() {
        let set = Intent.workoutSet(id: "log", lift: "Bench Press", set: 0, seen: nil, load: nil, count: nil, value: nil, nonce: "n1")
        var s = linked69()
        var fx: [LinkEffect] = []
        for i in 0 ..< 3 { fx = s.intentFinished(set, boot: "b1", outcome: .failed(.timeout), at: t0 + 2 + Double(i)) }
        XCTAssertEqual(offs(fx).map(\.description), ["workout failures"])
        XCTAssertEqual(s.liveScreens, every.filter { $0 != "workout" })
        var m = linked69()
        for rev in 1 ... 3 { fx = m.modelReceived(screen: "workout", rev: rev, boot: nil, decoded: false, at: t0 + 2).effects }
        XCTAssertEqual(offs(fx).map(\.description), ["workout failures"])
        XCTAssertEqual(m.liveScreens, every.filter { $0 != "workout" })
        var r = linked69()
        for (i, why) in ["off", "stale", "busy", "invalid", "failed"].enumerated() {
            _ = r.intentFinished(set, boot: "b1", outcome: .refused(why), at: t0 + 2 + Double(i))
        }
        XCTAssertEqual(r.liveScreens, every)
    }

    /// Build 69: the programme counts for itself alone, whichever tab it stands in; what the page refuses is an answer.
    func testThreeFailuresOfTheProgrammeLeaveTheTabItStandsInLive() {
        let calls: [Intent] = [.programmeRead(what: "plan", key: "", fields: nil, text: nil), .programmeAct(id: "off:3/Push/Cable Fly", value: nil, fields: nil, nonce: "n1"), .programmeOpen(id: "nextround"), .programmeAt(key: "")]
        for call in calls {
            var s = linked69()
            var fx: [LinkEffect] = []
            for i in 0 ..< 3 { fx = s.intentFinished(call, boot: "b1", outcome: .failed(.timeout), at: t0 + 2 + Double(i)) }
            XCTAssertEqual(offs(fx).map(\.description), ["programme failures"], call.name)
            XCTAssertEqual(s.liveScreens, NegotiationTable.build68, call.name)
            var r = linked69()
            for (i, why) in ["off", "stale", "busy", "invalid", "failed"].enumerated() { _ = r.intentFinished(call, boot: "b1", outcome: .refused(why), at: t0 + 2 + Double(i)) }
            XCTAssertEqual(r.liveScreens, every, call.name)
        }
    }

    /// No hello in time under a live tab root: every piece trips (no hello) and the root falls back, at a tick or at a
    /// late hello, once.
    func testNoHelloUnderATabRootFallsBack() {
        var s = LinkState(shell: shell61)
        s.adoptTabRoot()
        _ = s.documentStarted(pageBuild: "P1", at: t0)
        let fx = s.tick(at: t0 + 15)
        XCTAssertEqual(trips(fx).map(\.reason), [.noHello, .noHello, .noHello])
        XCTAssertEqual(offs(fx).map(\.screen), all)
        XCTAssertEqual(fx.first, .fellBack(.noHello))
        XCTAssertEqual(fx.last, .bookChanged)
        XCTAssertFalse(s.tabsRoot)
        XCTAssertEqual(s.tick(at: t0 + 30), [], "once")
        var late = LinkState(shell: shell61)
        late.adoptTabRoot()
        _ = late.documentStarted(pageBuild: "P1", at: t0)
        let (reply, lfx) = late.hello(HelloRequest(v: 1, page: "P1", screens: all, boot: "b1"), ownChecks: ScreenGate.Base(on: all), at: t0 + 16)
        XCTAssertEqual(reply.screens, [])
        XCTAssertEqual(fellBack(lfx), [.noHello], "one fallback, with no hello's word")
        assertFellBackFirst(lfx, "late hello")
        XCTAssertFalse(late.tabsRoot)
    }

    /// Three undecodable TabsModels trip the bar (contract 10.1), and a trip put in the book does the same.
    func testUndecodableTabsModelsAndABookTripFallBack() throws {
        var s = linked61()
        var r: (verdict: ModelVerdict, effects: [LinkEffect]) = (.apply, [])
        for rev in 1 ... 3 { r = s.modelReceived(screen: "tabs", rev: rev, boot: nil, decoded: false, at: t0 + 2) }
        XCTAssertEqual(r.verdict, .undecodable)
        XCTAssertEqual(s.book.trip(screen: "tabs", pageBuild: "P1")?.detail,
                       "3 in a row: undecodable model rev 1, undecodable model rev 2, undecodable model rev 3")
        XCTAssertEqual(offs(r.effects).map(\.description), ["coach needs [\"coachHome\"]", "coachHome needs [\"tabs\"]", "tabs failures"])
        XCTAssertEqual(fellBack(r.effects), [.failures])
        XCTAssertEqual(r.effects.first, .fellBack(.failures))
        var e = linked61()
        let fx = e.editBook { _ = $0.trip(screen: "tabs", pageBuild: "P1", reason: .failures, detail: "set by hand", at: self.t0) }
        XCTAssertEqual(offs(fx).map(\.screen), all)
        XCTAssertEqual(fx.first, .fellBack(.failures))
        XCTAssertEqual(fx.last, .bookChanged)
        // a crash verdict or a decline put in the book waits for the next hello (ScreenGate reads them)
        var d = linked61()
        XCTAssertEqual(d.editBook { $0.decline(piece: "tabs", page: "P1") }, [.bookChanged])
        XCTAssertEqual(d.liveScreens, all)
        XCTAssertTrue(d.tabsRoot)
    }

    /// Every off of `tabs` under a live tab root is the fallback (contract 10.1, 10.3): a `withdraw` (the policy file's
    /// door) falls the root back with the policy's word, first; coach and coachHome follow with `needs`, and the page
    /// hears `screens.off {screen:'tabs', why:'policy'}`, never `withdrawn`. Before a link it falls back at once, so the
    /// hello that follows is negotiated on the classic rule with no second fallback.
    func testWithdrawingTheBarFallsTheRootBack() {
        var s = linked61()
        let fx = s.withdraw(["tabs"])
        XCTAssertEqual(fx, [.fellBack(.policy), .screenOff(screen: "coach", reason: .needs(["coachHome"])),
                            .screenOff(screen: "coachHome", reason: .needs(["tabs"])), .screenOff(screen: "tabs", reason: .fellBack(.policy))])
        XCTAssertEqual(offs(fx).map(\.why), ["needs", "needs", "policy"], "never withdrawn for tabs")
        XCTAssertFalse(s.tabsRoot)
        XCTAssertEqual(s.fellBackWhy, .policy)
        XCTAssertEqual(s.liveScreens, [])
        XCTAssertEqual(s.book, BreakerBook(), "a policy withdraw leaves no record (10.3)")
        XCTAssertEqual(s.withdraw(["tabs"]), [], "once")
        _ = s.documentStarted(pageBuild: "P1", at: t0 + 10)
        XCTAssertEqual(s.hello(HelloRequest(v: 1, page: "P1", screens: all, boot: "b2"), ownChecks: ScreenGate.Base(on: all), at: t0 + 11).reply.screens,
                       ["coach"], "the scene's next document: the classic rule")
        // the policy turning coach and tabs off together: coach withdrawn, the Coach tab needs both, tabs the policy's word
        var both = linked61()
        let bfx = both.withdraw(["coach", "tabs"])
        XCTAssertEqual(bfx.first, .fellBack(.policy))
        XCTAssertEqual(offs(bfx).map(\.description), ["coach withdrawn", "coachHome needs [\"tabs\", \"coach\"]", "tabs policy"])
        // before a link (awaiting the hello): the root falls back now; the hello finds the classic rule, no second fallback
        var early = LinkState(shell: shell61)
        early.adoptTabRoot()
        _ = early.documentStarted(pageBuild: "P1", at: t0)
        XCTAssertEqual(early.withdraw(["tabs"]), [.fellBack(.policy)])
        let (reply, hfx) = early.hello(HelloRequest(v: 1, page: "P1", screens: all, boot: "b1"), ownChecks: ["coach", "coachHome"], at: t0 + 1)
        XCTAssertEqual(reply.screens, ["coach"], "60's overlay chat at once")
        XCTAssertEqual(fellBack(hfx), [], "no second fallback")
        XCTAssertEqual(all.filter { early.book.declined(piece: $0, page: "P1") }, [], "nothing declined: no tab root at this hello")
    }

    // MARK: Build 61: held timeouts (contract 4.4, D41, I15)

    /// A busy page: three taps' `tabs.select` and a `shell.covered` time out while it is stalled. They are held, one ping
    /// is asked for, and the first answer drops them uncounted (a busy page, not a broken one).
    func testABusyPagesTimeoutsAreHeldAndAnAnswerDropsThem() {
        var s = linked61()
        XCTAssertEqual(s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 2), [.pingWhenIdle])
        XCTAssertEqual(s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 4), [], "asked once")
        XCTAssertEqual(s.intentFinished(.tabsBar(BarMetrics(h: 83, safe: 34, rev: 1)), boot: "b1", outcome: .failed(.timeout), at: t0 + 5), [])
        XCTAssertEqual(s.intentFinished(.shellCovered(on: true), boot: "b1", outcome: .failed(.timeout), at: t0 + 6), [])
        XCTAssertEqual(s.heldTimeouts, 4)
        XCTAssertEqual(s.book, BreakerBook(), "nothing counted yet")
        XCTAssertEqual(s.liveScreens, all)
        // the page is free at 6.5 s: the ping's answer drops every hold uncounted and counts as the success it is
        XCTAssertEqual(s.intentFinished(.ping, boot: "b1", outcome: ok, at: t0 + 6.5), [])
        XCTAssertEqual(s.heldTimeouts, 0)
        XCTAssertEqual(s.book, BreakerBook())
        // a later stall asks again; any queued intent's answer drops it too, a refusal included
        XCTAssertEqual(s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 10), [.pingWhenIdle])
        XCTAssertEqual(s.intentFinished(.coachHomeClearChat, boot: "b1", outcome: .refused("empty"), at: t0 + 11), [])
        XCTAssertEqual(s.heldTimeouts, 0)
        // the ping asked for still comes back: a hold meanwhile waits for it, with no second ask
        XCTAssertEqual(s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 12), [])
        XCTAssertEqual(s.intentFinished(.ping, boot: "b1", outcome: ok, at: t0 + 13), [])
        XCTAssertEqual(s.heldTimeouts, 0)
        XCTAssertEqual(s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 15), [.pingWhenIdle], "asked again after the ping came back")
        // an answer resets a run counted earlier, as before
        _ = s.intentFinished(select, boot: "b1", outcome: .failed(.page("exception")), at: t0 + 16)
        XCTAssertEqual(s.book.screens["tabs"]?.failures, 1)
        XCTAssertEqual(s.intentFinished(select, boot: "b1", outcome: ok, at: t0 + 17), [.bookChanged])
        XCTAssertEqual(s.book.screens["tabs"]?.failures, 0)
    }

    /// A page that stopped answering still trips: the ping's failure counts every held timeout, then itself, against
    /// every live piece (two holds and a failed ping trip the bar); one hold and a failed ping twice do too (about 8 s
    /// for a tap and its restate).
    func testThePingsFailureCountsTheHoldsThenItself() throws {
        var s = linked61()
        _ = s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 2)
        _ = s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 4)
        let fx = s.intentFinished(.ping, boot: "b1", outcome: .failed(.timeout), at: t0 + 6)
        let trip = try XCTUnwrap(s.book.trip(screen: "tabs", pageBuild: "P1"))
        XCTAssertEqual(trip.detail, "3 in a row: timeout, timeout, timeout")
        XCTAssertEqual(trip.at, t0 + 6)
        XCTAssertEqual(offs(fx).map(\.description), ["coach needs [\"coachHome\"]", "coachHome needs [\"tabs\"]", "tabs failures"])
        XCTAssertEqual(fx.first, .fellBack(.failures))
        assertFellBackFirst(fx, "two holds and the ping")
        XCTAssertEqual(fx.last, .bookChanged)
        XCTAssertEqual(s.book.screens["coach"]?.failures, 1, "the ping counted for coach before the bar took it along")
        XCTAssertNil(s.book.trip(screen: "coach", pageBuild: "P1"))
        XCTAssertEqual(s.heldTimeouts, 0)
        // a tap, then its restate, into a dead page
        var d = linked61()
        XCTAssertEqual(d.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 2), [.pingWhenIdle])
        XCTAssertEqual(d.intentFinished(.ping, boot: "b1", outcome: .failed(.timeout), at: t0 + 4), [.bookChanged])
        XCTAssertEqual(d.book.screens["tabs"]?.failures, 2)
        XCTAssertEqual(d.book.screens["coach"]?.failures, 1)
        XCTAssertEqual(d.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 6), [.pingWhenIdle], "the restate's own hold")
        let dead = d.intentFinished(.ping, boot: "b1", outcome: .failed(.timeout), at: t0 + 8)
        XCTAssertEqual(fellBack(dead), [.failures])
        assertFellBackFirst(dead, "a tap and its restate")
        XCTAssertEqual(tripped(d), ["tabs"], "the bar trips first; the others go with it")
    }

    /// The ping's failure is one event, however many holds it counts (contract 10.3): coach two failures short of its trip
    /// and the bar one, a held `shell.covered` (in the second pass a held `tabs.select` after it), and the ping fails. The
    /// first hold trips coach and the Coach tab goes with it; the ping (or the second hold) trips the bar. One fallback
    /// comes out, `fellBack` first, so the host pops the chat inside the fallback's turn and never through coach's own
    /// `screenOff` (animated while Coach is selected, outside the `tabs@` section); then coach, the Coach tab and the bar
    /// in the order the page hears them. The counts are taken in turn: a piece an earlier count took off counts nothing.
    func testAPingFailureCountingSeveralHoldsIsOneEvent() throws {
        for secondHold in [false, true] {
            let tag = secondHold ? "shell.covered, then tabs.select held" : "shell.covered held"
            var s = linked61()
            for i in 0 ..< 2 { _ = s.intentFinished(.coachStop, boot: "b1", outcome: .failed(.page("exception")), at: t0 + 2 + Double(i)) }
            _ = s.intentFinished(select, boot: "b1", outcome: .failed(.page("exception")), at: t0 + 4)
            XCTAssertEqual(s.book.screens["coach"]?.failures, 2, tag)
            XCTAssertEqual(s.book.screens["tabs"]?.failures, 1, tag)
            XCTAssertEqual(s.intentFinished(.shellCovered(on: true), boot: "b1", outcome: .failed(.timeout), at: t0 + 5), [.pingWhenIdle], tag)
            if secondHold { XCTAssertEqual(s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 6), [], tag) }
            XCTAssertEqual(s.liveScreens, all, "\(tag): nothing counted before the ping's outcome")
            let fx = s.intentFinished(.ping, boot: "b1", outcome: .failed(.timeout), at: t0 + 8)
            let coach = try XCTUnwrap(s.book.trip(screen: "coach", pageBuild: "P1"), tag)
            let bar = try XCTUnwrap(s.book.trip(screen: "tabs", pageBuild: "P1"), tag)
            XCTAssertEqual(coach.detail, "3 in a row: page exception, page exception, timeout", tag)
            XCTAssertEqual(bar.detail, "3 in a row: page exception, timeout, timeout", tag)
            XCTAssertEqual(fx, [.fellBack(.failures), .screenOff(screen: "coach", reason: .tripped(coach)),
                                .screenOff(screen: "coachHome", reason: .needs(["coach"])), .screenOff(screen: "tabs", reason: .tripped(bar)),
                                .bookChanged],
                           "\(tag): one fallback, first, then coach, the Coach tab and the bar")
            assertFellBackFirst(fx, tag)
            XCTAssertEqual(s.book.screens["coachHome"]?.failures, 1, "\(tag): the hold counted for the Coach tab; once off with coach, nothing more")
            XCTAssertNil(s.book.trip(screen: "coachHome", pageBuild: "P1"), "\(tag): a cascade is never a trip")
            XCTAssertEqual(s.fellBackWhy, .failures, tag)
            XCTAssertFalse(s.tabsRoot, tag)
            XCTAssertEqual(s.liveScreens, [], tag)
            XCTAssertEqual(s.heldTimeouts, 0, tag)
        }
    }

    /// A held `shell.covered` counts against every live piece, `tabs` included, when the ping fails.
    func testAHeldShellCoveredCountsForEveryLivePiece() {
        var s = linked61()
        XCTAssertEqual(s.intentFinished(.shellCovered(on: true), boot: "b1", outcome: .failed(.timeout), at: t0 + 2), [.pingWhenIdle])
        _ = s.intentFinished(.ping, boot: "b1", outcome: .failed(.javascript("stalled")), at: t0 + 4)
        for p in all {
            XCTAssertEqual(s.book.screens[p]?.failures, 2, p)
            XCTAssertEqual(s.book.screens[p]?.recent, ["timeout", "script error: stalled"], p)
        }
        // under a classic root, build 60's overlay: held for coach
        var c = linked61(base: ["coach"], tabsRoot: false)
        XCTAssertEqual(c.liveScreens, ["coach"])
        XCTAssertEqual(c.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 2), [], "tabs is not live: nothing to hold")
        XCTAssertEqual(c.heldTimeouts, 0)
        XCTAssertEqual(c.intentFinished(.shellCovered(on: false), boot: "b1", outcome: .failed(.timeout), at: t0 + 3), [.pingWhenIdle])
        XCTAssertEqual(c.book, BreakerBook())
    }

    /// Inside a stall every other failure counts as before: a thrown error, a malformed answer and `bad-args` at once;
    /// a timeout of `coach.*`, of the snapshots and of the ping itself at once (build 60's breaker scenario trips on
    /// three timed-out pings).
    func testEverythingElseCountsAtOnce() throws {
        var s = linked61()
        _ = s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 2)
        _ = s.intentFinished(select, boot: "b1", outcome: .failed(.javascript("x")), at: t0 + 3)
        _ = s.intentFinished(.tabsBar(BarMetrics(h: 83, safe: 34, rev: 2)), boot: "b1", outcome: .failed(.malformedReply("no ok")), at: t0 + 3.5)
        XCTAssertEqual(s.book.screens["tabs"]?.failures, 2)
        XCTAssertEqual(s.heldTimeouts, 1, "the hold still waits for an answer or the ping")
        let fx = s.intentFinished(select, boot: "b1", outcome: .failed(.page("bad-args")), at: t0 + 4)
        XCTAssertEqual(s.book.trip(screen: "tabs", pageBuild: "P1")?.detail, "3 in a row: script error: x, bad answer: no ok, page bad-args")
        XCTAssertEqual(fellBack(fx), [.failures])
        assertFellBackFirst(fx, "bad-args inside a stall")
        XCTAssertEqual(s.intentFinished(.ping, boot: "b1", outcome: .failed(.timeout), at: t0 + 6), [], "nothing live is left to count for")
        // coach.* keeps build 60's rule: three timeouts in a row trip coach (and the Coach tab goes with it)
        var c = linked61()
        var cfx: [LinkEffect] = []
        for i in 0 ..< 3 { cfx = c.intentFinished(send, boot: "b1", outcome: .failed(.timeout), at: t0 + Double(i)) }
        XCTAssertEqual(c.book.trip(screen: "coach", pageBuild: "P1")?.detail, "3 in a row: timeout, timeout, timeout")
        XCTAssertEqual(offs(cfx).map(\.description), ["coach failures", "coachHome needs [\"coach\"]"])
        XCTAssertFalse(cfx.contains(.pingWhenIdle))
        XCTAssertEqual(c.heldTimeouts, 0)
        var snap = linked61()
        for i in 0 ..< 3 { _ = snap.intentFinished(.coachHomeSnapshot, boot: "b1", outcome: .failed(.timeout), at: t0 + Double(i)) }
        XCTAssertNotNil(snap.book.trip(screen: "coachHome", pageBuild: "P1"))
        // three timed-out pings trip every live piece
        var p = linked61()
        var pfx: [LinkEffect] = []
        for i in 0 ..< 3 { pfx = p.intentFinished(.ping, boot: "b1", outcome: .failed(.timeout), at: t0 + Double(i)) }
        XCTAssertEqual(tripped(p), all)
        XCTAssertEqual(fellBack(pfx), [.failures])
        assertFellBackFirst(pfx, "three timed-out pings")
        var sixty = linked()
        for i in 0 ..< 3 { _ = sixty.intentFinished(.ping, boot: "b1", outcome: .failed(.timeout), at: t0 + Double(i)) }
        XCTAssertEqual(sixty.book.trip(screen: "coach", pageBuild: "P1")?.detail, "3 in a row: timeout, timeout, timeout", "build 60's scenario")
    }

    /// A ping that ends with no answer at all (its document went, or none was linked: the host's `pingLost`) counts
    /// nothing and lets the next hold ask again; the holds wait for an answer or a ping's failure as before. Another
    /// boot's report changes nothing.
    func testALostPingLetsTheNextHoldAskAgain() {
        var s = linked61()
        XCTAssertEqual(s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 2), [.pingWhenIdle])
        XCTAssertEqual(s.intentFinished(.tabsBar(BarMetrics(h: 83, safe: 34, rev: 1)), boot: "b1", outcome: .failed(.timeout), at: t0 + 4), [], "asked once")
        s.pingLost(boot: "b0")
        XCTAssertEqual(s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 5), [], "another boot's ping: still waiting for this one's")
        s.pingLost(boot: "b1")
        XCTAssertEqual(s.heldTimeouts, 3, "nothing counted, nothing dropped")
        XCTAssertEqual(s.book, BreakerBook())
        XCTAssertEqual(s.intentFinished(.shellCovered(on: true), boot: "b1", outcome: .failed(.timeout), at: t0 + 6), [.pingWhenIdle], "the next hold asks again")
        XCTAssertEqual(s.heldTimeouts, 4)
        // the new ping's answer drops every hold uncounted
        XCTAssertEqual(s.intentFinished(.ping, boot: "b1", outcome: ok, at: t0 + 7), [])
        XCTAssertEqual(s.heldTimeouts, 0)
        XCTAssertEqual(s.book, BreakerBook())
        XCTAssertEqual(s.liveScreens, all)
    }

    /// Holds belong to their boot: a document start drops them uncounted, and the gone document's ping counts nothing.
    func testADocumentStartDropsTheHolds() {
        var s = linked61()
        _ = s.intentFinished(select, boot: "b1", outcome: .failed(.timeout), at: t0 + 2)
        _ = s.intentFinished(.shellCovered(on: true), boot: "b1", outcome: .failed(.timeout), at: t0 + 4)
        XCTAssertEqual(s.documentStarted(pageBuild: "P1", at: t0 + 5), [.documentGone(boot: "b1")])
        XCTAssertEqual(s.heldTimeouts, 0)
        XCTAssertEqual(s.intentFinished(.ping, boot: "b1", outcome: .failed(.timeout), at: t0 + 6), [], "the gone document's ping")
        XCTAssertEqual(s.book, BreakerBook())
        XCTAssertTrue(s.tabsRoot, "a document start changes no root")
        _ = s.hello(HelloRequest(v: 1, page: "P1", screens: all, boot: "b2"), ownChecks: ScreenGate.Base(on: all), at: t0 + 7)
        XCTAssertEqual(s.liveScreens, all)
        XCTAssertEqual(s.intentFinished(select, boot: "b2", outcome: .failed(.timeout), at: t0 + 9), [.pingWhenIdle], "the new document asks for its own")
        // a hello from a new boot with no document start seen drops them too
        _ = s.hello(HelloRequest(v: 1, page: "P1", screens: all, boot: "b3"), ownChecks: ScreenGate.Base(on: all), at: t0 + 10)
        XCTAssertEqual(s.heldTimeouts, 0)
    }
}

extension NegotiationTable.Off {
    /// A `screenOff` effect as a row of the table.
    init?(_ effect: LinkEffect) {
        guard case .screenOff(let s, let r) = effect else { return nil }
        if case .needs(let n) = r { self.init(screen: s, why: r.code, needs: n) } else { self.init(screen: s, why: r.code) }
    }
}
