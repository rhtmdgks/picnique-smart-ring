import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;

import 'package:picnique_rosary_healthcare_smartring/core/enum/bar.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_chart_card.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/health_chart_empty.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/vital_history_chart.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/vital_date_picker.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));
Widget app(
  Widget child, {
  Locale locale = const Locale('ko'),
  double scale = 1,
}) => sh.ShadcnApp(
  theme: picniqueTheme,
  locale: locale,
  supportedLocales: const [Locale('en'), Locale('ko'), Locale('fr')],
  localizationsDelegates: [
    PicniqueStrings.delegate,
    GlobalWidgetsLocalizations.delegate,
  ],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: child,
);

void main() {
  setUpAll(initializeDateFormatting);
  final november29 = DateTime(2026, 11, 29);

  test(
    'civil-day offset preserves dates and local midnight across boundaries',
    () {
      expect(vitalDateOffset(DateTime(2025, 12, 31), 1), DateTime(2026));
      expect(vitalDateOffset(DateTime(2024, 3), -1), DateTime(2024, 2, 29));
      final spring = vitalDateOffset(DateTime(2026, 3, 8), 1);
      final fall = vitalDateOffset(DateTime(2026, 11, 1), 1);
      expect(spring, DateTime(2026, 3, 9));
      expect(fall, DateTime(2026, 11, 2));
      expect([spring.hour, fall.hour], [0, 0]);
    },
  );

  testWidgets('centered day, selectable tomorrow and month sheet return', (
    t,
  ) async {
    DateTime date = november29;
    await t.pumpWidget(
      app(
        StatefulBuilder(
          builder: (context, setState) => Center(
            child: SizedBox(
              width: 300,
              child: VitalDateNavigator(
                date: date,
                now: november29,
                onChanged: (value) => setState(() => date = value),
              ),
            ),
          ),
        ),
      ),
    );
    final row = t.getRect(keyed('vital-date-navigation'));
    final label = t.getRect(keyed('vital-date-centered-label'));
    expect((label.center.dx - row.center.dx).abs(), lessThan(1));
    expect(t.getSize(keyed('vital-date-previous-day')), const Size(48, 48));
    expect(t.getSize(keyed('vital-date-next-day')), const Size(48, 48));
    expect(
      find.descendant(
        of: keyed('vital-date-centered-label'),
        matching: find.byIcon(sh.LucideIcons.calendarDays),
      ),
      findsOneWidget,
    );
    await t.tap(keyed('vital-date-next-day'));
    await t.pumpAndSettle();
    expect(date, DateTime(2026, 11, 30));
    await t.tap(keyed('vital-date-previous-day'));
    await t.pumpAndSettle();
    expect(date, november29);
    await t.tap(keyed('vital-date-open-calendar'));
    await t.pumpAndSettle();
    expect(keyed('vital-calendar-sheet'), findsOneWidget);
    expect(keyed('vital-calendar-accessible-list'), findsNothing);
    await t.tap(keyed('vital-calendar-next-month'));
    await t.pumpAndSettle();
    expect(
      find.text(DateFormat.yMMMM('ko').format(DateTime(2026, 12))),
      findsOneWidget,
    );
    await t.tap(keyed('vital-calendar-day-2026-12-4'));
    await t.pumpAndSettle();
    expect(date, DateTime(2026, 12, 4));
    expect(keyed('vital-calendar-sheet'), findsNothing);
  });

  testWidgets(
    '320px French at 200% uses selected-day month list and localized controls',
    (t) async {
      await t.binding.setSurfaceSize(const Size(320, 690));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final semantics = t.ensureSemantics();
      try {
        DateTime date = november29;
        await t.pumpWidget(
          app(
            StatefulBuilder(
              builder: (context, setState) => Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: VitalDateNavigator(
                    date: date,
                    now: november29,
                    onChanged: (value) => setState(() => date = value),
                  ),
                ),
              ),
            ),
            locale: const Locale('fr'),
            scale: 2,
          ),
        );
        expect(find.bySemanticsLabel('Jour suivant'), findsOneWidget);
        expect(
          find.text(DateFormat.yMMMd('fr').format(november29)),
          findsOneWidget,
        );
        await t.tap(keyed('vital-date-open-calendar'));
        await t.pumpAndSettle();
        expect(find.text('Choisir une date'), findsOneWidget);
        expect(find.bySemanticsLabel('Mois suivant'), findsOneWidget);
        expect(keyed('vital-calendar-accessible-list'), findsOneWidget);
        expect(
          keyed('vital-calendar-day-2026-11-29').hitTestable(),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
        await t.ensureVisible(keyed('vital-calendar-day-2026-11-30'));
        await t.pumpAndSettle();
        await t.tap(keyed('vital-calendar-day-2026-11-30'));
        await t.pumpAndSettle();
        expect(date, DateTime(2026, 11, 30));
        expect(t.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );

  for (final metric in [DataType.HeartRate, DataType.Stress, DataType.Oxygen]) {
    testWidgets(
      '$metric graph changes query; tomorrow has no fabricated samples',
      (t) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        DbManager.I.setForTesting(db);
        addTearDown(() async {
          DbManager.I.setForTesting(null);
          await db.close();
        });
        final now = DateTime.now();
        final today = vitalDateOffset(now, 0);
        final yesterday = vitalDateOffset(today, -1);
        for (final (d, value) in [(yesterday, 77), (today, 84)]) {
          final atNine = DateTime(d.year, d.month, d.day, 9);
          await switch (metric) {
            DataType.HeartRate => db.insertHeartDetail(
              HeartDetailsCompanion.insert(date: atNine, bpm: value),
            ),
            DataType.Stress => db.insertStress(
              StressDetailsCompanion.insert(date: atNine, stress: value),
            ),
            DataType.Oxygen => db.insertSpO2(
              BloodOxygenDetailsCompanion.insert(date: atNine, spo2: value),
            ),
            _ => throw StateError('Not a vital metric'),
          };
        }
        await t.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => HealthDataRefreshNotifier(),
            child: app(
              Center(
                child: SizedBox(
                  width: 340,
                  child: SingleChildScrollView(
                    child: HealthChartCard(
                      unit: '%',
                      selectedRange: ToggleRange.day,
                      onChanged: (_) {},
                      barType: GraphType.dot,
                      intervalYFunc: (_, _) => 5,
                      dataType: metric,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        VitalHistoryChart chart() => t.widget(find.byType(VitalHistoryChart));
        expect(chart().history.window.start, today);
        expect(chart().history.high, 84);
        await t.tap(keyed('vital-date-next-day'));
        await t.pumpAndSettle();
        expect(chart().history.window.start, vitalDateOffset(today, 1));
        expect(chart().history.marks, isEmpty);
        expect(find.byType(HealthChartEmpty), findsOneWidget);
        await t.tap(keyed('vital-date-previous-day'));
        await t.pumpAndSettle();
        await t.tap(keyed('vital-date-previous-day'));
        await t.pumpAndSettle();
        expect(chart().history.window.start, yesterday);
        expect(chart().history.high, 77);
      },
    );
  }
}
