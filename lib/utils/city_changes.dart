import 'package:collection/collection.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

/// 새 도시 목록으로 바뀔 때 이 사용자의 기록에서 달라진 것. 옮기기 전 원본을 그대로 들고 있어,
/// 합쳐진 도시를 언제든 따로 되돌릴 수 있다. users/{uid}의 [field]에 저장한다.
class CityChanges {
  CityChanges({
    this.before = 0,
    this.seen = false,
    Map<String, CityMove>? moves,
    Map<String, Map<String, dynamic>>? own,
    Set<String>? renamed,
    Set<String>? kept,
  })  : moves = moves ?? {},
        own = own ?? {},
        renamed = renamed ?? {},
        kept = kept ?? {};

  static const field = 'city_changes_v2';

  /// 바뀌기 전 방문 도시 수.
  int before;

  /// 바뀐 내용에 동의했다. 계정에 저장되므로 다른 폰에서 다시 뜨지 않는다.
  bool seen;

  /// 옛 키 -> 합쳐진 기록.
  final Map<String, CityMove> moves;

  /// 합친 도시에 원래 있던 기록 (없었으면 빈 값).
  final Map<String, Map<String, dynamic>> own;

  /// 저장 키는 그대로이고 보이는 이름만 바뀐 도시.
  final Set<String> renamed;

  /// 새 목록에는 없지만 기록이 있어 그대로 남긴 도시.
  final Set<String> kept;

  bool get isEmpty => moves.isEmpty && renamed.isEmpty && kept.isEmpty;

  /// 지금 도시 -> 그리로 합쳐진 곳들. 많이 합쳐진 도시가 먼저.
  Map<String, List<CityMove>> get merged => Map.fromEntries(
        groupBy(moves.values.where((m) => !m.samePlace), (m) => m.to)
            .entries
            .sorted((a, b) => b.value.length.compareTo(a.value.length)),
      );

  /// (예전 이름, 지금 이름).
  List<(String, String)> get names => [
        for (final m in moves.values)
          if (m.samePlace) (plainCityName(m.from), cityLabel(m.to)),
        for (final k in renamed) (plainCityName(k), cityLabel(k)),
      ].sortedBy((n) => n.$2);

  factory CityChanges.fromJson(Map<String, dynamic> j) => CityChanges(
        before: (j['before'] as num?)?.toInt() ?? 0,
        seen: j['seen'] == true,
        moves: {
          for (final e in (j['moves'] as Map? ?? const {}).entries)
            '${e.key}': CityMove.fromJson('${e.key}', Map<String, dynamic>.from(e.value as Map)),
        },
        own: {
          for (final e in (j['own'] as Map? ?? const {}).entries)
            '${e.key}': Map<String, dynamic>.from(e.value as Map),
        },
        renamed: {...?(j['renamed'] as List?)?.cast<String>()},
        kept: {...?(j['kept'] as List?)?.cast<String>()},
      );

  Map<String, dynamic> toJson() => {
        // 바뀐 것이 없는 사람도 확인을 마쳤다는 표시가 남아야 한다. 모두 빈 값이면 저장되지 않는다.
        'v': 1,
        'before': before,
        'seen': seen,
        'moves': {for (final m in moves.values) m.from: m.toJson()},
        'own': own,
        'renamed': [...renamed],
        'kept': [...kept],
      };

  /// 옮기기 전 기록 [raw]에서 달라질 것을 적는다. 이미 적은 곳은 처음 원본을 지킨다.
  /// [first]가 아니면 새로 합쳐지는 곳만 더한다. 이름만 다른 도시는 그 뒤에 사용자가 새로
  /// 체크한 것과 구분할 수 없기 때문이다. 더한 것이 있으면 true.
  bool collect(Map<String, dynamic> raw, {required bool first, bool Function(String key)? skip}) {
    final list = CityListV2.current;
    if (list == null) return false;
    var added = false;
    for (final e in raw.entries) {
      final key = e.key, value = e.value;
      if (value is! Map || (skip?.call(key) ?? false)) continue;
      final to = list.moved[key];
      if (to != null) {
        if (moves.containsKey(key)) continue;
        final mine = raw[to];
        own.putIfAbsent(to, () => mine is Map ? _slim(mine) : {});
        moves[key] = CityMove(from: key, to: to, detail: _slim(value));
        added = true;
      } else if (first) {
        if (list.isRetired(key)) {
          kept.add(key);
        } else if (list.wasListed(key) && cityLabel(key) != plainCityName(key)) {
          renamed.add(key);
        }
      }
    }
    if (first) {
      before = raw.values.where((v) => v is Map && _counts(v)).length;
    }
    return added;
  }

  static bool _counts(Map v) =>
      (v['visitDateRanges'] as List? ?? const []).isNotEmpty || v['hasLived'] == true || v['isHome'] == true;

  /// 빈 값을 뺀 기록. 서버 문서 크기(1MB)를 아낀다.
  static Map<String, dynamic> _slim(Map v) {
    Object? clean(Object? x) => switch (x) {
          Map() => {
              for (final e in x.entries)
                if (!_blank(e.value)) '${e.key}': clean(e.value),
            },
          List() => [for (final e in x) clean(e)],
          _ => x,
        };
    return clean(v)! as Map<String, dynamic>..remove('name');
  }

  static bool _blank(Object? v) =>
      v == null || v == false || v == 0 || v == '' || v == 'Unknown' || v == 'N/A' || (v is List && v.isEmpty);

  CityVisitDetail _own(String to) => CityVisitDetail.fromJson({...?own[to], 'name': to});

  /// [to]의 원래 기록에, 따로 두지 않은 곳들을 합친 것. 앱이 처음 읽을 때 만드는 값과 같다.
  CityVisitDetail joined(String to) => moves.values
      .where((m) => m.to == to && m.separate == null)
      .fold(_own(to), (sum, m) => mergeCityVisits(sum, m.asPart()));

  /// 합친 도시의 지금 기록 [now]에서 [move]의 몫을 뺀 것. 그 뒤 사용자가 더하거나 고친 것은 남긴다.
  /// [move]는 이미 따로 두기로 표시돼 있어야 한다.
  CityVisitDetail without(CityVisitDetail now, CityMove move) {
    final rest = joined(move.to), part = move.asPart();
    final all = mergeCityVisits(rest, part);
    final keepRanges = {for (final r in rest.visitDateRanges) rangeId(r)};
    final partRanges = {for (final r in part.visitDateRanges) rangeId(r)};
    final keepPhotos = rest.photos.toSet(), partPhotos = part.photos.toSet();
    double score(double x, double full, double left) => x == full ? left : x;
    return now.copyWith(
      visitDateRanges: [
        for (final r in now.visitDateRanges)
          if (!partRanges.contains(rangeId(r)) || keepRanges.contains(rangeId(r))) r,
      ],
      photos: [
        for (final p in now.photos)
          if (!partPhotos.contains(p) || keepPhotos.contains(p)) p,
      ],
      memo: _withoutMemo(now.memo ?? '', all.memo ?? '', rest.memo ?? '', part.memo ?? ''),
      hasLived: now.hasLived == all.hasLived ? rest.hasLived : now.hasLived,
      isWishlisted: now.isWishlisted == all.isWishlisted ? rest.isWishlisted : now.isWishlisted,
      rating: score(now.rating, all.rating, rest.rating),
      affordability: score(now.affordability, all.affordability, rest.affordability),
      safety: score(now.safety, all.safety, rest.safety),
      foodQuality: score(now.foodQuality, all.foodQuality, rest.foodQuality),
      transport: score(now.transport, all.transport, rest.transport),
      englishProficiency: score(now.englishProficiency, all.englishProficiency, rest.englishProficiency),
      cleanliness: score(now.cleanliness, all.cleanliness, rest.cleanliness),
      attractionDensity: score(now.attractionDensity, all.attractionDensity, rest.attractionDensity),
      vibrancy: score(now.vibrancy, all.vibrancy, rest.vibrancy),
      accessibility: score(now.accessibility, all.accessibility, rest.accessibility),
    );
  }

  static String _withoutMemo(String now, String all, String rest, String part) {
    if (now == all) return rest;
    if (part.isEmpty || rest.contains(part)) return now;
    return now.replaceFirst('\n$part', '').replaceFirst('$part\n', '').replaceFirst(part, '');
  }
}

class CityMove {
  CityMove({required this.from, required this.to, required this.detail, this.separate});

  factory CityMove.fromJson(String from, Map<String, dynamic> j) => CityMove(
        from: from,
        to: j['to'] as String,
        detail: Map<String, dynamic>.from(j['was'] as Map? ?? const {}),
        separate: j['key'] as String?,
      );

  /// 옛 키와 지금 키.
  final String from, to;

  /// 옮기기 전 원본 (빈 값은 뺐다).
  Map<String, dynamic> detail;

  /// 사용자가 따로 두기로 한 곳의 새 키. 합쳐 두었으면 null.
  String? separate;

  Map<String, dynamic> toJson() => {'to': to, 'was': detail, 'key': ?separate};

  /// 같은 곳이 이름만 둘이던 도시라 따로 둘 이유가 없다.
  bool get samePlace => CityListV2.current?.isSamePlace(from) ?? false;

  CityVisitDetail get original => CityVisitDetail.fromJson({...detail, 'name': from});

  /// 큰 도시에 합칠 모양: 어디서 온 기록인지 이름을 남긴다.
  CityVisitDetail asPart() => cityPart(original.copyWith(name: to), from);

  int get photoCount => {...original.photos, for (final r in original.visitDateRanges) ...r.photos}.length;

  bool get hasMemo =>
      (original.memo ?? '').trim().isNotEmpty ||
      original.visitDateRanges.any((r) => r.memo.trim().isNotEmpty);

  List<DateRange> get datedVisits =>
      [for (final r in original.visitDateRanges) if (r.arrival != null || r.departure != null) r];
}
