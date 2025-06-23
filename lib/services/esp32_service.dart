import 'dart:async';
import 'dart:convert'; // For utf8.encode and jsonDecode
import 'package:flutter_blue_plus/flutter_blue_plus.dart'; // BLE library
import '../models/air_quality_data.dart'; // Your AirQualityData model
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
  // Main Service UUID advertised by the ESP32
  final String serviceUUID = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
  // Characteristic for sensor data (ESP32 NOTIFIES, Flutter READS/SUBSCRIBES)
  final String dataCharacteristicUUID = "beb5483e-36e1-4688-b7f5-ea07361b26a8";

  // NEW Characteristic UUIDs for Provisioning (Flutter WRITES to these)
  final String wifiSsidCharUUID = "9b4e0001-c88c-4a3e-a1f9-000000000000";
  final String wifiPassCharUUID = "9b4e0002-c88c-4a3e-a1f9-000000000000";
  final String deviceIdCharUUID = "9b4e0003-c88c-4a3e-a1f9-000000000000";

  // --- BLE Scanning ---
  // Scans for Bluetooth devices advertising your specific service UUID
  Future<List<BluetoothDevice>> scanForDevices() async {
    List<BluetoothDevice> devices = [];
    debugPrint("ESP32Service: Starting BLE scan...");
    try {
      // Start scan with a timeout and filter by your service UUID for efficiency
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 5), // Scan duration
        withServices: [Guid(serviceUUID)], // Only find devices advertising this service
      );

      // Collect scan results until scan stops or timeout
      await for (final scanResult in FlutterBluePlus.scanResults) {
        for (ScanResult r in scanResult) {
          // Add device if it advertises the service and is not already in the list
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

  // --- Connect to Device (main connection method) ---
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

  // Helper method to connect by ID - this is the one causing "not found" error for user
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
      // Discover services and characteristics on the connected device
      List<BluetoothService> services = await _connectedDevice!.discoverServices();
      BluetoothCharacteristic? ssidChar;
      BluetoothCharacteristic? passChar;

      // Find the specific characteristics for Wi-Fi SSID and Password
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
        // Write the SSID bytes to the characteristic. Use withoutResponse: true for speed.
        await ssidChar.write(utf8.encode(ssid), withoutResponse: true);
        debugPrint("ESP32Service: Writing Password (hidden)");
        // Write the Password bytes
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

      // Find the specific characteristic for Device ID
      for (BluetoothService service in services) {
        if (service.uuid.toString() == serviceUUID) {
          for (BluetoothCharacteristic char in service.characteristics) {
            if (char.uuid.toString() == deviceIdCharUUID) {
              deviceIdChar = char;
              break; // Found it, no need to check other characteristics
            }
          }
        }
      }

      if (deviceIdChar != null) {
        debugPrint("ESP32Service: Writing Device ID: $deviceId");
        // Write the Device ID bytes to the characteristic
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

  // --- Data Transmission Methods (Read/Notify from ESP32 via BLE) ---

  // Fetches a single data reading (useful for initial checks or specific requests)
  // Renamed from original 'fetchAirQualityData' to avoid confusion and match 'readOnce' semantic.
  Future<AirQualityData?> readAirQualityDataOnce() async {
    if (!isConnected() || _connectedDevice == null) {
      debugPrint("ESP32Service: Not connected for single data read.");
      return null;
    }
    try {
      List<BluetoothService> services = await _connectedDevice!.discoverServices();
      BluetoothCharacteristic? characteristic;

      // Find the data characteristic
      for (BluetoothService service in services) {
        if (service.uuid.toString() == serviceUUID) {
          for (BluetoothCharacteristic char in service.characteristics) {
            if (char.uuid.toString() == dataCharacteristicUUID) {
              characteristic = char;
              break;
            }
          }
        }
      }

      if (characteristic != null) {
        // Ensure notifications are off if just performing a single read
        await characteristic.setNotifyValue(false);
        List<int> value = await characteristic.read(); // Read the current value
        String dataString = utf8.decode(value);
        Map<String, dynamic> jsonData = jsonDecode(dataString);
        debugPrint("ESP32Service: Read data once: $dataString");
        return AirQualityData.fromJson(jsonData);
      } else {
        debugPrint("ESP32Service: Data characteristic not found for single read.");
        return null;
      }
    } catch (e) {
      debugPrint('ESP32Service: Error reading air quality data once: $e');
      return null;
    }
  }

  // Provides a stream for continuous data updates via BLE notifications
  // FIX: Converted to async* generator for correct Stream implementation
  Stream<AirQualityData?> get onDataReceived async* {
    if (!isConnected() || _connectedDevice == null) {
      debugPrint("ESP32Service: Not connected for data stream. Yielding null and completing.");
      yield null; // Emit a single null value and then close the stream
      return; // End the async* function
    }

    try {
      // Discover services first
      List<BluetoothService> services = await _connectedDevice!.discoverServices();
      BluetoothCharacteristic? characteristic;

      // Find the data characteristic within discovered services
      for (BluetoothService service in services) {
        if (service.uuid.toString() == serviceUUID) {
          for (BluetoothCharacteristic char in service.characteristics) {
            if (char.uuid.toString() == dataCharacteristicUUID) {
              characteristic = char;
              break; // Found it, exit inner loop
            }
          }
        }
        if (characteristic != null) {
          break; // Found it, exit outer loop
        }
      }

      if (characteristic != null) {
        debugPrint("ESP32Service: Subscribing to data characteristic notifications.");
        // Enable notifications for this characteristic. Await ensures command is sent.
        await characteristic!.setNotifyValue(true);

        // Yield values from the characteristic's lastValueStream as they arrive
        await for (final value in characteristic!.lastValueStream) {
          if (value.isEmpty) {
            debugPrint("ESP32Service: Received empty BLE data packet from stream.");
            yield null; // Emit null for empty packets
            continue; // Continue listening for next packet
          }
          try {
            String dataString = utf8.decode(value);
            Map<String, dynamic> jsonData = jsonDecode(dataString);
            // debugPrint("ESP32Service: Decoded BLE stream data: $dataString"); // Uncomment for verbose logging
            yield AirQualityData.fromJson(jsonData); // Emit the parsed data
          } catch (e) {
            debugPrint('ESP32Service: Error decoding BLE stream data: $e');
            yield null; // Emit null on decoding error
          }
        }
      } else {
        debugPrint("ESP32Service: Data characteristic not found for stream. Yielding null and completing.");
        yield null; // Emit null and then close the stream as characteristic not found
      }
    } catch (e) {
      debugPrint('ESP32Service: Error during service discovery or stream setup: $e');
      yield null; // Emit null on any setup error and then close the stream
    }
  }
}