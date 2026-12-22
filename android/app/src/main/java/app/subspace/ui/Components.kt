package app.subspace.ui

import java.time.temporal.ChronoUnit
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.draw.alpha
import androidx.compose.runtime.getValue
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.Spring
import androidx.compose.foundation.background
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.graphics.Color
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CloudOff
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material.icons.outlined.Warning
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Cloud
import androidx.compose.material.icons.rounded.Code
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.DirectionsRun
import androidx.compose.material.icons.rounded.Dns
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Newspaper
import androidx.compose.material.icons.rounded.School
import androidx.compose.material.icons.rounded.Security
import androidx.compose.material.icons.rounded.SportsEsports
import androidx.compose.material.icons.rounded.Tv
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import app.subspace.core.BackupPlan
import app.subspace.core.Category
import app.subspace.core.Money
import app.subspace.core.SubscriptionRecord
import app.subspace.core.SubscriptionStatus
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle

val MediumDate: DateTimeFormatter = DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM)

/** iOS stores SF Symbol names; show the closest Material icon (the data is kept unchanged). */
val SymbolChoices: List<Pair<String, ImageVector>> = listOf(
    "creditcard.fill" to Icons.Rounded.CreditCard, "play.tv.fill" to Icons.Rounded.Tv, "music.note" to Icons.Rounded.MusicNote,
    "sparkles" to Icons.Rounded.AutoAwesome, "gamecontroller.fill" to Icons.Rounded.SportsEsports, "lock.shield.fill" to Icons.Rounded.Security,
    "cloud.fill" to Icons.Rounded.Cloud, "figure.run" to Icons.Rounded.DirectionsRun, "graduationcap.fill" to Icons.Rounded.School,
    "newspaper.fill" to Icons.Rounded.Newspaper, "server.rack" to Icons.Rounded.Dns, "curlybraces" to Icons.Rounded.Code,
    "heart.fill" to Icons.Rounded.Favorite, "globe" to Icons.Rounded.Language, "checkmark.seal.fill" to Icons.Rounded.CheckCircle,
    "square.grid.2x2.fill" to Icons.Rounded.GridView,
)
private val symbolMap = SymbolChoices.toMap()

val Category.symbol: String get() = when (this) {
    Category.STREAMING -> "play.tv.fill"; Category.MUSIC -> "music.note"; Category.AI -> "sparkles"; Category.GAMING -> "gamecontroller.fill"
    Category.PRIVACY -> "lock.shield.fill"; Category.PRODUCTIVITY -> "checkmark.seal.fill"; Category.CLOUD -> "cloud.fill"; Category.FITNESS -> "figure.run"
    Category.EDUCATION -> "graduationcap.fill"; Category.NEWS -> "newspaper.fill"; Category.HOSTING -> "server.rack"; Category.DEVELOPER -> "curlybraces"
    Category.OTHER -> "square.grid.2x2.fill"
}
fun iconFor(symbol: String): ImageVector = symbolMap[symbol] ?: Icons.Rounded.CreditCard

/** The shared card look: a filled rounded shape with a hairline edge. Clips its content. */
@Composable
fun Modifier.surface(radius: Dp = 22.dp): Modifier {
    val shape = RoundedCornerShape(radius)
    return clip(shape).background(MaterialTheme.colorScheme.surfaceContainer).border(1.dp, MaterialTheme.colorScheme.hairline, shape)
}

/** Shrinks slightly while pressed, like a home-screen icon. */
@Composable
fun Modifier.pressScale(source: MutableInteractionSource): Modifier {
    val pressed by source.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) 0.97f else 1f, spring(dampingRatio = 0.7f, stiffness = Spring.StiffnessMedium), label = "press")
    return graphicsLayer { scaleX = scale; scaleY = scale }
}

@Composable
fun RowDivider(inset: Dp = 0.dp) = HorizontalDivider(Modifier.padding(start = inset), color = MaterialTheme.colorScheme.divider)

@Composable
fun Card(modifier: Modifier = Modifier, onClick: (() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) {
    Column(
        modifier.fillMaxWidth().surface()
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp), content = content,
    )
}

/** A card holding a list of rows: tighter than [Card], because each row has its own padding. */
@Composable
fun RowCard(content: @Composable ColumnScope.() -> Unit) =
    Column(Modifier.fillMaxWidth().surface().padding(horizontal = 16.dp, vertical = 6.dp), content = content)

@Composable
fun SectionTitle(title: String, subtitle: String? = null) {
    Column(Modifier.fillMaxWidth().padding(top = 4.dp)) {
        Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold, modifier = Modifier.semantics { heading() })
        if (subtitle != null) Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
fun ServiceIcon(record: SubscriptionRecord, size: Int = 44) = BrandIcon(record.name, record.symbol, size)

/**
 * App-icon-style tile for a service: its logo on its brand colour when known (Simple Icons, CC0),
 * a monogram on the brand colour when the brand has no available logo, otherwise the chosen symbol.
 */
@Composable
fun BrandIcon(name: String, symbol: String = "creditcard.fill", size: Int = 44) {
    val brand = remember(name) { BrandCatalog.brand(name) }
    val initials = remember(name) { name.split(" ").filter { it.isNotEmpty() }.take(2).map { it.first() }.joinToString("").uppercase() }
    val shape = RoundedCornerShape((size * 0.29).dp)
    val density = LocalDensity.current
    if (brand != null) {
        val foreground = if (brand.prefersDarkForeground) Color.Black else Color.White
        Box(
            Modifier.size(size.dp).clip(shape).background(Color(brand.argb))
                // A neutral edge on every tile; near-black ones get a stronger one to stay visible on dark.
                .border(1.dp, if (brand.luminance < 0.03) Color.White.copy(alpha = 0.18f) else MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f), shape)
                .clearAndSetSemantics { },
            contentAlignment = Alignment.Center,
        ) {
            if (brand.logo != null) {
                Icon(painterResource(brand.logo), null, tint = foreground, modifier = Modifier.fillMaxSize().padding((size * 0.22).dp))
            } else {
                Text(initials, color = foreground, fontWeight = FontWeight.Bold, maxLines = 1,
                    fontSize = with(density) { (size * if (initials.length > 1) 0.34 else 0.44).dp.toSp() })
            }
        }
    } else {
        Box(
            Modifier.size(size.dp).clip(shape).background(MaterialTheme.colorScheme.primary.copy(alpha = 0.14f)).clearAndSetSemantics { },
            contentAlignment = Alignment.Center,
        ) {
            Icon(iconFor(symbol), null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size((size * 0.52).dp))
        }
    }
}

/** "Tomorrow" or "In 5 days" while a renewal is close, then the date (with the year once it is ambiguous). */
fun renewalText(date: LocalDate, today: LocalDate = LocalDate.now()): String {
    val days = ChronoUnit.DAYS.between(today, date)
    return when {
        days in 0..7 -> countdown(date)
        days in 8..330 -> date.format(DateTimeFormatter.ofPattern("MMM d"))
        else -> date.format(MediumDate)
    }
}

/**
 * One subscription: its logo and name with the billing period, and the price with the next renewal.
 * [trailing] replaces the renewal text; [amount] replaces the price.
 */
@Composable
fun SubscriptionRow(record: SubscriptionRecord, date: LocalDate?, modifier: Modifier = Modifier, amount: String? = null, subtitle: String? = null, trailing: String? = null, onClick: (() -> Unit)? = null) {
    val price = remember(record.amount, record.currency) { Money.format(record.amount, record.currency) }
    val inactive = record.archived || record.status != SubscriptionStatus.ACTIVE
    val status = if (record.archived) "Archived" else record.status.label
    val description = buildString {
        append(record.name); append(", "); append(price); append(", "); append(record.interval.label)
        if (amount != null) append(", $amount"); if (trailing != null) append(" $trailing")
        if (date != null) append(", renews ${date.format(MediumDate)}")
        if (inactive) append(", $status")
    }
    Row(
        modifier.fillMaxWidth().then(if (onClick != null) Modifier.clip(RoundedCornerShape(14.dp)).clickable(onClick = onClick) else Modifier)
            .padding(vertical = 8.dp).semantics(mergeDescendants = true) { contentDescription = description },
        horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.alpha(if (inactive) 0.55f else 1f)) { ServiceIcon(record) }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(record.name, style = MaterialTheme.typography.bodyLarge, fontWeight = FontWeight.SemiBold)
            Text(subtitle ?: record.interval.label, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(amount ?: price, style = MaterialTheme.typography.bodyLarge.tabular, fontWeight = FontWeight.SemiBold, maxLines = 1)
            val detail = trailing ?: date?.let { renewalText(it) }
            if (inactive) StatusPill(status)
            else if (detail != null) Text(detail, style = MaterialTheme.typography.bodySmall.tabular, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
        }
    }
}

/** Digits of equal width, so amounts line up and do not shift when they change. */
val TextStyle.tabular: TextStyle get() = copy(fontFeatureSettings = "tnum")

@Composable
fun StatusPill(text: String) {
    Text(text, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1,
        modifier = Modifier.clip(CircleShape).background(MaterialTheme.colorScheme.surfaceContainerHighest).padding(horizontal = 8.dp, vertical = 2.dp))
}

@Composable
fun Notice(text: String, icon: ImageVector, onClick: (() -> Unit)? = null) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(MaterialTheme.colorScheme.surfaceContainer).background(ChartColors.warning.copy(alpha = 0.08f))
            .border(1.dp, ChartColors.warning.copy(alpha = 0.28f), RoundedCornerShape(16.dp))
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier).padding(14.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, null, tint = ChartColors.warning, modifier = Modifier.size(20.dp))
        Text(text, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurface, modifier = Modifier.weight(1f))
        if (onClick != null) Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(20.dp))
    }
}

@Composable
fun RateNotice(state: UiState) {
    val missing = remember(state.records, state.rates, state.currency) {
        state.records.filter { !it.archived && it.status == SubscriptionStatus.ACTIVE && state.converted(it) == null }.map { it.currency }.toSortedSet()
    }
    if (missing.isNotEmpty()) Notice("Partial totals · missing rates for ${missing.joinToString(", ")}. Refresh in Settings.", Icons.Outlined.Warning)
    else if (state.rates.isStale() && state.records.any { it.currency != state.currency }) {
        Text("Using cached rates · update in Settings", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
fun BackupNotice(state: UiState, openSettings: () -> Unit) {
    if (state.records.isEmpty() || (state.backupProblem == null && !BackupPlan.isOverdue(state.lastBackup))) return
    Notice(
        if (state.backupProblem != null) "Automatic backup failed · review it in Settings" else "No backup in the last ${BackupPlan.OVERDUE_AFTER_DAYS} days · set up automatic backup in Settings",
        Icons.Outlined.CloudOff, onClick = openSettings,
    )
}

@Composable
fun EmptyState(title: String, message: String, onAdd: () -> Unit) {
    Card {
        Box(Modifier.size(52.dp).clip(RoundedCornerShape(15.dp)).background(MaterialTheme.colorScheme.primary.copy(alpha = 0.14f)), contentAlignment = Alignment.Center) {
            Icon(Icons.Rounded.GridView, null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(28.dp))
        }
        Text(title, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold, modifier = Modifier.semantics { heading() })
        Text(message, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Button(onClick = onAdd) { Icon(Icons.Rounded.Add, null); Spacer(Modifier.width(8.dp)); Text("Add subscription") }
    }
}

@Composable
fun PrivacyFootnote() {
    Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.Outlined.Lock, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(16.dp))
        Text("Private by design. Stored on your phone.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}
