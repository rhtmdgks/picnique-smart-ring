import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import 'package:picnique_rosary_healthcare_smartring/widgets/picnique_ui.dart';
// Night-only sleep screen — no nap tab, no review badge.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';
import 'package:picnique_rosary_healthcare_smartring/db/app_db.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/db/db_manager.dart';
import 'package:picnique_rosary_healthcare_smartring/screens/sub/health_care_sleep_screen.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/time/ring_clock_codec.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase.forTesting(NativeDatabase.memory());
    DbManager.I.setForTesting(db);
  });

  tearDown(() async {
    DbManager.I.setForTesting(null);
    await db.close();
  });

  Future<int> seedSession({
    required String key,
    required DateTime startLocal,
    required DateTime endLocal,
    required SleepSessionKind kind,
  }) async {
    final id = await db.upsertSleepSession(
      sourceKey: key,
      deviceAddress: 'AA:BB',
      startAtUtc: startLocal.toUtc(),
      endAtUtc: endLocal.toUtc(),
      wakeDayKey: RingClockCodec.localDayKey(endLocal),
      timezoneOffsetMinutes: startLocal.timeZoneOffset.inMinutes,
      autoKind: kind,
    );
    await db.replaceSessionStages(id, [
      SleepDetailsCompanion.insert(
        date: RingClockCodec.localDayStart(startLocal),
        start: startLocal,
        end: endLocal,
        type: 2,
      ),
    ]);
    return id;
  }

  Widget app() => ChangeNotifierProvider(
    create: (_) => HealthDataRefreshNotifier(),
    child: sh.ShadcnApp(
      theme: picniqueTheme,
      home: const HealthCareSleepScreen(),
    ),
  );

  testWidgets('no nap tab and no review badge', (t) async {
    await t.pumpWidget(app());
    await t.pump(const Duration(milliseconds: 300));

    expect(find.text('주간 수면'), findsNothing);
    expect(find.textContaining('확인 필요한 수면'), findsNothing);
  });

  testWidgets('shows night sleep summary only', (t) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    await seedSession(
      key: 'n1',
      startLocal: today.subtract(const Duration(hours: 1)),
      endLocal: today.add(const Duration(hours: 7)),
      kind: SleepSessionKind.night,
    );
    // Nap must not appear anywhere.
    await seedSession(
      key: 'p1',
      startLocal: today.add(const Duration(hours: 14)),
      endLocal: today.add(const Duration(hours: 15)),
      kind: SleepSessionKind.nap,
    );

    await t.pumpWidget(app());
    await t.pump(const Duration(milliseconds: 400));

    expect(find.text('8'), findsWidgets);
    expect(find.text('주간 수면'), findsNothing);
    expect(find.textContaining('확인 필요한 수면'), findsNothing);
    expect(find.textContaining('낮잠'), findsNothing);
  });

  testWidgets('RWFit wake-day stages span the selected bedtime and midnight', (
    t,
  ) async {
    final now = DateTime.now();
    final date = DateTime(now.year, now.month, now.day);
    final start = DateTime(now.year, now.month, now.day - 1, 23);
    final split = DateTime(now.year, now.month, now.day, 1);
    final end = DateTime(now.year, now.month, now.day, 6);
    for (final interval in [(start, split, 2), (split, end, 3)]) {
      await db
          .into(db.sleepDetails)
          .insert(
            SleepDetailsCompanion.insert(
              date: date,
              start: interval.$1,
              end: interval.$2,
              type: interval.$3,
            ),
          );
    }
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('sleep-lane-deep')), findsOneWidget);
    expect(find.text('23:00 – 06:00'), findsOneWidget);
    expect(find.text('지난 밤 수면 없음'), findsNothing);
    expect(find.text('7'), findsWidgets);
  });

  testWidgets('unclassified sessions do not show review UI', (t) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    await seedSession(
      key: 'u1',
      startLocal: today.add(const Duration(hours: 12)),
      endLocal: today.add(const Duration(hours: 16)),
      kind: SleepSessionKind.unclassified,
    );

    await t.pumpWidget(app());
    await t.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('확인 필요한 수면'), findsNothing);
  });
}
