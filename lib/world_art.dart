import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show TickerCanceled, TickerFuture;
import 'pet_wardrobe.dart';

enum PetRoom {
  garden('Галявина', Color(0xfff8ead9), Color(0xffe4f5ee),
    Color(0xffcae5d1), Icons.wb_sunny_rounded),
  cozy('Затишна кімната', Color(0xffffe2cb), Color(0xfffff3dd),
    Color(0xffe9ae91), Icons.window_rounded),
  stars('Зоряна кімната', Color(0xff646b9e), Color(0xffa49aca),
    Color(0xff8077a8), Icons.nights_stay_rounded);

  const PetRoom(this.label, this.top, this.bottom, this.floor, this.feature);
  final String label;
  final Color top, bottom, floor;
  final IconData feature;
}

/// Raster fur sprites with lightweight transforms; no video/network dependency.
class PetScene extends StatefulWidget {
  const PetScene({super.key, required this.kind, required this.name, required this.grown,
    required this.hat, required this.bow, required this.outfit,
    this.activity = 'stroke', this.reaction = 0, this.showTricks = false,
    this.room = PetRoom.garden, this.medal = false,
    this.headwear = PetHeadwear.none, this.neckwear = PetNeckwear.none});
  final String kind, name, outfit, activity;
  final int reaction;
  final PetRoom room;
  final PetHeadwear headwear;
  final PetNeckwear neckwear;
  final bool grown, hat, bow, showTricks, medal;
  @override
  State<PetScene> createState() => _PetSceneState();
}
class _PetSceneState extends State<PetScene> with TickerProviderStateMixin {
  late final idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final delight = AnimationController(vsync: this, duration: const Duration(milliseconds: 850));
  static const _tricks = [
    ('hop', 'Стрибни', Icons.arrow_upward_rounded),
    ('bow', 'Вклонись', Icons.arrow_downward_rounded),
    ('turn', 'Покрутись', Icons.refresh_rounded),
  ];
  String _action = 'stroke';

  TickerFuture _react(String action) {
    setState(() => _action = action);
    return delight.forward(from: 0);
  }

  Future<void> _performTricks() async {
    try {
      for (final (action, _, _) in _tricks) {
        if (!mounted) return;
        await _react(action).orCancel;
      }
    } on TickerCanceled {
      // A new command or leaving the scene stops the current performance.
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) { idle.stop(); }
    else if (!idle.isAnimating) { idle.repeat(reverse: true); }
  }
  @override
  void didUpdateWidget(covariant PetScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reaction != widget.reaction) _react(widget.activity);
  }
  @override
  void dispose() { idle.dispose(); delight.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final scene = _buildScene(context);
    if (!widget.showTricks) return scene;
    return Column(
      children: [
        scene,
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final (action, label, icon) in _tricks)
              FilledButton.tonalIcon(
                key: ValueKey('pet-trick-$action'),
                onPressed: () => _react(action),
                icon: Icon(icon, size: 16),
                label: Text(label),
              ),
            OutlinedButton.icon(
              key: const ValueKey('pet-trick-show'),
              onPressed: _performTricks,
              icon: const Icon(Icons.auto_awesome_rounded, size: 16),
              label: const Text('Усі трюки'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildScene(BuildContext context) => Semantics(
    label: '${widget.name}, ${widget.kind == 'cat' ? 'котик' : widget.kind == 'bunny' ? 'зайчик' : 'песик'}. Натисніть, щоб погладити.',
    button: true,
    child: GestureDetector(onTap: () => _react('stroke'),
      child: Container(height: widget.showTricks ? 272 : 320, clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(32),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [widget.room.top, widget.room.bottom])),
        child: AnimatedBuilder(
          animation: Listenable.merge([idle, delight]),
          child: PetPortrait(kind: widget.kind, hat: widget.hat, bow: widget.bow, outfit: widget.outfit, medal: widget.medal,
            headwear: widget.headwear, neckwear: widget.neckwear),
          builder: (context, portrait) {
          final reduced = MediaQuery.disableAnimationsOf(context);
          final breathe = reduced ? 0.0 : math.sin(idle.value * math.pi);
          final progress = delight.value;
          final pulse = reduced ? 0.0 : math.sin(progress * math.pi);
          final sway = (reduced ? 0.0 : math.sin(progress * math.pi * 4)) * pulse;
          final hop = math.sin(progress * math.pi * 2).abs() * pulse;
          final turn = !reduced && _action == 'turn'
              ? math.cos(Curves.easeInOut.transform(progress) * math.pi * 2)
              : 1.0;
          final profile = turn.sign * math.max(.16, turn.abs());
          final (x, y, tilt, stretch, icon) = switch (_action) {
            'hop' => (0.0, pulse * (widget.kind == 'bunny' ? -38 : -29),
              0.0, .045 * pulse, Icons.arrow_upward_rounded),
            'bow' => (0.0, pulse * 15, -.12 * pulse, -.04 * pulse,
              Icons.arrow_downward_rounded),
            'turn' => (sway * 4, pulse * -4, .06 * sway, 0.0,
              Icons.refresh_rounded),
            'feed' => (0.0, pulse * 12, .10 * pulse, -.03 * pulse, Icons.restaurant_rounded),
            'play' => (sway * 8, -hop * (widget.kind == 'bunny' ? 32 : 24), .14 * sway,
              .04 * hop, Icons.sports_tennis_rounded),
            'brush' => (sway * 7, 0.0, -.11 * sway, 0.0, Icons.auto_awesome_rounded),
            'dress' => (sway * 4, pulse * -5, .13 * sway, .02 * pulse, Icons.checkroom_rounded),
            'care' => (0.0, pulse * -9, -.08 * pulse, .018 * pulse, Icons.pets_rounded),
            _ => (0.0, pulse * -5, .09 * pulse, .02 * pulse, Icons.favorite_rounded),
          };
          return Stack(alignment: Alignment.center, children: [
            Positioned(bottom: 0, left: 0, right: 0, height: 70,
              child: DecoratedBox(decoration: BoxDecoration(
                color: widget.room.floor,
                borderRadius: const BorderRadius.vertical(top: Radius.elliptical(300, 50)),
              ))),
            Positioned(top: 28, left: 22,
              child: Icon(widget.room.feature, size: 42, color: const Color(0xfff9d998))),
            if (widget.room == PetRoom.garden) ...[
              const Positioned(top: 42, right: 20,
                child: Icon(Icons.cloud_rounded, size: 42, color: Color(0xc0ffffff))),
              const Positioned(bottom: 18, left: 18,
                child: Icon(Icons.local_florist_rounded, size: 24, color: Color(0xffe9a3b2))),
              Positioned(top: 112, right: 30, child: Transform.rotate(
                angle: reduced ? 0 : math.sin(idle.value * math.pi * 2) * .12,
                child: const Icon(Icons.flutter_dash_rounded, size: 25, color: Color(0xffedb0c9)),
              )),
            ] else if (widget.room == PetRoom.cozy) ...[
              const Positioned(top: 44, right: 21,
                child: Icon(Icons.light_rounded, size: 35, color: Color(0xffb56d65))),
              const Positioned(bottom: 20, left: 18,
                child: Icon(Icons.yard_rounded, size: 30, color: Color(0xff799f8b))),
            ] else ...[
              for (final (x, y, size) in const [(24.0, 92.0, 13.0), (65.0, 37.0, 14.0), (34.0, 122.0, 19.0)])
                Positioned(top: y, right: x,
                  child: Icon(Icons.star_rounded, size: size, color: const Color(0xffffe3a7))),
            ],
            Positioned(bottom: 14, child: Container(width: 170 + y * .55, height: 24,
              decoration: BoxDecoration(color: const Color(0xFF597F6C).withValues(alpha: .12),
                borderRadius: BorderRadius.circular(100)))),
            Transform.translate(
              key: const ValueKey('pet-motion'),
              offset: Offset(x, 4 - breathe * 4 + y),
              child: Transform.rotate(angle: tilt,
                child: Transform.scale(
                  key: const ValueKey('pet-motion-profile'),
                  scaleX: profile * ((widget.grown ? 1.0 : .94) + breathe * .008 + stretch),
                  scaleY: (widget.grown ? 1.0 : .94) + breathe * .008 + stretch,
                  child: SizedBox.square(
                    dimension: math.min(widget.showTricks ? 230.0 : 290.0,
                      math.max(0.0, MediaQuery.sizeOf(context).width - 56)),
                    child: portrait,
                  ),
                ),
              ),
            ),
            if (delight.isAnimating)
              Positioned(
                top: 44 - pulse * 13,
                right: 34,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Color(0xfffdf1de),
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Icon(icon, key: ValueKey('pet-feedback-$_action'),
                      color: const Color(0xffad5374), size: 26),
                  ),
                ),
              ),
            Positioned(top: 12, left: 12, right: 12, child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 210),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .86),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(widget.name, textAlign: TextAlign.center,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF527969),
                    fontSize: 14, fontWeight: FontWeight.w700)),
              ),
            )),
            Positioned(bottom: 7, right: 14,
              child: Text('Погладь мене ♡', style: TextStyle(fontSize: 12,
                color: widget.room == PetRoom.stars ? Colors.white : const Color(0xff456555)))),
          ]);
        }),
      ),
    ),
  );
}
class PetPortrait extends StatelessWidget {
  const PetPortrait({super.key, this.kind = 'bunny', this.hat = false,
    this.bow = false, this.outfit = 'none', this.medal = false,
    this.headwear = PetHeadwear.none, this.neckwear = PetNeckwear.none});
  final String kind, outfit;
  final bool hat, bow, medal;
  final PetHeadwear headwear;
  final PetNeckwear neckwear;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: Stack(fit: StackFit.expand, children: [
      const Positioned.fill(child: FractionallySizedBox(
        alignment: Alignment(0, .82), widthFactor: .62, heightFactor: .11,
        child: DecoratedBox(decoration: BoxDecoration(
          shape: BoxShape.rectangle,
          borderRadius: BorderRadius.all(Radius.elliptical(64, 16)),
          gradient: RadialGradient(
            colors: [Color(0x521d2538), Color(0x001d2538)],
          ),
        )),
      )),
      Image.asset('assets/pets/$kind.webp', fit: BoxFit.contain,
        filterQuality: FilterQuality.medium, excludeFromSemantics: true),
      CustomPaint(painter: _PetClothes(kind: kind, outfit: outfit, medal: medal,
        headwear: hat && headwear == PetHeadwear.none ? PetHeadwear.bucket : headwear,
        neckwear: bow && neckwear == PetNeckwear.none ? PetNeckwear.bow : neckwear)),
    ]),
  );
}

class _PetClothes extends CustomPainter {
  _PetClothes({required this.kind, required this.outfit, required this.medal,
    required this.headwear, required this.neckwear});
  final String kind, outfit;
  final bool medal;
  final PetHeadwear headwear;
  final PetNeckwear neckwear;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 300, size.height / 300);
    final (neck, shirtSize, bowScale, hatBrim, hatScale) = switch (kind) {
      'cat' => (const Offset(155, 137), const Size(93, 76), .88,
        const Offset(153, 47), .83),
      'bunny' => (const Offset(150, 187), const Size(82, 57), .78,
        const Offset(151, 107), .76),
      _ => (const Offset(151, 124), const Size(105, 96), 1.0,
        const Offset(150, 37), 1.0),
    };
    final garment = PetGarment.values.asNameMap()[outfit] ?? PetGarment.none;
    if (garment != PetGarment.none) drawShirt(canvas, neck, shirtSize, garment);
    if (neckwear == PetNeckwear.bow) {
      drawBow(canvas, neck.translate(0, 9), bowScale);
    } else if (neckwear != PetNeckwear.none) {
      drawNeckwear(canvas, neck.translate(0, 5), bowScale);
    }
    if (headwear == PetHeadwear.bucket) {
      drawHat(canvas, hatBrim, hatScale);
    } else if (headwear != PetHeadwear.none) {
      drawHeadwear(canvas, hatBrim, hatScale);
    }
    if (medal) drawMedal(canvas, neck.translate(0, 33), bowScale);
  }

  void drawShirt(Canvas canvas, Offset neck, Size size, PetGarment garment) {
    canvas.save();
    canvas.translate(neck.dx, neck.dy);
    canvas.scale(size.width / 100, size.height / 92);
    final color = garment.color;
    final edge = Color.lerp(color, const Color(0xff624d63), .28)!;
    final shirt = Path()
      ..moveTo(-23, 0)
      ..quadraticBezierTo(0, 25, 23, 0)
      ..quadraticBezierTo(42, 7, 49, 33)
      ..lineTo(35, 44)
      ..lineTo(29, 29)
      ..quadraticBezierTo(31, 58, 36, 84)
      ..quadraticBezierTo(0, 97, -36, 84)
      ..quadraticBezierTo(-31, 58, -29, 29)
      ..lineTo(-35, 44)
      ..lineTo(-49, 33)
      ..quadraticBezierTo(-42, 7, -23, 0)
      ..close();
    canvas.drawShadow(shirt, Colors.black45, 2, false);
    canvas.drawPath(shirt, Paint()..shader = LinearGradient(
      begin: const Alignment(-.9, -.56), end: Alignment.bottomRight,
      colors: [edge, Color.lerp(color, Colors.white, .27)!, color, edge],
      stops: const [0, .28, .65, 1],
    ).createShader(shirt.getBounds()));
    final piping = Paint()..color = edge..style = PaintingStyle.stroke..strokeWidth = 1.4;
    final topstitch = Paint()..color = const Color(0x99fff2db)
      ..style = PaintingStyle.stroke..strokeWidth = 1;
    canvas.save();
    canvas.clipPath(shirt);
    final glossy = garment == PetGarment.raincoat;
    final fiber = Paint()..color = Color.lerp(edge, Colors.transparent,
      glossy ? .92 : .78)!..strokeWidth = 1;
    for (var y = 5.0; y < 90; y += 4) {
      final bend = Path()..moveTo(-46, y)..quadraticBezierTo(-16, y + 3, 5, y - 2)
        ..quadraticBezierTo(26, y - 3, 46, y + 2);
      canvas.drawPath(bend, fiber..style = PaintingStyle.stroke);
    }
    if (garment == PetGarment.knit) {
      for (var x = -34.0; x <= 36; x += 7) {
        for (var y = 18.0; y <= 83; y += 7) {
          canvas.drawPath(Path()..moveTo(x - 2, y - 3)
            ..quadraticBezierTo(x, y + 4, x + 2, y - 3), topstitch);
        }
      }
    }
    for (final side in [-1.0, 1.0]) {
      canvas.drawPath(Path()..moveTo(side * 24, 7)
        ..quadraticBezierTo(side * 33, 19, side * 30, 33), piping);
      canvas.drawPath(Path()..moveTo(side * 33, 36)
        ..lineTo(side * 45, 29), topstitch);
      if (garment == PetGarment.denim || garment == PetGarment.explorer) {
        final pocket = Path()..addPolygon([
          Offset(side * 11, 42), Offset(side * 26, 42), Offset(side * 25, 58),
          Offset(side * 18, 62), Offset(side * 11, 58),
        ], true);
        canvas.drawPath(pocket, Paint()..color = const Color(0x35412e37));
        canvas.drawPath(pocket, topstitch);
        canvas.drawLine(Offset(side * 11, 47), Offset(side * 26, 47), piping);
      }
    }
    if (garment == PetGarment.mint || garment == PetGarment.coral) {
      _star(canvas, const Offset(0, 51), 9, const Color(0xffffe4a1));
    } else if (garment != PetGarment.knit) {
      canvas.drawPath(Path()..moveTo(-1, 17)..quadraticBezierTo(2, 49, 0, 90),
        piping..strokeWidth = glossy ? 4 : 2.5);
      if (glossy) {
        for (var y = 24.0; y < 83; y += 4) {
          canvas.drawLine(Offset(-1.5, y), Offset(2, y), topstitch);
        }
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4, 34, 8, 10),
          const Radius.circular(3)), Paint()..color = const Color(0xff55445c));
      } else {
        for (var y = 31.0; y < 81; y += 13) {
          canvas.drawCircle(Offset(3, y), 3.4, Paint()..color = edge);
          canvas.drawCircle(Offset(2.4, y - .7), 1.9,
            Paint()..color = const Color(0xfff1d3a1));
        }
      }
    }
    if (garment == PetGarment.formal) {
      for (final side in [-1.0, 1.0]) {
        final lapel = Path()..addPolygon([
          Offset(side * 23, 0), Offset(side * 29, 18), Offset(side * 19, 23),
          Offset(side * 23, 30), Offset(0, 46),
        ], true);
        canvas.drawPath(lapel, Paint()..color = const Color(0xff482d48));
        canvas.drawPath(lapel, Paint()..color = const Color(0x55f1c1d7)
          ..style = PaintingStyle.stroke..strokeWidth = 1);
      }
    }
    final hem = Path()..moveTo(-33, 79)..quadraticBezierTo(0, 92, 33, 79);
    canvas.drawPath(hem, topstitch);
    canvas.restore();
    canvas.drawPath(shirt, piping..strokeWidth = 1.2);
    canvas.restore();
  }

  void drawHeadwear(Canvas c, Offset brim, double scale) {
    c.save();
    c.translate(brim.dx, brim.dy);
    c.scale(scale);
    final (light, body, shade) = switch (headwear) {
      PetHeadwear.cap => (const Color(0xffabc6d1), const Color(0xff4e7285), const Color(0xff2d4759)),
      PetHeadwear.beanie => (const Color(0xffe8cfe7), const Color(0xffaa79ac), const Color(0xff714871)),
      _ => (const Color(0xffc991a0), const Color(0xff974f68), const Color(0xff633349)),
    };
    final crown = switch (headwear) {
      PetHeadwear.beret => Path()..moveTo(-35, 4)..cubicTo(-47, -9, -26, -27, 5, -26)
        ..cubicTo(36, -25, 45, -15, 36, -4)..quadraticBezierTo(16, 8, -35, 4)..close(),
      PetHeadwear.beanie => Path()..moveTo(-34, 4)..cubicTo(-34, -18, -23, -38, 0, -38)
        ..cubicTo(23, -38, 34, -18, 34, 4)..quadraticBezierTo(0, 13, -34, 4)..close(),
      _ => Path()..moveTo(-35, 4)..cubicTo(-38, -21, -24, -29, 0, -29)
        ..cubicTo(23, -29, 33, -15, 35, 4)..quadraticBezierTo(0, 10, -35, 4)..close(),
    };
    c.drawShadow(crown, const Color(0x550d2030), 3, false);
    c.drawPath(crown, Paint()..shader = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [light, body, shade],
    ).createShader(crown.getBounds()));
    if (headwear == PetHeadwear.beanie) {
      c.save();
      c.clipPath(crown);
      for (var x = -34.0; x <= 34; x += 5) {
        c.drawPath(Path()..moveTo(x * .35, -37)..quadraticBezierTo(x, -17, x, 6),
          Paint()..color = const Color(0x55ffffff)..style = PaintingStyle.stroke..strokeWidth = 1.5);
      }
      c.restore();
      c.drawCircle(const Offset(0, -41), 8, Paint()..color = light);
    }
    if (headwear == PetHeadwear.cap) {
      final visor = Path()..moveTo(-21, 3)..quadraticBezierTo(30, -2, 43, 4)
        ..quadraticBezierTo(51, 17, -16, 13)..close();
      c.drawPath(visor, Paint()..shader = LinearGradient(
        colors: [body, light, shade], end: Alignment.bottomRight,
      ).createShader(visor.getBounds()));
      c.drawPath(Path()..moveTo(0, -28)..quadraticBezierTo(14, -16, 14, 3),
        Paint()..color = light..strokeWidth = 1..style = PaintingStyle.stroke);
    } else {
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-32, 0, 64, 8),
        const Radius.circular(4)), Paint()..color = body);
    }
    if (headwear == PetHeadwear.beret) {
      c.drawLine(const Offset(6, -26), const Offset(9, -32),
        Paint()..color = shade..strokeCap = StrokeCap.round..strokeWidth = 5);
    }
    c.restore();
  }

  void drawNeckwear(Canvas c, Offset center, double scale) {
    c.save();
    c.translate(center.dx, center.dy);
    c.scale(scale);
    final scarf = neckwear == PetNeckwear.scarf;
    final colors = scarf
      ? const [Color(0xfff5bf77), Color(0xffc26a50), Color(0xff91504c)]
      : const [Color(0xfff2e7a6), Color(0xffb7ac59), Color(0xff777742)];
    final tail = scarf
      ? (Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(7, 10, 16, 39),
        const Radius.circular(5))))
      : (Path()..moveTo(-31, 3)..quadraticBezierTo(0, 13, 28, 3)
        ..quadraticBezierTo(20, 23, -2, 32)..quadraticBezierTo(-22, 22, -31, 3)..close());
    final wrap = Path()..moveTo(-29, -2)..quadraticBezierTo(0, 9, 29, -2)
      ..lineTo(30, 11)..quadraticBezierTo(0, 24, -30, 11)..close();
    c.drawShadow(wrap, const Color(0x550d2030), 2, false);
    for (final shape in [tail, wrap]) {
      c.drawPath(shape, Paint()..shader = LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors,
      ).createShader(shape.getBounds()));
    }
    final detail = Paint()..color = const Color(0xaafff2db)
      ..style = PaintingStyle.stroke..strokeWidth = 1.4;
    c.drawPath(Path()..moveTo(-26, 7)..quadraticBezierTo(0, 18, 26, 7), detail);
    if (scarf) {
      for (var x = 9.0; x <= 23; x += 3) {
        c.drawLine(Offset(x, 46), Offset(x, 51), detail);
      }
      c.drawLine(const Offset(9, 39), const Offset(22, 39), detail);
    } else {
      for (final p in const [Offset(-16, 18), Offset(-6, 23), Offset(5, 23), Offset(15, 18)]) {
        c.drawCircle(p, 1.5, Paint()..color = const Color(0xfffbefd1));
      }
    }
    c.restore();
  }

  void drawBow(Canvas canvas, Offset center, double scale) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    final wings = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(-33, -24, -30, 1)
      ..quadraticBezierTo(-31, 20, 0, 7)
      ..quadraticBezierTo(31, 20, 30, 1)
      ..quadraticBezierTo(33, -24, 0, 0)
      ..close();
    canvas.drawShadow(wings, Colors.black38, 2, false);
    canvas.drawPath(wings, Paint()..shader = const LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xffedb5ce), Color(0xffaa5e91)],
    ).createShader(wings.getBounds()));
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-6, -3, 12, 16), const Radius.circular(4)),
      Paint()..color = const Color(0xffedb5ce),
    );
    canvas.restore();
  }

  void drawHat(Canvas canvas, Offset brim, double scale) {
    canvas.save();
    canvas.translate(brim.dx, brim.dy);
    canvas.scale(scale);
    final crown = Path()
      ..moveTo(-33, 4)
      ..lineTo(-27, -20)
      ..quadraticBezierTo(0, -33, 27, -20)
      ..lineTo(33, 4)
      ..close();
    canvas.drawShadow(crown, Colors.black38, 2, false);
    canvas.drawPath(crown, Paint()..shader = const LinearGradient(
      colors: [Color(0xffc78c4d), Color(0xffffe4aa), Color(0xffe8b86b)],
    ).createShader(crown.getBounds()));
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-29, -4, 58, 8), const Radius.circular(3)),
      Paint()..color = const Color(0xff6cb7a4),
    );
    canvas.drawOval(const Rect.fromLTWH(-46, 1, 92, 15), Paint()..color = const Color(0xffc78c4d));
    canvas.drawOval(const Rect.fromLTWH(-46, 0, 92, 11), Paint()..color = const Color(0xfff7d69b));
    canvas.restore();
  }
  void drawMedal(Canvas canvas, Offset center, double scale) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    final ribbon = Path()
      ..moveTo(-14, -16)
      ..lineTo(-5, -16)
      ..lineTo(4, 4)
      ..lineTo(-3, 7)
      ..close()
      ..moveTo(5, -16)
      ..lineTo(14, -16)
      ..lineTo(3, 7)
      ..lineTo(-4, 4)
      ..close();
    canvas.drawPath(ribbon, Paint()..color = const Color(0xFF5968B4));
    const coin = Offset(0, 12);
    canvas.drawCircle(coin, 14, Paint()..color = const Color(0xFF955522));
    canvas.drawCircle(coin, 11.5, Paint()..color = const Color(0xFFFFD371));
    _star(canvas, coin, 7, const Color(0xFF8C4E25));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PetClothes old)=>old.kind!=kind||old.headwear!=headwear||old.neckwear!=neckwear||old.outfit!=outfit||old.medal!=medal;
}
void _star(Canvas c,Offset center,double r,Color color) {
 final path=Path();for(var i=0;i<10;i++){final a=-math.pi/2+i*math.pi/5;final v=i.isEven?r:r*.45;final p=center+Offset(math.cos(a)*v,math.sin(a)*v);if(i==0){path.moveTo(p.dx,p.dy);}else{path.lineTo(p.dx,p.dy);}}path.close();c.drawPath(path,Paint()..color=color);
}

class ShopScene extends StatefulWidget {
 const ShopScene({super.key,required this.balloons,required this.flowers,required this.awning,this.onTap,this.theme='mint',this.front='classic'});
 final bool balloons,flowers,awning;
 final String theme,front;
 final VoidCallback? onTap;
 @override
 State<ShopScene> createState()=>_ShopSceneState();
}
class _ShopSceneState extends State<ShopScene> with SingleTickerProviderStateMixin {
 late final motion=AnimationController(vsync:this,duration:const Duration(seconds:4));
 @override
 void didChangeDependencies(){super.didChangeDependencies();if(MediaQuery.disableAnimationsOf(context)){motion.stop();}else if(!motion.isAnimating){motion.repeat();}}
 @override
 void dispose(){motion.dispose();super.dispose();}
 @override
 Widget build(BuildContext context)=>Semantics(label:'${widget.theme == 'lavender' ? 'Лавандова' : widget.theme == 'sunset' ? 'Сонячна' : 'М’ятна'} іграшкова крамничка${widget.front == 'stars' ? ', зоряна вітрина' : widget.front == 'clouds' ? ', вітрина з хмаринками' : ''}${widget.balloons?', з кульками':''}${widget.flowers?', з квітами':''}${widget.awning?', з барвистим навісом':''}',button:widget.onTap!=null,
 child:GestureDetector(onTap:widget.onTap,child:AspectRatio(aspectRatio:1.25,child:ClipRRect(borderRadius:BorderRadius.circular(30),
 child:AnimatedBuilder(animation:motion,builder:(context,_)=>CustomPaint(painter:_ShopPainter(balloons:widget.balloons,flowers:widget.flowers,awning:widget.awning,theme:widget.theme,front:widget.front,t:MediaQuery.disableAnimationsOf(context)?0:motion.value)))))));
}
class _ShopPainter extends CustomPainter {
 _ShopPainter({required this.balloons,required this.flowers,required this.awning,required this.theme,required this.front,required this.t});
 final bool balloons,flowers,awning;final String theme,front;final double t;
 @override
 void paint(Canvas c,Size s){
 c.scale(s.width/400,s.height/320);
 final p=Paint();
 final roofColor=theme=='lavender'?const Color(0xFFA899CD):theme=='sunset'?const Color(0xFFE6AB76):const Color(0xFF79BAAB);
 final skyColor=theme=='lavender'?const Color(0xFFEAE4FA):theme=='sunset'?const Color(0xFFFFE5CC):const Color(0xFFD8F3FB);
 final wallColor=theme=='lavender'?const Color(0xFFFAF5FF):theme=='sunset'?const Color(0xFFFFF0D3):const Color(0xFFFFF6DF);
 c.drawRect(const Rect.fromLTWH(0,0,400,320),p..shader=LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[skyColor,const Color(0xFFFFF8E6)]).createShader(const Rect.fromLTWH(0,0,400,320)));p.shader=null;
 c.drawCircle(const Offset(340,49),25,p..color=const Color(0xFFFFDA7D));
 for(final pos in const [Offset(38,50),Offset(259,27)]) {c.drawOval(Rect.fromCenter(center:pos,width:60,height:20),p..color=Colors.white.withValues(alpha:.8));c.drawCircle(pos+const Offset(0,-7),14,p);}
 c.drawOval(const Rect.fromLTWH(-55,239,520,160),p..color=const Color(0xFFBEE3C6));
 c.drawOval(const Rect.fromLTWH(73,278,260,24),p..color=const Color(0xFF518879).withValues(alpha:.12));
 final house=RRect.fromRectAndRadius(const Rect.fromLTWH(92,107,216,173),const Radius.circular(14));
 c.drawShadow(Path()..addRRect(house),const Color(0xFF6B8779),8,false);c.drawRRect(house,p..color=wallColor);
 c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(92,252,216,28),const Radius.circular(8)),p..color=const Color(0xFFF0DAB0));
 final roof=Path()..moveTo(77,111)..lineTo(107,78)..quadraticBezierTo(200,62,293,78)..lineTo(323,111)..close();
 c.drawPath(roof,p..color=roofColor);
 c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(145,87,110,29),const Radius.circular(10)),p..color=const Color(0xFFFFFCF1));
 final title=TextPainter(text:const TextSpan(text:'ToyTown',style:TextStyle(fontSize:19,fontWeight:FontWeight.w800,color:Color(0xFF42796E))),textDirection:TextDirection.ltr)..layout();title.paint(c,Offset(200-title.width/2,91));
 // Display window with small toy blocks, and a sunlit doorway.
 c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(110,155,99,82),const Radius.circular(10)),p..color=const Color(0xFFCAE9EE));
 c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(116,161,87,70),const Radius.circular(6)),p..color=const Color(0xFFE8F6F4));
 c.drawLine(const Offset(159,159),const Offset(159,234),p..color=const Color(0xFF92C7BC)..strokeWidth=4);
 c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(227,151,60,124),const Radius.circular(13)),p..color=const Color(0xFF79BCAF));
 c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(235,160,44,69),const Radius.circular(9)),p..color=const Color(0xFFD9F0EA));
 c.drawCircle(const Offset(275,239),3,p..color=const Color(0xFFFFDE8A));
 for(var i=0;i<3;i++){c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(123.0+i*23,211.0-i%2*14,19,18),const Radius.circular(3)),p..color=[const Color(0xFFEA9C91),const Color(0xFFFFD16F),const Color(0xFF9EC2D8)][i]);}
 // Free front sets change the sign, window display and hanging decorations.
 if(front=='stars') {
   for(final x in [84.0,316.0]) {
     c.drawLine(Offset(x,112),Offset(x,151),p..color=const Color(0xFFD1AF64)..strokeWidth=1.5);
     _star(c,Offset(x,151),8,const Color(0xFFFFD36D));
   }
   _star(c,const Offset(130,102),8,const Color(0xFFFFD36D));
   _star(c,const Offset(270,102),8,const Color(0xFFFFD36D));
   for(var i=0;i<3;i++) _star(c,Offset(130.0+i*28,184),8,[const Color(0xFFEAA8BC),const Color(0xFFFFCE6A),const Color(0xFFA6B8E2)][i]);
 } else if(front=='clouds') {
   for(final pos in const [Offset(130,102),Offset(270,102),Offset(133,184),Offset(182,184)]) {
     p.color=Colors.white;
     c.drawOval(Rect.fromCenter(center:pos,width:30,height:12),p);
     c.drawCircle(pos+const Offset(-4,-5),7,p);
     c.drawCircle(pos+const Offset(5,-3),6,p);
   }
   for(final x in [84.0,316.0]) {
     c.drawLine(Offset(x,112),Offset(x,153),p..color=const Color(0xFF90B9CC)..strokeWidth=1.5);
     c.drawCircle(Offset(x,153),5,p..color=const Color(0xFFA8CFDD));
   }
 }
 // A striped canopy makes an actual visible change when purchased.
 for(var i=0;i<8;i++){final x=99+i*25.0;final color=awning?(i.isEven?const Color(0xFFEF9E90):const Color(0xFFFFF5DC)):(i.isEven?const Color(0xFF88C7B7):const Color(0xFFE6F2E8));c.drawRect(Rect.fromLTWH(x,121,25,23),p..color=color);c.drawArc(Rect.fromLTWH(x,134,25,19),0,math.pi,true,p);}
 if(flowers){for(final x in [106.0,299.0]){c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x-12,262,24,20),const Radius.circular(4)),p..color=const Color(0xFFCE8B70));for(var j=0;j<3;j++){final xx=x-9+j*9;c.drawLine(Offset(xx,265),Offset(xx,246.0-j%2*6),p..color=const Color(0xFF5B9D78)..strokeWidth=2);for(var k=0;k<5;k++){final a=k*2*math.pi/5;c.drawCircle(Offset(xx+math.cos(a)*4,246.0-j%2*6+math.sin(a)*4),3.6,p..color=j.isEven?const Color(0xFFED9BAE):const Color(0xFFFFD27A));}c.drawCircle(Offset(xx,246.0-j%2*6),2,p..color=const Color(0xFFFFF3C8));}}}
 if(balloons){for(var i=0;i<4;i++){final x=i<2?48.0+i*23:327.0+(i-2)*23;final sway=math.sin(t*math.pi*2+i)*4;final y=128.0+(i%2)*19;c.drawLine(Offset(x+sway,y+20),Offset(i<2?83:317,259),p..color=const Color(0xFF9AB4B4)..strokeWidth=1);c.drawOval(Rect.fromCenter(center:Offset(x+sway,y),width:29,height:39),p..color=[const Color(0xFFEF9C9E),const Color(0xFFFFD882),const Color(0xFFA5C6F0),const Color(0xFFC3B2DD)][i]);c.drawOval(Rect.fromLTWH(x+sway-7,y-13,5,9),p..color=Colors.white54);}}
 c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(216,277,83,7),const Radius.circular(3)),p..color=const Color(0xFFF6E7CC));
 }
 @override
 bool shouldRepaint(covariant _ShopPainter old)=>old.balloons!=balloons||old.flowers!=flowers||old.awning!=awning||old.theme!=theme||old.front!=front||old.t!=t;
}
