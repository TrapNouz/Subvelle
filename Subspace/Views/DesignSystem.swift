import SwiftUI
import UIKit
import Observation
import SubspaceCore

/// Colour themes from Settings › Customization. Each has a bright tint for dark mode, a deeper one
/// for light mode (for contrast on white), a button colour, and a second colour for charts.
enum AccentTheme: String, CaseIterable, Identifiable, Sendable {
    case violet, ocean, teal, forest, sunset, rose, ruby, graphite
    var id: String { rawValue }
    var name: String {
        switch self {
        case .violet: "Violet"; case .ocean: "Ocean"; case .teal: "Teal"; case .forest: "Forest"
        case .sunset: "Sunset"; case .rose: "Rose"; case .ruby: "Ruby"; case .graphite: "Graphite"
        }
    }
    /// (dark, light, action) as RGB.
    fileprivate var rgb: (dark: (Double, Double, Double), light: (Double, Double, Double), action: (Double, Double, Double)) {
        switch self {
        case .violet: ((0.69, 0.60, 1), (0.36, 0.23, 0.72), (0.42, 0.28, 0.82))
        case .ocean: ((0.38, 0.68, 1), (0.08, 0.36, 0.78), (0.14, 0.44, 0.90))
        case .teal: ((0.30, 0.86, 0.80), (0.0, 0.45, 0.45), (0.0, 0.53, 0.53))
        case .forest: ((0.42, 0.86, 0.52), (0.09, 0.46, 0.20), (0.13, 0.55, 0.28))
        case .sunset: ((1, 0.66, 0.32), (0.70, 0.32, 0.0), (0.88, 0.44, 0.08))
        case .rose: ((1, 0.58, 0.78), (0.72, 0.13, 0.43), (0.84, 0.24, 0.54))
        case .ruby: ((1, 0.48, 0.48), (0.72, 0.11, 0.14), (0.84, 0.19, 0.21))
        case .graphite: ((0.80, 0.80, 0.85), (0.29, 0.29, 0.33), (0.37, 0.37, 0.42))
        }
    }
    fileprivate static func dynamic(dark: (Double, Double, Double), light: (Double, Double, Double)) -> Color {
        Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
    var accent: Color { Self.dynamic(dark: rgb.dark, light: rgb.light) }
    var action: Color { Color(red: rgb.action.0, green: rgb.action.1, blue: rgb.action.2) }
    var swatch: Color { action }
    /// The second chart colour (past estimates): blue, or violet when the theme itself is blue.
    var secondary: Color {
        self == .ocean ? Self.dynamic(dark: (0.72, 0.62, 1), light: (0.40, 0.26, 0.76))
                       : Self.dynamic(dark: (0.35, 0.65, 1), light: (0.14, 0.37, 0.70))
    }
}

/// Folders on a home screen (the Subvelle design) or the classic tab bar.
enum AppLayout: String, CaseIterable, Identifiable, Sendable {
    case folders, tabs
    var id: String { rawValue }
    var name: String { self == .folders ? "Folders" : "Tabs" }
    var symbol: String { self == .folders ? "square.grid.2x2" : "dock.rectangle" }
}

/// The theme in use. Observable, so every view that reads one of the colours below redraws when
/// the theme changes in Settings.
@Observable final class ThemeState: @unchecked Sendable {
    static let shared = ThemeState()
    var theme: AccentTheme = .violet
}

extension Color {
    static let spaceBackground = Color(red: 0.045, green: 0.045, blue: 0.055)
    static var spaceAction: Color { ThemeState.shared.theme.action }
    static var spaceAccent: Color { ThemeState.shared.theme.accent }
    static var spaceBlue: Color { ThemeState.shared.theme.secondary }
}
extension Color {
    /// The thin edge around cards, tiles and panels: it separates them from the background in both looks.
    static let hairline = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.10) : UIColor(white: 0, alpha: 0.06) })
}
extension EnvironmentValues {
    /// Set inside an open folder, whose narrow panel uses compact titles.
    @Entry var isInFolder = false
}
/// The shared card look: a filled rounded shape with a hairline edge, slightly raised in light mode.
private struct SurfaceStyle: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    let radius: CGFloat
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background { shape.fill(Color(uiColor: .secondarySystemGroupedBackground)).shadow(color: .black.opacity(scheme == .dark ? 0 : 0.05), radius: 8, y: 3) }
            .overlay { shape.strokeBorder(Color.hairline, lineWidth: 1).allowsHitTesting(false) }
    }
}
extension View {
    func surfaceStyle(radius: CGFloat = 22) -> some View { modifier(SurfaceStyle(radius: radius)) }
    /// Forms and lists on the app's own background, so a folder's panel is one colour from edge to edge.
    func spaceForm() -> some View { scrollContentBackground(.hidden).background { SpaceBackground() } }
}
/// The line between rows in a card, starting after the icon.
struct RowDivider: View {
    var inset: CGFloat = 56
    var body: some View { Divider().padding(.leading, inset) }
}
/// A thin rounded bar for a share of a total.
struct ShareBar: View {
    let share: Double
    var color: Color = .spaceAccent
    var body: some View {
        Capsule().fill(Color(uiColor: .tertiarySystemFill)).frame(height: 5)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in Capsule().fill(color).frame(width: max(5, proxy.size.width * min(max(share, 0), 1))) }
            }
            .accessibilityHidden(true)
    }
}
/// "Today", "Tomorrow" or "In 5 days".
func countdown(_ date: Date) -> String {
    let days = daysUntil(date)
    return days == 0 ? "Today" : days == 1 ? "Tomorrow" : "In \(days) days"
}
/// The countdown while a renewal is close, then the date (with the year once it is ambiguous).
func renewalText(_ date: Date) -> String {
    switch daysUntil(date) {
    case 0...7: countdown(date)
    case 8...330: date.formatted(.dateTime.month(.abbreviated).day())
    default: date.formatted(date: .abbreviated, time: .omitted)
    }
}
private func daysUntil(_ date: Date) -> Int {
    let calendar = Calendar.current
    return calendar.dateComponents([.day], from: calendar.startOfDay(for: .now), to: calendar.startOfDay(for: date)).day ?? 0
}
struct SpaceBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        (scheme == .dark ? Color.spaceBackground : Color(uiColor: .systemGroupedBackground))
            .ignoresSafeArea().accessibilityHidden(true)
    }
}
struct Surface<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content.padding(20).frame(maxWidth: .infinity, alignment: .leading).surfaceStyle()
    }
}
extension Color {
    /// A colour from "RRGGBB".
    init(hex: String) {
        let value = UInt32(hex, radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
struct ServiceIcon: View {
    let record: SubscriptionRecord
    var size: CGFloat = 44
    var body: some View { BrandIcon(name: record.name, symbol: record.symbol, size: size) }
}
/// App-icon-style tile for a service: its logo on its brand colour when known (Simple Icons, CC0),
/// a monogram on the brand colour when the brand has no available logo, otherwise the chosen symbol.
struct BrandIcon: View {
    let name: String
    var symbol: String = "creditcard.fill"
    var size: CGFloat = 44
    private var initials: String { String(name.split(separator: " ").prefix(2).compactMap(\.first)).uppercased() }
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
        Group {
            if let brand = BrandCatalog.brand(for: name) {
                let foreground: Color = brand.prefersDarkForeground ? .black : .white
                ZStack {
                    shape.fill(Color(hex: brand.hex))
                    if let logo = brand.logo {
                        Image(logo).renderingMode(.template).resizable().scaledToFit()
                            .foregroundStyle(foreground).padding(size * 0.22)
                    } else {
                        Text(initials).font(.system(size: size * (initials.count > 1 ? 0.34 : 0.44), weight: .bold, design: .rounded))
                            .foregroundStyle(foreground).minimumScaleFactor(0.5).lineLimit(1).padding(.horizontal, size * 0.08)
                    }
                }
                // A neutral edge on every tile; near-black ones get a stronger one to stay visible on dark.
                .overlay { shape.strokeBorder(brand.luminance < 0.03 ? Color.white.opacity(0.18) : Color.hairline, lineWidth: 1) }
            } else {
                ZStack {
                    shape.fill(Color.spaceAccent.opacity(0.14))
                    Image(systemName: UIImage(systemName: symbol) == nil ? "creditcard.fill" : symbol)
                        .font(.system(size: size * 0.42, weight: .medium)).foregroundStyle(Color.spaceAccent)
                }
            }
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
}
/// One subscription: its logo and name with the billing period, and the price with the next renewal.
struct SubscriptionRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let record: SubscriptionRecord
    var date: Date? = nil
    /// Replaces the price, for example with the yearly cost.
    var amount: String? = nil
    /// Replaces the billing period under the name.
    var subtitle: String? = nil
    /// Replaces the renewal under the price.
    var trailing: String? = nil
    private var renewal: Date? { date ?? RecurrenceEngine().nextPayment(record)?.date }
    private var price: String { Money.format(record.amount, currency: record.currency) }
    private var status: String? { record.archived ? "Archived" : record.status == .active ? nil : record.status.rawValue.capitalized }
    var body: some View {
        let detail = trailing ?? renewal.map(renewalText)
        HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: 12) {
            ServiceIcon(record: record).opacity(status == nil ? 1 : 0.55)
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 5) { title; amountText; period; footnote(detail) }
                Spacer(minLength: 0)
            } else {
                VStack(alignment: .leading, spacing: 3) { title; period }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 3) { amountText; footnote(detail) }.layoutPriority(1)
            }
        }
        .padding(.vertical, 8).contentShape(Rectangle())
        .accessibilityElement(children: .ignore).accessibilityLabel(spoken)
    }
    private var title: some View { Text(record.name).font(.body.weight(.semibold)).foregroundStyle(Color.primary).fixedSize(horizontal: false, vertical: true) }
    private var period: some View { Text(subtitle ?? record.interval.label).font(.caption).foregroundStyle(Color.secondary) }
    private var amountText: some View { Text(amount ?? price).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Color.primary)
        .lineLimit(1).minimumScaleFactor(0.5) }
    @ViewBuilder private func footnote(_ detail: String?) -> some View {
        if let status {
            Text(status).font(.caption2.weight(.medium)).foregroundStyle(Color.secondary)
                .padding(.horizontal, 8).padding(.vertical, 2).background(Color(uiColor: .tertiarySystemFill), in: Capsule())
        } else if let detail {
            Text(detail).font(.caption).monospacedDigit().foregroundStyle(Color.secondary)
        }
    }
    private var spoken: String {
        var parts = [record.name, price, record.interval.label]
        if let amount { parts.append([amount, trailing].compactMap { $0 }.joined(separator: " ")) }
        if let status { parts.append(status) }
        else if let renewal { parts.append("Renews \(renewal.formatted(date: .abbreviated, time: .omitted))") }
        return parts.joined(separator: ", ")
    }
}
/// Subscription rows in one card, separated by lines. Tighter than `Surface`: each row has its own padding.
struct RowCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }.padding(.horizontal, 16).padding(.vertical, 6).frame(maxWidth: .infinity).surfaceStyle()
    }
}
/// A warning with an icon, readable text and, when it opens something, a chevron.
struct NoticeLabel: View {
    let text: String
    let symbol: String
    var opens = false
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.subheadline).foregroundStyle(.orange).accessibilityHidden(true)
            Text(text).font(.caption).foregroundStyle(Color.primary).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            if opens { Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Color.secondary).accessibilityHidden(true) }
        }
        .padding(14)
        .background(.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.orange.opacity(0.28), lineWidth: 1) }
        .contentShape(Rectangle())
    }
}
struct SectionTitle: View {
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
struct RateNotice: View {
    @Environment(AppStore.self) private var store
    private var missing: [String] { Set(store.records.filter { !$0.archived && $0.status == .active && store.converted($0) == nil }.map(\.currency)).sorted() }
    var body: some View {
        if !missing.isEmpty {
            NoticeLabel(text: "Partial totals · missing rates for \(missing.joined(separator: ", ")). Refresh in Settings.", symbol: "exclamationmark.triangle")
        } else if store.rates.isStale && store.records.contains(where: { $0.currency != store.currency }) {
            Label("Using cached rates · update in Settings", systemImage: "clock.arrow.circlepath").font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Nudges toward Settings when no backup has completed for a week, or the automatic backup is failing.
struct BackupNotice: View {
    @Environment(AppStore.self) private var store
    @Environment(AppNavigation.self) private var navigation
    var body: some View {
        if !store.records.isEmpty, store.backupProblem != nil || BackupPlan.isOverdue(lastBackup: store.lastBackup) {
            Button { navigation.show(.settings) } label: {
                NoticeLabel(text: store.backupProblem != nil ? "Automatic backup failed · review it in Settings" : "No backup in the last \(BackupPlan.overdueAfterDays) days · set up iCloud Drive backup in Settings", symbol: "exclamationmark.icloud", opens: true)
            }.buttonStyle(.plain).accessibilityIdentifier("backupNotice")
        }
    }
}

/// The four sections, shown as folders on the home screen.
enum AppTab: String, CaseIterable, Identifiable {
    case overview, subscriptions, analytics, settings
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    @MainActor @ViewBuilder var screen: some View {
        switch self {
        case .overview: OverviewView()
        case .subscriptions: SubscriptionsView()
        case .analytics: AnalyticsView()
        case .settings: SettingsView()
        }
    }
    var symbol: String {
        switch self {
        case .overview: "square.grid.2x2.fill"
        case .subscriptions: "rectangle.stack.fill"
        case .analytics: "chart.xyaxis.line"
        case .settings: "gearshape.fill"
        }
    }
}
enum AppSheet: String, Identifiable { case add; var id: String { rawValue } }
@MainActor @Observable final class AppNavigation {
    /// The open folder; nil shows the home screen.
    var openFolder: AppTab?
    /// The selected tab when Settings › Customization uses classic tabs.
    var selectedTab: AppTab = .overview
    var usesTabs = false
    var sheet: AppSheet?
    /// Set by the root view from Reduce Motion: a cross-fade instead of the pop-out spring.
    var reduceMotion = false
    var folderAnimation: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.46, dampingFraction: 0.84) }
    func show(_ tab: AppTab) {
        if usesTabs { selectedTab = tab } else { withAnimation(folderAnimation) { openFolder = tab } }
    }
    func closeFolder() { withAnimation(folderAnimation) { openFolder = nil } }
}
private struct SubscriptionToolbar: ViewModifier {
    @Environment(AppNavigation.self) private var navigation
    @Environment(\.isInFolder) private var isInFolder
    func body(content: Content) -> some View {
        // Large titles follow the window's margins, not the folder's: they would touch its edge.
        content.navigationBarTitleDisplayMode(isInFolder ? .inline : .large).toolbar {
            if navigation.openFolder != nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { navigation.closeFolder() }
                        .labelStyle(.iconOnly).accessibilityIdentifier("closeFolder")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Add subscription", systemImage: "plus") { navigation.sheet = .add }
                    .labelStyle(.iconOnly).accessibilityIdentifier("addSubscription")
            }
        }
    }
}
extension View {
    func subscriptionToolbar() -> some View { modifier(SubscriptionToolbar()) }
}
struct AddSubscriptionButton: View {
    @Environment(AppNavigation.self) private var navigation
    var body: some View {
        Button("Add subscription", systemImage: "plus") { navigation.sheet = .add }
            .buttonStyle(.glassProminent).tint(.spaceAction).controlSize(.large)
            .accessibilityIdentifier("emptyStateAdd")
    }
}
struct SubscriptionEmptyState: View {
    let title: String
    let message: String
    let symbol: String
    var body: some View {
        Surface {
            VStack(alignment: .leading, spacing: 18) {
                Image(systemName: symbol).font(.system(size: 26, weight: .medium)).foregroundStyle(Color.spaceAccent)
                    .frame(width: 56, height: 56).background(Color.spaceAccent.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    Text(message).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                AddSubscriptionButton()
            }.padding(.vertical, 4)
        }.accessibilityIdentifier("subscriptionEmptyState")
    }
}
struct PrivacyFootnote: View {
    var body: some View {
        Label("Private by design. Stored on your iPhone.", systemImage: "lock.shield")
            .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
    }
}
struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var navigation = AppNavigation()
    /// A backup handed to the app by Files or the share sheet, waiting for confirmation.
    @State private var openedBackup: OpenedBackup?
    @State private var tileFrames: [AppTab: CGRect] = [:]
    @State private var rootFrame: CGRect = .zero
    /// Releases to show in "What's new" after an update.
    @State private var whatsNew: [ReleaseNote] = []
    var body: some View {
        @Bindable var store = store
        @Bindable var navigation = navigation
        Group {
            if store.layout == .tabs {
                TabView(selection: $navigation.selectedTab) {
                    ForEach(AppTab.allCases) { tab in
                        Tab(tab.title, systemImage: tab.symbol, value: tab) { tab.screen }
                    }
                }
                .accessibilityIdentifier("classicTabs")
            } else {
                folders
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { rootFrame = $0 }
        .tint(.spaceAccent)
        .sheet(item: $navigation.sheet) { _ in PresetPicker() }
        .environment(navigation)
        .sensoryFeedback(.selection, trigger: navigation.openFolder)
        .onAppear { navigation.reduceMotion = reduceMotion; navigation.usesTabs = store.layout == .tabs }
        .onChange(of: store.layout) { _, layout in
            // Keep the same screen open when switching between folders and tabs.
            if layout == .tabs { navigation.selectedTab = navigation.openFolder ?? .settings; navigation.openFolder = nil }
            else { navigation.openFolder = nil }
            navigation.usesTabs = layout == .tabs
        }
        .onChange(of: reduceMotion) { _, value in navigation.reduceMotion = value }
        .transaction { if reduceMotion { $0.animation = nil; $0.disablesAnimations = true } }
        .alert("Subvelle", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) { Button("OK") { store.error = nil } } message: { Text(store.error ?? "") }
        .task {
            var installed = UpdateService.installedVersion
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-ui-testing") { installed = UITestSupport.installedVersion }
            #endif
            whatsNew = store.whatsNewOnLaunch(installed: installed)
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-ui-testing") { return }
            #endif
            if store.rates.isStale { await store.refreshRates(silent: true) }
            store.scheduleNotifications()
            await store.backUpIfDue()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refreshDerived(); store.scheduleNotifications(); Task { await store.backUpIfDue() } }
            else if phase == .background { store.finishPendingBackup() }
        }
        // "Share → Subvelle" or "Open in Subvelle" from Files, Mail, Messages and other apps.
        .onOpenURL { url in
            guard url.isFileURL else { return }
            Task {
                do {
                    let (data, count) = try await Task.detached(priority: .userInitiated) { try AppStore.readBackupFile(at: url) }.value
                    navigation.sheet = nil
                    openedBackup = OpenedBackup(data: data, count: count)
                } catch { store.error = error.localizedDescription }
            }
        }
        // On its own view so it never competes with the Add sheet.
        .background {
            Color.clear.sheet(isPresented: Binding(get: { !whatsNew.isEmpty }, set: { if !$0 { whatsNew = [] } })) {
                WhatsNewView(releases: whatsNew, afterUpdate: true).environment(store)
            }
        }
        // On its own view so it never competes with the error alert above.
        .background {
            Color.clear.alert("Import \(openedBackup?.count ?? 0) subscriptions?", isPresented: Binding(get: { openedBackup != nil }, set: { if !$0 { openedBackup = nil } })) {
                Button("Merge backup") {
                    guard let backup = openedBackup else { return }
                    openedBackup = nil
                    do { _ = try store.importBackup(backup.data); navigation.show(.subscriptions) }
                    catch { store.error = error.localizedDescription }
                }
                Button("Cancel", role: .cancel) { openedBackup = nil }
            } message: { Text("From a Subvelle backup file. Matching subscriptions will be replaced and others kept.") }
        }
    }
}

extension RootView {
    /// The folder home screen, with the open folder popping out over the blurred home screen.
    @ViewBuilder fileprivate var folders: some View {
        ZStack {
            HomeView(tileFrames: $tileFrames)
                .scaleEffect(navigation.openFolder == nil || reduceMotion ? 1 : 0.94)
                .allowsHitTesting(navigation.openFolder == nil)
                .accessibilityHidden(navigation.openFolder != nil)
            if let tab = navigation.openFolder {
                // The home screen stays visible behind the open folder, blurred by a system material
                // (which becomes opaque with Reduce Transparency). Tapping it closes the folder.
                Rectangle().fill(.ultraThinMaterial)
                    .overlay(Color.black.opacity(0.12))
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { navigation.closeFolder() }
                    .accessibilityHidden(true)
                    .transition(.opacity)
                    .zIndex(1)
                FolderPanel(tab: tab)
                    .id(tab)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.22, anchor: anchor(for: tab)).combined(with: .opacity))
                    .zIndex(2)
            }
        }
    }
    /// The open folder grows out of its tile: the scale anchor is the tile's centre on screen.
    fileprivate func anchor(for tab: AppTab) -> UnitPoint {
        guard let tile = tileFrames[tab], rootFrame.width > 0, rootFrame.height > 0 else { return .center }
        return UnitPoint(x: (tile.midX - rootFrame.minX) / rootFrame.width, y: (tile.midY - rootFrame.minY) / rootFrame.height)
    }
}

struct OpenedBackup: Equatable {
    let data: Data
    let count: Int
}
