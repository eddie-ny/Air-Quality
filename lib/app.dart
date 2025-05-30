import 'package:flutter/material.dart';
// Remove Provider import - not needed here anymore
// import 'package:provider/provider.dart';

import 'screens/home_screen.dart'; // Your main screen
// Remove SettingsProvider import - not needed here anymore
// import 'providers/settings_provider.dart';
import 'theme/app_theme.dart'; // Your theme definitions
// Remove AirQualityProvider import - not needed here anymore
// import 'providers/air_quality_provider.dart';

// --- Make sure this import path and widget name are correct ---
import 'screens/device_screen.dart'; // Example path and widget name (Needed for routing)
// ----------------------------------------------------------

class AirQualityApp extends StatelessWidget {
  const AirQualityApp({super.key});

  @override
  Widget build(BuildContext context) {
    // --- REMOVED: MultiProvider widget and its providers list ---
    // The providers are now defined and managed higher up in main.dart

    return MaterialApp(
      title: 'Air Quality Monitor',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: const HomeScreen(), // The initial screen shown when the app starts

      // --- Define Named Routes ---
      // This property tells Flutter how to build widgets for specific named routes.
      routes: {
        // The route for the devices screen.
        // When Navigator.pushNamed(context, '/devices') is called,
        // this function will build the DevicesScreen widget.
        '/devices': (context) => const DeviceScreen(), // Make sure DevicesScreen() is the correct widget name

        // Add other named routes here if your app uses them, e.g.:
        // '/settings': (context) => const SettingsScreen(), // If navigating directly to Settings
        // If SettingsScreen is part of your HomeScreen's NavigationBar,
        // you don't need a separate named route for it here.
        // '/profile': (context) => const ProfileScreen(),
      },
      // --- END: Define Named Routes ---

      // Optional: You could use onGenerateRoute instead for more complex route handling
      // (remove the 'routes' property above if you uncomment and use this):
      // onGenerateRoute: (settings) {
      //   switch (settings.name) {
      //     case '/devices':
      //       // Example of accessing arguments: final args = settings.arguments;
      //       return MaterialPageRoute(builder: (context) => const DevicesScreen());
      //     // Add other cases for different routes
      //     default:
      //       // Optionally handle unknown routes, maybe show an error screen
      //       return null; // Returning null indicates the route was not found
      //   }
      // },
    );
    // --- END: Removed MultiProvider ---
  }
}

// NOTE: This app.dart file should NOT contain the implementations
// of your screens, providers, or services. It should only contain
// the root app widget (AirQualityApp) and basic app-level setup
// like MaterialApp, theme, and route definitions.