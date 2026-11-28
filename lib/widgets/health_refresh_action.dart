import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import 'picnique_ui.dart';
import '../l10n/picnique_locale.dart';

/// The same visible and accessible button for tap and pull-triggered progress.
class HealthRefreshAction extends StatefulWidget {
  const HealthRefreshAction({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  State<HealthRefreshAction> createState() => _HealthRefreshActionState();
}

class _HealthRefreshActionState extends State<HealthRefreshAction>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );

  bool _pressed = false;
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    _syncRotation();
  }

  @override
  void didUpdateWidget(HealthRefreshAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onPressed == null) _pressed = false;
    _syncRotation();
  }

  void _syncRotation() {
    if (widget.busy && !_reduce) {
      if (!_rotation.isAnimating) _rotation.repeat();
    } else if (_rotation.isAnimating || _rotation.value != 0) {
      _rotation.reset();
    }
  }

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  void dispose() {
    _rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    liveRegion: widget.busy,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: widget.onPressed == null ? null : (_) => _press(true),
      onPointerUp: (_) => _press(false),
      onPointerCancel: (_) => _press(false),
      child: AnimatedScale(
        key: const ValueKey('refresh-press-feedback'),
        // Keep the touch target at 52px; scale only the visual button.
        scale: _pressed && !_reduce ? .92 : 1,
        duration: _reduce ? Duration.zero : const Duration(milliseconds: 85),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52, minWidth: 52),
          child: sh.Button(
            style: const sh.ButtonStyle.ghost(),
            disableTransition: _reduce,
            onPressed: widget.onPressed,
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                RotationTransition(
                  key: const ValueKey('refresh-spinner'),
                  turns: _rotation,
                  child: const PicIcon(sh.LucideIcons.refreshCw, size: 18),
                ),
                LocalText(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: bodyStyle.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
