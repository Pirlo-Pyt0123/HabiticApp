import 'dart:io';
import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import '../models/detection_log.dart';
import '../services/ble_service.dart';
import '../widgets/metrics_panel.dart';

/// Tab body — no Scaffold; used inside NavigationScreen's IndexedStack.
class LogsContent extends StatefulWidget {
  const LogsContent({super.key});

  @override
  State<LogsContent> createState() => _LogsContentState();
}

class _LogsContentState extends State<LogsContent> {
  final List<DetectionLog> _logs = [];

  @override
  void initState() {
    super.initState();
    // Listen for incoming BLE detection logs
    context.read<BleService>().logStream.listen((log) {
      if (mounted) setState(() => _logs.insert(0, log));
    });
  }

  Future<void> _export() async {
    if (_logs.isEmpty) {
      _snack('Sin datos para exportar', Colors.orange);
      return;
    }
    final rows = [
      ['Timestamp', 'Clase', 'Confianza(%)', 'Acción', 'Resultado'],
      ..._logs.map((l) => l.toCsvRow()),
    ];
    final csv = const ListToCsvConverter().convert(rows);
    final dir = await getApplicationDocumentsDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/hapticnav_logs_$ts.csv');
    await file.writeAsString(csv);
    if (!mounted) return;
    _snack('CSV guardado:\n${file.path}', Colors.green, seconds: 6);
  }

  void _confirmClear() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1F3864),
        title: const Text('Limpiar registros', style: TextStyle(color: Colors.white)),
        content: const Text(
          '¿Eliminar todos los registros de esta sesión?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() => _logs.clear());
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  void _snack(String msg, Color bg, {int seconds = 3}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: bg,
      duration: Duration(seconds: seconds),
    ));
  }

  Color _classColor(String cls) {
    switch (cls) {
      case 'Persona':
        return Colors.blueAccent;
      case 'Vehículo':
        return Colors.redAccent;
      case 'Objeto':
        return Colors.orangeAccent;
      default:
        return Colors.greenAccent;
    }
  }

  Color _metricColor(String label) {
    switch (label) {
      case 'TP':
        return Colors.green;
      case 'FP':
        return Colors.orange;
      case 'FN':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Toolbar ──────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Text(
                '${_logs.length} registro(s)',
                style: const TextStyle(color: Colors.white54, fontSize: 14),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                tooltip: 'Limpiar',
                onPressed: _confirmClear,
              ),
              ElevatedButton.icon(
                onPressed: _export,
                icon: const Icon(Icons.file_download, size: 18),
                label: const Text('Exportar CSV'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E5496),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),

        // ── Metrics panel ─────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: MetricsPanel(logs: _logs),
        ),

        // ── Log list ─────────────────────────────────────────────
        Expanded(
          child: _logs.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.data_array, size: 64, color: Colors.white12),
                      SizedBox(height: 14),
                      Text(
                        'Sin datos todavía\n'
                        'El ESP32-CAM enviará clasificaciones\n'
                        'al detectar obstáculos',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white30, fontSize: 15, height: 1.6),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  itemCount: _logs.length,
                  itemBuilder: (ctx, i) {
                    final log = _logs[i];
                    final cc = _classColor(log.className);
                    final mc = _metricColor(log.metricLabel);

                    return Card(
                      color: const Color(0xFF1A1A2E),
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(color: cc.withOpacity(0.25)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            // Colour bar
                            Container(
                              width: 5,
                              height: 54,
                              decoration: BoxDecoration(
                                color: cc,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 12),

                            // Main info
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(log.className,
                                          style: TextStyle(
                                              color: cc,
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold)),
                                      const Spacer(),
                                      _MetricBadge(log.metricLabel, mc),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Text(
                                        '${(log.confidence * 100).toStringAsFixed(1)}% confianza',
                                        style:
                                            const TextStyle(color: Colors.white60, fontSize: 12),
                                      ),
                                      const Spacer(),
                                      Text(
                                        log.actionTaken ? '⚡ Motor ON' : '○ Sin acción',
                                        style: TextStyle(
                                          color: log.actionTaken
                                              ? Colors.amberAccent
                                              : Colors.white30,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '${log.timestamp.hour.toString().padLeft(2, '0')}:'
                                    '${log.timestamp.minute.toString().padLeft(2, '0')}:'
                                    '${log.timestamp.second.toString().padLeft(2, '0')}',
                                    style: const TextStyle(color: Colors.white30, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),

                            // Mini confidence bar
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 36,
                              child: Column(
                                children: [
                                  Text('${(log.confidence * 100).toInt()}%',
                                      style: TextStyle(
                                          color: cc,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 3),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(3),
                                    child: LinearProgressIndicator(
                                      value: log.confidence,
                                      backgroundColor: Colors.white10,
                                      color: cc,
                                      minHeight: 6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _MetricBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _MetricBadge(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withOpacity(0.6)),
        ),
        child: Text(label,
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
      );
}
