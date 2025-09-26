import 'package:airquality/constants/gas_thresholds.dart';
import 'package:flutter/foundation.dart';
import '../services/notification_service.dart';
// Adjust import path as needed

class AirQualityNotificationHelper {
  static final AirQualityNotificationHelper _instance =
      AirQualityNotificationHelper._internal();

  factory AirQualityNotificationHelper() {
    return _instance;
  }

  AirQualityNotificationHelper._internal();

  final NotificationService _notificationService = NotificationService();

  // Track last notification times to avoid spam
  final Map<String, DateTime> _lastNotificationTimes = {};

  // Minimum time between notifications for the same gas type (in minutes)
  static const int minNotificationInterval = 3;

  /// Initialize the notification helper
  Future<void> initialize() async {
    await _notificationService.init();
  }

  /// Check air quality data and send notifications if needed
  Future<void> checkAndNotify({
    required Map<String, dynamic> airQualityData,
    required Map<String, bool> userSettings,
    required Map<String, double> rsReadings,
    bool soundEnabled = true,
    bool vibrationEnabled = true,
  }) async {
    // If any sensor is not ready (Rs = 0), skip everything
    if (rsReadings.values.any((rs) => rs == 0)) {
      debugPrint('Skipping all notifications: one or more Rs = 0');
      return; // <-- do not proceed
    }

    // Proceed only if all Rs are > 0
    for (String gasType in airQualityData.keys) {
      if (!userSettings[gasType + '_alerts']! ?? true) continue;

      final double? currentValue = _parseValue(airQualityData[gasType]);
      final double? rsValue = rsReadings[gasType];

      // Rs and value are guaranteed non-zero here, extra safety check
      if (currentValue == null || rsValue == null || rsValue == 0) continue;

      final thresholdsMap = GasThresholds.thresholds[gasType.toUpperCase()];
      if (thresholdsMap == null) return; // gas not found
      if (currentValue >= thresholdsMap['danger']!) {
        await _sendNotificationIfAllowed(
          gasType: gasType,
          level: 'danger',
          currentValue: currentValue,
          threshold: thresholdsMap['danger']!,
          soundEnabled: soundEnabled,
          vibrationEnabled: vibrationEnabled,
          rsValue: rsValue,
        );
      } else if (currentValue >= thresholdsMap['warning']!) {
        await _sendNotificationIfAllowed(
          gasType: gasType,
          level: 'warning',
          currentValue: currentValue,
          threshold: thresholdsMap['warning']!,
          soundEnabled: soundEnabled,
          vibrationEnabled: vibrationEnabled,
          rsValue: rsValue,
        );
      }
    }
  }

  /// Parse value from air quality data
  double? _parseValue(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// Send notification if enough time has passed since last notification
  Future<void> _sendNotificationIfAllowed({
    required String gasType,
    required String level,
    required double currentValue,
    required double threshold,
    required bool soundEnabled,
    required bool vibrationEnabled,
    required double rsValue, // <-- Add Rs here
  }) async {
    // Skip if Rs = 0 (additional safety check)
    if (rsValue == 0) {
      debugPrint('Skipping $gasType $level notification because Rs = 0');
      return;
    }

    final String key = '${gasType}_$level';
    final DateTime now = DateTime.now();

    // Check if enough time has passed since last notification
    if (_lastNotificationTimes.containsKey(key)) {
      final DateTime lastTime = _lastNotificationTimes[key]!;
      final int minutesSinceLastNotification = now
          .difference(lastTime)
          .inMinutes;

      if (minutesSinceLastNotification < minNotificationInterval) {
        debugPrint(
          'AirQualityNotificationHelper: Skipping $key notification (too recent)',
        );
        return;
      }
    }

    // Send the notification
    await _sendGasAlert(
      gasType: gasType,
      level: level,
      currentValue: currentValue,
      threshold: threshold,
      soundEnabled: soundEnabled,
      vibrationEnabled: vibrationEnabled,
    );

    // Update last notification time
    _lastNotificationTimes[key] = now;
  }

  /// Send gas alert notification
  Future<void> _sendGasAlert({
    required String gasType,
    required String level,
    required double currentValue,
    required double threshold,
    required bool soundEnabled,
    required bool vibrationEnabled,
  }) async {
    String title;
    String body;
    NotificationType type;

    if (level == 'danger') {
      title = '🚨 DANGER: High $gasType Detected!';
      body =
          '$gasType level is ${currentValue.toStringAsFixed(1)} (threshold: ${threshold.toStringAsFixed(1)}). Take immediate action!';
      type = NotificationType.danger;
    } else {
      title = '⚠️ WARNING: Elevated $gasType';
      body =
          '$gasType level is ${currentValue.toStringAsFixed(1)} (threshold: ${threshold.toStringAsFixed(1)}). Monitor closely.';
      type = NotificationType.warning;
    }

    await _notificationService.showNotification(
      title: title,
      body: body,
      type: type,
      playSound: soundEnabled,
      vibrate: vibrationEnabled,
      payload: 'gas_alert_${gasType}_$level',
    );

    debugPrint('AirQualityNotificationHelper: Sent $level alert for $gasType');
  }

  /// Send device connection notifications
  Future<void> notifyDeviceStatus({
    required String status, // 'connected', 'disconnected', 'error'
    String? deviceId,
    String? message,
  }) async {
    String title;
    String body;
    NotificationType type;

    switch (status) {
      case 'connected':
        title = '✅ Device Connected';
        body = deviceId != null
            ? 'Successfully connected to device: $deviceId'
            : 'Device connection established';
        type = NotificationType.info;
        break;
      case 'disconnected':
        title = '📱 Device Disconnected';
        body = message ?? 'Lost connection to air quality monitor';
        type = NotificationType.warning;
        break;
      case 'error':
        title = '❌ Device Error';
        body = message ?? 'Error communicating with air quality monitor';
        type = NotificationType.warning;
        break;
      default:
        return;
    }

    await _notificationService.showNotification(
      title: title,
      body: body,
      type: type,
      payload: 'device_status_$status',
    );
  }

  /// Clear notification history (useful for testing or reset)
  void clearNotificationHistory() {
    _lastNotificationTimes.clear();
    debugPrint('AirQualityNotificationHelper: Notification history cleared');
  }

  /// Get time since last notification for a gas type
  Duration? getTimeSinceLastNotification(String gasType, String level) {
    final String key = '${gasType}_$level';
    if (!_lastNotificationTimes.containsKey(key)) return null;

    return DateTime.now().difference(_lastNotificationTimes[key]!);
  }
}
