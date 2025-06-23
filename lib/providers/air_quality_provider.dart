import 'dart:async'; // For StreamSubscription and Timer
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart'; // Ensure this is imported for context.read or Provider.of
import '../models/air_quality_data.dart';
import '../services/firebase_service.dart'; // Import FirebaseService
import '../services/esp32_service.dart'; // Import ESP32Service
import '../services/notification_service.dart'; // Ensure NotificationType is accessible here too
import '../providers/settings_provider.dart';

class AirQualityProvider with ChangeNotifier {
  final FirebaseService _firebaseService;
  final ESP32Service _esp32Service;
  final NotificationService _notificationService; // Assuming NotificationService is also provided/singleton
  final SettingsProvider _settingsProvider;

  AirQualityData? _currentData;
  List<AirQualityData> _historyData = [];
  bool _isLoading = false;
  String _error = '';
  Timer? _refreshTimer; // For Firebase RTDB/Cloud Function driven updates
  StreamSubscription<AirQualityData?>? _bleDataSubscription; // For continuous BLE updates
  StreamSubscription<AirQualityData?>? _firebaseDataSubscription; // For continuous Firebase RTDB updates

  String? _activeDeviceId; // Device ID of the currently active device (selected by user)

  AirQualityData? get currentData => _currentData;
  List<AirQualityData> get historyData => _historyData;
  bool get isLoading => _isLoading;
  String get error => _error;
  String? get activeDeviceId => _activeDeviceId; // Expose active device ID

  // Constructor now accepts all necessary services via dependency injection
  AirQualityProvider(this._settingsProvider, this._firebaseService, this._esp32Service, this._notificationService) {
    debugPrint('AQProvider: Initializing AirQualityProvider with all dependencies.');
    _settingsProvider.addListener(_onSettingsChanged);
    _onSettingsChanged(); // Initial setup for timer based on settings

    // Listen to BLE data stream from ESP32Service IF there's a connected device
    // This typically happens after a device is selected/connected in DeviceProvider
    // but the listener itself is set up here.
    // _startListeningToBLEData(); // This is called by setActiveDevice when a device is chosen
  }

  // New method to set the active device. Call this from DeviceProvider or a UI widget.
  void setActiveDevice(String? deviceId) {
    if (_activeDeviceId == deviceId) {
      debugPrint('AQProvider: setActiveDevice: Device already active or null. No change.');
      return;
    }
    _activeDeviceId = deviceId;
    _currentData = null; // Clear old data for new device
    _historyData = [];
    _error = '';
    notifyListeners();

    debugPrint('AQProvider: Active device set to: $activeDeviceId');

    // Manage BLE connection and Firebase RTDB data stream for this active device
    if (deviceId != null) {
      // Connect to BLE device if not already connected
      _esp32Service.connectToDeviceById(deviceId).then((connected) {
        if (connected) {
          debugPrint('AQProvider: Successfully connected to active device via BLE.');
          _startListeningToBLEData(); // Start BLE data stream
        } else {
          debugPrint('AQProvider: Failed to connect to active device via BLE.');
          _bleDataSubscription?.cancel(); // Cancel BLE listener if connection failed
          _bleDataSubscription = null;
        }
      });
      _startFirebaseRealtimeDataListener(); // Always start Firebase listener for primary data
    } else {
      // No active device, disconnect BLE and cancel all subscriptions
      _esp32Service.disconnectFromDevice();
      _bleDataSubscription?.cancel();
      _bleDataSubscription = null;
      _firebaseDataSubscription?.cancel();
      _firebaseDataSubscription = null;
    }
  }

  void _onSettingsChanged() {
    debugPrint('AQProvider: Settings changed. Reconfiguring data refresh.');
    _startFirebaseRealtimeDataRefreshTimer(); // Restart timer for Firebase updates
    applyDataRetentionSetting(); // Apply data retention if setting changes
  }

  // --- Firebase Realtime Database Data Refresh Timer ---
  // This timer ensures the primary Firebase RTDB stream is active and can trigger updates.
  void _startFirebaseRealtimeDataRefreshTimer() {
    debugPrint('AQProvider: _startFirebaseRealtimeDataRefreshTimer START');
    _refreshTimer?.cancel(); // Cancel existing timer
    debugPrint('AQProvider: Existing Firebase refresh timer cancelled.');

    final int refreshIntervalSeconds = _settingsProvider.settings.refreshInterval;
    debugPrint('AQProvider: Getting refresh interval from settings: $refreshIntervalSeconds seconds.');

    if (refreshIntervalSeconds > 0) {
      _refreshTimer = Timer.periodic(Duration(seconds: refreshIntervalSeconds), (_) {
        debugPrint('AQProvider: Firebase refresh timer triggered. Re-ensuring Firebase listener.');
        _startFirebaseRealtimeDataListener(); // Ensure listener is always active
      });
      debugPrint('AQProvider: New Firebase refresh timer started ($refreshIntervalSeconds seconds interval).');
    } else {
      debugPrint('AQProvider: Refresh interval is 0 or less, Firebase timer not started.');
      _refreshTimer = null;
    }
    debugPrint('AQProvider: _startFirebaseRealtimeDataRefreshTimer END');
  }

  // --- Firebase Realtime Database Stream Listener for Current Data ---
  // This listener provides continuous updates to _currentData from the Cloud Function's output.
  void _startFirebaseRealtimeDataListener() {
    _firebaseDataSubscription?.cancel(); // Cancel old listener
    if (_activeDeviceId == null) {
      debugPrint('AQProvider: No active device ID to listen to Firebase for.');
      _currentData = null;
      notifyListeners();
      return;
    }

    debugPrint('AQProvider: Starting Firebase RTDB listener for device: $_activeDeviceId.');
    _firebaseDataSubscription = _firebaseService.getLatestProcessedAirQualityDataStream(_activeDeviceId!)
        .listen((data) {
          if (data != null) {
            _currentData = data;
            _error = '';
            notifyListeners();
            debugPrint('AQProvider: Firebase RTDB update received for $_activeDeviceId: PPM=${data.ppm}'); // data.ppm now exists
            _checkAndSendAlerts(data); // Check alerts based on processed data
          } else {
            _currentData = null;
            _error = 'No recent processed data for this device from Firebase.';
            notifyListeners();
            debugPrint('AQProvider: Firebase RTDB update received: No data for $_activeDeviceId.');
          }
        }, onError: (e) { // Correct error handling for .listen
          _error = 'Error from Firebase RTDB stream: $e';
          _currentData = null;
          notifyListeners();
          debugPrint('AQProvider: Firebase RTDB stream error: $e');
        });
  }

  // --- BLE Data Stream Listener for Local Updates ---
  // This listener updates _currentData based on direct BLE communication.
  // It runs in parallel with Firebase RTDB stream. You decide priority.
  void _startListeningToBLEData() {
    _bleDataSubscription?.cancel(); // Cancel any existing BLE subscription
    if (_esp32Service.getConnectedDevice() == null) {
      debugPrint('AQProvider: No BLE device connected for stream. Skipping BLE data listener.');
      notifyListeners();
      return;
    }

    debugPrint('AQProvider: Starting BLE data stream listener.');
    _bleDataSubscription = _esp32Service.onDataReceived.listen((data) {
      if (data != null) {
        _currentData = data; // Update currentData from BLE (taking precedence for "live")
        _error = '';
        notifyListeners();
        debugPrint('AQProvider: BLE data update received: PPM=${data.ppm}'); // data.ppm now exists
      } else {
        debugPrint('AQProvider: BLE data stream received null/empty data.');
      }
    }, onError: (e) { // Correct error handling for .listen
      debugPrint('AQProvider: Error from BLE data stream: $e');
    });
  }

  // This method's role shifts. It primarily ensures listeners are active for the active device.
  Future<void> fetchLatestData() async {
    debugPrint('AQProvider: fetchLatestData called. Ensuring listeners are active for device: $_activeDeviceId.');
    _isLoading = true;
    _error = '';
    notifyListeners();

    _startFirebaseRealtimeDataListener(); // Ensure Firebase RTDB listener is active
    _startListeningToBLEData(); // Also ensure BLE listener is active

    await Future.delayed(const Duration(milliseconds: 500)); // Short delay for initial state update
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
      debugPrint('AQProvider: fetchHistoryData - Date Range: ${startDate.toIso8601String()} to ${endDate.toIso8601String()}');

      // Call FirebaseService to get processed history data from RTDB
      _historyData = await _firebaseService.getHistoricalProcessedAirQualityData(_activeDeviceId!, startDate, endDate);

      debugPrint('AQProvider: fetchHistoryData - Fetched ${_historyData.length} history records.');
      _error = ''; // Clear error on success

    } catch (e) {
      debugPrint('AQProvider: fetchHistoryData - CAUGHT ERROR: $e');
      _error = 'Failed to fetch history data: ${e.toString()}';
    } finally {
      _isLoading = false;
      notifyListeners();
      debugPrint('AQProvider: fetchHistoryData END.');
    }
  }

   // _checkAndSendAlerts now uses processed data (PPM, status, recommendation)
   void _checkAndSendAlerts(AirQualityData data) {
    debugPrint('AQProvider: _checkAndSendAlerts START');
    // Check if notifications are enabled in settings
    if (!_settingsProvider.settings.notificationsEnabled) {
      debugPrint('AQProvider: _checkAndSendAlerts - Notifications are disabled in settings. Skipping alerts.');
      return;
    }
    debugPrint('AQProvider: _checkAndSendAlerts - Notifications enabled. Checking status: ${data.overallStatus}.');

    // Use the overallStatus and recommendation directly from the processed AirQualityData
    if (data.overallStatus.toLowerCase() == 'danger') {
      debugPrint('AQProvider: _checkAndSendAlerts - Danger status detected. Sending notification.');
      _notificationService.showNotification(
        title: 'Dangerous Air Quality Detected!',
        body: data.recommendation, // Use processed recommendation
        type: NotificationType.danger,
        payload: 'danger_alert_${data.timestamp.millisecondsSinceEpoch}',
        playSound: _settingsProvider.settings.soundEnabled,
        vibrate: _settingsProvider.settings.vibrationEnabled,
      );
    } else if (data.overallStatus.toLowerCase() == 'warning') {
      debugPrint('AQProvider: _checkAndSendAlerts - Warning status detected. Sending notification.');
      _notificationService.showNotification(
        title: 'Air Quality Warning',
        body: data.recommendation, // Use processed recommendation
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
          await _firebaseService.deleteOldData(retentionDays); // Using the FirebaseService instance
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
    _bleDataSubscription?.cancel(); // Cancel BLE stream
    _firebaseDataSubscription?.cancel(); // Cancel Firebase stream
    _settingsProvider.removeListener(_onSettingsChanged);
    super.dispose();
  }
}