// lib/utils/gas_thresholds.dart
import 'dart:math'; // Needed for pow function

class GasThresholds {
  // Define thresholds for various gases.
  // MQ2 is typically sensitive to LPG, Propane, Methane, Hydrogen, Smoke.
  // These thresholds should align with your sensor's characteristics and desired alert levels.
  static const Map<String, Map<String, double>> thresholds = {
    'CO': {
      'safe': 9.0,       // 8-hour WHO limit
      'warning': 25.0,   // short-term exposure
      'danger': 50.0,    // very hazardous
    },
    'CO2': {
      'safe': 1000.0,    // acceptable indoor air level
      'warning': 5000.0, // TLV
      'danger': 10000.0, // danger threshold
    },
    'CH4': {
      'safe': 1000.0,
      'warning': 3000.0,
      'danger': 5000.0,  // flammable risk
    },
    'LPG': { // Primary thresholds for MQ2's calculated PPM (from your MCU's definitions)
      'safe': 50.0,      // Match MCU's SAFE_MAX
      'warning': 100.0,  // Match MCU's WARNING_MAX
      'danger': 101.0,   // Anything above WARNING_MAX
    },
    'SMOKE': { // MQ2 also detects smoke, but same formula for LPG
      'safe': 50.0,      // proxy threshold
      'warning': 150.0,
      'danger': 300.0,
    },
    'NH3': {
      'safe': 25.0,
      'warning': 50.0,
      'danger': 100.0,
    },
    'H2S': {
      'safe': 0.005,
      'warning': 0.03,
      'danger': 5.0,
    },
    'O3': {
      'safe': 0.05,
      'warning': 0.1,
      'danger': 0.2,
    },
    'NO2': {
      'safe': 0.02,
      'warning': 0.1,
      'danger': 0.2,
    },
    'VOC': {
      'safe': 0.3,
      'warning': 0.9,
      'danger': 1.5,
    },
  };

  // PPM calculation formula (from your MCU code)
  static num calculatePPM_MQ2_LPG(double Rs, double R0) {
    if (R0 == 0) {
      return 0.0;
    }
    return 1000 * pow(Rs / R0, -2.95); 
  }

  // --- Determine Status for a single gas based on its thresholds ---
  static String determineStatus(String gasName, double value) {
    final gasThresholds = thresholds[gasName.toUpperCase()];
    if (gasThresholds == null) {
      return 'unknown';
    }

    if (value >= gasThresholds['danger']!) {
      return 'danger';
    } else if (value >= gasThresholds['warning']!) {
      return 'warning';
    } else {
      return 'safe';
    }
  }

  // --- Classify Overall Status based on a single PPM value (e.g., from MQ2) ---
  // This uses the simplified thresholds from your MCU code for overall status,
  // matching what the MCU would have done for BLE.
  static String classifyOverallPPMStatus(double ppm, double safeMax, double warningMax) {
    if (ppm <= safeMax) {
      return "SAFE";
    } else if (ppm <= warningMax) {
      return "WARNING";
    }
    return "DANGER";
  }

  // --- Get Recommendation based on overall status and main gas type ---
  static String getRecommendation(String overallStatus, double ppm, String mainGasType) {
    String gasNameUpper = mainGasType.toUpperCase();

    switch (overallStatus.toLowerCase()) {
      case 'danger':
        return _getDangerRecommendation(gasNameUpper, ppm);
      case 'warning':
        return _getWarningRecommendation(gasNameUpper, ppm);
      case 'safe':
      default:
        return 'Air quality is good. No action needed.';
    }
  }

  // --- Private Helper Methods for Specific Recommendations ---
  static String _getDangerRecommendation(String gasNameUpper, double ppm) {
    switch (gasNameUpper) {
      case 'LPG': return 'DANGER: Flammable gas detected! Evacuate immediately. Do not operate electrical devices.';
      case 'CO': return 'DANGER: Carbon Monoxide is at deadly levels! Evacuate immediately and seek medical help.';
      case 'CO2': return 'DANGER: High Carbon Dioxide levels. Evacuate and ventilate the area immediately.';
      case 'SMOKE': return 'DANGER: Smoke levels are critical! Leave the area and alert fire services.';
      case 'CH4': return 'DANGER: Methane gas detected! Evacuate immediately. Do not operate electrical devices.';
      case 'H2S': return 'DANGER: Toxic Hydrogen Sulfide detected. Immediate evacuation required.';
      case 'O3': return 'DANGER: Dangerous Ozone levels! Use masks and evacuate if symptoms occur.';
      case 'NO2': return 'DANGER: Dangerous Nitrogen Dioxide levels! Use masks and evacuate if symptoms occur.';
      case 'VOC': return 'DANGER: Dangerous VOC levels! Use masks and evacuate if symptoms occur.';
      case 'NH3': return 'DANGER: Hazardous Ammonia levels! Evacuate immediately.';
      default: return 'DANGER: Hazardous air detected! Evacuate the area immediately.';
    }
  }

  static String _getWarningRecommendation(String gasNameUpper, double ppm) {
    switch (gasNameUpper) {
      case 'LPG': return 'WARNING: Flammable gas detected. Ventilate and inspect for leaks.';
      case 'CO': return 'WARNING: Carbon Monoxide is elevated. Improve ventilation and check appliances.';
      case 'CO2': return 'WARNING: CO₂ levels rising. Consider ventilating the space or reducing occupants.';
      case 'SMOKE': return 'WARNING: Increased smoke presence. Investigate sources and ventilate.';
      case 'CH4': return 'WARNING: Methane gas detected. Ventilate and inspect for leaks.';
      case 'H2S': return 'WARNING: Low-level toxic gas detected. Ventilate and monitor closely.';
      case 'O3': return 'WARNING: Ozone levels are elevated. Limit outdoor activity.';
      case 'NO2': return 'WARNING: Nitrogen Dioxide levels are elevated. Limit outdoor activity.';
      case 'VOC': return 'WARNING: VOCs are rising. Ventilate and reduce use of chemical products.';
      case 'NH3': return 'WARNING: Ammonia levels are elevated. Increase airflow and stay alert.';
      default: return 'WARNING: Elevated gas detected. Increase airflow and stay alert.';
    }
  }
}