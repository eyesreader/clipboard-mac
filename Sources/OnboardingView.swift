import SwiftUI

struct OnboardingView: View {
    let hotKey: HotKey
    @State var page = 0
    @State var openAtLogin = true
    var onShowIcon: () -> Void
    var onEnablePaste: () -> Void
    var onFinish: (_ openAtLogin: Bool) -> Void

    @State private var trusted = AXIsProcessTrusted()
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch page {
                case 0: demo
                case 1: menuBar
                default: setup
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack {
                Button("Back") { page -= 1 }.opacity(page == 0 ? 0 : 1).disabled(page == 0)
                Spacer()
                HStack(spacing: 7) {
                    ForEach(0..<3) { i in
                        Circle().fill(i == page ? Color.accentColor : Color.primary.opacity(0.2)).frame(width: 7, height: 7)
                    }
                }
                Spacer()
                Button(page == 2 ? "Start" : "Next") {
                    if page == 2 { onFinish(openAtLogin && LoginItem.isSupported && LoginItem.isInstalled) } else { page += 1 }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 560, height: 500)
        .onReceive(tick) { _ in trusted = AXIsProcessTrusted() }
    }

    private func title(_ heading: String, _ sub: String) -> some View {
        VStack(spacing: 6) {
            Text(heading).font(.title.bold())
            Text(sub).foregroundColor(.secondary).multilineTextAlignment(.center)
        }
    }

    private var demo: some View {
        VStack(spacing: 16) {
            title("Welcome to Clipboard", "Everything you copy is saved, so you can paste it again later.")
            AnimatedDemo(hotKey: hotKey)
            Spacer(minLength: 0)
        }
    }

    private var menuBar: some View {
        VStack(spacing: 22) {
            title("It lives in the menu bar", "Look at the top right of your screen: the icon is blinking now.")
            VStack(alignment: .leading, spacing: 16) {
                state("doc.on.clipboard.fill", .green, "Active", "Green dot: everything you copy is being saved.")
                state("checkmark.circle.fill", .green, "Just copied", "A tick flashes each time something is saved.")
                state("doc.on.clipboard", .orange, "Paused", "Orange dot: nothing is saved until you resume.")
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.05)))
            Text("Click the icon for your history. Right-click it for Settings, Pause and Quit.")
                .foregroundColor(.secondary)
            Spacer(minLength: 0)
        }
        .onAppear(perform: onShowIcon)
    }

    private func state(_ symbol: String, _ dot: Color, _ name: String, _ detail: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 22)).frame(width: 34, height: 30)
                .overlay(Circle().fill(dot).frame(width: 8, height: 8), alignment: .bottomTrailing)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).fontWeight(.semibold)
                Text(detail).font(.callout).foregroundColor(.secondary)
            }
        }
    }

    private var setup: some View {
        VStack(spacing: 20) {
            title("Two quick choices", "You can change these any time in Settings.")
            card("power", "Open automatically when the Mac starts?",
                 !LoginItem.isSupported ? "On this macOS, add the app in System Preferences → Users & Groups → Login Items."
                 : LoginItem.isInstalled ? "Recommended, so your history is always ready."
                 : "Move the app to the Applications folder first, then open it from there.") {
                if LoginItem.isSupported && LoginItem.isInstalled {
                    Toggle("Open at login", isOn: $openAtLogin).toggleStyle(.switch).labelsHidden()
                }
            }
            card("hand.tap", "Paste with one click",
                 "Needs Accessibility permission. Without it, picking an item copies it and you press ⌘V yourself.") {
                if trusted {
                    Label("Allowed", systemImage: "checkmark.circle.fill").foregroundColor(.green)
                } else {
                    Button("Allow…", action: onEnablePaste)
                }
            }
            HStack(spacing: 6) {
                Text("Open your history any time with")
                KeyCaps(caps: hotKey.caps, pressed: false)
            }
            Spacer(minLength: 0)
        }
    }

    private func card<C: View>(_ symbol: String, _ name: String, _ detail: String,
                               @ViewBuilder _ control: () -> C) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 22)).foregroundColor(.accentColor).frame(width: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text(name).fontWeight(.semibold)
                Text(detail).font(.callout).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            control()
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.05)))
    }
}

struct KeyCaps: View {
    let caps: [String]
    let pressed: Bool
    var body: some View {
        HStack(spacing: 5) {
            ForEach(caps, id: \.self) { cap in
                Text(cap).font(.system(size: 14, weight: .semibold))
                    .padding(.horizontal, 6).frame(minWidth: 30, minHeight: 28)
                    .foregroundColor(pressed ? .white : .primary)
                    .background(RoundedRectangle(cornerRadius: 6)
                        .fill(pressed ? Color.accentColor : Color.primary.opacity(0.1)))
                    .scaleEffect(pressed ? 0.9 : 1)
            }
        }
    }
}

struct AnimatedDemo: View {
    let hotKey: HotKey
    @State private var phase = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let tick = Timer.publish(every: 1.3, on: .main, in: .common).autoconnect()

    var body: some View {
        DemoScene(hotKey: hotKey, phase: phase).onReceive(tick) { _ in
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.5)) { phase = (phase + 1) % DemoScene.phases }
        }
    }
}

/// A miniature desktop. Phases: 0 select, 1 copy, 2 open history, 3 choose, 4–5 pasted.
struct DemoScene: View {
    static let phases = 6
    let hotKey: HotKey
    let phase: Int
    private let sample = "Meeting at 5 PM"

    var body: some View {
        VStack(spacing: 14) {
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Color(red: 0.25, green: 0.55, blue: 0.95), Color(red: 0.35, green: 0.25, blue: 0.7)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                HStack(spacing: 9) {
                    Spacer()
                    Image(systemName: phase == 1 ? "checkmark.circle.fill" : "doc.on.clipboard.fill")
                        .font(.system(size: 12))
                        .overlay(Circle().fill(Color.green).frame(width: 5, height: 5).offset(x: 3, y: 2), alignment: .bottomTrailing)
                    Image(systemName: "wifi").font(.system(size: 11))
                    Text("9:41").font(.system(size: 11, weight: .medium))
                }
                .foregroundColor(.white).padding(.horizontal, 12)
                .frame(width: 500, height: 22).background(Color.black.opacity(0.3))

                window("Notes") {
                    Text(sample).padding(.horizontal, 3)
                        .background(Color.accentColor.opacity(phase <= 1 ? 0.35 : 0))
                }
                .offset(x: 22, y: 46)

                window("Message") {
                    Text(phase >= 4 ? sample : "Type here…").opacity(phase >= 4 ? 1 : 0.4)
                }
                .offset(x: 298, y: 46)

                // The copied text flying up to the menu bar icon.
                Text(sample).font(.system(size: 11)).foregroundColor(.white)
                    .padding(5).background(RoundedRectangle(cornerRadius: 5).fill(Color.accentColor))
                    .scaleEffect(phase == 0 ? 1 : 0.3)
                    .offset(x: phase == 0 ? 34 : 368, y: phase == 0 ? 76 : -2)
                    .opacity(phase == 1 ? 0.9 : 0)

                history.offset(x: 170, y: 78)
                    .scaleEffect(phase == 2 || phase == 3 ? 1 : 0.85)
                    .opacity(phase == 2 || phase == 3 ? 1 : 0)

                Image(systemName: "cursorarrow").font(.system(size: 20)).foregroundColor(.black)
                    .shadow(color: .white, radius: 1).shadow(color: .white, radius: 1)
                    .offset(x: phase < 2 ? 130 : phase == 2 ? 345 : 285, y: phase < 2 ? 92 : phase == 2 ? 190 : 116)
            }
            .frame(width: 500, height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            HStack(spacing: 10) {
                Text(caption).font(.headline)
                if phase < 2 { KeyCaps(caps: ["⌘", "C"], pressed: phase == 1) }
                if phase == 2 { KeyCaps(caps: hotKey.caps, pressed: true) }
            }
            .frame(height: 32)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Copy with Command C, open the history with \(hotKey.label), then click an item to paste it.")
    }

    private var caption: String {
        switch phase {
        case 0, 1: return "1. Copy as usual"
        case 2: return "2. Open your history"
        case 3: return "3. Click what you want"
        default: return "Done, it's pasted!"
        }
    }

    private func window<C: View>(_ name: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0).frame(width: 7, height: 7) }
                Text(name).font(.system(size: 10)).foregroundColor(.secondary).padding(.leading, 4)
            }
            content().font(.system(size: 13))
            Spacer(minLength: 0)
        }
        .padding(9).frame(width: 180, height: 150, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 9).fill(Color(NSColor.windowBackgroundColor)))
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Clipboard").font(.system(size: 10, weight: .bold))
            ForEach([sample, "https://example.com", "Invoice 1024"], id: \.self) { text in
                Text(text).font(.system(size: 11)).padding(5).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 5).fill(
                        text == sample && phase == 3 ? Color.accentColor.opacity(0.5) : Color.primary.opacity(0.08)))
            }
        }
        .padding(8).frame(width: 160)
        .background(RoundedRectangle(cornerRadius: 9).fill(Color(NSColor.windowBackgroundColor)))
        .shadow(radius: 8)
    }
}
