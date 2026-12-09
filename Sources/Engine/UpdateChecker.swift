import Foundation
import AppKit

/// Checks GitHub Releases for a newer version of LiquidClean.
///
/// Only published releases count: `releases/latest` skips drafts and pre-releases.
/// Nothing is downloaded or installed automatically; the user opens the release or the disk image.
@MainActor
public final class UpdateChecker: ObservableObject {
    public static let shared = UpdateChecker()

    public static let repository = "duck28/liquidclean-for-mac"
    private static let checkInterval: TimeInterval = 24 * 60 * 60

    private enum Keys {
        static let autoCheck = "updates.autoCheck"
        static let lastCheck = "updates.lastCheck"
        static let skippedVersion = "updates.skippedVersion"
    }

    public struct Release: Equatable, Sendable {
        public let version: String
        public let name: String
        public let notes: String
        public let pageURL: URL
        public let downloadURL: URL?
        public let publishedAt: Date?
    }

    public enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available
        case failed(String)
    }

    @Published public private(set) var state: State = .idle
    @Published public private(set) var latestRelease: Release? = nil
    @Published public private(set) var lastChecked: Date? = nil
    @Published public var automaticallyChecks: Bool {
        didSet { UserDefaults.standard.set(automaticallyChecks, forKey: Keys.autoCheck) }
    }

    private init() {
        let defaults = UserDefaults.standard
        automaticallyChecks = defaults.object(forKey: Keys.autoCheck) as? Bool ?? true
        lastChecked = defaults.object(forKey: Keys.lastCheck) as? Date
    }

    public static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    /// The newer release, unless the user chose to skip that version.
    public var availableUpdate: Release? {
        guard let release = latestRelease,
              Self.isVersion(release.version, newerThan: Self.currentVersion),
              release.version != UserDefaults.standard.string(forKey: Keys.skippedVersion) else {
            return nil
        }
        return release
    }

    /// Called at launch: checks when automatic checks are on and the last check is older than a day.
    public func checkIfDue() async {
        guard automaticallyChecks else { return }
        if let last = lastChecked, Date().timeIntervalSince(last) < Self.checkInterval, latestRelease != nil {
            return
        }
        await check()
    }

    public func check() async {
        guard state != .checking else { return }
        state = .checking
        do {
            let release = try await Self.fetchLatestRelease()
            latestRelease = release
            lastChecked = Date()
            UserDefaults.standard.set(lastChecked, forKey: Keys.lastCheck)
            state = Self.isVersion(release.version, newerThan: Self.currentVersion) ? .available : .upToDate
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    public func skip(_ release: Release) {
        UserDefaults.standard.set(release.version, forKey: Keys.skippedVersion)
        objectWillChange.send()
    }

    public func download(_ release: Release) {
        NSWorkspace.shared.open(release.downloadURL ?? release.pageURL)
    }

    public func openReleasePage(_ release: Release) {
        NSWorkspace.shared.open(release.pageURL)
    }

    // MARK: - GitHub

    private struct GitHubRelease: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: URL
        }
        let tag_name: String
        let name: String?
        let body: String?
        let html_url: URL
        let published_at: Date?
        let assets: [Asset]
    }

    private enum UpdateError: LocalizedError {
        case http(Int)
        var errorDescription: String? {
            switch self {
            case .http(404): return "No published release found."
            case .http(403): return "GitHub rate limit reached. Try again later."
            case .http(let code): return "GitHub answered with status \(code)."
            }
        }
    }

    private static func fetchLatestRelease() async throws -> Release {
        let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("LiquidClean/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw UpdateError.http(http.statusCode)
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let gh = try decoder.decode(GitHubRelease.self, from: data)

        let version = gh.tag_name.hasPrefix("v") ? String(gh.tag_name.dropFirst()) : gh.tag_name
        let dmg = gh.assets.first { $0.name.lowercased().hasSuffix(".dmg") }?.browser_download_url
        return Release(
            version: version,
            name: gh.name ?? "LiquidClean \(version)",
            notes: gh.body ?? "",
            pageURL: gh.html_url,
            downloadURL: dmg,
            publishedAt: gh.published_at
        )
    }

    /// Compares dotted versions numerically: 1.10.0 is newer than 1.9.2.
    nonisolated static func isVersion(_ a: String, newerThan b: String) -> Bool {
        func parts(_ v: String) -> [Int] {
            v.split(separator: "-").first.map { $0.split(separator: ".").map { Int($0) ?? 0 } } ?? []
        }
        let pa = parts(a), pb = parts(b)
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }
}
