import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var store: ClipStore
    var setHotKey: (HotKey) -> Bool
    var suspendHotKey: (Bool) -> Void
    var onEnablePaste: () -> Void
    var onShowGuide: () -> Void
    var onAbout: () -> Void

    @State private var openAtLogin = LoginItem.isEnabled
    @State private var trusted = AXIsProcessTrusted()
    @State private var pendingMax: Int?
    @State private var pendingDays: Int?
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            section("General") {
                if LoginItem.isSupported {
                    toggle("Open automatically when the Mac starts", Binding(
                        get: { openAtLogin },
                        set: { LoginItem.set($0); openAtLogin = LoginItem.isEnabled }))
                        .disabled(!LoginItem.isInstalled)
                    if !LoginItem.isInstalled { note("Move the app to the Applications folder first.") }
                }
                row("Shortcut") {
                    ShortcutRecorder(hotKey: settings.hotKey, setHotKey: setHotKey, suspend: suspendHotKey)
                }
                row("Open history") {
                    Picker("", selection: $settings.place) {
                        Text("Near the pointer").tag(AppSettings.PanelPlace.pointer)
                        Text("Center of the screen").tag(AppSettings.PanelPlace.center)
                    }
                }
            }
            section("History") {
                row("Maximum items") {
                    Picker("", selection: Binding(get: { settings.maxItems }, set: changeMax)) {
                        ForEach(AppSettings.maxItemChoices, id: \.self) { Text("\($0)").tag($0) }
                    }
                }
                row("Delete items after") {
                    Picker("", selection: Binding(get: { settings.keepDays }, set: changeDays)) {
                        Text("Never").tag(0); Text("1 day").tag(1); Text("7 days").tag(7); Text("30 days").tag(30)
                    }
                }
                note("Pinned items are always kept and don't count toward the maximum.")
                toggle("Save images", $settings.saveImages)
                toggle("Save files", $settings.saveFiles)
            }
            section("Pasting") {
                toggle("Paste directly when I pick an item", $settings.directPaste)
                if settings.directPaste && !trusted {
                    HStack {
                        note("Needs Accessibility permission.")
                        Spacer()
                        Button("Allow…", action: onEnablePaste)
                    }
                }
                toggle("Always paste without formatting", $settings.plainText)
            }
            section("Menu bar") {
                toggle("Show the number of items", $settings.showCount)
                toggle("Play a sound when something is copied", $settings.copySound)
            }
            HStack {
                Button("How It Works", action: onShowGuide)
                Button("About & Updates", action: onAbout)
                Spacer()
                Text("\(store.items.count) items saved").font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(20)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        .onReceive(tick) { _ in
            trusted = AXIsProcessTrusted()
            openAtLogin = LoginItem.isEnabled
        }
        .alert("Delete older items?", isPresented: Binding(
            get: { pendingMax != nil || pendingDays != nil },
            set: { if !$0 { pendingMax = nil; pendingDays = nil } })) {
            Button("Delete", role: .destructive) {
                if let n = pendingMax { settings.maxItems = n }
                if let d = pendingDays { settings.keepDays = d }
                store.applyLimits()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Unpinned items over the new limit will be removed from the history.")
        }
    }

    // A smaller limit deletes history straight away, so confirm when it would.
    private func changeMax(_ n: Int) {
        if store.excess(maxItems: n, keepDays: settings.keepDays).isEmpty { settings.maxItems = n } else { pendingMax = n }
    }
    private func changeDays(_ d: Int) {
        if store.excess(maxItems: settings.maxItems, keepDays: d).isEmpty { settings.keepDays = d } else { pendingDays = d }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            VStack(alignment: .leading, spacing: 9, content: content)
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 9).fill(Color.primary.opacity(0.05)))
        }
    }
    private func row<C: View>(_ title: String, @ViewBuilder _ control: () -> C) -> some View {
        HStack { Text(title); Spacer(); control().labelsHidden().fixedSize() }
    }
    private func toggle(_ title: String, _ value: Binding<Bool>) -> some View {
        row(title) { Toggle(title, isOn: value).toggleStyle(.switch).controlSize(.small) }
    }
    private func note(_ text: String) -> some View {
        Text(text).font(.caption).foregroundColor(.secondary)
    }
}

struct ShortcutRecorder: View {
    let hotKey: HotKey
    var setHotKey: (HotKey) -> Bool
    var suspend: (Bool) -> Void
    @State private var monitor: Any?
    @State private var message: String?

    var body: some View {
        HStack(spacing: 8) {
            if let message { Text(message).font(.caption).foregroundColor(.orange) }
            Button(monitor == nil ? hotKey.label : "Press keys… (Esc cancels)") {
                monitor == nil ? start() : stop()
            }
            if hotKey != .standard && monitor == nil {
                Button("Reset") { message = setHotKey(.standard) ? nil : "In use by another app" }
            }
        }
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private func start() {
        message = nil
        suspend(true) // so the current shortcut can be pressed here too
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { stop(); return nil }
            guard let new = HotKey(event: event) else {
                message = "Include ⌘, ⌥ or ⌃"
                return nil
            }
            stop()
            message = setHotKey(new) ? nil : "In use by another app"
            return nil
        }
    }

    private func stop() {
        guard let m = monitor else { return }
        NSEvent.removeMonitor(m)
        monitor = nil
        suspend(false)
    }
}
