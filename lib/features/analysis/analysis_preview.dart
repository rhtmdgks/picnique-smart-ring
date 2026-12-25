import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'analysis_config.dart';
import 'analysis_engine.dart';

/// Internal preview only. This can never turn on for a release build.
/// Real ring data, persistent reports, notifications, and scheduling are not
/// connected until field mapping and clinical/privacy review are signed off.
const analysisPreviewEnabled =
    kDebugMode &&
    bool.fromEnvironment('PICNIQUE_ANALYSIS_PREVIEW', defaultValue: false);

class AnalysisPreview extends StatefulWidget {
  const AnalysisPreview({super.key, this.record, this.history = const []});

  /// Developer-injected normalized fixture; production screen doesn't supply
  /// any actual ring data and never presents a synthetic health judgement.
  final AnalysisRecord? record;
  final List<AnalysisRecord> history;
  @override
  State<AnalysisPreview> createState() => _AnalysisPreviewState();
}

class _AnalysisPreviewState extends State<AnalysisPreview> {
  static Future<AnalysisConfig?>? _cached;
  static Future<AnalysisConfig?> _load() async {
    try {
      return AnalysisConfig.parse({
        for (final name in AnalysisConfig.names)
          name: await rootBundle.loadString(
            '${AnalysisConfig.directory}/$name.json',
          ),
      });
    } catch (_) {
      // Generic event only; never log config error text, input or report.
      debugPrint('analysis_config_invalid');
      return null;
    }
  }

  late final Future<AnalysisConfig?> _config = _cached ??= _load();
  @override
  Widget build(BuildContext context) => FutureBuilder<AnalysisConfig?>(
    future: _config,
    builder: (context, snapshot) {
      final config = snapshot.data;
      if (config == null) return const SizedBox.shrink();
      final report = AnalysisEngine(config)
          .analyze(widget.record ?? AnalysisRecord({}), widget.history);
      return AnalysisPreviewReport(report: report);
    },
  );
}

/// No side effects. Uses only supplied approved configuration text.
/// Deliberately excludes the conflicted index footnote until copy is approved;
/// current package contains a banned token in that non-footer disclosure.
class AnalysisPreviewReport extends StatelessWidget {
  const AnalysisPreviewReport({super.key, required this.report});
  final JsonMap report;
  @override
  Widget build(BuildContext context) {
    final fields = <String>[
      if (report['index'] != null) report['index']['text'],
      if (report['headline'] != null) report['headline'],
      if ((report['evidence'] ?? '') != '') report['evidence'],
      if (report['body'] != null) report['body'],
      for (final group in ['cards', 'notes', 'actions'])
        for (final item in report[group] as List) ...[
          if (item['title'] != null) item['title'],
          item['text'],
        ],
      for (final item in report['footers'] as List) item['text'],
    ];
    return Padding(
      key: const ValueKey('analysis-internal-preview'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final text in fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(text),
            ),
        ],
      ),
    );
  }
}
