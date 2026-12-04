import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/playroom.dart';

void main() {
  testWidgets('free space theme preserves floor toys, persists, and resets',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      'toytown.playroom.v1': '{"walls":"peach","toy":"train"}',
    });
    await tester.binding.setSurfaceSize(const Size(344, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const app = MaterialApp(home: PlayroomScreen(pet: Icon(Icons.pets)));
    final scene = find.byKey(const ValueKey('playroom-scene'));
    final floor = find.byKey(const ValueKey('playroom-floor'));
    final train = find.byKey(const ValueKey('playroom-floor-train'));
    Finder chip(String label) => find.widgetWithText(ChoiceChip, label);
    CustomPainter painter() => tester.widget<CustomPaint>(scene).painter!;

    Future<void> reopen() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
    }

    await reopen();
    expect(tester.widget<ChoiceChip>(chip('Персик')).selected, isTrue);
    expect(train, findsOneWidget);
    final peach = painter();

    await tester.tap(train);
    await tester.pumpAndSettle();
    final bounds = tester.getRect(floor);
    final destination =
        bounds.topLeft + Offset(bounds.width * .16, bounds.height * .84);
    await tester.tapAt(destination);
    await tester.pumpAndSettle();
    final relativePosition = tester.getCenter(train) - tester.getTopLeft(floor);

    await tester.ensureVisible(chip('Космос'));
    await tester.tap(chip('Космос'));
    await tester.pumpAndSettle();
    final space = painter();
    expect(space.shouldRepaint(peach), isTrue);
    expect(tester.widget<ChoiceChip>(chip('Космос')).selected, isTrue);
    expect(
        tester.getCenter(train) - tester.getTopLeft(floor), relativePosition);

    await reopen();
    expect(tester.widget<ChoiceChip>(chip('Космос')).selected, isTrue);
    expect(painter().shouldRepaint(space), isFalse);
    expect(
        tester.getCenter(train) - tester.getTopLeft(floor), relativePosition);

    await tester.tap(find.byTooltip('Початкове оформлення'));
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(chip('М’ята')).selected, isTrue);
    expect(train, findsNothing);
    expect(painter().shouldRepaint(space), isTrue);
    expect(tester.takeException(), isNull);
  });
}
