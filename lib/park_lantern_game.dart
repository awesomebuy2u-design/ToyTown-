import 'package:flutter/material.dart';

enum _Lantern {
  moon('Місяць', Icons.nightlight_round, Color(0xFFDED3FF)),
  leaf('Листок', Icons.eco_rounded, Color(0xFFCEF2D5)),
  sun('Сонце', Icons.wb_sunny_rounded, Color(0xFFFFE6A3));

  const _Lantern(this.label, this.icon, this.light);
  final String label;
  final IconData icon;
  final Color light;
}

class ParkLanternGame extends StatefulWidget {
  const ParkLanternGame({
    super.key,
    required this.pet,
    required this.onComplete,
    required this.returnLabel,
  });

  final Widget pet;
  final VoidCallback onComplete;
  final String returnLabel;

  @override
  State<ParkLanternGame> createState() => _ParkLanternGameState();
}

class _ParkLanternGameState extends State<ParkLanternGame> {
  static const _order = [_Lantern.leaf, _Lantern.sun, _Lantern.moon];
  int _lit = 0;
  bool _tryAgain = false;

  void _light(_Lantern lantern) {
    if (_lit == _order.length || _order.indexOf(lantern) < _lit) return;
    setState(() {
      _tryAgain = lantern != _order[_lit];
      if (!_tryAgain) _lit++;
    });
    if (_lit == _order.length) widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final finished = _lit == _order.length;
    return Scaffold(
      backgroundColor: const Color(0xFF211D3D),
      appBar: AppBar(title: const Text('Ліхтарики парку')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 112,
                    height: 112,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: finished
                          ? const Color(0xFFFFE6A3)
                          : const Color(0xFF3A335E),
                    ),
                    child: widget.pet,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  finished
                      ? 'Стежку освітлено!'
                      : 'Засвіти ліхтарики в порядку підказки.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                      ),
                ),
                if (!finished) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Листок → Сонце → Місяць',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFFFEAB0)),
                  ),
                ],
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    finished
                        ? 'Відкрито касету «Світла стежка».'
                        : _tryAgain
                            ? 'Наступний ліхтарик — ${_order[_lit].label}.'
                            : 'Засвічено: $_lit із ${_order.length}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                const SizedBox(height: 16),
                for (final lantern in _Lantern.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FilledButton.icon(
                      key: ValueKey('park-lantern-${lantern.name}'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF554976),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: lantern.light,
                        disabledForegroundColor: const Color(0xFF302546),
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: _order.indexOf(lantern) < _lit
                          ? null
                          : () => _light(lantern),
                      icon: Icon(lantern.icon),
                      label: Text(lantern.label),
                    ),
                  ),
                if (finished)
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(widget.returnLabel),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
