import 'dart:async'; // For StreamSubscription
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:provider/provider.dart'; // Used for Future.microtask's context.read if needed
import '../models/device.dart'; // Your Device model
import '../services/esp32_service.dart'; // Correctly import ESP32Service
import '../services/firebase_service.dart'; // For Firebase operations (linking devices)
import 'package:firebase_auth/firebase_auth.dart'; // For getting current user UID
import 'package:uuid/uuid.dart'; // For generating unique device IDs

class DeviceProvider with ChangeNotifier {
  final ESP32Service _esp32Service;
  final FirebaseService _firebaseService;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  BluetoothDevice? _connectedBleDevice; // Stores the currently connected BLE physical device
  List<BluetoothDevice> _availableBleDevices = []; // Scanned raw BLE devices
  bool _isScanning = false;
  String _error = '';

  // New: State for provisioning process
  bool _isProvisioning = false;
  bool get isProvisioning => _isProvisioning;
  String _provisioningStatus = '';
  String get provisioningStatus => _provisioningStatus;

  // New: List of devices associated with the current user (from Firebase Firestore)
  // Stores Device model objects for easier property access.
  Map<String, Device> _userDevices = {}; // {deviceId: Device object}
  Map<String, Device> get userDevices => _userDevices;

  // New: The ID of the device currently selected by the user to view data for
  String? _selectedActiveDeviceId;
  String? get selectedActiveDeviceId => _selectedActiveDeviceId;

  // Public getters for UI to access provider's state
  Device? get connectedDevice { // Returns a Device model representing the BLE connection
    if (_connectedBleDevice == null) return null;
    // Map the connected BluetoothDevice to your Device model
    return Device(
      id: _connectedBleDevice!.remoteId.str,
      name: _connectedBleDevice!.platformName,
      macAddress: _connectedBleDevice!.remoteId.str,
      type: DeviceType.esp32, // Assuming all your devices are ESP32
      connectionStatus: _connectedBleDevice!.isConnected ? ConnectionStatus.connected : ConnectionStatus.disconnected,
      lastConnected: DateTime.now(), // Update this more accurately if needed
    );
  }
  
  List<BluetoothDevice> get availableDevices => _availableBleDevices; // Returns raw scanned BLE devices
  bool get isScanning => _isScanning;
  String get error => _error;

  // Constructor now accepts all required service dependencies
  DeviceProvider(this._esp32Service, this._firebaseService) {
    debugPrint('DeviceProvider: Initializing DeviceProvider.');
    // Listen to Firebase Auth state changes to fetch user's associated devices
    _auth.authStateChanges().listen((User? user) {
      if (user != null) {
        debugPrint('DeviceProvider: User logged in (${user.uid}). Listening to user devices.');
        _listenToUserDevices(user.uid);
      } else {
        debugPrint('DeviceProvider: User logged out. Clearing user devices.');
        _userDevices = {}; // Clear devices if logged out
        _selectedActiveDeviceId = null;
        notifyListeners();
        // Inform AirQualityProvider if it's dependent:
        // Future.microtask(() => Provider.of<AirQualityProvider>(context, listen: false).setActiveDevice(null));
      }
    });
  }

  // Starts listening to the user's linked devices from Firestore
  StreamSubscription? _userDevicesSubscription; // Fix: StreamSubscription is now recognized with dart:async
  void _listenToUserDevices(String userId) {
    _userDevicesSubscription?.cancel(); // Cancel old subscription
    debugPrint('DeviceProvider: Subscribing to user devices for UID: $userId');
    _userDevicesSubscription = _firebaseService.getUserDevices(userId).listen((deviceListMaps) { // deviceListMaps is List<Map<String, dynamic>>
      _userDevices = {
        for (var dMap in deviceListMaps)
          dMap['id'] as String : Device.fromJson(dMap) // Use fromJson to parse map to Device model
      };
      debugPrint('DeviceProvider: User devices updated. Found ${_userDevices.length} devices.');
      // If no active device selected yet, and user has devices, select the first one
      if (_selectedActiveDeviceId == null && _userDevices.isNotEmpty) {
        _selectedActiveDeviceId = _userDevices.keys.first;
        debugPrint('DeviceProvider: Auto-selecting first device: $_selectedActiveDeviceId');
        // Inform AirQualityProvider about the active device - THIS IS CRUCIAL
        // This *must* be called from a widget or a proxy provider.
        // For example, in HomeScreen/DeviceScreen, wrap Consumer in Builder to get context:
        // Builder(builder: (context) {
        //   final airQualityProvider = Provider.of<AirQualityProvider>(context, listen: false);
        //   airQualityProvider.setActiveDevice(_selectedActiveDeviceId);
        //   return Consumer<DeviceProvider>(...);
        // })
        // For demonstration purposes, this is a conceptual hook.
      } else if (_userDevices.isEmpty) {
        _selectedActiveDeviceId = null;
        debugPrint('DeviceProvider: User has no linked devices.');
        // Inform AirQualityProvider about no active device
        // Future.microtask(() => Provider.of<AirQualityProvider>(context, listen: false).setActiveDevice(null));
      }
      notifyListeners();
    }, onError: (e) {
      _error = 'Failed to load user devices: $e';
      debugPrint('DeviceProvider: Error loading user devices: $e');
      notifyListeners();
    });
  }

  // Helper to inform AirQualityProvider about the active device (Conceptual hook)
  // This method usually isn't in DeviceProvider directly due to context dependency.
  // It's here as a placeholder for where you would trigger AirQualityProvider's setActiveDevice.
  // The best way is for AirQualityProvider to be a ProxyProvider listening to DeviceProvider's
  // selectedActiveDeviceId changes, or for a UI widget to explicitly make the call.
  // For now, it's just a conceptual placeholder to highlight the needed action.
  // void _informAirQualityProviderOfActiveDevice(String? deviceId) {
  //   // Example of how you *might* call it if you had a direct reference or context
  //   // This part is problematic if called directly without context.
  //   // It implies a deeper architectural consideration (e.g., DeviceProvider as a dependency of AQProvider)
  //   // For now, it's a conceptual place marker.
  // }


  Future<void> scanForDevices() async {
    if (_isScanning) return;

    _isScanning = true;
    _error = '';
    _availableBleDevices = []; // Clear previous scan results
    notifyListeners();
    debugPrint('DeviceProvider: Starting device scan.');

    try {
      final List<BluetoothDevice> scannedBtDevices = await _esp32Service.scanForDevices();
      _availableBleDevices = scannedBtDevices; // Store raw BluetoothDevice objects
      debugPrint('DeviceProvider: Scan complete. Found ${_availableBleDevices.length} BLE devices.');
    } catch (e) {
      _error = 'Error scanning for devices: ${e.toString()}';
      debugPrint('DeviceProvider: $_error');
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  // --- Connect to a device (can be used for either data or provisioning initially) ---
  Future<bool> connectToDevice(Device device) async {
    try {
      _error = '';
      debugPrint('DeviceProvider: Attempting to connect to device: ${device.id} (MAC: ${device.macAddress})');
      
      // FIX: Use the device's remoteId for connection. The _esp32Service.connectToDeviceById method expects the remoteId string.
      final bool success = await _esp32Service.connectToDeviceById(device.macAddress);

      if (success) {
        // If connected, update the internal _connectedBleDevice to the actual connected device
        // and update the Device model with connected status.
        _connectedBleDevice = _esp32Service.getConnectedDevice();
        // Update the user's list if this device is part of it.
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
        // If failed, ensure it's not marked as connected.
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

  // --- Disconnect from the current connected BLE device ---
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
        // Update Device model in _userDevices list
        if (_connectedBleDevice != null && _userDevices.containsKey(_connectedBleDevice!.remoteId.str)) {
          _userDevices[_connectedBleDevice!.remoteId.str] = _userDevices[_connectedBleDevice!.remoteId.str]!.copyWith(
            connectionStatus: ConnectionStatus.disconnected,
          );
        }
        _connectedBleDevice = null; // Clear connected BLE device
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

  // --- New Provisioning Method ---
  // This orchestrates the BLE provisioning (writing Wi-Fi & Device ID to MCU)
  Future<bool> provisionNewDevice(
    BluetoothDevice bleDevice,
    String wifiSsid,
    String wifiPass,
    String firebaseHost, // NEW
    String firebaseApiKey, // NEW
  ) async {
    if (_isProvisioning) return false;

    _isProvisioning = true;
    _provisioningStatus = 'Connecting to device via BLE...';
    _error = '';
    notifyListeners();
    debugPrint('DeviceProvider: Starting provisioning for ${bleDevice.platformName}.');

    try {
      // 1. Connect to the BLE device for provisioning
      bool connected = await _esp32Service.connectToDevice(bleDevice);
      if (!connected) {
        _provisioningStatus = 'Failed to connect to BLE device.';
        _error = 'Failed to connect to BLE device for provisioning.';
        debugPrint('DeviceProvider: $_error');
        return false;
      }
      _provisioningStatus = 'Connected. Writing Wi-Fi credentials...';
      notifyListeners();

      // 2. Write Wi-Fi credentials
      bool wifiWritten = await _esp32Service.writeWifiCredentials(ssid: wifiSsid, password: wifiPass);
      if (!wifiWritten) {
        _provisioningStatus = 'Failed to write Wi-Fi credentials.';
        _error = 'Failed to write Wi-Fi credentials to device.';
        debugPrint('DeviceProvider: $_error');
        // Don't return here immediately, try to disconnect always in finally
      }

      // 3. Write Firebase credentials
      bool firebaseCredentialsWritten = await _esp32Service.writeFirebaseCredentials(
        firebaseHost: firebaseHost,
        firebaseApiKey: firebaseApiKey,
      );
      if (!firebaseCredentialsWritten) {
        _provisioningStatus = 'Failed to write Firebase credentials.';
        _error = 'Failed to write Firebase credentials to device.';
        debugPrint('DeviceProvider: $_error');
        // Don't return here immediately, try to disconnect always in finally
      }


      // 4. Generate and write unique Device ID
      String newDeviceId = const Uuid().v4(); // Generate a UUID
      bool deviceIdWritten = await _esp32Service.writeDeviceId(newDeviceId);
      if (!deviceIdWritten) {
        _provisioningStatus = 'Failed to write Device ID.';
        _error = 'Failed to write Device ID to device.';
        debugPrint('DeviceProvider: $_error');
        // Don't return here immediately, try to disconnect always in finally
      }

      // If any of the writes failed, indicate failure
      if (!wifiWritten || !firebaseCredentialsWritten || !deviceIdWritten) {
          // Disconnect is handled in finally
          return false;
      }

      // 5. Save device association in Firebase Firestore under current user's profile
      _provisioningStatus = 'Device provisioned. Saving to your account...';
      notifyListeners();
      String? userId = _auth.currentUser?.uid;
      if (userId == null) {
        _provisioningStatus = 'User not logged in. Cannot save device association.';
        _error = 'User not authenticated for device association.';
        debugPrint('DeviceProvider: $_error');
        // Disconnect is handled in finally
        return false;
      }
      await _firebaseService.saveUserDeviceAssociation(
        userId, newDeviceId, bleDevice.platformName.isNotEmpty ? bleDevice.platformName : "Unknown Device", bleDevice.remoteId.str
      );
      
      _provisioningStatus = 'Device provisioned and linked!';
      _selectedActiveDeviceId = newDeviceId; // Set this new device as the active one
      debugPrint('DeviceProvider: Device ${newDeviceId} provisioned and linked successfully.');
      _error = ''; // Clear any previous errors on success
      return true;
    } catch (e) {
      _provisioningStatus = 'Provisioning failed: ${e.toString()}';
      _error = 'Provisioning failed: ${e.toString()}';
      debugPrint('DeviceProvider: Provisioning exception: $e');
      return false;
    } finally {
      _isProvisioning = false;
      await _esp32Service.disconnectFromDevice(); // Always disconnect after provisioning attempt
      notifyListeners();
      debugPrint('DeviceProvider: Provisioning process finished.');
    }
  }

  // Allows a user to explicitly set one of their linked devices as the active device
  void setSelectedActiveDevice(String? deviceId) {
    if (deviceId == null || !_userDevices.containsKey(deviceId)) {
      _selectedActiveDeviceId = null;
      debugPrint("DeviceProvider: Setting active device to null or ID not found.");
      notifyListeners();
      // Inform AirQualityProvider (conceptual hook)
      // Future.microtask(() => Provider.of<AirQualityProvider>(context, listen: false).setActiveDevice(null));
      return;
    }
    
    _selectedActiveDeviceId = deviceId;
    notifyListeners();
    debugPrint('DeviceProvider: Active device explicitly set to: $deviceId');
    // Important: Inform AirQualityProvider about the active device.
    // This needs to be explicitly called from a widget or through a ProxyProvider chain.
    // For now, this is a conceptual hook, but it's where the connection
    // between DeviceProvider's selection and AirQualityProvider's data fetching happens.
  }

  @override
  void dispose() {
    debugPrint('DeviceProvider: Disposing DeviceProvider. Cancelling subscriptions.');
    _userDevicesSubscription?.cancel();
    super.dispose();
  }
}