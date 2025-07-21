// import 'package:flutter/material.dart';
// import 'package:fl_chart/fl_chart.dart';
// import '../models/air_quality_data.dart';
// import '../theme/app_theme.dart';
// import 'package:intl/intl.dart';

// class HistoryChart extends StatelessWidget {
//   final List<AirQualityData> data;
//   final int period;

//   const HistoryChart({
//     Key? key,
//     required this.data,
//     required this.period,
//   }) : super(key: key);

//   @override
//   Widget build(BuildContext context) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(horizontal: 8.0),
//       child: LineChart(
//         LineChartData(
//           gridData: FlGridData(
//             show: true,
//             drawVerticalLine: true,
//             horizontalInterval: 1,
//             verticalInterval: 1,
//             getDrawingHorizontalLine: (value) {
//               return FlLine(
//                 color: Colors.grey.withOpacity(0.2),
//                 strokeWidth: 1,
//               );
//             },
//             getDrawingVerticalLine: (value) {
//               return FlLine(
//                 color: Colors.grey.withOpacity(0.2),
//                 strokeWidth: 1,
//               );
//             },
//           ),
//           titlesData: FlTitlesData(
//             show: true,
//             rightTitles: AxisTitles(
//               sideTitles: SideTitles(showTitles: false),
//             ),
//             topTitles: AxisTitles(
//               sideTitles: SideTitles(showTitles: false),
//             ),
//             bottomTitles: AxisTitles(
//               sideTitles: SideTitles(
//                 showTitles: true,
//                 reservedSize: 30, // Controls overall space for titles
//                 interval: _getXAxisInterval(),
//                 getTitlesWidget: _bottomTitleWidgets,
//                 // Removed: space: 8.0,
//               ),
//             ),
//             leftTitles: AxisTitles(
//               sideTitles: SideTitles(
//                 showTitles: true,
//                 interval: 1,
//                 getTitlesWidget: _leftTitleWidgets,
//                 reservedSize: 42, // Controls overall space for titles
//                 // Removed: space: 8.0,
//               ),
//             ),
//           ),
//           borderData: FlBorderData(
//             show: true,
//             border: Border.all(color: Colors.grey.withOpacity(0.2)),
//           ),
//           minX: _getMinX(),
//           maxX: _getMaxX(),
//           minY: 0.5, // adjusted to avoid unused 0 baseline
//           maxY: 3,
//           lineBarsData: [
//             LineChartBarData(
//               spots: _getSpots(),
//               isCurved: true,
//               gradient: const LinearGradient(
//                 colors: [
//                   AirQualityColors.safe,
//                   AirQualityColors.warning,
//                   AirQualityColors.danger,
//                 ],
//               ),
//               barWidth: 3,
//               isStrokeCapRound: true,
//               dotData: FlDotData(
//                 show: true,
//                 getDotPainter: (spot, percent, barData, index) {
//                   final statusColor = _getColorForY(spot.y);
//                   return FlDotCirclePainter(
//                     radius: 4,
//                     color: statusColor,
//                     strokeWidth: 2,
//                     strokeColor: Colors.white,
//                   );
//                 },
//               ),
//               belowBarData: BarAreaData(
//                 show: true,
//                 gradient: LinearGradient(
//                   begin: Alignment.topCenter,
//                   end: Alignment.bottomCenter,
//                   colors: [
//                     AirQualityColors.danger.withOpacity(0.2),
//                     Colors.transparent,
//                   ],
//                 ),
//               ),
//             ),
//           ],
//           lineTouchData: LineTouchData(
//             touchTooltipData: LineTouchTooltipData(
//               getTooltipColor: (touchedSpot) =>
//                   Colors.blueGrey.withOpacity(0.8),
//               getTooltipItems: (touchedSpots) {
//                 return touchedSpots.map((touchedSpot) {
//                   final date = DateTime.fromMillisecondsSinceEpoch(
//                     touchedSpot.x.toInt(),
//                   );

//                   // Dynamic date format depending on period
//                   final tooltipFormat = period <= 1
//                       ? DateFormat('h:mm a')
//                       : period <= 7
//                           ? DateFormat('E, h a')
//                           : DateFormat('MMM d');

//                   final status = _getStatusFromY(touchedSpot.y);
//                   return LineTooltipItem(
//                     '${tooltipFormat.format(date)}\n',
//                     const TextStyle(
//                       color: Colors.white,
//                       fontWeight: FontWeight.bold,
//                     ),
//                     children: [
//                       TextSpan(
//                         text: status,
//                         style: TextStyle(
//                           color: _getColorForY(touchedSpot.y),
//                           fontWeight: FontWeight.bold,
//                         ),
//                       ),
//                     ],
//                   );
//                 }).toList();
//               },
//             ),
//           ),
//         ),
//       ),
//     );
//   }

//   List<FlSpot> _getSpots() {
//     if (data.isEmpty) return [];

//     final sortedData = List<AirQualityData>.from(data)
//       ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

//     return sortedData.map((item) {
//       final x = item.timestamp.millisecondsSinceEpoch.toDouble();
//       final y = _getYValueForStatus(item.overallStatus);
//       return FlSpot(x, y);
//     }).toList();
//   }

//   double _getYValueForStatus(String status) {
//     switch (status.toLowerCase()) {
//       case 'danger':
//         return 3.0;
//       case 'warning':
//         return 2.0;
//       case 'safe':
//         return 1.0;
//       default:
//         return 0.0;
//     }
//   }

//   String _getStatusFromY(double y) {
//     if (y >= 2.5) return 'Dangerous';
//     if (y >= 1.5) return 'Warning';
//     if (y >= 0.5) return 'Safe';
//     return 'Unknown';
//   }

//   Color _getColorForY(double y) {
//     if (y >= 2.5) return AirQualityColors.danger;
//     if (y >= 1.5) return AirQualityColors.warning;
//     if (y >= 0.5) return AirQualityColors.safe;
//     return Colors.grey;
//   }

//   double _getMinX() {
//     if (data.isEmpty) {
//       return DateTime.now()
//           .subtract(Duration(days: period))
//           .millisecondsSinceEpoch
//           .toDouble();
//     }

//     final oldestDate = DateTime.now().subtract(Duration(days: period));
//     return oldestDate.millisecondsSinceEpoch.toDouble();
//   }

//   double _getMaxX() {
//     if (data.isEmpty) {
//       return DateTime.now().millisecondsSinceEpoch.toDouble();
//     }

//     return DateTime.now().millisecondsSinceEpoch.toDouble();
//   }

//   double _getXAxisInterval() {
//     if (period <= 1) {
//       return const Duration(hours: 4).inMilliseconds.toDouble();
//     } else if (period <= 7) {
//       return const Duration(days: 1).inMilliseconds.toDouble();
//     } else {
//       return const Duration(days: 5).inMilliseconds.toDouble();
//     }
//   }

//   Widget _bottomTitleWidgets(double value, TitleMeta meta) {
//     final date = DateTime.fromMillisecondsSinceEpoch(value.toInt());
//     String text;

//     if (period <= 1) {
//       text = DateFormat('h a').format(date);
//     } else if (period <= 7) {
//       text = DateFormat('E').format(date);
//     } else {
//       text = DateFormat('MMM d').format(date);
//     }

//     // Directly return the SizedBox or Text widget
//     return SizedBox(
//       width: 40,
//       child: Text(
//         text,
//         textAlign: TextAlign.center,
//         style: const TextStyle(
//           fontSize: 10,
//           fontWeight: FontWeight.bold,
//           color: Colors.grey,
//         ),
//       ),
//     );
//   }

//   Widget _leftTitleWidgets(double value, TitleMeta meta) {
//     String text;

//     if (value == 0) {
//       text = '';
//     } else if (value == 1) {
//       text = 'Safe';
//     } else if (value == 2) {
//       text = 'Warning';
//     } else if (value == 3) {
//       text = 'Danger';
//     } else {
//       return Container();
//     }

//     // Directly return the SizedBox or Text widget
//     return SizedBox(
//       width: 40,
//       child: Text(
//         text,
//         textAlign: TextAlign.center,
//         style: TextStyle(
//           color: _getColorForY(value),
//           fontWeight: FontWeight.bold,
//           fontSize: 10,
//         ),
//       ),
//     );
//   }
// }