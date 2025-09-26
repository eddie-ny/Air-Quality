// lib/screens/provision_device_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import '../providers/device_provider.dart';

class ProvisionDeviceScreen extends StatefulWidget {
  final BluetoothDevice? device;

  const ProvisionDeviceScreen({Key? key, this.device}) : super(key: key);

  @override
  State<ProvisionDeviceScreen> createState() => _ProvisionDeviceScreenState();
}

class _ProvisionDeviceScreenState extends State<ProvisionDeviceScreen> {
  final TextEditingController _wifiSsidController = TextEditingController();
  final TextEditingController _wifiPassController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  BluetoothDevice? _selectedDevice;

  @override
  void initState() {
    super.initState();
    _selectedDevice = widget.device;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _requestPermissions();
    });
  }

  @override
  void dispose() {
    _wifiSsidController.dispose();
    _wifiPassController.dispose();
    super.dispose();
  }

  Future<bool> _requestPermissions() async {
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
      Permission.locationWhenInUse,
      Permission.location,
    ].request();

    final allGranted = statuses.values.every((status) => status.isGranted);
    if (!allGranted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bluetooth and location permissions are required to connect to the ESP32.',
          ),
        ),
      );
    }
    return allGranted;
  }

  void _scanAndSelectDevice() async {
    if (!await _requestPermissions()) return;

    final provider = Provider.of<DeviceProvider>(context, listen: false);
    await provider.scanForDevices();

    final devices = provider.availableDevices;
    final connected = provider.getConnectedDevice(); // <-- must return BluetoothDevice?

    if (devices.isEmpty && connected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'No BLE devices found. Ensure your ESP32 is powered on and advertising.'),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (connected != null)
                ListTile(
                  leading: const Icon(Icons.bluetooth_connected),
                  title: Text(
                    connected.platformName.isNotEmpty
                        ? connected.platformName
                        : 'Connected Device',
                  ),
                  subtitle: Text(connected.remoteId.str),
                  onTap: () {
                    setState(() => _selectedDevice = connected);
                    Navigator.pop(ctx);
                  },
                ),
              if (connected != null) const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  itemCount: devices.length,
                  itemBuilder: (ctx, i) {
                    final dev = devices[i]; // wrap Device → BluetoothDevice
                    return ListTile(
                      leading: const Icon(Icons.bluetooth),
                      title: Text(
                        dev.platformName.isNotEmpty
                            ? dev.platformName
                            : 'Unknown Device',
                      ),
                      subtitle: Text(dev.remoteId.str),
                      onTap: () {
                        setState(() => _selectedDevice = dev);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _provisionDevice() async {
    if (!_formKey.currentState!.validate()) return;

    if (!await _requestPermissions()) return;

    final provider = Provider.of<DeviceProvider>(context, listen: false);
    final device = provider.getConnectedDevice() ?? _selectedDevice;

    if (device == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please connect/select a BLE device.')),
      );
      return;
    }

    final success = await provider.provisionNewDevice(
      device,
      _wifiSsidController.text,
      _wifiPassController.text,
      "",
      "",
      context: context,
    );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Device provisioned successfully!')),
      );
      Navigator.of(context).pop();
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Provisioning failed: ${provider.error}')),
      );
    }
  }

  void _sendSsid() async {
    if (_wifiSsidController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter Wi-Fi SSID first.')),
      );
      return;
    }

    if (!await _requestPermissions()) return;

    final provider = Provider.of<DeviceProvider>(context, listen: false);
    final device = provider.getConnectedDevice() ?? _selectedDevice;

    if (device == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please connect/select a BLE device.')),
      );
      return;
    }

    final success = await provider.sendSsidToDevice(
      device,
      _wifiSsidController.text,
      context: context,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(success
            ? 'SSID sent successfully!'
            : 'Failed to send SSID: ${provider.error}'),
      ),
    );
  }

  void _sendPassword() async {
    if (_wifiPassController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter Wi-Fi password first.')),
      );
      return;
    }

    if (!await _requestPermissions()) return;

    final provider = Provider.of<DeviceProvider>(context, listen: false);
    final device = provider.getConnectedDevice() ?? _selectedDevice;

    if (device == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please connect/select a BLE device.')),
      );
      return;
    }

    final success = await provider.sendPasswordToDevice(
      device,
      _wifiPassController.text,
      context: context,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(success
            ? 'Password sent successfully!'
            : 'Failed to send password: ${provider.error}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Provision New Device')),
      body: Consumer<DeviceProvider>(
        builder: (context, provider, child) {
          if (provider.isProvisioning) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(provider.provisioningStatus),
                  if (provider.error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Error: ${provider.error}',
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                ],
              ),
            );
          }

          final connected = provider.getConnectedDevice();

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    title: const Text('Selected BLE Device'),
                    subtitle: Text(
                      connected != null
                          ? (connected.platformName.isNotEmpty
                              ? connected.platformName
                              : 'Connected Device')
                          : (_selectedDevice?.platformName.isNotEmpty == true
                              ? _selectedDevice!.platformName
                              : 'No device selected (Tap to scan)'),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _scanAndSelectDevice,
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _wifiSsidController,
                    decoration: const InputDecoration(
                      labelText: 'Wi-Fi SSID',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Enter Wi-Fi SSID' : null,
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _sendSsid,
                    child: const Text('Send SSID'),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _wifiPassController,
                    decoration: const InputDecoration(
                      labelText: 'Wi-Fi Password',
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true,
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _sendPassword,
                    child: const Text('Send Password'),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _provisionDevice,
                    icon: const Icon(Icons.check),
                    label: const Text('Provision Device'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
