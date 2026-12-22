import XCTest
import SwiftData
import SubspaceCore
@testable import Subspace

@MainActor final class PersistenceTests: XCTestCase {
    func testSaveEditArchiveDeleteAndReload() throws {
        let container = try Persistence.container(inMemory: true)
        let store = AppStore(container: container)
        var record = SubscriptionRecord(name: "Test", amount: 10)
        try store.save(record)
        XCTAssertEqual(store.records.count, 1)
        record.amount = 20; try store.save(record)
        XCTAssertEqual(store.summary.monthly, 20)
        record.archived = true; try store.save(record)
        XCTAssertTrue(store.visible.isEmpty)
        XCTAssertEqual(AppStore(container: container).records, [record])
        record.archived = false; try store.save(record)
        XCTAssertEqual(store.visible.count, 1)
        try store.delete(record)
        XCTAssertTrue(AppStore(container: container).records.isEmpty)
    }
    func testBackupImportIsValidatedAndMergedAtomically() throws {
        let container = try Persistence.container(inMemory: true)
        let store = AppStore(container: container)
        let record = SubscriptionRecord(name: "Original", amount: 25)
        try store.save(record)
        let backup = try store.backupData()
        XCTAssertEqual(try store.importBackup(backup), 1)
        XCTAssertEqual(store.records.count, 1)
        var invalid = record; invalid.amount = -1
        let bad = try JSONEncoder().encode(Backup(subscriptions: [invalid]))
        XCTAssertThrowsError(try store.importBackup(bad))
        XCTAssertEqual(store.records, [record])
    }
    func testDiskStoreSurvivesContainerRecreation() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            do { try FileManager.default.removeItem(at: directory) }
            catch { XCTFail("Could not clean temporary store: \(error)") }
        }
        let url = directory.appendingPathComponent("Subscriptions.store")
        let record = SubscriptionRecord(name: "On disk", amount: Decimal(1299) / 100)
        try autoreleasepool {
            let container = try Persistence.container(url: url)
            let context = ModelContext(container)
            context.insert(try StoredSubscription(record: record))
            try context.save()
        }
        let reopened = try Persistence.container(url: url)
        let context = ModelContext(reopened)
        let entities = try context.fetch(FetchDescriptor<StoredSubscription>())
        XCTAssertEqual(entities.count, 1)
        let entity = try XCTUnwrap(entities.first)
        XCTAssertEqual(try JSONDecoder().decode(SubscriptionRecord.self, from: entity.payload), record)
    }
    func testLostDatabaseIsRestoredFromSafetyCopy() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let copy = directory.appendingPathComponent("Subvelle Backup.json")
        let key = "test-\(UUID().uuidString)"
        defer { SafetyKeychain.delete(account: key) }
        let record = SubscriptionRecord(name: "Kept", amount: Decimal(999) / 100)
        let first = AppStore(container: try Persistence.container(url: directory.appendingPathComponent("A.store")), safetyCopyURL: copy, keychainKey: key)
        try first.save(record)
        XCTAssertTrue(FileManager.default.fileExists(atPath: copy.path))

        // The database is gone (fresh, empty store): the file copy brings everything back.
        let restored = AppStore(container: try Persistence.container(inMemory: true), safetyCopyURL: copy, keychainKey: key)
        XCTAssertEqual(restored.records, [record])
        XCTAssertNotNil(restored.error)

        // Deleting everything by hand empties the copies, so nothing comes back afterwards.
        try restored.delete(record)
        XCTAssertTrue(AppStore(container: try Persistence.container(inMemory: true), safetyCopyURL: copy, keychainKey: key).records.isEmpty)
    }
    func testAutomaticBackupToSavedFileReplacesThatFile() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let suite = "test-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = AppStore(container: try Persistence.container(inMemory: true), defaults: defaults)
        let first = SubscriptionRecord(name: "First", amount: 5)
        try store.save(first)
        // What the Save screen leaves behind: the exported file at the chosen place.
        let file = folder.appendingPathComponent(BackupPlan.latestFileName)
        try store.backupData().write(to: file)
        await store.setBackupFile(file)
        XCTAssertTrue(store.backupIsFile)
        XCTAssertNil(store.backupProblem)
        XCTAssertEqual(store.backupFolderName, "\(folder.lastPathComponent) › \(BackupPlan.latestFileName)")
        try store.save(SubscriptionRecord(name: "Second", amount: 7))
        await store.backUpNow()
        XCTAssertNil(store.backupProblem)
        let saved = try JSONDecoder().decode(Backup.self, from: Data(contentsOf: file)).validated()
        XCTAssertEqual(Set(saved.map(\.name)), ["First", "Second"])
        // Only the chosen file is written: no dated copies next to it.
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [BackupPlan.latestFileName])
        // The choice survives a relaunch.
        XCTAssertTrue(AppStore(container: try Persistence.container(inMemory: true), defaults: defaults).backupIsFile)
        store.stopAutoBackup()
        XCTAssertFalse(store.backupIsFile)
    }
    /// The Save screen gives the app access to the chosen file only, not to the folder around it.
    /// A read-only folder with a writable file reproduces that: nothing can be created beside the file.
    func testBackupToSavedFileWorksWithoutAccessToItsFolder() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let (defaults, cleanUp) = try temporaryDefaults()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
            try? FileManager.default.removeItem(at: folder)
            cleanUp()
        }
        let store = AppStore(container: try Persistence.container(inMemory: true), defaults: defaults)
        try store.save(SubscriptionRecord(name: "A much longer name, so the next backup is shorter", amount: 5, notes: String(repeating: "n", count: 500)))
        let file = folder.appendingPathComponent(BackupPlan.latestFileName)
        try store.backupData().write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        // What went wrong before: an atomic write needs a temporary file next to the backup.
        XCTAssertThrowsError(try Data("{}".utf8).write(to: file, options: .atomic))

        await store.setBackupFile(file)
        XCTAssertNil(store.backupProblem)
        XCTAssertNotNil(store.lastBackup)
        try store.delete(try XCTUnwrap(store.records.first))
        try store.save(SubscriptionRecord(name: "Short", amount: 7))
        await store.backUpNow()
        XCTAssertNil(store.backupProblem)
        XCTAssertEqual(try JSONDecoder().decode(Backup.self, from: Data(contentsOf: file)).validated().map(\.name), ["Short"])
    }
    /// A change made just before the app closes is backed up at the next launch, not a day later.
    func testChangeMissedByTheBackupIsCaughtUpAtNextLaunch() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let (defaults, cleanUp) = try temporaryDefaults()
        defer { try? FileManager.default.removeItem(at: folder); cleanUp() }
        let container = try Persistence.container(inMemory: true)
        var store: AppStore? = AppStore(container: container, defaults: defaults)
        try store?.save(SubscriptionRecord(name: "First", amount: 5))
        await store?.setBackupFolder(folder)
        XCTAssertEqual(store?.backupPending, false)
        try store?.save(SubscriptionRecord(name: "Last second", amount: 6))
        XCTAssertEqual(store?.backupPending, true)
        store = nil // Closed before the two-second delay is over.

        let relaunched = AppStore(container: container, defaults: defaults)
        XCTAssertTrue(relaunched.backupPending)
        await relaunched.backUpIfDue()
        XCTAssertFalse(relaunched.backupPending)
        let latest = try Data(contentsOf: folder.appendingPathComponent(BackupPlan.latestFileName))
        XCTAssertEqual(Set(try JSONDecoder().decode(Backup.self, from: latest).validated().map(\.name)), ["First", "Last second"])
    }
    func testLeavingTheAppFinishesAPendingBackup() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let (defaults, cleanUp) = try temporaryDefaults()
        defer { try? FileManager.default.removeItem(at: folder); cleanUp() }
        let store = AppStore(container: try Persistence.container(inMemory: true), defaults: defaults)
        try store.save(SubscriptionRecord(name: "First", amount: 5))
        await store.setBackupFolder(folder)
        try store.save(SubscriptionRecord(name: "Second", amount: 6))
        await store.finishPendingBackup()?.value
        XCTAssertFalse(store.backupPending)
        let latest = try Data(contentsOf: folder.appendingPathComponent(BackupPlan.latestFileName))
        XCTAssertEqual(try JSONDecoder().decode(Backup.self, from: latest).validated().count, 2)
    }
    /// Choosing another place while a backup runs: the new place gets the backup and stays chosen.
    func testChangingLocationDuringABackupKeepsTheNewLocation() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let old = root.appendingPathComponent("Old", isDirectory: true), new = root.appendingPathComponent("New", isDirectory: true)
        for folder in [old, new] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let (defaults, cleanUp) = try temporaryDefaults()
        defer { try? FileManager.default.removeItem(at: root); cleanUp() }
        let store = AppStore(container: try Persistence.container(inMemory: true), defaults: defaults)
        try store.save(SubscriptionRecord(name: "Kept", amount: 5))
        await store.setBackupFolder(old)
        async let first: Void = store.backUpNow()
        async let second: Void = store.setBackupFolder(new)
        _ = await (first, second)
        for _ in 0..<100 where store.backingUp { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(store.backupFolderName, "New")
        XCTAssertNil(store.backupProblem)
        XCTAssertFalse(store.backupPending)
        XCTAssertTrue(FileManager.default.fileExists(atPath: new.appendingPathComponent(BackupPlan.latestFileName).path))
    }
    /// One unreadable record hides the list; saving then must not replace the good copies.
    func testUnreadableDatabaseNeverReplacesTheSafetyCopyOrBackup() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let (defaults, cleanUp) = try temporaryDefaults()
        defer { try? FileManager.default.removeItem(at: folder); cleanUp() }
        let copy = folder.appendingPathComponent("Safety.json")
        let container = try Persistence.container(inMemory: true)
        let record = SubscriptionRecord(name: "Good", amount: 5)
        let first = AppStore(container: container, defaults: defaults, safetyCopyURL: copy)
        try first.save(record)
        await first.setBackupFolder(folder)
        let good = try Data(contentsOf: copy)
        let context = ModelContext(container)
        let entity = try XCTUnwrap(context.fetch(FetchDescriptor<StoredSubscription>()).first)
        entity.payload = Data("not json".utf8)
        try context.save()

        let broken = AppStore(container: container, defaults: defaults, safetyCopyURL: copy)
        XCTAssertNotNil(broken.error)
        try broken.save(SubscriptionRecord(name: "Added later", amount: 1))
        XCTAssertEqual(try Data(contentsOf: copy), good, "The safety copy must keep the last good data")
        await broken.backUpNow()
        XCTAssertNotNil(broken.backupProblem)
        let latest = try Data(contentsOf: folder.appendingPathComponent(BackupPlan.latestFileName))
        XCTAssertEqual(try JSONDecoder().decode(Backup.self, from: latest).validated(), [record])
        // Importing the backup repairs the record and everything works again.
        XCTAssertEqual(try broken.importBackup(latest), 1)
        XCTAssertEqual(Set(broken.records.map(\.name)), ["Good", "Added later"])
        await broken.backUpNow()
        XCTAssertNil(broken.backupProblem)
    }
    private func temporaryDefaults() throws -> (UserDefaults, () -> Void) {
        let suite = "test-\(UUID().uuidString)"
        return (try XCTUnwrap(UserDefaults(suiteName: suite)), { UserDefaults().removePersistentDomain(forName: suite) })
    }
    func testWhatsNewShowsOnceAfterUpdateAndCanBeTurnedOff() throws {
        let suite = "test-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let notes = ReleaseNotes(releases: ["1.3.7", "1.3.6", "1.3.5"].map { ReleaseNote(version: $0, date: "2026-11-30", items: [.init(symbol: "sparkles", title: $0, detail: "d")]) })
        let container = try Persistence.container(inMemory: true)
        // First install without data: nothing, but the version is remembered.
        let fresh = AppStore(container: container, defaults: defaults)
        XCTAssertTrue(fresh.whatsNewOnLaunch(installed: "1.3.5", notes: notes).isEmpty)
        // Update: shown once, newest first.
        XCTAssertEqual(AppStore(container: container, defaults: defaults).whatsNewOnLaunch(installed: "1.3.7", notes: notes).map(\.version), ["1.3.7", "1.3.6"])
        XCTAssertTrue(AppStore(container: container, defaults: defaults).whatsNewOnLaunch(installed: "1.3.7", notes: notes).isEmpty)
        // Turned off in Settings: the next update shows nothing.
        let store = AppStore(container: container, defaults: defaults)
        store.showWhatsNew = false
        defaults.set("1.3.6", forKey: "lastSeenVersion")
        XCTAssertTrue(AppStore(container: container, defaults: defaults).whatsNewOnLaunch(installed: "1.3.7", notes: notes).isEmpty)
        // Used before this feature existed (data, no last-seen version): only the installed release.
        let olderSuite = "test-\(UUID().uuidString)"
        let older = try XCTUnwrap(UserDefaults(suiteName: olderSuite))
        defer { older.removePersistentDomain(forName: olderSuite) }
        let withData = AppStore(container: try Persistence.container(inMemory: true), defaults: older)
        try withData.save(SubscriptionRecord(name: "Kept", amount: 1))
        XCTAssertEqual(withData.whatsNewOnLaunch(installed: "1.3.7", notes: notes).map(\.version), ["1.3.7"])
        // The bundled log decodes.
        XCTAssertFalse(AppStore.releaseNotes.releases.isEmpty, "release-notes.json must be in the app bundle")
    }
    func testEmptyDatabaseNeverOverwritesFolderBackup() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let suite = "test-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = AppStore(container: try Persistence.container(inMemory: true), defaults: defaults)
        await store.setBackupFolder(folder)
        XCTAssertEqual(store.backupFolderName, folder.lastPathComponent)
        await store.backUpNow()
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertTrue(files.isEmpty, "An empty database must not write a backup: \(files)")
    }
    func testPayloadRoundTripsInNewContext() throws {
        let container = try Persistence.container(inMemory: true)
        let record = SubscriptionRecord(name: "Decimal", amount: Decimal(1099) / 100)
        let context = ModelContext(container)
        context.insert(try StoredSubscription(record: record)); try context.save()
        let newContext = ModelContext(container)
        let stored = try XCTUnwrap(newContext.fetch(FetchDescriptor<StoredSubscription>()).first)
        XCTAssertEqual(try JSONDecoder().decode(SubscriptionRecord.self, from: stored.payload), record)
    }
    func testBackupFilePickedInFilesCanBeReadAndImported() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = AppStore(container: try Persistence.container(inMemory: true))
        try source.save(SubscriptionRecord(name: "From another phone", amount: 9))
        let exported = try source.backupData()
        // Files shared from other apps may arrive as .txt or without a JSON type; both must import.
        for name in ["Subvelle Backup.json", "Subvelle Backup.txt"] {
            let url = folder.appendingPathComponent(name)
            try exported.write(to: url)
            let (data, count) = try AppStore.readBackupFile(at: url)
            XCTAssertEqual(count, 1)
            let target = AppStore(container: try Persistence.container(inMemory: true))
            XCTAssertEqual(try target.importBackup(data), 1)
            XCTAssertEqual(target.records.map(\.name), ["From another phone"])
        }
        let notBackup = folder.appendingPathComponent("notes.json")
        try Data(#"{"hello":"world"}"#.utf8).write(to: notBackup)
        XCTAssertThrowsError(try AppStore.readBackupFile(at: notBackup)) { error in
            XCTAssertTrue(error.localizedDescription.contains("not a Subvelle backup"))
        }
    }
    func testAutomaticFolderBackupWritesRestorableCopiesAndPrunes() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        // Old dated copies beyond the retention limit, plus an unrelated file that must survive pruning.
        for day in 1...15 {
            try Data("{}".utf8).write(to: folder.appendingPathComponent(String(format: "Subvelle Backup 2020-01-%02d.json", day)))
        }
        try Data("keep".utf8).write(to: folder.appendingPathComponent("Notes.txt"))
        let suite = "auto-backup-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = AppStore(container: try Persistence.container(inMemory: true), defaults: defaults)
        try store.save(SubscriptionRecord(name: "Backed up", amount: 12))

        await store.setBackupFolder(folder)
        XCTAssertNil(store.backupProblem)
        XCTAssertEqual(store.backupFolderName, folder.lastPathComponent)
        XCTAssertNotNil(store.lastBackup)
        let latest = try Data(contentsOf: folder.appendingPathComponent(BackupPlan.latestFileName))
        XCTAssertEqual(try JSONDecoder().decode(Backup.self, from: latest).validated().map(\.name), ["Backed up"])
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertTrue(names.contains(BackupPlan.snapshotName(for: .now)))
        XCTAssertTrue(names.contains("Notes.txt"))
        XCTAssertEqual(names.filter(BackupPlan.isSnapshot).count, BackupPlan.snapshotsKept)
        // The written file restores into an empty store (separate settings: no automatic backup there).
        let restoreSuite = "restore-" + UUID().uuidString
        defer { UserDefaults().removePersistentDomain(forName: restoreSuite) }
        let restored = AppStore(container: try Persistence.container(inMemory: true), defaults: try XCTUnwrap(UserDefaults(suiteName: restoreSuite)))
        XCTAssertEqual(try restored.importBackup(latest), 1)

        // Settings survive relaunch; turning off keeps existing files.
        XCTAssertEqual(AppStore(container: try Persistence.container(inMemory: true), defaults: defaults).backupFolderName, folder.lastPathComponent)
        store.stopAutoBackup()
        XCTAssertNil(store.backupFolderName)
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent(BackupPlan.latestFileName).path))
    }
}
