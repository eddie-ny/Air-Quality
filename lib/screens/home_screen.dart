import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../components/air_quality_card.dart';
import '../components/gas_readings_list.dart';
import '../components/status_banner.dart';
import '../components/connection_status.dart';
import '../models/air_quality_data.dart';
import '../providers/air_quality_provider.dart';
import '../screens/device_screen.dart';
import '../screens/history_screen.dart';
import '../screens/settings_screen.dart';
import '../providers/device_provider.dart';
import '../constants/gas_thresholds.dart'; 

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  late final List<Widget> _screens;
  late VoidCallback _deviceListener; 

  @override
  void initState() {
    super.initState();
    // Initialize _screens list with a callback for DashboardTab
    _screens = [
      // Pass a callback function to DashboardTab
      DashboardTab(onGoToDeviceSetup: _goToDeviceTab), 
      const HistoryScreen(),
      const DeviceScreen(),
      const SettingsScreen(),
    ];

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final deviceProvider = Provider.of<DeviceProvider>(context, listen: false);
      final airQualityProvider = Provider.of<AirQualityProvider>(context, listen: false);
      
      _deviceListener = () {
        debugPrint('HomeScreen: DeviceProvider state changed. Informing AirQualityProvider.');
        airQualityProvider.setActiveDevice(deviceProvider.selectedActiveDeviceId);
        airQualityProvider.fetchLatestData(); 
      };

      deviceProvider.addListener(_deviceListener);

      if (deviceProvider.selectedActiveDeviceId != null) {
        airQualityProvider.setActiveDevice(deviceProvider.selectedActiveDeviceId);
        airQualityProvider.fetchLatestData();
      } else {
        debugPrint('HomeScreen: No active device selected on startup. Dashboard will show "No Data".');
      }
    });
  }

  @override
  void dispose() {
    Provider.of<DeviceProvider>(context, listen: false).removeListener(_deviceListener);
    super.dispose();
  }

  // --- New method to programmatically change the selected tab ---
  void _goToDeviceTab() {
    setState(() {
      _selectedIndex = 2; // Assuming 'Device' tab is at index 2
    });
    // Optional: Trigger scan when moving to device tab
    Provider.of<DeviceProvider>(context, listen: false).scanForDevices();
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: _screens[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
            final deviceProvider = Provider.of<DeviceProvider>(context, listen: false);
            final airQualityProvider = Provider.of<AirQualityProvider>(context, listen: false);

            if (index == 0) { // Dashboard index
              airQualityProvider.fetchLatestData(); 
            } else if (index == 1) { // History index
              airQualityProvider.fetchHistoryData();
            } else if (index == 2) { // Device index
              deviceProvider.scanForDevices();
            }
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.devices_outlined),
            selectedIcon: Icon(Icons.devices),
            label: 'Device',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

// FIX: DashboardTab now accepts a callback
class DashboardTab extends StatefulWidget {
  final VoidCallback onGoToDeviceSetup; // Callback to switch to device tab

  const DashboardTab({
    Key? key,
    required this.onGoToDeviceSetup, // Make it a required parameter
  }) : super(key: key);

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  @override
  Widget build(BuildContext context) {
    final deviceProvider = Provider.of<DeviceProvider>(context);
    final String? activeDeviceId = deviceProvider.selectedActiveDeviceId;

    return Consumer<AirQualityProvider>(
      builder: (context, airQualityProvider, child) {
        if (activeDeviceId == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.devices_other, size: 60, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text(
                    'No active device selected.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Please go to the "Device" tab to select or provision a device to monitor its air quality.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () {
                      // FIX: Use the callback to notify parent (HomeScreen) to change tab
                      widget.onGoToDeviceSetup(); 
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Go to Device Setup'),
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: RefreshIndicator(
            onRefresh: () => airQualityProvider.fetchLatestData(),
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  expandedHeight: 120,
                  floating: true,
                  pinned: true,
                  snap: true,
                  title: Text(
                    'Air Quality: ${deviceProvider.userDevices[activeDeviceId]?.name ?? activeDeviceId.substring(0, 8)}', // Fixed null-safety here
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  flexibleSpace: FlexibleSpaceBar(
                    background: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Theme.of(context).colorScheme.primary.withOpacity(0.7),
                            Theme.of(context).colorScheme.primary.withOpacity(0.5),
                          ],
                        ),
                      ),
                    ),
                  ),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: () => airQualityProvider.fetchLatestData(),
                    ),
                  ],
                ),
                
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ConnectionStatusWidget(),
                        
                        const SizedBox(height: 16),
                        
                        _buildStatusBanner(context, airQualityProvider),
                        
                        const SizedBox(height: 24),
                        
                        Text(
                          'Current Air Quality',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 8),
                        
                        _buildAirQualityCard(context, airQualityProvider),
                        
                        const SizedBox(height: 24),
                        
                        Text(
                          'Detected Substances (MQ2 Overall)',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 8),
                        
                        _buildGasReadingsList(context, airQualityProvider),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
  
  Widget _buildStatusBanner(BuildContext context, AirQualityProvider provider) {
    final data = provider.currentData;
    
    if (provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    
    if (provider.error.isNotEmpty) {
      return StatusBanner(
        status: 'error',
        message: 'Error loading data',
        details: provider.error,
      );
    }
    
    if (data == null || data.overallStatus == null || data.recommendation == null) {
      return const StatusBanner(
        status: 'unknown',
        message: 'No Data Available',
        details: 'Waiting for sensor data...',
      );
    }
    
    return StatusBanner(
      status: data.overallStatus!.toLowerCase(),
      message: data.overallStatus!, 
      details: data.recommendation!,
    );
  }

  Widget _buildAirQualityCard(BuildContext context, AirQualityProvider provider) {
    final data = provider.currentData;
    
    if (provider.isLoading) {
      return const SizedBox(
        height: 100,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    
    if (data == null || data.overallStatus == null) {
      return const SizedBox(
        height: 100,
        child: Center(
          child: Text('No air quality data available'),
        ),
      );
    }
    
    return AirQualityCard(
      status: data.overallStatus!,
      timestamp: data.timestamp,
    );
  }

  Widget _buildGasReadingsList(BuildContext context, AirQualityProvider provider) {
    final data = provider.currentData;
    
    if (provider.isLoading) {
      return const SizedBox(
        height: 100,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    
    if (data == null || data.ppm == null || data.overallStatus == null) {
      return Container(
        height: 100,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
          ),
        ),
        child: const Text('No specific gas readings available'),
      );
    }
    
    final double safeThreshold = GasThresholds.thresholds['LPG']!['safe']!;
    final double warningThreshold = GasThresholds.thresholds['LPG']!['warning']!;
    final double dangerThreshold = GasThresholds.thresholds['LPG']!['danger']!;

    final List<GasReading> mq2Readings = [
      GasReading(
        name: 'MQ2 (LPG/Smoke)',
        value: data.ppm!,
        unit: 'ppm',
        status: data.overallStatus!,
        safeThreshold: safeThreshold,
        warningThreshold: warningThreshold,
        dangerThreshold: dangerThreshold,
      )
    ];

    final Map<String, GasReading> readingsMap = {
      for (var reading in mq2Readings) reading.name: reading,
    };

    return GasReadingsList(readings: readingsMap);
  }
}