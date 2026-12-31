import AppKit
import Carbon.HIToolbox
import ServiceManagement

struct HotKey: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32 // Carbon flags
    var key: String

    static let standard = HotKey(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(optionKey | cmdKey), key: "V")

    /// Key caps in the order macOS writes them, e.g. ["⌥", "⌘", "V"].
    var caps: [String] {
        [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
            .filter { modifiers & UInt32($0.0) != 0 }.map(\.1) + [key]
    }
    var label: String { caps.joined() }

    init(keyCode: UInt32, modifiers: UInt32, key: String) {
        self.keyCode = keyCode; self.modifiers = modifiers; self.key = key
    }

    /// Nil unless ⌘, ⌥ or ⌃ is held: anything less would block normal typing.
    init?(event: NSEvent) {
        var mods = 0
        if event.modifierFlags.contains(.command) { mods |= cmdKey }
        if event.modifierFlags.contains(.option) { mods |= optionKey }
        if event.modifierFlags.contains(.control) { mods |= controlKey }
        guard mods != 0 else { return nil }
        if event.modifierFlags.contains(.shift) { mods |= shiftKey }
        guard let key = Self.name(event.keyCode) else { return nil }
        self.init(keyCode: UInt32(event.keyCode), modifiers: UInt32(mods), key: key)
    }

    // Uses the Latin layout, so the label is right while typing in Arabic or Urdu too.
    static func name(_ code: UInt16) -> String? {
        let special: [Int: String] = [
            kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫",
            kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
            kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
            kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        ]
        if let s = special[Int(code)] { return s }
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        var dead: UInt32 = 0, length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes {
            UCKeyTranslate($0.bindMemory(to: UCKeyboardLayout.self).baseAddress!, code, UInt16(kUCKeyActionDisplay),
                           0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, 4, &length, &chars)
        }
        let s = String(utf16CodeUnits: chars, count: length).uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return status == noErr && !s.isEmpty ? s : nil
    }
}

final class AppSettings: ObservableObject {
    enum PanelPlace: String { case pointer, center }

    static let maxItemChoices = [25, 50, 100, 200, 500, 1000]
    private let defaults: UserDefaults

    @Published var maxItems: Int { didSet { defaults.set(maxItems, forKey: "maxItems") } }
    /// 0 means keep forever.
    @Published var keepDays: Int { didSet { defaults.set(keepDays, forKey: "keepDays") } }
    @Published var saveImages: Bool { didSet { defaults.set(saveImages, forKey: "saveImages") } }
    @Published var saveFiles: Bool { didSet { defaults.set(saveFiles, forKey: "saveFiles") } }
    @Published var directPaste: Bool { didSet { defaults.set(directPaste, forKey: "directPaste") } }
    @Published var plainText: Bool { didSet { defaults.set(plainText, forKey: "plainText") } }
    @Published var copySound: Bool { didSet { defaults.set(copySound, forKey: "copySound") } }
    @Published var showCount: Bool { didSet { defaults.set(showCount, forKey: "showCount") } }
    @Published var place: PanelPlace { didSet { defaults.set(place.rawValue, forKey: "place") } }
    @Published var hotKey: HotKey { didSet { defaults.set(try? JSONEncoder().encode(hotKey), forKey: "hotKey") } }
    @Published var onboarded: Bool { didSet { defaults.set(onboarded, forKey: "onboarded") } }

    /// The version that last ran, to notice when the app has been updated.
    @Published var lastVersion: String { didSet { defaults.set(lastVersion, forKey: "lastVersion") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: ["maxItems": 100, "keepDays": 7, "saveImages": true, "saveFiles": true, "directPaste": true])
        maxItems = max(1, defaults.integer(forKey: "maxItems"))
        keepDays = max(0, defaults.integer(forKey: "keepDays"))
        saveImages = defaults.bool(forKey: "saveImages")
        saveFiles = defaults.bool(forKey: "saveFiles")
        directPaste = defaults.bool(forKey: "directPaste")
        plainText = defaults.bool(forKey: "plainText")
        copySound = defaults.bool(forKey: "copySound")
        showCount = defaults.bool(forKey: "showCount")
        place = PanelPlace(rawValue: defaults.string(forKey: "place") ?? "") ?? .pointer
        hotKey = defaults.data(forKey: "hotKey").flatMap { try? JSONDecoder().decode(HotKey.self, from: $0) } ?? .standard
        onboarded = defaults.bool(forKey: "onboarded")
        lastVersion = defaults.string(forKey: "lastVersion") ?? ""
    }
}

enum LoginItem {
    static var isSupported: Bool { if #available(macOS 13, *) { return true } else { return false } }

    /// False when run from the DMG, where a login item would break once it is ejected.
    static var isInstalled: Bool {
        let path = Bundle.main.bundlePath
        return !path.hasPrefix("/Volumes/") && !path.contains("/AppTranslocation/")
    }

    static var isEnabled: Bool {
        if #available(macOS 13, *) { return SMAppService.mainApp.status == .enabled }
        return false
    }

    static func set(_ on: Bool) {
        guard #available(macOS 13, *), on != isEnabled else { return }
        do {
            if on {
                try SMAppService.mainApp.register()
                if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }
}
