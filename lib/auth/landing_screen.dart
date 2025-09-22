import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter/gestures.dart'; // Crucial for TapGestureRecognizer
import '../theme/app_theme.dart'; // Access AuthUiColors

class LandingScreen extends StatelessWidget {
  const LandingScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> features = [
      {
        'icon': FontAwesomeIcons.wind,
        'title': 'Real-time Monitoring',
        'description': 'Monitor air quality in real-time with ESP32 sensors detecting harmful gases and pollutants.'
      },
      {
        'icon': FontAwesomeIcons.shieldHalved,
        'title': 'Safety Alerts',
        'description': 'Get instant notifications when dangerous gas levels are detected to keep you safe.'
      },
      {
        'icon': FontAwesomeIcons.chartBar,
        'title': 'Historical Data',
        'description': 'Track air quality trends over time with detailed history and analytics.'
      },
      {
        'icon': FontAwesomeIcons.bell,
        'title': 'Smart Notifications',
        'description': 'Customizable alerts for different gas types with sound and vibration options.'
      }
    ];

    final List<String> benefits = [
      'Detect CO, CO2, CH4, LPG, and other harmful gases',
      'Real-time data from ESP32 sensors',
      'Historical tracking and analytics',
      'Customizable safety alerts',
      'Multi-device support',
      'Cloud data backup'
    ];

    return Scaffold(
      backgroundColor: AuthUiColors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // --- Hero Section ---
            Container(
              padding: const EdgeInsets.only(top: 60, bottom: 40, left: 20, right: 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AuthUiColors.primaryGreen,
                    AuthUiColors.darkGreenGradient,
                    AuthUiColors.darkerGreenGradient,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: SizedBox(
                      width: double.infinity,
                      height: double.infinity,
                      child: Image.network(
                        'https://images.pexels.com/photos/1108572/pexels-photo-1108572.jpeg?auto=compress&cs=tinysrgb&w=800',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Container(
                      color: AuthUiColors.primaryGreen.withOpacity(0.8),
                    ),
                  ),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 20),
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(40),
                          color: Colors.white.withOpacity(0.2),
                        ),
                        alignment: Alignment.center,
                        child: const FaIcon(FontAwesomeIcons.wind, size: 48, color: AuthUiColors.white),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Air Quality Monitor',
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: AuthUiColors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Breathe safe with real-time air quality monitoring powered by ESP32 sensors',
                        style: TextStyle(
                          fontSize: 18,
                          color: AuthUiColors.white.withOpacity(0.9),
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      Row( // This is the Row at line ~115 (your reported error location)
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () {
                              Navigator.of(context).pushNamed('/login');
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AuthUiColors.white,
                              foregroundColor: AuthUiColors.primaryGreen,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 3,
                              shadowColor: Colors.black.withOpacity(0.1),
                            ),
                            // FIX: Swapped icon and label properties here
                            icon: const Icon(Icons.arrow_right_alt, size: 20), // ICON should be first
                            label: const Text( // TEXT should be second
                              'Get Started',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          OutlinedButton(
                            onPressed: () {
                              // Handle Learn More action
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AuthUiColors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              side: const BorderSide(color: AuthUiColors.white, width: 2),
                            ),
                            child: const Text(
                              'Learn More',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ],
              ),
            ),

            // --- Features Section ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 60),
              child: Column(
                children: [
                  Text(
                    'Why Choose Our Air Quality Monitor?',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AuthUiColors.textDark,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Advanced monitoring technology to keep you and your family safe',
                    style: TextStyle(
                      fontSize: 16,
                      color: AuthUiColors.textGrey,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 40),
                  Wrap(
                    spacing: 20,
                    runSpacing: 20,
                    alignment: WrapAlignment.center,
                    children: features.map((feature) {
                      return SizedBox(
                        width: (MediaQuery.of(context).size.width / 2) - 30,
                        child: Card(
                          elevation: 2,
                          shadowColor: Colors.black.withOpacity(0.1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: AuthUiColors.lightGreyBorder, width: 1),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(32),
                                    color: AuthUiColors.lightGreenBackground,
                                  ),
                                  alignment: Alignment.center,
                                  child: FaIcon(feature['icon'] as IconData, size: 32, color: AuthUiColors.primaryGreen),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  feature['title'] as String,
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: const Color.fromARGB(255, 243, 240, 240),
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  feature['description'] as String,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: const Color.fromARGB(255, 145, 144, 144),
                                    height: 1.4,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

            // --- Benefits Section ---
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 60),
              color: AuthUiColors.backgroundLightGrey,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Complete Air Quality Solution',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: AuthUiColors.textDark,
                          ),
                          textAlign: TextAlign.left,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Everything you need to monitor and maintain healthy air quality',
                          style: TextStyle(
                            fontSize: 16,
                            color: AuthUiColors.textGrey,
                            height: 1.5,
                          ),
                          textAlign: TextAlign.left,
                        ),
                        const SizedBox(height: 40),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: benefits.map((benefit) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const FaIcon(FontAwesomeIcons.circleCheck, size: 20, color: AuthUiColors.primaryGreen),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      benefit,
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: AuthUiColors.textDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  if (MediaQuery.of(context).size.width > 600)
                    Padding(
                      padding: const EdgeInsets.only(left: 40),
                      child: Container(
                        width: 200,
                        height: 300,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          image: const DecorationImage(
                            image: NetworkImage('https://images.pexels.com/photos/3735747/pexels-photo-3735747.jpeg?auto=compress&cs=tinysrgb&w=800'),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // --- CTA Section ---
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 60),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AuthUiColors.ctaLightGrey, AuthUiColors.white],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    'Ready to Start Monitoring?',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: AuthUiColors.textDark,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Join thousands of users who trust our air quality monitoring system',
                    style: TextStyle(
                      fontSize: 16,
                      color: AuthUiColors.textGrey,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pushNamed('/signup');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AuthUiColors.primaryGreen,
                      foregroundColor: AuthUiColors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 3,
                      shadowColor: Colors.black.withOpacity(0.1),
                    ),
                    // FIX: Swapped icon and label properties here
                    icon: const Icon(Icons.arrow_right_alt, size: 20), // ICON should be first
                    label: const Text( // TEXT should be second
                      'Create Free Account',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text.rich(
                    TextSpan(
                      text: 'Already have an account? ',
                      style: TextStyle(
                        fontSize: 14,
                        color: AuthUiColors.textGrey,
                      ),
                      children: [
                        TextSpan(
                          text: 'Sign in here',
                          style: TextStyle(
                            color: AuthUiColors.primaryGreen,
                            fontWeight: FontWeight.w600,
                          ),
                          recognizer: TapGestureRecognizer()
                            ..onTap = () {
                              Navigator.of(context).pushNamed('/login');
                            },
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}