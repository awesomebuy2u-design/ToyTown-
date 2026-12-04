import 'dart:math' as math;
import 'package:flutter/material.dart';

enum DecorPack {
  ocean(
    'Підводний світ',
    'Мушлі, корали й сонячні відблиски',
    Icons.water_rounded,
  ),
  forest(
    'Казковий ліс',
    'Ліхтарики, папороть і м’який зелений килим',
    Icons.forest_rounded,
  );

  const DecorPack(this.title, this.subtitle, this.icon);
  final String title, subtitle;
  final IconData icon;
}

class DecorRoomPainter extends CustomPainter {
  const DecorRoomPainter(this.pack, this.lights);
  final DecorPack pack;
  final bool lights;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 320, size.height / 237);
    final p = Paint();
    final ocean = pack == DecorPack.ocean;
    final top = ocean
        ? (lights ? const Color(0xff152849) : const Color(0xffbbf0ee))
        : (lights ? const Color(0xff263449) : const Color(0xffd7ecbc));
    final bottom = ocean
        ? (lights ? const Color(0xff306398) : const Color(0xff64b5c5))
        : (lights ? const Color(0xff41665f) : const Color(0xff8cb989));
    const wall = Rect.fromLTWH(0, 0, 320, 128);
    canvas.drawRect(
      wall,
      p
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [top, bottom],
        ).createShader(wall),
    );
    p.shader = null;
    canvas.drawRect(
      const Rect.fromLTWH(0, 125, 320, 112),
      p
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: ocean
              ? (lights
                    ? const [Color(0xff456786), Color(0xff7995ad)]
                    : const [Color(0xff9cbaa9), Color(0xffc4d9b9)])
              : (lights
                    ? const [Color(0xff555466), Color(0xff8d7b80)]
                    : const [Color(0xffb99967), Color(0xffe4c998)]),
        ).createShader(const Rect.fromLTWH(0, 125, 320, 112)),
    );
    p.shader = null;
    for (int i = 0; i < 7; i++) {
      canvas.drawLine(
        Offset(25.0 + i * 44, 125),
        Offset((i - 1) * 65.0, 237),
        p
          ..color = const Color(0x42676252)
          ..strokeWidth = 2,
      );
    }
    final rug = const Rect.fromLTWH(58, 149, 208, 76);
    canvas.drawOval(
      rug.shift(const Offset(2, 4)),
      p..color = const Color(0x44665361),
    );
    canvas.drawOval(
      rug,
      p..color = ocean ? const Color(0xff537e9b) : const Color(0xff579077),
    );
    canvas.drawOval(
      rug.deflate(5),
      p..color = ocean ? const Color(0xff92c1cb) : const Color(0xffa9c998),
    );

    final nook = RRect.fromRectAndRadius(
      const Rect.fromLTWH(102, 18, 114, 91),
      const Radius.circular(53),
    );
    canvas.drawShadow(
      Path()..addRRect(nook),
      const Color(0xff445758),
      5,
      false,
    );
    canvas.drawRRect(nook, p..color = const Color(0xffffe6bc));
    canvas.save();
    canvas.clipRRect(nook.deflate(7));
    canvas.drawColor(
      ocean
          ? (lights ? const Color(0xff193e60) : const Color(0xff83d7da))
          : (lights ? const Color(0xff365562) : const Color(0xffb5d99b)),
      BlendMode.srcOver,
    );
    canvas.drawCircle(
      const Offset(166, 48),
      15,
      p..color = lights ? const Color(0xffffe9ac) : const Color(0xfffff4ca),
    );
    for (int i = 0; i < 6; i++) {
      final x = 99.0 + i * 24;
      final y = 78 + math.sin(i * 1.7) * 9;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 46, height: 72),
        p
          ..color = i.isEven
              ? bottom
              : (ocean ? const Color(0xff548aa9) : const Color(0xff65966c)),
      );
    }
    canvas.restore();

    for (final (x, sign) in const [(40.0, -1.0), (270.0, 1.0)]) {
      if (ocean) {
        for (int j = 0; j < 5; j++) {
          final y = 62.0 + j * 11;
          final start = Offset(x + sign * j * 2, y);
          canvas.drawCircle(
            start,
            5.0 + (j % 2),
            p..color = const Color(0xffe9f7ec).withValues(alpha: .60),
          );
          canvas.drawCircle(
            start.translate(-2, -2),
            1.3,
            p..color = Colors.white,
          );
        }
      } else {
        for (int j = 0; j < 5; j++) {
          final x2 = x + sign * (j.isEven ? 7 : -7);
          final y2 = 65.0 + j * 10;
          canvas.save();
          canvas.translate(x2, y2);
          canvas.rotate((j.isEven ? .75 : -.7) * sign);
          canvas.drawOval(
            const Rect.fromLTWH(-13, -6, 26, 12),
            p
              ..color = j.isEven
                  ? const Color(0xff649675)
                  : const Color(0xffabc988),
          );
          canvas.restore();
        }
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 17, 104, 34, 27),
          const Radius.circular(8),
        ),
        p..color = ocean ? const Color(0xffead4ac) : const Color(0xffa06765),
      );
      canvas.drawOval(
        Rect.fromLTWH(x - 16, 100, 32, 8),
        p..color = const Color(0xffffe6bb),
      );
    }
    if (lights) {
      for (final x in [44.0, 273.0]) {
        final center = Offset(x, 41);
        canvas.drawCircle(
          center,
          33,
          p
            ..shader = const RadialGradient(
              colors: [Color(0xffffdd87), Color(0x00ffdd87)],
            ).createShader(Rect.fromCircle(center: center, radius: 33)),
        );
        p.shader = null;
        canvas.drawCircle(center, 6, p..color = const Color(0xffffecae));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(DecorRoomPainter old) =>
      old.pack != pack || old.lights != lights;
}
