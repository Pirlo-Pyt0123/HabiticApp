import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import '../services/ble_service.dart';
import '../services/location_service.dart';
import '../services/navigation_service.dart';
import '../widgets/connection_status.dart';
import '../widgets/direction_indicator.dart';
import 'emergency_screen.dart';
import 'settings_screen.dart';
import 'logs_screen.dart';

class NavigationScreen extends StatefulWidget {
  const NavigationScreen({super.key});

  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> {
  final MapController _mapCtrl = MapController();

  LatLng? _currentPos;
  LatLng? _destPos;
  Direction _direction = Direction.straight;
  int _tab = 0;
  bool _modoNavegacion = true; // true = Navegación (cámara), false = Merodeo (solo ultrasónicos)

  StreamSubscription<Position>? _posSub;
  StreamSubscription<bool>? _emergSub;

  @override
  void initState() {
    super.initState();
    _initLocation();
    _listenEmergency();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _emergSub?.cancel();
    _mapCtrl.dispose();
    super.dispose();
  }

  Future<void> _initLocation() async {
    final loc = context.read<LocationService>();
    final pos = await loc.getCurrentPosition();
    if (pos == null || !mounted) return;
    setState(() => _currentPos = LatLng(pos.latitude, pos.longitude));
    _posSub = loc.getPositionStream().listen((p) {
      if (!mounted) return;
      setState(() => _currentPos = LatLng(p.latitude, p.longitude));
    });
  }

  void _listenEmergency() {
    _emergSub = context.read<BleService>().emergencyStream.listen((v) {
      if (v && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const EmergencyScreen()),
        );
      }
    });
  }

  Future<void> _startNav() async {
    if (_currentPos == null || _destPos == null) {
      _snack('Toca el mapa para seleccionar destino', Colors.orange);
      return;
    }
    final nav = context.read<NavigationService>();
    final ble = context.read<BleService>();
    final loc = context.read<LocationService>();

    _snack('Calculando ruta…', Colors.blueAccent);
    final steps = await nav.getRoute(
      originLat: _currentPos!.latitude,
      originLng: _currentPos!.longitude,
      destLat: _destPos!.latitude,
      destLng: _destPos!.longitude,
    );
    if (!mounted) return;
    if (steps.isEmpty) {
      _snack(nav.error ?? 'No se pudo calcular la ruta', Colors.red);
      return;
    }
    nav.startNavigation(loc.getPositionStream(), (cmd) {
      ble.sendCommand(cmd);
      _applyCommand(cmd);
    });
  }

  void _setModo(bool navegacion) {
    if (_modoNavegacion == navegacion) return;
    setState(() => _modoNavegacion = navegacion);
    context.read<BleService>().sendCommand(navegacion ? 'MODE:NAV' : 'MODE:MEROD');
  }

  void _stopNav() {
    context.read<NavigationService>().stopNavigation();
    context.read<BleService>().sendCommand('NAV:RECTO');
    setState(() {
      _direction = Direction.straight;
      _destPos = null;
    });
  }

  void _applyCommand(String cmd) {
    if (!mounted) return;
    setState(() {
      switch (cmd) {
        case 'NAV:IZQ':     _direction = Direction.left;
        case 'NAV:DER':     _direction = Direction.right;
        case 'NAV:LLEGADA': _direction = Direction.arrived;
        default:            _direction = Direction.straight;
      }
    });
  }

  void _snack(String msg, Color bg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: bg, duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Navegación', 'Configuración', 'Métricas'];
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F3864),
        automaticallyImplyLeading: false,
        title: Text(
          'HápticNav · ${titles[_tab]}',
          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        actions: const [
          Padding(padding: EdgeInsets.only(right: 10), child: ConnectionStatus()),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [_buildMapTab(), const SettingsContent(), const LogsContent()],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        backgroundColor: const Color(0xFF1F3864),
        selectedItemColor: Colors.blueAccent,
        unselectedItemColor: Colors.white38,
        onTap: (i) => setState(() => _tab = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.map_rounded, size: 26), label: 'Navegación'),
          BottomNavigationBarItem(icon: Icon(Icons.settings_rounded, size: 26), label: 'Config.'),
          BottomNavigationBarItem(icon: Icon(Icons.analytics_rounded, size: 26), label: 'Métricas'),
        ],
      ),
    );
  }

  Widget _buildMapTab() {
    final nav = context.watch<NavigationService>();
    final ble = context.watch<BleService>();

    return Column(
      children: [
        Expanded(
          flex: 5,
          child: _currentPos == null
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: Colors.blueAccent),
                      SizedBox(height: 16),
                      Text('Obteniendo ubicación GPS…',
                          style: TextStyle(color: Colors.white54, fontSize: 15)),
                    ],
                  ),
                )
              : FlutterMap(
                  mapController: _mapCtrl,
                  options: MapOptions(
                    initialCenter: _currentPos!,
                    initialZoom: 16,
                    onTap: (_, point) {
                      if (!nav.isNavigating) setState(() => _destPos = point);
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.cintapp',
                    ),
                    if (nav.routePoints.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: nav.routePoints,
                            color: Colors.blueAccent,
                            strokeWidth: 5,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        if (_currentPos != null)
                          Marker(
                            point: _currentPos!,
                            width: 44,
                            height: 44,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.blue,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 3),
                              ),
                              child: const Icon(Icons.person_pin, color: Colors.white, size: 24),
                            ),
                          ),
                        if (_destPos != null)
                          Marker(
                            point: _destPos!,
                            width: 44,
                            height: 44,
                            child: const Icon(Icons.location_pin, color: Colors.red, size: 44),
                          ),
                      ],
                    ),
                  ],
                ),
        ),

        // ── Panel de controles ───────────────────────────────────────
        Container(
          decoration: const BoxDecoration(
            color: Color(0xFF1A1A2E),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            children: [
              Container(
                width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),

              if (!nav.isNavigating) ...[
                Row(
                  children: [
                    Expanded(
                      child: _ModoButton(
                        label: 'Navegación',
                        icon: Icons.camera_alt_rounded,
                        selected: _modoNavegacion,
                        onTap: () => _setModo(true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ModoButton(
                        label: 'Merodeo',
                        icon: Icons.sensors_rounded,
                        selected: !_modoNavegacion,
                        onTap: () => _setModo(false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              if (!nav.isNavigating)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F3864),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _destPos != null ? Icons.location_on : Icons.touch_app,
                        color: _destPos != null ? Colors.greenAccent : Colors.white38,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _destPos != null
                            ? 'Destino seleccionado ✓'
                            : 'Toca el mapa para elegir destino',
                        style: TextStyle(
                          color: _destPos != null ? Colors.greenAccent : Colors.white38,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),

              if (!nav.isNavigating) const SizedBox(height: 14),

              DirectionIndicator(direction: _direction),

              const SizedBox(height: 10),

              if (nav.currentInstruction != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F3864),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    nav.currentInstruction!.description,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    textAlign: TextAlign.center,
                  ),
                ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: nav.isNavigating
                        ? ElevatedButton.icon(
                            onPressed: _stopNav,
                            icon: const Icon(Icons.stop_circle_rounded, size: 24),
                            label: const Text('Detener', style: TextStyle(fontSize: 17)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          )
                        : ElevatedButton.icon(
                            onPressed: _startNav,
                            icon: const Icon(Icons.navigation_rounded, size: 24),
                            label: const Text('Iniciar Navegación',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const EmergencyScreen())),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.emergency_rounded, size: 22),
                        Text('SOS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),

              if (ble.lastReceivedData != null) ...[
                const SizedBox(height: 6),
                Text('BLE: ${ble.lastReceivedData}',
                    style: const TextStyle(color: Colors.white30, fontSize: 11)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ModoButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModoButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF2E5496) : const Color(0xFF1F3864),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? Colors.blueAccent : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 24, color: selected ? Colors.white : Colors.white38),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : Colors.white38,
                fontSize: 13,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
