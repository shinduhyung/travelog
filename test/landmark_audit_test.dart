import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/data/lake_shapes.dart';
import 'package:jidoapp/models/landmarks_model.dart';
import 'package:jidoapp/providers/country_provider.dart';
import 'package:jidoapp/utils/landmark_aliases.dart';
import 'package:jidoapp/widgets/landmark_detail_sheet.dart';

class _Countries extends Fake implements CountryProvider {}

void main() {
  final landmarks = {
    for (final e in jsonDecode(File('assets/all_landmarks.json').readAsStringSync()) as List)
      e['name'] as String: Landmark.fromJson(e as Map<String, dynamic>),
  };

  test('decimal and comma lake areas are read and shown', () {
    expect(landmarkMetricText(landmarks['Lake Annecy']!), '27.5 km²');
    expect(landmarkMetricText(landmarks['Lake Superior']!), '82,100 km²');
    expect(landmarkMetricText(landmarks['Jellyfish Lake']!), '0.057 km²');
  });

  test('ranked lakes have the same area in the list and in the ranking', () {
    for (final lake in kLakeShapes) {
      expect(landmarks[lake.name]!.area, lake.areaKm2, reason: lake.name);
    }
  });

  test('rivers show a length only when it is known', () {
    expect(landmarkMetricText(landmarks['Geiranger River']!), '');
    expect(landmarkMetricText(landmarks['Niagara River']!), '58 km');
    expect(landmarkMetricText(landmarks['Mississippi River']!), '6275 km');
  });

  test('Puerto Rico and Antarctica have their own flags', () {
    expect(landmarkDisplayIsoA2(landmarks['Old San Juan']!, _Countries()), 'PR');
    expect(landmarkDisplayIsoA2(landmarks['Lake Vostok']!, _Countries()), 'AQ');
  });

  test('names from earlier versions still find their landmark', () {
    for (final old in ['Vinicunca', 'Grand Bazaar', 'Kasai Rinkai Aquarium']) {
      expect(landmarks, isNot(contains(old)));
      expect(landmarks, contains(canonicalLandmarkName(old)));
    }
  });

  test('Sierra Leone has country information', () {
    final info = jsonDecode(File('assets/country_info.json').readAsStringSync()) as Map;
    expect(info['SLE']['capital'], 'Freetown');
    expect((info['SLE'] as Map).keys, info['LBR'].keys);
  });
}
