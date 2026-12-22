package app.subspace

import android.content.Context
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.click
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import app.subspace.BuildConfig
import app.subspace.core.BillingInterval
import app.subspace.core.BillingUnit
import app.subspace.core.Category
import app.subspace.core.SubscriptionRecord
import app.subspace.data.SubscriptionStore
import app.subspace.ui.MainActivity
import app.subspace.core.ReleaseNotes
import org.junit.Assert.assertEquals
import org.junit.After
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File
import java.math.BigDecimal
import java.time.LocalDate
import java.time.ZoneId

@RunWith(AndroidJUnit4::class)
class AppFlowTest {
    @get:Rule val compose = createEmptyComposeRule()
    private val context: Context get() = InstrumentationRegistry.getInstrumentation().targetContext
    private var scenario: ActivityScenario<MainActivity>? = null

    @Before fun reset() {
        File(context.filesDir, SubscriptionStore.FILE_NAME).delete()
        File(context.filesDir, SubscriptionStore.UNREADABLE_NAME).delete()
        // No "What's new" in tests unless a test asks for it.
        context.getSharedPreferences("settings", Context.MODE_PRIVATE).edit().clear().putString("lastSeenVersion", BuildConfig.VERSION_NAME).commit()
    }
    @After fun close() { scenario?.close() }
    /** Launches and waits for the subscriptions to load (it happens off the main thread). */
    private fun shell(command: String): String =
        android.os.ParcelFileDescriptor.AutoCloseInputStream(InstrumentationRegistry.getInstrumentation().uiAutomation.executeShellCommand(command)).use { it.readBytes().decodeToString() }

    /** Opens a home-screen folder (closing an open one first) and waits for its panel. */
    private fun openFolder(name: String) {
        if (compose.onAllNodesWithTag("closeFolder").fetchSemanticsNodes().isNotEmpty()) {
            compose.onNodeWithTag("closeFolder").performClick()
            compose.waitUntil(5_000) { compose.onAllNodesWithTag("folderPanel").fetchSemanticsNodes().isEmpty() }
        }
        compose.onNodeWithTag("folder-$name").performClick()
        compose.waitUntil(5_000) { compose.onAllNodesWithTag("folderPanel").fetchSemanticsNodes().isNotEmpty() }
    }

    private fun launch(readyTag: String = "folder-overview") {
        scenario = ActivityScenario.launch(MainActivity::class.java)
        compose.waitUntil(15_000) { compose.onAllNodesWithTag(readyTag).fetchSemanticsNodes().isNotEmpty() }
    }

    @Test fun addSubscriptionFromPresetAndSeeTotals() {
        launch()
        compose.onNodeWithTag("addSubscription").performClick()
        compose.onNodeWithTag("presetSearch").performTextInput("Netflix")
        compose.onNodeWithTag("preset-Netflix").performClick()
        compose.onNodeWithTag("paymentAmount").performTextInput("12.99")
        compose.onNodeWithTag("saveSubscription").performClick()
        compose.waitForIdle()
        compose.onNodeWithTag("folder-overview").assert(hasText("12.99", substring = true))
        openFolder("overview")
        compose.onNodeWithTag("monthlyAverage").assertIsDisplayed()
        compose.onNodeWithTag("monthlyAverage").assert(hasText("12.99", substring = true))
        openFolder("subscriptions")
        compose.onNodeWithTag("row-Netflix").assertIsDisplayed()
    }

    @Test fun editorRejectsInvalidAmount() {
        launch()
        compose.onNodeWithTag("addSubscription").performClick()
        compose.onNodeWithTag("createCustom").performClick()
        compose.onNodeWithTag("serviceName").performTextInput("Custom plan")
        compose.onNodeWithTag("paymentAmount").performTextInput("12.99 CAD")
        compose.onNodeWithTag("saveSubscription").performClick()
        compose.onNodeWithTag("validation").assertIsDisplayed().assert(hasText("Enter a valid payment amount."))
    }

    /** Each folder opens from its tile and closes with ✕, Back, or a tap on the blurred backdrop. */
    @Test fun foldersOpenAndCloseFromHome() {
        launch()
        listOf("overview", "subscriptions", "analytics", "settings").forEach { name ->
            openFolder(name)
            compose.onNodeWithTag("folderAddSubscription").assertIsDisplayed()
            compose.onNodeWithTag("closeFolder").performClick()
            compose.waitUntil(5_000) { compose.onAllNodesWithTag("folderPanel").fetchSemanticsNodes().isEmpty() }
            compose.onNodeWithTag("folder-$name").assertIsDisplayed()
        }
        openFolder("analytics")
        scenario?.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        compose.waitUntil(5_000) { compose.onAllNodesWithTag("folderPanel").fetchSemanticsNodes().isEmpty() }
        openFolder("settings")
        compose.onNodeWithTag("folderBackdrop").performTouchInput { click(androidx.compose.ui.geometry.Offset(centerX, 4f)) }
        compose.waitUntil(5_000) { compose.onAllNodesWithTag("folderPanel").fetchSemanticsNodes().isEmpty() }
    }

    /** "Open with Subvelle" / "Share → Subvelle": a backup file handed to the app asks, then imports. */
    @Test fun whatsNewAfterUpdateShowsOnceAndCanBeTurnedOff() {
        context.getSharedPreferences("settings", Context.MODE_PRIVATE).edit().putString("lastSeenVersion", "0.0.1").commit()
        val notes = ReleaseNotes.decode(context.assets.open("release-notes.json").use { it.readBytes().decodeToString() })
        val expected = notes.toShow("0.0.1", BuildConfig.VERSION_NAME, hasExistingData = true, enabled = true)
        if (expected.isEmpty()) {
            // A local build numbered below every logged release: nothing to show.
            launch()
            compose.onNodeWithTag("whatsNew").assertDoesNotExist()
        } else {
            launch(readyTag = "whatsNew")
            compose.onNodeWithText(expected.first().items.first().title).assertIsDisplayed()
            compose.onNodeWithTag("whatsNewContinue").performClick()
            compose.waitUntil(5_000) { compose.onAllNodesWithTag("whatsNew").fetchSemanticsNodes().isEmpty() }
        }
        // Shown once: the version is remembered.
        compose.waitUntil(5_000) { compose.onAllNodesWithTag("folder-overview").fetchSemanticsNodes().isNotEmpty() }
        assertEquals(app.subspace.core.AppVersion.normalized(BuildConfig.VERSION_NAME),
            context.getSharedPreferences("settings", Context.MODE_PRIVATE).getString("lastSeenVersion", null))
        // Settings › About & updates: turn it off, and read the full log.
        openFolder("settings")
        compose.onNodeWithTag("settingsScroll").performScrollToNode(hasTestTag("settingsPage-about"))
        compose.onNodeWithTag("settingsPage-about").performClick()
        compose.onNodeWithTag("settingsScroll").performScrollToNode(hasTestTag("showWhatsNew"))
        compose.onNodeWithTag("showWhatsNew").performClick()
        compose.waitUntil(5_000) { !context.getSharedPreferences("settings", Context.MODE_PRIVATE).getBoolean("showWhatsNew", true) }
        compose.onNodeWithText("What’s new").performClick()
        compose.onNodeWithTag("whatsNewLog").assertExists()
        compose.onNodeWithText(notes.newestFirst.first().items.first().title).assertExists()
    }
    @Test fun customizationThemeAndClassicTabs() {
        launch()
        openFolder("settings")
        compose.onNodeWithTag("settingsPage-customization").performClick()
        compose.onNodeWithTag("theme-ocean").performClick()
        compose.onNodeWithTag("settingsPage-customization").assertDoesNotExist()
        compose.waitUntil(5_000) {
            context.getSharedPreferences("settings", Context.MODE_PRIVATE).getString("accentTheme", null) == "ocean"
        }
        compose.onNodeWithTag("settingsScroll").performScrollToNode(hasTestTag("layout-tabs"))
        compose.onNodeWithTag("layout-tabs").performClick()
        // The tab bar replaces the folders and Settings stays selected.
        compose.waitUntil(5_000) { compose.onAllNodesWithTag("classicTabs").fetchSemanticsNodes().isNotEmpty() }
        compose.onNodeWithTag("folder-overview").assertDoesNotExist()
        compose.onNodeWithTag("tabTitle").assert(hasText("Settings"))
        for (tab in listOf("overview", "subscriptions", "analytics", "settings")) {
            compose.onNodeWithTag("tab-$tab").performClick()
            compose.onNodeWithTag("tabTitle").assert(hasText(tab.replaceFirstChar { it.uppercase() }))
        }
        compose.onNodeWithTag("tabAddSubscription").assertIsDisplayed()
        // Back to folders from the tab layout.
        compose.onNodeWithTag("settingsPage-customization").performClick()
        compose.onNodeWithTag("settingsScroll").performScrollToNode(hasTestTag("layout-folders"))
        compose.onNodeWithTag("layout-folders").performClick()
        compose.waitUntil(5_000) { compose.onAllNodesWithTag("folderPanel").fetchSemanticsNodes().isNotEmpty() }
        compose.onNodeWithTag("closeFolder").performClick()
        compose.waitUntil(5_000) { compose.onAllNodesWithTag("folder-overview").fetchSemanticsNodes().isNotEmpty() }
    }
    @Test fun openingBackupFileFromAnotherAppImportsIt() {
        val record = SubscriptionRecord(name = "Shared plan", amount = BigDecimal("4.99"), reminderDays = 3)
        val file = File(context.cacheDir, "Subvelle Backup.json")
        file.writeText(app.subspace.core.AppJson.encodeToString(app.subspace.core.Backup.serializer(), app.subspace.core.Backup(subscriptions = listOf(record))))
        val intent = android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.fromFile(file)).setClass(context, MainActivity::class.java)
        scenario = ActivityScenario.launch(intent)
        compose.waitUntil(15_000) { compose.onAllNodesWithText("Import 1 subscriptions?").fetchSemanticsNodes().isNotEmpty() }
        compose.onNodeWithText("Merge backup").performClick()
        compose.onNodeWithTag("row-Shared plan").assertIsDisplayed()
    }

    /** An unreadable data file is set aside, and an incomplete list is never written over the backup. */
    @Test fun unreadableDataIsKeptAndNeverBackedUp() {
        File(context.filesDir, SubscriptionStore.FILE_NAME).writeText("{ damaged")
        context.getSharedPreferences("settings", Context.MODE_PRIVATE).edit()
            .putString("backupFolder", "content://com.android.externalstorage.documents/tree/primary%3ASubvelle").putString("backupFolderName", "Subvelle").commit()
        launch()
        compose.onNodeWithText("could not be loaded", substring = true).assertIsDisplayed()
        compose.onNodeWithText("OK").performClick()
        assertEquals("{ damaged", File(context.filesDir, SubscriptionStore.UNREADABLE_NAME).readText())
        // Coming back to the app is when the empty list used to be written over the good backup.
        scenario?.moveToState(androidx.lifecycle.Lifecycle.State.CREATED)
        scenario?.moveToState(androidx.lifecycle.Lifecycle.State.RESUMED)
        openFolder("settings")
        compose.onNodeWithTag("settingsScroll").performScrollToNode(hasTestTag("settingsPage-backup"))
        compose.onNodeWithTag("settingsPage-backup").performClick()
        compose.onNodeWithTag("settingsScroll").performScrollToNode(hasText("last good backup was left as it is", substring = true))
        compose.onNodeWithText("last good backup was left as it is", substring = true).assertIsDisplayed()
    }

    /** Dark mode is the default: text on the home screen and in folders must be light, not Compose's default black. */
    @Test fun darkModeTextIsReadable() {
        launch()
        assertLightText("Subvelle")
        openFolder("settings")
        assertLightText("Notifications")
    }
    private fun assertLightText(text: String) {
        val layouts = mutableListOf<androidx.compose.ui.text.TextLayoutResult>()
        compose.onNodeWithText(text, useUnmergedTree = true).performSemanticsAction(androidx.compose.ui.semantics.SemanticsActions.GetTextLayoutResult) { it(layouts) }
        val luminance = layouts.first().layoutInput.style.color.luminance()
        org.junit.Assert.assertTrue("“$text” is too dark to read in dark mode (luminance $luminance)", luminance > 0.5f)
    }

    /** 300 plans across currencies and intervals: every tab must render and scroll to its end. */
    @Test fun largeDataSetScrollsEveryTab() {
        seedLargeDataSet()
        launch()
        openFolder("overview")
        compose.onNodeWithTag("overviewList").performScrollToNode(hasTestTag("overviewBottom"))
        openFolder("subscriptions")
        compose.onNodeWithTag("subscriptionsList").performScrollToNode(hasText("Plan 300", substring = true))
        compose.onNodeWithTag("subscriptionsList").performScrollToNode(hasTestTag("subscriptionsBottom"))
        openFolder("analytics")
        compose.onNodeWithTag("analyticsList").performScrollToNode(hasTestTag("analyticsBottom"))
        compose.onNodeWithTag("analyticsBottom").performClick()
        compose.onNodeWithTag("paymentCalendar").assertIsDisplayed()
    }

    /**
     * Smoothness: real finger swipes through Android's input system (not test-clock jumps) over 300
     * plans on each tab, then the renderer's own frame statistics. CI prints them. Run against the
     * non-debuggable "benchmark" build; debuggable builds are much slower by design.
     */
    @Test fun swipeScrollingFrameStatistics() {
        seedLargeDataSet()
        launch()
        openFolder("overview")
        val metrics = context.resources.displayMetrics
        val x = metrics.widthPixels / 2
        val (low, high) = (metrics.heightPixels * 0.72).toInt() to (metrics.heightPixels * 0.30).toInt()
        fun swipes() {
            repeat(12) { shell("input swipe $x $low $x $high 180"); Thread.sleep(350) }
            repeat(12) { shell("input swipe $x $high $x $low 180"); Thread.sleep(350) }
        }
        Thread.sleep(1_000)
        shell("dumpsys gfxinfo ${context.packageName} reset")
        swipes()
        openFolder("subscriptions"); Thread.sleep(800); swipes()
        openFolder("analytics"); Thread.sleep(800); swipes()
        val stats = shell("dumpsys gfxinfo ${context.packageName}").lines()
            .filter { line -> listOf("Total frames rendered", "Janky frames", "50th percentile", "90th percentile", "95th percentile", "99th percentile", "Number Slow UI thread", "Number Frame deadline missed").any { line.trim().startsWith(it) } }
        stats.forEach { android.util.Log.i("SubspaceFrames", it.trim()) }
    }

    private fun seedLargeDataSet() {
        val zone = ZoneId.systemDefault()
        val start = LocalDate.now().withDayOfYear(1)
        val intervals = listOf(BillingInterval.WEEKLY, BillingInterval.MONTHLY, BillingInterval.ANNUAL, BillingInterval.QUARTERLY, BillingInterval(10, BillingUnit.DAY))
        val records = (1..300).map { i ->
            val first = LocalDate.now().plusDays((i % 40).toLong())
            SubscriptionRecord(name = "Plan %03d".format(i), amount = BigDecimal(i).divide(BigDecimal(4)).add(BigDecimal.ONE), currency = listOf("CAD", "USD", "EUR")[i % 3],
                interval = intervals[i % intervals.size], startDate = start.atStartOfDay(zone).toInstant(), nextRenewal = first.atStartOfDay(zone).toInstant(),
                category = Category.entries[i % Category.entries.size], reminderDays = 3)
        }
        SubscriptionStore(context).save(records)
    }
}
