// This file contains threshold values for various gases.
// Values are based on standard safety guidelines and can be adjusted as needed.

class GasThresholds {
  // Carbon Monoxide (CO) thresholds in ppm
  static const Map<String, Map<String, double>> thresholds = {
    'CO': {
      'safe': 9.0,       // Below 9 ppm is generally safe
      'warning': 35.0,   // 9-35 ppm is moderate concern
      'danger': 70.0,    // Above 70 ppm is dangerous
    },
    'CO2': {
      'safe': 1000.0,    // Below 1000 ppm is generally safe
      'warning': 2000.0, // 1000-2000 ppm is moderate concern
      'danger': 5000.0,  // Above 5000 ppm is dangerous
    },
    'CH4': {
      'safe': 1000.0,    // Below 1000 ppm is generally safe
      'warning': 5000.0, // 1000-5000 ppm is moderate concern
      'danger': 10000.0, // Above 10000 ppm is dangerous
    },
    'LPG': {
      'safe': 1000.0,    // Below 1000 ppm is generally safe
      'warning': 2000.0, // 1000-2000 ppm is moderate concern
      'danger': 5000.0,  // Above 5000 ppm is dangerous
    },
    'Smoke': {
      'safe': 100.0,     // Below 100 ppm is generally safe
      'warning': 300.0,  // 100-300 ppm is moderate concern
      'danger': 500.0,   // Above 500 ppm is dangerous
    },
    'NH3': {
      'safe': 25.0,      // Below 25 ppm is generally safe
      'warning': 50.0,   // 25-50 ppm is moderate concern
      'danger': 300.0,   // Above 300 ppm is dangerous
    },
    'H2S': {
      'safe': 5.0,       // Below 5 ppm is generally safe
      'warning': 20.0,   // 5-20 ppm is moderate concern
      'danger': 100.0,   // Above 100 ppm is dangerous
    },
    'O3': {
      'safe': 0.05,      // Below 0.05 ppm is generally safe
      'warning': 0.1,    // 0.05-0.1 ppm is moderate concern
      'danger': 0.3,     // Above 0.3 ppm is dangerous
    },
    'NO2': {
      'safe': 0.1,       // Below 0.1 ppm is generally safe
      'warning': 1.0,    // 0.1-1.0 ppm is moderate concern
      'danger': 5.0,     // Above 5.0 ppm is dangerous
    },
    'VOC': {
      'safe': 0.3,       // Below 0.3 ppm is generally safe
      'warning': 1.0,    // 0.3-1.0 ppm is moderate concern
      'danger': 3.0,     // Above 3.0 ppm is dangerous
    },
  };
  
  // Get threshold values for a specific gas
  static Map<String, double>? getThresholds(String gasName) {
    return thresholds[gasName];
  }
  
  // Determine status based on gas value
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
  
  // Get recommendations based on gas and value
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
  
  // Get danger recommendations
  static String _getDangerRecommendation(String gasName) {
    switch (gasName.toUpperCase()) {
      case 'CO':
        return 'DANGER: High levels of Carbon Monoxide detected! Evacuate immediately, ventilate the area, and call emergency services.';
      case 'CO2':
        return 'DANGER: High levels of Carbon Dioxide detected! Evacuate the area immediately and ventilate thoroughly.';
      case 'CH4':
        return 'DANGER: High Methane levels detected! Evacuate immediately due to explosion risk. Do not use electrical devices.';
      case 'LPG':
        return 'DANGER: High LPG levels detected! Evacuate immediately, do not use any electrical devices, and call emergency services.';
      case 'SMOKE':
        return 'DANGER: High smoke levels detected! Evacuate immediately and call fire emergency services.';
      default:
        return 'DANGER: Hazardous gas levels detected! Evacuate the area immediately and ventilate thoroughly.';
    }
  }
  
  // Get warning recommendations
  static String _getWarningRecommendation(String gasName) {
    switch (gasName.toUpperCase()) {
      case 'CO':
        return 'WARNING: Elevated Carbon Monoxide levels. Open windows to ventilate and check potential sources.';
      case 'CO2':
        return 'WARNING: Elevated Carbon Dioxide levels. Improve ventilation and reduce occupancy if possible.';
      case 'CH4':
        return 'WARNING: Elevated Methane levels. Check for gas leaks and improve ventilation.';
      case 'LPG':
        return 'WARNING: Elevated LPG levels. Check for gas leaks, improve ventilation, and avoid open flames.';
      case 'SMOKE':
        return 'WARNING: Elevated smoke levels. Check for sources of smoke and improve ventilation.';
      default:
        return 'WARNING: Elevated gas levels detected. Improve ventilation and monitor the situation.';
    }
  }
}