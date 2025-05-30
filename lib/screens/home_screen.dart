import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../components/air_quality_card.dart';
import '../components/gas_readings_list.dart';
import '../components/status_banner.dart';
import '../components/connection_status.dart';
import '../providers/air_quality_provider.dart';
import '../screens/device_screen.dart';
import '../screens/history_screen.dart';
import '../screens/settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  
  final List<Widget> _screens = [
    const DashboardTab(),
    const HistoryScreen(),
    const DeviceScreen(),
    const SettingsScreen(),
  ];
  
  @override
  void initState() {
    super.initState();
    // Fetch data when screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AirQualityProvider>().fetchLatestData();
    });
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

class DashboardTab extends StatelessWidget {
  const DashboardTab({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => context.read<AirQualityProvider>().fetchLatestData(),
        child: CustomScrollView(
          slivers: [
            // App Bar
            SliverAppBar(
              expandedHeight: 120,
              floating: true,
              pinned: true,
              snap: true,
              title: const Text(
                'Air Quality Monitor',
                style: TextStyle(fontWeight: FontWeight.bold),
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
                  onPressed: () => context.read<AirQualityProvider>().fetchLatestData(),
                ),
              ],
            ),
            
            // Content
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Connection status
                    const ConnectionStatusWidget(),
                    
                    const SizedBox(height: 16),
                    
                    // Air quality status banner
                    Consumer<AirQualityProvider>(
                      builder: (context, provider, child) {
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
                        
                        if (data == null) {
                          return const StatusBanner(
                            status: 'unknown',
                            message: 'No Data Available',
                            details: 'Connect to a device to monitor air quality',
                          );
                        }
                        
                        return StatusBanner(
                          status: data.overallStatus.toLowerCase(),
                          message: _getStatusMessage(data.overallStatus),
                          details: data.recommendation,
                        );
                      },
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Air quality metrics
                    Text(
                      'Current Air Quality',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    
                    const SizedBox(height: 8),
                    
                    // Overall air quality card
                    Consumer<AirQualityProvider>(
                      builder: (context, provider, child) {
                        final data = provider.currentData;
                        
                        if (provider.isLoading) {
                          return const SizedBox(
                            height: 100,
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        
                        if (data == null) {
                          return const SizedBox(
                            height: 100,
                            child: Center(
                              child: Text('No air quality data available'),
                            ),
                          );
                        }
                        
                        return AirQualityCard(
                          status: data.overallStatus,
                          timestamp: data.timestamp,
                        );
                      },
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Gas readings section
                    Text(
                      'Detected Substances',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    
                    const SizedBox(height: 8),
                    
                    // Gas readings list
                    Consumer<AirQualityProvider>(
                      builder: (context, provider, child) {
                        final data = provider.currentData;
                        
                        if (provider.isLoading) {
                          return const SizedBox(
                            height: 100,
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        
                        if (data == null || data.readings.isEmpty) {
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
                            child: const Text('No substances detected'),
                          );
                        }
                        
                        return GasReadingsList(readings: data.readings);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  String _getStatusMessage(String status) {
    switch (status.toLowerCase()) {
      case 'danger':
        return 'Dangerous Air Quality!';
      case 'warning':
        return 'Poor Air Quality';
      case 'safe':
        return 'Air Quality is Good';
      default:
        return 'Air Quality Status Unknown';
    }
  }
}