// Dependency-free regression. Run directly with the installed Dart SDK.
import 'dart:async';
import 'dart:io';

import 'package:picnique_rosary_healthcare_smartring/ring/firmware_update_check.dart';

var checks = 0;
void require(bool condition, String scenario) {
  if (!condition) throw StateError(scenario);
  checks++;
  stdout.writeln('PASS $scenario');
}

Future<void> main() async {
  var reads = 0;
  final disabled = FirmwareUpdateCheck(
    supported: false,
    currentSession: () => throw StateError('must not query a device'),
    readVersions: () async {
      reads++;
      throw StateError('must not read a device');
    },
  );
  require(
    (await disabled.check()).state == FirmwareCheckState.unsupported &&
        reads == 0,
    'unsupported environment performs zero reads',
  );

  Object? session;
  Future<FirmwareVersionReport> Function() read = () async =>
      const FirmwareVersionReport(hardware: 'R03-v2', firmware: '1.0.2\x00');
  final checker = FirmwareUpdateCheck(
    supported: true,
    currentSession: () => session,
    readVersions: () {
      reads++;
      return read();
    },
    timeout: const Duration(milliseconds: 80),
  );
  require(
    (await checker.check()).state == FirmwareCheckState.notConnected &&
        reads == 0,
    'disconnected performs zero reads',
  );
  session = Object();
  final allowed = await checker.check();
  require(
    allowed.state == FirmwareCheckState.releaseUnverified &&
        allowed.hardware == 'R03-v2' &&
        allowed.firmware == '1.0.2' &&
        identical(allowed.session, session),
    'device-reported versions do not authorize installation',
  );
  for (final invalid in ['unknown', 'n/a', '\x00', '1.0\n2', 'a' * 49]) {
    read = () async =>
        FirmwareVersionReport(hardware: invalid, firmware: '1.2.3');
    final r = await checker.check();
    require(
      r.state == FirmwareCheckState.versionUnavailable &&
          r.hardware == null &&
          r.firmware == '1.2.3',
      'invalid hardware value blocked',
    );
  }
  read = () async => const FirmwareVersionReport();
  require(
    (await checker.check()).state == FirmwareCheckState.versionUnavailable,
    'absent characteristics are not up-to-date',
  );
  read = () => throw StateError('synthetic native error');
  require(
    (await checker.check()).state == FirmwareCheckState.readFailed,
    'native error is a read error, not success',
  );

  final pending = Completer<FirmwareVersionReport>();
  read = () => pending.future;
  final waiting = checker.check();
  final count = reads;
  require(
    (await checker.check()).state == FirmwareCheckState.alreadyChecking &&
        reads == count,
    'manual checks cannot overlap',
  );
  session = Object(); // New session even when the same apparent ID reconnects.
  pending.complete(
    const FirmwareVersionReport(hardware: 'old', firmware: 'old'),
  );
  final obsolete = await waiting;
  require(
    obsolete.state == FirmwareCheckState.connectionChanged &&
        obsolete.hardware == null &&
        obsolete.firmware == null,
    'old result discarded after reconnect',
  );

  final stalled = Completer<FirmwareVersionReport>();
  read = () => stalled.future;
  require(
    (await checker.check()).state == FirmwareCheckState.readFailed,
    'stalled read times out without success',
  );
  final timedOutCount = reads;
  require(
    (await checker.check()).state == FirmwareCheckState.alreadyChecking &&
        reads == timedOutCount,
    'timeout retains native single-flight guard',
  );
  stalled.completeError(StateError('late native failure'));
  await Future<void>.delayed(Duration.zero);
  read = () async =>
      const FirmwareVersionReport(hardware: 'R03-v2', firmware: '1.2.3');
  require(
    (await checker.check()).state == FirmwareCheckState.releaseUnverified,
    'manual recheck after native completion, without automatic retry',
  );
  stdout.writeln('PASS $checks firmware preflight contract checks');
}
