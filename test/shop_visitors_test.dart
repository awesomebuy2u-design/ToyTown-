import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/shop_adventure.dart';

Finder key(String name) => find.byKey(ValueKey(name));

Future<void> tap(WidgetTester tester, String name) async {
  final target = key(name);
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 120,
        scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets(
      'after opening the pet helps three guests without marketplace actions',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(340, 770));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final added = <int>[];
    Widget game() => MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: ShopAdventure(
            hero: const Icon(Icons.pets),
            name: 'Дружок',
            onAddListing: (index, _, __) async => added.add(index),
          ),
        );
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    expect(key('shop-invite-visitors'), findsNothing);
    await tap(tester, 'shop-adventure-box');
    for (var i = 0; i < 3; i++) {
      await tap(tester, 'shop-adventure-toy-$i');
      await tap(tester, 'shop-adventure-shelf');
    }

    await tap(tester, 'shop-invite-visitors');
    expect(find.text('Гість 1 із 3'), findsOneWidget);
    expect(find.textContaining('Мурчик'), findsOneWidget);
    final visitor = key('shop-adventure-visitor');
    expect(visitor, findsOneWidget);
    await tap(tester, 'shop-shelf-toy-1');
    expect(find.textContaining('Спробуй іншу'), findsOneWidget);
    await tap(tester, 'shop-shelf-toy-2');
    expect(key('shop-guide-visitor'), findsOneWidget);
    await tap(tester, 'shop-adventure-visitor');
    expect(find.text('Гість 2 із 3'), findsOneWidget);

    // Switching to listings hides guests and doesn't publish anything.
    await tap(tester, 'shop-mode-listings');
    expect(visitor, findsNothing);
    expect(key('shop-invite-visitors'), findsNothing);
    expect(key('shop-pass-visitor-toy'), findsNothing);
    expect(added, isEmpty);
    await tap(tester, 'shop-mode-play');
    expect(find.text('Зустріти наступного гостя'), findsOneWidget);
    await tap(tester, 'shop-invite-visitors');
    expect(find.text('Гість 2 із 3'), findsOneWidget);
    await tap(tester, 'shop-guest-choice-0');
    await tap(tester, 'shop-pass-visitor-toy');
    expect(find.text('Гість 3 із 3'), findsOneWidget);
    await tap(tester, 'shop-shelf-toy-1');
    await tap(tester, 'shop-adventure-visitor');
    final badge = find.text('Відзнака «Друзі крамнички»');
    expect(badge, findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(key('shop-shelf-toy-$i'), findsOneWidget);
    }
    expect(added, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    expect(badge, findsOneWidget);
    expect(key('shop-invite-visitors'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a stocked legacy shop can invite guests and resume in its own account only',
      (tester) async {
    final storage = SharedPreferencesAsync();
    await storage.setStringList(
        'toytown.shop.adventure.v1.family', ['1', '7', '.59', '0']);
    await tester.binding.setSurfaceSize(const Size(330, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Widget game(String scope) => MaterialApp(
          home: ShopAdventure(
              scope: scope, hero: const Icon(Icons.pets), name: 'Дружок'),
        );
    await tester.pumpWidget(game('family'));
    await tester.pumpAndSettle();
    await tap(tester, 'shop-invite-visitors');
    await tap(tester, 'shop-shelf-toy-2');
    await tap(tester, 'shop-adventure-visitor');
    expect(find.text('Гість 2 із 3'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    await tester.pumpWidget(game('other'));
    await tester.pumpAndSettle();
    expect(key('shop-invite-visitors'), findsNothing);
    expect(key('shop-adventure-box'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    await tester.pumpWidget(game('family'));
    await tester.pumpAndSettle();
    await tap(tester, 'shop-invite-visitors');
    expect(find.text('Гість 2 із 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
