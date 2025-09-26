// lib/components/device_card.dart
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class DeviceCard extends StatelessWidget {
  final BluetoothDevice device;
  final bool isConnected; // Status of BLE connection
  final bool isSelectedActive; // Whether this is the active device
  final bool showProvisionButton; // Flag to show a provision button
  final ValueChanged<BluetoothDevice> onConnect; // Callback for connect / set active
  final ValueChanged<BluetoothDevice> onDisconnect; // Callback for disconnect
  final VoidCallback? onProvision; // Callback for provisioning

  const DeviceCard({
    Key? key,
    required this.device,
    required this.isConnected,
    this.isSelectedActive = false,
    this.showProvisionButton = false,
    required this.onConnect,
    required this.onDisconnect,
    this.onProvision,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Color cardColor = Colors.white;
    Color textColor = Colors.black;
    Widget statusIndicator;
    List<Widget> actionButtons = [];

    // Connection status handling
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
    } else {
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

    // Add "Set Active" button if not selected active and not provisioning
    if (!isSelectedActive && !showProvisionButton) {
      actionButtons.add(
        OutlinedButton(
          onPressed: () => onConnect(device),
          child: const Text('Set Active'),
        ),
      );
    }

    // Add "Provision Device" button if flagged
    if (showProvisionButton && onProvision != null) {
      actionButtons.add(
        ElevatedButton(
          onPressed: onProvision,
          style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).primaryColor),
          child: const Text('Provision Device'),
        ),
      );
    }

    return Card(
      elevation: isSelectedActive ? 4 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isSelectedActive
            ? BorderSide(color: Theme.of(context).primaryColor, width: 2)
            : BorderSide(color: Colors.grey.withOpacity(0.2)),
      ),
      color: cardColor,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Device name + active checkmark
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    device.platformName.isNotEmpty
                        ? device.platformName
                        : 'Unknown Device',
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
              'ID: ${device.remoteId.str}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            statusIndicator,
            const SizedBox(height: 16),
            Wrap(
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
