import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _Piece {
  pet('Улюбленець', Icons.pets, Color(0xFFFFDFC3), Offset(.5, .72)),
  lamp('Лампа', Icons.light_rounded, Color(0xFFFFE4A0), Offset(.18, .58)),
  plant('Вазон', Icons.yard_rounded, Color(0xFFD2E9C8), Offset(.82, .59)),
  chest(
      'Скриня', Icons.inventory_2_rounded, Color(0xFFE2D5FB), Offset(.74, .84));

  const _Piece(this.label, this.icon, this.colour, this.start);
  final String label;
  final IconData icon;
  final Color colour;
  final Offset start;
}

enum _Walls {
  mint('М’ята', Color(0xFFC5EBDD)),
  peach('Персик', Color(0xFFFFD3BB)),
  lilac('Бузок', Color(0xFFDFD4F8));

  const _Walls(this.label, this.colour);
  final String label;
  final Color colour;
}

class PlayroomScreen extends StatefulWidget {
  const PlayroomScreen({super.key, required this.pet});
  final Widget pet;

  @override
  State<PlayroomScreen> createState() => _PlayroomScreenState();
}

class _PlayroomScreenState extends State<PlayroomScreen> {
  static const storageKey = 'toytown.playroom.v1';
  static const pieceSize = 54.0;
  final storage = SharedPreferencesAsync();
  final positions = {for (final piece in _Piece.values) piece: piece.start};
  final stage = GlobalKey();
  static Future<void> writes = Future.value();
  _Walls walls = _Walls.mint;
  _Piece? selected;
  bool ready = false;
  bool saveFailed = false;

  @override
  void initState() {
    super.initState();
    restore();
  }

  double bounded(double value, double min, double max) =>
      value.isFinite ? value.clamp(min, max).toDouble() : min;

  Offset roomPosition(double x, double y) =>
      Offset(bounded(x, .13, .87), bounded(y, .48, .87));

  Future<void> restore() async {
    try {
      await writes;
      final raw = await storage.getString(storageKey);
      if (raw != null) {
        final data = jsonDecode(raw);
        if (data is Map<String, dynamic>) {
          walls = _Walls.values.firstWhere(
            (wall) => wall.name == data['walls'],
            orElse: () => _Walls.mint,
          );
          for (final piece in _Piece.values) {
            final saved = data[piece.name];
            if (saved is List &&
                saved.length == 2 &&
                saved[0] is num &&
                saved[1] is num) {
              positions[piece] = roomPosition(
                (saved[0] as num).toDouble(),
                (saved[1] as num).toDouble(),
              );
            }
          }
        }
      }
    } catch (_) {
      // Defaults remain usable when stored preferences cannot be read.
    }
    if (mounted) setState(() => ready = true);
  }

  void save() {
    final snapshot = jsonEncode({
      'walls': walls.name,
      for (final entry in positions.entries)
        entry.key.name: [entry.value.dx, entry.value.dy],
    });
    writes = writes.then((_) async {
      try {
        await storage.setString(storageKey, snapshot);
        if (mounted && saveFailed) setState(() => saveFailed = false);
      } catch (_) {
        if (mounted) setState(() => saveFailed = true);
      }
    });
  }

  void place(_Piece piece, Offset position) {
    setState(() {
      positions[piece] = roomPosition(position.dx, position.dy);
      selected = null;
    });
    save();
  }

  void placeAt(_Piece piece, Offset screenPoint) {
    final box = stage.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final point = box.globalToLocal(screenPoint);
    place(piece, Offset(point.dx / box.size.width, point.dy / box.size.height));
  }

  void reset() {
    setState(() {
      walls = _Walls.mint;
      selected = null;
      for (final piece in _Piece.values) {
        positions[piece] = piece.start;
      }
    });
    save();
  }

  Widget pieceView(_Piece piece, {bool marked = false}) => Container(
        width: pieceSize,
        height: pieceSize,
        decoration: BoxDecoration(
          color: piece.colour,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
              color: marked ? const Color(0xFF4B4079) : Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(
                color: Color(0x280D2033), blurRadius: 7, offset: Offset(0, 4))
          ],
        ),
        alignment: Alignment.center,
        child: piece == _Piece.pet
            ? Padding(padding: const EdgeInsets.all(3), child: widget.pet)
            : Icon(piece.icon, size: 31, color: const Color(0xFF44365C)),
      );

  Widget room() => AspectRatio(
        aspectRatio: 1.19,
        child: LayoutBuilder(builder: (context, constraints) {
          final size = constraints.biggest;
          return ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: DragTarget<_Piece>(
              key: stage,
              onAcceptWithDetails: (details) =>
                  placeAt(details.data, details.offset),
              builder: (context, _, __) => Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) {
                      final piece = selected;
                      if (piece != null) placeAt(piece, details.globalPosition);
                    },
                    child: CustomPaint(painter: _RoomPainter(walls.colour)),
                  ),
                  for (final piece in _Piece.values)
                    Positioned(
                      left: positions[piece]!.dx * size.width - pieceSize / 2,
                      top: positions[piece]!.dy * size.height - pieceSize / 2,
                      child: Draggable<_Piece>(
                        data: piece,
                        maxSimultaneousDrags: 1,
                        dragAnchorStrategy: pointerDragAnchorStrategy,
                        feedback: Transform.translate(
                          offset: const Offset(-pieceSize / 2, -pieceSize / 2),
                          child: pieceView(piece, marked: true),
                        ),
                        childWhenDragging:
                            Opacity(opacity: .3, child: pieceView(piece)),
                        child: Semantics(
                          label: piece.label,
                          selected: selected == piece,
                          child: Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              key: ValueKey('playroom-${piece.name}'),
                              borderRadius: BorderRadius.circular(17),
                              onTap: () => setState(() => selected = piece),
                              child:
                                  pieceView(piece, marked: selected == piece),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        }),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFFFF8EE),
        appBar: AppBar(
          title: const Text('Ігрова кімната'),
          actions: [
            IconButton(
              tooltip: 'Початкове оформлення',
              onPressed: ready ? reset : null,
              icon: const Icon(Icons.restart_alt_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: !ready
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    room(),
                    const SizedBox(height: 12),
                    Text(selected == null
                        ? 'Перетягни предмет або торкнися його, а тоді місця в кімнаті.'
                        : '${selected!.label} · обери місце в кімнаті.'),
                    if (selected case final piece?)
                      Wrap(
                        spacing: 6,
                        children: [
                          TextButton(
                              onPressed: () =>
                                  place(piece, const Offset(.2, .73)),
                              child: const Text('Ліворуч')),
                          TextButton(
                              onPressed: () =>
                                  place(piece, const Offset(.5, .73)),
                              child: const Text('По центру')),
                          TextButton(
                              onPressed: () =>
                                  place(piece, const Offset(.8, .73)),
                              child: const Text('Праворуч')),
                        ],
                      ),
                    const SizedBox(height: 18),
                    Text('Колір стін',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final wall in _Walls.values)
                          ChoiceChip(
                            avatar: CircleAvatar(backgroundColor: wall.colour),
                            label: Text(wall.label),
                            selected: walls == wall,
                            onSelected: (_) {
                              setState(() => walls = wall);
                              save();
                            },
                          ),
                      ],
                    ),
                    if (saveFailed)
                      TextButton(
                          onPressed: save,
                          child: const Text('Повторити збереження кімнати')),
                  ],
                ),
        ),
      );
}

class _RoomPainter extends CustomPainter {
  const _RoomPainter(this.wall);
  final Color wall;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 360, size.height / 300);
    final brush = Paint();
    canvas.drawRect(const Rect.fromLTWH(0, 0, 360, 300), brush..color = wall);
    canvas.drawPath(
      Path()
        ..moveTo(0, 158)
        ..lineTo(360, 158)
        ..lineTo(360, 300)
        ..lineTo(0, 300)
        ..close(),
      brush..color = const Color(0xFFFFDCA8),
    );
    canvas.drawLine(
        const Offset(0, 158),
        const Offset(360, 158),
        brush
          ..color = const Color(0xFFFCF4E8)
          ..strokeWidth = 7);
    brush
      ..color = const Color(0xFFEAC58C)
      ..strokeWidth = 1.5;
    for (final y in [183.0, 215.0, 255.0]) {
      canvas.drawLine(Offset(0, y), Offset(360, y), brush);
    }
    canvas.drawOval(const Rect.fromLTWH(69, 182, 222, 98),
        brush..color = const Color(0xFFE9A3A3));
    canvas.drawOval(const Rect.fromLTWH(78, 190, 204, 82),
        brush..color = const Color(0xFFFFC7C5));
    const window = Rect.fromLTWH(118, 23, 124, 108);
    canvas.drawRRect(RRect.fromRectAndRadius(window, const Radius.circular(19)),
        brush..color = const Color(0xFFFBF3E9));
    canvas.drawRRect(
        RRect.fromRectAndRadius(window.deflate(8), const Radius.circular(11)),
        brush..color = const Color(0xFFBEE5FA));
    canvas.drawCircle(
        const Offset(206, 57), 15, brush..color = const Color(0xFFFFDB79));
    brush
      ..color = const Color(0xFFFAF2E8)
      ..strokeWidth = 5;
    canvas.drawLine(const Offset(180, 28), const Offset(180, 126), brush);
    canvas.drawLine(const Offset(123, 78), const Offset(237, 78), brush);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RoomPainter oldDelegate) => oldDelegate.wall != wall;
}
