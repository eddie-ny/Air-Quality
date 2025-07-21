import 'dart:async'; // For StreamSubscription
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
// Used for Future.microtask's context.read if needed
import '../models/device.dart'; // Your Device model
import '../services/esp32_service.dart'; // Correctly import ESP32Service
import '../services/firebase_service.dart'; // For Firebase operations (linking devices)
import 'package:firebase_auth/firebase_auth.dart'; // For getting current user UID
import 'package:uuid/uuid.dart'; // For generating unique device IDs

class DeviceProvider with ChangeNotifier {
  final ESP32Service _esp32Service;
  final FirebaseService _firebaseService;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Private fields for internal state management
  BluetoothDevice? _connectedBleDevice;
  List<BluetoothDevice> _availableBleDevices = []; // Scanned raw BLE devices
  bool _isScanning = false;
  String _error = '';

  bool _isProvisioning = false;
  String _provisioningStatus = '';

  Map<String, Device> _userDevices = {}; // {deviceId: Device object}

  String? _selectedActiveDeviceId; // Actual private field

  // Public getters to expose state to UI/other providers
  // FIX: These getters are explicitly defined and public
  Device? get connectedDevice { // This is the getter for DeviceScreen.connectedDevice
    if (_connectedBleDevice == null) return null;
    return Device(
      id: _connectedBleDevice!.remoteId.str,
      name: _connectedBleDevice!.platformName, // Access platformName getter
      macAddress: _connectedBleDevice!.remoteId.str,
      type: DeviceType.esp32, // Assuming all your devices are ESP32
      connectionStatus: _connectedBleDevice!.isConnected ? ConnectionStatus.connected : ConnectionStatus.disconnected,
      lastConnected: DateTime.now(), // Update this accurately if needed
    );
  }
  List<BluetoothDevice> get availableDevices => _availableBleDevices;
  bool get isScanning => _isScanning;
  String get error => _error;
  bool get isProvisioning => _isProvisioning;
  String get provisioningStatus => _provisioningStatus;
  Map<String, Device> get userDevices => _userDevices; // This is the getter for HomeScreen.userDevices
  String? get selectedActiveDeviceId => _selectedActiveDeviceId; // This is the getter for HomeScreen.selectedActiveDeviceId


  // Constructor accepts ESP32Service and FirebaseService
  DeviceProvider(this._esp32Service, this._firebaseService) {
    debugPrint('DeviceProvider: Initializing DeviceProvider.');
    _auth.authStateChanges().listen((User? user) {
      if (user != null) {
        debugPrint('DeviceProvider: User logged in (${user.uid}). Listening to user devices.');
        _listenToUserDevices(user.uid);
      } else {
        debugPrint('DeviceProvider: User logged out. Clearing user devices.');
        _userDevices = {};
        _selectedActiveDeviceId = null;
        notifyListeners();
      }
    });
  }

  StreamSubscription? _userDevicesSubscription;
  void _listenToUserDevices(String userId) {
    _userDevicesSubscription?.cancel();
    debugPrint('DeviceProvider: Subscribing to user devices for UID: $userId');
    _userDevicesSubscription = _firebaseService.getUserDevices(userId).listen((deviceListMaps) {
      _userDevices = {
        for (var dMap in deviceListMaps)
          dMap['id'] as String : Device.fromJson(dMap)
      };
      debugPrint('DeviceProvider: User devices updated. Found ${_userDevices.length} devices.');
      if (_selectedActiveDeviceId == null && _userDevices.isNotEmpty) {
        _selectedActiveDeviceId = _userDevices.keys.first;
        debugPrint('DeviceProvider: Auto-selecting first device: $_selectedActiveDeviceId');
      } else if (_userDevices.isEmpty) {
        _selectedActiveDeviceId = null;
        debugPrint('DeviceProvider: User has no linked devices.');
      }
      notifyListeners();
    }, onError: (e) {
      _error = 'Failed to load user devices: $e';
      debugPrint('DeviceProvider: Error loading user devices: $e');
      notifyListeners();
    });
  }

  Future<void> scanForDevices() async {
    if (_isScanning) return;

    _isScanning = true;
    _error = '';
    _availableBleDevices = []; // Clear previous scan results
    notifyListeners();
    debugPrint('DeviceProvider: Starting device scan.');

    try {
      final List<BluetoothDevice> scannedBtDevices = await _esp32Service.scanForDevices();
      _availableBleDevices = scannedBtDevices;
      debugPrint('DeviceProvider: Scan complete. Found ${_availableBleDevices.length} BLE devices.');
    } catch (e) {
      _error = 'Error scanning for devices: ${e.toString()}';
      debugPrint('DeviceProvider: $_error');
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<bool> connectToDevice(Device device) async {
    try {
      _error = '';
      debugPrint('DeviceProvider: Attempting to connect to device: ${device.id} (MAC: ${device.macAddress})');
      
      final bool success = await _esp32Service.connectToDeviceById(device.macAddress);

      if (success) {
        _connectedBleDevice = _esp32Service.getConnectedDevice();
        if (_userDevices.containsKey(device.id)) {
          _userDevices[device.id] = _userDevices[device.id]!.copyWith(
            connectionStatus: ConnectionStatus.connected,
            lastConnected: DateTime.now(),
          );
        }
        notifyListeners();
        debugPrint('DeviceProvider: Successfully connected to device: ${device.id}');
      } else {
        _error = 'Failed to connect to device: ${device.id}';
        _connectedBleDevice = null;
        debugPrint('DeviceProvider: $_error');
      }
      return success;
    } catch (e) {
      _error = 'Error connecting to device: ${e.toString()}';
      debugPrint('DeviceProvider: $_error');
      return false;
    }
  }

  Future<bool> disconnectFromDevice() async {
    if (_connectedBleDevice == null) {
      debugPrint('DeviceProvider: No BLE device connected to disconnect.');
      return true;
    }

    try {
      _error = '';
      debugPrint('DeviceProvider: Attempting to disconnect from BLE device: ${_connectedBleDevice!.remoteId}');
      final bool success = await _esp32Service.disconnectFromDevice();

      if (success) {
        if (_connectedBleDevice != null && _userDevices.containsKey(_connectedBleDevice!.remoteId.str)) {
          _userDevices[_connectedBleDevice!.remoteId.str] = _userDevices[_connectedBleDevice!.remoteId.str]!.copyWith(
            connectionStatus: ConnectionStatus.disconnected,
          );
        }
        _connectedBleDevice = null;
        notifyListeners();
        debugPrint('DeviceProvider: Disconnected successfully.');
      } else {
        _error = 'Failed to disconnect from BLE device: ${_connectedBleDevice!.remoteId}';
        debugPrint('DeviceProvider: $_error');
      }
      return success;
    } catch (e) {
      _error = 'Error disconnecting from device: ${e.toString()}';
      debugPrint('DeviceProvider: $_error');
      return false;
    }
  }

  Future<bool> provisionNewDevice(
    BluetoothDevice bleDevice,
    String wifiSsid,
    String wifiPass,
    String firebaseHost,
    String firebaseApiKey,
  ) async {
    if (_isProvisioning) return false;

    _isProvisioning = true;
    _provisioningStatus = 'Connecting to device via BLE...';
    _error = '';
    notifyListeners();
    debugPrint('DeviceProvider: Starting provisioning for ${bleDevice.platformName}.');

    try {
      bool connected = await _esp32Service.connectToDevice(bleDevice);
      if (!connected) {
        _provisioningStatus = 'Failed to connect to BLE device.';
        _error = 'Failed to connect to BLE device for provisioning.';
        debugPrint('DeviceProvider: $_error');
        return false;
      }
      _provisioningStatus = 'Connected. Writing Wi-Fi credentials...';
      notifyListeners();

      bool wifiWritten = await _esp32Service.writeWifiCredentials(ssid: wifiSsid, password: wifiPass);
      if (!wifiWritten) {
        _provisioningStatus = 'Failed to write Wi-Fi credentials.';
        _error = 'Failed to write Wi-Fi credentials to device.';
        debugPrint('DeviceProvider: $_error');
      }

      _provisioningStatus = 'Wi-Fi credentials written. Writing Firebase credentials...';
      notifyListeners();

      bool firebaseCredentialsWritten = await _esp32Service.writeFirebaseCredentials(
        firebaseHost: firebaseHost,
        firebaseApiKey: firebaseApiKey,
      );
      if (!firebaseCredentialsWritten) {
        _provisioningStatus = 'Failed to write Firebase credentials.';
        _error = 'Failed to write Firebase credentials to device.';
        debugPrint('DeviceProvider: $_error');
      }

      String newDeviceId = const Uuid().v4();
      bool deviceIdWritten = await _esp32Service.writeDeviceId(newDeviceId);
      if (!deviceIdWritten) {
        _provisioningStatus = 'Failed to write Device ID.';
        _error = 'Failed to write Device ID to device.';
        debugPrint('DeviceProvider: $_error');
      }

      if (!wifiWritten || !firebaseCredentialsWritten || !deviceIdWritten) {
          return false;
      }

      _provisioningStatus = 'Device provisioned. Saving to your account...';
      notifyListeners();
      String? userId = _auth.currentUser?.uid;
      if (userId == null) {
        _provisioningStatus = 'User not logged in. Cannot save device association.';
        _error = 'User not authenticated for device association.';
        debugPrint('DeviceProvider: $_error');
        return false;
      }
      await _firebaseService.saveUserDeviceAssociation(
        userId, newDeviceId, bleDevice.platformName.isNotEmpty ? bleDevice.platformName : "Unknown Device", bleDevice.remoteId.str
      );
      
      _provisioningStatus = 'Device provisioned and linked!';
      _selectedActiveDeviceId = newDeviceId;
      debugPrint('DeviceProvider: Device ${newDeviceId} provisioned and linked successfully.');
      _error = '';
      return true;
    } catch (e) {
      _provisioningStatus = 'Provisioning failed: ${e.toString()}';
      _error = 'Provisioning failed: ${e.toString()}';
      debugPrint('DeviceProvider: Provisioning exception: $e');
      return false;
    } finally {
      _isProvisioning = false;
      await _esp32Service.disconnectFromDevice();
      notifyListeners();
      debugPrint('DeviceProvider: Provisioning process finished.');
    }
  }

  void setSelectedActiveDevice(String? deviceId) {
    if (deviceId == null || !_userDevices.containsKey(deviceId)) {
      _selectedActiveDeviceId = null;
      debugPrint("DeviceProvider: Setting active device to null or ID not found.");
      notifyListeners();
      return;
    }
    
    _selectedActiveDeviceId = deviceId;
    notifyListeners();
    debugPrint('DeviceProvider: Active device explicitly set to: $deviceId');
  }

  @override
  void dispose() {
    debugPrint('DeviceProvider: Disposing DeviceProvider. Cancelling subscriptions.');
    _userDevicesSubscription?.cancel();
    super.dispose();
  }
}