import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import '../../core/charts/vital_history.dart';
import '../../core/enum/data_type.dart';
import '../../core/enum/toggle_range.dart';
import '../../l10n/picnique_locale.dart';
import '../picnique_ui.dart';

class VitalRangeSummary extends StatelessWidget {
  const VitalRangeSummary({
    super.key,
    required this.history,
    required this.metric,
    required this.unit,
    this.compact = false,
  });

  final VitalHistory history;
  final DataType metric;
  final String unit;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final average = history.average;
    if (average == null) return const SizedBox.shrink();

    final window = history.window;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = DateFormat.MMMd(locale);
    final time = DateFormat.jms(locale);
    final number = NumberFormat.decimalPattern(locale);
    final tr = PicniqueStrings.of(context).translate;
    String observed(int value, {required bool minimum}) {
      final mark = history.marks.firstWhere(
        (m) => (minimum ? m.low : m.high) == value,
      );
      if (window.range == ToggleRange.day) {
        return '${tr('처음 관측된 시각')} · ${time.format(mark.start)}';
      }
      final last = DateTime(mark.end.year, mark.end.month, mark.end.day - 1);
      final range = last == mark.start
          ? date.format(last)
          : '${date.format(mark.start)} – ${date.format(last)}';
      return '${tr('처음 관측된 기간')} · $range';
    }

    final averageNote = tr(
      '이 기간의 측정 {n}회로 계산했어요.',
    ).replaceAll('{n}', number.format(history.count));
    final readings = [
      (
        id: 'minimum',
        label: '최소',
        value: history.low,
        note: observed(history.low, minimum: true),
        icon: sh.LucideIcons.arrowDown,
      ),
      (
        id: 'average',
        label: '평균',
        value: average,
        note: averageNote,
        icon: sh.LucideIcons.activity,
      ),
      (
        id: 'maximum',
        label: '최대',
        value: history.high,
        note: observed(history.high, minimum: false),
        icon: sh.LucideIcons.arrowUp,
      ),
    ];
    final prefix = switch (metric) {
      DataType.Oxygen => 'oxygen',
      DataType.Stress => 'stress',
      _ => 'heart',
    };
    Widget statistic(int i, {bool across = false}) {
      final data = readings[i];
      return _Statistic(
        key: ValueKey('$prefix-stat-${data.id}'),
        name: tr(data.label),
        reading: number.format(data.value),
        unit: tr(unit),
        icon: data.icon,
        note: data.note,
        compact: compact,
        across: across,
      );
    }

    final title = tr('측정 요약');
    final heading = Semantics(
      header: true,
      label: title,
      excludeSemantics: true,
      child: Text(
        compact && locale == 'de'
            ? title.replaceFirst('Mess', 'Mess\u00ad')
            : title,
        textAlign: compact ? TextAlign.center : null,
        style: compact
            ? detailStyle.copyWith(fontSize: 14, fontWeight: FontWeight.w600)
            : titleStyle,
      ),
    );
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading,
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, bounds) {
              final across =
                  bounds.maxWidth >= 235 &&
                  MediaQuery.textScalerOf(context).scale(16) <= 19;
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xff312939),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xff46394f)),
                ),
                child: across
                    ? Row(
                        children: [
                          Expanded(child: statistic(0, across: true)),
                          const _StatDivider(vertical: true),
                          Expanded(child: statistic(1, across: true)),
                          const _StatDivider(vertical: true),
                          Expanded(child: statistic(2, across: true)),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          statistic(0),
                          const _StatDivider(),
                          statistic(1),
                          const _StatDivider(),
                          statistic(2),
                        ],
                      ),
              );
            },
          ),
        ],
      );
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
            heading,
            Text(
              window.range == ToggleRange.day
                  ? date.format(window.start)
                  : '${date.format(window.start)} – ${date.format(window.lastDay)}',
              style: detailStyle,
            ),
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
              statistic(1),
              const sh.Divider(),
              statistic(0),
              const sh.Divider(),
              statistic(2),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider({this.vertical = false});

  final bool vertical;

  @override
  Widget build(BuildContext context) => Container(
    width: vertical ? 1 : null,
    height: vertical ? 35 : 1,
    margin: vertical ? null : const EdgeInsets.symmetric(horizontal: 12),
    color: const Color(0xff514557),
  );
}

class _Statistic extends StatelessWidget {
  const _Statistic({
    super.key,
    required this.name,
    required this.reading,
    required this.unit,
    required this.icon,
    required this.note,
    required this.compact,
    required this.across,
  });

  final String name, reading, unit, note;
  final IconData icon;
  final bool compact, across;

  @override
  Widget build(BuildContext context) {
    final readingStyle = titleStyle.copyWith(
      fontSize: compact ? 23 : 27,
      height: 1.15,
      letterSpacing: -.7,
    );
    final value = across
        ? Column(
            children: [
              Text(reading, textAlign: TextAlign.center, style: readingStyle),
              Text(
                unit,
                textAlign: TextAlign.center,
                style: detailStyle.copyWith(fontSize: 12),
              ),
            ],
          )
        : Text.rich(
            textAlign: compact ? TextAlign.center : null,
            TextSpan(
              children: [
                TextSpan(text: reading, style: readingStyle),
                TextSpan(
                  text: '  $unit',
                  style: detailStyle.copyWith(
                    fontSize: compact ? 12 : null,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
    final title = compact
        ? Text(
            name,
            textAlign: TextAlign.center,
            style: detailStyle.copyWith(fontSize: 13, height: 1.2),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PicIcon(icon, size: 17),
              const SizedBox(width: 8),
              Flexible(child: Text(name, style: rowStyle)),
            ],
          );
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$name, $reading $unit, $note',
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? (across ? 8 : 12) : 0,
          vertical: compact ? 11 : 15,
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final stacked =
                across ||
                MediaQuery.textScalerOf(context).scale(16) >= 24 ||
                box.maxWidth < (compact ? 155 : 218);
            return Column(
              crossAxisAlignment: compact
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                if (stacked) ...[
                  title,
                  const SizedBox(height: 4),
                  value,
                ] else
                  Row(
                    mainAxisAlignment: compact
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    children: [
                      Flexible(
                        fit: compact ? FlexFit.loose : FlexFit.tight,
                        child: title,
                      ),
                      const SizedBox(width: 8),
                      if (compact) Flexible(child: value) else value,
                    ],
                  ),
                if (!compact) ...[
                  const SizedBox(height: 6),
                  Text(
                    note,
                    style: detailStyle.copyWith(color: const Color(0xffd2cbd6)),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
