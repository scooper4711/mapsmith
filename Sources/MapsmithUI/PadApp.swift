#if os(iOS)
import AppNotices
import MapsmithCore
import SwiftUI
import TablesideShared
import UIKit

/// The iPad and iPhone app: one window showing one map. Opening another file replaces it.
public struct MapsmithApp: App {
    @State private var inkPrices = InkPriceBook()
    @State private var clipboard = ClipboardWatcher()

    public init() {}

    private static var colorScheme: ColorScheme? {
        #if DEBUG
        return UITestSample.colorScheme
        #else
        return nil
        #endif
    }

    public var body: some Scene {
        WindowGroup {
            PadRootView()
                .environment(inkPrices)
                .preferredColorScheme(Self.colorScheme)
        }
        .commands {
            PadCommands(clipboard: clipboard)
            AboutCommands(info: .mapsmith)
        }

        AboutWindow(info: .mapsmith)
    }
}

/// File-menu commands for a hardware keyboard and the iPad's menu bar.
struct PadCommands: Commands {
    let clipboard: ClipboardWatcher
    @FocusedValue(\.documentRouter) private var router
    @FocusedValue(\.documentOpening) private var opening

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("New from Clipboard") { if let router { clipboard.open(with: router) } }
                .keyboardShortcut("n", modifiers: [.command, .option])
                .disabled(router == nil || !clipboard.hasMap)
            Button("Open…") { opening?.open() }
                .keyboardShortcut("o")
                .disabled(opening == nil)
            Button("Open from Scrollkeeper…") { opening?.openFromScrollkeeper() }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                .disabled(opening == nil)
        }
    }
}

/// The frontmost window's ways to open a file, for the menu bar: the same keys as on the Mac.
struct DocumentOpening {
    let open: () -> Void
    let openFromScrollkeeper: () -> Void
}

extension FocusedValues {
    /// The router of the frontmost window, for the menu bar.
    @Entry var documentRouter: DocumentRouter?
    @Entry var documentOpening: DocumentOpening?
}

/// The window: the map, the file browser, and the Open from Scrollkeeper, Ink Prices and About sheets.
struct PadRootView: View {
    @State private var model = AppModel()
    @State private var router = DocumentRouter()
    @State private var scrollkeeper = ScrollkeeperBridge(
        configuration: .mapsmith, launcher: PadLauncher(scrollkeeperFolder: Self.scrollkeeperFolder),
        libraryFolder: Self.scrollkeeperFolder)
    @State private var libraryChanges: LibraryChangeObserver?
    @State private var isChoosingFile = false
    @State private var isShowingScrollkeeper = false
    @State private var isShowingInkPrices = false
    @State private var isShowingAbout = false
    @Environment(InkPriceBook.self) private var inkPrices
    @Environment(\.scenePhase) private var scenePhase

    /// Scrollkeeper's folder in the App Group, or in the UI tests a demo one.
    private static var scrollkeeperFolder: URL? {
        #if DEBUG
        if let demo = UITestSample.scrollkeeperFolder { return demo }
        #endif
        return ToolkitGroup.scrollkeeperFolder()
    }

    var body: some View {
        ContentView()
            .environment(model)
            .environment(router)
            .environment(\.documentActions, DocumentActions(
                open: { isChoosingFile = true },
                openFromScrollkeeper: { isShowingScrollkeeper = true },
                showInkPrices: { isShowingInkPrices = true },
                showAbout: { isShowingAbout = true }))
            .focusedSceneValue(\.documentRouter, router)
            .focusedSceneValue(\.documentOpening, DocumentOpening(
                open: { isChoosingFile = true }, openFromScrollkeeper: { isShowingScrollkeeper = true }))
            .fileImporter(isPresented: $isChoosingFile, allowedContentTypes: [.pdf, .image]) { result in
                switch result {
                case let .success(url): router.open([url])
                case let .failure(error): model.errorMessage = "Opening failed: \(error.localizedDescription)"
                }
            }
            .sheet(isPresented: $isShowingScrollkeeper) { scrollkeeperSheet }
            .sheet(isPresented: $isShowingInkPrices) { inkPricesSheet }
            .sheet(isPresented: $isShowingAbout) { AboutSheet(info: .mapsmith) }
            .onOpenURL { router.open([$0]) }
            .onChange(of: router.pendingURLs, initial: true) { openPending() }
            .onChange(of: scenePhase) { if scenePhase == .active { scrollkeeper.refreshLibrary() } }
            .onAppear(perform: startFollowingScrollkeeper)
            #if DEBUG
            .task { if let sample = UITestSample.urlIfRequested() { router.open([sample]) } }
            #endif
    }

    private var scrollkeeperSheet: some View {
        NavigationStack {
            ScrollkeeperBrowser(bridge: scrollkeeper) { isShowingScrollkeeper = false }
                .navigationTitle("Open from Scrollkeeper")
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var inkPricesSheet: some View {
        NavigationStack {
            InkSettingsView(book: inkPrices)
                .environment(model)
                .navigationTitle("Ink Prices")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { isShowingInkPrices = false }
                    }
                }
        }
    }

    /// The iPad shows one file, so of several waiting only the newest opens.
    private func openPending() {
        guard let url = router.claimPending().last else { return }
        isShowingScrollkeeper = false
        model.open(url)
    }

    /// Scrollkeeper says when it rewrites its library list, so an open list follows its downloads.
    private func startFollowingScrollkeeper() {
        scrollkeeper.openDocuments = { [router] urls in router.open(urls) }
        guard libraryChanges == nil else { return }
        libraryChanges = LibraryChangeObserver { [scrollkeeper] in scrollkeeper.refreshLibrary() }
    }
}

/// The system side of `ApplicationLauncher` on the iPad. Scrollkeeper there takes no requests in the background:
/// Mapsmith reads its shared library and brings it forward with a map's download link to download it.
struct PadLauncher: ApplicationLauncher {
    // A literal URL that is known to parse.
    // swiftlint:disable:next force_unwrapping
    private static let scrollkeeperURL = URL(string: "scrollkeeper://")!

    /// Scrollkeeper's folder in the App Group, which it makes on its first launch.
    let scrollkeeperFolder: URL?

    var takesRequests: Bool { false }

    /// Scrollkeeper's link, when it registers one, or else its folder in the App Group, which it makes on its
    /// first launch.
    func isInstalled(_ bundleIdentifier: String) -> Bool {
        if UIApplication.shared.canOpenURL(Self.scrollkeeperURL) { return true }
        guard let folder = scrollkeeperFolder else { return false }
        return FileManager.default.fileExists(atPath: folder.path)
    }

    func openInBackground(_ url: URL) {}

    func openInForeground(_ url: URL) {
        UIApplication.shared.open(url)
    }

    func launch(_ bundleIdentifier: String) {
        UIApplication.shared.open(Self.scrollkeeperURL)
    }
}
#endif
