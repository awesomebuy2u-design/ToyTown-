import 'dart:typed_data';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'toytown_world.dart';
import 'town_section_colors.dart';
import 'listing.dart';
import 'listing_identity.dart';
import 'listing_search_visibility.dart';
import 'public_listing_link.dart';
import 'visible_listings_refresh.dart';
import 'decor_packs.dart';
import 'listing_thumbnail.dart';
import 'listing_photo_viewer.dart';
import 'listing_photo_upload.dart';
import 'shelf_label_approval.dart';
import 'shelf_listing_menu.dart';
import 'listing_draft_submission.dart';
import 'toy_idea.dart';
import 'family_shops.dart';
import 'family_shops_map.dart';
import 'content_actions.dart';
import 'app_version.dart';
import 'guardian_portal.dart';
import 'parent_hub.dart';
import 'chat_push.dart';
import 'partner_offers_screen.dart';
import 'settlements.dart';
import 'exchange_workshop.dart';
import 'exchange_proposal.dart';
import 'exchange_pair.dart';
import 'agreement_pair_summary.dart';

SupabaseClient apiFor(BuildContext context) => GuardianScope.of(context)?.client ?? db!;

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseAnonKey);
  }
  runApp(ChatPushSessionObserver(account: db, child: const ToyTownApp()));
}

bool get hasBackend => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
SupabaseClient? get db => hasBackend ? Supabase.instance.client : null;

class ToyTownApp extends StatelessWidget {
  const ToyTownApp({super.key});

  Route<void>? _publicListingRoute(RouteSettings settings) {
    final listingId = publicListingIdFromRoute(settings.name);
    if (listingId == null) return null;
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => hasBackend
          ? AuthGate(linkedListingId: listingId)
          : const SetupScreen(),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ToyTown',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6C63D9)),
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xfffbf6ee),
      cardTheme: const CardThemeData(
        elevation: 0, margin: EdgeInsets.zero, color: Color(0xfffffdf8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(23))),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: const Color(0xfffffcf6),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xffd7cccd))),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Color(0xfffffbf5),
        indicatorColor: Color(0xffd5eee0),
      ),
    ),
    routes: {'/': (_) => const WorldScreen()},
    onGenerateRoute: _publicListingRoute,
    onUnknownRoute: (settings) => MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('ToyTown')),
        body: const Center(child: Text('Посилання недійсне або застаріло.')),
      ),
    ),
    onGenerateInitialRoutes: (route) => [
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/'),
        builder: (_) => const WorldScreen(),
      ),
      if (_publicListingRoute(RouteSettings(name: route)) case final linked?) linked,
    ],
  );
}

class WorldScreen extends StatelessWidget {
  const WorldScreen({super.key});

  Future<void> openOnline(BuildContext context, int tab, {
    bool shops = false,
    bool browsing = false,
    bool exchangeFirst = false,
    Listing? contactListing,
  }) {
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => hasBackend
          ? AuthGate(initialTab: tab, shops: shops, browsing: browsing,
              exchangeFirst: exchangeFirst, contactListing: contactListing)
          : const SetupScreen(),
    ));
  }

  Future<void> openToyDraft(BuildContext context, {bool exchange = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (ideaContext) => ToyIdeaScreen(
          initialFormat: exchange ? ToyIdeaFormat.exchange : ToyIdeaFormat.gift,
          isSignedIn: () => db?.auth.currentUser != null,
          signIn: () => openOnline(ideaContext, 4),
          openReview: () => openOnline(ideaContext, 2),
          openListing: (idea) async => await Navigator.of(ideaContext).push<bool>(
            MaterialPageRoute(builder: (_) => AddListingScreen(initialIdea: idea)),
          ) == true,
        ),
      ));

  Future<SavedChildDraft?> openChildListing(BuildContext context) =>
      Navigator.of(context).push<SavedChildDraft>(MaterialPageRoute(
        builder: (_) => hasBackend
            ? const AuthGate(childListing: true)
            : const AddListingScreen(childEntry: true),
      ));

  @override
  Widget build(BuildContext context) => ToyTownWorld(
    client: db,
    openListings: () => openOnline(context, 0, browsing: true),
    openExchanges: () => openOnline(context, 0, browsing: true, exchangeFirst: true),
    openParent: () => openOnline(context, 4),
    openParentForShelf: () => openOnline(context, 4),
    openShops: () => openOnline(context, 0, shops: true),
    openPartnerStores: () => Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => hasBackend ? const AuthGate(partners: true) : const SetupScreen(),
    )),
    openDecorPacks: (pet) => Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => hasBackend ? AuthGate(decorPacksPet: pet) : const SetupScreen(),
    )),
    openMyListings: () => openOnline(context, 1),
    openReview: () => openOnline(context, 2),
    openAgreements: () => openOnline(context, 6),
    openToyIdea: () => openToyDraft(context),
    openChildListing: () => openChildListing(context),
    openWorkshop: () => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (workshopContext) => ExchangeWorkshop(
        openDraft: () => openToyDraft(workshopContext, exchange: true),
        openExchange: () => openOnline(workshopContext, 0, browsing: true, exchangeFirst: true),
      ),
    )),
    openChats: () => openOnline(context, 5),
    addShelfToy: (shelf, {label, deal}) async {
      await Navigator.of(context).push(MaterialPageRoute<SavedChildDraft>(builder: (_) =>
        hasBackend ? AuthGate(childListing: true, childShelf: shelf, childShelfLabel: label, childShelfDeal: deal)
          : AddListingScreen(shelf: shelf, shelfLabel: label, shelfDeal: deal, childEntry: true)));
    },
    publishShelfLabels: (family, labels) => Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => AuthGate(labelRequest: (family: family, labels: labels))),
    ),
    openOwnListing: (item) async {
      await Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => ListingDetails(
        item: item, canContact: false, readOnly: true,
      )));
    },
  );
}

class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.toys_rounded, size: 64, color: Color(0xFF6C63D9)),
        const SizedBox(height: 16),
        const Text('ToyTown', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        const Text('Щоб запустити онлайн-версію, додайте URL та публічний ключ Supabase. Інструкція — у файлі SUPABASE_SETUP.md.',
          textAlign: TextAlign.center),
        const SizedBox(height: 18),
        const Chip(label: Text('Режим налаштування')),
      ]),
    )),
  );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key, this.initialTab = 0, this.shops = false, this.browsing = false,
    this.exchangeFirst = false, this.contactListing, this.labelRequest, this.partners = false, this.compareListing, this.decorPacksPet, this.linkedListingId, this.linkedContact = false, this.childListing = false, this.childShelf, this.childShelfLabel, this.childShelfDeal,
    this.exchangePair, this.exchangeOwner});
  final int initialTab;
  final bool shops, browsing, exchangeFirst, partners, childListing;
  final int? childShelf;
  final String? childShelfLabel;
  final ShelfListingDeal? childShelfDeal;
  final Widget? decorPacksPet;
  final Listing? contactListing, compareListing;
  final String? linkedListingId;
  final bool linkedContact;
  final ExchangePair? exchangePair;
  final String? exchangeOwner;
  final ({String family, List<String> labels})? labelRequest;

  Future<void> openContactForAdult(BuildContext context, Listing item) async {
    final account = db!;
    final userId = account.auth.currentUser?.id;
    if (item.dealType != 'exchange' || userId == null) {
      await Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => AuthGate(contactListing: item),
      ));
      return;
    }
    final pair = await showDialog<ExchangePair>(
      context: context,
      useRootNavigator: false,
      builder: (_) => ExchangePairDialog(
        wanted: item,
        loadOwnToys: () => _myExchangeToys(account, userId, excluding: item.id),
        signPhoto: (path) => account.storage.from('listing-images').createSignedUrl(path, 60),
      ),
    );
    if (!context.mounted || pair == null || account.auth.currentUser?.id != userId) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => AuthGate(exchangePair: pair, exchangeOwner: userId),
    ));
  }

  Future<PublicLinkedToy?> _loadLinkedToy(String id) async =>
      PublicLinkedToy.fromRpc(
        await db!.rpc('search_engine_toy', params: {'listing_id': id}), id,
      );

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: db!.auth.onAuthStateChange,
    builder: (context, snapshot) {
      final session = db!.auth.currentSession;
      if (exchangePair != null && session?.user.id != exchangeOwner) {
        return Scaffold(appBar: AppBar(), body: const Center(
          child: Text('Акаунт змінився. Відкрийте пропозицію знову.'),
        ));
      }
      if (session == null) {
        return childListing
            ? const AuthScreen(familyListing: true)
            : const AuthScreen();
      }
      // Family sign-in gives access to drafting, not to approving or publishing.
      if (childListing) return AddListingScreen(
        key: ValueKey(('child-listing', session.user.id)),
        childEntry: true, shelf: childShelf, shelfLabel: childShelfLabel, shelfDeal: childShelfDeal,
      );
      if (linkedListingId case final id? when !linkedContact) {
        return PublicListingLinkScreen(
          key: ValueKey((session.user.id, id)),
          autoRefresh: true,
          load: () => _loadLinkedToy(id),
          onContact: (_) => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => AuthGate(linkedListingId: id, linkedContact: true)),
          ),
        );
      }
      if (shops) return FamilyShopsScreen(repository: SupabaseFamilyShopsRepository(db!),
        detailsBuilder: (item) => ListingDetails(item: item, canContact: false, readOnly: true, showComparison: true,
          requestGuardianContact: (item) => openContactForAdult(context, item)),
        listingBuilder: (item) => ListingCard(item: item, readOnly: true,
          requestGuardianContact: (item) => openContactForAdult(context, item)));
      if (browsing) return Scaffold(
        backgroundColor: TownSection.fair.canvas,
        appBar: AppBar(backgroundColor: TownSection.fair.surface, foregroundColor: TownSection.fair.ink,
          surfaceTintColor: Colors.transparent,
          title: Text(exchangeFirst ? 'Ярмарок обміну' : 'Знайти іграшку')),
        body: CatalogScreen(
          readOnly: true,
          exchangeFirst: exchangeFirst,
          requestGuardianContact: (item) => openContactForAdult(context, item),
        ),
      );
      return GuardianPortal(key: ValueKey(session.user.id), account: db!, url: supabaseUrl,
        publishableKey: supabaseAnonKey,
        scopedClient: (token) => SupabaseClient(supabaseUrl, supabaseAnonKey,
          headers: {'x-toytown-guardian': token},
          authOptions: const AuthClientOptions(autoRefreshToken: false),
          accessToken: () async => db!.auth.currentSession?.accessToken),
        home: (context) {
          if (exchangePair case final pair?) {
            final scope = GuardianScope.of(context)!;
            return ExchangePairReview(
              pair: pair,
              signPhoto: (path) => scope.client.storage.from('listing-images').createSignedUrl(path, 60),
              send: () => _sendReviewedPair(context, scope, exchangeOwner!, pair),
              close: scope.close,
            );
          }
          final request = labelRequest;
          if (request != null) {
            final guardian = GuardianScope.of(context)!;
            return ShelfLabelApprovalScreen(
              labels: request.labels,
              close: guardian.close,
              publish: (labels) async {
                await guardian.client.rpc('publish_family_shop_labels', params: {
                  'target_shop': request.family, 'shelf_labels': labels,
                });
              },
            );
          }
          if (decorPacksPet case final pet?) {
            return DecorPacksScreen(pet: pet, close: GuardianScope.of(context)!.close);
          }
          if (partners) return PartnerOffersScreen(client: apiFor(context),
            close: GuardianScope.of(context)?.close);
          if (compareListing case final Listing listing) {
            final guardian = GuardianScope.of(context)!;
            return GuardianToyPriceScreen(client: guardian.client, listingId: listing.id,
              title: listing.title, usedPrice: listing.price, close: guardian.close);
          }
          if (linkedListingId case final id? when linkedContact) {
            final guardian = GuardianScope.of(context)!;
            return PublicListingLinkScreen(
              load: () => _loadLinkedToy(id),
              close: guardian.close,
              adult: true,
              autoRefresh: true,
              onContact: (publicToy) {
                // Continue through the existing PIN-scoped conversation RPC.
                if (GuardianScope.of(context) == null) return;
                _startListingChat(context, Listing.fromMap({
                  'id': publicToy.id, 'title': publicToy.title, 'deal_type': 'sale',
                }));
              },
            );
          }
          final item = contactListing;
          if (item == null) return HomeShell(initialTab: initialTab);
          return ListingDetails(item: item, canContact: true,
            closeGuardian: GuardianScope.of(context)?.close);
        });
    },
  );
}

Future<List<String>> _listingFamilies(SupabaseClient client, String userId) async {
  final rows = await client.from('family_members').select('family_id').eq('user_id', userId);
  return rows.map((row) => row['family_id'] as String).toList(growable: false);
}

const _swapFields = 'id,title,category,status,deal_type,photo_path';

Future<List<Listing>> _myExchangeToys(SupabaseClient account, String userId, {
  required String excluding,
}) async {
  final families = await _listingFamilies(account, userId);
  if (account.auth.currentUser?.id != userId || families.isEmpty) return [];
  final toys = <Listing>[];
  const perPage = 60;
  for (var offset = 0; ; offset += perPage) {
    final rows = await account.from('listings').select(_swapFields)
        .inFilter('family_id', families)
        .eq('status', 'approved').isFilter('deleted_at', null)
        .neq('category', otherPropertyCategory).neq('id', excluding)
        .order('created_at', ascending: false).order('id')
        .range(offset, offset + perPage - 1);
    if (account.auth.currentUser?.id != userId) return [];
    toys.addAll(rows.map(Listing.fromMap));
    if (rows.length < perPage) return toys;
  }
}

Future<void> _sendReviewedPair(BuildContext context, GuardianScope scope,
    String userId, ExchangePair pair) async {
  void requireGuardian() {
    if (!context.mounted || GuardianScope.of(context)?.client != scope.client ||
        db?.auth.currentUser?.id != userId) {
      throw StateError('Guardian approval is no longer active');
    }
  }

  requireGuardian();
  final api = scope.client;
  final families = await _listingFamilies(api, userId);
  requireGuardian();
  if (families.isEmpty || pair.wanted.id == pair.offered.id) {
    throw StateError('No eligible family toy');
  }
  final offered = await api.from('listings').select('id,title,photo_path')
      .eq('id', pair.offered.id).inFilter('family_id', families)
      .eq('status', 'approved').isFilter('deleted_at', null)
      .neq('category', otherPropertyCategory).maybeSingle();
  requireGuardian();
  final wanted = await api.from('public_listings').select('id,title,photo_path')
      .eq('id', pair.wanted.id).eq('deal_type', 'exchange').maybeSingle();
  requireGuardian();
  if (offered == null || wanted == null ||
      offered['title'] != pair.offered.title || offered['photo_path'] != pair.offered.photoPath ||
      wanted['title'] != pair.wanted.title || wanted['photo_path'] != pair.wanted.photoPath) {
    throw StateError('One of the toys changed or is no longer available');
  }
  final conversation = await api.rpc('start_listing_conversation',
      params: {'target_listing': pair.wanted.id});
  requireGuardian();
  await api.rpc('create_exchange_agreement', params: {
    'target_conversation': conversation,
    'agreement_note': pair.note,
  });
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.familyListing = false});
  final bool familyListing;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}
class _AuthScreenState extends State<AuthScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = false, busy = false;
  String? notice;
  String? error;
  Future<void> submit() async {
    if (busy) return;
    setState(() { busy = true; error = null; notice = null; });
    try {
      if (register) {
        final response = await db!.auth.signUp(email: email.text.trim(), password: password.text);
        if (mounted && response.session == null) setState(() {
          register = false;
          notice = 'Перевірте електронну пошту та підтвердьте реєстрацію. Потім поверніться сюди й увійдіть.';
        });
      } else {
        await db!.auth.signInWithPassword(email: email.text.trim(), password: password.text);
      }
    } on AuthException catch (e) { if (mounted) setState(() => error = e.message); }
      catch (e) { if (mounted) setState(() => error = 'Не вдалося виконати запит: $e'); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  void dispose() { email.dispose(); password.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Icon(Icons.toys_rounded, size: 64, color: Color(0xFF6C63D9)),
        const SizedBox(height: 12),
        const Text('ToyTown', textAlign: TextAlign.center, style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
        if (widget.familyListing)
          const Text('Попроси дорослого увійти в акаунт родини. Після входу ти зможеш додати фото й підготувати оголошення.',
            textAlign: TextAlign.center)
        else
          const Text('Іграшки знаходять нових друзів', textAlign: TextAlign.center),
        const SizedBox(height: 28),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Пароль (від 8 символів)', border: OutlineInputBorder())),
        if (notice != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(notice!)),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 18),
        FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Зачекайте…' : register ? 'Створити обліковий запис дорослого' : 'Увійти')),
        TextButton(onPressed: () => setState(() { register = !register; error = null; }),
          child: Text(register ? 'Уже маєте обліковий запис? Увійти' : 'Створити обліковий запис')),
        const Text('Обліковий запис створює та контролює дорослий. Дитячі профілі не мають окремого входу.',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black54)),
      ]),
    ))),
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialTab = 0, this.loadMyListings, this.loadReviewQueue});
  final int initialTab;
  final Future<List<Listing>> Function()? loadMyListings;
  final Future<List<Map<String, dynamic>>> Function()? loadReviewQueue;
  @override
  State<HomeShell> createState() => _HomeShellState();
}
class _HomeShellState extends State<HomeShell> {
  static const pages = [CatalogScreen(), MyShopScreen(), ModerationScreen(), MapScreen(), FamilyScreen(), ChatsScreen(), AgreementsScreen()];
  static const sections = ['Каталог', 'Мої оголошення', 'На перевірці', 'Мапа України', 'Родина та налаштування', 'Повідомлення', 'Угоди й обміни'];
  late int? index = widget.initialTab == 0 ? null : widget.initialTab;
  bool more = false;
  bool signingOut = false;
  ParentDeal? selectedDeal;
  int refreshListings = 0;

  bool reviewFromMyListings = false;

  void open(int section, {bool fromMyListings = false}) => setState(() {
    index = section;
    more = false;
    selectedDeal = null;
    reviewFromMyListings = section == 2 && fromMyListings;
  });
  void browseDeal(ParentDeal deal) => setState(() {
    index = 0;
    more = false;
    selectedDeal = deal;
    reviewFromMyListings = false;
  });
  void goBack() => setState(() {
    index = index == 2 && reviewFromMyListings ? 1 : null;
    more = false;
    selectedDeal = null;
    reviewFromMyListings = false;
  });

  Future<void> addListing() async {
    final account = db;
    final user = account?.auth.currentUser;
    final scoped = GuardianScope.of(context)?.client;
    if (user == null || scoped == null || account == null) return;
    final listingId = const Uuid().v4();
    final published = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (routeContext) => ParentListingForm(
        prefillCity: () async {
          final data = await account.rpc('my_family_city');
          return data is String ? data : null;
        },
        validCity: (city) async => (await SettlementIndex.shared).containsCity(city),
        publish: (input) async {
          bool canPublish() => routeContext.mounted &&
            identical(GuardianScope.of(routeContext)?.client, scoped) &&
            account.auth.currentUser?.id == user.id;
          if (!canPublish()) throw StateError('Parent access expired');
          final member = await scoped.from('family_members').select('family_id')
            .eq('user_id', user.id).maybeSingle();
          if (!canPublish()) throw const FormatException('Відкрийте батьківський кабінет знову.');
          if (member == null) throw const FormatException('Спочатку заповніть профіль у розділі «Родина та налаштування».');
          final familyId = member['family_id'] as String;
          await scoped.from('listings').upsert(input.draft(listingId, familyId),
            onConflict: 'id', ignoreDuplicates: true);
          if (!canPublish()) return ParentPublishResult.pending;
          try {
            final row = await scoped.from('listings').select('status').eq('id', listingId)
              .eq('family_id', familyId).maybeSingle();
            if (row?['status'] == 'approved') return ParentPublishResult.published;
            if (row?['status'] != 'pending' || !canPublish()) return ParentPublishResult.pending;
            await scoped.rpc('approve_listing', params: {
              'target_listing': listingId, 'approve': true, 'note': 'Опубліковано дорослим у застосунку',
            });
            final latest = await scoped.from('listings').select('status').eq('id', listingId)
              .eq('family_id', familyId).maybeSingle();
            return latest?['status'] == 'approved'
              ? ParentPublishResult.published : ParentPublishResult.pending;
          } catch (_) {
            return ParentPublishResult.pending;
          }
        },
      ),
    ));
    if (mounted && published == true) {
      setState(() { index = 1; more = false; refreshListings++; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Оголошення опубліковано.')));
    }
  }

  Future<void> signOut() async {
    final account = db;
    if (account == null || signingOut) return;
    setState(() => signingOut = true);
    try {
      await clearChatPushForLogout(account);
      await account.auth.signOut();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не вдалося вийти з акаунта. Спробуйте ще раз.')));
    } finally {
      if (mounted) setState(() => signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = index;
    return PopScope(
      canPop: active == null && !more,
      onPopInvokedWithResult: (popped, _) { if (!popped && (active != null || more)) goBack(); },
      child: Scaffold(
        backgroundColor: TownSection.family.canvas,
        appBar: AppBar(
          backgroundColor: TownSection.family.surface,
          foregroundColor: TownSection.family.ink,
          surfaceTintColor: Colors.transparent,
          leading: active != null || more ? BackButton(onPressed: goBack) : null,
          title: Text(active == 0 && selectedDeal != null
            ? (selectedDeal == ParentDeal.sale ? 'Купівля' : selectedDeal!.label)
            : active != null ? sections[active] : more ? 'Інші розділи' : 'Кабінет батьків'),
          actions: [IconButton(tooltip: 'Заблокувати кабінет', icon: const Icon(Icons.lock_outline),
            onPressed: GuardianScope.of(context)?.close)],
        ),
        body: active != null
          ? KeyedSubtree(key: ValueKey((active, refreshListings, selectedDeal)),
              child: active == 0 && selectedDeal != null
                ? CatalogScreen(initialDealType: selectedDeal!.code)
                : active == 1
                  ? MyShopScreen(loadListings: widget.loadMyListings,
                      openReview: () => open(2, fromMyListings: true))
                  : active == 2 ? ModerationScreen(loadQueue: widget.loadReviewQueue) : pages[active])
          : more
            ? ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                for (final (i, icon) in const [(4, Icons.family_restroom_outlined), (0, Icons.storefront_outlined), (3, Icons.map_outlined)])
                  ListTile(leading: Icon(icon), title: Text(sections[i]), trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(i)),
                const Divider(),
                ListTile(leading: const Icon(Icons.logout), title: const Text('Вийти з акаунта'),
                  onTap: signingOut ? null : signOut),
              ])
            : ParentHub(addListing: addListing, open: open, browseDeal: browseDeal, more: () => setState(() => more = true)),
      ),
    );
  }
}


Future<List<Listing>> fetchListings(BuildContext context, {bool mine = false}) async {
  final user = db!.auth.currentUser!;
  var query = apiFor(context).from('listings').select();
  if (mine) {
    final memberships = await apiFor(context).from('family_members').select('family_id').eq('user_id', user.id);
    if (memberships.isEmpty) return [];
    query = apiFor(context).from('listings').select().inFilter('family_id', memberships.map((row) => row['family_id']).toList()).isFilter('deleted_at', null);
  } else {
    query = apiFor(context).from('public_listings').select();
  }
  final rows = await query.order('created_at', ascending: false);
  return rows.map<Listing>((e) => Listing.fromMap(e)).toList();
}

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    this.readOnly = false,
    this.city,
    this.loadListings,
    this.exchangeFirst = false,
    this.initialDealType,
    this.requestGuardianContact,
  });
  final bool readOnly, exchangeFirst;
  final String? initialDealType;
  final ValueChanged<Listing>? requestGuardianContact;
  final String? city;
  final Future<List<Listing>> Function()? loadListings;
  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

enum _CatalogDeal {
  all('Усі', null),
  swap('Обмін', 'exchange'),
  gift('Дарування', 'gift'),
  sale('Продаж', 'sale');

  const _CatalogDeal(this.label, this.dealType);
  final String label;
  final String? dealType;
}

class _CatalogScreenState extends State<CatalogScreen>
    with WidgetsBindingObserver, VisibleListingsRefresh<CatalogScreen> {
  @override
  bool get refreshVisibleListings => hasBackend && widget.loadListings == null;
  @override
  Future<void> refreshListingVisibility() => refresh();

  late Future<List<Listing>> future;
  final search = TextEditingController();
  String category = 'Усі категорії';
  late _CatalogDeal deal = switch (widget.initialDealType) {
    'exchange' => _CatalogDeal.swap,
    'gift' => _CatalogDeal.gift,
    'sale' => _CatalogDeal.sale,
    _ => widget.exchangeFirst ? _CatalogDeal.swap : _CatalogDeal.all,
  };
  bool sortByPrice = false;

  String searchable(String value) => value
      .toLowerCase()
      .replaceAll(RegExp("[’ʼ'`‘]"), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  void resetFilters() {
    search.clear();
    setState(() {
      category = 'Усі категорії';
      deal = _CatalogDeal.all;
      sortByPrice = false;
    });
  }

  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<Listing>> load() async {
    final items = await (widget.loadListings?.call() ?? fetchListings(context));
    return widget.readOnly
        ? items.where((item) => item.category != otherPropertyCategory).toList()
        : items;
  }

  Future<void> refresh() async {
    final updated = load();
    setState(() {
      future = updated;
    });
    try {
      await updated;
    } catch (_) {
      // FutureBuilder displays the error.
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  List<Listing> cheapestFirst(List<Listing> listings) {
    final priced = <(int, Listing)>[];
    final remaining = <Listing>[];
    for (final entry in listings.indexed) {
      if (entry.$2.dealType == 'sale' && entry.$2.price != null) {
        priced.add(entry);
      } else {
        remaining.add(entry.$2);
      }
    }
    priced.sort((a, b) {
      final byPrice = a.$2.price!.compareTo(b.$2.price!);
      return byPrice != 0 ? byPrice : a.$1.compareTo(b.$1);
    });
    return [...priced.map((entry) => entry.$2), ...remaining];
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Listing>>(
        future: future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('Не вдалося завантажити оголошення.',
                      textAlign: TextAlign.center),
                  TextButton.icon(
                    onPressed: refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Спробувати ще раз'),
                  ),
                ]),
              ),
            );
          }
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          final term = searchable(search.text);
          final words = term.isEmpty ? const <String>[] : term.split(' ');
          final city = widget.city;
          final cityFilter = city == null ? null : normalizeSettlement(city);
          final hasFilters = search.text.isNotEmpty ||
              category != 'Усі категорії' ||
              deal != _CatalogDeal.all ||
              sortByPrice;
          final matches = snap.data!.where((item) {
            final matchesCity = cityFilter == null ||
                normalizeSettlement(item.city) == cityFilter;
            final matchesCategory =
                category == 'Усі категорії' || item.category == category;
            final matchesDeal =
                deal.dealType == null || item.dealType == deal.dealType;
            if (!matchesCity || !matchesCategory || !matchesDeal) return false;
            if (words.isEmpty) return true;
            final text = searchable([
              item.title,
              item.description,
              if (cityFilter == null) item.city,
              item.category,
            ].join(' '));
            return words.every(text.contains);
          }).toList();
          final items = sortByPrice ? cheapestFirst(matches) : matches;
          return RefreshIndicator(
            onRefresh: refresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                    child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: search,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              hintText: city == null
                                  ? 'Пошук іграшок або міста'
                                  : 'Пошук іграшок',
                              border: const OutlineInputBorder(),
                              suffixIcon: search.text.isEmpty
                                  ? null
                                  : IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: () {
                                        search.clear();
                                        setState(() {});
                                      })),
                        ),
                        const SizedBox(height: 8),
                        Semantics(
                          container: true,
                          label: 'Формат оголошень',
                          child: Wrap(spacing: 6, runSpacing: 2, children: [
                            for (final option in _CatalogDeal.values)
                              ChoiceChip(
                                key: ValueKey('catalog-deal-${option.name}'),
                                label: Text(option.label),
                                selected: deal == option,
                                onSelected: (selected) => setState(() {
                                  deal = selected ? option : _CatalogDeal.all;
                                }),
                              ),
                          ]),
                        ),
                        if (city == null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Wrap(spacing: 4, children: [
                              TextButton.icon(
                                onPressed: () => Navigator.of(context)
                                    .push(MaterialPageRoute<void>(
                                  builder: (_) => Scaffold(
                                    appBar: AppBar(
                                        title: const Text('Мапа України')),
                                    body: MapScreen(readOnly: widget.readOnly,
                                      requestGuardianContact: widget.requestGuardianContact),
                                  ),
                                )),
                                icon: const Icon(Icons.map_outlined),
                                label: const Text('Мапа'),
                              ),
                              TextButton.icon(
                                onPressed: () => Navigator.of(context)
                                    .push(MaterialPageRoute<void>(
                                  builder: (_) => FamilyShopsScreen(
                                    repository:
                                        SupabaseFamilyShopsRepository(db!),
                                    detailsBuilder: (item) => ListingDetails(
                                        item: item,
                                        canContact: !widget.readOnly,
                                        readOnly: widget.readOnly,
                                        showComparison: true,
                                        requestGuardianContact:
                                            widget.requestGuardianContact),
                                    listingBuilder: (item) => ListingCard(
                                        item: item,
                                        readOnly: widget.readOnly,
                                        requestGuardianContact:
                                            widget.requestGuardianContact),
                                  ),
                                )),
                                icon: const Icon(Icons.holiday_village_rounded),
                                label: const Text('Крамнички родин'),
                              ),
                              if (!widget.readOnly) ...[
                                TextButton.icon(
                                  onPressed: () => Navigator.of(context)
                                      .push(MaterialPageRoute<void>(
                                    builder: (_) => PartnerOffersScreen(
                                        client: apiFor(context)),
                                  )),
                                  icon: const Icon(Icons.shopping_bag_outlined),
                                  label: const Text('Партнерські магазини'),
                                ),
                                TextButton.icon(
                                  onPressed: () => Navigator.of(context)
                                      .push(MaterialPageRoute<void>(
                                    builder: (_) => const SavedListingsScreen(),
                                  )),
                                  icon: const Icon(Icons.bookmark_outline),
                                  label: const Text('Збережені оголошення'),
                                ),
                              ],
                            ]),
                          ),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          key: ValueKey(category),
                          initialValue: category,
                          decoration: const InputDecoration(
                              labelText: 'Категорія',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 8)),
                          items: ['Усі категорії', ...toyCategories, if (!widget.readOnly) otherPropertyCategory]
                              .map((v) => DropdownMenuItem(
                                  value: v,
                                  child:
                                      Text(v, overflow: TextOverflow.ellipsis)))
                              .toList(),
                          onChanged: (v) =>
                              setState(() => category = v ?? 'Усі категорії'),
                        ),
                        Row(children: [
                          Expanded(
                              child: Text('Знайдено: ${items.length}',
                                  style:
                                      Theme.of(context).textTheme.bodySmall)),
                          if (hasFilters)
                            TextButton(
                                onPressed: resetFilters,
                                child: const Text('Скинути')),
                          PopupMenuButton<bool>(
                            tooltip: 'Сортування оголошень',
                            icon: const Icon(Icons.sort),
                            initialValue: sortByPrice,
                            onSelected: (value) =>
                                setState(() => sortByPrice = value),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                  value: false, child: Text('Найновіші')),
                              PopupMenuItem(
                                  value: true, child: Text('Спочатку дешевші')),
                            ],
                          ),
                        ]),
                      ]),
                )),
                if (items.isEmpty)
                  SliverToBoxAdapter(
                      child: Padding(
                    padding: const EdgeInsets.only(top: 54),
                    child: EmptyState(
                      icon: Icons.search_off,
                      title: 'Нічого не знайдено',
                      subtitle: city != null &&
                              term.isEmpty &&
                              category == 'Усі категорії' &&
                              deal == _CatalogDeal.all
                          ? 'Для цього міста поки немає опублікованих оголошень.'
                          : 'Змініть пошуковий запит або фільтри.',
                    ),
                  ))
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    sliver: SliverList.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 4),
                      itemBuilder: (_, i) => ListingCard(
                        key: ValueKey(items[i].id),
                        item: items[i],
                        readOnly: widget.readOnly,
                        onChanged: refresh,
                        requestGuardianContact: widget.requestGuardianContact,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      );
}

enum _OwnListingGroup {
  pending('Очікують підтвердження', Icons.schedule, Color(0xffffedc8)),
  published('Опубліковані', Icons.storefront_outlined, Color(0xffdef3e9)),
  other('Архів і відхилені', Icons.inventory_2_outlined, Color(0xffeee9f8));

  const _OwnListingGroup(this.title, this.icon, this.tint);
  final String title;
  final IconData icon;
  final Color tint;

  static _OwnListingGroup forStatus(String status) => switch (status) {
    'approved' => published,
    'pending' => pending,
    _ => other,
  };
}

Future<ToyIdentity?> _openOwnIdentityEditor(
    BuildContext context, Listing item, ToyIdentity initial) async {
  final guardian = GuardianScope.of(context);
  if (guardian == null) return null;
  return Navigator.of(context).push<ToyIdentity>(MaterialPageRoute(
    builder: (editorContext) => ToyIdentityEditor(
      title: item.title,
      initial: initial,
      save: (value) async {
        final active = GuardianScope.of(editorContext);
        if (!editorContext.mounted || !identical(active?.client, guardian.client)) {
          throw StateError('Adult access expired');
        }
        await guardian.client.rpc('edit_listing_identity', params: {
          'target_listing': item.id,
          'toy_brand': value.brand,
          'manufacturer_article': value.model,
        });
      },
    ),
  ));
}

class MyShopScreen extends StatefulWidget {
  const MyShopScreen({super.key, this.loadListings, this.deleteListing, this.openReview});
  final Future<List<Listing>> Function()? loadListings;
  final Future<void> Function(String)? deleteListing;
  final VoidCallback? openReview;
  @override
  State<MyShopScreen> createState() => _MyShopScreenState();
}
class _MyShopScreenState extends State<MyShopScreen> {
  late Future<List<Listing>> future;
  Future<List<Listing>> load() => widget.loadListings?.call() ?? fetchListings(context, mine: true);
  @override
  void initState() { super.initState(); future = load(); }
  Future<void> refresh() async => setState(() { future = load(); });
  Future<void> deleteListing(String id) async {
    if (widget.deleteListing != null) {
      await widget.deleteListing!(id);
    } else {
      await apiFor(context).rpc('delete_own_listing', params: {'target_listing': id});
    }
    if (mounted) await refresh();
  }

  Future<void> editIdentity(Listing item) async {
    final saved = await _openOwnIdentityEditor(context, item,
      (brand: item.brand, model: item.modelCode));
    if (mounted && saved != null) await refresh();
  }

  Widget groupHeading(_OwnListingGroup group, int count) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: ListTile(
      key: ValueKey('my-listings-${group.name}'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      tileColor: group.tint,
      textColor: const Color(0xff30253e),
      iconColor: const Color(0xff49365d),
      leading: Icon(group.icon),
      title: Text('${group.title} · $count', style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: group == _OwnListingGroup.pending
        ? Text(widget.openReview != null ? 'Відкрити перевірку' : 'Ще не видно на ярмарку')
        : null,
      trailing: group == _OwnListingGroup.pending && widget.openReview != null
          ? const Icon(Icons.chevron_right) : null,
      onTap: group == _OwnListingGroup.pending ? widget.openReview : null,
    ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Listing>>(
    future: future,
    builder: (context, snap) {
      if (snap.hasError) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Не вдалося завантажити оголошення.'),
        TextButton(onPressed: refresh, child: const Text('Спробувати ще раз')),
      ]));
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      final rows = snap.data!;
      final grouped = {for (final group in _OwnListingGroup.values) group: <Listing>[]};
      for (final item in rows) {
        grouped[_OwnListingGroup.forStatus(item.status)]!.add(item);
      }
      final adult = GuardianScope.of(context) != null;
      return RefreshIndicator(
        onRefresh: refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (rows.isEmpty)
              const SliverToBoxAdapter(child: Padding(
                padding: EdgeInsets.fromLTRB(12, 36, 12, 12),
                child: EmptyState(icon: Icons.add_box_outlined, title: 'Ваша крамничка порожня',
                  subtitle: 'Додайте іграшку через «Додати оголошення» у крамничці.'),
              )),
            for (final group in grouped.keys)
              if (grouped[group]!.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  sliver: SliverList.builder(
                    itemCount: grouped[group]!.length + 1,
                    itemBuilder: (context, index) {
                      final items = grouped[group]!;
                      if (index == 0) return groupHeading(group, items.length);
                      final item = items[index - 1];
                      return Padding(
                        key: ValueKey(item.id),
                        padding: const EdgeInsets.only(bottom: 5),
                        child: ListingCard(item: item, showStatus: true,
                          onDelete: () => deleteListing(item.id), onChanged: refresh,
                          onEditIdentity: adult && group != _OwnListingGroup.other
                            ? () => editIdentity(item) : null),
                      );
                    },
                  ),
                ),
          ],
        ),
      );
    },
  );
}

class ListingCard extends StatefulWidget {
  final Listing item; final bool showStatus, readOnly;
  final VoidCallback? onUnsaved;
  final ValueChanged<Listing>? requestGuardianContact;
  final Future<void> Function()? onDelete;
  final Future<void> Function()? onChanged, onEditIdentity;
  final Future<String> Function(String)? loadPhoto;
  const ListingCard({super.key, required this.item, this.showStatus = false, this.readOnly = false, this.onUnsaved, this.onDelete, this.onChanged, this.loadPhoto, this.requestGuardianContact, this.onEditIdentity});
  @override
  State<ListingCard> createState() => _ListingCardState();
}
class _ListingCardState extends State<ListingCard> {
  bool saved = false, saving = false;
  @override
  void initState() { super.initState(); if (!widget.showStatus && !widget.readOnly) _loadSaved(); }
  Future<void> _loadSaved() async {
    try {
      final member = await apiFor(context).from('family_members').select('family_id').eq('user_id', db!.auth.currentUser!.id).maybeSingle();
      if (member == null) return;
      final row = await apiFor(context).from('saved_listings').select('listing_id').eq('family_id', member['family_id']).eq('listing_id', widget.item.id).maybeSingle();
      if (mounted) setState(() => saved = row != null);
    } catch (_) {}
  }
  Future<void> _toggleSaved() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final member = await apiFor(context).from('family_members').select('family_id').eq('user_id', db!.auth.currentUser!.id).maybeSingle();
      if (member == null) throw Exception('Спочатку створіть профіль родини у вкладці «Родина».');
      if (saved) {
        await apiFor(context).from('saved_listings').delete().eq('family_id', member['family_id']).eq('listing_id', widget.item.id);
      } else {
        await apiFor(context).from('saved_listings').insert({'family_id': member['family_id'], 'listing_id': widget.item.id});
      }
      if (mounted) { setState(() => saved = !saved); if (!saved) widget.onUnsaved?.call(); }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не вдалося зберегти: $e')));
    } finally { if (mounted) setState(() => saving = false); }
  }
  Future<String> signedPhoto(String path) => apiFor(context)
      .storage.from('listing-images').createSignedUrl(path, 60);

  Future<void> openDetails() async {
    final deleted = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
      builder: (_) => ListingDetails(
        item: widget.item,
        showComparison: !widget.showStatus,
        canContact: !widget.showStatus && !widget.readOnly,
        readOnly: widget.readOnly,
        onDelete: widget.onDelete,
        onIdentityChanged: widget.onChanged,
        requestGuardianContact: widget.requestGuardianContact,
      ),
    ));
    if (deleted == true && mounted) await widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final showStatus = widget.showStatus;
    final canContact = !showStatus && !widget.readOnly;
    final text = Theme.of(context).textTheme;
    final format = switch (item.dealType) {
      'gift' => 'Дарують',
      'exchange' => 'Обмін',
      _ => item.price == null ? 'Продаж' : '${item.price} грн',
    };
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListingThumbnail(
                  path: item.photoPath,
                  loadPhoto: widget.loadPhoto ?? signedPhoto,
                  onOpen: openDetails,
                ),
                const SizedBox(width: 10),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold, height: 1.2,
                    )),
                    const SizedBox(height: 4),
                    Text(format, style: text.labelLarge?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    )),
                    if (item.city.isNotEmpty || item.category.isNotEmpty)
                      Text(
                        [item.city, item.category].where((value) => value.isNotEmpty).join(' · '),
                        style: text.bodySmall?.copyWith(height: 1.2),
                      ),
                  ],
                )),
                if (canContact) IconButton(
                  tooltip: saved ? 'Прибрати зі збереженого' : 'Зберегти',
                  onPressed: saving ? null : _toggleSaved,
                  icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border,
                    color: saved ? const Color(0xFF6C63D9) : null),
                ),
              ],
            ),
            if (showStatus) StatusChip(status: item.status),
            if (item.description.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(item.description, maxLines: 3, overflow: TextOverflow.ellipsis,
                style: text.bodyMedium?.copyWith(height: 1.2)),
            ],
            Wrap(spacing: 4, children: [
              TextButton(
                onPressed: openDetails,
                child: const Text('Переглянути оголошення'),
              ),
              if (canContact) TextButton(
                onPressed: () => _startListingChat(context, item),
                child: const Text('Написати родині'),
              ),
              if (showStatus && widget.onEditIdentity != null)
                TextButton.icon(
                  key: ValueKey('quick-listing-identity-${item.id}'),
                  onPressed: widget.onEditIdentity,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Бренд і артикул'),
                ),
              if (showStatus && widget.onDelete != null) ContentDeleteButton(
                key: ValueKey('delete-listing-${item.id}'),
                kind: DeletableContent.listing,
                onDelete: widget.onDelete!,
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class SavedListingsScreen extends StatefulWidget {
  const SavedListingsScreen({super.key});
  @override
  State<SavedListingsScreen> createState() => _SavedListingsScreenState();
}
class _SavedListingsScreenState extends State<SavedListingsScreen> {
  late Future<List<Listing>> future;
  @override
  void initState() { super.initState(); future = _load(); }
  Future<List<Listing>> _load() async {
    final member = await apiFor(context).from('family_members').select('family_id').eq('user_id', db!.auth.currentUser!.id).maybeSingle();
    if (member == null) return [];
    final rows = await apiFor(context).from('saved_listings').select('listing_id').eq('family_id', member['family_id']);
    final ids = rows.map((r) => r['listing_id'].toString()).toList();
    if (ids.isEmpty) return [];
    final listings = await apiFor(context).from('public_listings').select().inFilter('id', ids).order('created_at', ascending: false);
    return listings.map<Listing>((r) => Listing.fromMap(r)).toList();
  }
  Future<void> refresh() async => setState(() { future = _load(); });
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Збережені оголошення')), body: FutureBuilder<List<Listing>>(
    future: future, builder: (context, snap) {
      if (snap.hasError) return Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Не вдалося завантажити збережене: ${snap.error}')));
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      return RefreshIndicator(onRefresh: refresh, child: snap.data!.isEmpty
        ? ListView(children: const [SizedBox(height: 90), EmptyState(icon: Icons.bookmark_border, title: 'Поки нічого не збережено', subtitle: 'Натискайте значок закладки в каталозі, щоб повернутися до оголошення пізніше.')])
        : ListView.separated(padding: const EdgeInsets.all(12), itemCount: snap.data!.length, separatorBuilder: (_, __) => const SizedBox(height: 4), itemBuilder: (_, i) => ListingCard(key: ValueKey(snap.data![i].id), item: snap.data![i], onUnsaved: refresh, onChanged: refresh)));
    }));
}

class ListingDetails extends StatefulWidget {
  const ListingDetails({super.key, required this.item, required this.canContact, this.readOnly = false,
    this.onDelete, this.requestGuardianContact, this.closeGuardian, this.signPhoto, this.showComparison = false, this.onIdentityChanged, this.checkAvailability});

  final ValueChanged<Listing>? requestGuardianContact;
  final VoidCallback? closeGuardian;
  final Future<String> Function(String)? signPhoto;
  final Listing item;
  final Future<bool> Function()? checkAvailability;
  final bool canContact, readOnly, showComparison;
  final Future<void> Function()? onDelete, onIdentityChanged;

  @override
  State<ListingDetails> createState() => _ListingDetailsState();
}

class _ListingDetailsState extends State<ListingDetails>
    with WidgetsBindingObserver, VisibleListingsRefresh<ListingDetails> {
  bool? _available;
  bool _checkingAvailability = false, _availabilityFailed = false;
  @override
  bool get refreshVisibleListings => widget.checkAvailability != null ||
      (widget.readOnly && widget.item.status == 'approved' && hasBackend);
  @override
  Future<void> refreshListingVisibility() async {
    if (_checkingAvailability) return;
    _checkingAvailability = true;
    try {
      final visible = await _canStillSeeListing();
      if (mounted) setState(() {
        _available = visible;
        _availabilityFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _availabilityFailed = true);
    } finally {
      _checkingAvailability = false;
    }
  }

  Future<bool> _canStillSeeListing() async {
    final check = widget.checkAvailability;
    if (check != null) return check();
    return await db!.from('public_listings').select('id').eq('id', widget.item.id).maybeSingle() != null;
  }

  late Future<String>? photo = loadPhoto();
  bool ownsListing = false;
  ToyIdentity? loadedIdentity;
  ToyIdentity get identity => loadedIdentity ??
    (brand: widget.item.brand, model: widget.item.modelCode);
  int comparisonRefresh = 0;

  @override
  void initState() {
    super.initState();
    ownsListing = widget.onDelete != null;
    if (!ownsListing && !widget.readOnly) checkOwner();
    if (refreshVisibleListings) refreshListingVisibility();
  }
  Future<void> checkOwner() async {
    if (db?.auth.currentUser == null) return;
    try {
      final members = await apiFor(context).from('family_members').select('family_id').eq('user_id', db!.auth.currentUser!.id);
      if (members.isEmpty) return;
      final row = await apiFor(context).from('listings').select('id,brand,model_code').eq('id', widget.item.id).inFilter('family_id', members.map((member) => member['family_id']).toList()).isFilter('deleted_at', null).maybeSingle();
      if (mounted && row != null) setState(() {
        ownsListing = true;
        loadedIdentity = (brand: row['brand'] as String? ?? '', model: row['model_code'] as String? ?? '');
      });
    } catch (_) { /* Ownership is never inferred after a failed request. */ }
  }
  Future<void> removeListing() async {
    if (widget.onDelete != null) { await widget.onDelete!(); }
    else { await apiFor(context).rpc('delete_own_listing', params: {'target_listing': widget.item.id}); }
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> editIdentity() async {
    if (!ownsListing || widget.readOnly) return;
    final result = await _openOwnIdentityEditor(context, widget.item, identity);
    if (!mounted || result == null) return;
    setState(() { loadedIdentity = result; comparisonRefresh++; });
    await widget.onIdentityChanged?.call();
  }

  Future<void> editSearchVisibility() async {
    if (!ownsListing || widget.readOnly || GuardianScope.of(context) == null) return;
    final id = widget.item.id;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (editorContext) {
        SupabaseClient scopedClient() {
          final scope = GuardianScope.of(editorContext);
          if (scope == null) throw StateError('Adult access expired');
          return scope.client;
        }
        return ListingSearchVisibilityScreen(
          load: () async => await scopedClient().rpc<String?>(
            'listing_search_public_title', params: {'listing_id': id},
          ),
          save: (title) async {
            await scopedClient().rpc('set_listing_search_visibility',
              params: {'listing_id': id, 'public_title': title});
          },
        );
      },
    ));
  }

  Future<String>? loadPhoto() {
    final path = widget.item.photoPath;
    if (path == null || path.isEmpty) return null;
    return Future.sync(() => widget.signPhoto?.call(path) ??
      apiFor(context).storage.from('listing-images').createSignedUrl(path, 60));
  }

  Widget photoContent(Future<String> source, Widget Function(String) buildImage,
      VoidCallback retry) => FutureBuilder<String>(
    future: source,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      final url = snapshot.data;
      if (url == null || url.isEmpty) return photoError(retry);
      return buildImage(url);
    },
  );

  Widget photoError(VoidCallback retry) => Center(child: TextButton(
    onPressed: retry, child: const Text('Не вдалося відкрити фото. Повторити'),
  ));

  void openFullPhoto(String url) {
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) =>
      _FullListingPhoto(title: widget.item.title, initialUrl: url, reload: loadPhoto,
        canStillSee: refreshVisibleListings ? _canStillSeeListing : null),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (refreshVisibleListings && (_available != true || _availabilityFailed)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Іграшка')),
        body: Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: _availabilityFailed
            ? Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Не вдалося перевірити, чи доступна іграшка.'),
                TextButton(onPressed: refreshListingVisibility, child: const Text('Перевірити ще раз')),
              ])
            : _available == false
              ? const Text('Ця іграшка більше недоступна.')
              : const CircularProgressIndicator(),
        )),
      );
    }
    final item = widget.item;
    final text = Theme.of(context).textTheme;
    final format = switch (item.dealType) {
      'gift' => 'Дарують',
      'exchange' => 'Обмін',
      _ => 'Продаж',
    };
    return Scaffold(
      appBar: AppBar(
        leading: widget.closeGuardian == null ? null : BackButton(onPressed: widget.closeGuardian),
        title: Text(item.title),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (photo != null)
              SizedBox(height: 260, child: photoContent(photo!, (url) => Material(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                child: InkWell(
                  key: const ValueKey('enlarge-listing-photo'),
                  onTap: () => openFullPhoto(url),
                  child: Stack(fit: StackFit.expand, children: [
                    Image.network(url, fit: BoxFit.contain, semanticLabel: 'Фото іграшки',
                      errorBuilder: (_, __, ___) => photoError(() => setState(() => photo = loadPhoto()))),
                    const Positioned(right: 10, bottom: 8, child: Chip(
                      avatar: Icon(Icons.zoom_in), label: Text('Збільшити фото'))),
                  ]),
                ),
              ), () => setState(() => photo = loadPhoto())))
            else
              const Text('Фото не додано'),
            const SizedBox(height: 10),
            Text(item.title, style: text.headlineSmall?.copyWith(height: 1.2)),
            const SizedBox(height: 4),
            Text([
              if (item.dealType == 'sale' && item.price != null) '${item.price} грн' else format,
              if (item.city.isNotEmpty) item.city,
              if (item.category.isNotEmpty) item.category,
            ].join(' · '), style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600, height: 1.2)),
            const SizedBox(height: 8),
            if (item.status == 'pending' && !widget.canContact) const StatusChip(status: 'pending'),
            Text(item.description, style: text.bodyMedium?.copyWith(height: 1.25)),
            if (ownsListing && !widget.readOnly && GuardianScope.of(context) != null)
              ListTile(
                key: const ValueKey('edit-own-listing-identity'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.sell_outlined),
                title: const Text('Бренд і артикул'),
                subtitle: Text(
                  identity.brand.isEmpty && identity.model.isEmpty
                    ? 'Додати для порівняння з новою іграшкою'
                    : [identity.brand, identity.model].where((value) => value.isNotEmpty).join(' · '),
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: editIdentity,
              ),
            if (ownsListing && !widget.readOnly && GuardianScope.of(context) != null &&
                item.status == 'approved' && item.dealType == 'sale' &&
                item.condition == 'used' && (item.price ?? 0) > 0)
              ListTile(
                key: const ValueKey('edit-listing-search-visibility'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.public_rounded),
                title: const Text('Показ у вебпошуку'),
                subtitle: const Text('Окрема згода на перегляд без входу'),
                trailing: const Icon(Icons.chevron_right),
                onTap: editSearchVisibility,
              ),
            if (widget.requestGuardianContact != null && item.dealType == 'exchange')
              FilledButton.icon(
                onPressed: () => widget.requestGuardianContact!(item),
                icon: const Icon(Icons.family_restroom),
                label: const Text('Запропонувати обмін'),
              ),
            if (widget.canContact && !ownsListing)
              FilledButton.icon(
                onPressed: () => _startListingChat(context, item),
                icon: const Icon(Icons.chat_bubble_outline),
                label: Text(item.dealType == 'exchange' ? 'Обговорити обмін' : 'Написати родині'),
              ),
            if ((widget.showComparison || (ownsListing && item.status == 'approved'))
                && item.condition == 'used' && db != null) ...[
              const SizedBox(height: 16),
              if (GuardianScope.of(context) != null)
                ListingPartnerOffers(key: ValueKey(comparisonRefresh),
                  client: apiFor(context), listingId: item.id, showEmpty: true)
              else
                Card(child: ListTile(
                  key: const ValueKey('listing-request-new-price'),
                  leading: const Icon(Icons.price_check_outlined),
                  title: const Text('Така сама нова'),
                  subtitle: const Text('Попроси дорослого порівняти ціни'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(
                    builder: (_) => AuthGate(compareListing: item),
                  )),
                )),
            ],
          ],
        ),
      ),
      bottomNavigationBar: ownsListing ? SafeArea(child: Padding(padding: const EdgeInsets.all(12),
        child: ContentDeleteButton(kind: DeletableContent.listing, onDelete: removeListing))) : null,
    );
  }
}

class _FullListingPhoto extends StatefulWidget {
  const _FullListingPhoto({required this.title, required this.initialUrl, required this.reload, this.canStillSee});
  final String title, initialUrl;
  final Future<String>? Function() reload;
  final Future<bool> Function()? canStillSee;
  @override
  State<_FullListingPhoto> createState() => _FullListingPhotoState();
}

class _FullListingPhotoState extends State<_FullListingPhoto>
    with WidgetsBindingObserver, VisibleListingsRefresh<_FullListingPhoto> {
  bool? _available;
  bool _checkFailed = false;
  @override
  bool get refreshVisibleListings => widget.canStillSee != null;

  @override
  void initState() {
    super.initState();
    if (refreshVisibleListings) refreshListingVisibility();
  }

  @override
  Future<void> refreshListingVisibility() async {
    try {
      final available = await widget.canStillSee!();
      if (mounted) setState(() { _available = available; _checkFailed = false; });
    } catch (_) {
      if (mounted) setState(() => _checkFailed = true);
    }
  }

  late Future<String>? url = Future.value(widget.initialUrl);

  @override
  Widget build(BuildContext context) {
    if (refreshVisibleListings && (_available != true || _checkFailed)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Фото іграшки')),
        body: Center(child: _checkFailed
          ? TextButton(onPressed: refreshListingVisibility, child: const Text('Перевірити доступність ще раз'))
          : _available == false
            ? const Text('Ця іграшка більше недоступна.')
            : const CircularProgressIndicator()),
      );
    }
    return ListingPhotoViewer(
    title: widget.title,
    photo: FutureBuilder<String>(
      future: url,
      builder: (context, snapshot) {
        Widget retry() => Center(child: FilledButton.tonal(
          onPressed: () => setState(() => url = widget.reload()),
          child: const Text('Не вдалося відкрити фото. Повторити'),
        ));
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final value = snapshot.data;
        return value == null || value.isEmpty ? retry() : Image.network(
          value, fit: BoxFit.contain, semanticLabel: 'Фото іграшки',
          errorBuilder: (_, __, ___) => retry(),
        );
      },
    ),
  );
  }
}

Future<void> _startListingChat(BuildContext context, Listing item) async {
  try { final id=await apiFor(context).rpc('start_listing_conversation',params:{'target_listing':item.id});
    if(context.mounted) await Navigator.push(context,MaterialPageRoute(builder:(_)=>ConversationScreen(conversationId:id.toString(),title:item.title, isExchange:item.dealType == 'exchange')));
  } catch(e) { if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не вдалося відкрити чат: $e'))); }
}

class StatusChip extends StatelessWidget {
  final String status; const StatusChip({super.key, required this.status});
  @override
  Widget build(BuildContext context) => Chip(label: Text(switch (status) {
    'approved' => 'Опубліковано', 'rejected' => 'Відхилено',
    'archived' => 'В архіві', _ => 'На перевірці',
  }));
}

class AddListingScreen extends StatefulWidget {
  const AddListingScreen({super.key, this.shelf, this.shelfLabel, this.shelfDeal, this.initialIdea,
    this.childEntry = false, this.selectPhoto, this.account});
  final bool childEntry;
  final SupabaseClient? account;
  final Future<XFile?> Function(ImageSource)? selectPhoto;
  final int? shelf;
  final String? shelfLabel;
  final ShelfListingDeal? shelfDeal;
  final ToyIdea? initialIdea;
  @override
  State<AddListingScreen> createState() => _AddListingScreenState();
}
class _AddListingScreenState extends State<AddListingScreen> {
  final title = TextEditingController(), description = TextEditingController(), city = TextEditingController();
  String category = 'Конструктори', condition = 'used', deal = 'gift';
  bool busy = false, pickingPhoto = false;
  Uint8List? photo;
  ListingDraftSubmission? submission;
  String? submissionOwner;
  bool get editing => !busy && !pickingPhoto && submission == null;
  final price = TextEditingController(), brand = TextEditingController(), model = TextEditingController();
  final speech = stt.SpeechToText();
  bool loadingCity = true, editCity = false;
  @override
  void initState() {
    super.initState();
    if (widget.childEntry) { category = 'Інше'; deal = ''; }
    final idea = widget.initialIdea;
    if (idea != null) {
      title.text = idea.title;
      description.text = idea.description;
      condition = idea.condition.listingValue;
      category = idea.category ?? category;
      deal = idea.format.name;
      if (deal == 'sale') price.text = idea.price?.toString() ?? '';
    }
    deal = (widget.shelfDeal ?? ShelfListingDeal.forLabel(widget.shelfLabel))?.name ?? deal;
    loadCity();
  }
  Future<void> loadCity() async {
    try {
      final client = widget.account ?? db;
      final user = client?.auth.currentUser;
      if (client == null || user == null) return;
      final settlement = await client.rpc('my_family_city');
      if (mounted && client.auth.currentUser?.id == user.id && settlement is String && city.text.isEmpty) city.text = settlement;
    } catch (_) {
      // Manual city entry remains available.
    } finally {
      if (mounted) setState(() => loadingCity = false);
    }
  }
  TextEditingController? dictating;
  Future<void> dictate(TextEditingController target) async {
    if (!editing) return;
    if (speech.isListening) {
      await speech.stop();
      if (mounted) setState(() => dictating = null);
      return;
    }
    try {
      final available = await speech.initialize(
        onStatus: (status) {
          if (mounted && (status == 'done' || status == 'notListening')) {
            setState(() => dictating = null);
          }
        },
        onError: (_) {
          if (mounted) setState(() => dictating = null);
        },
      );
      if (!mounted) return;
      final locales = available ? await speech.locales() : <stt.LocaleName>[];
      if (!mounted) return;
      final ukrainian = locales.where((l) => l.localeId.toLowerCase().startsWith('uk')).toList();
      if (!available || ukrainian.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Українське розпізнавання недоступне. Скористайся клавіатурою або її мікрофоном.')));
        return;
      }
      setState(() => dictating = target);
      final original = target.text.trim();
      await speech.listen(localeId: ukrainian.first.localeId, onResult: (result) {
        if (!mounted) return;
        final value = [original, result.recognizedWords].where((s) => s.isNotEmpty).join(' ');
        target.value = TextEditingValue(text: value, selection: TextSelection.collapsed(offset: value.length));
      });
    } catch (_) {
      if (mounted) {
        setState(() => dictating = null);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не вдалося увімкнути мікрофон. Можна ввести текст вручну.')));
      }
    }
  }
  Widget mic(TextEditingController target) => IconButton(
    tooltip: dictating == target ? 'Зупинити диктування' : 'Продиктувати українською',
    onPressed: editing ? () => dictate(target) : null,
    icon: Icon(dictating == target ? Icons.stop_circle_outlined : Icons.mic_none),
  );
  Future<void> pickPhoto(ImageSource source) async {
    if (!editing) return;
    setState(() => pickingPhoto = true);
    try {
      final picker = widget.selectPhoto;
      final selected = picker == null
          ? await ImagePicker().pickImage(source: source, imageQuality: 82,
              maxWidth: 1400, requestFullMetadata: false)
          : await picker(source);
      if (!mounted || selected == null) return;
      // Only pixels are previewed and uploaded; the original metadata is discarded.
      final pixels = await listingPhotoPixels(await selected.readAsBytes());
      if (mounted) setState(() => photo = pixels);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Не вдалося додати фото. Спробуй інший знімок або обери фото з галереї.')));
    } finally {
      if (mounted) setState(() => pickingPhoto = false);
    }
  }
  Future<ListingDraftSubmission> prepareDraft(SupabaseClient client, String userId) async {
    final toyTitle = title.text.trim();
    final settlement = city.text.trim();
    if (toyTitle.length < 2 || settlement.isEmpty) {
      throw const FormatException('Вкажіть назву і місто.');
    }
    if (widget.shelf != null && photo == null) {
      throw const FormatException('Зробіть фото іграшки або додайте його з галереї.');
    }
    if (deal.isEmpty) {
      throw const FormatException('Вибери: продати, обміняти чи подарувати.');
    }
    final amount = parseToySalePrice(price.text);
    if (deal == 'sale' && amount == null) {
      throw const FormatException('Укажіть ціну в цілих гривнях.');
    }
    if (!(await SettlementIndex.shared).containsCity(settlement)) {
      throw const FormatException('Укажіть лише назву населеного пункту України.');
    }
    final member = await client.from('family_members').select('family_id')
        .eq('user_id', userId).maybeSingle();
    if (member == null) {
      throw const FormatException('Спочатку створіть профіль родини в кабінеті батьків.');
    }
    if (!mounted) throw StateError('Draft screen closed');
    final familyId = member['family_id'];
    final id = const Uuid().v4();
    final image = photo;
    final path = image == null ? null : '$familyId/$id.png';

    return ListingDraftSubmission({
      'id': id, 'family_id': familyId, 'title': toyTitle,
      'description': description.text.trim(), 'category': category,
      'condition': condition, 'deal_type': deal, 'city': settlement,
      'photo_path': path, 'status': 'pending', 'preferred_shelf': widget.shelf,
      'price': deal == 'sale' ? amount : null,
      'brand': brand.text.trim(), 'model_code': model.text.trim(),
    }, photoPath: path);
  }

  Future<void> save() async {
    if (busy || pickingPhoto || dictating != null) return;
    setState(() => busy = true);
    try {
      final account = widget.account ?? db;
      final userId = account?.auth.currentUser?.id;
      if (account == null || userId == null ||
          (submissionOwner != null && submissionOwner != userId)) {
        throw const FormatException('Увійдіть в акаунт цієї родини.');
      }
      final draft = submission ?? await prepareDraft(account, userId);
      if (!mounted || account.auth.currentUser?.id != userId) return;
      submissionOwner = userId;
      submission = draft;
      final images = account.storage.from('listing-images');
      await draft.send(
        uploadPhoto: (path) async {
          if (account.auth.currentUser?.id != userId) {
            throw const FormatException('Увійдіть в акаунт цієї родини.');
          }
          await images.uploadBinary(path, photo!,
            fileOptions: const FileOptions(contentType: 'image/png'));
        },
        photoExists: images.exists,
        saveDraft: (row) async {
          if (account.auth.currentUser?.id != userId) {
            throw const FormatException('Увійдіть в акаунт цієї родини.');
          }
          await account.from('listings').upsert(row, onConflict: 'id', ignoreDuplicates: true);
        },
      );
      if (!mounted || account.auth.currentUser?.id != userId) return;
      if (!widget.childEntry || widget.shelf != null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Оголошення надіслано батькам на підтвердження.')));
      }
      if (widget.childEntry) {
        Navigator.pop<SavedChildDraft>(context, (
          owner: userId,
          family: draft.row['family_id']! as String,
          listing: draft.row['id']! as String,
        ));
      } else {
        Navigator.pop(context, true);
      }
    } on FormatException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Не вдалося надіслати іграшку. Перевірте інтернет і повторіть спробу.')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  @override
  void dispose() { speech.cancel(); price.dispose(); brand.dispose(); model.dispose(); title.dispose(); description.dispose(); city.dispose(); super.dispose(); }
  Widget photoControls() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('На фото має бути тільки іграшка. Без облич, адрес і номерів телефону.'),
      const SizedBox(height: 8),
      if (widget.childEntry)
        Wrap(spacing: 8, runSpacing: 4, children: [cameraButton(), galleryButton()])
      else ...[cameraButton(), galleryButton()],
      if (pickingPhoto) const LinearProgressIndicator(),
      if (photo case final pixels?) ...[
        const SizedBox(height: 6),
        Image.memory(pixels, key: const ValueKey('toy-photo-preview'),
          semanticLabel: 'Фото іграшки', height: 160, fit: BoxFit.contain),
        TextButton.icon(key: const ValueKey('toy-photo-remove'),
          onPressed: editing ? () => setState(() => photo = null) : null,
          icon: const Icon(Icons.delete_outline), label: const Text('Прибрати фото')),
      ],
    ],
  );

  Widget cameraButton() => FilledButton.tonalIcon(key: const ValueKey('toy-photo-camera'),
    onPressed: editing ? () => pickPhoto(ImageSource.camera) : null,
    icon: const Icon(Icons.camera_alt_outlined),
    label: Text(widget.childEntry ? 'Камера' : 'Сфотографувати іграшку'));

  Widget galleryButton() => OutlinedButton.icon(key: const ValueKey('toy-photo-gallery'),
    onPressed: editing ? () => pickPhoto(ImageSource.gallery) : null,
    icon: const Icon(Icons.photo_outlined),
    label: Text(widget.childEntry ? 'Галерея' : 'Обрати з галереї'));

  Widget shortCity() {
    if (loadingCity) return const Text('Завантажуємо місто родини…');
    if (editCity || city.text.trim().isEmpty) return cityField();
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
      const Icon(Icons.location_on_outlined, size: 18),
      Text(city.text, key: const ValueKey('toy-family-city')),
      TextButton(
        key: const ValueKey('toy-change-city'),
        onPressed: editing ? () => setState(() => editCity = true) : null,
        child: const Text('Змінити'),
      ),
    ]);
  }

  Widget dealControl() => Wrap(spacing: 8, runSpacing: 4, children: [
    for (final (value, label) in const [('sale', 'Продам'), ('exchange', 'Обміняю'), ('gift', 'Подарую')])
      ChoiceChip(key: ValueKey('toy-deal-$value'), label: Text(label), selected: deal == value,
        onSelected: editing ? (_) => setState(() => deal = value) : null),
  ]);

  Widget cityField() => TextField(controller: city, enabled: !loadingCity && editing,
    decoration: InputDecoration(labelText: 'Місто (без адреси)',
      border: const OutlineInputBorder(),
      helperText: loadingCity ? 'Завантажуємо місто родини…' : 'Місто з профілю родини'));
  Widget categoryField() => DropdownButtonFormField<String>(initialValue: category,
    decoration: const InputDecoration(labelText: 'Категорія'),
    items: toyCategories.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
    onChanged: editing ? (v) => setState(() => category = v!) : null);
  Widget conditionField() => DropdownButtonFormField<String>(initialValue: condition,
    decoration: const InputDecoration(labelText: 'Стан'),
    items: const [DropdownMenuItem(value: 'new', child: Text('Нова')),
      DropdownMenuItem(value: 'used', child: Text('Вживана'))],
    onChanged: editing ? (v) => setState(() => condition = v!) : null);
  Widget descriptionField() => TextField(controller: description, enabled: editing,
    maxLines: 3, decoration: InputDecoration(labelText: 'Опис (за бажанням)',
      border: const OutlineInputBorder(), suffixIcon: widget.childEntry ? null : mic(description)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.childEntry ? 'Додати іграшку'
        : widget.shelf == null ? 'Нова іграшка' : 'Нова іграшка · полиця ${widget.shelf! + 1}')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      if (widget.shelf != null)
        Text('Полиця ${widget.shelf! + 1}${(widget.shelfLabel ?? '').isEmpty ? '' : ' · ${widget.shelfLabel}'}'),
      const Text('Ти готуєш оголошення. Інші родини побачать його тільки після схвалення дорослим.'),
      const SizedBox(height: 12),
      photoControls(),
      const SizedBox(height: 12),
      TextField(controller: title, enabled: editing, maxLength: 80,
        decoration: InputDecoration(labelText: 'Назва іграшки',
          border: const OutlineInputBorder(), suffixIcon: widget.childEntry ? null : mic(title))),
      if (widget.shelfDeal case final selected?)
        ListTile(
          key: ValueKey('toy-deal-${selected.name}'),
          contentPadding: EdgeInsets.zero,
          leading: Icon(selected.icon),
          title: Text(selected.action),
        )
      else
        dealControl(),
      if (deal == 'sale') ...[
        const SizedBox(height: 8),
        TextField(controller: price, enabled: editing, keyboardType: TextInputType.number,
          maxLength: 10, decoration: const InputDecoration(labelText: 'Ціна, грн')),
      ],
      if (!widget.childEntry) ...[
        const SizedBox(height: 12),
        descriptionField(),
      ],
      const SizedBox(height: 12),
      if (widget.childEntry) ...[
        shortCity(),
        ExpansionTile(key: const ValueKey('toy-details-section'),
          title: const Text('Додати деталі'),
          childrenPadding: const EdgeInsets.only(bottom: 8),
          children: [
            descriptionField(), const SizedBox(height: 8), categoryField(),
            const SizedBox(height: 8), conditionField(),
          ]),
      ] else ...[
        cityField(),
        const SizedBox(height: 12),
        categoryField(),
        const SizedBox(height: 12),
        conditionField(),
        ExpansionTile(
          key: const ValueKey('listing-identity-section'),
          title: const Text('Бренд і артикул'),
          subtitle: const Text('Необов’язково · для порівняння цін'),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          children: [ToyIdentityFields(title: title, brand: brand, model: model, enabled: editing)],
        ),
      ],
      const SizedBox(height: 12),
      FilledButton(key: const ValueKey('toy-send-to-parent'),
        onPressed: busy || pickingPhoto || loadingCity || dictating != null ? null : save,
        child: Text(busy ? 'Збереження…' : submission == null ? 'Надіслати батькам' : 'Повторити надсилання')),
    ])),
  );
}


class ModerationScreen extends StatefulWidget {
  const ModerationScreen({super.key, this.loadQueue});
  final Future<List<Map<String, dynamic>>> Function()? loadQueue;
  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  late Future<List<Map<String, dynamic>>> future;
  bool busy = false;
  @override
  void initState() { super.initState(); future = loadPending(); }

  Future<List<Map<String, dynamic>>> loadPending() async {
    if (widget.loadQueue case final load?) return load();
    final userId = db!.auth.currentUser!.id;
    final member = await apiFor(context).from('family_members').select('family_id').eq('user_id', userId).maybeSingle();
    if (member == null) return [];
    final rows = await apiFor(context).from('listings').select('id,title,description,city,category,condition,deal_type,price,photo_path,created_at')
      .eq('family_id', member['family_id']).eq('status', 'pending').order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> decide(Map<String, dynamic> item, bool approve) async {
    if (busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(approve ? 'Опублікувати оголошення?' : 'Відхилити оголошення?'),
        content: Text(item['title'] as String? ?? ''),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Назад')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(approve ? 'Опублікувати' : 'Відхилити'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || busy) return;
    setState(() => busy = true);
    try {
      await apiFor(context).rpc('approve_listing', params: {
        'target_listing': item['id'], 'approve': approve,
        'note': approve ? 'Підтверджено дорослим у застосунку' : 'Відхилено дорослим у застосунку',
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(approve ? 'Оголошення опубліковано.' : 'Оголошення відхилено.')));
      setState(() { future = loadPending(); });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не вдалося змінити статус: $e')));
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: future,
    builder: (context, snap) {
      if (snap.hasError) return Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Помилка завантаження черги: ${snap.error}')));
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      if (snap.data!.isEmpty) return const EmptyState(icon: Icons.verified_user, title: 'Немає оголошень на перевірці', subtitle: 'Нові оголошення родини з’являться тут перед публікацією.');
      return RefreshIndicator(onRefresh: () async => setState(() { future = loadPending(); }), child: ListView.separated(
        padding: const EdgeInsets.all(12), itemCount: snap.data!.length,
        separatorBuilder: (_, __) => const SizedBox(height: 4),
        itemBuilder: (context, i) {
          final item = snap.data![i];
          final text = Theme.of(context).textTheme;
          return Card(margin: EdgeInsets.zero, child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item['title'] ?? '', style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold, height: 1.2)),
            const SizedBox(height: 4),
            Text([
              switch (item['deal_type']) {
                'sale' => item['price'] == null ? 'Продаж' : 'Продаж · ${item['price']} грн',
                'exchange' => 'Обмін',
                _ => 'Дарування',
              },
              if (item['city'] case final String city when city.isNotEmpty) city,
              item['category'] ?? 'Інше',
              item['condition'] == 'new' ? 'Нова' : 'Вживана',
            ].join(' · '), style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600, height: 1.2)),
            if (item['photo_path'] is String && (item['photo_path'] as String).isNotEmpty)
              FutureBuilder<String>(
                future: apiFor(context).storage.from('listing-images').createSignedUrl(item['photo_path'] as String, 60),
                builder: (context, photo) => photo.hasData
                  ? Image.network(photo.data!, height: 180, fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Text('Фото не завантажилося.'))
                  : Text(photo.hasError ? 'Фото недоступне.' : 'Завантаження фото…'),
              ),
            const SizedBox(height: 6),
            Text(item['description'] ?? '', style: text.bodyMedium?.copyWith(height: 1.2)),
            const SizedBox(height: 8),
            Text('Перевірте, чи немає в описі або на фото персональних даних дитини чи домашньої адреси.',
              style: text.bodySmall?.copyWith(height: 1.2)),
            const SizedBox(height: 4), Row(children: [Expanded(child: OutlinedButton(onPressed: busy ? null : () => decide(item, false), child: const Text('Відхилити'))), const SizedBox(width: 10), Expanded(child: FilledButton(onPressed: busy ? null : () => decide(item, true), child: const Text('Опублікувати')))]),
          ])));
        },
      ));
    },
  );
}

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});
  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}
class _FamilyScreenState extends State<FamilyScreen> {
  final familyName = TextEditingController(), guardianName = TextEditingController(), city = TextEditingController();
  final childNickname = TextEditingController();
  String childAgeBand = '6_8';
  bool busy = false, childBusy = false; Map<String,dynamic>? profile;
  List<Map<String,dynamic>> children = [];
  List<Map<String,dynamic>> notifications = [];
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final id = db!.auth.currentUser!.id; final row = await apiFor(context).from('family_members').select('family_id, families(name, city, guardian_name)').eq('user_id', id).maybeSingle();
      if (row != null) {
        profile = row; final f = row['families'];
        familyName.text = f['name'] ?? ''; city.text = f['city'] ?? ''; guardianName.text = f['guardian_name'] ?? '';
        final childRows = await apiFor(context).from('child_profiles').select('id,nickname,age_band,created_at').eq('family_id', row['family_id']).order('created_at');
        children = List<Map<String,dynamic>>.from(childRows);
        final noticeRows = await apiFor(context).from('family_notifications').select('id,title,body,kind,is_read,created_at').eq('family_id', row['family_id']).order('created_at', ascending: false).limit(30);
        notifications = List<Map<String,dynamic>>.from(noticeRows);
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }
  Future<void> save() async {
    if (familyName.text.trim().isEmpty || guardianName.text.trim().isEmpty || city.text.trim().isEmpty) return;
    setState(()=>busy=true);
    try {
      if (!(await SettlementIndex.shared).containsCity(city.text)) throw const FormatException('Укажіть лише назву населеного пункту України.');
      if (!mounted) return;
      await apiFor(context).rpc('save_family_profile', params: {
        'family_name': familyName.text.trim(), 'adult_name': guardianName.text.trim(), 'settlement': city.text.trim(),
      });
      await load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Профіль родини збережено.')));
    } catch(e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e'))); }
    finally { if(mounted)setState(()=>busy=false); }
  }
  Future<void> addChild() async {
    final familyId = profile?['family_id'];
    if (familyId == null || childNickname.text.trim().isEmpty) return;
    setState(() => childBusy = true);
    try {
      await apiFor(context).from('child_profiles').insert({'family_id': familyId, 'nickname': childNickname.text.trim(), 'age_band': childAgeBand});
      childNickname.clear(); await load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Дитячий профіль додано.')));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не вдалося додати профіль: $e'))); }
    finally { if (mounted) setState(() => childBusy = false); }
  }
  Future<void> markNotificationRead(String id) async {
    try { await apiFor(context).from('family_notifications').update({'is_read': true}).eq('id', id); await load(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не вдалося оновити сповіщення: $e'))); }
  }
  Future<void> deleteChild(String id) async {
    try { await apiFor(context).from('child_profiles').delete().eq('id', id); await load(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не вдалося видалити профіль: $e'))); }
  }
  @override
  void dispose(){familyName.dispose();guardianName.dispose();city.dispose();childNickname.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(16),children:[
    const Text('Профіль родини',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
    const SizedBox(height:8), const Text('Дані дорослого залишаються приватними. Не вказуйте домашню адресу.'),
    const SizedBox(height:16), TextField(controller:guardianName,decoration:const InputDecoration(labelText:'Ім’я дорослого',border:OutlineInputBorder())),
    const SizedBox(height:12), TextField(controller:familyName,decoration:const InputDecoration(labelText:'Назва родини / крамнички',border:OutlineInputBorder())),
    const SizedBox(height:12), TextField(controller:city,decoration:const InputDecoration(labelText:'Місто',border:OutlineInputBorder())),
    const SizedBox(height:16), FilledButton(onPressed:busy?null:save,child:Text(busy?'Збереження…':'Зберегти профіль')),
    if (profile != null) ...[
      const SizedBox(height:24), const Text('Сповіщення родини',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      if ((GuardianScope.of(context), db!.auth.currentUser?.id) case (final guardian?, final adult?))
        ChatPushSettings(key: ValueKey(adult), client: guardian.client, accountId: adult),
      if (notifications.isEmpty) const Text('Поки немає сповіщень.'),
      ...notifications.map((n)=>Card(child:ListTile(leading:Icon(n['kind']=='approved'?Icons.check_circle:n['kind']=='rejected'?Icons.info_outline:Icons.notifications_active,color:n['is_read']==true?Colors.grey:const Color(0xFF6C63D9)),title:Text(n['title']??''),subtitle:Text(n['body']??''),trailing:n['is_read']==true?null:IconButton(tooltip:'Позначити прочитаним',icon:const Icon(Icons.done),onPressed:()=>markNotificationRead(n['id'].toString()))))),
      const SizedBox(height:24), const Text('Дитячі профілі',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      const SizedBox(height:6), const Text('Використовуйте лише псевдонім. Не додавайте прізвище, дату народження чи інші персональні дані.'),
      const SizedBox(height:12), TextField(controller:childNickname,maxLength:32,decoration:const InputDecoration(labelText:'Псевдонім дитини',border:OutlineInputBorder())),
      const SizedBox(height:8), DropdownButtonFormField<String>(value:childAgeBand,decoration:const InputDecoration(labelText:'Вікова група'),items:const [DropdownMenuItem(value:'under_6',child:Text('До 6 років')),DropdownMenuItem(value:'6_8',child:Text('6–8 років')),DropdownMenuItem(value:'9_12',child:Text('9–12 років')),DropdownMenuItem(value:'13_17',child:Text('13–17 років'))],onChanged:(v)=>setState(()=>childAgeBand=v??'6_8')),
      const SizedBox(height:8), FilledButton.tonal(onPressed:childBusy?null:addChild,child:Text(childBusy?'Додавання…':'Додати дитячий профіль')),
      const SizedBox(height:8), ...children.map((c)=>Card(child:ListTile(title:Text(c['nickname']??''),subtitle:Text(switch(c['age_band']){'under_6'=>'До 6 років','6_8'=>'6–8 років','9_12'=>'9–12 років','13_17'=>'13–17 років',_=>'Вікова група'}),trailing:IconButton(tooltip:'Видалити',icon:const Icon(Icons.delete_outline),onPressed:()=>deleteChild(c['id'].toString()))))),
    ],
    const SizedBox(height:20), const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Батьківське підтвердження: усі нові оголошення мають статус «На перевірці». Публікація доступна лише після окремого схвалення дорослим через захищену серверну дію.'))),
  ]);
}


class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key, this.loadConversations, this.clearConversation});
  final Future<List<Map<String, dynamic>>> Function()? loadConversations;
  final Future<void> Function(String)? clearConversation;
  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}
class _ChatsScreenState extends State<ChatsScreen> {
  bool busy = false;
  List<Map<String,dynamic>> chats = [];
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try {
      if (widget.loadConversations != null) {
        final rows = await widget.loadConversations!();
        if (mounted) setState(() => chats = rows);
        return;
      }
      final rows = await apiFor(context).from('family_conversations').select('id,listing_id,created_at,updated_at,family_a,family_b,listing:listings(title,deal_type)').order('updated_at', ascending:false);
      final states = await apiFor(context).from('conversation_user_state').select('conversation_id,hidden').eq('user_id', db!.auth.currentUser!.id);
      final hidden = {for (final row in states) if (row['hidden'] == true) row['conversation_id']};
      if (mounted) setState(() => chats = List<Map<String,dynamic>>.from(rows).where((row) => !hidden.contains(row['id'])).toList());
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не вдалося завантажити чати: $e'))); }
  }
  Future<void> clearConversation(String id) async {
    if (widget.clearConversation != null) { await widget.clearConversation!(id); }
    else { await apiFor(context).rpc('clear_own_conversation', params: {'target_conversation': id}); }
    if (mounted) await load();
  }
  Future<void> startChat() async {
    final listing = TextEditingController();
    final id = await showDialog<String>(useRootNavigator: false, context:context,builder:(context)=>AlertDialog(
      title:const Text('Почати розмову'),
      content:TextField(controller:listing,decoration:const InputDecoration(labelText:'ID оголошення',hintText:'Вставте ID оголошення')),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Скасувати')),FilledButton(onPressed:()=>Navigator.pop(context,listing.text.trim()),child:const Text('Продовжити'))],
    ));
    listing.dispose();
    if (id == null || id.isEmpty) return;
    setState(()=>busy=true);
    try {
      final result = await apiFor(context).rpc('start_listing_conversation',params:{'target_listing':id});
      await load();
      if (!mounted) return;
      final conversationId = result.toString();
      await Navigator.push(context,MaterialPageRoute(builder:(_)=>ConversationScreen(conversationId:conversationId,title:'Розмова щодо оголошення')));
      await load();
    } catch(e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не вдалося створити розмову: $e'))); }
    finally { if (mounted) setState(()=>busy=false); }
  }
  @override
  Widget build(BuildContext context)=>RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(16),children:[
    Row(children:[const Expanded(child:Text('Приватні чати',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold))),FilledButton.icon(onPressed:busy?null:startChat,icon:const Icon(Icons.add_comment),label:const Text('Новий чат'))]),
    const SizedBox(height:8),const Text('Листування доступне лише дорослим учасникам родин. Не надсилайте адресу, телефон дитини або інші персональні дані.'),
    const SizedBox(height:16),
    if(chats.isEmpty) const EmptyState(icon:Icons.forum_outlined,title:'Поки немає розмов',subtitle:'Відкрийте оголошення в каталозі та натисніть «Написати родині».'),
    ...chats.map((c)=>Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.forum_outlined)),title:Text((c['listing'] is Map ? c['listing']['title'] : null) ?? 'Домовленість між родинами'),subtitle:Text('Створено: ${c['created_at'].toString().substring(0,10)}'),
      trailing: ContentDeleteButton(kind: DeletableContent.conversation, compact: true, onDelete: () => clearConversation(c['id'].toString())),
      onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ConversationScreen(conversationId:c['id'].toString(),title:(c['listing'] is Map ? c['listing']['title'] : null) ?? 'Розмова', isExchange: c['listing'] is Map && c['listing']['deal_type'] == 'exchange'))).then((_)=>load())))),
  ]));
}

class ConversationScreen extends StatefulWidget {
  final String conversationId, title;
  const ConversationScreen({super.key,required this.conversationId,required this.title,
    this.messageLoader, this.clearChat, this.currentUserId, this.removeMessage, this.isExchange = false});
  final bool isExchange;
  final Future<List<Map<String, dynamic>>> Function()? messageLoader;
  final Future<void> Function()? clearChat;
  final Future<void> Function(String)? removeMessage;
  final String? currentUserId;
  @override
  State<ConversationScreen> createState()=>_ConversationScreenState();
}
class _ConversationScreenState extends State<ConversationScreen> {
  final composer=TextEditingController();
  final deletedMessageIds = <String>{};
  List<Map<String,dynamic>> messages=[];
  bool sending=false,loading=true, proposing=false;
  @override
  void initState(){super.initState();load();}
  Future<void> load() async {
    try { final rows=widget.messageLoader != null ? await widget.messageLoader!()
      : await apiFor(context).from('family_messages').select('id,sender_user_id,body,created_at').eq('conversation_id',widget.conversationId).order('created_at');
      if(mounted)setState(()=>messages=List<Map<String,dynamic>>.from(rows)
        .where((message) => !deletedMessageIds.contains(message['id'].toString())).toList());
    } catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Помилка завантаження: $e')));}
    finally{if(mounted)setState(()=>loading=false);}
  }
  Future<void> createAgreement() async {
    if (proposing || GuardianScope.of(context) == null) return;
    setState(() => proposing = true);
    try {
      final note = await showDialog<String>(
        useRootNavigator: false,
        context: context,
        builder: (_) => widget.isExchange
            ? ExchangeProposalDialog(listingTitle: widget.title)
            : const _AgreementNoteDialog(),
      );
      if (!mounted || note == null) return;
      await apiFor(context).rpc('create_exchange_agreement', params: {
        'target_conversation': widget.conversationId,
        'agreement_note': note,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Пропозиція надіслана. Інша родина може відповісти в угодах.'),
      ));
      await openAgreements();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не вдалося надіслати пропозицію. Спробуйте ще раз.')),
      );
    } finally {
      if (mounted) setState(() => proposing = false);
    }
  }

  Future<void> openAgreements() => Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => Scaffold(
      appBar: AppBar(title: const Text('Угоди')),
      body: const AgreementsScreen(),
    )),
  );

  Future<void> send() async {
    final body=composer.text.trim(); if(body.isEmpty||sending)return;
    setState(()=>sending=true);
    try { await apiFor(context).from('family_messages').insert({'conversation_id':widget.conversationId,'sender_user_id':db!.auth.currentUser!.id,'body':body}); composer.clear(); await load(); }
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не вдалося надіслати: $e')));}
    finally{if(mounted)setState(()=>sending=false);}
  }
  Future<void> deleteMessage(String id) async {
    if (widget.removeMessage != null) {
      await widget.removeMessage!(id);
    } else {
      await apiFor(context).rpc('delete_own_message', params: {'target_message': id});
    }
    if (mounted) setState(() {
      deletedMessageIds.add(id);
      messages.removeWhere((message) => message['id'].toString() == id);
    });
  }
  Future<void> clearChat() async {
    if (widget.clearChat != null) { await widget.clearChat!(); }
    else { await apiFor(context).rpc('clear_own_conversation', params: {'target_conversation': widget.conversationId}); }
    if (mounted) Navigator.of(context).pop();
  }
  @override
  void dispose(){composer.dispose();super.dispose();}
  @override
  Widget build(BuildContext context){final myId=widget.currentUserId ?? db!.auth.currentUser!.id;return Scaffold(
    appBar:AppBar(title:Text(widget.title,maxLines:1,overflow:TextOverflow.ellipsis),actions:[
      IconButton(tooltip:'Створити домовленість',icon:const Icon(Icons.handshake_outlined),onPressed:proposing?null:createAgreement),PopupMenuButton<String>(tooltip:'Домовленість',onSelected:(v){composer.text=v;},itemBuilder:(_)=>const [PopupMenuItem(value:'Пропоную обмінятися цією іграшкою. Чи цікава вам така пропозиція?',child:Text('Запропонувати обмін')),PopupMenuItem(value:'Чи можемо домовитися про дарування цієї іграшки?',child:Text('Запропонувати дарування')),PopupMenuItem(value:'Чи зручна вам зустріч у громадському місці? Не надсилайте домашню адресу.',child:Text('Узгодити безпечну передачу'))]),IconButton(tooltip:'Оновити',onPressed:load,icon:const Icon(Icons.refresh))]),
    body:Column(children:[
      if (widget.isExchange && GuardianScope.of(context) != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(spacing: 8, children: [
            FilledButton.tonalIcon(
              onPressed: proposing ? null : createAgreement,
              icon: const Icon(Icons.swap_horiz_rounded),
              label: const Text('Запропонувати обмін'),
            ),
            TextButton(onPressed: openAgreements, child: const Text('Угоди')),
          ]),
        ),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Align(alignment: Alignment.centerRight,
        child: ContentDeleteButton(kind: DeletableContent.conversation, onDelete: clearChat))),
      Expanded(child:loading?const Center(child:CircularProgressIndicator()):messages.isEmpty?const EmptyState(icon:Icons.chat_bubble_outline,title:'Почніть розмову',subtitle:'Домовляйтеся про іграшку лише як дорослі представники родин.'):ListView.builder(padding:const EdgeInsets.all(16),itemCount:messages.length,itemBuilder:(context,i){
      final m=messages[i]; final id=m['id'].toString();
      return ConversationMessageBubble(key:ValueKey(id), body:m['body']??'',
        createdAt:m['created_at'].toString(), mine:m['sender_user_id']==myId,
        onDelete:m['sender_user_id']==myId ? ()=>deleteMessage(id) : null);
    })),
    SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(12,8,12,12),child:Row(children:[Expanded(child:TextField(controller:composer,minLines:1,maxLines:4,maxLength:1000,decoration:const InputDecoration(hintText:'Повідомлення…',counterText:'',border:OutlineInputBorder()))),const SizedBox(width:8),IconButton.filled(onPressed:sending?null:send,icon:const Icon(Icons.send))]))),
  ]));}
}

class _AgreementNoteDialog extends StatefulWidget {
  const _AgreementNoteDialog();

  @override
  State<_AgreementNoteDialog> createState() => _AgreementNoteDialogState();
}

class _AgreementNoteDialogState extends State<_AgreementNoteDialog> {
  final note = TextEditingController(
    text: 'Домовленість щодо іграшки з цієї розмови. Передачу узгоджують дорослі у громадському місці.',
  );

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Нова домовленість'),
    content: TextField(
      controller: note,
      maxLines: 3,
      maxLength: 500,
      decoration: const InputDecoration(labelText: 'Умови домовленості'),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Скасувати')),
      FilledButton(
        onPressed: () => Navigator.pop(context, note.text.trim()),
        child: const Text('Надіслати пропозицію'),
      ),
    ],
  );
}

class AgreementsScreen extends StatefulWidget {
  const AgreementsScreen({super.key, this.loadRows});
  final Future<List<Map<String, dynamic>>> Function()? loadRows;
  @override
  State<AgreementsScreen> createState() => _AgreementsScreenState();
}
class _AgreementsScreenState extends State<AgreementsScreen> {
  late Future<List<Map<String,dynamic>>> future;
  bool changing = false;
  @override
  void initState() { super.initState(); future = loadAgreements(); }
  Future<List<Map<String,dynamic>>> loadAgreements() async {
    if (widget.loadRows case final load?) return load();
    final client = apiFor(context);
    final userId = db!.auth.currentUser!.id;
    final rows = await client.from('exchange_agreements').select('id,conversation_id,listing_id,proposer_family,receiver_family,created_by,status,note,proposer_confirmed_at,receiver_confirmed_at,created_at').order('created_at', ascending:false);
    final hidden = await client.rpc('my_hidden_exchange_agreements');
    final families = await _listingFamilies(client, userId);
    if (!mounted || db?.auth.currentUser?.id != userId) return [];
    final hiddenIds = (hidden as List).map((row) => row['agreement_id'].toString()).toSet();
    return [
      for (final row in rows)
        if (!hiddenIds.contains(row['id'].toString()) &&
            (families.contains(row['proposer_family']) || families.contains(row['receiver_family'])))
          {...row, '_outgoing': families.contains(row['proposer_family'])},
    ];
  }
  Future<void> refresh() async {
    if (!mounted) return;
    final next = loadAgreements();
    setState(() => future = next);
    try { await next; } catch (_) {
      // FutureBuilder shows the load error and retry action.
    }
  }

  Future<void> act(String id, String rpc) async {
    final scope = GuardianScope.of(context);
    if (changing || scope == null) return;
    final (title, detail, confirm) = switch (rpc) {
      'hide_own_exchange_agreement' => (
        'Прибрати угоду зі списку?',
        'Угода зникне лише з вашого списку. В іншої родини вона залишиться.',
        'Прибрати',
      ),
      'confirm_exchange_handover' => (
        'Передача вже відбулася?',
        'Підтверджуйте лише фактичну передачу. Після підтвердження обома родинами оголошення зникне з каталогу.',
        'Підтвердити',
      ),
      'accept_exchange_agreement' => (
        'Погодити домовленість?',
        'Це згода на умови. Фактичну передачу потрібно підтвердити окремо.',
        'Погодити',
      ),
      'reject_exchange_agreement' => (
        'Відхилити пропозицію?',
        'Інша родина побачить, що ви відхилили пропозицію.',
        'Відхилити',
      ),
      _ => (
        'Скасувати домовленість?',
        'Інша родина побачить, що ви скасували домовленість.',
        'Скасувати домовленість',
      ),
    };
    setState(() => changing = true);
    try {
      final confirmed = await showDialog<bool>(useRootNavigator: false, context: context,
        builder: (ctx) => AlertDialog(title: Text(title), content: Text(detail), actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Назад')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirm)),
        ]),
      );
      if (!mounted || confirmed != true || GuardianScope.of(context)?.client != scope.client) return;
      await scope.client.rpc(rpc, params: {'target_agreement': id});
      if (mounted && GuardianScope.of(context)?.client == scope.client) await refresh();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Не вдалося виконати дію. Оновіть список і спробуйте ще раз.'),
      ));
    } finally {
      if (mounted) setState(() => changing = false);
    }
  }
  Future<Listing?> _loadPairToy(AgreementToy toy) async {
    final scope = GuardianScope.of(context);
    if (scope == null) return null;
    final row = await scope.client.from('listings')
        .select('id,title,photo_path,status')
        .eq('id', toy.id).eq('family_id', toy.familyId)
        .eq('status', 'approved').isFilter('deleted_at', null)
        .neq('category', otherPropertyCategory).maybeSingle();
    if (!mounted || GuardianScope.of(context)?.client != scope.client) return null;
    if (row == null) return null;
    final path = row['photo_path'];
    final prefix = '${toy.familyId}/';
    // Never ask to sign a different family's object embedded in a listing.
    final validPath = path is String && path.startsWith(prefix) &&
        RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(path.substring(prefix.length)) &&
        !path.substring(prefix.length).startsWith('.');
    return Listing.fromMap({...row, 'photo_path': validPath ? path : null});
  }

  Future<String> _signPairPhoto(String path) async {
    if (!mounted) return '';
    final scope = GuardianScope.of(context);
    if (scope == null) return '';
    return scope.client.storage.from('listing-images').createSignedUrl(path, 60);
  }

  String statusLabel(String status) => switch (status) {
    'proposed' => 'Очікує відповіді',
    'accepted' => 'Погоджено',
    'completed' => 'Передачу підтверджено обома',
    'rejected' => 'Відхилено',
    'cancelled' => 'Скасовано',
    _ => status,
  };

  Widget agreementCard(Map<String, dynamic> row, {required bool enabled}) {
    final status = row['status'] as String;
    final outgoing = row['_outgoing'] == true;
    final id = row['id'].toString();
    final proposerConfirmed = row['proposer_confirmed_at'] != null;
    final receiverConfirmed = row['receiver_confirmed_at'] != null;
    final mine = outgoing ? proposerConfirmed : receiverConfirmed;
    final theirs = outgoing ? receiverConfirmed : proposerConfirmed;
    final next = switch (status) {
      'proposed' when outgoing => 'Чекаємо на відповідь іншої родини.',
      'proposed' => 'Ваша черга: погодьте або відхиліть пропозицію.',
      'accepted' when mine => 'Ви підтвердили передачу. Чекаємо на іншу родину.',
      'accepted' when theirs => 'Інша родина вже підтвердила. Ваша черга після фактичної передачі.',
      'accepted' => 'Підтвердьте, коли передача справді відбудеться.',
      _ => null,
    };
    final active = status == 'proposed' || status == 'accepted';
    final done = const ['completed', 'cancelled', 'rejected'].contains(status);
    final pair = AgreementPairReference.fromRow(row);
    final created = DateTime.tryParse(row['created_at'].toString());
    return Card(
      key: ValueKey('agreement-$id'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.handshake_outlined, color: Color(0xFF6C63D9)),
            const SizedBox(width: 8),
            Expanded(child: Text(statusLabel(status),
              style: const TextStyle(fontWeight: FontWeight.bold))),
          ]),
          const SizedBox(height: 8),
          if (next != null) ...[
            Semantics(liveRegion: true, child: Text(next,
              key: ValueKey('agreement-next-$id'),
              style: const TextStyle(fontWeight: FontWeight.w600))),
            const SizedBox(height: 8),
          ],
          if (pair != null)
            AgreementPairSummary(
              key: ValueKey('agreement-pair-$id'),
              reference: pair,
              outgoing: outgoing,
              showPhotos: active,
              loadToy: _loadPairToy,
              signPhoto: _signPairPhoto,
            )
          else
            Text(row['note'] as String? ?? 'Домовленість щодо іграшки'),
          if (created != null) ...[
            const SizedBox(height: 6),
            Text('Створено: ${MaterialLocalizations.of(context).formatCompactDate(created.toLocal())}',
              style: const TextStyle(color: Colors.black54, fontSize: 12)),
          ],
          if (status == 'proposed' && !outgoing)
            Align(alignment: Alignment.centerRight, child: Wrap(spacing: 8, children: [
              TextButton(onPressed: enabled ? () => act(id, 'reject_exchange_agreement') : null, child: const Text('Відхилити')),
              FilledButton(onPressed: enabled ? () => act(id, 'accept_exchange_agreement') : null, child: const Text('Погодити')),
            ])),
          if (status == 'accepted' && !mine)
            Align(alignment: Alignment.centerRight, child: FilledButton.tonal(
              onPressed: enabled ? () => act(id, 'confirm_exchange_handover') : null,
              child: const Text('Підтвердити передачу'),
            )),
          if (active && !proposerConfirmed && !receiverConfirmed)
            TextButton(onPressed: enabled ? () => act(id, 'cancel_exchange_agreement') : null,
              child: const Text('Скасувати домовленість')),
          if (done)
            Align(alignment: Alignment.centerRight, child: TextButton.icon(
              key: ValueKey('hide-agreement-$id'), onPressed: enabled ? () => act(id, 'hide_own_exchange_agreement') : null,
              icon: const Icon(Icons.delete_outline), label: const Text('Прибрати зі списку'),
            )),

        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
    future: future,
    builder: (context, snap) {
      if (snap.hasError) return Center(child: Padding(padding: const EdgeInsets.all(20),
        child: TextButton(onPressed: refresh, child: const Text('Не вдалося завантажити домовленості. Повторити'))));
      final rows = snap.data;
      if (rows == null) return const Center(child: CircularProgressIndicator());
      final enabled = !changing && snap.connectionState == ConnectionState.done;
      return RefreshIndicator(onRefresh: () async { if (enabled) await refresh(); }, child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: rows.length + 1,
        itemBuilder: (context, index) {
          if (index > 0) return Padding(padding: const EdgeInsets.only(bottom: 8),
            child: agreementCard(rows[index - 1], enabled: enabled));
          return Padding(padding: const EdgeInsets.only(bottom: 14), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Домовленості родини', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              if (rows.isNotEmpty) const Text('Підтверджуйте передачу лише після фактичної зустрічі дорослих у громадському місці.'),
              TextButton.icon(key: const ValueKey('agreements-refresh'),
                onPressed: enabled ? refresh : null, icon: const Icon(Icons.refresh),
                label: const Text('Оновити домовленості')),
              if (rows.isEmpty) const EmptyState(icon: Icons.handshake_outlined,
                title: 'Домовленостей ще немає',
                subtitle: 'Надіслані й отримані пропозиції з’являться тут.'),
            ],
          ));
        },
      ));
    },
  );
}

class MapScreen extends StatelessWidget {
  const MapScreen({super.key, this.readOnly = false, this.requestGuardianContact});
  final ValueChanged<Listing>? requestGuardianContact;
  final bool readOnly;

  @override
  Widget build(BuildContext context) => FamilyShopsMapScreen(
    key: ValueKey(db!.auth.currentUser?.id),
    accountId: db!.auth.currentUser?.id,
    repository: SupabaseFamilyShopsRepository(db!),
    detailsBuilder: (item) => ListingDetails(item: item, canContact: !readOnly, readOnly: readOnly, showComparison: true,
      requestGuardianContact: requestGuardianContact),
    listingBuilder: (item) => ListingCard(item: item, readOnly: readOnly,
      requestGuardianContact: requestGuardianContact),
    openCityListings: (city) => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text('Іграшки · $city')),
        body: CatalogScreen(readOnly: readOnly, city: city,
          requestGuardianContact: requestGuardianContact),
      ),
    )),
  );
}

class EmptyState extends StatelessWidget {
  final IconData icon; final String title, subtitle;
  const EmptyState({super.key,required this.icon,required this.title,required this.subtitle});
  @override
  Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
    Icon(icon,size:54,color:const Color(0xFF6C63D9)),const SizedBox(height:12),
    Text(title,textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
    const SizedBox(height:6),Text(subtitle,textAlign:TextAlign.center,style:const TextStyle(color:Colors.black54)),
  ]));
}
