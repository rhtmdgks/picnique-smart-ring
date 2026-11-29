import 'package:picnique_rosary_healthcare_smartring/core/enum/sleep.dart';

class SleepStage {
  final DateTime startTime;
  final DateTime endTime;
  final SleepType sleepType;

  SleepStage({
    required this.startTime,
    required this.endTime,
    required this.sleepType,
  });
}

class SleepData {
  final DateTime date;
  final List<SleepStage> sleep;
  final DateTime? observedStart, observedEnd;

  /// Verified, touching intervals from a single stored session. Legacy rows
  /// with no session identity can still be plotted as individual blocks.
  final List<(SleepStage, SleepStage)> connectedStages;

  DateTime get bedtime => observedStart ?? sleep.first.startTime;
  DateTime get wakeTime => observedEnd ?? sleep.last.endTime;
  int get sleepMinutes => sleep
      .where((stage) => stage.sleepType != SleepType.awake)
      .fold(
        Duration.zero,
        (total, stage) => total + stage.endTime.difference(stage.startTime),
      )
      .inMinutes;

  bool get hasComparableCoverage {
    if (sleep.isEmpty) return false;
    final elapsed = wakeTime.difference(bedtime).inSeconds;
    if (elapsed <= 0) return false;
    var observedSeconds = 0;
    var previousEnd = bedtime;
    for (final stage in sleep) {
      if (stage.startTime.isBefore(previousEnd) ||
          stage.endTime.isAfter(wakeTime) ||
          !stage.endTime.isAfter(stage.startTime))
        return false;
      observedSeconds += stage.endTime.difference(stage.startTime).inSeconds;
      previousEnd = stage.endTime;
    }
    return observedSeconds * 10 >= elapsed * 9;
  }

  SleepData({
    required this.date,
    required this.sleep,
    this.observedStart,
    this.observedEnd,
    this.connectedStages = const [],
  });
}

class SleepMonthData {
  final int date;
  final List<SleepStage> sleep;

  SleepMonthData({required this.date, required this.sleep});
}
