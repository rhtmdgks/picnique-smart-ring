import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import '../../../core/charts/vital_history.dart';
import '../../../core/enum/data_type.dart';
import '../../../core/enum/toggle_range.dart';
import '../../../l10n/picnique_locale.dart';
import '../../picnique_ui.dart';
import '../vital_range_summary.dart';
import 'health_chart_empty.dart';

const _labelColor = Color(0xffc2b9cc);
const _chartSurface = Color(0xff211b2a);
const _chartEdge = Color(0xff3d3448);
const _guideColor = Color(0xffe5dcea);
const _chartLabel = TextStyle(
  fontFamily: 'Paperlogy',
  fontFamilyFallback: ['Picnique Noto Sans'],
  color: _labelColor,
  fontSize: 13,
  height: 1.25,
);

Color _metricColor(DataType metric) => switch (metric) {
  DataType.Oxygen => const Color(0xff81ddd8),
  DataType.Stress => const Color(0xffffb6ac),
  _ => const Color(0xffd7b3ff),
};

class VitalHistoryChart extends StatefulWidget {
  const VitalHistoryChart({
    super.key,
    required this.history,
    required this.metric,
    required this.unit,
  });

  final VitalHistory history;
  final DataType metric;
  final String unit;

  @override
  State<VitalHistoryChart> createState() => _VitalHistoryChartState();
}

class _VitalHistoryChartState extends State<VitalHistoryChart> {
  int? _selected;

  @override
  void didUpdateWidget(VitalHistoryChart old) {
    super.didUpdateWidget(old);
    if (old.history != widget.history || old.metric != widget.metric) {
      _selected = null;
    }
  }

  void _select(int? next) {
    if (_selected != next) setState(() => _selected = next);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.history;
    final w = data.window;
    final marks = data.marks;
    if (marks.isEmpty) {
      return const _ChartSurface(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: HealthChartEmpty(),
        ),
      );
    }

    final day = w.range == ToggleRange.day;
    final color = _metricColor(widget.metric);
    final scaler = MediaQuery.textScalerOf(context);
    final large = scaler.scale(16) >= 24;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final tr = PicniqueStrings.of(context).translate;
    final unit = tr(widget.unit);
    final dateFormat = DateFormat.MMMd(locale);
    final clock = DateFormat.jms(locale).format;
    final number = NumberFormat.decimalPattern(locale).format;
    String interval(DateTime a, DateTime end) {
      final b = DateTime(end.year, end.month, end.day - 1);
      return a == b
          ? dateFormat.format(a)
          : '${dateFormat.format(a)} – ${dateFormat.format(b)}';
    }

    String reading(int low, int high) =>
        low == high ? number(low) : '${number(low)}–${number(high)}';

    final mark = _selected == null
        ? (day ? marks.last : null)
        : marks[_selected!];
    final value = mark == null
        ? reading(data.low, data.high)
        : reading(mark.low, mark.high);
    final description = day
        ? clock(mark!.start)
        : mark != null
        ? interval(mark.start, mark.end)
        : tr(w.range == ToggleRange.halfYear ? '주별 측정 범위' : '일별 측정 범위');

    String spoken(VitalMark mark) {
      final when = day ? clock(mark.start) : interval(mark.start, mark.end);
      return '$when, ${reading(mark.low, mark.high)} $unit';
    }

    final selection = _selected ?? (day ? marks.length - 1 : null);
    void move(int step) {
      _select(
        ((selection ?? (step > 0 ? -1 : marks.length)) + step).clamp(
          0,
          marks.length - 1,
        ),
      );
    }

    final prev = selection != 0;
    final next = selection != marks.length - 1;
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepButton(
          previous: true,
          distinctReading: day,
          onTap: prev ? () => move(-1) : null,
        ),
        _StepButton(
          previous: false,
          distinctReading: day,
          onTap: next ? () => move(1) : null,
        ),
      ],
    );
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          description,
          key: const ValueKey('vital-time'),
          style: _chartLabel,
        ),
        const SizedBox(height: 3),
        Text.rich(
          key: const ValueKey('vital-value'),
          TextSpan(
            children: [
              TextSpan(
                text: value,
                style: titleStyle.copyWith(
                  fontSize: 36,
                  height: 1.05,
                  letterSpacing: -1.0,
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              TextSpan(text: '  $unit', style: _chartLabel),
            ],
          ),
        ),
      ],
    );
    final metricName = tr(
      widget.metric == DataType.Stress
          ? '링 추정 스트레스 점수'
          : widget.metric == DataType.Oxygen
          ? '혈중산소포화도'
          : widget.metric.displayName,
    );

    return _ChartSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (day && widget.metric == DataType.Stress) ...[
            const LocalText('기록된 현지 시각', style: _chartLabel),
            const SizedBox(height: 5),
          ],
          if (large) ...[
            heading,
            Align(alignment: AlignmentDirectional.centerEnd, child: controls),
          ] else
            Row(
              children: [
                Expanded(child: heading),
                controls,
              ],
            ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, box) {
              final geometry = _Plot(
                data,
                widget.metric,
                Size(box.maxWidth, large ? 226 : 186),
                scaler,
                locale,
                MediaQuery.highContrastOf(context),
              );
              return Semantics(
                label: '$metricName, ${interval(w.start, w.end)}, ${tr('차트')}',
                value:
                    '${day && _selected == null ? "${tr('최근 측정')}, " : ""}'
                    '$description, $value $unit',
                liveRegion: _selected != null,
                increasedValue: next
                    ? spoken(marks[(selection ?? -1) + 1])
                    : null,
                decreasedValue: prev
                    ? spoken(marks[(selection ?? marks.length) - 1])
                    : null,
                onIncrease: next ? () => move(1) : null,
                onDecrease: prev ? () => move(-1) : null,
                child: GestureDetector(
                  key: const ValueKey('vital-plot'),
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (e) => _select(geometry.pick(e.localPosition)),
                  onHorizontalDragStart: (e) =>
                      _select(geometry.pick(e.localPosition)),
                  onHorizontalDragUpdate: (e) =>
                      _select(geometry.pick(e.localPosition)),
                  child: CustomPaint(
                    size: geometry.size,
                    painter: _VitalPainter(geometry, _selected),
                  ),
                ),
              );
            },
          ),
          if (day) ...[
            const SizedBox(height: 14),
            VitalRangeSummary(
              history: data,
              metric: widget.metric,
              unit: widget.unit,
              compact: true,
            ),
          ],
        ],
      ),
    );
  }
}

class _ChartSurface extends StatelessWidget {
  const _ChartSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_chartSurface, Color(0xff1b1721)],
      ),
      border: Border.all(color: _chartEdge),
      borderRadius: BorderRadius.circular(18),
    ),
    padding: const EdgeInsets.all(14),
    child: child,
  );
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.previous,
    required this.distinctReading,
    required this.onTap,
  });

  final bool previous, distinctReading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = picniqueTr(context, previous ? '이전 측정' : '다음 측정');
    final icon = PicIcon(
      distinctReading
          ? (previous ? sh.LucideIcons.skipBack : sh.LucideIcons.skipForward)
          : (previous
                ? sh.LucideIcons.chevronLeft
                : sh.LucideIcons.chevronRight),
      size: distinctReading ? 16 : 19,
      color: onTap == null ? const Color(0xff756b83) : _guideColor,
    );
    final control = SizedBox.square(
      dimension: 48,
      child: sh.GhostButton(
        key: ValueKey(previous ? 'vital-previous' : 'vital-next'),
        density: sh.ButtonDensity.compact,
        onPressed: onTap,
        disableTransition: MediaQuery.disableAnimationsOf(context),
        child: distinctReading
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xff302638),
                  border: Border.all(color: _chartEdge),
                  shape: BoxShape.circle,
                ),
                child: Padding(padding: const EdgeInsets.all(8), child: icon),
              )
            : icon,
      ),
    );
    return Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      excludeSemantics: true,
      onTap: onTap,
      child: distinctReading
          ? sh.Tooltip(
              tooltip: (_) => sh.TooltipContainer(child: Text(label)),
              child: control,
            )
          : control,
    );
  }
}

class _Plot {
  _Plot(
    this.history,
    this.metric,
    this.size,
    this.scaler,
    this.locale,
    this.highContrast,
  ) {
    final low = history.low, high = history.high;
    final step = metric == DataType.Oxygen
        ? (high - low > 18 ? 10 : 5)
        : (high - low > 60 ? 20 : 10);
    bottom = (low ~/ step) * step;
    top = ((high + step - 1) ~/ step) * step;
    if (metric == DataType.Oxygen || metric == DataType.Stress) {
      top = math.min(100, top + (top == high && top < 100 ? step : 0));
      bottom = math.max(0, bottom - (top - bottom < step * 2 ? step : 0));
    } else {
      if (bottom == low) bottom = math.max(0, bottom - step);
      if (top == high || top - bottom < step * 2) top += step;
    }
    if (top == bottom) bottom -= step;
    final widest = label(number.format(top));
    final gutter = widest.width + 9;
    rect = Rect.fromLTRB(
      6,
      widest.height / 2 + 6,
      math.max(8, size.width - gutter - 1),
      size.height - widest.height - 12,
    );
    widest.dispose();
  }

  final VitalHistory history;
  final DataType metric;
  final Size size;
  final TextScaler scaler;
  final String locale;
  final bool highContrast;
  late final NumberFormat number = NumberFormat.decimalPattern(locale);
  late final Rect rect;
  late int top, bottom;

  bool get day => history.window.range == ToggleRange.day;
  TextPainter label(String s) => TextPainter(
    text: TextSpan(text: s, style: _chartLabel.copyWith(fontSize: 12)),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();
  double x(double fraction) => rect.left + rect.width * fraction;
  double y(num value) =>
      rect.bottom - (value - bottom) / (top - bottom) * rect.height;
  Offset point(VitalMark m) => Offset(x(m.center(history.window)), y(m.low));

  int? pick(Offset p) {
    if (!rect.inflate(8).contains(p)) return null;
    final w = history.window;
    // A scrub follows time anywhere in the plot. Stay clear of the center of
    // any gap the painter deliberately left disconnected.
    var bestX = day
        ? rect.width *
              (vitalDayBridgeLimit.inSeconds / 2) /
              w.end.difference(w.start).inSeconds
        : 0.0;
    var bestY = double.infinity;
    int? nearest;
    for (var i = 0; i < history.marks.length; i++) {
      final m = history.marks[i];
      if (day) {
        final pos = point(m);
        final dx = (p.dx - pos.dx).abs();
        final dy = (p.dy - pos.dy).abs();
        if (dx < bestX || dx == bestX && dy < bestY) {
          bestX = dx;
          bestY = dy;
          nearest = i;
        }
      } else if (p.dx >= x(w.position(m.start)) &&
          p.dx <= x(w.position(m.end)) &&
          (p.dx < x(w.position(m.end)) || m.end == w.end)) {
        return i;
      }
    }
    return nearest;
  }
}

class _VitalPainter extends CustomPainter {
  const _VitalPainter(this.g, this.selected);

  final _Plot g;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final r = g.rect;
    final w = g.history.window;
    final color = _metricColor(g.metric);
    final ticks = <(double, String)>[];
    if (g.day) {
      final hour = NumberFormat('00', g.locale);
      final minutes = g.scaler.scale(12) >= 18 ? '' : ':${hour.format(0)}';
      for (final h in [0, 6, 12, 18, 24]) {
        final date = DateTime(w.start.year, w.start.month, w.start.day, h);
        ticks.add((w.position(date), '${hour.format(h)}$minutes'));
      }
    } else {
      final offsets = w.range == ToggleRange.week
          ? [0, 1, 2, 3, 4, 5, 6]
          : [0, w.days ~/ 3, 2 * w.days ~/ 3, w.days - 1];
      final date = w.range == ToggleRange.week
          ? DateFormat.E(g.locale)
          : DateFormat.Md(g.locale);
      for (final d in offsets) {
        ticks.add(((d + .5) / w.days, date.format(w.dateAt(d))));
      }
    }

    final grid = Paint()
      ..color = g.highContrast
          ? const Color(0xff8c7c98)
          : const Color(0xff514759)
      ..strokeWidth = 1;
    final mid = ((g.top + g.bottom) / 2).round();
    for (final v in {g.bottom, mid, g.top}) {
      final y = g.y(v);
      _dashed(canvas, Offset(r.left, y), Offset(r.right, y), grid);
      final t = g.label(g.number.format(v));
      t.paint(canvas, Offset(r.right + 7, y - t.height / 2));
      t.dispose();
    }
    if (g.day) {
      for (final (position, _) in ticks) {
        final x = g.x(position);
        _dashed(canvas, Offset(x, r.top), Offset(x, r.bottom), grid);
      }
    }

    if (g.day) {
      _paintDay(canvas, color);
    } else {
      _paintRanges(canvas, color);
    }
    _paintTimeLabels(canvas, ticks);
  }

  void _paintDay(Canvas canvas, Color color) {
    final marks = g.history.marks;
    final r = g.rect;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final wash = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: .42), color.withValues(alpha: .03)],
      ).createShader(r);

    for (final run in vitalDayLineRuns(marks)) {
      final first = g.point(run.first), last = g.point(run.last);
      final profile = Path()..moveTo(first.dx, first.dy);
      for (final mark in run.skip(1)) {
        final p = g.point(mark);
        profile.lineTo(p.dx, p.dy);
      }
      final area = Path.from(profile)
        ..lineTo(last.dx, r.bottom)
        ..lineTo(first.dx, r.bottom)
        ..close();
      canvas.drawPath(area, wash);
      canvas.drawPath(profile, line);
    }

    // Each dot, including isolated and coincident readings, is one real value.
    // The straight segments between them are never selectable as readings.
    final dot = Paint()..color = color;
    final edge = Paint()..color = _chartSurface;
    for (final mark in marks) {
      final point = g.point(mark);
      canvas.drawCircle(point, 2.25, edge);
      canvas.drawCircle(point, 1.5, dot);
    }

    if (selected case final i?) {
      final point = g.point(marks[i]);
      _paintGuide(canvas, point.dx);
      final selection = Paint()..color = _guideColor;
      canvas.drawCircle(point, 6.5, selection);
      canvas.drawCircle(point, 4.5, edge);
      canvas.drawCircle(point, 2.9, dot);
    }
  }

  void _paintRanges(Canvas canvas, Color color) {
    final w = g.history.window;
    final width = switch (w.range) {
      ToggleRange.week => 12.0,
      ToggleRange.month => 6.0,
      _ => 9.0,
    };
    for (var i = 0; i < g.history.marks.length; i++) {
      final m = g.history.marks[i];
      final x = g.x(m.center(w));
      final diameter = math.min(
        width,
        math.max(
          2.0,
          (g.x(w.position(m.end)) - g.x(w.position(m.start))) * .70,
        ),
      );
      if (selected == i) _paintGuide(canvas, x);
      final box = Rect.fromLTRB(
        x - diameter / 2,
        g.y(m.high) - diameter / 2,
        x + diameter / 2,
        g.y(m.low) + diameter / 2,
      );
      final opacity = selected == null || selected == i ? 1.0 : .65;
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, Radius.circular(diameter / 2)),
        Paint()..color = color.withValues(alpha: opacity),
      );
      if (selected == i) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(box.inflate(3), Radius.circular(diameter)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..color = _guideColor,
        );
      }
    }
  }

  void _paintGuide(Canvas canvas, double x) {
    _dashed(
      canvas,
      Offset(x, g.rect.top),
      Offset(x, g.rect.bottom),
      Paint()
        ..color = _guideColor
        ..strokeWidth = 1,
    );
  }

  void _paintTimeLabels(Canvas canvas, List<(double, String)> ticks) {
    double leftEdge(double x, double width) =>
        x.clamp(0.0, math.max(0.0, g.rect.right - width));

    final last = g.label(ticks.last.$2);
    final lastLeft = leftEdge(g.x(ticks.last.$1) - last.width / 2, last.width);
    double edge = -10;
    for (var i = 0; i < ticks.length; i++) {
      final t = g.label(ticks[i].$2);
      final left = leftEdge(g.x(ticks[i].$1) - t.width / 2, t.width);
      if (left >= edge + 4 &&
          (i == ticks.length - 1 || left + t.width + 5 <= lastLeft)) {
        t.paint(canvas, Offset(left, g.rect.bottom + 8));
        edge = left + t.width;
      }
      t.dispose();
    }
    last.dispose();
  }

  void _dashed(Canvas canvas, Offset start, Offset end, Paint pen) {
    final length = (end - start).distance;
    for (double offset = 0; offset < length; offset += 7) {
      canvas.drawLine(
        Offset.lerp(start, end, offset / length)!,
        Offset.lerp(start, end, math.min(offset + 3, length) / length)!,
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_VitalPainter old) =>
      old.g != g || old.selected != selected;
}
