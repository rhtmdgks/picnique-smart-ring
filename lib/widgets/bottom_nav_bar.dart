import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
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

  String _displayTitle(BuildContext context, String title) {
    final strings = PicniqueStrings.of(context);
    if (strings.code == 'fil' && title == '가톨릭') return 'Katoliko';
    return strings.translate(title);
  }

  Widget _tabs() => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final columnWidth =
          (box.maxWidth - (glass ? 8 : 32)) / tabItems.length - 10;
      var stacked = false;
      double? wrappedLabelHeight;
      for (final tab in tabItems) {
        final title = _displayTitle(context, tab.title);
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
            : glass
            ? _GlassTabTrack(
                index: index,
                onSelected: onTap,
                children: [
                  for (var i = 0; i < tabItems.length; i++)
                    _tab(
                      context,
                      i,
                      stacked: false,
                      labelHeight: wrappedLabelHeight,
                    ),
                ],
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
    final ownHighlight = selected && (!glass || stacked);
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
    final title = _displayTitle(context, tabItems[i].title);
    final label = Text(
      labelHeight != null && title == '헬스케어' ? '헬스\n케어' : title,
      semanticsLabel: picniqueTr(context, tabItems[i].title),
      textAlign: stacked ? TextAlign.start : TextAlign.center,
      style: _label.copyWith(
        fontWeight: selected && !glass
            ? FontWeight.w700
            : selected
            ? FontWeight.w600
            : FontWeight.w500,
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
            color: ownHighlight
                ? (glass ? const Color(0xb052475b) : const Color(0xff38303f))
                : null,
            border: glass && ownHighlight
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

// Keep the visual lens independent of page selection. Tap and semantics are
// still handled by the tab buttons; a gesture commits exactly once on release.
class _GlassTabTrack extends StatefulWidget {
  const _GlassTabTrack({
    required this.index,
    required this.onSelected,
    required this.children,
  });

  final int index;
  final ValueChanged<int> onSelected;
  final List<Widget> children;

  @override
  State<_GlassTabTrack> createState() => _GlassTabTrackState();
}

class _GlassTabTrackState extends State<_GlassTabTrack> {
  double? _finger;

  void _move(double x) => setState(() => _finger = x);

  void _cancel() {
    if (_finger != null) setState(() => _finger = null);
  }

  void _release(double width) {
    final finger = _finger;
    _cancel();
    if (finger == null || finger < 0 || finger >= width) return;
    final physical = (finger / (width / widget.children.length)).floor();
    final target = Directionality.of(context) == TextDirection.rtl
        ? widget.children.length - 1 - physical
        : physical;
    if (target != widget.index) widget.onSelected(target);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cell = box.maxWidth / widget.children.length;
      final finger = _finger;
      final rtl = Directionality.of(context) == TextDirection.rtl;
      final selected = rtl
          ? widget.children.length - 1 - widget.index
          : widget.index;
      final left = finger == null
          ? selected * cell
          : (finger - cell / 2).clamp(0.0, box.maxWidth - cell).toDouble();
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      final contrast = MediaQuery.highContrastOf(context);
      return GestureDetector(
        key: const ValueKey('ios-tab-track'),
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: (event) => _move(event.localPosition.dx),
        onHorizontalDragUpdate: (event) => _move(event.localPosition.dx),
        onHorizontalDragCancel: _cancel,
        onHorizontalDragEnd: (_) => _release(box.maxWidth),
        onLongPressStart: (event) => _move(event.localPosition.dx),
        onLongPressMoveUpdate: (event) => _move(event.localPosition.dx),
        onLongPressEnd: (event) {
          _finger = event.localPosition.dx;
          _release(box.maxWidth);
        },
        onLongPressCancel: _cancel,
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: reduceMotion || finger != null
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              left: left + 2,
              width: cell - 4,
              top: 2,
              bottom: 2,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: const ValueKey('ios-tab-selection-lens'),
                  decoration: BoxDecoration(
                    color: contrast
                        ? const Color(0xff645572)
                        : const Color(0xb052475b),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: contrast
                          ? const Color(0xffe8d8f5)
                          : const Color(0x60eee2f7),
                      width: .8,
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final child in widget.children) Expanded(child: child),
              ],
            ),
          ],
        ),
      );
    },
  );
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
