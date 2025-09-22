import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/air_quality_data.dart';
import '../services/firebase_service.dart';
import '../services/esp32_service.dart';
import '../services/notification_service.dart';
import '../providers/settings_provider.dart';
import '../constants/gas_thresholds.dart';

class AirQualityProvider with ChangeNotifier {
  final FirebaseService _firebaseService;
  final ESP32Service _esp32Service;
  final NotificationService _notificationService;
  final SettingsProvider _settingsProvider;

  AirQualityData? _currentData;
  List<AirQualityData> _historyData = [];
  bool _isLoading = false;
  String _error = '';
  Timer? _refreshTimer;
  StreamSubscription<AirQualityData?>? _firebaseRawDataSubscription;
  String? _activeDeviceId;

  AirQualityData? get currentData => _currentData;
  List<AirQualityData> get historyData => _historyData;
  bool get isLoading => _isLoading;
  String get error => _error;
  String? get activeDeviceId => _activeDeviceId;

  AirQualityProvider(
    this._settingsProvider,
    this._firebaseService,
    this._esp32Service,
    this._notificationService,
  ) {
    debugPrint('AQProvider: Initializing AirQualityProvider with all dependencies.');
    _settingsProvider.addListener(_onSettingsChanged);
    _onSettingsChanged();
  }

  void setActiveDevice(String? deviceId) {
    if (_activeDeviceId == deviceId) {
      debugPrint('AQProvider: setActiveDevice: Device already active or null. No change.');
      return;
    }

    _activeDeviceId = deviceId;
    _currentData = null;
    _historyData = [];
    _error = '';
    notifyListeners();

    debugPrint('AQProvider: Active device set to: $activeDeviceId');

    if (deviceId != null) {
      _startFirebaseRawDataListener();
      _startFirebaseRawDataRefreshTimer(); // Now restarts the timer when device is set
    } else {
      _firebaseRawDataSubscription?.cancel();
      _firebaseRawDataSubscription = null;
      _refreshTimer?.cancel(); // Stop timer if device is cleared
    }
  }

  void _onSettingsChanged() {
    debugPrint('AQProvider: Settings changed. Reconfiguring data refresh.');
    _startFirebaseRawDataRefreshTimer();
    applyDataRetentionSetting();
  }

  void _startFirebaseRawDataRefreshTimer() {
    debugPrint('AQProvider: _startFirebaseRawDataRefreshTimer START');
    _refreshTimer?.cancel();
    debugPrint('AQProvider: Existing Firebase refresh timer cancelled.');

    if (_activeDeviceId == null) {
      debugPrint('AQProvider: No active device ID. Firebase timer not started.');
      return;
    }

    final int refreshIntervalSeconds = _settingsProvider.settings.refreshInterval;
    debugPrint('AQProvider: Getting refresh interval from settings: $refreshIntervalSeconds seconds.');

    if (refreshIntervalSeconds > 0) {
      _refreshTimer = Timer.periodic(Duration(seconds: refreshIntervalSeconds), (_) {
        debugPrint('AQProvider: Firebase raw data refresh timer triggered. Re-ensuring Firebase listener.');
        _startFirebaseRawDataListener();
      });
      debugPrint('AQProvider: New Firebase raw data refresh timer started ($refreshIntervalSeconds seconds interval).');
    } else {
      debugPrint('AQProvider: Refresh interval is 0 or less, Firebase timer not started.');
      _refreshTimer = null;
    }

    debugPrint('AQProvider: _startFirebaseRawDataRefreshTimer END');
  }

  void _startFirebaseRawDataListener() {
    _firebaseRawDataSubscription?.cancel();

    if (_activeDeviceId == null) {
      debugPrint('AQProvider: No active device ID to listen to Firebase for.');
      _currentData = null;
      notifyListeners();
      return;
    }

    debugPrint('AQProvider: Starting Firebase RAW data listener for device: $_activeDeviceId.');

    _firebaseRawDataSubscription = _firebaseService
        .getLatestRawAirQualityDataStream(_activeDeviceId!)
        .listen((rawFirebaseData) async {
      if (rawFirebaseData != null) {
        debugPrint('AQProvider: Firebase RAW data update received for $_activeDeviceId.');

        final num calculatedPpm =
            GasThresholds.calculatePPM_MQ2_LPG(rawFirebaseData.rs, rawFirebaseData.r0);

        final String overallStatus = GasThresholds.classifyOverallPPMStatus(
          calculatedPpm.toDouble(),
          GasThresholds.thresholds['LPG']!['safe']!,
          GasThresholds.thresholds['LPG']!['warning']!,
        );

        final String recommendation = GasThresholds.getRecommendation(
          overallStatus,
          calculatedPpm.toDouble(),
          'LPG',
        );

        final processedData = rawFirebaseData.copyWith(
          ppm: calculatedPpm.toDouble(),
          overallStatus: overallStatus,
          recommendation: recommendation,
          processedAt: DateTime.now(),
        );

        _currentData = processedData;
        _error = '';
        notifyListeners();

        debugPrint('AQProvider: Firebase RAW data processed to PPM=${processedData.ppm}, Status=${processedData.overallStatus}');

        await _firebaseService.saveProcessedData(processedData, _activeDeviceId!);
        await _firebaseService.updateLatestProcessedStatus(processedData, _activeDeviceId!);

        _checkAndSendAlerts(processedData);
      } else {
        _currentData = null;
        _error = 'No recent RAW data for this device from Firebase.';
        notifyListeners();
        debugPrint('AQProvider: Firebase RAW data update received: No data for $_activeDeviceId.');
      }
    }, onError: (e) {
      _error = 'Error from Firebase RAW data stream: $e';
      _currentData = null;
      notifyListeners();
      debugPrint('AQProvider: Firebase RAW data stream error: $e');
    });
  }

  Future<void> fetchLatestData() async {
    debugPrint('AQProvider: fetchLatestData called. Ensuring Firebase RAW data listener is active for device: $_activeDeviceId.');
    _isLoading = true;
    _error = '';
    notifyListeners();

    _startFirebaseRawDataListener();

    await Future.delayed(const Duration(milliseconds: 500));
    _isLoading = false;
    notifyListeners();
    debugPrint('AQProvider: fetchLatestData (initial check) complete.');
  }

  Future<void> fetchHistoryData({int days = 7}) async {
    debugPrint('AQProvider: fetchHistoryData START - days: $days, device: $_activeDeviceId');

    if (_activeDeviceId == null) {
      _error = 'No active device selected to fetch history for.';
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
          await _firebaseService.getHistoricalRawAirQualityData(_activeDeviceId!, startDate, endDate);

      _historyData = rawHistory.map((rawDataPoint) {
        final num calculatedPpm =
            GasThresholds.calculatePPM_MQ2_LPG(rawDataPoint.rs, rawDataPoint.r0);
        final String overallStatus = GasThresholds.classifyOverallPPMStatus(
          calculatedPpm.toDouble(),
          GasThresholds.thresholds['LPG']!['safe']!,
          GasThresholds.thresholds['LPG']!['warning']!,
        );
        final String recommendation =
            GasThresholds.getRecommendation(overallStatus, calculatedPpm.toDouble(), 'LPG');

        return rawDataPoint.copyWith(
          ppm: calculatedPpm.toDouble(),
          overallStatus: overallStatus,
          recommendation: recommendation,
          processedAt: DateTime.now(),
        );
      }).toList();

      _error = '';
    } catch (e) {
      debugPrint('AQProvider: fetchHistoryData - CAUGHT ERROR: $e');
      _error = 'Failed to fetch history data: ${e.toString()}';
    } finally {
      _isLoading = false;
      notifyListeners();
      debugPrint('AQProvider: fetchHistoryData END.');
    }
  }

  void _checkAndSendAlerts(AirQualityData data) {
    debugPrint('AQProvider: _checkAndSendAlerts START');

    if (!_settingsProvider.settings.notificationsEnabled) {
      debugPrint('AQProvider: _checkAndSendAlerts - Notifications are disabled in settings. Skipping alerts.');
      return;
    }

    if (data.overallStatus == null || data.recommendation == null) {
      debugPrint('AQProvider: _checkAndSendAlerts - Missing processed data for alerts. Skipping.');
      return;
    }

    debugPrint('AQProvider: _checkAndSendAlerts - Notifications enabled. Checking status: ${data.overallStatus}.');

    if (data.overallStatus!.toLowerCase() == 'danger') {
      _notificationService.showNotification(
        title: 'Dangerous Air Quality Detected!',
        body: data.recommendation!,
        type: NotificationType.danger,
        payload: 'danger_alert_${data.timestamp.millisecondsSinceEpoch}',
        playSound: _settingsProvider.settings.soundEnabled,
        vibrate: _settingsProvider.settings.vibrationEnabled,
      );
    } else if (data.overallStatus!.toLowerCase() == 'warning') {
      _notificationService.showNotification(
        title: 'Air Quality Warning',
        body: data.recommendation!,
        type: NotificationType.warning,
        payload: 'warning_alert_${data.timestamp.millisecondsSinceEpoch}',
        playSound: _settingsProvider.settings.soundEnabled,
        vibrate: _settingsProvider.settings.vibrationEnabled,
      );
    } else {
      debugPrint('AQProvider: _checkAndSendAlerts - Status is safe, no alerts needed.');
    }

    debugPrint('AQProvider: _checkAndSendAlerts END');
  }

  Future<void> applyDataRetentionSetting() async {
    final retentionDays = _settingsProvider.settings.dataRetentionDays;
    debugPrint('AQProvider: Applying data retention setting. Deleting data older than $retentionDays days.');

    if (retentionDays > 0) {
      try {
        await _firebaseService.deleteOldData(retentionDays);
        debugPrint('AQProvider: Old data deleted successfully.');
      } catch (e) {
        debugPrint('AQProvider: Failed to delete old data: $e');
        _error = 'Failed to delete old history data: ${e.toString()}';
        notifyListeners();
      }
    } else {
      debugPrint('AQProvider: Data retention set to 0 or less, skipping data deletion.');
    }
  }

  @override
  void dispose() {
    debugPrint('AQProvider: Disposing AirQualityProvider. Cancelling all subscriptions and removing settings listener.');
    _refreshTimer?.cancel();
    _firebaseRawDataSubscription?.cancel();
    _settingsProvider.removeListener(_onSettingsChanged);
    super.dispose();
  }
}
