// lib/utils/gas_thresholds.dart
import 'dart:math'; // Needed for pow function

class GasThresholds {
  // Define thresholds for various gases based on international safety standards
  // Values are in ppm (parts per million) unless otherwise noted
  static const Map<String, Map<String, double>> thresholds = {
    'CO': {
      'safe': 9.0,       // WHO 8-hour average guideline
      'warning': 30.0,   // OSHA 8-hour TWA
      'danger': 400.0,   // IDLH (Immediately Dangerous to Life or Health)
    },
    'CO2': {
      'safe': 1000.0,    // ASHRAE indoor air quality standard
      'warning': 5000.0, // OSHA 8-hour TWA
      'danger': 40000.0, // IDLH level
    },
    'CH4': { // Methane
      'safe': 1000.0,    // Below detection threshold
      'warning': 25000.0, // 50% of LEL (Lower Explosive Limit)
      'danger': 50000.0,  // LEL - fire/explosion risk
    },
    'LPG': { // Liquefied Petroleum Gas (Propane/Butane)
      'safe': 1000.0,    // Safe detection level
      'warning': 10000.0, // 50% of LEL  
      'danger': 20000.0,  // LEL - fire/explosion risk
    },
    'SMOKE': { // Particulate matter proxy
      'safe': 50.0,      // Moderate air quality
      'warning': 150.0,   // Unhealthy for sensitive groups
      'danger': 300.0,    // Hazardous air quality
    },
    'NH3': { // Ammonia
      'safe': 25.0,      // OSHA 8-hour TWA
      'warning': 35.0,   // OSHA STEL (15-min)
      'danger': 300.0,   // IDLH level
    },
    'H2S': { // Hydrogen Sulfide
      'safe': 10.0,      // OSHA 8-hour TWA
      'warning': 15.0,   // OSHA STEL (15-min)
      'danger': 100.0,   // IDLH level
    },
    'O3': { // Ozone
      'safe': 0.05,      // WHO 8-hour guideline
      'warning': 0.1,    // OSHA 8-hour TWA
      'danger': 5.0,     // IDLH level
    },
    'NO2': { // Nitrogen Dioxide
      'safe': 0.05,      // WHO annual average
      'warning': 1.0,    // OSHA STEL (15-min)
      'danger': 20.0,    // IDLH level
    },
    'VOC': { // Volatile Organic Compounds (general)
      'safe': 0.3,       // Low VOC environment
      'warning': 3.0,    // Moderate concern level
      'danger': 25.0,    // High concern level
    },
    'SO2': { // Sulfur Dioxide
      'safe': 0.04,      // WHO 24-hour guideline
      'warning': 2.0,    // OSHA 8-hour TWA
      'danger': 100.0,   // IDLH level
    },
  };

  // Gas sensor calculation formulas
  // ------------------------------
  // Add MQ5 formulas instead
static num calculatePPM_MQ5_LPG(double Rs, double R0) {
  if (R0 == 0) return 0.0;
  // MQ5 typical LPG curve: PPM = a * (Rs/R0)^b
  // Example coefficients from datasheet: a=1000, b=-2.7 (approximate)
  return 1000 * pow(Rs / R0, -2.7);
}

static num calculatePPM_MQ5_CH4(double Rs, double R0) {
  if (R0 == 0) return 0.0;
  // Methane (CH4) detection curve for MQ5, approx values
  return 1200 * pow(Rs / R0, -2.6);
}

static num calculatePPM_MQ5_CO(double Rs, double R0) {
  if (R0 == 0) return 0.0;
  // Carbon monoxide curve for MQ5 (approx)
  return 800 * pow(Rs / R0, -1.7);
}

  // MQ9 formulas
  static num calculatePPM_MQ9_CO(double Rs, double R0) {
    if (R0 == 0) return 0.0;
    // MQ9 formula for CO: Based on datasheet curve
    // PPM = 613.9 * (Rs/R0)^(-1.179)
    double ratio = Rs / R0;
    return 613.9 * pow(ratio, -1.179);
  }

  static num calculatePPM_MQ9_CH4(double Rs, double R0) {
    if (R0 == 0) return 0.0;
    // MQ9 formula for Methane (CH4) sensing
    // Typical curve: PPM = 3000 * (Rs/R0)^(-2.0) (placeholder if no exact datasheet)
    double ratio = Rs / R0;
    return 3000 * pow(ratio, -2.0);
  }

  // MQ135 formulas (unchanged)
  static num calculatePPM_MQ135_CO2(double Rs, double R0) {
    if (R0 == 0) return 0.0;
    return 116.6020682 * pow(Rs / R0, -2.769034857);
  }

  static num calculatePPM_MQ135_NH3(double Rs, double R0) {
    if (R0 == 0) return 0.0;
    return 102.2 * pow(Rs / R0, -2.473);
  }

  // Determine status for a single gas based on its thresholds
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

  // Multi-gas analysis - determine worst status from multiple readings
  static String determineOverallStatus(Map<String, double> gasReadings) {
    String worstStatus = 'safe';
    int worstLevel = 0; // safe=0, warning=1, danger=2

    gasReadings.forEach((gasName, value) {
      String status = determineStatus(gasName, value);
      int level = _getStatusLevel(status);
      
      if (level > worstLevel) {
        worstLevel = level;
        worstStatus = status;
      }
    });

    return worstStatus;
  }

  static int _getStatusLevel(String status) {
    switch (status.toLowerCase()) {
      case 'danger': return 2;
      case 'warning': return 1;
      case 'safe': 
      default: return 0;
    }
  }

  // Legacy method for single PPM classification (backwards compatibility)
  static String classifyOverallPPMStatus(double ppm, double safeMax, double warningMax) {
    if (ppm <= safeMax) {
      return "safe";
    } else if (ppm <= warningMax) {
      return "warning";
    }
    return "danger";
  }

  // Get comprehensive recommendation based on gas readings
  static String getRecommendation(String overallStatus, Map<String, double> gasReadings) {
    switch (overallStatus.toLowerCase()) {
      case 'danger':
        return _getDangerRecommendation(gasReadings);
      case 'warning':
        return _getWarningRecommendation(gasReadings);
      case 'safe':
      default:
        return 'Air quality is good. All gas levels are within safe limits.';
    }
  }

  // Legacy single-gas recommendation method
  static String getSingleGasRecommendation(String overallStatus, double ppm, String mainGasType) {
    String gasNameUpper = mainGasType.toUpperCase();

    switch (overallStatus.toLowerCase()) {
      case 'danger':
        return _getSingleGasDangerRecommendation(gasNameUpper, ppm);
      case 'warning':
        return _getSingleGasWarningRecommendation(gasNameUpper, ppm);
      case 'safe':
      default:
        return 'Air quality is good. ${gasNameUpper} levels are safe.';
    }
  }

  // Private helper methods (unchanged)
  static String _getDangerRecommendation(Map<String, double> gasReadings) {
    List<String> dangerousGases = [];
    
    gasReadings.forEach((gasName, value) {
      if (determineStatus(gasName, value) == 'danger') {
        dangerousGases.add(gasName.toUpperCase());
      }
    });

    if (dangerousGases.isEmpty) return 'DANGER: Hazardous air detected! Evacuate immediately.';

    if (dangerousGases.contains('CO')) {
      return 'DANGER: Deadly carbon monoxide levels! Evacuate immediately and seek medical attention.';
    } else if (dangerousGases.contains('H2S')) {
      return 'DANGER: Toxic hydrogen sulfide detected! Evacuate immediately and use breathing protection.';
    } else if (dangerousGases.contains('LPG') || dangerousGases.contains('CH4')) {
      return 'DANGER: Explosive gas detected! Evacuate immediately. Do not use electrical devices or open flames.';
    } else if (dangerousGases.contains('NH3')) {
      return 'DANGER: Toxic ammonia levels! Evacuate and use breathing protection.';
    } else {
      return 'DANGER: Multiple hazardous gases detected! Evacuate the area immediately.';
    }
  }

  static String _getWarningRecommendation(Map<String, double> gasReadings) {
    List<String> warningGases = [];
    
    gasReadings.forEach((gasName, value) {
      String status = determineStatus(gasName, value);
      if (status == 'warning' || status == 'danger') {
        warningGases.add(gasName.toUpperCase());
      }
    });

    if (warningGases.isEmpty) return 'WARNING: Elevated gas levels detected. Increase ventilation.';

    return 'WARNING: Elevated levels of ${warningGases.join(', ')} detected. ' +
           'Increase ventilation, monitor closely, and consider evacuating if levels rise.';
  }

  static String _getSingleGasDangerRecommendation(String gasNameUpper, double ppm) {
    switch (gasNameUpper) {
      case 'LPG': return 'DANGER: Explosive LPG detected! Evacuate immediately. No electrical devices or flames.';
      case 'CO': return 'DANGER: Deadly carbon monoxide! Evacuate immediately and seek medical attention.';
      case 'CO2': return 'DANGER: Dangerous CO₂ levels! Evacuate and ventilate immediately.';
      case 'SMOKE': return 'DANGER: Critical smoke levels! Evacuate and contact fire services.';
      case 'CH4': return 'DANGER: Explosive methane! Evacuate immediately. No electrical devices or flames.';
      case 'H2S': return 'DANGER: Toxic hydrogen sulfide! Evacuate with breathing protection.';
      case 'O3': return 'DANGER: Hazardous ozone levels! Use masks and evacuate if symptoms occur.';
      case 'NO2': return 'DANGER: Dangerous nitrogen dioxide! Use masks and evacuate.';
      case 'VOC': return 'DANGER: Dangerous volatile compounds! Evacuate and use breathing protection.';
      case 'NH3': return 'DANGER: Toxic ammonia! Evacuate immediately with breathing protection.';
      case 'SO2': return 'DANGER: Toxic sulfur dioxide! Evacuate with breathing protection.';
      default: return 'DANGER: Hazardous ${gasNameUpper} detected! Evacuate immediately.';
    }
  }

  static String _getSingleGasWarningRecommendation(String gasNameUpper, double ppm) {
    switch (gasNameUpper) {
      case 'LPG': return 'WARNING: LPG detected. Ventilate area and check for leaks immediately.';
      case 'CO': return 'WARNING: Carbon monoxide elevated. Improve ventilation and check appliances.';
      case 'CO2': return 'WARNING: CO₂ levels rising. Increase ventilation or reduce occupancy.';
      case 'SMOKE': return 'WARNING: Smoke detected. Investigate source and improve ventilation.';
      case 'CH4': return 'WARNING: Methane detected. Ventilate area and inspect for gas leaks.';
      case 'H2S': return 'WARNING: Hydrogen sulfide detected. Ventilate and monitor closely.';
      case 'O3': return 'WARNING: Elevated ozone. Limit outdoor activities and improve air filtration.';
      case 'NO2': return 'WARNING: Elevated nitrogen dioxide. Limit outdoor activities and ventilate.';
      case 'VOC': return 'WARNING: Elevated volatile compounds. Ventilate and reduce chemical product use.';
      case 'NH3': return 'WARNING: Ammonia detected. Increase ventilation and monitor levels.';
      case 'SO2': return 'WARNING: Sulfur dioxide detected. Increase ventilation and limit exposure.';
      default: return 'WARNING: Elevated ${gasNameUpper}. Increase ventilation and monitor closely.';
    }
  }
}
