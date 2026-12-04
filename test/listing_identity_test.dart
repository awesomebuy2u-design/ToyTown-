import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/listing_identity.dart';
import 'package:toytown/main.dart';

void main() {
  test('only a clear LEGO manufacturer number in the title is suggested', () {
    expect(suggestToyIdentity('Конструктор LEGO City (60312)'), (
      brand: 'LEGO',
      model: '60312',
    ));
    expect(suggestToyIdentity('Лего City, артикул 60312'), (
      brand: 'LEGO',
      model: '60312',
    ));
    for (final title in [
      'LEGO City',
      'LEGO City 571093',
      'Аналог LEGO City (60312)',
      'LEGO City (60312), модель 60313',
      'LEGO City (1234)',
      'LEGO City (571093)',
      'LEGO City (571093) запчастини, лише деталі',
    ]) {
      expect(suggestToyIdentity(title), isNull, reason: title);
    }
  });

  testWidgets(
    'a shelf draft suggests only after opening identity fields and does not overwrite',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const MaterialApp(home: AddListingScreen(shelf: 0)),
      );
      final title = find.widgetWithText(TextField, 'Назва іграшки');
      await tester.enterText(title, 'Конструктор LEGO City (60312)');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      final identity = find.byKey(const ValueKey('listing-identity-section'));
      await tester.scrollUntilVisible(
        identity,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Бренд і артикул'));
      await tester.pumpAndSettle();
      final suggestion = find.byKey(const ValueKey('suggest-listing-identity'));
      await tester.ensureVisible(suggestion);
      await tester.pumpAndSettle();
      await tester.tap(suggestion);
      await tester.pumpAndSettle();
      final brand = find.byKey(const ValueKey('listing-brand'));
      final model = find.byKey(const ValueKey('listing-model'));
      expect(tester.widget<TextField>(brand).controller?.text, 'LEGO');
      expect(tester.widget<TextField>(model).controller?.text, '60312');
      await tester.ensureVisible(model);
      await tester.enterText(model, '60313');
      await tester.pumpAndSettle();
      expect(suggestion, findsNothing);
      expect(tester.widget<TextField>(model).controller?.text, '60313');
    },
  );

  testWidgets('adult editor can correct an old listing without recreating it', (
    tester,
  ) async {
    ToyIdentity? saved, result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.push<ToyIdentity>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ToyIdentityEditor(
                      title: 'LEGO City (60312)',
                      initial: (brand: 'LEGO', model: '571093'),
                      save: (value) async {
                        saved = value;
                      },
                    ),
                  ),
                );
              },
              child: const Text('Відкрити'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Відкрити'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('listing-model')),
      '60312',
    );
    await tester.tap(find.byKey(const ValueKey('save-listing-identity')));
    await tester.pumpAndSettle();
    expect(saved, (brand: 'LEGO', model: '60312'));
    expect(result, saved);
  });
}
