import 'dart:math' as math;

import 'package:flutter/material.dart';

enum FountainPalette {
  blue('Блакитний', Color(0xffd0f5ff), Color(0xff328dac)),
  pink('Рожевий', Color(0xffffd1e7), Color(0xffc25491)),
  mint('М’ятний', Color(0xffccffe9), Color(0xff338d74));

  const FountainPalette(this.label, this.light, this.water);

  final String label;
  final Color light;
  final Color water;
}

class TownFountainDialog extends StatefulWidget {
  const TownFountainDialog({
    super.key,
    required this.initialPalette,
    required this.onChanged,
    required this.canOpenGames,
  });

  final FountainPalette initialPalette;
  final ValueChanged<FountainPalette> onChanged;
  final bool canOpenGames;

  @override
  State<TownFountainDialog> createState() => _TownFountainDialogState();
}

class _TownFountainDialogState extends State<TownFountainDialog>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );
  late FountainPalette _palette = widget.initialPalette;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _select(FountainPalette palette) {
    setState(() => _palette = palette);
    widget.onChanged(palette);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('⛲ Фонтан бажань'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [const Color(0xfffdf4df), _palette.light],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Center(
            child: CustomPaint(
              key: const ValueKey('fountain-dialog-water'),
              size: const Size(160, 112),
              painter: TownFountainPainter(motion: _motion, palette: _palette),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('Обери колір води.'),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final palette in FountainPalette.values)
              ChoiceChip(
                key: ValueKey('fountain-color-${palette.name}'),
                avatar: CircleAvatar(backgroundColor: palette.water),
                label: Text(palette.label),
                selected: palette == _palette,
                onSelected: (_) => _select(palette),
              ),
          ],
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Повернутися'),
      ),
      if (widget.canOpenGames)
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('До ігор'),
        ),
    ],
  );
}

class TownFountainPainter extends CustomPainter {
  TownFountainPainter({required this.motion, required this.palette})
    : super(repaint: motion);

  final Animation<double> motion;
  final FountainPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 80, size.height / 56);
    final paint = Paint();
    canvas.drawOval(
      const Rect.fromLTWH(1, 35, 78, 21),
      paint..color = const Color(0x4051656f),
    );
    canvas.drawOval(
      const Rect.fromLTWH(3, 31, 74, 23),
      paint..color = const Color(0xff767b9a),
    );
    canvas.drawOval(
      const Rect.fromLTWH(3, 27, 74, 22),
      paint..color = const Color(0xffe8d8de),
    );
    canvas.drawOval(
      const Rect.fromLTWH(8, 30, 64, 15),
      paint..color = palette.water,
    );
    canvas.drawOval(
      const Rect.fromLTWH(16, 34, 48, 8),
      paint..color = palette.light.withValues(alpha: .55),
    );

    const origin = Offset(40, 33);
    final wave = math.sin(motion.value * math.pi * 2);
    for (final side in [-1, 1]) {
      final jet = Path()
        ..moveTo(origin.dx, origin.dy)
        ..quadraticBezierTo(40.0 + side * 12, 8 + wave * 3, 40.0 + side * 24, 36);
      canvas.drawPath(
        jet,
        paint
          ..color = palette.light
          ..strokeWidth = 2.4
          ..style = PaintingStyle.stroke,
      );
      canvas.drawCircle(
        Offset(40.0 + side * 24, 34 + wave * 2),
        2,
        paint
          ..color = palette.light
          ..style = PaintingStyle.fill,
      );
    }
    canvas.drawOval(
      Rect.fromCenter(center: Offset(40, 19 + wave * 2), width: 4, height: 23),
      paint..color = palette.light,
    );
    canvas.drawCircle(Offset(40, 5 + wave * 2), 2, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant TownFountainPainter oldDelegate) =>
      oldDelegate.motion != motion || oldDelegate.palette != palette;
}
