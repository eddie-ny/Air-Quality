// lib/models/air_quality_data.dart
import 'package:uuid/uuid.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // Import for Timestamp handling
import 'package:flutter/foundation.dart'; // For debugPrint, if used in model itself

class AirQualityData {
  final String id; // Unique ID from Firebase (RTDB pushId or Firestore doc ID)
  final double rs; // Raw sensor resistance (from MCU)
  final double r0; // R0 value used for calculation (from MCU)
  final double ppm; // Processed PPM from Cloud Function
  final String overallStatus; // Processed status (SAFE/WARNING/DANGER) from Cloud Function
  final String recommendation; // Processed recommendation from Cloud Function
  final DateTime timestamp; // Original sensor timestamp (from MCU)
  final DateTime processedAt; // Timestamp when processed by Cloud Function

  // Retaining readings map for backward compatibility or if future multi-gas sensors
  // are implemented and processed individually by the Cloud Function.
  final Map<String, GasReading> readings; 

  AirQualityData({
    String? id, // Optional, can be auto-generated or provided by Firebase document ID
    required this.rs,
    required this.r0,
    required this.ppm,
    required this.overallStatus,
    required this.recommendation,
    required this.timestamp,
    required this.processedAt,
    this.readings = const {}, // Default to empty map
  }) : id = id ?? const Uuid().v4(); // Auto-generate UUID if ID not provided

  factory AirQualityData.fromJson(Map<String, dynamic> json) {
    // Helper to parse timestamps from various Firebase sources
    DateTime _parseTimestamp(dynamic ts) {
      if (ts is int) { // Common for Firebase RTDB server timestamps (millisecondsSinceEpoch)
        return DateTime.fromMillisecondsSinceEpoch(ts);
      } else if (ts is Timestamp) { // Common for Firestore Timestamps
        return ts.toDate();
      } else if (ts is String) { // Fallback for ISO 8601 strings
        try {
          return DateTime.parse(ts);
        } catch (e) {
          debugPrint('AirQualityData: Error parsing timestamp string: $e');
        }
      }
      debugPrint('AirQualityData: Unknown timestamp format: $ts. Using current time.');
      return DateTime.now(); // Fallback to current time on parse error
    }

    Map<String, GasReading> readingsMap = {};
    if (json['readings'] != null) {
      (json['readings'] as Map<String, dynamic>).forEach((key, value) {
        readingsMap[key] = GasReading.fromJson(value);
      });
    }

    return AirQualityData(
      id: json['id'] as String? ?? const Uuid().v4(), // Use ID from JSON if available, else generate
      rs: (json['Rs'] as num).toDouble(), // Key 'Rs' from MCU/Cloud Function
      r0: (json['R0'] as num).toDouble(), // Key 'R0' from MCU/Cloud Function
      ppm: (json['ppm'] as num).toDouble(), // Key 'ppm' from Cloud Function processed data
      overallStatus: json['status'] as String? ?? 'unknown', // Key 'status' from Cloud Function
      recommendation: json['recommendation'] as String? ?? 'No recommendation.', // Key 'recommendation'
      timestamp: _parseTimestamp(json['timestamp']), // Original MCU timestamp
      processedAt: _parseTimestamp(json['processedAt']), // Cloud Function processing timestamp
      readings: readingsMap, // Use the parsed readings map (might be empty if only PPM is sent)
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> readingsJson = {};
    readings.forEach((key, value) {
      readingsJson[key] = value.toJson();
    });

    return {
      'id': id,
      'Rs': rs, // Include Rs
      'R0': r0, // Include R0
      'ppm': ppm, // Include ppm
      'status': overallStatus, // Use 'status' as key
      'recommendation': recommendation,
      'timestamp': timestamp.millisecondsSinceEpoch, // Store as milliseconds for RTDB compatibility
      'processedAt': processedAt.millisecondsSinceEpoch, // Store as milliseconds for RTDB compatibility
      'readings': readingsJson,
    };
  }

  // criticalReading getter can still be relevant if 'readings' map is populated.
  // If your primary data source (Cloud Function) sends a simplified AirQualityData
  // without a detailed 'readings' map, this getter might always return null.
  // It depends on your Cloud Function's output.
  GasReading? get criticalReading {
    if (readings.isEmpty) return null;

    List<GasReading> sortedReadings = readings.values.toList()
      ..sort((a, b) {
        double aRatio = a.dangerThreshold > 0 ? a.value / a.dangerThreshold : 0.0;
        double bRatio = b.dangerThreshold > 0 ? b.value / b.dangerThreshold : 0.0;
        return bRatio.compareTo(aRatio);
      });
    return sortedReadings.first;
  }
}

// GasReading class remains as you provided, it's correct for its purpose
class GasReading {
  final String name;
  final double value;
  final String unit;
  final String status;
  final double safeThreshold;
  final double warningThreshold;
  final double dangerThreshold;

  GasReading({
    required this.name,
    required this.value,
    this.unit = 'ppm',
    required this.status,
    required this.safeThreshold,
    required this.warningThreshold,
    required this.dangerThreshold,
  });

  factory GasReading.fromJson(Map<String, dynamic> json) {
    return GasReading(
      name: json['name'] as String,
      value: (json['value'] as num).toDouble(),
      unit: json['unit'] as String? ?? 'ppm',
      status: json['status'] as String? ?? 'safe',
      safeThreshold: (json['safeThreshold'] as num?)?.toDouble() ?? 0.0,
      warningThreshold: (json['warningThreshold'] as num?)?.toDouble() ?? 0.0,
      dangerThreshold: (json['dangerThreshold'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'value': value,
      'unit': unit,
      'status': status,
      'safeThreshold': safeThreshold,
      'warningThreshold': warningThreshold,
      'dangerThreshold': dangerThreshold,
    };
  }

  double get percentage =>
      dangerThreshold > 0 ? (value / dangerThreshold).clamp(0.0, 1.0) : 0.0;
}