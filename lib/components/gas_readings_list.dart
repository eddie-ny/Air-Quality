// lib/components/gas_readings_list.dart
import 'package:flutter/material.dart';
import '../models/air_quality_data.dart'; // Import AirQualityData and GasReading
import '../theme/app_theme.dart'; // For AirQualityColors

class GasReadingsList extends StatelessWidget {
  // FIX: Changed to accept a Map<String, GasReading> as per original design
  final Map<String, GasReading> readings; 
  
  const GasReadingsList({
    Key? key,
    required this.readings,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (readings.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        alignment: Alignment.center,
        child: const Text('No detailed gas readings available.'),
      );
    }

    final sortedReadings = readings.values.toList()
      ..sort((a, b) {
        // Sort by status severity first (danger, warning, safe)
        // Ensure status is not null before using it for comparison
        final statusA = a.status.toLowerCase();
        final statusB = b.status.toLowerCase();
        final statusComparison = _getStatusPriority(statusB) - _getStatusPriority(statusA);
        if (statusComparison != 0) return statusComparison;
        
        // Then sort by name
        return a.name.compareTo(b.name);
      });
    
    return ListView.builder(
      shrinkWrap: true, // Make list view only take as much space as its children
      physics: const NeverScrollableScrollPhysics(), // Disable scrolling inside a scroll view
      itemCount: sortedReadings.length,
      itemBuilder: (context, index) {
        final reading = sortedReadings[index];
        return GasReadingItem(reading: reading);
      },
    );
  }
  
  // Helper for sorting priority
  int _getStatusPriority(String status) {
    switch (status) {
      case 'danger':
        return 3;
      case 'warning':
        return 2;
      case 'safe':
      default:
        return 1;
    }
  }
}

class GasReadingItem extends StatelessWidget {
  final GasReading reading;
  
  const GasReadingItem({
    Key? key,
    required this.reading,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Ensure reading.status is not null before using it
    final String effectiveStatus = reading.status.isNotEmpty ? reading.status : 'unknown';
    final statusColor = AirQualityColors.getStatusColor(effectiveStatus);
    
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: statusColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reading.name,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _getSubstanceDescription(reading.name),
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: statusColor,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    effectiveStatus.toUpperCase(),
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildProgressIndicator(reading, statusColor),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Current: ${reading.value.toStringAsFixed(2)} ${reading.unit}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _getThresholdText(reading), // Pass reading to helper
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildProgressIndicator(GasReading reading, Color statusColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: reading.percentage,
            backgroundColor: Colors.grey.withOpacity(0.2),
            valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            minHeight: 12,
          ),
        ),
      ],
    );
  }
  
  // FIX: _getThresholdText now takes a GasReading object
  String _getThresholdText(GasReading reading) {
    switch (reading.status.toLowerCase()) {
      case 'danger':
        return '> ${reading.dangerThreshold} ${reading.unit}';
      case 'warning':
        return '> ${reading.warningThreshold} ${reading.unit}';
      case 'safe':
      default:
        // For 'safe', typically display the warning threshold as the upper safe limit
        return '< ${reading.warningThreshold} ${reading.unit}';
    }
  }
  
  String _getSubstanceDescription(String gasName) {
    switch (gasName.toUpperCase()) {
      case 'CO':
        return 'Carbon Monoxide - Colorless, odorless toxic gas';
      case 'CO2':
        return 'Carbon Dioxide - Colorless gas, high levels can cause asphyxiation';
      case 'CH4':
        return 'Methane - Primary component of natural gas, highly flammable';
      case 'LPG':
        return 'Liquefied Petroleum Gas - Flammable mixture used as fuel';
      case 'SMOKE':
        return 'Smoke particles - Can indicate fire or combustion';
      case 'NH3':
        return 'Ammonia - Colorless gas with pungent smell';
      case 'H2S':
        return 'Hydrogen Sulfide - Toxic gas with rotten egg smell';
      case 'O3':
        return 'Ozone - Reactive gas that can be harmful at ground level';
      case 'VOC':
        return 'Volatile Organic Compounds - Various organic chemicals';
      case 'NO2':
        return 'Nitrogen Dioxide - Toxic gas from combustion processes';
      default:
        return 'Gas substance detected in the air';
    }
  }
}