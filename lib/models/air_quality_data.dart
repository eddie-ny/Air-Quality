import 'package:uuid/uuid.dart';

class AirQualityData {
  final String id;
  final DateTime timestamp;
  final Map<String, GasReading> readings;
  final String overallStatus;
  final String recommendation;

  AirQualityData({
    String? id,
    required this.timestamp,
    required this.readings,
    required this.overallStatus,
    required this.recommendation,
  }) : id = id ?? const Uuid().v4();

  factory AirQualityData.fromJson(Map<String, dynamic> json) {
    Map<String, GasReading> readingsMap = {};

    if (json['readings'] != null) {
      (json['readings'] as Map<String, dynamic>).forEach((key, value) {
        readingsMap[key] = GasReading.fromJson(value);
      });
    }

    return AirQualityData(
      id: json['id'] as String?,
      timestamp: DateTime.parse(json['timestamp'] as String),
      readings: readingsMap,
      overallStatus: json['overallStatus'] as String? ?? 'safe',
      recommendation: json['recommendation'] as String? ?? 'Air quality is good.',
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> readingsJson = {};
    readings.forEach((key, value) {
      readingsJson[key] = value.toJson();
    });

    return {
      'id': id,
      'timestamp': timestamp.toIso8601String(),
      'readings': readingsJson,
      'overallStatus': overallStatus,
      'recommendation': recommendation,
    };
  }

  // NEW getter to return the most critical gas reading (highest danger level)
  GasReading? get criticalReading {
    if (readings.isEmpty) return null;

    // Sort readings by value relative to dangerThreshold descending
    List<GasReading> sortedReadings = readings.values.toList()
      ..sort((a, b) {
        double aRatio = a.dangerThreshold > 0 ? a.value / a.dangerThreshold : 0.0;
        double bRatio = b.dangerThreshold > 0 ? b.value / b.dangerThreshold : 0.0;
        return bRatio.compareTo(aRatio);
      });

    return sortedReadings.first;
  }
}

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
