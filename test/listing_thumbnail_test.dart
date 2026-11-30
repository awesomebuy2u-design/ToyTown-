import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/main.dart';

void main() {
  testWidgets(
      'thumbnail never reuses a previous photo and handles missing media',
      (tester) async {
    final paths = <String>[];
    final original = Completer<String>();
    final replacement = Completer<String>();
    Future<String> load(String path) {
      paths.add(path);
      return paths.length == 1 ? original.future : replacement.future;
    }

    Widget screen(String? path) => MaterialApp(
          home: Scaffold(
            body: ListingCard(
              item: Listing.fromMap({
                'id': 'listing',
                'title': 'Дерев’яний потяг',
                'deal_type': 'sale',
                'price': 200,
                'photo_path': path,
              }),
              readOnly: true,
              loadPhoto: load,
            ),
          ),
        );

    await tester.pumpWidget(screen('first.jpg'));
    await tester.pumpWidget(screen('first.jpg'));
    expect(paths, ['first.jpg']);
    await tester.pumpWidget(screen('second.jpg'));
    original.complete('https://example.invalid/first.jpg');
    await tester.pumpAndSettle();
    expect(paths, ['first.jpg', 'second.jpg']);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.toys_outlined), findsOneWidget);

    replacement.completeError(StateError('No photo'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.toys_outlined), findsOneWidget);
    expect(find.text('200 грн'), findsOneWidget);

    await tester.pumpWidget(screen(null));
    await tester.tap(find.byTooltip('Відкрити іграшку'));
    await tester.pumpAndSettle();
    expect(paths, ['first.jpg', 'second.jpg']);
    expect(find.byType(ListingDetails), findsOneWidget);
    expect(find.text('Фото не додано'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
