import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/living_pet.dart';
import 'package:toytown/world_art.dart';

void main() {
  testWidgets('a sideways gesture tracks the finger without keeping the pose',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
          body: SizedBox(
              width: 380,
              child: PetScene(
                kind: 'cat',
                name: 'Мурчик',
                grown: true,
                hat: true,
                bow: true,
                outfit: 'mint',
                showTricks: true,
              ))),
    ));
    final scene = find.byType(LivingPetFur);
    final finger = await tester.startGesture(tester.getCenter(scene));
    await finger.moveBy(const Offset(50, 0));
    await finger.moveBy(const Offset(63, 0));
    await tester.pump();
    expect(tester.widget<LivingPetFur>(scene).look, greaterThan(.5));
    final motion = find.byKey(const ValueKey('pet-motion'));
    expect(tester.widget<Transform>(motion).transform.storage[12],
        greaterThan(12));
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 880));
    expect(tester.widget<LivingPetFur>(scene).look.abs(), lessThan(.30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion keeps detail and feedback without a running pose',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: const Scaffold(
          body: PetScene(
              kind: 'bunny',
              name: 'Зайчик',
              grown: true,
              hat: false,
              bow: false,
              outfit: 'none')),
    ));
    expect(find.byType(LivingPetFur), findsNothing);
    await tester.tap(find.byType(PetScene));
    await tester.pump();
    expect(find.byKey(const ValueKey('pet-feedback-stroke')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('the four rigs decode and render a blink in the pet room',
      (tester) async {
    final key = GlobalKey();
    for (final kind in ['dog', 'cat', 'bunny', 'capybara']) {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
            width: 360,
            child: RepaintBoundary(
              key: key,
              child: PetScene(
                key: ValueKey(kind),
                kind: kind,
                name: 'Дружок',
                grown: true,
                hat: false,
                bow: false,
                outfit: 'none',
                showTricks: true,
              ),
            )),
      ))));
      await tester.runAsync(() => precacheImage(
          AssetImage('assets/pets/$kind.webp'),
          tester.element(find.byType(PetScene))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1512));
      expect(tester.widget<LivingPetFur>(find.byType(LivingPetFur)).blink,
          greaterThan(.85));
      expect(find.byType(Image), findsNothing);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      Future<void> capture(String pose) async {
        final image = await boundary.toImage();
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await Directory('build/previews').create(recursive: true);
          await File('build/previews/living-$kind-$pose.png')
              .writeAsBytes(data!.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      }

      await tester.runAsync(() => capture('blink'));
      await tester.pump(const Duration(milliseconds: 180));
      expect(tester.widget<LivingPetFur>(find.byType(LivingPetFur)).blink, 0);
      await tester.runAsync(() => capture('awake'));
      expect(tester.takeException(), isNull);
    }
  });
}
