import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:permission_handler/permission_handler.dart';

import 'firebase_options.dart';
import 'app.dart'; // Your main MaterialApp setup
import 'providers/air_quality_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/device_provider.dart';
import 'services/firebase_service.dart';
import 'services/esp32_service.dart';
import 'services/notification_service.dart';
import 'helpers/air_quality_notification_helper.dart';

Future<void> main() async {
  debugPrint('main: App startup START');
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('main: WidgetsFlutterBinding initialized');

  // Force portrait orientation
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  debugPrint('main: Preferred orientations set');

  // Initialize Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('main: Firebase initialized');

  // Initialize NotificationService singleton
  final notificationService = NotificationService();
  await notificationService.init();
  await AirQualityNotificationHelper().initialize();
  debugPrint('main: Notification services initialized');

  // Request BLE & location permissions before any UI
  await _requestPermissions();

  runApp(
    MultiProvider(
      providers: [
        // === SINGLETON SERVICES ===
        Provider<FirebaseService>(create: (_) => FirebaseService()),
        Provider<ESP32Service>(create: (_) => ESP32Service()),
        Provider<NotificationService>.value(value: notificationService), // Use initialized singleton

        // === CHANGE NOTIFIER PROVIDERS ===
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(),
          lazy: false,
        ),
        ChangeNotifierProxyProvider<SettingsProvider, AirQualityProvider>(
          create: (context) {
            final settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
            final firebaseService = Provider.of<FirebaseService>(context, listen: false);
            final esp32Service = Provider.of<ESP32Service>(context, listen: false);
            return AirQualityProvider(
              settingsProvider,
              firebaseService,
              esp32Service,
              notificationService, // pass same instance
            );
          },
          update: (_, __, previous) => previous!,
          lazy: false,
        ),
        ChangeNotifierProvider<DeviceProvider>(
          create: (context) {
            final esp32Service = Provider.of<ESP32Service>(context, listen: false);
            final firebaseService = Provider.of<FirebaseService>(context, listen: false);
            return DeviceProvider(esp32Service, firebaseService);
          },
          lazy: false,
        ),
      ],
      child: const AirQualityApp(),
    ),
  );
  debugPrint('main: runApp completed');
}

/// Request BLE & location permissions
Future<void> _requestPermissions() async {
  final statuses = await [
    Permission.bluetoothScan,
    Permission.bluetoothConnect,
    Permission.bluetoothAdvertise,
    Permission.locationWhenInUse,
    Permission.location,
    Permission.notification, // add notification permission
  ].request();

  final allGranted = statuses.values.every((status) => status.isGranted);
  if (!allGranted) {
    debugPrint('Permissions not granted! Some features may not work.');
  } else {
    debugPrint('All required BLE, location & notification permissions granted.');
  }
}

/// Optional helper to coordinate between providers if needed
class ProviderCoordinator {
  static void connectDeviceToAirQuality(
    BuildContext context,
    String deviceId,
    String? macAddress,
  ) {
    final airQualityProvider = Provider.of<AirQualityProvider>(
      context,
      listen: false,
    );
    airQualityProvider.setActiveDevice(deviceId, macAddress);
  }

  static void clearActiveDevice(BuildContext context) {
    final airQualityProvider = Provider.of<AirQualityProvider>(
      context,
      listen: false,
    );
    airQualityProvider.clearActiveDevice();
  }
}
