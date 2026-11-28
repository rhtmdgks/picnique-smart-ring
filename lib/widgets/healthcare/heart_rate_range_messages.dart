import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import '../../core/charts/vital_history.dart';
import '../../core/enum/toggle_range.dart';
import '../../l10n/picnique_locale.dart';
import '../picnique_ui.dart';

class HeartRateRangeMessages extends StatelessWidget {
  const HeartRateRangeMessages({super.key, required this.history});
  final VitalHistory history;

  @override
  Widget build(BuildContext context) {
    final average = history.average;
    if (average == null) return const SizedBox.shrink();
    final window = history.window;
    final fmt = DateFormat.MMMd(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final period = window.range == ToggleRange.day
        ? fmt.format(window.start)
        : '${fmt.format(window.start)} – ${fmt.format(window.lastDay)}';
    final tr = PicniqueStrings.of(context).translate;
    String observed(int value, {required bool minimum}) {
      final mark = history.marks.firstWhere(
        (m) => (minimum ? m.low : m.high) == value,
      );
      if (window.range == ToggleRange.day) {
        final time = DateFormat.jms(
          Localizations.localeOf(context).toLanguageTag(),
        ).format(mark.start);
        return '${tr('처음 관측된 시각')} · $time';
      }
      final last = DateTime(mark.end.year, mark.end.month, mark.end.day - 1);
      final range = last == mark.start
          ? fmt.format(last)
          : '${fmt.format(mark.start)} – ${fmt.format(last)}';
      return '${tr('처음 관측된 기간')} · $range';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 3,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: const LocalText('측정 요약', style: titleStyle),
            ),
            Text(period, style: detailStyle),
          ],
        ),
        const SizedBox(height: 10),
        sh.Card(
          theme: sh.CardTheme(
            filled: true,
            fillColor: const Color(0xff2d2931),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
            borderRadius: BorderRadius.circular(20),
            borderColor: const Color(0xff514953),
            borderWidth: 1,
            duration: Duration.zero,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Statistic(
                key: const ValueKey('heart-stat-average'),
                label: '평균',
                value: average,
                icon: sh.LucideIcons.activity,
                interpretation: tr('이 기간의 측정 {n}회로 계산했어요.').replaceAll(
                  '{n}',
                  NumberFormat.decimalPattern(
                    Localizations.localeOf(context).toLanguageTag(),
                  ).format(history.count),
                ),
              ),
              const sh.Divider(),
              _Statistic(
                key: const ValueKey('heart-stat-minimum'),
                label: '최소',
                value: history.low,
                icon: sh.LucideIcons.arrowDown,
                interpretation: observed(history.low, minimum: true),
              ),
              const sh.Divider(),
              _Statistic(
                key: const ValueKey('heart-stat-maximum'),
                label: '최대',
                value: history.high,
                icon: sh.LucideIcons.arrowUp,
                interpretation: observed(history.high, minimum: false),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Statistic extends StatelessWidget {
  const _Statistic({
    super.key,
    required this.label,
    required this.icon,
    required this.value,
    required this.interpretation,
  });
  final String label, interpretation;
  final int value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final name = picniqueTr(context, label), note = interpretation;
    final number = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    ).format(value);
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PicIcon(icon, size: 17),
        const SizedBox(width: 8),
        Flexible(child: Text(name, style: rowStyle)),
      ],
    );
    final reading = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: number,
            style: titleStyle.copyWith(
              fontSize: 27,
              height: 1.15,
              letterSpacing: -.7,
            ),
          ),
          TextSpan(
            text: '  bpm',
            style: detailStyle.copyWith(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$name, $number bpm, $note',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: LayoutBuilder(
          builder: (context, box) {
            final stacked =
                MediaQuery.textScalerOf(context).scale(16) >= 24 ||
                box.maxWidth < 218;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (stacked) ...[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: title,
                  ),
                  const SizedBox(height: 6),
                  reading,
                ] else
                  Row(
                    children: [
                      Expanded(child: title),
                      const SizedBox(width: 10),
                      reading,
                    ],
                  ),
                const SizedBox(height: 6),
                Text(
                  note,
                  style: detailStyle.copyWith(color: const Color(0xffd2cbd6)),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
