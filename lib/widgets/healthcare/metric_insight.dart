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
    final fmt = DateFormat.MMMd(locale);
    final clock = DateFormat.Hm(locale);
    final number = NumberFormat('0.#', locale);
    final w = history.window, day = w.range == ToggleRange.day;
    final finding = history.finding;
    if (finding == null) return const SizedBox.shrink();
    final (id, title, icon, unit) = switch (metric) {
      DataType.HeartRate => (
        'heart',
        '심박 인사이트',
        sh.LucideIcons.heartPulse,
        'bpm',
      ),
      DataType.Oxygen => ('oxygen', '혈중산소 인사이트', sh.LucideIcons.droplets, '%'),
      DataType.Stress => (
        'stress',
        '링 추정 스트레스 점수',
        sh.LucideIcons.activity,
        tr('점'),
      ),
      _ => throw ArgumentError.value(metric),
    };
    String fill(String template, Map<String, String> args) {
      var result = tr(template);
      for (final entry in args.entries) {
        result = result.replaceAll('{${entry.key}}', entry.value);
      }
      return result;
    }

    String slot(int h) {
      final start = DateTime(2000, 1, 1, h);
      return '${clock.format(start)}–${clock.format(start.add(const Duration(hours: 2)))}';
    }

    String value(double n, String unit) =>
        '${number.format(n)}${locale == 'ko' && unit != 'bpm' ? '' : '\u00a0'}$unit';
    final delta = value(
      finding.difference.abs(),
      metric == DataType.Oxygen ? tr('%p') : unit,
    );
    // Migrated records can inherit firmwareAuto without a verified method.
    final method = switch (finding.source) {
      'appManual' => tr('직접 측정'),
      'appTimerFallback' => tr('앱 자동 측정'),
      _ => null,
    };
    final support = <String>[];
    final String lead;
    final String action;
    switch (finding) {
      case BaselineFinding f:
        action = fill(
          metric == DataType.Stress
              ? '다음 {slot} 측정에 당시 하던 일을 같이 기록해 보세요.'
              : '다음 {slot}에는 이전과 비슷한 조건에서 재보세요.',
          {'slot': slot(f.hour)},
        );
        lead = fill(
          metric == DataType.Oxygen
              ? (f.difference > 0
                    ? '3일 연속 {slot} 산소포화도가 이전보다 높았어요.'
                    : '3일 연속 {slot} 산소포화도가 이전보다 낮았어요.')
              : f.difference > 0
              ? '{slot} 평균이 내 이전 기록보다 {diff} 높았어요.'
              : '{slot} 평균이 내 이전 기록보다 {diff} 낮았어요.',
          {'slot': slot(f.hour), 'diff': delta},
        );
        support.add(
          fill(
            metric == DataType.Oxygen
                ? '최근 3일 평균 {value} · 차이 {diff} · {n}회'
                : '선택일 평균 {value} · 측정 {n}회',
            {
              'diff': delta,
              'value': value(f.currentMean, unit),
              'n': number.format(f.currentCount),
            },
          ),
        );
        support.add(
          fill('같은 시간대 {days}일의 중앙값 {value} · 측정 {n}회', {
            'days': number.format(f.days),
            'value': value(f.baseline, unit),
            'n': number.format(f.observations),
          }),
        );
      case RepeatedFinding f:
        action = fill(
          metric == DataType.Stress
              ? '다음 {slot} 측정에 당시 하던 일을 같이 기록해 보세요.'
              : '다음 {slot}에는 이전과 비슷한 조건에서 재보세요.',
          {'slot': slot(f.lastHour)},
        );
        lead = fill(
          switch ((f.matching == f.days, f.difference > 0)) {
            (true, true) => '기록한 {days}일 모두 {late} 평균이 더 높았어요.',
            (true, false) => '기록한 {days}일 모두 {late} 평균이 더 낮았어요.',
            (false, true) => '{days}일 중 {n}일, {late} 평균이 더 높았어요.',
            (false, false) => '{days}일 중 {n}일, {late} 평균이 더 낮았어요.',
          },
          {
            'days': number.format(f.days),
            'n': number.format(f.matching),
            'late': slot(f.lastHour),
          },
        );
        support.add('${slot(f.firstHour)} → ${slot(f.lastHour)}');
        support.add(
          fill('날짜별 차이의 중앙값 {diff} · 측정 {n}회', {
            'diff': delta,
            'n': number.format(f.observations),
          }),
        );
    }
    final refFmt =
        finding.from.year == w.lastDay.year && finding.to.year == w.lastDay.year
        ? fmt
        : DateFormat.yMMMd(locale);
    final dates = fill('비교 기록 {dates}', {
      'dates': '${refFmt.format(finding.from)} – ${refFmt.format(finding.to)}',
    });
    support.add(method == null ? dates : '$dates · $method');
    if (metric == DataType.Oxygen && finding is BaselineFinding) {
      support.insert(
        0,
        '${fmt.format(finding.currentFrom)} – ${fmt.format(finding.currentTo)}',
      );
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
            const SizedBox(height: 12),
            Text(
              action,
              key: ValueKey('$id-insight-action'),
              style: detailStyle.copyWith(
                color: plumInk,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
