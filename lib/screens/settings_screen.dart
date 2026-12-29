// lib/screens/settings_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/providers/airport_provider.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/auth_provider.dart';
import 'package:jidoapp/providers/badge_provider.dart';
import 'package:jidoapp/providers/calendar_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/providers/flight_map_settings_provider.dart';
import 'package:jidoapp/providers/itinerary_provider.dart';
import 'package:jidoapp/providers/landmarks_provider.dart';
import 'package:jidoapp/providers/passport_provider.dart';
import 'package:jidoapp/providers/personality_provider.dart';
import 'package:jidoapp/providers/subregion_provider.dart';
import 'package:jidoapp/providers/trip_log_provider.dart';
import 'package:jidoapp/providers/unesco_provider.dart';
import 'package:jidoapp/providers/visa_provider.dart';
import 'package:jidoapp/services/subscription_service.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/social/services/social_repository.dart';
import 'package:jidoapp/utils/record_merge.dart';
import 'package:jidoapp/widgets/map_border_style.dart';
import 'package:jidoapp/widgets/subscription_sheet.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jidoapp/services/storage_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  ThemeMode _themeMode = ThemeMode.system;
  bool _useWhiteBorders = false;
  double _borderThickness = MapBorderStyle.standard;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final themeString = prefs.getString('themeMode') ?? 'system';
    _useWhiteBorders = prefs.getBool('useWhiteBorders') ?? false;
    _borderThickness = MapBorderStyle.read(prefs).thickness;

    if (mounted) {
      setState(() {
        _themeMode = ThemeMode.values.firstWhere(
          (e) => e.toString().split('.').last == themeString,
          orElse: () => ThemeMode.system,
        );
        _isLoading = false;
      });
    }
  }

  Future<void> _setThemeMode(ThemeMode? themeMode) async {
    if (themeMode == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', themeMode.toString().split('.').last);
    if (mounted) {
      setState(() {
        _themeMode = themeMode;
      });
    }
  }

  Future<void> _setUseWhiteBorders(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('useWhiteBorders', value);
    if (mounted) {
      setState(() {
        _useWhiteBorders = value;
      });
    }
  }

  /// 이 계정의 서버 기록을 모두 지운다. 실패하면 예외.
  Future<void> _deleteServerRecords(User user) async {
    const limit = Duration(seconds: 20);
    await UserRecords.instance.deleteServerRecords(user.uid);

    final firestore = FirebaseFirestore.instance;
    final userDoc = firestore.collection('users').doc(user.uid);
    await userDoc.collection('badges').doc('unlocked').delete().timeout(limit);
    for (final name in ['trip_logs', 'quiz_history', 'quiz_history_expert']) {
      final docs = (await userDoc.collection(name).get().timeout(limit)).docs;
      for (var i = 0; i < docs.length; i += 400) {
        final batch = firestore.batch();
        for (final doc in docs.skip(i).take(400)) {
          batch.delete(doc.reference);
        }
        await batch.commit().timeout(limit);
      }
    }

    // 무료 체험 사용 표시는 기록이 아니므로 남긴다.
    final scores = firestore.collection('game_scores').doc(user.uid);
    final keys = (await scores.get().timeout(limit)).data()?.keys ?? const <String>[];
    final toDelete = {
      for (final key in keys)
        if (!key.startsWith('insane_trial_used_')) FieldPath([key]): FieldValue.delete(),
    };
    if (toDelete.isNotEmpty) await scores.update(toDelete).timeout(limit);
  }

  /// 친구에게 보이는 요약도 비운 기록으로 다시 쓴다. 소셜을 쓰지 않으면 할 일이 없다.
  Future<void> _clearSocialSummary(User user) async {
    try {
      final profile = await FirebaseFirestore.instance
          .collection('profiles')
          .doc(user.uid)
          .get()
          .timeout(const Duration(seconds: 10));
      if (profile.exists) {
        await SocialRepository.instance
            .syncMyProfile(user)
            .timeout(const Duration(seconds: 20));
      }
    } catch (e) {
      debugPrint('Profile summary not cleared: $e');
    }
  }

  Future<void> _resetAllData(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(tr('Confirm Reset')),
          content: Text(
            tr(
              'Are you sure you want to reset all data? This will clear all your visited countries, cities, landmarks, trip logs, and other records. This action cannot be undone.',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(tr('Cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(tr('Reset')),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    var cleared = false;
    final records = UserRecords.instance;
    // 지우는 동안 화면에 남은 옛 기록이 다시 저장되지 않게 한다.
    records.pause();
    try {
      final user = FirebaseAuth.instance.currentUser;
      // 서버부터 지운다. 서버에 닿지 못하면 기기 기록도 그대로 둔다.
      if (user != null) await _deleteServerRecords(user);

      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys().toList()) {
        if (!keepOnFullReset(key)) await prefs.remove(key);
      }
      await StorageService.instance.clearLocalDatabase();
      await records.markCleared(user?.uid);
      cleared = true;

      if (context.mounted) {
        await Future.wait([
          context.read<CountryProvider>().reloadFromServer(),
          context.read<CityProvider>().reloadFromServer(),
          context.read<AirportProvider>().reloadFromServer(),
          context.read<AirlineProvider>().reloadFromServer(),
          context.read<LandmarksProvider>().reloadFromServer(),
          context.read<UnescoProvider>().reloadFromServer(),
          context.read<SubregionProvider>().reloadFromServer(),
          context.read<CalendarProvider>().reloadFromServer(),
          context.read<ItineraryProvider>().reloadFromServer(),
          context.read<FlightMapSettingsProvider>().reloadFromServer(),
          context.read<PersonalityProvider>().reloadFromServer(),
          context.read<PassportProvider>().reloadFromServer(),
          context.read<VisaProvider>().reloadFromServer(),
          context.read<TripLogProvider>().reloadFromServer(),
        ]);
      }
      // 뱃지는 위 기록으로 계산하므로 마지막에.
      if (context.mounted) await context.read<BadgeProvider>().reloadFromServer();
      if (user != null) await _clearSocialSummary(user);
    } catch (e) {
      debugPrint('Reset error: $e');
    } finally {
      records.resume();
    }

    if (context.mounted) Navigator.of(context).pop();

    if (!cleared) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('Your changes could not be saved. Please try again.')),
          ),
        );
      }
      return;
    }

    if (context.mounted) {
      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(tr('Reset Complete')),
          content: Text(tr('All data has been reset.')),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(tr('OK')),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final countryProvider = Provider.of<CountryProvider>(context);
    final cityProvider = Provider.of<CityProvider>(context);

    // Settings is always accessible regardless of login state
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 16.0),
                    child: Center(
                      child: Text(
                        tr('Settings'),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ),

                  // ── Premium / Remove Ads ──────────────────────────
                  ListenableBuilder(
                    listenable: AppLocale.instance,
                    builder: (context, _) => ListTile(
                      leading: const Icon(Icons.language),
                      title: Text(tr('Language'), maxLines: 1, overflow: TextOverflow.ellipsis),
                      // Shown in English: the language being fetched isn't here yet.
                      subtitle: AppLocale.instance.isDownloading
                          ? Text(tr('Downloading language…'))
                          : null,
                      trailing: DropdownButton<String>(
                        borderRadius: BorderRadius.circular(16),
                        value: AppLocale.instance.language ?? 'system',
                        onChanged: (value) => AppLocale.instance.setLanguage(
                          value == 'system' ? null : value,
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'system',
                            child: Text(tr('System Default')),
                          ),
                          // Native names, never translated.
                          for (final language in AppLocale.instance.languages)
                            DropdownMenuItem(
                              value: language.code,
                              child: Text(language.name),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(),
                  Consumer<SubscriptionService>(
                    builder: (context, sub, _) => GestureDetector(
                      onTap: () => SubscriptionSheet.show(
                        context,
                        triggerContext: 'settings',
                      ),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF3DDAD7), Color(0xFF00A39F)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF3DDAD7).withOpacity(0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.workspace_premium_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tr(
                                      sub.isPremium
                                          ? 'Premium Active'
                                          : 'Remove Ads',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    tr(
                                      sub.isPremium
                                          ? 'You are subscribed. Thank you!'
                                          : sub.productDetailsFor(
                                                  sub.yearlyProductIdToOffer,
                                                ) !=
                                                null
                                          ? 'Go ad-free for ${sub.productDetailsFor(sub.yearlyProductIdToOffer)!.price} / year'
                                          : 'Go ad-free',
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.85),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              sub.isPremium
                                  ? Icons.check_circle_rounded
                                  : Icons.arrow_forward_ios,
                              color: Colors.white,
                              size: sub.isPremium ? 22 : 14,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // ── Theme ─────────────────────────────────────────
                  ListTile(
                    leading: const Icon(Icons.palette_outlined),
                    title: Text(tr('Theme'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: DropdownButton<ThemeMode>(
                      borderRadius: BorderRadius.circular(16),
                      value: _themeMode,
                      onChanged: _setThemeMode,
                      items: [
                        DropdownMenuItem(
                          value: ThemeMode.system,
                          child: Text(tr('System Default')),
                        ),
                        DropdownMenuItem(
                          value: ThemeMode.light,
                          child: Text(tr('Light')),
                        ),
                        DropdownMenuItem(
                          value: ThemeMode.dark,
                          child: Text(tr('Dark')),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),

                  SwitchListTile(
                    secondary: const Icon(Icons.public_off_outlined),
                    title: Text(tr('Include Territories')),
                    subtitle: Text(tr('Include territories in all statistics')),
                    value: countryProvider.includeTerritories,
                    onChanged: (bool value) {
                      countryProvider.toggleIncludeTerritories();
                    },
                  ),
                  const Divider(),

                  SwitchListTile(
                    secondary: const Icon(Icons.border_color_outlined),
                    title: Text(tr('Use White Borders')),
                    subtitle: Text(
                      tr(
                        'Use white borders instead of dark borders for country boundaries',
                      ),
                    ),
                    value: _useWhiteBorders,
                    onChanged: _setUseWhiteBorders,
                  ),
                  ListTile(
                    leading: const Icon(Icons.line_weight_rounded),
                    title: Text(tr('Border Thickness')),
                    subtitle: Slider(
                      value: _borderThickness,
                      max: MapBorderStyle.max,
                      divisions: 20,
                      onChanged: (value) =>
                          setState(() => _borderThickness = value),
                      onChangeEnd: MapBorderStyle.save,
                    ),
                  ),
                  const Divider(),

                  SwitchListTile(
                    secondary: const Icon(Icons.color_lens_outlined),
                    title: Text(tr('Use Default Country Ranking Bar Color')),
                    subtitle: Text(
                      tr(
                        'Use a single primary color for all country ranking bars instead of continent-specific colors.',
                      ),
                    ),
                    value: countryProvider.useDefaultRankingBarColor,
                    onChanged: (bool value) {
                      countryProvider.setUseDefaultRankingBarColor(value);
                    },
                  ),
                  const Divider(),

                  SwitchListTile(
                    secondary: const Icon(Icons.location_city_outlined),
                    title: Text(tr('Use Default City Ranking Bar Color')),
                    subtitle: Text(
                      tr(
                        'Use a single primary color for all city ranking bars instead of continent-specific colors.',
                      ),
                    ),
                    value: cityProvider.useDefaultCityRankingBarColor,
                    onChanged: (bool value) {
                      cityProvider.setUseDefaultCityRankingBarColor(value);
                    },
                  ),
                  const Divider(),

                  ListTile(
                    leading: const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.red,
                    ),
                    title: Text(tr('Reset All Data')),
                    subtitle: Text(
                      tr('Deletes all visited records, logs, and settings.'),
                    ),
                    onTap: () => _resetAllData(context),
                  ),
                ],
              ),
      ),
    );
  }
}
