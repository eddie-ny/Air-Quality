import 'dart:async';
import 'dart:convert'; // For utf8.encode and jsonDecode
import 'package:flutter_blue_plus/flutter_blue_plus.dart'; // BLE library
// Still imported for AirQualityData type references, but not for direct sensor data parsing
import 'package:flutter/foundation.dart'; // For debugPrint

class ESP32Service {
  // Singleton instance to ensure only one ESP32Service runs
  static final ESP32Service _instance = ESP32Service._internal();
  factory ESP32Service() {
    return _instance;
  }
  ESP32Service._internal();

  BluetoothDevice? _connectedDevice; // Stores the currently connected Bluetooth device

  // --- BLE Service & Characteristic UUIDs (MUST match MCU code EXACTLY) ---
  final String serviceUUID = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
  // Data Characteristic is still defined in MCU, but App will NOT read sensor data from it.
  // It's now used by MCU for simple status notifications or for service discovery.
  final String dataCharacteristicUUID = "beb5483e-36e1-4688-b7f5-ea07361b26a8"; 

  // Provisioning Characteristic UUIDs (Flutter WRITES to these)
  final String wifiSsidCharUUID = "9b4e0001-c88c-4a3e-a1f9-000000000000";
  final String wifiPassCharUUID = "9b4e0002-c88c-4a3e-a1f9-000000000000";
  final String deviceIdCharUUID = "9b4e0003-c88c-4a3e-a1f9-000000000000";
  final String firebaseHostCharUUID = "9b4e0004-c88c-4a3e-a1f9-000000000000";
  final String firebaseApiKeyCharUUID = "9b4e0005-c88c-4a3e-a1f9-000000000000";

  // --- BLE Scanning ---
  Future<List<BluetoothDevice>> scanForDevices() async {
    List<BluetoothDevice> devices = [];
    debugPrint("ESP32Service: Starting BLE scan...");
    try {
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 5), // Scan duration
        withServices: [Guid(serviceUUID)], // Only find devices advertising this service
      );

      await for (final scanResult in FlutterBluePlus.scanResults) {
        for (ScanResult r in scanResult) {
          if (r.advertisementData.serviceUuids.contains(serviceUUID) &&
              !devices.any((d) => d.remoteId == r.device.remoteId)) {
            debugPrint("ESP32Service: Found device: ${r.device.platformName} (${r.device.remoteId})");
            devices.add(r.device);
          }
        }
      }

      await FlutterBluePlus.stopScan(); // Stop the scan explicitly
      debugPrint("ESP32Service: Scan complete. Found ${devices.length} devices.");
      return devices;
    } catch (e) {
      debugPrint('ESP32Service: Error scanning for devices: $e');
      return [];
    }
  }

  // Finds a BluetoothDevice object by its remote ID (MAC address)
  Future<BluetoothDevice?> findDeviceByRemoteId(String remoteId) async {
    // 1. Check already connected devices first
    final connected = await FlutterBluePlus.connectedDevices;
    for (var d in connected) {
      if (d.remoteId.str == remoteId) {
        _connectedDevice = d; // Set as connected device if found
        debugPrint("ESP32Service: Found device by remoteId in connected list: $remoteId");
        return d;
      }
    }
    // 2. If not connected, scan for it
    final devices = await scanForDevices(); // Perform a new scan
    try {
      final device = devices.firstWhere((device) => device.remoteId.str == remoteId);
      debugPrint("ESP32Service: Found device by remoteId during scan: $remoteId");
      return device;
    } catch (_) {
      debugPrint("ESP32Service: Device not found by remoteId: $remoteId");
      return null;
    }
  }

  // --- Connect to Device ---
  Future<bool> connectToDevice(BluetoothDevice device) async {
    // Check if already connected to this specific device
    if (_connectedDevice?.remoteId == device.remoteId && _connectedDevice?.isConnected == true) {
      debugPrint("ESP32Service: Already connected to device: ${device.platformName}");
      return true;
    }

    try {
      debugPrint("ESP32Service: Attempting to connect to device: ${device.platformName}");
      await device.connect(
        timeout: const Duration(seconds: 10), // Connection timeout
        autoConnect: false, // Don't auto-reconnect in the background
      );
      _connectedDevice = device; // Set the connected device instance
      debugPrint("ESP32Service: Successfully connected to device: ${device.platformName}");
      return true;
    } catch (e) {
      debugPrint('ESP32Service: Error connecting to device: $e');
      _connectedDevice = null; // Clear connected device on failure
      return false;
    }
  }

  // Helper method to connect by ID
  Future<bool> connectToDeviceById(String remoteId) async {
    final btDevice = await findDeviceByRemoteId(remoteId);
    if (btDevice == null) {
      debugPrint('ESP32Service: Device not found by remote ID: $remoteId');
      return false;
    }
    return await connectToDevice(btDevice);
  }

  // --- Disconnect from Device ---
  Future<bool> disconnectFromDevice() async {
    try {
      if (_connectedDevice != null && _connectedDevice!.isConnected) {
        debugPrint("ESP32Service: Disconnecting from device: ${_connectedDevice!.platformName}");
        await _connectedDevice!.disconnect();
        _connectedDevice = null; // Clear connected device
        debugPrint("ESP32Service: Disconnected successfully.");
      } else {
        debugPrint("ESP32Service: No device currently connected to disconnect from.");
      }
      return true;
    } catch (e) {
      debugPrint('ESP32Service: Error disconnecting from device: $e');
      return false;
    }
  }

  // --- Getters for Connection Status ---
  bool isConnected() {
    return _connectedDevice?.isConnected == true;
  }

  BluetoothDevice? getConnectedDevice() {
    return _connectedDevice;
  }

  // --- Provisioning Methods (Write to ESP32 via BLE) ---

  // Writes Wi-Fi SSID and Password to the ESP32
  Future<bool> writeWifiCredentials({
    required String ssid,
    required String password,
  }) async {
    if (!isConnected() || _connectedDevice == null) {
      debugPrint("ESP32Service: Not connected to ESP32. Cannot provision WiFi.");
      return false;
    }

    try {
      List<BluetoothService> services = await _connectedDevice!.discoverServices();
      BluetoothCharacteristic? ssidChar;
      BluetoothCharacteristic? passChar;

      for (BluetoothService service in services) {
        if (service.uuid.toString() == serviceUUID) { // Find your custom service
          for (BluetoothCharacteristic char in service.characteristics) {
            if (char.uuid.toString() == wifiSsidCharUUID) {
              ssidChar = char;
            } else if (char.uuid.toString() == wifiPassCharUUID) {
              passChar = char;
            }
          }
        }
      }

      if (ssidChar != null && passChar != null) {
        debugPrint("ESP32Service: Writing SSID: $ssid");
        await ssidChar.write(utf8.encode(ssid), withoutResponse: true);
        debugPrint("ESP32Service: Writing Password (hidden)");
        await passChar.write(utf8.encode(password), withoutResponse: true);
        return true;
      } else {
        debugPrint("ESP32Service: Provisioning characteristics (SSID or Password) not found.");
        return false;
      }
    } catch (e) {
      debugPrint('ESP32Service: Error writing WiFi credentials: $e');
      return false;
    }
  }

  // Writes the unique Device ID to the ESP32
  Future<bool> writeDeviceId(String deviceId) async {
    if (!isConnected() || _connectedDevice == null) {
      debugPrint("ESP32Service: Not connected to ESP32. Cannot write Device ID.");
      return false;
    }

    try {
      List<BluetoothService> services = await _connectedDevice!.discoverServices();
      BluetoothCharacteristic? deviceIdChar;

      for (BluetoothService service in services) {
        if (service.uuid.toString() == serviceUUID) {
          for (BluetoothCharacteristic char in service.characteristics) {
            if (char.uuid.toString() == deviceIdCharUUID) {
              deviceIdChar = char;
              break;
            }
          }
        }
      }

      if (deviceIdChar != null) {
        debugPrint("ESP32Service: Writing Device ID: $deviceId");
        await deviceIdChar.write(utf8.encode(deviceId), withoutResponse: true);
        return true;
      } else {
        debugPrint("ESP32Service: Device ID characteristic not found.");
        return false;
      }
    } catch (e) {
      debugPrint('ESP32Service: Error writing Device ID: $e');
      return false;
    }
  }

  // Writes Firebase Host and API Key to the ESP32 via BLE
  Future<bool> writeFirebaseCredentials({
    required String firebaseHost,
    required String firebaseApiKey,
  }) async {
    if (!isConnected() || _connectedDevice == null) {
      debugPrint("ESP32Service: Not connected to ESP32. Cannot provision Firebase credentials.");
      return false;
    }

    try {
      List<BluetoothService> services = await _connectedDevice!.discoverServices();
      BluetoothCharacteristic? hostChar;
      BluetoothCharacteristic? apiKeyChar;

      for (BluetoothService service in services) {
        if (service.uuid.toString() == serviceUUID) {
          for (BluetoothCharacteristic char in service.characteristics) {
            if (char.uuid.toString() == firebaseHostCharUUID) {
              hostChar = char;
            } else if (char.uuid.toString() == firebaseApiKeyCharUUID) {
              apiKeyChar = char;
            }
          }
        }
      }

      if (hostChar != null && apiKeyChar != null) {
        debugPrint("ESP32Service: Writing Firebase Host: $firebaseHost");
        await hostChar.write(utf8.encode(firebaseHost), withoutResponse: true);
        debugPrint("ESP32Service: Writing Firebase API Key (hidden)");
        await apiKeyChar.write(utf8.encode(firebaseApiKey), withoutResponse: true);
        return true;
      } else {
        debugPrint("ESP32Service: Firebase provisioning characteristics not found.");
        return false;
      }
    } catch (e) {
      debugPrint('ESP32Service: Error writing Firebase credentials: $e');
      return false;
    }
  }

  // --- Removed all sensor data transmission methods (readAirQualityDataOnce, onDataReceived) ---
  // BLE is NOW ONLY for provisioning. Data comes from Firebase RTDB (raw).
}