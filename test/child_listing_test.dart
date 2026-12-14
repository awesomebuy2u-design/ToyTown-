import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:toytown/listing_draft_submission.dart';
import 'package:toytown/main.dart';
import 'package:toytown/shop_adventure.dart';
import 'package:toytown/toytown_world.dart';

void main() {
  testWidgets('a child can open photos and drafts directly from home or play', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(360, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ToyTownApp());
    await tester.pumpAndSettle();
    Future<void> tapKey(String id) async {
      final button = find.byKey(ValueKey(id));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tapKey('home-add-toy');
    expect(
      tester.widget<AddListingScreen>(find.byType(AddListingScreen)).childEntry,
      isTrue,
    );
    expect(find.byKey(const ValueKey('toy-photo-camera')), findsOneWidget);
    expect(find.byKey(const ValueKey('toy-photo-gallery')), findsOneWidget);
    expect(find.textContaining('тільки після схвалення'), findsOneWidget);
    await tapKey('toy-deal-sale');
    expect(find.text('Ціна, грн'), findsOneWidget);
    await tapKey('toy-deal-exchange');
    expect(find.text('Ціна, грн'), findsNothing);
    await tapKey('toy-deal-gift');
    expect(find.text('Ціна, грн'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapKey('world-open-games');
    await tapKey('play-add-toy');
    expect(find.byType(AddListingScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('toy-photo-gallery')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    final shop = find.byKey(const ValueKey('game-shop-style'));
    if (shop.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        shop,
        90,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tapKey('game-shop-style');
    expect(
      find.byKey(const ValueKey('shop-manage-listings')).hitTestable(),
      findsOneWidget,
    );
    await tapKey('shop-quick-add');
    expect(find.byType(AddListingScreen), findsOneWidget);
    final form = tester.widget<AddListingScreen>(find.byType(AddListingScreen));
    expect(form.shelf, isNull);
    expect(form.childEntry, isTrue);
    expect(find.text('Категорія'), findsNothing);
    for (final kind in ['sale', 'exchange', 'gift']) {
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(ValueKey('toy-deal-$kind')))
            .selected,
        isFalse,
      );
    }
  });

  testWidgets(
    'a child saves a toy and sees it on the private showcase without a PIN',
    (tester) async {
      const owner = '00000000-0000-4000-8000-000000000001';
      const family = '00000000-0000-4000-8000-000000000002';
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final sends = <String>[];
      var privateReads = 0, guardianOpens = 0;
      final sources = <ImageSource>[];
      Map<String, dynamic>? draft;
      String? photoKey;
      final client = (await tester.runAsync(
        () async => SupabaseClient(
          'https://toytown.example',
          'public-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
          httpClient: MockClient((request) async {
            expect(request.headers['x-toytown-guardian'], isNull);
            String answer;
            switch (request.url.path) {
              case '/auth/v1/logout':
                return http.Response('', 204, request: request);
              case '/rest/v1/rpc/daily_family_world':
                // The handoff must work without a loaded progress profile.
                answer = '{"stored":true}';
              case '/rest/v1/rpc/my_family_city':
                answer = '"Полтава"';
              case '/rest/v1/family_members':
                expect(request.url.queryParameters['user_id'], 'eq.$owner');
                answer = '{"family_id":"$family"}';
              case '/rest/v1/listings':
                if (request.method == 'GET') {
                  expect(
                    request.url.queryParameters['family_id'],
                    'eq.$family',
                  );
                  expect(
                    request.url.queryParameters['status'],
                    'in.("approved","pending")',
                  );
                  privateReads++;
                  answer = jsonEncode([draft]);
                } else {
                  expect(request.method, 'POST');
                  sends.add('pending');
                  draft = jsonDecode(request.body) as Map<String, dynamic>;
                  answer = '[]';
                }
              default:
                if (request.url.path.startsWith(
                  '/storage/v1/object/sign/listing-images/$family/',
                )) {
                  answer =
                      '{"signedURL":"/object/sign/listing-images/toy.png?token=fixture"}';
                  break;
                }
                expect(
                  request.url.path,
                  startsWith('/storage/v1/object/listing-images/$family/'),
                );
                expect(request.method, 'POST');
                sends.add('photo');
                expect(
                  latin1.decode(request.bodyBytes),
                  isNot(contains('camera-notes-regression')),
                );
                photoKey = request.url.path.split('listing-images/').last;
                expect(
                  request.bodyBytes,
                  containsAllInOrder([137, 80, 78, 71, 13, 10, 26, 10]),
                );
                answer = jsonEncode({'Key': 'listing-images/$photoKey'});
            }
            return http.Response(
              answer,
              200,
              request: request,
              headers: {'content-type': 'application/json'},
            );
          }),
        ),
      ))!;
      await tester.runAsync(() async {
        String part(Map<String, Object> value) => base64Url
            .encode(utf8.encode(jsonEncode(value)))
            .replaceAll('=', '');
        final expires = DateTime.now()
                .add(const Duration(hours: 1))
                .millisecondsSinceEpoch ~/
            1000;
        await client.auth.recoverSession(
          jsonEncode({
            'access_token': '${part({'alg': 'HS256'})}.${part({
                  'sub': owner,
                  'exp': expires
                })}.fixture',
            'expires_at': expires,
            'expires_in': 3600,
            'refresh_token': 'fixture',
            'token_type': 'bearer',
            'user': {
              'id': owner,
              'aud': 'authenticated',
              'created_at': '2026-12-08T00:00:00Z',
              'app_metadata': {},
              'user_metadata': {},
            },
          }),
        );
      });

      // A tiny real PNG exercises decode, metadata-free encoding and preview.
      final image = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAH3RFWHRQcml2YXRlAGNhbWVyYS1ub3Rlcy1yZWdyZXNzaW9u87Z+8AAAAA1JREFUeJxj+B+Q/h8ABr4CtmHfIrwAAAAASUVORK5CYII=',
      );
      await tester.binding.setSurfaceSize(const Size(360, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(() => tester.runAsync(client.dispose));
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ToyTownWorld(
              client: client,
              openParent: () => guardianOpens++,
              openListings: () {},
              openChildListing: () => Navigator.push<SavedChildDraft>(
                context,
                MaterialPageRoute(
                  builder: (_) => AddListingScreen(
                    childEntry: true,
                    account: client,
                    selectPhoto: (source) async {
                      sources.add(source);
                      return source == ImageSource.camera
                          ? null
                          : XFile.fromData(
                              Uint8List.fromList(image),
                              name: 'toy.png',
                            );
                    },
                  ),
                ),
              ),
              openOwnListing: (_) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final add = find.byKey(const ValueKey('home-add-toy'));
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('open-saved-toy-showcase')),
        findsNothing,
      );
      expect(privateReads, 0);
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('toy-deal-exchange')),
      );
      await tester.tap(find.byKey(const ValueKey('toy-deal-exchange')));
      await tester.pumpAndSettle();
      expect(find.text('Полтава'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('toy-photo-camera')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('toy-photo-preview')), findsNothing);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('toy-photo-gallery')));
        for (var i = 0; i < 50; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
          if (find
              .byKey(const ValueKey('toy-photo-preview'))
              .evaluate()
              .isNotEmpty) {
            break;
          }
        }
      });
      await tester.pumpAndSettle();
      expect(sources, [ImageSource.camera, ImageSource.gallery]);
      expect(find.byKey(const ValueKey('toy-photo-preview')), findsOneWidget);
      final title = find.widgetWithText(TextField, 'Назва іграшки');
      await tester.ensureVisible(title);
      await tester.enterText(title, 'Настільна гра');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final send = find.byKey(const ValueKey('toy-send-to-parent'));
      await tester.ensureVisible(send);
      await tester.runAsync(() async {
        await tester.tap(send);
        for (var i = 0; i < 90 && sends.length < 2; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(
        sends,
        ['photo', 'pending'],
        reason: tester
            .widgetList<SnackBar>(find.byType(SnackBar))
            .map((bar) => (bar.content as Text).data)
            .join('; '),
      );
      expect(draft?['status'], 'pending');
      expect(draft?['city'], 'Полтава');
      expect(draft?['deal_type'], 'exchange');
      expect(draft?['preferred_shelf'], isNull);
      expect(draft?['category'], 'Інше');
      expect(draft?['price'], isNull);
      expect(draft?['family_id'], family);
      expect(draft?['photo_path'], photoKey);
      expect(find.text('Іграшку збережено'), findsOneWidget);
      expect(privateReads, 0);
      final card = find.byKey(const ValueKey('saved-toy-showcase-card'));
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('open-saved-toy-showcase')));
        await tester.pumpAndSettle();
        for (var i = 0; i < 80 && card.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(find.byType(ShopAdventure), findsOneWidget);
      expect(privateReads, greaterThanOrEqualTo(1));
      expect(
        find.descendant(of: card, matching: find.text('Настільна гра')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: card,
          matching: find.text('Очікує підтвердження дорослого'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey("room-listing-${draft?['id']}")),
        findsOneWidget,
      );
      expect(guardianOpens, 0);
      await tester
          .runAsync(() => client.auth.signOut(scope: SignOutScope.local));
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      expect(find.byType(ShopAdventure), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(AddListingScreen), findsNothing);
      expect(add, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
