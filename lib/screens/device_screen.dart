// lib/screens/device_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../providers/device_provider.dart';
import '../components/device_card.dart';
import '../screens/provision_device_screen.dart';

class DeviceScreen extends StatefulWidget {
  const DeviceScreen({Key? key}) : super(key: key);

  @override
  State<DeviceScreen> createState() => _DeviceScreenState();
}

class _DeviceScreenState extends State<DeviceScreen> {
  bool _permissionsGranted = false;
  bool _scanTriggered = false;

  @override
  void initState() {
    super.initState();
    _requestPermissions();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Trigger a scan automatically if we have permissions
    final provider = Provider.of<DeviceProvider>(context, listen: false);
    if (_permissionsGranted && !_scanTriggered) {
      _scanTriggered = true;
      if (!provider.isScanning) {
        provider.scanForDevices();
      }
    }
  }

  Future<void> _requestPermissions() async {
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
      Permission.locationWhenInUse,
      Permission.location,
    ].request();

    if (!mounted) return;
    setState(() {
      _permissionsGranted = statuses.values.every((status) => status.isGranted);
    });

    if (_permissionsGranted) {
      // Trigger scan automatically after permissions granted
      final provider = Provider.of<DeviceProvider>(context, listen: false);
      if (!provider.isScanning) {
        provider.scanForDevices();
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bluetooth and location permissions are required to scan/connect devices.',
          ),
        ),
      );
    }
  }

  Future<void> _connectDevice(BluetoothDevice device) async {
    if (!_permissionsGranted) {
      await _requestPermissions();
      if (!_permissionsGranted) return;
    }

    final provider = Provider.of<DeviceProvider>(context, listen: false);
    final success = await provider.connectToBluetoothDevice(
      device,
      context: context,
    );

    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Failed to connect. Make sure the device is powered on and in range.',
          ),
        ),
      );
    } else if (mounted) {
      setState(() {}); // Refresh UI on success
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Device Management')),
      body: Consumer<DeviceProvider>(
        builder: (context, provider, child) {
          if (!_permissionsGranted) {
            return const Center(
              child: Text('Permissions required to scan/connect BLE devices.'),
            );
          }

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

          final BluetoothDevice? connectedDevice = provider.getConnectedDevice();

          return CustomScrollView(
            slivers: [
              // Error message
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
                              onPressed: () => provider.scanForDevices(),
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
                      if (connectedDevice != null)
                        DeviceCard(
                          device: connectedDevice,
                          isConnected: true,
                          onConnect: (_) {},
                          onDisconnect: (_) async {
                            await provider.disconnectFromDevice();
                            if (mounted) setState(() {});
                          },
                        )
                      else
                        Card(
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: const [
                                Icon(
                                  Icons.devices_other,
                                  size: 48,
                                  color: Colors.grey,
                                ),
                                SizedBox(height: 16),
                                Text(
                                  'No device connected',
                                  textAlign: TextAlign.center,
                                ),
                                SizedBox(height: 8),
                                Text(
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

              // Available devices header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Available Devices',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      TextButton.icon(
                        onPressed: () => provider.scanForDevices(),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Scan'),
                      ),
                    ],
                  ),
                ),
              ),

              // Available devices list
              if (provider.availableDevices.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Center(
                      child: Text(
                        'No scanned devices found. Tap Scan to search.',
                      ),
                    ),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final BluetoothDevice device = provider.availableDevices[index];
                      final bool isConnected = connectedDevice != null &&
                          connectedDevice.remoteId == device.remoteId;

                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 4.0,
                        ),
                        child: DeviceCard(
                          device: device,
                          isConnected: isConnected,
                          onConnect: (dev) => _connectDevice(dev),
                          onDisconnect: (dev) async {
                            await provider.disconnectFromDevice();
                            if (mounted) setState(() {});
                          },
                        ),
                      );
                    },
                    childCount: provider.availableDevices.length,
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          );
        },
      ),
      floatingActionButton: Consumer<DeviceProvider>(
        builder: (context, provider, _) {
          final BluetoothDevice? selected = provider.getConnectedDevice();
          return FloatingActionButton.extended(
            onPressed: selected != null
                ? () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => ProvisionDeviceScreen(
                          device: selected,
                        ),
                      ),
                    );
                  }
                : null,
            icon: const Icon(Icons.add),
            label: const Text('Add New Device'),
          );
        },
      ),
    );
  }
}
