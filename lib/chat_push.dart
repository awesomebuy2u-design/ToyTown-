import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

const _native = MethodChannel('ua.toytown.app/chat_push');
bool get _onAndroid =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
int _generation = 0;

Future<Map<String, String>?> _identity() =>
    _native.invokeMapMethod<String, String>('identity');

/// Clear local notifications *before* logout. Even if the revoke RPC fails
/// offline, the native receiver no longer displays this installation's alerts.
Future<void> clearChatPushForLogout([SupabaseClient? account]) async {
  if (!_onAndroid) return;
  ++_generation;
  try {
    final identity = await _identity();
    await _native.invokeMethod<void>('disable');
    final device = identity?['device'];
    if (device != null &&
        identity?['account'] == account?.auth.currentUser?.id) {
      await account!.rpc('disable_chat_push',
          params: {'device': device}).timeout(const Duration(seconds: 3));
    }
  } catch (_) {
    // Never log device registration identifiers or block account sign-out.
  }
}

/// Call after Supabase auth initializes and on app resume/sign-in so rotated
/// FCM tokens stay current. This cannot enroll a device; that requires PIN.
Future<void> syncChatPushForSession(SupabaseClient account) async {
  if (!_onAndroid) return;
  final generation = _generation;
  try {
    final identity = await _identity();
    if (identity == null || generation != _generation) return;
    final user = account.auth.currentUser?.id;
    if (user == null || user != identity['account']) {
      await clearChatPushForLogout();
      return;
    }
    if (await _native.invokeMethod<bool>('allowed') != true) {
      // Respect a system-settings revocation without requiring the PIN again.
      await clearChatPushForLogout(account);
      return;
    }
    final token = await _native.invokeMethod<String>('token');
    if (token == null || generation != _generation) return;
    final active = await account.rpc(
      'refresh_chat_push',
      params: {'device': identity['device'], 'registration': token},
    );
    if (active == false && generation == _generation) {
      await clearChatPushForLogout(account);
    }
  } catch (_) {
    // Keep the prior consent intact across temporary network failures.
  }
}

/// Mount once above the app with the ordinary Supabase account client.
class ChatPushSessionObserver extends StatefulWidget {
  const ChatPushSessionObserver({
    super.key,
    required this.account,
    required this.child,
  });
  final SupabaseClient? account;
  final Widget child;

  @override
  State<ChatPushSessionObserver> createState() =>
      _ChatPushSessionObserverState();
}

class _ChatPushSessionObserverState extends State<ChatPushSessionObserver>
    with WidgetsBindingObserver {
  StreamSubscription<AuthState>? _auth;

  @override
  void initState() {
    super.initState();
    final account = widget.account;
    if (!_onAndroid || account == null) return;
    WidgetsBinding.instance.addObserver(this);
    _auth = account.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedOut) {
        unawaited(clearChatPushForLogout());
      } else if (state.event == AuthChangeEvent.signedIn) {
        unawaited(syncChatPushForSession(account));
      }
    }, onError: (Object _, StackTrace __) {});
    unawaited(syncChatPushForSession(account));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final account = widget.account;
    if (state == AppLifecycleState.resumed && account != null) {
      unawaited(syncChatPushForSession(account));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_auth?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Mounted below GuardianScope. [client] carries the live guardian token.
/// [accountId] comes from the normal signed-in account, not the scoped client.
class ChatPushSettings extends StatefulWidget {
  const ChatPushSettings({
    super.key,
    required this.client,
    required this.accountId,
  });
  final SupabaseClient client;
  final String accountId;

  @override
  State<ChatPushSettings> createState() => _ChatPushSettingsState();
}

class _ChatPushSettingsState extends State<ChatPushSettings> {
  bool _configured = false;
  bool _enabled = false;
  bool _exchange = false;
  bool _busy = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (!_onAndroid) return;
    try {
      final supported = await _native.invokeMethod<bool>('configured') == true;
      final identity = supported ? await _identity() : null;
      if (!mounted) return;
      setState(() {
        _configured = supported;
        _enabled = identity?['account'] == widget.accountId;
        _exchange = _enabled && identity?['exchange'] == 'true';
      });
    } catch (_) {
      // Non-native test builds and unavailable integrations stay disabled.
    }
  }

  Future<void> _toggle(bool next) async {
    if (_busy || !_configured) return;
    final client = widget.client;
    final user = widget.accountId;
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _status = null;
    });
    String? device;
    bool remoteEnabled = false;
    bool saved = false;
    bool requestedToken = false;
    try {
      if (!next) {
        device = (await _identity())?['device'];
        await _native.invokeMethod<void>('disable');
        if (mounted) {
          setState(() {
            _enabled = false;
            _exchange = false;
          });
        }
        if (device != null) {
          await client.rpc('disable_chat_push', params: {'device': device});
        }
        return;
      }
      if (await _native.invokeMethod<bool>('permission') != true) {
        if (mounted)
          setState(() {
            _status = 'Дозвольте сповіщення ToyTown у налаштуваннях Android.';
          });
        return;
      }
      if (!mounted || generation != _generation) return;
      requestedToken = true;
      final token = await _native.invokeMethod<String>('token');
      if (!mounted || generation != _generation) return;
      if (token == null) throw StateError('No push registration');
      device = const Uuid().v4();
      await client.rpc(
        'enable_chat_push',
        params: {'device': device, 'registration': token},
      );
      remoteEnabled = true;
      if (!mounted || generation != _generation) return;
      saved = await _native.invokeMethod<bool>('enable', {
            'account': user,
            'device': device,
          }) ==
          true;
      if (!saved) throw StateError('Local consent could not be saved');
      if (mounted && generation == _generation) setState(() => _enabled = true);
    } catch (_) {
      if (mounted)
        setState(() {
          _status = next
              ? 'Не вдалося увімкнути сповіщення. Перевірте інтернет і спробуйте знову.'
              : 'На цьому телефоні сповіщення вимкнені.';
        });
    } finally {
      if (next && requestedToken && (!saved || generation != _generation)) {
        // If the protected screen closed during enrollment, never preserve a
        // partially completed opt-in or send an alert to the child.
        try {
          if (generation == _generation) {
            await _native.invokeMethod<void>('disable');
          }
          if (remoteEnabled && device != null) {
            await client.rpc('disable_chat_push', params: {'device': device});
          }
        } catch (_) {
          // Without the local opt-in, incoming packets cannot display.
        }
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleExchange(bool enabled) async {
    if (_busy || !_enabled || !_configured) return;
    final generation = _generation;
    final client = widget.client;
    bool isCurrent() => mounted && generation == _generation;
    setState(() {
      _busy = true;
      _status = null;
    });
    String? device;
    var serverEnabled = false;
    var localSaved = false;
    Future<bool> setLocal(bool value) async =>
        await _native.invokeMethod<bool>('set_exchange', {
          'device': device,
          'enabled': value,
        }) ==
        true;
    Future<bool> setRemote(bool value) async =>
        await client.rpc(
          'set_exchange_push',
          params: {'device': device, 'enabled': value},
        ) ==
        true;

    try {
      final identity = await _identity();
      device = identity?['device'];
      if (!isCurrent() ||
          device == null ||
          identity?['account'] != widget.accountId) return;
      if (enabled) {
        serverEnabled = await setRemote(true);
        if (!serverEnabled) throw StateError('No opted-in device');
        if (!isCurrent()) return;
        localSaved = await setLocal(true);
        if (!localSaved) throw StateError('Local consent could not be saved');
        if (isCurrent()) setState(() => _exchange = true);
      } else {
        if (!await setLocal(false))
          throw StateError('Local consent could not be cleared');
        if (isCurrent()) setState(() => _exchange = false);
        await setRemote(false);
      }
    } catch (_) {
      if (isCurrent()) {
        setState(
          () => _status = enabled
              ? 'Не вдалося увімкнути сповіщення про обмін. Спробуйте ще раз.'
              : _exchange
                  ? 'Не вдалося вимкнути сповіщення про обмін. Спробуйте ще раз.'
                  : 'На цьому телефоні сповіщення про обмін вимкнені.',
        );
      }
    } finally {
      if (enabled && (!localSaved || !isCurrent()) && serverEnabled) {
        try {
          if (localSaved) await setLocal(false);
          await setRemote(false);
        } catch (_) {
          // The receiver checks local consent independently of the server.
        }
      }
      if (isCurrent()) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile(
            title: const Text('Сповіщення про повідомлення'),
            subtitle: Text(
              _configured
                  ? 'Показувати лише сповіщення, без тексту переписки.'
                  : 'Поки недоступні в цій збірці.',
            ),
            value: _enabled,
            onChanged: _configured && !_busy ? _toggle : null,
          ),
          if (_enabled)
            SwitchListTile(
              key: const ValueKey('exchange-push'),
              title: const Text('Сповіщення про обміни'),
              subtitle: const Text('Лише нові пропозиції, без імен і фото.'),
              value: _exchange,
              onChanged: _busy ? null : _toggleExchange,
            ),
          if (_status case final status?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(status),
            ),
        ],
      );
}
