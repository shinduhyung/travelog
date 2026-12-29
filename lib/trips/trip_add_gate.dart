import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/services/rewarded_unlock_service.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/services/trip_ads.dart';
import 'package:jidoapp/trips/trip_style.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart';
import 'package:provider/provider.dart';

/// The first trip is free; every later one takes a video or Premium.
bool tripNeedsUnlock({required int saved, required int adding, required bool premium}) =>
    !premium && saved + adding > 1;

/// Asked right before new trips are saved. False: nothing may be saved, and
/// what was entered has to stay on the screen.
Future<bool> mayAddTrips(BuildContext context, {int adding = 1}) async {
  final logs = context.read<TripLogProvider>();
  // Until the trips are read, there would seem to be none.
  while (logs.isLoading) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  if (!tripNeedsUnlock(
    saved: logs.entries.length,
    adding: adding,
    premium: SubscriptionService.instance.isPremium,
  )) {
    return true;
  }
  if (!context.mounted) return false;
  FocusManager.instance.primaryFocus?.unfocus();
  final yes = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => const TripAddGate(),
  );
  return yes == true;
}

/// Gets a video ready while a new trip is being entered.
void prepareTripVideo(TripLogProvider logs) {
  if (logs.isLoading || logs.entries.isNotEmpty) RewardedUnlockService.instance.preload();
}

class TripAddGate extends StatefulWidget {
  const TripAddGate({super.key, this.watch, this.subscribe});

  /// For tests; the real video and the real Premium sheet otherwise.
  final Future<RewardedUnlockResult> Function()? watch;
  final Future<bool> Function(BuildContext context)? subscribe;

  @override
  State<TripAddGate> createState() => _TripAddGateState();
}

class _TripAddGateState extends State<TripAddGate> {
  bool _busy = false;
  bool _wasWaiting = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    if (widget.watch != null) return;
    final ads = RewardedUnlockService.instance;
    _wasWaiting = ads.isWaiting;
    ads.addListener(_onAdStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      RewardedUnlockService.instance.preload();
      _onAdStateChanged();
    });
  }

  @override
  void dispose() {
    if (widget.watch == null) {
      RewardedUnlockService.instance.removeListener(_onAdStateChanged);
    }
    super.dispose();
  }

  void _onAdStateChanged() {
    if (!mounted) return;
    final ads = RewardedUnlockService.instance;
    final nowWaiting = ads.isWaiting;
    if (ads.isReady && _message != null) {
      setState(() => _message = null);
    } else if (_wasWaiting && !nowWaiting && !ads.isReady && !_busy) {
      setState(() {
        _message ??= 'The video is not ready yet. Please try again in a moment.';
      });
    }
    _wasWaiting = nowWaiting;
  }

  Future<void> _watch() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await (widget.watch ?? () => RewardedUnlockService.instance.watchToUnlock('trip_log_add'))();
    // Even if this sheet is gone by now: the video was watched.
    if (result == RewardedUnlockResult.unlocked) TripAds.instance.rewarded();
    if (!mounted) return;
    if (result == RewardedUnlockResult.unlocked) return Navigator.of(context).pop(true);
    setState(() {
      _busy = false;
      _message = result == RewardedUnlockResult.unavailable
          ? 'The video is not ready yet. Please try again in a moment.'
          : 'Watch the video to the end to save your trip.';
    });
  }

  Future<void> _subscribe() async {
    if (_busy) return;
    final premium = await (widget.subscribe ?? _premiumSheet)(context);
    if (mounted && premium) Navigator.of(context).pop(true);
  }

  static Future<bool> _premiumSheet(BuildContext context) async {
    await SubscriptionSheet.show(context, triggerContext: 'trip_log_add');
    return SubscriptionService.instance.isPremium;
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    return PopScope(
      canPop: !_busy,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('Save this trip'), style: TripText.display.copyWith(fontSize: 26)),
              const SizedBox(height: 8),
              Text(tr('Watch a short video or go Premium to save more than one trip.'), style: TripText.body),
              if (_message case final message?) ...[
                const SizedBox(height: 12),
                Text(tr(message), style: TripText.meta.copyWith(color: tripAccent)),
              ],
              const SizedBox(height: 24),
              ListenableBuilder(
                listenable: RewardedUnlockService.instance,
                builder: (context, _) {
                  final ads = RewardedUnlockService.instance;
                  final waiting = _busy || widget.watch == null && !ads.isReady && ads.isWaiting;
                  return FilledButton(
                    onPressed: waiting ? null : _watch,
                    style: tripPrimary(height: 54),
                    child: waiting
                        ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: tripMuted))
                        : TripLabel(tr('Watch a video'), size: 16.5),
                  );
                },
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: _busy ? null : _subscribe,
                style: tripSecondary(height: 54),
                child: TripLabel(tr('Go Premium'), size: 16.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
