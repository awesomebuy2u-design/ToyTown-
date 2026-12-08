import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/exchange_pair.dart';
import 'package:toytown/listing.dart';

Listing toy(String id, String title, {String status = 'approved'}) =>
    Listing.fromMap({
      'id': id,
      'title': title,
      'photo_path': 'family/$id.png',
      'status': status,
      'deal_type': 'exchange',
    });

void main() {
  testWidgets(
      'the picker shows two real choices side by side on a narrow phone',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final signed = <String>{};
    ExchangePair? selected;
    final wanted = toy('wanted', 'Потяг із вагонами');
    final mine = toy('mine', 'Настільна гра');
    final otherMine = toy('other', 'Модель літака');
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data:
            MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.2)),
        child: child!,
      ),
      home: Builder(
          builder: (context) => Scaffold(
                  body: TextButton(
                onPressed: () async =>
                    selected = await showDialog<ExchangePair>(
                  context: context,
                  builder: (_) => ExchangePairDialog(
                    wanted: wanted,
                    loadOwnToys: () async => [
                      mine,
                      wanted,
                      otherMine,
                      toy('pending', 'Чернетка', status: 'pending'),
                    ],
                    signPhoto: (path) async {
                      signed.add(path);
                      return 'https://photos.example/$path';
                    },
                  ),
                ),
                child: const Text('Відкрити'),
              ))),
    ));
    await tester.tap(find.text('Відкрити'));
    await tester.pumpAndSettle();
    final next = find.byKey(const ValueKey('swap-continue'));
    expect(tester.widget<FilledButton>(next).onPressed, isNull);
    expect(find.byKey(const ValueKey('swap-own-wanted')), findsNothing);
    expect(find.text('Чернетка'), findsNothing);

    final own = find.byKey(const ValueKey('swap-own-mine'));
    await tester.ensureVisible(own);
    await tester.tap(own);
    await tester.pump();
    final cue = find.byKey(const ValueKey('swap-motion-cue'));
    await tester.pump(const Duration(milliseconds: 140));
    expect(tester.widget<Transform>(cue).transform.storage[12].abs(),
        greaterThan(1));
    await tester.pumpAndSettle();
    final left = find.byKey(const ValueKey('swap-wanted-card'));
    final right = find.byKey(const ValueKey('swap-offered-card'));
    expect(tester.getCenter(left).dx, lessThan(tester.getCenter(cue).dx));
    expect(tester.getCenter(right).dx, greaterThan(tester.getCenter(cue).dx));
    expect(find.descendant(of: left, matching: find.text(wanted.title)),
        findsOneWidget);
    expect(find.descendant(of: right, matching: find.text(mine.title)),
        findsOneWidget);
    expect(signed, containsAll([wanted.photoPath, mine.photoPath]));
    expect(selected, isNull);

    await tester.tap(find.byKey(const ValueKey('swap-own-other')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: right, matching: find.text(otherMine.title)),
        findsOneWidget);
    expect(find.descendant(of: right, matching: find.text(mine.title)),
        findsNothing);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(selected?.wanted.id, wanted.id);
    expect(selected?.offered.id, otherMine.id);
    expect(selected?.note, contains('ID запропонованого оголошення: other'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion keeps the cue still and only review sends',
      (tester) async {
    final send = Completer<void>();
    var calls = 0;
    final pair =
        ExchangePair(wanted: toy('a', 'Потяг'), offered: toy('b', 'Кубики'));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!),
      home: ExchangePairReview(
          pair: pair,
          signPhoto: (_) async => '',
          send: () {
            calls++;
            return send.future;
          },
          close: () {}),
    ));
    await tester.pumpAndSettle();
    expect(calls, 0);
    final cue =
        tester.widget<Transform>(find.byKey(const ValueKey('swap-motion-cue')));
    expect(cue.transform.storage[12].abs(), lessThan(.0001));
    final button = find.byKey(const ValueKey('swap-send-adult'));
    await tester.tap(button);
    await tester.pump();
    expect(calls, 1);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    send.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('Пропозицію надіслано'), findsOneWidget);
    expect(calls, 1);
  });

  testWidgets('the empty list explains why the child cannot continue',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ExchangePairDialog(
      wanted: toy('a', 'Потяг'),
      loadOwnToys: () async => [],
      signPhoto: (_) async => '',
    ))));
    await tester.pumpAndSettle();
    expect(find.textContaining('немає опублікованих іграшок'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('swap-continue')))
            .onPressed,
        isNull);
  });
}
