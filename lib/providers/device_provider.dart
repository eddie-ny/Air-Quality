// lib/providers/device_provider.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';
import '../models/device.dart';
import '../services/esp32_service.dart';
import '../services/firebase_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'package:provider/provider.dart';
import '../providers/air_quality_provider.dart';

class DeviceProvider with ChangeNotifier {
  final ESP32Service _esp32Service;
  final FirebaseService _firebaseService;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  BluetoothDevice? _connectedBleDevice;
  StreamSubscription<BluetoothConnectionState>? _connectionStateSub;
  List<BluetoothDevice> _availableBleDevices = [];
  bool _isScanning = false;
  String _error = '';

  bool _isProvisioning = false;
  String _provisioningStatus = '';

  Map<String, Device> _userDevices = {};

  String? _selectedActiveDeviceId;

  Device? get connectedDevice {
    if (_connectedBleDevice == null) return null;
    return Device.fromBluetoothDevice(
  _connectedBleDevice!,
  status: ConnectionStatus.connected,
);

  }

  List<BluetoothDevice> get availableDevices => _availableBleDevices;
  bool get isScanning => _isScanning;
  String get error => _error;
  bool get isProvisioning => _isProvisioning;
  String get provisioningStatus => _provisioningStatus;
  Map<String, Device> get userDevices => _userDevices;
  String? get selectedActiveDeviceId => _selectedActiveDeviceId;

  DeviceProvider(this._esp32Service, this._firebaseService) {
    debugPrint('DeviceProvider: Initializing DeviceProvider.');
    _auth.authStateChanges().listen((User? user) {
      if (user != null) {
        _listenToUserDevices(user.uid);
      } else {
        _userDevices = {};
        _selectedActiveDeviceId = null;
        notifyListeners();
      }
    });
  }

  StreamSubscription? _userDevicesSubscription;
  void _listenToUserDevices(String userId) {
    _userDevicesSubscription?.cancel();
    _userDevicesSubscription = _firebaseService.getUserDevices(userId).listen((deviceListMaps) {
      _userDevices = {
        for (var dMap in deviceListMaps) dMap['id'] as String: Device.fromJson(dMap)
      };
      if (_selectedActiveDeviceId == null && _userDevices.isNotEmpty) {
        _selectedActiveDeviceId = _userDevices.keys.first;
      } else if (_selectedActiveDeviceId != null && !_userDevices.containsKey(_selectedActiveDeviceId)) {
        _selectedActiveDeviceId = null;
      } else if (_userDevices.isEmpty) {
        _selectedActiveDeviceId = null;
      }
      notifyListeners();
    }, onError: (e) {
      _error = 'Failed to load user devices: $e';
      notifyListeners();
    });
  }

  Future<bool> _checkBluetoothAndLocationState() async {
    _error = '';
    BluetoothAdapterState adapterState = await FlutterBluePlus.adapterState.first;
    if (adapterState != BluetoothAdapterState.on) {
      _error = 'Bluetooth is OFF. Please enable it.';
      notifyListeners();
      return false;
    }

    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
      Permission.location
    ].request();

    if (statuses.values.any((status) => status.isDenied)) {
      _error = 'Permissions are denied. Please grant them.';
      notifyListeners();
      return false;
    }

    if (!await Geolocator.isLocationServiceEnabled()) {
      _error = 'Location services (GPS) are OFF.';
      notifyListeners();
      return false;
    }

    return true;
  }

  Future<void> scanForDevices() async {
    if (_isScanning) return;

    _error = '';
    _availableBleDevices = [];
    notifyListeners();

    if (!await _checkBluetoothAndLocationState()) return;

    _isScanning = true;
    notifyListeners();

    Timer(const Duration(seconds: 25), () {
      if (_isScanning) {
        _isScanning = false;
        _error = 'Scan timed out.';
        FlutterBluePlus.stopScan();
        notifyListeners();
      }
    });

    try {
      final scannedBtDevices = await _esp32Service.scanForDevices();
      _availableBleDevices = scannedBtDevices;
      _error = scannedBtDevices.isEmpty ? 'No devices found.' : '';
    } catch (e) {
      _error = 'Error during scan: ${e.toString()}';
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  // MODIFIED: Now accepts optional BuildContext and passes it to ESP32Service
  Future<bool> connectToDevice(Device device, {BuildContext? context}) async {
    debugPrint('DeviceProvider: connectToDevice START for ${device.name}');
    
    if (device.bluetoothDevice == null) {
      debugPrint('DeviceProvider: No Bluetooth device available for ${device.name}');
      _error = 'No Bluetooth device available';
      notifyListeners();
      return false;
    }

    try {
      _error = '';
      notifyListeners();

      // Connect via ESP32Service and pass the context for automatic active device setting
      bool connected = await _esp32Service.connectToDevice(
        device.bluetoothDevice!, 
        context: context, // Pass context here so ESP32Service can auto-set active device
      );
      
      if (connected) {
        _connectedBleDevice = _esp32Service.getConnectedDevice();
        if (_connectedBleDevice != null) {
          _listenToConnectionState(_connectedBleDevice!);
        }

        // Update the device status in user devices if it exists
        if (_userDevices.containsKey(device.id)) {
          _userDevices[device.id] = _userDevices[device.id]!.copyWith(
            connectionStatus: ConnectionStatus.connected,
            lastConnected: DateTime.now(),
          );
        }
        
        debugPrint('DeviceProvider: Connected to ${device.name}');
        
        // The ESP32Service will automatically set the active device in AirQualityProvider
        // when context is provided, so no need to do it here
        
      } else {
        _error = 'Failed to connect to device';
        _connectedBleDevice = null;
        debugPrint('DeviceProvider: Failed to connect to ${device.name}');
      }
      
      notifyListeners();
      return connected;
    } catch (e) {
      _error = 'Connection error: ${e.toString()}';
      debugPrint('DeviceProvider: Connection error: $e');
      notifyListeners();
      return false;
    }
  }

  // LEGACY METHOD: Keep for backward compatibility but with updated logic
  Future<bool> connectToDeviceById(String deviceId, {BuildContext? context}) async {
    _error = '';
    notifyListeners();

    try {
      final success = await _esp32Service.connectToDeviceById(deviceId);
      if (success) {
        _connectedBleDevice = _esp32Service.getConnectedDevice();
        if (_connectedBleDevice != null) {
          _listenToConnectionState(_connectedBleDevice!);
          
          // If context is provided, automatically set active device
          if (context != null) {
            try {
              final airQualityProvider = Provider.of<AirQualityProvider>(context, listen: false);
              String macAddress = _connectedBleDevice!.remoteId.str;
              debugPrint("DeviceProvider: Setting active device ID: $macAddress");
              airQualityProvider.setActiveDevice(macAddress);
            } catch (e) {
              debugPrint("DeviceProvider: Failed to set active device in AirQualityProvider: $e");
            }
          }
        }

        if (_userDevices.containsKey(deviceId)) {
          _userDevices[deviceId] = _userDevices[deviceId]!.copyWith(
            connectionStatus: ConnectionStatus.connected,
            lastConnected: DateTime.now(),
          );
        }
        notifyListeners();
        return true;
      } else {
        _error = 'Failed to connect';
        _connectedBleDevice = null;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _error = 'Connection error: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  Future<bool> disconnectFromDevice() async {
    if (_connectedBleDevice == null) return true;

    _error = '';
    notifyListeners();

    try {
      final success = await _esp32Service.disconnectFromDevice();
      if (success) {
        if (_userDevices.containsKey(_connectedBleDevice!.remoteId.str)) {
          _userDevices[_connectedBleDevice!.remoteId.str] =
              _userDevices[_connectedBleDevice!.remoteId.str]!.copyWith(
            connectionStatus: ConnectionStatus.disconnected,
          );
        }
        _connectionStateSub?.cancel();
        _connectedBleDevice = null;
        notifyListeners();
      }
      return success;
    } catch (e) {
      _error = 'Disconnection error: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  void _listenToConnectionState(BluetoothDevice device) {
    _connectionStateSub?.cancel();
    _connectionStateSub = device.connectionState.listen((state) async {
      if (state == BluetoothConnectionState.disconnected) {
        _connectedBleDevice = null;
        notifyListeners();
        await Future.delayed(const Duration(seconds: 2));
        try {
          await device.connect(autoConnect: true);
          _connectedBleDevice = device;
          notifyListeners();
        } catch (e) {
          debugPrint("Auto-reconnect failed: $e");
        }
      }
    });
  }

  bool isConnected() => _connectedBleDevice?.isConnected == true;
  BluetoothDevice? getConnectedDevice() => _connectedBleDevice;

  /// Send SSID only to the device - MODIFIED to pass context
  Future<bool> sendSsidToDevice(BluetoothDevice bleDevice, String ssid, {BuildContext? context}) async {
    _error = '';
    notifyListeners();

    try {
      // Ensure device is connected and pass context for auto-setting active device
      bool connected = await _esp32Service.connectToDevice(bleDevice, context: context);
      if (!connected) {
        _error = 'Connection failed.';
        return false;
      }

      // Send SSID
      bool ssidSent = await _esp32Service.writeSsid(ssid: ssid);
      if (!ssidSent) {
        _error = 'Failed to send SSID.';
        return false;
      }

      _error = '';
      return true;
    } catch (e) {
      _error = 'Failed to send SSID: ${e.toString()}';
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// Send password only to the device - MODIFIED to pass context
  Future<bool> sendPasswordToDevice(BluetoothDevice bleDevice, String password, {BuildContext? context}) async {
    _error = '';
    notifyListeners();

    try {
      // Ensure device is connected and pass context for auto-setting active device
      bool connected = await _esp32Service.connectToDevice(bleDevice, context: context);
      if (!connected) {
        _error = 'Connection failed.';
        return false;
      }

      // Send password
      bool passwordSent = await _esp32Service.writePassword(password: password);
      if (!passwordSent) {
        _error = 'Failed to send password.';
        return false;
      }

      _error = '';
      return true;
    } catch (e) {
      _error = 'Failed to send password: ${e.toString()}';
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// MODIFIED: Original provisioning method with context support
  Future<bool> provisionNewDevice(
    BluetoothDevice bleDevice,
    String wifiSsid,
    String wifiPass,
    String firebaseHost,
    String firebaseApiKey, {
    BuildContext? context,
  }) async {
    if (_isProvisioning) return false;

    _isProvisioning = true;
    _provisioningStatus = 'Connecting...';
    _error = '';
    notifyListeners();

    try {
      // Connect and pass context for auto-setting active device
      bool connected = await _esp32Service.connectToDevice(bleDevice, context: context);
      if (!connected) {
        _error = 'Connection failed.';
        return false;
      }

      _provisioningStatus = 'Sending WiFi credentials...';
      notifyListeners();
      bool wifiWritten = await _esp32Service.writeWifiCredentials(
        ssid: wifiSsid,
        password: wifiPass,
      );
      if (!wifiWritten) {
        _error = 'Failed to send WiFi credentials.';
        return false;
      }

      _provisioningStatus = 'Waiting for WiFi connection...';
      notifyListeners();

      String finalStatus;
      try {
        finalStatus = await _esp32Service.statusStream
            .firstWhere((status) =>
                status.contains("Connected to WiFi") ||
                status.contains("WiFi connection failed"))
            .timeout(const Duration(seconds: 30));
      } catch (_) {
        _error = 'No response from device.';
        return false;
      }

      if (finalStatus.contains("Connected to WiFi")) {
        _provisioningStatus = 'Connected to WiFi!';
        String deviceId = bleDevice.remoteId.str; // Use MAC address as device ID
        String userId = _auth.currentUser?.uid ?? '';
if (userId.isEmpty) {
  _error = 'User not logged in.';
  return false;
}
        await _firebaseService.saveUserDeviceAssociation(
          userId,
          deviceId,
          bleDevice.platformName.isNotEmpty ? bleDevice.platformName : "WiFi Configurator",
          deviceId, // MAC address as device identifier
        );

        _selectedActiveDeviceId = deviceId;
        _error = '';
        return true;
      } else {
        _error = 'WiFi connection failed.';
        return false;
      }
    } catch (e) {
      _error = 'Provisioning failed: ${e.toString()}';
      return false;
    } finally {
      _isProvisioning = false;
      await _esp32Service.disconnectFromDevice();
      notifyListeners();
    }
  }

  void setSelectedActiveDevice(String? deviceId) {
    if (deviceId == null || !_userDevices.containsKey(deviceId)) {
      _selectedActiveDeviceId = null;
    } else {
      _selectedActiveDeviceId = deviceId;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _userDevicesSubscription?.cancel();
    _connectionStateSub?.cancel();
    super.dispose();
  }
}
