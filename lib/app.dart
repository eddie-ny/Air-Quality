import 'package:flutter/material.dart';

// Import the new LandingScreen
import 'auth/landing_screen.dart'; // Import your new landing page

// Import your authentication screens
import 'auth/login_screen.dart';
import 'auth/signup_screen.dart';
import 'auth/forgot_password_screen.dart';

// Import your main application screen (the one with the BottomNavigationBar)
import 'screens/home_screen.dart';

// Import your theme definitions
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

      // --- CRUCIAL CHANGE: Set LandingScreen as the initial route ---
      initialRoute: '/landing',

      routes: {
        // Landing Page Route
        '/landing': (context) => const LandingScreen(), // The new entry point

        // Authentication Routes
        '/login': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),
        '/forgot-password': (context) => const ForgotPasswordScreen(),

        // Main Application Route
        '/home': (context) => const HomeScreen(),
      },
    );
  }
}