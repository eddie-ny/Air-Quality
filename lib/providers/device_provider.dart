import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../models/device.dart';
import '../services/esp32_service.dart';

class DeviceProvider with ChangeNotifier {
  final ESP32Service _esp32Service = ESP32Service();

  Device? _connectedDevice;
  List<Device> _availableDevices = [];
  bool _isScanning = false;
  String _error = '';

  Device? get connectedDevice => _connectedDevice;
  List<Device> get availableDevices => _availableDevices;
  bool get isScanning => _isScanning;
  String get error => _error;

  Future<void> scanForDevices() async {
    if (_isScanning) return;

    try {
      _isScanning = true;
      _error = '';
      notifyListeners();

      final List<BluetoothDevice> btDevices = await _esp32Service.scanForDevices();

      _availableDevices = btDevices.map((btDevice) {
        return Device(
          id: btDevice.remoteId.str,
          name: btDevice.platformName,
          macAddress: btDevice.remoteId.str,
          type: DeviceType.esp32,
          connectionStatus: ConnectionStatus.disconnected,
          lastConnected: null,
        );
      }).toList();
    } catch (e) {
      _error = 'Error scanning for devices: ${e.toString()}';
      debugPrint(_error);
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<bool> connectToDevice(Device device) async {
    try {
      _error = '';
      final bool success = await _esp32Service.connectToDeviceById(device.macAddress);

      if (success) {
        _connectedDevice = device.copyWith(
          connectionStatus: ConnectionStatus.connected,
          lastConnected: DateTime.now(),
        );
        notifyListeners();
      } else {
        _error = 'Failed to connect to device';
      }

      return success;
    } catch (e) {
      _error = 'Error connecting to device: ${e.toString()}';
      debugPrint(_error);
      return false;
    }
  }

  Future<bool> disconnectFromDevice() async {
    if (_connectedDevice == null) return true;

    try {
      _error = '';
      final bool success = await _esp32Service.disconnectFromDevice();

      if (success) {
        _connectedDevice = null;
        notifyListeners();
      } else {
        _error = 'Failed to disconnect from device';
      }

      return success;
    } catch (e) {
      _error = 'Error disconnecting from device: ${e.toString()}';
      debugPrint(_error);
      return false;
    }
  }
}

extension DeviceExtension on Device {
  Device copyWith({
    String? id,
    String? name,
    String? macAddress,
    DeviceType? type,
    ConnectionStatus? connectionStatus,
    DateTime? lastConnected,
  }) {
    return Device(
      id: id ?? this.id,
      name: name ?? this.name,
      macAddress: macAddress ?? this.macAddress,
      type: type ?? this.type,
      connectionStatus: connectionStatus ?? this.connectionStatus,
      lastConnected: lastConnected ?? this.lastConnected,
    );
  }
}
