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

  for (final allowed in [true, false]) {
    testWidgets('Push opt-in (Android permission $allowed)', (tester) async {
      final steps = <String>[];
      Map<String, String>? identity;
      messenger.setMockMethodCallHandler(bridge, (call) async {
        steps.add(call.method);
        return switch (call.method) {
          'configured' => true,
          'identity' => identity,
          'permission' => allowed,
          'token' => 'fixture-fcm-token',
          'enable' =>
            (identity = Map<String, String>.from(call.arguments)).isNotEmpty,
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
          return http.Response('null', 200,
              request: request, headers: {'content-type': 'application/json'});
        }),
      );
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ChatPushSettings(client: client, accountId: 'family')),
      ));
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          false);
      expect(steps, ['configured', 'identity']);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      if (!allowed) {
        expect(steps, ['configured', 'identity', 'permission']);
        expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
            false);
        expect(find.textContaining('налаштуваннях Android'), findsOneWidget);
        return;
      }
      expect(steps, [
        'configured',
        'identity',
        'permission',
        'token',
        'enable_chat_push',
        'enable'
      ]);
      expect(identity?['account'], 'family');
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          true);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(steps.sublist(6), ['identity', 'disable', 'disable_chat_push']);
      expect(identity, isNull);
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          false);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  }

  testWidgets('No Firebase config leaves the control disabled', (tester) async {
    messenger.setMockMethodCallHandler(bridge, (call) async {
      expect(call.method, 'configured');
      return false;
    });
    final client = SupabaseClient('https://toytown.example', 'public-test-key',
        accessToken: () async => 'test-only',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    await tester.pumpWidget(MaterialApp(
      home:
          Scaffold(body: ChatPushSettings(client: client, accountId: 'family')),
    ));
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
        isNull);
    expect(find.textContaining('недоступні'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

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
    final client = SupabaseClient('https://toytown.example', 'public-test-key',
        accessToken: () async => 'test-only',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    await tester.pumpWidget(MaterialApp(
      home:
          Scaffold(body: ChatPushSettings(client: client, accountId: 'family')),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    permission.complete(true);
    await tester.pumpAndSettle();
    expect(calls, ['configured', 'identity', 'permission']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
