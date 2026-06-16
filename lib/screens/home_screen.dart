import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:geolocator/geolocator.dart';
import '../services/ble_service.dart';
import '../widgets/connection_status.dart';
import 'navigation_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _debugStatus = '';

  @override
  void initState() {
    super.initState();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
  }

  Future<void> _scan() async {
    setState(() => _debugStatus = '1. Activando BT...');

    try {
      await FlutterBluePlus.turnOn();
      setState(() => _debugStatus = '2. turnOn OK');
    } catch (e) {
      setState(() => _debugStatus = '2. turnOn error: $e');
    }

    try {
      final cur = await FlutterBluePlus.adapterState.first;
      setState(() => _debugStatus = '3. Estado: $cur');
      if (cur != BluetoothAdapterState.on) {
        setState(() => _debugStatus = '3b. Esperando ON...');
        await FlutterBluePlus.adapterState
            .firstWhere((s) => s == BluetoothAdapterState.on)
            .timeout(const Duration(seconds: 20));
        setState(() => _debugStatus = '3c. BT ON!');
      }
    } catch (e) {
      setState(() => _debugStatus = '3. adapterState error: $e');
    }

    // Android requires location services ON for BLE scan
    final locEnabled = await Geolocator.isLocationServiceEnabled();
    setState(() => _debugStatus = '4. GPS activo: $locEnabled');
    if (!locEnabled) {
      await Geolocator.openLocationSettings();
      await Future.delayed(const Duration(seconds: 3));
    }

    if (!mounted) return;
    setState(() => _debugStatus = '5. Iniciando scan...');

    final ble = context.read<BleService>();
    try {
      await ble.startScan();
      setState(() => _debugStatus = '6. Scan terminado. Encontrados: ${ble.scanResults.length}');
    } catch (e) {
      setState(() => _debugStatus = '6. ERROR SCAN: $e');
      if (!mounted) return;
      _showError('Error: $e');
    }
  }

  Future<void> _connect(ScanResult result) async {
    final ble = context.read<BleService>();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          color: Color(0xFF1F3864),
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Colors.blueAccent),
                SizedBox(height: 16),
                Text('Conectando…', style: TextStyle(color: Colors.white, fontSize: 16)),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      await ble.connectToDevice(result.device);
      if (!mounted) return;
      Navigator.of(context).pop();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const NavigationScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      _showError('No se pudo conectar: $e');
    }
  }

  void _showError(String msg) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1F3864),
        title: const Text('Error BLE', style: TextStyle(color: Colors.redAccent)),
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK', style: TextStyle(color: Colors.blueAccent)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ble = context.watch<BleService>();

    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 40, 24, 32),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF1F3864), Color(0xFF2E5496)],
                ),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.accessibility_new, size: 52, color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'HápticNav',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Cinturón Háptico de Orientación',
                    style: TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                  const SizedBox(height: 20),
                  const ConnectionStatus(),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Debug status
            if (_debugStatus.isNotEmpty)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.yellowAccent.withValues(alpha: 0.5)),
                ),
                child: Text(
                  _debugStatus,
                  style: const TextStyle(color: Colors.yellowAccent, fontSize: 13, fontFamily: 'monospace'),
                ),
              ),

            const SizedBox(height: 12),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton.icon(
                  onPressed: ble.isScanning ? null : _scan,
                  icon: ble.isScanning
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : const Icon(Icons.bluetooth_searching, size: 28),
                  label: Text(
                    ble.isScanning ? 'Buscando dispositivos…' : 'Buscar Cinturón BLE',
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E5496),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFF2E5496).withValues(alpha: 0.6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            if (ble.scanResults.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    const Icon(Icons.devices, color: Colors.white38, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      '${ble.scanResults.length} dispositivo(s) encontrado(s)',
                      style: const TextStyle(color: Colors.white54, fontSize: 15),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 8),

            Expanded(
              child: ble.scanResults.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.bluetooth, size: 64, color: Colors.white12),
                          const SizedBox(height: 16),
                          const Text(
                            'Presiona "Buscar Cinturón BLE"\npara encontrar dispositivos cercanos',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white38, fontSize: 16, height: 1.6),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: ble.scanResults.length,
                      itemBuilder: (ctx, i) {
                        final r = ble.scanResults[i];
                        final name = r.device.platformName.isNotEmpty
                            ? r.device.platformName
                            : 'Dispositivo desconocido';
                        return Card(
                          color: const Color(0xFF1F3864),
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(color: Color(0xFF2E5496), width: 0.5),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                            leading: Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: Colors.blueAccent.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.bluetooth, color: Colors.blueAccent, size: 26),
                            ),
                            title: Text(
                              name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              'RSSI: ${r.rssi} dBm  ·  ${r.device.remoteId}',
                              style: const TextStyle(color: Colors.white54, fontSize: 12),
                            ),
                            trailing: ElevatedButton(
                              onPressed: () => _connect(r),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade700,
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Conectar', style: TextStyle(fontSize: 15, color: Colors.white)),
                            ),
                          ),
                        );
                      },
                    ),
            ),

            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const NavigationScreen()),
                ),
                icon: const Icon(Icons.science_outlined, color: Colors.white30, size: 18),
                label: const Text(
                  'Modo demostración (sin BLE)',
                  style: TextStyle(color: Colors.white30, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
