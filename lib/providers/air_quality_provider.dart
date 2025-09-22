// lib/providers/air_quality_provider.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/air_quality_data.dart';
import '../utils/gas_thresholds.dart';
import 'settings_provider.dart';

class AirQualityProvider extends ChangeNotifier {
  final FirebaseDatabase _database = FirebaseDatabase.instance;

  DatabaseReference? _deviceRef;
  StreamSubscription<DatabaseEvent>? _dataSubscription;

  String? activeDeviceId;
  AirQualityData? currentData;
  List<AirQualityData> historyData = [];

  bool isLoading = false;
  String error = '';

  Timer? _refreshTimer;

  final SettingsProvider settingsProvider;

  AirQualityProvider({required this.settingsProvider}) {
    // Listen for refresh interval changes from settings
    settingsProvider.addListener(_applyRefreshInterval);
    _applyRefreshInterval();
  }

  // When device changes
  void setActiveDevice(String deviceId) {
    if (activeDeviceId == deviceId) return;
    activeDeviceId = deviceId;
    _subscribeToDevice(deviceId);
  }

  void _subscribeToDevice(String deviceId) {
    _dataSubscription?.cancel();
    _deviceRef = _database.ref('devices/$deviceId/data');

    // Stream live updates from Firebase
    _dataSubscription = _deviceRef!
        .limitToLast(1)
        .onValue
        .listen((event) {
      if (event.snapshot.value == null) return;
      final Map<dynamic, dynamic> raw =
          event.snapshot.value as Map<dynamic, dynamic>;

      final firstKey = raw.keys.first;
      final data = Map<String, dynamic>.from(raw[firstKey]);

      _processIncomingData(data);
    }, onError: (e) {
      error = e.toString();
      notifyListeners();
    });
  }

  void _processIncomingData(Map<String, dynamic> json) {
    try {
      final detectedReadings = _processMultiGasData(json);

      final status =
          GasThresholds.determineOverallStatus(detectedReadings);
      final recommendation =
          GasThresholds.getRecommendation(status, detectedReadings);

      currentData = AirQualityData(
        timestamp: DateTime.now(),
        overallStatus: status,
        recommendation: recommendation,
        readings: detectedReadings.map(
          (gas, value) {
            final thresholds = GasThresholds.thresholds[gas.toUpperCase()];
            return MapEntry(
              gas,
              GasReading(
                name: gas,
                value: value,
                unit: 'ppm',
                status: GasThresholds.determineStatus(gas, value),
                safeThreshold: thresholds?['safe'] ?? 0,
                warningThreshold: thresholds?['warning'] ?? 0,
                dangerThreshold: thresholds?['danger'] ?? 0,
              ),
            );
          },
        ),
      );
      notifyListeners();
    } catch (e) {
      error = 'Processing error: $e';
      notifyListeners();
    }
  }

  // Detect supported gases from JSON
  Map<String, double> _processMultiGasData(Map<String, dynamic> json) {
    final readings = <String, double>{};

    if (json.containsKey('LPG')) {
      readings['LPG'] = (json['LPG'] as num).toDouble();
    }
    if (json.containsKey('CO')) {
      readings['CO'] = (json['CO'] as num).toDouble();
    }
    if (json.containsKey('SMOKE')) {
      readings['SMOKE'] = (json['SMOKE'] as num).toDouble();
    }
    if (json.containsKey('CO2')) {
      readings['CO2'] = (json['CO2'] as num).toDouble();
    }
    if (json.containsKey('NH3')) {
      readings['NH3'] = (json['NH3'] as num).toDouble();
    }
    if (json.containsKey('CH4')) {
      readings['CH4'] = (json['CH4'] as num).toDouble();
    }
    if (json.containsKey('H2S')) {
      readings['H2S'] = (json['H2S'] as num).toDouble();
    }
    if (json.containsKey('O3')) {
      readings['O3'] = (json['O3'] as num).toDouble();
    }
    if (json.containsKey('NO2')) {
      readings['NO2'] = (json['NO2'] as num).toDouble();
    }
    if (json.containsKey('VOC')) {
      readings['VOC'] = (json['VOC'] as num).toDouble();
    }
    if (json.containsKey('SO2')) {
      readings['SO2'] = (json['SO2'] as num).toDouble();
    }

    return readings;
  }

  // Manual fetch for pull-to-refresh or startup
  Future<void> fetchLatestData() async {
    if (activeDeviceId == null) return;
    try {
      isLoading = true;
      error = '';
      notifyListeners();

      final snapshot = await _database
          .ref('devices/$activeDeviceId/data')
          .limitToLast(1)
          .get();

      if (!snapshot.exists) {
        error = 'No data found';
        isLoading = false;
        notifyListeners();
        return;
      }

      final Map<dynamic, dynamic> raw =
          snapshot.value as Map<dynamic, dynamic>;
      final firstKey = raw.keys.first;
      final data = Map<String, dynamic>.from(raw[firstKey]);

      _processIncomingData(data);

      isLoading = false;
      notifyListeners();
    } catch (e) {
      error = 'Fetch error: $e';
      isLoading = false;
      notifyListeners();
    }
  }

  // Historical data
  Future<void> fetchHistoryData() async {
    if (activeDeviceId == null) return;
    try {
      isLoading = true;
      error = '';
      notifyListeners();

      final snapshot = await _database
          .ref('devices/$activeDeviceId/data')
          .limitToLast(50)
          .get();

      if (!snapshot.exists) {
        historyData = [];
        isLoading = false;
        notifyListeners();
        return;
      }

      final Map<dynamic, dynamic> raw =
          snapshot.value as Map<dynamic, dynamic>;

      historyData = raw.entries.map((entry) {
        final data = Map<String, dynamic>.from(entry.value);
        final detectedReadings = _processMultiGasData(data);

        return AirQualityData(
          timestamp: DateTime.tryParse(data['timestamp'] ?? '') ??
              DateTime.now(),
          overallStatus:
              GasThresholds.determineOverallStatus(detectedReadings),
          recommendation:
              GasThresholds.getRecommendation(
                  GasThresholds.determineOverallStatus(detectedReadings),
                  detectedReadings),
          readings: detectedReadings.map(
            (gas, value) {
              final thresholds =
                  GasThresholds.thresholds[gas.toUpperCase()];
              return MapEntry(
                gas,
                GasReading(
                  name: gas,
                  value: value,
                  unit: 'ppm',
                  status: GasThresholds.determineStatus(gas, value),
                  safeThreshold: thresholds?['safe'] ?? 0,
                  warningThreshold: thresholds?['warning'] ?? 0,
                  dangerThreshold: thresholds?['danger'] ?? 0,
                ),
              );
            },
          ),
        );
      }).toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

      isLoading = false;
      notifyListeners();
    } catch (e) {
      error = 'History fetch error: $e';
      isLoading = false;
      notifyListeners();
    }
  }

  // Sync refresh interval with settings
  void _applyRefreshInterval() {
    _refreshTimer?.cancel();

    final interval = Duration(seconds: settingsProvider.refreshInterval);
    _refreshTimer =
        Timer.periodic(interval, (_) => fetchLatestData());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _dataSubscription?.cancel();
    settingsProvider.removeListener(_applyRefreshInterval);
    super.dispose();
  }
}
