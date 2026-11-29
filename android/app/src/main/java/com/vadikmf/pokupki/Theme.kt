package com.vadikmf.pokupki

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

// Синий акцент как в iOS-версии; тёмная тема — по-настоящему чёрная.
private val LightColors = lightColorScheme(
    primary = Color(0xFF0A66D6),
    onPrimary = Color.White,
    background = Color(0xFFF7F8FA),
    onBackground = Color(0xFF11141A),
    surface = Color.White,
    onSurface = Color(0xFF11141A),
    surfaceVariant = Color(0xFFE9ECF1),
    onSurfaceVariant = Color(0xFF4A5160),
)

private val DarkColors = darkColorScheme(
    primary = Color(0xFF6FB2FF),
    onPrimary = Color(0xFF06213F),
    background = Color.Black,
    onBackground = Color(0xFFEDEFF3),
    surface = Color.Black,
    onSurface = Color(0xFFEDEFF3),
    surfaceVariant = Color(0xFF1B1D22),
    onSurfaceVariant = Color(0xFFAEB4C0),
)

@Composable
fun PokupkiTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = if (isSystemInDarkTheme()) DarkColors else LightColors,
        typography = Typography(),
        content = content,
    )
}
