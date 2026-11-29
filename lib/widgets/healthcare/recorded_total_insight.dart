import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import '../../l10n/picnique_locale.dart';
import '../picnique_ui.dart';

enum RecordedTotal { sleep, steps }

/// Recent personal comparisons use dated totals and leave out missing days.
class RecordedTotalInsight extends StatelessWidget {
  const RecordedTotalInsight({
    super.key,
    required this.metric,
    required this.day,
    required this.recorded,
  });

  final RecordedTotal metric;
  final DateTime day;
  final Map<DateTime, int> recorded;

  @override
  Widget build(BuildContext context) {
    final sleep = metric == RecordedTotal.sleep;
    final title = sleep ? '수면 인사이트' : '활동 인사이트';
    final locale = Localizations.localeOf(context).toLanguageTag();
    final tr = PicniqueStrings.of(context).translate;
    final referenceStart = DateTime(day.year, day.month, day.day - 14);
    final values =
        recorded.entries
            .where(
              (e) =>
                  e.value > 0 &&
                  !e.key.isBefore(referenceStart) &&
                  e.key.isBefore(day),
            )
            .map((e) => e.value)
            .toList()
          ..sort();
    final current = recorded[day];
    final enough = current != null && current > 0 && values.length >= 5;
    final mid = values.length ~/ 2;
    final baseline = !enough
        ? 0
        : values.length.isOdd
        ? values[mid]
        : ((values[mid - 1] + values[mid]) / 2).round();
    final delta = current == null ? 0 : current - baseline;
    // Editorial display thresholds for personal observations.
    final material =
        enough &&
        (sleep
            ? delta.abs() >= 45
            : delta.abs() >= 500 && delta.abs() >= baseline * .30);
    final number = NumberFormat.decimalPattern(locale);
    String formatValue(int value) => sleep
        ? tr('{h}시간 {m}분')
              .replaceAll('{h}', number.format(value ~/ 60))
              .replaceAll('{m}', number.format(value % 60))
        : tr('{n}걸음').replaceAll('{n}', number.format(value));
    final headline = material
        ? tr(
            delta < 0 ? '이전 기록보다 {value} 적었어요.' : '이전 기록보다 {value} 많았어요.',
          ).replaceAll('{value}', formatValue(delta.abs()))
        : tr(
            current == null || current <= 0
                ? (sleep ? '비교할 야간 수면 기록이 없어요.' : '비교할 하루 걸음 기록이 없어요.')
                : enough
                ? '이 날짜에 기록된 {value}'
                : '비교에 사용할 앞선 기록이 더 필요해요.',
          ).replaceAll('{value}', formatValue(current ?? 0));
    final date = DateFormat.yMMMd(locale).format(day);
    final support = !material
        ? (current != null && !enough
              ? tr(
                  '최근 14일 중 비교 가능 {n}일 · 최소 5일 필요',
                ).replaceAll('{n}', number.format(values.length))
              : null)
        : tr('선택 기록 {value} · 이전 {n}일 중앙값 {baseline}')
              .replaceAll('{value}', formatValue(current))
              .replaceAll('{n}', number.format(values.length))
              .replaceAll('{baseline}', formatValue(baseline));
    final action = material
        ? tr(
            sleep
                ? (delta < 0
                      ? '다음 취침 계획을 잡을 때 평소 수면 시간과 다음 기상 시각을 함께 참고해 보세요.'
                      : '잠든 시각과 일어난 시각을 함께 보면 어느 쪽이 달라졌는지 확인할 수 있어요.')
                : '비슷한 일정의 하루를 골라 날짜별 걸음수를 비교해 보세요.',
          )
        : null;

    return Semantics(
      container: true,
      child: PicPanel(
        key: ValueKey(sleep ? 'sleep-insight' : 'activity-insight'),
        color: porcelain,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Row(
                children: [
                  PicIcon(
                    sleep ? sh.LucideIcons.moon : sh.LucideIcons.footprints,
                    color: plum,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LocalText(
                      title,
                      style: rowStyle.copyWith(color: plumInk),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(date, style: detailStyle.copyWith(color: mutedPlum)),
            const SizedBox(height: 12),
            Text(
              headline,
              key: const ValueKey('recorded-total-insight-lead'),
              style: titleStyle.copyWith(
                color: plumInk,
                fontSize: MediaQuery.textScalerOf(context).scale(16) >= 24
                    ? 20
                    : 24,
                height: 1.28,
              ),
            ),
            if (support != null) ...[
              const SizedBox(height: 10),
              Text(support, style: detailStyle.copyWith(color: mutedPlum)),
            ],
            if (action != null) ...[
              const SizedBox(height: 14),
              const SizedBox(
                height: 1,
                child: ColoredBox(color: Color(0xffcfc4d6)),
              ),
              const SizedBox(height: 12),
              Text(
                action,
                key: const ValueKey('recorded-total-insight-action'),
                style: detailStyle.copyWith(
                  color: plumInk,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
