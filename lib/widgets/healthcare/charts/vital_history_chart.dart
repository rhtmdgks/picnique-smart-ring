import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../../../core/charts/vital_history.dart';
import '../../../core/enum/data_type.dart';
import '../../../core/enum/toggle_range.dart';
import '../../../l10n/picnique_locale.dart';
import '../../picnique_ui.dart';
import 'health_chart_empty.dart';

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
  int? selected;
  @override
  void didUpdateWidget(VitalHistoryChart old) {
    super.didUpdateWidget(old);
    if (old.history != widget.history) selected = null;
  }

  void select(int? next) {
    if (selected != next) setState(() => selected = next);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.history, w = data.window, marks = data.marks;
    if (marks.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: HealthChartEmpty(),
      );
    }
    final locale = Localizations.localeOf(context).toLanguageTag();
    final tr = PicniqueStrings.of(context).translate;
    final mark = selected == null ? null : marks[selected!];
    final lo = mark?.low ?? data.low, hi = mark?.high ?? data.high;
    final value = lo == hi ? '$lo' : '$lo–$hi';
    final fmt = DateFormat.MMMd(locale);
    String interval(DateTime a, DateTime end) {
      final b = DateTime(end.year, end.month, end.day - 1);
      return a == b ? fmt.format(a) : '${fmt.format(a)} – ${fmt.format(b)}';
    }

    String clock(DateTime date) => widget.metric == DataType.Stress
        ? DateFormat.Hm(locale).format(date)
        : DateFormat.jms(locale).format(date);
    final rangeLabel = interval(w.start, w.end);
    final description = mark == null
        ? tr(switch (w.range) {
            ToggleRange.day => '측정 범위',
            ToggleRange.week || ToggleRange.month => '일별 측정 범위',
            ToggleRange.halfYear => '주별 측정 범위',
          })
        : w.range == ToggleRange.day
        ? clock(mark.start)
        : interval(mark.start, mark.end);
    String spoken(VitalMark m) {
      final when = w.range == ToggleRange.day
          ? clock(m.start)
          : interval(m.start, m.end);
      final measurement = m.flat ? '${m.low}' : '${m.low}–${m.high}';
      return '$when, $measurement ${widget.unit}';
    }

    void move(int step) {
      select(
        ((selected ?? (step > 0 ? -1 : marks.length)) + step).clamp(
          0,
          marks.length - 1,
        ),
      );
    }

    final prev = selected != 0, next = selected != marks.length - 1;
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepButton(
          previous: true,
          distinctReading: w.range == ToggleRange.day,
          onTap: prev ? () => move(-1) : null,
        ),
        _StepButton(
          previous: false,
          distinctReading: w.range == ToggleRange.day,
          onTap: next ? () => move(1) : null,
        ),
      ],
    );
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(description, style: detailStyle),
        const SizedBox(height: 3),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: value,
                style: titleStyle.copyWith(
                  fontSize: 32,
                  height: 1.15,
                  letterSpacing: -.8,
                ),
              ),
              TextSpan(text: '  ${widget.unit}', style: detailStyle),
            ],
          ),
        ),
      ],
    );
    final large = MediaQuery.textScalerOf(context).scale(16) >= 24;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (large) ...[
          heading,
          Align(alignment: Alignment.centerRight, child: controls),
        ] else
          Row(
            children: [
              Expanded(child: heading),
              controls,
            ],
          ),
        const SizedBox(height: 12),
        if (widget.metric == DataType.Stress && w.range == ToggleRange.day)
          const LocalText('기록된 현지 시각', style: detailStyle),
        LayoutBuilder(
          builder: (context, box) {
            final geometry = _Plot(
              data,
              widget.metric,
              Size(box.maxWidth, large ? 222 : 185),
              MediaQuery.textScalerOf(context),
              locale,
            );
            return Semantics(
              label:
                  '${tr(widget.metric.displayName)}, $rangeLabel, ${tr('차트')}',
              value: '$description, $value ${widget.unit}',
              liveRegion: selected != null,
              increasedValue: next ? spoken(marks[(selected ?? -1) + 1]) : null,
              decreasedValue: prev
                  ? spoken(marks[(selected ?? marks.length) - 1])
                  : null,
              onIncrease: next ? () => move(1) : null,
              onDecrease: prev ? () => move(-1) : null,
              child: GestureDetector(
                key: const ValueKey('vital-plot'),
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                onTapUp: (e) => select(geometry.pick(e.localPosition)),
                onHorizontalDragStart: (e) =>
                    select(geometry.pick(e.localPosition)),
                onHorizontalDragUpdate: (e) =>
                    select(geometry.pick(e.localPosition)),
                child: SizedBox(
                  height: geometry.size.height,
                  child: CustomPaint(
                    painter: _VitalPainter(geometry, selected),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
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
          : (previous ? sh.LucideIcons.chevronLeft : sh.LucideIcons.chevronRight),
      size: distinctReading ? 16 : 19,
      color: onTap == null ? borderColor : distinctReading ? inkColor : accentColor,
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
                  color: canvasColor,
                  border: Border.all(color: borderColor),
                  shape: BoxShape.circle,
                ),
                child: Padding(padding: const EdgeInsets.all(7), child: icon),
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
  _Plot(this.history, this.metric, this.size, this.scaler, this.locale) {
    final low = history.low, high = history.high;
    final step = metric == DataType.Oxygen
        ? (high - low > 18 ? 10 : 5)
        : (high - low > 60 ? 20 : 10);
    bottom = (low ~/ step) * step;
    top = ((high + step - 1) ~/ step) * step;
    if (metric == DataType.Oxygen) {
      top = math.min(100, top + (top == high && top < 100 ? step : 0));
      bottom = math.max(0, bottom - (top - bottom < step * 2 ? step : 0));
    } else {
      if (bottom == low) bottom = math.max(0, bottom - step);
      if (top == high || top - bottom < step * 2) top += step;
    }
    if (top == bottom) bottom -= step;
    final widest = label('$top');
    final gutter = widest.width + 11, axisHeight = widest.height + 11;
    widest.dispose();
    rect = Rect.fromLTRB(
      7,
      10,
      math.max(8, size.width - gutter - 2),
      size.height - axisHeight - 3,
    );
  }
  final VitalHistory history;
  final DataType metric;
  final Size size;
  final TextScaler scaler;
  final String locale;
  late final Rect rect;
  late int top, bottom;
  TextPainter label(String s) => TextPainter(
    text: TextSpan(
      text: s,
      style: detailStyle.copyWith(fontSize: 12.5, height: 1.15),
    ),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();
  double x(double fraction) => rect.left + rect.width * fraction;
  double y(num value) =>
      rect.bottom - (value - bottom) / (top - bottom) * rect.height;
  int? pick(Offset p) {
    if (!rect.inflate(8).contains(p)) return null;
    final w = history.window;
    double best = 26;
    int? nearest;
    for (var i = 0; i < history.marks.length; i++) {
      final m = history.marks[i];
      if (w.range != ToggleRange.day) {
        if (p.dx >= x(w.position(m.start)) && p.dx < x(w.position(m.end))) {
          return i;
        }
      } else {
        final distance = (p - Offset(x(m.center(w)), y(m.low))).distance;
        if (distance <= best) {
          best = distance;
          nearest = i;
        }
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
    final r = g.rect, w = g.history.window;
    final pen = Paint()
      ..color = borderColor.withValues(alpha: .7)
      ..strokeWidth = 1;
    final mid = ((g.top + g.bottom) / 2).round();
    for (final v in {g.bottom, mid, g.top}) {
      final y = g.y(v);
      canvas.drawLine(Offset(r.left, y), Offset(r.right, y), pen);
      final t = g.label('$v');
      t.paint(canvas, Offset(r.right + 8, y - t.height / 2));
      t.dispose();
    }
    final marks = g.history.marks;
    if (selected != null) {
      final x = g.x(marks[selected!].center(w));
      canvas.drawLine(
        Offset(x, r.top),
        Offset(x, r.bottom),
        Paint()
          ..color = accentColor.withValues(alpha: .42)
          ..strokeWidth = 1,
      );
    }
    for (var i = 0; i < marks.length; i++) {
      final m = marks[i],
          x = g.x(m.center(w)),
          yHigh = g.y(m.high),
          yLow = g.y(m.low);
      final width = switch (w.range) {
        ToggleRange.day => 6.5,
        ToggleRange.week => 12.0,
        ToggleRange.month => 5.5,
        ToggleRange.halfYear => 9.0,
      };
      final diameter = math.min(
        width,
        w.range == ToggleRange.day
            ? width
            : math.max(
                2.0,
                (g.x(w.position(m.end)) - g.x(w.position(m.start))) * .70,
              ),
      );
      final color = switch (g.metric) {
        DataType.Oxygen => const Color(0xffa2ccc8),
        DataType.Stress => const Color(0xffdfbbb0),
        _ => const Color(0xffd1afe8),
      };
      final opacity = selected == null || selected == i ? 1.0 : .65;
      final fill = Paint()..color = color.withValues(alpha: opacity);
      if (m.flat) {
        canvas.drawCircle(Offset(x, yLow), diameter / 2, fill);
      } else {
        final shape = Rect.fromLTRB(
          x - diameter / 2,
          yHigh - diameter / 2,
          x + diameter / 2,
          yLow + diameter / 2,
        );
        fill.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: opacity * .8),
          ],
        ).createShader(shape);
        canvas.drawRRect(
          RRect.fromRectAndRadius(shape, Radius.circular(diameter / 2)),
          fill,
        );
      }
      if (i == selected) {
        final box = Rect.fromLTRB(
          x - diameter / 2 - 3,
          yHigh - diameter / 2 - 3,
          x + diameter / 2 + 3,
          yLow + diameter / 2 + 3,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, Radius.circular(diameter)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..color = inkColor,
        );
      }
    }
    final ticks = <(double, String)>[];
    if (w.range == ToggleRange.day) {
      for (final h in [0, 6, 12, 18, 24]) {
        final d = DateTime(w.start.year, w.start.month, w.start.day, h);
        ticks.add((w.position(d), "${h.toString().padLeft(2, '0')}:00"));
      }
    } else {
      final offsets = w.range == ToggleRange.week
          ? [0, 1, 2, 3, 4, 5, 6]
          : [0, w.days ~/ 3, 2 * w.days ~/ 3, w.days - 1];
      for (final d in offsets) {
        final date = w.dateAt(d);
        ticks.add((
          (d + .5) / w.days,
          w.range == ToggleRange.week
              ? DateFormat.E(g.locale).format(date)
              : DateFormat.Md(g.locale).format(date),
        ));
      }
    }
    final last = g.label(ticks.last.$2);
    final lastLeft = (g.x(ticks.last.$1) - last.width / 2).clamp(
      0.0,
      math.max(0.0, r.right - last.width),
    );
    double edge = -10;
    for (var i = 0; i < ticks.length; i++) {
      final t = g.label(ticks[i].$2);
      final left = (g.x(ticks[i].$1) - t.width / 2).clamp(
        0.0,
        math.max(0.0, r.right - t.width),
      );
      if (left >= edge + 4 &&
          (i == ticks.length - 1 || left + t.width + 5 <= lastLeft)) {
        t.paint(canvas, Offset(left.toDouble(), r.bottom + 9));
        edge = left + t.width;
      }
      t.dispose();
    }
    last.dispose();
  }

  @override
  bool shouldRepaint(_VitalPainter old) =>
      old.g != g || old.selected != selected;
}
