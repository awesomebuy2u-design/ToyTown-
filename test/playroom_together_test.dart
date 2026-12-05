import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/playroom.dart';

void main() {
  final pet = find.byKey(const ValueKey('playroom-pet'));
  final toy = find.byKey(const ValueKey('playroom-floor-ball'));
  final together = find.byKey(const ValueKey('playroom-play-together'));

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<void> prepare(WidgetTester tester, VoidCallback played) async {
    await tester.binding.setSurfaceSize(const Size(360, 790));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: PlayroomScreen(pet: const Icon(Icons.pets), onPlayWithToy: played),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Грати'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('playroom-chest')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'М’яч'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(together);
    await tester.pumpAndSettle();
  }

  testWidgets('pet approaches the floor toy and plays without moving its save',
      (tester) async {
    var played = 0;
    await prepare(tester, () => played++);
    final saved = await SharedPreferencesAsync().getString('toytown.playroom.v1');
    final start = tester.getCenter(pet);
    final rest = tester.getCenter(toy);
    await tester.tap(together);
    await tester.pump();
    expect(played, 0);
    expect(find.text('Улюбленець іде до іграшки…'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(played, 1);
    expect(find.text('Улюбленець грається з іграшкою!'), findsOneWidget);
    final finish = tester.getCenter(pet);
    expect((finish - rest).distance, lessThan((start - rest).distance));
    expect(tester.getCenter(toy), rest);
    expect(await SharedPreferencesAsync().getString('toytown.playroom.v1'), saved);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a floor tap cancels the toy reaction before arrival',
      (tester) async {
    var played = 0;
    await prepare(tester, () => played++);
    final rest = tester.getCenter(toy);
    await tester.tap(together);
    await tester.pump();
    final floor = tester.getRect(find.byKey(const ValueKey('playroom-floor')));
    await tester.tapAt(floor.topLeft + Offset(floor.width * .42, floor.height * .92));
    await tester.pumpAndSettle();
    expect(played, 0);
    expect(find.text('Улюбленець грається з іграшкою!'), findsNothing);
    expect(tester.getCenter(toy), rest);
    expect(tester.takeException(), isNull);
  });
}
