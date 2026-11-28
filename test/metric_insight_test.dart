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
  for (final metric in [DataType.HeartRate, DataType.Oxygen, DataType.Stress]) {
    testWidgets(
      '${metric.name} distinguishes absent, sparse, small and comparable observations in all five locales',
      (t) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final day = DateTime(2026, 3, 18);
        final w = VitalWindow(ToggleRange.day, day);
        final first = metric == DataType.Oxygen ? 94 : 60;
        Future<void> record(int hour, int value) async {
          final at = day.add(Duration(hours: hour));
          switch (metric) {
            case DataType.HeartRate:
              await db.insertHeartDetail(
                HeartDetailsCompanion.insert(date: at, bpm: value),
              );
            case DataType.Oxygen:
              await db.insertSpO2(
                BloodOxygenDetailsCompanion.insert(date: at, spo2: value),
              );
            case DataType.Stress:
              await db.insertStress(
                StressDetailsCompanion.insert(date: at, stress: value),
              );
            default:
              fail(metric.name);
          }
        }

        final cases = (await t.runAsync(() async {
          try {
            Future<VitalHistory> read() => VitalHistory.load(db, metric, w);
            final empty = await read();
            await record(8, first);
            final single = await read();
            await record(14, first + 2);
            final sparse = await read();
            for (final hour in [9, 10, 15, 16]) {
              await record(hour, first);
            }
            final small = await read();
            for (final hour in [17, 18, 19]) {
              await record(hour, metric == DataType.Oxygen ? 100 : first + 12);
            }
            return [
              empty,
              single,
              sparse,
              small,
              await read(),
              await VitalHistory.load(
                db,
                metric,
                VitalWindow(ToggleRange.week, day),
              ),
            ];
          } finally {
            await db.close();
          }
        }))!;
        expect(cases.map((h) => h.count), [0, 1, 2, 6, 9, 9]);
        expect(cases[2].evidence!.comparable, isFalse);
        expect(cases[3].evidence!.comparable, isTrue);
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 780);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        for (final locale in PicniqueLanguage.supportedLocales) {
          for (var i = 0; i < cases.length; i++) {
            await t.pumpWidget(
              sh.ShadcnApp(
                locale: locale,
                theme: picniqueTheme,
                supportedLocales: PicniqueLanguage.supportedLocales,
                localizationsDelegates: const [
                  PicniqueStrings.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                home: Builder(
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(2)),
                    child: SingleChildScrollView(
                      child: MetricInsight(history: cases[i], metric: metric),
                    ),
                  ),
                ),
              ),
            );
            await t.pumpAndSettle();
            final card = find.byType(MetricInsight);
            final words = t
                .widgetList<Text>(
                  find.descendant(of: card, matching: find.byType(Text)),
                )
                .map((v) => v.data ?? '')
                .join('\n');
            final tr = PicniqueStrings(locale).translate;
            final lead = t
                .widget<Text>(
                  find.byWidgetPredicate(
                    (v) =>
                        v is Text && v.key.toString().contains('insight-lead'),
                  ),
                )
                .data!;
            if (locale.languageCode != 'ko') {
              expect(words, isNot(matches(RegExp('[가-힣]'))));
            }
            expect(words, contains(tr('개인 기록을 위한 정보이며 진단용이 아닙니다.')));
            if (metric == DataType.Stress) {
              expect(words, contains(tr('링이 추정한 점수예요. 측정할 때 하던 일을 메모해 보세요.')));
            }
            switch (i) {
              case 0:
                expect(
                  lead,
                  tr(switch (metric) {
                    DataType.HeartRate => '이 기간에 기록된 심박수가 없어요.',
                    DataType.Oxygen => '이 기간에 기록된 산소포화도가 없어요.',
                    _ => '이 기간에 기록된 스트레스 점수가 없어요.',
                  }),
                );
              case 1:
                expect(lead, contains('$first'));
              case 2:
              case 5:
                expect(lead.replaceAll('\u2060', ''), contains('$first–'));
                expect(
                  words,
                  contains(tr('측정 {n}회').replaceAll('{n}', i == 2 ? '2' : '9')),
                );
              case 3:
                expect(lead, tr('오전과 오후 평균이 비슷했어요.'));
                expect(words, contains(tr('측정 {n}회').replaceAll('{n}', '3')));
              case 4:
                expect(
                  lead,
                  contains(
                    metric == DataType.Oxygen
                        ? tr('%p')
                        : metric == DataType.Stress
                        ? tr('점')
                        : 'bpm',
                  ),
                );
                expect(words, contains(tr('측정 {n}회').replaceAll('{n}', '6')));
            }
            expect(t.takeException(), isNull, reason: '$metric $locale $i');
          }
        }
      },
    );
  }
}
