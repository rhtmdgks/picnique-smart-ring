import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:picnique_rosary_healthcare_smartring/core/charts/vital_history.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/vital_history_chart.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';

void main() {
  testWidgets('sample skips differ from day navigation and remain 48px', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 960);
    addTearDown(t.view.reset);
    final date = DateTime(2026, 11, 29);
    Future<void> pump(ToggleRange range, {double scale = 1}) => t.pumpWidget(
      sh.ShadcnApp(
        theme: picniqueTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Center(
          child: SizedBox(
            width: 320,
            child: VitalHistoryChart(
              history: VitalHistory(VitalWindow(range, date), [
                VitalMark(date, date, 72, 72, 1),
                VitalMark(
                  date.add(const Duration(hours: 1)),
                  date.add(const Duration(hours: 1)),
                  84,
                  84,
                  1,
                ),
              ], total: 156),
              metric: DataType.HeartRate,
              unit: 'bpm',
            ),
          ),
        ),
      ),
    );
    final next = find.byKey(const ValueKey('vital-next'));
    final prev = find.byKey(const ValueKey('vital-previous'));
    final semantics = t.ensureSemantics();
    try {
      await pump(ToggleRange.day);
      expect(t.getSize(next), const Size(48, 48));
      expect(t.getSize(prev), const Size(48, 48));
      expect(t.getRect(next).left - t.getRect(prev).right, 12);
      expect(find.byIcon(sh.LucideIcons.skipBack), findsOneWidget);
      expect(find.byIcon(sh.LucideIcons.skipForward), findsOneWidget);
      expect(find.bySemanticsLabel('다음 측정'), findsOneWidget);
      expect(find.byType(sh.Tooltip), findsNWidgets(2));
      await t.tap(prev);
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('vital-value')),
          matching: find.textContaining('72', findRichText: true),
          matchRoot: true,
        ),
        findsOneWidget,
      );

      await pump(ToggleRange.day, scale: 2);
      expect(t.getSize(next), const Size(48, 48));
      expect(t.getSize(prev), const Size(48, 48));
      expect(t.getRect(next).left - t.getRect(prev).right, 12);
      expect(t.takeException(), isNull);

      await pump(ToggleRange.week);
      expect(find.byIcon(sh.LucideIcons.skipForward), findsNothing);
      expect(find.byIcon(sh.LucideIcons.chevronRight), findsOneWidget);
      expect(t.getRect(next).left - t.getRect(prev).right, 0);
    } finally {
      semantics.dispose();
    }
  });
}
