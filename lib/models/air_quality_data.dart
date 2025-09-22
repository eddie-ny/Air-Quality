// lib/models/air_quality_data.dart
import 'package:uuid/uuid.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // Import for Timestamp handling
import 'package:flutter/foundation.dart'; // For debugPrint, if used in model itself

class AirQualityData {
  final String id;
  final double rs;
  final double r0;

  final double? ppm; // Nullable
  final String? overallStatus; // Nullable
  final String? recommendation; // Nullable

  final DateTime timestamp;
  final DateTime? processedAt; // Nullable

  final Map<String, GasReading> readings;

  AirQualityData({
    String? id,
    required this.rs,
    required this.r0,
    this.ppm,
    this.overallStatus,
    this.recommendation,
    required this.timestamp,
    this.processedAt,
    this.readings = const {},
  }) : id = id ?? const Uuid().v4();

  AirQualityData copyWith({
    String? id,
    double? rs,
    double? r0,
    double? ppm,
    String? overallStatus,
    String? recommendation,
    DateTime? timestamp,
    DateTime? processedAt,
    Map<String, GasReading>? readings,
  }) {
    return AirQualityData(
      id: id ?? this.id,
      rs: rs ?? this.rs,
      r0: r0 ?? this.r0,
      ppm: ppm ?? this.ppm,
      overallStatus: overallStatus ?? this.overallStatus,
      recommendation: recommendation ?? this.recommendation,
      timestamp: timestamp ?? this.timestamp,
      processedAt: processedAt ?? this.processedAt,
      readings: readings ?? this.readings,
    );
  }

  factory AirQualityData.fromJson(Map<String, dynamic> json) {
    DateTime _parseTimestamp(dynamic ts) {
      if (ts == null) {
        debugPrint('AirQualityData: Null timestamp received. Using current time.');
        return DateTime.now();
      }
      
      if (ts is int) {
        if (ts == 0) {
          debugPrint('AirQualityData: Zero timestamp received. Using current time.');
          return DateTime.now();
        }
        return DateTime.fromMillisecondsSinceEpoch(ts);
      } else if (ts is Timestamp) {
        return ts.toDate();
      } else if (ts is String) {
        if (ts.isEmpty) {
          debugPrint('AirQualityData: Empty timestamp string. Using current time.');
          return DateTime.now();
        }
        try {
          return DateTime.parse(ts);
        } catch (e) {
          debugPrint('AirQualityData: Error parsing timestamp string: $e');
        }
      }
      debugPrint('AirQualityData: Unknown timestamp format: $ts (${ts.runtimeType}). Using current time.');
      return DateTime.now();
    }

    double _parseDouble(dynamic value, {double defaultValue = 0.0, String fieldName = 'unknown'}) {
      if (value == null) {
        debugPrint('AirQualityData: Null value for $fieldName. Using default: $defaultValue');
        return defaultValue;
      }
      
      if (value is num) {
        if (value.isNaN || value.isInfinite) {
          debugPrint('AirQualityData: Invalid numeric value for $fieldName (${value.toString()}). Using default: $defaultValue');
          return defaultValue;
        }
        return value.toDouble();
      }
      
      if (value is String) {
        if (value.isEmpty) {
          debugPrint('AirQualityData: Empty string for $fieldName. Using default: $defaultValue');
          return defaultValue;
        }
        try {
          double parsed = double.parse(value);
          if (parsed.isNaN || parsed.isInfinite) {
            debugPrint('AirQualityData: Invalid parsed value for $fieldName. Using default: $defaultValue');
            return defaultValue;
          }
          return parsed;
        } catch (e) {
          debugPrint('AirQualityData: Error parsing string to double for $fieldName: $e. Using default: $defaultValue');
          return defaultValue;
        }
      }
      
      debugPrint('AirQualityData: Unsupported type for $fieldName: ${value.runtimeType}. Using default: $defaultValue');
      return defaultValue;
    }

    String? _parseString(dynamic value, {String? fieldName}) {
      if (value == null) {
        return null;
      }
      
      if (value is String) {
        return value.isEmpty ? null : value;
      }
      
      // Convert other types to string if possible
      if (value is num || value is bool) {
        return value.toString();
      }
      
      if (fieldName != null) {
        debugPrint('AirQualityData: Unsupported type for $fieldName: ${value.runtimeType}');
      }
      return null;
    }

    Map<String, GasReading> _parseReadings(dynamic readingsData) {
      Map<String, GasReading> readingsMap = {};
      
      if (readingsData == null) {
        debugPrint('AirQualityData: No readings data provided');
        return readingsMap;
      }
      
      if (readingsData is! Map) {
        debugPrint('AirQualityData: Readings data is not a Map. Type: ${readingsData.runtimeType}');
        return readingsMap;
      }
      
      try {
        (readingsData as Map<String, dynamic>).forEach((key, value) {
          if (key.isEmpty) {
            debugPrint('AirQualityData: Skipping reading with empty key');
            return;
          }
          
          if (value == null) {
            debugPrint('AirQualityData: Skipping reading with null value for key: $key');
            return;
          }
          
          try {
            readingsMap[key] = GasReading.fromJson(value);
          } catch (e) {
            debugPrint('AirQualityData: Error parsing reading for key $key: $e');
            // Continue with other readings instead of failing completely
          }
        });
      } catch (e) {
        debugPrint('AirQualityData: Error processing readings: $e');
      }
      
      return readingsMap;
    }

    // Handle null or empty JSON
    if (json.isEmpty) {
      debugPrint('AirQualityData: Empty JSON data. Creating minimal instance.');
    }

    return AirQualityData(
      id: _parseString(json['id']) ?? const Uuid().v4(),
      rs: _parseDouble(json['rs'], fieldName: 'rs'), // Changed from 'Rs' to 'rs'
      r0: _parseDouble(json['r0'], defaultValue: 10000.0, fieldName: 'r0'), // Changed from 'R0' to 'r0', default to reasonable R0 value

      ppm: json['ppm'] != null ? _parseDouble(json['ppm'], fieldName: 'ppm') : null,
      overallStatus: _parseString(json['status'], fieldName: 'status'),
      recommendation: _parseString(json['recommendation'], fieldName: 'recommendation'),

      timestamp: _parseTimestamp(json['timestamp']),
      processedAt: json['processedAt'] != null ? _parseTimestamp(json['processedAt']) : null,
      readings: _parseReadings(json['readings']),
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> readingsJson = {};
    
    // Handle empty readings map
    if (readings.isNotEmpty) {
      readings.forEach((key, value) {
        if (key.isNotEmpty) { // Skip empty keys
          try {
            readingsJson[key] = value.toJson();
          } catch (e) {
            debugPrint('AirQualityData: Error serializing reading for key $key: $e');
          }
        }
      });
    }

    return {
      'id': id,
      'rs': rs, // Changed from 'Rs' to 'rs' to match Firebase format
      'r0': r0, // Changed from 'R0' to 'r0' to match Firebase format
      if (ppm != null && !ppm!.isNaN && !ppm!.isInfinite) 'ppm': ppm,
      if (overallStatus != null && overallStatus!.isNotEmpty) 'status': overallStatus,
      if (recommendation != null && recommendation!.isNotEmpty) 'recommendation': recommendation,
      'timestamp': timestamp.millisecondsSinceEpoch,
      if (processedAt != null) 'processedAt': processedAt?.millisecondsSinceEpoch,
      if (readingsJson.isNotEmpty) 'readings': readingsJson,
    };
  }

  // Enhanced criticalReading getter with better null safety
  GasReading? get criticalReading {
    if (readings.isEmpty) return null;
    
    try {
      List<GasReading> validReadings = readings.values
          .where((reading) => 
              reading.dangerThreshold > 0 && 
              !reading.value.isNaN && 
              !reading.value.isInfinite)
          .toList();
      
      if (validReadings.isEmpty) return null;
      
      validReadings.sort((a, b) {
        double aRatio = a.value / a.dangerThreshold;
        double bRatio = b.value / b.dangerThreshold;
        return bRatio.compareTo(aRatio);
      });
      
      return validReadings.first;
    } catch (e) {
      debugPrint('AirQualityData: Error getting critical reading: $e');
      return null;
    }
  }

  // Helper method to validate the data integrity
  bool get isValid {
    return id.isNotEmpty && 
           !rs.isNaN && !rs.isInfinite && 
           !r0.isNaN && !r0.isInfinite && r0 > 0 &&
           (ppm == null || (!ppm!.isNaN && !ppm!.isInfinite));
  }
}

// Enhanced GasReading class with better null-safe handling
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
    double _parseDouble(dynamic value, {double defaultValue = 0.0, String fieldName = 'unknown'}) {
      if (value == null) {
        debugPrint('GasReading: Null value for $fieldName. Using default: $defaultValue');
        return defaultValue;
      }
      
      if (value is num) {
        if (value.isNaN || value.isInfinite) {
          debugPrint('GasReading: Invalid numeric value for $fieldName. Using default: $defaultValue');
          return defaultValue;
        }
        return value.toDouble();
      }
      
      if (value is String) {
        if (value.isEmpty) {
          return defaultValue;
        }
        try {
          double parsed = double.parse(value);
          if (parsed.isNaN || parsed.isInfinite) {
            return defaultValue;
          }
          return parsed;
        } catch (e) {
          debugPrint('GasReading: Error parsing string to double for $fieldName: $e');
          return defaultValue;
        }
      }
      
      return defaultValue;
    }

    String _parseString(dynamic value, String defaultValue, {String? fieldName}) {
      if (value == null) {
        return defaultValue;
      }
      
      if (value is String) {
        return value.isEmpty ? defaultValue : value;
      }
      
      if (value is num || value is bool) {
        return value.toString();
      }
      
      if (fieldName != null) {
        debugPrint('GasReading: Unsupported type for $fieldName: ${value.runtimeType}');
      }
      return defaultValue;
    }

    return GasReading(
      name: _parseString(json['name'], 'Unknown', fieldName: 'name'),
      value: _parseDouble(json['value'], fieldName: 'value'),
      unit: _parseString(json['unit'], 'ppm', fieldName: 'unit'),
      status: _parseString(json['status'], 'safe', fieldName: 'status'),
      safeThreshold: _parseDouble(json['safeThreshold'], fieldName: 'safeThreshold'),
      warningThreshold: _parseDouble(json['warningThreshold'], fieldName: 'warningThreshold'),
      dangerThreshold: _parseDouble(json['dangerThreshold'], fieldName: 'dangerThreshold'),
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

  double get percentage {
    if (dangerThreshold <= 0 || value.isNaN || value.isInfinite || dangerThreshold.isNaN || dangerThreshold.isInfinite) {
      return 0.0;
    }
    return (value / dangerThreshold).clamp(0.0, 1.0);
  }

  // Helper method to validate the reading
  bool get isValid {
    return name.isNotEmpty &&
           !value.isNaN && !value.isInfinite &&
           !safeThreshold.isNaN && !safeThreshold.isInfinite &&
           !warningThreshold.isNaN && !warningThreshold.isInfinite &&
           !dangerThreshold.isNaN && !dangerThreshold.isInfinite &&
           unit.isNotEmpty &&
           status.isNotEmpty;
  }
}
