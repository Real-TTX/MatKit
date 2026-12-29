package info.schmoldt.matkit

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

/** The accent of an app: [fill] with white on it, [light] and [dark] for text and symbols, [tintLight] and [tintDark] for the shades behind them. */
data class MatAccent(val fill: Color, val light: Color, val dark: Color, val tintLight: Color, val tintDark: Color) {
    companion object {
        /** MatPaper green, as MatKit's `MatTheme.paperGreen`. */
        val Paper = MatAccent(Color(0xFF268538), Color(0xFF1B6B2D), Color(0xFF7FD98F), Color(0xFFDDF2E0), Color(0xFF1D3B24))

        /** MatPhoto orchid, as MatKit's `MatTheme.orchid`. */
        val Photo = MatAccent(Color(0xFFB81F8A), Color(0xFF7D0E5C), Color(0xFFFF9AD8), Color(0xFFFBE1F1), Color(0xFF4A1839))
    }
}

data class MatColors(val fill: Color, val ok: Color, val warning: Color, val error: Color)

val LocalMatColors = staticCompositionLocalOf { MatColors(Color.Black, Color(0xFF1B7F3B), Color(0xFFA15C00), Color(0xFFC62828)) }

@Composable
fun MatTheme(accent: MatAccent, dark: Boolean = isSystemInDarkTheme(), content: @Composable () -> Unit) {
    val scheme = if (dark) darkColorScheme(
        primary = accent.dark, onPrimary = Color(0xFF101312), primaryContainer = accent.tintDark, onPrimaryContainer = accent.dark,
        secondary = accent.dark, onSecondary = Color(0xFF101312), secondaryContainer = accent.tintDark, onSecondaryContainer = accent.dark,
        tertiary = accent.dark, inversePrimary = accent.light, background = Color(0xFF101112), onBackground = Color(0xFFECEDEE), surface = Color(0xFF101112), onSurface = Color(0xFFECEDEE),
        surfaceVariant = Color(0xFF2A2C2E), onSurfaceVariant = Color(0xFFB4B8BC), surfaceTint = Color.Transparent, outline = Color(0xFF6C7176), outlineVariant = Color(0xFF34373A),
        surfaceContainerLowest = Color(0xFF0B0C0D), surfaceContainerLow = Color(0xFF17191A), surfaceContainer = Color(0xFF1B1D1F),
        surfaceContainerHigh = Color(0xFF232527), surfaceContainerHighest = Color(0xFF2B2E30), error = Color(0xFFFF7A72), onError = Color(0xFF2B0906),
    ) else lightColorScheme(
        primary = accent.light, onPrimary = Color.White, primaryContainer = accent.tintLight, onPrimaryContainer = accent.light,
        secondary = accent.light, onSecondary = Color.White, secondaryContainer = accent.tintLight, onSecondaryContainer = accent.light,
        tertiary = accent.light, inversePrimary = accent.dark, background = Color(0xFFF7F8F8), onBackground = Color(0xFF1A1C1E), surface = Color(0xFFF7F8F8), onSurface = Color(0xFF1A1C1E),
        surfaceVariant = Color(0xFFE7E9EB), onSurfaceVariant = Color(0xFF565B60), surfaceTint = Color.Transparent, outline = Color(0xFF7B8187), outlineVariant = Color(0xFFDADDE0),
        surfaceContainerLowest = Color.White, surfaceContainerLow = Color.White, surfaceContainer = Color(0xFFF0F1F2),
        surfaceContainerHigh = Color(0xFFEAECED), surfaceContainerHighest = Color(0xFFE4E6E8), error = Color(0xFFC62828), onError = Color.White,
    )
    val colors = if (dark) MatColors(accent.fill, Color(0xFF5DD68A), Color(0xFFFFB347), Color(0xFFFF7A72)) else MatColors(accent.fill, Color(0xFF1B7F3B), Color(0xFFA15C00), Color(0xFFC62828))
    androidx.compose.runtime.CompositionLocalProvider(LocalMatColors provides colors) { MaterialTheme(colorScheme = scheme, content = content) }
}
