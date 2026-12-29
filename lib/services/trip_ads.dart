import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:jidoapp/services/ad_service.dart';
import 'package:jidoapp/services/subscription_service.dart';

/// The ads of Trip Logs, a world of its own like the games hub: the rest of
/// the app's ads stand still while a trip screen is open.
///
/// - No ads at all before the first trip is saved.
/// - After that the usual limits (time or touches), counted here only, and an
///   ad only comes right after something was recorded, never while looking.
/// - From the second trip on, saving a new one takes a rewarded video or
///   Premium (see `mayAddTrips`). For two minutes after that video no other ad
///   comes.
class TripAds {
  TripAds({
    DateTime Function()? now,
    bool Function()? isPremium,
    Object Function()? pause,
    void Function(Object)? resume,
    bool Function(String trigger, int seconds, int touches)? show,
    bool Function()? isTyping,
  }) : _now = now ?? DateTime.now,
       _isPremium = isPremium ?? (() => SubscriptionService.instance.isPremium),
       _pause = pause ?? (() => AdService.instance.pauseForTrips()),
       _resume = resume ?? ((token) => AdService.instance.resumeForTrips(token)),
       _show = show ??
           ((trigger, seconds, touches) => AdService.instance.showTripAd(
             trigger: trigger,
             elapsedSeconds: seconds,
             touches: touches,
           )),
       _isTyping = isTyping ?? _textFieldFocused;

  static TripAds instance = TripAds();

  static const timeLimit = Duration(seconds: AdService.adEverySeconds);
  static const touchLimit = AdService.adEveryTouches;
  static const quietAfterReward = Duration(minutes: 2);

  /// Lets the sheet or screen that saved go away first.
  static const settle = Duration(milliseconds: 700);

  final DateTime Function() _now;
  final bool Function() _isPremium;
  final Object Function() _pause;
  final void Function(Object) _resume;
  final bool Function(String trigger, int seconds, int touches) _show;
  final bool Function() _isTyping;

  final Set<Object> _screens = {};
  Object? _token;

  /// Time spent on trip screens since the last ad, without the open stretch.
  Duration _spent = Duration.zero;
  DateTime? _since;
  int _touches = 0;
  DateTime? _rewardedAt;
  Timer? _next;

  bool get isInside => _screens.isNotEmpty;

  Duration get _elapsed => _spent + (_since == null ? Duration.zero : _now().difference(_since!));

  static bool _textFieldFocused() =>
      FocusManager.instance.primaryFocus?.context?.findAncestorStateOfType<EditableTextState>() != null;

  /// Each open trip screen enters and leaves with itself as [screen].
  void enter(Object screen) {
    if (!_screens.add(screen) || _screens.length > 1) return;
    _token = _pause();
    _since = _now();
  }

  void leave(Object screen) {
    if (!_screens.remove(screen) || isInside) return;
    _next?.cancel();
    _spent = _elapsed;
    _since = null;
    final token = _token;
    _token = null;
    if (token != null) _resume(token);
  }

  void recordTouch() {
    if (isInside) _touches++;
  }

  /// Something was added or changed by hand. [first] is the very first trip:
  /// counting starts there.
  void recorded({bool first = false}) {
    if (first) return _restart();
    if (!isInside || _isPremium()) return;
    _next?.cancel();
    _next = Timer(settle, _showIfDue);
  }

  /// A rewarded video was watched to save a trip.
  void rewarded() => _rewardedAt = _now();

  void _restart() {
    _next?.cancel();
    _spent = Duration.zero;
    _since = isInside ? _now() : null;
    _touches = 0;
  }

  void _showIfDue() {
    // Still writing: the next thing saved gets another chance.
    if (!isInside || _isPremium() || _isTyping()) return;
    final rewarded = _rewardedAt;
    if (rewarded != null && _now().difference(rewarded) < quietAfterReward) return;
    final byTouch = _touches >= touchLimit;
    if (!byTouch && _elapsed < timeLimit) return;
    // Without a loaded ad the turn is kept for the next record.
    if (_show(byTouch ? 'trip_touch' : 'trip_timer', _elapsed.inSeconds, _touches)) _restart();
  }
}

/// Marks a screen as part of Trip Logs for [TripAds].
mixin TripAdArea<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    TripAds.instance.enter(this);
  }

  @override
  void dispose() {
    TripAds.instance.leave(this);
    super.dispose();
  }
}
