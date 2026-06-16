import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/ble_service.dart';

class ConnectionStatus extends StatelessWidget {
  const ConnectionStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final ble = context.watch<BleService>();
    final connected = ble.isConnected;
    final color = connected ? Colors.greenAccent : Colors.redAccent;
    final bgColor = connected ? Colors.green.shade900 : Colors.red.shade900;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: bgColor.withOpacity(0.8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            connected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 6),
          Text(
            connected ? 'Conectado' : 'Sin conexión',
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (connected && ble.connectedDevice != null) ...[
            const SizedBox(width: 4),
            Text(
              '· ${ble.connectedDevice!.platformName}',
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
