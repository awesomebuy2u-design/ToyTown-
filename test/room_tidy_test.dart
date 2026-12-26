import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/playroom.dart';
import 'package:toytown/toytown_world.dart';
import 'package:toytown/town_quests.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets(
      'room quest carries any three toys to the chest without editing the room',
      (tester) async {
    const roomKey = 'toytown.playroom.v1';
    const room =
        '{"walls":"space","toy":"ball","floorToys":{"ball":[0.4,0.8]}}';
    final storage = SharedPreferencesAsync();
    await storage.setString(roomKey, room);
    await storage.setBool(TownQuest.lanterns.storageKey, true);
    await tester.binding.setSurfaceSize(const Size(340, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final app = MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: ToyTownWorld(openListings: () {}, openParent: () {}),
    );
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('world-open-games')));
    await tester.pumpAndSettle();
    final journal = find.byKey(const ValueKey('world-open-quests'));
    if (journal.evaluate().isEmpty) {
      await tester.scrollUntilVisible(journal, 140,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(journal);
    await tester.pumpAndSettle();
    await tester.tap(journal);
    await tester.pumpAndSettle();
    expect(find.text('Касети: 1 із 4'), findsOneWidget);
    final launch = find.text('Зібрати іграшки');
    await tester.scrollUntilVisible(launch, 200);
    if (launch.evaluate().isEmpty) {
      await tester.scrollUntilVisible(launch, 140,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(launch);
    await tester.pumpAndSettle();
    await tester.tap(launch);
    await tester.pumpAndSettle();

    final chest = find.byKey(const ValueKey('tidy-chest'));
    final pet = find.byKey(const ValueKey('tidy-pet'));
    expect(find.text('У скрині: 0 із 3'), findsOneWidget);
    await tester.tap(chest, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('У скрині: 0 із 3'), findsOneWidget);

    for (final (index, name) in ['blocks', 'ball', 'train'].indexed) {
      final toy = find.byKey(ValueKey('tidy-toy-$name'));
      final before = tester.getCenter(pet);
      await tester.tap(toy);
      await tester.pumpAndSettle();
      expect(find.text('Тепер торкнися скрині.'), findsOneWidget);
      expect(tester.getCenter(pet), isNot(before));
      expect(toy, findsNothing);
      await tester.tap(chest);
      await tester.pumpAndSettle();
      expect(find.text('У скрині: ${index + 1} із 3'), findsOneWidget);
    }

    expect(await storage.getBool(TownQuest.tidy.storageKey), isTrue);
    expect(await storage.getBool(TownQuest.playroom.storageKey), isNull);
    expect(await storage.getString(roomKey), room);

    final replay = find.text('Зіграти ще раз');
    await tester.ensureVisible(replay);
    await tester.pumpAndSettle();
    await tester.tap(replay);
    await tester.pumpAndSettle();
    expect(find.text('У скрині: 0 із 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('tidy-toy-ball')), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    final cassette = find.text('Касета «Майстер затишку»');
    if (cassette.evaluate().isEmpty) {
      final questList = find.byType(ListView);
      expect(questList, findsOneWidget);
      await tester.drag(questList, const Offset(0, -900));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(cassette);
    await tester.pumpAndSettle();
    await tester.tap(cassette);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('room offers the quest and leaving mid-game does not award it',
      (tester) async {
    var awards = 0;
    await tester.pumpWidget(MaterialApp(
      home: PlayroomScreen(
        pet: const Icon(Icons.pets),
        onTidyComplete: () => awards++,
      ),
    ));
    await tester.pumpAndSettle();
    final launch = find.byKey(const ValueKey('playroom-start-tidy'));
    if (launch.evaluate().isEmpty) {
      await tester.scrollUntilVisible(launch, 140,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(launch);
    await tester.pumpAndSettle();
    await tester.tap(launch);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tidy-toy-ball')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tidy-chest')));
    await tester.pumpAndSettle();
    expect(find.text('У скрині: 1 із 3'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Ігрова кімната'), findsOneWidget);
    expect(awards, 0);
    expect(await SharedPreferencesAsync().getKeys(), isEmpty);
  });
}
