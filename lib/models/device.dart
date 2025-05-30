class Device {
  final String id;
  final String name;
  final String macAddress;
  final DeviceType type;
  final ConnectionStatus connectionStatus;
  final DateTime? lastConnected; // Made nullable

  Device({
    required this.id,
    required this.name,
    required this.macAddress,
    required this.type,
    required this.connectionStatus,
    this.lastConnected, // Now optional
  });

  factory Device.fromJson(Map<String, dynamic> json) {
    return Device(
      id: json['id'] ?? '',
      name: json['name'] ?? 'Unknown Device',
      macAddress: json['macAddress'] ?? '',
      type: DeviceType.values.firstWhere(
        (e) => e.toString() == 'DeviceType.${json['type']}',
        orElse: () => DeviceType.esp32,
      ),
      connectionStatus: ConnectionStatus.values.firstWhere(
        (e) => e.toString() == 'ConnectionStatus.${json['connectionStatus']}',
        orElse: () => ConnectionStatus.disconnected,
      ),
      lastConnected: json['lastConnected'] != null
          ? DateTime.tryParse(json['lastConnected'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'macAddress': macAddress,
      'type': type.toString().split('.').last,
      'connectionStatus': connectionStatus.toString().split('.').last,
      'lastConnected': lastConnected?.toIso8601String(),
    };
  }
}

enum DeviceType {
  esp32,
  esp8266,
  other,
}

enum ConnectionStatus {
  connected,
  disconnected,
  connecting,
  error,
}
