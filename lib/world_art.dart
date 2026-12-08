import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show TickerCanceled, TickerFuture;
import 'living_pet.dart';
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

/// Interactive, depth-staged pet room. Still portraits elsewhere stay static.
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
  late final idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 5600));
  late final delight = AnimationController(vsync: this, duration: const Duration(milliseconds: 850));
  static const _tricks = [
    ('hop', 'Стрибни', Icons.arrow_upward_rounded),
    ('bow', 'Вклонись', Icons.arrow_downward_rounded),
    ('turn', 'Покрутись', Icons.refresh_rounded),
  ];
  String _action = 'stroke';
  double _dragLook = 0;
  bool _tracking = false;

  void _follow(DragUpdateDetails details, double width) {
    if (MediaQuery.disableAnimationsOf(context) || width <= 0) return;
    setState(() {
      _tracking = true;
      _dragLook = ((details.localPosition.dx / width - .5) * 2.5)
          .clamp(-1.0, 1.0);
    });
  }

  void _release() {
    if (!_tracking) return;
    setState(() => _tracking = false);
    _react('follow');
  }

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
    else if (!idle.isAnimating) { idle.repeat(); }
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
    label: '${widget.name}, ${switch (widget.kind) { 'cat' => 'котик', 'bunny' => 'зайчик', 'capybara' => 'капібара', _ => 'песик' }}. Натисніть, щоб погладити.',
    button: true,
    child: LayoutBuilder(builder: (context, bounds) => GestureDetector(
      onTap: () => _react('stroke'),
      onHorizontalDragUpdate: (details) => _follow(details, bounds.maxWidth),
      onHorizontalDragEnd: (_) => _release(),
      onHorizontalDragCancel: _release,
      child: Container(width: double.infinity, height: widget.showTricks ? 286 : 320, clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(32),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [widget.room.top, widget.room.bottom])),
        child: AnimatedBuilder(
          animation: Listenable.merge([idle, delight]),
          builder: (context, _) {
          final reduced = MediaQuery.disableAnimationsOf(context);
          final phase = idle.value;
          final breathe = reduced ? 0.0 : .5 - .5 * math.cos(phase * math.pi * 4);
          double blinkAt(double time, double width) =>
              math.max(0.0, 1 - (phase - time).abs() / width);
          final blink = reduced ? 0.0 : math.max(
            math.max(blinkAt(.27, .023), blinkAt(.77, .023)),
            _action == 'stroke' && delight.isAnimating
                ? math.max(0.0, 1 - (delight.value - .30).abs() / .16) : 0.0,
          );
          final ears = reduced ? 0.0 : math.sin(phase * math.pi * 6) *
              math.pow(blinkAt(.59, .10), 2);
          final turning = !reduced && _action == 'turn' && delight.isAnimating;
          final turnLook = math.sin(delight.value * math.pi * 2) *
              math.sin(delight.value * math.pi);
          final look = reduced ? 0.0 : _tracking ? _dragLook
              : turning ? turnLook
              : _action == 'follow' && delight.isAnimating
                  ? _dragLook * (1 - Curves.easeOut.transform(delight.value))
                  : math.sin(phase * math.pi * 2) * .28;
          final progress = delight.value;
          final pulse = reduced ? 0.0 : math.sin(progress * math.pi);
          final sway = (reduced ? 0.0 : math.sin(progress * math.pi * 4)) * pulse;
          final hop = math.sin(progress * math.pi * 2).abs() * pulse;
          // Peek left and right instead of flipping the whole texture edge-on.
          final profile = 1 - (turning ? turnLook.abs() * .13 : look.abs() * .045);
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
            'follow' => (0.0, 0.0, 0.0, 0.0, Icons.visibility_rounded),
            'dress' => (sway * 4, pulse * -5, .13 * sway, .02 * pulse, Icons.checkroom_rounded),
            'care' => (0.0, pulse * -9, -.08 * pulse, .018 * pulse, Icons.pets_rounded),
            _ => (0.0, pulse * -5, .09 * pulse, .02 * pulse, Icons.favorite_rounded),
          };
          final fit = _PetFit.of(widget.kind);
          final petSize = math.min(widget.showTricks ? 230.0 : 290.0,
            math.max(0.0, bounds.maxWidth - 18));
          final groundSize = petSize * (widget.grown ? 1.0 : .94);
          final sceneHeight = widget.showTricks ? 286.0 : 320.0;
          final shadowCenter = sceneHeight / 2 + 4
            + groundSize * (fit.paws.dy / 300 - .5);
          final shadowHeight = groundSize * .13;
          final sideStep = _tracking || (_action == 'follow' && delight.isAnimating)
              ? look * 21 : 0.0;
          final poseScale = widget.grown ? 1.0 : .94;
          final landing = !reduced && _action == 'hop' && delight.isAnimating
              ? math.max(0.0, 1 - (progress - .89).abs() / .10) : 0.0;
          final nod = pulse * switch (_action) {
            'feed' || 'bow' => 1.0,
            'stroke' || 'care' => -.40,
            _ => 0.0,
          };
          final floorTint = Color.lerp(widget.room.floor, const Color(0xff382a3a), .72)!;
          return Stack(alignment: Alignment.center, children: [
            Positioned(bottom: 0, left: 0, right: 0, height: 70,
              child: DecoratedBox(decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [widget.room.floor, Color.lerp(widget.room.floor, const Color(0xff714b53), .18)!]),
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
            Positioned(top: shadowCenter - groundSize * .13,
              width: groundSize * .98, height: groundSize * .27,
              child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(100),
                gradient: RadialGradient(
                  colors: [const Color(0xfffce9b9).withValues(alpha: .52),
                    const Color(0xfffce9b9).withValues(alpha: 0)],
                  radius: .57,
                ),
              ))),
            ),
            Positioned(top: shadowCenter - shadowHeight / 2,
              width: groundSize * fit.shadowWidth / 300, height: shadowHeight,
              child: Transform.translate(
                offset: Offset((x + sideStep) * .91, 0),
                child: PetFloorContact(
                  key: const ValueKey('pet-floor-contact'),
                  airborne: math.max(0, -y / 36), tint: floorTint,
                ),
              ),
            ),
            Transform.translate(
              key: const ValueKey('pet-motion'),
              offset: Offset(x + sideStep, 4 + y),
              child: Transform.rotate(angle: tilt,
                child: Transform.scale(
                  key: const ValueKey('pet-motion-profile'),
                  alignment: const Alignment(0, .87),
                  scaleX: profile * (poseScale + breathe * .012 + stretch + landing * .05),
                  scaleY: poseScale + breathe * .024 + stretch - landing * .065,
                  child: SizedBox.square(
                    dimension: petSize,
                    child: PetPortrait(kind: widget.kind, hat: widget.hat, bow: widget.bow,
                      outfit: widget.outfit, medal: widget.medal, headwear: widget.headwear,
                      neckwear: widget.neckwear, grounded: false,
                      animatedFur: reduced ? null : LivingPetFur(
                        kind: widget.kind, look: look, blink: blink, ears: ears, nod: nod,
                      ),
                      headOffset: Offset(look * 6, nod * 3),
                    ),
                  ),
                ),
              ),
            ),
            if (delight.isAnimating && _action != 'follow')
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
              child: Text(reduced ? 'Погладь мене ♡' : 'Торкнись або проведи вбік ♡', style: TextStyle(fontSize: 12,
                color: widget.room == PetRoom.stars ? Colors.white : const Color(0xff456555)))),
          ]);
        }),
      ),
    )),
  );
}
/// Landmarks follow the alpha sprite in its original 300 × 300 coordinate
/// space. A new pet needs its own neck, shoulder width, sleeve depth and paws;
/// scaling the same T-shirt outline does not put its seams on those landmarks.
class _PetFit {
  const _PetFit({
    required this.neck,
    required this.width,
    required this.depth,
    required this.left,
    required this.right,
    required this.slant,
    required this.accessoryScale,
    required this.hat,
    required this.hatScale,
    required this.paws,
    required this.shadowWidth,
  });

  final Offset neck, hat, paws;
  final double width, depth, left, right, slant, accessoryScale, hatScale,
      shadowWidth;

  static const _dog = _PetFit(
    neck: Offset(150, 119), width: 114, depth: 91, left: .98, right: 1.02,
    slant: 3, accessoryScale: .91, hat: Offset(150, 37), hatScale: 1,
    paws: Offset(150, 280), shadowWidth: 166,
  );
  static const _cat = _PetFit(
    neck: Offset(153, 137), width: 104, depth: 88, left: .94, right: 1.02,
    slant: -2, accessoryScale: .87, hat: Offset(153, 46), hatScale: .83,
    paws: Offset(151, 284), shadowWidth: 162,
  );
  static const _bunny = _PetFit(
    neck: Offset(150, 181), width: 104, depth: 57, left: 1.02, right: .96,
    slant: 2, accessoryScale: .76, hat: Offset(151, 107), hatScale: .76,
    paws: Offset(150, 285), shadowWidth: 168,
  );
  static const _capybara = _PetFit(
    neck: Offset(145, 129), width: 163, depth: 109, left: .89, right: 1.03,
    slant: 6, accessoryScale: 1.04, hat: Offset(146, 30), hatScale: 1.12,
    paws: Offset(146, 287), shadowWidth: 212,
  );

  static _PetFit of(String kind) => switch (kind) {
    'cat' => _cat,
    'bunny' => _bunny,
    'capybara' => _capybara,
    _ => _dog,
  };
}

/// Soft ambient shadow plus two smaller paw-contact shadows, drawn on the
/// ground plane. A scene can keep this below the pet when it jumps.
class PetFloorContact extends StatelessWidget {
  const PetFloorContact({
    super.key,
    this.airborne = 0,
    this.tint = const Color(0xff403039),
  });
  final double airborne;
  final Color tint;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _PetFloorPainter(
      lift: airborne.clamp(0.0, 1.0).toDouble(), tint: tint,
    )),
  );
}

class _PetFloorPainter extends CustomPainter {
  const _PetFloorPainter({required this.lift, required this.tint});
  final double lift;
  final Color tint;

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    final fade = 1 - lift * .65;
    void softOval(Offset center, double width, double height, double opacity) {
      c.save();
      c.translate(center.dx, center.dy);
      c.scale(width / 2, height / 2);
      c.drawCircle(Offset.zero, 1, Paint()..shader = RadialGradient(
        colors: [tint.withValues(alpha: opacity * fade),
          tint.withValues(alpha: opacity * fade * .33),
          tint.withValues(alpha: 0)],
        stops: const [0, .60, 1],
        radius: .5,
      ).createShader(const Rect.fromLTRB(-1, -1, 1, 1)));
      c.restore();
    }

    softOval(Offset(size.width * .54, size.height * .57),
      size.width * (.97 + lift * .03), size.height * (.90 + lift * .10), .40);
    for (final x in [.36, .64]) {
      softOval(Offset(size.width * x, size.height * .48),
        size.width * .29, size.height * .66, .35 * (1 - lift));
    }
  }

  @override
  bool shouldRepaint(covariant _PetFloorPainter old) =>
      old.lift != lift || old.tint != tint;
}

class PetPortrait extends StatelessWidget {
  const PetPortrait({super.key, this.kind = 'bunny', this.hat = false,
    this.bow = false, this.outfit = 'none', this.medal = false,
    this.headwear = PetHeadwear.none, this.neckwear = PetNeckwear.none,
    this.grounded = true, this.animatedFur, this.headOffset = Offset.zero});
  final Widget? animatedFur;
  final Offset headOffset;
  final String kind, outfit;
  final bool hat, bow, medal, grounded;
  final PetHeadwear headwear;
  final PetNeckwear neckwear;

  @override
  Widget build(BuildContext context) {
    final fit = _PetFit.of(kind);
    return AspectRatio(
      aspectRatio: 1,
      child: Stack(fit: StackFit.expand, children: [
        if (grounded)
          FractionallySizedBox(
            alignment: Alignment((fit.paws.dx / 300 - .5) * 4,
              (fit.paws.dy / 300 - .5) * (2 / .9)),
            widthFactor: fit.shadowWidth / 300, heightFactor: .10,
            child: const PetFloorContact(),
          ),
        animatedFur ?? Image.asset('assets/pets/$kind.webp', fit: BoxFit.contain,
          filterQuality: FilterQuality.medium, excludeFromSemantics: true),
        CustomPaint(painter: _PetClothes(kind: kind, outfit: outfit, medal: medal, headOffset: headOffset,
          headwear: hat && headwear == PetHeadwear.none ? PetHeadwear.bucket : headwear,
          neckwear: bow && neckwear == PetNeckwear.none ? PetNeckwear.bow : neckwear)),
      ]),
    );
  }
}

class _PetClothes extends CustomPainter {
  _PetClothes({required this.kind, required this.outfit, required this.medal,
    required this.headwear, required this.neckwear, required this.headOffset});
  final Offset headOffset;
  final String kind, outfit;
  final bool medal;
  final PetHeadwear headwear;
  final PetNeckwear neckwear;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 300, size.height / 300);
    final fit = _PetFit.of(kind);
    final neck = fit.neck;
    final scale = fit.accessoryScale;
    final garment = PetGarment.values.asNameMap()[outfit] ?? PetGarment.none;
    if (garment != PetGarment.none) drawShirt(canvas, fit, garment);
    if (neckwear == PetNeckwear.bow) {
      drawBow(canvas, neck.translate(0, 13), scale);
    } else if (neckwear != PetNeckwear.none) {
      drawNeckwear(canvas, neck.translate(0, 6), scale);
    }
    if (headwear == PetHeadwear.bucket) {
      drawHat(canvas, fit.hat + headOffset, fit.hatScale);
    } else if (headwear != PetHeadwear.none) {
      drawHeadwear(canvas, fit.hat + headOffset, fit.hatScale);
    }
    if (medal) drawMedal(canvas, neck.translate(0, math.min(fit.depth * .38, 31)), scale);
  }

  void drawShirt(Canvas c, _PetFit fit, PetGarment garment) {
    c.save();
    c.translate(fit.neck.dx, fit.neck.dy);
    c.scale(fit.width / 100, fit.depth / 90);
    final color = garment.color;
    final glossy = garment == PetGarment.raincoat;
    final knit = garment == PetGarment.knit;
    final denim = garment == PetGarment.denim;
    final vest = garment == PetGarment.explorer || garment == PetGarment.formal;
    final hem = glossy ? 89.0 : knit ? 86.0 : vest ? 82.0 : 83.0;
    final shadow = Color.lerp(color, const Color(0xff382b45), .52)!;
    final shade = Color.lerp(color, shadow, .58)!;
    final sheen = Color.lerp(color, const Color(0xfffff1d5), glossy ? .50 : .31)!;
    final seam = Paint()
      ..color = shadow.withValues(alpha: .74)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..strokeCap = StrokeCap.round;
    final stitch = Paint()
      ..color = const Color(0x84fff6dc)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;

    // The near sleeve of a turned pet is broader and lower. Offset all
    // seams and surface details by the same projection, not just the hem.
    Offset p(double x, double y) => Offset(
      x * (x < 0 ? fit.left : fit.right),
      y + x / 50 * fit.slant,
    );
    Path surface(void Function(
      void Function(double, double),
      void Function(double, double, double, double),
      void Function(double, double, double, double, double, double),
      void Function(double, double),
    ) commands, {bool close = true}) {
      final path = Path();
      commands(
        (x, y) { final a = p(x, y); path.moveTo(a.dx, a.dy); },
        (x, y, u, v) {
          final a = p(x, y), b = p(u, v);
          path.quadraticBezierTo(a.dx, a.dy, b.dx, b.dy);
        },
        (x, y, u, v, w, z) {
          final a = p(x, y), b = p(u, v), d = p(w, z);
          path.cubicTo(a.dx, a.dy, b.dx, b.dy, d.dx, d.dy);
        },
        (x, y) { final a = p(x, y); path.lineTo(a.dx, a.dy); },
      );
      return close ? (path..close()) : path;
    }
    void fill(Path shape, Gradient gradient) =>
      c.drawPath(shape, Paint()..shader = gradient.createShader(shape.getBounds()));
    void arc(double x, double y, double u, double v, double w, double z, Paint paint) {
      c.drawPath(surface((move, q, curve, line) { move(x, y); q(u, v, w, z); },
        close: false), paint);
    }

    // The paw sprites remain visible under the sleeve openings. Fabric wraps
    // down independently along the two forelegs instead of floating sideways.
    if (!vest) {
      final cuff = glossy ? 69.0 : knit ? 68.0 : 54.0;
      for (final side in [-1.0, 1.0]) {
        final near = side * fit.slant >= 0;
        final lower = cuff + (near ? 2 : -2);
        final sleeve = surface((move, q, curve, line) {
          move(22 * side, 5);
          curve(37 * side, 3, 46 * side, 13, 48 * side, 30);
          curve(50 * side, 40, 48 * side, lower - 10, 44 * side, lower - 2);
          q(35 * side, lower + 6, 26 * side, lower + 1);
          q(23 * side, lower - 5, 23 * side, 31);
          q(20 * side, 16, 22 * side, 5);
        });
        fill(sleeve, LinearGradient(
          begin: Alignment(-.86 * side, -.33), end: Alignment(side, .53),
          colors: [shadow, color, sheen, shade, shadow],
          stops: const [0, .17, .43, .75, 1],
        ));
        arc(side * 28, lower - 1, side * 37, lower + 1, side * 44, lower - 5, seam);
        arc(side * 29, lower - 5, side * 38, lower - 3, side * 45, lower - 9, stitch);
      }
    }

    final legCut = vest ? 32.0 : 36.0;
    final neckCurve = vest ? 31.0 : 25.0;
    final torso = surface((move, q, curve, line) {
      move(-24, 0);
      q(-21, 16, -7, 19);
      q(5, neckCurve, 23, 0);
      curve(30, 2, 36, 10, 37, 19);
      q(legCut - 5, 25, legCut - 8, 43);
      curve(legCut - 8, 59, legCut - 2, 70, legCut - 1, hem - 9);
      q(15, hem + 4, 2, hem);
      q(-19, hem + 2, -legCut, hem - 9);
      curve(-legCut - 1, 67, -legCut + 5, 56, -legCut + 7, 43);
      q(-legCut + 7, 27, -37, 20);
      curve(-35, 9, -31, 4, -24, 0);
    });
    fill(torso, LinearGradient(
      begin: const Alignment(-.95, -.22), end: const Alignment(.99, .33),
      colors: [shadow, shade, sheen, color, shade, shadow],
      stops: const [0, .13, .36, .59, .85, 1],
    ));

    c.save();
    c.clipPath(torso);
    fill(torso, RadialGradient(
      center: const Alignment(-.35, -.62), radius: 1.05,
      colors: [const Color(0xfffff6d9).withValues(alpha: glossy ? .45 : .20),
        const Color(0x00fff6d9)],
    ));
    fill(torso, LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [shadow.withValues(alpha: .68), shadow.withValues(alpha: .05),
        shadow.withValues(alpha: 0), shadow.withValues(alpha: .44)],
      stops: const [0, .23, .69, 1],
    ));
    final fold = Paint()
      ..style = PaintingStyle.stroke
      ..color = shadow.withValues(alpha: glossy ? .27 : .19)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    arc(-32, 48, -24, 54, -20, 69, fold);
    arc(31, 52, 21, 59, 17, 62, fold..strokeWidth = 2.4);
    arc(-25, 71, -19, 77, -9, 77, fold..strokeWidth = 1.8);

    if (knit || denim || garment == PetGarment.explorer) {
      final thread = Paint()
        ..style = PaintingStyle.stroke..strokeWidth = .86
        ..color = shade.withValues(alpha: knit ? .38 : .26);
      for (var y = 21.0; y < hem; y += knit ? 5.0 : 3.0) {
        arc(-35, y - 1, -1, y + 5, 36, y - 2, thread);
      }
      if (knit) {
        final loop = Paint()..style = PaintingStyle.stroke..strokeWidth = .78
          ..color = const Color(0x55fff6dc);
        for (var x = -27.0; x < 31; x += 5.7) {
          for (var y = 24.0; y < hem; y += 5) {
            arc(x - 1.6, y - 2, x, y + 3, x + 1.6, y - 2, loop);
          }
        }
      }
    } else if (glossy) {
      arc(-27, 29, -19, 46, -24, 54, Paint()
        ..style = PaintingStyle.stroke..strokeWidth = 4
        ..strokeCap = StrokeCap.round..color = const Color(0x56fff6dc));
    }

    final inside = surface((move, q, curve, line) {
      move(-28, 2);
      q(-15, 31, 2, 24);
      q(19, 22, 26, 0);
      q(16, 18, 2, 18);
      q(-12, 18, -28, 2);
    });
    fill(inside, LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [shadow, shade, sheen, shade],
      stops: const [0, .36, .76, 1],
    ));
    arc(-24, 4, -11, 31, 8, 22, seam..strokeWidth = 1.15);
    arc(8, 22, 20, 16, 23, 5, seam);
    arc(-legCut, hem - 13, 2, hem + 2, legCut, hem - 14, seam);
    arc(-legCut, hem - 9, 1, hem + 3, legCut, hem - 10, stitch);

    if (garment == PetGarment.mint || garment == PetGarment.coral) {
      _star(c, p(0, 51), 7.2, const Color(0xffffe9ac));
    } else if (!knit) {
      arc(0, 20, 3, 53, 1, hem, seam..strokeWidth = glossy ? 3.0 : 2.1);
      if (glossy) {
        for (var y = 26.0; y < hem - 3; y += 4) {
          c.drawLine(p(-1.5, y), p(2.0, y), stitch);
        }
        c.drawRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(center: p(1, 38), width: 7, height: 10),
          const Radius.circular(3)), Paint()..color = shadow);
      } else {
        for (var y = 39.0; y < hem - 2; y += 12) {
          c.drawCircle(p(2.7, y), 2.9, Paint()..color = shadow);
          c.drawCircle(p(2.2, y - .5), 1.6, Paint()..color = const Color(0xffe4c59f));
        }
      }
    }
    if (denim || garment == PetGarment.explorer) {
      for (final side in [-1.0, 1.0]) {
        final pocket = surface((move, q, curve, line) {
          move(side * 11, 40);
          q(side * 18, 41, side * 26, 38);
          line(side * 25, 55);
          q(side * 17, 61, side * 11, 55);
        });
        fill(pocket, LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [color, shade],
        ));
        c.drawPath(pocket, stitch);
        arc(side * 12, 45, side * 18, 46, side * 24, 42, seam..strokeWidth = 1);
      }
    }
    if (garment == PetGarment.formal) {
      for (final side in [-1.0, 1.0]) {
        final lapel = surface((move, q, curve, line) {
          move(side * 24, 0);
          q(side * 31, 7, side * 26, 17);
          line(side * 16, 21);
          line(side * 23, 26);
          q(side * 10, 37, 0, 46);
          q(side * 9, 31, side * 12, 19);
        });
        fill(lapel, LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [sheen, shadow],
        ));
        c.drawPath(lapel, stitch..color = const Color(0x5bf1c1d7));
      }
    }
    c.restore();
    c.restore();
  }

  void drawHeadwear(Canvas c, Offset brim, double scale) {
    c.save();
    c.translate(brim.dx, brim.dy);
    final crownHeight = switch (headwear) {
      PetHeadwear.beanie => 49.0,
      PetHeadwear.beret => 35.0,
      _ => 30.0,
    };
    c.scale(scale, math.min(scale, (brim.dy - 2) / crownHeight));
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
  bool shouldRepaint(covariant _PetClothes old)=>old.kind!=kind||old.headwear!=headwear||old.neckwear!=neckwear||old.outfit!=outfit||old.medal!=medal||old.headOffset!=headOffset;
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
