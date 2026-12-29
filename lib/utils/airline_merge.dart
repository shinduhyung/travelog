import 'package:collection/collection.dart';
import 'package:jidoapp/models/airline_model.dart';

/// 번들 목록에 두 번 들어 있던 항공사: 예전 '이름|코드' → 남긴 이름과 코드.
/// 예전 기록과 비행 조회 결과가 옛 이름으로 들어와도 남긴 쪽에 모은다.
const _mergedAirlines = {
  'Air Do|HD': ('AIRDO', 'HD'),
  'Alliance Air|Y2': ('Alliance Air', '9I'),
  'AnadoluJet|VF': ('AnadoluJet', 'TK'),
  'Atlantic Airways Faroe Islands|RC': ('Atlantic Airways', 'RC'),
  'Bermudair Limited|2T': ('BermudAir', '2T'),
  'Canadian North|7F': ('Canadian North', '5T'),
  'Capital Airlines|JD': ('Beijing Capital Airlines', 'JD'),
  'Chair Airlines|CS': ('Chair Airlines', 'GM'),
  'City Airlines|VL': ('Lufthansa City Airlines', 'VL'),
  'Corendon Airlines Europe|8C': ('Corendon Airlines Europe', 'XR'),
  'DAT|DX': ('Danish Air Transport', 'DX'),
  'FlyErbil|HW': ('FlyErbil', 'FO'),
  'HiSky|H7': ('HiSky', 'H4'),
  'Hokkaido International Airlines|HD': ('AIRDO', 'HD'),
  'Japan Air Commuter|3X': ('Japan Air Commuter', 'JC'),
  'JetSmart Argentina|WJ': ('JetSMART Argentina', 'WJ'),
  'Jetsmart Argentina|WJ': ('JetSMART Argentina', 'WJ'),
  'LATAM Brasil|JJ': ('LATAM Brasil', 'LA'),
  'LATAM Peru|LP': ('LATAM Perú', 'LA'),
  'Maya Island Air|MW': ('Maya Island Air', '2M'),
  'Mekong Airlines|M8': ('Air Mekong', 'P8'),
  'Overland Airways|OJ': ('Overland Airways', 'OF'),
  'Panama Copa Airlines|CM': ('Copa Airlines', 'CM'),
  'Porter Airlines|P3': ('Porter Airlines', 'PD'),
  'Rex Airlines|ZL': ('Regional Express Airlines', 'ZL'),
  'Sat Airlines|HZ': ('Sakhalinskie Aviatrassy (SAT)', 'HZ'),
  'Yakutia Airlines|R3': ('Aircompany Yakutia', 'R3'),
  'Yamal Airlines|YL': ('Yamal Airlines', 'YC'),
};

/// 없어진 항공사 등과 코드를 나눠 쓸 때, 코드만 보고 고를 항공사.
const _codeOwners = {
  '1T': '1time Airline',
  '2S': 'Southwind Airlines',
  '3W': 'Malawi Airlines',
  '6Q': 'Cham Wings Airlines',
  '8Z': 'Congo Airways',
  '9R': 'SATENA',
  '9V': 'Avior Airlines',
  'A4': 'Azimuth',
  'A6': 'Air Travel',
  'AP': 'AlbaStar',
  'AT': 'Royal Air Maroc',
  'AZ': 'ITA Airways',
  'BR': 'EVA Air',
  'BU': 'Buryat Airlines Aircompany',
  'BV': 'Toki Air',
  'C6': 'Centrum Air',
  'CA': 'Air China',
  'D8': 'Norwegian Air Sweden',
  'DI': 'Marabu',
  'DJ': 'Air Djibouti',
  'DN': 'Dan Air',
  'DP': 'Pobeda',
  'ER': 'Serene Air',
  'FJ': 'Fiji Airways',
  'GT': 'Air Guilin',
  'HC': 'Air Senegal',
  'HF': "Air Côte d'Ivoire",
  'HH': 'Qanot Sharq',
  'IF': 'Fly Baghdad',
  'IP': 'Pelita Air',
  'IT': 'Tigerair Taiwan',
  'JR': 'Joy Air',
  'KF': 'Air Belgium',
  'LV': 'OpenSkies',
  'LX': 'Swiss International Air Lines',
  'MX': 'Breeze Airways',
  'MZ': 'Amakusa Airlines',
  'NE': 'Nesma Airlines',
  'OE': 'Laudamotion',
  'OV': 'SalamAir',
  'PA': 'Airblue',
  'PS': 'Ukraine International Airlines',
  'QI': 'Ibom Air',
  'RC': 'Atlantic Airways',
  'RZ': 'SANSA',
  'SI': 'Susi Air',
  'SN': 'Brussels Airlines',
  'TF': 'Braathens Regional',
  'TV': 'Tibet Airlines',
  'TW': "T'way Air",
  'UJ': 'AlMasria Universal Airlines',
  'VA': 'Virgin Australia',
  'VE': 'Clic Air',
  'VL': 'Lufthansa City Airlines',
  'VV': 'Viva Air Perú',
  'W4': 'Wizz Air Malta',
  'WE': 'Parata Air',
  'XN': 'Mexicana (State Airline)',
  'XZ': 'Aeroitalia',
  'Y9': 'Kish Air',
  'YK': 'Avia Traffic Company',
  'Z2': 'Philippines AirAsia',
};

/// [code]를 쓰는 항공사. 여럿이면 지금 그 코드를 쓰는 쪽.
Airline? airlineWithCode(Iterable<Airline> airlines, String code) {
  final owner = _codeOwners[code];
  return airlines.firstWhereOrNull((a) => a.code == code && a.name == owner) ??
      airlines.firstWhereOrNull((a) => a.code == code);
}

/// 코드로 찾는 표. 한 코드를 여럿이 쓰면 지금 그 코드를 쓰는 쪽이 들어간다.
Map<String, Airline> airlinesByCode(Iterable<Airline> airlines) {
  final byCode = <String, Airline>{};
  for (final a in airlines) {
    if (byCode[a.code]?.name != _codeOwners[a.code] || !byCode.containsKey(a.code)) byCode[a.code] = a;
  }
  return byCode;
}

/// 이름이 바뀐 것은 코드를 몰라도 이름만으로 찾는다.
final _renamedAirlines = {
  for (final e in _mergedAirlines.entries)
    if (e.key.split('|').first != e.value.$1) e.key.split('|').first: e.value,
};

/// 합쳐진 항공사면 남긴 이름과 코드, 아니면 그대로.
(String, String) currentAirline(String name, String code) =>
    _mergedAirlines['$name|$code'] ?? _renamedAirlines[name] ?? (name, code);

String? _currentName(String? name) => name == null ? null : _renamedAirlines[name]?.$1 ?? name;

Airline _withCurrentNames(Airline a) {
  for (final log in a.logs) {
    log.mileageAirline = _currentName(log.mileageAirline);
    log.upgradeMileageAirline = _currentName(log.upgradeMileageAirline);
    final name = log.airlineName;
    if (name == null) continue;
    final hadCode = (log.airlineCode ?? '').isNotEmpty && log.airlineCode != 'N/A';
    final now = currentAirline(name, log.airlineCode ?? '');
    if (now == (name, log.airlineCode ?? '')) continue;
    log.airlineName = now.$1;
    if (hadCode) log.airlineCode = now.$2;
  }
  final (name, code) = currentAirline(a.name, a.code);
  if (name == a.name && code == a.code) return a;
  return Airline(
    name: name,
    code: code,
    logs: a.logs,
    otherUsages: a.otherUsages,
    rating: a.rating,
    isFavorite: a.isFavorite,
    mileageBalance: a.mileageBalance,
  );
}

/// 예약 시스템·화물 전용처럼 승객이 탈 수 없는 항공사(번들의 hidden)를 목록에서 뺀다.
/// 사용자가 이미 기록한 것은 남긴다. 기록이 같은 코드의 다른 항공사로 옮겨 가지 않도록
/// 저장된 기록을 합친 뒤에 부른다.
void hideUnusedAirlines(List<Airline> airlines, List<dynamic> bundled) {
  final hidden = {
    for (final a in bundled)
      if (a['hidden'] == true) '${a['name']}|${a['code']}',
  };
  // 마일리지 항공사로만 적힌 곳도 쓰이는 곳이다.
  final mileage = {
    for (final a in airlines)
      for (final log in a.logs) ...[log.mileageAirline, log.upgradeMileageAirline],
  };
  airlines.removeWhere((a) =>
      hidden.contains('${a.name}|${a.code}') && !_hasUserData(a) && !mileage.contains(a.name));
}

/// 저장된 항공사를 번들 목록에 합친다.
/// 코드가 같은 항공사(Qantas/QantasLink 등)가 서로의 기록을 덮어쓰지 않도록
/// 이름을 먼저 맞추고, 남은 것만 아직 짝이 없는 같은 코드 항목에 맞춘다.
void mergeLoadedAirlines(List<Airline> airlines, List<Airline> loadedAirlines) {
  final claimed = <int>{};
  final unmatched = <Airline>[];

  for (final loaded in loadedAirlines.map(_withCurrentNames)) {
    var index = _indexWhere(airlines,
        (i, a) => !claimed.contains(i) && a.name == loaded.name && a.code == loaded.code);
    if (index == -1) index = airlines.indexWhere((a) => a.name == loaded.name);
    if (index == -1) {
      unmatched.add(loaded);
      continue;
    }
    airlines[index] = _mergeAirline(airlines[index], loaded, combine: !claimed.add(index));
  }

  for (final loaded in unmatched) {
    final hasCode = loaded.code != 'N/A' && loaded.code.isNotEmpty;
    final index = hasCode
        ? _indexWhere(
            airlines,
            (i, a) =>
                !claimed.contains(i) &&
                a.code == loaded.code &&
                (_codeOwners[a.code] ?? a.name) == a.name)
        : -1;
    if (index != -1) {
      claimed.add(index);
      airlines[index] = _mergeAirline(airlines[index], loaded, combine: false);
    } else if (_hasUserData(loaded) || !hasCode || !airlines.any((a) => a.code == loaded.code)) {
      airlines.add(loaded);
      claimed.add(airlines.length - 1);
    }
  }
}

bool _hasUserData(Airline a) =>
    a.logs.isNotEmpty || a.otherUsages.isNotEmpty || a.rating > 0 || a.isFavorite || (a.mileageBalance ?? 0) != 0;

Airline _mergeAirline(Airline base, Airline loaded, {required bool combine}) {
  String? pick(String? value, String? fallback) => (value == null || value.isEmpty) ? fallback : value;
  final logs = [...loaded.logs];
  if (combine) {
    final ids = logs.map((l) => l.id).toSet();
    logs.insertAll(0, base.logs.where((l) => !ids.contains(l.id)));
  }
  return Airline(
    name: loaded.name,
    code: loaded.code == 'N/A' ? base.code : loaded.code,
    // 같은 항공사면 번들의 고친 코드가 예전에 저장된 틀린 코드를 이긴다.
    code3: base.name == loaded.name && base.code == loaded.code
        ? pick(base.code3, loaded.code3)
        : pick(loaded.code3, base.code3),
    themeColorHex: pick(loaded.themeColorHex, base.themeColorHex),
    airlineType: pick(loaded.airlineType, base.airlineType),
    logs: logs,
    otherUsages: combine ? [...base.otherUsages, ...loaded.otherUsages] : loaded.otherUsages,
    rating: combine && loaded.rating == 0 ? base.rating : loaded.rating,
    isFavorite: loaded.isFavorite || (combine && base.isFavorite),
    mileageBalance: combine && (loaded.mileageBalance ?? 0) == 0 ? base.mileageBalance : loaded.mileageBalance,
  );
}

/// 이름과 코드가 모두 맞는 항공사 → 같은 코드 → 같은 이름 순으로 찾는다.
Airline? findAirlineFor(List<Airline> airlines, String airlineName, String code) {
  (airlineName, code) = currentAirline(airlineName, code);
  final hasCode = code != 'N/A' && code.isNotEmpty;
  return airlines.firstWhereOrNull((a) => a.name == airlineName && (!hasCode || a.code == code)) ??
      (hasCode ? airlineWithCode(airlines, code) : null) ??
      airlines.firstWhereOrNull((a) => a.name == airlineName);
}

int _indexWhere(List<Airline> list, bool Function(int index, Airline airline) test) {
  for (var i = 0; i < list.length; i++) {
    if (test(i, list[i])) return i;
  }
  return -1;
}
