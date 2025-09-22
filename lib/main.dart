import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

import 'app.dart'; // Your main MaterialApp setup
import 'providers/air_quality_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/device_provider.dart';
import 'services/firebase_service.dart';
import 'services/esp32_service.dart';
import 'services/notification_service.dart';
import 'helpers/air_quality_notification_helper.dart';

void main() async {
  debugPrint('main: App startup START');
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('main: WidgetsFlutterBinding initialized');

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  debugPrint('main: Preferred orientations set');

  debugPrint('main: Initializing Firebase...');
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  debugPrint('main: Firebase initialized');

  // FIXED: Initialize notification services only once
  debugPrint('main: Initializing notification services...');
  await NotificationService().init();
  await AirQualityNotificationHelper().initialize();
  debugPrint('main: Notification services initialized');

  runApp(
    MultiProvider(
      providers: [
        // === SINGLETON SERVICES ===
        // These are direct services without dependencies on other providers
        
        Provider<FirebaseService>(
          create: (context) {
            debugPrint('main: Creating FirebaseService...');
            return FirebaseService();
          },
        ),
        
        Provider<ESP32Service>(
          create: (context) {
            debugPrint('main: Creating ESP32Service...');
            return ESP32Service();
          },
        ),
        
        Provider<NotificationService>(
          create: (context) {
            debugPrint('main: Providing NotificationService singleton...');
            return NotificationService(); // Returns the singleton instance
          },
        ),

        // === CHANGE NOTIFIER PROVIDERS ===
        // These providers manage state and notify listeners
        
        // SettingsProvider - No dependencies, load first
        ChangeNotifierProvider<SettingsProvider>(
          create: (context) {
            debugPrint('main: Creating SettingsProvider...');
            return SettingsProvider();
          },
          lazy: false, // Load settings immediately
        ),

        // AirQualityProvider - Depends on SettingsProvider + Services
        ChangeNotifierProxyProvider<SettingsProvider, AirQualityProvider>(
          create: (context) {
            debugPrint('main: Creating AirQualityProvider with dependencies...');
            final settingsProvider = Provider.of<SettingsProvider>(context, listen: false);
            final firebaseService = Provider.of<FirebaseService>(context, listen: false);
            final esp32Service = Provider.of<ESP32Service>(context, listen: false);
            final notificationService = Provider.of<NotificationService>(context, listen: false);
            
            return AirQualityProvider(
              settingsProvider,
              firebaseService,
              esp32Service,
              notificationService,
            );
          },
          update: (context, settingsProvider, previousAirQualityProvider) {
            // Return the existing provider - it already listens to SettingsProvider
            debugPrint('main: SettingsProvider updated, maintaining AirQualityProvider...');
            return previousAirQualityProvider!;
          },
          lazy: false,
        ),

        // DeviceProvider - Depends on Services only (simplified dependency)
        ChangeNotifierProvider<DeviceProvider>(
          create: (context) {
            debugPrint('main: Creating DeviceProvider...');
            final esp32Service = Provider.of<ESP32Service>(context, listen: false);
            final firebaseService = Provider.of<FirebaseService>(context, listen: false);
            
            return DeviceProvider(
              esp32Service,
              firebaseService,
              // Note: If DeviceProvider needs to communicate with AirQualityProvider,
              // this should be handled through UI callbacks or a separate coordination layer
              // rather than direct dependency injection to avoid circular dependencies
            );
          },
          lazy: false,
        ),
      ],
      child: const AirQualityApp(),
    ),
  );
  debugPrint('main: runApp completed');
}

// Optional: Helper class to coordinate between providers if needed
// This can be used in UI widgets to bridge communication between providers
class ProviderCoordinator {
  static void connectDeviceToAirQuality(
    BuildContext context, 
    String deviceId, 
    String? macAddress,
  ) {
    final airQualityProvider = Provider.of<AirQualityProvider>(context, listen: false);
    airQualityProvider.setActiveDevice(deviceId, macAddress);
  }
  
  static void clearActiveDevice(BuildContext context) {
    final airQualityProvider = Provider.of<AirQualityProvider>(context, listen: false);
    airQualityProvider.clearActiveDevice();
  }
}
