import 'dart:async';

import 'package:flutter/material.dart';

/// A small, touchable diorama that uses the family's real listing photo.
///
/// The depth comes from perspective, separate shaded surfaces, and a grounded
/// pedestal. This is not a reconstruction of parts the camera could not see.
class ShopPhotoMiniature extends StatefulWidget {
  const ShopPhotoMiniature({
    super.key,
    required this.title,
    required this.path,
    required this.loadPhoto,
    required this.onOpen,
  });

  final String title;
  final String? path;
  final Future<String> Function(String) loadPhoto;
  final VoidCallback onOpen;

  @override
  State<ShopPhotoMiniature> createState() => _ShopPhotoMiniatureState();
}

class _ShopPhotoMiniatureState extends State<ShopPhotoMiniature> {
  Future<String>? _photo;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ShopPhotoMiniature oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _load();
  }

  void _load() {
    final path = widget.path;
    _photo = path == null || path.isEmpty
        ? null
        : Future<String>.sync(() => widget.loadPhoto(path));
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final cacheWidth = (148 * MediaQuery.devicePixelRatioOf(context))
        .ceil()
        .clamp(148, 640)
        .toInt();
    final label = widget.title.trim();
    return Semantics(
      label: label.isEmpty ? 'Відкрити іграшку' : 'Відкрити іграшку: $label',
      button: true,
      onTap: widget.onOpen,
      child: Tooltip(
        message: 'Відкрити іграшку',
        excludeFromSemantics: true,
        child: SizedBox(
          width: 96,
          height: 98,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              excludeFromSemantics: true,
              borderRadius: BorderRadius.circular(16),
              onTap: widget.onOpen,
              onHighlightChanged: reduced
                  ? null
                  : (pressed) {
                      if (mounted) setState(() => _pressed = pressed);
                    },
              child: ExcludeSemantics(
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: CustomPaint(painter: _PedestalPainter()),
                    ),
                    Positioned(
                      top: 4,
                      left: 15,
                      right: 15,
                      height: 72,
                      child: TweenAnimationBuilder<double>(
                        duration: reduced
                            ? Duration.zero
                            : const Duration(milliseconds: 170),
                        curve: Curves.easeOutCubic,
                        tween: Tween<double>(end: !reduced && _pressed ? 1 : 0),
                        builder: (context, value, child) => Transform(
                          alignment: Alignment.bottomCenter,
                          transformHitTests: false,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, .002)
                            ..rotateX(-.07 + .18 * value)
                            ..rotateY(-.24 + .39 * value),
                          child: child,
                        ),
                        child: _PhotoFrame(
                          child: FutureBuilder<String>(
                            key: ValueKey(widget.path),
                            future: _photo,
                            builder: (context, snapshot) {
                              final url = snapshot.data;
                              if (snapshot.connectionState !=
                                      ConnectionState.done ||
                                  url == null ||
                                  url.isEmpty) {
                                return const _ToyPlaceholder();
                              }
                              return Image.network(
                                url,
                                key: const ValueKey('shop-miniature-photo'),
                                fit: BoxFit.contain,
                                cacheWidth: cacheWidth,
                                excludeFromSemantics: true,
                                errorBuilder: (_, __, ___) =>
                                    const _ToyPlaceholder(),
                                frameBuilder: (context, child, frame, sync) =>
                                    sync || frame != null
                                    ? child
                                    : const _ToyPlaceholder(),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(13),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xfff6fff8), Color(0xff92b5ab), Color(0xff314b58)],
        stops: [0, .61, 1],
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x66452f50),
          blurRadius: 8,
          offset: Offset(3, 5),
        ),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 6, 5),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-.28, -.46),
              colors: [Color(0xfffff3d7), Color(0xffd5ede8), Color(0xff9dbcc6)],
              radius: 1.15,
            ),
          ),
          child: child,
        ),
      ),
    ),
  );
}

class _ToyPlaceholder extends StatelessWidget {
  const _ToyPlaceholder();

  @override
  Widget build(BuildContext context) => const Center(
    child: Icon(
      Icons.toys_rounded,
      key: ValueKey('shop-miniature-placeholder'),
      size: 29,
      color: Color(0xff435c71),
    ),
  );
}

class _PedestalPainter extends CustomPainter {
  const _PedestalPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 96, size.height / 98);
    final paint = Paint();
    final shadow = Rect.fromCenter(
      center: const Offset(48, 87),
      width: 93,
      height: 20,
    );
    paint.shader = const RadialGradient(
      colors: [Color(0x9e293846), Color(0x48293846), Color(0x00293846)],
      stops: [0, .52, 1],
    ).createShader(shadow);
    canvas.drawOval(shadow, paint);

    final wall = Rect.fromLTWH(9, 72, 78, 19);
    paint.shader = const LinearGradient(
      colors: [Color(0xff2b6271), Color(0xff58a499), Color(0xff31546a)],
      stops: [0, .48, 1],
    ).createShader(wall);
    final side = Path()
      ..moveTo(9, 75)
      ..quadraticBezierTo(8, 79, 11, 83)
      ..cubicTo(22, 94, 73, 94, 85, 83)
      ..quadraticBezierTo(88, 79, 87, 75)
      ..close();
    canvas.drawPath(side, paint);

    final top = Rect.fromLTWH(9, 64, 78, 23);
    paint.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xffffecaa), Color(0xffb8dfc8), Color(0xff608b98)],
      stops: [0, .57, 1],
    ).createShader(top);
    canvas.drawOval(top, paint);
    paint
      ..shader = null
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xbffff4d1);
    canvas.drawArc(top.deflate(1), .22, 2.6, false, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PedestalPainter oldDelegate) => false;
}
