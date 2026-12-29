import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jidoapp/games/question_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<dynamic> rows(String path) =>
    jsonDecode(File(path).readAsStringSync()) as List;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'shown prompts survive a new game, unused prompts stay eligible',
    () async {
      SharedPreferences.setMockInitialValues({
        'game_questions_v1_flags': <String>['FR'],
      });
      await QuestionHistory.prepare();
      final first = QuestionHistory('flags');
      final pool = ['FR', 'GB', 'KR', 'JP', 'DE'];
      expect(first.draw(pool, 3, (q) => q), ['GB', 'KR', 'JP']);
      await first.record('GB');
      expect(QuestionHistory('flags').draw(pool, 3, (q) => q), [
        'KR',
        'JP',
        'DE',
      ]);
      expect(QuestionHistory('other').draw(pool, 2, (q) => q), ['FR', 'GB']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('game_questions_v1_flags'), ['FR', 'GB']);
    },
  );

  test(
    'small pools reuse oldest first without duplicates and bound history',
    () async {
      final history = QuestionHistory('small');
      for (final key in ['a', 'b', 'c', 'b']) {
        await history.record(key, limit: 2);
      }
      expect(history.draw(['b', 'b', 'a', 'c'], 4, (q) => q), ['a', 'c', 'b']);
      expect(history.contains('a'), isFalse);
    },
  );

  test(
    'distance bank has unique identifiers and unordered destination pairs',
    () {
      final ids = <String>{}, prompts = <String>{};
      final counts = <String, int>{};
      for (final q in rows('assets/data/which_is_farther_questions.json')) {
        final ends = [q['a']['name'], q['b']['name']]..sort();
        final origin = q['origin']['name'];
        if (!ids.add(q['id']) ||
            !prompts.add([origin, ...ends].join('|')) ||
            {origin, ...ends}.length != 3) {
          fail(q.toString());
        }
        counts.update(q['difficulty'], (n) => n + 1, ifAbsent: () => 1);
      }
      expect(
        counts.keys,
        unorderedEquals(['easy', 'medium', 'hard', 'expert']),
      );
      expect(counts.values, everyElement(greaterThan(8000)));
    },
  );

  test('airport codes and choices are unique', () {
    final codes = <String>{};
    for (final row in rows('assets/data/airport_code.json')) {
      expect(codes.add(row['code']), isTrue);
      expect(
        {row['city'], ...row['distractors']},
        hasLength(4),
        reason: row['code'],
      );
    }
  });
}
