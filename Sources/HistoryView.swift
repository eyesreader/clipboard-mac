import SwiftUI

final class PanelState: ObservableObject {
    @Published var query = "" { didSet { selection = 0 } }
    @Published var selection = 0
    @Published var canAutoPaste = true
    /// Changes on every open, so the search field takes focus again.
    @Published var openCount = 0
}

struct HistoryView: View {
    @ObservedObject var store: ClipStore
    @ObservedObject var state: PanelState
    var onPick: (ClipItem) -> Void
    var onEnablePaste: () -> Void
    var onSettings: () -> Void
    @FocusState private var searchFocused: Bool

    var body: some View {
        let items = store.filtered(state.query)
        VStack(spacing: 0) {
            HStack {
                Text("Clipboard").font(.headline)
                if store.paused {
                    Text("Paused").font(.caption).foregroundColor(.orange)
                }
                Spacer()
                Button("Clear all") { store.clearUnpinned() }
                    .disabled(!store.items.contains { !$0.pinned })
                    .help("Remove everything except pinned items")
                Button(action: onSettings) { Image(systemName: "gearshape") }
                    .buttonStyle(.plain).help("Settings").accessibilityLabel("Settings")
            }
            .padding(.horizontal, 14).padding(.top, 12)

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                TextField("Search", text: $state.query)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.07)))
            .padding(.horizontal, 12).padding(.vertical, 10)

            if !state.canAutoPaste {
                Button(action: onEnablePaste) {
                    HStack {
                        Text("Allow Accessibility so a click pastes directly")
                        Spacer()
                        Image(systemName: "chevron.right")
                    }
                    .font(.caption).padding(8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.15)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12).padding(.bottom, 8)
            }

            if items.isEmpty {
                Spacer()
                Image(systemName: "doc.on.clipboard").font(.system(size: 34)).foregroundColor(.secondary)
                Text(store.items.isEmpty ? "Copy something and it will show up here" : "No matches")
                    .foregroundColor(.secondary).padding(.top, 6)
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                ClipRow(item: item, store: store, selected: index == state.selection)
                                    .onTapGesture { onPick(item) }
                            }
                        }
                        .padding(.horizontal, 12).padding(.bottom, 12)
                    }
                    .onChange(of: state.selection) { i in
                        if items.indices.contains(i) { proxy.scrollTo(items[i].id) }
                    }
                    .onChange(of: state.openCount) { _ in
                        if let first = items.first { proxy.scrollTo(first.id, anchor: .top) }
                    }
                }
            }
        }
        .frame(width: 360, height: 460)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.12)))
        .onAppear { searchFocused = true }
        .onChange(of: state.openCount) { _ in searchFocused = true }
    }
}

struct ClipRow: View {
    let item: ClipItem
    let store: ClipStore
    let selected: Bool
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                content
                HStack(spacing: 4) {
                    if let app = item.appName { Text(app).lineLimit(1); Text("·") }
                    Text(item.date, style: .time)
                }
                .font(.caption2).foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 8) {
                iconButton(item.pinned ? "pin.fill" : "pin", item.pinned ? "Unpin" : "Pin") {
                    store.togglePin(item)
                }
                .opacity(hovering || selected || item.pinned ? 1 : 0.35)
                iconButton("trash", "Delete") { store.delete(item) }
                    .opacity(hovering || selected ? 1 : 0.35)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 9)
            .fill(Color.primary.opacity(hovering ? 0.11 : 0.055)))
        .overlay(RoundedRectangle(cornerRadius: 9)
            .stroke(Color.accentColor, lineWidth: selected ? 2 : 0))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }

    @ViewBuilder private var content: some View {
        switch item.kind {
        case .text:
            // Only lay out a preview: an item can be megabytes long.
            Text(String((item.text ?? "").prefix(400)).trimmingCharacters(in: .whitespacesAndNewlines))
                .lineLimit(4)
        case .image:
            if let image = store.thumbnail(item) {
                Image(nsImage: image).resizable().scaledToFit()
                    .frame(maxWidth: 260, maxHeight: 110, alignment: .leading)
                    .cornerRadius(5)
            } else {
                Label("Image unavailable", systemImage: "photo")
            }
        case .files:
            let paths = item.paths ?? []
            ForEach(Array(paths.prefix(3).enumerated()), id: \.offset) { _, path in
                HStack(spacing: 6) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable().frame(width: 18, height: 18)
                    Text((path as NSString).lastPathComponent).lineLimit(1).truncationMode(.middle)
                }
            }
            if paths.count > 3 { Text("+\(paths.count - 3) more").font(.caption).foregroundColor(.secondary) }
        }
    }

    private func iconButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 20, height: 20).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(label).accessibilityLabel(label)
    }
}
