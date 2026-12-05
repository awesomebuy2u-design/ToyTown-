import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'decor_room_art.dart';
import 'dimensional_toy.dart';
import 'playroom_prop.dart';
import 'world_art.dart';

enum _Piece {
  pet('Улюбленець', Offset(.5, .72)),
  lamp('Лампа', Offset(.18, .58)),
  plant('Вазон', Offset(.82, .59)),
  chest('Скриня', Offset(.74, .84));

  const _Piece(this.label, this.start);
  final String label;
  final Offset start;
}

enum _Walls {
  mint('М’ята', Color(0xFFC5EBDD)),
  peach('Персик', Color(0xFFFFD3BB)),
  lilac('Бузок', Color(0xFFDFD4F8)),
  space('Космос', Color(0xFF4A3C89));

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

typedef _PlayTarget = ({_RoomToy toy, Offset at});

enum _Flower {
  daisy('Ромашка', Color(0xFFFFFFFF)),
  poppy('Мак', Color(0xFFEC665B)),
  cornflower('Волошка', Color(0xFF8076E2));

  const _Flower(this.label, this.colour);
  final String label;
  final Color colour;
}

class PlayroomScreen extends StatefulWidget {
  const PlayroomScreen({
    super.key,
    required this.pet,
    this.onPlayWithToy,
    this.onTidyComplete,
  }) : initialPack = null,
       startsEvening = false,
       tidyChallenge = false;

  const PlayroomScreen.fitting({
    super.key,
    required this.pet,
    required DecorPack pack,
    required this.startsEvening,
  }) : initialPack = pack,
       onPlayWithToy = null,
       onTidyComplete = null,
       tidyChallenge = false;

  const PlayroomScreen.tidy({
    super.key,
    required this.pet,
    required this.onTidyComplete,
  }) : initialPack = null,
       startsEvening = false,
       onPlayWithToy = null,
       tidyChallenge = true;

  final Widget pet;
  final VoidCallback? onPlayWithToy, onTidyComplete;
  final bool tidyChallenge;
  final DecorPack? initialPack;
  final bool startsEvening;

  @override
  State<PlayroomScreen> createState() => _PlayroomScreenState();
}

class _PlayroomScreenState extends State<PlayroomScreen>
    with SingleTickerProviderStateMixin {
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
  late final AnimationController _roomWalk;
  Offset? _walkFrom, _walkTo, _stepMarker;
  bool _facesLeft = false;
  _PlayTarget? _playDestination;
  _RoomToy? _reactingToy;
  int _toyReaction = 0;

  Offset get _playPetPosition {
    final dest = _walkTo;
    final origin = _walkFrom;
    if (dest == null || origin == null) return positions[_Piece.pet]!;
    return Offset.lerp(origin, dest,
      Curves.easeInOutCubic.transform(_roomWalk.value))!;
  }

  void _forgetWalk() {
    _roomWalk.stop();
    _walkFrom = null;
    _walkTo = null;
    _stepMarker = null;
    _facesLeft = false;
    _playDestination = null;
    _reactingToy = null;
  }

  double _roomWalkPad(Size size) =>
      ((roomPetSize / 2 + 3) / size.width).clamp(.10, .36).toDouble();

  void _walkToFloor(Offset local, Size size) {
    // The selected point is the paws' destination, not the sprite's center.
    if (local.dy < size.height * .60) return;
    final pad = _roomWalkPad(size);
    final to = Offset(
      bounded(local.dx / size.width, pad, 1 - pad),
      bounded((local.dy - roomPetSize * .43) / size.height, .56, .86),
    );
    _startRoomWalk(to, size);
  }

  void _startRoomWalk(Offset to, Size size, {_PlayTarget? playTarget}) {
    final origin = _playPetPosition;
    final distance = (to - origin).distance;
    if (distance < .035 && playTarget == null && _playDestination == null) return;
    final animated = distance >= .035 && !MediaQuery.disableAnimationsOf(context);
    _roomWalk.stop();
    setState(() {
      _walkFrom = origin;
      _walkTo = to;
      _stepMarker = animated ? to.translate(0, roomPetSize * .43 / size.height) : null;
      _playDestination = animated ? playTarget : null;
      _reactingToy = null;
      if ((to.dx - origin.dx).abs() > .018) _facesLeft = to.dx < origin.dx;
      petHops = 0;
      toyNearPet = null;
      tendingPlant = false;
      playMessage = animated && playTarget != null
          ? 'Улюбленець іде до іграшки…' : null;
    });
    if (animated) {
      _roomWalk.duration = Duration(milliseconds: (235 + distance * 920).round());
      _roomWalk.forward(from: 0);
    } else {
      _roomWalk.value = 1;
      if (playTarget != null) _playAtToy(playTarget);
    }
  }

  void _walkToToy(_RoomToy item) {
    if (!playing || _playDestination != null) return;
    final at = floorToys[item];
    final box = stage.currentContext?.findRenderObject() as RenderBox?;
    if (at == null || box == null || box.size.isEmpty) return;
    final size = box.size;
    final pad = _roomWalkPad(size);
    final step = (roomPetSize * .32 + toySize * .29) / size.width;
    final onLeft = at.dx - step >= pad;
    final onRight = at.dx + step <= 1 - pad;
    final left = onLeft && (!onRight || _playPetPosition.dx <= at.dx);
    final to = Offset(
      bounded(at.dx + (left ? -step : step), pad, 1 - pad),
      bounded(at.dy - roomPetSize * .22 / size.height, .56, .86),
    );
    _startRoomWalk(to, size, playTarget: (toy: item, at: at));
  }

  void _finishRoomWalk(AnimationStatus status) {
    final target = _playDestination;
    if (status != AnimationStatus.completed || target == null || !mounted) return;
    _playAtToy(target);
  }

  void _playAtToy(_PlayTarget target) {
    final stillHere = playing && floorToys[target.toy] == target.at;
    setState(() {
      _playDestination = null;
      if (!stillHere) {
        playMessage = null;
        return;
      }
      _facesLeft = target.at.dx < _playPetPosition.dx;
      _reactingToy = target.toy;
      _toyReaction++;
      petHops++;
      playMessage = 'Улюбленець грається з іграшкою!';
    });
    if (stillHere) widget.onPlayWithToy?.call();
  }

  final floorToys = <_RoomToy, Offset>{};
  _RoomToy? activeToy;
  _RoomToy? selectedToy;
  _RoomToy? toyNearPet;
  String? playMessage;
  DecorPack? fittingPack;
  bool fittingEvening = false;
  bool get isFitting => widget.initialPack != null;
  bool get isTidy => widget.tidyChallenge;

  // Game pieces are never written to the family's room saves.
  static const tidyStart = Offset(.48, .63);
  static const tidyChest = Offset(.82, .85);
  final tidyToys = _RoomToy.values.toList();
  _RoomToy? carried;
  bool walking = false;
  final returnedToys = <_RoomToy>{};
  int get returned => returnedToys.length;
  Offset tidyPet = tidyStart;

  Offset tidySpot(int i) =>
      const [Offset(.19, .72), Offset(.47, .87), Offset(.72, .65)][i];

  Duration get walkDuration => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 460);

  Future<void> pickUpTidyToy(_RoomToy toy) async {
    if (walking || carried != null || returnedToys.contains(toy)) return;
    final duration = walkDuration;
    final spot = tidySpot(tidyToys.indexOf(toy));
    setState(() {
      walking = true;
      tidyPet = spot.translate(0, -.07);
    });
    await Future<void>.delayed(duration);
    if (!mounted) return;
    setState(() {
      carried = toy;
      walking = false;
    });
  }

  Future<void> putToyInTidyChest() async {
    if (walking || carried == null) return;
    final duration = walkDuration;
    setState(() {
      walking = true;
      tidyPet = tidyChest.translate(-.21, -.035);
    });
    await Future<void>.delayed(duration);
    if (!mounted) return;
    setState(() {
      returnedToys.add(carried!);
      carried = null;
      walking = false;
    });
    if (returned == tidyToys.length) widget.onTidyComplete?.call();
  }

  @override
  void initState() {
    super.initState();
    _roomWalk = AnimationController(vsync: this)..addStatusListener(_finishRoomWalk);
    if (isTidy) tidyToys.shuffle();
    fittingPack = widget.initialPack;
    fittingEvening = widget.startsEvening;
    restore();
  }

  @override
  void dispose() {
    _roomWalk.dispose();
    super.dispose();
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
    // A fitting edits only this screen's in-memory copy. It never persists
    // changes to positions, toys, flowers, current theme, or light.
    if (isFitting || isTidy) return;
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
        if (_playDestination?.toy == item) _playDestination = null;
        if (_reactingToy == item) _reactingToy = null;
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
      _playDestination = null;
      _reactingToy = null;
      floorToys[item] = position;
      activeToy = item;
      toyNearPet = null;
      playMessage = 'Натисни «Пограти разом», щоб улюбленець підійшов.';
    });
    save();
  }

  void putAway(_RoomToy item) {
    if (!floorToys.containsKey(item)) return;
    setState(() {
      if (_playDestination?.toy == item) _playDestination = null;
      if (_reactingToy == item) _reactingToy = null;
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
      _forgetWalk();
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
        if (_roomWalk.isAnimating) return;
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
          playMessage = chestOpen
              ? 'Обери іграшку зі скрині'
              : 'Скриню закрито';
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

  String pieceLabel(_Piece piece) => !playing
      ? piece.label
      : switch (piece) {
          _Piece.pet => 'Погладити улюбленця',
          _Piece.lamp => lampOn ? 'Вимкнути лампу' : 'Увімкнути лампу',
          _Piece.plant => 'Полити вазон',
          _Piece.chest => chestOpen ? 'Закрити скриню' : 'Відкрити скриню',
        };

  double get roomPetSize => pieceSize * 1.27;

  bool get _usesFloorContact {
    final pet = widget.pet;
    return pet is PetPortrait && !pet.grounded;
  }

  Widget _petAtFloor(Widget pet, {double lift = 0, bool facesLeft = false}) => SizedBox.square(
    dimension: roomPetSize,
    child: Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        if (_usesFloorContact)
          Positioned(
            left: roomPetSize * .18,
            top: roomPetSize * .88,
            width: roomPetSize * .64,
            height: roomPetSize * .13,
            child: IgnorePointer(
              child: PetFloorContact(airborne: lift, tint: const Color(0xff514052)),
            ),
          ),
        Transform.translate(
          offset: Offset(0, -12 * lift),
          child: Transform.flip(flipX: facesLeft, child: pet),
        ),
      ],
    ),
  );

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
      if (piece != _Piece.pet) return tile;
      if (_roomWalk.isAnimating) {
        final progress = _roomWalk.value;
        final lift = math.sin(progress * math.pi * 6).abs()
            * math.sin(progress * math.pi) * .54;
        return _petAtFloor(tile, lift: lift, facesLeft: _facesLeft);
      }
      if (petHops == 0 || MediaQuery.disableAnimationsOf(context)) {
        return _petAtFloor(tile, facesLeft: _facesLeft);
      }
      return TweenAnimationBuilder<double>(
        key: ValueKey(petHops),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        builder: (_, progress, child) =>
            _petAtFloor(child!, lift: math.sin(progress * math.pi), facesLeft: _facesLeft),
        child: tile,
      );
    }
    final extent = piece == _Piece.pet ? roomPetSize : pieceSize;
    return Draggable<_Piece>(
      data: piece,
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Transform.translate(
        offset: Offset(-extent / 2, -extent / 2),
        child: pieceView(piece, marked: true),
      ),
      childWhenDragging: Opacity(opacity: .3, child: pieceView(piece)),
      child: piece == _Piece.pet ? _petAtFloor(tile) : tile,
    );
  }

  Widget pieceView(_Piece piece, {bool marked = false}) {
    if (piece == _Piece.pet) {
      return SizedBox.square(dimension: roomPetSize, child: widget.pet);
    }
    return SizedBox.square(
      dimension: pieceSize,
      child: RoomProp(
        kind: switch (piece) {
          _Piece.lamp => RoomPropKind.lamp,
          _Piece.plant => RoomPropKind.plant,
          _Piece.chest => RoomPropKind.chest,
          _Piece.pet => throw StateError('Pet uses its own portrait'),
        },
        active: (piece == _Piece.lamp && lampOn) ||
            (piece == _Piece.chest && (chestOpen || (isTidy && carried != null))),
        growth: piece == _Piece.plant ? watering : 0,
        flower: flower.colour,
        selected: marked,
      ),
    );
  }

  void moveToy(_RoomToy item) {
    final goingToPet = toyNearPet != item;
    setState(() {
      _playDestination = null;
      _reactingToy = null;
      activeToy = item;
      toyNearPet = goingToPet ? item : null;
      if (goingToPet) petHops++;
      playMessage = goingToPet
          ? 'Улюбленець грається з іграшкою!'
          : 'Іграшка знову на килимку.';
    });
    if (goingToPet) widget.onPlayWithToy?.call();
  }

  Widget toySprite(_RoomToy item, {bool marked = false, bool reacting = false}) => SizedBox.square(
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
        child: DimensionalToy(
          key: reacting ? ValueKey('playroom-toy-reaction-$_toyReaction') : null,
          icon: item.icon,
          color: item.colour,
          animated: reacting,
        ),
      ),
    ),
  );

  Widget carpetToy(_RoomToy item, Size size) {
    final pet = playing ? (_walkTo ?? _playPetPosition) : positions[_Piece.pet]!;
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
      left:
          (near ? targetX : rest.dx * size.width).clamp(
            toySize / 2,
            size.width - toySize / 2,
          ) -
          toySize / 2,
      top:
          (near ? targetY : rest.dy * size.height).clamp(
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
                  child: toySprite(item, marked: selectedHere,
                    reacting: playing && _reactingToy == item),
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
                        if (playing) {
                          _walkToFloor(details.localPosition, size);
                          return;
                        }
                        final item = selected ?? selectedToy;
                        if (item != null) placeAt(item, details.globalPosition);
                      },
                      child: CustomPaint(
                        key: const ValueKey('playroom-scene'),
                        painter: switch (fittingPack) {
                          final pack? => DecorRoomPainter(pack, fittingEvening),
                          null => _RoomPainter(walls),
                        },
                      ),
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
                              painter: _WindowsillPainter(List.of(windowsill)),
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
                                colors: [Color(0xD9FFF4A3), Color(0x00FFF4A3)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (playing)
                      AnimatedBuilder(
                        animation: _roomWalk,
                        builder: (_, __) => _walkingPetLayer(size),
                      ),
                    for (final piece in _Piece.values)
                      if (!playing || piece != _Piece.pet)
                      Positioned(
                        left: positions[piece]!.dx * size.width -
                            (piece == _Piece.pet ? roomPetSize : pieceSize) / 2,
                        top: positions[piece]!.dy * size.height -
                            (piece == _Piece.pet ? roomPetSize : pieceSize) / 2,
                        child: roomItem(piece),
                      ),
                    for (final item in floorToys.keys) carpetToy(item, size),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _walkingPetLayer(Size size) {
    final pet = _playPetPosition;
    final marker = _stepMarker;
    return Positioned.fill(
      child: Stack(clipBehavior: Clip.none, children: [
        if (marker != null && _roomWalk.isAnimating)
          Positioned(
            left: marker.dx * size.width - 13,
            top: marker.dy * size.height - 6,
            width: 26,
            height: 12,
            child: IgnorePointer(child: DecoratedBox(
              key: const ValueKey('playroom-step-marker'),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: const Color(0xff744679)
                      .withValues(alpha: .57 * (1 - _roomWalk.value)),
                  width: 2,
                ),
              ),
            )),
          ),
        Positioned(
          left: pet.dx * size.width - roomPetSize / 2,
          top: pet.dy * size.height - roomPetSize / 2,
          child: roomItem(_Piece.pet),
        ),
      ]),
    );
  }

  Widget tidyStage() => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: AspectRatio(
        aspectRatio: 1.19,
        child: LayoutBuilder(
          builder: (context, limits) {
            final size = limits.biggest;
            double x(Offset at, double width) => at.dx * size.width - width / 2;
            double y(Offset at, double height) =>
                at.dy * size.height - height / 2;
            return ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: _RoomPainter(walls)),
                  for (final (i, toy) in tidyToys.indexed)
                    if (!returnedToys.contains(toy) && carried != toy)
                      Positioned(
                        left: x(tidySpot(i), toySize),
                        top: y(tidySpot(i), toySize),
                        child: Tooltip(
                          message: 'Підібрати: ${toy.label}',
                          child: Material(
                            type: MaterialType.transparency,
                            shape: const CircleBorder(),
                            child: InkWell(
                              key: ValueKey('tidy-toy-${toy.name}'),
                              customBorder: const CircleBorder(),
                              onTap: walking || carried != null
                                  ? null
                                  : () => pickUpTidyToy(toy),
                              child: toySprite(toy),
                            ),
                          ),
                        ),
                      ),
                  AnimatedPositioned(
                    key: const ValueKey('tidy-pet'),
                    duration: walkDuration,
                    curve: Curves.easeInOutCubic,
                    left: x(tidyPet, roomPetSize),
                    top: y(tidyPet, roomPetSize),
                    child: IgnorePointer(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          _petAtFloor(pieceView(_Piece.pet)),
                          if (carried case final toy?)
                            Positioned(
                              bottom: -8,
                              right: -7,
                              child: Transform.scale(
                                scale: .67,
                                child: toySprite(toy),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: x(tidyChest, pieceSize),
                    top: y(tidyChest, pieceSize),
                    child: Tooltip(
                      message: 'Покласти іграшку в скриню',
                      child: Material(
                        type: MaterialType.transparency,
                        borderRadius: BorderRadius.circular(17),
                        child: InkWell(
                          key: const ValueKey('tidy-chest'),
                          borderRadius: BorderRadius.circular(17),
                          onTap: carried == null || walking
                              ? null
                              : putToyInTidyChest,
                          child: pieceView(
                            _Piece.chest,
                            marked: carried != null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget tidyScreen() => Scaffold(
    backgroundColor: const Color(0xFFFFF8EE),
    appBar: AppBar(title: const Text('Порядок у кімнаті')),
    body: SafeArea(
      child: !ready
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    'У скрині: $returned із ${tidyToys.length}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: returned / tidyToys.length),
                const SizedBox(height: 12),
                tidyStage(),
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    returned == tidyToys.length
                        ? 'Готово! Касета «Скарби в скрині» в журналі квестів.'
                        : walking
                        ? 'Улюбленець у дорозі…'
                        : carried == null
                        ? 'Торкнися іграшки на підлозі.'
                        : 'Тепер торкнися скрині.',
                  ),
                ),
                if (returned == tidyToys.length) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text('Зіграти ще раз'),
                        onPressed: () => setState(() {
                          final first = tidyToys.removeAt(0);
                          tidyToys.add(first);
                          returnedToys.clear();
                          tidyPet = tidyStart;
                        }),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Назад'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
    ),
  );

  Widget fittingOptions() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Рухайте меблі або грайтеся з іграшками. Зміни в примірці не зберігаються.',
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        children: [
          ChoiceChip(
            key: const ValueKey('fitting-original'),
            label: const Text('Моя кімната'),
            selected: fittingPack == null,
            onSelected: (_) => setState(() => fittingPack = null),
          ),
          for (final pack in DecorPack.values)
            ChoiceChip(
              key: ValueKey('fitting-${pack.name}'),
              label: Text(pack.title),
              selected: fittingPack == pack,
              onSelected: (_) => setState(() => fittingPack = pack),
            ),
        ],
      ),
      SwitchListTile(
        key: const ValueKey('fitting-evening'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Вечірнє світло'),
        value: fittingPack != null && fittingEvening,
        onChanged: fittingPack == null
            ? null
            : (value) => setState(() => fittingEvening = value),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => isTidy ? tidyScreen() : normalScreen();

  Widget normalScreen() => Scaffold(
    backgroundColor: const Color(0xFFFFF8EE),
    appBar: AppBar(
      title: Text(isFitting ? 'Примірка декору' : 'Ігрова кімната'),
      actions: [
        if (!isFitting)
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
                if (isFitting) fittingOptions(),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Облаштувати')),
                      ButtonSegment(value: true, label: Text('Грати')),
                    ],
                    selected: {playing},
                    onSelectionChanged: (value) => setState(() {
                      playing = value.single;
                      _forgetWalk();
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
                  const Text('Торкнися підлоги, щоб улюбленець підійшов.'),
                  const SizedBox(height: 4),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      playMessage ??
                          (floorToys.isEmpty
                              ? 'Відкрий скриню, щоб дістати іграшки.'
                              : 'Торкнися іграшки, щоб підкотити її до улюбленця, або перетягни по підлозі.'),
                    ),
                  ),
                  if (floorToys.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.tonalIcon(
                        key: const ValueKey('playroom-play-together'),
                        onPressed: _playDestination != null
                            ? null : () => _walkToToy(activeToy ?? floorToys.keys.first),
                        icon: const Icon(Icons.pets_rounded),
                        label: const Text('Пограти разом'),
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
                            onSelected: (chosen) =>
                                chosen ? takeFromChest(item) : putAway(item),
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
                          onPressed: () => place(piece, const Offset(.2, .73)),
                          child: const Text('Ліворуч'),
                        ),
                        TextButton(
                          onPressed: () => place(piece, const Offset(.5, .73)),
                          child: const Text('По центру'),
                        ),
                        TextButton(
                          onPressed: () => place(piece, const Offset(.8, .73)),
                          child: const Text('Праворуч'),
                        ),
                      ],
                    ),
                  if (!isFitting) ...[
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
                  ],
                ],
                if (!isFitting && widget.onTidyComplete != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: FilledButton.tonalIcon(
                      key: const ValueKey('playroom-start-tidy'),
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => PlayroomScreen.tidy(
                            pet: widget.pet,
                            onTidyComplete: widget.onTidyComplete,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.toys_rounded),
                      label: const Text('Квест «Порядок у кімнаті»'),
                    ),
                  ),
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
  final _Walls wall;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 360, size.height / 300);
    final brush = Paint();
    if (wall == _Walls.space) {
      _paintSpace(canvas, brush);
      canvas.restore();
      return;
    }
    const wallRect = Rect.fromLTWH(0, 0, 360, 161);
    const wood = Rect.fromLTWH(0, 158, 360, 142);
    canvas.drawRect(wallRect, brush..shader = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [
        Color.lerp(wall.colour, const Color(0xfffff0d9), .40)!,
        Color.lerp(wall.colour, const Color(0xff587781), .34)!,
      ],
    ).createShader(wallRect));
    canvas.drawRect(wood, brush..shader = const LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xffb6815d), Color(0xffecc69a)],
    ).createShader(wood));
    brush.shader = null;
    for (final left in [0.0, 360.0]) {
      final right = left == 0 ? 25.0 : 335.0;
      canvas.drawPath(Path()
        ..moveTo(left, 0)..lineTo(right, 17)..lineTo(right, 150)
        ..lineTo(left, 164)..close(),
        brush..color = const Color(0x20594b62));
    }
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
    for (var i = -1; i <= 7; i++) {
      canvas.drawLine(Offset(68 + i * 37.0, 163), Offset(-70 + i * 74.0, 300),
        brush..color = const Color(0x5597674f)..strokeWidth = 1.3);
    }
    const rug = Rect.fromLTWH(69, 182, 222, 98);
    canvas.drawOval(rug.shift(const Offset(0, 5)), brush..color = const Color(0x45683e44));
    canvas.drawOval(rug, brush..color = const Color(0xffc77b87));
    canvas.drawOval(
      rug.deflate(6),
      brush..shader = const LinearGradient(
        colors: [Color(0xffffd4c7), Color(0xffd991a1)],
        begin: Alignment.topLeft, end: Alignment.bottomRight,
      ).createShader(rug),
    );
    brush.shader = null;
    canvas.drawOval(rug.deflate(12), brush
      ..color = const Color(0x65fff4db)
      ..style = PaintingStyle.stroke..strokeWidth = 1.3);
    brush.style = PaintingStyle.fill;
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

  void _paintSpace(Canvas canvas, Paint brush) {
    const wallRect = Rect.fromLTWH(0, 0, 360, 161);
    const floor = Rect.fromLTWH(0, 158, 360, 142);
    canvas.drawRect(
      wallRect,
      brush
        ..shader = const LinearGradient(
          colors: [Color(0xFF202751), Color(0xFF644B93)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(wallRect),
    );
    canvas.drawRect(
      floor,
      brush
        ..shader = const LinearGradient(
          colors: [Color(0xFF8178AD), Color(0xFFB4A9D2)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(floor),
    );
    brush.shader = null;
    canvas.drawLine(
      const Offset(0, 159),
      const Offset(360, 159),
      brush
        ..color = const Color(0xFFBAAEE0)
        ..strokeWidth = 6,
    );
    brush
      ..color = const Color(0xFF988BC0)
      ..strokeWidth = 1.4;
    for (final y in [184.0, 216.0, 257.0]) {
      canvas.drawLine(Offset(0, y), Offset(360, y), brush);
    }
    for (var i = 0; i < 6; i++) {
      canvas.drawLine(
        Offset(100 + i * 30.0, 162),
        Offset(-20 + i * 80.0, 300),
        brush,
      );
    }

    const rug = Rect.fromLTWH(67, 181, 226, 99);
    canvas.drawOval(
      rug.shift(const Offset(0, 5)),
      brush..color = const Color(0x33452C6E),
    );
    canvas.drawOval(rug, brush..color = const Color(0xFF625296));
    canvas.drawOval(rug.deflate(6), brush..color = const Color(0xFF8F78BF));
    canvas.drawOval(rug.deflate(11), brush..color = const Color(0xFFA58CD0));
    canvas.drawOval(
      const Rect.fromLTWH(132, 214, 100, 34),
      brush
        ..color = const Color(0x557052A6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    brush.style = PaintingStyle.fill;
    _spaceStar(
      canvas,
      brush,
      const Offset(132, 229),
      5,
      const Color(0xFFEDD7FF),
    );
    _spaceStar(
      canvas,
      brush,
      const Offset(212, 243),
      4,
      const Color(0xFFEDD7FF),
    );
    _spaceStar(
      canvas,
      brush,
      const Offset(177, 206),
      3,
      const Color(0xFFEDD7FF),
    );

    // The cosmic view occupies the old window, so flowers can still sit on
    // its sill and their saved positions don't change.
    const window = Rect.fromLTWH(118, 23, 124, 108);
    canvas.drawRRect(
      RRect.fromRectAndRadius(window, const Radius.circular(24)),
      brush..color = const Color(0xFFB5A6DD),
    );
    final sky = window.deflate(7);
    final trim = RRect.fromRectAndRadius(sky, const Radius.circular(18));
    canvas.drawRRect(
      trim,
      brush
        ..shader = const RadialGradient(
          center: Alignment(0, -.5),
          colors: [Color(0xFF344778), Color(0xFF1A2149)],
        ).createShader(sky),
    );
    brush.shader = null;
    for (final (x, y, r) in [
      (135.0, 53.0, 2.0),
      (148.0, 39.0, 3.8),
      (163.0, 81.0, 2.4),
      (146.0, 105.0, 2.0),
      (178.0, 44.0, 2.3),
      (219.0, 51.0, 3.7),
      (226.0, 87.0, 2.5),
      (210.0, 109.0, 3.4),
      (183.0, 103.0, 1.6),
    ]) {
      _spaceStar(canvas, brush, Offset(x, y), r, const Color(0xFFFFF0AC));
    }
    const moon = Offset(197, 68);
    canvas.drawCircle(moon, 18, brush..color = const Color(0xFFFFD69B));
    canvas.drawCircle(
      const Offset(192, 64),
      14,
      brush..color = const Color(0xFFFFEBC3),
    );
    for (final (x, y, r) in [
      (193.0, 64.0, 3.4),
      (202.0, 71.0, 4.0),
      (191.0, 77.0, 2.1),
    ]) {
      canvas.drawCircle(
        Offset(x, y),
        r,
        brush..color = const Color(0x2CB27974),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(113, 122, 134, 10),
        const Radius.circular(5),
      ),
      brush..color = const Color(0xFFD2C3EC),
    );

    _planet(canvas, brush, const Offset(61, 69), 20);
    for (final (x, y, r) in [
      (29.0, 41.0, 5.0),
      (88.0, 38.0, 3.3),
      (45.0, 110.0, 3.8),
      (92.0, 105.0, 5.0),
      (275.0, 31.0, 4.2),
      (328.0, 61.0, 5.5),
      (306.0, 113.0, 3.8),
      (267.0, 99.0, 4.0),
      (331.0, 120.0, 2.6),
    ]) {
      _spaceStar(canvas, brush, Offset(x, y), r, const Color(0xBFFFF0BD));
    }
    canvas.drawCircle(
      const Offset(297, 74),
      13,
      brush..color = const Color(0xFFDD8DB7),
    );
    canvas.drawCircle(
      const Offset(293, 70),
      8,
      brush..color = const Color(0xFFF0AAC9),
    );
    canvas.drawCircle(
      const Offset(300, 77),
      3,
      brush..color = const Color(0x45A5489A),
    );
  }

  void _planet(Canvas canvas, Paint brush, Offset center, double radius) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-.4);
    final ring = Rect.fromCenter(
      center: Offset.zero,
      width: radius * 3.1,
      height: radius * 1.1,
    );
    canvas.drawOval(
      ring,
      brush
        ..color = const Color(0xFFA6A9EC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8,
    );
    canvas.drawCircle(
      Offset.zero,
      radius,
      brush
        ..style = PaintingStyle.fill
        ..shader = const RadialGradient(
          center: Alignment(-.45, -.4),
          colors: [Color(0xFFB4F4E7), Color(0xFF5AAACC), Color(0xFF5B68AF)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
    );
    brush.shader = null;
    canvas.drawArc(
      ring,
      0,
      math.pi,
      false,
      brush
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFFDBCAFA)
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round,
    );
    brush.style = PaintingStyle.fill;
    canvas.restore();
  }

  void _spaceStar(
    Canvas canvas,
    Paint brush,
    Offset point,
    double radius,
    Color color,
  ) {
    final star = Path()
      ..moveTo(point.dx, point.dy - radius)
      ..quadraticBezierTo(
        point.dx + radius * .17,
        point.dy - radius * .16,
        point.dx + radius,
        point.dy,
      )
      ..quadraticBezierTo(
        point.dx + radius * .17,
        point.dy + radius * .16,
        point.dx,
        point.dy + radius,
      )
      ..quadraticBezierTo(
        point.dx - radius * .17,
        point.dy + radius * .16,
        point.dx - radius,
        point.dy,
      )
      ..quadraticBezierTo(
        point.dx - radius * .17,
        point.dy - radius * .16,
        point.dx,
        point.dy - radius,
      )
      ..close();
    canvas.drawPath(star, brush..color = color);
  }

  @override
  bool shouldRepaint(_RoomPainter oldDelegate) => oldDelegate.wall != wall;
}
