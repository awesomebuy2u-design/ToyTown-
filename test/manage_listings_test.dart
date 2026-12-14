import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:toytown/guardian_portal.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/listing_identity.dart';
import 'package:toytown/main.dart';

Listing item(String id, String name, String status, {String brand = ''}) =>
    Listing.fromMap(
        {'id': id, 'title': name, 'status': status, 'brand': brand});

void main() {
  testWidgets(
      'management groups real states and only directs adults to the existing review',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var reviews = 0;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.25)),
        child: child!,
      ),
      home: Scaffold(
          body: MyShopScreen(
        loadListings: () async => [
          item('archived', 'Потяг', 'archived'),
          item('approved', 'Машинка', 'approved'),
          item('pending', 'Конструктор', 'pending'),
        ],
        openReview: () {
          reviews++;
        },
      )),
    ));
    await tester.pumpAndSettle();
    final pending = find.byKey(const ValueKey('my-listings-pending'));
    final published = find.byKey(const ValueKey('my-listings-published'));
    expect(tester.getTopLeft(pending).dy,
        lessThan(tester.getTopLeft(published).dy));
    expect(find.text('Очікують підтвердження · 1'), findsOneWidget);
    expect(find.text('Опубліковані · 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-listing-identity-approved')),
        findsNothing);
    await tester.tap(pending);
    await tester.pumpAndSettle();
    expect(reviews, 1);
    await tester.scrollUntilVisible(find.text('Архів і відхилені · 1'), 190);
    expect(find.text('Потяг'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'the adult shortcut opens the correct item and reloads after the same guarded RPC',
      (tester) async {
    var brand = 'Початковий';
    var calls = 0, loads = 0;
    final client = (await tester.runAsync(() async => SupabaseClient(
          'https://toytown.example',
          'demo',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
          httpClient: MockClient((request) async {
            expect(request.url.path, '/rest/v1/rpc/edit_listing_identity');
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['target_listing'], 'A');
            brand = body['toy_brand'] as String;
            calls++;
            return http.Response('', 204,
                request: request,
                headers: {'content-type': 'application/json'});
          }),
        )))!;
    addTearDown(() => tester.runAsync(client.dispose));
    await tester.pumpWidget(GuardianScope(
      client: client,
      close: () {},
      child: MaterialApp(home: Scaffold(body: MyShopScreen(
        loadListings: () async {
          loads++;
          return [item('A', 'Моя гра', 'approved', brand: brand)];
        },
      ))),
    ));
    await tester.pumpAndSettle();
    final edit = find.byKey(const ValueKey('quick-listing-identity-A'));
    await tester.tap(edit);
    await tester.pumpAndSettle();
    final editor =
        tester.widget<ToyIdentityEditor>(find.byType(ToyIdentityEditor));
    expect(editor.title, 'Моя гра');
    expect(editor.initial.brand, 'Початковий');
    await tester.enterText(
        find.widgetWithText(TextField, 'Бренд'), 'Оновлений');
    await tester.runAsync(() async {
      await tester.tap(find.text('Зберегти бренд і артикул'));
      for (var i = 0; i < 60 && loads < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(loads, 2);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<ToyIdentityEditor>(find.byType(ToyIdentityEditor))
            .initial
            .brand,
        'Оновлений');
  });
}
