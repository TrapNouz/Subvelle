import Foundation

/// The update log shown after an update ("What's new"), read from ReleaseNotes/release-notes.json,
/// the same file the Android app uses.
public struct ReleaseNote: Codable, Sendable, Equatable, Identifiable {
    public struct Item: Codable, Sendable, Equatable, Hashable {
        /// An SF Symbol name on iPhone; Android shows its own bullet.
        public var symbol: String
        public var title: String
        public var detail: String
        public init(symbol: String, title: String, detail: String) { self.symbol = symbol; self.title = title; self.detail = detail }
    }
    public var version: String
    public var date: String
    public var items: [Item]
    public var id: String { version }
    public init(version: String, date: String, items: [Item]) { self.version = version; self.date = date; self.items = items }
}

public struct ReleaseNotes: Codable, Sendable, Equatable {
    public var releases: [ReleaseNote]
    public init(releases: [ReleaseNote]) { self.releases = releases }

    public static func decode(_ data: Data) throws -> ReleaseNotes { try JSONDecoder().decode(ReleaseNotes.self, from: data) }

    /// All releases, newest first.
    public var newestFirst: [ReleaseNote] {
        releases.sorted { AppVersion.isNewer($0.version, than: $1.version) }
    }

    /// What to show when the app opens: releases after `lastSeen`, up to and including `installed`,
    /// newest first, at most `limit`. Nothing on a first install (no data and nothing seen yet), when
    /// turned off, or when nothing changed. When the app was used before this feature existed
    /// (`lastSeen` is nil but there is data), only the installed release is shown.
    public func toShow(lastSeen: String?, installed: String, hasExistingData: Bool, enabled: Bool, limit: Int = 5) -> [ReleaseNote] {
        guard enabled else { return [] }
        let candidates = newestFirst.filter { !AppVersion.isNewer($0.version, than: installed) }
        guard let lastSeen else {
            guard hasExistingData else { return [] }
            return candidates.filter { AppVersion.normalized($0.version) == AppVersion.normalized(installed) }
        }
        return Array(candidates.filter { AppVersion.isNewer($0.version, than: lastSeen) }.prefix(limit))
    }
}
