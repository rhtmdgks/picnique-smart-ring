import 'dart:convert';
import 'package:file/memory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_diagnostics.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/diagnostic_copy.dart';
import 'package:picnique_rosary_healthcare_smartring/l10n/picnique_locale.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late MemoryFileSystem fs;
  late DateTime time;
  late RingDiagnostics log;
  final requests = <List<String>>[];
  Future<RingDiagnostics> launch({int bytes = 256 * 1024}) async {
    final value = RingDiagnostics(fs: fs, clock: () => time, dailyBytes: bytes);
    await value.initialize();
    return value;
  }

  setUp(() async {
    fs = MemoryFileSystem();
    time = DateTime(2026, 12, 31, 23, 59, 59);
    requests.clear();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      RingDiagnostics.channel,
      (call) async {
        if (call.method == 'diagnosticDirectories') {
          return {'logs': '/logs', 'export': '/cache'};
        }
        if (call.method == 'shareDiagnosticFiles') {
          requests.add((call.arguments as List).cast<String>());
          return true;
        }
        throw StateError('unexpected RPC');
      },
    );
    log = await launch();
  });
  test('sleep response has a distinct safe category without changing vital metrics', () {
    expect(RingDiagnostics.metric('sleep'), 'sleep');
    expect(RingDiagnostics.metrics, ['hr', 'bo', 'pressure']);
    expect(RingDiagnostics.metric('unknown'), 'other');
  });

  test('diagnostic UI has complete text in all supported languages', () {
    for (final code in PicniqueLanguage.names.keys) {
      expect(DiagnosticCopy(code).complete, isTrue, reason: code);
    }
  });
  test(
    'off by default, opt-in survives restart, session changes, disabled stays quiet',
    () async {
      log.note(Observation.historyRequest);
      expect(await log.dates(), isEmpty);
      await log.toggle(true);
      log.note(Observation.settingsReply, kind: 'hr', minutes: 30, on: true);
      final before = await log.read('2026-12-31');
      expect(before.last['intervalMin'], 30);
      final second = await launch();
      expect(second.enabled, isTrue);
      final after = await second.read('2026-12-31');
      expect(after.last['session'], isNot(before.last['session']));
      await second.toggle(false);
      await second.drained;
      final third = await launch();
      expect(third.enabled, isFalse);
      third.note(Observation.historyRequest);
      expect((await third.read('2026-12-31')).last['event'], 'disabled');
      expect(requests, isEmpty);
    },
  );
  test(
    'local new year, UTC offset, clock rollback, 30 dates, daily attachment scope and deletion',
    () async {
      await log.toggle(true);
      time = time.add(const Duration(seconds: 1));
      log.note(Observation.foreground);
      final next = await log.read('2027-01-01');
      expect(next.single['utc'], time.toUtc().toIso8601String());
      expect(next.single['offsetMin'], time.timeZoneOffset.inMinutes);
      time = time.subtract(const Duration(minutes: 5));
      log.note(Observation.background);
      expect((await log.read('2026-12-31')).last['clockOrSuspendGap'], true);
      for (var i = 1; i <= 33; i++) {
        time = DateTime(2027, 1, i);
        log.note(Observation.connected);
      }
      final dates = await log.dates();
      expect(dates, hasLength(30));
      expect(dates.last, '2027-01-04');
      expect(requests, isEmpty);
      await expectLater(log.share(['../enabled']), throwsStateError);
      await log.share(dates.take(2).toList());
      expect(requests.single, [
        'Picnique-2027-02-02.txt',
        'Picnique-2027-02-01.txt',
      ]);
      expect(fs.directory('/cache').listSync(), hasLength(2));
      await log.clear();
      expect(await log.dates(), isEmpty);
      expect(fs.directory('/cache').listSync(), isEmpty);
    },
  );
  test(
    'bounded daily rotation leaves complete JSON and only safe metric names',
    () async {
      log = await launch(bytes: 1500);
      await log.toggle(true);
      for (var i = 0; i < 60; i++) {
        log.note(
          Observation.historyResponse,
          kind: 'secret@example.invalid 00:11:22:33:44:55',
          items: i,
        );
      }
      await log.drained;
      final file = fs.file('/logs/Picnique-2026-12-31.txt');
      expect(file.lengthSync(), lessThanOrEqualTo(1500));
      expect(file.readAsStringSync(), isNot(contains('secret')));
      expect(file.readAsStringSync(), isNot(contains('00:11:22:33:44:55')));
      final rows = file.readAsLinesSync().map(jsonDecode);
      expect(rows.last['items'], 59);
      expect(rows.any((r) => r['rotated'] == true), isTrue);
    },
  );
  test(
    'manual terminal failure and transfer outcome record bounded metadata only',
    () async {
      await log.toggle(true);
      log.note(
        Observation.manualSdkTerminal,
        kind: 'hr',
        manual: true,
        sdkSuccess: false,
        sdkCode: 913,
        typedMetric: true,
      );
      log.note(
        Observation.manualFailed,
        kind: 'hr',
        manual: true,
        manualFailure: ManualFailureReason.sdkTerminalFailure,
        sdkCode: 913,
      );
      log.note(Observation.syncBegin);
      log.note(
        Observation.historyMetricOutcome,
        kind: 'bo',
        metricOutcome: HistoryMetricOutcome.noSampleObserved,
      );
      log.note(Observation.manualFailed, kind: 'pressure', sdkCode: 99999999);
      final rows = await log.read('2026-12-31');
      expect(
        rows.firstWhere((r) => r['event'] == 'manualSdkTerminal')['sdkCode'],
        913,
      );
      expect(
        rows.firstWhere((r) => r['event'] == 'manualFailed')['manualFailure'],
        'sdkTerminalFailure',
      );
      expect(
        rows.firstWhere(
          (r) => r['event'] == 'historyMetricOutcome',
        )['metricOutcome'],
        'noSampleObserved',
      );
      expect(rows.last.containsKey('sdkCode'), isFalse);
    },
  );
  test('schema 3 does not equate a missing terminal status with zero', () async {
    await log.toggle(true);
    log.note(Observation.manualSdkTerminal, kind: 'hr', typedMetric: true);
    log.note(Observation.manualSdkTerminal, kind: 'hr',
        typedMetric: true, sdkSuccess: true, sdkCode: 0);
    final rows = await log.read('2026-12-31');
    expect(rows.firstWhere((r) => r['event'] == 'enabled')['diagnosticSchema'], 3);
    final terms = rows.where((r) => r['event'] == 'manualSdkTerminal').toList();
    expect(terms.first.containsKey('sdkSuccess'), isFalse);
    expect(terms.first.containsKey('sdkCode'), isFalse);
    expect(terms.first['typedMetric'], isTrue);
    expect(terms.last['sdkSuccess'], isTrue);
    expect(terms.last['sdkCode'], 0);
  });
  test(
    'a full or missing log folder does not throw into the measurement path',
    () async {
      await log.toggle(true);
      await log.drained;
      fs.directory('/logs').deleteSync(recursive: true);
      log.note(Observation.manualComplete, kind: 'hr');
      await log.drained;
      expect(log.hasLoss, isTrue);
      expect(requests, isEmpty);
    },
  );
  test(
    'export uses an ordered snapshot during rotation and records queue overflow',
    () async {
      log = await launch(bytes: 1600);
      await log.toggle(true);
      for (var i = 0; i < 30; i++) {
        log.note(Observation.historyResponse, items: i);
      }
      final sharing = log.share(['2026-12-31']);
      for (var i = 30; i < 570; i++) {
        log.note(Observation.historyResponse, items: i);
      }
      await sharing;
      final copy = fs.file('/cache/Picnique-2026-12-31.txt').readAsLinesSync();
      expect(jsonDecode(copy.last)['items'], 29);
      await log.drained;
      log.note(Observation.historyFinish);
      final last = (await log.read('2026-12-31')).last;
      expect(last['omitted'], greaterThan(0));
      expect(last['event'], 'historyFinish');
    },
  );
}
