import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/ring/commands/stress_history_command.dart';

void main() {
  test('isStressComplete: 0xff ends, header size-1 ends', () {
    final header = List<int>.filled(16, 0);
    header[0] = 0x37;
    header[1] = 0;
    header[2] = 3; // 3 packets total
    header[3] = 30;

    expect(StressHistoryCommand.isStressComplete(header, [header]), isFalse);

    final empty = List<int>.filled(16, 0);
    empty[0] = 0x37;
    empty[1] = 0xff;
    expect(StressHistoryCommand.isStressComplete(empty, [empty]), isTrue);

    final last = List<int>.filled(16, 0);
    last[0] = 0x37;
    last[1] = 2; // size-1
    expect(StressHistoryCommand.isStressComplete(last, [header, last]), isTrue);
  });

  test('parsePackets places 12-byte chunks by offset and skips zeros', () {
    final dayStart = DateTime(2026, 7, 17);
    final header = List<int>.filled(16, 0);
    header[0] = 0x37;
    header[1] = 0;
    header[2] = 2;
    header[3] = 30; // 30-min slots

    final chunk = List<int>.filled(16, 0);
    chunk[0] = 0x37;
    chunk[1] = 1;
    chunk[2] = 0; // startOffset
    chunk[3] = 29;
    chunk[4] = 0; // skipped
    chunk[5] = 35;
    // rest zeros

    final log = StressHistoryCommand.parsePackets(
      [header, chunk],
      dayStart: dayStart,
      daysAgo: 0,
      now: DateTime(2026, 7, 17, 23, 0),
    );

    expect(log, isNotNull);
    expect(log!.intervalMinutes, 30);
    expect(log.samples.length, 2);
    expect(log.samples[0].value, 29);
    expect(log.samples[0].timestamp, dayStart);
    expect(log.samples[1].value, 35);
    expect(
      log.samples[1].timestamp,
      dayStart.add(const Duration(minutes: 60)),
    );
  });

  test('parsePackets returns null on 0xff no-data', () {
    final empty = List<int>.filled(16, 0);
    empty[0] = 0x37;
    empty[1] = 0xff;
    final log = StressHistoryCommand.parsePackets(
      [empty],
      dayStart: DateTime(2026, 7, 17),
      daysAgo: 0,
    );
    expect(log, isNull);
  });
}
