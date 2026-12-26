import 'dart:convert';
import 'dart:async';
import 'world_art.dart';
import 'pet_wardrobe.dart';
import 'daily_pet_tasks.dart';
import 'pet_memory_game.dart';
import 'toy_sort_game.dart';
import 'find_and_tidy_game.dart';
import 'town_village.dart';
import 'town_home_design.dart';
import 'town_section_colors.dart';
import 'parent_inbox.dart';
import 'shop_shelves.dart';
import 'shelf_listing_menu.dart';
import 'shop_adventure.dart';
import 'shop_exhibition.dart';
import 'listing.dart';
import 'listing_draft_submission.dart';
import 'app_version.dart';
import 'playroom.dart';
import 'town_quests.dart';
import 'secret_garden.dart';
import 'park_lantern_game.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ToyTownWorld extends StatefulWidget {
  const ToyTownWorld({super.key, required this.openListings, required this.openParent, this.openShops,
    this.openParentForShelf, this.openMyListings, this.openPartnerStores, this.openDecorPacks, this.openExchanges, this.openWorkshop, this.openToyIdea, this.openChildListing, this.openReview, this.openAgreements, this.openChats, this.openOwnListing, this.addShelfToy, this.publishShelfLabels, this.client});
  final SupabaseClient? client;
  final VoidCallback openListings;
  final VoidCallback openParent;
  final VoidCallback? openShops, openExchanges, openPartnerStores;
  final ValueChanged<Widget>? openDecorPacks;
  final VoidCallback? openMyListings, openChats, openWorkshop, openAgreements;
  final Future<void> Function()? openToyIdea, openReview, openParentForShelf;
  final Future<SavedChildDraft?> Function()? openChildListing;
  final Future<void> Function(Listing)? openOwnListing;
  final Future<void> Function(int, {String? label, ShelfListingDeal? deal})? addShelfToy;
  final Future<void> Function(String family, List<String> labels)? publishShelfLabels;

  @override
  State<ToyTownWorld> createState() => _ToyTownWorldState();
}

class _ToyTownWorldState extends State<ToyTownWorld> with WidgetsBindingObserver {
  static const int decorationPrice = 5;
  static const progressKey = 'toytown.world.progress';
  static const ownerKey = 'toytown.world.legacyFamily';
  static const petRoomKey = 'toytown.world.petRoom';
  final storage = SharedPreferencesAsync();
  late final quests = TownQuestProgress(storage);
  final worldScroll = ScrollController(keepScrollOffset: false);
  StreamSubscription<AuthState>? authSubscription;
  bool ready = false, saving = false, canCare = true, cloudStored = false;
  String? error, familyId, accountId;
  Map<String, dynamic>? legacyProgress;
  int generation = 0;
  int tab = 0, stars = 0, careCount = 0;
  int? lastCareDay;
  bool decorated = false, flowers = false, awning = false;
  String _basePetKind = 'dog', petName = 'Дружок', petOutfit = 'none';
  String? _localCapybaraFamily;
  bool _localCapybara = false;
  static const _capybara = 'capybara';
  String get petKind => _localCapybara && _localCapybaraFamily == familyId
      ? _capybara : _basePetKind;
  static String _capybaraKey(String? user, String? family) =>
      'toytown.pet.capybara.v1.${user ?? 'guest'}.${family ?? 'device'}';
  bool petHat = false, petBow = false;
  Map<String, PetLook> deviceLooks = {};
  Map<String, Map<int, PetLook>> savedLooks = {};
  static const savedLookSlots = 4;
  static const petKinds = ['dog', 'cat', 'bunny', _capybara];
  static String savedLooksKey(String? user) => 'toytown.wardrobe.saved.v1.${user ?? "guest"}';

  static String wardrobeKey(String? user) => 'toytown.wardrobe.v2.${user ?? "guest"}';
  PetLook get legacyLook => (
    PetGarment.values.asNameMap()[petOutfit] ?? PetGarment.none,
    petHat ? PetHeadwear.bucket : PetHeadwear.none,
    petBow ? PetNeckwear.bow : PetNeckwear.none,
  );
  PetLook get look => deviceLooks[petKind] ?? legacyLook;
  Map<String, bool> dailyTasks = {};
  int? guestTaskDay;
  String shopTheme = 'mint', shopFront = 'classic', lastActivity = 'stroke';
  bool gameOpen = false;
  int reaction = 0;
  int shelfRefresh = 0;
  PetRoom petRoom = PetRoom.garden;
  bool roomReady = false;

  bool get online => widget.client?.auth.currentUser != null;
  Map<String, bool> get visibleDailyTasks =>
      online || guestTaskDay == today ? dailyTasks : const {};
  static const _dailyPetActions = ['feed', 'play', 'brush'];

  int get today {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(1970)).inDays;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    accountId = widget.client?.auth.currentUser?.id;
    authSubscription = widget.client?.auth.onAuthStateChange.listen((state) {
      final next = state.session?.user.id;
      if (next != accountId) {
        accountId = next;
        loadProgress();
      }
    }, onError: (Object _) {
      if (mounted) setState(() => error = 'Перевірте з’єднання та оновіть прогрес.');
    });
    loadProgress();
    loadPetRoom();
    quests.addListener(refreshQuestReward);
    quests.restore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    authSubscription?.cancel();
    worldScroll.dispose();
    quests.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !saving && !gameOpen) loadProgress();
  }

  Future<void> loadPetRoom() async {
    try {
      final saved = await storage.getString(petRoomKey);
      if (mounted) setState(() => petRoom = PetRoom.values.asNameMap()[saved] ?? PetRoom.garden);
    } catch (_) {
      // The garden remains available if the local preference cannot be read.
    } finally {
      if (mounted) setState(() => roomReady = true);
    }
  }

  Future<void> changePetRoom(PetRoom room) async {
    if (!roomReady || room == petRoom) return;
    setState(() => petRoom = room);
    try {
      await storage.setString(petRoomKey, room.name);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не вдалося зберегти оформлення на пристрої.')),
      );
    }
  }

  void applyProgress(Map<String, dynamic> data) {
    guestTaskDay = data['guestTaskDay'] as int?;
    if (data['dailyTasks'] is Map) {
      dailyTasks = Map<String, bool>.from(data['dailyTasks'] as Map);
    }
    if (data['shopFront'] is String) shopFront = data['shopFront'] as String;
    if (data['shopTheme'] is String) shopTheme = data['shopTheme'] as String;
    stars = (data['stars'] as num?)?.toInt() ?? 0;
    careCount = (data['careCount'] as num?)?.toInt() ?? 0;
    lastCareDay = (data['lastCareDay'] as num?)?.toInt();
    decorated = data['decorated'] == true;
    flowers = data['flowers'] == true; awning = data['awning'] == true;
    final kind = data['petKind'];
    _basePetKind = kind is String && petKinds.contains(kind) ? kind : 'dog';
    petName = data['petName'] as String? ?? 'Дружок';
    petHat = data['petHat'] == true; petBow = data['petBow'] == true;
    petOutfit = data['petOutfit'] as String? ?? 'none';
    familyId = data['familyId'] as String?;
    cloudStored = data['stored'] == true;
    canCare = online ? data['canCare'] == true : (lastCareDay ?? -1) < today;
  }

  bool current(int ticket, String? user) => mounted && ticket == generation && user == widget.client?.auth.currentUser?.id;

  Future<String> guestKey() async => await storage.getString(ownerKey) == null ? progressKey : '$progressKey.guest';

  Future<void> loadProgress() async {
    final ticket = ++generation;
    final user = widget.client?.auth.currentUser?.id;
    setState(() {
      ready = false; saving = false; error = null; legacyProgress = null;
      deviceLooks = {};
      savedLooks = {};
      stars = 0; careCount = 0; lastCareDay = null; decorated = false;
      familyId = null; cloudStored = false;
      dailyTasks = {}; guestTaskDay = null; shopTheme = 'mint'; shopFront = 'classic'; lastActivity = 'stroke'; reaction = 0;
      flowers = false; awning = false; _basePetKind = 'dog';
      _localCapybara = false; _localCapybaraFamily = null; petName = 'Дружок'; petHat = false; petBow = false; petOutfit = 'none';
    });
    try {
      Map<String, dynamic> data;
      Map<String, dynamic>? local;
      if (user != null) {
        data = Map<String, dynamic>.from(await widget.client!.rpc('daily_family_world'));
        final owner = await storage.getString(ownerKey);
        if (data['stored'] != true && (owner == null || owner == data['familyId'])) {
          final raw = await storage.getString(progressKey);
          if (raw != null) {
            final parsed = Map<String, dynamic>.from(jsonDecode(raw) as Map);
            if (((parsed['careCount'] as num?)?.toInt() ?? 0) > 0) local = parsed;
          }
        }
      } else {
        final raw = await storage.getString(await guestKey());
        data = raw == null ? <String, dynamic>{} : Map<String, dynamic>.from(jsonDecode(raw) as Map);
      }
      final preferenceFamily = data['familyId'] as String?;
      var capybara = false;
      try {
        if (user == null || preferenceFamily != null) {
          capybara = await storage.getBool(_capybaraKey(user, preferenceFamily)) ?? false;
        }
      } catch (_) {
        // The server's pet and progress are still usable.
      }
      final looks = <String, PetLook>{};
      try {
        final raw = await storage.getString(wardrobeKey(user));
        final decoded = raw == null ? null : jsonDecode(raw);
        if (decoded is Map) {
          for (final kind in petKinds) {
            final saved = decodePetLook(decoded[kind]);
            if (saved != null) looks[kind] = saved;
          }
        }
      } catch (_) {
        // A broken local wardrobe does not prevent loading the family.
      }
      final favorites = <String, Map<int, PetLook>>{};
      try {
        final raw = await storage.getString(savedLooksKey(user));
        final decoded = raw == null ? null : jsonDecode(raw);
        if (decoded is Map) {
          for (final kind in petKinds) {
            final slots = decoded[kind];
            if (slots is! Map) continue;
            final valid = <int, PetLook>{};
            for (var i = 1; i <= savedLookSlots; i++) {
              final saved = decodePetLook(slots['$i']);
              if (saved != null) valid[i] = saved;
            }
            if (valid.isNotEmpty) favorites[kind] = valid;
          }
        }
      } catch (_) {
        // Saved slots can fail independently of the outfit currently worn.
      }
      if (!current(ticket, user)) return;
      setState(() {
        applyProgress(data);
        _localCapybara = capybara;
        _localCapybaraFamily = preferenceFamily;
        deviceLooks = looks;
        savedLooks = favorites;
        legacyProgress = local;
        ready = true;
      });
    } catch (_) {
      if (current(ticket, user)) setState(() => error = user == null
        ? 'Не вдалося завантажити локальний прогрес.'
        : 'Не вдалося завантажити прогрес родини. Перевірте інтернет і створіть родину в кабінеті батьків.');
    }
  }

  Future<Map<String, dynamic>?> saveGuestProgress(
      int ticket, Map<String, dynamic> changes) async {
    final key = await guestKey();
    final raw = await storage.getString(key);
    if (!current(ticket, null)) return null;
    final data = <String, dynamic>{
      if (raw != null) ...Map<String, dynamic>.from(jsonDecode(raw) as Map),
      ...changes,
    };
    await storage.setString(key, jsonEncode(data));
    return data;
  }

  Future<void> act(String action) async {
    if (!ready || saving) return;
    final user = widget.client?.auth.currentUser?.id;
    final ticket = generation;
    final target = familyId;
    setState(() { saving = true; error = null; });
    try {
      Map<String, dynamic> data;
      if (user != null) {
        if (target == null) throw StateError('Family required');
        data = Map<String, dynamic>.from(await widget.client!.rpc('family_world_action', params: {
          'action': action, 'target_family': target,
        }));
      } else {
        final local = await saveGuestProgress(ticket, {
          'stars': action == 'care' ? stars + 3 : stars - decorationPrice,
          'careCount': action == 'care' ? careCount + 1 : careCount,
          'lastCareDay': action == 'care' ? today : lastCareDay,
          'decorated': action == 'decorate' || decorated,
        });
        if (local == null) return;
        data = local;
      }
      if (!current(ticket, user)) return;
      setState(() {
        applyProgress(data);
        legacyProgress = null;
      });
      if (action == 'care') await showPetReaction('care', ticket, user);
    } catch (_) {
      if (current(ticket, user)) setState(() => error = 'Дію не підтверджено. Оновіть прогрес перед повторною спробою.');
    } finally {
      if (current(ticket, user)) setState(() => saving = false);
    }
  }

  Future<void> importProgress() async {
    final user = widget.client?.auth.currentUser?.id;
    final target = familyId;
    final local = legacyProgress;
    final ticket = generation;
    if (user == null || target == null || local == null || saving || !ready) return;
    setState(() => saving = true);
    try {
      final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Перенести прогрес у цю родину?'),
        content: const Text('Локальний улюбленець, зірочки та прикраса будуть прив’язані до родини поточного акаунта. Перенесення на цьому пристрої доступне лише для однієї родини.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Назад')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Перенести'))],
      ));
      if (confirmed != true || !current(ticket, user)) return;
      final owner = await storage.getString(ownerKey);
      if (owner != null && owner != target) throw StateError('Already assigned');
      await storage.setString(ownerKey, target);
      if (!current(ticket, user)) return;
      final data = Map<String, dynamic>.from(await widget.client!.rpc('family_world_action', params: {
        'action': 'import', 'target_family': target, 'legacy': local,
      }));
      if (current(ticket, user)) setState(() { applyProgress(data); legacyProgress = null; error = null; });
    } catch (_) {
      if (current(ticket, user)) setState(() => error = 'Не вдалося перенести прогрес. Локальні дані збережені — спробуйте ще раз.');
    } finally {
      if (current(ticket, user)) setState(() => saving = false);
    }
  }

  Future<void> care() async {
    if (!canCare) return;
    await act('care');
  }

  Future<void> decorate() async {
    if (decorated || stars < decorationPrice) return;
    await act('decorate');
  }

  bool get canCustomizePet =>
      ready && !saving && legacyProgress == null && (!online || familyId != null);

  Future<void> customize(String choice, String value) async {
    if (!canCustomizePet || (!online && choice != 'pet' && choice != 'name')) return;
    final ticket = generation;
    final user = widget.client?.auth.currentUser?.id;
    final target = familyId;
    setState(() { saving = true; error = null; });
    try {
      // Keep the new species device-local until older clients and the server
      // can read it. Do not overwrite the family's synchronized pet.
      if (choice == 'pet' && value == _capybara) {
        await storage.setBool(_capybaraKey(user, target), true);
        if (current(ticket, user)) setState(() {
          _localCapybara = true;
          _localCapybaraFamily = target;
        });
        return;
      }
      final Map<String, dynamic> data;
      if (user == null) {
        final saved = await saveGuestProgress(ticket, {choice == 'pet' ? 'petKind' : 'petName': value});
        if (saved == null) return;
        data = saved;
      } else {
        data = Map<String, dynamic>.from(await widget.client!.rpc('customize_family_world', params: {
          'target_family': target, 'choice': choice, 'value': value,
        }));
      }
      if (choice == 'pet' && _localCapybara && _localCapybaraFamily == target) {
        await storage.setBool(_capybaraKey(user, target), false);
        if (!current(ticket, user)) return;
        setState(() {
          _localCapybara = false;
          _localCapybaraFamily = null;
          applyProgress(data);
        });
      } else if (current(ticket, user)) {
        setState(() => applyProgress(data));
      }
    } catch (_) {
      if (current(ticket, user)) setState(() => error = user == null
        ? 'Не вдалося зберегти вибір на пристрої. Спробуйте ще раз.'
        : 'Не вдалося зберегти зміну. Оновіть прогрес і перевірте з’єднання та кількість зірочок.');
    } finally {
      if (current(ticket, user)) setState(() => saving = false);
    }
  }

  Future<void> dressPet(PetLook? next) async {
    if (!canCustomizePet || next == look && deviceLooks.containsKey(petKind)) return;
    if (next == null && !deviceLooks.containsKey(petKind)) return;
    final ticket = generation;
    final user = widget.client?.auth.currentUser?.id;
    final updated = Map<String, PetLook>.of(deviceLooks);
    if (next == null) {
      updated.remove(petKind);
    } else {
      updated[petKind] = next;
    }
    setState(() { saving = true; error = null; });
    try {
      final saved = {for (final entry in updated.entries)
        entry.key: [entry.value.$1.name, entry.value.$2.name, entry.value.$3.name]};
      await storage.setString(wardrobeKey(user), jsonEncode(saved));
      if (current(ticket, user)) setState(() {
        deviceLooks = updated;
        lastActivity = 'dress';
        reaction++;
      });
    } catch (_) {
      if (current(ticket, user)) setState(() {
        error = 'Не вдалося зберегти образ на пристрої. Спробуйте ще раз.';
      });
    } finally {
      if (current(ticket, user)) setState(() => saving = false);
    }
  }

  Future<void> changeSavedLook(int slot, {required bool delete}) async {
    if (!canCustomizePet || slot < 1 || slot > savedLookSlots) return;
    final ticket = generation;
    final user = widget.client?.auth.currentUser?.id;
    final kind = petKind;
    final chosen = look;
    final previous = savedLooks[kind]?[slot];
    if (delete && previous == null || !delete && previous == chosen) return;
    if (previous != null) {
      final confirmed = await showDialog<bool>(context: context, builder: (dialog) =>
        AlertDialog(
          title: Text(delete ? 'Прибрати комплект $slot?' : 'Замінити комплект $slot?'),
          content: Text(delete
            ? 'Вбрання на улюбленцеві не зміниться.'
            : 'На це місце збережеться вбрання, яке зараз носить улюбленець.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Скасувати')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true),
              child: Text(delete ? 'Прибрати' : 'Замінити')),
          ],
        ));
      if (confirmed != true || !current(ticket, user) || !canCustomizePet ||
          petKind != kind || (!delete && look != chosen) ||
          savedLooks[kind]?[slot] != previous) return;
    }
    final updated = Map<String, Map<int, PetLook>>.of(savedLooks);
    final slots = Map<int, PetLook>.of(updated[kind] ?? const {});
    if (delete) {
      slots.remove(slot);
    } else {
      slots[slot] = chosen;
    }
    if (slots.isEmpty) {
      updated.remove(kind);
    } else {
      updated[kind] = slots;
    }
    setState(() { saving = true; error = null; });
    try {
      final encoded = {for (final entry in updated.entries) entry.key: {
        for (final outfit in entry.value.entries)
          '${outfit.key}': [outfit.value.$1.name, outfit.value.$2.name, outfit.value.$3.name],
      }};
      await storage.setString(savedLooksKey(user), jsonEncode(encoded));
      if (!current(ticket, user)) return;
      setState(() => savedLooks = updated);
    } catch (_) {
      if (current(ticket, user)) setState(() {
        error = 'Не вдалося зберегти комплект на пристрої. Спробуйте ще раз.';
      });
    } finally {
      if (current(ticket, user)) setState(() => saving = false);
    }
  }

  Widget savedLookCard(int slot, bool enabled) {
    final saved = savedLooks[petKind]?[slot];
    return Card(
      elevation: 0,
      color: const Color(0xfff1f7f5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (saved != null)
              SizedBox.square(dimension: 55, child: PetPortrait(
                kind: petKind, outfit: saved.$1.name, headwear: saved.$2, neckwear: saved.$3,
              ))
            else
              const SizedBox.square(dimension: 55, child: Icon(Icons.checkroom_outlined)),
            const SizedBox(width: 8),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Комплект $slot', style: Theme.of(context).textTheme.titleSmall),
              Text(saved == null ? 'Вільне місце' : [
                saved.$1.label,
                if (saved.$2 != PetHeadwear.none) saved.$2.label,
                if (saved.$3 != PetNeckwear.none) saved.$3.label,
              ].join(' · ')),
            ])),
          ]),
          Wrap(spacing: 8, children: [
            if (saved != null)
              FilledButton.tonal(
                key: ValueKey('saved-look-wear-$slot'),
                onPressed: enabled && saved != look ? () => dressPet(saved) : null,
                child: Text(saved == look ? 'Вже вдягнено' : 'Вдягнути'),
              ),
            TextButton(
              key: ValueKey('saved-look-save-$slot'),
              onPressed: enabled && saved != look
                ? () => changeSavedLook(slot, delete: false) : null,
              child: Text(saved == null ? 'Зберегти поточне' : 'Замінити'),
            ),
            if (saved != null)
              IconButton(
                key: ValueKey('saved-look-delete-$slot'),
                tooltip: 'Прибрати комплект $slot',
                onPressed: enabled ? () => changeSavedLook(slot, delete: true) : null,
                icon: const Icon(Icons.delete_outline),
              ),
          ]),
        ]),
      ),
    );
  }

  Future<void> showPetReaction(String action, int ticket, String? user) async {
    if (tab != 1) return;
    if (worldScroll.hasClients && worldScroll.offset > 0) {
      if (MediaQuery.disableAnimationsOf(context)) {
        worldScroll.jumpTo(0);
      } else {
        await worldScroll.animateTo(0,
          duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
      }
      await WidgetsBinding.instance.endOfFrame;
    }
    if (!current(ticket, user) || tab != 1) return;
    setState(() { lastActivity = action; reaction++; });
  }

  Future<void> completeGuestTask(String action) async {
    if (!ready || saving || !_dailyPetActions.contains(action)) return;
    final ticket = generation;
    final day = today;
    final completed = visibleDailyTasks;
    setState(() { saving = true; error = null; });
    try {
      if (completed[action] != true) {
        final data = await saveGuestProgress(ticket, {
          'guestTaskDay': day,
          'dailyTasks': {...completed, action: true},
        });
        if (data == null || !current(ticket, null)) return;
        setState(() => applyProgress(data));
      }
      if (current(ticket, null)) await showPetReaction(action, ticket, null);
    } catch (_) {
      if (current(ticket, null)) setState(() => error = 'Не вдалося зберегти завдання на пристрої.');
    } finally {
      if (current(ticket, null)) setState(() => saving = false);
    }
  }

  Future<void> dailyAction(String action) async {
    if (!ready || saving || !online || legacyProgress != null || familyId == null) return;
    final ticket = generation;
    final user = widget.client!.auth.currentUser!.id;
    final target = familyId!;
    setState(() { saving = true; error = null; });
    try {
      final data = Map<String, dynamic>.from(await widget.client!.rpc('daily_family_world', params: {
        'target_family': target, 'action': action,
      }));
      if (!current(ticket, user)) return;
      setState(() => applyProgress(data));
      if (_dailyPetActions.contains(action)) {
        await showPetReaction(action, ticket, user);
        if (!current(ticket, user)) return;
        final message = data['rewarded'] == true
          ? '${action == 'feed' ? 'Друг смачно поїв' : action == 'play' ? 'Весела гра завершена' : 'Друг тепер причепурений'} · +1 ⭐'
          : 'Це завдання вже виконано сьогодні ♡';
        ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      if (current(ticket, user)) setState(() => error = 'Не вдалося зберегти дію. Перевірте інтернет та оновіть прогрес.');
    } finally {
      if (current(ticket, user)) setState(() => saving = false);
    }
  }

  Future<void> playMemoryGame({bool fromQuest = false}) async {
    if (gameOpen || (!fromQuest && (!ready || saving))) return;
    final ticket = generation;
    final user = widget.client?.auth.currentUser?.id;
    final canUpdateDailyProgress = ready && !saving;
    setState(() => gameOpen = true);
    try {
      final won = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) =>
        PetMemoryGame(petName: petName, petKind: petKind,
          canEarnReward: canUpdateDailyProgress && online && legacyProgress == null &&
            familyId != null && dailyTasks['play'] != true)));
      if (won != true || !mounted) return;
      final sameProfile = current(ticket, user);
      if (fromQuest || sameProfile) quests.complete(TownQuest.memory);
      if (canUpdateDailyProgress && sameProfile) {
        if (online) {
          await dailyAction('play');
        } else {
          await completeGuestTask('play');
        }
      }
    } finally {
      if (mounted) setState(() => gameOpen = false);
    }
  }

  Future<void> playFindAndTidyGame() async {
    if (gameOpen) return;
    setState(() => gameOpen = true);
    try {
      await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => FindAndTidyGame(
          onFinish: () => quests.complete(TownQuest.tidy),
        ),
      ));
    } finally {
      if (mounted) setState(() => gameOpen = false);
    }
  }

  Future<void> playSortingGame({bool fromQuest = false}) async {
    if (gameOpen) return;
    setState(() => gameOpen = true);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => ToySortGame(
          onFinish: () => quests.complete(TownQuest.sorting),
          returnLabel: fromQuest ? 'До журналу' : 'До мініігор',
        )),
      );
    } finally {
      if (mounted) setState(() => gameOpen = false);
    }
  }

  Future<void> handleDailyTask(String action) async {
    if (action == 'play') {
      await playMemoryGame();
    } else if (online) {
      await dailyAction(action);
    } else {
      await completeGuestTask(action);
    }
  }

  Widget dailyAdventures() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    DailyPetTasks(
      completed: visibleDailyTasks,
      enabled: canCustomizePet && !gameOpen,
      earnsStars: online,
      onAction: handleDailyTask,
    ),
    FilledButton.tonalIcon(
      onPressed: ready && !saving && !gameOpen ? playMemoryGame : null,
      icon: const Icon(Icons.extension_rounded), label: const Text('Зіграти у «Знайди пару»')),
    if (online) const Text('Зірочка за гру — раз на день.'),
    if (!online) const Text('Гостьові завдання зберігаються на пристрої.'),
  ]);

  Widget shopThemes() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const SizedBox(height: 16),
    Text('Кольори крамнички', style: Theme.of(context).textTheme.titleLarge),
    const Text('Три безкоштовні оформлення'),
    const SizedBox(height: 8),
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (final theme in const [('mint', 'М’ятна'), ('lavender', 'Лавандова'), ('sunset', 'Сонячна')])
        ChoiceChip(label: Text(theme.$2), selected: shopTheme == theme.$1,
          onSelected: ready && !saving && online && legacyProgress == null && familyId != null
            ? (_) => dailyAction('theme_${theme.$1}') : null),
    ]),
    const SizedBox(height: 16),
    Text('Вивіска та вітрина', style: Theme.of(context).textTheme.titleLarge),
    const Text('Безкоштовні набори декору'),
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (final front in const [('classic', 'Класична'), ('stars', 'Зоряна'), ('clouds', 'Хмаринки')])
        ChoiceChip(label: Text(front.$2), selected: shopFront == front.$1,
          onSelected: ready && !saving && online && legacyProgress == null && familyId != null
            ? (_) => dailyAction('front_${front.$1}') : null),
    ]),
    if (!online) const Text('Увійдіть у родину, щоб обрати й зберегти оформлення.'),
  ]);

  Widget wardrobe() {
    final enabled = canCustomizePet;
    final (garment, head, neck) = look;
    final titleStyle = Theme.of(context).textTheme.titleSmall;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Гардероб друга', style: Theme.of(context).textTheme.titleLarge),
        const Text('Образи різних улюбленців зберігаються окремо на цьому пристрої.'),
        const SizedBox(height: 12),
        Center(
          child: Container(
            width: 192,
            decoration: BoxDecoration(
              gradient: const RadialGradient(
                center: Alignment(-.35, -.55),
                colors: [Color(0xfffcfaf0), Color(0xffcce5da)],
              ),
              border: Border.all(color: const Color(0xffcee4d8), width: 2),
              borderRadius: BorderRadius.circular(24),
            ),
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero : const Duration(milliseconds: 200),
              child: KeyedSubtree(
                key: ValueKey((petKind, look)),
                child: questPet(quests.medalEquipped, key: const ValueKey('wardrobe-preview')),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('Готові комплекти', style: titleStyle),
        Wrap(spacing: 6, runSpacing: 2, children: [
          for (final (label, preset) in petLookPresets)
            ChoiceChip(label: Text(label), selected: look == preset,
              onSelected: enabled ? (_) => dressPet(preset) : null),
        ]),
        const SizedBox(height: 8),
        Text('Одяг', style: titleStyle),
        Wrap(spacing: 6, runSpacing: 2, children: [
          for (final option in PetGarment.values)
            ChoiceChip(
              avatar: CircleAvatar(backgroundColor: option.color, radius: 8),
              label: Text(option.label), selected: garment == option,
              onSelected: enabled ? (_) => dressPet((option, head, neck)) : null),
        ]),
        const SizedBox(height: 8),
        Text('Головні убори', style: titleStyle),
        Wrap(spacing: 6, runSpacing: 2, children: [
          for (final option in PetHeadwear.values)
            ChoiceChip(label: Text(option.label), selected: head == option,
              onSelected: enabled ? (_) => dressPet((garment, option, neck)) : null),
        ]),
        const SizedBox(height: 8),
        Text('Аксесуари', style: titleStyle),
        Wrap(spacing: 6, runSpacing: 2, children: [
          for (final option in PetNeckwear.values)
            ChoiceChip(label: Text(option.label), selected: neck == option,
              onSelected: enabled ? (_) => dressPet((garment, head, option)) : null),
        ]),
        if (deviceLooks.containsKey(petKind))
          TextButton(
            onPressed: enabled ? () => dressPet(null) : null,
            child: const Text('Повернути попередній образ'),
          ),
        const SizedBox(height: 12),
        Text('Мої комплекти', style: titleStyle),
        const Text('Збери образ вище й збережи його у вільне місце.'),
        for (var slot = 1; slot <= savedLookSlots; slot++) savedLookCard(slot, enabled),
      ]),
    );
  }

  Future<void> renamePet() async {
    final ticket = generation;
    final user = widget.client?.auth.currentUser?.id;
    final name = await showDialog<String>(context: context, builder: (_) => _PetNameDialog(initialName: petName));
    if (name != null && current(ticket, user)) await customize('name', name);
  }

  Future<void> buyDecoration(String id, String label, int price) async {
    final ticket = generation;
    final user = widget.client?.auth.currentUser?.id;
    final approved = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Додати $label?'), content: Text('Вартість: $price ⭐. Прикраса залишиться у крамничці.'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Назад')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Придбати'))],
    ));
    if (approved == true && current(ticket, user)) await customize('decoration', id);
  }

  Widget decorButton(String id, String label, int price, bool owned) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: FilledButton.tonal(
      onPressed: !ready || saving || !online || legacyProgress != null || owned || stars < price ? null : () => buyDecoration(id, label, price),
      child: Text(owned ? '$label · Придбано ✓' : '$label · $price ⭐'),
    ),
  );

  Future<void> openShopFlow(Future<void> Function() open) async {
    await open();
    if (mounted) setState(() => shelfRefresh++);
  }

  Future<void> openChildDraft() async {
    final result = await widget.openChildListing?.call();
    if (!mounted || result == null ||
        widget.client?.auth.currentUser?.id != result.owner) return;
    setState(() => shelfRefresh++);
    final open = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: const Text('Іграшку збережено'),
      content: const Text('Вона вже на твоїй вітрині. На ярмарку її побачать лише після підтвердження дорослим.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Закрити')),
        FilledButton(key: const ValueKey('open-saved-toy-showcase'),
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Переглянути на моїй вітрині')),
      ],
    ));
    if (open == true && mounted &&
        widget.client?.auth.currentUser?.id == result.owner) {
      await _openShopRoom(showcase: result);
    }
  }

  PetPortrait questPet(bool medal, {Key? key, bool grounded = true}) => PetPortrait(
    grounded: grounded,
    key: key, kind: petKind, outfit: look.$1.name,
    hat: look.$2 == PetHeadwear.bucket, bow: look.$3 == PetNeckwear.bow,
    headwear: look.$2, neckwear: look.$3, medal: medal,
  );

  void openShopAdventure() { _openShopRoom(); }

  Future<void> _openShopRoom({bool exhibition = false, SavedChildDraft? showcase}) async {
    final hero = questPet(quests.medalEquipped, grounded: false);
    final name = petName;
    final client = widget.client;
    final account = client?.auth.currentUser?.id;
    if (showcase != null && showcase.owner != account) return;
    final scope = account ?? 'guest';
    final repository = client == null || account == null
        ? null : SupabaseShopShelvesRepository(client);
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => StreamBuilder<AuthState>(
        stream: client?.auth.onAuthStateChange,
        builder: (_, __) {
          if (client?.auth.currentUser?.id != account) {
            return Scaffold(appBar: AppBar(), body: const Center(
              child: Text('Поверніться до містечка, щоб відкрити свою крамничку.'),
            ));
          }
          if (exhibition) {
            return shopExhibitionRoom(hero: hero, name: name, scope: scope);
          }
          return ShopAdventure(hero: hero, name: name, scope: scope,
            savedListingId: showcase?.listing,
            loadInventory: repository == null ? null : () async {
              final family = showcase?.family ?? familyId;
              if (family == null || repository.accountId != account) {
                return (const <Listing>[], const ShopShelfLayout());
              }
              final toys = await repository.toys(family);
              final layout = toys.any((toy) => toy.status == 'approved')
                  ? await repository.load(family) : const ShopShelfLayout();
              if (repository.accountId != account) return (const <Listing>[], const ShopShelfLayout());
              return (toys, layout);
            },
            signPhoto: repository?.photo,
            onOpenListing: widget.openOwnListing,
            onPublishLabels: account == null || widget.publishShelfLabels == null ? null : (labels) async {
              if (!mounted || client?.auth.currentUser?.id != account) return;
              final family = familyId;
              if (family == null) {
                if (widget.openParentForShelf != null) await widget.openParentForShelf!();
                else widget.openParent();
                return;
              }
              await openShopFlow(() => widget.publishShelfLabels!(family, labels));
            },
            onAddListing: widget.addShelfToy == null ? null : (shelf, label, deal) async {
              if (client?.auth.currentUser?.id != account || !mounted) return;
              await openShopFlow(() => widget.addShelfToy!(shelf, label: label, deal: deal));
            },
          );
        },
      ),
    ));
  }

  void openPlayroom() => Navigator.of(context).push<void>(MaterialPageRoute(
    builder: (_) => PlayroomScreen(
      pet: questPet(quests.medalEquipped, grounded: false),
      onPlayWithToy: () => quests.complete(TownQuest.playroom),
      onTidyComplete: () => quests.complete(TownQuest.tidy),
    ),
  ));

  void openLanternPark({bool fromQuest = false}) =>
      Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => ParkLanternGame(
          pet: questPet(quests.medalEquipped),
          onComplete: () => quests.complete(TownQuest.lanterns),
          returnLabel: fromQuest ? 'До журналу' : 'До містечка',
        ),
      ));

  void openQuests() => Navigator.of(context).push<void>(MaterialPageRoute(
    builder: (_) => TownQuestScreen(
      progress: quests,
      hero: questPet,
      startQuest: (quest) {
        switch (quest) {
          case TownQuest.playroom:
            openPlayroom();
          case TownQuest.memory:
            playMemoryGame(fromQuest: true);
          case TownQuest.sorting:
            playSortingGame(fromQuest: true);
          case TownQuest.lanterns:
            openLanternPark(fromQuest: true);
          case TownQuest.tidy:
            Navigator.of(context).push<void>(MaterialPageRoute(
              builder: (_) => PlayroomScreen.tidy(
                pet: questPet(quests.medalEquipped, grounded: false),
                onTidyComplete: () => quests.complete(TownQuest.tidy),
              ),
            ));
        }
      },
    ),
  ));

  void openSecretGarden() => Navigator.of(context).push<void>(MaterialPageRoute(
    builder: (_) => const SecretGardenScreen(),
  ));

  void refreshQuestReward() {
    if (mounted) setState(() {});
  }

  void showTab(int index) {
    if (index == tab) return;
    setState(() => tab = index);
  }

  int get previousTab => tab == 1 || tab == 2 || tab == 5 ? 3 : 0;

  void openTownMap() => Navigator.of(context).push<void>(MaterialPageRoute(
    builder: (mapContext) {
      void go(VoidCallback action) {
        Navigator.of(mapContext).pop();
        action();
      }
      return Scaffold(
        appBar: AppBar(title: const Text('Мапа містечка')),
        body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
          TownVillage(openToys: () => go(widget.openListings), openShop: () => go(() => showTab(2)),
            openPet: () => go(() => showTab(1)), openGames: () => go(() => showTab(3)),
            openPark: openLanternPark,
            openQuests: () => go(openQuests),
            openSecretGarden: () => go(openSecretGarden),
            secretGardenUnlocked: quests.medalUnlocked, theme: shopTheme, front: shopFront,
            balloons: decorated, flowers: flowers, awning: awning, petName: petName,
            portrait: questPet(quests.medalEquipped)),
        ])),
      );
    },
  ));

  @override
  Widget build(BuildContext context) {
    final section = switch (tab) {
      1 => TownSection.pet,
      2 => TownSection.shop,
      3 || 5 => TownSection.play,
      4 => TownSection.family,
      _ => null,
    };
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && tab != 0) showTab(previousTab);
      },
      child: Scaffold(
      backgroundColor: section?.canvas ?? const Color(0xFFFBF6EE),
      appBar: AppBar(backgroundColor: section?.surface ?? const Color(0xFFFBF6EE),
        foregroundColor: section?.ink, surfaceTintColor: Colors.transparent,
        leading: tab == 0 ? null : BackButton(onPressed: () => showTab(previousTab)),
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(tab == 4 ? 'Для батьків' : tab == 5 ? 'Мініігри' : 'ToyTown', overflow: TextOverflow.ellipsis, style: TextStyle(
            color: section?.ink ?? const Color(0xff27384d), fontWeight: FontWeight.w900, letterSpacing: -.5))),
          if (tab != 4) ...[
          const SizedBox(width: 8),
          DecoratedBox(decoration: BoxDecoration(color: const Color(0xffffe8ab), borderRadius: BorderRadius.circular(22)),
            child: Semantics(label: 'Зірочки: $stars', excludeSemantics: true,
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.star_rounded, size: 16, color: Color(0xff87510f)),
                  const SizedBox(width: 3),
                  Text('$stars', key: const ValueKey('world-star-count'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                ])))),
          ],
        ]), actions: [
        IconButton(tooltip: 'Про ToyTown', onPressed: () => showToyTownVersion(context), icon: const Icon(Icons.info_outline)),
        if (tab == 4) IconButton(tooltip: 'Оновити прогрес', onPressed: saving ? null : loadProgress, icon: const Icon(Icons.refresh))]),
      body: SafeArea(
        child: ListView(
          key: ValueKey('world-tab-$tab'),
          controller: worldScroll,
          padding: tab == 0 ? const EdgeInsets.fromLTRB(16, 6, 16, 20) : const EdgeInsets.all(20),
          children: [
            if (tab == 0) ...[
              TownStart(
                hero: questPet(quests.medalEquipped),
                play: () => showTab(3),
                search: widget.openListings,
                family: () => showTab(4),
                addToy: widget.openChildListing == null ? null
                    : openChildDraft,
              ),
            ],
            if ((tab == 1 || tab == 4) && legacyProgress != null) ...[
              const Text('На пристрої є старий прогрес. Перенесіть його перед першим доглядом у цій родині.'),
              FilledButton.tonal(onPressed: saving ? null : importProgress, child: const Text('Перенести локальний прогрес у родину')),
            ],
            if (tab != 0 && saving) const LinearProgressIndicator(),
            if (tab != 0 && error != null) Text(error!),
            if (tab != 0 && !ready && error != null)
              TextButton(onPressed: loadProgress, child: const Text('Повторити')),
            ...(tab == 0 ? <Widget>[] : tab == 4 ? [
            ParentInbox(
              key: ValueKey(('parent-inbox', accountId)),
              load: widget.client == null || accountId == null ? null : () async =>
                parseParentCounts(await widget.client!.rpc('parent_inbox_counts')),
              openReview: widget.openReview == null ? null : () => openShopFlow(widget.openReview!),
              openAgreements: widget.openAgreements,
            ),
            if (widget.openMyListings != null)
              TownHomeLink(key: const ValueKey('open-my-listings'), title: 'Мої оголошення',
                icon: Icons.inventory_2_outlined, tint: const Color(0xffdfd5f7), onTap: widget.openMyListings),
            if (widget.openChats != null)
              TownHomeLink(key: const ValueKey('open-my-chats'), title: 'Повідомлення',
                icon: Icons.chat_bubble_outline, tint: const Color(0xffc9e4f1), onTap: widget.openChats),
            TownHomeLink(title: 'Кабінет батьків', icon: Icons.family_restroom,
              tint: const Color(0xffd8e9cb), onTap: widget.openParent),
            ExpansionTile(
              title: const Text('Підготувати іграшку до оголошення'),
              children: [
                if (widget.openToyIdea != null)
                  TownHomeLink(key: const ValueKey('shop-prepare-toy'), title: 'Створити чернетку',
                    icon: Icons.toys_outlined, tint: const Color(0xffcde8dc),
                    onTap: () => openShopFlow(widget.openToyIdea!)),
                if (widget.openWorkshop != null)
                  TownHomeLink(key: const ValueKey('world-exchange-workshop'), title: 'Майстерня обміну',
                    icon: Icons.swap_horiz_rounded, tint: const Color(0xffbce3d4), onTap: widget.openWorkshop),
                OwnShopShelves(key: ValueKey('shelves-$accountId-$familyId'),
                  repository: online && familyId != null ? SupabaseShopShelvesRepository(widget.client!) : null,
                  familyId: familyId, refreshVersion: shelfRefresh, demo: !online, theme: shopTheme, front: shopFront,
                  balloons: decorated, flowers: flowers, awning: awning,
                  onOpen: widget.openOwnListing, onManage: widget.openMyListings, onAdd: widget.addShelfToy == null ? null : (shelf, label, deal) => widget.addShelfToy!(shelf, label: label, deal: deal)),
              ],
            ),
            ExpansionTile(
              title: const Text('Додатково'),
              children: [
                if (widget.openExchanges != null)
                  TownHomeLink(key: const ValueKey('world-open-exchanges'), title: 'Пошук іграшок для обміну',
                    icon: Icons.swap_horiz_rounded, tint: TownSection.fair.surface, section: TownSection.fair, onTap: widget.openExchanges),
                if (widget.openShops != null)
                  TownHomeLink(title: 'Крамнички інших родин', icon: Icons.holiday_village_rounded,
                    tint: const Color(0xfff7d8ca), onTap: widget.openShops),
                if (widget.openPartnerStores != null)
                  TownHomeLink(key: const ValueKey('world-partner-stores'), title: 'Мережеві магазини',
                    icon: Icons.shopping_bag_outlined, tint: const Color(0xffffdbb3), onTap: widget.openPartnerStores),
                if (widget.openDecorPacks != null)
                  TownHomeLink(key: const ValueKey('world-decor-packs'), title: 'Набори декору',
                    icon: Icons.palette_outlined, tint: const Color(0xffead9f6),
                    onTap: () => widget.openDecorPacks!(questPet(quests.medalEquipped, grounded: false))),
              ],
            ),
            if (!online) const Text('Гостьовий прогрес зберігається лише на цьому пристрої.'),
          ] : tab == 1 ? [
            Text('Мій улюбленець', style: Theme.of(context).textTheme.headlineMedium),
            PetScene(key:ValueKey(petKind),kind:petKind,name:petName,grown:careCount>=3,hat:look.$2==PetHeadwear.bucket,bow:look.$3==PetNeckwear.bow,outfit:look.$1.name,headwear:look.$2,neckwear:look.$3,activity:lastActivity,reaction:reaction,showTricks:true,room:petRoom,medal:quests.medalEquipped),
            const SizedBox(height:12),
            Text(petName, style: Theme.of(context).textTheme.headlineSmall),
            Wrap(spacing: 8, children: [
              for (final option in const [('dog', '🐶 Песик'), ('cat', '🐱 Котик'), ('bunny', '🐰 Зайчик'), (_capybara, 'Капібара')])
                ChoiceChip(label: Text(option.$2), selected: petKind == option.$1,
                  onSelected: canCustomizePet ? (_) => customize('pet', option.$1) : null),
            ]),
            if (online && petKind == _capybara)
              const Text('Капібара обрана на цьому пристрої.'),
            TextButton.icon(onPressed: canCustomizePet ? renamePet : null,
              icon: const Icon(Icons.edit_outlined), label: const Text('Змінити ім’я')),
            Text('Оформлення кімнати', style: Theme.of(context).textTheme.titleMedium),
            Wrap(spacing: 8, children: [
              for (final room in PetRoom.values)
                ChoiceChip(label: Text(room.label), selected: petRoom == room,
                  onSelected: roomReady ? (_) => changePetRoom(room) : null),
            ]),
            dailyAdventures(),
            wardrobe(),
            Text(careCount >= 3 ? 'Улюбленець підріс!' : 'Догляд до дорослішання: $careCount із 3 днів'),
            FilledButton(
              onPressed: !ready || saving || !canCare || legacyProgress != null ? null : care,
              child: Text(!canCare ? 'Наступний догляд завтра' : 'Подбати про улюбленця · +3 ⭐'),
            ),
          ] : tab == 3 ? [
            Text('Пригоди', key: const ValueKey('world-games-heading'),
              style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 10),
            ShopAdventureEntrance(hero: questPet(quests.medalEquipped), onPlay: openShopAdventure),
            ShopExhibitionEntry(key: ValueKey(('game-exhibition', accountId)),
              scope: accountId ?? 'guest', onOpen: () => _openShopRoom(exhibition: true)),
            if (widget.openChildListing != null) ...[
              const SizedBox(height: 8),
              TownHomeLink(key: const ValueKey('play-add-toy'), title: 'Додати іграшку',
                subtitle: 'Фото й оголошення', icon: Icons.add_a_photo_outlined,
                tint: const Color(0xffcde8dc),
                onTap: openChildDraft),
            ],
            const SizedBox(height: 12),
            TownPlayBoard(room: openPlayroom, pet: () => showTab(1),
              quests: openQuests, miniGames: () => showTab(5)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 4, children: [
              TextButton.icon(key: const ValueKey('game-map'), onPressed: openTownMap,
                icon: const Icon(Icons.map_outlined), label: const Text('Мапа містечка')),
              TextButton.icon(key: const ValueKey('game-shop-style'), onPressed: () => showTab(2),
                icon: const Icon(Icons.palette_outlined), label: const Text('Декор крамнички')),
            ]),
          ] : tab == 5 ? [
            TownHomeLink(key: const ValueKey('world-play-memory'), title: 'Знайди пару',
              icon: Icons.extension_rounded, tint: const Color(0xffded0f6),
              onTap: ready && !saving && !gameOpen ? playMemoryGame : null),
            TownHomeLink(key: const ValueKey('world-play-sorting'), title: 'Розклади іграшки',
              icon: Icons.inventory_2_outlined, tint: const Color(0xffcde8dc),
              onTap: gameOpen ? null : playSortingGame),
            TownHomeLink(key: const ValueKey('world-play-tidy-room'), title: 'Знайди речі й наведи порядок',
              icon: Icons.cleaning_services_rounded, tint: const Color(0xffffe1bf),
              onTap: ready && !saving && !gameOpen ? playFindAndTidyGame : null),
            const SizedBox(height: 12),
            Card(child: ListTile(
              leading: const Icon(Icons.stars_rounded, color: Color(0xFFE3A83C)),
              title: Text('Твої зірочки: $stars'),
              subtitle: Text(online
                ? 'Перша перемога дня у «Знайди пару» дає бонусну зірочку.'
                : 'Увійди в родину, щоб зберігати нагороди.'),
            )),
          ] : [
            Text('Моя крамничка', key: const ValueKey('world-shop-heading'), style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height:12),
            if (widget.openChildListing != null)
              FilledButton.icon(
                key: const ValueKey('shop-quick-add'),
                onPressed: openChildDraft,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Додати оголошення'),
              ),
            if (widget.openMyListings != null)
              OutlinedButton.icon(
                key: const ValueKey('shop-manage-listings'),
                onPressed: widget.openMyListings,
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Мої оголошення'),
              ),
            Card(
              color: const Color(0xffffedda),
              child: ListTile(
                key: const ValueKey('shop-open-adventure'),
                leading: const Icon(Icons.storefront_rounded),
                title: const Text('Увійти до крамнички'),
                subtitle: const Text('Пригода 1 · Відкрий свою крамничку'),
                trailing: const Icon(Icons.chevron_right),
                onTap: openShopAdventure,
              ),
            ),
            const SizedBox(height:12),
            ShopExhibitionEntry(key: ValueKey(('shop-exhibition', accountId)),
              scope: accountId ?? 'guest', onOpen: () => _openShopRoom(exhibition: true)),
            shopThemes(),
            const SizedBox(height: 12),
            const Text('Твоя крамничка — місце нових знайомств та іграшок. Додай їй власний настрій!',style:TextStyle(color:Color(0xFF587E73))),
            if (online) ...[
              const SizedBox(height: 12),
              const Text('Прикраси для крамнички'),
              decorButton('balloons', '🎈 Кульки', 5, decorated),
              decorButton('flowers', '🌷 Квіти', 8, flowers),
              decorButton('awning', '🎪 Барвистий навіс', 12, awning),
            ] else ...[
              FilledButton(onPressed: !ready || saving || decorated || stars < decorationPrice ? null : decorate,
                child: Text(decorated ? 'Крамничку прикрашено' : 'Додати кульки · 5 ⭐')),
              const Text('Увійдіть у родину, щоб відкрити більше прикрас.'),
            ],
          ]),
          ],
        ),
      ),
      ),
    );
  }
}

class _PetNameDialog extends StatefulWidget {
  const _PetNameDialog({required this.initialName});
  final String initialName;
  @override
  State<_PetNameDialog> createState() => _PetNameDialogState();
}
class _PetNameDialogState extends State<_PetNameDialog> {
  late final controller = TextEditingController(text: widget.initialName);
  final form = GlobalKey<FormState>();
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Ім’я улюбленця'),
    content: Form(key: form, child: TextFormField(controller: controller, maxLength: 24,
      decoration: const InputDecoration(labelText: 'Як звати друга?'),
      validator: (v) => v == null || v.trim().isEmpty || RegExp(r'[\x00-\x1F\x7F]').hasMatch(v) ? 'Введіть ім’я без перенесень рядка' : null)),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Назад')),
      FilledButton(onPressed: () { if (form.currentState!.validate()) Navigator.pop(context, controller.text.trim()); }, child: const Text('Зберегти'))],
  );
}
