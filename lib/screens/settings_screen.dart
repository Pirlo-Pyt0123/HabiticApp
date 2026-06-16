import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/ble_service.dart';

/// Tab body — no Scaffold; used inside NavigationScreen's IndexedStack.
class SettingsContent extends StatefulWidget {
  const SettingsContent({super.key});

  @override
  State<SettingsContent> createState() => _SettingsContentState();
}

class _SettingsContentState extends State<SettingsContent> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  double _threshold = 80; // cm
  int _vibration = 1; // 0 low · 1 med · 2 high

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _nameCtrl.text = p.getString('emergency_name') ?? '';
      _phoneCtrl.text = p.getString('emergency_phone') ?? '';
      _threshold = p.getDouble('detection_threshold') ?? 80;
      _vibration = p.getInt('vibration_intensity') ?? 1;
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('emergency_name', _nameCtrl.text.trim());
    await p.setString('emergency_phone', _phoneCtrl.text.trim());
    await p.setDouble('detection_threshold', _threshold);
    await p.setInt('vibration_intensity', _vibration);

    // Push config to ESP32
    final ble = context.read<BleService>();
    final vib = ['BAJO', 'MEDIO', 'ALTO'][_vibration];
    await ble.sendCommand('CONFIG:VIB:$vib');
    await ble.sendCommand('CONFIG:DIST:${_threshold.toInt()}');

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✓ Configuración guardada y enviada al cinturón'),
        backgroundColor: Colors.green,
      ),
    );
  }

  InputDecoration _deco(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white24),
        filled: true,
        fillColor: const Color(0xFF0D1B2A),
        border: _border(),
        enabledBorder: _border(),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.blueAccent, width: 2),
        ),
      );

  OutlineInputBorder _border() => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF2E5496)),
      );

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Header('Contacto de Emergencia'),
          _Card([
            _Field(
              label: 'Nombre del contacto',
              child: TextField(
                controller: _nameCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 17),
                decoration: _deco('Ej: Mamá, Dr. García…'),
              ),
            ),
            const SizedBox(height: 16),
            _Field(
              label: 'Número de teléfono',
              child: TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                style: const TextStyle(color: Colors.white, fontSize: 17),
                decoration: _deco('Ej: +5219991234567'),
              ),
            ),
          ]),

          const SizedBox(height: 24),
          _Header('Detección de Obstáculos'),
          _Card([
            _Field(
              label: 'Umbral de distancia: ${_threshold.toInt()} cm',
              child: Slider(
                value: _threshold,
                min: 30,
                max: 150,
                divisions: 12,
                activeColor: const Color(0xFF2E5496),
                inactiveColor: Colors.white24,
                label: '${_threshold.toInt()} cm',
                onChanged: (v) => setState(() => _threshold = v),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('30 cm', style: TextStyle(color: Colors.white38, fontSize: 12)),
                  Text('150 cm', style: TextStyle(color: Colors.white38, fontSize: 12)),
                ],
              ),
            ),
          ]),

          const SizedBox(height: 24),
          _Header('Intensidad de Vibración'),
          _Card([
            Row(
              children: List.generate(3, (i) {
                final labels = ['Baja', 'Media', 'Alta'];
                final sel = _vibration == i;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _vibration = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFF2E5496) : const Color(0xFF1F3864),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: sel ? Colors.blueAccent : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.vibration,
                              size: 28, color: sel ? Colors.white : Colors.white38),
                          const SizedBox(height: 4),
                          Text(
                            labels[i],
                            style: TextStyle(
                              color: sel ? Colors.white : Colors.white38,
                              fontSize: 15,
                              fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ]),

          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 58,
            child: ElevatedButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save_rounded, size: 26),
              label: const Text('Guardar Configuración',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E5496),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

// ── Internal helpers ────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  final String text;
  const _Header(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text,
            style: const TextStyle(
                color: Colors.blueAccent,
                fontSize: 17,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.4)),
      );
}

class _Card extends StatelessWidget {
  final List<Widget> children;
  const _Card(this.children);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1F3864),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );
}

class _Field extends StatelessWidget {
  final String label;
  final Widget child;
  const _Field({required this.label, required this.child});
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          child,
        ],
      );
}
