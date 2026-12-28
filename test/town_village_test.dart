import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toytown/town_village.dart';
import 'package:toytown/town_fountain.dart';
import 'package:toytown/world_art.dart';

Widget reduced(Widget child, {double scale = 1}) => MaterialApp(
  builder: (context, content) => MediaQuery(data: MediaQuery.of(context).copyWith(
    disableAnimations: true, textScaler: TextScaler.linear(scale)), child: content!),
  home: Scaffold(body: child));

void _noop() {}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('resident mechanic greets the player and opens the toy market', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var marketOpened = 0;
    await tester.pumpWidget(reduced(Padding(
      padding: const EdgeInsets.all(16),
      child: VillageMap(
        openToys: () => marketOpened++,
        openShop: _noop, openPet: _noop, openGames: _noop,
        theme: 'mint', front: 'classic',
        balloons: false, flowers: false, awning: false,
      ),
    )));
    await tester.pumpAndSettle();

    final resident = find.byKey(const ValueKey('village-resident-mechanic'));
    expect(resident, findsOneWidget);
    await tester.tap(resident);
    await tester.pumpAndSettle();
    expect(find.text('🧑‍🔧 Майстер Тойко'), findsOneWidget);
    expect(find.textContaining('допомагаю мешканцям'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('village-resident-market')));
    await tester.pumpAndSettle();
    expect(marketOpened, 1);
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(resident);
    await tester.pumpAndSettle();
    expect(find.textContaining('Знову радий тебе бачити'), findsOneWidget);
    await tester.tap(find.text('Пізніше'));
    await tester.pumpAndSettle();
    expect(marketOpened, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mechanic can guide the player to town quests', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var questsOpened = 0;
    await tester.pumpWidget(reduced(Padding(
      padding: const EdgeInsets.all(16),
      child: VillageMap(
        openToys: _noop, openShop: _noop, openPet: _noop, openGames: _noop,
        openQuests: () => questsOpened++,
        theme: 'mint', front: 'classic',
        balloons: false, flowers: false, awning: false,
      ),
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('village-resident-mechanic')));
    await tester.pumpAndSettle();
    expect(find.text('Завдання містечка'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('village-resident-quests')));
    await tester.pumpAndSettle();
    expect(questsOpened, 1);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('postie Lada guides the player to the pet and game meadow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final opened = <String>[];
    await tester.pumpWidget(reduced(Padding(
      padding: const EdgeInsets.all(16),
      child: VillageMap(
        openToys: _noop,
        openShop: _noop,
        openPet: () => opened.add('pet'),
        openGames: () => opened.add('games'),
        theme: 'mint',
        front: 'classic',
        balloons: false,
        flowers: false,
        awning: false,
      ),
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('village-resident-postie')));
    await tester.pumpAndSettle();
    expect(find.text('📮 Листоноша Лада'), findsOneWidget);
    expect(find.textContaining('приношу добрі новини'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('village-postie-pet')));
    await tester.pumpAndSettle();
    expect(opened, ['pet']);
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.byKey(const ValueKey('village-resident-postie')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('village-postie-games')));
    await tester.pumpAndSettle();
    expect(opened, ['pet', 'games']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each village building opens its own destination', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final opened = <String>[];
    await tester.pumpWidget(reduced(Padding(padding: const EdgeInsets.all(16), child: VillageMap(
      openToys: () => opened.add('toys'), openShop: () => opened.add('shop'),
      openPet: () => opened.add('pet'), openGames: () => opened.add('games'),
      theme: 'mint', front: 'classic', balloons: false, flowers: false, awning: false))));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('village-traveler')), findsOneWidget);
    for (final destination in ['toys', 'shop', 'pet', 'games']) {
      await tester.tap(find.byKey(ValueKey('village-door-$destination')));
      await tester.pumpAndSettle();
    }
    expect(opened, ['toys', 'shop', 'pet', 'games']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('map toys respond with reduced motion and keep destinations open', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 580));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var opened = 0;
    await tester.pumpWidget(reduced(Padding(
      padding: const EdgeInsets.all(16),
      child: VillageMap(openToys: () {}, openShop: () => opened++, openPet: () {},
        openGames: () {}, theme: 'mint', front: 'classic',
        balloons: false, flowers: false, awning: false),
    ), scale: 2));
    await tester.pumpAndSettle();

    final daylight = find.byKey(const ValueKey('village-daylight'));
    await tester.tap(daylight);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.nightlight_round), findsOneWidget);
    await tester.tap(daylight);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.wb_sunny_rounded), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('village-pinwheel')));
    await tester.pumpAndSettle();
    final spin = tester.widget<AnimatedRotation>(
      find.byKey(const ValueKey('village-pinwheel-rotation')));
    expect(spin.turns, greaterThan(0));
    expect(spin.duration, Duration.zero);

    await tester.tap(find.byKey(const ValueKey('village-door-shop')));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('traveler reaches the selected building before opening it', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var opened = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Padding(
      padding: const EdgeInsets.all(16),
      child: VillageMap(openToys: () => opened++, openShop: () {},
        openPet: () {}, openGames: () {}, theme: 'mint', front: 'classic',
        balloons: false, flowers: false, awning: false, petName: 'Мурчик',
        portrait: const PetPortrait(kind: 'cat', hat: true, bow: true, outfit: 'mint')),
    ))));
    await tester.pump();
    final traveler = find.byKey(const ValueKey('village-traveler'));
    final portrait = tester.widget<PetPortrait>(
      find.descendant(of: traveler, matching: find.byType(PetPortrait)));
    expect((portrait.kind, portrait.hat, portrait.bow, portrait.outfit),
        ('cat', true, true, 'mint'));
    final start = tester.getCenter(traveler);
    await tester.tap(find.byKey(const ValueKey('village-door-toys')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.getCenter(traveler).dx, lessThan(start.dx));
    expect(opened, 0);
    await tester.pump(const Duration(milliseconds: 800));
    expect(opened, 1);
    await tester.tap(find.byKey(const ValueKey('village-secret-2')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Зоряний камінчик'), findsOneWidget);
    expect(find.textContaining('Знайдено секретів: 1 із 3.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('three village secrets can be discovered once each', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(reduced(Padding(
      padding: const EdgeInsets.all(16),
      child: VillageMap(openToys: () {}, openShop: () {}, openPet: () {},
        openGames: () {}, theme: 'mint', front: 'classic',
        balloons: false, flowers: false, awning: false),
    )));
    await tester.pumpAndSettle();
    expect(find.text('✨ Секрети: 0/3'), findsOneWidget);
    var found = 0;
    for (final index in [2, 0, 1]) {
      await tester.tap(find.byKey(ValueKey('village-secret-$index')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Знайдено секретів: ${++found} із 3.'), findsOneWidget);
      await tester.tap(find.text('Продовжити пригоду'));
      await tester.pumpAndSettle();
    }
    expect(find.text('✨ Секрети: 3/3'), findsOneWidget);
    expect(find.byKey(const ValueKey('village-explorer-badge')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('village-secret-0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Знайдено секретів: 3 із 3.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('album and appearance restore after reopening the village', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Widget village() => reduced(Padding(
      padding: const EdgeInsets.all(16),
      child: VillageMap(openToys: () {}, openShop: () {}, openPet: () {},
        openGames: () {}, theme: 'mint', front: 'classic',
        balloons: false, flowers: false, awning: false),
    ));
    await tester.pumpWidget(village());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('village-secret-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Продовжити пригоду'));
    await tester.pumpAndSettle();
    expect(find.text('✨ Секрети: 1/3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('village-daylight')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('village-fountain')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('fountain-color-mint')));
    await tester.tap(find.byKey(const ValueKey('fountain-color-mint')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Повернутися'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(village());
    await tester.pumpAndSettle();
    expect(find.text('✨ Секрети: 1/3'), findsOneWidget);
    expect(find.byKey(const ValueKey('village-explorer-badge')), findsNothing);
    expect(find.byIcon(Icons.nightlight_round), findsOneWidget);
    final fountain = tester.widget<CustomPaint>(
      find.byKey(const ValueKey('village-fountain-water')),
    );
    expect((fountain.painter! as TownFountainPainter).palette, FountainPalette.mint);
    await tester.tap(find.byKey(const ValueKey('village-findings-album')));
    await tester.pumpAndSettle();
    expect(find.text('Альбом знахідок'), findsOneWidget);
    expect(find.text('Зібрано 1 із 3'), findsOneWidget);
    expect(find.text('Метелик дружби'), findsOneWidget);
    expect(find.text('Чарівна квітка'), findsNothing);
    expect(find.text('Під деревом праворуч від фонтана.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kindness quest gives a persistent one-time achievement', (tester) async {
    Widget quest() => reduced(const SingleChildScrollView(child: PetKindnessQuest(
      petName: 'Пухнастик', openPet: _noop)));
    await tester.pumpWidget(quest());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('village-kindness-complete')));
    await tester.pumpAndSettle();
    expect(find.text('💛 Добрий друг ToyTown'), findsOneWidget);
    await tester.tap(find.text('Чудово!'));
    await tester.pumpAndSettle();
    expect(find.text('🏅 Добрий друг ToyTown'), findsOneWidget);
    expect(find.byKey(const ValueKey('village-kindness-complete')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(quest());
    await tester.pumpAndSettle();
    expect(find.text('🏅 Добрий друг ToyTown'), findsOneWidget);
    expect(find.byKey(const ValueKey('village-kindness-complete')), findsNothing);
  });

  testWidgets('daily pet activities persist and cannot repeat on same day', (tester) async {
    Widget activities() => reduced(const SingleChildScrollView(
      child: DailyPetActivities(petName: 'Пухнастик', portrait: PetPortrait(kind: 'cat', bow: true))));
    await tester.pumpWidget(activities());
    await tester.pumpAndSettle();
    expect(find.textContaining('Сьогодні виконано 0 із 3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('village-daily-feed')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pet-reaction-feed')), findsOneWidget);
    expect(find.text('Нагодовано'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('village-daily-play')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pet-reaction-play')), findsOneWidget);
    expect(find.textContaining('Сьогодні виконано 2 із 3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('village-daily-walk')));
    await tester.pumpAndSettle();
    expect(find.text('Зупинка 1 із 3'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('pet-walk-next'))).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('pet-walk-collect')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pet-walk-next')));
    await tester.pumpAndSettle();
    expect(find.text('Зупинка 2 із 3'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('pet-walk-next'))).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('pet-walk-collect')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pet-walk-next')));
    await tester.pumpAndSettle();
    expect(find.text('Зупинка 3 із 3'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('pet-walk-next'))).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('pet-walk-collect')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pet-walk-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pet-reaction-walk')), findsOneWidget);
    expect(find.textContaining('Сьогодні виконано 3 із 3'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(activities());
    await tester.pumpAndSettle();
    expect(find.textContaining('Сьогодні виконано 3 із 3'), findsOneWidget);
    expect(find.text('Нагодовано'), findsOneWidget);
    expect(find.text('Погралися'), findsOneWidget);
    expect(find.text('Прогулятися ще раз'), findsOneWidget);
    await tester.tap(find.text('Прогулятися ще раз'));
    await tester.pumpAndSettle();
    final companion = tester.widget<PetPortrait>(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(PetPortrait)));
    expect(companion.kind, 'cat');
    expect(companion.bow, isTrue);
    await tester.tap(find.text('Повернутися'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Сьогодні виконано 3 із 3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pet-walk-collection')));
    await tester.pumpAndSettle();
    expect(find.text('Зібрано 3 із 3 предметів'), findsOneWidget);
    expect(find.text('🌷 Квітка'), findsOneWidget);
    expect(find.text('💧 Краплинка'), findsOneWidget);
    expect(find.text('🍃 Листочок'), findsOneWidget);
    await tester.tap(find.text('Закрити'));
    await tester.pumpAndSettle();
  });

  testWidgets('leaving pet walk early does not complete daily quest', (tester) async {
    await tester.pumpWidget(reduced(const SingleChildScrollView(
      child: DailyPetActivities(petName: 'Пухнастик'))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('village-daily-walk')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Повернутися'));
    await tester.pumpAndSettle();
    expect(find.text('Прогулятися'), findsOneWidget);
    expect(find.textContaining('Сьогодні виконано 0 із 3'), findsOneWidget);
  });

  testWidgets('town fountain shares its selected color with the map and leads to games', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var games = 0;
    await tester.pumpWidget(reduced(Padding(
      padding: const EdgeInsets.all(16),
      child: VillageMap(openToys: () {}, openShop: () {}, openPet: () {},
        openGames: () => games++, theme: 'mint', front: 'classic',
        balloons: false, flowers: false, awning: false),
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('village-fountain')));
    await tester.pumpAndSettle();
    expect(find.text('⛲ Фонтан бажань'), findsOneWidget);
    final pink = find.byKey(const ValueKey('fountain-color-pink'));
    await tester.ensureVisible(pink);
    await tester.tap(pink);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(pink).selected, isTrue);
    await tester.tap(find.text('Повернутися'));
    await tester.pumpAndSettle();
    final fountain = tester.widget<CustomPaint>(
      find.byKey(const ValueKey('village-fountain-water')),
    );
    expect((fountain.painter! as TownFountainPainter).palette, FountainPalette.pink);
    await tester.tap(find.byKey(const ValueKey('village-fountain')));
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(pink).selected, isTrue);
    await tester.tap(find.text('До ігор'));
    await tester.pumpAndSettle();
    expect(games, 1);
    expect(find.text('⛲ Фонтан бажань'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text keeps destinations usable and pending games disabled', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final opened = <String>[];
    await tester.pumpWidget(reduced(ListView(padding: const EdgeInsets.all(20), children: [
      TownVillage(openToys: () => opened.add('toys'), openShop: () => opened.add('shop'),
        openPet: () => opened.add('pet'), openGames: null, theme: 'lavender', front: 'stars',
        balloons: true, flowers: true, awning: true, petName: 'Найкращий пухнастий друг'),
    ]), scale: 2));
    await tester.pumpAndSettle();
    for (final destination in ['toys', 'shop', 'pet', 'games']) {
      final target = find.byKey(ValueKey('village-door-$destination'));
      expect(tester.getSize(target).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(target).height, greaterThanOrEqualTo(48));
    }
    expect(tester.widget<InkWell>(find.byKey(const ValueKey('village-door-games'))).onTap, isNull);
    for (final destination in ['toys', 'shop', 'pet', 'games']) {
      final target = find.byKey(ValueKey('village-link-$destination'));
      await tester.scrollUntilVisible(target, 180, scrollable: find.byType(Scrollable).first);
      await tester.pump();
      if (destination != 'games') {
        await tester.tap(target);
        await tester.pumpAndSettle();
      } else {
        expect(tester.widget<ListTile>(target).onTap, isNull);
      }
      expect(tester.takeException(), isNull);
    }
    expect(opened, ['toys', 'shop', 'pet']);
  });

  testWidgets('3D village animates at night and freezes with reduced motion', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final key = GlobalKey();
    Widget village(bool reduce) {
      final map = RepaintBoundary(key: key, child: const VillageMap(
        openToys: _noop, openShop: _noop, openPet: _noop, openGames: _noop,
        openPark: _noop, theme: 'lavender', front: 'stars',
        balloons: true, flowers: true, awning: true,
      ));
      return MaterialApp(
        builder: (context, content) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
          child: content!,
        ),
        home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: map)),
      );
    }

    Future<List<int>> frame({String? file}) async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        try {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final data = bytes!.buffer.asUint8List();
          if (file != null) {
            await Directory('build/previews').create(recursive: true);
            await File('build/previews/village-$file.png').writeAsBytes(data);
          }
          return data;
        } finally {
          image.dispose();
        }
      }))!;
    }

    await tester.pumpWidget(village(false));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('village-daylight')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byIcon(Icons.nightlight_round), findsOneWidget);
    final first = await frame(file: '3d-evening');
    await tester.pump(const Duration(milliseconds: 950));
    expect(await frame(), isNot(orderedEquals(first)));

    await tester.pumpWidget(village(true));
    await tester.pumpAndSettle();
    final still = await frame();
    await tester.pump(const Duration(seconds: 1));
    expect(await frame(), orderedEquals(still));
    expect(tester.takeException(), isNull);
  });

  testWidgets('village reflects saved shop colors and purchased decorations', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final images = <List<int>>[];
    for (final choice in [('mint', 'classic', false), ('lavender', 'stars', true), ('sunset', 'clouds', true)]) {
      final key = GlobalKey();
      await tester.pumpWidget(reduced(Padding(padding: const EdgeInsets.all(16), child:
        RepaintBoundary(key: key, child: VillageMap(openToys: () {}, openShop: () {},
          openPet: () {}, openGames: () {}, theme: choice.$1, front: choice.$2,
          balloons: choice.$3, flowers: choice.$3, awning: choice.$3)))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final data = bytes!.buffer.asUint8List();
        images.add(data);
        await Directory('build/previews').create(recursive: true);
        await File('build/previews/village-${choice.$1}.png').writeAsBytes(data);
        image.dispose();
      });
    }
    expect(images[0], isNot(orderedEquals(images[1])));
    expect(images[1], isNot(orderedEquals(images[2])));
  });
}
