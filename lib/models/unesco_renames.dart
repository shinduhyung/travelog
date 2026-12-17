// lib/models/unesco_renames.dart
//
// 유네스코 유산은 방문 기록, 별점, 위시리스트, 세부 장소가 모두 "이름"으로
// 저장된다. assets/unesco_landmarks.json에서 이름을 바꾸면 반드시 여기에
// 옛 이름 → 새 이름을 추가해야 기존 사용자의 기록이 남는다.

const Map<String, String> unescoRenames = {
  "K'gari (Fraser Island)": "K'gari",
  'Tsingy de Bemaraha Strict Nature Reserve': 'Andrefana Dry Forests',
  'Cavernas do Peruaçu National Park': 'Peruaçu River Canyon',
  'Historic Centre of Guimarães':
      'Historic Centre of Guimarães and Couros Zone',
  'Champagne Hills, Houses and Cellars':
      'Champagne Hillsides, Houses and Cellars',
  'Prehistoric Sites of Talayotic Menorca': 'Talayotic Menorca',
  'iSimangaliso Wetland Park':
      'iSimangaliso Wetland Park – Maputo National Park',
  'ESMA Site Museum - Former Clandestine Centre of Detention, Torture and Extermination':
      'ESMA Museum and Site of Memory – Former Clandestine Centre of Detention, Torture and Extermination',
  'Phong Nha-Ke Bang National Park':
      'Phong Nha-Ke Bang National Park and Hin Nam No National Park',
  'Al-Hijr Archaeological Site (Madâin Sâlih)':
      'Hegra Archaeological Site (al-Hijr)',
  'Monastery of Horezu': 'Hurezi Monastery',
  'Golden Temple of Dambulla': 'Rangiri Dambulla Cave Temple',
  'Petroglyphs within the Archaeological Landscape of Tamgaly':
      'Petroglyphs of the Archaeological Landscape of Tanbaly',
  'Forest Research Institute Malaysia (FRIM)':
      'Forest Research Institute Malaysia Forest Park Selangor',
  'Mount Kumgang and the Historical Relics in and around the Mountain':
      'Mount Kumgang – Diamond Mountain from the Sea',
  // 2025년에 파나마 횡단로 유산으로 통합되어 단독 항목이 없어졌다.
  'Archaeological Site of Panamá Viejo and Historic District of Panamá':
      'The Colonial Transisthmian Route of Panamá',
};

String canonicalUnescoName(String name) => unescoRenames[name] ?? name;

/// 이름을 키로 하는 저장 데이터를 새 이름으로 옮긴다. 옛 키와 새 키가 함께
/// 있으면 [merge]로 합친다(기본: 새 키의 값을 유지).
Map<String, T> canonicalUnescoKeys<T>(
  Map<String, T> source, {
  T Function(T current, T old)? merge,
}) {
  final out = <String, T>{
    for (final e in source.entries)
      if (!unescoRenames.containsKey(e.key)) e.key: e.value,
  };
  for (final e in source.entries) {
    final renamed = unescoRenames[e.key];
    if (renamed == null) continue;
    final current = out[renamed];
    out[renamed] = current == null
        ? e.value
        : (merge?.call(current, e.value) ?? current);
  }
  return out;
}
