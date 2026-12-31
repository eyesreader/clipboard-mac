import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI

/// Coloured dot over the menu bar icon; clicks pass through to the button.
final class DotView: NSView {
    var color = NSColor.systemGreen { didSet { needsDisplay = true } }
    override func draw(_ dirtyRect: NSRect) { color.setFill(); NSBezierPath(ovalIn: bounds).fill() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Takes keyboard input without activating our app, so the app the user
/// was typing in stays in front and receives the paste.
final class HistoryPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private let settings = AppSettings()
    private lazy var store = ClipStore(settings: settings)
    private let dot = DotView(frame: NSRect(x: 0, y: 0, width: 6, height: 6))
    private var flashing = false
    private var settingsWindow: NSWindow?
    private var guideWindow: NSWindow?
    private var aboutWindow: NSWindow?
    private let updater = Updater()
    private var observers: Set<AnyCancellable> = []
    private let state = PanelState()
    private var statusItem: NSStatusItem!
    private var panel: HistoryPanel!
    private var hotKey: EventHotKeyRef?
    private var hotKeyFailed = false
    private var lastHidden = Date.distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        // A second copy would record everything twice and fight over the shortcut.
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1 {
            NSApp.terminate(nil)
            return
        }
        buildStatusItem()
        buildPanel()
        installHotKeyHandler()
        hotKeyFailed = !registerHotKey(settings.hotKey)
        store.start()
        store.onCapture = { [weak self] in self?.captured() }
        // These fire before the new value is stored, so update on the next pass.
        settings.objectWillChange.merge(with: store.objectWillChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.updateStatusItem() }
            .store(in: &observers)

        let updated = settings.lastVersion != Updater.currentVersion
        settings.lastVersion = Updater.currentVersion
        if !settings.onboarded {
            showGuide()
        } else if updated && settings.directPaste && !AXIsProcessTrusted() {
            askToAllowPasteAgain()
        }
    }

    func applicationWillTerminate(_ notification: Notification) { store.flush() }

    // Opening the app again from Finder or Spotlight shows the history.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showPanel()
        return false
    }

    // MARK: Menu bar

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let button = statusItem.button!
        button.imagePosition = .imageLeading
        button.addSubview(dot)
        button.target = self
        button.action = #selector(statusClicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        updateStatusItem()
    }

    private func updateStatusItem() {
        guard let button = statusItem.button else { return }
        let status = store.paused ? "Paused" : "Active"
        let symbol = flashing ? "checkmark.circle.fill" : store.paused ? "doc.on.clipboard" : "doc.on.clipboard.fill"
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Clipboard, \(status)")
        button.title = settings.showCount ? " \(store.items.count)" : ""
        button.toolTip = "Clipboard: \(status) (\(settings.hotKey.label))"
        dot.color = store.paused ? .systemOrange : .systemGreen
        button.layoutSubtreeIfNeeded()
        if let icon = (button.cell as? NSButtonCell)?.imageRect(forBounds: button.bounds) {
            dot.setFrameOrigin(NSPoint(x: icon.maxX - 4, y: button.isFlipped ? icon.maxY - 5 : icon.minY - 1))
        }
    }

    private func captured() {
        if settings.copySound { NSSound(named: "Pop")?.play() }
        flash()
    }

    private func flash(times: Int = 1) {
        flashing = true
        updateStatusItem()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.flashing = false
            self?.updateStatusItem()
            guard times > 1 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self?.flash(times: times - 1) }
        }
    }

    @objc private func statusClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            hidePanel()
            let menu = buildMenu()
            menu.delegate = self
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
        } else if Date().timeIntervalSince(lastHidden) > 0.3 {
            // The click itself already closed an open panel; don't reopen it.
            togglePanel()
        }
    }

    // Detach the menu again so the next left click opens the panel.
    func menuDidClose(_ menu: NSMenu) { statusItem.menu = nil }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        func add(_ title: String, _ action: Selector?, on: Bool = false) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.state = on ? .on : .off
        }
        add(store.paused ? "Paused: nothing is being saved" : "Active: \(store.items.count) items saved", nil)
        if hotKeyFailed { add("\(settings.hotKey.label) is in use by another app", nil) }
        menu.addItem(.separator())
        add("Show History  (\(settings.hotKey.label))", #selector(showPanel))
        menu.addItem(.separator())
        add("Pause Recording", #selector(togglePause), on: store.paused)
        add("Clear All (Keep Pinned)", #selector(clearAll))
        menu.addItem(.separator())
        add("Settings…", #selector(showSettings))
        add("How It Works", #selector(showGuide))
        menu.addItem(.separator())
        add("About Clipboard", #selector(showAbout))
        add("Check for Updates…", #selector(checkForUpdates))
        menu.addItem(.separator())
        add("Quit Clipboard", #selector(quit))
        return menu
    }

    @objc private func togglePause() { store.paused.toggle() }
    @objc private func clearAll() { store.clearUnpinned() }
    @objc private func quit() { NSApp.terminate(nil) }

    // MARK: Panel

    private func buildPanel() {
        panel = HistoryPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 460),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: HistoryView(
            store: store, state: state,
            onPick: { [weak self] in self?.pick($0) },
            onEnablePaste: { [weak self] in self?.enablePaste() },
            onSettings: { [weak self] in self?.showSettings() }))

        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel else { return event }
            return self.handleKey(event) ? nil : event
        }
    }

    private func togglePanel() { panel.isVisible ? hidePanel() : showPanel() }

    @objc private func showPanel() {
        store.poll()
        state.query = ""
        state.selection = 0
        state.canAutoPaste = AXIsProcessTrusted() || !settings.directPaste

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        if let area = screen?.visibleFrame {
            let size = panel.frame.size
            let top = settings.place == .center
                ? NSPoint(x: area.midX, y: area.midY + size.height / 2)
                : NSPoint(x: mouse.x, y: mouse.y - 8)
            panel.setFrameOrigin(NSPoint(
                x: min(max(top.x - size.width / 2, area.minX + 8), area.maxX - size.width - 8),
                y: min(max(top.y - size.height, area.minY + 8), area.maxY - size.height - 8)))
        }
        panel.makeKeyAndOrderFront(nil)
        state.openCount += 1
    }

    private func hidePanel() {
        guard panel.isVisible else { return }
        lastHidden = Date()
        panel.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        if notification.object as? NSWindow === panel { hidePanel() }
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        // Let an input method (Arabic, Urdu, Chinese…) finish composing first.
        if (panel.firstResponder as? NSTextView)?.hasMarkedText() == true { return false }
        let items = store.filtered(state.query)
        switch Int(event.keyCode) {
        case kVK_Escape:
            hidePanel()
        case kVK_DownArrow:
            state.selection = min(state.selection + 1, max(items.count - 1, 0))
        case kVK_UpArrow:
            state.selection = max(state.selection - 1, 0)
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if items.indices.contains(state.selection) {
                pick(items[state.selection], plainText: event.modifierFlags.contains(.shift))
            }
        default:
            return handleEditShortcut(event)
        }
        return true
    }

    // There is no Edit menu in a menu bar app, so the search field needs these by hand.
    private func handleEditShortcut(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command else { return false }
        let actions: [Int: Selector] = [
            kVK_ANSI_V: #selector(NSText.paste(_:)), kVK_ANSI_C: #selector(NSText.copy(_:)),
            kVK_ANSI_X: #selector(NSText.cut(_:)), kVK_ANSI_A: #selector(NSText.selectAll(_:)),
        ]
        guard let action = actions[Int(event.keyCode)] else { return false }
        return NSApp.sendAction(action, to: nil, from: nil)
    }

    // MARK: Pasting

    private func pick(_ item: ClipItem, plainText: Bool = false) {
        guard store.copy(item, plainText: plainText || settings.plainText) else { NSSound.beep(); return }
        hidePanel()
        // Without permission the item is still on the clipboard, ready for ⌘V.
        guard settings.directPaste, AXIsProcessTrusted() else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            let source = CGEventSource(stateID: .combinedSessionState)
            for down in [true, false] {
                let e = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: down)
                e?.flags = .maskCommand
                e?.post(tap: .cghidEventTap)
            }
        }
    }

    // macOS ties the permission to one exact build, so an update loses it.
    private func askToAllowPasteAgain() {
        let alert = NSAlert()
        alert.messageText = "Clipboard was updated to \(Updater.currentVersion)"
        alert.informativeText = "macOS needs you to allow direct paste again. Choose Allow, then switch Clipboard on in the list."
        alert.addButton(withTitle: "Allow…")
        alert.addButton(withTitle: "Later")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { enablePaste() }
    }

    @objc private func enablePaste() {
        hidePanel()
        guard !AXIsProcessTrusted() else { return }
        // An entry left by an older build looks switched on in System Settings but
        // doesn't apply to this one, and blocks a new request. Remove it first.
        if let id = Bundle.main.bundleIdentifier {
            let reset = Process()
            reset.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
            reset.arguments = ["reset", "Accessibility", id]
            do { try reset.run(); reset.waitUntilExit() } catch { NSLog("Clipboard: could not reset permission: \(error)") }
        }
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    // MARK: Global shortcut

    private func installHotKeyHandler() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            Unmanaged<AppDelegate>.fromOpaque(context!).takeUnretainedValue().togglePanel()
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    private func unregisterHotKey() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
    }

    private func registerHotKey(_ key: HotKey) -> Bool {
        unregisterHotKey()
        let id = EventHotKeyID(signature: OSType(0x43434C50), id: 1) // "CCLP"
        return RegisterEventHotKey(key.keyCode, key.modifiers, id, GetApplicationEventTarget(), 0, &hotKey) == noErr
    }

    /// Switches shortcuts; keeps the old one if the new one is taken.
    private func changeHotKey(_ key: HotKey) -> Bool {
        if registerHotKey(key) {
            settings.hotKey = key
            hotKeyFailed = false
            return true
        }
        hotKeyFailed = !registerHotKey(settings.hotKey)
        return false
    }

    // MARK: Windows

    private func present<V: View>(_ view: V, title: String) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = title
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        // SwiftUI sizes the window late, so size it now or centering is off.
        if let size = window.contentView?.fittingSize { window.setContentSize(size) }
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        return window
    }

    @objc private func showSettings() {
        hidePanel()
        settingsWindow?.close()
        settingsWindow = present(SettingsView(
            settings: settings, store: store,
            setHotKey: { [weak self] in self?.changeHotKey($0) ?? false },
            suspendHotKey: { [weak self] suspend in
                guard let self else { return }
                if suspend { self.unregisterHotKey() } else { self.hotKeyFailed = !self.registerHotKey(self.settings.hotKey) }
            },
            onEnablePaste: { [weak self] in self?.enablePaste() },
            onShowGuide: { [weak self] in self?.showGuide() },
            onAbout: { [weak self] in self?.showAbout() }), title: "Clipboard Settings")
    }

    @objc private func showAbout() {
        hidePanel()
        aboutWindow?.close()
        aboutWindow = present(AboutView(updater: updater), title: "About Clipboard")
    }

    @objc private func checkForUpdates() {
        showAbout()
        Task { await updater.check() }
    }

    @objc private func showGuide() {
        guideWindow?.close()
        guideWindow = present(OnboardingView(
            hotKey: settings.hotKey,
            // Suggest it the first time only; later show the real setting.
            openAtLogin: settings.onboarded ? LoginItem.isEnabled : true,
            onShowIcon: { [weak self] in self?.flash(times: 6) },
            onEnablePaste: { [weak self] in self?.enablePaste() },
            onFinish: { [weak self] openAtLogin in
                self?.guideWindow?.close()
                // Turning it off here must also undo an earlier "on".
                LoginItem.set(openAtLogin)
            }), title: "Clipboard")
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === guideWindow { settings.onboarded = true; guideWindow = nil }
        if window === settingsWindow { settingsWindow = nil }
        if window === aboutWindow { aboutWindow = nil }
        // Drop the content so its timers and animation stop.
        DispatchQueue.main.async { window.contentViewController = nil }
    }
}
