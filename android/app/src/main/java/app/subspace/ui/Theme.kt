package app.subspace.ui

import androidx.compose.ui.graphics.luminance
import androidx.core.view.WindowCompat
import androidx.compose.ui.platform.LocalView
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.material3.LocalContentColor
import android.app.Activity
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp

private val DarkColors = darkColorScheme(
    primary = Color(0xFFB099FF), onPrimary = Color(0xFF1E1240),
    primaryContainer = Color(0xFF3A2A73), onPrimaryContainer = Color(0xFFE6DEFF),
    secondary = Color(0xFF59A6FF), onSecondary = Color(0xFF00213F),
    secondaryContainer = Color(0xFF3A2A73), onSecondaryContainer = Color(0xFFE6DEFF),
    background = Color(0xFF0B0B0E), onBackground = Color(0xFFF2F2F7),
    surface = Color(0xFF0B0B0E), onSurface = Color(0xFFF2F2F7),
    surfaceContainerLowest = Color(0xFF0B0B0E), surfaceContainerLow = Color(0xFF141418),
    surfaceContainer = Color(0xFF1C1C1F), surfaceContainerHigh = Color(0xFF232327), surfaceContainerHighest = Color(0xFF2C2C30),
    onSurfaceVariant = Color(0xFFA1A1AA), outline = Color(0xFF3F3F46), outlineVariant = Color(0xFF2A2A30),
    error = Color(0xFFFF8A80), tertiary = Color(0xFFFFB86B),
)
private val LightColors = lightColorScheme(
    primary = Color(0xFF5C3BB8), onPrimary = Color.White,
    primaryContainer = Color(0xFFE6DEFF), onPrimaryContainer = Color(0xFF1E1240),
    secondary = Color(0xFF245EB3), onSecondary = Color.White,
    secondaryContainer = Color(0xFFE6DEFF), onSecondaryContainer = Color(0xFF1E1240),
    background = Color(0xFFF2F2F7), onBackground = Color(0xFF111114),
    surface = Color(0xFFF2F2F7), onSurface = Color(0xFF111114),
    surfaceContainerLowest = Color.White, surfaceContainerLow = Color(0xFFF7F7FA),
    surfaceContainer = Color.White, surfaceContainerHigh = Color(0xFFECECF1), surfaceContainerHighest = Color(0xFFE4E4EA),
    onSurfaceVariant = Color(0xFF5B5B66), outline = Color(0xFFC7C7CF), outlineVariant = Color(0xFFE0E0E6),
    tertiary = Color(0xFFB35C00),
)

/**
 * Colour themes from Settings › Customization, the same as on iPhone: a bright colour for dark
 * mode, a deeper one for light mode (contrast on white), and a swatch for the picker.
 */
enum class AccentTheme(val label: String, val dark: Color, val light: Color, val swatch: Color) {
    VIOLET("Violet", Color(0xFFB099FF), Color(0xFF5C3BB8), Color(0xFF6B47D1)),
    OCEAN("Ocean", Color(0xFF61ADFF), Color(0xFF145CC7), Color(0xFF2470E6)),
    TEAL("Teal", Color(0xFF4DDBCC), Color(0xFF007373), Color(0xFF008787)),
    FOREST("Forest", Color(0xFF6BDB85), Color(0xFF177533), Color(0xFF218C47)),
    SUNSET("Sunset", Color(0xFFFFA852), Color(0xFFB35200), Color(0xFFE07014)),
    ROSE("Rose", Color(0xFFFF94C7), Color(0xFFB8216E), Color(0xFFD63D8A)),
    RUBY("Ruby", Color(0xFFFF7A7A), Color(0xFFB81C24), Color(0xFFD63036)),
    GRAPHITE("Graphite", Color(0xFFCCCCD9), Color(0xFF4A4A54), Color(0xFF5E5E6B));

    val key: String get() = name.lowercase()

    companion object {
        fun of(key: String): AccentTheme = entries.firstOrNull { it.key == key } ?: VIOLET
    }
}

private fun ColorScheme.themed(theme: AccentTheme, dark: Boolean): ColorScheme {
    if (theme == AccentTheme.VIOLET) return this
    val primary = if (dark) theme.dark else theme.light
    // Past estimates in charts stay blue, unless the theme itself is blue.
    val secondary = when {
        theme != AccentTheme.OCEAN -> this.secondary
        dark -> Color(0xFFB89EFF)
        else -> Color(0xFF6642C2)
    }
    val container = if (dark) lerp(primary, Color.Black, 0.62f) else lerp(primary, Color.White, 0.84f)
    val onContainer = if (dark) lerp(primary, Color.White, 0.8f) else lerp(primary, Color.Black, 0.7f)
    return copy(
        // Selected tabs, chips and tonal buttons use the secondary container.
        secondaryContainer = container, onSecondaryContainer = onContainer,
        primary = primary,
        onPrimary = if (dark) lerp(primary, Color.Black, 0.82f) else Color.White,
        primaryContainer = container, onPrimaryContainer = onContainer,
        secondary = secondary,
        onSecondary = if (dark) lerp(secondary, Color.Black, 0.82f) else Color.White,
    )
}

@Composable
fun SubspaceTheme(appearance: String, theme: String = "violet", content: @Composable () -> Unit) {
    val dark = when (appearance) { "dark" -> true; "light" -> false; else -> isSystemInDarkTheme() }
    val accent = AccentTheme.of(theme)
    val colors = remember(dark, accent) { (if (dark) DarkColors else LightColors).themed(accent, dark) }
    val view = LocalView.current
    if (!view.isInEditMode) SideEffect {
        // Status and navigation bar icons follow the app's look, which can differ from the phone's.
        (view.context as? Activity)?.window?.let { window ->
            WindowCompat.getInsetsController(window, view).run { isAppearanceLightStatusBars = !dark; isAppearanceLightNavigationBars = !dark }
        }
    }
    MaterialTheme(colorScheme = colors) {
        // Compose's default text colour is black. Screens drawn on a plain background, outside a
        // Surface or Scaffold, would otherwise be unreadable in dark mode.
        CompositionLocalProvider(LocalContentColor provides colors.onBackground, content = content)
    }
}

/** The hairline around cards, tiles and panels: it separates them from the background in both looks. */
val ColorScheme.hairline: Color get() = onSurface.copy(alpha = if (background.luminance() < 0.5f) 0.10f else 0.07f)
/** The line between rows inside a card. */
val ColorScheme.divider: Color get() = onSurface.copy(alpha = if (background.luminance() < 0.5f) 0.09f else 0.08f)

/** Past estimates vs. forecast in charts, matching the iOS blue/purple. */
object ChartColors {
    val past: Color @Composable @ReadOnlyComposable get() = MaterialTheme.colorScheme.secondary
    val forecast: Color @Composable @ReadOnlyComposable get() = MaterialTheme.colorScheme.primary
    val warning: Color @Composable @ReadOnlyComposable get() = MaterialTheme.colorScheme.tertiary
}
