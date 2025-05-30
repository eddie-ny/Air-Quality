import 'dart:async';
import 'dart:convert';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../models/air_quality_data.dart';
import 'package:flutter/foundation.dart';

class ESP32Service {
  static final ESP32Service _instance = ESP32Service._internal();
  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _dataCharacteristic;

  factory ESP32Service() {
    return _instance;
  }

  ESP32Service._internal();

  final String serviceUUID = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
  final String characteristicUUID = "beb5483e-36e1-4688-b7f5-ea07361b26a8";

  Future<List<BluetoothDevice>> scanForDevices() async {
    List<BluetoothDevice> devices = [];

    try {
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 4));

      await for (final result in FlutterBluePlus.scanResults) {
        for (ScanResult r in result) {
          if (r.device.platformName.contains('ESP32') ||
              r.device.platformName.contains('AirQuality')) {
            if (!devices.contains(r.device)) {
              devices.add(r.device);
            }
          }
        }
      }

      await FlutterBluePlus.stopScan();

      return devices;
    } catch (e) {
      debugPrint('Error scanning for devices: $e');
      return [];
    }
  }

  Future<BluetoothDevice?> findDeviceById(String macAddress) async {
    final devices = await scanForDevices();
    try {
      return devices.firstWhere((device) => device.remoteId.str == macAddress);
    } catch (_) {
      return null;
    }
  }

  Future<bool> connectToDevice(BluetoothDevice device) async {
    try {
      await device.connect();
      _connectedDevice = device;

      List<BluetoothService> services = await device.discoverServices();
      for (BluetoothService service in services) {
        if (service.uuid.toString() == serviceUUID) {
          for (BluetoothCharacteristic characteristic in service.characteristics) {
            if (characteristic.uuid.toString() == characteristicUUID) {
              _dataCharacteristic = characteristic;
              return true;
            }
          }
        }
      }

      await disconnectFromDevice();
      return false;
    } catch (e) {
      debugPrint('Error connecting to device: $e');
      return false;
    }
  }

  Future<bool> connectToDeviceById(String macAddress) async {
    final btDevice = await findDeviceById(macAddress);
    if (btDevice == null) {
      debugPrint('Device not found by MAC address: $macAddress');
      return false;
    }

    return await connectToDevice(btDevice);
  }

  Future<bool> disconnectFromDevice() async {
    try {
      if (_connectedDevice != null) {
        await _connectedDevice!.disconnect();
        _connectedDevice = null;
        _dataCharacteristic = null;
      }
      return true;
    } catch (e) {
      debugPrint('Error disconnecting from device: $e');
      return false;
    }
  }

  Future<AirQualityData?> fetchAirQualityData() async {
    if (_connectedDevice == null || _dataCharacteristic == null) {
      return null;
    }

    try {
      await _dataCharacteristic!.setNotifyValue(true);
      List<int> value = await _dataCharacteristic!.read();
      String dataString = utf8.decode(value);
      Map<String, dynamic> jsonData = jsonDecode(dataString);

      return AirQualityData.fromJson(jsonData);
    } catch (e) {
      debugPrint('Error fetching air quality data: $e');
      return null;
    }
  }
}
