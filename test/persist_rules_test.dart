import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/models/language_data_model.dart';
import 'package:jidoapp/models/city_visit_detail_model.dart';
import 'package:jidoapp/models/visit_details_model.dart';
import 'package:jidoapp/providers/airline_provider.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/providers/passport_provider.dart';

void main() {
  test('동명 도시 이름 이전은 끝났다는 표시가 하나라도 있으면 하지 않는다', () {
    bool needed(bool signedIn, Map<String, dynamic>? server, bool deviceDone) =>
        CityProvider.cityKeyMigrationNeeded(
            signedIn: signedIn, server: server, deviceDone: deviceDone);
    expect(needed(true, {}, true), isFalse);
    expect(needed(true, {'cityKeyMigrationV1': true}, false), isFalse);
    expect(needed(true, null, false), isFalse);
    expect(needed(false, null, true), isFalse);
    expect(needed(true, {}, false), isTrue);
    expect(needed(false, null, false), isTrue);
  });

  test('체류 일수는 달력 날짜로 센다', () {
    expect(calendarDaysBetween(DateTime(2026, 3, 28), DateTime(2026, 3, 30)), 2);
    expect(calendarDaysBetween(DateTime(2026, 3, 28, 23), DateTime(2026, 3, 29, 1)), 1);
    final range = DateRange(arrival: DateTime(2026, 3, 28), departure: DateTime(2026, 3, 30));
    expect(VisitDetails(visitDateRanges: [range]).totalDurationInDays(), 3);
  });

  test('도시 기록은 남긴 것이 하나라도 있으면 빈 항목이 아니다', () {
    final empty = CityVisitDetail(name: 'Seoul');
    expect(empty.isEmpty, isTrue);
    for (final detail in [
      empty.copyWith(memo: 'good'),
      empty.copyWith(photos: ['a.jpg']),
      empty.copyWith(safety: 3),
      empty.copyWith(rating: 4),
      empty.copyWith(isWishlisted: true),
      empty.copyWith(hasLived: true),
      empty.copyWith(isHome: true),
      empty.copyWith(visitDateRanges: [DateRange()]),
    ]) {
      expect(detail.isEmpty, isFalse);
    }
  });

  test('편명에서 항공사 코드를 읽는다', () {
    const expected = {
      'KE123': 'KE', 'ke 1': 'KE', 'KAL123': 'KAL', '7C1101': '7C', 'U21234': 'U2',
      'BA12A': 'BA', 'Unknown': 'N/A', '1234': 'N/A', '': 'N/A',
    };
    expected.forEach((flight, code) =>
        expect(AirlineProvider.extractAirlineCode(flight), code, reason: flight));
  });

  test('주차: 월요일부터 일요일까지가 한 주다', () {
    // 2026-12-21은 월요일.
    final monday = AirlineProvider.weekNumberOf(DateTime(2026, 12, 21));
    expect(AirlineProvider.weekNumberOf(DateTime(2026, 12, 27)), monday);
    expect(AirlineProvider.weekNumberOf(DateTime(2026, 12, 20)), monday - 1);
    expect(AirlineProvider.weekNumberOf(DateTime(2026, 12, 28)), monday + 1);
  });

  test('자치 지역은 실제로 쓰는 여권의 나라로 이어진다', () {
    expect(PassportProvider.issuerOf('GRL'), 'DNK');
    expect(PassportProvider.issuerOf('BMU'), 'GBR');
    expect(PassportProvider.issuerOf('ASM'), 'USA');
    expect(PassportProvider.issuerOf('KOR'), 'KOR');
  });

  test('언어 자료: 영어를 주로 쓰지 않는 나라와 공동 공용어를 구분한다', () {
    final data = (jsonDecode(File('assets/language_data.json').readAsStringSync()) as Map)
        .map((iso, v) => MapEntry(iso, LanguageData.fromJson(v as Map<String, dynamic>)));
    bool dominant(String iso, String language) =>
        data[iso]!.languages.singleWhere((l) => l.language == language).dominant;
    for (final iso in ['IND', 'PAK', 'RWA', 'KEN', 'PHL', 'CUW']) {
      expect(dominant(iso, 'English'), isFalse, reason: iso);
    }
    expect(dominant('CAN', 'English'), isTrue);
    expect(dominant('HKG', 'Chinese'), isTrue);
    expect(dominant('BEL', 'German'), isFalse);
    expect(dominant('DJI', 'French'), isFalse);
  });
}
