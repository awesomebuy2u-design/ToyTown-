import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/playroom.dart';

void main() {
  final pet = find.byKey(const ValueKey('playroom-pet'));
  final floor = find.byKey(const ValueKey('playroom-floor'));
  final marker = find.byKey(const ValueKey('playroom-step-marker'));
  Widget room({bool reduce = false}) => MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
          child: child!,
        ),
        home: const PlayroomScreen(pet: Icon(Icons.pets)),
      );

  Future<void> tapFloor(WidgetTester tester, double x, double y) async {
    final rect = tester.getRect(floor);
    await tester.tapAt(rect.topLeft + Offset(rect.width * x, rect.height * y));
  }

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('walk follows a new floor tap and does not change furniture',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(room());
    await tester.pumpAndSettle();
    final start = tester.getCenter(pet);
    final lamp = find.byKey(const ValueKey('playroom-lamp'));
    final beforeLamp = tester.getCenter(lamp);

    await tester.tap(find.text('Грати'));
    await tester.pumpAndSettle();
    await tapFloor(tester, .32, .86);
    await tester.pump();
    expect(marker, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 140));
    final mid = tester.getCenter(pet);
    expect(mid.dx, lessThan(start.dx));
    await tapFloor(tester, .60, .92);
    await tester.pumpAndSettle();
    expect(marker, findsNothing);
    expect(tester.getCenter(pet).dx, greaterThan(start.dx + 16));
    expect(tester.getCenter(lamp), beforeLamp);

    await tester.tap(find.text('Облаштувати'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(pet), start);
    expect(tester.getCenter(lamp), beforeLamp);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion moves instantly and tapping a wall does not move',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(room(reduce: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Грати'));
    await tester.pumpAndSettle();
    final start = tester.getCenter(pet);
    await tapFloor(tester, .25, .25);
    await tester.pump();
    expect(tester.getCenter(pet), start);
    await tapFloor(tester, .30, .90);
    await tester.pump();
    expect(tester.getCenter(pet).dx, lessThan(start.dx - 30));
    expect(marker, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
