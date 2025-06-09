import 'package:flutter/material.dart';

// Light color scheme
const lightColorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF4CAF50),
  onPrimary: Colors.white,
  secondary: Color(0xFF03A9F4),
  onSecondary: Colors.white,
  error: Color(0xFFE53935),
  onError: Colors.white,
  surface: Colors.white,
  onSurface: Colors.black,
  tertiary: Color(0xFFFFC107), // Warning color
  onTertiary: Colors.black,
);

// Dark color scheme
const darkColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF81C784),
  onPrimary: Colors.black,
  secondary: Color(0xFF4FC3F7),
  onSecondary: Colors.black,
  error: Color(0xFFEF5350),
  onError: Colors.black,
  surface: Color(0xFF1E1E1E),
  onSurface: Colors.white,
  tertiary: Color(0xFFFFD54F), // Warning color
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

// Your existing AirQualityColors class - REMAINS UNCHANGED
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

// Updated: AuthUiColors now includes colors specific to the LandingPage
class AuthUiColors {
  static const Color primaryGreen = Color(0xFF4CAF50); // Matches AirQualityColors.safe
  static const Color darkGreenGradient = Color(0xFF45A049); // For auth header gradient
  static const Color darkerGreenGradient = Color(0xFF388E3C); // New: for landing page hero gradient
  static const Color textDark = Color(0xFF1A1A1A);
  static const Color textGrey = Color(0xFF666666);
  static const Color backgroundLightGrey = Color(0xFFF8F9FA); // Background for benefits section
  static const Color borderGrey = Color(0xFFE9ECEF);
  static const Color disabledGreen = Color(0xFFA5D6A7);
  static const Color white = Color(0xFFFFFFFF);

  // New colors for LandingPage features/CTA
  static const Color lightGreenBackground = Color(0xFFF1F8E9); // For feature icon background
  static const Color lightGreyBorder = Color(0xFFF0F0F0);     // For feature card border
  static const Color ctaLightGrey = Color(0xFFF5F5F5);        // For CTA gradient start
}