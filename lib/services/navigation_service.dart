import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/route_instruction.dart';

class NavigationService extends ChangeNotifier {
  List<RouteInstruction> instructions = [];
  List<LatLng> routePoints = [];
  int currentIndex = 0;
  bool isNavigating = false;
  RouteInstruction? currentInstruction;
  String? error;

  StreamSubscription<Position>? _posSub;

  Future<List<RouteInstruction>> getRoute({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
  }) async {
    error = null;
    try {
      // OSRM public API — gratis, sin API key
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/foot'
        '/$originLng,$originLat;$destLng,$destLat'
        '?steps=true&geometries=geojson&overview=full',
      );

      final res = await http.get(uri, headers: {
        'User-Agent': 'HapticNav/1.0',
      }).timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) throw Exception('Error red: ${res.statusCode}');

      final data = json.decode(res.body) as Map<String, dynamic>;
      if (data['code'] != 'Ok') throw Exception('OSRM: ${data['code']}');

      // Polyline completa de la ruta
      final coords = data['routes'][0]['geometry']['coordinates'] as List;
      routePoints = coords
          .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
          .toList();

      // Instrucciones paso a paso
      final steps = data['routes'][0]['legs'][0]['steps'] as List;
      instructions = steps.map((step) {
        final maneuver = step['maneuver'] as Map;
        final loc = maneuver['location'] as List;
        final type = (maneuver['type'] ?? '') as String;
        final modifier = (maneuver['modifier'] ?? '') as String;
        final name = (step['name'] ?? '') as String;
        final distance = ((step['distance'] as num?) ?? 0).toInt();

        return RouteInstruction(
          bleCommand: _maneuverToCommand(type, modifier),
          description: _buildDescription(type, modifier, name),
          distanceMeters: distance,
          latitude: (loc[1] as num).toDouble(),
          longitude: (loc[0] as num).toDouble(),
        );
      }).toList();

      if (instructions.isNotEmpty) {
        final last = instructions.last;
        instructions.add(RouteInstruction(
          bleCommand: 'NAV:LLEGADA',
          description: '¡Has llegado a tu destino!',
          distanceMeters: 0,
          latitude: last.latitude,
          longitude: last.longitude,
        ));
      }

      currentIndex = 0;
      currentInstruction = instructions.isNotEmpty ? instructions[0] : null;
      notifyListeners();
      return instructions;
    } catch (e) {
      error = e.toString();
      notifyListeners();
      return [];
    }
  }

  void startNavigation(
    Stream<Position> posStream,
    void Function(String command) onCommand,
  ) {
    isNavigating = true;
    currentIndex = 0;
    if (instructions.isNotEmpty) {
      currentInstruction = instructions[0];
      onCommand(instructions[0].bleCommand);
    }
    notifyListeners();
    _posSub = posStream.listen((pos) => _onPosition(pos, onCommand));
  }

  void _onPosition(Position pos, void Function(String) onCommand) {
    if (!isNavigating || instructions.isEmpty || currentIndex >= instructions.length) return;

    final wp = instructions[currentIndex];
    final dist = Geolocator.distanceBetween(
      pos.latitude, pos.longitude, wp.latitude, wp.longitude,
    );

    if (dist < 20) {
      if (wp.bleCommand == 'NAV:LLEGADA') {
        onCommand('NAV:LLEGADA');
        stopNavigation();
        return;
      }
      currentIndex++;
      if (currentIndex < instructions.length) {
        currentInstruction = instructions[currentIndex];
        onCommand(currentInstruction!.bleCommand);
        notifyListeners();
      }
    }
  }

  void stopNavigation() {
    isNavigating = false;
    _posSub?.cancel();
    _posSub = null;
    currentIndex = 0;
    currentInstruction = null;
    instructions = [];
    routePoints = [];
    notifyListeners();
  }

  String _maneuverToCommand(String type, String modifier) {
    if (type == 'arrive') return 'NAV:LLEGADA';
    if (modifier.contains('left')) return 'NAV:IZQ';
    if (modifier.contains('right')) return 'NAV:DER';
    return 'NAV:RECTO';
  }

  String _buildDescription(String type, String modifier, String name) {
    if (type == 'arrive') return '¡Has llegado!';
    if (type == 'depart') return 'Comienza a caminar${name.isNotEmpty ? ' por $name' : ''}';

    String dir = modifier.contains('left')
        ? 'izquierda'
        : modifier.contains('right')
            ? 'derecha'
            : 'adelante';

    String action = type == 'turn'
        ? 'Gira a la $dir'
        : type == 'fork'
            ? 'En el cruce, ve a la $dir'
            : type == 'roundabout'
                ? 'En la rotonda, toma a la $dir'
                : 'Continúa $dir';

    if (name.isNotEmpty) action += ' por $name';
    return action;
  }

  @override
  void dispose() {
    _posSub?.cancel();
    super.dispose();
  }
}
