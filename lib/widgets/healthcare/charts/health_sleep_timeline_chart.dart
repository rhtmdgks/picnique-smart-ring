import 'dart:math' as math;
import 'dart:ui' show ClipOp;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../../../core/enum/sleep.dart';
import '../../../core/models/sleep.dart';
import '../../../l10n/picnique_locale.dart';
import '../../picnique_ui.dart';
import 'chart_step_button.dart';
import 'health_chart_empty.dart';

final _laneLabelStyle = detailStyle.copyWith(color: inkColor);
const _laneTrackHeight = 48.0;
const _stageBlockHeight = 30.0;
const _connectorInset = _stageBlockHeight / 2 - 3;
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
    final connections = [
      for (final (from, to) in widget.data.connectedStages)
        (
          from: _lanes.indexWhere((lane) => lane.$1 == from.sleepType),
          to: _lanes.indexWhere((lane) => lane.$1 == to.sleepType),
          position: fraction(to.startTime),
        ),
    ];
    final selected = index == null ? null : stages[index!];
    final tr = PicniqueStrings.of(context).translate;
    final locale = Localizations.localeOf(context);
    final clock = DateFormat.Hm(locale.toLanguageTag());
    String stageName(SleepType type) => locale.languageCode == 'ko'
        ? type.koreanChartLabel
        : tr(_lanes.firstWhere((lane) => lane.$1 == type).$2);
    final caption = selected == null
        ? tr('수면 단계')
        : stageName(selected.sleepType);
    final time =
        '${clock.format(selected?.startTime ?? start)} – ${clock.format(selected?.endTime ?? end)}';
    final large = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final startLabel = clock.format(start), endLabel = clock.format(end);
    void change(int? next) {
      if (index != next) setState(() => index = next);
    }

    String spoken(SleepStage s) =>
        '${stageName(s.sleepType)}, ${clock.format(s.startTime)} – ${clock.format(s.endTime)}';
    final previous = index == 0 ? null : (index ?? stages.length) - 1;
    final next = index == stages.length - 1 ? null : (index ?? -1) + 1;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          caption,
          key: const ValueKey('sleep-stage-name'),
          style: detailStyle,
        ),
        const SizedBox(height: 3),
        Text(
          time,
          key: const ValueKey('sleep-stage-time'),
          style: titleStyle.copyWith(fontSize: 23),
        ),
      ],
    );
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ChartStepButton(
          controlKey: const ValueKey('sleep-previous-stage'),
          previous: true,
          round: true,
          label: '이전 수면 구간',
          onTap: previous == null ? null : () => change(previous),
        ),
        const SizedBox(width: chartReadingStepGap),
        ChartStepButton(
          controlKey: const ValueKey('sleep-next-stage'),
          previous: false,
          round: true,
          label: '다음 수면 구간',
          onTap: next == null ? null : () => change(next),
        ),
      ],
    );
    return Semantics(
      label:
          '${tr('수면 단계')}, ${DateFormat.yMMMd(locale.toLanguageTag()).format(widget.data.date)}',
      value: '$caption, $time',
      liveRegion: index != null,
      increasedValue: next == null ? null : spoken(stages[next]),
      decreasedValue: previous == null ? null : spoken(stages[previous]),
      onIncrease: next == null ? null : () => change(next),
      onDecrease: previous == null ? null : () => change(previous),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) => large || box.maxWidth < 280
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      heading,
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: controls,
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: heading),
                      const SizedBox(width: 8),
                      controls,
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          for (final (laneIndex, lane) in _lanes.indexed)
            Builder(
              builder: (context) {
                final label = stageName(lane.$1);
                final name = Text(label, style: _laneLabelStyle);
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
                      height: _laneTrackHeight,
                      child: Center(
                        child: SizedBox(
                          height: _stageBlockHeight,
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
                final row = large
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
                if (connections.isEmpty) return row;
                return Stack(
                  children: [
                    row,
                    Positioned.fill(
                      left: large ? 0 : 76,
                      child: IgnorePointer(
                        child: CustomPaint(
                          key: ValueKey('sleep-connections-${lane.$1.name}'),
                          painter: _LaneConnections(
                            laneIndex,
                            connections,
                            stackedLabel: large ? label : null,
                            scaler: MediaQuery.textScalerOf(context),
                            textDirection: Directionality.of(context),
                          ),
                        ),
                      ),
                    ),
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

class _LaneConnections extends CustomPainter {
  const _LaneConnections(
    this.lane,
    this.connections, {
    required this.stackedLabel,
    required this.scaler,
    required this.textDirection,
  });

  final int lane;
  final List<({int from, int to, double position})> connections;
  final String? stackedLabel;
  final TextScaler scaler;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    final center = stackedLabel == null
        ? size.height / 2
        : size.height - _laneTrackHeight / 2;
    canvas.save();
    if (stackedLabel case final label?) {
      // At large text sizes the lane names move above the tracks. Preserve
      // the connector's x position while leaving the text itself clear.
      final text = TextPainter(
        text: TextSpan(text: label, style: _laneLabelStyle),
        textDirection: textDirection,
        textScaler: scaler,
      )..layout(maxWidth: size.width);
      canvas.clipRect(
        Rect.fromLTWH(
          0,
          0,
          math.min(text.width + 4, size.width),
          size.height - _laneTrackHeight + 2,
        ),
        clipOp: ClipOp.difference,
      );
      text.dispose();
    }
    for (final link in connections) {
      final top = math.min(link.from, link.to);
      final bottom = math.max(link.from, link.to);
      if (lane < top || lane > bottom) continue;

      // Touch the inner edge of the rounded stage blocks. The stroke is
      // centered on their actual transition time, independent of text scale.
      final x = size.width * link.position;
      canvas.drawLine(
        Offset(x, lane == top ? center + _connectorInset : 0),
        Offset(x, lane == bottom ? center - _connectorInset : size.height),
        Paint()
          ..color = Color.lerp(
            _lanes[top].$3,
            _lanes[bottom].$3,
            .5,
          )!.withValues(alpha: .63)
          ..strokeWidth = 2,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LaneConnections old) =>
      old.lane != lane ||
      old.connections != connections ||
      old.stackedLabel != stackedLabel ||
      old.scaler != scaler ||
      old.textDirection != textDirection;
}
