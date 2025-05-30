import 'app.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'services/notification_service.dart';
import 'services/firebase_service.dart';
import 'providers/air_quality_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/device_provider.dart';
import 'firebase_options.dart';
import 'package:flutter/foundation.dart'; // Import for debugPrint


void main() async {
  debugPrint('main: App startup START'); // Added Print
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('main: WidgetsFlutterBinding initialized'); // Added Print


  // Set preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  debugPrint('main: Preferred orientations set'); // Added Print

  // Initialize Firebase
  debugPrint('main: Initializing Firebase...'); // Added Print
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  debugPrint('main: Firebase initialized'); // Added Print


  // Initialize notification service
  debugPrint('main: Initializing NotificationService...'); // Added Print
  await NotificationService().init(); // Assuming NotificationService is a singleton
  debugPrint('main: NotificationService initialized'); // Added Print


  debugPrint('main: Running runApp with MultiProvider...'); // Added Print
  // Run the app with providers
  runApp(
    MultiProvider(
      providers: [
        // --- Order is important: SettingsProvider must be before AirQualityProvider ---
        ChangeNotifierProvider<SettingsProvider>(
           create: (context) {
             debugPrint('main: Creating SettingsProvider...'); // Added Print
             return SettingsProvider(); // Your SettingsProvider should load settings inside its constructor
           },
           lazy: false, // Usually good to load settings immediately
        ),

        // --- Use ChangeNotifierProxyProvider to provide SettingsProvider to AirQualityProvider ---
        ChangeNotifierProxyProvider<SettingsProvider, AirQualityProvider>(
           // create: This is called once to create the initial instance.
           // The `settingsProvider` parameter here is the instance created above.
           create: (context) {
              debugPrint('main: Creating AirQualityProvider, injecting SettingsProvider...'); // Added Print
             final settingsProvider = Provider.of<SettingsProvider>(context, listen: false); // Get the instance without listening to avoid rebuild loops here
             return AirQualityProvider(settingsProvider); // Pass the settingsProvider to the constructor
           },
           // update: This is called whenever the SettingsProvider notifies listeners.
           // It allows you to rebuild or update the AirQualityProvider instance if needed.
           // In our design, AirQualityProvider *listens* to SettingsProvider internally,
           // so we just return the existing instance.
           update: (context, settingsProvider, airQualityProvider) {
             // debugPrint('main: AirQualityProvider update triggered (SettingsProvider changed), returning existing instance.'); // Added Print (can be chatty)
              // Return the existing instance. The listener inside airQualityProvider handles changes.
              // Handle potential null case if create somehow failed
              return airQualityProvider!;
           },
            lazy: false, // Often makes sense for AirQualityProvider to initialize immediately
        ),

        ChangeNotifierProvider<DeviceProvider>(
           create: (context) {
              debugPrint('main: Creating DeviceProvider...'); // Added Print
              return DeviceProvider();
           },
           lazy: false, // May want this to initialize early for scanning/status
        ),

        Provider<FirebaseService>( // FirebaseService seems stateless, Provider is suitable
           create: (context) {
              debugPrint('main: Creating FirebaseService...'); // Added Print
             return FirebaseService();
           },
        ),
        // Add other providers here if you have them
      ],
      child: const AirQualityApp(), // Your root app widget
    ),
  );
   debugPrint('main: runApp finished'); // Added Print
}