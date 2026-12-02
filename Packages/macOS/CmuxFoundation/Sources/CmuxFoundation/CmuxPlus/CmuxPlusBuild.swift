public import Foundation

/// The "cmux Plus" fork build: upstream cmux plus fork-only features, shipped
/// from github.com/tommyz4/cmux through the `tommyz4/cmux-plus` Homebrew tap.
///
/// Fork patches check ``isActive`` to hide upstream's hosted services (cmux
/// Cloud sign-in, Pro upgrades, the feedback endpoint, Discord) and to point
/// updates, release notes and issues at the fork. Keeping every such check
/// behind this one switch keeps upstream merges small.
public enum CmuxPlusBuild {
    /// The bundle identifier the tap's build script gives the app.
    public static let bundleIdentifier = "com.cmuxterm.app.debug.plus"
    /// Set to `1` to treat any build as cmux Plus (tagged dogfood builds, the CLI).
    public static let environmentKey = "CMUX_PLUS_BUILD"
    /// Info.plist key holding the Plus release version, e.g. `0.65.2-plus.3`.
    public static let versionInfoPlistKey = "CmuxPlusVersion"

    public static let repositoryURL = URL(string: "https://github.com/tommyz4/cmux")!
    public static let releasesURL = URL(string: "https://github.com/tommyz4/cmux/releases")!
    public static let issuesURL = URL(string: "https://github.com/tommyz4/cmux/issues")!
    public static let newIssueURL = URL(string: "https://github.com/tommyz4/cmux/issues/new")!
    /// GitHub API listing of the fork's releases; Plus releases are tagged `plus-v<version>`.
    public static let releasesAPIURL = URL(string: "https://api.github.com/repos/tommyz4/cmux/releases?per_page=30")!
    /// The fully qualified Homebrew cask.
    public static let caskName = "tommyz4/cmux-plus/cmux-plus"
    /// The shell command that upgrades an installed cmux Plus.
    public static let upgradeCommand = "brew upgrade --cask \(caskName)"

    /// Whether the running process is cmux Plus.
    public static let isActive: Bool = detect(
        bundleIdentifier: Bundle.main.bundleIdentifier,
        environment: ProcessInfo.processInfo.environment
    )

    /// The Plus version recorded in the running app's Info.plist, if any.
    public static var installedVersion: CmuxPlusVersion? {
        (Bundle.main.object(forInfoDictionaryKey: versionInfoPlistKey) as? String).flatMap { CmuxPlusVersion($0) }
    }

    static func detect(bundleIdentifier: String?, environment: [String: String]) -> Bool {
        if environment[environmentKey] == "1" { return true }
        // The CLI has no bundle id of its own; cmux exports the app's to terminals.
        if environment["CMUX_BUNDLE_ID"] == Self.bundleIdentifier { return true }
        return bundleIdentifier == Self.bundleIdentifier
    }
}

/// A cmux Plus version: the upstream version it is built on, then the fork's
/// revision on top of it. Written `0.65.2-plus.3`; release tags add `plus-v`.
public struct CmuxPlusVersion: Comparable, Hashable, Sendable, CustomStringConvertible {
    public let base: [Int]
    public let plusRevision: Int

    public init(base: [Int], plusRevision: Int) {
        // Drop trailing zero components so 0.65 and 0.65.0 are equal.
        var base = base
        while base.count > 1, base.last == 0 { base.removeLast() }
        self.base = base
        self.plusRevision = plusRevision
    }

    public init?(_ string: String) {
        let parts = string.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "-plus.")
        guard parts.count == 2, let revision = Int(parts[1]), revision >= 0 else { return nil }
        let base = parts[0].split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard !base.isEmpty, base.allSatisfy({ $0 != nil }) else { return nil }
        self.init(base: base.compactMap { $0 }, plusRevision: revision)
    }

    public init?(releaseTag: String) {
        guard releaseTag.hasPrefix("plus-v") else { return nil }
        self.init(String(releaseTag.dropFirst("plus-v".count)))
    }

    public var description: String {
        let padded = base + Array(repeating: 0, count: max(0, 3 - base.count))
        return padded.map(String.init).joined(separator: ".") + "-plus.\(plusRevision)"
    }

    public static func < (lhs: CmuxPlusVersion, rhs: CmuxPlusVersion) -> Bool {
        let count = max(lhs.base.count, rhs.base.count)
        for index in 0..<count {
            let l = index < lhs.base.count ? lhs.base[index] : 0
            let r = index < rhs.base.count ? rhs.base[index] : 0
            if l != r { return l < r }
        }
        return lhs.plusRevision < rhs.plusRevision
    }
}

/// One published cmux Plus release.
public struct CmuxPlusRelease: Equatable, Sendable {
    public let version: CmuxPlusVersion
    public let pageURL: URL

    public init(version: CmuxPlusVersion, pageURL: URL) {
        self.version = version
        self.pageURL = pageURL
    }
}

/// Reads the fork's GitHub releases to find the newest cmux Plus release.
public enum CmuxPlusReleaseFeed {
    private struct GitHubRelease: Decodable {
        let tag_name: String
        let html_url: String?
        let draft: Bool?
        let prerelease: Bool?
    }

    /// The newest non-draft `plus-v*` release in a GitHub releases API response.
    public static func latestRelease(fromReleasesJSON data: Data) -> CmuxPlusRelease? {
        guard let releases = try? JSONDecoder().decode([GitHubRelease].self, from: data) else { return nil }
        return releases
            .filter { $0.draft != true && $0.prerelease != true }
            .compactMap { release -> CmuxPlusRelease? in
                guard let version = CmuxPlusVersion(releaseTag: release.tag_name) else { return nil }
                let page = release.html_url.flatMap(URL.init(string:)) ?? CmuxPlusBuild.releasesURL
                return CmuxPlusRelease(version: version, pageURL: page)
            }
            .max { $0.version < $1.version }
    }

    /// Whether `release` should be offered over the installed version. A build
    /// without a recorded Plus version cannot compare, so it is always offered.
    public static func isUpdate(_ release: CmuxPlusRelease, over installed: CmuxPlusVersion?) -> Bool {
        guard let installed else { return true }
        return installed < release.version
    }

    /// Fetches the newest release from GitHub.
    public static func fetchLatestRelease(session: URLSession = .shared) async throws -> CmuxPlusRelease? {
        var request = URLRequest(url: CmuxPlusBuild.releasesAPIURL, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return latestRelease(fromReleasesJSON: data)
    }
}
