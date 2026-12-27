import Foundation

/// Browsing state of the picker. Feed it key events with `handle(_:)`, show it with `PickerView`.
public struct PickerState {
    public struct Entry: Identifiable {
        public let url: URL
        public let isFolder: Bool
        public var id: String { url.path }
    }

    /// What the host has to do after a key.
    public enum Outcome {
        /// Not a picker key: let the app handle it.
        case ignored
        case handled
        case close
        case choose([URL])
    }

    /// What the keys act on. Typing filters only in `files`; F shows letters in `side` and `none`.
    public enum Focus { case files, side, path, none }

    public let places: [Place]
    public internal(set) var placeIndex = 0
    public internal(set) var focus = Focus.files
    public internal(set) var hinting = false
    var hintTyped = ""
    public private(set) var pathText = ""
    public private(set) var suggestions: [URL] = []
    public internal(set) var suggestionIndex: Int?
    public private(set) var folder: URL
    public private(set) var entries: [Entry] = []
    public private(set) var failed = false
    public internal(set) var filter = "" { didSet { index = 0 } }
    public internal(set) var index = 0
    public var marked: Set<URL> = []

    /// Which files are listed; folders always are. Bundles such as apps count as files.
    private let accepts: (URL) -> Bool

    public init(folder: URL, places: [Place] = Places.load(), accepts: @escaping (URL) -> Bool = { _ in true }) {
        self.folder = folder
        self.places = places
        self.accepts = accepts
        show(folder)
    }

    public var visible: [Entry] {
        filter.isEmpty ? entries : entries.filter { $0.url.lastPathComponent.localizedStandardContains(filter) }
    }

    public var highlighted: Entry? {
        let list = visible
        return list.indices.contains(index) ? list[index] : nil
    }

    /// Lists folders and accepted files; hidden items are left out.
    mutating func show(_ target: URL) {
        folder = target.standardizedFileURL
        filter = ""
        index = 0
        hintTyped = ""
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey]
        do {
            let urls = try FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
            entries = urls.compactMap { url -> Entry? in
                let values = try? url.resolvingSymlinksInPath().resourceValues(forKeys: Set(keys))
                if values?.isDirectory == true, values?.isPackage != true {
                    return Entry(url: url.standardizedFileURL, isFolder: true)
                }
                return accepts(url) ? Entry(url: url.standardizedFileURL, isFolder: false) : nil
            }
            .sorted {
                if $0.isFolder != $1.isFolder { return $0.isFolder }
                return $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending
            }
            failed = false
        } catch {
            entries = []
            failed = true
        }
    }

    mutating func up() {
        guard folder.path != "/" else { return }
        let child = folder.lastPathComponent
        show(folder.deletingLastPathComponent())
        index = entries.firstIndex { $0.url.lastPathComponent == child } ?? 0
    }

    /// One label per side panel folder, then one per row: single letters while they suffice,
    /// otherwise two for all, so no label is the start of another.
    public var hintLabels: [String] {
        let letters = "abcdefghijklmnopqrstuvwxyz".map(String.init)
        let count = places.count + visible.count
        if count <= letters.count { return Array(letters.prefix(count)) }
        return Array(letters.flatMap { first in letters.map { first + $0 } }.prefix(count))
    }

    // MARK: path bar

    mutating func editPath() {
        let shown = (folder.path as NSString).abbreviatingWithTildeInPath
        focus = .path
        hinting = false
        setPath(shown.hasSuffix("/") ? shown : shown + "/")
    }

    /// Lists the folders that complete the last part of the typed path.
    mutating func setPath(_ text: String) {
        pathText = text
        let full = (text as NSString).expandingTildeInPath + (text.hasSuffix("/") ? "/" : "")
        let partial = text.hasSuffix("/") ? "" : (full as NSString).lastPathComponent
        let parent = text.hasSuffix("/") ? full : (full as NSString).deletingLastPathComponent
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: URL(fileURLWithPath: parent.isEmpty ? "/" : parent),
            includingPropertiesForKeys: nil,
            options: partial.hasPrefix(".") ? [] : [.skipsHiddenFiles])) ?? []
        suggestions = urls.filter { url in
            var isDirectory: ObjCBool = false
            return url.lastPathComponent.lowercased().hasPrefix(partial.lowercased())
                && FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
                && isDirectory.boolValue && url.pathExtension != "app"
        }
        .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        suggestionIndex = partial.isEmpty || suggestions.isEmpty ? nil : 0
    }

    private var chosenSuggestion: URL? {
        suggestionIndex.flatMap { suggestions.indices.contains($0) ? suggestions[$0] : nil }
    }

    mutating func completePath() {
        guard let url = chosenSuggestion ?? suggestions.first else { return }
        setPath((url.path as NSString).abbreviatingWithTildeInPath + "/")
    }

    /// Return in the path bar: the chosen suggestion, else the typed folder.
    mutating func goToPath() {
        let typed = URL(fileURLWithPath: (pathText as NSString).expandingTildeInPath)
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: typed.path, isDirectory: &isDirectory)
        guard let target = chosenSuggestion ?? (exists && isDirectory.boolValue ? typed : nil) else { return }
        show(target)
        focus = .files
    }

    mutating func move(_ delta: Int) {
        if focus == .side {
            placeIndex = min(max(placeIndex + delta, 0), max(places.count - 1, 0))
        } else {
            index = min(max(index + delta, 0), max(visible.count - 1, 0))
        }
    }
}

