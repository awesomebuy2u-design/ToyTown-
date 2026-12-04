import 'dart:math' as math;
import 'package:flutter/material.dart';

enum _Pack {
  ocean('Підводний світ', 'Мушлі, корали й сонячні відблиски',
      Icons.water_rounded),
  forest('Казковий ліс', 'Ліхтарики, папороть і м’який зелений килим',
      Icons.forest_rounded);

  const _Pack(this.title, this.subtitle, this.icon);
  final String title, subtitle;
  final IconData icon;
}

/// This catalog is only mounted by the established guardian portal.
/// It previews artwork; it cannot start a purchase or unlock paid assets.
class DecorPacksScreen extends StatefulWidget {
  const DecorPacksScreen({super.key, required this.close});
  final VoidCallback close;

  @override
  State<DecorPacksScreen> createState() => _DecorPacksScreenState();
}

class _DecorPacksScreenState extends State<DecorPacksScreen> {
  _Pack pack = _Pack.ocean;
  bool lights = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            leading: BackButton(onPressed: widget.close),
            title: const Text('Набори декору')),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: ListView(padding: const EdgeInsets.all(18), children: [
            const Text(
                'Безплатну тему «Космос» уже можна вибрати в ігровій кімнаті. Нижче можна переглянути дві майбутні теми.'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final candidate in _Pack.values)
                ChoiceChip(
                  key: ValueKey('decor-preview-${candidate.name}'),
                  avatar: Icon(candidate.icon, size: 19),
                  label: Text(candidate.title),
                  selected: pack == candidate,
                  onSelected: (_) => setState(() => pack = candidate),
                ),
            ]),
            const SizedBox(height: 12),
            Semantics(
                image: true,
                label: 'Прев’ю: ${pack.title}',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: AspectRatio(
                      aspectRatio: 1.35,
                      child: CustomPaint(painter: _PreviewArt(pack, lights))),
                )),
            const SizedBox(height: 12),
            Text(pack.title, style: Theme.of(context).textTheme.titleLarge),
            Text(pack.subtitle),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const ValueKey('decor-preview-lights'),
              title: const Text('Вечірнє світло'),
              secondary: const Icon(Icons.nightlight_outlined),
              value: lights,
              onChanged: (value) => setState(() => lights = value),
            ),
            const SizedBox(height: 8),
            const Text(
                'Це лише перегляд. Оплата й покупки ще не підключені. Звичайна гра залишається безплатною.'),
          ]),
        ))),
      );
}

class _PreviewArt extends CustomPainter {
  const _PreviewArt(this.pack, this.lights);
  final _Pack pack;
  final bool lights;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 320, size.height / 237);
    final p = Paint();
    final ocean = pack == _Pack.ocean;
    final top = ocean
        ? (lights ? const Color(0xff152849) : const Color(0xffbbf0ee))
        : (lights ? const Color(0xff263449) : const Color(0xffd7ecbc));
    final bottom = ocean
        ? (lights ? const Color(0xff306398) : const Color(0xff64b5c5))
        : (lights ? const Color(0xff41665f) : const Color(0xff8cb989));
    const wall = Rect.fromLTWH(0, 0, 320, 170);
    canvas.drawRect(
        wall,
        p
          ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [top, bottom]).createShader(wall));
    p.shader = null;
    canvas.drawRect(const Rect.fromLTWH(0, 166, 320, 71),
        p..color = ocean ? const Color(0xff9cbaa9) : const Color(0xffccb284));
    for (int i = 0; i < 7; i++) {
      canvas.drawLine(
          Offset(25.0 + i * 44, 166),
          Offset((i - 1) * 65.0, 237),
          p
            ..color = const Color(0x42676252)
            ..strokeWidth = 2);
    }
    final rug = const Rect.fromLTWH(58, 180, 208, 48);
    canvas.drawOval(
        rug.shift(const Offset(2, 4)), p..color = const Color(0x44665361));
    canvas.drawOval(rug,
        p..color = ocean ? const Color(0xff537e9b) : const Color(0xff579077));
    canvas.drawOval(rug.deflate(5),
        p..color = ocean ? const Color(0xff92c1cb) : const Color(0xffa9c998));

    final nook = RRect.fromRectAndRadius(
        const Rect.fromLTWH(102, 28, 114, 118), const Radius.circular(53));
    canvas.drawShadow(
        Path()..addRRect(nook), const Color(0xff445758), 5, false);
    canvas.drawRRect(nook, p..color = const Color(0xffffe6bc));
    canvas.save();
    canvas.clipRRect(nook.deflate(7));
    canvas.drawColor(
        ocean
            ? (lights ? const Color(0xff193e60) : const Color(0xff83d7da))
            : (lights ? const Color(0xff365562) : const Color(0xffb5d99b)),
        BlendMode.srcOver);
    canvas.drawCircle(const Offset(166, 62), 15,
        p..color = lights ? const Color(0xffffe9ac) : const Color(0xfffff4ca));
    for (int i = 0; i < 6; i++) {
      final x = 99.0 + i * 24;
      final y = 104 + math.sin(i * 1.7) * 9;
      canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: 46, height: 72),
          p
            ..color = i.isEven
                ? bottom
                : (ocean ? const Color(0xff548aa9) : const Color(0xff65966c)));
    }
    canvas.restore();

    for (final (x, sign) in const [(40.0, -1.0), (270.0, 1.0)]) {
      if (ocean) {
        for (int j = 0; j < 5; j++) {
          final y = 96.0 + j * 13;
          final start = Offset(x + sign * j * 2, y);
          canvas.drawCircle(start, 5.0 + (j % 2),
              p..color = const Color(0xffe9f7ec).withValues(alpha: .60));
          canvas.drawCircle(
              start.translate(-2, -2), 1.3, p..color = Colors.white);
        }
      } else {
        for (int j = 0; j < 5; j++) {
          final x2 = x + sign * (j.isEven ? 7 : -7);
          final y2 = 102.0 + j * 10;
          canvas.save();
          canvas.translate(x2, y2);
          canvas.rotate((j.isEven ? .75 : -.7) * sign);
          canvas.drawOval(
              const Rect.fromLTWH(-13, -6, 26, 12),
              p
                ..color = j.isEven
                    ? const Color(0xff649675)
                    : const Color(0xffabc988));
          canvas.restore();
        }
      }
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x - 17, 150, 34, 27), const Radius.circular(8)),
          p..color = ocean ? const Color(0xffead4ac) : const Color(0xffa06765));
      canvas.drawOval(Rect.fromLTWH(x - 16, 146, 32, 8),
          p..color = const Color(0xffffe6bb));
    }
    if (lights) {
      for (final x in [44.0, 273.0]) {
        final center = Offset(x, 65);
        canvas.drawCircle(
            center,
            33,
            p
              ..shader = const RadialGradient(
                      colors: [Color(0xffffdd87), Color(0x00ffdd87)])
                  .createShader(Rect.fromCircle(center: center, radius: 33)));
        p.shader = null;
        canvas.drawCircle(center, 6, p..color = const Color(0xffffecae));
      }
    }
  }

  @override
  bool shouldRepaint(_PreviewArt old) =>
      old.pack != pack || old.lights != lights;
}
