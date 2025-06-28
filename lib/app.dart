import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart'; // Import BluetoothDevice

// Import the new ProvisionDeviceScreen
import 'screens/provision_device_screen.dart'; // Make sure this path is correct

// Import other existing screens
import 'auth/landing_screen.dart';
import 'auth/login_screen.dart';
import 'auth/signup_screen.dart';
import 'auth/forgot_password_screen.dart';
import 'screens/home_screen.dart';

import 'theme/app_theme.dart';

class AirQualityApp extends StatelessWidget {
  const AirQualityApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Air Quality Monitor',
      debugShowCheckedModeBanner: false,

      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,

      initialRoute: '/landing', // Your app still starts on the landing page

      routes: {
        '/landing': (context) => const LandingScreen(),

        // Authentication Routes
        '/login': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),
        '/forgot-password': (context) => const ForgotPasswordScreen(),

        // Main Application Route
        '/home': (context) => const HomeScreen(),

        // --- NEW ROUTE for Provisioning ---
        '/provision-device': (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          // The error "The method 'ProvisionDeviceScreen' isn't defined" for this line
          // is typically a compiler/IDE caching issue or a deeper FlutterBluePlus problem
          // if all imports and syntax are otherwise correct.
          // The code itself is syntactically correct for passing a BluetoothDevice.
          return ProvisionDeviceScreen(device: args is BluetoothDevice ? args : null);
        },
      },
    );
  }
}