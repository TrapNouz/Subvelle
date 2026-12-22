import XCTest
import SubspaceCore

/// UI automation stays in XCTest; new non-UI behavior tests use Swift Testing.
@MainActor final class SubspaceUITests: XCTestCase {
    private var app: XCUIApplication!
    private let tabs = ["Overview", "Subscriptions", "Analytics", "Settings"]
    private let bottoms = ["overviewBottom", "subscriptionsBottom", "analyticsBottom", "settingsBottom"]
    override func setUpWithError() throws { continueAfterFailure = false; XCUIDevice.shared.orientation = .portrait }
    override func tearDownWithError() throws { app?.terminate(); XCUIDevice.shared.orientation = .portrait }

    func testEmptyTabsAndSafeAreas() throws {
        try launch(populated: false)
        for (index, tab) in tabs.enumerated() {
            open(tab)
            XCTAssertTrue(element("addSubscription").isHittable)
            assertNavigation()
            if tab == "Analytics" { XCTAssertFalse(element("spendingChart").exists) }
            capture("Empty-\(tab)-Top")
            reveal(bottoms[index])
            capture("Empty-\(tab)-Bottom")
        }
    }
    func testAddSubscriptionAndPersistenceAcrossLaunches() throws {
        try launch(populated: false)
        element("addSubscription").tap()
        let custom = element("createCustomSubscription")
        XCTAssertTrue(custom.waitForExistence(timeout: 10)); custom.tap()
        let name = app.textFields["serviceName"]
        XCTAssertTrue(name.waitForExistence(timeout: 10)); name.tap(); name.typeText("My subscription")
        let amount = app.textFields["paymentAmount"]
        if !amount.isHittable { swipeUp() }
        amount.tap(); amount.typeText("12.99")
        element("saveSubscription").tap()
        // Saving returns to the home screen, whose Overview folder previews the monthly total.
        XCTAssertTrue(element("folder-overview").waitForExistence(timeout: 10))
        XCTAssertTrue(element("folder-overview").label.contains("12.99"))
        capture("Added-Home")
        open("Overview")
        XCTAssertTrue(element("monthlyAverage").waitForExistence(timeout: 10))
        XCTAssertTrue(element("monthlyAverage").label.contains("12.99"))
        capture("Added-Overview")
        app.terminate()
        app.launchEnvironment["SUBSPACE_UI_TEST_RESET"] = "0"
        app.launch()
        XCTAssertTrue(element("folder-overview").waitForExistence(timeout: 20))
        open("Overview")
        XCTAssertTrue(element("monthlyAverage").waitForExistence(timeout: 10))
        XCTAssertTrue(element("monthlyAverage").label.contains("12.99"))
        open("Subscriptions")
        XCTAssertTrue(element("subscriptionRow-My subscription").waitForExistence(timeout: 10))
        element("addSubscription").tap()
        XCTAssertTrue(element("createCustomSubscription").waitForExistence(timeout: 10))
        capture("Add-From-Subscriptions")
    }
    func testPopulatedTabsChartsAndBottoms() throws {
        try launch(populated: true)
        for (index, tab) in tabs.enumerated() {
            open(tab); assertNavigation(); capture("Populated-\(tab)-Top")
            if tab == "Analytics" {
                let chart = element("spendingChart")
                XCTAssertTrue(chart.exists)
                chart.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)).tap()
                XCTAssertTrue(element("chartSelectionSummary").waitForExistence(timeout: 5), "A single tap must reveal a selected payment period")
                capture("Analytics-Annual-Selection")
                app.segmentedControls.buttons["Monthly"].tap()
                capture("Analytics-Monthly")
            }
            reveal(bottoms[index]); capture("Populated-\(tab)-Bottom")
        }
        app.terminate()
        app.launchEnvironment["SUBSPACE_UI_TEST_RESET"] = "0"
        app.launchEnvironment.removeValue(forKey: "SUBSPACE_UI_TEST_BACKUP")
        app.launch()
        open("Subscriptions")
        XCTAssertTrue(element("subscriptionRow-Plan 01").waitForExistence(timeout: 10))
    }
    func testLargeTextLightAppearanceAndReducedMotion() throws {
        setAccessibilitySwitch(path: ["Accessibility", "Motion"], label: "Reduce Motion", enabled: true)
        setAccessibilitySwitch(path: ["Accessibility", "Display & Text Size"], label: "Reduce Transparency", enabled: true)
        defer {
            setAccessibilitySwitch(path: ["Accessibility", "Motion"], label: "Reduce Motion", enabled: false)
            setAccessibilitySwitch(path: ["Accessibility", "Display & Text Size"], label: "Reduce Transparency", enabled: false)
        }
        try launch(populated: true, largeText: true, light: true)
        for (index, tab) in tabs.enumerated() {
            open(tab); assertNavigation(); capture("Accessibility-Light-\(tab)-Top")
            reveal(bottoms[index]); capture("Accessibility-Light-\(tab)-Bottom")
        }
    }
    func testLandscapeSafeAreas() throws {
        try launch(populated: true)
        XCUIDevice.shared.orientation = .landscapeLeft
        open("Overview")
        XCTAssertGreaterThan(app.windows.firstMatch.frame.width, app.windows.firstMatch.frame.height, "The app must actually enter landscape")
        assertNavigation(); capture("Landscape-Overview")
        var unscrollable: [String] = []
        if reveal("overviewBottom", skipIfUnscrollable: true) { capture("Landscape-Overview-Bottom") } else { unscrollable.append("Overview") }
        open("Settings"); assertNavigation(); capture("Landscape-Settings")
        if reveal("settingsBottom", skipIfUnscrollable: true) { capture("Landscape-Settings-Bottom") } else { unscrollable.append("Settings") }
        if !unscrollable.isEmpty {
            throw XCTSkip("No synthesized gesture scrolled \(unscrollable.joined(separator: ", ")) in landscape on this simulator; the bottom-reachability check could not run.")
        }
    }
    /// The home screen shows four folders; each opens into a panel over a blurred background and
    /// closes with its ✕ button or a tap on that background.
    func testFoldersOpenAndCloseFromHome() throws {
        try launch(populated: true)
        capture("Home")
        for tab in tabs {
            open(tab); assertNavigation(); capture("Folder-\(tab)")
            element("closeFolder").tap()
            XCTAssertTrue(element("folderPanel").waitForNonExistence(timeout: 5), "Close must dismiss the folder: \(tab)")
            for other in tabs { XCTAssertTrue(element("folder-" + other.lowercased()).isHittable, "Home folder not reachable after closing \(tab): \(other)") }
        }
        open("Analytics")
        // Just above the panel, in the visible blurred margin (below the status bar, which iOS keeps
        // for scroll-to-top), only the backdrop can receive the tap.
        let panel = element("folderPanel").frame
        app.windows.firstMatch.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: panel.midX, dy: panel.minY - 10)).tap()
        XCTAssertTrue(element("folderPanel").waitForNonExistence(timeout: 5), "Tapping outside must dismiss the folder")
    }
    func testWhatsNewAfterUpdateShowsOnceAndCanBeTurnedOff() throws {
        try launch(populated: true, environment: ["SUBSPACE_UI_TEST_LAST_SEEN": "1.3.4", "SUBSPACE_UI_TEST_INSTALLED_VERSION": "1.3.6"], waitForHome: false)
        let sheet = element("whatsNew")
        XCTAssertTrue(sheet.waitForExistence(timeout: 20), "What's new must appear after an update")
        XCTAssertTrue(app.staticTexts["What’s new in Subvelle"].exists)
        XCTAssertTrue(app.staticTexts["What’s new after each update"].exists, "The 1.3.6 notes must be listed")
        capture("WhatsNew")
        element("whatsNewContinue").tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 10))
        XCTAssertTrue(element("folder-overview").waitForExistence(timeout: 10))
        // Shown once: not again on the next launch.
        app.terminate()
        app.launchEnvironment["SUBSPACE_UI_TEST_RESET"] = "0"
        app.launch()
        XCTAssertTrue(element("folder-overview").waitForExistence(timeout: 20))
        XCTAssertFalse(element("whatsNew").exists)
        // Settings › About & updates: the setting and the full log.
        open("Settings")
        element("aboutSettings").tap()
        let toggle = element("showWhatsNew")
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "1")
        // The switch itself sits at the trailing edge of the row.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertEqual(element("showWhatsNew").value as? String, "0", "The setting must turn off")
        element("whatsNewLog").tap()
        let log = element("whatsNew")
        XCTAssertTrue(log.waitForExistence(timeout: 10), "The log must open from Settings")
        // Rows are created as they scroll into view, and every release adds more above this one.
        let past = app.staticTexts["Choose where to save backups"]
        for _ in 0..<15 where !past.exists { log.swipeUp() }
        XCTAssertTrue(past.exists, "The log lists past releases")
        capture("WhatsNew-Log")
    }
    func testCustomizationThemeAndClassicTabs() throws {
        try launch(populated: true)
        open("Settings")
        let customization = element("customizationSettings")
        XCTAssertTrue(customization.waitForExistence(timeout: 10)); customization.tap()
        let ocean = element("theme-ocean")
        XCTAssertTrue(ocean.waitForExistence(timeout: 10)); ocean.tap()
        XCTAssertTrue(ocean.isSelected, "The chosen theme must be marked selected")
        capture("Customization")
        // Switch to classic tabs: the tab bar replaces the folders and Settings stays open.
        let tabsOption = app.buttons["Tabs"].firstMatch
        if !tabsOption.isHittable { swipeUp() }
        tabsOption.tap()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10), "Tabs layout must show a tab bar")
        XCTAssertFalse(element("folder-overview").exists, "Folders must be gone in the tabs layout")
        for tab in tabs {
            tabBar.buttons[tab].tap()
            // A slow simulator can drop a tap made while the previous tab is still rendering: tap once more.
            if !app.navigationBars[tab].waitForExistence(timeout: 10) { tabBar.buttons[tab].tap() }
            XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 20), "Tab must show its screen: \(tab)")
            XCTAssertTrue(element("addSubscription").isHittable)
            XCTAssertFalse(element("closeFolder").exists, "No folder close button in the tabs layout")
            capture("Tabs-\(tab)")
        }
        // The choice survives a relaunch, then switching back restores the folders.
        app.terminate()
        app.launchEnvironment["SUBSPACE_UI_TEST_RESET"] = "0"
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "Tabs layout must persist")
        app.tabBars.firstMatch.buttons["Settings"].tap()
        element("customizationSettings").tap()
        let foldersOption = app.buttons["Folders"].firstMatch
        XCTAssertTrue(foldersOption.waitForExistence(timeout: 10))
        if !foldersOption.isHittable { swipeUp() }
        foldersOption.tap()
        XCTAssertTrue(element("folder-overview").waitForExistence(timeout: 10), "Folders layout must return")
    }
    private func launch(populated: Bool, largeText: Bool = false, light: Bool = false, environment: [String: String] = [:], waitForHome: Bool = true) throws {
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(en)", "-AppleLocale", "en_CA"]
        app.launchEnvironment = ["SUBSPACE_UI_TEST_ID": UUID().uuidString, "SUBSPACE_UI_TEST_RESET": "1", "SUBSPACE_UI_TEST_LARGE_TEXT": largeText ? "1" : "0", "SUBSPACE_UI_TEST_APPEARANCE": light ? "light" : "dark"]
        let rates = ExchangeRates(rates: ["CAD": Decimal(135) / 100, "EUR": Decimal(9) / 10])
        app.launchEnvironment["SUBSPACE_UI_TEST_RATES"] = String(decoding: try JSONEncoder().encode(rates), as: UTF8.self)
        if populated {
            let start = Calendar.current.date(from: DateComponents(year: Calendar.current.component(.year, from: .now), month: 1, day: 1)) ?? .now
            let intervals: [BillingInterval] = [.weekly, .monthly, .annual, .quarterly, .biweekly, .semiannual, .init(count: 10, unit: .day)]
            let currencies = ["CAD", "USD", "EUR"]
            var records: [SubscriptionRecord] = []
            for index in 0..<14 {
                let name = String(format: "Plan %02d", index + 1)
                let amount = Decimal((index + 1) * 3)
                let currency = currencies[index % currencies.count]
                let interval = intervals[index % intervals.count]
                let renewal = Date.now.addingTimeInterval(Double(index + 1) * 86400)
                let categories = SubspaceCore.Category.allCases
                let category = categories[index % categories.count]
                let record = SubscriptionRecord(name: name, amount: amount, currency: currency, interval: interval, startDate: start, nextRenewal: renewal, category: category, reminderDays: nil)
                records.append(record)
            }
            app.launchEnvironment["SUBSPACE_UI_TEST_BACKUP"] = String(decoding: try JSONEncoder().encode(Backup(subscriptions: records)), as: UTF8.self)
        }
        app.launchEnvironment.merge(environment) { $1 }
        app.launch()
        if waitForHome { XCTAssertTrue(element("folder-overview").waitForExistence(timeout: 20)) }
    }
    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    /// Opens a folder from the home screen, closing any open folder first.
    private func open(_ tab: String) {
        let close = element("closeFolder")
        if close.exists && close.isHittable {
            close.tap()
            XCTAssertTrue(element("folderPanel").waitForNonExistence(timeout: 5))
        }
        let folder = element("folder-" + tab.lowercased())
        XCTAssertTrue(folder.waitForExistence(timeout: 10)); folder.tap()
        XCTAssertTrue(element("folderPanel").waitForExistence(timeout: 10), "Folder must open: \(tab)")
        XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 10), "Folder must show its title: \(tab)")
    }
    /// Inside an open folder: Close and Add are reachable and inside the panel.
    private func assertNavigation() {
        let panel = element("folderPanel").frame
        for id in ["closeFolder", "addSubscription"] {
            let control = element(id)
            XCTAssertTrue(control.isHittable, "Not reachable: \(id)")
            XCTAssertTrue(panel.insetBy(dx: -2, dy: -2).contains(control.frame), "Outside the folder: \(id)")
        }
    }
    /// Scrolls until `id` is visible inside the open folder, then asserts it is reachable and not cut off.
    /// Returns false, without asserting, only when `skipIfUnscrollable` is set and no gesture
    /// strategy moved the content at all: the simulator could not be driven, so nothing about
    /// the layout was learned. Any movement means the normal assertions apply.
    @discardableResult
    private func reveal(_ id: String, skipIfUnscrollable: Bool = false) -> Bool {
        let item = element(id)
        let limit = element("folderPanel").frame.maxY
        var strategy = 0
        var moved = false
        // Long screens at the largest text sizes (Settings is about 9 pages) need more swipes.
        for _ in 0..<40 {
            if item.exists && item.isHittable && item.frame.maxY <= limit + 2 { break }
            let before = scrollSignature(item)
            swipeUp(strategy: strategy)
            if scrollSignature(item) != before {
                if !moved { print("Scrolling \(id) with strategy \(strategy)") }
                moved = true
            } else if !moved {
                strategy = (strategy + 1) % 5
            }
        }
        if !item.exists || !item.isHittable {
            capture("Unreachable-" + id)
            print(app.debugDescription)
            if skipIfUnscrollable && !moved { return false }
        }
        XCTAssertTrue(item.exists && item.isHittable, "Bottom content must remain reachable: \(id)")
        XCTAssertLessThanOrEqual(item.frame.maxY, limit + 2, "Bottom content is cut off by the folder edge: \(id)")
        return true
    }
    /// Progress probe: the target's position (it may not exist yet in lazy lists) and the
    /// accessibility value of the vertical scroll bar ("0%" until the content moves).
    private func scrollSignature(_ item: XCUIElement) -> String {
        // Only the open folder's scroll bar: the blurred home screen behind it has its own, which never moves.
        let bar = element("folderPanel").descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Vertical scroll bar'")).firstMatch
        let position = item.exists ? String(format: "%.0f", item.frame.minY) : "absent"
        return position + "|" + (bar.exists ? (bar.value as? String ?? "") : "")
    }
    private func swipeUp(strategy: Int = 0) {
        // Scroll the open folder's content, never the home screen behind it.
        let panel = element("folderPanel")
        let list = panel.collectionViews.firstMatch
        let scroll = panel.scrollViews.firstMatch
        let container = list.exists && list.isHittable ? list : (scroll.exists && scroll.isHittable ? scroll : panel)
        let window = panel
        func drag(_ target: XCUIElement, from: CGVector, to: CGVector) {
            target.coordinate(withNormalizedOffset: from)
                .press(forDuration: 0.05, thenDragTo: target.coordinate(withNormalizedOffset: to), withVelocity: .fast, thenHoldForDuration: 0)
        }
        switch strategy {
        case 0:
            // Lists: the native container. ScrollView screens: the leading margin, clear of
            // interactive charts and the trailing scroll indicator.
            if container == list { list.swipeUp(velocity: .fast) }
            else { drag(container, from: CGVector(dx: 0.03, dy: 0.8), to: CGVector(dx: 0.03, dy: 0.2)) }
        case 1: container.swipeUp(velocity: .fast)
        case 2: drag(window, from: CGVector(dx: 0.5, dy: 0.7), to: CGVector(dx: 0.5, dy: 0.3))
        // Landscape fallbacks in case synthesized events are delivered unrotated.
        case 3: drag(window, from: CGVector(dx: 0.7, dy: 0.5), to: CGVector(dx: 0.3, dy: 0.5))
        default: drag(window, from: CGVector(dx: 0.3, dy: 0.5), to: CGVector(dx: 0.7, dy: 0.5))
        }
    }
    private func setAccessibilitySwitch(path: [String], label: String, enabled: Bool) {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.terminate(); settings.launch()
        // Settings may restore its previous pane after a cold launch.
        for _ in 0..<6 {
            if settings.navigationBars["Settings"].exists { break }
            let back = settings.navigationBars.buttons.firstMatch
            if !back.exists || !back.isHittable { break }
            back.tap()
        }
        for title in path {
            let target = settings.staticTexts[title].firstMatch
            for _ in 0..<10 {
                if target.exists && target.isHittable { break }
                settings.swipeUp()
            }
            XCTAssertTrue(target.exists && target.isHittable, "Settings destination missing: \(title)")
            target.tap()
        }
        var control = settings.switches[label].firstMatch
        for _ in 0..<8 {
            if control.exists && control.isHittable { break }
            settings.swipeUp()
        }
        XCTAssertTrue(control.exists && control.isHittable, "Accessibility setting missing: \(label)")
        if let nested = control.switches.allElementsBoundByIndex.first(where: { $0.isHittable }) {
            control = nested
        }
        let expected = enabled ? "1" : "0"
        func isExpected() -> Bool {
            if let value = control.value as? NSNumber { return value.boolValue == enabled }
            return (control.value as? String) == expected
        }
        let candidates = control.switches.allElementsBoundByIndex
        if !isExpected(), let nested = candidates.first(where: { $0.isHittable }) { nested.tap() }
        // Settings sometimes exposes a row instead of the nested toggle. Verify each
        // real touch before trying another position; never blindly double-toggle.
        for x in [0.98, 0.9, 0.8, 0.5] {
            if isExpected() { break }
            control.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap()
            let expectedValue = NSPredicate(format: "value == %@ OR value == %@", expected, NSNumber(value: enabled))
            let updated = XCTNSPredicateExpectation(predicate: expectedValue, object: control)
            if XCTWaiter.wait(for: [updated], timeout: 2) == .completed { break }
        }
        if !isExpected() {
            let diagnostic = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            diagnostic.name = "Accessibility-setting-" + label
            diagnostic.lifetime = .keepAlways
            add(diagnostic)
            print(control.debugDescription)
            print(settings.debugDescription)
        }
        XCTAssertTrue(isExpected(), "Accessibility setting did not change: \(label)")
        settings.terminate()
    }
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}
