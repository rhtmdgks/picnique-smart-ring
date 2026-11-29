import 'package:drift/drift.dart';
import '../enum/sleep.dart';
import '../enum/toggle_range.dart';
import '../models/sleep.dart';
import '../../db/app_db.dart';
import '../../services/sleep_session_repository.dart';
import '../../services/sleep_session_classifier.dart';
import '../../ring/time/ring_clock_codec.dart';
import 'vital_history.dart';

Future<List<SleepData>> loadSleepStages(
  AppDatabase db,
  ToggleRange range,
  DateTime anchor,
  SleepSessionKind kind,
) async {
  final window = VitalWindow(range, anchor);
  return loadSleepDays(db, window.start, window.lastDay, kind);
}

/// A day is the local date of the observed wake instant. One main episode per
/// night avoids summing naps, overlapping sync records and superseded versions.
Future<List<SleepData>> loadSleepDays(
  AppDatabase db,
  DateTime firstDay,
  DateTime lastDay,
  SleepSessionKind kind,
) async {
  int key(DateTime date) => RingClockCodec.localDayKey(date);
  final sessions = await db.fetchSessionsByWakeDayRange(
    key(firstDay),
    key(lastDay),
  );
  final candidates = <DateTime, SleepData>{};
  void offer(SleepData next) {
    final current = candidates[next.date];
    if (current == null ||
        next.wakeTime.difference(next.bedtime) >
            current.wakeTime.difference(current.bedtime)) {
      candidates[next.date] = next;
    }
  }

  for (final session in sessions) {
    if (SleepSessionRepository.effectiveKind(session) != kind) continue;
    final day = RingClockCodec.dayStartFromKey(session.wakeDayKey);
    final rows = await db.fetchStagesForSession(session.id);
    final stages = rows.map(_mapDbRowToStage).whereType<SleepStage>().toList();
    if (stages.isEmpty) continue;
    offer(
      SleepData(
        date: day,
        sleep: stages,
        observedStart: session.startAtUtc.toLocal(),
        observedEnd: session.endAtUtc.toLocal(),
      ),
    );
  }
  if (kind == SleepSessionKind.night) {
    final previous = DateTime(firstDay.year, firstDay.month, firstDay.day - 1);
    final end = DateTime(lastDay.year, lastDay.month, lastDay.day + 1);
    final rows =
        await (db.select(db.sleepDetails)
              ..where(
                (t) =>
                    t.sessionId.isNull() &
                    t.end.isBiggerOrEqualValue(previous) &
                    t.start.isSmallerThanValue(end),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.start)]))
            .get();
    final knownDays = candidates.keys.toSet();
    var run = <SleepStage>[];
    DateTime? runEnd;
    void finish() {
      if (run.isEmpty) return;
      final start = run.first.startTime, wake = runEnd!;
      final day = RingClockCodec.localDayStart(wake);
      if (day.isBefore(firstDay) || day.isAfter(lastDay)) return;
      if (knownDays.contains(day)) return; // Prefer known session metadata.
      final span = SleepSessionSpan(startLocal: start, endLocal: wake);
      if (const SleepSessionClassifier().classify(span) != kind) return;
      offer(
        SleepData(
          date: day,
          sleep: run,
          observedStart: start,
          observedEnd: wake,
        ),
      );
    }

    for (final row in rows) {
      final stage = _mapDbRowToStage(row);
      if (stage == null) continue;
      if (runEnd != null && stage.startTime.isAfter(runEnd)) {
        finish();
        run = [];
        runEnd = null;
      }
      run.add(stage);
      if (runEnd == null || stage.endTime.isAfter(runEnd))
        runEnd = stage.endTime;
    }
    finish();
  }
  return candidates.values.toList()..sort((a, b) => a.date.compareTo(b.date));
}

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
