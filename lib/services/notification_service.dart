import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // For debugPrint
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:permission_handler/permission_handler.dart'; // Add this dependency

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() {
    return _instance;
  }

  NotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  Future<void> init() async {
    debugPrint('NotificationService: init START');
    
    if (_isInitialized) {
      debugPrint('NotificationService: Already initialized, skipping');
      return;
    }
    
    // Initialize timezone
    tz_data.initializeTimeZones();
    debugPrint('NotificationService: Timezones initialized.');

    // Android initialization
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    debugPrint('NotificationService: Android initialization settings created.');

    // iOS initialization
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    debugPrint('NotificationService: iOS initialization settings created.');

    // Combine platform settings
    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
      macOS: initializationSettingsIOS,
    );
    debugPrint('NotificationService: Combined platform initialization settings.');

    // Initialize the plugin
    final bool? initialized = await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        debugPrint('NotificationService: Notification clicked: ${response.payload}');
        // Add navigation logic here if needed
      },
    );

    if (initialized == true) {
      debugPrint('NotificationService: Plugin initialized successfully');
      
      // Create notification channels for Android
      await _createNotificationChannels();
      
      // Request permissions
      await _requestPermissions();
      
      _isInitialized = true;
      debugPrint('NotificationService: init END - SUCCESS');
    } else {
      debugPrint('NotificationService: Plugin initialization FAILED');
    }
  }

  // Create notification channels for Android
  Future<void> _createNotificationChannels() async {
    debugPrint('NotificationService: Creating notification channels...');

    // Danger channel
    const AndroidNotificationChannel dangerChannel = AndroidNotificationChannel(
      'danger_channel',
      'Danger Alerts',
      description: 'Notifications for dangerous gas levels',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    // Warning channel
    const AndroidNotificationChannel warningChannel = AndroidNotificationChannel(
      'warning_channel',
      'Warning Alerts',
      description: 'Notifications for elevated gas levels',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    // Info channel
    const AndroidNotificationChannel infoChannel = AndroidNotificationChannel(
      'info_channel',
      'Information',
      description: 'General information notifications',
      importance: Importance.defaultImportance,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    // Create the channels
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(dangerChannel);
    
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(warningChannel);
    
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(infoChannel);

    debugPrint('NotificationService: Notification channels created');
  }

  // Request notification permissions
  Future<bool> _requestPermissions() async {
    debugPrint('NotificationService: Requesting permissions...');

    if (defaultTargetPlatform == TargetPlatform.android) {
      // For Android 13+ (API 33+), request notification permission
      final status = await Permission.notification.request();
      debugPrint('NotificationService: Android notification permission: $status');
      return status.isGranted;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      // iOS permissions are requested during initialization
      final bool? result = await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
      debugPrint('NotificationService: iOS permissions granted: $result');
      return result ?? false;
    }
    
    return true; // Default to true for other platforms
  }

  // Check if notifications are enabled
  Future<bool> areNotificationsEnabled() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final status = await Permission.notification.status;
      return status.isGranted;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      // You can check iOS notification settings if needed
      return true; // Simplified for now
    }
    return true;
  }

  // Show a test notification
  Future<void> showTestNotification() async {
    debugPrint('NotificationService: Showing test notification');
    await showNotification(
      title: "Test Notification",
      body: "This is a test to verify notifications are working!",
      type: NotificationType.info,
      payload: "test_notification",
    );
  }

  Future<void> showNotification({
    required String title,
    required String body,
    required NotificationType type,
    String? payload,
    bool playSound = true,
    bool vibrate = true,
  }) async {
    if (!_isInitialized) {
      debugPrint('NotificationService: Not initialized, calling init()');
      await init();
    }

    debugPrint('NotificationService: showNotification called');
    debugPrint('NotificationService:   Title: $title, Body: $body');
    debugPrint('NotificationService:   Type: $type, playSound: $playSound, vibrate: $vibrate');

    // Check if notifications are enabled
    final notificationsEnabled = await areNotificationsEnabled();
    if (!notificationsEnabled) {
      debugPrint('NotificationService: Notifications are not enabled by user');
      return;
    }

    AndroidNotificationDetails androidDetails;
    DarwinNotificationDetails iosDetails;

    switch (type) {
      case NotificationType.danger:
        debugPrint('NotificationService: Creating DANGER notification');
        androidDetails = AndroidNotificationDetails(
          'danger_channel',
          'Danger Alerts',
          channelDescription: 'Notifications for dangerous gas levels',
          importance: Importance.max,
          priority: Priority.high,
          color: const Color(0xFFF44336), // Red
          playSound: playSound,
          enableVibration: vibrate,
          icon: '@mipmap/ic_launcher',
          largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        );

        iosDetails = DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: playSound,
          interruptionLevel: InterruptionLevel.critical, // iOS 15+
        );
        break;

      case NotificationType.warning:
        debugPrint('NotificationService: Creating WARNING notification');
        androidDetails = AndroidNotificationDetails(
          'warning_channel',
          'Warning Alerts',
          channelDescription: 'Notifications for elevated gas levels',
          importance: Importance.high,
          priority: Priority.high,
          color: const Color(0xFFFFC107), // Amber
          playSound: playSound,
          enableVibration: vibrate,
          icon: '@mipmap/ic_launcher',
          largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        );

        iosDetails = DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: playSound,
          interruptionLevel: InterruptionLevel.active,
        );
        break;

      case NotificationType.info:
        debugPrint('NotificationService: Creating INFO notification');
        androidDetails = AndroidNotificationDetails(
          'info_channel',
          'Information',
          channelDescription: 'General information notifications',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          color: const Color(0xFF2196F3), // Blue
          playSound: playSound,
          enableVibration: vibrate,
          icon: '@mipmap/ic_launcher',
          largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        );

        iosDetails = DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: playSound,
          interruptionLevel: InterruptionLevel.passive,
        );
        break;
    }

    final NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
      macOS: iosDetails,
    );

    try {
      await flutterLocalNotificationsPlugin.show(
        DateTime.now().millisecondsSinceEpoch.remainder(100000), // Unique ID
        title,
        body,
        platformDetails,
        payload: payload,
      );
      debugPrint('NotificationService: Notification sent successfully');
    } catch (e) {
      debugPrint('NotificationService: Error sending notification: $e');
    }
  }

  // Method to open app notification settings
  Future<void> openNotificationSettings() async {
    await openAppSettings();
  }
}

enum NotificationType {
  danger,
  warning,
  info,
}
