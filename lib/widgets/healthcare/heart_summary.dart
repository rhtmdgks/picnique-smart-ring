import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../../db/app_db.dart';
import '../../l10n/picnique_locale.dart';
import '../picnique_ui.dart';

class HeartSummary extends StatelessWidget {
  const HeartSummary({
    super.key,
    required this.value,
    required this.samples,
    required this.onPressed,
  });
  final int? value;
  final List<HeartDetail> samples;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final recent = samples.firstOrNull;
    final dated = recent != null && recent.bpm == value;
    final points = dated
        ? samples
              .takeWhile(
                (s) =>
                    recent.date.difference(s.date) <= const Duration(hours: 24),
              )
              .toList()
              .reversed
              .toList()
        : <HeartDetail>[];
    final chart =
        points.length >= 3 &&
        points.last.date.difference(points.first.date) >=
            const Duration(minutes: 5);
    final large = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final reading = value == null || value! <= 0
        ? LocalText('측정 데이터 없음', style: titleStyle.copyWith(color: plumInk))
        : Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: value.toString(),
                  style: TextStyle(
                    fontFamily: 'Paperlogy',
                    fontSize: large ? 42 : 56,
                    height: 1.12,
                    letterSpacing: -1.8,
                    fontWeight: FontWeight.w600,
                    color: plumInk,
                  ),
                ),
                TextSpan(
                  text: '  bpm',
                  style: detailStyle.copyWith(fontSize: 17, color: mutedPlum),
                ),
              ],
            ),
          );
    return PicPanel(
      color: porcelain,
      padding: EdgeInsets.zero,
      child: sh.GhostButton(
        density: sh.ButtonDensity.compact,
        onPressed: onPressed,
        disableTransition: MediaQuery.disableAnimationsOf(context),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const PicIcon(
                    sh.LucideIcons.heartPulse,
                    color: plum,
                    size: 21,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: LocalText(
                      '심박수',
                      style: rowStyle.copyWith(color: plumInk),
                    ),
                  ),
                  const PicIcon(
                    sh.LucideIcons.arrowUpRight,
                    size: 18,
                    color: mutedPlum,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (chart && !large)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(flex: 3, child: reading),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 44,
                        child: CustomPaint(painter: _HistorySparkline(points)),
                      ),
                    ),
                  ],
                )
              else
                reading,
              if (value != null && value! > 0) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    LocalText(
                      '최근 측정',
                      style: detailStyle.copyWith(color: mutedPlum),
                    ),
                    if (dated)
                      Text(
                        (recent.date.year == DateTime.now().year
                                ? DateFormat.MMMd(locale)
                                : DateFormat.yMMMd(locale))
                            .format(recent.date),
                        style: detailStyle.copyWith(color: mutedPlum),
                      ),
                    if (dated)
                      Text(
                        DateFormat.jm(locale).format(recent.date),
                        style: detailStyle.copyWith(color: mutedPlum),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HistorySparkline extends CustomPainter {
  const _HistorySparkline(this.points);
  final List<HeartDetail> points;
  @override
  void paint(Canvas canvas, Size size) {
    final low = points.map((s) => s.bpm).reduce(math.min);
    final high = points.map((s) => s.bpm).reduce(math.max);
    final span = points.last.date.difference(points.first.date).inMilliseconds;
    final range = math.max(16, high - low).toDouble();
    final mid = (high + low) / 2;
    final pen = Paint()
      ..color = plum
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Offset? previous;
    for (var i = 0; i < points.length; i++) {
      final s = points[i];
      final p = Offset(
        3 +
            (size.width - 6) *
                s.date.difference(points.first.date).inMilliseconds /
                span,
        size.height * .5 - (size.height - 10) * (s.bpm - mid) / range,
      );
      if (previous != null &&
          s.date.difference(points[i - 1].date) <= const Duration(hours: 2)) {
        canvas.drawLine(previous, p, pen);
      }
      canvas.drawCircle(
        p,
        i == points.length - 1 ? 3 : 1.7,
        Paint()..color = plum,
      );
      previous = p;
    }
  }

  @override
  bool shouldRepaint(_HistorySparkline oldDelegate) =>
      oldDelegate.points != points;
}
