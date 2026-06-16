import 'dart:math';
import 'package:flutter/material.dart';

enum Direction { left, right, straight, arrived }

class DirectionIndicator extends StatefulWidget {
  final Direction direction;
  const DirectionIndicator({super.key, required this.direction});

  @override
  State<DirectionIndicator> createState() => _DirectionIndicatorState();
}

class _DirectionIndicatorState extends State<DirectionIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
    _scale = Tween(begin: 0.88, end: 1.12).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double get _angle {
    switch (widget.direction) {
      case Direction.left:
        return -pi / 2;
      case Direction.right:
        return pi / 2;
      default:
        return 0;
    }
  }

  IconData get _icon =>
      widget.direction == Direction.arrived ? Icons.flag_rounded : Icons.arrow_upward_rounded;

  Color get _color {
    switch (widget.direction) {
      case Direction.left:
      case Direction.right:
        return Colors.amber;
      case Direction.arrived:
        return Colors.greenAccent;
      default:
        return Colors.blueAccent;
    }
  }

  String get _label {
    switch (widget.direction) {
      case Direction.left:
        return 'IZQUIERDA';
      case Direction.right:
        return 'DERECHA';
      case Direction.arrived:
        return '¡LLEGASTE!';
      default:
        return 'RECTO';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ScaleTransition(
          scale: _scale,
          child: Transform.rotate(
            angle: _angle,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _color.withOpacity(0.15),
                border: Border.all(color: _color, width: 2),
              ),
              child: Icon(_icon, size: 48, color: _color),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _label,
          style: TextStyle(
            color: _color,
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
      ],
    );
  }
}
