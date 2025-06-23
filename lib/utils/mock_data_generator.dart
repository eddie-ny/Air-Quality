// import 'dart:math';
// import '../models/air_quality_data.dart';
// import '../constants/gas_thresholds.dart';
// import 'package:uuid/uuid.dart';

// /// Utility class for generating mock air quality data
// /// This is used for development and testing purposes
// class MockDataGenerator {
//   static final Random _random = Random();
//   static final Uuid _uuid = Uuid();
  
//   // Gas types to generate
//   static final List<String> _gasTypes = [
//     'CO', 'CO2', 'CH4', 'LPG', 'Smoke'
//   ];
  
//   // Generate a single air quality data record
//   static AirQualityData generateAirQualityData({
//     DateTime? timestamp,
//     String? status,
//   }) {
//     timestamp ??= DateTime.now();
    
//     // Create readings
//     Map<String, GasReading> readings = {};
//     String overallStatus = status ?? 'safe';
    
//     // Generate between 1-5 gas readings
//     final numReadings = _random.nextInt(5) + 1;
//     final selectedGases = List<String>.from(_gasTypes)..shuffle();
    
//     for (int i = 0; i < numReadings; i++) {
//       if (i >= selectedGases.length) break;
      
//       final gasName = selectedGases[i];
//       final thresholds = GasThresholds.thresholds[gasName]!;
      
//       double value;
//       String readingStatus;
      
//       // If overall status is specified, create values that match it
//       if (status != null) {
//         readingStatus = status;
        
//         if (status == 'danger') {
//           // Generate a value above the danger threshold
//           value = thresholds['danger']! + _random.nextDouble() * thresholds['danger']! * 0.5;
//         } else if (status == 'warning') {
//           // Generate a value between warning and danger threshold
//           value = thresholds['warning']! + 
//                  _random.nextDouble() * (thresholds['danger']! - thresholds['warning']!) * 0.8;
//         } else {
//           // Generate a safe value
//           value = _random.nextDouble() * thresholds['warning']! * 0.7;
//         }
//       } else {
//         // Random status based on probability
//         final statusProb = _random.nextDouble();
        
//         if (statusProb < 0.7) {
//           // 70% chance of safe
//           readingStatus = 'safe';
//           value = _random.nextDouble() * thresholds['warning']! * 0.7;
//         } else if (statusProb < 0.9) {
//           // 20% chance of warning
//           readingStatus = 'warning';
//           value = thresholds['warning']! + 
//                  _random.nextDouble() * (thresholds['danger']! - thresholds['warning']!) * 0.8;
//           if (overallStatus == 'safe') overallStatus = 'warning';
//         } else {
//           // 10% chance of danger
//           readingStatus = 'danger';
//           value = thresholds['danger']! + _random.nextDouble() * thresholds['danger']! * 0.5;
//           overallStatus = 'danger'; // Any danger reading makes overall status danger
//         }
//       }
      
//       readings[gasName] = GasReading(
//         name: gasName,
//         value: value,
//         unit: 'ppm',
//         status: readingStatus,
//         safeThreshold: thresholds['safe']!,
//         warningThreshold: thresholds['warning']!,
//         dangerThreshold: thresholds['danger']!,
//       );
//     }
    
//     // Generate recommendation based on status
//     String recommendation;
//     if (overallStatus == 'danger') {
//       final criticalGas = readings.values.firstWhere(
//         (reading) => reading.status == 'danger',
//         orElse: () => readings.values.first,
//       );
//       recommendation = GasThresholds.getRecommendation(
//         criticalGas.name, criticalGas.value, 'danger');
//     } else if (overallStatus == 'warning') {
//       final warningGas = readings.values.firstWhere(
//         (reading) => reading.status == 'warning',
//         orElse: () => readings.values.first,
//       );
//       recommendation = GasThresholds.getRecommendation(
//         warningGas.name, warningGas.value, 'warning');
//     } else {
//       recommendation = 'Air quality is good and safe. No action needed.';
//     }
    
//     return AirQualityData(
//       id: _uuid.v4(),
//       timestamp: timestamp,
//       readings: readings,
//       overallStatus: overallStatus,
//       recommendation: recommendation,
//     );
//   }
  
//   // Generate a list of historical data
//   static List<AirQualityData> generateHistoricalData({
//     required int days,
//     required int recordsPerDay,
//   }) {
//     final List<AirQualityData> result = [];
//     final now = DateTime.now();
    
//     for (int day = 0; day < days; day++) {
//       for (int record = 0; record < recordsPerDay; record++) {
//         // Create timestamp with random time during the day
//         final timestamp = now.subtract(Duration(
//           days: day,
//           hours: _random.nextInt(24),
//           minutes: _random.nextInt(60),
//         ));
        
//         // Add some randomness to status distribution
//         String? status;
//         final statusProb = _random.nextDouble();
        
//         // Make status distribution somewhat realistic
//         if (statusProb < 0.7) {
//           status = 'safe';
//         } else if (statusProb < 0.9) {
//           status = 'warning';
//         } else {
//           status = 'danger';
//         }
        
//         final data = generateAirQualityData(
//           timestamp: timestamp,
//           status: status,
//         );
        
//         result.add(data);
//       }
//     }
    
//     // Sort by timestamp descending
//     result.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    
//     return result;
//   }
// }