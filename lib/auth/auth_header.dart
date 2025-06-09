// lib/auth/auth_header.dart
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../theme/app_theme.dart'; // Still imports app_theme.dart to access AuthUiColors

class AuthHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData logoIcon;
  final VoidCallback? onBackPress;

  const AuthHeader({
    Key? key,
    required this.title,
    required this.subtitle,
    required this.logoIcon,
    this.onBackPress,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(top: 60, bottom: 40, left: 20, right: 20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AuthUiColors.primaryGreen, AuthUiColors.darkGreenGradient],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(
        children: [
          if (onBackPress != null)
            Positioned(
              top: 0,
              left: 0,
              child: GestureDetector(
                onTap: onBackPress,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: Colors.white.withOpacity(0.2),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.arrow_back, size: 24, color: AuthUiColors.white),
                ),
              ),
            ),
          Column(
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
                child: FaIcon(logoIcon, size: 40, color: AuthUiColors.white),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AuthUiColors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 16,
                  color: AuthUiColors.white.withOpacity(0.9),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ],
      ),
    );
  }
}