import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:toytown/chat_push.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const bridge = MethodChannel('ua.toytown.app/chat_push');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(bridge, null));

  final chatSwitch = find.widgetWithText(
    SwitchListTile,
    'Сповіщення про повідомлення',
  );
  final exchangeSwitch = find.byKey(const ValueKey('exchange-push'));

  for (final allowed in [true, false]) {
    testWidgets(
      'Push opt-in (Android permission $allowed)',
      (tester) async {
        final steps = <String>[];
        Map<String, String>? identity;
        messenger.setMockMethodCallHandler(bridge, (call) async {
          steps.add(call.method);
          return switch (call.method) {
            'configured' => true,
            'identity' => identity,
            'permission' => allowed,
            'token' => 'fixture-fcm-token',
            'enable' => (identity = Map<String, String>.from(
                call.arguments,
              ))
                  .isNotEmpty,
            'disable' => identity = null,
            _ => throw StateError(call.method),
          };
        });
        final client = SupabaseClient(
          'https://toytown.example',
          'public-test-key',
          accessToken: () async => 'test-only',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
          headers: {'x-toytown-guardian': 'test-pin-proof'},
          httpClient: MockClient((request) async {
            steps.add(request.url.pathSegments.last);
            expect(request.headers['x-toytown-guardian'], 'test-pin-proof');
            expect(jsonDecode(request.body)['device'], isA<String>());
            return http.Response(
              'null',
              200,
              request: request,
              headers: {'content-type': 'application/json'},
            );
          }),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ChatPushSettings(client: client, accountId: 'family'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(chatSwitch).value, false);
        expect(steps, ['configured', 'identity']);
        await tester.tap(chatSwitch);
        await tester.pumpAndSettle();
        if (!allowed) {
          expect(steps, ['configured', 'identity', 'permission']);
          expect(tester.widget<SwitchListTile>(chatSwitch).value, false);
          expect(find.textContaining('налаштуваннях Android'), findsOneWidget);
          return;
        }
        expect(steps, [
          'configured',
          'identity',
          'permission',
          'token',
          'enable_chat_push',
          'enable',
        ]);
        expect(identity?['account'], 'family');
        expect(tester.widget<SwitchListTile>(chatSwitch).value, true);

        await tester.tap(chatSwitch);
        await tester.pumpAndSettle();
        expect(steps.sublist(6), ['identity', 'disable', 'disable_chat_push']);
        expect(identity, isNull);
        expect(tester.widget<SwitchListTile>(chatSwitch).value, false);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }

  testWidgets(
    'An existing chat opt-in does not enable exchange notices',
    (tester) async {
      final calls = <String>[];
      var exchange = false;
      messenger.setMockMethodCallHandler(bridge, (call) async {
        switch (call.method) {
          case 'configured':
            return true;
          case 'identity':
            return {
              'device': 'device',
              'account': 'family',
              'exchange': '$exchange',
            };
          case 'set_exchange':
            exchange = call.arguments['enabled'] as bool;
            calls.add('local:$exchange');
            return true;
          default:
            throw StateError(call.method);
        }
      });
      final client = SupabaseClient(
        'https://toytown.example',
        'public-test-key',
        accessToken: () async => 'test-only',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        headers: {'x-toytown-guardian': 'test-pin-proof'},
        httpClient: MockClient((request) async {
          expect(request.url.pathSegments.last, 'set_exchange_push');
          expect(request.headers['x-toytown-guardian'], 'test-pin-proof');
          final body = jsonDecode(request.body);
          expect(body['device'], 'device');
          calls.add("server:${body['enabled']}");
          return http.Response(
            'true',
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatPushSettings(client: client, accountId: 'family'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(chatSwitch).value, true);
      expect(tester.widget<SwitchListTile>(exchangeSwitch).value, false);
      expect(calls, isEmpty);
      await tester.tap(exchangeSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(exchangeSwitch).value, true);
      await tester.tap(exchangeSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(exchangeSwitch).value, false);
      expect(tester.widget<SwitchListTile>(chatSwitch).value, true);
      expect(calls, [
        'server:true',
        'local:true',
        'local:false',
        'server:false',
      ]);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'No Firebase config leaves the control disabled',
    (tester) async {
      messenger.setMockMethodCallHandler(bridge, (call) async {
        expect(call.method, 'configured');
        return false;
      });
      final client = SupabaseClient(
        'https://toytown.example',
        'public-test-key',
        accessToken: () async => 'test-only',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatPushSettings(client: client, accountId: 'family'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(chatSwitch).onChanged, isNull);
      expect(find.textContaining('недоступні'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Android permission cannot complete enrollment after PIN screen closes',
    (tester) async {
      final permission = Completer<bool>();
      final calls = <String>[];
      messenger.setMockMethodCallHandler(bridge, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'configured' => true,
          'identity' => null,
          'permission' => permission.future,
          _ => throw StateError(call.method),
        };
      });
      final client = SupabaseClient(
        'https://toytown.example',
        'public-test-key',
        accessToken: () async => 'test-only',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatPushSettings(client: client, accountId: 'family'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(chatSwitch);
      await tester.pump();
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));
      permission.complete(true);
      await tester.pumpAndSettle();
      expect(calls, ['configured', 'identity', 'permission']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
