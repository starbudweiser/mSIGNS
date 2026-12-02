// mSIGNS — Mise à jour automatique depuis les releases GitHub avec vérification Developer ID.
import AppKit
import Foundation
import SwiftUI

@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()

    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(version: String)
        case downloading
        case failed(String)
    }

    static let repo = "starbudweiser/mSIGNS"
    static let teamID = "35KLMK53PN"
    private let interval: TimeInterval = 24 * 3600

    @Published private(set) var state: State = .idle
    @Published var autoUpdate: Bool {
        didSet { UserDefaults.standard.set(autoUpdate, forKey: "autoUpdate") }
    }

    private var assetURL: URL?
    private var checking = false

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    private init() {
        self.autoUpdate = UserDefaults.standard.object(forKey: "autoUpdate") as? Bool ?? true
    }

    func tick(busy: Bool) {
        guard !AppPaths.isDev else { return }
        let last = UserDefaults.standard.object(forKey: "updateLastCheck") as? Date ?? .distantPast
        if (state == .idle || state == .upToDate), Date().timeIntervalSince(last) > interval, autoUpdate {
            Task { await check() }
        }
        if autoUpdate, !busy, case .available = state {
            Task { await install() }
        }
    }

    func check() async {
        guard !checking, state != .downloading else { return }
        checking = true
        state = .checking
        defer { checking = false }
        do {
            var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!)
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.timeoutInterval = 15
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else {
                throw UpdateError.noRelease
            }
            UserDefaults.standard.set(Date(), forKey: "updateLastCheck")
            let assets = json["assets"] as? [[String: Any]] ?? []
            let zip = assets.first { ($0["name"] as? String)?.hasSuffix(".zip") == true }
            guard Self.isNewer(tag, than: currentVersion) else {
                state = .upToDate
                return
            }
            guard let s = zip?["browser_download_url"] as? String,
                  let url = URL(string: s),
                  url.scheme == "https",
                  let host = url.host?.lowercased(),
                  host == "github.com" || host.hasSuffix(".githubusercontent.com") else {
                throw UpdateError.noRelease
            }
            assetURL = url
            state = .available(version: tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV")))
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func install() async {
        guard case .available = state, let url = assetURL else { return }
        state = .downloading
        do {
            let work = FileManager.default.temporaryDirectory.appendingPathComponent("mSIGNS-update-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            let (tmp, resp) = try await URLSession.shared.download(from: url)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.download }
            let zip = work.appendingPathComponent("update.zip")
            try FileManager.default.moveItem(at: tmp, to: zip)
            let out = work.appendingPathComponent("out")
            try await Self.run("/usr/bin/ditto", ["-x", "-k", zip.path, out.path])
            let app = out.appendingPathComponent("mSIGNS.app")
            try await Self.verify(app, currentVersion: currentVersion)
            try Self.swapAndRelaunch(new: app, work: work)
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    enum UpdateError: LocalizedError {
        case noRelease, download, badSignature, badVersion
        var errorDescription: String? {
            switch self {
            case .noRelease: return L.t("upd.err.none")
            case .download: return L.t("upd.err.download")
            case .badSignature: return L.t("upd.err.signature")
            case .badVersion: return L.t("upd.err.version")
            }
        }
    }

    static func isNewer(_ candidate: String, than current: String) -> Bool {
        let a = candidate.trimmingCharacters(in: CharacterSet(charactersIn: "vV")).split(separator: ".").compactMap { Int($0) }
        let b = current.trimmingCharacters(in: CharacterSet(charactersIn: "vV")).split(separator: ".").compactMap { Int($0) }
        let n = max(a.count, b.count)
        for i in 0..<n {
            let va = i < a.count ? a[i] : 0
            let vb = i < b.count ? b[i] : 0
            if va != vb { return va > vb }
        }
        return false
    }

    private static func verify(_ app: URL, currentVersion: String) async throws {
        try await run("/usr/bin/codesign", ["--verify", "--deep", "--strict", app.path])
        let info = try await run("/usr/bin/codesign", ["-dv", "--verbose=2", app.path])
        guard info.contains("TeamIdentifier=\(teamID)") else { throw UpdateError.badSignature }
        guard let plist = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
              plist["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              let v = plist["CFBundleShortVersionString"] as? String,
              isNewer(v, than: currentVersion) else { throw UpdateError.badVersion }
    }

    private static func swapAndRelaunch(new: URL, work: URL) throws {
        let target = Bundle.main.bundlePath
        let pid = String(ProcessInfo.processInfo.processIdentifier)
        let script = work.appendingPathComponent("swap.sh")
        // Paramètres transmis en arguments positionnels ($1..$4) pour éliminer tout risque d'injection shell
        let body = """
        #!/bin/sh
        PID="$1"
        TARGET="$2"
        NEW_APP="$3"
        WORK_DIR="$4"
        while kill -0 "$PID" 2>/dev/null; do sleep 0.3; done
        rm -rf "$TARGET" && /usr/bin/ditto "$NEW_APP" "$TARGET" && /usr/bin/open -g "$TARGET"
        rm -rf "$WORK_DIR"
        """
        try body.write(to: script, atomically: true, encoding: .utf8)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = [script.path, pid, target, new.path, work.path]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        NSApp.terminate(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { exit(0) }
    }

    @discardableResult
    private static func run(_ exe: String, _ args: [String]) async throws -> String {
        try await withCheckedThrowingContinuation { cont in
            DispatchQueue.global(qos: .utility).async {
                let p = Process()
                let pipe = Pipe()
                p.executableURL = URL(fileURLWithPath: exe)
                p.arguments = args
                p.standardOutput = pipe
                p.standardError = pipe
                do { try p.run() } catch { cont.resume(throwing: error); return }
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                let text = String(decoding: data, as: UTF8.self)
                if p.terminationStatus == 0 { cont.resume(returning: text) }
                else { cont.resume(throwing: exe.hasSuffix("codesign") ? UpdateError.badSignature : UpdateError.download) }
            }
        }
    }
}
