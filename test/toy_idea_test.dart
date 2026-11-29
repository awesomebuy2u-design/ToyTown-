import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/main.dart';
import 'package:toytown/toy_idea.dart';

void main() {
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

      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Ведмедик');
      await tester.tap(find.text('Обміняти'));
      await tester.tap(find.text('Зберегти чернетку'));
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
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'Зоряний конструктор',
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Продати'))
            .selected,
        isTrue,
      );

      await tester.tap(find.text('Увійти разом із дорослим'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('До оголошення'));
      await tester.pumpAndSettle();
      expect(find.text('Нова іграшка'), findsOneWidget);
      expect(find.text('Зоряний конструктор'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Ціна, грн'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ціна, грн'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField))
            .controller!
            .text,
        'Зоряний конструктор',
      );
      expect(
        find.text('Чернетку збережено на цьому пристрої.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Видалити чернетку'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Видалити'));
      await tester.pumpAndSettle();
      expect(find.text('Зоряний конструктор'), findsNothing);
      expect(find.text('Ведмедик'), findsOneWidget);
    },
  );
}
