package app.subspace.ui

import androidx.compose.material3.IconButton
import android.Manifest
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings as AndroidSettings
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CurrencyExchange
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.Shield
import androidx.compose.material.icons.rounded.ViewDay
import androidx.compose.material3.Icon
import androidx.compose.material3.RadioButton
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CloudOff
import androidx.compose.material.icons.rounded.Backup
import androidx.compose.material.icons.rounded.Code
import androidx.compose.material.icons.rounded.Sync
import androidx.compose.material.icons.rounded.CreateNewFolder
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.FolderOpen
import androidx.compose.material.icons.rounded.NotificationsActive
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Upload
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import androidx.core.net.toUri
import app.subspace.BuildConfig
import app.subspace.core.BackupPlan
import app.subspace.core.Currencies
import app.subspace.core.DataException
import app.subspace.core.SubscriptionRecord
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

@Composable
fun SettingsScreen(state: UiState, model: AppModel) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var currencyPicker by remember { mutableStateOf(false) }
    var pendingImport by remember { mutableStateOf<List<SubscriptionRecord>?>(null) }
    var result by remember { mutableStateOf<String?>(null) }
    var confirmStop by remember { mutableStateOf(false) }
    var privacy by remember { mutableStateOf(false) }

    val notificationPermission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { model.setReminders(true) }
    val exporter = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { uri: Uri? ->
        if (uri == null) return@rememberLauncherForActivityResult
        val bytes = model.backupBytes()
        scope.launch {
            val outcome = withContext(Dispatchers.IO) { runCatching { context.contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes) } } }
            outcome.onSuccess { result = "Backup exported."; model.markExported() }.onFailure { model.showError(it.message ?: "The backup could not be saved.") }
        }
    }
    val importer = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri: Uri? ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            val outcome = withContext(Dispatchers.IO) { runCatching { model.readBackup(context.contentResolver.openInputStream(uri)!!.use { it.readBytes() }) } }
            outcome.onSuccess { pendingImport = it }.onFailure { model.showError((it as? DataException)?.message ?: "This backup could not be read. ${it.message ?: ""}") }
        }
    }
    val folderPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocumentTree()) { uri: Uri? -> uri?.let(model::setBackupFolder) }

    // Settings is a list of groups; each opens its own page. Back returns to the list.
    var page by rememberSaveable { mutableStateOf<SettingsPage?>(null) }
    // Back from the update log returns to About & updates; from any other page, to the list.
    val goBack = { page = if (page == SettingsPage.WHATS_NEW) SettingsPage.ABOUT else null }
    BackHandler(enabled = page != null) { goBack() }
    val current = page
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp).testTag("settingsScroll"), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        if (current == null) {
            FormSection("Summary", divided = true) {
                SettingRow("Active subscriptions", state.summary.activeCount.toString())
                SettingRow("Monthly average", app.subspace.core.Money.format(state.summary.monthly, state.currency))
            }
            FormSection("Personalize", divided = true) {
                PageRow(SettingsPage.CUSTOMIZATION, AccentTheme.of(state.theme).label) { page = it }
            }
            FormSection("Money", divided = true) {
                PageRow(SettingsPage.CURRENCY, state.currency) { page = it }
                PageRow(SettingsPage.NOTIFICATIONS, if (state.remindersEnabled) "On" else "Off") { page = it }
            }
            FormSection("Your data", divided = true) {
                PageRow(SettingsPage.BACKUP, if (state.backupFolderName == null) "Manual" else "Automatic") { page = it }
            }
            FormSection("About", divided = true) {
                PageRow(SettingsPage.ABOUT, BuildConfig.VERSION_NAME) { page = it }
                PageRow(SettingsPage.PRIVACY, "On this phone") { privacy = true }
            }
            Text("Built for a clearer financial orbit.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(start = 4.dp).testTag("settingsBottom"))
        } else {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = goBack, modifier = Modifier.testTag("settingsBack")) {
                    Icon(Icons.AutoMirrored.Rounded.ArrowBack, if (current == SettingsPage.WHATS_NEW) "Back to About & updates" else "Back to Settings", tint = MaterialTheme.colorScheme.primary)
                }
                Text(current.title, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f).padding(start = 4.dp).semantics { heading() })
            }
            when (current) {
                SettingsPage.CUSTOMIZATION -> CustomizationPage(state, model)
                SettingsPage.CURRENCY -> {
                FormSection("Currency & exchange rates", "Cached for offline use. Missing currency pairs are excluded from totals and flagged.", divided = true) {
                    SettingRow("Reporting currency", "${state.currency} · ${Currencies.name(state.currency)}") { currencyPicker = true }
                    SettingRow("Rates updated", if (state.rates.hasRates) Instant.ofEpochMilli(state.rates.updatedAt).atZone(ZoneId.systemDefault()).toLocalDate().format(MediumDate) else "No cached rates yet")
                    if (state.rates.isStale() && state.rates.hasRates) Text("Rates may be out of date", style = MaterialTheme.typography.bodySmall, color = ChartColors.warning)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) { SettingRow("Refresh rates", icon = Icons.Rounded.Refresh, onClick = if (state.refreshingRates) null else ({ model.refreshRates() })) }
                        if (state.refreshingRates) CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp)
                    }
                }
                }
                SettingsPage.NOTIFICATIONS -> {
                FormSection("Notifications", "Checked every day around 9 AM local time. Defaults apply to new plans.", divided = true) {
                    SwitchRow("Renewal reminders", state.remindersEnabled, Modifier.testTag("renewalReminders")) { enabled ->
                        if (enabled && Build.VERSION.SDK_INT >= 33) notificationPermission.launch(Manifest.permission.POST_NOTIFICATIONS) else model.setReminders(enabled)
                    }
                    ChoiceRow("Default notice", "${state.defaultReminder} days before", listOf(1, 3, 7, 14).map { "$it days before" }) { model.setDefaultReminder(listOf(1, 3, 7, 14)[it]) }
                    state.notificationMessage?.let { Text(it, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant) }
                    SettingRow("Android notification settings", icon = Icons.Rounded.NotificationsActive) {
                        context.startActivity(Intent(AndroidSettings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(AndroidSettings.EXTRA_APP_PACKAGE, context.packageName))
                    }
                }
                }
                SettingsPage.BACKUP -> {
                FormSection("Backup & restore", "JSON backups include all plans and work with Subvelle on iPhone too. Import replaces matching IDs and keeps other plans. Export a recovery copy first.", divided = true) {
                    SettingRow("Export backup", icon = Icons.Rounded.Upload) { exporter.launch("Subvelle-${LocalDate.now()}.json") }
                    SettingRow("Import backup", icon = Icons.Rounded.Download) { importer.launch(arrayOf("application/json", "application/octet-stream", "text/plain")) }
                    result?.let { Text(it, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant) }
                }
                FormSection("Automatic backup",
                    "Choose a folder, for example Documents/Subvelle or a folder in a cloud storage app that appears in the picker. After every change, Subvelle saves “${BackupPlan.LATEST_FILE_NAME}” there and keeps ${BackupPlan.SNAPSHOTS_KEPT} daily copies. To restore, use Import backup. Your subscriptions are also included in Android’s own device backup when it is turned on.", divided = true) {
                    val folder = state.backupFolderName
                    if (folder == null) {
                        SettingRow("Choose backup folder", icon = Icons.Rounded.CreateNewFolder) { folderPicker.launch(null) }
                    } else {
                        SettingRow("Folder", folder)
                        SettingRow("Last backup", state.lastBackup?.let { android.text.format.DateUtils.getRelativeTimeSpanString(it).toString() } ?: "Not yet")
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) { SettingRow("Back up now", icon = Icons.Rounded.Backup, onClick = if (state.backingUp || state.records.isEmpty()) null else model::backUpNow) }
                            if (state.backingUp) CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp)
                        }
                        SettingRow("Change folder", icon = Icons.Rounded.FolderOpen) { folderPicker.launch(null) }
                        SettingRow("Turn off automatic backup", icon = Icons.Outlined.CloudOff) { confirmStop = true }
                    }
                    state.backupProblem?.let { Text(it, style = MaterialTheme.typography.bodySmall, color = ChartColors.warning) }
                }
                    FormSection("Safety copy") {
                        Text("Your subscriptions are also kept in the app's own storage, included in Android's device backup when it is turned on.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
                SettingsPage.ABOUT -> {
                FormSection("About & updates", "Checks GitHub’s public list of releases only when you tap. Nothing about you or your subscriptions is sent.", divided = true) {
                    SettingRow("Installed version", BuildConfig.VERSION_NAME)
                    SettingRow("Subvelle on GitHub", icon = Icons.Rounded.Code) {
                        context.startActivity(Intent(Intent.ACTION_VIEW, app.subspace.data.UpdateService.REPOSITORY.toUri()))
                    }
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f).testTag("checkForUpdates")) {
                            SettingRow("Check for updates", icon = Icons.Rounded.Sync, onClick = if (state.checkingUpdate) null else ({ model.checkForUpdates(BuildConfig.VERSION_NAME) }))
                        }
                        if (state.checkingUpdate) CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp)
                    }
                    when (val update = state.updateResult) {
                        is UpdateResult.UpToDate -> Text("You’re up to date (${update.version})", style = MaterialTheme.typography.bodyMedium, color = androidx.compose.ui.graphics.Color(0xFF34C759))
                        is UpdateResult.Available -> {
                            Text("Subvelle ${update.version} is available", style = MaterialTheme.typography.bodyMedium, fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold, color = MaterialTheme.colorScheme.primary)
                            SettingRow("Download from GitHub", icon = Icons.Rounded.Download) {
                                context.startActivity(Intent(Intent.ACTION_VIEW, update.url.toUri()))
                            }
                        }
                        is UpdateResult.Failed -> Text(update.message, style = MaterialTheme.typography.bodySmall, color = ChartColors.warning)
                        null -> Unit
                    }
                }
                    FormSection("Update log", "After an update, Subvelle shows what changed the first time you open it.", divided = true) {
                        SettingRow("What’s new", icon = Icons.Rounded.AutoAwesome) { page = SettingsPage.WHATS_NEW }
                        SwitchRow("Show what’s new after updates", state.showWhatsNew, Modifier.testTag("showWhatsNew"), model::setShowWhatsNew)
                    }
                    FormSection("About Subvelle", divided = true) {
                        SettingRow("On-device storage · No accounts, ads, or tracking")
                        SettingRow("Data & privacy details") { privacy = true }
                    }
                }
                SettingsPage.PRIVACY -> Unit
                SettingsPage.WHATS_NEW -> ReleaseNotesList(model.releaseNotes.newestFirst, Modifier.testTag("whatsNewLog"))
            }
        }
        Spacer(Modifier.height(16.dp))
    }

    if (currencyPicker) CurrencyPicker("Reporting currency", state.currency, onDismiss = { currencyPicker = false }) { model.setCurrency(it); currencyPicker = false }
    pendingImport?.let { records ->
        AlertDialog(
            onDismissRequest = { pendingImport = null },
            title = { Text("Import ${records.size} subscriptions?") },
            text = { Text("Matching IDs will be replaced. Export a backup first if needed.") },
            confirmButton = { TextButton(onClick = { model.importRecords(records); result = "Imported ${records.size} subscriptions."; pendingImport = null }) { Text("Merge backup") } },
            dismissButton = { TextButton(onClick = { pendingImport = null }) { Text("Cancel") } },
        )
    }
    if (confirmStop) AlertDialog(
        onDismissRequest = { confirmStop = false },
        title = { Text("Turn off automatic backup?") }, text = { Text("Existing backup files stay in the folder.") },
        confirmButton = { TextButton(onClick = { model.stopAutoBackup(); confirmStop = false }) { Text("Turn off", color = MaterialTheme.colorScheme.error) } },
        dismissButton = { TextButton(onClick = { confirmStop = false }) { Text("Cancel") } },
    )
    if (privacy) AlertDialog(
        onDismissRequest = { privacy = false }, title = { Text("Data & privacy") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Subvelle tracks your subscriptions locally. It does not connect to banks or cancel services. Pausing or canceling a record changes your tracking only.")
                Text("Subvelle makes two kinds of network request: public central-bank reference rates from Frankfurter, and, only when you tap Check for updates, GitHub’s public list of Subvelle releases. Your subscriptions are never included.")
                Text("Backups are JSON files with readable financial data. Automatic backups are written only to the folder you choose. Android’s device backup may include app data according to your phone’s settings.")
                Text("Reminders are local notifications, checked daily. Delivery depends on your device’s notification and battery settings.")
            }
        },
        confirmButton = { TextButton(onClick = { privacy = false }) { Text("Done") } },
    )
}

enum class SettingsPage(val title: String, val icon: ImageVector, val tint: Color) {
    CUSTOMIZATION("Customization", Icons.Rounded.Palette, Color(0xFFE0457B)),
    CURRENCY("Currency & rates", Icons.Rounded.CurrencyExchange, Color(0xFF2E9E57)),
    NOTIFICATIONS("Notifications", Icons.Rounded.NotificationsActive, Color(0xFFE0453A)),
    BACKUP("Backup & restore", Icons.Rounded.Backup, Color(0xFF2F7CE0)),
    ABOUT("About & updates", Icons.Rounded.Info, Color(0xFF7A7A85)),
    PRIVACY("Privacy", Icons.Rounded.Shield, Color(0xFF5856D6)),
    WHATS_NEW("What’s new", Icons.Rounded.AutoAwesome, Color(0xFFE0A030)),
}

/** A row that opens a Settings page: coloured icon, title, current value and a chevron. */
@Composable
private fun PageRow(page: SettingsPage, value: String, onOpen: (SettingsPage) -> Unit) {
    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).clickable { onOpen(page) }.padding(vertical = 8.dp).testTag("settingsPage-" + page.name.lowercase()),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Box(Modifier.size(30.dp).clip(RoundedCornerShape(8.dp)).background(page.tint), contentAlignment = Alignment.Center) {
            Icon(page.icon, null, tint = Color.White, modifier = Modifier.size(18.dp))
        }
        Text(page.title, modifier = Modifier.weight(1f))
        Text(value, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.7f), modifier = Modifier.size(20.dp))
    }
}

/** Settings › Customization: dark or light, the colour theme, and folders or classic tabs. */
@Composable
private fun CustomizationPage(state: UiState, model: AppModel) {
    FormSection("Appearance", "System follows your phone's light and dark setting.") {
        val modes = listOf("dark" to "Dark", "light" to "Light", "system" to "System")
        SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth().testTag("appearanceMode")) {
            modes.forEachIndexed { index, (key, label) ->
                SegmentedButton(selected = state.appearance == key, onClick = { model.setAppearance(key) },
                    shape = SegmentedButtonDefaults.itemShape(index, modes.size)) { Text(label) }
            }
        }
    }
    FormSection("Color theme") {
        AccentTheme.entries.chunked(4).forEach { row ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly) {
                row.forEach { theme ->
                    val selected = AccentTheme.of(state.theme) == theme
                    Column(Modifier.weight(1f).clip(RoundedCornerShape(12.dp))
                        .selectable(selected = selected, role = Role.RadioButton) { model.setTheme(theme.key) }
                        .padding(vertical = 8.dp).testTag("theme-" + theme.key),
                        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Box(Modifier.size(44.dp).then(if (selected) Modifier.border(2.dp, MaterialTheme.colorScheme.onSurface, CircleShape).padding(4.dp) else Modifier)
                            .clip(CircleShape).background(theme.swatch), contentAlignment = Alignment.Center) {
                            if (selected) Icon(Icons.Rounded.Check, null, tint = Color.White, modifier = Modifier.size(20.dp))
                        }
                        Text(theme.label, style = MaterialTheme.typography.labelMedium,
                            color = if (selected) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
                    }
                }
            }
        }
    }
    FormSection("Navigation", "Folders: the home screen with four folders that pop out. Tabs: the classic navigation bar at the bottom of the screen.", divided = true) {
        listOf("folders" to "Folders", "tabs" to "Tabs").forEach { (key, label) ->
            Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                .selectable(selected = state.layout == key, role = Role.RadioButton) { model.setLayout(key) }
                .padding(vertical = 6.dp).testTag("layout-$key"), verticalAlignment = Alignment.CenterVertically) {
                RadioButton(selected = state.layout == key, onClick = null)
                Spacer(Modifier.size(10.dp))
                Icon(if (key == "folders") Icons.Rounded.GridView else Icons.Rounded.ViewDay, null, tint = MaterialTheme.colorScheme.primary)
                Spacer(Modifier.size(10.dp))
                Text(label)
            }
        }
    }
}
