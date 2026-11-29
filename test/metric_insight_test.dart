import 'package:picnique_rosary_healthcare_smartring/l10n/shadcn_sw.dart';
import 'package:rwfit_ble/rwfit_ble.dart' show SyncResult;
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:picnique_rosary_healthcare_smartring/core/charts/vital_history.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/data_type.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/healthcare/metric_insight.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';

void main() {
  late AppDatabase db;
  final anchor = DateTime(2026, 3, 18);
  const earlier = [-1, -3, -6, -9, -12];
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());
  Future<void> record(
    DataType metric,
    int offset,
    int hour,
    int value, {
    int minute = 15,
    String source = 'firmwareAuto',
  }) async {
    final at = DateTime(
      anchor.year,
      anchor.month,
      anchor.day + offset,
      hour,
      minute,
    );
    switch (metric) {
      case DataType.HeartRate:
        await db.insertHeartDetail(
          HeartDetailsCompanion.insert(
            date: at,
            bpm: value,
            source: Value(source),
          ),
        );
      case DataType.Oxygen:
        await db.insertSpO2(
          BloodOxygenDetailsCompanion.insert(
            date: at,
            spo2: value,
            source: Value(source),
          ),
        );
      case DataType.Stress:
        await db.insertStress(
          StressDetailsCompanion.insert(
            date: at,
            stress: value,
            source: Value(source),
          ),
        );
      default:
        fail(metric.name);
    }
  }

  Future<void> slot(
    DataType metric,
    int day,
    int hour,
    int value, {
    String source = 'firmwareAuto',
  }) async {
    await record(metric, day, hour, value, source: source);
    await record(metric, day, hour + 1, value, source: source);
  }

  Future<VitalHistory> load(
    DataType metric, [
    ToggleRange range = ToggleRange.day,
  ]) => VitalHistory.load(db, metric, VitalWindow(range, anchor));

  test(
    'coverage requires five earlier dates with the same stored source and clock slot; excludes future, out-of-window, and clustered readings',
    () async {
      const m = DataType.HeartRate;
      for (final d in earlier.take(4)) {
        await slot(m, d, 8, 65);
      }
      await slot(m, -29, 8, 65);
      await slot(m, 1, 8, 65);
      await slot(m, -5, 6, 65);
      await slot(m, -5, 8, 65, source: 'appManual');
      for (var i = 0; i < 30; i++) {
        await record(m, -5, 8, 65, minute: 59);
        await record(m, -5, 9, 65, minute: 0);
      }
      await slot(m, 0, 8, 80);
      expect((await load(m)).finding, isNull);
      await slot(m, -12, 8, 65);
      final f = (await load(m)).finding! as BaselineFinding;
      expect(
        (f.days, f.hour, f.observations, f.currentCount, f.difference),
        (5, 8, 10, 2, 15),
      );
      expect(f.from, DateTime(2026, 3, 6));
      expect(f.to, DateTime(2026, 3, 17));
    },
  );

  test(
    'bursts and repeated packets do not outweigh another hour or day',
    () async {
      const m = DataType.HeartRate;
      for (final d in earlier) {
        await slot(m, d, 8, 64);
      }
      await record(m, 0, 8, 80);
      await record(m, 0, 9, 70);
      for (var i = 0; i < 50; i++) {
        await record(m, 0, 8, 80);
      }
      for (var i = 16; i < 26; i++) {
        await record(m, 0, 8, 80, minute: i);
      }
      final h = await load(m), f = h.finding! as BaselineFinding;
      expect(h.count, 62);
      expect(
        (f.currentCount, f.currentMean, f.baseline, f.difference),
        (12, 75, 64, 11),
      );
    },
  );

  test(
    'personal variation and contradictory paired days suppress apparent changes',
    () async {
      const m = DataType.HeartRate;
      for (final (i, d) in earlier.indexed) {
        await slot(m, d, 8, [45, 48, 60, 72, 77][i]);
        await slot(m, d, 18, [65, 68, 80, 50, 55][i]);
      }
      await slot(m, 0, 8, 71);
      expect((await load(m)).finding, isNull);
      expect((await load(m, ToggleRange.month)).finding, isNull);
    },
  );

  test(
    'recurrences use pairs from the same date and source, not unrelated day totals',
    () async {
      const m = DataType.Stress;
      for (final d in earlier) {
        await slot(m, d, 8, 37);
        await slot(m, d, 18, 55, source: 'appManual');
        await slot(m, d - 14, 18, 55);
      }
      expect((await load(m, ToggleRange.month)).finding, isNull);
      for (final d in earlier) {
        await slot(m, d, 18, d == -12 ? 36 : 55);
      }
      final f = (await load(m, ToggleRange.month)).finding! as RepeatedFinding;
      expect(
        (f.days, f.matching, f.observations, f.difference),
        (5, 4, 20, 18),
      );
    },
  );

  test(
    'an unavailable comparison leaves selected chart readings and aggregates intact',
    () async {
      const m = DataType.HeartRate;
      await slot(m, 0, 8, 72);
      await db.customStatement(
        'ALTER TABLE heart_details RENAME COLUMN source TO legacy_source',
      );
      for (final range in [ToggleRange.day, ToggleRange.week]) {
        final h = await load(m, range);
        expect(
          (h.finding, h.count, h.low, h.high, h.average),
          (null, 2, 72, 72, 72),
        );
      }
    },
  );

  test(
    'oxygen needs three consecutive comparable days, and excludes out-of-range values',
    () async {
      const metric = DataType.Oxygen;
      for (final d in [-3, -5, -7, -9, -12]) {
        await slot(metric, d, 8, 98);
      }
      await slot(metric, -2, 8, 94);
      await slot(metric, 0, 8, 94);
      await slot(metric, -1, 8, 103);
      expect((await load(metric)).finding, isNull);
      await slot(metric, -1, 8, 94, source: 'appManual');
      expect((await load(metric)).finding, isNull);
      await slot(metric, -1, 8, 94);
      final finding = (await load(metric)).finding! as BaselineFinding;
      expect(finding.currentFrom, DateTime(2026, 3, 16));
      expect(finding.currentTo, anchor);
      expect(
        (
          finding.currentMean,
          finding.baseline,
          finding.difference,
          finding.currentCount,
        ),
        (94, 98, -4, 6),
      );
    },
  );

  test(
    'heart rate and HRV-only archives cannot supply a ring stress score',
    () async {
      final store = RwfitHistoryStore(db);
      for (final day in [-1, -3, -5, -7, -9, 0]) {
        await slot(DataType.HeartRate, day, 8, day == 0 ? 92 : 72);
        await store.save(
          'test-ring',
          SyncResult(
            type: 'hrv',
            data: [
              {
                'items': [
                  for (final hour in [8, 9])
                    {
                      'time':
                          DateTime(
                            anchor.year,
                            anchor.month,
                            anchor.day + day,
                            hour,
                            15,
                          ).millisecondsSinceEpoch ~/
                          1000,
                      'hrv': day == 0 ? 32 : 70,
                    },
                ],
              },
            ],
          ),
        );
      }
      expect((await load(DataType.HeartRate)).finding, isA<BaselineFinding>());
      final stress = await load(DataType.Stress);
      expect(stress.count, 0);
      expect(stress.finding, isNull);
    },
  );

  for (final metric in [DataType.HeartRate, DataType.Oxygen, DataType.Stress]) {
    testWidgets(
      '${metric.name}: eleven locales at 320px and 200% present evidence only for a qualifying change',
      (t) async {
        final baseline = metric == DataType.Oxygen ? 98 : 60;
        final change = metric == DataType.Oxygen ? -4 : 14;
        final histories = (await t.runAsync(() async {
          final empty = await load(metric);
          for (final d
              in (metric == DataType.Oxygen
                  ? [-3, -5, -7, -9, -12]
                  : earlier)) {
            await slot(metric, d, 8, baseline);
            await slot(metric, d, 18, baseline + change);
          }
          await slot(
            metric,
            0,
            8,
            baseline + (metric == DataType.Oxygen ? -1 : 1),
          );
          final trivial = await load(metric);
          if (metric == DataType.Oxygen) {
            for (final d in [-2, -1, 0]) {
              await slot(metric, d, 18, baseline);
            }
          } else {
            await slot(metric, 0, 18, baseline);
          }
          return [
            empty,
            trivial,
            await load(metric),
            await load(metric, ToggleRange.month),
          ];
        }))!;
        expect(histories.map((h) => h.finding?.runtimeType), [
          null,
          null,
          BaselineFinding,
          metric == DataType.Oxygen ? BaselineFinding : RepeatedFinding,
        ]);
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 780);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        for (final locale in PicniqueLanguage.supportedLocales) {
          for (final (i, h) in histories.indexed) {
            await t.pumpWidget(
              sh.ShadcnApp(
                locale: locale,
                theme: picniqueTheme,
                supportedLocales: PicniqueLanguage.supportedLocales,
                localizationsDelegates: const [
                  PicniqueStrings.delegate,
                  picniqueShadcnSwDelegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                home: Builder(
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(2)),
                    child: SingleChildScrollView(
                      child: MetricInsight(history: h, metric: metric),
                    ),
                  ),
                ),
              ),
            );
            await t.pumpAndSettle();
            final words = t
                .widgetList<Text>(
                  find.descendant(
                    of: find.byType(MetricInsight),
                    matching: find.byType(Text),
                  ),
                )
                .map((v) => v.data ?? '')
                .join(' ');
            if (i < 2) {
              expect(words, isEmpty);
              continue;
            }
            if (locale.languageCode != 'ko') {
              expect(words, isNot(matches(RegExp('[가-힣]'))));
            }
            expect(words, isNot(contains('{')));
            expect(words, isNot(contains('diagnos')));
            final tr = PicniqueStrings(locale).translate;
            final unit = metric == DataType.Oxygen
                ? tr('%p')
                : metric == DataType.Stress
                ? tr('점')
                : 'bpm';
            expect(words, contains(unit));
            final id = metric == DataType.HeartRate
                ? 'heart'
                : metric == DataType.Oxygen
                ? 'oxygen'
                : 'stress';
            expect(find.byKey(ValueKey('$id-insight-action')), findsOneWidget);
            if (metric == DataType.Stress) {
              expect(words, contains(tr('링 추정 스트레스 점수')));
            }
            if (locale.languageCode == 'ko') {
              expect(words, isNot(contains('링 자동 측정')));
              expect(words, isNot(contains('진단용')));
            }
            expect(
              words,
              contains(
                DateFormat.Hm(locale.toLanguageTag()).format(
                  DateTime(
                    2000,
                    1,
                    1,
                    i == 2 || metric == DataType.Oxygen ? 18 : 8,
                  ),
                ),
              ),
            );
            expect(t.takeException(), isNull, reason: '$locale $metric');
          }
        }
      },
    );
  }
}
