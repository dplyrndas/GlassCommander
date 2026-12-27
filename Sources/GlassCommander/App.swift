import AppKit
import GlassCommanderKit
import SwiftUI

final class Commander: ObservableObject {
    static let folderKey = "folder"
    @Published var state: PickerState
    /// Opens a chosen item; the self-test replaces it so that nothing is launched.
    var opener: (URL) -> Void = { NSWorkspace.shared.open($0) }

    init(folder: URL? = nil) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let saved = UserDefaults.standard.string(forKey: Self.folderKey)
            .flatMap { FileManager.default.fileExists(atPath: $0) ? URL(fileURLWithPath: $0) : nil }
        state = PickerState(folder: folder ?? saved ?? home)
    }

    func handleKey(_ event: NSEvent) -> Bool {
        var next = state
        switch next.handle(event) {
        case .ignored: return false
        case .handled: state = next
        case .close:
            state = next
            NSApp.hide(nil)
        case .choose(let urls):
            state = next
            open(urls)
        }
        return true
    }

    func open(_ urls: [URL]) {
        state.marked = []
        urls.forEach(opener)
    }

    func saveFolder() {
        UserDefaults.standard.set(state.folder.path, forKey: Self.folderKey)
    }
}

struct ContentView: View {
    @EnvironmentObject var commander: Commander

    var body: some View {
        PickerView(state: $commander.state,
                   onChoose: { commander.open($0) },
                   onClose: {})
            .frame(minWidth: 760, minHeight: 500)
            .background(KeyCatcher { commander.handleKey($0) })
            .onChange(of: commander.state.folder) { _, _ in
                if !CommandLine.arguments.contains("--selftest") { commander.saveFolder() }
            }
            .ignoresSafeArea()
    }
}

/// Raw key-down events of this view's window.
struct KeyCatcher: NSViewRepresentable {
    let handler: (NSEvent) -> Bool

    func makeNSView(context: Context) -> CatcherView {
        let view = CatcherView()
        view.handler = handler
        return view
    }

    func updateNSView(_ nsView: CatcherView, context: Context) {
        nsView.handler = handler
    }

    final class CatcherView: NSView {
        var handler: ((NSEvent) -> Bool)?
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil, monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, let host = self.window, NSApp.keyWindow === host else { return event }
                return self.handler?(event) == true ? nil : event
            }
        }

        deinit {
            if let monitor { NSEvent.removeMonitor(monitor) }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// A self-test must never come in front of the user's work.
    func applicationWillFinishLaunching(_ notification: Notification) {
        guard CommandLine.arguments.contains("--selftest") else { return }
        NSApp.setActivationPolicy(.accessory)
        NotificationCenter.default.addObserver(forName: NSWindow.didUpdateNotification, object: nil, queue: nil) { note in
            guard let window = note.object as? NSWindow, window.alphaValue != 0 else { return }
            window.alphaValue = 0
            window.ignoresMouseEvents = true
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct GlassCommanderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var commander: Commander
    private let selfTestDir: URL?

    init() {
        UserDefaults.standard.register(defaults: ["ApplePersistenceIgnoreState": true,
                                                  "NSTreatUnknownArgumentsAsOpen": "NO"])
        let args = CommandLine.arguments
        if let flag = args.firstIndex(of: "--selftest"), flag + 1 < args.count {
            let dir = URL(fileURLWithPath: args[flag + 1], isDirectory: true)
            selfTestDir = dir
            _commander = StateObject(wrappedValue: Commander(folder: SelfTest.prepare(dir)))
        } else {
            selfTestDir = nil
            _commander = StateObject(wrappedValue: Commander())
        }
    }

    var body: some Scene {
        Window("GlassCommander", id: "main") {
            ContentView()
                .environmentObject(commander)
                .onAppear {
                    if let selfTestDir { SelfTest.run(commander, in: selfTestDir) }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1000, height: 660)
    }
}
