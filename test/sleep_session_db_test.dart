// §5.6 — session upsert, stage replacement scoping, backfill, user override.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  SleepDetailsCompanion stage(DateTime start, DateTime end, {int type = 2}) =>
      SleepDetailsCompanion.insert(
        date: DateTime(start.year, start.month, start.day),
        start: start,
        end: end,
        type: type,
      );

  test('same source key re-sync does not create duplicate sessions', () async {
    const key = 'AA:BB|29000000';
    final id1 = await db.upsertSleepSession(
      sourceKey: key,
      deviceAddress: 'AA:BB',
      startAtUtc: DateTime.utc(2026, 7, 10, 14),
      endAtUtc: DateTime.utc(2026, 7, 10, 20),
      wakeDayKey: 20260711,
      timezoneOffsetMinutes: 540,
      autoKind: SleepSessionKind.night,
    );
    final id2 = await db.upsertSleepSession(
      sourceKey: key,
      deviceAddress: 'AA:BB',
      startAtUtc: DateTime.utc(2026, 7, 10, 14),
      endAtUtc: DateTime.utc(2026, 7, 10, 22),
      wakeDayKey: 20260711,
      timezoneOffsetMinutes: 540,
      autoKind: SleepSessionKind.night,
    );

    expect(id2, id1);
    final all = await db.select(db.sleepSessions).get();
    expect(all.length, 1);
  });

  test('ongoing session only extends end', () async {
    const key = 'AA:BB|29000000';
    final id = await db.upsertSleepSession(
      sourceKey: key,
      deviceAddress: 'AA:BB',
      startAtUtc: DateTime.utc(2026, 7, 10, 14),
      endAtUtc: DateTime.utc(2026, 7, 10, 18),
      wakeDayKey: 20260711,
      timezoneOffsetMinutes: 540,
      autoKind: SleepSessionKind.unclassified,
    );
    await db.upsertSleepSession(
      sourceKey: key,
      deviceAddress: 'AA:BB',
      startAtUtc: DateTime.utc(2026, 7, 10, 14),
      endAtUtc: DateTime.utc(2026, 7, 10, 22),
      wakeDayKey: 20260711,
      timezoneOffsetMinutes: 540,
      autoKind: SleepSessionKind.night,
    );
    final row = await db.sessionBySourceKey(key);
    expect(row!.id, id);
    // Drift returns DateTime in local time — compare instants.
    expect(row.endAtUtc.toUtc(), DateTime.utc(2026, 7, 10, 22));
    expect(row.startAtUtc.toUtc(), DateTime.utc(2026, 7, 10, 14));
    expect(row.autoKind, 'night');
  });

  test('user override survives re-sync (user_kind preserved)', () async {
    const key = 'AA:BB|29000000';
    final id = await db.upsertSleepSession(
      sourceKey: key,
      deviceAddress: 'AA:BB',
      startAtUtc: DateTime.utc(2026, 7, 11, 3),
      endAtUtc: DateTime.utc(2026, 7, 11, 7),
      wakeDayKey: 20260711,
      timezoneOffsetMinutes: 540,
      autoKind: SleepSessionKind.nap,
    );
    await db.setSessionUserKind(id, SleepSessionKind.excluded);

    await db.upsertSleepSession(
      sourceKey: key,
      deviceAddress: 'AA:BB',
      startAtUtc: DateTime.utc(2026, 7, 11, 3),
      endAtUtc: DateTime.utc(2026, 7, 11, 7, 30),
      wakeDayKey: 20260711,
      timezoneOffsetMinutes: 540,
      autoKind: SleepSessionKind.nap,
    );

    final row = await db.sessionBySourceKey(key);
    expect(row!.userKind, 'excluded', reason: 'override must survive');
  });

  test('replaceSessionStages only touches that session (nap survives night sync)',
      () async {
    // Nap session 14:00–15:00.
    final napId = await db.upsertSleepSession(
      sourceKey: 'AA:BB|nap',
      deviceAddress: 'AA:BB',
      startAtUtc: DateTime.utc(2026, 7, 11, 5),
      endAtUtc: DateTime.utc(2026, 7, 11, 6),
      wakeDayKey: 20260711,
      timezoneOffsetMinutes: 540,
      autoKind: SleepSessionKind.nap,
    );
    await db.replaceSessionStages(napId, [
      stage(DateTime(2026, 7, 11, 14), DateTime(2026, 7, 11, 15)),
    ]);

    // Overlapping-window night re-sync replaces ONLY its own stages.
    final nightId = await db.upsertSleepSession(
      sourceKey: 'AA:BB|night',
      deviceAddress: 'AA:BB',
      startAtUtc: DateTime.utc(2026, 7, 10, 13),
      endAtUtc: DateTime.utc(2026, 7, 11, 8),
      wakeDayKey: 20260711,
      timezoneOffsetMinutes: 540,
      autoKind: SleepSessionKind.night,
    );
    await db.replaceSessionStages(nightId, [
      stage(DateTime(2026, 7, 10, 22), DateTime(2026, 7, 11, 0)),
      stage(DateTime(2026, 7, 11, 0), DateTime(2026, 7, 11, 7), type: 3),
    ]);
    // Re-sync the night again (extended) — nap stages must survive.
    await db.replaceSessionStages(nightId, [
      stage(DateTime(2026, 7, 10, 22), DateTime(2026, 7, 11, 0)),
      stage(DateTime(2026, 7, 11, 0), DateTime(2026, 7, 11, 7, 30), type: 3),
    ]);

    final napStages = await db.fetchStagesForSession(napId);
    expect(napStages.length, 1, reason: 'nap stages must not be deleted');
    final nightStages = await db.fetchStagesForSession(nightId);
    expect(nightStages.length, 2);
  });

  test('backfill groups gap≤30m stages into one session and links them',
      () async {
    // Pre-v7 style rows: night split at midnight (gap 0) + separate nap.
    await db.insertDetail(stage(
        DateTime(2026, 7, 10, 23), DateTime(2026, 7, 11, 0)));
    await db.insertDetail(stage(
        DateTime(2026, 7, 11, 0), DateTime(2026, 7, 11, 7), type: 3));
    await db.insertDetail(stage(
        DateTime(2026, 7, 11, 14), DateTime(2026, 7, 11, 14, 45)));

    await db.backfillSleepSessions();

    final sessions = await db.select(db.sleepSessions).get();
    expect(sessions.length, 2, reason: 'night(2 stages) + nap');

    final night = sessions.firstWhere((s) => s.autoKind == 'night');
    final nightStages = await db.fetchStagesForSession(night.id);
    expect(nightStages.length, 2,
        reason: 'midnight-split stages share one session');
    expect(night.wakeDayKey, 20260711);

    final daytime = sessions.firstWhere((s) => s.autoKind == 'excluded');
    final daytimeStages = await db.fetchStagesForSession(daytime.id);
    expect(daytimeStages.length, 1);

    // No stage rows were deleted.
    final allStages = await db.getAllDetails();
    expect(allStages.length, 3);
    expect(allStages.every((s) => s.sessionId != null), isTrue);
  });
}
