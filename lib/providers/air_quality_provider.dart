import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/air_quality_data.dart';
import '../services/firebase_service.dart';
import '../services/esp32_service.dart';
import '../services/notification_service.dart';
import '../providers/settings_provider.dart'; // Import the SettingsProvider
// You might need to import NotificationType if not defined in NotificationService
// import '../services/notification_service.dart'; // Ensure NotificationType is accessible


class AirQualityProvider with ChangeNotifier {
  // These services can be created directly or potentially injected via constructor/Provider
  // For simplicity, keeping them created directly here as singletons/instances.
  final ESP32Service _esp32Service = ESP32Service();
  // Get the singleton instance of NotificationService
  final NotificationService _notificationService = NotificationService();


  final SettingsProvider _settingsProvider; // Store the SettingsProvider instance

  AirQualityData? _currentData;
  List<AirQualityData> _historyData = [];
  bool _isLoading = false;
  String _error = '';
  Timer? _refreshTimer;

  AirQualityData? get currentData => _currentData;
  List<AirQualityData> get historyData => _historyData;
  bool get isLoading => _isLoading;
  String get error => _error;

  // --- Modified Constructor to accept SettingsProvider ---
  AirQualityProvider(this._settingsProvider) {
    debugPrint('AQProvider: Initializing AirQualityProvider with SettingsProvider');
    // Start the initial refresh timer based on current settings
    _startDataRefresh();
    // Listen for changes in SettingsProvider to update the timer
    _settingsProvider.addListener(_onSettingsChanged);

    // Apply data retention settings when provider is created (Optional - choose when to run this)
    // For a simple project, maybe running it once at startup or periodically is sufficient.
    // applyDataRetentionSetting(); // Uncomment if you want to delete old data on startup
  }
  // --- End Modified Constructor ---


  // --- New Method to handle settings changes ---
  void _onSettingsChanged() {
    debugPrint('AQProvider: Settings changed. Checking if refresh interval changed.');
     // You could specifically check if only the refresh interval changed if needed
     // if (_settingsProvider.settings.refreshInterval != previousInterval) { ... }

    // Restart the timer with the new interval from settings
    _startDataRefresh();

    // You could also trigger applying data retention here if you want it
    // to run whenever settings change (e.g., if user changes retention period)
    // applyDataRetentionSetting(); // Uncomment if you want to delete old data when settings change
  }
  // --- End New Method ---

  // --- Modified _startDataRefresh to use settings ---
  void _startDataRefresh() {
    debugPrint('AQProvider: _startDataRefresh START');
    // Cancel existing timer if it exists
    _refreshTimer?.cancel();
    debugPrint('AQProvider: Existing timer cancelled');

    // Get the refresh interval from SettingsProvider (in seconds)
    final int refreshIntervalSeconds = _settingsProvider.settings.refreshInterval;
    debugPrint('AQProvider: Getting refresh interval from settings: $refreshIntervalSeconds seconds');


    // Create a new timer that fetches data periodically
    // Use the interval from settings
    if (refreshIntervalSeconds > 0) { // Prevent timer with 0 interval
      _refreshTimer = Timer.periodic(Duration(seconds: refreshIntervalSeconds), (_) {
        debugPrint('AQProvider: Timer triggered fetchLatestData.');
        fetchLatestData();
      });
       debugPrint('AQProvider: New timer started ($refreshIntervalSeconds seconds interval)');
    } else {
      debugPrint('AQProvider: Refresh interval is 0 or less, timer not started.');
      _refreshTimer = null; // Ensure timer is null if not started
    }

    debugPrint('AQProvider: _startDataRefresh END');
  }
  // --- End Modified _startDataRefresh ---


  Future<void> fetchLatestData() async {
    debugPrint('AQProvider: fetchLatestData START');
    try {
      debugPrint('AQProvider: fetchLatestData - Inside try block, setting isLoading = true');
      _isLoading = true;
      notifyListeners();
      debugPrint('AQProvider: fetchLatestData - notifyListeners called (isLoading = true)');

      // First try to get data from ESP32
      debugPrint('AQProvider: fetchLatestData - Calling _esp32Service.fetchAirQualityData...');
      final espData = await _esp32Service.fetchAirQualityData();
      debugPrint('AQProvider: fetchLatestData - _esp32Service.fetchAirQualityData returned: ${espData != null ? "Data found" : "Null"}');


      if (espData != null) {
        debugPrint('AQProvider: fetchLatestData - ESP Data found. Setting _currentData and saving.');
        _currentData = espData;

        // Save data to Firebase for history
        debugPrint('AQProvider: fetchLatestData - Calling FirebaseService().saveAirQualityData...');
        // Use Provider.of here if FirebaseService was provided via MultiProvider without ProxyProvider
        // await Provider.of<FirebaseService>(context, listen: false).saveAirQualityData(espData);
        await FirebaseService().saveAirQualityData(espData); // Keeping direct call assuming FirebaseService is a singleton or stateless utility


        debugPrint('AQProvider: fetchLatestData - FirebaseService().saveAirQualityData returned.');


        // Check if alert needs to be sent (using settings from _settingsProvider)
        debugPrint('AQProvider: fetchLatestData - Checking and sending alerts...');
        _checkAndSendAlerts(espData);
        debugPrint('AQProvider: fetchLatestData - Alert check complete.');

      } else {
        debugPrint('AQProvider: fetchLatestData - ESP Data not found. Falling back to Firebase latest.');
        // If ESP32 is not available, try to get latest data from Firebase
        debugPrint('AQProvider: fetchLatestData - Calling FirebaseService().getLatestAirQualityData...');
         // Use Provider.of here if FirebaseService was provided via MultiProvider without ProxyProvider
        // final firebaseData = await Provider.of<FirebaseService>(context, listen: false).getLatestAirQualityData();
        final firebaseData = await FirebaseService().getLatestAirQualityData(); // Keeping direct call assuming FirebaseService is a singleton or stateless utility

        debugPrint('AQProvider: fetchLatestData - FirebaseService().getLatestAirQualityData returned: ${firebaseData != null ? "Data found" : "Null"}');

        if (firebaseData != null) {
          debugPrint('AQProvider: fetchLatestData - Firebase latest data found. Setting _currentData.');
          _currentData = firebaseData;
        }
      }

      _error = '';
      debugPrint('AQProvider: fetchLatestData - Error cleared.');
    } catch (e) {
      debugPrint('AQProvider: fetchLatestData - CAUGHT ERROR!');
      _error = 'Failed to fetch air quality data: ${e.toString()}';
      debugPrint('AQProvider: fetchLatestData - Error message set: $_error');
    } finally {
      debugPrint('AQProvider: fetchLatestData - FINALLY block reached.');
      _isLoading = false;
      debugPrint('AQProvider: fetchLatestData - isLoading = false.');
      notifyListeners();
      debugPrint('AQProvider: fetchLatestData - notifyListeners called in finally.');
    }
    debugPrint('AQProvider: fetchLatestData END');
  }

  Future<void> fetchHistoryData({int days = 7}) async {
    debugPrint('AQProvider: fetchHistoryData START - days: $days');
    try {
      debugPrint('AQProvider: fetchHistoryData - Inside try block, setting isLoading = true');
      _isLoading = true;
      notifyListeners();
      debugPrint('AQProvider: fetchHistoryData - notifyListeners called (isLoading = true)');

      final endDate = DateTime.now();
      final startDate = endDate.subtract(Duration(days: days));
      debugPrint('AQProvider: fetchHistoryData - Date Range calculated: ${startDate.toIso8601String()} to ${endDate.toIso8601String()}');

      debugPrint('AQProvider: fetchHistoryData - ABOUT TO CALL FirebaseService.getAirQualityHistory...');
      // Use Provider.of here if FirebaseService was provided via MultiProvider without ProxyProvider
      // _historyData = await Provider.of<FirebaseService>(context, listen: false).getAirQualityHistory(startDate, endDate);
       _historyData = await FirebaseService().getAirQualityHistory(startDate, endDate); // Keeping direct call assuming FirebaseService is a singleton or stateless utility

      debugPrint('AQProvider: fetchHistoryData - FirebaseService.getAirQualityHistory RETURNED.');

      debugPrint('AQProvider: fetchHistoryData - Fetched ${_historyData.length} history records.');
      _error = '';
      debugPrint('AQProvider: fetchHistoryData - Error cleared.');

    } catch (e) {
      debugPrint('AQProvider: fetchHistoryData - CAUGHT ERROR!');
      _error = 'Failed to fetch history data: ${e.toString()}';
      debugPrint('AQProvider: fetchHistoryData - Error message set: $_error');
    } finally {
      debugPrint('AQProvider: fetchHistoryData - FINALLY block reached.');
      _isLoading = false;
      debugPrint('AQProvider: fetchHistoryData - isLoading = false.');
      notifyListeners();
      debugPrint('AQProvider: fetchHistoryData - notifyListeners called in finally.');
    }
    debugPrint('AQProvider: fetchHistoryData END');
  }

   // --- Modified _checkAndSendAlerts to use settings ---
  void _checkAndSendAlerts(AirQualityData data) {
    debugPrint('AQProvider: _checkAndSendAlerts START');
    // Check if notifications are enabled in settings
    if (!_settingsProvider.settings.notificationsEnabled) {
      debugPrint('AQProvider: _checkAndSendAlerts - Notifications are disabled in settings. Skipping alerts.');
      return; // Do not send alerts if notifications are off
    }
     debugPrint('AQProvider: _checkAndSendAlerts - Notifications are enabled in settings. Proceeding with checks.');


    if (data.overallStatus.toLowerCase() == 'danger') {
      debugPrint('AQProvider: _checkAndSendAlerts - Danger status detected.');
      final criticalGas = data.criticalReading;
      if (criticalGas != null && _settingsProvider.settings.gasAlerts[criticalGas.name] == true) { // Check if alerts for this specific gas are enabled
         debugPrint('AQProvider: _checkAndSendAlerts - Alerts enabled for ${criticalGas.name}. Sending Danger notification.');
        // --- Use the NotificationService instance ---
        _notificationService.showNotification(
          title: 'Dangerous Air Quality Detected!',
          body: '${criticalGas.name} levels are dangerously high at ${criticalGas.value} ${criticalGas.unit}',
          type: NotificationType.danger, // Make sure NotificationType is accessible (imported or defined)
          payload: 'danger_alert', // Optional payload
          playSound: _settingsProvider.settings.soundEnabled, // Pass setting
          vibrate: _settingsProvider.settings.vibrationEnabled, // Pass setting
        );
         // --- End NotificationService call ---
      } else {
          debugPrint('AQProvider: _checkAndSendAlerts - Alerts disabled for ${criticalGas?.name ?? "critical gas"}. Not sending Danger notification.');
      }
    } else if (data.overallStatus.toLowerCase() == 'warning') {
      debugPrint('AQProvider: _checkAndSendAlerts - Warning status detected.');
      final warningGas = data.criticalReading; // Assuming criticalReading is also used for warning
      if (warningGas != null && _settingsProvider.settings.gasAlerts[warningGas.name] == true) { // Check if alerts for this specific gas are enabled
         debugPrint('AQProvider: _checkAndSendAlerts - Alerts enabled for ${warningGas.name}. Sending Warning notification.');
        // --- Use the NotificationService instance ---
        _notificationService.showNotification(
          title: 'Air Quality Warning',
          body: '${warningGas.name} levels are elevated at ${warningGas.value} ${warningGas.unit}',
          type: NotificationType.warning, // Make sure NotificationType is accessible (imported or defined)
           payload: 'warning_alert', // Optional payload
           playSound: _settingsProvider.settings.soundEnabled, // Pass setting
          vibrate: _settingsProvider.settings.vibrationEnabled, // Pass setting
        );
         // --- End NotificationService call ---
      } else {
           debugPrint('AQProvider: _checkAndSendAlerts - Alerts disabled for ${warningGas?.name ?? "warning gas"}. Not sending Warning notification.');
      }
    } else { // Handle other statuses like 'safe', 'info', 'unknown'
        debugPrint('AQProvider: _checkAndSendAlerts - Status is safe or info, no alerts needed.');
        // Optionally clear old alerts here
        // NotificationService().cancelAllNotifications(); // Example
    }
     debugPrint('AQProvider: _checkAndSendAlerts END');
  }
  // --- End Modified _checkAndSendAlerts ---


  @override
  void dispose() {
    debugPrint('AQProvider: Disposing AirQualityProvider. Cancelling timer and removing settings listener.');
    _refreshTimer?.cancel();
    // --- Remove the listener when the provider is disposed ---
    _settingsProvider.removeListener(_onSettingsChanged);
    // --- End Remove Listener ---
    super.dispose();
  }

   // --- Add a method to delete old data triggered by settings (Optional) ---
   // This method could be called from the SettingsProvider itself after updating the setting,
   // or periodically from here, or on startup.
   Future<void> applyDataRetentionSetting() async {
     final retentionDays = _settingsProvider.settings.dataRetentionDays;
     debugPrint('AQProvider: Applying data retention setting. Deleting data older than $retentionDays days.');
     if (retentionDays > 0) { // Don't delete if retention is 0 (keep all)
        try {
          // Use Provider.of here if FirebaseService was provided via MultiProvider without ProxyProvider
          // await Provider.of<FirebaseService>(context, listen: false).deleteOldData(retentionDays);
          await FirebaseService().deleteOldData(retentionDays); // Keeping direct call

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
   // --- End Data Retention Method ---
}