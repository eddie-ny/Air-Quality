import 'package:flutter/material.dart';
import '../models/air_quality_data.dart';
import '../theme/app_theme.dart'; // For AirQualityColors
import 'package:intl/intl.dart';

class HistoryList extends StatelessWidget {
  final List<AirQualityData> data;

  const HistoryList({
    Key? key,
    required this.data,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: data.length,
      itemBuilder: (context, index) {
        final item = data[index];
        // Ensure overallStatus is not null before using it with AirQualityColors.
        // Provide a fallback if it's unexpected to be null, or use ! if it's guaranteed.
        final statusColor = AirQualityColors.getStatusColor(item.overallStatus ?? 'unknown'); // FIX: Null-safety check

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      DateFormat('MMM d, yyyy').format(item.timestamp),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      DateFormat('h:mm a').format(item.timestamp),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // FIX: Null-safety check for item.overallStatus
                    _getStatusIcon(item.overallStatus ?? 'unknown'), // Provide fallback
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            // FIX: Null-safety check for item.overallStatus
                            _getStatusText(item.overallStatus ?? 'unknown'), // Provide fallback
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          // FIX: Null-safety check for item.ppm
                          Text(
                            'PPM: ${item.ppm?.toStringAsFixed(1) ?? 'N/A'}', // Display PPM, handle null
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  // FIX: Null-safety check for item.recommendation
                  item.recommendation ?? 'No specific recommendation available.', // Provide fallback
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                // Optional: Display raw Rs, R0 for debugging/info if needed
                Text(
                  'Raw Rs: ${item.rs.toStringAsFixed(2)} kΩ, R0: ${item.r0.toStringAsFixed(2)} kΩ',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic, color: Colors.grey),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Helper methods from your original HistoryList
  Widget _getStatusIcon(String status) {
    IconData iconData;
    // FIX: Ensure AirQualityColors is used correctly with null-checked status
    Color iconColor = AirQualityColors.getStatusColor(status);

    switch (status.toLowerCase()) {
      case 'safe':
        iconData = Icons.check_circle_outline;
        break;
      case 'warning':
        iconData = Icons.warning_amber_outlined;
        break;
      case 'danger':
        iconData = Icons.dangerous_outlined;
        break;
      default:
        iconData = Icons.info_outline;
        break;
    }

    return Icon(
      iconData,
      color: iconColor,
      size: 24,
    );
  }

  String _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'safe':
        return 'Air Quality: Good';
      case 'warning':
        return 'Air Quality: Warning';
      case 'danger':
        return 'Air Quality: Dangerous';
      default:
        return 'Air Quality: Unknown';
    }
  }
}