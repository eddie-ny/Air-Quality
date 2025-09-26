
import 'package:shared_preferences/shared_preferences.dart';

class LocalDeviceStorage {
  static const _keyActiveDeviceId = 'active_device_id';
  static const _keyActiveMac = 'active_mac_address';

  /// Save device ID and MAC address
  static Future<void> saveDevice(String deviceId, String macAddress) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyActiveDeviceId, deviceId);
    await prefs.setString(_keyActiveMac, macAddress);
  }

  /// Get saved device ID
  static Future<String?> getDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyActiveDeviceId);
  }

  /// Get saved MAC address
  static Future<String?> getMacAddress() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyActiveMac);
  }

  /// Remove saved device
  static Future<void> clearDevice() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyActiveDeviceId);
    await prefs.remove(_keyActiveMac);
  }
}
