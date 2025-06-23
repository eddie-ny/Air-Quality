import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/device_provider.dart';
import '../components/device_card.dart'; // Make sure DeviceCard is compatible with the Device model
import '../models/device.dart'; // Import your Device model
import 'package:flutter_blue_plus/flutter_blue_plus.dart'; // Needed for BluetoothDevice in Provisioning

class DeviceScreen extends StatefulWidget {
  const DeviceScreen({Key? key}) : super(key: key);

  @override
  State<DeviceScreen> createState() => _DeviceScreenState();
}

class _DeviceScreenState extends State<DeviceScreen> {
  @override
  void initState() {
    super.initState();
    // Start scanning for devices when the screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DeviceProvider>(context, listen: false).scanForDevices();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Device Management'),
      ),
      body: Consumer<DeviceProvider>(
        builder: (context, provider, child) {
          if (provider.isScanning) { // Access getter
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
          
          return CustomScrollView(
            slivers: [
              // --- Section: Currently Connected BLE Device ---
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Currently Connected BLE Device', // Clarify BLE connection
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      if (provider.connectedDevice != null) // Access getter
                        DeviceCard(
                          device: provider.connectedDevice!, // Access getter
                          isConnected: true, // This is the currently connected BLE device
                          isSelectedActive: provider.selectedActiveDeviceId == provider.connectedDevice!.id,
                          onConnect: (_) { /* Already connected */ },
                          onDisconnect: (dev) async {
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
                                  Icons.bluetooth_disabled, // Icon for no BLE connection
                                  size: 48,
                                  color: Colors.grey,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No BLE device connected',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'This shows the current active BLE connection to a sensor.',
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

              // --- Section: My Linked Devices (from Firebase) ---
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
                            'My Linked Devices', // Devices associated with user in Firebase
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          ElevatedButton.icon( // Button to add new device
                            onPressed: () {
                              // Navigate to the ProvisionDeviceScreen
                              Navigator.of(context).pushNamed('/provision-device');
                            },
                            icon: const Icon(Icons.add),
                            label: const Text('Add New'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              foregroundColor: Theme.of(context).colorScheme.onPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (provider.userDevices.isEmpty)
                        Card(
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.devices,
                                  size: 48,
                                  color: Colors.grey,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No devices linked to your account',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Add a new device using the button above to start monitoring air quality.',
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...provider.userDevices.values.map((linkedDevice) {
                          // Display each linked device. Allow selection to make it active.
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: DeviceCard(
                              device: linkedDevice, // Linked device from Firebase
                              // Check if this linked device is the one currently selected for data monitoring
                              isSelectedActive: provider.selectedActiveDeviceId == linkedDevice.id,
                              // Check if this linked device's MAC address matches the currently BLE connected device
                              isConnected: provider.connectedDevice?.macAddress == linkedDevice.macAddress,
                              onConnect: (dev) {
                                // Set this device as the active one for data display
                                provider.setSelectedActiveDevice(dev.id);
                                // You might also attempt a direct BLE connection for live data here
                                // (Note: connectToDevice also sets _connectedDevice internal to ESP32Service)
                                provider.connectToDevice(dev);
                              },
                              onDisconnect: (dev) async {
                                // If disconnecting active device, might clear selected active
                                if (provider.connectedDevice?.id == dev.id) {
                                  await provider.disconnectFromDevice();
                                }
                                // No "disconnect" from userDevices list directly, as it's a linked device.
                                // If you want to unlink, you'd add a "remove device" option.
                              },
                              // showProvisionButton is false for linked devices, as they are already provisioned.
                              showProvisionButton: false,
                            ),
                          );
                        }).toList(),
                    ],
                  ),
                ),
              ),
              
              // --- Section: Available BLE Devices (for Provisioning/Direct Connect) ---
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
                            'Available BLE Devices (for New Setup)', // Clarify purpose
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          TextButton.icon(
                            onPressed: () => provider.scanForDevices(),
                            icon: const Icon(Icons.refresh),
                            label: Text(provider.isScanning ? 'Scanning...' : 'Scan'), // Access getter
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              
              // Available BLE devices list
              if (provider.availableDevices.isEmpty) // Access getter
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Center(
                      child: Text('No new BLE devices found. Tap Scan to search or proceed to "Add New Device".'),
                    ),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final btDevice = provider.availableDevices[index]; // Access getter
                      // Check if this BLE device is already in the user's linked devices
                      final isLinked = provider.userDevices.values.any((d) => d.macAddress == btDevice.remoteId.str);
                      
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 4.0,
                        ),
                        child: DeviceCard(
                          // Create a temporary Device model from BluetoothDevice for DeviceCard display
                          device: Device( 
                            id: btDevice.remoteId.str, // BLE MAC address as ID
                            name: btDevice.platformName.isNotEmpty ? btDevice.platformName : 'Unknown BLE Device',
                            macAddress: btDevice.remoteId.str,
                            type: DeviceType.esp32, // Assuming scanned are ESP32
                            connectionStatus: ConnectionStatus.disconnected, // Scan result is disconnected
                          ),
                          // Highlight if this BLE device is currently connected
                          isConnected: provider.connectedDevice?.macAddress == btDevice.remoteId.str, // Access getter
                          // This is a BLE device found by scan. It's either already linked or needs provisioning.
                          isSelectedActive: isLinked && provider.selectedActiveDeviceId == btDevice.remoteId.str,
                          onConnect: (dev) {
                            if (isLinked) {
                              // If already linked, just set as active (and try BLE connect for live data)
                              provider.setSelectedActiveDevice(dev.id);
                              provider.connectToDevice(dev);
                            } else {
                              // Not linked, navigate to provisioning screen with the BluetoothDevice object
                              Navigator.of(context).pushNamed('/provision-device', arguments: btDevice);
                            }
                          },
                          onDisconnect: (dev) async {
                            // If this scanned device is the currently connected BLE device, disconnect it
                            if (provider.connectedDevice?.id == dev.id) { // Access getter
                              await provider.disconnectFromDevice();
                            }
                          },
                          // Show Provision button only if not linked
                          showProvisionButton: !isLinked,
                          onProvision: () {
                            Navigator.of(context).pushNamed('/provision-device', arguments: btDevice);
                          },
                        ),
                      );
                    },
                    childCount: provider.availableDevices.length, // Access getter
                  ),
                ),
              
              // Error message if any
              if (provider.error.isNotEmpty) // Access getter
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
                              provider.error, // Access getter
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          context.read<DeviceProvider>().scanForDevices();
        },
        icon: const Icon(Icons.search),
        label: const Text('Scan for Devices'),
      ),
    );
  }
}