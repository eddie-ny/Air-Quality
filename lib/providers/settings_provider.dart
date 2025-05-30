import 'package:flutter/foundation.dart';
import '../models/user_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class SettingsProvider with ChangeNotifier {
  UserSettings _settings = UserSettings();
  bool _isLoading = false;
  
  UserSettings get settings => _settings;
  bool get isLoading => _isLoading;
  
  SettingsProvider() {
    _loadSettings();
  }
  
  Future<void> _loadSettings() async {
    try {
      _isLoading = true;
      notifyListeners();
      
      final prefs = await SharedPreferences.getInstance();
      final settingsJson = prefs.getString('user_settings');
      
      if (settingsJson != null) {
        final Map<String, dynamic> decoded = jsonDecode(settingsJson);
        _settings = UserSettings.fromJson(decoded);
      }
    } catch (e) {
      debugPrint('Error loading settings: ${e.toString()}');
      // If loading fails, use default settings
      _settings = UserSettings();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  Future<void> saveSettings(UserSettings newSettings) async {
    try {
      _isLoading = true;
      notifyListeners();
      
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_settings', jsonEncode(newSettings.toJson()));
      
      _settings = newSettings;
    } catch (e) {
      debugPrint('Error saving settings: ${e.toString()}');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  Future<void> updateNotificationsEnabled(bool enabled) async {
    final newSettings = _settings.copyWith(notificationsEnabled: enabled);
    await saveSettings(newSettings);
  }
  
  Future<void> updateGasAlert(String gasName, bool enabled) async {
    final newAlerts = Map<String, bool>.from(_settings.gasAlerts);
    newAlerts[gasName] = enabled;
    
    final newSettings = _settings.copyWith(gasAlerts: newAlerts);
    await saveSettings(newSettings);
  }
  
  Future<void> updateSoundEnabled(bool enabled) async {
    final newSettings = _settings.copyWith(soundEnabled: enabled);
    await saveSettings(newSettings);
  }
  
  Future<void> updateVibrationEnabled(bool enabled) async {
    final newSettings = _settings.copyWith(vibrationEnabled: enabled);
    await saveSettings(newSettings);
  }
  
  Future<void> updateTemperatureUnit(String unit) async {
    final newSettings = _settings.copyWith(temperatureUnit: unit);
    await saveSettings(newSettings);
  }
  
  Future<void> updateDataRetentionDays(int days) async {
    final newSettings = _settings.copyWith(dataRetentionDays: days);
    await saveSettings(newSettings);
  }
  
  Future<void> updateRefreshInterval(int seconds) async {
    final newSettings = _settings.copyWith(refreshInterval: seconds);
    await saveSettings(newSettings);
  }
}