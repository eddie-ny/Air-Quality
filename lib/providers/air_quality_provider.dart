import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/air_quality_data.dart';
import '../services/firebase_service.dart';
import '../services/esp32_service.dart';
import '../services/notification_service.dart';
import '../providers/settings_provider.dart';
import '../constants/gas_thresholds.dart';
import '../helpers/air_quality_notification_helper.dart';
import '../helpers/local_device_storage.dart';


class AirQualityProvider extends ChangeNotifier {
  final FirebaseService _firebaseService;
  final ESP32Service _esp32Service;
  final NotificationService _notificationService;
  final SettingsProvider _settingsProvider;

  final AirQualityNotificationHelper _notificationHelper =
      AirQualityNotificationHelper();

  DateTime? _lastNotificationTime;
  String? _lastNotificationStatus;
  static const Duration _notificationCooldown = Duration(minutes: 1);

  AirQualityData? _currentData;
  List<AirQualityData> _historyData = [];
  bool _isLoading = false;
  String _error = '';
  Timer? _refreshTimer;
  StreamSubscription<AirQualityData?>? _firebaseRawDataSubscription;

  String? _activeDeviceId;
  String? _activeMacAddress;

  Set<String> _detectedSensors = {'MQ9'};
  String _primaryGasType = 'CO';

  // Track current refresh interval to prevent unnecessary timer restarts
  int _currentRefreshInterval = 0;

  // Track sensor waiting status
  bool _isWaitingForSensorReadings = false;
  DateTime? _lastSensorWaitingNotification;
  static const Duration _sensorWaitingNotificationCooldown = Duration(
    minutes: 1,
  );

  AirQualityData? get currentData => _currentData;
  List<AirQualityData> get historyData => _historyData;
  bool get isLoading => _isLoading;
  String get error => _error;
  String? get activeDeviceId => _activeDeviceId;
  String? get activeMacAddress => _activeMacAddress;
  Set<String> get detectedSensors => _detectedSensors;
  String get primaryGasType => _primaryGasType;
  bool get isWaitingForSensorReadings => _isWaitingForSensorReadings;

  String? get _normalizedDeviceId => _activeDeviceId?.toLowerCase();

  AirQualityProvider(
    this._settingsProvider,
    this._firebaseService,
    this._esp32Service,
    this._notificationService,
  ) {
    debugPrint('AQProvider: Initializing AirQualityProvider.');
    _settingsProvider.addListener(_onSettingsChanged);

    // Restore saved device on startup
  _restoreActiveDevice();

  }

 Future<void> _restoreActiveDevice() async {
  final savedDeviceId = await LocalDeviceStorage.getDeviceId();
  final savedMac = await LocalDeviceStorage.getMacAddress();

  if (savedDeviceId != null && savedMac != null) {
    setActiveDevice(savedDeviceId, savedMac);
  }
}

  void setActiveDevice(String? deviceId, [String? macAddress]) {
  if (deviceId == null) return;
  if (_activeDeviceId == deviceId) return;

  _activeDeviceId = deviceId;
  _activeMacAddress = macAddress;

  // Persist device to local storage
  if (deviceId.isNotEmpty && macAddress != null && macAddress.isNotEmpty) {
    LocalDeviceStorage.saveDevice(deviceId, macAddress);
  }

  _currentData = null;
  _historyData = [];
  _error = '';
  _isWaitingForSensorReadings = false;

  _autoDetectSensors(deviceId, macAddress);

  notifyListeners();

  _startFirebaseRawDataListener();
  _startFirebaseRawDataRefreshTimer();
}


  void _autoDetectSensors(String deviceId, String? macAddress) {
    final deviceIdLower = deviceId.toLowerCase();
    _detectedSensors.clear();

    if (deviceIdLower.contains('MQ5') || deviceIdLower.contains('multi')) {
      _detectedSensors.addAll(['MQ5']);
      _primaryGasType = 'LPG';
    }

    if (deviceIdLower.contains('mq135') || deviceIdLower.contains('air')) {
      _detectedSensors.addAll(['MQ135']);
      _primaryGasType = 'CO2';
    }

    if (_detectedSensors.isEmpty) {
      _detectedSensors.add('MQ9');
      _primaryGasType = 'CO';
    }
  }

  void configureSensors(Set<String> sensors, String primaryGas) {
    _detectedSensors = sensors;
    _primaryGasType = primaryGas;
    notifyListeners();
  }

  Future<void> clearActiveDevice() async {
  _firebaseRawDataSubscription?.cancel();
  _refreshTimer?.cancel();
  _activeDeviceId = null;
  _activeMacAddress = null;
  _currentData = null;
  _historyData = [];
  _error = '';
  _detectedSensors = {'MQ9'};
  _primaryGasType = 'CO';
  _isWaitingForSensorReadings = false;

  await LocalDeviceStorage.clearDevice(); // clear saved MAC

  notifyListeners();
}


  void _onSettingsChanged() {
    _startFirebaseRawDataRefreshTimer();
    applyDataRetentionSetting();
  }

  void _startFirebaseRawDataRefreshTimer() {
    final int refreshIntervalSeconds =
        _settingsProvider.settings.refreshInterval;

    // Only restart the timer if the interval actually changed
    if (_refreshTimer != null &&
        refreshIntervalSeconds == _currentRefreshInterval) {
      return;
    }

    _refreshTimer?.cancel();
    _currentRefreshInterval = refreshIntervalSeconds;

    if (_normalizedDeviceId == null || refreshIntervalSeconds <= 0) return;

    // Immediately fetch latest data when interval changes
    _startFirebaseRawDataListener();

    _refreshTimer = Timer.periodic(Duration(seconds: refreshIntervalSeconds), (
      _,
    ) {
      _startFirebaseRawDataListener();
    });
  }

  void _startFirebaseRawDataListener() {
    _firebaseRawDataSubscription?.cancel();
    _firebaseRawDataSubscription = null;

    if (_normalizedDeviceId == null) {
      _currentData = null;
      _isWaitingForSensorReadings = false;
      notifyListeners();
      return;
    }

    try {
      _firebaseRawDataSubscription = _firebaseService
          .getLatestRawAirQualityDataStream(_normalizedDeviceId!)
          .listen(
            (rawFirebaseData) async {
              try {
                if (rawFirebaseData != null) {
                  if (rawFirebaseData.sensorStatus != SensorStatus.normal) {
                    final errorData = rawFirebaseData.copyWithSensorStatus();
                    _currentData = errorData;
                    _error =
                        errorData.recommendation ?? 'Sensor issue detected';
                    _isWaitingForSensorReadings = false;
                    notifyListeners();

                    try {
                      await _firebaseService.saveProcessedData(
                        errorData,
                        _normalizedDeviceId!,
                      );
                      await _firebaseService.updateLatestProcessedStatus(
                        errorData,
                        _normalizedDeviceId!,
                      );
                    } catch (_) {}

                    await _notifyDeviceError(
                      errorData.recommendation ?? 'Sensor malfunction detected',
                    );
                    return;
                  }

                  if (rawFirebaseData.rs == 0) {
                    // Set waiting for sensor readings state
                    _isWaitingForSensorReadings = true;
                    _currentData = _createWaitingForSensorData(rawFirebaseData);
                    _error = '';

                    debugPrint(
                      'AQProvider: Rs = 0, waiting for sensor readings.',
                    );

                    // Send notification about waiting for sensor readings
                    await _notifySensorWaiting();

                    notifyListeners();
                    return; // Don't process or save to Firebase
                  }

                  // Normal processing when Rs > 0
                  _isWaitingForSensorReadings = false;
                  final processedData = _processMultiGasData(rawFirebaseData);

                  _currentData = processedData;
                  _error = '';
                  notifyListeners();

                  try {
                    await _firebaseService.saveProcessedData(
                      processedData,
                      _normalizedDeviceId!,
                    );
                    await _firebaseService.updateLatestProcessedStatus(
                      processedData,
                      _normalizedDeviceId!,
                    );
                  } catch (_) {}

                  _checkAndSendAlerts(processedData);
                } else {
                  _currentData = null;
                  _error = 'No recent RAW data for this device from Firebase.';
                  _isWaitingForSensorReadings = false;
                  notifyListeners();
                }
              } catch (inner) {
                _error = 'Error processing sensor data: ${inner.toString()}';
                _isWaitingForSensorReadings = false;
                notifyListeners();
              }
            },
            onError: (e) {
              _error = 'Error from Firebase stream: $e';
              _currentData = null;
              _isWaitingForSensorReadings = false;
              notifyListeners();
            },
          );
    } catch (e) {
      _error = 'Failed to start Firebase listener: $e';
      _isWaitingForSensorReadings = false;
      notifyListeners();
    }
  }

  /// Create a special AirQualityData object for waiting state
  AirQualityData _createWaitingForSensorData(AirQualityData rawData) {
    return rawData.copyWith(
      ppm: 0,
      overallStatus: 'waiting',
      recommendation:
          'Waiting for sensor readings. Please ensure the device is properly connected and sensors are warming up.',
      processedAt: DateTime.now(),
      readings: {},
    );
  }

  /// Send notification about waiting for sensor readings
  Future<void> _notifySensorWaiting() async {
    if (!_settingsProvider.settings.notificationsEnabled) return;

    final now = DateTime.now();

    // Check cooldown for sensor waiting notifications
    if (_lastSensorWaitingNotification != null &&
        now.difference(_lastSensorWaitingNotification!) <
            _sensorWaitingNotificationCooldown) {
      return;
    }

    _lastSensorWaitingNotification = now;

    await _notificationService.showNotification(
      title: '⏳ Waiting for Sensor Readings',
      body:
          'Device connected but waiting for sensor data. Please ensure sensors are properly connected and warming up.',
      type: NotificationType.info,
      payload: 'sensor_waiting_${now.millisecondsSinceEpoch}',
      playSound: false, // Don't play sound for waiting status
      vibrate: false, // Don't vibrate for waiting status
    );
  }

  AirQualityData _processMultiGasData(AirQualityData rawData) {
    final rs = rawData.rs;
    final r0 = rawData.r0;

    Map<String, double> gasReadings = {};
    Map<String, GasReading> readings = {};

    // -------- MQ9 --------
    if (_detectedSensors.contains('MQ9')) {
      gasReadings['CO'] = rs > 0
          ? GasThresholds.calculatePPM_MQ9_CO(rs, r0).toDouble()
          : 0.0;
      gasReadings['CH4'] = rs > 0
          ? GasThresholds.calculatePPM_MQ9_CH4(rs, r0).toDouble()
          : 0.0;

      gasReadings.forEach((gasName, ppm) {
        final thresholds = GasThresholds.thresholds[gasName];
        if (thresholds != null) {
          readings[gasName] = GasReading(
            name: gasName,
            value: ppm,
            unit: 'ppm',
            status: GasThresholds.determineStatus(gasName, ppm),
            safeThreshold: thresholds['safe']!,
            warningThreshold: thresholds['warning']!,
            dangerThreshold: thresholds['danger']!,
          );
        }
      });
    }

    // -------- MQ5 --------
    if (_detectedSensors.contains('MQ5')) {
      gasReadings['LPG'] = rs > 0
          ? GasThresholds.calculatePPM_MQ5_LPG(rs, r0).toDouble()
          : 0.0;
      gasReadings['CO'] = rs > 0
          ? GasThresholds.calculatePPM_MQ5_CO(rs, r0).toDouble()
          : 0.0;
      gasReadings['CH4'] = rs > 0
          ? GasThresholds.calculatePPM_MQ5_CH4(rs, r0).toDouble()
          : 0.0;

      gasReadings.forEach((gasName, ppm) {
        final thresholds = GasThresholds.thresholds[gasName];
        if (thresholds != null) {
          readings[gasName] = GasReading(
            name: gasName,
            value: ppm,
            unit: 'ppm',
            status: rs > 0
                ? GasThresholds.determineStatus(gasName, ppm)
                : 'waiting',
            safeThreshold: thresholds['safe']!,
            warningThreshold: thresholds['warning']!,
            dangerThreshold: thresholds['danger']!,
          );
        }
      });
    }

    // -------- MQ135 --------
    if (_detectedSensors.contains('MQ135')) {
      gasReadings['CO2'] = rs > 0
          ? GasThresholds.calculatePPM_MQ135_CO2(rs, r0).toDouble()
          : 0.0;
      gasReadings['NH3'] = rs > 0
          ? GasThresholds.calculatePPM_MQ135_NH3(rs, r0).toDouble()
          : 0.0;

      ['CO2', 'NH3'].forEach((gasName) {
        final ppm = gasReadings[gasName]!;
        final thresholds = GasThresholds.thresholds[gasName];
        if (thresholds != null) {
          readings[gasName] = GasReading(
            name: gasName,
            value: ppm,
            unit: 'ppm',
            status: rs > 0
                ? GasThresholds.determineStatus(gasName, ppm)
                : 'waiting',
            safeThreshold: thresholds['safe']!,
            warningThreshold: thresholds['warning']!,
            dangerThreshold: thresholds['danger']!,
          );
        }
      });
    }

    // Determine overall status
    final overallStatus = rs > 0
        ? GasThresholds.determineOverallStatus(gasReadings)
        : 'waiting';

    final recommendation = rs > 0
        ? GasThresholds.getRecommendation(overallStatus, gasReadings)
        : 'Waiting for sensor readings. Please ensure the device is properly connected and warming up.';

    final primaryPpm = gasReadings[_primaryGasType] ?? gasReadings.values.first;

    return rawData.copyWith(
      ppm: primaryPpm,
      overallStatus: overallStatus,
      recommendation: recommendation,
      processedAt: DateTime.now(),
      readings: readings,
    );
  }

  Future<void> fetchLatestData() async {
    _isLoading = true;
    _error = '';
    notifyListeners();
    _startFirebaseRawDataListener();
    await Future.delayed(const Duration(milliseconds: 500));
    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchHistoryData({int days = 7}) async {
    if (_normalizedDeviceId == null) {
      _error = 'No active device selected.';
      notifyListeners();
      return;
    }

    try {
      _isLoading = true;
      _error = '';
      notifyListeners();

      final endDate = DateTime.now();
      final startDate = endDate.subtract(Duration(days: days));

      final List<AirQualityData> rawHistory = await _firebaseService
          .getHistoricalRawAirQualityData(
            _normalizedDeviceId!,
            startDate,
            endDate,
          );

      final filtered = rawHistory.where((d) => d.rs != 0).toList();

      _historyData = filtered.map((rawDataPoint) {
        return _processMultiGasData(rawDataPoint);
      }).toList();

      _historyData.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      _error = '';
    } catch (e) {
      _error = 'Failed to fetch history data: ${e.toString()}';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _checkAndSendAlerts(AirQualityData data) {
    if (!_settingsProvider.settings.notificationsEnabled) return;
    if (data.overallStatus == null || data.recommendation == null) return;

    final now = DateTime.now();
    final currentStatus = data.overallStatus!.toLowerCase();

    // Don't send alerts for waiting status
    if (currentStatus == 'waiting') return;

    // Only send for warning or danger
    if (currentStatus != 'danger' && currentStatus != 'warning') return;

    // Check cooldown: send notification if more than 1 min passed since last
    if (_lastNotificationTime == null ||
        now.difference(_lastNotificationTime!) >= _notificationCooldown ||
        _lastNotificationStatus != currentStatus) {
      _lastNotificationTime = now;
      _lastNotificationStatus = currentStatus;

      // Build the notification title
      String title = currentStatus == 'danger'
          ? 'DANGER: Hazardous Air Quality!'
          : 'WARNING: Air Quality Alert';

      final criticalReading = data.criticalReading;
      if (criticalReading != null) {
        title = currentStatus == 'danger'
            ? 'DANGER: ${criticalReading.name} Hazard Detected!'
            : 'WARNING: Elevated ${criticalReading.name}';
      }

      _notificationService.showNotification(
        title: title,
        body: data.recommendation!,
        type: currentStatus == 'danger'
            ? NotificationType.danger
            : NotificationType.warning,
        payload:
            '${currentStatus}_alert_${data.timestamp.millisecondsSinceEpoch}',
        playSound: _settingsProvider.settings.soundEnabled,
        vibrate: _settingsProvider.settings.vibrationEnabled,
      );
    }
  }

  Future<void> notifyDeviceConnected(String deviceId) async {
    await _notificationHelper.notifyDeviceStatus(
      status: 'connected',
      deviceId: deviceId,
    );
  }

  Future<void> notifyDeviceDisconnected([String? message]) async {
    await _notificationHelper.notifyDeviceStatus(
      status: 'disconnected',
      message: message,
    );
  }

  Future<void> notifyDeviceError(String errorMessage) async {
    await _notificationHelper.notifyDeviceStatus(
      status: 'error',
      message: errorMessage,
    );
  }

  Future<void> _notifyDeviceError(String errorMessage) async {
    if (_settingsProvider.settings.notificationsEnabled) {
      _notificationService.showNotification(
        title: 'Sensor Error',
        body: errorMessage,
        type: NotificationType.warning,
        payload: 'sensor_error_${DateTime.now().millisecondsSinceEpoch}',
        playSound: _settingsProvider.settings.soundEnabled,
        vibrate: _settingsProvider.settings.vibrationEnabled,
      );
    }
  }

  Future<void> testNotification() async {
    await NotificationService().showTestNotification();
  }

  void clearNotificationHistory() {
    _notificationHelper.clearNotificationHistory();
  }

  Future<void> applyDataRetentionSetting() async {
    final retentionDays = _settingsProvider.settings.dataRetentionDays;

    if (retentionDays > 0) {
      try {
        await _firebaseService.deleteOldData(retentionDays);
      } catch (e) {
        _error = 'Failed to delete old history data: ${e.toString()}';
        notifyListeners();
      }
    }
  }

  GasReading? getGasReading(String gasName) {
    return _currentData?.readings[gasName.toUpperCase()];
  }

  Map<String, GasReading> get allGasReadings => _currentData?.readings ?? {};
  String get currentAirQualityStatus =>
      _currentData?.overallStatus?.toLowerCase() ?? 'unknown';
  bool get hasDangerousLevels => currentAirQualityStatus == 'danger';
  bool get hasWarningLevels =>
      currentAirQualityStatus == 'warning' || hasDangerousLevels;
  GasReading? get criticalGasReading => _currentData?.criticalReading;

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _firebaseRawDataSubscription?.cancel();
    _settingsProvider.removeListener(_onSettingsChanged);
    super.dispose();
  }
}
