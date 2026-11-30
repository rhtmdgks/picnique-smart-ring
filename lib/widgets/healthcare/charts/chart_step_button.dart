import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import '../../../l10n/picnique_locale.dart';
import '../../picnique_ui.dart';

const chartReadingStepGap = 12.0;

class ChartStepButton extends StatelessWidget {
  const ChartStepButton({
    super.key,
    required this.controlKey,
    required this.previous,
    required this.round,
    required this.label,
    required this.onTap,
  });

  final Key controlKey;
  final bool previous, round;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final translated = picniqueTr(context, label);
    final icon = PicIcon(
      round
          ? (previous ? sh.LucideIcons.skipBack : sh.LucideIcons.skipForward)
          : (previous
                ? sh.LucideIcons.chevronLeft
                : sh.LucideIcons.chevronRight),
      size: round ? 16 : 19,
      color: onTap == null ? const Color(0xff756b83) : const Color(0xffe5dcea),
    );
    final control = SizedBox.square(
      dimension: 48,
      child: sh.GhostButton(
        key: controlKey,
        density: sh.ButtonDensity.compact,
        onPressed: onTap,
        disableTransition: MediaQuery.disableAnimationsOf(context),
        child: round
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xff302638),
                  border: Border.all(color: const Color(0xff3d3448)),
                  shape: BoxShape.circle,
                ),
                child: Padding(padding: const EdgeInsets.all(8), child: icon),
              )
            : icon,
      ),
    );
    return Semantics(
      label: translated,
      button: true,
      enabled: onTap != null,
      excludeSemantics: true,
      onTap: onTap,
      child: round
          ? sh.Tooltip(
              tooltip: (_) => sh.TooltipContainer(child: Text(translated)),
              child: control,
            )
          : control,
    );
  }
}
