import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'family_shops.dart';
import 'listing.dart';
import 'settlements.dart';

class FamilyShopsMapScreen extends StatefulWidget {
  const FamilyShopsMapScreen({
    super.key,
    required this.repository,
    required this.listingBuilder,
    this.detailsBuilder,
    this.openCityListings,
    this.accountId,
    this.loadSettlements = SettlementIndex.load,
    this.showTiles = true,
  });

  final FamilyShopsRepository repository;
  final Widget Function(Listing) listingBuilder;
  final Widget Function(Listing)? detailsBuilder;
  final void Function(String city)? openCityListings;
  final String? accountId;
  final Future<SettlementIndex> Function() loadSettlements;
  final bool showTiles;

  @override
  State<FamilyShopsMapScreen> createState() => _FamilyShopsMapScreenState();
}

class _FamilyShopsMapScreenState extends State<FamilyShopsMapScreen> {
  final search = TextEditingController();
  final scroll = ScrollController();
  final focus = FocusNode();
  Timer? searchTimer;
  final preferences = SharedPreferencesAsync();
  late Future<void> recentChanges;
  List<String> recentCities = const [];
  String get recentKey => 'map_recent_cities_${widget.accountId ?? ''}';
  SettlementIndex? index;
  List<PublicFamilyShop> items = [];
  String activeTerm = '';
  String? error;
  int generation = 0, offset = 0, tileAttempt = 0, mapReset = 0;
  ({Settlement place, String label})? selectedCity;
  ({LatLng centre, double zoom})? viewport;
  static const _countryCentre = LatLng(48.5, 31.2);
  static const _minZoom = 4.0, _maxZoom = 12.0;
  bool loading = true, loadingMore = false, more = false, failedAppend = false;
  bool listOnly = false;
  bool tileError = false, tileErrorQueued = false;

  @override
  void initState() {
    super.initState();
    focus.addListener(updateSuggestions);
    recentChanges = restoreRecentCities();
    loadIndex();
    load();
  }

  Future<void> restoreRecentCities() async {
    try {
      recentCities = await preferences.getStringList(recentKey) ?? const [];
      if (mounted) setState(() {});
    } catch (_) {
      // Searching remains available if device preferences cannot be read.
    }
  }

  void updateRecentCities(String? city) {
    final key = recentKey;
    recentChanges = recentChanges.then((_) async {
      final updated = city == null
          ? <String>[]
          : [
              city,
              for (final previous in recentCities)
                if (normalizeSettlement(previous) != normalizeSettlement(city))
                  previous,
            ].take(3).toList();
      recentCities = updated;
      if (mounted) setState(() {});
      try {
        if (updated.isEmpty) {
          await preferences.remove(key);
        } else {
          await preferences.setStringList(key, updated);
        }
      } catch (_) {
        // Keep the current session usable even if the history cannot be saved.
      }
    });
  }

  void searchForCity(String name) {
    search.text = name;
    updateRecentCities(name);
    applySearch(dismissKeyboard: true, rememberCity: false);
  }

  Future<void> loadIndex() async {
    try {
      final places = await widget.loadSettlements();
      if (mounted) setState(() => index = places);
    } catch (_) {
      // The storefront search still works when the offline index is unavailable.
    }
  }

  void updateSuggestions() => setState(() {});

  void scrollToTop() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void editQuery(String _) {
    searchTimer?.cancel();
    updateSuggestions();
    scrollToTop();
    searchTimer = Timer(const Duration(milliseconds: 350), applySearch);
  }

  void applySearch({
    bool dismissKeyboard = false,
    bool? showList,
    bool rememberCity = true,
  }) {
    searchTimer?.cancel();
    searchTimer = null;
    if (dismissKeyboard) focus.unfocus();
    final term = search.text.trim();
    final place = index?.resolve(term);
    if (rememberCity && place != null) updateRecentCities(term);
    if (term == activeTerm && selectedCity == null && error == null) return;
    scrollToTop();
    viewport = null;
    setState(() {
      listOnly = showList ?? term.isNotEmpty;
      selectedCity = null;
    });
    load();
  }

  void resetSearch() {
    search.clear();
    viewport = null;
    applySearch(dismissKeyboard: true);
    setState(() {
      listOnly = false;
      selectedCity = null;
      mapReset++;
    });
  }

  void switchView(bool showList) {
    if (searchTimer?.isActive ?? false) {
      applySearch(dismissKeyboard: true, showList: showList);
    }
    focus.unfocus();
    scrollToTop();
    setState(() {
      listOnly = showList;
    });
  }

  @override
  void dispose() {
    generation++;
    searchTimer?.cancel();
    focus.removeListener(updateSuggestions);
    focus.dispose();
    scroll.dispose();
    search.dispose();
    super.dispose();
  }

  Future<void> load({bool append = false, bool refresh = false}) async {
    if (append && (loading || loadingMore || !more)) return;
    final ticket = append ? generation : ++generation;
    if (!append) {
      if (!refresh) activeTerm = search.text.trim();
      offset = 0;
    }
    setState(() {
      error = null;
      failedAppend = append;
      if (append) {
        loadingMore = true;
      } else {
        loading = true;
        loadingMore = false;
        more = false;
        items = [];
      }
    });
    try {
      final rows = await widget.repository.browse(activeTerm, offset);
      if (!mounted || ticket != generation) return;
      setState(() {
        items = {
          for (final shop in [...items, ...rows]) shop.id: shop,
        }.values.toList();
        offset += rows.length;
        more = rows.length == FamilyShopsRepository.pageSize;
      });
    } catch (_) {
      if (mounted && ticket == generation) {
        setState(
          () => error =
              'Не вдалося завантажити крамнички. Перевірте інтернет і спробуйте ще раз.',
        );
      }
    } finally {
      if (mounted && ticket == generation) {
        setState(() {
          loading = false;
          loadingMore = false;
        });
      }
    }
  }

  void selectCity(ShopCity city) {
    search.text = city.label;
    searchTimer?.cancel();
    searchTimer = null;
    updateRecentCities(city.label);
    viewport = (centre: city.place.point, zoom: 9);
    focus.unfocus();
    scrollToTop();
    setState(() {
      selectedCity = (place: city.place, label: city.label);
      listOnly = true;
    });
    load();
  }

  void tilesFailed() {
    if (!mounted || tileError || tileErrorQueued) return;
    tileErrorQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      tileErrorQueued = false;
      if (mounted) setState(() => tileError = true);
    });
  }

  void visit(PublicFamilyShop shop) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FamilyShopScreen(
            shop: shop,
            repository: widget.repository,
            listingBuilder: widget.listingBuilder,
            detailsBuilder: widget.detailsBuilder,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cities =
        index == null ? <ShopCity>[] : groupShopsByCity(items, index!);
    final selected = selectedCity;
    final term = normalizeSettlement(search.text);
    final suggestions = focus.hasFocus
        ? (index?.suggest(search.text, limit: 5) ?? []).where(
            (name) => normalizeSettlement(name) != term,
          )
        : const <String>[];
    final queryPlace = index?.resolve(activeTerm);
    final centre = selected?.place ?? queryPlace;
    final cityLabel =
        selected?.label ?? (queryPlace == null ? null : activeTerm);
    final visible = selected == null
        ? items
        : [
            for (final city in cities)
              if (city.place.id == selected.place.id) ...city.shops.values
          ];
    final located = {for (final city in cities) ...city.shops.keys};
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              key: const ValueKey('map-search'),
              controller: search,
              focusNode: focus,
              maxLength: 100,
              textInputAction: TextInputAction.search,
              onChanged: editQuery,
              onSubmitted: (_) => applySearch(dismissKeyboard: true),
              decoration: InputDecoration(
                labelText: 'Місто, село або крамничка',
                isDense: true,
                filled: true,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.search),
                counterText: '',
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Очистити пошук',
                        onPressed: resetSearch,
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    label: Text('Мапа'),
                    icon: Icon(Icons.map_outlined),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text('Список'),
                    icon: Icon(Icons.view_list_outlined),
                  ),
                ],
                showSelectedIcon: false,
                selected: {listOnly},
                onSelectionChanged: (value) => switchView(value.single),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => load(refresh: true),
              child: ListView(
                key: const ValueKey('map-shop-list'),
                controller: scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                children: [
                  if (search.text.trim().isEmpty &&
                      recentCities.isNotEmpty) ...[
                    Row(
                      children: [
                        const Expanded(child: Text('Нещодавні міста')),
                        IconButton(
                          tooltip: 'Очистити історію міст',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => updateRecentCities(null),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final name in recentCities)
                          ActionChip(
                            key: ValueKey('recent-city-$name'),
                            label: Text(name),
                            onPressed: () => searchForCity(name),
                          ),
                      ],
                    ),
                  ],
                  if (suggestions.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final name in suggestions)
                          ActionChip(
                            label: Text(name),
                            onPressed: () => searchForCity(name),
                          ),
                      ],
                    ),
                  if (cityLabel != null && widget.openCityListings != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          focus.unfocus();
                          widget.openCityListings!(cityLabel);
                        },
                        icon: const Icon(Icons.toys_outlined),
                        label: Text('Іграшки · $cityLabel'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  if (!listOnly)
                    SizedBox(
                      key: const ValueKey('map-canvas'),
                      height: (MediaQuery.sizeOf(context).height * .48)
                          .clamp(280.0, 520.0)
                          .toDouble(),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: FlutterMap(
                          key: ValueKey((centre?.id, mapReset)),
                          options: MapOptions(
                            initialCenter: viewport?.centre ??
                                centre?.point ??
                                _countryCentre,
                            initialZoom:
                                viewport?.zoom ?? (centre == null ? 5 : 9),
                            initialCameraFit: centre == null && viewport == null
                                ? CameraFit.bounds(
                                    bounds: LatLngBounds(
                                      const LatLng(44, 22),
                                      const LatLng(52.5, 40.5),
                                    ),
                                    padding: const EdgeInsets.all(12),
                                  )
                                : null,
                            minZoom: _minZoom,
                            maxZoom: _maxZoom,
                            interactionOptions: const InteractionOptions(
                              flags:
                                  InteractiveFlag.all & ~InteractiveFlag.rotate,
                            ),
                            onPositionChanged: (camera, _) => viewport = (
                              centre: camera.center,
                              zoom: camera.zoom,
                            ),
                          ),
                          children: [
                            if (widget.showTiles)
                              TileLayer(
                                key: ValueKey('map-tiles-$tileAttempt'),
                                urlTemplate:
                                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'ua.toytown.app',
                                errorTileCallback: (_, __, ___) =>
                                    tilesFailed(),
                              ),
                            MarkerLayer(
                              markers: [
                                for (final city in cities)
                                  Marker(
                                    point: city.place.point,
                                    width: 52,
                                    height: 52,
                                    child: Semantics(
                                      button: true,
                                      label:
                                          '${city.label}: крамничок ${city.shops.length}',
                                      child: Tooltip(
                                        message:
                                            '${city.label} · ${city.shops.length}',
                                        child: Material(
                                          color: selected?.place.id ==
                                                  city.place.id
                                              ? const Color(0xFF286F61)
                                              : const Color(0xFF6C63D9),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            key: ValueKey(
                                              'map-city-${city.place.id}',
                                            ),
                                            onTap: () => selectCity(city),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                const Icon(
                                                  Icons.storefront_rounded,
                                                  color: Colors.white,
                                                  size: 24,
                                                ),
                                                Text(
                                                  '${city.shops.length}',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Builder(
                              builder: (context) {
                                final controller = MapController.of(context);
                                void zoomBy(double step) {
                                  final camera = controller.camera;
                                  controller.move(
                                    camera.center,
                                    (camera.zoom + step).clamp(
                                      _minZoom,
                                      _maxZoom,
                                    ),
                                  );
                                }

                                return Align(
                                  alignment: Alignment.topRight,
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Material(
                                      elevation: 2,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: 'Збільшити мапу',
                                            icon: const Icon(Icons.add),
                                            onPressed: () => zoomBy(1),
                                          ),
                                          IconButton(
                                            tooltip: 'Зменшити мапу',
                                            icon: const Icon(Icons.remove),
                                            onPressed: () => zoomBy(-1),
                                          ),
                                          IconButton(
                                            tooltip: 'Уся Україна',
                                            icon: const Icon(Icons.public),
                                            onPressed: resetSearch,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                            const RichAttributionWidget(
                              attributions: [
                                TextSourceAttribution(
                                  'OpenStreetMap contributors',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (!listOnly)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        'Торкніться позначки, щоб відкрити крамнички.\nЛише центри населених пунктів · GeoNames, CC BY 4.0',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  if (!listOnly && tileError) ...[
                    const Text(
                      'Фон мапи недоступний. Крамнички можна переглянути списком.',
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        tileError = false;
                        tileAttempt++;
                      }),
                      child: const Text('Завантажити мапу знову'),
                    ),
                  ],
                  if (loading)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (error != null) ...[
                    Text(error!),
                    TextButton(
                      onPressed: () =>
                          load(append: failedAppend, refresh: true),
                      child: const Text('Повторити'),
                    ),
                  ],
                  if (!loading && !listOnly && cities.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final city in cities)
                          ActionChip(
                            key: ValueKey('map-city-choice-${city.place.id}'),
                            label: Text('${city.label} · ${city.shops.length}'),
                            onPressed: () => selectCity(city),
                          ),
                      ],
                    ),
                  if (!loading && !listOnly && located.length < items.length)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text('Крамнички без позначки є у списку.'),
                    ),
                  if (selected != null)
                    TextButton.icon(
                      onPressed: resetSearch,
                      icon: const Icon(Icons.close),
                      label: Text('Скинути фільтр «${selected.label}»'),
                    ),
                  if (!loading && visible.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        selected != null
                            ? 'Крамнички: ${selected.label}'
                            : activeTerm.isEmpty
                                ? 'Крамнички родин'
                                : 'Результати для «$activeTerm»',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  if (!loading && error == null && visible.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        activeTerm.isEmpty
                            ? 'Крамничок з опублікованими іграшками поки немає.'
                            : more
                                ? 'На цій сторінці крамничок немає. Перегляньте наступну.'
                                : 'Крамничок за запитом «$activeTerm» не знайдено. Спробуйте іншу назву.',
                      ),
                    ),
                  for (final shop in visible)
                    Card(
                      margin: const EdgeInsets.only(bottom: 4),
                      child: ListTile(
                        key: ValueKey('map-visit-shop-${shop.id}'),
                        onTap: () => visit(shop),
                        leading: const Icon(Icons.storefront_outlined),
                        title: Text(shop.name),
                        subtitle: Text(
                          '${shop.cityLabel} · Іграшок: ${shop.listingCount}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                  if (loadingMore)
                    const Center(child: CircularProgressIndicator()),
                  if (!loading && !loadingMore && more)
                    TextButton(
                      key: const ValueKey('map-more-shops'),
                      onPressed: () => load(append: true),
                      child: const Text('Ще крамнички'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
