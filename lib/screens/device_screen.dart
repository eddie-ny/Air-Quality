// lib/screens/device_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/device_provider.dart';
import '../components/device_card.dart'; // Assuming this exists and works with your Device model
import '../models/device.dart'; // Your Device model (with ConnectionStatus)
import '../screens/provision_device_screen.dart'; // NEW: Import ProvisionDeviceScreen


class DeviceScreen extends StatefulWidget {
  const DeviceScreen({Key? key}) : super(key: key);

  @override
  State<DeviceScreen> createState() => _DeviceScreenState();
}

class _DeviceScreenState extends State<DeviceScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Device Management'),
      ),
      body: Consumer<DeviceProvider>(
        builder: (context, provider, child) {
          // --- Show scanning loader when _isScanning is true ---
          if (provider.isScanning) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Scanning for devices...'),
                ],
              ),
            );
          }

          // --- Show provisioning loader when _isProvisioning is true ---
          if (provider.isProvisioning) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(provider.provisioningStatus),
                ],
              ),
            );
          }
          
          // --- Main content (including error message as a sliver, when not scanning/provisioning) ---
          return CustomScrollView(
            slivers: [
              // Display error message as a sliver at the top
              if (provider.error.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Card(
                      color: Theme.of(context).colorScheme.error.withOpacity(0.1),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              provider.error,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => provider.scanForDevices(), // Retry scan for BLE devices
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry Scan'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // Connected device section
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Connected Device',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      // provider.connectedDevice will reflect if the current app is connected via BLE
                      if (provider.connectedDevice != null)
                        DeviceCard(
                          device: provider.connectedDevice!,
                          isConnected: true, // If provider.connectedDevice is not null, it IS connected
                          onConnect: (_) {},
                          onDisconnect: () async {
                            await provider.disconnectFromDevice();
                          },
                        )
                      else
                        Card(
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.devices_other,
                                  size: 48,
                                  color: Colors.grey,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No device connected',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Scan for available devices to connect',
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              
              // Available devices section (for discoverable BLE devices)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Available Devices', // Changed text for general list
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          TextButton.icon(
                            onPressed: () => provider.scanForDevices(), // Button to start BLE scan
                            icon: const Icon(Icons.refresh), // Refresh icon
                            label: const Text('Scan'), // Scan text
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              
              // List of scanned devices (from provider.availableDevices)
              if (provider.availableDevices.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Center(
                      child: Text('No scanned devices found. Tap Scan to search.'),
                    ),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final bleDevice = provider.availableDevices[index]; // This is a BluetoothDevice
                      final device = Device.fromBluetoothDevice(bleDevice, ConnectionStatus.disconnected); // Convert to Device model

                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 4.0,
                        ),
                        child: DeviceCard(
                          device: device,
                          isConnected: provider.connectedDevice?.id == device.id, // Check if this scanned device is the connected one
                          onConnect: (deviceToConnect) async {
                            // MODIFIED: Pass the context to connectToDevice so it can auto-set the active device
                            await provider.connectToDevice(deviceToConnect, context: context);
                          },
                          onDisconnect: () async {
                            await provider.disconnectFromDevice();
                          },
                        ),
                      );
                    },
                    childCount: provider.availableDevices.length,
                  ),
                ),
              
              // Bottom padding
              const SliverToBoxAdapter(
                child: SizedBox(height: 100),
              ),
            ],
          );
        },
      ),
      // Floating Action Button navigates to ProvisionDeviceScreen
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          // Navigate to the dedicated ProvisionDeviceScreen
          Navigator.of(context).push(
            MaterialPageRoute(builder: (context) => const ProvisionDeviceScreen()),
          );
        },
        icon: const Icon(Icons.add), // Add icon for new device
        label: const Text('Add New Device'), // Text for adding device via provisioning
      ),
    );
  }

  // The _buildErrorMessage helper method remains as is for the inline SliverToBoxAdapter.
  Widget _buildErrorMessage(BuildContext context, String message, VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bluetooth_disabled, size: 80, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 24),
            Text(
              'BLE Scan Issue!',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry Scan'),
            ),
          ],
        ),
      ),
    );
  }
}
