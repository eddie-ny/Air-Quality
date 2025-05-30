import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class StatusBanner extends StatelessWidget {
  final String status;
  final String message;
  final String details;
  
  const StatusBanner({
    Key? key,
    required this.status,
    required this.message,
    required this.details,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: _getBackgroundColor().withOpacity(0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: _getBackgroundColor(),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _getStatusIcon(),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _getTextColor(),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    details,
                    style: TextStyle(
                      fontSize: 14,
                      color: _getTextColor().withOpacity(0.8),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _getStatusIcon() {
    IconData iconData;
    Color iconColor;
    
    switch (status.toLowerCase()) {
      case 'danger':
        iconData = Icons.dangerous;
        iconColor = AirQualityColors.danger;
        break;
      case 'warning':
        iconData = Icons.warning_amber;
        iconColor = AirQualityColors.warning;
        break;
      case 'safe':
        iconData = Icons.check_circle;
        iconColor = AirQualityColors.safe;
        break;
      case 'error':
        iconData = Icons.error_outline;
        iconColor = Colors.red;
        break;
      case 'unknown':
      default:
        iconData = Icons.help_outline;
        iconColor = Colors.grey;
    }
    
    return Icon(
      iconData,
      color: iconColor,
      size: 36,
    );
  }
  
  Color _getBackgroundColor() {
    switch (status.toLowerCase()) {
      case 'danger':
        return AirQualityColors.danger;
      case 'warning':
        return AirQualityColors.warning;
      case 'safe':
        return AirQualityColors.safe;
      case 'error':
        return Colors.red;
      case 'unknown':
      default:
        return Colors.grey;
    }
  }
  
  Color _getTextColor() {
    switch (status.toLowerCase()) {
      case 'danger':
        return AirQualityColors.danger.darken(20);
      case 'warning':
        return AirQualityColors.warning.darken(30);
      case 'safe':
        return AirQualityColors.safe.darken(20);
      case 'error':
        return Colors.red.darken(10);
      case 'unknown':
      default:
        return Colors.grey.darken(20);
    }
  }
}

extension ColorExtension on Color {
  Color darken([int percent = 10]) {
    assert(1 <= percent && percent <= 100);
    final f = 1 - percent / 100;
    return Color.fromARGB(
      alpha,
      (red * f).round(),
      (green * f).round(),
      (blue * f).round(),
    );
  }
  
  Color lighten([int percent = 10]) {
    assert(1 <= percent && percent <= 100);
    final p = percent / 100;
    return Color.fromARGB(
      alpha,
      red + ((255 - red) * p).round(),
      green + ((255 - green) * p).round(),
      blue + ((255 - blue) * p).round(),
    );
  }
}