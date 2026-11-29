import Foundation
import Testing
@testable import SubspaceCore

struct ReleaseNotesTests {
    private func note(_ version: String) -> ReleaseNote {
        ReleaseNote(version: version, date: "2026-11-30", items: [.init(symbol: "sparkles", title: "T\(version)", detail: "D")])
    }
    private var notes: ReleaseNotes { ReleaseNotes(releases: [note("1.3.4"), note("1.3.6"), note("1.3.5"), note("1.4.0")]) }

    @Test func showsReleasesSinceLastSeenNewestFirstUpToInstalled() {
        let shown = notes.toShow(lastSeen: "1.3.4", installed: "1.3.6", hasExistingData: true, enabled: true)
        #expect(shown.map(\.version) == ["1.3.6", "1.3.5"])
    }
    @Test func nothingWhenUnchangedOffOrFreshInstall() {
        #expect(notes.toShow(lastSeen: "1.3.6", installed: "1.3.6", hasExistingData: true, enabled: true).isEmpty)
        #expect(notes.toShow(lastSeen: "1.3.4", installed: "1.3.6", hasExistingData: true, enabled: false).isEmpty)
        #expect(notes.toShow(lastSeen: nil, installed: "1.3.6", hasExistingData: false, enabled: true).isEmpty)
        // Going back to an older version shows nothing.
        #expect(notes.toShow(lastSeen: "1.4.0", installed: "1.3.6", hasExistingData: true, enabled: true).isEmpty)
    }
    @Test func upgradeFromBeforeTheFeatureShowsOnlyTheInstalledRelease() {
        #expect(notes.toShow(lastSeen: nil, installed: "v1.3.6", hasExistingData: true, enabled: true).map(\.version) == ["1.3.6"])
    }
    @Test func limitKeepsTheNewest() {
        #expect(notes.toShow(lastSeen: "1.0.0", installed: "1.4.0", hasExistingData: true, enabled: true, limit: 2).map(\.version) == ["1.4.0", "1.3.6"])
    }
    /// The shipped file decodes, is newest first, has no duplicates, and every entry has content.
    @Test func shippedReleaseNotesAreValid() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("ReleaseNotes/release-notes.json")
        let shipped = try ReleaseNotes.decode(Data(contentsOf: url))
        #expect(!shipped.releases.isEmpty)
        #expect(shipped.releases.map(\.version) == shipped.newestFirst.map(\.version), "Keep the newest release first in the file")
        #expect(Set(shipped.releases.map(\.version)).count == shipped.releases.count)
        for release in shipped.releases {
            #expect(release.version.split(separator: ".").count == 3)
            #expect(!release.items.isEmpty)
            for item in release.items { #expect(!item.title.isEmpty && !item.detail.isEmpty && !item.symbol.isEmpty) }
        }
    }
}
