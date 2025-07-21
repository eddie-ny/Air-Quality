// lib/screens/provision_device_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart'; // Import BluetoothDevice type
import '../providers/device_provider.dart'; // Import your DeviceProvider

class ProvisionDeviceScreen extends StatefulWidget {
  // This constructor allows passing a pre-scanned BluetoothDevice
  // if the user initiated provisioning from the DeviceScreen.
  final BluetoothDevice? device; 

  const ProvisionDeviceScreen({Key? key, this.device}) : super(key: key);

  @override
  State<ProvisionDeviceScreen> createState() => _ProvisionDeviceScreenState();
}

class _ProvisionDeviceScreenState extends State<ProvisionDeviceScreen> {
  // --- Text controllers for user input ---
  final TextEditingController _wifiSsidController = TextEditingController();
  final TextEditingController _wifiPassController = TextEditingController();
  final TextEditingController _firebaseHostController = TextEditingController();
  final TextEditingController _firebaseApiKeyController = TextEditingController();

  // --- Form validation key ---
  final _formKey = GlobalKey<FormState>();

  // --- Currently selected BluetoothDevice for provisioning ---
  BluetoothDevice? _selectedDevice;

  @override
  void initState() {
    super.initState();
    // If a device was passed to the screen (e.g., from a scan result in DeviceScreen),
    // pre-select it.
    _selectedDevice = widget.device;

    // --- Optional: Pre-fill Firebase credentials for convenience ---
    // This assumes you know your project's Firebase RTDB URL and Web API Key.
    // Replace with your actual values if you want them to auto-fill.
    _firebaseHostController.text = "air-quality-60dbc.firebaseio.com"; // YOUR FIREBASE PROJECT ID
    _firebaseApiKeyController.text = "AIzaSyAarSBnNMC9IK9iazkRYr0PBLpb7OmvCf8"; // YOUR FIREBASE WEB API KEY
  }

  @override
  void dispose() {
    // --- Dispose controllers to prevent memory leaks ---
    _wifiSsidController.dispose();
    _wifiPassController.dispose();
    _firebaseHostController.dispose();
    _firebaseApiKeyController.dispose();
    super.dispose();
  }

  // --- Function to scan for BLE devices and allow selection ---
  void _scanAndSelectDevice() async {
    final provider = Provider.of<DeviceProvider>(context, listen: false);
    await provider.scanForDevices(); // Trigger BLE scan

    // --- Show a bottom sheet with scanned devices ---
    if (provider.availableDevices.isNotEmpty) {
      showModalBottomSheet(
        context: context,
        builder: (ctx) {
          return ListView.builder(
            itemCount: provider.availableDevices.length,
            itemBuilder: (ctx, index) {
              final device = provider.availableDevices[index];
              return ListTile(
                title: Text(device.platformName.isNotEmpty ? device.platformName : 'Unknown Device'),
                subtitle: Text(device.remoteId.str),
                onTap: () {
                  setState(() {
                    _selectedDevice = device; // Set the selected device
                  });
                  Navigator.pop(ctx); // Close the bottom sheet
                },
              );
            },
          );
        },
      );
    } else {
      // --- Feedback if no devices found ---
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No BLE devices found. Make sure your ESP32 is in provisioning mode (e.g., just powered on).')),
      );
    }
  }

  // --- Function to initiate the device provisioning process ---
  void _provisionDevice() async {
    // --- Validate form inputs ---
    if (!_formKey.currentState!.validate()) {
      return; // Form is not valid, show errors
    }
    // --- Ensure a device is selected ---
    if (_selectedDevice == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a device to provision.')),
      );
      return;
    }

    final provider = Provider.of<DeviceProvider>(context, listen: false);

    // --- Call the DeviceProvider's provisioning method ---
    // This method handles connecting to BLE, writing credentials, and saving to Firebase.
    final bool success = await provider.provisionNewDevice(
      _selectedDevice!, // The selected BluetoothDevice
      _wifiSsidController.text,
      _wifiPassController.text,
      _firebaseHostController.text,
      _firebaseApiKeyController.text,
    );

    // --- Provide feedback to the user ---
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Device provisioned successfully! The ESP32 should now connect to WiFi and Firebase.')),
      );
      // Navigate back to the DeviceScreen after successful provisioning
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to provision device: ${provider.error}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // --- Listen to DeviceProvider for provisioning status updates ---
    return Scaffold(
      appBar: AppBar(
        title: const Text('Provision New Device'),
      ),
      body: Consumer<DeviceProvider>(
        builder: (context, provider, child) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey, // Attach form key for validation
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- Device Selection Section ---
                  ListTile(
                    title: const Text('Selected BLE Device'),
                    subtitle: Text(_selectedDevice?.platformName.isNotEmpty == true 
                                   ? _selectedDevice!.platformName 
                                   : 'No device selected (Tap to scan)'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _scanAndSelectDevice, // Trigger scan and selection
                  ),
                  const SizedBox(height: 24),

                  // --- Wi-Fi Credentials Input ---
                  TextFormField(
                    controller: _wifiSsidController,
                    decoration: const InputDecoration(
                      labelText: 'Wi-Fi Network Name (SSID)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value!.isEmpty ? 'Please enter Wi-Fi SSID' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _wifiPassController,
                    decoration: const InputDecoration(
                      labelText: 'Wi-Fi Password (Optional for open networks)',
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true, // Hide password input
                  ),
                  const SizedBox(height: 24),

                  // --- Firebase Credentials Input ---
                  TextFormField(
                    controller: _firebaseHostController,
                    decoration: const InputDecoration(
                      labelText: 'Firebase Realtime Database Host URL',
                      hintText: 'e.g., your-project-id.firebaseio.com',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value!.isEmpty ? 'Please enter Firebase Host URL' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _firebaseApiKeyController,
                    decoration: const InputDecoration(
                      labelText: 'Firebase Web API Key',
                      hintText: 'e.g., AIzaSy...',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value!.isEmpty ? 'Please enter Firebase API Key' : null,
                    obscureText: true, // Treat API key as sensitive
                  ),
                  const SizedBox(height: 24),

                  // --- Provisioning Status Display ---
                  if (provider.isProvisioning) ...[
                    const LinearProgressIndicator(), // Show progress bar
                    const SizedBox(height: 8),
                    Text(provider.provisioningStatus, textAlign: TextAlign.center), // Display status message
                    const SizedBox(height: 16),
                  ],

                  // --- Provision Button ---
                  ElevatedButton(
                    onPressed: provider.isProvisioning ? null : _provisionDevice, // Disable during provisioning
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      textStyle: const TextStyle(fontSize: 18),
                    ),
                    child: const Text('Start Provisioning'),
                  ),
                  const SizedBox(height: 16),

                  // --- Error Display ---
                  if (provider.error.isNotEmpty)
                    Text(
                      'Error: ${provider.error}',
                      style: const TextStyle(color: Colors.red),
                      textAlign: TextAlign.center,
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