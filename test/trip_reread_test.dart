// Whatever is added to a trip later stays when the AI reads its text again.
import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/trip_log_entry.dart';
import 'package:jidoapp/services/ai_service.dart';
import 'package:jidoapp/trips/trip_items.dart';
import 'package:jidoapp/trips/trip_reread.dart';

AiSummary _trip(Map<String, String> cities, {List<String> sights = const [], List<(String, String)> trains = const []}) => AiSummary(
  cities: [
    for (final e in cities.entries)
      CitiesInCountry(countryName: 'X(XX)', cities: [CityVisitDetail(name: e.key, arrivalDate: e.value, departureDate: e.value, duration: 'N/A')]),
  ],
  landmarks: [for (final s in sights) AiLandmarkLog(name: s)],
  trains: [for (final (i, t) in trains.indexed) TrainLog(origin: t.$1, destination: t.$2, sequence: i)],
);
List<String> _cities(AiSummary s) => [for (final g in s.cities) for (final c in g.cities) '${c.name} ${c.arrivalDate}'];

void main() {
  final found = _trip({'Paris': '2026-05-01', 'Lyon': '2026-05-03', 'Nice': '2026-05-05'}, sights: ['Louvre', 'Old Port'], trains: [('Paris', 'Lyon')]);

  test('added, changed and removed places survive another reading', () {
    // Lyon was another day, Nice was wrong, Annecy and two more were missing.
    final mine = _trip({'Paris': '2026-05-01', 'Lyon': '2026-05-04', 'Annecy': '2026-05-06'}, sights: ['Louvre', 'Lake Annecy'], trains: [('Paris', 'Lyon'), ('Lyon', 'Annecy')]);
    // The text now tells of Marseille as well.
    final next = _trip({'Paris': '2026-05-02', 'Lyon': '2026-05-03', 'Nice': '2026-05-05', 'Marseille': '2026-05-08'}, sights: ['Louvre', 'Old Port', 'Calanques'], trains: [('Paris', 'Lyon')]);
    final out = keepOwn(next, mine, found);
    expect(_cities(out), unorderedEquals(['Paris 2026-05-02', 'Lyon 2026-05-04', 'Annecy 2026-05-06', 'Marseille 2026-05-08']));
    expect([for (final l in out.landmarks) l.name], unorderedEquals(['Louvre', 'Calanques', 'Lake Annecy']));
    expect([for (final t in tripItems(out, TripItemKind.train)) '${t['origin']}>${t['destination']}'], ['Paris>Lyon', 'Lyon>Annecy']);
  });

  test('without changes the new reading counts', () {
    final next = _trip({'Rome': '2026-05-01'});
    expect(_cities(keepOwn(next, found, found)), ['Rome 2026-05-01']);
    expect(_cities(keepOwn(next, found, null)), ['Rome 2026-05-01']);
  });

  test('what the AI read is saved with the trip', () {
    final e = TripLogEntry(id: '1', title: '', content: '', date: DateTime(2026), summary: found, found: found);
    expect(_cities(TripLogEntry.fromMap(e.toMap()).found!), _cities(found));
  });

  test('a city come back to is two stops, and states do not lose a city', () async {
    final s = await AiService().parseSummary('''
Cities: Paris(FR)(Arrival:2026-11-03, Departure:2026-11-07); London(GB)(Arrival:2026-11-07, Departure:2026-11-10); Paris(FR)(Arrival:2026-11-10, Departure:2026-11-12); Naples(US-FL)(Unknown, Unknown, Duration: Unknown); Naples(US-FL)(Unknown, Unknown)''', const {}, null);
    expect(_cities(s), unorderedEquals(['Paris 2026-11-03', 'Paris 2026-11-10', 'London 2026-11-07', 'Naples Unknown']));
  });
}
