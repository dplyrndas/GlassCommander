import AppKit
import GlassCommanderKit

/// `GlassCommander --selftest DIR`: drives the real app with key events in a folder made under
/// DIR, saves a picture of its window there, and prints one PASS/FAIL line per step.
@MainActor
enum SelfTest {
    private static var started = false

    static func prepare(_ dir: URL) -> URL {
        let root = dir.appendingPathComponent("tree")
        let folder = root.appendingPathComponent("Folder")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in ["one.txt", "two.txt"] {
            try? Data(name.utf8).write(to: folder.appendingPathComponent(name))
        }
        return root
    }

    static func run(_ commander: Commander, in dir: URL) {
        guard !started else { return }
        started = true
        var opened: [String] = []
        commander.opener = { opened.append($0.lastPathComponent) }
        var failures = 0

        func report(_ step: String, _ ok: Bool) {
            print("\(ok ? "PASS" : "FAIL") \(step)")
            fflush(stdout)
            if !ok { failures += 1 }
        }
        func press(_ chars: String, _ code: UInt16, _ flags: NSEvent.ModifierFlags = []) {
            if let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                                            windowNumber: 0, context: nil, characters: chars,
                                            charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code) {
                _ = commander.handleKey(event)
            }
        }
        var names: [String] { commander.state.visible.map { $0.url.lastPathComponent } }

        var cameForward = false
        _ = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == getpid() { cameForward = true }
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            report("list", names == ["Folder"])
            press("\u{F703}", 124)
            report("enter folder", names == ["one.txt", "two.txt"])
            press("t", 17)
            press("w", 13)
            report("filter", names == ["two.txt"])
            press("\r", 36)
            report("open file", opened == ["two.txt"])
            press("\u{F702}", 123)
            press("\u{1b}", 53)
            press("f", 3)
            let labels = commander.state.hintLabels
            if let row = commander.state.visible.firstIndex(where: { $0.isFolder }) {
                for letter in labels[commander.state.places.count + row] { press(String(letter), 0) }
            }
            report("f letters", commander.state.folder.lastPathComponent == "Folder")
            press("\u{1b}", 53)
            press("\u{F702}", 123)
            press("/", 44)
            for letter in "Fol" { press(String(letter), 0) }
            report("path suggestions", commander.state.suggestions.map { $0.lastPathComponent } == ["Folder"])
            press("\r", 36)
            report("path go", commander.state.folder.lastPathComponent == "Folder")
            press(" ", 49)
            press(" ", 49)
            press("\r", 36, .command)
            report("open marked", opened == ["two.txt", "one.txt", "two.txt"] && commander.state.marked.isEmpty)

            try? await Task.sleep(nanoseconds: 500_000_000)
            var drawn = false
            if let view = NSApp.windows.first(where: { $0.isVisible })?.contentView,
               let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: rep)
                if let data = rep.representation(using: .png, properties: [:]) {
                    drawn = (try? data.write(to: dir.appendingPathComponent("window.png"))) != nil
                }
            }
            report("window.png", drawn)
            report("stayed in background", !cameForward)
            exit(failures == 0 ? 0 : 1)
        }
    }
}
