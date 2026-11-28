import 'package:flutter/material.dart' as m;
import 'package:flutter/widgets.dart';

import 'picnique_ui.dart';

/// Supplies theme and messages for the QRing fallback and selectable legal Markdown.
class LegacyMaterialScope extends StatelessWidget {
  const LegacyMaterialScope({super.key, required this.child});
  final Widget child;
  static final _theme = m.ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Paperlogy',
    scaffoldBackgroundColor: canvasColor,
    colorScheme: m.ColorScheme.fromSeed(
      seedColor: accentColor,
      brightness: Brightness.dark,
    ),
  );
  @override
  Widget build(BuildContext context) => m.Theme(
    data: _theme,
    child: m.ScaffoldMessenger(child: child),
  );
}
