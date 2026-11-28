// §5.6 — incomplete activity responses must not delete existing day data.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';

Map<String, dynamic> slot(int y, int m, int d, int ti, int steps) => {
      'year': y,
      'month': m,
      'day': d,
      'timeIndex': ti,
      'calorie': 10,
      'walkSteps': steps,
      'distance': 5,
      'runSteps': 0,
    };

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  test('complete response replaces the day atomically', () async {
    await db.saveSportDetailsFromNative([
      slot(2026, 7, 11, 0, 100),
      slot(2026, 7, 11, 1, 200),
    ]);
    await db.saveSportDetailsFromNative([slot(2026, 7, 11, 2, 50)]);

    final rows = await db.fetchSportByDay(DateTime(2026, 7, 11));
    expect(rows.length, 1, reason: 'complete sync replaces the whole day');
    expect(rows.single.timeIndex, 2);
  });

  test('incomplete response upserts without deleting existing slots',
      () async {
    await db.saveSportDetailsFromNative([
      slot(2026, 7, 11, 0, 100),
      slot(2026, 7, 11, 1, 200),
    ]);

    // Partial response (timeout) — only slot 1 arrived, with a newer value.
    await db.saveSportDetailsFromNative(
      [slot(2026, 7, 11, 1, 250)],
      complete: false,
    );

    final rows = await db.fetchSportByDay(DateTime(2026, 7, 11));
    expect(rows.length, 2, reason: 'existing slot 0 must survive');
    expect(rows.firstWhere((r) => r.timeIndex == 0).walkSteps, 100);
    expect(rows.firstWhere((r) => r.timeIndex == 1).walkSteps, 250);
  });

  test('mixed-day packets are grouped by BCD packet date, not sync time',
      () async {
    // Late-arriving packets from yesterday + today's slots in one response.
    await db.saveSportDetailsFromNative([
      slot(2026, 7, 10, 95, 400),
      slot(2026, 7, 11, 0, 10),
    ]);

    final yesterday = await db.fetchSportByDay(DateTime(2026, 7, 10));
    final today = await db.fetchSportByDay(DateTime(2026, 7, 11));
    expect(yesterday.single.walkSteps, 400);
    expect(yesterday.single.date, DateTime(2026, 7, 10, 23, 45));
    expect(today.single.walkSteps, 10);
  });

  test('same date+timeIndex upserts (no UNIQUE crash, latest wins)', () async {
    await db.saveSportDetailsFromNative(
      [slot(2026, 7, 11, 4, 1)],
      complete: false,
    );
    await db.saveSportDetailsFromNative(
      [slot(2026, 7, 11, 4, 2)],
      complete: false,
    );
    final rows = await db.fetchSportByDay(DateTime(2026, 7, 11));
    expect(rows.single.walkSteps, 2);
  });
}
