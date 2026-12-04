import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A low-cost, shaded toy sprite that can sit on a shelf or enter a game.
class DimensionalToy extends StatelessWidget {
  const DimensionalToy({
    super.key,
    required this.icon,
    required this.color,
    this.animated = false,
    this.label,
  });

  final IconData icon;
  final Color color;
  final bool animated;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final sprite = CustomPaint(
      painter: _ToyPainter(icon, color),
      child: const SizedBox.expand(),
    );
    final visual = !animated || MediaQuery.disableAnimationsOf(context)
        ? sprite
        : TweenAnimationBuilder<double>(
            key: ValueKey(icon),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 560),
            child: sprite,
            builder: (context, phase, child) {
              final bounce = math.sin(math.pi * phase);
              return Transform.translate(
                offset: Offset(0, -6 * bounce),
                child: Transform.rotate(angle: -.11 * bounce, child: child),
              );
            },
          );
    return label == null
        ? ExcludeSemantics(child: visual)
        : Semantics(image: true, label: label, child: visual);
  }
}

class _ToyPainter extends CustomPainter {
  const _ToyPainter(this.icon, this.color);

  final IconData icon;
  final Color color;

  Color _light(Color color, double amount) =>
      Color.lerp(color, const Color(0xfffff4e7), amount)!;
  Color _shade(Color color, double amount) =>
      Color.lerp(color, const Color(0xff272638), amount)!;

  void _oval(Canvas canvas, Rect rect, Color color) {
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.36, -.5),
          radius: .93,
          colors: [_light(color, .63), color, _shade(color, .58)],
          stops: const [0, .54, 1],
        ).createShader(rect),
    );
  }

  void _solid(Canvas canvas, Rect rect, Color color, double radius) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_light(color, .46), color, _shade(color, .55)],
          stops: const [0, .48, 1],
        ).createShader(rect),
    );
  }

  void _polygon(Canvas canvas, List<Offset> nodes, Color color) {
    final path = Path()..addPolygon(nodes, true);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final side = size.shortestSide;
    canvas
      ..save()
      ..translate((size.width - side) / 2, (size.height - side) / 2)
      ..scale(side / 100);
    const shadow = Rect.fromLTWH(11, 77, 78, 19);
    canvas.drawOval(
      shadow,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x99452441), Color(0x00452441)],
        ).createShader(shadow),
    );

    if (icon == Icons.cruelty_free_rounded ||
        icon == Icons.pets_rounded ||
        icon == Icons.cruelty_free ||
        icon == Icons.pets) {
      _animal(
        canvas,
        rabbit:
            icon == Icons.cruelty_free_rounded || icon == Icons.cruelty_free,
      );
    } else if (icon == Icons.directions_car_rounded ||
        icon == Icons.directions_car_filled_rounded ||
        icon == Icons.directions_car ||
        icon == Icons.directions_car_filled) {
      _car(canvas);
    } else if (icon == Icons.train_rounded || icon == Icons.train) {
      _train(canvas);
    } else if (icon == Icons.sports_baseball_rounded ||
        icon == Icons.sports_baseball ||
        icon == Icons.sports_soccer_rounded ||
        icon == Icons.sports_soccer ||
        icon == Icons.sports_basketball_rounded ||
        icon == Icons.sports_basketball ||
        icon == Icons.sports_volleyball_rounded) {
      _ball(canvas);
    } else if (icon == Icons.piano_rounded || icon == Icons.piano) {
      _piano(canvas);
    } else if (icon == Icons.music_note_rounded || icon == Icons.music_note) {
      _guitar(canvas);
    } else {
      _figureBlock(canvas);
    }
    canvas.restore();
  }

  void _animal(Canvas c, {required bool rabbit}) {
    final darker = _shade(color, .22);
    final soft = _light(color, .62);
    if (rabbit) {
      _oval(c, const Rect.fromLTWH(25, 5, 17, 38), darker);
      _oval(c, const Rect.fromLTWH(56, 7, 16, 36), color);
      _oval(c, const Rect.fromLTWH(29, 10, 7, 24), const Color(0xffd996a2));
      _oval(c, const Rect.fromLTWH(61, 12, 6, 23), const Color(0xffd996a2));
    } else {
      _oval(c, const Rect.fromLTWH(20, 25, 22, 23), darker);
      _oval(c, const Rect.fromLTWH(60, 23, 21, 23), darker);
      _oval(c, const Rect.fromLTWH(25, 30, 10, 12), soft);
      _oval(c, const Rect.fromLTWH(67, 28, 9, 12), soft);
    }
    _oval(c, const Rect.fromLTWH(26, 52, 48, 33), darker);
    _oval(c, const Rect.fromLTWH(20, 68, 26, 16), color);
    _oval(c, const Rect.fromLTWH(55, 69, 27, 16), color);
    _oval(c, const Rect.fromLTWH(25, 29, 52, 39), color);
    _oval(c, const Rect.fromLTWH(39, 49, 26, 17), soft);
    final face = Paint()..color = const Color(0xff3c2c3b);
    c.drawOval(const Rect.fromLTWH(36, 43, 6, 8), face);
    c.drawOval(const Rect.fromLTWH(59, 43, 6, 8), face);
    c.drawOval(const Rect.fromLTWH(47, 51, 9, 6), face);
    final smile = Path()
      ..moveTo(45, 59)
      ..quadraticBezierTo(51, 65, 58, 58);
    c.drawPath(
      smile,
      face
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
    c.drawCircle(const Offset(38, 45), 1.1, Paint()..color = Colors.white);
    c.drawCircle(const Offset(61, 45), 1.1, Paint()..color = Colors.white);
  }

  void _wheel(Canvas c, double x, double y) {
    _oval(
      c,
      Rect.fromCircle(center: Offset(x, y), radius: 10),
      const Color(0xff373348),
    );
    _oval(
      c,
      Rect.fromCircle(center: Offset(x - 1, y - 1), radius: 5),
      const Color(0xffc0c5da),
    );
  }

  void _car(Canvas c) {
    final roof = _light(color, .29);
    _solid(c, const Rect.fromLTWH(8, 46, 80, 28), color, 8);
    _polygon(c, const [
      Offset(16, 48),
      Offset(33, 29),
      Offset(65, 29),
      Offset(80, 48),
    ], roof);
    _polygon(c, const [
      Offset(22, 46),
      Offset(36, 33),
      Offset(52, 33),
      Offset(52, 46),
    ], const Color(0xffc8e5ea));
    _polygon(c, const [
      Offset(55, 33),
      Offset(64, 33),
      Offset(74, 46),
      Offset(55, 46),
    ], const Color(0xff81a5bc));
    _polygon(c, const [
      Offset(78, 45),
      Offset(91, 50),
      Offset(92, 68),
      Offset(85, 74),
    ], _shade(color, .39));
    _solid(c, const Rect.fromLTWH(79, 52, 12, 9), const Color(0xfff5d781), 3);
    _solid(c, const Rect.fromLTWH(9, 56, 7, 6), const Color(0xfff3ad8f), 2);
    _wheel(c, 29, 73);
    _wheel(c, 70, 73);
  }

  void _train(Canvas c) {
    _solid(c, const Rect.fromLTWH(13, 59, 75, 14), _shade(color, .3), 4);
    _solid(c, const Rect.fromLTWH(18, 28, 30, 35), color, 4);
    _solid(c, const Rect.fromLTWH(14, 24, 37, 8), const Color(0xffebba6c), 3);
    _solid(c, const Rect.fromLTWH(25, 35, 16, 16), const Color(0xffd9f0e7), 3);
    _solid(c, const Rect.fromLTWH(44, 44, 35, 19), _light(color, .22), 5);
    _oval(c, const Rect.fromLTWH(70, 43, 15, 20), _shade(color, .22));
    _solid(c, const Rect.fromLTWH(61, 32, 8, 14), _shade(color, .23), 2);
    _solid(c, const Rect.fromLTWH(59, 29, 12, 5), const Color(0xffebba6c), 2);
    _wheel(c, 26, 74);
    _wheel(c, 52, 74);
    _wheel(c, 74, 74);
  }

  void _ball(Canvas c) {
    const rect = Rect.fromLTWH(21, 18, 58, 64);
    _oval(c, rect, color);
    c.save();
    c.clipPath(Path()..addOval(rect));
    final stripe = Path()
      ..moveTo(20, 40)
      ..cubicTo(40, 59, 56, 53, 81, 37)
      ..lineTo(81, 47)
      ..cubicTo(56, 68, 40, 70, 20, 53)
      ..close();
    c.drawPath(
      stripe,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xffe1a96f),
            const Color(0xffffdf95),
            _shade(color, .32),
          ],
        ).createShader(rect),
    );
    c.drawOval(
      const Rect.fromLTWH(34, 26, 14, 8),
      Paint()..color = const Color(0x8affffff),
    );
    c.restore();
  }

  void _piano(Canvas c) {
    _solid(c, const Rect.fromLTWH(16, 29, 68, 46), color, 7);
    _polygon(c, const [
      Offset(17, 34),
      Offset(27, 23),
      Offset(84, 23),
      Offset(83, 34),
    ], _light(color, .43));
    _solid(c, const Rect.fromLTWH(20, 47, 59, 20), const Color(0xfff2dfc9), 3);
    for (var i = 0; i < 8; i++) {
      _solid(
        c,
        Rect.fromLTWH(23 + i * 6.7, 48, 5.6, 15),
        const Color(0xfffff6e2),
        1.5,
      );
      if (i < 7 && i != 2 && i != 5) {
        _solid(
          c,
          Rect.fromLTWH(27 + i * 6.7, 47, 3.6, 9),
          const Color(0xff40364a),
          1,
        );
      }
    }
    _solid(c, const Rect.fromLTWH(21, 70, 10, 11), _shade(color, .3), 2);
    _solid(c, const Rect.fromLTWH(70, 70, 10, 11), _shade(color, .3), 2);
  }

  void _guitar(Canvas c) {
    c.save();
    c.translate(50, 53);
    c.rotate(.37);
    c.translate(-50, -53);
    _solid(c, const Rect.fromLTWH(46, 15, 11, 48), _shade(color, .15), 4);
    _solid(c, const Rect.fromLTWH(44, 12, 15, 14), _light(color, .23), 3);
    _oval(c, const Rect.fromLTWH(35, 44, 34, 29), color);
    _oval(c, const Rect.fromLTWH(29, 55, 46, 33), color);
    _oval(c, const Rect.fromLTWH(43, 57, 18, 17), _shade(color, .64));
    final strings = Paint()
      ..color = const Color(0xfff2daba)
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      c.drawLine(Offset(49.0 + 2 * i, 23), Offset(49.0 + 2 * i, 77), strings);
    }
    c.restore();
  }

  void _figureBlock(Canvas c) {
    _polygon(c, const [
      Offset(23, 31),
      Offset(36, 20),
      Offset(79, 20),
      Offset(70, 32),
    ], _light(color, .51));
    _polygon(c, const [
      Offset(69, 31),
      Offset(79, 20),
      Offset(79, 65),
      Offset(69, 79),
    ], _shade(color, .36));
    _solid(c, const Rect.fromLTWH(20, 30, 51, 49), color, 6);
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: 29,
          color: const Color(0xffffefcf),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(c, Offset(46 - painter.width / 2, 54 - painter.height / 2));
    painter.dispose();
  }

  @override
  bool shouldRepaint(covariant _ToyPainter oldDelegate) =>
      oldDelegate.icon != icon || oldDelegate.color != color;
}
