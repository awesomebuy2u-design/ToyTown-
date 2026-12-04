import 'dart:math' as math;
import 'package:flutter/material.dart';

class TownTrail extends StatelessWidget {
  const TownTrail({
    super.key,
    required this.openShop,
    required this.openFair,
    required this.openGames,
  });
  final VoidCallback openShop, openFair, openGames;

  @override
  Widget build(BuildContext context) {
    final destinations = [
      (
        'shop',
        'Моя крамничка',
        const Color(0xfff7c2a7),
        const Color(0xff813f3e),
        openShop,
      ),
      (
        'fair',
        'Ярмарок',
        const Color(0xff9ee0c7),
        const Color(0xff245f55),
        openFair,
      ),
      (
        'games',
        'Ігри',
        const Color(0xffcbb5f0),
        const Color(0xff513987),
        openGames,
      ),
    ];
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Куди підемо?',
          style: text.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xff29384a),
          ),
        ),
        const SizedBox(height: 4),
        Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _TrailPainter()),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (kind, label, color, ink, go) in destinations)
                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(24),
                      child: InkWell(
                        key: ValueKey(
                          kind == 'games'
                              ? 'world-open-games'
                              : 'home-trail-$kind',
                        ),
                        borderRadius: BorderRadius.circular(24),
                        onTap: go,
                        child: Container(
                          color: Colors.transparent,
                          padding: const EdgeInsets.fromLTRB(2, 5, 2, 8),
                          child: Column(
                            children: [
                              SizedBox.square(
                                dimension: 66,
                                child: CustomPaint(
                                  painter: _StickerPainter(kind, color, ink),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                label,
                                textAlign: TextAlign.center,
                                style: text.labelLarge?.copyWith(
                                  color: ink,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class TownHomeLink extends StatelessWidget {
  const TownHomeLink({
    super.key,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.tint,
    required this.onTap,
  });
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Material(
      color: const Color(0xfffffdf8),
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        visualDensity: VisualDensity.compact,
        contentPadding: const EdgeInsets.fromLTRB(10, 3, 8, 3),
        leading: CircleAvatar(
          radius: 19,
          backgroundColor: tint,
          foregroundColor: const Color(0xff343552),
          child: Icon(icon, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: const Icon(Icons.chevron_right_rounded, size: 22),
        onTap: onTap,
      ),
    ),
  );
}

class _TrailPainter extends CustomPainter {
  const _TrailPainter();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0xffd8cbae)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(s.width * .18, 37)
      ..cubicTo(s.width * .39, 65, s.width * .62, 5, s.width * .83, 37);
    for (final metric in path.computeMetrics()) {
      for (double i = 0; i < metric.length; i += 9) {
        c.drawPath(metric.extractPath(i, math.min(i + 3, metric.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(_TrailPainter oldDelegate) => false;
}

class _StickerPainter extends CustomPainter {
  const _StickerPainter(this.kind, this.fill, this.ink);
  final String kind;
  final Color fill, ink;

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 66, size.height / 66);
    final p = Paint();
    final shape = Path()
      ..moveTo(7, 28)
      ..cubicTo(9, 10, 25, 1, 42, 6)
      ..cubicTo(59, 9, 66, 26, 62, 43)
      ..cubicTo(58, 57, 45, 64, 29, 62)
      ..cubicTo(11, 60, 3, 46, 7, 28)
      ..close();
    c.drawShadow(shape, const Color(0x99614d66), 4, true);
    c.drawPath(
      shape,
      p
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(fill, Colors.white, .40)!, fill],
        ).createShader(const Rect.fromLTWH(4, 4, 59, 60)),
    );
    p.shader = null;

    void rounded(
      double x,
      double y,
      double w,
      double h,
      double r,
      Color color,
    ) => c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      p..color = color,
    );
    void dot(double x, double y, double r, Color color) =>
        c.drawCircle(Offset(x, y), r, p..color = color);
    const cream = Color(0xfffff5dd);
    c.drawOval(
      const Rect.fromLTWH(15, 48, 38, 5),
      p..color = const Color(0x28734b52),
    );
    if (kind == 'shop') {
      rounded(18, 28, 32, 22, 5, ink);
      rounded(19, 27, 27, 20, 4, cream);
      rounded(34, 34, 8, 13, 3, ink);
      rounded(23, 35, 7, 7, 2, const Color(0xff95d8cf));
      c.drawPath(
        Path()
          ..moveTo(18, 20)
          ..lineTo(43, 20)
          ..lineTo(51, 30)
          ..quadraticBezierTo(47, 35, 42, 31)
          ..quadraticBezierTo(37, 36, 32, 31)
          ..quadraticBezierTo(27, 36, 22, 31)
          ..quadraticBezierTo(16, 35, 13, 31)
          ..close(),
        p..color = const Color(0xffd96f76),
      );
      c.drawPath(
        Path()
          ..moveTo(25, 20)
          ..lineTo(30, 20)
          ..lineTo(28, 33)
          ..lineTo(23, 31)
          ..close(),
        p..color = cream,
      );
      c.drawPath(
        Path()
          ..moveTo(35, 20)
          ..lineTo(40, 20)
          ..lineTo(43, 32)
          ..lineTo(37, 32)
          ..close(),
        p..color = cream,
      );
    } else if (kind == 'fair') {
      for (final x in [21.0, 47.0]) {
        c.drawLine(
          Offset(x, 28),
          Offset(x, 47),
          p
            ..color = ink
            ..strokeWidth = 2,
        );
      }
      rounded(16, 38, 36, 12, 4, ink);
      rounded(15, 37, 35, 7, 3, const Color(0xffffe1a6));
      c.drawPath(
        Path()
          ..moveTo(14, 29)
          ..lineTo(25, 17)
          ..lineTo(41, 17)
          ..lineTo(52, 29)
          ..quadraticBezierTo(50, 35, 44, 30)
          ..quadraticBezierTo(39, 35, 33, 30)
          ..quadraticBezierTo(27, 35, 22, 30)
          ..quadraticBezierTo(16, 35, 14, 29)
          ..close(),
        p..color = cream,
      );
      for (final x in [25.0, 41.0]) dot(x, 36, 4, const Color(0xffdf8482));
      dot(33, 34, 5, const Color(0xff7db0e4));
    } else {
      final pad = Path()
        ..moveTo(18, 30)
        ..quadraticBezierTo(21, 21, 29, 23)
        ..lineTo(40, 23)
        ..quadraticBezierTo(50, 22, 52, 35)
        ..lineTo(54, 43)
        ..quadraticBezierTo(52, 51, 45, 47)
        ..lineTo(39, 43)
        ..lineTo(29, 43)
        ..lineTo(21, 48)
        ..quadraticBezierTo(14, 49, 14, 43)
        ..close();
      c.drawPath(pad.shift(const Offset(1, 2)), p..color = ink);
      c.drawPath(pad, p..color = cream);
      rounded(21, 32, 11, 4, 2, ink);
      rounded(24.5, 29, 4, 10, 2, ink);
      dot(43, 30, 2.5, const Color(0xffce6882));
      dot(47, 35, 2.5, const Color(0xff61baa6));
    }
    dot(51, 15, 2.5, Colors.white70);
    dot(15, 14, 1.5, Colors.white);
  }

  @override
  bool shouldRepaint(_StickerPainter old) =>
      old.kind != kind || old.fill != fill || old.ink != ink;
}
