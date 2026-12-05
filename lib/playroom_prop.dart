import 'dart:math' as math;

import 'package:flutter/material.dart';

enum RoomPropKind { lamp, plant, chest }

/// Drawn in the room, not on a card. The containing room owns the tap target
/// and its accessible label, so the same artwork can be used in drag previews.
class RoomProp extends StatelessWidget {
  const RoomProp({
    super.key,
    required this.kind,
    this.active = false,
    this.growth = 0,
    this.flower = Colors.white,
    this.selected = false,
  });

  final RoomPropKind kind;
  final bool active, selected;
  final int growth;
  final Color flower;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _RoomPropPainter(kind, active, growth, flower, selected),
        child: const SizedBox.expand(),
      );
}

class _RoomPropPainter extends CustomPainter {
  const _RoomPropPainter(
      this.kind, this.active, this.growth, this.flower, this.selected);

  final RoomPropKind kind;
  final bool active, selected;
  final int growth;
  final Color flower;

  Paint solid(int argb) => Paint()..color = Color(argb);

  Paint shade(Rect rect, List<Color> colors,
          {Alignment begin = Alignment.topLeft,
          Alignment end = Alignment.bottomRight}) =>
      Paint()
        ..shader = LinearGradient(begin: begin, end: end, colors: colors)
            .createShader(rect);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    const footprint = Rect.fromLTWH(5, 81, 90, 18);
    canvas.drawOval(
      footprint,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x75462b40), Color(0x00462b40)],
        ).createShader(footprint),
    );
    if (selected) {
      canvas.drawOval(
        const Rect.fromLTWH(6, 79, 88, 17),
        solid(0xff6b528e)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5,
      );
    }
    switch (kind) {
      case RoomPropKind.lamp:
        _lamp(canvas);
      case RoomPropKind.plant:
        _plant(canvas);
      case RoomPropKind.chest:
        _chest(canvas);
    }
    canvas.restore();
  }

  void _lamp(Canvas c) {
    if (active) {
      const glow = Rect.fromLTWH(1, 5, 98, 88);
      c.drawOval(
        glow,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xddffe580), Color(0x00ffe580)],
          ).createShader(glow),
      );
    }
    const backing = Rect.fromLTWH(19, 78, 62, 14);
    c.drawOval(backing.shift(const Offset(0, 4)), solid(0xff684432));
    c.drawOval(
        backing,
        shade(backing, const [
          Color(0xffe1a972),
          Color(0xff925e3a),
        ]));
    const stand = Rect.fromLTWH(44, 42, 12, 44);
    c.drawRRect(
      RRect.fromRectAndRadius(stand, const Radius.circular(5)),
      shade(stand, const [Color(0xffffd08d), Color(0xff774b31)]),
    );
    final shadePath = Path()
      ..moveTo(31, 14)
      ..quadraticBezierTo(50, 9, 69, 14)
      ..lineTo(84, 51)
      ..quadraticBezierTo(50, 65, 16, 51)
      ..close();
    c.drawPath(
        shadePath,
        shade(
            shadePath.getBounds(),
            active
                ? const [
                    Color(0xfffffbd0),
                    Color(0xffffb754),
                    Color(0xffd68139)
                  ]
                : const [
                    Color(0xffffdca5),
                    Color(0xffdb9466),
                    Color(0xff9d5c51)
                  ]));
    c.drawPath(
      Path()
        ..moveTo(19, 51)
        ..quadraticBezierTo(49, 60, 81, 51),
      solid(active ? 0xfffff9cb : 0xffa75e4d)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    c.drawPath(
      Path()
        ..moveTo(35, 18)
        ..quadraticBezierTo(31, 34, 27, 48),
      solid(0x7afff5de)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  void _plant(Canvas c) {
    final tipY = growth > 0 ? 27.0 : 39.0;
    c.drawPath(
      Path()
        ..moveTo(50, 71)
        ..quadraticBezierTo(47, 51, 52, tipY),
      solid(0xff406650)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );
    void leaf(Offset base, Offset tip, double bulge) {
      final p = Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(tip.dx + bulge, tip.dy - 4, tip.dx, tip.dy)
        ..quadraticBezierTo(tip.dx - bulge, base.dy + 1, base.dx, base.dy)
        ..close();
      c.drawPath(
          p,
          shade(p.getBounds(), const [
            Color(0xffa0d98b),
            Color(0xff5caa66),
            Color(0xff387657),
          ]));
      c.drawLine(base, tip, solid(0x5572a356)..strokeWidth = 1.4);
    }

    leaf(const Offset(49, 56), const Offset(24, 34), 14);
    leaf(const Offset(50, 53), const Offset(75, 30), -14);
    if (growth > 0) leaf(const Offset(51, 44), const Offset(34, 21), 12);
    if (growth >= 2) leaf(const Offset(52, 40), const Offset(67, 17), -10);
    if (growth == 3) {
      const middle = Offset(53, 26);
      final pink = Color.lerp(flower, const Color(0xffffe3b8), .2)!;
      for (var i = 0; i < 6; i++) {
        final angle = i * math.pi / 3;
        final pos = middle + Offset(math.cos(angle), math.sin(angle)) * 11;
        final petal = Rect.fromCircle(center: pos, radius: 8);
        c.drawOval(
            petal,
            shade(petal, [
              pink,
              flower,
              Color.lerp(flower, const Color(0xff82506c), .3)!
            ]));
      }
      c.drawCircle(middle, 6.6, solid(0xffffbe4f));
      c.drawCircle(middle.translate(-1.4, -1.7), 2.2, solid(0xffffe79a));
    }
    final pot = Path()
      ..moveTo(28, 65)
      ..lineTo(34, 87)
      ..quadraticBezierTo(49, 97, 66, 87)
      ..lineTo(73, 65)
      ..close();
    c.drawPath(
        pot,
        shade(pot.getBounds(), const [
          Color(0xffffb892),
          Color(0xffbe6b51),
          Color(0xff964f44),
        ]));
    c.drawOval(const Rect.fromLTWH(24, 59, 52, 13), solid(0xffc17b59));
    c.drawOval(const Rect.fromLTWH(29, 60, 42, 7), solid(0xff694d3e));
    c.drawPath(
      Path()
        ..moveTo(26, 66)
        ..quadraticBezierTo(49, 74, 75, 66),
      solid(0xfff8ad84)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
  }

  void _chest(Canvas c) {
    const face = Rect.fromLTWH(11, 49, 65, 40);
    const inner = Rect.fromLTWH(13, 41, 75, 23);
    final side = Path()
      ..moveTo(73, 52)
      ..lineTo(90, 43)
      ..lineTo(90, 74)
      ..quadraticBezierTo(87, 79, 73, 88)
      ..close();
    c.drawPath(
        side,
        shade(side.getBounds(), const [
          Color(0xff87543e),
          Color(0xff563936),
        ]));
    if (active) {
      final lid = Path()
        ..moveTo(15, 44)
        ..lineTo(10, 19)
        ..quadraticBezierTo(12, 15, 17, 16)
        ..lineTo(82, 13)
        ..lineTo(88, 44)
        ..close();
      c.drawPath(
          lid,
          shade(lid.getBounds(), const [
            Color(0xfff2b682),
            Color(0xff8b533f),
          ]));
      c.drawPath(
        Path()
          ..moveTo(19, 22)
          ..lineTo(78, 19)
          ..lineTo(82, 40)
          ..lineTo(23, 42)
          ..close(),
        solid(0xff82503e),
      );
      c.drawOval(inner, solid(0xff593751));
      c.drawOval(inner.deflate(4), solid(0xffaa789c));
    }
    c.drawRRect(
      RRect.fromRectAndRadius(face, const Radius.circular(8)),
      shade(face, const [Color(0xffd79c6f), Color(0xff995a44)]),
    );
    for (final y in [63.0, 78.0]) {
      c.drawLine(
          Offset(16, y), Offset(71, y + 1), solid(0x685c322c)..strokeWidth = 2);
      c.drawLine(Offset(18, y + 2), Offset(70, y + 3),
          solid(0x70ffd39e)..strokeWidth = 1.2);
    }
    if (!active) {
      final lid = Path()
        ..moveTo(10, 52)
        ..quadraticBezierTo(10, 39, 19, 38)
        ..lineTo(34, 30)
        ..lineTo(82, 31)
        ..quadraticBezierTo(90, 32, 91, 42)
        ..lineTo(75, 55)
        ..lineTo(15, 56)
        ..close();
      c.drawPath(
          lid,
          shade(lid.getBounds(), const [
            Color(0xfff6c391),
            Color(0xffc58762),
            Color(0xff99624e),
          ]));
      c.drawLine(const Offset(17, 48), const Offset(75, 49),
          solid(0xfff7c08a)..strokeWidth = 2);
    }
    const latch = Rect.fromLTWH(37, 52, 15, 16);
    c.drawRRect(
      RRect.fromRectAndRadius(latch, const Radius.circular(4)),
      shade(latch, const [Color(0xffffdc87), Color(0xffb46d32)]),
    );
    c.drawCircle(const Offset(44.5, 59.5), 2, solid(0xff634137));
  }

  @override
  bool shouldRepaint(covariant _RoomPropPainter old) =>
      kind != old.kind ||
      active != old.active ||
      growth != old.growth ||
      flower != old.flower ||
      selected != old.selected;
}
