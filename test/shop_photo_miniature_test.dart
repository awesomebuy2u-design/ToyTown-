import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toytown/shop_photo_miniature.dart';

void main() {
  const placeholder = ValueKey('shop-miniature-placeholder');
  const photo = ValueKey('shop-miniature-photo');

  testWidgets(
    'shelf miniature uses the current signed photo and remains tappable',
    (tester) async {
      final requests = <String>[];
      final first = Completer<String>();
      final second = Completer<String>();
      var opened = 0;

      Future<String> load(String path) {
        requests.add(path);
        return path == 'family/first.jpg' ? first.future : second.future;
      }

      Widget shelf(String? path) => MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 41,
                  height: 41,
                  child: FittedBox(
                    child: ShopPhotoMiniature(
                      title: 'Машинка',
                      path: path,
                      loadPhoto: load,
                      onOpen: () => opened++,
                    ),
                  ),
                ),
              ),
            ),
          );

      await tester.pumpWidget(shelf('family/first.jpg'));
      expect(find.byKey(placeholder), findsOneWidget);
      expect(requests, ['family/first.jpg']);
      first.complete('https://example.invalid/first.jpg?signature=test');
      await tester.pumpAndSettle();
      expect(find.byKey(photo), findsOneWidget);
      final old = tester.widget<Image>(find.byKey(photo));
      final provider = (old.image as ResizeImage).imageProvider as NetworkImage;
      expect(provider.url, 'https://example.invalid/first.jpg?signature=test');

      await tester.pumpWidget(shelf('family/first.jpg'));
      expect(requests, ['family/first.jpg']);
      await tester.pumpWidget(shelf('family/second.jpg'));
      expect(find.byKey(photo), findsNothing);
      expect(find.byKey(placeholder), findsOneWidget);
      second.completeError(StateError('Unable to sign'));
      await tester.pumpAndSettle();
      expect(requests, ['family/first.jpg', 'family/second.jpg']);
      expect(find.byKey(placeholder), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byType(ShopPhotoMiniature));
      await tester.pumpAndSettle();
      expect(opened, 1);
      await tester.pumpWidget(shelf(null));
      expect(find.byKey(photo), findsNothing);
      expect(requests, hasLength(2));
    },
  );

  testWidgets(
    'reduced motion keeps the frame still and keeps the accessible open action',
    (tester) async {
      final semantics = tester.ensureSemantics();
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: ShopPhotoMiniature(
                title: 'Лисичка',
                path: null,
                loadPhoto: (_) =>
                    throw StateError('No signing on missing photo'),
                onOpen: () => opened++,
              ),
            ),
          ),
        ),
      );
      final target = find.bySemanticsLabel('Відкрити іграшку: Лисичка');
      expect(target, findsOneWidget);
      final animation = tester.widget<TweenAnimationBuilder<double>>(
        find.byType(TweenAnimationBuilder<double>),
      );
      expect(animation.duration, Duration.zero);
      expect(animation.tween.end, 0);
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(opened, 1);
      semantics.dispose();
    },
  );
}
