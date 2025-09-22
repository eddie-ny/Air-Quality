import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/device_provider.dart';
import '../models/device.dart'; // Import Device model

class ConnectionStatusWidget extends StatelessWidget {
  const ConnectionStatusWidget({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<DeviceProvider>(
      builder: (context, provider, child) {
        final device = provider.connectedDevice; // FIX: Access public getter 'connectedDevice'
        Color color;
        String statusText;

        if (device != null && device.connectionStatus == ConnectionStatus.connected) {
          color = Colors.green;
          statusText = 'Connected to ${device.name}';
        } else if (device != null && device.connectionStatus == ConnectionStatus.connecting) {
          color = Colors.orange;
          statusText = 'Connecting to ${device.name}...';
        } else if (device != null && device.connectionStatus == ConnectionStatus.disconnected) {
          color = Colors.grey;
          statusText = 'Disconnected from ${device.name}';
        } else if (device != null && device.connectionStatus == ConnectionStatus.error) {
           color = Colors.red;
           statusText = 'Connection Error with ${device.name}';
        }
        else { // device is null
          color = Colors.grey;
          statusText = 'No Device Connected';
        }

        return Card(
          margin: EdgeInsets.zero,
          color: color.withOpacity(0.1),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                _getStatusIcon(device?.connectionStatus), // Still correct, passes nullable status
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusText, // Uses the dynamically determined statusText
                        style: TextStyle(color: color, fontWeight: FontWeight.bold),
                      ),
                      if (device != null && device.name.isNotEmpty) // Show device name if available
                        Text(
                          device.name,
                          style: Theme.of(context).textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                if (device == null || device.connectionStatus != ConnectionStatus.connected) // Offer connect if not connected
                  TextButton(
                    onPressed: () {
                      Navigator.pushNamed(context, '/devices'); // Navigate to the Device screen
                    },
                    child: const Text('Connect'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
  
  // Helper methods for status display (remain unchanged, as they handle nullable input)
  Widget _getStatusIcon(ConnectionStatus? status) {
    IconData iconData;
    Color iconColor;
    
    if (status == null) {
      iconData = Icons.bluetooth_disabled;
      iconColor = Colors.grey;
    } else {
      switch (status) {
        case ConnectionStatus.connected:
          iconData = Icons.bluetooth_connected;
          iconColor = Colors.green;
          break;
        case ConnectionStatus.connecting:
          iconData = Icons.bluetooth_searching;
          iconColor = Colors.orange;
          break;
        case ConnectionStatus.error:
          iconData = Icons.error_outline;
          iconColor = Colors.red;
          break;
        case ConnectionStatus.disconnected:
        default:
          iconData = Icons.bluetooth_disabled;
          iconColor = Colors.grey;
      }
    }
    
    return Icon(
      iconData,
      color: iconColor,
      size: 20,
    );
  }
  
  String _getStatusText(Device? device) {
    if (device == null) {
      return 'No Device Connected';
    }
    
    switch (device.connectionStatus) {
      case ConnectionStatus.connected:
        return 'Connected';
      case ConnectionStatus.connecting:
        return 'Connecting...';
      case ConnectionStatus.error:
        return 'Connection Error';
      case ConnectionStatus.disconnected:
      default:
        return 'Disconnected';
    }
  }
  
  Color _getStatusColor(ConnectionStatus? status) {
    if (status == null) {
      return Colors.grey;
    }
    
    switch (status) {
      case ConnectionStatus.connected:
        return Colors.green;
      case ConnectionStatus.connecting:
        return Colors.orange;
      case ConnectionStatus.error:
        return Colors.red;
      case ConnectionStatus.disconnected:
      default:
        return Colors.grey;
    }
  }
}