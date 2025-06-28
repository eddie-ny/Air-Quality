import 'dart:async'; // For StreamSubscription and Timer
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

  // Characteristic UUIDs for Provisioning (Flutter WRITES to these)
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
        timeout: const Duration(seconds: 5),
        withServices: [Guid(serviceUUID)],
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

      await FlutterBluePlus.stopScan();
      debugPrint("ESP32Service: Scan complete. Found ${devices.length} devices.");
      return devices;
    } catch (e) {
      debugPrint('ESP32Service: Error scanning for devices: $e');
      return [];
    }
  }

  // Finds a BluetoothDevice object by its remote ID (MAC address)
  Future<BluetoothDevice?> findDeviceByRemoteId(String remoteId) async {
    final connected = await FlutterBluePlus.connectedDevices;
    for (var d in connected) {
      if (d.remoteId.str == remoteId) {
        _connectedDevice = d;
        debugPrint("ESP32Service: Found device by remoteId in connected list: $remoteId");
        return d;
      }
    }
    final devices = await scanForDevices();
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
    if (_connectedDevice?.remoteId == device.remoteId && _connectedDevice?.isConnected == true) {
      debugPrint("ESP32Service: Already connected to device: ${device.platformName}");
      return true;
    }

    try {
      debugPrint("ESP32Service: Attempting to connect to device: ${device.platformName}");
      await device.connect(
        timeout: const Duration(seconds: 10),
        autoConnect: false,
      );
      _connectedDevice = device;
      debugPrint("ESP32Service: Successfully connected to device: ${device.platformName}");
      return true;
    } catch (e) {
      debugPrint('ESP32Service: Error connecting to device: $e');
      _connectedDevice = null;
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
        _connectedDevice = null;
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
        if (service.uuid.toString() == serviceUUID) {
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

  // NEW: Writes Firebase Host and API Key to the ESP32 via BLE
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
        debugPrint("ESP32Service: Firebase provisioning characteristics (Host or API Key) not found.");
        return false;
      }
    } catch (e) {
      debugPrint('ESP32Service: Error writing Firebase credentials: $e');
      return false;
    }
  }

  // --- Data Transmission Methods (Read/Notify from ESP32 via BLE) ---

  // Fetches a single data reading (useful for initial checks or specific requests)
  Future<AirQualityData?> readAirQualityDataOnce() async {
    if (!isConnected() || _connectedDevice == null) {
      debugPrint("ESP32Service: Not connected for single data read.");
      return null;
    }
    try {
      List<BluetoothService> services = await _connectedDevice!.discoverServices();
      BluetoothCharacteristic? characteristic;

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
        await characteristic.setNotifyValue(false);
        List<int> value = await characteristic.read();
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
  Stream<AirQualityData?> get onDataReceived async* {
    if (!isConnected() || _connectedDevice == null) {
      debugPrint("ESP32Service: Not connected for data stream. Yielding null and completing.");
      yield null;
      return;
    }

    try {
      List<BluetoothService> services = await _connectedDevice!.discoverServices();
      BluetoothCharacteristic? characteristic;

      for (BluetoothService service in services) {
        if (service.uuid.toString() == serviceUUID) {
          for (BluetoothCharacteristic char in service.characteristics) {
            if (char.uuid.toString() == dataCharacteristicUUID) {
              characteristic = char;
              break;
            }
          }
        }
        if (characteristic != null) {
          break;
        }
      }

      if (characteristic != null) {
        debugPrint("ESP32Service: Subscribing to data characteristic notifications.");
        await characteristic!.setNotifyValue(true);

        await for (final value in characteristic!.lastValueStream) {
          if (value.isEmpty) {
            debugPrint("ESP32Service: Received empty BLE data packet from stream.");
            yield null;
            continue;
          }
          try {
            String dataString = utf8.decode(value);
            Map<String, dynamic> jsonData = jsonDecode(dataString);
            yield AirQualityData.fromJson(jsonData);
          } catch (e) {
            debugPrint('ESP32Service: Error decoding BLE stream data: $e');
            yield null;
          }
        }
      } else {
        debugPrint("ESP32Service: Data characteristic not found for stream. Yielding null and completing.");
        yield null;
      }
    } catch (e) {
      debugPrint('ESP32Service: Error during service discovery or stream setup: $e');
      yield null;
    }
  }
}