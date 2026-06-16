import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import '../services/ble_service.dart';

class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({super.key});

  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulse;
  late Animation<double> _scale;

  String _contactName = '';
  String _contactPhone = '';
  String? _location;
  bool _loadingLoc = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))
      ..repeat(reverse: true);
    _scale = Tween(begin: 0.92, end: 1.08)
        .animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut));

    HapticFeedback.heavyImpact();
    _loadContact();
    _getLocation();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _loadContact() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _contactName = p.getString('emergency_name') ?? 'Contacto de emergencia';
      _contactPhone = p.getString('emergency_phone') ?? '';
    });
  }

  Future<void> _getLocation() async {
    setState(() => _loadingLoc = true);
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (!mounted) return;
      setState(() {
        _location = '${pos.latitude.toStringAsFixed(6)}, ${pos.longitude.toStringAsFixed(6)}';
        _loadingLoc = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _location = 'Ubicación no disponible';
        _loadingLoc = false;
      });
    }
  }

  Future<void> _call() async {
    if (_contactPhone.isEmpty) {
      _snack('Sin contacto configurado. Ve a Configuración.');
      return;
    }
    final uri = Uri.parse('tel:$_contactPhone');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _whatsapp() async {
    if (_contactPhone.isEmpty) { _snack('Sin número configurado'); return; }
    final phone = _contactPhone.replaceAll(RegExp(r'[^\d+]'), '');
    final msg = Uri.encodeComponent(
      '🆘 *EMERGENCIA* 🆘\n\n'
      'Necesito ayuda urgente.\n'
      '📍 Ubicación: https://maps.google.com/?q=$_location\n'
      'Coordenadas: $_location',
    );
    final uri = Uri.parse('https://wa.me/$phone?text=$msg');
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _sms() async {
    if (_contactPhone.isEmpty) { _snack('Sin número configurado'); return; }
    final msg = Uri.encodeComponent(
      'EMERGENCIA: Necesito ayuda. Ubicación: https://maps.google.com/?q=$_location',
    );
    final uri = Uri.parse('sms:$_contactPhone?body=$msg');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.orange.shade800),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ble = context.read<BleService>();

    return Scaffold(
      backgroundColor: const Color(0xFF7B0000),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Pulsing icon
              ScaleTransition(
                scale: _scale,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.red.withOpacity(0.3),
                    border: Border.all(color: Colors.redAccent, width: 3),
                  ),
                  child: const Icon(Icons.emergency, size: 70, color: Colors.white),
                ),
              ),

              const SizedBox(height: 24),
              const Text(
                '¡EMERGENCIA!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _contactName.isNotEmpty ? 'Contacto: $_contactName' : 'Sin contacto configurado',
                style: const TextStyle(color: Colors.white70, fontSize: 18),
              ),
              const SizedBox(height: 8),
              _loadingLoc
                  ? const CircularProgressIndicator(color: Colors.white54, strokeWidth: 2)
                  : Text(
                      _location ?? '',
                      style: const TextStyle(color: Colors.white54, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),

              const SizedBox(height: 36),

              // CALL
              _BigButton(
                label: 'LLAMAR AHORA',
                icon: Icons.call,
                color: Colors.green.shade600,
                onPressed: _call,
                fontSize: 22,
              ),
              const SizedBox(height: 14),

              // WhatsApp
              _BigButton(
                label: 'Enviar por WhatsApp',
                icon: Icons.chat,
                color: const Color(0xFF25D366),
                onPressed: _whatsapp,
              ),
              const SizedBox(height: 10),

              // SMS
              _BigButton(
                label: 'Enviar por SMS',
                icon: Icons.sms,
                color: Colors.blueGrey.shade600,
                onPressed: _sms,
              ),

              const SizedBox(height: 28),

              TextButton(
                onPressed: () {
                  ble.sendCommand('EMERGENCIA:OK');
                  Navigator.of(context).pop();
                },
                child: const Text(
                  'Cerrar alerta',
                  style: TextStyle(color: Colors.white38, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;
  final double fontSize;

  const _BigButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
    this.fontSize = 18,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 58,
        child: ElevatedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 26),
          label: Text(label, style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.bold)),
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      );
}
