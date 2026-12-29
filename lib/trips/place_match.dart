import 'package:jidoapp/utils/landmark_aliases.dart';

const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a', 'ă': 'a', 'ą': 'a',
  'ç': 'c', 'ć': 'c', 'č': 'c', 'ď': 'd', 'đ': 'd', 'ð': 'd',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ė': 'e', 'ę': 'e', 'ě': 'e',
  'ğ': 'g', 'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', 'ı': 'i', 'ł': 'l', 'ľ': 'l',
  'ñ': 'n', 'ń': 'n', 'ň': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o', 'ő': 'o',
  'ř': 'r', 'ś': 's', 'ş': 's', 'š': 's', 'ș': 's', 'ß': 'ss', 'ť': 't', 'ţ': 't', 'ț': 't',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ů': 'u', 'ű': 'u', 'ý': 'y', 'ÿ': 'y',
  'ź': 'z', 'ż': 'z', 'ž': 'z', 'æ': 'ae', 'œ': 'oe', 'þ': 'th',
};

/// Words that say what a place is, not which one.
const _generic = {
  'museum', 'cathedral', 'palace', 'castle', 'tower', 'bridge', 'market', 'park', 'church',
  'temple', 'square', 'old', 'new', 'town', 'city', 'beach', 'national', 'island', 'lake',
  'river', 'garden', 'gardens', 'royal', 'central', 'grand', 'great', 'mount', 'mountain',
  'fort', 'fortress', 'hall', 'house', 'art', 'street', 'station', 'basilica', 'mosque',
  'saint', 'st', 'san', 'santa', 'north', 'south', 'east', 'west', 'world', 'gallery',
};

final _marks = RegExp(r"['’.]");
final _breaks = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
final _small = RegExp(r'\b(the|of|de|la|le|el|and)\b');
final _spaces = RegExp(r'\s+');
const _smallWords = {'the', 'of', 'de', 'la', 'le', 'el', 'and'};

String plainName(String name) => _plainAscii(name) ?? _plainAny(name);

/// The same as [_plainAny] for names in plain letters, which most are: the
/// city search cleans a hundred thousand names, and patterns take long.
String? _plainAscii(String name) {
  final out = StringBuffer(), word = StringBuffer();
  void end() {
    if (word.isEmpty) return;
    final w = word.toString();
    word.clear();
    if (_smallWords.contains(w)) return;
    if (out.isNotEmpty) out.write(' ');
    out.write(w);
  }

  for (var i = 0; i < name.length; i++) {
    final c = name.codeUnitAt(i);
    if (c > 0x7F) return null;
    if (c >= 0x61 && c <= 0x7A || c >= 0x30 && c <= 0x39) {
      word.writeCharCode(c);
    } else if (c >= 0x41 && c <= 0x5A) {
      word.writeCharCode(c + 32);
    } else if (c != 0x27 && c != 0x2E) {
      end();
    }
  }
  end();
  return out.toString();
}

String _plainAny(String name) {
  final b = StringBuffer();
  for (final c in name.toLowerCase().split('')) {
    b.write(_accents[c] ?? c);
  }
  return b
      .toString()
      .replaceAll(_marks, '')
      .replaceAll(_breaks, ' ')
      .replaceAll(_small, ' ')
      .replaceAll(_spaces, ' ')
      .trim();
}

/// Finds places by the names people write: "the Louvre" is the Louvre Museum.
/// A looser match only counts inside [countries] of the trip (ISO A3), so it
/// can't pick Louvre Abu Dhabi for a trip to France.
class PlaceMatcher<T> {
  PlaceMatcher(
    Iterable<T> places, {
    required this.name,
    required this.countries,
    this.rank,
  }) {
    for (final place in places) {
      final plain = plainName(name(place));
      (_exact[plain] ??= []).add(place);
      _places.add((plain.split(' ').toSet(), place));
    }
  }

  final String Function(T) name;
  final List<String> Function(T) countries;
  final int Function(T)? rank;
  final _exact = <String, List<T>>{};
  final _places = <(Set<String>, T)>[];

  T? find(String written, Set<String> trip) {
    final plain = plainName(canonicalLandmarkName(written.trim()));
    if (plain.isEmpty) return null;
    bool local(T p) => countries(p).any(trip.contains);
    final same = _exact[plain];
    if (same != null) return same.where(local).firstOrNull ?? same.first;

    final words = plain.split(' ').toSet();
    bool telling(Set<String> s) =>
        s.any((w) => w.length >= 4 && !_generic.contains(w));
    if (!telling(words)) return null;
    T? best;
    var bestScore = 1 << 30;
    for (final (other, place) in _places) {
      final extra = other.containsAll(words)
          ? other.length - words.length
          : words.containsAll(other) && telling(other)
          ? words.length - other.length
          : 99;
      if (extra > 2 || !local(place)) continue;
      final score = extra * 100000 + (rank?.call(place) ?? 0).clamp(0, 99999);
      if (score < bestScore) {
        best = place;
        bestScore = score;
      }
    }
    return best;
  }
}
