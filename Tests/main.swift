// Uses a private pasteboard and a temporary folder, never the real clipboard.
import AppKit
import SwiftUI

_ = NSApplication.shared
var failures = 0
func check(_ value: @autoclosure () throws -> Bool, _ name: String) { let ok = (try? value()) ?? false; print(ok ? "ok   " : "FAIL ", name); if !ok { failures += 1 } }

let pb = NSPasteboard.withUniqueName()
let dir = FileManager.default.temporaryDirectory.appendingPathComponent("cc-test-\(UUID())")
let suite = "cc-test-\(UUID())"
let settings = AppSettings(defaults: UserDefaults(suiteName: suite)!)
let store = ClipStore(settings: settings, pasteboard: pb, folder: dir)
func put(_ s: String, extra: String? = nil) {
    pb.clearContents(); pb.setString(s, forType: .string)
    if let extra { pb.setString("", forType: .init(extra)) }
    store.poll()
}

put("Hello from Copy Clipboard"); put("کاپی کلپ بورڈ — مرحبا"); put("https://example.com/a/long/link")
check(store.items.map(\.text) == ["https://example.com/a/long/link", "کاپی کلپ بورڈ — مرحبا", "Hello from Copy Clipboard"], "newest first, unicode intact")
put("Hello from Copy Clipboard")
check(store.items.count == 3 && store.items[0].text == "Hello from Copy Clipboard", "duplicate moves to top")
put("secret", extra: "org.nspasteboard.ConcealedType")
check(!store.items.contains { $0.text == "secret" }, "password manager item ignored")
store.paused = true; put("while paused"); store.paused = false; store.poll()
check(!store.items.contains { $0.text == "while paused" }, "paused items ignored")

let img = NSImage(size: NSSize(width: 300, height: 120), flipped: false) { r in
    NSGradient(starting: .systemOrange, ending: .systemPink)!.draw(in: r, angle: 0); return true }
pb.clearContents(); pb.setData(img.tiffRepresentation!, forType: .tiff); store.poll()
check(store.items[0].kind == .image && store.thumbnail(store.items[0]) != nil, "image captured")
let imageItem = store.items[0]

pb.clearContents(); pb.writeObjects([NSURL(fileURLWithPath: "/System/Applications/Calculator.app"), NSURL(fileURLWithPath: "/etc/hosts")]); store.poll()
check(store.items[0].kind == .files && store.items[0].paths?.count == 2, "files captured")

check(store.copy(imageItem) && pb.data(forType: .png) != nil && store.items[0].id == imageItem.id, "image copied back")
let n = store.items.count; store.poll()
check(store.items.count == n, "own copy not recorded again")

pb.clearContents(); pb.setString("rich", forType: .string); pb.setData(Data("{\\rtf1 rich}".utf8), forType: .rtf); store.poll()
let rich = store.items[0]
store.copy(rich); check(pb.data(forType: .rtf) != nil, "formatting kept")
store.copy(rich, plainText: true); check(pb.data(forType: .rtf) == nil && pb.string(forType: .string) == "rich", "plain text paste")
store.delete(rich)

store.togglePin(store.items.first { $0.text == "Hello from Copy Clipboard" }!)
check(store.filtered("")[0].pinned && store.filtered("مرحبا").count == 1, "pin on top, search works")
store.flush()
let reloaded = ClipStore(settings: settings, pasteboard: pb, folder: dir)
check(reloaded.items == store.items, "history survives restart")
let mode = try FileManager.default.attributesOfItem(atPath: dir.appendingPathComponent("history.json").path)[.posixPermissions] as? Int
check(mode == 0o600, "history readable only by user")

if CommandLine.arguments.count > 1 {
    let out = URL(fileURLWithPath: CommandLine.arguments[1])
    try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    var shots: [(String, AnyView)] = [
        ("panel", AnyView(HistoryView(store: store, state: PanelState(), onPick: { _ in }, onEnablePaste: {}, onSettings: {}))),
        ("about", AnyView(AboutView(updater: MainActor.assumeIsolated { Updater() }))),
        ("settings", AnyView(SettingsView(settings: settings, store: store, setHotKey: { _ in true }, suspendHotKey: { _ in }, onEnablePaste: {}, onShowGuide: {}, onAbout: {}))),
    ]
    for p in 0..<3 { shots.append(("guide\(p)", AnyView(OnboardingView(hotKey: .standard, page: p, onShowIcon: {}, onEnablePaste: {}, onFinish: { _ in })))) }
    for p in 0..<5 { shots.append(("demo\(p)", AnyView(DemoScene(hotKey: .standard, phase: p).padding(8)))) }
    for (name, content) in shots {
        let view = NSHostingView(rootView: AnyView(content.background(Color(NSColor.windowBackgroundColor))))
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
        w.contentView = view
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name + ".png"))
    }
}

check(settings.keepDays == 7, "items are deleted after 7 days by default")
func release(_ tag: String) throws -> Release {
    try JSONDecoder().decode(Release.self, from: Data("""
    {"tag_name":"\(tag)","html_url":"https://example.com","assets":[{"name":"a.dmg","browser_download_url":"https://example.com/a.dmg","digest":null}]}
    """.utf8))
}
check(try release("v1.10").isNewer(than: "1.9") && !release("v1.4").isNewer(than: "1.4") && !release("v1.3").isNewer(than: "1.4"), "versions compared as numbers")
check(HotKey.standard.label == "⌥⌘V" && HotKey.name(9) == "V", "shortcut label")
settings.hotKey = HotKey(keyCode: 8, modifiers: HotKey.standard.modifiers, key: "C"); settings.maxItems = 50
let again = AppSettings(defaults: UserDefaults(suiteName: suite)!)
check(again.hotKey.label == "⌥⌘C" && again.maxItems == 50, "settings are remembered")

for i in 0..<(settings.maxItems + 20) { put("item \(i)") }
check(store.items.filter { !$0.pinned }.count == settings.maxItems && store.items.contains(where: \.pinned), "limit enforced, pinned kept")
check(!FileManager.default.fileExists(atPath: dir.appendingPathComponent(imageItem.imageFile!).path), "old image file removed")
settings.maxItems = 25
check(store.excess(maxItems: 25, keepDays: 0).count == 25, "lower limit reports what it would delete")
store.applyLimits()
check(store.items.filter { !$0.pinned }.count == 25 && store.items[0].text == "item 69", "lower limit keeps the newest")
settings.saveImages = false
pb.clearContents(); pb.setData(img.tiffRepresentation!, forType: .tiff); store.poll()
check(store.items[0].kind != .image, "images skipped when turned off")
// Age one stored item by editing the saved history, then reload it.
store.flush()
let file = dir.appendingPathComponent("history.json")
var saved = try JSONDecoder().decode([ClipItem].self, from: Data(contentsOf: file))
let old = saved.firstIndex { !$0.pinned }!, oldID = saved[old].id
saved[old].date = Date().addingTimeInterval(-8 * 86_400)
try JSONEncoder().encode(saved).write(to: file)
let aged = ClipStore(settings: settings, pasteboard: pb, folder: dir)
settings.keepDays = 30; aged.applyLimits(); check(aged.items.contains { $0.id == oldID }, "8 days old kept at 30 days")
settings.keepDays = 7; aged.applyLimits(); check(!aged.items.contains { $0.id == oldID }, "8 days old deleted at 7 days")
aged.flush()
store.start()
pb.clearContents(); pb.setString("live", forType: .string)
RunLoop.main.run(until: Date().addingTimeInterval(1.2))
check(store.items[0].text == "live", "new copy appears automatically")
store.clearUnpinned(); check(store.items.count == 1, "clear all keeps pinned")
store.flush(); UserDefaults.standard.removePersistentDomain(forName: suite); pb.releaseGlobally(); try? FileManager.default.removeItem(at: dir)
print(failures == 0 ? "All passed" : "\(failures) failed"); exit(failures == 0 ? 0 : 1)
