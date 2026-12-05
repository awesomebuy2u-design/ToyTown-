import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:toytown/app_version.dart';
import 'package:toytown/listing.dart';
import 'package:toytown/main.dart';
import 'package:toytown/shop_shelves.dart';
import 'package:toytown/toytown_world.dart';

Listing toy(String id, String title) =>
    Listing.fromMap({'id': id, 'title': title, 'status': 'approved'});
final inventory = [
  toy('A', 'Ведмедик'),
  toy('B', 'Машинка'),
  toy('C', 'Ракета'),
];

class Shelves extends ShopShelvesRepository {
  Shelves({this.accountId = 'parent-a'});
  @override
  final String accountId;
  final saved = <String, ShopShelfLayout>{};
  List<Listing>? inventoryOverride;
  bool failSave = false;
  bool failLoad = false;
  Completer<void>? saveGate;
  @override
  Future<List<Listing>> toys(String familyId) async {
    if (failLoad) throw StateError('offline');
    return familyId == 'f' ? List.of(inventoryOverride ?? inventory) : [toy('G', 'Кубики')];
  }

  @override
  Future<ShopShelfLayout> load(String familyId) async =>
      saved[familyId] ?? const ShopShelfLayout();
  @override
  Future<void> save(String familyId, ShopShelfLayout layout) async {
    if (saveGate != null) await saveGate!.future;
    if (failSave) throw StateError('offline');
    saved[familyId] = ShopShelfLayout.fromMap(layout.toMap());
  }

  @override
  Future<String> photo(String path) async => throw StateError('offline');
}

Widget screen(
  Shelves repository, {
  String family = 'f',
  int refreshVersion = 0,
  Future<void> Function(Listing)? onOpen,
}) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: OwnShopShelves(
        repository: repository,
        familyId: family,
        refreshVersion: refreshVersion,
        onOpen: onOpen,
      ),
    ),
  ),
);

Future<void> moveBear(WidgetTester tester) async {
  final menu = find.byKey(const ValueKey('move-toy-A'));
  await tester.ensureVisible(menu);
  await tester.pumpAndSettle();
  await tester.tap(menu);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Полиця №2'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding
        .instance
        .platformDispatcher
        .accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('refresh after review shows the new status and retains the local layout', (tester) async {
    final repository = Shelves()
      ..inventoryOverride = [
        ...inventory,
        Listing.fromMap({'id': 'P', 'title': 'Потяг', 'status': 'pending'}),
      ];
    await tester.pumpWidget(screen(repository));
    await tester.pumpAndSettle();
    expect(find.text('Очікує підтвердження'), findsOneWidget);
    await moveBear(tester);
    repository.inventoryOverride = [...inventory, toy('P', 'Потяг')];
    await tester.pumpWidget(screen(repository, refreshVersion: 1));
    await tester.pumpAndSettle();
    expect(find.text('Очікує підтвердження'), findsNothing);
    expect(find.text('Потяг'), findsOneWidget);
    expect(tester.widget<ShelfCabinet>(find.byType(ShelfCabinet)).layout.placements['A'], 1);
  });

  testWidgets('refresh removes deleted toys from visible shelves', (tester) async {
    final repository = Shelves();
    await tester.pumpWidget(screen(repository));
    await tester.pumpAndSettle();
    expect(find.text('Ведмедик'), findsOneWidget);
    repository.inventoryOverride = [toy('B', 'Машинка'), toy('C', 'Ракета')];
    final refresh = find.byKey(const ValueKey('refresh-shop-shelves'));
    await tester.ensureVisible(refresh);
    await tester.pumpAndSettle();
    await tester.tap(refresh);
    await tester.pumpAndSettle();
    expect(find.text('Ведмедик'), findsNothing);
    expect(find.text('Машинка'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a shelf draft survives reopening and publishing persists the arrangement',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 1500));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = Shelves();
      await tester.pumpWidget(screen(repository));
      await tester.pumpAndSettle();
      await moveBear(tester);
      expect(
        tester
            .widget<ShelfCabinet>(find.byType(ShelfCabinet))
            .layout
            .placements['A'],
        1,
      );
      expect(repository.saved, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(screen(repository));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ShelfCabinet>(find.byType(ShelfCabinet))
            .layout
            .placements['A'],
        1,
      );
      final save = find.text('Зберегти полички');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(repository.saved['f']?.placements['A'], 1);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(screen(repository));
      await tester.pumpAndSettle();
      expect(find.textContaining('Є незбережені зміни'), findsNothing);
      expect(
        tester
            .widget<ShelfCabinet>(find.byType(ShelfCabinet))
            .layout
            .placements['A'],
        1,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'dragging moves a toy and a failed save preserves the editable draft',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 1500));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = Shelves()..failSave = true;
      await tester.pumpWidget(screen(repository));
      await tester.pumpAndSettle();
      final from = tester.getCenter(find.byKey(const ValueKey('shelf-toy-A')));
      final to = tester.getCenter(find.byKey(const ValueKey('toy-shelf-2')));
      final gesture = await tester.startGesture(from);
      await tester.pump(const Duration(milliseconds: 650));
      await gesture.moveTo(to);
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ShelfCabinet>(find.byType(ShelfCabinet))
            .layout
            .placements['A'],
        2,
      );
      await tester.ensureVisible(find.text('Зберегти полички'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Зберегти полички'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Не вдалося зберегти полички.'),
        findsOneWidget,
      );
      expect(repository.saved, isEmpty);
      repository.failSave = false;
      await tester.tap(find.text('Зберегти полички'));
      await tester.pumpAndSettle();
      expect(repository.saved['f']?.placements['A'], 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('shelf drafts are separate for accounts and families', (
    tester,
  ) async {
    await tester.pumpWidget(screen(Shelves()));
    await tester.pumpAndSettle();
    await moveBear(tester);
    await tester.pumpWidget(screen(Shelves(accountId: 'parent-b')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ShelfCabinet>(find.byType(ShelfCabinet)).layout.placements,
      isEmpty,
    );
    await tester.pumpWidget(screen(Shelves(), family: 'g'));
    await tester.pumpAndSettle();
    expect(find.text('Ведмедик'), findsNothing);
    expect(find.text('Кубики'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'own listing details expose deletion and return to the refreshed shop',
    (tester) async {
      final rows = [toy('A', 'Моя іграшка')];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MyShopScreen(
              loadListings: () async => List.of(rows),
              deleteListing: (id) async {
                rows.removeWhere((row) => row.id == id);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Переглянути оголошення'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Переглянути оголошення'));
      await tester.pumpAndSettle();
      expect(find.text('Видалити оголошення').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Видалити оголошення'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Видалити'));
      await tester.pumpAndSettle();
      expect(rows, isEmpty);
      expect(find.text('Ваша крамничка порожня'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the game shop opens own listings and messages directly and shows the version',
    (tester) async {
      var listings = 0, chats = 0, catalog = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ToyTownWorld(
            openListings: () => catalog++,
            openParent: () {},
            openMyListings: () => listings++,
            openChats: () => chats++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-family')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-my-listings')));
      await tester.tap(find.text('Повідомлення'));
      expect(listings, 1);
      expect(chats, 1);
      expect(catalog, 0);
      await tester.tap(find.text('Підготувати іграшку до оголошення'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byType(ShelfCabinet), 140);
      expect(find.byType(ShelfCabinet), findsOneWidget);
      await tester.tap(find.byTooltip('Про ToyTown'));
      await tester.pumpAndSettle();
      expect(find.textContaining(toyTownVersion), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'game meadow is reachable from the main world navigation',
    (tester) async {
      await tester.pumpWidget(MaterialApp(home: ToyTownWorld(
        openListings: () {}, openParent: () {},
      )));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('world-open-games')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('world-games-heading')), findsOneWidget);
      final mini = find.byKey(const ValueKey('game-mini'));
      await tester.scrollUntilVisible(mini, 140);
      await tester.ensureVisible(mini);
      await tester.pumpAndSettle();
      await tester.tap(mini);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('world-play-memory')), findsOneWidget);
      final stars = find.textContaining('Твої зірочки:');
      await tester.scrollUntilVisible(
        stars, 140, scrollable: find.byType(Scrollable).first,
      );
      expect(stars, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'failed inventory loading cannot overwrite a saved shelf layout',
    (tester) async {
      final repository = Shelves()..failLoad = true;
      repository.saved['f'] = const ShopShelfLayout(
        shelfCount: 2,
        placements: {'A': 1},
      );
      await tester.pumpWidget(screen(repository));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Не вдалося завантажити полички'),
        findsOneWidget,
      );
      expect(find.text('Зберегти полички'), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(repository.saved['f']?.placements['A'], 1);
    },
  );

  testWidgets('opening a toy waits for the shelf save to finish', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = Shelves()..saveGate = Completer<void>();
    var opened = 0;
    await tester.pumpWidget(
      screen(
        repository,
        onOpen: (_) async {
          opened++;
        },
      ),
    );
    await tester.pumpAndSettle();
    await moveBear(tester);
    await tester.ensureVisible(find.text('Зберегти полички'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Зберегти полички'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ShelfCabinet>(find.byType(ShelfCabinet)).onOpen,
      isNull,
    );
    repository.saveGate!.complete();
    await tester.pumpAndSettle();
    final target = find.byKey(const ValueKey('shelf-toy-A'));
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(
      tester.widget<ShelfCabinet>(find.byType(ShelfCabinet)).editable,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'shelves render varied toys and fit a narrow phone with large text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 1500));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final key = GlobalKey();
      File? previewFont;
      for (final path in [
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
        '/usr/share/fonts/truetype/liberation2/LiberationSans-Regular.ttf',
        '/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf',
      ]) {
        final candidate = File(path);
        if (candidate.existsSync()) {
          previewFont = candidate;
          break;
        }
      }
      if (previewFont != null)
        await tester.runAsync(() async {
          final loader = FontLoader('ShelfPreview')
            ..addFont(
              Future.value(
                ByteData.sublistView(previewFont!.readAsBytesSync()),
              ),
            );
          await loader.load();
        });
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            fontFamily: previewFont == null ? null : 'ShelfPreview',
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: RepaintBoundary(
                key: key,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: ShelfCabinet(items: inventory),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('toy-shelf-2')), findsOneWidget);
      expect(find.text('Ведмедик'), findsOneWidget);
      expect(find.text('Машинка'), findsOneWidget);
      expect(find.text('Ракета'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final rendered = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await rendered.toByteData(format: ui.ImageByteFormat.png);
        await Directory('build/previews').create(recursive: true);
        await File(
          'build/previews/shop-shelves.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        rendered.dispose();
      });
    },
  );
}
