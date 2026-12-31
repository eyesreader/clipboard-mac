import SwiftUI

struct AboutView: View {
    @ObservedObject var updater: Updater

    static let developerURL = URL(string: "https://github.com/eyesreader")!
    static let projectURL = URL(string: "https://github.com/eyesreader/clipboard-mac")!

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 88, height: 88)
            VStack(spacing: 3) {
                Text("Clipboard").font(.title.bold())
                Text("Version \(Updater.currentVersion)").foregroundColor(.secondary)
            }
            Text("Keeps everything you copy, so you can find it and paste it again. Your history stays on this Mac.")
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)

            update.frame(maxWidth: .infinity, minHeight: 56)
                .padding(.horizontal, 12)
                .background(RoundedRectangle(cornerRadius: 9).fill(Color.primary.opacity(0.05)))

            VStack(spacing: 8) {
                HStack {
                    Text("Developer").foregroundColor(.secondary)
                    Spacer()
                    Text("Faisal Sharif")
                    Link("@eyesreader", destination: Self.developerURL)
                }
                HStack {
                    Text("Source code").foregroundColor(.secondary)
                    Spacer()
                    Link("GitHub", destination: Self.projectURL)
                }
                HStack {
                    Text("Problems and ideas").foregroundColor(.secondary)
                    Spacer()
                    Link("Tell us", destination: Self.projectURL.appendingPathComponent("issues"))
                }
            }
            Text("© 2026 Faisal Sharif. Free and open source, MIT License.")
                .font(.caption).foregroundColor(.secondary)
        }
        .padding(24)
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var update: some View {
        switch updater.state {
        case .idle:
            checkButton("Check for Updates")
        case .checking:
            busy("Checking…")
        case .installing:
            busy("Updating. Clipboard will reopen by itself.")
        case .upToDate:
            HStack {
                Label("You have the latest version", systemImage: "checkmark.circle.fill").foregroundColor(.green)
                Spacer()
                checkButton("Check Again")
            }
        case .available(let release):
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Version \(release.version) is available").fontWeight(.semibold)
                    Link("What's new", destination: release.html_url).font(.caption)
                }
                Spacer()
                Button("Update Now") { Task { await updater.install(release) } }.keyboardShortcut(.defaultAction)
            }
        case .failed(let message):
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(message).font(.callout).fixedSize(horizontal: false, vertical: true)
                    Link("Download it yourself", destination: Self.projectURL.appendingPathComponent("releases/latest")).font(.caption)
                }
                Spacer()
                checkButton("Try Again")
            }
            .padding(.vertical, 8)
        }
    }

    private func checkButton(_ title: String) -> some View {
        Button(title) { Task { await updater.check() } }
    }
    private func busy(_ text: String) -> some View {
        HStack(spacing: 8) { ProgressView().controlSize(.small); Text(text) }
    }
}
