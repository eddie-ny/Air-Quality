// lib/providers/device_provider.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';
import '../models/device.dart';
import '../services/esp32_service.dart';
import '../services/firebase_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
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

  // Public accessor that returns a Device (app model) built from the connected BLE device
  Device? get connectedDevice {
    if (_connectedBleDevice == null) return null;
    return Device.fromBluetoothDevice(
      _connectedBleDevice!,
      status: ConnectionStatus.connected,
    );
  }

  // Low-level getter for the raw BluetoothDevice (used by UI/provision screens)
  BluetoothDevice? getConnectedDevice() => _connectedBleDevice;

  List<BluetoothDevice> get availableDevices => _availableBleDevices;
  bool get isScanning => _isScanning;
  String get error => _error;
  bool get isProvisioning => _isProvisioning;
  String get provisioningStatus => _provisioningStatus;
  Map<String, Device> get userDevices => _userDevices;
  String? get selectedActiveDeviceId => _selectedActiveDeviceId;

  StreamSubscription? _userDevicesSubscription;
  void _listenToUserDevices(String userId) {
    _userDevicesSubscription?.cancel();
    _userDevicesSubscription =
        _firebaseService.getUserDevices(userId).listen((deviceListMaps) {
      _userDevices = {
        for (var dMap in deviceListMaps) dMap['id'] as String: Device.fromJson(dMap)
      };
      if (_selectedActiveDeviceId == null && _userDevices.isNotEmpty) {
        _selectedActiveDeviceId = _userDevices.keys.first;
      } else if (_selectedActiveDeviceId != null &&
          !_userDevices.containsKey(_selectedActiveDeviceId)) {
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

  /// Request the necessary permissions for BLE scanning / connecting and location.
  /// This can be called by screens (e.g., DeviceScreen.initState) to prompt the user immediately.
  Future<bool> requestRequiredPermissions() async {
    debugPrint('DeviceProvider: Requesting required permissions...');
    // On Android 12+ you need BLUETOOTH_SCAN, BLUETOOTH_CONNECT, optionally BLUETOOTH_ADVERTISE
    // Location permissions may also be required depending on platform/version.
    final Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
      Permission.locationWhenInUse,
      Permission.location,
    ].request();

    bool allGranted = statuses.values.every((s) => s.isGranted);
    if (!allGranted) {
      debugPrint('DeviceProvider: Not all permissions granted: $statuses');
      _error = 'Bluetooth and/or location permissions denied.';
      notifyListeners();
      return false;
    }

    // Also ensure location services are enabled (some Android devices require this).
    final bool locationEnabled = await Geolocator.isLocationServiceEnabled();
    if (!locationEnabled) {
      _error = 'Location services (GPS) are OFF.';
      notifyListeners();
      return false;
    }

    _error = '';
    notifyListeners();
    return true;
  }

  Future<bool> _checkBluetoothAndLocationState() async {
    _error = '';
    notifyListeners();

    BluetoothAdapterState adapterState = await FlutterBluePlus.adapterState.first;
    if (adapterState != BluetoothAdapterState.on) {
      _error = 'Bluetooth is OFF. Please enable it.';
      notifyListeners();
      return false;
    }

    // Request runtime permissions and check location service
    final granted = await requestRequiredPermissions();
    if (!granted) {
      // requestRequiredPermissions sets _error and notifies already
      return false;
    }

    return true;
  }

  /// Scan for ESP32 devices (public). Ensures permissions and adapter state first.
  Future<void> scanForDevices() async {
    if (_isScanning) return;

    _error = '';
    _availableBleDevices = [];
    notifyListeners();

    if (!await _checkBluetoothAndLocationState()) return;

    _isScanning = true;
    notifyListeners();

    // Fallback timeout to stop scan if callback didn't finish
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
      debugPrint('DeviceProvider: scanForDevices found ${scannedBtDevices.length} device(s)');
    } catch (e) {
      _error = 'Error during scan: ${e.toString()}';
      debugPrint('DeviceProvider: scanForDevices error: $e');
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  // ---------------------------
  // Connection APIs (two forms)
  // ---------------------------
  //
  // 1) Higher-level wrapper that accepts your app Device model (keeps compatibility)
  // 2) Lower-level API that accepts a BluetoothDevice directly (safer / clearer)
  //
  // Both forward to the ESP32Service and ensure provider state is updated.

  /// Legacy/compat wrapper: accept Device (app model). Uses Device.bluetoothDevice to connect.
  /// Kept for compatibility with code that passes Device instances.
  Future<bool> connectToDevice(Device device, {BuildContext? context}) async {
    debugPrint('DeviceProvider: connectToDevice (Device) START for ${device.name}');
    if (device.bluetoothDevice == null) {
      debugPrint('DeviceProvider: No Bluetooth device available for ${device.name}');
      _error = 'No Bluetooth device available';
      notifyListeners();
      return false;
    }
    return await connectToBluetoothDevice(device.bluetoothDevice!, context: context);
  }

  /// Preferred: connect using a BluetoothDevice directly.
  Future<bool> connectToBluetoothDevice(BluetoothDevice btDevice, {BuildContext? context}) async {
    debugPrint('DeviceProvider: connectToBluetoothDevice START for ${btDevice.platformName} (${btDevice.remoteId.str})');

    // Make sure Bluetooth & permissions are OK before connecting
    if (!await _checkBluetoothAndLocationState()) {
      debugPrint('DeviceProvider: Permissions or Bluetooth off - abort connect');
      return false;
    }

    try {
      _error = '';
      notifyListeners();

      bool connected = await _esp32Service.connectToDevice(btDevice, context: context);
      if (connected) {
        _connectedBleDevice = _esp32Service.getConnectedDevice();
        if (_connectedBleDevice == null) {
          // Fallback: if esp32Service returned true but getConnectedDevice is null, use btDevice
          _connectedBleDevice = btDevice;
        }

        // Start listening to connection state
        _listenToConnectionState(_connectedBleDevice!);

        // If this BLE device is associated with a saved user Device, update its status
        final deviceId = _connectedBleDevice!.remoteId.str;
        if (_userDevices.containsKey(deviceId)) {
          _userDevices[deviceId] = _userDevices[deviceId]!.copyWith(
            connectionStatus: ConnectionStatus.connected,
            lastConnected: DateTime.now(),
          );
        }

        debugPrint('DeviceProvider: Connected to ${_connectedBleDevice!.remoteId.str}');
        notifyListeners();
        return true;
      } else {
        _error = 'Failed to connect to device';
        _connectedBleDevice = null;
        debugPrint('DeviceProvider: connectToBluetoothDevice FAILED for ${btDevice.remoteId.str}');
        notifyListeners();
        return false;
      }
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

          // If context is provided, automatically set active device in AirQualityProvider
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
      debugPrint('DeviceProvider: connection state changed: $state for ${device.remoteId.str}');
      if (state == BluetoothConnectionState.disconnected) {
        _connectedBleDevice = null;
        notifyListeners();

        // Try a quick auto-reconnect (best-effort)
        await Future.delayed(const Duration(seconds: 2));
        try {
          await device.connect(autoConnect: true);
          _connectedBleDevice = device;
          notifyListeners();
        } catch (e) {
          debugPrint("DeviceProvider: Auto-reconnect failed: $e");
        }
      } else if (state == BluetoothConnectionState.connected) {
        // mark connected
        _connectedBleDevice = device;
        if (_userDevices.containsKey(device.remoteId.str)) {
          _userDevices[device.remoteId.str] = _userDevices[device.remoteId.str]!.copyWith(
            connectionStatus: ConnectionStatus.connected,
            lastConnected: DateTime.now(),
          );
        }
        notifyListeners();
      }
    });
  }

  bool isConnected() => _connectedBleDevice?.isConnected == true;

  // ---------------------------
  // Sending credentials APIs
  // ---------------------------

  /// Send SSID only to the device - Accepts BluetoothDevice (low-level)
  Future<bool> sendSsidToDevice(BluetoothDevice bleDevice, String ssid, {BuildContext? context}) async {
    _error = '';
    notifyListeners();

    try {
      // Ensure device is connected and pass context for auto-setting active device
      bool connected = await connectToBluetoothDevice(bleDevice, context: context);
      if (!connected) {
        _error = 'Connection failed.';
        notifyListeners();
        return false;
      }

      // Send SSID via ESP32Service
      bool ssidSent = await _esp32Service.writeSsid(ssid: ssid);
      if (!ssidSent) {
        _error = 'Failed to send SSID.';
        notifyListeners();
        return false;
      }

      _error = '';
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to send SSID: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  /// Convenience wrapper: accept your Device model and send SSID (keeps compatibility)
  Future<bool> sendSsidToDeviceFromModel(Device device, String ssid, {BuildContext? context}) async {
    if (device.bluetoothDevice == null) {
      _error = 'No Bluetooth device available for this Device model';
      notifyListeners();
      return false;
    }
    return await sendSsidToDevice(device.bluetoothDevice!, ssid, context: context);
  }

  /// Send password only to the device - Accepts BluetoothDevice (low-level)
  Future<bool> sendPasswordToDevice(BluetoothDevice bleDevice, String password, {BuildContext? context}) async {
    _error = '';
    notifyListeners();

    try {
      // Ensure device is connected and pass context for auto-setting active device
      bool connected = await connectToBluetoothDevice(bleDevice, context: context);
      if (!connected) {
        _error = 'Connection failed.';
        notifyListeners();
        return false;
      }

      // Send password via ESP32Service
      bool passwordSent = await _esp32Service.writePassword(password: password);
      if (!passwordSent) {
        _error = 'Failed to send password.';
        notifyListeners();
        return false;
      }

      _error = '';
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to send password: ${e.toString()}';
      notifyListeners();
      return false;
    }
  }

  /// Convenience wrapper: accept your Device model and send password (keeps compatibility)
  Future<bool> sendPasswordToDeviceFromModel(Device device, String password, {BuildContext? context}) async {
    if (device.bluetoothDevice == null) {
      _error = 'No Bluetooth device available for this Device model';
      notifyListeners();
      return false;
    }
    return await sendPasswordToDevice(device.bluetoothDevice!, password, context: context);
  }

  /// MODIFIED: Provisioning method with context support (low-level accepts BluetoothDevice)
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
      bool connected = await connectToBluetoothDevice(bleDevice, context: context);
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

  /// Convenience wrapper: accept your Device model and provision (keeps compatibility)
  Future<bool> provisionNewDeviceFromModel(
    Device device,
    String wifiSsid,
    String wifiPass,
    String firebaseHost,
    String firebaseApiKey, {
    BuildContext? context,
  }) async {
    if (device.bluetoothDevice == null) {
      _error = 'No Bluetooth device available for provisioning';
      notifyListeners();
      return false;
    }
    return await provisionNewDevice(device.bluetoothDevice!, wifiSsid, wifiPass, firebaseHost, firebaseApiKey, context: context);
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
