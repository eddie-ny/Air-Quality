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
      if (ts is int) { return DateTime.fromMillisecondsSinceEpoch(ts); } 
      else if (ts is Timestamp) { return ts.toDate(); } 
      else if (ts is String) { try { return DateTime.parse(ts); } catch (e) { debugPrint('AirQualityData: Error parsing timestamp string: $e'); }}
      debugPrint('AirQualityData: Unknown timestamp format: $ts. Using current time.');
      return DateTime.now();
    }

    Map<String, GasReading> readingsMap = {};
    if (json['readings'] != null) {
      (json['readings'] as Map<String, dynamic>).forEach((key, value) {
        readingsMap[key] = GasReading.fromJson(value);
      });
    }

    return AirQualityData(
      id: json['id'] as String? ?? const Uuid().v4(),
      rs: (json['Rs'] as num).toDouble(),
      r0: (json['R0'] as num).toDouble(),
      
      ppm: (json['ppm'] as num?)?.toDouble(), 
      overallStatus: json['status'] as String?, 
      recommendation: json['recommendation'] as String?, 
      
      timestamp: _parseTimestamp(json['timestamp']),
      processedAt: json['processedAt'] != null ? _parseTimestamp(json['processedAt']) : null,
      readings: readingsMap,
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> readingsJson = {};
    readings.forEach((key, value) {
      readingsJson[key] = value.toJson();
    });

    return {
      'id': id,
      'Rs': rs, 
      'R0': r0, 
      if (ppm != null) 'ppm': ppm, 
      if (overallStatus != null) 'status': overallStatus, 
      if (recommendation != null) 'recommendation': recommendation,
      'timestamp': timestamp.millisecondsSinceEpoch, 
      if (processedAt != null) 'processedAt': processedAt?.millisecondsSinceEpoch,
      'readings': readingsJson,
    };
  }

  // criticalReading getter remains unchanged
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

// GasReading class remains unchanged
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