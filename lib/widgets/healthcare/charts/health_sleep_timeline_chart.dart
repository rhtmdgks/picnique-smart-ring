import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import '../../../core/enum/sleep.dart';
import '../../../core/models/sleep.dart';
import '../../../l10n/picnique_locale.dart';
import '../../picnique_ui.dart';
import 'health_chart_empty.dart';

const _lanes = [
  (SleepType.awake, '깨어', Color(0xffe4bfaf)),
  (SleepType.rem, 'REM', Color(0xffd5b5e8)),
  (SleepType.shallow, '얕은', Color(0xffa3bfdc)),
  (SleepType.deep, '깊은', Color(0xff9988ce)),
];

class HealthSleepTimelineChart extends StatefulWidget {
  const HealthSleepTimelineChart({super.key, required this.data});
  final SleepData data;
  @override
  State<HealthSleepTimelineChart> createState() =>
      _HealthSleepTimelineChartState();
}

class _HealthSleepTimelineChartState extends State<HealthSleepTimelineChart> {
  int? index;
  @override
  void didUpdateWidget(HealthSleepTimelineChart old) {
    super.didUpdateWidget(old);
    if (!identical(old.data.sleep, widget.data.sleep)) index = null;
  }

  @override
  Widget build(BuildContext context) {
    final stages =
        widget.data.sleep.where((s) => s.endTime.isAfter(s.startTime)).toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
    if (stages.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: HealthChartEmpty(message: '수면 데이터 없음'),
      );
    }
    final start = widget.data.observedStart ?? stages.first.startTime;
    final end =
        widget.data.observedEnd ??
        stages.map((s) => s.endTime).reduce((a, b) => a.isAfter(b) ? a : b);
    final span = end.difference(start).inMicroseconds;
    double fraction(DateTime time) =>
        time.difference(start).inMicroseconds / span;
    final selected = index == null ? null : stages[index!];
    final tr = PicniqueStrings.of(context).translate;
    final clock = DateFormat.Hm(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final caption = selected == null
        ? tr('수면 단계')
        : tr(_lanes.firstWhere((l) => l.$1 == selected.sleepType).$2);
    final time =
        '${clock.format(selected?.startTime ?? start)} – ${clock.format(selected?.endTime ?? end)}';
    final large = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final startLabel = clock.format(start), endLabel = clock.format(end);
    void change(int? next) {
      if (index != next) setState(() => index = next);
    }

    String spoken(SleepStage s) =>
        '${tr(_lanes.firstWhere((l) => l.$1 == s.sleepType).$2)}, ${clock.format(s.startTime)} – ${clock.format(s.endTime)}';
    return Semantics(
      label:
          '${tr('수면 단계')}, ${DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag()).format(widget.data.date)}',
      value: '$caption, $time',
      liveRegion: index != null,
      increasedValue: index == stages.length - 1
          ? null
          : spoken(stages[(index ?? -1) + 1]),
      decreasedValue: index == 0
          ? null
          : spoken(stages[(index ?? stages.length) - 1]),
      onIncrease: index == stages.length - 1
          ? null
          : () => change((index ?? -1) + 1),
      onDecrease: index == 0
          ? null
          : () => change((index ?? stages.length) - 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(caption, style: detailStyle),
          const SizedBox(height: 3),
          Text(time, style: titleStyle.copyWith(fontSize: 23)),
          const SizedBox(height: 12),
          for (final lane in _lanes)
            Builder(
              builder: (context) {
                final name = LocalText(
                  lane.$2,
                  style: detailStyle.copyWith(color: inkColor),
                );
                final track = LayoutBuilder(
                  builder: (context, box) => GestureDetector(
                    key: ValueKey('sleep-lane-${lane.$1.name}'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (e) {
                      final f = (e.localPosition.dx / box.maxWidth).clamp(
                        0.0,
                        1.0,
                      );
                      final found = stages.indexWhere(
                        (s) =>
                            s.sleepType == lane.$1 &&
                            fraction(s.startTime) <= f &&
                            f < fraction(s.endTime),
                      );
                      change(found < 0 ? null : found);
                    },
                    excludeFromSemantics: true,
                    child: SizedBox(
                      height: 48,
                      child: Center(
                        child: SizedBox(
                          height: 17,
                          child: Stack(
                            clipBehavior: Clip.hardEdge,
                            children: [
                              Positioned.fill(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: const Color(0xff332f37),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                              for (var i = 0; i < stages.length; i++)
                                if (stages[i].sleepType == lane.$1)
                                  Positioned(
                                    left:
                                        box.maxWidth *
                                        fraction(stages[i].startTime),
                                    width: math.max(
                                      0,
                                      box.maxWidth *
                                          (fraction(stages[i].endTime) -
                                              fraction(stages[i].startTime)),
                                    ),
                                    top: 0,
                                    bottom: 0,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: lane.$3.withValues(
                                          alpha: index == null || i == index
                                              ? 1
                                              : .66,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                        border: i == index
                                            ? Border.all(
                                                color: inkColor,
                                                width: 2,
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
                return large
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [name, track],
                      )
                    : Row(
                        children: [
                          SizedBox(width: 76, child: name),
                          Expanded(child: track),
                        ],
                      );
              },
            ),
          Padding(
            padding: EdgeInsets.only(left: large ? 0 : 76, top: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(startLabel, style: detailStyle.copyWith(fontSize: 13)),
                Text(endLabel, style: detailStyle.copyWith(fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
