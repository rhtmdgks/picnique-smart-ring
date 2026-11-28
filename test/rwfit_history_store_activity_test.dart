import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:rwfit_ble/rwfit_ble.dart';

void main() {
  test(
    'activity totals are day/identity scoped and never invent chart bins',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = RwfitHistoryStore(db);
      final today = DateTime(2026, 11, 28);
      final yesterday = DateTime(2026, 11, 27);
      int seconds(DateTime date) => date.millisecondsSinceEpoch ~/ 1000;
      Future<void> save(
        String device,
        DateTime date,
        int steps, {
        String? dateLabel,
      }) => store.save(
        device,
        SyncResult(
          type: 'step',
          data: [
            {
              if (dateLabel != null) 'date': dateLabel,
              'time': seconds(date),
              'activityDataInterval': 60,
              'totalSteps': steps,
              'totalDistance': 209,
              'totalCalorie': 20000.0,
              'items': [
                {
                  'time': seconds(date),
                  'steps': 99,
                  'distance': 17,
                  'calorie': 1700,
                },
              ],
            },
          ],
        ),
      );

      await save('right-ring', yesterday, 3001, dateLabel: '20261127');
      await save('right-ring', today, 701, dateLabel: '20261128');
      await save('other-ring', today, 6600, dateLabel: '2026-11-28');
      await save('right-ring', today, 903); // timestamp fallback, same day
      await save(
        'right-ring',
        today,
        -1,
      ); // invalid correction must not mask valid data

      expect(await store.activityTotals('right-ring', today), {
        'totalSteps': 903,
        'walkDistance': 209,
        'calorie': 20000,
      });
      expect(
        (await store.activityTotals('right-ring', yesterday))?['totalSteps'],
        3001,
      );
      expect(
        (await store.activityTotals('other-ring', today))?['totalSteps'],
        6600,
      );
      expect(
        await store.activityTotals('right-ring', DateTime(2026, 11, 29)),
        isNull,
      );
      expect(await db.select(db.sportDetails).get(), isEmpty);
    },
  );

  test(
    'mixed resolutions never double-count matching hours and sparse vitals survive',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = RwfitHistoryStore(db);
      final day = DateTime(2026, 11, 27);
      int sec(int h, int m) =>
          DateTime(2026, 11, 27, h, m).millisecondsSinceEpoch ~/ 1000;
      Map<String, dynamic> item(int sec, int steps) => {
        'time': sec,
        'steps': steps,
        'distance': 41,
        'calorie': 1500,
      };
      Future<void> saveSteps(int minutes, List<Map<String, dynamic>> bins) =>
          store.save(
            'ring',
            SyncResult(
              type: 'step',
              data: [
                {
                  'date': '20261127',
                  'activityDataInterval': minutes,
                  'items': bins,
                },
              ],
            ),
          );
      await saveSteps(15, [item(sec(14, 0), 75), item(sec(14, 15), 75)]);
      await saveSteps(60, [item(sec(14, 0), 200), item(sec(17, 0), 100)]);
      final bins = await store.activityBins('ring', day);
      expect(bins.map((bin) => bin.at.hour), [14, 17]);
      expect(bins.map((bin) => bin.steps), [200, 100]);

      await store.save(
        'ring',
        SyncResult(
          type: 'pressure',
          data: [
            {
              'items': [
                {'time': sec(10, 20), 'pressure': 35},
                {'time': 0, 'pressure': 60},
                {'time': sec(11, 20), 'pressure': 200},
                {'time': sec(16, 20), 'pressure': 56},
              ],
            },
          ],
        ),
      );
      final stress = await (db.select(
        db.stressDetails,
      )..orderBy([(row) => OrderingTerm.asc(row.date)])).get();
      expect(stress.map((row) => row.stress), [35, 56]);
      expect(stress.map((row) => row.date.minute), [20, 20]);
    },
  );
}
