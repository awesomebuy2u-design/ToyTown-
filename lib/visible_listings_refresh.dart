import 'dart:async';

import 'package:flutter/material.dart';

/// Revalidates on return/resume, and while the screen stays visible. The server
/// still decides whether a marketplace listing is active.
mixin VisibleListingsRefresh<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  bool get refreshVisibleListings;
  Future<void> refreshListingVisibility();

  static const interval = Duration(seconds: 30);
  Timer? _timer;
  bool? _onTop;
  bool _foreground = true;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    final returned = _onTop == false && current;
    _onTop = current;
    _schedule();
    if (returned) unawaited(Future<void>.microtask(_checkVisible));
  }

  void _schedule() {
    if (!refreshVisibleListings || _onTop != true || !_foreground) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(interval, (_) => unawaited(_checkVisible()));
    }
  }

  Future<void> _checkVisible() async {
    if (!mounted ||
        !refreshVisibleListings ||
        _onTop != true ||
        !_foreground ||
        _checking) return;
    _checking = true;
    try {
      await refreshListingVisibility();
    } finally {
      _checking = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _schedule();
    if (_foreground) unawaited(Future<void>.microtask(_checkVisible));
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
