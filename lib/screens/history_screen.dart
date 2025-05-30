import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/air_quality_provider.dart';
// Removed the import for history_chart.dart
import '../components/history_list.dart'; // Keep this import for the Records tab
import 'package:intl/intl.dart';
import 'package:flutter/foundation.dart'; // Import for debugPrint

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({Key? key}) : super(key: key);

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedPeriod = 7; // Default to 7 days

  @override
  void initState() {
    super.initState();
    debugPrint('HistoryScreen: initState START'); // Added Print
    // --- Set TabController length to 1 for only one tab ---
    _tabController = TabController(length: 1, vsync: this);
    debugPrint('HistoryScreen: TabController initialized with length 1'); // Added Print

    // Load history data when screen is shown
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('HistoryScreen: addPostFrameCallback triggered'); // Added Print
      _loadHistoryData();
    });
    debugPrint('HistoryScreen: initState END'); // Added Print
  }

  @override
  void dispose() {
    debugPrint('HistoryScreen: dispose START'); // Added Print
    _tabController.dispose();
    debugPrint('HistoryScreen: TabController disposed'); // Added Print
    super.dispose();
    debugPrint('HistoryScreen: dispose END'); // Added Print
  }

  void _loadHistoryData() {
    debugPrint('HistoryScreen: _loadHistoryData called'); // Added Print
    context.read<AirQualityProvider>().fetchHistoryData(days: _selectedPeriod);
  }

  @override
  Widget build(BuildContext context) {
    debugPrint('HistoryScreen: build START'); // Added Print
    return Scaffold(
      appBar: AppBar(
        title: const Text('Air Quality History'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            // --- Only the Records tab definition ---
            Tab(text: 'Records'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Period selector
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                const Text('Time Period:'),
                const SizedBox(width: 16),
                Expanded(
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment<int>(
                        value: 1,
                        label: Text('24h'),
                      ),
                      ButtonSegment<int>(
                        value: 7,
                        label: Text('Week'),
                      ),
                      ButtonSegment<int>(
                        value: 30,
                        label: Text('Month'),
                      ),
                    ],
                    selected: {_selectedPeriod},
                    onSelectionChanged: (Set<int> selected) {
                      debugPrint('HistoryScreen: Period changed to ${selected.first}'); // Added Print
                      setState(() {
                        _selectedPeriod = selected.first;
                        _loadHistoryData();
                      });
                    },
                  ),
                ),
              ],
            ),
          ),

          // Date range display
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Text(
              _getDateRangeText(),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),

          const SizedBox(height: 8),

          // Tab content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // --- Only include the Records tab content ---
                _buildRecordsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Removed the _buildChartsTab method entirely ---

  // This method builds the Records tab content
  Widget _buildRecordsTab() {
    debugPrint('HistoryScreen: _buildRecordsTab START'); // Added Print
    return Consumer<AirQualityProvider>(
      builder: (context, provider, child) {
         debugPrint('HistoryScreen: _buildRecordsTab - Consumer builder running'); // Added Print

        if (provider.isLoading) {
          debugPrint('HistoryScreen: _buildRecordsTab - Loading state, showing spinner'); // Added Print
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.historyData.isEmpty) {
          debugPrint('HistoryScreen: _buildRecordsTab - historyData is empty, showing "No data available" text'); // Added Print
          return const Center(
            child: Text('No history data available for the selected period'),
          );
        }

        debugPrint('HistoryScreen: _buildRecordsTab - historyData is NOT empty (${provider.historyData.length} items), ABOUT TO RETURN HISTORYLIST'); // Added Print
        // Return the actual HistoryList widget
        return HistoryList(data: provider.historyData);
      },
    );
  }


  String _getDateRangeText() {
    final now = DateTime.now();
    final start = now.subtract(Duration(days: _selectedPeriod));

    final formatter = DateFormat('MMM d, yyyy');
    return 'From ${formatter.format(start)} to ${formatter.format(now)}';
  }
}