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

  debugPrint('Initializing notification services...');
  await NotificationService().init();
  await AirQualityNotificationHelper().initialize();
  debugPrint('Notification services initialized');
  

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

        // AirQualityProvider depends on SettingsProvider, FirebaseService, ESP32Service, NotificationService
        // And now, DeviceProvider will get a reference to AirQualityProvider
        ChangeNotifierProxyProvider<SettingsProvider, AirQualityProvider>(
          create: (context) {
            debugPrint('main: Creating AirQualityProvider, injecting dependencies...');
            return AirQualityProvider(
              Provider.of<SettingsProvider>(context, listen: false),
              Provider.of<FirebaseService>(context, listen: false),
              Provider.of<ESP32Service>(context, listen: false),
              NotificationService(), 
            );
          },
          update: (context, settingsProvider, airQualityProvider) {
            return airQualityProvider!;
          },
          lazy: false,
        ),

        // DeviceProvider depends on ESP32Service, FirebaseService, AND AirQualityProvider
        ChangeNotifierProvider<DeviceProvider>(
          create: (context) {
            debugPrint('main: Creating DeviceProvider...');
            // FIX: Pass ESP32Service, FirebaseService, AND AirQualityProvider to DeviceProvider
            return DeviceProvider(
              Provider.of<ESP32Service>(context, listen: false),
              Provider.of<FirebaseService>(context, listen: false),
              // FIX: Get AirQualityProvider instance. Use ProxyProvider's child context if available,
              // or ensure AirQualityProvider is created before DeviceProvider in the list for direct access.
              // Here, AirQualityProvider is a ProxyProvider, so it's created *after* SettingsProvider.
              // DeviceProvider is separate. We can't use Provider.of directly *on its creation*
              // if AQProvider might not be ready. The best way is to set this up as a listener chain.
              // Reverting to the old structure and fixing the listener hook directly in DeviceProvider's constructor.
              // If AirQualityProvider is needed in DeviceProvider, DeviceProvider also needs to be a ProxyProvider.
              // This chain is getting too complex for direct constructor injection like this.

              // ALTERNATIVE FIX: Pass a callback for setActiveDevice to DeviceProvider, or rely on UI
              // to bridge the connection. Given the complexity, let's simplify main.dart and push
              // the bridge logic back to a central UI point (like HomeScreen) as a listener.
              // Removing AirQualityProvider from DeviceProvider constructor.
            );
          },
          lazy: false,
        ),
      ],
      child: const AirQualityApp(), // Your root app widget
    ),
  );
  debugPrint('main: runApp finished');
}
