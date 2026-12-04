import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dimensional_toy.dart';

enum _Piece {
  pet('Улюбленець', Icons.pets, Color(0xFFFFDFC3), Offset(.5, .72)),
  lamp('Лампа', Icons.light_rounded, Color(0xFFFFE4A0), Offset(.18, .58)),
  plant('Вазон', Icons.yard_rounded, Color(0xFFD2E9C8), Offset(.82, .59)),
  chest(
    'Скриня',
    Icons.inventory_2_rounded,
    Color(0xFFE2D5FB),
    Offset(.74, .84),
  );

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

enum _RoomToy {
  ball('М’яч', Icons.sports_basketball_rounded, Color(0xFFFFA451)),
  train('Потяг', Icons.train_rounded, Color(0xFF8AC8FF)),
  blocks('Кубики', Icons.widgets_rounded, Color(0xFFD5B2FA));

  const _RoomToy(this.label, this.icon, this.colour);
  final String label;
  final IconData icon;
  final Color colour;
}

enum _Flower {
  daisy('Ромашка', Color(0xFFFFFFFF)),
  poppy('Мак', Color(0xFFEC665B)),
  cornflower('Волошка', Color(0xFF8076E2));

  const _Flower(this.label, this.colour);
  final String label;
  final Color colour;
}

class PlayroomScreen extends StatefulWidget {
  const PlayroomScreen({super.key, required this.pet, this.onPlayWithToy});
  final Widget pet;
  final VoidCallback? onPlayWithToy;

  @override
  State<PlayroomScreen> createState() => _PlayroomScreenState();
}

class _PlayroomScreenState extends State<PlayroomScreen> {
  static const storageKey = 'toytown.playroom.v1';
  static const pieceSize = 54.0;
  static const toySize = 48.0;
  final storage = SharedPreferencesAsync();
  final positions = {for (final piece in _Piece.values) piece: piece.start};
  final stage = GlobalKey();
  static Future<void>? pendingWrite;
  _Walls walls = _Walls.mint;
  _Piece? selected;
  bool ready = false;
  bool saveFailed = false;
  bool playing = false;
  bool lampOn = false;
  bool chestOpen = false;
  int watering = 0;
  _Flower flower = _Flower.daisy;
  final windowsill = <_Flower>[];
  bool tendingPlant = false;
  int petHops = 0;
  final floorToys = <_RoomToy, Offset>{};
  _RoomToy? activeToy;
  _RoomToy? selectedToy;
  _RoomToy? toyNearPet;
  String? playMessage;

  @override
  void initState() {
    super.initState();
    restore();
  }

  double bounded(double value, double min, double max) =>
      value.isFinite ? value.clamp(min, max).toDouble() : min;

  Offset roomPosition(double x, double y) =>
      Offset(bounded(x, .13, .87), bounded(y, .48, .87));

  Offset floorPosition(double x, double y) =>
      Offset(bounded(x, .13, .87), bounded(y, .65, .86));

  Future<void> restore() async {
    try {
      await pendingWrite;
      final raw = await storage.getString(storageKey);
      if (raw != null) {
        final data = jsonDecode(raw);
        if (data is Map<String, dynamic>) {
          walls = _Walls.values.firstWhere(
            (wall) => wall.name == data['walls'],
            orElse: () => _Walls.mint,
          );
          lampOn = data['lampOn'] == true;
          final savedWatering = data['watering'];
          if (savedWatering is int) watering = savedWatering.clamp(0, 3);
          flower = _Flower.values.firstWhere(
            (item) => item.name == data['flower'],
            orElse: () => _Flower.daisy,
          );
          final savedFlowers = data['windowsill'];
          if (savedFlowers is List) {
            for (final name in savedFlowers.take(3)) {
              for (final item in _Flower.values) {
                if (item.name == name) windowsill.add(item);
              }
            }
          }
          final savedToys = data['floorToys'];
          for (final item in _RoomToy.values) {
            final saved = savedToys is Map ? savedToys[item.name] : null;
            if (saved is List &&
                saved.length == 2 &&
                saved[0] is num &&
                saved[1] is num) {
              floorToys[item] = floorPosition(
                (saved[0] as num).toDouble(),
                (saved[1] as num).toDouble(),
              );
            } else if (savedToys == null && item.name == data['toy']) {
              // Preserve the toy and its original position from old room saves.
              floorToys[item] = const Offset(.24, .77);
            }
            if (item.name == data['toy'] && floorToys.containsKey(item)) {
              activeToy = item;
            }
          }
          activeToy ??= floorToys.isEmpty ? null : floorToys.keys.first;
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
      'lampOn': lampOn,
      'watering': watering,
      'flower': flower.name,
      'windowsill': [for (final item in windowsill) item.name],
      'toy': activeToy?.name,
      'floorToys': {
        for (final entry in floorToys.entries)
          entry.key.name: [entry.value.dx, entry.value.dy],
      },
      for (final entry in positions.entries)
        entry.key.name: [entry.value.dx, entry.value.dy],
    });
    final previous = pendingWrite;
    late final Future<void> write;
    write = Future<void>.microtask(() async {
      try {
        await previous;
        await storage.setString(storageKey, snapshot);
        if (mounted && saveFailed) setState(() => saveFailed = false);
      } catch (_) {
        if (mounted) setState(() => saveFailed = true);
      } finally {
        if (identical(pendingWrite, write)) pendingWrite = null;
      }
    });
    pendingWrite = write;
  }

  void place(_Piece piece, Offset position) {
    setState(() {
      positions[piece] = roomPosition(position.dx, position.dy);
      selected = null;
    });
    save();
  }

  void placeAt(Object item, Offset screenPoint) {
    final box = stage.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || box.size.isEmpty) return;
    final point = box.globalToLocal(screenPoint);
    final position = Offset(
      point.dx / box.size.width,
      point.dy / box.size.height,
    );
    if (item is _Piece) {
      place(item, position);
    } else if (item is _RoomToy && floorToys.containsKey(item)) {
      setState(() {
        floorToys[item] = floorPosition(position.dx, position.dy);
        if (toyNearPet == item) toyNearPet = null;
        selectedToy = null;
        playMessage = '${item.label} · на підлозі';
      });
      save();
    }
  }

  void takeFromChest(_RoomToy item) {
    if (floorToys.containsKey(item)) return;
    const spots = [Offset(.24, .77), Offset(.39, .86), Offset(.67, .69)];
    final position = spots.firstWhere(
      (spot) =>
          floorToys.values.every((other) => (spot - other).distance > .17),
      orElse: () => spots[item.index],
    );
    setState(() {
      floorToys[item] = position;
      activeToy = item;
      toyNearPet = null;
      playMessage = 'Перетягни іграшку або підкоти її до улюбленця.';
    });
    save();
  }

  void putAway(_RoomToy item) {
    if (!floorToys.containsKey(item)) return;
    setState(() {
      floorToys.remove(item);
      if (activeToy == item)
        activeToy = floorToys.isEmpty ? null : floorToys.keys.first;
      if (selectedToy == item) selectedToy = null;
      if (toyNearPet == item) toyNearPet = null;
      playMessage = 'Іграшку повернуто у скриню';
    });
    save();
  }

  void reset() {
    setState(() {
      walls = _Walls.mint;
      selected = null;
      lampOn = false;
      chestOpen = false;
      watering = 0;
      flower = _Flower.daisy;
      windowsill.clear();
      tendingPlant = false;
      petHops = 0;
      floorToys.clear();
      activeToy = null;
      selectedToy = null;
      toyNearPet = null;
      playMessage = null;
      for (final piece in _Piece.values) {
        positions[piece] = piece.start;
      }
    });
    save();
  }

  void playWith(_Piece piece) {
    tendingPlant = piece == _Piece.plant;
    switch (piece) {
      case _Piece.pet:
        setState(() {
          petHops++;
          playMessage = 'Улюбленець радіє!';
        });
      case _Piece.lamp:
        setState(() {
          lampOn = !lampOn;
          playMessage = lampOn ? 'Лампа світиться' : 'Лампа вимкнена';
        });
        save();
      case _Piece.plant:
        setState(() {
          if (watering < 3) watering++;
          playMessage = watering == 3
              ? 'Вазон розквітнув!'
              : 'Вазон полито · $watering із 3';
        });
        save();
      case _Piece.chest:
        setState(() {
          chestOpen = !chestOpen;
          playMessage =
              chestOpen ? 'Обери іграшку зі скрині' : 'Скриню закрито';
        });
    }
  }

  void pickFlower() {
    if (watering != 3) return;
    setState(() {
      if (windowsill.length == 3) windowsill.removeAt(0);
      windowsill.add(flower);
      watering = 0;
      playMessage = 'Квітка на підвіконні! Обери наступну рослину.';
    });
    save();
  }

  IconData pieceIcon(_Piece piece) => switch (piece) {
        _Piece.lamp when lampOn => Icons.lightbulb_rounded,
        _Piece.plant when watering == 3 => Icons.local_florist_rounded,
        _Piece.plant when watering > 0 => Icons.eco_rounded,
        _Piece.chest when chestOpen => Icons.toys_rounded,
        _ => piece.icon,
      };

  String pieceLabel(_Piece piece) => !playing
      ? piece.label
      : switch (piece) {
          _Piece.pet => 'Погладити улюбленця',
          _Piece.lamp => lampOn ? 'Вимкнути лампу' : 'Увімкнути лампу',
          _Piece.plant => 'Полити вазон',
          _Piece.chest => chestOpen ? 'Закрити скриню' : 'Відкрити скриню',
        };

  Widget roomItem(_Piece piece) {
    final focused = selected == piece;
    final tile = Semantics(
      label: pieceLabel(piece),
      selected: focused,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('playroom-${piece.name}'),
          borderRadius: BorderRadius.circular(17),
          onTap: () {
            if (playing) {
              playWith(piece);
            } else {
              setState(() {
                selected = piece;
                selectedToy = null;
              });
            }
          },
          child: pieceView(piece, marked: focused),
        ),
      ),
    );
    if (playing) {
      if (piece != _Piece.pet ||
          petHops == 0 ||
          MediaQuery.disableAnimationsOf(context)) return tile;
      return TweenAnimationBuilder<double>(
        key: ValueKey(petHops),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        builder: (_, progress, child) => Transform.translate(
          offset: Offset(0, -12 * math.sin(progress * math.pi)),
          child: child,
        ),
        child: tile,
      );
    }
    return Draggable<_Piece>(
      data: piece,
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Transform.translate(
        offset: const Offset(-pieceSize / 2, -pieceSize / 2),
        child: pieceView(piece, marked: true),
      ),
      childWhenDragging: Opacity(opacity: .3, child: pieceView(piece)),
      child: tile,
    );
  }

  Widget pieceView(_Piece piece, {bool marked = false}) => Container(
        width: pieceSize,
        height: pieceSize,
        decoration: BoxDecoration(
          color: piece.colour,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: marked ? const Color(0xFF4B4079) : Colors.white,
            width: 3,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x280D2033),
              blurRadius: 7,
              offset: Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: piece == _Piece.pet
            ? Padding(padding: const EdgeInsets.all(3), child: widget.pet)
            : Icon(pieceIcon(piece), size: 31, color: const Color(0xFF44365C)),
      );

  void moveToy(_RoomToy item) {
    final goingToPet = toyNearPet != item;
    setState(() {
      activeToy = item;
      toyNearPet = goingToPet ? item : null;
      if (goingToPet) petHops++;
      playMessage = goingToPet
          ? 'Улюбленець грається з іграшкою!'
          : 'Іграшка знову на килимку.';
    });
    if (goingToPet) widget.onPlayWithToy?.call();
  }

  Widget toySprite(_RoomToy item, {bool marked = false}) => SizedBox.square(
        dimension: toySize,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: item.colour.withValues(alpha: .35),
            border: marked
                ? Border.all(color: const Color(0xFF4B4079), width: 2)
                : null,
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: DimensionalToy(icon: item.icon, color: item.colour),
          ),
        ),
      );

  Widget carpetToy(_RoomToy item, Size size) {
    final pet = positions[_Piece.pet]!;
    final rest = floorToys[item]!;
    final near = toyNearPet == item;
    final selectedHere = selectedToy == item;
    final targetX = pet.dx * size.width + (pet.dx < .32 ? toySize : -toySize);
    final targetY = pet.dy * size.height + 22;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final label = playing
        ? near
            ? 'Повернути на килимок'
            : 'Підкотити до улюбленця'
        : '${item.label} · пересунути';

    return AnimatedPositioned(
      key: ValueKey('playroom-floor-${item.name}'),
      duration: playing && !reducedMotion
          ? const Duration(milliseconds: 320)
          : Duration.zero,
      curve: Curves.easeOutCubic,
      left: (near ? targetX : rest.dx * size.width).clamp(
            toySize / 2,
            size.width - toySize / 2,
          ) -
          toySize / 2,
      top: (near ? targetY : rest.dy * size.height).clamp(
            toySize / 2,
            size.height - toySize / 2,
          ) -
          toySize / 2,
      width: toySize,
      height: toySize,
      child: SizedBox.expand(
        key: activeToy == item ? const ValueKey('playroom-carpet-toy') : null,
        child: Draggable<_RoomToy>(
          data: item,
          maxSimultaneousDrags: 1,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: Transform.translate(
            offset: const Offset(-toySize / 2, -toySize / 2),
            child: toySprite(item, marked: true),
          ),
          childWhenDragging: Opacity(opacity: .3, child: toySprite(item)),
          child: Semantics(
            label: '${item.label} на підлозі',
            selected: selectedHere,
            child: Tooltip(
              message: label,
              child: Material(
                type: MaterialType.transparency,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    if (playing) {
                      moveToy(item);
                    } else {
                      setState(() {
                        selected = null;
                        selectedToy = item;
                      });
                    }
                  },
                  child: toySprite(item, marked: selectedHere),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget room() => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: AspectRatio(
            aspectRatio: 1.19,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = constraints.biggest;
                return ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: DragTarget<Object>(
                    key: stage,
                    onWillAcceptWithDetails: (details) =>
                        details.data is _Piece || details.data is _RoomToy,
                    onAcceptWithDetails: (details) =>
                        placeAt(details.data, details.offset),
                    builder: (context, _, __) => Stack(
                      fit: StackFit.expand,
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          key: const ValueKey('playroom-floor'),
                          onTapUp: (details) {
                            final item = selected ?? selectedToy;
                            if (item != null)
                              placeAt(item, details.globalPosition);
                          },
                          child:
                              CustomPaint(painter: _RoomPainter(walls.colour)),
                        ),
                        if (windowsill.isNotEmpty)
                          Positioned(
                            left: size.width * .34,
                            width: size.width * .32,
                            top: size.height * .27,
                            height: size.height * .16,
                            child: IgnorePointer(
                              child: Semantics(
                                image: true,
                                label:
                                    'На підвіконні: ${windowsill.map((f) => f.label).join(', ')}',
                                child: CustomPaint(
                                  key: const ValueKey('playroom-windowsill'),
                                  painter:
                                      _WindowsillPainter(List.of(windowsill)),
                                ),
                              ),
                            ),
                          ),
                        if (lampOn)
                          Positioned(
                            left: positions[_Piece.lamp]!.dx * size.width - 80,
                            top: positions[_Piece.lamp]!.dy * size.height - 80,
                            child: IgnorePointer(
                              child: Container(
                                width: 160,
                                height: 160,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      Color(0xD9FFF4A3),
                                      Color(0x00FFF4A3)
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        for (final piece in _Piece.values)
                          Positioned(
                            left: positions[piece]!.dx * size.width -
                                pieceSize / 2,
                            top: positions[piece]!.dy * size.height -
                                pieceSize / 2,
                            child: roomItem(piece),
                          ),
                        for (final item in floorToys.keys)
                          carpetToy(item, size),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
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
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(
                              value: false, label: Text('Облаштувати')),
                          ButtonSegment(value: true, label: Text('Грати')),
                        ],
                        selected: {playing},
                        onSelectionChanged: (value) => setState(() {
                          playing = value.single;
                          tendingPlant = false;
                          selected = null;
                          selectedToy = null;
                          petHops = 0;
                          toyNearPet = null;
                          playMessage = null;
                        }),
                      ),
                    ),
                    const SizedBox(height: 12),
                    room(),
                    const SizedBox(height: 12),
                    if (playing) ...[
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          playMessage ??
                              (floorToys.isEmpty
                                  ? 'Відкрий скриню, щоб дістати іграшки.'
                                  : 'Торкнися іграшки, щоб підкотити її до улюбленця, або перетягни по підлозі.'),
                        ),
                      ),
                      if (tendingPlant && watering == 3)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.tonalIcon(
                            onPressed: pickFlower,
                            icon: const Icon(Icons.local_florist_outlined),
                            label: Text(
                              windowsill.length == 3
                                  ? 'Замінити найдавнішу квітку'
                                  : 'Поставити на підвіконня',
                            ),
                          ),
                        ),
                      if (watering == 0 &&
                          (tendingPlant || !chestOpen && playMessage == null))
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final seed in _Flower.values)
                              ChoiceChip(
                                label: Text(seed.label),
                                selected: flower == seed,
                                onSelected: (_) {
                                  setState(() {
                                    flower = seed;
                                    playMessage =
                                        '${seed.label} · полий вазон тричі.';
                                  });
                                  save();
                                },
                              ),
                          ],
                        ),
                      if (chestOpen)
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final item in _RoomToy.values)
                              ChoiceChip(
                                avatar: Icon(item.icon),
                                label: Text(item.label),
                                selected: floorToys.containsKey(item),
                                onSelected: (chosen) => chosen
                                    ? takeFromChest(item)
                                    : putAway(item),
                              ),
                          ],
                        ),
                    ] else ...[
                      Text(
                        selectedToy != null
                            ? '${selectedToy!.label} · торкнися місця на підлозі.'
                            : selected == null
                                ? 'Перетягни предмет або торкнися його, а тоді місця в кімнаті.'
                                : '${selected!.label} · обери місце в кімнаті.',
                      ),
                      if (selectedToy case final item?)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => putAway(item),
                            icon: const Icon(Icons.inventory_2_outlined),
                            label: const Text('Прибрати в скриню'),
                          ),
                        ),
                      if (selected case final piece?)
                        Wrap(
                          spacing: 6,
                          children: [
                            TextButton(
                              onPressed: () =>
                                  place(piece, const Offset(.2, .73)),
                              child: const Text('Ліворуч'),
                            ),
                            TextButton(
                              onPressed: () =>
                                  place(piece, const Offset(.5, .73)),
                              child: const Text('По центру'),
                            ),
                            TextButton(
                              onPressed: () =>
                                  place(piece, const Offset(.8, .73)),
                              child: const Text('Праворуч'),
                            ),
                          ],
                        ),
                      const SizedBox(height: 18),
                      Text(
                        'Колір стін',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final wall in _Walls.values)
                            ChoiceChip(
                              avatar:
                                  CircleAvatar(backgroundColor: wall.colour),
                              label: Text(wall.label),
                              selected: walls == wall,
                              onSelected: (_) {
                                setState(() => walls = wall);
                                save();
                              },
                            ),
                        ],
                      ),
                    ],
                    if (saveFailed)
                      TextButton(
                        onPressed: save,
                        child: const Text('Повторити збереження кімнати'),
                      ),
                  ],
                ),
        ),
      );
}

class _WindowsillPainter extends CustomPainter {
  const _WindowsillPainter(this.flowers);
  final List<_Flower> flowers;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 96, size.height / 44);
    final brush = Paint()..isAntiAlias = true;
    for (var i = 0; i < flowers.length; i++) {
      final x = 48.0 + (i - (flowers.length - 1) / 2) * 30;
      brush
        ..color = const Color(0xFF49714B)
        ..strokeWidth = 2.5;
      canvas.drawLine(Offset(x, 11), Offset(x, 35), brush);
      canvas.drawOval(Rect.fromLTWH(x, 20, 9, 5), brush);
      final flower = flowers[i];
      final petals = switch (flower) {
        _Flower.daisy => 9,
        _Flower.poppy => 4,
        _Flower.cornflower => 7,
      };
      canvas.save();
      canvas.translate(x, 11);
      brush.color = flower.colour;
      for (var j = 0; j < petals; j++) {
        canvas.drawOval(
          Rect.fromLTWH(
            flower == _Flower.poppy ? -5 : -3,
            -10,
            flower == _Flower.poppy ? 10 : 6,
            11,
          ),
          brush,
        );
        canvas.rotate(2 * math.pi / petals);
      }
      canvas.drawCircle(
        Offset.zero,
        3.2,
        brush..color = const Color(0xFFFFC54F),
      );
      canvas.restore();
      canvas.drawPath(
        Path()
          ..moveTo(x - 8, 30)
          ..lineTo(x + 8, 30)
          ..lineTo(x + 5, 42)
          ..lineTo(x - 5, 42)
          ..close(),
        brush..color = const Color(0xFFC67654),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WindowsillPainter oldDelegate) =>
      !listEquals(flowers, oldDelegate.flowers);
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
        ..strokeWidth = 7,
    );
    brush
      ..color = const Color(0xFFEAC58C)
      ..strokeWidth = 1.5;
    for (final y in [183.0, 215.0, 255.0]) {
      canvas.drawLine(Offset(0, y), Offset(360, y), brush);
    }
    canvas.drawOval(
      const Rect.fromLTWH(69, 182, 222, 98),
      brush..color = const Color(0xFFE9A3A3),
    );
    canvas.drawOval(
      const Rect.fromLTWH(78, 190, 204, 82),
      brush..color = const Color(0xFFFFC7C5),
    );
    const window = Rect.fromLTWH(118, 23, 124, 108);
    canvas.drawRRect(
      RRect.fromRectAndRadius(window, const Radius.circular(19)),
      brush..color = const Color(0xFFFBF3E9),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(window.deflate(8), const Radius.circular(11)),
      brush..color = const Color(0xFFBEE5FA),
    );
    canvas.drawCircle(
      const Offset(206, 57),
      15,
      brush..color = const Color(0xFFFFDB79),
    );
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
