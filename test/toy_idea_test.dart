import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/main.dart';
import 'package:toytown/toy_idea.dart';

void main() {
  testWidgets('submitted idea links straight to parent review', (tester) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    var reviews = 0;
    await tester.pumpWidget(MaterialApp(
      home: ToyIdeaScreen(
        isSignedIn: () => true,
        signIn: () async {},
        openListing: (_) async => true,
        openReview: () async { reviews++; },
      ),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('toy-idea-title')), 'Потяг');
    final next = find.text('До оголошення');
    await tester.scrollUntilVisible(next, 180, scrollable: find.byType(Scrollable).first);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Оголошення очікує на схвалення дорослого.'), findsOneWidget);
    await tester.tap(find.text('Відкрити батьківську перевірку'));
    expect(reviews, 1);
  });

  testWidgets(
    'legacy and new drafts coexist and the chosen one prefills a listing',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'toytown.shop.toyIdea': jsonEncode({
              'title': 'Зоряний конструктор',
              'format': 'sale',
            }),
          });
      final navigator = GlobalKey<NavigatorState>();
      var signedIn = false;

      Widget app() => MaterialApp(
        navigatorKey: navigator,
        home: ToyIdeaScreen(
          isSignedIn: () => signedIn,
          signIn: () async {
            signedIn = true;
          },
          openListing: (idea) async =>
              await navigator.currentState!.push<bool>(
                MaterialPageRoute(
                  builder: (_) => AddListingScreen(initialIdea: idea),
                ),
              ) ==
              true,
        ),
      );

      final title = find.byKey(const ValueKey('toy-idea-title'));
      final description = find.byKey(const ValueKey('toy-idea-description'));

      Future<void> tapVisible(Finder finder) async {
        await tester.scrollUntilVisible(
          finder,
          175,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.enterText(title, 'Ведмедик');
      await tapVisible(find.text('Обміняти'));
      await tapVisible(find.text('Зберегти чернетку'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      final oldDraft = find.byKey(const ValueKey('toy-idea-0'));
      final newDraft = find.byKey(const ValueKey('toy-idea-1'));
      await tester.scrollUntilVisible(
        newDraft,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.descendant(of: newDraft, matching: find.text('Ведмедик')),
        findsOneWidget,
      );
      await tester.ensureVisible(oldDraft);
      await tester.pumpAndSettle();
      await tester.tap(oldDraft);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextFormField>(title).controller!.text,
        'Зоряний конструктор',
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Продати'))
            .selected,
        isTrue,
      );

      expect(
        tester.widget<TextFormField>(description).controller!.text,
        isEmpty,
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Вживана'))
            .selected,
        isTrue,
      );
      await tester.enterText(description, 'Усі деталі в коробці');
      await tapVisible(find.byType(DropdownButtonFormField<String>));
      await tester.tap(find.text('Машинки').last);
      await tester.pumpAndSettle();
      await tapVisible(find.widgetWithText(ChoiceChip, 'Нова'));
      final localPrice = find.byKey(const ValueKey('toy-idea-price'));
      await tester.scrollUntilVisible(
        localPrice,
        140,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(localPrice, '250');
      await tapVisible(find.text('Увійти разом із дорослим'));
      await tester.pumpAndSettle();
      await tapVisible(find.text('До оголошення'));
      await tester.pumpAndSettle();
      expect(find.text('Нова іграшка'), findsOneWidget);
      expect(find.text('Зоряний конструктор'), findsOneWidget);
      expect(find.text('Усі деталі в коробці'), findsOneWidget);
      final form = tester.widget<AddListingScreen>(
        find.byType(AddListingScreen),
      );
      expect(form.initialIdea!.condition.listingValue, 'new');
      expect(form.initialIdea!.category, 'Машинки');
      await tester.scrollUntilVisible(
        find.text('Ціна, грн'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ціна, грн'), findsOneWidget);
      expect(find.text('250'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextFormField>(title).controller!.text,
        'Зоряний конструктор',
      );
      expect(
        tester.widget<TextFormField>(description).controller!.text,
        'Усі деталі в коробці',
      );
      await tapVisible(find.text('Видалити чернетку'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Видалити'));
      await tester.pumpAndSettle();
      expect(find.text('Зоряний конструктор'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Ведмедик'),
        175,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ведмедик'), findsOneWidget);
    },
  );
}
