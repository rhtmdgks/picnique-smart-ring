import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../../core/charts/vital_history.dart';
import '../../core/enum/toggle_range.dart';
import '../../l10n/picnique_locale.dart';
import '../picnique_ui.dart';

class HeartInsight extends StatelessWidget {
  const HeartInsight({super.key, required this.history});
  final VitalHistory history;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final tr = PicniqueStrings.of(context).translate;
    final fmt = DateFormat.MMMd(locale), clock = DateFormat.jm(locale);
    final digits = NumberFormat.decimalPattern(locale);
    final mean = NumberFormat('0.#', locale);
    final w = history.window, day = w.range == ToggleRange.day;
    final e = history.heartEvidence!;
    String dates(DateTime start, DateTime last) => start == last
        ? fmt.format(start)
        : '${fmt.format(start)} – ${fmt.format(last)}';
    String count(int n) => tr('측정 {n}회').replaceAll('{n}', digits.format(n));
    String lead;
    final support = <String>[];
    if (e.comparable) {
      final delta = e.secondMean - e.firstMean;
      final source = day
          ? (delta.abs() < 1
                ? '오전과 오후의 평균 차이는 1 bpm 미만이었어요.'
                : delta > 0
                ? '오후 평균이 오전보다 약 {n} bpm 높았어요.'
                : '오후 평균이 오전보다 약 {n} bpm 낮았어요.')
          : (delta.abs() < 1
                ? '전반과 후반의 평균 차이는 1 bpm 미만이었어요.'
                : delta > 0
                ? '후반 평균이 전반보다 약 {n} bpm 높았어요.'
                : '후반 평균이 전반보다 약 {n} bpm 낮았어요.');
      lead = tr(source).replaceAll('{n}', mean.format(delta.abs()));
      final before = day
          ? tr('오전')
          : dates(
              w.start,
              DateTime(e.split.year, e.split.month, e.split.day - 1),
            );
      final after = day ? tr('오후') : dates(e.split, w.lastDay);
      support.addAll([
        '$before   ${mean.format(e.firstMean)} bpm · ${count(e.firstCount)}',
        '$after   ${mean.format(e.secondMean)} bpm · ${count(e.secondCount)}',
      ]);
    } else if (history.marks.isEmpty) {
      lead = tr('이 기간에 기록된 심박수가 없어요.');
      support.add(tr('기록이 쌓이면 측정 시간대별 차이를 볼 수 있어요.'));
    } else if (day) {
      lead = e.timeCount == 1
          ? tr('한 시점의 측정 기록이 있어요.')
          : tr('이 날짜의 측정은 {start}부터 {end}까지예요.')
                .replaceAll('{start}', clock.format(e.start!))
                .replaceAll('{end}', clock.format(e.end!));
      support.add(
        e.timeCount == 1
            ? '${clock.format(e.start!)} · ${count(history.count)}'
            : count(history.count),
      );
    } else {
      lead = tr(
        '선택한 기간 중 {n}일에 심박을 기록했어요.',
      ).replaceAll('{n}', digits.format(e.timeCount));
      support.add(count(history.count));
    }
    final large = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final first = (large ? DateFormat.yMd(locale) : DateFormat.yMMMd(locale))
        .format(w.start);
    final period = day ? first : '$first – ${fmt.format(w.lastDay)}';
    return Semantics(
      key: const ValueKey('heart-insight'),
      container: true,
      explicitChildNodes: true,
      child: PicPanel(
        color: porcelain,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Wrap(
                spacing: 8,
                runSpacing: 3,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const PicIcon(
                    sh.LucideIcons.heartPulse,
                    color: plum,
                    size: 19,
                  ),
                  LocalText(
                    '심박 인사이트',
                    style: rowStyle.copyWith(color: plumInk),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              period,
              key: const ValueKey('heart-insight-period'),
              style: detailStyle.copyWith(color: mutedPlum),
            ),
            const SizedBox(height: 16),
            Text(
              lead.replaceAll(' bpm', '\u00a0bpm'),
              key: const ValueKey('heart-insight-lead'),
              style: titleStyle.copyWith(
                fontSize: 24,
                height: 1.35,
                color: plumInk,
                letterSpacing: -.5,
              ),
            ),
            const SizedBox(height: 14),
            const SizedBox(
              height: 1,
              child: ColoredBox(color: Color(0xffcfc4d6)),
            ),
            const SizedBox(height: 10),
            for (final line in support)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  line,
                  style: detailStyle.copyWith(color: mutedPlum),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
