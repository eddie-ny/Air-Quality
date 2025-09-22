import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart'; // For BluetoothDevice
import 'package:firebase_auth/firebase_auth.dart'; // For auth state
// If you're using providers globally

// Auth-related screens
import 'auth/landing_screen.dart';
import 'auth/login_screen.dart';
import 'auth/signup_screen.dart';
import 'auth/forgot_password_screen.dart';

// Main app screens
import 'screens/home_screen.dart';
import 'screens/provision_device_screen.dart';

// App theme
import 'theme/app_theme.dart';

class AirQualityApp extends StatelessWidget {
  const AirQualityApp({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const MaterialApp(
            home: Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final bool isLoggedIn = snapshot.hasData && snapshot.data != null;

        return MaterialApp(
          title: 'Air Quality Monitor',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.system,
          home: isLoggedIn ? const HomeScreen() : const LandingScreen(),


          routes: {
            '/landing': (context) => const LandingScreen(),
            '/login': (context) => const LoginScreen(),
            '/signup': (context) => const SignupScreen(),
            '/forgot-password': (context) => const ForgotPasswordScreen(),
            '/home': (context) => const HomeScreen(),
          },

          onGenerateRoute: (settings) {
            if (settings.name == '/provision-device') {
              final args = settings.arguments;

              return MaterialPageRoute(
                builder: (context) => ProvisionDeviceScreen(
                  device: args is BluetoothDevice ? args : null,
                ),
              );
            }

            // Optional: fallback for unknown routes
            return MaterialPageRoute(
              builder: (context) => const Scaffold(
                body: Center(
                  child: Text('Page not found'),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
