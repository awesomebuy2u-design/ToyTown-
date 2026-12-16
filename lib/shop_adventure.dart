import 'listing.dart';
import 'shop_shelves.dart';
import 'shelf_listing_menu.dart';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dimensional_toy.dart';
import 'shop_room_layout.dart';
import 'shop_pet_performance.dart';
import 'shop_photo_miniature.dart';
import 'shop_exhibition.dart';
import 'shop_journal.dart';
import 'shop_trophy.dart';
import 'town_section_colors.dart';
import 'visible_listings_refresh.dart';
import 'world_art.dart' show PetFloorContact, PetPortrait;

const _toys = [
  (label: 'Ведмедик', icon: Icons.cruelty_free_rounded, color: Color(0xffbd774c)),
  (label: 'Машинка', icon: Icons.directions_car_filled_rounded, color: Color(0xff2b8c9e)),
  (label: 'М’яч', icon: Icons.sports_baseball_rounded, color: Color(0xff915f9a)),
];

const _shopGuests = [
  (name: 'Котик Мурчик', kind: 'cat', toy: 2, tint: Color(0xfff6d7e5)),
  (name: 'Зайчик Пух', kind: 'bunny', toy: 0, tint: Color(0xffe5dafb)),
  (name: 'Песик Бублик', kind: 'dog', toy: 1, tint: Color(0xffd1ebdf)),
];

const _bundleOrders = [(0, 1), (1, 2), (2, 0)];

enum _TrainPaint {
  mint('М’ятний', Color(0xff5ecbaa)),
  lilac('Бузковий', Color(0xffbe93e1)),
  honey('Медовий', Color(0xfff4a542));

  const _TrainPaint(this.label, this.color);
  final String label;
  final Color color;
}

/// The exhibition uses the same room artwork as the shop adventure.
Widget shopExhibitionRoom({required Widget hero, required String name, required String scope}) =>
  ShopExhibition(hero: hero, petName: name, scope: scope,
    backdrop: const CustomPaint(painter: _RoomPainter(workshop: false, mint: true)));

/// The foreground of the town home screen previews the actual playable room.
class ShopAdventureEntrance extends StatelessWidget {
  const ShopAdventureEntrance({super.key, required this.hero, required this.onPlay});

  final Widget hero;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roomyText = MediaQuery.textScalerOf(context).scale(14) > 17.5;
    const shape = BorderRadius.only(
      topLeft: Radius.circular(38), topRight: Radius.circular(58),
      bottomLeft: Radius.circular(34), bottomRight: Radius.circular(30),
    );
    return DecoratedBox(
      decoration: const BoxDecoration(borderRadius: shape, boxShadow: [
        BoxShadow(color: Color(0x304c403e), blurRadius: 18, offset: Offset(0, 7)),
      ]),
      child: Material(
        color: TownSection.shop.surface,
        borderRadius: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('home-open-adventure'),
          onTap: onPlay,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ExcludeSemantics(child: SizedBox(
              height: roomyText ? 86 : 156,
              child: LayoutBuilder(builder: (_, box) {
                final w = box.maxWidth;
                final h = box.maxHeight;
                final portrait = math.min(w * .27, h * .57);
                return Stack(children: [
                  const Positioned.fill(child: CustomPaint(
                    painter: _RoomPainter(workshop: false, mint: true))),
                  const Positioned.fill(child: CustomPaint(painter: _AdventurePosterLight())),
                  Positioned(left: w * .58, top: h * .24,
                    width: w * .25, height: h * .56, child: const _Prop(kind: 'shelf')),
                  Positioned(left: w * .81, top: h * .32,
                    width: w * .17, height: h * .53, child: const _Prop(kind: 'door', active: true)),
                  Positioned(left: w * .15, top: h * .58,
                    width: w * .22, height: h * .30, child: const _Prop(kind: 'box')),
                  Positioned(left: w * .42, top: h * .37,
                    width: portrait, height: portrait, child: IgnorePointer(child: hero)),
                  const Positioned(left: 15, top: 13, child: DecoratedBox(
                    decoration: BoxDecoration(color: Color(0xfffff5df),
                      borderRadius: BorderRadius.all(Radius.circular(20))),
                    child: Padding(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      child: Text('ПРИГОДА 1', style: TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1.0,
                        color: Color(0xff514249)))),
                  )),
                ]);
              }),
            )),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 11, 12, 13),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Відкрий свою крамничку', style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900, color: TownSection.shop.ink, height: 1.07)),
                  const SizedBox(height: 5),
                  Text('Облаштуй залу разом з улюбленцем.',
                    style: TextStyle(color: TownSection.shop.ink, height: 1.14)),
                ])),
                const SizedBox(width: 8),
                CircleAvatar(
                  radius: 23, backgroundColor: TownSection.shop.ink, foregroundColor: Colors.white,
                  child: Icon(Icons.play_arrow_rounded, size: 30, semanticLabel: 'Почати гру'),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _AdventurePosterLight extends CustomPainter {
  const _AdventurePosterLight();
  @override
  void paint(Canvas c, Size size) {
    final p = Paint();
    final sky = Offset(size.width * .24, size.height * .32);
    c.drawCircle(sky, size.height * .42, p
      ..shader = const RadialGradient(colors: [Color(0xB8fff3ae), Color(0x00fff3ae)])
        .createShader(Rect.fromCircle(center: sky, radius: size.height * .42)));
    p.shader = null;
    for (final (x, y, r) in const [(.39,.23,6.0),(.31,.48,4.0),(.84,.19,5.0),(.56,.13,3.0)]) {
      final center = Offset(x * size.width, y * size.height);
      final sparkle = Path()..moveTo(center.dx, center.dy-r)
        ..quadraticBezierTo(center.dx + 1, center.dy - 1, center.dx + r, center.dy)
        ..quadraticBezierTo(center.dx + 1, center.dy + 1, center.dx, center.dy + r)
        ..quadraticBezierTo(center.dx - 1, center.dy + 1, center.dx - r, center.dy)
        ..quadraticBezierTo(center.dx - 1, center.dy - 1, center.dx, center.dy-r)..close();
      c.drawPath(sparkle, p..color = const Color(0xfffff4cd));
    }
  }
  @override
  bool shouldRepaint(_AdventurePosterLight oldDelegate) => false;
}

/// The opening chapter is entirely local. It never creates a listing or earns
/// marketplace currency.
class ShopAdventure extends StatefulWidget {
  const ShopAdventure({
    super.key,
    required this.hero,
    required this.name,
    this.scope = 'guest', this.savedListingId,
    this.loadInventory, this.signPhoto, this.onAddListing, this.onOpenListing, this.onPublishLabels,
  });

  final Widget hero;
  final String name;
  final String scope;
  final String? savedListingId;
  final Future<(List<Listing>, ShopShelfLayout)> Function()? loadInventory;
  final Future<String> Function(String)? signPhoto;
  final Future<void> Function(int shelf, String label, ShelfListingDeal deal)? onAddListing;
  final Future<void> Function(Listing)? onOpenListing;
  final Future<void> Function(List<String>)? onPublishLabels;

  @override
  State<ShopAdventure> createState() => _ShopAdventureState();
}

class _ShopAdventureState extends State<ShopAdventure>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver, VisibleListingsRefresh<ShopAdventure> {
  late final _walk = AnimationController(vsync: this);
  final _storage = SharedPreferencesAsync();
  late final _key = 'toytown.shop.adventure.v1.${widget.scope}';
  Offset _feet = const Offset(.49, .88);
  Offset _from = const Offset(.49, .88);
  Offset _to = const Offset(.49, .88);
  double _shelfX = .59;
  bool _choosingShelfSpot = false;
  ShopPetMood _petMood = ShopPetMood.curious;
  int _petCue = 0;
  void _react(ShopPetMood mood) {
    _petMood = mood;
    _petCue++;
  }

  double? _shelfDestination;
  double? _previousShelfX;
  Offset? _walkVia;
  double _walkSplit = .5;

  bool get _canRearrangeShelf => _ready && _open && !_workshop &&
    !_listingRoom && _hallLayout.count == 1 && _carry == null &&
    !_carryTrain && !_welcoming && !_packingOrder;

  void _moveShelf(double destination, {bool undo = false}) {
    if (!_canRearrangeShelf || _busy || (destination - _shelfX).abs() < .015) return;
    final old = _shelfX;
    final via = Offset(old, .76);
    final target = Offset(destination, .76);
    void commit() {
      _shelfX = destination;
      _facingLeft = destination < old;
      _previousShelfX = undo ? null : old;
      _shelfDestination = null;
      _walkVia = null;
      _save();
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() {
        _choosingShelfSpot = false;
        _feet = target;
        _facingLeft = destination < old;
        commit();
      });
      return;
    }
    final approach = (_feet - via).distance;
    final push = (destination - old).abs();
    _from = _feet;
    _to = target;
    _walkVia = via;
    _walkSplit = (approach / (approach + push * 1.6)).clamp(.15, .72).toDouble();
    _arrive = commit;
    _walk.duration = Duration(milliseconds: (670 + (approach + push) * 1000).round());
    setState(() {
      _choosingShelfSpot = false;
      _shelfDestination = destination;
      _walk.forward(from: 0);
    });
  }

  double get _pushProgress =>
    Curves.easeInOut.transform(((_walk.value - _walkSplit) / (1 - _walkSplit)).clamp(0.0, 1.0));

  Widget _shelfControls() => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (_choosingShelfSpot) ...[
        for (final (id, x, label) in const [
          ('left', .32, 'Ліворуч'), ('middle', .45, 'Посередині'), ('right', .52, 'Ближче до дверей'),
        ])
          ActionChip(
            key: ValueKey('shop-shelf-spot-$id'),
            label: Text(label),
            onPressed: (x - _shelfX).abs() < .015 ? null : () => _moveShelf(x),
          ),
        TextButton(onPressed: () => setState(() => _choosingShelfSpot = false),
          child: const Text('Скасувати')),
      ] else ...[
        TextButton.icon(
          key: const ValueKey('shop-rearrange-shelf'),
          onPressed: _busy ? null : () => setState(() => _choosingShelfSpot = true),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Переставити полицю'),
        ),
        if (_previousShelfX case final previous?)
          TextButton.icon(
            key: const ValueKey('shop-shelf-undo'),
            onPressed: _busy ? null : () => _moveShelf(previous, undo: true),
            icon: const Icon(Icons.undo),
            label: const Text('Повернути полицю'),
          ),
      ],
    ]),
  );

  ShopRoomLayout _hallLayout = const ShopRoomLayout();
  ShopRoomLayout _workshopLayout = const ShopRoomLayout();
  ShopRoomLayout get _layout => _workshop ? _workshopLayout : _hallLayout;
  final _placements = [0, 0, 0];
  bool _facingLeft = false;
  bool _ready = false;
  bool _open = false;
  bool _workshop = false;
  bool _mint = false;
  bool _saveFailed = false;
  int _stock = 0;
  int? _carry;
  int _toyPulse = 0;
  int _trainCare = 0;
  _TrainPaint? _trainPaint;
  int? _trainShelf;
  ShopTrophySpot? _trophySpot;
  bool _carryTrain = false;
  bool get _trainReady => _trainCare == 2 && _trainPaint != null;
  bool get _canCareTrain => _ready && _workshop && _trainCare < 2 && !_busy;

  void _careForTrain() {
    if (!_canCareTrain) return;
    _go(const Offset(.56, .87), () {
      _trainCare++;
      _save();
    });
  }

  void _paintTrain(_TrainPaint paint) {
    if (!_workshop || _trainCare != 2 || _busy) return;
    _go(const Offset(.56, .87), () {
      _trainPaint = paint;
      _save();
    });
  }

  void _takeTrainToHall() {
    if (!_workshop || !_trainReady || _trainShelf != null || _busy) return;
    _go(const Offset(.23, .80), () {
      _workshop = false;
      _carryTrain = true;
      _feet = const Offset(.81, .82);
    });
  }

  void _placeTrain(int shelf, double center) {
    if (!_carryTrain || !_trainReady || _workshop || _listingRoom || _busy) return;
    _go(Offset(center, .78), () {
      _trainShelf = shelf;
      _carryTrain = false;
      _save();
    });
  }
  int _visits = 0;
  bool _hosting = false;
  int? _guestCarry;
  bool _tryAgain = false;
  bool get _canHost => _ready && _complete && !_workshop && !_listingRoom
    && !_carryTrain && _visits < _shopGuests.length;
  bool get _welcoming => _canHost && _hosting;
  int? get _guestToy => _welcoming ? _shopGuests[_visits].toy : null;

  void _pauseVisits() {
    _hosting = false;
    _guestCarry = null;
    _tryAgain = false;
  }

  void _chooseGuestToy(int index) {
    if (!_welcoming || _busy || _guestCarry != null) return;
    if (_guestToy != index) {
      setState(() => _tryAgain = true);
      return;
    }
    final shelf = _placements[index];
    final x = _hallLayout.count == 1 ? _shelfX :
        .04 + (shelf + .5) * (.70 / _hallLayout.count);
    _go(Offset(x, .78), () {
      _guestCarry = index;
      _tryAgain = false;
    });
  }

  void _giveToyToGuest() {
    if (!_welcoming || _busy || _guestCarry != _guestToy) return;
    _go(const Offset(.19, .91), () {
      _visits++;
      _guestCarry = null;
      if (_visits == _shopGuests.length) _pauseVisits();
      _save();
    });
  }
  int _deliveryCount = 0;
  int _packed = 0;
  int? _packingToy;
  bool _packing = false, _wrongBundleToy = false;

  bool get _canPack => _ready && _allGuestsServed && !_workshop &&
      !_listingRoom && !_carryTrain && _deliveryCount < _bundleOrders.length;
  bool get _packingOrder => _canPack && _packing;

  void _pausePacking() {
    _packing = false;
    _packingToy = null;
    _packed = 0;
    _wrongBundleToy = false;
  }

  int get _orderMask {
    final (a, b) = _bundleOrders[_deliveryCount];
    return (1 << a) | (1 << b);
  }

  void _chooseBundleToy(int index) {
    if (!_packingOrder || _busy || _packingToy != null) return;
    final bit = 1 << index;
    if (_orderMask & bit == 0 || _packed & bit != 0) {
      setState(() => _wrongBundleToy = true);
      return;
    }
    final shelf = _placements[index];
    final x = _hallLayout.count == 1 ? _shelfX :
        .04 + (shelf + .5) * (.70 / _hallLayout.count);
    _go(Offset(x, .78), () {
      _packingToy = index;
      _wrongBundleToy = false;
    });
  }

  void _packToy() {
    final toy = _packingToy;
    if (toy == null || !_packingOrder || _busy) return;
    _go(const Offset(.18, .89), () {
      _packed |= 1 << toy;
      _packingToy = null;
      if (_packed == _orderMask) {
        _deliveryCount++;
        _packed = 0;
        if (_deliveryCount == _bundleOrders.length) _pausePacking();
        _save();
      }
    });
  }
  bool _listingFlow = false;
  late bool _showListings = widget.savedListingId != null;
  bool get _canSwitch => widget.onAddListing != null || widget.onPublishLabels != null;
  bool get _listingRoom => !_workshop && _showListings;
  int get _hallShelfCount {
    if (!_listingRoom) return _hallLayout.count;
    final (items, layout) = _inventory;
    return items.fold(_hallLayout.count, (count, item) {
      final slot = layout.placements[item.id] ?? item.preferredShelf;
      return slot == null ? count : math.max(count, slot.clamp(0, 3).toInt() + 1);
    });
  }

  void _switchRoom(bool listings) {
    if (_showListings == listings || !_ready || _busy || _choosingShelfSpot || _listingFlow) return;
    setState(() {
      _showListings = listings;
      _react(ShopPetMood.curious);
      _carryTrain = false;
      _pauseVisits();
      _pausePacking();
    });
    if (listings) _loadInventory();
  }
  bool _inventoryFailed = false;
  int _inventoryRequest = 0;
  (List<Listing>, ShopShelfLayout) _inventory = (const [], const ShopShelfLayout());

  @override
  bool get refreshVisibleListings => widget.loadInventory != null;
  @override
  Future<void> refreshListingVisibility() async {
    if (_listingRoom && !_listingFlow) await _loadInventory();
  }

  Future<void> _loadInventory() async {
    final loader = widget.loadInventory;
    if (loader == null) return;
    final request = ++_inventoryRequest;
    try {
      final result = await loader();
      if (mounted && request == _inventoryRequest) setState(() {
        _inventory = result;
        _inventoryFailed = false;
      });
    } catch (_) {
      if (mounted && request == _inventoryRequest) setState(() => _inventoryFailed = true);
    }
  }

  Future<void> _runListingFlow(Future<void> Function() action, {bool showOwnAfterSave = false}) async {
    if (_listingFlow || _busy || (!_listingRoom && _carry != null)) return;
    _listingFlow = true;
    final before = _inventory.$1.map((item) => item.id).toSet();
    try {
      await action();
      if (mounted) await _loadInventory();
      if (mounted && _inventory.$1.any((item) => item.status == 'pending' && !before.contains(item.id))) {
        setState(() {
          if (showOwnAfterSave) _showListings = true;
          _react(ShopPetMood.proud);
        });
      }
    } finally {
      _listingFlow = false;
    }
  }

  Future<void> _addToShowcase(int shelf, String label) {
    final add = widget.onAddListing;
    if (add == null) return Future<void>.value();
    return _runListingFlow(() async {
      final deal = await chooseShelfListingDeal(context, shelf, label);
      if (mounted && deal != null) await add(shelf, label, deal);
    }, showOwnAfterSave: true);
  }

  Widget _showcaseGuide() => Card(
    color: const Color(0xffe8f5ff),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SizedBox.square(dimension: 57, child: ShopPetPerformance(
            child: widget.hero, mood: _petMood, cue: _petCue,
          )),
          const SizedBox(width: 10),
          const Expanded(child: Text('Від фото до нової домівки', style: TextStyle(
            color: Color(0xff1e3d64), fontSize: 19, fontWeight: FontWeight.w900,
          ))),
        ]),
        const SizedBox(height: 8),
        const Wrap(spacing: 8, runSpacing: 6, children: [
          _ShowcaseStep(Icons.camera_alt_outlined, '1. Фото'),
          _ShowcaseStep(Icons.edit_outlined, '2. Назва й опис'),
          _ShowcaseStep(Icons.family_restroom, '3. Підтвердить дорослий'),
        ]),
        const SizedBox(height: 8),
        const Text('Натисни полицю, щоб додати іграшку. Підпис полиці підкаже, що з нею можна зробити.'),
        if (widget.onAddListing != null)
          TextButton.icon(
            key: const ValueKey('shop-showcase-add'),
            onPressed: !_ready || _busy ? null : () => _addToShowcase(0, _showcaseLabel(0)),
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Додати іграшку на вітрину'),
          ),
      ]),
    ),
  );

  List<Listing> _realToys(int shelf) {
    final (toys, layout) = _inventory;
    final items = [
      for (var i = 0; i < toys.length; i++)
        if ((layout.placements[toys[i].id] ?? toys[i].preferredShelf ??
          i % _hallShelfCount).clamp(0, _hallShelfCount - 1) == shelf) toys[i],
    ];
    final saved = items.indexWhere((item) => item.id == widget.savedListingId);
    if (saved > 0) items.insert(0, items.removeAt(saved));
    return items;
  }

  Future<void> _openShelfListings(int shelf, List<Listing> listings) =>
    _runListingFlow(() async {
      final item = await chooseShelfToy(context, 'Полиця ${shelf + 1}', listings);
      if (mounted && item != null) await widget.onOpenListing?.call(item);
    });
  VoidCallback? _arrive;
  static final _pendingWrites = <String, Future<void>>{};

  int get _stocked => _toys.asMap().keys
    .where((i) => (_stock & (1 << i)) != 0).length;
  bool get _complete => _stock == 7;
  bool get _allGuestsServed => _visits == _shopGuests.length;
  int get _trainSteps => _trainShelf != null ? 4 : _trainReady ? 3 : _trainCare;
  int get _goalCount => (_complete ? 1 : 0) + (_allGuestsServed ? 1 : 0) +
    (_trainShelf != null ? 1 : 0);

  void _enterWorkshop() {
    if (!_complete || _workshop || _listingRoom) return;
    _go(const Offset(.84, .79), () {
      _pauseVisits();
      _pausePacking();
      _carryTrain = false;
      _workshop = true;
      _feet = const Offset(.32, .86);
    });
  }

  void _leaveWorkshop({bool invite = false}) {
    _go(const Offset(.23, .80), () {
      _workshop = false;
      _hosting = invite;
      _feet = const Offset(.81, .82);
    });
  }

  Future<void> _openJournal() async {
    if (!_ready || _listingRoom || _busy) return;
    final next = !_complete ? ShopGoal.shelves
      : _carryTrain ? ShopGoal.train
      : !_allGuestsServed ? ShopGoal.guests
      : _trainShelf == null ? ShopGoal.train : null;
    final result = await showModalBottomSheet<ShopJournalResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ShopJournal(
        stocked: _stocked,
        greeted: _visits,
        trainSteps: _trainSteps,
        trophySpot: _trophySpot,
        next: next,
        action: switch (next) {
          ShopGoal.shelves => 'До вітрини',
          ShopGoal.guests => _welcoming ? 'До гостя' : 'Зустріти гостя',
          ShopGoal.train => _carryTrain ? 'До полиці'
            : _workshop ? 'До верстака' : 'До майстерні',
          null => 'До крамнички',
        },
      ),
    );
    if (!mounted || _listingRoom || _busy || result == null) return;
    if (result.spot case final spot?) {
      if (_goalCount != ShopGoal.values.length) return;
      if (_trophySpot != spot) {
        setState(() => _trophySpot = spot);
        _save();
      }
      if (_workshop) _leaveWorkshop();
      return;
    }
    final target = result.next;
    if (target == ShopGoal.guests) {
      if (_workshop) {
        _leaveWorkshop(invite: true);
      } else if (_canHost && !_hosting) {
        setState(() => _hosting = true);
      }
    } else if (target == ShopGoal.train && !_carryTrain) {
      _enterWorkshop();
    }
  }
  bool get _busy => _walk.isAnimating;

  @override
  void initState() {
    super.initState();
    _walk.addStatusListener(_finish);
    _restore();
    _loadInventory();
  }

  Future<void> _restore() async {
    List<String>? data;
    try {
      await _pendingWrites[_key];
      data = await _storage.getStringList(_key);
    } catch (_) {
      // A fresh room is still playable if storage cannot be read.
    }
    if (!mounted) return;
    final saved = data;
    setState(() {
      if (saved != null && saved.length >= 4) {
        _open = saved[0] == '1';
        _stock = _open ? ((int.tryParse(saved[1]) ?? 0) & 7) : 0;
        final x = double.tryParse(saved[2]);
        _shelfX = x != null && x.isFinite ? x.clamp(.29, .66).toDouble() : .59;
        _mint = _complete && saved[3] == '1';
        if (saved.length >= 5) {
          try {
            final savedRooms = jsonDecode(saved[4]);
            if (savedRooms is Map) {
              final visits = savedRooms['visits'];
              _visits = _complete && visits is int
                  ? visits.clamp(0, _shopGuests.length).toInt() : 0;
              final orders = savedRooms['bundles'];
              if (_allGuestsServed && orders is int) {
                _deliveryCount = orders.clamp(0, _bundleOrders.length).toInt();
              }
              _hallLayout = ShopRoomLayout.fromJson(savedRooms['hall']);
              _workshopLayout = ShopRoomLayout.fromJson(savedRooms['workshop']);
              final bench = savedRooms['bench'];
              if (_complete && bench is Map) {
                final care = bench['care'];
                _trainCare = care is int ? care.clamp(0, 2).toInt() : 0;
                if (_trainCare == 2) {
                  final paint = bench['paint'];
                  for (final candidate in _TrainPaint.values) {
                    if (paint == candidate.name) _trainPaint = candidate;
                  }
                  final shelf = bench['shelf'];
                  if (_trainPaint != null && shelf is int) {
                    _trainShelf = shelf.clamp(0, _hallLayout.count - 1).toInt();
                  }
                }
              }
              if (_goalCount == ShopGoal.values.length) {
                final savedSpot = savedRooms['trophy'];
                for (final spot in ShopTrophySpot.values) {
                  if (savedSpot == spot.name) _trophySpot = spot;
                }
              }
              final placements = savedRooms['placements'];
              if (placements is List && placements.length == _toys.length) {
                for (var i = 0; i < _toys.length; i++) {
                  final shelf = placements[i];
                  if (shelf is int) _placements[i] = shelf.clamp(0, _hallLayout.count - 1).toInt();
                }
              }
            }
          } on FormatException {
            // The original quest and its progress still load.
          }
        }
      }
      _ready = true;
    });
  }

  void _save() {
    final snapshot = [
      _open ? '1' : '0', '$_stock', '$_shelfX', _mint ? '1' : '0',
      jsonEncode({
        'hall': _hallLayout.toJson(), 'workshop': _workshopLayout.toJson(),
        'placements': _placements, 'visits': _visits,
        'bench': {'care': _trainCare, 'paint': _trainPaint?.name, 'shelf': _trainShelf},
        if (_trophySpot case final spot?) 'trophy': spot.name,
        if (_deliveryCount > 0) 'bundles': _deliveryCount,
      }),
    ];
    final previous = _pendingWrites[_key] ?? Future<void>.value();
    late final Future<void> write;
    write = previous.then((_) async {
      try {
        await _storage.setStringList(_key, snapshot);
        if (mounted && _saveFailed) setState(() => _saveFailed = false);
      } catch (_) {
        if (mounted && !_saveFailed) setState(() => _saveFailed = true);
      } finally {
        if (identical(_pendingWrites[_key], write)) _pendingWrites.remove(_key);
      }
    });
    _pendingWrites[_key] = write;
  }

  @override
  void dispose() {
    _walk.removeStatusListener(_finish);
    _walk.dispose();
    super.dispose();
  }

  void _finish(AnimationStatus status) {
    if (!mounted || status != AnimationStatus.completed) return;
    final action = _arrive;
    _arrive = null;
    setState(() {
      _feet = _to;
      action?.call();
    });
  }

  void _go(Offset target, [VoidCallback? arrive]) {
    if (!_ready || _busy) return;
    final next = Offset(target.dx.clamp(.12, .88).toDouble(),
      target.dy.clamp(.73, .94).toDouble());
    if ((next.dx - _feet.dx).abs() > .015) _facingLeft = next.dx < _feet.dx;
    final distance = (next - _feet).distance;
    if (MediaQuery.disableAnimationsOf(context) || distance < .015) {
      setState(() {
        _feet = next;
        arrive?.call();
      });
      return;
    }
    _from = _feet;
    _to = next;
    _arrive = arrive;
    _walk.duration = Duration(milliseconds: (260 + distance * 730).round());
    setState(() { _walk.forward(from: 0); });
  }

  String get _hint {
    if (!_ready) return 'Відчиняємо крамничку…';
    if (_choosingShelfSpot) return 'Куди поставити полицю? Обери місце. Іграшки залишаться на ній.';
    if (_shelfDestination != null) return '${widget.name} пересуває полицю разом з іграшками.';
    if (_listingRoom) return 'Торкнися полиці, щоб додати іграшку.';
    if (_workshop) {
      if (_trainCare == 0) return 'На верстаку старий потяг. Торкнися його, щоб витерти пил.';
      if (_trainCare == 1) return 'Тепер прикріпи коліщатко. Торкнися верстака ще раз.';
      if (!_trainReady) return 'Коліщатка на місці! Обери колір потяга.';
      return _trainShelf == null
        ? 'Потяг готовий. Віднеси його на ігрову вітрину!'
        : 'Потяг уже на вітрині. Можеш змінити його колір.';
    }
    if (_carryTrain) return 'Торкнися полиці, щоб поставити потяг на вітрину.';
    if (!_open) return 'Торкнися коробки. ${widget.name} розпакує полицю.';
    if (_carry != null) return 'Торкнися полиці, щоб поставити іграшку.';
    if (_welcoming) {
      final guest = _shopGuests[_visits];
      final toy = _toys[guest.toy].label.toLowerCase();
      if (_guestCarry != null) return 'Торкнися гостя, щоб передати іграшку.';
      return _tryAgain
        ? 'Спробуй іншу іграшку. Гість шукає: $toy.'
        : '${guest.name} шукає: $toy. Знайди іграшку на полиці.';
    }
    if (_packingOrder) {
      if (_packingToy != null) return 'Поклади іграшку в кошик біля підлоги.';
      return _wrongBundleToy ? 'Поглянь на картку й обери іншу іграшку.'
          : 'Збери дві іграшки з картки. Порядок не має значення.';
    }
    if (_complete) return _visits == _shopGuests.length
      ? 'Усі троє знайшли іграшки! Майстерня теж відкрита.'
      : 'Вітрина готова! Запроси гостей або торкнися дверей майстерні.';
    return _hallLayout.count == 1
      ? 'Торкнися іграшки, щоб підняти її, або перестав полицю разом з улюбленцем.'
      : 'Торкнися іграшки, а потім вибери для неї полицю.';
  }

  bool _guideObject(String id) {
    if (!_ready || _listingRoom || _busy) return false;
    if (_workshop) return id == 'workbench' && _canCareTrain;
    if (_carryTrain) return false;
    if (!_open) return id == 'box';
    if (_carry != null) return false;
    if (_complete) {
      if (_welcoming) return id == 'visitor' && _guestCarry != null;
      return id == 'door';
    }
    if (!id.startsWith('toy-')) return false;
    final next = _toys.asMap().keys.firstWhere((i) => (_stock & (1 << i)) == 0);
    return id == 'toy-$next';
  }

  Widget _guideFrame(Widget image, {required String key}) => Stack(
    fit: StackFit.expand,
    children: [
      image,
      Positioned.fill(child: IgnorePointer(child: DecoratedBox(
        key: ValueKey(key),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xffffe18a), width: 3),
        ),
      ))),
      const Positioned(top: 1, right: 1, child: IgnorePointer(child:
        _GuideDot())),
    ],
  );

  Widget _object(String id, String label, Widget image, VoidCallback? onTap) =>
      Semantics(label: label, button: true, enabled: onTap != null,
        child: GestureDetector(
          key: ValueKey('shop-adventure-$id'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: _guideObject(id)
            ? _guideFrame(Center(child: image), key: 'shop-guide-$id')
            : Center(child: image),
        ));

  Future<void> _editRoom() async {
    if (!_ready || _busy || _choosingShelfSpot) return;
    final workshop = _workshop;
    final edited = await Navigator.of(context).push<ShopRoomLayout>(MaterialPageRoute(
      builder: (_) => ShopRoomEditor(layout: _layout, workshop: workshop,
        publishedLabels: workshop ? const [] : _inventory.$2.labels),
    ));
    if (!mounted || edited == null) return;
    setState(() {
      if (workshop) {
        _workshopLayout = edited;
      } else {
        _hallLayout = edited;
        if (_trainShelf case final shelf?) {
          _trainShelf = shelf.clamp(0, edited.count - 1).toInt();
        }
        for (var i = 0; i < _placements.length; i++) {
          if (_placements[i] >= edited.count) _placements[i] = 0;
        }
      }
    });
    _save();
  }

  Widget _toy(int index, double size, {bool animated = false}) => SizedBox.square(
    dimension: size,
    child: DimensionalToy(icon: _toys[index].icon, color: _toys[index].color,
      animated: animated, label: null),
  );

  Widget _train(double size, {bool animate = false}) => SizedBox.square(
    dimension: size,
    child: DimensionalToy(
      icon: Icons.train_rounded,
      color: _trainPaint?.color ?? const Color(0xff9c8889),
      animated: animate, label: null,
    ),
  );

  Widget _scene(double width, double height, double viewport) {
    Widget at(double x, double y, double w, double h, Widget child) =>
      Positioned(left: x * width, top: y * height,
        width: w * width, height: h * height, child: child);

    final trophySize = math.min(viewport * .18, height * .18);
    final trophySpot = _trophySpot;

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Stack(clipBehavior: Clip.hardEdge, children: [
        Positioned.fill(child: GestureDetector(
          key: const ValueKey('shop-adventure-floor'),
          behavior: HitTestBehavior.opaque,
          onTapUp: _listingRoom ? null : (event) {
            if (event.localPosition.dy >= height * .69) {
              _go(Offset(event.localPosition.dx / width, event.localPosition.dy / height));
            }
          },
          child: CustomPaint(painter: _RoomPainter(workshop: _workshop, mint: _mint)),
        )),
        if (!_workshop && !_listingRoom && trophySpot != null)
          at(trophySpot.centerX - trophySize / (2 * width), .06,
            trophySize / width, trophySize / height,
            _object('trophy', 'Трофей «Майстер крамнички». ${trophySpot.label}',
              ShopTrophy(spot: trophySpot), _busy ? null : _openJournal)),
        if (!_workshop) ...[
          if (!_listingRoom) at(.76, .28, .22, .45, _object('door',
            _complete ? 'До майстерні' : 'Майстерня, ще зачинено',
            _Prop(kind: 'door', active: _complete),
            !_complete ? null : _enterWorkshop)),
          if (!_open && !_listingRoom)
            at(.14, .59, .25, .19, _object('box', 'Розпакувати коробку з полицею',
              const _Prop(kind: 'box'), () => _go(const Offset(.29, .80), () {
                _open = true;
                _react(ShopPetMood.excited);
                _save();
              })))
          else ...[
            for (var shelf = 0; shelf < _hallShelfCount; shelf++)
              if (_hallShelfCount == 1)
                AnimatedBuilder(
                  animation: _walk,
                  child: _shelf(shelf, _listingRoom ? .59 : _shelfX, viewport),
                  builder: (_, child) {
                    final x = _listingRoom ? .59 : _shelfDestination == null ? _shelfX
                      : _shelfX + (_shelfDestination! - _shelfX) * _pushProgress;
                    return at(x - .23, .26, .46, .46, child!);
                  },
                )
              else
                at(.04 + shelf * (.70 / _hallShelfCount), .27,
                  .66 / _hallShelfCount, .45, _shelf(shelf,
                    .04 + (shelf + .5) * (.70 / _hallShelfCount), viewport)),
            if (!_listingRoom) for (var i = 0; i < _toys.length; i++)
              if ((_stock & (1 << i)) == 0 && _carry != i)
                at(.10 + i * .17, .69, .16, .15, _object('toy-$i',
                  'Підняти: ${_toys[i].label}',
                  DecoratedBox(decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: Color(0xfffff4d7),
                    boxShadow: [BoxShadow(color: Color(0x55495860), blurRadius: 6, offset: Offset(0, 3))],
                  ), child: Padding(padding: const EdgeInsets.all(7),
                    child: _toy(i, viewport * .105))),
                  _carry != null ? null : () => _go(Offset(.18 + i * .17, .87),
                    () { _carry = i; _react(ShopPetMood.thoughtful); }))),
          ],
        ] else ...[
          at(.07, .29, .23, .45, _object('back-room', 'До торгової зали',
            const _Prop(kind: 'door', active: true),
            _leaveWorkshop)),
          for (var shelf = 0; shelf < _workshopLayout.count; shelf++)
            at(.32 + shelf * (.65 / _workshopLayout.count), .37,
              .60 / _workshopLayout.count, .35,
              _shelf(shelf, .32 + (shelf + .5) * (.65 / _workshopLayout.count), viewport)),
          at(.43, .64, (viewport * .39) / width, .26,
            _object('workbench',
              _trainCare == 0 ? 'Витерти пил з потяга'
                : _trainCare == 1 ? 'Прикріпити коліщатко' : 'Верстак майстерні',
              _Workbench(
                train: _trainShelf == null
                  ? KeyedSubtree(key: ValueKey((_trainCare, _trainPaint)),
                    child: _train(viewport * .145, animate: true))
                  : Icon(Icons.auto_awesome_rounded, size: viewport * .095,
                    color: const Color(0xfff2a83a)),
                icon: _trainCare == 0 ? Icons.cleaning_services_rounded
                  : _trainCare == 1 ? Icons.build_circle_rounded
                  : Icons.palette_rounded,
              ),
              _canCareTrain ? _careForTrain : null,
            ),
          ),
        ],
        if (_packingOrder)
          at(.035, .77, (viewport * .24) / width, .22,
            _object('bundle-basket', 'Кошик замовлення, покласти іграшку',
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(19),
                  gradient: const LinearGradient(colors: [Color(0xffffe2ae), Color(0xffb87948)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                  border: Border.all(color: const Color(0xffa06640), width: 2),
                  boxShadow: const [BoxShadow(color: Color(0x507c4e3f), blurRadius: 7, offset: Offset(0, 4))],
                ),
                child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (_packed == 0) const Icon(Icons.shopping_basket_outlined, color: Color(0xff723f32)),
                  for (final i in [0, 1, 2])
                    if (_packed & (1 << i) != 0) _toy(i, viewport * .095),
                ])),
              ),
              _busy || _packingToy == null ? null : _packToy)),
        if (_welcoming)
          at(.025, .77, (viewport * .25) / width, .225,
            TweenAnimationBuilder<double>(
              key: ValueKey('shop-guest-entrance-$_visits'),
              tween: Tween(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero : const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              builder: (_, value, child) => Transform.translate(
                offset: Offset(-18 * (1 - value), 0),
                child: Opacity(opacity: value, child: child)),
              child: _object(
                'visitor', '${_shopGuests[_visits].name}: передати іграшку',
                _GuestPortrait(
                  kind: _shopGuests[_visits].kind,
                  tint: _shopGuests[_visits].tint,
                  waiting: _guestCarry == null,
                  toy: _toy(_shopGuests[_visits].toy, viewport * .079),
                ),
                _guestCarry == null || _busy ? null : _giveToyToGuest,
              ),
            ),
          ),
        if (!_listingRoom) AnimatedBuilder(animation: _walk, builder: (_, __) {
          final moving = _busy;
          final via = _walkVia;
          final pushing = moving && via != null && _walk.value >= _walkSplit;
          final feet = !moving ? _feet : via == null
            ? Offset.lerp(_from, _to, Curves.easeInOut.transform(_walk.value))!
            : pushing ? Offset.lerp(via, _to, _pushProgress)!
            : Offset.lerp(_from, via, Curves.easeInOut.transform(_walk.value / _walkSplit))!;
          final left = moving && via != null
            ? (pushing ? _to.dx < via.dx : via.dx < _from.dx) : _facingLeft;
          final hop = moving && !pushing ? math.sin(_walk.value * math.pi * 8).abs() * .018 : 0.0;
          final depth = ((feet.dy - .73) / .21).clamp(0.0, 1.0);
          final scale = .86 + depth * .14;
          final heroWidth = viewport * .27 * scale / width;
          final heroHeight = .25 * scale;
          return Positioned.fill(child: IgnorePointer(child: Stack(children: [
            if (widget.hero case PetPortrait(grounded: false))
              at(feet.dx - heroWidth * .32, feet.dy - heroHeight * .06,
                heroWidth * .64, heroHeight * .13,
                PetFloorContact(airborne: hop / .018,
                  tint: const Color(0xff583a40))),
            at(feet.dx - heroWidth / 2, feet.dy - heroHeight * .94 - hop,
              heroWidth, heroHeight, Stack(fit: StackFit.expand, children: [
                Transform.flip(flipX: left, child: ShopPetPerformance(
                  child: widget.hero, mood: _petMood, cue: _petCue,
                )),
                if ((_carry ?? _guestCarry ?? _packingToy) case final toy?)
                  Align(alignment: const Alignment(.79, .60),
                    child: _toy(toy, viewport * .105)),
                if (_carryTrain)
                  Align(alignment: const Alignment(.79, .60),
                    child: _train(viewport * .125)),
              ])),
          ])));
        }),
        if (_choosingShelfSpot)
          const Positioned.fill(child: AbsorbPointer(
            child: ColoredBox(color: Color(0x118e65d4)),
          )),
      ]),
    );
  }

  String _showcaseLabel(int shelf) =>
      _hallLayout.showcaseLabel(shelf, _inventory.$2.labelAt(shelf));

  Widget _shelf(int shelf, double center, double viewport) {
    final stocking = !_workshop && !_listingRoom && (_carry != null || _carryTrain);
    final showTrain = !_workshop && !_listingRoom && _trainShelf == shelf && _trainReady;
    final single = !_listingRoom && !_workshop && _layout.count == 1;
    // An idle shelf in the shop is also an entry to real listings. Carrying
    // toys, welcoming guests and packing orders keep their game-only taps.
    final add = !_workshop && _ready && !_busy && !stocking &&
      !_choosingShelfSpot && !_welcoming && !_packingOrder &&
      widget.onAddListing != null;
    final label = _listingRoom || add ? _showcaseLabel(shelf) : _layout.labels[shelf];
    void addListing() => _addToShowcase(shelf, label);
    final realToys = _listingRoom ? _realToys(shelf) : const <Listing>[];
    final photoLoader = widget.signPhoto;
    final objects = [
      if (!_workshop && !_listingRoom)
        for (var i = 0; i < _toys.length; i++)
          if ((_stock & (1 << i)) != 0 && _placements[i] == shelf) i,
    ];
    return Semantics(
      label: label.isEmpty ? 'Полиця ${shelf + 1}' : 'Полиця ${shelf + 1}: $label',
      button: stocking || add,
      child: GestureDetector(
        key: ValueKey(_workshop ? 'shop-workshop-shelf-$shelf' :
          shelf == 0 ? 'shop-adventure-shelf' : 'shop-adventure-shelf-$shelf'),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: single && !_busy && _carry == null && !_carryTrain
          ? (e) => setState(() {
              _previousShelfX = null;
              _shelfX = (_shelfX + e.delta.dx / (viewport * _layout.widthFactor))
                .clamp(.29, .66).toDouble();
            }) : null,
        onHorizontalDragEnd: single ? (_) => _save() : null,
        onHorizontalDragCancel: single ? _save : null,
        onTap: _carryTrain && stocking ? () => _placeTrain(shelf, center)
          : stocking ? () => _go(Offset(center, .78), () {
          final toy = _carry;
          if (toy == null) return;
          _stock |= 1 << toy;
          _placements[toy] = shelf;
          _carry = null;
          _react(_complete ? ShopPetMood.excited : ShopPetMood.proud);
          _save();
        }) : add ? addListing
          : objects.isNotEmpty ? () => setState(() => _toyPulse++) : null,
        child: LayoutBuilder(builder: (_, box) {
          final visibleToys = box.maxWidth >= 125 ? 2 : 1;
          final shelfImage = Stack(fit: StackFit.expand, children: [
          const _Prop(kind: 'shelf'),
          if (label.isNotEmpty) Positioned(left: 4, right: 4, top: box.maxHeight * .09,
            child: DecoratedBox(decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: ShelfListingDeal.forLabel(label)?.color ?? const Color(0xfffff4dc),
            ), child: Center(child: Padding(
              padding: const EdgeInsets.all(3),
              child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ))),
          ),
          if (realToys.isNotEmpty && widget.onOpenListing != null && !stocking)
            Positioned(left: 5, right: 9, bottom: box.maxHeight * .16,
              height: box.maxHeight * .43,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final item in realToys.take(visibleToys))
                  Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Tooltip(
                    message: item.status == 'pending' ? '${item.title} · На підтвердженні' : item.title,
                    child: KeyedSubtree(key: ValueKey('room-listing-${item.id}'),
                      child: ShopPhotoMiniature(title: item.title, path: item.photoPath,
                        loadPhoto: photoLoader ?? (_) async => '',
                        onOpen: () => _runListingFlow(() => widget.onOpenListing!(item)),
                      ),
                    ),
                  ))),
                if (realToys.length > visibleToys)
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: FilledButton.tonal(
                    key: ValueKey('room-shelf-listings-$shelf'),
                    onPressed: () => _openShelfListings(shelf, realToys),
                    child: Text('+${realToys.length - visibleToys}'),
                  ))),
              ]),
            ),
          if (showTrain) Positioned(
            left: 3, right: 3, bottom: box.maxHeight * .135,
            height: box.maxHeight * .23,
            child: Tooltip(
              message: 'Потяг з майстерні',
              child: Center(child: _train(
                math.max(8, math.min(box.maxWidth - 6, viewport * .12)),
              )),
            ),
          ),
          if (objects.isNotEmpty) Positioned(left: 5, right: 5, bottom: box.maxHeight * .35,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final index in objects)
                KeyedSubtree(key: ValueKey((index, _toyPulse)),
                  child: Semantics(
                    label: _toys[index].label,
                    button: !_busy && (_welcoming && _guestCarry == null || _packingOrder && _packingToy == null),
                    child: GestureDetector(
                      key: ValueKey('shop-shelf-toy-$index'),
                      behavior: HitTestBehavior.opaque,
                      onTap: stocking ? null : _welcoming
                        ? _busy || _guestCarry != null ? null : () => _chooseGuestToy(index)
                        : _packingOrder ? _busy || _packingToy != null
                          ? null : () => _chooseBundleToy(index)
                        : () => setState(() => _toyPulse++),
                      child: Opacity(
                        opacity: _guestCarry == index || _packingToy == index ? .24 : 1,
                        child: _toy(index, math.max(4, math.min(viewport * .11,
                          (box.maxWidth - 12) / objects.length)), animated: true),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          if (add)
            Positioned(left: 1, right: 1, bottom: box.maxHeight * .015,
              height: math.min(42, box.maxHeight * .25),
              child: Center(child: Material(
                color: const Color(0xff503560),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  key: ValueKey('shelf-add-listing-$shelf'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: addListing,
                  child: Tooltip(
                    message: 'Додати оголошення на полицю ${shelf + 1}',
                    child: const SizedBox(width: 44, height: 42,
                      child: Icon(Icons.add_a_photo_outlined,
                        color: Color(0xfffff3da), size: 17)),
                  ),
                ),
              )),
            ),
          ]);
          return stocking && !_busy
            ? _guideFrame(shelfImage, key: 'shop-guide-shelf-$shelf')
            : shelfImage;
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: (_listingRoom ? TownSection.fair : TownSection.shop).canvas,
    appBar: AppBar(
      backgroundColor: (_listingRoom ? TownSection.fair : TownSection.shop).surface,
      foregroundColor: (_listingRoom ? TownSection.fair : TownSection.shop).ink,
      surfaceTintColor: Colors.transparent,
      title: Text(_listingRoom ? 'Моя вітрина' : _workshop ? 'Майстерня' : 'Відкрий свою крамничку',
        maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: [
        if (!_listingRoom)
          IconButton(
            key: const ValueKey('shop-open-journal'),
            tooltip: 'Журнал крамнички',
            onPressed: _ready && !_busy ? _openJournal : null,
            icon: Badge(
              isLabelVisible: _ready,
              label: Text('$_goalCount/3'),
              child: const Icon(Icons.menu_book_rounded),
            ),
          ),
      ],
    ),
    body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 540),
      child: ListView(padding: const EdgeInsets.all(14), children: [
        if (!_workshop && _canSwitch) Wrap(
          spacing: 8, runSpacing: 4,
          children: [
            ChoiceChip(
              key: const ValueKey('shop-mode-play'),
              label: const Text('Ігрові іграшки'), avatar: const Icon(Icons.pets, size: 18),
              selected: !_showListings,
              onSelected: !_ready || _busy || _choosingShelfSpot ? null : (_) => _switchRoom(false),
            ),
            ChoiceChip(
              key: const ValueKey('shop-mode-listings'),
              label: const Text('Мої іграшки'), avatar: const Icon(Icons.photo_camera_outlined, size: 18),
              selectedColor: const Color(0xffccecff),
              selected: _showListings,
              onSelected: !_ready || _busy || _choosingShelfSpot ? null : (_) => _switchRoom(true),
            ),
          ],
        ),
        if (_listingRoom && widget.savedListingId != null)
          for (final item in _inventory.$1.where((item) => item.id == widget.savedListingId))
            Card(child: ListTile(
              key: const ValueKey('saved-toy-showcase-card'),
              leading: const Icon(Icons.toys_outlined),
              title: Text(item.title),
              subtitle: Text(item.status == 'pending' ? 'Очікує підтвердження дорослого' : 'Опубліковано'),
              onTap: widget.onOpenListing == null ? null
                : () => _runListingFlow(() => widget.onOpenListing!(item)),
            )),
        _ShopGuideBanner(
          title: _listingRoom ? 'Друге життя іграшки' : _workshop ? 'Майстерня іграшок'
            : _carryTrain ? 'Потяг на вітрину'
            : _packingOrder ? 'Набір ${_deliveryCount + 1} із ${_bundleOrders.length}'
            : _welcoming ? 'Гість ${_visits + 1} із ${_shopGuests.length}'
            : !_open ? '1 · Відкрий коробку' : _complete ? 'Крамничку відкрито!'
            : '2 · Розклади іграшки',
          icon: _listingRoom ? Icons.photo_camera_outlined : _workshop ? Icons.brush_outlined
            : _welcoming ? Icons.emoji_people_rounded
            : !_open ? Icons.inventory_2_outlined : _complete ? Icons.door_front_door_outlined
            : _carry == null ? Icons.toys_outlined : Icons.touch_app_outlined,
          text: _hint,
          marketplace: _listingRoom,
        ),
        if (_canHost && !_hosting && !_choosingShelfSpot)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const ValueKey('shop-invite-visitors'),
              onPressed: _busy ? null : () => setState(() => _hosting = true),
              icon: const Icon(Icons.emoji_people_rounded),
              label: Text(_visits == 0 ? 'Запросити гостей' : 'Зустріти наступного гостя'),
            ),
          ),
        if (_canPack && !_packing && !_choosingShelfSpot)
          Align(alignment: Alignment.centerLeft, child: FilledButton.tonalIcon(
            key: const ValueKey('shop-start-bundles'),
            icon: const Icon(Icons.shopping_basket_rounded),
            onPressed: _busy ? null : () => setState(() => _packing = true),
            label: Text(_deliveryCount == 0 ? 'Зібрати набори' : 'Продовжити набори'),
          )),
        if (_packingOrder)
          Wrap(spacing: 6, children: [
            for (final i in [0, 1, 2])
              if (_orderMask & (1 << i) != 0)
                Chip(
                  key: ValueKey('shop-order-toy-$i'),
                  avatar: Icon(_packed & (1 << i) != 0 ? Icons.check : _toys[i].icon, size: 17),
                  label: Text(_toys[i].label),
                ),
          ]),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (_, constraints) {
          final width = constraints.maxWidth;
          final height = width * 1.12;
          final expanded = width * _layout.widthFactor;
          final room = SizedBox(width: expanded, height: height,
            child: _scene(expanded, height, width));
          return _layout.widthStep == 0 ? room : SingleChildScrollView(
            key: ValueKey(_workshop ? 'shop-pan-workshop' : 'shop-pan-hall'),
            scrollDirection: Axis.horizontal,
            child: room,
          );
        }),
        const SizedBox(height: 12),
        if (_packingOrder && _packingToy == null)
          Wrap(spacing: 6, children: [
            for (var i = 0; i < _toys.length; i++)
              ActionChip(
                key: ValueKey('shop-bundle-choice-$i'),
                label: Text(_toys[i].label),
                onPressed: _busy ? null : () => _chooseBundleToy(i),
              ),
          ]),
        if (_packingOrder && _packingToy != null)
          Align(alignment: Alignment.centerLeft, child: FilledButton.tonalIcon(
            key: const ValueKey('shop-pack-bundle-toy'),
            icon: const Icon(Icons.shopping_basket_outlined),
            label: const Text('Покласти в кошик'),
            onPressed: _busy ? null : _packToy,
          )),
        if (!_listingRoom && !_workshop && _deliveryCount == _bundleOrders.length)
          const ListTile(
            key: ValueKey('shop-bundle-sticker'),
            leading: Icon(Icons.workspace_premium_rounded, color: Color(0xff795199)),
            title: Text('Відзнака «Три чудові набори»'),
            contentPadding: EdgeInsets.zero,
          ),
        if (_welcoming && _guestCarry == null)
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < _toys.length; i++)
                ActionChip(
                  key: ValueKey('shop-guest-choice-$i'),
                  avatar: Icon(_toys[i].icon, size: 18),
                  label: Text(_toys[i].label),
                  onPressed: _busy ? null : () => _chooseGuestToy(i),
                ),
            ],
          ),
        if (_welcoming && _guestCarry != null)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              key: const ValueKey('shop-pass-visitor-toy'),
              icon: const Icon(Icons.redeem_rounded),
              label: const Text('Передати іграшку гостю'),
              onPressed: _busy ? null : _giveToyToGuest,
            ),
          ),
        if (!_workshop && !_listingRoom && _visits == _shopGuests.length)
          const ListTile(
            leading: Icon(Icons.verified_rounded, color: Color(0xffa25c22)),
            title: Text('Відзнака «Друзі крамнички»'),
            subtitle: Text('Три гості знайшли свої іграшки.'),
            contentPadding: EdgeInsets.zero,
          ),
        if (_layout.widthStep > 0) const Text('Проведи вбік по підлозі, щоб оглянути всю кімнату.'),
        if (_workshop) Wrap(spacing: 8, children: [
          for (final (mint, label) in const [(false, 'Персикові стіни'), (true, 'М’ятні стіни')])
            ChoiceChip(label: Text(label), selected: _mint == mint, onSelected: (_) {
              setState(() => _mint = mint);
              _save();
            }),
        ]),
        FilledButton.tonalIcon(
          key: const ValueKey('shop-edit-room'),
          onPressed: !_ready || _busy || _choosingShelfSpot ? null : _editRoom,
          icon: const Icon(Icons.handyman_rounded),
          label: const Text('Облаштувати кімнату'),
        ),
        if (_listingRoom && widget.onPublishLabels != null)
          OutlinedButton.icon(
            key: const ValueKey('room-request-label-publication'),
            onPressed: !_ready || _busy ? null : () {
              final labels = List<String>.generate(_hallLayout.count, _showcaseLabel, growable: false);
              _runListingFlow(() => widget.onPublishLabels!(labels));
            },
            icon: const Icon(Icons.family_restroom),
            label: const Text('Попросити опублікувати підписи'),
          ),
        if (_workshop) ...[
          const SizedBox(height: 10),
          if (_trainCare < 2)
            Align(alignment: Alignment.centerLeft, child: FilledButton.tonalIcon(
              key: const ValueKey('workshop-care'),
              onPressed: _canCareTrain ? _careForTrain : null,
              icon: Icon(_trainCare == 0 ? Icons.cleaning_services_rounded : Icons.build_rounded),
              label: Text(_trainCare == 0 ? 'Витерти пил' : 'Прикріпити коліщатко'),
            ))
          else ...[
            const Text('Колір потяга'),
            Wrap(spacing: 7, runSpacing: 4, children: [
              for (final paint in _TrainPaint.values)
                ChoiceChip(
                  key: ValueKey('workshop-paint-${paint.name}'),
                  avatar: CircleAvatar(backgroundColor: paint.color),
                  label: Text(paint.label),
                  selected: paint == _trainPaint,
                  onSelected: _busy ? null : (_) => _paintTrain(paint),
                ),
            ]),
            if (_trainReady && _trainShelf == null)
              Align(alignment: Alignment.centerLeft, child: FilledButton.icon(
                key: const ValueKey('workshop-take-train'),
                onPressed: _busy ? null : _takeTrainToHall,
                icon: const Icon(Icons.directions_walk_rounded),
                label: const Text('Віднести на вітрину'),
              )),
          ],
        ] else if (!_listingRoom) ...[
          if (_trainShelf != null)
            const Text('Потяг з майстерні вже на ігровій вітрині.'),
          Text('На вітрині: $_stocked із 3'),
          if (_canRearrangeShelf) _shelfControls(),
        ],
        if (_listingRoom) ...[
          if (_inventory.$1.isEmpty && !_inventoryFailed)
            const Text('На цих полицях будуть лише твої іграшки.'),
          const SizedBox(height: 8), _showcaseGuide(),
        ],
        if (_listingRoom && _inventoryFailed) TextButton(onPressed: _loadInventory,
          child: const Text('Не вдалося завантажити оголошення. Повторити')),
        if (_saveFailed) TextButton(
          onPressed: _save, child: const Text('Повторити збереження кімнати')),
      ]),
    ))),
  );
}

class _Workbench extends StatelessWidget {
  const _Workbench({required this.train, required this.icon});

  final Widget train;
  final IconData icon;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
    final h = box.maxHeight;
    final w = box.maxWidth;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(left: w * .05, right: w * .05, bottom: h * .06, height: h * .25,
          child: DecoratedBox(decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(50),
            color: const Color(0x33495a55),
          )),
        ),
        for (final left in [w * .14, w * .72])
          Positioned(left: left, width: w * .14, bottom: h * .11, height: h * .33,
            child: DecoratedBox(decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              color: const Color(0xff945673),
            )),
          ),
        Positioned(left: 2, right: 2, bottom: h * .34, height: h * .25,
          child: DecoratedBox(decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xffffd791), Color(0xffb6686e)],
            ),
          )),
        ),
        Positioned(left: 7, right: 7, bottom: h * .49, height: h * .40,
          child: Center(child: train)),
        Positioned(right: 6, top: 4, child: CircleAvatar(
          backgroundColor: const Color(0xfffff4d7), radius: math.min(14, w * .13),
          child: Icon(icon, size: math.min(17, w * .16), color: const Color(0xff74455c)),
        )),
      ],
    );
  });
}

class _GuestPortrait extends StatelessWidget {
  const _GuestPortrait({required this.kind, required this.tint,
    required this.waiting, required this.toy});

  final String kind;
  final Color tint;
  final bool waiting;
  final Widget toy;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Align(
        alignment: Alignment.bottomCenter,
        child: FractionallySizedBox(
          widthFactor: .9,
          heightFactor: .84,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: tint,
              border: Border.all(color: const Color(0xfffcfff6), width: 2),
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [BoxShadow(
                color: Color(0x40564b49), blurRadius: 5, offset: Offset(0, 3),
              )],
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: PetPortrait(kind: kind),
            ),
          ),
        ),
      ),
      if (waiting)
        Align(
          alignment: Alignment.topRight,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Color(0xfffffbec),
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Color(0x33564b49), blurRadius: 4)],
            ),
            child: Padding(padding: const EdgeInsets.all(2), child: toy),
          ),
        ),
    ],
  );
}

class _GuideDot extends StatelessWidget {
  const _GuideDot();
  @override
  Widget build(BuildContext context) => const CircleAvatar(
    radius: 12, foregroundColor: Color(0xff4c402e), backgroundColor: Color(0xffffe18a),
    child: Icon(Icons.touch_app_rounded, size: 15));
}

class _ShopGuideBanner extends StatelessWidget {
  const _ShopGuideBanner({required this.title, required this.icon, required this.text,
    required this.marketplace});
  final String title, text;
  final IconData icon;
  final bool marketplace;

  @override
  Widget build(BuildContext context) => Semantics(
    key: const ValueKey('shop-guide-banner'),
    liveRegion: true,
    child: Container(
      decoration: BoxDecoration(
        color: marketplace ? const Color(0xffd9f1e6) : const Color(0xffffedc8),
        borderRadius: BorderRadius.circular(23),
      ),
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(radius: 17, backgroundColor: const Color(0xfffbf8ed),
          foregroundColor: const Color(0xff4e4d4b), child: Icon(icon, size: 21)),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(text, style: const TextStyle(height: 1.20)),
        ])),
      ]),
    ),
  );
}

class _ShowcaseStep extends StatelessWidget {
  const _ShowcaseStep(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .84),
      borderRadius: BorderRadius.circular(11)),
    child: Text.rich(TextSpan(style: const TextStyle(color: Color(0xff2b4168)), children: [
      WidgetSpan(child: Icon(icon, size: 16, color: const Color(0xff305b89))),
      TextSpan(text: '  $text'),
    ])),
  );
}

class _RoomPainter extends CustomPainter {
  const _RoomPainter({required this.workshop, required this.mint});
  final bool workshop, mint;

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 360, size.height / 405);
    final p = Paint();
    const wall = Rect.fromLTWH(0, 0, 360, 285);
    c.drawRect(wall, p..shader = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: mint
        ? const [Color(0xffd8f1e7), Color(0xff8ab6a3)]
        : const [Color(0xffffeee4), Color(0xffc7b8ee)],
    ).createShader(wall));
    const glow = Rect.fromLTWH(91, 0, 232, 262);
    c.drawRect(wall, p..shader = const RadialGradient(
      radius: .62, colors: [Color(0xfffdf1db), Color(0x00fff4da)],
    ).createShader(glow));
    p.shader = null;
    final side = Path()..addPolygon(const [
      Offset(0, 0), Offset(20, 22), Offset(20, 274), Offset(0, 296),
    ], true);
    c.drawPath(side, p..color = const Color(0x20815a66));
    final rightWall = Path()..addPolygon(const [
      Offset(334, 19), Offset(360, 0), Offset(360, 296), Offset(334, 273),
    ], true);
    c.drawPath(rightWall, p..color = const Color(0x22734862));
    c.drawLine(const Offset(334, 23), const Offset(334, 273),
      p..color = const Color(0x2bfff6dc)..strokeWidth = 3);
    c.drawRect(const Rect.fromLTWH(0, 273, 360, 11), p..color = const Color(0xfff9e2c3));
    c.drawRect(const Rect.fromLTWH(0, 284, 360, 121), p..shader = const LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xffb398bc), Color(0xfff4d9c7)],
    ).createShader(const Rect.fromLTWH(0, 284, 360, 121)));
    p.shader = null;
    for (var i = -2; i <= 7; i++) {
      c.drawLine(Offset(34 + i * 45.0, 284), Offset(i * 83.0, 405),
        p..color = const Color(0x2e745b8c)..strokeWidth = 1.5);
    }
    for (final y in [304.0, 337.0, 383.0]) {
      c.drawLine(Offset(0, y), Offset(360, y), p..color = const Color(0x30734d46)..strokeWidth = 1.5);
    }
    final rug = Rect.fromLTWH(workshop ? 105 : 38, 326, 240, 70);
    c.drawOval(rug.shift(const Offset(2, 4)), p..color = const Color(0x35684e49));
    c.drawOval(rug, p..color = workshop ? const Color(0xff91b9ae) : const Color(0xffd78d8f));
    c.drawOval(rug.deflate(6), p..color = workshop ? const Color(0xffb1d6ca) : const Color(0xffe7aba5));
    c.drawOval(rug.deflate(13), p..color = workshop ? const Color(0xff8dbbb2) : const Color(0xffd99391));
    if (!workshop) {
      final art = RRect.fromRectAndRadius(const Rect.fromLTWH(190, 71, 57, 48), const Radius.circular(10));
      c.drawShadow(Path()..addRRect(art), const Color(0x557a578a), 3, false);
      c.drawRRect(art, p..color = const Color(0xfff8e5f8));
      c.drawRRect(art.deflate(5), p..color = const Color(0xff6e589e));
      c.drawCircle(const Offset(218, 95), 8, p..color = const Color(0xffffdf8c));
      for (final spot in const [Offset(203, 89), Offset(230, 85), Offset(233, 104)]) {
        c.drawCircle(spot, 1.5, p..color = const Color(0xfffff2cf));
      }
      final light = Path()..addPolygon(const [Offset(37, 123), Offset(108, 125),
        Offset(194, 321), Offset(96, 321)], true);
      c.drawPath(light, p..shader = const LinearGradient(begin: Alignment.topLeft,
        end: Alignment.bottomRight, colors: [Color(0x66fff8de), Color(0x00fff8de)])
        .createShader(const Rect.fromLTWH(37, 123, 157, 198)));
      p.shader = null;
    }
    final window = RRect.fromRectAndRadius(
      Rect.fromLTWH(workshop ? 224 : 34, 53, 87, 107),
      const Radius.circular(23),
    );
    c.drawShadow(Path()..addRRect(window), const Color(0x665e514c), 5, false);
    c.drawRRect(window, p..color = const Color(0xfffbf2d9));
    c.drawRRect(window.deflate(7), p..color = const Color(0xff9bd1d9));
    final glass = window.outerRect.deflate(8);
    c.save();
    c.clipRRect(window.deflate(7));
    for (final o in [Offset(glass.left + 21, 88), Offset(glass.left + 53, 103)]) {
      c.drawOval(Rect.fromCenter(center: o, width: 34, height: 11),
        p..color = const Color(0xbffffaf0));
    }
    c.drawOval(Rect.fromLTWH(glass.left - 8, 126, 106, 40), p..color = const Color(0xff81b59a));
    c.drawLine(Offset(glass.center.dx, 58), Offset(glass.center.dx, 157),
      p..color = const Color(0xfffef4db)..strokeWidth = 5);
    c.drawLine(Offset(glass.left, 112), Offset(glass.right, 112), p..strokeWidth = 5);
    c.restore();
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(window.left - 3, 151, 93, 11),
      const Radius.circular(3)), p..color = const Color(0xffffedc8));
    final banner = Path()..moveTo(127, 47)..quadraticBezierTo(211, 81, 320, 42);
    c.drawPath(banner, p..style = PaintingStyle.stroke..strokeWidth = 2
      ..color = const Color(0xff8e675d));
    p.style = PaintingStyle.fill;
    for (var i = 0; i < 6; i++) {
      final x = 136 + i * 28.0;
      final y = 51 + math.sin(i / 6 * math.pi) * 12;
      c.drawPath(Path()..addPolygon([Offset(x, y), Offset(x + 19, y),
        Offset(x + 10, y + 21)], true), p..color = const [
          Color(0xffe6a15e), Color(0xff8dacb8), Color(0xffb58bb0),
        ][i % 3]);
    }
  }

  @override
  bool shouldRepaint(_RoomPainter old) => old.workshop != workshop || old.mint != mint;
}

class _Prop extends StatelessWidget {
  const _Prop({required this.kind, this.active = false});
  final String kind;
  final bool active;

  @override
  Widget build(BuildContext context) => SizedBox.expand(child:
    CustomPaint(painter: _PropPainter(kind, active)));
}

class _PropPainter extends CustomPainter {
  const _PropPainter(this.kind, this.active);
  final String kind;
  final bool active;

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 100, size.height / 100);
    final p = Paint();
    c.drawOval(const Rect.fromLTWH(5, 85, 91, 13), p..color = const Color(0x4b5b4540));

    void plank(Rect rect, Color a, Color b, [double radius = 4]) {
      c.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)),
        p..color = Colors.white..shader = LinearGradient(begin: Alignment.topLeft,
          end: Alignment.bottomRight, colors: [a, b]).createShader(rect));
      p.shader = null;
    }

    if (kind == 'door') {
      plank(const Rect.fromLTWH(6, 7, 85, 88), const Color(0xfff9dfb3), const Color(0xffa57158), 19);
      plank(const Rect.fromLTWH(15, 13, 67, 78),
        active ? const Color(0xffa9d8c5) : const Color(0xffb78685),
        active ? const Color(0xff427768) : const Color(0xff815666), 14);
      for (final x in [29.0, 47.0, 65.0]) {
        c.drawLine(Offset(x, 18), Offset(x, 87),
          p..color = const Color(0x45945156)..strokeWidth = 1.3);
      }
      c.drawCircle(const Offset(68, 59), 4, p..color = const Color(0xffffde8e));
      c.drawOval(const Rect.fromLTWH(31, 28, 35, 17), p..color = const Color(0xffecd2a5));
      c.drawCircle(const Offset(49, 36), 3,
        p..color = active ? const Color(0xff539285) : const Color(0xff985d71));
    } else if (kind == 'box') {
      plank(const Rect.fromLTWH(12, 34, 74, 54), const Color(0xffe8bd80), const Color(0xffb57a52));
      c.drawPath(Path()..addPolygon(const [Offset(10, 34), Offset(22, 18),
        Offset(91, 18), Offset(84, 34)], true), p..color = const Color(0xfff7d9a2));
      c.drawPath(Path()..addPolygon(const [Offset(85, 34), Offset(92, 18),
        Offset(93, 71), Offset(85, 88)], true), p..color = const Color(0xffa3654f));
      c.drawRect(const Rect.fromLTWH(43, 22, 12, 50), p..color = const Color(0xffe1a28c));
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(21, 53, 18, 11), const Radius.circular(2)),
        p..color = const Color(0xffffefc7));
    } else {
      c.drawPath(Path()..addPolygon(const [
        Offset(10, 14), Offset(23, 6), Offset(95, 6), Offset(82, 14),
      ], true), p..color = const Color(0xffffdeb0));
      c.drawPath(Path()..addPolygon(const [
        Offset(82, 14), Offset(95, 6), Offset(95, 82), Offset(82, 92),
      ], true), p..color = const Color(0xffa36556));
      plank(const Rect.fromLTWH(9, 13, 74, 79), const Color(0xffa06963), const Color(0xff805458), 5);
      plank(const Rect.fromLTWH(17, 21, 58, 61), const Color(0xff614349), const Color(0xffa57067));
      for (final y in [23.0, 57.0, 80.0]) {
        c.drawPath(Path()..addPolygon([
          Offset(13, y + 2), Offset(21, y - 3), Offset(77, y - 3), Offset(81, y + 2),
        ], true), p..color = const Color(0xfff4cc9c));
        plank(Rect.fromLTWH(10, y + 2, 72, 9), const Color(0xffeaae87), const Color(0xffb77560), 2);
        c.drawLine(Offset(15, y + 4), Offset(78, y + 4), p..color = const Color(0x99fff2d3)
          ..strokeWidth = 1.1);
      }
      plank(const Rect.fromLTWH(8, 14, 8, 79), const Color(0xffebb38a), const Color(0xffbd7868));
      plank(const Rect.fromLTWH(76, 14, 8, 79), const Color(0xffebb38a), const Color(0xffbd7868));
    }
  }

  @override
  bool shouldRepaint(_PropPainter old) => old.kind != kind || old.active != active;
}
