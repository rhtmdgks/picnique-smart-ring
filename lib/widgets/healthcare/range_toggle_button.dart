import '../picnique_ui.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../../l10n/picnique_locale.dart';
import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';

class RangeToggleButton extends StatelessWidget {
  final ToggleRange range;
  final bool isSelected;
  final VoidCallback onTap;

  const RangeToggleButton({
    super.key,
    required this.range,
    required this.isSelected,
    required this.onTap,
  });

  static String label(ToggleRange range) => switch (range) {
    ToggleRange.day => "1일",
    ToggleRange.week => "1주",
    ToggleRange.month => "1개월",
    ToggleRange.halfYear => "3개월",
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isSelected,
      child: sh.GhostButton(
        onPressed: onTap,
        density: sh.ButtonDensity.compact,
        disableTransition: MediaQuery.disableAnimationsOf(context),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 50),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? accentColor : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: LocalText(
            label(range),
            textAlign: TextAlign.center,
            style: bodyStyle.copyWith(
              fontSize: 15,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? plumInk : secondaryInk,
            ),
          ),
        ),
      ),
    );
  }
}
