import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart'; // Needed for Color
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:flutter/foundation.dart'; // Import debugPrint

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() {
    return _instance;
  }

  NotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    debugPrint('NotificationService: init START'); // Added Print
    // Initialize timezone (Needed for scheduled notifications, which you don't use yet, but good practice)
    tz_data.initializeTimeZones();
    debugPrint('NotificationService: Timezones initialized.'); // Added Print


    // Android initialization
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    debugPrint('NotificationService: Android initialization settings created.'); // Added Print

    // iOS initialization
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
     debugPrint('NotificationService: iOS initialization settings created (requesting permissions).'); // Added Print


    // Combine platform settings
    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
      macOS: initializationSettingsIOS, // Use same settings for macOS
    );
     debugPrint('NotificationService: Combined platform initialization settings.'); // Added Print


    // Initialize the plugin
    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        debugPrint('NotificationService: Notification clicked: ${response.payload}'); // Added Print
        // You can add navigation logic here if needed based on the payload
      },
      // Optional: onDidReceiveBackgroundNotificationResponse for background tasks
      // onDidReceiveBackgroundNotificationResponse: myBackgroundNotificationResponse,
    );
     debugPrint('NotificationService: Initialized flutter_local_notifications plugin.');
     debugPrint('NotificationService: init END'); // Added Print

  }

  // --- Modified showNotification method to accept playSound and vibrate settings ---
  Future<void> showNotification({
    required String title,
    required String body,
    required NotificationType type,
    String? payload,
    // --- New parameters for sound and vibration settings ---
    bool playSound = true,
    bool vibrate = true,
    // --- End New parameters ---
  }) async {
    debugPrint('NotificationService: showNotification called'); // Added Print
    debugPrint('NotificationService:   Title: $title, Body: $body'); // Added Print
    debugPrint('NotificationService:   Type: $type, playSound: $playSound, vibrate: $vibrate'); // Added Print


    AndroidNotificationDetails androidDetails;
    DarwinNotificationDetails iosDetails; // Use for both iOS and macOS

    // --- Configure platform-specific details based on type and settings ---

    switch (type) {
      case NotificationType.danger:
        debugPrint('NotificationService: showNotification - Type is Danger'); // Added Print
        // Android details for Danger channel
        androidDetails = AndroidNotificationDetails(
          'danger_channel', // Channel ID
          'Danger Alerts', // Channel name
          channelDescription: 'Notifications for dangerous gas levels',
          importance: Importance.max, // High importance usually enables sound/vibration
          priority: Priority.high, // High priority
          color: const Color(0xFFF44336), // Red color
          playSound: playSound, // Use the playSound setting
          // vibrationPattern: vibrate ? Int64List.fromList([0, 250, 250, 250]) : null, // Optional custom pattern if vibrate is true
          enableVibration: vibrate, // Use the vibrate setting
        );
         debugPrint('NotificationService: showNotification - Android Danger details created.'); // Added Print

        // iOS/macOS details for Danger
        iosDetails = DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: playSound, // Use the playSound setting
          // sound: DarwinNotificationSound('custom_alarm.aiff'), // Optional custom sound file name if playSound is true
        );
         debugPrint('NotificationService: showNotification - iOS/macOS Danger details created.'); // Added Print

        break;

      case NotificationType.warning:
         debugPrint('NotificationService: showNotification - Type is Warning'); // Added Print
        // Android details for Warning channel
        androidDetails = AndroidNotificationDetails(
          'warning_channel', // Channel ID
          'Warning Alerts', // Channel name
          channelDescription: 'Notifications for elevated gas levels',
          importance: Importance.high, // High importance
          priority: Priority.high, // High priority
          color: const Color(0xFFFFC107), // Amber color
          playSound: playSound, // Use the playSound setting
          // vibrationPattern: vibrate ? Int64List.fromList([0, 250, 250, 250]) : null, // Optional custom pattern if vibrate is true
          enableVibration: vibrate, // Use the vibrate setting
        );
         debugPrint('NotificationService: showNotification - Android Warning details created.'); // Added Print

        // iOS/macOS details for Warning
        iosDetails = DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: playSound, // Use the playSound setting
        );
         debugPrint('NotificationService: showNotification - iOS/macOS Warning details created.'); // Added Print

        break;

      case NotificationType.info:
         debugPrint('NotificationService: showNotification - Type is Info/General'); // Added Print
        // Android details for Info channel
        androidDetails = AndroidNotificationDetails(
          'info_channel', // Channel ID
          'Information', // Channel name
          channelDescription: 'General information notifications',
          importance: Importance.defaultImportance, // Default importance
          priority: Priority.defaultPriority, // Default priority
          color: const Color(0xFF2196F3), // Blue color
          playSound: playSound, // Use the playSound setting
          enableVibration: vibrate, // Use the vibrate setting
        );
         debugPrint('NotificationService: showNotification - Android Info details created.'); // Added Print

        // iOS/macOS details for Info
        iosDetails = DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: playSound, // Use the playSound setting
        );
         debugPrint('NotificationService: showNotification - iOS/macOS Info details created.'); // Added Print

        break;
    }

    // --- Combine platform-specific details ---
    NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails, // Apply to both iOS
      macOS: iosDetails, // and macOS
      // Add details for Linux and Windows if supported and needed
      // linux: LinuxNotificationDetails(...),
      // windows: WindowsNotificationDetails(...),
    );
     debugPrint('NotificationService: showNotification - Combined platform details.');


    // --- Show the notification ---
    await flutterLocalNotificationsPlugin.show(
      0, // Notification ID (use unique IDs if you show multiple notifications simultaneously)
      title,
      body,
      platformDetails,
      payload: payload,
    );
     debugPrint('NotificationService: showNotification - Notification show request sent.');

  }
}

// Keep the enum definition
enum NotificationType {
  danger,
  warning,
  info,
}