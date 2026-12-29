import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jidoapp/services/affiliate_click.dart';

/// Put around a screen with partner links. Every half second it checks which
/// [AffiliateSeen] children are on screen and reports them to [AffiliateViews].
class AffiliateSeenScope extends StatefulWidget {
  const AffiliateSeenScope({super.key, required this.city, required this.source, required this.child});

  final String city;
  final String source;
  final Widget child;

  @override
  State<AffiliateSeenScope> createState() => _AffiliateSeenScopeState();
}

class _AffiliateSeenScopeState extends State<AffiliateSeenScope> {
  static const _ticksToCount = 3; // on screen at three checks in a row = one second

  late final _views = AffiliateViews(city: widget.city, source: widget.source);
  final _items = <_AffiliateSeenState, int>{};
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _views;
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) => _check());
  }

  void _check() {
    if (!mounted) return;
    // Covered by another screen, or the app is in the background: nothing is seen.
    final life = WidgetsBinding.instance.lifecycleState;
    final visible = (ModalRoute.of(context)?.isCurrent ?? true) &&
        (life == null || life == AppLifecycleState.resumed);
    final area = visible ? _rect(context.findRenderObject()) : null;
    for (final item in _items.keys.toList()) {
      final rect = area == null ? null : _rect(item.context.findRenderObject());
      var on = false;
      if (rect != null && rect.width > 0 && rect.height > 0) {
        final shown = rect.intersect(area!).intersect(Offset.zero & MediaQuery.sizeOf(context));
        on = shown.width > 0 && shown.height > 0 &&
            shown.width * shown.height >= rect.width * rect.height / 2;
      }
      final ticks = on ? _items[item]! + 1 : 0;
      _items[item] = ticks;
      if (ticks >= _ticksToCount) _views.seen(item.widget.url);
    }
  }

  static Rect? _rect(RenderObject? box) =>
      box is RenderBox && box.attached && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;

  @override
  void dispose() {
    _timer.cancel();
    _views.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// One partner link inside an [AffiliateSeenScope]; [url] is what a tap opens.
class AffiliateSeen extends StatefulWidget {
  const AffiliateSeen({super.key, required this.url, required this.child});

  final String url;
  final Widget child;

  @override
  State<AffiliateSeen> createState() => _AffiliateSeenState();
}

class _AffiliateSeenState extends State<AffiliateSeen> {
  _AffiliateSeenScopeState? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope ??= context.findAncestorStateOfType<_AffiliateSeenScopeState>()?.._items[this] = 0;
  }

  @override
  void dispose() {
    _scope?._items.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
