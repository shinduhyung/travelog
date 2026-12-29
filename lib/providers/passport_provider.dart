// lib/providers/passport_provider.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jidoapp/models/visa_data_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Firebase Imports
import 'package:firebase_auth/firebase_auth.dart';
import 'package:jidoapp/services/user_doc_loader.dart';
import 'package:jidoapp/services/user_records.dart';
import 'package:jidoapp/utils/record_loading.dart';

class PassportProvider with ChangeNotifier, RecordLoading {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Map<String, PassportData> _passportDataMap = {};
  bool _isLoading = true;

  /// 저장된 선택. 아직 고른 적이 없으면 null이고 화면에는 KOR이 보인다.
  String? _pickedIso;

  Map<String, PassportData> get passportDataMap => _passportDataMap;
  bool get isLoading => _isLoading;
  String get selectedPassportIso => _pickedIso ?? 'KOR';
  PassportData? get selectedPassportData => _passportDataMap[selectedPassportIso];

  // Mapping Territories to Sovereign States (Visa policy matches 100%)
  static const Map<String, String> _territoryMapping = {
    // USA Territories
    'ASM': 'USA', 'GUM': 'USA', 'MNP': 'USA', 'PRI': 'USA', 'VIR': 'USA',

    // France Territories
    'BLM': 'FRA', 'MAF': 'FRA', 'NCL': 'FRA', 'PYF': 'FRA',
    'SPM': 'FRA', 'WLF': 'FRA',

    // Netherlands Territories
    'ABW': 'NLD', 'CUW': 'NLD', 'SXM': 'NLD',

    // New Zealand Territories
    'COK': 'NZL', 'NIU': 'NZL',

    // Australia Territories
    'NFK': 'AUS',

    // Finland Territories
    'ALA': 'FIN',

    // UK Crown Dependencies
    'GGY': 'GBR', 'IMN': 'GBR', 'JEY': 'GBR',

    // UK Overseas Territories (British citizens since 2002)
    'AIA': 'GBR', 'BMU': 'GBR', 'CYM': 'GBR', 'FLK': 'GBR', 'GIB': 'GBR',
    'MSR': 'GBR', 'PCN': 'GBR', 'SHN': 'GBR', 'TCA': 'GBR', 'VGB': 'GBR',

    // Denmark Territories
    'FRO': 'DNK', 'GRL': 'DNK',
  };

  /// The country whose passport someone from [iso] holds.
  static String issuerOf(String iso) => _territoryMapping[iso] ?? iso;

  /// Whether [destinationIso] is the home country or a shared-passport
  /// territory of [passportIso] (shown as [VisaStatus.home] on the visa map).
  static bool isHomeDestination(String passportIso, String destinationIso) {
    final p = passportIso.toUpperCase();
    final d = destinationIso.toUpperCase();
    final issuer = issuerOf(p);
    if (d == p || issuerOf(d) == issuer) return true;
    return (issuer == 'MAR' && d == 'ESH') || (p == 'ESH' && d == 'MAR');
  }

  // Territories left out of the Global Rankings list (they share their sovereign's passport)
  static const Set<String> rankingHiddenIsos = {
    'ASM', 'GUM', 'MNP', 'PRI', 'VIR',
    'BLM', 'MAF', 'NCL', 'PYF', 'SPM', 'WLF',
    'ABW', 'CUW', 'SXM',
    'COK', 'NIU',
    'NFK',
    'ALA',
    'GGY', 'IMN', 'JEY', 'GIB',
    'AIA', 'BMU', 'CYM', 'FLK', 'MSR', 'PCN', 'SHN', 'TCA', 'VGB',
    'FRO', 'GRL',
  };

  // Drawn as part of their sovereign state, so they never appear as a destination.
  static const Set<String> _notOnMap = {'BES', 'GLP', 'GUF', 'MTQ', 'MYT', 'REU', 'SHN'};

  late final Future<void> _firstLoad;

  PassportProvider() {
    beginLoading();
    _firstLoad = loadPassportData();
  }

  @override
  String get recordsName => 'passport';

  @override
  Map<String, Object?> encodeRecords() => {'selectedPassportIso': _pickedIso};

  @override
  void decodeRecords(Map<String, Object?> values) {
    final iso = values['selectedPassportIso'];
    _pickedIso = iso is String && iso.isNotEmpty ? iso : null;
  }

  @override
  void saveRecords(Set<String> changed) => _saveUserSelection();

  /// Every passport with its rules, score and rank, from the bundled data.
  @visibleForTesting
  static Map<String, PassportData> buildPassports(
      Map<String, dynamic> visaJson, Map<String, dynamic>? territoryJson) {
    // 1. Load Basic Data. Statuses look like "free:90"; see tool/visa/README.md.
    var passports = (visaJson['passports'] as Map<String, dynamic>).map((passportIso, value) {
      final rules = value['rules'] as Map<String, dynamic>;
      final requirements = [
        for (final rule in rules.entries)
          DestinationVisaInfo(
            destinationIsoA3: rule.key,
            rawStatus: rule.value as String,
          ),
        if (territoryJson != null)
          for (final territory in territoryJson.entries)
            DestinationVisaInfo(
              destinationIsoA3: territory.key,
              rawStatus: (territory.value['exceptions'][passportIso] ??
                  territory.value['default']) as String,
            ),
      ];

      return MapEntry(passportIso, PassportData(
        passportName: value['name'] as String? ?? passportIso,
        powerRank: 0,
        visaFreeCountries: requirements
            .where((info) =>
                info.status.countsAsVisaFree &&
                !_notOnMap.contains(info.destinationIsoA3) &&
                !isHomeDestination(passportIso, info.destinationIsoA3))
            .length,
        visaRequirements: requirements,
      ));
    });

    // 2. Duplicate Territory Data (Use Sovereign Data)
    _territoryMapping.forEach((territoryIso, sovereignIso) {
      if (passports.containsKey(sovereignIso)) {
        final sovereignData = passports[sovereignIso]!;

        passports[territoryIso] = PassportData(
          passportName: territoryIso,
          powerRank: sovereignData.powerRank,
          visaFreeCountries: sovereignData.visaFreeCountries,
          visaRequirements: [
            ...sovereignData.visaRequirements,
            DestinationVisaInfo(
              destinationIsoA3: sovereignIso,
              rawStatus: 'free:0',
            ),
          ],
        );
      }
    });

    // 3. Power Rank: dense rank by visa-free count, same as the Global Rankings tab
    final rankedScores = passports.entries
        .where((e) => !rankingHiddenIsos.contains(e.key))
        .map((e) => e.value.visaFreeCountries)
        .toSet();
    return passports.map((iso, data) => MapEntry(iso, PassportData(
      passportName: data.passportName,
      powerRank: rankedScores.where((s) => s > data.visaFreeCountries).length + 1,
      visaFreeCountries: data.visaFreeCountries,
      visaRequirements: data.visaRequirements,
    )));
  }

  Future<void> loadPassportData() async {
    try {
      final String visaString = await rootBundle.loadString('assets/visa_data.json');
      String? territoryString;
      try {
        territoryString = await rootBundle.loadString('assets/territory_rules.json');
      } catch (_) {}

      final Map<String, dynamic> visaJson = json.decode(visaString);
      final Map<String, dynamic>? territoryJson = territoryString != null ? json.decode(territoryString) : null;

      _passportDataMap = buildPassports(visaJson, territoryJson);
    } catch (e) {
      print('Error loading passport data: $e');
    }
    try {
      // Load User Selection (Sync with Firebase)
      await _loadUserSelection();
    } catch (e) {
      print('Error loading passport selection: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // [SYNC] Load user's selected passport from Local & Server
  Future<void> _loadUserSelection() async {
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;
    void read(Map<String, dynamic>? server) {
      decodeRecords({'selectedPassportIso': prefs.get('selectedPassportIso')});
      final iso = server?['selectedPassportIso'];
      if (iso is! String || iso.isEmpty) return;
      _pickedIso = iso;
      prefs.setString('selectedPassportIso', iso); // Sync Local
    }

    applyLoaded(prefs, () => read(null), done: user == null);
    if (user == null) return;
    Map<String, dynamic>? server;
    try {
      server = (await UserDocLoader.instance.load(user.uid)).data();
    } catch (e) {
      print("Failed to sync passport selection from server: $e");
    }
    applyLoaded(prefs, () => read(server));
  }

  // [SYNC] Save selection
  Future<void> _saveUserSelection() async {
    final isoCode = _pickedIso;
    if (holdSave() || isoCode == null) return;
    final prefs = await SharedPreferences.getInstance();
    final user = _auth.currentUser;

    // 1. Save Local
    await prefs.setString('selectedPassportIso', isoCode);

    // 2. Save Server (백그라운드 — 오프라인 시 무한 block 방지)
    if (user != null) {
      UserRecords.instance.write(user.uid, {'selectedPassportIso': isoCode});
    }
  }

  /// [isoCode] may be a place without passport data (Western Sahara): then
  /// [selectedPassportData] is null and no visa rules are shown.
  void setSelectedPassport(String isoCode) {
    _pickedIso = isoCode;
    _saveUserSelection(); // Save & Sync
    notifyListeners();
  }
  // ─── 케이스 2: Firestore 데이터로 로컬 덮어씌우기 ──────────────────────
  Future<void> reloadFromServer() async {
    await restartLoading(_firstLoad);
    await _loadUserSelection();
    notifyListeners();
  }


}