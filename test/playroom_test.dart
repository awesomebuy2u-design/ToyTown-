import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/pet_memory_game.dart';
import 'package:toytown/playroom.dart';
import 'package:toytown/playroom_prop.dart';
import 'package:toytown/toy_sort_game.dart';
import 'package:toytown/toytown_world.dart';
import 'package:toytown/town_quests.dart';
import 'package:toytown/world_art.dart';

void main() {
  testWidgets('room opens from town and remembers moved furniture and walls',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
        home: ToyTownWorld(
          openListings: () {},
          openParent: () {},
        )));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('world-open-games')));
    await tester.pumpAndSettle();
    final room = find.byKey(const ValueKey('world-open-playroom'));
    if (room.evaluate().isEmpty) {
      await tester.scrollUntilVisible(room, 120, scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(room);
    await tester.pumpAndSettle();
    await tester.tap(room);
    await tester.pumpAndSettle();
    expect(find.byType(PlayroomScreen), findsOneWidget);

    final lamp = find.byKey(const ValueKey('playroom-lamp'));
    final original = tester.getCenter(lamp);
    await tester.drag(lamp, const Offset(102, 49));
    await tester.pumpAndSettle();
    expect(tester.getCenter(lamp).dx, greaterThan(original.dx + 45));

    final chest = find.byKey(const ValueKey('playroom-chest'));
    await tester.tap(chest);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ліворуч'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(chest).dx, lessThan(tester.getCenter(lamp).dx));

    await tester.tap(find.widgetWithText(ChoiceChip, 'Бузок'));
    await tester.pumpAndSettle();
    final saved = tester.getCenter(lamp);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(room);
    await tester.pumpAndSettle();
    expect(tester.getCenter(lamp), saved);
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Бузок'))
            .selected,
        isTrue);
    await tester.tap(find.byTooltip('Початкове оформлення'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(lamp), original);
    await tester.pageBack();
    await tester.pumpAndSettle();
    final quests = find.byKey(const ValueKey('world-open-quests'));
    if (quests.evaluate().isEmpty) {
      await tester.scrollUntilVisible(quests, 120, scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(quests);
    await tester.pumpAndSettle();
    await tester.tap(quests);
    await tester.pumpAndSettle();
    expect(find.text('Касети: 0 із 4'), findsOneWidget);
    await tester.tap(find.text('До кімнати'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Грати'));
    await tester.pumpAndSettle();
    await tester.tap(chest);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Потяг'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Підкотити до улюбленця'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Касети: 1 із 4'), findsOneWidget);
    expect(find.text('Дослідник'), findsOneWidget);
    expect(find.byKey(const ValueKey('quest-medal-toggle')), findsNothing);
    await tester.tap(find.text('Касета «Весела гра»'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quest games return to the journal with the earned cassette',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: ToyTownWorld(openListings: () {}, openParent: () {}),
    ));
    await tester.pumpAndSettle();

    Future<void> tap(Finder target) async {
      if (target.hitTestable().evaluate().isEmpty) {
        if (target.evaluate().isEmpty) {
          await tester.scrollUntilVisible(target, 120, scrollable: find.byType(Scrollable).first);
        }
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
      }
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.byKey(const ValueKey('world-open-games')));
    await tap(find.byKey(const ValueKey('world-open-quests')));
    await tap(find.text('Зіграти в «Знайди пару»'));
    expect(find.byType(PetMemoryGame), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Касети: 0 із 4'), findsOneWidget);

    await tap(find.text('Розкласти іграшки'));
    expect(find.byType(ToySortGame), findsOneWidget);
    const baskets = {
      'Песик': 'animals',
      'Зайчик': 'animals',
      'Автівка': 'vehicles',
      'Потяг': 'vehicles',
      'Піаніно': 'music',
      'Гітара': 'music',
    };
    final toy = find.byKey(const ValueKey('sort-current-toy'));
    for (var i = 0; i < baskets.length; i++) {
      final toyName = tester.widget<Text>(toy).data;
      await tap(find.byKey(ValueKey('sort-${baskets[toyName]}')));
    }
    await tap(find.text('До журналу'));
    await tap(find.text('Касета «Майстер порядку»'));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tap(find.text('До колекції'));
    final progress = find.text('Касети: 1 із 4');
    await tester.scrollUntilVisible(progress, -160);
    await tester.pumpAndSettle();
    expect(progress, findsOneWidget);
  });

  testWidgets('play mode reacts and remembers the room objects offline',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const screen = MaterialApp(home: PlayroomScreen(pet: Icon(Icons.pets)));
    await tester.pumpWidget(screen);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Грати'));
    await tester.pumpAndSettle();

    final lamp = find.byKey(const ValueKey('playroom-lamp'));
    final plant = find.byKey(const ValueKey('playroom-plant'));
    final chest = find.byKey(const ValueKey('playroom-chest'));
    final pet = find.byKey(const ValueKey('playroom-pet'));
    RoomProp prop(Finder target) => tester.widget<RoomProp>(
      find.descendant(of: target, matching: find.byType(RoomProp)),
    );
    expect(prop(lamp).kind, RoomPropKind.lamp);
    expect(prop(plant).kind, RoomPropKind.plant);
    expect(prop(chest).kind, RoomPropKind.chest);
    expect(prop(chest).active, isFalse);
    final originalPet = tester.getCenter(pet);
    await tester.tap(pet);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    expect(tester.getCenter(pet).dy, lessThan(originalPet.dy));
    await tester.pumpAndSettle();
    expect(tester.getCenter(pet), originalPet);

    await tester.tap(lamp);
    await tester.pumpAndSettle();
    expect(find.text('Лампа світиться'), findsOneWidget);
    expect(prop(lamp).active, isTrue);
    for (var i = 0; i < 3; i++) {
      await tester.tap(plant);
      await tester.pump();
    }
    expect(find.text('Вазон розквітнув!'), findsOneWidget);
    expect(prop(plant).growth, 3);
    await tester.tap(chest);
    await tester.pumpAndSettle();
    expect(prop(chest).active, isTrue);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Потяг'));
    await tester.pumpAndSettle();
    final carpetToy = find.byKey(const ValueKey('playroom-carpet-toy'));
    expect(carpetToy, findsOneWidget);
    final restingToy = tester.getCenter(carpetToy);
    await tester.tap(find.byTooltip('Підкотити до улюбленця'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getCenter(pet).dy, lessThan(originalPet.dy));
    await tester.pumpAndSettle();
    expect(find.text('Улюбленець грається з іграшкою!'), findsOneWidget);
    final nearPet = tester.getCenter(carpetToy);
    expect((nearPet - originalPet).distance,
        lessThan((restingToy - originalPet).distance));
    await tester.tap(find.byTooltip('Повернути на килимок'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(carpetToy), restingToy);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(screen);
    await tester.pumpAndSettle();
    expect(carpetToy, findsOneWidget);
    expect(prop(lamp).active, isTrue);
    expect(prop(plant).growth, 3);
    await tester.tap(find.byTooltip('Початкове оформлення'));
    await tester.pumpAndSettle();
    expect(carpetToy, findsNothing);
    expect(prop(lamp).active, isFalse);
    expect(prop(plant).growth, 0);
  });

  testWidgets('a flower from the previous version can grow into a saved windowsill garden',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      'toytown.playroom.v1': '{"watering":3}',
    });
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const app = MaterialApp(home: PlayroomScreen(pet: Icon(Icons.pets)));
    final plant = find.byKey(const ValueKey('playroom-plant'));
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await tap(find.text('Грати'));
    await tap(plant);
    await tap(find.text('Поставити на підвіконня'));
    for (final seed in ['Мак', 'Волошка', 'Мак']) {
      await tap(find.widgetWithText(ChoiceChip, seed));
      for (var i = 0; i < 3; i++) {
        await tap(plant);
      }
      final replace = find.text('Замінити найдавнішу квітку');
      await tap(replace.evaluate().isEmpty
          ? find.text('Поставити на підвіконня')
          : replace);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    final shelf = find.byKey(const ValueKey('playroom-windowsill'));
    expect(shelf, findsOneWidget);
    final labels = tester.widgetList<Semantics>(
        find.ancestor(of: shelf, matching: find.byType(Semantics)));
    expect(labels.map((s) => s.properties.label),
        contains('На підвіконні: Мак, Волошка, Мак'));
  });

  testWidgets('the original cassette collection still unlocks the medal',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      for (final quest in TownQuest.medalQuests) quest.storageKey: true,
    });
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final app = MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: ToyTownWorld(openListings: () {}, openParent: () {}),
    );
    final journal = find.byKey(const ValueKey('world-open-quests'));
    final room = find.byKey(const ValueKey('world-open-playroom'));
    final medal = find
        .byWidgetPredicate((widget) => widget is PetPortrait && widget.medal);
    Future<void> open(Finder where) async {
      if (where.hitTestable().evaluate().isEmpty) {
        if (where.evaluate().isEmpty) {
          await tester.scrollUntilVisible(where, 120, scrollable: find.byType(Scrollable).first);
        }
        await tester.ensureVisible(where);
        await tester.pumpAndSettle();
      }
      await tester.tap(where);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await open(find.byKey(const ValueKey('world-open-games')));
    await open(journal);
    expect(find.text('Касети: 3 із 4'), findsOneWidget);
    expect(medal, findsNothing);
    await open(find.text('Вдягнути медаль героя'));
    expect(medal, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await open(find.byKey(const ValueKey('world-open-games')));
    await open(room);
    expect(medal, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await open(find.byKey(const ValueKey('world-open-games')));
    await open(journal);
    expect(medal, findsOneWidget);
    await open(find.text('Зняти медаль'));
    expect(medal, findsNothing);
  });

  testWidgets('the park awards and restores the fourth cassette after all lights',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      for (final quest in TownQuest.medalQuests) quest.storageKey: true,
    });
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final app = MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: ToyTownWorld(openListings: () {}, openParent: () {}),
    );

    Future<void> tap(Finder target) async {
      if (target.hitTestable().evaluate().isEmpty) {
        if (target.evaluate().isEmpty) {
          await tester.scrollUntilVisible(target, 120, scrollable: find.byType(Scrollable).first);
        }
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
      }
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    final journal = find.byKey(const ValueKey('world-open-quests'));
    final park = find.text('До вечірнього парку');
    Finder lantern(String name) => find.byKey(ValueKey('park-lantern-$name'));

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await tap(find.byKey(const ValueKey('world-open-games')));
    await tap(journal);
    await tester.scrollUntilVisible(park, 160);
    await tap(park);
    await tap(lantern('moon'));
    expect(find.text('Наступний ліхтарик — Листок.'), findsOneWidget);
    await tap(lantern('leaf'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(park, findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(find.byKey(const ValueKey('game-map')));
    final parkOnMap = find.byKey(const ValueKey('village-door-park'));
    await tester.scrollUntilVisible(parkOnMap, 160);
    await tap(parkOnMap);
    for (final name in ['leaf', 'sun', 'moon']) {
      await tap(lantern(name));
    }
    expect(find.text('Стежку освітлено!'), findsOneWidget);
    await tap(find.text('До містечка'));
    expect(parkOnMap, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await tap(find.byKey(const ValueKey('world-open-games')));
    await tap(journal);
    expect(find.text('Касети: 4 із 4'), findsOneWidget);
    expect(find.text('Провідник містечка'), findsOneWidget);
    final cassette = find.text('Касета «Світла стежка»');
    await tester.scrollUntilVisible(cassette, 160);
    await tap(cassette);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tap(find.text('Зіграти ще раз'));
    expect(find.text('Засвічено: 0 із 3'), findsOneWidget);
    for (final name in ['leaf', 'sun', 'moon']) {
      await tap(lantern(name));
    }
    await tap(find.text('До журналу'));
    await tester.scrollUntilVisible(find.text('Касети: 4 із 4'), -160);
    expect(find.text('Касети: 4 із 4'), findsOneWidget);
  });
}
