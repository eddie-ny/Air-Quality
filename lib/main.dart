import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

import 'app.dart'; // Your main MaterialApp setup
import 'providers/air_quality_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/device_provider.dart';
import 'services/firebase_service.dart'; // Ensure FirebaseService is imported
import 'services/esp32_service.dart'; // Ensure ESP32Service is imported
import 'services/notification_service.dart'; // Ensure NotificationService is imported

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

  debugPrint('main: Initializing NotificationService...');
  await NotificationService().init(); // Singleton
  debugPrint('main: NotificationService initialized');

  runApp(
    MultiProvider(
      providers: [
        // Provide singleton services first as they are direct dependencies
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
        // NotificationService is already initialized as a singleton in main.dart.
        // If other parts of the app need to `Provider.of` it, add it here:
        // Provider<NotificationService>(create: (_) => NotificationService()),

        // SettingsProvider must be created before AirQualityProvider (dependency)
        ChangeNotifierProvider<SettingsProvider>(
          create: (context) {
            debugPrint('main: Creating SettingsProvider...');
            return SettingsProvider();
          },
          lazy: false, // Load settings immediately
        ),

        // DeviceProvider depends on ESP32Service and FirebaseService
        ChangeNotifierProvider<DeviceProvider>(
          create: (context) {
            debugPrint('main: Creating DeviceProvider...');
            // FIX: Pass ESP32Service and FirebaseService instances to DeviceProvider
            return DeviceProvider(
              Provider.of<ESP32Service>(context, listen: false),
              Provider.of<FirebaseService>(context, listen: false),
            );
          },
          lazy: false,
        ),

        // AirQualityProvider depends on SettingsProvider, FirebaseService, ESP32Service, NotificationService
        ChangeNotifierProxyProvider<SettingsProvider, AirQualityProvider>(
          // create: Initial instance. Services are already available in provider tree.
          create: (context) {
            debugPrint('main: Creating AirQualityProvider, injecting dependencies...');
            // FIX: Pass all required services to the AirQualityProvider constructor
            return AirQualityProvider(
              Provider.of<SettingsProvider>(context, listen: false),
              Provider.of<FirebaseService>(context, listen: false),
              Provider.of<ESP32Service>(context, listen: false),
              // Get NotificationService instance (assuming it's a singleton as initialized in main)
              NotificationService(),
            );
          },
          // update: Called when SettingsProvider notifies. AQProvider handles settings changes internally.
          update: (context, settingsProvider, airQualityProvider) {
            return airQualityProvider!; // Return the existing instance
          },
          lazy: false,
        ),
      ],
      child: const AirQualityApp(), // Your root app widget
    ),
  );
  debugPrint('main: runApp finished');
}