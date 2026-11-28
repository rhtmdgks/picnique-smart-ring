import 'package:drift/drift.dart';
import '../enum/sleep.dart';
import '../enum/toggle_range.dart';
import '../models/sleep.dart';
import '../../db/app_db.dart';
import '../../services/sleep_session_repository.dart';
import 'vital_history.dart';

Future<List<SleepData>> loadSleepStages(
  AppDatabase db,
  ToggleRange range,
  DateTime anchor,
  SleepSessionKind kind,
) async {
  final window = VitalWindow(range, anchor);
  final bedtimeView =
      kind == SleepSessionKind.night && range == ToggleRange.day;
  final lastWakeDay = bedtimeView ? window.end : window.lastDay;
  int key(DateTime d) => d.year * 10000 + d.month * 100 + d.day;
  final sessions = await db.fetchSessionsByWakeDayRange(
    key(window.start),
    key(lastWakeDay),
  );
  final byDay = <DateTime, List<SleepStage>>{};
  for (final session in sessions) {
    if (SleepSessionRepository.effectiveKind(session) != kind) continue;
    final wakeKey = session.wakeDayKey;
    final day = bedtimeView
        ? _day0(session.startAtUtc.toLocal())
        : DateTime(wakeKey ~/ 10000, wakeKey ~/ 100 % 100, wakeKey % 100);
    if (day.isBefore(window.start) || !day.isBefore(window.end)) continue;
    for (final row in await db.fetchStagesForSession(session.id)) {
      final stage = _mapDbRowToStage(row);
      if (stage != null) (byDay[day] ??= []).add(stage);
    }
  }

  if (kind == SleepSessionKind.night) {
    final end = DateTime(
      lastWakeDay.year,
      lastWakeDay.month,
      lastWakeDay.day + 1,
    );
    final rows =
        await (db.select(db.sleepDetails)
              ..where(
                (t) =>
                    t.sessionId.isNull() &
                    t.date.isBiggerOrEqualValue(window.start) &
                    t.date.isSmallerThanValue(end),
              )
              ..orderBy([
                (t) => OrderingTerm.asc(t.date),
                (t) => OrderingTerm.asc(t.start),
              ]))
            .get();
    DateTime? storedDay, runDay, runEnd;
    for (final row in rows) {
      final stage = _mapDbRowToStage(row);
      if (stage == null) continue;
      final date = _day0(row.date.toLocal());
      // RWFit saves each contiguous stage run under the record's wake date.
      // Only carry its bedtime across midnight while the stages actually touch.
      if (date != storedDay ||
          runEnd == null ||
          stage.startTime.isAfter(runEnd)) {
        storedDay = date;
        runDay = bedtimeView && stage.startTime.isBefore(date)
            ? _day0(stage.startTime)
            : date;
        runEnd = stage.endTime;
      } else if (stage.endTime.isAfter(runEnd)) {
        runEnd = stage.endTime;
      }
      if (runDay != null &&
          !runDay.isBefore(window.start) &&
          runDay.isBefore(window.end)) {
        (byDay[runDay] ??= []).add(stage);
      }
    }
  }

  return byDay.entries
      .map(
        (day) => SleepData(
          date: day.key,
          sleep: day.value..sort((a, b) => a.startTime.compareTo(b.startTime)),
        ),
      )
      .toList()
    ..sort((a, b) => a.date.compareTo(b.date));
}

DateTime _day0(DateTime d) => DateTime(d.year, d.month, d.day);

/// Unknown stages and reversed intervals carry no drawable observation.
SleepStage? _mapDbRowToStage(SleepDetail e) {
  final st = e.start.toLocal();
  final en = e.end.toLocal();
  if (!en.isAfter(st)) return null;
  final type = switch (e.type) {
    3 => SleepType.deep,
    2 => SleepType.shallow,
    4 => SleepType.rem,
    5 => SleepType.awake,
    _ => null,
  };
  if (type == null) return null;
  return SleepStage(startTime: st, endTime: en, sleepType: type);
}
