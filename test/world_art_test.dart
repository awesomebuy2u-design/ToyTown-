import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/world_art.dart';
import 'package:toytown/pet_wardrobe.dart';

void main() {
  testWidgets('pet and clothes fit a narrow phone screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      home: const Scaffold(body: Padding(padding: EdgeInsets.all(20),
        child: PetScene(kind: 'bunny', name: 'Друг', grown: true,
          hat: true, bow: true, outfit: 'mint'))),
    ));
    await tester.pumpAndSettle();
    final scene = tester.getRect(find.byType(PetScene));
    final sprite = tester.getRect(find.byType(Image));
    expect(sprite.left, greaterThanOrEqualTo(scene.left));
    expect(sprite.right, lessThanOrEqualTo(scene.right));
    expect(find.text('Друг'), findsOneWidget);
    expect(find.byIcon(Icons.local_florist_rounded), findsOneWidget);
    expect(find.byIcon(Icons.flutter_dash_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('feeding nods down and play hops up before a fresh petting reaction', (tester) async {
    Widget scene(String action, int reaction) => MaterialApp(
      home: Scaffold(body: PetScene(kind: 'bunny', name: 'Друг', grown: true,
        hat: true, bow: true, outfit: 'mint', activity: action, reaction: reaction)),
    );
    final motion = find.byKey(const ValueKey('pet-motion'));
    double vertical() => tester.widget<Transform>(motion).transform.storage[13];

    await tester.pumpWidget(scene('stroke', 0));
    await tester.pumpWidget(scene('feed', 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 230));
    expect(vertical(), greaterThan(4));
    expect(find.byKey(const ValueKey('pet-feedback-feed')), findsOneWidget);

    await tester.pumpWidget(scene('play', 2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 230));
    expect(vertical(), lessThan(0));
    expect(find.byKey(const ValueKey('pet-feedback-play')), findsOneWidget);

    await tester.tap(find.byType(PetScene));
    await tester.pump();
    expect(find.byKey(const ValueKey('pet-feedback-stroke')), findsOneWidget);
    expect(find.byKey(const ValueKey('pet-feedback-play')), findsNothing);
  });

  testWidgets('trick buttons show a hop, a bow and a turn', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: PetScene(kind: 'cat', name: 'Друг', grown: true,
        hat: true, bow: true, outfit: 'coral', showTricks: true)),
    ));
    final motion = find.byKey(const ValueKey('pet-motion'));
    final profile = find.byKey(const ValueKey('pet-motion-profile'));
    double vertical() => tester.widget<Transform>(motion).transform.storage[13];

    Future<void> trick(String name) async {
      await tester.tap(find.byKey(ValueKey('pet-trick-$name')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(ValueKey('pet-feedback-$name')), findsOneWidget);
    }

    await trick('hop');
    expect(vertical(), lessThan(0));
    await trick('bow');
    expect(vertical(), greaterThan(4));
    await trick('turn');
    final turn = tester.widget<Transform>(profile).transform.storage;
    expect(turn[0].abs(), lessThan(turn[5]));
    expect(tester.takeException(), isNull);
  });

  testWidgets('all tricks run in order and a new command interrupts the show', (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!,
      ),
      home: const Scaffold(body: PetScene(kind: 'dog', name: 'Друг', grown: true,
        hat: false, bow: false, outfit: 'none', showTricks: true)),
    ));
    final show = find.byKey(const ValueKey('pet-trick-show'));
    Finder feedback(String action) => find.byKey(ValueKey('pet-feedback-$action'));
    Future<void> nextTrick() async {
      await tester.pump(const Duration(milliseconds: 875));
      await tester.pump();
    }

    await tester.tap(show);
    await tester.pump();
    expect(feedback('hop'), findsOneWidget);
    await nextTrick();
    expect(feedback('bow'), findsOneWidget);
    await nextTrick();
    expect(feedback('turn'), findsOneWidget);
    await nextTrick();
    expect(feedback('turn'), findsNothing);

    await tester.tap(show);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pet-trick-turn')));
    await tester.pump();
    expect(feedback('turn'), findsOneWidget);
    await nextTrick();
    expect(feedback('bow'), findsNothing);
    expect(feedback('turn'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pet assets and wardrobe render with reduced motion and shop decor', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final key=GlobalKey();
    for(final kind in ['dog','cat','bunny','capybara']) {
      await tester.pumpWidget(MaterialApp(builder:(context,child)=>MediaQuery(
        data:MediaQuery.of(context).copyWith(disableAnimations:true),child:child!),
        home:RepaintBoundary(key:key,child:Scaffold(backgroundColor:const Color(0xFFFBF6EE),
          body:Padding(padding:const EdgeInsets.all(16),child:Column(children:[
            PetScene(kind:kind,name:'Дружок',grown:true,hat:true,bow:true,outfit:'mint'),
            const SizedBox(height:16),
            const ShopScene(balloons:true,flowers:true,awning:true),
          ]))))));
      await tester.runAsync(() => precacheImage(AssetImage('assets/pets/$kind.webp'),tester.element(find.byType(PetScene))));
      await tester.pumpAndSettle();
      expect(tester.takeException(),isNull);
      await tester.tap(find.byType(PetScene));
      await tester.pumpAndSettle();
      expect(tester.takeException(),isNull);
      final boundary=key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image=await boundary.toImage(pixelRatio:1);
        final bytes=await image.toByteData(format:ui.ImageByteFormat.png);
        await Directory('build/previews').create(recursive:true);
        await File('build/previews/$kind.png').writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
  testWidgets('the paw shadow stays on the floor and fades when the pet jumps',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: PetScene(kind: 'capybara', name: 'Капі', grown: true,
        hat: false, bow: false, outfit: 'raincoat', showTricks: true),
    )));
    const shadowKey = ValueKey('pet-floor-contact');
    final shadow = find.byKey(shadowKey);
    final before = tester.getCenter(shadow);
    expect(tester.widget<PetFloorContact>(shadow).airborne, 0);
    await tester.tap(find.byKey(const ValueKey('pet-trick-hop')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getCenter(shadow), before);
    expect(tester.widget<PetFloorContact>(shadow).airborne, greaterThan(.5));
    final motion = tester.widget<Transform>(find.byKey(const ValueKey('pet-motion')));
    expect(motion.transform.storage[13], lessThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('all five wardrobe sets render on each pet', (tester) async {
    final key = GlobalKey();
    const pets = ['dog', 'cat', 'bunny', 'capybara'];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
      child: RepaintBoundary(key: key, child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (_, look) in petLookPresets)
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (final pet in pets)
                SizedBox.square(dimension: 119, child: PetPortrait(
                  kind: pet, outfit: look.$1.name,
                  headwear: look.$2, neckwear: look.$3,
                )),
            ]),
        ],
      )),
    ))));
    final context = key.currentContext!;
    await tester.runAsync(() async {
      for (final pet in pets) {
        await precacheImage(AssetImage('assets/pets/$pet.webp'), context);
      }
    });
    await tester.pumpAndSettle();
    expect(find.byType(PetPortrait), findsNWidgets(pets.length * petLookPresets.length));
    expect(tester.takeException(), isNull);
    final boundary = context.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory('build/previews').create(recursive: true);
        await File('build/previews/pet-wardrobe.png').writeAsBytes(bytes!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  });

}
