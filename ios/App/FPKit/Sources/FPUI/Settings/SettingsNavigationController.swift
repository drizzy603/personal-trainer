#if os(iOS)
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import FPCore

extension SettingsStore: TabPages {
    var look: (any NativeTabModel)? { model }
}

extension SettingsScreen: TabScreenContent {}

typealias SettingsScreenController = TabScreenController<SettingsScreen>

/// The native Settings tab's stack (build 65): the list at its root and a screen for each page open over it, all drawn
/// from the store's newest model (`TabStackController` says how the store's `path` and the stack follow each other), and
/// the picker of a file to import.
@MainActor
final class SettingsNavigationController: TabStackController, UIDocumentPickerDelegate, SettingsStage {
    /// The page's newest model and where the presses go.
    let store: SettingsStore
    /// The row whose file picker is up, and the picker.
    private var picking: String?
    private weak var picker: UIDocumentPickerViewController?

    init(store: SettingsStore, room: Room, paper: Bool) {
        self.store = store
        let firstTokens = Tokens.defaults(for: room, paper: paper)
        super.init(pages: store, room: room, paper: paper) { page in
            if let page, let own = store.programme.stores[page] {
                return TabScreenController(page: page, content: ProgrammeScreen(store: own, look: { store.model }, room: room, paper: paper)) {
                    (store.programme.title(page), store.model?.tokens ?? firstTokens)
                }
            }
            return SettingsScreenController(page: page, content: SettingsScreen(store: store, page: page, room: room, paper: paper)) {
                (page.map { store.page($0)?.title } ?? store.model?.title, store.model?.tokens ?? firstTokens)
            }
        }
        store.stage = self
        store.programme.stand(over: self)
        modelChanged()
        if !store.path.isEmpty { pathChanged(animated: false) }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(self, selector: #selector(keysAreUp), name: UIResponder.keyboardDidShowNotification, object: nil)
    }

    @objc private func keysAreUp() { store.keysAreUp() }

    // MARK: A file

    func pickFile(for id: String) {
        guard picking == nil, viewIfLoaded?.window != nil, presentedViewController == nil else { return store.picked(id, nil) }
        picking = id
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: SettingsImport.types, asCopy: true)
        picker.delegate = self
        picker.overrideUserInterfaceStyle = overrideUserInterfaceStyle   // the room's, whatever the phone's
        self.picker = picker
        present(picker, animated: true)
    }

    func dropPicker() {
        picking = nil
        picker?.dismiss(animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { picked(urls.first) }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { picked(nil) }

    private func picked(_ url: URL?) {
        guard let id = picking else { return }
        picking = nil
        store.picked(id, url)
    }
}
#endif
