// lib/models/device.dart
import 'package:flutter_blue_plus/flutter_blue_plus.dart'; // Needed for DeviceIdentifier
import 'package:cloud_firestore/cloud_firestore.dart'; // NEW: For Timestamp

enum ConnectionStatus {
  connected,
  disconnected,
  connecting,
  error,
}

enum DeviceType {
  esp32,
  esp8266,
  other,
}

class Device {
  final String id;
  final String name;
  final String macAddress; // BLE remoteId string
  final DeviceType type;
  final ConnectionStatus connectionStatus;
  final DateTime? lastConnected; // Made nullable

  const Device({
    required this.id,
    required this.name,
    required this.macAddress,
    required this.type,
    this.connectionStatus = ConnectionStatus.disconnected, // Default value
    this.lastConnected, // Now optional
  });

  // Factory constructor for deserialization from JSON (e.g., Firestore)
  factory Device.fromJson(Map<String, dynamic> json) {
    // Helper to parse DateTime from various sources
    DateTime? _parseDateTime(dynamic dt) {
      if (dt is String) {
        return DateTime.tryParse(dt);
      } else if (dt is int) { // Common for millisecondsSinceEpoch
        return DateTime.fromMillisecondsSinceEpoch(dt);
      } else if (dt is Timestamp) { // Firestore's Timestamp object
        return dt.toDate();
      }
      return null;
    }

    return Device(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Unknown Device',
      macAddress: json['macAddress'] as String? ?? '',
      type: DeviceType.values.firstWhere(
        (e) => e.toString().split('.').last == json['type'], // Correct way to parse enum string
        orElse: () => DeviceType.esp32,
      ),
      connectionStatus: ConnectionStatus.values.firstWhere(
        (e) => e.toString().split('.').last == json['connectionStatus'], // Correct way to parse enum string
        orElse: () => ConnectionStatus.disconnected,
      ),
      lastConnected: _parseDateTime(json['lastConnected']),
    );
  }

  // Method for serialization to JSON (e.g., for Firestore)
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'macAddress': macAddress,
      'type': type.toString().split('.').last, // Store enum as string
      'connectionStatus': connectionStatus.toString().split('.').last, // Store enum as string
      'lastConnected': lastConnected?.toIso8601String(), // Store DateTime as ISO8601 string
    };
  }

  // copyWith method to create a new Device instance with modified properties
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