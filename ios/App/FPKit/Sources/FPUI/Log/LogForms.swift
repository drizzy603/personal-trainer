#if os(iOS)
import SwiftUI
import UIKit
import FPCore

// The forms of the native Log in its store and on the glass: read from the page, typed into here, checked, filled and
// saved by the page. What is typed is the glass' alone (`LogKept.drafts`, by a form's key) until it is saved or cancelled;
// a form's sheet may go for many reasons, and its words stay for the next time.

/// The form on the glass: what the page said it is, and what is known of it beside its words.
struct LogFormUp: Equatable {
    var form: LogForm
    var state = LogFormState()
    var key: String { form.key }
}

/// What the store keeps for its forms beside the one that is up.
struct LogFormsKept {
    /// One for the words of a form, from its first Save until they are filed or let go: the same Save heard twice files one
    /// log.
    var nonces: [String: String] = [:]
    /// The form that went for a screen of the page's that it asked for itself (a link in it): it comes back when that visit
    /// ends. `began`: the visit has.
    var back: (key: String, at: Date, began: Bool)?
    /// The form being read, and the numbers of the newest read, check and fill: an answer to an older one is dropped.
    var reading: String?
    var read = 0, check = 0, fill = 0
    /// Numbers the faults, so that one said again is said anew.
    var faults = 0
    /// The form another one became when its type was changed: the words typed are under that one's key.
    var became: [String: String] = [:]
    /// How long after the last key the page is asked for the line under the figures.
    var checkSeconds: TimeInterval = 0.15
}

extension ProgressStore {
    /// How long after a link in a form the page's screen may take to begin and still be the one that form asked for.
    static let backSeconds: TimeInterval = 3

    // MARK: Coming and going

    /// Reads a form and brings it up, with the words typed into it before. `from`: the form on the glass it takes the place
    /// of, another type of activity, whose common words go along.
    func openForm(_ asked: String, pressed: Bool, from old: String? = nil) {
        // the words typed into it may wait under the type it was changed to
        let key = old == nil && glass.drafts[asked] == nil ? forms.became[asked].flatMap { glass.drafts[$0] == nil ? nil : $0 } ?? asked : asked
        guard tab.at != nil, up, !visiting, form?.key != key, forms.reading != key else { return }
        forms.read += 1
        let n = forms.read
        forms.reading = key
        ask(.logRead(what: "form", key: key, fields: nil, text: nil), of: key) { [weak self] outcome in
            guard let self, self.forms.read == n else { return }
            self.forms.reading = nil
            // the tab went to the page meanwhile, or the form it was to follow did
            guard self.up, old == nil || self.form?.key == old else { return }
            if case .answered(.done(let reply)) = outcome, let form = try? LogForm(answer: reply.value) { return self.show(form, from: old) }
            self.note("form \(Self.word(key)): \(outcome.isDone ? "not a form" : outcome.word)")
            // the type that was chosen is not to be had: the one before it stands, and the form says so (a toast would lie
            // under its sheet)
            if let old, let was = self.form?.form.field("type")?.value {
                self.glass.type(was, into: "type", of: old)
                return self.fault(nil, Self.notOpened)
            }
            if pressed { self.toast(Self.notOpened) }
        }
    }

    private func show(_ f: LogForm, from old: String?) {
        said(f.skipped)
        if let was = form?.key, was != f.key, was != old { glass.put(away: was) }
        if let old, old != f.key {
            forms.nonces[f.key] = forms.nonces.removeValue(forKey: old)
            for (first, now) in forms.became where now == old { forms.became[first] = f.key }
            forms.became[old] = f.key
        }
        let draft = glass.open(f, from: old)
        var state = LogFormState()
        state.live = f.live
        (forms.check, forms.fill) = (forms.check + 1, forms.fill + 1)
        form = LogFormUp(form: f, state: state)
        note("form \(Self.word(f.key)) up, \(f.fields.count) fields, \(draft.touched.count) typed")
        // the line the page sent is of its own figures, not of those typed here before
        if !draft.touched.isEmpty { checkSoon() }
        hooks.formed(false)
        tellWhere()
    }

    /// The form goes from the glass. `drop`: its words too (saved, or cancelled); else they stay where somebody typed any.
    /// `back`: by the owner's own hand (Save, Cancel, a drag, a link), so the list is under the finger again; not when
    /// something took the Log's screen.
    private func formGone(drop: Bool, back: Bool = true) {
        guard let key = form?.key else { return }
        (forms.check, forms.fill) = (forms.check + 1, forms.fill + 1)
        if drop { glass.drop(key) } else { glass.put(away: key) }
        if glass.drafts[key] == nil { forms.nonces[key] = nil }
        form = nil
        note("form \(Self.word(key)) \(drop ? "gone" : "put away")")
        changed()
        hooks.formed(back)
        tellWhere()
    }

    /// Whatever takes the Log's own screen away closes the form first, and its words stay: the page selected another tab or
    /// took the Log back (a workout), a screen of the page's came up, the root fell back. No form waits to be read, or to
    /// come back, either.
    func putFormAway() {
        (forms.read, forms.reading, forms.back) = (forms.read + 1, nil, nil)
        formGone(drop: false, back: false)
    }

    /// A finger dragged the sheet away, or tapped beside it.
    func formDragged() { formGone(drop: false) }

    /// A screen of the page's came up over the tab, or went. One that the form asked for itself (a link) gives the form back.
    func formVisit(_ on: Bool) {
        let back = forms.back
        if on { putFormAway() }
        forms.back = nil
        guard let back else { return }
        if on {
            if Date().timeIntervalSince(back.at) < Self.backSeconds { forms.back = (back.key, back.at, true) }
        } else if back.began {
            openForm(back.key, pressed: false)
        }
    }

    // MARK: What the form tells

    var formActions: LogFormActions {
        var a = LogFormActions()
        a.type = { [weak self] value, field in self?.typed(value, into: field) }
        a.save = { [weak self] in self?.saveForm() }
        a.cancel = { [weak self] in self?.formGone(drop: true) }
        a.fill = { [weak self] text in self?.fillForm(text) }
        a.open = { [weak self] tap in self?.formLink(tap) }
        return a
    }

    /// What stands in the form now, as the page reads it.
    private func fields(of up: LogFormUp) -> [String: JSONValue]? {
        glass.drafts[up.key]?.fields(up.form, today: model?.today).object
    }

    func typed(_ value: LogForm.Value, into field: String) {
        // what is on its way to the page is what is saved
        guard let up = form, !up.state.saving, glass.drafts[up.key]?[field] != value else { return }
        glass.type(value, into: field, of: up.key)
        // another type of activity is another form: its own fields, and what the two have in common kept
        if field == "type", up.key == "activity" || up.key.hasPrefix("activity:"), !value.text.isEmpty {
            let next = "activity:" + value.text
            // back to its own type before the other one's form came
            if next == up.key { (forms.read, forms.reading) = (forms.read + 1, nil) } else { return openForm(next, pressed: true, from: up.key) }
        }
        checkSoon()
    }

    /// Asks the page for the line under the figures once the keys have rested.
    private func checkSoon() {
        forms.check += 1
        let n = forms.check
        DispatchQueue.main.asyncAfter(deadline: .now() + forms.checkSeconds) { [weak self] in
            guard let self, self.forms.check == n, let up = self.form, let fields = self.fields(of: up) else { return }
            self.ask(.logRead(what: "check", key: up.key, fields: fields, text: nil), of: up.key) { [weak self] outcome in
                // of older words, or of another form: nothing
                guard let self, self.forms.check == n, self.form?.key == up.key, case .answered(.done(let reply)) = outcome else { return }
                self.form?.state.live = reply.value["live"]?.string.flatMap { $0.isEmpty ? nil : $0 }
            }
        }
    }

    private func fault(_ field: String?, _ text: String) {
        forms.faults += 1
        form?.state.fault = .init(field: field, text: text, n: forms.faults)
    }

    /// What the page said was wrong, else that nothing came of it.
    private static func words(_ said: IntentReply?) -> String {
        said?.value["text"]?.string.flatMap { $0.isEmpty ? nil : $0 } ?? SettingsStore.notThrough
    }

    func saveForm() {
        guard let up = form, !up.state.saving, forms.reading == nil, let fields = fields(of: up) else { return }
        let key = up.key, nonce = forms.nonces[key] ?? UUID().uuidString
        forms.nonces[key] = nonce
        // no line comes any more for words that are on their way
        forms.check += 1
        form?.state.saving = true
        ask(.logSave(key: key, fields: fields, nonce: nonce), of: key) { [weak self] outcome, said in
            guard let self else { return }
            let here = self.form?.key == key
            if outcome.isDone {
                // filed: also when the sheet went meanwhile
                self.forms.nonces[key] = nil
                if here { self.formGone(drop: true) } else { self.glass.drop(key) }
                return
            }
            guard here else { return }
            self.form?.state.saving = false
            if case .answered(.refused("invalid")) = outcome { self.fault(said?.value["field"]?.string, Self.words(said)) } else { self.fault(nil, Self.words(said)) }
        }
    }

    /// The words of "Describe it" go to the Coach, and what it read of them into the fields; nothing is saved.
    func fillForm(_ text: String) {
        guard let up = form, !up.state.filling, let fields = fields(of: up),
              let describe = up.form.fields.first(where: { if case .describe = $0.kind { return true } else { return false } }) else { return }
        forms.fill += 1
        let n = forms.fill
        form?.state.filling = true
        ask(.logRead(what: "fill", key: up.key, fields: fields, text: text), of: up.key) { [weak self] outcome, said in
            guard let self, self.forms.fill == n, self.form?.key == up.key else { return }
            self.form?.state.filling = false
            guard case .answered(.done(let reply)) = outcome, let found = reply.value["fields"]?.object else { return self.fault(describe.id, Self.words(said)) }
            for (id, value) in found {
                if let s = value.string, let f = up.form.field(id), f.id != describe.id { self.glass.type(.text(s), into: id, of: up.key) }
            }
            self.checkSoon()
        }
    }

    /// A link in the form: the form goes, the page's screen comes, and after it the form with its words.
    private func formLink(_ tap: ProgressTap) {
        guard let key = form?.key, !visiting, !screenOut else { return }
        guard case .open(let id, let args) = tap else {
            formGone(drop: false)
            return perform(tap, on: nil)
        }
        formGone(drop: false)
        forms.back = (key, Date(), false)
        send(tab.open(id, args?.object?.compactMapValues(\.string)), as: Self.screen, of: id) { [weak self] outcome in
            guard let self, !outcome.isDone, self.forms.back?.key == key else { return }
            // no screen comes: the form is there again
            self.forms.back = nil
            if outcome.isStale { self.toast(Self.notOpened) }
            self.openForm(key, pressed: false)
        }
    }

    /// For the report: the form's kind, counts and states, never a word typed.
    func describeForm() -> Any {
        guard let up = form else { return NSNull() }
        let draft = glass.drafts[up.key]
        return ["kind": Self.word(up.key), "fields": up.form.fields.map(\.kind.name), "typed": draft?.touched.count ?? 0, "live": up.state.live != nil,
                "fault": up.state.fault.map { $0.field.map(Self.word) ?? "form" } ?? NSNull(), "saving": up.state.saving, "filling": up.state.filling]
    }
}

/// What the sheet draws: the store's form, and while the sheet slides away the one that went, as it last was.
struct LogFormHolder: View {
    @ObservedObject var store: ProgressStore
    var tall: (CGFloat) -> Void = { _ in }
    @State private var last: Drawn?

    struct Drawn: Equatable {
        let form: LogForm
        let draft: LogDraft
        let state: LogFormState
    }

    private var now: Drawn? { store.form.map { Drawn(form: $0.form, draft: store.glass.drafts[$0.key] ?? LogDraft(), state: $0.state) } }

    private var actions: LogFormActions {
        guard store.form != nil else { return LogFormActions() }
        var a = store.formActions
        a.tall = tall
        return a
    }

    var body: some View {
        let d = now ?? last
        Group {
            if let d, let m = store.model as? LogModel {
                LogFormView(model: m, form: d.form, draft: d.draft, state: d.state, actions: actions)
            }
        }
        .onChange(of: now, initial: true) { _, n in if let n { last = n } }
    }
}

/// A form's sheet, the iPhone's own: as tall as the form, then large. It closes nothing by itself but under a finger, which
/// it tells (`dragged`). The form is drawn by a hosting controller of its own inside it (`form`), so that what rests
/// (`restView`) lies beside the form's view and never in it: SwiftUI reports a view of ours in a hosting controller's
/// view as a fault ("may result in a broken view hierarchy").
final class LogFormSheet: UIViewController, UISheetPresentationControllerDelegate {
    private let dragged: () -> Void
    private let form: UIHostingController<LogFormHolder>
    /// How high the form is without the safe area under it (0: not laid out yet).
    private(set) var tall: CGFloat = 0
    /// It stands: UIKit has brought it up, and takes a dismissal. From then it rests (`rest`).
    var up = false { didSet { if up, !oldValue { stood() } } }
    /// How long it takes no touch once it stands, the store's own rest (`restSeconds`): it comes up under the finger that
    /// pressed its button, and its Save stands where that button was. The second of two taps, 0.7 s after the first, pressed
    /// it and filed a weigh-in nobody meant (27 Dec: the weight form is whole with nothing typed).
    private let rest: TimeInterval
    /// Over the form from the moment the view is made until it has stood for `rest`: a touch that begins on it is lost.
    private let restView = RestView()
    private var standing = false
    private var rested = false
    private static let fits = UISheetPresentationController.Detent.Identifier("fits")

    init(store: ProgressStore, dragged: @escaping () -> Void) {
        self.dragged = dragged
        rest = store.restSeconds
        form = UIHostingController(rootView: LogFormHolder(store: store))
        super.init(nibName: nil, bundle: nil)
        form.rootView.tall = { [weak self] in self?.grow($0) }
        modalPresentationStyle = .pageSheet
        // the room's look, whatever the phone's
        if let m = store.model { overrideUserInterfaceStyle = m.paper ? .light : .dark }
        guard let sheet = sheetPresentationController else { return }
        sheet.detents = [.custom(identifier: Self.fits) { [weak self] context in
            let most = context.maximumDetentValue
            return min(self.map { $0.tall > 0 ? $0.tall : most * 0.6 } ?? most, most)
        }, .large()]
        sheet.prefersGrabberVisible = true
        sheet.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        addChild(form)
        form.view.frame = view.bounds
        form.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(form.view)
        form.didMove(toParent: self)
        guard rest > 0, !rested else { return }
        restView.takes = { _ in true }
        restView.frame = view.bounds
        restView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(restView)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        stood()
    }

    /// Once, at whichever comes first: the deck's word that UIKit has brought it up (`up`), or UIKit's own.
    private func stood() {
        guard !standing else { return }
        standing = true
        guard rest > 0 else { return endRest() }
        DispatchQueue.main.asyncAfter(deadline: .now() + rest) { [weak self] in MainActor.assumeIsolated { self?.endRest() } }
    }

    private func endRest() {
        rested = true
        restView.removeFromSuperview()
    }

    private func grow(_ height: CGFloat) {
        guard abs(height - tall) > 0.5 else { return }
        let first = tall == 0
        tall = height
        guard let sheet = sheetPresentationController else { return }
        if first { sheet.invalidateDetents() } else { sheet.animateChanges { sheet.invalidateDetents() } }
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) { dragged() }
}
#endif
