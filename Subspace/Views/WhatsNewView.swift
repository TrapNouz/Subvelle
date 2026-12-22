import SwiftUI
import SubspaceCore

/// The update log: shown once after an update (`afterUpdate`) and from Settings › About & updates.
struct WhatsNewView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let releases: [ReleaseNote]
    var afterUpdate = false
    var body: some View {
        if afterUpdate { NavigationStack { content }.tint(.spaceAccent) } else { content }
    }
    private var content: some View {
        @Bindable var store = store
        return List {
                if afterUpdate {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Image("SubvelleMark").resizable().scaledToFit().frame(width: 52, height: 52).accessibilityHidden(true)
                            Text("What’s new in Subvelle").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                            Text("Version \(releases.first?.version ?? UpdateService.installedVersion)").foregroundStyle(.secondary)
                        }.padding(.vertical, 8)
                    }.listRowBackground(Color.clear)
                }
                ForEach(releases) { release in
                    Section {
                        ForEach(release.items, id: \.self) { item in
                            HStack(alignment: .top, spacing: 14) {
                                Image(systemName: item.symbol).font(.title3).foregroundStyle(Color.spaceAccent)
                                    .frame(width: 30).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title).font(.headline)
                                    Text(item.detail).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(.vertical, 4)
                            .accessibilityElement(children: .combine)
                        }
                    } header: { Text("Version \(release.version) · \(Self.displayDate(release.date))") }
                }
                if afterUpdate {
                    Section {
                        Toggle("Show after updates", isOn: $store.showWhatsNew).accessibilityIdentifier("showWhatsNewToggle")
                    } footer: { Text("You can change this and read past updates in Settings › About & updates.") }
                }
            }
            .spaceForm()
            .accessibilityIdentifier("whatsNew")
            .navigationTitle(afterUpdate ? "" : "What’s new")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if afterUpdate {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Continue") { dismiss() }.accessibilityIdentifier("whatsNewContinue")
                    }
                }
            }
    }
    /// "2026-11-30" → "Nov 30, 2026" in the user's locale.
    static func displayDate(_ iso: String) -> String {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, let date = Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return iso }
        return date.formatted(date: .abbreviated, time: .omitted)
    }
}
