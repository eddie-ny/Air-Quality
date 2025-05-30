import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/device_provider.dart';
import '../models/device.dart';

class ConnectionStatusWidget extends StatelessWidget {
  const ConnectionStatusWidget({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<DeviceProvider>(
      builder: (context, provider, child) {
        final device = provider.connectedDevice;
        
        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: _getStatusColor(device?.connectionStatus).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _getStatusColor(device?.connectionStatus).withOpacity(0.3),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              _getStatusIcon(device?.connectionStatus),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _getStatusText(device),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _getStatusColor(device?.connectionStatus),
                      ),
                    ),
                    if (device != null)
                      Text(
                        device.name,
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              if (device == null)
                TextButton(
                  onPressed: () {
                    Navigator.pushNamed(context, '/devices');
                  },
                  child: const Text('Connect'),
                ),
            ],
          ),
        );
      },
    );
  }
  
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