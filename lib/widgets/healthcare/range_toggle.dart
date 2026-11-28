import 'package:flutter/widgets.dart';
import '../picnique_ui.dart';
import '../../l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/range_toggle_button.dart';

class RangeToggle extends StatelessWidget {
  final ToggleRange selectedRange;
  final ValueChanged<ToggleRange> onChanged;

  const RangeToggle({
    super.key,
    required this.selectedRange,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: canvasColor,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Padding(
      padding: const EdgeInsets.all(3),
      child: LayoutBuilder(
        builder: (context, box) {
          const gap = 3.0;
          double maxWidth = 48;
          for (final r in ToggleRange.values) {
            final painter = TextPainter(
              text: TextSpan(
                text: picniqueTr(context, RangeToggleButton.label(r)),
                style: bodyStyle.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              textScaler: MediaQuery.textScalerOf(context),
              textDirection: Directionality.of(context),
            )..layout();
            final width = painter.width + 20;
            if (width > maxWidth) maxWidth = width;
            painter.dispose();
          }
          final cols = maxWidth * 4 + 3 * gap <= box.maxWidth
              ? 4
              : maxWidth * 2 + gap <= box.maxWidth
              ? 2
              : 1;
          final cell = (box.maxWidth - (cols - 1) * gap) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final r in ToggleRange.values)
                SizedBox(
                  width: cell,
                  child: RangeToggleButton(
                    range: r,
                    isSelected: selectedRange == r,
                    onTap: () => onChanged(r),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
