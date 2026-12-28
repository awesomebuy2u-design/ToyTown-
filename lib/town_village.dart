import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'world_art.dart';
import 'town_fountain.dart';

/// These buildings are destinations, not fictional listings or other families.
class TownVillage extends StatelessWidget {
  const TownVillage({super.key, required this.openToys, required this.openShop,
    required this.openPet, required this.openGames, required this.theme,
    required this.front, required this.balloons, required this.flowers,
    required this.awning, required this.petName, this.openPark, this.openQuests, this.openSecretGarden,
    this.secretGardenUnlocked = false, this.portrait = const PetPortrait()});
  final PetPortrait portrait;
  final VoidCallback openToys, openShop, openPet;
  final VoidCallback? openGames, openPark, openQuests, openSecretGarden;
  final bool secretGardenUnlocked;
  final String theme, front, petName;
  final bool balloons, flowers, awning;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Text('Торкнися будиночка, щоб завітати, або досліди стежки.'),
    const SizedBox(height: 12),
    VillageMap(openToys: openToys, openShop: openShop, openPet: openPet,
      openGames: openGames, openPark: openPark, openQuests: openQuests, theme: theme, front: front, balloons: balloons,
      flowers: flowers, awning: awning, petName: petName, portrait: portrait),
    const SizedBox(height: 12),
    PetKindnessQuest(petName: petName, openPet: openPet),
    const SizedBox(height: 8),
    DailyPetActivities(petName: petName, portrait: portrait),
    const SizedBox(height: 16),
    Text('Усі місця', style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 8),
    for (final place in [
      ('toys', 'Іграшковий ярмарок', 'Знайди іграшку для дарування, обміну чи купівлі', Icons.toys_rounded, openToys),
      ('shop', 'Моя крамничка', 'Обери кольори, вітрину та прикраси', Icons.storefront_rounded, openShop),
      ('pet', 'Будиночок друга', '$petName чекає на турботу й новий одяг', Icons.pets_rounded, openPet),
      ('games', 'Ігрова галявина', 'Знайди пари, розклади іграшки та наведи порядок', Icons.extension_rounded, openGames),
      if (openPark != null)
        ('park', 'Вечірній парк', 'Засвіти ліхтарики на стежці', Icons.emoji_objects_rounded, openPark),
      ('garden', 'Таємний сад', secretGardenUnlocked ? 'Посади квіти й облаштуй затишний куточок' : 'Відкриється після трьох головних квестів', Icons.local_florist_rounded, secretGardenUnlocked ? openSecretGarden : null),
    ]) Card(margin: const EdgeInsets.only(bottom: 10), clipBehavior: Clip.antiAlias,
      child: ListTile(key: ValueKey('village-link-${place.$1}'),
        leading: Icon(place.$4, color: const Color(0xFF568B7B)),
        title: Text(place.$2), subtitle: Text(place.$3),
        trailing: const Icon(Icons.chevron_right_rounded),
        enabled: place.$5 != null, onTap: place.$5)),
  ]);
}

class VillageMap extends StatefulWidget {
  const VillageMap({super.key, required this.openToys, required this.openShop,
    required this.openPet, required this.openGames, required this.theme,
    required this.front, required this.balloons, required this.flowers, required this.awning,
    this.petName = 'Улюбленець', this.openPark, this.openQuests, this.portrait = const PetPortrait()});
  final VoidCallback openToys, openShop, openPet;
  final VoidCallback? openGames, openPark, openQuests;
  final String theme, front, petName;
  final PetPortrait portrait;
  final bool balloons, flowers, awning;
  @override
  State<VillageMap> createState() => _VillageMapState();
}

class _VillageMapState extends State<VillageMap> with TickerProviderStateMixin {
  late final motion = AnimationController(vsync: this, duration: const Duration(seconds: 4));
  late final walk = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));
  Offset traveler = const Offset(200, 280);
  Offset start = const Offset(200, 280);
  Offset destination = const Offset(200, 280);
  VoidCallback? arrival;
  bool evening = false;
  bool faceLeft = false;
  FountainPalette fountainPalette = FountainPalette.blue;
  double pinwheelTurns = 0;
  final Set<int> discovered = <int>{};
  static const _secretsKey = 'toytown.village.discovered.v1';
  static const _appearanceKey = 'toytown.village.appearance.v1';
  SharedPreferences? _preferences;
  bool _preferencesReady = false;

  Future<void> loadVillage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_secretsKey) ?? const <String>[];
      final appearance = prefs.getStringList(_appearanceKey);
      if (!mounted) return;
      _preferences = prefs;
      setState(() {
        discovered.addAll(stored.map(int.tryParse).whereType<int>()
          .where((value) => value >= 0 && value < treasures.length));
        if (appearance != null && appearance.length == 2) {
          evening = appearance.first == 'evening';
          fountainPalette =
              FountainPalette.values.asNameMap()[appearance.last] ?? FountainPalette.blue;
        }
        _preferencesReady = true;
      });
    } catch (_) {
      if (mounted) setState(() => _preferencesReady = true);
    }
  }

  Future<void> saveAppearance() async {
    try {
      await _preferences?.setStringList(_appearanceKey, [
        evening ? 'evening' : 'day',
        fountainPalette.name,
      ]);
    } catch (_) {
      // Appearance changes still apply while the map is open.
    }
  }

  Future<void> saveSecrets() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sorted = discovered.toList()..sort();
      await prefs.setStringList(_secretsKey,
        sorted.map((value) => value.toString()).toList());
    } catch (_) {
      // The adventure remains playable even if device storage is unavailable.
    }
  }

  static const treasures = <({Offset position, String title, String message, String hint})>[
    (position: Offset(40, 251), title: 'Метелик дружби',
      hint: 'Під деревом ліворуч від фонтана.',
      message: 'Метелик прилетів привітатися! Поглянь, як він махає крильцями.'),
    (position: Offset(361, 251), title: 'Чарівна квітка',
      hint: 'Під деревом праворуч від фонтана.',
      message: 'Квітка розквітла! У ToyTown навіть маленькі відкриття — це пригода.'),
    (position: Offset(200, 464), title: 'Зоряний камінчик',
      hint: 'Наприкінці доріжки внизу мапи.',
      message: 'Камінчик виблискує, наче маленька зірка.'),
  ];
  bool get walking => walk.isAnimating;

  void visitTreasure(int index) {
    if (!_preferencesReady) return;
    visit(treasures[index].position, () => discover(index));
  }

  void discover(int index) {
    final firstDiscovery = discovered.add(index);
    if (firstDiscovery) { setState(() {}); saveSecrets(); }
    final treasure = treasures[index];
    final completedNow = firstDiscovery && discovered.length == treasures.length;
    showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text(completedNow ? '🏅 Дослідник ToyTown!' : treasure.title),
      content: Text(completedNow
        ? 'Ти знайшов усі три секрети містечка! Вітаємо з відзнакою «Дослідник ToyTown». Вона залишиться з тобою після повторного відкриття гри.\n\nЗнайдено секретів: 3 із 3.'
        : '${treasure.message}\n\nЗнайдено секретів: ${discovered.length} із ${treasures.length}.'),
      actions: [FilledButton(onPressed: () => Navigator.pop(ctx),
        child: const Text('Продовжити пригоду'))],
    ));
  }

  void openAlbum() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Альбом знахідок'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Зібрано ${discovered.length} із ${treasures.length}'),
            const SizedBox(height: 8),
            for (var index = 0; index < treasures.length; index++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  discovered.contains(index)
                      ? Icons.check_circle_rounded
                      : Icons.search_rounded,
                  color: const Color(0xff5b6f84),
                ),
                title: Text(discovered.contains(index)
                    ? treasures[index].title
                    : treasures[index].hint),
                subtitle: Text(discovered.contains(index) ? 'Знайдено' : 'Підказка'),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('До містечка'),
          ),
        ],
      ),
    );
  }

  int residentVisits = 0;

  Future<void> talkToMechanic() async {
    final visitNumber = ++residentVisits;
    final choice = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('🧑‍🔧 Майстер Тойко'),
        content: Text(visitNumber == 1
          ? 'Привіт! Я Майстер Тойко. Тут я лагоджу іграшки та допомагаю мешканцям знаходити нові пригоди. На ярмарку завжди є цікаві знахідки!'
          : 'Знову радий тебе бачити! На ярмарку можна знайти іграшки для обміну, дарування та нових історій.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 0),
            child: const Text('Пізніше'),
          ),
          if (widget.openQuests != null)
            OutlinedButton(
              key: const ValueKey('village-resident-quests'),
              onPressed: () => Navigator.pop(dialogContext, 2),
              child: const Text('Завдання містечка'),
            ),
          FilledButton(
            key: const ValueKey('village-resident-market'),
            onPressed: () => Navigator.pop(dialogContext, 1),
            child: const Text('На ярмарок'),
          ),
        ],
      ),
    );
    if (mounted && choice == 1) {
      visit(const Offset(200, 205), widget.openToys);
    } else if (mounted && choice == 2) {
      widget.openQuests?.call();
    }
  }

  Future<void> talkToPostie() async {
    final choice = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('📮 Листоноша Лада'),
        content: const Text(
          'Привіт! Я Лада, листоноша ToyTown. Я приношу добрі новини та запрошення на пригоди. '
          'Твій улюбленець уже чекає на тебе, а на ігровій галявині завжди знайдеться весела справа!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 0),
            child: const Text('До зустрічі'),
          ),
          if (widget.openPet != null)
            OutlinedButton(
              key: const ValueKey('village-postie-pet'),
              onPressed: () => Navigator.pop(dialogContext, 1),
              child: const Text('До улюбленця'),
            ),
          if (widget.openGames != null)
            FilledButton(
              key: const ValueKey('village-postie-games'),
              onPressed: () => Navigator.pop(dialogContext, 2),
              child: const Text('На ігрову галявину'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 1) {
      visit(const Offset(200, 280), widget.openPet);
    } else if (choice == 2) {
      visit(const Offset(200, 365), widget.openGames);
    }
  }

  Future<void> openFountain() async {
    final goToGames = await showDialog<bool>(
      context: context,
      builder: (_) => TownFountainDialog(
        initialPalette: fountainPalette,
        onChanged: (palette) {
          if (!mounted) return;
          setState(() => fountainPalette = palette);
          saveAppearance();
        },
        canOpenGames: widget.openGames != null,
      ),
    );
    if (mounted && goToGames == true) widget.openGames?.call();
  }

  void visit(Offset target, VoidCallback? action) {
    if (action == null || walking) return;
    if ((target.dx - traveler.dx).abs() > 2) {
      faceLeft = target.dx < traveler.dx;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => traveler = target);
      action();
      return;
    }
    start = traveler;
    destination = target;
    arrival = action;
    walk.forward(from: 0);
  }

  void onWalkStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    setState(() => traveler = destination);
    final callback = arrival;
    arrival = null;
    callback?.call();
  }
  @override
  void initState() {
    super.initState();
    walk.addStatusListener(onWalkStatus);
    loadVillage();
  }
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      motion.stop();
      motion.value = 0;
    }
    else if (!motion.isAnimating) { motion.repeat(); }
  }
  @override
  void dispose() { walk.removeStatusListener(onWalkStatus); walk.dispose(); motion.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AspectRatio(aspectRatio: 400 / 480,
    child: LayoutBuilder(builder: (context, constraints) {
      final scale = constraints.maxWidth / 400;
      final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      return ClipRRect(borderRadius: BorderRadius.circular(32), child: Stack(children: [
        Positioned.fill(child: ExcludeSemantics(child: CustomPaint(painter: _VillagePainter(
          motion: motion, theme: widget.theme, front: widget.front,
          balloons: widget.balloons, flowers: widget.flowers, awning: widget.awning,
          evening: evening)))),
        Positioned(
          left: 160 * scale, top: 217 * scale, width: 80 * scale, height: 56 * scale,
          child: ExcludeSemantics(child: CustomPaint(
            key: const ValueKey('village-fountain-water'),
            painter: TownFountainPainter(motion: motion, palette: fountainPalette),
          )),
        ),
        Positioned(
          left: 14 * scale, top: 5 * scale, width: 64 * scale, height: 58 * scale,
          child: Tooltip(
            message: 'Розкрути вітрячок',
            child: _MapToyButton(
              key: const ValueKey('village-pinwheel'),
              onPressed: () => setState(() => pinwheelTurns += 1.125),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    top: 28 * scale,
                    width: 5 * scale,
                    height: 22 * scale,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xff88634b),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 6 * scale,
                    width: 38 * scale,
                    height: 38 * scale,
                    child: AnimatedRotation(
                      key: const ValueKey('village-pinwheel-rotation'),
                      turns: pinwheelTurns,
                      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 650),
                      curve: Curves.easeOutCubic,
                      child: const CustomPaint(painter: _PinwheelPainter()),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 20 * scale, top: 5 * scale, width: 64 * scale, height: 58 * scale,
          child: Tooltip(
            message: evening ? 'Увімкнути день' : 'Увімкнути вечір',
            child: _MapToyButton(
              key: const ValueKey('village-daylight'),
              onPressed: () {
                if (!_preferencesReady) return;
                setState(() => evening = !evening);
                saveAppearance();
              },
              child: Icon(
                evening ? Icons.nightlight_round : Icons.wb_sunny_rounded,
                size: 36 * scale,
                color: evening ? const Color(0xff8165aa) : const Color(0xff9c5419),
              ),
            ),
          ),
        ),
        AnimatedBuilder(
          animation: walk,
          child: IgnorePointer(
            child: Semantics(
              key: const ValueKey('village-traveler'),
              label: widget.petName,
              child: widget.portrait,
            ),
          ),
          builder: (context, child) {
            final point = walking
                ? Offset.lerp(start, destination, Curves.easeInOut.transform(walk.value))!
                : traveler;
            final bounce = walking ? math.sin(walk.value * math.pi * 8).abs() * 4 : 0;
            return Positioned(
              left: (point.dx - 28) * scale,
              top: (point.dy - 53 - bounce) * scale,
              width: 56 * scale,
              height: 56 * scale,
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  Positioned(
                    left: 12 * scale,
                    right: 12 * scale,
                    bottom: (-1 - bounce) * scale,
                    height: 8 * scale,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: Color.lerp(const Color(0x500D3550),
                          const Color(0x220D3550), bounce / 4),
                      ),
                    ),
                  ),
                  Transform.flip(
                    flipX: faceLeft,
                    child: child!,
                  ),
                ],
              ),
            );
          },
        ),
        Positioned(
          left: 174 * scale,
          top: 158 * scale,
          width: 52 * scale,
          height: 52 * scale,
          child: AnimatedBuilder(
            animation: motion,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, math.sin(motion.value * math.pi * 2) * 2 * scale),
              child: child,
            ),
            child: Tooltip(
              message: 'Поговорити з майстром Тойком',
              child: Semantics(
                button: true,
                label: 'Майстер Тойко, мешканець містечка',
                child: _MapToyButton(
                  key: const ValueKey('village-resident-mechanic'),
                  onPressed: talkToMechanic,
                  child: Icon(Icons.engineering_rounded,
                    size: 29 * scale, color: const Color(0xff8a5d45)),
                ),
              ),
            ),
          ),
        ),
        if (discovered.length == treasures.length)
          Positioned(
            left: 103 * scale, top: 38 * scale,
            width: 194 * scale, height: 28 * scale,
            child: IgnorePointer(child: DecoratedBox(
              decoration: BoxDecoration(color: const Color(0xFFFFF1C2),
                borderRadius: BorderRadius.circular(18)),
              child: Center(child: Text('🏅 Дослідник ToyTown',
                key: const ValueKey('village-explorer-badge'),
                style: TextStyle(fontSize: 12 * scale, fontWeight: FontWeight.bold,
                  color: const Color(0xFF77531C)))),
            )),
          ),
        Positioned(
          left: 116 * scale, top: 6 * scale,
          width: 170 * scale, height: 32 * scale,
          child: Tooltip(
            message: 'Відкрити альбом знахідок',
            child: Material(
              color: Colors.white.withValues(alpha: .96),
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('village-findings-album'),
                onTap: _preferencesReady ? openAlbum : null,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.book_outlined, size: 17 * scale,
                            color: const Color(0xff65518a)),
                          SizedBox(width: 4 * scale),
                          Text('✨ Секрети: ${discovered.length}/${treasures.length}',
                            key: const ValueKey('village-secret-progress'),
                            style: TextStyle(fontSize: 13 * scale, fontWeight: FontWeight.w700,
                              color: const Color(0xff65518a))),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        for (var i = 0; i < treasures.length; i++)
          Positioned(
            left: (treasures[i].position.dx - 17) * scale,
            top: (treasures[i].position.dy - 17) * scale,
            width: 34 * scale, height: 34 * scale,
            child: Semantics(button: true, label: treasures[i].title,
              child: Material(color: Colors.transparent,
                child: InkWell(
                  key: ValueKey('village-secret-$i'),
                  onTap: () => visitTreasure(i),
                  borderRadius: BorderRadius.circular(18),
                  child: Center(child: Icon(
                    discovered.contains(i) ? Icons.check_circle_rounded
                      : (i == 0 ? Icons.flutter_dash_rounded
                        : i == 1 ? Icons.local_florist_rounded : Icons.star_rounded),
                    size: 23 * scale,
                    color: discovered.contains(i) ? const Color(0xFF458B77)
                      : const Color(0xFFE1A452),
                  )),
                ),
              )),
          ),
        Positioned.fromRect(
          rect: Rect.fromLTWH(163 * scale, 230 * scale, 74 * scale, 57 * scale),
          child: Semantics(
            button: true,
            label: 'Фонтан бажань у центрі містечка',
            child: Material(color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('village-fountain'),
                borderRadius: BorderRadius.circular(30),
                onTap: _preferencesReady ? openFountain : null,
              ),
            ),
          ),
        ),
        for (final place in [
          ('toys', 'Іграшки', 'Іграшковий ярмарок', const Rect.fromLTWH(15, 65, 175, 175), widget.openToys),
          ('shop', 'Крамничка', 'Моя крамничка', const Rect.fromLTWH(210, 65, 175, 175), widget.openShop),
          ('pet', 'Улюбленець', 'Будиночок друга', const Rect.fromLTWH(15, 270, 175, 180), widget.openPet),
          ('games', 'Ігри', 'Ігрова галявина', const Rect.fromLTWH(210, 270, 175, 180), widget.openGames),
        ]) Positioned.fromRect(rect: Rect.fromLTWH(place.$4.left * scale, place.$4.top * scale,
          place.$4.width * scale, place.$4.height * scale),
          child: Semantics(button: true, label: place.$3, enabled: place.$5 != null,
            child: Material(color: Colors.transparent, child: InkWell(
              key: ValueKey('village-door-${place.$1}'),
              onTap: place.$5 == null ? null : () => visit(
                Offset(place.$4.center.dx, place.$4.bottom - 28), place.$5),
              borderRadius: BorderRadius.circular(22),
              child: Align(alignment: Alignment.bottomCenter,
                child: Padding(padding: EdgeInsets.only(bottom: 4 * scale),
                  child: ExcludeSemantics(child: largeText
                    ? Icon(Icons.arrow_circle_right_rounded, color: place.$5 == null ? Colors.grey : const Color(0xFF427569))
                    : Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .92), borderRadius: BorderRadius.circular(12)),
                      child: Text(place.$2, textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF426D63))))))),
            )))),
        Positioned(
          left: 286 * scale,
          top: 330 * scale,
          width: 52 * scale,
          height: 52 * scale,
          child: Tooltip(
            message: 'Поговорити з листоношею Ладою',
            child: Semantics(
              button: true,
              label: 'Листоноша Лада, мешканка містечка',
              child: _MapToyButton(
                key: const ValueKey('village-resident-postie'),
                onPressed: talkToPostie,
                child: Icon(Icons.mark_email_unread_rounded,
                  size: 28 * scale, color: const Color(0xffb45e77)),
              ),
            ),
          ),
        ),
        if (widget.openPark != null)
          Positioned(
            left: 172 * scale, top: 322 * scale,
            width: 56 * scale, height: 54 * scale,
            child: Tooltip(
              message: 'Вечірній парк',
              child: _MapToyButton(
                key: const ValueKey('village-door-park'),
                onPressed: () => visit(const Offset(200, 322), widget.openPark),
                child: AnimatedBuilder(
                  animation: motion,
                  child: Icon(Icons.emoji_objects_rounded,
                    size: 30 * scale, color: const Color(0xFF926114)),
                  builder: (context, icon) => DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFFCA63).withValues(alpha:
                            .42 + .16 * math.sin(motion.value * 2 * math.pi)),
                          blurRadius: 10 * scale,
                          spreadRadius: 4 * scale,
                        ),
                      ],
                    ),
                    child: icon,
                  ),
                ),
              ),
            ),
          ),
      ]));
    }),
  );
}

class _MapToyButton extends StatelessWidget {
  const _MapToyButton({super.key, required this.onPressed, required this.child});

  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xfffff2d9),
    elevation: 4,
    shadowColor: const Color(0x66554b67),
    shape: const StadiumBorder(side: BorderSide(color: Colors.white, width: 2)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: onPressed, child: Center(child: child)),
  );
}

class _PinwheelPainter extends CustomPainter {
  const _PinwheelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 40, size.height / 40);
    final blade = Path()..moveTo(0, 0)..quadraticBezierTo(15, 4, 19, -3)
      ..lineTo(15, -13)..quadraticBezierTo(8, -2, 0, 0)..close();
    final highlight = Path()..moveTo(2, 0)..quadraticBezierTo(13, 1, 18, -4)
      ..lineTo(15, -10)..quadraticBezierTo(11, -3, 2, 0)..close();
    final paint = Paint();
    for (final color in const [Color(0xffed7ca2), Color(0xfff4ac4a),
      Color(0xff5abdb3), Color(0xffa68fda)]) {
      canvas.drawPath(blade, paint..color = color);
      canvas.drawPath(highlight, paint..color = const Color(0x44ffffff));
      canvas.rotate(math.pi / 2);
    }
    canvas.drawCircle(Offset.zero, 4, paint..color = const Color(0xff8a5945));
    canvas.drawCircle(const Offset(-.7, -.8), 2, paint..color = const Color(0xffffe1a5));
  }

  @override
  bool shouldRepaint(covariant _PinwheelPainter oldDelegate) => false;
}

class _VillagePainter extends CustomPainter {
  _VillagePainter({required this.motion, required this.theme, required this.front,
    required this.balloons, required this.flowers, required this.awning,
    required this.evening}) : super(repaint: motion);
  final Animation<double> motion;
  final String theme, front;
  final bool balloons, flowers, awning, evening;

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 400, size.height / 480);
    final p = Paint();
    const canvasBounds = Rect.fromLTWH(0, 0, 400, 480);
    final sky = evening
        ? const [Color(0xff514e81), Color(0xffc396b0)]
        : const [Color(0xffb4e4f5), Color(0xffffedcf)];
    c.drawRect(canvasBounds, p..shader = LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky,
    ).createShader(canvasBounds));
    p.shader = null;
    if (evening) {
      for (final pos in const [Offset(92, 27), Offset(106, 54), Offset(290, 19),
        Offset(310, 59), Offset(387, 38), Offset(245, 52)]) {
        star(c, pos, 4, const Color(0xffffe6a1));
      }
    } else {
      final drift = math.sin(motion.value * math.pi * 2) * 3;
      for (final pos in [Offset(107 + drift, 46), Offset(288 - drift, 41)]) {
        c.drawOval(Rect.fromCenter(center: pos, width: 55, height: 16),
            p..color = const Color(0x99ffffff));
        c.drawCircle(pos + const Offset(-6, -5), 10, p);
        c.drawCircle(pos + const Offset(10, -4), 8, p);
      }
    }
    const upperHill = Rect.fromLTWH(-100, 137, 580, 380);
    const lawn = Rect.fromLTWH(-52, 184, 504, 350);
    c.drawOval(upperHill, p..color = evening ? const Color(0xff637e92) : const Color(0xffacd3a1));
    c.drawOval(lawn, p..shader = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: evening
          ? const [Color(0xff94b2a6), Color(0xff536c87)]
          : const [Color(0xffd9f3ad), Color(0xff8ecba0)],
    ).createShader(lawn));
    p.shader = null;
    for (var i = 0; i < 28; i++) {
      final x = (i * 71 % 392).toDouble();
      final y = 197.0 + i * 43 % 276;
      c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 10 + i % 7, height: 3),
        p..color = evening ? const Color(0x208ab0be) : const Color(0x55f6ffbd));
    }
    final paths = Path()..moveTo(95, 174)..quadraticBezierTo(200, 280, 302, 174)
      ..moveTo(95, 369)..quadraticBezierTo(200, 249, 302, 369)
      ..moveTo(200, 253)..lineTo(200, 480);
    c.drawPath(paths, p..color = evening ? const Color(0xffa998a8) : const Color(0xffb8ac85)
      ..strokeWidth = 34..strokeCap = StrokeCap.round..style = PaintingStyle.stroke);
    c.drawPath(paths, p..color = evening ? const Color(0xffddc4bb) : const Color(0xffffe7bb)
      ..strokeWidth = 28);
    c.drawPath(paths, p..color = evening ? const Color(0xffefd4c3) : const Color(0xfffff0ce)
      ..strokeWidth = 13);
    // The town is layered as a lived-in place, not four isolated destination cards.
    drawTownDetails(c);
    p.style = PaintingStyle.fill;
    for (final pos in const [Offset(24, 253), Offset(371, 255), Offset(41, 445), Offset(355, 447)]) tree(c, pos);
    building(c, const Offset(101, 151), const Color(0xFFEA9E91), 0);
    final ownColor = theme == 'lavender' ? const Color(0xFFA899CD) : theme == 'sunset' ? const Color(0xFFE6AB76) : const Color(0xFF79BAAB);
    building(c, const Offset(299, 151), ownColor, 1);
    building(c, const Offset(101, 354), const Color(0xFF91B8D4), 2);
    building(c, const Offset(299, 354), const Color(0xFFD2B2D5), 3);
    drawForegroundLife(c);
    for (final pos in const [Offset(146, 449), Offset(254, 444), Offset(154, 57), Offset(25, 87)]) {
      c.drawCircle(pos, 4, p..color = const Color(0xFFF1B4BB));
      c.drawCircle(pos + const Offset(5, 0), 3, p);
      c.drawCircle(pos + const Offset(2, 4), 3, p);
      c.drawCircle(pos + const Offset(2, 1), 2, p..color = const Color(0xFFFFE797));
    }
  }


  void drawTownDetails(Canvas c) {
    final p = Paint()..style = PaintingStyle.fill;
    final muted = evening ? const Color(0xff78939b) : const Color(0xff9bc4ad);
    // Distant neighborhood gives the horizon depth.
    for (final spec in <(double,double,double,Color)>[
      (8, 125, 43, const Color(0xffe8b8a2)),
      (350, 116, 40, const Color(0xffc6b3dc)),
      (43, 148, 31, const Color(0xffe8cf91)),
      (330, 145, 34, const Color(0xff9dc9c1)),
    ]) {
      final (x, y, w, color) = spec;
      c.drawOval(Rect.fromLTWH(x - 4, y + 10, w + 12, 9), p..color = const Color(0x244b5548));
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, 23),
        const Radius.circular(5)), p..color = color);
      final roof = Path()..moveTo(x - 4, y + 2)..lineTo(x + w / 2, y - 13)
        ..lineTo(x + w + 4, y + 2)..close();
      c.drawPath(roof, p..color = Color.lerp(color, const Color(0xff875f70), .34)!);
      for (var i = 0; i < 2; i++) {
        c.drawRRect(RRect.fromRectAndRadius(
          Rect.fromLTWH(x + 6 + i * (w - 17) / 2, y + 8, 8, 9),
          const Radius.circular(2)),
          p..color = evening ? const Color(0xffffdf9b) : const Color(0xffb9e6eb));
      }
    }
    // A winding side lane and little crossing stones connect the districts.
    final lane = Path()..moveTo(0, 326)..cubicTo(62, 305, 71, 386, 0, 405)
      ..moveTo(400, 320)..cubicTo(337, 303, 330, 386, 400, 408);
    c.drawPath(lane, p..color = evening ? const Color(0xff8f8c9d) : const Color(0xffc5b991)
      ..style = PaintingStyle.stroke..strokeWidth = 13..strokeCap = StrokeCap.round);
    c.drawPath(lane, p..color = evening ? const Color(0xffd9c6c1) : const Color(0xffffedc9)
      ..style = PaintingStyle.stroke..strokeWidth = 9);
    p.style = PaintingStyle.fill;
    for (var i = 0; i < 4; i++) {
      final y = 316.0 + i * 12;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(8, y, 12, 5),
        const Radius.circular(2)), p..color = const Color(0x88fff8df));
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(380, y, 12, 5),
        const Radius.circular(2)), p..color = const Color(0x88fff8df));
    }
    // Small street lamps, warm at dusk.
    for (final x in [72.0, 328.0]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 2, 287, 4, 39),
        const Radius.circular(2)), p..color = const Color(0xff806c60));
      c.drawLine(Offset(x - 2, 290), Offset(x + 8, 284),
        p..color = const Color(0xff806c60)..strokeWidth = 3);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + 3, 278, 12, 10),
        const Radius.circular(4)), p..color = evening ? const Color(0xffffe39b) : const Color(0xfff8edc8));
      if (evening) {
        final glow = Rect.fromCircle(center: Offset(x + 9, 283), radius: 18);
        c.drawCircle(glow.center, glow.width / 2, p..shader = RadialGradient(
          colors: [const Color(0x55ffe39b), const Color(0x00ffe39b)],
        ).createShader(glow));
        p.shader = null;
      }
    }
    // Flower beds and stepping stones animate subtly with the breeze.
    final sway = math.sin(motion.value * math.pi * 2) * 1.5;
    for (final x in [87.0, 313.0]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 19, 405, 38, 13),
        const Radius.circular(6)), p..color = const Color(0xffb98670));
      for (var i = 0; i < 4; i++) {
        final fx = x - 13 + i * 9.0;
        c.drawLine(Offset(fx, 408), Offset(fx + sway, 393 - (i.isEven ? 3 : 0)),
          p..color = const Color(0xff57956f)..strokeWidth = 2);
        final center = Offset(fx + sway, 392 - (i.isEven ? 3 : 0));
        for (var petal = 0; petal < 5; petal++) {
          final a = petal * math.pi * 2 / 5;
          c.drawCircle(center + Offset(math.cos(a) * 4, math.sin(a) * 4),
            3.3, p..color = [const Color(0xffef9eae), const Color(0xffffd16f),
              const Color(0xffb5a8df), const Color(0xfff2a77d)][i]);
        }
        c.drawCircle(center, 2, p..color = const Color(0xfffff1c5));
      }
    }
    // A tiny market kiosk makes the square feel occupied.
    c.drawOval(const Rect.fromLTWH(12, 207, 52, 10), p..color = const Color(0x294b5548));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(16, 180, 44, 28),
      const Radius.circular(5)), p..color = const Color(0xffffe5bd));
    c.drawRect(const Rect.fromLTWH(13, 174, 50, 9), p..color = const Color(0xffd88f83));
    for (var i = 0; i < 5; i++) {
      c.drawRect(Rect.fromLTWH(13 + i * 10.0, 174, 10, 9), p..color =
        i.isEven ? const Color(0xfff7c5a6) : const Color(0xfffff0d6));
    }
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(31, 190, 14, 18),
      const Radius.circular(3)), p..color = const Color(0xffa5cdd0));
    // Little park benches beside the lower path.
    for (final x in [67.0, 333.0]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 12, 454, 24, 5),
        const Radius.circular(2)), p..color = const Color(0xffb77d58));
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 10, 448, 20, 4),
        const Radius.circular(2)), p..color = const Color(0xffd39a6d));
      for (final dx in [-8.0, 8.0]) {
        c.drawRect(Rect.fromLTWH(x + dx - 1, 458, 2, 6), p..color = const Color(0xff80634f));
      }
    }
    // Distant tree line adds scale behind the main square.
    for (var i = 0; i < 7; i++) {
      final x = 12.0 + i * 62;
      final y = 167.0 + (i.isEven ? 4 : 0);
      c.drawRect(Rect.fromLTWH(x - 2, y - 3, 4, 13), p..color = const Color(0xff98785b));
      c.drawCircle(Offset(x, y - 10), 9, p..color = muted);
      c.drawCircle(Offset(x - 6, y - 5), 6, p..color = Color.lerp(muted, Colors.white, .18)!);
    }
  }

  void drawForegroundLife(Canvas c) {
    final p = Paint()..style = PaintingStyle.fill;
    // Painted curb edges make the plaza read as a connected pedestrian square.
    for (final x in [116.0, 284.0]) {
      c.drawOval(Rect.fromLTWH(x - 15, 464, 30, 7), p..color = const Color(0x22504b42));
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 14, 459, 28, 5),
        const Radius.circular(2)), p..color = const Color(0xffd8c69f));
    }
    // Tiny pennants over the market add a sense of celebration.
    final banner = Path()..moveTo(67, 118)..quadraticBezierTo(200, 91, 333, 118);
    c.drawPath(banner, p..color = const Color(0xffb98d91)
      ..style = PaintingStyle.stroke..strokeWidth = 1.5);
    p.style = PaintingStyle.fill;
    for (var i = 0; i < 9; i++) {
      final x = 78.0 + i * 30;
      final y = 116 - math.sin(i * math.pi / 8) * 6;
      final flag = Path()..moveTo(x, y)..lineTo(x + 11, y + 1)
        ..lineTo(x + 5.5, y + 12)..close();
      c.drawPath(flag, p..color = [const Color(0xffed9e9c),
        const Color(0xffffd27c), const Color(0xff9eb9dc)][i % 3]);
    }
  }

  void tree(Canvas c, Offset pos) {
    final p = Paint();
    c.drawOval(Rect.fromCenter(center: pos + const Offset(7, 8), width: 45, height: 13),
      p..color = const Color(0x39504945));
    final trunk = Rect.fromCenter(center: pos + const Offset(0, -9), width: 8, height: 31);
    c.drawRRect(RRect.fromRectAndRadius(trunk, const Radius.circular(3)),
      p..color = const Color(0xff937056));
    final sway = math.sin(motion.value * math.pi * 2 + pos.dx / 65) * 2;
    final crown = pos + Offset(sway, -26);
    for (final (offset, radius) in const [(Offset(-10, 5), 12.0), (Offset(10, 5), 13.0), (Offset(0, -3), 15.0)]) {
      final center = crown + offset;
      final disc = Rect.fromCircle(center: center, radius: radius);
      c.drawCircle(center, radius, p..shader = RadialGradient(
        center: const Alignment(-.48, -.56),
        colors: evening
          ? const [Color(0xffc8e5ae), Color(0xff5b897d)]
          : const [Color(0xffdeefaa), Color(0xff559e78)],
      ).createShader(disc));
    }
  }

  // A fixed oblique camera projects each house's mesh. The front plane is
  // aligned with the existing touch targets and independently drawn decorations.
  Offset project(double x, double y, double z) =>
      Offset(x + z * .72, y - z * .41);

  void face(Canvas c, List<Offset> vertices, List<Color> colors) {
    final path = Path()..addPolygon(vertices, true);
    c.drawPath(path, Paint()..shader = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors,
    ).createShader(path.getBounds()));
  }

  void building(Canvas c, Offset center, Color roof, int kind) {
    c.save();
    c.translate(center.dx - 60, center.dy - 60);
    final p = Paint();
    final shadow = Rect.fromLTWH(-12, 98, 160, 29);
    c.drawOval(shadow, p..shader = const RadialGradient(
      colors: [Color(0x59504945), Color(0x00504945)],
    ).createShader(shadow));
    p.shader = null;
    final base = RRect.fromRectAndRadius(const Rect.fromLTWH(-5, 103, 131, 16),
      const Radius.circular(6));
    final edge = Color.lerp(roof, const Color(0xff504060), .35)!;
    face(c, [project(126, 103, 0), project(126, 103, 31),
      project(126, 119, 31), project(126, 119, 0)],
      [roof, edge]);
    c.drawRRect(base, p..color = edge);
    c.drawRRect(base.shift(const Offset(0, -5)), p..color = roof);

    final walls = RRect.fromRectAndRadius(const Rect.fromLTWH(4, 31, 112, 79), const Radius.circular(9));
    face(c, [project(112, 34, 0), project(112, 34, 31),
      project(112, 106, 31), project(112, 110, 0)],
      evening
        ? const [Color(0xffc2aabb), Color(0xff866b98)]
        : const [Color(0xffdfb49b), Color(0xffc59483)]);
    final sideWindow = [project(113, 62, 8), project(113, 62, 24),
      project(113, 81, 24), project(113, 81, 8)];
    face(c, sideWindow, evening
      ? const [Color(0xffffe7a0), Color(0xffd49564)]
      : const [Color(0xffc5edf5), Color(0xff7fbfce)]);
    c.drawRRect(walls, p..shader = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: evening
        ? const [Color(0xffffe1c5), Color(0xffba9cad)]
        : const [Color(0xfffffbec), Color(0xffedc5a4)],
    ).createShader(walls.outerRect));
    p.shader = null;

    final ridge = kind == 2 ? 4.0 : kind == 3 ? 12.0 : 1.0;
    final litRoof = Color.lerp(roof, Colors.white, .48)!;
    face(c, [project(60, ridge, 0), project(60, ridge, 33),
      project(124, 35, 33), project(124, 35, 0)], [roof, edge]);
    face(c, [project(-5, 35, 0), project(60, ridge, 0),
      project(60, ridge, 33), project(-5, 35, 33)], [litRoof, roof]);
    face(c, [project(-5, 35, 0), project(60, ridge, 0),
      project(124, 35, 0), project(124, 41, 0), project(-5, 41, 0)],
      [litRoof, roof, edge]);
    c.drawLine(project(60, ridge, 0), project(60, ridge, 33),
      p..color = const Color(0x99ffffff)..strokeWidth = 2);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(9, 37, 102, 5),
      const Radius.circular(2)), p..color = edge);
    final window = RRect.fromRectAndRadius(const Rect.fromLTWH(13, 52, 53, 40),
      const Radius.circular(7));
    c.drawRRect(window.inflate(3), p..color = const Color(0xffb88675));
    if (evening) {
      final halo = window.outerRect.inflate(13);
      c.drawOval(halo, p..shader = const RadialGradient(
        colors: [Color(0x88ffdc85), Color(0x00ffdc85)],
      ).createShader(halo));
      p.shader = null;
    }
    c.drawRRect(window, p..color = evening ? const Color(0xffffe295) : const Color(0xffbde9ed));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(77, 49, 26, 61), const Radius.circular(6)), p..color = roof);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(81, 56, 18, 27), const Radius.circular(4)), p..color = evening ? const Color(0xffffe295) : const Color(0xffe6f7f0));
    c.drawCircle(const Offset(98, 92), 2, p..color = const Color(0xFFFFDF8A));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(31, 15, 58, 16), const Radius.circular(6)), p..color = Colors.white);
    if (kind == 0) {
      for (var i = 0; i < 3; i++) c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(19 + i * 14.0, 72.0 - (i % 2) * 9, 11, 13), const Radius.circular(2)), p..color = [const Color(0xFFEB9C91), const Color(0xFFFFCF74), const Color(0xFFA5B2D7)][i]);
      star(c, const Offset(60, 23), 6, roof);
    } else if (kind == 1) {
      for (var i = 0; i < 6; i++) c.drawRect(Rect.fromLTWH(6 + i * 18.0, 36, 18, 9), p..color = i.isEven ? (awning ? const Color(0xFFEF9E90) : roof) : const Color(0xFFFFF8E7));
      if (front == 'stars') { star(c, const Offset(60, 23), 6, const Color(0xFFE4B24C)); star(c, const Offset(39, 71), 10, const Color(0xFFE4B24C)); }
      else if (front == 'clouds') { c.drawOval(const Rect.fromLTWH(24, 65, 30, 12), p..color = Colors.white); c.drawCircle(const Offset(36, 65), 8, p); }
      else { c.drawRect(const Rect.fromLTWH(24, 72, 13, 13), p..color = roof); c.drawCircle(const Offset(48, 77), 7, p..color = const Color(0xFFFFCF74)); }
      if (flowers) for (final x in [3.0, 110.0]) {
        c.drawRect(Rect.fromLTWH(x, 101, 9, 10), p..color = const Color(0xFFCE8B70));
        c.drawCircle(Offset(x + 4, 97), 6, p..color = const Color(0xFFEC9BAC));
      }
      if (balloons) for (var i = 0; i < 2; i++) {
        final anchor = i == 0 ? -8.0 : 128.0;
        final phase = motion.value * math.pi * 2 + i * 2;
        final x = anchor + math.sin(phase) * 4;
        final y = 48 + math.cos(phase) * 3;
        c.drawLine(Offset(x, y + 10), Offset(anchor + (i == 0 ? 10 : -10), 104), p..color = const Color(0xFF86AFA1)..strokeWidth = 1);
        c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 16, height: 22), p..color = i == 0 ? const Color(0xFFF2A0AA) : const Color(0xFFFFD681));
        c.drawOval(Rect.fromCenter(center: Offset(x - 2, y - 4), width: 4, height: 7),
          p..color = const Color(0x99ffffff));
      }
    } else if (kind == 2) {
      c.drawOval(const Rect.fromLTWH(29, 74, 22, 16), p..color = roof);
      for (final pos in const [Offset(29, 67), Offset(39, 62), Offset(50, 67)]) c.drawCircle(pos, 5, p);
      c.drawCircle(const Offset(60, 23), 5, p);
    } else {
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(24, 61, 23, 29), const Radius.circular(4)), p..color = const Color(0xFFEFCB78));
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(35, 65, 23, 29), const Radius.circular(4)), p..color = const Color(0xFFE2B3C6));
      star(c, const Offset(46, 79), 6, Colors.white);
      star(c, const Offset(60, 23), 6, roof);
    }
    c.restore();
  }

  void star(Canvas c, Offset pos, double radius, Color color) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? radius : radius * .45;
      final x = pos.dx + math.cos(angle) * r, y = pos.dy + math.sin(angle) * r;
      if (i == 0) { path.moveTo(x, y); } else { path.lineTo(x, y); }
    }
    path.close(); c.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _VillagePainter old) => old.theme != theme || old.front != front ||
    old.balloons != balloons || old.flowers != flowers || old.awning != awning ||
    old.evening != evening || old.motion != motion;
}

/// A gentle, one-time companion quest. This is a cosmetic achievement:
/// it does not mint marketplace stars or modify the protected wallet.
class PetKindnessQuest extends StatefulWidget {
  const PetKindnessQuest({super.key, required this.petName, required this.openPet});
  final String petName;
  final VoidCallback openPet;

  @override
  State<PetKindnessQuest> createState() => _PetKindnessQuestState();
}

class _PetKindnessQuestState extends State<PetKindnessQuest> {
  static const _questKey = 'toytown.quest.kindness.v1';
  bool _ready = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _completed = prefs.getBool(_questKey) ?? false;
        _ready = true;
      });
    } catch (_) {
      if (mounted) setState(() => _ready = true);
    }
  }

  Future<void> _complete() async {
    if (!_ready || _completed) return;
    setState(() => _completed = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_questKey, true);
    } catch (_) {
      // The quest can still be enjoyed when local storage is unavailable.
    }
    if (!mounted) return;
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('💛 Добрий друг ToyTown'),
      content: Text('Ти подбав про ${widget.petName}! Тепер у твоїй колекції є відзнака доброти.'),
      actions: [FilledButton(onPressed: () => Navigator.pop(ctx),
        child: const Text('Чудово!'))],
    ));
  }

  @override
  Widget build(BuildContext context) => Card(
    key: const ValueKey('village-kindness-quest'),
    color: const Color(0xFFFFF3DE),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(_completed ? Icons.workspace_premium_rounded : Icons.favorite_rounded,
            color: const Color(0xFFB76D69)),
          const SizedBox(width: 8),
          Expanded(child: Text(_completed ? '🏅 Добрий друг ToyTown'
            : 'Завдання: подбай про друга',
            style: const TextStyle(fontWeight: FontWeight.bold))),
        ]),
        const SizedBox(height: 4),
        Text(_completed
          ? '${widget.petName} відчуває твою турботу. Відзнаку збережено!'
          : 'Подаруй ${widget.petName} трохи уваги та отримай відзнаку доброти.'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          if (!_completed)
            FilledButton.icon(
              key: const ValueKey('village-kindness-complete'),
              onPressed: _ready ? _complete : null,
              icon: const Icon(Icons.favorite_outline_rounded),
              label: const Text('Погладити друга')),
          OutlinedButton(
            onPressed: widget.openPet,
            child: const Text('До улюбленця')),
        ]),
      ]),
    ),
  );
}

/// Daily, device-local pet activities; never modifies purchasable star balances.
class DailyPetActivities extends StatefulWidget {
  const DailyPetActivities({super.key, required this.petName, this.portrait = const PetPortrait()});
  final PetPortrait portrait;
  final String petName;

  @override
  State<DailyPetActivities> createState() => _DailyPetActivitiesState();
}

class _DailyPetActivitiesState extends State<DailyPetActivities> {
  static const _prefix = 'toytown.pet.daily.v1.';
  static const _collectionKey = 'toytown.pet.walk.collection.v1';
  bool ready = false;
  bool hasCollection = false;
  String reaction = '';
  final Set<String> completed = <String>{};
  String get today {
    final now = DateTime.now().toLocal();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList('$_prefix$today') ?? const <String>[];
      if (!mounted) return;
      setState(() {
        completed.addAll(stored.where((s) => s == 'feed' || s == 'play' || s == 'walk'));
        hasCollection = prefs.getBool(_collectionKey) ?? false;
        ready = true;
      });
    } catch (_) {
      if (mounted) setState(() => ready = true);
    }
  }

  Future<void> startWalk() async {
    if (!ready) return;
    final finished = await showDialog<bool>(
      context: context,
      builder: (context) => _PetWalkGame(portrait: widget.portrait, petName: widget.petName),
    );
    if (finished == true && mounted) await doActivity('walk');
  }

  Future<void> doActivity(String action) async {
    if (!ready || completed.contains(action)) return;
    setState(() {
      completed.add(action);
      if (action == 'walk') hasCollection = true;
      reaction = action;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('$_prefix$today', completed.toList()..sort());
      if (action == 'walk') await prefs.setBool(_collectionKey, true);
    } catch (_) {
      // Keep play available when storage is temporarily unavailable.
    }
    if (!mounted) return;
    final message = action == 'feed'
      ? 'Ням-ням! ${widget.petName} із задоволенням поїв.'
      : action == 'play' ? 'Ура! ${widget.petName} погрався з тобою та радіє!'
      : '${widget.petName} прогулявся зеленими стежками ToyTown!';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Card(
    key: const ValueKey('village-daily-pet'),
    color: const Color(0xFFE8F7F1),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('🐾 Щоденні пригоди з другом',
          style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text('Сьогодні виконано ${completed.length} із 3 занять.'),
        const SizedBox(height: 8),
        Center(child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut),
            child: FadeTransition(opacity: animation, child: child)),
          child: Semantics(key: ValueKey('pet-reaction-$reaction'),
            label: switch (reaction) {
              'feed' => '${widget.petName} радіє частуванню',
              'play' => '${widget.petName} грається з м’ячиком',
              'walk' => '${widget.petName} гуляє містечком',
              _ => '${widget.petName} чекає на пригоду',
            },
            child: SizedBox.square(dimension: 84, child: Stack(children: [
              Positioned.fill(child: widget.portrait),
              if (reaction.isNotEmpty) Align(alignment: Alignment.bottomRight,
                child: Text(switch (reaction) {'feed' => '🥕', 'play' => '🎾', _ => '🍃'},
                  style: const TextStyle(fontSize: 24))),
            ])),
          ),
        )),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey('pet-walk-collection'),
          onPressed: ready ? () => showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              scrollable: true,
              title: const Text('Колекція знахідок'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(hasCollection ? 'Зібрано 3 із 3 предметів' : 'Зібрано 0 із 3 предметів'),
                const SizedBox(height: 8),
                for (final item in ['🌷 Квітка', '💧 Краплинка', '🍃 Листочок'])
                  ListTile(
                    leading: Icon(hasCollection ? Icons.check_circle_outline : Icons.lock_outline),
                    title: Text(hasCollection ? item : 'Невідкрита знахідка'),
                  ),
              ]),
              actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Закрити'))],
            ),
          ) : null,
          icon: const Icon(Icons.collections_bookmark_outlined),
          label: const Text('Моя колекція'),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          FilledButton.tonalIcon(
            key: const ValueKey('village-daily-feed'),
            onPressed: ready && !completed.contains('feed')
              ? () => doActivity('feed') : null,
            icon: Icon(completed.contains('feed')
              ? Icons.check_circle_rounded : Icons.restaurant_rounded),
            label: Text(completed.contains('feed') ? 'Нагодовано' : 'Нагодувати')),
          FilledButton.tonalIcon(
            key: const ValueKey('village-daily-play'),
            onPressed: ready && !completed.contains('play')
              ? () => doActivity('play') : null,
            icon: Icon(completed.contains('play')
              ? Icons.check_circle_rounded : Icons.sports_baseball_rounded),
            label: Text(completed.contains('play') ? 'Погралися' : 'Погратися')),
          FilledButton.tonalIcon(
            key: const ValueKey('village-daily-walk'),
            onPressed: ready ? startWalk : null,
            icon: Icon(completed.contains('walk')
              ? Icons.check_circle_rounded : Icons.directions_walk_rounded),
            label: Text(completed.contains('walk') ? 'Прогулятися ще раз' : 'Прогулятися')),
        ]),
      ]),
    ),
  );
}

/// A three-stop walking game: leaving early does not complete the daily quest.
class _PetWalkGame extends StatefulWidget {
  const _PetWalkGame({required this.portrait, required this.petName});
  final PetPortrait portrait;
  final String petName;

  @override
  State<_PetWalkGame> createState() => _PetWalkGameState();
}

class _PetWalkGameState extends State<_PetWalkGame> {
  int stop = 0;
  final Set<int> collected = <int>{};
  static const treasures = ['🌷 Квітка', '💧 Краплинка', '🍃 Листочок'];
  static const places = <String>['🌷 Квіткова галявина', '⛲ Чарівний фонтан', '🌳 Зелений парк'];

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('На прогулянці · ${widget.petName}'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      Text('Зупинка ${stop + 1} із 3'),
      const SizedBox(height: 12),
      AnimatedAlign(
        alignment: stop == 0 ? Alignment.centerLeft
          : stop == 1 ? Alignment.center : Alignment.centerRight,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        child: SizedBox.square(dimension: 76, child: widget.portrait),
      ),
      const SizedBox(height: 12),
      Text(places[stop], key: const ValueKey('pet-walk-place'),
        style: const TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Text('Зібрано ${collected.length} із 3 знахідок'),
      const SizedBox(height: 8),
      OutlinedButton(
        key: const ValueKey('pet-walk-collect'),
        onPressed: collected.contains(stop) ? null : () => setState(() => collected.add(stop)),
        child: Text(collected.contains(stop) ? 'Знайдено!' : 'Зібрати: ${treasures[stop]}'),
      ),
      const Text('Збери знахідку на кожній зупинці.'),
    ]),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context, false),
        child: const Text('Повернутися')),
      FilledButton(
        key: const ValueKey('pet-walk-next'),
        onPressed: !collected.contains(stop) ? null : () {
          if (stop == 2) {
            Navigator.pop(context, true);
          } else {
            setState(() => stop++);
          }
        },
        child: Text(stop == 2 ? 'Завершити прогулянку' : 'Далі стежкою')),
    ],
  );
}
