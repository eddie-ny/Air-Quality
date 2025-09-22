
import 'package:flutter/material.dart';

// This file will hold ALL fixed color constants for the app
class AppColors {
  // Air Quality Status Colors
  static const Color safe = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFFC107);
  static const Color danger = Color(0xFFF44336);

  // General UI/Authentication Colors
  static const Color primaryGreen = Color(0xFF4CAF50); // Same as 'safe'
  static const Color darkGreenAuthGradient = Color(0xFF45A049);
  static const Color textDark = Color(0xFF1A1A1A);
  static const Color textGrey = Color(0xFF666666);
  static const Color backgroundLightGrey = Color(0xFFF8F9FA);
  static const Color borderGrey = Color(0xFFE9ECEF);
  static const Color disabledGreen = Color(0xFFA5D6A7);
  static const Color white = Color(0xFFFFFFFF);

  // Utility methods (can stay here as they rely on these constants)
  static Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'safe': return safe;
      case 'warning': return warning;
      case 'danger': return danger;
      default: return safe;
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