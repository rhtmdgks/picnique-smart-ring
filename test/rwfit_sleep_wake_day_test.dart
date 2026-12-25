import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwfit_ble/rwfit_ble.dart';
import 'package:picnique_rosary_healthcare_smartring/core/charts/sleep_history.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/toggle_range.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/integrations/rwfit/rwfit_history_store.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/util/BLEUtil.dart';

Map<String, Object> record(DateTime start, DateTime end, {int? seconds}) {
  final minutes = end.difference(start).inMinutes;
  return {
    // The date field in the vendor payload is intentionally the bedtime date.
    'date': '20261231',
    'beginTime': start.millisecondsSinceEpoch ~/ 1000,
    'endTime': seconds ?? end.millisecondsSinceEpoch ~/ 1000,
    'items': [
      {'len': minutes - 15, 'sleepType': 2},
      {'len': 15, 'sleepType': 0},
    ],
  };
}

void main() {
  late AppDatabase db;
  late RwfitHistoryStore store;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    DbManager.I.setForTesting(db);
    store = RwfitHistoryStore(db);
  });
  tearDown(() async {
    DbManager.I.setForTesting(null);
    await db.close();
  });

  Future<void> save(Map<String, Object> data) =>
      store.save('test-ring', SyncResult(type: 'sleep', data: [data]));

  test('explicit provisional sleep cannot replace completed interval', () async {
    final start = DateTime(2026, 12, 31, 23);
    final day = DateTime(2027, 1, 1);
    final end = DateTime(2027, 1, 1, 6);
    final pending = record(start, end.add(const Duration(minutes: 20)));
    pending['isTemporary'] = 1;
    await save(pending);
    expect(await loadSleepDays(db, day, day, SleepSessionKind.night), isEmpty);
    final completed = record(start, end);
    completed['isTemporary'] = 0;
    await save(completed);
    final pendingAgain = record(start, end.add(const Duration(minutes: 30)));
    pendingAgain['isTemporary'] = 1;
    await save(pendingAgain);
    final night = (await loadSleepDays(db, day, day, SleepSessionKind.night)).single;
    expect(night.wakeTime, end);
    expect(night.sleepMinutes, 405);
  });

  test('daytime firmware candidate is visible separately from night', () async {
    final day = DateTime(2027, 1, 1);
    await save(record(DateTime(2027, 1, 1, 13), DateTime(2027, 1, 1, 14)));
    final candidates = await loadDaytimeSleepCandidates(db, day);
    expect(candidates.single.sleepMinutes, 45);
    expect(await loadSleepDays(db, day, day, SleepSessionKind.night), isEmpty);
    final session = (await db.select(db.sleepSessions).get()).single;
    await db.setSessionUserKind(session.id, SleepSessionKind.excluded);
    expect(await loadDaytimeSleepCandidates(db, day), isEmpty);
  });

  test('positive SDK nap tag stays separate from night', () async {
    final day = DateTime(2027, 1, 1);
    final data = record(DateTime(2027, 1, 1, 1), DateTime(2027, 1, 1, 5));
    data['sleepCategory'] = 1;
    await save(data);
    final session = (await db.select(db.sleepSessions).get()).single;
    expect(session.autoKind, SleepSessionKind.nap.name);
    expect(await loadSleepDays(db, day, day, SleepSessionKind.night), isEmpty);
  });

  for (final bed in [
    DateTime(2026, 12, 31, 23, 35),
    DateTime(2027, 1, 1),
    DateTime(2027, 1, 1, 2, 15),
  ]) {
    test('waking Jan 1 keeps the whole night that began $bed', () async {
      final wake = DateTime(2027, 1, 1, 7, 15);
      final data = record(bed, wake);
      await save(data);
      await save(data);
      await save(record(DateTime(2027, 1, 1, 13), DateTime(2027, 1, 1, 14)));
      final day = DateTime(2027, 1, 1);
      final nights = await loadSleepStages(
        db,
        ToggleRange.day,
        day,
        SleepSessionKind.night,
      );
      expect(nights.single.date, day);
      expect(nights.single.bedtime, bed);
      expect(nights.single.wakeTime, wake);
      expect(nights.single.sleepMinutes, wake.difference(bed).inMinutes - 15);
      expect(nights.single.sleep.map((s) => s.sleepType), [
        SleepType.deep,
        SleepType.awake,
      ]);
      expect(
        await loadSleepStages(
          db,
          ToggleRange.day,
          DateTime(2026, 12, 31),
          SleepSessionKind.night,
        ),
        isEmpty,
      );
      expect(
        (await loadSleepStages(
          db,
          ToggleRange.week,
          day,
          SleepSessionKind.night,
        )).single.date,
        day,
      );
      expect((await db.select(db.sleepSessions).get()).length, 2);
    });
  }

  test(
    'legacy archived payload replays once, merges its duplicate stages and retains a longer revision',
    () async {
      final bed = DateTime(2027, 1, 1, 2);
      final end = DateTime(2027, 1, 1, 7);
      final data = record(bed, end);
      await db.customStatement(
        'CREATE TABLE rwfit_source_records (device_id TEXT, kind TEXT, payload TEXT, received_at INTEGER, projection TEXT, PRIMARY KEY(device_id,kind,payload))',
      );
      await db.customStatement(
        "INSERT INTO rwfit_source_records VALUES ('test-ring','sleep',?,1,'chart')",
        [jsonEncode(data)],
      );
      await db
          .into(db.sleepDetails)
          .insert(
            SleepDetailsCompanion.insert(
              date: DateTime(2027, 1, 1),
              start: bed,
              end: end.subtract(const Duration(minutes: 15)),
              type: 3,
            ),
          );
      await store.prepare();
      await RwfitHistoryStore(db).prepare();
      expect((await db.select(db.sleepDetails).get()).length, 2);
      await save(record(bed, end.add(const Duration(minutes: 30))));
      await save(record(bed, end.subtract(const Duration(minutes: 30))));
      final session = (await db.select(db.sleepSessions).get()).single;
      expect(
        session.endAtUtc.toUtc(),
        end.add(const Duration(minutes: 30)).toUtc(),
      );
      expect((await db.select(db.sleepDetails).get()).length, 2);
    },
  );

  test(
    'preserves elapsed seconds and wake date across a spring clock change',
    () async {
      final bed = DateTime(2027, 3, 28, 0, 30, 15);
      final wake = DateTime(2027, 3, 28, 7, 30, 45);
      await save(record(bed, wake));
      final n = (await loadSleepStages(
        db,
        ToggleRange.day,
        DateTime(2027, 3, 28),
        SleepSessionKind.night,
      )).single;
      expect(n.bedtime.toUtc(), bed.toUtc());
      expect(n.wakeTime.toUtc(), wake.toUtc());
      expect(n.wakeTime.difference(n.bedtime), wake.difference(bed));
      expect(n.sleepMinutes, wake.difference(bed).inMinutes - 15);
      expect(n.hasComparableCoverage, isTrue);
    },
  );

  test(
    'invalid endpoints stay archived, never fabricated; valid after-midnight data reaches home totals',
    () async {
      final now = DateTime.now();
      final bed = DateTime(now.year, now.month, now.day, 2);
      final end = DateTime(now.year, now.month, now.day, 7, 30);
      await save(record(bed, end, seconds: 0));
      await save(
        record(bed, end, seconds: bed.millisecondsSinceEpoch ~/ 1000 - 10),
      );
      expect(await db.select(db.sleepSessions).get(), isEmpty);
      await save(record(bed, end));
      expect(await BleRepository.getTodayNightSleepHM(), (5, 15));
    },
  );

  test(
    'timeline connects only verified touching stages in the same stored night',
    () async {
      final bed = DateTime(2026, 12, 31, 23);
      final day = DateTime(2027, 1, 1);
      final wake = DateTime(2027, 1, 1, 7);
      DateTime at(int minutes) => bed.add(Duration(minutes: minutes));
      Future<void> session(
        String key,
        DateTime start,
        DateTime end,
        List<(int, int, int)> stages,
      ) async {
        final id = await db.upsertSleepSession(
          sourceKey: key,
          deviceAddress: 'test-ring',
          startAtUtc: start.toUtc(),
          endAtUtc: end.toUtc(),
          wakeDayKey: 20270101,
          timezoneOffsetMinutes: bed.timeZoneOffset.inMinutes,
          autoKind: SleepSessionKind.night,
        );
        await db.replaceSessionStages(id, [
          for (final (a, b, type) in stages)
            SleepDetailsCompanion.insert(
              date: day,
              start: at(a),
              end: at(b),
              type: type,
            ),
        ]);
      }

      await session('main', bed, wake, [
        (0, 60, 2),
        (60, 120, 3),
        (125, 170, 2), // Unrecorded interval from 120 to 125.
        // No known stage was recorded from 170 to 175.
        (175, 240, 4),
        (220, 270, 2), // Overlap invalidates both adjacent transitions.
        (270, 330, 3),
        (330, 420, 4),
        (420, 480, 2),
      ]);
      await session('separate', wake, at(500), [(480, 500, 5)]);
      final night = (await loadSleepStages(
        db,
        ToggleRange.day,
        day,
        SleepSessionKind.night,
      )).single;
      expect(night.bedtime, bed);
      expect(night.wakeTime, wake);
      expect(night.connectedStages.map((pair) => pair.$2.startTime), [
        at(60),
        at(330),
        at(420),
      ]);
      expect(
        night.sleep.map((stage) => stage.endTime),
        isNot(contains(at(500))),
      );
      expect(night.connectedStages.map((pair) => pair.$2.sleepType), [
        SleepType.deep,
        SleepType.rem,
        SleepType.shallow,
      ]);
    },
  );
}
