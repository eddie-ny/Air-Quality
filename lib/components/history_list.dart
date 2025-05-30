import 'package:flutter/material.dart';
import '../models/air_quality_data.dart';
import '../theme/app_theme.dart';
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
      padding: const EdgeInsets.all(16),
      itemBuilder: (context, index) {
        final item = data[index];
        return HistoryListItem(item: item);
      },
    );
  }
}

class HistoryListItem extends StatelessWidget {
  final AirQualityData item;
  
  const HistoryListItem({
    Key? key,
    required this.item,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final statusColor = AirQualityColors.getStatusColor(item.overallStatus);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showDetailDialog(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status header
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _getStatusIcon(item.overallStatus),
                    color: statusColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _getStatusText(item.overallStatus),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    DateFormat('MMM d, yyyy h:mm a').format(item.timestamp),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            
            // Content
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Recommendation
                  Text(
                    item.recommendation,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Detected substances
                  Text(
                    'Detected Substances:',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  
                  const SizedBox(height: 8),
                  
                  // List of substances
                  if (item.readings.isEmpty)
                    const Text('No substances detected')
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: item.readings.entries.map((entry) {
                        final reading = entry.value;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AirQualityColors.getStatusColor(reading.status)
                                .withOpacity(0.1),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AirQualityColors.getStatusColor(reading.status)
                                  .withOpacity(0.3),
                            ),
                          ),
                          child: Text(
                            '${reading.name}: ${reading.value.toStringAsFixed(2)} ${reading.unit}',
                            style: TextStyle(
                              fontSize: 12,
                              color: AirQualityColors.getStatusColor(reading.status),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  void _showDetailDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(
                _getStatusIcon(item.overallStatus),
                color: AirQualityColors.getStatusColor(item.overallStatus),
              ),
              const SizedBox(width: 8),
              const Text('Air Quality Details'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Timestamp
                Text(
                  'Recorded on: ${DateFormat('MMMM d, yyyy').format(item.timestamp)}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                Text(
                  'Time: ${DateFormat('h:mm:ss a').format(item.timestamp)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                
                const SizedBox(height: 16),
                
                // Status
                Row(
                  children: [
                    const Text('Status: '),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AirQualityColors.getStatusColor(item.overallStatus)
                            .withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _getStatusText(item.overallStatus),
                        style: TextStyle(
                          color: AirQualityColors.getStatusColor(item.overallStatus),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // Recommendation
                Text(
                  'Recommendation:',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                Text(item.recommendation),
                
                const SizedBox(height: 16),
                
                // Gas readings
                Text(
                  'Gas Readings:',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                
                const SizedBox(height: 8),
                
                ...item.readings.entries.map((entry) {
                  final reading = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: AirQualityColors.getStatusColor(reading.status),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${reading.name}: ${reading.value.toStringAsFixed(2)} ${reading.unit}',
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AirQualityColors.getStatusColor(reading.status)
                                .withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            reading.status.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              color: AirQualityColors.getStatusColor(reading.status),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
  
  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'danger':
        return Icons.dangerous;
      case 'warning':
        return Icons.warning_amber;
      case 'safe':
        return Icons.check_circle;
      default:
        return Icons.help_outline;
    }
  }
  
  String _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'danger':
        return 'Dangerous';
      case 'warning':
        return 'Warning';
      case 'safe':
        return 'Safe';
      default:
        return 'Unknown';
    }
  }
}