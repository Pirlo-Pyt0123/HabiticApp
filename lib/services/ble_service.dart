import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../models/detection_log.dart';

class BleService extends ChangeNotifier {
  static const String serviceUuid = '4fafc201-1fb5-459e-8fcc-c5c9c331914b';
  static const String charUuid = 'beb5483e-36e1-4688-b7f5-ea07361b26a8';

  List<ScanResult> scanResults = [];
  BluetoothDevice? connectedDevice;
  BluetoothCharacteristic? _writeChar;

  bool isConnected = false;
  bool isScanning = false;
  String? lastReceivedData;

  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _notifySub;

  // Downstream event streams
  final _logController = StreamController<DetectionLog>.broadcast();
  Stream<DetectionLog> get logStream => _logController.stream;

  final _emergencyController = StreamController<bool>.broadcast();
  Stream<bool> get emergencyStream => _emergencyController.stream;

  // ──────────────────────────────────────────────────────────────
  // Scanning
  // ──────────────────────────────────────────────────────────────

  Future<void> startScan() async {
    if (isScanning) return;

    scanResults.clear();
    isScanning = true;
    notifyListeners();

    try {
      _scanSub = FlutterBluePlus.scanResults.listen((results) {
        scanResults = results;
        notifyListeners();
      });

      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 12),
        androidUsesFineLocation: true,
      );

      // startScan returns immediately — wait for scan to actually finish
      await FlutterBluePlus.isScanning
          .where((scanning) => scanning == false)
          .first
          .timeout(const Duration(seconds: 15));
    } finally {
      await _stopScan();
    }
  }

  Future<void> _stopScan() async {
    await _scanSub?.cancel();
    _scanSub = null;
    await FlutterBluePlus.stopScan();
    isScanning = false;
    notifyListeners();
  }

  // ──────────────────────────────────────────────────────────────
  // Connection
  // ──────────────────────────────────────────────────────────────

  Future<void> connectToDevice(BluetoothDevice device) async {
    await device.connect(timeout: const Duration(seconds: 15));
    connectedDevice = device;

    _connSub = device.connectionState.listen((state) {
      isConnected = state == BluetoothConnectionState.connected;
      if (!isConnected) {
        connectedDevice = null;
        _writeChar = null;
      }
      notifyListeners();
    });

    await _discoverServices(device);
  }

  Future<void> _discoverServices(BluetoothDevice device) async {
    final services = await device.discoverServices();
    for (final svc in services) {
      if (svc.uuid.toString().toLowerCase() == serviceUuid) {
        for (final ch in svc.characteristics) {
          if (ch.uuid.toString().toLowerCase() == charUuid) {
            _writeChar = ch;
            await _subscribeNotifications(ch);
            isConnected = true;
            notifyListeners();
            return;
          }
        }
      }
    }
    // Connected to device but characteristic not found — still mark connected
    isConnected = true;
    notifyListeners();
  }

  Future<void> _subscribeNotifications(BluetoothCharacteristic ch) async {
    try {
      await ch.setNotifyValue(true);
      _notifySub = ch.onValueReceived.listen((data) {
        final msg = utf8.decode(data, allowMalformed: true).trim();
        lastReceivedData = msg;
        notifyListeners();

        if (msg.startsWith('EMERGENCIA')) {
          _emergencyController.add(true);
        } else if (msg.startsWith('LOG:')) {
          try {
            _logController.add(DetectionLog.fromBleData(msg));
          } catch (_) {}
        }
      });
    } catch (e) {
      debugPrint('BLE notify error: $e');
    }
  }

  // ──────────────────────────────────────────────────────────────
  // Command sending
  // ──────────────────────────────────────────────────────────────

  Future<void> sendCommand(String command) async {
    if (_writeChar == null || !isConnected) return;
    try {
      await _writeChar!.write(utf8.encode(command), withoutResponse: false);
      debugPrint('BLE → $command');
    } catch (e) {
      debugPrint('BLE write error: $e');
    }
  }

  // ──────────────────────────────────────────────────────────────
  // Disconnect / cleanup
  // ──────────────────────────────────────────────────────────────

  Future<void> disconnect() async {
    await connectedDevice?.disconnect();
    await _connSub?.cancel();
    await _notifySub?.cancel();
    connectedDevice = null;
    _writeChar = null;
    isConnected = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    _connSub?.cancel();
    _notifySub?.cancel();
    _logController.close();
    _emergencyController.close();
    super.dispose();
  }
}
