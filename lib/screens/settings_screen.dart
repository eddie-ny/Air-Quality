import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../providers/air_quality_provider.dart';
import '../models/user_settings.dart';
import '../services/firebase_service.dart';
import '../services/notification_service.dart'; // Add this import
import 'package:firebase_auth/firebase_auth.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  // Helper method to show an AlertDialog
  void _showAlertDialog(BuildContext context, String title, String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  // Method to test notifications
  Future<void> _testNotification(BuildContext context) async {
    try {
      await NotificationService().showTestNotification();
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Test notification sent! Check your notification panel.'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 3),
        ),
      );
    } catch (e) {
      _showAlertDialog(
        context,
        'Notification Test Failed',
        'Error: $e\n\nMake sure notifications are enabled in your device settings.',
      );
    }
  }

  // Method to check and request notification permissions
  Future<void> _checkNotificationPermissions(BuildContext context) async {
    final notificationService = NotificationService();
    
    // Initialize the service if not already done
    await notificationService.init();
    
    // Check if notifications are enabled
    final enabled = await notificationService.areNotificationsEnabled();
    
    if (enabled) {
      _showAlertDialog(
        context,
        'Notifications Enabled',
        'Notifications are properly enabled for this app.',
      );
    } else {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Notifications Disabled'),
            content: const Text(
              'Notifications are currently disabled. Would you like to open the app settings to enable them?',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.of(context).pop();
                  await notificationService.openNotificationSettings();
                },
                child: const Text('Open Settings'),
              ),
            ],
          );
        },
      );
    }
  }

  // Method to handle logout confirmation and process
  Future<void> _confirmAndLogout(BuildContext context) async {
    final bool confirm = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Logout'),
          content: const Text('Are you sure you want to log out?'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    ) ?? false;

    if (confirm) {
      try {
        final firebaseService = Provider.of<FirebaseService>(context, listen: false);
        await firebaseService.signOut();

        Navigator.of(context).pushNamedAndRemoveUntil('/landing', (route) => false);
      } on FirebaseAuthException catch (e) {
        _showAlertDialog(context, 'Logout Failed', 'An error occurred during logout: ${e.message}');
      } catch (e) {
        _showAlertDialog(context, 'Logout Error', 'Failed to log out: $e');
      }
    }
  }

  // Method to handle removing stored device
  Future<void> _confirmAndRemoveStoredDevice(BuildContext context) async {
    final airQualityProvider = Provider.of<AirQualityProvider>(context, listen: false);
    
    if (airQualityProvider.activeDeviceId == null) {
      _showAlertDialog(context, 'No Device Found', 'There is no stored device to remove.');
      return;
    }

    final bool confirm = await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Remove Stored Device'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Are you sure you want to remove the stored device?'),
              const SizedBox(height: 8),
              Text(
                'Device ID: ${airQualityProvider.activeDeviceId}',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              if (airQualityProvider.activeMacAddress != null)
                Text(
                  'MAC: ${airQualityProvider.activeMacAddress}',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              const SizedBox(height: 8),
              const Text(
                'This will clear the device from storage and you will need to reconnect to it manually.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Remove', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    ) ?? false;

    if (confirm) {
      try {
        await airQualityProvider.clearActiveDevice();
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Stored device removed successfully'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        _showAlertDialog(context, 'Error', 'Failed to remove stored device: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: Consumer2<SettingsProvider, AirQualityProvider>(
        builder: (context, settingsProvider, airQualityProvider, child) {
          if (settingsProvider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          
          final settings = settingsProvider.settings;
          
          return ListView(
            children: [
              const _SectionHeader(title: 'Notifications'),
              SwitchListTile(
                title: const Text('Enable Notifications'),
                subtitle: const Text('Receive alerts when gas levels are dangerous'),
                value: settings.notificationsEnabled,
                onChanged: (value) {
                  settingsProvider.updateNotificationsEnabled(value);
                  
                  if (!value) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Warning: Disabling notifications may prevent you from being alerted to dangerous air conditions',
                        ),
                        backgroundColor: Colors.orange,
                      ),
                    );
                  }
                },
              ),
              
              // Only show these options if notifications are enabled
              if (settings.notificationsEnabled) ...[
                SwitchListTile(
                  title: const Text('Sound Alerts'),
                  subtitle: const Text('Play sound when alerts are triggered'),
                  value: settings.soundEnabled,
                  onChanged: (value) => settingsProvider.updateSoundEnabled(value),
                ),
                SwitchListTile(
                  title: const Text('Vibration'),
                  subtitle: const Text('Vibrate when alerts are triggered'),
                  value: settings.vibrationEnabled,
                  onChanged: (value) => settingsProvider.updateVibrationEnabled(value),
                ),
                
                // Notification testing section
                const Divider(),
                ListTile(
                  title: const Text('Test Notification'),
                  subtitle: const Text('Send a test notification to verify it\'s working'),
                  trailing: const Icon(Icons.notification_add),
                  onTap: () => _testNotification(context),
                ),
                ListTile(
                  title: const Text('Check Notification Permissions'),
                  subtitle: const Text('Verify notification permissions are enabled'),
                  trailing: const Icon(Icons.settings),
                  onTap: () => _checkNotificationPermissions(context),
                ),
              ],
              
              const Divider(),
              
              const _SectionHeader(title: 'Gas Alert Settings'),
              
              // Individual gas alert settings
              ...settings.gasAlerts.entries.map((entry) {
                return SwitchListTile(
                  title: Text('${entry.key} Alerts'),
                  subtitle: Text('Get alerts when ${entry.key} levels are dangerous'),
                  value: entry.value,
                  onChanged: (value) {
                    settingsProvider.updateGasAlert(entry.key, value);
                    
                    if (!value) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Warning: Disabling ${entry.key} alerts may prevent you from being notified of dangerous levels',
                          ),
                          backgroundColor: Colors.orange,
                        ),
                      );
                    }
                  },
                );
              }).toList(),
              
              const Divider(),
              
              const _SectionHeader(title: 'Display Settings'),
              
              // Temperature unit setting
              ListTile(
                title: const Text('Temperature Unit'),
                subtitle: Text(settings.temperatureUnit),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showTemperatureUnitDialog(context, settingsProvider, settings),
              ),
              
              const Divider(),
              
              const _SectionHeader(title: 'Device Management'),
              
              // Current device info
              if (airQualityProvider.activeDeviceId != null) ...[
                ListTile(
                  title: const Text('Current Device'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ID: ${airQualityProvider.activeDeviceId}'),
                      if (airQualityProvider.activeMacAddress != null)
                        Text('MAC: ${airQualityProvider.activeMacAddress}'),
                    ],
                  ),
                  isThreeLine: airQualityProvider.activeMacAddress != null,
                  trailing: const Icon(Icons.device_hub),
                ),
                
                // Remove stored device option
                ListTile(
                  title: const Text(
                    'Remove Stored Device',
                    style: TextStyle(color: Colors.red),
                  ),
                  subtitle: const Text('Clear the currently stored device from memory'),
                  trailing: const Icon(Icons.delete_outline, color: Colors.red),
                  onTap: () => _confirmAndRemoveStoredDevice(context),
                ),
              ] else ...[
                const ListTile(
                  title: Text('Current Device'),
                  subtitle: Text('No device currently stored'),
                  trailing: Icon(Icons.device_unknown),
                ),
              ],
              
              const Divider(),
              
              const _SectionHeader(title: 'Data Management'),
              
              // Data retention setting
              ListTile(
                title: const Text('Data Retention Period'),
                subtitle: Text('${settings.dataRetentionDays} days'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showDataRetentionDialog(context, settingsProvider, settings),
              ),
              
              // Refresh interval setting
              ListTile(
                title: const Text('Refresh Interval'),
                subtitle: Text('${settings.refreshInterval} seconds'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showRefreshIntervalDialog(context, settingsProvider, settings),
              ),
              
              const Divider(),
              
              // About section
              const _SectionHeader(title: 'About'),
              
              const ListTile(
                title: Text('Version'),
                subtitle: Text('1.0.0'),
              ),
              
              ListTile(
                title: const Text('About This App'),
                trailing: const Icon(Icons.info_outline),
                onTap: () => _showAboutDialog(context),
              ),

              // Logout Button
              const Divider(),
              ListTile(
                title: const Text(
                  'Logout',
                  style: TextStyle(color: Colors.red),
                ),
                trailing: const Icon(Icons.logout, color: Colors.red),
                onTap: () => _confirmAndLogout(context),
              ),
              const SizedBox(height: 20),
            ],
          );
        },
      ),
    );
  }
  
  void _showTemperatureUnitDialog(
    BuildContext context,
    SettingsProvider provider,
    UserSettings settings,
  ) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Temperature Unit'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(
                title: const Text('Celsius (°C)'),
                value: 'Celsius',
                groupValue: settings.temperatureUnit,
                onChanged: (value) {
                  provider.updateTemperatureUnit(value!);
                  Navigator.pop(context);
                },
              ),
              RadioListTile<String>(
                title: const Text('Fahrenheit (°F)'),
                value: 'Fahrenheit',
                groupValue: settings.temperatureUnit,
                onChanged: (value) {
                  provider.updateTemperatureUnit(value!);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }
  
  void _showDataRetentionDialog(
    BuildContext context,
    SettingsProvider provider,
    UserSettings settings,
  ) {
    final options = [7, 14, 30, 90, 180, 365];
    
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Data Retention Period'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: options.map((days) {
              return RadioListTile<int>(
                title: Text('$days days'),
                value: days,
                groupValue: settings.dataRetentionDays,
                onChanged: (value) {
                  provider.updateDataRetentionDays(value!);
                  Navigator.pop(context);
                },
              );
            }).toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }
  
  void _showRefreshIntervalDialog(
    BuildContext context,
    SettingsProvider provider,
    UserSettings settings,
  ) {
    final options = [5, 10, 30, 60];
    
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Refresh Interval'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: options.map((seconds) {
              return RadioListTile<int>(
                title: Text('$seconds seconds'),
                value: seconds,
                groupValue: settings.refreshInterval,
                onChanged: (value) {
                  provider.updateRefreshInterval(value!);
                  Navigator.pop(context);
                },
              );
            }).toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }
  
  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Air Quality Monitor'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This application monitors air quality through ESP32 sensors and provides real-time data and alerts for dangerous gas levels.',
              ),
              SizedBox(height: 16),
              Text('Features:'),
              SizedBox(height: 8),
              Padding(
                padding: EdgeInsets.only(left: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• Real-time gas monitoring'),
                    Text('• Historical data tracking'),
                    Text('• Customizable alerts'),
                    Text('• Device management'),
                  ],
                ),
              ),
              SizedBox(height: 16),
              Text('© 2025 Air Quality Monitoring System'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  
  const _SectionHeader({
    Key? key,
    required this.title,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}
