import 'package:flutter/material.dart';
import '../models/detection_log.dart';

class MetricsPanel extends StatelessWidget {
  final List<DetectionLog> logs;
  const MetricsPanel({super.key, required this.logs});

  Map<String, double> _compute() {
    if (logs.isEmpty) {
      return {'precision': 0, 'recall': 0, 'f1': 0, 'accuracy': 0, 'tp': 0, 'fp': 0, 'fn': 0, 'tn': 0};
    }
    int tp = 0, fp = 0, fn = 0, tn = 0;
    for (final l in logs) {
      if (l.isTruePositive) tp++;
      else if (l.isFalsePositive) fp++;
      else if (l.isFalseNegative) fn++;
      else tn++;
    }
    final p = (tp + fp) > 0 ? tp / (tp + fp) : 0.0;
    final r = (tp + fn) > 0 ? tp / (tp + fn) : 0.0;
    final f1 = (p + r) > 0 ? 2 * p * r / (p + r) : 0.0;
    final acc = (tp + tn) / logs.length;
    return {'precision': p, 'recall': r, 'f1': f1, 'accuracy': acc, 'tp': tp.toDouble(), 'fp': fp.toDouble(), 'fn': fn.toDouble(), 'tn': tn.toDouble()};
  }

  @override
  Widget build(BuildContext context) {
    final m = _compute();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1F3864),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Métricas de Rendimiento',
            style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _Chip('Precisión', m['precision']!, Colors.blueAccent),
              const SizedBox(width: 6),
              _Chip('Recall', m['recall']!, Colors.greenAccent),
              const SizedBox(width: 6),
              _Chip('F1-Score', m['f1']!, Colors.amberAccent),
              const SizedBox(width: 6),
              _Chip('Exactitud', m['accuracy']!, Colors.purpleAccent),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _Badge('TP', m['tp']!.toInt(), Colors.green),
              _Badge('FP', m['fp']!.toInt(), Colors.orange),
              _Badge('FN', m['fn']!.toInt(), Colors.red),
              _Badge('TN', m['tn']!.toInt(), Colors.grey),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _Chip(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withOpacity(0.35)),
          ),
          child: Column(
            children: [
              Text(
                '${(value * 100).toStringAsFixed(1)}%',
                style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.bold),
              ),
              Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10)),
            ],
          ),
        ),
      );
}

class _Badge extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  const _Badge(this.label, this.count, this.color);

  @override
  Widget build(BuildContext context) => Column(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color.withOpacity(0.2),
            child: Text('$count', style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13)),
          ),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
        ],
      );
}
