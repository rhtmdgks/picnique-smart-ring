import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../../core/charts/vital_history.dart';
import '../../core/enum/toggle_range.dart';
import '../../core/enum/data_type.dart';
import '../../l10n/picnique_locale.dart';
import '../picnique_ui.dart';

class MetricInsight extends StatelessWidget {
  const MetricInsight({super.key, required this.history, required this.metric});
  final VitalHistory history;
  final DataType metric;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final tr = PicniqueStrings.of(context).translate;
    final fmt = DateFormat.MMMd(locale), clock = DateFormat.jm(locale);
    final digits = NumberFormat.decimalPattern(locale);
    final mean = NumberFormat('0.#', locale);
    final w = history.window, day = w.range == ToggleRange.day;
    final e = history.evidence!;
    final (id, title, icon, unit, empty, cue) = switch (metric) {
      DataType.HeartRate => (
        'heart',
        '심박 인사이트',
        sh.LucideIcons.heartPulse,
        'bpm',
        '이 기간에 기록된 심박수가 없어요.',
        '다음에는 같은 시간대의 심박을 비교해 보세요.',
      ),
      DataType.Oxygen => (
        'oxygen',
        '혈중산소 인사이트',
        sh.LucideIcons.droplets,
        '%',
        '이 기간에 기록된 산소포화도가 없어요.',
        '비슷한 시간과 조건에서 잰 기록을 비교해 보세요.',
      ),
      DataType.Stress => (
        'stress',
        '스트레스 점수 인사이트',
        sh.LucideIcons.activity,
        tr('점'),
        '이 기간에 기록된 스트레스 점수가 없어요.',
        '링이 추정한 점수예요. 측정할 때 하던 일을 메모해 보세요.',
      ),
      _ => throw ArgumentError.value(metric, 'metric'),
    };
    String count(int n) => tr('측정 {n}회').replaceAll('{n}', digits.format(n));
    String value(num n) => metric == DataType.Stress && n == 1
        ? tr('1점')
        : '${mean.format(n)}${locale == 'ko' && metric != DataType.HeartRate ? '' : '\u00a0'}$unit';
    final support = <String>[];
    String lead;
    if (history.count == 0) {
      lead = tr(empty);
      support.add(tr('기록이 쌓이면 측정 시간대별 차이를 볼 수 있어요.'));
    } else if (history.count == 1) {
      lead = tr(
        '한 번 기록한 값은 {value}입니다.',
      ).replaceAll('{value}', value(history.low));
      support.add(day ? clock.format(e.start!) : fmt.format(e.start!));
    } else if (day && e.comparable) {
      final delta = e.secondMean - e.firstMean;
      // Describe the two means as similar for small displayed differences. This is an editorial
      // choice about emphasis, never a threshold for interpreting a reading.
      if (delta.abs() < (metric == DataType.Oxygen ? 1 : 3)) {
        lead = tr('오전과 오후 평균이 비슷했어요.');
      } else {
        final magnitude = mean.format(delta.abs());
        final difference = metric != DataType.Oxygen
            ? value(delta.abs())
            : magnitude == digits.format(1)
            ? tr('1%p')
            : '$magnitude\u00a0${tr('%p')}';
        lead = tr(
          delta > 0
              ? '오후 평균이 오전보다 {difference} 높았어요.'
              : '오후 평균이 오전보다 {difference} 낮았어요.',
        ).replaceAll('{difference}', difference);
      }
      String group(String label, double average, int n) =>
          '${tr(label)}  ${value(average)} · ${count(n)}';
      support.addAll([
        group('오전 평균', e.firstMean, e.firstCount),
        group('오후 평균', e.secondMean, e.secondCount),
      ]);
    } else {
      final span = history.low == history.high
          ? value(history.low)
          : '${digits.format(history.low)}\u2060–\u2060${value(history.high)}';
      lead = tr(
        history.low == history.high
            ? '기록된 값은 모두 {value}입니다.'
            : '측정 범위는 {value}입니다.',
      ).replaceAll('{value}', span);
      final coverage = day
          ? (e.timeCount == 1
                ? clock.format(e.start!)
                : '${clock.format(e.start!)} – ${clock.format(e.end!)}')
          : tr('기록한 날: {n}일').replaceAll('{n}', digits.format(e.timeCount));
      support.add('$coverage · ${count(history.count)}');
    }
    final large = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final first = (large ? DateFormat.yMd(locale) : DateFormat.yMMMd(locale))
        .format(w.start);
    final period = day ? first : '$first – ${fmt.format(w.lastDay)}';
    return Semantics(
      key: ValueKey('$id-insight'),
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
                  PicIcon(icon, color: plum, size: 19),
                  LocalText(title, style: rowStyle.copyWith(color: plumInk)),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              period,
              key: ValueKey('$id-insight-period'),
              style: detailStyle.copyWith(color: mutedPlum),
            ),
            const SizedBox(height: 16),
            Text(
              lead,
              key: ValueKey('$id-insight-lead'),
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
            if (history.count > 0 || metric == DataType.Stress) ...[
              const SizedBox(height: 10),
              Text(tr(cue), style: detailStyle.copyWith(color: plumInk)),
            ],
            const SizedBox(height: 10),
            LocalText(
              '개인 기록을 위한 정보이며 진단용이 아닙니다.',
              style: detailStyle.copyWith(color: mutedPlum, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
