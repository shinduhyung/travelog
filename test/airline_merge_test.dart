import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/airline_model.dart';
import 'package:jidoapp/utils/airline_merge.dart';
import 'package:jidoapp/utils/record_merge.dart';

List<Airline> bundled() => (json.decode(File('assets/airlines.json').readAsStringSync()) as List)
    .map((j) => Airline.fromJson(j as Map<String, dynamic>))
    .toList();

FlightLog log(String id) => FlightLog.fromJson({'id': id, 'flightNumber': 'X1', 'date': '2026-01-01', 'times': 1});

void main() {
  test('모든 항공사가 저장 후 다시 불러와도 자기 기록을 유지한다', () {
    final saved = bundled();
    for (var i = 0; i < saved.length; i++) {
      saved[i].logs.add(log('$i'));
      saved[i].mileageBalance = i + 1.0;
    }
    final roundTrip = (json.decode(json.encode(saved.map((a) => a.toJson()).toList())) as List)
        .map((j) => Airline.fromJson(j as Map<String, dynamic>))
        .toList();
    final fresh = bundled();
    mergeLoadedAirlines(fresh, roundTrip);
    expect(fresh.length, saved.length);
    expect({for (final a in fresh) ...a.logs.map((l) => '${a.name}/${l.id}')},
        {for (final a in saved) ...a.logs.map((l) => '${a.name}/${l.id}')});
  });

  test('Qantas 기록을 빈 QantasLink가 덮어쓰지 않는다', () {
    final saved = bundled();
    findAirlineFor(saved, 'Qantas', 'QF')!.logs.add(log('q'));
    final fresh = bundled();
    mergeLoadedAirlines(fresh, saved);
    expect(findAirlineFor(fresh, 'Qantas', 'QF')!.logs.single.id, 'q');
  });

  test('예전에 저장된 틀린 ICAO 코드는 번들의 고친 코드로 바뀐다', () {
    final fresh = bundled();
    mergeLoadedAirlines(fresh, [
      Airline(name: 'Riyadh Air', code: 'RX', code3: 'RXA', logs: [log('r')]),
    ]);
    final riyadh = findAirlineFor(fresh, 'Riyadh Air', 'RX')!;
    expect(riyadh.code3, 'RXI');
    expect(riyadh.logs.single.id, 'r');
  });

  test('이름이 바뀐 항공사와 사용자가 만든 항공사도 기록을 잃지 않는다', () {
    final fresh = bundled();
    mergeLoadedAirlines(fresh, [
      Airline(name: 'Old Korean Air', code: 'KE', logs: [log('k')]),
      Airline(name: 'My Charter', code: 'N/A', logs: [log('c')]),
      Airline(name: 'QantasLink', code: 'QF', logs: [log('a')]),
      Airline(name: 'QantasLink', code: 'QF', logs: [log('b')]),
    ]);
    expect(fresh.expand((a) => a.logs).map((l) => l.id).toSet(), {'k', 'c', 'a', 'b'});
  });

  test('출시본이 저장한 전체 목록을 읽고 저장하기를 반복해도 비행 수가 그대로다', () {
    final released = bundled();
    final byCode = <String, List<Airline>>{};
    for (final a in released) {
      if (a.code != 'N/A' && a.code.isNotEmpty) (byCode[a.code] ??= []).add(a);
    }
    final shared = byCode.values.where((l) => l.length > 1).toList();
    expect(shared, isNotEmpty);
    // 코드를 나눠 쓰는 항공사마다, 그리고 이름이 바뀐 항공사와 사용자가 만든 항공사에 비행을 넣는다.
    var n = 0;
    for (final group in shared) {
      for (final a in group) {
        a.logs.addAll([log('${n++}'), log('${n++}')]);
      }
    }
    released.add(Airline(name: 'Old Korean Air', code: 'KE', logs: [log('${n++}')]));
    released.add(Airline(name: 'My Charter', code: 'N/A', logs: [log('${n++}')]));

    var saved = json.encode([for (final a in released) a.toJson()]);
    for (var round = 0; round < 6; round++) {
      final fresh = bundled();
      mergeLoadedAirlines(fresh, [
        for (final j in json.decode(saved) as List) Airline.fromJson(j as Map<String, dynamic>),
      ]);
      fresh.sort((a, b) => a.name.compareTo(b.name));
      final ids = [for (final a in fresh) ...a.logs.map((l) => l.id)];
      expect(ids, hasLength(n), reason: 'round $round');
      expect(ids.toSet(), hasLength(n), reason: 'round $round');
      final slim = json.encode(fresh.map((a) => a.toJson()).where(airlineJsonHasUserData).toList());
      // 옛 기기 기록과 새 서버 기록을 맞춰도 늘거나 줄지 않는다.
      final plan = planRecords(
        server: {'saved_airlines_data': slim},
        device: {'saved_airlines_data': saved},
        deviceIsGuest: round.isOdd,
        held: {'saved_airlines_data': slim},
      );
      saved = (plan.local['saved_airlines_data'] ?? slim) as String;
      final all = [for (final a in json.decode(saved) as List) ...a['logs'] as List];
      expect(all, hasLength(n), reason: 'round $round');
    }
  });

  test('두 번 들어 있던 항공사의 예전 기록은 남긴 쪽에 모인다', () {
    final fresh = bundled();
    mergeLoadedAirlines(fresh, [
      Airline(name: 'LATAM Perú', code: 'LA', logs: [log('a')], rating: 4),
      Airline(name: 'LATAM Peru', code: 'LP', logs: [
        log('a'),
        log('b')
          ..airlineName = 'LATAM Peru'
          ..airlineCode = 'LP',
      ]),
      Airline(name: 'LATAM Brasil', code: 'JJ', logs: [log('c')], isFavorite: true),
      Airline(name: 'Panama Copa Airlines', code: 'CM', logs: [log('d')]),
      Airline(name: 'Copa Airlines', code: 'CM', logs: [log('e')]),
    ]);
    final peru = fresh.singleWhere((a) => a.name.startsWith('LATAM Per'));
    expect(peru.logs.map((l) => l.id).toSet(), {'a', 'b'});
    expect(peru.logs, hasLength(2));
    expect(peru.rating, 4);
    expect(peru.code3, 'LPE');
    final b = peru.logs.singleWhere((l) => l.id == 'b');
    expect((b.airlineName, b.airlineCode), ('LATAM Perú', 'LA'));
    final brasil = fresh.singleWhere((a) => a.name == 'LATAM Brasil');
    expect((brasil.code, brasil.isFavorite, brasil.logs.single.id), ('LA', true, 'c'));
    final copa = fresh.where((a) => a.code == 'CM').single;
    expect(copa.logs.map((l) => l.id).toSet(), {'d', 'e'});
    expect(findAirlineFor(fresh, 'LATAM Brasil', 'JJ'), same(brasil));
    expect(findAirlineFor(fresh, 'Panama Copa Airlines', 'N/A'), same(copa));
  });

  test('합쳐진 이름은 모두 번들 목록의 한 항공사를 가리킨다', () {
    final all = bundled();
    final old = json.decode(File('assets/airlines.json').readAsStringSync()) as List;
    expect({for (final a in old) '${a['name']}|${a['code']}'}, hasLength(old.length));
    for (final (name, code) in [
      ('DAT', 'DX'), ('Rex Airlines', 'ZL'), ('Yakutia Airlines', 'R3'), ('Mekong Airlines', 'M8'),
      ('AnadoluJet', 'VF'), ('Porter Airlines', 'P3'), ('Jetsmart Argentina', 'WJ'),
    ]) {
      final now = currentAirline(name, code);
      expect(all.where((a) => (a.name, a.code) == now), hasLength(1), reason: name);
    }
  });

  test('없어진 항공사를 넣어도 코드만으로 찾으면 지금 항공사가 나온다', () {
    final all = bundled()..sort((a, b) => a.name.compareTo(b.name));
    for (final (code, name) in [
      ('AZ', 'ITA Airways'), ('LX', 'Swiss International Air Lines'), ('BR', 'EVA Air'),
      ('TW', "T'way Air"), ('W4', 'Wizz Air Malta'), ('VL', 'Lufthansa City Airlines'),
    ]) {
      expect(findAirlineFor(all, 'Unknown', code)!.name, name);
    }
    expect(findAirlineFor(all, 'Alitalia', 'AZ')!.code3, 'AZA');
    expect(findAirlineFor(all, 'Air Do', 'HD')!.name, 'AIRDO');
  });

  test('이름이 다른 예전 기록이 없어진 항공사 자리로 가지 않는다', () {
    final fresh = bundled();
    mergeLoadedAirlines(fresh, [
      Airline(name: 'Swiss International Air Lines', code: 'LX', logs: [log('a')]),
      Airline(name: 'SWISS', code: 'LX', logs: [log('b')]),
      Airline(name: 'City Airlines', code: 'VL', logs: [log('c')]),
      Airline(name: 'Hokkaido International Airlines', code: 'HD', logs: [log('d')]),
      Airline(name: 'Lufthansa City Airlines', code: 'VL2', logs: [log('e')]),
    ]);
    Airline named(String name) => fresh.singleWhere((a) => a.name == name);
    expect(named('Crossair').logs, isEmpty);
    expect(named('SWISS').logs.single.id, 'b');
    expect(named('Lufthansa City Airlines').logs.map((l) => l.id).toSet(), {'c', 'e'});
    expect(named('AIRDO').logs.single.id, 'd');
  });

  test('탈 수 없는 항공사는 숨기되 쓴 사람에게는 남긴다', () {
    final raw = json.decode(File('assets/airlines.json').readAsStringSync()) as List;
    final fresh = bundled();
    mergeLoadedAirlines(fresh, [
      Airline(name: 'ABSA Cargo', code: 'M3', logs: [log('m')]),
      Airline(name: 'ABX Air', code: 'GB', isFavorite: true),
      Airline(name: 'Korean Air', code: 'KE', logs: [log('k')..mileageAirline = 'DHL International']),
    ]);
    hideUnusedAirlines(fresh, raw);
    Airline? named(String name) => fresh.where((a) => a.name == name).firstOrNull;
    expect(named('ABSA Cargo')!.logs.single.id, 'm');
    expect(named('Air Service'), isNotNull);
    expect(named('ABX Air')!.isFavorite, isTrue);
    expect(named('DHL International'), isNotNull);
    expect(named('Sabre'), isNull);
    expect(named('Cargolux'), isNull);
    expect(named('Swissair'), isNotNull);
    expect(fresh, hasLength(raw.length - 134 + 3));
  });
}
