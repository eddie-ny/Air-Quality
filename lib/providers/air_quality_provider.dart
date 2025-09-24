import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/air_quality_data.dart';
import '../services/firebase_service.dart';
import '../services/esp32_service.dart';
import '../services/notification_service.dart';
import '../providers/settings_provider.dart';
import '../constants/gas_thresholds.dart';
// Removed local_device_storage import - not available in system
import '../helpers/air_quality_notification_helper.dart';

class AirQualityProvider extends ChangeNotifier {
  final FirebaseService _firebaseService;
  final ESP32Service _esp32Service;
  final NotificationService _notificationService;
  final SettingsProvider _settingsProvider;

  final AirQualityNotificationHelper _notificationHelper = 
      AirQualityNotificationHelper();

  DateTime? _lastNotificationTime;
  String? _lastNotificationStatus;
  static const Duration _notificationCooldown = Duration(minutes: 5);

  AirQualityData? _currentData;
  List<AirQualityData> _historyData = [];
  bool _isLoading = false;
  String _error = '';
  Timer? _refreshTimer;
  StreamSubscription<AirQualityData?>? _firebaseRawDataSubscription;

  String? _activeDeviceId;
  String? _activeMacAddress;
  
  // Device capabilities - detected sensors
  Set<String> _detectedSensors = {'MQ2'}; // Default to MQ2
  String _primaryGasType = 'LPG'; // Default primary detection

  AirQualityData? get currentData => _currentData;
  List<AirQualityData> get historyData => _historyData;
  bool get isLoading => _isLoading;
  String get error => _error;
  String? get activeDeviceId => _activeDeviceId;
  String? get activeMacAddress => _activeMacAddress;
  Set<String> get detectedSensors => _detectedSensors;
  String get primaryGasType => _primaryGasType;

  String? get _normalizedDeviceId => _activeDeviceId?.toLowerCase();

  AirQualityProvider(
    this._settingsProvider,
    this._firebaseService,
    this._esp32Service,
    this._notificationService,
  ) {
    debugPrint('AQProvider: Initializing AirQualityProvider.');
    _settingsProvider.addListener(_onSettingsChanged);
  }

  Future<void> _restoreActiveDevice() async {
    // Local device storage not available - devices will need to be set manually
    debugPrint('AQProvider: Local device storage not available. Device must be set manually.');
  }

  void setActiveDevice(String? deviceId, [String? macAddress]) {
    if (deviceId == null) {
      debugPrint('AQProvider: setActiveDevice called with null. Ignored.');
      return;
    }

    if (_activeDeviceId == deviceId) {
      debugPrint('AQProvider: Device already active.');
      return;
    }

    _activeDeviceId = deviceId;
    _activeMacAddress = macAddress;
    _currentData = null;
    _historyData = [];
    _error = '';
    
    // Auto-detect sensors based on device ID or MAC if available
    _autoDetectSensors(deviceId, macAddress);
    
    notifyListeners();

    debugPrint('AQProvider: Active device set to $_activeDeviceId (MAC: $_activeMacAddress)');
    debugPrint('AQProvider: Detected sensors: $_detectedSensors, Primary gas: $_primaryGasType');

    // Note: Local device storage not available - device won't persist between sessions

    _startFirebaseRawDataListener();
    _startFirebaseRawDataRefreshTimer();
  }

  void _autoDetectSensors(String deviceId, String? macAddress) {
    // Auto-detect sensors based on device naming or MAC address patterns
    // This is a placeholder - you might have device configuration stored somewhere
    
    final deviceIdLower = deviceId.toLowerCase();
    _detectedSensors.clear();
    
    if (deviceIdLower.contains('mq2') || deviceIdLower.contains('multi')) {
      _detectedSensors.addAll(['MQ2']);
      _primaryGasType = 'LPG';
    }
    
    if (deviceIdLower.contains('mq135') || deviceIdLower.contains('air')) {
      _detectedSensors.addAll(['MQ135']);
      _primaryGasType = 'CO2';
    }
    
    if (deviceIdLower.contains('combo') || deviceIdLower.contains('multi')) {
      _detectedSensors.addAll(['MQ2', 'MQ135']);
      _primaryGasType = 'LPG'; // Primary detection
    }
    
    // Default fallback
    if (_detectedSensors.isEmpty) {
      _detectedSensors.add('MQ2');
      _primaryGasType = 'LPG';
    }
    
    debugPrint('AQProvider: Auto-detected sensors: $_detectedSensors for device: $deviceId');
  }

  // Manual sensor configuration
  void configureSensors(Set<String> sensors, String primaryGas) {
    _detectedSensors = sensors;
    _primaryGasType = primaryGas;
    notifyListeners();
    debugPrint('AQProvider: Manually configured sensors: $_detectedSensors, Primary: $_primaryGasType');
  }

  Future<void> clearActiveDevice() async {
    debugPrint('AQProvider: Clearing active device.');
    _firebaseRawDataSubscription?.cancel();
    _firebaseRawDataSubscription = null;
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _activeDeviceId = null;
    _activeMacAddress = null;
    _currentData = null;
    _historyData = [];
    _error = '';
    _detectedSensors = {'MQ2'};
    _primaryGasType = 'LPG';
    notifyListeners();
  }

  void _onSettingsChanged() {
    _startFirebaseRawDataRefreshTimer();
    applyDataRetentionSetting();
  }

  void _startFirebaseRawDataRefreshTimer() {
    _refreshTimer?.cancel();

    if (_normalizedDeviceId == null) return;

    final int refreshIntervalSeconds = _settingsProvider.settings.refreshInterval;

    if (refreshIntervalSeconds > 0) {
      _refreshTimer = Timer.periodic(Duration(seconds: refreshIntervalSeconds), (_) {
        _startFirebaseRawDataListener();
      });
    }
  }

  void _startFirebaseRawDataListener() {
    _firebaseRawDataSubscription?.cancel();
    _firebaseRawDataSubscription = null;

    if (_normalizedDeviceId == null) {
      _currentData = null;
      notifyListeners();
      return;
    }

    try {
      _firebaseRawDataSubscription = _firebaseService
          .getLatestRawAirQualityDataStream(_normalizedDeviceId!)
          .listen((rawFirebaseData) async {
        try {
          if (rawFirebaseData != null) {
            // Check sensor status first
            if (rawFirebaseData.sensorStatus != SensorStatus.normal) {
              // Handle sensor issues
              final errorData = rawFirebaseData.copyWithSensorStatus();
              _currentData = errorData;
              _error = errorData.recommendation ?? 'Sensor issue detected';
              notifyListeners();
              
              // Save sensor error status
              try {
                await _firebaseService.saveProcessedData(errorData, _normalizedDeviceId!);
                await _firebaseService.updateLatestProcessedStatus(errorData, _normalizedDeviceId!);
              } catch (e) {
                debugPrint('AQProvider: Failed to save sensor error data: $e');
              }
              
              // Notify user of sensor issue
              await _notifyDeviceError(errorData.recommendation ?? 'Sensor malfunction detected');
              return;
            }
            
            // Process normal sensor data
            final processedData = _processMultiGasData(rawFirebaseData);
            
            _currentData = processedData;
            _error = '';
            notifyListeners();

            // Save processed data
            try {
              await _firebaseService.saveProcessedData(processedData, _normalizedDeviceId!);
              await _firebaseService.updateLatestProcessedStatus(processedData, _normalizedDeviceId!);
            } catch (e) {
              debugPrint('AQProvider: Failed to save processed data: $e');
            }

            _checkAndSendAlerts(processedData);
          } else {
            _currentData = null;
            _error = 'No recent RAW data for this device from Firebase.';
            notifyListeners();
          }
        } catch (inner) {
          debugPrint('AQProvider: Error handling Firebase data: $inner');
          _error = 'Error processing sensor data: ${inner.toString()}';
          notifyListeners();
        }
      }, onError: (e) {
        _error = 'Error from Firebase stream: $e';
        _currentData = null;
        notifyListeners();
      });
    } catch (e) {
      _error = 'Failed to start Firebase listener: $e';
      notifyListeners();
    }
  }

  AirQualityData _processMultiGasData(AirQualityData rawData) {
    final rs = rawData.rs;
    final r0 = rawData.r0;
    
    Map<String, double> gasReadings = {};
    Map<String, GasReading> readings = {};
    
    // Process based on detected sensors
    if (_detectedSensors.contains('MQ2')) {
      // MQ2 can detect multiple gases
      gasReadings['LPG'] = GasThresholds.calculatePPM_MQ2_LPG(rs, r0).toDouble();
      gasReadings['CO'] = GasThresholds.calculatePPM_MQ2_CO(rs, r0).toDouble();
      gasReadings['SMOKE'] = GasThresholds.calculatePPM_MQ2_SMOKE(rs, r0).toDouble();
      
      // Create detailed readings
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
    
    if (_detectedSensors.contains('MQ135')) {
      // MQ135 for air quality gases
      gasReadings['CO2'] = GasThresholds.calculatePPM_MQ135_CO2(rs, r0).toDouble();
      gasReadings['NH3'] = GasThresholds.calculatePPM_MQ135_NH3(rs, r0).toDouble();
      
      // Create detailed readings
      ['CO2', 'NH3'].forEach((gasName) {
        final ppm = gasReadings[gasName]!;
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
    
    // Determine overall status from all gas readings
    final overallStatus = GasThresholds.determineOverallStatus(gasReadings);
    final recommendation = GasThresholds.getRecommendation(overallStatus, gasReadings);
    
    // Get primary gas value for backward compatibility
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

      final List<AirQualityData> rawHistory =
          await _firebaseService.getHistoricalRawAirQualityData(_normalizedDeviceId!, startDate, endDate);

      _historyData = rawHistory.map((rawDataPoint) {
        return _processMultiGasData(rawDataPoint);
      }).toList();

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

    // Check cooldown period to prevent spam
    if (_lastNotificationTime != null && 
        _lastNotificationStatus == currentStatus &&
        now.difference(_lastNotificationTime!) < _notificationCooldown) {
      return; // Skip - too soon and same status
    }

    // Send notification for danger or warning levels
    if (currentStatus == 'danger' || currentStatus == 'warning') {
      _lastNotificationTime = now;
      _lastNotificationStatus = currentStatus;
      
      // Get critical gas info for better notification
      String title = currentStatus == 'danger' 
          ? 'DANGER: Hazardous Air Quality!' 
          : 'WARNING: Air Quality Alert';
          
      // Add critical gas info if available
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
        payload: '${currentStatus}_alert_${data.timestamp.millisecondsSinceEpoch}',
        playSound: _settingsProvider.settings.soundEnabled,
        vibrate: _settingsProvider.settings.vibrationEnabled,
      );
    }
  }

  // Method to handle device connection notifications
  Future<void> notifyDeviceConnected(String deviceId) async {
    await _notificationHelper.notifyDeviceStatus(
      status: 'connected',
      deviceId: deviceId,
    );
  }

  // Method to handle device disconnection notifications
  Future<void> notifyDeviceDisconnected([String? message]) async {
    await _notificationHelper.notifyDeviceStatus(
      status: 'disconnected',
      message: message,
    );
  }

  // Method to handle device error notifications
  Future<void> notifyDeviceError(String errorMessage) async {
    await _notificationHelper.notifyDeviceStatus(
      status: 'error',
      message: errorMessage,
    );
  }

  // Internal method for sensor-specific error notifications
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

  // Method for manual notification testing
  Future<void> testNotification() async {
    await NotificationService().showTestNotification();
  }

  // Method to clear notification history
  void clearNotificationHistory() {
    _notificationHelper.clearNotificationHistory();
  }

  // Apply data retention settings by deleting old data
  Future<void> applyDataRetentionSetting() async {
    final retentionDays = _settingsProvider.settings.dataRetentionDays;

    if (retentionDays > 0) {
      try {
        await _firebaseService.deleteOldData(retentionDays);
        debugPrint('AQProvider: Successfully deleted data older than $retentionDays days');
      } catch (e) {
        _error = 'Failed to delete old history data: ${e.toString()}';
        debugPrint('AQProvider: Error deleting old data: $e');
        notifyListeners();
      }
    }
  }

  // Get gas reading by name from current data
  GasReading? getGasReading(String gasName) {
    return _currentData?.readings[gasName.toUpperCase()];
  }

  // Get all gas readings from current data
  Map<String, GasReading> get allGasReadings {
    return _currentData?.readings ?? {};
  }

  // Get current overall air quality status
  String get currentAirQualityStatus {
    return _currentData?.overallStatus?.toLowerCase() ?? 'unknown';
  }

  // Check if any gas is at dangerous levels
  bool get hasDangerousLevels {
    return currentAirQualityStatus == 'danger';
  }

  // Check if any gas is at warning levels
  bool get hasWarningLevels {
    return currentAirQualityStatus == 'warning' || hasDangerousLevels;
  }

  // Get the most critical gas reading
  GasReading? get criticalGasReading {
    return _currentData?.criticalReading;
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _firebaseRawDataSubscription?.cancel();
    _settingsProvider.removeListener(_onSettingsChanged);
    super.dispose();
  }
}