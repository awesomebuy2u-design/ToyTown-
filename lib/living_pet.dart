import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// An articulated texture, not a flat widget transform. Each species has
/// different facial landmarks. The feet remain fixed in texture space.
class LivingPetFur extends StatefulWidget {
  const LivingPetFur({
    super.key,
    required this.kind,
    required this.look,
    required this.blink,
    required this.ears,
    required this.nod,
  });

  final String kind;
  final double look, blink, ears, nod;

  @override
  State<LivingPetFur> createState() => _LivingPetFurState();
}

class _LivingPetFurState extends State<LivingPetFur> {
  ImageStream? _stream;
  ImageInfo? _info;
  late final _listener = ImageStreamListener(
    _receive,
    onError: (Object _, StackTrace? __) {},
  );

  AssetImage get _asset => AssetImage('assets/pets/${widget.kind}.webp');

  void _receive(ImageInfo info, bool synchronous) {
    final old = _info;
    setState(() => _info = info);
    old?.dispose();
  }

  void _resolve() {
    final stream = _asset.resolve(createLocalImageConfiguration(context));
    if (_stream?.key == stream.key) return;
    _stream?.removeListener(_listener);
    _info?.dispose();
    _info = null;
    _stream = stream..addListener(_listener);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant LivingPetFur oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind) _resolve();
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _info?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _info?.image;
    if (image == null) {
      return Image(
        image: _asset,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      );
    }
    return CustomPaint(
      painter: _FurPainter(
        image,
        widget.kind,
        widget.look,
        widget.blink,
        widget.ears,
        widget.nod,
      ),
      willChange: true,
    );
  }
}

class _Face {
  const _Face(
    this.left,
    this.right,
    this.center,
    this.headWidth,
    this.headHeight,
    this.earBottom,
    this.eyeWidth,
    this.eyeHeight,
  );

  final Offset left, right, center;
  final double headWidth, headHeight, earBottom, eyeWidth, eyeHeight;

  static const poses = {
    'dog': _Face(
      Offset(127, 65),
      Offset(174, 65),
      Offset(150, 71),
      90,
      67,
      120,
      13,
      10,
    ),
    'cat': _Face(
      Offset(129, 83),
      Offset(181, 81),
      Offset(153, 83),
      89,
      72,
      70,
      16,
      12,
    ),
    'bunny': _Face(
      Offset(124, 133),
      Offset(176, 133),
      Offset(150, 137),
      84,
      66,
      103,
      14,
      13,
    ),
    'capybara': _Face(
      Offset(116, 53),
      Offset(189, 51),
      Offset(150, 76),
      94,
      74,
      49,
      11,
      9,
    ),
  };
}

class _FurPainter extends CustomPainter {
  _FurPainter(
    this.image,
    this.kind,
    this.look,
    this.blink,
    this.ears,
    this.nod,
  );
  final ui.Image image;
  final String kind;
  final double look, blink, ears, nod;
  static const _side = 51;
  static final _indices = Uint16List.fromList([
    for (int j = 0; j < _side - 1; j++)
      for (int i = 0; i < _side - 1; i++) ...[
        j * _side + i,
        j * _side + i + 1,
        (j + 1) * _side + i,
        j * _side + i + 1,
        (j + 1) * _side + i + 1,
        (j + 1) * _side + i,
      ],
  ]);
  static final _matrix = Matrix4.identity().storage;

  static double _falloff(double value) {
    final t = (1 - value.abs()).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final face = _Face.poses[kind] ?? _Face.poses['dog']!;
    final positions = Float32List(_side * _side * 2);
    final texture = Float32List(positions.length);
    final rightness = look * 8;
    for (int j = 0; j < _side; j++) {
      final v = j / (_side - 1);
      final y = v * 300;
      final headY = _falloff((y - face.center.dy) / face.headHeight);
      final earY = _falloff(y / face.earBottom);
      final leftY = y - face.left.dy;
      final rightY = y - face.right.dy;
      final lidLeft = blink * _falloff(leftY / (face.eyeHeight * 2.6));
      final lidRight = blink * _falloff(rightY / (face.eyeHeight * 2.6));
      for (int i = 0; i < _side; i++) {
        final u = i / (_side - 1);
        final x = u * 300;
        final distance = (x - face.center.dx) / face.headWidth;
        final headX = _falloff(distance);
        final faceWeight = headX * headY;
        final earWeight = earY * _falloff((distance.abs() - .51) / .48);
        final dx = rightness * (faceWeight + .24 * earWeight) +
            ears * earWeight * distance * 19;
        final dy = nod * 6 * faceWeight +
            look * distance * 5 * headY -
            leftY *
                lidLeft *
                _falloff((x - face.left.dx) / (face.eyeWidth * 1.9)) -
            rightY *
                lidRight *
                _falloff((x - face.right.dx) / (face.eyeWidth * 1.9));
        final index = (j * _side + i) * 2;
        // Fade at the boundaries, which are transparent on these sprites.
        final edge = i == 0 || i == _side - 1 || j == 0 || j == _side - 1;
        positions[index] = (x + (edge ? 0 : dx)) * size.width / 300;
        positions[index + 1] = (y + (edge ? 0 : dy)) * size.height / 300;
        texture[index] = u * image.width;
        texture[index + 1] = v * image.height;
      }
    }
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: texture,
      indices: _indices,
    );
    final shader = ui.ImageShader(
      image,
      ui.TileMode.clamp,
      ui.TileMode.clamp,
      _matrix,
      filterQuality: FilterQuality.low,
    );
    try {
      canvas.drawVertices(
          vertices,
          BlendMode.src,
          Paint()
            ..isAntiAlias = false
            ..shader = shader);
    } finally {
      vertices.dispose();
      shader.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _FurPainter old) =>
      old.image != image ||
      old.kind != kind ||
      old.look != look ||
      old.blink != blink ||
      old.ears != ears ||
      old.nod != nod;
}
