import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../lib/features/analysis/analysis_config.dart';
import '../lib/features/analysis/analysis_engine.dart';
import '../lib/features/analysis/analysis_preview.dart';

void main() {
  test(
    'preview release flag default off',
    () => expect(analysisPreviewEnabled, isFalse),
  );
  testWidgets('actual preview loads bundle and fail-closed data shortage', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: AnalysisPreview(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('analysis-internal-preview')),
      findsOneWidget,
    );
    expect(find.text('어젯밤 데이터가 부족해요'), findsOneWidget);
  });
  testWidgets('synthetic L3 report shows config-only footer', (tester) async {
    final config = AnalysisConfig.parse({
      for (final n in AnalysisConfig.names)
        n: File('${AnalysisConfig.directory}/$n.json').readAsStringSync(),
    });
    final c =
        (jsonMap(
                  jsonDecode(
                    File('docs/analysis/tests/testcases.json')
                        .readAsStringSync(),
                  ),
                )['cases']
                as List)
            .firstWhere((c) => c['id'] == 'D');
    final report = AnalysisEngine(config).analyze(
      AnalysisRecord(jsonMap(c['record'])),
      (c['history'] as List).map((r) => AnalysisRecord(jsonMap(r))).toList(),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SingleChildScrollView(
          child: AnalysisPreviewReport(report: report),
        ),
      ),
    );
    expect(find.text(config.messages['footers']['CS-4']), findsOneWidget);
    expect(find.text(report['headline']), findsOneWidget);
  });
}
