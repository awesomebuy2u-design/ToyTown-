import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toytown/secret_garden.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('secret garden planting persists and completes all three beds', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: SecretGardenScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Квітів посаджено: 0 із 3'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(ValueKey('secret-garden-bed-$i')));
      await tester.pumpAndSettle();
    }
    expect(find.text('Квітів посаджено: 3 із 3'), findsOneWidget);
    expect(find.textContaining('Сад розквіт!'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MaterialApp(home: SecretGardenScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Квітів посаджено: 3 із 3'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(tester.widget<OutlinedButton>(
        find.byKey(ValueKey('secret-garden-bed-$i'))).onPressed, isNull);
    }
    expect(tester.takeException(), isNull);
  });
}
