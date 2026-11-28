import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import '../core/data/tab_item.dart';
import '../l10n/picnique_locale.dart';
import 'picnique_ui.dart';

class BottomNavBar extends StatelessWidget {
  const BottomNavBar({
    super.key,
    required this.index,
    required this.onTap,
    this.glass = false,
  });
  final bool glass;
  final int index;
  final ValueChanged<int> onTap;

  static const _label = TextStyle(
    fontFamily: 'Paperlogy',
    fontSize: 14,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) => glass
      ? _IosTabGlass(child: _tabs())
      : DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xff211e25),
            border: Border(top: BorderSide(color: borderColor)),
          ),
          child: _tabs(),
        );

  Widget _tabs() => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final columnWidth =
          (box.maxWidth - (glass ? 8 : 32)) / tabItems.length - 10;
      var stacked = false;
      double? wrappedLabelHeight;
      for (final tab in tabItems) {
        final title = picniqueTr(context, tab.title);
        final measure = TextPainter(
          text: TextSpan(text: title, style: _label),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: 2,
        )..layout();
        if (measure.width > columnWidth) {
          measure.layout(maxWidth: columnWidth.clamp(1, double.infinity));
          // A two-line row leaves more reading room. Keep whole Latin words
          // together; the vertically arranged alternative has a wider label.
          final breaksWord = title.split(' ').any((word) {
            if (!RegExp(r'[A-Za-zÀ-ž]').hasMatch(word)) return false;
            final wordLayout = TextPainter(
              text: TextSpan(text: word, style: _label),
              textScaler: scaler,
              textDirection: Directionality.of(context),
            )..layout();
            final tooWide = wordLayout.width > columnWidth;
            wordLayout.dispose();
            return tooWide;
          });
          if (!glass || measure.didExceedMaxLines || breaksWord) {
            stacked = true;
          } else {
            wrappedLabelHeight = measure.height.ceilToDouble();
          }
        }
        measure.dispose();
        if (stacked) break;
      }
      return Padding(
        padding: glass
            ? const EdgeInsets.all(4)
            : const EdgeInsets.fromLTRB(16, 5, 16, 5),
        child: stacked
            ? ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.35,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (var i = 0; i < tabItems.length; i++)
                        _tab(context, i, stacked: true),
                    ],
                  ),
                ),
              )
            : Row(
                children: [
                  for (var i = 0; i < tabItems.length; i++)
                    Expanded(
                      child: _tab(
                        context,
                        i,
                        stacked: false,
                        labelHeight: wrappedLabelHeight,
                      ),
                    ),
                ],
              ),
      );
    },
  );

  Widget _tab(
    BuildContext context,
    int i, {
    required bool stacked,
    double? labelHeight,
  }) {
    final selected = i == index;
    final icon = PicIcon(
      const [
        sh.LucideIcons.bookOpen,
        sh.LucideIcons.heartPulse,
        sh.LucideIcons.slidersHorizontal,
      ][i],
      size: stacked ? 21 : 22,
      color: selected
          ? accentColor
          : glass
          ? inkColor
          : secondaryInk,
    );
    final title = picniqueTr(context, tabItems[i].title);
    final label = Text(
      labelHeight != null && title == '헬스케어' ? '헬스\n케어' : title,
      semanticsLabel: title,
      textAlign: stacked ? TextAlign.start : TextAlign.center,
      style: _label.copyWith(
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? accentColor : secondaryInk,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: sh.GhostButton(
        key: ValueKey('main-tab-$i'),
        disableTransition: MediaQuery.disableAnimationsOf(context),
        onPressed: () => onTap(i),
        density: sh.ButtonDensity.compact,
        child: Container(
          alignment: Alignment.center,
          margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          padding: EdgeInsets.symmetric(
            horizontal: stacked ? 14 : 3,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: selected
                ? (glass ? const Color(0xb052475b) : const Color(0xff38303f))
                : null,
            border: glass && selected
                ? Border.all(color: const Color(0x40eee2f7), width: .8)
                : null,
            borderRadius: BorderRadius.circular(glass ? 32 : 15),
          ),
          constraints: BoxConstraints(minHeight: stacked ? 48 : 58),
          child: stacked
              ? Row(
                  children: [
                    icon,
                    const SizedBox(width: 10),
                    Expanded(child: label),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    icon,
                    const SizedBox(height: 4),
                    if (labelHeight == null)
                      label
                    else
                      SizedBox(height: labelHeight, child: label),
                  ],
                ),
        ),
      ),
    );
  }
}

class _IosTabGlass extends StatefulWidget {
  const _IosTabGlass({required this.child});
  final Widget child;
  @override
  State<_IosTabGlass> createState() => _IosTabGlassState();
}

class _IosTabGlassState extends State<_IosTabGlass> {
  // Flutter exposes Increase Contrast and Reduce Motion via MediaQuery.
  // UIKit supplies the initial Reduce Transparency value and later changes.
  late final Stream<dynamic> _reduce = const EventChannel(
    'picnique/accessibility/transparency',
  ).receiveBroadcastStream();
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    left: false,
    right: false,
    minimum: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
      child: StreamBuilder<dynamic>(
        stream: _reduce,
        builder: (context, snap) {
          final opaque =
              snap.data != false ||
              snap.hasError ||
              MediaQuery.highContrastOf(context);
          final shape = BorderRadius.circular(34);
          final surface = DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: shape,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: opaque
                    ? const [Color(0xff302c35), Color(0xff242128)]
                    : const [
                        Color(0xa5595260),
                        Color(0xbc26232b),
                        Color(0xb639353f),
                      ],
                stops: opaque ? null : const [0, .55, 1],
              ),
              border: Border.all(
                color: opaque
                    ? const Color(0xff77717f)
                    : const Color(0x66e7dff0),
                width: 1,
              ),
            ),
            child: widget.child,
          );
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: shape,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x42000000),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: shape,
              child: opaque
                  ? KeyedSubtree(
                      key: const ValueKey('ios-opaque-tabs'),
                      child: surface,
                    )
                  : BackdropFilter(
                      key: const ValueKey('ios-glass-tabs'),
                      filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: surface,
                    ),
            ),
          );
        },
      ),
    ),
  );
}
