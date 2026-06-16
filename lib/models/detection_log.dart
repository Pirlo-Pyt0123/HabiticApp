class DetectionLog {
  final DateTime timestamp;
  final String className; // Persona, Objeto, Vehículo, Sin obstáculo
  final double confidence; // 0.0 – 1.0
  final bool actionTaken; // true = motor activado

  const DetectionLog({
    required this.timestamp,
    required this.className,
    required this.confidence,
    required this.actionTaken,
  });

  bool get hasObstacle => className != 'Sin obstáculo';

  // Confusion-matrix helpers
  bool get isTruePositive => hasObstacle && actionTaken;
  bool get isFalsePositive => !hasObstacle && actionTaken;
  bool get isFalseNegative => hasObstacle && !actionTaken;
  bool get isTrueNegative => !hasObstacle && !actionTaken;

  String get metricLabel {
    if (isTruePositive) return 'TP';
    if (isFalsePositive) return 'FP';
    if (isFalseNegative) return 'FN';
    return 'TN';
  }

  List<dynamic> toCsvRow() => [
        timestamp.toIso8601String(),
        className,
        (confidence * 100).toStringAsFixed(1),
        actionTaken ? 'Motor activado' : 'Sin acción',
        metricLabel,
      ];

  // Parse BLE notification format: "LOG:Persona:0.92:1"
  factory DetectionLog.fromBleData(String raw) {
    final parts = raw.replaceFirst('LOG:', '').split(':');
    return DetectionLog(
      timestamp: DateTime.now(),
      className: parts.isNotEmpty ? parts[0] : 'Desconocido',
      confidence: parts.length > 1 ? (double.tryParse(parts[1]) ?? 0.0) : 0.0,
      actionTaken: parts.length > 2 ? parts[2].trim() == '1' : false,
    );
  }
}
