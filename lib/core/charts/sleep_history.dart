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
    final mapped = rows.map(_mapDbRowToStage).toList();
    final stages = mapped.whereType<SleepStage>().toList();
    if (stages.isEmpty) continue;
    offer(
      SleepData(
        date: day,
        sleep: stages,
        observedStart: session.startAtUtc.toLocal(),
        observedEnd: session.endAtUtc.toLocal(),
        connectedStages: _confirmedTransitions(rows, mapped, session),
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

/// Separate read-only daytime candidate list. The vendor's recorded stage
/// intervals are shown as evidence, never added to the overnight score.
Future<List<SleepData>> loadDaytimeSleepCandidates(
  AppDatabase db,
  DateTime day,
) async {
  final dayKey = RingClockCodec.localDayKey(day);
  final sessions = await db.fetchSessionsByWakeDayRange(dayKey, dayKey);
  final result = <SleepData>[];
  for (final session in sessions) {
    if (session.source != 'rwfitFirmware') continue;
    final kind = SleepSessionRepository.effectiveKind(session);
    final start = session.startAtUtc.toLocal();
    final end = session.endAtUtc.toLocal();
    final unconfirmed = session.userKind == null &&
        kind == SleepSessionKind.excluded &&
        const SleepSessionClassifier().isDaytimeCandidate(
          SleepSessionSpan(startLocal: start, endLocal: end),
        );
    if (kind != SleepSessionKind.nap && !unconfirmed) continue;
    final rows = await db.fetchStagesForSession(session.id);
    final mapped = rows.map(_mapDbRowToStage).toList();
    if (mapped.any((row) => row == null)) continue;
    final stages = mapped.whereType<SleepStage>().toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    if (stages.isEmpty) continue;
    final candidate = SleepData(
      date: RingClockCodec.dayStartFromKey(session.wakeDayKey),
      sleep: stages,
      observedStart: start,
      observedEnd: end,
    );
    // Do not invent missing stages or count overlapping stage intervals.
    if (!candidate.hasComparableCoverage || candidate.sleepMinutes < 10) {
      continue;
    }
    result.add(candidate);
  }
  return result..sort((a, b) => a.bedtime.compareTo(b.bedtime));
}

/// Raw order matters: explicitly unknown or overlapping rows must never
/// disappear from consideration when deciding if two known stages touch.
List<(SleepStage, SleepStage)> _confirmedTransitions(
  List<SleepDetail> rows,
  List<SleepStage?> mapped,
  SleepSession session,
) {
  final transitions = <(SleepStage, SleepStage)>[];
  DateTime? latestEnd;
  SleepStage? previous;
  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];
    final overlaps =
        (latestEnd != null && row.start.isBefore(latestEnd)) ||
        (i + 1 < rows.length && rows[i + 1].start.isBefore(row.end));
    final current =
        overlaps ||
            row.start.isBefore(session.startAtUtc) ||
            row.end.isAfter(session.endAtUtc)
        ? null
        : mapped[i];
    if (previous != null &&
        current != null &&
        previous.sleepType != current.sleepType &&
        previous.endTime.isAtSameMomentAs(current.startTime)) {
      transitions.add((previous, current));
    }
    if (row.end.isAfter(row.start) &&
        (latestEnd == null || row.end.isAfter(latestEnd))) {
      latestEnd = row.end;
    }
    previous = current;
  }
  return transitions;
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
