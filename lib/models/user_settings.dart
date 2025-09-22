class UserSettings {
  final bool notificationsEnabled;
  final Map<String, bool> gasAlerts;
  final bool soundEnabled;
  final bool vibrationEnabled;
  final String temperatureUnit;
  final int dataRetentionDays;
  final int refreshInterval; // in seconds

  UserSettings({
    this.notificationsEnabled = true,
    Map<String, bool>? gasAlerts,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.temperatureUnit = 'Celsius',
    this.dataRetentionDays = 30,
    // --- Changed the default value from 5 to 60 ---
    this.refreshInterval = 60, // Default to 60 seconds (1 minute)
    // --- End change ---
  }) : gasAlerts = gasAlerts ?? {
    'CO': true,
    'CO2': true,
    'CH4': true,
    'LPG': true,
    'Smoke': true,
    // Ensure these match the names reported by your ESP32 service
  };

  factory UserSettings.fromJson(Map<String, dynamic> json) {
    Map<String, bool> alerts = {};
    if (json['gasAlerts'] != null) {
      // It's safer to explicitly cast the value to bool? and handle null
      // in case the stored data types are wrong in Firebase/storage
      (json['gasAlerts'] as Map<String, dynamic>).forEach((key, value) {
        // Add a type check or default value here if needed, e.g., `(value as bool?) ?? false`
        alerts[key] = value as bool;
      });
    }

    return UserSettings(
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      gasAlerts: alerts,
      soundEnabled: json['soundEnabled'] as bool? ?? true,
      vibrationEnabled: json['vibrationEnabled'] as bool? ?? true,
      temperatureUnit: json['temperatureUnit'] as String? ?? 'Celsius',
      dataRetentionDays: json['dataRetentionDays'] as int? ?? 30,
      // --- Changed the fallback value from 5 to 60 ---
      refreshInterval: json['refreshInterval'] as int? ?? 60, // Default to 60 if missing in JSON
      // --- End change ---
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'notificationsEnabled': notificationsEnabled,
      'gasAlerts': gasAlerts,
      'soundEnabled': soundEnabled,
      'vibrationEnabled': vibrationEnabled,
      'temperatureUnit': temperatureUnit,
      'dataRetentionDays': dataRetentionDays,
      'refreshInterval': refreshInterval,
    };
  }

  // copyWith method is correct as is
  UserSettings copyWith({
    bool? notificationsEnabled,
    Map<String, bool>? gasAlerts,
    bool? soundEnabled,
    bool? vibrationEnabled,
    String? temperatureUnit,
    int? dataRetentionDays,
    int? refreshInterval,
  }) {
    return UserSettings(
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      gasAlerts: gasAlerts ?? this.gasAlerts,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      temperatureUnit: temperatureUnit ?? this.temperatureUnit,
      dataRetentionDays: dataRetentionDays ?? this.dataRetentionDays,
      refreshInterval: refreshInterval ?? this.refreshInterval,
    );
  }
}