// lib/components/device_card.dart
import 'package:flutter/material.dart';
import '../models/device.dart'; // Import your Device model

class DeviceCard extends StatelessWidget {
  final Device device;
  final bool isConnected; // Status of BLE connection (active, live)
  final bool isSelectedActive; // NEW: Whether this is the user's currently selected device for data
  final bool showProvisionButton; // NEW: Flag to show a provision button
  final ValueChanged<Device> onConnect; // Callback when user tries to connect/set active
  final ValueChanged<Device> onDisconnect; // Callback when user tries to disconnect
  final VoidCallback? onProvision; // NEW: Callback for provisioning a new device

  const DeviceCard({
    Key? key,
    required this.device,
    required this.isConnected,
    this.isSelectedActive = false, // Default to false
    this.showProvisionButton = false, // Default to false
    required this.onConnect,
    required this.onDisconnect,
    this.onProvision, // Optional callback
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Color cardColor = Colors.white;
    Color textColor = Colors.black;
    Widget statusIndicator;
    List<Widget> actionButtons = [];

    // Determine card styling based on connection and active status
    if (isConnected) {
      cardColor = Colors.green.withOpacity(0.1);
      textColor = Colors.green.shade800;
      statusIndicator = Row(
        children: [
          const Icon(Icons.bluetooth_connected, size: 20, color: Colors.green),
          const SizedBox(width: 4),
          Text('BLE Connected', style: TextStyle(color: textColor, fontSize: 12)),
        ],
      );
      actionButtons.add(
        ElevatedButton(
          onPressed: () => onDisconnect(device),
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade400),
          child: const Text('Disconnect'),
        ),
      );
    } else if (device.connectionStatus == ConnectionStatus.connecting) {
      cardColor = Colors.orange.withOpacity(0.1);
      textColor = Colors.orange.shade800;
      statusIndicator = Row(
        children: [
          const Icon(Icons.bluetooth_searching, size: 20, color: Colors.orange),
          const SizedBox(width: 4),
          Text('Connecting...', style: TextStyle(color: textColor, fontSize: 12)),
        ],
      );
      // No action button here, as it's connecting
    } else if (device.connectionStatus == ConnectionStatus.error) {
      cardColor = Colors.red.withOpacity(0.1);
      textColor = Colors.red.shade800;
      statusIndicator = Row(
        children: [
          const Icon(Icons.error_outline, size: 20, color: Colors.red),
          const SizedBox(width: 4),
          Text('Error', style: TextStyle(color: textColor, fontSize: 12)),
        ],
      );
      actionButtons.add(
        OutlinedButton(
          onPressed: () => onConnect(device), // Try connect again
          child: const Text('Retry Connect'),
        ),
      );
    } else { // Disconnected
      cardColor = Colors.grey.withOpacity(0.1);
      textColor = Colors.grey.shade800;
      statusIndicator = Row(
        children: [
          const Icon(Icons.bluetooth_disabled, size: 20, color: Colors.grey),
          const SizedBox(width: 4),
          Text('Disconnected', style: TextStyle(color: textColor, fontSize: 12)),
        ],
      );
      actionButtons.add(
        OutlinedButton(
          onPressed: () => onConnect(device),
          child: const Text('Connect'),
        ),
      );
    }

    // Add Select Active button if not already active and not provisioned (linked devices only)
    // The logic here decides if a "Set Active" button should appear alongside "Connect"
    if (!isSelectedActive && !showProvisionButton) { 
      actionButtons.add(
        OutlinedButton(
          onPressed: () => onConnect(device), // Reuse onConnect to mean "set active"
          child: const Text('Set Active'),
        ),
      );
    }

    // Add Provision button if flagged
    if (showProvisionButton && onProvision != null) {
      actionButtons.add(
        ElevatedButton(
          onPressed: onProvision,
          child: const Text('Provision Device'),
          style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).primaryColor),
        ),
      );
    }

    return Card(
      elevation: isSelectedActive ? 4 : 1, // Elevate if selected active
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isSelectedActive
            ? BorderSide(color: Theme.of(context).primaryColor, width: 2) // Highlight active device
            : BorderSide(color: Colors.grey.withOpacity(0.2)),
      ),
      color: cardColor,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    device.name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isSelectedActive)
                  Icon(Icons.check_circle, color: Theme.of(context).primaryColor),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'ID: ${device.id}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
            ),
            Text(
              'MAC: ${device.macAddress}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            statusIndicator,
            const SizedBox(height: 16),
            Wrap( // Use Wrap for buttons to flow nicely
              spacing: 8.0,
              runSpacing: 8.0,
              children: actionButtons,
            ),
          ],
        ),
      ),
    );
  }
}