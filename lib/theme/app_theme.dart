import 'package:flutter/material.dart';

// Light color scheme
const lightColorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: const Color(0xFF4CAF50),
  onPrimary: Colors.white,
  secondary: const Color(0xFF03A9F4),
  onSecondary: Colors.white,
  error: const Color(0xFFE53935),
  onError: Colors.white,
  surface: Colors.white,
  onSurface: Colors.black,
  // Custom colors for air quality status
  tertiary: const Color(0xFFFFC107), // Warning color
  onTertiary: Colors.black,
);

// Dark color scheme
const darkColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: const Color(0xFF81C784),
  onPrimary: Colors.black,
  secondary: const Color(0xFF4FC3F7),
  onSecondary: Colors.black,
  error: const Color(0xFFEF5350),
  onError: Colors.black,
  surface: const Color(0xFF1E1E1E),
  onSurface: Colors.white,
  // Custom colors for air quality status
  tertiary: const Color(0xFFFFD54F), // Warning color
  onTertiary: Colors.black,
);

// Theme wrapper class
class AppTheme {
  static final ThemeData lightTheme = ThemeData.from(
    colorScheme: lightColorScheme,
    useMaterial3: true,
  );

  static final ThemeData darkTheme = ThemeData.from(
    colorScheme: darkColorScheme,
    useMaterial3: true,
  );
}

// Define constant air quality status colors
class AirQualityColors {
  static const Color safe = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFFC107);
  static const Color danger = Color(0xFFF44336);

  static Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'safe':
        return safe;
      case 'warning':
        return warning;
      case 'danger':
        return danger;
      default:
        return safe;
    }
  }

  static LinearGradient getStatusGradient(String status) {
    switch (status.toLowerCase()) {
      case 'safe':
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [safe.withOpacity(0.7), safe],
        );
      case 'warning':
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [warning.withOpacity(0.7), warning],
        );
      case 'danger':
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [danger.withOpacity(0.7), danger],
        );
      default:
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [safe.withOpacity(0.7), safe],
        );
    }
  }
}
