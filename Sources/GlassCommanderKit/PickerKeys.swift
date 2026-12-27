import AppKit

extension PickerState {
    /// Every key while the picker is up. Command shortcuts other than Command+Return pass through.
    public mutating func handle(_ event: NSEvent) -> Outcome {
        let flags = event.modifierFlags
        let isReturn = event.keyCode == 36 || event.keyCode == 76
        if flags.contains(.control) || (flags.contains(.command) && !isReturn) { return .ignored }

        let typed = String(String.UnicodeScalarView(
            (event.characters ?? "").unicodeScalars.filter { $0.value >= 32 && $0.value != 127 && $0.value < 0xF700 }))

        if isReturn, flags.contains(.command) {
            let target = highlighted.flatMap { $0.isFolder ? $0.url : nil } ?? folder
            return .choose(marked.isEmpty ? [target] : marked.sorted { $0.path < $1.path })
        }
        if focus == .path {
            pathKey(event.keyCode, typed)
            return .handled
        }

        switch event.keyCode {
        case 53: // escape: leave the letters, then the focus, then the picker
            if hinting {
                hinting = false
            } else if focus == .none {
                return .close
            } else {
                focus = .none
            }
        case 48: // tab: side panel <-> list
            hinting = false
            focus = focus == .files ? .side : .files
        case 126: move(-1)
        case 125: move(1)
        case 123: // left: parent folder
            if focus != .side { up() }
        case 124, 36, 76: // right / return
            if focus == .side {
                if places.indices.contains(placeIndex) {
                    show(places[placeIndex].url)
                    focus = .files
                }
            } else if let entry = highlighted {
                if entry.isFolder {
                    show(entry.url)
                } else if isReturn {
                    return .choose([entry.url])
                }
            }
        case 49: // space: mark
            if focus != .side, let entry = highlighted {
                if marked.remove(entry.url) == nil { marked.insert(entry.url) }
                move(1)
            }
        case 51: // backspace: shorten the filter, then go up
            if filter.isEmpty { up() } else { filter.removeLast() }
        default:
            if typed == "/" {
                editPath()
            } else if focus == .files {
                filter += typed
            } else if hinting {
                hintTyped += typed.lowercased()
                let labels = hintLabels
                if let hit = labels.firstIndex(of: hintTyped) {
                    if hit < places.count {
                        show(places[hit].url)
                        focus = .none
                    } else {
                        let entry = visible[hit - places.count]
                        if entry.isFolder {
                            show(entry.url)
                        } else {
                            return .choose([entry.url])
                        }
                    }
                } else if !labels.contains(where: { $0.hasPrefix(hintTyped) }) {
                    hintTyped = ""
                }
            } else if typed.lowercased() == "f" {
                hinting = true
                hintTyped = ""
            }
        }
        return .handled
    }

    private mutating func pathKey(_ code: UInt16, _ typed: String) {
        switch code {
        case 53: focus = .files
        case 36, 76: goToPath()
        case 48, 124: completePath()
        case 125, 126:
            guard !suggestions.isEmpty else { return }
            let next = (suggestionIndex ?? (code == 125 ? -1 : 1)) + (code == 125 ? 1 : -1)
            suggestionIndex = min(max(next, 0), suggestions.count - 1)
        case 51: setPath(String(pathText.dropLast()))
        default:
            guard !typed.isEmpty else { return }
            // "/" or "~" right after a "/" starts a new path from the root or home
            if typed == "/" || typed == "~", pathText.hasSuffix("/") {
                setPath(typed == "~" ? "~/" : "/")
            } else {
                setPath(pathText + typed)
            }
        }
    }
}
