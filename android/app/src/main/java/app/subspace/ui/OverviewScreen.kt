package app.subspace.ui

import androidx.compose.ui.unit.sp
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.material3.VerticalDivider
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import app.subspace.core.Money
import app.subspace.core.isCurrentlyActive
import java.math.BigDecimal
import java.time.LocalDate
import java.time.temporal.ChronoUnit

@Composable
fun OverviewScreen(state: UiState, actions: Actions) {
    val largest = remember(state.records, state.rates, state.currency) {
        state.visible.filter { it.isCurrentlyActive() && state.converted(it) != null }
            .map { it to state.converted(it)!!.multiply(it.interval.periodsPerYear, Money.MATH) }
            .sortedByDescending { it.second }.take(3)
    }
    val money = { amount: BigDecimal -> Money.format(amount, state.currency) }
    LazyColumn(
        Modifier.fillMaxSize().testTag("overviewList"),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 8.dp, bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        val width = Modifier.widthIn(max = 700.dp).fillMaxWidth()
        if (state.visible.isEmpty()) {
            item { Column(width) { EmptyState("Make room for clarity", "Know what you pay, what’s coming next, and what you could save. Start with one subscription.", actions::add) } }
        } else {
            item(key = "monthly") {
                Column(width, verticalArrangement = Arrangement.spacedBy(18.dp)) {
                    Card {
                        Text("Monthly average", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        Text(money(state.summary.monthly), style = MaterialTheme.typography.displaySmall.tabular, maxLines = 1, autoSize = TextAutoSize.StepBased(20.sp, 36.sp, 1.sp), fontWeight = FontWeight.Bold, modifier = Modifier.testTag("monthlyAverage"))
                        Text("Your recurring commitment, averaged over the year.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        HorizontalDivider(color = MaterialTheme.colorScheme.divider)
                        Metrics(listOf("Annual" to money(state.summary.annual), "Weekly" to money(state.summary.weekly), "Active plans" to state.summary.activeCount.toString()))
                    }
                    // Not in an item of their own: an empty item would still add a gap.
                    RateNotice(state)
                    BackupNotice(state, actions::openSettings)
                }
            }
            state.upcoming.firstOrNull()?.let { next ->
                item(key = "next") {
                    Column(width) {
                        Card(onClick = { actions.open(next.subscription) }) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text("Next payment", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
                                Text(countdown(next.date), style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary)
                            }
                            SubscriptionRow(next.subscription, next.date, trailing = next.date.format(MediumDate))
                        }
                    }
                }
            }
            item(key = "chart") {
                Column(width) {
                    Card {
                        SectionTitle("Your year in payments", "Scheduled charges · ${LocalDate.now().year}")
                        SpendingChart(state, compact = true)
                    }
                }
            }
            if (state.upcoming.isNotEmpty()) {
                item(key = "upcomingTitle") { Column(width) { SectionTitle("Upcoming renewals", "The next payment for each service") } }
                item(key = "upcoming") {
                    Column(width) {
                        RowCard {
                            state.upcoming.take(5).forEachIndexed { index, payment ->
                                if (index > 0) RowDivider(56.dp)
                                SubscriptionRow(payment.subscription, payment.date, onClick = { actions.open(payment.subscription) })
                            }
                        }
                    }
                }
            }
            if (largest.isNotEmpty()) {
                item(key = "largestTitle") { Column(width) { SectionTitle("Largest expenses", "Normalized annual cost · ${state.currency}") } }
                item(key = "largest") {
                    Column(width) {
                        RowCard {
                            largest.forEachIndexed { index, (record, annual) ->
                                if (index > 0) RowDivider(56.dp)
                                SubscriptionRow(record, null, amount = money(annual), subtitle = "${Money.format(record.amount, record.currency)} · ${record.interval.label}", trailing = "per year", onClick = { actions.open(record) })
                            }
                        }
                    }
                }
            }
        }
        item(key = "footer") { Column(width.testTag("overviewBottom")) { PrivacyFootnote() } }
    }
}

/** Rows side by side with equal widths, or one per line when the text size is large. */
@Composable
private fun Metrics(items: List<Pair<String, String>>) {
    if (LocalDensity.current.fontScale > 1.3f) items.forEach { (title, value) ->
        Column { MetricTitle(title); Text(value, style = MaterialTheme.typography.titleMedium.tabular, fontWeight = FontWeight.SemiBold) }
    } else Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        items.forEachIndexed { index, (title, value) ->
            if (index > 0) VerticalDivider(color = MaterialTheme.colorScheme.divider)
            Column(Modifier.weight(if (index == 0) 1.15f else 1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                MetricTitle(title)
                // Shrinks rather than wrapping or cutting off a large amount.
                BasicText(value, style = MaterialTheme.typography.titleMedium.tabular.copy(color = MaterialTheme.colorScheme.onSurface, fontWeight = FontWeight.SemiBold), maxLines = 1,
                    autoSize = TextAutoSize.StepBased(10.sp, 16.sp, 0.5.sp))
            }
        }
    }
}
@Composable
private fun MetricTitle(text: String) = Text(text, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)

fun countdown(date: LocalDate): String = when (val days = ChronoUnit.DAYS.between(LocalDate.now(), date)) {
    0L -> "Today"; 1L -> "Tomorrow"; else -> "In $days days"
}

