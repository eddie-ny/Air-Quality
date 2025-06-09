import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../models/user_settings.dart';
import '../services/firebase_service.dart'; // Import FirebaseService
import 'package:firebase_auth/firebase_auth.dart'; // Import FirebaseAuthException

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  // Helper method to show an AlertDialog (reused/adapted from auth screens)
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
                Navigator.of(context).pop(); // Dismiss the dialog
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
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
              onPressed: () => Navigator.of(context).pop(false), // User cancels
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true), // User confirms
              child: const Text('Logout'),
            ),
          ],
        );
      },
    ) ?? false; // Default to false if dialog is dismissed

    if (confirm) {
      try {
        final firebaseService = Provider.of<FirebaseService>(context, listen: false);
        await firebaseService.signOut(); // Call Firebase signOut method

        // On successful logout, navigate back to the landing or login page
        // pushNamedAndRemoveUntil clears the entire navigation stack
        // so the user cannot go back to the authenticated sections.
        Navigator.of(context).pushNamedAndRemoveUntil('/landing', (route) => false);
        // Or if you want to go directly to login:
        // Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
      } on FirebaseAuthException catch (e) {
        // Handle specific Firebase Auth errors during logout (less common here)
        _showAlertDialog(context, 'Logout Failed', 'An error occurred during logout: ${e.message}');
      } catch (e) {
        // Handle any other unexpected errors during logout
        _showAlertDialog(context, 'Logout Error', 'Failed to log out: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: Consumer<SettingsProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          
          final settings = provider.settings;
          
          return ListView(
            children: [
              const _SectionHeader(title: 'Notifications'),
              SwitchListTile(
                title: const Text('Enable Notifications'),
                subtitle: const Text('Receive alerts when gas levels are dangerous'),
                value: settings.notificationsEnabled,
                onChanged: (value) {
                  provider.updateNotificationsEnabled(value);
                  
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
                  onChanged: (value) => provider.updateSoundEnabled(value),
                ),
                SwitchListTile(
                  title: const Text('Vibration'),
                  subtitle: const Text('Vibrate when alerts are triggered'),
                  value: settings.vibrationEnabled,
                  onChanged: (value) => provider.updateVibrationEnabled(value),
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
                    provider.updateGasAlert(entry.key, value);
                    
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
                onTap: () => _showTemperatureUnitDialog(context, provider, settings),
              ),
              
              const Divider(),
              
              const _SectionHeader(title: 'Data Management'),
              
              // Data retention setting
              ListTile(
                title: const Text('Data Retention Period'),
                subtitle: Text('${settings.dataRetentionDays} days'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showDataRetentionDialog(context, provider, settings),
              ),
              
              // Refresh interval setting
              ListTile(
                title: const Text('Refresh Interval'),
                subtitle: Text('${settings.refreshInterval} seconds'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showRefreshIntervalDialog(context, provider, settings),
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

              // --- Logout Button (New) ---
              const Divider(),
              ListTile(
                title: const Text(
                  'Logout',
                  style: TextStyle(color: Colors.red), // Style the logout text
                ),
                trailing: const Icon(Icons.logout, color: Colors.red), // Logout icon
                onTap: () => _confirmAndLogout(context), // Call the logout method
              ),
              const SizedBox(height: 20), // Add some bottom padding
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