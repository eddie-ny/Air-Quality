import 'dart:typed_data'; // Needed for Int64List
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
      description: 'Critical notifications for dangerous gas levels',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      showBadge: true,
    );

    // Warning channel
    const AndroidNotificationChannel warningChannel = AndroidNotificationChannel(
      'warning_channel',
      'Warning Alerts', 
      description: 'High priority notifications for elevated gas levels',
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
      importance: Importance.high,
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
      final status = await Permission.notification.request();
      debugPrint('NotificationService: Android notification permission: $status');
      return status.isGranted;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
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
    
    return true; 
  }

  // Check if notifications are enabled
  Future<bool> areNotificationsEnabled() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final status = await Permission.notification.status;
      return status.isGranted;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      return true;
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

    final notificationsEnabled = await areNotificationsEnabled();
    if (!notificationsEnabled) {
      debugPrint('NotificationService: Notifications are not enabled by user');
      return;
    }

    AndroidNotificationDetails androidDetails;
    DarwinNotificationDetails iosDetails;

    switch (type) {
      case NotificationType.danger:
        androidDetails = AndroidNotificationDetails(
          'danger_channel',
          'Danger Alerts',
          channelDescription: 'Critical notifications for dangerous gas levels',
          importance: Importance.max,
          color: const Color(0xFFF44336),
          playSound: playSound,
          enableVibration: vibrate,
          icon: '@mipmap/ic_launcher',
          largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          fullScreenIntent: true,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          vibrationPattern: vibrate ? Int64List.fromList([0, 500, 200, 500, 200, 500]) : null,
          enableLights: true,
          ledColor: const Color(0xFFFF0000),
          ledOnMs: 1000,
          ledOffMs: 500,
          sound: playSound ? const RawResourceAndroidNotificationSound('notification') : null,
        );

        iosDetails = DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: playSound,
          interruptionLevel: InterruptionLevel.critical,
        );
        break;

      case NotificationType.warning:
        androidDetails = AndroidNotificationDetails(
          'warning_channel',
          'Warning Alerts',
          channelDescription: 'High priority notifications for elevated gas levels',
          importance: Importance.high,
          color: const Color(0xFFFFC107),
          playSound: playSound,
          enableVibration: vibrate,
          icon: '@mipmap/ic_launcher',
          largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.public,
          vibrationPattern: vibrate ? Int64List.fromList([0, 300, 100, 300]) : null,
          enableLights: true,
          ledColor: const Color(0xFFFFC107),
          ledOnMs: 800,
          ledOffMs: 800,
          sound: playSound ? const RawResourceAndroidNotificationSound('notification') : null,
        );

        iosDetails = DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: playSound,
          interruptionLevel: InterruptionLevel.timeSensitive,
        );
        break;

      case NotificationType.info:
        androidDetails = AndroidNotificationDetails(
          'info_channel',
          'Information',
          channelDescription: 'General information notifications',
          importance: Importance.defaultImportance,
          color: const Color(0xFF2196F3),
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
        DateTime.now().millisecondsSinceEpoch.remainder(100000),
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

  Future<void> openNotificationSettings() async {
    await openAppSettings();
  }
}

enum NotificationType {
  danger,
  warning,
  info,
}
