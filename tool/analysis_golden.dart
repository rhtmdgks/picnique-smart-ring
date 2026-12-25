import 'dart:io';
import 'dart:convert';

import '../lib/features/analysis/analysis_config.dart';
import '../lib/features/analysis/analysis_engine.dart';

JsonMap read(String p) => jsonMap(jsonDecode(File(p).readAsStringSync()));
void main() {
  final cfg = AnalysisConfig.parse({
    for (final n in AnalysisConfig.names)
      n: File('${AnalysisConfig.directory}/$n.json').readAsStringSync(),
  });
  final engine = AnalysisEngine(cfg);
  final cases = read('docs/analysis/tests/testcases.json')['cases'] as List;
  var fail = 0;
  for (final c in cases) {
    final r = engine.analyze(
      AnalysisRecord(jsonMap(c['record'])),
      (c['history'] as List).map((r) => AnalysisRecord(jsonMap(r))).toList(),
      context: AnalysisContext(jsonMap(c['context'])),
      mode: AnalysisMode.values.byName(c['mode']),
    );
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
    final expected = jsonMap(c['expected']);
    final differs = expected.keys
        .where((k) => jsonEncode(got[k]) != jsonEncode(expected[k]))
        .toList();
    final actual = AnalysisEngine.render(r);
    if (differs.isEmpty && actual == c['golden_text']) {
      stdout.writeln('PASS ${c['id']}');
    } else {
      fail++;
      stdout.writeln(
        'FAIL ${c['id']} ${differs.join(',')} text=${actual == c['golden_text']} suppressed=${r['suppressed_count']}',
      );
      if (differs.isNotEmpty) {
        for (final k in differs) {
          stdout.writeln('$k expected=${expected[k]} actual=${got[k]}');
        }
      } else {
        stdout.writeln(actual);
        stdout.writeln(c['golden_text']);
      }
    }
  }
  stdout.writeln('${cases.length - fail}/${cases.length}');
  if (fail != 0) exitCode = 1;
}
