import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:picnique_rosary_healthcare_smartring/core/charts/vital_history.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/charts/vital_history_chart.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';

void main() {
  late AppDatabase db;
  final day = DateTime(2026, 1, 4);
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());
  Future<void> hr(DateTime t, int bpm) =>
      db.insertHeartDetail(HeartDetailsCompanion.insert(date: t, bpm: bpm));
  Future<VitalHistory> series(ToggleRange range) =>
      VitalHistory.load(db, DataType.HeartRate, VitalWindow(range, day));
  test(
    'day preserves irregular times, coincident measurements and midnight exclusion',
    () async {
      final t = DateTime(2026, 1, 4, 10, 7, 19),
          u = DateTime(2026, 1, 4, 10, 7, 41);
      await hr(u, 76);
      await hr(t, 60);
      await hr(t, 85);
      await hr(day, 0);
      await hr(DateTime(2026, 1, 5), 99);
      final h = await series(ToggleRange.day);
      expect(h.marks.map((m) => m.start), [t, t, u]);
      expect(h.marks.map((m) => m.low), [60, 85, 76]);
      expect(h.count, 3);
      expect(h.average, 74);
      expect(
        h.marks.last.center(h.window),
        greaterThan(h.marks.first.center(h.window)),
      );
    },
  );
  test(
    'week and month show true observed daily extrema; single, flat and missing days survive across New Year',
    () async {
      await hr(DateTime(2025, 12, 31, 8), 72);
      await hr(DateTime(2025, 12, 31, 17), 91);
      await hr(DateTime(2026, 1, 2, 6), 65);
      await hr(DateTime(2026, 1, 2, 10), 65);
      await hr(day, 71);
      await hr(DateTime(2025, 12, 10), 99);
      for (final range in [ToggleRange.week, ToggleRange.month]) {
        final h = await series(range);
        final last = h.marks.reversed.take(3).toList().reversed;
        expect(last.map((m) => (m.low, m.high, m.count)), [
          (72, 91, 2),
          (65, 65, 2),
          (71, 71, 1),
        ]);
        expect(h.marks.any((m) => m.start == DateTime(2026, 1, 1)), false);
        expect(h.high, range == ToggleRange.week ? 91 : 99);
        expect(h.average, range == ToggleRange.week ? 73 : 77);
      }
    },
  );
  test(
    'three calendar months use clipped Monday weeks and ignore invalid oxygen readings',
    () async {
      final w = VitalWindow(ToggleRange.halfYear, DateTime(2026, 1, 14));
      for (final (t, v) in [
        (DateTime(2025, 10, 31), 84),
        (DateTime(2025, 11, 1), 92),
        (DateTime(2025, 11, 2), 99),
        (DateTime(2026, 1, 12), 89),
        (DateTime(2026, 1, 14), 101),
        (DateTime(2026, 1, 15), 90),
      ]) {
        await db.insertSpO2(
          BloodOxygenDetailsCompanion.insert(date: t, spo2: v),
        );
      }
      final h = await VitalHistory.load(db, DataType.Oxygen, w);
      expect(h.marks.map((m) => (m.start, m.end, m.low, m.high)), [
        (DateTime(2025, 11, 1), DateTime(2025, 11, 3), 92, 99),
        (DateTime(2026, 1, 12), DateTime(2026, 1, 15), 89, 89),
      ]);
    },
  );
  test(
    'day runs stop at gaps and coincident times without dropping records',
    () {
      final readings = <VitalMark>[
        for (final (minutes, value) in [
          (0, 74),
          (90, 58),
          (181, 62),
          (241, 64),
          (241, 71),
          (255, 82),
          (285, 76),
          (600, 64),
        ])
          VitalMark(
            day.add(Duration(minutes: minutes)),
            day.add(Duration(minutes: minutes)),
            value,
            value,
            1,
          ),
      ];
      expect(
        vitalDayLineRuns(readings).map((run) => run.map((m) => m.low).toList()),
        [
          [74, 58],
          [82, 76],
        ],
      );
      expect(readings, hasLength(8));
    },
  );
  test('future-dated rows stay out of day and aggregate summaries', () async {
    final now = DateTime.now();
    final future = DateTime(now.year, now.month, now.day + 1, 12);
    final observed = DateTime(now.year, now.month, now.day - 1, 12);
    await hr(future, 205);
    await hr(observed, 71);
    final day = await VitalHistory.load(
      db,
      DataType.HeartRate,
      VitalWindow(ToggleRange.day, future),
    );
    final week = await VitalHistory.load(
      db,
      DataType.HeartRate,
      VitalWindow(ToggleRange.week, future),
    );
    expect(day.marks, isEmpty);
    expect(week.marks, hasLength(1));
    expect(week.high, 71);
    expect(week.average, 71);
  });
  testWidgets(
    'touch selects the actual bucket, gaps clear it and step controls visit only recorded entries',
    (t) async {
      final w = VitalWindow(ToggleRange.week, day);
      final data = VitalHistory(w, [
        VitalMark(w.dateAt(0), w.dateAt(1), 50, 82, 3),
        VitalMark(w.dateAt(6), w.end, 64, 64, 1),
      ], total: 258);
      await t.pumpWidget(
        sh.ShadcnApp(
          theme: picniqueTheme,
          home: Center(
            child: SizedBox(
              width: 320,
              child: VitalHistoryChart(
                history: data,
                metric: DataType.HeartRate,
                unit: 'bpm',
              ),
            ),
          ),
        ),
      );
      final plot = t.getRect(find.byKey(const ValueKey('vital-plot')));
      Future<void> touch(double x) async {
        await t.tapAt(Offset(plot.left + x, plot.center.dy));
        await t.pumpAndSettle();
      }

      await touch(24);
      expect(find.textContaining('50–82', findRichText: true), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('vital-next')));
      await t.pumpAndSettle();
      expect(
        find.textContaining('64  bpm', findRichText: true),
        findsOneWidget,
      );
      await touch(130);
      expect(find.text('일별 측정 범위'), findsOneWidget);
    },
  );
  testWidgets(
    'empty and single-reading days preserve the oxygen value and time',
    (t) async {
      final w = VitalWindow(ToggleRange.day, day);
      Future<void> show(List<VitalMark> marks) async {
        await t.pumpWidget(
          sh.ShadcnApp(
            theme: picniqueTheme,
            home: Center(
              child: SizedBox(
                width: 320,
                child: VitalHistoryChart(
                  history: VitalHistory(
                    w,
                    marks,
                    total: marks.fold(0, (sum, m) => sum + m.low),
                  ),
                  metric: DataType.Oxygen,
                  unit: '%',
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await show([]);
      expect(find.text('측정 데이터 없음'), findsOneWidget);
      expect(find.byKey(const ValueKey('vital-plot')), findsNothing);
      final at = DateTime(day.year, day.month, day.day, 9, 23, 17);
      await show([VitalMark(at, at, 100, 100, 1)]);
      expect(find.textContaining('9:23'), findsOneWidget);
      expect(find.textContaining('9:23:17'), findsNothing);
      expect(
        t
            .widget<Text>(find.byKey(const ValueKey('vital-value')))
            .textSpan!
            .toPlainText(),
        '100  %',
      );
      for (final key in ['vital-next', 'vital-previous']) {
        expect(
          t.widget<sh.GhostButton>(find.byKey(ValueKey(key))).onPressed,
          isNull,
        );
      }
    },
  );
}
