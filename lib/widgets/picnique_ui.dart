import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import '../l10n/picnique_locale.dart';

const canvasColor = Color(0xff19171c);
const panelColor = Color(0xff27242b);
const accentColor = Color(0xffd7c5f4);
const inkColor = Color(0xfff7f4f6);
const secondaryInk = Color(0xffbeb8c4);
const borderColor = Color(0xff403b44);
const pageInsets = EdgeInsets.fromLTRB(24, 6, 24, 32);
const bodyStyle = TextStyle(
  fontFamily: 'Paperlogy',
  fontFamilyFallback: ['Picnique Noto Sans'],
  fontSize: 17,
  height: 1.45,
);
const titleStyle = TextStyle(
  fontFamily: 'Paperlogy',
  fontFamilyFallback: ['Picnique Noto Sans'],
  fontSize: 20,
  height: 1.3,
  fontWeight: FontWeight.w600,
  color: inkColor,
);
const detailStyle = TextStyle(
  fontFamily: 'Paperlogy',
  fontFamilyFallback: ['Picnique Noto Sans'],
  fontSize: 15,
  height: 1.45,
  color: secondaryInk,
);

final picniqueTheme = sh.ThemeData(
  colorScheme: sh.ColorSchemes.darkZinc.copyWith(
    background: () => canvasColor,
    foreground: () => inkColor,
    primary: () => accentColor,
    primaryForeground: () => const Color(0xff271638),
    card: () => panelColor,
    cardForeground: () => inkColor,
    popover: () => panelColor,
    popoverForeground: () => inkColor,
    secondary: () => panelColor,
    muted: () => panelColor,
    mutedForeground: () => secondaryInk,
    accent: () => const Color(0xff41314f),
    accentForeground: () => inkColor,
    border: () => borderColor,
    input: () => borderColor,
    ring: () => accentColor,
  ),
  typography: const sh.Typography.geist().copyWith(
    sans: () => bodyStyle,
    base: () => bodyStyle,
  ),
  radius: 0.8,
  enableFeedback: false,
);

const porcelain = Color(0xffebe5f1);
const plumInk = Color(0xff30233d);
const mutedPlum = Color(0xff65586e);
const plum = Color(0xff775595);
const rowStyle = TextStyle(
  fontFamily: 'Paperlogy',
  fontFamilyFallback: ['Picnique Noto Sans'],
  fontSize: 17,
  height: 1.35,
  fontWeight: FontWeight.w600,
  color: inkColor,
);

double opticalSize(BuildContext context, double size) {
  final scaled = MediaQuery.textScalerOf(context).scale(size);
  return scaled.clamp(size, size * 1.42).toDouble();
}

class PicIcon extends StatelessWidget {
  const PicIcon(
    this.icon, {
    super.key,
    this.size = 22,
    this.color = accentColor,
  });
  final IconData icon;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Icon(
      icon,
      size: opticalSize(context, size),
      color: color,
      applyTextScaling: false,
    ),
  );
}

// A floating shadcn footer publishes its measured extent in the body padding.
// Include it inside the scroll extent, so the final control clears the tabs.
EdgeInsets mainTabInsets(BuildContext context) {
  final mq = MediaQuery.of(context);
  final footer = (mq.padding.bottom - mq.viewPadding.bottom).clamp(
    0.0,
    double.infinity,
  );
  return pageInsets.copyWith(bottom: pageInsets.bottom + footer);
}

class PicPage extends StatelessWidget {
  const PicPage({
    super.key,
    required this.header,
    required this.body,
    this.footer,
    this.floatingFooter = false,
  });
  final Widget header, body;
  final Widget? footer;
  final bool floatingFooter;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: canvasColor,
    child: SafeArea(
      bottom: !floatingFooter,
      child: sh.Scaffold(
        headers: [header],
        footers: [?footer],
        floatingFooter: floatingFooter,
        // Keep the measured overlay in the body's MediaQuery. The tab roots have no text input.
        resizeToAvoidBottomInset: floatingFooter ? false : null,
        child: body,
      ),
    ),
  );
}

class PicPanel extends StatelessWidget {
  const PicPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.color = panelColor,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  @override
  Widget build(BuildContext context) => sh.Card(
    theme: sh.CardTheme(
      filled: true,
      fillColor: color,
      padding: padding,
      borderRadius: BorderRadius.circular(22),
      borderColor: const Color(0x00000000),
      borderWidth: 0,
      duration: Duration.zero,
    ),
    child: child,
  );
}

class PicAction extends StatelessWidget {
  const PicAction(
    this.label, {
    super.key,
    required this.onPressed,
    this.primary = false,
    this.quiet = false,
    this.icon,
    this.centerContent = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool primary, quiet, centerContent;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onPressed != null,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52, minWidth: 52),
      child: sh.Button(
        style: primary
            ? const sh.ButtonStyle.primary()
            : quiet
            ? const sh.ButtonStyle.ghost()
            : const sh.ButtonStyle.secondary(),
        alignment: centerContent ? Alignment.center : null,
        disableTransition: MediaQuery.disableAnimationsOf(context),
        onPressed: onPressed,
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            if (icon != null)
              PicIcon(icon!, size: 18, color: primary ? plumInk : accentColor),
            LocalText(
              label,
              textAlign: TextAlign.center,
              style: bodyStyle.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                height: centerContent ? 1.2 : null,
                leadingDistribution: centerContent
                    ? TextLeadingDistribution.even
                    : null,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class PicRow extends StatelessWidget {
  const PicRow(
    this.title, {
    super.key,
    this.subtitle,
    this.icon,
    this.trailing,
    required this.onPressed,
    this.selected,
    this.toggled,
    this.leading,
    this.inset = 16,
  });
  final String title;
  final double inset;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing, leading;
  final VoidCallback? onPressed;
  final bool? selected, toggled;
  @override
  Widget build(BuildContext context) => Semantics(
    button: toggled == null,
    enabled: onPressed != null,
    selected: selected,
    toggled: toggled,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: sh.GhostButton(
        density: sh.ButtonDensity.compact,
        disableTransition: MediaQuery.disableAnimationsOf(context),
        onPressed: onPressed,
        child: Opacity(
          opacity: onPressed == null ? 0.52 : 1,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: inset, vertical: 16),
            child: Row(
              children: [
                if (icon != null || leading != null) ...[
                  leading ?? PicIcon(icon!),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LocalText(title, style: rowStyle),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        LocalText(subtitle!, style: detailStyle),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                trailing ??
                    const PicIcon(
                      sh.LucideIcons.chevronRight,
                      size: 17,
                      color: secondaryInk,
                    ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class PicHeading extends StatelessWidget {
  const PicHeading(
    this.title, {
    super.key,
    this.back = true,
    this.action,
    this.titleWeight = FontWeight.w700,
  });
  final String title;
  final bool back;
  final Widget? action;
  final FontWeight titleWeight;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      back ? 12 : 24,
      back ? 12 : 28,
      24,
      back ? 12 : 18,
    ),
    child: Row(
      children: [
        if (back) ...[
          Semantics(
            button: true,
            label: picniqueTr(context, '뒤로'),
            child: SizedBox(
              width: 50,
              height: 50,
              child: sh.GhostButton(
                onPressed: () => Navigator.of(context).maybePop(),
                density: sh.ButtonDensity.compact,
                child: const PicIcon(
                  sh.LucideIcons.chevronLeft,
                  size: 25,
                  color: inkColor,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
        Expanded(
          child: Semantics(
            header: true,
            child: LocalText(
              title,
              style: titleStyle.copyWith(
                fontSize: back ? 21 : 32,
                letterSpacing: back ? -0.45 : -1.0,
                fontWeight: titleWeight,
              ),
            ),
          ),
        ),
        ?action,
      ],
    ),
  );
}

void picMessage(BuildContext context, String message) {
  showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: picniqueTr(context, '닫기'),
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 140),
    pageBuilder: (ctx, _, _) => SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: PicPanel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: LocalText(message, style: bodyStyle),
                ),
                const SizedBox(height: 16),
                PicAction(
                  '닫기',
                  primary: true,
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class PicToggleRow extends StatelessWidget {
  const PicToggleRow(
    this.title, {
    super.key,
    required this.value,
    this.inset = 16,
    this.subtitle,
    this.icon,
    required this.onChanged,
  });
  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool value;
  final double inset;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => PicRow(
    title,
    inset: inset,
    icon: icon,
    subtitle: subtitle,
    toggled: value,
    onPressed: onChanged == null ? null : () => onChanged!(!value),
    trailing: ExcludeFocus(
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: sh.Switch(
            value: value,
            enabled: onChanged != null,
            onChanged: onChanged,
          ),
        ),
      ),
    ),
  );
}

class PicRoute<T> extends sh.ShadcnPageRoute<T> {
  PicRoute({required super.builder, super.settings});
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => MediaQuery.disableAnimationsOf(context)
      ? child
      : super.buildTransitions(context, animation, secondaryAnimation, child);
}

class PicBusy extends StatelessWidget {
  const PicBusy({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: picniqueTr(context, '대기 중'),
    liveRegion: true,
    child: MediaQuery.disableAnimationsOf(context)
        ? const Icon(sh.LucideIcons.hourglass, size: 18, color: accentColor)
        : const sh.CircularProgressIndicator(),
  );
}
