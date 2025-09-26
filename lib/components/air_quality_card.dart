import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:intl/intl.dart';

class AirQualityCard extends StatelessWidget {
  final String status;
  final DateTime timestamp;
  
  const AirQualityCard({
    Key? key,
    required this.status,
    required this.timestamp,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: AirQualityColors.getStatusGradient(status),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildStatusIcon(),
                  const SizedBox(width: 8),
                  Text(
                    'Air Quality: ${_getStatusText()}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildInfoItem(
                    icon: Icons.insights,
                    label: 'Status',
                    value: _getStatusText(),
                  ),
                  _buildInfoItem(
                    icon: Icons.access_time,
                    label: 'Last Updated',
                    value: _formatTimestamp(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(color: Colors.white30),
              const SizedBox(height: 8),
              _buildRecommendation(),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildStatusIcon() {
    IconData iconData;
    
    switch (status.toLowerCase()) {
      case 'danger':
        iconData = Icons.dangerous;
        break;
      case 'warning':
        iconData = Icons.warning_amber;
        break;
      case 'safe':
        iconData = Icons.check_circle;
        break;
      default:
        iconData = Icons.help;
    }
    
    return Icon(
      iconData,
      color: Colors.white,
      size: 24,
    );
  }
  
  Widget _buildInfoItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              color: Colors.white70,
              size: 16,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.white70,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
  
  Widget _buildRecommendation() {
    String recommendation;
    
    switch (status.toLowerCase()) {
      case 'danger':
        recommendation = 'Evacuate immediately and ventilate the area.';
        break;
      case 'warning':
        recommendation = 'Open windows for ventilation and limit exposure.';
        break;
      case 'safe':
        recommendation = 'Air quality is good. No action needed.';
        break;
      default:
        recommendation = 'Status unknown. Check device connection.';
    }
    
    return Row(
      children: [
        const Icon(
          Icons.lightbulb_outline,
          color: Colors.white,
          size: 18,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            recommendation,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
  
  String _getStatusText() {
    switch (status.toLowerCase()) {
      case 'danger':
        return 'Dangerous';
      case 'warning':
        return 'Unhealthy';
      case 'safe':
        return 'Good';
      default:
        return 'Unknown';
    }
  }
  
  String _formatTimestamp() {
    return DateFormat('MMM d, h:mm a').format(timestamp);
  }
}