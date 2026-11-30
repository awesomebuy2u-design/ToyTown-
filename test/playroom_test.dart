import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/playroom.dart';
import 'package:toytown/toytown_world.dart';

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

    final room = find.byKey(const ValueKey('world-open-playroom'));
    await tester.ensureVisible(room);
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
    expect(tester.takeException(), isNull);
  });
}
