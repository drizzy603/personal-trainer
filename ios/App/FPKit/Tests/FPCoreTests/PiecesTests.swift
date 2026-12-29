import Foundation
import XCTest
import FPCore

/// Fixtures/shell/negotiation.json (contract D42), read by PiecesTests and LinkStateTests: the rows and the few readers
/// both need. The page's mock is held to the same file (P13).
enum NegotiationTable {
    static let pieces = ShellPieces.all
    static let page = "P1"
    /// The pieces of builds 61 to 64, which had no native Settings: the tests about those builds name them.
    static let build61 = ["coach", "coachHome", "tabs"]
    /// Build 65's, which had no native Progress.
    static let build65 = ["coach", "coachHome", "settings", "tabs"]
    /// Build 66's, which had no native Log.
    static let build66 = ["coach", "coachHome", "progress", "settings", "tabs"]
    /// Build 67's, which had no native workout.
    static let build67 = ["coach", "coachHome", "log", "progress", "settings", "tabs"]
    /// Build 68's, which had no native programme.
    static let build68 = ["coach", "coachHome", "log", "progress", "settings", "tabs", "workout"]

    static func rows(_ section: String) throws -> [JSONValue] {
        let table = try FixtureFiles.json("shell/negotiation.json")
        return try XCTUnwrap(table[section]?.array, "negotiation.json has no \(section) rows")
    }

    static func strings(_ v: JSONValue?) -> [String] { (v?.array ?? []).compactMap(\.string) }

    static func needs(_ v: JSONValue?) -> [String: [String]] {
        (v?.object ?? [:]).mapValues { strings($0) }
    }

    /// The pieces off `needs` in a gate's answer, with what they need.
    static func needs(of off: [String: ScreenGate.Off]) -> [String: [String]] {
        off.compactMapValues { if case .needs(let n) = $0 { return n } else { return nil } }
    }

    /// A row's `want.off`: each screens.off the page hears, as (screen, reason code, needs).
    static func offs(_ v: JSONValue?) -> [Off] {
        (v?.array ?? []).map { Off(screen: $0["screen"]?.string ?? "?", why: $0["why"]?.string ?? "?", needs: strings($0["needs"])) }
    }

    struct Off: Equatable, CustomStringConvertible {
        var screen: String
        var why: String
        var needs: [String]

        init(screen: String, why: String, needs: [String] = []) {
            self.screen = screen
            self.why = why
            self.needs = needs
        }

        var description: String { needs.isEmpty ? "\(screen) \(why)" : "\(screen) \(why) \(needs)" }
    }
}

/// The pieces that depend on each other (contract 2.2, 3.2, 10.3, I12, ShellPieces), as a rule and as the shared table.
final class PiecesTests: XCTestCase {
    private let all = ShellPieces.all
    /// A binary with every piece the rule knows.
    private let shell69 = ShellContract(shell: "69", screens: ShellPieces.all)

    // MARK: The rule

    /// Every subset of the eight pieces with a live tab root and without (512 rows), from the table: the pieces on and
    /// the `needs` of each piece off only because of another, `["root"]` included.
    func testEverySubsetWithAndWithoutATabRoot() throws {
        let rows = try NegotiationTable.rows("resolve")
        var seen = Set<String>()
        for row in rows {
            let base = NegotiationTable.strings(row["base"])
            let tabsRoot = try XCTUnwrap(row["tabsRoot"]?.bool)
            let tag = "\(base) tabsRoot \(tabsRoot)"
            XCTAssertEqual(base, all.filter(base.contains), "\(tag): the table lists pieces in the binary's order")
            let r = ShellPieces.resolve(base, tabsRoot: tabsRoot)
            XCTAssertEqual(r.on, NegotiationTable.strings(row["on"]), tag)
            XCTAssertEqual(r.needs, NegotiationTable.needs(row["needs"]), tag)
            // the set form agrees, and a piece off for its own reason never reports needs
            let s = ShellPieces.resolve(base: Set(base), tabsRoot: tabsRoot)
            XCTAssertEqual(s.on, Set(r.on), tag)
            XCTAssertEqual(s.needs, r.needs, tag)
            XCTAssertTrue(Set(r.needs.keys).isSubset(of: Set(base).subtracting(r.on)), tag)
            XCTAssertTrue(seen.insert(tag).inserted, "\(tag) twice")
        }
        // every subset, under both roots, exactly once
        var subsets: [[String]] = [[]]
        for p in all { subsets += subsets.map { $0 + [p] } }
        XCTAssertEqual(seen, Set(subsets.flatMap { s in [true, false].map { "\(s) tabsRoot \($0)" } }))
        XCTAssertEqual(rows.count, 512)
    }

    /// The contract's own sentences, written out beside the table (a second oracle for it).
    func testTheRuleAsTheContractWritesIt() {
        let all = NegotiationTable.build61
        // 2.2: tabs on iff its checks pass and the root is a live tab root; under any other root it needs the root
        XCTAssertEqual(ShellPieces.resolve(["tabs"], tabsRoot: true).on, ["tabs"])
        XCTAssertEqual(ShellPieces.resolve(["tabs"], tabsRoot: false).needs, ["tabs": ["root"]])
        XCTAssertEqual(ShellPieces.root, "root")
        // coachHome iff its checks pass, tabs on and coach's checks pass; it needs whichever is missing
        XCTAssertEqual(ShellPieces.resolve(all, tabsRoot: true).on, all)
        XCTAssertEqual(ShellPieces.resolve(["coachHome", "tabs"], tabsRoot: true).needs, ["coachHome": ["coach"]])
        XCTAssertEqual(ShellPieces.resolve(["coach", "coachHome"], tabsRoot: true).needs["coachHome"], ["tabs"])
        XCTAssertEqual(ShellPieces.resolve(["coachHome"], tabsRoot: false).needs, ["coachHome": ["tabs", "coach"]])
        // coach under a live tab root is joint with coachHome; under a classic root it is 60's overlay, alone
        XCTAssertEqual(ShellPieces.resolve(["coach", "tabs"], tabsRoot: true).on, ["tabs"])
        XCTAssertEqual(ShellPieces.resolve(["coach", "tabs"], tabsRoot: true).needs, ["coach": ["coachHome"]])
        XCTAssertEqual(ShellPieces.resolve(all, tabsRoot: false).on, ["coach"])
        XCTAssertEqual(ShellPieces.resolve(all, tabsRoot: false).needs, ["tabs": ["root"], "coachHome": ["tabs"]])
        // a piece off for its own reason never reports needs
        XCTAssertEqual(ShellPieces.resolve(["coach"], tabsRoot: false).needs, [:])
        XCTAssertNil(ShellPieces.resolve(["coach", "coachHome"], tabsRoot: true).needs["tabs"])
        // a name the rule does not know passes through; the list's order is kept, each piece once
        XCTAssertEqual(ShellPieces.resolve(["atlas", "coach", "coachHome", "tabs"], tabsRoot: true).on, ["atlas", "coach", "coachHome", "tabs"])
        XCTAssertEqual(ShellPieces.resolve(["atlas", "coach"], tabsRoot: true).on, ["atlas"])
        XCTAssertEqual(ShellPieces.resolve(["tabs", "coach", "coachHome", "coach"], tabsRoot: true).on, ["tabs", "coach", "coachHome"])
        XCTAssertEqual(ShellPieces.all, ShellContract.binaryScreens, "the rule knows this binary's pieces")
    }

    /// Build 65's piece, in its own sentences: settings needs tabs, nothing needs settings, and the Coach's two never do.
    func testSettingsNeedsTheBarAndNothingNeedsSettings() {
        let all = NegotiationTable.build65
        XCTAssertEqual(ShellPieces.resolve(["settings", "tabs"], tabsRoot: true).on, ["settings", "tabs"])
        XCTAssertEqual(ShellPieces.resolve(["settings"], tabsRoot: true).needs, ["settings": ["tabs"]])
        XCTAssertEqual(ShellPieces.resolve(all, tabsRoot: false).on, ["coach"])
        XCTAssertEqual(ShellPieces.resolve(all, tabsRoot: false).needs, ["tabs": ["root"], "coachHome": ["tabs"], "settings": ["tabs"]])
        for root in [true, false] {
            for base in [["coach"], ["coach", "tabs"], ["coach", "coachHome"], ["coach", "coachHome", "tabs"], ["tabs"]] {
                let without = ShellPieces.resolve(base, tabsRoot: root), with = ShellPieces.resolve(base + ["settings"], tabsRoot: root)
                XCTAssertEqual(with.on.filter { $0 != "settings" }, without.on, "\(base) \(root)")
                XCTAssertEqual(with.needs.filter { $0.key != "settings" }, without.needs, "\(base) \(root)")
            }
        }
    }

    /// Build 66's second tab over the page: progress needs tabs, nothing needs it, and it and settings leave each other alone.
    func testProgressNeedsTheBarAndNothingNeedsProgress() {
        XCTAssertEqual(ShellPieces.resolve(["progress", "tabs"], tabsRoot: true).on, ["progress", "tabs"])
        XCTAssertEqual(ShellPieces.resolve(["progress"], tabsRoot: true).needs, ["progress": ["tabs"]])
        XCTAssertEqual(ShellPieces.resolve(["progress", "tabs"], tabsRoot: false).needs, ["progress": ["tabs"], "tabs": ["root"]])
        for root in [true, false] {
            for base in [["coach"], ["settings", "tabs"], ["settings"], NegotiationTable.build61, NegotiationTable.build65] {
                let without = ShellPieces.resolve(base, tabsRoot: root), with = ShellPieces.resolve(base + ["progress"], tabsRoot: root)
                XCTAssertEqual(with.on.filter { $0 != "progress" }, without.on, "\(base) \(root)")
                XCTAssertEqual(with.needs.filter { $0.key != "progress" }, without.needs, "\(base) \(root)")
            }
        }
    }

    /// Build 67's third: log needs tabs, nothing needs it, and it leaves the other two alone.
    func testLogNeedsTheBarAndNothingNeedsLog() {
        XCTAssertEqual(ShellPieces.resolve(["log", "tabs"], tabsRoot: true).on, ["log", "tabs"])
        XCTAssertEqual(ShellPieces.resolve(["log"], tabsRoot: true).needs, ["log": ["tabs"]])
        XCTAssertEqual(ShellPieces.resolve(["log", "tabs"], tabsRoot: false).needs, ["log": ["tabs"], "tabs": ["root"]])
        for root in [true, false] {
            for base in [["coach"], ["progress", "tabs"], ["settings"], NegotiationTable.build61, NegotiationTable.build65, NegotiationTable.build66] {
                let without = ShellPieces.resolve(base, tabsRoot: root), with = ShellPieces.resolve(base + ["log"], tabsRoot: root)
                XCTAssertEqual(with.on.filter { $0 != "log" }, without.on, "\(base) \(root)")
                XCTAssertEqual(with.needs.filter { $0.key != "log" }, without.needs, "\(base) \(root)")
            }
        }
    }

    /// Build 68's: the workout is no tab but a layer over the Log. It needs log (which needs tabs), nothing needs it, and it
    /// leaves every other piece alone.
    func testTheWorkoutNeedsTheLogAndNothingNeedsTheWorkout() {
        XCTAssertEqual(NegotiationTable.build68, NegotiationTable.build67 + ["workout"])
        XCTAssertEqual(ShellTabs.layers, ["workout"])
        XCTAssertFalse(ShellTabs.overPage.contains("workout"))
        XCTAssertEqual(ShellPieces.resolve(["log", "tabs", "workout"], tabsRoot: true).on, ["log", "tabs", "workout"])
        XCTAssertEqual(ShellPieces.resolve(["tabs", "workout"], tabsRoot: true).needs, ["workout": ["log"]])
        XCTAssertEqual(ShellPieces.resolve(["log", "workout"], tabsRoot: true).needs, ["log": ["tabs"], "workout": ["log"]], "what is missing is said one step at a time")
        XCTAssertEqual(ShellPieces.resolve(["log", "tabs", "workout"], tabsRoot: false).needs, ["log": ["tabs"], "tabs": ["root"], "workout": ["log"]])
        for root in [true, false] {
            for base in [["coach"], ["log", "tabs"], ["log"], ["progress", "tabs"], NegotiationTable.build61, NegotiationTable.build66, NegotiationTable.build67] {
                let without = ShellPieces.resolve(base, tabsRoot: root), with = ShellPieces.resolve(base + ["workout"], tabsRoot: root)
                XCTAssertEqual(with.on.filter { $0 != "workout" }, without.on, "\(base) \(root)")
                XCTAssertEqual(with.needs.filter { $0.key != "workout" }, without.needs, "\(base) \(root)")
            }
        }
    }

    /// Build 69's: the native programme is no tab and no layer but a page that every native tab can hold. It needs tabs alone,
    /// nothing needs it, and it leaves every other piece alone.
    func testTheProgrammeNeedsTheTabBarAloneAndNothingNeedsTheProgramme() {
        XCTAssertEqual(ShellPieces.all.filter { $0 != "programme" }, NegotiationTable.build68)
        XCTAssertEqual(ShellPieces.all, (NegotiationTable.build68 + ["programme"]).sorted())
        XCTAssertEqual(ShellTabs.pages, ["programme"])
        XCTAssertFalse((ShellTabs.overPage + ShellTabs.layers + ShellTabs.ids).contains("programme"))
        XCTAssertEqual(ShellPieces.resolve(["programme", "tabs"], tabsRoot: true).on, ["programme", "tabs"])
        XCTAssertEqual(ShellPieces.resolve(["programme"], tabsRoot: true).needs, ["programme": ["tabs"]])
        XCTAssertEqual(ShellPieces.resolve(["programme", "tabs"], tabsRoot: false).needs, ["programme": ["tabs"], "tabs": ["root"]])
        for root in [true, false] {
            for base in [["coach"], ["log", "tabs"], ["log"], NegotiationTable.build61, NegotiationTable.build67, NegotiationTable.build68] {
                let without = ShellPieces.resolve(base, tabsRoot: root), with = ShellPieces.resolve(base + ["programme"], tabsRoot: root)
                XCTAssertEqual(with.on.filter { $0 != "programme" }, without.on, "\(base) \(root)")
                XCTAssertEqual(with.needs.filter { $0.key != "programme" }, without.needs, "\(base) \(root)")
            }
        }
    }

    // MARK: The hello

    /// Every hello row of the table: the gate's own checks for P1 (the OS step from `os`), the hello through
    /// ShellPieces.hello, then the gate again after the hello's declines and on the root after it (About's `needs`).
    func testEveryHelloRow() throws {
        let rows = try NegotiationTable.rows("hello")
        XCTAssertGreaterThanOrEqual(rows.count, 20)
        for row in rows {
            let tag = row["case"]?.string ?? "?"
            let base = NegotiationTable.strings(row["base"])
            let os = try XCTUnwrap(row["os"]?.int, tag)
            let root = try XCTUnwrap(row["root"]?.string, tag)
            XCTAssertTrue(["tabs", "classic", "fellBack"].contains(root), tag)
            XCTAssertFalse(root == "tabs" && os < ScreenGate.tabsMinOS, "\(tag): no tab root below iOS \(ScreenGate.tabsMinOS)")
            let want = try XCTUnwrap(row["want"], tag)
            let hello = HelloRequest(v: try XCTUnwrap(row["hello"]?["v"]?.int, tag), page: NegotiationTable.page,
                                     screens: NegotiationTable.strings(row["hello"]?["screens"]))
            // the pieces outside `base` fail their own checks (the device switch stands for any own reason here)
            let deviceOff = Set(all).subtracting(base)
            let gate = ScreenGate.base(binary: all, deviceOff: deviceOff, policy: .defaults, book: BreakerBook(), shellBuild: "69",
                                       pageBuild: NegotiationTable.page, os: os)
            if os < ScreenGate.tabsMinOS { XCTAssertEqual(gate.off["tabs"], .os, tag) }
            let live = root == "tabs"
            let o = ShellPieces.hello(hello, shell: shell69, available: gate.on, tabsRoot: live)
            let reply = HelloReply(o.negotiation)
            XCTAssertEqual(reply.v, want["v"]?.int, "\(tag): v")
            XCTAssertEqual(reply.why, want["why"]?.string, "\(tag): why")
            XCTAssertEqual(o.screens, NegotiationTable.strings(want["screens"]), "\(tag): screens")
            XCTAssertEqual(reply.screens, o.screens, tag)
            XCTAssertEqual(o.screens.contains("tabs"), want["tabs"]?.bool, "\(tag): tabs in the reply")
            XCTAssertEqual(o.declined, NegotiationTable.strings(want["declined"]), "\(tag): declined")
            XCTAssertEqual(o.fellBack?.rawValue, want["fellBack"]?.string, "\(tag): fellBack")
            // the gate after the hello: its declines recorded, the classic rule once fallen back
            var book = BreakerBook()
            for p in o.declined { book.decline(piece: p, page: NegotiationTable.page) }
            let after = ScreenGate.evaluate(binary: all, deviceOff: deviceOff, policy: .defaults, book: book, shellBuild: "69",
                                            pageBuild: NegotiationTable.page, tabsRoot: live && o.fellBack == nil, os: os)
            XCTAssertEqual(NegotiationTable.needs(of: after.off), NegotiationTable.needs(want["needs"]), "\(tag): needs")
            for p in o.declined { XCTAssertEqual(after.off[p], .declined(page: NegotiationTable.page), "\(tag): \(p) off page") }
            // I12: under a live tab root coach and coachHome are both negotiated or both not; never a fallback without one
            if live && o.fellBack == nil { XCTAssertEqual(o.screens.contains("coach"), o.screens.contains("coachHome"), "\(tag): joint") }
            if !live { XCTAssertNil(o.fellBack, "\(tag): only a live tab root falls back"); XCTAssertEqual(o.declined, [], tag) }
        }
    }

    /// A hello on a binary without `tabs` (build 60's shape) never reads a tab root, whatever the host says.
    func testABinaryWithoutTabsHasNoTabRoot() {
        let shell60 = ShellContract(shell: "60", screens: ["coach"])
        let o = ShellPieces.hello(HelloRequest(v: 1, page: "P1", screens: ["coach"]), shell: shell60, available: ["coach"], tabsRoot: true)
        XCTAssertEqual(o, ShellPieces.HelloOutcome(negotiation: .linked(v: 1, screens: ["coach"])))
        let gate = ScreenGate.evaluate(binary: ["coach"], deviceOff: [], policy: .defaults, book: BreakerBook(), shellBuild: "60",
                                       pageBuild: "P1", tabsRoot: true, os: 27)
        XCTAssertEqual(gate.on, ["coach"])
        XCTAssertEqual(gate.off, [:])
    }
}
