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
}
