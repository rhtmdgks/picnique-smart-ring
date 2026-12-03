import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import '../../core/enum/data_type.dart';
import '../../l10n/picnique_locale.dart';
import '../picnique_ui.dart';

class ActiveMeasurementPanel extends StatelessWidget {
  const ActiveMeasurementPanel({
    super.key,
    required this.metric,
    required this.receivedValue,
    this.waitingForHistory = false,
    this.waitingForLink = false,
  });

  final DataType metric;
  final int? receivedValue;
  final bool waitingForHistory;
  final bool waitingForLink;

  @override
  Widget build(BuildContext context) {
    final (name, icon, unit) = switch (metric) {
      DataType.HeartRate => ('심박수', sh.LucideIcons.heartPulse, 'bpm'),
      DataType.Oxygen => ('혈중산소포화도', sh.LucideIcons.droplets, '%'),
      DataType.Stress => ('스트레스', sh.LucideIcons.activity, '점'),
      _ => (metric.displayName, sh.LucideIcons.activity, ''),
    };
    final status = waitingForHistory
        ? '동기화 대기 중'
        : waitingForLink
        ? '측정 준비 중'
        : '측정 중…';
    final quiet = detailStyle.copyWith(color: mutedPlum);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final largeType = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final indicator = ExcludeSemantics(
      child: SizedBox.square(
        dimension: 52,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (reduceMotion)
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: plum, width: 2),
                ),
              )
            else
              const sh.ComponentTheme(
                data: sh.CircularProgressIndicatorTheme(
                  size: 52,
                  color: plum,
                  backgroundColor: Color(0xffc8b7d4),
                  strokeWidth: 3,
                ),
                child: sh.CircularProgressIndicator(
                  key: ValueKey('measurement-indeterminate'),
                ),
              ),
            PicIcon(icon, color: plumInk, size: 21),
          ],
        ),
      ),
    );
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        LocalText(name, style: rowStyle.copyWith(color: plumInk)),
        const SizedBox(height: 3),
        LocalText(
          status,
          style: titleStyle.copyWith(
            fontSize: largeType ? 22 : 27,
            height: 1.2,
            color: plumInk,
          ),
        ),
      ],
    );
    return PicPanel(
      color: porcelain,
      padding: EdgeInsets.all(largeType ? 18 : 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            excludeSemantics: true,
            label:
                '${picniqueTr(context, name)}, ${picniqueTr(context, status)}',
            child: LayoutBuilder(
              builder: (context, bounds) => bounds.maxWidth < 216 || largeType
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [indicator, const SizedBox(height: 12), title],
                    )
                  : Row(
                      children: [
                        indicator,
                        const SizedBox(width: 14),
                        Expanded(child: title),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 14),
          LocalText(
            waitingForHistory
                ? '동기화가 끝나면 자동으로 측정해요.'
                : waitingForLink
                ? '링이 준비되면 측정을 시작해요.'
                : '측정이 끝날 때까지 손가락을 가만히 두세요.',
            style: quiet,
          ),
          if (receivedValue case final value?) ...[
            const SizedBox(height: 16),
            Semantics(
              key: const ValueKey('manual-provisional-reading'),
              liveRegion: true,
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  LocalText('측정 중 받은 값', style: quiet),
                  Text(
                    '$value ${picniqueTr(context, unit)}'.trimRight(),
                    style: rowStyle.copyWith(color: plumInk),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
