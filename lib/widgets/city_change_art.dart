import 'package:flutter/material.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:jidoapp/trips/trip_art.dart';
import 'package:jidoapp/utils/city_changes.dart';
import 'package:jidoapp/utils/city_content_name.dart';
import 'package:jidoapp/utils/city_list_v2.dart';

const _ink = Color(0xFF16213E);
const _orange = Color(0xFFF08A24);

/// The traveller's own best example of what changed: the names as they were on
/// the left, the city they are now on the right.
class CityChangeArt extends StatelessWidget {
  const CityChangeArt({super.key, required this.changes, required this.isoOf});

  final CityChanges changes;
  final String? Function(String key) isoOf;

  /// Old names, then the key and name of the city now.
  ({List<String> old, String key, String name}) _example() {
    final group = changes.merged.entries.firstOrNull;
    if (group != null) {
      return (old: [for (final m in group.value) plainCityName(m.from)], key: group.key, name: cityLabel(group.key));
    }
    if (changes.renamed.firstOrNull case final key?) {
      return (old: [plainCityName(key)], key: key, name: cityLabel(key));
    }
    if (changes.moves.values.firstOrNull case final m?) {
      return (old: [plainCityName(m.from)], key: m.to, name: cityLabel(m.to));
    }
    final key = changes.kept.first;
    return (old: [cityLabel(key)], key: key, name: cityLabel(key));
  }

  Widget _caption(String text) => Text(
    text,
    maxLines: 1,
    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.3),
  );

  Widget _chip(String text) => Container(
    margin: const EdgeInsets.only(top: 5),
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _ink),
    ),
  );

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context);
    final e = _example();
    final iso = isoOf(e.key);
    final shown = e.old.length > 3 ? e.old.take(2) : e.old;
    final more = e.old.length - shown.length;
    // The picture has a fixed height, so its labels only grow a little.
    return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFC46B), _orange],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _caption(tr('Before')),
                  for (final name in shown) _chip(name),
                  if (more > 0) _chip('+$more'),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 30),
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _caption(tr('Now')),
                  const SizedBox(height: 5),
                  Flexible(
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(13),
                          boxShadow: const [
                            BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3)),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: ArtImage([?TripArt.painting(e.key, iso: iso)], flag: iso),
                        ),
                      ),
                    ),
                  ),
                  _chip(e.name),
                ],
              ),
            ),
          ],
        ),
      ),
    ));
  }
}
