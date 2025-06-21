class GasThresholds {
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
    'LPG': {
      'safe': 1000.0,
      'warning': 3000.0,
      'danger': 5000.0,
    },
    'Smoke': {
      'safe': 50.0,      // proxy threshold
      'warning': 150.0,
      'danger': 300.0,
    },
    'NH3': {
      'safe': 25.0,      // short-term exposure
      'warning': 50.0,
      'danger': 100.0,   // very dangerous
    },
    'H2S': {
      'safe': 0.005,     // WHO 1-hour limit
      'warning': 0.03,   // increased risk
      'danger': 5.0,     // OSHA ceiling
    },
    'O3': {
      'safe': 0.05,      // WHO 8-hr limit
      'warning': 0.1,    // WHO 1-hr limit
      'danger': 0.2,     // Very high
    },
    'NO2': {
      'safe': 0.02,      // WHO annual avg
      'warning': 0.1,    // WHO 1-hr avg
      'danger': 0.2,     // High exposure
    },
    'VOC': {
      'safe': 0.3,       // IAQ safe
      'warning': 0.9,
      'danger': 1.5,
    },
  };

  static Map<String, double>? getThresholds(String gasName) {
    return thresholds[gasName];
  }

  static String determineStatus(String gasName, double value) {
    final gasThresholds = getThresholds(gasName);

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

  static String getRecommendation(String gasName, double value, String status) {
    switch (status.toLowerCase()) {
      case 'danger':
        return _getDangerRecommendation(gasName);
      case 'warning':
        return _getWarningRecommendation(gasName);
      case 'safe':
      default:
        return 'Air quality is good. No action needed.';
    }
  }

  static String _getDangerRecommendation(String gasName) {
    switch (gasName.toUpperCase()) {
      case 'CO':
        return 'DANGER: Carbon Monoxide is at deadly levels! Evacuate immediately and seek medical help.';
      case 'CO2':
        return 'DANGER: High Carbon Dioxide levels. Evacuate and ventilate the area immediately.';
      case 'CH4':
      case 'LPG':
        return 'DANGER: Flammable gas detected! Evacuate immediately. Do not operate electrical devices.';
      case 'SMOKE':
        return 'DANGER: Smoke levels are critical! Leave the area and alert fire services.';
      case 'H2S':
        return 'DANGER: Toxic Hydrogen Sulfide detected. Immediate evacuation required.';
      case 'O3':
      case 'NO2':
      case 'VOC':
        return 'DANGER: Dangerous air pollution levels! Use masks and evacuate if symptoms occur.';
      default:
        return 'DANGER: Hazardous air detected! Evacuate the area.';
    }
  }

  static String _getWarningRecommendation(String gasName) {
    switch (gasName.toUpperCase()) {
      case 'CO':
        return 'WARNING: Carbon Monoxide is elevated. Improve ventilation and check appliances.';
      case 'CO2':
        return 'WARNING: CO₂ levels rising. Consider ventilating the space or reducing occupants.';
      case 'CH4':
      case 'LPG':
        return 'WARNING: Flammable gas detected. Ventilate and inspect for leaks.';
      case 'SMOKE':
        return 'WARNING: Increased smoke presence. Investigate sources and ventilate.';
      case 'H2S':
        return 'WARNING: Low-level toxic gas detected. Ventilate and monitor closely.';
      case 'O3':
      case 'NO2':
        return 'WARNING: Pollutants are elevated. Limit outdoor activity.';
      case 'VOC':
        return 'WARNING: VOCs are rising. Ventilate and reduce use of chemical products.';
      default:
        return 'WARNING: Elevated gas detected. Increase airflow and stay alert.';
    }
  }
}
