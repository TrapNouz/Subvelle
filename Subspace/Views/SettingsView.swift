import SwiftUI
import UIKit
import UniformTypeIdentifiers
import CoreTransferable
import SubspaceCore

/// Data export avoids FileDocument's iOS 27 deprecation and also works on iOS 26.
struct BackupExport: Transferable, Sendable {
    var data: Data = Data()
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { item in item.data }
    }
}
struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var exporting = false
    @State private var document = BackupExport()
    @State private var pendingImport: Data?
    @State private var importCount = 0
    @State private var confirmation = false
    @State private var result: String?
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Active subscriptions", value: String(store.summary.activeCount))
                    LabeledContent("Monthly average", value: store.money(store.summary.monthly))
                }
                Section("Personalize") {
                    NavigationLink { CustomizationSettings() } label: {
                        SettingsRow(title: "Customization", detail: store.theme.name, symbol: "paintpalette.fill", color: .pink)
                    }.accessibilityIdentifier("customizationSettings")
                }
                Section("Money") {
                    NavigationLink { CurrencySettings() } label: {
                        SettingsRow(title: "Currency & rates", detail: store.currency, symbol: "dollarsign.arrow.circlepath", color: .green)
                    }
                    NavigationLink { NotificationSettings() } label: {
                        SettingsRow(title: "Notifications", detail: store.remindersEnabled ? "On" : "Off", symbol: "bell.badge.fill", color: .red)
                    }
                }
                Section("Your data") {
                    NavigationLink {
                        BackupSettings(result: result,
                                       export: {
                                           do { document = BackupExport(data: try store.backupData()); exporting = true }
                                           catch { store.error = error.localizedDescription }
                                       },
                                       importFile: { pick(.backupFile) },
                                       chooseFolder: { pick(.folder) },
                                       chooseFile: { chooseBackupFile() })
                    } label: {
                        SettingsRow(title: "Backup & restore", detail: store.backupFolderName == nil ? "Manual" : "Automatic", symbol: "externaldrive.fill.badge.icloud", color: .blue)
                    }.accessibilityIdentifier("backupSettings")
                }
                Section("About") {
                    NavigationLink { AboutSettings() } label: {
                        SettingsRow(title: "About & updates", detail: UpdateService.installedVersion, symbol: "info.circle.fill", color: .gray)
                    }.accessibilityIdentifier("aboutSettings")
                    NavigationLink { PrivacyDetailsView() } label: {
                        SettingsRow(title: "Privacy", detail: "On this phone", symbol: "hand.raised.fill", color: .indigo)
                    }
                }
                Section {
                    Text("Built for a clearer financial orbit.").font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("settingsBottom")
                }.listRowBackground(Color.clear)
            }.spaceForm().navigationTitle("Settings")
                .accessibilityIdentifier("settingsScroll")
                .scrollEdgeEffectStyle(.hard, for: .bottom)
                .subscriptionToolbar()
                .fileExporter(isPresented: $exporting, item: document, contentTypes: [.json], defaultFilename: "Subvelle-\(Date.now.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day().dateSeparator(.dash)))", onCompletion: { outcome in
                    // ISO 8601 formatting defaults to UTC; use the local day so evening exports are not dated tomorrow.
                    switch outcome { case .success: result = "Backup exported."; store.markExported(); case .failure(let error): store.error = error.localizedDescription }
                })
                .alert("Import \(importCount) subscriptions?", isPresented: $confirmation) {
                    Button("Merge backup") {
                        guard let pendingImport else { return }
                        do { let count = try store.importBackup(pendingImport); result = "Imported \(count) subscriptions."; self.pendingImport = nil }
                        catch { store.error = error.localizedDescription }
                    }
                    Button("Cancel", role: .cancel) { pendingImport = nil }
                } message: { Text("Matching subscriptions will be replaced and others kept. Export a backup first if needed.") }
        }
    }
}

/// A Settings row in the style of the iPhone's Settings app: a coloured icon, a title and a value.
struct SettingsRow: View {
    let title: String
    let detail: String
    let symbol: String
    let color: Color
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var iconSize = 30.0
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: iconSize * 0.48, weight: .semibold)).foregroundStyle(.white)
                .frame(width: iconSize, height: iconSize).background(color.gradient, in: RoundedRectangle(cornerRadius: iconSize * 0.27, style: .continuous))
                .accessibilityHidden(true)
            // The value moves under the title at large text sizes instead of squeezing it.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) { Text(title); value }
            } else {
                Text(title).layoutPriority(1)
                Spacer(minLength: 8)
                value
            }
        }
    }
    private var value: some View { Text(detail).foregroundStyle(.secondary)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.7) }
}

/// Settings › Customization: light or dark, the colour theme, and folders or classic tabs.
struct CustomizationSettings: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        @Bindable var store = store
        Form {
            Section {
                Picker("Mode", selection: $store.appearance) {
                    Text("Dark").tag("dark"); Text("Light").tag("light"); Text("System").tag("system")
                }.pickerStyle(.segmented).accessibilityIdentifier("appearanceMode")
            } header: { Text("Appearance") } footer: { Text("System follows your iPhone’s light and dark setting.") }
            Section("Color theme") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 14)], spacing: 16) {
                    ForEach(AccentTheme.allCases) { theme in
                        Button { store.theme = theme } label: {
                            VStack(spacing: 8) {
                                ZStack {
                                    Circle().fill(theme.swatch.gradient).frame(width: 44, height: 44)
                                    if store.theme == theme {
                                        Image(systemName: "checkmark").font(.headline.weight(.bold)).foregroundStyle(.white)
                                    }
                                }
                                .overlay { Circle().strokeBorder(store.theme == theme ? Color.primary : .clear, lineWidth: 2).padding(-4) }
                                Text(theme.name).font(.caption).foregroundStyle(store.theme == theme ? .primary : .secondary).lineLimit(1).minimumScaleFactor(0.8)
                            }.frame(maxWidth: .infinity).padding(.vertical, 4).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(theme.name)
                        .accessibilityAddTraits(store.theme == theme ? .isSelected : [])
                        .accessibilityIdentifier("theme-\(theme.rawValue)")
                    }
                }.padding(.vertical, 6)
            }
            Section {
                Picker("Layout", selection: $store.layout) {
                    ForEach(AppLayout.allCases) { layout in
                        Label(layout.name, systemImage: layout.symbol).tag(layout)
                    }
                }.pickerStyle(.inline).labelsHidden().accessibilityIdentifier("layoutPicker")
            } header: { Text("Navigation") } footer: {
                Text("Folders: the home screen with four folders that pop out. Tabs: the classic tab bar at the bottom of the screen.")
            }
        }
        .spaceForm()
        .navigationTitle("Customization")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CurrencySettings: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        @Bindable var store = store
        Form {
            Section {
                CurrencyPicker(selection: $store.currency, title: "Reporting currency")
            } footer: { Text("Totals and charts are shown in this currency. Each subscription keeps its own billing currency.") }
            Section {
                if store.rates.updatedAt == .distantPast { Text("No cached rates yet").foregroundStyle(.secondary) }
                else { LabeledContent("Rates updated", value: store.rates.updatedAt.formatted(date: .abbreviated, time: .omitted)) }
                if store.rates.isStale { Label("Rates may be out of date", systemImage: "clock.badge.exclamationmark").font(.caption).foregroundStyle(.orange) }
                Button { Task { await store.refreshRates() } } label: {
                    HStack { Text("Refresh rates"); Spacer(); if store.refreshingRates { ProgressView() } else { Image(systemName: "arrow.clockwise") } }
                }.disabled(store.refreshingRates)
            } header: { Text("Exchange rates") } footer: { Text("Cached for offline use. Missing currency pairs are excluded from totals and flagged.") }
        }
        .spaceForm()
        .navigationTitle("Currency")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct NotificationSettings: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openURL) private var openURL
    var body: some View {
        @Bindable var store = store
        Form {
            Section {
                Toggle("Renewal reminders", isOn: Binding(get: { store.remindersEnabled }, set: { enabled in
                    if enabled { Task { await store.enableReminders() } }
                    else { store.remindersEnabled = false; store.scheduleNotifications() }
                })).accessibilityIdentifier("renewalReminders")
                Picker("Default notice", selection: $store.defaultReminder) { ForEach([1,3,7,14], id: \.self) { Text("\($0) days before").tag($0) } }
                if let message = store.notificationMessage {
                    DisclosureGroup("Reminder status") { Text(message).font(.caption).foregroundStyle(.secondary) }
                }
            } footer: { Text("Delivered at 9 AM local time. Open Subvelle periodically to refresh the queue. Defaults apply to new plans.") }
            Section {
                Button("iOS notification settings", systemImage: "arrow.up.forward.app") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
            }
        }
        .spaceForm()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct BackupSettings: View {
    let result: String?
    var export: () -> Void
    var importFile: () -> Void
    var chooseFolder: () -> Void
    var chooseFile: () -> Void
    var body: some View {
        Form {
            Section {
                Button("Export backup", systemImage: "square.and.arrow.up", action: export).accessibilityIdentifier("exportBackup")
                Button("Import backup", systemImage: "square.and.arrow.down", action: importFile).accessibilityIdentifier("importBackup")
                if let result { Text(result).font(.caption).foregroundStyle(.secondary) }
            } header: { Text("Backup file") } footer: { Text("JSON backups include all plans and open in both the iPhone and Android apps. Import replaces matching IDs and keeps other plans.") }
            AutoBackupSection(chooseFolder: chooseFolder, chooseFile: chooseFile)
            Section {
                Label("Safety copy on this iPhone", systemImage: "lock.shield")
            } footer: { Text("Subvelle also keeps a copy of your subscriptions in Files › On My iPhone › Subvelle and restores it automatically if its data ever goes missing.") }
        }
        .spaceForm()
        .navigationTitle("Backup & restore")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AboutSettings: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        @Bindable var store = store
        Form {
            UpdatesSection()
            Section {
                NavigationLink {
                    WhatsNewView(releases: AppStore.releaseNotes.newestFirst)
                } label: { Label("What’s new", systemImage: "sparkles") }
                .accessibilityIdentifier("whatsNewLog")
                Toggle("Show what’s new after updates", isOn: $store.showWhatsNew).accessibilityIdentifier("showWhatsNew")
            } header: { Text("Update log") } footer: { Text("After an update, Subvelle shows what changed the first time you open it.") }
            Section {
                NavigationLink("About Subvelle") { AboutSubspaceView() }
                Label("On-device storage", systemImage: "internaldrive")
                Label("No accounts, ads, or tracking", systemImage: "hand.raised")
            }
        }
        .spaceForm()
        .navigationTitle("About & updates")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension SettingsView {
    /// Apple's document picker, presented by UIKit itself (see `DocumentPickerPresenter`).
    fileprivate func pick(_ mode: FilePickMode) {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: mode.contentTypes, asCopy: mode == .backupFile)
        DocumentPickerPresenter.present(picker, onFailure: { store.error = $0 }) { url in
            handlePicked(url, mode: mode)
        }
    }
    /// The Save screen (the same one Export backup uses) for "Subvelle Backup.json". Where it is
    /// saved becomes the automatic-backup file, kept up to date after every change.
    fileprivate func chooseBackupFile() {
        // Saving over an existing backup with an empty list would destroy it.
        guard !store.records.isEmpty else {
            store.error = "Add a subscription or import a backup first. An empty backup could replace a good one."
            return
        }
        do {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let file = folder.appendingPathComponent(BackupPlan.latestFileName)
            try store.backupData().write(to: file, options: .atomic)
            let picker = UIDocumentPickerViewController(forExporting: [file], asCopy: false)
            DocumentPickerPresenter.present(picker, onFailure: { store.error = $0 }) { url in
                Task { await store.setBackupFile(url) }
            }
        } catch { store.error = error.localizedDescription }
    }
    fileprivate func handlePicked(_ url: URL, mode: FilePickMode) {
        switch mode {
        case .folder:
            Task { await store.setBackupFolder(url) }
        case .backupFile:
            Task {
                do {
                    // Off the main actor; the picker already copied the file into the app.
                    let (data, count) = try await Task.detached(priority: .userInitiated) { try AppStore.readBackupFile(at: url) }.value
                    pendingImport = data; importCount = count
                    confirmation = true
                } catch { store.error = error.localizedDescription }
            }
        }
    }
}

/// Presents Apple's document picker from UIKit, not inside a SwiftUI sheet: embedded in a sheet it
/// lost its Open button, and SwiftUI's fileImporter on iOS 26 could open without accepting the
/// tapped file. The result is delivered only after the picker has finished closing, so an alert
/// shown in response is never blocked by the closing picker.
@MainActor enum DocumentPickerPresenter {
    /// The picker on screen; the picker holds its delegate weakly, so this keeps it alive.
    private static var current: Coordinator?

    static func present(_ picker: UIDocumentPickerViewController, onFailure: @escaping (String) -> Void, onPick: @escaping (URL) -> Void) {
        // One picker at a time: a second tap while one is opening is ignored.
        guard current == nil else { return }
        guard let presenter = topViewController() else {
            onFailure("Subvelle couldn’t open the file picker. Please try again.")
            return
        }
        picker.allowsMultipleSelection = false
        picker.shouldShowFileExtensions = true
        let coordinator = Coordinator { url in
            current = nil
            if let url { onPick(url) }
        }
        current = coordinator
        picker.delegate = coordinator
        picker.presentationController?.delegate = coordinator
        let show = {
            presenter.present(picker, animated: true)
            // If UIKit refused (another presentation was in progress), don't stay "busy" and say so.
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                if current === coordinator, picker.presentingViewController == nil {
                    current = nil
                    onFailure("Subvelle couldn’t open the file picker. Please try again.")
                }
            }
        }
        // Wait for an alert or sheet that is still closing.
        if let transition = presenter.transitionCoordinator {
            transition.animate(alongsideTransition: nil) { _ in show() }
        } else {
            show()
        }
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let next = top?.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }

    @MainActor final class Coordinator: NSObject, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
        private var finish: ((URL?) -> Void)?
        init(finish: @escaping (URL?) -> Void) { self.finish = finish }
        /// Calls back once, after the picker's closing animation.
        private func complete(_ url: URL?, _ controller: UIViewController) {
            guard let finish else { return }
            self.finish = nil
            if let transition = controller.transitionCoordinator {
                transition.animate(alongsideTransition: nil) { _ in finish(url) }
            } else {
                Task { @MainActor in finish(url) }
            }
        }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { complete(urls.first, controller) }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { complete(nil, controller) }
        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) { complete(nil, presentationController.presentedViewController) }
    }
}

/// Settings › About & updates: the installed version, the project on GitHub, and a manual check
/// for a newer release.
struct UpdatesSection: View {
    private enum Result: Equatable { case upToDate(String), available(ReleaseInfo), failed(String) }
    @State private var checking = false
    @State private var result: Result?
    var body: some View {
        Section {
            LabeledContent("Installed version", value: UpdateService.installedVersion).accessibilityIdentifier("installedVersion")
            Link(destination: UpdateService.repository) {
                Label("Subvelle on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
            }.accessibilityIdentifier("githubLink")
            Button { Task { await check() } } label: {
                HStack {
                    Label("Check for updates", systemImage: "arrow.triangle.2.circlepath")
                    Spacer()
                    if checking { ProgressView() }
                }
            }
            .disabled(checking).accessibilityIdentifier("checkForUpdates")
            switch result {
            case .upToDate(let version):
                Label("You’re up to date (\(version))", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.subheadline)
            case .available(let release):
                Label("Subvelle \(release.version) is available", systemImage: "sparkles").foregroundStyle(Color.spaceAccent).font(.subheadline.weight(.semibold))
                Link(destination: release.url) { Label("Download from GitHub", systemImage: "arrow.down.circle.fill") }
                    .accessibilityIdentifier("downloadUpdate")
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(.orange).font(.caption)
            case nil:
                EmptyView()
            }
        } header: { Text("About & updates") } footer: {
            Text("Checks GitHub’s public list of releases only when you tap. Nothing about you or your subscriptions is sent. Install a new version the same way as before, with SideStore.")
        }
    }
    private func check() async {
        checking = true
        defer { checking = false }
        do {
            let latest = try await UpdateService.latest()
            let installed = UpdateService.installedVersion
            result = AppVersion.isNewer(latest.version, than: installed) ? .available(latest) : .upToDate(installed)
        } catch {
            result = .failed("Couldn’t check for updates. \(error.localizedDescription)")
        }
    }
}

enum FilePickMode {
    case backupFile, folder
    /// Backups are matched broadly: files shared from other apps are often typed as plain text or
    /// generic data rather than JSON. The contents are validated before anything is imported.
    var contentTypes: [UTType] { self == .folder ? [.folder] : [.json, .plainText, .data] }
}

/// Automatic backups, typically to iCloud Drive: either one file saved with the Save screen
/// (replaced after each change), or a folder that also keeps daily copies.
struct AutoBackupSection: View {
    @Environment(AppStore.self) private var store
    var chooseFolder: () -> Void
    var chooseFile: () -> Void
    @State private var confirmingStop = false
    var body: some View {
        Section {
            if let target = store.backupFolderName {
                LabeledContent(store.backupIsFile ? "File" : "Folder") {
                    Label(target, systemImage: store.backupIsFile ? "doc" : "folder").labelStyle(.titleAndIcon)
                }.accessibilityIdentifier("backupTarget")
                LabeledContent("Last backup", value: store.lastBackup.map { $0.formatted(.relative(presentation: .named)) } ?? "Not yet")
                    .accessibilityIdentifier("lastBackup")
                if let problem = store.backupProblem {
                    Label(problem, systemImage: "exclamationmark.icloud").font(.caption).foregroundStyle(.orange)
                }
                Button { Task { await store.backUpNow() } } label: {
                    HStack { Text("Back up now"); Spacer(); if store.backingUp { ProgressView() } else { Image(systemName: "arrow.clockwise.icloud") } }
                }.disabled(store.backingUp || store.records.isEmpty)
                Button("Choose another location", systemImage: "square.and.arrow.down.on.square") { chooseFile() }
                Button("Turn off automatic backup", systemImage: "icloud.slash", role: .destructive) { confirmingStop = true }
            } else {
                Button("Choose where to save backups", systemImage: "icloud.and.arrow.up") { chooseFile() }
                    .accessibilityIdentifier("chooseBackupFile")
                Button("Use a folder with daily copies", systemImage: "folder.badge.plus") { chooseFolder() }
                    .accessibilityIdentifier("chooseBackupFolder")
                if let problem = store.backupProblem {
                    Label(problem, systemImage: "exclamationmark.icloud").font(.caption).foregroundStyle(.orange)
                }
            }
        } header: { Text("iCloud Drive backup") } footer: {
            Text("Choose where to save backups: go to iCloud Drive, for example a Subvelle folder, and tap Save (or Move). Subvelle keeps “\(BackupPlan.latestFileName)” there up to date after every change. A folder also keeps \(BackupPlan.snapshotsKept) daily copies; choose it and tap Open. To restore, use Import backup. This is a backup, not live sync between devices.")
        }
        .confirmationDialog("Turn off automatic backup? Existing backup files stay where they are.", isPresented: $confirmingStop, titleVisibility: .visible) {
            Button("Turn off", role: .destructive) { store.stopAutoBackup() }
        }
    }
}

struct AboutSubspaceView: View {
    var body: some View {
        List {
            Section {
                Label { Text("Subvelle").font(.title2.bold()) } icon: { Image("SubvelleMark").resizable().scaledToFit().frame(width: 34, height: 34) }
                Text("Clarity for every recurring payment.")
            }
            Section("Tracking, on your terms") {
                Text("Subvelle tracks your subscriptions locally. It does not connect to banks or cancel services. Pausing or canceling a record changes your tracking only.")
                Text("Monthly and weekly averages normalize your current commitments. Calendar totals reflect scheduled charges, while past charts are reconstructed estimates.")
            }
        }.spaceForm().navigationTitle("About").navigationBarTitleDisplayMode(.inline)
    }
}
struct PrivacyDetailsView: View {
    var body: some View {
        List {
            Section("Local by design") {
                Text("Financial records stay in the app’s SwiftData database. No account, advertising SDK, or third-party tracking is used. Device backups may include app data according to your iOS settings.")
            }
            Section("Exchange rates") {
                Text("Subvelle makes two kinds of network request: public central-bank reference rates from Frankfurter, and, only when you tap Check for updates, GitHub’s public list of Subvelle releases. Your subscriptions are never included. Weekends and holidays use the most recent published rates. Unsupported pairs remain visible in their original currency and are excluded from converted totals.")
                if let url = URL(string: "https://frankfurter.dev") { Link("Frankfurter exchange rates", destination: url) }
            }
            Section("Backups") {
                Text("JSON exports contain readable financial data, including archived records. Store and share them carefully. Import is validated before merging and requires confirmation.")
                Text("Automatic backups are written only to the folder you choose. If it is in iCloud Drive, Apple’s iCloud Drive syncs those files under your Apple Account; Subvelle itself does not upload anything.")
            }
            Section("Reminders") {
                Text("Renewal alerts are local notifications. iOS limits the pending queue; Subvelle schedules the earliest 60 reminders within two years and replenishes them when you open the app or edit a plan. Delivery depends on your device’s notification and Focus settings.")
            }
        }.spaceForm().navigationTitle("Data & privacy").navigationBarTitleDisplayMode(.inline)
    }
}
