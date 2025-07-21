import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/device_provider.dart';
import '../components/device_card.dart'; // Make sure DeviceCard is compatible with the Device model
import '../models/device.dart'; // Import your Device model
// Needed for BluetoothDevice in Provisioning (arguments)

class DeviceScreen extends StatefulWidget {
  const DeviceScreen({Key? key}) : super(key: key);

  @override
  State<DeviceScreen> createState() => _DeviceScreenState();
}

class _DeviceScreenState extends State<DeviceScreen> {
  @override
  void initState() {
    super.initState();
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
                      if (provider.connectedDevice != null)
                        DeviceCard(
                          device: provider.connectedDevice!, // This is already a Device model from getter
                          isConnected: true, // This is the currently connected BLE device
                          isSelectedActive: provider.selectedActiveDeviceId == provider.connectedDevice!.id,
                          onConnect: (dev) { /* Already connected BLE here, this acts as 'set active' if re-tapped */ 
                             provider.setSelectedActiveDevice(dev.id); // Set active if tapped
                          },
                          onDisconnect: (dev) async {
                            await provider.disconnectFromDevice();
                          },
                          showProvisionButton: false, // Already provisioned and connected
                        )
                      else
                        Card(
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.bluetooth_disabled,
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
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: DeviceCard(
                              device: linkedDevice, // Linked device is already a Device model
                              isConnected: provider.connectedDevice?.macAddress == linkedDevice.macAddress,
                              isSelectedActive: provider.selectedActiveDeviceId == linkedDevice.id,
                              onConnect: (dev) {
                                provider.setSelectedActiveDevice(dev.id);
                                provider.connectToDevice(dev); // Attempt BLE connection for live status
                              },
                              onDisconnect: (dev) async {
                                if (provider.connectedDevice?.id == dev.id) {
                                  await provider.disconnectFromDevice();
                                }
                              },
                              showProvisionButton: false,
                            ),
                          );
                        }).toList(),
                    ],
                  ),
                ),
              ),
              
              // --- Section: Available BLE Devices (for New Setup - Provisioning) ---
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
                            'Available BLE Devices',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          TextButton.icon(
                            onPressed: () => provider.scanForDevices(),
                            icon: const Icon(Icons.refresh),
                            label: Text(provider.isScanning ? 'Scanning...' : 'Scan'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              
              // Available BLE devices list
              if (provider.availableDevices.isEmpty)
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
                      final btDevice = provider.availableDevices[index];
                      final isLinked = provider.userDevices.values.any((d) => d.macAddress == btDevice.remoteId.str);
                      
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 4.0,
                        ),
                        child: DeviceCard(
                          // FIX: Manually construct Device object from BluetoothDevice
                          device: Device( 
                            id: btDevice.remoteId.str,
                            name: btDevice.platformName.isNotEmpty ? btDevice.platformName : 'Unknown BLE Device',
                            macAddress: btDevice.remoteId.str,
                            type: DeviceType.esp32,
                            connectionStatus: ConnectionStatus.disconnected,
                          ),
                          isConnected: provider.connectedDevice?.macAddress == btDevice.remoteId.str,
                          isSelectedActive: isLinked && provider.selectedActiveDeviceId == btDevice.remoteId.str,
                          onConnect: (dev) {
                            if (isLinked) {
                              provider.setSelectedActiveDevice(dev.id);
                              provider.connectToDevice(dev);
                            } else {
                              Navigator.of(context).pushNamed('/provision-device', arguments: btDevice);
                            }
                          },
                          onDisconnect: (dev) async {
                            if (provider.connectedDevice?.id == dev.id) {
                              await provider.disconnectFromDevice();
                            }
                          },
                          showProvisionButton: !isLinked,
                          onProvision: () {
                            Navigator.of(context).pushNamed('/provision-device', arguments: btDevice);
                          },
                        ),
                      );
                    },
                    childCount: provider.availableDevices.length,
                  ),
                ),
              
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
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              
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