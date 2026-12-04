import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/decor_packs.dart';
import 'package:toytown/main.dart';

void main() {
  testWidgets('adult preview changes room and light without a checkout',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var closed = 0;
    await tester
        .pumpWidget(MaterialApp(home: DecorPacksScreen(close: () => closed++)));
    expect(find.text('Підводний світ'), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('decor-preview-forest')));
    await tester.pumpAndSettle();
    expect(find.text('Казковий ліс'), findsNWidgets(2));
    expect(find.text('Ліхтарики, папороть і м’який зелений килим'),
        findsOneWidget);
    final light = find.byKey(const ValueKey('decor-preview-lights'));
    await tester.ensureVisible(light);
    await tester.pump();
    await tester.tap(light);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(light).value, isTrue);
    expect(find.textContaining('Оплата й покупки ще не підключені'),
        findsOneWidget);
    expect(find.text('Купити'), findsNothing);
    await tester.tap(find.byType(BackButton));
    expect(closed, 1);
  });

  testWidgets('the family entry does not show the adult gallery before sign-in',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!),
      home: const WorldScreen(),
    ));
    await tester.pumpAndSettle();
    final entry = find.byKey(const ValueKey('world-decor-packs'));
    await tester.scrollUntilVisible(entry, 170,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.byType(DecorPacksScreen), findsNothing);
  });
}
