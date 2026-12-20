import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:toytown/guardian_portal.dart';
import 'package:toytown/main.dart';

void main() {
  testWidgets('both guardian views show their own next action until completion',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const id = 'test-exchange';
    var status = 'proposed', senderDone = false, receiverDone = false;
    final calls = <(bool, String)>[];
    Future<SupabaseClient> client(bool outgoing) async =>
        (await tester.runAsync(() async => SupabaseClient(
              'https://toytown.example',
              'fixture',
              authOptions: const AuthClientOptions(autoRefreshToken: false),
              httpClient: MockClient((request) async {
                final rpc = request.url.pathSegments.last;
                expect(jsonDecode(request.body), {'target_agreement': id});
                calls.add((outgoing, rpc));
                if (rpc == 'accept_exchange_agreement') {
                  expect(outgoing, isFalse);
                  expect(status, 'proposed');
                  status = 'accepted';
                } else {
                  expect(rpc, 'confirm_exchange_handover');
                  expect(status, 'accepted');
                  if (outgoing) {
                    expect(senderDone, isFalse);
                    senderDone = true;
                  } else {
                    expect(receiverDone, isFalse);
                    receiverDone = true;
                  }
                  if (senderDone && receiverDone) status = 'completed';
                }
                return http.Response('', 204,
                    request: request,
                    headers: {'content-type': 'application/json'});
              }),
            )))!;
    final a = await client(true), b = await client(false);
    addTearDown(() => tester.runAsync(a.dispose));
    addTearDown(() => tester.runAsync(b.dispose));

    Future<void> view(bool outgoing) async {
      await tester.pumpWidget(MaterialApp(
          home: GuardianScope(
        client: outgoing ? a : b,
        close: () {},
        child: Scaffold(
            body: AgreementsScreen(
          key: ValueKey(outgoing),
          loadRows: () async => [
            {
              'id': id,
              '_outgoing': outgoing,
              'status': status,
              'proposer_confirmed_at': senderDone ? 'now' : null,
              'receiver_confirmed_at': receiverDone ? 'now' : null,
              'note': 'Тестова угода',
            }
          ],
        )),
      )));
      await tester.pumpAndSettle();
    }

    Future<void> press(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> confirm(String action, int expected) async {
      await tester.runAsync(() async {
        await tester.tap(find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, action)));
        for (var i = 0; i < 60 && calls.length < expected; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(calls.length, expected);
    }

    await view(true);
    expect(find.text('Чекаємо на відповідь іншої родини.'), findsOneWidget);
    expect(find.text('Погодити'), findsNothing);
    await view(false);
    expect(find.textContaining('Ваша черга:'), findsOneWidget);
    await press(find.text('Погодити'));
    expect(find.textContaining('Фактичну передачу'), findsOneWidget);
    await confirm('Погодити', 1);
    expect(find.text('Погоджено'), findsOneWidget);
    await view(true);
    await press(find.text('Підтвердити передачу'));
    await confirm('Підтвердити', 2);
    expect(find.text('Ви підтвердили передачу. Чекаємо на іншу родину.'),
        findsOneWidget);
    expect(find.text('Підтвердити передачу'), findsNothing);
    expect(find.text('Скасувати домовленість'), findsNothing);
    await view(false);
    expect(find.textContaining('Інша родина вже підтвердила.'), findsOneWidget);
    await press(find.text('Підтвердити передачу'));
    await confirm('Підтвердити', 3);
    expect(find.text('Передачу підтверджено обома'), findsOneWidget);
    expect(find.text('Підтвердити передачу'), findsNothing);
    await view(true);
    expect(find.text('Передачу підтверджено обома'), findsOneWidget);
    expect(calls, [
      (false, 'accept_exchange_agreement'),
      (true, 'confirm_exchange_handover'),
      (false, 'confirm_exchange_handover'),
    ]);
    expect(tester.takeException(), isNull);
  });
}
