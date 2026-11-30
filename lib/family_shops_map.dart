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
    this.openCityListings,
    this.accountId,
    this.loadSettlements = SettlementIndex.load,
    this.showTiles = true,
  });

  final FamilyShopsRepository repository;
  final Widget Function(Listing) listingBuilder;
  final void Function(String city)? openCityListings;
  final String? accountId;
  final Future<SettlementIndex> Function() loadSettlements;
  final bool showTiles;

  @override
  State<FamilyShopsMapScreen> createState() => _FamilyShopsMapScreenState();
}

class _FamilyShopsMapScreenState extends State<FamilyShopsMapScreen> {
  final search = TextEditingController();
  final map = MapController();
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
  int generation = 0, offset = 0, tileAttempt = 0;
  int? selectedCity;
  bool loading = true, loadingMore = false, more = false, failedAppend = false;
  bool listOnly = false;
  bool tileError = false, tileErrorQueued = false, mapReady = false;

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

  void applySearch(
      {bool dismissKeyboard = false,
      bool? showList,
      bool rememberCity = true}) {
    searchTimer?.cancel();
    searchTimer = null;
    if (dismissKeyboard) focus.unfocus();
    final term = search.text.trim();
    final place = index?.resolve(term);
    if (rememberCity && place != null) updateRecentCities(term);
    if (term == activeTerm && selectedCity == null && error == null) return;
    scrollToTop();
    setState(() {
      listOnly = showList ?? term.isNotEmpty;
      if (listOnly) mapReady = false;
    });
    load();
    if (mapReady) {
      if (place == null) {
        showUkraine();
      } else {
        map.move(place.point, 9);
      }
    }
  }

  void resetSearch() {
    search.clear();
    applySearch(dismissKeyboard: true);
    setState(() {
      listOnly = false;
      selectedCity = null;
    });
    showUkraine();
  }

  void switchView(bool showList) {
    if (searchTimer?.isActive ?? false) {
      applySearch(dismissKeyboard: true, showList: showList);
    }
    focus.unfocus();
    scrollToTop();
    setState(() {
      listOnly = showList;
      if (listOnly) mapReady = false;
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
    map.dispose();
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
        selectedCity = null;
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
    updateRecentCities(city.label);
    focus.unfocus();
    scrollToTop();
    setState(() {
      selectedCity = city.place.id;
      listOnly = true;
      mapReady = false;
    });
  }

  void showUkraine() {
    if (mapReady) {
      map.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds(const LatLng(44, 22), const LatLng(52.5, 40.5)),
          padding: const EdgeInsets.all(12),
        ),
      );
    }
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
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cities =
        index == null ? <ShopCity>[] : groupShopsByCity(items, index!);
    ShopCity? selected;
    for (final city in cities) {
      if (city.place.id == selectedCity) selected = city;
    }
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
    final visible = selected?.shops.values.toList() ?? items;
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
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Мапа')),
                        ButtonSegment(value: true, label: Text('Список')),
                      ],
                      selected: {listOnly},
                      onSelectionChanged: (value) => switchView(value.single),
                    ),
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
                      height: (MediaQuery.sizeOf(context).height * .48)
                          .clamp(280.0, 520.0)
                          .toDouble(),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: FlutterMap(
                          mapController: map,
                          options: MapOptions(
                            initialCenter:
                                centre?.point ?? const LatLng(48.5, 31.2),
                            initialZoom: centre == null ? 5 : 9,
                            initialCameraFit: centre == null
                                ? CameraFit.bounds(
                                    bounds: LatLngBounds(
                                      const LatLng(44, 22),
                                      const LatLng(52.5, 40.5),
                                    ),
                                    padding: const EdgeInsets.all(12),
                                  )
                                : null,
                            minZoom: 4,
                            maxZoom: 12,
                            onMapReady: () => mapReady = true,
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
                                          color: selectedCity == city.place.id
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
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: resetSearch,
                        icon: const Icon(Icons.public),
                        label: const Text('Уся Україна'),
                      ),
                    ),
                  if (!listOnly)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        'Позначки в центрі міста чи села · GeoNames, CC BY 4.0',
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
                      onPressed: () => setState(() => selectedCity = null),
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
                  if (!loading && error == null && items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        activeTerm.isEmpty
                            ? 'Крамничок з опублікованими іграшками поки немає.'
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
