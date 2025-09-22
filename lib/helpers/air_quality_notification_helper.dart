import 'package:flutter/foundation.dart';
import '../services/notification_service.dart';
import '../models/air_quality_data.dart'; // Adjust import path as needed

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
  static const int minNotificationInterval = 5;

  /// Initialize the notification helper
  Future<void> initialize() async {
    await _notificationService.init();
  }

  /// Check air quality data and send notifications if needed
  Future<void> checkAndNotify({
    required Map<String, dynamic> airQualityData,
    required Map<String, bool> userSettings, // From your settings provider
    bool soundEnabled = true,
    bool vibrationEnabled = true,
  }) async {
    debugPrint('AirQualityNotificationHelper: Checking air quality data...');
    
    // Define danger and warning thresholds for different gases
    final Map<String, Map<String, double>> thresholds = {
      'CO2': {'warning': 1000.0, 'danger': 5000.0}, // ppm
      'CO': {'warning': 50.0, 'danger': 200.0}, // ppm
      'NH3': {'warning': 25.0, 'danger': 50.0}, // ppm
      'NO2': {'warning': 0.2, 'danger': 1.0}, // ppm
      'temperature': {'warning': 35.0, 'danger': 40.0}, // Celsius
      'humidity': {'warning': 80.0, 'danger': 90.0}, // %
    };

    // Check each gas type
    for (String gasType in thresholds.keys) {
      // Skip if user has disabled alerts for this gas
      if (!userSettings[gasType + '_alerts'] ?? true) continue;
      
      final double? currentValue = _parseValue(airQualityData[gasType]);
      if (currentValue == null) continue;
      
      final thresholdMap = thresholds[gasType]!;
      final double warningLevel = thresholdMap['warning']!;
      final double dangerLevel = thresholdMap['danger']!;
      
      // Check if we should send a notification
      if (currentValue >= dangerLevel) {
        await _sendNotificationIfAllowed(
          gasType: gasType,
          level: 'danger',
          currentValue: currentValue,
          threshold: dangerLevel,
          soundEnabled: soundEnabled,
          vibrationEnabled: vibrationEnabled,
        );
      } else if (currentValue >= warningLevel) {
        await _sendNotificationIfAllowed(
          gasType: gasType,
          level: 'warning',
          currentValue: currentValue,
          threshold: warningLevel,
          soundEnabled: soundEnabled,
          vibrationEnabled: vibrationEnabled,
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
  }) async {
    final String key = '${gasType}_$level';
    final DateTime now = DateTime.now();
    
    // Check if enough time has passed since last notification
    if (_lastNotificationTimes.containsKey(key)) {
      final DateTime lastTime = _lastNotificationTimes[key]!;
      final int minutesSinceLastNotification = 
          now.difference(lastTime).inMinutes;
      
      if (minutesSinceLastNotification < minNotificationInterval) {
        debugPrint('AirQualityNotificationHelper: Skipping $key notification (too recent)');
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
      body = '$gasType level is ${currentValue.toStringAsFixed(1)} (threshold: ${threshold.toStringAsFixed(1)}). Take immediate action!';
      type = NotificationType.danger;
    } else {
      title = '⚠️ WARNING: Elevated $gasType';
      body = '$gasType level is ${currentValue.toStringAsFixed(1)} (threshold: ${threshold.toStringAsFixed(1)}). Monitor closely.';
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
