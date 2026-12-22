import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A small local-only creative area unlocked by completing the three core quests.
class SecretGardenScreen extends StatefulWidget {
  const SecretGardenScreen({super.key});
  @override
  State<SecretGardenScreen> createState() => _SecretGardenScreenState();
}

class _SecretGardenScreenState extends State<SecretGardenScreen> {
  static const _key = 'toytown.secretGarden.planted.v1';
  final Set<int> planted = <int>{};
  bool ready = false;
  SharedPreferences? preferences;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_key) ?? const <String>[];
      if (!mounted) return;
      preferences = prefs;
      setState(() {
        planted.addAll(saved.map(int.tryParse).whereType<int>().where((i) => i >= 0 && i < 3));
        ready = true;
      });
    } catch (_) {
      if (mounted) setState(() => ready = true);
    }
  }

  Future<void> _plant(int index) async {
    if (!ready || !planted.add(index)) return;
    setState(() {});
    try {
      await preferences?.setStringList(_key, planted.map((i) => '$i').toList()..sort());
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Квітка залишиться тут, поки відкрита гра. Не вдалося зберегти її на пристрої.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF0F8E9),
    appBar: AppBar(title: const Text('🌷 Таємний сад')),
    body: SafeArea(child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Тут росте особливий куточок ToyTown. Торкнися грядки, щоб посадити квітку.',
          style: TextStyle(fontSize: 16)),
        const SizedBox(height: 18),
        Card(color: const Color(0xFFDDF0D0), child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(children: [
            const Text('🌳  🦋  🌼  🐝  🌿', style: TextStyle(fontSize: 30)),
            const SizedBox(height: 12),
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(width: double.infinity, child: OutlinedButton.icon(
                  key: ValueKey('secret-garden-bed-$i'),
                  onPressed: !ready || planted.contains(i) ? null : () => _plant(i),
                  icon: Icon(planted.contains(i) ? Icons.local_florist_rounded : Icons.grass_rounded),
                  label: Text(planted.contains(i) ? 'Квітка росте 🌸' : 'Посадити квітку ${i + 1}'),
                )),
              ),
            Text('Квітів посаджено: ${planted.length} із 3',
              key: const ValueKey('secret-garden-progress'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
            if (planted.length == 3)
              const Padding(padding: EdgeInsets.only(top: 12),
                child: Text('✨ Сад розквіт! Дякуємо, що дбаєш про містечко.',
                  textAlign: TextAlign.center)),
          ]),
        )),
      ],
    )),
  );
}
