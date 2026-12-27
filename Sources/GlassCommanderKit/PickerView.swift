import SwiftUI

/// Side panel, path bar and file list, drawn over a dimmed background.
public struct PickerView: View {
    @Binding var state: PickerState
    /// What choosing does, for the key help: "add", "open".
    let verb: String
    let fileIcon: String
    let emptyText: String
    let onChoose: ([URL]) -> Void
    let onClose: () -> Void

    public init(state: Binding<PickerState>, verb: String = "open", fileIcon: String = "doc",
                emptyText: String = "This folder is empty",
                onChoose: @escaping ([URL]) -> Void, onClose: @escaping () -> Void) {
        _state = state
        self.verb = verb
        self.fileIcon = fileIcon
        self.emptyText = emptyText
        self.onChoose = onChoose
        self.onClose = onClose
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.45)
                .contentShape(Rectangle())
                .onTapGesture { onClose() }
            VStack(spacing: 10) {
                pathBar(state)
                HStack(spacing: 12) {
                    sidebar(state)
                        .frame(width: 180)
                        .focusBorder(state.focus == .side)
                    list(state)
                        .frame(maxWidth: .infinity)
                        .focusBorder(state.focus == .files)
                        .overlay(alignment: .top) { suggestionList(state) }
                }
                Text(footer(state))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(nsColor: .windowBackgroundColor).opacity(0.85)))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.3)))
            .shadow(color: Color.black.opacity(0.25), radius: 16, y: 8)
            .padding(.horizontal, 36)
            .padding(.vertical, 48)
        }
    }

    private func footer(_ state: PickerState) -> String {
        if state.focus == .path { return "type a path   ↑↓ choose   tab/→ complete   ↩ go   esc back" }
        if state.hinting { return "type a letter to open a folder or \(verb) a file   / path bar   esc leave letters" }
        if state.focus == .files {
            return "↑↓ move   →/↩ open   ← up   type to filter   space mark   ⌘↩ \(verb) folder or marked   / path   tab side panel   esc leave list"
        }
        return "F letters   / path bar   tab list   ⌘↩ \(verb) folder or marked   esc close"
    }

    private func pathBar(_ state: PickerState) -> some View {
        let editing = state.focus == .path
        return HStack(spacing: 8) {
            Image(systemName: "folder").foregroundStyle(Color.accentColor)
            Text(editing ? state.pathText + "▏" : (state.folder.path as NSString).abbreviatingWithTildeInPath)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .truncationMode(.head)
            Spacer(minLength: 0)
            if state.hinting { badge("/") }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 9).fill(Color.primary.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Color.accentColor.opacity(editing ? 0.9 : 0), lineWidth: 2))
        .contentShape(Rectangle())
        .onTapGesture { self.state.editPath() }
    }

    @ViewBuilder
    private func suggestionList(_ state: PickerState) -> some View {
        if state.focus == .path, !state.suggestions.isEmpty {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(state.suggestions.enumerated()), id: \.element.path) { offset, url in
                            row(icon: "folder.fill", name: url.lastPathComponent,
                                highlighted: offset == state.suggestionIndex, marked: false)
                                .id(url.path)
                                .onTapGesture {
                                    self.state.show(url)
                                    self.state.focus = .files
                                }
                        }
                    }
                    .padding(6)
                }
                .onChange(of: state.suggestionIndex) { _, new in
                    if let new, state.suggestions.indices.contains(new) { proxy.scrollTo(state.suggestions[new].path) }
                }
            }
            .frame(height: min(CGFloat(state.suggestions.count) * 29 + 12, 280))
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .windowBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.2)))
            .shadow(color: .black.opacity(0.4), radius: 10, y: 5)
        }
    }

    private func badge(_ label: String) -> some View {
        Text("[\(label.uppercased())]")
            .font(.system(size: 12, weight: .bold, design: .monospaced))
            .foregroundStyle(Color.yellow)
    }

    private func sidebar(_ state: PickerState) -> some View {
        let labels = state.hinting ? state.hintLabels : []
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(Array(state.places.enumerated()), id: \.element.id) { offset, place in
                        let current = place.url.path == state.folder.path
                        row(icon: "folder", name: place.name,
                            highlighted: state.focus == .side ? offset == state.placeIndex : current, marked: false,
                            hint: offset < labels.count ? labels[offset] : nil)
                            .id(offset)
                            .onTapGesture {
                                self.state.placeIndex = offset
                                self.state.show(place.url)
                                self.state.focus = .files
                            }
                    }
                }
                .padding(6)
            }
            .onChange(of: state.placeIndex) { _, new in proxy.scrollTo(new) }
        }
    }

    private func list(_ state: PickerState) -> some View {
        let labels = state.hinting ? state.hintLabels : []
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Spacer()
                if !state.marked.isEmpty { Text("\(state.marked.count) marked").font(.system(size: 11)) }
                if !state.filter.isEmpty {
                    Text("filter: \(state.filter)").font(.system(size: 11)).foregroundStyle(Color.yellow)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(state.visible.enumerated()), id: \.element.id) { offset, entry in
                            row(icon: entry.isFolder ? "folder.fill" : fileIcon, name: entry.url.lastPathComponent,
                                highlighted: state.focus != .side && offset == state.index,
                                marked: state.marked.contains(entry.url),
                                hint: state.places.count + offset < labels.count ? labels[state.places.count + offset] : nil)
                                .id(entry.id)
                                .onTapGesture(count: 2) {
                                    if entry.isFolder { self.state.show(entry.url) } else { onChoose([entry.url]) }
                                }
                                .onTapGesture {
                                    self.state.focus = .files
                                    self.state.index = offset
                                }
                        }
                    }
                    .padding(6)
                }
                .onChange(of: state.index) { _, _ in
                    if let id = self.state.highlighted?.id { proxy.scrollTo(id) }
                }
            }
            .overlay {
                if state.visible.isEmpty {
                    Text(state.failed ? "macOS did not allow opening this folder" : emptyText)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func row(icon: String, name: String, highlighted: Bool, marked: Bool, hint: String? = nil) -> some View {
        HStack(spacing: 8) {
            if let hint { badge(hint) }
            Image(systemName: icon)
                .frame(width: 18)
                .foregroundStyle(Color.accentColor)
            Text(name).font(.system(size: 13)).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            if marked { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.yellow) }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 7).fill(Color.accentColor.opacity(highlighted ? 0.35 : 0)))
        .contentShape(Rectangle())
    }
}

private extension View {
    func focusBorder(_ active: Bool) -> some View {
        overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(active ? 0.9 : 0), lineWidth: 2)
                .allowsHitTesting(false)
        )
    }
}
