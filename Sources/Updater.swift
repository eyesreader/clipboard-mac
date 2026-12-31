import AppKit
import CryptoKit

struct Release: Decodable, Equatable {
    struct Asset: Decodable, Equatable {
        let name: String
        let browser_download_url: URL
        let digest: String? // "sha256:<hex>"
    }
    let tag_name: String
    let html_url: URL
    let assets: [Asset]

    var version: String { tag_name.hasPrefix("v") ? String(tag_name.dropFirst()) : tag_name }

    func isNewer(than current: String) -> Bool {
        version.compare(current, options: .numeric) == .orderedDescending
    }
}

/// Updates the app from GitHub Releases. Goes online only when the user asks.
@MainActor
final class Updater: ObservableObject {
    enum State: Equatable {
        case idle, checking, upToDate, installing
        case available(Release)
        case failed(String)
    }

    struct Failure: LocalizedError {
        let errorDescription: String?
        init(_ message: String) { errorDescription = message }
    }

    nonisolated static let latestURL = URL(string: "https://api.github.com/repos/eyesreader/clipboard-mac/releases/latest")!
    nonisolated static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    @Published private(set) var state = State.idle

    func check() async {
        guard state != .checking, state != .installing else { return }
        state = .checking
        do {
            var request = URLRequest(url: Self.latestURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw Failure("GitHub didn't answer as expected. Try again later.")
            }
            let release = try JSONDecoder().decode(Release.self, from: data)
            state = release.isNewer(than: Self.currentVersion) ? .available(release) : .upToDate
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    /// Replaces this app with the given release, then calls `relaunch`.
    func install(_ release: Release, relaunch: @MainActor () -> Void = Updater.relaunch) async {
        guard state != .installing else { return }
        state = .installing
        do {
            try await Self.replaceApp(with: release)
            relaunch()
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    // MARK: Steps

    nonisolated static var assetName: String {
        // Ask the hardware, so an Intel build under Rosetta moves to the native one.
        var arm: Int32 = 0, size = MemoryLayout<Int32>.size
        sysctlbyname("hw.optional.arm64", &arm, &size, nil, 0)
        return arm == 1 ? "Clipboard-Apple-Silicon.dmg" : "Clipboard-Intel.dmg"
    }

    private nonisolated static func replaceApp(with release: Release) async throws {
        guard LoginItem.isInstalled else { throw Failure("Move Clipboard to the Applications folder first.") }
        guard let asset = release.assets.first(where: { $0.name == assetName }),
              asset.browser_download_url.scheme == "https",
              let digest = asset.digest, digest.hasPrefix("sha256:") else {
            throw Failure("This release has no download for your Mac.")
        }
        let files = FileManager.default, app = Bundle.main.bundleURL
        // On the same disk as the app, so the final swap is a single move.
        let work = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
        defer { try? files.removeItem(at: work) }

        let (download, response) = try await URLSession.shared.download(from: asset.browser_download_url)
        let dmg = work.appendingPathComponent("update.dmg")
        try files.moveItem(at: download, to: dmg)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure("The download failed. Try again later.") }
        guard digest == "sha256:" + sha256(try Data(contentsOf: dmg)) else {
            throw Failure("The download was damaged. Try again.")
        }

        let mount = work.appendingPathComponent("mount"), new = work.appendingPathComponent("Clipboard.app")
        try files.createDirectory(at: mount, withIntermediateDirectories: true)
        try run("/usr/bin/hdiutil", "attach", "-quiet", "-nobrowse", "-readonly", "-mountpoint", mount.path, dmg.path)
        do {
            defer { try? run("/usr/bin/hdiutil", "detach", "-quiet", "-force", mount.path) }
            try files.copyItem(at: mount.appendingPathComponent("Clipboard.app"), to: new)
        }

        try run("/usr/bin/codesign", "--verify", "--strict", new.path)
        let info = NSDictionary(contentsOf: new.appendingPathComponent("Contents/Info.plist"))
        guard info?["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              info?["CFBundleShortVersionString"] as? String == release.version else {
            throw Failure("The download isn't the expected version of Clipboard.")
        }
        _ = try files.replaceItemAt(app, withItemAt: new)
    }

    nonisolated static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private nonisolated static func run(_ tool: String, _ arguments: String...) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw Failure("The update couldn't be opened (\((tool as NSString).lastPathComponent) \(process.terminationStatus)).")
        }
    }

    /// Opens the new version once this one has quit: two can't run together.
    static func relaunch() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; exec /usr/bin/open \"$2\"",
                             "sh", "\(ProcessInfo.processInfo.processIdentifier)", Bundle.main.bundlePath]
        do { try process.run() } catch { NSLog("Clipboard: could not schedule reopening: \(error)") }
        NSApp.terminate(nil)
    }
}
