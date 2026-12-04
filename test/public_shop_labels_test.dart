import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/shelf_label_approval.dart';
import 'package:toytown/shop_adventure.dart';
import 'package:toytown/shop_shelves.dart';

void main() {
  testWidgets('visitor sees the fourth shelf name and can still open its toy', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final layout = ShopShelfLayout.fromMap({
      'shelf_count': 4,
      'placements': {'T': 3},
      'labels': ['Дарую', 'Обміняю', '', 'Моя колекція'],
    });
    // Layout writers for older clients must not include the guarded names.
    expect(layout.toMap().containsKey('labels'), isFalse);
    Listing? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ShelfCabinet(
              layout: layout,
              onOpen: (item) => opened = item,
              items: [
                Listing.fromMap({
                  'id': 'T',
                  'title': 'Ракета',
                  'status': 'approved',
                }),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Полиця 1 · Дарую'), findsOneWidget);
    expect(find.text('Полиця 2 · Обміняю'), findsOneWidget);
    expect(find.text('Полиця 3'), findsOneWidget);
    final fourth = find.text('Полиця 4 · Моя колекція');
    await tester.ensureVisible(fourth);
    await tester.pumpAndSettle();
    await tester.tap(fourth);
    await tester.pumpAndSettle();
    expect(opened?.id, 'T');
  });

  testWidgets(
    'shelf name remains local until the adult reviews and presses publish',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'toytown.shop.adventure.v1.guest': ['1', '0', '.59', '0'],
          });
      await tester.binding.setSurfaceSize(const Size(390, 940));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var failures = 1;
      final submissions = <List<String>>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ShopAdventure(
              hero: const Icon(Icons.pets),
              name: 'Дружок',
              onPublishLabels: (names) => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (approvalContext) => ShelfLabelApprovalScreen(
                    labels: names,
                    close: () => Navigator.pop(approvalContext),
                    publish: (labels) async {
                      if (failures-- > 0)
                        throw const PostgrestException(
                          message: 'Invalid labels',
                          code: '22023',
                        );
                      submissions.add(labels);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tapKey(String key) async {
        final f = find.byKey(ValueKey(key));
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tapKey('shop-edit-room');
      await tapKey('shop-room-choice-0-Продам');
      await tapKey('shop-room-save');
      expect(submissions, isEmpty);
      await tapKey('shop-mode-listings');
      await tapKey('room-request-label-publication');
      expect(find.text('Продам'), findsOneWidget);
      expect(submissions, isEmpty);
      await tapKey('approve-public-shelf-labels');
      expect(find.textContaining('До 24 символів'), findsOneWidget);
      expect(submissions, isEmpty);
      await tapKey('approve-public-shelf-labels');
      expect(
        find.byKey(const ValueKey('shelf-labels-published')),
        findsOneWidget,
      );
      expect(submissions, [
        ['Продам'],
      ]);
    },
  );
}
