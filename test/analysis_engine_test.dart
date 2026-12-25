import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../lib/features/analysis/analysis_config.dart';
import '../lib/features/analysis/analysis_engine.dart';

void main() {
  final sources = {
    for (final n in AnalysisConfig.names)
      n: File('${AnalysisConfig.directory}/$n.json').readAsStringSync(),
  };
  final cfg = AnalysisConfig.parse(sources);
  final engine = AnalysisEngine(cfg);
  final cases =
      jsonMap(
            jsonDecode(
              File('docs/analysis/tests/testcases.json').readAsStringSync(),
            ),
          )['cases']
          as List;
  JsonMap run(dynamic c, [AnalysisConfig? config, JsonMap? record]) =>
      AnalysisEngine(config ?? cfg).analyze(
        AnalysisRecord(record ?? jsonMap(c['record'])),
        (c['history'] as List).map((r) => AnalysisRecord(jsonMap(r))).toList(),
        context: AnalysisContext(jsonMap(c['context'])),
        mode: AnalysisMode.values.byName(c['mode']),
      );
  void expectGolden(dynamic c) {
    final r = run(c);
    final got = {
      'level': r['level'],
      'main_pattern': r['main_pattern'],
      'sub_pattern': r['sub_pattern'],
      'data_limited': r['data_limited'],
      'index_score': r['index']?['score'],
      'index_sub': r['index']?['sub'],
      'index_label': r['index']?['label'],
      'card_ids': [for (final x in r['cards']) x['id']],
      'note_ids': [for (final x in r['notes']) x['id']],
      'action_ids': [for (final x in r['actions']) x['id']],
      'footer_ids': [for (final x in r['footers']) x['id']],
      'push_send': r['push']['send'],
      'headline': r['headline'],
      'evidence': r['evidence'],
      'banned_hits': r['banned_hits'],
    };
    expect(got, jsonMap(c['expected']));
    expect(AnalysisEngine.render(r), c['golden_text']);
  }

  for (final c in cases) {
    test('golden ${c['id']}', () => expectGolden(c));
  }
  Map<String, String> altered(String key, void Function(JsonMap) mutate) {
    final copy = {...sources};
    final d = jsonMap(jsonDecode(copy[key]!));
    mutate(d);
    copy[key] = jsonEncode(d);
    return copy;
  }

  test('valid configuration', () => expect(cfg.actions.length, 23));
  final mutations = <String, Map<String, String>>{
    'missing-key': altered(
      'thresholds',
      (x) => jsonMap(x['valid'])..remove('hr_ratio_min'),
    ),
    'ratio out of range': altered(
      'thresholds',
      (x) => x['valid']['hr_ratio_min'] = 2,
    ),
    'zero weight': altered(
      'thresholds',
      (x) => x['index']['weights']['sleep'] = 0,
    ),
    'unknown card ref': altered(
      'patterns',
      (x) => x['patterns']['P07']['actions'] = ['missing'],
    ),
    'unknown footer ref': altered(
      'patterns',
      (x) => x['patterns']['P07']['footers']['2'] = ['missing'],
    ),
    'unknown template': altered(
      'messages',
      (x) => x['cards']['HR-1']['text'] = '{not_a_key}',
    ),
    'banned template': altered('actions', (x) => x['S01']['text'] = '진단'),
  };
  // The first mutation must alter the original nested map, not a shallow copy.
  mutations['missing-key'] = altered(
    'thresholds',
    (x) => (x['valid'] as Map).remove('hr_ratio_min'),
  );
  for (final e in mutations.entries) {
    test(
      'bad config ${e.key}',
      () => expect(() => AnalysisConfig.parse(e.value), throwsFormatException),
    );
  }
  test('all metric missingness combinations', () {
    final base = cases.first;
    const metrics = ['sleep', 'hr', 'spo2', 'stress', 'activity'];
    for (var mask = 0; mask < 32; mask++) {
      final rec = jsonMap(jsonDecode(jsonEncode(base['record'])));
      for (var i = 0; i < 5; i++)
        if (mask & (1 << i) != 0) rec[metrics[i]] = null;
      final r = run(base, null, rec);
      expect(r['banned_hits'], isEmpty);
      expect(r['level'], inInclusiveRange(0, 3));
      expect(AnalysisEngine.render(r), isNot(contains(RegExp(r'\{[^}]*\}'))));
    }
  });
  test('729 null/edge/extreme synthetic combinations stay safe', () {
    final base = cases.first;
    const fields = [
      ('sleep', 'tst_h'),
      ('sleep', 'se_pct'),
      ('hr', 'rhr_bpm'),
      ('spo2', 'mean_pct'),
      ('stress', 'mean'),
      ('activity', 'steps'),
    ];
    const edges = [6, 85, 57, 90, 80, 4000];
    for (var combo = 0; combo < 729; combo++) {
      var code = combo;
      final r = jsonMap(jsonDecode(jsonEncode(base['record'])));
      for (var i = 0; i < fields.length; i++) {
        final digit = code % 3;
        code ~/= 3;
        r[fields[i].$1][fields[i].$2] = digit == 0
            ? null
            : digit == 1
            ? edges[i]
            : 10000000;
      }
      final output = run(base, null, r);
      expect(output['banned_hits'], isEmpty);
      expect(
        AnalysisEngine.render(output),
        isNot(contains(RegExp(r'\{[^}]*\}'))),
      );
    }
  });
  test('100 deterministic repeats', () {
    final c = cases.first;
    final expected = jsonEncode(run(c));
    for (var i = 0; i < 100; i++) {
      expect(jsonEncode(run(c)), expected);
    }
  });
  test('three config-only changes affect results', () {
    final b = cases.firstWhere((c) => c['id'] == 'B');
    final e = cases.firstWhere((c) => c['id'] == 'E');
    final a = cases.first;
    final one = AnalysisConfig.parse(
      altered('thresholds', (x) => x['patterns']['p07_consecutive_days'] = 3),
    );
    final two = AnalysisConfig.parse(
      altered('thresholds', (x) => x['patterns']['p08_consecutive_days'] = 4),
    );
    final three = AnalysisConfig.parse(
      altered('thresholds', (x) => x['sleep']['index_target_h'] = 9),
    );
    expect(run(b, one)['main_pattern'], isNot('P07'));
    expect(run(e, two)['main_pattern'], isNot('P08'));
    expect(run(a, three)['index']['score'], isNot(run(a)['index']['score']));
  });
  test('learning case has no HR judgement', () {
    final r = run(cases.firstWhere((c) => c['id'] == 'F'));
    expect((r['cards'] as List).any((x) => x['metric'] == 'hr'), isFalse);
    expect((r['notes'] as List).any((x) => x['id'] == 'BS-1'), isTrue);
  });
  test('unresolved or malformed context falls back without push', () {
    final r = engine.analyze(
      AnalysisRecord(jsonMap(cases.first['record'])),
      (cases.first['history'] as List)
          .map((r) => AnalysisRecord(jsonMap(r)))
          .toList(),
      context: AnalysisContext({'shown': false}),
    );
    expect(r['data_limited'], isTrue);
    expect(r['push']['send'], isFalse);
    expect(r['suppressed_count'], 1);
    expect(r['banned_hits'], isEmpty);
  });
}
