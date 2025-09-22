// lib/services/esp32_service.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:provider/provider.dart';
import '../providers/air_quality_provider.dart';

class ESP32Service {
  static final ESP32Service _instance = ESP32Service._internal();
  factory ESP32Service() => _instance;
  ESP32Service._internal();

  BluetoothDevice? _connectedDevice;

  final String serviceUUID = "19b10000-e8f2-537e-4f6c-d104768a1214";
  final String ssidCharacteristicUUID = "19b10001-e8f2-537e-4f6c-d104768a1214";
  final String passwordCharacteristicUUID = "19b10002-e8f2-537e-4f6c-d104768a1214";
  final String statusCharacteristicUUID = "19b10003-e8f2-537e-4f6c-d104768a1214";

  final StreamController<String> _statusStreamController =
      StreamController<String>.broadcast();
  Stream<String> get statusStream => _statusStreamController.stream;

  StreamSubscription<List<ScanResult>>? _scanResultsSubscription;
  StreamSubscription<List<int>>? _statusNotificationSubscription;

  Stream<BluetoothConnectionState>? get onConnectionStateStream =>
      _connectedDevice?.connectionState;

  /// Scan for ESP32 devices
  Future<List<BluetoothDevice>> scanForDevices() async {
    List<BluetoothDevice> devices = [];
    debugPrint("ESP32Service: scanForDevices START");
    try {
      BluetoothAdapterState adapterState =
          await FlutterBluePlus.adapterState.first;
      if (adapterState != BluetoothAdapterState.on) return [];

      bool isScanning = await FlutterBluePlus.isScanning.first;
      if (isScanning) await FlutterBluePlus.stopScan();

      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 15),
        withServices: [Guid(serviceUUID)],
        withNames: ["WiFi Configurator"],
      );

      _scanResultsSubscription =
          FlutterBluePlus.scanResults.listen((results) {
        for (ScanResult r in results) {
          bool matchesName = r.device.platformName == "WiFi Configurator";
          bool advertisesService =
              r.advertisementData.serviceUuids.contains(Guid(serviceUUID));
          if ((matchesName || advertisesService) &&
              !devices.any((d) => d.remoteId == r.device.remoteId)) {
            devices.add(r.device);
          }
        }
      });

      await Future.delayed(const Duration(seconds: 15));
      await _scanResultsSubscription?.cancel();
      await FlutterBluePlus.stopScan();
      return devices;
    } catch (e) {
      debugPrint('ESP32Service: SCAN ERROR: $e');
      return [];
    } finally {
      debugPrint('ESP32Service: scanForDevices END');
    }
  }

  /// Connect to a BLE device - MODIFIED to automatically set active device
  Future<bool> connectToDevice(BluetoothDevice device, {BuildContext? context}) async {
    debugPrint('ESP32Service: connectToDevice START for ${device.platformName}');
    if (_connectedDevice?.remoteId == device.remoteId &&
        _connectedDevice?.isConnected == true) {
      return true;
    }

    try {
      await device.connect(timeout: const Duration(seconds: 10), autoConnect: false);

      // Request MTU 512 (actual negotiated value may be lower)
      try {
        await device.requestMtu(512);
        int mtu = await device.mtu.first;
        debugPrint("ESP32Service: Negotiated MTU = $mtu");
      } catch (e) {
        debugPrint("ESP32Service: Failed to request MTU: $e");
      }

      _connectedDevice = device;
      await _subscribeToStatusCharacteristic();

      // AUTOMATICALLY SET ACTIVE DEVICE IN AIR QUALITY PROVIDER
      if (context != null) {
        try {
          final airQualityProvider = Provider.of<AirQualityProvider>(context, listen: false);
          String deviceId = device.remoteId.str; // Use MAC address as device ID
          debugPrint("ESP32Service: Setting active device ID: $deviceId");
          airQualityProvider.setActiveDevice(deviceId);
        } catch (e) {
          debugPrint("ESP32Service: Failed to set active device in AirQualityProvider: $e");
        }
      }

      return true;
    } catch (e) {
      debugPrint("ESP32Service: connectToDevice ERROR: $e");
      _connectedDevice = null;
      return false;
    } finally {
      debugPrint('ESP32Service: connectToDevice END');
    }
  }

  Future<bool> connectToDeviceById(String remoteId) async {
    final btDevice = await findDeviceByRemoteId(remoteId);
    if (btDevice == null) return false;
    return await connectToDevice(btDevice);
  }

  Future<BluetoothDevice?> findDeviceByRemoteId(String remoteId) async {
    final connected = await FlutterBluePlus.connectedDevices;
    for (var d in connected) {
      if (d.remoteId.str == remoteId) {
        _connectedDevice = d;
        return d;
      }
    }
    final devices = await scanForDevices();
    try {
      return devices.firstWhere((d) => d.remoteId.str == remoteId);
    } catch (_) {
      return null;
    }
  }

  Future<bool> disconnectFromDevice() async {
    try {
      if (_connectedDevice != null && _connectedDevice!.isConnected) {
        await _statusNotificationSubscription?.cancel();
        await _connectedDevice!.disconnect();
        _connectedDevice = null;
      }
      return true;
    } catch (e) {
      debugPrint("ESP32Service: disconnect ERROR: $e");
      return false;
    } finally {
      debugPrint('ESP32Service: disconnectFromDevice END');
    }
  }

  bool isConnected() => _connectedDevice?.isConnected == true;
  BluetoothDevice? getConnectedDevice() => _connectedDevice;

  /// Subscribe to status characteristic notifications
  Future<void> _subscribeToStatusCharacteristic() async {
    if (_connectedDevice == null) return;
    await _statusNotificationSubscription?.cancel();

    try {
      List<BluetoothService> services =
          await _connectedDevice!.discoverServices();
      for (BluetoothService s in services) {
        if (s.uuid == Guid(serviceUUID)) {
          for (BluetoothCharacteristic char in s.characteristics) {
            if (char.uuid == Guid(statusCharacteristicUUID)) {
              await char.setNotifyValue(true);
              _statusNotificationSubscription = char.onValueReceived.listen((value) {
                try {
                  String statusString = utf8.decode(value);
                  _statusStreamController.add(statusString);
                } catch (err) {
                  debugPrint("ESP32Service: Status decode error: $err");
                }
              });
              return;
            }
          }
        }
      }
    } catch (e) {
      debugPrint(
          'ESP32Service: Error subscribing to status characteristic: $e');
    }
  }

  /// Write SSID only
  Future<bool> writeSsid({
    required String ssid,
    int retries = 3,
  }) async {
    debugPrint("ESP32Service: writeSsid START - SSID: '$ssid', Length: ${ssid.length}");
    
    if (!isConnected() || _connectedDevice == null) {
      debugPrint("ESP32Service: writeSsid FAILED - Device not connected");
      return false;
    }

    debugPrint("ESP32Service: Device is connected, discovering services...");

    try {
      List<BluetoothService> services = await _connectedDevice!.discoverServices();
      debugPrint("ESP32Service: Discovered ${services.length} services");
      
      // Log all discovered services
      for (BluetoothService s in services) {
        debugPrint("ESP32Service: Found service UUID: ${s.uuid.str}");
      }

      BluetoothCharacteristic? ssidChar;
      BluetoothService? targetService;

      for (BluetoothService s in services) {
        if (s.uuid == Guid(serviceUUID)) {
          debugPrint("ESP32Service: ✅ Found target service: ${serviceUUID}");
          targetService = s;
          debugPrint("ESP32Service: Service has ${s.characteristics.length} characteristics");
          
          // Log all characteristics in the target service
          for (var char in s.characteristics) {
            debugPrint("ESP32Service: Found characteristic UUID: ${char.uuid.str}");
            debugPrint("ESP32Service: Characteristic properties: ${char.properties}");
            if (char.uuid == Guid(ssidCharacteristicUUID)) {
              ssidChar = char;
              debugPrint("ESP32Service: ✅ Found SSID characteristic: ${ssidCharacteristicUUID}");
            }
          }
        }
      }
      
      if (targetService == null) {
        debugPrint("ESP32Service: ❌ Target service NOT FOUND!");
        debugPrint("ESP32Service: Expected service UUID: ${serviceUUID}");
        return false;
      }
      
      if (ssidChar == null) {
        debugPrint("ESP32Service: ❌ SSID characteristic NOT FOUND!");
        debugPrint("ESP32Service: Expected SSID characteristic UUID: ${ssidCharacteristicUUID}");
        return false;
      }

      debugPrint("ESP32Service: ✅ Ready to write SSID. Starting write attempts...");

      for (int attempt = 0; attempt < retries; attempt++) {
        try {
          debugPrint("ESP32Service: Write attempt ${attempt + 1}/$retries");
          int mtu = await _connectedDevice!.mtu.first;
          debugPrint("ESP32Service: Using MTU = $mtu for SSID write");
          
          List<int> ssidBytes = utf8.encode(ssid);
          debugPrint("ESP32Service: SSID as bytes: $ssidBytes (${ssidBytes.length} bytes)");
          
          await _writeInChunks(ssidChar, ssidBytes, mtu);
          debugPrint("ESP32Service: ✅ SSID sent successfully on attempt ${attempt + 1}");
          return true;
        } catch (e) {
          debugPrint("ESP32Service: ❌ writeSsid attempt ${attempt + 1} failed: $e");
          if (attempt < retries - 1) {
            debugPrint("ESP32Service: Waiting 200ms before retry...");
            await Future.delayed(const Duration(milliseconds: 200));
          }
        }
      }
      debugPrint("ESP32Service: ❌ All write attempts failed after $retries tries");
      return false;
    } catch (e) {
      debugPrint("ESP32Service: ❌ writeSsid CRITICAL ERROR: $e");
      return false;
    } finally {
      debugPrint("ESP32Service: writeSsid END");
    }
  }

  /// Write Password only
  Future<bool> writePassword({
    required String password,
    int retries = 3,
  }) async {
    debugPrint("ESP32Service: writePassword START - Password length: ${password.length}");
    
    if (!isConnected() || _connectedDevice == null) {
      debugPrint("ESP32Service: writePassword FAILED - Device not connected");
      return false;
    }

    debugPrint("ESP32Service: Device is connected, discovering services...");

    try {
      List<BluetoothService> services = await _connectedDevice!.discoverServices();
      debugPrint("ESP32Service: Discovered ${services.length} services for password write");

      BluetoothCharacteristic? passChar;
      BluetoothService? targetService;

      for (BluetoothService s in services) {
        if (s.uuid == Guid(serviceUUID)) {
          debugPrint("ESP32Service: ✅ Found target service for password: ${serviceUUID}");
          targetService = s;
          debugPrint("ESP32Service: Service has ${s.characteristics.length} characteristics");
          
          // Log all characteristics in the target service
          for (var char in s.characteristics) {
            debugPrint("ESP32Service: Found characteristic UUID: ${char.uuid.str}");
            if (char.uuid == Guid(passwordCharacteristicUUID)) {
              passChar = char;
              debugPrint("ESP32Service: ✅ Found PASSWORD characteristic: ${passwordCharacteristicUUID}");
            }
          }
        }
      }
      
      if (targetService == null) {
        debugPrint("ESP32Service: ❌ Target service NOT FOUND for password!");
        debugPrint("ESP32Service: Expected service UUID: ${serviceUUID}");
        return false;
      }
      
      if (passChar == null) {
        debugPrint("ESP32Service: ❌ PASSWORD characteristic NOT FOUND!");
        debugPrint("ESP32Service: Expected PASSWORD characteristic UUID: ${passwordCharacteristicUUID}");
        return false;
      }

      debugPrint("ESP32Service: ✅ Ready to write password. Starting write attempts...");

      for (int attempt = 0; attempt < retries; attempt++) {
        try {
          debugPrint("ESP32Service: Password write attempt ${attempt + 1}/$retries");
          int mtu = await _connectedDevice!.mtu.first;
          debugPrint("ESP32Service: Using MTU = $mtu for password write");
          
          List<int> passwordBytes = utf8.encode(password);
          debugPrint("ESP32Service: Password as bytes length: ${passwordBytes.length} bytes");
          
          await _writeInChunks(passChar, passwordBytes, mtu);
          debugPrint("ESP32Service: ✅ Password sent successfully on attempt ${attempt + 1}");
          return true;
        } catch (e) {
          debugPrint("ESP32Service: ❌ writePassword attempt ${attempt + 1} failed: $e");
          if (attempt < retries - 1) {
            debugPrint("ESP32Service: Waiting 200ms before password retry...");
            await Future.delayed(const Duration(milliseconds: 200));
          }
        }
      }
      debugPrint("ESP32Service: ❌ All password write attempts failed after $retries tries");
      return false;
    } catch (e) {
      debugPrint("ESP32Service: ❌ writePassword CRITICAL ERROR: $e");
      return false;
    } finally {
      debugPrint("ESP32Service: writePassword END");
    }
  }

  /// Write WiFi credentials (SSID + Password) - Keep original method for compatibility
  Future<bool> writeWifiCredentials({
    required String ssid,
    required String password,
    int retries = 3,
  }) async {
    if (!isConnected() || _connectedDevice == null) return false;

    try {
      List<BluetoothService> services =
          await _connectedDevice!.discoverServices();
      BluetoothCharacteristic? ssidChar;
      BluetoothCharacteristic? passChar;

      for (BluetoothService s in services) {
        if (s.uuid == Guid(serviceUUID)) {
          for (var char in s.characteristics) {
            if (char.uuid == Guid(ssidCharacteristicUUID)) ssidChar = char;
            if (char.uuid == Guid(passwordCharacteristicUUID)) passChar = char;
          }
        }
      }
      if (ssidChar == null || passChar == null) return false;

      for (int attempt = 0; attempt < retries; attempt++) {
        try {
          int mtu = await _connectedDevice!.mtu.first;
          debugPrint("ESP32Service: Using MTU = $mtu for write");
          await _writeInChunks(ssidChar, utf8.encode(ssid), mtu);
          await _writeInChunks(passChar, utf8.encode(password), mtu);
          return true;
        } catch (e) {
          debugPrint(
              "ESP32Service: writeWifiCredentials attempt $attempt failed: $e");
          await Future.delayed(const Duration(milliseconds: 200));
        }
      }
      return false;
    } catch (e) {
      debugPrint("ESP32Service: writeWifiCredentials ERROR: $e");
      return false;
    }
  }

  /// Write data in chunks within MTU limit
  Future<void> _writeInChunks(
      BluetoothCharacteristic char, List<int> data, int mtu) async {
    int maxPayload = mtu - 3; // BLE reserves 3 bytes for ATT header
    int offset = 0;
    
    debugPrint("ESP32Service: _writeInChunks START");
    debugPrint("ESP32Service: Total data length: ${data.length} bytes");
    debugPrint("ESP32Service: MTU: $mtu, Max payload per chunk: $maxPayload bytes");
    debugPrint("ESP32Service: Characteristic UUID: ${char.uuid.str}");
    debugPrint("ESP32Service: Characteristic can write: ${char.properties.write}");
    debugPrint("ESP32Service: Characteristic can writeWithoutResponse: ${char.properties.writeWithoutResponse}");

    int chunkNumber = 1;
    while (offset < data.length) {
      int end = (offset + maxPayload < data.length) ? offset + maxPayload : data.length;
      List<int> chunk = data.sublist(offset, end);

      debugPrint("ESP32Service: Writing chunk $chunkNumber: ${chunk.length} bytes (offset: $offset-${end-1})");
      debugPrint("ESP32Service: Chunk data: $chunk");

      try {
        await char.write(chunk, withoutResponse: false);
        debugPrint("ESP32Service: ✅ Chunk $chunkNumber written successfully");
      } catch (e) {
        debugPrint("ESP32Service: ❌ Failed to write chunk $chunkNumber: $e");
        rethrow; // Re-throw to let the caller handle the error
      }

      offset = end;
      chunkNumber++;
      
      // Small delay between chunks
      if (offset < data.length) {
        debugPrint("ESP32Service: Waiting 10ms before next chunk...");
        await Future.delayed(const Duration(milliseconds: 10));
      }
    }
    debugPrint("ESP32Service: _writeInChunks COMPLETED - Wrote ${chunkNumber-1} chunks total");
  }

  Future<bool> writeDeviceId(String deviceId) async {
    debugPrint('writeDeviceId called but not implemented');
    return false;
  }

  Future<bool> writeFirebaseCredentials({
    required String firebaseHost,
    required String firebaseApiKey,
  }) async {
    debugPrint('writeFirebaseCredentials called but not implemented');
    return false;
  }

  Future<BluetoothDevice?> reconnectToKnownDevice(String remoteId, {BuildContext? context}) async {
    debugPrint("ESP32Service: reconnectToKnownDevice START for $remoteId");
    try {
      final device = await findDeviceByRemoteId(remoteId);
      if (device != null) {
        await device.connect(autoConnect: false);
        await device.requestMtu(512);
        _connectedDevice = device;
        await _subscribeToStatusCharacteristic();

        // AUTOMATICALLY SET ACTIVE DEVICE IN AIR QUALITY PROVIDER FOR RECONNECTION TOO
        if (context != null) {
          try {
            final airQualityProvider = Provider.of<AirQualityProvider>(context, listen: false);
            String deviceId = device.remoteId.str; // Use MAC address as device ID
            debugPrint("ESP32Service: Setting active device ID on reconnection: $deviceId");
            airQualityProvider.setActiveDevice(deviceId);
          } catch (e) {
            debugPrint("ESP32Service: Failed to set active device in AirQualityProvider on reconnection: $e");
          }
        }

        debugPrint("ESP32Service: Reconnected and resubscribed successfully.");
        return device;
      } else {
        debugPrint("ESP32Service: Device not found for reconnection.");
        return null;
      }
    } catch (e) {
      debugPrint("ESP32Service: Reconnection failed: $e");
      return null;
    }
  }

  void dispose() {
    _statusStreamController.close();
    _statusNotificationSubscription?.cancel();
    _scanResultsSubscription?.cancel();
  }
}
