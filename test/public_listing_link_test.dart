import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/guardian_portal.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/main.dart';
import 'package:toytown/listing_search_visibility.dart';
import 'package:toytown/public_listing_link.dart';

void main() {
  const id = 'c715bba4-8d38-4f9e-ae47-77065d51f2a4';
  Finder key(String value) => find.byKey(ValueKey(value));

  test('only an exact scheme/host or the Flutter path route can open a toy',
      () {
    expect(publicListingIdFromRoute('toytown://listing/$id'), id);
    expect(publicListingIdFromRoute('/$id'), id);
    expect(
        publicListingIdFromRoute('toytown://listing/${id.toUpperCase()}'), id);
    for (final invalid in [
      null,
      'https://listing/$id',
      'toytown://signup/$id',
      'toytown://me@listing/$id',
      'toytown://listing:9000/$id',
      'toytown://listing/$id/',
      'toytown://listing/$id?next=contact',
      'toytown://listing/$id#contact',
      '/x/$id',
      '/wrong',
    ]) {
      expect(publicListingIdFromRoute(invalid), isNull, reason: '$invalid');
    }
  });

  testWidgets('cold app link uses the listing route over the normal home',
      (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.defaultRouteNameTestValue = 'toytown://listing/$id';
    addTearDown(dispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(const ToyTownApp());
    await tester.pumpAndSettle();
    // The test build has no server configured: entering this fallback, rather
    // than town directly, proves the real MaterialApp accepted the URI.
    expect(find.byType(SetupScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WorldScreen), findsOneWidget);
  });

  test('public summary ignores extra fields and rejects invalid or stale rows',
      () {
    Map<String, Object> row = {
      'id': id,
      'title': 'Дерев’яний потяг',
      'condition': 'used',
      'price': 250,
      'city': 'Private City',
      'description': 'Private description',
    };
    final public = PublicLinkedToy.fromRpc([row], id);
    expect(public?.title, 'Дерев’яний потяг');
    expect(public?.price, 250);
    expect(PublicLinkedToy.fromRpc([row], 'other'), isNull);
    expect(PublicLinkedToy.fromRpc([], id), isNull);
    expect(PublicLinkedToy.fromRpc([row, row], id), isNull);
    expect(
        PublicLinkedToy.fromRpc([
          {...row, 'price': -4}
        ], id),
        isNull);
    expect(
        PublicLinkedToy.fromRpc([
          {...row, 'condition': 'new'}
        ], id),
        isNull);
  });

  testWidgets(
      'no default title, publishing requires consent, and opt-out clears',
      (tester) async {
    final saved = <String?>[];
    await tester.pumpWidget(MaterialApp(
      home: ListingSearchVisibilityScreen(
        load: () async => null,
        save: (value) async => saved.add(value),
      ),
    ));
    await tester.pumpAndSettle();
    final title = key('public-search-title');
    final input =
        find.descendant(of: title, matching: find.byType(EditableText));
    expect(tester.widget<EditableText>(input).controller.text, '');
    final consent = key('public-search-consent');
    final enable = key('public-search-enable');
    final disable = key('public-search-disable');
    expect(tester.widget<FilledButton>(enable).onPressed, isNull);
    await tester.enterText(title, 'toy@example.com');
    await tester.ensureVisible(consent);
    await tester.tap(consent);
    await tester.ensureVisible(enable);
    await tester.tap(enable);
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    await tester.enterText(title, ' Дерев’яний  потяг ');
    await tester.ensureVisible(enable);
    await tester.tap(enable);
    await tester.pumpAndSettle();
    expect(saved, ['Дерев’яний потяг']);
    await tester.ensureVisible(disable);
    await tester.tap(disable);
    await tester.pumpAndSettle();
    expect(saved, ['Дерев’яний потяг', null]);
    expect(tester.widget<EditableText>(input).controller.text, '');
  });

  testWidgets('missing RPC displays an honest fallback with no publish action',
      (tester) async {
    var writes = 0;
    await tester.pumpWidget(MaterialApp(
      home: ListingSearchVisibilityScreen(
        load: () async => throw StateError('missing RPC'),
        save: (_) async {
          writes++;
        },
      ),
    ));
    await tester.pumpAndSettle();
    expect(key('public-search-error'), findsOneWidget);
    expect(key('public-search-enable'), findsNothing);
    expect(writes, 0);
  });

  testWidgets(
      'listing toggle requires adult scope, ownership, and used sale approval',
      (tester) async {
    final client = _UnusedClient();
    final toggle = key('edit-listing-search-visibility');
    final base = <String, Object>{
      'id': id,
      'title': 'Потяг',
      'condition': 'used',
      'deal_type': 'sale',
      'price': 250,
      'status': 'approved',
    };
    Future<void> show({
      bool adult = true,
      bool owned = true,
      bool readOnly = false,
      Map<String, Object> fields = const {},
    }) async {
      final details = ListingDetails(
        key: UniqueKey(),
        item: Listing.fromMap({...base, ...fields}),
        canContact: false,
        readOnly: readOnly,
        onDelete: owned ? () async {} : null,
      );
      await tester.pumpWidget(MaterialApp(
        home: adult
            ? GuardianScope(client: client, close: () {}, child: details)
            : details,
      ));
      await tester.pumpAndSettle();
    }

    await show(adult: false);
    expect(toggle, findsNothing);
    await show(owned: false);
    expect(toggle, findsNothing);
    await show(readOnly: true);
    expect(toggle, findsNothing);
    await show(fields: {'status': 'pending'});
    expect(toggle, findsNothing);
    await show(fields: {'condition': 'new'});
    expect(toggle, findsNothing);
    await show(fields: {'price': 0});
    expect(toggle, findsNothing);
    await show(fields: {'deal_type': 'exchange'});
    expect(toggle, findsNothing);
    await show();
    expect(toggle, findsOneWidget);
  });

  testWidgets('removed public link offers no contact', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: PublicListingLinkScreen(load: () async => null, onContact: (_) {}),
    ));
    await tester.pumpAndSettle();
    expect(key('public-toy-contact'), findsNothing);
    expect(find.textContaining('більше недоступне'), findsOneWidget);
  });

  testWidgets(
      'public summary hands off contact instead of showing private data',
      (tester) async {
    PublicLinkedToy? contacted;
    await tester.pumpWidget(MaterialApp(
      home: PublicListingLinkScreen(
        load: () async =>
            const PublicLinkedToy(id: id, title: 'Потяг', price: 250),
        onContact: (value) => contacted = value,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('250 грн · Вживана (б/у)'), findsOneWidget);
    expect(find.text('Попросити дорослого домовитися'), findsOneWidget);
    await tester.tap(key('public-toy-contact'));
    expect(contacted?.id, id);
  });
}

class _UnusedClient implements SupabaseClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
